--!strict
-- Руки персонажей: держат вещь, толкают сани (Pushing), работают у подсказки (HandsAt).
-- Вещь в руках приварена (HoldWeld): в кулаке — к правой кисти, в двух руках — к телу, поэтому не отстаёт никогда.
-- Кисти ставит IKControl (R15) в положение и поворот хвата; цели — точки на самом теле, без сглаживания на ходу.
-- У R6 сгибать нечего: рука целиком поворачивается в плече. Позы считает каждый клиент для всех игроков.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")

local Grip = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Grip"))
local ViewArms = require(ReplicatedStorage.Shared:WaitForChild("ViewArms"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HandsWork") :: RemoteEvent
local poseRemote = ReplicatedStorage.Remotes:WaitForChild("HoldPose") :: UnreliableRemoteEvent

type Arm = { ik: IKControl?, hand: BasePart?, palm: Attachment?, joint: Motor6D?, target: Attachment, w: number, at: Vector3?, want: CFrame? }
type Rig = { char: Model, root: BasePart, hum: Humanoid, left: Arm, right: Arm, pose: CFrame?, weld: Weld?, from: CFrame, since: number, pull: number, first: boolean?, hand: BasePart? }
local rigs: {[Model]: Rig} = {}

local function arm(char: Model, root: BasePart, hum: Humanoid, side: string): Arm?
	local target = Instance.new("Attachment"); target.Name = "HandsTarget_" .. side
	target.Parent = root
	local torso = char:FindFirstChild("Torso")
	local joint = torso and torso:FindFirstChild(side .. " Shoulder")
	if joint and joint:IsA("Motor6D") then return { joint = joint, target = target, w = 0 } end -- R6
	local upper, hand = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "Hand")
	if not upper or not hand then target:Destroy() return nil end
	local ik = Instance.new("IKControl")
	ik.Name = "Hands" .. side
	ik.Type = Enum.IKControlType.Transform
	ik.ChainRoot = upper
	ik.EndEffector = hand
	ik.Target = target
	ik.SmoothTime = 0
	ik.Weight = 0
	ik.Enabled = false
	ik.Parent = hum
	return { ik = ik, hand = hand :: BasePart, palm = hand:FindFirstChild(side .. "GripAttachment") :: Attachment?, target = target, w = 0 }
end

local function setup(char: Model)
	if rigs[char] then return end
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not hum or not root then return end
	if hum.RigType == Enum.HumanoidRigType.R6 then char:WaitForChild("Torso", 5) else char:WaitForChild("RightHand", 5); char:WaitForChild("LeftHand", 5) end
	if rigs[char] then return end
	local l, r = arm(char, root, hum, "Left"), arm(char, root, hum, "Right")
	if not l or not r then return end
	rigs[char] = { char = char, root = root, hum = hum, left = l, right = r, from = CFrame.identity, since = 0, pull = 0 }
	char.Destroying:Connect(function() rigs[char] = nil end)
end

local function watch(p: Player)
	if p.Character then task.spawn(setup, p.Character) end
	p.CharacterAdded:Connect(function(c) task.spawn(setup, c) end)
end
for _, p in Players:GetPlayers() do watch(p) end
Players.PlayerAdded:Connect(watch)

-- что персонаж несёт: деталь саней или кузова (PartsService кладёт её в персонажа)
local function carried(char: Model): Model?
	for _, c in char:GetChildren() do
		if c:IsA("Model") and (c:GetAttribute("KitPart") or c:GetAttribute("PartId")) and not c:GetAttribute("Flying") then return c end
	end
	return nil
end

-- предметы в руках по игрокам (PropService ставит Holder = UserId), собираются раз за кадр
local propOf: {[number]: Model} = {}
local function collectProps()
	table.clear(propOf)
	for _, m in CollectionService:GetTagged("Prop") do
		local id = m:GetAttribute("Holder") :: number?
		if id then propOf[id] = m end
	end
end

-- вещь у руки: крепление ставим туда, где ей место, и говорим, где при этом кисти (в осях тела)
local FLY = 0.22 -- взятая вещь подлетает к руке, а не прыгает в неё
-- свой вид изнутри: вещь стоит перед камерой, а не в кисти, руки рисует ViewArms
local function viewFirst(char: Model, hum: Humanoid): boolean
	return char == player.Character and player:GetAttribute("FirstPerson") ~= false and not char:GetAttribute("Ragdolled") and hum.Health > 0
end

-- вышел из первого лица (или упал): вещь снова там, где её закрепил сервер, — в кисти или у тела
local function handBack(rig: Rig)
	if not rig.first then return end
	rig.first = false
	local weld, part = rig.weld, rig.hand
	local item = weld and weld.Part1
	if weld and weld.Parent and item and part and part.Parent then
		weld.C0 = part.CFrame:ToObjectSpace(item.CFrame) * weld.C1
		weld.Part0 = part
	end
	rig.weld = nil
end

-- от первого лица: вещь крепим к опоре у камеры там, где она видна, и говорим, куда дотянуться рукам (точки в мире)
local function holdFirst(rig: Rig, m: Model, weld: Weld, dt: number): (Vector3?, Vector3?)
	local item = weld.Part1 :: BasePart?
	if not item then return nil, nil end
	local root, cam = rig.root, workspace.CurrentCamera.CFrame
	local box, size = m:GetAttribute("HoldBox") :: CFrame?, m:GetAttribute("HoldSize") :: Vector3?
	local bsize = size or item.Size
	local fist = weld:GetAttribute("Palm") ~= nil
	if rig.weld ~= weld then
		rig.weld = weld; rig.since = os.clock(); rig.first = false
		ViewArms.reset()
	end
	local stand = ViewArms.carrier()
	if not rig.first or weld.Part0 ~= stand then
		-- взял или вернулся из третьего лица: подлетает оттуда, где была
		rig.first = true
		rig.from = root.CFrame:ToObjectSpace(item.CFrame * (box or CFrame.identity))
		if weld.Part0 ~= stand then rig.hand = weld.Part0 end
		weld.Part0 = stand
	end
	local want = root.CFrame * (Grip.mine or CFrame.new(Grip.front(bsize)))
	local at = ViewArms.sway(want, cam, root, rig.hum.SeatPart ~= nil, (m:GetAttribute("Kg") :: number?) or 1, dt)
	local k = math.clamp((os.clock() - rig.since) / FLY, 0, 1)
	k = 1 - (1 - k) ^ 3
	local pose = rig.from:Lerp(root.CFrame:ToObjectSpace(at), k)
	Grip.shown = pose
	at = root.CFrame * pose
	stand.CFrame = at
	weld.C0 = (box or CFrame.identity):Inverse() * weld.C1
	if fist then
		local _, fore = Grip.points(bsize)
		return if fore and bsize.Z >= 2.4 and weld:GetAttribute("Aimed") then at * fore - cam.RightVector * 0.2 - cam.UpVector * 0.1 else nil, at * weld.C1.Position
	end
	local a, b = Grip.pair(pose, bsize, m:GetAttribute("HoldL") :: Vector3?, m:GetAttribute("HoldR") :: Vector3?, 0.5)
	return root.CFrame * a.Position, root.CFrame * b.Position
end

local function holdItem(rig: Rig, m: Model, weld: Weld, dt: number): (CFrame?, CFrame?, boolean?)
	local char = rig.char
	local item = weld.Part1 :: BasePart?
	if not item then return nil, nil end
	local mine = char == player.Character
	local box, size = m:GetAttribute("HoldBox") :: CFrame?, m:GetAttribute("HoldSize") :: Vector3?
	local bsize = size or item.Size
	handBack(rig)
	local fresh = rig.weld ~= weld
	if fresh then rig.weld = weld; rig.from = weld.C0; rig.since = os.clock(); rig.pose = nil end
	-- где вещь: своя — где решил PropClient или PartsCarry, чужая — где держит её хозяин
	local fist = weld.Part0 ~= rig.root
	local want = (if mine then Grip.mine else char:GetAttribute("HoldPose") :: CFrame?)
		or (if fist then CFrame.new(Grip.arms(char).right + Vector3.new(0, -0.6, -1.5)) else CFrame.new(Grip.front(bsize)))
	local pose = if mine or not rig.pose then want else (rig.pose :: CFrame):Lerp(want, 1 - math.exp(-dt * 14))
	rig.pose = pose
	local k = math.clamp((os.clock() - rig.since) / FLY, 0, 1)
	k = 1 - (1 - k) ^ 3
	local thick = 0.5
	local lh, lgrip = Grip.hand(char, "Left")
	if lh then thick = math.min(lh.Size.X, lh.Size.Z) end
	if fist then
		local palm = (weld:GetAttribute("Palm") :: CFrame?) or CFrame.identity
		if mine then Grip.shown = pose end
		-- рукоять всегда в ладони, а поворот доводим сами: запястье гнётся не во все стороны, а ствол обязан смотреть в цель
		local hand = weld.Part0 :: BasePart
		local turn = hand.CFrame.Rotation:Inverse() * (rig.root.CFrame * pose * weld.C1).Rotation
		weld.C0 = rig.from:Lerp(CFrame.new(palm.Position) * turn, k)
		-- длинную вещь поддерживает и левая, если достаёт
		local fore = Grip.left(char, CFrame.identity, pose, bsize)
		if weld:GetAttribute("Aimed") then
			-- оружие: ладони идут в точки хвата, поворот кисти — как ляжет рука
			return if fore then CFrame.new(fore) else nil, pose * weld.C1, true
		end
		return if fore and lh then (pose.Rotation + fore) * lgrip:Inverse() else nil, pose * weld.C1 * palm:Inverse()
	end
	local hl, hr = m:GetAttribute("HoldL") :: Vector3?, m:GetAttribute("HoldR") :: Vector3?
	-- руки коротки — придвигаем вещь к телу, чтобы обе кисти лежали на ней (хозяин от первого лица видит её дальше)
	local arms = Grip.arms(char)
	local need = 0
	for _ = 1, 5 do
		local a, b = Grip.pair(pose + Vector3.zAxis * need, bsize, hl, hr, thick)
		local over = math.max((a.Position - arms.left).Magnitude, (b.Position - arms.right).Magnitude) - arms.reach
		if over <= 0.01 then break end
		need = math.min(need + over * 1.3, 2.6)
	end
	rig.pull = if fresh then need else rig.pull + (need - rig.pull) * (1 - math.exp(-dt * 10))
	pose += Vector3.zAxis * rig.pull
	if mine then Grip.shown = pose end
	weld.C0 = rig.from:Lerp(pose * (box or CFrame.identity):Inverse(), k)
	return Grip.pair(pose, bsize, hl, hr, thick)
end

-- длинная деталь волочится по физике: ладони на ней там, где взяли
local function holdLong(rig: Rig, m: Model, grab: Attachment): (Vector3?, Vector3?)
	local cf = rig.root.CFrame
	local right = cf.RightVector
	local bb, size = m:GetBoundingBox()
	local pa, pb = m:GetAttribute("HoldL") :: Vector3?, m:GetAttribute("HoldR") :: Vector3?
	if pa and pb then
		local a, b = bb * pa, bb * pb
		local across = b - a
		if across:Dot(right) < 0 then a, b = b, a end
		if m:GetAttribute("HoldFace") then return a - cf.LookVector * 0.15, b - cf.LookVector * 0.15 end
		if across.Magnitude > 0.02 and math.abs(across.Unit:Dot(right)) > 0.6 then return a - right * 0.25, b + right * 0.25 end
	end
	local a, b = Grip.palms(grab.WorldPosition, bb, size, right)
	return a - right * 0.2, b + right * 0.2
end

-- руки за работой, без вещи: толкают сани или тянутся к подсказке (точки в мире)
local function workAt(rig: Rig, t: number): (Vector3?, Vector3?)
	local char, cf = rig.char, rig.root.CFrame
	local right = cf.RightVector
	local pushAt = char:GetAttribute("PushAt") :: Vector3?
	if char:GetAttribute("Pushing") and pushAt and (pushAt - cf.Position).Magnitude < 9 then
		-- толкает за край (ПКМ): ладони на точке саней, плечи то давят, то перехватывают
		local s = math.sin(t * 8) * 0.12
		local into = (pushAt - cf.Position).Unit
		return pushAt - right * 0.45 - into * (0.15 + s), pushAt + right * 0.45 - into * (0.15 - s)
	end
	if char:GetAttribute("Pushing") then
		-- упирается в сани: руки вперёд на уровне груди, чуть «шагают»
		local s = math.sin(t * 8) * 0.12
		local at = cf.Position + cf.LookVector * 1.9 + Vector3.yAxis * 0.35
		return at - right * 0.75 + cf.LookVector * s, at + right * 0.75 - cf.LookVector * s
	end
	local at = char:GetAttribute("HandsAt") :: Vector3?
	if at then
		-- работает: руки у точки, понемногу двигаются, будто крутят и стучат
		local s = math.sin(t * 11) * 0.18
		return at - right * 0.35 + Vector3.yAxis * s, at + right * 0.35 - Vector3.yAxis * s
	end
	return nil, nil
end

---------------------------------------------------------------- вид от первого лица
-- Своё тело не видно совсем, руки вместо настоящих рисует ViewArms. Камера чуть впереди шеи (CameraOffset)
local ARM_PARTS = { Left = { "LeftUpperArm", "LeftLowerArm", "LeftHand", "Left Arm" }, Right = { "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm" } }
local offset = Vector3.zero
RunService:BindToRenderStep("ArmsVisible", Enum.RenderPriority.Last.Value, function(dt)
	local char = player.Character
	local rig = char and rigs[char]
	if not char or not rig then return end
	local fp = player:GetAttribute("FirstPerson") ~= false and not char:GetAttribute("Ragdolled") and rig.hum.Health > 0
	if fp then
		for _, names in ARM_PARTS do
			for _, n in names do
				local d = char:FindFirstChild(n) :: BasePart?
				if d and d.LocalTransparencyModifier ~= 1 then d.LocalTransparencyModifier = 1 end
			end
		end
	end
	local to = if fp and rig.hum.SeatPart == nil then Vector3.new(0, 0.2, -0.4) else Vector3.zero
	if (to - offset).Magnitude > 0.001 then
		offset = offset:Lerp(to, math.min(1, dt * 12))
		rig.hum.CameraOffset = offset
	elseif rig.hum.CameraOffset ~= to then offset = to; rig.hum.CameraOffset = to end
	-- камера прячет всё, что внутри персонажа; деталь в руках (и только что брошенная) должна быть видна
	for _, m in char:GetChildren() do
		if not m:IsA("Model") or not (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then continue end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.LocalTransparencyModifier ~= 0 then d.LocalTransparencyModifier = 0 end
		end
	end
end)

---------------------------------------------------------------- каждый кадр
local function apply(rig: Rig, a: Arm, side: number, hold: CFrame?, at: Vector3?, byPalm: boolean?, dt: number)
	local on = hold ~= nil or at ~= nil
	a.w += ((if on then 1 else 0) - a.w) * math.min(1, dt * 14)
	local to: CFrame? = hold
	if to and byPalm and a.hand and a.palm then
		-- IK ведёт середину кисти: отступаем от точки хвата на ладонь, как кисть повёрнута сейчас
		local rot = rig.root.CFrame:ToObjectSpace(a.hand.CFrame).Rotation
		to = CFrame.new(to.Position - rot * a.palm.Position)
	end
	if at then
		-- точку в мире сглаживаем в осях тела и держим в пределах руки перед грудью
		local arms = Grip.arms(rig.char)
		local shoulder = if side < 0 then arms.left else arms.right
		local lp = rig.root.CFrame:PointToObjectSpace(at)
		lp = Vector3.new(lp.X, lp.Y, math.min(lp.Z, -0.75)) - shoulder
		if lp.Magnitude > arms.reach then lp = lp.Unit * arms.reach end
		lp += shoulder
		local sm = if a.at then a.at:Lerp(lp, 1 - math.exp(-dt * 20)) else lp
		a.at = sm
		to = CFrame.new(sm) * CFrame.Angles(math.pi / 2, 0, 0) -- пальцы вперёд, ладони внутрь
	elseif a.w < 0.02 then a.at = nil end
	if to then a.want = to; a.target.CFrame = to end
	local ik = a.ik
	if ik then
		if on then
			-- у оружия важно место ладони, поворот кисти — как ляжет рука; остальное кисть держит вместе с поворотом
			local kind = if byPalm then Enum.IKControlType.Position else Enum.IKControlType.Transform
			if ik.Type ~= kind then ik.Type = kind end
		end
		ik.Weight = a.w
		local en = a.w > 0.02
		if ik.Enabled ~= en then ik.Enabled = en end
	end
end

local sentAt, sent = 0, nil :: CFrame?
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	collectProps()
	for char, rig in rigs do
		if not char.Parent then continue end
		Grip.follow(char, rig.root, dt)
		local lc: CFrame?, rc: CFrame? = nil, nil
		local lp: Vector3?, rp: Vector3? = nil, nil
		local held: Weld? = nil
		local vl: Vector3?, vr: Vector3? = nil, nil
		local byPalm: boolean? = nil
		if rig.hum.Health > 0 and not char:GetAttribute("Ragdolled") then
			local owner = Players:GetPlayerFromCharacter(char)
			local m = (owner and propOf[owner.UserId]) or carried(char)
			local prim = m and m.PrimaryPart
			local weld = prim and prim:FindFirstChild("HoldWeld") :: Weld?
			local grab = prim and prim:FindFirstChild("KitGrab") :: Attachment?
			if m and weld and weld.Enabled and viewFirst(char, rig.hum) then
				held = weld
				vl, vr = holdFirst(rig, m, weld, dt)
			elseif m and weld and weld.Enabled then
				held = weld
				lc, rc, byPalm = holdItem(rig, m, weld, dt)
			elseif m and grab then lp, rp = holdLong(rig, m, grab)
			elseif not m and rig.hum.SeatPart == nil then lp, rp = workAt(rig, t) end
		end
		if not held then handBack(rig); rig.weld = nil; rig.pose = nil; rig.first = nil end
		if char == player.Character then
			if viewFirst(char, rig.hum) then
				ViewArms.update(char, workspace.CurrentCamera.CFrame, vl or lp, vr or rp, dt)
			else ViewArms.hide() end
		end
		apply(rig, rig.left, -1, lc, lp, byPalm, dt)
		apply(rig, rig.right, 1, rc, rp, byPalm, dt)
	end
	-- своё положение вещи — остальным, до 12 раз в секунду и только когда изменилось
	local pose = Grip.mine
	if pose and t - sentAt > 1 / 12 and (not sent or (sent.Position - pose.Position).Magnitude > 0.02 or sent.LookVector:Dot(pose.LookVector) < 0.9998 or t - sentAt > 1) then
		sentAt = t; sent = pose
		poseRemote:FireServer(pose)
	end
end)

-- R6: рука — одна деталь, IK ей не нужен. После анимации поворачиваем её в плече так, чтобы кисть пришла к хвату
RunService.PreSimulation:Connect(function()
	for _, rig in rigs do
		for _, a in {rig.left, rig.right} do
			local j, want = a.joint, a.want
			if not j or not want or a.w < 0.02 or not j.Part0 or not j.Part1 then continue end
			local palm = Vector3.new(0, -j.Part1.Size.Y / 2, 0)
			local base = j.Part0.CFrame * j.C0
			local goal = base:PointToObjectSpace(rig.root.CFrame * (want * palm))
			local from = j.C1:PointToObjectSpace(palm) -- кисть в осях сустава
			if goal.Magnitude < 0.05 or from.Magnitude < 0.05 then continue end
			local turn = CFrame.fromRotationBetweenVectors(from.Unit, goal.Unit)
			j.Transform = j.Transform:Lerp(turn, a.w)
		end
	end
end)

---------------------------------------------------------------- работа у подсказок
-- держит кнопку (H у трещины, прицеп и т. п.) — руки к подсказке; ставит деталь — короткое движение
local function promptPoint(prompt: ProximityPrompt): Vector3?
	local par = prompt.Parent
	if par and par:IsA("Attachment") then return par.WorldPosition end
	if par and par:IsA("BasePart") then return par.Position end
	return nil
end

ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	local at = promptPoint(prompt)
	if at then remote:FireServer(at) end
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function()
	remote:FireServer(nil)
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.HoldDuration > 0 then remote:FireServer(nil) return end
	if prompt.Name ~= "InstallPrompt" then return end
	-- «поставить»: руки к саням на полсекунды
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	remote:FireServer(root.Position + root.CFrame.LookVector * 2 + Vector3.yAxis * 0.2)
	task.delay(0.5, function() remote:FireServer(nil) end)
end)
