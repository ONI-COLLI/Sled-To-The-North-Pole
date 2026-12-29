--!strict
-- Вес вещи в руках. Вещь закреплена, а не летает на физике, поэтому не толкает сани и не поднимает игрока; но ведёт себя
-- как груз на весу: отстаёт от рук при повороте и рывке, раскачивается вокруг места, за которое взяли, проседает при
-- приземлении. Лёгкое слушается сразу, тяжёлое тянется следом. Пределы жёсткие: дальше них вещь не уйдёт никогда.
local Haul = {}

export type State = { look: CFrame?, rate: Vector2, off: Vector3, offV: Vector3, ang: Vector3, angV: Vector3, slow: Vector3?, phase: number, pace: number }
function Haul.new(): State
	return { look = nil, rate = Vector2.zero, off = Vector3.zero, offV = Vector3.zero, ang = Vector3.zero, angV = Vector3.zero, slow = nil, phase = 0, pace = 0 }
end

function Haul.heavy(kg: number): number return math.clamp(kg / 14, 0, 1) end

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
local function cap(x: number, m: number): number return math.clamp(x, -m, m) end
local function capped(v: Vector3, m: number): Vector3 return if v.Magnitude > m then v.Unit * m else v end

-- target — где вещь держат (кадр в мире), eye — от чего считать поворот: камера или тело. loose 0..1 — как свободно висит:
-- 1 у того, что несут в двух руках или за ручку, меньше у мелочи и инструмента в кулаке, 0 — оружие. hang — за какое место
-- держат, в осях вещи. calm 0..1 — гасит всё (прицел, замах)
function Haul.step(s: State, target: CFrame, eye: CFrame, root: BasePart, seated: boolean, kg: number, loose: number, hang: Vector3, calm: number, dt: number): CFrame
	dt = math.clamp(dt, 1 / 240, 0.1)
	local heavy = Haul.heavy(kg)
	local look = eye.Rotation
	local turn = if s.look then s.look:ToObjectSpace(look) else CFrame.identity
	s.look = look
	local rx, ry = turn:ToOrientation()
	s.rate = s.rate:Lerp(Vector2.new(cap(rx / dt, 9), cap(ry / dt, 9)), 1 - math.exp(-dt * 20))
	-- рывок: насколько тело сейчас быстрее, чем было только что
	local v = root.AssemblyLinearVelocity
	if not (v.Magnitude < 1e4) then v = Vector3.zero end -- не число осталось бы в пружинах навсегда
	local slow = s.slow or v
	if (v - slow).Magnitude > 120 then slow = v end -- перенесли на новое место
	slow = slow:Lerp(v, 1 - math.exp(-dt * 5))
	s.slow = slow
	local jolt = look:VectorToObjectSpace(v - slow) * (if seated then 0.5 else 1)

	-- место: вещь остаётся позади поворота и рывка
	local lag, k = 0.065 + 0.15 * heavy, (0.35 + 0.65 * heavy) * (0.4 + 0.6 * loose)
	local mx, my = 0.5 + 0.65 * heavy, 0.36 + 0.44 * heavy
	local goal = Vector3.new(
		cap(s.rate.Y * lag - jolt.X * 0.03 * k, mx),
		cap(-s.rate.X * lag - jolt.Y * 0.022 * (0.5 + k), my),
		cap(-jolt.Z * 0.03 * k, 0.45))
	s.off, s.offV = spring(s.off, s.offV, goal, 14 - 6.5 * heavy, 0.6 + 0.05 * heavy, dt)
	s.off = capped(s.off, 1.35)

	-- шаг
	local speed = if seated or math.abs(v.Y) > 6 then 0 else (v * Vector3.new(1, 0, 1)).Magnitude
	s.pace += (math.clamp(speed / 16, 0, 1.4) - s.pace) * (1 - math.exp(-dt * 9))
	s.phase += dt * (5.5 + 4.5 * math.min(s.pace, 1.2)) * (1 - 0.2 * heavy)
	local step = math.sin(s.phase)
	local amp = 0.1 * s.pace * (1 + 0.9 * heavy)
	local move = (s.off + Vector3.new(step * amp, -math.abs(step) * amp * 0.9 + 0.012 * math.sin(os.clock() * 1.7) - 0.16 * heavy * loose, 0)) * calm

	-- качание вокруг хвата: низ вещи отстаёт от рук и по инерции проскакивает дальше
	local most = 0.11 + 0.56 * loose * (0.55 + 0.45 * heavy)
	local swing = Vector3.new(
		cap(jolt.Z * 0.045 - s.rate.X * 0.07, 1),
		cap(-s.rate.Y * 0.07, 1),
		cap(-jolt.X * 0.045 + s.rate.Y * 0.09 + step * 0.16 * s.pace, 1)) * most * (0.6 + 0.6 * loose)
	s.ang, s.angV = spring(s.ang, s.angV, swing, (12 - 5 * loose) * (1 - 0.25 * heavy), 0.55 - 0.3 * loose, dt)
	s.ang = capped(s.ang, most * 1.3)
	local a = s.ang * calm

	-- взяли с краю — середина провисает под хват
	local droop = CFrame.identity
	local down = target.Rotation * -hang
	if loose > 0.5 and down.Magnitude > 0.15 then
		local axis = down:Cross(-Vector3.yAxis)
		if axis.Magnitude > 0.05 then
			local angle = math.atan2(axis.Magnitude / down.Magnitude, -down.Unit.Y)
			droop = CFrame.fromAxisAngle(axis.Unit, math.min(angle * 0.4, 0.5) * math.min(1, down.Magnitude / 0.8) * calm)
		end
	end
	local rot = look * CFrame.Angles(a.X, a.Y, a.Z) * look:Inverse() * droop
	local grip = target * hang
	return CFrame.new(grip + look * move) * rot * target.Rotation * CFrame.new(-hang)
end

return Haul
