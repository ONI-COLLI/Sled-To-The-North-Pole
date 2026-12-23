--!strict
-- Руки от первого лица, их видит только сам игрок. Прямая рука без локтя тянется от угла экрана к вещи.
-- Настоящие руки персонажа рассчитаны на вид со стороны: изнутри головы видны локоть и рукав, а кисть уходит за край.
-- Поэтому свои мы прячем (Hands), а у камеры стоят две детали R6: цвет кожи и рукав с персонажа.
-- Здесь же движение вещи от первого лица: отстаёт при повороте, качается на ходу, тяжёлая ленивее.
local Players = game:GetService("Players")

local ViewArms = {}

-- 0..1: насколько вскинуто оружие; прицел качаться не должен (пишет PropClient)
ViewArms.aim = 0
-- смотрит в оптику: ни оружия, ни рук не видно
ViewArms.scoped = false

local THICK = 0.72 -- одна на всю руку: кисть продолжает рукав без ступеньки
local FIST = 0.36 -- длина кисти: рукав до неё не доходит
local LENGTH = 3.6 -- дальний конец всегда за краем экрана, даже когда рука вытянута
local SHOULDER = Vector3.new(1.45, -1.75, 0.35) -- откуда выходит рука, в осях камеры
local REACH = LENGTH - 0.15

type Arm = { part: BasePart, fist: BasePart, w: number, at: Vector3? }
local model: Model? = nil
local arms: {[string]: Arm} = {}
local owner: Model? = nil
local dressed: Instance? = nil

local function build(char: Model)
	if model then model:Destroy() end
	owner = char; dressed = nil
	local m = Instance.new("Model"); m.Name = "ViewArms"
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.RequiresNeck = false; hum.BreakJointsOnDeath = false; hum.EvaluateStateMachine = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local function limb(name: string, size: Vector3): BasePart
		local p = Instance.new("Part"); p.Name = name; p.Size = size
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Transparency = 1; p.Parent = m
		return p
	end
	for _, side in {"Left", "Right"} do
		-- рубашка ложится на детали с именами рук R6; кисть отдельно, чтобы на ней была кожа
		arms[side] = {
			part = limb(side .. " Arm", Vector3.new(THICK, LENGTH, THICK)),
			fist = limb(side .. "Fist", Vector3.new(THICK, FIST, THICK)), w = 0,
		}
	end
	hum.Parent = m
	m.Parent = workspace.CurrentCamera
	model = m
end

-- рубашка и цвет кожи: могут догрузиться позже персонажа, поэтому сверяем каждый кадр (дёшево: две ссылки)
local function dress(char: Model)
	local m = model :: Model
	local shirt = char:FindFirstChildOfClass("Shirt")
	if shirt ~= dressed then
		dressed = shirt
		local old = m:FindFirstChildOfClass("Shirt"); if old then old:Destroy() end
		if shirt then shirt:Clone().Parent = m end
	end
	for side, a in arms do
		local real = (char:FindFirstChild(side .. "Hand") or char:FindFirstChild(side .. " Arm")) :: BasePart?
		if real and a.part.Color ~= real.Color then a.part.Color = real.Color; a.fist.Color = real.Color end
	end
end

local function show(a: Arm, on: boolean)
	local t = if on then 0 else 1
	if a.part.Transparency ~= t then a.part.Transparency = t; a.fist.Transparency = t end
end

-- left, right — точки хвата в мире; nil — рука не нужна и уходит вниз за экран
function ViewArms.update(char: Model, cam: CFrame, left: Vector3?, right: Vector3?, dt: number)
	if owner ~= char or not model or not model.Parent then build(char) end
	dress(char)
	for side, a in arms do
		local want = if side == "Left" then left else right
		a.w += ((if want then 1 else 0) - a.w) * (1 - math.exp(-dt * 16))
		if want then a.at = cam:PointToObjectSpace(want) end
		local at = a.at
		if not at or a.w < 0.03 then
			show(a, false)
			if not want then a.at = nil end
			continue
		end
		local s = if side == "Left" then -1 else 1
		local from = Vector3.new(SHOULDER.X * s, SHOULDER.Y, SHOULDER.Z)
		local rest = from + Vector3.new(0, -1.2, -1.6) -- убранная рука: ниже края экрана
		local tip = rest:Lerp(at, a.w)
		local d = tip - from
		if d.Magnitude < 0.05 then continue end
		local dir = d.Unit
		-- дальше длины руки не тянется: до далёкой точки только показывает
		tip = from + dir * math.min(d.Magnitude, REACH)
		local up = -dir
		local back = Vector3.xAxis:Cross(up)
		back = if back.Magnitude > 0.05 then back.Unit else Vector3.zAxis
		local cf = cam * CFrame.fromMatrix(tip, up:Cross(back), up, back)
		-- кисть начинается там, где кончается рукав: детали не пересекаются и не мерцают
		a.fist.CFrame = cf * CFrame.new(0, FIST / 2 - 0.14, 0)
		a.part.CFrame = cf * CFrame.new(0, FIST - 0.14 + LENGTH / 2, 0)
		show(a, not ViewArms.scoped)
	end
