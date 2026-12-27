--!strict
-- Вылетел из забега — можно вернуться. Сервер забега раз в EVERY секунд записывает в память Roblox (MemoryStore), где группа:
-- участок, местность, лом, детали саней и груз. Вошёл в лобби — спрашиваем, вернуться ли (RejoinHud). Если на том сервере ещё
-- кто-то есть, игрок просто приезжает к ним; если все вылетели и сервер закрылся, новый начинает с того же участка с теми же санями.
local CollectionService = game:GetService("CollectionService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local KEEP, EVERY = 40 * 60, 25 -- сколько секунд забег ждёт вылетевших
local CARGO = 16                 -- столько вещей с саней вернём
type Save = { Host: number?, People: number, Stage: number, Biome: string?, Meters: number, Scrap: number, Parts: {string}, Wear: {[string]: number}?, Fuel: number?, Cargo: {string}, At: number,
	Weld: {[string]: number}?, Up: {[string]: number}?, Own: {[string]: number}?, Deaths: {[string]: number}?, Cold: {[string]: boolean}?, LastFire: boolean?, Tainted: boolean?, Back: {[string]: number}? }

local ok, map = pcall(function() return MemoryStoreService:GetHashMap("Runs1") end)
if not ok then warn("[Rejoin] memory store unavailable: " .. tostring(map)) return end
local function put(key: string, value: any) return pcall(function() (map :: any):SetAsync(key, value, KEEP) end) end
local function read(key: string): any
	local good, v = pcall(function() return (map :: any):GetAsync(key) end)
	return if good then v else nil
end
local function forget(key: string) pcall(function() (map :: any):RemoveAsync(key) end) end

local remote = Instance.new("RemoteEvent"); remote.Name = "Rejoin"; remote.Parent = Remotes

---------------------------------------------------------------- что записать о забеге
-- таблицы по UserId: в записи ключи — строки, иначе JSON их теряет
local function pack(t: {[number]: any}): {[string]: any}
	local out = {}
	for id, v in t do out[tostring(id)] = v end
	return out
end
local function unpackTo(t: {[number]: any}, from: any)
	if type(from) ~= "table" then return end
	for id, v in from do
		local n = tonumber(id)
		if n then t[n] = v end
	end
end
local function snapshot(people: number): Save
	local sled = RunState.sled()
	local parts: {string}, cargo: {string} = {}, {}
	local wear: {[string]: number}, weld: {[string]: number} = {}, {}
	if sled then
		for name, v in sled:GetAttributes() do
			if string.sub(name, 1, 5) == "Slot_" and type(v) == "string" and v ~= "" then
				table.insert(parts, v)
				wear[v] = sled:GetAttribute("Wear_" .. string.sub(name, 6)) :: number?
				weld[v] = sled:GetAttribute("Weld_" .. string.sub(name, 6)) :: number?
			end
		end
		for _, m in CollectionService:GetTagged("Prop") do
			local id = m:GetAttribute("ItemId")
			-- в руках тоже: и у того, кто сейчас выходит (LeftAt ставит PropService). Дрова задачи не в счёт
			local mine = m:GetAttribute("Attached") or m:GetAttribute("Holder") or os.clock() - ((m:GetAttribute("LeftAt") :: number?) or -9) < 2
			if #cargo < CARGO and type(id) == "string" and mine and not m:GetAttribute("TaskWood") then
				table.insert(cargo, if id == "Axe" then "Axe " .. tostring(m:GetAttribute("Chops") or 0) else id)
			end
		end
	end
	local back = pack(RunState.back)
	for _, q in Players:GetPlayers() do
		local k = tostring(q.UserId)
		if not q:GetAttribute("InLobby") then back[k] = back[k] or math.max(Config.Run.ColdBack, (q:GetAttribute("Warmth") :: number?) or 100) end
	end
	local stage = (RunState.get("Stage") :: number?) or 1
	return { Back = back, Host = workspace:GetAttribute("PartyHost") :: number?, People = people, Stage = stage,
		Biome = if RunState.biomeId then RunState.biomeId(stage) else nil,
		Meters = math.floor((RunState.get("Distance") :: number?) or 0), Scrap = (RunState.get("Scrap") :: number?) or 0, Parts = parts, Wear = wear,
		Fuel = if sled then sled:GetAttribute("Fuel") :: number? else nil, Cargo = cargo, At = os.time(),
		Weld = weld, Up = table.clone(RunState.upgrades), Own = pack(RunState.own), Deaths = pack(RunState.deaths), Cold = pack(RunState.cold),
		LastFire = RunState.lastFire, Tainted = RunState.tainted }
end
-- новый сервер вместо закрывшегося: тот же участок, те же детали и груз
local function restore(p: Player, s: Save)
	if not RunState.resume(s.Stage, s.Biome, s.Meters) then return end
	-- стартовые вещи новых саней убираем сразу, пока их не разобрали: иначе выход и возврат дают новый топор, суп и полено
	local new = RunState.sled()
	if new then
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and (m:GetPivot().Position - new:GetPivot().Position).Magnitude < 40 then m:Destroy() end
		end
	end
	unpackTo(RunState.own, s.Own); unpackTo(RunState.deaths, s.Deaths); unpackTo(RunState.cold, s.Cold); unpackTo(RunState.back, s.Back)
	RunState.lastFire, RunState.tainted = s.LastFire == true, s.Tainted == true
	-- персонаж мог появиться раньше записи
	for _, q in Players:GetPlayers() do
		local back = RunState.back[q.UserId]
		if back and q.Character then
			RunState.back[q.UserId] = nil; RunState.cold[q.UserId] = nil
			q:SetAttribute("Warmth", back)
		end
	end
	local t0 = os.clock()
	while not RunState.sections[s.Stage] and os.clock() - t0 < 90 do task.wait(0.3) end
	task.wait(2)
	workspace:SetAttribute("DebugSled", "build") -- полозья и сиденья на месте
	task.wait(1)
	-- сразу на сани: игрок в это время ещё загружается, в руки ему ничего не дать
	local sled = RunState.sled()
	if sled then
		for _, id in s.Parts do
			pcall(SledLook.install, sled, id, { Wear = s.Wear and s.Wear[id] or 100, Fuel = s.Fuel, Weld = s.Weld and s.Weld[id] })
			task.wait(0.15)
		end
	end
	for id, level in s.Up or {} do
		for n = 1, level do if RunState.setUpgrade then RunState.setUpgrade(id, n) end end
	end
	RunState.set("Scrap", s.Scrap)
	local base = sled and sled.PrimaryPart
	if base then
		for i, item in s.Cargo do
			local id, chops = string.match(item, "^(%a+) ?(%d*)$")
			local m = RunState.MakeProp:Invoke(id, base.CFrame * CFrame.new(9 + (i % 4) * 2.5, 2, -6 + (i // 4) * 3))
			if m and chops ~= "" then m:SetAttribute("Chops", tonumber(chops)) end
		end
	end
	Remotes.Notify:FireAllClients(("Welcome back! The run goes on from %.1f km, your cargo lies by the sled"):format(s.Meters / 1000), "good")
end

---------------------------------------------------------------- сервер забега
local function over(): boolean
	local st = RunState.get("State")
	return st == "Finished" or st == "Failed"
end
if RunState.Kind == "Run" then
	local run: string? = nil
	local fresh = true
	local function onPlayer(p: Player)
		local good, join = pcall(function() return p:GetJoinData() end)
		local data = good and join and join.TeleportData
		local id = type(data) == "table" and data.Run
		if type(id) ~= "string" or #id > 60 then return end
		if not run then
			run = id
			local s = read("R_" .. id)
			if fresh and type(s) == "table" and s.Stage and (s.Stage > 1 or s.Meters > 300) then task.spawn(restore, p, s) end
			fresh = false
		end
		if id == run then put("P_" .. p.UserId, id) end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
	local function save(people: number)
		local id = run
		if not id then return end
		if over() then forget("R_" .. id) else put("R_" .. id, snapshot(people)) end
	end
	-- последние ушли, пока все стояли замёрзшими, а запасной костёр сгорел: это поражение, а не вылет
	local function lost(leaver: Player): boolean
		if not RunState.lastFire then return false end
		for _, q in Players:GetPlayers() do
			if q ~= leaver then return false end
		end
		return RunState.cold[leaver.UserId] == true or (leaver.Character ~= nil and leaver.Character:GetAttribute("Frozen") == true)
	end
	Players.PlayerRemoving:Connect(function(p)
		if over() then forget("P_" .. p.UserId) return end
		if lost(p) then
			forget("P_" .. p.UserId)
			if run then forget("R_" .. run) end
			return
		end
		if run then put("P_" .. p.UserId, run) end -- срок возврата идёт от выхода, а не от приезда
		if p.Character and p.Character:GetAttribute("Frozen") then RunState.cold[p.UserId] = true end
		RunState.keepWarmth(p)
		save(#Players:GetPlayers() - (if p.Parent == Players then 1 else 0))
	end)
	task.spawn(function()
		local n = 0
		while true do
			task.wait(EVERY)
			if RunState.get("State") ~= "Waiting" then save(#Players:GetPlayers()) end
			-- ключи игроков продлеваем раз в пять минут: сервер может закрыться и без выхода
			n += 1
			if n % 12 == 0 and run and not over() then
				for _, p in Players:GetPlayers() do put("P_" .. p.UserId, run) end
			end
		end
	end)
	return
end

---------------------------------------------------------------- лобби: предложить вернуться
local offers: {[Player]: string} = {}
local function offer(p: Player, id: string, s: Save)
	offers[p] = id
	remote:FireClient(p, "offer", s.Meters, s.People)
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
			restore(p, back)
		end
	end)
end
Players.PlayerRemoving:Connect(function(p) offers[p] = nil end)
remote.OnServerEvent:Connect(function(p: Player, what: any)
	local id = offers[p]
	if not id then return end
	offers[p] = nil
	if what ~= "go" then forget("P_" .. p.UserId) return end
	if RunState.Kind == "Studio" then Remotes.Notify:FireClient(p, "Teleport works only in the published game", "info") return end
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
