--!strict
-- Хват: где у предмета место для ладоней и куда рука вообще достаёт.
-- Одни и те же числа у того, кто двигает предмет (PropClient, PartsCarry), и у того, кто ставит руки (Hands):
-- поэтому предмет лежит в ладонях, а не висит под ними или дальше вытянутой руки.
local Grip = {}

export type Arms = { left: Vector3, right: Vector3, reach: number }
local cache: {[Model]: Arms} = setmetatable({}, { __mode = "k" }) :: any
local DEFAULT: Arms = { left = Vector3.new(-0.92, 0.57, -0.08), right = Vector3.new(0.92, 0.57, -0.08), reach = 1.6 }

local function boneLen(part: Instance?, a: string, b: string): number?
	local x, y = part and part:FindFirstChild(a), part and part:FindFirstChild(b)
	if x and y and x:IsA("Attachment") and y:IsA("Attachment") then return (x.Position - y.Position).Magnitude end
	return nil
end

-- плечи в осях тела и длина руки. Меряем один раз: живое плечо качается на бегу, и предмет дрожал бы вместе с ним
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
	local x, y = math.clamp(math.abs(s.X), 0.5, 1.6), math.clamp(s.Y, 0, 1.6)
	local a: Arms = { left = Vector3.new(-x, y, -0.08), right = Vector3.new(x, y, -0.08), reach = (u + l + wrist.Position.Magnitude) * 0.95 }
	cache[char] = a
	return a
end

-- предмет в кулаке: где держит правая и (у длинного) где может держать левая, в осях предмета; вперёд -Z
function Grip.points(size: Vector3): (Vector3, Vector3?)
	if size.Z < 1.6 then return Vector3.new(0, -size.Y * 0.25, 0), nil end
	return Vector3.new(0, -size.Y * 0.25, size.Z * 0.22), Vector3.new(0, -size.Y * 0.2, -size.Z * 0.2)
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
	local a = Grip.arms(char)
	local from = root * a.left
	for i = 0, 6 do
		local p = cf * fore:Lerp(grip, i / 8)
		if (p - from).Magnitude <= a.reach * 1.04 then return p end
	end
	return nil
end

-- две ладони на вещи (cf, size — её коробка) у точки at: по бокам, если она не шире плеч, иначе под низ
function Grip.palms(at: Vector3, cf: CFrame, size: Vector3, right: Vector3): (Vector3, Vector3)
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
	if l <= 1.45 and r <= 1.45 then return at - right * (l + 0.1), at + right * (r + 0.1) end
	local down = math.min(exit(-Vector3.yAxis), 0.9) + 0.12
	return at - right * 0.6 - Vector3.yAxis * down, at + right * 0.6 - Vector3.yAxis * down
end

-- вещь перед собой в двух руках (сиденье, фонарь, дрова): где её середина в осях тела.
-- Ближний край у живота, верх ниже глаз, низ не в снегу
function Grip.front(size: Vector3): Vector3
	local y = math.min(-0.75 + size.Y / 2, 1.05 - size.Y / 2)
	return Vector3.new(0.1, math.max(y, -2.8 + size.Y / 2), -(1.05 + size.Z / 2))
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

return Grip
