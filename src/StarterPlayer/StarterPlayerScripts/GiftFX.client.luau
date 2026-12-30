--!strict
-- Новогодние подарки у игрока (GiftService). Лежащий светится: столб света видно с дороги, вокруг кружат два огонька со шлейфами, по снегу
-- расходятся кольца, поднимаются блёстки; у каждого цвета коробки свой свет. Взял — вспышка. На санях остаются только редкие искры.
-- Сданный в лагере взлетает над санями и рассыпается. Здесь же огоньки и вихрь новогодней ёлки (метка NewYearTree).
-- Днём снег белый, и чистое свечение на нём пропадает: цвета густые, а прибавления света (glow) мало.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GiftFx") :: RemoteEvent
local rgb = Color3.fromRGB
local GOLD, WARM, WHITE = rgb(255, 196, 84), rgb(255, 236, 180), Color3.new(1, 1, 1)

local FLATLY = Enum.ParticleOrientation.VelocityPerpendicular
local UP = Vector3.yAxis
type Style = { main: Color3, pale: Color3, tall: number }
local STYLE: {[string]: Style} = {
	GiftRed = { main = rgb(255, 74, 84), pale = rgb(255, 196, 110), tall = 8 },
	GiftBlue = { main = rgb(40, 160, 255), pale = rgb(130, 236, 255), tall = 8 },
	GiftGold = { main = rgb(255, 164, 20), pale = rgb(255, 232, 120), tall = 13 },
	GiftBig = { main = rgb(176, 90, 255), pale = rgb(232, 200, 255), tall = 13 },
	GiftHop = { main = rgb(70, 206, 110), pale = rgb(206, 255, 170), tall = 8 },
	GiftCozy = { main = rgb(255, 128, 48), pale = rgb(255, 220, 150), tall = 8 },
	GiftBoom = { main = rgb(255, 70, 160), pale = rgb(255, 212, 96), tall = 10 },
}

-- огонёк со шлейфом; вернёт функцию, которая ставит его в точку
local function mote(host: BasePart, color: Color3, pale: Color3, size: number, life: number): ((Vector3) -> (), Trail, ParticleEmitter)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name = "Shine"; b.Name = "Shine"; a.Parent = host; b.Parent = host
	local tr = Instance.new("Trail"); tr.Name = "Shine"; tr.Attachment0 = a; tr.Attachment1 = b; tr.Lifetime = life; tr.FaceCamera = true; tr.MinLength = 0.05; tr.LightInfluence = 0; tr.LightEmission = 0.35
	tr.Color = Vfx.tint(pale, color); tr.Transparency = Vfx.curve({0, 0.1, 0.5, 0.55, 1, 1}); tr.WidthScale = Vfx.curve({0, 1, 1, 0.1}); tr.Parent = host
	local e = Vfx.emitter(a, { tex = "orb", color = Vfx.tint(pale), size = {0, size * 3.6, 1, size * 3}, alpha = {0, 0.2, 1, 0.5}, life = {0.08, 0.1}, speed = {0, 0}, rate = 40, glow = 0.6, light = 0, still = true, bright = 1.6 })
	e.LockedToPart = true
	return function(p: Vector3) a.WorldPosition = p + UP * size / 2; b.WorldPosition = p - UP * size / 2 end, tr, e
end

type Shine = { m: Instance, h: BasePart, s: Style, seed: number, wide: number, mode: number, always: {ParticleEmitter}, lying: {any}, motes: {(Vector3) -> ()}, light: PointLight, foot: Attachment, head: Attachment, beam: Beam, near: boolean, conn: RBXScriptConnection?, on: BasePart?, rel: CFrame?, loose: boolean  }
local shines: {[Instance]: Shine} = {}
local function sledBase(): BasePart?
	for _, s in CollectionService:GetTagged("Sled") do
		if s:IsA("Model") and s:IsDescendantOf(workspace) and s.PrimaryPart then return s.PrimaryPart end
	end
	return nil
end
-- 2 — лежит, 1 — на санях, 0 — в руках или у вороны. aboard — просто брошен в сани: столб света слепил бы водителя
local function modeOf(m: Instance, aboard: boolean): number
	if m:GetAttribute("Holder") ~= nil or m:GetAttribute("CrowCarried") then return 0 end
	return if aboard or m:GetAttribute("Attached") == true then 1 else 2
