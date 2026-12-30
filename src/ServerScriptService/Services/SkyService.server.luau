--!strict
-- События, которые устраивает не погода, а сама местность (выбирает и отсчитывает их EventService, RunInfo.Event):
--  Rockfall — камни с горы, Meteors — метеоры (в светящихся руда), Eruption — лавовые бомбы (от них лужи лавы),
--  TreeFall — подгнившие деревья падают на дорогу, ThinIce — остановишься, и лёд проломится,
--  Gale — боковой ветер (силу прикладывает SledController у водителя), GiftDrop — подарки на парашютах.
-- Где упадёт, видно по тени на снегу: она темнеет и растёт, пока камень летит.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Dress = require(ServerStorage.Dress)
local E = Config.Events :: any
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)
local box = Instance.new("Folder"); box.Name = "SkyFall"; box.Parent = workspace

local function notifyAll(text: string, kind: string?) Remotes.Notify:FireAllClients(text, kind or "info") end
local function sledBase(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
local function pick(list: {any}): any return list[rng:NextInteger(1, #list)] end

---------------------------------------------------------------- падающее
type Fall = { m: Model, shadow: BasePart, from: Vector3, to: Vector3, t: number, T: number, r: number, spin: Vector3, kind: string }
local falls: {Fall} = {}
local dropped = 0

local function shadowAt(pos: Vector3): BasePart
	local p = Instance.new("Part"); p.Name = "Shadow"; p.Shape = Enum.PartType.Cylinder; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(24, 28, 44); p.Transparency = 0.9
	p.Size = Vector3.new(0.12, 2, 2); p.CFrame = CFrame.new(pos + Vector3.yAxis * 0.12) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = box
	return p
end
-- удар рисует DisasterFX у игроков: rock, meteor, lava, tree, ice, snow
local function impact(kind: string, pos: Vector3, r: number) (Remotes:WaitForChild("DisasterFx") :: RemoteEvent):FireAllClients("impact", kind, pos, r) end
-- брызги снега, камней или искр
local function puff(pos: Vector3, color: Color3, n: number, glow: boolean?)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1
	p.Size = Vector3.new(5, 0.5, 5); p.Position = pos + Vector3.yAxis * 0.5
	local e = Instance.new("ParticleEmitter"); e.Rate = 0; e.Color = ColorSequence.new(color); e.Lifetime = NumberRange.new(0.7, 1.5); e.Speed = NumberRange.new(12, 30)
	e.SpreadAngle = Vector2.new(55, 55); e.Acceleration = Vector3.new(0, -40, 0); e.LightEmission = if glow then 1 else 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) }); e.Parent = p
	p.Parent = box
	e:Emit(n)
	Debris:AddItem(p, 2)
end
local LOOK: {[string]: {models: {string}, size: {number}}} = {
	Rockfall = { models = {"BoulderA", "BoulderB", "BoulderC"}, size = {6, 10} },
	Meteors = { models = {"Meteor"}, size = {5, 8} },
	Eruption = { models = {"LavaRock"}, size = {5, 7} },
}
local function sized(name: string, cf: CFrame, size: number, solid: number?): Model?
	local src = Dress.source(name)
	if not src then return nil end
	local e = src:GetExtentsSize()
	return Dress.put(name, cf, box, size / math.max(e.X, e.Y, e.Z), solid)
end
local function throw(kind: string, to: Vector3, side: Vector3)
	local L, D = LOOK[kind], E[kind]
	local size = rng:NextNumber(L.size[1], L.size[2])
	local from = to + (if kind == "Rockfall" then side * 46 + Vector3.yAxis * 95 else side * 120 + Vector3.yAxis * 190)
	local m = sized(pick(L.models), CFrame.new(from), size)
	if not m then return end
	m:SetAttribute("Fall", kind); m:SetAttribute("FallSize", size) -- огонь, хвост и свист рисует DisasterFX
	local shadow = shadowAt(to)
	shadow:SetAttribute("Mark", kind); shadow:SetAttribute("R", D.Radius); shadow:SetAttribute("Lands", workspace:GetServerTimeNow() + D.Fall)
	shadow:SetAttribute("At", to)
	table.insert(falls, { m = m, shadow = shadow, from = from, to = to, t = 0, T = D.Fall, r = D.Radius,
		spin = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-3, 3), rng:NextNumber(-4, 4)), kind = kind })
