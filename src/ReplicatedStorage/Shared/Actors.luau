--!strict
-- Двойники игроков для катсцен: та же внешность, свои позы. Живут только у зрителя, настоящие тела в это время спрятаны.
-- Суставы двойника убраны, все части закреплены: место каждой считаем сами от таза к кистям. Поэтому физика и анимации
-- сцене не мешают, и поза одинакова при старых суставах (Motor6D) и новых (AnimationConstraint).
local CollectionService = game:GetService("CollectionService")
local A = CFrame.Angles

local Actors = {}

export type Pose = {[string]: CFrame}
type Joint = { name: string, a: BasePart, b: BasePart, c0: CFrame, c1: CFrame, now: CFrame }
export type Actor = {
	model: Model, name: string, root: BasePart, joints: {Joint}, lift: number, leg: number, scale: number, head: BasePart?, hand: {[string]: BasePart?},
	drop: number, lean: CFrame, face: any,
}

-- углы как в Tumble: X у плеча и бедра — вперёд, у колена минус — согнуто, у пояса минус — вперёд, у шеи плюс — вверх; Z — в сторону
local function limbs(t: {[string]: {number}}): Pose
	local p: Pose = {}
	for k, v in t do p[k] = A(v[1], v[2] or 0, v[3] or 0) end
	return p
end
Actors.limbs = limbs
local POSE: {[string]: (t: number, seed: number) -> (Pose, number)} = {}
Actors.POSE = POSE
-- второе число — насколько ниже обычного таз, в длинах ноги
function POSE.stand(t, seed)
	local s = math.sin(t * 2.1 + seed)
	return limbs({ LeftShoulder = { 0.05, 0, -0.12 - s * 0.02 }, RightShoulder = { 0.05, 0, 0.12 + s * 0.02 }, LeftElbow = { 0.18 }, RightElbow = { 0.18 }, Waist = { s * 0.02 }, Neck = { -s * 0.03, math.sin(t * 0.7 + seed * 3) * 0.15 } }), 0
end
function POSE.sit(t, seed)
	local s = math.sin(t * 2.3 + seed)
	return limbs({ LeftHip = { 1.5, 0, -0.1 }, RightHip = { 1.5, 0, 0.1 }, LeftKnee = { -1.35 }, RightKnee = { -1.35 }, LeftShoulder = { 0.55, 0, -0.05 }, RightShoulder = { 0.55, 0, 0.05 }, LeftElbow = { 0.7 }, RightElbow = { 0.7 }, Waist = { s * 0.03 }, Neck = { s * 0.03, math.sin(t * 0.9 + seed * 3) * 0.2 } }), 0
end
function POSE.walk(t, seed)
	local s = math.sin(t * 9 + seed)
	return limbs({ LeftHip = { s * 0.6 }, RightHip = { -s * 0.6 }, LeftKnee = { -0.35 - math.max(0, -s) * 0.7 }, RightKnee = { -0.35 - math.max(0, s) * 0.7 }, LeftShoulder = { -s * 0.6, 0, -0.1 }, RightShoulder = { s * 0.6, 0, 0.1 }, LeftElbow = { 0.5 }, RightElbow = { 0.5 }, Waist = { -0.08, s * 0.08 } }), 0.03
end
function POSE.run(t, seed)
	local s = math.sin(t * 15 + seed)
	return limbs({ LeftHip = { 0.25 + s * 1.05 }, RightHip = { 0.25 - s * 1.05 }, LeftKnee = { -0.8 - math.max(0, -s) * 0.9 }, RightKnee = { -0.8 - math.max(0, s) * 0.9 }, LeftShoulder = { -s * 1.1, 0, -0.15 }, RightShoulder = { s * 1.1, 0, 0.15 }, LeftElbow = { 1.35 }, RightElbow = { 1.35 }, Waist = { -0.3, s * 0.12 }, Neck = { 0.2 } }), 0.08
