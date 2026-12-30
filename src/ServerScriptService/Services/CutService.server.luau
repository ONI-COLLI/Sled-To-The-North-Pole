--!strict
-- Катсцены у преград: когда группа подъехала и вокруг спокойно, показываем сцену один раз. Саму сцену рисует клиент (CutFX).
-- На это время сани стоят, а тех, кто смотрит, не морозит, не кусает и не сбивает: атрибут InScene у игрока и у саней,
-- его проверяют Warmth-, OffRoad-, Task-, OnFoot-, Beast-, Wolf-, Ragdoll-, Sled- и EventService.
-- Каждый смотрит или пропускает сам за себя; сани отпускаем, когда досмотрели все.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunState = require(script.Parent.RunState)
local info = ReplicatedStorage:WaitForChild("RunInfo")

-- вид преграды → сколько секунд ждём зрителей, самое большее
local SCENES: {[string]: number} = { Tunnel = 24 }
local NEAR, FOOT, WARM = 130, 45, 520 -- сани у преграды; пеший у преграды; за сколько просим загрузить поляну
local SLOW, STILL = 3, 0.9 -- сани почти стоят, и столько секунд подряд

local Cut = Instance.new("RemoteEvent"); Cut.Name = "CutScene"; Cut.Parent = ReplicatedStorage:WaitForChild("Remotes")

type Held = { ff: ForceField, root: BasePart? }
type Hold = { sled: Model, base: BasePart, who: {[Player]: Held | boolean}, id: number }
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
local function done(p: Player)
	local h = hold
	if not h or not h.who[p] then return end
	free(p)
	local left = 0
	for _ in h.who do left += 1 end
	h.sled:SetAttribute("InScene", left)
	if left == 0 then stop() end
end
Cut.OnServerEvent:Connect(function(p, id) if hold and id == hold.id then done(p) end end)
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
-- можно ли сейчас прервать игру: никто не падает, не горит, не замёрз, рядом нет зверей и беды
local function calm(sled: Model, base: BasePart): boolean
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
		if c:GetAttribute("Ragdolled") or c:GetAttribute("Frozen") or c:GetAttribute("Burning") or ((p:GetAttribute("Storm") :: number?) or 0) > 0 then return false end
		if not hum.SeatPart and (hum.FloorMaterial == Enum.Material.Air or root.Anchored) then return false end
		if not hum.SeatPart then table.insert(walkers, root.Position) end
		any = true
	end
	if not any then return false end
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
	local h: Hold = { sled = sled, base = base, who = {}, id = count }
	hold = h
	m:SetAttribute("CutShown", true)
	local cast = castOf()
	sled:SetAttribute("Placing", true); base.Anchored = true
	base.AssemblyLinearVelocity = Vector3.zero; base.AssemblyAngularVelocity = Vector3.zero
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") then continue end
		local root, hum = rootOf(p)
		if table.find(cast, p) and root and hum and p.Character then
			local ff = Instance.new("ForceField"); ff.Name = "SceneShield"; ff.Visible = false; ff.Parent = p.Character
			-- сидящего не закрепляем: он приварен к саням, и они остались бы стоять
			local walk = hum.SeatPart == nil and not root.Anchored
			if walk then root.Anchored = true end
			h.who[p] = { ff = ff, root = if walk then root else nil }
		else h.who[p] = true end
		p:SetAttribute("InScene", true)
		n += 1
	end
	sled:SetAttribute("InScene", n)
	for p in h.who do Cut:FireClient(p, m, cast, h.id) end
	task.delay(SCENES[m:GetAttribute("Kind") :: string], function() if hold == h then stop() end end)
end

-- поляна далеко от саней: просим загрузить её заранее, иначе последний кадр будет пустым
local asked: {[Model]: number} = setmetatable({}, { __mode = "k" }) :: any
local function warm(m: Model)
	if os.clock() - (asked[m] or -99) < 9 then return end
	asked[m] = os.clock()
	local camp = m:GetAttribute("Camp") :: CFrame?
	if not camp then return end
	for _, p in Players:GetPlayers() do
		if not p:GetAttribute("InLobby") then task.spawn(function() pcall(function() p:RequestStreamAroundAsync(camp.Position, 4) end) end) end
	end
end

-- показать сейчас, даже повторно (админка)
;(RunState :: any).cut = function(m: Model): boolean
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if hold or not sled or not base or m:GetAttribute("Solved") or not SCENES[tostring(m:GetAttribute("Kind"))] then return false end
	warm(m)
	local from = os.clock()
	while os.clock() - from < 5 and (sled:GetAttribute("Placing") or base.Anchored) do task.wait(0.1) end
	if hold or not sled.Parent or base.Anchored then return false end
	play(m, sled, base)
	return true
end

local since = 0
while true do
	task.wait(0.25)
	if hold then since = 0 continue end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base or RunState.get("State") ~= "Riding" then since = 0 continue end
	local want: Model? = nil
	for _, m in CollectionService:GetTagged("RoadTask") do
		if not m:IsA("Model") or not SCENES[tostring(m:GetAttribute("Kind"))] or m:GetAttribute("CutShown") or m:GetAttribute("Solved") then continue end
		local gate = m:GetAttribute("Gate") :: CFrame?
		if not gate then continue end
		local d = (base.Position - gate.Position).Magnitude
		if d < WARM then warm(m) end
		local near = d < NEAR
		if not near and d < WARM then
			for _, p in Players:GetPlayers() do
				local root = rootOf(p)
				if root and not p:GetAttribute("InLobby") and (root.Position - gate.Position).Magnitude < FOOT then near = true end
			end
		end
		if near then want = m end
	end
	if want and base.AssemblyLinearVelocity.Magnitude < SLOW and calm(sled, base) then
		since += 0.25
		if since >= STILL then since = 0; play(want, sled, base) end
	else since = 0 end
end
