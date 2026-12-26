--!strict
-- Движения волков и оленей (workspace.Wolves): сервер двигает невидимое тело, а здесь под его скорость
-- шагают лапы, качается корпус, кивает и оглядывается голова, виляет хвост. Суставы собирает AnimalRig.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)

local A = AnimalRig.angles
type Joint = { weld: Weld, c0: CFrame }
type Beast = { model: Model, stride: number, run: number, root: BasePart, kind: string, last: Vector3, speed: number, t: number, joints: {[string]: Joint},
	scale: number, look: number, look2: number?, armL: number?, armR: number?, team: boolean?, lookTo: number, lookAt: number, seed: number }
local beasts: {[Model]: Beast} = {}

---------------------------------------------------------------- волк: галоп
local STRIDE = 20 -- studs за полный цикл галопа
local PHASE = { BackL = 0, BackR = 0.09, FrontL = 0.4, FrontR = 0.5 }
local SWING = { Front = {-0.8, 0.55, 1.5}, Back = {-0.6, 0.75, 1.1} } -- вынос вперёд, толчок назад, сгиб
local STANCE = 0.42 -- доля цикла, когда лапа на земле
---------------------------------------------------------------- олень: шаг и рысь
local DEER_STRIDE = 9

-- звери с волчьими лапами: длина скачка и скорость полного галопа
local GAIT: {[string]: {number}} = { PolarBear = {15, 11}, Fox = {9, 9}, Husky = {13, 12} }

local function set(b: Beast, bone: string, cf: CFrame)
	local j = b.joints[bone]
	if j then j.weld.C0 = j.c0 * cf end
end

