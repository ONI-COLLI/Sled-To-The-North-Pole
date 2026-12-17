--!strict
-- GUI-8: карточка предмета в руках справа внизу. Данные — атрибуты предмета из PropClient.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local ITEMS = Config.Cargo.Items :: {[string]: any}

local gui = Instance.new("ScreenGui")
gui.Name = "HeldItemGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local card = Ui.pill(gui, UDim2.fromOffset(230, 96), UDim2.new(1, -16, 1, -16), Vector2.new(1, 1))
card.Name = "HeldItemCard"
card.Visible = false
local icon = Ui.label(card, "", 28, {Name = "ItemIcon", Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(42, 42), TextXAlignment = Enum.TextXAlignment.Left})
local title = Ui.label(card, "", 18, {Name = "ItemTitle", Position = UDim2.fromOffset(54, 6), Size = UDim2.new(1, -64, 0, 26), TextXAlignment = Enum.TextXAlignment.Left})
local ammo = Ui.label(card, "", 24, {Name = "AmmoText", Position = UDim2.fromOffset(54, 28), Size = UDim2.new(1, -64, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Colors.Gold})
local keys = Ui.label(card, "", 13, {Name = "KeysText", Position = UDim2.fromOffset(10, 66), Size = UDim2.new(1, -20, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Colors.Grey})

local function heldOf(): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == player.UserId and m:IsDescendantOf(workspace) then
			return m
		end
	end
	return nil
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	local m = heldOf()
	if not m then card.Visible = false; return end
	local id = m:GetAttribute("ItemId") :: string?
	local def = id and ITEMS[id]
	if not def then card.Visible = false; return end
	card.Visible = true
	icon.Text = def.Icon or ""
	title.Text = def.Title or id or ""
	local extra = ""
	if def.Gun then
		extra = ("%d / %d"):format((m:GetAttribute("Ammo") :: number?) or 0, def.Mag or 0)
		if m:GetAttribute("Reloading") then extra ..= "  Reloading..." end
	elseif def.Rounds then
		extra = ("%d rounds"):format((m:GetAttribute("Rounds") :: number?) or 0)
	elseif def.BurnTime then
		extra = ("%d s"):format((m:GetAttribute("Burn") :: number?) or 0)
	end
	ammo.Text = extra
	local use = if def.Gun then "shoot" elseif def.Breaks then "hit" else "use"
	keys.Text = ("E %s  ·  G drop  ·  F attach"):format(use)
end)
