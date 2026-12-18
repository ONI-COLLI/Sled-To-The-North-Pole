--!strict
-- GUI-9: окно START POINT. Список и выбор — с сервера (RemoteFunction GetStartOptions,
-- RemoteEvent SetStartStage); пока серверных Remote нет, окно открывается только по
-- атрибуту OpensUI="StartWindow" или для проверки через workspace.DebugStartWindow и
-- показывает тестовые данные. Текущую циклическую табличку StartPicker не перехватываем.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui = Instance.new("ScreenGui")
gui.Name = "StartGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "START POINT", {Name = "StartWindow", Width = 460, Height = 430})

local list = Instance.new("ScrollingFrame")
list.Name = "StartList"
list.Position = UDim2.fromOffset(24, 68)
list.Size = UDim2.new(1, -48, 1, -132)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ClipsDescendants = true
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 4
list.ScrollBarImageColor3 = Ui.Colors.Grey
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.Parent = win

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local hint = Ui.label(win, "", 14, {
	Name = "StartHint",
	Position = UDim2.new(0, 16, 1, -46),
	Size = UDim2.new(1, -32, 0, 24),
	TextColor3 = Ui.Colors.Grey,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

type Option = {stage: number, label: string, unlocked: boolean}
local TEST_OPTIONS: {Option} = {
	{stage = 1, label = "Start · 0 km", unlocked = true},
	{stage = 4, label = "Camp 3 · 10 km", unlocked = true},
	{stage = 7, label = "Reach Camp 6", unlocked = false},
}
local options: {Option} = TEST_OPTIONS
local selected = 1

local function render()
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for i, opt in options do
		local unlocked = opt.unlocked == true
		local text = if unlocked then opt.label else ("Reach Camp %d"):format(opt.stage - 1)
		local color = if not unlocked then Ui.Colors.Dark elseif opt.stage == selected then Ui.Colors.Green else Ui.Colors.Blue
		local b = Ui.button(list, text, color, {
			Name = "Start_" .. opt.stage,
			Size = UDim2.new(1, -10, 0, 48),
			LayoutOrder = i,
			TextSize = 19,
		})
		if not unlocked then
			b.TextColor3 = Ui.Colors.Grey
			b.AutoButtonColor = false
		end
		if opt.stage == selected and unlocked then
			b.Text = "✓ " .. text
		end
		b.Activated:Connect(function()
			if not unlocked then return end
			local setter = Remotes:FindFirstChild("SetStartStage")
			if setter and setter:IsA("RemoteEvent") then
				setter:FireServer(opt.stage)
			end
			selected = opt.stage
			render()
		end)
	end
end

local function refreshFromServer(allowTest: boolean)
	local getter = Remotes:FindFirstChild("GetStartOptions")
	if getter and getter:IsA("RemoteFunction") then
		local ok, res = pcall(function() return getter:InvokeServer() end)
		if ok and type(res) == "table" and type(res.options) == "table" and #res.options > 0 then
			local parsed: {Option} = {}
			for _, o in res.options do
				if type(o) == "table" and tonumber(o.stage) then
					table.insert(parsed, {
						stage = tonumber(o.stage) :: number,
						label = tostring(o.label or ("Camp " .. tostring((tonumber(o.stage) :: number) - 1))),
						unlocked = o.unlocked == true,
					})
				end
			end
			if #parsed > 0 then
				options = parsed
				selected = tonumber(res.selected) or parsed[1].stage
				hint.Text = ""
				render()
				return
			end
		end
	end
	if allowTest then
		options = TEST_OPTIONS
		selected = 1
		hint.Text = "Test data: server selection is not connected yet"
		render()
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local opens = prompt:GetAttribute("OpensUI") == "StartWindow"
	local hasServer = Remotes:FindFirstChild("GetStartOptions") ~= nil
	local startPrompt = prompt.ObjectText == "Start point"
	if opens or (startPrompt and hasServer) then
		refreshFromServer(opens)
		Ui.openWindow(gui, win)
	end
end)

-- Проверка окна без сервера: workspace:SetAttribute("DebugStartWindow", true) в Studio.
local lastDebug = false
workspace:GetAttributeChangedSignal("DebugStartWindow"):Connect(function()
	local on = workspace:GetAttribute("DebugStartWindow") == true
	if on and not lastDebug then
		refreshFromServer(true)
		Ui.openWindow(gui, win)
	end
	lastDebug = on
end)
if workspace:GetAttribute("DebugStartWindow") == true then
	refreshFromServer(true)
end
render()
