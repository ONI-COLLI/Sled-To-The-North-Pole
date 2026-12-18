--!strict
-- GUI-1: общий набор цветов и элементов интерфейса под TZ_GUI.
-- Новые окна строятся на этом модуле; старые экраны не переписываются.
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Ui = {}

Ui.Font = Enum.Font.FredokaOne

local C = {
	Dark = Color3.fromRGB(30, 42, 56),
	Blue = Color3.fromRGB(21, 101, 192),
	Green = Color3.fromRGB(67, 160, 71),
	Orange = Color3.fromRGB(255, 160, 0),
	Red = Color3.fromRGB(198, 40, 40),
	Gold = Color3.fromRGB(255, 193, 7),
	Grey = Color3.fromRGB(176, 190, 197),
	White = Color3.new(1, 1, 1),
	Row = Color3.fromRGB(44, 60, 78),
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

function Ui.autoScale(gui: ScreenGui): UIScale
	local existing = gui:FindFirstChild("AutoScale")
	local scale = if existing and existing:IsA("UIScale") then existing else Instance.new("UIScale")
	scale.Name = "AutoScale"
	scale.Parent = gui
	local camera = Workspace.CurrentCamera
	local function fit()
		if not camera then return end
		local vp = camera.ViewportSize
		scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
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

---------------------------------------------------------------- иконки
-- Лист 8 x 4 по 128 px: assets/icons/icons.png, порядок как в assets/icons/build.py.
-- В Config и сообщениях сервера иконка записана эмодзи, на экране вместо него картинка.
local SHEET = "rbxassetid://91459944783926"
local SHEET3 = "rbxassetid://135943477282776" -- 8×5: + детали саней (клетки 32–37), одобрен
local ICON: {[string]: number} = {}
for i, e in {
	"⚙", "🎁", "❄", "🔥", "⚠", "❌", "✨", "💥",
	"🚜", "🛡", "⛺", "💡", "🚁", "⛽", "🛷", "🔧",
	"🎒", "🤸", "⛏", "🪓", "🍲", "🐟", "🔫", "📦",
	"🕯", "🧨", "🐺", "🌲", "🔭", "📯", "🌙", "☀",
	"⛸", "🦔", "🎿", "🚀", "🦌", "🔗",
} do ICON[e] = i - 1 end

local function setIcon(img: ImageLabel, emoji: string)
	local n = ICON[emoji]
	img.Image = if n then (if n >= 30 then SHEET3 else SHEET) else ""
	if n then img.ImageRectOffset = Vector2.new(n % 8 * 128, n // 8 * 128) end
end

function Ui.icon(parent: Instance, emoji: string, props: {[string]: any}?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = "Icon"
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.ImageRectSize = Vector2.new(128, 128)
	setIcon(img, emoji)
	if props then
		for k, v in props do (img :: any)[k] = v end
	end
	img.Parent = parent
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

function Ui.pill(parent: Instance, size: UDim2, pos: UDim2?, anchor: Vector2?): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.fromOffset(0, 0)
	f.AnchorPoint = anchor or Vector2.zero
	f.BackgroundColor3 = C.Dark
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	corner(f, 999)
	f.Parent = parent
	return f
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
	if b.Size.Y.Scale == 0 and b.Size.Y.Offset < 44 then
		b.Size = UDim2.new(b.Size.X.Scale, b.Size.X.Offset, 0, 44)
	end
	b.Parent = parent
	local base = b.BackgroundColor3
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), 0.15)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = base
	end)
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
	win.BackgroundTransparency = 0.05
	win.BorderSizePixel = 0
	win.Visible = false
	win:SetAttribute("Menu", true)
	corner(win, 16)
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

---------------------------------------------------------------- стиль «мультяшный толстый»
-- Общий вид для всех экранов: плотные синие плашки, толстая тёмная обводка у плашек и текста,
-- лёгкий объём (светлее сверху), кнопки пружинят. Экраны строятся как раньше, а Ui.skin
-- (его вызывает StarterPlayerScripts.UiSkin для каждого ScreenGui) доводит их до стиля.
-- Отказаться: атрибут NoSkin = true у ScreenGui или у элемента (тогда и у всех внутри).
local T = {
	Panel = Color3.fromRGB(32, 74, 138), -- вместо старого тёмно-серого
	Well = Color3.fromRGB(16, 34, 66), -- подложка полосок
	Ink = Color3.fromRGB(10, 22, 44), -- обводка
}
Ui.Theme = T

