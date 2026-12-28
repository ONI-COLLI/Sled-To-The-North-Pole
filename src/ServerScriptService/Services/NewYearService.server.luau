--!strict
-- Новогодний ивент «Полночь» (дни — Config.NewYear, проверяет Season). На дороге событие Midnight: небо темнеет, впереди одно за другим
-- висят 12 ворот-часов, и до полуночи остаётся совсем мало времени: ворота его добавляют, промахи отнимают (addTime). Вышло — подарков нет,
-- но пройденные ворота засчитаны. Время считается от скорости саней: медленным даём больше.
-- Ворота и звёзды стоят на свободной полосе: дорогу сначала просматриваем и обводим путь вокруг всего твёрдого (route).
-- Развилка: у некоторых ворот рядом узкие золотые (alt), к ним ведёт своя цепочка звёзд (way); они дают три колокольчика вместо одного.
-- Попутчикам — колокольчики на столбах у дороги: выстрел или брошенная вещь добавляет время.
-- С каждой полночью за поездку труднее (level): ворота уже, качаются быстрее, со третьей внутри крутится стрелка.
-- Колокольчики (Chimes) — валюта праздника: на них в лобби берут раскраску, роль и сани (Config: Bells = true).
-- Для проверок: workspace.DebugDry = true — ничего не выдавать и не записывать; DebugLevel — какая по счёту полночь.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local NY, M = Config.NewYear, Config.Events.Midnight
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "NewYearFx"; Fx.Parent = Remotes
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)

-- alt — узкие золотые ворота в той же плоскости; hand — сколько концов у крутящейся стрелки (0 — стрелки нет)
type Ring = { cf: CFrame, dist: number, was: Vector3?, done: boolean, amp: number, hand: number, alt: CFrame? }
type Star = { at: Vector3, dist: number, done: boolean }
type Post = { cf: CFrame, at: Vector3, dist: number, done: boolean }
type Row = { d: number, p: Vector3, dir: Vector3, y: {[number]: number}, far: boolean, lane: number, ok: boolean, x: number }
local stars: {Star} = {}
local rings: {Ring} = {}
local posts: {Post} = {}
local running = false
local paid = false -- началось до конца праздника: колокольчики дадут, даже если он кончился по дороге
local run, starGot, streak, golds, hits = 0, 0, 0, 0, 0
local level, R, sway, spin = 0, M.R, M.Sway, M.Spin
local pace, endAt, passedAt, passedD = 40, 0, 0, 0

-- колокольчик для столбов: игрокам, рисует его NewYearFX
do
	local src = ServerStorage.Models:FindFirstChild("NewYear")
	local bell: Instance? = src and src:FindFirstChild("NewYearBell")
	if not bell then
		local wonders = ServerStorage.Models:FindFirstChild("Wonders")
		local temple = wonders and wonders:FindFirstChild("MountainTemple")
		bell = temple and temple:FindFirstChild("Bell", true)
	end
	if bell then local c = bell:Clone(); c.Name = "NewYearBell"; c.Parent = ReplicatedStorage end
end

