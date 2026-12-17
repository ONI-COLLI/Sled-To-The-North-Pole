--!strict
-- GUI-4: окно SETTINGS. Атрибуты ставит клиент себе; чтение — в SledAudio/SledController/Tutorial (Opus).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "SettingsGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "SETTINGS", {Name = "SettingsWindow", Width = 460, Height = 520})

local DEFAULTS = { Set_Volume = 100, Set_Shake = true, Set_Fov = 70, Set_Tips = true, Set_HideHud = false }
for k, v in DEFAULTS do
	if player:GetAttribute(k) == nil then player:SetAttribute(k, v) end
end

local function addRow(y: number, title: string): Frame
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Ui.Colors.Row
	row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(16, y)
	row.Size = UDim2.new(1, -32, 0, 56)
	row.Parent = win
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = row
	Ui.label(row, title, 18, {Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(180, 56), TextXAlignment = Enum.TextXAlignment.Left})
	return row
end

local function makeToggle(y: number, title: string, attr: string)
	local row = addRow(y, title)
	local b = Ui.button(row, "ON", Ui.Colors.Green, {
		Name = attr .. "Toggle",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(110, 40),
		TextSize = 17,
	})
	local function refresh()
		local on = player:GetAttribute(attr) == true
		b.Text = if on then "ON" else "OFF"
		b.BackgroundColor3 = if on then Ui.Colors.Green else Ui.Colors.Dark
	end
	b.Activated:Connect(function()
		player:SetAttribute(attr, not (player:GetAttribute(attr) == true))
		refresh()
	end)
	refresh()
	return refresh
end

local function makeSlider(y: number, title: string, attr: string, lo: number, hi: number)
	local row = addRow(y, title)
	local val = Ui.label(row, "", 18, {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(56, 40), TextXAlignment = Enum.TextXAlignment.Right})
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(1, 0.5)
	track.Position = UDim2.new(1, -76, 0.5, 0)
	track.Size = UDim2.fromOffset(180, 14)
	track.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	track.BorderSizePixel = 0
	track.Parent = row
	local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(0, 7); tc.Parent = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Ui.Colors.Blue
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(0, 7); fc.Parent = fill
	local dragging = false

	local function apply(alpha: number)
		alpha = math.clamp(alpha, 0, 1)
		local v = math.floor(lo + (hi - lo) * alpha + 0.5)
		player:SetAttribute(attr, v)
		fill.Size = UDim2.fromScale((v - lo) / (hi - lo), 1)
		val.Text = tostring(v)
	end
	local function setFromX(x: number)
		local left = track.AbsolutePosition.X
		local w = math.max(track.AbsoluteSize.X, 1)
		apply((x - left) / w)
	end
	local function refresh()
		local v = (player:GetAttribute(attr) :: number?) or lo
		apply((v - lo) / (hi - lo))
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				setFromX(UserInputService:GetMouseLocation().X)
			else
				setFromX(input.Position.X)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	refresh()
	return refresh
end

local refreshers: {() -> ()} = {}
table.insert(refreshers, makeSlider(64, "Sound", "Set_Volume", 0, 100))
table.insert(refreshers, makeToggle(128, "Camera shake", "Set_Shake"))
table.insert(refreshers, makeSlider(192, "Field of view", "Set_Fov", 60, 90))
table.insert(refreshers, makeToggle(256, "Tips", "Set_Tips"))
table.insert(refreshers, makeToggle(320, "Hide HUD", "Set_HideHud"))

local reset = Ui.button(win, "Reset to default", Ui.Colors.Blue, {
	Name = "ResetButton",
	Position = UDim2.fromOffset(40, 400),
	Size = UDim2.fromOffset(380, 46),
})
reset.Activated:Connect(function()
	for k, v in DEFAULTS do player:SetAttribute(k, v) end
	for _, f in refreshers do f() end
end)

-- Hide HUD: прячем все ScreenGui, кроме меню/окон и прицела (прицел — не ScreenGui)
local WHITELIST = { MenuGui = true, ControlsGui = true, SettingsGui = true, ResultsGui = true, StartGui = true }
local hiddenByUs: {[ScreenGui]: boolean} = {}
RunService.Heartbeat:Connect(function()
	local hide = player:GetAttribute("Set_HideHud") == true
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return end
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and not WHITELIST[g.Name] then
			if hide then
				if g.Enabled then
					g.Enabled = false
					hiddenByUs[g] = true
				end
			elseif hiddenByUs[g] then
				g.Enabled = true
				hiddenByUs[g] = nil
			end
		end
	end
	if not hide and next(hiddenByUs) ~= nil then
		for g in hiddenByUs do
			if g.Parent then g.Enabled = true end
		end
		table.clear(hiddenByUs)
	end
end)
