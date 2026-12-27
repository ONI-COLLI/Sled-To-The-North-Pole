--!strict
-- Вылетел из забега — можно вернуться. Сервер забега раз в EVERY секунд записывает в память Roblox (MemoryStore), где группа:
-- участок, местность, лом, детали саней и груз. Вошёл в лобби — спрашиваем, вернуться ли (RejoinHud). Если на том сервере ещё
-- кто-то есть, игрок просто приезжает к ним; если все вылетели и сервер закрылся, новый начинает с того же участка с теми же санями.
-- Что записать и как вернуть — RunSave. Это только для групп: поездку одного игрока хранит TripService.
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local DataService = require(script.Parent.DataService)
local RunSave = require(script.Parent.RunSave)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local KEEP, EVERY = 40 * 60, 25 -- сколько секунд забег ждёт вылетевших
type Save = RunSave.Save

local ok, map = pcall(function() return MemoryStoreService:GetHashMap("Runs2") end)
if not ok then warn("[Rejoin] memory store unavailable: " .. tostring(map)) return end
local function put(key: string, value: any) return pcall(function() (map :: any):SetAsync(key, value, KEEP) end) end
local function read(key: string): any
	local good, v = pcall(function() return (map :: any):GetAsync(key) end)
	return if good then v else nil
end
local function forget(key: string) pcall(function() (map :: any):RemoveAsync(key) end) end

local remote = Instance.new("RemoteEvent"); remote.Name = "Rejoin"; remote.Parent = Remotes

local function snapshot(people: number): Save
	local s = RunSave.snapshot()
	s.Host, s.People = workspace:GetAttribute("PartyHost") :: number?, people
	return s
end

---------------------------------------------------------------- сервер забега
local function over(): boolean
	local st = RunState.get("State")
	return st == "Finished" or st == "Failed"
end
if RunState.Kind == "Run" then
	local run: string? = nil
	local function onPlayer(p: Player)
		local good, join = pcall(function() return p:GetJoinData() end)
		local data = good and join and join.TeleportData
		local id = type(data) == "table" and data.Run
		if type(id) ~= "string" or #id > 60 or data.Owner then return end -- Owner — едет один, это поездка (TripService)
		-- второй случай: все ушли, RunManager начал новый забег, а сервер ещё не закрылся
		if not run or (#Players:GetPlayers() == 1 and RunState.get("State") == "Waiting" and not RunState.resumed) then
			run = id
			local s = read("R_" .. id)
			if type(s) == "table" and s.Stage and (s.Stage > 1 or s.Meters > 300) then task.spawn(RunSave.restore, p, s) end
		end
		if id == run then put("P_" .. p.UserId, id) end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
	-- последние ушли, пока все стояли замёрзшими, а запасной костёр сгорел: это поражение, а не вылет
	local function lost(leaver: Player): boolean
		if not RunState.lastFire then return false end
		for _, q in Players:GetPlayers() do
			if q ~= leaver then return false end
		end
		return RunState.cold[leaver.UserId] == true or (leaver.Character ~= nil and leaver.Character:GetAttribute("Frozen") == true)
	end
	Players.PlayerRemoving:Connect(function(p)
		local id = run
		if not id then return end
		if over() then forget("P_" .. p.UserId) return end
		if lost(p) then forget("P_" .. p.UserId); forget("R_" .. id) return end
		if p.Character and p.Character:GetAttribute("Frozen") then RunState.cold[p.UserId] = true end
		RunState.keepWarmth(p)
		-- сначала снимок, потом ожидание: без игроков RunManager через миг начнёт новый забег.
		-- На старте (и пока забег восстанавливают) записывать нечего: прежняя запись полнее
		local s = if RunState.get("State") ~= "Waiting" then snapshot(#Players:GetPlayers() - (if p.Parent == Players then 1 else 0)) else nil
		if s then put("R_" .. id, s) end
		put("P_" .. p.UserId, id) -- срок возврата идёт от выхода, а не от приезда
	end)
	task.spawn(function()
		local n = 0
		while true do
			task.wait(EVERY)
			local id = run
			if not id then continue end
			if over() then forget("R_" .. id)
			elseif RunState.get("State") ~= "Waiting" and #Players:GetPlayers() > 0 then put("R_" .. id, snapshot(#Players:GetPlayers())) end
			-- ключи игроков продлеваем раз в пять минут: сервер может закрыться и без выхода
			n += 1
			if n % 12 == 0 and not over() then
				for _, p in Players:GetPlayers() do put("P_" .. p.UserId, id) end
			end
		end
	end)
	return
end

---------------------------------------------------------------- лобби: предложить вернуться
local offers: {[Player]: string} = {}
local function offer(p: Player, id: string, s: Save)
	offers[p] = id
	remote:FireClient(p, "offer", s.Meters, s.People or 0)
end
local function onJoin(p: Player)
	local id = read("P_" .. p.UserId)
	local s = type(id) == "string" and read("R_" .. id)
	if type(s) ~= "table" or p.Parent ~= Players then return end
	while p.Parent == Players and p:GetAttribute("DataLoaded") == nil do task.wait(0.3) end
	offer(p, id, s :: Save)
end
if RunState.Kind == "Lobby" then
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do task.spawn(onJoin, p) end
else
	-- проверка в Studio: workspace.DebugRejoin = "offer" — показать окно, "save" — записать и начать заново с того же места
	workspace:GetAttributeChangedSignal("DebugRejoin"):Connect(function()
		local what = workspace:GetAttribute("DebugRejoin")
		workspace:SetAttribute("DebugRejoin", nil)
		local p = Players:GetPlayers()[1]
		if what == "offer" then offer(p, "test", snapshot(2))
		elseif what == "save" then
			local s = snapshot(0)
			print("[Rejoin] запись:", put("R_test", s), "чтение:", type(read("R_test")))
			local back = read("R_test") or s
			RunState.admin.restart()
			task.wait(1)
			RunSave.restore(p, back)
		end
	end)
end
Players.PlayerRemoving:Connect(function(p) offers[p] = nil end)
remote.OnServerEvent:Connect(function(p: Player, what: any)
	local id = offers[p]
	if not id then return end
	offers[p] = nil
	if what ~= "go" then forget("P_" .. p.UserId) return end
	if RunState.Kind == "Studio" then Remotes.Notify:FireClient(p, "Teleport works only in the published game", "info"); remote:FireClient(p, "gone") return end
	local s = read("R_" .. id)
	if type(s) ~= "table" then Remotes.Notify:FireClient(p, "That run is already over", "warn"); remote:FireClient(p, "gone") return end
	if not DataService.flush(p) then Remotes.Notify:FireClient(p, "Couldn't save your progress. Try again", "warn"); offer(p, id, s) return end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = id
	options:SetTeleportData({ Host = s.Host, Run = id })
	local good, err = pcall(function() TeleportService:TeleportAsync(game.PlaceId, { p }, options) end)
	if not good then
		warn("[Rejoin] " .. tostring(err))
		Remotes.Notify:FireClient(p, "Couldn't get you back. Try again", "warn")
		offer(p, id, s)
	end
end)
