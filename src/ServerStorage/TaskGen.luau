--!strict
-- Обязательные задачи: дорогу что-то перекрывает, объехать нельзя. Рядом начинается тропа к месту, где есть всё нужное.
-- Здесь только постройка, правила — в TaskService: он находит модель по метке RoadTask.
--  Tunnel       — тоннель завален камнями: нужен динамит (свой или из избушки у озера)
--  IceWall      — ледяная стена: две чаши перед ней надо зажечь факелом, дровами или топливом, лёд тает на глазах
--  Drawbridge   — мост поднят, опускает его вес на весах: камни из карьера, вещи, люди
--  PowerGate    — ворота без тока: кабель тянут от радиобудки от столба к столбу
--  SnowDam      — снежный вал: его обрушивает шум (гудок, выстрелы, взрыв, колокол на вышке)
--  BrokenBridge — мост без настила: доски с лесопилки, тропа широкая — можно возить на санях
-- Дом, тропа, звери и находка у каждой преграды свои и в каждом забеге другие: их выбирает TaskSites.
-- X — инструменты TrackGen (те же, что у HazardGen) и ещё crate, stage, sideRoads, after.
local CollectionService = game:GetService("CollectionService")
local Dress = require(script.Parent.Dress)
local Relief = require(script.Parent.Relief)
local PlaceGen = require(script.Parent.PlaceGen)
local Sites = require(script.Parent.TaskSites)
local Movers = require(game:GetService("ReplicatedStorage").Shared.Movers)

local TaskGen = {}
type X = any
local GATE_W = 30 -- ширина дороги у преграды, по бокам скалы вплотную
local SAFE = { noObst = true }
local BARE = { noObst = true, noDecor = true }
local WARM, CYAN = Color3.fromRGB(255, 185, 95), Color3.fromRGB(120, 215, 255)
local WOOD = Color3.fromRGB(122, 82, 52)

local function ghost(name: string, cf: CFrame, parent: Instance, size: Vector3?): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size or Vector3.one; p.CFrame = cf; p.Transparency = 1
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = parent
	return p
end
-- невидимая стена: держит сани и людей
local function block(name: string, cf: CFrame, size: Vector3, parent: Instance): BasePart
	local p = ghost(name, cf, parent, size); p.CanCollide = true; p.CanQuery = true
	return p
end
local function light(cf: CFrame, color: Color3, range: number, power: number, parent: Instance): PointLight
	local l = Instance.new("PointLight"); l.Color = color; l.Range = range; l.Brightness = power; l.Parent = ghost("Light", cf, parent)
	return l
end
local function env(x: X, more: {[string]: any}): any
	local e = table.clone(x.base)
	for k, v in more do e[k] = v end
	return e
end
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
-- невидимая зона: её проверяет HazardService
local function zone(x: X, kind: string, cf: CFrame, size: Vector3, parent: Instance)
	local z = ghost(kind, cf, parent, size)
	z:SetAttribute("Trap", kind); x.tag(z, "RoadTrap")
end
-- точка на снегу под p
local function snow(p: Vector3): Vector3?
	local hit = workspace:Raycast(p + Vector3.yAxis * 40, Vector3.yAxis * -90, rp)
	return hit and hit.Position
end

