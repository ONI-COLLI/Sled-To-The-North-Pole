--!strict
-- Детали конфетной долины на санях: беличье колесо, содовый гейзер, жвачная турель, магнит.
-- Силы для саней прикладывает клиент водителя (SledController), здесь силы бегуна, давление, выстрелы и находки.
-- Атрибуты саней: RunPower (0–1), RunEnergy (0–100), SodaPressure (0–100), TurretAim (куда смотрит, в осях Base), TurretAmmo.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CandySled = require(ReplicatedStorage.Shared:WaitForChild("CandySled"))
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local K = Config.CandyParts
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local remote = Instance.new("RemoteEvent"); remote.Name = "CandySled"; remote.Parent = Remotes

local running: {[Player]: boolean} = {} -- бегун держит W
local cranking: {[Player]: boolean} = {} -- водитель держит Shift
local energy: {[Player]: number} = {}
local swapAt = 0

local function humanoidOf(p: Player): Humanoid?
	local c = p.Character
	return if c then c:FindFirstChildOfClass("Humanoid") else nil
end
-- место игрока на санях
local function seatOf(p: Player, sled: Model): (Seat | VehicleSeat)?
	local hum = humanoidOf(p)
	local s = hum and hum.SeatPart
	return if s and s:IsDescendantOf(sled) then s :: any else nil
end
local function runSeat(sled: Model): Seat?
	local m = sled:FindFirstChild("Part_Engine")
	local s = m and m:FindFirstChild("RunSeat")
	return if s and s:IsA("Seat") then s else nil
end
local function playerIn(seat: Seat | VehicleSeat | nil): Player?
	local hum = seat and seat.Occupant
	return if hum and hum.Parent then Players:GetPlayerFromCharacter(hum.Parent) else nil
end

---------------------------------------------------------------- беличье колесо
local function unseat(hum: Humanoid)
	local s = hum.SeatPart
	local w = s and s:FindFirstChild("SeatWeld")
	if w then w:Destroy() end
	hum.Sit = false
end

-- Shift у пассажира: забраться в колесо; если там кто-то есть, поменяться местами
local function swap(p: Player, sled: Model)
	local seat, from, hum = runSeat(sled), seatOf(p, sled), humanoidOf(p)
	if not seat or not from or not hum or from == seat or from:IsA("VehicleSeat") or os.clock() - swapAt < 1.5 then return end
	swapAt = os.clock()
	local other = seat.Occupant
	unseat(hum)
	if other then unseat(other) end
	task.wait(0.1)
	if seat.Parent and hum.Health > 0 then seat:Sit(hum) end
	if other and other.Health > 0 and from.Parent and not from.Occupant then from:Sit(other) end
end

local leftAt: {[Humanoid]: number} = setmetatable({}, { __mode = "k" }) :: any
local wasIn: Humanoid? = nil
-- подпрыгнул у колеса — забрался внутрь
local function hopIn(sled: Model, seat: Seat)
	local occ = seat.Occupant
	if wasIn and wasIn ~= occ then leftAt[wasIn] = os.clock() end
	wasIn = occ
	local base = sled.PrimaryPart
	if occ or not base then return end
	for _, p in Players:GetPlayers() do
		local c, hum = p.Character, humanoidOf(p)
		local root = hum and hum.RootPart
		if not c or not hum or not root or hum.SeatPart or hum.Health <= 0 or c:GetAttribute("Frozen") or c:GetAttribute("Ragdolled") then continue end
		if hum:GetState() ~= Enum.HumanoidStateType.Jumping and hum:GetState() ~= Enum.HumanoidStateType.Freefall then continue end
		if os.clock() - (leftAt[hum] or -99) < 1.5 then continue end
		local lp = base.CFrame:PointToObjectSpace(root.Position)
		if math.abs(lp.X) > 4.8 or lp.Z < 9.6 or lp.Z > 17.5 or lp.Y > 10 then continue end
		local busy = false
		for _, m in c:GetChildren() do
			if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then busy = true end
		end
		if not busy then seat:Sit(hum) return end
	end
