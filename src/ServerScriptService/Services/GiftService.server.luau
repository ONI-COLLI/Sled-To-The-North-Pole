--!strict
-- Новогодние подарки: маленькие коробки в домах, у дороги, под деревьями и под новогодними ёлками. Это обычный груз (PropService):
-- их носят, кладут на сани, при аварии они слетают, в пропасть падают. Сохраняет их только лагерь: там они исчезают и записываются
-- каждому в поездке, один к одному (DataService.addChimes). Не довёз — пропали: в запись поездки подарки не идут (RunSave).
-- Дни праздника проверяет Season. Числа — Config.Gifts. Рисует GiftFX.
-- Для проверок в Studio: workspace.DebugDry = true — подарки не записывать.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local Festive = require(ServerStorage:WaitForChild("Festive"))
local Settle = require(ServerStorage:WaitForChild("Settle"))
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local G = Config.Gifts
local ITEMS = Config.Cargo.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "GiftFx"; Fx.Parent = Remotes
local rng = Random.new()
local UP = Vector3.yAxis

if RunState.Kind == "Lobby" then return end

---------------------------------------------------------------- где лежат
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.RespectCanCollide = true; op.MaxParts = 1
op.FilterDescendantsInstances = { workspace.Terrain }
-- PropService кладёт коробку на первую видимую поверхность сверху (Settle). У моделей форма для лучей грубее вида: если она
-- выше или ниже нашего пола, подарок повис бы в воздухе или утонул — такое место не берём
local function rests(at: Vector3): boolean
	return (Settle.spot(at + UP * 0.3) - at).Magnitude < 0.4
end
-- ровное и пустое место под коробку
local function free(at: Vector3): Vector3?
	local ground = RunState.field.ground
	local y = ground(at)
	if not y then return nil end
	for k = 0, 3 do
		local a = k * math.pi / 2
		local h = ground(at + Vector3.new(math.cos(a) * 1.5, 0, math.sin(a) * 1.5))
		if not h or math.abs(h - y) > 1 then return nil end
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(at.X, y + 1.6, at.Z), Vector3.new(2.4, 2.2, 2.4), op) > 0 then return nil end
	local spot = Vector3.new(at.X, y, at.Z)
	return if rests(spot) then spot else nil
end
local function kind(): string
	if rng:NextNumber() < G.Extra then
		local all = 0
		for _, w in G.Kinds do all += w end
		local r = rng:NextNumber() * all
		for id, w in G.Kinds do r -= w; if r <= 0 then return id end end
	end
	return if rng:NextNumber() < G.Gold then "GiftGold" elseif rng:NextNumber() < 0.5 then "GiftRed" else "GiftBlue"
end
local function put(folder: Instance, at: Vector3)
	local spot = Instance.new("Model"); spot.Name = "GiftSpot"
	local g = Instance.new("Part"); g.Name = "PropSpawn"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
	g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	g.CFrame = CFrame.new(at + UP * 0.3) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	g:SetAttribute("ItemId", kind())
	g.Parent = spot
	spot.Parent = folder
	CollectionService:AddTag(g, "PropSpawn") -- предмет делает PropService
	Debris:AddItem(spot, 10)
end
-- любой лагерь: участок начинается сразу за лагерем предыдущего
local function campNear(at: Vector3): boolean
	for _, sec in RunState.sections do
		if sec.campCF and (sec.campCF.Position - at).Magnitude < G.Camp then return true end
	end
	return false
end
-- остаток участка за развилкой ещё строится: где там лагерь, пока не известно
local function growing(sec: any): boolean return sec.fork ~= nil and sec.fork.chosen ~= nil end
-- поляны и развилки шире обычной дороги: на самой дороге подарок стал бы преградой
local down = RaycastParams.new(); down.FilterType = Enum.RaycastFilterType.Exclude; down.RespectCanCollide = true
local function onRoad(at: Vector3): boolean
	local hit = workspace:Raycast(at + UP * 2, UP * -5, down)
	return hit ~= nil and hit.Instance.Name == "Road"
end
-- рядом с опасностями дороги подарков нет: из-за них останавливались бы под ударом
local function danger(sec: any, d: number): boolean
	for _, q in sec.roadSpans or {} do if d > q[1] - 60 and d < q[2] + 30 then return true end end
	return false
