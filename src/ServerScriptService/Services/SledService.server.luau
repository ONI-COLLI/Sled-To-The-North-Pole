--!strict
-- Сани: владение физикой, аварии, урон и трещины (починка по месту), стояночный тормоз.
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

	-- посадка по E, а не касанием: иначе толкающий сзади сам садится в заднее сиденье.
	-- пока сиденья не поставлены (сборка на старте, Kit_Seats = false), сесть нельзя
	for _, seat in seatsOf(sled) do
		seat.CanTouch = false
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "SitPrompt"; pr.ActionText = if seat == driverSeat then "Drive" else "Sit"; pr.ObjectText = "Sled"
		pr.HoldDuration = 0; pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false
		pr.KeyboardKeyCode = Enum.KeyCode.E; pr.Style = Enum.ProximityPromptStyle.Default
		pr.Parent = seat
		local function sync()
			pr.Enabled = seat.Occupant == nil and sled:GetAttribute("Kit_Seats") ~= false and not sled:GetAttribute("Broken")
		end
		sync()
		table.insert(conns, seat:GetPropertyChangedSignal("Occupant"):Connect(sync))
		table.insert(conns, sled:GetAttributeChangedSignal("Kit_Seats"):Connect(sync))
		table.insert(conns, sled:GetAttributeChangedSignal("Broken"):Connect(sync))
		table.insert(conns, pr.Triggered:Connect(function(p: Player)
			local c = p.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 or hum.SeatPart or seat.Occupant then return end
			if sled:GetAttribute("Kit_Seats") == false or sled:GetAttribute("Broken") then return end
			if c:GetAttribute("Frozen") or Ragdoll.isRagdolled(c) then return end
			seat:Sit(hum)
		end))
	end

	---------------------------------------------------------------- поломки, как в The Long Drive
	-- Урон не «общий»: каждый удар оставляет трещину там, куда пришёлся (спереди, сбоку, сзади).
	-- HP саней = сумма целого. Чинят каждую трещину руками: подойти и держать H у неё.
	-- Металлолом — трещина заделана целиком, без него — наполовину (Механик — на 3/4).
	local K = Config.Cracks
	local smoke = Instance.new("Smoke")
	smoke.Name = "BrokenSmoke"; smoke.Color = Color3.fromRGB(80, 80, 80); smoke.Opacity = 0.4
	smoke.RiseVelocity = 6; smoke.Size = 3; smoke.Enabled = false; smoke.Parent = base

	local function setBroken(b: boolean)
		if (sled:GetAttribute("Broken") == true) == b then return end
		sled:SetAttribute("Broken", b)
		smoke.Enabled = b
		if b then
			for _, seat in seatsOf(sled) do eject(seat) end
			base.AssemblyLinearVelocity = Vector3.zero
			Remotes.Notify:FireAllClients("💥 The sled is wrecked! Fix the cracks: hold H at each one", "warn")
		end
	end

	type Crack = { part: BasePart, prompt: ProximityPrompt, smoke: Smoke, dmg: number, seed: number }
	local cracks: {Crack} = {}
	local applying = false -- HP меняет сама починка трещины: не считать это уроном
	local maxChangedAt = -1

	-- точка на стенке корпуса в сторону dir (в координатах базы); снизу и сверху не ставим — не видно и не достать
	local function wallPoint(dir: Vector3): (Vector3, Vector3)
		local d = Vector3.new(dir.X, 0, dir.Z)
		if d.Magnitude < 0.1 then
			local a = math.random() * math.pi * 2
			d = Vector3.new(math.cos(a), 0, math.sin(a))
		end
		d = d.Unit
		-- точка на настоящей стенке саней (модель Look): луч снаружи к центру
		local look = sled:FindFirstChild("Look")
		local y = 0.4 + math.random() * 1.4
		if look then
			local parts = {}
			for _, x in look:GetDescendants() do
				if x:IsA("BasePart") and not x.CanQuery then x.CanQuery = true; table.insert(parts, x) end
			end
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = {look}
			local from = base.CFrame:PointToWorldSpace(d * 30 + Vector3.new(0, y, 0))
			local hit = workspace:Raycast(from, base.CFrame:PointToWorldSpace(Vector3.new(0, y, 0)) - from, rp)
			for _, x in parts do x.CanQuery = false end
			if hit then return base.CFrame:PointToObjectSpace(hit.Position), base.CFrame:VectorToObjectSpace(hit.Normal) end
		end
		local half = base.Size / 2
		local tx = if math.abs(d.X) > 1e-3 then half.X / math.abs(d.X) else math.huge
		local tz = if math.abs(d.Z) > 1e-3 then half.Z / math.abs(d.Z) else math.huge
		local t = math.min(tx, tz)
		local normal = if tx < tz then Vector3.new(math.sign(d.X), 0, 0) else Vector3.new(0, 0, math.sign(d.Z))
		local y = (math.random() * 0.6 - 0.1) * half.Y
		return Vector3.new(d.X * t, y, d.Z * t), normal
	end

	local function sizeOf(dmg: number): number return math.clamp(0.5 + dmg / 25, 0.6, 1.6) end

	-- трещина — несколько тёмных изломанных линий из одной точки, чем больше урон, тем длиннее и больше лучей
	local CRACK_COLOR = Color3.fromRGB(34, 28, 26)
	local function drawCrack(c: Crack)
		for _, x in c.part:GetChildren() do if x.Name == "Sliver" then x:Destroy() end end
		local len = sizeOf(c.dmg)
		local n = math.clamp(3 + math.floor(c.dmg / 10), 3, 6)
		local rng = Random.new(c.seed)
		local function sliver(cf: CFrame, l: number, w: number)
			local p = Instance.new("Part")
			p.Name = "Sliver"; p.Color = CRACK_COLOR; p.Material = Enum.Material.SmoothPlastic
			p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
			p.Size = Vector3.new(w, l, 0.05)
			p.CFrame = cf * CFrame.new(0, l / 2, 0)
			local wc = Instance.new("WeldConstraint"); wc.Part0 = base; wc.Part1 = p; wc.Parent = p
			p.Parent = c.part
			return cf * CFrame.new(0, l, 0)
		end
		for i = 1, n do
			local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			local l = len * rng:NextNumber(0.45, 0.8)
			-- луч из двух изломанных кусков и иногда ветка
			local tip = sliver(c.part.CFrame * CFrame.Angles(0, 0, a), l * 0.55, 0.1)
			sliver(tip * CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)), l * 0.45, 0.07)
			if rng:NextNumber() < 0.4 then sliver(tip * CFrame.Angles(0, 0, rng:NextNumber(0.6, 1.1) * (if rng:NextNumber() < 0.5 then -1 else 1)), l * 0.3, 0.05) end
		end
	end

	local function refreshCrack(c: Crack)
		drawCrack(c)
		c.smoke.Enabled = c.dmg >= K.SmokeAt
		c.prompt.ObjectText = ("Crack −%d HP"):format(math.ceil(c.dmg))
		c.prompt.ActionText = ("Fix (%d ⚙)"):format(math.ceil(c.dmg / K.HpPerScrap))
	end

	local function removeCrack(c: Crack)
		local i = table.find(cracks, c)
		if i then table.remove(cracks, i) end
		c.part:Destroy()
	end

	local function setHP(hp: number)
		applying = true
		sled:SetAttribute("HP", hp)
		applying = false
	end

	local function fixCrack(player: Player, c: Crack)
		if not table.find(cracks, c) then return end
		local driverHum = driverSeat.Occupant
		if driverHum and Players:GetPlayerFromCharacter(driverHum.Parent) == player then
			Remotes.Notify:FireClient(player, "You are driving! Stop and get out to fix it", "warn")
			return
		end
		local mech = classOf(player) == "Mechanic"
		local cost = math.ceil(c.dmg / K.HpPerScrap)
		if mech then cost = math.ceil(cost / 2) end
		local restore, paid = c.dmg, RunState.spendScrap(cost)
		if not paid then restore = c.dmg * (if mech then K.MechanicFree else K.FreeShare) end
		local maxHp = (sled:GetAttribute("MaxHP") :: number?) or 100
		local hp = math.min(maxHp, ((sled:GetAttribute("HP") :: number?) or 0) + restore)
		removeCrack(c)
		setHP(math.floor(hp + 0.5))
		if hp > 0 then setBroken(false) end
		if paid then
			Remotes.Notify:FireAllClients(("%s fixed a crack +%d HP"):format(player.DisplayName, math.floor(restore + 0.5)), "good")
		else
			Remotes.Notify:FireAllClients(("%s patched a crack without scrap: +%d HP"):format(player.DisplayName, math.floor(restore + 0.5)), "warn")
		end
	end

	local function addCrack(dmg: number, at: Vector3?)
		local dir = if at then base.CFrame:VectorToObjectSpace(at - base.Position) else Vector3.zero
		local pos, normal = wallPoint(dir)
		-- рядом уже есть трещина или их слишком много: та становится больше
		local near: Crack?, nd = nil, K.Merge
		for _, c in cracks do
			local d = (base.CFrame:PointToObjectSpace(c.part.Position) - pos).Magnitude
			if d < nd then near, nd = c, d end
		end
		if not near and #cracks >= K.Max then
			nd = math.huge
			for _, c in cracks do
				local d = (base.CFrame:PointToObjectSpace(c.part.Position) - pos).Magnitude
				if d < nd then near, nd = c, d end
			end
		end
		if near then
			near.dmg += dmg
			refreshCrack(near)
			return
		end
		local p = Instance.new("Part")
		p.Name = "Crack"; p.Size = Vector3.new(0.35, 0.35, 0.05); p.Transparency = 1
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
		p.CFrame = base.CFrame * CFrame.lookAt(pos + normal * 0.08, pos + normal * 2) * CFrame.Angles(0, 0, math.random() * math.pi)
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = p; w.Parent = p
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "CrackPrompt"; pr.KeyboardKeyCode = Enum.KeyCode.H; pr.GamepadKeyCode = Enum.KeyCode.ButtonL3
		pr.HoldDuration = K.FixTime; pr.MaxActivationDistance = K.Range; pr.RequiresLineOfSight = false
		pr.Parent = p
		local sm = Instance.new("Smoke"); sm.Color = Color3.fromRGB(60, 60, 64); sm.Size = 1; sm.RiseVelocity = 3; sm.Opacity = 0.3
		sm.Enabled = false; sm.Parent = p
		local c: Crack = { part = p, prompt = pr, smoke = sm, dmg = dmg, seed = math.random(1, 1e6) }
		pr.Triggered:Connect(function(player: Player) fixCrack(player, c) end)
		p.Parent = sled
		refreshCrack(c)
		table.insert(cracks, c)
	end

	-- починка не трещиной (ремкомплект, покупка, новые сани): исчезают трещины на эту сумму, с самых мелких
	local function heal(amount: number)
		table.sort(cracks, function(a, b) return a.dmg < b.dmg end)
		while amount > 0 and #cracks > 0 do
			local c = cracks[1]
			if c.dmg <= amount + 0.5 then
				amount -= c.dmg
				removeCrack(c)
			else
				c.dmg -= amount
				refreshCrack(c)
				amount = 0
			end
		end
	end

	local lastHp = (sled:GetAttribute("HP") :: number?) or 0
	sled:GetAttributeChangedSignal("MaxHP"):Connect(function() maxChangedAt = os.clock() end)
	sled:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = (sled:GetAttribute("HP") :: number?) or 0
		local d = hp - lastHp
		lastHp = hp
		-- деталь с MaxHP поставили или сняли: это не удар и не починка
		if not applying and os.clock() - maxChangedAt > 0.05 then
			if d < 0 then
				local at = sled:GetAttribute("HitAt") :: Vector3?
				sled:SetAttribute("HitAt", nil)
				addCrack(-d, at)
			elseif d > 0 then
				heal(d)
			end
		end
		if hp <= 0 then setBroken(true) elseif sled:GetAttribute("Broken") then setBroken(false) end
	end)
	Monetization.setRepairHandler(function(player)
		if not sled.Parent or not sled:GetAttribute("Broken") then return false end
		sled:SetAttribute("HP", sled:GetAttribute("MaxHP"))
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
		if preVel.Magnitude > 1 then sled:SetAttribute("HitAt", base.Position + preVel.Unit * 10) end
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
