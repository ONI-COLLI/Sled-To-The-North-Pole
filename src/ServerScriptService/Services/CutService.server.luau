--!strict
-- Катсцены у преград: показываем сцену один раз, когда сани подъезжают, ещё до поворота на тропу. Саму сцену рисует клиент (CutFX).
-- Останавливаться не нужно: круг закрывается на ходу, под ним сани встают. Лавина и другие события к этому месту уже стихли (EventService).
-- На это время сани стоят, а тех, кто смотрит, не морозит, не кусает и не сбивает: атрибут InScene у игрока и у саней,
-- его проверяют Warmth-, OffRoad-, Task-, OnFoot-, Beast-, Wolf-, Ragdoll-, Sled- и EventService.
-- Пропуск — голосованием: сцена кончается у всех сразу, когда нажали все, кто смотрит. Сани отпускаем, когда закончилось у всех.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunState = require(script.Parent.RunState)
local info = ReplicatedStorage:WaitForChild("RunInfo")

-- вид преграды → сколько секунд ждём зрителей, самое большее
local SCENES: {[string]: number} = { Tunnel = 28 }
-- тропа отходит за 214 до преграды. START — отсюда сцена начинается; HARD — ближе уже не ждём, пока отстанут звери; WARM — пора загружать место съёмки
local START, HARD, WARM = 340, 290, 900
local BRAKE = 0.6 -- круг закрылся: можно остановить сани

local Cut = Instance.new("RemoteEvent"); Cut.Name = "CutScene"; Cut.Parent = ReplicatedStorage:WaitForChild("Remotes")

type Held = { ff: ForceField, root: BasePart?, aboard: CFrame? }
type Hold = { sled: Model, base: BasePart, who: {[Player]: Held | boolean}, id: number, votes: {[Player]: boolean} }
local hold: Hold? = nil
local count = 0

local function rootOf(p: Player): (BasePart?, Humanoid?)
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?, c and c:FindFirstChildOfClass("Humanoid")
end
local function free(p: Player)
	local h = hold
	local a = h and h.who[p]
	if not h or not a then return end
	h.who[p] = nil
	if type(a) == "table" then
		a.ff:Destroy()
		if a.root and a.root.Parent then a.root.Anchored = false end
	end
	if p.Parent then p:SetAttribute("InScene", nil) end
end
local function stop()
	local h = hold
	if not h then return end
	for p in table.clone(h.who) do free(p) end
	hold = nil
	if h.sled.Parent then
		local s = RunState.get("State")
		if s == "Riding" or s == "Camp" then h.base.Anchored = false end
		h.sled:SetAttribute("Placing", nil); h.sled:SetAttribute("InScene", nil)
	end
end
-- сколько из тех, кто ещё смотрит, хотят пропустить. Клиент сам закончит, когда нажали все
local function tally()
	local h = hold
	if not h then return end
	local n, all = 0, 0
	for p in h.who do all += 1; if h.votes[p] then n += 1 end end
	if n > 0 then for p in h.who do Cut:FireClient(p, "votes", h.id, n, all) end end
end
local function done(p: Player)
	local h = hold
	if not h or not h.who[p] then return end
	free(p)
	local left = 0
	for _ in h.who do left += 1 end
	h.sled:SetAttribute("InScene", left)
	if left == 0 then stop() else tally() end
end
Cut.OnServerEvent:Connect(function(p, id, what)
	local h = hold
	if not h or id ~= h.id then return end
	if what ~= "skip" then done(p)
	elseif h.who[p] and not h.votes[p] then h.votes[p] = true; tally() end
end)
Players.PlayerRemoving:Connect(done)
RunState.RunReset.Event:Connect(stop)

-- в папке Wolves живут и мирные звери, и спящие: они сцене не мешают
local PEACE: {[string]: boolean} = { Deer = true, Hare = true, Fox = true, Husky = true, Seal = true, BearCub = true }
local function danger(m: Instance): Vector3?
	if not m:IsA("Model") or not m.PrimaryPart or m:GetAttribute("Dead") or PEACE[m.Name] then return nil end
	local a = m:GetAttribute("Act")
	if a == "sleep" or (m.Name == "PolarBear" and a == "sniff") then return nil end
	return m.PrimaryPart.Position
