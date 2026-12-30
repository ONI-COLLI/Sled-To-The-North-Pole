--!strict
-- Админка (окно — AdminUI, список — Shared.AdminList): показать любую местность, зверя, место, событие или кусок дороги.
-- Права проверяет только сервер: UserId из Config.Party.Admins. Забег админки не идёт в рекорды (RunManager.showing).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local List = require(ReplicatedStorage.Shared.AdminList)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage.Remotes
local STAGE = 3 -- участок показа: не первый (у старта всё спокойнее) и без лагеря в конце

local action = Instance.new("RemoteEvent"); action.Name = "AdminAction"; action.Parent = Remotes
local busy = false
local lastAt: {[Player]: number} = {}

local function isAdmin(p: Player): boolean return table.find(Config.Party.Admins, p.UserId) ~= nil end
local sledFar: (Vector3, number) -> boolean
local function tell(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end

local function seat(p: Player)
	local sled = RunState.sled()
	local s = sled and sled:FindFirstChild("DriverSeat", true) :: any
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if s and hum and hum.Health > 0 and not s.Occupant and not hum.SeatPart then
		(p.Character :: Model):PivotTo(s.CFrame * CFrame.new(0, 3, 0))
		task.wait(0.2)
		s:Sit(hum)
	end
end
-- встать самому на это место: сани остаются, где были
local function walk(p: Player, pos: Vector3, exact: boolean?)
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum or hum.Health <= 0 then return end
	pcall(function() p:RequestStreamAroundAsync(pos, 4) end)
	if hum.SeatPart then hum.Sit = false; task.wait(0.7) end
	local at = pos
	if not exact then
		local skip: {Instance} = {}
		for _, q in Players:GetPlayers() do if q.Character then table.insert(skip, q.Character) end end
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(pos + Vector3.yAxis * 9, Vector3.new(0, -60, 0), rp)
		if hit then at = hit.Position end
	end
	c:PivotTo(CFrame.new(at + Vector3.yAxis * 3.5) * c:GetPivot().Rotation)
end
local function lookAt(p: Player, pos: Vector3?)
	if pos then action:FireClient(p, "look", pos) end
end

-- новая дорога по заказу: spec читают RunManager, TrackGen и PlaceGen
local function build(p: Player, spec: any): any
	if RunState.Kind == "Lobby" and #Players:GetPlayers() > 1 then
		tell(p, "Other players are in this lobby: start a run and open the panel there", "warn")
		return nil
	end
	tell(p, "Building the road, up to 40 seconds...", "info")
	spec.stage = STAGE
	local sec = RunState.admin.show(p, spec)
	if not sec then tell(p, "The road was not built, try again", "bad") end
	return sec
end
-- едем ли сейчас: звери и события живут только в пути
local function riding(p: Player, biomes: {string}?): boolean
	local sec = RunState.admin.section()
	local on = sec and RunState.get("State") == "Riding" and not p:GetAttribute("InLobby")
	if on and (not biomes or table.find(biomes, sec.biome.Id)) then return true end
	local made = build(p, { biome = if biomes then biomes[1] else "Forest", calm = true, len = 3000 })
	if not made then return false end
	task.wait(1)
	seat(p)
	task.wait(0.5)
	return true
end
local function go(p: Player, sec: any, spot: any, at: Vector3?)
	RunState.admin.jump(sec, spot)
	task.wait(1)
	seat(p)
	task.wait(0.4)
	lookAt(p, at or (spot.cf * CFrame.new(0, 0, -60)).Position)
end

-- место на дороге напротив модели, метров за back до неё
local function roadSpot(sec: any, pos: Vector3, back: number): any
	local best, bestD = 1, math.huge
	for k, s in sec.spine do
		local d = ((s.pos - pos) * Vector3.new(1, 0, 1)).Magnitude
		if d < bestD then best, bestD = k, d end
	end
	local k = best
	while k > 1 and sec.spine[best].dist - sec.spine[k].dist < back do k -= 1 end
	local a, b = sec.spine[k], sec.spine[math.min(k + 1, #sec.spine)]
	local dir = (b.pos - a.pos) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 0.1 then return nil end
	return { cf = CFrame.lookAt(a.pos, a.pos + dir), dist = a.dist }
end
local function findPlace(sec: any, kind: string): Model?
	local m = sec.folder:FindFirstChild("Place_" .. kind, true)
	return if m and m:IsA("Model") then m else nil
end

-- куда встать у постройки: в подземелье — в первую комнату, иначе — к краю площадки со стороны дороги
local function doorOf(m: Model): (Vector3, boolean)
	local L, list = m:GetAttribute("DigAt") :: CFrame?, m:GetAttribute("DigRooms") :: string?
	if L and list then
		local v = string.split(string.split(list, ";")[1], ",")
		return L * Vector3.new(tonumber(v[1]) :: number, -18.5, (tonumber(v[2]) :: number) - 9), true -- у лестницы: посреди комнаты бывает стол
	end
	local pad = m:FindFirstChild("Pad")
	if pad and pad:IsA("BasePart") then return pad.CFrame * Vector3.new(0, 1, -pad.Size.Z / 2 + 2), false end
	return m:GetPivot().Position, false
end
local function taskOf(sec: any, kind: string): Model?
	local m = sec.folder:FindFirstChild("Task_" .. kind)
	return if m and m:IsA("Model") then m else nil
end
local function taskAct(p: Player, m: Model, act: string)
	if act == "camp" then
		local at = m:GetAttribute("Camp") :: CFrame?
		if at then walk(p, at.Position); lookAt(p, at.Position + at.LookVector * 20 + Vector3.yAxis * 4) end
	elseif act == "solve" then
		if m:GetAttribute("Solved") then tell(p, "This road is already open") return end
		m:SetAttribute("Force", nil); m:SetAttribute("Force", p.UserId)
		tell(p, "Opening the road...", "good")
	elseif act == "scene" then
		-- катсцена у преграды (CutService): сани встают перед ней, сцену видят все, кто в забеге
		if m:GetAttribute("Solved") then tell(p, "This road is already open") return end
		local sec, cut, gate = RunState.admin.section(), (RunState :: any).cut, m:GetAttribute("Gate") :: CFrame?
		local spot = sec and gate and roadSpot(sec, gate.Position, 280)
		if not spot or not cut then return end
		go(p, sec, spot)
		if not cut(m) then tell(p, "The scene did not start, try again", "warn") end
	end
end

-- opts: Act — кнопка на плитке, Biome — местность, выбранная в окне
local DO: {[string]: (Player, any, any, {[string]: string}) -> ()} = {}
function DO.Biome(p, item)
	local sec = build(p, { biome = item.Arg, segs = item.Segs, len = 3000 })
	if sec then task.wait(1); seat(p) end
end
function DO.Seg(p, item, tab, opts)
	local sec = RunState.admin.section()
	local lobby = p:GetAttribute("InLobby")
	local want = item.Any and opts.Biome or nil
	local level = if item.Levels then tonumber(opts.Act) else nil -- трудность куска: кнопки 1, 2, 3 на плитке
	local fits = sec and not lobby and (if want then sec.biome.Id == want else item.Any or sec.biome.Id == item.Biome)
	local spot = fits and (not level or sec.adminLevel == level) and sec.shows and sec.shows[item.Arg]
	-- вещь, к которой ведём: уже открытый сундук не показываем, строим новый
	local function goal(): BasePart?
		local best, bestD = nil, 400
		for _, b in CollectionService:GetTagged(item.To) do
			local d = if b:IsA("BasePart") and b:IsDescendantOf(sec.folder) and b:GetAttribute("IceHow") == nil then (b.Position - spot.cf.Position).Magnitude else math.huge
			if d < bestD then best, bestD = b, d end
		end
		return best
	end
	if spot and item.To and not goal() then spot = nil end
	local fresh = not spot
	if not spot then
		-- вся вкладка этой местности строится сразу: следующий щелчок только переставит сани
		local segs, fork = {}, false
		for _, it in tab.Items do
			if it.Do == "Seg" and it.Biome == item.Biome and (it.Any or not want or want == item.Biome) and not it.To and (not level or it.Levels) then
				if it.Arg == "fork" then fork = true else table.insert(segs, it.Arg) end
			end
		end
		if fork then table.insert(segs, "fork") end -- за развилкой участок кончается
		if item.To then segs = { item.Arg } end
		sec = build(p, { biome = want or item.Biome, segs = segs, calm = true, len = 1200, level = level })
		if not sec then return end
		sec.adminLevel = level or 2
		spot = sec.shows[item.Arg]
	end
	if not spot then tell(p, item.Name .. " did not fit on this road, try again", "warn") return end
	if fresh or level or not opts.Act or sledFar(spot.cf.Position, 420) then go(p, sec, spot) end
	if level then tell(p, ("%s, level %d"):format(item.Name, level), "good") end
	local box = item.To and goal()
	if box then
		walk(p, box.Position + ((spot.cf.Position - box.Position) * Vector3.new(1, 0, 1)).Unit * 9)
		lookAt(p, box.Position)
	end
	local m = opts.Act and taskOf(sec, (string.gsub(item.Arg, "^task:", "")))
	if m then taskAct(p, m, opts.Act) end
end
local function toPlace(p: Player, sec: any, m: Model, name: string)
	local spot = roadSpot(sec, m:GetPivot().Position, 30)
	if not spot then tell(p, "No road next to " .. name, "warn") return end
	local pad = m:FindFirstChild("Pad") :: BasePart?
	go(p, sec, spot, if pad then pad.Position + Vector3.new(0, 8, 0) else m:GetPivot().Position)
end
-- сани далеко: без них игра сочла бы, что игрок потерялся, и он замёрз бы
sledFar = function(pos: Vector3, range: number): boolean
	local sled = RunState.sled()
	return sled ~= nil and ((sled:GetPivot().Position - pos) * Vector3.new(1, 0, 1)).Magnitude > range
end
local function enter(p: Player, m: Model)
	local sec = RunState.admin.section()
	if sec and sledFar(m:GetPivot().Position, 280) then toPlace(p, sec, m, m.Name) end
	local at, exact = doorOf(m)
	walk(p, at, exact)
	if not exact then lookAt(p, m:GetPivot().Position + Vector3.yAxis * 6) end
end
function DO.Place(p, item, tab, opts)
	local sec = RunState.admin.section()
	local want = item.Biome or opts.Biome
	local m = sec and not p:GetAttribute("InLobby") and (not want or sec.biome.Id == want) and findPlace(sec, item.Arg)
	local fresh = not m
	if not m then
		local ids = { item.Arg }
		-- постройка местности стоит только в своей местности, обычные места вкладки строятся все сразу
		if not item.Biome then
			for _, it in tab.Items do if it.Do == "Place" and not it.Biome and it.Arg ~= item.Arg then table.insert(ids, it.Arg) end end
		end
		-- не поместилось между другими — строим ещё раз только его
		for try = 1, 2 do
			if try == 2 then ids = { item.Arg } end
			sec = build(p, { biome = want or "Forest", places = table.concat(ids, ","), calm = true, len = if #ids == 1 then 1400 else 700 + #ids * 400 })
			if not sec then return end
			m = findPlace(sec, item.Arg)
			if m then break end
		end
	end
	if not m then tell(p, item.Name .. " did not fit on this road, try again", "warn") return end
	if fresh or not opts.Act then toPlace(p, sec, m, item.Name) end
	if opts.Act == "in" then enter(p, m) end
end
local function whole(p: Player, item: any, spec: any)
	local sec = RunState.admin.section()
	local spot = sec and not p:GetAttribute("InLobby") and sec.shows and sec.shows[item.Arg]
	if not spot then
		sec = build(p, spec)
		spot = sec and sec.shows[item.Arg]
	end
	-- метка большого места стоит ещё до поворота к нему: сани ставим перед самой постройкой
	local m = item.Do == "Mark" and sec and sec.folder:FindFirstChild("Landmark_" .. item.Arg)
	if spot and m and m:IsA("Model") then spot = roadSpot(sec, m:GetPivot().Position, 130) or spot end
	if spot then go(p, sec, spot) elseif sec then tell(p, item.Name .. " did not fit on this road, try again", "warn") end
end
function DO.Mark(p, item) whole(p, item, { biome = item.Biome or "Forest", landmark = item.Arg, calm = true, len = 2600 }) end
function DO.Camp(p, item) whole(p, item, { biome = "Forest", camp = true, calm = true, len = 900 }) end
function DO.Pole(p, item) whole(p, item, { biome = "Candy", final = true, calm = true }) end

-- зверь появляется впереди; DebugSpot — где он встал
local function spawned(p: Player, item: any, attr: string)
	if not riding(p) then return end
	if attr == "DebugBeast" then
		-- мясо от прошлой стаи: зверь съел бы его и сразу ушёл
		for _, m in CollectionService:GetTagged("Prop") do
			if m:GetAttribute("ItemId") == "Meat" and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") and m:IsDescendantOf(workspace) then m:Destroy() end
		end
	end
	workspace:SetAttribute("DebugSpot", nil)
	workspace:SetAttribute(attr, item.Arg)
	task.wait(0.5)
	local at = workspace:GetAttribute("DebugSpot") :: Vector3?
	if at then
		lookAt(p, at)
		local sled = RunState.sled()
		if sled then tell(p, ("%s: %d m ahead"):format(item.Name, (sled:GetPivot().Position - at).Magnitude), "good") end
	else tell(p, "No room for it here, ride on and try again", "warn") end
end
function DO.Beast(p, item) spawned(p, item, "DebugBeast") end
function DO.Wolves(p, item) spawned(p, item, "DebugWolves") end
function DO.Deer(p, item) spawned(p, item, "DebugDeer") end
function DO.Crows(p) if riding(p) then workspace:SetAttribute("DebugCrows", os.clock()) end end
function DO.Event(p, item) if riding(p, item.Biomes) then workspace:SetAttribute("DebugEvent", item.Arg) end end

---------------------------------------------------------------- предметы и детали
function DO.Item(p, item, _, opts)
	if p:GetAttribute("InLobby") and not riding(p) then return end
	local c = p.Character
	if not c then return end
	if opts.Act ~= "many" then
		local m = RunState.HandProp:Invoke(p, item.Arg) :: Model?
		if not m then tell(p, "Stand up and try again", "warn")
		elseif m:GetAttribute("Holder") ~= p.UserId then tell(p, item.Name .. " is on the ground next to you", "good") end
		return
	end
	local at = c:GetPivot()
	for i = 1, 5 do
		local a = math.rad((i - 3) * 28)
		RunState.MakeProp:Invoke(item.Arg, at * CFrame.new(math.sin(a) * 6, 1.5, -math.cos(a) * 6))
	end
	tell(p, item.Name .. " x5", "good")
end
local function look(): any return require(script.Parent.SledLook) end
-- деталь сразу на сани (парная — обе половины); то, что стояло на этом месте, пропадает
function DO.Part(p, item, _, opts)
	if p:GetAttribute("InLobby") and not riding(p) then return end
	if opts.Act == "hand" then
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart then hum.Sit = false; task.wait(0.7) end
		local give = script.Parent:WaitForChild("PartsService"):WaitForChild("GivePart") :: BindableFunction
		local ok, why = give:Invoke(p, item.Arg, false)
		tell(p, why, if ok then "good" else "warn")
		return
	end
	local sled = RunState.sled()
	if not sled then tell(p, "No sled yet", "warn") return end
	local slot = (Config.Parts :: any)[item.Arg].Slot
	look().setHalf(sled, slot, nil)
	local ok, why = look().install(sled, item.Arg, { Wear = 100, Fuel = Config.Engine.Tank })
	tell(p, if ok then item.Name .. " installed" else why, if ok then "good" else "warn")
end
function DO.Role(p, item)
	if p:GetAttribute("InLobby") and not riding(p) then return end
	local sled = RunState.sled()
	if sled then look().setRole(sled, item.Arg); tell(p, "Sled role: " .. item.Name, "good") end
end
function DO.Skin(p, item)
	if p:GetAttribute("InLobby") and not riding(p) then return end
	local sled = RunState.sled()
	if sled then look().setSkin(sled, item.Arg); tell(p, "Skin: " .. item.Name, "good") end
end
-- только на этот сервер: в сохранение роль не пишется
function DO.Class(p, item) p:SetAttribute("Class", item.Arg); tell(p, "Your role: " .. item.Name, "good") end

---------------------------------------------------------------- что уже стоит на этой дороге
local TITLE: {[string]: {string}} = {}
for _, tab in List do
	for _, it in tab.Items do
		local head = if it.Do == "Place" then "Place_" elseif it.Do == "Mark" then "Landmark_" elseif tab.Id == "Tasks" then "Task_" else nil
		if head then TITLE[head .. string.gsub(it.Arg or "", "^task:", "")] = TITLE[head .. string.gsub(it.Arg or "", "^task:", "")] or { it.Name, it.Text, it.Icon or "" } end
	end
end
local function sites(sec: any): {any}
	local list = {}
	local now = (RunState.get("Distance") or 0) :: number
	local function add(id: string, name: string, text: string, icon: string, pos: Vector3, m: Model?, acts: any)
		local s = roadSpot(sec, pos, 0)
		if s then table.insert(list, { Id = id, Name = name, Text = text, Icon = icon, Acts = acts, Far = math.floor(s.dist - now), pos = pos, m = m }) end
	end
	for _, m in sec.folder:GetChildren() do
		local t = m:IsA("Model") and TITLE[m.Name]
		if not t then continue end
		local job = string.sub(m.Name, 1, 5) == "Task_"
		local gate = job and m:GetAttribute("Gate") :: CFrame?
		add(m.Name .. ":" .. #list, t[1], t[2], t[3], if gate then gate.Position else m:GetPivot().Position, m,
			if m.Name == "Task_Tunnel" then { {"camp", "Поляна"}, {"solve", "Открыть"}, {"scene", "Сцена"} } elseif job then { {"camp", "Поляна"}, {"solve", "Открыть"} } elseif string.sub(m.Name, 1, 6) == "Place_" then { {"in", if m:GetAttribute("DigAt") then "Внутрь" else "К двери"} } else nil)
	end
	if sec.campCF then add("Camp", "Camp", "Лагерь с магазином", "⛺", sec.campCF.Position, nil, nil) end
	table.sort(list, function(a, b) return a.Far < b.Far end)
	return list
end
local function sendSites(p: Player)
	local sec = RunState.admin.section()
	local out = {}
	if sec and not p:GetAttribute("InLobby") then
		for _, s in sites(sec) do table.insert(out, { Id = s.Id, Name = s.Name, Text = s.Text, Icon = s.Icon, Acts = s.Acts, Far = s.Far }) end
	end
	action:FireClient(p, "here", out)
end
local function toSite(p: Player, id: string, act: string?)
	local sec = RunState.admin.section()
	if not sec or p:GetAttribute("InLobby") then return end
	for _, s in sites(sec) do
		if s.Id ~= id then continue end
		if act == "in" and s.m then enter(p, s.m)
		elseif act and s.m then
			local spot = sledFar(s.pos, 420) and roadSpot(sec, s.pos, 290)
			if spot then go(p, sec, spot) end
			taskAct(p, s.m, act)
		elseif s.m and s.m:FindFirstChild("Pad") then toPlace(p, sec, s.m, s.Name)
		else
			local spot = roadSpot(sec, s.pos, 130)
			if spot then go(p, sec, spot, s.pos + Vector3.yAxis * 6) end
		end
		return
	end
	tell(p, "It is not on this road any more", "warn")
end

---------------------------------------------------------------- помощь
local function clock(h: number): () -> () return function() workspace:SetAttribute("DebugClock", h) end end
local function crew(): {Player}
	local list = {}
	for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") then table.insert(list, q) end end
	return list
end
local function setGod(p: Player, on: boolean)
	p:SetAttribute("AdminGod", if on then true else nil)
	local c = p.Character
	local ff = c and c:FindFirstChild("AdminShield")
	if ff and not on then ff:Destroy() end
end
task.spawn(function()
	while true do
		task.wait(0.5)
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if not p:GetAttribute("AdminGod") or not c then continue end
			p:SetAttribute("Warmth", Config.Warmth.Max); p:SetAttribute("Heat", 0)
			local hum = c:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
			if not c:FindFirstChild("AdminShield") then
				local ff = Instance.new("ForceField"); ff.Name = "AdminShield"; ff.Visible = false; ff.Parent = c
			end
		end
	end
end)
local TOOL: {[string]: (Player) -> ()} = {
	god = function(p)
		local on = not p:GetAttribute("AdminGod")
		setGod(p, on)
		tell(p, if on then "God mode is on" else "God mode is off", "good")
	end,
	-- обучение новичка на экране админа (Tutorial); на старте детали ложатся к саням (PartsService, firstKit)
	guide = function(p)
		local on = not p:GetAttribute("AdminGuide")
		p:SetAttribute("AdminGuide", if on then true else nil)
		tell(p, if on then "Tutorial is on" else "Tutorial is off", "good")
	end,
	build = function(p) workspace:SetAttribute("DebugSled", "build"); tell(p, "The sled is built", "good") end,
	heal = function(p)
		for _, q in crew() do
			local hum = q.Character and q.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
			q:SetAttribute("Warmth", Config.Warmth.Max); q:SetAttribute("Heat", 0)
			RunState.back[q.UserId] = nil
			RunState.revive(q)
		end
		tell(p, "Everyone is warm, healthy and has all lives", "good")
	end,
	gather = function(p)
		local c = p.Character
		if not c then return end
		local at, n = c:GetPivot(), 0
		for _, q in crew() do
			if q == p or not q.Character then continue end
			n += 1
			local hum = q.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.SeatPart then hum.Sit = false; task.wait(0.4) end
			pcall(function() q:RequestStreamAroundAsync(at.Position, 2) end)
			q.Character:PivotTo(at * CFrame.Angles(0, n * 0.9, 0) * CFrame.new(0, 1, -5))
		end
		tell(p, if n > 0 then ("%d players are here"):format(n) else "Nobody else is on the road", if n > 0 then "good" else "warn")
	end,
	scrap = function(p) RunState.addScrap(100); tell(p, "+100 ⚙", "good") end,
	flakes = function(p) RunState.give(p, 100, true); tell(p, "+100 ❄", "good") end,
	fix = function(p)
		local sled = RunState.sled()
		if not sled then return end
		for slot in look().installed(sled) do look().fix(sled, slot) end
		for kind in Config.Kit.Items :: {[string]: any} do
			if sled:GetAttribute("KitIn_" .. kind) then sled:SetAttribute("KitHP_" .. kind, 100) end
		end
		look().bendAll(sled)
		tell(p, "The sled is as good as new", "good")
	end,
	fuel = function(p)
		local sled = RunState.sled()
		if sled and sled:GetAttribute("Fuel") then sled:SetAttribute("Fuel", Config.Engine.Tank); tell(p, "The tank is full", "good")
		else tell(p, "This sled has no motor with a tank", "warn") end
	end,
	hit = function() local sled = RunState.sled(); if sled then look().damage(sled, 30, nil) end end,
	strip = function(p)
		local sled = RunState.sled()
		if not sled then return end
		for slot in look().installed(sled) do look().remove(sled, slot) end
		for _, def in Config.Parts :: {[string]: any} do if type(def) == "table" then look().setHalf(sled, def.Slot, nil) end end
		tell(p, "All parts are off", "good")
	end,
	morning = clock(8), evening = clock(18),
	clean = function(p)
		local c = p.Character
		if not c then return end
		local at, n = c:GetPivot().Position, 0
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and m:IsDescendantOf(workspace) and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") and (m:GetPivot().Position - at).Magnitude < 150 then m:Destroy(); n += 1 end
		end
		tell(p, ("%d items removed"):format(n), "good")
	end,
	sled = function(p)
		if p:GetAttribute("InLobby") then tell(p, "Pick something to show first", "warn") return end
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false; task.wait(0.7) end
		RunState.admin.near(p, 1)
	end,
	clear = function()
		workspace:SetAttribute("DebugBeast", "clear"); workspace:SetAttribute("DebugWolves", "clear")
		workspace:SetAttribute("DebugDeer", "clear"); workspace:SetAttribute("DebugCrows", "clear")
	end,
	calm = function() workspace:SetAttribute("DebugEvent", "stop") end,
	day = clock(12), night = clock(22),
	restart = function(p)
		if RunState.Kind == "Lobby" and #Players:GetPlayers() > 1 then tell(p, "Other players are in this lobby", "warn") return end
		RunState.admin.restart()
	end,
}
function DO.Tool(p, item) TOOL[item.Arg](p) end
-- режим забега: дорога меняется со следующих участков. Плитка без кнопки только говорит, какой сейчас
function DO.Mode(p, _, _, opts)
	if opts.Act then RunState.set("Mode", opts.Act) end
	tell(p, ("Mode: %s, x%.1f snowflakes"):format(RunState.mode().Title, RunState.pay()), "good")
end

local BIOME: {[string]: boolean} = {}
for _, tab in List do if tab.Id == "Biomes" then for _, it in tab.Items do BIOME[it.Id] = true end end end
-- это не строит дорогу и не ждёт прошлую команду
local QUICK = { Tool = true, Mode = true, Item = true, Part = true, Role = true, Skin = true, Class = true }

-- команда окна: вкладка, строка, кнопка на плитке, местность. Всё сверяется со списком
action.OnServerEvent:Connect(function(p: Player, tabId: any, id: any, act: any, biome: any)
	if not isAdmin(p) or type(tabId) ~= "string" or type(id) ~= "string" then return end
	if tabId == "Here" and id == "list" then sendSites(p) return end
	if os.clock() - (lastAt[p] or 0) < 0.25 then return end
	lastAt[p] = os.clock()
	local function run(quick: boolean, f: () -> ())
		if busy and not quick then tell(p, "Wait, the last command is still running", "warn") return end
		if not quick then busy = true end
		local ok, err = xpcall(f, debug.traceback)
		if not quick then busy = false end
		if not ok then warn("[Admin] " .. id .. ": " .. tostring(err)); tell(p, "Error, see the console (F9)", "bad") end
	end
	if tabId == "Here" then run(false, function() toSite(p, id, if type(act) == "string" then act else nil) end) return end
	for _, tab in List do
		if tab.Id ~= tabId then continue end
		for _, item in tab.Items do
			if item.Id ~= id then continue end
			local opts: {[string]: string} = {}
			for _, a in item.Acts or {} do if a[1] == act then opts.Act = act end end
			if type(biome) == "string" and BIOME[biome] then opts.Biome = biome end
			-- помощь админки: этот забег без рекордов и разовых наград (скин и обучение ни на что не влияют)
			if item.Do ~= "Skin" and id ~= "guide" and not RunState.tainted then
				RunState.tainted = true
				tell(p, "Admin tools used: no records or first-time rewards in this run", "warn")
			end
			local quick = QUICK[item.Do] and id ~= "restart" and id ~= "build" and (item.Do == "Tool" or item.Do == "Class" or not p:GetAttribute("InLobby"))
			run(quick == true, function() DO[item.Do](p, item, tab, opts) end)
			return
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) lastAt[p] = nil end)