---------------------------------------------------------------- тропа
type Camp = { L: CFrame, m: Model, x: X, side: number, wide: number, pole: {Vector3}, crate: (CFrame) -> BasePart, item: (string, CFrame) -> (), stock: (string, number, {CFrame}) -> (), place: (string, CFrame) -> Model? }
local STEP_UP = 1.5 -- на столько градусов за кусок дорога меняет уклон: без перелома
local function trail(x: X, m: Model, side: number, wide: number, look: Sites.Trail): Camp
	local c, rng = x.cur, x.rng
	local w = x.base.width
	local right = CFrame.Angles(0, c.yaw, 0).RightVector
	local o = x.copy(c)
	local A = c.P
	o.yaw = c.yaw - side * math.rad(82)
	o.P = A + right * (side * (w / 2 - 5)) - Vector3.yAxis * 0.35
	o.planePos = o.P; o.planeUp = Vector3.yAxis; o.slope = 1; o.cliff = 3; o.open = false; o.edge = nil; o.sinceCp = 0
	o.side = {}; o.cps = {}
	local rows = {}
	x.roadOf[o.side] = { rows = rows }
	table.insert(rows, { p = o.P, dist = o.dist, w = wide, up = o.planeUp, cliff = 3 })
	table.insert(o.side, { pos = o.P, dist = o.dist })
	local e = env(x, { width = wide, density = 0, ice = false, look = "faint", cpTol = 60, side = side, axis = { p = A + right * (side * (w / 2 + 26)), right = right } })
	local fires: {CFrame}, poles: {Vector3} = {}, {}
	local function note(list: any, off: number)
		local f = CFrame.Angles(0, o.yaw, 0)
		table.insert(list, CFrame.new(o.P) * f * CFrame.new(off, 0, 0))
	end
	local lamps: {CFrame} = {}
	local gaps: {{number}} = {} -- мосты: от и до, по длине тропы
	local decor: {{at: CFrame, name: string, size: number, hit: number?, glow: Color3?}} = {}
	local camps: {CFrame} = {}
	local hot = x.hot
	local mirror = if rng:NextNumber() < 0.5 then 1 else -1 -- с какой стороны тропы начинается обстановка
	local slope = 1.5
	-- кусок тропы: уклон меняется понемногу
	local function go(len: number, to: number, ee: any)
		while math.abs(to - slope) > STEP_UP + 0.01 and len > 16 do
			slope += math.sign(to - slope) * STEP_UP
			x.piece(o, 8, slope, ee, SAFE); len -= 8
		end
		slope = to
		x.straight(o, len, slope, ee, SAFE)
	end
	local iced = table.clone(e); iced.ice = true
	local half = wide / 2
	-- капканы и полыньи: по одной стороне тропы свободно, сторона меняется
	local function pits(len: number, to: number, kind: string)
		local ice = kind == "Holes"
		local n = math.max(2, math.floor(len / (if ice then 26 else 18)))
		for k = 1, n do
			local cf = x.piece(o, len / n, to, if ice and not hot then iced else e, SAFE)
			local sx = if k % 2 == 0 then mirror else -mirror
			if ice then
				local r = rng:NextNumber(3.6, 4.6)
				local at = cf * CFrame.new(sx * (half - r * 0.55), 0.04, rng:NextNumber(-3, 3)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
				local h = Dress.put(if hot then "BoilPool" else "IceHole", at, m, r / 8.4)
				if h then zone(x, if hot then "Boil" else "Hole", at * CFrame.new(0, 1, 0), Vector3.new(r * 1.7, 5, r * 1.7), h) end
			else
				for _ = 1, (if wide > 20 then 2 else 1) do
					local at = cf * CFrame.new(sx * rng:NextNumber(2.6, half - 2), 0, rng:NextNumber(-5, 5)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
					local h = Dress.put("BearTrap", at, m)
					if h then zone(x, "Trap", at * CFrame.new(0, 1, 0), Vector3.new(5, 4, 5), h) end
				end
			end
		end
		slope = to
	end
	-- валуны катаются поперёк тропы из ложбины в ложбину
	local function rolls(len: number, to: number)
		o.cliff = 7
		local n = math.floor(len / 44)
		for k = 1, n do
			local cf = x.piece(o, len / n, to, e, BARE)
			local r = rng:NextNumber(3.6, 4.4)
			local b = Dress.put("RollRock", cf, m, r / 4.3)
			if not b then continue end
			b.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- валун двигает клиент: частями приходить нельзя
			b:SetAttribute("Mover", "Roll"); b:SetAttribute("CF", cf); b:SetAttribute("Period", rng:NextNumber(9.4, 11)); b:SetAttribute("Phase", k / n)
			local span = half + 14 + rng:NextNumber(30, 36)
			for key, v in { Half = half, Span = span, R = r, Len = r * 1.6, Hit = 40, Reach = 150 } do b:SetAttribute(key, v) end
			CollectionService:AddTag(b, "Mover")
			table.insert(x.after, function()
				local list: {string} = {}
				local cells, last = math.ceil((span + 8) / Movers.STEP), 0
				for i = -cells, cells do
					local px, y = i * Movers.STEP, 0
					if math.abs(px) > half + 1 then
						local hit = workspace:Raycast(cf * Vector3.new(px, 60, 0), cf.UpVector * -90, rp)
						y = if hit then cf:PointToObjectSpace(hit.Position).Y else last
					end
					last = y
					table.insert(list, string.format("%.2f", y))
				end
				b:SetAttribute("Path", table.concat(list, ","))
				b:PivotTo((Movers.at(b, 0)))
			end)
		end
		o.cliff = 3; slope = to
	end
	for i, s in look.Steps do
		local to = s.S or 1.5
		local ee = if s.Do == "Ice" and not hot then iced else e
		if s.T then
			if math.abs(to - slope) > STEP_UP then go(math.abs(to - slope) / STEP_UP * 8 + 17, to, ee) end
			x.turn(o, side * s.T, 78, to, ee, true); slope = to
		elseif s.Rope then
			local n, id = math.floor(s.Rope / 10), rng:NextInteger(1, 1e6)
			local g0 = o.dist - o.side[1].dist
			local deck = env(x, { width = 13, density = 0, ice = false, cpTol = 40, side = side, axis = e.axis })
			for k = 1, n do
				o.sinceCp = 0
				x.piece(o, 10, 2.5 - 2.5 * (k - 1) / (n - 1), deck, { bridge = true, rope = { RopeId = id, RopeU = (k - 0.5) / n, RopeL = n * 10 }, noObst = true, noDecor = true })
			end
			table.insert(gaps, { g0, o.dist - o.side[1].dist }); slope = 0
		else
			local len = s.G :: number
			local function build(part: number)
				if s.Do == "Traps" or s.Do == "Holes" then pits(part, to, s.Do :: string)
				elseif s.Do == "Roll" then rolls(part, to)
				else go(part, to, ee) end
			end
			if s.Fire or s.Tent then
				build(len / 2)
				if s.Fire then note(fires, (if i % 2 == 0 then 1 else -1) * (half + 8)) end
				if s.Tent then note(camps, mirror * (half + 15)) end
				build(len / 2)
			else build(len) end
		end
	end
	local full = o.dist - o.side[1].dist
	local function bridged(d: number, pad: number): boolean
		for _, q in gaps do if d > q[1] - pad and d < q[2] + pad then return true end end
		return false
	end
	-- точка тропы: сколько прошли от начала
	local function spot(d: number): CFrame
		local k = 1
		while k < #o.side - 1 and o.side[k + 1].dist - o.side[1].dist < d do k += 1 end
		local a, b = o.side[k], o.side[k + 1]
		local t = math.clamp((d + o.side[1].dist - a.dist) / math.max(b.dist - a.dist, 0.01), 0, 1)
		local dir = (b.pos - a.pos) * Vector3.new(1, 0, 1)
		return CFrame.lookAlong(a.pos:Lerp(b.pos, t), if dir.Magnitude > 0.01 then dir.Unit else Vector3.zAxis)
	end
	if look.Line then
		local sx, d = mirror, 26
		while d < full - 14 do
			if not bridged(d, 12) then
				local off = half + 6 + rng:NextNumber(0, 5)
				table.insert(decor, { at = spot(d) * CFrame.new(sx * off, 0, 0) * CFrame.Angles(0, math.pi / 2 + rng:NextNumber(-0.35, 0.35), 0), name = look.Line[1], size = look.Line[3] * rng:NextNumber(0.85, 1.15), hit = look.Line[4], glow = look.Line[5] })
			end
			sx = -sx; d += look.Line[2] * rng:NextNumber(0.8, 1.2)
		end
	end
	-- столбы вдоль тропы через равные шаги: от одного до другого хватает кабеля (START.PowerGate). Мост — пролётом от края до края
	local power = m:GetAttribute("Kind") == "PowerGate"
	if power then
		local rf = CFrame.lookAlong(A, Vector3.yAxis:Cross(right))
		table.insert(lamps, rf * CFrame.new(side * 22.5, 0, -150)); table.insert(lamps, rf * CFrame.new(side * (w / 2 + 3), 0, -76))
	end
	if power or look.Lamps then
		local parts, from = {}, 0
		for _, q in gaps do table.insert(parts, { from, q[1] - 7 }); from = q[2] + 7 end
		table.insert(parts, { from, full })
		for _, q in parts do
			local steps = math.max(1, math.ceil((q[2] - q[1]) / 84))
			for k = 0, steps do table.insert(lamps, spot(q[1] + (q[2] - q[1]) * k / steps) * CFrame.new(side * -(half + 3), 0, 0)) end
		end
	end
	for _, r in rows do (r :: any).fill = true end
	-- поляна в конце
	local f = CFrame.Angles(0, o.yaw, 0).LookVector
	local y = o.P.Y - 0.5
	local C = Vector3.new(o.P.X, y, o.P.Z) + f * 40
	local L = CFrame.lookAt(C, C - f)
	table.insert(rows, { p = Vector3.new(C.X, o.P.Y, C.Z) + f * 60, dist = o.dist + 100, w = wide, up = Vector3.yAxis, cliff = 3, fill = true } :: any)
	table.insert(x.pads, { cf = L * CFrame.new(0, 0, 4), hx = 42, hz = 40, y = y - Relief.SKIN, margin = 46 })
	table.insert(o.side, { pos = C, dist = o.dist + 40 }); table.insert(o.side, { pos = C + f * 60, dist = o.dist + 100 })
	table.insert(x.sideRoads, o.side); table.insert(x.roads, { rows = rows })
	-- деревья не растут на самой тропе
	for i = #x.decor, 1, -1 do
		local p = x.decor[i].p
		for _, q in o.side do
			if math.abs(q.pos.X - p.X) < 14 + wide / 2 and math.abs(q.pos.Z - p.Z) < 14 + wide / 2 then table.remove(x.decor, i) break end
		end
	end
	local at = -math.huge
	for _, q in o.side do
		if q.dist - at >= 22 then at = q.dist; ghost("TrailPoint", CFrame.new(q.pos), m) end
	end
	table.insert(x.after, function()
		for i, l in lamps do
			local p = snow(l.Position)
			if not p then continue end
			do
				local post = Dress.put("LampPost", CFrame.new(p - Vector3.yAxis * 0.3) * l.Rotation * CFrame.Angles(0, side * math.pi / 2, 0), m)
				if post then
					post.Name = "Lamp"; post:SetAttribute("N", i)
					block("Post", CFrame.new(p + Vector3.yAxis * 5), Vector3.new(0.8, 10, 0.8), post)
				end
			end
		end
		for _, d in decor do
			local p = snow(d.at.Position)
			if not p then continue end
			Dress.put(d.name, CFrame.new(p - Vector3.yAxis * 0.25) * d.at.Rotation, m, d.size, d.hit)
			if d.glow then light(CFrame.new(p + Vector3.yAxis * 3), d.glow, 20, 1.1, m) end
		end
		for _, l in camps do
			local p = snow(l.Position)
			if not p then continue end
			-- привал: палатка лицом к тропе, сбоку следы стоянки
			local cf = CFrame.new(p - Vector3.yAxis * 0.2) * l.Rotation * CFrame.Angles(0, mirror * math.pi / 2, 0)
			Dress.place("Tent", cf * CFrame.new(-5, 0, 6), m)
			Dress.put("LogFallen", cf * CFrame.new(5, 0, 2) * CFrame.Angles(0, 0.5, 0), m, 0.7, 0.8)
			local g = ghost("PropSpawn", cf * CFrame.new(3, 0.5, 6), m)
			g:SetAttribute("ItemId", ({ "CanStew", "Tea", "Coffee", "Beans" })[rng:NextInteger(1, 4)]); CollectionService:AddTag(g, "PropSpawn")
			table.insert(fires, l * CFrame.new(-mirror * 7, 0, 3))
		end
		if hot then return end
		for _, l in fires do
			local p = snow(l.Position)
			if not p then continue end
			local fire = Dress.put("CampFire", CFrame.new(p - Vector3.yAxis * 0.1), m, 0.85)
			local em = fire and fire:FindFirstChild("Ember")
			if em and em:IsA("BasePart") then
				local fl = Instance.new("Fire"); fl.Size = 5; fl.Heat = 8; fl.Parent = em
				local li = Instance.new("PointLight"); li.Color = Color3.fromRGB(255, 160, 70); li.Range = 30; li.Brightness = 1.6; li.Parent = em
				CollectionService:AddTag(em, "Campfire")
			end
			Dress.put("LogFallen", CFrame.new(p) * l.Rotation * CFrame.new(0, 0, 6) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), m, 0.7, 0.8)
		end
	end)
	local function item(id: string, cf: CFrame)
		local g = ghost("PropSpawn", L * cf, m); g:SetAttribute("ItemId", id); CollectionService:AddTag(g, "PropSpawn")
	end
	return { L = L, m = m, x = x, side = side, wide = wide, pole = poles,
		crate = function(cf: CFrame): BasePart return x.crate(m, L * cf, x.stage, true) end,
		item = item,
		-- запас того, без чего дорогу не открыть: TaskService следит, чтобы он не кончился
		stock = function(id: string, n: number, at: {CFrame})
			for i, cf in at do local g = ghost("Stock", L * cf, m); g:SetAttribute("ItemId", id); g:SetAttribute("N", i) end
			m:SetAttribute("Stock", id); m:SetAttribute("StockMin", n)
		end,
		place = function(name: string, cf: CFrame): Model?
			return Dress.place(name, L * cf, m)
		end }
end
-- замёрзшее озеро за поляной
local function lake(c: Camp, cf: CFrame, r: number)
	local at = c.L * cf
	table.insert(c.x.pads, { cf = at, hx = r * 0.8, hz = r * 0.8, y = c.L.Position.Y - Relief.SKIN - 0.5, margin = 40 })
	local ice = Instance.new("Part"); ice.Name = "Lake"; ice.Shape = Enum.PartType.Cylinder; ice.Anchored = true
	ice.Size = Vector3.new(1, r * 2, r * 2); ice.CFrame = at * CFrame.new(0, -0.62, 0) * CFrame.Angles(0, 0, math.pi / 2)
	ice.Color = Color3.fromRGB(150, 205, 232); ice.Material = Enum.Material.Ice; ice.Reflectance = 0.08; ice:SetAttribute("Surface", "Ice"); ice.Parent = c.m
	for i = 1, 7 do
		local a = i / 7 * 6.28 + c.x.rng:NextNumber(-0.3, 0.3)
		Dress.put(if i % 2 == 0 then "DriftB" else "RocksSnow", at * CFrame.new(math.cos(a) * r, -0.7, math.sin(a) * r) * CFrame.Angles(0, a, 0), c.m, c.x.rng:NextNumber(0.9, 1.3))
	end
	Dress.put("IceHole", at * CFrame.new(-r * 0.3, -0.1, r * 0.1), c.m, 0.6)
end
-- во дворе: место для нужной вещи, логово за углом поляны и находка рядом с ним
local YARD = { CFrame.new(16, 0, -17), CFrame.new(21, 0, -13), CFrame.new(26, 0, -18), CFrame.new(19, 0, -23), CFrame.new(28, 0, -12), CFrame.new(24, 0, -25) }
local DEN, FIND = CFrame.new(37, 0, 30), Vector3.new(36, 0, 15)
-- логово у поляны: стая ждёт там и бросается на тех, кто подошёл
local function wolves(c: Camp, gate: CFrame, cf: CFrame)
	local t = ghost("WolfTrigger", gate + Vector3.yAxis * 3, c.m)
	t:SetAttribute("DenAt", (c.L * cf).Position); t:SetAttribute("Lair", true); CollectionService:AddTag(t, "WolfTrigger")
end

-- дом, двор, звери и находка по плану (TaskSites). need — нужная вещь и сколько её лежит
local function site(c: Camp, gate: CFrame, plan: Sites.Plan, need: string?, count: number, least: number)
	local d, m, x = plan.House, c.m, c.x
	local rng = x.rng
	m:SetAttribute("Say", d.Say); m:SetAttribute("House", d.Id)
	local function part(cf: CFrame, prefer: string?)
		local g = ghost("PartSpawn", c.L * cf * CFrame.Angles(0, math.pi / 2, 0), m)
		g:SetAttribute("Prefer", prefer); CollectionService:AddTag(g, "PartSpawn")
	end
	if d.Model then
		local home = Instance.new("Model"); home.Name = "Site"; home.Parent = m
		home:SetAttribute("Stage", x.stage)
		local L = c.L * d.At
		local look = Dress.place(d.Model, L, home)
		local fill = d.Fill and PlaceGen.FILL[d.Fill]
		if look and fill then
			fill({ m = home, look = look, L = L, rng = rng, biome = x.biome,
				crate = function(cf: CFrame) return c.crate(d.At * cf) end,
				item = function(id: string, cf: CFrame, chance: number?) if rng:NextNumber() <= (chance or 1) then c.item(id, d.At * cf) end end,
				part = function(cf: CFrame, chance: number?, prefer: string?) if rng:NextNumber() <= (chance or 1) * 0.35 then part(d.At * cf, prefer) end end } :: any)
		end
	end
	if d.Id == "Radio" then
		c.crate(CFrame.new(20, 0, -2) * CFrame.Angles(0, -0.4, 0)); c.crate(CFrame.new(-30, 0, -2) * CFrame.Angles(0, 1, 0))
		c.item("Battery", CFrame.new(3, 0.6, 9)); c.item("Coffee", CFrame.new(8, 0.6, 10))
	elseif d.Id == "Cabin" then
		c.crate(CFrame.new(-6, 0.6, 12)); c.crate(CFrame.new(30, 0, -2) * CFrame.Angles(0, -0.7, 0))
		c.item("Axe", CFrame.new(9, 0, -6)); c.item("Beans", CFrame.new(-12, 0.8, 9)); c.item("Tea", CFrame.new(-9, 0.8, 8))
	elseif d.Id == "Quarry" then
		c.crate(CFrame.new(24, 0, 14) * CFrame.Angles(0, -0.6, 0)); c.item("Pickaxe", CFrame.new(8, 0, 8)); c.item("CanPeas", CFrame.new(-10, 0, 6))
	end
	if d.Crate then c.crate(CFrame.new(-26, 0, -18) * CFrame.Angles(0, 0.8, 0)) end
	if need then
		local at: {CFrame} = {}
		if d.Stock then for i, cf in d.Stock do at[i] = d.At * cf end else for i = 1, count do at[i] = YARD[i] end end
		c.stock(need, least, at)
	end
	for _, v in d.Near or {} do
		local cf = CFrame.new(v[2], -0.2, v[3]) * CFrame.Angles(0, v[4], 0)
		if v[6] == 0 then c.place(v[1], cf) else Dress.put(v[1], c.L * cf, m, v[5], v[6]) end
	end
	light(c.L * CFrame.new(0, 9, -8), WARM, 38, 1.1, m)
	if d.Lake then lake(c, CFrame.new(14, 0, 64), 34) end
	-- звери
	local mob = plan.Mob
	m:SetAttribute("Mob", mob)
	if mob == "Wolves" then wolves(c, gate, DEN)
	elseif mob ~= "Quiet" then
		local at = DEN
		if mob == "Seal" then
			at = CFrame.new(46, 0, 44)
			lake(c, at, 22)
		end
		m:SetAttribute("Beast", mob); m:SetAttribute("BeastNear", Sites.NEAR[mob])
		ghost("BeastSpot", c.L * at, m)
	end
	-- находка у логова
	for i, id in plan.Find do
		local cf = CFrame.new(FIND + Vector3.new(0, 0, (i - 1) * -3.2))
		if id == "Part" then part(cf) else c.item(id, cf) end
	end
	Dress.put(if x.hot then "LogFallen" else "DriftB", c.L * CFrame.new(FIND + Vector3.new(4.5, -0.6, -3)) * CFrame.Angles(0, 1.5, 0), m, 0.8)
end

---------------------------------------------------------------- преграды. cf — середина дороги, вперёд -Z
type Gate = (x: X, m: Model, cf: CFrame, e: any, side: number, plan: Sites.Plan) -> ((c: Camp) -> ())
local GATE: {[string]: Gate} = {}
TaskGen.KINDS = { "Tunnel", "PowerGate", "SnowDam", "Drawbridge", "IceWall", "BrokenBridge" }
local WIDE = { Drawbridge = 26, BrokenBridge = 26 } :: {[string]: number} -- по этой тропе проходят и сани

function GATE.Tunnel(x, m, cf, e, _side, plan)
	local rng = x.rng
	local len = 84
	x.straight(x.cur, len, 1, e, BARE)
	for i, z in { 1, 27, 54, 82 } do
		local at = cf * CFrame.new(0, -0.02 * z, -z)
		Dress.fit("RopePost", at, m, Vector3.new(1.55, 0.98, 1.2))
		for _, sx in { -1, 1 } do block("Post", at * CFrame.new(sx * 13.4, 9, 0), Vector3.new(2, 18, 2), m) end
		if i > 1 then light(at * CFrame.new(0, 14, 0), WARM, 34, 1.4, m) end
	end
	-- гора над дорогой: своды выше у середины
	table.insert(x.after, function()
		local T = workspace.Terrain
		local steep, cap = x.steep, x.ground
		for z = 0, len, 6 do
			for lx = -42, 42, 6 do
				local d = math.min(z, len - z)
				local top = 27 + math.min(d, 26) * 0.55 + 7 * math.noise(lx / 23, z / 19, x.stage) + math.abs(lx) * 0.35
				local low = if math.abs(lx) < 23 then 20.5 - 5 * (math.abs(lx) / 23) ^ 2 else 2
				local at = cf * CFrame.new(lx, 0, -z)
				T:FillBlock(at * CFrame.new(0, (top + low) / 2, 0), Vector3.new(8, top - low, 8), steep)
				T:FillBlock(at * CFrame.new(0, top + 1, 0), Vector3.new(8, 3, 8), cap)
				for _, k in { Vector3.new(-6, 0, -6), Vector3.new(6, 0, 6), Vector3.new(-6, 0, 6), Vector3.new(6, 0, -6) } do Relief.raise(at.Position + k, at.Y + top + 8) end
			end
			if z % 24 == 0 then task.wait() end
		end
	end)
	-- завал
	local R = Instance.new("Model"); R.Name = "Rubble"; R.Parent = m
	local names = { "BoulderA", "BoulderB", "BoulderC", "BoulderA", "BoulderC" }
	for row = 0, 1 do
		for k = -2, 2 do
			for lay = 0, 2 do
				if lay == 2 and math.abs(k) == 2 then continue end
				local s = rng:NextNumber(0.85, 1.2) * (if lay == 0 then 1.15 else 1)
				Dress.put(names[rng:NextInteger(1, #names)], cf * CFrame.new(k * 6.3 + (if lay % 2 == 1 then 2.4 else 0) + rng:NextNumber(-1, 1), lay * 5.2 - 0.4, -9 - row * 7 - lay * 1.2)
					* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)), R, s)
			end
		end
	end
	for _, v in { { -9, -3, 0.5 }, { 8, -4, -0.7 } } do
		Dress.put("LogFallen", cf * CFrame.new(v[1], 0.4, v[2]) * CFrame.Angles(0.25, v[3], 0.15), R, 1)
	end
	block("Plug", cf * CFrame.new(0, 10, -12), Vector3.new(46, 21, 13), m)
	light(cf * CFrame.new(0, 9, 6), WARM, 26, 1, m)
	return function(c) site(c, cf, plan, "Dynamite", 3, 1) end
end

function GATE.IceWall(x, m, cf, e, _side, plan)
	x.straight(x.cur, 44, 1, e, BARE)
	local I = Instance.new("Model"); I.Name = "Ice"; I.Parent = m
	for _, v in { { "IceSpireA", -19, -13, 0.8, 0.4 }, { "IceSpireB", 1, -15, 1.05, 2.2 }, { "IceSpireA", 20, -14, 0.74, 2.6 }, { "IceSpireC", -9, -8, 0.8, 0.2 }, { "IceSpireC", 11, -8, 0.86, 3.3 },
		{ "IceSpireB", -31, -12, 0.85, 1 }, { "IceSpireB", 31, -13, 0.8, 4 }, { "IceSpireC", -24, -7, 0.7, 5 }, { "IceSpireC", 25, -7, 0.7, 1.2 }, { "ShrineIce", -9, -12, 1.35, 0.1 }, { "ShrineIce", 10, -12, 1.3, -0.12 } } :: {{any}} do
		local s = Dress.put(v[1], cf * CFrame.new(v[2], -1, v[3]) * CFrame.Angles(0, v[5], 0), I, v[4])
		if s then s.Name = "Slab" end
	end
	for _, v in { { -7, -4 }, { 8, -4.4 } } do
		local s = Dress.put("IceBlockA", cf * CFrame.new(v[1], -0.8, v[2]) * CFrame.Angles(0, x.rng:NextNumber(0, 6), 0), I, 0.8)
		if s then s.Name = "Slab" end
	end
	block("Plug", cf * CFrame.new(0, 12, -11), Vector3.new(60, 26, 10), m)
	light(cf * CFrame.new(0, 12, 2), CYAN, 34, 0.5, m)
	for i, sx in { -1, 1 } do
		local b = Dress.put("Brazier", cf * CFrame.new(sx * 9.5, 0, 6), m, 1.7, 0.7)
		if b then b.Name = "Hearth"; b:SetAttribute("N", i) end
	end
	return function(c)
		site(c, cf, plan, "Firewood", 5, 3)
		c.item("Torch", CFrame.new(-17, 0, -16))
	end
end

function GATE.Drawbridge(x, m, cf, e, side, plan)
	local rng = x.rng
	local len = 44
	x.straight(x.cur, 26, 1, e, BARE)
	local near = x.flatCF(x.cur.P, x.cur.yaw)
	x.cur.sinceCp = 0
	x.piece(x.cur, len, 0, e, { gap = 130, noObst = true, noDecor = true })
	x.straight(x.cur, 36, 1, e, BARE)
	-- полотно поднято торчком на ближнем краю: пока не опустишь, в пропасть не съехать
	local D = Instance.new("Model"); D.Name = "Deck"
	local slab = block("Road", near * CFrame.new(0, -0.75, -len / 2 - 1), Vector3.new(24, 1.5, len + 6), D)
	slab.Material = Enum.Material.WoodPlanks
	for k = 0, 3 do Dress.fit("TimberSpan", near * CFrame.new(0, 0.02, 1.2 - (k + 0.5) * 12.5), D, Vector3.new(24 / 50, 0.12, 12.6 / 20)) end
	D.WorldPivot = near
	D:SetAttribute("Down", near); D:PivotTo(near * CFrame.Angles(math.rad(74), 0, 0))
	D.Parent = m
	Dress.fit("RopePost", near * CFrame.new(0, 0, 3), m, Vector3.new(1.5, 1.25, 1.2))
	for _, sx in { -1, 1 } do
		block("Post", near * CFrame.new(sx * 13, 11, 3), Vector3.new(2, 22, 2), m)
		Dress.put("BoulderB", near * CFrame.new(sx * 18, -1, 1) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), m, 1.2, 0.8)
	end
	-- весы
	local S = near * CFrame.new(side * 9, 0, 17)
	Dress.put("PressPlate", S * CFrame.new(0, -0.35, 0), m, 1.5)
	local pad = Dress.put("PressPad", S * CFrame.new(0, 0.3, 0), m, 1.55)
	if pad then
		pad.Name = "Scale"
		local top = block("Top", S * CFrame.new(0, 0.55, 0), Vector3.new(8.6, 0.8, 8.6), pad); top.Material = Enum.Material.Metal
	end
	light(S * CFrame.new(0, 5, 0), CYAN, 18, 1, m)
	return function(c) site(c, near, plan, "Stone", 5, 4) end