end
-- можно ли сейчас прервать игру: никто не падает, не горит, не замёрз, рядом нет зверей и беды. hard — на зверей не смотрим: в сцене они не кусают
-- стоит в кузове: место относительно саней. Пола под таким сервер не видит (кузов для людей твёрдый только у них самих)
local function onBoard(base: BasePart, root: BasePart): CFrame?
	local rel = base.CFrame:ToObjectSpace(root.CFrame)
	return if math.abs(rel.X) < 5.5 and math.abs(rel.Z) < 14 and rel.Y > 0 and rel.Y < 9 then rel else nil
end
local fellAt: {[Player]: number} = setmetatable({}, { __mode = "k" }) :: any -- только что поднялся: камера у него ещё качается, сцену он бы не увидел
local function calm(sled: Model, base: BasePart, hard: boolean): boolean
	if RunState.get("State") ~= "Riding" or base.Anchored or sled:GetAttribute("Placing") or sled:GetAttribute("Broken") then return false end
	local e = info:GetAttribute("Event")
	if e and e ~= "" then return false end
	local any = false
	local walkers: {Vector3} = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") or RunState.isOut(p) then continue end
		if p:GetAttribute("Dying") then return false end
		local root, hum = rootOf(p)
		local c = p.Character
		if not c or not root or not hum or hum.Health <= 0 then return false end
		if c:GetAttribute("Ragdolled") then fellAt[p] = os.clock() end
		if os.clock() - (fellAt[p] or -99) < 1.2 or c:GetAttribute("Frozen") or c:GetAttribute("Burning") or ((p:GetAttribute("Storm") :: number?) or 0) > 0 then return false end
		if not hum.SeatPart and (root.Anchored or (hum.FloorMaterial == Enum.Material.Air and not onBoard(base, root))) then return false end
		if not hum.SeatPart then table.insert(walkers, root.Position) end
		any = true
	end
	if not any then return false end
	if hard then return true end
	local pack = workspace:FindFirstChild("Wolves")
	for _, m in (if pack then pack:GetChildren() else {}) :: {Instance} do
		local at = danger(m)
		if not at then continue end
		if (at - base.Position).Magnitude < 150 then return false end
		for _, q in walkers do if (at - q).Magnitude < 80 then return false end end
	end
	return true
end

-- кто играет: водитель первый, за ним сидящие, потом пешие
local function castOf(): {Player}
	local list: {{any}} = {}
	for i, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") or RunState.isOut(p) then continue end
		local root, hum = rootOf(p)
		if not root or not hum or hum.Health <= 0 then continue end
		local seat = hum.SeatPart
		table.insert(list, { if not seat then 100 + i elseif seat:IsA("VehicleSeat") then 0 else i, p })
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local out = {}
	for _, a in list do table.insert(out, a[2]) end
	return out
end

