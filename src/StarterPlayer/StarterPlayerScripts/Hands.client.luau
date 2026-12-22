--!strict
-- Руки персонажей через IKControl (R15): несёт деталь — держит её снизу двумя руками,
-- толкает сани (Pushing) — руки вперёд на сани, работает у подсказки (HandsAt) — тянется к ней.
-- Позы считает каждый клиент для всех игроков; состояние приходит атрибутами с сервера.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")

local Grip = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Grip"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HandsWork") :: RemoteEvent

type Arm = { ik: IKControl, target: Attachment }
type Rig = { char: Model, root: BasePart, hum: Humanoid, left: Arm, right: Arm, weight: number, wl: number, wr: number, sl: Vector3?, sr: Vector3? }
local rigs: {[Model]: Rig} = {}

local function arm(char: Model, hum: Humanoid, side: string): Arm?
	local upper = char:FindFirstChild(side .. "UpperArm")
	local hand = char:FindFirstChild(side .. "Hand")
	if not upper or not hand then return nil end -- R6: рук для IK нет
	local target = Instance.new("Attachment"); target.Name = "HandsTarget_" .. side
	target.Parent = workspace.Terrain
	local ik = Instance.new("IKControl")
	ik.Name = "Hands" .. side
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot = upper :: Instance
	ik.EndEffector = hand :: Instance
	ik.Target = target
	ik.SmoothTime = 0.03 -- больше — рука догоняет тело с опозданием и дрожит на ходу
	ik.Weight = 0
	ik.Enabled = false
	ik.Parent = hum
	return { ik = ik, target = target }
end

local function setup(char: Model)
	if rigs[char] then return end
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not hum or not root then return end
	char:WaitForChild("RightHand", 5)
	local l, r = arm(char, hum, "Left"), arm(char, hum, "Right")
	if not l or not r then return end
	rigs[char] = { char = char, root = root, hum = hum, left = l, right = r, weight = 0, wl = 0, wr = 0 }
	char.Destroying:Connect(function()
		local rig = rigs[char]
		rigs[char] = nil
		if rig then rig.left.target:Destroy(); rig.right.target:Destroy() end
	end)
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

-- куда тянуть руки (левая, правая); nil — эта рука свободна
local function goals(rig: Rig, t: number): (Vector3?, Vector3?)
	local char, root = rig.char, rig.root
	if rig.hum.Health <= 0 or rig.hum.SeatPart or char:GetAttribute("Ragdolled") then return nil, nil end
	local cf = root.CFrame
	local right = cf.RightVector
	local owner = Players:GetPlayerFromCharacter(char)
	local prop = owner and propOf[owner.UserId]
	local ph = prop and prop.PrimaryPart
	local att = ph and ph:FindFirstChild("HoldAtt") :: Attachment?
	if ph and att then
		if ph:FindFirstChild("HoldRot") then
			if prop:GetAttribute("TwoHands") then
				return Grip.palms(Grip.frontAt(ph.CFrame, ph.Size, -cf.LookVector), ph.CFrame, ph.Size, right)
			end
			-- оружие и инструмент: правая на рукояти (задняя часть), левая под стволом, докуда достаёт
			return Grip.left(char, cf, ph.CFrame, ph.Size), ph.CFrame * (Grip.points(ph.Size))
		end
		-- висит в руке там, где взяли: правая держит, левая свободна
		return nil, att.WorldPosition
	end
	local m = carried(char)
	local grab = m and m.PrimaryPart and m.PrimaryPart:FindFirstChild("KitGrab") :: Attachment?
	if grab then
		-- ладони по бокам детали у точки хвата, а не поверх неё. Свой игрок держит руки у точки,
		-- куда деталь тянут (KitHold), а не у качающейся детали: иначе руки болтаются вместе с ней
		local hold = owner == player and m and m.PrimaryPart and m.PrimaryPart:FindFirstChild("KitHold") :: AlignPosition?
		local bb, size = (m :: Model):GetBoundingBox()
		local g = grab.WorldPosition
		if hold then
			-- мелкую качку гасим, а если деталь упёрлась и отстала — руки тянутся за ней, а не держат воздух
			local gap = hold.Position - g
			if gap.Magnitude > 0.6 then gap = gap.Unit * 0.6 end
			bb += gap; g += gap
		end
		-- точки на самой детали нашёл сервер (sidesAt); если деталь развёрнута к нам боком — ладони под низ
		local pa, pb = (m :: Model):GetAttribute("HoldL") :: Vector3?, (m :: Model):GetAttribute("HoldR") :: Vector3?
		if pa and pb then
			local a, b = bb * pa, bb * pb
			local across = b - a
			if (m :: Model):GetAttribute("HoldFace") then
				if across:Dot(right) < 0 then a, b = b, a end
				return a - cf.LookVector * 0.15, b - cf.LookVector * 0.15
			end
			if across.Magnitude > 0.02 and math.abs(across.Unit:Dot(right)) > 0.6 then
				if across:Dot(right) < 0 then a, b = b, a end
				return a - right * 0.12, b + right * 0.12
			end
		end
		if not (m :: Model):GetAttribute("CarryLong") then g = Grip.frontAt(bb, size, -cf.LookVector) end
		return Grip.palms(g, bb, size, right)
	end
	if m then
		-- несёт перед собой: ладони под деталью, по краям
		local bb, size = m:GetBoundingBox()
		local under = bb.Position - Vector3.yAxis * (size.Y / 2)
		if math.max(size.X, size.Z) > 8 then
			-- длинная под правой рукой: держат её у тела, одна рука впереди другой
			local side = cf.Position + right * 1.1 + Vector3.yAxis * 0.1
			return side + cf.LookVector * 2.1, side + cf.LookVector * 1.1
		end
		local w = math.min(math.max(size.X, size.Z) / 2, 1.1)
		return under - right * w, under + right * w
	end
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