end
-- прямо перед санями ничего не появляется: они едут и пока мы раскладываем
local function soon(at: number): boolean
	return at < math.max((RunState.get("Distance") :: number?) or 0, (RunState.get("StartDist") :: number?) or 0) + G.Ahead
end
local FLAT = Vector3.new(1, 0, 1)
local function halfOf(sec: any): number return ((sec.biome and sec.biome.width :: number?) or 60) / 2 end
-- под обычным деревом у дороги, со стороны дороги: оттуда его видно
local function underTree(sec: any, d: number, wood: {Vector3}): boolean
	local half = halfOf(sec)
	for _ = 1, 6 do
		local at = d + rng:NextNumber(-90, 90)
		local p = RunState.field.roadPoint(sec, at)
		if not p or soon(at) or danger(sec, at) or campNear(p) then continue end
		local near = {}
		for _, t in wood do
			local v = t - p
			if math.abs(v.Y) < 7 and (v * FLAT).Magnitude < half + 32 then table.insert(near, t) end
		end
		for _ = 1, math.min(5, #near) do
			local t = near[rng:NextInteger(1, #near)]
			local to = ((p - t) * FLAT).Unit
			local spot = free(t + CFrame.Angles(0, rng:NextNumber(-1, 1), 0) * to * rng:NextNumber(2.6, 3.8))
			if not spot or math.abs(spot.Y - p.Y) > 7 or onRoad(spot) then continue end
			put(sec.folder, spot)
			if rng:NextNumber() < G.Pair then
				local two = free(spot + CFrame.Angles(0, math.pi / 2, 0) * to * 2.4)
				if two and math.abs(two.Y - spot.Y) < 1.5 and not onRoad(two) then put(sec.folder, two) end
			end
			return true
		end
	end
	return false
end
local function roadside(sec: any, d: number)
	local half = halfOf(sec)
	for _ = 1, 12 do
		local at = d + rng:NextNumber(-70, 70)
		local p, dir = RunState.field.roadPoint(sec, at)
		if not p or soon(at) or danger(sec, at) or campNear(p) then continue end
		local away = dir:Cross(UP).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
		local spot = free(p + away * (half + rng:NextNumber(G.Side[1], G.Side[2])))
		if not spot or math.abs(spot.Y - p.Y) > 6 or onRoad(spot) then continue end
		put(sec.folder, spot)
		if rng:NextNumber() < G.Pair then
			local two = free(spot + dir * 2.4 + away * rng:NextNumber(-0.8, 0.8))
			if two and math.abs(two.Y - spot.Y) < 1.5 and not onRoad(two) then put(sec.folder, two) end
		end
		return
	end
end
---------------------------------------------------------------- новогодняя ёлка
local look = OverlapParams.new(); look.FilterType = Enum.RaycastFilterType.Exclude; look.MaxParts = 60
look.FilterDescendantsInstances = { workspace.Terrain }
-- видимого рядом быть не должно, даже того, сквозь что можно пройти: ветки торчали бы из ёлки
local function empty(at: Vector3): boolean
	for _, t in CollectionService:GetTagged("ChopTree") do -- кроны запросами не ловятся
		if t:IsA("Model") and ((t.WorldPivot.Position - at) * FLAT).Magnitude < 13 then return false end
	end
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at + UP * 7.5), Vector3.new(13, 13, 13), look) do
		if p.Transparency < 0.95 or p.CanCollide then return false end
	end
	return true
end
local function newYearTree(sec: any, d: number): boolean
	local ground = RunState.field.ground
	for _ = 1, 24 do
		local at = d + rng:NextNumber(-200, 200)
		local p, dir = RunState.field.roadPoint(sec, at)
		if not p or soon(at) or danger(sec, at) or campNear(p) then continue end
		local away = dir:Cross(UP).Unit * (if rng:NextNumber() < 0.5 then 1 else -1)
		local spot = p + away * (halfOf(sec) + rng:NextNumber(G.PineSide[1], G.PineSide[2]))
		local y = ground(spot)
		if not y or math.abs(y - p.Y) > 6 then continue end
		local low, flat = y, true
		for k = 0, 7 do
			local h = ground(spot + Vector3.new(math.cos(k * math.pi / 4), 0, math.sin(k * math.pi / 4)) * 4.6)
			if not h or math.abs(h - y) > 1.3 then flat = false break end
			low = math.min(low, h :: number)
		end
		spot = Vector3.new(spot.X, y, spot.Z)
		if not flat or onRoad(spot) or not empty(spot) then continue end
		-- звезда плоская: лицом к тем, кто едет навстречу, чуть к дороге
		local cf = CFrame.lookAlong(Vector3.new(spot.X, math.max(low, y - 0.5), spot.Z), ((-dir - away * 0.7) * FLAT).Unit) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0)
		if not Festive.tree(cf, sec.folder) then return true end
		local n, turn = rng:NextInteger(G.PineGifts[1], G.PineGifts[2]), rng:NextNumber(0, 6.28)
		for k = 1, n do
			local a = turn + (k + rng:NextNumber(-0.22, 0.22)) * 2 * math.pi / n
			local g = spot + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(3, 4.3)
			local h = ground(g)
			if h and math.abs(h - y) < 1.5 then put(sec.folder, Vector3.new(g.X, h, g.Z)) end
		end
		return true
	end
	return false
