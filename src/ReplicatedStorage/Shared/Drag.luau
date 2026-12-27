--!strict
-- Длинная деталь в руках (лыжа, полоз, упряжка), как в Long Drive: держат за то место, где взяли, дальний конец волочится
-- по снегу позади хода и обходит деревья, стены и сани. Физики здесь нет: деталь приварена к телу и ничего не весит,
-- поэтому не крутится в прыжке и не поднимает игрока. Положение каждый кадр считает несущий (Hands), другим уходит HoldPose.
local Drag = {}

local HOLD_FIRST = Vector3.new(0.35, -0.4, -2.7) -- точка рук в осях тела
local HOLD_THIRD = Vector3.new(0.1, -0.25, -1.45)
local TURN = 5 -- рад/с: быстрее деталь не поворачивается
local THICK = 0.05

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.CollisionGroup = "Carried"

type State = { m: Model, yaw: number, slope: number, tail: Vector3, hand: Vector3 }
local st: State? = nil

-- вдоль чего деталь длинная, в какую сторону от хвата её дальний конец, сколько до него и до ближнего
local function shape(size: Vector3, grab: Vector3): (Vector3, number, number)
	local ax = if size.X > size.Z then Vector3.xAxis else Vector3.zAxis
	local half, at = math.abs(size:Dot(ax)) / 2, grab:Dot(ax)
	local s = if at >= 0 then -1 else 1
	return ax * s, half + math.abs(at), half - math.abs(at)
end

-- коробка детали: хват в точке hand, дальний конец смотрит вдоль dir
local function place(hand: Vector3, dir: Vector3, far: Vector3, grab: Vector3): CFrame
	local up = (Vector3.yAxis - dir * dir.Y).Unit
	local rot: CFrame
	if math.abs(far.X) > 0.5 then
		local x = dir * far.X
		rot = CFrame.fromMatrix(Vector3.zero, x, up, x:Cross(up))
	else
		local z = dir * far.Z
		rot = CFrame.fromMatrix(Vector3.zero, up:Cross(z), up, z)
	end
	return rot + (hand - rot * grab)
end

-- где она у тела, пока несущий не прислал своё: дальним концом вперёд
function Drag.rest(size: Vector3, grab: Vector3): CFrame
	local far = shape(size, grab)
	return place(HOLD_THIRD, -Vector3.zAxis, far, grab)
end

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
local function dirOf(yaw: number): Vector3 return Vector3.new(math.sin(yaw), 0, math.cos(yaw)) end

function Drag.step(root: BasePart, char: Model, m: Model, size: Vector3, grab: Vector3, lookY: number, first: boolean, dt: number): CFrame
	dt = math.clamp(dt, 1 / 240, 0.1)
	local skip: {Instance} = { char, m }
	local litter = workspace:FindFirstChild("Litter")
	if litter then table.insert(skip, litter) end
	params.FilterDescendantsInstances = skip
	local far, long, short = shape(size, grab)

	-- руки: перед телом, у стены ближе
	local to = if first then HOLD_FIRST + Vector3.yAxis * (0.1 + math.clamp(lookY, -0.6, 0.5) * 1.6) else HOLD_THIRD
	local wall = workspace:Raycast(root.Position, root.CFrame:VectorToWorldSpace(to * Vector3.new(1, 0, 1)), params)
	if wall then to = Vector3.new(to.X, to.Y, math.min(-0.9, -(wall.Distance - 0.4))) end
	local s = st
	if not s or s.m ~= m or not s.m.Parent then
		-- взяли: дальний конец остаётся там, где лежал
		local box = (m:GetAttribute("HoldBox") :: CFrame?) or CFrame.identity
		local bb = (m.PrimaryPart :: BasePart).CFrame * box
		local v = bb:VectorToWorldSpace(far)
		local hand = root.CFrame * to
		s = { m = m, yaw = math.atan2(v.X, v.Z), slope = math.clamp(v.Y / math.max(0.3, math.sqrt(v.X * v.X + v.Z * v.Z)), -0.8, 0.8), tail = hand + Vector3.new(v.X, 0, v.Z) * long, hand = to }
		st = s
	end
	local now = s :: State
	now.hand = now.hand:Lerp(to, 1 - math.exp(-dt * 10))
	local hand = root.CFrame * now.hand

	-- верёвка: конец остаётся на месте, пока его не потянут
	local v = (now.tail - hand) * Vector3.new(1, 0, 1)
	local want = if v.Magnitude > 0.5 then math.atan2(v.X, v.Z) else now.yaw
	-- сквозь самого игрока не проходит: ложится сбоку от него
	local b = (root.Position - hand) * Vector3.new(1, 0, 1)
	local body = math.atan2(b.X, b.Z)
	local free = math.asin(math.min(0.95, 1.5 / math.max(b.Magnitude, 0.1)))
	local function aside(yaw: number): number
		local d = wrap(yaw - body)
		if math.abs(d) >= free then return yaw end
		return body + (if d >= 0 then free else -free)
	end
	want = aside(want)

	-- преграда на пути дальнего конца: берём ближайшее свободное направление
	local function slopeAt(yaw: number): number
		-- ложится на самое высокое, что под ней: снег, доски, корпус саней
		local dir, k = dirOf(yaw), -1
		for _, f in {0.35, 0.7, 1} do
			local p = hand + dir * (long * f)
			local hit = workspace:Raycast(p + Vector3.yAxis * 2.5, Vector3.yAxis * -14, params)
			local y = if hit then hit.Position.Y + THICK + grab.Y + size.Y / 2 else hand.Y - 8
			k = math.max(k, (y - hand.Y) / (long * f))
		end
		return math.clamp(k, -0.9, 0.8)
	end
	local function blocked(yaw: number): boolean
		local k = slopeAt(yaw)
		local dir = (dirOf(yaw) + Vector3.yAxis * (k + 0.06)).Unit
		local from = hand + Vector3.yAxis * 0.5
		local hit = workspace:Spherecast(from, 0.45, dir * (long - 0.6), params)
		return hit ~= nil and hit.Normal.Y < 0.6
	end
	if blocked(want) then
		for i = 1, 16 do
			local off = math.rad(8) * math.ceil(i / 2) * (if i % 2 == 1 then 1 else -1)
			if wrap(want - now.yaw) > 0 then off = -off end -- сначала туда, откуда она идёт
			local try = aside(want + off)
			if not blocked(try) then want = try break end
		end
	end
	local d = wrap(want - now.yaw)
	now.yaw = wrap(now.yaw + math.clamp(d * (1 - math.exp(-dt * 14)), -TURN * dt, TURN * dt))
	-- взяли почти за середину: концы уравновешены, деталь висит ровно
	local lean = math.clamp((long - short) / (long + short) * 4, 0, 1)
	local k = slopeAt(now.yaw)
	if k < 0 then k *= lean end
	now.slope += (k - now.slope) * (1 - math.exp(-dt * 12))
	now.tail = hand + dirOf(now.yaw) * long
	return place(hand, (dirOf(now.yaw) + Vector3.yAxis * now.slope).Unit, far, grab)
end

return Drag
