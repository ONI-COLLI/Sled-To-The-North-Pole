--!strict
-- Рубка деревьев. Метку ChopTree и высоту (атрибут H) ставит TrackGen; точка опоры дерева — низ ствола.
-- target — какое дерево ударит топор (одинаково на сервере и в подсказке у игрока),
-- chop и fall — движение дерева, только на клиенте. target ищет и камни для кирки (метка MineRock, атрибут R — половина ширины).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local T = require(script.Parent.Config).Trees
local WeaponFx = require(script.Parent.WeaponFx)

local Trees = {}
local FLAT = Vector3.new(1, 0, 1)

function Trees.target(pos: Vector3, look: Vector3, tag: string?): Model?
	local best: Model?, bestD = nil, T.Range
	look = look * FLAT
	for _, t in CollectionService:GetTagged(tag or "ChopTree") do
		if not t:IsA("Model") then continue end
		local off = t:GetPivot().Position - pos
		local d = math.max(0, (off * FLAT).Magnitude - ((t:GetAttribute("R") :: number?) or 0))
		if d < bestD and math.abs(off.Y) < 10 and (d < 2.5 or (off * FLAT).Unit:Dot(look) > 0.5) and t:IsDescendantOf(workspace) then
			best, bestD = t, d
		end
	end
	return best
end

-- размер: 1 маленькое, 2 среднее, 3 высокое
function Trees.size(t: Model): number
	local h = (t:GetAttribute("H") :: number?) or 20
	return if h < T.Heights[1] then 1 elseif h < T.Heights[2] then 2 else 3
end

type Anim = { base: CFrame, axis: Vector3, t0: number, angle: number?, done: boolean? }
local anims: {[Model]: Anim} = {}
local loop: RBXScriptConnection? = nil
local BARK, SNOW = Color3.fromRGB(120, 84, 56), Color3.fromRGB(240, 246, 255)

local function step()
	local now = os.clock()
	for t, a in anims do
		if not t.Parent then anims[t] = nil continue end
		local age = now - a.t0
		local ang
		if a.angle then
			ang = a.angle * math.min(1, age / T.FallTime) ^ 2.4
			if age >= T.FallTime and not a.done then
				a.done = true
				local h = (t:GetAttribute("H") :: number?) or 20
				local up = (a.base.Rotation * CFrame.fromAxisAngle(a.base:VectorToObjectSpace(a.axis), a.angle)).UpVector
				for k = 1, 4 do WeaponFx.puff(a.base.Position + up * h * k / 4.5, 8, 3, SNOW) end
				WeaponFx.sound("Debris", a.base.Position + up * h / 2, 0.7)
			end
		else
			ang = math.sin(age * 38) * 0.03 * math.max(0, 1 - age / 0.4)
		end
		t:PivotTo(CFrame.new(a.base.Position) * CFrame.fromAxisAngle(a.axis, ang) * a.base.Rotation)
		if not a.angle and age > 0.4 then t:PivotTo(a.base); anims[t] = nil end
	end
	if not next(anims) and loop then loop:Disconnect(); loop = nil end
end

local function start(t: Model, dir: Vector3, angle: number?)
	local old = anims[t]
	anims[t] = { base = if old then old.base else t:GetPivot(), axis = Vector3.yAxis:Cross(dir).Unit, t0 = os.clock(), angle = angle }
	if not loop then loop = RunService.Heartbeat:Connect(step) end
end

-- удар: дерево вздрагивает, летят щепки и снег с веток
function Trees.chop(t: Model?, dir: Vector3)
	if not t or not t.Parent then return end
	start(t, dir)
	local p = t:GetPivot().Position
	WeaponFx.puff(p + Vector3.new(0, 3.5, 0) - dir, 5, 0.5, BARK)
	WeaponFx.puff(p + Vector3.new(0, ((t:GetAttribute("H") :: number?) or 20) * 0.45, 0), 8, 2, SNOW)
end

-- angle — на сколько наклонится ствол, пока не ляжет на снег
function Trees.fall(t: Model?, dir: Vector3, angle: number)
	if not t or not t.Parent then return end
	start(t, dir, angle)
	WeaponFx.sound("Debris", t:GetPivot().Position, 1.4)
end

return Trees
