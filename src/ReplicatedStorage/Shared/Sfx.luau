--!strict
-- Общая библиотека звуков: только настоящие записи (почти все — Pro Sound Effects из библиотеки Roblox).
-- play — один раз (pos = nil — без места в мире), bed — длинная подложка: ветер, гул, мотор.
-- Запись: {id, громкость, с какой секунды}. Громкости подобраны так, чтобы при volume = 1 все звучали примерно одинаково.
-- Короткие записи без шва превращает в непрерывный звук bed: два проигрывателя сменяют друг друга внахлёст.
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local Sfx = {}
type Rec = {number}

local LIST: {[string]: {Rec}} = {
	-- гром
	Thunder = { {9120016037, 1.2, 0.35}, {9120016256, 1.8, 0.1}, {9120016021, 1.8, 0.25}, {91289467382888, 1.7, 0} },
	ThunderFar = { {9120018172, 2, 0.3}, {9120018216, 1.8, 0.25}, {9120017047, 2.2, 0.2}, {9120017929, 2.2, 0.2} },
	Zap = { {9116281189, 0.9, 0.25}, {9116276946, 0.5, 0} },
	Arc = { {9114237705, 2, 0}, {9116275998, 0.8, 0} },
	-- земля и камни
	Crack = { {9114219688, 0.8, 0.4}, {9114220031, 0.7, 0.6} },
	Quake = { {9114224354, 0.7, 0}, {9114224432, 0.9, 0} },
	Slide = { {9118658081, 1, 0.5}, {9118657619, 1.2, 0.25} },
	RockHit = { {9114221862, 1.8, 0.1}, {9114222042, 1.8, 0.2}, {9113216700, 0.5, 0.15}, {9113217346, 0.5, 0.15} },
	RockRoll = { {9125875480, 1.2, 0.2} },
	Pebbles = { {9114221795, 0.5, 0.15} },
	StoneDoor = { {9113807062, 0.8, 0.4} },
	Stomp = { {9114077288, 1.3, 0.1} },
	-- взрывы и огонь
	Blast = { {9117876720, 0.6, 0.2}, {9117876774, 0.55, 0.2} },
	Sub = { {9119661508, 0.7, 0.15} },
	FireBurst = { {9114432358, 1, 0.45}, {9117985933, 1.6, 0.25} },
	FireBy = { {9114428740, 1.4, 0.2}, {9114428863, 1.2, 0.2} },
	Steam = { {9125579343, 2.6, 0.1}, {9125578929, 2, 0.4} },
	-- лёд, снег, вода
	IceCrack = { {9114858583, 0.6, 0.2}, {9114858605, 0.5, 0.35} },
	IceGroan = { {9114858761, 1.3, 0.15}, {9114858775, 1, 0.5} },
	IceBreak = { {9114855870, 0.9, 0.2}, {9114856016, 1.4, 0.6} },
	Freeze = { {9125611312, 0.6, 0.5}, {9125611291, 0.45, 0.5} },
	SnowFall = { {9113479883, 0.8, 0.2}, {9125963738, 0.4, 0.35} },
	Splash = { {9120585252, 0.9, 0.15} },
	-- дерево и железо
	TreeCrack = { {9120258937, 0.7, 0.35}, {9120259134, 0.8, 0.15} },
	WoodCrash = { {9120957463, 0.28, 0.3}, {9120828793, 0.5, 0.2} },
	Clunk = { {9116260154, 1.5, 0} },
	Whomp = { {9116908179, 0.6, 0}, {9116907550, 0.8, 0} },
	Saw = { {9114770497, 0.8, 0.3} },
	Creak = { {9126282474, 1.2, 0} },
	Bounce = { {9120068025, 1.2, 0} },
	Page = { {9118835414, 1.6, 0.75} },
	-- награды: живые колокола и монеты вместо электронных сигналов
	Bell = { {9113804401, 1.1, 0}, {9113804421, 1, 0} },
	BigBell = { {9113804171, 1.8, 0} },
	Triangle = { {9116224196, 1.3, 0} },
	Coins = { {9113849731, 1, 0} },
	SleighBells = { {9114826043, 2.6, 0.95} },
	-- звери
	Snarl = { {9120790555, 0.8, 0.1}, {9120790847, 0.9, 0.5}, {9120788992, 0.7, 0.1} },
	BigRoar = { {9117733732, 0.45, 0.3}, {9117733728, 0.4, 0.5}, {9125629454, 0.6, 0.4} },
	-- ветер
	Gust = { {9120697823, 0.9, 0.4}, {9120697840, 0.8, 0.45}, {9120698168, 0.8, 0.6}, {9120698185, 0.8, 0.6} },
	Rush = { {9126232157, 1, 0.2}, {9120697982, 1, 0.4} },
	-- подложки
	WindRoar = { {6544555787, 0.22} },  -- шторм: громкий плотный вой
	WindCold = { {92743692809299, 0.9} }, -- ветер на снежной горе
	Tornado = { {123731555496199, 0.75} },
	Rumble = { {9113221683, 1.5, 0.3, 8.2}, {9113223555, 2, 0.3, 8} },
	Campfire = { {84505057446001, 3, 0.6} },
	Rocket = { {9113044263, 2, 2.2, 7.2} },
	ElectricMotor = { {9116980359, 0.6, 0.4, 3.1} },
	SteamEngine = { {9119612810, 0.9, 0.2, 4.8} },
}
Sfx.LIST = LIST

