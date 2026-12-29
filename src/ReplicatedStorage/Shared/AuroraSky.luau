--!strict
-- Северное сияние (только у игрока, зовёт WeatherFX каждый кадр).
-- Четыре занавеса со складками. У каждого два слоя: вуаль — широкие мягкие ленты, цвет идёт от розовой кромки через зелёный и голубой
-- к фиолетовому и красному верху; лучи — тонкие светлые столбы внутри вуали. По занавесу бегут волны света.
-- Вокруг: зарево у горизонта, мерцающие звёзды, искристая снежная пыль у камеры и тихий ветер со звоном.
-- Небо едет за камерой, но не крутится вместе со взглядом. Занавесы далеко, за горами.
local Shared = script.Parent
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Shelter = require(Shared:WaitForChild("Shelter"))
local rgb = Color3.fromRGB

local Aurora = {}
local FAR = 2.6 -- во сколько раз всё дальше и больше, чем в DEFS: вид тот же, но горы закрывают сияние
-- bearing и span — градусы, radius/base/height — studs, fold — глубина складок, power — яркость
type Def = { bearing: number, span: number, radius: number, base: number, height: number, phase: number, segs: number, fold: number, power: number }
local DEFS: {Def} = {
	{ bearing = 185, span = 150, radius = 235, base = 42, height = 120, phase = 0, segs = 28, fold = 30, power = 1 },
	{ bearing = 318, span = 118, radius = 270, base = 54, height = 140, phase = 2.1, segs = 22, fold = 34, power = 0.85 },
	{ bearing = 68, span = 126, radius = 255, base = 48, height = 130, phase = 4.4, segs = 24, fold = 32, power = 0.9 },
	{ bearing = 220, span = 190, radius = 170, base = 120, height = 100, phase = 1.2, segs = 24, fold = 22, power = 0.5 }, -- почти над головой
}
local PINK, GREEN, CYAN, VIOLET, RED = rgb(255, 120, 190), rgb(80, 255, 150), rgb(60, 220, 255), rgb(150, 90, 255), rgb(255, 80, 130)
local SNOW_A, SNOW_B = rgb(104, 164, 160), rgb(132, 120, 196) -- отсвет на снегу

type Seg = { veil: Beam, ray: Beam, a0: Attachment, a1: Attachment, r0: Attachment, r1: Attachment, u: number, edge: number, off: number }
local host: BasePart, stars: BasePart, dust: BasePart
local starFx: ParticleEmitter, dustFx: ParticleEmitter
local glows: {Beam} = {}
local curtains: {{Seg}} = {}
local built = false

local function beam(a0: Attachment, a1: Attachment, name: string): Beam
	local b = Instance.new("Beam"); b.Name = name; b.Attachment0 = a0; b.Attachment1 = a1
	b.FaceCamera = true; b.Segments = 10 -- цвет и прозрачность берутся по сегментам: с одним луч невидим
	b.CurveSize0 = 0; b.CurveSize1 = 0; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 0; b.Enabled = false
	b.Parent = host
	return b
