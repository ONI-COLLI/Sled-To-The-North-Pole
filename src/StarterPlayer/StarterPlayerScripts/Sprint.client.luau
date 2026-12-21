--!strict
-- Бег пешком: держишь Shift (L3 на геймпаде) — бежишь, пока хватает выносливости.
-- Скорость и выносливость считает сервер (OnFootService), здесь только кнопка и полоска.
-- В санях Shift — мотор (SledController): бег там не включается, сервер это проверяет.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local player = Players.LocalPlayer
local SP = Config.OnFoot and Config.OnFoot.Sprint
if not SP then return end
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SprintInput") :: RemoteEvent

-- кнопка (Input Action System)
local ctx = Instance.new("InputContext"); ctx.Name = "OnFootContext"
local action = Instance.new("InputAction"); action.Name = "Sprint"; action.Parent = ctx
local kb = Instance.new("InputBinding"); kb.Name = "KeyboardBinding"; kb.KeyCode = Enum.KeyCode.LeftShift; kb.Parent = action
local gp = Instance.new("InputBinding"); gp.Name = "GamepadBinding"; gp.KeyCode = Enum.KeyCode.ButtonL3; gp.Parent = action
ctx.Parent = player:WaitForChild("PlayerScripts")
action.Pressed:Connect(function() remote:FireServer(true) end)
action.Released:Connect(function() remote:FireServer(false) end)

-- полоска снизу по центру: видна, только пока выносливость не полная
local gui = Instance.new("ScreenGui"); gui.Name = "StaminaHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 2
local back = Instance.new("Frame"); back.AnchorPoint = Vector2.new(0.5, 1); back.Position = UDim2.new(0.5, 0, 1, -70)
back.Size = UDim2.fromOffset(240, 8); back.BorderSizePixel = 0; back.BackgroundColor3 = Color3.fromRGB(30, 42, 56)
back:SetAttribute("NoSkin", true); back.Parent = gui
local c1 = Instance.new("UICorner"); c1.CornerRadius = UDim.new(1, 0); c1.Parent = back
local stroke = Instance.new("UIStroke"); stroke.Thickness = 1.5; stroke.Color = Color3.fromRGB(16, 24, 36); stroke.Parent = back
local fill = Instance.new("Frame"); fill.BorderSizePixel = 0; fill.Size = UDim2.fromScale(1, 1); fill.Parent = back
local c2 = Instance.new("UICorner"); c2.CornerRadius = UDim.new(1, 0); c2.Parent = fill
gui.Parent = player:WaitForChild("PlayerGui")

local FRESH = Color3.fromRGB(120, 220, 255)
local TIRED = Color3.fromRGB(240, 96, 80)
local shown, alpha = 1, 1 -- плавные доля и прозрачность
RunService.RenderStepped:Connect(function(dt)
	local st = math.clamp(((player:GetAttribute("Stamina") :: number?) or SP.Max) / SP.Max, 0, 1)
	shown += (st - shown) * (1 - math.exp(-dt * 10))
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local want = if st < 0.999 and not (hum and hum.SeatPart) then 0 else 1
	alpha += (want - alpha) * (1 - math.exp(-dt * 6))
	fill.Size = UDim2.fromScale(shown, 1)
	fill.BackgroundColor3 = if player:GetAttribute("Tired") then TIRED else FRESH
	back.BackgroundTransparency = 0.35 + 0.65 * alpha
	fill.BackgroundTransparency = alpha
	stroke.Transparency = 0.3 + 0.7 * alpha
	back.Visible = alpha < 0.98
end)
