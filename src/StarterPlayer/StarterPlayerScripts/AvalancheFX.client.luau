--!strict
-- Вид лавины. Сервер двигает невидимое тело (workspace.AvalancheWave.Body), здесь вокруг него живёт снег:
-- валы поднимаются, перекатываются через гребень и уходят под себя, впереди скачут комья, сверху стоит снежная пыль.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local A = Config.Events.Avalanche

type Roll = { part: BasePart, size: Vector3, x: number, z: number, phase: number, speed: number, lift: number, flip: number }
type Clump = { part: BasePart, size: Vector3, x: number, t: number, life: number, up: number, ahead: number, drift: number, spin: Vector3, from: number }

local rng = Random.new()

local function meshOf(kit: Instance, name: string): BasePart?
	local m = kit:FindFirstChild(name)
	return m and m:FindFirstChildWhichIsA("BasePart", true)
end

local function copy(src: BasePart, size: Vector3, color: Color3, parent: Instance): BasePart
	local p = src:Clone()
	-- рисованный снег красим через картинку, старый гладкий — цветом детали
	local paint = p:FindFirstChildOfClass("SurfaceAppearance")
	for _, d in p:GetChildren() do if d ~= paint then d:Destroy() end end
	if paint then paint.Color = color:Lerp(Color3.new(1, 1, 1), 0.35) end
	p.Size = size; p.Color = color; p.Material = if paint then Enum.Material.SmoothPlastic else Enum.Material.Snow
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end

local function dust(parent: BasePart, rate: number, size: number, speed: number, face: Enum.NormalId)
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = rate; pe.Lifetime = NumberRange.new(1.4, 2.8); pe.Speed = NumberRange.new(speed * 0.4, speed)
	pe.SpreadAngle = Vector2.new(50, 35); pe.Rotation = NumberRange.new(0, 360); pe.RotSpeed = NumberRange.new(-40, 40)
	pe.Texture = "rbxassetid://98447610072098"; pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4; pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot -- рисованные клубы, как в Shared/Vfx
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size)})
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.1, 0.08), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 0.7)})
	pe.Color = ColorSequence.new(Color3.fromRGB(226, 236, 252), Color3.fromRGB(186, 200, 228)); pe.LightInfluence = 1; pe.Drag = 1.2
	pe.Acceleration = Vector3.new(0, 5, 0); pe.EmissionDirection = face
	pe.Parent = parent
end

local function ghost(size: Vector3, parent: Instance): BasePart
	local p = Instance.new("Part"); p.Size = size; p.Transparency = 1; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end

