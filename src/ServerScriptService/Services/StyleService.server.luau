--!strict
-- M6: награда за стиль. Сервер сам считает полёт, близкий проезд, чистый заезд
-- и занос; клиент только показывает надпись. При Config.Style.Enabled = false
-- модуль не создаёт ни remote, ни соединений.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)

local S = Config.Style
if not S or not S.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local existing = Remotes:FindFirstChild("StyleReward")
local reward: RemoteEvent
if existing and existing:IsA("RemoteEvent") then
	reward = existing
else
	reward = Instance.new("RemoteEvent")
	reward.Name = "StyleReward"
	reward.Parent = Remotes
end

local Track = workspace:WaitForChild("Track")
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = {Track, workspace.Terrain}
rayParams.IgnoreWater = true

local sectionSpent = 0
local lastCrashDist = 0
local airStart: number? = nil
local airStartPos: Vector3? = nil
local nearMissed: {[Instance]: boolean} = {}
local pendingNear: {[Instance]: number} = {}
local lastNear = 0
local driftTime = 0
local lastDrift = 0
local nearClock = 0
local wasRiding = false

local function players(): {Player}
	return Players:GetPlayers()
end

local function distance(): number
	return (RunState.get("Distance") :: number?) or 0
end

local function sledBase(): BasePart?
	local sled = RunState.sled()
	return sled and sled.PrimaryPart
end

local function groundHit(pos: Vector3): RaycastResult?
	return workspace:Raycast(pos, Vector3.new(0, -14, 0), rayParams)
end

local function award(amount: number, text: string)
	amount = math.floor(amount + 0.5)
	if amount <= 0 then return end
	local left = S.CapPerSection - sectionSpent
	if left <= 0 then return end
	amount = math.min(amount, left)
	sectionSpent += amount
	for _, p in players() do
		if p:GetAttribute("Spectating") then continue end -- не едет: за трюки не платим и не пишем
		-- сколько дали на самом деле: предел участка мог урезать, геймпасс x2 — удвоить
		local got = RunState.scaled(amount)
		if p.Character and p.Character:FindFirstChildOfClass("Humanoid") then got = RunState.give(p, amount) end
		reward:FireClient(p, text:format(got), got)
	end
end

local function resetAir()
	airStart, airStartPos = nil, nil
end

local function resetSection()
	sectionSpent = 0
	lastCrashDist = distance()
	table.clear(nearMissed)
	table.clear(pendingNear)
	lastNear, driftTime, lastDrift, nearClock = 0, 0, 0, 0
	resetAir()
end

-- Полёт: сани выше 6 studs над дорогой дольше 2 секунд.
local function updateAir(base: BasePart, now: number)
	local hit = groundHit(base.Position)
	local height = if hit then (base.Position - hit.Position).Magnitude else 99
	if height > S.AirTime.Height then
		if not airStart then
			airStart = now
			airStartPos = base.Position
		end
		return
	end
	if not airStart or not airStartPos then return end
	local t = now - airStart
	if t >= S.AirTime.MinTime then
		local flat = (base.Position - airStartPos) * Vector3.new(1, 0, 1)
		local flakes = math.floor(flat.Magnitude / S.AirTime.StudsPerFlake)
		if flakes > 0 then
			award(flakes, "AIR TIME +%d ❄")
		end
	end
	resetAir()
end

-- Близкий проезд: сани прошли рядом с препятствием и уехали дальше без аварии.
-- Награда даётся после проезда, а не на подлёте: иначе её получал бы и тот, кто врезался.
local NEAR_SLED_HALF = 4 -- полуширина саней: расстояние считается от их центра
local NEAR_PASSED = 8    -- на столько дальше порога сани считаются проехавшими

