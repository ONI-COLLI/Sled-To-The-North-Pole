--!strict
-- Сцена гибели: экран закрывает рваный круг, в темноте раскрываются ладони, из них вылетает полярник, погибает от своей причины,
-- рассыпается на кристаллы, и они складываются в снежинку — это жизнь. Снежинка трескается; осталась вторая — ладони закрываются над ней
-- и раскрываются уже в мир. Жизни кончились — круг открывается на призрака (или на итоги, если ехал один).
-- Кадр зависит только от времени (draw), поэтому сцену можно показать на любой секунде. Картинки: blender/death_paint.py, death_brush.py,
-- death_sheet.py. Запускает и озвучивает DeathFX.
local ContentProvider = game:GetService("ContentProvider")

local M = {}
M.__index = M
local rgb = Color3.fromRGB
local NIGHT, WHITE, FONT = rgb(9, 12, 20), Color3.new(1, 1, 1), Enum.Font.FredokaOne

-- листы кадров, не больше 1024: клетка w x h, cols столбцов, per клеток на листе
type Art = { ids: {number}, w: number, h: number, cols: number, per: number }
local function moves(a: number, b: number): Art return { ids = { a, b }, w = 340, h = 340, cols = 3, per = 9 } end
local ART: {[string]: Art} = {
	hand = { ids = { 107839909376042, 82582067660678, 117767856089725 }, w = 512, h = 512, cols = 2, per = 4 }, -- 0 сжата … 11 раскрыта (правая)
	body = { ids = { 88398329552184, 126632236919194, 98156007852268, 83507122708405 }, w = 512, h = 512, cols = 2, per = 4 }, -- 0 полярник … 15 снежинка
	crack = { ids = { 125021540502948 }, w = 340, h = 340, cols = 3, per = 9 },
	marks = { ids = { 127318921813548 }, w = 340, h = 340, cols = 3, per = 3 }, -- искра, когти, глаза
	iris = { ids = { 107448242429686 }, w = 1024, h = 1024, cols = 1, per = 1 },
	born = moves(100136334556215, 96130291891486), -- движения полярника: по 17 кадров
	cold = moves(89227443793787, 86497953903199),
	heat = moves(89627659970817, 74966671512924),
	fall = moves(89051277437474, 131930149137767),
	beast = moves(111374426706484, 138578197311853),
	crash = moves(114902806438805, 110681049768506),
	blast = moves(114902806438805, 110681049768506), -- пока движения аварии: свои (blender/death_paint.py blast) ещё не загружены, см. DRAWN
	-- эти картинки уже есть на экране загрузки (LoadScene)
	glow = { ids = { 89496906382490 }, w = 512, h = 512, cols = 1, per = 1 },
	ice = { ids = { 92475416121132 }, w = 384, h = 384, cols = 2, per = 4 },
	sled = { ids = { 111616166926633 }, w = 1024, h = 340, cols = 1, per = 3 },
	ring = { ids = { 71553874747389 }, w = 1024, h = 1024, cols = 1, per = 1 },
}
M.WORDS = { cold = "FROZE IN THE BLIZZARD", heat = "BURNED BY THE HEAT", fall = "FELL INTO THE ABYSS", beast = "CAUGHT BY BEASTS", crash = "KNOCKED OUT ON THE ROAD", blast = "BLOWN UP BY DYNAMITE" } :: {[string]: string}

---------------------------------------------------------------- числа
local function cl(v: number): number return math.clamp(v, 0, 1) end
local function ease(t: number): number t = cl(t); return t * t * (3 - 2 * t) end
local function pop(t: number): number return if t <= 0 then 0 else 1 - math.exp(-6 * t) * math.cos(9 * t) end
local sin, cos, pi, exp = math.sin, math.cos, math.pi, math.exp
-- время: темно, конец рождения (от темноты), длина действия, рассыпание
local T1, TB, TA, TC = 0.55, 1.42, 1.45, 1.15
local C0 = T1 + TB
local C1 = C0 + TA + TC
local BR = C1 + 0.45 -- трескается жизнь
M.T = { dark = T1, act = C0, burst = C0 + TA, flake = C1, crack = BR }
-- normal: когда просить новое тело, где ждать его, и конец; last — то же для последней жизни
M.ASK, M.GATE, M.END = { normal = BR + 0.62, last = BR + 0.2 }, { normal = BR + 1.54, last = BR + 1.25 }, { normal = BR + 2.5, last = BR + 2.2 }
M.SKIP = { normal = BR + 1.34, last = BR + 1.0 }