local function base(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
local function bells(): number return hits + golds * (M.GoldBells - 1) end
local function tell() RunState.set("Chimes", if running then tostring(bells()) else nil) end
-- сколько секунд осталось; часы сверху и конец события — у EventService
local function left(): number return endAt - os.clock() end
local function setLeft(n: number)
	endAt = os.clock() + math.max(0.05, n)
	if RunState.eventLeft then RunState.eventLeft("Midnight", math.max(0.05, n)) end
end
local function nextLeg(from: number): number
	for _, r in rings do if not r.done then return math.max(0, r.dist - from) end end
	return 0
end
-- копить про запас можно не больше Spare секунд сверх дороги до следующих ворот. Возвращает, сколько прибавилось
local function addTime(n: number, from: number): number
	local was = left()
	setLeft(math.min(was + n, math.max(was, nextLeg(from) / pace + M.Spare)))
	return left() - was
end

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.RespectCanCollide = true
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.RespectCanCollide = true; op.MaxParts = 1
local ROW, LANE = 6, 4 -- клетка просмотра: вдоль и поперёк дороги
-- свободные клетки поперёк дороги: есть твёрдый пол на высоте дороги и над ним ничего не стоит
local function look(sec: any, d: number, lanes: number, far: boolean): Row?
	local p, dir = RunState.field.roadPoint(sec, d)
	if not p then return nil end
	local right = dir:Cross(Vector3.yAxis).Unit
	local y = {}
	for n = -lanes, lanes do
		local at = p + right * n * LANE
		local hit = workspace:Raycast(at + Vector3.yAxis * 7, Vector3.yAxis * -14, rp)
		if not hit or math.abs(hit.Position.Y - p.Y) > 3 then continue end
		local box = CFrame.lookAlong(hit.Position + Vector3.yAxis * 4.2, dir)
		if #workspace:GetPartBoundsInBox(box, Vector3.new(LANE, 5, ROW), op) == 0 then y[n] = hit.Position.Y end
	end
	return { d = d, p = p, dir = dir, y = y, far = far, lane = 0, ok = false, x = 0 }
end
-- путь по рядам: в каждом шаге не дальше соседней полосы, вокруг преград с запасом на ширину саней, а по чистому — плавной змейкой
local function route(rows: {Row}, lanes: number)
	local phase, turn = rng:NextNumber(0, 6.28), rng:NextNumber(0.8, 1.1)
	local prev: {[number]: number} = {}
	local from: {{[number]: number}} = {}
	for i, r in rows do
		local now, back = {}, {}
		local want = math.sin(phase + r.d / M.Gap * turn) * lanes * 0.6
		for n = -lanes, lanes do
			local cost = math.abs(n - want) * 0.5
			for k = -2, 2 do
				if r.y[n + k] == nil then cost += if math.abs(k) == 2 then 3 else 60 end
			end
			local best, b = math.huge, n
			for m = -lanes, lanes do
				local step = math.abs(m - n)
				if i > 1 and step > 1 and not r.far then continue end
				local c = (prev[m] or 0) + step * 1.2
				if c < best then best, b = c, m end
			end
			now[n] = best + cost; back[n] = b
		end
		prev = now; from[i] = back
	end
	local lane, best = 0, math.huge
	for n, c in prev do if c < best then lane, best = n, c end end
	for i = #rows, 1, -1 do
		local r = rows[i]
		r.lane = lane
		r.ok = r.y[lane] ~= nil and r.y[lane - 1] ~= nil and r.y[lane + 1] ~= nil
		lane = from[i][lane]
	end
	-- ступеньки полос сглаживаем
	for i, r in rows do
		local s, n = 0, 0
		for k = -1, 1 do local q = rows[i + k]; if q and q.ok then s += q.lane; n += 1 end end
		r.x = (if n > 0 then s / n else r.lane) * LANE
	end
end
local function free(r: Row, n: number): boolean return r.y[n] ~= nil and r.y[n - 1] ~= nil and r.y[n + 1] ~= nil end
-- вторая дорога: с полосы la ряда a на полосу lb ряда b по свободным клеткам; nil — не проехать
local function way(rows: {Row}, a: number, la: number, b: number, lb: number): {[number]: number}?
	local prev: {[number]: number} = { [la] = 0 }
	local from: {[number]: {[number]: number}} = {}
	for i = a + 1, b do
		local r = rows[i]
		if r.far then return nil end
		local now, back = {}, {}
		local want = la + (lb - la) * (i - a) / (b - a)
		for n, c in prev do
			for m = n - 1, n + 1 do
				if not free(r, m) then continue end
				local q = c + math.abs(m - want) * 0.6
				if now[m] == nil or q < now[m] then now[m] = q; back[m] = n end
			end
		end
		if next(now) == nil then return nil end
		prev = now; from[i] = back
	end
	if prev[lb] == nil then return nil end
	local lanes: {[number]: number} = {}
	local lane = lb
	for i = b, a + 1, -1 do lanes[i] = lane; lane = from[i][lane] end
	return lanes
end
local function placeOf(r: Row, x: number, y: number?, up: number): CFrame
	local at = r.p + r.dir:Cross(Vector3.yAxis).Unit * x
	return CFrame.lookAlong(Vector3.new(at.X, (y or r.p.Y) + up, at.Z), r.dir)
end
local function spotOf(r: Row, up: number): CFrame return placeOf(r, r.x, r.y[r.lane], up) end

-- развилка: рядом с воротами k узкие золотые. Нужна свободная полоса в стороне и проезд к ней и обратно
local function split(rows: {Row}, gates: {number}, k: number, lanes: number): (number?, {[number]: number}?, {[number]: number}?)
	local i = gates[k]
	local r = rows[i]
	local apart = math.ceil((R + M.GoldR + 1) / LANE)
	local side = if rng:NextNumber() < 0.5 then 1 else -1
	for off = apart, apart + 3 do
		for _, s in { side, -side } do
			local n = r.lane + off * s
			if math.abs(n) > lanes or math.abs(n * LANE - r.x) < R + M.GoldR + 0.5 then continue end
			if not (free(r, n) and free(rows[i - 1], n) and free(rows[i + 1], n)) then continue end
			local into = way(rows, gates[k - 1], rows[gates[k - 1]].lane, i, n)
			local out = into and way(rows, i, n, gates[k + 1], rows[gates[k + 1]].lane)
			if into and out then return n, into, out end
		end
	end
	return nil, nil, nil
end

-- столбы с колокольчиками: у края дороги, по очереди с двух сторон, между воротами
local function plant(sec: any, half: number)
	local crew = 0
	for _, p in Players:GetPlayers() do if p:GetAttribute("InLobby") ~= true then crew += 1 end end
	if crew < 2 and not workspace:GetAttribute("DebugDry") then return end -- водителю одному в них не попасть
	local ground = RaycastParams.new(); ground.FilterType = Enum.RaycastFilterType.Include; ground.FilterDescendantsInstances = { workspace.Track, workspace.Terrain }
	local side = if rng:NextNumber() < 0.5 then 1 else -1
	for k = 2, #rings - 1, 2 do
		if #posts >= M.Posts then break end
		local d = (rings[k].dist + rings[k + 1].dist) / 2
		if rings[k + 1].dist - rings[k].dist > M.Gap * 2 then continue end
		local p, dir = RunState.field.roadPoint(sec, d)
		if not p then continue end
		side = -side
		for _, s in { side, -side } do
			local at = p + dir:Cross(Vector3.yAxis).Unit * s * (half + 3)
			local hit = workspace:Raycast(at + Vector3.yAxis * 22, Vector3.yAxis * -34, ground)
			if not hit or math.abs(hit.Position.Y - p.Y) > 7 then continue end
			-- столб лицом к дороге: колокол висит на перекладине в её сторону
			local cf = CFrame.lookAlong(hit.Position, dir:Cross(Vector3.yAxis).Unit * -s)
			table.insert(posts, { cf = cf, at = cf * M.PostBell, dist = d, done = false })
			break
		end
	end
end

local function begin()
	run += 1
	local mine = run
	table.clear(rings); table.clear(stars); table.clear(posts); hits = 0; starGot = 0; streak = 0; golds = 0
	local sec, b = RunState.section, base()
	if not sec or not b then return end
	paid = Season.newYear()
	-- которая это полночь за поездку: 0 — первая
	local nth = tonumber(workspace:GetAttribute("DebugLevel")) or ((RunState.get("Stage") :: number?) or 1) / NY.Every - 1
	level = math.clamp(math.floor(nth), 0, M.Levels)
	R = M.R - M.Narrow * level; sway = M.Sway + 0.07 * level; spin = M.Spin + 0.1 * level
	rp.FilterDescendantsInstances = { workspace.Track }; op.FilterDescendantsInstances = { workspace.Track }
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local lanes = math.max(2, math.floor((half - 3) / LANE))
	local speed = (b.AssemblyLinearVelocity * FLAT).Magnitude
	local d = ((RunState.get("Distance") :: number?) or 0) + math.max(M.First, speed * 2.8)
	local rows: {Row} = {}
	local far = true
	-- последние ворота — до черты лагеря (StageEnd) и до запертых дорожных ворот
	local stop = sec.endDist - (if sec.final then 340 elseif sec.campCF then 240 else 120)
	local shutAt: {Vector3} = {}
	for _, m in CollectionService:GetTagged("RoadTask") do
		local g = m:GetAttribute("Gate")
		if typeof(g) == "CFrame" and not m:GetAttribute("Solved") and m:IsDescendantOf(workspace) then table.insert(shutAt, g.Position) end
	end
	local function closed(p: Vector3): boolean
		for _, q in shutAt do if ((q - p) * FLAT).Magnitude < 60 then return true end end
		return false
	end
	-- бревно, валун, гейзер или маятник ходит поперёк дороги: рядом ворот нет
	local movers: {Vector3} = {}
	for _, m in CollectionService:GetTagged("Mover") do
		local cf = m:GetAttribute("CF")
		if typeof(cf) == "CFrame" and m:IsDescendantOf(workspace) then table.insert(movers, cf.Position) end
	end
	local function crossed(p: Vector3): boolean
		for _, q in movers do if ((q - p) * FLAT).Magnitude < 34 then return true end end
		return false
	end
	while #rows < (M.Count + 2) * M.Gap / ROW do
		local q = RunState.roadAhead(d, 30)
		if q then d = q[2] + 50; far = true end -- на узкой и рваной дороге ворот нет
		if d > stop then break end
		local r = look(sec, d, lanes, far)
		if not r then break end
		if closed(r.p) then break end
		if crossed(r.p) then d += ROW; far = true continue end
		table.insert(rows, r)
		far = false
		d += ROW
		if #rows % 12 == 0 then
			task.wait()
			if mine ~= run or RunState.get("Event") ~= "Midnight" or RunState.section ~= sec then return end
		end
	end
	route(rows, lanes)
	-- ворота — там, где и сам ряд, и соседние свободны. Дорога перегорожена целиком (завал) — ворота только до неё
	local at, shut = -math.huge, 0
	local gates: {number} = {}
	for i, r in rows do
		shut = if r.ok then 0 else shut + 1
		if shut >= 2 then
			if #gates >= 4 then break end
			table.clear(gates); at = -math.huge
			continue
		end
		local p, n = rows[i - 1], rows[i + 1]
		if not r.ok or not p or not n or not p.ok or not n.ok or r.d < at + M.Gap or #gates >= M.Count then continue end
		table.insert(gates, i); at = r.d
	end
	-- участок кончается: ворот вышло бы совсем мало
	if #gates < 4 then RunState.EndEvent:Fire("Midnight") return end
	local function star(r: Row, x: number, y: number?) table.insert(stars, { at = placeOf(r, x, y, 2.8).Position, dist = r.d, done = false }) end
	local side: {{Row & any}} = {} -- звёзды вторых дорог: после главных, чтобы гирлянда не прыгала
	local lastFork, forks = 0, 0
	for k, i in gates do
		local r = rows[i]
		local ring: Ring = { cf = spotOf(r, M.Up), dist = r.d, was = nil, done = false, amp = 0, hand = 0, alt = nil }
		table.insert(rings, ring)
		if k >= 3 and k < #gates and k - lastFork >= 3 and forks < M.Forks then
			local n, into, out = split(rows, gates, k, lanes)
			if n and into and out then
				lastFork = k; forks += 1
				ring.alt = placeOf(r, n * LANE, r.y[n], M.Up - (R - M.GoldR) * 0.5)
				for _, path in { into, out } do
					for j = gates[k - 1] + 3, gates[k + 1] - 3 do
						local lane, q = path[j], rows[j]
						if not lane or j % 2 == 0 or math.abs(j - i) < 2 then continue end
						local x = (lane + (path[j - 1] or lane) + (path[j + 1] or lane)) / 3 * LANE
						if math.abs(x - q.x) > 7 then table.insert(side, { q, x, q.y[lane] } :: any) end
					end
				end
				continue
			end
		end
		-- стрелка крутится внутри: проскочить, пока она не внизу
		if level >= 2 and k >= 4 and (k % 4 == 0 or level >= 4 and k % 4 == 2) then ring.hand = if level >= 4 and k >= 8 then 2 else 1 continue end
		-- качаются только там, где по бокам просторно
		local room = lanes
		for q = -1, 1 do
			for n = 0, lanes do
				local x = rows[i + q]
				if x.y[r.lane + n] == nil or x.y[r.lane - n] == nil then room = math.min(room, n - 1) break end
			end
		end
		local amp = if k >= math.max(3, 5 - level) and k % 2 == 1 then math.clamp((room - 1) * LANE, 0, 9) else 0
		if amp >= 4 then ring.amp = amp end
	end
	local last = rings[#rings].dist
	for i = math.max(1, gates[1] - 8), gates[#gates] do
		local r = rows[i]
		if i % 2 == 1 or not r.ok or r.d > last then continue end
		local close = false
		for _, g in rings do if math.abs(g.dist - r.d) < 9 then close = true break end end
		if not close then star(r, r.x, r.y[r.lane]) end
	end
	for _, s in side :: {any} do star(s[1], s[2], s[3]) end
	plant(sec, half)
	-- время: доехать до первых ворот на своей скорости и ещё немного
	local here = (RunState.get("Distance") :: number?) or 0
	pace = math.clamp((b.AssemblyLinearVelocity * FLAT).Magnitude, M.Pace[1], M.Pace[2])
	passedAt, passedD = os.clock(), here
	setLeft(math.max(0, rings[1].dist - here) / pace + M.Slack)
	running = true
	if RunState.midnightText then Remotes.Notify:FireAllClients(RunState.midnightText, "good") end
	if #posts > 0 then Remotes.Notify:FireAllClients("🔔 Passengers: shoot the bells by the road for extra time", "info") end
	tell()
	Fx:FireAllClients("rings", RunState.midnight())
end
-- всё, что нужно клиенту: место, размах и вид ворот, звёзды, столбы и что уже пройдено
RunState.midnight = function(): any
	local list, open, line, bell = {}, {}, {}, {}
	for i, r in rings do list[i] = { cf = r.cf, amp = r.amp, hand = r.hand, alt = r.alt, done = r.done } end
	for i, s in stars do line[i] = s.at; open[i] = not s.done end
	for i, b in posts do bell[i] = { cf = b.cf, done = b.done } end
	return { gates = list, stars = line, open = open, posts = bell, R = R, sway = sway, spin = spin }
end
local function warm(n: number)
	if workspace:GetAttribute("DebugDry") then return end
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") == true then continue end
		p:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p:GetAttribute("Warmth") :: number?) or 0) + n))
		local heat = (p:GetAttribute("Heat") :: number?) or 0
		if heat > 0 then p:SetAttribute("Heat", math.max(0, heat - n)) end
	end
