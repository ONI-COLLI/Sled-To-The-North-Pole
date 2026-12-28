--!strict
-- Набор эффектов для катастроф (только у игрока). Каждый удар собран слоями: вспышка, волна по земле, огонь или снег,
-- искры, обломки, трещины, дым, свет, тряска камеры и звук. Готовые удары — Vfx.impact(вид, место, радиус).
-- Кто включил в Roblox «меньше движения», получает слабую тряску и вспышки.
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Vfx = {}
local rng = Random.new()
local rgb = Color3.fromRGB
local P = "rbxasset://textures/particles/"
-- рисованные картинки (blender/vfx_textures.py). FLIP — мультик 4x4: клуб растёт, рвётся и тает сам
local function id(n: number): string return "rbxassetid://" .. n end
Vfx.TEX = {
	smoke = id(98447610072098), fire = id(98807599161344), magic = id(82514378898706), ring = id(127510274843734), spark = id(70950224448047),
	crack = id(119975903985720), veins = id(98763954357727), gust = id(129427424582667), flakes = id(122147862596079), frost = id(70450338215145),
	glow = id(92789967512990), soft = P .. "smoke_main.dds", core = P .. "explosion01_core_main.dds",
	-- сияние подарков (blender/gift_textures.py): круглый огонёк, звёздочка, веер лучей, снежинка
	orb = P .. "smoke_main.dds", star = P .. "sparkles_main.dds", rays = P .. "sparkles_main.dds", snow = id(122147862596079),
} :: {[string]: string}
local FLIP = { smoke = true, fire = true, magic = true }

---------------------------------------------------------------- мелкие помощники
-- кривая из пар {время, значение, время, значение…}
function Vfx.curve(list: {number}): NumberSequence
	local k = {}
	for i = 1, #list, 2 do table.insert(k, NumberSequenceKeypoint.new(list[i], list[i + 1])) end
	return NumberSequence.new(k)
