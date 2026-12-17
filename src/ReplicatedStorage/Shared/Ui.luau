--!strict
-- GUI-1: общий набор цветов и элементов интерфейса под TZ_GUI.
-- Новые окна строятся на этом модуле; старые экраны не переписываются.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Ui = {}

Ui.Font = Enum.Font.FredokaOne

local C = {
	Dark = Color3.fromRGB(30, 42, 56),       -- TZ: фон панелей 30,42,56
	Blue = Color3.fromRGB(21, 101, 192),     -- TZ: синяя 21,101,192
	Green = Color3.fromRGB(67, 160, 71),     -- TZ: зелёная 67,160,71
	Orange = Color3.fromRGB(255, 160, 0),    -- TZ: оранжевая 255,160,0
	Red = Color3.fromRGB(198, 40, 40),       -- TZ: красная 198,40,40
	Gold = Color3.fromRGB(255, 193, 7),      -- TZ: золото 255,193,7
	Grey = Color3.fromRGB(176, 190, 197),    -- TZ: серый текст 176,190,197
	White = Color3.new(1, 1, 1),
	Row = Color3.fromRGB(44, 60, 78),
}
Ui.Colors = C

local windows: {[GuiObject]: boolean} = {}

local function playerGui(): PlayerGui?
	local p = Players.LocalPlayer
	return p and p:FindFirstChildOfClass("PlayerGui") :: PlayerGui?
end

local function corner(inst: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	return c
end

local function scanMenuOpen(): boolean
	for win in windows do
		if win.Parent and win.Visible then return true end
	end
	local gui = playerGui()
	if not gui then return false end
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute("Menu") == true and d.Visible then return true end
	end
	return false
end

function Ui.isMenuOpen(): boolean
	return scanMenuOpen()
end

function Ui.closeAll()
	for win in windows do
		win.Visible = false
	end
	local gui = playerGui()
	if not gui then return end
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute("Menu") == true then d.Visible = false end
	end
end

function Ui.openWindow(gui: ScreenGui, win: GuiObject)
	if win.Parent ~= gui then win.Parent = gui end
	-- одно окно за раз: остальные, включая старые окна с атрибутом Menu, закрываются
	for w in windows do w.Visible = false end
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") and d ~= win and d:GetAttribute("Menu") == true then d.Visible = false end
	end
	win.Visible = true
	windows[win] = true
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
	win:SetAttribute("Menu", true) -- ViewCamera освобождает курсор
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
