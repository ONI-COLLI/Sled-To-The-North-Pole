--!strict
-- Новый год у игрока: ворота-часы на дороге, удар курантов, толчок саням (его даёт водитель — сани в его руках), салют и «2027» в небе.
-- Рядом с некоторыми воротами висят узкие золотые (вторая дорога), внутри других крутится стрелка, у обочины — колокольчики на столбах для попутчиков.
-- В праздничные дни салют бывает и в лобби, а над площадками групп написано, сколько колокольчиков собрано и где их потратить.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Bells = require(Shared:WaitForChild("Bells"))
local Fireworks = require(Shared:WaitForChild("Fireworks"))
local Season = require(Shared:WaitForChild("Season"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("NewYearFx") :: RemoteEvent
local info = ReplicatedStorage:WaitForChild("RunInfo")
local player = Players.LocalPlayer
local M, NY = Config.Events.Midnight, Config.NewYear
local rgb = Color3.fromRGB
local rng = Random.new()
local GOLD, WARM, PALE = rgb(255, 196, 84), rgb(255, 236, 180), rgb(150, 170, 220)
local bloom, rocket = Fireworks.bloom, Fireworks.rocket

---------------------------------------------------------------- салют

-- «2027» из звёзд: сетка 3×5 на цифру
local DIGITS: {[string]: {string}} = { ["2"] = {"111", "001", "111", "100", "111"}, ["0"] = {"111", "101", "101", "101", "111"}, ["7"] = {"111", "001", "010", "010", "010"} }
local function year(at: Vector3, face: Vector3, cell: number)
	-- огни-шары: загораются цифра за цифрой, держатся, потом осыпаются. Смотрит на едущих: первая цифра слева от них
	local cf = CFrame.lookAlong(at, face)
	local list: {{p: Part, at: Vector3, delay: number, fall: number}} = {}
	for i, ch in { "2", "0", "2", "7" } do
		for row, line in DIGITS[ch] do
			for col = 1, 3 do
				if line:sub(col, col) ~= "1" then continue end
				local p = Vfx.ghost(Vector3.one * 0.1, Vfx.box); p.Shape = Enum.PartType.Ball; p.Material = Enum.Material.Neon; p.Transparency = 0
				p.Color = GOLD:Lerp(WARM, rng:NextNumber()); p.CastShadow = false
				local v = Vector3.new(-((i - 2.5) * 4 + col - 2), 3 - row, 0) * cell
				p.CFrame = cf * CFrame.new(v)
				table.insert(list, { p = p, at = cf * v, delay = (i - 1) * 0.22 + rng:NextNumber(0, 0.25), fall = rng:NextNumber(0, 0.8) })
			end
		end
		task.delay((i - 1) * 0.22, function()
			local mid = cf * (Vector3.new(-(i - 2.5) * 4, 0, 0) * cell)
			bloom(mid, cell * 4, GOLD, 1)
			Sfx.play("Blast", mid, 0.22, 1.5 + i * 0.08, 1200)
		end)
	end
	task.spawn(function()
		local t, hold = 0, 5.5
		while t < hold + 2.4 do
			t += RunService.Heartbeat:Wait()
			for n, x in list do
				local k = math.clamp((t - x.delay) / 0.25, 0, 1)
				local out = math.clamp((t - hold - x.fall) / 1.5, 0, 1)
				local pulse = 1 + 0.14 * math.sin(t * 7 + n * 1.7)
				x.p.Size = Vector3.one * math.max(0.05, cell * 0.62 * k * pulse * (1 - out))
				x.p.Position = x.at - Vector3.yAxis * cell * 5 * out * out
			end
		end
		for _, x in list do x.p:Destroy() end
	end)
end
local function show(hits: number, total: number)
	local cam = workspace.CurrentCamera
	local t0 = os.clock()
	local long = 5 + 9 * hits / math.max(1, total)
	if hits >= total * 0.5 then
		task.delay(1.4, function()
			local look = (cam.CFrame.LookVector * Vector3.new(1, 0, 1))
			look = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
			year(cam.CFrame.Position + look * 270 + Vector3.yAxis * 88, -look, 9)
		end)
	end
	while os.clock() - t0 < long do
		local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
		local side = look:Cross(Vector3.yAxis)
		for _ = 1, rng:NextInteger(1, 3) do
			local x = rng:NextNumber(50, 190) * (if rng:NextNumber() < 0.5 then -1 else 1)
			rocket(cam.CFrame.Position + look * rng:NextNumber(150, 300) + side * x - Vector3.yAxis * 12, rng:NextNumber(80, 150), rng:NextNumber(42, 72), 0.32)
		end
		task.wait(rng:NextNumber(0.3, 0.7))
	end
end

---------------------------------------------------------------- ворота-часы
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }
type Gate = { i: number, r: number, cf: CFrame, base: CFrame, amp: number, gold: boolean, sweep: {{b: Beam, a: number}}, box: Part, beams: {{b: Beam, k: number}}, pips: {BasePart}, text: TextLabel, sparks: ParticleEmitter, state: string, t: number, tint: Color3? }
local gates: {[number]: Gate} = {}
local side: {[number]: Gate} = {} -- узкие золотые ворота рядом с обычными, номер тот же
local spots: {{cf: CFrame, amp: number, hand: number, alt: CFrame?, done: boolean}} = {}
local ringR, sway, spin = M.R, M.Sway, M.Spin -- с каждой полночью свои, присылает сервер
local nextOne = 1
local combo = 0
local function arc(box: Part, r: number, width: number, bright: number, clear: number): {Beam}
	local hooks: {Attachment} = {}
	-- круг из двенадцати дуг: ось X крепления — касательная. Дуги короткие, поэтому повёрнутые к камере ленты не рвутся на стыках
	local ARCS = 12
	for q = 0, ARCS - 1 do
		local a = q * math.pi * 2 / ARCS
		local at = Instance.new("Attachment"); at.Parent = box
		at.CFrame = CFrame.fromMatrix(Vector3.new(math.cos(a) * r, math.sin(a) * r, 0), Vector3.new(-math.sin(a), math.cos(a), 0), Vector3.zAxis)
		hooks[q + 1] = at
	end
	local out: {Beam} = {}
	local bow = r * 4 / 3 * math.tan(math.pi / 2 / ARCS)
	for q = 1, ARCS do
		local b = Instance.new("Beam"); b.Attachment0 = hooks[q]; b.Attachment1 = hooks[q % ARCS + 1]; b.CurveSize0 = bow; b.CurveSize1 = bow
		b.Segments = 5; b.FaceCamera = true; b.Width0 = width; b.Width1 = width; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = bright; b.Color = ColorSequence.new(GOLD); b.Transparency = NumberSequence.new(clear)
		b.Parent = box
		out[q] = b
	end
	return out
end
local function hand(box: Part, angle: number, len: number, width: number): Beam
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = box; a1.Parent = box
	local d = Vector3.new(math.sin(angle), math.cos(angle), 0)
	a1.Position = d * len
	local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.FaceCamera = true; b.Segments = 1; b.Width0 = width; b.Width1 = width * 0.35
	b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 2; b.Color = ColorSequence.new(WARM); b.Transparency = NumberSequence.new(0.35); b.Parent = box
	return b
end
local HOT = rgb(255, 96, 64)
local function build(i: number, spot: any, gold: boolean): Gate
	local cf: CFrame = if gold then spot.alt else spot.cf
	local R = if gold then M.GoldR else ringR
	local box = Vfx.ghost(Vector3.one, workspace.CurrentCamera); box.Name = "ClockRing"
	-- местная ось X смотрит вправо для едущего: перёд ворот — по ходу
	box.CFrame = cf
	local beams: {{b: Beam, k: number}} = {}
	for _, b in arc(box, R, 0.55, 3, 0) do table.insert(beams, { b = b, k = 1 }) end
	for _, b in arc(box, R, 1.25, 1.6, 0.6) do table.insert(beams, { b = b, k = 1 }) end
	if not gold then for _, b in arc(box, R * 0.8, 0.16, 2, 0.3) do table.insert(beams, { b = b, k = 0.7 }) end end
	local hour = (12 - #spots + i) -- последние ворота всегда показывают полночь
	local sweep: {{b: Beam, a: number}} = {}
	if not gold and spot.hand > 0 then
		-- крутящаяся стрелка: толстая и красная, её надо пропустить мимо себя
		for n = 0, spot.hand - 1 do
			local b = hand(box, n * math.pi, R * 0.93, 1.9)
			b.Color = ColorSequence.new(HOT); b.Transparency = NumberSequence.new(0.05); b.Brightness = 4; b.Width1 = 0.9
			table.insert(sweep, { b = b, a = n * math.pi })
		end
	elseif not gold then
		table.insert(beams, { b = hand(box, hour / 12 * math.pi * 2, R * 0.45, 0.6), k = 0.6 })
		table.insert(beams, { b = hand(box, 0, R * 0.7, 0.42), k = 0.6 })
	end
	local pips: {BasePart} = {}
	for h = 1, 12 do
		local a = h / 12 * math.pi * 2
		local p = Vfx.ghost(Vector3.one * (if h % 3 == 0 then 0.95 else 0.55), box); p.Shape = Enum.PartType.Ball; p.Material = Enum.Material.Neon; p.Color = WARM; p.Transparency = 0
		p.CFrame = cf * CFrame.new(math.sin(a) * R * 0.9, math.cos(a) * R * 0.9, 0)
		pips[h] = p
	end
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromScale(7, 3.4); bb.StudsOffsetWorldSpace = Vector3.new(0, R + 2.6, 0); bb.LightInfluence = 0; bb.MaxDistance = 420; bb.Brightness = 1.6
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Ui.Font; t.TextScaled = true; t.TextColor3 = WARM; t.Text = if gold then "x" .. M.GoldBells else ROMAN[math.clamp(hour, 1, 12)]; t.Parent = bb
	bb.Parent = box
	local s = Vfx.emitter(box, { tex = "spark", color = Vfx.tint(WARM, GOLD), size = {0, 0, 0.3, 0.8, 1, 0}, alpha = {0, 0.1, 1, 1}, life = {0.8, 1.6}, speed = {0.5, 2}, accel = Vector3.new(0, -1.5, 0), rate = 0, glow = 1, bright = 2.5 })
	s.Shape = Enum.ParticleEmitterShape.Disc; s.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	return { i = i, r = R, cf = cf, base = cf, amp = if gold then 0 else spot.amp, gold = gold, sweep = sweep, box = box, beams = beams, pips = pips, text = t, sparks = s, state = "on", t = 0, tint = nil }
end
local function shape(g: Gate, scale: number, light: number, color: Color3)
	for _, x in g.beams do x.b.Brightness = 1.7 * x.k * light end
	for _, x in g.sweep do x.b.Brightness = 4 * math.min(1, light) end
	if g.tint ~= color then
		g.tint = color
		for _, x in g.beams do x.b.Color = ColorSequence.new(color) end
		for _, p in g.pips do p.Color = color:Lerp(Color3.new(1, 1, 1), 0.35) end
		g.text.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
	end
	g.text.TextTransparency = 1 - math.clamp(light, 0, 1)
	for h, p in g.pips do
		local a = h / 12 * math.pi * 2
		p.CFrame = g.cf * CFrame.new(math.sin(a) * g.r * 0.9 * scale, math.cos(a) * g.r * 0.9 * scale, 0)
		p.Transparency = 1 - math.clamp(light, 0, 1)
	end
end
-- звёзды: блестят над дорогой и связаны тонкой гирляндой — по ней видно свободный путь
local stars: {Vector3} = {}
local open: {boolean} = {}
local lights: {[number]: { p: Part, hook: Attachment, shine: (number) -> (), line: Beam? }} = {}
local function lightOf(i: number): any
	local p = Vfx.ghost(Vector3.one * 0.7, workspace.CurrentCamera); p.Name = "NewYearStar"; p.Shape = Enum.PartType.Ball; p.Material = Enum.Material.Neon; p.Transparency = 0; p.Color = rgb(255, 176, 40); p.Position = stars[i]
	local shine = Vfx.halo(p, 5, if i % 2 == 0 then rgb(255, 160, 40) else rgb(255, 200, 80), 260)
	local hook = Instance.new("Attachment"); hook.Parent = p
	return { p = p, hook = hook, shine = shine, line = nil }
end
local function dropStar(i: number)
	local s = lights[i]
	if s then s.p:Destroy(); lights[i] = nil end
end
local function stepStars(now: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for i, at in stars do
		local near = open[i] and (at - eye).Magnitude < 250
		if not near then dropStar(i) continue end
		local s = lights[i]
		if not s then s = lightOf(i); lights[i] = s end
		s.p.Position = at + Vector3.yAxis * 0.35 * math.sin(now * 2.6 + i * 0.7)
		-- волна света бежит вперёд по дороге
		s.shine(0.75 + 0.45 * math.sin(now * 5 - i * 0.6))
		local n = lights[i + 1]
		if n and not s.line and (stars[i + 1] - at).Magnitude < 34 then
			local b = Instance.new("Beam"); b.Attachment0 = s.hook; b.Attachment1 = n.hook; b.FaceCamera = true; b.Segments = 4; b.Width0 = 0.22; b.Width1 = 0.22; b.LightEmission = 1; b.LightInfluence = 0; b.Brightness = 1.5
			b.Color = ColorSequence.new(GOLD); b.Transparency = NumberSequence.new(0.55); b.Parent = s.p
			s.line = b
		elseif s.line and not n then s.line:Destroy(); s.line = nil end
	end
end
-- серия без промаха: за санями искрится хвост, над воротами всплывает счёт
local tail: ParticleEmitter? = nil
local function setTail(n: number)
	local s = workspace:FindFirstChild("Sled")
	local b = s and s:IsA("Model") and s.PrimaryPart
	if tail and (not tail.Parent or n < 2 or not b) then
		tail.Enabled = false
		local host = tail.Parent
		if host then Debris:AddItem(host, 2) end
		tail = nil
	end
	if n < 2 or not b then return end
	if not tail then
		local at = Instance.new("Attachment"); at.Name = "NewYearTail"; at.CFrame = CFrame.new(0, 0.6, b.Size.Z / 2); at.Parent = b
		tail = Vfx.emitter(at, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), GOLD, rgb(255, 120, 60)), size = {0, 1.1, 1, 0}, alpha = {0, 0, 1, 0.8}, life = {0.5, 1.2}, speed = {2, 8}, spread = {60, 60}, accel = Vector3.new(0, -5, 0), rate = 0, glow = 1, bright = 3 })
	end
	(tail :: ParticleEmitter).Rate = math.min(90, 14 + n * 9)
