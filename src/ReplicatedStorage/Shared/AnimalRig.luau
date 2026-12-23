--!strict
-- Кости зверей: точки вращения из Blender (blender/animals.py, PIVOTS) и сборка суставов.
-- Детали модели называются «Материал-Кость» (WolfFur-Head, Coal-FrontLLow); без кости — корпус (Torso).
-- Сервер собирает суставы (rig), клиент крутит их C0 (WolfFX, CritterFX). Старые волки (FrontLUp/FrontLPaw) тоже подходят.
local AnimalRig = {}

type Pivot = { at: Vector3, parent: string }
-- Blender: x — бок (L = +x), y — назад, z — вверх, единица = stud при масштабе 1
local RAW: {[string]: {[string]: {any}}} = {
	Wolf = {
		Head = {{0, -2.45, 3.9}}, Tail = {{0, 2.35, 3.55}},
		FrontLUp = {{0.72, -1.8, 2.9}}, FrontLLow = {{0.72, -1.7, 1.55}, "FrontLUp"},
		BackLUp = {{0.72, 1.75, 2.9}}, BackLLow = {{0.72, 2.25, 1.6}, "BackLUp"},
		FrontRUp = {{-0.72, -1.8, 2.9}}, FrontRLow = {{-0.72, -1.7, 1.55}, "FrontRUp"},
		BackRUp = {{-0.72, 1.75, 2.9}}, BackRLow = {{-0.72, 2.25, 1.6}, "BackRUp"},
	},
	Deer = {
		Head = {{0, -2.0, 5.2}},
		FrontL = {{0.62, -1.7, 4.1}}, BackL = {{0.62, 2.15, 3.95}},
		FrontR = {{-0.62, -1.7, 4.1}}, BackR = {{-0.62, 2.15, 3.95}},
	},
	Hare = { Head = {{0, -0.3, 1.35}} },
	Bird = { Head = {{0, -0.2, 0.6}} },
	Crow = { Head = {{0, -0.7, 0.15}}, WingL = {{-0.5, 0.05, 0.15}}, WingR = {{0.5, 0.05, 0.15}} },
	Yeti = { Head = {{0, -0.6, 10.2}}, ArmL = {{-3.3, 0.2, 9.7}}, ArmR = {{3.3, 0.2, 9.7}} },
}
RAW.PolarBear = { Head = {{0, -4.1, 5.1}} }
RAW.IceGolem = { Head = {{0, -0.4, 9.4}}, ArmL = {{-4.1, 0.1, 8.4}}, ArmR = {{4.1, 0.1, 8.4}} }
RAW.Seal = { Head = {{0, -1.6, 1.7}} }
for s, x in { L = 1.35, R = -1.35 } do
	RAW.PolarBear["Front" .. s .. "Up"] = {{x, -2.5, 4.0}}
	RAW.PolarBear["Front" .. s .. "Low"] = {{x, -2.55, 1.95}, "Front" .. s .. "Up"}
	RAW.PolarBear["Back" .. s .. "Up"] = {{x, 2.9, 4.0}}
	RAW.PolarBear["Back" .. s .. "Low"] = {{x, 3.2, 1.95}, "Back" .. s .. "Up"}
end
-- вожак, лиса и хаски — тот же волк другого размера
for kind, k in { WolfLeader = 1.35, Fox = 0.5, Husky = 0.72 } do
	RAW[kind] = {}
	for b, v in RAW.Wolf do RAW[kind][b] = {{v[1][1] * k, v[1][2] * k, v[1][3] * k}, v[2]} end
end

-- точки в осях модели Roblox (x = −x, y = z, z = y)
AnimalRig.PIVOTS = {} :: {[string]: {[string]: Pivot}}
for kind, bones in RAW do
	local t: {[string]: Pivot} = {}
	for b, v in bones do
		local p = v[1]
		t[b] = { at = Vector3.new(-p[1], p[3], p[2]), parent = v[2] or "Torso" }
	end
	AnimalRig.PIVOTS[kind] = t
end

local LEGACY = { Paw = "Low" } -- старый волк: FrontLPaw едет вместе с FrontLLow
function AnimalRig.boneOf(name: string, kind: string): string?
	local bones = AnimalRig.PIVOTS[kind]
	if not bones then return nil end
	local b = string.match(name, "%-(%w+)$") or name
	b = string.gsub(b, "Paw$", LEGACY.Paw)
	if name == "HandL" or name == "HandR" then b = "Arm" .. string.sub(name, 5) end
	return if bones[b] then b else nil
end

local function volume(p: BasePart): number return p.Size.X * p.Size.Y * p.Size.Z end

-- model: детали уже на месте; body: невидимый корень (якорь); origin: где у модели точка (0,0,0) из Blender; scale: масштаб модели
-- Суставы — Weld «Joint» с атрибутом Bone; корпус висит на Body через кость Torso, лапы и голова — на корпусе.
function AnimalRig.rig(model: Model, body: BasePart, kind: string, origin: CFrame, scale: number)
	local bones = AnimalRig.PIVOTS[kind]
	local groups: {[string]: {BasePart}} = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= body then
			local tagged = p:GetAttribute("Bone")
			local b = (bones and ((typeof(tagged) == "string" and bones[tagged] and tagged) or AnimalRig.boneOf(p.Name, kind))) or "Torso"
			groups[b] = groups[b] or {}
			table.insert(groups[b], p)
		end
	end
	local anchors: {[string]: BasePart} = {}
	for b, list in groups do
		table.sort(list, function(a, c) return volume(a) > volume(c) end)
		anchors[b] = list[1]
		for i = 2, #list do
			local w = Instance.new("WeldConstraint"); w.Part0 = list[1]; w.Part1 = list[i]; w.Parent = list[i]
		end
	end
	local function joint(p0: BasePart, p1: BasePart, at: CFrame, bone: string)
		local w = Instance.new("Weld"); w.Name = "Joint"
		w.Part0 = p0; w.Part1 = p1; w.C0 = p0.CFrame:ToObjectSpace(at); w.C1 = p1.CFrame:ToObjectSpace(at)
		w:SetAttribute("Bone", bone)
		w.Parent = p1
	end
	local torso = anchors.Torso
	if torso then joint(body, torso, body.CFrame, "Torso") end
	if not bones then return end
	-- родитель раньше ребёнка: сначала кости на корпусе
	local order: {string} = {}
	for b in bones do if anchors[b] then table.insert(order, b) end end
	table.sort(order, function(a, c) return (if bones[a].parent == "Torso" then 0 else 1) < (if bones[c].parent == "Torso" then 0 else 1) end)
	for _, b in order do
		local pv = bones[b]
		local parent = anchors[pv.parent] or torso or body
		joint(parent, anchors[b], origin * CFrame.new(pv.at * scale), b)
	end
end

-- клиент: суставы модели по костям {Bone = {weld, C0 покоя}}
function AnimalRig.joints(model: Model): {[string]: {weld: Weld, c0: CFrame}}
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Name == "Joint" then
			local b = d:GetAttribute("Bone")
			if typeof(b) == "string" then out[b] = { weld = d, c0 = d.C0 } end
		end
	end
	return out
end

-- поворот вокруг точки сустава: pitch — кивок (+ вверх), yaw — влево-вправо, roll — наклон, в градусах
function AnimalRig.angles(pitch: number, yaw: number, roll: number): CFrame
	return CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
end

return AnimalRig