end
-- круглое мягкое пятно, растянутое на весь луч: у голых лучей видны прямые края
local function soft(b: Beam) b.Texture = Vfx.TEX.soft; b.TextureMode = Enum.TextureMode.Stretch; b.TextureLength = 1; b.TextureSpeed = 0 end
local function hook(): Attachment local a = Instance.new("Attachment"); a.Parent = host; return a end
local function build()
	built = true
	local cam = workspace.CurrentCamera
	host = Vfx.ghost(Vector3.one); host.Name = "AuroraSky"
	for k, def in DEFS do
		local list: {Seg} = {}
		for i = 1, def.segs do
			local u = (i - 0.5) / def.segs
			local a0, a1, r0, r1 = hook(), hook(), hook(), hook()
			-- цвет плывёт вдоль занавеса: где-то зеленее, где-то голубее и фиолетовее
			local s = 0.5 + 0.5 * math.sin(u * 6 + k * 1.7)
			local low, mid, top = GREEN:Lerp(CYAN, s * 0.3), GREEN:Lerp(CYAN, 0.25 + 0.65 * s), CYAN:Lerp(VIOLET, 0.55 + 0.45 * s)
			local veil = beam(a0, a1, "Veil"); soft(veil)
			veil.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, PINK), ColorSequenceKeypoint.new(0.2, PINK:Lerp(GREEN, 0.35 + 0.4 * s)), ColorSequenceKeypoint.new(0.32, low), ColorSequenceKeypoint.new(0.5, mid),
				ColorSequenceKeypoint.new(0.68, top), ColorSequenceKeypoint.new(0.85, VIOLET:Lerp(RED, 0.5)), ColorSequenceKeypoint.new(1, RED),
			})
			local ray = beam(r0, r1, "Ray")
			soft(ray)
			ray.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, low:Lerp(Color3.new(1, 1, 1), 0.35)), ColorSequenceKeypoint.new(0.45, mid:Lerp(Color3.new(1, 1, 1), 0.12)), ColorSequenceKeypoint.new(1, top),
			})
			list[i] = { veil = veil, ray = ray, a0 = a0, a1 = a1, r0 = r0, r1 = r1, u = u, edge = math.sin(math.pi * u) ^ 0.7, off = math.noise(i * 0.73, k * 3.1) }
		end
		curtains[k] = list
	end
	-- зарево: широкие мягкие пятна у горизонта за занавесами
	for i, c in { rgb(50, 200, 140), rgb(70, 120, 255), rgb(150, 80, 230), rgb(40, 180, 190) } do
		local a = math.rad(i * 90 - 40)
		local at = Vector3.new(math.sin(a), 0, math.cos(a)) * 330 * FAR
		local g0, g1 = hook(), hook()
		g0.CFrame = CFrame.fromMatrix(at + Vector3.yAxis * -150 * FAR, Vector3.yAxis, Vector3.new(at.X, 0, at.Z).Unit); g1.CFrame = g0.CFrame + Vector3.yAxis * 420 * FAR
		local b = beam(g0, g1, "Glow")
		soft(b)
		b.Width0 = 520 * FAR; b.Width1 = 520 * FAR; b.Color = ColorSequence.new(c); b.ZOffset = -40
		table.insert(glows, b)
	end
	host.Parent = cam
	stars = Vfx.ghost(Vector3.new(1100, 60, 1100)); stars.Name = "AuroraStars"; stars.Parent = cam
	starFx = Vfx.emitter(stars, { tex = "spark", color = Vfx.tint(rgb(255, 255, 255), rgb(200, 225, 255)), size = {0, 0, 0.3, 7, 0.55, 3.5, 0.75, 7.5, 1, 0}, alpha = {0, 1, 0.2, 0.15, 0.55, 0.5, 0.8, 0.1, 1, 1},
		life = {2.5, 6}, speed = {0, 0}, spread = {0, 0}, glow = 1, still = true, bright = 1.6 })
	starFx.LockedToPart = true
	dust = Vfx.ghost(Vector3.new(70, 26, 70)); dust.Name = "AuroraDust"; dust.Parent = cam
	dustFx = Vfx.emitter(dust, { tex = "spark", color = Vfx.tint(rgb(170, 255, 225), rgb(200, 180, 255)), size = {0, 0, 0.15, 0.34, 0.4, 0.1, 0.6, 0.36, 1, 0}, alpha = {0, 1, 0.15, 0.1, 0.8, 0.2, 1, 1},
		life = {2.5, 5}, speed = {0.2, 1}, accel = Vector3.new(0.4, -0.7, 0.2), glow = 1, bright = 1.4 })
end

-- прозрачность вдоль луча (0 — нижняя кромка, 1 — верх) при видимости a
local function fades(a: number): (NumberSequence, NumberSequence, NumberSequence)
	local function tr(v: number): number return 1 - (1 - v) * a end
	return Vfx.curve({0, tr(0.5), 0.2, tr(0.25), 0.5, tr(0.35), 0.75, tr(0.5), 1, 1}),
		Vfx.curve({0, 1, 0.08, tr(0.2), 0.4, tr(0.3), 0.75, tr(0.6), 1, 1}), Vfx.curve({0, tr(0.6), 1, tr(0.6)})
end

