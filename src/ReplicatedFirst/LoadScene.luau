--!strict
-- Сцена экрана загрузки (Loader): в темноте крутится ледяной кубик, лопается, и из него появляется полярник.
-- "join" — вход в игру: пока растёт полоса, вокруг него собираются сани. "track" — перед дорогой: на санях сидят кубики,
-- по одному на каждого из группы; загрузился — кубик раскалывается, и на его месте человечек.
-- Всё из простых деталей и без картинок: сцену видно, когда ещё ничего не скачано.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LoadScene = {}
LoadScene.__index = LoadScene

local NIGHT = Color3.fromRGB(9, 12, 20) -- как у Iris: переезд между серверами выглядит одним кадром
local SNOW = Color3.fromRGB(243, 248, 255)
local ICE, PALE, DEEP = Color3.fromRGB(94, 138, 200), Color3.fromRGB(158, 194, 236), Color3.fromRGB(52, 80, 132)
local WHITE, LAMP = Color3.new(1, 1, 1), Color3.fromRGB(255, 206, 92)
local ACCENT = { Color3.fromRGB(226, 70, 70), Color3.fromRGB(245, 160, 44), Color3.fromRGB(70, 176, 108), Color3.fromRGB(146, 104, 216),
	Color3.fromRGB(38, 172, 190), Color3.fromRGB(232, 104, 164), Color3.fromRGB(70, 104, 220), Color3.fromRGB(150, 184, 52) }
local FOV, FAR = 40, 20 -- те же числа в Iris: кубик там такой же
local BIRTH = 1.25 -- секунд кубик крутится в темноте
local SKIP = 8
local FONT = Enum.Font.FredokaOne

-- деталь прилетает из src на своё место пружиной и по дороге растёт
type Piece = { p: BasePart, size: Vector3, off: CFrame, joint: string?, k: number, v: number, born: number, src: Vector3, spin: Vector3, still: boolean }
type Spring = { x: Vector3, v: Vector3, goal: Vector3 }
type Rider = { name: string, ready: boolean, cube: Piece, body: {Piece}, joints: {[string]: Spring}, tag: TextLabel, born: number }

local JOINT: {[string]: CFrame} = {
	head = CFrame.new(0, 1.15, 0), tail = CFrame.new(0.55, 0.85, 0.6),
	armR = CFrame.new(1.5, 0.7, 0), armL = CFrame.new(-1.5, 0.7, 0), legR = CFrame.new(0.5, -1, 0), legL = CFrame.new(-0.5, -1, 0),
}
local V = Vector3.new
-- углы суставов в градусах
local STAR = { armR = V(0, 0, 82), armL = V(0, 0, -82), legR = V(0, 0, 24), legL = V(0, 0, -24), head = V(0, 0, 0), tail = V(20, 0, 0) }
local JOY = { armR = V(10, 0, 150), armL = V(-10, 0, -120), legR = V(30, 0, 14), legL = V(-20, 0, -14), head = V(8, 0, 10), tail = V(40, 0, 0) }
local SIT = { armR = V(58, 0, 12), armL = V(58, 0, -12), legR = V(82, 0, 14), legL = V(82, 0, -14), head = V(0, 0, 0), tail = V(35, 0, 0) }
local RIDE = { armR = V(30, 0, 150), armL = V(60, 0, -10), legR = V(82, 0, 14), legL = V(82, 0, -14), head = V(10, 0, 0), tail = V(95, 0, 0) }

