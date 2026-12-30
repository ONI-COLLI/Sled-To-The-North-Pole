--!strict
-- Лог обновлений: окно «UPDATES» и кнопка-колокольчик справа от звезды Daily. Только в лобби, на компьютере ещё U.
-- Записи — Shared/UpdateLog. Непрочитанное помечает NEW; прочитанное помнят настройки игрока (Settings.Log, сохраняет SettingsUI).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared:WaitForChild("UpdateLog"))
local Ui = require(Shared:WaitForChild("Ui"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local LAST = Log[1].Id

---------------------------------------------------------------- окно
local WIDTH, HEIGHT, PAD = 560, 460, 34
local gui = Instance.new("ScreenGui")
gui.Name = "UpdatesGui"; gui.ResetOnSpawn = false; gui.DisplayOrder = 5
Ui.autoScale(gui, true)
gui.Parent = playerGui
local win = Ui.window(gui, "UPDATES", { Name = "UpdatesWindow", Width = WIDTH, Height = HEIGHT })
local page = Instance.new("ScrollingFrame"); page.Name = "Page"; page.BackgroundTransparency = 1; page.BorderSizePixel = 0
page.Position = UDim2.fromOffset(PAD, 66); page.Size = UDim2.fromOffset(WIDTH - PAD * 2 + 14, HEIGHT - 66 - 20)
page.CanvasSize = UDim2.new(); page.AutomaticCanvasSize = Enum.AutomaticSize.Y; page.ScrollingDirection = Enum.ScrollingDirection.Y; page.ScrollBarThickness = 4
page.Parent = win
local flow = Instance.new("UIListLayout"); flow.SortOrder = Enum.SortOrder.LayoutOrder; flow.Padding = UDim.new(0, 5); flow.Parent = page

-- на низком экране телефона окно ниже, иначе последние строки уходят за край
local function fit()
	local k = (gui:FindFirstChild("AutoScale") :: UIScale).Scale
	local h = math.min(HEIGHT, math.floor(gui.AbsoluteSize.Y / k) - 16)
	win.Size = UDim2.fromOffset(WIDTH, h)
	page.Size = UDim2.fromOffset(WIDTH - PAD * 2 + 14, h - 66 - 20)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() task.defer(fit) end)

local LEFT = Enum.TextXAlignment.Left
local INNER = WIDTH - PAD * 2
local built = false
-- строки ставим при первом открытии: на телефоне и компьютере клавиши в тексте разные
local function build()
	if built then return end
	built = true
	local order = 0
	local function add(g: GuiObject) order += 1; g.LayoutOrder = order; g.Parent = page end
	for i, e in Log do
		local top = Instance.new("Frame"); top.Name = "Entry" .. e.Id; top.BackgroundTransparency = 1; top.Size = UDim2.fromOffset(INNER, if i == 1 then 28 else 42)
		Ui.label(top, e.Title, 20, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -90, 0, 26), TextXAlignment = LEFT, TextColor3 = Ui.Colors.Gold })
		Ui.label(top, e.Date, 16, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(86, 26), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.Colors.Grey })
		add(top)
		for _, text in e.Lines do
			local line = Instance.new("Frame"); line.Name = "Line"; line.BackgroundTransparency = 1; line.Size = UDim2.fromOffset(INNER, 0); line.AutomaticSize = Enum.AutomaticSize.Y
			Ui.label(line, "·", 20, { Size = UDim2.fromOffset(14, 20), TextColor3 = Ui.Colors.Gold })
			Ui.label(line, Ui.forTouch(text), 17, { Position = UDim2.fromOffset(18, 0), Size = UDim2.fromOffset(INNER - 18, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top })
			add(line)
		end
	end
end

---------------------------------------------------------------- кнопка
local bar = Instance.new("ScreenGui")
bar.Name = "UpdatesButton"; bar.ResetOnSpawn = false; bar.DisplayOrder = 4
bar:SetAttribute("NoSkin", true)
local button = Instance.new("TextButton")
button.Name = "Open"; button.Text = ""; button.BackgroundTransparency = 1; button.AutoButtonColor = false; button.Selectable = false
button.AnchorPoint = Vector2.new(0.5, 0.5); button.Size = UDim2.fromOffset(44, 44); button.Visible = false
Ui.icon(button, "🔔", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34) })
local fresh = Ui.label(button, "NEW", 13, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -9), Size = UDim2.fromOffset(44, 15), TextColor3 = Ui.Colors.Gold, Visible = false })
Ui.ink(fresh)
button.Parent = bar
local function place()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	bar.ScreenInsets = if touch then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.TopbarSafeInsets
	button.Position = UDim2.fromOffset(124, if touch then 44 else 34)
	-- на телефоне под кнопкой карточки «продолжить» и «к другу»: метка сбоку
	fresh.AnchorPoint = if touch then Vector2.new(0, 0.5) else Vector2.new(0.5, 0)
	fresh.Position = if touch then UDim2.new(1, -4, 0.5, 0) else UDim2.new(0.5, 0, 1, -9)
end
place()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
bar.Parent = playerGui

local read = false -- уже открывал в этот заход
local function refresh()
	fresh.Visible = not read and player:GetAttribute("DataLoaded") ~= nil and ((player:GetAttribute("LogSeen") :: number?) or 0) < LAST
	player:SetAttribute("LogNew", if fresh.Visible then true else nil) -- строка в списке клавиш (KeyHints)
end
player:GetAttributeChangedSignal("LogSeen"):Connect(refresh)
player:GetAttributeChangedSignal("DataLoaded"):Connect(refresh)
refresh()

-- магазин, настройки, Daily, итоги: лог не лезет поверх и уступает им место. В поездке его нет
local function busy(): boolean
	if player:GetAttribute("InLobby") ~= true or player:GetAttribute("SceneCam") ~= nil then return true end
	for _, g in playerGui:GetChildren() do
		if not g:IsA("ScreenGui") or not g.Enabled or g == gui then continue end
		for _, f in g:GetChildren() do
			if f:IsA("GuiObject") and f.Visible and f:GetAttribute("Menu") then return true end
		end
	end
	return false
end
local function toggle()
	if win.Visible then win.Visible = false return end
	if busy() then return end
	build()
	fit()
	page.CanvasPosition = Vector2.zero
	win.Visible = true
	read = true
	player:SetAttribute("LogRead", LAST)
	refresh()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then GuiService.SelectedObject = page end
end
button.Activated:Connect(toggle)
win:GetPropertyChangedSignal("Visible"):Connect(function()
	local s = GuiService.SelectedObject
	if not win.Visible and s and s:IsDescendantOf(win) then GuiService.SelectedObject = nil end
end)
local action = Instance.new("InputAction"); action.Name = "ToggleUpdates"; action.Type = Enum.InputActionType.Bool
for name, code in { KeyboardBinding = Enum.KeyCode.U, GamepadBinding = Enum.KeyCode.DPadLeft } do -- крестовина влево в поездке крутит груз, а здесь только лобби
	local b = Instance.new("InputBinding"); b.Name = name; b.KeyCode = code; b.Parent = action
end
action.Parent = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
action.Pressed:Connect(toggle)

while true do
	task.wait(0.2)
	local other = busy()
	button.Visible = not other
	if other and win.Visible then win.Visible = false end
end
