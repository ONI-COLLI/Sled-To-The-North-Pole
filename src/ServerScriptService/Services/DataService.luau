--!strict
-- Сохранение прогресса: Snowflakes, лучший этап, финиши, самый длинный полёт.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Monetization = require(script.Parent.MonetizationService)
local Stats = require(script.Parent.Stats)
local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)

local STORE_NAME = "PlayerData_v1"
local DEFAULT = { Snowflakes = 0, BestStage = 0, BestDistance = 0, Finishes = 0, LongestFlight = 0, Version = 2, EquippedSkin = "Classic", Class = "Rider", SledRole = "Basic" }
-- OwnedSkins: {[skinId] = true}; создаётся для каждого игрока отдельно (не делить одну таблицу)

local function syncSkins(p: Player, data: {[string]: any})
	local ids = {}
	for id in data.OwnedSkins do table.insert(ids, id) end
	p:SetAttribute("OwnedSkins", table.concat(ids, ","))
	p:SetAttribute("EquippedSkin", data.EquippedSkin)
	p:SetAttribute("Chimes", tonumber(data.Chimes) or 0) -- куранты новогоднего ивента
	local cls = {}
	for id in data.OwnedClasses do table.insert(cls, id) end
	p:SetAttribute("OwnedClasses", table.concat(cls, ","))
	p:SetAttribute("Class", data.Class)
	local rl = {}
	for id in data.OwnedSledRoles do table.insert(rl, id) end
	p:SetAttribute("OwnedSledRoles", table.concat(rl, ","))
	p:SetAttribute("SledRole", data.SledRole)
	local dec = {}
	for id in data.OwnedDecor do table.insert(dec, id) end
	p:SetAttribute("OwnedDecor", table.concat(dec, ","))
	local eq = {}
	for slot, id in data.Decor do table.insert(eq, slot .. ":" .. id) end
	p:SetAttribute("Decor", table.concat(eq, ","))
end

local DataService = {}
local profiles: {[Player]: {data: {[string]: any}, loaded: boolean, dirty: boolean}} = {}
local store: DataStore? = nil
do
	local ok, s = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
	if ok then store = s else warn("[DataService] DataStore unavailable: " .. tostring(s)) end
end

local function key(p: Player): string return "User_" .. p.UserId end

local function makeLeaderstats(p: Player, data: {[string]: any})
	local ls = Instance.new("Folder"); ls.Name = "leaderstats"
	local sf = Instance.new("IntValue"); sf.Name = "Snowflakes"; sf.Value = data.Snowflakes; sf.Parent = ls
	local bs = Instance.new("IntValue"); bs.Name = "Best Stage"; bs.Value = data.BestStage; bs.Parent = ls
	local bd = Instance.new("IntValue"); bd.Name = "Best m"; bd.Value = data.BestDistance or 0; bd.Parent = ls
	ls.Parent = p
end

local function syncLeaderstats(p: Player)
	local prof = profiles[p]
	local ls = p:FindFirstChild("leaderstats")
	if not prof or not ls then return end
	(ls:FindFirstChild("Snowflakes") :: IntValue).Value = prof.data.Snowflakes;
	(ls:FindFirstChild("Best Stage") :: IntValue).Value = prof.data.BestStage;
	(ls:FindFirstChild("Best m") :: IntValue).Value = prof.data.BestDistance or 0
	p:SetAttribute("Snowflakes", prof.data.Snowflakes)
	p:SetAttribute("Finishes", prof.data.Finishes or 0)
end

-- поездка игрока (TripService): data.Trip — запись RunSave или false, data.TripRev — её номер, растёт с каждой записью.
-- Таблицу Trip не меняем на месте, только целиком: save копирует профиль неглубоко
local function goodTrip(t: any): any
	return if type(t) == "table" and t.V == 1 and type(t.Stage) == "number" and type(t.Meters) == "number" and type(t.Parts) == "table" and type(t.Cargo) == "table" then t else nil
