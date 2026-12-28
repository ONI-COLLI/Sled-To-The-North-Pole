--!strict
-- Скорость саней: снежная пыль и крупа из-под полозьев, веер снега в занос, облако при посадке после прыжка, белые следы воздуха на большой скорости —
-- это видят все, кто рядом. Тому, кто сидит в санях, ещё летит навстречу снег, по краям экрана — тонкие штрихи, камера чуть дрожит.
-- Цвет пыли — по местности: сахар, пепел, песок. На льду — ледяная крошка. «Меньше движения» в Roblox убирает штрихи и дрожь.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local info = ReplicatedStorage:WaitForChild("RunInfo")
local player = Players.LocalPlayer
local R = Config.Ride
local rgb = Color3.fromRGB
local rng = Random.new()

-- местность (RunInfo.Biome) -> цвет пыли; нет в списке — белый снег
local DUST: {[string]: Color3} = {
	["Candy Valley"] = rgb(255, 206, 232), ["Ash Volcano"] = rgb(126, 104, 100), ["Burnt Forest"] = rgb(150, 142, 138),
	["Mammoth Graveyard"] = rgb(236, 222, 196), ["Glowcap Forest"] = rgb(206, 196, 255), ["Crystal Glacier"] = rgb(206, 238, 255),
}
local SNOW, ICE = rgb(226, 238, 255), rgb(190, 234, 255) -- снег чуть голубее земли: белое на белом не видно

---------------------------------------------------------------- у саней
type Jet = { e: ParticleEmitter, rate: number, was: number }
type Rig = { base: BasePart, list: {Instance}, rear: {Jet}, front: {Jet}, carve: {[number]: {Jet}}, trails: {Trail}, tint: Color3?, air: number, fall: number }
local rig: Rig? = nil
local function drop()
	local r = rig
	if not r then return end
	rig = nil
	for _, x in r.list do x:Destroy() end
end
local function make(base: BasePart): Rig
	local r: Rig = { base = base, list = {}, rear = {}, front = {}, carve = { [-1] = {}, [1] = {} }, trails = {}, tint = nil, air = 0, fall = 0 }
	local low = -base.Size.Y / 2 - 1.1
	local function spot(at: Vector3, dir: Vector3): Attachment
		local a = Instance.new("Attachment"); a.Name = "SpeedFx"; a.CFrame = CFrame.lookAlong(at, dir); a.Parent = base
		table.insert(r.list, a)
		return a
	end
	local FRONT = Enum.NormalId.Front
	for _, x in {-1, 1} do
		-- шлейф позади: мягкие клубы и тяжёлая крупа
		local back = spot(Vector3.new(x * R.SampleX, low, 8.5), Vector3.new(x * 0.25, 0.42, 1))
		table.insert(r.rear, { rate = 42, was = 0, e = Vfx.emitter(back, { tex = "smoke", size = {0, 0.8, 0.35, 3.2, 1, 7}, alpha = {0, 0.5, 0.35, 0.62, 1, 1}, life = {0.5, 1.15}, speed = {5, 15}, spread = {20, 16},
			accel = Vector3.new(0, -3, 0), drag = 2.4, light = 0.85, dir = FRONT, inherit = 0.3 }) })
		table.insert(r.rear, { rate = 34, was = 0, e = Vfx.emitter(back, { tex = "flakes", size = {0, 0.7, 1, 1.5}, alpha = {0, 0.1, 0.7, 0.3, 1, 1}, life = {0.35, 0.8}, speed = {14, 30}, spread = {26, 22},
			accel = Vector3.new(0, -46, 0), light = 0.8, dir = FRONT, inherit = 0.35, spin = 120 }) })
		-- у носа полозья режут снег на две стороны: это видно и с водительского места
		local nose = spot(Vector3.new(x * (R.SampleX + 0.5), low + 0.2, -8.6), Vector3.new(x, 0.8, 0.2))
		table.insert(r.front, { rate = 70, was = 0, e = Vfx.emitter(nose, { tex = "flakes", size = {0, 0.5, 1, 1.5}, alpha = {0, 0.05, 0.7, 0.25, 1, 1}, life = {0.4, 0.75}, speed = {13, 27}, spread = {14, 24},
			accel = Vector3.new(0, -42, 0), light = 0.7, dir = FRONT, inherit = 0.72, spin = 120 }) })
		table.insert(r.front, { rate = 34, was = 0, e = Vfx.emitter(nose, { tex = "smoke", size = {0, 1, 0.4, 4.2, 1, 7}, alpha = {0, 0.35, 0.4, 0.55, 1, 1}, life = {0.45, 0.9}, speed = {9, 20}, spread = {16, 20},
			drag = 1.6, light = 0.75, dir = FRONT, inherit = 0.6 }) })
		-- занос: стена снега в сторону, куда сносит
		for _, z in {-5, 1.5, 7.5} do
			local side = spot(Vector3.new(x * (R.SampleX + 0.8), low, z), Vector3.new(x, 0.75, 0.1))
			table.insert(r.carve[x], { rate = 46, was = 0, e = Vfx.emitter(side, { tex = "flakes", size = {0, 0.8, 1, 2.2}, alpha = {0, 0.05, 0.6, 0.3, 1, 1}, life = {0.4, 0.85}, speed = {16, 34}, spread = {12, 24},
				accel = Vector3.new(0, -48, 0), light = 0.8, dir = FRONT, inherit = 0.4, spin = 140 }) })
			table.insert(r.carve[x], { rate = 22, was = 0, e = Vfx.emitter(side, { tex = "smoke", size = {0, 1, 0.4, 4, 1, 7.5}, alpha = {0, 0.45, 0.4, 0.6, 1, 1}, life = {0.5, 1}, speed = {10, 22}, spread = {16, 22},
				accel = Vector3.new(0, -5, 0), drag = 2.4, light = 0.85, dir = FRONT, inherit = 0.35 }) })
		end
		-- следы воздуха за верхними углами задка
		local a0, a1 = spot(Vector3.new(x * 2.9, 3.4, 8.4), Vector3.zAxis), spot(Vector3.new(x * 2.9, 3.16, 8.4), Vector3.zAxis)
		local t = Instance.new("Trail"); t.Name = "SpeedFx"; t.Attachment0 = a0; t.Attachment1 = a1; t.Lifetime = 0.32; t.MinLength = 0.2; t.FaceCamera = true
		t.LightEmission = 0.35; t.LightInfluence = 0.5; t.Transparency = NumberSequence.new(0.62, 1); t.WidthScale = NumberSequence.new(1, 0.2); t.Enabled = false; t.Parent = base
		table.insert(r.list, t); table.insert(r.trails, t)
	end
	rig = r
	return r
