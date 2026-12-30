--!strict
-- Итоги поездки на весь экран, той же краской, что сцена гибели (DeathScene). Игру закрывает рваный круг, в темноте — снежинка.
-- Проигрыш: снежинка трескается и повисает расколотой. Победа: полярники всей группы взлетают, рассыпаются в снежинки, и те сливаются в одну
-- большую под северным сиянием, в золотом свете. Под ней итоги и вся группа. Кадр зависит только от времени (draw). Запускает и озвучивает EndFX.
local Scene = require(script.Parent:WaitForChild("DeathScene"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local K = Scene.kit
local sprite, cell, put, dot, ease, pop, cl = K.sprite, K.cell, K.put, K.dot, K.ease, K.pop, K.cl
local sin, cos, exp = math.sin, math.cos, math.exp
local rgb = Color3.fromRGB
local WHITE, NIGHT = Color3.new(1, 1, 1), K.NIGHT
local GOLD, GREY, ICE = rgb(255, 214, 120), rgb(158, 176, 206), rgb(232, 240, 255)

local M = {}
M.__index = M

export type Mate = { name: string, out: boolean }
export type Stat = { word: string, to: number, show: (number) -> string, note: string?, bright: boolean? }
export type Opts = { win: boolean, gold: boolean, title: string, reason: string, stats: {Stat}, team: {Mate}, next: string? }

-- dark: стало темно; crack: снежинка треснула; boom: все слились в одну; title, stats: слова и числа; full: видно всё
M.LOSE = { dark = 0.6, crack = 1.2, boom = 1.2, title = 1.45, stats = 2, full = 3.9 }
M.WIN = { dark = 0.6, crack = 1.95, boom = 3.75, title = 3.95, stats = 4.5, full = 6.4 }
M.STEP, M.COUNT = 0.28, 0.75 -- числа появляются по очереди и набегают
M.PICTURES = { "iris", "body", "born", "crack", "marks", "glow", "ring" }
local MEN, FLY = 6, 1.15 -- больше шести полярников в ряд не влезает; секунд летит, пока не рассыплется

local rng = Random.new(12)
local SNOW, BITS, STARS, RIBBON = {}, {}, {}, {}
for i = 1, 60 do SNOW[i] = { rng:NextNumber(), rng:NextNumber(), rng:NextNumber(2, 6.5), rng:NextNumber(0.03, 0.09) } end
for i = 1, 26 do BITS[i] = { rng:NextNumber(0, 6.28), rng:NextNumber(0.2, 0.9), rng:NextNumber(2, 6), rng:NextNumber(0.1, 0.5) } end
for i = 1, 14 do STARS[i] = { rng:NextNumber(0, 6.28), rng:NextNumber(0.24, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(12, 30) } end
for i = 1, 30 do RIBBON[i] = { rng:NextNumber(-0.02, 0.02), rng:NextNumber(0.75, 1.25), rng:NextNumber(0, 6.28), rng:NextNumber(-4, 4) } end
local GREEN, TEAL, VIOLET = rgb(92, 240, 170), rgb(80, 190, 235), rgb(168, 116, 255)

local function fade(l: Instance, a: number, b: number, c: number)
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.45, b), NumberSequenceKeypoint.new(1, c) })
	g.Parent = l
end

