--!strict
-- Вид и звук катастроф у игрока. Правила — на сервере (DisasterService, SkyService, EventService), здесь только то, что видно и слышно:
-- воронка смерча, молнии и метка, разломы, волна мороза, хвосты падающих камней, летящий снег, иней по краям экрана.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Shelter = require(Shared:WaitForChild("Shelter")) -- под крышей ивент почти не виден и слышен глуше
local E = Config.Events :: any
local info = ReplicatedStorage:WaitForChild("RunInfo")
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DisasterFx", 60) :: RemoteEvent
local player = Players.LocalPlayer
local rng = Random.new()
local rgb = Color3.fromRGB
local FLAT = Vector3.new(1, 0, 1)
local tint = Vfx.tint
local SNOW = rgb(236, 243, 255)

local function eye(): Vector3 return workspace.CurrentCamera.CFrame.Position end
local function near(pos: Vector3, range: number): number return math.clamp(1 - (eye() - pos).Magnitude / range, 0, 1) end
local function biome(): string return (info:GetAttribute("Biome") :: string?) or "" end
local event = ""
local since = 0

---------------------------------------------------------------- воздух: летящий снег, полосы ветра, пепел, искры
local air = Vfx.ghost(Vector3.new(120, 44, 60), Vfx.box)
local flakes = Vfx.emitter(air, { tex = "flakes", size = {0, 3.4, 1, 3.4}, alpha = {0, 1, 0.1, 0.05, 0.85, 0.1, 1, 1}, life = {0.8, 1.3}, speed = {60, 90}, spread = {5, 5}, light = 0.6, spin = 90, dir = Enum.NormalId.Front })
local gust = Vfx.emitter(air, { tex = "gust", color = tint(SNOW), size = {0, 22, 1, 36}, alpha = {0, 1, 0.3, 0.55, 0.7, 0.62, 1, 1}, life = {0.9, 1.5}, speed = {60, 90}, spread = {4, 3}, light = 0.7, spin = 0, turn = 0, dir = Enum.NormalId.Front })
local embers = Vfx.emitter(air, { tex = "spark", color = tint(rgb(255, 210, 120), rgb(255, 90, 20)), size = {0, 0.5, 1, 0.1}, alpha = {0, 0, 0.8, 0.2, 1, 1}, life = {1.4, 2.6}, speed = {6, 16}, spread = {60, 60}, glow = 0.7, light = 0, bright = 2, accel = Vector3.new(0, 5, 0), dir = Enum.NormalId.Front })
type Air = { flakes: number?, gust: number?, embers: number?, speed: number, roar: number?, ash: boolean?, fall: number?, frost: number? }
local AIR: {[string]: Air} = {
	Blizzard = { flakes = 230, gust = 26, speed = 92, roar = 0.9, frost = 0.42 },
	Gale = { flakes = 110, gust = 22, speed = 84, roar = 0.75, frost = 0.15 },
	Tornado = { flakes = 90, gust = 12, speed = 66, roar = 0.35 },
	Thunder = { flakes = 120, gust = 7, speed = 58, roar = 0.4, fall = 34 },
	DeepFreeze = { flakes = 60, gust = 8, speed = 24, roar = 0.25, frost = 0.3 },
	Eruption = { flakes = 90, gust = 0, speed = 9, ash = true, fall = 9, embers = 26 },
	AvalancheWarn = { flakes = 40, gust = 4, speed = 30, roar = 0.2 },
	Avalanche = { flakes = 90, gust = 12, speed = 80, roar = 0.4 },
}
local roar = Sfx.bed("WindRoar")
local roarV, windAng, gustAt = 0, rng:NextNumber(0, 6), 0
local camWas, camV = eye(), Vector3.zero
local function airStep(dt: number)
	local a = AIR[event]
	local pos = eye()
	local moved = (pos - camWas) / math.max(dt, 1 / 240)
	camWas = pos
	if moved.Magnitude < 250 then camV = camV:Lerp(moved, math.min(1, dt * 4)) end
	local open, loud = Shelter.felt(0), Shelter.felt(0.3)
	flakes.Rate = if a then (a.flakes or 0) * open else 0; gust.Rate = if a then (a.gust or 0) * open else 0; embers.Rate = if a then (a.embers or 0) * open else 0
	roarV += ((if a then a.roar or 0 else 0) - roarV) * math.min(1, dt * 1.2)
	roar:set(roarV * (0.85 + 0.25 * math.noise(os.clock() * 0.5, 4)) * loud)
	if not a then return end
	windAng += dt * math.noise(os.clock() * 0.2, 8) * 0.5
	local dir = Vector3.new(math.cos(windAng), 0, math.sin(windAng))
	local wind = info:GetAttribute("Wind") :: Vector3?
	local tw = info:GetAttribute("Twister") :: Vector3?
	if tw then dir = (tw - pos) * FLAT elseif wind and wind.Magnitude > 1 then dir = wind end
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
	local v = dir * a.speed - Vector3.yAxis * (a.fall or 6)
	-- облако частиц ставим против ветра и по ходу саней: долетят как раз до камеры
	air.CFrame = CFrame.lookAlong(pos + camV * 0.7 - v * 0.5 + Vector3.yAxis * 6, v)
	flakes.Speed = NumberRange.new(v.Magnitude * 0.8, v.Magnitude * 1.2); gust.Speed = flakes.Speed
	if (a.roar or 0) > 0.3 and os.clock() > gustAt then
		gustAt = os.clock() + rng:NextNumber(3.5, 8)
		Sfx.play("Gust", nil, (0.5 + 0.4 * (a.roar or 0)) * loud, rng:NextNumber(0.85, 1.1))
	end
