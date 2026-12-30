--!strict
-- Запись забега и возврат к ней: поездка ждёт в лагере сколько угодно, лежит в профиле хозяина группы (TripService).
-- Записывается всё, что иначе терялось или выдавалось заново бесплатно: чем и как собраны сани, износ, полупустые
-- патроны и еда, настоящие метры, часы, страницы дневника, какие места и задачи уже были.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local C = Config.Trip
local PARTS = Config.Parts :: {[string]: any}
local KIT = Config.Kit.Items :: {[string]: any}

local RunSave = {}

-- деталь саней. In: Slot — стоит (парная — обе), Half — одна из пары, Kit — полоз или сиденье из набора,
-- Spare — запасная: привязана грузом, в руках или лежит у саней. W — прочность, Q — качество, Weld — сколько приварено
export type Part = { Id: string, In: string, W: number?, Q: number?, Weld: number?, Fuel: number?, Side: number? }
export type Save = {
	V: number, At: number, Stage: number, Biome: string?,
	Mode: string?, -- режим забега (Config.Modes); в старых записях нет — Medium
	Start: number,  -- с какого метра начинается участок Stage
	Meters: number, -- где были сани
	Far: number,    -- самое дальнее место: за эти десятки км снежинки уже платили
	Scrap: number, Parts: {Part}, Cargo: {string}, Up: {[string]: number},
	Own: {[string]: number}, Deaths: {[string]: number}, Cold: {[string]: boolean}, Back: {[string]: number},
	LastFire: boolean, Tainted: boolean, Clock: number, Pages: number,
	Bio: {string}?, Done: {string}?, Block: number?,
	Spin: number?, -- номер забега: какие дома и тропы у преград (TaskSites)
	Crew: {[string]: string}?,   -- попутчики: UserId -> имя
	Down: {[string]: number}?, -- потраченные жизни
	Id: string?, Falls: number?, -- какая поездка и сколько раз из неё вышли в дороге
}

-- у вещи не больше одного такого числа: удары топора, патроны, глотки, сколько гореть
local COUNTS = { "Chops", "Ammo", "Rounds", "Sips", "Burn", "Code" }

-- число для записи: два знака; NaN и бесконечность в хранилище не пишутся
local function num(v: any): number?
	if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then return nil end
	return math.floor(v * 100 + 0.5) / 100
end
-- таблицы по UserId: в записи ключи — строки, иначе JSON их теряет
local function pack(t: {[number]: any}): {[string]: any}
	local out = {}
	for id, v in t do out[tostring(id)] = if type(v) == "number" then num(v) else v end
	return out
end
local function unpackTo(t: {[number]: any}, from: any)
	if type(from) ~= "table" then return end
	for id, v in from do
		local n = tonumber(id)
		if n then t[n] = v end
	end
end

---------------------------------------------------------------- запись
local function near(m: Instance, base: BasePart): boolean
	return m:IsA("Model") and m:IsDescendantOf(workspace) and (m:GetPivot().Position - base.Position).Magnitude < C.Near
end
-- прицеп отцепили и уехали: деталь ещё числится на санях, но с ними её нет
local function leftTrailer(sled: Model, base: BasePart): boolean
	if sled:GetAttribute("TrailerHitched") ~= false then return false end
	local body = sled:FindFirstChild("TrailerBody", true)
	return body ~= nil and body:IsA("BasePart") and (body.Position - base.Position).Magnitude > 250
end