end
local function syncTrip(p: Player, data: {[string]: any})
	local t = goodTrip(data.Trip)
	p:SetAttribute("TripFalls", t and (t.Falls or 0))
	p:SetAttribute("TripMode", if not t then nil elseif (Config.Modes :: any)[t.Mode or ""] then t.Mode else "Medium") -- раньше TripM: по TripM окно перерисовывается
	p:SetAttribute("TripM", t and t.Meters)
	local names = {}
	for id, name in if t and type(t.Crew) == "table" then t.Crew else {} do
		if id ~= tostring(p.UserId) then table.insert(names, tostring(name)) end
	end
	table.sort(names)
	p:SetAttribute("TripCrew", if #names > 0 then table.concat(names, ", ") else nil)
end

-- запись игрока из хранилища поверх обычных значений; nil — хранилище не ответило
local function fetch(p: Player, tries: number): {[string]: any}?
	if not store then return nil end
	for attempt = 1, tries do
		local ok, res = pcall(function() return (store :: DataStore):GetAsync(key(p)) end)
		if ok then
			local data: {[string]: any} = table.clone(DEFAULT)
			if type(res) == "table" then for k, v in res do data[k] = v end end
			return data
		end
		warn(("[DataService] load attempt %d failed for %d: %s"):format(attempt, p.UserId, tostring(res)))
		if attempt < tries then task.wait(1.5 * attempt) end
	end
	return nil
end
-- привести запись в порядок. true — её пересчитали, и это надо сохранить; второе — сколько снежинок дали за оставшиеся колокольчики
local function tidy(data: {[string]: any}, loaded: boolean): (boolean, number)
	data.OwnedSkins = if type(data.OwnedSkins) == "table" then table.clone(data.OwnedSkins) else {}
	data.OwnedSkins.Classic = true
	if type(data.EquippedSkin) ~= "string" or not data.OwnedSkins[data.EquippedSkin] then data.EquippedSkin = "Classic" end
	data.OwnedClasses = if type(data.OwnedClasses) == "table" then table.clone(data.OwnedClasses) else {}
	data.OwnedClasses.Rider = true
	if type(data.Class) ~= "string" or not data.OwnedClasses[data.Class] then data.Class = "Rider" end
	data.OwnedSledRoles = if type(data.OwnedSledRoles) == "table" then table.clone(data.OwnedSledRoles) else {}
	data.OwnedSledRoles.Basic = true
	if type(data.SledRole) ~= "string" or not data.OwnedSledRoles[data.SledRole] then data.SledRole = "Basic" end
	-- украшения саней: OwnedDecor {[id] = true}, Decor {[слот] = id}
	data.OwnedDecor = if type(data.OwnedDecor) == "table" then table.clone(data.OwnedDecor) else {}
	data.Decor = if type(data.Decor) == "table" then table.clone(data.Decor) else {}
	for slot, id in data.Decor do
		if type(slot) ~= "string" or type(id) ~= "string" or not data.OwnedDecor[id] then data.Decor[slot] = nil end
	end
	-- 27.12 цены и награды стали примерно впятеро меньше: старые снежинки пересчитываем один раз
	local converted = false
	if loaded and (tonumber(data.Version) or 2) < 2 then
		data.Snowflakes = math.floor((tonumber(data.Snowflakes) or 0) / 5 + 0.5)
		data.Version = 2
		converted = true
	end
	-- праздник прошёл: колокольчики становятся снежинками, ничего не пропадает
	local swapped = 0
	local left = tonumber(data.Chimes) or 0
	if loaded and left > 0 and Season.over() then
		swapped = math.ceil(left / Config.NewYear.Flake)
		data.Snowflakes = (tonumber(data.Snowflakes) or 0) + swapped
		data.Chimes = 0
		converted = true
	end
	-- разовые награды за путь: {["10"] = true, Camp = true, Pole = true}
	data.Marks = if type(data.Marks) == "table" then table.clone(data.Marks) else {}
	return converted, swapped
end

local RETRY = 20
-- хранилище не ответило при входе. Пробуем прочитать запись ещё раз; заработанное за это время добавляем к ней. true — вышло
local function tellSwap(p: Player, n: number)
	if n <= 0 then return end
	task.delay(8, function() if p.Parent then ReplicatedStorage.Remotes.Notify:FireClient(p, ("The New Year is over: your gifts turned into %d snowflakes"):format(n), "good") end end)
end
local function merge(p: Player): boolean
	local prof = profiles[p]
	if not prof or prof.loaded then return false end
	local data = fetch(p, 1)
	-- пока ждали ответа, запись мог прочитать другой вызов: второй раз не складываем
	if not data or profiles[p] ~= prof or prof.loaded then return false end
	local _, swapped = tidy(data, true)
	local was = prof.data
	data.Snowflakes += was.Snowflakes
	data.Finishes = (data.Finishes or 0) + (was.Finishes or 0)
	if was.Chimes then data.Chimes = (tonumber(data.Chimes) or 0) + was.Chimes end
	for _, k in { "BestStage", "BestDistance", "LongestFlight" } do data[k] = math.max(data[k] or 0, was[k] or 0) end
	if was.RunMode then data.RunMode = was.RunMode end
	if type(was.PoleTrips) == "table" then
		local list = if type(data.PoleTrips) == "table" then table.clone(data.PoleTrips) else {}
		for _, id in was.PoleTrips do if not table.find(list, id) then table.insert(list, id) end end
		while #list > 10 do table.remove(list, 1) end
		data.PoleTrips = list
	end
	prof.data, prof.loaded, prof.dirty = data, true, true
	syncSkins(p, data)
	syncLeaderstats(p)
	syncTrip(p, data)
	p:SetAttribute("DataLoaded", true)
	tellSwap(p, swapped)
	return true
end
local function reload(p: Player)
	local prof = profiles[p]
	while true do
		task.wait(RETRY)
		if not p.Parent or profiles[p] ~= prof or prof.loaded then return end
		if merge(p) then
			ReplicatedStorage.Remotes.Notify:FireClient(p, "Your progress is loaded", "good")
			return
		end
	end
end
local function load(p: Player)
	local got = fetch(p, 5)
	if not p.Parent then return end
	local loaded = got ~= nil
	local data: {[string]: any} = got or table.clone(DEFAULT)
	local converted, swapped = tidy(data, loaded)
	tellSwap(p, swapped)
	profiles[p] = { data = data, loaded = loaded, dirty = converted }
	syncSkins(p, data)
	makeLeaderstats(p, data)
	syncLeaderstats(p)
	syncTrip(p, data)
	p:SetAttribute("DataLoaded", loaded)
	if not loaded then
		ReplicatedStorage.Remotes.Notify:FireClient(p, "Your progress didn't load yet. We keep trying", "warn")
		if store then task.spawn(reload, p) end
	end
end

local function save(p: Player)
	local prof = profiles[p]
	if not prof or not prof.loaded or not prof.dirty or not store then return end
	prof.dirty = false -- что изменится, пока идёт запись, сохранит следующий вызов
	local snapshot = table.clone(prof.data)
	snapshot.OwnedSkins = table.clone(prof.data.OwnedSkins)
	snapshot.OwnedClasses = table.clone(prof.data.OwnedClasses)
	snapshot.OwnedSledRoles = table.clone(prof.data.OwnedSledRoles)
	snapshot.OwnedDecor = table.clone(prof.data.OwnedDecor)
	snapshot.Decor = table.clone(prof.data.Decor)
	snapshot.Marks = table.clone(prof.data.Marks)
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(p), function(old)
			local merged = if type(old) == "table" then old else {}
			-- в хранилище поездка новее нашей: её уже забрал другой сервер, свою не пишем
			local late = (tonumber((merged :: any).TripRev) or 0) > (tonumber(snapshot.TripRev) or 0)
			for k, v in snapshot do
				if not (late and (k == "Trip" or k == "TripRev")) then merged[k] = v end
			end
			return merged, {p.UserId}
		end)
	end)
	if not ok then prof.dirty = true; warn("[DataService] save failed for " .. p.UserId .. ": " .. tostring(err)) end