end
-- подарки за почти полный круг: падают прямо в сани. Чем дальше полночь, тем их больше и тем они лучше
local GIFTS = { "HotChoco", "GingerMan", "Donut", "FlareGun", "Firewood", "FuelCan", "SweetCupcake" }
local RICH = { "HotChoco", "Honey", "FlareGun", "Battery", "FuelCan", "Dynamite", "StickyGum" }
local function gifts(lvl: number)
	local b = base()
	if not b or not RunState.MakeProp or not RunState.StowProp then return end
	local made, put = 0, 0
	local pool = if lvl >= 2 then RICH else GIFTS
	for i = 1, 3 + lvl // 2 do
		local ok, m = pcall(function() return RunState.MakeProp:Invoke(pool[rng:NextInteger(1, #pool)], b.CFrame * CFrame.new(0, 9 + i * 2, 6)) end)
		if not ok or not m then continue end
		made += 1
		local fine, onto = pcall(function() return RunState.StowProp:Invoke(m) end)
		if fine and onto then put += 1
		elseif m.PrimaryPart then m.PrimaryPart.AssemblyLinearVelocity = b.AssemblyLinearVelocity end -- места нет: летит вместе с санями
	end
	if made == 0 then return end
	Remotes.Notify:FireAllClients(if put == made then "🎁 New Year gifts landed on the sled!" else "🎁 The sled is full: some New Year gifts fell on the road!", "good")
end
local function crew(): {Player}
	local list = {}
	for _, p in Players:GetPlayers() do if p:GetAttribute("InLobby") ~= true then table.insert(list, p) end end
	return list
end
local function finish(success: boolean)
	if not running then return end
	running = false
	local got, total, coins = hits, #rings, bells()
	local full = true -- доехали до последних ворот, а не вышло время
	for _, r in rings do if not r.done then full = false break end end
	local shine = math.floor(starGot / 12)
	local lvl = level
	tell()
	table.clear(rings); table.clear(stars); table.clear(posts)
	Fx:FireAllClients("end", if success and full then got else 0, total, success and not full)
	if not success or RunState.get("State") == "Waiting" then return end
	local dry = workspace:GetAttribute("DebugDry") == true
	if not full then
		Remotes.Notify:FireAllClients(("Midnight passed: %d of %d clock rings"):format(got, total), "warn")
	elseif got == 0 then
		Remotes.Notify:FireAllClients("Midnight passed quietly", "info")
		return
	else
		local flakes = math.floor(got / 2) + shine + (if got == total then M.Full else 0)
		if got >= total * 0.75 then task.delay(1.5, gifts, lvl) end
		if dry then Remotes.Notify:FireAllClients(("Happy New Year! %d of %d clock rings, +%d snowflakes (test)"):format(got, total, flakes), "good")
		elseif flakes > 0 then RunState.giveAll(("Happy New Year! %d of %d clock rings, +{n} snowflakes"):format(got, total), flakes, "good")
		else Remotes.Notify:FireAllClients(("Happy New Year! %d of %d clock rings"):format(got, total), "good") end
	end
	if coins == 0 then return end
	for _, p in crew() do
		-- почти все ворота прошли — праздник согрел (а в жару остудил)
		if full and got >= total * 0.75 and not dry then
			p:SetAttribute("Warmth", Config.Warmth.Max)
			p:SetAttribute("Heat", math.min((p:GetAttribute("Heat") :: number?) or 0, 20))
		end
		if RunState.tainted or dry or not paid then continue end
		local n = DataService.addChimes(p, coins)
		Remotes.Notify:FireClient(p, ("🎁 +%d New Year gifts, you have %d. Spend them in the lobby"):format(coins, n), "good")
	end
end

ReplicatedStorage.RunInfo:GetAttributeChangedSignal("Event"):Connect(function()
	if RunState.get("Event") == "Midnight" then task.spawn(begin) else run += 1 end
end)
RunState.EventEnded.Event:Connect(function(kind: string, success: boolean) if kind == "Midnight" then finish(success) end end)

-- водитель видит ворота по общим часам, но сани до сервера доходят с опозданием: качание и стрелку считаем на то время, что видел он
local function lag(): number
	local s = RunState.sled()
	local seat = s and s:FindFirstChild("DriverSeat")
	local hum = seat and seat:IsA("VehicleSeat") and seat.Occupant
	local p = hum and Players:GetPlayerFromCharacter(hum.Parent :: Model)
	return if p then math.clamp(p:GetNetworkPing() + 0.03, 0, 0.25) else 0
end
-- прошли плоскость ворот i в точке l (местные оси): "gold", "wide", "hand" — ударила стрелка, "miss"
local function judge(i: number, r: Ring, l: Vector3): string
	local now = workspace:GetServerTimeNow() - lag()
	if r.alt then
		local a = r.cf:PointToObjectSpace(r.alt.Position)
		if math.abs(l.X - a.X) < M.GoldR - 0.3 and math.abs(l.Y - a.Y) < M.GoldR + 5 then return "gold" end
	end
	if math.abs(l.X - r.amp * math.sin(now * sway + i)) >= R + (if r.amp > 0 then 1.5 else -0.5) or l.Y < -R - 3 or l.Y > R + 4 then return "miss" end
	if r.hand > 0 then
		local at = math.atan2(l.X, math.min(l.Y, -1))
		for n = 0, r.hand - 1 do
			local d = (now * spin + i + n * math.pi - at + math.pi) % (2 * math.pi) - math.pi
			if math.abs(d) < M.HandHit then return "hand" end
		end
	end
	return "wide"
end
local function passed(i: number, r: Ring, how: string, dist: number)
	r.done = true
	r.was = nil
	-- скорость, на которую рассчитано время, идёт за настоящей, но не сразу
	local t = os.clock() - passedAt
	if t > 0.2 then pace = math.clamp(pace + (math.clamp((dist - passedD) / t, M.Pace[1], M.Pace[2]) - pace) * 0.35, M.Pace[1], M.Pace[2]) end
	passedAt, passedD = os.clock(), dist
	local leg = nextLeg(dist) / pace
	if how == "wide" or how == "gold" then
		hits += 1; streak += 1
		if how == "gold" then golds += 1; warm(12) end
		local plus = addTime(leg - math.min(leg * 0.05 * level, 1) + (if how == "gold" then M.GoldTime else 0), dist)
		tell()
		Fx:FireAllClients("hit", i, bells(), how == "gold", streak, plus)
	else
		streak = 0
		addTime(leg - math.min(leg * 0.5, 1.5) - M.MissTime, dist)
		Fx:FireAllClients("miss", i, how == "hand")
	end
end

---------------------------------------------------------------- колокольчики у дороги
local function ring(i: number, by: Player?)
	local b = posts[i]
	if not running or not b or b.done then return end
	b.done = true
	setLeft(left() + M.PostTime) -- колокольчик даёт обещанное даже сверх запаса
	Fx:FireAllClients("post", i, M.PostTime)
	if by then Remotes.Notify:FireAllClients(("🔔 %s hit a bell: +%.1f s"):format(by.DisplayName, M.PostTime), "good") end
end
RunState.Shot.Event:Connect(function(p: Player, from: Vector3, dir: Vector3, range: number, ends: {Vector3})
	if not running or #posts == 0 then return end
	local lines = if #ends > 0 then ends else { from + dir * range }
	for i, b in posts do
		if b.done then continue end
		for _, e in lines do
			local way = e - from
			local k = math.clamp((b.at - from):Dot(way) / math.max(1, way:Dot(way)), 0, 1)
			if (from + way * k - b.at).Magnitude < M.PostHit then ring(i, p) break end
		end
	end
end)
-- брошенная вещь: летит быстро и пролетела рядом
local tick3 = 0
local function thrown(b: BasePart)
	tick3 += 1
	if tick3 % 2 == 0 then return end
	for i, x in posts do
		if x.done or (x.at - b.Position).Magnitude > 110 then continue end
		for _, d in workspace:GetPartBoundsInRadius(x.at, 5.5) do
			local m = d:FindFirstAncestorOfClass("Model")
			if d.Anchored or not m or not CollectionService:HasTag(m, "Prop") or m:GetAttribute("Holder") or m:GetAttribute("Attached") then continue end
			if d.AssemblyLinearVelocity.Magnitude > 14 then ring(i) break end
		end
	end
end

RunService.Heartbeat:Connect(function()
	if not running then return end
	local b = base()
	if not b then return end
	local dist = (RunState.get("Distance") :: number?) or 0
	-- звёзды: собирают сани всем корпусом
	for i, s in stars do
		if s.done or math.abs(s.dist - dist) > 45 then continue end
		local q = b.CFrame:PointToObjectSpace(s.at)
		if math.abs(q.X) > 6 or math.abs(q.Z) > 15 or math.abs(q.Y) > 9 then continue end
		s.done = true; starGot += 1
		Fx:FireAllClients("star", i, starGot)
		if starGot % 4 == 0 then warm(2) end
		if starGot % M.StarEvery == 0 then addTime(1, dist) end
	end
	if #posts > 0 then thrown(b) end
	local open = 0
	for i, r in rings do
		if r.done then continue end
		local l = r.cf:PointToObjectSpace(b.Position)
		local was = r.was
		r.was = l
		-- нос смотрит в -Z ворот: пересекли плоскость — z сменил знак
		-- только рядом: за крутым поворотом плоскость дальних ворот пересекаешь издалека
		-- связь у водителя запнулась — сани прыгают: судим по той точке, где прямая пересекла ворота
		local x = if was and was.Z > 0 and l.Z <= 0 and was.Z - l.Z < 120 then was:Lerp(l, was.Z / (was.Z - l.Z)) else nil
		if x and x.Magnitude < 60 then passed(i, r, judge(i, r, x), dist)
		elseif dist > r.dist + 45 then passed(i, r, "miss", dist) end
		if not r.done then open += 1 end
	end
	if open == 0 then RunState.EndEvent:Fire("Midnight") end
end)

-- клиент загрузился и слушает: показать ворота, если куранты уже бьют
local synced: {[Player]: boolean} = {}
Fx.OnServerEvent:Connect(function(p: Player)
	if synced[p] then return end
	synced[p] = true
	Fx:FireClient(p, "sync", if running then RunState.midnight() else nil)
end)
Players.PlayerRemoving:Connect(function(p) synced[p] = nil end)
