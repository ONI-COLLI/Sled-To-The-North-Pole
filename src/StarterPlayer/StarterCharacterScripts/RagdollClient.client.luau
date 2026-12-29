--!strict
-- Ragdoll на клиенте (физика персонажа принадлежит клиенту):
--  * Humanoid в Physics + PlatformStand, чтобы он не гасил полёт
--  * импульс вылета даём, когда персонаж уже отсоединён от саней (несколько кадров подряд)
--  * руки и ноги сталкиваются с миром (группа Ragdoll не сталкивается сама с собой)
--  * скользкие конечности, чтобы тело катилось по снегу
local RunService = game:GetService("RunService")
local char = script.Parent :: Model
local hum = char:WaitForChild("Humanoid") :: Humanoid
local root = char:WaitForChild("HumanoidRootPart") :: BasePart

local SLIPPY = PhysicalProperties.new(0.9, 0.25, 0.25, 1, 1)
local saved: {[BasePart]: {collide: boolean, group: string, props: PhysicalProperties?}} = {}
local conn: RBXScriptConnection? = nil

local function limbs(): {BasePart}
	local list = {}
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") then table.insert(list, p) end
	end
	return list
end

local function startRagdoll()
	hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	hum.PlatformStand = true
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	table.clear(saved)
	for _, p in limbs() do
		saved[p] = { collide = p.CanCollide, group = p.CollisionGroup, props = p.CustomPhysicalProperties }
		p.CollisionGroup = "Ragdoll"
		p.CustomPhysicalProperties = SLIPPY
	end
	local launch = char:GetAttribute("LaunchVel")
	local pushed = 0
	local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 22
	if conn then conn:Disconnect() end
	conn = RunService.PreSimulation:Connect(function()
		if not char:GetAttribute("Ragdolled") then return end
		-- Humanoid сам выключает столкновения конечностей — включаем каждый кадр
		for p in saved do
			if p ~= root then p.CanCollide = true end
			if p.CollisionGroup ~= "Ragdoll" then p.CollisionGroup = "Ragdoll" end -- сервер мог сменить группу позже (вылет из саней)
		end
		root.CanCollide = false
		if hum:GetState() ~= Enum.HumanoidStateType.Physics then hum:ChangeState(Enum.HumanoidStateType.Physics) end
		-- импульс даём три кадра подряд: пока размонтируется сиденье, первый может потеряться
		if typeof(launch) == "Vector3" and pushed < 3 and not hum.SeatPart then
			pushed += 1
			for p in saved do
				p.AssemblyLinearVelocity = launch
				p.AssemblyAngularVelocity = spin
			end
		end
	end)
end

local function stopRagdoll()
	if conn then conn:Disconnect(); conn = nil end
	for p, s in saved do
		if p.Parent then
			p.CollisionGroup = s.group
			p.CustomPhysicalProperties = s.props
			p.CanCollide = s.collide
		end
	end
	table.clear(saved)
	root.CanCollide = true
	hum.PlatformStand = false
	hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
	hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
	-- встаём ровно: убираем наклон, сохраняя направление взгляда
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	root.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 2, 0), root.Position + Vector3.new(0, 2, 0) + look.Unit)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	hum:ChangeState(Enum.HumanoidStateType.GettingUp)
end

local function onChanged()
	if char:GetAttribute("Ragdolled") then startRagdoll() else stopRagdoll() end
end
char:GetAttributeChangedSignal("Ragdolled"):Connect(onChanged)
