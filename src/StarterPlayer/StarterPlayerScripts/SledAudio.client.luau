--!strict
-- Звук: ветер и скольжение по скорости саней, удары, костры, награды. Audio API (AudioPlayer + Wire).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local O = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).OffRoad
local Sfx = require(ReplicatedStorage.Shared:WaitForChild("Sfx"))
local Shelter = require(ReplicatedStorage.Shared:WaitForChild("Shelter"))
local player = Players.LocalPlayer

local SFX = {
	Slide  = "rbxassetid://9114866812", -- коньки по льду: шорох полозьев
	Crash  = "rbxassetid://9119312103", -- удар в снег
	Fire   = "rbxassetid://84505057446001", -- треск костра
	Howl   = "rbxassetid://9120789309", -- вой стаи
	Engine = "rbxassetid://9112787518", -- ровная работа мотора
	Horn   = "rbxassetid://9120287545", -- гудок саней (буксир)
	Wood    = "rbxassetid://9120916241", -- дерево о дерево: сиденье встало на место
	Metal   = "rbxassetid://9116693089", -- глухой удар металла: полоз или запчасть
	Ratchet = "rbxassetid://9118046636", -- трещотка ключа: деталь прикрутили
	RatchetLong = "rbxassetid://9118047781", -- длинная трещотка: сани собраны
	Latch   = "rbxassetid://9113004501", -- щелчок замка: деталь взяли в руки
	Clang   = "rbxassetid://9120270688", -- удар по железу: деталь сорвало

}

local folder = Instance.new("Folder"); folder.Name = "SledAudio"; folder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput"); output.Name = "Output2D"; output.Parent = folder

local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = parent
end

local function player2D(name: string, asset: string, volume: number, looping: boolean): AudioPlayer
	local a = Instance.new("AudioPlayer"); a.Name = name; a.Asset = asset; a.Volume = volume; a.Looping = looping
	a.Parent = folder
	wire(a, if name == "Howl" or name == "Engine" or name == "Slide" then Sfx.outside() else output, a)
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

local wind = Sfx.bed("WindCold")
local windVol = 0
local slide = player2D("Slide", SFX.Slide, 0, true)
slide:Play()
Sfx.warm({"Bell", "Coins", "Snarl", "WoodCrash", "FireBurst"})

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
	if kind == "stage" then Sfx.play("Bell", nil, 0.7) -- лагерь: колокол
	elseif kind == "good" then Sfx.play("Coins", nil, 0.7) end
end)
Remotes.RunResult.OnClientEvent:Connect(function() Sfx.play("Bell", nil, 0.8, 0.85); Sfx.play("SleighBells", nil, 0.6) end)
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
		for i = 0, 1 do task.delay(0.05 + i * 0.3, Sfx.play, "Arc", pos, 0.6, 1, 120) end
		sparks(pos)
	elseif kind == "ready" then
		task.delay(0.6, play3D, SFX.RatchetLong, pos, 0.8, 1)
	elseif kind == "off" then
		play3D(SFX.Clang, pos, 1, pitch)
	elseif kind == "break" then
		Sfx.play("WoodCrash", pos, 0.8, pitch, 180)
		play3D(SFX.Clang, pos, 0.7, pitch)
	end
