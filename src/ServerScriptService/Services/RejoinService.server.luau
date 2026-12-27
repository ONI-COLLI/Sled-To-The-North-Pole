--!strict
-- Как из лобби попасть в забег, который уже едет. Два случая:
-- 1) вылетел из забега, а друзья ещё там — можно вернуться к ним (ключ P_ игрока);
-- 2) хозяин продолжил поездку — тех, кто раньше ехал с ним, зовём присоединиться (ключ I_ игрока).
-- Сервер забега раз в EVERY секунд отмечается в памяти Roblox (MemoryStore, ключ R_ забега): где сани и сколько в них людей.
-- Пустой забег не ждёт никого: поездку хранит профиль хозяина (TripService), остальные приедут, когда он её продолжит.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local KEEP = 40 * 60          -- столько секунд вылетевший может вернуться
local EVERY, LIVE = 25, 150   -- как часто забег отмечается и через сколько без отметок его считают закрытым
local LOOK = 15               -- как часто лобби смотрит, не зовут ли игрока
type Live = { Meters: number, People: number, Max: number, Host: number?, Owner: number?, Name: string? }

local ok, map = pcall(function() return MemoryStoreService:GetHashMap("Runs3") end)
if not ok then warn("[Rejoin] memory store unavailable: " .. tostring(map)) return end
local function put(key: string, value: any, keep: number) pcall(function() (map :: any):SetAsync(key, value, keep) end) end
local function read(key: string): any
	local good, v = pcall(function() return (map :: any):GetAsync(key) end)
	return if good then v else nil
end
local function forget(key: string) pcall(function() (map :: any):RemoveAsync(key) end) end

local remote = Instance.new("RemoteEvent"); remote.Name = "Rejoin"; remote.Parent = Remotes

---------------------------------------------------------------- сервер забега
local function over(): boolean
	local st = RunState.get("State")
	return st == "Finished" or st == "Failed"
end
local function live(people: number): Live
	local id = workspace:GetAttribute("TripOwner")
	local owner = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	-- до выезда Distance ещё 0: сани стоят в начале участка
	local at = RunState.get(if RunState.get("State") == "Waiting" then "StartDist" else "Distance") :: number?
	return { Meters = math.floor(at or 0), People = people,
		Max = if type(id) == "number" and table.find(Config.Party.Admins, id) then Config.Party.AdminMax else Config.Party.Max,
		Host = workspace:GetAttribute("PartyHost") :: number?, Owner = id :: number?, Name = owner and owner.DisplayName }
