--!strict
-- Деталь саней в руках висит по физике (PartsService: точка хвата KitGrab и AlignPosition KitHold).
-- Физикой владеет несущий, поэтому точку у руки двигаем здесь каждый кадр: перед камерой от первого лица,
-- перед грудью от третьего. Длинная деталь качается, бьётся о деревья, камни и сани и волочится по снегу;
-- сиденье или фонарь (KitTurn) держат перед собой ровно, в двух руках (место — Shared/Grip).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Grip = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Grip"))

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
		if not firstPerson() then
			flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.zAxis
			right = Vector3.new(-flat.Z, 0, flat.X)
		end
		local goal: Vector3
		local turn = prim:FindFirstChild("KitTurn") :: AlignOrientation?
		if turn then
			local _, size = m:GetBoundingBox()
			local at = Grip.front(size)
			goal = root.Position + flat * -at.Z + right * at.X + Vector3.yAxis * (at.Y + math.clamp(look.Y, -0.5, 0.6) * 0.5)
			turn.CFrame = CFrame.lookAlong(Vector3.zero, flat) * ((turn:GetAttribute("Local") :: CFrame?) or CFrame.identity)
		else
			-- за край у пояса, на расстоянии согнутых рук; второй конец волочится по снегу
			goal = root.Position + flat * 1.35 + right * 0.1 - Vector3.yAxis * 0.25
		end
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