end
local HIT = { Rockfall = "A boulder hit the sled!", Meteors = "A meteor hit the sled!", Eruption = "A lava bomb hit the sled!" }
local function land(f: Fall)
	f.shadow:Destroy()
	local D, F = E[f.kind], RunState.field
	local pos = f.to
	local base = sledBase()
	if base and base.Parent and base.Parent:GetAttribute("InScene") then f.m:Destroy() return end -- все в катсцене: камень не должен лечь на стоящие сани
	if base and ((base.Position - pos) * FLAT).Magnitude < f.r + 1 and math.abs(base.Position.Y - pos.Y) < 14 then F.hitSled(D.Impact, pos, HIT[f.kind]) end
	for _, w in F.people() do
		if not w.riding and (w.root.Position - pos).Magnitude < f.r + 1 then F.hurt(w, pos, D.Damage, 0, 42, "Look at the shadows!") end
	end
	if f.kind == "Rockfall" then
		impact("rock", pos, f.r)
		-- камень остаётся на дороге: его объезжают
		f.m:PivotTo(CFrame.new(pos + Vector3.yAxis * 1.2) * f.m:GetPivot().Rotation)
		local cf, size = f.m:GetBoundingBox()
		local p = Instance.new("Part"); p.Name = "Solid"; p.Shape = Enum.PartType.Ball; p.Anchored = true; p.Transparency = 1; p.CastShadow = false
		p.Size = Vector3.one * math.min(size.X, size.Y, size.Z) * 0.85; p.Position = cf.Position; p.Parent = f.m
		CollectionService:AddTag(f.m, "Obstacle")
		Debris:AddItem(f.m, 40)
		return
	end
	impact(if f.kind == "Eruption" then "lava" else "meteor", pos, f.r)
	f.m:Destroy()
	if f.kind == "Eruption" then
		-- лужа лавы: жжёт (HazardService), потом остывает
		local pool = sized("LavaPool", CFrame.new(pos), 11)
		local hot = Instance.new("Part"); hot.Name = "Lava"; hot.Anchored = true; hot.CanCollide = false; hot.CanQuery = false; hot.CanTouch = false; hot.Transparency = 1
		hot.Size = Vector3.new(8.5, 1.5, 8.5); hot.Position = pos; hot.Parent = box
		-- только что упавшая не бьёт сани второй раз
		task.delay(1.5, function() if hot.Parent then CollectionService:AddTag(hot, "Lava") end end)
		Debris:AddItem(hot, D.Pool); if pool then Debris:AddItem(pool, D.Pool) end
	else
		dropped += 1
		if dropped % D.OreEvery == 0 then
			-- уцелевший метеорит: его колют киркой, как кристалл
			local k = sized("Meteor", CFrame.new(pos - Vector3.yAxis * 1.2), 7)
			if k then
				k.Name = "CrystalNode"; k:SetAttribute("HP", D.OreHits); CollectionService:AddTag(k, "CrystalNode")
				local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(190, 110, 255); l.Range = 22; l.Brightness = 2; l.Parent = k:FindFirstChildWhichIsA("BasePart")
				Debris:AddItem(k, 150)
			end
		end
	end
end

