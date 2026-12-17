--!strict
-- GUI-5: панель команды под панелью высоты. Только другие игроки.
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

type Row = { frame: Frame, icon: TextLabel, name: TextLabel, bar: Frame, fill: Frame, frozen: TextLabel, mode: TextLabel }
local rows: {[Player]: Row} = {}
local root = Instance.new("Frame")
root.Name = "TeamPanel"
root.Position = UDim2.fromOffset(16, 198)
root.Size = UDim2.fromOffset(232, 0)
root.BackgroundTransparency = 1
root.Parent = gui

local function makeRow(p: Player): Row
	local f = Ui.pill(root, UDim2.fromOffset(232, 30), UDim2.fromOffset(0, 0))
	f.Name = "Row_" .. p.UserId
	local icon = Ui.label(f, "", 17, {Position = UDim2.fromOffset(8, 0), Size = UDim2.fromOffset(24, 30), TextXAlignment = Enum.TextXAlignment.Left})
	local name = Ui.label(f, string.sub(p.DisplayName, 1, 14), 15, {Position = UDim2.fromOffset(34, 0), Size = UDim2.fromOffset(88, 30), TextXAlignment = Enum.TextXAlignment.Left})
	local bar = Instance.new("Frame")
	bar.Position = UDim2.fromOffset(126, 10); bar.Size = UDim2.fromOffset(62, 10)
	bar.BackgroundColor3 = Color3.fromRGB(58, 74, 92); bar.BorderSizePixel = 0; bar.Parent = f
	local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1); fill.BackgroundColor3 = Color3.fromRGB(255, 152, 0); fill.BorderSizePixel = 0; fill.Parent = bar
	local fc = Instance.new("UICorner"); fc.CornerRadius = UDim.new(0, 5); fc.Parent = fill
	local frozen = Ui.label(f, "FROZEN", 14, {Position = UDim2.fromOffset(124, 0), Size = UDim2.fromOffset(70, 30), TextColor3 = Color3.fromRGB(150, 215, 255)})
	local mode = Ui.label(f, "🚶", 16, {Position = UDim2.fromOffset(198, 0), Size = UDim2.fromOffset(28, 30)})
	return { frame = f, icon = icon, name = name, bar = bar, fill = fill, frozen = frozen, mode = mode }
end

local function update()
	local others: {Player} = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then table.insert(others, p) end
	end
	for p in rows do
		if not p.Parent or not table.find(others, p) then
			rows[p].frame:Destroy()
			rows[p] = nil
		end
	end
	if #others == 0 then
		root.Visible = false
		return
	end
	root.Visible = true
	local sled = workspace:FindFirstChild("Sled")
	local now = os.clock()
	for i, p in others do
		local r = rows[p]
		if not r then r = makeRow(p); rows[p] = r end
		r.frame.Position = UDim2.fromOffset(0, (i - 1) * 34)
		local cls = (p:GetAttribute("Class") :: string?) or "Rider"
		r.icon.Text = classIcon[cls] or "•"
		r.name.Text = string.sub(p.DisplayName, 1, 14)
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local aboard = sled ~= nil and sled:IsA("Model") and hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsDescendantOf(sled)
		r.mode.Text = if aboard then "🛷" else "🚶"
		local frozen = char ~= nil and char:GetAttribute("Frozen") == true
		r.frozen.Visible = frozen
		r.bar.Visible = not frozen
		r.fill.Visible = not frozen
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
