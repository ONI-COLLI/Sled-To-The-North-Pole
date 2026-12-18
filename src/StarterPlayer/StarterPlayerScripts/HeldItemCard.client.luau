--!strict
-- GUI-8: карточка предмета в руках справа внизу. Данные — атрибуты предмета из PropClient.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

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

local card = Instance.new("Frame")
card.Name = "HeldItemCard"
card.AnchorPoint = Vector2.new(1, 1)
card.Position = UDim2.new(1, -16, 1, -16)
card.Size = UDim2.fromOffset(264, 124)
card.BackgroundColor3 = Ui.Colors.Dark
card.BackgroundTransparency = 0.15
card.BorderSizePixel = 0
card.Visible = false
card.Parent = gui
local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 16); cc.Parent = card

local plate = Instance.new("Frame")
plate.Name = "IconPlate"
plate.Position = UDim2.fromOffset(12, 12)
plate.Size = UDim2.fromOffset(52, 52)
plate.BackgroundColor3 = Ui.Colors.Row
plate.BackgroundTransparency = 0.15
plate.BorderSizePixel = 0
plate.Parent = card
local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 12); pc.Parent = plate

local icon: ImageLabel? = nil
local iconEmoji = ""

local title = Ui.label(card, "", 20, {
	Name = "ItemTitle",
	Position = UDim2.fromOffset(76, 8),
	Size = UDim2.fromOffset(176, 26),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local ammo = Ui.label(card, "", 27, {
	Name = "AmmoText",
	Position = UDim2.fromOffset(76, 31),
	Size = UDim2.fromOffset(176, 36),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Ui.Colors.Gold,
})
local status = Ui.label(card, "", 14, {
	Name = "StateText",
	Position = UDim2.fromOffset(76, 64),
	Size = UDim2.fromOffset(176, 20),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(255, 226, 140),
	Visible = false,
})
local keys = Ui.label(card, "", 13, {
	Name = "KeysText",
	Position = UDim2.fromOffset(12, 88),
	Size = UDim2.fromOffset(240, 30),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Ui.Colors.Grey,
	LineHeight = 1.05,
})

local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")

local function keyOf(actionName: string, fallback: string): string
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local a = ctx:FindFirstChild(actionName)
	if a and a:IsA("InputAction") then
		local b = a:FindFirstChild(if gamepad then "GamepadBinding" else "KeyboardBinding")
		if b and b:IsA("InputBinding") then
			local code = b.KeyCode
			if code == Enum.KeyCode.MouseLeftButton then return "LMB" end
			if gamepad then
				local pad: {[Enum.KeyCode]: string} = {
					[Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonY] = "Y",
					[Enum.KeyCode.ButtonL1] = "L1", [Enum.KeyCode.ButtonR2] = "R2", [Enum.KeyCode.DPadLeft] = "D-Pad ←",
					[Enum.KeyCode.DPadRight] = "D-Pad →", [Enum.KeyCode.DPadUp] = "D-Pad ↑", [Enum.KeyCode.DPadDown] = "D-Pad ↓",
				}
				local mapped = pad[code]
				if mapped then return mapped end
			end
			local s = UserInputService:GetStringForKeyCode(code)
			if s ~= "" then return s end
			if code ~= Enum.KeyCode.Unknown then return code.Name end
		end
	end
	return fallback
end

local useKey = keyOf("GrabUse", if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "B" else "LMB")
local dropKey = keyOf("DropItem", "G")
local attachKey = keyOf("AttachItem", "F")
local reloadKey = keyOf("ReloadGun", "T")

local function heldOf(): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == player.UserId and m:IsDescendantOf(workspace) then
			return m
		end
	end
	return nil
end

local function setIcon(emoji: string)
	if iconEmoji == emoji and icon then return end
	iconEmoji = emoji
	if icon then icon:Destroy() end
	icon = Ui.icon(plate, emoji, {Name = "ItemIcon", Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(6, 6)})
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	local m = heldOf()
	if not m or Ui.isMenuOpen() then card.Visible = false; return end
	local id = m:GetAttribute("ItemId") :: string?
	local def = id and ITEMS[id]
	if not def then card.Visible = false; return end
	card.Visible = true
	setIcon(def.Icon or "")
	title.Text = def.Title or id or ""

	local extra = ""
	local state = ""
	if def.Gun then
		extra = ("%d / %d"):format(tonumber(m:GetAttribute("Ammo")) or 0, def.Mag or 0)
		if m:GetAttribute("Reloading") then state = "Reloading..." end
	elseif def.Rounds then
		extra = ("%d rounds"):format(tonumber(m:GetAttribute("Rounds")) or 0)
	elseif def.BurnTime then
		extra = ("%d s"):format(tonumber(m:GetAttribute("Burn")) or 0)
	end
	ammo.Text = extra
	ammo.Visible = extra ~= ""
	status.Text = state
	status.Visible = state ~= ""

	if def.Gun then
		keys.Text = ("%s shoot  ·  %s reload\n%s drop  ·  %s attach"):format(useKey, reloadKey, dropKey, attachKey)
	else
		local use = if def.Breaks then "hit" else "use"
		keys.Text = ("%s %s\n%s drop  ·  %s attach"):format(useKey, use, dropKey, attachKey)
	end
end)
