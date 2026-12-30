--!strict
-- Сцена экрана загрузки (Loader), нарисована в Blender живописным шейдером (blender/load_paint.py) и показана кадрами.
-- "join" — вход в меню: в темноте крутится одна снежинка, в конце темнота расходится косыми полосами.
-- "track" — перед дорогой: снежинка лопается, и на санях по кристаллу льда на каждого из группы; загрузился — на его месте сидит полярник.
-- Картинки качаются первыми. Не приехали за HOLD секунд — сцена идёт дальше без них, загрузку это не держит.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LoadScene = {}
LoadScene.__index = LoadScene

local NIGHT = Color3.fromRGB(9, 12, 20) -- как у Iris: переезд между серверами выглядит одним кадром
local SNOW = Color3.fromRGB(250, 251, 253)
local INK, PALE, WHITE = Color3.fromRGB(62, 82, 124), Color3.fromRGB(150, 163, 190), Color3.new(1, 1, 1)
local SPIN, RUSH, HOLD = 0.75, 0.5, 5 -- снежинка крутится, сжимается перед рождением, ждёт картинки не дольше
local SKIP = 8
local FONT = Enum.Font.FredokaOne

-- листы кадров: ширина и высота клетки, столбцов, клеток на листе. Лист не больше 1024: крупнее Roblox ужимает, и клетки съезжают
local ART: {[string]: {ids: {string}, w: number, h: number, cols: number, per: number}} = {
	flake = { ids = { "rbxassetid://132155840411050" }, w = 340, h = 340, cols = 3, per = 9 }, -- 0-8: повёрнута влево, 4 — лицом, вправо
	sit = { ids = { "rbxassetid://117825441948727" }, w = 256, h = 256, cols = 4, per = 16 }, -- 0-7 сидит, 8-15 машет
	sled = { ids = { "rbxassetid://111616166926633" }, w = 1024, h = 340, cols = 1, per = 3 }, -- полозья, кузов, ближний борт (поверх седоков)
	ice = { ids = { "rbxassetid://92475416121132" }, w = 384, h = 384, cols = 2, per = 4 }, -- 4 разных кристалла
	ring = { ids = { "rbxassetid://71553874747389" }, w = 1024, h = 1024, cols = 1, per = 1 },
	glow = { ids = { "rbxassetid://89496906382490" }, w = 512, h = 512, cols = 1, per = 1 },
}
-- сани и седоки сняты одной камерой: место в санях переводится в точку на экране простым сдвигом
local AZ, EL = math.rad(-56), math.rad(11)
local HIP = 3.35 -- высота седока над снегом

type Pair = { a: ImageLabel, b: ImageLabel }
type Rider = { name: string, ready: boolean, ice: ImageLabel, sit: Pair, tag: TextLabel, came: number, born: number, clip: number, turn: number }

local function ease(t: number): number t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function pop(t: number): number return if t <= 0 then 0 else 1 - math.exp(-6 * t) * math.cos(9 * t) end -- пружина

---------------------------------------------------------------- картинки
local function sprite(kind: string, z: number, parent: Instance): ImageLabel
	local d = ART[kind]
	local l = Instance.new("ImageLabel"); l.Name = kind; l.BackgroundTransparency = 1; l.BorderSizePixel = 0; l.AnchorPoint = Vector2.new(0.5, 0.5); l.ZIndex = z; l.Visible = false
	l.ImageRectSize = Vector2.new(d.w, d.h); l.Image = d.ids[1]; l.Parent = parent
	return l
