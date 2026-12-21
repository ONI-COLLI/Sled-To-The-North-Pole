--!strict
-- M7: правила пешей игры. Скорость по дороге/обочине, ускоренный расход тепла,
-- возврат отставшего на свободное место. Точки интереса и рубка — отдельно:
-- им нужны места от TrackGen и теги от Opus.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)

local S = Config.OnFoot
if not S or not S.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local returnRemote = Remotes:FindFirstChild("OnFootReturn")
if not returnRemote or not returnRemote:IsA("RemoteEvent") then
	returnRemote = Instance.new("RemoteEvent")
	returnRemote.Name = "OnFootReturn"
	returnRemote.Parent = Remotes
end

-- гудок: сигналят из саней, слышат и видят все, кто вышел
local horn = Instance.new("RemoteEvent"); horn.Name = "SledHorn"; horn.Parent = Remotes
local hornAt = 0
horn.OnServerEvent:Connect(function(p: Player)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not sled or not base or not hum or not hum.SeatPart or not hum.SeatPart:IsDescendantOf(sled) then return end
	if os.clock() < hornAt then return end
	hornAt = os.clock() + S.HornCooldown
	horn:FireAllClients(base.Position)
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = {workspace:WaitForChild("Track"), workspace.Terrain}
rayParams.IgnoreWater = true

local farSince: {[Player]: number} = {}
local bestDist: {[Player]: number} = {}
local touched: {[Player]: boolean} = {}
local acc = 0

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Расстояние по горизонтали до оси дороги. Считается до отрезков между точками оси:
-- на прямых точки стоят до 200 studs друг от друга, и до ближайшей точки было бы далеко.
local function distanceToLine(spine: {{pos: Vector3, dist: number}}, pos: Vector3): number
	local px, pz = pos.X, pos.Z
	local best = math.huge
	if #spine == 1 then
		return math.sqrt((spine[1].pos.X - px) ^ 2 + (spine[1].pos.Z - pz) ^ 2)
	end
	for i = 1, #spine - 1 do
		local a, b = spine[i].pos, spine[i + 1].pos
		local abx, abz = b.X - a.X, b.Z - a.Z
		local len2 = abx * abx + abz * abz
		local t = if len2 > 0 then math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / len2, 0, 1) else 0
		local dx, dz = a.X + abx * t - px, a.Z + abz * t - pz
		local d = dx * dx + dz * dz
		if d < best then best = d end
	end
	return math.sqrt(best)
end

-- ближайшая дорога: основная или ветка развилки
local function distanceToSpine(pos: Vector3): number
	local sec = RunState.section
	if not sec or not sec.spine then return math.huge end
	local best = distanceToLine(sec.spine, pos)
	for _, side in sec.sideRoads or {} do best = math.min(best, distanceToLine(side, pos)) end
	return best
end

local function roadHalfWidth(): number
	local sec = RunState.section
	if sec and sec.biome and sec.biome.width then return sec.biome.width / 2 end
	return 30
end

local function onIce(root: BasePart): boolean
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	return hit ~= nil and hit.Instance:GetAttribute("Surface") == "Ice"
end

local function nearFire(pos: Vector3): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - pos).Magnitude <= Config.Warmth.FireRadius then return true end
	end
	return false
end

local function hasTorch(p: Player): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model")
			and m:GetAttribute("ItemId") == "Torch"
			and m:GetAttribute("Holder") == p.UserId
			and m:IsDescendantOf(workspace)
		then
			return true
		end
	end
	return false
end

local function freeSeat(sled: Model): Seat?
	for _, d in sled:GetChildren() do
		if d:IsA("Seat") and not d.Occupant and (sled:GetAttribute("Kit_Seats") ~= false or sled:GetAttribute("KitIn_" .. d.Name)) then return d end
	end
	return nil
end

