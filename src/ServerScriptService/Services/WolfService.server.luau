--!strict
-- Волки: на контрольных точках из леса выбегает стая и гонится за санями.
-- Быстрый спуск — ушли. Остановились — кусают сани, сбивают пеших. Огня боятся.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local W = Config.Wolves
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

local function groundY(pos: Vector3, fallback: number): number
	local hit = workspace:Raycast(pos + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), ray)
	return if hit then hit.Position.Y else fallback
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

local function buildWolf(): Model
	local m = Instance.new("Model"); m.Name = "Wolf"
	local body = part(m, "Body", Vector3.new(1.7, 1.6, 4), CFrame.new(), FUR); body.Anchored = true
	part(m, "Belly", Vector3.new(1.5, 0.4, 3.4), CFrame.new(0, -0.7, 0), BELLY)
	part(m, "Head", Vector3.new(1.4, 1.3, 1.4), CFrame.new(0, 0.8, -2.4), FUR)
	part(m, "Snout", Vector3.new(0.75, 0.6, 0.9), CFrame.new(0, 0.5, -3.4), BELLY)
	part(m, "Nose", Vector3.new(0.35, 0.25, 0.2), CFrame.new(0, 0.7, -3.9), Color3.fromRGB(20, 20, 20))
	for _, s in {-1, 1} do
		part(m, "Ear", Vector3.new(0.4, 0.55, 0.3), CFrame.new(s * 0.45, 1.65, -2.2), FUR)
		part(m, "Eye", Vector3.new(0.22, 0.22, 0.1), CFrame.new(s * 0.38, 0.95, -3.12), Color3.fromRGB(255, 200, 40), Enum.Material.Neon)
		for _, z in {-1.4, 1.4} do
			part(m, "Leg", Vector3.new(0.45, 1.6, 0.45), CFrame.new(s * 0.55, -1.4, z), FUR)
		end
	end
	part(m, "Tail", Vector3.new(0.45, 0.45, 1.9), CFrame.new(0, 0.4, 2.7) * CFrame.Angles(math.rad(25), 0, 0), FUR)
	for _, p in m:GetChildren() do
		if p ~= body and p:IsA("BasePart") then
			local w = Instance.new("WeldConstraint"); w.Part0 = body; w.Part1 = p; w.Parent = p
		end
	end
	m.PrimaryPart = body
	return m
end

---------------------------------------------------------------- стая
type Wolf = { model: Model, root: BasePart, pos: Vector3, phase: number, slot: number, nextBite: number }
local pack: {Wolf} = {}
local packStart = 0
local fleeing = false

local knockCd: {[Player]: number} = {}

local function clearPack()
	for _, w in pack do w.model:Destroy() end
	table.clear(pack)
	fleeing = false
end

