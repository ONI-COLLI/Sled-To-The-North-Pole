--!strict
-- Замёрзший игрок (атрибут Frozen на персонаже, его ставит WarmthService): вокруг тела нарастает ледяная глыба с осколками,
-- снежной шапкой и холодным паром. Пока товарищ греет (ThawAt), лёд тает и трескается, отогрели — разлетается.
-- Сам замёрзший видит иней по экрану, цвета бледнеют; поза застывает.
-- Глыба (Block), её сердцевина (Core) и осколок (Shard) лежат в ReplicatedStorage.FreezeParts. Всё только на экране игрока: столкновений и физики нет.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local kit = ReplicatedStorage:WaitForChild("FreezeParts")
local blockSrc, coreSrc, shardSrc = kit:WaitForChild("Block") :: BasePart, kit:WaitForChild("Core") :: BasePart, kit:WaitForChild("Shard") :: BasePart
local player = Players.LocalPlayer
local rgb = Color3.fromRGB

local ICE, PALE, DEEP = rgb(150, 212, 248), rgb(205, 238, 255), rgb(96, 170, 226)
local RIM, GOLD = rgb(228, 247, 255), rgb(255, 176, 0) -- контур: обычный и когда друг под прицелом (цвет как в Shared/Outline)
local GROW = 0.6 -- за сколько вырастает глыба
local THAW = Config.Warmth.ThawTime

type Item = { p: BasePart, rel: CFrame, size: Vector3, at: number, clear: number }
type Ice = { root: BasePart, foot: number, items: {Item}, box: Model, host: BasePart, mist: ParticleEmitter, glint: ParticleEmitter, drip: ParticleEmitter, warm: ParticleEmitter,
	light: PointLight, line: Highlight, seated: boolean, t0: number, melt: number, step: number, drawn: number, hid: boolean }
local all: {[Model]: Ice} = {}

local function piece(src: BasePart, size: Vector3, mat: Enum.Material, color: Color3, clear: number, box: Instance): BasePart
	local p = src:Clone()
	p.Size = size; p.Material = mat; p.Color = color; p.Transparency = clear
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = box
	return p
end