-- куда падает следующий: часть — точно по ходу саней, остальные — вокруг дороги впереди
local function target(kind: string): (Vector3?, Vector3)
	local sec = RunState.section
	local base = sledBase()
	if not sec or not base then return nil, Vector3.xAxis end
	local D = E[kind]
	local dist = (RunState.get("Distance") :: number?) or 0
	local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
	local ahead = speed * D.Fall
	local aimed = rng:NextNumber() < D.Aim and speed > 8
	local far = dist + ahead + (if aimed then 0 else rng:NextNumber(18, 130))
	if RunState.roadAhead(far, 0) then return nil, Vector3.xAxis end -- на узкую дорогу ничего не роняем
	local p, dir = RunState.field.roadPoint(sec, far)
	if not p then return nil, dir end
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local right = dir:Cross(Vector3.yAxis)
	-- «точный» целит в полосу, где сани сейчас: сменил полосу — ушёл
	local lane = if aimed then (base.Position - (RunState.field.roadPoint(sec, dist) or p)):Dot(right) else rng:NextNumber(-half * 1.2, half * 1.2)
	local q = p + right * math.clamp(lane, -half, half)
	if not aimed and ((q - base.Position) * FLAT).Magnitude < D.Radius + 8 then return nil, dir end
	local y = RunState.field.ground(q)
	return if y then Vector3.new(q.X, y, q.Z) else nil, right * (if rng:NextNumber() < 0.5 then 1 else -1)
end

---------------------------------------------------------------- деревья
-- лес не везде подходит к дороге: в начале события впереди, вдали от глаз, встают подгнившие деревья у самой обочины
local function plantRotten()
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return end
	local F = RunState.field
	local list = {}
	for _, t in CollectionService:GetTagged("ChopTree") do
		local h = t:GetAttribute("H") :: number?
		if t:IsA("Model") and t:IsDescendantOf(workspace.Track) and h and h >= 26 and h <= 46 then table.insert(list, t) end
	end
	if #list == 0 then return end
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local dist = (RunState.get("Distance") :: number?) or 0
	for ahead = 170, 1400, 85 do
		local p, dir = F.roadPoint(sec, dist + ahead + rng:NextNumber(-20, 20))
		if not p then continue end
		for _, side in (if rng:NextNumber() < 0.5 then {1, -1} else {-1, 1}) do
			local q = p + dir:Cross(Vector3.yAxis) * side * (half + rng:NextNumber(4, 9))
			local y = F.ground(q)
			if y and math.abs(y - p.Y) < 8 then
				local t = pick(list):Clone()
				t:PivotTo(CFrame.new(q.X, y - 0.4, q.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)); t.Parent = sec.folder.Decor
				break
			end
		end
	end
end