local function run(wave: Instance)
	local body = wave:WaitForChild("Body", 10)
	local kit = ReplicatedStorage:WaitForChild("AvalancheParts", 10)
	if not kit or not body or not body:IsA("BasePart") then return end
	local wall = meshOf(kit, "AvalancheWall")
	if not wall then return end
	local box = Instance.new("Folder"); box.Name = "AvalancheLook"; box.Parent = workspace
	local W, H = A.Width, A.Height

	-- три ряда валов: каждый идёт по кругу (снизу сзади — вверх — через гребень вперёд — под себя) со своей фазой
	local rolls: {Roll} = {}
	for row = 1, 3 do
		for i = 1, 3 do
			local k = rng:NextNumber(0.9, 1.15)
			local size = Vector3.new(W * 0.5 * k, H * (0.75 + 0.1 * row) * k, 26 * k)
			local tone = 214 - row * 14 + rng:NextInteger(-4, 4)
			table.insert(rolls, {
				part = copy(wall, size, Color3.fromRGB(tone - 14, tone, tone + 26), box), size = size,
				x = (i - 2) * W * 0.36 + (if row == 2 then W * 0.12 else 0), z = -14 + (row - 1) * 15,
				phase = (row - 1) / 3 + i * 0.21 + rng:NextNumber(0, 0.1), speed = rng:NextNumber(0.42, 0.56),
				lift = H * 0.3, flip = if rng:NextNumber() < 0.5 then -1 else 1,
			})
		end
	end
	-- спина: большой медленный вал, закрывает просветы
	local back = copy(wall, Vector3.new(W * 1.25, H * 1.15, 44), Color3.fromRGB(142, 160, 192), box)

	local clumps: {Clump} = {}
	local names = {"SnowClumpS", "SnowClumpM", "SnowClumpM", "SnowClumpL"}
	for i = 1, 26 do
		local src = meshOf(kit, names[rng:NextInteger(1, #names)])
		if src then
			local s = src.Size * rng:NextNumber(0.8, 1.5)
			table.insert(clumps, { part = copy(src, s, Color3.fromRGB(206, 218, 238), box), size = s, x = 0, t = rng:NextNumber(0, 1), life = 0, up = 0, ahead = 0, drift = 0, spin = Vector3.zero, from = 0 })
		end
	end
	local function throw(c: Clump)
		c.life = rng:NextNumber(0.9, 1.7); c.t = 0
		c.x = rng:NextNumber(-W * 0.5, W * 0.5); c.drift = rng:NextNumber(-10, 10)
		c.from = rng:NextNumber(0.05, 0.75) * H
		c.up = rng:NextNumber(14, 42); c.ahead = rng:NextNumber(16, 46)
		c.spin = Vector3.new(-rng:NextNumber(4, 11), rng:NextNumber(-3, 3), rng:NextNumber(-3, 3))
	end
	for _, c in clumps do local t = c.t; throw(c); c.t = t * c.life end

	local crest, foot = ghost(Vector3.new(W, 4, 20), box), ghost(Vector3.new(W * 1.1, 6, 10), box)
	dust(crest, 44, 40, 26, Enum.NormalId.Top)
	dust(foot, 60, 30, 38, Enum.NormalId.Front)

	local cf = body.CFrame
	local fade, time0, grow = 0, 0, 0
	local conn: RBXScriptConnection
	conn = RunService.PreRender:Connect(function(dt)
		time0 += dt
		grow = math.min(1, grow + dt / 1.2)
		if wave:GetAttribute("Fade") or not wave.Parent then
			if fade == 0 then for _, e in box:GetDescendants() do if e:IsA("ParticleEmitter") then e.Enabled = false end end end
			fade += dt / 1.8
			if fade >= 1 then conn:Disconnect(); task.delay(1, function() box:Destroy() end) return end
		end
		if body.Parent then
			-- сервер шлёт положение рывками: едем к нему плавно
			local goal = body.CFrame
			cf = if (goal.Position - cf.Position).Magnitude > 90 then goal else cf:Lerp(goal, 1 - math.exp(-dt * 9))
		end
		local base = cf * CFrame.new(0, -H / 2 - (1 - grow) * H - fade * fade * H * 1.3, 0) -- низ волны на снегу
		local shake = math.noise(time0 * 5, 1.7) * 0.8
		for _, r in rolls do
			local a = (time0 * r.speed + r.phase) * math.pi * 2
			local s, c = math.sin(a), math.cos(a)
			-- на подъёме вал заваливается назад, на спуске — вперёд
			local puff = 1 + 0.12 * s
			r.part.Size = Vector3.new(r.size.X, r.size.Y * puff, r.size.Z * (1.06 - 0.1 * s))
			r.part.CFrame = base * CFrame.new(r.x + math.noise(time0 * 0.7, r.phase * 9) * 6, r.size.Y * puff / 2 - H * 0.12 + s * r.lift, r.z + c * 9)
				* CFrame.Angles(c * 0.42, math.noise(time0 * 0.6, r.phase * 5) * 0.35, s * 0.07 * r.flip)
		end
		back.CFrame = base * CFrame.new(shake, back.Size.Y / 2 - 3 + math.sin(time0 * 3.1) * 1.6, 34) * CFrame.Angles(math.sin(time0 * 2.3) * 0.06, 0, math.sin(time0 * 1.7) * 0.025)
		for _, c in clumps do
			c.t += dt
			if c.t > c.life then throw(c) end
			local t = c.t
			local y = c.from + c.up * t - 46 * t * t
			-- ударился о снег — подскочил ещё раз, ниже
			if y < c.size.Y * 0.3 then y = c.size.Y * 0.3 + math.abs(math.sin(t * 7)) * 3 end
			c.part.CFrame = base * CFrame.new(c.x + c.drift * t, y, -16 - c.ahead * t) * CFrame.Angles(c.spin.X * t, c.spin.Y * t, c.spin.Z * t)
		end
		crest.CFrame = base * CFrame.new(0, H * 0.95, -4)
		foot.CFrame = base * CFrame.new(0, 4, -24)
	end)
end

workspace.ChildAdded:Connect(function(c) if c.Name == "AvalancheWave" then run(c) end end)
local now = workspace:FindFirstChild("AvalancheWave")
if now then task.spawn(run, now) end
