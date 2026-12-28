--!strict
-- Качание колоколов, верёвок и бревна-била на экране игрока и волны звука от удара.
-- Bells.hit(что, ось, толчок): ось — CFrame в точке подвеса, качается вокруг её Z; толчок — радиан в секунду.
local RunService = game:GetService("RunService")
local Vfx = require(script.Parent:WaitForChild("Vfx"))

local Bells = {}
type Swing = { rest: CFrame, hinge: CFrame, a: number, v: number, w: number, damp: number }
local swings: {[PVInstance]: Swing} = {}
local con: RBXScriptConnection? = nil

local function step(dt: number)
	dt = math.min(dt, 0.05)
	for what, s in swings do
		if not what:IsDescendantOf(workspace) then swings[what] = nil continue end
		-- затухающий маятник двумя полушагами
		for _ = 1, 2 do
			s.v += (-s.w * s.w * s.a - s.damp * s.v) * dt / 2
			s.a += s.v * dt / 2
		end
		if math.abs(s.a) < 0.0015 and math.abs(s.v) < 0.004 then
			what:PivotTo(s.rest); swings[what] = nil
			continue
		end
		what:PivotTo(s.hinge * CFrame.Angles(0, 0, s.a) * s.hinge:ToObjectSpace(s.rest))
	end
	if next(swings) == nil and con then con:Disconnect(); con = nil end
end
function Bells.hit(what: PVInstance?, hinge: CFrame, push: number, w: number?, damp: number?)
	if not what then return end
	local s = swings[what]
	if not s then
		s = { rest = what:GetPivot(), hinge = hinge, a = 0, v = 0, w = w or 3.4, damp = damp or 0.55 }
		swings[what] = s
	end
	s.v += push
	if not con then con = RunService.PreRender:Connect(step) end
end

local GOLD = Color3.fromRGB(255, 208, 110)
-- удар: светящиеся кольца от колокола и по земле, искры, тёплый свет
function Bells.wave(pos: Vector3, k: number, floor: Vector3?)
	for i = 0, 2 do
		task.delay(i * 0.16, function()
			Vfx.burst(pos, 1, { tex = "ring", color = Vfx.tint(GOLD), size = { 0, 3, 1, 26 * k }, alpha = { 0, 0.35 + i * 0.15, 1, 1 }, life = { 1, 1 }, speed = { 0.02, 0.02 }, glow = 0.8 })
		end)
	end
	Vfx.wave(floor or pos - Vector3.yAxis * 5, 26 * k, GOLD, 1.4, 0.8)
	Vfx.burst(pos, math.floor(22 * k), { tex = "spark", color = Vfx.tint(Color3.fromRGB(255, 244, 214), GOLD), size = { 0, 0.7, 1, 0 }, life = { 0.8, 1.8 }, speed = { 8, 20 }, drag = 2, accel = Vector3.new(0, -5, 0), glow = 1, bright = 3 })
	Vfx.light(pos, GOLD, 34, 0.9 * k, 1.3)
	Vfx.shake(0.28 * k, pos, 90)
end
return Bells
