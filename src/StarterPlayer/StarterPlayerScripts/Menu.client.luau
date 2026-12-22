--!strict
-- GUI-2: меню на M / крестовине вправо. Игра не останавливается; окно получает Menu = true.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "MenuGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local pill = Ui.pill(gui, UDim2.fromOffset(126, 34), UDim2.new(0, 16, 1, -16), Vector2.new(0, 1))
pill.Name = "MenuPill"
local pillLabel = Ui.label(pill, "[M] Menu", 16, {Name = "MenuLabel"})
local function refreshPillText()
	local key = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "D-Pad →" else "M"
	pillLabel.Text = ("[%s] Menu"):format(key)
end
refreshPillText()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshPillText)

local win = Ui.window(gui, "MENU", {Name = "MenuWindow", Width = 360, Height = 360})
local controlsWin = Ui.window(gui, "CONTROLS", {Name = "ControlsWindow", Width = 420, Height = 360})
Ui.label(controlsWin, "Controls window (GUI-3)", 16, {Position = UDim2.fromOffset(0, 70), TextColor3 = Ui.Colors.Grey})
local settingsWin = Ui.window(gui, "SETTINGS", {Name = "SettingsWindow", Width = 420, Height = 360})
Ui.label(settingsWin, "Settings window (GUI-4)", 16, {Position = UDim2.fromOffset(0, 70), TextColor3 = Ui.Colors.Grey})

local function addButton(text: string, color: Color3, y: number, fn: () -> ()): TextButton
	local b = Ui.button(win, text, color, {
		Size = UDim2.fromOffset(280, 48),
		Position = UDim2.fromOffset(40, y),
	})
	b.Activated:Connect(fn)
	return b
end

addButton("Resume", Ui.Colors.Green, 64, function()
	win.Visible = false
end)
addButton("Controls", Ui.Colors.Blue, 120, function()
	Ui.openWindow(gui, controlsWin)
end)
addButton("Settings", Ui.Colors.Blue, 176, function()
	Ui.openWindow(gui, settingsWin)
end)
local inviteBtn = addButton("Invite friends", Ui.Colors.Gold, 232, function()
	pcall(function()
		SocialService:PromptGameInvite(player)
	end)
end)
inviteBtn.Name = "InviteButton"

task.spawn(function()
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not ok or not can then
		inviteBtn.Visible = false
	end
end)

local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local action = ctx:FindFirstChild("ToggleMenu")
if not action or not action:IsA("InputAction") then
	action = Instance.new("InputAction")
	action.Name = "ToggleMenu"
	action.Parent = ctx
	local kb = Instance.new("InputBinding")
	kb.Name = "KeyboardBinding"
	kb.KeyCode = Enum.KeyCode.M
	kb.Parent = action
	local gp = Instance.new("InputBinding")
	gp.Name = "GamepadBinding"
	gp.KeyCode = Enum.KeyCode.DPadRight
	gp.Parent = action
end
;(action :: InputAction).Pressed:Connect(function()
	if win.Visible or controlsWin.Visible or settingsWin.Visible then
		Ui.closeAll()
	else
		Ui.openWindow(gui, win)
	end
end)

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local pillVisible = char ~= nil and not char:GetAttribute("Ragdolled")
	pill.Visible = false -- кнопки меню на экране нет (по просьбе владельца): меню открывается на M / крестовине
	local _ = pillVisible
end)