local function boxDistance(inst: Model, base: BasePart): number
	local cf, size = inst:GetBoundingBox()
	local lp = cf:PointToObjectSpace(base.Position)
	local clamped = Vector3.new(
		math.clamp(lp.X, -size.X / 2, size.X / 2),
		math.clamp(lp.Y, -size.Y / 2, size.Y / 2),
		math.clamp(lp.Z, -size.Z / 2, size.Z / 2)
	)
	return (lp - clamped).Magnitude
end

local function updateNearMiss(base: BasePart, now: number, speed: number)
	local near = S.NearMiss.Distance + NEAR_SLED_HALF
	for _, tag in {"Obstacle", "Barrier"} do
		for _, inst in CollectionService:GetTagged(tag) do
			if nearMissed[inst] or not inst:IsA("Model") or not inst:IsDescendantOf(workspace) then continue end
			local d = boxDistance(inst, base)
			if pendingNear[inst] then
				if d > near + NEAR_PASSED then
					pendingNear[inst] = nil
					nearMissed[inst] = true
					if speed >= S.NearMiss.MinSpeed and now - lastNear >= S.NearMiss.Cooldown then
						lastNear = now
						award(S.NearMiss.Reward, "NEAR MISS +%d ❄")
					end
				end
			elseif d <= near and speed >= S.NearMiss.MinSpeed then
				pendingNear[inst] = now
			end
		end
	end
end

-- авария рядом с препятствием: за него награды уже не будет
local function cancelNear()
	for inst in pendingNear do nearMissed[inst] = true end
	table.clear(pendingNear)
end

-- Занос: боковая скорость на льду дольше 1.5 секунд.
local function updateDrift(base: BasePart, now: number, dt: number, speed: number)
	local hit = groundHit(base.Position)
	local onIce = hit ~= nil and hit.Instance:GetAttribute("Surface") == "Ice"
	local v = Vector3.new(base.AssemblyLinearVelocity.X, 0, base.AssemblyLinearVelocity.Z)
	local look = Vector3.new(base.CFrame.LookVector.X, 0, base.CFrame.LookVector.Z)
	if look.Magnitude > 0.01 then look = look.Unit end
	local lateral = (v - look * v:Dot(look)).Magnitude
	if onIce and speed >= S.Drift.MinSpeed and lateral >= S.Drift.MinLateral then
		driftTime += dt
		if driftTime >= S.Drift.MinTime and now - lastDrift >= S.Drift.Cooldown then
			lastDrift = now
			driftTime = 0
			award(S.Drift.Reward, "DRIFT +%d ❄")
		end
	else
		driftTime = 0
	end
end

local function updateCleanRun()
	local d = distance()
	while d - lastCrashDist >= S.CleanRun.Distance do
		lastCrashDist += S.CleanRun.Distance
		award(S.CleanRun.Reward, "CLEAN RUN +%d ❄")
	end
end

RunState.SledCrashed.Event:Connect(function()
	lastCrashDist = distance()
	cancelNear()
end)

RunState.StageCompleted.Event:Connect(function()
	resetSection()
end)

RunState.RunReset.Event:Connect(function()
	sectionSpent, lastCrashDist = 0, 0
	table.clear(nearMissed)
	table.clear(pendingNear)
	lastNear, driftTime, lastDrift, nearClock = 0, 0, 0, 0
	wasRiding = false
	resetAir()
end)

RunService.Heartbeat:Connect(function(dt)
	if RunState.get("State") ~= "Riding" then
		wasRiding = false
		resetAir()
		driftTime = 0
		return
	end
	if not wasRiding then
		-- старт с базового лагеря: не начислять «чистый заезд» за пропущенные километры
		wasRiding = true
		lastCrashDist = distance()
	end
	local base = sledBase()
	if not base then
		resetAir()
		return
	end

	local now = os.clock()
	local speed = base.AssemblyLinearVelocity.Magnitude
	updateAir(base, now)
	updateDrift(base, now, dt, speed)
	updateCleanRun()

	nearClock += dt
	if nearClock >= 0.15 then
		nearClock = 0
		updateNearMiss(base, now, speed)
	end
end)