local function build(char: Model, root: BasePart, quick: boolean): Ice
	local hum = char:FindFirstChildOfClass("Humanoid")
	local seated = hum ~= nil and hum.SeatPart ~= nil
	local rng = Random.new()
	-- сидящий ниже, но ноги вытянуты вперёд; глыба не шире сиденья, чтобы не лезть на соседа
	local size = if seated then Vector3.new(4.8, 5.9, 5.2) else Vector3.new(5.4, 7, 4.7)
	local foot = if seated then -2.3 else -3.1
	local z = if seated then -0.7 else 0
	local folder = Instance.new("Model"); folder.Name = "FreezeIce"; folder.Parent = Vfx.box
	local items: {Item} = {}
	local function add(p: BasePart, rel: CFrame, at: number) table.insert(items, { p = p, rel = rel, size = p.Size, at = at, clear = p.Transparency }) end
	local mid = CFrame.new(0, foot + size.Y / 2, z)
	-- два слоя: снаружи глыба с рисованными жилами, внутри синяя глубина
	local shell = piece(blockSrc, size, Enum.Material.Glass, ICE:Lerp(PALE, 0.6), 0.58, folder); shell.Reflectance = 0.05
	add(shell, mid, 0)
	add(piece(coreSrc, size * 0.94, Enum.Material.Glass, DEEP, 0.8, folder), mid, 0)
	-- осколки растут из-под ног в стороны
	local n = 8
	for i = 1, n do
		local a = (i + rng:NextNumber(-0.25, 0.25)) / n * math.pi * 2
		local h = rng:NextNumber(1.3, 2.9)
		local w = h * rng:NextNumber(0.34, 0.46)
		local p = piece(shardSrc, Vector3.new(w, h, w * 0.9), Enum.Material.Glass, ICE:Lerp(PALE, rng:NextNumber()), 0.28, folder)
		local lean = rng:NextNumber(0.35, 0.75)
		add(p, CFrame.new(math.cos(a) * size.X * 0.46, foot + 0.1, z + math.sin(a) * size.Z * 0.46) * CFrame.Angles(math.sin(a) * lean, 0, -math.cos(a) * lean) * CFrame.new(0, h * 0.32, 0)
			* CFrame.Angles(0, rng:NextNumber(0, 6), 0), 0.12 + i * 0.035)
	end
	-- и несколько мелких наверху
	for i = 1, 4 do
		local a = (i + rng:NextNumber(-0.3, 0.3)) / 4 * math.pi * 2
		local h = rng:NextNumber(0.8, 1.5)
		local p = piece(shardSrc, Vector3.new(h * 0.42, h, h * 0.4), Enum.Material.Glass, PALE, 0.25, folder)
		add(p, CFrame.new(math.cos(a) * size.X * 0.3, foot + size.Y * 0.88, z + math.sin(a) * size.Z * 0.3) * CFrame.Angles(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5) * CFrame.new(0, h * 0.3, 0), 0.32 + i * 0.04)
	end
	-- снежная шапка и сугробы у ног
	local clumps = ReplicatedStorage:FindFirstChild("AvalancheParts")
	local snow = clumps and clumps:FindFirstChild("SnowClumpM")
	local src = snow and snow:FindFirstChildWhichIsA("BasePart", true)
	if src then
		local heaps: {{size: Vector3, cf: CFrame}} = {
			{ size = Vector3.new(size.X * 0.86, 0.75, size.Z * 0.84), cf = CFrame.new(0.05, foot + size.Y * 0.985, z) },
			{ size = Vector3.new(2.4, 0.9, 1.8), cf = CFrame.new(-size.X * 0.4, foot + 0.25, z + size.Z * 0.36) },
			{ size = Vector3.new(1.9, 0.7, 2.2), cf = CFrame.new(size.X * 0.42, foot + 0.2, z - size.Z * 0.3) },
		}
		for i, s in heaps do add(piece(src, s.size, Enum.Material.Snow, rgb(244, 249, 255), 0, folder), s.cf, 0.35 + i * 0.05) end
	end
	local host = Vfx.ghost(Vector3.new(size.X * 0.8, size.Y * 0.7, size.Z * 0.8), folder)
	local mist = Vfx.emitter(host, { tex = "soft", color = Vfx.tint(rgb(226, 243, 255)), size = {0, 1.2, 1, 3.4}, alpha = {0, 1, 0.25, 0.8, 1, 1}, life = {1.6, 2.6}, speed = {0.2, 0.9}, accel = Vector3.new(0, -1.1, 0), rate = 7, light = 0.8 })
	local glint = Vfx.emitter(host, { tex = "star", color = Vfx.tint(rgb(210, 240, 255)), size = {0, 0, 0.5, 0.42, 1, 0}, alpha = {0, 0.1, 1, 0.3}, life = {0.7, 1.3}, speed = {0.1, 0.5}, glow = 0.9, rate = 5, z = 1.2 })
	local drip = Vfx.emitter(host, { tex = "orb", color = Vfx.tint(rgb(170, 222, 255)), size = {0, 0.16, 1, 0.1}, alpha = {0, 0.15, 1, 0.4}, life = {0.5, 0.8}, speed = {0, 0.6}, accel = Vector3.new(0, -26, 0), glow = 0.2, rate = 0, z = 1 })
	local warm = Vfx.emitter(host, { tex = "orb", color = Vfx.tint(rgb(255, 205, 120), rgb(255, 130, 50)), size = {0, 0, 0.3, 0.5, 1, 0}, alpha = {0, 0.2, 1, 0.8}, life = {0.8, 1.4}, speed = {0.4, 1.4}, accel = Vector3.new(0, 3.5, 0), glow = 1, rate = 0, z = 1.4 })
	for _, e in { mist, glint, drip, warm } do e.Shape = Enum.ParticleEmitterShape.Box end
	local light = Instance.new("PointLight"); light.Color = rgb(140, 210, 255); light.Range = 10; light.Brightness = 0; light.Parent = host
	-- контур глыбы; издалека он виден сквозь всё, чтобы друга было легко найти
	local line = Instance.new("Highlight"); line.Name = "FreezeLine"; line.FillTransparency = 1; line.OutlineColor = RIM
	line.Adornee = shell; line.Parent = folder
	return { root = root, foot = foot, items = items, box = folder, host = host, mist = mist, glint = glint, drip = drip, warm = warm, light = light, line = line,
		seated = seated, t0 = if quick then -99 else os.clock(), melt = 0, step = 0, drawn = -1, hid = false }