end
function Vfx.tint(...: Color3): ColorSequence
	local c = {...}
	if #c == 1 then return ColorSequence.new(c[1]) end
	local k = {}
	for i, v in c do table.insert(k, ColorSequenceKeypoint.new((i - 1) / (#c - 1), v)) end
	return ColorSequence.new(k)
end
local curve, tint = Vfx.curve, Vfx.tint
local SOFT = curve({0, 1, 0.12, 0.45, 0.5, 0.65, 1, 1})
local FULL = curve({0, 0.35, 0.06, 0.04, 0.6, 0.12, 1, 0.5}) -- мультик тает сам, прозрачность ему почти не нужна

export type Spec = { tex: string?, color: ColorSequence?, size: {number}?, alpha: {number}?, life: {number}?, speed: {number}?, spread: {number}?, accel: Vector3?,
	drag: number?, glow: number?, light: number?, spin: number?, rate: number?, squash: {number}?, orient: Enum.ParticleOrientation?, dir: Enum.NormalId?, z: number?,
	bright: number?, still: boolean?, inherit: number?, turn: number? }
function Vfx.emitter(parent: Instance, s: Spec): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local tex = s.tex or "smoke"
	e.Texture = Vfx.TEX[tex]
	if FLIP[tex] then e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4; e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot end
	e.Color = s.color or tint(Color3.new(1, 1, 1))
	e.Size = curve(s.size or {0, 1, 1, 3})
	e.Transparency = if s.alpha then curve(s.alpha) elseif FLIP[tex] then FULL else SOFT
	local life, speed, spread = s.life or {0.6, 1.2}, s.speed or {4, 10}, s.spread or {180, 180}
	e.Lifetime = NumberRange.new(life[1], life[2] or life[1]); e.Speed = NumberRange.new(speed[1], speed[2] or speed[1]); e.SpreadAngle = Vector2.new(spread[1], spread[2])
	e.Acceleration = s.accel or Vector3.zero; e.Drag = s.drag or 0
	e.LightEmission = s.glow or 0; e.LightInfluence = s.light or (1 - (s.glow or 0))
	e.Rotation = if s.turn then NumberRange.new(s.turn) elseif s.still then NumberRange.new(0) else NumberRange.new(0, 360)
	local spin = s.spin or 30
	e.RotSpeed = if s.still then NumberRange.new(0) else NumberRange.new(-spin, spin)
	e.Rate = s.rate or 0
	if s.squash then e.Squash = curve(s.squash) end
	if s.orient then e.Orientation = s.orient end
	e.EmissionDirection = s.dir or Enum.NormalId.Top
	e.ZOffset = s.z or 0; e.Brightness = s.bright or 1; e.VelocityInheritance = s.inherit or 0
	e.Parent = parent
	return e
end
function Vfx.spot(at: Vector3 | CFrame, life: number): Attachment
	local a = Instance.new("Attachment"); a.Name = "Vfx"; a.Parent = workspace.Terrain
	a.WorldCFrame = if typeof(at) == "CFrame" then at else CFrame.new(at)
	Debris:AddItem(a, life)
	return a
end
function Vfx.burst(at: Vector3 | CFrame, n: number, s: Spec)
	local life = (s.life or {0.6, 1.2}) :: {number}
	Vfx.emitter(Vfx.spot(at, (life[2] or life[1]) + 0.3), s):Emit(n)
end
-- мягкий круглый ореол вокруг детали; возвращает функцию: яркость 0..1, а с eye дальний ореол виден и сквозь туман —
-- он рисуется на том же луче зрения, но близко и во столько же раз меньше
function Vfx.halo(part: BasePart, size: number, color: Color3, far: number?): (number, Vector3?) -> ()
	local NEAR = 40
	local bb = Instance.new("BillboardGui"); bb.Name = "Halo"; bb.Size = UDim2.fromScale(size, size); bb.LightInfluence = 0; bb.Brightness = 1.4; bb.MaxDistance = far or 330
	local rings = {}
	for i = 1, 7 do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromScale(1.08 - i * 0.14, 1.08 - i * 0.14); f.BorderSizePixel = 0
		f.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), (i / 7) ^ 2 * 0.35); f.BackgroundTransparency = 1; f.ZIndex = i; f.Parent = bb
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = f
		rings[i] = { f = f, a = 0.03 + 0.0065 * i * i }
	end
	bb.Parent = part
	return function(k: number, eye: Vector3?)
		if eye then
			local to = part.Position - eye
			local s = math.min(1, NEAR / math.max(to.Magnitude, 1))
			bb.StudsOffsetWorldSpace = part.CFrame:VectorToObjectSpace(to * (s - 1)); -- движок считает этот сдвиг в осях детали
			 bb.Size = UDim2.fromScale(size * s, size * s)
		end
		for _, r in rings do r.f.BackgroundTransparency = 1 - r.a * k end
	end
end
function Vfx.ghost(size: Vector3, parent: Instance?): Part
	local p = Instance.new("Part"); p.Name = "Vfx"; p.Size = size; p.Transparency = 1; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = parent
	return p
end

---------------------------------------------------------------- камера и экран
local calm = 1
local function readCalm() local ok, on = pcall(function() return GuiService.ReducedMotionEnabled end); calm = if ok and on then 0.25 else 1 end
readCalm()
pcall(function() GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(readCalm) end)

local jolt, drone, seed = 0, 0, 0 -- jolt — толчки, сами затихают; drone — ровная дрожь, её задают каждый кадр
function Vfx.shake(power: number, pos: Vector3?, range: number?)
	local cam = workspace.CurrentCamera
	if pos and cam then power *= math.clamp(1 - (cam.CFrame.Position - pos).Magnitude / (range or 160), 0, 1) end
	jolt = math.min(1.15, jolt + power * calm)
end
local drones: {[string]: number} = {}
function Vfx.tremble(key: string, power: number) drones[key] = if power > 0.003 then power * calm else nil end

RunService:BindToRenderStep("VfxCamera", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local want = 0
	for _, v in drones do want = math.max(want, v) end
	drone += (want - drone) * math.min(1, dt * 6)
	jolt = math.max(0, jolt - dt * (0.55 + jolt * 0.9))
	local k = jolt * jolt + drone * 0.35
	if k < 0.002 then return end
	seed += dt * (13 + 16 * jolt)
	local cam = workspace.CurrentCamera
	cam.CFrame *= CFrame.new(math.noise(seed, 3) * k * 0.5, math.noise(seed, 9) * k * 0.5, 0)
		* CFrame.Angles(math.noise(seed, 0) * k * 0.11, math.noise(seed, 17) * k * 0.09, math.noise(seed, 31) * k * 0.13)
end)

local wash = Instance.new("ColorCorrectionEffect"); wash.Name = "VfxFlash"; wash.Enabled = false; wash.Parent = Lighting
local flashAt = 0
function Vfx.flash(power: number, color: Color3, time: number)
	-- не чаще двух раз в секунду и не до полной белизны: глазам и так хватает
	if os.clock() - flashAt < 0.5 then return end
	flashAt = os.clock()
	local p = math.min(0.4, power) * (if calm < 1 then 0.3 else 1)
	wash.Enabled = true; wash.Brightness = p; wash.TintColor = Color3.new(1, 1, 1):Lerp(color, math.min(1, power * 1.6))
	local t = TweenService:Create(wash, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	t:Play()
	t.Completed:Once(function(st) if st == Enum.PlaybackState.Completed then wash.Enabled = false end end)
end
function Vfx.light(pos: Vector3, color: Color3, range: number, power: number, time: number)
	local a = Vfx.spot(pos, time + 0.1)
	local l = Instance.new("PointLight"); l.Color = color; l.Range = math.min(60, range); l.Brightness = power; l.Parent = a
	TweenService:Create(l, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 }):Play()
end

---------------------------------------------------------------- обломки: летят, прыгают, тают
type Piece = { p: BasePart, pos: Vector3, v: Vector3, r: CFrame, w: Vector3, y: number, t: number, life: number, size: Vector3, hot: Color3?, cold: Color3 }
local pieces: {Piece} = {}
local box = Instance.new("Folder"); box.Name = "VfxParts"; box.Parent = workspace
Vfx.box = box
local pool: {[string]: {BasePart}} = {}
local kits: {[string]: BasePart | false} = {}
local function kit(name: string): BasePart?
	if kits[name] == nil then
		local f = ReplicatedStorage:FindFirstChild("AvalancheParts")
		local m = f and f:FindFirstChild(name)
		local b = m and m:FindFirstChildWhichIsA("BasePart", true)
		if not f then return nil end
		kits[name] = b or false
	end
	return kits[name] or nil
end
local SHAPES = {"SnowClumpS", "SnowClumpM"}
local function piece(sharp: boolean?): (BasePart, string)
	local name = if sharp then "Shard" else SHAPES[rng:NextInteger(1, 2)]
	local free = pool[name]
	if free and #free > 0 then return table.remove(free) :: BasePart, name end
	local src = if sharp then nil else kit(name)
	local p: BasePart
	if src then
		p = src:Clone(); for _, d in p:GetChildren() do d:Destroy() end
	else
		p = Instance.new(if sharp then "CornerWedgePart" else "WedgePart") :: BasePart
	end
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	return p, name
end
export type Chunks = { n: number, color: {Color3}, size: {number}, speed: {number}, up: {number}, hot: Color3?, life: {number}?, mat: Enum.Material?, sharp: boolean?, clear: number? }
function Vfx.chunks(pos: Vector3, c: Chunks)
	if #pieces > 160 then return end
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - pos).Magnitude > 420 then return end
	for _ = 1, c.n do
		local p = piece(c.sharp)
		local s = rng:NextNumber(c.size[1], c.size[2])
		local size = Vector3.new(s * rng:NextNumber(0.7, 1.2), s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1.3))
		local cold = c.color[rng:NextInteger(1, #c.color)]
		local ang, sp = rng:NextNumber(0, math.pi * 2), rng:NextNumber(c.speed[1], c.speed[2])
		p.Material = if c.hot then Enum.Material.Neon else c.mat or Enum.Material.Slate
		p.Color = c.hot or cold; p.Transparency = c.clear or 0; p.Size = size; p.Parent = box
		local life = c.life or {1.6, 2.6}
		table.insert(pieces, { p = p, pos = pos + Vector3.new(math.cos(ang), 0.4, math.sin(ang)) * rng:NextNumber(0, 2), v = Vector3.new(math.cos(ang) * sp, rng:NextNumber(c.up[1], c.up[2]), math.sin(ang) * sp),
			r = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), w = rng:NextUnitVector() * rng:NextNumber(4, 14), y = pos.Y + s * 0.3, t = 0, life = rng:NextNumber(life[1], life[2]), size = size, hot = c.hot, cold = cold })
	end
end
RunService.PreRender:Connect(function(dt)
	if #pieces == 0 then return end
	dt = math.min(dt, 0.05)
	local parts, cfs = {}, {}
	for i = #pieces, 1, -1 do
		local c = pieces[i]
		c.t += dt
		if c.t >= c.life then
			local name = c.p.Name
			pool[name] = pool[name] or {}
			if #pool[name] < 60 then c.p.Parent = nil; table.insert(pool[name], c.p) else c.p:Destroy() end
			pieces[i] = pieces[#pieces]; pieces[#pieces] = nil
			continue
		end
		c.v += Vector3.new(0, -62 * dt, 0)
		c.pos += c.v * dt
		if c.pos.Y < c.y and c.v.Y < 0 then
			c.pos = Vector3.new(c.pos.X, c.y, c.pos.Z)
			c.v = Vector3.new(c.v.X * 0.5, if c.v.Y < -9 then -c.v.Y * 0.32 else 0, c.v.Z * 0.5); c.w *= 0.5
		end
		c.r = CFrame.fromAxisAngle(if c.w.Magnitude > 0.01 then c.w.Unit else Vector3.yAxis, c.w.Magnitude * dt) * c.r
		if c.hot then c.p.Color = (c.hot :: Color3):Lerp(c.cold, math.clamp(c.t / c.life * 1.5, 0, 1)) end
		local left = c.life - c.t
		if left < 0.5 then c.p.Size = c.size * math.max(0.05, left * 2) end
		table.insert(parts, c.p); table.insert(cfs, CFrame.new(c.pos) * c.r)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end)

---------------------------------------------------------------- земля: волна, гарь, трещины, круг-предупреждение
-- плоская частица лежит на земле: летит вверх еле-еле, повёрнута поперёк полёта
local FLATLY = Enum.ParticleOrientation.VelocityPerpendicular
function Vfx.wave(pos: Vector3, r: number, color: Color3, time: number, glow: number?)
	Vfx.burst(pos + Vector3.yAxis * 0.35, 1, { tex = "ring", color = tint(color), size = {0, r * 0.3, 0.5, r * 1.7, 1, r * 2.2}, alpha = {0, 0.1, 0.5, 0.3, 1, 1}, life = {time, time}, speed = {0.02, 0.02}, spread = {0, 0},
		glow = (glow or 0.6) * 0.5, light = 0.3, orient = FLATLY })
end
function Vfx.scorch(pos: Vector3, r: number, color: Color3, time: number)
	Vfx.burst(pos + Vector3.yAxis * 0.22, 3, { color = tint(color), tex = "soft", size = {0, r * 1.7, 1, r * 1.9}, alpha = {0, 1, 0.02, 0.35, 0.75, 0.45, 1, 1}, life = {time * 0.9, time}, speed = {0.01, 0.01}, spread = {0, 0}, light = 1, orient = FLATLY, spin = 0 })
end
-- пыль кольцом от удара
function Vfx.skirt(pos: Vector3, n: number, r: number, color: ColorSequence, time: number?, glow: number?)
	local life = time or 1.3
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2 + rng:NextNumber(0, 1)
		local d = Vector3.new(math.cos(a), 0.16, math.sin(a))
		Vfx.burst(CFrame.lookAlong(pos + Vector3.yAxis * 1.2, d), math.ceil(n / 6), { color = color, size = {0, r * 0.22, 0.4, r * 0.5, 1, r * 0.75}, life = {life * 0.6, life}, speed = {r * 1.6, r * 3.4}, spread = {34, 10}, drag = 3.2,
			accel = Vector3.new(0, 3, 0), glow = glow or 0, light = 1 - (glow or 0) * 0.8, dir = Enum.NormalId.Front })
	end
end
-- наклон земли под точкой: рисунок лежит по склону, а не режет его
local down = RaycastParams.new(); down.FilterType = Enum.RaycastFilterType.Exclude; down.RespectCanCollide = true
function Vfx.floor(pos: Vector3): CFrame
	local skip: {Instance} = { box }
	for _, n in {"Sled", "SkyFall"} do local m = workspace:FindFirstChild(n); if m then table.insert(skip, m) end end
	down.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(pos + Vector3.yAxis * 5, Vector3.yAxis * -14, down)
	local up = if hit and hit.Normal.Y > 0.6 then hit.Normal else Vector3.yAxis
	local side = up:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(if hit then hit.Position else pos, side, up)
end
-- расколотая земля: рисунок на снегу; hot — трещины сначала светятся, потом остывают
function Vfx.cracks(pos: Vector3, r: number, color: Color3, stay: number, hot: Color3?)
	local p = Vfx.ghost(Vector3.new(r * 2.6, 0.1, r * 2.6), box)
	p.CFrame = Vfx.floor(pos) * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local d = Instance.new("Decal"); d.Face = Enum.NormalId.Top; d.Texture = Vfx.TEX.crack; d.Color3 = color; d.Parent = p
	if hot then
		local v = Instance.new("Decal"); v.Face = Enum.NormalId.Top; v.Texture = Vfx.TEX.veins; v.ZIndex = 2
		v.Color3 = Color3.new(hot.R * 5, hot.G * 5, hot.B * 5); v.Parent = p
		TweenService:Create(v, TweenInfo.new(4.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color3 = hot, Transparency = 1 }):Play()
	end
	task.delay(stay, function() TweenService:Create(d, TweenInfo.new(1.5), { Transparency = 1 }):Play() end)
	Debris:AddItem(p, stay + 1.6)
end
-- круг на земле: куда ударит. set зовут каждый кадр, k 0..1 — сколько уже прошло
export type Mark = { set: (Mark, Vector3, number, number) -> (), done: (Mark) -> () }
function Vfx.mark(color: Color3): Mark
	local n = 16
	local parts: {BasePart} = {}
	local cfs = table.create(n * 2, CFrame.new(0, -500, 0))
	for i = 1, n * 2 do
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Neon; p.Color = color; p.Parent = box
		parts[i] = p
	end
	-- и прозрачный круг внутри: видно, где стоять нельзя
	local disc = Instance.new("Part"); disc.Shape = Enum.PartType.Cylinder; disc.Anchored = true; disc.CanCollide = false; disc.CanQuery = false; disc.CanTouch = false; disc.CastShadow = false
	disc.Material = Enum.Material.SmoothPlastic; disc.Color = color; disc.Transparency = 0.8; disc.Parent = box
	local m = {} :: any
	local size = 0
	function m.set(_: any, pos: Vector3, r: number, k: number)
		local spin = os.clock() * 0.7
		local inner = r * math.max(0.06, 1 - k)
		if math.abs(size - r) > 0.05 then
			size = r
			for i = 1, n do parts[i].Size = Vector3.new(r * 0.27, 0.1, 0.75) end
			disc.Size = Vector3.new(0.1, r * 2, r * 2)
		end
		disc.CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2); disc.Transparency = 0.82 - 0.4 * k
		for i = 1, n do
			local a = i / n * math.pi * 2
			cfs[i] = CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, a + spin, 0) * CFrame.new(0, 0, -r)
			-- внутреннее кольцо сжимается: сомкнулось — удар
			parts[n + i].Size = Vector3.new(inner * 0.4, 0.1, 0.5)
			cfs[n + i] = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, a - spin * 1.6, 0) * CFrame.new(0, 0, -inner)
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function m.done(_: any) disc:Destroy(); for _, p in parts do p:Destroy() end end
	return m
