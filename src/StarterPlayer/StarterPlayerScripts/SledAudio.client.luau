--!strict
-- Звук: ветер и скольжение по скорости саней, удары, костры, награды. Audio API (AudioPlayer + Wire).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local O = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).OffRoad
local player = Players.LocalPlayer

local SFX = {
	Wind   = "rbxassetid://5113213873", -- петля ветра
	Slide  = "rbxassetid://9114866812", -- коньки по льду: шорох полозьев
	Crash  = "rbxassetid://9119312103", -- удар в снег
	Fire   = "rbxassetid://84505057446001", -- треск костра
	Coin   = "rbxassetid://93529351909119", -- награда
	Stage  = "rbxassetid://1840076509", -- короткий джингл
	Howl   = "rbxassetid://9120789309", -- вой стаи
	Bite   = "rbxassetid://133566103090841", -- рык и укус
	Engine = "rbxassetid://9112787518", -- ровная работа мотора
	Horn   = "rbxassetid://9120287545", -- гудок саней (буксир)
	Wood    = "rbxassetid://9120916241", -- дерево о дерево: сиденье встало на место
	Metal   = "rbxassetid://9116693089", -- глухой удар металла: полоз или запчасть
	Ratchet = "rbxassetid://9118046636", -- трещотка ключа: деталь прикрутили
	RatchetLong = "rbxassetid://9118047781", -- длинная трещотка: сани собраны
	Latch   = "rbxassetid://9113004501", -- щелчок замка: деталь взяли в руки
	Snap    = "rbxassetid://9120801590", -- треск: деталь сломалась
	Clang   = "rbxassetid://9120270688", -- удар по железу: деталь сорвало
	Ignite  = "rbxassetid://9112912106", -- хлопок: поджиг ракеты (выстрел, пониже)
}

local folder = Instance.new("Folder"); folder.Name = "SledAudio"; folder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput"); output.Name = "Output2D"; output.Parent = folder

local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = parent
end

local function player2D(name: string, asset: string, volume: number, looping: boolean): AudioPlayer
	local a = Instance.new("AudioPlayer"); a.Name = name; a.Asset = asset; a.Volume = volume; a.Looping = looping
	a.Parent = folder
	wire(a, output, a)
	return a
end

-- одноразовый звук в точке мира
local function play3D(asset: string, pos: Vector3, volume: number, speed: number?)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.one; p.Position = pos; p.Parent = workspace
	local e = Instance.new("AudioEmitter"); e.Parent = p
	local a = Instance.new("AudioPlayer"); a.Asset = asset; a.Volume = volume; a.PlaybackSpeed = speed or 1; a.Parent = p
	wire(a, e, p)
	a:Play()
	task.delay(5, function() p:Destroy() end)
end

local wind = player2D("Wind", SFX.Wind, 0, true)
local slide = player2D("Slide", SFX.Slide, 0, true)
local coin = player2D("Coin", SFX.Coin, 0.5, false)
local stage = player2D("Stage", SFX.Stage, 0.7, false)
wind:Play(); slide:Play()

-- костры: 3D-звук у каждого (подгружаются по мере приближения)
local function setupFire(ember: Instance)
	if not ember:IsA("BasePart") or ember:FindFirstChild("FireAudio") then return end
	local e = Instance.new("AudioEmitter"); e.Name = "FireAudio"; e.Parent = ember
	local a = Instance.new("AudioPlayer"); a.Asset = SFX.Fire; a.Volume = 0.6; a.Looping = true; a.Parent = e
	wire(a, e, e)
	a:Play()
end
for _, f in CollectionService:GetTagged("Campfire") do setupFire(f) end
CollectionService:GetInstanceAddedSignal("Campfire"):Connect(setupFire)

