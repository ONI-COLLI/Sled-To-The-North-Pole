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

return Ui