--!strict
-- Сани: владение физикой, аварии, урон, починка, стояночный тормоз.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ragdoll = require(script.Parent.RagdollService)
local RunState = require(script.Parent.RunState)
local DataService = require(script.Parent.DataService)
local Monetization = require(script.Parent.MonetizationService)
local C = Config.Crash
local CB = Config.ClassBonus
local Remotes = ReplicatedStorage.Remotes

local function classOf(p: Player?): string
	return if p then (p:GetAttribute("Class") :: string?) or "Rider" else "Rider"
end

local function seatsOf(sled: Model): {Seat | VehicleSeat}
	local list = {}
	for _, d in sled:GetChildren() do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then table.insert(list, d) end
	end
	return list
end

local function eject(seat: Seat | VehicleSeat): Model?
	local hum = seat.Occupant
	if not hum then return nil end
	local w = seat:FindFirstChild("SeatWeld")
	if w then w:Destroy() end
	hum.Sit = false
	return hum.Parent :: Model
end

local function setupSled(sled: Instance)
	if not sled:IsA("Model") or not sled:IsDescendantOf(workspace) then return end
	local base = sled.PrimaryPart
	local driverSeat = sled:FindFirstChild("DriverSeat")
	if not base or not driverSeat or not driverSeat:IsA("VehicleSeat") then return end
	local drive = base:FindFirstChild("Drive") :: VectorForce
	local turn = base:FindFirstChild("Turn") :: Torque
	local conns: {RBXScriptConnection} = {}
	if sled:GetAttribute("MaxHP") == nil then sled:SetAttribute("MaxHP", Config.Sled.BaseHP) end
	if sled:GetAttribute("HP") == nil then sled:SetAttribute("HP", sled:GetAttribute("MaxHP")) end
	sled:SetAttribute("Broken", false)
	if sled:GetAttribute("SpeedMul") == nil then sled:SetAttribute("SpeedMul", 1) end
	if sled:GetAttribute("SteerMul") == nil then sled:SetAttribute("SteerMul", 1) end

	local function updateOwner()
		drive.Force = Vector3.zero
		turn.Torque = Vector3.zero
		if base.Anchored or not base:IsDescendantOf(workspace) then return end
		local hum = driverSeat.Occupant
		local player = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if player then
			base:SetNetworkOwner(player)
			sled:SetAttribute("Driver", player.UserId)
		else
			base:SetNetworkOwner(nil)
			sled:SetAttribute("Driver", nil)
		end
	end
	table.insert(conns, base:GetPropertyChangedSignal("Anchored"):Connect(updateOwner))

	-- детектор аварий: резкая потеря скорости по направлению движения
	local history: {{t: number, v: Vector3}} = {}
	local immuneUntil = 0
	local lastMass = base.AssemblyMass
	local function settle(dur: number)
		history = {}
		immuneUntil = math.max(immuneUntil, time() + dur)
	end
	sled:GetAttributeChangedSignal("Teleported"):Connect(function() settle(1) end)

	for _, seat in seatsOf(sled) do
		table.insert(conns, seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			-- посадка/высадка меняет массу и скорость саней — это не авария
			settle(0.5)
			local hum = seat.Occupant
			-- ragdoll или замёрзший игрок не садится, в сломанные сани тоже нельзя
			if hum and (Ragdoll.isRagdolled(hum.Parent :: Model) or sled:GetAttribute("Broken")) then
				task.defer(eject, seat)
				return
			end
			if seat == driverSeat then updateOwner() end
		end))
	end
	updateOwner()

	-- починка
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RepairPrompt"; prompt.ActionText = "Repair"; prompt.ObjectText = "Broken sled"
	prompt.HoldDuration = 2; prompt.MaxActivationDistance = 14; prompt.RequiresLineOfSight = false
	prompt.Enabled = false; prompt.Parent = base

	local smoke = Instance.new("Smoke")
	smoke.Name = "BrokenSmoke"; smoke.Color = Color3.fromRGB(80, 80, 80); smoke.Opacity = 0.4
	smoke.RiseVelocity = 6; smoke.Size = 3; smoke.Enabled = false; smoke.Parent = base

	local function setBroken(b: boolean)
		sled:SetAttribute("Broken", b)
		prompt.Enabled = b
		smoke.Enabled = b
		if b then
			for _, seat in seatsOf(sled) do eject(seat) end
			base.AssemblyLinearVelocity = Vector3.zero
		end
	end
	-- урон извне (волки): HP дошло до нуля — сани сломаны
	sled:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = sled:GetAttribute("HP") :: number?
		if hp and hp <= 0 and not sled:GetAttribute("Broken") then setBroken(true) end
	end)
	local function repair(fraction: number)
		local maxHp = sled:GetAttribute("MaxHP") :: number
		sled:SetAttribute("HP", math.ceil(maxHp * fraction))
		setBroken(false)
	end
	prompt.Triggered:Connect(function(player)
		if not sled:GetAttribute("Broken") then return end
		local mech = classOf(player) == "Mechanic"
		if RunState.spendScrap(Config.Sled.RepairCost) then
			local amount = if mech then CB.MechanicRepair else Config.Sled.RepairAmount
			repair(amount)
			Remotes.Notify:FireAllClients(("%s repaired the sled to %d%%%s"):format(player.DisplayName, amount * 100, if mech then " (Mechanic)" else ""), "good")
		else
			-- без металлолома: аварийная починка, чтобы забег не заканчивался сразу
			local amount = if mech then CB.MechanicEmergency else Config.Sled.EmergencyRepair
			repair(amount)
			Remotes.Notify:FireAllClients(("%s patched the sled (no scrap: only %d%% HP)"):format(player.DisplayName, amount * 100), "warn")
		end
	end)
	Monetization.setRepairHandler(function(player)
		if not sled.Parent or not sled:GetAttribute("Broken") then return false end
		repair(1)
		Remotes.Notify:FireAllClients(player.DisplayName .. " fixed the sled instantly", "good")
		return true
	end)

	local function crash(impact: number, preVel: Vector3, forced: boolean?)
		settle(C.ImmunityTime)
		sled:SetAttribute("LastImpact", math.floor(impact + 0.5))
		local dmg = math.min(impact * C.DamagePerImpact, C.MaxDamage)
		local driverHum = driverSeat.Occupant
		if classOf(driverHum and Players:GetPlayerFromCharacter(driverHum.Parent)) == "Stuntman" then dmg *= CB.StuntmanDamage end
		-- отвал принимает лобовой удар на себя (лавина бьёт сзади — forced)
		local plow = sled:GetAttribute("PlowDamageMul") :: number?
		if plow and not forced and preVel:Dot(base.CFrame.LookVector) > preVel.Magnitude * 0.5 then dmg *= plow end
		local hp = math.max(0, (sled:GetAttribute("HP") :: number) - dmg)
		sled:SetAttribute("HP", math.floor(hp + 0.5))

		local fwd = Vector3.new(preVel.X, math.max(preVel.Y, 0), preVel.Z) * C.EjectForwardMul
		local right = base.CFrame.RightVector
		local riders: {Model} = {}
		for _, seat in seatsOf(sled) do
			local char = eject(seat)
			if char then table.insert(riders, char) end
		end
		for _, char in riders do
			local side = right * ((math.random() * 2 - 1) * C.EjectSide)
			Ragdoll.enable(char, fwd + Vector3.yAxis * C.EjectUp + side)
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local startPos = root and root.Position
			local player = Players:GetPlayerFromCharacter(char)
			local ragTime = if classOf(player) == "Stuntman" then C.RagdollTime * CB.StuntmanRagdoll else C.RagdollTime
			Ragdoll.recover(char, ragTime, C.RagdollMax, function()
				if not char.Parent then return end
				if player and root and startPos then
					local flat = (root.Position - startPos) * Vector3.new(1, 0, 1)
					local studs = math.floor(flat.Magnitude + 0.5)
					Remotes.FlightResult:FireClient(player, studs)
					DataService.recordFlight(player, studs)
				end
			end)
		end
		Remotes.CrashHappened:FireAllClients(base.Position, impact, #riders)
		RunState.SledCrashed:Fire(impact, preVel)
		if hp <= 0 then setBroken(true) end
	end

	table.insert(conns, RunState.ForceCrash.Event:Connect(function(impact: number, vel: Vector3)
		if sled.Parent and not sled:GetAttribute("Broken") then crash(impact, vel, true) end
	end))
	table.insert(conns, RunService.Heartbeat:Connect(function()
		local now = time()
		local v = base.AssemblyLinearVelocity
		if base.Anchored then history = {}; return end

		-- стояночный тормоз: без водителя сани не укатываются со склона
		if not driverSeat.Occupant then
			local up = base.CFrame.UpVector
			local g = Vector3.new(0, -workspace.Gravity, 0)
			local gSlope = g - up * g:Dot(up)
			drive.Force = -(gSlope + v * Config.Sled.ParkingBrake) * base.AssemblyMass
			turn.Torque = -base.AssemblyAngularVelocity * base.AssemblyMass * 40
		end
		local mass = base.AssemblyMass
		if math.abs(mass - lastMass) > 0.5 then
			lastMass = mass
			settle(0.5)
		end
		table.insert(history, {t = now, v = v})
		while #history > 0 and now - history[1].t > C.ImpactWindow do table.remove(history, 1) end
		if now < immuneUntil or sled:GetAttribute("Broken") then return end
		local worst, preVel = 0, v
		for _, s in history do
			local sp = s.v.Magnitude
			if sp > 5 then
				local dir = s.v / sp
				local loss = sp - v:Dot(dir)
				if loss > worst then worst, preVel = loss, s.v end
			end
		end
		if worst >= C.MinImpact then crash(worst, preVel) end
	end))

	sled.Destroying:Connect(function()
		for _, c in conns do c:Disconnect() end
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)