end

---------------------------------------------------------------- иней по краям экрана: мороз, метель и когда сам почти замёрз
local gui = Instance.new("ScreenGui"); gui.Name = "FrostEdge"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = -4
gui.Parent = player:WaitForChild("PlayerGui")
local frost = Instance.new("ImageLabel"); frost.Size = UDim2.fromScale(1.04, 1.04); frost.Position = UDim2.fromScale(-0.02, -0.02); frost.BackgroundTransparency = 1
frost.Image = Vfx.TEX.frost; frost.ImageTransparency = 1; frost.Visible = false; frost.Parent = gui
local frostV, chillFrom, chillTo, chillHit = 0, 0, 0, 0
local function frostStep(dt: number)
	local a = AIR[event]
	local felt = Shelter.felt(0.1)
	local want = if a then (a.frost or 0) * felt else 0
	local now = os.clock()
	if now < chillTo then want = math.max(want, (0.35 + 0.6 * (now - chillFrom) / (chillTo - chillFrom)) * (if Shelter.tent then 1 else felt)) end
	want = math.max(want, chillHit)
	chillHit = math.max(0, chillHit - dt * 0.28)
	local warmth = (player:GetAttribute("Warmth") :: number?) or 100
	if warmth < 35 and player:GetAttribute("InLobby") ~= true and info:GetAttribute("Hot") == nil then want = math.max(want, (35 - warmth) / 35 * 0.8) end
	frostV += (want - frostV) * math.min(1, dt * (if want > frostV then 2.6 else 0.9))
	frost.Visible = frostV > 0.02
	frost.ImageTransparency = 1 - frostV
	local s = 1.22 - 0.2 * math.min(1, frostV * 1.2) -- нарастает от краёв к середине
	frost.Size = UDim2.fromScale(s, s); frost.Position = UDim2.fromScale((1 - s) / 2, (1 - s) / 2)
end

---------------------------------------------------------------- куски снега и льда из набора лавины
local function clump(size: Vector3, color: Color3): BasePart
	local kit = ReplicatedStorage:FindFirstChild("AvalancheParts")
	local m = kit and kit:FindFirstChild(if rng:NextNumber() < 0.5 then "SnowClumpS" else "SnowClumpM")
	local src = m and m:FindFirstChildWhichIsA("BasePart", true)
	local p = if src then src:Clone() else Instance.new("WedgePart")
	local paint = p:FindFirstChildOfClass("SurfaceAppearance")
	for _, d in p:GetChildren() do if d ~= paint then d:Destroy() end end
	if paint then paint.Color = color end
	p.Size = size; p.Color = color; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	return p
end