end
local function cell(l: ImageLabel, kind: string, i: number)
	local d = ART[kind]
	l.Image = d.ids[i // d.per + 1]
	i %= d.per
	l.ImageRectOffset = Vector2.new(i % d.cols * d.w, i // d.cols * d.h)
end
local function put(l: ImageLabel, x: number, y: number, w: number, rot: number, a: number)
	if a < 0.01 or w < 3 then l.Visible = false return end
	l.Visible = true
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, w * l.ImageRectSize.Y / l.ImageRectSize.X)
	l.Rotation = rot
	l.ImageTransparency = 1 - a
end
-- кадр f из n и поверх него следующий: движение плавное и при восьми кадрах в секунду
local function loop(q: Pair, kind: string, f: number, base: number, n: number, x: number, y: number, w: number, rot: number, a: number)
	local i = math.floor(f) % n
	cell(q.a, kind, base + i); cell(q.b, kind, base + (i + 1) % n)
	put(q.a, x, y, w, rot, a); put(q.b, x, y, w, rot, a * (f % 1))
end
local function pair(kind: string, z: number, parent: Instance): Pair return { a = sprite(kind, z, parent), b = sprite(kind, z + 1, parent) } end

-- та же снежинка крутится на тёмном экране Iris
function LoadScene.flake(parent: Instance, z: number): Pair return pair("flake", z, parent) end
function LoadScene.halo(parent: Instance, z: number): ImageLabel return sprite("glow", z, parent) end
function LoadScene.night(q: Pair, halo: ImageLabel, vp: Vector2, scale: number, twist: number)
	local size, c = math.min(vp.Y, vp.X / 1.45), os.clock()
	halo.ImageColor3 = Color3.fromRGB(120, 160, 220); put(halo, vp.X / 2, vp.Y / 2, vp.Y * 1.9, 0, 0.3)
	loop(q, "flake", 4 + 3.9 * math.sin(c * 2.7), 0, 9, vp.X / 2, vp.Y / 2, size * 0.46 * scale, (c * 50 + twist) % 360, 1)
end

-- темнота косыми полосами: k 0 — кадр открыт, 1 — закрыт. Закрывается от углов к середине, открывается обратно
function LoadScene.blinds(parent: Instance, z: number): (number) -> ()
	local bars: {Frame} = {}
	return function(k: number)
		local vp = workspace.CurrentCamera.ViewportSize
		local step = math.max(16, vp.Y / 24)
		local reach = (vp.X + vp.Y) * 0.3536 -- от середины до угла поперёк полос
		local n = math.ceil(reach / step) + 1
		for i = 1, math.max(#bars, 2 * n + 1) do
			local b = bars[i]
			if not b then
				b = Instance.new("Frame"); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Rotation = -45; b.BackgroundColor3 = NIGHT; b.BorderSizePixel = 0; b.ZIndex = z; b.Parent = parent
				bars[i] = b
			end
			local c = (i - 1 - n) * step
			local h = ease((k * 1.55 - 1 + math.abs(c) / reach) / 0.55) * (step + 1.5)
			b.Visible = i <= 2 * n + 1 and h > 0.5
			b.Position = UDim2.new(0.5, c * 0.7071, 0.5, c * 0.7071)
			b.Size = UDim2.fromOffset(vp.X + vp.Y, h)
		end
	end
end

function LoadScene.new(mode: string, player: Player): any
	local self: any = setmetatable({}, LoadScene)
	self.mode = mode
	self.at = os.clock()
	self.rush, self.birth = nil, nil -- когда снежинка сжалась и лопнула
	self.goal, self.shown = 0, 0
	self.skipped, self.closed, self.out = false, false, nil
	self.word = "LOADING"
	self.riders = {} :: {Rider}
	self.ride = 0
	self.come, self.total = 0, 0 -- сколько картинок приехало и сколько всего

	local gui = Instance.new("ScreenGui"); gui.Name = "Loader"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 10000; gui.ResetOnSpawn = false; gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui:SetAttribute("NoSkin", true)
	self.gui = gui
	local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = NIGHT; back.BorderSizePixel = 0; back.Active = true; back.Parent = gui
	self.back = back

	self.halo = sprite("glow", 1, back)
	self.rings = {}
	for i = 1, 3 do local l = sprite("ring", 2, back); l.ImageColor3 = Color3.fromRGB(176, 184, 200); self.rings[i] = l end
	self.flakes = {}
	for i = 1, 46 do
		local s = math.random(3, 8)
		local f = Instance.new("Frame"); f.Size = UDim2.fromOffset(s, s); f.BackgroundColor3 = Color3.fromRGB(205, 214, 230); f.BorderSizePixel = 0; f.ZIndex = 3; f.Visible = false
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
		f.Parent = back
		self.flakes[i] = { f = f, x = math.random(), y = math.random(), v = 0.02 + s * 0.01, w = math.random() * 6.28 }
	end
	self.chunks = {}
	for i = 1, 5 do local l = sprite("ice", 4, back); cell(l, "ice", (i - 1) % 4); self.chunks[i] = l end
	self.spin = LoadScene.flake(back, 5)
	self.sled = {}
	for i = 1, 3 do local l = sprite("sled", 9 + i, back); cell(l, "sled", i - 1); self.sled[i] = l end
	self.lines = {}
	for i = 1, 14 do
		local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BackgroundColor3 = Color3.fromRGB(178, 190, 212); f.BorderSizePixel = 0; f.Rotation = 7; f.ZIndex = 60; f.Visible = false; f.Parent = back
		self.lines[i] = { f = f, x = math.random() * 1.3, y = math.random(), l = 0.08 + math.random() * 0.17, v = 1.2 + math.random() }
	end

	-- низ: тёмная полоса, слово, черта от середины к краям
	local foot = Instance.new("Frame"); foot.AnchorPoint = Vector2.new(0, 1); foot.Position = UDim2.fromScale(0, 1); foot.Size = UDim2.new(1, 0, 0.12, 90); foot.BackgroundColor3 = NIGHT; foot.BackgroundTransparency = 1; foot.BorderSizePixel = 0; foot.ZIndex = 70; foot.Parent = back
	local fade = Instance.new("UIGradient"); fade.Rotation = 90; fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.93), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 0) }); fade.Parent = foot
	self.foot = foot
	local function text(size: number, y: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.new(0.5, 0, 1, y); t.Size = UDim2.new(1, -40, 0, size * 1.5)
		t.Font = FONT; t.TextSize = size; t.TextColor3 = color; t.Text = ""; t.TextTransparency = 1; t.ZIndex = 71; t.Parent = back
		return t
	end
	self.head = text(26, -62, WHITE)
	self.note = text(17, -94, Color3.fromRGB(214, 222, 238))
	self.title = text(44, 0, if mode == "track" then INK else WHITE); self.title.Position = UDim2.fromScale(0.5, 0.075)
	self.title.Text = if mode == "track" then "Off to the North Pole" else "Sled to the North Pole"
	local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 1); bar.Position = UDim2.new(0.5, 0, 1, -28); bar.Size = UDim2.fromOffset(0, 6); bar.BackgroundColor3 = WHITE; bar.BorderSizePixel = 0; bar.ZIndex = 71; bar.Parent = back
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = bar end
	self.bar = bar
	local skip = Instance.new("TextButton"); skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -24, 1, -44); skip.Size = UDim2.fromOffset(150, 44); skip.BackgroundTransparency = 1; skip.TextXAlignment = Enum.TextXAlignment.Right
	skip.Font = FONT; skip.TextSize = 20; skip.TextColor3 = WHITE; skip.Visible = false; skip.ZIndex = 72; skip.Parent = back
	skip.Text = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "Skip  ·  Enter"
		elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "Skip  ·  Y" else "Skip"
	self.skip = skip
	skip.Activated:Connect(function() self.skipped = true end)
	-- пропустить можно и клавишей. used — нажатие уже занято: Enter в чате загрузку не пропускает
	self.keys = UserInputService.InputBegan:Connect(function(i: InputObject, used: boolean)
		if skip.Visible and not used and not UserInputService:GetFocusedTextBox() and (i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.ButtonY) then self.skipped = true end
	end)
	-- игра считает, что открыто окно (ViewCamera): курсор свободен, вслепую ничего не взять и в сани не сесть
	local shut = Instance.new("Frame"); shut.Size = UDim2.new(); shut.BackgroundTransparency = 1; shut:SetAttribute("Menu", true); shut.Parent = gui
	self.shut = shut

	gui.Parent = player:WaitForChild("PlayerGui")
	-- все листы сразу и отдельно; спрятанные картинки держат их в памяти, пока идёт сцена
	for kind, d in ART do
		for _, id in d.ids do
			self.total += 1
			local l = sprite(kind, 1, back); l.Image = id
			task.spawn(function()
				pcall(ContentProvider.PreloadAsync, ContentProvider, { l })
				self.come += 1
			end)
		end
	end
	self.frame = RunService.RenderStepped:Connect(function(dt) self:_step(dt) end)
	return self