end
local function run(list: {Jet}, k: number)
	for _, j in list do
		local want = math.floor(j.rate * math.max(0, k) + 0.5)
		if want ~= j.was then j.was = want; j.e.Rate = want end
	end
end
local function paint(r: Rig, c: Color3)
	if r.tint == c then return end
	r.tint = c
	local seq = ColorSequence.new(c)
	for _, list in { r.rear, r.front, r.carve[-1], r.carve[1] } do for _, j in list do j.e.Color = seq end end
end

---------------------------------------------------------------- у того, кто едет
local ahead = Vfx.ghost(Vector3.new(44, 24, 1)); ahead.Name = "SpeedAhead"; ahead.Parent = workspace.CurrentCamera
-- летящий снег вытянут вдоль полёта
local streak = Vfx.emitter(ahead, { tex = "soft", size = {0, 0.2, 1, 0.42}, alpha = {0, 1, 0.2, 0.1, 0.8, 0.2, 1, 1}, life = {0.45, 0.7}, speed = {60, 90}, spread = {3, 3}, squash = {0, -3, 1, -3},
	light = 0.5, glow = 0.25, still = true, orient = Enum.ParticleOrientation.VelocityParallel, dir = Enum.NormalId.Front })
local streakWas = 0
-- порывы: бледные ленты воздуха проносятся мимо
local gust = Vfx.emitter(ahead, { tex = "gust", size = {0, 5, 1, 12}, alpha = {0, 1, 0.3, 0.7, 0.7, 0.78, 1, 1}, life = {0.45, 0.7}, speed = {70, 100}, spread = {4, 4}, light = 0.6, glow = 0.2, dir = Enum.NormalId.Front })

-- штрихи по краям экрана
local gui = Instance.new("ScreenGui"); gui.Name = "SpeedLines"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = -6
gui.Parent = player:WaitForChild("PlayerGui")
type Line = { f: Frame, t: number, life: number, a: number, far: number, len: number }
local lines: {Line} = {}
for i = 1, 26 do
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(1, 1, 1); f.BackgroundTransparency = 1; f.Visible = false
	local g = Instance.new("UIGradient"); g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 0) }); g.Parent = f
	f.Parent = gui
	lines[i] = { f = f, t = 0, life = 0, a = 0, far = 0, len = 0 }