local function play(m: Model, sled: Model, base: BasePart)
	count += 1
	local h: Hold = { sled = sled, base = base, who = {}, id = count, votes = {} }
	hold = h
	m:SetAttribute("CutShown", true)
	local cast = castOf()
	sled:SetAttribute("Placing", true)
	task.delay(BRAKE, function()
		if hold ~= h or not base.Parent then return end
		base.Anchored = true
		base.AssemblyLinearVelocity = Vector3.zero; base.AssemblyAngularVelocity = Vector3.zero
		-- кто стоял в кузове, приехал вместе с санями; кто успел выскочить — ждёт там, где стоит
		for p, a in h.who do
			local root, hum = rootOf(p)
			if type(a) ~= "table" or a.root or not root or not hum or hum.SeatPart or root.Anchored then continue end
			if a.aboard then root.CFrame = base.CFrame * a.aboard end
			root.AssemblyLinearVelocity = Vector3.zero
			root.Anchored = true; a.root = root
		end
	end)
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") then continue end
		local root, hum = rootOf(p)
		if table.find(cast, p) and root and hum and p.Character then
			local ff = Instance.new("ForceField"); ff.Name = "SceneShield"; ff.Visible = false; ff.Parent = p.Character
			-- сидящего не закрепляем: он приварен к саням, и они остались бы стоять
			local walk = hum.SeatPart == nil and not root.Anchored
			local aboard = if walk then onBoard(base, root) else nil
			if walk and not aboard then root.Anchored = true end
			h.who[p] = { ff = ff, root = if walk and not aboard then root else nil, aboard = aboard }
		else h.who[p] = true end
		p:SetAttribute("InScene", true)
		n += 1
	end
	sled:SetAttribute("InScene", n)
	for p in h.who do Cut:FireClient(p, m, cast, h.id, n) end
	task.delay(SCENES[m:GetAttribute("Kind") :: string], function() if hold == h then stop() end end)
end

-- преграда и поляна далеко от саней: просим загрузить их заранее, иначе в кадре будет пусто
local asked: {[Model]: number} = setmetatable({}, { __mode = "k" }) :: any
local function warm(m: Model)
	if os.clock() - (asked[m] or -99) < 9 then return end
	asked[m] = os.clock()
	for _, key in { "Gate", "Camp" } do
		local at = m:GetAttribute(key) :: CFrame?
		if not at then continue end
		for _, p in Players:GetPlayers() do
			if not p:GetAttribute("InLobby") then task.spawn(function() pcall(function() p:RequestStreamAroundAsync(at.Position, 4) end) end) end
		end
	end
end
-- кто-то уже ушёл по тропе к дому: рассказывать, что случилось и куда идти, поздно
local function strayed(m: Model, gate: CFrame): boolean
	local camp = m:GetAttribute("Camp") :: CFrame?
	local flat = Vector3.new(1, 0, 1)
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if not root or p:GetAttribute("InLobby") or RunState.isOut(p) or math.abs(gate:PointToObjectSpace(root.Position).X) < 45 then continue end
		if camp and ((camp.Position - root.Position) * flat).Magnitude < 70 then return true end
		for _, q in m:GetChildren() do
			if q.Name == "TrailPoint" and q:IsA("BasePart") and math.abs(gate:PointToObjectSpace(q.Position).X) > 45 and ((q.Position - root.Position) * flat).Magnitude < 32 then return true end
		end
	end
	return false
end

-- показать сейчас, даже повторно (админка)
;(RunState :: any).cut = function(m: Model): boolean
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if hold and sled and sled:GetAttribute("InScene") then return true end -- уже началась сама
	if hold or not sled or not base or m:GetAttribute("Solved") or not SCENES[tostring(m:GetAttribute("Kind"))] then return false end
	warm(m)
	local from = os.clock()
	while os.clock() - from < 5 and (sled:GetAttribute("Placing") or base.Anchored) do task.wait(0.1) end
	if hold or not sled.Parent or base.Anchored then return false end
	play(m, sled, base)
	return true
end

while true do
	task.wait(0.2)
	if hold then continue end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base or RunState.get("State") ~= "Riding" then continue end
	for _, m in CollectionService:GetTagged("RoadTask") do
		if not m:IsA("Model") or not SCENES[tostring(m:GetAttribute("Kind"))] or m:GetAttribute("CutShown") or m:GetAttribute("CutSkip") or m:GetAttribute("Solved") then continue end
		local gate = m:GetAttribute("Gate") :: CFrame?
		if not gate then continue end
		local d = (base.Position - gate.Position).Magnitude
		if d > WARM then continue end
		warm(m)
		if strayed(m, gate) then m:SetAttribute("CutSkip", true) continue end
		-- сани подъезжают (преграда впереди, а не за спиной)
		local quiet = calm(sled, base, d < HARD)
		if quiet and d < START and gate:PointToObjectSpace(base.Position).Z > 0 then play(m, sled, base) break end
	end
end