local rng = Random.new()
local function around(r: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	return V(math.cos(a) * r, math.sin(a) * r, rng:NextNumber(-4, 4))
end

function LoadScene.new(mode: string, player: Player): any
	local self: any = setmetatable({}, LoadScene)
	self.mode = mode
	self.at = os.clock()
	self.goal, self.shown = 0, 0
	self.skipped, self.closed, self.out = false, false, nil
	self.word = "LOADING"
	self.riders = {} :: {Rider}
	self.pieces = {} :: {Piece} -- сани
	self.ride = 0
	self.lift = 0 -- 0 — полярник парит, 1 — сидит в санях
	self.bright = 0

	local gui = Instance.new("ScreenGui"); gui.Name = "Loader"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 10000; gui.ResetOnSpawn = false
	gui:SetAttribute("NoSkin", true)
	self.gui = gui
	local back = Instance.new("Frame"); back.Size = UDim2.fromScale(1, 1); back.BackgroundColor3 = NIGHT; back.BorderSizePixel = 0; back.Active = true; back.Parent = gui
	self.back = back
	local slope = Instance.new("UIGradient"); slope.Rotation = 90; slope.Parent = back
	slope.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 229, 248)), ColorSequenceKeypoint.new(0.45, WHITE), ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 237, 250)) })
	-- мягкий свет за кубиком
	self.glow = {}
	for i = 1, 18 do
		local g = Instance.new("Frame"); g.AnchorPoint = Vector2.new(0.5, 0.5); g.Position = UDim2.fromScale(0.5, 0.5); g.BackgroundColor3 = Color3.fromRGB(150, 196, 255); g.BorderSizePixel = 0; g.BackgroundTransparency = 1
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = g
		g.Parent = back
		self.glow[i] = g
	end
	local snow = Instance.new("Frame"); snow.Size = UDim2.fromScale(1, 1); snow.BackgroundTransparency = 1; snow.ClipsDescendants = true; snow.Parent = back
	self.flakes = {}
	for i = 1, 46 do
		local s = math.random(3, 7)
		local f = Instance.new("Frame"); f.Size = UDim2.fromOffset(s, s); f.BackgroundColor3 = WHITE; f.BackgroundTransparency = 0.3 + math.random() * 0.45; f.BorderSizePixel = 0
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
		f.Parent = snow
		self.flakes[i] = { f = f, x = math.random(), y = math.random(), v = 0.03 + s * 0.012, w = math.random() * 6.28 }
	end

	local view = Instance.new("ViewportFrame"); view.Size = UDim2.fromScale(1, 1); view.BackgroundTransparency = 1; view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(168, 178, 198); view.LightColor = Color3.fromRGB(196, 190, 180); view.LightDirection = V(-0.7, -1.2, -0.9); view.Parent = back
	local cam = Instance.new("Camera"); cam.FieldOfView = FOV; cam.CFrame = CFrame.new(0, 0, FAR); cam.Parent = view
	view.CurrentCamera = cam
	self.view, self.cam = view, cam

	-- низ: тёмная полоса, слово, черта от середины к краям
	local foot = Instance.new("Frame"); foot.AnchorPoint = Vector2.new(0, 1); foot.Position = UDim2.fromScale(0, 1); foot.Size = UDim2.new(1, 0, 0.12, 90); foot.BackgroundColor3 = NIGHT; foot.BorderSizePixel = 0; foot.Parent = back
	local fade = Instance.new("UIGradient"); fade.Rotation = 90; fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.55), NumberSequenceKeypoint.new(1, 0) }); fade.Parent = foot
	self.foot = foot
	local function text(size: number, y: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.new(0.5, 0, 1, y); t.Size = UDim2.new(1, -40, 0, size * 1.5)
		t.Font = FONT; t.TextSize = size; t.TextColor3 = color; t.Text = ""; t.TextTransparency = 1; t.Parent = back
		return t
	end
	self.head = text(26, -62, WHITE)
	self.note = text(17, -94, Color3.fromRGB(196, 214, 238))
	self.title = text(44, 0, DEEP); self.title.Position = UDim2.fromScale(0.5, 0.11)
	self.title.Text = if mode == "track" then "Off to the North Pole" else "Sled to the North Pole"
	local bar = Instance.new("Frame"); bar.AnchorPoint = Vector2.new(0.5, 1); bar.Position = UDim2.new(0.5, 0, 1, -28); bar.Size = UDim2.fromOffset(0, 6); bar.BackgroundColor3 = WHITE; bar.BorderSizePixel = 0; bar.Parent = back
	do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = bar end
	self.bar = bar
	local skip = Instance.new("TextButton"); skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -24, 1, -44); skip.Size = UDim2.fromOffset(150, 44); skip.BackgroundTransparency = 1; skip.TextXAlignment = Enum.TextXAlignment.Right
	skip.Font = FONT; skip.TextSize = 20; skip.TextColor3 = WHITE; skip.Visible = false; skip.Parent = back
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

	self.cube = self:_piece(V(3.2, 3.2, 3.2), CFrame.identity, ICE)
	self:_rings()
	self:_chunks()
	gui.Parent = player:WaitForChild("PlayerGui")
	self.frame = RunService.RenderStepped:Connect(function(dt) self:_step(dt) end)
	return self