local function returnToSled(p: Player, sled: Model)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local base = sled.PrimaryPart
	if not char or not hum or not base then return end
	if Ragdoll.isRagdolled(char) then Ragdoll.disable(char) end
	p:SetAttribute("Warmth", S.ReturnWarmth)
	local seat = freeSeat(sled)
	local ok = false
	if seat then
		ok = pcall(function() seat:Sit(hum) end)
	end
	if not ok then
		char:PivotTo(base.CFrame * CFrame.new(0, 4, 8))
	end
	returnRemote:FireClient(p)
	farSince[p], bestDist[p] = nil, nil
end

local function updateOne(p: Player, sled: Model, now: number)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = rootOf(p)
	if not char or not hum or not root or hum.Health <= 0 then
		farSince[p], bestDist[p] = nil, nil
		return
	end
	local seated = hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(sled)
	if seated then
		if touched[p] then hum.WalkSpeed = S.WalkSpeed; touched[p] = nil end
		p:SetAttribute("InWild", nil)
		farSince[p], bestDist[p] = nil, nil
		return
	end

	local d = distanceToSpine(root.Position)
	local half = roadHalfWidth()
	local onRoad = d <= half
	local wild = d > S.ShoulderDistance
	local want = if onRoad then S.WalkSpeed else S.WalkSpeed * S.ShoulderMul
	if RunState.get("State") ~= "Riding" then want = S.WalkSpeed end
	if onIce(root) then want = if S.IceSlide then S.IceSpeed else S.WalkSpeed end
	want *= (p:GetAttribute("CarrySlow") :: number?) or 1 -- с деталью саней в руках
	want *= (p:GetAttribute("PropSlow") :: number?) or 1 -- с тяжёлым предметом (канистра, дрова)
	-- кофе, батончик, яблоко: бегом быстрее, пока действует (PropService)
	if ((p:GetAttribute("FoodSpeedUntil") :: number?) or 0) > workspace:GetServerTimeNow() then
		want *= (p:GetAttribute("FoodSpeed") :: number?) or 1
	end
	if not char:GetAttribute("Frozen") and not Ragdoll.isRagdolled(char) then
		if hum.WalkSpeed ~= want then hum.WalkSpeed = want; touched[p] = true end
	end

	local cold = RunState.get("State") == "Riding" and not nearFire(root.Position)
	p:SetAttribute("InWild", if cold and wild then true else nil)
	if cold then
		local mul = if wild then S.WildMul else S.OnFootMul
		local target = S.DrainRiding * mul
		if hasTorch(p) then target /= (1 + S.TorchBonus) end
		local extra = math.max(0, target - Config.Warmth.DrainOnFoot)
		if extra > 0 then
			local w = (p:GetAttribute("Warmth") :: number?) or Config.Warmth.Max
			p:SetAttribute("Warmth", math.max(0, w - extra * 0.25))
		end
	end

	if RunState.get("State") ~= "Riding" then
		farSince[p], bestDist[p] = nil, nil
		return
	end
	local base = sled.PrimaryPart
	if not base then return end
	local dist = (root.Position - base.Position).Magnitude
	if dist > S.LeftBehindDistance then
		if not farSince[p] then
			farSince[p] = now
			bestDist[p] = dist
		elseif dist < (bestDist[p] or dist) - 2 then
			-- игрок приближается: отсчёт 20 секунд начинается заново
			farSince[p] = now
			bestDist[p] = dist
		elseif now - (farSince[p] :: number) >= S.LeftBehindTime then
			returnToSled(p, sled)
		end
	else
		farSince[p], bestDist[p] = nil, nil
	end
end

RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then return end
	acc = 0
	local sled = RunState.sled()
	if not sled or not sled.PrimaryPart then return end
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		updateOne(p, sled, now)
	end
end)

RunState.RunReset.Event:Connect(function()
	table.clear(farSince)
	table.clear(bestDist)
	for p in touched do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = S.WalkSpeed end
	end
	table.clear(touched)
end)

Players.PlayerRemoving:Connect(function(p)
	farSince[p], bestDist[p], touched[p] = nil, nil, nil
end)