end

local function tickWheel(sled: Model, dt: number)
	local W = K.RunWheel
	local seat = if sled:GetAttribute("Engine") == "RunWheel" then runSeat(sled) else nil
	local busy: Player? = nil
	if seat then
		hopIn(sled, seat)
		local base = sled.PrimaryPart :: BasePart
		local driverSeat = sled:FindFirstChild("DriverSeat")
		local runner = playerIn(seat)
		local driver = if driverSeat and driverSeat:IsA("VehicleSeat") then playerIn(driverSeat) else nil
		local who = runner or driver
		local e = if who then energy[who] or 100 else 100
		local power = 0
		if who and not base.Anchored and (if runner then running[runner] else cranking[who]) then
			busy = who
			power = (W.MinPower + (1 - W.MinPower) * math.clamp(e / W.Tired, 0, 1)) * (if runner then 1 else W.Crank)
			e = math.max(0, e - (if runner then W.Drain else W.CrankDrain) * dt)
			energy[who] = e
			SledLook.wear(sled, "Engine", Config.Care.EngineRun * dt)
			-- на бегу теплее; в жарком месте и так жарко
			if runner and not RunState.get("Hot") then
				runner:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((runner:GetAttribute("Warmth") :: number?) or 100) + W.Warm * dt))
			end
		end
		sled:SetAttribute("RunPower", math.floor(power * 50 + 0.5) / 50)
		sled:SetAttribute("RunEnergy", math.floor(e + 0.5))
	elseif sled:GetAttribute("RunPower") ~= nil then
		sled:SetAttribute("RunPower", nil); sled:SetAttribute("RunEnergy", nil)
	end
	for p, e in energy do
		if p ~= busy then energy[p] = math.min(100, e + W.Regen * dt) end
	end
end

---------------------------------------------------------------- содовый гейзер
local pressure = 0
local lastVy = 0
local function shake(sled: Model, base: BasePart, dt: number)
	local G = K.Geyser
	local vy = base.AssemblyLinearVelocity.Y
	local jolt = math.abs(vy - lastVy)
	lastVy = vy
	if base.Anchored or pressure >= 100 then return end
	if jolt > 4 and jolt < 90 then pressure += jolt * G.Bump end
	if base.AssemblyLinearVelocity.Magnitude > 15 then pressure += G.Roll * dt end
	pressure = math.min(100, pressure)
end

local FOAM = "rbxasset://textures/particles/smoke_main.dds"
local function foam(sled: Model, k: number)
	local m = sled:FindFirstChild("Part_Engine")
	local g = m and m:FindFirstChild("Geyser")
	local base = sled.PrimaryPart
	if not g or not g:IsA("BasePart") or not base then return end
	local list: {ParticleEmitter} = {}
	for i, at in { CFrame.new(0, 5, 12.6), CFrame.new(-1.6, 1, 15) * CFrame.Angles(math.rad(125), 0, 0), CFrame.new(1.6, 1, 15) * CFrame.Angles(math.rad(125), 0, 0) } do
		local a = g:FindFirstChild("Foam" .. i) :: Attachment?
		if not a then
			local n = Instance.new("Attachment"); n.Name = "Foam" .. i; n.Parent = g
			n.WorldCFrame = base.CFrame * at
			local e = Instance.new("ParticleEmitter"); e.Name = "Foam"; e.Texture = FOAM
			e.Color = ColorSequence.new(Color3.fromRGB(255, 205, 230), Color3.fromRGB(255, 246, 250)); e.LightInfluence = 0.6
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 3.2) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.25), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.6, 1.1); e.Speed = NumberRange.new(26, 40); e.SpreadAngle = Vector2.new(12, 12)
			e.Acceleration = Vector3.new(0, -50, 0); e.Rate = 140; e.EmissionDirection = Enum.NormalId.Top; e.Enabled = false; e.Parent = n
			a = n
		end
		local e = (a :: Attachment):FindFirstChildOfClass("ParticleEmitter")
		if e then table.insert(list, e) end
	end
	for _, e in list do e.Enabled = true; e:Emit(20) end
	task.delay(0.35 + 0.5 * k, function() for _, e in list do e.Enabled = false end end)