end

---------------------------------------------------------------- детали
function LoadScene._piece(self: any, size: Vector3, off: CFrame, color: Color3, joint: string?, shape: Enum.PartType?): Piece
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.Material = Enum.Material.SmoothPlastic; p.Color = color; p.Size = size
	if shape then p.Shape = shape end
	p.CFrame = CFrame.new(0, 0, 500)
	p.Parent = self.view
	return { p = p, size = size, off = off, joint = joint, k = 0, v = 0, born = math.huge, src = Vector3.zero, spin = around(3), still = false }
end
function LoadScene._figure(self: any, accent: Color3): {Piece}
	local CYL, BALL, UP = Enum.PartType.Cylinder, Enum.PartType.Ball, CFrame.Angles(0, 0, math.pi / 2)
	local out: {Piece} = {}
	local function add(size: Vector3, off: CFrame, color: Color3, joint: string?, shape: Enum.PartType?) table.insert(out, self:_piece(size, off, color, joint, shape)) end
	add(V(2, 2, 1), CFrame.identity, ICE)
	add(V(2.12, 0.5, 1.16), CFrame.new(0, 0.92, 0), accent) -- шарф
	add(V(0.5, 1.5, 0.24), CFrame.new(0, -0.7, 0), accent, "tail")
	add(V(1.5, 1.5, 1.5), CFrame.new(0, 0.6, 0), PALE, "head", BALL)
	add(V(1.16, 0.4, 0.4), CFrame.new(0, 0.62, -0.6), DEEP, "head") -- очки
	add(V(0.7, 1.46, 1.46), CFrame.new(0, 1.25, 0) * UP, accent, "head", CYL)
	add(V(0.34, 1.66, 1.66), CFrame.new(0, 0.96, 0) * UP, WHITE, "head", CYL)
	add(V(0.62, 0.62, 0.62), CFrame.new(0, 1.8, 0), WHITE, "head", BALL)
	for _, s in { "R", "L" } do
		add(V(0.94, 1.7, 0.94), CFrame.new(0, -0.6, 0), ICE, "arm" .. s)
		add(V(1.02, 0.56, 1.02), CFrame.new(0, -1.7, 0), accent, "arm" .. s)
		add(V(0.96, 1.7, 0.96), CFrame.new(0, -0.85, 0), DEEP, "leg" .. s)
		add(V(1.04, 0.56, 1.3), CFrame.new(0, -1.95, -0.14), PALE, "leg" .. s)
	end
	return out
