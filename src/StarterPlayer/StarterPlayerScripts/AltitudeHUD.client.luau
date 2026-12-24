--!strict
-- M2: высота 8848 → 0 в HUD, вехи каждые 1000 м, полоса пути как склон
-- и линии скорости по краям. Клиент только показывает; высота считается
-- из RunInfo.Distance, а не из координаты Y.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local A = Config.Altitude
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "AltitudeHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
gui.IgnoreGuiInset = false -- как RunHud: иначе панель наезжает на полоску тепла

local scale = Instance.new("UIScale")
scale.Parent = gui

local panel = Instance.new("Frame")
panel.Position = UDim2.fromOffset(16, 100)
RunService.Heartbeat:Connect(function() panel.Position = UDim2.fromOffset(16, if Ui.heatShown() then 138 else 100) end) -- уступает место шкале жары
panel.Size = UDim2.fromOffset(230, 92)
panel.BackgroundColor3 = Color3.fromRGB(30, 42, 56)
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel

local caption = Instance.new("TextLabel")
caption.BackgroundTransparency = 1
caption.Position = UDim2.fromOffset(12, 4)
caption.Size = UDim2.fromOffset(120, 18)
caption.Font = Enum.Font.FredokaOne
caption.TextSize = 14
caption.TextColor3 = Color3.fromRGB(176, 190, 197)
caption.TextXAlignment = Enum.TextXAlignment.Left
caption.Text = "ALTITUDE"
caption.Parent = panel

local altitude = Instance.new("TextLabel")
altitude.BackgroundTransparency = 1
altitude.Position = UDim2.fromOffset(10, 18)
altitude.Size = UDim2.fromOffset(130, 42)
altitude.Font = Enum.Font.FredokaOne
altitude.TextSize = 30
altitude.TextColor3 = Color3.fromRGB(255, 255, 255)
altitude.TextXAlignment = Enum.TextXAlignment.Left
altitude.Text = "8848 m"
altitude.Parent = panel

local pole = Instance.new("TextLabel")
pole.BackgroundTransparency = 1
pole.Position = UDim2.fromOffset(140, 10)
pole.Size = UDim2.fromOffset(80, 18)
pole.Font = Enum.Font.FredokaOne
pole.TextSize = 13
pole.TextColor3 = Color3.fromRGB(255, 193, 7)
pole.TextXAlignment = Enum.TextXAlignment.Right
pole.Text = "NORTH POLE 0"
pole.Parent = panel

local slope = Instance.new("Frame")
slope.Position = UDim2.fromOffset(10, 62)
slope.Size = UDim2.fromOffset(210, 24)
slope.BackgroundTransparency = 1
slope.Parent = panel

local line = Instance.new("Frame")
line.AnchorPoint = Vector2.new(0.5, 0.5)
line.Position = UDim2.fromScale(0.5, 0.5)
line.Size = UDim2.fromOffset(218, 3)
line.BackgroundColor3 = Color3.fromRGB(120, 144, 156)
line.BorderSizePixel = 0
line.Rotation = -8
line.Parent = slope

local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Size = UDim2.fromOffset(12, 12)
dot.BackgroundColor3 = Color3.fromRGB(255, 193, 7)
dot.BorderSizePixel = 0
dot.Parent = slope
local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = dot

local milestone = Instance.new("TextLabel")
milestone.AnchorPoint = Vector2.new(0, 0.5) -- у левого края: центр экрана свободен для обзора
milestone.Position = UDim2.new(0, 24, 0.68, 0)
milestone.TextXAlignment = Enum.TextXAlignment.Left
milestone.Size = UDim2.fromOffset(640, 56)
milestone.BackgroundTransparency = 1
milestone.Font = Enum.Font.FredokaOne
milestone.TextSize = 38
milestone.TextColor3 = Color3.fromRGB(255, 193, 7)
milestone.TextStrokeColor3 = Color3.fromRGB(30, 42, 56)
milestone.TextStrokeTransparency = 0
milestone.Text = ""
milestone.Visible = false
milestone.Parent = gui
local milestoneScale = Instance.new("UIScale")
milestoneScale.Parent = milestone

local speedLines: {Frame} = {}
for _, side in {-1, 1} do
	for i = 1, 3 do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5 + side * (0.43 + i * 0.018), 0, 0.5, 0)
		f.Size = UDim2.fromOffset(2, 140 + i * 40)
		f.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		f.BackgroundTransparency = 0.72
		f.BorderSizePixel = 0
		f.Visible = false
		f.Parent = gui
		table.insert(speedLines, f)
	end
end

-- в лобби высоты и полюса ещё нет
local function inLobby() gui.Enabled = not player:GetAttribute("InLobby") end
player:GetAttributeChangedSignal("InLobby"):Connect(inLobby)
inLobby()
gui.Parent = player:WaitForChild("PlayerGui")

-- тот же короткий джингл, что у SledAudio.Stage; своего ассета у вехи нет
local milestoneSound = Instance.new("Sound")
milestoneSound.Name = "AltitudeMilestone"
milestoneSound.SoundId = "rbxassetid://1840076509"
milestoneSound.Volume = 0.55
milestoneSound.Parent = SoundService

local function fit()
	local vp = camera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local token = 0
local function showMilestone(meters: number)
	token += 1
	local my = token
	milestoneSound:Play()
	local biome = info:GetAttribute("Biome") :: string?
	milestone.Text = if biome and biome ~= "" then ("%d m — %s"):format(meters, biome) else ("%d m"):format(meters)
	milestone.Visible = true
	milestone.TextTransparency = 0
	milestone.TextStrokeTransparency = 0
	milestoneScale.Scale = 0.7
	TweenService:Create(milestoneScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(1.6, function()
		if my ~= token then return end
		TweenService:Create(milestone, TweenInfo.new(0.45), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		task.delay(0.5, function()
			if my == token then milestone.Visible = false end
		end)
	end)
end

local total = Config.Track.FinishDistance
local nextMilestone: number? = nil
local lastDistance = -1

info:GetAttributeChangedSignal("State"):Connect(function()
	if info:GetAttribute("State") == "Waiting" then
		nextMilestone = nil
		lastDistance = -1
	end
end)

local function altitudeFor(d: number): number
	local k = math.clamp(d / total, 0, 1)
	return A.StartMeters * (1 - k)
end

RunService.Heartbeat:Connect(function()
	local d = (info:GetAttribute("Distance") :: number?) or 0
	local startD = (info:GetAttribute("StartDist") :: number?) or 0
	if d < startD then d = startD end
	local alt = altitudeFor(d)
	altitude.Text = ("%d m"):format(math.floor(alt + 0.5))

	local progress = math.clamp(d / total, 0, 1)
	dot.Position = UDim2.fromScale(progress, 0.5 + (progress - 0.5) * 0.45)

	if nextMilestone == nil then
		nextMilestone = math.floor(alt / A.Milestone) * A.Milestone
	end
	if d ~= lastDistance and nextMilestone and alt <= nextMilestone then
		local shown = nextMilestone
		nextMilestone -= A.Milestone
		if shown >= 0 then showMilestone(shown) end
	end
	lastDistance = d

	local sled = workspace:FindFirstChild("Sled")
	local base = if sled and sled:IsA("Model") then sled.PrimaryPart else nil
	if base then
		local speed = base.AssemblyLinearVelocity.Magnitude
		local fast = speed > Config.Camera.FovSpeed * 0.8
		for _, f in speedLines do f.Visible = fast end
	else
		for _, f in speedLines do f.Visible = false end
	end
end)
