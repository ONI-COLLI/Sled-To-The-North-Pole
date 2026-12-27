--!strict
-- Поездка одного игрока: весь путь — часа три, поэтому её можно оставить в лагере и продолжить в другой день.
-- Правила: вышел в лагере — всё на месте. Вышел в дороге — снова в последнем лагере: потерянное потеряно, найденное после
-- лагеря пропало, и так не больше Config.Trip.Returns раз из одного лагеря. Замёрз насовсем или дошёл до полюса — поездка кончилась.
-- Поездка лежит в профиле её хозяина (DataService: Trip). Чья она, решает PartyService.tripOwner (атрибут workspace.TripOwner):
-- сейчас хозяин есть только у забега в одиночку, у группы записи нет.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local RunSave = require(script.Parent.RunSave)
local RunState = require(script.Parent.RunState)
local C = Config.Trip
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end

-- «Continue» в лобби: плашка (RejoinHud) и окно группы (PartyUI)
local remote = Instance.new("RemoteEvent"); remote.Name = "Trip"; remote.Parent = Remotes
remote.OnServerEvent:Connect(function(p: Player, what: any)
	if what ~= "go" or RunState.Kind == "Run" or not p:GetAttribute("InLobby") then return end
	if not RunState.StartTrip:Invoke(p) and p.Parent == Players then remote:FireClient(p, "stay") end
end)
if RunState.Kind == "Lobby" then return end

---------------------------------------------------------------- забег
local camp: RunSave.Save? = nil -- запись последнего лагеря: с ней сверяем то, что осталось в дороге
local mine = false    -- поездка в профиле — этого забега: только её можно стереть
local arrived = false -- в лагерь camp приехали сами, а не продолжили из него
local busy = false    -- поездку сейчас восстанавливаем
local closing = false -- сервер закрывает Roblox: это не выход
local exit: { p: Player, free: RunSave.Save, t: number }? = nil -- последний выход в дороге: запись без счёта

local function over(): boolean
	local st = RunState.get("State")
	return st == "Finished" or st == "Failed"
end
local function owner(): Player?
	local id = workspace:GetAttribute("TripOwner")
	local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	return if p and not p:GetAttribute("InLobby") then p else nil
end
local function isFrozen(p: Player): boolean
	local c = p.Character
	return RunState.cold[p.UserId] == true or (c ~= nil and c:GetAttribute("Frozen") == true)
end
local function erase(p: Player?)
	if p and mine and not RunState.tainted then
		DataService.setTrip(p, nil)
		DataService.saveNow(p)
	end
	camp, mine, arrived = nil, false, false
end

-- в лагере: как есть. left — игрок уходит
local function saveCamp(p: Player, left: boolean?): boolean
	if busy or RunState.tainted or over() then return false end
	local old = DataService.trip(p)
	local s = RunSave.snapshot()
	-- ушёл замёрзшим: это стоит запасного костра, а без него — всей поездки
	if left and not closing and isFrozen(p) then
		if s.LastFire then erase(p) return false end
		s.LastFire = true
	end
	s.Id = if camp then camp.Id else HttpService:GenerateGUID(false)
	s.Falls = if camp and camp.Stage == s.Stage then camp.Falls or 0 else 0 -- новый лагерь — счёт выходов заново
	if not DataService.setTrip(p, s) then return false end
	if not mine and old then notify(p, ("This trip replaced your old one (%.1f km)"):format(old.Meters / 1000), "info") end
	camp, mine = s, true
	return true
end
-- в дороге: лагерь минус потерянное. left — игрок уходит
local function saveRoad(p: Player, left: boolean)
	local was = camp
	if not was or busy or RunState.tainted or RunState.get("State") ~= "Riding" then return end
	local now = RunSave.snapshot()
	-- только въехали в лагерь и ещё не встали. Считаем от начала участка, а не от прошлой записи: иначе ползком
	-- «в лагере» можно быть всю дорогу
	if arrived and now.Stage == was.Stage and now.Meters - was.Start < C.Free then saveCamp(p, left) return end
	local s = RunSave.merge(was, now)
	if left and not closing then
		exit = { p = p, free = s, t = os.clock() } -- вдруг это Roblox закрывает сервер (BindToClose ниже)
		s = table.clone(s)
		s.Falls = (was.Falls or 0) + 1
		local frozen = isFrozen(p)
		if (frozen and now.LastFire) or s.Falls > C.Returns then erase(p) return end
		if frozen then s.LastFire = true end
		-- выход в дороге — как гибель: приз за путь без гибелей выходом не спасти
		s.Deaths = table.clone(s.Deaths or {})
		s.Deaths[tostring(p.UserId)] = (s.Deaths[tostring(p.UserId)] or 0) + 1
	end
	DataService.setTrip(p, s)