---------------------------------------------------------------- смерч
-- кольцо воронки: каждое следующее в K раз больше, верх одного заходит за низ другого (blender/vfx_funnel.py)
local K, RINGS, S0, MID = 1.28, 9, 4.2, 0.965
type Scrap = { p: BasePart, size: Vector3, ang: number, h: number, up: number, r: number, spin: Vector3 }
local roof, roofAt = false, 0 -- над головой крыша: смерч не тянет
local function tornado()
	local source = ReplicatedStorage:WaitForChild("FxParts"):WaitForChild("FunnelRing") :: MeshPart
	local unit = source.Size
	local sweet = biome() == "Candy Valley"
	local ashy = info:GetAttribute("Hot") ~= nil
	local dark = if sweet then rgb(214, 130, 178) elseif ashy then rgb(96, 82, 78) else rgb(112, 122, 144)
	local pale = if sweet then rgb(255, 214, 236) elseif ashy then rgb(170, 148, 138) else rgb(214, 224, 240)
	local box = Instance.new("Folder"); box.Name = "Twister"; box.Parent = Vfx.box
	local parts, cfs, scale = {} :: {BasePart}, {} :: {CFrame}, {} :: {Vector3}
	for i = 0, RINGS - 1 do
		for layer = 1, 2 do
			local p = source:Clone()
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			-- внизу светлый поднятый снег, выше — тёмная туча
			if sa then sa.Color = pale:Lerp(dark, math.clamp(i / 6 + (if layer == 2 then 0.25 else 0), 0, 1)) end
			local s = S0 * K ^ i * (if layer == 2 then 0.8 else 1)
			table.insert(scale, Vector3.new(unit.X * s, unit.Y * S0 * K ^ i, unit.Z * s))
			p.Size = Vector3.one * 0.1; p.Parent = box
			table.insert(parts, p); table.insert(cfs, CFrame.new())
		end
	end
	-- подножие: снег рвёт с земли и раскидывает по кругу
	local foot = Vfx.ghost(Vector3.one, box)
	local dust: {ParticleEmitter} = {}
	for k = 1, 4 do
		local a = Instance.new("Attachment"); a.Position = Vector3.new(math.cos(k * math.pi / 2) * 10, 1, math.sin(k * math.pi / 2) * 10); a.Parent = foot
		table.insert(dust, Vfx.emitter(a, { color = tint(pale, pale:Lerp(dark, 0.4)), size = {0, 7, 0.4, 15, 1, 24}, life = {0.9, 1.7}, speed = {4, 14}, spread = {80, 80}, rate = 15, accel = Vector3.new(0, 10, 0), light = 0.9, spin = 90 }))
	end
	local head = Instance.new("Attachment"); head.Parent = foot
	table.insert(dust, Vfx.emitter(head, { color = tint(dark, dark:Lerp(Color3.new(0.1, 0.1, 0.15), 0.35)), size = {0, 50, 1, 105}, alpha = {0, 1, 0.2, 0.25, 0.7, 0.4, 1, 1}, life = {2.6, 4.4}, speed = {14, 34}, spread = {180, 25}, rate = 9, light = 0.9, spin = 40 }))
	-- в воздухе кружит всё, что сорвало: снег, доски, ветки; часть тянет за собой белые ленты
	local scraps: {Scrap} = {}
	for i = 1, 22 do
		local wood = i % 3 == 0
		local size = if wood then Vector3.new(rng:NextNumber(0.5, 1), 0.35, rng:NextNumber(4, 9)) else Vector3.one * rng:NextNumber(1, 3.4)
		local p: BasePart
		if wood then
			p = Instance.new("WedgePart"); p.Material = Enum.Material.Wood; p.Color = rgb(126, 92, 64); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		else p = clump(size, if i % 2 == 0 then pale else dark) end
		p.Size = Vector3.one * 0.05; p.Parent = box
		if i <= 7 then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Position = Vector3.new(0, 1.1, 0); b.Position = Vector3.new(0, -1.1, 0); a.Parent = p; b.Parent = p
			local t = Instance.new("Trail"); t.Attachment0 = a; t.Attachment1 = b; t.Lifetime = 0.55; t.FaceCamera = true; t.Color = ColorSequence.new(pale); t.LightInfluence = 0.8
			t.Transparency = NumberSequence.new(0.35, 1); t.WidthScale = NumberSequence.new(1.4, 0.2); t.Parent = p
		end
		table.insert(scraps, { p = p, size = size, ang = rng:NextNumber(0, 6.28), h = rng:NextNumber(0, 95), up = rng:NextNumber(7, 20), r = rng:NextNumber(0.9, 1.5), spin = rng:NextUnitVector() * rng:NextNumber(2, 7) })
	end
	local voice = Vfx.ghost(Vector3.one, box)
	local howl, deep = Sfx.bed("Tornado", voice, 620), Sfx.bed("Rumble", voice, 380)

	local at = info:GetAttribute("Twister") :: Vector3
	local grow, t = 0, 0
	while true do
		local dt = RunService.PreRender:Wait()
		t += dt
		local goal = info:GetAttribute("Twister") :: Vector3?
		if goal then
			-- ушёл далеко назад и встаёт заново впереди
			if (goal - at).Magnitude > 150 then at = goal; grow = 0 else at = at:Lerp(goal, 1 - math.exp(-dt * 5)) end
			grow = math.min(1, grow + dt / 2.2)
		else
			grow -= dt / 1.8
			if grow <= 0 then break end
		end
		local g = grow * grow * (3 - 2 * grow)
		local function bend(z: number): Vector3
			-- хобот гнётся: чем выше, тем шире качает
			local k = z / 110
			return Vector3.new(math.noise(t * 0.35, z * 0.012, 1) * 46 * k + math.sin(t * 1.7 + z * 0.05) * 2.4, 0, math.noise(t * 0.35, z * 0.012, 7) * 46 * k + math.cos(t * 1.5 + z * 0.05) * 2.4)
		end
		local n = 0
		for i = 0, RINGS - 1 do
			local s = S0 * K ^ i
			local z = S0 * (K ^ i - 1) / (K - 1)
			local lo, hi = bend(z), bend(z + s * 1.9)
			local up = (Vector3.yAxis * s * 1.9 + hi - lo).Unit
			for layer = 1, 2 do
				n += 1
				parts[n].Size = scale[n] * Vector3.new(g, 0.4 + 0.6 * g, g) * (1 + 0.05 * math.sin(t * 3 + i))
				local c = at + lo + Vector3.yAxis * (z + s * MID - 1.5) * (0.4 + 0.6 * g)
				local side = up:Cross(Vector3.zAxis).Unit
				cfs[n] = CFrame.fromMatrix(c, side, up) * CFrame.Angles(0, t * (if layer == 1 then 5.4 else 7.6) / K ^ (i * 0.55) + i * 1.3 * layer, 0)
			end
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		foot.CFrame = CFrame.new(at) * CFrame.Angles(0, t * 5, 0)
		head.WorldPosition = at + bend(105) + Vector3.yAxis * 112 * g
		voice.Position = at + Vector3.yAxis * 14
		for _, c in scraps do
			c.h += c.up * dt; c.ang += dt * (6.4 - c.h * 0.03)
			if c.h > 98 then c.h = 0; c.ang = rng:NextNumber(0, 6.28) end
			local r = (7 + c.h * 0.44) * c.r * g
			local k = math.min(1, c.h / 8, (98 - c.h) / 14) * g
			c.p.Size = c.size * math.max(0.03, k)
			c.p.CFrame = CFrame.new(at + bend(c.h) + Vector3.new(math.cos(c.ang) * r, c.h + 1, math.sin(c.ang) * r)) * CFrame.Angles(c.spin.X * t, c.spin.Y * t, c.spin.Z * t)
		end
		for _, e in dust do e.Enabled = goal ~= nil end
		local close = near(at, 230)
		howl:set(g * (0.55 + 0.6 * close), 0.92 + 0.14 * close); deep:set(g * close)
		Vfx.tremble("Tornado", close ^ 2 * 1.5 * g)
		-- идущего пешком тянет к воронке
		local char = player.Character
		local hum, root = char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and not hum.SeatPart and not root.Anchored and goal then
			local off = (at - root.Position) * FLAT
			local k = math.clamp(1 - off.Magnitude / E.Tornado.Far, 0, 1) ^ 1.4
			if os.clock() > roofAt then
				roofAt = os.clock() + 0.3
				local up = RaycastParams.new(); up.FilterDescendantsInstances = { char :: Model }; up.RespectCanCollide = true
				roof = workspace:Raycast(root.Position, Vector3.yAxis * 45, up) ~= nil
			end
			if k > 0 and off.Magnitude > 3 and not roof and not (char :: Model):GetAttribute("Ragdolled") then
				-- скорость Humanoid гасит сам, поэтому сдвигаем: шагом у самой воронки не уйти, бегом — можно
				local way = (off.Unit + off.Unit:Cross(Vector3.yAxis) * 0.4).Unit
				local wall = RaycastParams.new(); wall.FilterDescendantsInstances = { char :: Model }; wall.RespectCanCollide = true
				if not workspace:Raycast(root.Position, way * 2.2, wall) then root.CFrame += way * 21 * k * g * dt end
			end
		end
	end
	Vfx.tremble("Tornado", 0)
	howl:stop(); deep:stop()
	box:Destroy()