Remotes.CrashHappened.OnClientEvent:Connect(function(pos: Vector3, impact: number)
	play3D(SFX.Crash, pos, math.clamp(impact / 60, 0.5, 1.5))
end)
Remotes.Notify.OnClientEvent:Connect(function(_text: string, kind: string?)
	if kind == "stage" then stage.TimePosition = 0; stage:Play()
	elseif kind == "good" then coin.TimePosition = 0; coin:Play() end
end)
Remotes.RunResult.OnClientEvent:Connect(function() stage.TimePosition = 0; stage:Play() end)
-- детали саней: стук дерева или металла и трещотка вместо звона
local function sparks(pos: Vector3)
	local a = Instance.new("Attachment"); a.WorldPosition = pos + Vector3.yAxis; a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 130, 30))
	e.LightEmission = 1; e.Lifetime = NumberRange.new(0.3, 0.7); e.Speed = NumberRange.new(10, 20)
	e.SpreadAngle = Vector2.new(180, 180); e.Acceleration = Vector3.new(0, -40, 0)
	e.Size = NumberSequence.new(0.35, 0); e.Rate = 0; e.Parent = a
	for i = 0, 4 do task.delay(i * 0.1, function() if e.Parent then e:Emit(14) end end) end
	task.delay(1.5, function() a:Destroy() end)
end
;(Remotes:WaitForChild("PartSound") :: RemoteEvent).OnClientEvent:Connect(function(kind: string, pos: Vector3, metal: boolean)
	local pitch = 0.92 + math.random() * 0.16
	if kind == "take" then
		play3D(if metal then SFX.Metal else SFX.Latch, pos, 0.5, pitch * 1.25)
	elseif kind == "install" then
		play3D(if metal then SFX.Metal else SFX.Wood, pos, 1, pitch)
		task.delay(0.22, play3D, SFX.Ratchet, pos, 0.7, pitch)
	elseif kind == "weld" then
		-- сварка: треск и искры
		play3D(SFX.Metal, pos, 0.8, pitch * 0.8)
		for i = 0, 3 do task.delay(0.08 + i * 0.11, play3D, SFX.Latch, pos, 0.5, 1.7 + math.random() * 0.4) end
		sparks(pos)
	elseif kind == "ready" then
		task.delay(0.6, play3D, SFX.RatchetLong, pos, 0.8, 1)
	elseif kind == "off" then
		play3D(SFX.Clang, pos, 1, pitch)
	elseif kind == "break" then
		play3D(SFX.Snap, pos, 1, pitch)
		play3D(SFX.Clang, pos, 0.7, pitch)
	end
end)
local howl = player2D("Howl", SFX.Howl, 0.7, false)
local lastBite = 0
Remotes:WaitForChild("WolfAlert").OnClientEvent:Connect(function(kind: string, pos: Vector3)
	if kind == "howl" then howl.TimePosition = 0; howl:Play()
	elseif kind == "bite" and os.clock() - lastBite > 0.4 then lastBite = os.clock(); play3D(SFX.Bite, pos, 1)
	elseif kind == "roar" then play3D(SFX.Bite, pos, 1.6, 0.5); task.delay(0.35, play3D, SFX.Bite, pos, 1.3, 0.6) -- йети: рык ниже и вдвое
	elseif kind == "hit" then play3D(SFX.Crash, pos, 0.45) end
end)

-- гудок зовёт издалека: тише, но слышен на любом расстоянии
local horn = player2D("Horn", SFX.Horn, 0, false)
;(Remotes:WaitForChild("SledHorn") :: RemoteEvent).OnClientEvent:Connect(function(pos: Vector3)
	horn.Volume = 0.6 * math.clamp(1 - (pos - workspace.CurrentCamera.CFrame.Position).Magnitude / 700, 0.25, 1)
	horn.TimePosition = 0; horn:Play()
end)

