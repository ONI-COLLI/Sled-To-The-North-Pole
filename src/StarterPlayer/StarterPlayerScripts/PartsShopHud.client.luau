--!strict
-- M9: магазин деталей саней. Открывается кнопкой в окне верстака (RunHud);
-- покупка на сервере через Remotes.BuyPart, клиент показывает цены и результат. Продают по одной штуке.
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

local WHITE, GREY, ORANGE = Color3.new(1, 1, 1), Ui.Colors.Grey, Ui.Colors.Orange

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
for _, id in L.ShopOrder do if (L.ShopCost :: {[string]: number})[id] then table.insert(ids, id) end end

local panel = Instance.new("Frame"); panel.Name = "PartsShop"
panel.AnchorPoint = Vector2.new(0.5, 0.5); panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(480, 112 + #ids * 66)
panel.BackgroundColor3 = Color3.fromRGB(30, 42, 56); panel.BackgroundTransparency = 0.05; panel.BorderSizePixel = 0
panel.Visible = false
panel:SetAttribute("Menu", true) -- освобождает курсор (ViewCamera)
corner(panel, 20)
label(panel, "SLED PARTS", 26, WHITE, UDim2.new(), UDim2.new(1, 0, 0, 44))
local scrapLabel = label(panel, "", 16, GREY, UDim2.fromOffset(0, 40), UDim2.new(1, 0, 0, 20))
local status = label(panel, "", 16, Color3.fromRGB(255, 193, 7), UDim2.new(0, 0, 1, -34), UDim2.new(1, 0, 0, 26))
local close = button(panel, "X", Color3.fromRGB(198, 40, 40), UDim2.new(1, -54, 0, 6), UDim2.fromOffset(46, 46))

local buttons: {[string]: TextButton} = {}
local titles: {[string]: TextLabel} = {} -- у парных деталей: сколько штук из двух уже на санях
local function refresh()
	local scrap = (info:GetAttribute("Scrap") :: number?) or 0
	scrapLabel.Text = ("Team scrap: %d"):format(scrap)
	local sled = workspace:FindFirstChild("Sled")
	for id, b in buttons do
		local slot = PARTS[id].Slot
		local cost = (L.ShopCost :: {[string]: number})[id]
		local has = sled ~= nil and sled:GetAttribute("Slot_" .. slot) == id and ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) >= 100
		Ui.setText(b, if has then "Installed" else ("⚙ %d"):format(cost))
		if PARTS[id].Pair and titles[id] then
			local half = sled ~= nil and sled:GetAttribute("HalfId_" .. slot) == id
			titles[id].Text = PARTS[id].Pair .. (if has then "  2/2" elseif half then "  1/2" else "  0/2")
		end
		b.AutoButtonColor = not has
		b.BackgroundColor3 = if has then Ui.Colors.Green elseif scrap >= cost then ORANGE else Ui.Colors.Row
	end
end

local busy = false
for i, id in ids do
	local def = PARTS[id]
	local row = Instance.new("Frame"); row.BackgroundColor3 = Color3.fromRGB(44, 60, 78); row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(16, 70 + (i - 1) * 66); row.Size = UDim2.new(1, -32, 0, 58)
	corner(row, 10); row.Parent = panel
	Ui.icon(row, def.Icon, {Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(8, 8)})
	titles[id] = label(row, def.Pair or def.Title, 20, WHITE, UDim2.fromOffset(58, 5), UDim2.new(1, -190, 0, 26), true)
	local about = label(row, def.Text, 14, GREY, UDim2.fromOffset(58, 29), UDim2.new(1, -184, 0, 30), true)
	about.TextYAlignment = Enum.TextYAlignment.Top
	about.TextWrapped = true
	local b = button(row, "", ORANGE, UDim2.new(1, -124, 0.5, -22), UDim2.fromOffset(114, 44))
	buttons[id] = b
	b.Activated:Connect(function()
		if busy then return end
		busy = true
		local sent, ok, msg = pcall(function() return buy:InvokeServer(id) end)
		busy = false
		status.Text = if sent and ok then (def.Pair or def.Title) .. ". " .. tostring(msg) elseif sent then tostring(msg) else "Try again"
		refresh()
	end)
end
panel.Parent = hud

local open = button(bench, "Sled parts", Ui.Colors.Blue, UDim2.fromOffset(16, 320), UDim2.new(1, -32, 0, 48))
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
