--!strict
-- Волки: стая стоит у дороги впереди, её видно издалека. Подъехали близко или выстрелили — бросается в погоню.
-- Быстрый спуск — ушли. Остановились — кусают сани, сбивают пеших. Огня боятся.
-- Волка можно застрелить (RunState.WolfShot) или взорвать (RunState.Blast); когда осталась треть стаи, она убегает.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Ragdoll = require(script.Parent.RagdollService)
local DataService = require(script.Parent.DataService)
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)
local W = Config.Wolves
local A = Config.Enemies.Alpha
local Remotes = ReplicatedStorage.Remotes

local folder = Instance.new("Folder"); folder.Name = "Wolves"; folder.Parent = workspace

-- земля: дорога и стоянки участков (не деревья и не маркеры)
local Track = workspace:WaitForChild("Track")
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
local function refreshGround()
	local list: {Instance} = {workspace.Terrain}
	for _, sec in Track:GetChildren() do
		if sec.Name == "StartArea" then table.insert(list, sec) end
		for _, n in {"Road", "Stops"} do
			local c = sec:FindFirstChild(n)
			if c then table.insert(list, c) end
		end
	end
	ray.FilterDescendantsInstances = list
end
refreshGround()
Track.ChildAdded:Connect(function() task.defer(refreshGround) end)
Track.ChildRemoved:Connect(refreshGround)

-- лапы: всё твёрдое (скалы, камни, стены построек), кроме самих волков, саней и игроков.
-- Сугробы без коллизии пропускаем — по ним не ходят, они сквозные
local feet = RaycastParams.new()
feet.FilterType = Enum.RaycastFilterType.Exclude
feet.RespectCanCollide = true
local function refreshFeet()
	local list: {Instance} = { folder }
	local sled = workspace:FindFirstChild("Sled"); if sled then table.insert(list, sled) end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(list, p.Character) end end
	feet.FilterDescendantsInstances = list
end
local feetAt = 0

-- земля под волком. Ищем от уровня чуть выше лап: так он поднимается на склон и камень,
-- но не запрыгивает на крышу или дерево над собой. Ничего не нашли (провалился) — ищем сверху
local function groundY(pos: Vector3, fallback: number): number
	if os.clock() > feetAt then feetAt = os.clock() + 1; refreshFeet() end
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), feet)
		or workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), feet)
		or workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), ray)
	return if hit then hit.Position.Y else fallback
end
-- волк стоит по склону, а не торчит из него
local function onSlope(at: Vector3, look: Vector3): CFrame
	local hit = workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -8, 0), feet)
	local up = if hit and hit.Normal.Y > 0.6 then hit.Normal else Vector3.yAxis
	local right = look:Cross(up)
	return if right.Magnitude > 0.1 then CFrame.fromMatrix(at, right.Unit, up) else CFrame.lookAlong(at, look)
end

---------------------------------------------------------------- модель
local FUR = Color3.fromRGB(95, 98, 110)
local BELLY = Color3.fromRGB(175, 178, 188)
local HEIGHT = 2.2 -- центр тела над землёй