end

---------------------------------------------------------------- в домах и у построек
-- Ищем от вещей и ящиков, что там уже лежат: раз до них можно дойти, то и до пола в пределах видимости от них — тоже
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.RespectCanCollide = true
-- low — самая низкая вещь рядом: выше неё не пол, а мебель, станок или пустой край чужой модели
local function floorNear(from: Vector3, low: number, roof: boolean): Vector3?
	local a = rng:NextNumber(0, 6.28)
	local step = Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(2.4, 8)
	local eye = from + UP * 1.4
	if workspace:Raycast(eye, step, rp) then return nil end -- за стеной
	local hit = workspace:Raycast(eye + step, UP * -6, rp)
	if not hit or hit.Normal.Y < (if hit.Instance == workspace.Terrain then 0.9 else 0.96) or hit.Instance.Name == "Road" or hit.Material == Enum.Material.Water then return nil end
	local at = hit.Position
	if at.Y > low + 1 then return nil end
	if roof and not workspace:Raycast(at + UP, UP * 24, rp) then return nil end
	if #workspace:GetPartBoundsInBox(CFrame.new(at + UP * 1.4), Vector3.new(2, 2, 2), op) > 0 then return nil end
	for k = 0, 3 do -- пол есть со всех сторон: не узкий выступ и не край
		local side = k * math.pi / 2
		if not workspace:Raycast(at + Vector3.new(math.cos(side) * 1.8, 1, math.sin(side) * 1.8), UP * -2.2, rp) then return nil end
	end
	return if rests(at) then at else nil