end
local function pop(at: Vector3, text: string, color: Color3)
	local p = Vfx.ghost(Vector3.one, workspace.CurrentCamera); p.Position = at
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromScale(16, 8); bb.LightInfluence = 0; bb.Brightness = 1; bb.Parent = p
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Ui.Font; t.TextScaled = true; t.TextColor3 = color; t.TextStrokeTransparency = 0.5; t.Text = text; t.Parent = bb
	local info2 = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local TS = game:GetService("TweenService")
	TS:Create(p, info2, { Position = at + Vector3.yAxis * 7 }):Play()
	TS:Create(t, info2, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(p, 1.2)
end
---------------------------------------------------------------- колокольчики на столбах
type Post = { cf: CFrame, done: boolean, box: Model?, bell: PVInstance?, shine: ((number, Vector3?) -> ())?, light: PointLight? }
local posts: {Post} = {}
local WOOD, BAND = rgb(112, 76, 52), rgb(206, 58, 62)
local function buildPost(q: Post)
	local box = Instance.new("Model"); box.Name = "BellPost"
	local function bar(size: Vector3, at: CFrame, color: Color3, mat: Enum.Material)
		local p = Vfx.ghost(size, box); p.Transparency = 0; p.Color = color; p.Material = mat; p.CastShadow = true; p.CFrame = q.cf * at
	end
	local top = M.PostBell.Y + 2.2
	bar(Vector3.new(0.7, top + 1.6, 0.7), CFrame.new(0, (top + 1.6) / 2 - 1, 0), WOOD, Enum.Material.Wood)
	bar(Vector3.new(0.5, 0.5, 4.6), CFrame.new(0, top, -1.7), WOOD, Enum.Material.Wood)
	bar(Vector3.new(0.4, 0.4, 2.6), CFrame.new(0, top - 0.95, -0.95) * CFrame.Angles(math.pi / 4, 0, 0), WOOD, Enum.Material.Wood)
	bar(Vector3.new(0.14, 0.6, 0.14), CFrame.new(0, top - 0.47, M.PostBell.Z), GOLD, Enum.Material.Metal) -- подвес
	for i = 0, 2 do bar(Vector3.new(0.8, 0.45, 0.8), CFrame.new(0, 1.8 + i * 2.6, 0), BAND, Enum.Material.SmoothPlastic) end
	bar(Vector3.new(1.3, 0.5, 1.3), CFrame.new(0, top + 0.75, 0), rgb(244, 248, 255), Enum.Material.Snow)
	local src = ReplicatedStorage:FindFirstChild("NewYearBell")
	local bell = src and src:Clone() :: any
	if bell then
		-- запасной колокол храма большой: ужимаем до трёх studs
		local size: Vector3 = if bell:IsA("Model") then bell:GetExtentsSize() else bell.Size
		local k = 3 / size.Y
		if bell:IsA("Model") then bell:ScaleTo(bell:GetScale() * k) else bell.Size = size * k end
		for _, d in (if bell:IsA("BasePart") then { bell } else bell:GetDescendants()) :: {any} do
			if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end
		end
		bell.Parent = box
		bell:PivotTo(q.cf * CFrame.new(M.PostBell))
		local mid: Vector3 = if bell:IsA("Model") then (bell:GetBoundingBox()).Position else bell.Position
		bell:PivotTo(bell:GetPivot() + ((q.cf * M.PostBell) - mid)) -- у моделей точка опоры разная: ставим по середине
		q.bell = bell
	end
	local glow = Vfx.ghost(Vector3.one, box); glow.CFrame = q.cf * CFrame.new(M.PostBell)
	local l = Instance.new("PointLight"); l.Color = GOLD; l.Range = 18; l.Brightness = 2.4; l.Parent = glow
	q.shine = Vfx.halo(glow, 9, GOLD, 280); q.light = l
	box.Parent = workspace.CurrentCamera
	q.box = box
end
local function stepPosts(now: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for i, q in posts do
		local near = (q.cf.Position - eye).Magnitude < 420
		if near and not q.box and not q.done then buildPost(q) elseif not near and q.box then q.box:Destroy(); q.box = nil end
		if q.box and q.shine then (q.shine :: any)(if q.done then 0 else 0.8 + 0.35 * math.sin(now * 5 + i)) end
	end
end
-- попали: колокол качается, искры, «+2.5 s»
local function strikePost(i: number, plus: number)
	local q = posts[i]
	if not q or q.done then return end
	q.done = true
	local at = q.cf * M.PostBell
	Sfx.play("Bell", at, 1.1, 1.25, 420)
	Bells.wave(at, 0.7, q.cf.Position)
	Bells.hit(q.bell, q.cf * CFrame.new(M.PostBell + Vector3.yAxis * 1.6) * CFrame.Angles(0, math.pi / 2, 0), 5, 4.2, 0.6)
	if q.light then (q.light :: PointLight).Brightness = 0 end
	pop(at + Vector3.yAxis * 2, ("+%.1f s"):format(plus), WARM)
end
local function clear()
	for _, g in gates do g.box:Destroy() end
	for _, g in side do g.box:Destroy() end
	for i in lights do dropStar(i) end
	for _, q in posts do if q.box then q.box:Destroy() end end
	table.clear(gates); table.clear(side); table.clear(spots); table.clear(stars); table.clear(open); table.clear(posts)
	combo = 0; setTail(0)
end
local lastTick = 0
RunService.PreRender:Connect(function(dt)
	if #spots == 0 then return end
	stepStars(os.clock())
	stepPosts(os.clock())
	-- видно ближайшие четыре: остальные появляются по мере езды
	for i = nextOne, math.min(#spots, nextOne + 3) do
		if not gates[i] then
			gates[i] = build(i, spots[i], false)
			if spots[i].alt then side[i] = build(i, spots[i], true) end
		end
	end
	-- последние секунды до полуночи тикают
	local rest = math.ceil(((info:GetAttribute("EventEnd") :: number?) or 0) - workspace:GetServerTimeNow())
	if rest ~= lastTick then
		lastTick = rest
		if rest >= 1 and rest <= 5 and nextOne <= #spots then Sfx.play("Clunk", nil, 0.28 + (5 - rest) * 0.07, if rest % 2 == 0 then 1.7 else 2) end
	end
	local now = os.clock()
	local clockT = workspace:GetServerTimeNow()
	for _, set in { gates, side } do for i, g in set do
		g.t += dt
		if g.amp > 0 and g.state == "on" then
			g.cf = g.base * CFrame.new(g.amp * math.sin(clockT * sway + i), 0, 0)
			g.box.CFrame = g.cf
		end
		for _, x in g.sweep do
			local a = clockT * spin + i + x.a;
			(x.b.Attachment1 :: Attachment).Position = Vector3.new(math.sin(a), math.cos(a), 0) * g.r * 0.93
		end
		if g.state == "on" then
			local first = i == nextOne
			local grow = math.min(1, g.t / 0.5)
			shape(g, 1, grow * (if first then 1.1 + 0.3 * math.sin(now * 6) elseif g.gold then 0.8 else 0.5),
				-- узкие золотые переливаются
				if g.gold then Color3.fromHSV(math.floor(now * 12) % 36 / 36, 0.6, 1) elseif first then GOLD else PALE)
			g.sparks.Rate = if first or g.gold then 30 else 0
		else
			local k = g.t / (if g.state == "hit" then 0.45 else 0.8)
			if k >= 1 then g.box:Destroy(); set[i] = nil continue end
			shape(g, if g.state == "hit" then 1 + k * 0.5 else 1, (1 - k) * (if g.state == "hit" then 2.2 else 0.5), if g.state == "hit" then WARM else PALE)
			g.sparks.Rate = 0
		end
	end end
end)

local function ownBase(): BasePart?
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local s = workspace:FindFirstChild("Sled")
	if not seat or not seat:IsA("VehicleSeat") or not s or not s:IsA("Model") or not seat:IsDescendantOf(s) then return nil end
	return s.PrimaryPart
end
-- всё, что накопилось за загрузку, не проигрываем: ждём ответа сервера с тем, что есть сейчас
local live = false
Fx.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any, d: any, e: any)
	if what == "sync" then
		live = true
		if not a then return end
		what = "rings"
	end
	if not live then return end
	if what == "rings" then
		clear()
		for i, g in a.gates do spots[i] = g end
		for i, at in a.stars do stars[i] = at; open[i] = a.open[i] end
		for i, q in a.posts do posts[i] = { cf = q.cf, done = q.done } end
		ringR, sway, spin = a.R, a.sway, a.spin
		nextOne = 1
		while spots[nextOne] and spots[nextOne].done do nextOne += 1 end -- пришли посреди ивента: пройденные ворота не показываем
		Sfx.play("BigBell", nil, 0.35, 0.8)
	elseif what == "star" then
		open[a] = false
		dropStar(a)
		local at = stars[a]
		if not at then return end
		-- ноты поднимаются восемь звёзд и начинают снова
		Sfx.play("Triangle", at, 0.28, 0.9 + (b % 8) * 0.07, 160)
		Vfx.burst(at, 9, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), GOLD), size = {0, 1, 1, 0}, alpha = {0, 0, 1, 0.7}, life = {0.3, 0.6}, speed = {8, 18}, drag = 2, glow = 1, bright = 3 })
	elseif what == "post" then
		strikePost(a, b)
	elseif what == "hit" or what == "miss" then
		-- hit: номер, сколько колокольчиков всего, золотые ли, серия, сколько секунд прибавилось; miss: номер, ударила ли стрелка
		nextOne = math.max(nextOne, a + 1)
		local gold = what == "hit" and c == true
		local g, twin = gates[a], side[a]
		if g then g.state = if gold then "miss" else what; g.t = 0 end
		if twin then twin.state = if gold then "hit" else "miss"; twin.t = 0 end
		if gold then g = twin end
		combo = if what == "miss" then 0 else d or 1
		setTail(combo)
		local spot = spots[a]
		if not spot then return end
		local R = if gold then M.GoldR else ringR
		local cf: CFrame = if g then g.cf elseif gold and spot.alt then spot.alt else spot.cf
		if what == "miss" then
			pop(cf * Vector3.new(0, 1, -70), if b then "the clock hand!" else ("-%d s"):format(M.MissTime), rgb(255, 128, 104))
			if b then Sfx.play("Clunk", cf.Position, 1, 0.7, 300); Vfx.shake(0.3, nil, nil) end
			return
		end
		pop(cf * Vector3.new(0, 1, -80), if gold then ("+%d"):format(M.GoldBells) else "+1", if gold then WARM else GOLD)
		-- из-за обочины взлетают ракеты: чем длиннее серия, тем больше
		for k = 1, math.min(5, 1 + math.floor(combo / 2)) + (if gold then 3 else 0) do
			local side = if k % 2 == 0 then 1 else -1
			task.delay((k - 1) * 0.16, rocket, cf * Vector3.new(side * rng:NextNumber(45, 95), -8, -rng:NextNumber(90, 190)), rng:NextNumber(60, 105), if gold then rng:NextNumber(40, 60) else rng:NextNumber(24, 38), 0.2)
		end
		-- удары курантов: чем дальше, тем выше; последний — большой колокол
		Sfx.play("Bell", cf.Position, 0.8, 0.8 + 0.045 * a, 420)
		if gold then for n = 1, 2 do task.delay(n * 0.13, Sfx.play, "Bell", cf.Position, 0.7, 1.1 + n * 0.2, 420) end end
		if a == #spots then Sfx.play("BigBell", nil, 0.6, 1) end
		Vfx.burst(cf, 46, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), WARM, GOLD), size = {0, 1.5, 1, 0}, alpha = {0, 0, 1, 0.6}, life = {0.5, 1.1}, speed = {16, 42}, drag = 2, accel = Vector3.new(0, -14, 0), glow = 1, bright = 3, inherit = 0 })
		Vfx.burst(cf, 1, { tex = "ring", color = Vfx.tint(WARM), size = {0, R * 1.6, 1, R * 3.4}, alpha = {0, 0.2, 1, 1}, life = {0.45, 0.45}, speed = {0, 0}, glow = 1, still = true })
		local sled = ownBase()
		if sled and not sled.Anchored and sled.AssemblyLinearVelocity.Magnitude < M.Top then sled:ApplyImpulse(sled.CFrame.LookVector * M.Push * (1 + math.min(combo - 1, 6) * 0.1 + (if gold then 0.5 else 0)) * sled.AssemblyMass) end
	elseif what == "end" then
		-- последние ворота успевают вспыхнуть; всё убирает RunInfo.Event ниже
		nextOne = #spots + 1
		for i in open do open[i] = false end
		task.delay(3, setTail, 0)
		for _, set in { gates, side } do for _, g in set do if g.state == "on" then g.state = "miss"; g.t = 0 end end end
		for _, q in posts do q.done = true; if q.light then q.light.Brightness = 0 end end
		if c then Sfx.play("BigBell", nil, 0.5, 0.62) end -- время вышло: один глухой удар
		if a > 0 then task.spawn(show, a, b) end
	end