end

RunState.StageCompleted.Event:Connect(function(stage: number)
	local sec = RunState.sections[stage]
	local p = owner()
	if not p or not sec or not sec.campCF or over() or RunState.tainted then return end
	arrived = true
	local s = if saveCamp(p) then camp else nil
	task.spawn(function()
		if s and DataService.flush(p) then notify(p, ("Trip saved at %.1f km. You can leave here and continue any day"):format(s.Meters / 1000), "good")
		else notify(p, "Trip NOT saved: Roblox storage is not answering. Don't quit yet", "bad") end
	end)
end)
local was = RunState.get("State")
RunState.info:GetAttributeChangedSignal("State"):Connect(function()
	local st, before = RunState.get("State"), was
	was = st
	local p = owner()
	if over() then erase(p)
	elseif p and (st == "Camp" or (st == "Riding" and before == "Camp")) then
		if saveCamp(p) and st == "Riding" then DataService.saveNow(p) end
	end
end)
RunState.RunReset.Event:Connect(function() camp, mine, arrived, busy = nil, false, false, false end)
task.spawn(function()
	while true do
		task.wait(C.Every)
		local p = owner()
		if not p then continue end
		-- без отдельной записи в хранилище: её делает DataService раз в две минуты
		if RunState.get("State") == "Camp" then saveCamp(p) else saveRoad(p, false) end
	end
end)
-- Здесь ничего не ждём: DataService пишет профиль уходящего в следующем кадре
Players.PlayerRemoving:Connect(function(p: Player)
	if workspace:GetAttribute("TripOwner") ~= p.UserId or p:GetAttribute("InLobby") or over() then return end
	RunState.keepWarmth(p)
	if RunState.get("State") == "Camp" then saveCamp(p, true) else saveRoad(p, true) end
end)
game:BindToClose(function(why: Enum.CloseReason?)
	if why == Enum.CloseReason.ServerEmpty then return end
	closing = true
	-- игрока могли убрать раньше, чем сервер сказал, что закрывается
	if exit and os.clock() - exit.t < 20 and DataService.setTrip(exit.p, exit.free) then DataService.saveNow(exit.p) end
end)

---------------------------------------------------------------- продолжение
local function goOn(p: Player, id: any)
	busy = true
	notify(p, "Opening your trip...", "info")
	local t0 = os.clock()
	-- RunManager сам начинает забег при запуске сервера: до этого продолжать нечего
	while (not RunState.resume or not RunState.sled()) and os.clock() - t0 < 30 do task.wait(0.1) end
	RunState.resumed = RunState.resumed or 0 -- стартовые наборы не выдавать (PropService)
	while p.Parent == Players and p:GetAttribute("DataLoaded") == nil and os.clock() - t0 < 60 do task.wait(0.1) end
	local s = DataService.trip(p) :: RunSave.Save?
	if s and s.Id == id then
		camp, mine, arrived = s, true, false
		local good, done = pcall(RunSave.restore, p, s)
		if not good then warn("[Trip] " .. tostring(done)) end
		busy = false
		if good and done then
			local left = C.Returns - (s.Falls or 0)
			notify(p, if left > 0 then ("Quit only in a camp! On the road you can quit %d more"):format(left) .. (if left == 1 then " time" else " times")
				else "Quit only in a camp! Quit on the road now and the trip is lost", "warn")
			return
		end
	end
	-- запись не прочиталась или сани не собрались: новый забег вместо неё не начинаем, поездка цела и ждёт в лобби
	busy = true; camp, mine = nil, false
	while p.Parent == Players do
		notify(p, "Couldn't open your trip. It is safe: going back to the lobby", "warn")
		if RunState.Kind ~= "Run" then break end
		task.wait(3)
		if RunState.BackToLobby:Invoke() then break end
		task.wait(10)
	end
end
if RunState.Kind == "Studio" then
	RunState.Continue.Event:Connect(goOn)
else
	local function onPlayer(p: Player)
		local good, join = pcall(function() return p:GetJoinData() end)
		local data = good and join and join.TeleportData
		if type(data) == "table" and type(data.Trip) == "string" and data.Owner == p.UserId then goOn(p, data.Trip) end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
end
