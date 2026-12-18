--!strict
-- GUI-5: панель команды под панелью высоты. Только другие игроки; при одном игроке панели нет.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer

local classIcon: {[string]: string} = {}
for _, c in Config.Classes do classIcon[c.Id] = c.Icon end

local gui = Instance.new("ScreenGui")
gui.Name = "TeamPanelGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

type Row = {
	frame: Frame,
	icon: ImageLabel,
	iconEmoji: string,
	name: TextLabel,
	bar: Frame,
	fill: Frame,
	frozen: TextLabel,
	aboard: ImageLabel,
	foot: ImageLabel,
	footText: TextLabel,
}
local rows: {[Player]: Row} = {}

-- AltitudeHUD: x=16, y=100, 230x92 (с UIScale), панель команды идёт сразу под ней.
local root = Instance.new("Frame")
root.Name = "TeamPanel"
root.Position = UDim2.fromOffset(16, 198)
root.Size = UDim2.fromOffset(232, 0)
root.BackgroundTransparency = 1
root.Parent = gui

local function makeRow(p: Player): Row
	local f = Ui.pill(root, UDim2.fromOffset(232, 34), UDim2.fromOffset(0, 0))
	f.Name = "Row_" .. p.UserId

	local icon = Ui.icon(f, "🛷", {Name = "ClassIcon", Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(7, 5)})

	local name = Ui.label(f, string.sub(p.DisplayName, 1, 14), 14, {
		Name = "Name",
		Position = UDim2.fromOffset(35, 0),
		Size = UDim2.fromOffset(94, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local bar = Instance.new("Frame")
	bar.Name = "WarmthBar"
	bar.Position = UDim2.fromOffset(131, 12)
	bar.Size = UDim2.fromOffset(58, 10)
	bar.BackgroundColor3 = Color3.fromRGB(58, 74, 92)
	bar.BorderSizePixel = 0
	bar.Parent = f
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bar

	local fill = Instance.new("Frame")
	fill.Name = "WarmthFill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 152, 0)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(1, 0); fc.Parent = fill

	local frozen = Ui.label(f, "FROZEN", 12, {
		Name = "Frozen",
		Position = UDim2.fromOffset(128, 0),
		Size = UDim2.fromOffset(64, 34),
		TextColor3 = Color3.fromRGB(150, 215, 255),
		Visible = false,
	})

	local aboard = Ui.icon(f, "🛷", {
		Name = "SledMode",
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.fromOffset(198, 5),
		Visible = false,
	})
	local foot = Ui.icon(f, "🚶", {
		Name = "FootMode",
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.fromOffset(198, 5),
		Visible = false,
	})
	local footText = Ui.label(f, "FOOT", 11, {
		Name = "FootModeText",
		Position = UDim2.fromOffset(194, 0),
		Size = UDim2.fromOffset(34, 34),
		Visible = false,
	})

	return {
		frame = f, icon = icon, iconEmoji = "🛷", name = name, bar = bar, fill = fill,
		frozen = frozen, aboard = aboard, foot = foot, footText = footText,
	}
end

local function update()
	local others: {Player} = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then table.insert(others, p) end
	end
	for p, r in rows do
		if not p.Parent or not table.find(others, p) then
			r.frame:Destroy()
			rows[p] = nil
		end
	end
	root.Visible = #others > 0
	if #others == 0 then return end

	local sled = workspace:FindFirstChild("Sled")
	local now = os.clock()
	for i, p in others do
		local r = rows[p]
		if not r then
			r = makeRow(p)
			rows[p] = r
		end
		r.frame.Position = UDim2.fromOffset(0, (i - 1) * 38)
		local cls = (p:GetAttribute("Class") :: string?) or "Rider"
		local emoji = classIcon[cls] or classIcon.Rider or "🛷"
		if r.iconEmoji ~= emoji then
			r.iconEmoji = emoji
			r.icon:Destroy()
			r.icon = Ui.icon(r.frame, emoji, {Name = "ClassIcon", Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(7, 5)})
		end
		r.name.Text = string.sub(p.DisplayName, 1, 14)
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local aboard = sled ~= nil and sled:IsA("Model") and hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(sled)

		r.aboard.Visible = aboard and r.aboard.Image ~= ""
		local footVisible = not aboard
		r.foot.Visible = footVisible and r.foot.Image ~= ""
		r.footText.Visible = footVisible and r.foot.Image == ""
		if r.foot.Visible then r.foot.ImageTransparency = 0 end

		local frozen = char ~= nil and char:GetAttribute("Frozen") == true
		r.frozen.Visible = frozen
		r.bar.Visible = not frozen
		r.fill.Visible = not frozen
		if not frozen then
			local w = (p:GetAttribute("Warmth") :: number?) or 100
			local k = math.clamp(w / Config.Warmth.Max, 0, 1)
			r.fill.Size = UDim2.fromScale(k, 1)
			if w < 25 then
				r.fill.BackgroundColor3 = Color3.fromRGB(41, 182, 246)
				r.fill.BackgroundTransparency = if (now % 0.8) < 0.4 then 0 else 0.55
			else
				r.fill.BackgroundColor3 = Color3.fromRGB(255, 152, 0)
				r.fill.BackgroundTransparency = 0
			end
		end
	end
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 0.25 then
		acc = 0
		update()
	end
end)
Players.PlayerRemoving:Connect(function(p)
	local r = rows[p]
	if r then r.frame:Destroy(); rows[p] = nil end
end)
update()
