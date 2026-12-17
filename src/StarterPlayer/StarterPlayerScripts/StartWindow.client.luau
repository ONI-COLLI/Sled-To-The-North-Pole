--!strict
-- GUI-9: окно START POINT. Пока сервер не отдаёт список, показывает тестовые данные.
-- Серверная часть (Opus): RemoteFunction GetStartOptions, RemoteEvent SetStartStage, OpensUI="StartWindow" на StartPicker.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui = Instance.new("ScreenGui")
gui.Name = "StartGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "START POINT", {Name = "StartWindow", Width = 440, Height = 420})
local list = Instance.new("Frame")
list.Position = UDim2.fromOffset(24, 64)
list.Size = UDim2.new(1, -48, 0, 300)
list.BackgroundTransparency = 1
list.Parent = win
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.Parent = list
local hint = Ui.label(win, "Test data: server selection is not connected yet", 13, {
	Position = UDim2.fromOffset(0, 376),
	Size = UDim2.new(1, 0, 0, 20),
	TextColor3 = Ui.Colors.Grey,
})

type Option = {stage: number, label: string, unlocked: boolean}
local options: {Option} = {
	{stage = 1, label = "Camp 1 · 0 km", unlocked = true},
	{stage = 4, label = "Camp 3 · 10 km", unlocked = true},
	{stage = 7, label = "Camp 6 · 22 km", unlocked = false},
}
local selected = 1

local function render()
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for _, opt in options do
		local color = if not opt.unlocked then Ui.Colors.Dark elseif opt.stage == selected then Ui.Colors.Green else Ui.Colors.Blue
		local b = Ui.button(list, if opt.unlocked then opt.label else ("Reach Camp %d"):format(opt.stage - 1), color, {
			Name = "Start_" .. opt.stage,
			Size = UDim2.new(1, 0, 0, 46),
			TextSize = 18,
		})
		if not opt.unlocked then
			b.TextColor3 = Ui.Colors.Grey
			b.AutoButtonColor = false
		end
		b.Activated:Connect(function()
			if not opt.unlocked then return end
			local setter = Remotes:FindFirstChild("SetStartStage")
			if setter and setter:IsA("RemoteEvent") then
				setter:FireServer(opt.stage)
			else
				selected = opt.stage
				render()
			end
		end)
	end
end

local function refreshFromServer()
	local getter = Remotes:FindFirstChild("GetStartOptions")
	if getter and getter:IsA("RemoteFunction") then
		local ok, res = pcall(function() return getter:InvokeServer() end)
		if ok and type(res) == "table" and type(res.options) == "table" then
			options = res.options
			selected = tonumber(res.selected) or 1
			hint.Text = ""
			render()
			return
		end
	end
	render()
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensUI") == "StartWindow" or prompt.ObjectText == "Start point" then
		refreshFromServer()
		Ui.openWindow(gui, win)
	end
end)