end

---------------------------------------------------------------- кто едет
-- list: {name, ready}; порядок — места в санях
function LoadScene.people(self: any, list: {{name: string, ready: boolean}})
	if self.mode ~= "track" then return end -- в меню саней нет
	for i, w in list do
		local r = self.riders[i]
		if not r then
			local tag = Instance.new("TextLabel"); tag.BackgroundTransparency = 1; tag.AnchorPoint = Vector2.new(0.5, 0.5); tag.Size = UDim2.fromOffset(150, 22); tag.Font = FONT; tag.TextSize = 18; tag.TextTransparency = 1; tag.TextTruncate = Enum.TextTruncate.AtEnd; tag.Text = ""; tag.ZIndex = 61; tag.Parent = self.back
			local z = math.max(14, 40 - i * 2) -- передний закрывает заднего
			local ice = sprite("ice", z, self.back); cell(ice, "ice", (i - 1) % 4)
			r = { name = "", ready = false, ice = ice, sit = pair("sit", z, self.back), tag = tag, came = os.clock(), born = 0, clip = 0, turn = 0 }
			self.riders[i] = r
		end
		r.name = w.name
		if r.ready and not w.ready then r.born, r.came, r.clip, r.turn = 0, os.clock(), 0, 0 end -- кто-то вышел, и на это место сдвинулся тот, кто ещё грузится
		r.ready = w.ready
	end
	for i = #self.riders, #list + 1, -1 do -- кто-то вышел
		local r = self.riders[i]
		for _, l in { r.ice, r.sit.a, r.sit.b, r.tag } :: {Instance} do l:Destroy() end
		self.riders[i] = nil
	end