end

---------------------------------------------------------------- свой экран
local gui = Instance.new("ScreenGui"); gui.Name = "FreezeOver"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = -3; gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local rime = Instance.new("ImageLabel"); rime.AnchorPoint = Vector2.new(0.5, 0.5); rime.Position = UDim2.fromScale(0.5, 0.5); rime.Size = UDim2.fromScale(1.1, 1.1); rime.BackgroundTransparency = 1
rime.Image = Vfx.TEX.frost; rime.ImageColor3 = rgb(235, 248, 255); rime.ImageTransparency = 1; rime.Rotation = 180; rime:SetAttribute("NoSkin", true); rime.Parent = gui
local tint = Instance.new("ColorCorrectionEffect"); tint.Name = "FreezeTint"; tint.Enabled = false; tint.Parent = Lighting
local over = 0
local function screen(dt: number, mine: Ice?)
	local want = if mine then 1 - 0.75 * mine.melt else 0
	over += (want - over) * math.min(1, dt * (if want > over then 5 else 3))
	if over < 0.01 then
		if gui.Enabled then gui.Enabled = false; tint.Enabled = false end
		return
	end
	gui.Enabled = true; tint.Enabled = true
	local beat = 0.5 + 0.5 * math.sin(os.clock() * 1.7)
	rime.ImageTransparency = 1 - over * (0.62 + 0.1 * beat)
	rime.Size = UDim2.fromScale(1.4 - 0.34 * over, 1.4 - 0.34 * over)
	tint.Saturation = -0.5 * over; tint.Contrast = 0.06 * over
	tint.TintColor = Color3.new(1, 1, 1):Lerp(rgb(186, 220, 255), over)
end

---------------------------------------------------------------- своя поза застывает
local posed: RBXScriptConnection? = nil
local function stiff(char: Model, on: boolean)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if posed then posed:Disconnect(); posed = nil elseif not on then return end
	if not hum then return end
	hum.AutoRotate = not on -- иначе глыба вертелась бы вслед за камерой
	if not animator then return end
	for _, t in animator:GetPlayingAnimationTracks() do t:AdjustSpeed(if on then 0 else 1) end
	if on then posed = animator.AnimationPlayed:Connect(function(t) t:AdjustSpeed(0) end) end
end

---------------------------------------------------------------- замёрз и оттаял
local function drop(char: Model)
	local ice = all[char]
	if not ice then return end
	all[char] = nil
	ice.box:Destroy()