local output: AudioDeviceOutput? = nil
local function out(): AudioDeviceOutput
	local o = output
	if not o then
		o = Instance.new("AudioDeviceOutput"); (o :: AudioDeviceOutput).Name = "SfxOutput"; (o :: AudioDeviceOutput).Parent = SoundService
		output = o
	end
	return o :: AudioDeviceOutput
end
local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = from
end
-- всё, что звучит снаружи без места в мире (ветер, раскаты, моторы), идёт через приглушитель: под тентом саней он закрывается
local muffler: AudioEqualizer? = nil
local dampers: {AudioEqualizer} = {}
function Sfx.outside(): AudioEqualizer
	local m = muffler
	if not m then
		m = Instance.new("AudioEqualizer"); (m :: AudioEqualizer).Name = "Outside"; (m :: AudioEqualizer).Parent = SoundService
		wire(m :: AudioEqualizer, out())
		muffler = m
		table.insert(dampers, m :: AudioEqualizer)
	end
	return m :: AudioEqualizer
end
-- звуки с местом в мире слышит слушатель камеры: ставим приглушитель между ним и колонками
local function tapListener()
	local cam = workspace.CurrentCamera
	local ear = cam and cam:FindFirstChildWhichIsA("AudioListener", true)
	if not ear or ear:GetAttribute("Tapped") then return end
	for _, w in ear:GetConnectedWires("Output") do
		local speaker = w.TargetInstance
		if not speaker or not speaker:IsA("AudioDeviceOutput") then continue end
		ear:SetAttribute("Tapped", true)
		local eq = Instance.new("AudioEqualizer"); eq.Name = "OutsideEar"; eq.Parent = ear
		w.TargetInstance = eq
		wire(eq, speaker)
		table.insert(dampers, eq)
	end
end
-- k: 0 — слышно всё, 1 — глухо
function Sfx.muffle(k: number)
	if k > 0 then Sfx.outside(); tapListener() end
	for i = #dampers, 1, -1 do
		local d = dampers[i]
		if not d.Parent then table.remove(dampers, i) continue end
		d.LowGain = -4 * k; d.MidGain = -13 * k; d.HighGain = -30 * k
	end
end
local CLEAN = { Bell = true, Coins = true, BigBell = true, Triangle = true, SleighBells = true, Page = true } -- награды и окна: не снаружи
function Sfx.id(name: string): string return "rbxassetid://" .. LIST[name][1][1] end

-- место звука: range — с какого расстояния не слышно
local function emitter(parent: Instance, range: number): AudioEmitter
	local e = Instance.new("AudioEmitter")
	e:SetDistanceAttenuation({ [0] = 1, [range * 0.12] = 0.85, [range * 0.4] = 0.4, [range] = 0 })
	e.Parent = parent
	return e