---------------------------------------------------------------- картинки
local function sprite(kind: string, z: number, parent: Instance, mirror: boolean?): ImageLabel
	local d = ART[kind]
	local l = Instance.new("ImageLabel"); l.Name = kind; l.BackgroundTransparency = 1; l.BorderSizePixel = 0; l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.ZIndex = z; l.Visible = false; l.ImageRectSize = Vector2.new(if mirror then -d.w else d.w, d.h); l.Image = "rbxassetid://" .. d.ids[1]; l.Parent = parent
	return l
end
local function cell(l: ImageLabel, kind: string, i: number)
	local d = ART[kind]
	l.Image = "rbxassetid://" .. d.ids[i // d.per + 1]
	i %= d.per
	local mirror = l.ImageRectSize.X < 0
	l.ImageRectSize = Vector2.new(if mirror then -d.w else d.w, d.h)
	l.ImageRectOffset = Vector2.new((i % d.cols + (if mirror then 1 else 0)) * d.w, i // d.cols * d.h)
end
local function put(l: ImageLabel, x: number, y: number, w: number, rot: number?, a: number?, tint: Color3?)
	local k = a or 1
	if k < 0.01 or w < 3 then l.Visible = false return end
	l.Visible = true
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, w * l.ImageRectSize.Y / math.abs(l.ImageRectSize.X))
	l.Rotation = rot or 0
	l.ImageTransparency = 1 - k
	l.ImageColor3 = tint or WHITE
end
local function dot(parent: Instance, z: number): Frame
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0; f.BackgroundColor3 = WHITE; f.ZIndex = z; f.Visible = false
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
	f.Parent = parent
	return f
end
local function sheet(parent: Instance, z: number, color: Color3): Frame
	local f = Instance.new("Frame"); f.Size = UDim2.fromScale(1, 1); f.BackgroundColor3 = color; f.BorderSizePixel = 0; f.ZIndex = z; f.Visible = false; f.Parent = parent
	return f
end

-- заранее в кэш: то, что нужно всегда, и движения одной причины
function M.preload(kinds: {string})
	local list = {}
	for _, k in kinds do for _, id in ART[k].ids do local l = Instance.new("ImageLabel"); l.Image = "rbxassetid://" .. id; table.insert(list, l) end end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
	for _, l in list do l:Destroy() end
end
-- взрыв: когда рвануло, свои ли картинки, где горит фитиль (кадры 0–7, доли ширины полярника от середины)
local HIT, DRAWN = 0.8, false
local FUSE = { { -0.43, -0.185 }, { -0.296, -0.05 }, { -0.03, 0.086 }, { 0.01, 0.072 }, { 0.02, 0.013 }, { -0.156, -0.07 }, { -0.416, -0.229 }, { -0.275, -0.476 } }
local BOOM = if DRAWN then "boom" else "glow"
M.MORE = { crash = { "sled", "ring" }, blast = { BOOM, "ring" } } :: {[string]: {string}} -- что ещё нужно этой причине
M.COMMON = { "iris", "hand", "born", "body", "crack", "marks", "glow", "ice" }

---------------------------------------------------------------- рваный круг: r — радиус дыры, вокруг темно
type Rim = { torn: ImageLabel, ring: Frame, stroke: UIStroke }
local function newRim(parent: Instance, z: number): Rim
	local torn = sprite("iris", z, parent)
	local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.BackgroundTransparency = 1; ring.ZIndex = z; ring.Visible = false
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = ring
	local s = Instance.new("UIStroke"); s.Color = NIGHT; s.Parent = ring
	ring.Parent = parent
	return { torn = torn, ring = ring, stroke = s }
end
-- k: 0 открыто … 1 закрыто
local function setRim(q: Rim, back: Frame, k: number, W: number, H: number, cy: number)
	local R0 = math.sqrt(W * W + H * H) / 2
	local r = R0 * 1.12 * (1 - cl(k)) ^ 1.15
	back.Visible = r < 4
	local on = r >= 4 and k > 0
	q.torn.Visible, q.ring.Visible = on, on
	if not on then return end
	local z = r / 0.37
	local y = cy + (H / 2 - cy) * (1 - k)
	put(q.torn, W / 2, y, z, k * 25, 1)
	q.ring.Position = UDim2.fromOffset(W / 2, y); q.ring.Size = UDim2.fromOffset(z * 0.92, z * 0.92)
	q.stroke.Thickness = R0 * 2.2
end

-- тем же рисуются итоги (EndScene)
M.kit = { sprite = sprite, cell = cell, put = put, dot = dot, sheet = sheet, newRim = newRim, setRim = setRim, ease = ease, pop = pop, cl = cl, NIGHT = NIGHT, FONT = FONT }

---------------------------------------------------------------- сцена
export type Opts = { kind: string, last: boolean, solo: boolean?, ghost: boolean?, word: string?, note: string? }
local rng = Random.new(4)
local SNOW, BITS, STARS = {}, {}, {}
for i = 1, 40 do SNOW[i] = { rng:NextNumber(), rng:NextNumber(), rng:NextNumber(2, 6), rng:NextNumber(0.05, 0.13) } end
for i = 1, 30 do BITS[i] = { rng:NextNumber(0, 6.28), rng:NextNumber(0.25, 1), rng:NextNumber(2, 6) } end
for i = 1, 16 do STARS[i] = { rng:NextNumber(0, 6.28), rng:NextNumber(0.2, 0.52), rng:NextNumber(), rng:NextNumber(7, 20) } end
local EYES = { { 0.2, 0.34, 1.1, 0.1 }, { 0.82, 0.3, 1.3, 0.3 }, { 0.14, 0.66, 1.5, 0.5 }, { 0.86, 0.68, 1, 0.65 }, { 0.31, 0.8, 0.8, 0.8 } }
local HOT, BLUE, AMBER = rgb(255, 138, 62), rgb(120, 160, 220), rgb(255, 214, 120)

function M.new(parent: Instance, o: Opts): any
	local self: any = setmetatable({}, M)
	self.o = o
	local root = Instance.new("Frame"); root.Name = "DeathScene"; root.Size = UDim2.fromScale(1, 1); root.BackgroundTransparency = 1; root.ClipsDescendants = true
	self.root = root
	self.white = sheet(root, 1, WHITE)
	self.back = sheet(root, 2, NIGHT)
	self.rim = newRim(root, 2)
	self.halo = sprite("glow", 3, root)
	self.lines = {}
	if o.kind == "fall" then
		for i = 1, 30 do
			local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = rgb(130, 160, 210); f.ZIndex = 4; f.Visible = false; f.Parent = root
			self.lines[i] = f
		end
	end
	self.snow = {}
	for i = 1, #SNOW do self.snow[i] = dot(root, 4) end
	self.eyes = {}
	if o.kind == "beast" then for i = 1, #EYES do local e = sprite("marks", 5, root); cell(e, "marks", 2); self.eyes[i] = { sprite("glow", 5, root), e } end end
	self.rear, self.nose, self.ring = nil, nil, nil
	if o.kind == "crash" then
		self.rear = sprite("sled", 6, root); cell(self.rear, "sled", 0)
		self.nose = sprite("sled", 8, root); cell(self.nose, "sled", 1)
		self.ring = sprite("ring", 5, root)
	end
	self.boom, self.spark = nil, nil
	if o.kind == "blast" then self.ring = sprite("ring", 5, root); self.boom = sprite(BOOM, 9, root); self.spark = sprite("marks", 9, root) end
	-- полярник; свет проходит по нему наискось
	self.man = sprite("born", 7, root)
	local g = Instance.new("UIGradient"); g.Rotation = -45; g.Parent = self.man
	self.light = g
	self.other = sprite("body", 7, root) -- вторая снежинка
	self.otherGlow = sprite("glow", 6, root)
	self.broken = sprite("crack", 7, root)
	self.ice = {}
	if o.kind == "cold" then for j = 0, 8 do local l = sprite("ice", 9, root); cell(l, "ice", j % 4); self.ice[j + 1] = l end end
	self.bits = {}
	for i = 1, #BITS do self.bits[i] = dot(root, 10) end
	self.flash = sprite("glow", 10, root)
	self.claw = nil
	if o.kind == "beast" then
		local box = Instance.new("Frame"); box.BackgroundTransparency = 1; box.ClipsDescendants = true; box.ZIndex = 11; box.Visible = false; box.Parent = root
		local l = sprite("marks", 11, box); cell(l, "marks", 1); l.AnchorPoint = Vector2.zero
		self.claw = { box, l }
	end
	self.beam = sprite("glow", 12, root) -- свет из ладоней
	self.hands = { sprite("hand", 13, root, true), sprite("hand", 13, root) }
	self.stars = {}
	for i = 1, #STARS do self.stars[i] = sprite("marks", 14, root) end
	local function text(z: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Font = FONT; t.TextColor3 = color; t.TextTransparency = 1; t.Text = ""; t.ZIndex = z; t.Parent = root
		return t
	end
	self.big, self.small = text(20, WHITE), text(20, rgb(190, 204, 230))
	self.veil = sheet(root, 30, NIGHT) -- затемнение при пропуске
	-- все листы кадров держим на экране точками: иначе картинку, до которой дошла очередь, игра начинает читать только в этот миг, и полярник пропадает
	self.keep = {}
	local kinds = { "born", "body", "hand", "crack", o.kind }
	for _, k in M.MORE[o.kind] or {} do table.insert(kinds, k) end
	for _, k in kinds do
		for _, id in ART[k].ids do
			local l = Instance.new("ImageLabel"); l.Name = "Keep"; l.BackgroundTransparency = 1; l.ImageTransparency = 0.98; l.Size = UDim2.fromOffset(2, 2); l.Position = UDim2.fromOffset(#self.keep * 2, 0)
			l.ZIndex = 1; l.Image = "rbxassetid://" .. id; l.Parent = root
			table.insert(self.keep, l)
		end
	end
	root.Parent = parent
	return self
end
function M.destroy(self: any) self.root:Destroy() end

-- картинки сцены уже приехали?
function M.loaded(self: any): boolean
	for _, l in self.keep :: {ImageLabel} do if not l.IsLoaded then return false end end
	return true
end

local function lit(self: any, li: number)
	-- 0 темно … 1 весь на свету
	if li >= 0.99 then self.light.Enabled = false return end
	self.light.Enabled = true
	local at = math.clamp(-0.1 + 1.2 * li, 0.02, 0.98)
	local dim = rgb(52, 68, 108)
	local a, b = math.clamp(at - 0.12, 0.005, 0.985), math.clamp(at + 0.12, 0.015, 0.995)
	self.light.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, WHITE), ColorSequenceKeypoint.new(a, WHITE), ColorSequenceKeypoint.new(b, dim), ColorSequenceKeypoint.new(1, dim) })
