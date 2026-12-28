--!strict
-- Обязательные задачи: дорогу что-то перекрывает, объехать нельзя. Рядом начинается тропа к месту, где есть всё нужное.
-- Здесь только постройка, правила — в TaskService: он находит модель по метке RoadTask.
--  Tunnel       — тоннель завален камнями: нужен динамит (свой или из избушки у озера)
--  IceWall      — ледяная стена: две чаши перед ней надо зажечь факелом, дровами или топливом, лёд тает на глазах
--  Drawbridge   — мост поднят, опускает его вес на весах: камни из карьера, вещи, люди
--  PowerGate    — ворота без тока: кабель тянут от радиобудки от столба к столбу
--  SnowDam      — снежный вал: его обрушивает шум (гудок, выстрелы, взрыв, колокол на вышке)
--  BrokenBridge — мост без настила: доски с лесопилки, тропа широкая — можно возить на санях
-- X — инструменты TrackGen (те же, что у HazardGen) и ещё crate, stage, sideRoads, after.
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local Relief = require(script.Parent.Relief)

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
-- точка на снегу под p
local function snow(p: Vector3): Vector3?
	local hit = workspace:Raycast(p + Vector3.yAxis * 40, Vector3.yAxis * -90, rp)
	return hit and hit.Position
end