-- мотор с винтом слышно всем, чем дальше сани, тем тише
local engine = player2D("Engine", SFX.Engine, 0, true)
local TONE = { EMotor = {0.4, 2.1}, Jet = {1.5, 1.7}, Boiler = {0.9, 0.5} } -- громкость, высота
RunService.Heartbeat:Connect(function(dt)
	local s = workspace:FindFirstChild("Sled")
	local goal = 0
	if s and s:IsA("Model") and s:GetAttribute("EngineOn") then
		goal = 0.45 * (TONE[s:GetAttribute("Engine") or ""] or {1})[1] * math.clamp(1 - (s:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude / 220, 0, 1)
	end
	if goal > 0 and not engine.IsPlaying then engine:Play() end
	engine.Volume += (goal - engine.Volume) * math.clamp(dt * 6, 0, 1)
	local tone = TONE[s and s:GetAttribute("Engine") or ""] or {1, 1}
	if engine.PlaybackSpeed > 0 then engine.PlaybackSpeed = (0.8 + 0.4 * math.clamp(engine.Volume / 0.45, 0, 1)) * tone[2] end
	if goal == 0 and engine.IsPlaying and engine.Volume < 0.01 then engine:Stop() end
end)

-- ракеты: хлопок поджига и рёв, пока горит заряд (RocketUntil). Звук идёт от саней — слышат все рядом
local rocketPart: BasePart? = nil
local roar: AudioPlayer? = nil
local hiss: AudioPlayer? = nil
local function rocketAudio(s: Model)
	local base = s.PrimaryPart
	if not base then return end
	if rocketPart == base and base:FindFirstChild("RocketAudio") then return end
	local e = Instance.new("AudioEmitter"); e.Name = "RocketAudio"; e.Parent = base
	roar = Instance.new("AudioPlayer"); (roar :: AudioPlayer).Asset = SFX.Fire; (roar :: AudioPlayer).Looping = true; (roar :: AudioPlayer).PlaybackSpeed = 0.55; (roar :: AudioPlayer).Volume = 0; (roar :: AudioPlayer).Parent = e
	hiss = Instance.new("AudioPlayer"); (hiss :: AudioPlayer).Asset = SFX.Engine; (hiss :: AudioPlayer).Looping = true; (hiss :: AudioPlayer).PlaybackSpeed = 2.4; (hiss :: AudioPlayer).Volume = 0; (hiss :: AudioPlayer).Parent = e
	wire(roar :: AudioPlayer, e, e); wire(hiss :: AudioPlayer, e, e)
	rocketPart = base
end
local lastFire = 0
RunService.Heartbeat:Connect(function(dt)
	local s = workspace:FindFirstChild("Sled")
	if not s or not s:IsA("Model") then return end
	local untilT = (s:GetAttribute("RocketUntil") :: number?) or 0
	local on = workspace:GetServerTimeNow() < untilT
	if on then rocketAudio(s) end
	if not roar or not hiss then return end
	if on and untilT ~= lastFire then
		lastFire = untilT
		play3D(SFX.Ignite, s:GetPivot().Position, 0.6, 0.55)
		play3D(SFX.Crash, s:GetPivot().Position, 0.4, 0.8)
	end
	local goal = if on then 1 else 0
	for _, a in {roar :: AudioPlayer, hiss :: AudioPlayer} do
		local top = if a == roar then 0.9 else 0.3
		if goal > 0 and not a.IsPlaying then a:Play() end
		a.Volume += (goal * top - a.Volume) * math.clamp(dt * (if on then 12 else 4), 0, 1)
		if goal == 0 and a.IsPlaying and a.Volume < 0.02 then a:Stop() end
	end
end)

-- громкость ветра и полозьев по скорости своих саней
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
RunService.Heartbeat:Connect(function(dt)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local sled = seat and seat:FindFirstAncestorOfClass("Model")
	local base = sled and sled.PrimaryPart
	local speed, grounded = 0, false
	if base and CollectionService:HasTag(sled :: Model, "Sled") then
		speed = base.AssemblyLinearVelocity.Magnitude
		local track = workspace:FindFirstChild("Track")
		rayParams.FilterDescendantsInstances = if track then {track, workspace.Terrain} else {workspace.Terrain}
		grounded = workspace:Raycast(base.Position, -base.CFrame.UpVector * 3.4, rayParams) ~= nil
	end
	local k = math.clamp(speed / 90, 0, 1)
	local blend = math.clamp(dt * 4, 0, 1)
	-- вдали от дороги ветер воет и на месте
	local w = math.max(k, 1.4 * math.clamp((((player:GetAttribute("RoadDist") :: number?) or 0) - O.HintAt) / (O.FullAt - O.HintAt), 0, 1))
	wind.Volume += ((0.05 + 0.6 * w) - wind.Volume) * blend
	wind.PlaybackSpeed = 0.85 + 0.35 * w
	slide.Volume += ((if grounded then 0.8 * math.clamp(speed / 40, 0, 1) else 0) - slide.Volume) * math.clamp(dt * 10, 0, 1)
	slide.PlaybackSpeed = 0.8 + 0.5 * k
end)
