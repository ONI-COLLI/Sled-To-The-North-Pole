--!strict
-- Новогодний ивент «Полночь» (дни — Config.NewYear, проверяет Season). На дороге событие Midnight: небо темнеет, впереди одно за другим
-- висят 12 ворот-часов. Ворота и звёзды между ними стоят на свободной полосе: дорогу сначала просматриваем и обводим путь вокруг
-- всего твёрдого (route), поэтому по звёздам можно ехать не глядя на камни. Дальние ворота качаются, каждые четвёртые — золотые. Проехал сквозь ворота — удар курантов и толчок саням. В конце салют (NewYearFX), снежинки и тепло всей группе.
-- Куранты копятся у каждого, кто был в поездке; за Goal штук — праздничная раскраска саней.
-- Для проверок: workspace.DebugDry = true — ничего не выдавать и не записывать.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Season = require(ReplicatedStorage.Shared.Season)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local NY, M = Config.NewYear, Config.Events.Midnight
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "NewYearFx"; Fx.Parent = Remotes
local rng = Random.new()

type Ring = { cf: CFrame, dist: number, z: number?, done: boolean, amp: number, gold: boolean }
type Star = { at: Vector3, dist: number, done: boolean }
type Row = { d: number, p: Vector3, dir: Vector3, y: {[number]: number}, far: boolean, lane: number, ok: boolean, x: number }
local stars: {Star} = {}
local starAt, starGot, streak, golds, run = 1, 0, 0, 0, 0
local rings: {Ring} = {}
local running = false
local hits = 0