-- от первого лица камера прячет всё, что внутри персонажа; деталь в руках должна быть видна
RunService:BindToRenderStep("CarriedVisible", Enum.RenderPriority.Last.Value, function()
	local char = player.Character
	if not char then return end
	for _, m in char:GetChildren() do
		-- и брошенная тоже: пока летит, она ещё внутри персонажа
		if not m:IsA("Model") or not (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then continue end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end
		end
	end
end)

-- от первого лица свои руки видны, пока чем-то заняты (камера прячет персонажа целиком)
-- плечо у самой камеры и закрыло бы пол-экрана, поэтому видно только предплечье и кисть
local ARM_PARTS = { "LeftLowerArm", "LeftHand", "RightLowerArm", "RightHand" }
RunService:BindToRenderStep("ArmsVisible", Enum.RenderPriority.Last.Value, function()
	local char = player.Character
	local rig = char and rigs[char]
	if not rig then return end
	for i, n in ARM_PARTS do
		local w = if i <= 2 then rig.wl else rig.wr
		local part = char:FindFirstChild(n) :: BasePart?
		if part and w > 0.3 and part.LocalTransparencyModifier > 0 then part.LocalTransparencyModifier = 0 end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	collectProps()
	for _, rig in rigs do
		local a, b = goals(rig, t)
		local k = math.min(1, dt * 10)
		rig.wl += ((if a then 1 else 0) - rig.wl) * k
		rig.wr += ((if b then 1 else 0) - rig.wr) * k
		rig.weight = math.max(rig.wl, rig.wr)
		-- цель руки сглаживаем в осях тела: за телом рука идёт сразу, а качание предмета гасится;
		-- и не дальше вытянутой руки от плеча, чтобы руку не дёргало за отлетевшим предметом
		local cf = rig.root.CFrame
		local fk = 1 - math.exp(-dt * 14)
		for i, side in {rig.left, rig.right} do
			local g = if i == 1 then a else b
			local w = if i == 1 then rig.wl else rig.wr
			if g then
				local arms = Grip.arms(rig.char)
				local shoulder = if i == 1 then arms.left else arms.right
				local lp = cf:PointToObjectSpace(g)
				lp = Vector3.new(lp.X, lp.Y, math.min(lp.Z, -0.75)) -- всегда перед грудью: цель у самого плеча выворачивает руку
				lp -= shoulder
				if lp.Magnitude > arms.reach then lp = lp.Unit * arms.reach end
				lp += shoulder
				local prev = if i == 1 then rig.sl else rig.sr
				local sm = if prev then prev:Lerp(lp, fk) else lp
				if i == 1 then rig.sl = sm else rig.sr = sm end
				side.target.WorldPosition = cf * sm
			elseif w < 0.02 then
				if i == 1 then rig.sl = nil else rig.sr = nil end
			end
			side.ik.Weight = w
			local on = w > 0.02
			if side.ik.Enabled ~= on then side.ik.Enabled = on end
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