end

function GATE.PowerGate(x, m, cf, e, side, plan)
	x.straight(x.cur, 44, 1, e, BARE)
	local at = cf * CFrame.new(0, 0, -10)
	Dress.put("PressFrame", at, m)
	local door = Dress.put("BunkerDoor", at * CFrame.new(0, 0, 0), m, 2.15)
	if door then door.Name = "Door"; block("Leaf", at * CFrame.new(0, 10, 0), Vector3.new(20, 20, 2.4), door) end
	for _, sx in { -1, 1 } do
		block("Post", at * CFrame.new(sx * 23, 12, 0), Vector3.new(27, 26, 7), m)
		Dress.put("PassBoulderA", at * CFrame.new(sx * 21, -1, -1) * CFrame.Angles(0, sx * 0.5, 0), m, 1.5)
		Dress.put("PassBoulderB", at * CFrame.new(sx * 29, -1, 3) * CFrame.Angles(0, sx * 1.7, 0), m, 1.9)
	end
	local panel = Dress.put("PowerPanel", cf * CFrame.new(side * 11, 0, 2) * CFrame.Angles(0, side * math.pi / 2, 0), m, 0.8, 0.8)
	if panel then panel.Name = "Panel" end
	local lamp = light(at * CFrame.new(0, 22, 4), Color3.fromRGB(255, 70, 60), 26, 1, m); (lamp.Parent :: Instance).Name = "GateLight"
	return function(c)
		site(c, cf, plan, nil, 0, 0)
		local reel = Dress.put("CableSpool", c.L * CFrame.new(-11, 0, -19), c.m, 0.8, 0.85)
		if reel then reel.Name = "Reel" end
	end
