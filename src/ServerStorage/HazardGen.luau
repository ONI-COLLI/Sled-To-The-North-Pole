--!strict
-- Опасные куски дороги: у каждой местности свои. TrackGen вызывает HazardGen.build(вид, X), где X — его инструменты.
-- Общее правило: быстро и не глядя не проехать, медленно и внимательно — можно.
-- detour — дорога обрывается в пропасть без забора, объезд — еле заметная тропинка между деревьями;
-- shelf — узкий карниз без ограждения, край осыпается; rope — верёвочный мост, на скорости раскачивается;
-- crevasse, lava — трещины и лавовые реки поперёк дороги с узким мостиком; logroll, rockroll — катятся брёвна и валуны;
-- boil — кипящие лужи; spores — споровые грибы; presses — прессы; gearroll — шестерни;
-- traps — капканы; holes — полыньи; geysers — гейзеры; fire — огонь то слева, то справа; tar — смола; hammers — леденцы-маятники.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dress = require(script.Parent.Dress)
local Movers = require(ReplicatedStorage.Shared.Movers)

local HG = {}

-- свои опасности местности: вес в наборе кусков. Хотя бы одна будет каждые 450–800 метров
HG.OWN = {
	Forest = { detour = 16, logroll = 14 },
	Taiga = { detour = 16, traps = 16 },
	Frozen = { holes = 20, detour = 4 },
	Canyon = { rope = 18, shelf = 10 },
	Rocky = { shelf = 16, rockroll = 14 },
	Glacier = { crevasse = 20, shelf = 6 },
	Volcano = { lava = 16, geysers = 14 },
	Burnt = { fire = 18, detour = 10 },
	Bones = { tar = 18, detour = 5 },
	Candy = { hammers = 14, gumroll = 14, choco = 12, detour = 3 },
	Springs = { boil = 16, geysers = 12 },
	Mushroom = { spores = 18, detour = 8 },
	Clockwork = { presses = 16, gearroll = 12 },
} :: {[string]: {[string]: number}}
-- насколько чаще или реже обычные куски: у каждой местности своя дорога
HG.MIX = {
	Forest = { sbend = 1.6, cliffside = 0.5, ridge = 0.4, gates = 0.6 },
	Taiga = { narrow = 2.4, logs = 2, corner = 1.2, field = 0.3, jumps = 0.5, ridge = 0.3 },
	Frozen = { field = 3.5, narrow = 0.3, sbend = 1.6, gates = 0.5, logs = 0, ridge = 0.3 },
	Canyon = { gates = 2.4, pass = 2, corner = 1.5, jumps = 0.4, logs = 0.4, ridge = 0.5 },
	Rocky = { hairpin = 2.2, ridge = 2.2, zigzag = 1.8, field = 0, basic = 0.6 },
	Glacier = { drop = 2, arch = 1.6, sight = 1.4, logs = 0, field = 0.6 },
	Volcano = { ridge = 1.8, sight = 2, arch = 1.4, logs = 0.4, field = 0.5 },
	Burnt = { logs = 2.6, zigzag = 1.4, field = 0.5, jumps = 0.6 },
	Bones = { field = 2.6, arch = 2.4, sight = 1.8, hairpin = 0.4, logs = 0 },
	Springs = { sight = 1.8, arch = 1.6, sbend = 1.6, logs = 0, pass = 0 },
	Mushroom = { narrow = 2, sbend = 1.8, logs = 0, arch = 1.8, sight = 1.6, field = 0.5, pass = 0 },
	Clockwork = { corner = 1.6, zigzag = 1.6, gates = 1.5, jumps = 1.6, logs = 0, arch = 2, sight = 1.8 },
	Candy = { jumps = 3, sbend = 2, drop = 2, arch = 1.8, cliffside = 0.4 },
} :: {[string]: {[string]: number}}

local RED = Color3.fromRGB(190, 60, 50)
type X = any
local BUILD: {[string]: (X) -> ()} = {}
for k, f in require(script.Parent.RoadGen) do BUILD[k] = f end -- опасности самой дороги, есть в любой местности
HG.ROAD = { knife = 12, torn = 12, rivers = 11, tilt = 11, cloud = 9 } :: {[string]: number} -- их веса: как часто какая
function HG.has(kind: string): boolean return BUILD[kind] ~= nil end
function HG.build(kind: string, x: X) BUILD[kind](x) end

