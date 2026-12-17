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

type Rig = { attachment: Attachment, force: VectorForce, wall: BasePart, weld: WeldConstraint, placed: number?, lo: Vector3?, hi: Vector3? }
local rigs: {[Model]: Rig} = {}

-- габарит видимых частей саней в осях base (упор и невидимые детали не в счёт)
local function extents(sled: Model, base: BasePart): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in sled:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "PushWall" and d.Transparency < 1 then
			local cf = base.CFrame:ToObjectSpace(d.CFrame)
			local h = d.Size / 2
			for _, k in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
				Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local v = cf * (h * k)
				lo = lo:Min(v); hi = hi:Max(v)
			end
		end
	end
	return lo, hi
end

-- упор ставится на стоянке: к тому времени у саней уже есть багажник и украшения
local function placeWall(sled: Model, base: BasePart, rig: Rig)
	local lo, hi = extents(sled, base)
	if lo.X == math.huge then return end
	rig.lo, rig.hi = lo, hi
	local wall = rig.wall
	local cf = base.CFrame * CFrame.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2 + 1, hi.Z - 0.3)
	if (wall.CFrame.Position - cf.Position).Magnitude < 0.05 and (wall.Size.X - (hi.X - lo.X)) ^ 2 < 0.01 then return end
	-- сварку на время снимаем: иначе CFrame упора двигает все сани
	rig.weld.Enabled = false
	wall.Size = Vector3.new(hi.X - lo.X, hi.Y - lo.Y, 0.6)
	wall.CFrame = cf
	rig.weld.Enabled = true
end

local function setupSled(sled: Instance)
	-- шаблон в ServerStorage тоже с меткой Sled: ему упор не нужен (иначе копия приедет в новые сани)
	if not sled:IsA("Model") or rigs[sled] or not sled:IsDescendantOf(workspace) then return end
	local base = sled.PrimaryPart
	if not base then return end
	for _, c in sled:GetChildren() do if c.Name == "PushWall" then c:Destroy() end end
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
	-- невидимый упор у заднего края: багажник низкий, без упора толкающий заходит на сани.
	-- с прицепом упор выключен, чтобы не цеплять его на поворотах. Место — placeWall
	local wall = Instance.new("Part")
	wall.Name = "PushWall"
	wall.Transparency = 1; wall.Massless = true; wall.CanQuery = false; wall.CanTouch = false
	wall.Size = Vector3.new(1, 1, 0.6)
	wall.CFrame = base.CFrame
	wall.Parent = sled
	local weld = Instance.new("WeldConstraint"); weld.Part0 = base; weld.Part1 = wall; weld.Parent = wall
	local function syncWall() wall.CanCollide = sled:GetAttribute("Slot_Hitch") ~= "Trailer" end
	syncWall()
	sled:GetAttributeChangedSignal("Slot_Hitch"):Connect(syncWall)
	rigs[sled] = { attachment = att, force = force, wall = wall, weld = weld }
	sled.Destroying:Connect(function()
		rigs[sled] = nil
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)

-- кто сейчас толкает: атрибут Pushing на персонаже, по нему клиент ставит руки на сани (Hands)
local pushing: {[Model]: boolean} = {}
local function pushers(rig: Rig, base: BasePart, forward: Vector3): number
	local count = 0
	-- сани длинные (багажник сзади): меряем от заднего края, а не от центра
	local lo, hi = rig.lo, rig.hi
	if not lo or not hi then return 0 end
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local rear = hi.Z -- +Z у base смотрит назад
	local half = (hi.X - lo.X) / 2
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if char and hum and root and hum.Health > 0 and not hum.SeatPart then
			local delta = root.Position - base.Position
			local back = -delta:Dot(forward)
			local move = hum.MoveDirection
			if back >= rear - P.Behind and back <= rear + P.Reach
				and math.abs(delta:Dot(right)) <= half + 1.5
				and math.abs(delta.Y) <= 8
				and move.Magnitude > 0.1
				and move:Dot(forward) >= P.MinDot
			then
				count += 1
				pushing[char] = true
			end
		end
	end
	return math.min(count, P.MaxPushers)
end

RunService.Heartbeat:Connect(function()
	table.clear(pushing)
	for sled, rig in rigs do
		local base = sled.PrimaryPart
		if not base or not base.Parent then continue end
		local state = RunState.get("State")
		local forward = Vector3.new(base.CFrame.LookVector.X, 0, base.CFrame.LookVector.Z)
		if forward.Magnitude > 0.01 then forward = forward.Unit end
		if (base.Anchored or not rig.lo) and os.clock() - (rig.placed or 0) > 1 then
			rig.placed = os.clock()
			placeWall(sled, base, rig)
		end
		if (state ~= "Riding" and state ~= "Camp") or base.Anchored then
			rig.force.Force = Vector3.zero
			continue
		end
		local n = pushers(rig, base, forward)
		local speed = base.AssemblyLinearVelocity.Magnitude
		if n > 0 and speed < P.MaxSpeed then
			rig.force.Force = forward * base.AssemblyMass * P.Accel * n
		else
			rig.force.Force = Vector3.zero
		end
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c then
			local v = if pushing[c] then true else nil
			if c:GetAttribute("Pushing") ~= v then c:SetAttribute("Pushing", v) end
		end
	end
end)
