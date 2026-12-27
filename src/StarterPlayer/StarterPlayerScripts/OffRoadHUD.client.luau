--!strict
-- Уехали далеко от дороги: стрелка и метры до неё, в смертельной метели — предупреждение.
-- Атрибуты RoadDist, RoadPoint и Storm ставит OffRoadService.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local HINT, DANGER = Color3.fromRGB(255, 193, 7), Color3.fromRGB(255, 95, 85)

-- одна строка общей стопки сверху (Ui.top), слева от неё крутится стрелка
local title = Ui.top(10)
title.TextSize = 17; title.TextTruncate = Enum.TextTruncate.None
title.AutomaticSize = Enum.AutomaticSize.X; title.Size = UDim2.fromOffset(0, 21)
local arrow = Ui.label(title, "▲", 14, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, -14, 0.5, 0), Size = UDim2.fromOffset(16, 16) })
Ui.ink(arrow)

RunService.PreRender:Connect(function()
	local point = player:GetAttribute("RoadPoint") :: Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not point or not root or not hum or hum.Health <= 0 then title.Visible = false return end
	-- под открытым окном остаётся только предупреждение о смертельной метели
	if Ui.isMenuOpen() and not player:GetAttribute("Storm") then title.Visible = false return end
	title.Visible = true
	local cam = workspace.CurrentCamera
	local to = (point - root.Position) * Vector3.new(1, 0, 1)
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	local right = cam.CFrame.RightVector
	arrow.Rotation = math.deg(math.atan2(to:Dot(right), to:Dot(if look.Magnitude > 0.01 then look.Unit else -right:Cross(Vector3.yAxis))))
	local storm = player:GetAttribute("Storm") ~= nil
	local color = if storm then DANGER else HINT
	if storm and os.clock() % 0.8 < 0.25 then color = Color3.new(1, 1, 1) end
	local hot = game:GetService("ReplicatedStorage").RunInfo:GetAttribute("Hot") ~= nil
	title.Text = (if storm then (if hot then "SCORCHING WIND, turn back!  ·  road %d m" else "DEADLY BLIZZARD, turn back!  ·  road %d m") else "Far from the road  ·  %d m"):format(math.floor(to.Magnitude + 0.5))
	title.TextColor3 = color; arrow.TextColor3 = color
end)