local function base(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
local function tell() RunState.set("Chimes", if running then ("%d / %d"):format(hits, #rings) else nil) end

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
local function spotOf(r: Row, up: number): CFrame
	local at = r.p + r.dir:Cross(Vector3.yAxis).Unit * r.x
	return CFrame.lookAlong(Vector3.new(at.X, (r.y[r.lane] or r.p.Y) + up, at.Z), r.dir)
end
local function begin()
	run += 1
	local mine = run
	table.clear(rings); table.clear(stars); hits = 0; starAt = 1; starGot = 0; streak = 0; golds = 0
	local sec, b = RunState.section, base()
	if not sec or not b then return end
	rp.FilterDescendantsInstances = { workspace.Track }; op.FilterDescendantsInstances = { workspace.Track }
	local half = ((sec.biome and sec.biome.width) or 60) / 2
	local lanes = math.max(2, math.floor((half - 3) / LANE))
	local speed = (b.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local d = ((RunState.get("Distance") :: number?) or 0) + math.max(M.First, speed * 2.8)
	local rows: {Row} = {}
	local far = true
	while #rows < (M.Count + 2) * M.Gap / ROW do
		local q = RunState.roadAhead(d, 30)
		if q then d = q[2] + 50; far = true end -- на узкой и рваной дороге ворот нет
		if d > sec.endDist - 30 then break end
		local r = look(sec, d, lanes, far)
		if not r then break end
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
	for k, i in gates do
		local r = rows[i]
		-- качаются только там, где по бокам просторно
		local room = lanes
		for q = -1, 1 do
			for n = 0, lanes do
				local x = rows[i + q]
				if x.y[r.lane + n] == nil or x.y[r.lane - n] == nil then room = math.min(room, n - 1) break end
			end
		end
		local amp = if k >= 5 and k % 2 == 1 then math.clamp((room - 1) * LANE, 0, 9) else 0
		table.insert(rings, { cf = spotOf(r, M.Up), dist = r.d, z = nil, done = false, amp = if amp >= 4 then amp else 0, gold = k % M.GoldEvery == 0 })
	end
	local last = rings[#rings].dist
	for i = math.max(1, gates[1] - 8), gates[#gates] do
		local r = rows[i]
		if i % 2 == 1 or not r.ok or r.d > last then continue end
		local close = false
		for _, g in rings do if math.abs(g.dist - r.d) < 9 then close = true break end end
		if not close then table.insert(stars, { at = spotOf(r, 2.8).Position, dist = r.d, done = false }) end
	end
	running = true
	if RunState.midnightText then Remotes.Notify:FireAllClients(RunState.midnightText, "good") end
	tell()
	Fx:FireAllClients("rings", RunState.midnight())
end
-- всё, что нужно клиенту: место, размах и вид ворот, звёзды и что уже пройдено
RunState.midnight = function(): any
	local list, open, line = {}, {}, {}
	for i, r in rings do list[i] = { cf = r.cf, amp = r.amp, gold = r.gold, done = r.done } end
	for i, s in stars do line[i] = s.at; open[i] = not s.done end
	return { gates = list, stars = line, open = open }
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
-- подарки за почти полный круг: падают прямо в сани
local GIFTS = { "HotChoco", "GingerMan", "Donut", "FlareGun", "Firewood", "FuelCan", "SweetCupcake" }
local function gifts()
	local b = base()
	if not b or not RunState.MakeProp or not RunState.StowProp then return end
	local made, put = 0, 0
	for i = 1, 3 do
		local ok, m = pcall(function() return RunState.MakeProp:Invoke(GIFTS[rng:NextInteger(1, #GIFTS)], b.CFrame * CFrame.new(0, 9 + i * 2, 6)) end)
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
-- раскраска тем, кто набрал; у кого сохранение прочиталось позже — когда прочитается
local function reward(p: Player)
	if ((p:GetAttribute("Chimes") :: number?) or 0) < NY.Goal or p:GetAttribute("DataLoaded") ~= true then return end
	if DataService.giveSkin(p, NY.Skin) then Remotes.Notify:FireClient(p, "🎁 The New Year sled is yours! Put it on in the lobby workshop", "good") end
end
local function finish(success: boolean)
	if not running then return end
	running = false
	local got, total = hits, #rings
	local shine = math.floor(starGot / 12) + golds
	tell()
	table.clear(rings); table.clear(stars)
	Fx:FireAllClients("end", if success then got else 0, total)
	if not success or RunState.get("State") == "Waiting" then return end
	if got == 0 then Remotes.Notify:FireAllClients("Midnight passed quietly", "info") return end
	local dry = workspace:GetAttribute("DebugDry") == true
	local flakes = math.floor(got / 2) + shine + (if got == total then M.Full else 0)
	if got >= total * 0.75 then task.delay(1.5, gifts) end
	if dry then Remotes.Notify:FireAllClients(("Happy New Year! %d of %d chimes, +%d snowflakes (test)"):format(got, total, flakes), "good")
	elseif flakes > 0 then RunState.giveAll(("Happy New Year! %d of %d chimes, +{n} snowflakes"):format(got, total), flakes, "good")
	else Remotes.Notify:FireAllClients(("Happy New Year! %d of %d chimes"):format(got, total), "good") end
	for _, p in crew() do
		-- почти все куранты поймали — праздник согрел (а в жару остудил)
		if got >= total * 0.75 and not dry then
			p:SetAttribute("Warmth", Config.Warmth.Max)
			p:SetAttribute("Heat", math.min((p:GetAttribute("Heat") :: number?) or 0, 20))
		end
		if RunState.tainted or dry or not Season.newYear() then continue end
		local had = string.find("," .. ((p:GetAttribute("OwnedSkins") :: string?) or "") .. ",", "," .. NY.Skin .. ",", 1, true) ~= nil
		local n = DataService.addChimes(p, got)
		if had then continue end
		if n < NY.Goal then Remotes.Notify:FireClient(p, ("🔔 New Year sled: %d / %d chimes"):format(n, NY.Goal), "info") else reward(p) end
	end
end

ReplicatedStorage.RunInfo:GetAttributeChangedSignal("Event"):Connect(function()
	if RunState.get("Event") == "Midnight" then task.spawn(begin) else run += 1 end
end)
RunState.EventEnded.Event:Connect(function(kind: string, success: boolean) if kind == "Midnight" then finish(success) end end)

RunService.Heartbeat:Connect(function()
	if not running then return end
	local b = base()
	if not b then return end
	local dist = (RunState.get("Distance") :: number?) or 0
	local now = workspace:GetServerTimeNow()
	-- звёзды: собирают сани всем корпусом
	while stars[starAt] and stars[starAt].dist < dist - 30 do starAt += 1 end
	for i = starAt, #stars do
		local s = stars[i]
		if s.dist > dist + 40 then break end
		if s.done then continue end
		local q = b.CFrame:PointToObjectSpace(s.at)
		if math.abs(q.X) > 6 or math.abs(q.Z) > 15 or math.abs(q.Y) > 9 then continue end
		s.done = true; starGot += 1
		Fx:FireAllClients("star", i, starGot)
		if starGot % 4 == 0 then warm(2) end
	end
	local left = 0
	for i, r in rings do
		if r.done then continue end
		local l = r.cf:PointToObjectSpace(b.Position)
		local was = r.z
		r.z = l.Z
		-- нос смотрит в -Z ворот: пересекли плоскость — z сменил знак
		-- только рядом: за крутым поворотом плоскость дальних ворот пересекаешь издалека
		if was and was > 0 and l.Z <= 0 and was - l.Z < 40 and l.Magnitude < 60 then
			r.done = true
			if math.abs(l.X - r.amp * math.sin(now * M.Sway + i)) < M.R + (if r.amp > 0 then 1.5 else -0.5) and l.Y > -M.R - 3 and l.Y < M.R + 4 then
				hits += 1; streak += 1
				if r.gold then golds += 1; warm(12) end
				tell()
				Fx:FireAllClients("hit", i, hits, #rings, streak)
			else streak = 0; Fx:FireAllClients("miss", i) end
		elseif dist > r.dist + 45 then
			r.done = true; streak = 0
			Fx:FireAllClients("miss", i)
		end
		if not r.done then left += 1 end
	end
	if left == 0 then RunState.EndEvent:Fire("Midnight") end
end)

local function join(p: Player)
	p:GetAttributeChangedSignal("DataLoaded"):Connect(function() reward(p) end)
	reward(p)
end
-- клиент загрузился и слушает: показать ворота, если куранты уже бьют
local synced: {[Player]: boolean} = {}
Fx.OnServerEvent:Connect(function(p: Player)
	if synced[p] then return end
	synced[p] = true
	Fx:FireClient(p, "sync", if running then RunState.midnight() else nil)
end)
Players.PlayerRemoving:Connect(function(p) synced[p] = nil end)
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) end