local alpha, shown, turn, chimeAt = 0, 0, 0, 0
local bed: any = nil
-- on — сияние идёт, cpos — камера. Возвращает цвет отсвета на снегу
function Aurora.step(dt: number, on: boolean, cpos: Vector3): Color3
	alpha += ((if on then 1 else 0) - alpha) * math.min(1, dt * 0.5) -- разгорается медленно
	if alpha <= 0.01 then
		if shown ~= 0 then
			shown = 0
			for _, list in curtains do for _, s in list do s.veil.Enabled = false; s.ray.Enabled = false end end
			for _, b in glows do b.Enabled = false end
			starFx.Rate = 0; dustFx.Rate = 0
			if bed then bed:stop(); bed = nil end
		end
		return SNOW_A
	end
	if not built then build() end
	local t = os.clock()
	-- прозрачность пересобираем только ступенями: NumberSequence каждый кадр дорог
	local step = math.ceil(alpha * 24)
	if step ~= shown then
		shown = step
		local veil, ray, glow = fades(step / 24)
		for _, list in curtains do for _, s in list do s.veil.Transparency = veil; s.ray.Transparency = ray; s.veil.Enabled = true; s.ray.Enabled = true end end
		for _, b in glows do b.Transparency = glow; b.Enabled = true end
		starFx.Rate = 46 * step / 24; dustFx.Rate = 34 * step / 24
		if not bed then bed = Sfx.bed("WindCold") end
		bed:set(0.22 * step / 24, 0.62)
	end
	if on and t > chimeAt then
		if chimeAt > 0 then Sfx.play("Triangle", nil, 0.12, 0.55 + math.random() * 0.35) end
		chimeAt = t + 5 + math.random() * 7
	end
	dustFx.Rate = 34 * shown / 24 * Shelter.felt(0) -- под крышей пыль не летит
	host.CFrame = CFrame.new(cpos); stars.CFrame = CFrame.new(cpos + Vector3.yAxis * 520); dust.CFrame = CFrame.new(cpos + Vector3.yAxis * 4)
	for i, b in glows do b.Brightness = alpha * (0.55 + 0.25 * math.sin(t * 0.23 + i * 1.9)) end

	-- по очереди: за кадр двигается половина занавесов
	turn = 1 - turn
	for k, def in DEFS do
		if k % 2 ~= turn then continue end
		local list, ph = curtains[k], def.phase
		local prev: Vector3? = nil
		for i = 0, def.segs do
			local u = i / def.segs
			-- складки: лента то разворачивается, то сгущается, и медленно идёт по небу
			local ang = math.rad(def.bearing + (u - 0.5) * def.span + math.sin(u * 15 + t * 0.21 + ph) * 3.2 + math.sin(t * 0.05 + ph) * 8)
			local r = def.radius + math.sin(u * 7 + t * 0.19 + ph) * def.fold + math.sin(u * 19 - t * 0.33 + ph) * def.fold * 0.4
			local p = Vector3.new(math.sin(ang) * r, def.base + math.sin(u * 4 + t * 0.16 + ph) * 12 + math.sin(u * 13 - t * 0.27) * 4, math.cos(ang) * r) * FAR
			if prev then
				local s = list[i]
				local flat = Vector3.new(p.X - prev.X, 0, p.Z - prev.Z)
				local w = math.max(flat.Magnitude, 4)
				local tan = if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis
				local mid = (prev + p) / 2
				-- луч идёт вверх (ось X крепления), ширина — вдоль ленты (ось Z)
				local cf = CFrame.fromMatrix(mid, Vector3.yAxis, Vector3.new(-tan.Z, 0, tan.X), tan)
				local lean = tan * math.sin(t * 0.11 + ph) * 14 * FAR -- верх занавеса клонится
				local h = def.height * FAR * (0.78 + 0.22 * math.sin(s.u * 11 + t * 0.31 + ph))
				s.a0.CFrame = cf - Vector3.yAxis * h * 0.25; s.a1.CFrame = cf + Vector3.yAxis * h * 1.2 + lean
				-- луч живёт своей жизнью: вытягивается, гаснет, смещается
				local own = math.noise(s.u * 21 + ph, t * 0.42) -- примерно −0,5…0,5
				local tall = h * (1.15 + own * 0.9)
				local slide = tan * w * s.off
				s.r0.CFrame = cf + slide - Vector3.yAxis * h * 0.12; s.r1.CFrame = cf + slide + Vector3.yAxis * tall + lean * 1.2
				-- вуаль шире отрезка в несколько раз: соседние пятна сливаются в одну ткань
				s.veil.Width0 = h * 0.8; s.veil.Width1 = h * 0.95
				local rw = tall * (0.11 + 0.12 * math.abs(s.off))
				s.ray.Width0 = rw; s.ray.Width1 = rw * 1.3
				-- волны света бегут по занавесу; где складка сгустилась, там ярче
				local wave = math.exp(-((s.u - ((t * 0.085 + ph) % 1.6 - 0.3)) * 5.5) ^ 2) + 0.7 * math.exp(-((s.u - (1.3 - (t * 0.06 + ph * 0.5) % 1.6)) * 7) ^ 2)
				local breath = 0.62 + 0.2 * math.sin(s.u * 13 - t * 0.7 + ph)
				local power = alpha * s.edge * def.power
				s.veil.Brightness = power * (breath + 0.8 * wave) * 3.4
				s.ray.Brightness = power * math.max(0, 0.42 + own * 1.7 + wave * 0.9) * 8
			end
			prev = p
		end
	end
	return SNOW_A:Lerp(SNOW_B, 0.5 + 0.5 * math.sin(t * 0.17))
end
return Aurora
