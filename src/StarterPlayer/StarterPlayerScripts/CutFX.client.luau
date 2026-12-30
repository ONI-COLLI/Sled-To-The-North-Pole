--!strict
-- Показывает катсцены у преград. Команду даёт CutService, сцены лежат в Shared/Cut*, герои — двойники самих игроков (Shared/Actors).
-- Экран закрывается рваным кругом, открывается уже в сцене, потом так же возвращается в игру. Enter, Y или касание — голос за пропуск:
-- один игрок пропускает сразу, в группе — когда нажали все (считает CutService).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("DeathScene"))
local Sound = require(Shared:WaitForChild("SceneSound"))
local Ui = require(Shared:WaitForChild("Ui"))
local SCENES: {[string]: any} = { Tunnel = require(Shared:WaitForChild("CutTunnel")) }
local Cut = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CutScene") :: RemoteEvent
local info = ReplicatedStorage:WaitForChild("RunInfo")
local player = Players.LocalPlayer
local K = Kit.kit
local SHUT, OPEN = 0.5, 0.6 -- круг закрылся; открылся
local KEEP = { Iris = true, DeathScene = true, EndScene = true, Loader = true, TeleportDark = true, CutScene = true }

---------------------------------------------------------------- дыра в завале: видна, пока сцену не показали
local lids: {[Model]: {BasePart}} = {}
local function hole(m: Model, on: boolean)
	local list = lids[m]
	if on and not list then
		list = {}
		for _, b in SCENES.Tunnel.lid(m) do for _, d in b:GetDescendants() do if d:IsA("BasePart") then table.insert(list :: {BasePart}, d) end end end
		lids[m] = list
	end
	for _, p in list or {} do p.LocalTransparencyModifier = if on then 1 else 0 end
	if not on then lids[m] = nil end
end
local function watch(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Kind") ~= "Tunnel" then return end
	local box = m:WaitForChild("Rubble", 30)
	if not box then return end
	m:GetAttributeChangedSignal("CutSkip"):Once(function() hole(m, false) end) -- сцены не будет: завал как завал
	local function look() if not m:GetAttribute("CutShown") and not m:GetAttribute("CutSkip") and not m:GetAttribute("Solved") then lids[m] = nil; hole(m, true) end end
	look()
	-- камни подгружаются по одному и могут уйти и вернуться уже видимыми
	local soon = false
	local c = box.DescendantAdded:Connect(function()
		if soon then return end
		soon = true
		task.delay(0.2, function() soon = false; if m.Parent then look() end end)
	end)
	m.Destroying:Once(function() c:Disconnect(); lids[m] = nil end)
end
CollectionService:GetInstanceAddedSignal("RoadTask"):Connect(watch)
for _, m in CollectionService:GetTagged("RoadTask") do task.spawn(watch, m) end

---------------------------------------------------------------- копии вещей
-- точная копия без правил игры: ни меток, ни скриптов, ни веса
local function copy(src: Instance): Model?
	local was = src.Archivable
	src.Archivable = true
	local m = src:Clone()
	src.Archivable = was
	if not m or not m:IsA("Model") then if m then m:Destroy() end return nil end
	m.Name = "Copy"
	local all = m:GetDescendants(); table.insert(all, m)
	for _, d in all do
		for _, t in CollectionService:GetTags(d) do CollectionService:RemoveTag(d, t) end
		for k in d:GetAttributes() do d:SetAttribute(k, nil) end
		if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then d.LocalTransparencyModifier = 0
		elseif d:IsA("BaseScript") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("AudioPlayer")
			or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("BodyMover") or d:IsA("Light") then d:Destroy() end
	end
	return m
end
local function props(): {Model}
	local list = {}
	for _, m in CollectionService:GetTagged("Prop") do if m:IsA("Model") and m:IsDescendantOf(workspace) then table.insert(list, m) end end
	return list
end

---------------------------------------------------------------- показ
local skipped, on = false, false
local voted, votes, viewers, scene_ = false, 0, 1, 0
local function press()
	if skipped or voted then return end
	if viewers <= 1 then skipped = true return end
	voted = true
	Cut:FireServer(scene_, "skip")
end
ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext"):WaitForChild("SkipScene").Pressed:Connect(function()
	if on and not UserInputService:GetFocusedTextBox() then press() end
end)
task.spawn(function()
	-- картинка круга и звуки — заранее, чтобы первая сцена не ждала
	Kit.preload({ "iris" }); Sound.preload()
end)

