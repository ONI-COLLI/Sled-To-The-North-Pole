--!strict
-- Лапы волков: сервер двигает тело, а здесь лапы шагают под его скорость. Стоит — стоят и лапы.
local RunService = game:GetService("RunService")

local STRIDE = 20 -- studs за полный цикл галопа
local PHASE = { BackL = 0, BackR = 0.09, FrontL = 0.4, FrontR = 0.5 }
local SWING = { Front = {-0.8, 0.55, 1.5}, Back = {-0.6, 0.75, 1.1} } -- вынос вперёд, толчок назад, сгиб
local STANCE = 0.42 -- доля цикла, когда лапа на земле

type Leg = { up: Weld, low: Weld, upC0: CFrame, lowC0: CFrame, phase: number, swing: {number} }
type Wolf = { root: BasePart, last: Vector3, speed: number, t: number, legs: {Leg} }
local wolves: {[Model]: Wolf} = {}

local function add(m: Instance)
	if not m:IsA("Model") then return end
	local root = m:WaitForChild("Body", 5)
	if not root or not root:IsA("BasePart") then return end
	local legs: {Leg} = {}
	for name, ph in PHASE do
		local up, low = m:WaitForChild(name .. "Up", 3), m:WaitForChild(name .. "Low", 3)
		local a, b = up and up:WaitForChild("Joint", 3), low and low:WaitForChild("Joint", 3)
		if a and b and a:IsA("Weld") and b:IsA("Weld") then
			table.insert(legs, { up = a, low = b, upC0 = a.C0, lowC0 = b.C0, phase = ph, swing = if string.sub(name, 1, 1) == "F" then SWING.Front else SWING.Back })
		end
	end
	if m.Parent and #legs > 0 then wolves[m] = { root = root, last = root.Position, speed = 0, t = math.random(), legs = legs } end
end

local folder = workspace:WaitForChild("Wolves")
folder.ChildAdded:Connect(add)
folder.ChildRemoved:Connect(function(m) wolves[m :: any] = nil end)
for _, m in folder:GetChildren() do task.spawn(add, m) end

RunService.PreRender:Connect(function(dt)
	for _, w in wolves do
		local p = w.root.Position
		local v = ((p - w.last) * Vector3.new(1, 0, 1)).Magnitude / math.max(dt, 1e-3)
		w.last = p
		if v < 120 then w.speed += (v - w.speed) * math.min(1, dt * 8) end -- скачок на новое место — не бег
		w.t += w.speed * dt / STRIDE
		local k = math.clamp(w.speed / 14, 0, 1)
		for _, l in w.legs do
			local u = (w.t - l.phase) % 1
			local fwd, back, fold = l.swing[1], l.swing[2], l.swing[3]
			local a, b
			if u < STANCE then
				a = fwd + (back - fwd) * u / STANCE
				b = fold * 0.12 * math.sin(math.pi * u / STANCE)
			else
				local s = (u - STANCE) / (1 - STANCE)
				a = back + (fwd - back) * (0.5 - 0.5 * math.cos(math.pi * s))
				b = fold * math.sin(math.pi * s) ^ 1.5
			end
			l.up.C0 = l.upC0 * CFrame.Angles(-a * k, 0, 0)
			l.low.C0 = l.lowC0 * CFrame.Angles(-b * k, 0, 0)
		end
	end
end)