local function coin(x: X): number return if x.rng:NextNumber() < 0.5 then -1 else 1 end
-- в какую сторону повернуть, чтобы дорога не ушла с курса: плюс — влево
local function home(x: X): number return if x.relYaw(x.cur) > 0 then -1 else 1 end
local function env(x: X, more: {[string]: any}): any
	local e = table.clone(x.base)
	for k, v in more do e[k] = v end
	return e
end
local SAFE = { noObst = true }
local BARE = { noObst = true, noDecor = true }

-- модель; пока её нет в Models — простая деталь на её месте
local function look(x: X, name: string, cf: CFrame, parent: Instance, size: Vector3, color: Color3, scale: number?): Model
	local m = Dress.put(name, cf, parent, scale)
	if m then return m end
	local b = Instance.new("Model"); b.Name = name; b.WorldPivot = cf
	x.part({ Name = "Look", Size = size, CFrame = cf * CFrame.new(0, size.Y / 2, 0), Color = color, CanCollide = false, CanQuery = false, CanTouch = false }, b)
	b.Parent = parent
	return b
end
-- обломок полотна: рваная плита со снегом (у вулкана — базальт), верх в cf
local function broken(x: X, cf: CFrame, parent: Instance, size: Vector3): Model?
	return Dress.fit(if x.rocky then "RockChunk" elseif x.rng:NextNumber() < 0.5 then "RoadChunkA" else "RoadChunkB", cf, parent, size / Vector3.new(10.2, 3.7, 9.6), if x.rocky then nil else x.tint)
end
-- невидимая зона: её проверяет HazardService. Size — вся ширина, форма — овал
local function zone(x: X, kind: string, cf: CFrame, size: Vector3, parent: Instance): BasePart
	local z = x.part({ Name = kind, Size = size, CFrame = cf, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }, parent)
	z:SetAttribute("Trap", kind)
	x.tag(z, "RoadTrap")
	return z
end
local function mover(x: X, m: Model, kind: string, cf: CFrame, period: number, phase: number, more: {[string]: any})
	m:SetAttribute("Mover", kind); m:SetAttribute("CF", cf); m:SetAttribute("Period", period); m:SetAttribute("Phase", phase)
	for k, v in more do m:SetAttribute(k, v) end
	m:PivotTo((Movers.at(m, 0)))
	x.tag(m, "Mover")
end

