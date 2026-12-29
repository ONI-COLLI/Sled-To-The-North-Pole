--!strict
-- M7: пешком по ледяной дороге персонаж скользит. Скорость ставит сервер (OnFootService),
-- здесь направление ходьбы меняется с инерцией: после управления игрока, до физики.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local S = require(ReplicatedStorage.Shared.Config).OnFoot
if not S.Enabled or not S.IceSlide then return end

local player = Players.LocalPlayer
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
-- группа Carried видит и каркас, и доски саней с прицепом (PropService)
local deckParams = RaycastParams.new()
deckParams.FilterType = Enum.RaycastFilterType.Include
deckParams.CollisionGroup = "Carried"
deckParams.RespectCanCollide = true
local slide: Vector3? = nil -- текущая скорость скольжения, nil — не на льду

RunService:BindToRenderStep("IceSlide", Enum.RenderPriority.Character.Value, function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local track = workspace:FindFirstChild("Track")
	if not char or not hum or not root or not track or hum.SeatPart or hum.WalkSpeed <= 0 or char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then slide = nil return end
	rayParams.FilterDescendantsInstances = {track}
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), rayParams)
	if not hit or hit.Instance:GetAttribute("Surface") ~= "Ice" then slide = nil return end
	-- лёд под полозьями, а ноги на санях: там не скользят
	local sled = workspace:FindFirstChild("Sled")
	if sled then
		deckParams.FilterDescendantsInstances = {sled}
		if workspace:Raycast(root.Position, Vector3.new(0, -hit.Distance, 0), deckParams) then slide = nil return end
	end

	local v = slide or root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local dir = hum.MoveDirection
	local goal = dir * hum.WalkSpeed
	local step = (if dir.Magnitude > 0.05 then S.IceAccel else S.IceFriction) * dt
	local delta = goal - v
	v = if delta.Magnitude <= step then goal else v + delta.Unit * step
	if v.Magnitude > hum.WalkSpeed then v = v.Unit * hum.WalkSpeed end
	slide = v
	hum:Move(v / hum.WalkSpeed, false)
end)