local function part(parent: Instance, name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = offset
	p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- волк — наша модель (ServerStorage.Models.Creatures.Wolf, Blender) на невидимом теле Body.
-- Body остаётся прежним (1,7×1,6×4 на высоте HEIGHT): по нему целятся пули и падает убитый волк.
local WOLF_SCALE = 0.85
local wolfSource = game:GetService("ServerStorage"):FindFirstChild("Models")
wolfSource = wolfSource and wolfSource:FindFirstChild("Creatures")
local alphaSource = wolfSource and wolfSource:FindFirstChild("WolfLeader")
wolfSource = wolfSource and wolfSource:FindFirstChild("Wolf")

local function boxWolf(m: Model, body: BasePart)
	part(m, "Belly", Vector3.new(1.5, 0.4, 3.4), CFrame.new(0, -0.7, 0), BELLY)
	part(m, "Head", Vector3.new(1.4, 1.3, 1.4), CFrame.new(0, 0.8, -2.4), FUR)
	part(m, "Snout", Vector3.new(0.75, 0.6, 0.9), CFrame.new(0, 0.5, -3.4), BELLY)
	for _, s in {-1, 1} do
		part(m, "Eye", Vector3.new(0.22, 0.22, 0.1), CFrame.new(s * 0.38, 0.95, -3.12), Color3.fromRGB(255, 200, 40), Enum.Material.Neon)
		for _, z in {-1.4, 1.4} do
			part(m, "Leg", Vector3.new(0.45, 1.6, 0.45), CFrame.new(s * 0.55, -1.4, z), FUR)
		end
	end
	body.Transparency = 0
end

local function buildWolf(alpha: boolean?): Model
	local m = Instance.new("Model"); m.Name = if alpha then "AlphaWolf" else "Wolf"
	local body = part(m, "Body", if alpha then Vector3.new(2.2, 2.1, 5.3) else Vector3.new(1.7, 1.6, 4), CFrame.new(), FUR); body.Anchored = true
	body.Transparency = 1
	local src = if alpha and alphaSource then alphaSource else wolfSource
	if src then
		local look = (src :: Model):Clone()
		look:ScaleTo(WOLF_SCALE)
		look:PivotTo(CFrame.new(0, -HEIGHT, 0)) -- лапы модели на земле
		for _, d in look:GetChildren() do
			if d:IsA("BasePart") then
				d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false
				if string.match(d.Name, "^EyeGlow") then d:SetAttribute("Bone", string.match(d.Name, "%-(%w+)$")); d.Name = "Eye" end
				d.Parent = m
			end
		end
		look:Destroy()
	else
		boxWolf(m, body)
		if alpha then body.Color = Color3.fromRGB(50, 52, 60) end
	end
	-- корпус, голова, хвост и лапы на суставах (AnimalRig): шевелит их у игроков WolfFX
	AnimalRig.rig(m, body, if alpha and alphaSource then "WolfLeader" else "Wolf", CFrame.new(0, -HEIGHT, 0), WOLF_SCALE)
	m.PrimaryPart = body
	return m
end

---------------------------------------------------------------- стая
type Wolf = { model: Model, root: BasePart, pos: Vector3, phase: number, slot: number, nextBite: number, hp: number, stunTo: number, alpha: boolean }
local pack: {Wolf} = {}
local packStart = 0
local lair = false -- стая сторожит место у задачи (TaskGen): ждёт там, сколько надо
local waiting = false -- стая стоит у дороги и ещё не заметила игроков
local den = Vector3.zero -- где она стоит
local fleeing = false

local knockCd: {[Player]: number} = {}

local function hasAlpha(): boolean
	for _, w in pack do if w.alpha then return true end end
	return false
end

local restUntil = 0 -- передышка после стаи: следующая не приходит сразу
local function clearPack()
	if #pack > 0 and not waiting then restUntil = time() + W.Rest end
	for _, w in pack do w.model:Destroy() end
	table.clear(pack)
	fleeing = false; waiting = false
end

local function sledBase(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end

local packCount = W.Count
local packSpeed = W.Speed
local guardTold = false -- про решётку пишем один раз за стаю
local noise = 0 -- сколько секунд проработал мотор: на шум приходит лишняя стая
local nightRide = 0 -- секунд ночной езды без стаи: потом приходит ночная стая
local nightPackStage = 0 -- на каком участке уже была ночная стая
local rideFrom: Vector3? = nil -- откуда и когда начали ехать: у старта стаи не приходят
local rideTime = 0
-- точка на дороге впереди саней (метры считает RunManager); nil — дорога там ещё не построена
local function roadAhead(meters: number): (Vector3?, Vector3)
	local at = ((RunState.get("Distance") :: number?) or 0) + meters
	for _, sec in RunState.sections do
		local sp = sec.spine
		for k = 1, #sp - 1 do
			local a, b = sp[k], sp[k + 1]
			if at >= a.dist and at <= b.dist and b.dist > a.dist then
				return a.pos:Lerp(b.pos, (at - a.dist) / (b.dist - a.dist)), (b.pos - a.pos).Unit
			end
		end
	end
	return nil, Vector3.zAxis
end

-- at — точка на дороге, look — куда едут. false — рядом нет места, где стае стоять
-- denAt — логово (ледокол): стая ждёт там; forceAlpha — альфа со стаей всегда
local function spawnPack(at: Vector3, look: Vector3, denAt: Vector3?, forceAlpha: boolean?): boolean
	local dir = look * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
	local right = dir:Cross(Vector3.yAxis)
	-- ровное место у дороги: не в обрыве и не на стене. Ширина дороги разная (река втрое шире лесной)
	local function roadHalf(side: number): number
		local half = 20
		for d = 20, 150, 10 do
			local hit = workspace:Raycast(at + right * side * d + Vector3.yAxis * 40, Vector3.yAxis * -120, ray)
			if hit and hit.Instance.Parent and hit.Instance.Parent.Name == "Road" then half = d end
		end
		return half
	end
	local from: Vector3? = nil
	if denAt then from = Vector3.new(denAt.X, groundY(denAt, denAt.Y), denAt.Z) end
	for try = 1, if denAt then 0 else 16 do
		local side = if math.random() < 0.5 then 1 else -1
		local p = at + right * side * (roadHalf(side) + math.random(W.Side[1], W.Side[2])) + dir * math.random(-30, 30)
		local y = groundY(p, -1e5)
		if math.abs(y - at.Y) < (if try < 10 then 9 else 16) then from = Vector3.new(p.X, y, p.Z) break end
	end
	if not from then return false end
	clearPack()
	-- на дальних участках стая больше и быстрее
	local D = Config.Difficulty
	local st = (game.ReplicatedStorage.RunInfo:GetAttribute("Stage") :: number?) or 1
	local diff = math.min(RunState.diff(st), math.clamp((st - 1) / (D.FullAt - 1), 0, 1)) -- волков не больше, чем в Medium
	packCount = W.Count + math.floor(D.WolfCountAdd * diff + 0.5) + (if RunState.get("Night") then Config.DayNight.PackAdd else 0)
	packSpeed = W.Speed + D.WolfSpeedAdd * diff
	local withAlpha = A.Enabled and st >= A.From and (RunState.get("Night") == true or math.random() < A.DayChance) or (A.Enabled and forceAlpha == true)
	local total = packCount + (if withAlpha then 1 else 0)
	for i = 1, total do
		local alpha = withAlpha and i == total
		local a = i / total * 6.28 + math.random() * 0.8
		local p = if alpha then from else from + Vector3.new(math.cos(a), 0, math.sin(a)) * (7 + math.random() * 8)
		p = Vector3.new(p.X, groundY(p, from.Y) + HEIGHT, p.Z)
		local m = buildWolf(alpha)
		m:PivotTo(CFrame.new(p) * CFrame.Angles(0, math.random() * 6.28, 0))
		m.Parent = folder
		table.insert(pack, { model = m, root = m.PrimaryPart :: BasePart, pos = p, phase = math.random() * 6, slot = i, nextBite = 0,
			hp = if alpha then A.HP else W.HP, stunTo = 0, alpha = alpha })
	end
	den = from
	lair = false
	-- стая сидит у добычи: мясо, иногда чьи-то вещи
	if not denAt then
		for i = 1, math.random(1, 2) do
			task.spawn(function() RunState.MakeProp:Invoke("Meat", CFrame.new(from + Vector3.new(i * 2 - 3, 1.5, 0))) end)
		end
		if math.random() < 0.5 then task.spawn(function() RunState.MakeProp:Invoke(if math.random() < 0.5 then "Ammo" else "CanStew", CFrame.new(from + Vector3.new(0, 1.5, 3))) end) end
	end
	waiting = true
	fleeing = false
	guardTold = false
	packStart = time()
	return true
end

-- стая заметила игроков
local function wake()
	if not waiting then return end
	waiting = false
	packStart = time()
	Remotes.Notify:FireAllClients("🐺 WOLVES! Shoot them, ride fast or stand by a fire!", "warn")
	if hasAlpha() then task.delay(1.5, function() Remotes.Notify:FireAllClients("🐺 The alpha leads the pack! Take it down", "warn") end) end
	Remotes.WolfAlert:FireAllClients("howl", den)
end

local function startFlee(msg: string?)
	if fleeing or #pack == 0 then return end
	fleeing = true
	packStart = time()
	if msg then Remotes.Notify:FireAllClients(msg, "good") end
end

-- убитый волк падает настоящим физическим телом и исчезает через несколько секунд
local function killWolf(i: number, dir: Vector3, by: Player)
	local w = table.remove(pack, i) :: Wolf
	w.model:SetAttribute("Dead", true)
	for _, p in w.model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Eye" then p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(30, 30, 30) end
	end
	w.root.CanCollide = true
	w.root.Anchored = false
	w.root.AssemblyLinearVelocity = dir * Vector3.new(1, 0, 1) * 25 + Vector3.yAxis * 16
	w.root.AssemblyAngularVelocity = w.root.CFrame.LookVector * 6
	Debris:AddItem(w.model, 8)
	if w.alpha then
		RunState.addScrap(A.Scrap)
		local got = RunState.give(by, A.Flakes)
		Remotes.Notify:FireAllClients(("%s took down the alpha! +%d ⚙ scrap, +%d ❄ to %s"):format(by.DisplayName, A.Scrap, got, by.DisplayName), "good")
		if #pack > 0 then startFlee("Without the alpha the pack runs away!") else fleeing = false end
		return
	end
	RunState.addScrap(W.Scrap)
	if #pack == 0 then
		fleeing = false
		Remotes.Notify:FireAllClients(("%s got the last wolf! +%d ⚙ scrap"):format(by.DisplayName, W.Scrap), "good")
		return
	end
	Remotes.Notify:FireAllClients(("%s shot a wolf! +%d ⚙ scrap"):format(by.DisplayName, W.Scrap), "good")
	if not hasAlpha() and #pack <= math.floor(packCount / 3) then startFlee("The rest of the pack ran away!") end
end

local function hurtWolf(i: number, damage: number, dir: Vector3, by: Player)
	wake()
	local w = pack[i]
	w.hp -= damage
	w.stunTo = time() + W.HitStun
	if w.hp <= 0 then killWolf(i, dir, by) end
end

RunState.WolfShot.Event:Connect(function(by: Player, model: Model, damage: number, dir: Vector3)
	for i, w in pack do
		if w.model == model then hurtWolf(i, damage, dir, by) return end
	end
end)
RunState.Blast.Event:Connect(function(by: Player, pos: Vector3, radius: number, damage: number)
	for i = #pack, 1, -1 do
		local d = pack[i].pos - pos
		if d.Magnitude < radius then hurtWolf(i, damage, if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis, by) end
	end
end)

local function knockDown(p: Player, char: Model, from: Vector3)
	local now = time()
	if (knockCd[p] or 0) > now then return end
	knockCd[p] = now + W.KnockCooldown
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	local push = (root.Position - from) * Vector3.new(1, 0, 1)
	push = if push.Magnitude > 0.1 then push.Unit else Vector3.xAxis
	Ragdoll.enable(char, push * 35 + Vector3.yAxis * 30)
	p:SetAttribute("Warmth", math.max(1, ((p:GetAttribute("Warmth") :: number?) or 100) - W.KnockWarmth))
	local t = W.KnockRagdoll * (if p:GetAttribute("Class") == "Stuntman" then Config.ClassBonus.StuntmanRagdoll else 1)
	Ragdoll.recover(char, t, t + 3)
	Remotes.Notify:FireAllClients(p.DisplayName .. " was knocked down by a wolf!", "warn")
	Remotes.WolfAlert:FireAllClients("bite", root.Position)
end

local biteTold: {[Player]: number} = {}
local riderBiteAt: {[Player]: number} = {}
-- цели: только игроки. Сани волки не трогают: едущих в них кусают (тепло), пеших сбивают с ног
type Target = { pos: Vector3, player: Player, char: Model, riding: boolean }
local function targets(): {Target}
	local list: {Target} = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and hum and r and hum.Health > 0 and not p:GetAttribute("InScene") and not c:GetAttribute("Ragdolled") and not c:GetAttribute("Frozen") then
			table.insert(list, { pos = r.Position, player = p, char = c, riding = hum.SeatPart ~= nil })
		end
	end
	return list
end

-- брошенное мясо: волк бежит к нему и ест, пока не съест
local function baitFor(pos: Vector3): Model?
	local best: Model?, bd = nil, W.BaitRange
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("ItemId") == "Meat" and m.PrimaryPart and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") and m:IsDescendantOf(workspace) then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d < bd then best, bd = m, d end
		end
	end
	return best
end
local baitTold = 0

-- факелы в руках игроков: волки держатся от них чуть дальше укуса
local TORCH_FEAR = Config.Cargo.Items.Torch.WolfFear
local function heldTorches(): {Vector3}
	local list = {}
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("ItemId") == "Torch" and m:GetAttribute("Holder") and m.PrimaryPart then
			table.insert(list, m.PrimaryPart.Position)
		end
	end
	return list
end

local function avoidFire(pos: Vector3, torches: {Vector3}): Vector3
	for _, t in torches do
		local d = (pos - t) * Vector3.new(1, 0, 1)
		if d.Magnitude < TORCH_FEAR then
			local out = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
			pos = Vector3.new(t.X, pos.Y, t.Z) + out * TORCH_FEAR
		end
	end
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") then
			local d = (pos - f.Position) * Vector3.new(1, 0, 1)
			if d.Magnitude < W.FireFear then
				local out = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
				pos = Vector3.new(f.Position.X, pos.Y, f.Position.Z) + out * W.FireFear
			end
		end
	end
	return pos
end

RunService.Heartbeat:Connect(function(dt)
	local state = RunState.get("State")
	local base = sledBase()

	-- запуск стаи
	if #pack == 0 then
		if state ~= "Riding" or not base then noise = 0; rideFrom = nil; rideTime = 0 return end
		rideFrom = rideFrom or base.Position
		rideTime += dt
		if rideTime < W.SafeTime or ((base.Position - (rideFrom :: Vector3)) * Vector3.new(1, 0, 1)).Magnitude < W.SafeDist then
			noise = 0; nightRide = 0
			return
		end
		if time() < restUntil then return end
		local motor = Config.Motors[(base.Parent :: Instance):GetAttribute("Engine") or ""]
		if (base.Parent :: Instance):GetAttribute("EngineOn") and motor and motor.Loud then
			noise += dt
			if noise > Config.Engine.NoiseTime then
				noise = 0
				local at, look = roadAhead(W.Ahead)
				if at and spawnPack(at, look) then Remotes.Notify:FireAllClients("🔊 Wolves ahead heard the motor!", "warn") end
				return
			end
		end
		local stage = (RunState.get("Stage") :: number?) or 1
		if RunState.get("Night") and nightPackStage ~= stage and RunState.admin.calm ~= stage then
			nightRide += dt
			if nightRide > Config.DayNight.NightPackAfter then
				nightRide = 0
				local at, look = roadAhead(W.Ahead)
				if at and spawnPack(at, look) then
					nightPackStage = stage
					Remotes.Notify:FireAllClients("🌙 Night wolves are hunting!", "warn")
				end
				return
			end
		else
			nightRide = 0
		end
		for _, t in CollectionService:GetTagged("WolfTrigger") do
			if not t:IsA("BasePart") or t:GetAttribute("Fired") then continue end
			local to = t.Position - base.Position
			-- только впереди: за спиной стая не появляется
			-- логово у ледокола срабатывает и ближе: стая там должна быть всегда
			if to.Magnitude < W.Ahead and to.Magnitude > (if t:GetAttribute("DenAt") then 100 else 160) and to:Dot(t.CFrame.LookVector) > 0 then
				t:SetAttribute("Fired", true)
				if spawnPack(t.Position, t.CFrame.LookVector, t:GetAttribute("DenAt") :: Vector3?, t:GetAttribute("Alpha") == true) then
					if t:GetAttribute("Lair") then lair = true end
					break
				end
			end
		end
		return
	end

	local now = time()
	if waiting then
		if not base or state == "Waiting" or state == "Failed" then clearPack() return end
		local near = math.huge
		local seen = base.Position
		for _, t in targets() do
			local d = (t.pos - den).Magnitude
			if d < near then near = d; seen = t.pos end
		end
		if near < W.WakeDist then
			wake()
		elseif (base.Position - den).Magnitude > (if lair then 900 else W.Ahead + 120) or (not lair and now - packStart > 25 and near > W.PassedDist and base.AssemblyLinearVelocity:Dot(base.Position - den) > 0) then
			clearPack()
			return
		else
			-- стоят: дышат, поглядывают по сторонам, ближе к саням поворачиваются к ним
			for _, w in pack do
				local look = w.root.CFrame.LookVector * Vector3.new(1, 0, 1)
				local want = look
				if near < W.WakeDist * 2.2 then
					local to = (seen - w.pos) * Vector3.new(1, 0, 1)
					if to.Magnitude > 1 then want = to.Unit end
				else
					local a = math.noise(now * 0.12, w.phase) * 6.28
					want = Vector3.new(math.cos(a), 0, math.sin(a))
				end
				look = look:Lerp(want, math.min(1, dt * 2))
				look = if look.Magnitude > 0.05 then look.Unit else want
				local at = w.pos + Vector3.yAxis * math.sin(now * 2.2 + w.phase) * 0.07
				w.root.CFrame = onSlope(at, look)
			end
			return
		end
	end
	if state ~= "Riding" or not base then
		startFlee(nil)
	elseif not fleeing and now - packStart > W.ChaseTime then
		startFlee("The wolves gave up the chase!")
	elseif not fleeing then
		local near = targets()
		local far = #near > 0 -- все сбиты с ног: стая ещё тут
		for _, t in near do
			for _, w in pack do if (w.pos - t.pos).Magnitude < W.GiveUpDist then far = false end end
		end
		if far then startFlee("You outran the wolves!") end
	end

	if fleeing and now - packStart > 3 then clearPack(); return end

	local list = if fleeing then {} else targets()
	local sled = RunState.sled()
	local torches = heldTorches()
	for _, w in pack do
		local goal: Target? = nil
		local best = math.huge
		for _, t in list do
			-- пеший игрок — лёгкая добыча: волки выбирают его охотнее едущего
			local d = (t.pos - w.pos).Magnitude - (if t.riding then 0 else 30)
			if d < best then best = d; goal = t end
		end
		local look = w.root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local move: Vector3
		local bait = if fleeing then nil else baitFor(w.pos)
		if bait then
			goal = nil
			local h = bait.PrimaryPart :: BasePart
			local flat = (h.Position - w.pos) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.5 then look = flat.Unit end
			move = if flat.Magnitude > 3.5 then flat.Unit * packSpeed * dt else Vector3.zero
			if flat.Magnitude <= 4.5 then
				local left = ((bait:GetAttribute("Eat") :: number?) or W.BaitTime) - dt
				bait:SetAttribute("Eat", left)
				if left <= 0 then bait:Destroy() end
				if now > baitTold then baitTold = now + 30; Remotes.Notify:FireAllClients("🐺 The wolves are busy with the meat. Go!", "good") end
			end
		elseif goal then
			-- заходят с разных сторон, а не в одну точку
			local ang = (w.slot / #pack) * math.pi * 2
			local aim = goal.pos + Vector3.new(math.cos(ang), 0, math.sin(ang)) * (if goal.riding then 7 else 1.5)
			local flat = (aim - w.pos) * Vector3.new(1, 0, 1)
			local step = math.min((packSpeed + (if w.alpha then A.SpeedAdd else 0)) * dt, flat.Magnitude)
			move = if flat.Magnitude > 0.05 then flat.Unit * step else Vector3.zero
			if flat.Magnitude > 0.5 then look = flat.Unit end
		else
			-- убегают в лес
			move = look * packSpeed * 1.3 * dt
		end
		local stunned = now < w.stunTo
		if stunned then move *= 0.2 end
		local np = avoidFire(w.pos + move, torches)
		local gy = groundY(np - Vector3.yAxis * HEIGHT, w.pos.Y - HEIGHT)
		-- стена или скала выше прыжка — обходит её сбоку, а не взлетает на неё
		if gy > w.pos.Y - HEIGHT + 3.5 then
			local side = Vector3.new(-move.Z, 0, move.X)
			np = avoidFire(w.pos + side * (if w.slot % 2 == 0 then 1 else -1), torches)
			gy = groundY(np - Vector3.yAxis * HEIGHT, w.pos.Y - HEIGHT)
			if gy > w.pos.Y - HEIGHT + 3.5 then np = w.pos; gy = w.pos.Y - HEIGHT end
		end
		np = Vector3.new(np.X, gy + HEIGHT, np.Z)
		w.pos = np
		local moving = move.Magnitude > 0.01
		local bob = if moving then math.abs(math.sin(now * 14 + w.phase)) * 0.7 else 0
		local pitch = if moving then math.sin(now * 14 + w.phase) * 0.12 else 0
		w.root.CFrame = onSlope(np + Vector3.yAxis * bob, look) * CFrame.Angles(pitch, 0, 0)

		-- атака
		if goal and not fleeing and not stunned then
			local dist = ((goal.pos - np) * Vector3.new(1, 0, 1)).Magnitude
			local dy = math.abs(goal.pos.Y - np.Y)
			if not goal.riding then
				if dist < W.KnockRange + 1.5 and dy < 8 then knockDown(goal.player, goal.char, np) end
			elseif dist < W.BiteRange and now >= w.nextBite and now >= (riderBiteAt[goal.player] or 0) then
				w.nextBite = now + W.BiteCooldown
				riderBiteAt[goal.player] = now + W.BiteCooldown -- стая кусает одного едущего по очереди, а не вся разом
				-- одна решётка из двух держит каждый второй укус
				if sled and (sled:GetAttribute("WolfProof") or (sled:GetAttribute("HalfId_Sides") and math.random() < 0.5)) then
					-- решётка с шипами: волк укололся и отскочил, до едущих не достал
					w.stunTo = now + W.HitStun * 2
					SledLook.wear(sled, "Sides", Config.Care.GuardBite)
					if not guardTold then
						guardTold = true
						Remotes.Notify:FireAllClients("🛡 The wolf guard holds! Wolves can't reach the riders", "good")
					end
					continue
				end
				-- укус едущего: сани целы, игрок теряет тепло
				local p = goal.player
				local bite = (if w.alpha then A.Bite else W.BiteDamage) * W.RiderBiteWarmth
				p:SetAttribute("Warmth", math.max(1, ((p:GetAttribute("Warmth") :: number?) or 100) - bite))
				Remotes.WolfAlert:FireAllClients("bite", goal.pos)
				if (biteTold[p] or 0) < now then
					biteTold[p] = now + 8
					Remotes.Notify:FireClient(p, "🐺 A wolf bit you! Shoot it or outrun the pack", "warn")
				end
			end
		end
	end
end)

RunState.RunReset.Event:Connect(clearPack)
-- админка и проверки из Studio: workspace.DebugWolves = "pack", "alpha" или "clear"
workspace:GetAttributeChangedSignal("DebugWolves"):Connect(function()
	local what = workspace:GetAttribute("DebugWolves")
	if type(what) ~= "string" then return end
	workspace:SetAttribute("DebugWolves", nil)
	if what == "clear" then clearPack() return end
	workspace:SetAttribute("DebugSpot", nil)
	for _, d in {130, 160, 100, 200, 260, 320} do
		local at, look = roadAhead(d)
		if at and spawnPack(at, look, nil, what == "alpha") then workspace:SetAttribute("DebugSpot", den) break end
	end
end)
Players.PlayerRemoving:Connect(function(p) knockCd[p] = nil; biteTold[p] = nil; riderBiteAt[p] = nil end)
