--!strict
-- Деталь саней в руках висит по физике (PartsService: точка хвата KitGrab и AlignPosition KitHold).
-- Физикой владеет несущий, поэтому точку у руки двигаем здесь каждый кадр: перед камерой от первого лица,
-- перед грудью от третьего. Длинная деталь качается, бьётся о деревья, камни и сани и волочится по снегу;
-- сиденье или фонарь (KitTurn) держат перед собой ровно, в двух руках (место — Shared/Grip).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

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

-- вещь в руках и в полёте упирается в сани только у того, кто её держит (атрибут SolidFor): для остальных и для сервера
-- она в группе Held и саней не касается, поэтому столкнуть их ею нельзя (группы — PropService)
local solid: {[BasePart]: boolean} = {}
local function solidOf(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("SolidFor") ~= player.UserId then return end
	-- брошенный предмет сквозь видимые детали саней падает на сиденья и пол (Thrown), в руках упирается и в них (Carried)
	local want = if m:GetAttribute("Thrown") and not m:GetAttribute("Holder") then "Thrown" else "Carried"
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d.CollisionGroup == want then continue end
		if d.CollisionGroup == "Held" or d.CollisionGroup == "Carried" or d.CollisionGroup == "Thrown" then
			d.CollisionGroup = want; solid[d] = true
		end
	end
end
RunService.Heartbeat:Connect(function()
	local char = player.Character
	if char then
		for _, m in char:GetChildren() do
			-- своё тело упирается в сани тоже только у себя (группа Walker, см. PropService)
			if m:IsA("BasePart") then
				if m.CollisionGroup == "Characters" then m.CollisionGroup = "Walker" end
			else solidOf(m) end
		end
	end
	for _, m in CollectionService:GetTagged("Prop") do solidOf(m) end
	for d in solid do
		local m = d:FindFirstAncestorOfClass("Model")
		if not m or m:GetAttribute("SolidFor") == player.UserId then
			if not m then solid[d] = nil end
			continue
		end
		solid[d] = nil
		if m:GetAttribute("SolidFor") and (d.CollisionGroup == "Carried" or d.CollisionGroup == "Thrown") then d.CollisionGroup = "Held" end -- теперь её держит другой
	end
end)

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
