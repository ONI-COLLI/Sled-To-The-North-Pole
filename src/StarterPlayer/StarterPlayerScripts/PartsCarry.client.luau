--!strict
-- Деталь саней в руках висит по физике (PartsService: точка хвата KitGrab и AlignPosition KitHold).
-- Физикой владеет несущий, поэтому точку у руки двигаем здесь каждый кадр: перед камерой от первого лица,
-- перед грудью от третьего. Остальная деталь качается, бьётся о деревья, камни и сани и волочится по снегу.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function firstPerson(): boolean
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	return head ~= nil and (camera.CFrame.Position - head.Position).Magnitude < 1.5
end

RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then return end
	for _, m in char:GetChildren() do
		if not m:IsA("Model") or not (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then continue end
		local prim = m.PrimaryPart
		local hold = prim and prim:FindFirstChild("KitHold") :: AlignPosition?
		if not hold then continue end
		local at = if firstPerson() then (camera.CFrame * CFrame.new(0.7, -1.2, -2.8)).Position
			else (root.CFrame * CFrame.new(0.9, 0.5, -2.4)).Position
		-- не выше головы и не ниже колен, чтобы не поднимать полоз над собой, глядя вверх;
		-- длинную деталь держат за край у плеча, второй конец волочится сзади по снегу
		local y = if m:GetAttribute("CarryLong") then root.Position.Y + 1.2
			else math.clamp(at.Y, root.Position.Y - 1.6, root.Position.Y + 1.6)
		hold.Position = Vector3.new(at.X, y, at.Z)
	end
end)