-- картинки стиля: assets/ui/build.py
local SNOWCAP = "rbxassetid://125942101307895" -- 256×64, бесшовная по ширине
local FLAKES = "rbxassetid://79436393766936" -- 256×256, белые снежинки на прозрачном
local KNIT = "rbxassetid://105661980855791" -- 256×48, вязаная полоса, бесшовная по ширине
local HOLLY = "rbxassetid://78542227929914" -- 128×128, веточка остролиста

-- украшение не должно попасть в раскладку и не обрабатывается само
local function deco(cls: string, parent: GuiObject, props: {[string]: any}): GuiObject
	local d = Instance.new(cls) :: any
	d:SetAttribute("Skinned", true)
	d.BorderSizePixel = 0
	d.BackgroundTransparency = 1
	-- Sibling: 0 — над фоном родителя, под его содержимым. Global: ниже родителя нельзя, ставим вровень
	local lc = parent:FindFirstAncestorWhichIsA("LayerCollector") :: any
	d.ZIndex = if lc and lc.ZIndexBehavior == Enum.ZIndexBehavior.Global then parent.ZIndex else 0
	d.Active = false
	for k, v in props do d[k] = v end
	d.Parent = parent
	return d
end

-- лежит ли элемент внутри другой видимой плашки (строка окна, карточка)
local function nested(g: GuiObject): boolean
	local at = g.Parent
	while at and at:IsA("GuiObject") do
		if (at :: GuiObject).BackgroundTransparency < 0.95 then return true end
		at = at.Parent
	end
	return false
end

local function cornerOf(g: GuiObject): UDim?
	local c = g:FindFirstChildOfClass("UICorner")
	return c and c.CornerRadius
end

-- радиус скругления в пикселях (доля считается от меньшей стороны, не больше её половины)
local function radiusPx(g: GuiObject, w: number, h: number): number
	local r = cornerOf(g)
	if not r then return 0 end
	local m = math.min(w, h)
	return math.min(r.Scale * m + r.Offset, m / 2)
end

local function roundAs(d: Instance, r: number)
	if r <= 0 then return end
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = d
end

-- старые тёмно-серые плашки (тёмный и почти без цвета) становятся синими:
-- крупные — плашкой, тонкие (подложки полосок) — тёмной канавкой
local function restyle(c: Color3, big: boolean): Color3?
	local hi = math.max(c.R, c.G, c.B)
	local lo = math.min(c.R, c.G, c.B)
	if hi > 0.4 or hi - lo > 0.16 then return nil end
	if not big then return T.Well end
	return if hi > 0.26 then Color3.fromRGB(44, 92, 160) else T.Panel
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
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

-- обводка повторяет прозрачность своего элемента (иначе при затухании остаётся рамка)
local function follow(obj: GuiObject, stroke: UIStroke, prop: string)
	local function upd()
		local t = (obj :: any)[prop] :: number
		stroke.Transparency = if t >= 0.95 then 1 else t
	end
	upd()
	obj:GetPropertyChangedSignal(prop :: any):Connect(upd)
end

local function bounce(b: GuiButton)
	if b:FindFirstChildOfClass("UIScale") then return end
	local sc = Instance.new("UIScale")
	sc.Name = "Bounce"
	sc.Parent = b
	local TweenService = game:GetService("TweenService")
	local function to(v: number, t: number)
		TweenService:Create(sc, TweenInfo.new(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = v}):Play()
	end
	b.MouseEnter:Connect(function() to(1.06, 0.15) end)
	b.MouseLeave:Connect(function() to(1, 0.15) end)
	b.MouseButton1Down:Connect(function() to(0.92, 0.08) end)
	b.MouseButton1Up:Connect(function() to(1.06, 0.2) end)
end

