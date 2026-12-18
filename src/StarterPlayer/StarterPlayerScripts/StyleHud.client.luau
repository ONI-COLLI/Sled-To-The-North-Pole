--!strict
-- M6: крупная надпись за награду стиля. Только показывает то, что прислал сервер.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local S = Config.Style
if not S or not S.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local reward = Remotes:WaitForChild("StyleReward") :: RemoteEvent
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "StyleHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3
gui.IgnoreGuiInset = true

local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0, 0.5) -- у левого края: центр экрана свободен для обзора
label.Position = UDim2.new(0, 24, 0.57, 0)
label.TextXAlignment = Enum.TextXAlignment.Left
label.Size = UDim2.fromOffset(520, 90)
label.BackgroundTransparency = 1
label.Font = Enum.Font.FredokaOne
label.TextSize = 46
label.TextColor3 = Color3.fromRGB(255, 193, 7)
label.TextStrokeColor3 = Color3.fromRGB(30, 42, 56)
label.TextStrokeTransparency = 0
label.Text = ""
label.Visible = false
label.Parent = gui

local scale = Instance.new("UIScale")
scale.Parent = label

gui.Parent = player:WaitForChild("PlayerGui")

local token = 0
local function show(text: string)
	token += 1
	local my = token
	local icon = Ui.setText(label, text)
	if icon then icon.ImageTransparency = 0 end
	label.Visible = true
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	scale.Scale = 0.55
	TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(1.5, function()
		if my ~= token then return end
		TweenService:Create(label, TweenInfo.new(0.45), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		if icon then TweenService:Create(icon, TweenInfo.new(0.45), {ImageTransparency = 1}):Play() end
		task.delay(0.5, function()
			if my == token then label.Visible = false end
		end)
	end)
end

local function fit()
	local vp = camera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

reward.OnClientEvent:Connect(function(text: any)
	if type(text) == "string" then show(text) end
end)
