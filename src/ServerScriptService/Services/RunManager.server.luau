--!strict
-- Забег: посадка → участок → лагерь → следующий участок ... бесконечно (на 100 км — Северный полюс).
-- Участки строит TrackGen во время игры: следующий — пока команда едет по текущему.
-- Дорога непрерывная: новый участок начинается на выезде из лагеря, пройденный удаляется за спиной.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local DataService = require(script.Parent.DataService)
local Ragdoll = require(script.Parent.RagdollService)
local Stats = require(script.Parent.Stats)
local SledLook = require(script.Parent.SledLook)
local RunSave = require(script.Parent.RunSave)
local TrackGen = require(ServerStorage:WaitForChild("TrackGen"))
local R = Config.Run
local T = Config.Track
local Remotes = ReplicatedStorage.Remotes

local Track = workspace:WaitForChild("Track")
local StartArea = Track:WaitForChild("StartArea")
local template = ServerStorage:WaitForChild("SledTemplate") :: Model
local sledStart = (StartArea:WaitForChild("SledStart") :: BasePart).CFrame
local START = Vector3.new(0, 1500, 0)
local StartCamp = require(ServerStorage:WaitForChild("StartCamp"))
local TaskSites = require(ServerStorage:WaitForChild("TaskSites"))
StartCamp.camp(CFrame.new(START), StartArea)
-- лобби далеко за спиной старта: там выбирают роли и сани и собирают группу (PartyService).
-- InLobby на игроке — он там и в забеге не участвует. На сервере забега (RunState.Kind = Run) лобби не строим
local LOBBY = CFrame.new(START + Vector3.new(0, 0, 1500))
local ON_RUN = RunState.Kind == "Run"
local lobbySpawn = LOBBY
do
	-- старая лавка из места: её заменили лавки лобби
	local hub = workspace:FindFirstChild("Hub")
	if hub then hub:Destroy() end
	if ON_RUN then
		local pad = workspace:FindFirstChildOfClass("SpawnLocation")
		if pad then pad.CFrame = sledStart * CFrame.new(12, 0, 4) end
	else
		lobbySpawn = require(ServerStorage:WaitForChild("LobbyCamp")).build(LOBBY)
	end
end
-- дорога идёт по огромному кольцу (длина ~75 км) и постоянно спускается: координаты не уходят далеко от центра
local RING = 12000
local CENTER = START + Vector3.new(RING, 0, 0)
-- дорога уходит далеко вниз: Workspace.FallenPartsDestroyHeight в месте выставлен -50000

type Checkpoint = { cf: CFrame, dist: number, tol: number }
type Section = { folder: Folder, index: number, biome: any, startCF: CFrame, checkpoints: {Checkpoint}, spine: {{pos: Vector3, dist: number}},
	startDist: number, endDist: number, endTrigger: BasePart, parking: CFrame, final: boolean }
local sections: {[number]: Section} = {}
RunState.sections = sections
local building: {[number]: boolean} = {}
local gen: any = nil
local runRng = Random.new()
local biomes: {string} = {}
local generation = 0 -- чтобы участок прошлого забега, достраиваемый после сброса, выбрасывался

local lastCp: Checkpoint? = nil
local nextCpIdx = 1
local spineIdx = 1
local runDist = 0
local nextMilestone = T.Milestone
-- заказ админки: какой участок построить первым. Такой забег в рекорды игроков не идёт
local showing: any = nil
local nextShow: any = nil
local boardStart: number? = nil
local brokenSince: number? = nil
local frozenSince: number? = nil
local runStart = 0
local prevTriggerZ: number? = nil
local ending = false
local launchAt: number? = nil
-- водитель нажал «вперёд» на старте (os.clock)
local wantGo: number? = nil
local startRun = Instance.new("RemoteEvent"); startRun.Name = "StartRun"; startRun.Parent = Remotes
startRun.OnServerEvent:Connect(function(p: Player)
	if p:GetAttribute("InLobby") then return end -- из лобби забег не начинают: его двор старта стоит на том же сервере
	if workspace:GetAttribute("GateNeed") and not workspace:GetAttribute("GateOpen") then return end -- друзья ещё на экране загрузки (LoadGate, не дольше минуты)
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	-- resumed = 0: поездку ещё не открыли (TripService), хозяин в пути. Тронуться сейчас — её уже не восстановить
	if RunState.resumed ~= 0 and seat and seat:IsA("VehicleSeat") and seat.Name == "DriverSeat" then wantGo = os.clock() end
end)
local startStage = 1 -- с какого участка начинается забег (1 или базовый лагерь)
local lens: {[number]: number} = {}
local CAMP_MSG = "Camp: warm up, open crates, upgrade the sled at the workbench"
-- лагерь необязательный: проехал — едешь дальше, остановил сани внутри — включается режим лагеря
local campZone: CFrame? = nil
local slowSince: number? = nil
local function inCamp(pos: Vector3): boolean
	if not campZone then return false end
	local lp = campZone:PointToObjectSpace(pos)
	return math.abs(lp.X) < 92 and lp.Z < 110 and lp.Z > -105 and math.abs(lp.Y) < 30
end

----------------------------------------------------------------
local function notifyAll(text: string, kind: string?) Remotes.Notify:FireAllClients(text, kind or "info") end
local function getSled(): Model? return RunState.sled() end
local function current(): Section? return sections[RunState.get("Stage") :: number] end

local function seatsOf(sled: Model): {Seat | VehicleSeat}
	local list = {}
	for _, d in sled:GetChildren() do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then table.insert(list, d) end
	end
	return list
end
local function ejectAll(sled: Model)
	for _, seat in seatsOf(sled) do
		local w = seat:FindFirstChild("SeatWeld"); if w then w:Destroy() end
		if seat.Occupant then seat.Occupant.Sit = false end
	end
end
local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
-- место у саней, где под ногами земля: на рваной дороге сбоку может быть провал
local standRay = RaycastParams.new()
standRay.FilterType = Enum.RaycastFilterType.Include; standRay.FilterDescendantsInstances = { Track, workspace.Terrain }; standRay.RespectCanCollide = true
local function standAt(base: BasePart, x: number, z: number): Vector3
	for _, o in { Vector3.new(x, 4, z), Vector3.new(-x, 4, z), Vector3.new(0, 4, 18), Vector3.new(0, 4, -20) } do
		local at = (base.CFrame * CFrame.new(o)).Position
		local hit = workspace:Raycast(at, Vector3.yAxis * -13, standRay)
		if hit then return at end
	end
	return base.Position + Vector3.yAxis * 6 -- вокруг пусто: прямо в сани
