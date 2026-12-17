--!strict
-- GUI-3: окно CONTROLS. Клавиши берутся из InputAction, где действие есть; иначе — подпись ТЗ.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")

local gui = Instance.new("ScreenGui")
gui.Name = "ControlsGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "CONTROLS", {Name = "ControlsWindow", Width = 720, Height = 470})

local function keyOf(actionName: string, fallback: string, gamepad: boolean?): string
	local a = ctx:FindFirstChild(actionName)
	if a and a:IsA("InputAction") then
		local b = a:FindFirstChild(if gamepad then "GamepadBinding" else "KeyboardBinding")
		if b and b:IsA("InputBinding") then
			if b.KeyCode == Enum.KeyCode.MouseLeftButton then return "LMB" end
			local s = UserInputService:GetStringForKeyCode(b.KeyCode)
			if s ~= "" then return s end
			return b.KeyCode.Name
		end
	end
	return fallback
end

local function column(title: string, x: number, rows: {{string, string}})
	local head = Ui.label(win, title, 22, {
		Name = title:gsub("%s", "") .. "Header",
		Position = UDim2.fromOffset(x, 56),
		Size = UDim2.fromOffset(320, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Ui.Colors.Gold,
	})
	local _ = head
	for i, r in rows do
		Ui.label(win, r[1] .. "  —  " .. r[2], 17, {
			Position = UDim2.fromOffset(x, 94 + (i - 1) * 34),
			Size = UDim2.fromOffset(330, 28),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Ui.Colors.White,
		})
	end
end

local sledRows = {
	{ keyOf("Push", "W") .. " / Stick ↑", "push off" },
	{"A D / Stick ← →", "steer"},
	{"S / Stick ↓", "brake"},
	{"Space / A", "jump"},
	{keyOf("ResetSled", "R") .. " / Y", "reset sled"},
	{"Shift / R2", "boost (with motor)"},
	{keyOf("SledHorn", "H") .. " / D-Pad ↓", "horn"},
}

local footRows = {
	{keyOf("GrabUse", "E") .. " / B", "use, open, take part"},
	{"LMB / X", "grab, swing, shoot"},
	{keyOf("DropItem", "G") .. " / Y", "drop"},
	{keyOf("AttachItem", "F") .. " / X", "attach, install part"},
	{keyOf("ReloadGun", "T") .. " / L1", "reload"},
	{"H / D-Pad ↓", "repair a worn part"},
	{keyOf("ToggleView", "V") .. " / L3", "camera view"},
}

column("ON THE SLED", 24, sledRows)
column("ON FOOT", 372, footRows)

Ui.label(win, "Keyboard / Gamepad. M opens the menu.", 14, {
	Position = UDim2.fromOffset(24, 430),
	Size = UDim2.new(1, -48, 0, 22),
	TextColor3 = Ui.Colors.Grey,
	TextXAlignment = Enum.TextXAlignment.Left,
})
