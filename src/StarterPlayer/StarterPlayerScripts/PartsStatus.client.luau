--!strict
-- GUI-6: квадраты 34x34 установленных деталей саней справа от SLED / шкалы ICE.
-- По квадрату на каждую установленную деталь из Config.PartsLoot.LaunchSet.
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
root.Position = UDim2.fromOffset(16, 16)
root.Size = UDim2.fromOffset(404, 34)
root.BackgroundTransparency = 1
root.Parent = gui

type Tile = {
	frame: Frame,
	icon: ImageLabel,
	iconEmoji: string,
	bar: Frame,
	fill: Frame,
	cross: ImageLabel,
	stroke: UIStroke?,
}
local tiles: {[string]: Tile} = {}

local function makeTile(id: string): Tile
	local f = Instance.new("Frame")
	f.Name = "Part_" .. id
	f.Size = UDim2.fromOffset(34, 34)
	f.BackgroundColor3 = Ui.Colors.Dark
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	f.Parent = root
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = f

	local icon = Ui.icon(f, "", {Name = "PartIcon", Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(5, 4)})

	local bar = Instance.new("Frame")
	bar.Name = "WearBar"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.new(0, 4, 1, -3)
	bar.Size = UDim2.new(1, -8, 0, 4)
	bar.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	bar.BorderSizePixel = 0
	bar.Parent = f
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar

	local fill = Instance.new("Frame")
	fill.Name = "WearFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Ui.Colors.Green
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

	local cross = Ui.icon(f, "❌", {
		Name = "BrokenMark",
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.new(1, -17, 0, 1),
		Visible = false,
	})

	return { frame = f, icon = icon, iconEmoji = "", bar = bar, fill = fill, cross = cross, stroke = nil }
end

-- Старую строку значков из SledController (модуль Opus) временно прячем, пока Opus не вставит патч из отчёта.
local function hideOldRow()
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("SledHud")
	local old = hud and hud:FindFirstChild("PartsRow")
	if old and old:IsA("Frame") and old.Visible then old.Visible = false end
end

local function setStroke(t: Tile, on: boolean)
	if on and not t.stroke then
		local s = Instance.new("UIStroke")
		s.Name = "WarnStroke"
		s.Color = Ui.Colors.Orange
		s.Thickness = 2
		s.Parent = t.frame
		t.stroke = s
	elseif not on and t.stroke then
		t.stroke:Destroy()
		t.stroke = nil
	end
end

local function update()
	hideOldRow()
	local sled = workspace:FindFirstChild("Sled")
	local n = 0
	local ice = 0
	if sled and sled:IsA("Model") then
		ice = tonumber(sled:GetAttribute("Ice")) or 0
		for _, id in Config.PartsLoot.LaunchSet do
			local def = (Config.Parts :: any)[id]
			if def and sled:GetAttribute("Slot_" .. def.Slot) == id then
				n += 1
				local t = tiles[id]
				if not t then t = makeTile(id); tiles[id] = t end
				t.frame.Visible = true
				t.frame.Position = UDim2.fromOffset((n - 1) * 38, 0)

				local emoji = def.Icon or ""
				if t.iconEmoji ~= emoji then
					t.iconEmoji = emoji
					t.icon:Destroy()
					t.icon = Ui.icon(t.frame, emoji, {Name = "PartIcon", Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(5, 4)})
				end

				local broken = sled:GetAttribute("Broke_" .. def.Slot) == true
				local wear = tonumber(sled:GetAttribute("Wear_" .. def.Slot)) or 100
				local warn = wear < Config.Care.Warn
				t.frame.BackgroundColor3 = if broken then Ui.Colors.Red else Ui.Colors.Dark
				t.frame.BackgroundTransparency = if broken then 0.05 else 0.15
				t.cross.Visible = broken
				t.fill.Size = UDim2.fromScale(math.clamp(wear / 100, 0, 1), 1)
				t.fill.BackgroundColor3 = if broken then Ui.Colors.Red elseif warn then Ui.Colors.Orange else Ui.Colors.Green
				setStroke(t, warn and not broken)
			end
		end
	end
	for id, t in tiles do
		local depicted = false
		if sled and sled:IsA("Model") then
			local def = (Config.Parts :: any)[id]
			depicted = def ~= nil and sled:GetAttribute("Slot_" .. def.Slot) == id
		end
		if not depicted then
			t.frame.Visible = false
			setStroke(t, false)
		end
	end
	-- как в SledController: пока видна шкала ICE слева, ряд деталей идёт правее неё
	root.Position = UDim2.fromOffset(if ice > 0.5 then 254 else 16, 16)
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
