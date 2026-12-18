--!strict
-- Взаимодействие без стандартных плашек Roblox (E, H, F над предметом):
-- предмет обводится, а сбоку экрана плашка: клавиша и иконка действия, без текста.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(Shared:WaitForChild("Ui"))
local Outline = require(Shared:WaitForChild("Outline"))
local player = Players.LocalPlayer

-- стандартную плашку прячет стиль Custom; сама подсказка продолжает работать
local function strip(d: Instance)
	if d:IsA("ProximityPrompt") then d.Style = Enum.ProximityPromptStyle.Custom end
end
for _, d in workspace:GetDescendants() do strip(d) end
workspace.DescendantAdded:Connect(strip)

local gui = Instance.new("ScreenGui")
gui.Name = "InteractHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local list = Instance.new("Frame")
list.AnchorPoint = Vector2.new(1, 0.5)
list.Position = UDim2.new(1, -16, 0.5, 0) -- справа по центру
list.Size = UDim2.fromOffset(200, 0)
list.AutomaticSize = Enum.AutomaticSize.Y
list.BackgroundTransparency = 1
list.Parent = gui
local layout = Instance.new("UIListLayout")
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 8)
layout.Parent = list

type Row = { button: TextButton, bar: Frame, fill: Frame, outline: Outline.Outline, holdAt: number? }
local rows: {[ProximityPrompt]: Row} = {}

local function keyText(pr: ProximityPrompt): string
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then return "tap" end
	local code = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then pr.GamepadKeyCode else pr.KeyboardKeyCode
	local s = UserInputService:GetStringForKeyCode(code)
	return if s ~= "" then s else code.Name
end

-- что обводить: предмет целиком, если он небольшой; у саней только сама деталь
local function targetOf(pr: ProximityPrompt): Instance?
	local p = pr.Parent
	if p and p:IsA("Attachment") then p = p.Parent end
	if not p then return nil end
	local m = p.Parent
	if m and m:IsA("Model") and m ~= workspace then
		if m:FindFirstChildOfClass("Humanoid") then return m end
		if not m:FindFirstChildWhichIsA("VehicleSeat", true) and not m:FindFirstChildWhichIsA("Seat", true) then
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then n += 1 if n > 24 then break end end
			end
			if n <= 24 then return m end
		end
	end
	return p
end

-- иконка действия вместо текста (эмодзи — ключ картинки в Ui.icon)
local ICONS: {{string}} = {
	{"take", "🎒"}, {"shop", "✨"}, {"open", "📦"}, {"firewood", "🔥"}, {"warm", "🔥"},
	{"carry", "🤸"}, {"hitch", "🔗"}, {"install", "🔧"}, {"fix", "🔧"}, {"repair", "🔧"},
	{"upgrade", "⚙"}, {"drive", "🛷"}, {"sit", "🛷"}, {"fish", "🐟"}, {"look", "🔭"}, {"change", "🚀"},
}
local function iconOf(pr: ProximityPrompt): string?
	local t = string.lower(pr.ActionText)
	for _, e in ICONS do
		if string.find(t, e[1], 1, true) then return e[2] end
	end
	return nil
end
-- цена в ломе, если она есть в тексте действия («Fix (16 ⚙)»)
local function costOf(pr: ProximityPrompt): string?
	return string.match(pr.ActionText, "%((%d+)")
end

