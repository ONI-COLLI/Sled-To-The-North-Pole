--!strict
-- Погодные ивенты на участке трассы (не больше одного на участок):
--  Blizzard  — метель: плохо видно, тепло уходит быстрее (спасают суп и костёр из дров)
--  Avalanche — лавина: снежная волна гонится за санями; догнала — авария, ушли — награда
--  Aurora    — северное сияние: в ящиках больше лома
-- Клиент читает RunInfo: Event, EventEnd, AvalancheGap и рисует эффекты (WeatherFX).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local Season = require(ReplicatedStorage.Shared.Season)
local E = Config.Events
local A = E.Avalanche
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()
local D = Config.Difficulty
-- сложность текущего участка 0..1
local function difficulty(): number
	local st = (RunState.get("Stage") :: number?) or 1
	return RunState.diff(st)
end

local TITLES = {
	Blizzard = "❄ Blizzard! It's freezing — eat soup or light firewood",
	Avalanche = "⚠ AVALANCHE! Push forward, don't stop!",
	Aurora = "✨ Northern Lights! Crates give x2 scrap",
	Rockfall = "⚠ Rockfall! Watch the shadows on the snow",
	Meteors = "⚠ Meteor shower! Glowing ones are worth mining",
	Eruption = "⚠ Eruption! Dodge the lava bombs",
	TreeFall = "⚠ Rotten trees! They fall across the road",
	ThinIce = "⚠ Thin ice! Whatever you do, don't stop",
	Heatwave = "⚠ Heatwave! Drink something cold and find shade",
	Gale = "⚠ Side wind! Steer against it",
	GiftDrop = "Santa's mail! Catch the gifts from the sky",
	Midnight = "🔔 Midnight is coming! Clock rings add time, narrow golden ones give 3 gifts",
	Tornado = "⚠ TORNADO! Pick a side and don't let it pull you in",
	Thunder = "⚠ Thunderstorm! Lightning hits the glowing circles",
	Quake = "⚠ EARTHQUAKE! Jump the cracks with Ctrl or crawl over them",
	DeepFreeze = "⚠ Deep freeze! Light a fire or hold a torch",
} :: {[string]: string}
local GOOD = { Aurora = true, GiftDrop = true, Midnight = true }
local BRAVE = { Heatwave = true, Rockfall = true, Meteors = true, Eruption = true, TreeFall = true, ThinIce = true, Tornado = true, Thunder = true, Quake = true, DeepFreeze = true } -- за них награда

-- план на участки: заранее, чтобы метеостанция могла его показать
type Plan = {{kind: string, at: number}}
local plans: {[number]: Plan} = {}
-- план на текущий участок
local plannedStage = 0
local planned: Plan = {}
local active: string? = nil
local activeEnd, activeFrom = 0, 0
-- лавина
local wave: Model? = nil
local waveDist = 0
local waveSpeed = 0
local waveConn: RBXScriptConnection? = nil
local waveHit = false

local function weightedPick(tbl: {[string]: number}): string
	local total = 0
	for _, w in tbl do total += w end
	local r = rng:NextNumber() * total
	for id, w in tbl do
		r -= w
		if r <= 0 then return id end
	end
	return next(tbl) :: string
end

-- точка на осевой линии участка по пройденным метрам
local function spineAt(spine: {{pos: Vector3, dist: number}}, d: number): (Vector3, Vector3)
	if #spine < 2 then return Vector3.zero, Vector3.new(0, 0, -1) end
	for k = 1, #spine - 1 do
		local a, b = spine[k], spine[k + 1]
		if d <= b.dist or k == #spine - 1 then
			local span = math.max(b.dist - a.dist, 0.01)
			local t = math.clamp((d - a.dist) / span, 0, 1)
			local dir = (b.pos - a.pos)
			return a.pos:Lerp(b.pos, t), if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
		end
	end
	return spine[1].pos, Vector3.new(0, 0, -1)
end

