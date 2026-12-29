--!strict
-- GUI-1: общий набор цветов и элементов интерфейса под TZ_GUI.
-- Новые окна строятся на этом модуле; старые экраны не переписываются.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Config = require(script.Parent:WaitForChild("Config"))

local Ui = {}

Ui.Font = Enum.Font.FredokaOne -- мягкий жирный, как в компьютерных играх; русских букв в нём нет

local C = {
	Dark = Color3.fromRGB(16, 20, 28),
	Blue = Color3.fromRGB(52, 64, 84), -- обычная кнопка: спокойная, выделяется только выбранное
	Green = Color3.fromRGB(64, 158, 96),
	Orange = Color3.fromRGB(232, 150, 40),
	Red = Color3.fromRGB(196, 64, 60),
	Gold = Color3.fromRGB(255, 200, 70),
	Grey = Color3.fromRGB(186, 197, 212),
	White = Color3.new(1, 1, 1),
	Row = Color3.fromRGB(40, 48, 62),
}
Ui.Colors = C

local function corner(inst: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	return c
end

-- открыто ли окно: признак ставит ViewCamera раз в 0,15 с, можно спрашивать каждый кадр
function Ui.isMenuOpen(): boolean
	local p = Players.LocalPlayer
	return p ~= nil and p:GetAttribute("MenuOpen") == true
end

-- окна (атрибут Menu) лежат прямо в ScreenGui
function Ui.closeAll()
	local p = Players.LocalPlayer
	local gui = p and p:FindFirstChildOfClass("PlayerGui")
	if not gui then return end
	for _, screen in gui:GetChildren() do
		for _, w in screen:GetChildren() do
			if w:IsA("GuiObject") and w:GetAttribute("Menu") == true then w.Visible = false end
		end
	end
end

function Ui.openWindow(gui: ScreenGui, win: GuiObject)
	if win.Parent ~= gui then win.Parent = gui end
	Ui.closeAll() -- окно в один момент одно, на каком бы экране ни лежало
	win.Visible = true
end

-- масштаб игровых надписей. На телефоне не мельче 0.8: сами надписи маленькие, иначе их не прочесть
local HUD_MIN = 0.8
function Ui.hudScale(): number
	local camera = Workspace.CurrentCamera
	local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 1280, vp.Y / 720), HUD_MIN, 1.2)
end

-- hud: игровой экран (масштаб как у Ui.hudScale), а не окно
function Ui.autoScale(gui: ScreenGui, hud: boolean?): UIScale
	local existing = gui:FindFirstChild("AutoScale")
	local scale = if existing and existing:IsA("UIScale") then existing else Instance.new("UIScale")
	scale.Name = "AutoScale"
	scale.Parent = gui
	local camera = Workspace.CurrentCamera
	local function fit()
		if not camera then return end
		local vp = camera.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), if hud then HUD_MIN else 0.6, 1.2)
	end
	fit()
	if camera and not gui:GetAttribute("AutoScaleBound") then
		gui:SetAttribute("AutoScaleBound", true)
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	return scale
end