local function dropTree()
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return end
	local D, F = E.TreeFall, RunState.field
	local dist = (RunState.get("Distance") :: number?) or 0
	local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
	local fallTime = Config.Trees.FallTime
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local at, p, dir = 0, nil :: Vector3?, Vector3.zAxis
	local best: Model?, bd = nil, 45
	-- у ближней точки дерева может не быть: смотрим дальше по дороге
	for k = 0, 5 do
	at = dist + speed * (fallTime + 0.9) + rng:NextNumber(20, 60) + k * 45
	p, dir = F.roadPoint(sec, at)
	if not p then return end
	for _, t in CollectionService:GetTagged("ChopTree") do
		if t:IsA("Model") and t:IsDescendantOf(workspace.Track) then
			local off = (t:GetPivot().Position - p) * FLAT
			local h = (t:GetAttribute("H") :: number?) or 20
			local side = math.abs(off:Dot(dir:Cross(Vector3.yAxis)))
			local score = math.abs(off:Dot(dir)) + math.max(0, side - h * 0.6) * 0.8
			if side < half + h * 0.75 and h > 18 and score < bd then best, bd = t, score end
		end
	end
	if best then break end
	end
	if not best or not p then return end
	local t = best
	local parent = t.Parent
	CollectionService:RemoveTag(t, "ChopTree")
	for _, d in t:GetDescendants() do if d:IsA("BasePart") then d.CanCollide = false; d.CanQuery = false end end
	local foot = t:GetPivot()
	local h = (t:GetAttribute("H") :: number?) or 20
	local _, near = F.roadPoint(sec, at)
	local way = (p - foot.Position) * FLAT
	way = way - near * way:Dot(near)
	way = if way.Magnitude > 1 then way.Unit else near:Cross(Vector3.yAxis)
	local tip = foot.Position + way * h * 0.7
	local ty = F.ground(tip) or foot.Position.Y
	local angle = math.pi / 2 - math.clamp(math.atan2(ty + 1.5 - foot.Position.Y, h * 0.7), -0.6, 0.6)
	Remotes.PuzzleFx:FireAllClients("crack", foot.Position)
	Remotes.GunFx:FireAllClients("fall", t, way, angle)
	task.wait(fallTime)
	if not t.Parent or not parent then return end
	local ride = RunState.sled()
	if ride and ride:GetAttribute("InScene") then t:Destroy() return end -- упало, пока все в катсцене: на сани не кладём
	-- лежит поперёк дороги
	local axis = Vector3.yAxis:Cross(way)
	t:PivotTo(CFrame.new(foot.Position) * CFrame.fromAxisAngle(axis, angle) * foot.Rotation)
	local trunk = Instance.new("Part"); trunk.Name = "Solid"; trunk.Anchored = true; trunk.Transparency = 1; trunk.CastShadow = false
	trunk.Size = Vector3.new(2.6, 2.6, h * 0.8)
	local a, b = foot.Position + Vector3.yAxis * 1, Vector3.new(tip.X, ty + 1.2, tip.Z)
	trunk.CFrame = CFrame.lookAt(a:Lerp(b, 0.57), b); trunk.Parent = t
	CollectionService:AddTag(t, "Obstacle")
	t.PrimaryPart = trunk
	t:SetAttribute("Kind", "LogPile"); t:SetAttribute("HP", D.Chops)
	CollectionService:AddTag(t, "Barrier") -- топор и отвал работают как на завале (PropService)
	impact("tree", foot.Position:Lerp(tip, 0.7), 8)
	local function under(pos: Vector3, r: number): boolean
		local off = (pos - foot.Position) * FLAT
		local along = off:Dot(way)
		return along > 1 and along < h * 0.92 and (off - way * along).Magnitude < r and math.abs(pos.Y - foot.Position.Y) < 14
	end
	local sb = sledBase()
	if sb and under(sb.Position, 7) then F.hitSled(D.Impact, foot.Position, "A tree fell on the sled!") end
	for _, w in F.people() do if not w.riding and under(w.root.Position, 4) then F.hurt(w, foot.Position, D.Damage, 0, 24, "A tree fell on you!") end end
	task.wait(D.Stay)
	if not t.Parent or not CollectionService:HasTag(t, "Barrier") then return end -- уже срубили
	CollectionService:RemoveTag(t, "Barrier")
	trunk.CanCollide = false
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") and d ~= trunk then game:GetService("TweenService"):Create(d, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = d.CFrame - Vector3.yAxis * 6, Transparency = 1 }):Play() end
	end
	Debris:AddItem(t, 1.7)
end

---------------------------------------------------------------- тонкий лёд
local stillFor, cracked = 0, 0
local function cracks(pos: Vector3, n: number)
	for _ = 1, n do
		local ang, len = rng:NextNumber(0, math.pi * 2), rng:NextNumber(5, 13)
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local y = RunState.field.ground(pos + dir * len * 0.5)
		if not y then continue end
		local p = Instance.new("Part"); p.Name = "Crack"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(30, 74, 120); p.Size = Vector3.new(rng:NextNumber(0.25, 0.6), 0.14, len)
		p.CFrame = CFrame.lookAlong(Vector3.new(pos.X, y + 0.05, pos.Z) + dir * (len * 0.5 + 1), dir); p.Parent = box
		Debris:AddItem(p, 14)
	end
