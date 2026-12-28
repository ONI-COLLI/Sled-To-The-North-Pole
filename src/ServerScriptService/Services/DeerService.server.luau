--!strict
-- Олени на дороге (TZ_Stages, этап 2.2). Не враги, а живое препятствие:
-- днём в лесу и тайге стадо переходит дорогу впереди саней. Наезд — авария и урон саням.
-- Убить нельзя: выстрел или взрыв пугает стадо, и оно убегает с дороги.
-- Олени лежат в workspace.Wolves: так по ним работают прицел и выстрелы (RunState.WolfShot), волки их не трогают.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local D = Config.Enemies.Deer
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)
local Remotes = ReplicatedStorage.Remotes

local folder = workspace:WaitForChild("Wolves")
local Track = workspace:WaitForChild("Track")
local SCALE = 0.7
local source = ServerStorage:FindFirstChild("Models")
source = source and source:FindFirstChild("Creatures")
source = source and source:FindFirstChild("Deer")

-- земля под оленем: дорога и рельеф
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
local function refreshGround()
	local list: {Instance} = {workspace.Terrain}
	for _, sec in Track:GetChildren() do
		local r = sec:FindFirstChild("Road")
		if r then table.insert(list, r) end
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

local HEIGHT = 2.6 -- центр тела над землёй
local function buildDeer(): Model
	local m = Instance.new("Model"); m.Name = "Deer"
	local body = Instance.new("Part"); body.Name = "Body"; body.Size = Vector3.new(1.8, 2.2, 5)
	body.Transparency = 1; body.Anchored = true; body.CanCollide = false; body.CanQuery = false; body.CanTouch = false
	body.Parent = m
	if source then
		local look = (source :: Model):Clone()
		look:ScaleTo(SCALE)
		look:PivotTo(CFrame.new(0, -HEIGHT, 0))
		for _, d in look:GetChildren() do
			if d:IsA("BasePart") then
				d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false
				d.Parent = m
			end
		end
		look:Destroy()
		AnimalRig.rig(m, body, "Deer", CFrame.new(0, -HEIGHT, 0), SCALE) -- голова и ноги на суставах: шевелит WolfFX
	else
		body.Transparency = 0; body.Color = Color3.fromRGB(140, 95, 60)
	end
	m.PrimaryPart = body
	CollectionService:AddTag(m, "Obstacle") -- «на волоске» в StyleService
	return m
end

type Deer = { model: Model, root: BasePart, pos: Vector3, dir: Vector3, delay: number, phase: number, flee: boolean, hit: boolean, jump: number, hp: number }
local herd: {Deer} = {}
local herdAt = 0
local scared = false
local crashed = false -- одна авария на стадо
local triedStage = 0
local rollAt = 0 -- когда в этом участке бросаем кубик

local function clearHerd()
	for _, d in herd do d.model:Destroy() end
	table.clear(herd)
	scared = false
	crashed = false
end

local function biomeOf(stage: number): string?
	local sec = Track:FindFirstChild("Section_" .. stage)
	return sec and sec:GetAttribute("Biome") :: string?
end