end

function LoadScene.set(self: any, k: number) self.goal = math.max(self.goal, k) end
function LoadScene.say(self: any, word: string) self.word = word end
function LoadScene.tip(self: any, line: string) self.note.Text = line end
-- полоса дошла до конца, и сцену успели увидеть
function LoadScene.full(self: any): boolean return self.goal >= 1 and self.shown > 0.985 and (self.ride > 0.8 or self.mode ~= "track") end

---------------------------------------------------------------- кадр
-- точка саней (вдоль, вверх) → сдвиг на экране, вниз — плюс
local function onSled(y: number, z: number): (number, number)
	y -= 1; z -= 2.6
	return y * math.sin(AZ), -(y * math.cos(AZ) * math.sin(EL) + z * math.cos(EL))
end

-- show — полоса, подсказка и название, words — главное слово
local function letters(self: any, t: number, show: number, words: number)
	self.foot.BackgroundTransparency = 1 - words
	self.bar.Size = UDim2.new(self.shown * 0.86, 0, 0, 6)
	self.bar.BackgroundTransparency = 1 - show
	self.head.Text = self.word .. string.rep(".", math.floor(t * 2.5) % 4)
	self.head.TextTransparency, self.note.TextTransparency, self.title.TextTransparency = 1 - words, 1 - show, 1 - show
	self.skip.Visible = t > SKIP and self.out == nil
end
-- вход в меню: одна снежинка в темноте. Она такая же, как на экране переезда (Iris), поэтому появляется сразу
function LoadScene._menu(self: any, dt: number, now: number, t: number)
	self.shown += math.clamp((self.goal - self.shown) * (1 - math.exp(-dt * 6)), 0, dt * 0.45)
	if self.goal >= 1 and self.goal - self.shown < 0.01 then self.shown = 1 end
	local out = if self.out then ease((now - self.out) / 0.35) else 0
	for _, q in self.flakes do
		q.y += q.v * dt; q.w += dt; q.x -= dt * q.v * 0.4
		if q.y > 1.02 then q.y = -0.02; q.x = math.random() end
		if q.x < -0.02 then q.x = 1.02 end
		q.f.Position = UDim2.fromScale(q.x + math.sin(q.w) * 0.008, q.y)
		q.f.BackgroundTransparency = 0.5 + out * 0.5
		q.f.Visible = true
	end
	LoadScene.night(self.spin, self.halo, workspace.CurrentCamera.ViewportSize, 1 + out * 0.9, 0)
	for _, l in { self.spin.a, self.spin.b, self.halo } :: {ImageLabel} do l.ImageTransparency = 1 - (1 - l.ImageTransparency) * (1 - out) end
	local show = ease(t / 0.4) * (1 - out)
	letters(self, t, show, show)
end

