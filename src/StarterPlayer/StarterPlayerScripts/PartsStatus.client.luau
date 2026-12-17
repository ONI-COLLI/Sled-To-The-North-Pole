--!strict
-- GUI-6: квадраты установленных деталей саней справа от SLED.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "PartsStatusGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local root = Instance.new("Frame")
root.Name = "PartsStatus"
root.Position = UDim2.fromOffset(254, 16)
root.Size = UDim2.fromOffset(300, 34)
root.BackgroundTransparency = 1
root.Parent = gui

type Tile = { frame: Frame, icon: TextLabel, bar: Frame, fill: Frame, cross: TextLabel }
local tiles: {[string]: Tile} = {}

local function makeTile(id: string): Tile
	local f = Instance.new("Frame")
	f.Name = "Part_" .. id
	f.Size = UDim2.fromOffset(34, 34)
	f.BackgroundColor3 = Ui.Colors.Dark
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	f.Parent = root
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = f
	local icon = Ui.label(f, "", 18, {Size = UDim2.new(1, 0, 1, -4)})
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.new(0, 4, 1, -4)
	bar.Size = UDim2.new(1, -8, 0, 4)
	bar.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	bar.BorderSizePixel = 0
	bar.Parent = f
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1); fill.BackgroundColor3 = Ui.Colors.Green; fill.BorderSizePixel = 0; fill.Parent = bar
	local cross = Ui.label(f, "❌", 13, {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -6), Size = UDim2.fromOffset(14, 14)})
	cross.Visible = false
	return { frame = f, icon = icon, bar = bar, fill = fill, cross = cross }
end

local function update()
	local sled = workspace:FindFirstChild("Sled")
	local n = 0
	if sled and sled:IsA("Model") then
		for _, id in Config.PartsLoot.LaunchSet do
			local def = (Config.Parts :: any)[id]
			if def and sled:GetAttribute("Slot_" .. def.Slot) == id then
				n += 1
				local t = tiles[id]
				if not t then t = makeTile(id); tiles[id] = t end
				t.frame.Visible = true
				t.frame.Position = UDim2.fromOffset((n - 1) * 38, 0)
				t.icon.Text = def.Icon or "?"
				local broken = sled:GetAttribute("Broke_" .. def.Slot) == true
				local wear = (sled:GetAttribute("Wear_" .. def.Slot) :: number?) or 100
				t.frame.BackgroundColor3 = if broken then Ui.Colors.Red else Ui.Colors.Dark
				t.frame.BackgroundTransparency = if broken then 0.05 else 0.15
				t.cross.Visible = broken
				t.fill.Size = UDim2.fromScale(math.clamp(wear / 100, 0, 1), 1)
				t.fill.BackgroundColor3 = if broken then Ui.Colors.Red elseif wear < Config.Care.Warn then Ui.Colors.Orange else Ui.Colors.Green
				local stroke = t.frame:FindFirstChild("WarnStroke")
				if wear < Config.Care.Warn and not broken then
					if not stroke then
						local s = Instance.new("UIStroke"); s.Name = "WarnStroke"; s.Color = Ui.Colors.Orange; s.Thickness = 2; s.Parent = t.frame
					end
				elseif stroke then
					stroke:Destroy()
				end
			end
		end
	end
	for id, t in tiles do
		local depicted = false
		if sled and sled:IsA("Model") then
			local def = (Config.Parts :: any)[id]
			depicted = def ~= nil and sled:GetAttribute("Slot_" .. def.Slot) == id
		end
		if not depicted then t.frame.Visible = false end
	end
	root.Position = UDim2.fromOffset(254, 16)
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 0.15 then
		acc = 0
		update()
	end
end)
update()