function M.new(parent: Instance, o: Opts): any
	local self: any = setmetatable({}, M)
	self.o = o
	self.T = if o.win then M.WIN else M.LOSE
	local root = Instance.new("Frame"); root.Name = "EndScene"; root.Size = UDim2.fromScale(1, 1); root.BackgroundTransparency = 1; root.ClipsDescendants = true
	self.root = root
	self.back = K.sheet(root, 2, NIGHT)
	self.rim = K.newRim(root, 2)
	-- всё, что внутри темноты, гаснет разом, когда круг открывается
	local all = Instance.new("Frame"); all.Size = UDim2.fromScale(1, 1); all.BackgroundTransparency = 1; all.BorderSizePixel = 0; all.ZIndex = 3; all.Visible = false; all.Parent = root
	self.all = all
	self.veil = K.sheet(root, 40, NIGHT)
	self.sky = {}
	if o.win or o.gold then
		for i = 1, #RIBBON do
			local l = Ui.brush(all, "Bar", { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1, Visible = false })
			fade(l, 1, 0.1, 1); self.sky[i] = l
		end
	end
	self.halo = sprite("glow", 2, all)
	self.warm = sprite("glow", 3, all)
	self.snow = {}
	for i = 1, #SNOW do self.snow[i] = dot(all, 4) end
	self.men = {}
	if o.win then for i = 1, math.clamp(#o.team, 1, MEN) do self.men[i] = sprite("born", 6, all) end end
	self.ring = sprite("ring", 5, all)
	self.big = sprite("body", 7, all)
	self.broken = sprite("crack", 7, all)
	self.flash = sprite("glow", 9, all)
	self.bits, self.stars = {}, {}
	for i = 1, #BITS do self.bits[i] = dot(all, 9) end
	if o.win then for i = 1, #STARS do self.stars[i] = sprite("marks", 10, all) end end
	local function text(color: Color3, words: string): TextLabel
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Font = K.FONT; t.TextColor3 = color; t.TextTransparency = 1; t.Text = words; t.ZIndex = 12; t.Parent = all
		return t
	end
	self.title = text(if o.win or o.gold then GOLD else ICE, o.title)
	self.reason = text(GREY, o.reason)
	self.next = text(ICE, o.next or "")
	self.left = text(GREY, "")
	self.stats = {}
	for i, s in o.stats do
		self.stats[i] = { text(WHITE, ""), text(GREY, s.word), text(if s.bright then GOLD else GREY, s.note or "") }
	end
	self.team = {}
	if #o.team > 1 then
		for i, m in o.team do
			local tag = text(if m.out then GREY else ICE, m.name); tag.TextTruncate = Enum.TextTruncate.AtEnd
			self.team[i] = { sprite(if m.out then "crack" else "body", 11, all), tag }
		end
	end
	root.Parent = parent
	return self
end
function M.destroy(self: any) self.root:Destroy() end

-- t — секунды от начала, clock — часы для покачиваний, left — секунд до лобби, open: 0 закрыто … 1 игра снова видна
function M.draw(self: any, t: number, clock: number, left: number, open: number)
	local o: Opts, T = self.o, self.T
	local vp = workspace.CurrentCamera.ViewportSize
	local W, H = vp.X, vp.Y
	local Q = math.min(H, W / 1.45)
	local U = Q / 720
	local CX = W / 2
	local crew = #self.team > 0
	-- луч снежинки, повёрнутый вниз, не доходит до заголовка
	local CY = H * (if crew then 0.245 else 0.275)
	local FW = Q * (if crew then 0.45 else 0.52)
	local mild = o.win or o.gold

	if t < T.dark then
		self.all.Visible = false
		K.setRim(self.rim, self.back, ease(t / T.dark * 0.94), W, H, CY)
		return
	end
	self.all.Visible = open < 0.3
	self.veil.Visible = open > 0 and open < 0.3
	self.veil.BackgroundTransparency = 1 - ease(open / 0.26)
	K.setRim(self.rim, self.back, 1 - ease((open - 0.3) / 0.7), W, H, CY)
	if open >= 0.3 then return end
	for _, l in { self.ring, self.warm, self.big, self.broken, self.flash } :: {ImageLabel} do l.Visible = false end

	---- небо
	local sky = ease((t - T.dark - 0.1) / 1.4) * (if o.win then 0.35 + 0.65 * ease((t - T.boom) / 0.8) else 0.4)
	for i, l in self.sky do
		local q = RIBBON[i]
		local u = (i - 0.5) / #RIBBON
		local y = 0.2 + 0.07 * sin(u * 7 + clock * 0.35) + 0.03 * sin(u * 17 - clock * 0.5)
		local long = H * 0.62 * q[2] * (1 + 0.12 * sin(clock * 0.8 + q[3]))
		l.Visible = true
		l.Position = UDim2.fromOffset((u + q[1] + 0.008 * sin(clock * 0.6 + q[3])) * W, y * H)
		l.Size = UDim2.fromOffset(long, W / #RIBBON * 2.1)
		l.Rotation = 90 + q[4]
		local k = 0.5 + 0.5 * sin(u * 5 + clock * 0.22)
		l.ImageColor3 = if k < 0.5 then GREEN:Lerp(TEAL, k * 2) else TEAL:Lerp(VIOLET, k * 2 - 1)
		l.ImageTransparency = 1 - sky * (0.4 + 0.13 * sin(clock * 1.1 + q[3]))
	end
	---- снег
	local fall = if o.win then -0.6 else 1 -- при победе поднимается
	local snowA = 0.7 * ease((t - T.dark) / 0.6)
	for i, q in SNOW do
		local f, r = self.snow[i], q[3] * U * 1.5
		f.Visible = true
		f.BackgroundColor3 = if o.win and i % 3 == 0 then GOLD else rgb(150, 172, 214)
		f.BackgroundTransparency = 1 - snowA * math.min(1, q[3] / 7)
		f.Position = UDim2.fromOffset((q[1] + 0.012 * sin(clock * 0.7 + i)) * W, (q[2] + clock * q[4] * fall) % 1 * H)
		f.Size = UDim2.fromOffset(r, r)
	end

	---- снежинка
	local b = t - T.boom
	if o.win then
		put(self.halo, CX, H * 0.45, Q * 1.9, 0, 0.32 * ease((t - T.dark) / 0.6), rgb(110, 160, 220))
		put(self.warm, CX, CY, Q * (1.02 + 0.04 * sin(clock * 1.3)) * ease(b / 0.35), 0, 0.62, rgb(255, 196, 110))
		local n = #self.men
		local k = if n == 1 then 1 elseif n == 2 then 0.85 elseif n <= 4 then 0.7 else 0.58
		local gap = math.min(Q * 0.62 * k, W * 0.92 / n)
		for i, l in self.men do
			local s = t - T.dark - 0.1 - (i - 1) * 0.08
			local at = CX + (i - (n + 1) / 2) * gap
			local join = ease((t - 3.2) / 0.55)
			if s <= 0 or b >= 0 then l.Visible = false continue end
			local y = H * 0.45 + Q * 0.3 * (1 - ease(s / 0.95)) + sin(clock * 3 + i) * 4 * U
			if s < FLY then
				cell(l, "born", math.floor(cl(s / 1.05) * 16 + 0.5))
				put(l, at, y, Q * 0.7 * k * (0.35 + 0.65 * ease(s / 0.8)), (i - (n + 1) / 2) * 5 * (1 - ease(s / FLY)), ease(s / 0.18))
			else
				cell(l, "body", math.floor(cl((s - FLY) / 0.95) * 15 + 0.5))
				local e = join * join
				put(l, at + (CX - at) * e, y + (CY - y) * join, Q * 0.7 * 10 / 7.4 * k * (1 - 0.55 * join), 220 * e, 1)
			end
		end
		if b >= 0 then
			local z = pop(b * 1.3)
			local w = FW / 0.72 * (0.45 + 0.55 * z) * (1 + 0.012 * sin(clock * 1.6))
			cell(self.big, "body", 15)
			put(self.big, CX, CY, w, clock * 5 % 360, 1)
			put(self.ring, CX, CY, Q * (0.4 + b * 2.2), b * 30, 0.8 * (1 - ease(b / 0.9)), rgb(255, 226, 160))
			put(self.flash, CX, CY, Q * (1.1 + b * 3), 0, 0.95 * (1 - ease(b / 0.5)), rgb(255, 244, 214))
			for i, l in self.stars do
				local q = STARS[i]
				local v = math.max(0, sin(clock * 1.7 + q[3]))
				put(l, CX + cos(q[1]) * Q * q[2] * 1.35, CY + sin(q[1]) * Q * q[2] * 0.42, q[4] * 2.4 * U * v, 0, v * ease(b / 0.4), if i % 2 == 0 then rgb(255, 232, 170) else ICE)
			end
		end
	else
		local s = t - T.dark
		put(self.halo, CX, CY, Q * 1.75, 0, (0.36 - 0.12 * ease(b / 0.5)) * ease(s / 0.4), if o.gold then rgb(120, 170, 210) else rgb(104, 140, 204))
		if b < 0 then
			local shake = ease((b + 0.35) / 0.3) * 4 * U
			cell(self.big, "body", 15)
			put(self.big, CX + sin(clock * 80) * shake, CY, FW / 0.72, (1 - ease(s / 0.6)) * -40, ease(s / 0.3))
		else
			-- трескается и повисает: куски чуть расходятся и сходятся, будто дышат
			cell(self.broken, "crack", math.min(4, math.floor(b / 0.5 * 4 + 0.5)))
			local kick = exp(-b * 7) * 8 * U
			put(self.broken, CX + sin(clock * 70) * kick, CY + sin(clock * 0.9) * 5 * U, FW * 9.4 / 7.2 * (1 + 0.015 * sin(clock * 1.1)), sin(clock * 0.6) * 2.2, 1, WHITE:Lerp(rgb(150, 172, 214), 0.8 * ease(b / 1.2)))
		end
	end
	---- осколки: при победе разлетаются, при проигрыше осыпаются
	if b > 0 and b < 1.6 then
		for i, q in BITS do
			local f, out = self.bits[i], 1 - exp(-b * 3.2)
			local r, z = Q * q[2] * out * (if o.win then 0.95 else 0.42), q[3] * 2 * U * (1 - b / 1.6)
			f.Visible = true
			f.BackgroundColor3 = if o.win then rgb(255, 228, 160) else rgb(196, 212, 240)
			f.BackgroundTransparency = b / 1.6
			f.Position = UDim2.fromOffset(CX + cos(q[1]) * r * 1.25, CY + sin(q[1]) * r + (if o.win then 0 else b * b * H * q[4]))
			f.Size = UDim2.fromOffset(z, z)
		end
	else
		for _, f in self.bits do f.Visible = false end
	end

	---- слова
	local function word(l: TextLabel, x: number, y: number, size: number, min: number, wide: number, at: number, alpha: number?)
		local a = ease((t - at) / 0.4)
		l.Visible = a > 0.01
		if a <= 0.01 then return end
		local z = math.max(size * U, min)
		l.TextSize = z
		l.Size = UDim2.fromOffset(wide, z * 1.4)
		l.Position = UDim2.fromOffset(x, y * H + (1 - a) * 18 * U)
		l.TextTransparency = 1 - a * (alpha or 1)
	end
	word(self.title, CX, if crew then 0.515 else 0.575, 58, 28, W - 20, T.title)
	word(self.reason, CX, if crew then 0.58 else 0.645, 21, 14, W - 20, T.title + 0.2)
	local n = #self.team
	local step = math.min(150 * U + 20, W * 0.94 / math.max(1, n))
	for i, m in self.team do
		local x, at = CX + (i - (n + 1) / 2) * step, T.title + 0.35 + i * 0.07
		local out = o.team[i].out
		local z = pop((t - at) * 1.5)
		cell(m[1], if out then "crack" else "body", if out then 4 else 15)
		put(m[1], x, 0.66 * H, Q * (if out then 0.118 else 0.125) * z, sin(clock * 0.8 + i) * 5, cl(z * 2), if out then rgb(150, 170, 210) else WHITE)
		word(m[2], x, 0.715, 17, 12, step - 8, at + 0.1)
	end
	local col = math.min(W * 0.94, 1000 * U + 60) / math.max(1, #self.stats)
	for i, s in self.stats do
		local d = o.stats[i]
		local x, at = CX + (i - (#self.stats + 1) / 2) * col, T.stats + (i - 1) * M.STEP
		s[1].Text = d.show(math.floor(d.to * ease((t - at) / M.COUNT) + 0.5))
		word(s[1], x, if crew then 0.79 else 0.75, 36, 20, col, at)
		word(s[2], x, if crew then 0.837 else 0.802, 16, 12, col, at)
		word(s[3], x, if crew then 0.87 else 0.838, 15, 11, col, at + M.COUNT)
	end
	word(self.next, CX, 0.915, 19, 13, W - 20, T.stats + #self.stats * M.STEP + 0.3)
	self.left.Text = ("Back to the lobby in %d"):format(math.max(0, math.ceil(left)))
	word(self.left, CX, 0.96, 17, 12, W - 20, T.title + 0.6)
	if mild then self.left.TextColor3 = rgb(196, 208, 230) end
end

return M