---------------------------------------------------------------- лавина
local function clearWave()
	if waveConn then waveConn:Disconnect(); waveConn = nil end
	if wave then
		local w = wave
		wave = nil
		w:SetAttribute("Fade", true) -- вид оседает у игроков (AvalancheFX)
		task.delay(2, function() w:Destroy() end)
	end
	RunState.set("AvalancheGap", nil)
end

-- модели снежного вала игрокам: сам вал рисует и оживляет AvalancheFX
do
	local kit = Instance.new("Folder"); kit.Name = "AvalancheParts"
	local src = game:GetService("ServerStorage"):FindFirstChild("Models")
	src = src and src:FindFirstChild("Creatures")
	for _, n in {"AvalancheWall", "SnowClumpS", "SnowClumpM", "SnowClumpL"} do
		local m = src and src:FindFirstChild(n)
		if m then m:Clone().Parent = kit end
	end
	kit.Parent = ReplicatedStorage
end

-- на сервере волна — невидимое тело: по нему считаются отрыв и удар
local function buildWave(): Model
	local m = Instance.new("Model"); m.Name = "AvalancheWave"
	local body = Instance.new("Part")
	body.Name = "Body"; body.Size = Vector3.new(A.Width, A.Height, 40); body.Transparency = 1
	body.Anchored = true; body.CanCollide = false; body.CanQuery = false; body.CanTouch = false; body.CastShadow = false
	body.Parent = m
	m.PrimaryPart = body
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local pos, dir = Vector3.zero, Vector3.zAxis
	local s = RunState.section
	if s then pos, dir = spineAt(s.spine, waveDist) end
	body.CFrame = CFrame.lookAlong(pos, dir)
	m.Parent = workspace
	return m
end

local function knockAround(center: Vector3)
	-- тех, кто не в санях, тоже сбивает волной
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and root and hum and not hum.SeatPart and (root.Position - center).Magnitude < A.KnockRadius then
			local away = (root.Position - center) * Vector3.new(1, 0, 1)
			if away.Magnitude > 0.1 then away = away.Unit end
			Ragdoll.enable(char, Vector3.new(0, 45, 0) + away * 30)
			Ragdoll.recover(char, 2, 6)
		end
	end
end