end

local function soda(p: Player, sled: Model)
	local s = seatOf(p, sled)
	if sled:GetAttribute("Engine") ~= "SodaGeyser" or not s or not s:IsA("VehicleSeat") or pressure < K.Geyser.Min * 0.8 then return end
	local k = pressure / 100
	pressure = 0
	sled:SetAttribute("SodaPressure", 0)
	foam(sled, k)
	remote:FireAllClients("soda", (sled.PrimaryPart :: BasePart).Position, k)
	SledLook.wear(sled, "Engine", K.Geyser.Wear)
end

---------------------------------------------------------------- жвачная турель
local gunner: Player? = nil
local aimAt: Vector3? = nil
local aimedAt, shotAt = -99, -99
local ammo = K.Turret.Mag
local rng = Random.new()

local function setAim(p: Player, sled: Model, at: any)
	local now = os.clock()
	if gunner and gunner ~= p and now - aimedAt < 0.5 then return end -- за турелью уже другой
	if at == nil then if gunner == p then gunner = nil end return end
	local base = sled.PrimaryPart
	if typeof(at) ~= "Vector3" or at ~= at or not base or not seatOf(p, sled) then return end
	if (at - base.Position).Magnitude > K.Turret.Range + 80 then return end
	gunner = p; aimAt = at; aimedAt = now
end

local function tickTurret(sled: Model, base: BasePart, dt: number)
	local T = K.Turret
	if not sled:GetAttribute("GumTurret") then
		if sled:GetAttribute("TurretAmmo") ~= nil then sled:SetAttribute("TurretAmmo", nil); sled:SetAttribute("TurretAim", nil) end
		return
	end
	local now = os.clock()
	if now - shotAt > T.RefillDelay then ammo = math.min(T.Mag, ammo + T.Refill * dt) end
	local p, at = gunner, aimAt
	if p and (now - aimedAt > 0.5 or not p.Parent or not seatOf(p, sled)) then gunner = nil; p = nil end
	if p and at then
		local pivot = base.CFrame * CandySled.PIVOT
		local to = base.CFrame:VectorToObjectSpace(at - pivot)
		if to.Magnitude > 2 then
			-- ствол не опускается в сани и не задирается в зенит
			local u = to.Unit
			local flat = math.max(0.05, Vector3.new(u.X, 0, u.Z).Magnitude)
			local pitch = math.clamp(math.atan2(u.Y, flat), -0.4, 1.1)
			local aim = Vector3.new(u.X / flat * math.cos(pitch), math.sin(pitch), u.Z / flat * math.cos(pitch)).Unit
			sled:SetAttribute("TurretAim", aim)
			if ammo >= 1 and now - shotAt >= T.Cooldown then
				shotAt = now; ammo -= 1
				local dir = base.CFrame:VectorToWorldSpace(aim)
				local r = math.rad(T.Spread)
				local shot = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(rng:NextNumber(-r, r), rng:NextNumber(-r, r), 0)).LookVector
				local from = pivot + dir * 3.4
				local stop, beast = CandySled.aim(from, shot, T.Range, 1.6)
				local fx = Remotes:FindFirstChild("GunFx")
				if fx and fx:IsA("RemoteEvent") then fx:FireAllClients("shot", "GumTurret", from, { stop }) end
				if beast then RunState.WolfShot:Fire(p, beast, T.Damage, shot) end
				SledLook.wear(sled, "Rear", T.Wear)
			end
		end
	elseif sled:GetAttribute("TurretAim") ~= nil then
		sled:SetAttribute("TurretAim", nil)
	end
	sled:SetAttribute("TurretAmmo", math.floor(ammo))
end