end)

Fx:FireServer()

---------------------------------------------------------------- лобби
local label: BillboardGui? = nil
local function sign(center: Vector3)
	local host = label and label.Parent
	if host and host.Parent then return end
	local p = Vfx.ghost(Vector3.one, workspace.CurrentCamera); p.Name = "NewYearSign"; p.Position = center + Vector3.new(0, 35.5, -75) -- над площадками групп, сразу над звездой ёлки: при входе видно целиком
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromScale(36, 10); bb.LightInfluence = 0; bb.MaxDistance = 190
	local function line(y: number, h: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = UDim2.fromScale(0, y); t.Size = UDim2.fromScale(1, h); t.Font = Ui.Font; t.TextScaled = true; t.TextColor3 = color
		t.TextStrokeTransparency = 0.6; t.Parent = bb
		return t
	end
	line(0, 0.44, WARM).Text = "NEW YEAR GIFTS"
	local ends = line(0.45, 0.29, rgb(255, 226, 150))
	local count = line(0.76, 0.24, Color3.new(1, 1, 1))
	local function write()
		local n = (player:GetAttribute("Chimes") :: number?) or 0
		count.Text = if n == 0 then "Find gifts on the road, spend them in the shops" elseif n == 1 then "1 gift to spend in the shops" else ("%d gifts to spend in the shops"):format(n)
	end
	write()
	local conn = player:GetAttributeChangedSignal("Chimes"):Connect(write)
	p.Destroying:Connect(function() conn:Disconnect() end)
	bb.Parent = p
	label = bb
	task.spawn(function()
		while p.Parent do
			local left = Season.left()
			if left <= 0 then p:Destroy(); label = nil; return end -- праздник кончился
			ends.Text = "Ends in " .. Season.text(left)
			task.wait(1)
		end
	end)
end
task.spawn(function()
	while true do
		task.wait(1.5)
		local lobby = workspace:FindFirstChild("Lobby")
		local center = lobby and lobby:GetAttribute("Center")
		local here = player:GetAttribute("InLobby") == true and typeof(center) == "Vector3" and Season.newYear()
		if not here then
			local host = label and label.Parent
			if host then host:Destroy(); label = nil end
			continue
		end
		sign(center)
		-- залп за горами: редкий и тихий, чтобы не надоедал
		for _ = 1, rng:NextInteger(2, 4) do
			rocket(center + Vector3.new(rng:NextNumber(-90, 90), 0, -rng:NextNumber(170, 230)), rng:NextNumber(85, 130), rng:NextNumber(26, 42), 0.14)
			task.wait(rng:NextNumber(0.3, 0.9))
		end
		task.wait(rng:NextNumber(10, 18))
	end
end)
info:GetAttributeChangedSignal("Event"):Connect(function()
	-- событие оборвали: ворота убрать
	if info:GetAttribute("Event") ~= "Midnight" and #spots > 0 then task.delay(1, function() if info:GetAttribute("Event") ~= "Midnight" then clear() end end) end
end)