local function startAvalanche()
	local sec = RunState.section
	if not sec then return end
	local dist = (RunState.get("Distance") :: number?) or sec.startDist
	waveDist = math.max(sec.startDist - 50, dist - A.StartBehind)
	local diff = math.min(1, difficulty()) -- быстрее нынешнего предела лавина не бывает: сани без мотора не уйдут
	-- Волна «на резинке»: её скорость считается от темпа саней, а не от фиксированных чисел, потому что
	-- сани ездят очень по-разному (толкание 25, олени 45, мотор до 75–100, под гору ещё быстрее).
	--  pace — темп саней: недавняя лучшая скорость. Растёт к текущей скорости (PaceUp = 0,35 в секунду,
	--         рывок ракет почти не поднимает), падает на PaceDecay = 1,5 studs/s за секунду (подъём, тяжёлый груз).
	--         Не ниже Speed = 60 (+5 на макс. сложности) и не выше MaxSpeed = 105 (+3).
	--  Цель волны = pace x множитель от отрыва:
	--    отрыв 0 -> NearMul = 0,9;  отрыв NearGap = 90 -> 1,0;  отрыв FarGap = 220 и дальше -> FarMul = 1,3.
	--  Итог: старт в StartBehind = 150 (было 260); оторваться дальше ~220 нельзя — волна идёт на 30% быстрее саней;
	--  при езде на полном темпе отрыв держится около 90, на 95% темпа — около 45, ниже ~91% волна догоняет
	--  (удар на отрыве 10). Авария или остановка — почти верная гибель. Ближе 60 studs волна не быстрее 0,97 темпа,
	--  то есть никогда не обгоняет сани, идущие на своей лучшей скорости (честно). Чистый заезд доживает до Duration = 40 с.
	--  Accel = 14 studs/s^2 — как быстро волна разгоняется к цели (тормозит вдвое быстрее, чтобы не влетать в сани по инерции).
	local baseSpeed = A.Speed + D.AvalancheSpeedAdd * diff
	local maxSpeed = math.max(baseSpeed, A.MaxSpeed + D.AvalancheMaxAdd * diff)
	local function sledSpeed(): number
		local sled = RunState.sled()
		local base = sled and sled.PrimaryPart
		if not base then return 0 end
		return (base.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	end
	local pace = math.clamp(sledSpeed(), baseSpeed, maxSpeed)
	local target = pace
	waveSpeed = pace
	waveHit = false
	wave = buildWave()
	local acc = 0
	waveConn = RunService.Heartbeat:Connect(function(dt)
		local w = wave
		local s = RunState.section
		if not w or not s or RunState.get("State") ~= "Riding" then return end
		local rate = (if target > waveSpeed then A.Accel else A.Accel * 2) * dt
		waveSpeed += math.clamp(target - waveSpeed, -rate, rate)
		waveDist += waveSpeed * dt
		local pos, dir = spineAt(s.spine, waveDist)
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
		local cf = CFrame.lookAt(pos, pos + flat) * CFrame.new(0, A.Height / 2 - 6, 0)
		;(w.PrimaryPart :: BasePart).CFrame = cf
		acc += dt
		if acc < 0.15 then return end
		local step = acc
		acc = 0
		local sled = RunState.sled()
		local base = sled and sled.PrimaryPart
		local sledDist = (RunState.get("Distance") :: number?) or 0
		local gap = sledDist - waveDist
		-- темп саней и новая цель скорости волны
		local v = sledSpeed()
		if v > pace then
			pace = math.min(maxSpeed, pace + (v - pace) * math.min(1, A.PaceUp * step))
		else
			pace = math.max(baseSpeed, v, pace - A.PaceDecay * step)
		end
		local mul = if gap <= A.NearGap
			then A.NearMul + (1 - A.NearMul) * math.clamp(gap / A.NearGap, 0, 1)
			else 1 + (A.FarMul - 1) * math.clamp((gap - A.NearGap) / (A.FarGap - A.NearGap), 0, 1)
		target = pace * mul
		RunState.set("AvalancheGap", math.floor(gap))
		if gap <= 10 and not waveHit and base then
			waveHit = true
			local push = flat * 70 + Vector3.new(0, 30, 0)
			RunState.ForceCrash:Fire(A.Impact, push)
			knockAround(base.Position)
			base.AssemblyLinearVelocity = flat * 35 + Vector3.new(0, 25, 0)
			Remotes.Notify:FireAllClients("The avalanche caught you!", "bad")
			active = nil
			RunState.set("Event", "")
			RunState.set("EventEnd", 0)
			clearWave()
		end
	end)
end

---------------------------------------------------------------- запуск / конец
local function stopEvent(success: boolean?)
	local kind = active
	active = nil
	RunState.set("Event", "")
	RunState.set("EventEnd", 0)
	RunState.set("ColdMul", nil); RunState.set("HeatMul", nil)
	RunState.set("LootMul", nil)
	if kind == "Avalanche" then
		local escaped = wave ~= nil and not waveHit
		clearWave()
		if success and escaped then
			RunState.giveAll("You outran the avalanche! +{n} snowflakes", A.Reward, "good")
		end
	elseif kind == "Blizzard" and success then
		Remotes.Notify:FireAllClients("The blizzard is over", "info")
	elseif kind and BRAVE[kind] and success then
		RunState.giveAll("You made it through! +{n} snowflakes", E.Reward, "good")
	elseif kind == "Aurora" and success then
		Remotes.Notify:FireAllClients("The northern lights fade away", "info")
	end
	if kind then RunState.EventEnded:Fire(kind, success) end
end

local function startEvent(kind: string)
	if active then stopEvent(false) end
	local def = (E :: any)[kind]
	active = kind
	activeFrom = os.clock()
	local now = workspace:GetServerTimeNow()
	if kind == "Avalanche" then
		-- сначала гул и предупреждение, потом волна
		activeEnd = os.clock() + A.Warning + A.Duration
		RunState.set("Event", "AvalancheWarn")
		RunState.set("EventEnd", now + A.Warning)
		Remotes.Notify:FireAllClients("The ground is rumbling...", "warn")
		task.delay(A.Warning, function()
			if active ~= "Avalanche" or RunState.get("State") ~= "Riding" then return end
			RunState.set("Event", "Avalanche")
			RunState.set("EventEnd", workspace:GetServerTimeNow() + A.Duration)
			Remotes.Notify:FireAllClients(TITLES.Avalanche, "bad")
			startAvalanche()
		end)
		return
	end
	activeEnd = os.clock() + def.Duration
	RunState.set("Event", kind)
	if active ~= kind then return end -- ивент сразу отказался (ворота не поместились)
	RunState.set("EventEnd", now + def.Duration)
	if def.ColdMul then RunState.set("ColdMul", def.ColdMul) end
	if def.HeatMul then RunState.set("HeatMul", def.HeatMul) end
	if kind == "Aurora" then RunState.set("LootMul", def.LootMul) end
	-- куранты объявляет NewYearService, когда ворота встали
	if kind ~= "Midnight" then Remotes.Notify:FireAllClients(TITLES[kind], if GOOD[kind] then "good" else "warn") end
end
RunState.midnightText = TITLES.Midnight
-- событие само решает, сколько ему осталось (новогодние ворота прибавляют время)
RunState.eventLeft = function(kind: string, left: number)
	if active ~= kind then return end
	activeEnd = os.clock() + left
	RunState.set("EventEnd", workspace:GetServerTimeNow() + left)
end

-- для проверок из Studio: workspace:SetAttribute("DebugEvent", "Blizzard")
workspace:GetAttributeChangedSignal("DebugEvent"):Connect(function()
	local kind = workspace:GetAttribute("DebugEvent")
	if kind == "stop" and active then stopEvent(false) end
	if type(kind) == "string" and (E :: any)[kind] and RunState.get("State") == "Riding" then startEvent(kind) end
	workspace:SetAttribute("DebugEvent", nil)
end)

RunState.EndEvent.Event:Connect(function(kind: string) if active == kind then stopEvent(true) end end)
RunState.StageCompleted.Event:Connect(function()
	if active then stopEvent(true) end
end)
RunState.RunReset.Event:Connect(function()
	if active then stopEvent(false) end
	plannedStage, planned = 0, {}
	table.clear(plans)
end)

local function weightsFor(stage: number): {[string]: number}
	local w = table.clone(E.Weights) :: {[string]: number}
	local id = RunState.biomeId and RunState.biomeId(stage)
	for k, v in E.Where[id or ""] or {} do w[k] = v end
	return w
end
local function planFor(stage: number): Plan
	local plan = plans[stage]
	if plan then return plan end
	plan = {}
	plans[stage] = plan
	if stage < E.FirstSection or RunState.admin.calm == stage then return plan end
	local d, often = RunState.diff(stage), RunState.mul("Events")
	-- в новогодние дни на каждом втором участке бьют куранты: другого события там нет, чтобы ворота успели
	if Config.NewYear.Rings and Season.newYear() and stage % Config.NewYear.Every == 0 then
		table.insert(plan, { kind = "Midnight", at = rng:NextNumber(0.2, 0.55) })
		return plan
	end
	local w = weightsFor(stage)
	if rng:NextNumber() < math.min(0.95, (E.Chance + D.EventChanceAdd * d) * often) then
		local kind = weightedPick(w)
		w[kind] = nil -- второе событие другое
		table.insert(plan, { kind = kind, at = rng:NextNumber(E.StartAt[1], E.StartAt[2]) })
	end
	if rng:NextNumber() < E.Second * often then table.insert(plan, { kind = weightedPick(w), at = rng:NextNumber(E.SecondAt[1], E.SecondAt[2]) }) end
	return plan
end
RunState.Forecast.OnInvoke = function(n: number): {string}
	local stage = (RunState.get("Stage") :: number?) or 1
	local list = {}
	for i = 1, n do local first = planFor(stage + i)[1]; table.insert(list, if first then first.kind else "Clear") end
	return list
end

-- от этих надо уворачиваться или гнать: на узкой и рваной дороге честно не выйдет. Они начинаются, когда до неё далеко, и стихают перед ней
local ROUGH = { Avalanche = true, Tornado = true, Rockfall = true, Meteors = true, Eruption = true, Thunder = true, Quake = true, Gale = true, ThinIce = true }
while true do
	task.wait(0.25)
	local ok, err = pcall(function()
		local state = RunState.get("State")
		if state ~= "Riding" then
			if active and state ~= "Camp" then stopEvent(false) end
			return
		end
		local stage = RunState.get("Stage") :: number
		local sec = RunState.section
		if not sec then return end
		-- этап уже новый, а участок ещё прежний (новый достраивается): план считать рано
		if plannedStage ~= stage and (sec.index == nil or sec.index == stage) then
			plannedStage = stage
			planned = {}
			for _, e in planFor(stage) do
				local at = sec.startDist + (sec.endDist - sec.startDist) * e.at
				-- у большого места погода спокойная: событие начнётся после него
				if sec.landmark then at = math.max(at, sec.landmark[2] + 200) end
				table.insert(planned, { kind = e.kind, at = at })
			end
		end
		local dist = (RunState.get("Distance") :: number?) or 0
		local ride = RunState.sled()
		-- впереди закрытая преграда: событие не ждёт её за спиной, а переносится дальше по дороге, иначе лавина накроет стоящие сани сразу после расчистки
		if planned[1] and not active and dist >= planned[1].at and RunState.taskNear(900) then planned[1].at = dist + 500 end
		if planned[1] and not active and not (ride and ride:GetAttribute("InScene")) and dist >= planned[1].at and not RunState.taskNear(if planned[1].kind == "Midnight" then 1200 else nil) and not (ROUGH[planned[1].kind] and RunState.roadAhead(dist, 800)) then
			-- до развилки дороги мало: куранты подождут, пока выберут путь
			local known = sec.spine and sec.spine[#sec.spine]
			if planned[1].kind == "Midnight" and sec.fork and known and known.dist - dist < E.Midnight.First + E.Midnight.Gap * (E.Midnight.Count + 2) then return end
			local kind = (table.remove(planned, 1) :: any).kind
			if kind == "Midnight" and (sec.endDist - dist < (if sec.final then 850 else 750) or not Season.newYear()) then return end -- ворота не поместятся или праздник кончился
			-- северное сияние бывает только ночью: днём вместо него другой ивент
			if kind == "Aurora" and Config.DayNight.Enabled and not RunState.get("Night") then
				local w = weightsFor(stage); w.Aurora = nil
				kind = weightedPick(w)
			end
			startEvent(kind)
		end
		if active and os.clock() >= activeEnd then stopEvent(true) end
		-- перед опасной дорогой и у закрытой преграды всё стихает: там надо стоять и думать, а не удирать, и катсцене никто не мешает
		if active and (ROUGH[active] and RunState.roadAhead(dist, 120) or RunState.taskNear(430)) then
			local sled = RunState.sled()
			if not (sled and sled:GetAttribute("Placing")) then -- смерч сперва опустит сани
				local lived = os.clock() - activeFrom > 12 -- награда только тем, кто успел его пережить
				stopEvent(lived)
				if not lived then Remotes.Notify:FireAllClients("The danger has passed", "info") end
			end
		end
	end)
	if not ok then warn("[EventService] " .. tostring(err)) end
end
