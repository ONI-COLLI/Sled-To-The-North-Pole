--!strict
-- Показывает итоги поездки (Shared/EndScene) всем, кто был в забеге, и озвучивает их. Проигрыш стоит до самого лобби. Победа через HOLD секунд
-- (или по Enter) открывает полюс снова: там ещё гуляют у дома Санты, и остаётся только строка с отсчётом.
-- Админка смотрит оба вида у себя: атрибут ShowResults ("won" или "over").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local End = require(Shared:WaitForChild("EndScene"))
local Scene = require(Shared:WaitForChild("DeathScene"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Sound = require(Shared:WaitForChild("SceneSound"))
local Ui = require(Shared:WaitForChild("Ui"))
local info = ReplicatedStorage:WaitForChild("RunInfo")
local player = Players.LocalPlayer
local HOLD = 14 -- столько секунд победа на экране, если её не закрыли раньше
local OPEN = 0.95

local function num(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (s:gsub("^ ", ""))
end

---------------------------------------------------------------- звук
local function cuesOf(o: any): {Sound.Cue}
	local list, P = Sound.cues()
	local T = if o.win then End.WIN else End.LOSE
	local d, c, b = T.dark, T.crack, T.boom
	P(0, "whoosh", 0.45, 0.75); P(0.05, "gust", 0.12, 1, 0, 0.8, 0, 0.4)
	if o.win then
		P(d, "gust", 0.1, 0.7, 0, 6, 0.8, 1.5, true)
		P(d + 0.1, "swing", 0.4, 0.75); P(d + 0.15, "chimes2", 0.35, 0.95, 1.3, 1.6, 0.3, 0.8, true); P(d + 0.35, "cloth", 0.25, 1.2, 0.2, 0.7, 0, 0.3)
		P(c + 0.05, "break", 0.6, 1.2, 0, nil, 0, 0.1, true); P(c + 0.1, "glass", 0.4, 1.2, 0.95, 0.9, 0, 0.4, true)
		P(c + 0.75, "triangle", 0.3, 0.85, 0, nil, 0, 0.1, true); P(3.2, "whoosh", 0.5, 1.15); P(3.25, "chimes2", 0.45, 1.25, 2.4, 0.7, 0.3, 0.2, true)
		P(b, "whomp", 0.5, 0.85); P(b, "triangle", 0.5, 1.1, 0, nil, 0, 0.1, true); P(b + 0.05, "chimes2", 0.45, 1, 1.3, 2.4, 0.05, 1.2, true)
	else
		P(d, "gust", 0.14, 0.55, 0, 8, 1, 2, true); P(d - 0.05, "sub", 0.45, 0.7, 0, nil, 0, 0.6); P(d + 0.05, "triangle", 0.2, 0.7, 0, nil, 0, 0.1, true)
		P(c - 0.3, "crack", 0.35, 1.1, 0, 0.35, 0, 0.15); P(c, "break", 0.85, 0.9, 0, nil, 0, 0.1, true); P(c + 0.05, "sub", 0.55, 0.6, 0, nil, 0, 1); P(c + 0.2, "glass", 0.3, 0.9, 0.95, 1.2, 0, 0.6, true)
	end
	for i = 1, #o.stats do P(T.stats + (i - 1) * End.STEP, "triangle", 0.13, (if o.win then 1.2 else 0.8) + i * 0.08, 0, 0.8, 0, 0.5, true) end
	return list
end

---------------------------------------------------------------- показ
local showing = 0
local pressed = false
local function show(o: any, left: number, sample: boolean)
	showing += 1
	local me = showing
	local ends = os.clock() + left
	local ready = false
	task.spawn(function() Scene.preload(End.PICTURES); ready = true end)
	Ui.closeAll()
	-- кто-то ещё досматривает собственную гибель, а кто-то только грузится
	local from = os.clock()
	while (player:GetAttribute("DeathScene") and os.clock() - from < 4) or (player:GetAttribute("LoaderDone") ~= true and os.clock() < ends) do task.wait() end
	if me ~= showing or ends - os.clock() < 3 then return end

	local g = Instance.new("ScreenGui"); g.Name = "EndScene"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 8400; g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g:SetAttribute("NoSkin", true)
	-- открыто окно (ViewCamera): курсор свободен, клики и клавиши в мир не проходят
	local shut = Instance.new("Frame"); shut.Size = UDim2.new(); shut.BackgroundTransparency = 1; shut:SetAttribute("Menu", true); shut.Parent = g
	local scene = End.new(g, o)
	local tap = Instance.new("TextButton"); tap.BackgroundTransparency = 1; tap.Text = ""; tap.Size = UDim2.fromScale(1, 1); tap.ZIndex = 30; tap.Parent = g
	pressed = false
	tap.Activated:Connect(function() pressed = true end)
	local hint = Ui.label(g, "", 18, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -16), Size = UDim2.fromOffset(240, 32), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(150, 170, 196), TextTransparency = 1, ZIndex = 31 })
	local kind = UserInputService.PreferredInput
	local go = if o.win and not sample then "Back to the Pole" else "Close"
	hint.Text = if kind == Enum.PreferredInput.KeyboardAndMouse then go .. "  ·  Enter" elseif kind == Enum.PreferredInput.Gamepad then go .. "  ·  Y" else "Tap to go back"
	g.Parent = player:WaitForChild("PlayerGui")

	local T = scene.T
	local cues, nextCue = cuesOf(o), 1
	table.sort(cues, function(x, y) return x.t < y.t end)
	local voices: {Sound.Voice} = {}
	local t, clock, waited, open = 0, 0, 0, 0
	local rush, closing, rang = false, false, false
	local born = os.clock()
	while me == showing and open < 1 do
		local dt = math.min(RunService.RenderStepped:Wait(), 0.05)
		clock += dt
		local was = t
		if pressed then
			pressed = false
			if t < T.full then rush = true elseif o.win or sample then closing = true end
		end
		if t >= T.full then rush = false end
		t += dt * (if rush then 7 else 1)
		if was < T.dark + 0.02 and t >= T.dark + 0.02 and waited < 2 and not ready then waited += dt; t = was end -- картинки ещё едут
		local state = info:GetAttribute("State")
		local gone = not sample and (player:GetAttribute("InLobby") == true or (state ~= "Finished" and state ~= "Failed"))
		if gone or (o.win and os.clock() - born > HOLD) or os.clock() > ends + (if sample then 0 else 25) then closing = true end
		if closing then
			if open == 0 then
				table.insert(voices, Sound.voice({ t = 0, n = "whoosh", v = 0.4, rate = 0.85, at = 0, fi = 0, fo = 0.1, wet = false }))
				shut.Visible, tap.Visible = false, false
			else shut.Visible = false end
			open += dt / OPEN
		else shut.Visible = true end
		local left = ends - os.clock()
		scene:draw(t, clock, left, math.min(1, open))
		while cues[nextCue] and cues[nextCue].t <= t do
			if not rush or cues[nextCue].t >= T.boom and cues[nextCue].t < T.title then table.insert(voices, Sound.voice(cues[nextCue])) end
			nextCue += 1
		end
		if o.win and not rang and t >= T.boom then rang = true; Sfx.play("Bell", nil, 0.7, 0.9); Sfx.play("SleighBells", nil, 0.5) end
		for i = #voices, 1, -1 do if not Sound.tend(voices[i]) then voices[i].a:Destroy(); table.remove(voices, i) end end
		Sfx.muffle(math.clamp(t / T.dark, 0, 1) * (1 - math.clamp(open * 1.4, 0, 1)) * (if o.win then 0.6 else 1))
		hint.TextTransparency = 1 - 0.8 * math.clamp((t - T.full) / 0.5, 0, 1) * (if closing or not (o.win or sample) then 0 else 1)
	end
	scene:destroy()
	if me == showing then Sfx.muffle(0) end
	for _, v in voices do v.a:Destroy() end
	-- победа: дальше на полюсе остаётся одна строка
	hint.Visible, shut.Visible, tap.Visible = false, false, false
	if o.win then
		local line = Ui.top(6)
		while me == showing and os.clock() < ends and (sample or info:GetAttribute("State") == "Finished") and not player:GetAttribute("InLobby") do
			line.Text = ("Back to the lobby in %d"):format(math.max(0, math.ceil(ends - os.clock())))
			line.Visible = true
			task.wait(0.2)
		end
		line:Destroy()
	end
	g:Destroy()
end
ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext"):WaitForChild("SkipScene").Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then pressed = true end
end)