end

-- сколько записей игрока сейчас идёт: flush ждёт уже начатые
local saving: {[Player]: number} = {}
local writing: {[Player]: boolean} = {}
local function saveWait(p: Player, tries: number?)
	saving[p] = (saving[p] or 0) + 1
	while writing[p] do task.wait(0.05) end -- по одной: старая запись не ляжет поверх новой
	writing[p] = true
	for n = 1, tries or 1 do
		save(p)
		local prof = profiles[p]
		if not prof or not prof.loaded or not prof.dirty or not store or n == (tries or 1) then break end
		task.wait(1.5 * n)
	end
	writing[p] = nil
	local n = (saving[p] or 1) - 1
	saving[p] = if n > 0 then n else nil
end

-- once — разовая награда: геймпасс x2 её не удваивает
function DataService.award(p: Player, amount: number, once: boolean?): number
	local prof = profiles[p]
	if not prof then return 0 end
	local final = math.floor((if not once and Monetization.hasDouble(p) then amount * 2 else amount) + 0.5)
	if not once then Monetization.owe(p, final) end
	prof.data.Snowflakes += final
	prof.dirty = true
	syncLeaderstats(p)
	return final
end

function DataService.recordStage(p: Player, stage: number)
	local prof = profiles[p]
	if not prof then return end
	if stage > prof.data.BestStage then prof.data.BestStage = stage; prof.dirty = true; syncLeaderstats(p) end