end
local linesOn = false
local function drawLines(dt: number, k: number)
	if k <= 0.02 then
		if linesOn then linesOn = false; for _, l in lines do l.f.Visible = false end end
		return
	end
	linesOn = true
	local size = gui.AbsoluteSize
	local half = size / 2
	for i, l in lines do
		l.t += dt
		if l.t >= l.life then
			-- новый штрих: где-то у края, смотрит в середину экрана
			l.t = 0; l.life = rng:NextNumber(0.12, 0.3); l.a = (i + rng:NextNumber(-0.5, 0.5)) / #lines * math.pi * 2
			l.far = rng:NextNumber(0.86, 1.12); l.len = rng:NextNumber(0.18, 0.46)
			l.f.Visible = rng:NextNumber() < 0.25 + k * 0.75
		end
		if not l.f.Visible then continue end
		local p = l.t / l.life
		local c, s = math.cos(l.a), math.sin(l.a)
		local d = l.far + p * 0.16
		l.f.Position = UDim2.fromOffset(half.X + c * half.X * 1.12 * d, half.Y + s * half.Y * 1.2 * d)
		l.f.Rotation = math.deg(math.atan2(s * half.Y, c * half.X))
		l.f.Size = UDim2.fromOffset(size.Y * l.len * (0.6 + 0.6 * k), math.max(2, size.Y * 0.0042))
		l.f.BackgroundTransparency = 1 - 0.72 * k * math.sin(math.pi * p)
	end
end

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
local lineK = 0
RunService:BindToRenderStep("SpeedFX", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local cam = workspace.CurrentCamera
	local sled = workspace:FindFirstChild("Sled")
	local base = sled and sled:IsA("Model") and sled.PrimaryPart
	if rig and (not base or rig.base ~= base) then drop() end
	local own, speed = 0, 0
	if base and (base.Position - cam.CFrame.Position).Magnitude < 420 then
		local r = rig or make(base)
		local v = base.AssemblyLinearVelocity
		speed = if base.Anchored then 0 else v.Magnitude
		local track = workspace:FindFirstChild("Track")
		rp.FilterDescendantsInstances = if track then { track, workspace.Terrain } else { workspace.Terrain }
		local hit = if speed > 5 then workspace:Raycast(base.Position, base.CFrame.UpVector * -4.6, rp) else nil
		local ice = hit ~= nil and hit.Instance:GetAttribute("Surface") == "Ice"
		local color = if ice then ICE else DUST[(info:GetAttribute("Biome") :: string?) or ""] or SNOW
		paint(r, color)
		local k = if hit then math.clamp((speed - 9) / 62, 0, 1.25) else 0
		local deep = if hit and hit.Instance:IsA("Terrain") then 1.5 else 1 -- по целине снега летит больше
		run(r.rear, k * deep * (if ice then 0.55 else 1))
		run(r.front, math.clamp((speed - 16) / 60, 0, 1) * (if hit then deep else 0))
		local side = v:Dot(base.CFrame.RightVector)
		local slip = if hit and speed > 12 then math.clamp((math.abs(side) - 5) / 20, 0, 1) else 0
		run(r.carve[1], if side > 0 then slip else 0); run(r.carve[-1], if side < 0 then slip else 0)
		for _, t in r.trails do t.Enabled = speed > 64 end
		-- прыжок кончился: облако снега вокруг саней
		if hit or speed <= 5 then
			if r.air > 0.4 and hit and r.fall < -10 then
				local hard = math.clamp(-r.fall / 45, 0.25, 1)
				Vfx.skirt(hit.Position, math.floor(10 + 14 * hard), 5 + 5 * hard, ColorSequence.new(color), 1)
				Vfx.chunks(hit.Position, { n = math.floor(4 + 7 * hard), color = { color }, size = {0.3, 0.9}, speed = {10, 24}, up = {12, 26} })
				Vfx.shake(0.35 * hard, hit.Position, 90)
				Sfx.play("SnowFall", hit.Position, 0.5 * hard, 1.15, 160)
			end
			r.air, r.fall = 0, 0
		else
			r.air += dt; r.fall = math.min(r.fall, v.Y)
		end
		-- едет ли сам игрок
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if seat and sled and seat:IsDescendantOf(sled) then
			own = speed
			if speed > 1 then
				local dir = v / speed
				local at = cam.CFrame.Position + dir * (34 + speed * 0.16)
				ahead.CFrame = CFrame.lookAlong(at, -dir)
			end
		end
	end
	if rig and (not base or (base.Position - cam.CFrame.Position).Magnitude >= 420) then
		-- сани далеко: всё выключено, но не сломано
		run(rig.rear, 0); run(rig.front, 0); run(rig.carve[1], 0); run(rig.carve[-1], 0)
		for _, t in rig.trails do t.Enabled = false end
		rig.air, rig.fall = 0, 0
	end
	local rate = math.floor(150 * math.clamp((own - 34) / 50, 0, 1) + 0.5)
	if rate ~= streakWas then
		streakWas = rate; streak.Rate = rate; gust.Rate = math.floor(rate / 14)
		streak.Color = ColorSequence.new(if rig and rig.tint then rig.tint:Lerp(SNOW, 0.5) else SNOW)
	end
	local still = GuiService.ReducedMotionEnabled
	lineK += ((if still then 0 else math.clamp((own - 50) / 42, 0, 1)) - lineK) * math.min(1, dt * 4)
	drawLines(dt, lineK)
	Vfx.tremble("Speed", math.clamp((own - 58) / 60, 0, 0.6))
end)