function Ui.label(parent: Instance, text: string, size: number?, props: {[string]: any}?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Ui.Font
	l.TextSize = size or 20
	l.TextColor3 = C.White
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	l.Parent = parent
	return l
end

---------------------------------------------------------------- рисованный вид
-- Та же краска, что на экране загрузки: значки, шкалы, клавиши, пятно под окном. Прежний вид цел и лежит рядом:
-- Config.PaintedUi = false вернёт его всем, плитка «Painted UI» в админке переключает только у себя, на ходу.
-- Листы рисуют blender/ui_paint.py (клетки те же, что у прежних) и blender/ui_strokes.py (мазки).
local SHEET, MINIS = "rbxassetid://104430255315907", "rbxassetid://85688180227312"
local STROKES = "rbxassetid://70593002122038"
local PAINTED = { [SHEET] = "rbxassetid://128157363539664", [MINIS] = "rbxassetid://129371043364429" }
local PIECE = {
	Bar = Rect.new(8, 4, 1016, 82), Line = Rect.new(8, 88, 1016, 138), Wash = Rect.new(4, 146, 672, 624),
	Key = Rect.new(690, 150, 850, 310), LMB = Rect.new(710, 320, 830, 480), RMB = Rect.new(875, 320, 995, 480),
}
local me = Players.LocalPlayer
local common = (Config :: any).PaintedUi == true
local painted = common
local skinOne: (Instance) -> ()
local settle: () -> () -- доводит начатые проявления до конца

-- значки, которые поставил сервер (таблички в мире, роль над головой), нарисованы как у всех. Выбрал другое — меняем у себя
local WORLD = "UiIcon"
local following = false
local function follow()
	local function fit(img: Instance)
		if not img:IsA("ImageLabel") then return end
		for old, new in PAINTED do
			if img.Image == (if painted then old else new) then img.Image = if painted then new else old end
		end
	end
	local function take(img: Instance)
		fit(img)
		if img:IsA("ImageLabel") then img:GetPropertyChangedSignal("Image"):Connect(function() fit(img) end) end
	end
	for _, img in CollectionService:GetTagged(WORLD) do
		if following then fit(img) else take(img) end
	end
	if following then return end
	following = true
	CollectionService:GetInstanceAddedSignal(WORLD):Connect(take)
end
if me then
	-- выбор из админки едет с игроком между лобби и трассой
	local ok, was = pcall(function() return TeleportService:GetTeleportSetting("PaintUi") end)
	if ok and type(was) == "boolean" then painted = was end
	me:SetAttribute("PaintUi", painted)
	if painted ~= common then follow() end
	if painted then
		task.spawn(function()
			local list = { STROKES }
			for _, id in PAINTED do table.insert(list, id) end
			pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
		end)
	end
end
function Ui.painted(): boolean return painted end

-- f(true) рисует, f(false) возвращает прежний вид. Зовётся сразу и при каждом переключении, пока o не уничтожен
local looks: {[Instance]: (on: boolean) -> ()} = {}
function Ui.onPaint(o: Instance, f: (on: boolean) -> ())
	looks[o] = f
	o.Destroying:Once(function() looks[o] = nil end)
	f(painted)
end
function Ui.setPainted(on: boolean)
	if on == painted or not me then return end
	settle()
	painted = on
	follow()
	me:SetAttribute("PaintUi", on)
	pcall(function() TeleportService:SetTeleportSetting("PaintUi", on) end)
	local swap = {}
	for old, new in PAINTED do swap[if on then old else new] = if on then new else old end
	local gui = me:FindFirstChildOfClass("PlayerGui")
	for _, d in if gui then gui:GetDescendants() else {} do
		if d:IsA("ImageLabel") and swap[d.Image] then d.Image = swap[d.Image] end
	end
	for _, f in table.clone(looks) do task.spawn(f, on) end
end

-- кусок листа мазков: Bar, Line, Wash — белые, их красит ImageColor3; Key, LMB, RMB — готовые
function Ui.brush(parent: Instance, piece: string, props: {[string]: any}?): ImageLabel
	local r = (PIECE :: any)[piece] :: Rect
	local i = Instance.new("ImageLabel")
	i.Name = "Paint"; i.BackgroundTransparency = 1; i.Image = STROKES
	i.ImageRectOffset = r.Min; i.ImageRectSize = Vector2.new(r.Width, r.Height)
	i:SetAttribute("Skinned", true)
	if props then
		for k, v in props do (i :: any)[k] = v end
	end
	i.Parent = parent
	return i
end

-- полоска мазком. Размером и цветом по-прежнему управляют back и fill, их самих не видно. Красится в конце кадра, когда
-- свойства уже расставлены. Возвращает функцию прозрачности для тех, кто гасит полоску сам: true — погасила она
local late: {[Instance]: () -> ()} = {}
function Ui.paintBar(back: Frame, fill: Frame): (alpha: number) -> boolean
	local under: ImageLabel, over: ImageLabel
	local ready = false
	local function sync()
		if not ready or not painted then return end
		local k = math.clamp(fill.Size.X.Scale, 0, 1)
		over.Visible = k > 0.005
		over.Size = UDim2.new(k, 4 * k, 0, under.Size.Y.Offset)
		over.ImageRectSize = Vector2.new(math.max(1, math.round(PIECE.Bar.Width * k)), PIECE.Bar.Height)
		over.ImageColor3 = fill.BackgroundColor3
	end
	local function make()
		if not late[back] then return end
		late[back] = nil
		if not back.Parent then return end
		skinOne(back); skinOne(fill) -- общий стиль красит только видимое: пусть успеет раньше
		local baseB, baseF = back.BackgroundTransparency, fill.BackgroundTransparency
		local h = math.round(back.Size.Y.Offset * 1.6 + 6)
		under = Ui.brush(back, "Bar", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 4, 0, h),
			ImageColor3 = Color3.fromRGB(44, 56, 84), ImageTransparency = 0.38, ZIndex = back.ZIndex, Visible = false })
		over = Ui.brush(back, "Bar", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -2, 0.5, 0), ZIndex = back.ZIndex, Visible = false })
		Ui.onPaint(back, function(on)
			if on == ready then return end
			back.BackgroundTransparency = if on then 1 else baseB
			fill.BackgroundTransparency = if on then 1 else baseF
			ready = on
			under.Visible = on; over.Visible = on
			sync()
		end)
		fill:GetPropertyChangedSignal("Size"):Connect(sync)
		fill:GetPropertyChangedSignal("BackgroundColor3"):Connect(sync)
	end
	late[back] = make
	task.defer(make)
	return function(alpha: number): boolean
		if not ready then return false end
		under.ImageTransparency = 1 - 0.62 * (1 - alpha)
		over.ImageTransparency = alpha
		return true
	end
end