end
-- присел, закрыл голову руками, дрожит
function POSE.cower(t, seed)
	local s = math.sin(t * 34 + seed) * 0.05
	return limbs({ LeftHip = { 1.75, 0, -0.15 }, RightHip = { 1.75, 0, 0.15 }, LeftKnee = { -2.1 }, RightKnee = { -2.1 }, LeftShoulder = { 2.75 + s, 0, 0.35 }, RightShoulder = { 2.75 - s, 0, -0.35 }, LeftElbow = { 1.9 }, RightElbow = { 1.9 }, Waist = { -0.7 + s }, Neck = { -0.55 } }), 0.55
end
-- набирает воздух: откинулся назад, руки к груди
function POSE.breath(t, seed)
	local s = math.sin(t * 22 + seed) * 0.035
	return limbs({ LeftShoulder = { 0.5, 0, -0.55 }, RightShoulder = { 0.5, 0, 0.55 }, LeftElbow = { 1.9 }, RightElbow = { 1.9 }, Waist = { 0.32 + s }, Neck = { 0.55 + s * 2 }, LeftKnee = { -0.15 }, RightKnee = { -0.15 }, LeftHip = { 0.1 }, RightHip = { 0.1 } }), 0.01
end
-- чихнул: согнулся пополам
function POSE.sneeze(_t, _seed)
	return limbs({ LeftShoulder = { -0.9, 0, -0.5 }, RightShoulder = { 1.7, 0, -0.35 }, LeftElbow = { 0.3 }, RightElbow = { 2.1 }, Waist = { -1.05 }, Neck = { -0.6 }, LeftKnee = { -0.6 }, RightKnee = { -0.6 }, LeftHip = { 0.75 }, RightHip = { 0.75 } }), 0.12
end
function POSE.cough(t, seed)
	local s = math.max(0, math.sin(t * 8.5 + seed)) ^ 2
	return limbs({ LeftShoulder = { 0.2, 0, -0.15 }, RightShoulder = { 1.35, 0, -0.45 }, LeftElbow = { 0.4 }, RightElbow = { 2.1 }, Waist = { -0.15 - s * 0.4 }, Neck = { -0.15 - s * 0.3 }, LeftKnee = { -0.2 }, RightKnee = { -0.2 }, LeftHip = { 0.2 }, RightHip = { 0.2 } }), 0.03
end
-- показывает рукой вперёд и чуть вверх
function POSE.point(t, seed)
	local s = math.sin(t * 5 + seed) * 0.05
	return limbs({ RightShoulder = { 1.75 + s, 0, 0.05 }, RightElbow = { 0.05 }, LeftShoulder = { 0.1, 0, -0.2 }, LeftElbow = { 0.4 }, Waist = { 0.05, 0.15 }, Neck = { 0.15 } }), 0
end
-- развёл руками и пожал плечами
function POSE.shrug(t, seed)
	local s = math.sin(t * 6 + seed) * 0.06
	return limbs({ LeftShoulder = { 0.45 + s, 0, -0.75 }, RightShoulder = { 0.45 + s, 0, 0.75 }, LeftElbow = { 1.35, -0.7 }, RightElbow = { 1.35, 0.7 }, Waist = { 0.08 }, Neck = { 0.05, 0, 0.22 } }), 0
end
-- руки на поясе, качает головой
function POSE.cross(t, seed)
	return limbs({ LeftShoulder = { -0.25, 0, -0.75 }, RightShoulder = { -0.25, 0, 0.75 }, LeftElbow = { 1.5, -1.1 }, RightElbow = { 1.5, 1.1 }, Waist = { 0.03 }, Neck = { -0.12, math.sin(t * 7 + seed) * 0.35 } }), 0
end
-- задрал голову
function POSE.lookup(t, seed)
	local s = math.sin(t * 1.7 + seed)
	return limbs({ LeftShoulder = { 0.05, 0, -0.18 }, RightShoulder = { 0.05, 0, 0.18 }, LeftElbow = { 0.2 }, RightElbow = { 0.2 }, Waist = { 0.16 }, Neck = { 0.6, s * 0.12 } }), 0
