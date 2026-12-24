--!strict
-- Уехали далеко от дороги: стрелка и метры до неё, в смертельной метели — предупреждение.
-- Атрибуты RoadDist, RoadPoint и Storm ставит OffRoadService.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local HINT, DANGER = Color3.fromRGB(255, 193, 7), Color3.fromRGB(255, 95, 85)

local gui = Instance.new("ScreenGui")
gui.Name = "OffRoadHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 3; gui.Enabled = false
local scale = Instance.new("UIScale"); scale.Parent = gui
local box = Instance.new("Frame")
box.AnchorPoint = Vector2.new(0.5, 0); box.Position = UDim2.new(0.5, 0, 0, 140); box.Size = UDim2.fromOffset(430, 64)
box.BackgroundColor3 = Color3.fromRGB(30, 42, 56); box.BackgroundTransparency = 0.15; box.Parent = gui
local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 14); corner.Parent = box
local stroke = Instance.new("UIStroke"); stroke.Thickness = 2; stroke.Parent = box
local arrow = Instance.new("TextLabel")
arrow.AnchorPoint = Vector2.new(0.5, 0.5); arrow.Position = UDim2.fromOffset(36, 32); arrow.Size = UDim2.fromOffset(44, 44)
arrow.BackgroundTransparency = 1; arrow.Font = Enum.Font.FredokaOne; arrow.TextSize = 38; arrow.Text = "▲"; arrow.Parent = box
local function label(y: number, size: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Position = UDim2.fromOffset(72, y); t.Size = UDim2.new(1, -84, 0, 26); t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne; t.TextSize = size; t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = box
	return t
end
local title, sub = label(7, 21), label(32, 17)
sub.TextColor3 = Color3.new(1, 1, 1)
gui.Parent = player:WaitForChild("PlayerGui")

RunService.PreRender:Connect(function()
	local point = player:GetAttribute("RoadPoint") :: Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not point or not root or not hum or hum.Health <= 0 then gui.Enabled = false return end
	-- под открытым окном остаётся только предупреждение о смертельной метели
	if Ui.isMenuOpen() and not player:GetAttribute("Storm") then gui.Enabled = false return end
	gui.Enabled = true
	local cam = workspace.CurrentCamera
	scale.Scale = math.clamp(math.min(cam.ViewportSize.X / 1280, cam.ViewportSize.Y / 720), 0.6, 1.2)
	local to = (point - root.Position) * Vector3.new(1, 0, 1)
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	local right = cam.CFrame.RightVector
	arrow.Rotation = math.deg(math.atan2(to:Dot(right), to:Dot(if look.Magnitude > 0.01 then look.Unit else -right:Cross(Vector3.yAxis))))
	local storm = player:GetAttribute("Storm") ~= nil
	local color = if storm then DANGER else HINT
	if storm and os.clock() % 0.8 < 0.25 then color = Color3.new(1, 1, 1) end
	local hot = game:GetService("ReplicatedStorage").RunInfo:GetAttribute("Hot") ~= nil
	Ui.setText(title, if storm then (if hot then "🔥 SCORCHING WIND! Turn back!" else "❄ DEADLY BLIZZARD! Turn back!") else "⚠ You are far from the road")
	sub.Text = (if storm then (if hot then "You are burning up  ·  road %d m" else "You are freezing to death  ·  road %d m") else "Follow the arrow back  ·  road %d m"):format(math.floor(to.Magnitude + 0.5))
	title.TextColor3 = color; arrow.TextColor3 = color; stroke.Color = color
end)