local function show(pr: ProximityPrompt)
	if rows[pr] then return end
	pr.Style = Enum.ProximityPromptStyle.Custom
	-- плашка: клавиша в «колпачке» и иконка действия
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(0, 44)
	b.AutomaticSize = Enum.AutomaticSize.X
	b.BackgroundColor3 = Color3.fromRGB(32, 74, 138)
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Text = ""
	b:SetAttribute("NoSkin", true)
	b.Parent = list
	local bCorner = Instance.new("UICorner"); bCorner.CornerRadius = UDim.new(0, 12); bCorner.Parent = b
	local bEdge = Instance.new("UIStroke"); bEdge.Thickness = 3; bEdge.Color = Color3.fromRGB(10, 22, 44)
	bEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bEdge.Parent = b
	local bPad = Instance.new("UIPadding"); bPad.PaddingLeft = UDim.new(0, 8); bPad.PaddingRight = UDim.new(0, 8); bPad.Parent = b
	local line = Instance.new("UIListLayout")
	line.FillDirection = Enum.FillDirection.Horizontal
	line.VerticalAlignment = Enum.VerticalAlignment.Center
	line.SortOrder = Enum.SortOrder.LayoutOrder
	line.Padding = UDim.new(0, 8)
	line.Parent = b
	local cap = Instance.new("TextLabel")
	cap.LayoutOrder = 1
	cap.Size = UDim2.fromOffset(28, 28)
	cap.AutomaticSize = Enum.AutomaticSize.X
	cap.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
	cap.BorderSizePixel = 0
	cap.Font = Enum.Font.FredokaOne
	cap.TextSize = 17
	cap.TextColor3 = Color3.fromRGB(10, 22, 44)
	cap.Text = keyText(pr)
	cap.Parent = b
	local capPad = Instance.new("UIPadding"); capPad.PaddingLeft = UDim.new(0, 6); capPad.PaddingRight = UDim.new(0, 6); capPad.Parent = cap
	local capCorner = Instance.new("UICorner"); capCorner.CornerRadius = UDim.new(0, 7); capCorner.Parent = cap
	local capEdge = Instance.new("UIStroke"); capEdge.Thickness = 2; capEdge.Color = Color3.fromRGB(10, 22, 44)
	capEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; capEdge.Parent = cap
	-- иконка действия; цена (число и шестерёнка) и запасной текст, если иконки нет
	local icon = Ui.icon(b, iconOf(pr) or "", {Size = UDim2.fromOffset(32, 32), LayoutOrder = 2})
	local cost = Instance.new("TextLabel")
	cost.LayoutOrder = 3
	cost.Size = UDim2.fromOffset(0, 28)
	cost.AutomaticSize = Enum.AutomaticSize.X
	cost.BackgroundTransparency = 1
	cost.Font = Enum.Font.FredokaOne
	cost.TextSize = 18
	cost.TextColor3 = Color3.fromRGB(255, 226, 140)
	cost.Parent = b
	local costIcon = Ui.icon(b, "⚙", {Size = UDim2.fromOffset(22, 22), LayoutOrder = 4})
	local function refresh()
		local em = iconOf(pr)
		local c = costOf(pr)
		icon.Visible = em ~= nil
		if em then
			local fresh = Ui.icon(b, em, {Size = UDim2.fromOffset(32, 32), LayoutOrder = 2})
			icon:Destroy(); icon = fresh
		end
		-- нет иконки для действия: показать его словом, чтобы подсказка не была пустой
		cost.Text = if c then c elseif em then "" else pr.ActionText
		cost.Visible = cost.Text ~= ""
		costIcon.Visible = c ~= nil
	end
	refresh()
	-- полоска удержания под колпачком
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 1, 2)
	bar.Size = UDim2.new(1, 12, 0, 5)
	bar.BackgroundColor3 = Color3.fromRGB(10, 22, 44)
	bar.BackgroundTransparency = 0.3
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar:SetAttribute("NoSkin", true)
	bar.Parent = cap
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 196, 0)
	fill.BorderSizePixel = 0
	fill:SetAttribute("NoSkin", true)
	fill.Parent = bar
	-- касание и геймпад без курсора: нажать на строку
	b.InputBegan:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then pr:InputHoldBegin() end
	end)
	b.InputEnded:Connect(function(io)
		if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then pr:InputHoldEnd() end
	end)
	local o = Outline.new(Color3.new(1, 1, 1), 0.03)
	o:set(targetOf(pr))
	local row: Row = { button = b, bar = bar, fill = fill, outline = o, holdAt = nil }
	rows[pr] = row
	pr:GetPropertyChangedSignal("ActionText"):Connect(function()
		if rows[pr] == row then refresh() end
	end)
end

local function hide(pr: ProximityPrompt)
	local row = rows[pr]
	if not row then return end
	rows[pr] = nil
	row.outline:set(nil)
	row.button:Destroy()
end

ProximityPromptService.PromptShown:Connect(show)
ProximityPromptService.PromptHidden:Connect(hide)
ProximityPromptService.PromptButtonHoldBegan:Connect(function(pr)
	local row = rows[pr]
	if row then row.holdAt = os.clock() end
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function(pr)
	local row = rows[pr]
	if row then row.holdAt = nil end
end)

RunService.RenderStepped:Connect(function()
	gui.Enabled = not player:GetAttribute("MenuOpen")
	for pr, row in rows do
		if not pr.Parent then hide(pr) continue end
		local k = if row.holdAt and pr.HoldDuration > 0 then math.clamp((os.clock() - row.holdAt) / pr.HoldDuration, 0, 1) else 0
		row.bar.Visible = k > 0
		row.fill.Size = UDim2.fromScale(k, 1)
	end
	-- точка прицела подрастает, когда есть с чем взаимодействовать
	player:SetAttribute("CanInteract", next(rows) ~= nil)
end)