local function add(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Live") then return end -- звери на костях: BeastFX
	local root = m:WaitForChild("Body", 5)
	if not root or not root:IsA("BasePart") then return end
	task.wait(0.5) -- суставы приходят с сервера вместе с моделью, даём им доехать
	local joints = AnimalRig.joints(m)
	if not m.Parent or next(joints) == nil then return end
	local kind = if m.Name == "Deer" or m.Name == "IceGolem" or m.Name == "Seal" or m.Name == "Yeti" then m.Name else "Wolf"
	local gait = GAIT[m.Name] or { STRIDE, 14 }
	beasts[m] = { model = m, stride = gait[1], run = gait[2], root = root, kind = kind, team = m:HasTag("TeamAnimal"), last = root.Position, speed = 0, t = math.random(), joints = joints,
		scale = if m.Name == "AlphaWolf" then 1.35 else 1, look = 0, lookTo = 0, lookAt = 0, seed = math.random() * 10 }
end

local folder = workspace:WaitForChild("Wolves")
folder.ChildAdded:Connect(add)
folder.ChildRemoved:Connect(function(m) beasts[m :: any] = nil end)
for _, m in folder:GetChildren() do task.spawn(add, m) end

-- упряжка саней (SledLook.addTeam)
local CollectionService = game:GetService("CollectionService")
CollectionService:GetInstanceAddedSignal("TeamAnimal"):Connect(function(m) add(m) end)
CollectionService:GetInstanceRemovedSignal("TeamAnimal"):Connect(function(m) beasts[m :: any] = nil end)
for _, m in CollectionService:GetTagged("TeamAnimal") do task.spawn(add, m) end

local function wolf(b: Beast, dt: number, now: number)
	if b.model:GetAttribute("Sleep") then
		-- спит на брюхе: лапы вытянуты, бок медленно поднимается
		for name in PHASE do
			local front = string.sub(name, 1, 1) == "F"
			set(b, name .. "Up", A(if front then 78 else -70, 0, 0))
			set(b, name .. "Low", A(if front then 8 else -12, 0, 0))
		end
		set(b, "Torso", CFrame.new(0, 0.1 * math.sin(now * 1.1 + b.seed), 0))
		set(b, "Head", A(-22, 14, 0))
		return
	end
	b.t += b.speed * dt / b.stride
	local k = math.clamp(b.speed / b.run, 0, 1) -- 0 — стоит, 1 — полный галоп
	for name, ph in PHASE do
		local u = (b.t - ph) % 1
		local sw = if string.sub(name, 1, 1) == "F" then SWING.Front else SWING.Back
		local fwd, back, fold = sw[1], sw[2], sw[3]
		local a, c
		if u < STANCE then
			a = fwd + (back - fwd) * u / STANCE
			c = fold * 0.12 * math.sin(math.pi * u / STANCE)
		else
			local s = (u - STANCE) / (1 - STANCE)
			a = back + (fwd - back) * (0.5 - 0.5 * math.cos(math.pi * s))
			c = fold * math.sin(math.pi * s) ^ 1.5
		end
		set(b, name .. "Up", CFrame.Angles(-a * k, 0, 0))
		set(b, name .. "Low", CFrame.Angles(-c * k, 0, 0))
	end
	local T = b.t * math.pi * 2
	local breathe = math.sin(now * 2.2 + b.seed) * (1 - k)
	-- корпус: в галопе качается нос-хвост и подпрыгивает, стоя — дышит
	set(b, "Torso", CFrame.new(0, 0.14 * b.scale * math.cos(2 * T) * k + 0.03 * breathe, 0) * A(-4 * math.sin(T) * k, 0, 1.5 * math.sin(T) * k))
	-- голова держит линию взгляда против качки корпуса; стоя — оглядывается
	set(b, "Head", A((4 * math.sin(T) - 3 * math.sin(2 * T)) * k - 2 * breathe, b.look * (1 - k * 0.7), 0))
	-- хвост (минус — вверх): в беге поднят и виляет, стоя — опущен и покачивается
	set(b, "Tail", A(-(8 + 6 * math.sin(2 * T)) * k + 10 * (1 - k), 14 * math.sin(T) * k + 6 * math.sin(now * 1.3 + b.seed) * (1 - k), 0))
end

local function deer(b: Beast, dt: number, now: number)
	b.t += b.speed * dt / DEER_STRIDE
	local k = math.clamp(b.speed / 8, 0, 1.6) -- больше 1 — убегает рысью, ноги шире
	local T = b.t * math.pi * 2
	-- диагональные пары: левая передняя с правой задней
	for name, ph in { FrontL = 0, BackR = 0, FrontR = 0.5, BackL = 0.5 } do
		local sw = 24 * math.sin(T + ph * math.pi * 2) * k
		set(b, name, A(if string.sub(name, 1, 1) == "F" then -sw else sw, 0, 0))
	end
	set(b, "Torso", CFrame.new(0, 0.05 * math.abs(math.sin(2 * T)) * k, 0) * A(0, 0, 2 * math.sin(T) * math.min(k, 1)))
	-- стоит — то пасётся (голова вниз), то поднимает голову и смотрит по сторонам; идёт — кивает в такт
	local graze = (1 - math.min(k, 1)) * math.clamp(math.sin(now * 0.35 + b.seed) * 2, 0, 1)
	set(b, "Head", A(4 * math.sin(2 * T) * math.min(k, 1) - 40 * graze, b.look * (1 - graze), 0))
end

-- ледяной голем: спит комом, идёт вперевалку, поднимает руки перед броском (атрибут Pose)
local function golem(b: Beast, dt: number, now: number)
	b.t += b.speed * dt / 12
	local pose = b.model:GetAttribute("Pose")
	local T, k = b.t * math.pi * 2, math.clamp(b.speed / 6, 0, 1)
	b.look2 = (b.look2 or 0) + ((if pose == "throw" then 1 else 0) - (b.look2 or 0)) * math.min(1, dt * 7)
	local up = b.look2 :: number
	local fold = if pose == "sleep" then 1 else 0
	set(b, "Torso", CFrame.new(0, 0.1 * math.sin(now * 1.4) * (1 - fold), 0) * A(18 * fold - 8 * up, 0, 6 * math.sin(T) * k))
	set(b, "ArmL", A(28 * math.sin(T) * k + 160 * up - 20 * fold, 0, 0))
	set(b, "ArmR", A(-28 * math.sin(T) * k + 160 * up - 20 * fold, 0, 0))
	set(b, "Head", A(-34 * fold, b.look * (1 - fold), 0))
end
-- йети: бежит вперевалку с подскоком, машет руками. Pose: roar — руки вверх, throw — замах правой, hold — несёт деталь, eat — жуёт
local function yeti(b: Beast, dt: number, now: number)
	b.t += b.speed * dt / 16
	local pose = b.model:GetAttribute("Pose")
	local T, k = b.t * math.pi * 2, math.clamp(b.speed / 14, 0, 1)
	-- углы рук (вперёд-вверх) и наклон корпуса для позы
	local l, r, lean = 0, 0, 0
	if pose == "roar" then l, r, lean = 150 + 8 * math.sin(now * 22), 150 - 8 * math.sin(now * 22), -10
	elseif pose == "throw" then r, lean = 165, -8
	elseif pose == "hold" then l, r = 68, 68
	elseif pose == "eat" then l, r, lean = 95 + 14 * math.sin(now * 9), 95 + 14 * math.sin(now * 9), 6 end
	local e = math.min(1, dt * 10)
	b.armL = (b.armL or 0) + (l - (b.armL or 0)) * e
	b.armR = (b.armR or 0) + (r - (b.armR or 0)) * e
	b.look2 = (b.look2 or 0) + (lean - (b.look2 or 0)) * e
	local swing = if pose == nil then 1 else 0
	local breathe = math.sin(now * 1.8 + b.seed) * (1 - k)
	set(b, "Torso", CFrame.new(0, 0.7 * math.abs(math.sin(T)) * k + 0.08 * breathe, 0) * A(-(b.look2 :: number) - 9 * k, 3 * math.sin(T) * k, 7 * math.sin(T) * k))
	set(b, "ArmL", A((b.armL :: number) + (42 * math.sin(T) * k + 3 * breathe) * swing, 0, 0))
	set(b, "ArmR", A((b.armR :: number) + (-42 * math.sin(T) * k + 3 * breathe) * swing, 0, 0))
end
-- тюлень: лежит, поднимает голову, ползёт волной
local function seal(b: Beast, _dt: number, now: number)
	local k = math.clamp(b.speed / 5, 0, 1)
	set(b, "Torso", CFrame.new(0, 0.22 * math.abs(math.sin(now * 7)) * k, 0) * A(7 * math.sin(now * 7) * k, 0, 0))
	set(b, "Head", A(10 * math.sin(now * 0.8 + b.seed) + 8, b.look, 0))
end

RunService.PreRender:Connect(function(dt)
	local now = os.clock()
	local cam = workspace.CurrentCamera
	for _, b in beasts do
		local p = b.root.Position
		if cam and (cam.CFrame.Position - p).Magnitude > 400 then b.last = p; continue end -- далеко — не тратим кадр
		local v = ((p - b.last) * Vector3.new(1, 0, 1)).Magnitude / math.max(dt, 1e-3)
		b.last = p
		if v < 120 then b.speed += (v - b.speed) * math.min(1, dt * 8) end -- скачок на новое место — не бег
		-- раз в несколько секунд новый угол взгляда, голова доворачивает плавно
		if now > b.lookAt then
			b.lookAt = now + 1.5 + math.random() * 3
			b.lookTo = (math.random() * 2 - 1) * (if b.kind == "Deer" then 45 else 30)
		end
		b.look += (b.lookTo - b.look) * math.min(1, dt * 3)
		if b.root.Anchored == false and not b.team then continue end -- убитый волк падает телом, суставы не трогаем
		if b.kind == "Deer" then deer(b, dt, now) elseif b.kind == "IceGolem" then golem(b, dt, now) elseif b.kind == "Yeti" then yeti(b, dt, now) elseif b.kind == "Seal" then seal(b, dt, now) else wolf(b, dt, now) end
	end
end)
