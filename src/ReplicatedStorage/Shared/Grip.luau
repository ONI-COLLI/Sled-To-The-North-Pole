--!strict
-- Хват: где у предмета место для ладоней и куда рука вообще достаёт.
-- Вещь в руках приварена (Weld HoldWeld): в одной руке — к кисти, в двух — к телу. Физика её не догоняет, она часть
-- персонажа. Где она относительно тела, решает держащий (PropClient, PartsCarry пишут в Grip.mine), кисти ставит Hands.
local Grip = {}

-- место вещи в руках своего игрока в осях HumanoidRootPart; nil — руки пусты
Grip.mine = nil :: CFrame?
-- где она стоит на самом деле: в двух руках её придвигает к телу, если руки коротки (Hands)
Grip.shown = nil :: CFrame?

export type Arms = { left: Vector3, right: Vector3, reach: number }
local cache: {[Model]: Arms} = setmetatable({}, { __mode = "k" }) :: any
local DEFAULT: Arms = { left = Vector3.new(-0.92, 0.57, -0.08), right = Vector3.new(0.92, 0.57, -0.08), reach = 1.6 }

local function boneLen(part: Instance?, a: string, b: string): number?
	local x, y = part and part:FindFirstChild(a), part and part:FindFirstChild(b)
	if x and y and x:IsA("Attachment") and y:IsA("Attachment") then return (x.Position - y.Position).Magnitude end
	return nil
end

-- плечи в осях тела и длина руки (до середины кисти). В живой позе плечи заметно позади корпуса, поэтому Hands каждый кадр
-- плавно ведёт их за настоящими (Grip.follow): без сглаживания предмет дрожал бы вместе с плечом на бегу
function Grip.arms(char: Model): Arms
	local got = cache[char]
	if got then return got end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local upper, lower, hand = char:FindFirstChild("RightUpperArm"), char:FindFirstChild("RightLowerArm"), char:FindFirstChild("RightHand")
	local sh = upper and upper:FindFirstChild("RightShoulderRigAttachment") :: Attachment?
	local u = boneLen(upper, "RightShoulderRigAttachment", "RightElbowRigAttachment")
	local l = boneLen(lower, "RightElbowRigAttachment", "RightWristRigAttachment")
	local wrist = hand and hand:FindFirstChild("RightWristRigAttachment") :: Attachment?
	if not root or not sh or not u or not l or not wrist then return DEFAULT end
	local s = root.CFrame:PointToObjectSpace(sh.WorldPosition)
	local x = math.abs(s.X)
	local a: Arms = { left = Vector3.new(-x, s.Y, s.Z), right = Vector3.new(x, s.Y, s.Z), reach = (u + l + wrist.Position.Magnitude) * 0.95 }
	cache[char] = a
	return a
end

function Grip.follow(char: Model, root: BasePart, dt: number)
	local a = cache[char] or Grip.arms(char)
	if a == DEFAULT then return end
	local k = 1 - math.exp(-dt * 5)
	for _, side in {"Left", "Right"} do
		local upper = char:FindFirstChild(side .. "UpperArm")
		local at = upper and upper:FindFirstChild(side .. "ShoulderRigAttachment") :: Attachment?
		if not at then continue end
		local p = root.CFrame:PointToObjectSpace(at.WorldPosition)
		if side == "Left" then a.left = a.left:Lerp(p, k) else a.right = a.right:Lerp(p, k) end
	end
end

-- предмет в кулаке: где держит правая и (у длинного) где может держать левая, в осях предмета; вперёд -Z
function Grip.points(size: Vector3): (Vector3, Vector3?)
	if size.Z < 1.6 then return Vector3.new(0, -size.Y * 0.25, 0), nil end
	return Vector3.new(0, -size.Y * 0.25, size.Z * 0.22), Vector3.new(0, -size.Y * 0.2, -size.Z * 0.2)
end

-- хват в кулаке: оси ладони (RightGripAttachment) внутри предмета. Обычная вещь смотрит вперёд вдоль предплечья,
-- древко инструмента — поперёк него, вещь с ручкой висит под кулаком
local SHAFT: {[string]: CFrame} = {
	Axe = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, -Vector3.zAxis, Vector3.xAxis),
	Pickaxe = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, -Vector3.zAxis, Vector3.xAxis),
	Shovel = CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis),
}
function Grip.fist(id: string, size: Vector3, handle: boolean?): CFrame
	if handle then return CFrame.new(0, size.Y / 2 - 0.12, 0) end
	return CFrame.new((Grip.points(size))) * (SHAFT[id] or CFrame.identity)