end

local last: {[string]: number} = {} -- не повторять одну запись подряд
function Sfx.play(name: string, pos: Vector3?, volume: number?, pitch: number?, range: number?): AudioPlayer?
	local list = LIST[name]
	if not list then warn("[Sfx] нет звука " .. name) return nil end
	local cam = workspace.CurrentCamera
	local far = range or 260
	if pos and cam and (cam.CFrame.Position - pos).Magnitude > far then return nil end
	local n = math.random(#list)
	if #list > 1 and last[name] == n then n = n % #list + 1 end
	last[name] = n
	local r = list[n]
	local a = Instance.new("AudioPlayer"); a.Name = name
	a.Asset = "rbxassetid://" .. r[1]; a.Volume = math.min(3, r[2] * (volume or 1)); a.PlaybackSpeed = (pitch or 1) * (0.95 + math.random() * 0.1)
	if pos then
		local p = Instance.new("Attachment"); p.Name = "Sfx"; p.WorldPosition = pos; p.Parent = workspace.Terrain
		a.Parent = p
		wire(a, emitter(p, far))
		Debris:AddItem(p, 11)
	else
		a.Parent = SoundService
		wire(a, if CLEAN[name] then out() else Sfx.outside())
		Debris:AddItem(a, 11)
	end
	if r[3] then a.TimePosition = r[3] end
	a:Play()
	return a
end

-- непрерывный звук. parent = nil — вокруг игрока. set(громкость, высота) зовут хоть каждый кадр
export type Bed = { set: (Bed, number, number?) -> (), stop: (Bed) -> () }
function Sfx.bed(name: string, parent: Instance?, range: number?): Bed
	local r = LIST[name][1]
	local target: Instance = if parent then emitter(parent, range or 300) else Sfx.outside()
	local two: {AudioPlayer} = {}
	local whole = r[4] == nil -- запись сама зациклена
	for i = 1, if whole then 1 else 2 do
		local a = Instance.new("AudioPlayer"); a.Name = name .. "Bed"; a.Asset = "rbxassetid://" .. r[1]; a.Volume = 0; a.Looping = whole
		a.Parent = parent or SoundService
		wire(a, target)
		two[i] = a
	end
	local OVER = if whole then 0 else math.min(1.4, (r[4] - r[3]) * 0.35)
	local bed = {} :: any
	local vol, cur, playing, dead = 0, 1, false, false
	local function level(a: AudioPlayer): number
		if whole then return 1 end
		local t = a.TimePosition
		return math.clamp(math.min((t - r[3]) / OVER, (r[4] - t) / OVER), 0, 1) ^ 0.5
	end
	function bed.set(_: any, v: number, pitch: number?)
		if dead then return end
		vol = v
		if v <= 0.004 then
			if playing then playing = false; for _, a in two do a:Stop() end end
			return
		end
		if not playing then
			playing = true; cur = 1
			two[1].TimePosition = if whole then 0 else r[3]; two[1]:Play()
		end
		for _, a in two do
			if pitch then a.PlaybackSpeed = pitch end
			a.Volume = math.min(3, r[2] * vol * (if a.IsPlaying then level(a) else 0))
		end
		if whole then return end
		if two[cur].TimePosition > r[4] - OVER or not two[cur].IsPlaying then
			cur = 3 - cur
			two[cur].TimePosition = r[3]; two[cur]:Play()
		end
	end
	function bed.stop(_: any)
		dead = true
		for _, a in two do a:Destroy() end
		if parent then target:Destroy() end
	end
	return bed
end

-- заранее загрузить то, что должно прозвучать без задержки
function Sfx.warm(names: {string})
	task.spawn(function()
		local list = {}
		for _, n in names do for _, r in LIST[n] or {} do table.insert(list, "rbxassetid://" .. r[1]) end end
		local ghosts = {}
		for _, id in list do local a = Instance.new("AudioPlayer"); a.Asset = id; table.insert(ghosts, a) end
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(ghosts :: any) end)
		for _, a in ghosts do a:Destroy() end
	end)
end

return Sfx