end

function GATE.SnowDam(x, m, cf, e, _side, plan)
	local rng = x.rng
	x.straight(x.cur, 60, 1, e, BARE)
	local S = Instance.new("Model"); S.Name = "Snow"; S.Parent = m
	Dress.fit("AvalancheWall", cf * CFrame.new(0, -1, -12), S, Vector3.new(1.05, 1.25, 1))
	Dress.fit("AvalancheWall", cf * CFrame.new(3, -1, -27) * CFrame.Angles(0, math.pi, 0), S, Vector3.new(1.1, 1.05, 1))
	for i = 1, 5 do Dress.put("DriftC", cf * CFrame.new(-24 + i * 8, -0.6, -1 + rng:NextNumber(-2, 2)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), S, rng:NextNumber(0.8, 1.1)) end
	block("Plug", cf * CFrame.new(0, 11, -18), Vector3.new(66, 24, 24), m)
	-- козырёк висит над дорогой и сыплется, когда шумно
	table.insert(x.after, function()
		for i = 1, 14 do
			local sx = if i % 2 == 0 then 1 else -1
			local hit = workspace:Raycast((cf * CFrame.new(0, rng:NextNumber(26, 44), -30 + i * 3.4)).Position, cf.RightVector * sx * 90, rp)
			if not hit then continue end
			local k = Dress.put("SnowClumpL", CFrame.new(hit.Position - cf.RightVector * sx * 1.5 - Vector3.yAxis * 3) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), S, rng:NextNumber(1.3, 2.1))
			if k then k.Name = "Clump" end
		end
	end)
	return function(c)
		site(c, cf, plan, nil, 0, 0)
		-- колокол висит на раме во дворе
		local B = c.L * CFrame.new(18, 0, -18)
		Dress.fit("RopePost", B, c.m, Vector3.one * 0.62)
		for _, sx in { -1, 1 } do block("Post", B * CFrame.new(sx * 5.4, 5.5, 0), Vector3.new(1.2, 11, 1.2), c.m) end
		local g = ghost("BellRope", B * CFrame.new(0, 3.6, 0), c.m); g:SetAttribute("Top", (B * CFrame.new(0, 8, 0)).Position)
		local kit = game:GetService("ReplicatedStorage"):FindFirstChild("SledDecor")
		local src = kit and kit:FindFirstChild("NoseBell")
		if src and src:IsA("Model") then
			local bell = src:Clone(); bell.Name = "Bell"; bell:ScaleTo(1.9)
			for _, d in bell:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end end
			local bcf = bell:GetBoundingBox()
			bell:PivotTo(B * CFrame.new(0, 7.3, 0) * bcf.Rotation:Inverse() * CFrame.new(-bcf.Position) * bell:GetPivot()); bell.Parent = c.m
		end
		-- верёвка до колокола
		local rope = Instance.new("Part"); rope.Name = "Rope"; rope.Anchored = true; rope.CanCollide = false; rope.Shape = Enum.PartType.Cylinder; rope.Color = Color3.fromRGB(176, 138, 92); rope.Material = Enum.Material.Fabric
		rope.Size = Vector3.new(3, 0.3, 0.3); rope.CFrame = B * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, math.pi / 2); rope.Parent = c.m
		c.item("Dynamite", CFrame.new(-17, 0, -14)); if plan.House.Id ~= "Ship" then c.item("FlareGun", CFrame.new(-15, 0, -21)) end
	end
