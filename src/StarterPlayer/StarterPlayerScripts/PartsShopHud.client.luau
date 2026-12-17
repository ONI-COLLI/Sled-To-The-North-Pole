--!strict
-- M9: меню покупки простых запчастей на верстаке. Покупка — на сервере
-- через Remotes.BuyPart; клиент только показывает цены и результат.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Config = require(ReplicatedStorage.Shared.Config)
local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
if not PARTS.Enabled or not L or not L.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local buyRemote = Remotes:WaitForChild("BuyPart") :: RemoteFunction
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "PartsShop"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(430, 390)
panel.BackgroundColor3 = Color3.fromRGB(30, 42, 56)
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Visible = false
panel:SetAttribute("Menu", true)
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 16)
corner.Parent = panel

local function label(parent: Instance, text: string, size: number, pos: UDim2, sz: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Text = text
	l.Position = pos
	l.Size = sz
	l.Parent = parent
	return l
end

label(panel, "PARTS SHOP", 26, UDim2.fromOffset(0, 10), UDim2.new(1, 0, 0, 36))
local scrapLabel = label(panel, "", 16, UDim2.fromOffset(0, 44), UDim2.new(1, 0, 0, 22))
scrapLabel.TextColor3 = Color3.fromRGB(176, 190, 197)
local status = label(panel, "", 15, UDim2.fromOffset(0, 344), UDim2.new(1, 0, 0, 24))
status.TextColor3 = Color3.fromRGB(255, 193, 7)

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -10, 0, 10)
close.Size = UDim2.fromOffset(42, 42)
close.BackgroundColor3 = Color3.fromRGB(198, 40, 40)
close.Text = "X"; close.Font = Enum.Font.FredokaOne; close.TextSize = 20; close.TextColor3 = Color3.new(1, 1, 1)
close.Parent = panel
close.Activated:Connect(function() panel.Visible = false end)

local function refresh()
	scrapLabel.Text = ("Team scrap: %d  ·  old part drops next to the sled"):format((info:GetAttribute("Scrap") :: number?) or 0)
end

type Row = { id: string, button: TextButton }
local rows: {Row} = {}
local i = 0
for id, cost in (L.ShopCost :: {[string]: number}) do
	local def = PARTS[id]
	if def then
		i += 1
		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(14, 72 + (i - 1) * 52)
		row.Size = UDim2.new(1, -28, 0, 44)
		row.BackgroundColor3 = Color3.fromRGB(44, 60, 78)
		row.BorderSizePixel = 0
		row.Parent = panel
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = row
		label(row, def.Title, 19, UDim2.fromOffset(12, 0), UDim2.new(1, -140, 1, 0)).TextXAlignment = Enum.TextXAlignment.Left
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -8, 0.5, 0)
		b.Size = UDim2.fromOffset(116, 34)
		b.BackgroundColor3 = Color3.fromRGB(255, 160, 0)
		b.Text = ("⚙ %d"):format(cost)
		b.Font = Enum.Font.FredokaOne; b.TextSize = 18; b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = row
		local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 8); bc.Parent = b
		table.insert(rows, { id = id, button = b })
		b.Activated:Connect(function()
			local ok, msg = buyRemote:InvokeServer(id)
			status.Text = if ok then ("Installed %s"):format(def.Title) else tostring(msg)
			refresh()
		end)
	end
end

local function show()
	status.Text = ""
	refresh()
	panel.Visible = true
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensUI") == "PartsShop" then show() end
end)
info:GetAttributeChangedSignal("Scrap"):Connect(function()
	if panel.Visible then refresh() end
end)

gui.Parent = player:WaitForChild("PlayerGui")
