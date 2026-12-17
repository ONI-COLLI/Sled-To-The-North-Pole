--!strict
-- GUI-3: окно CONTROLS. Две колонки; клавиши берутся из InputAction, где действие есть.
-- Для клавиатуры и геймпада — две версии таблицы, переключение по PreferredInput.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local inputs = ReplicatedStorage:WaitForChild("Inputs")
local playerCtx = inputs:WaitForChild("PlayerContext")
local sledCtx = inputs:WaitForChild("SledContext")

local gui = Instance.new("ScreenGui")
gui.Name = "ControlsGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "CONTROLS", {Name = "ControlsWindow", Width = 800, Height = 480})

local function corner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local PAD_NAMES: {[Enum.KeyCode]: string} = {
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonL1] = "L1",
	[Enum.KeyCode.ButtonL2] = "L2",
	[Enum.KeyCode.ButtonL3] = "L3",
	[Enum.KeyCode.ButtonR1] = "R1",
	[Enum.KeyCode.ButtonR2] = "R2",
	[Enum.KeyCode.ButtonR3] = "R3",
	[Enum.KeyCode.DPadUp] = "D-Pad ↑",
	[Enum.KeyCode.DPadDown] = "D-Pad ↓",
	[Enum.KeyCode.DPadLeft] = "D-Pad ←",
	[Enum.KeyCode.DPadRight] = "D-Pad →",
	[Enum.KeyCode.Thumbstick1] = "L-Stick",
	[Enum.KeyCode.Thumbstick1Up] = "L-Stick ↑",
	[Enum.KeyCode.Thumbstick1Down] = "L-Stick ↓",
	[Enum.KeyCode.Thumbstick1Left] = "L-Stick ←",
	[Enum.KeyCode.Thumbstick1Right] = "L-Stick →",
	[Enum.KeyCode.Thumbstick2] = "R-Stick",
	[Enum.KeyCode.Thumbstick2Up] = "R-Stick ↑",
	[Enum.KeyCode.Thumbstick2Down] = "R-Stick ↓",
	[Enum.KeyCode.Thumbstick2Left] = "R-Stick ←",
	[Enum.KeyCode.Thumbstick2Right] = "R-Stick →",
}

local KEY_NAMES: {[Enum.KeyCode]: string} = {
	[Enum.KeyCode.LeftShift] = "Shift",
	[Enum.KeyCode.RightShift] = "Shift",
	[Enum.KeyCode.LeftControl] = "Ctrl",
	[Enum.KeyCode.LeftAlt] = "Alt",
	[Enum.KeyCode.MouseLeftButton] = "LMB",
	[Enum.KeyCode.MouseRightButton] = "RMB",
}

local function keyLabel(actionName: string, ctx: Instance, gamepad: boolean, fallback: string): string
	local a = ctx:FindFirstChild(actionName)
	if a and a:IsA("InputAction") then
		local b = a:FindFirstChild(if gamepad then "GamepadBinding" else "KeyboardBinding")
		if b and b:IsA("InputBinding") then
			local code = b.KeyCode
			if gamepad then
				local mapped = PAD_NAMES[code]
				if mapped then return mapped end
			else
				local mapped = KEY_NAMES[code]
				if mapped then return mapped end
			end
			local s = UserInputService:GetStringForKeyCode(code)
			if s ~= "" then return s end
			if code ~= Enum.KeyCode.Unknown then return code.Name end
		end
	end
	return fallback
end

type Row = {Action: string?, Ctx: Instance?, Key: string, PadKey: string, Text: string}

local SLED_ROWS: {Row} = {
	{Action = nil, Ctx = nil, Key = "W", PadKey = "L-Stick ↑", Text = "push off"},
	{Action = nil, Ctx = nil, Key = "A / D", PadKey = "L-Stick ←/→", Text = "steer"},
	{Action = nil, Ctx = nil, Key = "S", PadKey = "L-Stick ↓", Text = "brake"},
	{Action = nil, Ctx = nil, Key = "Space", PadKey = "A", Text = "jump"},
	{Action = "ResetSled", Ctx = sledCtx, Key = "R", PadKey = "Y", Text = "reset sled"},
	{Action = "EngineBoost", Ctx = sledCtx, Key = "Shift", PadKey = "L1", Text = "boost (with motor)"},
	{Action = "SledHorn", Ctx = playerCtx, Key = "H", PadKey = "D-Pad ↓", Text = "horn"},
}