end
local function thinIce(dt: number, since: number)
	local D, base = E.ThinIce, sledBase()
	if not base or since < D.Grace or (base.Parent :: Instance):GetAttribute("Hover") then stillFor, cracked = 0, 0 return end
	local slow = (base.AssemblyLinearVelocity * FLAT).Magnitude < D.MinSpeed
	stillFor = if slow then stillFor + dt else math.max(0, stillFor - dt * 2)
	local want = math.floor(stillFor / D.Break * 4)
	if want > cracked then
		cracked = want
		cracks(base.Position, 4); Remotes.PuzzleFx:FireAllClients("icecrack", base.Position)
		if want == 1 then notifyAll("The ice is cracking! Move!", "bad") end
	elseif want < cracked then cracked = want end
	if stillFor < D.Break then return end
	stillFor, cracked = 0, 0
	local ice = RunState.field.ground(base.Position)
	impact("ice", if ice then Vector3.new(base.Position.X, ice, base.Position.Z) else base.Position, 10)
	cracks(base.Position, 10)
	RunState.field.hitSled(D.Impact, base.Position - base.CFrame.LookVector * 4, "The ice broke! Everyone is soaked")
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and (c:GetPivot().Position - base.Position).Magnitude < 40 then
			p:SetAttribute("Warmth", math.max(5, ((p:GetAttribute("Warmth") :: number?) or 100) - D.Cold))
		end
	end
end