---------------------------------------------------------------- иконки
-- Лист по 10 в ряд, клетка 96 px: assets/icons/signs.png, порядок как в assets/icons/signs.py (SIGNS).
-- В Config и сообщениях сервера иконка записана эмодзи, на экране вместо него картинка. Один знак — одно значение.
-- Прежние листы (8 в ряд, клетка 128): 91459944783926 и 135943477282776.
local CELL, COLS = 96, 10
local ICON: {[string]: number} = {}
for i, e in {
	"⚙", "❄", "🔥", "☀", "🧊", "⛽", "🔋", "📦", "🌬", "✨",
	"⚡", "🌙", "⚠", "🌋", "🐺", "🦌", "🦣", "☠", "🌲", "🍄",
	"🛷", "🎿", "🪑", "❌", "💥", "🛡", "🔗", "🔧", "🚜", "🚀",
	"📯", "🔊", "🍲", "☕", "🧃", "🐟", "🔫", "🧨", "🪓", "⛏",
	"🥄", "🕯", "🪵", "🪨", "🔮", "🔓", "🗝", "🔭", "🎁", "✓",
	"★", "🎒", "🥾", "🤸", "🚁", "♨", "🛩", "⛵", "🎡", "🥤",
	"⛸", "🦔", "⛓", "🛟", "🍩", "🧲", "🍬", "🦷", "⛺", "💡",
	"♜", "🏚", "💎", "🪂", "✈", "⚓", "🔔", "👑", "🔨", "🔒",
	"🕰", "🎛",
} do ICON[e] = i - 1 end