end
local spinning = false
local function twister()
	if spinning or not info:GetAttribute("Twister") then return end
	spinning = true
	local ok, err = pcall(tornado)
	if not ok then warn("[DisasterFX] " .. tostring(err)) end
	spinning = false
end
info:GetAttributeChangedSignal("Twister"):Connect(twister)
task.spawn(twister)

---------------------------------------------------------------- молнии
local BLUE = rgb(80, 140, 255)
local spots: {any} = {} -- показанные места ударов
local function dropMarks() for _, s in spots do s.live = false end; table.clear(spots) end
-- место удара: круг на снегу сжимается, над ним столб света от тучи до земли, искры бегут вверх всё гуще
local function spot(pos: Vector3, time: number, r: number)
	local st = { live = true }
	table.insert(spots, st)
	pos = Vfx.floor(pos + Vector3.yAxis * 3).Position
	local m = Vfx.mark(BLUE)
	local function pillar(): BasePart
		local c = Instance.new("Part"); c.Shape = Enum.PartType.Cylinder; c.Material = Enum.Material.Neon; c.Color = BLUE; c.Transparency = 1
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
		c.CFrame = CFrame.new(pos + Vector3.yAxis * 100) * CFrame.Angles(0, 0, math.pi / 2); c.Parent = Vfx.box
		return c
	end
	local core, halo = pillar(), pillar()
	local g = Vfx.ghost(Vector3.new(r * 1.5, 0.4, r * 1.5), Vfx.box); g.Position = pos + Vector3.yAxis * 0.4
	local up = Vfx.emitter(g, { tex = "spark", color = tint(rgb(225, 238, 255), BLUE), size = {0, 1.1, 1, 0.1}, alpha = {0, 0, 1, 0.7}, life = {0.5, 1}, speed = {7, 16}, spread = {12, 12}, rate = 8, accel = Vector3.new(0, 16, 0), glow = 1, light = 0 })
	local haze = Vfx.emitter(g, { tex = "glow", color = tint(BLUE), size = {0, r * 0.9, 1, r * 1.5}, alpha = {0, 1, 0.4, 0.8, 1, 1}, life = {0.5, 0.8}, speed = {0, 1}, rate = 5, glow = 1, light = 0 })
	local l = Instance.new("PointLight"); l.Color = BLUE; l.Range = r * 3.4; l.Brightness = 0; l.Parent = g
	Sfx.play("Arc", pos, 0.8, 0.85, 170)
	local t, buzz = 0, 0.8
	while st.live and t < time do
		local dt = RunService.PreRender:Wait()
		t += dt; buzz -= dt
		local k = math.clamp(t / time, 0, 1)
		m:set(pos, r, k)
		local flick = 0.75 + 0.25 * math.noise(t * (7 + 20 * k), pos.X)
		local w = 0.5 + 2.2 * k * k
		core.Size = Vector3.new(200, w, w); core.Transparency = 1 - (0.12 + 0.6 * k ^ 3) * flick; core.Color = BLUE:Lerp(Color3.new(1, 1, 1), k ^ 3)
		halo.Size = Vector3.new(200, w * 3 + 1, w * 3 + 1); halo.Transparency = 1 - (0.05 + 0.16 * k * k) * flick
		l.Brightness = (0.6 + 5 * k * k) * flick
		up.Rate = 8 + 60 * k * k; haze.Rate = 5 + 14 * k
		if buzz <= 0 then
			buzz = 0.75 - 0.5 * k
			Sfx.play("Arc", pos, 0.35 + 0.5 * k, 0.9 + 0.7 * k, 150)
			local a = rng:NextNumber(0, 6.28)
			Vfx.burst(pos + Vector3.new(math.cos(a), 0.05, math.sin(a)) * r * rng:NextNumber(0.3, 1), 5, { tex = "spark", color = tint(rgb(235, 242, 255), BLUE), size = {0, 1.5, 1, 0.1}, life = {0.15, 0.35}, speed = {8, 20}, spread = {80, 80}, glow = 1, light = 0 })
		end
	end
	local i = table.find(spots, st); if i then table.remove(spots, i) end
	m:done(); core:Destroy(); halo:Destroy(); l.Enabled = false; up.Enabled = false; haze.Enabled = false
	task.wait(1)
	g:Destroy()