end

---------------------------------------------------------------- молния
local function strand(a: Vector3, b: Vector3, bend: number, n: number): {Vector3}
	local pts = { a, b }
	local d = (b - a).Magnitude * bend
	while #pts < n do
		local out = {}
		for i = 1, #pts - 1 do
			table.insert(out, pts[i]); table.insert(out, (pts[i] + pts[i + 1]) / 2 + rng:NextUnitVector() * Vector3.new(1, 0.3, 1) * d)
		end
		table.insert(out, pts[#pts]); pts = out; d *= 0.52
	end
	return pts
end
local function thread(host: BasePart, pts: {Vector3}, w: number, color: Color3, list: {Beam}, clear: number)
	local prev: Attachment? = nil
	for i, p in pts do
		local a = Instance.new("Attachment"); a.Parent = host; a.WorldPosition = p
		if prev then
			local b = Instance.new("Beam"); b.Attachment0 = prev; b.Attachment1 = a; b.FaceCamera = true; b.Segments = 1
			local k0, k1 = 1 - (i - 2) / #pts * 0.5, 1 - (i - 1) / #pts * 0.5
			b.Width0 = w * k0; b.Width1 = w * k1; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 3
			b.Color = ColorSequence.new(color); b.Transparency = NumberSequence.new(clear); b.Parent = host
			table.insert(list, b)
		end
		prev = a
	end
end
function Vfx.bolt(from: Vector3, to: Vector3, color: Color3, width: number)
	local host = Vfx.ghost(Vector3.one, box); host.Position = to
	local function shape(): {Beam}
		local list: {Beam} = {}
		local pts = strand(from, to, 0.13, 33)
		-- белая жила и два всё более прозрачных слоя вокруг
		thread(host, pts, width * 0.8, Color3.new(1, 1, 1), list, 0)
		thread(host, pts, width * 1.9, color, list, 0.5)
		thread(host, pts, width * 4.2, color, list, 0.86)
		for _ = 1, 4 do
			local i = rng:NextInteger(5, #pts - 9)
			local dir = (to - from).Unit + rng:NextUnitVector() * Vector3.new(0.9, 0.25, 0.9)
			thread(host, strand(pts[i], pts[i] + dir * (from - to).Magnitude * rng:NextNumber(0.12, 0.3), 0.16, 9), width * 0.4, color:Lerp(Color3.new(1, 1, 1), 0.5), list, 0.1)
		end
		return list
	end
	task.spawn(function()
		-- разряд бьёт дважды по разным дорожкам и гаснет
		local one = shape(); task.wait(0.07)
		for _, b in one do b.Enabled = false end
		task.wait(0.045)
		local two = shape(); task.wait(0.08)
		for i = 1, 8 do for _, b in two do b.Brightness = 3 * (1 - i / 8); b.Transparency = NumberSequence.new(math.min(1, b.Transparency.Keypoints[1].Value + i * 0.05)) end; task.wait(0.03) end
		host:Destroy()
	end)
	-- мягкое сияние вдоль ствола
	for i = 1, 7 do
		Vfx.burst(from:Lerp(to, i / 7), 1, { tex = "soft", color = tint(color), size = {0, 22, 1, 30}, alpha = {0, 0.88, 1, 1}, life = {0.28, 0.35}, speed = {0, 0}, glow = 1, light = 0 })
	end
end

---------------------------------------------------------------- готовые удары
local SNOW, DUST = rgb(208, 221, 246), rgb(150, 161, 186) -- на ярком снегу белое облако не видно: берём тень снега
local ROCKS = { rgb(92, 96, 108), rgb(116, 118, 128), rgb(74, 78, 92) }
local function sparks(pos: Vector3, n: number, a: Color3, b: Color3, speed: number)
	Vfx.burst(pos + Vector3.yAxis, n, { tex = "spark", color = tint(Color3.new(1, 1, 1), a, b), size = {0, 0.8, 0.7, 0.5, 1, 0}, alpha = {0, 0, 0.7, 0.1, 1, 1}, life = {0.5, 1.5}, speed = {speed * 0.4, speed}, spread = {75, 75}, accel = Vector3.new(0, -58, 0), drag = 0.6,
		glow = 0.7, light = 0, bright = 2.4, squash = {0, 1.2, 1, 0.3}, orient = Enum.ParticleOrientation.VelocityParallel, still = true })
end
-- взрыв с огнём: одинаков по строению у метеора, лавы и молнии, разный по цвету и размеру
local function fireball(pos: Vector3, r: number, tex: string, a: Color3, smoke: Color3)
	Vfx.burst(pos + Vector3.yAxis * 2, 1, { tex = "core", color = tint(Color3.new(1, 1, 1), a), size = {0, r * 1.2, 1, r * 2.6}, alpha = {0, 0.1, 1, 1}, life = {0.1, 0.12}, speed = {0, 0}, glow = 0.8, bright = 2, z = 2 })
	-- столб дыма встаёт позади огня и живёт дольше
	Vfx.burst(pos + Vector3.yAxis * 2, 18, { color = tint(smoke:Lerp(a, 0.12), smoke, smoke:Lerp(Color3.new(0.6, 0.62, 0.68), 0.5)), size = {0, r * 0.4, 0.3, r * 1.1, 1, r * 2.1}, life = {1.5, 3.6}, speed = {r * 0.7, r * 3.4}, spread = {46, 46}, drag = 1.7, accel = Vector3.new(0, 7, 0), light = 0.9, spin = 20, z = -1 })
	-- огонь: шар у земли и языки в стороны
	Vfx.burst(pos + Vector3.yAxis * r * 0.5, 22, { tex = tex, size = {0, r * 0.4, 0.25, r * 1.05, 1, r * 1.4}, life = {0.5, 1.05}, speed = {r * 1.6, r * 6}, spread = {70, 70}, drag = 5, accel = Vector3.new(0, 11, 0), glow = 0.15, light = 0, bright = 1.35, spin = 60, z = 1 })
	Vfx.burst(pos + Vector3.yAxis, 8, { tex = tex, size = {0, r * 0.4, 0.4, r * 1.1, 1, r * 1.2}, life = {0.7, 1.25}, speed = {r * 2.4, r * 4.6}, spread = {22, 22}, drag = 3, accel = Vector3.new(0, 4, 0), glow = 0.15, light = 0, bright = 1.35, spin = 60, z = 1 })
	Vfx.light(pos + Vector3.yAxis * 6, a, 60, 3, 0.8)
end
local HITS: {[string]: (Vector3, number) -> ()} = {
	rock = function(pos, r)
		Vfx.wave(pos, r * 1.6, SNOW, 0.45, 0.2)
		Vfx.skirt(pos, 36, r * 1.5, tint(SNOW, DUST))
		Vfx.burst(pos, 22, { color = tint(SNOW, DUST), size = {0, r * 0.25, 0.4, r * 0.6, 1, r * 0.9}, life = {0.8, 1.8}, speed = {r * 1.5, r * 4}, spread = {26, 26}, drag = 2.4, accel = Vector3.new(0, -16, 0), light = 0.6 })
		Vfx.chunks(pos, { n = 12, color = ROCKS, size = {0.9, 2.8}, speed = {8, 30}, up = {16, 40} })
		Vfx.cracks(pos, r * 1.2, rgb(255, 255, 255), 14)
		Vfx.shake(0.75, pos, 170)
		Sfx.play("RockHit", pos, 1.1, 0.9, 340); Sfx.play("Sub", pos, 0.8, 1, 220)
	end,
	meteor = function(pos, r)
		local a, b = rgb(214, 150, 255), rgb(140, 60, 255)
		fireball(pos, r, "magic", a, rgb(74, 62, 98))
		Vfx.wave(pos, r * 2.2, a, 0.55, 1)
		Vfx.skirt(pos, 30, r * 1.5, tint(rgb(150, 134, 190), rgb(120, 112, 146)))
		sparks(pos, 50, a, b, 80)
		Vfx.chunks(pos, { n = 10, color = ROCKS, size = {0.5, 1.5}, speed = {14, 44}, up = {22, 52}, hot = rgb(210, 130, 255) })
		Vfx.cracks(pos, r * 1.5, rgb(214, 196, 255), 14, rgb(170, 70, 255))
		Vfx.scorch(pos, r, rgb(30, 26, 40), 14)
		Vfx.shake(0.95, pos, 200); Vfx.flash(0.16 * math.clamp(1 - (workspace.CurrentCamera.CFrame.Position - pos).Magnitude / 140, 0, 1), a, 0.35)
		Sfx.play("Blast", pos, 1, 1, 420); Sfx.play("Pebbles", pos, 0.6, 1, 160)
	end,
	lava = function(pos, r)
		local a, b = rgb(255, 190, 70), rgb(255, 78, 16)
		fireball(pos, r, "fire", a, rgb(62, 52, 52))
		Vfx.wave(pos, r * 2, a, 0.5, 1)
		Vfx.skirt(pos, 30, r * 1.5, tint(rgb(150, 126, 118), rgb(96, 84, 82)))
		sparks(pos, 60, a, b, 70)
		-- брызги лавы: густые капли, падают обратно
		Vfx.chunks(pos, { n = 14, color = { rgb(48, 34, 34) }, size = {0.4, 1.3}, speed = {10, 34}, up = {26, 56}, hot = rgb(255, 120, 24), life = {1.4, 2.4} })
		Vfx.cracks(pos, r * 1.5, rgb(255, 214, 196), 16, rgb(255, 84, 14))
		Vfx.scorch(pos, r * 1.1, rgb(24, 18, 18), 16)
		Vfx.shake(0.9, pos, 200); Vfx.flash(0.16 * math.clamp(1 - (workspace.CurrentCamera.CFrame.Position - pos).Magnitude / 140, 0, 1), a, 0.35)
		Sfx.play("Blast", pos, 1, 0.9, 420); Sfx.play("FireBurst", pos, 0.8, 0.8, 200)
	end,
	bolt = function(pos, r)
		local a, b = rgb(190, 220, 255), rgb(90, 140, 255)
		Vfx.burst(pos + Vector3.yAxis * 2, 2, { tex = "core", color = tint(Color3.new(1, 1, 1), a), size = {0, r * 1.6, 1, r * 3}, alpha = {0, 0, 1, 1}, life = {0.1, 0.14}, speed = {0, 0}, glow = 1, bright = 3, z = 2 })
		Vfx.wave(pos, r * 2, a, 0.4, 1)
		Vfx.skirt(pos, 30, r * 1.4, tint(SNOW, DUST), 1.1)
		sparks(pos, 56, a, b, 74)
		Vfx.burst(pos + Vector3.yAxis, 12, { color = tint(rgb(226, 236, 250), rgb(150, 156, 170)), size = {0, r * 0.4, 1, r * 1.5}, life = {1.2, 2.6}, speed = {4, 12}, spread = {30, 30}, drag = 1.2, accel = Vector3.new(0, 8, 0), light = 0.8 })
		Vfx.chunks(pos, { n = 8, color = ROCKS, size = {0.4, 1.1}, speed = {12, 34}, up = {20, 46} })
		Vfx.cracks(pos, r * 1.5, rgb(196, 206, 240), 12, rgb(70, 150, 255))
		Vfx.scorch(pos, r, rgb(22, 24, 34), 12)
		Vfx.light(pos + Vector3.yAxis * 8, a, 60, 5, 0.45)
		Vfx.shake(0.85, pos, 190)
	end,
	tree = function(pos, r)
		Vfx.skirt(pos, 42, r * 1.8, tint(SNOW, rgb(224, 234, 248)), 1.8)
		Vfx.burst(pos + Vector3.yAxis * 3, 24, { color = tint(SNOW), size = {0, r * 0.3, 1, r}, life = {1.2, 2.6}, speed = {6, 22}, spread = {70, 70}, drag = 2, accel = Vector3.new(0, -9, 0), light = 0.6 })
		Vfx.chunks(pos, { n = 9, color = { rgb(120, 84, 56), rgb(150, 110, 74), rgb(92, 64, 44) }, size = {0.3, 1}, speed = {8, 26}, up = {12, 34}, mat = Enum.Material.Wood, sharp = true })
		Vfx.shake(0.8, pos, 150)
		Sfx.play("WoodCrash", pos, 1.2, 0.85, 320); Sfx.play("SnowFall", pos, 1, 0.8, 220)
	end,
	ice = function(pos, r)
		Vfx.wave(pos, r * 1.8, rgb(190, 232, 255), 0.5, 0.5)
		Vfx.burst(pos, 34, { color = tint(rgb(236, 248, 255), rgb(150, 206, 240)), size = {0, r * 0.2, 0.3, r * 0.5, 1, r * 0.35}, alpha = {0, 0.2, 0.6, 0.45, 1, 1}, life = {0.6, 1.3}, speed = {r * 3, r * 7}, spread = {24, 24}, drag = 0.8, accel = Vector3.new(0, -70, 0), light = 0.5 })
		Vfx.skirt(pos, 30, r * 1.3, tint(rgb(226, 244, 255), rgb(176, 214, 240)))
		Vfx.chunks(pos, { n = 18, color = { rgb(176, 224, 255), rgb(214, 242, 255), rgb(140, 200, 246) }, size = {0.7, 2.4}, speed = {8, 28}, up = {20, 48}, mat = Enum.Material.Glass, sharp = true, clear = 0.2 })
		Vfx.cracks(pos, r * 1.9, rgb(120, 200, 255), 12)
		Vfx.shake(0.9, pos, 150)
		Sfx.play("IceBreak", pos, 1.2, 0.85, 260); Sfx.play("Splash", pos, 1, 0.9, 200)
	end,
	snow = function(pos, r)
		Vfx.skirt(pos, 34, r * 1.6, tint(SNOW, rgb(224, 234, 248)))
		Vfx.burst(pos, 22, { color = tint(SNOW), size = {0, r * 0.25, 1, r * 0.8}, life = {0.8, 1.7}, speed = {r, r * 3}, spread = {60, 60}, drag = 2, accel = Vector3.new(0, -14, 0), light = 0.6 })
		Sfx.play("SnowFall", pos, 0.9, 1, 160)
	end,
}
function Vfx.impact(kind: string, pos: Vector3, r: number)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - pos).Magnitude > 520 then return end
	local f = HITS[kind]
	if f then f(pos, r) end
end

return Vfx