end
local function aboard(h: BasePart, base: BasePart?): boolean
	if not base then return false end
	local l = base.CFrame:PointToObjectSpace(h.Position)
	return math.abs(l.X) < 5 and math.abs(l.Z) < 15 and l.Y > -1 and l.Y < 9
end
local function apply(q: Shine)
	for _, e in q.always do e.Enabled = q.mode > 0 and q.near end
	for _, e in q.lying do e.Enabled = q.mode == 2 and q.near end
	q.beam.Enabled = q.mode == 2 -- вдали остаётся только столб света
end
-- где низ и верх столба: он стоит прямо, как бы ни лежала коробка
local function settle(q: Shine)
	local at, cf, s = q.h.Position, q.h.CFrame, q.h.Size
	local half = (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
	q.foot.WorldCFrame = CFrame.new(at - UP * (half - 0.12))
	q.head.WorldPosition = at + UP * q.s.tall
end
local function shine(m: Instance, h: Instance)
	if h.Name ~= "Handle" or not h:IsA("BasePart") or shines[h] then return end
	local s = STYLE[(m:GetAttribute("ItemId") :: string?) or ""] or STYLE.GiftRed
	local gold = s == STYLE.GiftGold
	local wide = math.max(h.Size.X, h.Size.Z)
	local foot, head, mid = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
	for _, a in {foot, head, mid} do a.Name = "Shine"; a.Parent = h end
	mid.Position = Vector3.new(0, h.Size.Y * 0.2, 0)
	-- столб света: мягкая круглая картинка, вытянутая вверх
	local beam = Instance.new("Beam"); beam.Name = "Shine"; beam.Attachment0 = foot; beam.Attachment1 = head; beam.FaceCamera = true; beam.Segments = 2
	beam.Texture = Vfx.TEX.spark; beam.ZOffset = -0.8; beam.TextureMode = Enum.TextureMode.Stretch; beam.TextureLength = 1; beam.TextureSpeed = 0; beam.LightEmission = 0.3; beam.LightInfluence = 0
	beam.Color = Vfx.tint(s.pale, s.main, s.main); beam.Transparency = Vfx.curve({0, 0.35, 0.4, 0.45, 1, 1}); beam.Width0 = wide * 2.6; beam.Width1 = wide * 1.8; beam.Parent = h
	local twinkle = Vfx.emitter(mid, { tex = "star", color = Vfx.tint(WHITE, s.pale), size = {0, 0, 0.35, if gold then 1.7 else 1.2, 1, 0}, alpha = {0, 0, 1, 0.2}, life = {0.45, 0.8}, speed = {0.8, 2.4}, spread = {70, 70}, glow = 0.5, light = 0,
		rate = if gold then 3 else 1.8, bright = 1.6, z = 0.6 })
	local lying: {any} = {
		beam,
		-- большая звезда вспыхивает на бантике
		Vfx.emitter(mid, { tex = "star", color = Vfx.tint(WHITE, s.pale, s.main), size = {0, 0, 0.4, if gold then 4.6 else 3.2, 1, 0}, alpha = {0, 0.1, 1, 0.3}, life = {0.7, 0.9}, speed = {0, 0}, glow = 0.6, light = 0, rate = if gold then 0.7 else 0.45, spin = 40, bright = 1.3, z = -0.5 }),
		-- веер лучей медленно поворачивается за коробкой
		Vfx.emitter(mid, { tex = "rays", color = Vfx.tint(s.pale, s.main), size = {0, wide * 3.4, 0.5, wide * (if gold then 6 else 4.6), 1, wide * 3.4}, alpha = {0, 1, 0.3, 0.5, 0.7, 0.5, 1, 1}, life = {3, 3}, speed = {0, 0}, glow = 0.25, light = 0, rate = 0.5, spin = 22, z = -1.2 }),
		-- кольца по снегу
		Vfx.emitter(foot, { tex = "ring", color = Vfx.tint(s.pale, s.main), size = {0, wide * 0.8, 1, wide * (if gold then 5 else 3.8)}, alpha = {0, 1, 0.15, 0.15, 1, 1}, life = {1.7, 1.7}, speed = {0.02, 0.02}, spread = {0, 0}, glow = 0.25, light = 0, rate = 0.75, orient = FLATLY, still = true }),
		-- цветной свет на снегу
		Vfx.emitter(foot, { tex = "orb", color = Vfx.tint(s.main), size = {0, wide * 3.4, 0.5, wide * 4.2, 1, wide * 3.4}, alpha = {0, 1, 0.3, 0.6, 0.7, 0.6, 1, 1}, life = {2.2, 2.2}, speed = {0.01, 0.01}, spread = {0, 0}, glow = 0.2, light = 0, rate = 1, orient = FLATLY, still = true }),
		-- блёстки тянутся вверх по столбу
		Vfx.emitter(foot, { tex = "orb", color = Vfx.tint(s.pale, s.main), size = {0, 0, 0.2, 0.34, 1, 0}, alpha = {0, 0, 1, 0.3}, life = {1.6, 3}, speed = {1.4, 2.8}, spread = {16, 16}, glow = 0.4, light = 0, rate = if gold then 9 else 6, bright = 1.5 }),
	}
	local motes = {}
	for i = 1, if gold then 3 else 2 do
		local move, tr, e = mote(h, if i == 2 then s.pale else s.main, if i == 2 then WHITE else s.pale, 0.16, 0.6)
		motes[i] = move; table.insert(lying, tr); table.insert(lying, e)
	end
	local light = Instance.new("PointLight"); light.Name = "Shine"; light.Color = s.main; light.Range = if gold then 15 else 11; light.Brightness = 0; light.Shadows = false; light.Parent = h
	table.insert(lying, light)
	local q: Shine = { m = m, h = h, s = s, seed = math.random() * 20, wide = wide, mode = modeOf(m, aboard(h, sledBase())), always = { twinkle }, lying = lying, motes = motes, light = light, foot = foot, head = head, beam = beam, near = (h.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 170, conn = nil, on = nil, rel = nil, loose = false }
	shines[h] = q
	settle(q); apply(q)
	q.conn = m.AttributeChanged:Connect(function(name)
		if name ~= "Holder" and name ~= "Attached" and name ~= "CrowCarried" then return end
		local was = q.mode
		q.mode = modeOf(m, aboard(h, sledBase()))
		if q.mode == was then return end
		apply(q)
		if was == 2 and m:GetAttribute("Holder") ~= nil then
			-- взяли: коробка выдыхает свет
			Vfx.burst(h.Position, 16, { tex = "star", color = Vfx.tint(WHITE, s.pale, s.main), size = {0, 0.9, 1, 0}, alpha = {0, 0, 1, 0.5}, life = {0.35, 0.8}, speed = {5, 12}, drag = 3, accel = UP * -8, glow = 0.5, light = 0, bright = 1.6 })
			Vfx.wave(h.Position - UP * h.Size.Y / 2, 2.4, s.main, 0.5, 0.8)
			Sfx.play("Bell", h.Position, 0.2, if gold then 1.35 else 1.75, 60)
		end
	end)
end
-- раз в полсекунды: выгруженные вдали убираем (подъедут снова — вспыхнут заново), далёкие притушаем, на санях запоминаем место
local function tidy(q: Shine, eye: Vector3, base: BasePart?)
	if not q.h:IsDescendantOf(workspace) then
		if q.conn then q.conn:Disconnect() end
		for _, x in q.h:GetChildren() do if x.Name == "Shine" or x == q.light or x:IsA("Attachment") then x:Destroy() end end
		shines[q.h] = nil
		return
	end
	local mode = modeOf(q.m, aboard(q.h, base))
	if mode ~= q.mode then q.mode = mode; apply(q) end
	local far = (q.h.Position - eye).Magnitude
	local near = far < (if q.near then 190 else 170)
	if near ~= q.near then q.near = near; apply(q) end
	if q.mode == 2 and not near then settle(q) end
	local w = if q.mode == 1 then q.h:FindFirstChild("PropWeld") else nil
	if w and w:IsA("Weld") and w.Part0 then q.on = w.Part0; q.rel = w.C0; q.loose = false
	elseif q.mode ~= 1 then
		if q.loose then q.on = nil end
		q.loose = true
	end
end
-- вдали модель приходит без деталей: они догружаются, когда сани подъехали, и уходят, когда отъехали
local function added(m: Instance)
	m.ChildAdded:Connect(function(h) shine(m, h) end)
	local h = m:FindFirstChild("Handle")
	if h then shine(m, h) end
end
CollectionService:GetInstanceAddedSignal("Gift"):Connect(added)
for _, m in CollectionService:GetTagged("Gift") do added(m) end

---------------------------------------------------------------- ёлка
local SEE = 420 -- с какого расстояния она оживает
type Tree = { m: Model, at: Vector3, tall: number, host: BasePart, motes: {{ move: (Vector3) -> (), tr: Trail, k: number }}, light: PointLight, halo: (number, Vector3?) -> (), seed: number, lamps: {[string]: {ParticleEmitter}} }
local trees: {[Model]: Tree} = {}
local LIT = { BulbsA = rgb(255, 206, 84), BulbsB = rgb(255, 84, 104) } :: {[string]: Color3}
-- где в модели ёлки висят лампочки (x, y, z подряд): вокруг горящих вспыхивает мягкий свет
local LAMPS = {
	BulbsA = { -0.88, 12.60, 0.47, 0.56, 11.54, -1.68, -1.53, 10.64, 1.31, 2.23, 10.32, 0.14, -1.38, 9.46, -2.12, -1.88, 9.13, 2.05, 2.54, 8.68, 1.52, 1.23, 7.64, -2.51, -2.88, 7.35, -1.04, -1.22, 6.98, 3.15, 3.14, 7.01, 2.00,
		2.32, 6.12, -2.28, -2.09, 5.80, -3.04, -3.75, 5.66, 1.41, 0.01, 5.19, 4.17, 4.02, 5.20, 1.97, 3.33, 4.12, -1.95, -0.79, 3.88, -4.06, -4.39, 3.25, -1.03, -3.38, 3.23, 3.52, 1.11, 3.10, 4.93 },
	BulbsB = { 1.17, 11.81, 0.63, -1.36, 10.77, -1.01, 0.66, 10.42, 1.97, 1.55, 10.36, -1.74, -2.50, 9.30, -0.32, 0.53, 8.99, 2.75, 2.93, 8.65, -0.75, -1.11, 7.49, -2.71, -2.83, 7.16, 1.36, 1.15, 6.89, 3.38, 3.59, 6.89, -0.33,
		0.12, 5.88, -3.39, -3.54, 5.55, -1.04, -2.38, 5.54, 3.45, 2.46, 5.32, 3.69, 4.20, 4.82, 0.10, 1.64, 4.00, -3.81, -2.98, 3.49, -3.01, -4.53, 3.14, 1.31, -1.39, 3.36, 4.97, 3.26, 3.06, 3.81 },
} :: {[string]: {number}}
local function wake(m: Model)
	local at, tall = m:GetAttribute("At") :: Vector3?, (m:GetAttribute("Tall") :: number?) or 15
	if not at or trees[m] then return end
	local host = Vfx.ghost(Vector3.new(9, 1, 9) * (tall / 15), workspace.CurrentCamera); host.Name = "TreeShine"; host.Position = at + UP * (tall + 1)
	local star = Vfx.ghost(Vector3.one, host); star.Position = at + UP * tall * 0.925
	-- снежок и золотая пыль сыплются с веток
	Vfx.emitter(host, { tex = "snow", color = Vfx.tint(WHITE, WARM), size = {0, 0, 0.1, 0.34, 1, 0.22}, alpha = {0, 0.1, 0.8, 0.2, 1, 1}, life = {4, 7}, speed = {1.8, 3.2}, spread = {16, 16}, rate = 8, dir = Enum.NormalId.Bottom, glow = 0.3, light = 0.3, spin = 60 })
	Vfx.emitter(host, { tex = "orb", color = Vfx.tint(WARM, GOLD), size = {0, 0, 0.2, 0.42, 1, 0}, alpha = {0, 0, 1, 0.3}, life = {3, 5}, speed = {1.8, 3.4}, spread = {14, 14}, rate = 9, dir = Enum.NormalId.Bottom, glow = 0.5, light = 0, bright = 1.6 })
	Vfx.emitter(star, { tex = "star", color = Vfx.tint(WHITE, WARM, GOLD), size = {0, 0, 0.4, 5.5, 1, 0}, alpha = {0, 0.1, 1, 0.4}, life = {0.9, 1.3}, speed = {0, 0}, rate = 1.3, glow = 0.6, light = 0, spin = 25, bright = 1.8, z = 1.5 })
	Vfx.emitter(star, { tex = "star", color = Vfx.tint(WARM, GOLD), size = {0, 0, 0.3, 0.9, 1, 0}, alpha = {0, 0, 1, 0.3}, life = {0.7, 1.4}, speed = {2, 5}, rate = 7, glow = 0.5, light = 0, accel = UP * -3, bright = 1.6 })
	local light = Instance.new("PointLight"); light.Color = GOLD; light.Range = 30; light.Brightness = 1.4; light.Shadows = false
	local mid = Vfx.ghost(Vector3.one, host); mid.Position = at + UP * 5; light.Parent = mid
	local motes = {}
	for i, c in { GOLD, rgb(255, 96, 104), rgb(90, 200, 255) } do
		local move, tr = mote(host, c, WHITE:Lerp(c, 0.35), 0.24, 0.9)
		motes[i] = { move = move, tr = tr, k = -1 }
	end
	local lamps: {[string]: {ParticleEmitter}} = {}
	local cf, k = m:GetPivot(), m:GetScale()
	for name, list in LAMPS do
		local set = {}
		if m:GetAttribute("Own") then
			for i = 1, #list, 3 do
				local a = Instance.new("Attachment"); a.Parent = host
				a.WorldPosition = (cf * CFrame.new(Vector3.new(list[i], list[i + 1], list[i + 2]) * k)).Position
				table.insert(set, Vfx.emitter(a, { tex = "orb", color = Vfx.tint(LIT[name]), size = {0, 1.2 * k, 0.5, 1.7 * k, 1, 1.2 * k}, alpha = {0, 1, 0.25, 0.35, 0.7, 0.35, 1, 1}, life = {0.95, 0.95}, speed = {0.01, 0.01}, rate = 0, glow = 0.8, light = 0, z = 0.6, bright = 1.4 }))
			end
		end
		lamps[name] = set
	end
	trees[m] = { lamps = lamps, m = m, at = at, tall = tall, host = host, motes = motes, light = light, halo = Vfx.halo(star, 9, GOLD, 460), seed = math.random() * 9 }
end
local function sleep(t: Tree) t.host:Destroy(); trees[t.m] = nil end

-- гирлянда: лампочки A и B горят по очереди
local turnAt, turn = 0, false
local lookAt = 0
RunService.PreRender:Connect(function()
	local now, eye = os.clock(), workspace.CurrentCamera.CFrame.Position
	for _, q in shines do
		if q.mode ~= 2 or not q.near or not q.h.Parent then continue end
		local t = now + q.seed
		settle(q)
		q.light.Brightness = 0.4 + 0.15 * math.sin(t * 2.3)
		q.beam.Width0 = q.wide * (2.6 + 0.35 * math.sin(t * 2.3))
		local at = q.h.Position
		for i, move in q.motes do
			local a = t * 2.6 + i * 2 * math.pi / #q.motes
			local r = q.wide * 0.5 + 0.75 + 0.2 * math.sin(t * 1.3 + i)
			move(at + Vector3.new(math.cos(a) * r, 0.75 + 0.75 * math.sin(t * 1.15 + i * 2.4), math.sin(a) * r))
		end
	end
	if now > lookAt then
		lookAt = now + 0.5
		local base = sledBase()
		for _, q in table.clone(shines) do tidy(q, eye, base) end
		for _, m in CollectionService:GetTagged("NewYearTree") do
			local at = m:GetAttribute("At")
			if typeof(at) == "Vector3" and (at - eye).Magnitude < SEE and m:IsDescendantOf(workspace) and m:FindFirstChildWhichIsA("MeshPart", true) then wake(m) end
		end
		for m, t in trees do if not m:IsDescendantOf(workspace) or (t.at - eye).Magnitude > SEE + 40 or not m:FindFirstChildWhichIsA("MeshPart", true) then sleep(t) end end
	end
	for _, t in trees do
		local k = now + t.seed
		t.light.Brightness = 0.6 + 0.15 * math.sin(k * 1.9)
		t.halo(0.75 + 0.25 * math.sin(k * 2.1))
		for i, w in t.motes do
			-- вихрь: сверху вниз по спирали, внизу огонёк гаснет и начинает снова от звезды
			local u = (k / 4.2 + i / #t.motes) % 1
			w.tr.Enabled = u > 0.02 and u < 0.97
			if u < w.k then w.tr:Clear() end
			w.k = u
			local a = u * 6 * math.pi + i * 2.1
			local r = (0.9 + 6.3 * u ^ 0.9) * t.tall / 15 -- снаружи шаров и бантов
			w.move(t.at + Vector3.new(math.cos(a) * r, (t.tall - 1.2) * (1 - u) + 0.8, math.sin(a) * r))
		end
	end
	if now > turnAt then
		turnAt = now + 0.75; turn = not turn
		for m, t in trees do
			for name, c in LIT do
				if (name == "BulbsA") == turn and (t.at - eye).Magnitude < 170 then for _, e in t.lamps[name] do e:Emit(1) end end
				local p = m:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					TweenService:Create(p, TweenInfo.new(0.3), { Color = if (name == "BulbsA") == turn then c else c:Lerp(rgb(60, 34, 40), 0.72) }):Play()
				end
			end
		end
	end
end)

Fx.OnClientEvent:Connect(function(list: {Model})
	local base = sledBase()
	for i, m in list do
		-- вещь далеко и сюда не загружена
		local h = typeof(m) == "Instance" and m:FindFirstChild("Handle")
		if not h or not h:IsA("BasePart") then continue end
		local copy: {{p: BasePart, at: CFrame, size: Vector3}} = {}
		local from = h.CFrame
		for _, d in m:GetChildren() do
			if not d:IsA("BasePart") or d == h then continue end
			local c = d:Clone()
			for _, x in c:GetChildren() do if not x:IsA("SurfaceAppearance") and not x:IsA("DataModelMesh") then x:Destroy() end end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.LocalTransparencyModifier = 0
			c.CFrame = d.CFrame; c.Parent = workspace.CurrentCamera
			table.insert(copy, { p = c, at = from:ToObjectSpace(d.CFrame), size = c.Size })
			d.LocalTransparencyModifier = 1
		end
		-- летит вместе с санями или прицепом, даже если они едут: место на них помним с дороги, сервер подарок уже открепил
		local q = shines[h]
		local base = if q and q.on then q.on else base
		local rel = if q and q.on then q.rel elseif base and (base.Position - from.Position).Magnitude < 25 then base.CFrame:ToObjectSpace(from) else nil
		task.spawn(function()
			local t, TIME = -(i - 1) * 0.11, 0.75 -- взлетают по очереди, до этого стоят на санях
			local cf = from
			while t < TIME do
				t += RunService.Heartbeat:Wait()
				local k = math.clamp(t / TIME, 0, 1)
				local root = if rel and base and base.Parent then base.CFrame * rel else from
				cf = (root + Vector3.yAxis * 5.5 * (1 - (1 - k) ^ 2)) * CFrame.Angles(0, k * k * 9, 0)
				local s = (1 + 0.35 * math.sin(k * math.pi)) * (if k > 0.85 then (1 - k) / 0.15 * 0.9 + 0.1 else 1)
				for _, c in copy do c.p.Size = c.size * s; c.p.CFrame = cf * (c.at.Rotation + c.at.Position * s) end
			end
			for _, c in copy do c.p:Destroy() end
			Vfx.burst(cf, 26, { tex = "star", color = Vfx.tint(WHITE, WARM, GOLD), size = {0, 1.1, 1, 0}, alpha = {0, 0, 1, 0.6}, life = {0.4, 0.9}, speed = {7, 18}, drag = 3, accel = Vector3.new(0, -14, 0), glow = 1 })
			Vfx.burst(cf, 1, { tex = "ring", color = Vfx.tint(WARM), size = {0, 0.6, 1, 6}, alpha = {0, 0.3, 1, 1}, life = {0.4, 0.4}, speed = {0, 0}, glow = 1, still = true })
			Sfx.play("Bell", cf.Position, 0.45, math.min(1.9, 1.05 + (i - 1) * 0.08), 160)
		end)
	end
end)