end

function ViewArms.hide()
	for _, a in arms do
		a.w = 0; a.at = nil
		show(a, false)
	end
end

-- Опора для вещи от первого лица. К телу её крепить нельзя: в шаге физики тело доворачивается
-- за взглядом уже после нашего расчёта, и вещь дёргается. Опора стоит на якоре, где поставили, там и нарисуют.
local carrier: Part? = nil
function ViewArms.carrier(): Part
	local c = carrier
	if not c or not c.Parent then
		c = Instance.new("Part"); c.Name = "ViewCarrier"; c.Size = Vector3.one * 0.2
		c.Anchored = true; c.CanCollide = false; c.CanTouch = false; c.CanQuery = false; c.CastShadow = false
		c.Transparency = 1; c.Parent = workspace.CurrentCamera
		carrier = c
	end
	return c :: Part
end

---------------------------------------------------------------- движение вещи
-- пружина с затуханием; шаг дробим, чтобы при низком FPS не разлеталась
local function spring(x: Vector3, v: Vector3, goal: Vector3, w: number, z: number, dt: number): (Vector3, Vector3)
	local n = math.max(1, math.ceil(dt / 0.008))
	local h = dt / n
	for _ = 1, n do
		v += ((goal - x) * w * w - v * 2 * z * w) * h
		x += v * h
	end
	return x, v
end

local lastLook: CFrame? = nil
local off, offV = Vector3.zero, Vector3.zero -- сдвиг в осях камеры
local rate = Vector2.zero -- сглаженная скорость взгляда: мышь шлёт сдвиги неровно
local phase, pace = 0, 0

function ViewArms.reset()
	lastLook = nil; off = Vector3.zero; offV = Vector3.zero; rate = Vector2.zero
end

-- куда сдвинуть вещь от её места: кадр в мире, вокруг камеры
function ViewArms.sway(target: CFrame, cam: CFrame, root: BasePart, seated: boolean, kg: number, dt: number): CFrame
	dt = math.clamp(dt, 1 / 240, 0.1)
	local heavy = math.clamp(kg / 14, 0, 1)
	local look = cam.Rotation
	local turn = if lastLook then lastLook:ToObjectSpace(look) else CFrame.identity
	lastLook = look
	local rx, ry = turn:ToOrientation()
	-- угловая скорость взгляда: вещь остаётся позади поворота
	local lag = 0.045 + 0.05 * heavy
	rate = rate:Lerp(Vector2.new(rx, ry) / dt, 1 - math.exp(-dt * 20))
	local goal = Vector3.new(math.clamp(rate.Y * lag, -0.5, 0.5), math.clamp(-rate.X * lag, -0.35, 0.35), 0)
	local v = root.AssemblyLinearVelocity
	if not seated then
		-- прыжок и падение; разгон чуть отбрасывает к себе
		goal += Vector3.new(0, math.clamp(-v.Y * 0.012, -0.3, 0.3), 0)
	end
	off, offV = spring(off, offV, goal, 15 - 7 * heavy, 0.62 + 0.15 * heavy, dt)
	local speed = if seated or math.abs(v.Y) > 6 then 0 else (v * Vector3.new(1, 0, 1)).Magnitude
	pace += (math.clamp(speed / 16, 0, 1.4) - pace) * (1 - math.exp(-dt * 9))
	phase += dt * (5.5 + 4.5 * math.min(pace, 1.2)) * (1 - 0.2 * heavy)
	local amp = 0.075 * pace * (1 + 0.5 * heavy)
	local breath = 0.012 * math.sin(os.clock() * 1.7)
	local bob = Vector3.new(math.sin(phase) * amp, -math.abs(math.sin(phase)) * amp * 0.9 + breath, 0)
	local calm = 1 - 0.85 * math.clamp(ViewArms.aim, 0, 1)
	local move = (off + bob) * calm
	-- вокруг самой вещи: наклон в сторону отставания
	local tilt = CFrame.Angles(move.Y * 0.35, -move.X * 0.45, -move.X * 0.3)
	local rel = cam:ToObjectSpace(target)
	return cam * (CFrame.new(rel.Position + move) * tilt * rel.Rotation)
end

Players.LocalPlayer.CharacterRemoving:Connect(function()
	if model then model:Destroy(); model = nil end
	owner = nil; table.clear(arms); ViewArms.reset()
end)

return ViewArms