end

function DataService.recordDistance(p: Player, meters: number)
	local prof = profiles[p]
	if not prof then return end
	if meters > (prof.data.BestDistance or 0) then prof.data.BestDistance = meters; prof.dirty = true; syncLeaderstats(p) end
end

function DataService.bestStage(p: Player): number
	local prof = profiles[p]
	return if prof then prof.data.BestStage or 0 else 0
end

-- какой режим хозяин группы выбирал в прошлый раз
function DataService.runMode(p: Player): string
	local prof = profiles[p]
	local id = prof and prof.data.RunMode
	return if type(id) == "string" and (Config.Modes :: any)[id] then id else "Medium"
end
function DataService.setRunMode(p: Player, id: string)
	local prof = profiles[p]
	if prof and prof.data.RunMode ~= id then prof.data.RunMode = id; prof.dirty = true end
end
-- номер нового забега: от него зависит, какими будут преграды (TaskSites). Первый — 0, дальше по кругу
function DataService.nextSpin(p: Player): number
	local prof = profiles[p]
	if not prof then return math.random(0, 839) end
	local n = tonumber(prof.data.Spin) or 0
	prof.data.Spin = (n + 1) % 840; prof.dirty = true
	return n
end
function DataService.bestDistance(p: Player): number
	local prof = profiles[p]
	return if prof then tonumber(prof.data.BestDistance) or 0 else 0
end

function DataService.recordFinish(p: Player)
	local prof = profiles[p]
	if prof then prof.data.Finishes += 1; prof.dirty = true; p:SetAttribute("Finishes", prof.data.Finishes) end
end

-- новогодний ивент: довезённые подарки — валюта праздника (поле Chimes: раньше это были колокольчики), на них покупают вещи с Bells = true
function DataService.addChimes(p: Player, n: number, what: string?): number
	local prof = profiles[p]
	if not prof then return 0 end
	prof.data.Chimes = (tonumber(prof.data.Chimes) or 0) + n
	prof.dirty = true
	p:SetAttribute("Chimes", prof.data.Chimes)
	Stats.earned(p, n, prof.data.Chimes, what or "Midnight", "Bells")
	return prof.data.Chimes
end

-- разовая награда: true — игрок получает её впервые. Без загруженных данных не даём: она выдавалась бы каждый раз
function DataService.hasMark(p: Player, id: string): boolean
	local prof = profiles[p]
	return not prof or not prof.loaded or prof.data.Marks[id] == true
end
function DataService.takeMark(p: Player, id: string): boolean
	if DataService.hasMark(p, id) then return false end
	local prof = profiles[p]
	prof.data.Marks[id] = true
	prof.dirty = true
	return true
end

-- полюс за одну поездку — один раз: хозяин мог выйти в лагере, друзья доехать без него, а потом приехать снова с ним.
-- Таблицу меняем только целиком: save копирует профиль неглубоко
function DataService.poleOnce(p: Player, trip: string): boolean
	local prof = profiles[p]
	if not prof then return false end
	local list: {string} = if type(prof.data.PoleTrips) == "table" then table.clone(prof.data.PoleTrips) else {}
	if table.find(list, trip) then return false end
	table.insert(list, trip)
	while #list > 10 do table.remove(list, 1) end
	prof.data.PoleTrips = list
	prof.dirty = true
	return true
end

function DataService.recordFlight(p: Player, studs: number)
	local prof = profiles[p]
	if prof and studs > prof.data.LongestFlight then prof.data.LongestFlight = studs; prof.dirty = true end