end
local function freeze(char: Model, quick: boolean)
	local root = char:FindFirstChild("HumanoidRootPart")
	if all[char] or not root or not root:IsA("BasePart") then return end
	all[char] = build(char, root, quick)
	local mine = char == player.Character
	if mine then stiff(char, true) end
	if quick then return end
	local pos = root.Position
	Sfx.play("Freeze", pos, if mine then 1 else 0.8, 1, 90)
	task.delay(0.18, function() Sfx.play("IceCrack", pos, 0.8, 1.1, 90) end)
	if mine then Vfx.flash(0.28, rgb(170, 220, 255), 0.7); Vfx.shake(0.4) end
	Vfx.burst(pos, 16, { tex = "snow", color = Vfx.tint(rgb(225, 244, 255)), size = {0, 0.5, 1, 0.1}, alpha = {0, 0, 1, 1}, life = {0.7, 1.3}, speed = {6, 14}, drag = 3, accel = Vector3.new(0, -5, 0), glow = 0.4 })
	Vfx.burst(pos - Vector3.yAxis * 2, 8, { tex = "soft", color = Vfx.tint(rgb(230, 244, 255)), size = {0, 1.5, 1, 5}, alpha = {0, 0.6, 1, 1}, life = {0.8, 1.3}, speed = {5, 10}, drag = 3 })
end
local function thaw(char: Model)
	local ice = all[char]
	if char == player.Character then stiff(char, false) end
	if not ice then return end
	local root = ice.root
	local pos = root.Position
	drop(char)
	if not root:IsDescendantOf(workspace) then return end
	local floor = pos + Vector3.yAxis * ice.foot
	Sfx.play("IceBreak", pos, 1, 1.05, 110)
	Vfx.chunks(floor, { n = 14, color = { ICE, PALE, DEEP }, size = {0.4, 1}, speed = {5, 15}, up = {12, 27}, life = {1, 1.8}, mat = Enum.Material.Glass, sharp = true, clear = 0.35 })
	Vfx.chunks(pos, { n = 10, color = { ICE, PALE }, size = {0.25, 0.6}, speed = {6, 17}, up = {4, 14}, life = {0.7, 1.2}, mat = Enum.Material.Ice, sharp = true, clear = 0.2 })
	Vfx.burst(pos, 22, { tex = "snow", color = Vfx.tint(rgb(225, 244, 255)), size = {0, 0.45, 1, 0.1}, alpha = {0, 0, 1, 1}, life = {0.8, 1.5}, speed = {8, 20}, drag = 3, accel = Vector3.new(0, -9, 0), glow = 0.4 })
	Vfx.burst(pos, 9, { tex = "soft", color = Vfx.tint(rgb(235, 246, 255)), size = {0, 2, 1, 6}, alpha = {0, 0.55, 1, 1}, life = {0.7, 1.2}, speed = {4, 9}, drag = 3 })
	Vfx.burst(pos, 10, { tex = "orb", color = Vfx.tint(rgb(255, 210, 130), rgb(255, 140, 60)), size = {0, 0.5, 1, 0}, alpha = {0, 0.1, 1, 0.8}, life = {0.7, 1.2}, speed = {4, 9}, drag = 2, accel = Vector3.new(0, 4, 0), glow = 1 })
	Vfx.light(pos, rgb(255, 180, 100), 16, 1.6, 0.6)
	if char == player.Character then Vfx.shake(0.45) end
end