end
-- Участок раскладываем один раз: иначе выброшенная игроком вещь заводила бы рядом новые подарки.
-- Продолжение за развилкой строится позже, в своей папке внутри участка: её раскладываем отдельно. Выброшенные вещи лежат не в ней
type Count = { n: number, same: number, done: boolean, more: boolean }
local counted: {[any]: Count} = setmetatable({}, { __mode = "k" }) :: any
local function houses(sec: any)
	local c0: Count = counted[sec] or { n = -1, same = 0, done = false, more = false }
	counted[sec] = c0
	local where: Instance = sec.folder
	if c0.done then
		if not c0.more or sec.fork then return end
		local tail: Instance? = nil
		for _, f in sec.folder:GetChildren() do if f:IsA("Folder") and f.Name:sub(1, 8) == "Section_" then tail = f end end
		if not tail then return end
		where = tail
	end
	local skip: {Instance} = {}
	local list: {{ at: Vector3, of: Instance }} = {}
	local n = 0
	for _, c in CollectionService:GetTagged("LootCrate") do
		if c:IsA("BasePart") and c:IsDescendantOf(where) then
			n += 1; table.insert(skip, c)
			table.insert(list, { at = c.Position - UP * (c.Size.Y / 2 - 0.1), of = c })
		end
	end
	for _, m in CollectionService:GetTagged("Prop") do
		table.insert(skip, m)
		if not m:IsA("Model") or not m:IsDescendantOf(where) or CollectionService:HasTag(m, "Gift") or not m.PrimaryPart or not m.PrimaryPart.Anchored then continue end
		n += 1
		table.insert(list, { at = m.PrimaryPart.Position, of = m })
	end
	-- участок ещё обставляют: ждём, пока вещей перестанет прибавляться
	c0.same = if c0.n == n then c0.same + 1 else 0
	c0.n = n
	if c0.same < 3 then return end
	c0.more = not c0.done and sec.fork ~= nil
	c0.done = true
	c0.n = -1; c0.same = 0
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	rp.FilterDescendantsInstances = skip
	while #list > 0 do
		-- одно место — всё, что лежит недалеко от первой вещи
		local first = list[1].at
		local group: {Vector3} = {}
		for i = #list, 1, -1 do
			if (list[i].at - first).Magnitude < 48 then
				table.insert(group, list[i].at)
				table.remove(list, i)
			end
		end
		if campNear(first) or rng:NextNumber() > G.House[1] then continue end
		local want = 1 + (if rng:NextNumber() < G.House[2] then 1 else 0) + (if #group > 6 then 1 else 0)
		local got: {Vector3} = {}
		for try = 1, 90 do
			if #got >= want then break end
			if try % 15 == 0 then task.wait() end
			local from = group[rng:NextInteger(1, #group)]
			local low = from.Y
			for _, q in group do
				if from.Y - q.Y < 6 and ((q - from) * FLAT).Magnitude < 24 then low = math.min(low, q.Y) end
			end
			local floor = workspace:Raycast(from + UP * 0.3, UP * -9, rp)
			local at = floor and floorNear(floor.Position, low, try <= 60) -- сначала под крышей, потом где получится
			if not at then continue end
			local clear = true
			for _, q in got do if (q - at).Magnitude < 3 then clear = false end end
			if clear then table.insert(got, at); put(sec.folder, at) end
		end
	end
end

local upto: {[any]: number} = setmetatable({}, { __mode = "k" }) :: any -- докуда дорога уже просмотрена
local pine: {[any]: number} = setmetatable({}, { __mode = "k" }) :: any -- то же для ёлок
-- вдоль дороги: sec — участок или одна из дорог развилки, key — чьё это место
local function along(sec: any, key: any, start: number)
	local sp = sec.spine
	if #sp < 2 then return end
	local from, last = math.max(sp[1].dist, start + G.First), sp[#sp].dist - 80
	local at = math.max(pine[key] or (from + rng:NextNumber(150, G.Pine[1])), from)
	while at < last do
		local ok = soon(at) or newYearTree(sec, at)
		at += if ok then rng:NextNumber(G.Pine[1], G.Pine[2]) else 400
		task.wait()
		if not sec.folder.Parent then return end
	end
	pine[key] = at
	at = upto[key] or (from + rng:NextNumber(0, G.Step[1]))
	local wood: {Vector3}? = nil
	while at < last do
		if not soon(at) then
			if not wood then
				local w = {}
				for _, t in CollectionService:GetTagged("ChopTree") do if t:IsA("Model") and t:IsDescendantOf(sec.folder) then table.insert(w, t.WorldPivot.Position) end end
				wood = w
			end
			if rng:NextNumber() > G.Tree or not underTree(sec, at, wood :: {Vector3}) then roadside(sec, at) end
		end
		at += rng:NextNumber(G.Step[1], G.Step[2])
		task.wait()
		if not sec.folder.Parent then return end
	end
	upto[key] = at
end
local function scatter()
	if not Season.newYear() or not RunState.field.roadPoint then return end
	local start = (RunState.get("StartDist") :: number?) or 0
	local list, order = table.clone(RunState.sections), {}
	for i in list do table.insert(order, i) end
	table.sort(order) -- у продолженной поездки участки идут не с первого, и порядок обхода любой, а шаг ёлок берём у предыдущего
	for _, i in order do
		local sec = list[i]
		if not sec.spine or not sec.folder.Parent or growing(sec) then continue end
		-- шаг ёлок общий на всю дорогу: раньше каждый участок и каждая дорога развилки начинали его заново
		local before = list[i - 1]
		if not pine[sec] and before then pine[sec] = pine[before] end
		along(sec, sec, start)
		-- обе дороги развилки уже стоят: раскладываем и на них, какую бы ни выбрали
		local fk = sec.fork
		if fk and not fk.chosen then
			local plan = pine[sec]
			for _, road in fk.roads do
				pine[road] = pine[road] or plan
				along({ spine = table.clone(road.pts), folder = sec.folder, biome = sec.biome, roadSpans = sec.roadSpans }, road, start)
				-- выбранная дорога станет частью участка: дальше продолжим с её конца
				local stop = road.pts[#road.pts].dist
				upto[sec] = math.max(upto[sec] or 0, stop); pine[sec] = math.max(pine[sec] or 0, pine[road] or stop)
			end
		end
		if not growing(sec) and sec.folder.Parent then houses(sec) end -- дорогу могли выбрать, пока мы ждали
	end
end
task.spawn(function()
	while true do
		task.wait(3)
		local st = RunState.get("State")
		if st == "Waiting" or st == "Riding" or st == "Camp" then scatter() end
	end
end)

---------------------------------------------------------------- лагерь
local function inCamp(pos: Vector3): boolean
	for _, sec in RunState.sections do
		local c = sec.campCF :: CFrame?
		if not c then continue end
		local l = c:PointToObjectSpace(pos)
		if math.abs(l.X) < 92 and math.abs(l.Z) < 100 and math.abs(l.Y) < 30 then return true end
	end
	return false
end
local function base(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
-- лежит на прицепе, который отцепился: сани уедут без него
local function leftBehind(m: Instance): boolean
	local s = RunState.sled()
	return m:GetAttribute("OnTrailer") == true and not (s and s:GetAttribute("TrailerHitched") == true)
end
local function deliver(list: {Model}, where: string)
	local took: {Model}, sum = {}, 0
	for _, m in list do
		local def = ITEMS[(m:GetAttribute("ItemId") :: string?) or ""]
		if not def or not def.Gift or not RunState.TakeProp:Invoke(m) then continue end
		table.insert(took, m)
		sum += def.Gift
		Debris:AddItem(m, 0.6) -- пока игроки снимают с него копию для вспышки
	end
	if #took == 0 then return end
	Fx:FireAllClients(took)
	local what = if sum == 1 then "🎁 A gift is safe " .. where else ("🎁 %d gifts are safe %s"):format(sum, where)
	-- поездка с помощью админки подарки тоже записывает, как и снежинки: иначе сдал, а число снизу не выросло
	local dry = RunService:IsStudio() and workspace:GetAttribute("DebugDry") == true
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") == true then continue end
		if dry then Remotes.Notify:FireClient(p, what .. " (test)", "good") continue end
		local n = DataService.addChimes(p, sum, "Gifts")
		Remotes.Notify:FireClient(p, ("%s. You have %d now"):format(what, n), "good")
	end
end

-- первый подарок в руках: зачем он
local told: {[Player]: boolean} = {}
Players.PlayerRemoving:Connect(function(p) told[p] = nil end)
local function watch(m: Instance)
	local function held()
		local id = m:GetAttribute("Holder")
		local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if not p or told[p] then return end
		told[p] = true
		Remotes.Notify:FireClient(p, "🎁 Bring gifts to a camp on the sled. They buy New Year things in the lobby", "good")
	end
	m:GetAttributeChangedSignal("Holder"):Connect(held)
	held()
end
CollectionService:GetInstanceAddedSignal("Gift"):Connect(watch)
for _, m in CollectionService:GetTagged("Gift") do watch(m) end

-- полюс: сани остановились у финиша, лагеря там нет
RunState.StageCompleted.Event:Connect(function(stage: number)
	local sec = RunState.sections[stage]
	local b = base()
	if not sec or not sec.final or not b then return end
	local list = {}
	for _, m in CollectionService:GetTagged("Gift") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) and ((m:GetAttribute("Attached") and not leftBehind(m)) or m:GetAttribute("Holder")
			or (m:GetPivot().Position - b.Position).Magnitude < 90) then table.insert(list, m) end
	end
	deliver(list, "at the North Pole")
end)

-- на время прыжка подарок держится прямо и садится на пружину; взяли или уложили — сразу отпускаем, чтобы не крутил чужие руки и сани
local function upright(m: Model, h: BasePart, dir: Vector3)
	local old = h:FindFirstChild("Upright")
	if old then old:Destroy() end
	local a = Instance.new("Attachment"); a.Name = "Upright"
	local ao = Instance.new("AlignOrientation"); ao.Mode = Enum.OrientationAlignmentMode.OneAttachment; ao.Attachment0 = a
	ao.MaxTorque = 3000; ao.Responsiveness = 40; ao.CFrame = CFrame.lookAlong(Vector3.zero, dir); ao.Parent = a
	a.Parent = h
	local subs = {}
	local function free() for _, c in subs do c:Disconnect() end a:Destroy() end
	for _, n in { "Holder", "Attached", "CrowCarried" } do table.insert(subs, m:GetAttributeChangedSignal(n):Connect(free)) end
	task.delay(1.1, free)
end
-- прыгучий подарок удирает от того, кто подошёл; поймали — рядом выпадает ещё один
task.spawn(function()
	local nextAt: {[Instance]: number} = setmetatable({}, { __mode = "k" }) :: any
	while true do
		task.wait(0.15)
		for _, m in CollectionService:GetTagged("Gift") do
			if not m:IsA("Model") or m:GetAttribute("ItemId") ~= "GiftHop" or m:GetAttribute("Caught") or not m:IsDescendantOf(workspace) then continue end
			local h = m.PrimaryPart
			if not h then continue end
			if m:GetAttribute("Holder") then
				m:SetAttribute("Caught", true)
				local at, v = h.Position, h.AssemblyLinearVelocity
				task.spawn(function()
					local g = RunState.MakeProp:Invoke(if rng:NextNumber() < 0.5 then "GiftRed" else "GiftBlue", CFrame.new(at + UP * 0.6))
					if g and g.PrimaryPart then g.PrimaryPart.AssemblyLinearVelocity = v end
				end)
				continue
			end
			if m:GetAttribute("Attached") or m:GetAttribute("CrowCarried") then continue end -- уложен или унесён: руками его ещё не ловили
			if os.clock() < (nextAt[m] or 0) then continue end
			local away: Vector3?, near = nil, G.Hop.Range
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not r then continue end
				local d = (h.Position - r.Position) * Vector3.new(1, 0, 1)
				if d.Magnitude < near and d.Magnitude > 0.1 then near = d.Magnitude; away = d.Unit end
			end
			if not away then continue end
			nextAt[m] = os.clock() + G.Hop.Every
			-- только на ровное и пустое место: не в пропасть и не в стену. Некуда — попался
			for _, turn in { 0, 0.8, -0.8, 1.6, -1.6 } do
				local dir = CFrame.Angles(0, turn, 0):VectorToWorldSpace(away)
				-- и только на той же высоте: с башни и уступа не прыгает
				local spot, mid = free(h.Position + dir * 5), RunState.field.ground(h.Position + dir * 2.5)
				if spot and mid and math.abs(spot.Y - h.Position.Y) < 3 and math.abs(mid - h.Position.Y) < 3 then
					h.Anchored = false
					h:SetNetworkOwner(nil)
					upright(m, h, dir)
					h.AssemblyLinearVelocity = dir * G.Hop.Speed + UP * G.Hop.Up
					break
				end
			end
		end
	end
end)
while true do
	task.wait(0.4)
	local b = base()
	local st = RunState.get("State")
	local n = 0
	local list = {}
	local here = b ~= nil and inCamp(b.Position)
	for _, m in CollectionService:GetTagged("Gift") do
		if not m:IsA("Model") or not m:IsDescendantOf(workspace) then continue end
		local on = m:GetAttribute("Attached") == true and not leftBehind(m)
		local l = if on or not b or m:GetAttribute("Holder") then nil else b.CFrame:PointToObjectSpace(m:GetPivot().Position)
		if on or (l and math.abs(l.X) < 5 and math.abs(l.Z) < 15 and l.Y > -1 and l.Y < 9) then n += 1 end -- просто лежит в санях — тоже едет
		if (st == "Riding" or st == "Camp") and (if on then here else inCamp(m:GetPivot().Position)) then table.insert(list, m) end
	end
	local show = if n > 0 then n else nil
	if RunState.get("Gifts") ~= show then RunState.set("Gifts", show) end
	if #list > 0 then deliver(list, "in the camp") end
end