function LoadScene._step(self: any, dt: number)
	local now = os.clock()
	local t = now - self.at
	dt = math.min(dt, 1 / 20)
	if self.mode ~= "track" then self:_menu(dt, now, t) return end
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local W, H = vp.X, vp.Y
	local Q = math.min(H, W / 1.45) -- в узком окне сани тоже влезают
	local cx, cy = W / 2, H / 2

	---- снежинка ждёт картинки, потом сжимается и лопается
	if not self.rush and t > SPIN and (self.come >= self.total or t > HOLD) then self.rush = now end
	if not self.birth and self.rush and now - self.rush >= RUSH then self.birth = now end
	local rush = if self.rush then ease((now - self.rush) / RUSH) else 0
	local born = if self.birth then now - self.birth else -1

	---- полоса и слова
	if self.birth then self.shown += math.clamp((self.goal - self.shown) * (1 - math.exp(-dt * 6)), 0, dt * (if self.goal >= 1 then 0.9 else 0.45)) end
	if self.goal >= 1 and self.goal - self.shown < 0.01 then self.shown = 1 end
	local b = ease(born / 0.16)
	local show = ease((born - 0.1) / 0.3) * (if self.out then 1 - ease((now - self.out) / 0.25) else 1)
	local words = math.max(show, if self.birth then 0 else ease((t - 1.6) / 0.4)) -- картинки едут долго: хотя бы слово
	self.back.BackgroundColor3 = NIGHT:Lerp(SNOW, b)
	letters(self, t, show, words)

	if not self.birth then
		LoadScene.night(self.spin, self.halo, vp, 1 - rush * 0.35, rush * rush * 160)
		return
	end
	self.spin.a.Visible, self.spin.b.Visible = false, false
	local kick = math.exp(-born * 7) -- толчок при рождении
	cx += math.sin(t * 71) * 14 * kick; cy += math.cos(t * 63) * 14 * kick
	self.halo.ImageColor3 = WHITE; put(self.halo, cx, cy, H * 1.9, 0, 0.95)

	---- сани
	local s = born
	-- едем, даже если кто-то так и не загрузился: иначе экран висел бы из-за него у всех
	local going = self.goal >= 1 and self.shown > 0.8
	self.ride += ((if going then 1 else 0) - self.ride) * (1 - math.exp(-dt * 3.2))
	local ride = self.ride

	---- снег, кольца, льдинки
	for _, q in self.flakes do
		q.y += q.v * dt * (1 + ride); q.w += dt; q.x -= dt * (q.v * 0.4 + ride * (0.2 + q.v * 4))
		if q.y > 1.02 then q.y = -0.02; q.x = math.random() end
		if q.x < -0.02 then q.x = 1.02; q.y = math.random() end
		q.f.Position = UDim2.fromScale(q.x + math.sin(q.w) * 0.008, q.y)
		q.f.Visible = true
	end
	for i, l in self.rings do
		local ph = (born * 0.28 + (i - 1) / 3) % 1
		put(l, cx, cy, H * (0.35 + ph * 2.5), i * 21 + t * 9, (1 - ph) * (0.22 + 0.5 * math.exp(-born * 0.9)) * ease(ph / 0.06))
	end
	for i, l in self.chunks do
		local a = i * 1.257 + t * 0.16 - 0.75
		local far = pop(born * 1.1) * H * (0.42 + 0.1 * ((i - 1) % 3) + 0.22)
		put(l, cx + math.cos(a) * far * 1.35, cy + math.sin(a) * far * 0.8, H * (0.1 + 0.035 * ((i - 1) % 3)), t * (if i % 2 == 1 then 22 else -17) + i * 70, 1)
	end

	---- сани
	local u = Q * 0.05 -- одна единица модели на экране
	local leave = if self.out then ((now - self.out) / 0.5) ^ 2 * W * 1.25 else 0
	local sx = cx - Q * 0.02 + leave
	local sy = cy + Q * 0.03 + math.sin(t * 1.8) * 6 * (1 - ride) + math.sin(t * 15) * 3 * ride + leave * 0.13
	local tilt = math.sin(t * 1.9) * 1.2 - ride * 1.6
	local p0, p1 = pop(s * 1.2), pop((s - 0.22) * 1.2)
	put(self.sled[1], sx - (1 - p0) * W * 0.8, sy + (1 - p0) * H * 0.3, 28 * u, tilt - (1 - p0) * 25, math.clamp(p0 * 3, 0, 1))
	for i = 2, 3 do put(self.sled[i], sx + (1 - p1) * W * 0.8, sy - (1 - p1) * H * 0.4, 28 * u, tilt + (1 - p1) * 25, math.clamp(p1 * 3, 0, 1)) end
	self.sled[3].ZIndex = 50 -- ближний борт поверх седоков

	---- седоки
	local n = #self.riders
	local cosT, sinT = math.cos(math.rad(tilt)), math.sin(math.rad(tilt))
	local gap = math.min(3, 10 / math.max(1, n - 1))
	for i, r in self.riders do
		local ox, oy = onSled(-2.7 + (i - 1) * gap - 0.55, HIP + 1.25)
		ox *= u; oy *= u
		local x, y = sx + ox * cosT - oy * sinT, sy + ox * sinT + oy * cosT
		local start = math.max(r.came, self.birth + 0.3 + i * 0.08)
		if r.ready and r.born == 0 and now > start then r.born = now end
		local on = if r.born > 0 then now - r.born else -1
		put(r.ice, x, y + u * 0.6, 4.1 * u * pop((now - start) * 1.5) * (1 - ease(on / 0.2)), math.sin(t * 2 + i) * 3, if r.ready and r.born == 0 then 0 else 1)
		local k = pop(on * 1.4)
		-- машет на ходу: первый всё время, остальные по очереди. Поза сменяется за 0.15 секунды
		local want = if ride > 0.4 and (i == 1 or (t + i * 1.3) % 3 < 1.5) then 8 else 0
		local f = t * 8 + i * 3
		if want ~= r.clip and r.turn == 0 then r.turn = now end
		local m = if r.turn > 0 then (now - r.turn) / 0.15 else 0
		if m >= 1 then r.clip = 8 - r.clip; r.turn = 0; m = 0 end
		loop(r.sit, "sit", f, r.clip, 8, x, y, 6.6 * u * k, 0, 1)
		if m > 0 then
			cell(r.sit.b, "sit", 8 - r.clip + math.floor(f) % 8)
			put(r.sit.b, x, y, 6.6 * u * k, 0, m)
		end
		-- имя над головой
		if r.name ~= "" then
			r.tag.Position = UDim2.fromOffset(x, y - u * 3.9 - (if n > 4 then i % 4 * 17 else i % 2 * 22))
			r.tag.TextSize = if n > 4 then 14 else 18
			r.tag.Text = r.name
			r.tag.TextColor3 = if r.ready then INK else PALE
			r.tag.TextTransparency = 1 - show
		else
			r.tag.TextTransparency = 1
		end
	end

	---- ветер
	for _, l in self.lines do
		l.x -= l.v * dt
		if l.x < -0.3 then l.x = 1.15; l.y = math.random() end
		l.f.Visible = ride > 0.05
		l.f.Position = UDim2.fromScale(l.x + l.l / 2, l.y)
		l.f.Size = UDim2.new(l.l, 0, 0, 3)
		l.f.BackgroundTransparency = 1 - ride * 0.8
	end