end

-- t — секунды от начала; clock — часы для дрожи, пока сцена ждёт тело
function M.draw(self: any, t: number, clock: number?)
	local o: Opts = self.o
	local vp = workspace.CurrentCamera.ViewportSize
	local W, H = vp.X, vp.Y
	local Q = math.min(H, W / 1.45)
	local CX, CY, U = W / 2, H * 0.44, Q / 720
	local BODY = Q * 0.7
	local CW = BODY * 10 / 7.4 -- кадр рассыпания
	local FW = CW * 0.72 -- готовая снежинка
	local hum = clock or t
	-- всё гаснет, потом включаем нужное
	for _, l in { self.halo, self.man, self.other, self.otherGlow, self.broken, self.flash, self.beam, self.hands[1], self.hands[2] } :: {ImageLabel} do l.Visible = false end
	for _, list in { self.lines, self.snow, self.ice, self.bits, self.stars } :: {{GuiObject}} do for _, l in list do l.Visible = false end end
	for _, e in self.eyes do e[1].Visible = false; e[2].Visible = false end
	for _, l in { self.rear or false, self.nose or false, self.ring or false, self.boom or false, self.spark or false } :: {any} do if l then l.Visible = false end end
	if self.claw then self.claw[1].Visible = false end
	self.white.Visible = false
	self.light.Enabled = false
	self.big.TextTransparency = 1; self.small.TextTransparency = 1

	local function halo(k: number, hot: number, s: number) put(self.halo, CX, CY, Q * s, 0, 0.34 * k, BLUE:Lerp(rgb(255, 120, 50), hot)) end
	local function snow(at: number, color: Color3, a: number, up: boolean, wind: number)
		for i, q in SNOW do
			local f = self.snow[i]
			local r = q[3] * U * 1.6
			f.Visible = a > 0.02
			f.BackgroundColor3 = color
			f.BackgroundTransparency = 1 - a * math.min(1, q[3] / 5)
			f.Position = UDim2.fromOffset((q[1] - at * q[4] * wind) % 1 * W, (q[2] + at * q[4] * (if up then -1.6 else 1)) % 1 * H)
			f.Size = UDim2.fromOffset(r, r)
		end
	end
	local function words(big: string, small: string?, a: number)
		if a <= 0.01 then return end
		self.big.Text = big; self.small.Text = small or ""
		self.big.TextSize = 34 * U; self.small.TextSize = 20 * U
		self.big.Size = UDim2.new(1, -20, 0, 44 * U); self.small.Size = UDim2.new(1, -20, 0, 28 * U)
		self.big.Position = UDim2.fromOffset(CX, H * 0.89); self.small.Position = UDim2.fromOffset(CX, H * 0.89 + 38 * U)
		self.big.TextTransparency = 1 - a; self.small.TextTransparency = 1 - a * 0.92
	end
	local function pose(kind: string, u: number, x: number, y: number, z: number, rot: number, a: number, tint: Color3?)
		cell(self.man, kind, math.floor(cl(u) * 16 + 0.5)); put(self.man, x, y, BODY * z, rot, a, tint)
	end
	local function sparks(at: number)
		for n, q in STARS do
			local k = (at - q[3] * 0.5) / 0.75
			if k <= 0 or k >= 1 then continue end
			local R = Q * q[2] * (0.55 + 0.6 * (1 - (1 - k) ^ 2))
			put(self.stars[n], CX + cos(q[1]) * R * 1.15, CY + sin(q[1]) * R, q[4] * 2.5 * U * sin(k * pi), 0, 1, if n % 3 == 0 then rgb(150, 186, 255) else rgb(232, 242, 255))
		end
	end
	-- q: 0 сжаты … 1 раскрыты, g — сколько света, far — ушли в стороны
	local function hands(q: number, g: number, shake: boolean, far: number)
		if far >= 0.99 then return end
		local i = math.floor(q * 11 + 0.5)
		local k = ease(q ^ 1.25)
		local w = Q * 0.86 * (1 + 0.25 * q + 0.5 * far)
		local u = w / 3.9
		local dx = (0.89 + 1.75 * k) * u + far * W * 0.32
		local y = CY + Q * 0.035 + far * Q * 0.05
		local sh = if shake then sin(hum * 61) * 2.2 * U else 0
		local tint = rgb(24, 32, 54):Lerp(WHITE, cl(g))
		cell(self.hands[1], "hand", i); cell(self.hands[2], "hand", i)
		put(self.hands[1], CX - dx + sh, y + 6 * U, w, 0, 1 - far, tint)
		put(self.hands[2], CX + dx + sh, y, w, 0, 1 - far, tint)
	end
	-- целая снежинка — последний кадр рассыпания
	local function flake(l: ImageLabel, x: number, w: number, a: number, rot: number, g: number)
		cell(l, "body", 15); put(l, x, CY, w / 0.72, rot, a, rgb(60, 78, 120):Lerp(WHITE, cl(g)))
	end

	---- круг закрывается на том, что видно в игре
	if t < T1 then
		local k = t / T1
		setRim(self.rim, self.back, ease(k * 0.92), W, H, CY)
		return
	end
	local word = o.word or M.WORDS[o.kind] or M.WORDS.cold
	local opened = 0
	self.back.BackgroundColor3 = NIGHT

	if t < C0 then
		---- ладони и рождение
		local s = t - T1
		snow(t, rgb(120, 140, 180), 0.45 * ease((t - 1.2) / 0.5), false, 0.35)
		local q, far = ease((s - 0.42) / 0.55), ease((s - 0.9) / 0.45)
		local g = 0.35 * ease(s / 0.25) + 0.65 * ease((s - 0.25) / 0.3)
		if s > 0.3 then halo(0.25 * ease((s - 0.3) / 0.2) + 0.75 * ease((s - 0.7) / 0.5), 0, 1.1 + 0.8 * ease((s - 0.5) / 0.6)) end
		if s > 0.42 then
			lit(self, 0.12 + 0.88 * ease((s - 0.58) / 0.5))
			pose("born", (s - 0.55) / (TB - 0.55), CX, CY, 0.2 + 0.8 * ease((s - 0.5) / 0.7) ^ 1.1, 0, ease((s - 0.42) / 0.12))
		end
		hands(q, g, s < 0.5, far)
		if s > 0.7 then sparks(s - 0.7) end
		words(word, o.note, ease((t - C0 + 0.3) / 0.25))
	elseif t < C1 then
		---- действие и рассыпание
		local a = t - C0
		local q = (a - TA) / TC
		local hot = if o.kind == "heat" then ease((a - 0.05) / 0.4) * (1 - ease((q - 0.45) / 0.45)) else 0
		local blown = if o.kind == "blast" then a - HIT else -1
		if blown > 0 then hot = 0.85 * (1 - ease((blown - 0.08) / 0.9)) end
		self.back.BackgroundColor3 = NIGHT:Lerp(rgb(22, 9, 8), hot):Lerp(rgb(96, 48, 20), if blown > 0 then exp(-blown * 6) else 0)
		halo(1, hot, 1.9)
		local tint = WHITE:Lerp(HOT, hot)
		if blown > 0 then -- в копоти, пока не рассыплется
			tint = tint:Lerp(rgb(92, 84, 88), 0.75 * ease(blown / 0.12) * (1 - ease((q - 0.35) / 0.45)))
			if blown < 0.95 then
				if BOOM == "boom" then cell(self.boom, "boom", math.min(8, math.floor(blown / 0.75 * 8))) end
				self.boom.ZIndex = if blown < 0.13 then 9 else 6 -- из клуба дыма он вылетает на нас
				local c = rgb(255, 240, 200):Lerp(rgb(255, 146, 62), cl(blown / 0.16)):Lerp(rgb(128, 122, 134), ease((blown - 0.16) / 0.4))
				put(self.boom, CX, CY, Q * (1.05 + 0.35 * blown), blown * 14, 1 - ease((blown - 0.45) / 0.45), c)
				put(self.ring, CX, CY, Q * (0.3 + blown * 3.4), 0, math.max(0, 0.8 - blown * 1.3), rgb(255, 214, 170))
				if blown < 0.16 then put(self.flash, CX, CY, Q * (1.2 + blown * 9), 0, 1 - blown / 0.16, rgb(255, 240, 210)) end
			end
		end
		snow(t, rgb(120, 140, 180):Lerp(rgb(255, 150, 70), hot), 0.7 * (if o.kind == "fall" then ease((a - TA) / 0.3) else 1), hot > 0.5, if o.kind == "cold" then 1.6 else 0.35)
		if o.kind == "fall" and a < TA + 0.3 then
			local v = (1 - ease((a - TA) / 0.25)) * ease(a / 0.2)
			for i, f in self.lines do
				local s = SNOW[i]
				local len = 60 + s[3] * 22
				f.Visible = v > 0.02; f.BackgroundTransparency = 1 - 0.66 * v
				f.Size = UDim2.fromOffset(1 + s[3] / 2, len * U)
				f.Position = UDim2.fromOffset(s[1] * W, (s[2] - a * (2.2 + s[4] * 9)) % 1.2 * H - 60 * U)
			end
		end
		for j, e in self.eyes do
			local p = EYES[j]
			local v = ease((a - p[4]) / 0.12) * (1 - ease((a - TA) / 0.3))
			if sin(a * 5 + (j - 1) * 2) > 0.96 then v = 0 end
			put(e[1], p[1] * W, p[2] * H, 130 * p[3] * U, 0, 0.5 * v, rgb(255, 190, 80))
			put(e[2], p[1] * W, p[2] * H, 95 * p[3] * U, 0, v, AMBER)
		end
		if a < TA then
			local x, y, z, rot, u = CX, CY, 1, 0, a / TA
			if o.kind == "cold" then x += sin(a * 75) * 4 * U * ease(a / 0.3) * (1 - ease((a - TA + 0.25) / 0.2))
			elseif o.kind == "heat" then y -= 10 * U * sin(a * 9); x += 14 * U * sin(a * 6)
			elseif o.kind == "fall" then
				local e = sin(cl(u) * pi)
				z = 1 + 0.16 * e; y -= Q * 0.05 * e; rot = -34 * e; x += sin(a * 40) * 3 * e * U
			elseif o.kind == "beast" and a > 1.12 then
				local e = exp(-(a - 1.12) * 7)
				x += 60 * U * e * sin((a - 1.12) * 14); y -= 30 * U * e * sin((a - 1.12) * 14)
			elseif o.kind == "blast" then
				-- вертит шашку, пугается, взрыв: его выносит из дыма прямо на нас
				if blown < 0 then
					local k = a / HIT
					u = if DRAWN then 0.46 * k else 0
					x += sin(a * 74) * 5 * U * ease((k - 0.55) / 0.3)
					local i = math.clamp(u * 16, 0, 6.99)
					local p, n = FUSE[math.floor(i) + 1], FUSE[math.floor(i) + 2]
					local f = i % 1
					local s = 58 * U * (1 + 0.5 * k) * (0.8 + 0.2 * sin(a * 57))
					put(self.spark, x + BODY * (p[1] + (n[1] - p[1]) * f), y + BODY * (p[2] + (n[2] - p[2]) * f), s, a * 400, 1, AMBER)
				else
					local k = cl(blown / (TA - HIT))
					local arc = sin(k * pi)
					u = 0.5 + 0.5 * k
					z = 1 + 0.24 * arc; rot = -30 * arc
					x += sin(a * 71) * 24 * U * exp(-blown * 7); y += cos(a * 63) * 24 * U * exp(-blown * 7) - Q * 0.05 * arc
				end
			elseif o.kind == "crash" then
				local hit = 0.62
				local b = a - hit
				local w = Q * 0.052 * 28
				local e = 1 - exp(-math.max(0, b) * 3.2)
				local sh = if b > 0 then exp(-b * 8) * 22 * U else 0
				local on = ease(a / 0.18) * (1 - ease((b - 0.5) / 0.3))
				local go = (1 - ease(a / 0.4)) * -W * 0.3
				local bob = if b < 0 then sin(a * 26) * 5 * U else 0
				local arc = sin(cl(b / (TA - hit)) * pi)
				put(self.rear, CX + go - e * 260 * U, H * 0.54 + bob + e * 230 * U, w, -e * 38, on)
				self.nose.ZIndex = if b > 0 then 6 else 8 -- после удара нос саней уже позади
				put(self.nose, CX + go + e * 330 * U, H * 0.54 + bob + e * 60 * U, w, e * 46, on)
				u = if b < 0 then 0.42 * cl(a / hit) else 0.42 + 0.58 * ease(b / (TA - hit))
				z = 1 - 0.2 * ease(a / 0.25) * (1 - ease(b / 0.35))
				x += sin(a * 70) * sh + 80 * U * arc; y += cos(a * 61) * sh + bob - Q * 0.13 * arc
				rot = -30 * arc
				if b > 0 then put(self.ring, CX, CY, Q * (0.3 + b * 3), 0, math.max(0, 0.7 - b * 1.2), rgb(190, 205, 235)) end
			end
			pose(o.kind, u, x, y, z, rot, 1, tint)
		else
			cell(self.man, "body", math.floor(cl(q) * 15 + 0.5)); put(self.man, CX, CY, CW, 0, 1, tint)
			local b = q - 0.13
			if b > 0 and b < 0.5 then
				local fly = 1 - (1 - b / 0.5) ^ 3
				for i, p in BITS do
					local r = fly * Q * 0.62 * p[2]
					local f = self.bits[i]
					local s = p[3] * 2 * (1 - b) * U
					f.Visible = true; f.BackgroundColor3 = rgb(225, 240, 255):Lerp(rgb(255, 180, 90), hot); f.BackgroundTransparency = b / 0.5
					f.Position = UDim2.fromOffset(CX + cos(p[1]) * r * 1.2, CY + sin(p[1]) * r - b * Q * 0.3 * hot); f.Size = UDim2.fromOffset(s, s)
				end
				if b < 0.12 then put(self.flash, CX, CY, Q * (0.9 + b * 7), 0, 0.6 * (1 - b / 0.12), rgb(230, 244, 255):Lerp(rgb(255, 200, 120), hot)) end
			end
		end
		-- лёд растёт, пока он дрожит, и лопается, когда разогнулся
		for j, l in self.ice do
			local k = j - 1
			local b = math.max(0, (a - TA + 0.12) / 0.4)
			local an, g = k * 0.7 + 0.3, pop((a - 0.35 - k * 0.085) * 1.8)
			if g > 0 and b < 1 then
				local r = 1 + b * 1.5
				put(l, CX + cos(an) * Q * 0.19 * r, CY + sin(an) * Q * 0.27 * r, Q * (0.19 + 0.05 * (k % 3)) * g * (1 - 0.5 * b), math.deg(an) + 90 + b * 90, 0.92 * (1 - b))
			end
		end
		if self.claw and a > 1.1 and a < 1.8 then
			local box, l = self.claw[1], self.claw[2]
			local h = Q * 0.62
			box.Visible = true; box.Position = UDim2.fromOffset(CX - h / 2, CY - h / 2); box.Size = UDim2.fromOffset(h, h * ease((a - 1.1) / 0.13))
			l.Visible = true; l.Position = UDim2.new(); l.Size = UDim2.fromOffset(h, h); l.ImageColor3 = rgb(240, 247, 255); l.ImageTransparency = ease((a - 1.35) / 0.4)
		end
		words(word, o.note, 1)
	else
		---- снежинка-жизнь трескается
		local gap, m, small = W * 0.15, ease((t - C1) / 0.3), 0.62
		local lx, lw = CX - gap * m, FW * (1 - (1 - small) * m)
		local late = if o.last then 0.2 else 0
		snow(t, rgb(120, 140, 180), 0.45 * (1 - ease((t - self.GATE[if o.last then "last" else "normal"] - 0.1) / 0.4)), false, 0.35)
		local function broken(x: number)
			local q = (t - BR - late) / 0.7
			if q < 0 then flake(self.man, x, lw, 1, 0, 1)
			elseif q < 1 then
				cell(self.broken, "crack", math.min(8, math.floor(q * 8 + 0.5)))
				put(self.broken, x, CY, lw * 9.4 / 7.2, 0, 1 - ease((q - 0.75) / 0.25), WHITE:Lerp(rgb(24, 32, 54), 0.7 * q))
			end
		end
		if o.last then
			halo(1 - ease((t - BR - 1.1) / 0.3), 0, 1.9)
			flake(self.other, CX + gap, FW * small, 0.55 * m * (1 - ease((t - BR - 0.9) / 0.35)), 0, 0) -- вторая жизнь уже потрачена
			broken(lx + (if t > BR and t < BR + 0.2 then sin(hum * 80) * 4 * U else 0))
			words("OUT OF LIVES", if o.solo then "The ride is over" elseif o.ghost then "You ride on as a snow ghost" else "Your friends are still riding", ease((t - BR - 0.15) / 0.2) * (1 - ease((t - BR - 1.3) / 0.2)))
			opened = cl((t - BR - 1.25) / 0.75)
		else
			halo(1 - ease((t - BR - 1.8) / 0.3), 0, 1.9)
			local go = ease((t - BR - 0.45) / 0.35)
			local rx, rw = CX + gap * (1 - go), FW * (small + 0.2 * go)
			local s = t - (BR + 0.62)
			if s < 0.75 then
				put(self.otherGlow, rx, CY, rw * 2.1, 0, 0.35 * m, rgb(130, 180, 240))
				broken(lx)
				flake(self.other, rx, rw * (1 - 0.72 * ease((s - 0.1) / 0.55)), m, go * 70 + ease(s / 0.6) * 120, ease((t - C1 - 0.1) / 0.55))
				words("1 LIFE LEFT", "You will wake up at the sled", ease((t - BR) / 0.15) * (1 - ease((s - 0.5) / 0.2)))
			end
			if s > 0 then
				local q, far, hold = 1 - ease((s - 0.05) / 0.6), 1 - ease(s / 0.4), s - 0.72
				local op = ease((hold - 0.28) / 0.4)
				opened = cl((hold - 0.42) / 0.6)
				if hold > 0 then put(self.beam, CX, CY, Q * (0.5 + 2.4 * op), 0, math.min(1, 0.5 * ease(hold / 0.2) + op) * (1 - ease(opened * 1.3)), rgb(226, 238, 255)) end
				local g = 1 - 0.55 * ease((s - 0.35) / 0.3) + 0.55 * ease(hold / 0.25)
				if hold < 0.9 then hands(if hold < 0.28 then q else op, g, hold > 0 and hold < 0.3, if hold < 0.3 then far else ease((hold - 0.5) / 0.35)) end
			end
		end
		if opened > 0 then
			local e = ease(opened)
			setRim(self.rim, self.back, 1 - e, W, H, CY)
			self.white.Visible = not o.last; self.white.BackgroundTransparency = 0.15 + 0.85 * e
			return
		end
	end
	setRim(self.rim, self.back, 1, W, H, CY)