---------------------------------------------------------------- магнит
local tried: {[Model]: number} = setmetatable({}, { __mode = "k" }) :: any
local fullTold = -99
local function tickMagnet(sled: Model, base: BasePart)
	local M = K.Magnet
	local range = if sled:GetAttribute("Slot_Sides") == "CandyMagnet" then M.Range elseif sled:GetAttribute("HalfId_Sides") == "CandyMagnet" then M.Half else 0
	if range == 0 or base.Anchored or base.AssemblyLinearVelocity.Magnitude < M.MinSpeed then return end
	local now = os.clock()
	for _, m in CollectionService:GetTagged("Prop") do
		if not m:IsA("Model") or not m.PrimaryPart or not m:IsDescendantOf(workspace) then continue end
		-- брошенное игроками (Thrown) не трогаем: иначе магнит ловил бы кинутую бомбу
		if m:GetAttribute("Holder") or m:GetAttribute("Attached") or m:GetAttribute("Thrown") then continue end
		if now - (tried[m] or -99) < 5 or (m.PrimaryPart.Position - base.Position).Magnitude > range then continue end
		local kg = (Config.Cargo.Kg :: {[string]: number})[m:GetAttribute("ItemId") :: string] or 1
		if kg > M.MaxKg then continue end
		tried[m] = now
		local ok, put = pcall(function() return RunState.StowProp:Invoke(m) end)
		if ok and put then
			remote:FireAllClients("magnet", base.Position)
		elseif ok and now - fullTold > 30 then
			fullTold = now
			Remotes.Notify:FireAllClients("The magnet found something, but the sled is full", "warn")
		end
		return -- по одной находке за раз
	end
end

---------------------------------------------------------------- ввод и ход времени
remote.OnServerEvent:Connect(function(p: Player, what: any, arg: any)
	local sled = RunState.sled()
	if what == "run" then running[p] = arg == true
	elseif what == "crank" then cranking[p] = arg == true
	elseif not sled or not sled.PrimaryPart then return
	elseif what == "swap" and sled:GetAttribute("Engine") == "RunWheel" then swap(p, sled)
	elseif what == "soda" then soda(p, sled)
	elseif what == "aim" then setAim(p, sled, arg) end
end)
Players.PlayerRemoving:Connect(function(p)
	running[p] = nil; cranking[p] = nil; energy[p] = nil
	if gunner == p then gunner = nil end
end)
RunState.RunReset.Event:Connect(function()
	pressure = 0; ammo = K.Turret.Mag; gunner = nil
	table.clear(energy)
end)

-- подсказка при установке, по разу на деталь
local HINTS = {
	RunWheel = "🤸 Jump into the wheel and hold W to run. Shift swaps the runner. Alone? Hold Shift to crank it",
	SodaGeyser = "💥 Bumps shake up the soda. Driver: press Shift to blast off",
	GumTurret = "🔫 Any rider with empty hands: hold right mouse to fire the gum turret",
	CandyMagnet = "🎁 The magnets pull small finds onto the sled while you ride",
	DonutWheels = "🛷 Donut wheels roll over small rocks and logs. Careful on ice",
}
local told: {[string]: boolean} = {}
local function hints(sled: Model)
	for _, slot in { "Engine", "Rear", "Sides", "Runners" } do
		local id = sled:GetAttribute("Slot_" .. slot) :: string?
		local text = id and (HINTS :: {[string]: string})[id]
		if id and text and not told[id] then
			told[id] = true
			Remotes.Notify:FireAllClients(text, "info")
		end
	end
end

local slow = 0
RunService.Heartbeat:Connect(function(dt: number)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return end
	local geyser = sled:GetAttribute("Engine") == "SodaGeyser"
	if geyser then shake(sled, base, dt) end
	tickTurret(sled, base, dt)
	slow += dt
	if slow < 0.1 then return end
	local step = slow
	slow = 0
	tickWheel(sled, step)
	if geyser then sled:SetAttribute("SodaPressure", math.floor(pressure))
	elseif sled:GetAttribute("SodaPressure") ~= nil then sled:SetAttribute("SodaPressure", nil); pressure = 0 end
	tickMagnet(sled, base)
	hints(sled)
end)