end
local function burnTree(pos: Vector3)
	local best: Model?, bd = nil, 30
	for _, t in CollectionService:GetTagged("ChopTree") do
		if t:IsA("Model") and t:IsDescendantOf(workspace) then
			local d = ((t:GetPivot().Position - pos) * FLAT).Magnitude
			if d < bd then best, bd = t, d end
		end
	end
	if not best then return end
	local h = (best:GetAttribute("H") :: number?) or 24
	local g = Vfx.ghost(Vector3.new(h * 0.18, h * 0.6, h * 0.18), Vfx.box)
	g.Position = best:GetPivot().Position + Vector3.yAxis * h * 0.5
	local f = Vfx.emitter(g, { tex = "fire", size = {0, h * 0.12, 0.3, h * 0.24, 1, h * 0.16}, life = {0.5, 1}, speed = {4, 10}, spread = {20, 20}, rate = 26, accel = Vector3.new(0, 9, 0), glow = 0.2, light = 0, bright = 1.3, spin = 50 })
	local s = Vfx.emitter(g, { color = tint(rgb(70, 66, 74), rgb(120, 122, 134)), size = {0, h * 0.2, 1, h * 0.6}, life = {2, 3.6}, speed = {8, 16}, spread = {14, 14}, rate = 6, accel = Vector3.new(0, 5, 0), light = 0.9, z = -1 })
	local l = Instance.new("PointLight"); l.Color = rgb(255, 150, 60); l.Range = 46; l.Brightness = 3; l.Parent = g
	local bed = Sfx.bed("Campfire", g, 130); bed:set(0.9)
	task.delay(13, function() f.Enabled = false; s.Enabled = false; TweenService:Create(l, TweenInfo.new(1.5), { Brightness = 0 }):Play(); bed:set(0); task.wait(3.6); bed:stop(); g:Destroy() end)
end
local function strike(pos: Vector3, r: number, aimed: boolean)
	local from = pos + Vector3.new(rng:NextNumber(-46, 46), 210, rng:NextNumber(-46, 46))
	Vfx.bolt(from, pos, rgb(120, 165, 255), if aimed then 1.5 else 1.1)
	Vfx.impact("bolt", pos, r)
	local d = (eye() - pos).Magnitude
	Vfx.flash(0.34 * math.clamp(1.15 - d / 420, 0.15, 1) * Shelter.felt(0.1), rgb(200, 220, 255), 0.4)
	Sfx.play("Zap", pos, 1.1, 1, 200)
	task.delay(math.min(0.8, d / 900), function() Sfx.play(if d < 150 then "Thunder" else "ThunderFar", nil, math.clamp(1.15 - d / 500, 0.35, 1)) end)
	if not aimed then burnTree(pos) end
end