---------------------------------------------------------------- обрыв и тропинка
function BUILD.detour(x: X)
	local c, rng, base = x.cur, x.rng, x.base
	local w, s = base.width, 3
	x.straight(c, 120, s, base, SAFE)
	local side = coin(x) -- где тропинка: 1 — справа
	local A, yaw, dist0 = c.P, c.yaw, c.dist
	local fwd = CFrame.Angles(0, yaw, 0).LookVector
	local right = fwd:Cross(Vector3.yAxis).Unit
	local ang, R = 44, 66
	local D1, L2 = rng:NextNumber(58, 78), rng:NextNumber(70, 120)
	local along = 2 * (2 * R * math.sin(math.rad(ang)) + D1 * math.cos(math.rad(ang))) + L2
	local stub, back = 112, 98 -- сколько дороги осталось до обрыва и после него
	local down = math.tan(math.rad(s))

	-- старая дорога: полотно висит над краем, ограждения нет
	local function old(P: Vector3, len: number, skipFirst: boolean)
		local o = x.copy(c)
		local dir = (fwd - Vector3.yAxis * down).Unit
		o.open = skipFirst; o.edge = nil -- дальний кусок начинается рваным краем
		o.P = P; o.yaw = yaw; o.planePos = P; o.planeUp = right:Cross(dir).Unit; o.side = {}; o.cps = {}; o.cliff = nil; o.slope = s
		local rows = {}
		local function row() table.insert(rows, { p = o.P, dist = o.dist, w = w, up = o.planeUp, cliff = 5, fill = true }) end
		if not skipFirst then row() end
		local e = env(x, { side = -side, axis = { p = A, right = right } })
		local n = math.floor(len / 14)
		for k = 1, n do
			x.piece(o, len / n, s, e, SAFE)
			if skipFirst or k < n then row() end
		end
		table.insert(x.roads, { rows = rows })
		return o
	end
	local brink = old(A, stub, false)
	if (brink :: any).edge then x.brink((brink :: any).edge, w, true) end
	-- обломки полотна на краю
	for k = 1, 5 do
		local at = CFrame.new(brink.P + right * ((k - 3) * w / 5 + rng:NextNumber(-3, 3)) + fwd * rng:NextNumber(4, 9) - Vector3.yAxis * rng:NextNumber(3, 6)) * CFrame.Angles(0, yaw, 0)
		broken(x, at * CFrame.new(0, -3, -5) * CFrame.Angles(-rng:NextNumber(0.4, 1), rng:NextNumber(-1.5, 1.5), rng:NextNumber(-0.4, 0.4)), x.Decor, Vector3.new(rng:NextNumber(7, 12), 3.6, rng:NextNumber(8, 13)))
	end

	-- тропинка: уходит вбок из-за деревьев, огибает пропасть и возвращается
	local first = #x.main.rows
	local e = env(x, { width = 15, density = 0, ice = false, look = "faint", cpTol = 42, side = side, axis = { p = A + right * (side * (w / 2 - 4)), right = right } })
	c.cliff = 5
	c.P -= Vector3.yAxis * 0.25
	x.turn(c, -side * ang, R, s, e, true)
	x.straight(c, D1, s, e, SAFE)
	x.turn(c, side * ang, R, s, e, true)
	x.straight(c, L2, s, e, SAFE)
	x.turn(c, side * ang, R, s, e, true)
	x.straight(c, D1, s, e, SAFE)
	x.turn(c, -side * ang, R, s, e, true)
	c.cliff = nil
	old(c.P - fwd * back + Vector3.yAxis * (back * down - 0.35), back, true)

	-- пропасть: от края старой дороги до её продолжения, с внешней стороны уходит далеко
	local y = A.Y - (c.dist - dist0) / 2 * down
	local z0, z1 = stub - 2, along - back + 2
	local mid = A + fwd * ((z0 + z1) / 2) - right * (side * 92)
	table.insert(x.pads, { cf = CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(mid.X, y, mid.Z) + fwd), hx = 140, hz = (z1 - z0) / 2 - 18, y = y - 240, margin = 18 })

	-- лес вплотную к тропинке
	local rows = x.main.rows
	for i = first, #rows - 1 do
		local a, b = rows[i].p, rows[i + 1].p
		local f = (b - a) * Vector3.new(1, 0, 1)
		if f.Magnitude < 0.5 then continue end
		local r = f.Unit:Cross(Vector3.yAxis)
		local n = math.max(1, math.round(f.Magnitude / 8))
		for k = 1, n do
			if n == 1 and i % 3 ~= 0 then continue end -- в поворотах куски короткие
			for _, sx in {-1, 1} do
				if rng:NextNumber() > 0.85 then continue end
				local p = a:Lerp(b, (k - rng:NextNumber()) / n) + r * (sx * (13.5 + 26 * rng:NextNumber() ^ 1.6))
				local lat, lon = (p - A):Dot(right) * side, (p - A):Dot(fwd)
				if lat > w / 2 + 9 or (lon > stub + 12 and lon < along - back - 12) then table.insert(x.decor, { p = p, env = base }) end
			end
		end
	end
	x.straight(c, 70, s, base, SAFE)
end