local function partsOf(sled: Model, base: BasePart, only: boolean?): {Part} -- only: без лежащего вокруг
	local out: {Part} = {}
	for slot, id in SledLook.installed(sled) do
		if slot == "Hitch" and leftTrailer(sled, base) then continue end
		table.insert(out, { Id = id, In = "Slot", W = num(sled:GetAttribute("Wear_" .. slot)), Q = num(sled:GetAttribute("Q_" .. slot)),
			Weld = num(sled:GetAttribute("Weld_" .. slot)), Fuel = if slot == "Engine" then num(sled:GetAttribute("Fuel")) else nil })
	end
	for _, slot in { "Runners", "Lights", "Sides" } do
		local id, h, side = SledLook.half(sled, slot)
		if id then table.insert(out, { Id = id, In = "Half", W = num(h.Wear), Q = num(h.Q), Weld = h.Weld, Side = side }) end
	end
	for kind in KIT do
		if sled:GetAttribute("KitIn_" .. kind) then
			table.insert(out, { Id = kind, In = "Kit", W = num(sled:GetAttribute("KitHP_" .. kind)), Q = num(sled:GetAttribute("KitQ_" .. kind)),
				Weld = if sled:GetAttribute("KitWeld_" .. kind) then 1 else nil })
		end
	end
	-- запасные: везут, несут или бросили у саней. Чужие находки, которых никто не трогал, не в счёт
	for _, m in CollectionService:GetTagged("SledPartLoose") do
		local kind = m:GetAttribute("KitPart")
		local id = kind or m:GetAttribute("PartId")
		local ours = m:GetAttribute("Strapped") or m:GetAttribute("Carrier")
			or (near(m, base) and (kind or m:GetAttribute("Seen") or m:GetAttribute("Torn")))
		if type(id) == "string" and ours and (not only or m:GetAttribute("Strapped")) then
			table.insert(out, { Id = id, In = "Spare", W = num(m:GetAttribute("Wear")), Q = num(m:GetAttribute("Q")), Fuel = num(m:GetAttribute("Fuel")) })
		end
	end
	return out
end

local function cargoOf(sled: Model, base: BasePart): {string}
	local mine: {string}, close: {string} = {}, {}
	local away = leftTrailer(sled, base)
	for _, m in CollectionService:GetTagged("Prop") do
		local id = m:GetAttribute("ItemId")
		-- дрова задачи не в счёт; подарки сохраняет только лагерь (GiftService), иначе за один платили бы дважды
		if type(id) ~= "string" or m:GetAttribute("TaskWood") or CollectionService:HasTag(m, "Gift") or (away and m:GetAttribute("OnTrailer")) then continue end
		local n: number? = nil
		for _, a in COUNTS do n = n or num(m:GetAttribute(a)) end
		local line = if n then ("%s %g"):format(id, n) else id
		-- в руках тоже: и у того, кто сейчас выходит (LeftAt ставит PropService)
		if m:GetAttribute("Attached") or m:GetAttribute("Holder") or os.clock() - ((m:GetAttribute("LeftAt") :: number?) or -9) < 2 then table.insert(mine, line)
		elseif near(m, base) then table.insert(close, line) end
	end
	for _, line in close do table.insert(mine, line) end -- лежащее рядом — если хватит места
	while #mine > C.Cargo do table.remove(mine) end
	return mine
end

-- вещи из записи — на сани
local function splitItem(line: string): (string?, number?)
	local id, n = string.match(line, "^(%a+) ?([%d%.]*)$")
	return id :: string?, tonumber(n)