end

---------------------------------------------------------------- конец: в меню темнота расходится полосами; перед дорогой сани уносятся, снег расходится кругом
function LoadScene.finish(self: any)
	if self.closed then return end
	self.closed = true
	self.out = os.clock()
	self.back.Active = false
	self.shut:Destroy()
	self.keys:Disconnect()
	if self.birth or self.mode ~= "track" then task.wait(0.42) end
	self.frame:Disconnect()
	if self.mode ~= "track" then
		local shade = LoadScene.blinds(self.gui, 90)
		shade(1)
		self.back.Visible = false
		local from = os.clock()
		while os.clock() - from < 0.65 do
			shade(1 - ease((os.clock() - from) / 0.65))
			RunService.RenderStepped:Wait()
		end
		self.gui:Destroy()
		return
	end
	local color = self.back.BackgroundColor3
	local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(0.5, 0.5); ring.Position = UDim2.fromScale(0.5, 0.5); ring.BackgroundTransparency = 1; ring.Size = UDim2.fromOffset(2, 2)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = ring
	local s = Instance.new("UIStroke"); s.Color = color; s.Parent = ring
	local reach = workspace.CurrentCamera.ViewportSize.Magnitude / 2
	s.Thickness = reach * 1.15
	ring.Parent = self.gui
	self.back.Visible = false
	local t0 = os.clock()
	while os.clock() - t0 < 0.7 do
		local e = ((os.clock() - t0) / 0.7) ^ 2
		ring.Size = UDim2.fromOffset(2 + e * reach * 2.1, 2 + e * reach * 2.1)
		RunService.RenderStepped:Wait()
	end
	self.gui:Destroy()
end

return LoadScene