end
if RunState.Kind == "Run" then
	local run: string? = nil
	local shut, pals = false, false -- хозяин закрыл группу: никого не зовём; «только друзья» — зовём только его друзей
	local isPal: {[number]: boolean} = {}
	local function mark(leaver: Player?)
		local id = run
		if not id then return end
		local n = 0
		for _, q in Players:GetPlayers() do if q ~= leaver then n += 1 end end
		if n == 0 or over() then forget("R_" .. id) else put("R_" .. id, live(n), LIVE) end
	end
	-- зовём попутчиков, которых здесь нет. Только пока хозяин сам в забеге
	local function invite()
		local id, owner = run, workspace:GetAttribute("TripOwner")
		local host = if type(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
		if not id or shut or over() or not RunState.tripId or not host then return end
		for user in table.clone(RunState.crew) do
			if Players:GetPlayerByUserId(user) then continue end
			if pals and isPal[user] == nil then
				local good, yes = pcall(function() return host:IsFriendsWithAsync(user) end)
				if good then isPal[user] = yes end
			end
			if not pals or isPal[user] then put("I_" .. user, id, LIVE) end
		end
	end
	local dead = false
	local function onPlayer(p: Player)
		local good, join = pcall(function() return p:GetJoinData() end)
		local data = good and join and join.TeleportData
		local id = type(data) == "table" and data.Run
		if type(id) ~= "string" or #id > 60 then return end
		-- ехали в забег, а его уже нет: все вышли или сервер упал, и Roblox поднял под тем же номером пустой. Новый забег здесь
		-- не начинаем: в первом же лагере он стёр бы поездку хозяина. At — когда уезжали из лобби: так ловим кнопку Reconnect
		local old = data.Back or (not data.Trip and type(data.At) == "number" and os.time() - data.At > 300)
		if old and not run then
			if dead then return end
			dead = true
			task.spawn(forget, "R_" .. id)
			task.wait(4) -- пусть загрузится и прочитает
			while not run and #Players:GetPlayers() > 0 do
				Remotes.Notify:FireAllClients("That run is already over. Going back to the lobby", "warn")
				RunState.BackToLobby:Invoke()
				task.wait(5)
			end
			dead = false
			return
		end
		if not run then run = id; shut, pals = data.Shut == true, data.Pals == true end
		if id == run then put("P_" .. p.UserId, id, KEEP); mark() end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
	Players.PlayerRemoving:Connect(function(p)
		local id = run
		if not id then return end
		if over() then forget("P_" .. p.UserId) return end
		task.spawn(mark, p)
		local left = 0
		for _, q in Players:GetPlayers() do if q ~= p then left += 1 end end
		if left == 0 then run = nil end -- вышли все: забега больше нет, даже если сервер ещё не закрылся
		put("P_" .. p.UserId, id, KEEP) -- срок возврата идёт от выхода, а не от приезда
	end)
	task.spawn(function()
		local n, called = 0, false
		while true do
			task.wait(EVERY)
			mark()
			-- поездка открылась — зовём сразу, а не на следующем круге
			if n % 3 == 0 or (RunState.tripId and not called) then invite(); called = RunState.tripId ~= nil end
			n += 1
			-- ключи игроков продлеваем раз в пять минут: сервер может закрыться и без выхода
			if n % 12 == 0 and run and not over() then
				for _, p in Players:GetPlayers() do put("P_" .. p.UserId, run, KEEP) end
			end
		end
	end)
	return
end

---------------------------------------------------------------- лобби: предложить вернуться или присоединиться
type Offer = { run: string, join: boolean }
local offers: {[Player]: Offer} = {}
local refused: {[Player]: {[string]: number}} = {} -- до какого времени (os.clock) этот забег не предлагать
local function denied(p: Player, run: string): boolean
	local list = refused[p]
	return list ~= nil and (list[run] or 0) > os.clock()
end
local function offer(p: Player, run: string, s: Live, join: boolean)
	offers[p] = { run = run, join = join }
	remote:FireClient(p, if join then "join" else "return", s.Meters, s.People, s.Name)
end
local function open(run: any, join: boolean): Live?
	local s = if type(run) == "string" then read("R_" .. run) else nil
	-- без хозяина (нет Name) присоединяться не зовём: лагеря там не записываются
	return if type(s) == "table" and (not join or (s.Name ~= nil and s.People < s.Max)) then s :: Live else nil
end
-- одно предложение за раз: вернуться важнее, чем присоединиться
local function look(p: Player)
	for _, join in { false, true } do
		local run = read((if join then "I_" else "P_") .. p.UserId)
		if type(run) ~= "string" or denied(p, run) then continue end
		local s = open(run, join)
		if p.Parent ~= Players then return end
		if s and not denied(p, run) then offer(p, run, s, join) return end -- могли отказаться, пока читали
	end
	if offers[p] then offers[p] = nil; remote:FireClient(p, "gone") end
end
if RunState.Kind == "Lobby" then
	local function onJoin(p: Player)
		while p.Parent == Players and p:GetAttribute("DataLoaded") == nil do task.wait(0.3) end
		while p.Parent == Players do
			look(p)
			task.wait(LOOK)
		end
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do task.spawn(onJoin, p) end
else
	-- проверка вида в Studio: workspace.DebugRejoin = "return" или "join"
	workspace:GetAttributeChangedSignal("DebugRejoin"):Connect(function()
		local what = workspace:GetAttribute("DebugRejoin")
		workspace:SetAttribute("DebugRejoin", nil)
		local p = Players:GetPlayers()[1]
		if p and (what == "return" or what == "join") then
			local s = live(2)
			s.Meters, s.Name = 47200, "Max"
			offer(p, "test", s, what == "join")
		end
	end)
end
Players.PlayerRemoving:Connect(function(p) offers[p] = nil; refused[p] = nil end)
local busy: {[Player]: boolean} = {}
Players.PlayerRemoving:Connect(function(p) busy[p] = nil end)
remote.OnServerEvent:Connect(function(p: Player, what: any)
	local o = offers[p]
	if not o or busy[p] then return end
	if what ~= "go" then
		offers[p] = nil
		refused[p] = refused[p] or {}
		refused[p][o.run] = if o.join then os.clock() + 180 else math.huge -- «Later»: позовём ещё раз
		remote:FireClient(p, "gone")
		if not o.join then forget("P_" .. p.UserId) end
		return
	end
	local function stay(why: string, gone: boolean?)
		busy[p] = nil
		RunState.QuitPad:Invoke(p, false)
		if p.Parent ~= Players then return end
		Remotes.Notify:FireClient(p, why, "warn")
		if gone then offers[p] = nil end
		remote:FireClient(p, if gone then "gone" else "stay")
	end
	if RunState.Kind == "Studio" then stay("Teleport works only in the published game", true) return end
	if not RunState.QuitPad:Invoke(p, true) then Remotes.Notify:FireClient(p, "Your group is already leaving", "warn"); remote:FireClient(p, "stay") return end
	busy[p] = true
	local s = open(o.run, o.join)
	if not s then stay(if o.join then "That trip is over or full" else "That run is already over", true) return end
	if not DataService.flush(p) then stay("Couldn't save your progress. Try again") return end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = o.run
	options:SetTeleportData({ Host = s.Host, Run = o.run, Owner = s.Owner, Back = true })
	local good, err = pcall(function() TeleportService:TeleportAsync(game.PlaceId, { p }, options) end)
	if not good then warn("[Rejoin] " .. tostring(err)); stay("Couldn't get you there. Try again") return end
	task.wait(Config.Party.TeleportTimeout)
	if p.Parent == Players then stay("Couldn't get you there. Try again") end
end)
