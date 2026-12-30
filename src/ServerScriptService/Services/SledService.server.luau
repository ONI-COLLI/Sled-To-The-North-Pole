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
local Upright = require(ReplicatedStorage.Shared.Upright)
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
local bailRemote = Remotes:FindFirstChild("SledBail") :: RemoteEvent
if not bailRemote then
	bailRemote = Instance.new("RemoteEvent"); bailRemote.Name = "SledBail"; bailRemote.Parent = Remotes
end
-- F у саней: сесть или встать (клиент — SledController)
local sitRemote = Instance.new("RemoteEvent"); sitRemote.Name = "SitSled"; sitRemote.Parent = Remotes
-- Подскок пассажира качает сани, поэтому счёт подскоков ведёт сервер: не чаще одного за HOP_GAP и не больше RIDE_MAX сообщений в секунду
local HOP_GAP, RIDE_MAX = 0.4, 15
local rides: {[number]: { t: number, n: number, last: number, seen: number, hop: number, hopAt: number }} = {}
rideRemote.OnServerEvent:Connect(function(p: Player, lean: any, hop: any)
	if type(lean) ~= "number" or type(hop) ~= "number" or lean ~= lean or hop ~= hop then return end
	local now = os.clock()
	local r = rides[p.UserId]
	if not r then r = { t = now, n = 0, last = -10, seen = 0, hop = 0, hopAt = -10 }; rides[p.UserId] = r end
	if now - r.t >= 1 then r.t, r.n = now, 0 end
	r.n += 1
	if r.n > RIDE_MAX then return end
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
	-- сидящий пишет четыре раза в секунду. Была пауза — он только сел: пробелы, нажатые раньше, не подскоки
	if now - r.last > 1 then r.seen = hop end
	r.last = now
	if hop > r.seen then
		r.seen = hop
		if now - r.hopAt >= HOP_GAP then r.hopAt = now; r.hop += 1 end
	end
	rideRemote:FireClient(driver, p.UserId, math.clamp(lean, -1, 1), r.hop)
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

-- место стоит на санях? Сиденье сняли или оно отлетело — сесть туда нельзя
local function seatReady(sled: Model, seat: Instance): boolean
	if not Config.Kit.Enabled or seat:GetAttribute("Rail") or sled:GetAttribute("Kit_Seats") ~= false then return true end
	return sled:GetAttribute("KitIn_" .. (if seat.Name == "DriverSeat" then "Seat1" else seat.Name)) == true
end

-- места на бортах для пятого–восьмого: сидят лицом наружу, свесив ноги. Своей модели и детали у них нет,
-- открываются, когда заняты все четыре обычных места
local RAILS = { Vector3.new(-2.75, 1.75, 1.5), Vector3.new(2.75, 1.75, 1.5), Vector3.new(-2.75, 1.75, 5.1), Vector3.new(2.75, 1.75, 5.1) }
local function addRails(sled: Model, base: BasePart)
	for i, at in RAILS do
		local name = "Rail" .. i
		if sled:FindFirstChild(name) then continue end
		local s = Instance.new("Seat"); s.Name = name; s:SetAttribute("Rail", true)
		s.Size = Vector3.new(1.4, 0.3, 1); s.Transparency = 1; s.CastShadow = false
		s.CanCollide = false; s.CanTouch = false; s.CanQuery = false; s.Massless = true
		s.CFrame = base.CFrame * CFrame.new(at) * CFrame.Angles(0, if at.X > 0 then -math.pi / 2 else math.pi / 2, 0)
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = s; w.Parent = s
		s.Parent = sled
	end
end

-- какие полозья держат сани: пара-запчасть — оба, одна найденная лыжа — на своей стороне, на другой может стоять свой.
-- У снятого полоза выключаем опору: сани кренятся на эту сторону, без обоих лежат на брюхе
local function watchRunners(sled: Model, base: BasePart)
	local queued = false
	local shown: number? = nil
	local function apply()
		queued = false
		if not sled.Parent then return end
		local all = not Config.Kit.Enabled or sled:GetAttribute("Kit_Runners") ~= false or sled:GetAttribute("Slot_Runners") ~= nil
		local half = if sled:GetAttribute("HalfId_Runners") ~= nil then sled:GetAttribute("HalfSide_Runners") :: number? else nil
		local l = all or sled:GetAttribute("KitIn_RunnerL") == true or half == -1
		local r = all or sled:GetAttribute("KitIn_RunnerR") == true or half == 1
		local n = (if l then 1 else 0) + (if r then 1 else 0)
		-- полоз вернули: приподнимаем, чтобы он не оказался в снегу
		if shown and n > shown and not base.Anchored then sled:PivotTo(sled:GetPivot() + Vector3.yAxis * 1.4) end
		shown = n
		for _, d in sled:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Runner" or d.Name == "RunnerCurl" or d.Name == "Strut") then
				d.CanCollide = if base.CFrame:PointToObjectSpace(d.Position).X < 0 then l else r
			end
		end
		sled:SetAttribute("RunnersOn", n)
		sled:SetAttribute("RunnerGap", if n ~= 1 then 0 elseif l then 1 else -1) -- с какой стороны нет полоза
	end
	for _, a in { "Kit_Runners", "Slot_Runners", "HalfId_Runners", "HalfSide_Runners", "KitIn_RunnerL", "KitIn_RunnerR" } do
		sled:GetAttributeChangedSignal(a):Connect(function()
			if not queued then queued = true; task.defer(apply) end
		end)
	end
	apply()
end

-- пока человек сидит в санях, его тело ни с чем не сталкивается (группа Rider, PropService)
local function setRider(char: Model, on: boolean)
	local from, to = if on then "Characters" else "Rider", if on then "Rider" else "Characters"
	for _, d in char:GetChildren() do
		if d:IsA("BasePart") and d.CollisionGroup == from then d.CollisionGroup = to end
	end
end

local function eject(seat: Seat | VehicleSeat): Model?
	local hum = seat.Occupant
	if not hum then return nil end
	local w = seat:FindFirstChild("SeatWeld")
	if w then w:Destroy() end
	hum.Sit = false
	if hum.Parent then setRider(hum.Parent :: Model, false) end -- до ragdoll: летящее тело снова твёрдое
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

	watchRunners(sled, base)
	addRails(sled, base)

	-- детектор аварий: резкая потеря скорости по направлению движения
	local history: {{t: number, v: Vector3}} = {}
	local pushedAt = -math.huge -- когда сани последний раз толкали руками
	local immuneUntil = 0
	-- кто сидел на месте: сел — тело ни с чем не сталкивается, встал — снова твёрдое
	local sat: {[Instance]: Model} = {}
	local function syncRider(seat: Seat | VehicleSeat)
		local hum = seat.Occupant
		local now = if hum then hum.Parent :: any else nil
		local was = sat[seat]
		if was and was ~= now then setRider(was, false) end
		sat[seat] = now
		if now then setRider(now, true) end
	end
	-- беличье колесо ставят позже остальных мест
	table.insert(conns, sled.ChildAdded:Connect(function(d)
		if d.Name == "RunSeat" and d:IsA("Seat") then
			d:GetPropertyChangedSignal("Occupant"):Connect(function() syncRider(d) end)
		end
	end))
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
			syncRider(seat)
			-- ragdoll или замёрзший игрок не садится
			if hum and (Ragdoll.isRagdolled(hum.Parent :: Model) or not seatReady(sled, seat)) then
				task.defer(eject, seat)
				return
			end
			if seat == driverSeat then updateOwner() end
		end))
	end
	updateOwner()

	-- посадка по кнопке F. На какое место смотрит игрок, туда и садится; иначе за руль, а если он занят —
	-- на ближнее свободное. Сам по себе, прыжком или касанием, никто не садится
	for _, seat in seatsOf(sled) do seat.CanTouch = false end
	local sitting: {[Player]: boolean} = {}
	local function pickSeat(p: Player, root: BasePart, eye: Vector3?, dir: Vector3?): (Seat | VehicleSeat)?
		local free, rails = {} :: {Seat | VehicleSeat}, {} :: {Seat | VehicleSeat}
		local run: (Seat | VehicleSeat)?, any, missing = nil, false, false
		for _, seat in seatsOf(sled) do
			if seat.Name == "RunSeat" then
				if not seat.Occupant then run = seat end
			elseif seat:GetAttribute("Rail") then
				if not seat.Occupant then table.insert(rails, seat) end
			elseif not seatReady(sled, seat) then
				-- разбитое насовсем не ждём: вместо него открыты борта
				if not sled:GetAttribute("KitGone_" .. seat.Name) then missing = true end
			else
				any = true
				if not seat.Occupant then table.insert(free, seat) end
			end
		end
		-- четыре места заняты: садимся на борт
		-- группе больше четырёх борта нужны и без полного набора сидений: иначе лишние остаются на снегу
		if #free == 0 and any and (not missing or #Players:GetPlayers() > 4) then free = rails end
		if eye and dir then
			local best: (Seat | VehicleSeat)?, bd = nil, 0.985
			local all = table.clone(free)
			if run then table.insert(all, run) end
			for _, seat in all do
				local d = (seat.Position + base.CFrame.UpVector * 0.8 - eye).Unit:Dot(dir)
				if d > bd then best, bd = seat, d end
				-- сзади и спереди все места на одной линии: тогда за руль
				if seat == driverSeat and d > 0.985 then best = seat break end
			end
			if best then return best end
		end
		-- стоит сзади у беличьего колеса
		if run and base.CFrame:PointToObjectSpace(root.Position).Z > 10.5 then return run end
		if table.find(free, driverSeat) then return driverSeat end
		local best: (Seat | VehicleSeat)?, bd = nil, math.huge
		for _, seat in free do
			local d = (seat.Position - root.Position).Magnitude
			if d < bd then best, bd = seat, d end
		end
		if not best then
			Remotes.Notify:FireClient(p, if any then "All seats are taken" else "No seats! Find one and put it on the sled", "warn")
		end
		return best
	end
	table.insert(conns, sitRemote.OnServerEvent:Connect(function(p: Player, eye: any, dir: any)
		if p:GetAttribute("InLobby") or p:GetAttribute("InScene") then return end
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if sitting[p] or not c or not hum or not root or hum.Health <= 0 or sled:GetAttribute("Broken") then return end
		if c:GetAttribute("Frozen") or Ragdoll.isRagdolled(c :: Model) then return end
		local at = hum.SeatPart :: any
		if at and at.Occupant == hum then
			-- встать; на ходу с саней прыгают на Space
			if at:IsDescendantOf(sled) then
				if base.AssemblyLinearVelocity.Magnitude < Config.Sled.ExitSpeed then hum.Sit = false
				else RunState.hint(p, "Too fast to get up. Slow down or jump off") end
			end
			return
		end
		local lp = base.CFrame:PointToObjectSpace(root.Position)
		local off = Vector3.new(math.max(math.abs(lp.X) - 3.5, 0), math.max(math.abs(lp.Y) - 6, 0), math.max(math.abs(lp.Z) - 14, 0))
		if off.Magnitude > 7 then return end
		for _, m in c:GetChildren() do
			if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then
				Remotes.Notify:FireClient(p, "Put the part down first", "warn")
				return
			end
		end
		local good = typeof(eye) == "Vector3" and typeof(dir) == "Vector3" and eye == eye and dir == dir and dir.Magnitude > 0.5 and (eye - root.Position).Magnitude < 60
		local seat = pickSeat(p, root, if good then eye else nil, if good then dir.Unit else nil)
		if not seat then return end
		sitting[p] = true
		if hum.SeatPart then hum.Sit = false; task.wait(0.1) end -- «сидел» на пустом месте после аварии
		-- обычно хватает одной попытки; если движок не посадил, ставим игрока на место и сажаем снова
		for try = 1, 3 do
			if hum.Health <= 0 or not seat.Parent or seat.Occupant then break end
			if try > 1 then root.CFrame = seat.CFrame * CFrame.new(0, 2.2, 0); root.AssemblyLinearVelocity = base.AssemblyLinearVelocity end
			seat:Sit(hum)
			task.wait(0.12)
		end
		sitting[p] = nil
	end))
	table.insert(conns, Players.PlayerRemoving:Connect(function(p) sitting[p] = nil end))
	-- после аварии Humanoid иногда «сидит» на пустом месте: ни ехать, ни сесть снова. Сбрасываем посадку
	local ghost: {[Humanoid]: number} = setmetatable({}, { __mode = "k" }) :: any
	task.spawn(function()
		while sled.Parent do
			task.wait(0.1)
			for _, p in Players:GetPlayers() do
				local c = p.Character
				local hum = c and c:FindFirstChildOfClass("Humanoid")
				local sp = hum and hum.SeatPart :: any
				if not hum or not sp then continue end
				if sp.Occupant == hum then ghost[hum] = nil continue end
				ghost[hum] = (ghost[hum] or 0) + 1
				if ghost[hum] >= 5 then
					ghost[hum] = nil
					hum.Sit = true
					task.delay(0.1, function() if hum.Parent and sp.Occupant ~= hum then hum.Sit = false end end)
				end
			end
		end
	end)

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

	-- Space на ходу: прыжок с саней. Игрок летит кувырком, сани едут дальше сами
	local coast = false
	local roadRay = RaycastParams.new()
	roadRay.FilterType = Enum.RaycastFilterType.Include
	roadRay.FilterDescendantsInstances = { workspace:WaitForChild("Track") }
	local coastT = 0
	local groundRay = RaycastParams.new()
	groundRay.FilterType = Enum.RaycastFilterType.Include
	groundRay.FilterDescendantsInstances = { workspace.Track, workspace.Terrain }
	groundRay.RespectCanCollide = true
	-- когда сани в последний раз вёл водитель или толкали руками: катиться сами могут только после этого.
	-- Задел телом или запрыгнул — они не разгоняются и не уезжают сами
	local activeAt = 0
	local BA = Config.Sled.Bail
	table.insert(conns, bailRemote.OnServerEvent:Connect(function(p: Player, side: any)
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if not char or not hum or not seat or not seat:IsDescendantOf(sled) or char:GetAttribute("Frozen") or p:GetAttribute("InScene") then return end
		if not (seat:IsA("Seat") or seat:IsA("VehicleSeat")) or base.Anchored then return end
		local v = base.AssemblyLinearVelocity
		if v.Magnitude < Config.Sled.CoastBail then hum.Sit = false return end
		if seat == driverSeat then coast = true; coastT = 0 end
		local s = if tonumber(side) == -1 then -1 else 1
		eject(seat)
		Ragdoll.enable(char, v * BA.Keep + base.CFrame.RightVector * s * BA.Side + Vector3.yAxis * BA.Up)
		Ragdoll.recover(char, BA.RagTime * (if classOf(p) == "Stuntman" then CB.StuntmanRagdoll else 1), C.RagdollMax)
	end))

	local function crash(impact: number, preVel: Vector3, forced: boolean?)
		settle(C.ImmunityTime)
		sled:SetAttribute("LastImpact", math.floor(impact + 0.5))
		local soft = 1 -- во сколько раз роли ослабляют удар
		local driverHum = driverSeat.Occupant
		if classOf(driverHum and Players:GetPlayerFromCharacter(driverHum.Parent)) == "Stuntman" then soft *= CB.StuntmanDamage end
		-- механик в санях (на любом месте): удар слабее, второй механик не складывается
		for _, seat in seatsOf(sled) do
			if seat.Occupant and classOf(Players:GetPlayerFromCharacter(seat.Occupant.Parent)) == "Mechanic" then soft *= CB.MechanicDamage break end
		end
		local dmg = math.min(impact * C.DamagePerImpact, C.MaxDamage) * soft
		-- роли и броня держат и детали: отрыв считаем по ослабленному удару
		local pull = impact * math.max(C.TearMin, soft * ((sled:GetAttribute("PartArmor") :: number?) or 1))
		-- отвал принимает лобовой удар на себя (лавина бьёт сзади — forced)
		local plow = sled:GetAttribute("PlowDamageMul") :: number?
		if plow and not forced and preVel:Dot(base.CFrame.LookVector) > preVel.Magnitude * 0.5 then dmg *= plow end
		-- удар приходится в сторону движения; лавина бьёт сзади
		local at = if preVel.Magnitude > 1 then base.Position + preVel.Unit * (if forced then -10 else 10) else nil
		SledLook.damage(sled, dmg, at, C.Splash)
		-- сильный удар разбрасывает детали
		local tear = 0
		for _, t in C.Tear do if pull >= t[1] then tear = t[2] end end
		if plow and not forced then tear -= 1 end
		if tear > 0 then SledLook.tear(sled, tear) end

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
		if sled.Parent and not sled:GetAttribute("Broken") and not sled:GetAttribute("InScene") then crash(impact, vel, true) end
	end))
	-- наезд на пешего. Каркас саней (SledHull) тел не касается ни у водителя, ни на сервере (группы — PropService), поэтому
	-- столкновение считаем сами: игрок отлетает вперёд и вбок, а для саней это не авария и скорости они не теряют
	local RAM = C.Ram
	local ramAt: {[Player]: number} = setmetatable({}, { __mode = "k" }) :: any
	local function ram(v: Vector3)
		local flat = Vector3.new(v.X, 0, v.Z)
		if flat.Magnitude < RAM.MinSpeed then return end
		local ahead = if v:Dot(base.CFrame.LookVector) > 0 then v.Magnitude * RAM.Lead else 0
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not char or not hum or not root or hum.Health <= 0 or hum.SeatPart or root.Anchored then continue end
			if char:GetAttribute("Frozen") or p:GetAttribute("InLobby") or Ragdoll.isRagdolled(char) or time() - (ramAt[p] or -9) < 2 then continue end
			local lp = base.CFrame:PointToObjectSpace(root.Position)
			if math.abs(lp.X) > 3.6 or lp.Y < -4 or lp.Y > 7 or lp.Z < -7.5 - ahead or lp.Z > 9 then continue end
			if lp.Z > -6.5 and lp.Y > 2.6 then continue end -- стоит на санях, а не перед ними
			-- кто бежит вместе с санями, того не сбивает
			local rel = flat - root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if rel.Magnitude < RAM.MinSpeed or rel:Dot(flat) <= 0 then continue end
			ramAt[p] = time()
			settle(RAM.Calm)
			local k = math.clamp((rel.Magnitude - RAM.MinSpeed) / (RAM.Full - RAM.MinSpeed), 0, 1)
			local stunt = classOf(p) == "Stuntman"
			local hurt = (RAM.Damage[1] + (RAM.Damage[2] - RAM.Damage[1]) * k) * (if stunt then CB.StuntmanFall else 1)
			hum:TakeDamage(math.max(0, math.min(hurt, hum.Health - 1))) -- свои сани не убивают
			local right = base.CFrame.RightVector * Vector3.new(1, 0, 1)
			Ragdoll.enable(char, flat * RAM.Keep + right * (if lp.X < 0 then -RAM.Side else RAM.Side) + Vector3.yAxis * RAM.Up, "Hit")
			Ragdoll.recover(char, RAM.RagTime * (if stunt then CB.StuntmanRagdoll else 1), C.RagdollMax)
			Remotes.Notify:FireClient(p, "🛷 The sled hit you! Keep out of its way", "bad")
		end
	end
	local righting = Upright.new()
	table.insert(conns, RunService.Heartbeat:Connect(function(dt: number)
		local now = time()
		local v = base.AssemblyLinearVelocity
		if base.Anchored then history = {}; return end
		-- физика саней — у водителя, без него у сервера. Закреплённая вещь или деталь из рук могла отдать сани тому, кто её нёс:
		-- тогда его тело и вещи расталкивали сани, и они улетали
		local owner = driverSeat.Occupant and Players:GetPlayerFromCharacter(driverSeat.Occupant.Parent) or nil
		pcall(function() if base:GetNetworkOwner() ~= owner then base:SetNetworkOwner(owner) end end)

		-- без водителя: брошенные на ходу сани катятся сами, стоящие держит стояночный тормоз. Толкнутые руками сами
		-- не катятся: иначе под уклон они убегали от толкающего
		if driverSeat.Occupant then Upright.clear(righting) else Upright.step(righting, sled, base, dt) end -- у водителя это делает его клиент
		if driverSeat.Occupant then coast = false; activeAt = time()
		else
			local pushed = sled:GetAttribute("Pushed") == true
			if pushed then activeAt = time(); pushedAt = time(); coast = false end
			local up = base.CFrame.UpVector
			local look, right = base.CFrame.LookVector, base.CFrame.RightVector
			local S = Config.Sled
			local speed = v.Magnitude
			-- в снежном завале сани вязнут и сами не катятся
			local under = if speed > 1 then workspace:Raycast(base.Position, -up * 5, roadRay) else nil
			local sf = if under then under.Instance:GetAttribute("Surface") else nil
			local stream = (if under then under.Instance:GetAttribute("Flow") :: Vector3? else nil) or Vector3.zero -- снежная река несёт и пустые сани
			local drift = sf == "Drift" or sf == "Tar"
			if drift and speed < S.CoastStart * 1.5 then coast = false
			elseif not coast and speed > S.CoastStart and time() - activeAt < 1 and time() - pushedAt > 2 then coast = true; coastT = 0 end
			if coast and speed < S.CoastStop then coast = false end
			local n = (sled:GetAttribute("RunnersOn") :: number?) or 2
			local tilt = ((sled:GetAttribute("RunnerGap") :: number?) or 0) * Config.Ride.RunnerTilt
			if coast then
				coastT += dt
				local m = base.AssemblyMass
				local resist = S.SnowResistance + (2 - n) * 4 + math.max(0, coastT - S.CoastFree) * S.CoastSink
				if drift then resist += 10 + speed * Config.Ride.Drift.Drag end
				drive.Force = (-v * speed * S.CoastDrag - v.Unit * resist - right * (v - stream):Dot(right) * S.Grip * (if n == 2 then 0.7 else 0.25)) * m
				turn.Torque = (-up * base.AssemblyAngularVelocity:Dot(up) * 60
					+ look * ((right.Y + tilt) * S.AntiRoll - base.AssemblyAngularVelocity:Dot(look) * S.AntiRollDamping) * 6) * m
			else
			local g = Vector3.new(0, -workspace.Gravity, 0)
			-- уклон — у снега, а не у самих саней: с одним полозом они накренены и на ровном месте, и держащая сила
			-- тянула их вбок без конца
			local snow = workspace:Raycast(base.Position + Vector3.yAxis, Vector3.yAxis * -7, groundRay)
			if snow then up = snow.Normal; stream = (snow.Instance:GetAttribute("Flow") :: Vector3?) or stream end
			local gSlope = if up.Y > 0.9 then g - up * g:Dot(up) else Vector3.zero -- круче ~25° (нос на камне) не держим: съедут сами
			-- только что вели или толкали — тормозим мягко, без рывка. Стоят давно — держим крепко:
			-- ни предмет в руках, ни задевший их человек сани не сдвинет
			-- пока толкают руками, тормоз отпущен: остаётся лёгкое трение о снег
			local brake = if pushed then Config.Push.Friction elseif time() - activeAt < 1.5 then S.ParkingBrake else Config.Push.HoldBrake
			local vt = v - up * v:Dot(up) -- крепко держим только вдоль снега: падать и садиться на снег сани должны свободно
			-- смерч тянет и пустые сани
			local wind = if RunState.get("Event") == "Tornado" then RunState.get("Wind") :: Vector3? else nil
			if wind and wind.Magnitude > S.SnowResistance then brake = 1.3 else wind = nil end
			if stream.Magnitude > 0.5 then brake = S.ParkingBrake end
			drive.Force = ((wind or Vector3.zero) - gSlope - (vt - stream) * brake - (v - vt) * S.ParkingBrake) * base.AssemblyMass
			turn.Torque = -base.AssemblyAngularVelocity * base.AssemblyMass * 40
			end
		end
		local mass = base.AssemblyMass
		if math.abs(mass - lastMass) > 0.5 then
			lastMass = mass
			settle(0.5)
		end
		table.insert(history, {t = now, v = v})
		while #history > 0 and now - history[1].t > C.ImpactWindow do table.remove(history, 1) end
		ram(v)
		if now < immuneUntil or sled:GetAttribute("Broken") then return end
		local worst, preVel = 0, v
		for _, s in history do
			-- считаем только скорость вдоль земли: приземление после подскока (с пассажирами он выше) — не удар о преграду
			local flat = s.v * Vector3.new(1, 0, 1)
			local sp = flat.Magnitude
			if sp > 5 then
				local loss = sp - v:Dot(flat / sp)
				if loss > worst then worst, preVel = loss, s.v end
			end
		end
		if worst >= C.MinImpact and not sled:GetAttribute("InScene") then crash(worst, preVel) end -- в катсцене сани докатываются без водителя
	end))

	sled.Destroying:Connect(function()
		for _, char in sat do setRider(char, false) end
		for _, c in conns do c:Disconnect() end
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)