---------------------------------------------------------------- каждый кадр
RunService.PreRender:Connect(function(dt)
	local now, cam = os.clock(), workspace.CurrentCamera.CFrame.Position
	local parts, cfs = {}, {}
	local mine: Ice? = nil
	for char, ice in all do
		local root = ice.root
		if not root:IsDescendantOf(workspace) then drop(char) continue end
		local own = char == player.Character
		if own then mine = ice end
		-- тает, пока греют; отпустили — снова схватывается
		local since = char:GetAttribute("ThawAt") :: number?
		if since then ice.melt = math.max(math.clamp((workspace:GetServerTimeNow() - since) / THAW, 0, 1), ice.melt - dt)
		else ice.melt = math.max(0, ice.melt - dt * 0.8) end
		local stage = math.floor(ice.melt * 4)
		if stage > ice.step and stage < 4 then
			Sfx.play("IceCrack", root.Position, 0.5 + stage * 0.1, 0.95 + stage * 0.12, 70)
			Vfx.chunks(root.Position, { n = 3 + stage, color = { ICE, PALE }, size = {0.2, 0.45}, speed = {3, 8}, up = {3, 9}, life = {0.6, 1}, mat = Enum.Material.Ice, sharp = true, clear = 0.2 })
		end
		ice.step = stage
		-- от первого лица лёд стоял бы перед глазами: своё — только на экране
		local dist = (cam - root.Position).Magnitude
		local hide = own and dist < 4
		if hide ~= ice.hid then
			ice.hid = hide
			for _, i in ice.items do i.p.LocalTransparencyModifier = if hide then 1 else 0 end
			for _, e in { ice.mist, ice.glint, ice.drip, ice.warm } do e.Enabled = not hide end
		end
		local aimed = player:GetAttribute("AidTarget") == char.Name -- кого греет E, выбирает Interact
		ice.line.Enabled = not hide
		ice.line.OutlineColor = if aimed then GOLD else RIM
		ice.line.OutlineTransparency = if aimed then 0 else 0.45
		ice.line.DepthMode = if aimed or dist > 45 then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
		ice.drip.Rate = ice.melt * 26; ice.warm.Rate = if since then 16 else 0
		ice.light.Brightness = 0.9 + ice.melt; ice.light.Color = rgb(140, 210, 255):Lerp(rgb(255, 170, 90), ice.melt)
		local age = now - ice.t0
		local key = if age < GROW + 0.6 then now else ice.melt
		local resize = key ~= ice.drawn
		ice.drawn = key
		local shake = if ice.melt > 0.55 then (ice.melt - 0.55) * 0.12 else 0
		local base = root.CFrame * CFrame.new(math.noise(now * 22, 1) * shake, 0, math.noise(now * 22, 7) * shake)
		for _, i in ice.items do
			local t = math.clamp((age - i.at) / GROW, 0, 1) - 1
			local k = math.max(0.03, 1 + 2.4 * t * t * t + 1.4 * t * t) -- вырастает с лёгким перелётом
			if resize then
				i.p.Size = i.size * (k * (1 - 0.1 * ice.melt))
				i.p.Transparency = i.clear + (0.92 - i.clear) * 0.55 * ice.melt
			end
			-- растёт от земли: пока не дорос, стоит ниже
			table.insert(parts, i.p)
			table.insert(cfs, base * CFrame.new(0, (i.rel.Y - ice.foot) * (k - 1), 0) * i.rel)
		end
		table.insert(parts, ice.host); table.insert(cfs, base * CFrame.new(0, 0.2, 0))
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	screen(dt, mine)
end)

---------------------------------------------------------------- за кем следить
local function watch(char: Model)
	char:WaitForChild("HumanoidRootPart", 10)
	char:GetAttributeChangedSignal("Frozen"):Connect(function()
		if char:GetAttribute("Frozen") == true then freeze(char, false) else thaw(char) end
	end)
	if char:GetAttribute("Frozen") == true then freeze(char, true) end
end
local function join(p: Player)
	p.CharacterAdded:Connect(watch)
	if p.Character then task.spawn(watch, p.Character) end
end
-- отстал так далеко, что персонаж выгрузился, а потом вернулся; или вылетел с сиденья и теперь стоит: лёд строится заново
task.spawn(function()
	while task.wait(0.3) do
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if not c or not r or not r:IsDescendantOf(workspace) or c:GetAttribute("Frozen") ~= true then continue end
			local ice, hum = all[c], c:FindFirstChildOfClass("Humanoid")
			if ice and hum and not c:GetAttribute("Ragdolled") and (hum.SeatPart ~= nil) ~= ice.seated then
				local melt = ice.melt
				drop(c); freeze(c, true)
				if all[c] then all[c].melt = melt end
			elseif not ice then freeze(c, true) end
		end
	end
end)
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) end
