--!strict
-- Сани: владение физикой, аварии (урон идёт деталям), стояночный тормоз.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ragdoll = require(script.Parent.RagdollService)
local RunState = require(script.Parent.RunState)
local DataService = require(script.Parent.DataService)
local Monetization = require(script.Parent.MonetizationService)
local SledLook = require(script.Parent.SledLook)
local C = Config.Crash
local CB = Config.ClassBonus
local Remotes = ReplicatedStorage.Remotes

-- Ввод пассажиров для кооп-физики: наклон A/D и подскок Space. Сервер проверяет,
-- что игрок сидит в пассажирском Seat саней, и пересылает ввод водителю (владельцу физики).
local rideInput = Remotes:FindFirstChild("RideInput") :: RemoteEvent?
if not rideInput then
	rideInput = Instance.new("RemoteEvent")
	rideInput.Name = "RideInput"
	rideInput.Parent = Remotes
end
local rideRemote = rideInput :: RemoteEvent
rideRemote.OnServerEvent:Connect(function(p: Player, lean: any, hop: any)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local sp = hum and hum.SeatPart
	if not sp or not sp:IsA("Seat") or sp:IsA("VehicleSeat") then return end
	local m = sp:FindFirstAncestorOfClass("Model")
	if not m or m.Name ~= "Sled" then return end
	local driverId = m:GetAttribute("Driver") :: number?
	if not driverId or driverId == p.UserId then return end
	local driver = Players:GetPlayerByUserId(driverId)
	if not driver then return end
	local l = math.clamp(tonumber(lean) or 0, -1, 1)
	local h = math.max(0, math.floor(tonumber(hop) or 0))
	rideRemote:FireClient(driver, p.UserId, l, h)
end)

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
	sled:SetAttribute("Broken", false) -- «сломанных» саней больше нет; атрибут читают старые проверки
	sled:SetAttribute("HP", nil); sled:SetAttribute("MaxHP", nil) -- остались в заготовке саней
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
			-- ragdoll или замёрзший игрок не садится
			if hum and (Ragdoll.isRagdolled(hum.Parent :: Model) or sled:GetAttribute("Broken")) then
				task.defer(eject, seat)
				return
			end
			if seat == driverSeat then updateOwner() end
		end))
	end
	updateOwner()

	-- посадка прыжком: запрыгнул на сани — сел на ближайшее свободное место. Касанием не садимся:
	-- иначе толкающий сзади сам сядет в заднее. Сиденья ещё не стоят — садится на пол (поехать без сборки нельзя)
	local leftAt: {[Humanoid]: number} = setmetatable({}, { __mode = "k" }) :: any
	for _, seat in seatsOf(sled) do
		seat.CanTouch = false
		local last: Humanoid? = nil
		table.insert(conns, seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if seat.Occupant then last = seat.Occupant
			elseif last then leftAt[last] = time(); last = nil end
		end))
	end
	local hopRay = RaycastParams.new()
	hopRay.FilterType = Enum.RaycastFilterType.Include
	hopRay.FilterDescendantsInstances = { sled }
	-- место стоит на санях? Пока набор не собран (или сиденье отлетело), смотрим каждое отдельно
	local function seatReady(seat: Instance): boolean
		if not Config.Kit.Enabled or sled:GetAttribute("Kit_Seats") ~= false then return true end
		return sled:GetAttribute("KitIn_" .. (if seat == driverSeat then "Seat1" else seat.Name)) == true
	end
	local function hop(hum: Humanoid, beside: boolean?)
		local c = hum.Parent
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not c or not root or hum.Health <= 0 or hum.SeatPart then return end
		if time() - (leftAt[hum] or 0) < 1.5 then return end -- только что встал: не сажаем обратно
		if sled:GetAttribute("Broken") then return end
		if c:GetAttribute("Frozen") or Ragdoll.isRagdolled(c :: Model) then return end
		for _, m in c:GetChildren() do
			if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then return end -- с деталью в руках не сесть
		end
		if not beside and not workspace:Raycast(root.Position, Vector3.new(0, -10, 0), hopRay) then return end -- приземлился не на сани
		-- сначала ближнее поставленное сиденье; нет ни одного рядом — садимся прямо на пол саней
		local best: (Seat | VehicleSeat)?, bd = nil, math.huge
		for _, seat in seatsOf(sled) do
			local d = (seat.Position - root.Position).Magnitude
			if seat.Occupant or d >= 9 then continue end
			if not seatReady(seat) then d += 100 end
			if d < bd then best, bd = seat, d end
		end
		if best then best:Sit(hum) end
	end
	-- падает в кузов после прыжка — садится сразу, чтобы не перелететь сани с разбега.
	-- Зашёл без прыжка — постоял полсекунды и сел.
	-- Кто только что встал, сядет так снова, лишь когда выйдет из саней; с деталью в руках не сажаем
	local inside: {[Humanoid]: number} = setmetatable({}, { __mode = "k" }) :: any
	local ghost: {[Humanoid]: number} = setmetatable({}, { __mode = "k" }) :: any
	local function carries(c: Instance): boolean
		for _, m in c:GetChildren() do
			if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then return true end
		end
		return false
	end
	task.spawn(function()
		while sled.Parent do
			task.wait(0.1)
			for _, p in Players:GetPlayers() do
				local c = p.Character
				local hum = c and c:FindFirstChildOfClass("Humanoid")
				local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not c or not hum or not root then continue end
				if hum.SeatPart then
					inside[hum] = -1 -- ещё не выходил из саней
					-- после аварии Humanoid иногда «сидит» на пустом месте: ни ехать, ни сесть снова. Сбрасываем посадку
					local sp = hum.SeatPart :: any
					if sp.Occupant == hum then ghost[hum] = nil
					else
						ghost[hum] = (ghost[hum] or 0) + 1
						if ghost[hum] >= 5 then
							ghost[hum] = nil; inside[hum] = 0
							hum.Sit = true
							task.delay(0.1, function() if hum.Parent and sp.Occupant ~= hum then hum.Sit = false end end)
						end
					end
					continue
				end
				local lp = base.CFrame:PointToObjectSpace(root.Position)
				if math.abs(lp.X) > 2.7 or lp.Z < -6 or lp.Z > 8.4 then
					inside[hum] = 0
					-- подпрыгнул вплотную к борту: тоже садится (стоя на снегу корень на высоте ~1,4)
					if math.abs(lp.X) < 5 and lp.Z > -8 and lp.Z < 9.5 and lp.Y > 2.6 and lp.Y < 10 and not carries(c)
						and root.AssemblyLinearVelocity.Y < -5 then hop(hum, true) end
					continue
				end
				local n = inside[hum] or 0
				if n < 0 or lp.Y < 0.5 or lp.Y > 10 or carries(c) then continue end
				if hum:GetState() == Enum.HumanoidStateType.Freefall then
					if root.AssemblyLinearVelocity.Y < -2 then hop(hum) end
					continue
				end
				inside[hum] = n + 1
				if n >= 5 then inside[hum] = 0; hop(hum) end
			end
		end
	end)
	local function watch(char: Model)
		local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
		if not hum then return end
		table.insert(conns, hum.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Landed then hop(hum) end
		end))
	end
	local function watchPlayer(p: Player)
		if p.Character then task.spawn(watch, p.Character) end
		table.insert(conns, p.CharacterAdded:Connect(watch))
	end
	for _, p in Players:GetPlayers() do watchPlayer(p) end
	table.insert(conns, Players.PlayerAdded:Connect(watchPlayer))

	-- У саней своего HP нет: удар достаётся детали (SledLook.damage), она гнётся или отлетает.
	-- Мгновенный ремонт за Robux возвращает прочность всем стоящим деталям
	Monetization.setRepairHandler(function(player)
		if not sled.Parent then return false end
		local any = false
		for slot in SledLook.installed(sled) do
			if ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) < 100 then any = true end
			SledLook.fix(sled, slot)
		end
		for kind in Config.Kit.Items :: {[string]: any} do
			if sled:GetAttribute("KitIn_" .. kind) and ((sled:GetAttribute("KitHP_" .. kind) :: number?) or 100) < 100 then
				any = true
				sled:SetAttribute("KitHP_" .. kind, 100)
			end
		end
		if not any then return false end
		SledLook.bendAll(sled)
		Remotes.Notify:FireAllClients(player.DisplayName .. " straightened every part of the sled", "good")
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
		-- удар приходится в сторону движения; лавина бьёт сзади
		local at = if preVel.Magnitude > 1 then base.Position + preVel.Unit * (if forced then -10 else 10) else nil
		SledLook.damage(sled, dmg, at)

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
			local gSlope = if up.Y > 0.9 then g - up * g:Dot(up) else Vector3.zero -- круче ~25° (нос на камне) не держим: съедут сами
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