end

function GATE.BrokenBridge(x, m, cf, e, _side, plan)
	local rng = x.rng
	local len = 48
	x.straight(x.cur, 20, 1, e, BARE)
	local near = x.flatCF(x.cur.P, x.cur.yaw)
	x.cur.sinceCp = 0
	x.piece(x.cur, len, 0, e, { gap = 130, noObst = true, noDecor = true })
	x.straight(x.cur, 36, 1, e, BARE)
	m:SetAttribute("Gap", near); m:SetAttribute("GapLen", len)
	-- балки уцелели: по ним видно, куда класть настил
	for _, sx in { -7, 7 } do
		local b = Instance.new("Part"); b.Name = "Girder"; b.Shape = Enum.PartType.Cylinder; b.Anchored = true; b.Color = WOOD; b.Material = Enum.Material.Wood
		b.Size = Vector3.new(len + 14, 2.2, 2.2); b.CFrame = near * CFrame.new(sx, -2.4, -len / 2) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(rng:NextNumber(0, 6), 0, 0); b.Parent = m
	end
	for _, sx in { -1, 1 } do Dress.put("FenceBroken", near * CFrame.new(sx * 13.5, -0.4, 4) * CFrame.Angles(0, sx * 1.35, 0), m, 0.9, 0.7) end
	Dress.put("PlankPile", near * CFrame.new(12, 0, 12) * CFrame.Angles(0, 0.7, 0), m, 0.7)
	return function(c) site(c, cf, plan, "Planks", 6, 4) end