end

-- кисть, к которой крепится вещь, и точка хвата на ней (есть и у R15, и у R6)
function Grip.hand(char: Model, side: string): (BasePart?, CFrame)
	local h = (char:FindFirstChild(side .. "Hand") or char:FindFirstChild(side .. " Arm")) :: BasePart?
	local a = h and h:FindFirstChild(side .. "GripAttachment") :: Attachment?
	if a then return h, a.CFrame end
	return h, if h then CFrame.new(0, -h.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0) else CFrame.identity
end

-- кисти на вещи в двух руках, в осях тела: ладони по бокам, пальцы вперёд; широкую держат снизу, ладонями вверх.
-- box, size — коробка вещи; l, r — точные точки на ней (в осях коробки), если их нашёл сервер; thick — толщина кисти
local SIDE = CFrame.Angles(math.pi / 2, 0, 0)
local UNDER_L = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.zAxis)
local UNDER_R = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, Vector3.zAxis)
function Grip.pair(box: CFrame, size: Vector3, l: Vector3?, r: Vector3?, thick: number): (CFrame, CFrame)
	local out = thick / 2 - 0.05
	if l and r then
		local a, b = box * l, box * r
		if a.X > b.X then a, b = b, a end
		if b.X - a.X < 3 and b.X - a.X > 0.02 then
			return SIDE + (a - Vector3.xAxis * out), SIDE + (b + Vector3.xAxis * out)
		end
	end
	local a, b, under = Grip.palms(Grip.frontAt(box, size, Vector3.zAxis), box, size, Vector3.xAxis)
	if under then return UNDER_L + (a - Vector3.yAxis * out), UNDER_R + (b - Vector3.yAxis * out) end
	return SIDE + (a - Vector3.xAxis * out), SIDE + (b + Vector3.xAxis * out)
end

-- придвинуть предмет, чтобы правая рука доставала до рукояти
function Grip.within(char: Model, root: CFrame, cf: CFrame, size: Vector3): CFrame
	local a = Grip.arms(char)
	local grip = cf * (Grip.points(size))
	local from = root * a.right
	local d = grip - from
	if d.Magnitude <= a.reach then return cf end
	return cf + (from + d.Unit * a.reach - grip)
end

-- куда левой взяться за ствол или древко: как можно дальше вперёд, но в пределах руки; nil — не достаёт
function Grip.left(char: Model, root: CFrame, cf: CFrame, size: Vector3): Vector3?
	local grip, fore = Grip.points(size)
	if not fore then return nil end
	if size.Z < 2.4 then return nil end -- пистолет держат одной рукой
	local a = Grip.arms(char)
	local from = root * a.left
	for i = 0, 6 do
		local p = cf * fore:Lerp(grip, i / 8)
		if (p - from).Magnitude <= a.reach * 1.04 then return p end
	end
	return nil
end

-- две ладони на вещи (cf, size — её коробка) у точки at: по бокам, если она не шире плеч, иначе под низ
function Grip.palms(at: Vector3, cf: CFrame, size: Vector3, right: Vector3): (Vector3, Vector3, boolean)
	local h = size / 2
	local o = cf:PointToObjectSpace(at)
	o = Vector3.new(math.clamp(o.X, -h.X, h.X), math.clamp(o.Y, -h.Y, h.Y), math.clamp(o.Z, -h.Z, h.Z))
	at = cf * o
	local function exit(dir: Vector3): number
		local d = cf:VectorToObjectSpace(dir)
		local t = math.huge
		for _, k in {"X", "Y", "Z"} do
			local dk, ok, hk = (d :: any)[k], (o :: any)[k], (h :: any)[k]
			if math.abs(dk) > 1e-4 then t = math.min(t, ((if dk > 0 then hk else -hk) - ok) / dk) end
		end
		return t
	end
	local l, r = exit(-right), exit(right)
	if l <= 1.45 and r <= 1.45 then return at - right * l, at + right * r, false end
	local down = math.min(exit(-Vector3.yAxis), 0.9)
	return at - right * 0.6 - Vector3.yAxis * down, at + right * 0.6 - Vector3.yAxis * down, true
