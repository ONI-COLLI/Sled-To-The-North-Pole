--!strict
-- M9: магазин деталей саней. Открывается кнопкой в окне верстака (RunHud);
-- покупка на сервере через Remotes.BuyPart, клиент показывает цены и результат.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
if not PARTS.Enabled or not L.Enabled then return end

local buy = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BuyPart") :: RemoteFunction
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RunHud")
local bench = hud:WaitForChild("Workbench") :: Frame
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))

local WHITE, GREY, ORANGE = Color3.new(1, 1, 1), Color3.fromRGB(176, 190, 197), Color3.fromRGB(255, 160, 0)

local function corner(p: Instance, px: number)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, px); c.Parent = p
end
local function label(parent: Instance, text: string, size: number, color: Color3, pos: UDim2, sz: UDim2, left: boolean?): TextLabel
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Font = Enum.Font.FredokaOne
	l.Text = text; l.TextSize = size; l.TextColor3 = color; l.Position = pos; l.Size = sz
	if left then l.TextXAlignment = Enum.TextXAlignment.Left end
	l.Parent = parent
	return l
end
local function button(parent: Instance, text: string, color: Color3, pos: UDim2, sz: UDim2): TextButton
	local b = Instance.new("TextButton"); b.Font = Enum.Font.FredokaOne; b.TextSize = 20; b.TextColor3 = WHITE
	b.Text = text; b.BackgroundColor3 = color; b.Position = pos; b.Size = sz
	corner(b, 12); b.Parent = parent
	return b
end

local ids = {}
for _, id in L.LaunchSet do if (L.ShopCost :: {[string]: number})[id] then table.insert(ids, id) end end

local panel = Instance.new("Frame"); panel.Name = "PartsShop"
panel.AnchorPoint = Vector2.new(0.5, 0.5); panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(480, math.min(112 + #ids * 66, 560))
panel.BackgroundColor3 = Color3.fromRGB(30, 42, 56); panel.BackgroundTransparency = 0.05; panel.BorderSizePixel = 0
panel.Visible = false
panel:SetAttribute("Menu", true) -- освобождает курсор (ViewCamera)
corner(panel, 20)
label(panel, "SLED PARTS", 26, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 44))
local scrapLabel = label(panel, "", 16, GREY, UDim2.fromOffset(0, 40), UDim2.new(1, 0, 0, 20))
local status = label(panel, "", 16, Color3.fromRGB(255, 193, 7), UDim2.new(0, 0, 1, -34), UDim2.new(1, 0, 0, 26))
local close = button(panel, "X", Color3.fromRGB(198, 40, 40), UDim2.new(1, -54, 0, 6), UDim2.fromOffset(46, 46))

local buttons: {[string]: TextButton} = {}
local function refresh()
	local scrap = (info:GetAttribute("Scrap") :: number?) or 0
	scrapLabel.Text = ("Team scrap: %d"):format(scrap)
	local sled = workspace:FindFirstChild("Sled")
	for id, b in buttons do
		local slot = PARTS[id].Slot
		local cost = (L.ShopCost :: {[string]: number})[id]
		local has = sled ~= nil and sled:GetAttribute("Slot_" .. slot) == id and ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) >= 100
		Ui.setText(b, if has then "Installed" else ("⚙ %d"):format(cost))
		b.AutoButtonColor = not has
		b.BackgroundColor3 = if has then Color3.fromRGB(67, 160, 71) elseif scrap >= cost then ORANGE else Color3.fromRGB(96, 110, 125)
	end
end

local busy = false
-- список прокручивается: окно не выше 560 и влезает в 720 при любом числе деталей
local list = Instance.new("ScrollingFrame")
list.Name = "PartsList"
list.Position = UDim2.fromOffset(16, 68)
list.Size = UDim2.new(1, -32, 1, -116)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = Color3.fromRGB(176, 190, 197)
list.CanvasSize = UDim2.fromOffset(0, math.max(0, #ids * 66 - 8))
list.Parent = panel
for i, id in ids do
	local def = PARTS[id]
	local row = Instance.new("Frame"); row.BackgroundColor3 = Color3.fromRGB(44, 60, 78); row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(0, (i - 1) * 66); row.Size = UDim2.new(1, -12, 0, 58)
	corner(row, 10); row.Parent = list
	Ui.icon(row, def.Icon, {Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(8, 8)})
	label(row, def.Title, 20, WHITE, UDim2.fromOffset(58, 5), UDim2.new(1, -270, 0, 26), true)
	local slot = label(row, def.Slot or "", 13, GREY, UDim2.new(1, -134, 0, 5), UDim2.fromOffset(70, 22))
	slot.Name = "SlotLabel"; slot.AnchorPoint = Vector2.new(1, 0); slot.TextXAlignment = Enum.TextXAlignment.Right
	label(row, def.Text, 14, GREY, UDim2.fromOffset(58, 31), UDim2.new(1, -190, 0, 20), true)
	local b = button(row, "", ORANGE, UDim2.new(1, -124, 0.5, -22), UDim2.fromOffset(114, 44))
	buttons[id] = b
	b.Activated:Connect(function()
		if busy then return end
		busy = true
		local sent, ok, msg = pcall(function() return buy:InvokeServer(id) end)
		busy = false
		status.Text = if sent and ok then def.Title .. " is on the sled" elseif sent then tostring(msg) else "Try again"
		refresh()
	end)
end
panel.Parent = hud

local open = button(bench, "Sled parts", Color3.fromRGB(21, 101, 192), UDim2.fromOffset(16, 320), UDim2.new(1, -32, 0, 48))
open.Activated:Connect(function()
	status.Text = ""
	bench.Visible = false
	refresh()
	panel.Visible = true
end)
close.Activated:Connect(function() panel.Visible = false end)
info.AttributeChanged:Connect(function()
	if info:GetAttribute("State") ~= "Camp" then panel.Visible = false end
	if panel.Visible then refresh() end
end)