local function sledBase(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end

local packCount = W.Count
local packSpeed = W.Speed
local function spawnPack(trigger: BasePart)
	local base = sledBase()
	if not base then return end
	local dir = trigger.CFrame.LookVector * Vector3.new(1, 0, 1)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
	local right = dir:Cross(Vector3.yAxis)
	clearPack()
	-- на дальних участках стая больше и быстрее
	local D = Config.Difficulty
	local st = (game.ReplicatedStorage.RunInfo:GetAttribute("Stage") :: number?) or 1
	local diff = math.clamp((st - 1) / (D.FullAt - 1), 0, 1)
	packCount = W.Count + math.floor(D.WolfCountAdd * diff + 0.5)
	packSpeed = W.Speed + D.WolfSpeedAdd * diff
	for i = 1, packCount do
		local side = if i % 2 == 0 then 1 else -1
		local p = base.Position - dir * (W.SpawnBack + i * 6) + right * side * (W.SpawnSide + i * 4)
		p = Vector3.new(p.X, groundY(p, base.Position.Y) + HEIGHT, p.Z)
		local m = buildWolf()
		m:PivotTo(CFrame.lookAt(p, Vector3.new(base.Position.X, p.Y, base.Position.Z)))
		m.Parent = folder
		table.insert(pack, { model = m, root = m.PrimaryPart :: BasePart, pos = p, phase = math.random() * 6, slot = i, nextBite = 0 })
	end
	packStart = time()
	fleeing = false
	Remotes.Notify:FireAllClients("🐺 WOLVES! Ride fast downhill or stand by a fire!", "warn")
	Remotes.WolfAlert:FireAllClients("howl", base.Position)
end

local function startFlee(msg: string?)
	if fleeing or #pack == 0 then return end
	fleeing = true
	packStart = time()
	if msg then Remotes.Notify:FireAllClients(msg, "good") end
end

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

-- цели: сани и пешие игроки
type Target = { pos: Vector3, player: Player?, char: Model? }
local function targets(): {Target}
	local list: {Target} = {}
	local base = sledBase()
	if base then table.insert(list, { pos = base.Position }) end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and r and hum.Health > 0 and not hum.SeatPart and not c:GetAttribute("Ragdolled") and not c:GetAttribute("Frozen") then
			table.insert(list, { pos = r.Position, player = p, char = c })
		end
	end
	return list
end

local function avoidFire(pos: Vector3): Vector3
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
		if state ~= "Riding" or not base then return end
		for _, t in CollectionService:GetTagged("WolfTrigger") do
			if t:IsA("BasePart") and not t:GetAttribute("Fired") and (t.Position - base.Position).Magnitude < W.TriggerRadius then
				t:SetAttribute("Fired", true)
				spawnPack(t)
				break
			end
		end
		return
	end

	local now = time()
	if state ~= "Riding" or not base then
		startFlee(nil)
	elseif not fleeing and now - packStart > W.ChaseTime then
		startFlee("The wolves gave up the chase!")
	elseif not fleeing then
		local far = true
		for _, w in pack do if (w.pos - base.Position).Magnitude < W.GiveUpDist then far = false end end
		if far then startFlee("You outran the wolves!") end
	end

	if fleeing and now - packStart > 3 then clearPack(); return end

	local list = if fleeing then {} else targets()
	local sled = RunState.sled()
	for _, w in pack do
		local goal: Target? = nil
		local best = math.huge
		for _, t in list do
			-- пеший игрок — лёгкая добыча: волки выбирают его охотнее саней
			local d = (t.pos - w.pos).Magnitude - (if t.player then 30 else 0)
			if d < best then best = d; goal = t end
		end
		local look = w.root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local move: Vector3
		if goal then
			-- заходят с разных сторон, а не в одну точку
			local ang = (w.slot / packCount) * math.pi * 2
			local aim = goal.pos + Vector3.new(math.cos(ang), 0, math.sin(ang)) * (if goal.player then 1.5 else 7)
			local flat = (aim - w.pos) * Vector3.new(1, 0, 1)
			local step = math.min(packSpeed * dt, flat.Magnitude)
			move = if flat.Magnitude > 0.05 then flat.Unit * step else Vector3.zero
			if flat.Magnitude > 0.5 then look = flat.Unit end
		else
			-- убегают в лес
			move = look * packSpeed * 1.3 * dt
		end
		local np = avoidFire(w.pos + move)
		np = Vector3.new(np.X, groundY(np, w.pos.Y - HEIGHT) + HEIGHT, np.Z)
		w.pos = np
		local moving = move.Magnitude > 0.01
		local bob = if moving then math.abs(math.sin(now * 14 + w.phase)) * 0.7 else 0
		local pitch = if moving then math.sin(now * 14 + w.phase) * 0.12 else 0
		w.root.CFrame = CFrame.lookAt(np + Vector3.yAxis * bob, np + Vector3.yAxis * bob + look) * CFrame.Angles(pitch, 0, 0)

		-- атака
		if goal and not fleeing then
			local dist = ((goal.pos - np) * Vector3.new(1, 0, 1)).Magnitude
			local dy = math.abs(goal.pos.Y - np.Y)
			if goal.player and goal.char then
				if dist < W.KnockRange + 1.5 and dy < 8 then knockDown(goal.player, goal.char, np) end
			elseif sled and base and dist < W.BiteRange and now >= w.nextBite and not sled:GetAttribute("Broken") then
				w.nextBite = now + W.BiteCooldown
				local hp = (sled:GetAttribute("HP") :: number?) or 0
				sled:SetAttribute("HP", math.max(0, hp - W.BiteDamage))
				Remotes.WolfAlert:FireAllClients("bite", base.Position)
			end
		end
	end
end)

RunState.RunReset.Event:Connect(clearPack)
Players.PlayerRemoving:Connect(function(p) knockCd[p] = nil end)