end

---------------------------------------------------------------- вся задача: подъезд, тропа, преграда, выезд
function TaskGen.has(kind: string): boolean return GATE[kind] ~= nil end
-- plan — дом, тропа, звери и находка (Sites.plan). Без него — случайные: кусок по заказу админки
function TaskGen.build(kind: string, x: X, want: Sites.Plan?): Model
	local plan = want or Sites.plan(kind, x.rng:NextInteger(1, #Sites.ORDER), x.rng:NextInteger(0, 999), x.biome, x.hot)
	local c = x.cur
	local w = x.base.width
	local side = if x.rng:NextNumber() < 0.5 then -1 else 1
	local m = Instance.new("Model"); m.Name = "Task_" .. kind
	m:SetAttribute("Kind", kind); m:SetAttribute("Side", side); m:SetAttribute("Stage", x.stage); m:SetAttribute("Hot", x.hot)
	local right = CFrame.Angles(0, c.yaw, 0).RightVector
	c.cliff = 3
	local calm = env(x, { density = 0, side = -side, axis = { p = c.P, right = right } })
	x.straight(c, 70, 1, calm, SAFE)
	local wide = WIDE[kind] or 17
	m:SetAttribute("Trail", plan.Trail.Id)
	local camp = trail(x, m, side, wide, plan.Trail)
	x.straight(c, 110, 1, calm, SAFE)
	x.taper(c, 60, w, GATE_W, 1, calm)
	c.cliff = 8
	local e = env(x, { width = GATE_W, density = 0, cpTol = 60, ice = false })
	x.straight(c, 44, 1, e, BARE)
	local cf = x.flatCF(c.P, c.yaw)
	m:SetAttribute("Gate", cf)
	local fill = GATE[kind](x, m, cf, e, side, plan)
	c.cliff = nil
	x.taper(c, 60, GATE_W, w, 1, x.base)
	x.straight(c, 60, 1, x.base, SAFE)
	fill(camp)
	-- преграду видно издалека: деревьев перед ней нет
	for i = #x.decor, 1, -1 do
		local lp = cf:PointToObjectSpace(x.decor[i].p)
		if lp.Z > -110 and lp.Z < 130 and math.abs(lp.X) < 27 + math.max(0, lp.Z) * 0.25 then table.remove(x.decor, i) end
	end
	-- мелочь на поляне
	for i, n in { "BranchPile", "ChopBlock", "BarrelRust", "RocksSnow" } do
		Dress.put(n, camp.L * CFrame.new(if i % 2 == 0 then 39 else -40, -0.2, -26 + i * 9) * CFrame.Angles(0, i * 1.7, 0), m, 1, 0.8)
	end
	m:SetAttribute("Camp", camp.L)
	return m
end
return TaskGen