---------------------------------------------------------------- узкий карниз
function BUILD.shelf(x: X)
	local c, rng, base = x.cur, x.rng, x.base
	local w = base.width
	local thin = if x.easy then 23 else rng:NextNumber(17, 20)
	local side = coin(x)
	x.straight(c, 60, 4, base, SAFE)
	x.taper(c, 70, w, 28, 4, base)
	local e = env(x, { width = thin, density = 0, thin = true, cpTol = 45, ice = false })
	c.cliff = 6 * side -- пропасть у самого края, с другой стороны скала
	local sign = home(x)
	for _ = 1, rng:NextInteger(2, 3) do
		for _ = 1, rng:NextInteger(2, 3) do
			local cf = x.piece(c, 26, 4, e, BARE)
			-- плита на краю: выдержит несколько мгновений и сорвётся
			if rng:NextNumber() < 0.7 then
				local slab = x.part({ Name = "Crumble", Size = Vector3.new(6.5, 3, rng:NextNumber(11, 17)), CFrame = cf * CFrame.new(side * (thin / 2 + 2.2), -1.56, rng:NextNumber(-4, 4)) * CFrame.Angles(0, rng:NextNumber(-0.12, 0.12), side * -0.03),
					Color = x.color:Lerp(Color3.new(0.5, 0.52, 0.58), 0.1), Material = x.mat }, x.Road)
				-- видна рваная плита, она приварена к ровной и падает вместе с ней
				local shown = broken(x, slab.CFrame * CFrame.new(0, 1.52, 0), slab, slab.Size + Vector3.new(1.6, 0.6, 1))
				if shown then
					slab.Transparency = 1; slab.CastShadow = false
					for _, d in shown:GetDescendants() do
						if d:IsA("BasePart") then
							d.Massless = true
							local wd = Instance.new("WeldConstraint"); wd.Part0 = slab; wd.Part1 = d; wd.Parent = d
							d.Anchored = false
						end
					end
				end
				x.tag(slab, "Crumble")
			end
		end
		x.turn(c, sign * rng:NextNumber(26, 46), rng:NextNumber(85, 125), 4, e, true)
		sign = -sign
	end
	x.piece(c, 30, 4, e, BARE)
	c.cliff = nil
	x.taper(c, 60, 28, w, 4, base)
end

---------------------------------------------------------------- верёвочный мост
function BUILD.rope(x: X)
	local c, rng, base = x.cur, x.rng, x.base
	local w = base.width
	x.straight(c, 90, 4, base, SAFE)
	x.taper(c, 60, w, 26, 4, base)
	local n = 2 * (if x.easy then 6 else rng:NextInteger(7, 10))
	local id = rng:NextInteger(1, 1e6)
	local e = env(x, { width = 13, density = 0, ice = false, cpTol = 40 })
	c.sinceCp = 0 -- точки возврата на мосту не бывает
	for k = 1, n do
		c.sinceCp = 0
		x.piece(c, 10, 5 - 5 * (k - 1) / (n - 1), e, { bridge = true, rope = { RopeId = id, RopeU = (k - 0.5) / n, RopeL = n * 10 }, noObst = true }) -- провисает
	end
	x.taper(c, 60, 26, w, 3, base)
end