---------------------------------------------------------------- тропа
type Camp = { L: CFrame, m: Model, x: X, side: number, wide: number, pole: {Vector3}, crate: (CFrame) -> BasePart, item: (string, CFrame) -> (), stock: (string, number, {CFrame}) -> (), place: (string, CFrame) -> Model? }
local function trail(x: X, m: Model, side: number, wide: number): Camp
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
	local bend = rng:NextNumber(24, 30)
	local legs = { { 0, 62 }, { -bend, 58 }, { bend * 2 + 6, 86 }, { -bend * 1.6, 70 } }
	local lamps: {CFrame} = {}
	for i, leg in legs do
		if leg[1] ~= 0 then x.turn(o, side * leg[1], 78, 1.5, e, true) end
		x.straight(o, leg[2] / 2, 1.5, e, SAFE)
		if i > 1 then note(fires, (if i % 2 == 0 then 1 else -1) * (wide / 2 + 8)) end
		x.straight(o, leg[2] / 2, 1.5, e, SAFE)
	end
	-- столбы вдоль тропы через равные шаги: от одного до другого хватает кабеля (START.PowerGate)
	local full = o.dist - o.side[1].dist
	local steps = math.ceil(full / 84)
	local nextAt = 0
	if m:GetAttribute("Kind") == "PowerGate" then
		local rf = CFrame.lookAlong(A, Vector3.yAxis:Cross(right))
		table.insert(lamps, rf * CFrame.new(side * 22.5, 0, -150)); table.insert(lamps, rf * CFrame.new(side * (w / 2 + 3), 0, -76))
	end
	for i, q in o.side do
		local d = q.dist - o.side[1].dist
		if d < nextAt - 4 then continue end
		nextAt += full / steps
		local a, b = o.side[math.max(1, i - 1)].pos, o.side[math.min(#o.side, i + 1)].pos
		local dir = (b - a) * Vector3.new(1, 0, 1)
		table.insert(lamps, CFrame.lookAlong(q.pos, dir.Unit) * CFrame.new(side * -(wide / 2 + 3), 0, 0))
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
	local hot = x.hot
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
-- логово у поляны: стая ждёт там и бросается на тех, кто подошёл
local function wolves(c: Camp, gate: CFrame, cf: CFrame)
	local t = ghost("WolfTrigger", gate + Vector3.yAxis * 3, c.m)
	t:SetAttribute("DenAt", (c.L * cf).Position); t:SetAttribute("Lair", true); CollectionService:AddTag(t, "WolfTrigger")
end

---------------------------------------------------------------- преграды. cf — середина дороги, вперёд -Z
type Gate = (x: X, m: Model, cf: CFrame, e: any, side: number) -> ((c: Camp) -> ())
local GATE: {[string]: Gate} = {}
TaskGen.KINDS = { "Tunnel", "PowerGate", "SnowDam", "Drawbridge", "IceWall", "BrokenBridge" }
TaskGen.COLD = { IceWall = true, SnowDam = true } :: {[string]: boolean} -- в жарких местах их не бывает
local WIDE = { Drawbridge = 26, BrokenBridge = 26 } :: {[string]: number} -- по этой тропе проходят и сани

function GATE.Tunnel(x, m, cf, e)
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
	return function(c)
		c.place("HunterHut", CFrame.new(-14, 0, 6))
		lake(c, CFrame.new(18, 0, 62), 34)
		c.stock("Dynamite", 1, { CFrame.new(-6, 0.8, 9), CFrame.new(-19, 0.8, 3), CFrame.new(-11, 0.8, 9) })
		c.crate(CFrame.new(14, 0, -2) * CFrame.Angles(0, 0.5, 0)); c.crate(CFrame.new(-31, 0, 12) * CFrame.Angles(0, 1.4, 0))
		c.item("Firewood", CFrame.new(4, 0, -4)); c.item("CanStew", CFrame.new(-16, 0.8, 9)); c.item("Ammo", CFrame.new(-8, 0.8, 3))
		Dress.put("Woodpile", c.L * CFrame.new(8, 0, 16) * CFrame.Angles(0, -0.4, 0), c.m, 1, 0.85)
		light(c.L * CFrame.new(-14, 8, -6), WARM, 34, 1.2, c.m)
		wolves(c, cf, CFrame.new(26, 0, 22))
	end
end

function GATE.IceWall(x, m, cf, e)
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
		c.place("Sawmill", CFrame.new(-6, 0, 14))
		c.stock("Firewood", 3, { CFrame.new(16, 0, -10), CFrame.new(20, 0, -7), CFrame.new(23, 0, -12), CFrame.new(18, 0, -15), CFrame.new(-28, 0, -6) })
		c.item("FuelCan", CFrame.new(-24, 0, -10)); c.item("Torch", CFrame.new(10, 0, -13))
		c.crate(CFrame.new(30, 0, 2) * CFrame.Angles(0, -0.7, 0)); c.crate(CFrame.new(-34, 0, 4) * CFrame.Angles(0, 0.9, 0))
		light(c.L * CFrame.new(-6, 9, 4), WARM, 38, 1.2, c.m)
	end
end

function GATE.Drawbridge(x, m, cf, e, side)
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
	return function(c)
		c.place("MineCart", CFrame.new(12, 0, 2) * CFrame.Angles(0, 0.7, 0))
		c.place("OreLift", CFrame.new(-16, 0, 14) * CFrame.Angles(0, 0.4, 0))
		for i = 1, 6 do
			local a = -0.6 + i * 0.75
			Dress.put(if i % 2 == 0 then "StoneC" else "StoneA", c.L * CFrame.new(math.cos(a) * 32, -1, 10 + math.sin(a) * 26) * CFrame.Angles(0, a * 3, 0), c.m, rng:NextNumber(1, 1.4), 0.8)
		end
		c.stock("Stone", 4, { CFrame.new(-4, 0, 4), CFrame.new(0, 0, 9), CFrame.new(5, 0, 11), CFrame.new(-8, 0, -2), CFrame.new(2, 0, 1) })
		c.crate(CFrame.new(22, 0, 14) * CFrame.Angles(0, -0.6, 0)); c.item("Pickaxe", CFrame.new(8, 0, 8))
		c.m:SetAttribute("Beast", "PolarBear"); ghost("BeastSpot", c.L * CFrame.new(6, 0, 30), c.m)
		light(c.L * CFrame.new(0, 10, 6), WARM, 36, 1, c.m)
	end
end

function GATE.PowerGate(x, m, cf, e, side)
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
		c.place("RadioShack", CFrame.new(6, 0, 10))
		local reel = Dress.put("CableSpool", c.L * CFrame.new(-9, 0, -4), c.m, 0.8, 0.85)
		if reel then reel.Name = "Reel" end
		Dress.put("FuelDepot", c.L * CFrame.new(-24, 0, 14) * CFrame.Angles(0, 0.5, 0), c.m, 1, 0.8)
		c.crate(CFrame.new(20, 0, -2) * CFrame.Angles(0, -0.4, 0)); c.crate(CFrame.new(-30, 0, -2) * CFrame.Angles(0, 1, 0))
		c.item("Battery", CFrame.new(3, 0.6, 9)); c.item("Coffee", CFrame.new(8, 0.6, 10))
		wolves(c, cf, CFrame.new(28, 0, 24))
	end
end

function GATE.SnowDam(x, m, cf, e)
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
		c.place("Watchtower", CFrame.new(-8, 0, 12))
		-- колокол висит на раме рядом с вышкой
		local B = c.L * CFrame.new(10, 0, 5)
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
		c.crate(CFrame.new(22, 0, 8) * CFrame.Angles(0, -0.5, 0)); c.crate(CFrame.new(-26, 0, 8) * CFrame.Angles(0, 0.8, 0))
		c.item("FlareGun", CFrame.new(8, 0, -2)); c.item("Tea", CFrame.new(3, 0, -4)); c.item("Dynamite", CFrame.new(12, 0, -1))
		light(c.L * CFrame.new(-8, 10, 4), WARM, 36, 1.1, c.m)
	end
end

function GATE.BrokenBridge(x, m, cf, e)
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
	return function(c)
		c.place("Sawmill", CFrame.new(-8, 0, 16))
		c.stock("Planks", 6, { CFrame.new(16, 0, -8), CFrame.new(20, 0, -4), CFrame.new(24, 0, -9), CFrame.new(18, 0, -14), CFrame.new(26, 0, -3), CFrame.new(23, 0, -15) })
		c.item("Shovel", CFrame.new(-26, 0, -8)); c.item("Firewood", CFrame.new(-30, 0, -4))
		c.crate(CFrame.new(-36, 0, 4) * CFrame.Angles(0, 0.9, 0)); c.crate(CFrame.new(34, 0, 6) * CFrame.Angles(0, -0.8, 0))
		light(c.L * CFrame.new(-8, 9, 4), WARM, 38, 1.2, c.m)
		wolves(c, cf, CFrame.new(20, 0, 34))
	end
end

---------------------------------------------------------------- вся задача: подъезд, тропа, преграда, выезд
function TaskGen.has(kind: string): boolean return GATE[kind] ~= nil end
function TaskGen.build(kind: string, x: X): Model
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
	local camp = trail(x, m, side, wide)
	x.straight(c, 110, 1, calm, SAFE)
	x.taper(c, 60, w, GATE_W, 1, calm)
	c.cliff = 8
	local e = env(x, { width = GATE_W, density = 0, cpTol = 60, ice = false })
	x.straight(c, 44, 1, e, BARE)
	local cf = x.flatCF(c.P, c.yaw)
	m:SetAttribute("Gate", cf)
	local fill = GATE[kind](x, m, cf, e, side)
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
		Dress.put(n, camp.L * CFrame.new(if i % 2 == 0 then 37 else -38, -0.2, -14 + i * 12) * CFrame.Angles(0, i * 1.7, 0), m, 1, 0.8)
	end
	m:SetAttribute("Camp", camp.L)
	return m
end
_ = Config
return TaskGen