local function results(r: any, sample: boolean)
	local mode = (Config.Modes :: any)[r.mode or "Medium"]
	local note = if r.record then "New best!" elseif mode.NoPole then ("best %s m"):format(num(r.best or 0)) elseif r.success then nil else ("of %s m"):format(num(r.totalDistance or Config.Track.FinishDistance))
	local team = r.team or {}
	show({
		win = r.success == true, gold = mode.NoPole == true, team = team,
		title = if r.success then "NORTH POLE REACHED!" elseif mode.NoPole then "ENDLESS RUN OVER" else "RUN OVER",
		reason = r.reason or (if #team > 1 then "You made it together" else "You made it to the top of the world"),
		next = if r.nextKm then ("Next goal: %d km  ·  +%d snowflakes"):format(r.nextKm, r.nextFlakes) else nil,
		stats = {
			{ word = "Distance", to = r.distance or 0, show = function(n: number) return num(n) .. " m" end, note = note, bright = r.record == true },
			{ word = "Camps", to = r.stages or 0, show = num },
			{ word = "Snowflakes", to = r.earned or 0, show = function(n: number) return "+" .. num(n) end, note = if r.mode and r.mode ~= "Medium" then ("%s x%.1f"):format(mode.Title, r.mul or 1) else nil },
			{ word = "Time", to = r.time or 0, show = function(n: number) return ("%d:%02d"):format(n // 60, n % 60) end },
		},
	}, if r.restartAt then r.restartAt - workspace:GetServerTimeNow() else 10, sample)
end
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RunResult").OnClientEvent:Connect(function(r: any)
	if not player:GetAttribute("InLobby") then results(r, false) end
end)

player:GetAttributeChangedSignal("ShowResults"):Connect(function()
	local what = player:GetAttribute("ShowResults")
	if what == nil then return end
	player:SetAttribute("ShowResults", nil)
	local won = what == "won"
	local team = {}
	for i, p in Players:GetPlayers() do table.insert(team, { name = p.DisplayName, out = not won and i % 2 == 1 }) end
	results({ success = won, reason = if won then nil else "Nobody has any lives left", stages = if won then 25 else 9, distance = if won then 100000 else 37420, record = not won,
		mode = "Medium", mul = 1, earned = if won then 640 else 185, time = if won then 4210 else 1534, team = team, nextKm = if won then nil else 40, nextFlakes = 60, restartAt = workspace:GetServerTimeNow() + (if won then 24 else 14) }, true)
end)

-- кольцо победы сцена гибели заранее не качает
task.spawn(function()
	while player:GetAttribute("InLobby") or not player.Character do task.wait(2) end
	task.wait(20)
	Scene.preload({ "ring" })
end)
