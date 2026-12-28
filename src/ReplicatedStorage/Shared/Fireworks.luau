--!strict
-- Салют: ракета, разрыв и зарево. Рисует клиент (NewYearFX — праздник, PyroFX — роль «Pyrotechnician»).
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local rgb = Color3.fromRGB
local rng = Random.new()
local GOLD, WARM = rgb(255, 196, 84), rgb(255, 236, 180)

local Fireworks = {}
local PALETTE = { {rgb(255, 170, 30), rgb(255, 80, 20)}, {rgb(50, 160, 255), rgb(60, 70, 255)}, {rgb(255, 50, 150), rgb(170, 50, 255)}, {rgb(50, 255, 100), rgb(20, 190, 140)}, {rgb(255, 225, 160), rgb(255, 170, 40)}, {rgb(255, 45, 40), rgb(255, 170, 60)} }
-- зарево разрыва: частица больше 10 studs не бывает, поэтому круглое пятно держит луч, повёрнутый к камере
function Fireworks.bloom(at: Vector3, size: number, color: Color3, time: number)
	local p = Vfx.ghost(Vector3.one, Vfx.box); p.Position = at
	Debris:AddItem(p, time + 1)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.yAxis * -size; a1.Position = Vector3.yAxis * size; a0.Parent = p; a1.Parent = p
	local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.FaceCamera = true; b.Segments = 2; b.Width0 = size * 2; b.Width1 = size * 2
	b.Texture = Vfx.TEX.soft; b.TextureMode = Enum.TextureMode.Stretch; b.TextureSpeed = 0; b.LightEmission = 1; b.LightInfluence = 0; b.Color = ColorSequence.new(color); b.Brightness = 0; b.Parent = p
	task.spawn(function()
		local t = 0
		while t < 1 and p.Parent do
			t += RunService.Heartbeat:Wait() / time
			b.Brightness = 3.2 * math.min(1, t / 0.06) * math.max(0, 1 - t) ^ 2
		end
		p:Destroy()
	end)
end
local LONG, ALONG = {0, -3, 1, -1.5}, Enum.ParticleOrientation.VelocityParallel
-- kind: 1 — шар в два слоя, 2 — ива, 3 — кольцо и шар; c — два цвета
function Fireworks.boom(at: Vector3, size: number, kind: number, c: {Color3}, loud: number)
	local seq = Vfx.tint(c[1]:Lerp(Color3.new(1, 1, 1), 0.5), c[1], c[1], c[2])
	Fireworks.bloom(at, size * 1.5, c[1], 0.9)
	-- искры вытянуты вдоль полёта, на излёте гаснут и мерцают
	local thick = size * 0.044
	local function rays(from: Vector3 | CFrame, n: number, reach: number, color: ColorSequence, spread: {number}?, fall: number, life: number)
		Vfx.burst(from, n, { tex = "soft", color = color, size = {0, thick, 0.7, thick * 0.8, 1, 0}, alpha = {0, 0, 0.75, 0.05, 1, 1}, life = {life * 0.75, life}, speed = {reach * 2.3, reach * 2.5}, spread = spread, drag = 2.6,
			accel = Vector3.new(0, -fall, 0), glow = 1, bright = 3, squash = LONG, still = true, orient = ALONG, dir = if spread then Enum.NormalId.Front else nil })
	end
	if kind == 1 then
		rays(at, 120, size, seq, nil, 10, 1.9)
		rays(at, 50, size * 0.5, Vfx.tint(Color3.new(1, 1, 1), c[2]), nil, 10, 1.5)
	elseif kind == 2 then -- золотые нити долго падают
		rays(at, 130, size * 0.95, Vfx.tint(Color3.new(1, 1, 1), GOLD, rgb(255, 140, 50)), nil, 24, 3.2)
	else
		local tilt = CFrame.new(at) * CFrame.Angles(rng:NextNumber(-0.7, 0.7), 0, rng:NextNumber(-0.7, 0.7))
		for i = 1, 8 do rays(tilt * CFrame.Angles(0, i * math.pi / 4, 0), 9, size * 1.15, seq, {22, 0}, 7, 1.8) end
		rays(at, 60, size * 0.45, Vfx.tint(Color3.new(1, 1, 1), c[2]), nil, 10, 1.6)
	end
	-- треск: блёстки там, где погасли искры
	task.delay(0.9, function()
		Vfx.burst(at - Vector3.yAxis * 4, 50, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), c[2]), size = {0, 0, 0.2, size * 0.05, 0.35, 0, 0.6, size * 0.05, 1, 0}, alpha = {0, 0, 1, 0.2}, life = {0.5, 1.3}, speed = {size * 1.6, size * 2.4}, drag = 6, accel = Vector3.new(0, -8, 0), glow = 1, bright = 5 })
	end)
	Sfx.play("Blast", at, loud * rng:NextNumber(0.8, 1), rng:NextNumber(1.35, 1.7), 900)
end
-- ракета взлетает от земли, за ней искры, наверху — разрыв. aim — куда долететь (иначе вверх на up), after(место) — сразу после разрыва
function Fireworks.rocket(from: Vector3, up: number, size: number, loud: number, aim: Vector3?, time: number?, after: ((Vector3) -> ())?)
	task.spawn(function()
		local p = Vfx.ghost(Vector3.one * 0.4, Vfx.box); p.Position = from
		Debris:AddItem(p, 6)
		local tail = Vfx.emitter(p, { tex = "soft", color = Vfx.tint(WARM, rgb(255, 130, 50)), size = {0, size * 0.035, 1, 0}, alpha = {0, 0, 1, 1}, life = {0.35, 0.7}, speed = {2, 8}, spread = {14, 14}, rate = 110, glow = 1, bright = 6, dir = Enum.NormalId.Bottom })
		local T, t = time or rng:NextNumber(0.9, 1.25), 0
		local side = if aim then (aim - from) * Vector3.new(1, 0, 1) else Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * up * 0.12
		local rise = if aim then aim.Y - from.Y else up
		while t < 1 do
			t = math.min(1, t + RunService.Heartbeat:Wait() / T)
			local k = 1 - (1 - t) ^ 2
			p.Position = from + Vector3.yAxis * rise * k + side * t
		end
		tail.Enabled = false
		Fireworks.boom(p.Position, size, rng:NextInteger(1, 3), PALETTE[rng:NextInteger(1, #PALETTE)], loud)
		if after then after(p.Position) end
	end)
end
return Fireworks