---------------------------------------------------------------- подарки
local LOOT = {"Honey", "Dynamite", "FuelCan", "Battery", "Ammo", "Torch", "Chocolate", "Cocoa", "FlareGun", "StickyGum", "Sausages"}
local function dropGift()
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return end
	local D, F = E.GiftDrop, RunState.field
	local dist = (RunState.get("Distance") :: number?) or 0
	local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
	local p, dir = F.roadPoint(sec, dist + speed * D.Fall * 0.8 + rng:NextNumber(30, 110))
	if not p then return end
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local q = p + dir:Cross(Vector3.yAxis) * rng:NextNumber(-half * 0.8, half * 0.8)
	local y = F.ground(q)
	if not y then return end
	local to = Vector3.new(q.X, y, q.Z)
	local m = sized("Gift", CFrame.new(to + Vector3.yAxis * 110), 5)
	if not m then return end
	m.Name = "SkyGift"
	-- купол и стропы
	local top = Instance.new("Part"); top.Name = "Chute"; top.Anchored = true; top.CanCollide = false; top.CanQuery = false; top.CanTouch = false
	top.Size = Vector3.new(11, 5, 11); top.Color = pick({Color3.fromRGB(214, 60, 66), Color3.fromRGB(70, 160, 96), Color3.fromRGB(236, 178, 60)}); top.Material = Enum.Material.Fabric
	local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Sphere; mesh.Parent = top
	top.CFrame = m:GetPivot() * CFrame.new(0, 13, 0); top.Parent = m
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		local s = Instance.new("Part"); s.Name = "Chute"; s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
		s.Color = Color3.fromRGB(240, 236, 220); s.Material = Enum.Material.Fabric
		local lo, hi = Vector3.new(math.cos(a), 4.4, math.sin(a)), Vector3.new(math.cos(a) * 4.4, 12.4, math.sin(a) * 4.4)
		s.Size = Vector3.new(0.12, 0.12, (hi - lo).Magnitude); s.CFrame = m:GetPivot() * CFrame.lookAt((lo + hi) / 2, hi); s.Parent = m
	end
	local shadow = shadowAt(to)
	local t = 0
	while t < 1 and m.Parent do
		t = math.min(1, t + RunService.Heartbeat:Wait() / D.Fall)
		m:PivotTo(CFrame.new(to + Vector3.yAxis * 110 * (1 - t)) * CFrame.Angles(math.sin(t * 14) * 0.12, t * 3, math.cos(t * 11) * 0.12))
		shadow.Transparency = 0.9 - t * 0.35; shadow.Size = Vector3.new(0.12, 3 + t * 3, 3 + t * 3)
	end
	shadow:Destroy()
	if not m.Parent then return end
	m:PivotTo(CFrame.new(to) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	for _, d in m:GetChildren() do if d.Name == "Chute" then d:Destroy() end end
	puff(to, Color3.fromRGB(255, 255, 255), 25)
	local opened = false
	local function open(by: string)
		if opened then return end
		opened = true
		local scrap = rng:NextInteger(D.Scrap[1], D.Scrap[2])
		RunState.addScrap(scrap)
		local id = pick(LOOT)
		task.spawn(function() RunState.MakeProp:Invoke(id, CFrame.new(to + Vector3.yAxis * 2)) end)
		RunState.giveAll(("%s caught a gift: +%d scrap, +{n} snowflakes"):format(by, scrap), D.Flakes, "good")
		Remotes.PuzzleFx:FireAllClients("solved", to)
		puff(to, Color3.fromRGB(255, 210, 90), 40, true)
		m:Destroy()
	end
	local spot = Instance.new("Part"); spot.Name = "Spot"; spot.Transparency = 1; spot.Anchored = true; spot.CanCollide = false; spot.CanQuery = false; spot.CanTouch = false
	spot.Size = Vector3.one; spot.Position = to + Vector3.yAxis * 2; spot.Parent = m
	local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Open"; pr.ObjectText = "the gift"; pr.HoldDuration = 0.3; pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false; pr.Parent = spot
	pr.Triggered:Connect(function(p2: Player) open(p2.DisplayName) end)
	-- наехал санями — тоже поймал
	for _ = 1, 600 do
		task.wait(0.1)
		if opened or not m.Parent then return end
		local b = sledBase()
		if b and (b.Position - to).Magnitude < 9 then open("The crew") return end
	end
	m:Destroy()
end

---------------------------------------------------------------- ход событий
local kind, since, nextAt = "", 0, 0
local function clear()
	for _, f in falls do f.m:Destroy(); f.shadow:Destroy() end
	table.clear(falls)
	box:ClearAllChildren()
	RunState.set("Wind", nil)
end
local windSide, windTo = 1, 0
RunState.RunReset.Event:Connect(clear)
RunState.info:GetAttributeChangedSignal("Event"):Connect(function()
	kind = (RunState.get("Event") :: string?) or ""
	since, nextAt, stillFor, cracked = 0, 0.5, 0, 0
	if kind == "TreeFall" then plantRotten() end
	RunState.set("Wind", nil)
	windTo = 0
end)

RunService.Heartbeat:Connect(function(dt)
	for i = #falls, 1, -1 do
		local f = falls[i]
		f.t += dt
		local k = math.min(1, f.t / f.T)
		f.m:PivotTo(CFrame.new(f.from:Lerp(f.to, k ^ 1.25)) * CFrame.Angles(f.spin.X * f.t, f.spin.Y * f.t, f.spin.Z * f.t))
		local r = f.r * 2 * (0.35 + 0.65 * k)
		f.shadow.Size = Vector3.new(0.12, r, r); f.shadow.Transparency = 0.88 - 0.45 * k
		if k >= 1 then table.remove(falls, i); land(f) end
	end
	if kind == "" or RunState.get("State") ~= "Riding" or not RunState.field.hurt then return end
	since += dt
	if kind == "ThinIce" then thinIce(dt, since) return end
	if kind == "Gale" then
		-- порывы: дует с одной стороны, потом меняет её
		if since > windTo then windSide = -windSide; windTo = since + rng:NextNumber(6, 10); nextAt = since end
		if since < nextAt then return end
		nextAt = since + 0.2
		local sec = RunState.section
		if not sec then return end
		local _, dir = RunState.field.roadPoint(sec, (RunState.get("Distance") :: number?) or 0)
		local gust = math.clamp((windTo - since) * 0.8, 0, 1) * (0.65 + 0.35 * math.sin(since * 1.7))
		RunState.set("Wind", dir:Cross(Vector3.yAxis) * windSide * E.Gale.Accel * gust)
		return
	end
	if since < nextAt then return end
	if LOOK[kind] then
		nextAt = since + E[kind].Every * rng:NextNumber(0.7, 1.3)
		local to, side = target(kind)
		if to then throw(kind, to, side) end
	elseif kind == "TreeFall" then
		nextAt = since + E.TreeFall.Every
		task.spawn(dropTree)
	elseif kind == "GiftDrop" then
		nextAt = since + E.GiftDrop.Every
		task.spawn(dropGift)
	end
end)