end

-- вещь перед собой в двух руках (сиденье, фонарь, дрова): где её середина в осях тела.
-- Ближний край у живота, верх ниже глаз, низ не в снегу
function Grip.front(size: Vector3): Vector3
	local y = math.min(-0.75 + size.Y / 2, 1.05 - size.Y / 2)
	return Vector3.new(0.1, math.max(y, -2.8 + size.Y / 2), -(1.05 + size.Z / 2))
end
-- то же от первого лица: перед камерой, ближе к центру экрана, верх ниже прицела; за взглядом вниз и вверх идёт не до конца
function Grip.view(cam: CFrame, size: Vector3): CFrame
	local rx, ry = cam:ToOrientation()
	local flat = CFrame.new(cam.Position) * CFrame.fromOrientation(math.clamp(rx, -0.7, 0.5) * 0.8, ry, 0)
	local at = flat * Vector3.new(0, -0.55 - size.Y / 2, -(2.4 + size.Z / 2))
	return CFrame.new(at) * CFrame.fromOrientation(math.clamp(rx, -0.7, 0.5) * 0.35, ry, 0)
end
-- и за какое место её держат: у ближнего края, ниже середины
function Grip.frontAt(cf: CFrame, size: Vector3, back: Vector3): Vector3
	local d = cf:VectorToObjectSpace(back)
	local h = size / 2
	local t = math.huge
	if math.abs(d.X) > 1e-4 then t = math.min(t, h.X / math.abs(d.X)) end
	if math.abs(d.Z) > 1e-4 then t = math.min(t, h.Z / math.abs(d.Z)) end
	return cf.Position + back * math.max(0, t - 0.35) - Vector3.yAxis * math.min(size.Y * 0.2, 0.5)
end

-- вещь в руках приварена и без столкновений: не дрожит, не толкает сани и не подбрасывает игрока. Чтобы она при этом
-- не проходила сквозь стены, деревья и сани, руку подтягиваем: коробку вещи ведём от тела вперёд, потом по высоте
local clearParams = RaycastParams.new()
clearParams.FilterType = Enum.RaycastFilterType.Exclude
clearParams.RespectCanCollide = true
clearParams.CollisionGroup = "Carried" -- те же преграды, что у тяжёлых вещей в руках
local pulled, sunk = 0, 0 -- на сколько studs вещь сейчас подтянута к телу и сдвинута по высоте
function Grip.clear(root: BasePart, char: Model, item: Model, target: CFrame, size: Vector3, dt: number): CFrame
	clearParams.FilterDescendantsInstances = { char, item }
	local box = size
	local tp, rp = target.Position, root.Position
	local from = Vector3.new(rp.X, math.max(tp.Y, rp.Y - 2.8 + size.Y / 2), rp.Z)
	local out = Vector3.new(tp.X - rp.X, 0, tp.Z - rp.Z)
	local far = out.Magnitude
	if far < 0.05 then return target end
	-- начинаем чуть позади тела: наклонённая вещь у самой стены иначе стартует уже внутри неё, и луч стену не видит
	local BACK = 0.6
	local hit = workspace:Blockcast(target.Rotation + (from - out.Unit * BACK), box, out.Unit * (far + BACK + 0.1), clearParams)
	local need = if hit then math.max(0, far - math.max(0.35, hit.Distance - BACK - 0.1)) else 0
	local at = from + out.Unit * math.max(0.35, far - need)
	local dy = tp.Y - at.Y
	if math.abs(dy) > 0.01 then
		local v = workspace:Blockcast(target.Rotation + at, box, Vector3.yAxis * dy, clearParams)
		at += Vector3.yAxis * (if v then math.sign(dy) * math.max(0, v.Distance - 0.05) else dy)
	end
	-- к телу — быстро, обратно — спокойнее, но никогда не за один кадр: при повороте у стены вещь иначе скачет
	local short = tp.Y - at.Y
	pulled += (need - pulled) * (1 - math.exp(-dt * (if need > pulled then 10 else 6)))
	sunk += (short - sunk) * (1 - math.exp(-dt * 9))
	at = Vector3.new(from.X, tp.Y - sunk, from.Z) + out.Unit * math.max(0.35, far - pulled)
	return target.Rotation + at
end

return Grip
