--!strict
-- M8: толкание саней пешком. Игрок стоит сзади и идёт в сторону саней;
-- сервер добавляет силу через отдельный VectorForce. Сила растёт с числом
-- толкающих. SledService не правится: его Drive остаётся как был.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)

local P = Config.Push
if not P or not P.Enabled then return end

type Rig = { attachment: Attachment, force: VectorForce }
local rigs: {[Model]: Rig} = {}

local function setupSled(sled: Instance)
	if not sled:IsA("Model") or rigs[sled] then return end
	local base = sled.PrimaryPart
	if not base then return end
	local att = Instance.new("Attachment")
	att.Name = "PushAttach"
	att.Parent = base
	local force = Instance.new("VectorForce")
	force.Name = "PushForce"
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = base
	rigs[sled] = { attachment = att, force = force }
	sled.Destroying:Connect(function()
		rigs[sled] = nil
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)

local function pushers(base: BasePart, forward: Vector3): number
	local count = 0
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and hum and root and hum.Health > 0 and not hum.SeatPart then
			local delta = root.Position - base.Position
			local move = hum.MoveDirection
			if delta.Magnitude <= P.Radius
				and delta:Dot(forward) <= -P.Behind
				and move.Magnitude > 0.1
				and move:Dot(forward) >= P.MinDot
			then
				count += 1
			end
		end
	end
	return math.min(count, P.MaxPushers)
end

RunService.Heartbeat:Connect(function()
	for sled, rig in rigs do
		local base = sled.PrimaryPart
		if not base or not base.Parent then continue end
		local state = RunState.get("State")
		local forward = Vector3.new(base.CFrame.LookVector.X, 0, base.CFrame.LookVector.Z)
		if forward.Magnitude > 0.01 then forward = forward.Unit end
		if (state ~= "Riding" and state ~= "Camp") or base.Anchored then
			rig.force.Force = Vector3.zero
			continue
		end
		local n = pushers(base, forward)
		local speed = base.AssemblyLinearVelocity.Magnitude
		if n > 0 and speed < P.MaxSpeed then
			rig.force.Force = forward * base.AssemblyMass * P.Accel * n
		else
			rig.force.Force = Vector3.zero
		end
	end
end)