end
-- сани собираются из кусков, которые прилетают со всех сторон
function LoadScene._sled(self: any, src: Vector3?)
	if #self.pieces > 0 then return end
	local now = os.clock()
	local function add(x: number, y: number, z: number, px: number, py: number, pz: number, color: Color3, tilt: number?)
		local q = self:_piece(V(x, y, z), CFrame.new(px, py, pz) * CFrame.Angles(math.rad(tilt or 0), 0, 0), color)
		q.src = src or around(18)
		q.born = now + (if src then 0 else #self.pieces * 0.045)
		table.insert(self.pieces, q)
	end
	for _, s in { -1, 1 } do
		add(0.4, 0.4, 9.6, 1.75 * s, -1.6, 0.3, DEEP)
		add(0.4, 0.4, 1.7, 1.75 * s, -1.24, -5.1, DEEP, 28)
		add(0.4, 0.4, 1.3, 1.75 * s, -0.42, -6.05, DEEP, 66)
		for _, z in { -3, 3 } do add(0.34, 1.3, 0.34, 1.75 * s, -0.9, z, DEEP) end
	end
	add(4.4, 0.5, 9.2, 0, 0, 0, ICE)
	add(4.4, 0.45, 1.9, 0, 0.42, -5.2, ICE, 32)
	add(4.4, 0.45, 1.6, 0, 1.4, -6.2, ICE, 66)
	for _, s in { -1, 1 } do add(0.4, 0.7, 9.2, 2.1 * s, 0.6, 0, PALE) end
	add(4.4, 2.3, 0.45, 0, 1.2, 4.7, PALE, -12)
	-- фонарь на дальнем от зрителя борту: лица не закрывает
	add(0.28, 1.5, 0.28, -1.9, 1.5, -4.6, DEEP)
	add(0.8, 1, 0.8, -1.9, 2.6, -4.6, LAMP)
	add(1, 0.24, 1, -1.9, 3.2, -4.6, DEEP)
end
-- кольца-снежинки, которые расходятся за полярником
function LoadScene._rings(self: any)
	self.rings = {}
	for i = 1, 3 do
		local bars: {BasePart} = {}
		for _ = 1, 24 do
			local p = Instance.new("Part"); p.Anchored = true; p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(120, 178, 245); p.Transparency = 1; p.CFrame = CFrame.new(0, 0, 500); p.Parent = self.view
			table.insert(bars, p)
		end
		self.rings[i] = { bars = bars, phase = (i - 1) / 3, turn = i * 0.5 }
	end
end
function LoadScene._chunks(self: any)
	self.chunks, self.lines = {}, {}
	for i = 1, 5 do
		local s = rng:NextNumber(0.55, 1.1)
		self.chunks[i] = { q = self:_piece(V(s, s, s), CFrame.identity, if i % 2 == 0 then PALE else ICE), a = i * 1.26, r = rng:NextNumber(4.6, 6.4), w = rng:NextNumber(0.5, 1.2) }
	end
	for i = 1, 12 do
		local q = self:_piece(V(0.09, 0.09, 4), CFrame.identity, PALE)
		self.lines[i] = { p = q.p, x = rng:NextNumber(-9, 9), y = rng:NextNumber(-5, 6), z = rng:NextNumber(-20, 20) }
	end
end

---------------------------------------------------------------- кто едет
-- list: {name, ready}; порядок — места в санях. Для входа в игру — один игрок без подписи
function LoadScene.people(self: any, list: {{name: string, ready: boolean}})
	for i, w in list do
		local r = self.riders[i]
		if not r then
			local tag = Instance.new("TextLabel"); tag.BackgroundTransparency = 1; tag.AnchorPoint = Vector2.new(0.5, 1); tag.Size = UDim2.fromOffset(200, 24); tag.Font = FONT; tag.TextSize = 18; tag.TextColor3 = DEEP; tag.TextTransparency = 1; tag.Text = ""; tag.Parent = self.back
			local joints: {[string]: Spring} = {}
			for id in JOINT do joints[id] = { x = Vector3.zero, v = Vector3.zero, goal = Vector3.zero } end
			local cube = self:_piece(V(2.1, 2.1, 2.1), CFrame.new(0, 0.1, 0), PALE)
			cube.born = os.clock() + (i - 1) * 0.12
			r = { name = "", ready = false, cube = cube, body = {}, joints = joints, tag = tag, born = 0 }
			self.riders[i] = r
		end
		r.name = w.name
		if w.ready and not r.ready then
			r.ready = true
			r.body = self:_figure(ACCENT[(i - 1) % #ACCENT + 1])
			r.born = 0 -- ждёт, пока сцена дойдёт до рождения
		end
	end
	for i = #self.riders, #list + 1, -1 do -- кто-то вышел
		local r = self.riders[i]
		r.cube.p:Destroy(); r.tag:Destroy()
		for _, q in r.body do q.p:Destroy() end
		self.riders[i] = nil
	end
end

function LoadScene.set(self: any, k: number) self.goal = math.max(self.goal, k) end
function LoadScene.say(self: any, word: string) self.word = word end
function LoadScene.tip(self: any, line: string) self.note.Text = line end
-- полоса дошла до конца, и сцену успели увидеть
function LoadScene.full(self: any): boolean return self.goal >= 1 and self.shown > 0.985 and self.ride > 0.8 end

---------------------------------------------------------------- кадр
local function fly(q: Piece, cf: CFrame, now: number, dt: number)
	if now < q.born then return end
	if not q.still then
		for _ = 1, 2 do
			q.v += ((1 - q.k) * 150 - q.v * 13) * dt / 2
			q.k += q.v * dt / 2
		end
		if math.abs(1 - q.k) < 0.001 and math.abs(q.v) < 0.01 then q.k = 1; q.still = true end
		q.p.Size = q.size * math.max(0.04, q.k)
	end
	local miss = 1 - q.k
	if miss ~= 0 then
		local s = q.spin * miss
		cf = CFrame.new((q.src - cf.Position) * miss) * cf * CFrame.Angles(s.X, s.Y, s.Z)
	end
	q.p.CFrame = cf
end
local function seatOf(i: number, n: number): CFrame
	if n <= 4 then return CFrame.new(0, 1.75, (i - (n + 1) / 2) * 2.15 + 0.5) end
	local rows = math.ceil(n / 2)
	return CFrame.new(if i % 2 == 1 then -1.08 else 1.08, 1.75, (math.ceil(i / 2) - (rows + 1) / 2) * 2.15 + 0.5)
end
local function ease(t: number): number t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end

function LoadScene._step(self: any, dt: number)
	local now = os.clock()
	local t = now - self.at
	dt = math.min(dt, 1 / 20)
	local born = t - BIRTH -- меньше нуля — ещё кубик
	local track = self.mode == "track"

	---- полоса и слова
	if born > 0 then self.shown += math.clamp((self.goal - self.shown) * (1 - math.exp(-dt * 6)), 0, dt * (if track then 0.45 else 0.3)) end
	if self.goal >= 1 and self.goal - self.shown < 0.01 then self.shown = 1 end
	self.bright = ease(born / 0.3)
	local b = self.bright
	local show = ease((born - 0.15) / 0.4) * (if self.out then 1 - ease((now - self.out) / 0.25) else 1)
	self.back.BackgroundColor3 = NIGHT:Lerp(SNOW, b)
	self.foot.BackgroundTransparency = 1 - show
	self.bar.Size = UDim2.new(self.shown * 0.86, 0, 0, 6)
	self.bar.BackgroundTransparency = 1 - show
	self.head.Text = self.word .. string.rep(".", math.floor(t * 2.5) % 4)
	self.head.TextTransparency, self.note.TextTransparency, self.title.TextTransparency = 1 - show, 1 - show, 1 - show
	self.skip.Visible = t > SKIP and self.out == nil

	---- свет и снег
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local pulse = 0.5 + 0.5 * math.sin(t * 3)
	for i, g in self.glow do
		local r = vp.Y * (0.26 + i * 0.0375) * (1 + pulse * 0.05 + math.max(0, b) * 0.6)
		g.Size = UDim2.fromOffset(r, r)
		g.BackgroundColor3 = Color3.fromRGB(120, 170, 235):Lerp(WHITE, b)
		g.BackgroundTransparency = 1 - (0.017 + 0.025 * b) * ease(t / 0.4)
	end
	local tint = WHITE:Lerp(Color3.fromRGB(164, 194, 230), b)
	for _, q in self.flakes do
		q.y += q.v * dt * (1 + self.ride * 2); q.w += dt
		q.x += self.ride * dt * (0.5 + q.v * 6)
		if q.y > 1.02 then q.y = -0.02; q.x = math.random() end
		if q.x > 1.02 then q.x = -0.02; q.y = math.random() end
		q.f.Position = UDim2.fromScale(q.x + math.sin(q.w) * 0.008, q.y)
		q.f.BackgroundColor3 = tint
	end

	---- кубик
	local center = Vector3.zero
	local cube = self.cube
	if cube.p.Parent then
		if born < 0 then
			local rush = ease((t - BIRTH + 0.55) / 0.55) -- перед рождением сжимается и дрожит
			local s = (if track then 1 else ease(t / 0.25)) * (1 - rush * 0.18 + (if rush > 0 then math.sin(t * 60) * 0.03 * rush else 0))
			cube.p.Size = cube.size * math.max(0.02, s)
			local a = t * 1.5 + rush * rush * 4
			cube.p.CFrame = CFrame.Angles(0.5 + a * 0.6, a, 0.2) + V(math.sin(t * 47), math.cos(t * 53), 0) * 0.06 * rush
		else
			cube.p.Parent = nil
			for _, q in self.chunks do q.q.born = now end
			if track then self:_sled(center) end
		end
	end
	if born < 0 then return end

	---- сани и полярники
	if not track and self.shown > 0.34 then self:_sled() end
	local n = #self.riders
	-- едем, даже если кто-то так и не загрузился: иначе экран висел бы из-за него у всех
	local going = if track then self.goal >= 1 and self.shown > 0.8 else self.shown > 0.66
	self.ride += ((if going then 1 else 0) - self.ride) * (1 - math.exp(-dt * 3.2))
	self.lift += ((if track or self.shown > 0.4 then 1 else 0) - self.lift) * (1 - math.exp(-dt * 5))
	local ride, lift = self.ride, self.lift
	local leave = if self.out then ((now - self.out) / 0.5) ^ 2 else 0
	-- сани повёрнуты к зрителю боком и передом; группу видно сбоку, чтобы никто никого не закрывал
	local yaw = math.rad((if track then 244 else 224) + math.sin(t * 0.7) * 6)
	local face = CFrame.new(0, -1.5 + math.sin(t * 1.7) * 0.25 * (1 - ride) + math.sin(t * 17) * 0.07 * ride, 0)
		* CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-6) * ride + math.sin(t * 11) * 0.02 * ride, 0, math.sin(t * 2.1) * 0.05)
	face *= CFrame.new(0, 0, -leave * 26)
	for _, q in self.pieces do fly(q, face * q.off, now, dt) end

	for i, r in self.riders do
		local seat = face * seatOf(i, n)
		-- парит в пустоте лицом к зрителю и покачивается
		local float = CFrame.new(math.sin(t * 0.9) * 0.3, 0.3 + math.sin(t * 1.8) * 0.3, 0) * CFrame.Angles(math.rad(-14), math.rad(180 + math.sin(t * 1.1) * 24), math.sin(t * 1.4) * 0.14)
		local root = float:Lerp(seat, ease(lift)) + V(0, math.sin(ease(lift) * math.pi) * 2, 0)
		if not r.ready then
			fly(r.cube, root * CFrame.Angles(0, math.sin(t * 2 + i) * 0.25, 0) * r.cube.off, now, dt)
		elseif r.born == 0 then
			r.born = now
			r.cube.p.CFrame = CFrame.new(0, 0, 500)
			for _, q in r.body do q.born = now; q.src = if track then root.Position else center end
			for id in JOINT do r.joints[id].x = around(60) end
		end
		if r.born > 0 then
			local pose = if lift > 0.5 then (if ride > 0.4 and (i == 1 or (now + i) % 2.4 < 1.2) then RIDE else SIT) elseif self.shown > 0.2 then JOY else STAR
			local at: {[string]: CFrame} = {}
			for id, base in JOINT do
				local s = r.joints[id]
				s.goal = (pose :: any)[id]
				if id == "armR" and pose == RIDE then s.goal += V(0, 0, math.sin(now * 9 + i) * 22) end -- машет
				if id == "tail" then s.goal += V(math.sin(now * 8 + i) * (8 + ride * 14), 0, math.sin(now * 5 + i) * 10) end
				if id == "head" then s.goal += V(0, math.sin(now * 1.3 + i) * 14, math.sin(now * 2.2 + i) * 5) end
				for _ = 1, 2 do
					s.v += ((s.goal - s.x) * 120 - s.v * 11) * dt / 2
					s.x += s.v * dt / 2
				end
				at[id] = root * base * CFrame.Angles(math.rad(s.x.X), math.rad(s.x.Y), math.rad(s.x.Z))
			end
			for _, q in r.body do fly(q, (if q.joint then at[q.joint] else root) * q.off, now, dt) end
		end
		-- имя над головой
		if track and r.name ~= "" then
			local eye = self.cam.CFrame:PointToObjectSpace((root * CFrame.new(0, 3.7, 0)).Position)
			local f = vp.Y / 2 / math.tan(math.rad(FOV / 2))
			if eye.Z < -1 then r.tag.Position = UDim2.new(0.5, eye.X * f / -eye.Z, 0.5, -eye.Y * f / -eye.Z - (i % 2) * 22) end
			r.tag.Text = r.name
			r.tag.TextTransparency = 1 - show * (if r.ready then 1 else 0.45)
		else
			r.tag.TextTransparency = 1
		end
	end

	---- льдинки, кольца, ветер
	for _, c in self.chunks do
		c.a += dt * c.w * 0.5
		fly(c.q, CFrame.new(math.cos(c.a) * c.r * (1.1 + lift * 0.5), math.sin(c.a) * c.r * 0.72, math.sin(c.a * 2) * 2 - 1) * CFrame.Angles(now * c.w, now * c.w * 0.7, 0), now, dt)
	end
	for _, r in self.rings do
		r.phase += dt * 0.3
		if r.phase > 1 then r.phase -= 1; r.turn = rng:NextNumber(0, 6) end
		r.turn += dt * 0.25
		local size = 2.5 + r.phase * 17
		local wide = 0.3 + r.phase * 0.45
		local clear = 1 - (1 - r.phase) * 0.42 * b
		local plane = CFrame.new(0, 0, -8) * CFrame.Angles(0, 0, r.turn)
		for k = 1, 6 do
			local a = k * math.pi / 3
			local spoke = plane * CFrame.Angles(0, 0, a)
			local side, arm, left, right = r.bars[k], r.bars[k + 6], r.bars[k + 12], r.bars[k + 18]
			side.Size = V(size + wide * 0.5, wide, 0.1); side.CFrame = spoke * CFrame.new(0, size * 0.866, 0)
			-- луч к углу и две веточки, как у снежинки
			local ray = spoke * CFrame.Angles(0, 0, math.pi / 6)
			arm.Size = V(wide, size * 0.42, 0.1); arm.CFrame = ray * CFrame.new(0, size * 0.75, 0)
			left.Size = V(wide, size * 0.22, 0.1); left.CFrame = ray * CFrame.new(0, size * 0.62, 0) * CFrame.Angles(0, 0, math.rad(50)) * CFrame.new(0, size * 0.11, 0)
			right.Size = left.Size; right.CFrame = ray * CFrame.new(0, size * 0.62, 0) * CFrame.Angles(0, 0, math.rad(-50)) * CFrame.new(0, size * 0.11, 0)
			side.Transparency, arm.Transparency, left.Transparency, right.Transparency = clear, clear, clear, clear
		end
	end
	for _, l in self.lines do
		l.z += dt * 46
		if l.z > 22 then l.z = -24; l.x = rng:NextNumber(-9, 9); l.y = rng:NextNumber(-5, 6) end
		l.p.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.new(l.x, l.y, l.z)
		l.p.Transparency = if l.p.Position.Z > 9 then 1 else 1 - ride * 0.55 -- у самой камеры палка во весь экран не нужна
	end

	---- камера: толчок при рождении, потом отъезжает, чтобы сани влезли
	local kick = math.exp(-born * 7)
	local far = FAR - 3.5 * math.exp(-born * 2.2) + lift * 3.5
	self.cam.CFrame = CFrame.new(math.sin(t * 71) * 0.35 * kick, 0.6 * lift + math.cos(t * 63) * 0.35 * kick, far) * CFrame.Angles(0, 0, math.sin(t * 57) * 0.03 * kick)
end

---------------------------------------------------------------- конец: сани уносятся, снег расходится от середины к углам
function LoadScene.finish(self: any)
	if self.closed then return end
	self.closed = true
	self.out = os.clock()
	self.back.Active = false
	self.shut:Destroy()
	self.keys:Disconnect()
	if os.clock() - self.at > BIRTH then task.wait(0.42) end
	self.frame:Disconnect()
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