local function setIcon(img: ImageLabel, emoji: string)
	local n = ICON[(emoji:gsub("\u{FE0F}", ""))]
	img.Image = if not n then "" elseif painted then PAINTED[SHEET] else SHEET
	if n and not me then img:AddTag(WORLD) end
	if n then img.ImageRectOffset = Vector2.new(n % COLS * CELL, n // COLS * CELL)
	elseif emoji ~= "" and RunService:IsStudio() then warn("Ui: нет знака для " .. emoji) end
end

Ui.setIcon = setIcon
function Ui.icon(parent: Instance, emoji: string, props: {[string]: any}?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.ImageRectSize = Vector2.new(CELL, CELL)
	setIcon(img, emoji)
	if props then
		for k, v in props do (img :: any)[k] = v end
	end
	img.Parent = parent
	return img
end

-- Миниатюры: снимки рисованных моделей, для мест от 42 px. Лист 1024, клетка 128, 8 в ряд:
-- assets/icons/minis.png, порядок как в blender/icon_render.py (SHOTS)
local MINI: {[string]: number} = {}
for i, id in {
	"Lanterns", "WolfGuard", "Canopy", "Plow", "Stove", "Trailer", "Food", "CanStew",
	"Bread", "Fish", "Chocolate", "Apple", "Beans", "CanFish", "CanPeach", "CanPeas",
	"Honey", "Sausages", "Watermelon", "Cocoa", "Coffee", "ColdWater", "Tea", "Canteen",
	"IcePop", "EnergyBar", "Meat", "Axe", "Pickaxe", "Torch", "Firewood", "FuelCan",
	"Battery", "FlareGun", "Pistol", "Revolver", "LeverRifle", "Rifle", "Shotgun", "Marksman",
	"SMG", "Crossbow", "Ammo", "Dynamite", "Shovel", "CottonCandy", "FizzBottle", "SweetCupcake",
	"HotChoco", "GumBomb", "HeartCore", "GingerMan", "Donut", "GumBlaster", "StickyGum", "Stone",
	"Planks",
} do MINI[id] = i - 1 end

-- id: ключ детали или предмета из Config. Нет миниатюры — ставится знак emoji
function Ui.mini(parent: Instance, id: string, emoji: string, props: {[string]: any}?): ImageLabel
	local img = Ui.icon(parent, emoji, props)
	local n = MINI[id]
	if n then
		img.Image = if painted then PAINTED[MINIS] else MINIS
		img.ImageRectSize = Vector2.new(128, 128)
		img.ImageRectOffset = Vector2.new(n % 8 * 128, n // 8 * 128)
	end
	return img
end

-- первая иконка из текста и сам текст без иконок
function Ui.split(text: string): (string?, string)
	if not text:find("[\xE2\xF0]") then return nil, text end
	local icon: string? = nil
	local out = {}
	local skip = false
	for _, cp in utf8.codes(text) do
		local ch = utf8.char(cp)
		if ICON[ch] then
			icon = icon or ch
			skip = true
		elseif cp ~= 0xFE0F then
			if skip and ch:find("^[!?.,:;]") and out[#out] == " " then table.remove(out) end -- «have enough ⚙!»
			if not (skip and ch == " ") then table.insert(out, ch) end
			skip = false
		end
	end
	if not icon then return nil, text end
	return icon, (table.concat(out):gsub("%s+$", ""))
end

local function layoutIcon(obj: any, img: ImageLabel, pad: UIPadding)
	local size = math.round(obj.TextSize * 1.3)
	local gap = math.round(obj.TextSize * 0.35)
	pad.PaddingLeft = UDim.new(0, size + gap)
	local w = TextService:GetTextSize(obj.Text, obj.TextSize, obj.Font, Vector2.new(10000, 10000)).X
	if obj.AbsoluteSize.X > 0 then
		local k = 1
		local at: Instance? = obj
		while at and at:IsA("GuiObject") or at and at:IsA("LayerCollector") do
			local s = (at :: Instance):FindFirstChildOfClass("UIScale")
			if s then k *= s.Scale end
			at = (at :: Instance).Parent
		end
		w = math.min(w, obj.AbsoluteSize.X / math.max(k, 0.01) - size - gap)
	end
	img.Size = UDim2.fromOffset(size, size)
	img.Position = if obj.TextXAlignment == Enum.TextXAlignment.Left then UDim2.new(0, -size - gap, 0.5, 0)
		elseif obj.TextXAlignment == Enum.TextXAlignment.Right then UDim2.new(1, -w - size - gap, 0.5, 0)
		else UDim2.new(0.5, -w / 2 - size - gap, 0.5, 0)
end

-- Тексты называют клавиши, а сервер шлёт одну строку всем: на телефоне меняем клавишу на кнопку с экрана.
-- Новый текст с клавишей — добавить сюда. Порядок важен: длинное раньше короткого
local TOUCH = {
	{ "or press F to sit and", "or tap SIT and" },
	{ "Press F at the sled", "Tap SIT at the sled" },
	{ "press F to sit, then W", "tap SIT, then push the stick forward" },
	{ "press F to sit", "tap SIT" },
	{ "press W to", "push the stick forward to" },
	{ "Hold W: they pull", "Push the stick forward: they pull" },
	{ "while you hold W", "while you push the stick forward" },
	{ "Hold H at each one", "Hold the round button at each one" },
	{ "Hold E next to them", "Hold the round button next to them" },
	{ "hold T at the hitch", "hold the round button at the hitch" },
	{ "Aim at one and hold E", "Aim at one and hold the round button" },
	{ "click to hit it", "tap the round button to hit it" },
	{ "with Ctrl", "with HOP" },
	{ "hold Shift to boost", "hold BOOST" },
	{ "Hold Shift:", "Hold BOOST:" },
	{ "Shift:", "BOOST:" },
	{ "Right mouse: spit them as lava bombs", "SPIT throws them as lava bombs" },
	{ "right mouse to spit", "SPIT to throw them" },
	{ "Get in with F, run with W: no fuel. Shift swaps", "Tap SIT at the wheel, hold RUN: no fuel. WHEEL swaps" },
	{ "F at the wheel, then W to run", "SIT at the wheel, then hold RUN" },
	{ "Driver: Shift for", "Driver: BOOST for" },
	{ "hold right mouse to shoot", "tap FIRE to shoot" },
	{ "Riders: hold right mouse", "Riders: tap FIRE" },
}
function Ui.forTouch(text: string): string
	if game:GetService("UserInputService").PreferredInput ~= Enum.PreferredInput.Touch then return text end
	for _, v in TOUCH do
		local a, b = text:find(v[1], 1, true)
		if a and b then text = text:sub(1, a - 1) .. v[2] .. text:sub(b + 1) end
	end
	return text
end

-- текст с иконкой: эмодзи из набора заменяется картинкой слева от строки. Вместо obj.Text = text
local shown: {[Instance]: string} = setmetatable({}, {__mode = "k"}) :: any
function Ui.setText(obj: TextLabel | TextButton, text: string): ImageLabel?
	local img = obj:FindFirstChild("Icon") :: ImageLabel?
	if shown[obj] == text then return img end
	shown[obj] = text
	local emoji, clean = Ui.split(text)
	obj.Text = clean
	local pad = obj:FindFirstChild("IconPad") :: UIPadding?
	if not emoji then
		if img then img.Visible = false end
		if pad then pad.PaddingLeft = UDim.new() end
		return nil
	end
	if not img or not pad then
		local p = Instance.new("UIPadding")
		p.Name = "IconPad"
		p.Parent = obj
		local im = Ui.icon(obj, emoji, {AnchorPoint = Vector2.new(0, 0.5), ZIndex = obj.ZIndex})
		-- шрифт догружается позже текста: ширина строки меняется
		obj:GetPropertyChangedSignal("TextBounds"):Connect(function()
			if im.Visible then layoutIcon(obj, im, p) end
		end)
		img, pad = im, p
	end
	local i = img :: ImageLabel
	setIcon(i, emoji)
	i.Visible = true
	layoutIcon(obj, i, pad :: UIPadding)
	return i
end

-- место под несколько надписей. Фона нет
function Ui.pill(parent: Instance, size: UDim2, pos: UDim2?, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.fromOffset(0, 0)
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

-- шкала: значок и тонкая полоска, без рамки и подписи. Место в стопке слева внизу — Ui.vitalAt
function Ui.meter(parent: Instance, emoji: string, color: Color3): (Frame, Frame)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0, 1)
	f.Size = UDim2.fromOffset(130, 18)
	local sign = Ui.icon(f, emoji)
	Ui.onPaint(sign, function(on) -- нарисованный знак мягче: ему нужно чуть больше места
		sign.Size = UDim2.fromOffset(if on then 24 else 18, if on then 24 else 18)
		sign.Position = UDim2.fromOffset(if on then -4 else 0, if on then -3 else 0)
	end)
	local back, fill = Ui.bar(f, {Size = UDim2.fromOffset(100, 5), Position = UDim2.fromOffset(25, 7)})
	back:SetAttribute("NoSkin", true)
	back.BackgroundColor3 = C.Dark
	back.BackgroundTransparency = 0.45
	fill.BackgroundColor3 = color
	Ui.soft(f)
	f.Parent = parent
	return f, fill
end

-- стопка слева внизу: 0 — нижняя строка (тепло), дальше вверх жара, наледь, значки деталей
function Ui.vitalAt(n: number): UDim2
	return UDim2.new(0, 16, 1, -14 - n * 23)
end

-- строка сверху по центру, под «North Pole»: погода, дорога, ожидание, таймер, сообщение забега. Все строки стоят
-- в одной стопке и не наезжают друг на друга, скрытая (Visible = false) места не занимает. order — чем меньше, тем выше
local topBox: Frame? = nil
function Ui.top(order: number): TextLabel
	local box = topBox
	if not box then
		local g = Instance.new("ScreenGui"); g.Name = "TopLine"; g.ResetOnSpawn = false; g.DisplayOrder = 3
		g:SetAttribute("NoSkin", true)
		Ui.autoScale(g, true)
		local b = Instance.new("Frame"); b.BackgroundTransparency = 1; b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, 0, 0, -24); b.Size = UDim2.new(1, 0, 0, 90); b.Parent = g
		local list = Instance.new("UIListLayout"); list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.SortOrder = Enum.SortOrder.LayoutOrder; list.Padding = UDim.new(0, 1); list.Parent = b
		topBox = b; box = b
		g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
	local l = Ui.label(box :: Frame, "", 15, { Name = "Line", Size = UDim2.new(1, -24, 0, 19), LayoutOrder = order, Visible = false, TextTruncate = Enum.TextTruncate.AtEnd })
	Ui.ink(l)
	Ui.soft(l)
	return l
end

function Ui.bar(parent: Instance, props: {[string]: any}?): (Frame, Frame)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	back.BorderSizePixel = 0
	back.Size = UDim2.fromOffset(180, 12)
	if props then
		for k, v in props do (back :: any)[k] = v end
	end
	corner(back, 999)
	back.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = C.Gold
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = back
	corner(fill, 999)
	Ui.paintBar(back, fill)
	return back, fill
end

function Ui.button(parent: Instance, text: string, color: Color3?, props: {[string]: any}?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = color or C.Blue
	b.TextColor3 = C.White
	b.Font = Ui.Font
	b.TextSize = 20
	b.Text = text
	b.Size = UDim2.fromOffset(220, 48)
	b.BorderSizePixel = 0
	corner(b, 8)
	if props then
		for k, v in props do (b :: any)[k] = v end
	end
	if b.Size.Y.Scale == 0 and b.Size.Y.Offset < 44 and game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch then
		b.Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset, 0, 44)
	end
	b.Parent = parent
	return b
end

function Ui.window(gui: ScreenGui, title: string, opts: {[string]: any}?): Frame
	local o = opts or {}
	local win = Instance.new("Frame")
	win.Name = o.Name or "Window"
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.Size = UDim2.fromOffset(o.Width or 420, o.Height or 360)
	win.BackgroundColor3 = C.Dark
	win.BackgroundTransparency = 0.08
	win.BorderSizePixel = 0
	win.Visible = false
	win:SetAttribute("Menu", true)
	corner(win, 12)
	win.Parent = gui

	Ui.label(win, title, 26, {
		Size = UDim2.new(1, 0, 0, 42),
		Position = UDim2.fromOffset(0, 10),
	})
	local close = Ui.button(win, "X", C.Red, {
		Name = "CloseButton",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		Size = UDim2.fromOffset(44, 44),
		TextSize = 20,
	})
	close.Activated:Connect(function()
		win.Visible = false
	end)
	return win
end

---------------------------------------------------------------- плавно показать и убрать
-- Прозрачность всего, что внутри, ведём сами. Если за это время код поменял её или место, продолжаем от нового значения.
-- В покое (показано или убрано) у элемента всегда его настоящие значения
type Piece = { o: any, p: string, base: number, last: number }
type Fade = { list: {Piece}, a: number, goal: number, slide: boolean, base: UDim2, last: UDim2 }
local fades: {[GuiObject]: Fade} = {}
local FADE_IN, FADE_OUT, SLIDE = 0.28, 0.2, 8
local function pieces(g: GuiObject): {Piece}
	local out: {Piece} = {}
	local function add(o: any, p: string) table.insert(out, { o = o, p = p, base = o[p], last = o[p] }) end
	local function take(o: Instance)
		if o:IsA("GuiObject") then
			if o.BackgroundTransparency < 1 then add(o, "BackgroundTransparency") end
			if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then add(o, "TextTransparency")
			elseif o:IsA("ImageLabel") or o:IsA("ImageButton") then add(o, "ImageTransparency") end
		elseif o:IsA("UIStroke") and o.Name ~= "SkinInk" then add(o, "Transparency") end -- тень текста гаснет вместе с ним
	end
	take(g)
	for _, d in g:GetDescendants() do take(d) end
	return out
end
local function paint(g: GuiObject, f: Fade)
	local e = 1 - (1 - f.a) ^ 2
	for _, it in f.list do
		local cur = it.o[it.p]
		if math.abs(cur - it.last) > 0.003 then it.base = cur end
		it.o[it.p] = 1 - (1 - it.base) * e
		it.last = it.o[it.p]
	end
	if f.slide then
		if g.Position ~= f.last then f.base = g.Position end
		g.Position = f.base + UDim2.fromOffset(0, math.round((1 - e) * SLIDE))
		f.last = g.Position
	end
end
local fading: RBXScriptConnection? = nil
local function step(dt: number)
	for g, f in fades do
		f.a = math.clamp(f.a + (if f.goal > f.a then dt / FADE_IN else -dt / FADE_OUT), 0, 1)
		local gone = g.Parent == nil or not g.Visible
		if not gone and f.a ~= f.goal then paint(g, f) continue end
		fades[g] = nil
		if f.goal == 0 then g.Visible = false end
		f.a = 1
		paint(g, f)
	end
	if not next(fades) and fading then fading:Disconnect(); fading = nil end
end
function settle()
	for g, f in table.clone(fades) do
		fades[g] = nil
		if f.goal == 0 then g.Visible = false end
		f.a = 1
		paint(g, f)
	end
end
local function start(g: GuiObject, from: number, goal: number, slide: boolean)
	-- показали в том же кадре, что и создали: сначала стиль, иначе он примет ещё не проявленную кнопку за кнопку без фона
	local up: {Instance} = {}
	local at = g.Parent
	while at and at:IsA("GuiObject") do table.insert(up, 1, at); at = at.Parent end
	for _, o in up do skinOne(o) end
	skinOne(g)
	for _, d in g:GetDescendants() do
		skinOne(d)
		if late[d] then late[d]() end
	end
	local f: Fade = { list = pieces(g), a = from, goal = goal, slide = slide, base = g.Position, last = g.Position }
	fades[g] = f
	paint(g, f)
	if not fading then fading = RunService.PreRender:Connect(step) end
end
-- показать или убрать. Вместо g.Visible = on; можно звать сколько угодно раз. slide = false — без сдвига снизу
function Ui.show(g: GuiObject, on: boolean, slide: boolean?)
	local f = fades[g]
	if f then
		f.goal = if on then 1 else 0
		return
	end
	if g.Visible == on then return end
	start(g, if on then 0 else 1, if on then 1 else 0, slide ~= false)
	g.Visible = true
end
-- код показывает элемент сам (Visible = true): появляется плавно, пропадает сразу
function Ui.soft(g: GuiObject)
	g:GetPropertyChangedSignal("Visible"):Connect(function()
		if g.Visible and not fades[g] then start(g, 0, 1, false) end
	end)
end
-- толчок: надпись на миг больше и мягко возвращается (пришли деньги, новая веха)
function Ui.pop(g: GuiObject, k: number?)
	local sc = g:FindFirstChild("Pop") :: UIScale?
	if not sc then
		local n = Instance.new("UIScale"); n.Name = "Pop"; n.Parent = g
		sc = n
	end
	(sc :: UIScale).Scale = k or 1.25
	TweenService:Create(sc :: UIScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
end

---------------------------------------------------------------- стиль: только текст
-- Общий вид для всех экранов, как в компьютерных играх: мягкий жирный шрифт с тонкой тенью и никаких плашек.
-- Кнопка — просто слово: под курсором чуть растёт и светлеет. Под окном мир размыт и притемнён. Экраны строятся как раньше,
-- а Ui.skin (его вызывает StarterPlayerScripts.UiSkin для каждого ScreenGui) доводит их до стиля: фон кнопки становится
-- цветом её слова, поэтому код по-прежнему меняет BackgroundColor3.
-- Отказаться: атрибут NoSkin = true у ScreenGui или у элемента (тогда и у всех внутри).
local T = {
	Panel = C.Dark,
	Row = C.Row,
	Well = Color3.fromRGB(8, 11, 16), -- подложка полосок
	Ink = Color3.fromRGB(12, 18, 30), -- тень текста
	Dim = Color3.fromRGB(14, 26, 54), -- темнота под окном: синяя, как вечерний снег
}
Ui.Theme = T
Ui.WASH = 0.07 -- прозрачность пятна под окном

-- лежит ли элемент внутри другой видимой плашки (строка окна, карточка)
local function nested(g: GuiObject): boolean
	local at = g.Parent
	while at and at:IsA("GuiObject") do
		if (at :: GuiObject).BackgroundTransparency < 0.95 then return true end
		at = at.Parent
	end
	return false
end

local function optedOut(obj: Instance): boolean
	local at: Instance? = obj
	while at and not at:IsA("PlayerGui") do
		if at:GetAttribute("NoSkin") == true then return true end
		at = at.Parent
	end
	return false
end

local function fullScreen(g: GuiObject): boolean
	return g.Size.X.Scale >= 0.9 and g.Size.Y.Scale >= 0.9
end

-- тёмные и почти бесцветные плашки приводятся к трём оттенкам: окно, строка в нём, канавка полоски
local function restyle(c: Color3, big: boolean): Color3?
	local hi = math.max(c.R, c.G, c.B)
	local lo = math.min(c.R, c.G, c.B)
	if hi > 0.4 or hi - lo > 0.16 then return nil end
	if not big then return T.Well end
	return if hi > 0.23 or c == T.Row then T.Row else T.Panel
end

-- тень текста: тонкая и гаснет вместе с ним. Работает и там, где стоит NoSkin
function Ui.ink(l: TextLabel | TextButton): UIStroke
	local st = Instance.new("UIStroke")
	st.Name = "SkinInk"
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Color = T.Ink
	st.Thickness = math.clamp(l.TextSize * 0.08, 1.2, 2.6)
	l.TextStrokeTransparency = 1
	local function upd() st.Transparency = 1 - (1 - l.TextTransparency) * 0.65 end
	upd()
	l:GetPropertyChangedSignal("TextTransparency"):Connect(upd)
	l:GetPropertyChangedSignal("TextStrokeTransparency"):Connect(function()
		if l.TextStrokeTransparency < 1 then l.TextStrokeTransparency = 1 end
	end)
	st.Parent = l
	return st
end

local function bounce(b: GuiButton)
	if b:FindFirstChildOfClass("UIScale") then return end
	local sc = Instance.new("UIScale")
	sc.Name = "Bounce"
	sc.Parent = b
	local function to(v: number)
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = v}):Play()
	end
	b.MouseEnter:Connect(function() to(1.08) end)
	b.MouseLeave:Connect(function() to(1) end)
	b.MouseButton1Down:Connect(function() to(0.95) end)
	b.MouseButton1Up:Connect(function() to(1.08) end)
end

-- цвет слова по цвету кнопки: обычная — белая, C.Row — тихая серая, цветная — светлый оттенок того же цвета
local function tone(c: Color3): Color3
	if c == C.Row then return C.Grey end
	local h, s, v = c:ToHSV()
	return if s * v <= 0.16 then C.White else Color3.fromHSV(h, s * 0.7, 1)
end
local function plain(b: TextButton)
	local own, over = b.TextColor3, false
	-- слово по центру растёт из середины, а не вбок. Только в окнах: там места кнопок не меняются
	local at: Instance? = b.Parent
	while at and at:IsA("GuiObject") and at:GetAttribute("Menu") ~= true do at = at.Parent end
	if at and at:IsA("GuiObject") and b.Text ~= "" and b.TextXAlignment == Enum.TextXAlignment.Center then
		local d = Vector2.new(0.5, 0.5) - b.AnchorPoint
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position += UDim2.new(b.Size.X.Scale * d.X, b.Size.X.Offset * d.X, b.Size.Y.Scale * d.Y, b.Size.Y.Offset * d.Y)
	end
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	local function color(): Color3
		local c = if own ~= C.White then own else tone(b.BackgroundColor3)
		return if not over then c elseif c == C.White then C.Gold else c:Lerp(C.White, 0.5)
	end
	b.TextColor3 = color()
	local function tint() TweenService:Create(b, TweenInfo.new(0.15), {TextColor3 = color()}):Play() end
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(tint)
	-- рисованный вид: под словом появляется черта кистью
	local line: ImageLabel? = nil
	local function under(on: boolean)
		if not on or not painted or b.Text == "" or b.Font == Enum.Font.Unknown then
			if line then line.Visible = false end
			return
		end
		local l = line or Ui.brush(b, "Line", { Name = "Underline", ImageColor3 = Color3.fromRGB(255, 176, 84), ZIndex = b.ZIndex })
		line = l
		local w = TextService:GetTextSize(b.Text, b.TextSize, b.Font, Vector2.new(10000, 10000)).X
		local x = if b.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif b.TextXAlignment == Enum.TextXAlignment.Right then 1 else 0.5
		l.AnchorPoint = Vector2.new(x, 0)
		l.Position = UDim2.new(x, (x * 2 - 1) * 7, 0.5, math.round(b.TextSize * 0.45))
		l.Size = UDim2.fromOffset(w + 14, math.max(8, math.round(b.TextSize * 0.42)))
		l.Visible = true
	end
	b.MouseEnter:Connect(function() over = true; tint(); under(true) end)
	b.MouseLeave:Connect(function() over = false; tint(); under(false) end)
	for _, p in { "Text", "TextSize" } do -- слово сменилось под курсором
		b:GetPropertyChangedSignal(p):Connect(function() if over then under(true) end end)
	end
end

-- окно без фона: за ним мир размыт и притемнён, само оно проявляется и чуть вырастает
local opened: {[GuiObject]: boolean} = {}
local haze: BlurEffect? = nil
local function blur()
	local on = next(opened) ~= nil
	if not haze then
		if not on then return end
		local b = Instance.new("BlurEffect"); b.Name = "MenuBlur"; b.Size = 0; b.Parent = game:GetService("Lighting")
		haze = b
	end
	TweenService:Create(haze :: BlurEffect, TweenInfo.new(0.3), {Size = if on then 14 else 0}):Play()
end
local function windowOf(win: GuiObject)
	win.BackgroundTransparency = 1
	win.Active = true
	local s = Instance.new("UIScale"); s.Name = "Grow"; s.Parent = win
	local dim = Instance.new("Frame"); dim.Name = "Dim"; dim.AnchorPoint = Vector2.new(0.5, 0.5); dim.Position = UDim2.fromScale(0.5, 0.5); dim.Size = UDim2.fromScale(3, 3)
	dim.BackgroundColor3 = T.Dim; dim.BackgroundTransparency = 1; dim.BorderSizePixel = 0; dim.ZIndex = win.ZIndex - 2; dim:SetAttribute("Skinned", true)
	dim.Parent = win.Parent
	-- рисованный вид: под текстом пятно краски с рваным краем
	local wash = Ui.brush(win, "Wash", { Name = "Wash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 64, 1, 44),
		ImageColor3 = Color3.fromRGB(52, 66, 104), ImageTransparency = Ui.WASH, ZIndex = win.ZIndex - 1 })
	Ui.onPaint(wash, function(on) wash.Visible = on end)
	local function sync()
		local on = win.Visible
		if (opened[win] == true) == on then return end
		opened[win] = if on then true else nil
		blur()
		TweenService:Create(dim, TweenInfo.new(if on then 0.3 else 0.2), {BackgroundTransparency = if on then 0.45 else 1}):Play()
		if on then
			s.Scale = 0.93
			TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
		end
	end
	win:GetPropertyChangedSignal("Visible"):Connect(sync)
	win.Destroying:Connect(function() opened[win] = nil; blur(); dim:Destroy() end)
	Ui.soft(win)
	sync()
end

function skinOne(obj: Instance)
	if obj:GetAttribute("Skinned") then return end
	if not obj:IsA("GuiObject") then return end
	if optedOut(obj) then return end
	local g = obj :: GuiObject
	obj:SetAttribute("Skinned", true)
	local isWindow = g:GetAttribute("Menu") == true
	local isButton = g:IsA("GuiButton")
	local isText = g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")
	local win = g.Parent
	local inWindow = win ~= nil and win:IsA("GuiObject") and win:GetAttribute("Menu") == true

	-- видимый фон, не на весь экран: тёмные плашки убираем, остаются полоски, круги, поля ввода и цветные метки
	local word = false -- кнопка-слово
	if not g:IsA("ImageLabel") and not g:IsA("ImageButton") and not g:IsA("ScrollingFrame") and not fullScreen(g) and g.BackgroundTransparency < 0.95 then
		local big = g.AbsoluteSize.Y >= 18 or g.Size.Y.Offset >= 18
		local c = g:FindFirstChildOfClass("UICorner")
		local circle = g.Size.X == g.Size.Y and c ~= nil and c.CornerRadius.Scale >= 0.5
		if isWindow then windowOf(g)
		elseif g:IsA("TextButton") then
			if not circle then
				word = true
				if inWindow then g.TextSize = math.round(g.TextSize * 1.3) end
				plain(g)
			end
		else
			local new = restyle(g.BackgroundColor3, big)
			if new and big and not circle and not g:IsA("TextBox") then g.BackgroundTransparency = 1
			elseif new then g.BackgroundColor3 = new end
		end
	end
	if g:IsA("ScrollingFrame") then
		g.ScrollBarThickness = math.min(g.ScrollBarThickness, 4)
		g.ScrollBarImageColor3 = C.White; g.ScrollBarImageTransparency = 0.6
	end

	if isText then
		local tl = g :: any
		-- крестик окна — просто знак, без красной кнопки
		if g:IsA("TextButton") and inWindow and tl.Text == "X" then
			g.BackgroundTransparency = 1
			tl.Text = "×"; tl.TextSize = 30; tl.TextColor3 = C.Grey
			g.MouseEnter:Connect(function() tl.TextColor3 = C.White end)
			g.MouseLeave:Connect(function() tl.TextColor3 = C.Grey end)
		elseif g:IsA("TextLabel") and inWindow and tl.TextSize >= 26 then tl.TextSize = 32 end
		tl.TextStrokeTransparency = 1
		-- на светлой (золотой) кнопке белое не читается
		local bg = g.BackgroundColor3
		if g:IsA("TextButton") and g.BackgroundTransparency < 0.5 and tl.TextColor3 == C.White and bg.R * 0.3 + bg.G * 0.59 + bg.B * 0.11 > 0.75 then tl.TextColor3 = C.Dark end
		if not g:IsA("TextBox") and g.BackgroundTransparency >= 0.95 and not nested(g) and not g:FindFirstChildOfClass("UIStroke") then Ui.ink(tl) end
	end

	if isButton and (word or g.BackgroundTransparency < 0.95) then bounce(g :: GuiButton) end
end

function Ui.skin(gui: LayerCollector)
	if gui:GetAttribute("NoSkin") == true or gui:GetAttribute("SkinBound") then return end
	gui:SetAttribute("SkinBound", true)
	-- свойства и UICorner часто ставят сразу после Parent: смотрим на кадр позже
	local function later(d: Instance) task.defer(skinOne, d) end
	for _, d in gui:GetDescendants() do later(d) end
	gui.DescendantAdded:Connect(later)
end

-- видна ли шкала жары: в жаркой местности и пока игрок не остыл (в лобби — никогда)
function Ui.heatShown(): boolean
	local me = game:GetService("Players").LocalPlayer
	local run = game:GetService("ReplicatedStorage"):FindFirstChild("RunInfo")
	if not me or not run or me:GetAttribute("InLobby") == true then return false end
	return run:GetAttribute("Hot") ~= nil or ((me:GetAttribute("Heat") :: number?) or 0) > 1
end

return Ui