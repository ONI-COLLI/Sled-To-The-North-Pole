--!strict
-- Включение/выключение ragdoll на сервере.
-- Поддерживает новые суставы (AnimationConstraint + BallSocket) и старые Motor6D.
local Players = game:GetService("Players")

local RagdollService = {}

local function joints(char: Model): {Instance}
	local list = {}
	for _, d in char:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") then
			local p0 = if d:IsA("Motor6D") then d.Part0 else (d.Attachment0 and d.Attachment0.Parent)
			-- корневой сустав не трогаем: HumanoidRootPart остаётся прикреплён к торсу
			if p0 and p0.Name ~= "HumanoidRootPart" then table.insert(list, d) end
		end
	end
	return list
end

-- старым Motor6D-ригам нужны BallSocket, новым они уже выданы движком
local function ensureSockets(char: Model)
	for _, m in char:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 and m.Part0.Name ~= "HumanoidRootPart" then
			if not m.Parent:FindFirstChild(m.Name .. "RagdollSocket") then
				local a0 = Instance.new("Attachment"); a0.Name = m.Name .. "RagA0"; a0.CFrame = m.C0; a0.Parent = m.Part0
				local a1 = Instance.new("Attachment"); a1.Name = m.Name .. "RagA1"; a1.CFrame = m.C1; a1.Parent = m.Part1
				local bs = Instance.new("BallSocketConstraint"); bs.Name = m.Name .. "RagdollSocket"
				bs.Attachment0 = a0; bs.Attachment1 = a1; bs.LimitsEnabled = true; bs.TwistLimitsEnabled = true
				bs.UpperAngle = 45; bs.TwistLowerAngle = -30; bs.TwistUpperAngle = 30
				bs.Enabled = false; bs.Parent = m.Parent
			end
		end
	end
end

function RagdollService.setup(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	ensureSockets(char)
end

function RagdollService.isRagdolled(char: Model?): boolean
	return char ~= nil and char:GetAttribute("Ragdolled") == true
end

-- пока тело кувыркается, оно не должно активировать сиденья и другие триггеры
local function setTouch(char: Model, on: boolean)
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then p.CanTouch = on end
	end
end

function RagdollService.enable(char: Model, launch: Vector3)
	local who = Players:GetPlayerFromCharacter(char)
	if RagdollService.isRagdolled(char) or (who and who:GetAttribute("InScene")) then return end -- смотрит катсцену: с ног не собьёшь
	setTouch(char, false)
	char:SetAttribute("LaunchVel", launch)
	char:SetAttribute("Ragdolled", true)
	for _, j in joints(char) do
		(j :: any).Enabled = false
		local sock = j.Parent and j.Parent:FindFirstChild(j.Name .. "RagdollSocket")
		if sock then (sock :: BallSocketConstraint).Enabled = true end
	end
end

function RagdollService.disable(char: Model)
	if not RagdollService.isRagdolled(char) then return end
	for _, j in joints(char) do
		(j :: any).Enabled = true
		local sock = j.Parent and j.Parent:FindFirstChild(j.Name .. "RagdollSocket")
		if sock then (sock :: BallSocketConstraint).Enabled = false end
	end
	char:SetAttribute("Ragdolled", false)
	-- касания возвращаем чуть позже, когда персонаж уже встал
	task.delay(0.6, function()
		if char.Parent and not RagdollService.isRagdolled(char) then setTouch(char, true) end
	end)
end

-- лежит ли тело на чём-то и с какой скоростью едет эта опора (сани)
local floorRay = RaycastParams.new()
floorRay.FilterType = Enum.RaycastFilterType.Exclude
floorRay.RespectCanCollide = true
-- другие упавшие и вещи в полёте телу не опора: иначе вставал бы прямо в воздухе
pcall(function()
	if game:GetService("PhysicsService"):IsCollisionGroupRegistered("Ragdoll") then floorRay.CollisionGroup = "Ragdoll" end
end)
local function floorUnder(char: Model, torso: BasePart): Vector3?
	floorRay.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(torso.Position, Vector3.new(0, -3.4, 0), floorRay)
	return hit and (hit.Instance :: BasePart):GetVelocityAtPosition(hit.Position)
end

-- встаём сразу, как тело отскакало своё и легло (RagdollClient гасит скорость сам), но не позже maxTime.
-- minTime длиннее SOON не ждём: лежать и ждать скучно
local SOON = 0.6
function RagdollService.recover(char: Model, minTime: number, maxTime: number, onDone: (() -> ())?)
	task.spawn(function()
		local t0 = os.clock()
		local still = 0
		task.wait(math.min(minTime, SOON))
		while char.Parent and RagdollService.isRagdolled(char) and os.clock() - t0 < maxTime do
			local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
			local floor = torso and floorUnder(char, torso)
			local v = if torso then (torso.AssemblyLinearVelocity - (floor or Vector3.zero)).Magnitude else 0
			local dt = task.wait(0.05)
			still = if v < 5 then still + dt else 0
			-- в верхней точке полёта скорость тоже мала: без опоры ждём дольше (повис на чём-то)
			if still >= (if floor then 0.1 else 0.5) then break end
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if char.Parent and hum and hum.Health > 0 then -- погибший так и лежит
			char:SetAttribute("SoftRise", true) -- встаёт само: клиент поднимает плавно
			RagdollService.disable(char)
		end
		if onDone then onDone() end
	end)
end

local function onPlayer(p: Player)
	p.CharacterAdded:Connect(function(c) task.defer(RagdollService.setup, c) end)
	if p.Character then RagdollService.setup(p.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do onPlayer(p) end

return RagdollService