---------------------------------------------------------------- разломы
local function rift(pts: {Vector3}, warnFor: number, stay: number)
	local hot = biome() == "Ash Volcano"
	local mid = pts[math.ceil(#pts / 2)]
	if (eye() - mid).Magnitude > 700 then return end
	-- ломаная из коротких кусков: у краёв тоньше
	local line = {}
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		for k = 0, 2 do
			local j = if k == 0 then 0 else 1.5
			table.insert(line, a:Lerp(b, k / 3) + Vector3.new(rng:NextNumber(-j, j), 0, rng:NextNumber(-j, j)))
		end
	end
	table.insert(line, pts[#pts])
	local all: {BasePart} = {}
	local segs = {}
	local n = #line - 1
	for i = 1, n do
		local a, b = line[i], line[i + 1]
		local k = math.sin((i - 0.5) / n * math.pi) ^ 0.5
		local w = (if i == 1 or i == n then 1 else rng:NextNumber(4, 7.5)) * k
		local cf = CFrame.lookAt((a + b) / 2 + Vector3.yAxis * 0.09, b + Vector3.yAxis * 0.09)
		local len = (b - a).Magnitude * 1.22
		-- тело трещины и вторая, повёрнутая полоса: вместе край выходит рваным
		for v = 1, 2 do
			local p = Vfx.ghost(Vector3.new(0.25, 0.16, len), Vfx.box); p.Transparency = 1; p.Material = Enum.Material.SmoothPlastic; p.Color = if hot then rgb(38, 20, 18) else rgb(16, 20, 34)
			local turn = if v == 1 then 0 else rng:NextNumber(-0.5, 0.5)
			p.CFrame = cf * CFrame.new(0, v * 0.012, 0) * CFrame.Angles(0, turn, 0)
			table.insert(all, p); table.insert(segs, { p = p, w = if v == 1 then w else w * 0.75, len = if v == 1 then len else len * 0.8, i = i })
		end
		if hot then
			local p = Vfx.ghost(Vector3.new(0.12, 0.16, len), Vfx.box); p.Transparency = 1; p.Material = Enum.Material.Neon; p.Color = rgb(255, 98, 20); p.CFrame = cf * CFrame.new(0, 0.05, 0)
			table.insert(all, p); table.insert(segs, { p = p, w = w * 0.45, len = len, i = i })
		end
	end
	Sfx.play("Crack", mid, 0.8, 1.1, 260); Sfx.play("Pebbles", mid, 0.7, 1, 200)
	-- предупреждение: тонкая трещина бежит от середины к обочинам, по ней прыгает снег
	for _, s in segs do
		task.delay(math.abs(s.i - n / 2) / (n / 2) * warnFor * 0.6, function()
			s.p.Transparency = 0
			TweenService:Create(s.p, TweenInfo.new(warnFor * 0.5), { Size = Vector3.new(math.max(0.3, s.w * 0.22), 0.16, s.len) }):Play()
			if s.i % 3 == 0 then Vfx.burst(s.p.Position, 3, { color = tint(SNOW), size = {0, 0.8, 1, 3}, life = {0.5, 1}, speed = {3, 9}, spread = {40, 40}, light = 0.9 }) end
		end)
	end
	Vfx.shake(0.45, mid, 220)
	task.wait(warnFor)
	-- раскрылась
	Sfx.play("Quake", mid, 1.2, 1, 420); Sfx.play("Crack", mid, 1.1, 0.8, 320); Sfx.play("Slide", mid, 0.8, 1, 260)
	Vfx.shake(1, mid, 230)
	for _, s in segs do TweenService:Create(s.p, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(s.w, 0.16, s.len) }):Play() end
	local rock, snow = if hot then rgb(92, 70, 68) else rgb(150, 156, 176), if hot then rgb(120, 104, 102) else rgb(232, 240, 255)
	for i = 1, n do
		local a, b = line[i], line[i + 1]
		local along = (b - a).Unit
		local out = along:Cross(Vector3.yAxis).Unit
		local w = segs[(i - 1) * (if hot then 3 else 2) + 1].w
		for side = -1, 1, 2 do
			if rng:NextNumber() < 0.16 then continue end
			-- льдины и пласты вздыбились по краям
			local size = Vector3.new(rng:NextNumber(2.6, 5.4), rng:NextNumber(1, 2.6), rng:NextNumber(3, 6.4))
			local p = clump(size, if rng:NextNumber() < 0.4 then rock else snow)
			local cf = CFrame.lookAlong(a:Lerp(b, rng:NextNumber()) + out * side * (w / 2 + size.X * 0.32), along) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.5, 0.5), -side * rng:NextNumber(0.25, 0.7))
			p.CFrame = cf - Vector3.yAxis * 2; p.Parent = Vfx.box
			TweenService:Create(p, TweenInfo.new(rng:NextNumber(0.25, 0.5), Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = cf + Vector3.yAxis * 0.25 }):Play()
			table.insert(all, p)
		end
		if i % 2 == 0 then
			Vfx.burst(a + Vector3.yAxis * 0.5, 4, { color = if hot then tint(rgb(150, 120, 112), rgb(90, 80, 82)) else tint(SNOW, rgb(190, 196, 210)), size = {0, 2, 0.4, 6, 1, 10}, life = {0.9, 1.9}, speed = {10, 30}, spread = {16, 16}, drag = 2.2, accel = Vector3.new(0, -4, 0), light = 0.9 })
			if hot then Vfx.burst(a, 3, { tex = "fire", size = {0, 2, 0.4, 5, 1, 4}, life = {0.5, 0.9}, speed = {12, 26}, spread = {14, 14}, drag = 2, glow = 0.2, light = 0, bright = 1.3 }) end
		end
		if i % 4 == 0 then Vfx.chunks(a, { n = 3, color = { rock, snow }, size = {0.4, 1.3}, speed = {4, 18}, up = {14, 34} }) end
	end
	local breath: ParticleEmitter? = nil
	local g = Vfx.ghost(Vector3.new((pts[#pts] - pts[1]).Magnitude * 0.8, 0.5, 2), Vfx.box)
	g.CFrame = CFrame.lookAlong(mid, (pts[#pts] - pts[1]).Unit:Cross(Vector3.yAxis))
	-- из глубины тянет холодом (в вулкане — жаром)
	breath = Vfx.emitter(g, { color = if hot then tint(rgb(255, 170, 110), rgb(120, 96, 92)) else tint(rgb(220, 236, 255)), size = {0, 2, 1, 8}, alpha = {0, 1, 0.3, 0.6, 1, 1}, life = {1.2, 2.4}, speed = {2, 6}, spread = {20, 20}, rate = 9, light = 0.9 })
	table.insert(all, g)
	task.wait(stay)
	if breath then breath.Enabled = false end
	for _, p in all do TweenService:Create(p, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = p.Position - Vector3.yAxis * 2.2, Transparency = 1 }):Play() end
	task.wait(1.5)
	for _, p in all do p:Destroy() end
end

---------------------------------------------------------------- волна мороза
local function chill(time: number)
	chillFrom, chillTo = os.clock(), os.clock() + time
	Sfx.play("Freeze", nil, 0.8, 0.8); Sfx.play("IceGroan", nil, 0.6, 0.9)
	-- холод ползёт по земле к ногам
	for i = 1, math.floor(time / 0.25) do
		local k = i * 0.25 / time
		if Shelter.felt(0) < 0.5 and not Shelter.tent then Vfx.tremble("Chill", 0); task.wait(0.25) continue end
		for _ = 1, 2 do
			local a = rng:NextNumber(0, 6.28)
			local at = eye() + camV * 0.6 + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(16, 46)
			Vfx.burst(Vfx.floor(at).Position + Vector3.yAxis * 1.5, 3, { color = tint(rgb(206, 232, 255)), size = {0, 5, 1, 15}, alpha = {0, 1, 0.3, 0.45, 1, 1}, life = {1.2, 2.2}, speed = {3, 9}, spread = {90, 90}, light = 0.8, drag = 1 })
		end
		Vfx.tremble("Chill", k * 0.5)
		if i % 5 == 0 then Sfx.play("IceCrack", nil, 0.2 + 0.4 * k, 1 + k * 0.3) end
		task.wait(0.25)
	end
	Vfx.tremble("Chill", 0)
end
local function freeze(safe: boolean)
	chillHit = if safe then 0.55 else 1
	Vfx.flash(if safe then 0.12 else 0.26, rgb(170, 220, 255), 0.8)
	Vfx.shake(if safe then 0.5 else 0.9)
	Sfx.play("IceBreak", nil, if safe then 0.5 else 0.9, 0.8); Sfx.play("Freeze", nil, 0.9, 1)
	local at = Vfx.floor(eye() - Vector3.yAxis * 2).Position
	Vfx.wave(at, 34, rgb(150, 210, 255), 0.8, 0.8)
	-- снежная пыль кольцом вокруг, но не в лицо
	for i = 1, 14 do
		local a = i / 14 * 6.28
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		Vfx.burst(CFrame.lookAlong(Vfx.floor(at + d * 17).Position + Vector3.yAxis, d), 3, { color = tint(rgb(200, 226, 255), rgb(150, 194, 240)), size = {0, 3, 1, 12}, life = {0.8, 1.7}, speed = {16, 40}, spread = {18, 10}, drag = 2, light = 0.8, dir = Enum.NormalId.Front })
	end
	for i = 1, 7 do
		local a = i / 7 * 6.28 + rng:NextNumber(0, 0.6)
		local p = at + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(10, 26)
		Vfx.chunks(Vfx.floor(p).Position, { n = 4, color = { rgb(176, 224, 255), rgb(214, 242, 255), rgb(140, 200, 246) }, size = {0.4, 1.5}, speed = {3, 12}, up = {12, 30}, mat = Enum.Material.Glass, sharp = true, clear = 0.2 })
	end
end

---------------------------------------------------------------- падающее с неба: хвосты и круги на земле (сами камни двигает SkyService)
local TAIL: {[string]: {tex: string?, smoke: Color3, light: Color3?, mark: Color3}} = {
	Rockfall = { smoke = rgb(226, 234, 248), mark = rgb(255, 140, 50) },
	Meteors = { tex = "magic", smoke = rgb(104, 88, 140), light = rgb(190, 110, 255), mark = rgb(150, 60, 255) },
	Eruption = { tex = "fire", smoke = rgb(74, 62, 62), light = rgb(255, 120, 40), mark = rgb(255, 80, 20) },
}
local function tail(m: Model, kind: string)
	local L = TAIL[kind]
	local core = m:FindFirstChildWhichIsA("BasePart", true)
	if not L or not core then return end
	local s = (m:GetAttribute("FallSize") :: number?) or 6
	local a = Instance.new("Attachment"); a.Parent = core
	local list = { Vfx.emitter(a, { color = tint(L.smoke), size = {0, s * 0.6, 1, s * 1.8}, life = {0.9, 1.7}, speed = {1, 5}, rate = if L.tex then 26 else 18, light = 0.9, z = -1 }) }
	if L.tex then table.insert(list, Vfx.emitter(a, { tex = L.tex, size = {0, s * 1.3, 1, s * 0.7}, life = {0.3, 0.6}, speed = {1, 6}, rate = 48, glow = 0.2, light = 0, bright = 1.35, spin = 70, z = 1 })) end
	if L.light then
		local l = Instance.new("PointLight"); l.Color = L.light; l.Range = 52; l.Brightness = 4; l.Parent = core
		task.delay(E[kind].Fall * 0.35, function() if core:IsDescendantOf(workspace) then Sfx.play("FireBy", core.Position, 0.9, rng:NextNumber(0.85, 1.1), 420) end end)
	end
	-- камень после падения остаётся на дороге: хвост ему больше не нужен
	task.delay(E[kind].Fall, function() for _, e in list do e.Enabled = false end end)
end
local function ring(sh: BasePart, kind: string)
	local L = TAIL[kind]
	local at, r = sh:GetAttribute("At") :: Vector3?, sh:GetAttribute("R") :: number?
	if not L or not at or not r then return end
	local lands = (sh:GetAttribute("Lands") :: number?) or 0
	local m = Vfx.mark(L.mark)
	while sh.Parent do
		m:set(at, r, math.clamp(1 - (lands - workspace:GetServerTimeNow()) / E[kind].Fall, 0, 1))
		RunService.PreRender:Wait()
	end
	m:done()
end
task.spawn(function()
	local sky = workspace:WaitForChild("SkyFall", 60)
	if not sky then return end
	local function on(c: Instance)
		task.wait() -- атрибуты приходят вместе с деталью, но на кадр позже
		local fall, mark = c:GetAttribute("Fall"), c:GetAttribute("Mark")
		if type(fall) == "string" and c:IsA("Model") then tail(c, fall) elseif type(mark) == "string" and c:IsA("BasePart") then ring(c, mark) end
	end
	sky.ChildAdded:Connect(on)
end)

---------------------------------------------------------------- сигналы сервера
Fx.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any, d: any)
	if what == "impact" then Vfx.impact(a, b, c)
	elseif what == "spot" then spot(a, b, c)
	elseif what == "strike" then strike(a, b, c)
	elseif what == "rift" then rift(b, c, d)
	elseif what == "chill" then chill(a)
	elseif what == "freeze" then freeze(a) end
end)

---------------------------------------------------------------- каждый кадр: гул земли, лавина, дальние зарницы
local ground = Sfx.bed("Rumble")
local groundV, nextSky = 0, 0
local function onEvent()
	event = (info:GetAttribute("Event") :: string?) or ""
	since, nextSky = 0, 0.6
	if event == "Thunder" then Sfx.warm({"Thunder", "ThunderFar", "Zap", "Arc"}) elseif event == "Quake" then Sfx.warm({"Quake", "Crack", "Slide", "Pebbles"}); Sfx.play("Quake", nil, 0.8, 0.8)
	elseif event == "DeepFreeze" then Sfx.warm({"Freeze", "IceBreak", "IceCrack", "IceGroan"}) elseif event == "Eruption" then Sfx.play("Quake", nil, 0.9, 0.75); Vfx.shake(0.9) end
end
info:GetAttributeChangedSignal("Event"):Connect(onEvent)
onEvent()
RunService.PreRender:Connect(function(dt)
	since += dt
	airStep(dt); frostStep(dt)
	local want, shake = 0, 0
	if event == "Quake" then
		-- толчки волнами: то сильнее, то слабее
		local w = 0.55 + 0.45 * math.noise(since * 0.6, 2) * 2
		want, shake = 0.8 * w, 0.75 * w
	elseif event == "Eruption" then want, shake = 0.4, 0.16
	elseif event == "AvalancheWarn" then want, shake = 0.5, 0.35
	elseif event == "Avalanche" then
		local k = math.clamp(1 - (((info:GetAttribute("AvalancheGap") :: number?) or 200) - 20) / 180, 0, 1)
		want, shake = 0.45 + 0.75 * k, 0.12 + 1.1 * k * k
	end
	groundV += (want - groundV) * math.min(1, dt * 2)
	ground:set(groundV, if event == "Avalanche" then 1.1 else 0.95)
	Vfx.tremble("Ground", shake)
	if since > nextSky then
		if event == "Thunder" then
			-- зарница за горами: сначала свет, потом далёкий раскат
			nextSky = since + rng:NextNumber(2.5, 6)
			Vfx.flash(rng:NextNumber(0.05, 0.12) * Shelter.felt(0.1), rgb(190, 210, 255), 0.25)
			task.delay(rng:NextNumber(0.8, 1.8), function() Sfx.play("ThunderFar", nil, 0.45, rng:NextNumber(0.8, 1)) end)
		elseif event == "ThinIce" then nextSky = since + rng:NextNumber(3, 6); Sfx.play("IceGroan", nil, 0.7, rng:NextNumber(0.8, 1.1))
		else nextSky = since + 1 end
	end
end)