local function spawnHerd(base: BasePart)
	clearHerd()
	local vel = base.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local fwd = if vel.Magnitude > 5 then vel.Unit else (base.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local right = fwd:Cross(Vector3.yAxis)
	local side = if math.random() < 0.5 then 1 else -1
	-- стадо выходит на дорогу к тому времени, когда сани до него доедут
	local center = base.Position + fwd * math.clamp(vel.Magnitude * D.AheadTime, D.Ahead[1], D.Ahead[2])
	local n = math.random(D.Count[1], D.Count[2])
	for i = 1, n do
		-- стадо идёт цепочкой поперёк дороги
		local p = center - right * side * (D.Cross + (i - 1) * 4) + fwd * ((math.random() - 0.5) * 14)
		p = Vector3.new(p.X, groundY(p, base.Position.Y) + HEIGHT, p.Z)
		local m = buildDeer()
		local dir = right * side
		m:PivotTo(CFrame.lookAt(p, p + dir))
		m.Parent = folder
		table.insert(herd, { model = m, root = m.PrimaryPart :: BasePart, pos = p, dir = dir, delay = (i - 1) * 0.5 + math.random() * 0.3,
			phase = math.random() * 6, flee = false, hit = false, jump = 0, hp = D.HP })
	end
	herdAt = time()
	Remotes.Notify:FireAllClients("🦌 Deer crossing ahead! Slow down or steer around", "warn")
end

-- выстрел, взрыв или удар: стадо разбегается с дороги, кто где стоит — в свою сторону
local function scare()
	if scared then return end
	scared = true
	for _, d in herd do d.flee = true end
end

RunState.WolfShot.Event:Connect(function(by: Player, model: Model, damage: number, dir: Vector3)
	for i, d in herd do
		if d.model == model then
			scare()
			d.hp -= damage
			if d.hp > 0 then return end
			-- добыли: падает, рядом мясо
			table.remove(herd, i)
			model:SetAttribute("Dead", true)
			CollectionService:RemoveTag(model, "Obstacle")
			d.root.CanCollide = true; d.root.Anchored = false
			d.root.AssemblyLinearVelocity = dir * Vector3.new(1, 0, 1) * 18 + Vector3.yAxis * 14
			d.root.AssemblyAngularVelocity = d.root.CFrame.LookVector * 5
			game:GetService("Debris"):AddItem(model, 8)
			for k = 1, D.Meat do RunState.MakeProp:Invoke("Meat", CFrame.new(d.pos + Vector3.new(k * 1.5 - 2, 1, 0))) end
			Remotes.Notify:FireAllClients(by.DisplayName .. " got a deer: fresh meat", "good")
			return
		end
	end
end)
RunState.Blast.Event:Connect(function(_by: Player, pos: Vector3, radius: number)
	for _, d in herd do if (d.pos - pos).Magnitude < radius * 2 then scare() return end end
end)
RunState.RunReset.Event:Connect(clearHerd)
-- админка и проверки из Studio: workspace.DebugDeer = "herd" или "clear"
workspace:GetAttributeChangedSignal("DebugDeer"):Connect(function()
	local what = workspace:GetAttribute("DebugDeer")
	if type(what) ~= "string" then return end
	workspace:SetAttribute("DebugDeer", nil)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if what == "clear" then clearHerd()
	elseif base then spawnHerd(base); workspace:SetAttribute("DebugSpot", herd[1] and herd[1].pos) end
end)

RunService.Heartbeat:Connect(function(dt)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local now = time()

	if #herd == 0 then
		if not D.Enabled or RunState.get("State") ~= "Riding" or not base or RunState.get("Night") or RunState.get("Event") == "Midnight" then return end
		local stage = (RunState.get("Stage") :: number?) or 1
		if triedStage ~= stage then
			-- новый участок: раз бросаем кубик через случайное время
			triedStage = stage
			local b = biomeOf(stage)
			rollAt = if b and RunState.admin.calm ~= stage and table.find(D.Biomes, b) and math.random() < D.Chance then now + D.After[1] + math.random() * (D.After[2] - D.After[1]) else math.huge
		end
		if now >= rollAt and base.AssemblyLinearVelocity.Magnitude > D.MinSledSpeed then
			rollAt = math.huge
			spawnHerd(base)
		end
		return
	end

	-- стадо ушло: через 25 с после появления или когда сани далеко
	local far = not base or (herd[1].pos - base.Position).Magnitude > 400
	if now - herdAt > 25 or far then clearHerd() return end

	local sledVel = if base then base.AssemblyLinearVelocity else Vector3.zero
	for _, d in herd do
		local t = now - herdAt - d.delay
		local speed = if d.flee then D.FleeSpeed else (if t > 0 then D.Speed else 0)
		local move = d.dir * speed * dt
		local np = d.pos + move
		local gy = groundY(np, d.pos.Y - HEIGHT)
		-- сбитый олень отлетает дугой
		if d.jump > 0 then
			d.jump = math.max(0, d.jump - dt)
			local k = d.jump / 0.8
			np = Vector3.new(np.X, gy + HEIGHT + math.sin(k * math.pi) * 5, np.Z)
		else
			np = Vector3.new(np.X, gy + HEIGHT, np.Z)
		end
		d.pos = np
		local moving = speed > 0.1
		local bob = if moving then math.abs(math.sin(now * (if d.flee then 13 else 7) + d.phase)) * 0.5 else 0
		d.root.CFrame = CFrame.lookAt(np + Vector3.yAxis * bob, np + Vector3.yAxis * bob + d.dir)

		-- наезд: олень внутри коробки саней
		if base and sled and not crashed and not d.hit and not sled:GetAttribute("Broken") then
			local lp = base.CFrame:PointToObjectSpace(np)
			if math.abs(lp.X) < 4.5 and math.abs(lp.Z) < 14 and math.abs(lp.Y) < 6 and sledVel.Magnitude > 8 then
				d.hit = true
				crashed = true
				d.jump = 0.8
				local away = (np - base.Position) * Vector3.new(1, 0, 1)
				d.dir = if away.Magnitude > 0.1 then away.Unit else base.CFrame.RightVector
				scare()
				-- урон ровно D.Damage: авария считает урон из силы удара
				local impact = D.Damage / Config.Crash.DamagePerImpact
				RunState.ForceCrash:Fire(impact, sledVel)
				Remotes.Notify:FireAllClients("🦌 You hit a deer! The sled is damaged", "bad")
			end
		end
	end
end)