local function skinOne(obj: Instance)
	if obj:GetAttribute("Skinned") then return end
	if not obj:IsA("GuiObject") then return end
	if optedOut(obj) then return end
	local g = obj :: GuiObject
	obj:SetAttribute("Skinned", true)

	-- плашка: видимый фон, не на весь экран
	if not g:IsA("ImageLabel") and not g:IsA("ImageButton") and not g:IsA("ScrollingFrame") and not fullScreen(g) then
		local big = g.AbsoluteSize.Y >= 18 or g.Size.Y.Offset >= 18
		local new = if g.BackgroundTransparency < 0.95 then restyle(g.BackgroundColor3, big) else nil
		if new then
			g.BackgroundColor3 = new
			-- плашки и окна плотные: сквозь окно сцена не просвечивает
			if g.BackgroundTransparency > 0 and g.BackgroundTransparency <= 0.25 then g.BackgroundTransparency = 0 end
		end
		local isText = g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")
		-- у текста без фона UIStroke обводит буквы; у плашки — края. Свою обводку не трогаем
		if (not isText or g.BackgroundTransparency < 0.95) and not g:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.Name = "SkinEdge"
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.LineJoinMode = Enum.LineJoinMode.Round
			-- окно (атрибут Menu) обводится толще плашек
			st.Thickness = if g:GetAttribute("Menu") == true then 4 elseif big then 3 else 2
			st.Color = if new == T.Well then T.Ink else shade(g.BackgroundColor3, 0.4)
			st.Parent = g
			follow(g, st, "BackgroundTransparency")
			local isButton = g:IsA("GuiButton")
			local h = math.max(g.AbsoluteSize.Y, g.Size.Y.Offset)
			local w = math.max(g.AbsoluteSize.X, g.Size.X.Offset)
			local layout = g:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
			local isWindow = g:GetAttribute("Menu") == true
			if big and not g:FindFirstChildOfClass("UIGradient") then
				local gr = Instance.new("UIGradient")
				gr.Name = "SkinShade"
				gr.Rotation = 90
				-- окно: сверху тёмная полоса заголовка (62 px), ниже обычный объём
				local f = if isWindow and new and h > 120 then 62 / h else nil
				gr.Color = if f then ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 160, 186)),
						ColorSequenceKeypoint.new(f - 0.002, Color3.fromRGB(140, 150, 176)),
						ColorSequenceKeypoint.new(f, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 186, 206)),
					})
					elseif isButton
					-- кнопка: две половины, верхняя светлее — «глянец»
					then ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.48, Color3.fromRGB(240, 244, 250)),
						ColorSequenceKeypoint.new(0.52, Color3.fromRGB(200, 206, 218)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 182, 196)),
					})
					else ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 186, 206))
				gr.Parent = g
			end
			local outer = new ~= nil and not isButton and not layout and not nested(g)
			local rpx = radiusPx(g, w, h)
			local layer = g:FindFirstAncestorWhichIsA("LayerCollector") -- элемент могли убрать, пока скин ждал своей очереди
			if not layer then return end
			local global = layer.ZIndexBehavior == Enum.ZIndexBehavior.Global
			-- украшение гаснет вместе с плашкой
			local function hideWith(d: GuiObject, base: number)
				local img = d :: any
				local function upd()
					img.ImageTransparency = if g.BackgroundTransparency >= 0.95 then 1 else math.max(base, g.BackgroundTransparency)
				end
				upd()
				g:GetPropertyChangedSignal("BackgroundTransparency"):Connect(upd)
			end
			-- узор снежинок на фоне внешних плашек и окон (у окна — ниже полосы заголовка).
			-- В Global-экране узор ложится и поверх содержимого: там бледнее
			if outer and h >= 30 and w >= 80 then
				local top = if isWindow and h > 120 then 62 else 0
				local fl = deco("ImageLabel", g, {
					Name = "SkinFlakes",
					Image = FLAKES,
					ScaleType = Enum.ScaleType.Tile,
					TileSize = if isWindow then UDim2.fromOffset(150, 150) else UDim2.fromOffset(70, 70),
					Size = UDim2.new(1, 0, 1, -top),
					Position = UDim2.fromOffset(0, top),
				}) :: ImageLabel
				roundAs(fl, rpx)
				hideWith(fl, if global then 0.93 else 0.86)
			end
			-- окно: вязаная полоса по низу заголовка и светлая рамка внутри
			if outer and isWindow and h > 120 then
				local inset = math.max(4, math.round(rpx * 0.3))
				local band = deco("ImageLabel", g, {
					Name = "SkinKnit",
					Image = KNIT,
					ScaleType = Enum.ScaleType.Tile,
					TileSize = UDim2.fromOffset(74, 14),
					Size = UDim2.new(1, -inset * 2, 0, 14),
					Position = UDim2.fromOffset(inset, 46),
				}) :: ImageLabel
				hideWith(band, 0)
				-- полоса ищет свободную щель: под заголовком, иначе внизу окна, иначе прячется
				local function placeBand()
					local top, H = g.AbsolutePosition.Y, g.AbsoluteSize.Y
					local bh = band.AbsoluteSize.Y
					if H <= 0 or bh <= 0 then return end
					local spans = {}
					for _, c in g:GetChildren() do
						if c:IsA("GuiObject") and c.Visible and string.sub(c.Name, 1, 4) ~= "Skin" then
							local y0 = c.AbsolutePosition.Y - top
							table.insert(spans, {y0, y0 + c.AbsoluteSize.Y})
						end
					end
					table.sort(spans, function(x, y) return x[1] < y[1] end)
					local at: number? = nil
					local reach = 0
					for i, sp in spans do
						if i > 1 and reach > H * 0.04 and reach < H * 0.35 and sp[1] - reach >= bh then
							at = reach + (sp[1] - reach - bh) / 2
							break
						end
						reach = math.max(reach, sp[2])
					end
					if not at and H - 6 - reach >= bh + 4 then
						at = math.max(reach + 4, H - bh - 14) -- у самого низа, а не посреди пустоты
					end
					band.Visible = at ~= nil
					if at then band.Position = UDim2.new(0, inset, at / H, 0) end
				end
				task.delay(0.3, placeBand)
				g:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(placeBand) end)
				g:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeBand)
				local rim = deco("Frame", g, {
					Name = "SkinRim",
					Size = UDim2.new(1, -12, 1, -12),
					Position = UDim2.fromOffset(6, 6),
				})
				roundAs(rim, math.max(0, rpx - 6))
				local st2 = Instance.new("UIStroke")
				st2.Color = Color3.new(1, 1, 1)
				st2.Thickness = 2
				st2.Transparency = 0.75
				st2.Parent = rim
			end
			-- снежная шапка по верхнему краю, не дальше скруглений
			if outer and h >= 30 and w >= 80 then
				local cap = if isWindow then 30 elseif h >= 60 then 24 else 20
				local inset = math.round(rpx * 0.7)
				local sn = deco("ImageLabel", g, {
					Name = "SkinSnow",
					Image = SNOWCAP,
					ScaleType = Enum.ScaleType.Tile,
					TileSize = UDim2.fromOffset(cap * 4, cap),
					Size = UDim2.new(1, -inset * 2, 0, cap),
					-- у окна шапка выше края: не закрывает заголовок и крестик
					Position = UDim2.fromOffset(inset, -math.round(cap * (if isWindow then 0.5 else 0.4))),
				}) :: ImageLabel
				roundAs(sn, math.round(cap * 0.45))
				hideWith(sn, 0)
			end
			-- окно: веточка остролиста в левом верхнем углу, поверх снега
			if outer and isWindow and h > 120 then
				local ho = deco("ImageLabel", g, {
					Name = "SkinHolly",
					Image = HOLLY,
					Size = UDim2.fromOffset(70, 70),
					Position = UDim2.fromOffset(-22, -30),
				}) :: ImageLabel
				hideWith(ho, 0)
			end
		end
	end

	-- текст: толстая тёмная обводка букв
	if g:IsA("TextLabel") or g:IsA("TextButton") then
		local tl = g :: any
		if g.BackgroundTransparency >= 0.95 and not g:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.Name = "SkinInk"
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.Color = if tl.TextStrokeTransparency < 1 then tl.TextStrokeColor3 else T.Ink
			if st.Color == Color3.new(0, 0, 0) then st.Color = T.Ink end
			st.Thickness = math.clamp(tl.TextSize / 8, 2, 4)
			tl.TextStrokeTransparency = 1
			st.Parent = g
			follow(g, st, "TextTransparency")
			g:GetPropertyChangedSignal("TextStrokeTransparency"):Connect(function()
				if tl.TextStrokeTransparency < 1 then tl.TextStrokeTransparency = 1 end
			end)
		elseif tl.TextStrokeTransparency >= 1 then
			tl.TextStrokeColor3 = T.Ink
			tl.TextStrokeTransparency = 0.2
		end
		-- белый заголовок окна (крупный текст прямо в окне) — золотой с переливом
		local win = g.Parent
		if g:IsA("TextLabel") and tl.TextSize >= 26 and tl.TextColor3 == Color3.new(1, 1, 1)
			and win and win:IsA("GuiObject") and win:GetAttribute("Menu") == true
			and g.BackgroundTransparency >= 0.95 and not g:FindFirstChildOfClass("UIGradient") then
			local gr = Instance.new("UIGradient")
			gr.Name = "SkinTitle"
			gr.Rotation = 90
			gr.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 176, 40))
			gr.Parent = g
		end
	end

	if g:IsA("GuiButton") and g.BackgroundTransparency < 0.95 then bounce(g :: GuiButton) end
end

function Ui.skin(gui: LayerCollector)
	if gui:GetAttribute("NoSkin") == true or gui:GetAttribute("SkinBound") then return end
	gui:SetAttribute("SkinBound", true)
	-- свойства и UICorner часто ставят сразу после Parent: смотрим на кадр позже
	local function later(d: Instance) task.defer(skinOne, d) end
	for _, d in gui:GetDescendants() do later(d) end
	gui.DescendantAdded:Connect(later)
end

return Ui