end
function POSE.cheer(t, seed)
	local s = math.sin(t * 12 + seed)
	return limbs({ LeftShoulder = { 2.75 + s * 0.2, 0, -0.35 }, RightShoulder = { 2.75 - s * 0.2, 0, 0.35 }, LeftElbow = { 0.3 }, RightElbow = { 0.3 }, Waist = { 0.12 }, Neck = { 0.25 } }), 0
end

---------------------------------------------------------------- двойник
local function clean(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("BillboardGui") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("ProximityPrompt") or d:IsA("Highlight") or d:IsA("Sound") or d:IsA("AudioPlayer") or d:IsA("AudioEmitter")
			or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("IKControl") or d:IsA("Animator") or d:IsA("Constraint") and not d:IsA("AnimationConstraint") then d:Destroy() end
	end
	for _, d in m:GetChildren() do if d:IsA("Model") and d.Name ~= "RoleWear" then d:Destroy() end end -- вещь, что была в руках
	for _, d in m:GetDescendants() do for _, t in CollectionService:GetTags(d) do CollectionService:RemoveTag(d, t) end end
	for _, t in CollectionService:GetTags(m) do CollectionService:RemoveTag(m, t) end
	for k in m:GetAttributes() do m:SetAttribute(k, nil) end
end
function Actors.make(char: Model, name: string, parent: Instance): Actor?
	local real = char:FindFirstChildOfClass("Humanoid")
	if not real or not char:FindFirstChild("HumanoidRootPart") then return nil end
	local was = char.Archivable
	char.Archivable = true
	local m = char:Clone()
	char.Archivable = was
	if not m then return nil end
	m.Name = "Actor"
	clean(m)
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = m:FindFirstChildOfClass("Humanoid")
	if not root or not hum then m:Destroy() return nil end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.EvaluateStateMachine = false
	-- суставы: от таза дальше, каждый следующий держится за уже найденную часть
	local found: {Joint} = {}
	for _, d in m:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local p, q = d.Attachment0, d.Attachment1
			if p and q and p.Parent and q.Parent and p.Parent:IsA("BasePart") and q.Parent:IsA("BasePart") then
				table.insert(found, { name = d.Name, a = p.Parent :: BasePart, b = q.Parent :: BasePart, c0 = p.CFrame, c1 = q.CFrame:Inverse(), now = CFrame.identity })
			end
			d:Destroy()
		elseif d:IsA("Motor6D") then
			if d.Part0 and d.Part1 then table.insert(found, { name = d.Name, a = d.Part0, b = d.Part1, c0 = d.C0, c1 = d.C1:Inverse(), now = CFrame.identity }) end
			d:Destroy()
		end
	end
	local order: {Joint} = {}
	local known: {[BasePart]: boolean?} = { [root] = true }
	for _ = 1, 8 do
		for i = #found, 1, -1 do
			local j = found[i]
			if known[j.a] and not known[j.b] then known[j.b] = true; table.insert(order, j); table.remove(found, i) end
		end
	end
	-- шапки, волосы и вещи роли приварены: запоминаем, как они стоят, и везём сами
	for _ = 1, 6 do
		local more = false
		for _, d in m:GetDescendants() do
			local p, q: BasePart?
			if d:IsA("JointInstance") or d:IsA("WeldConstraint") then p, q = (d :: any).Part0, (d :: any).Part1 end
			if not p or not q or known[p] == known[q] then continue end
			local a, b = if known[p] then p else q, if known[p] then q else p
			known[b] = true; more = true
			table.insert(order, { name = "", a = a, b = b, c0 = a.CFrame:ToObjectSpace(b.CFrame), c1 = CFrame.identity, now = CFrame.identity })
		end
		if not more then break end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy()
		elseif d:IsA("BasePart") then
			if not known[d] then d:Destroy() continue end
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Anchored = true
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
	end
	root.Transparency = 1
	local up, low, foot = m:FindFirstChild("LeftUpperLeg") :: BasePart?, m:FindFirstChild("LeftLowerLeg") :: BasePart?, m:FindFirstChild("LeftFoot") :: BasePart?
	local leg = if up and low and foot then up.Size.Y + low.Size.Y + foot.Size.Y * 0.5 else 2
	local head = m:FindFirstChild("Head") :: BasePart?
	m.Parent = parent
	return {
		model = m, name = name, root = root, joints = order, lift = hum.HipHeight + root.Size.Y / 2, leg = leg * 0.82, scale = math.clamp(root.Size.Y / 2, 0.6, 1.6), head = head,
		hand = { Right = m:FindFirstChild("RightHand") :: BasePart?, Left = m:FindFirstChild("LeftHand") :: BasePart? },
		drop = 0, lean = CFrame.identity, face = head and head:FindFirstChildOfClass("FaceControls"),
	}
end

-- ставит двойника: at — точка на земле и куда смотрит (сидя — место таза); pose — имя позы; rate — как быстро тело к ней приходит (math.huge — сразу).
-- more — свои углы поверх позы; lean — наклон всего тела вокруг ступней
function Actors.pose(a: Actor, at: CFrame, pose: string, t: number, seed: number, dt: number, rate: number?, more: Pose?, lean: CFrame?, seated: boolean?)
	local want, drop = POSE[pose](t, seed)
	local k = 1 - math.exp(-dt * (rate or 12))
	if rate == math.huge then k = 1 end
	a.drop += (drop - a.drop) * k
	a.lean = a.lean:Lerp(lean or CFrame.identity, k)
	local list: {BasePart}, to: {CFrame} = { a.root }, { at * a.lean * CFrame.new(0, if seated then 0 else a.lift - a.drop * a.leg, 0) }
	local where: {[BasePart]: CFrame} = { [a.root] = to[1] }
	for _, j in a.joints do
		local w = (more and more[j.name]) or want[j.name] or CFrame.identity
		j.now = j.now:Lerp(w, k)
		local cf = where[j.a] * j.c0 * j.now * j.c1
		where[j.b] = cf
		table.insert(list, j.b); table.insert(to, cf)
	end
	workspace:BulkMoveTo(list, to, Enum.BulkMoveMode.FireCFrameChanged)
end

-- лицо: только у тех голов, где оно умеет двигаться. Остальные играют телом
local FACE: {[string]: {[string]: number}} = {
	calm = {}, awe = { JawDrop = 0.6, LeftEyeUpperLidRaiser = 1, RightEyeUpperLidRaiser = 1, LeftInnerBrowRaiser = 1, RightInnerBrowRaiser = 1 },
	squint = { EyesLookUp = 0.4, LeftEyeClosed = 0.55, RightEyeClosed = 0.55, LeftBrowLowerer = 0.7, RightBrowLowerer = 0.7, JawDrop = 0.35 },
	shut = { LeftEyeClosed = 1, RightEyeClosed = 1, LeftBrowLowerer = 1, RightBrowLowerer = 1, JawDrop = 0.5 },
	smile = { LeftLipCornerPuller = 1, RightLipCornerPuller = 1, LeftCheekRaiser = 0.7, RightCheekRaiser = 0.7 },
	sad = { LeftLipCornerDown = 0.9, RightLipCornerDown = 0.9, LeftInnerBrowRaiser = 1, RightInnerBrowRaiser = 1 },
}
local KEYS: {[string]: boolean} = {}
for _, f in FACE do for k in f do KEYS[k] = true end end
function Actors.look(a: Actor, face: string)
	local f = a.face
	if not f or not FACE[face] then return end
	for k in KEYS do pcall(function() f[k] = FACE[face][k] or 0 end) end
end
-- тот же двойник, засыпанный пылью: без картинок, одним цветом
function Actors.dust(a: Actor, color: Color3)
	for _, d in a.model:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") then d:Destroy() end
	end
	for _, d in a.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = color; d.Material = Enum.Material.Slate; d.Reflectance = 0
			if d:IsA("MeshPart") then d.TextureID = "" end
		elseif d:IsA("SpecialMesh") then d.TextureId = ""; d.VertexColor = Vector3.new(color.R, color.G, color.B) end
	end
end
function Actors.show(a: Actor, on: boolean, box: Instance) a.model.Parent = if on then box else nil end
function Actors.destroy(a: Actor) a.model:Destroy() end

return Actors
