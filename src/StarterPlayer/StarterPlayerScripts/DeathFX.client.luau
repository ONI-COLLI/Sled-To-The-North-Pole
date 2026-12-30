--!strict
-- Запускает сцену гибели (Shared/DeathScene) и озвучивает её: те же записи и моменты, что в эскизе. Сервер (DeathService) говорит, от чего погиб
-- и осталась ли жизнь; сцена просит у него новое тело, когда ладони уже закрыты, и ждёт его в темноте. Пропустить — Enter.
-- Друзьям погибшего показывает снежинку, которая поднимается и трескается.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Scene = require(Shared:WaitForChild("DeathScene"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DeathScene") :: RemoteEvent
local player = Players.LocalPlayer
local LOOK = 0.9 -- секунд видно, что случилось, прежде чем закроется экран
local LOUD = 0.7

---------------------------------------------------------------- звук
-- запись: id, громкость, при которой все звучат одинаково, с какой секунды начинается сам звук
local REC: {[string]: {number}} = {
	chimes2 = { 9120750794, 5.8, 0.02 }, glass = { 9118763011, 1.23, 0.02 }, cloth = { 9120205039, 4.9, 0.24 }, whoosh = { 9126229255, 0.56, 0.2 },
	sub = { 9119661508, 0.55, 0.29 }, flap = { 9113716663, 6.1, 1.38 }, fallby = { 9126232157, 1.36, 0.04 }, rush = { 9120697982, 1.1, 0.44 },
	freeze = { 9125611312, 0.57, 0.35 }, crack = { 9114858583, 0.58, 0.23 }, crack2 = { 9114858605, 0.6, 0.37 }, ["break"] = { 9114855870, 1.07, 0.33 },
	break2 = { 9114856016, 0.92, 0.74 }, fire = { 9114432358, 0.73, 0.53 }, snarl = { 9120790555, 1.1, 0.21 }, growl = { 9120788137, 0.94, 0.23 },
	mutter = { 9120788992, 0.95, 0.19 }, wood = { 9120957463, 0.28, 0.38 }, debris = { 9120828793, 0.41, 0.3 }, whomp = { 9116908179, 0.44, 0.14 },
	slide = { 9114866812, 8, 1.73 }, burn = { 9112780743, 8, 0 }, gust = { 9120697840, 0.78, 0 }, triangle = { 9116224196, 2, 0.14 },
	thud = { 9113524237, 0.93, 0.17 }, steam = { 9125579343, 3.9, 0.18 }, swing = { 9114083746, 1.93, 0.41 }, howl = { 9120789309, 0.54, 0.28 },
}
type Cue = { t: number, n: string, v: number, rate: number, at: number, dur: number?, fi: number, fo: number, wet: boolean }
local function cuesOf(o: any): {Cue}
	local list: {Cue} = {}
	-- когда, запись, громкость, скорость, с какого места записи, сколько секунд, нарастание, затухание, с отголоском
	local function P(t: number, n: string, v: number, rate: number?, at: number?, dur: number?, fi: number?, fo: number?, wet: boolean?)
		table.insert(list, { t = t, n = n, v = v, rate = rate or 1, at = at or 0, dur = dur, fi = fi or 0, fo = fo or 0.05, wet = wet == true })
	end
	local function heart(t: number, v: number) P(t, "sub", v, 0.9, 0, 0.3, 0, 0.2); P(t + 0.2, "sub", v * 0.6, 0.8, 0, 0.35, 0, 0.25) end
	local T = Scene.T
	local b, a, e, L, br = T.dark, T.act, T.burst, T.flake, T.crack
	P(0, "whoosh", 0.45, 0.75); P(0, "gust", 0.12, 1, 0, 0.7, 0, 0.4); P(b, "gust", 0.1, 0.55, 0, 7, 1, 1.2, true)
	---- ладони раскрываются
	P(b - 0.02, "sub", 0.5, 0.7, 0, nil, 0, 0.5); heart(b + 0.12, 0.55); P(b + 0.02, "cloth", 0.22, 1.1, 0.2, 0.6, 0, 0.2)
	P(b + 0.42, "whoosh", 0.5, 0.9); P(b + 0.44, "cloth", 0.3, 1.2, 2, 0.7, 0, 0.25); P(b + 0.62, "chimes2", 0.42, 1.05, 1.3, 1.5, 0.12, 0.8, true)
	P(b + 0.78, "triangle", 0.22, 1.25, 0, nil, 0, 0.1, true); P(b + 0.9, "swing", 0.35, 0.8)
	---- своя причина
	if o.kind == "cold" then
		P(a + 0.12, "freeze", 0.3, 1, 0, 1.25, 0.35, 0.15, true); P(a + 0.05, "cloth", 0.3, 1.5, 0.1, 1.2, 0, 0.3)
		P(a + 0.38, "crack", 0.4, 1.25, 0, 0.5, 0, 0.2); P(a + 0.82, "crack2", 0.42, 1.1, 0, 0.6, 0, 0.2); P(e - 0.12, "break2", 0.95, 1.05, 0, nil, 0, 0.1, true)
	elseif o.kind == "heat" then
		P(a + 0.03, "fire", 0.75, 1, 0, 2.2, 0, 0.9); P(a + 0.15, "burn", 0.4, 1, 0, 2.15, 0.4, 0.5)
		for _, q in { 0.26, 0.55, 0.84, 1.12 } do P(a + q, "swing", 0.3, 0.7) end
		P(e + 0.55, "steam", 0.45, 1.1, 0, 1, 0.08, 0.5)
	elseif o.kind == "fall" then
		P(a + 0.02, "rush", 0.5, 1.05, 0, 1.7, 0.15, 0.35); P(a + 0.1, "flap", 0.45, 1.15, 0.9, 1.35, 0.1, 0.2); P(a + 0.25, "fallby", 0.4, 1.2, 0, 1.3, 0.2, 0.4)
	elseif o.kind == "beast" then
		P(a - 0.25, "howl", 0.22, 1.05, 2.2, 1.6, 0.4, 0.7, true); P(a + 0.25, "mutter", 0.4, 1, 0, 0.8, 0, 0.25); P(a + 0.62, "growl", 0.5, 1.1, 0.9, 0.6, 0, 0.15)
		P(a + 0.92, "snarl", 0.8, 1.05, 0.2, 0.9, 0, 0.35); P(a + 1.1, "swing", 0.7, 0.9); P(a + 1.13, "thud", 0.75, 1); P(a + 1.14, "cloth", 0.55, 1.7, 2.1, 0.35, 0, 0.15)
	else
		P(a, "slide", 0.5, 1.1, 2.6, 0.68, 0.15, 0.06); P(a + 0.62, "wood", 0.75, 1, 0, 1.4, 0, 0.6); P(a + 0.62, "debris", 0.5, 1, 0, nil, 0, 0.6)
		P(a + 0.64, "thud", 0.7, 0.85); P(a + 0.7, "whoosh", 0.4, 1.1)
	end
	---- рассыпался и сложился в снежинку
	P(e + 0.14, "break", 1, 1, 0, nil, 0, 0.1, true); P(e + 0.16, "glass", 0.6, 1.1, 0.95, 0.9, 0, 0.4, true)
	P(e + 0.62, "chimes2", 0.4, 1.2, 2.6, 0.7, 0.35, 0.2, true); P(L - 0.06, "triangle", 0.45, 0.85, 0, nil, 0, 0.1, true); P(L - 0.06, "whomp", 0.25, 1.1)
	if o.last then
		P(br + 0.2, "crack", 0.45, 1, 0, 0.35, 0, 0.15); P(br + 0.28, "break", 0.85, 0.95, 0, nil, 0, 0.1, true); P(br + 0.35, "sub", 0.55, 0.6, 0, nil, 0, 1)
		P(br + 1.27, "whoosh", 0.4, 0.8); P(br + 1.4, "gust", 0.28, 1, 0.6, 2, 0.5, 1)
	else
		P(L + 0.2, "triangle", 0.25, 1.3, 0, nil, 0, 0.1, true); P(br, "crack", 0.45, 1.1, 0, 0.35, 0, 0.15); P(br + 0.08, "break", 0.85, 1.15, 0, nil, 0, 0.1, true); P(br + 0.1, "sub", 0.35, 0.75, 0, nil, 0, 0.6)
		local s = br + 0.62
		P(s + 0.08, "cloth", 0.3, 1.1, 0.2, 0.7, 0, 0.2); P(s + 0.58, "whomp", 0.4, 0.9); heart(s + 0.76, 0.6)
		P(s + 1.02, "whoosh", 0.5, 0.85); P(s + 1.05, "cloth", 0.3, 1.2, 2, 0.6, 0, 0.25); P(s + 1.05, "chimes2", 0.5, 1, 2.4, 1.6, 0.15, 0.9, true)
		P(s + 1.2, "gust", 0.35, 1, 0.6, 2, 0.5, 1)
	end
	return list
end
local bus: AudioDeviceOutput? = nil
local echo: AudioReverb? = nil
local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = from
end
type Voice = { a: AudioPlayer, f: AudioFader, c: Cue, t0: number, base: number, len: number? }
local function voice(c: Cue): Voice
	local out = bus
	if not out then
		out = Instance.new("AudioDeviceOutput"); (out :: Instance).Name = "DeathOutput"; (out :: Instance).Parent = SoundService
		bus = out
		local r = Instance.new("AudioReverb"); r.Name = "DeathEcho"; r.DecayTime = 1.6; r.DryLevel = -80; r.WetLevel = -9; r.Parent = SoundService
		wire(r, out :: Instance)
		echo = r
	end
	local rec = REC[c.n]
	local a = Instance.new("AudioPlayer"); a.Name = "Death_" .. c.n; a.Asset = "rbxassetid://" .. rec[1]; a.PlaybackSpeed = c.rate
	local g = rec[2] * c.v * LOUD
	a.Volume = math.min(2.5, g)
	local f = Instance.new("AudioFader"); f.Volume = 0; f.Parent = a
	a.Parent = SoundService
	wire(a, f); wire(f, out :: Instance)
	if c.wet and echo then wire(f, echo) end
	a.TimePosition = rec[3] + c.at
	a:Play()
	return { a = a, f = f, c = c, t0 = os.clock(), base = math.max(1, g / 2.5), len = c.dur }
end
-- громкость звука сейчас; false — отзвучал
local function tend(v: Voice): boolean
	local s = os.clock() - v.t0
	local len = v.len
	if not len and v.a.IsReady and v.a.TimeLength > 0 then len = math.min(5, (v.a.TimeLength - REC[v.c.n][3] - v.c.at) / v.c.rate); v.len = len end
	if s > (len or 5) then return false end
	local k = if v.c.fi > 0 then math.min(1, s / v.c.fi) else 1
	if len then k *= math.clamp((len - s) / v.c.fo, 0, 1) end
	v.f.Volume = v.base * k
	return true
end

---------------------------------------------------------------- показ
local busy = false
local skipped = false
local gui: ScreenGui? = nil
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
do
	local act = Instance.new("InputAction"); act.Name = "SkipScene"; act.Type = Enum.InputActionType.Bool
	for _, code in { Enum.KeyCode.Return, Enum.KeyCode.ButtonY } do
		local k = Instance.new("InputBinding"); k.Name = code.Name; k.KeyCode = code; k.Parent = act
	end
	act.Parent = ctx
	act.Pressed:Connect(function() if gui and not UserInputService:GetFocusedTextBox() then skipped = true end end)
end

-- новое тело стоит у саней (RunManager переносит его через миг после появления)
local bodyAt: number? = nil
local function bodyReady(old: Model?, last: boolean): boolean
	-- жизни кончились: вместо тела — призрак (GhostService)
	if last then
		local f = workspace:FindFirstChild("Ghosts")
		if player.Character == nil and f ~= nil and f:FindFirstChild("Ghost_" .. player.UserId) ~= nil then return true end
		-- последние друзья погибли вместе с ним: призрака не будет, ждать нечего
		for _, q in Players:GetPlayers() do
			if q ~= player and not q:GetAttribute("InLobby") and not q:GetAttribute("Spectating") then return false end
		end
		return true
	end
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or c == old or not hum or hum.Health <= 0 or not c:FindFirstChild("HumanoidRootPart") then bodyAt = nil return false end
	bodyAt = bodyAt or os.clock()
	return os.clock() - (bodyAt :: number) > 0.45
end

local function run(o: any)
	if busy then return end
	busy = true; skipped = false; bodyAt = nil
	local key = if o.last then "last" else "normal"
	local old = player.Character
	local need = { o.kind }
	if o.kind == "crash" then table.insert(need, "sled"); table.insert(need, "ring") end
	task.spawn(Scene.preload, need)
	player:SetAttribute("DeathScene", true)
	task.wait(LOOK)
	local g = Instance.new("ScreenGui"); g.Name = "DeathScene"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 8500; g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g:SetAttribute("NoSkin", true)
	gui = g
	local scene = Scene.new(g, o)
	local skip = Instance.new("TextButton"); skip.BackgroundTransparency = 1; skip.AnchorPoint = Vector2.new(1, 1); skip.Position = UDim2.new(1, -22, 1, -16); skip.Size = UDim2.fromOffset(150, 40)
	skip.Font = Ui.Font; skip.TextSize = 18; skip.TextColor3 = Color3.fromRGB(150, 170, 196); skip.TextTransparency = 1; skip.TextXAlignment = Enum.TextXAlignment.Right; skip.ZIndex = 40; skip.Parent = g
	skip.Text = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "Skip  ·  Enter" elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "Skip  ·  Y" else "Skip"
	skip.Activated:Connect(function() skipped = true end)
	g.Parent = player:WaitForChild("PlayerGui")

	local cues, nextCue = cuesOf(o), 1
	table.sort(cues, function(x, y) return x.t < y.t end)
	local voices: {Voice} = {}
	local t, clock, waited, stuck = 0, 0, 0, 0
	local asked, jump = false, nil :: number?
	local beat = 0
	local ASK, GATE, END, SKIP = Scene.ASK[key], Scene.GATE[key], Scene.END[key], Scene.SKIP[key]
	local function ask() if not asked then asked = true; remote:FireServer("body") end end
	while t < END do
		local dt = math.min(RunService.RenderStepped:Wait(), 0.05)
		clock += dt
		if player:GetAttribute("InLobby") then break end -- забег кончился или игрок уехал: сцена не держит
		local was = t
		t += dt
		-- картинки ещё едут: ждём в темноте, но не дольше двух секунд
		if was < Scene.T.dark + 0.03 and t >= Scene.T.dark + 0.03 and waited < 2 and not scene:loaded() then waited += dt; t = was end
		-- пропуск: темнеет, и сразу закрытые ладони
		if skipped and not jump and t > Scene.T.dark and t < SKIP then jump = clock; ask() end
		if jump then
			local k = (clock - jump) / 0.16
			if k >= 1 and t < SKIP then
				t = SKIP
				while cues[nextCue] and cues[nextCue].t < t do nextCue += 1 end
				for _, v in voices do v.len = math.min(v.len or 9, os.clock() - v.t0 + 0.2); v.c = table.clone(v.c); v.c.fo = 0.2 end
			end
			scene.veil.Visible = k < 2; scene.veil.BackgroundTransparency = 1 - math.clamp(if k < 1 then k else 2 - k, 0, 1)
		end
		if t >= ASK then ask() end
		if was <= GATE and t > GATE and stuck < 9 and not o.solo and not bodyReady(old, o.last) then -- тело ещё не готово: ладони закрыты, сердце стучит
			stuck += dt; t = was
			beat += dt
			if beat > 1.1 and not o.last then
				beat = 0
				table.insert(voices, voice({ t = 0, n = "sub", v = 0.6, rate = 0.9, at = 0, dur = 0.3, fi = 0, fo = 0.2, wet = false }))
			end
		end
		scene:draw(t, clock)
		while cues[nextCue] and cues[nextCue].t <= t do table.insert(voices, voice(cues[nextCue])); nextCue += 1 end
		for i = #voices, 1, -1 do if not tend(voices[i]) then voices[i].a:Destroy(); table.remove(voices, i) end end
		Sfx.muffle(math.clamp(t / Scene.T.dark, 0, 1) * (1 - math.clamp((t - GATE - 0.2) / 0.7, 0, 1)))
		skip.TextTransparency = 1 - 0.8 * math.clamp((t - 1.2) / 0.4, 0, 1) * (if t < SKIP and not jump then 1 else 0)
		skip.Visible = skip.TextTransparency < 0.98
	end
	ask()
	Sfx.muffle(0)
	scene:destroy()
	g:Destroy(); gui = nil
	player:SetAttribute("DeathScene", nil)
	busy = false
	-- хвосты звуков дозвучат сами
	while #voices > 0 do
		RunService.Heartbeat:Wait()
		for i = #voices, 1, -1 do if not tend(voices[i]) then voices[i].a:Destroy(); table.remove(voices, i) end end
	end
end
remote.OnClientEvent:Connect(function(what: any, at: any)
	if type(what) == "table" then run(what)
	elseif what == "flash" and typeof(at) == "Vector3" then Scene.flash(at) end
end)

-- на дороге картинки и звуки качаются заранее, без спешки: первая гибель не должна ждать
task.spawn(function()
	while player:GetAttribute("InLobby") or not player.Character do task.wait(2) end
	task.wait(12)
	Scene.preload(Scene.COMMON)
	local ghosts = {}
	for _, r in REC do local a = Instance.new("AudioPlayer"); a.Asset = "rbxassetid://" .. r[1]; table.insert(ghosts, a) end
	pcall(function() ContentProvider:PreloadAsync(ghosts :: any) end)
	for _, a in ghosts do a:Destroy() end
end)