end)
local howl = player2D("Howl", SFX.Howl, 0.7, false)
local lastBite = 0
Remotes:WaitForChild("WolfAlert").OnClientEvent:Connect(function(kind: string, pos: Vector3)
	if kind == "howl" then howl.TimePosition = 0; howl:Play()
	elseif kind == "bite" and os.clock() - lastBite > 0.4 then lastBite = os.clock(); Sfx.play("Snarl", pos, 1, 1, 160)
	elseif kind == "roar" then Sfx.play("BigRoar", pos, 1.3, 0.72, 320) -- йети: рёв медведя и льва, ниже настоящего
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
-- у каждого мотора своя запись: винт — бензиновый двигатель, остальные из Shared/Sfx
local BEDS = { EMotor = {"ElectricMotor", 0.5}, Jet = {"Rocket", 0.8}, Boiler = {"SteamEngine", 0.7} }
local beds: {[string]: Sfx.Bed} = {}
local bedVol: {[string]: number} = {}
RunService.Heartbeat:Connect(function(dt)
	local s = workspace:FindFirstChild("Sled")
	local goal = 0
	if s and s:IsA("Model") and s:GetAttribute("EngineOn") then
		goal = 0.45 * math.clamp(1 - (s:GetPivot().Position - workspace.CurrentCamera.CFrame.Position).Magnitude / 220, 0, 1)
	end
	local id = if s then (s:GetAttribute("Engine") :: string?) or "" else ""
	for name, def in BEDS do
		local want = if name == id then goal / 0.45 * def[2] else 0
		local v = bedVol[name] or 0
		if want == 0 and v < 0.005 then if v > 0 then bedVol[name] = 0; beds[name]:set(0) end continue end
		beds[name] = beds[name] or Sfx.bed(def[1])
		v += (want - v) * math.clamp(dt * 5, 0, 1)
		bedVol[name] = v
		beds[name]:set(v, 0.85 + 0.2 * v / def[2])
	end
	if BEDS[id] then goal = 0 end
	if goal > 0 and not engine.IsPlaying then engine:Play() end
	engine.Volume += (goal - engine.Volume) * math.clamp(dt * 6, 0, 1)
	engine.PlaybackSpeed = 0.8 + 0.4 * math.clamp(engine.Volume / 0.45, 0, 1)
	if goal == 0 and engine.IsPlaying and engine.Volume < 0.01 then engine:Stop() end
end)

-- ракеты: хлопок поджига и рёв, пока горит заряд (RocketUntil). Звук идёт от саней — слышат все рядом
local rocketPart: BasePart? = nil
local rocket: Sfx.Bed? = nil
local rocketVol = 0
local function rocketAudio(s: Model)
	local base = s.PrimaryPart
	if not base or rocketPart == base then return end
	if rocket then rocket:stop() end
	rocket = Sfx.bed("Rocket", base, 320)
	rocketPart = base
end
local lastFire = 0
RunService.Heartbeat:Connect(function(dt)
	local s = workspace:FindFirstChild("Sled")
	if not s or not s:IsA("Model") then return end
	local untilT = (s:GetAttribute("RocketUntil") :: number?) or 0
	local on = workspace:GetServerTimeNow() < untilT
	if on then rocketAudio(s) end
	if not rocket then return end
	if on and untilT ~= lastFire then
		lastFire = untilT
		Sfx.play("FireBurst", s:GetPivot().Position, 0.9, 0.9, 320)
	end
	if on or rocketVol > 0 then
		rocketVol += ((if on then 1 else 0) - rocketVol) * math.clamp(dt * (if on then 12 else 4), 0, 1)
		if not on and rocketVol < 0.01 then rocketVol = 0 end
		rocket:set(rocketVol)
	end
end)

-- крыша: сидишь в санях с тентом и смотришь от первого лица — ветер, вой и мотор снаружи глуше
local roof = 0
RunService.Heartbeat:Connect(function(dt)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local sled = workspace:FindFirstChild("Sled")
	local under = seat ~= nil and sled ~= nil and seat:IsDescendantOf(sled) and sled:GetAttribute("Slot_Top") == "Canopy" and player:GetAttribute("FirstPerson") == true
	local goal = if under then 1 else 0
	if roof == goal then return end
	roof += (goal - roof) * math.min(1, dt * 6)
	if math.abs(goal - roof) < 0.01 then roof = goal end
	Sfx.muffle(roof)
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
		if not (speed < 1e4) then speed = 0 end -- не число: иначе ветер и полозья ревут на полную
		local track = workspace:FindFirstChild("Track")
		rayParams.FilterDescendantsInstances = if track then {track, workspace.Terrain} else {workspace.Terrain}
		grounded = workspace:Raycast(base.Position, -base.CFrame.UpVector * 3.4, rayParams) ~= nil
	end
	local k = math.clamp(speed / 90, 0, 1)
	local blend = math.clamp(dt * 4, 0, 1)
	-- вдали от дороги ветер воет и на месте
	local w = math.max(k, 1.4 * math.clamp((((player:GetAttribute("RoadDist") :: number?) or 0) - O.HintAt) / (O.FullAt - O.HintAt), 0, 1) * Shelter.felt(0.3))
	windVol += ((0.06 + 0.5 * w) - windVol) * blend
	wind:set(windVol, 0.85 + 0.35 * w)
	slide.Volume += ((if grounded then 0.8 * math.clamp(speed / 40, 0, 1) else 0) - slide.Volume) * math.clamp(dt * 10, 0, 1)
	slide.PlaybackSpeed = 0.8 + 0.5 * k
end)