local FOOT_ROWS: {Row} = {
	{Action = "GrabUse", Ctx = playerCtx, Key = "E", PadKey = "B", Text = "use, open, take part"},
	{Action = nil, Ctx = nil, Key = "LMB", PadKey = "X", Text = "grab, swing, shoot"},
	{Action = "DropItem", Ctx = playerCtx, Key = "G", PadKey = "Y", Text = "drop"},
	{Action = "AttachItem", Ctx = playerCtx, Key = "F", PadKey = "X", Text = "attach to the sled, install part"},
	{Action = "ReloadGun", Ctx = playerCtx, Key = "T", PadKey = "L1", Text = "reload"},
	{Action = nil, Ctx = nil, Key = "H", PadKey = "D-Pad ↓", Text = "repair a worn part"},
	{Action = "ToggleView", Ctx = playerCtx, Key = "V", PadKey = "L3", Text = "camera view"},
}

local sledCol = Instance.new("Frame")
sledCol.Name = "SledColumn"
sledCol.BackgroundTransparency = 1
sledCol.Position = UDim2.fromOffset(24, 68)
sledCol.Size = UDim2.fromOffset(370, 330)
sledCol.Parent = win

local footCol = Instance.new("Frame")
footCol.Name = "FootColumn"
footCol.BackgroundTransparency = 1
footCol.Position = UDim2.fromOffset(406, 68)
footCol.Size = UDim2.fromOffset(370, 330)
footCol.Parent = win

local modeLabel = Ui.label(win, "", 15, {
	Name = "InputModeLabel",
	Position = UDim2.fromOffset(24, 430),
	Size = UDim2.fromOffset(360, 24),
	TextColor3 = Ui.Colors.Gold,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local footer = Ui.label(win, "", 15, {
	Name = "ControlsFooter",
	Position = UDim2.fromOffset(372, 430),
	Size = UDim2.new(1, -396, 0, 24),
	TextColor3 = Ui.Colors.Grey,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local function addColumn(col: Frame, id: string, title: string, rows: {Row}, gamepad: boolean)
	local headY = 0
	local head = Ui.label(col, title, 22, {
		Name = id .. "Header",
		Position = UDim2.fromOffset(2, headY),
		Size = UDim2.fromOffset(360, 30),
		TextColor3 = Ui.Colors.Gold,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	head.Text = if gamepad then title .. "  ·  GAMEPAD" else title .. "  ·  KEYBOARD"
	for i, r in rows do
		local y = 38 + (i - 1) * 38
		local row = Instance.new("Frame")
		row.Name = ("%sRow%d"):format(id, i)
		row.BackgroundColor3 = Ui.Colors.Row
		row.BackgroundTransparency = 0.25
		row.BorderSizePixel = 0
		row.Position = UDim2.fromOffset(0, y)
		row.Size = UDim2.fromOffset(370, 34)
		row.Parent = col
		corner(row, 8)

		local keyPill = Ui.pill(row, UDim2.fromOffset(124, 24), UDim2.fromOffset(5, 5), Vector2.zero)
		keyPill.Name = "KeyPill"
		local keyText = if r.Action and r.Ctx then keyLabel(r.Action, r.Ctx :: Instance, gamepad, if gamepad then r.PadKey else r.Key)
			else if gamepad then r.PadKey else r.Key
		local key = Ui.label(keyPill, keyText, 15, {
			Name = "KeyLabel",
			TextColor3 = Ui.Colors.Gold,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local _ = key
		Ui.label(row, r.Text, 15, {
			Name = "ActionLabel",
			Position = UDim2.fromOffset(138, 0),
			Size = UDim2.fromOffset(226, 34),
			TextColor3 = Ui.Colors.White,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
end

local function clear(col: Frame)
	for _, c in col:GetChildren() do c:Destroy() end
end

local function rebuild()
	local pref = UserInputService.PreferredInput
	local gamepad = pref == Enum.PreferredInput.Gamepad
	clear(sledCol)
	clear(footCol)
	addColumn(sledCol, "Sled", "ON THE SLED", SLED_ROWS, gamepad)
	addColumn(footCol, "Foot", "ON FOOT", FOOT_ROWS, gamepad)
	if gamepad then
		modeLabel.Text = "Gamepad layout"
		footer.Text = "D-Pad → opens the menu"
	elseif pref == Enum.PreferredInput.Touch then
		modeLabel.Text = "Keyboard layout (touch controls on screen)"
		footer.Text = "Tap [M] Menu or use the menu button"
	else
		modeLabel.Text = "Keyboard & mouse layout"
		footer.Text = "M opens the menu"
	end
end

rebuild()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(rebuild)
