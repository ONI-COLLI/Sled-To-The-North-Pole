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
local pillLabel = Ui.label(pill, "", 16, {Name = "MenuLabel"})
local function refreshPillText()
	local key = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "D-Pad →" else "M"
	pillLabel.Text = ("[%s] Menu"):format(key)
end
refreshPillText()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshPillText)

local win = Ui.window(gui, "MENU", {Name = "MenuWindow", Width = 360, Height = 360})

-- Заглушки нужны, пока GUI-3/GUI-4 не добавлены. Если настоящее окно с таким
-- именем уже есть в PlayerGui, меню открывает его, а не заглушку.
local function makeStub(name: string, title: string, note: string): Frame
	local stub = Ui.window(gui, title, {Name = name, Width = 420, Height = 360})
	Ui.label(stub, note, 16, {Position = UDim2.fromOffset(0, 72), TextColor3 = Ui.Colors.Grey})
	return stub
end
local controlsStub = makeStub("ControlsStub", "CONTROLS", "Controls window (GUI-3)")
local settingsStub = makeStub("SettingsStub", "SETTINGS", "Settings window (GUI-4)")

local function findWindow(name: string): Frame?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then return nil end
	for _, d in playerGui:GetDescendants() do
		if d:IsA("Frame") and d.Name == name and d:GetAttribute("Menu") == true then
			return d
		end
	end
	return nil
end

local function openReplacement(name: string, stub: Frame)
	local real = findWindow(name)
	if real then
		local parent = real.Parent
		if parent and parent:IsA("ScreenGui") then
			Ui.openWindow(parent, real)
		else
			Ui.openWindow(gui, real)
		end
	else
		Ui.openWindow(gui, stub)
	end
end

local function addButton(name: string, text: string, color: Color3, y: number, fn: () -> ()): TextButton
	local b = Ui.button(win, text, color, {
		Name = name,
		Size = UDim2.fromOffset(280, 48),
		Position = UDim2.fromOffset(40, y),
	})
	b.Activated:Connect(fn)
	return b
end

addButton("ResumeButton", "Resume", Ui.Colors.Green, 64, function()
	win.Visible = false
end)
addButton("ControlsButton", "Controls", Ui.Colors.Blue, 120, function()
	openReplacement("ControlsWindow", controlsStub)
end)
addButton("SettingsButton", "Settings", Ui.Colors.Blue, 176, function()
	openReplacement("SettingsWindow", settingsStub)
end)
local inviteBtn = addButton("InviteButton", "Invite friends", Ui.Colors.Gold, 232, function()
	pcall(function()
		SocialService:PromptGameInvite(player)
	end)
end)

task.spawn(function()
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not ok or not can then
		inviteBtn.Visible = false
	end
end)

-- Input Action System: M на клавиатуре, крестовина вправо на геймпаде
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
	-- M всегда приводит к меню: закрывает открытое меню или заменяет им другое окно.
	if win.Visible then
		win.Visible = false
	else
		Ui.openWindow(gui, win)
	end
end)

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local pillVisible = char ~= nil and not char:GetAttribute("Ragdolled")
	pill.Visible = pillVisible and not Ui.isMenuOpen()
end)