end
local function teleportNearSled(p: Player, i: number?)
	local sled = getSled()
	local c = p.Character
	if not sled or not c or not sled.PrimaryPart then return end
	if Ragdoll.isRagdolled(c) then Ragdoll.disable(c) end
	local k = i or math.random(1, 4)
	local side = if k % 2 == 0 then 1 else -1
	-- по двое с каждой стороны; пятый–восьмой — вторым рядом подальше от саней
	c:PivotTo(CFrame.new(standAt(sled.PrimaryPart, side * (7 + (k - 1) // 4 * 4), ((k - 1) % 4 - 1.5) * 4)) * CFrame.Angles(0, select(2, sled.PrimaryPart.CFrame:ToOrientation()), 0))
	-- телом владеет игрок: если он в тот же миг вставал после падения, у него осталось старое место (в яме). Проверяем и ставим снова
	task.spawn(function()
		for _ = 1, 4 do
			task.wait(0.6)
			local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local base = sled.PrimaryPart
			local hum = c:FindFirstChildOfClass("Humanoid")
			if p.Character ~= c or not root or not base or not hum or hum.Health <= 0 or hum.SeatPart then return end
			if root.Position.Y > base.Position.Y - 60 then return end
			if Ragdoll.isRagdolled(c) then Ragdoll.disable(c); task.wait(0.2) end
			c:PivotTo(CFrame.new(standAt(base, side * 7, 0)))
		end
	end)
end
local function toLobby(p: Player, i: number?)
	p:SetAttribute("InLobby", true)
	local c = p.Character
	if not c then return end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hum then hum.Sit = false end
	if Ragdoll.isRagdolled(c) then Ragdoll.disable(c) end
	local k = i or math.random(1, 4)
	c:PivotTo(lobbySpawn * CFrame.new((k - 2.5) * 5, 0, 0))
end
local leaving: {[Player]: boolean} = {}
local function leaveLobby(p: Player, i: number?)
	if leaving[p] then return end
	leaving[p] = true
	task.spawn(function()
		local sled = getSled()
		if sled and sled.PrimaryPart then
			pcall(function() p:RequestStreamAroundAsync((sled.PrimaryPart :: BasePart).Position, 3) end) -- снег у саней должен загрузиться раньше игрока
		end
		p:SetAttribute("InLobby", nil)
		teleportNearSled(p, i)
		Stats.first(p, "Arrived")
		leaving[p] = nil
	end)
end
RunState.LeaveLobby.Event:Connect(function(list: {Player})
	for i, p in list do leaveLobby(p, i) end
end)
-- гибель: игрок появится снова у саней через несколько секунд
local function die(p: Player, text: string)
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or p:GetAttribute("InLobby") or p:GetAttribute("InScene") then return end
	if p:GetAttribute("AdminGod") then hum.Sit = false; teleportNearSled(p) return end
	hum.Sit = false;
	(c :: Model):SetAttribute("DeathCause", text) -- для счётчика гибелей
	hum.Health = 0
	notifyAll(("☠ %s %s"):format(p.DisplayName, text), "bad")
end
local function placeSled(sled: Model, cf: CFrame, anchored: boolean)
	local base = sled.PrimaryPart :: BasePart
	base.Anchored = true
	-- отцепленный прицеп лежит в модели саней, но с ними не переезжает
	local hitch = sled:FindFirstChild("Part_Hitch")
	local alone = if hitch and sled:GetAttribute("TrailerHitched") == false then hitch:FindFirstChild("TrailerBody") :: BasePart? else nil
	local stay = alone and alone.CFrame
	sled:PivotTo(cf)
	if alone and stay and hitch then (hitch :: Model):PivotTo(stay * alone.CFrame:ToObjectSpace((hitch :: Model):GetPivot())) end
	base.AssemblyLinearVelocity = Vector3.zero
	base.AssemblyAngularVelocity = Vector3.zero
	sled:SetAttribute("Teleported", os.clock())
	if not anchored then
		sled:SetAttribute("Placing", true)
		task.delay(0.4, function()
			if sled.Parent and (RunState.get("State") == "Riding" or RunState.get("State") == "Camp" or launchAt) then base.Anchored = false end
			sled:SetAttribute("Placing", nil)
		end)
	end
end
local function spawnSled(again: boolean?): Model
	for _, s in workspace:GetChildren() do
		if s.Name == "Sled" and s:IsA("Model") then ejectAll(s); s:Destroy() end
	end
	local sled = template:Clone()
	sled.Name = "Sled"
	if again then sled:SetAttribute("Rebuilt", true) end
	sled:SetAttribute("SpeedMul", 1)
	sled:SetAttribute("SteerMul", 1)
	sled:PivotTo(sledStart)
	;(sled.PrimaryPart :: BasePart).Anchored = true
	sled.Parent = workspace
	return sled
end

---------------------------------------------------------------- участки
-- бесконечный режим: полюса на дороге нет. Полюс, заказанный админкой, строится всегда
local function endless(): boolean return RunState.mode().NoPole == true and not (showing and showing.final) end
local function biomeFor(i: number): string
	if biomes[i] then return biomes[i] end
	if i == 1 then
		-- первый участок тоже случайный (без каньона с мостами — он сложный для начала)
		local first = {"Forest", "Taiga", "Frozen", "Rocky"}
		biomes[i] = first[runRng:NextInteger(1, #first)]
		return biomes[i]
	end
	-- обычная и необычная местность чередуются, без повторов, пока не пройдены все; у полюса — рождественская долина
	if not endless() and (i - 1) * (T.SectionLength[1] + T.SectionLength[2]) / 2 > T.FinishDistance - 7000 then biomes[i] = "Candy" return "Candy" end
	local list = if i % 2 == 0 then TrackGen.STRANGE else TrackGen.ORDER
	local seen: {[string]: number} = {}
	for k = 1, i - 1 do local b = biomeFor(k); seen[b] = (seen[b] or 0) + 1 end
	local least = math.huge
	for _, b in list do least = math.min(least, seen[b] or 0) end
	local pool = {}
	for _, b in list do if (seen[b] or 0) == least and b ~= biomes[i - 1] then table.insert(pool, b) end end
	if #pool == 0 then pool = list end
	biomes[i] = pool[runRng:NextInteger(1, #pool)]
	return biomes[i]
end

-- длины участков заранее: чтобы знать, с какого метра начинается базовый лагерь
local function lenFor(i: number): number
	if not lens[i] then
		lens[i] = if i == 1 then T.FirstLength + runRng:NextInteger(-200, 400) else runRng:NextInteger(T.SectionLength[1], T.SectionLength[2])
	end
	return lens[i]
end
local function estStart(i: number): number
	local d = 0
	for k = 1, i - 1 do d += lenFor(k) end
	return d
end
-- базовые лагеря, открытые игроку (1 = старт с 0 км)
local function startOptions(p: Player?): {number}
	local best = if p then DataService.bestStage(p) else 0
	local list = {1}
	local s = 1 + T.StartEvery
	while estStart(s) < T.FinishDistance - 6000 do
		if best >= s - 1 then table.insert(list, s) end
		s += T.StartEvery
	end
	return list
end

-- Старый участок, который ещё строился при сбросе, сам убирает за собой. Новый забег стартует на том же месте,
-- поэтому ждёт, пока он закончит: иначе уборка стёрла бы новую землю.
local working: {[number]: number} = {} -- забег -> сколько участков сейчас строится
local function enter(myGen: number)
	local function stale()
		for g in working do if g ~= myGen then return true end end
		return false
	end
	while stale() do task.wait() end
	working[myGen] = (working[myGen] or 0) + 1
end
local function leave(myGen: number)
	local n = (working[myGen] or 1) - 1
	working[myGen] = if n > 0 then n else nil
end

-- большие места (Config.Landmarks): каждое один раз за забег, на участке, куда попал его километр
local landmarksDone: {[string]: number} = {} -- место -> на каком участке стоит
local function landmarkFor(i: number, startDist: number, len: number): any
	local LC = Config.Landmarks
	if not LC.Enabled then return nil end
	if showing and i == startStage then return if showing.landmark then {Id = showing.landmark, Km = 0} else nil end
	-- для проверок из Studio: workspace.DebugLandmarks = "FrozenFalls,Icebreaker" — по одному на участок с первого
	local dbg = if game:GetService("RunService"):IsStudio() then workspace:GetAttribute("DebugLandmarks") else nil
	if type(dbg) == "string" and dbg ~= "" then
		local id = string.split(dbg, ",")[i - startStage + 1]
		return if id then {Id = id, Km = 0} else nil
	end
	for _, d in LC.List do
		-- без полюса большие места повторяются каждые 100 км
		local lap = if endless() then (startDist + len) // T.FinishDistance else 0
		local id = if lap > 0 then ("%s#%d"):format(d.Id, lap) else d.Id
		local at = d.Km * 1000 + lap * T.FinishDistance
		if not landmarksDone[id] and at < startDist + len - 500 and at > startDist - 1500 then
			return if lap > 0 then {Id = d.Id, Km = at / 1000, Key = id} else d
		end
	end
	return nil
end

-- обязательная задача каждые EveryKm (Config.Tasks). Порядок видов один и тот же (TaskSites), а дом, тропа, звери и находка
-- зависят от номера забега: он растёт у хозяина поездки с каждым новым забегом и лежит в сохранении
local spin: number? = nil
local function newSpin(): number
	local id = workspace:GetAttribute("TripOwner")
	local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	if not p then
		for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") then p = q break end end
	end
	return if p then DataService.nextSpin(p) else runRng:NextInteger(0, 839)
end
local blocks: {[number]: number} = {} -- отметка (1 — 12 км, 2 — 24 км…) -> на каком участке её преграда; 0 — уже позади
local function taskFor(i: number, landmark: any, final: boolean, startDist: number, len: number): any
	local TC = Config.Tasks
	if not TC.Enabled or final or landmark then return nil end
	local hot = TrackGen.BIOMES[biomeFor(i)].hot ~= nil
	-- для проверок из Studio: workspace.DebugTasks = "IceWall,PowerGate:Gas:Rope:Yeti" — по одной на участок с первого;
	-- после вида можно назвать дом, тропу и зверя (TaskSites)
	local dbg = if game:GetService("RunService"):IsStudio() then workspace:GetAttribute("DebugTasks") else nil
	if type(dbg) == "string" and dbg ~= "" then
		local id = string.split(dbg, ",")[i - startStage + 1]
		if not id then return nil end
		local kind, want = string.match(id, "^(%w+):?(.*)$")
		return {Kind = kind, At = 420, Plan = TaskSites.plan(kind :: string, runRng:NextInteger(1, 8), runRng:NextInteger(0, 839), biomeFor(i), hot, want)}
	end
	if showing and i == startStage then return nil end
	local reach = startDist + len - TC.Tail -- досюда на этом участке можно поставить
	local mark = 0
	while true do
		mark += 1
		local at = TaskSites.meters(mark, endless())
		if at > reach then
			-- на следующем участке большое место: ставим здесь, в конце. Последнюю перед полюсом — и заметно раньше: дальше ей места уже не будет
			local early = if not endless() and mark == #TaskSites.ORDER then 4000 else TC.Early
			if blocks[mark] or at > reach + early or not landmarkFor(i + 1, startDist + len, lenFor(i + 1)) then return nil end
		end
		-- позади или отстала слишком далеко
		if blocks[mark] or at < startDist - T.SectionLength[2] * TC.Late then continue end
		local kind = TaskSites.kindAt(mark)
		if hot and TaskSites.COLD[kind] then continue end -- подождёт участка похолоднее
		blocks[mark] = i
		local n = spin or newSpin()
		spin = n
		return {Kind = kind, At = math.clamp(at - startDist, TC.Head, len - TC.Tail), Plan = TaskSites.plan(kind, mark, n, biomeFor(i), hot)}
	end
end

RunState.biomeId = biomeFor
local function hasCamp(i: number): boolean return i % T.CampEvery == 0 end
-- Черта старта: пока сани её не проехали, забег не начался (State = Waiting: не мёрзнут, волков нет, метры не идут).
-- Просто полоса краски поперёк дороги
local LINE = 60 -- studs дороги от начала участка
local function paintLine(sec: any)
	local wide = sec.biome.width or 40
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { sec.folder }
	local at = START - Vector3.zAxis * LINE
	local hit = workspace:Raycast(at + Vector3.yAxis * 30, Vector3.yAxis * -80, rp)
	if not hit then return end
	local up = hit.Normal
	local back = (Vector3.zAxis - up * up.Z).Unit
	local cf = CFrame.fromMatrix(hit.Position + up * 0.03, up:Cross(back), up, back)
	local n = math.max(6, math.floor(wide / 4))
	for k = 1, n do
		local s = Instance.new("Part"); s.Name = "StartLine"
		s.Size = Vector3.new(wide / n, 0.08, 4)
		s.CFrame = cf * CFrame.new((k - 0.5) * wide / n - wide / 2, 0, 0)
		s.Color = if k % 2 == 0 then Color3.fromRGB(240, 240, 236) else Color3.fromRGB(196, 48, 40)
		s.Material = Enum.Material.SmoothPlastic; s.Anchored = true; s.CastShadow = false
		s.CanCollide = false; s.CanQuery = false; s.CanTouch = false
		s.Parent = sec.folder
	end
end
local function crossedLine(pos: Vector3): boolean
	return pos.Z < START.Z - LINE or (pos - START).Magnitude > 170 -- съехали мимо дороги: тоже поехали
end

-- ширина дороги участка с учётом режима
local function widthFor(i: number): number return TrackGen.width(biomeFor(i), TrackGen.knobs(i, RunState.mode().Road, RunState.diff(i))) end
local function buildSection(i: number)
	if sections[i] or building[i] then return end
	local prev = sections[i - 1]
	if i > startStage and not prev then return end
	if prev and (prev :: any).fork then return end -- предыдущий участок ещё ждёт выбора на развилке
	building[i] = true
	local myGen = generation
	local startDist = if prev then prev.endDist else estStart(i)
	local len = lenFor(i)
	-- участок с Северным полюсом (после него дорога продолжается)
	local final = not endless() and startDist < T.FinishDistance and startDist + len + 400 >= T.FinishDistance
	if final then len = math.max(600, T.FinishDistance - startDist - 160) end
	-- новый участок начинается ровно там, где кончился предыдущий (выезд из лагеря)
	local origin = if prev then (prev :: any).endPos else START
	local yaw = if prev then (prev :: any).endYaw else 0
	local lm = if final then nil else landmarkFor(i, startDist, len)
	local spec = if i == startStage then showing else nil
	local job = taskFor(i, lm, final, startDist, len)
	enter(myGen)
	if myGen ~= generation then leave(myGen) return end
	local ok, res = pcall(function()
		return gen.build({ index = i, origin = origin, yaw = yaw, center = CENTER, ring = RING, continued = prev ~= nil,
			startDist = startDist, length = len, final = final, biome = biomeFor(i), parent = Track, platform = false, landmark = lm, task = job,
			nextWidth = widthFor(i + 1), startW = if prev then (prev :: any).endW else nil, mode = RunState.mode(), cancelled = function() return myGen ~= generation end,
			camp = final or hasCamp(i) or (spec ~= nil and spec.camp == true), show = spec, campNo = i // T.CampEvery, afterCamp = prev ~= nil and (prev :: any).campCF ~= nil,
			nextBiome = biomeFor(i + 1), prevBiome = if i > startStage then biomeFor(i - 1) else nil,
			difficulty = RunState.diff(i) })
	end)
	if myGen ~= generation then
		if ok then TrackGen.clearTerrain(res); (res :: any).folder:Destroy() end
		leave(myGen)
		return
	end
	leave(myGen)
	building[i] = nil
	if not ok then warn("[RunManager] section build failed: " .. tostring(res)) return end
	sections[i] = res :: any
	if i == startStage then paintLine(res) end
	if lm then landmarksDone[lm.Key or lm.Id] = i end
end

-- остаток участка от выбранной дороги: до лагеря включительно
local function buildTail(sec: any, road: any)
	local i, myGen, fk = sec.index, generation, sec.fork
	local from = road.cursor.dist
	if road.wolves then table.remove(fk.wolfAts, 1) end
	local deadEnds = {}
	for _, r in fk.roads do if r ~= road then table.insert(deadEnds, r.cursor) end end
	for _ = 1, 3 do
		enter(myGen)
		local ok, res = pcall(function()
			return gen.build({ index = i, origin = road.cursor.P, yaw = road.cursor.yaw, center = CENTER, ring = RING, continued = true,
				startDist = from, length = math.max(700, fk.endAt - from), final = false, biome = biomeFor(i), parent = sec.folder, platform = false,
				nextWidth = widthFor(i + 1), mode = RunState.mode(), cursor = road.cursor, deadEnds = deadEnds, wolfAts = fk.wolfAts, cancelled = function() return myGen ~= generation end,
				camp = hasCamp(i), campNo = i // T.CampEvery, nextBiome = biomeFor(i + 1),
				difficulty = RunState.diff(i) })
		end)
		if myGen ~= generation then
			if ok then TrackGen.clearTerrain(res); res.folder:Destroy() end
			leave(myGen)
			return
		end
		leave(myGen)
		if ok then
			for _, p in res.spine do table.insert(sec.spine, p) end
			for _, c in res.checkpoints do table.insert(sec.checkpoints, c) end
			for _, q in res.roadSpans do table.insert(sec.roadSpans, q) end
			for _, b in res.terrain do table.insert(sec.terrain, b) end
			for _, key in {"endDist", "endTrigger", "parking", "endPos", "endYaw", "campCF", "endW"} do sec[key] = res[key] end
			sec.fork = nil
			if RunState.section == sec and hasCamp(i) then RunState.set("CampAt", math.floor(sec.endDist)) end -- до выбора дороги конец был примерный
			buildSection(i + 1)
			return
		end
		warn("[RunManager] road after the fork failed: " .. tostring(res))
		task.wait(0.5)
	end
end

-- развилка: как только сани проехали начало одной из дорог, она становится продолжением участка
local function chooseRoad(sec: any, pos: Vector3)
	local fk = sec.fork
	if not fk or fk.chosen then return end
	local best, bestAlong, bestRoad = math.huge, 0, nil
	for _, road in fk.roads do
		for k = 1, #road.pts - 1 do
			local a, b = road.pts[k], road.pts[k + 1]
			local ab = (b.pos - a.pos) * Vector3.new(1, 0, 1)
			local ap = (pos - a.pos) * Vector3.new(1, 0, 1)
			local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 0.01), 0, 1)
			local d = (ap - ab * t).Magnitude
			if d < best then best, bestAlong, bestRoad = d, a.dist + (b.dist - a.dist) * t - road.pts[1].dist, road end
		end
	end
	-- едут целиной мимо обеих дорог: в конце считаем выбранной ближнюю
	if not bestRoad or bestAlong < 60 or (best > 80 and bestAlong < 450) then return end
	fk.chosen = bestRoad
	for k = 2, #bestRoad.pts do table.insert(sec.spine, bestRoad.pts[k]) end
	for _, c in bestRoad.cps do table.insert(sec.checkpoints, c) end
	sec.endPos = bestRoad.cursor.P
	task.spawn(buildTail, sec, bestRoad)
end

local function clearSections()
	for _, sec in sections do TrackGen.clearTerrain(sec) end
	for _, c in Track:GetChildren() do
		if c.Name:sub(1, 8) == "Section_" then c:Destroy() end
	end
	table.clear(sections)
	table.clear(building)
end

----------------------------------------------------------------
local leg = { total = 0, own = {} :: {[number]: number} } -- путь от прошлого лагеря: весь и с кем он проехан (UserId)
local fled: {[number]: boolean} = {} -- вышли в беде и потеряли жизнь: скажем, когда вернутся
local function reset()
	leg.total = 0; table.clear(leg.own); table.clear(fled)
	ending = false
	if RunState.resumed then startStage = 1 end -- продолжение после вылета закончилось: новый забег с самого начала
	Stats.newRun()
	generation += 1
	RunState.section = nil
	clearSections()
	table.clear(biomes)
	table.clear(lens)
	table.clear(landmarksDone)
	table.clear(blocks)
	spin = nil
	showing = nextShow
	nextShow = nil
	RunState.admin.calm = if showing and showing.calm then showing.stage else nil -- на этом участке ничего случайного: ни событий, ни зверей
	runRng = Random.new()
	gen = TrackGen.new(runRng:NextInteger(1, 2 ^ 30))
	RunState.resetValues()
	for _, p in Players:GetPlayers() do p:SetAttribute("Spectating", nil) end -- новый забег: все снова живы (BodyService)
	RunState.tainted = showing ~= nil
	-- выбранный старт сохраняется между забегами, если кто-то на сервере его открыл
	local valid = startStage == 1
	for _, p in Players:GetPlayers() do
		if table.find(startOptions(p), startStage) then valid = true end
	end
	if not valid then startStage = 1 end
	if showing then
		if showing.final then
			local s = 1
			while estStart(s) + lenFor(s) + 400 < T.FinishDistance do s += 1 end
			showing.stage = s
		end
		startStage = showing.stage
		biomes[startStage] = showing.biome
		if showing.len and not showing.final then lens[startStage] = showing.len end
	end
	RunState.set("Stage", startStage)
	RunState.set("StartStage", startStage)
	RunState.set("StartDist", estStart(startStage))
	RunState.set("Distance", 0)
	RunState.set("Biome", "")
	spawnSled()
	lastCp, nextCpIdx, spineIdx, boardStart, brokenSince, frozenSince, prevTriggerZ = nil, 1, 1, nil, nil, nil, nil
	campZone, slowSince = nil, nil
	launchAt = nil
	runDist = 0
	nextMilestone = T.Milestone
	for i, p in Players:GetPlayers() do task.delay(0.5, if ON_RUN or (showing and not p:GetAttribute("InLobby")) then teleportNearSled else toLobby, p, i) end
	RunState.RunReset:Fire()
	RunState.set("Message", if Config.Kit.Enabled then "Build the sled: carry the runners and seats to it" else "Get in the sled!")
	task.spawn(buildSection, startStage)
end

-- для проверок из Studio: workspace:SetAttribute("DebugStage", 27) — начать с этого участка (последний — полюс)
-- смена старта (только пока ждём посадку): участок строится заново
local function setStart(s: number, biome: string?)
	if RunState.get("State") ~= "Waiting" or launchAt or (s == startStage and not biome) then return end
	if biome then biomes[s] = biome end
	startStage = s
	generation += 1
	clearSections()
	RunState.set("Stage", s)
	RunState.set("StartStage", s)
	RunState.set("StartDist", estStart(s))
	task.spawn(buildSection, s)
end

-- сколько жизней осталось; start — выезд: говорим и тому, у кого все целы
local function tellLives(p: Player, start: boolean?)
	local left = R.Lives - (RunState.down[p.UserId] or 0)
	if left == 1 then
		Remotes.Notify:FireClient(p, "Last life! " .. (if #Players:GetPlayers() == 1 then "Die and the run is over" else "Die and you become a ghost"), "bad")
	elseif start and left > 1 then
		Remotes.Notify:FireClient(p, ("You have %d lives for the whole trip"):format(left), "warn")
	end
end

local function depart()
	local sled = getSled()
	if not sled or not sled.PrimaryPart then return end
	local stage = RunState.get("Stage") :: number
	local sec = sections[stage]
	if not sec then
		-- участок ещё строится: пробуем снова на следующем тике, пока водитель сидит
		RunState.set("Message", "Building the road ahead...")
		task.spawn(buildSection, stage)
		wantGo = os.clock()
		return
	end
	local fromStart = RunState.get("State") == "Waiting"
	if fromStart then
		runStart = os.clock()
		runDist = sec.startDist
		RunState.set("Distance", math.floor(runDist))
		nextMilestone = (math.floor((RunState.resumed or sec.startDist) / T.Milestone) + 1) * T.Milestone
		if stage > 1 and not RunState.resumed then
			RunState.addScrap((stage - 1) * T.StartScrapPerStage)
			notifyAll(("Starting from %.0f km! +%d ⚙ scrap for upgrades"):format(sec.startDist / 1000, (stage - 1) * T.StartScrapPerStage), "good")
		end
	end
	boardStart = nil
	launchAt = nil
	prevTriggerZ = nil
	lastCp, nextCpIdx, spineIdx = nil, 1, 1
	RunState.set("Deadline", 0)
	-- из лагеря едем дальше по той же дороге: сани никуда не переносятся
	RunState.section = sec
	RunState.set("State", "Riding")
	sled.PrimaryPart.Anchored = false
	RunState.set("Message", "")
	RunState.set("Biome", sec.biome.Title)
	-- цель забега: одной строкой при выезде
	if fromStart then
		RunState.set("CampAt", estStart(math.ceil(stage / T.CampEvery) * T.CampEvery + 1)) -- до первого лагеря (Tutorial)
		local goal = if endless() then "Ride as far as you can: every 10 km pays more snowflakes"
			else ("Reach the North Pole: %d snowflakes, %d more if you never die"):format(RunState.scaled(Config.Rewards.Finish), RunState.scaled(Config.Rewards.NoDeath))
		RunState.set("Message", goal)
		for _, p in Players:GetPlayers() do if not p:GetAttribute("InLobby") then tellLives(p, true) end end
		task.delay(9, function() if RunState.get("Message") == goal then RunState.set("Message", "") end end)
	end
	notifyAll(("Section %d: %s"):format(stage, sec.biome.Title), "stage")
	task.spawn(buildSection, stage + 1)
end

---------------------------------------------------------------- свои километры
local RW = Config.Rewards
-- сколько метров игрок проехал с санями сам. Не больше, чем проехали сани
local function ownOf(p: Player): number return math.min(RunState.own[p.UserId] or 0, runDist) end
local function biomeNow(): string? return RunState.get("Biome") end
local STEPS = { {1, "1 km"}, {10, "10 km"}, {30, "30 km"}, {50, "50 km"}, {70, "70 km"} }
-- разовые награды за отметки пути
local function checkMarks(p: Player)
	local km = ownOf(p) / 1000
	for _, s in STEPS do if km >= s[1] then Stats.step(p, s[2]) end end
	if RunState.tainted then return end
	for _, m in RW.Marks do
		if km < m[1] then break end
		if DataService.takeMark(p, tostring(m[1])) then
			local got = RunState.give(p, m[2], true)
			Remotes.Notify:FireClient(p, ("Your first %d km! +%d ❄"):format(m[1], got), "stage")
		end
	end
end
-- ближайшая ещё не полученная отметка: показываем в итогах
local function nextMark(p: Player): {number}?
	for _, m in RW.Marks do
		if not DataService.hasMark(p, tostring(m[1])) then return m end
	end
	if endless() or DataService.hasMark(p, "Pole") then return nil end
	if RunState.get("State") == "Finished" and not RunState.mode().Pole then return nil end -- полюс в Easy не в счёт, но до него уже доехали
	return { T.FinishDistance / 1000, RunState.scaled(RW.Finish) + (if RunState.mode().Pole then RW.FirstPole else 0) }
end
-- сани проехали step метров: их засчитываем тем, кто едет или идёт рядом
local function addOwn(pos: Vector3, step: number)
	leg.total += step
	for _, p in Players:GetPlayers() do
		-- выбывший смотрит за друзьями: он в игре, за лагерь ему платят как раньше
		if p:GetAttribute("Spectating") and not p:GetAttribute("InLobby") then leg.own[p.UserId] = (leg.own[p.UserId] or 0) + step continue end
		local root = rootOf(p)
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if p:GetAttribute("InLobby") or not root or not hum or hum.Health <= 0 or (root.Position - pos).Magnitude > 200 then continue end
		if not RunState.own[p.UserId] then Stats.step(p, "Departed") end
		if not RunState.bestWas[p.UserId] then RunState.bestWas[p.UserId] = DataService.bestDistance(p) end
		RunState.own[p.UserId] = (RunState.own[p.UserId] or 0) + step
		leg.own[p.UserId] = (leg.own[p.UserId] or 0) + step
		checkMarks(p)
	end
end
-- гибель и уход из забега: счётчики, и кто ушёл замёрзшим
local function inRun(p: Player): boolean
	local st = RunState.get("State")
	return (st == "Riding" or st == "Camp") and not p:GetAttribute("InLobby")
end
local fallAt: {[Player]: number} = setmetatable({}, { __mode = "k" }) :: any -- когда летел с убивающей скоростью
local trouble: {[Player]: string} = setmetatable({}, { __mode = "k" }) :: any -- "ice" — замёрз, "fire" — горит
-- жизнь потрачена: гибель идёт в счёт, а вернётся игрок холодным
local function spend(p: Player): number
	local n = (RunState.deaths[p.UserId] or 0) + 1
	RunState.deaths[p.UserId] = n
	local soft = RunState.mul("Back") -- в Easy возвращаются теплее
	local back = math.floor(math.clamp((p:GetAttribute("Warmth") :: number?) or 100, R.Back.Min[math.min(n, #R.Back.Min)] * soft, R.Back.Max * soft))
	RunState.back[p.UserId] = back
	if not p:GetAttribute("AdminGod") then RunState.down[p.UserId] = (RunState.down[p.UserId] or 0) + 1 end
	RunState.charged[p] = true
	return back
end
local function died(p: Player, char: Model)
	if not inRun(p) then return end
	local back = spend(p)
	if RunState.isOut(p) then
		p:SetAttribute("Spectating", true)
		notifyAll(("☠ %s is out of lives"):format(p.DisplayName), "bad")
	else
		Remotes.Notify:FireClient(p, ("You will come back cold: %d warmth. Eat or find a fire!"):format(back), "warn")
	end
	local cause = (char:GetAttribute("DeathCause") :: string?) or (if char:GetAttribute("Burning") then "heat" elseif p:GetAttribute("Storm") and (((p:GetAttribute("Warmth") :: number?) or 100) <= 0 or RunState.get("Hot")) then "far from the road" else "other")
	Stats.event(p, "Death", ownOf(p) / 1000, biomeNow(), cause)
	if RunState.deathScene then RunState.deathScene(p, char) end -- последним: сцене нужно знать, осталась ли жизнь
end
-- вышел за миг до верной гибели (летит в пропасть, добивает метель, горит) или замёрзшим: жизнь всё равно потрачена,
-- иначе выход лечит лучше друга. Замёрз один — платит не жизнью, а запасным костром (TripService.lost).
-- Тела в этот миг уже нет, поэтому помним, что с ним было. Второй вызов подряд ничего не меняет
function RunState.quit(p: Player)
	local now = os.clock()
	if RunState.closing or not inRun(p) or RunState.isOut(p) or p:GetAttribute("AdminGod") or RunState.charged[p] then return end
	local ice = trouble[p] == "ice"
	if ice then RunState.cold[p.UserId] = true end
	local alone = true
	for _, q in Players:GetPlayers() do if q ~= p and not q:GetAttribute("InLobby") and not RunState.isOut(q) then alone = false end end -- призрак не отогреет
	if now - (fallAt[p] or -99) < 2 or trouble[p] == "fire" or (ice and not alone)
		or (p:GetAttribute("Storm") and ((p:GetAttribute("Warmth") :: number?) or 100) <= 0) then
		local id = p.UserId
		RunState.before[id] = { t = now, down = RunState.down[id], deaths = RunState.deaths[id], warmth = (p:GetAttribute("Warmth") :: number?) or 100 }
		spend(p)
		fled[id] = true
		notifyAll(("%s left in trouble: that cost a life"):format(p.DisplayName), "bad")
	end
end
Players.PlayerRemoving:Connect(function(p)
	local got = RunState.earned[p]
	if got then Stats.earned(p, got, (p:GetAttribute("Snowflakes") :: number?) or 0, "Run left"); RunState.earned[p] = nil end
	if not inRun(p) then RunState.keepWarmth(p) return end
	RunState.quit(p)
	if not RunState.isOut(p) then RunState.gone[p.UserId] = os.clock() end
	local frozen = RunState.cold[p.UserId] == true
	RunState.keepWarmth(p)
	if not RunState.tainted then DataService.recordDistance(p, math.floor(ownOf(p))) end
	Stats.event(p, "LeftRun", ownOf(p) / 1000, biomeNow(), (if frozen then "frozen" elseif (RunState.deaths[p.UserId] or 0) > 0 then "after dying" else "alive") .. " " .. RunState.modeId())
end)

local function showResults(success: boolean, reason: string?)
	local stage = RunState.get("Stage") :: number
	local team = {} -- вся группа на экране итогов: у выбывших снежинка расколота
	for _, p in Players:GetPlayers() do
		if not p:GetAttribute("InLobby") then table.insert(team, { name = p.DisplayName, out = not success and RunState.isOut(p) }) end
	end
	for _, p in Players:GetPlayers() do
		local before = RunState.bestWas[p.UserId] or DataService.bestDistance(p)
		local mark = if RunState.tainted then nil else nextMark(p)
		Stats.earned(p, RunState.earned[p] or 0, (p:GetAttribute("Snowflakes") :: number?) or 0, if success then "Run finished" else "Run failed")
		if inRun(p) or success then Stats.event(p, "RunOver", ownOf(p) / 1000, biomeNow(), (if success then "pole " else "froze ") .. RunState.modeId()) end
		Remotes.RunResult:FireClient(p, {
			nextKm = mark and mark[1], nextFlakes = mark and mark[2],
			success = success,
			reason = reason,
			stages = (if success then stage else stage - 1) // T.CampEvery,
			distance = math.floor(runDist),
			totalDistance = if endless() then nil else T.FinishDistance,
			mode = RunState.modeId(), mul = RunState.pay(),
			best = math.max(math.floor(ownOf(p)), before),
			record = not success and not RunState.tainted and before > 0 and math.floor(ownOf(p)) > before,
			team = team,
			earned = RunState.earned[p] or 0,
			time = math.floor(os.clock() - runStart),
			restartAt = workspace:GetServerTimeNow() + (if success then R.RestartDelay - R.FinishShow else 10), -- часы сервера: кто ещё грузится, получит это позже
		})
		RunState.earned[p] = nil -- уже посчитано: выход из игры не запишет второй раз
		if not RunState.tainted then DataService.recordDistance(p, math.floor(ownOf(p))) end
		DataService.saveNow(p)
	end
end

local reset2: () -> () -- reset объявлен выше; имя нужно только для порядка чтения
local function finishRun(stage: number)
	if ending then return end
	ending = true
	RunState.set("State", "Finished")
	RunState.set("Message", "You reached the North Pole!")
	RunState.set("Deadline", 0)
	for _, p in Players:GetPlayers() do
		if RunState.tainted then break end
		DataService.recordStage(p, stage)
		DataService.recordDistance(p, math.floor(ownOf(p)))
	end
	RunState.StageCompleted:Fire(stage)
	-- сани сами останавливаются, все выходят и гуляют у дома Санты
	task.spawn(function()
		local sled = getSled()
		local base = sled and sled.PrimaryPart
		if not sled or not base then return end
		local t0 = os.clock()
		while os.clock() - t0 < 7 and base.AssemblyLinearVelocity.Magnitude > 5 do task.wait(0.2) end
		if not sled.Parent or RunState.get("State") ~= "Finished" then return end
		base.Anchored = true
		ejectAll(sled)
	end)
	local g = generation -- админка могла уже начать другой забег
	task.delay(R.FinishShow, function() if RunState.get("State") == "Finished" and g == generation then showResults(true) end end)
	task.delay(R.RestartDelay, function()
		if g ~= generation then return end
		if ON_RUN and RunState.BackToLobby:Invoke() then return end
		reset2()
	end)
end

local function completeStage(stage: number)
	local sec = sections[stage]
	local sled = getSled()
	if sec and sec.final then
		-- Северный полюс: большая награда и конец забега
		runDist = math.max(runDist, T.FinishDistance)
		notifyAll("North Pole reached!", "stage")
		-- платим за свой путь: иначе выгодно приехать к другу ради одного финиша
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("InLobby") then continue end
			if RunState.tripId and not RunState.tainted and not DataService.poleOnce(p, RunState.tripId) then
				Remotes.Notify:FireClient(p, "You already got the North Pole prize for this trip", "info")
				continue
			end
			local km = ownOf(p) / 1000
			local prize = math.floor(RW.Finish * (if showing then 1 else math.clamp(km / RW.FullKm, 0, 1)))
			local first = 0
			if not RunState.tainted and km >= RW.PoleKm then
				Stats.step(p, "North Pole")
				if RunState.mode().Pole then
					DataService.recordFinish(p)
					if DataService.takeMark(p, "Pole") then first = RW.FirstPole end
				else
					Remotes.Notify:FireClient(p, "You made it! Now try Medium: that Pole gives a star and opens Endless", "info")
				end
			end
			local got = RunState.give(p, prize) + RunState.give(p, first, true)
			if not RunState.tainted and km >= RW.PoleKm and (RunState.deaths[p.UserId] or 0) == 0 then
				Remotes.Notify:FireClient(p, ("Not a single death: +%d ❄ on top!"):format(RunState.give(p, RW.NoDeath)), "stage")
			end
			Remotes.Notify:FireClient(p, if first > 0 then ("Your first North Pole! +%d ❄"):format(got) else ("+%d ❄ for the way to the North Pole"):format(got), "stage")
		end
		RunState.set("Distance", math.floor(runDist))
		finishRun(stage)
		return
	end
	local camp = sec ~= nil and (sec :: any).campCF ~= nil
	local SR = T.SectionReward
	local reward = math.min(SR[1] + (stage - 1) * SR[2], SR[3])
	reward *= T.CampEvery -- за лагерь — сразу за все участки до него
	local paid: {[Player]: number} = {}
	-- платим за свой путь: иначе можно выйти, пока друг едет, и вернуться к самому лагерю
	local function part(p: Player): number
		return if leg.total > 0 then math.min(1, (leg.own[p.UserId] or 0) / (leg.total * R.LegFull)) else 1
	end
	local short: {[Player]: boolean} = {}
	for _, p in Players:GetPlayers() do
		if camp then
			short[p] = part(p) < 1
			paid[p] = RunState.give(p, math.ceil(reward * part(p)))
		end
		if RunState.tainted or p:GetAttribute("InLobby") then continue end
		DataService.recordStage(p, stage)
		DataService.recordDistance(p, math.floor(ownOf(p)))
		if camp and ownOf(p) >= 1000 then
			Stats.step(p, "First camp")
			if DataService.takeMark(p, "Camp") then
				Remotes.Notify:FireClient(p, ("Your first camp! +%d ❄"):format(RunState.give(p, RW.FirstCamp, true)), "stage")
			end
		end
	end
	if camp then leg.total = 0; table.clear(leg.own) end
	if sec then
		-- конец участка (лагерь, стык) тоже проехан: засчитываем его всем, кто рядом с санями
		local step = sec.endDist - runDist
		runDist = math.max(runDist, sec.endDist)
		RunState.set("Distance", math.floor(runDist))
		local at = getSled()
		if at and at.PrimaryPart and step > 0 and step < 400 then addOwn(at.PrimaryPart.Position, step) end
	end
	-- сани не останавливаем: просто дальше считаем следующий участок (он начинается на выезде из лагеря)
	campZone = if sec then (sec :: any).campCF else nil
	slowSince = nil
	RunState.set("Stage", stage + 1)
	if camp then
		-- дорога всё время спускается, ниже -50000 движок удаляет детали. Продолженная поездка снова начинается наверху
		local tip = if sled and sled.PrimaryPart and sled.PrimaryPart.Position.Y < -44000 then "This is the bottom of the world: leave the game here, your trip is saved, and press Continue"
			elseif runDist < Config.Warmth.FarAt then "Warm up here: it gets colder further north" else "Stop here to warm up and upgrade the sled"
		for _, p in Players:GetPlayers() do
			Remotes.Notify:FireClient(p, ("Camp %d! +%d snowflakes%s. %s"):format(stage // T.CampEvery, paid[p] or RunState.scaled(reward), if short[p] then " for your part of the way" else "", tip), "good")
		end
	else
		notifyAll(("%s ahead. The next camp is far"):format(TrackGen.BIOMES[biomeFor(stage + 1)].Title), "stage")
	end
	RunState.StageCompleted:Fire(stage)
	local t0 = os.clock()
	while not sections[stage + 1] and os.clock() - t0 < 20 do
		task.spawn(buildSection, stage + 1)
		task.wait(0.5)
	end
	local nxt = sections[stage + 1]
	if not nxt or RunState.get("Stage") ~= stage + 1 then return end
	lastCp, nextCpIdx, spineIdx, prevTriggerZ = nil, 1, 1, nil
	RunState.section = nxt
	RunState.set("Biome", nxt.biome.Title)
	if hasCamp(stage + 1) then RunState.set("CampAt", math.floor(nxt.endDist)) end
	task.spawn(buildSection, stage + 2)
end

local function failRun(reason: string)
	if ending then return end
	ending = true
	RunState.set("State", "Failed")
	RunState.set("Message", reason)
	notifyAll(reason, "bad")
	showResults(false, reason)
	local g = generation
	task.delay(10, function()
		if g ~= generation then return end
		-- группа возвращается в лобби; не вышло уехать — новый забег на этом же сервере
		if ON_RUN and RunState.BackToLobby:Invoke() then return end
		reset()
	end)
end

-- все замёрзли в первый раз: у саней вспыхивает запасной костёр, забег продолжается
local function lastFire(sled: Model)
	RunState.lastFire = true
	local base = sled.PrimaryPart :: BasePart
	local skip: {Instance} = {sled}
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = skip
	local at = base.CFrame * CFrame.new(11, 0, 0)
	local hit = workspace:Raycast(at.Position + Vector3.yAxis * 12, Vector3.new(0, -60, 0), rp)
	RunState.LightFire:Fire(if hit then hit.Position else at.Position - Vector3.yAxis * 2, R.LastFire.Time)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") then continue end
		p:SetAttribute("Warmth", R.LastFire.Warmth) -- оттаивание делает WarmthService
		Stats.event(p, "CrewFroze", ownOf(p) / 1000, biomeNow(), "saved by the fire")
	end
	notifyAll("Everyone froze! Your only spare fire saved you. Next time the run is over", "warn")
end

local function resetToCheckpoint(sled: Model, text: string?, fatal: boolean?, how: string?)
	local sec = current()
	if fatal then
		-- пропасть: кто сидел в санях или летел рядом с ними, погиб
		local at = (sled.PrimaryPart :: BasePart).Position
		local riders: {Player} = {}
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local seated = hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(sled)
			if root and (seated or ((root.Position - at).Magnitude < 60 and root.Position.Y < at.Y + 40)) then table.insert(riders, p) end
		end
		ejectAll(sled)
		for _, p in riders do die(p, how or "fell into the abyss") end
	end
	local cf = if lastCp then lastCp.cf else (if sec then sec.startCF else sledStart)
	placeSled(sled, cf + Vector3.new(0, -1.3, 0), false)
	SledLook.damage(sled, Config.Sled.FallPenalty, nil) -- падение бьёт случайную деталь
	if fatal then
		-- цена пропасти: одна найденная деталь пропала насовсем; голые сани теряют вещь из груза.
		-- Сорвались снова, не успев отъехать, — второй раз не берём
		local lost: string? = nil
		if os.clock() - ((sled:GetAttribute("AbyssAt") :: number?) or -99) > 20 then
			sled:SetAttribute("AbyssAt", os.clock())
			lost = SledLook.lose(sled)
			if not lost then
				local away = sled:GetAttribute("TrailerHitched") == false -- отцепленный прицеп не падал
				local cargo = {}
				for _, m in game:GetService("CollectionService"):GetTagged("Prop") do
					if m:GetAttribute("Attached") and m:IsDescendantOf(sled) and not (away and m:GetAttribute("OnTrailer")) then table.insert(cargo, m) end
				end
				if #cargo > 0 then
					local m = cargo[math.random(1, #cargo)]
					lost = (Config.Cargo.Items :: any)[m:GetAttribute("ItemId")].Title
					m:Destroy()
				end
			end
		end
		SledLook.tear(sled, R.FallTear - 1)
		notifyAll((text or "The sled fell into the abyss!") .. (if lost then (" Lost for good: %s"):format(lost) else ""), "bad")
	else
		notifyAll(text or "The sled fell off the track!", "warn")
	end
end
RunState.ReturnSled.Event:Connect(function(text: string, fatal: boolean?, how: string?)
	local sled = getSled()
	local state = RunState.get("State")
	if sled and sled.PrimaryPart and (state == "Riding" or state == "Camp") and not sled:GetAttribute("Placing") then resetToCheckpoint(sled, text, fatal, how) end
end)

-- пройденные метры: проекция саней на осевую линию участка
local function updateDistance(sec: Section, pos: Vector3)
	local sp = sec.spine
	local best, bestK, bestAlong = math.huge, spineIdx, nil :: number?
	for k = spineIdx, #sp - 1 do
		if k > spineIdx + 10 and best < 200 then break end -- рядом не нашли: сани уехали вперёд, пока участок строился
		local a, b = sp[k], sp[k + 1]
		local ab = (b.pos - a.pos) * Vector3.new(1, 0, 1)
		local ap = (pos - a.pos) * Vector3.new(1, 0, 1)
		local L2 = ab:Dot(ab)
		local t = if L2 > 0 then math.clamp(ap:Dot(ab) / L2, 0, 1) else 0
		local d = (ap - ab * t).Magnitude
		if d < best then best, bestK, bestAlong = d, k, a.dist + (b.dist - a.dist) * t end
	end
	if bestAlong and best < 200 then
		spineIdx = bestK
		if bestAlong > runDist then
			local step = bestAlong - runDist
			runDist = bestAlong
			if step < 400 then addOwn(pos, step) end -- скачок — перенос саней, а не езда
			local shown = math.floor(runDist)
			if shown ~= RunState.get("Distance") then RunState.set("Distance", shown) end
			if runDist >= nextMilestone then
				local km = math.floor(nextMilestone / 1000)
				nextMilestone += T.Milestone
				for _, p in Players:GetPlayers() do
					Remotes.Notify:FireClient(p, ("%d km! +%d snowflakes"):format(km, RunState.give(p, T.MilestoneReward)), "stage")
				end
			end
		end
	end
end

-- высота дороги рядом с санями; nil, если сани за концом участка: там дорога уже другого участка
local function nearRoad(sec: Section, pos: Vector3): number?
	local sp = sec.spine
	local best, y = math.huge, nil :: number?
	for k = 1, #sp - 1 do
		local a, b = sp[k].pos, sp[k + 1].pos
		local ab = (b - a) * Vector3.new(1, 0, 1)
		local L2 = ab:Dot(ab)
		if L2 < 0.01 then continue end
		local raw = (pos - a):Dot(ab) / L2
		local t = math.clamp(raw, 0, 1)
		local d = ((pos - a) * Vector3.new(1, 0, 1) - ab * t).Magnitude
		if d < best then
			best = d
			y = if (k == 1 and raw < 0) or (k == #sp - 1 and raw > 1) then nil else a.Y + (b.Y - a.Y) * t
		end
	end
	return y
end

----------------------------------------------------------------
-- сторож саней: место или скорость не число, либо сани разом оказались за сотни шагов — ставим обратно, где они стояли на
-- земле. Падение в пропасть сюда не попадает: оно медленнее и идёт прежним путём (tick)
local good = { base = nil :: BasePart?, cf = nil :: CFrame?, pos = nil :: Vector3?, at = 0, tp = nil :: any, back = nil :: CFrame? }
local faults = { n = 0, at = -99, report = -99, healed = -99 }
local function restoreSled(sled: Model, base: BasePart, sec: Section?, what: string)
	local now = os.clock()
	faults.n = if now - faults.at < 15 then faults.n + 1 else 1
	faults.at = now
	warn(("[SledWatch] %s; fault %d"):format(what, faults.n))
	if faults.n >= 2 then ejectAll(sled) end -- у водителя могло остаться испорченное состояние: сядет заново
	base.Anchored = true -- иначе сломанный клиент тут же перепишет место
	-- чуть выше: то же самое место до сломанного клиента не дошло бы (для сервера ничего не изменилось)
	base.CFrame = (good.cf or ((if lastCp then lastCp.cf elseif sec then sec.startCF else sledStart) + Vector3.new(0, -1.3, 0))) + Vector3.yAxis * (0.3 + 0.1 * math.random())
	-- прицеп мог сломаться вместе с санями, а сцепка помнит испорченную силу: ставим его следом и отпускаем её на миг
	local body = sled:GetAttribute("TrailerHitched") and sled:FindFirstChild("TrailerBody", true)
	local joint = base:FindFirstChild("TrailerJoint")
	if body and body:IsA("BasePart") and joint and joint:IsA("Constraint") then
		joint.Enabled = false
		body.CFrame = base.CFrame * (good.back or CFrame.new(0, 0, 14))
		body.AssemblyLinearVelocity = Vector3.zero; body.AssemblyAngularVelocity = Vector3.zero
		task.delay(0.6, function() if joint.Parent then joint.Enabled = sled:GetAttribute("TrailerHitched") == true end end)
	end
	placeSled(sled, sled:GetPivot(), false)
	good.pos = nil; good.tp = sled:GetAttribute("Teleported")
end
-- Саней больше нет: место успело уйти глубоко под карту, и движок удалил их. Раньше забег на этом зависал.
-- Собираем заново на том же месте: детали, улучшения и груз — как в последней записи (раз в 2 секунды)
local kept = { at = -99, parts = {} :: {any}, cargo = {} :: {string} }
local rebuilding = false
local function rebuildSled(sec: Section?)
	if rebuilding then return end
	rebuilding = true
	local g = generation
	local cf = good.cf or ((if lastCp then lastCp.cf elseif sec then sec.startCF else sledStart) + Vector3.new(0, -1.3, 0))
	warn("[SledWatch] building the sled again")
	task.spawn(function()
		local ok, err = pcall(function()
			local sled = spawnSled(true)
			local base = sled.PrimaryPart :: BasePart
			good.base = base; good.cf = cf; good.pos = nil
			placeSled(sled, cf * base.CFrame:ToObjectSpace(sled:GetPivot()), true)
			good.tp = sled:GetAttribute("Teleported")
			local parts = script.Parent:FindFirstChild("PartsService")
			local fit = parts and parts:FindFirstChild("RebuildSled")
			if fit and fit:IsA("BindableFunction") then fit:Invoke(table.clone(kept.parts)) end
			if g ~= generation or not sled.Parent then return end
			for id, level in table.clone(RunState.upgrades) do
				for n = 1, level do if RunState.setUpgrade then RunState.setUpgrade(id, n) end end
			end
			task.wait(0.5) -- прицеп и печка встают на место раньше груза
			if g ~= generation or not sled.Parent then return end
			RunSave.stow(base, kept.cargo)
			placeSled(sled, sled:GetPivot(), false)
			good.tp = sled:GetAttribute("Teleported")
			notifyAll("🛷 The sled is back on the road with all its parts", "good")
		end)
		if not ok then warn("[SledWatch] rebuild: " .. tostring(err)) end
		rebuilding = false
	end)
end
local function watchSled(sled: Model, base: BasePart, sec: Section?): boolean
	if good.base ~= base then good.base = base; good.cf = nil; good.pos = nil; good.tp = sled:GetAttribute("Teleported") end
	if base.Anchored or sled:GetAttribute("Placing") then good.pos = nil return false end
	local now, p, v = os.clock(), base.Position, base.AssemblyLinearVelocity
	local tp = sled:GetAttribute("Teleported")
	if tp ~= good.tp then good.tp = tp; good.pos = nil; good.cf = nil end
	local bad: string? = nil
	if not (p.Magnitude < 1e6) or not (base.CFrame.UpVector.Magnitude > 0.5) then bad = "position"
	elseif not (v.Magnitude < 1500) or not (base.AssemblyAngularVelocity.Magnitude < 500) then bad = "velocity"
	elseif good.pos and (p - good.pos).Magnitude > 400 + 1500 * (now - good.at) then bad = "jump" end
	if bad then restoreSled(sled, base, sec, bad) return true end
	good.pos = p; good.at = now
	if now - kept.at > 2 then
		kept.at = now
		local body = sled:GetAttribute("TrailerHitched") and sled:FindFirstChild("TrailerBody", true)
		local back = if body and body:IsA("BasePart") then base.CFrame:ToObjectSpace(body.CFrame) else nil
		good.back = if back and back.Position.Magnitude < 40 then back else nil
		kept.parts, kept.cargo = RunSave.sledNow(sled, base)
	end
	if base.CFrame.UpVector.Y > 0.6 and math.abs(v.Y) < 25 and workspace:Raycast(p + Vector3.yAxis, Vector3.yAxis * -7, standRay) then good.cf = base.CFrame end
	return false
end
-- водитель сообщает, что сани сломались у него (сервер может видеть их целыми)
do
	local report = Instance.new("RemoteEvent"); report.Name = "SledFault"; report.Parent = Remotes
	report.OnServerEvent:Connect(function(p: Player, what: any)
		local now = os.clock()
		local sled = getSled()
		if typeof(what) ~= "string" or not sled or not sled.PrimaryPart or sled:GetAttribute("Driver") ~= p.UserId or now - faults.report < 0.9 then return end
		local again = now - faults.report < 10
		faults.report = now
		warn("[SledFault] " .. string.sub(what, 1, 400))
		local state = RunState.get("State")
		if again and now - faults.healed > 10 and (state == "Riding" or state == "Camp") and not sled:GetAttribute("Placing") then
			faults.healed = now
			-- сбой повторился: у водителя испорчено само тело саней, с прицепом перестановка его не лечит (проверено). Собираем новые
			if kept.at > 0 and #kept.parts > 0 then rebuildSled(current())
			else restoreSled(sled, sled.PrimaryPart, current(), "driver report") end
		end
	end)
end

----------------------------------------------------------------
-- все замёрзли: запасной костёр или конец забега. true — забег провален
local function checkFrozen(sled: Model, players: {Player}, now: number): boolean
	local alive, frozen = 0, 0
	for _, p in players do
		local c = p.Character
		if c and not p:GetAttribute("InLobby") then
			alive += 1
			-- кого убивает метель, тот скоро очнётся у саней: это не конец забега.
			-- Замёрзший погиб (сани унесли его в пропасть): он тоже вот-вот вернётся
			local hum = c:FindFirstChildOfClass("Humanoid")
			if c:GetAttribute("Frozen") and not p:GetAttribute("Storm") and not (hum and hum.Health <= 0) then frozen += 1 end
		end
	end
	if alive == 0 or frozen < alive then frozenSince = nil return false end
	frozenSince = frozenSince or now
	if now - (frozenSince :: number) > R.FrozenFailTime then
		if RunState.lastFire then failRun("Everyone froze") return true end
		frozenSince = nil
		lastFire(sled)
	end
	return false
end

-- жизни кончились у всех: смотреть больше не за кем
local outSince: number? = nil
local function checkOut(players: {Player}, now: number): boolean
	local n, out, scene = 0, 0, false
	for _, p in players do
		if p:GetAttribute("InLobby") then continue end
		n += 1
		if p:GetAttribute("Spectating") then out += 1 end
		if p:GetAttribute("Dying") then scene = true end -- ещё идёт сцена гибели: итоги под ней не видно
	end
	if n == 0 or out < n or scene or RunState.awaited() then outSince = nil return false end
	outSince = outSince or now
	if now - (outSince :: number) < R.OutShow then return false end
	outSince = nil
	failRun(if n == 1 then "You have no lives left" else "Nobody has any lives left")
	return true
end

local function tick()
	local state = RunState.get("State")
	local sled = getSled()
	if not sled or not sled.PrimaryPart then
		if state == "Riding" or state == "Camp" then rebuildSled(current()) end
		return
	end
	local base = sled.PrimaryPart :: BasePart
	local now = os.clock()
	local players = Players:GetPlayers()
	local sec = current()
	if (state == "Riding" or state == "Camp") and watchSled(sled, base, sec) then return end

	if state == "Camp" then
		-- сани поехали или покинули лагерь — снова в пути
		if base.AssemblyLinearVelocity.Magnitude > 12 or not inCamp(base.Position) then
			slowSince = nil
			RunState.set("State", "Riding")
			RunState.set("Message", "")
			if sec then notifyAll(("Section %d: %s"):format(RunState.get("Stage"), sec.biome.Title), "stage") end
		end
		if checkOut(players, now) or checkFrozen(sled, players, now) then return end
	elseif state == "Waiting" then
		-- без отсчёта: водитель сел и нажал «вперёд» — едем (StartRun шлёт SledController).
		-- Нужно только переднее сиденье: без остальных деталей ехать можно, но хуже
		local built = not Config.Kit.Enabled or sled:GetAttribute("Built") == true
		local canGo = built or sled:GetAttribute("KitIn_Seat1") == true
		local driver = sled:FindFirstChild("DriverSeat") :: VehicleSeat?
		local msg = if not canGo then "Find the front seat and put it on the sled. Runners make it fast!"
			elseif not built and not (driver and driver.Occupant) then "Find the other parts, or press F to sit and go like this"
			elseif not (driver and driver.Occupant) then "Press F at the sled to sit down!"
			elseif launchAt then "Cross the line to start the run"
			elseif workspace:GetAttribute("GateNeed") and not workspace:GetAttribute("GateOpen") then "Waiting for friends to load..."
			else "Driver: press W to go!"
		if RunState.get("Message") ~= msg then RunState.set("Message", msg) end
		for _, p in players do
			if p:GetAttribute("InLobby") then continue end
			if canGo then Stats.first(p, "Front seat on") end
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(sled) then Stats.first(p, "Sat in the sled") end
		end
		if canGo and driver and driver.Occupant and wantGo and now - wantGo < 1 and not launchAt then
			-- сани отпущены, но забег начнётся только за чертой: сел случайно — ничего не случилось
			local n = RunState.get("Stage") :: number
			if sections[n] then
				wantGo = nil
				launchAt = now
				base.Anchored = false
			else
				RunState.set("Message", "Building the road ahead...")
				task.spawn(buildSection, n)
				wantGo = now
			end
		elseif launchAt and crossedLine(base.Position) then
			depart()
		end

	elseif state == "Riding" and sec then
		local pos = base.Position
		local stage = RunState.get("Stage") :: number
		if pos.Y < -49000 then failRun("You reached the very bottom of the world") return end -- ниже -50000 сани пропали бы (~470 км без остановки)
		chooseRoad(sec, pos)
		updateDistance(sec, pos)
		-- остановились в лагере → режим лагеря (костёр, верстак, ящики)
		if campZone then
			if inCamp(pos) and base.AssemblyLinearVelocity.Magnitude < 4 and not sled:GetAttribute("Broken") then
				slowSince = slowSince or now
				if now - (slowSince :: number) > 1.2 then
					slowSince = nil
					RunState.set("State", "Camp")
					RunState.set("Message", CAMP_MSG)
					return
				end
			else
				slowSince = nil
				-- лагерь далеко позади
				if (campZone :: CFrame):PointToObjectSpace(pos).Z < -400 then campZone = nil end
			end
		end
		-- пройденные участки (с их лагерем) удаляем, когда они далеко позади
		for k, old in sections do
			if k < stage and runDist > old.endDist + 700 then
				sections[k] = nil
				task.spawn(function()
					TrackGen.clearTerrain(old)
					-- вещь в руках числится на участке, где её взяли: без этого она пропадала бы вместе с ним
					for _, m in game:GetService("CollectionService"):GetTagged("Prop") do
						if m:GetAttribute("Holder") and m:IsDescendantOf(old.folder) then m.Parent = sec.folder end
					end
					old.folder:Destroy()
				end)
			end
		end
		-- лагерь / финиш (пока на развилке не выбрана дорога, лагеря у участка ещё нет)
		local trig = sec.endTrigger :: BasePart?
		local lp = if trig then trig.CFrame:PointToObjectSpace(pos) else Vector3.new(0, 0, 1e6)
		if prevTriggerZ and prevTriggerZ > 0 and lp.Z <= 0 and math.abs(lp.X) < 330 and math.abs(lp.Y) < 200 then -- лагерь можно объехать целиной
			prevTriggerZ = nil
			task.spawn(completeStage, stage)
			return
		end
		prevTriggerZ = if trig then lp.Z else nil
		-- контрольные точки (после развилки — только выбранной дороги)
		local cps = sec.checkpoints
		for k = #cps, nextCpIdx, -1 do
			local cp = cps[k]
			local l = cp.cf:PointToObjectSpace(pos)
			if l.Z <= 0 and l.Z > -250 and math.abs(l.X) < cp.tol and math.abs(l.Y) < 90 then
				lastCp = cp
				nextCpIdx = k + 1
				break
			end
		end
		local nextCp = cps[nextCpIdx]
		local refY = if nextCp then nextCp.cf.Position.Y elseif trig then trig.Position.Y else (sec :: any).endPos.Y
		-- далеко от дороги не возвращаем: там метель (OffRoadService)
		local roadY = nearRoad(sec, pos)
		local fell = pos.Y < refY - 130 or (roadY ~= nil and pos.Y < roadY - Config.Relief.FallBelow)
		if fell and not sled:GetAttribute("Placing") then resetToCheckpoint(sled, nil, true) end
		-- сломанные сани
		if sled:GetAttribute("Broken") then
			if not brokenSince then
				brokenSince = now
				RunState.set("Deadline", workspace:GetServerTimeNow() + R.RepairTimeout)
				RunState.set("Message", "Fix the cracks on the sled! Hold H at each one")
			elseif now - brokenSince > R.RepairTimeout then
				failRun("The sled broke down for good")
				return
			end
		elseif brokenSince then
			brokenSince = nil
			RunState.set("Deadline", 0)
			RunState.set("Message", "")
		end
		if checkOut(players, now) or checkFrozen(sled, players, now) then return end
		if #players == 0 then reset() return end
	end

	-- на старте ушедшие далеко возвращаются к саням. В пути никого не возвращаем: далеко от дороги и саней убивает метель
	-- (OffRoadService), на дне обрыва тоже. Ниже дна — запас на случай дыры в земле
	if state ~= "Finished" and state ~= "Failed" then
		for i, p in players do
			local root = rootOf(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if p:GetAttribute("InLobby") then
				if root and root.Position.Y < LOBBY.Position.Y - 60 then toLobby(p, i) end
				continue
			end
			if root and hum and hum.Health > 0 and not hum.SeatPart then
				local refY = if lastCp then lastCp.cf.Position.Y else base.Position.Y
				local fell = root.Position.Y < math.min(refY, base.Position.Y) - (if state == "Waiting" then 110 else 420)
				if state == "Waiting" then
					if fell or (root.Position - base.Position).Magnitude > 250 then teleportNearSled(p, i) end
				elseif fell and not leaving[p] then
					die(p, "froze to death in the blizzard")
				end
			end
		end
	end
end

----------------------------------------------------------------
local function onPlayer(p: Player)
	if not ON_RUN then p:SetAttribute("InLobby", true); Stats.first(p, "Joined the lobby") end
	-- последняя жизнь ушла на выход: тела не будет, поэтому говорим сами, когда игрок загрузится (LoadGate)
	task.spawn(function()
		if not fled[p.UserId] or not RunState.isOut(p) then return end
		local t0 = os.clock()
		while p.Parent == Players and not p:GetAttribute("OnRoad") and os.clock() - t0 < 60 do task.wait(0.3) end
		if p.Parent ~= Players or not fled[p.UserId] or not RunState.isOut(p) then return end
		fled[p.UserId] = nil
		Remotes.Notify:FireClient(p, "You left in trouble: that cost your last life. Now you are a ghost", "bad")
	end)
	p.CharacterAdded:Connect(function(char)
		RunState.charged[p] = nil; trouble[p] = nil; fallAt[p] = nil
		char:WaitForChild("HumanoidRootPart", 5)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then hum.Died:Once(function() died(p, char) end) end
		task.wait(0.1)
		if p:GetAttribute("InLobby") then toLobby(p)
		elseif RunState.get("State") == "Waiting" then leaveLobby(p) -- только приехал: сначала должен загрузиться снег у саней
		else
			local at = RunState.reviveAt[p.UserId] -- вернули аптечкой: встаёт рядом с другом
			RunState.reviveAt[p.UserId] = nil
			if at then char:PivotTo(at) else teleportNearSled(p) end
			if inRun(p) then
				if fled[p.UserId] then
					fled[p.UserId] = nil
					Remotes.Notify:FireClient(p, "You left in trouble: that cost a life", "bad")
				end
				tellLives(p)
			end
		end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(p) leaving[p] = nil end)
for _, p in Players:GetPlayers() do onPlayer(p) end

-- падение пешком: скорость перед ударом о землю решает, больно или насмерть
do
	local falling: {[Player]: number} = {}
	Players.PlayerRemoving:Connect(function(p) falling[p] = nil end)
	game:GetService("RunService").Heartbeat:Connect(function()
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if root and root.AssemblyLinearVelocity.Y < -R.FallKill then fallAt[p] = os.clock() end
			local c = p.Character
			if c and root then trouble[p] = if c:GetAttribute("Frozen") then "ice" elseif c:GetAttribute("Burning") then "fire" else nil :: any end
			if not root or not hum or hum.Health <= 0 or hum.SeatPart or p:GetAttribute("InLobby") or leaving[p] then falling[p] = nil continue end
			local vy = -root.AssemblyLinearVelocity.Y
			local was = falling[p] or 0
			if vy > was then falling[p] = vy
			elseif vy < 25 then
				falling[p] = nil
				local stunt = p:GetAttribute("Class") == "Stuntman" -- каскадёр умеет падать
				local kill = R.FallKill * (if stunt then Config.ClassBonus.StuntmanFallKill else 1)
				if was >= kill then die(p, "fell to their death")
				elseif was >= R.FallHurt then
					local hurt = (20 + 70 * math.min(1, (was - R.FallHurt) / (R.FallKill - R.FallHurt))) * (if stunt then Config.ClassBonus.StuntmanFall else 1)
					if hum.Health <= hurt and p.Character then p.Character:SetAttribute("DeathCause", "fell to their death") end
					hum:TakeDamage(hurt)
					if hum.Health <= 0 then notifyAll(("☠ %s fell to their death"):format(p.DisplayName), "bad") end
				end
			end
		end
	end)
end
reset2 = reset
if game:GetService("RunService"):IsStudio() then
	workspace:GetAttributeChangedSignal("DebugStage"):Connect(function()
		local n = workspace:GetAttribute("DebugStage")
		-- "4 Volcano" — участок 4 и местность
		if type(n) == "string" then
			local a, b = string.match(n, "^(%d+)%s*(%a*)$")
			workspace:SetAttribute("DebugStage", nil)
			if a then setStart(tonumber(a) :: number, if b ~= "" and TrackGen.BIOMES[b] then b else nil) end
		elseif type(n) == "number" then workspace:SetAttribute("DebugStage", nil); setStart(n) end
	end)
end
-- таблички выбора старта с лагеря больше нет: забег всегда начинается с 0 км

-- что записать о дороге, чтобы продолжить её на другом сервере (RunSave). Участок Stage там строится заново,
-- поэтому его место и его задача ещё не пройдены
function RunState.memo(): any
	local stage = RunState.get("Stage") :: number
	local sec = sections[stage]
	local bio: {string}, done: {string} = {}, {}
	for i = 1, stage do bio[i] = biomeFor(i) end
	for id, i in landmarksDone do if i < stage then table.insert(done, id) end end
	local block = 0 -- последняя отметка с преградой на пройденных участках
	for k, i in blocks do if i < stage then block = math.max(block, k) end end
	-- въехали в лагерь за отметку десятков километров, а снежинки за неё дадут только на выезде: пока не заплачено
	local far = if runDist >= nextMilestone then nextMilestone - 1 else math.floor(runDist)
	return { Far = far, Start = math.floor(if sec then sec.startDist else runDist), Bio = bio, Done = done, Spin = spin, Block = block }
end
-- сервер забега закрылся, а игрок вернулся: начинаем с того участка, где были (RunSave).
-- far — самое дальнее место, memo — запись с полями RunState.memo
function RunState.resume(stage: number, biome: string?, far: number, memo: any?): boolean
	if RunState.get("State") ~= "Waiting" or launchAt then return false end
	RunState.resumed = far
	if type(memo) == "table" and stage > 1 then
		-- настоящие метры: прошлые участки в сумме дают ровно начало этого
		if type(memo.Start) == "number" then
			for k = 1, stage - 1 do lens[k] = memo.Start // (stage - 1) end
			lens[stage - 1] += memo.Start % (stage - 1)
		end
		if type(memo.Bio) == "table" then
			table.clear(biomes)
			for i, id in memo.Bio do
				if not TrackGen.BIOMES[id] then break end
				biomes[i] = id
			end
		end
		table.clear(landmarksDone)
		for _, id in memo.Done or {} do landmarksDone[id] = 0 end
		spin = if type(memo.Spin) == "number" then memo.Spin else nil
		table.clear(blocks)
		-- в старых записях отметок нет: всё, что позади, считаем пройденным
		local block = if type(memo.Block) == "number" then memo.Block else (tonumber(memo.Start) or 0) // (Config.Tasks.EveryKm * 1000)
		for k = 1, block do blocks[k] = 0 end
	end
	if stage ~= startStage then setStart(stage, if biome and TrackGen.BIOMES[biome] then biome else nil) end
	return true
end

---------------------------------------------------------------- команды админки (AdminService)
RunState.admin.near = teleportNearSled
RunState.admin.section = current
function RunState.admin.restart() reset() end
-- новый забег сразу с заказанного участка: сани собраны, все едут. nil — не вышло или начали другой
function RunState.admin.show(p: Player, spec: any): any
	p:SetAttribute("InLobby", nil)
	nextShow = spec
	reset()
	local g, t0 = generation, os.clock()
	local s = spec.stage
	while g == generation and not sections[s] and os.clock() - t0 < 100 do
		if not building[s] then task.spawn(buildSection, s) end
		task.wait(0.2)
	end
	if g ~= generation or not sections[s] then return nil end
	task.wait(1.5) -- набор саней ложится на снег после участка
	workspace:SetAttribute("DebugSled", "build")
	task.wait(0.7)
	if g ~= generation then return nil end
	if RunState.get("State") == "Waiting" then depart() end
	return sections[s]
end
-- сани на это место дороги: spot = {cf, dist}. Пешие встают рядом
function RunState.admin.jump(sec: any, spot: {cf: CFrame, dist: number})
	local sled = getSled()
	if not sled or not sled.PrimaryPart then return end
	runDist = spot.dist
	nextMilestone = (math.floor(runDist / T.Milestone) + 1) * T.Milestone
	RunState.set("Distance", math.floor(runDist))
	spineIdx, prevTriggerZ, slowSince = 1, nil, nil
	lastCp, nextCpIdx = nil, 1
	for k, cp in sec.checkpoints do
		if cp.dist < spot.dist then lastCp = cp; nextCpIdx = k + 1 end
	end
	if RunState.get("State") == "Camp" then RunState.set("State", "Riding"); RunState.set("Message", "") end
	for _, p in Players:GetPlayers() do
		if not p:GetAttribute("InLobby") then task.spawn(function() pcall(function() p:RequestStreamAroundAsync(spot.cf.Position, 3) end) end) end
	end
	placeSled(sled, spot.cf + Vector3.new(0, 1.7, 0), false)
	for i, p in Players:GetPlayers() do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and not hum.SeatPart and not p:GetAttribute("InLobby") then teleportNearSled(p, i) end
	end
end

reset()
task.spawn(function()
	while true do
		task.wait(0.1)
		local ok, err = pcall(tick)
		if not ok then warn("[RunManager] " .. tostring(err)) end
	end
end)