end

function DataService.saveNow(p: Player) task.spawn(saveWait, p) end

-- записать и дождаться: перед переездом на другой сервер, который прочитает эти данные заново.
-- false — записать не вышло, уезжать нельзя: потерялись бы покупки
function DataService.flush(p: Player): boolean
	local prof = profiles[p]
	if prof and prof.dirty and not prof.loaded then merge(p) end -- заработал, пока хранилище молчало: последняя попытка
	if not prof or not prof.loaded or not store then return true end -- сохранять нечего или нечем
	for _ = 1, 3 do
		while saving[p] do task.wait(0.1) end
		if not prof.dirty then return true end
		saveWait(p)
	end
	return not prof.dirty
end

---------------------------------------------------------------- поездка
function DataService.trip(p: Player): any
	local prof = profiles[p]
	return if prof then goodTrip(prof.data.Trip) else nil
end
-- запомнить (nil — стереть). В хранилище попадёт со следующей записью профиля.
-- Чужая поездка на месте старой начинает новую тысячу номеров: опоздавшая запись прежнего сервера её не перебьёт
function DataService.setTrip(p: Player, trip: any): boolean
	local prof = profiles[p]
	-- без загруженных данных в игре не пишем; в Studio без доступа к хранилищу хватит памяти
	if not prof or not (prof.loaded or game:GetService("RunService"):IsStudio()) then return false end
	local rev = tonumber(prof.data.TripRev) or 0
	local was = goodTrip(prof.data.Trip)
	prof.data.TripRev = if trip and not (was and was.Id == trip.Id) then (rev // 1000 + 1) * 1000 else rev + 1
	prof.data.Trip = trip or false
	prof.dirty = true
	syncTrip(p, prof.data)
	return true
end
-- перед отъездом в поездку: читаем её из хранилища заново (прежний сервер мог записать её позже, чем лобби загрузило профиль)
-- и забираем себе. false — хранилище не ответило
function DataService.claimTrip(p: Player): (boolean, any)
	local prof = profiles[p]
	if not prof then return false, nil end
	if not prof.loaded or not store then return game:GetService("RunService"):IsStudio(), goodTrip(prof.data.Trip) end
	local got: any, rev = nil, 0
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key(p), function(old)
			local live: any = if type(old) == "table" then old else {}
			local a, b = tonumber(live.TripRev) or 0, tonumber(prof.data.TripRev) or 0
			got = goodTrip(if a >= b then live.Trip else prof.data.Trip)
			rev = math.max(a, b)
			if not got then return nil end -- забирать нечего: запись не трогаем
			rev = (rev // 1000 + 1) * 1000
			live.Trip, live.TripRev = got, rev
			return live, {p.UserId}
		end)
	end)
	if not ok then warn("[DataService] trip claim failed for " .. p.UserId .. ": " .. tostring(err)) return false, nil end
	prof.data.Trip, prof.data.TripRev = got or false, rev
	syncTrip(p, prof.data)
	return true, got
end

function DataService.isLoaded(p: Player): boolean
	local prof = profiles[p]
	return prof ~= nil and prof.loaded
end

function DataService.equippedSkin(p: Player): string
	local prof = profiles[p]
	return if prof then prof.data.EquippedSkin else "Classic"
end

-- покупка за ❄ (скин или класс): списываем, сразу надеваем и сохраняем. bells — цена в новогодних колокольчиках
local function buyItem(p: Player, ownedField: string, equipField: string, id: string, price: number, bells: boolean?): (boolean, string)
	local prof = profiles[p]
	if not prof or not prof.loaded then return false, "Progress isn't loaded, try again later" end
	if prof.data[ownedField][id] then return false, "Already owned" end
	local coin = if bells then "Chimes" else "Snowflakes"
	local have = tonumber(prof.data[coin]) or 0
	if have < price then return false, ("Need %d %s (you have %d)"):format(price, if bells then "🎁" else "❄", have) end
	prof.data[coin] = have - price
	prof.data[ownedField][id] = true
	prof.data[equipField] = id
	prof.dirty = true
	Stats.spent(p, price, prof.data[coin], id, if bells then "Bells" else nil)
	syncLeaderstats(p)
	syncSkins(p, prof.data)
	task.spawn(saveWait, p)
	return true, "Bought"
