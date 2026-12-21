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

-- только что взятая деталь плавно летит от того места, где лежала, к руке
local FLY_TIME = 0.35
local fly: {[Model]: {from: Vector3, at: number}} = {}

RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then return end
	for _, m in char:GetChildren() do
		if not m:IsA("Model") or not (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then continue end
		local prim = m.PrimaryPart
		local hold = prim and prim:FindFirstChild("KitHold") :: AlignPosition?
		if not hold then continue end
		-- вперёд считаем по горизонтали взгляда: глядя под ноги, точка не должна уходить в плечо
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
		local right = Vector3.new(-flat.Z, 0, flat.X)
		local at = if firstPerson() then camera.CFrame.Position + flat * 1.9 + right * 0.55 + Vector3.yAxis * (look.Y * 1.2 - 1.25)
			else (root.CFrame * CFrame.new(0.9, 0.5, -2.2)).Position
		-- не выше головы и не ниже колен, чтобы не поднимать полоз над собой, глядя вверх;
		-- длинную деталь держат за край у плеча, второй конец волочится сзади по снегу
		local y = if m:GetAttribute("CarryLong") then root.Position.Y + 1.0
			else math.clamp(at.Y, root.Position.Y - 1.6, root.Position.Y + 1.6)
		local goal = Vector3.new(at.X, y, at.Z)
		local f = fly[m]
		if not f then
			local grab = prim:FindFirstChild("KitGrab") :: Attachment?
			f = { from = if grab then grab.WorldPosition else prim.Position, at = os.clock() }
			fly[m] = f
		end
		local k = math.clamp((os.clock() - f.at) / FLY_TIME, 0, 1)
		k = 1 - (1 - k) ^ 3
		hold.Position = f.from:Lerp(goal, k)
	end
	for m in fly do
		if m.Parent ~= char then fly[m] = nil end
	end
end)