local function run(task_: Model, cast: {Player}, id: number, count: number)
	local scene = SCENES[tostring(task_:GetAttribute("Kind"))]
	local gate = task_:GetAttribute("Gate") :: CFrame?
	-- не время: своя гибель, итоги, загрузка
	if on or not scene or not gate or player:GetAttribute("InLobby") or player:GetAttribute("DeathScene") or player:GetAttribute("LoaderDone") ~= true or player:GetAttribute("CrashCam") then
		hole(task_, false); Cut:FireServer(id) return
	end
	on, skipped, voted, votes, viewers, scene_ = true, false, false, 0, count, id
	local camera = workspace.CurrentCamera
	local wasCam, wasFov = camera.CFrame, camera.FieldOfView
	local ghost = player:GetAttribute("SceneCam") == "watch"

	local g = Instance.new("ScreenGui"); g.Name = "CutScene"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 8300; g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g:SetAttribute("NoSkin", true)
	local grey = K.sheet(g, 2, Color3.fromRGB(176, 170, 164))
	local back = K.sheet(g, 10, K.NIGHT)
	local rim = K.newRim(g, 9)
	local words: {{any}} = {}
	local tap = Instance.new("TextButton"); tap.BackgroundTransparency = 1; tap.Text = ""; tap.Size = UDim2.fromScale(1, 1); tap.ZIndex = 20; tap.Parent = g
	-- мышью легко щёлкнуть случайно, поэтому пропускает только палец, и не сразу
	local shownAt = math.huge
	tap.Activated:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch and os.clock() - shownAt > 1 then press() end end)
	local hint = Ui.label(g, "", 18, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -16), Size = UDim2.fromOffset(340, 32), TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.25, ZIndex = 8, Visible = false })
	Ui.ink(hint)
	local kind = UserInputService.PreferredInput
	local how = if kind == Enum.PreferredInput.KeyboardAndMouse then "Enter" elseif kind == Enum.PreferredInput.Gamepad then "Y" else "Tap"
	local told = -1
	local function tell()
		local now = votes * 100 + viewers + (if voted then 0.5 else 0)
		if now == told then return end
		if told >= 0 then Ui.pop(hint, 1.2) end
		told = now
		hint.Text = if viewers <= 1 then "Skip  ·  " .. how elseif voted then ("Waiting for friends  ·  %d/%d"):format(math.max(1, votes), viewers) else ("Skip %d/%d  ·  %s"):format(votes, viewers, how)
	end
	tell()
	g.Parent = player:WaitForChild("PlayerGui")
	Ui.closeAll()

	---------------- мир на время сцены: настоящие тела, сани и вещи у преграды не видны
	local hidden: {[Instance]: any} = {}
	local parts: {any} = {}
	local was: {[Instance]: number} = {} -- какими они были: своё тело от первого лица уже спрятано
	local real: Model? = nil
	local function gather()
		parts = {}
		local list: {Instance} = {}
		for _, p in Players:GetPlayers() do if p.Character then table.insert(list, p.Character) end end
		local sled = workspace:FindFirstChild("Sled"); if sled then table.insert(list, sled) end
		for _, m in props() do if m == real or (m:GetPivot().Position - gate.Position).Magnitude < 90 then table.insert(list, m) end end
		-- оторванные детали, призраки, контуры и звери рядом
		for _, m in CollectionService:GetTagged("SledPartLoose") do if m:IsDescendantOf(workspace) then table.insert(list, m) end end
		for _, n in { "Ghosts", "Outlines" } do local f = workspace:FindFirstChild(n); if f then table.insert(list, f) end end
		local pack = workspace:FindFirstChild("Wolves")
		for _, m in (if pack then pack:GetChildren() else {}) :: {Instance} do if m:IsA("Model") and (m:GetPivot().Position - gate.Position).Magnitude < 170 then table.insert(list, m) end end
		for _, m in list do
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if was[d] == nil then was[d] = (d :: any).LocalTransparencyModifier end
					table.insert(parts, d)
				elseif (d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BillboardGui") or d:IsA("Fire") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Highlight")) and (d :: any).Enabled then
					hidden[d] = true; (d :: any).Enabled = false
				elseif d:IsA("Humanoid") and hidden[d] == nil then hidden[d] = d.DisplayDistanceType; d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
			end
		end
	end
	local screens: {[LayerCollector]: boolean} = {}
	local gathered = 0
	local shot, fov = wasCam, wasFov
	local staged = false
	local function hud(hide: boolean)
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if not pg then return end
		for _, s in pg:GetChildren() do
			if s:IsA("LayerCollector") and s.Enabled and not KEEP[s.Name] and hide then screens[s] = true; s.Enabled = false end
		end
	end
	local function stage()
		staged = true
		player:SetAttribute("SceneCam", "cut"); player:SetAttribute("FirstPerson", false)
		ProximityPromptService.Enabled = false
		RunService:BindToRenderStep("CutScene", Enum.RenderPriority.Camera.Value + 3, function()
			if player:GetAttribute("SceneCam") ~= "cut" then player:SetAttribute("SceneCam", "cut") end
			if player:GetAttribute("FirstPerson") ~= false then player:SetAttribute("FirstPerson", false) end
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = shot; camera.Focus = shot * CFrame.new(0, 0, -20); camera.FieldOfView = fov
		end)
		RunService:BindToRenderStep("CutSceneLast", Enum.RenderPriority.Last.Value + 1, function()
			UserInputService.MouseIconEnabled = false
			if os.clock() - gathered > 0.4 then gathered = os.clock(); gather() end
			for _, d in parts do d.LocalTransparencyModifier = 1 end
			hud(true)
		end)
	end
	local function unstage()
		if not staged then return end
		staged = false
		RunService:UnbindFromRenderStep("CutScene"); RunService:UnbindFromRenderStep("CutSceneLast")
		for d, v in was do (d :: any).LocalTransparencyModifier = v end
		for d, v in hidden do if d.Parent then if d:IsA("Humanoid") then d.DisplayDistanceType = v else (d :: any).Enabled = v end end end
		for s in screens do if s.Parent and (s.Name ~= "Spectate" or player:GetAttribute("Spectating")) then s.Enabled = true end end
		ProximityPromptService.Enabled = true
		camera.CFrame = wasCam; camera.FieldOfView = wasFov
		player:SetAttribute("SceneCam", if player:GetAttribute("Spectating") and not player.Character then "watch" else nil)
		if ghost and player.Character then player:SetAttribute("SceneCam", nil) end
	end

	---------------- что умеет сцена
	local box = Instance.new("Folder"); box.Name = "CutStage"; box.Parent = workspace
	local voices: {Sound.Voice} = {}
	local S: any = nil
	local ctx = {
		task = task_, gate = gate, box = box, copy = copy, props = props, cast = {} :: {any},
		shake = if player:GetAttribute("ShakeOff") then 0 else 1,
		hole = function(open: boolean) if (lids[task_] ~= nil) ~= open then hole(task_, open) end end,
		sound = function(n: string, v: number, rate: number?, at: number?, dur: number?, fi: number?, fo: number?)
			table.insert(voices, Sound.voice({ t = 0, n = n, v = v, rate = rate or 1, at = at or 0, dur = dur, fi = fi or 0, fo = fo or 0.05, wet = false }))
		end,
		say = function(man: any, text: string, secs: number, big: boolean?)
			if not man then return end
			local l = Ui.label(g, text, if big then 58 else 34, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(420, 80), ZIndex = 5, Rotation = if big then -5 else 0 })
			Ui.ink(l)
			Ui.pop(l, if big then 1.7 else 1.3)
			table.insert(words, { l = l, man = man, t = 0, len = secs })
		end,
	}
	for _, p in cast do if p.Character then table.insert(ctx.cast, { p = p, name = p.DisplayName, char = p.Character }) end end

	local function rimAt(k: number) local v = camera.ViewportSize; K.setRim(rim, back, k, v.X, v.Y, v.Y / 2) end
	-- бросить сцену: погиб, увезли в лобби, поездка кончилась, завал взорвали, сервер больше не ждёт
	local function lost(): boolean
		local s = info:GetAttribute("State")
		return player:GetAttribute("DeathScene") == true or player:GetAttribute("InLobby") == true or s == "Finished" or s == "Failed" or task_.Parent == nil or task_:GetAttribute("Solved") == true or not player:GetAttribute("InScene")
	end
	local ok, err = pcall(function()
		ctx.sound("whoosh", 0.4, 0.85, 0, nil, 0, 0.1)
		local k = 0
		while k < 1 do k += RunService.RenderStepped:Wait() / SHUT; rimAt(K.ease(math.min(1, k))) end
		stage()
		hint.Visible = true; shownAt = os.clock()
		-- завал в трёхстах шагах впереди: под чёрным экраном ждём, пока приедет
		-- (камней хотя бы два, и новые полсекунды не появляются)
		local from, seen, since = os.clock(), 0, os.clock()
		while os.clock() - from < 3 and (seen < 2 or os.clock() - since < 0.5) do
			local n = #scene.lid(task_)
			if n ~= seen then seen = n; since = os.clock() end
			task.wait(0.1)
		end
		hole(task_, false); hole(task_, true)
		S = scene.build(ctx)
		real = S.real
		gathered = 0
		local cues, nextCue = scene.cues(S), 1
		table.sort(cues, function(a, b) return a[1] < b[1] end)
		local t, cut, last = 0, true, 1
		local dust
		shot, fov, dust = scene.draw(S, 0, 1 / 60, true)
		-- под чёрным экраном мир у камеры успевает нарисоваться
		for _ = 1, 8 do RunService.RenderStepped:Wait() end
		ctx.sound("whoosh", 0.3, 1.1, 0, nil, 0, 0.1)
		local shut = 0 -- закрываемся: 0 … 1
		while shut < 1 do
			local dt = math.min(RunService.RenderStepped:Wait(), 0.05)
			t = scene.skip(S, t + dt)
			local now = 1
			for i, m in scene.MARKS do if t >= m then now = i end end
			cut = now ~= last; last = now
			while cues[nextCue] and cues[nextCue][1] <= t do
				if t - cues[nextCue][1] < 0.3 then cues[nextCue][2]() end
				nextCue += 1
			end
			if shut == 0 and (skipped or t >= scene.LEN or lost()) then ctx.sound("whoosh", 0.35, 0.95, 0, nil, 0, 0.1) end
			if shut > 0 or skipped or t >= scene.LEN or lost() then shut += dt / (if skipped then 0.32 else SHUT) end
			shot, fov, dust = scene.draw(S, t, dt, cut)
			grey.Visible = dust > 0.004; grey.BackgroundTransparency = 1 - dust
			rimAt(if shut > 0 then K.ease(math.min(1, shut)) else 1 - K.ease(math.min(1, t / OPEN)))
			for i = #words, 1, -1 do
				local w = words[i]
				w.t += dt
				local head = w.man.a.head or w.man.a.root
				local p, seen = shot:PointToObjectSpace(head.Position + Vector3.new(0, 1.3, 0)), true
				local v = camera.ViewportSize
				local h = math.tan(math.rad(fov) / 2)
				if p.Z > -0.5 then seen = false end
				if w.t > w.len or cut then w.l:Destroy(); table.remove(words, i) continue end
				w.l.Visible = seen
				w.l.Position = UDim2.fromOffset(v.X / 2 + p.X / -p.Z / h * v.Y / 2, math.max(90, v.Y / 2 - p.Y / -p.Z / h * v.Y / 2 - 6))
				w.l.TextTransparency = math.clamp((w.t - w.len + 0.2) / 0.2, 0, 1)
			end
			for i = #voices, 1, -1 do if not Sound.tend(voices[i]) then voices[i].a:Destroy(); table.remove(voices, i) end end
			tell()
			hint.TextTransparency = 0.25 + (if votes > 0 or voted then 0 else 0.75 * math.clamp((t - 5) / 1, 0, 1)) -- кто-то голосует: подсказка на виду
		end
	end)
	if not ok then warn("[CutFX] " .. tostring(err)) end
	pcall(function() if S then scene.destroy(S) end end)
	box:Destroy()
	hole(task_, false)
	grey.Visible, hint.Visible, tap.Visible = false, false, false
	for _, w in words do w.l:Destroy() end
	unstage()
	Cut:FireServer(id)
	local k = 0
	while k < 1 do
		k += RunService.RenderStepped:Wait() / OPEN
		rimAt(1 - K.ease(math.min(1, k)))
		for i = #voices, 1, -1 do if not Sound.tend(voices[i]) then voices[i].a:Destroy(); table.remove(voices, i) end end
	end
	for _, v in voices do v.a:Destroy() end
	g:Destroy()
	on = false
	-- сани ещё стоят: друзья досматривают
	local sled = workspace:FindFirstChild("Sled")
	if sled and sled:GetAttribute("InScene") then
		local line = Ui.top(6)
		line.Text = "Friends are still watching..."
		while sled.Parent and sled:GetAttribute("InScene") and not on do line.Visible = true; task.wait(0.15) end
		line:Destroy()
	end
end
Cut.OnClientEvent:Connect(function(m: any, cast: any, id: number, count: number?)
	if m == "votes" then
		if cast ~= scene_ then return end
		votes, viewers = id, count or 1
		if votes >= viewers then skipped = true end
	elseif typeof(m) == "Instance" and m:IsA("Model") and type(cast) == "table" then run(m, cast, id, count or 1)
	else Cut:FireServer(id) end
end)