end

local function equipItem(p: Player, ownedField: string, equipField: string, id: string): (boolean, string)
	local prof = profiles[p]
	if not prof then return false, "Progress isn't loaded" end
	if not prof.data[ownedField][id] then return false, "You don't own this yet" end
	prof.data[equipField] = id
	prof.dirty = true
	syncSkins(p, prof.data)
	return true, "Equipped"
end

function DataService.buySkin(p: Player, id: string, price: number, bells: boolean?): (boolean, string) return buyItem(p, "OwnedSkins", "EquippedSkin", id, price, bells) end
function DataService.equipSkin(p: Player, id: string): (boolean, string) return equipItem(p, "OwnedSkins", "EquippedSkin", id) end
function DataService.buyClass(p: Player, id: string, price: number, bells: boolean?): (boolean, string) return buyItem(p, "OwnedClasses", "Class", id, price, bells) end
function DataService.sledRole(p: Player): string
	local prof = profiles[p]
	return if prof then prof.data.SledRole else "Basic"
end
function DataService.buySledRole(p: Player, id: string, price: number, bells: boolean?): (boolean, string) return buyItem(p, "OwnedSledRoles", "SledRole", id, price, bells) end
function DataService.equipSledRole(p: Player, id: string): (boolean, string) return equipItem(p, "OwnedSledRoles", "SledRole", id) end
function DataService.equipClass(p: Player, id: string): (boolean, string) return equipItem(p, "OwnedClasses", "Class", id) end

-- украшения: покупка сразу ставит в слот; повторное нажатие на надетое снимает
function DataService.decorOf(p: Player): {[string]: string}
	local prof = profiles[p]
	return if prof then table.clone(prof.data.Decor) else {}
end
function DataService.buyDecor(p: Player, id: string, slot: string, price: number): (boolean, string)
	local prof = profiles[p]
	if not prof or not prof.loaded then return false, "Progress isn't loaded, try again later" end
	if prof.data.OwnedDecor[id] then return false, "Already owned" end
	if prof.data.Snowflakes < price then return false, ("Need %d ❄ (you have %d)"):format(price, prof.data.Snowflakes) end
	prof.data.Snowflakes -= price
	prof.data.OwnedDecor[id] = true
	prof.data.Decor[slot] = id
	prof.dirty = true
	Stats.spent(p, price, prof.data.Snowflakes, id)
	syncLeaderstats(p)
	syncSkins(p, prof.data)
	task.spawn(saveWait, p)
	return true, "Bought"
end
function DataService.equipDecor(p: Player, id: string?, slot: string): (boolean, string)
	local prof = profiles[p]
	if not prof then return false, "Progress isn't loaded" end
	if id and not prof.data.OwnedDecor[id] then return false, "You don't own this yet" end
	prof.data.Decor[slot] = id
	prof.dirty = true
	syncSkins(p, prof.data)
	return true, if id then "Equipped" else "Removed"
end

-- игрок уходит или сервер закрывается. saving держим и на время чтения: BindToClose ждёт по нему
local function saveLast(p: Player)
	saving[p] = (saving[p] or 0) + 1
	local prof = profiles[p]
	if prof and prof.dirty and not prof.loaded then merge(p) end
	saveWait(p, 4)
	local n = (saving[p] or 1) - 1
	saving[p] = if n > 0 then n else nil
end

Players.PlayerAdded:Connect(load)
for _, p in Players:GetPlayers() do task.spawn(load, p) end
Players.PlayerRemoving:Connect(function(p)
	task.wait() -- RunManager при выходе ещё записывает рекорд: сначала он, потом сохранение
	saveLast(p) -- второй попытки потом не будет, а здесь запись поездки
	profiles[p] = nil
end)
game:BindToClose(function()
	local t0 = os.clock()
	for p in profiles do task.spawn(saveLast, p) end
	task.wait(1) -- PlayerRemoving начинает свои записи
	while next(saving) and os.clock() - t0 < 26 do task.wait(0.1) end -- Roblox даёт 30 секунд
end)
task.spawn(function()
	while true do
		task.wait(120)
		for p in profiles do task.spawn(saveWait, p) end
	end
end)

return DataService