end
local function stow(base: BasePart, cargo: {string})
	for i, line in cargo do
		local id, n = splitItem(line)
		local m = if id then RunState.MakeProp:Invoke(id, base.CFrame * CFrame.new(9 + (i % 4) * 2.5, 2, -6 + (i // 4 % 6) * 3)) else nil
		if not m then continue end
		for _, a in COUNTS do
			if n and m:GetAttribute(a) ~= nil then m:SetAttribute(a, n) break end
		end
		RunState.StowProp:Invoke(m) -- нет места на санях — лежит рядом
	end
end
-- что стоит и привязано на самих санях: сани могли пропасть (сбой физики), и RunManager собирает их заново
function RunSave.sledNow(sled: Model, base: BasePart): ({Part}, {string})
	local cargo: {string} = {}
	for _, m in CollectionService:GetTagged("Prop") do
		local id = m:GetAttribute("ItemId")
		if type(id) ~= "string" or not m:GetAttribute("Attached") or not m:IsDescendantOf(sled) or CollectionService:HasTag(m, "Gift") then continue end
		local n: number? = nil
		for _, a in COUNTS do n = n or num(m:GetAttribute(a)) end
		table.insert(cargo, if n then ("%s %g"):format(id, n) else id)
	end
	return partsOf(sled, base, true), cargo
end
RunSave.stow = stow

local function clock(): number
	local at = (RunState.get("ClockAt") :: number?) or workspace:GetServerTimeNow()
	return (((RunState.get("ClockBase") :: number?) or 9) + ((RunState.get("ClockRate") :: number?) or 0) * (workspace:GetServerTimeNow() - at)) % 24
end

function RunSave.snapshot(): Save
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local back = pack(RunState.back)
	for _, q in Players:GetPlayers() do
		local k = tostring(q.UserId)
		if not q:GetAttribute("InLobby") then back[k] = back[k] or num(q:GetAttribute("Warmth")) or 100 end
	end
	-- продолжение начинается с лагеря: там никто не замерзает в первую же секунду
	for k, v in back do back[k] = math.max(Config.Run.ColdBack, v) end
	local stage = (RunState.get("Stage") :: number?) or 1
	local meters = math.floor((RunState.get("Distance") :: number?) or 0)
	local memo = if RunState.memo then RunState.memo() else {}
	return { V = 1, At = os.time(), Mode = RunState.modeId(), Stage = stage, Biome = if RunState.biomeId then RunState.biomeId(stage) else nil,
		Start = memo.Start or meters, Meters = meters, Far = math.max(memo.Far or meters, RunState.resumed or 0),
		Scrap = num(RunState.get("Scrap")) or 0,
		Parts = if sled and base then partsOf(sled, base) else {}, Cargo = if sled and base then cargoOf(sled, base) else {},
		Up = table.clone(RunState.upgrades), Own = pack(RunState.own), Deaths = pack(RunState.deaths), Down = pack(RunState.down), Cold = pack(RunState.cold), Back = back, Crew = pack(RunState.crew),
		LastFire = RunState.lastFire, Tainted = RunState.tainted, Clock = num(clock()) or 9, Pages = num(RunState.get("Pages")) or 0,
		Bio = memo.Bio, Done = memo.Done, Spin = memo.Spin, Block = memo.Block }
end

---------------------------------------------------------------- вышел в дороге
-- Назад в лагерь (was) с тем, что от него осталось (now): потерянное и потраченное не возвращается, найденное после
-- лагеря пропадает. Каждая вещь лагеря ищется среди нынешних; нашлась — берём худшее из двух состояний
local function low(a: number?, b: number?, full: number): number?
	local v = math.min(a or full, b or full)
	return if v >= full then nil else v
end
local function mergeParts(was: {Part}, now: {Part}): {Part}
	local function pair(p: Part): boolean
		local def = PARTS[p.Id]
		return p.In == "Slot" and type(def) == "table" and def.Pair ~= nil
	end
	-- где стоит: полозья набора и находки занимают одно место
	local function placeOf(p: Part): string?
		if p.In == "Spare" then return nil end
		local kit = KIT[p.Id]
		if kit then return if kit.Group == "Runners" then "Runners" else p.Id end
		local def = PARTS[p.Id]
		return if type(def) == "table" then def.Slot else nil
	end
	-- пара — это две штуки: одну могли потерять. Цельные полозья тоже держат обе стороны
	local pool: {Part} = {}
	for _, p in now do
		table.insert(pool, p)
		if pair(p) then table.insert(pool, p) end
	end
	local function take(id: string, place: string, side: number?): Part?
		local best: number?, score = nil, -1
		for i, p in pool do
			if p.Id ~= id then continue end
			local s = (if p.In == place then 2 else 0) + (if p.Side == side then 1 else 0)
			if s > score then best, score = i, s end
		end
		return if best then table.remove(pool, best) else nil
	end
	-- сначала каждая вещь лагеря ищет себя
	local first: {[number]: Part}, second: {[number]: Part} = {}, {}
	for i, p in was do
		local a = take(p.Id, p.In, p.Side)
		if a then first[i] = a end
		local b = if a and pair(p) then take(p.Id, p.In, p.Side) else nil
		if b then second[i] = b end
	end
	-- потом замены: свою сняли и бросили ради найденной. Найденная пропадёт, а своя вернётся — не целее той, что стояла
	for i = 1, #pool do
		local p = pool[i]
		if p.In == "Slot" and placeOf(p) == "Runners" and not pair(p) then table.insert(pool, p) end
	end
	local function instead(p: Part): Part?
		local place = placeOf(p)
		if not place then return nil end
		for i, q in pool do if placeOf(q) == place then return table.remove(pool, i) end end
		return nil
	end
	local out: {Part} = {}
	for i, p in was do
		local a = first[i] or instead(p)
		if not a then continue end
		local two = pair(p)
		local b = if two then second[i] or instead(p) else nil
		local n = table.clone(p)
		n.W = low(p.W, if b then math.min(a.W or 100, b.W or 100) else a.W, 100)
		n.Q = low(p.Q, if b then math.min(a.Q or 1, b.Q or 1) else a.Q, 1)
		if not first[i] then n.Weld = nil end
		if p.Fuel then n.Fuel = math.min(p.Fuel, a.Fuel or p.Fuel) end
		if two and not b then
			n.In = "Half"; n.Side = a.Side or 1
			n.Weld = if (p.Weld or 0) > 0 and (a.Weld or 0) > 0 then 1 else nil
		end
		table.insert(out, n)
	end
	return out
end
local function mergeCargo(was: {string}, now: {string}): {string}
	-- одинаковые вещи: самая полная с самой полной
	local function group(list: {string}): {[string]: {number}}
		local g: {[string]: {number}} = {}
		for _, line in list do
			local id, n = splitItem(line)
			if not id then continue end
			g[id] = g[id] or {}
			table.insert(g[id], n or -1)
		end
		for _, t in g do table.sort(t, function(a, b) return a > b end) end
		return g
	end
	local have = group(now)
	local out = {}
	for id, list in group(was) do
		for i, n in list do
			local m = have[id] and have[id][i]
			if not m then break end
			local v = math.min(n, m)
			table.insert(out, if v < 0 then id else ("%s %g"):format(id, v))
		end
	end
	return out
end
function RunSave.merge(was: Save, now: Save): Save
	local out = table.clone(was) -- место, метры, улучшения, свои километры — как в лагере
	out.At = now.At
	out.Far = math.max(was.Far, now.Far)
	out.Scrap = math.min(was.Scrap, now.Scrap)
	out.Parts, out.Cargo = mergeParts(was.Parts, now.Parts), mergeCargo(was.Cargo, now.Cargo)
	out.Deaths, out.Cold, out.Back, out.Crew = now.Deaths, now.Cold, now.Back, now.Crew
	out.Down = now.Down
	out.LastFire = was.LastFire or now.LastFire
	out.Spin = was.Spin or now.Spin -- номер забега за поездку не меняется
	out.Clock, out.Pages = now.Clock, math.max(was.Pages, now.Pages)
	return out
end

---------------------------------------------------------------- возврат
-- сервер ещё ждёт на старте: тот же участок, те же сани и груз. false — забег здесь уже начался или сани не собрались
function RunSave.restore(p: Player, s: Save): boolean
	RunState.set("Mode", RunState.goodMode(s.Mode)) -- раньше дороги: у поездки свой режим, выбор на площадке не важен
	if not RunState.resume or not RunState.resume(s.Stage, s.Biome, s.Far or s.Meters, s) then return false end
	-- стартовые вещи новых саней убираем сразу, пока их не разобрали: иначе выход и возврат дают новый топор, суп и полено
	local new = RunState.sled()
	if new then
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and (m:GetAttribute("Holder") or (m:GetPivot().Position - new:GetPivot().Position).Magnitude < 60) then m:Destroy() end
		end
	end
	unpackTo(RunState.own, s.Own); unpackTo(RunState.deaths, s.Deaths); unpackTo(RunState.cold, s.Cold); unpackTo(RunState.back, s.Back)
	unpackTo(RunState.crew, s.Crew)
	-- выбывший в продолженной поездке снова едет, но с последней жизнью: иначе её хозяину и продолжать было бы нечего
	unpackTo(RunState.down, s.Down)
	for id, n in RunState.down do RunState.down[id] = math.min(n, Config.Run.Lives - 1) end
	RunState.lastFire, RunState.tainted = s.LastFire == true, s.Tainted == true
	RunState.set("Scrap", s.Scrap)
	RunState.Resumed:Fire(s) -- часы (DayNightService) и дневник (PuzzleService)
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
	-- детали: сани собраны так, как их записали (PartsService)
	local parts = script.Parent:FindFirstChild("PartsService")
	local fit = parts and parts:WaitForChild("FitSled", 10)
	local fitted = fit ~= nil and fit:IsA("BindableFunction") and fit:Invoke(p, s.Parts) == true
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	for id, level in s.Up or {} do
		for n = 1, level do if RunState.setUpgrade then RunState.setUpgrade(id, n) end end
	end
	if base then
		task.wait(0.5) -- прицеп и печка встают на место раньше груза
		stow(base, s.Cargo)
	end
	Remotes.Notify:FireAllClients(("Welcome back! The road goes on from %.1f km. Check that your things are on the sled"):format((s.Start or s.Meters) / 1000), "good")
	return fitted
end

return RunSave
