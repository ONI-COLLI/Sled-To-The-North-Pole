--!strict
-- GUI-4: окно SETTINGS. Атрибуты ставит клиент себе; чтение — в SledAudio/SledController/Tutorial (Opus).
-- Hide HUD прячет все ScreenGui, кроме окон и прицела; крестик в PropHud остаётся.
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

local win = Ui.window(gui, "SETTINGS", {Name = "SettingsWindow", Width = 500, Height = 510})

local DEFAULTS: {[string]: any} = {
	Set_Volume = 100,
	Set_Shake = true,
	Set_Fov = 70,
	Set_Tips = true,
	Set_HideHud = false,
}
for k, v in DEFAULTS do
	if player:GetAttribute(k) == nil then player:SetAttribute(k, v) end
end

local function corner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addRow(y: number, title: string, rowName: string): Frame
	local row = Instance.new("Frame")
	row.Name = rowName
	row.BackgroundColor3 = Ui.Colors.Row
	row.BackgroundTransparency = 0.25
	row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(16, y)
	row.Size = UDim2.new(1, -32, 0, 58)
	row.Parent = win
	corner(row, 10)
	Ui.label(row, title, 19, {
		Name = "Title",
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.fromOffset(164, 58),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	return row
end

local function makeToggle(y: number, title: string, attr: string, rowName: string): () -> ()
	local row = addRow(y, title, rowName)
	local b = Ui.button(row, "ON", Ui.Colors.Green, {
		Name = attr .. "Toggle",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(104, 44),
		TextSize = 17,
	})
	local hovered = false
	local function paint()
		local on = player:GetAttribute(attr) == true
		local c = if on then Ui.Colors.Green else Ui.Colors.Dark
		b.Text = if on then "ON" else "OFF"
		b.TextColor3 = if on then Ui.Colors.White else Ui.Colors.Grey
		b.BackgroundColor3 = if hovered then c:Lerp(Color3.new(1, 1, 1), 0.15) else c
	end
	local function refresh()
		paint()
	end
	-- Ui.button помнит исходный цвет при MouseLeave; перекрашиваем после него.
	b.MouseEnter:Connect(function()
		hovered = true
		paint()
	end)
	b.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	b.Activated:Connect(function()
		player:SetAttribute(attr, not (player:GetAttribute(attr) == true))
		paint()
	end)
	player:GetAttributeChangedSignal(attr):Connect(paint)
	paint()
	return refresh
end

local function makeSlider(y: number, title: string, attr: string, lo: number, hi: number, rowName: string): () -> ()
	local row = addRow(y, title, rowName)
	local val = Ui.label(row, "", 19, {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(68, 44),
		TextColor3 = Ui.Colors.Gold,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(1, -244, 0.5, 0)
	track.Size = UDim2.fromOffset(160, 14)
	track.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	track.BorderSizePixel = 0
	track.Parent = row
	corner(track, 7)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Ui.Colors.Blue
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	corner(fill, 7)
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(26, 26)
	knob.BackgroundColor3 = Ui.Colors.White
	knob.BorderSizePixel = 0
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.Parent = track
	corner(knob, 13)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(12, 12)
	ring.BackgroundColor3 = Ui.Colors.Blue
	ring.BorderSizePixel = 0
	ring.Parent = knob
	corner(ring, 6)

	local dragging = false

	local function applyAlpha(alpha: number)
		alpha = math.clamp(alpha, 0, 1)
		local v = math.floor(lo + (hi - lo) * alpha + 0.5)
		player:SetAttribute(attr, v)
		local frac = (v - lo) / (hi - lo)
		fill.Size = UDim2.fromScale(frac, 1)
		knob.Position = UDim2.fromScale(frac, 0.5)
		val.Text = tostring(v)
	end

	local function applyX(x: number)
		local left = track.AbsolutePosition.X
		local w = math.max(track.AbsoluteSize.X, 1)
		applyAlpha((x - left) / w)
	end

	local function refresh()
		local v = tonumber(player:GetAttribute(attr)) or lo
		local frac = math.clamp((v - lo) / (hi - lo), 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		knob.Position = UDim2.fromScale(frac, 0.5)
		val.Text = tostring(math.floor(v + 0.5))
	end

	local function begin(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			applyX(input.Position.X)
		end
	end
	track.InputBegan:Connect(begin)
	knob.InputBegan:Connect(begin)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			applyX(UserInputService:GetMouseLocation().X)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			applyX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	player:GetAttributeChangedSignal(attr):Connect(function()
		if not dragging then refresh() end
	end)
	refresh()
	return refresh
end

local refreshers: {() -> ()} = {}
table.insert(refreshers, makeSlider(64, "Sound", "Set_Volume", 0, 100, "SoundRow"))
table.insert(refreshers, makeToggle(130, "Camera shake", "Set_Shake", "ShakeRow"))
table.insert(refreshers, makeSlider(196, "Field of view", "Set_Fov", 60, 90, "FovRow"))
table.insert(refreshers, makeToggle(262, "Tips", "Set_Tips", "TipsRow"))
table.insert(refreshers, makeToggle(328, "Hide HUD", "Set_HideHud", "HideHudRow"))

local reset = Ui.button(win, "Reset to default", Ui.Colors.Blue, {
	Name = "ResetButton",
	Position = UDim2.fromOffset(40, 418),
	Size = UDim2.new(1, -80, 0, 48),
	TextSize = 21,
})
reset.Activated:Connect(function()
	for k, v in DEFAULTS do player:SetAttribute(k, v) end
	for _, f in refreshers do f() end
end)

Ui.label(win, "Menu stays on M. Reset applies to this run.", 14, {
	Name = "SettingsHint",
	Position = UDim2.new(0, 0, 1, -36),
	Size = UDim2.new(1, 0, 0, 22),
	TextColor3 = Ui.Colors.Grey,
	TextXAlignment = Enum.TextXAlignment.Center,
})

---------------------------------------------------------------- Hide HUD
local WHITELIST: {[string]: boolean} = {
	MenuGui = true,
	ControlsGui = true,
	SettingsGui = true,
	ResultsGui = true,
	StartGui = true,
}
local hiddenGuis: {[ScreenGui]: boolean} = {}
local hiddenChildren: {[GuiObject]: boolean} = {}

-- PropHud (Opus) держит и прицел, и подсказки в одном ScreenGui. Прицел — маленький
-- полупрозрачный квадрат 6x6 в центре. Остальные дети PropHud прячем по одному.
local function isCrosshair(g: GuiObject): boolean
	return g.Name == "Crosshair" or g:GetAttribute("NoSkin") == true or (
		g:IsA("Frame")
		and g.AnchorPoint == Vector2.new(0.5, 0.5)
		and g.Position == UDim2.fromScale(0.5, 0.5)
		and g.Size == UDim2.fromOffset(6, 6)
	)
end

local function applyHideHud()
	local hide = player:GetAttribute("Set_HideHud") == true
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return end
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and not WHITELIST[g.Name] then
			if g.Name == "PropHud" then
				for _, ch in g:GetChildren() do
					if ch:IsA("GuiObject") and not isCrosshair(ch) then
						if hide then
							if ch.Visible then
								ch.Visible = false
								hiddenChildren[ch] = true
							end
						elseif hiddenChildren[ch] then
							ch.Visible = true
							hiddenChildren[ch] = nil
						end
					end
				end
			elseif hide then
				if g.Enabled then
					g.Enabled = false
					hiddenGuis[g] = true
				end
			elseif hiddenGuis[g] then
				g.Enabled = true
				hiddenGuis[g] = nil
			end
		end
	end
	if not hide then
		for g in hiddenGuis do
			if g.Parent then g.Enabled = true end
		end
		table.clear(hiddenGuis)
		for ch in hiddenChildren do
			if ch.Parent then ch.Visible = true end
		end
		table.clear(hiddenChildren)
	end
end

RunService.Heartbeat:Connect(applyHideHud)
player:GetAttributeChangedSignal("Set_HideHud"):Connect(applyHideHud)