---------------------------------------------------------------- трещины и лавовые реки
local function gaps(x: X, lava: boolean)
	local c, rng, base = x.cur, x.rng, x.base
	local w = base.width
	local side = coin(x)
	x.straight(c, 90, 3, base, SAFE)
	for _ = 1, (if x.easy then 2 else rng:NextInteger(2, 3)) do
		local len = if lava then rng:NextNumber(24, 30) else rng:NextNumber(24, 32)
		local bw = if x.easy then 19 else rng:NextNumber(14, 17)
		c.sinceCp = math.min(c.sinceCp, 170)
		local cf = x.piece(c, len, 3, base, { gap = if lava then 13 else 130, noObst = true, noDecor = true })
		local at = cf * CFrame.new(side * rng:NextNumber(0.35, 0.85) * (w / 2 - 12), 0, 0)
		local deck = x.part({ Name = "Road", Size = Vector3.new(bw, 3, len + 14), CFrame = at * CFrame.new(0, -1.44, 0),
			Color = if lava then Color3.fromRGB(74, 68, 76) else Color3.fromRGB(224, 242, 255), Material = if lava then Enum.Material.Basalt else Enum.Material.Snow }, x.Road)
		-- мостик: середина тонкая, концы расходятся и уходят под дорогу. Рядом застряли обломки того, что обвалилось
		local span = if lava then Dress.put("SpanBasalt", at * CFrame.new(0, 0.02, 0), x.Obst, bw / 16) else Dress.fit("SpanSnow", at * CFrame.new(0, -0.08, 0), x.Obst, Vector3.new(bw / 16, 1, (len + 15) / 44), x.tint)
		if span then deck.Transparency = 1; deck.CastShadow = false; deck:SetAttribute("Surface", "Span") end
		local ax = (cf:PointToObjectSpace(at.Position)).X
		for k = 1, 5 do
			local lx = ((k - 0.5) / 5 - 0.5) * (w + 14) + rng:NextNumber(-4, 4)
			if math.abs(lx - ax) < bw / 2 + 9 then continue end
			local s = rng:NextNumber(0.7, 1.25)
			local wall = if k % 2 == 0 then 1 else -1 -- у какой стены застрял
			broken(x, cf * CFrame.new(lx, if lava then -7.6 else -rng:NextNumber(5, 10), wall * rng:NextNumber(0.1, 0.28) * len) * CFrame.Angles(if lava then rng:NextNumber(-0.15, 0.15) else wall * rng:NextNumber(0.25, 0.8), rng:NextNumber(0, 6.2), rng:NextNumber(-0.25, 0.25)), x.Obst, Vector3.new(11 * s, 3.6, 10 * s))
		end
		if lava then
			local river = x.part({ Name = "Lava", Size = Vector3.new(190, 3, len + 12), CFrame = cf * CFrame.new(0, -9, 0), Color = Color3.fromRGB(255, 96, 24), Material = Enum.Material.CrackedLava,
				CanCollide = false, CanQuery = false, CastShadow = false }, x.Obst)
			river:SetAttribute("River", true)
			x.tag(river, "Lava")
			for _, lx in {-50, 0, 50} do
				local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 120, 40); l.Range = 46; l.Brightness = 2.2
				l.Parent = x.part({ Name = "Light", Size = Vector3.one, CFrame = cf * CFrame.new(lx, -4, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }, x.Obst)
			end
		end
		x.straight(c, rng:NextInteger(75, 110), 3, base, SAFE)
		side = -side
	end
end
function BUILD.crevasse(x: X) gaps(x, false) end
function BUILD.lava(x: X) gaps(x, true) end

---------------------------------------------------------------- брёвна и валуны
local function rolling(x: X, rock: boolean, gear: boolean?, gum: boolean?)
	local c, rng, base = x.cur, x.rng, x.base
	local half = base.width / 2
	x.straight(c, 60, 4, base, SAFE)
	c.cliff = 7 -- борта поднимаются жёлобом
	local e = env(x, { density = 0 })
	x.piece(c, 50, 4, e, BARE)
	for k = 1, (if x.easy then 2 else rng:NextInteger(3, 4)) do
		local cf = x.piece(c, 46, 4, e, BARE)
		local r = if rock then rng:NextNumber(4.2, 5.2) else 2.6
		local m = if gum then look(x, "Gumball", cf, x.Obst, Vector3.new(9, 9, 9), Color3.fromRGB(255, 86, 150), r / 6) elseif gear then look(x, "RollGear", cf, x.Obst, Vector3.new(9, 9, 4), Color3.fromRGB(200, 160, 70), r / 5) elseif rock then look(x, "RollRock", cf, x.Obst, Vector3.new(9, 9, 9), Color3.fromRGB(96, 98, 110), r / 5) else look(x, "RollLog", cf, x.Obst, Vector3.new(5, 5, 16), Color3.fromRGB(120, 80, 50))
		mover(x, m, "Roll", cf, (if x.easy then 11 else rng:NextNumber(8.6, 10.2)), rng:NextNumber(), { Half = half, Span = half + 14 + rng:NextNumber(34, 42), R = r, Len = if rock then r * 1.6 else 16, Hit = if rock then 52 else 46 })
		-- земля готова: снимаем её профиль поперёк дороги, по нему и катится (Movers)
		table.insert(x.after, function()
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
			local list: {string} = {}
			local n = math.ceil(((m:GetAttribute("Span") :: number) + 8) / Movers.STEP)
			local last = 0
			for i = -n, n do
				local px = i * Movers.STEP
				local y = 0
				if math.abs(px) > half + 1 then
					local hit = workspace:Raycast(cf * Vector3.new(px, 60, 0), cf.UpVector * -90, rp)
					y = if hit then cf:PointToObjectSpace(hit.Position).Y else last
				end
				last = y
				table.insert(list, string.format("%.2f", y))
			end
			m:SetAttribute("Path", table.concat(list, ","))
			m:PivotTo((Movers.at(m, 0)))
		end)
	end
	x.piece(c, 50, 4, e, BARE)
	c.cliff = nil
	x.straight(c, 60, 4, base, SAFE)
end
function BUILD.logroll(x: X) rolling(x, false) end
function BUILD.rockroll(x: X) rolling(x, true) end
function BUILD.gearroll(x: X) rolling(x, true, true) end
function BUILD.gumroll(x: X) rolling(x, true, false, true) end

---------------------------------------------------------------- прессы
function BUILD.presses(x: X)
	local c, rng, base = x.cur, x.rng, x.base
	local w = base.width
	x.straight(c, 60, 4, base, SAFE)
	x.taper(c, 70, w, 27, 4, base)
	local e = env(x, { width = 27, density = 0, cpTol = 45 })
	local step = rng:NextNumber(0.3, 0.45)
	for k = 1, (if x.easy then 2 else rng:NextInteger(3, 5)) do
		local cf = x.piece(c, 46, 4, e, SAFE)
		local flat = x.flatCF(cf.Position, c.yaw)
		Dress.place("PressFrame", flat, x.Obst) -- стойки настоящие: между ними полоса 18
		local m = look(x, "PressHead", flat, x.Obst, Vector3.new(17, 3, 6), RED)
		mover(x, m, "Press", flat, if x.easy then 6.4 else rng:NextNumber(4.6, 5.2), k * step, { High = 14, R = 4.2, Hit = 48 })
	end
	x.piece(c, 40, 4, e, SAFE)
	x.taper(c, 70, 27, w, 4, base)
end

---------------------------------------------------------------- капканы
-- проезд каждый ряд сдвигается: free — его середина
local function rowsWithGap(x: X, n: number, step: number, slope: number, wide: number, put: (CFrame, number, number) -> ())
	local c, rng, base = x.cur, x.rng, x.base
	local lim = base.width / 2 - wide / 2 - 1
	local free = rng:NextNumber(-lim, lim) * 0.5
	for _ = 1, n do
		put(x.piece(c, step, slope, base, SAFE), free, base.width / 2)
		local d = rng:NextNumber(9, 17) * coin(x)
		if math.abs(free + d) > lim then d = -d end
		free = math.clamp(free + d, -lim, lim)
		task.wait()
	end
end
function BUILD.traps(x: X)
	local rng = x.rng
	x.straight(x.cur, 60, 4, x.base, SAFE)
	rowsWithGap(x, if x.easy then 5 else rng:NextInteger(6, 8), 36, 4, 16, function(cf, free, half)
		for _ = 1, 4 do
			local px = rng:NextNumber(-half + 3, half - 3)
			if math.abs(px - free) < 10.5 then continue end
			local at = cf * CFrame.new(px, 0, rng:NextNumber(-13, 13)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			local m = look(x, "BearTrap", at, x.Obst, Vector3.new(4.4, 0.6, 4.4), Color3.fromRGB(70, 74, 82))
			zone(x, "Trap", at * CFrame.new(0, 1, 0), Vector3.new(7, 4, 7), m)
		end
	end)
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

---------------------------------------------------------------- полыньи
function BUILD.holes(x: X)
	local rng = x.rng
	x.straight(x.cur, 60, 3, x.base, SAFE)
	rowsWithGap(x, if x.easy then 4 else rng:NextInteger(5, 7), 48, 3, 18, function(cf, free, half)
		local z = -10
		for _, sx in {-1, 1} do
			local px = free + sx * (if x.easy then 11 else 9)
			while math.abs(px + sx * 7) < half + 6 do
				local r = rng:NextNumber(5.5, 9)
				px += sx * r
				local at = cf * CFrame.new(px, 0.02, z + rng:NextNumber(-4, 4)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
				if math.abs(px) < half - 2 then
					local m = look(x, "IceHole", at, x.Obst, Vector3.new(16, 0.3, 16), Color3.fromRGB(20, 50, 80), r / 8)
					zone(x, "Hole", at * CFrame.new(0, 1, 0), Vector3.new(r * 2 + 1, 5, r * 2 + 1), m)
				end
				px += sx * (r + rng:NextNumber(1, 4)); z = -z
			end
		end
	end)
	x.straight(x.cur, 50, 3, x.base, SAFE)
end

---------------------------------------------------------------- кипящие лужи
function BUILD.boil(x: X)
	local rng = x.rng
	x.straight(x.cur, 60, 4, x.base, SAFE)
	rowsWithGap(x, if x.easy then 4 else rng:NextInteger(6, 8), 44, 4, 17, function(cf, free, half)
		for _, sx in {-1, 1} do
			local px = free + sx * (if x.easy then 11 else 9)
			while math.abs(px + sx * 8) < half + 5 do
				local r = rng:NextNumber(6, 9)
				px += sx * r
				if math.abs(px) < half - 1 then
					local at = cf * CFrame.new(px, 0.05, rng:NextNumber(-11, 11)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
					local m = look(x, "BoilPool", at, x.Obst, Vector3.new(16, 0.4, 16), Color3.fromRGB(60, 190, 200), r / 8.8)
					local z = zone(x, "Boil", at * CFrame.new(0, 1.5, 0), Vector3.new(r * 1.7, 6, r * 1.7), m)
					local s = Instance.new("Smoke"); s.Color = Color3.fromRGB(240, 246, 250); s.Opacity = 0.12; s.Size = 3; s.RiseVelocity = 5; s.Parent = z
				end
				px += sx * (r + rng:NextNumber(1, 5))
			end
		end
	end)
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

---------------------------------------------------------------- споровые грибы
function BUILD.spores(x: X)
	local rng = x.rng
	local half = x.base.width / 2
	x.straight(x.cur, 60, 4, x.base, SAFE)
	for k = 1, (if x.easy then 4 else rng:NextInteger(5, 7)) do
		local cf = x.piece(x.cur, 44, 4, x.base, SAFE)
		-- надуваются и выпускают облако по очереди: в облаке руль крутится наоборот
		local n = if x.easy then 2 else 3
		for i = 1, n do
			local at = cf * CFrame.new(-half + (i - 0.5) * 2 * half / n + rng:NextNumber(-3, 3), 0, rng:NextNumber(-8, 8)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			local m = look(x, "SporePod", at, x.Obst, Vector3.new(8, 4, 8), Color3.fromRGB(180, 220, 80), 0.8)
			mover(x, m, "Vent", at, if x.easy then 7 else 5.6, i / n + k * 0.21, { Look = "Spore", Duty = 0.36, Warn = 0.22, Radius = 9 })
		end
	end
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

---------------------------------------------------------------- гейзеры
function BUILD.geysers(x: X)
	local rng = x.rng
	local half = x.base.width / 2
	x.straight(x.cur, 60, 4, x.base, SAFE)
	for k = 1, (if x.easy then 5 else rng:NextInteger(6, 8)) do
		local cf = x.piece(x.cur, 34, 4, x.base, SAFE)
		-- два-три жерла в ряд бьют по очереди: проехать можно там, где тихо
		local n = rng:NextInteger(2, 3)
		for i = 1, n do
			local at = cf * CFrame.new(-half + (i - 0.5) * 2 * half / n + rng:NextNumber(-4, 4), 0, rng:NextNumber(-6, 6))
			local m = look(x, "GeyserVent", at, x.Obst, Vector3.new(6, 0.8, 6), Color3.fromRGB(60, 50, 52))
			mover(x, m, "Vent", at, if x.easy then 6 else 5, i / n + k * 0.17, { Look = "Geyser", Duty = 0.26, Warn = 0.26, Radius = 7.5 })
		end
	end
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

---------------------------------------------------------------- огонь
function BUILD.fire(x: X)
	local rng = x.rng
	local half = x.base.width / 2
	x.straight(x.cur, 60, 4, x.base, SAFE)
	for _ = 1, (if x.easy then 3 else rng:NextInteger(4, 5)) do
		local cf = x.piece(x.cur, 52, 4, x.base, SAFE)
		local ph, T = rng:NextNumber(), if x.easy then 7.5 else 6
		for i = 1, 6 do
			local px = -half + (i - 0.5) * half / 3
			local at = cf * CFrame.new(px, 0, rng:NextNumber(-2.5, 2.5)) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
			local m = look(x, "FirePile", at, x.Obst, Vector3.new(6, 0.7, 4), Color3.fromRGB(40, 34, 34))
			-- левая и правая половины горят по очереди
			mover(x, m, "Vent", at, T, ph + (if i <= 3 then 0 else 0.5), { Look = "Flame", Duty = 0.56, Warn = 0.12, Radius = 5.4 })
		end
	end
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

---------------------------------------------------------------- смола
local function sticky(x: X, choco: boolean)
	local rng = x.rng
	x.straight(x.cur, 60, 4, x.base, SAFE)
	rowsWithGap(x, if x.easy then 4 else rng:NextInteger(5, 7), 44, 4, 17, function(cf, free, half)
		for _, sx in {-1, 1} do
			local a, b = free + sx * 9, sx * half
			local span = (b - a) * sx
			if span < 7 then continue end
			local at = cf * CFrame.new((a + b) / 2, 0, 0)
			local pool = x.part({ Name = "Tar", Size = Vector3.new(span, 0.5, 34), CFrame = at * CFrame.new(0, -0.1, 0), Transparency = 1, CastShadow = false, CanCollide = false }, x.Road)
			pool:SetAttribute("Surface", "Tar")
			-- видно не коробку, а лужу из нескольких кругов
			for i = 1, 7 do
				local d = rng:NextNumber(0.55, 0.8) * math.min(span, 30)
				local lx, lz = rng:NextNumber(-1, 1) * (span - d) / 2, (i - 4) / 3 * math.max(17 - d / 2, 3)
				x.part({ Name = "TarBlot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, d, d), CFrame = at * CFrame.new(lx, -0.12 + i * 0.01, lz) * CFrame.Angles(0, 0, math.pi / 2),
					Color = if choco then Color3.fromRGB(100, 44, 18) else Color3.fromRGB(26, 18, 14), Material = if choco then Enum.Material.SmoothPlastic else Enum.Material.Asphalt, Reflectance = if choco then 0.06 else 0, CastShadow = false, CanCollide = false, CanQuery = false }, x.Obst)
			end
			for _ = 1, 3 do
				local d = rng:NextNumber(0.9, 2)
				x.part({ Name = "TarBubble", Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = at * CFrame.new(rng:NextNumber(-0.3, 0.3) * span, 0, rng:NextNumber(-10, 10)),
					Color = if choco then Color3.fromRGB(124, 70, 44) else Color3.fromRGB(38, 28, 22), Material = Enum.Material.SmoothPlastic, CastShadow = false, CanCollide = false, CanQuery = false }, x.Obst)
			end
			-- бивни торчат из смолы у края проезда
			if choco then
				if span > 14 then Dress.put("CookieRock", cf * CFrame.new(b - sx * 5, -1.2, rng:NextNumber(-10, 10)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), x.Obst, rng:NextNumber(0.5, 0.7), 0.7) end
				continue
			end
			if span > 12 and rng:NextNumber() < 0.75 then Dress.put("TuskPair", cf * CFrame.new(a + sx * 5, -0.4, rng:NextNumber(-12, 12)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), x.Obst, rng:NextNumber(0.5, 0.75), 0.5) end
			if span > 18 then Dress.put("BonePile", cf * CFrame.new(b - sx * 6, -0.5, rng:NextNumber(-12, 12)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), x.Obst, 0.8, 0.6) end
		end
	end)
	x.straight(x.cur, 50, 4, x.base, SAFE)
end

function BUILD.tar(x: X) sticky(x, false) end
function BUILD.choco(x: X) sticky(x, true) end

---------------------------------------------------------------- леденцы-маятники
function BUILD.hammers(x: X)
	local c, rng, base = x.cur, x.rng, x.base
	local w = base.width
	x.straight(c, 60, 4, base, SAFE)
	x.taper(c, 60, w, 38, 4, base)
	local e = env(x, { width = 38, density = 0 })
	for k = 1, (if x.easy then 2 else rng:NextInteger(3, 4)) do
		local cf = x.piece(c, 50, 4, e, SAFE)
		local flat = x.flatCF(cf.Position, c.yaw)
		look(x, "CandyGate", flat, x.Obst, Vector3.new(60, 1, 2), RED)
		local m = look(x, "CandyHammer", flat, x.Obst, Vector3.new(10, 1, 6), RED)
		mover(x, m, "Swing", flat, if x.easy then 5.6 else rng:NextNumber(4, 4.8), k * 0.21, { High = 35, Arm = 29, Angle = 1.02, R = 5.4, Hit = 48 })
	end
	x.piece(c, 40, 4, e, SAFE)
	x.taper(c, 60, 38, w, 4, base)
end

return HG