end

---------------------------------------------------------------- друзья видят, как жизнь погибшего поднимается и трескается; back — наоборот: осколки складываются, жизнь вернули аптечкой
function M.flash(at: Vector3, back: boolean?)
	local part = Instance.new("Attachment"); part.Name = "LifeFlake"; part.Parent = workspace.Terrain; part.WorldPosition = at
	local g = Instance.new("BillboardGui"); g.Size = UDim2.fromScale(5, 5); g.LightInfluence = 0; g.MaxDistance = 260; g.Adornee = part; g.Parent = part
	local glow, f = sprite("glow", 1, g), sprite("body", 2, g)
	glow.Position = UDim2.fromScale(0.5, 0.5); glow.Size = UDim2.fromScale(1, 1); glow.ImageColor3 = rgb(150, 195, 255); glow.Visible = true
	f.Position = UDim2.fromScale(0.5, 0.5); f.Visible = true
	cell(f, "body", 15)
	local t0 = os.clock()
	while part.Parent do
		local t = os.clock() - t0
		if t > 2 then break end
		if back then
			local q = 1 - (t - 0.1) / 0.8
			if q > 0 then cell(f, "crack", math.clamp(math.floor(q * 8 + 0.5), 0, 8)) else cell(f, "body", 15) end
			local s = if q > 0 then 0.68 else 0.72 * (1 + 0.3 * exp(-(t - 0.9) * 6))
			f.Size = UDim2.fromScale(s, s); f.Rotation = -80 * ease(t / 0.9)
			f.ImageTransparency = 1 - ease(t / 0.25) * (1 - ease((t - 1.5) / 0.45))
			glow.ImageTransparency = 1 - 0.8 * ease(t / 0.9) * (1 - ease((t - 1.4) / 0.5)); glow.ImageColor3 = rgb(255, 214, 160)
			g.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
			task.wait()
			continue
		end
		local q = (t - 1.05) / 0.75
		if q > 0 then cell(f, "crack", math.min(8, math.floor(q * 8 + 0.5))) end
		local s = (if q > 0 then 0.68 else 0.72) * pop(t * 1.4)
		f.Size = UDim2.fromScale(s, s); f.Rotation = if q > 0 then sin(t * 80) * 2 else (1 - ease(t / 0.9)) * -90
		f.ImageTransparency = ease((q - 0.7) / 0.3)
		glow.ImageTransparency = 1 - 0.6 * ease(t / 0.4) * (1 - ease(q))
		g.StudsOffsetWorldSpace = Vector3.new(0, 1.5 + 3 * ease(t / 1.1), 0)
		task.wait()
	end
	part:Destroy()
end

return M
