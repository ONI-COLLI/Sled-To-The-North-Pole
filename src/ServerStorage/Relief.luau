--!strict
--!native
-- Рельеф вокруг дороги: склоны, обрывы, хребты, каньоны, ущелья под мостами. Всё из Terrain.
-- TrackGen отдаёт оси всех дорог участка. Высота земли в точке зависит от расстояния до дороги и вида местности,
-- вид меняется вдоль дороги плавно. Под самой дорогой земли нет: её держат детали.
-- Соседние участки делят землю по плоскости стыка, поэтому высота на стыке у обоих одинаковая (вид NEUTRAL).
-- Пустоты под ногами нет: у обрывов есть дно, а дальше Reach земля поднимается горами и тянется до Outer.
-- Кто туда ушёл, замерзает раньше края (OffRoadService). Где земля двух участков встречается, столбик берёт ближняя дорога.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Movers = require(game:GetService("ReplicatedStorage").Shared.Movers)
local C = Config.Relief

local Relief = {}

-- a — высота склона (меньше нуля — обрыв), run — на сколько растянут, st — где начинается от края дороги
export type Side = {a: number, run: number, st: number}
export type Row = {p: Vector3, dist: number, w: number, up: Vector3?, bridge: boolean?, fill: boolean?, cliff: number?, crack: number?} -- cliff: обрыв у самого края, -1 слева, 1 справа, 2 — скалы с обеих сторон, 3 — ровное поле, 5 — пологий лес у тропинки, ±6 — узкий карниз, 7 — жёлоб; crack: трещина такой глубины; fill: под дорогой тоже земля
export type Road = {rows: {Row}, side: number?, openStart: boolean?, openEnd: boolean?, startW: number?}
-- площадка: земля ровная на высоте y, от краёв плавно переходит в склон. y2 — высота дальнего края (+Z), если это съезд
export type Flat = {cf: CFrame, hx: number, hz: number, y: number, y2: number?, margin: number, bare: number?}
export type Chunk = {x: number, z: number, y0: number, y1: number, id: number}

local STEP = 8          -- шаг точек вдоль дороги
local SIGMA2 = 2 * 18 ^ 2
local TIGHT = 2 * 5.5 ^ 2 -- провал размываем слабо: иначе земля оседала ещё до края и под концом дороги зияла дыра
local BRIM = 44          -- на столько до и после провала земля есть и под дорогой
local CELL = 64         -- сторона куска в studs: 16 x 16 столбиков
local FLAT = Vector3.new(1, 0, 1)
local LIP = 3.1         -- земля у дороги ниже полотна (воксели рисуются на 2 выше заданного, выходит около 1): обочина уходит под снег
local NEUTRAL: Side = {a = 60, run = 170, st = 60}
local DEEP = -175     -- дно обрыва: выше моря облаков (Horizon.CloudDrop), чтобы его было видно
local ABYSS: Side = {a = DEEP, run = 44, st = 1}   -- карниз: пропасть сразу за обочиной
local CRAG: Side = {a = 120, run = 52, st = 16}   -- и скала с другой стороны
local CALM: Side = {a = 18, run = 180, st = 105}  -- поле у большого места (LandmarkGen)
local GLADE: Side = {a = 26, run = 170, st = 70}  -- пологий лес вокруг объездной тропинки
local LEDGE: Side = {a = DEEP, run = 28, st = 0.5} -- узкий карниз: пропасть у самого полотна
local WALL: Side = {a = 120, run = 34, st = 2}     -- и отвесная скала с другой стороны
local CREST: Side = {a = DEEP, run = 24, st = -5}  -- гребень горы (RoadGen): склоны вниз от самого полотна
local GATE: Side = {a = 88, run = 30, st = 1} -- преграда на дороге (TaskGen): скалы вплотную с обеих сторон
local TROUGH: Side = {a = Movers.Trough.a, run = Movers.Trough.run, st = Movers.Trough.st} -- жёлоб: по бортам катаются брёвна
local INNER: Side = {a = 28, run = 140, st = 50} -- между дорогами развилки

-- виды местности: слева, справа
local function side(rng: Random, a0: number, a1: number, r0: number, r1: number, s0: number, s1: number): Side
	return {a = rng:NextNumber(a0, a1), run = rng:NextNumber(r0, r1), st = rng:NextNumber(s0, s1)}
end
local KINDS: {[string]: (Random) -> (Side, Side)} = {
	Valley = function(rng) return side(rng, 40, 85, 165, 225, 60, 95), side(rng, 40, 85, 165, 225, 60, 95) end,
	Ledge = function(rng)
		local wall, drop = side(rng, 75, 125, 75, 110, 45, 75), side(rng, DEEP - 10, DEEP + 20, 115, 155, 45, 70)
		if rng:NextNumber() < 0.5 then return wall, drop end
		return drop, wall
	end,
	Ridge = function(rng) return side(rng, DEEP - 10, DEEP + 20, 130, 180, 50, 80), side(rng, DEEP - 10, DEEP + 20, 130, 180, 50, 80) end,
	Open = function(rng) return side(rng, 14, 36, 150, 200, 110, 150), side(rng, 14, 36, 150, 200, 110, 150) end,
	Walls = function(rng) return side(rng, 80, 130, 55, 80, 40, 65), side(rng, 80, 130, 55, 80, 40, 65) end,
	-- с одной стороны низина, с другой терраса: туда можно съехать и подняться, там стоят постройки (PlaceGen)
	Terrace = function(rng)
		local low, high = side(rng, -58, -44, 135, 165, 40, 58), side(rng, 40, 54, 115, 140, 45, 62)
		if rng:NextNumber() < 0.5 then return low, high end
		return high, low
	end,
	Basin = function(rng) return side(rng, -56, -40, 135, 170, 40, 60), side(rng, -56, -40, 135, 170, 40, 60) end,
}

local function pickKind(rng: Random, biome: string, last: string): string
	local list = (C.Kinds :: any)[biome] or C.Kinds.Forest
	local names, total = {}, 0
	for k, w in list do if k ~= last then table.insert(names, k); total += w end end
	if total <= 0 then return last end
	table.sort(names) -- порядок не должен зависеть от хеша: трасса повторяется по зерну
	local x = rng:NextNumber() * total
	for _, k in names do
		x -= list[k]
		if x <= 0 then return k end
	end
	return names[1]
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- точка дороги: место, наклон плоскости, вправо и вперёд по горизонтали, вид местности по сторонам
type Sample = {
	x: number, y: number, z: number, ux: number, uz: number, rx: number, rz: number, fx: number, fz: number,
	half: number, hw: number, depth: number, la: number, lr: number, ls: number, ra: number, rr: number, rs: number, term: number, fill: boolean, brim: boolean,
}

local function buildSamples(road: Road, rng: Random, biome: string, out: {Sample})
	local rows = road.rows
	if #rows < 2 then return end
	local first = #out
	local D0, D1 = rows[1].dist, rows[#rows].dist
	local bridges: {{number}} = {}
	local dists: {number} = {}
	local cliffs: {number} = {}
	for i = 2, #rows do
		local a, b = rows[i - 1], rows[i]
		local len = b.dist - a.dist
		if len < 0.5 then continue end
		if b.bridge then
			local l = bridges[#bridges]
			if l and a.dist - l[2] < 1 then l[2] = b.dist else table.insert(bridges, {a.dist, b.dist, b.crack or 0}) end
		end
		local n = math.max(1, math.round(len / STEP))
		local up = b.up or Vector3.yAxis
		local f = (b.p - a.p) * FLAT
		f = if f.Magnitude > 0.01 then f.Unit else Vector3.new(0, 0, -1)
		for k = (if #dists == 0 then 0 else 1), n do
			local p = a.p:Lerp(b.p, k / n)
			table.insert(out, {x = p.X, y = p.Y, z = p.Z, ux = up.X / up.Y, uz = up.Z / up.Y, rx = -f.Z, rz = f.X, fx = f.X, fz = f.Z,
				half = b.w / 2, hw = b.w / 2, depth = 0, la = 0, lr = 1, ls = 0, ra = 0, rr = 1, rs = 0, term = 0, fill = a.fill == true or b.crack ~= nil, brim = false})
			table.insert(dists, a.dist + len * k / n)
			table.insert(cliffs, b.cliff or 0)
		end
	end
	local n = #dists
	if n < 2 then return end
	-- ширина меняется плавно, чтобы у лагеря и узких мест склон не стоял ступенькой
	if road.startW then out[first + 1].hw = math.max(out[first + 1].hw, road.startW / 2) end
	for i = 2, n do local s = out[first + i]; s.hw = math.max(s.hw, out[first + i - 1].hw - 0.35 * (dists[i] - dists[i - 1])) end
	for i = n - 1, 1, -1 do local s = out[first + i]; s.hw = math.max(s.hw, out[first + i + 1].hw - 0.35 * (dists[i + 1] - dists[i])) end
	for _, b in bridges do
		for i = 1, n do
			local d = math.min(dists[i] - b[1], b[2] - dists[i])
			if d > -BRIM then out[first + i].brim = true end
			-- трещина поперёк дороги узкая, стенки у неё отвесные
			if d > 0 then out[first + i].depth = if b[3] > 0 then b[3] * smooth(d / 9) else C.GorgeDepth * smooth((d - 2) / 26) end
		end
	end
	-- виды местности отрезками
	local left: {Side}, right: {Side} = table.create(n), table.create(n)
	local ends = C.Blend + 70
	local segEnd, L, R, last = -1, NEUTRAL, NEUTRAL, ""
	for i = 1, n do
		local d = dists[i]
		if d > segEnd then
			last = pickKind(rng, biome, last)
			L, R = KINDS[last](rng)
			segEnd = d + rng:NextNumber(C.Segment[1], C.Segment[2])
		end
		local l, r = L, R
		if D1 - d < ends or d - D0 < ends then l, r = NEUTRAL, NEUTRAL end
		if road.side and d - D0 < 620 then
			-- начало ветки развилки: со стороны второй дороги низкий холм, чтобы её было видно
			if road.side < 0 then r = INNER else l = INNER end
		end
		if cliffs[i] ~= 0 then
			if cliffs[i] == 5 then l, r = GLADE, GLADE elseif cliffs[i] == 7 then l, r = TROUGH, TROUGH elseif cliffs[i] == 8 then l, r = GATE, GATE elseif cliffs[i] == 9 then l, r = CREST, CREST elseif cliffs[i] == 6 then l, r = WALL, LEDGE elseif cliffs[i] == -6 then l, r = LEDGE, WALL
			elseif cliffs[i] == 2 then l, r = CRAG, CRAG elseif cliffs[i] == 4 then l, r = ABYSS, ABYSS elseif cliffs[i] == 3 then l, r = CALM, CALM elseif cliffs[i] < 0 then l, r = ABYSS, CRAG else l, r = CRAG, ABYSS end
		end
		left[i], right[i] = l, r
	end
	local far = math.floor(C.Blend / 2 / STEP)
	for i = 1, n do
		local W = if cliffs[i] ~= 0 then 4 else far -- карниз начинается резко
		local la, lr, ls, ra, rr, rs, cnt = 0, 0, 0, 0, 0, 0, 0
		for k = math.max(1, i - W), math.min(n, i + W) do
			local l, r = left[k], right[k]
			la += l.a; lr += l.run; ls += l.st; ra += r.a; rr += r.run; rs += r.st; cnt += 1
		end
		local s = out[first + i]
		s.la, s.lr, s.ls, s.ra, s.rr, s.rs = la / cnt, lr / cnt, ls / cnt, ra / cnt, rr / cnt, rs / cnt
	end
	if road.openStart then out[first + 1].term = -1 end
	if road.openEnd then out[#out].term = 1 end
end

local REACH = C.Reach
local OUTER = C.Outer -- досюда тянется земля

-- высота земли в точке по дорогам рядом. nil — не наша земля (за стыком или далеко), -inf — под дорогой пусто;
-- второе значение — расстояние до края полотна, третье — до оси дороги, четвёртое — земля спрятана под дорогой (у провала)
local function eval(x: number, z: number, near: {Sample}): (number?, number, number, boolean?)
	local best, bd = nil :: Sample?, math.huge
	for _, s in near do
		local dx, dz = x - s.x, z - s.z
		local d = dx * dx + dz * dz
		if d < bd then bd = d; best = s end
	end
	if not best or bd > OUTER * OUTER then return nil, 0, 0 end
	local b = best :: Sample
	local along = (x - b.x) * b.fx + (z - b.z) * b.fz
	if b.term ~= 0 and along * b.term > 0 then return nil, 0, 0 end
	local dist = math.sqrt(math.max(0, bd - math.min(along * along, STEP * STEP / 4)))
	local edge = dist
	local W, y, hw, a, run, st, depth, W2 = 0, 0, 0, 0, 0, 0, 0, 0
	for _, s in near do
		local dx, dz = x - s.x, z - s.z
		local dd = dx * dx + dz * dz
		local e = dd - bd
		if e < SIGMA2 * 4 then
			local w = math.exp(-e / SIGMA2)
			-- плоскость дороги с виражом, дальше от дороги наклон не растёт
			local d = math.sqrt(dd)
			local lim = s.half + 40
			local k = if d > lim then lim / d else 1
			W += w
			y += w * (s.y - (s.ux * dx + s.uz * dz) * k)
			hw += w * s.hw
			local w2 = math.exp(-e / TIGHT)
			W2 += w2; depth += w2 * s.depth
			if dx * s.rx + dz * s.rz < 0 then a += w * s.la; run += w * s.lr; st += w * s.ls
			else a += w * s.ra; run += w * s.rr; st += w * s.rs end
			-- край полотна считает только точка, напротив которой мы стоим: у въезда в лагерь ширина меняется резко
			if math.abs(dx * s.fx + dz * s.fz) <= STEP then edge = math.min(edge, math.abs(dx * s.rx + dz * s.rz) - s.half) end
		end
	end
	y /= W; hw /= W; a /= W; run /= W; st /= W; depth /= W2
	local under = edge < -5 and depth < 12 and not b.fill
	if under and not b.brim then return -math.huge, edge, dist end
	local h = y - LIP - (if under then 1.2 else 0)
	local t = dist - hw - 8
	if t > 2 then h += math.noise(x / 38, z / 38, 5.5) * 1.2 * smooth((t - 2) / 18) end -- мягкие сугробы, без ряби
	t -= st
	if t > 0 then
		local k = 1 - math.exp(-1.7 * (t / run) ^ 1.5)
		-- крупные округлые холмы: мелкие частоты давали рваные склоны
		local n = math.noise(x / 135, z / 135, 1.3) + 0.3 * math.noise(x / 62, z / 62, 7.7)
		-- на пологом месте бугры низкие: там ездят
		h += a * k + n * (3 + 0.24 * math.min(math.abs(a), 130)) * smooth(t / 120)
	end
	-- край мира закрыт горами со всех сторон, и за обрывом тоже
	if dist > REACH - 60 then
		local top = y + 125 + 50 * math.noise(x / 150, z / 150, 6.1) + 12 * math.noise(x / 55, z / 55, 2.9)
		h += (math.max(top, h + 40) - h) * smooth((dist - REACH + 60) / 170)
	end
	if depth > 0 then
		-- ущелье под мостом прорезает и склоны по бокам
		h += (y - LIP - C.GorgeDepth + math.max(0, dist - hw) * 0.12 + 5 * math.noise(x / 31, z / 31, 9.1) - h) * depth / C.GorgeDepth
	end
	return h, edge, dist, under
end

local function key(ix: number, iz: number): number return (ix + 500000) * 1048576 + (iz + 500000) end
local LOW = -1e6

-- чей столбик: номер участка + расстояние до его дороги / 1000. Ближняя дорога забирает землю у дальней
local owner: {[number]: number} = {}
local spans: {[number]: {number}} = {} -- кусок -> от и до какой высоты в нём есть земля
local lastId = 0

-- o.roads: оси дорог участка; o.steep — чем покрыты крутые склоны
Relief.SKIN = 2.1 -- ровная земля видна на столько выше заданной высоты: воксели (2) и чуть-чуть запаса

function Relief.new(o: {roads: {Road}, rng: Random, biome: string, steep: Enum.Material?, cancelled: (() -> boolean)?, budget: number?,
	ground: Enum.Material?, patch: Enum.Material?, from: {p: Vector3, ground: Enum.Material, patch: Enum.Material?}?})
	local samples: {Sample} = {}
	for _, road in o.roads do buildSamples(road, o.rng, o.biome, samples) end
	local flats: {Flat} = {}
	local heights: {[number]: number} = {} -- столбик 4x4 -> высота
	local dists: {[number]: number} = {} -- он же -> расстояние до дороги
	local hidden: {[number]: boolean} = {} -- столбики под дорогой у провала: ставить на них ничего нельзя
	lastId += 1
	local id = lastId

	local self = {flats = flats}

	local function nearOf(x: number, z: number, reach: number): {Sample}
		local bd = math.huge
		for _, s in samples do
			local dx, dz = x - s.x, z - s.z
			local d = dx * dx + dz * dz
			if d < bd then bd = d end
		end
		local list = {}
		if math.sqrt(bd) - reach / 2 > OUTER then return list end
		local lim = (math.sqrt(bd) + reach + 51) ^ 2 -- 51: дальше вес точки уже ничтожен
		for _, s in samples do
			local dx, dz = x - s.x, z - s.z
			if dx * dx + dz * dz <= lim then table.insert(list, s) end
		end
		return list
	end

	local function withFlats(x: number, z: number, h: number, edge: number, list: {Flat}): number
		if edge < 4 then return h end
		for _, f in list do
			local lp = f.cf:PointToObjectSpace(Vector3.new(x, f.cf.Position.Y, z))
			local dx, dz = math.max(0, math.abs(lp.X) - f.hx), math.max(0, math.abs(lp.Z) - f.hz)
			local e = math.sqrt(dx * dx + dz * dz)
			if e > 0 then e = math.max(0, e + math.noise(x / 19, z / 19, 4.2) * math.min(e, 10)) end -- край неровный, не по линейке
			if e < f.margin then
				local y = f.y
				local y2 = f.y2
				if y2 then y += (y2 - y) * math.clamp((lp.Z + f.hz) / (2 * f.hz), 0, 1) end
				h += (y - h) * (1 - smooth(e / f.margin)) * smooth((edge - 4) / 10)
			end
		end
		return h
	end

	-- высота склона до расчистки площадок; nil — земли нет
	function self.rough(x: number, z: number): number?
		local h = eval(x, z, nearOf(x, z, 0))
		return if h and h > LOW then h else nil
	end

	-- высота готовой земли (после build); nil — под дорогой или за краем
	function self.ground(x: number, z: number): number?
		local fx, fz = x / 4 - 0.5, z / 4 - 0.5
		local ix, iz = math.floor(fx), math.floor(fz)
		local a, b, c, d = heights[key(ix, iz)], heights[key(ix + 1, iz)], heights[key(ix, iz + 1)], heights[key(ix + 1, iz + 1)]
		if not (a and b and c and d) or math.min(a, b, c, d) < LOW then return nil end
		if hidden[key(ix, iz)] or hidden[key(ix + 1, iz)] or hidden[key(ix, iz + 1)] or hidden[key(ix + 1, iz + 1)] then return nil end
		fx -= ix; fz -= iz
		return (a * (1 - fx) + b * fx) * (1 - fz) + (c * (1 - fx) + d * fx) * fz
	end

	-- если постройку отменили (новый забег), возвращает то, что успело появиться
	function self.build(): {Chunk}
		local stop = o.cancelled or function() return false end
		local clock, budget = os.clock(), o.budget or C.Budget
		local function breathe()
			if os.clock() - clock > budget then task.wait(); clock = os.clock() end
		end
		-- куски земли рядом с дорогами
		local seen: {[number]: boolean} = {}
		local order: {{x: number, z: number}} = {}
		local r = math.ceil(OUTER / CELL)
		for i = 1, #samples, 4 do
			local s = samples[i]
			local cx, cz = math.floor(s.x / CELL), math.floor(s.z / CELL)
			for ix = cx - r, cx + r do
				for iz = cz - r, cz + r do
					local k = key(ix, iz)
					if not seen[k] then seen[k] = true; table.insert(order, {x = ix, z = iz}) end
				end
			end
		end
		breathe()
		for _, c in order do
			local x0, z0 = c.x * CELL, c.z * CELL
			local mid = Vector3.new(x0 + CELL / 2, 0, z0 + CELL / 2)
			local near = nearOf(mid.X, mid.Z, 92)
			if #near == 0 then continue end
			if stop() then return {} end
			local list: {Flat} = {}
			for _, f in flats do
				if (f.cf.Position * FLAT - mid).Magnitude < f.hx + f.hz + f.margin + 46 then table.insert(list, f) end
			end
			-- далеко от дороги земля гладкая: считаем её через 8 studs, между точками проводим плавно
			local coarse = #list == 0
			local grid, gd = {}, {}
			if coarse then
				local dx, dz = math.huge, 0
				for _, s in near do dx = math.min(dx, (mid.X - s.x) ^ 2 + (mid.Z - s.z) ^ 2) end
				coarse = math.sqrt(dx) > 250
				for i = 0, if coarse then 8 else -1 do
					for j = 0, 8 do
						local h, _, d = eval(x0 + i * 8, z0 + j * 8, near)
						if not h or h < LOW then coarse = false break end
						grid[i * 9 + j], gd[i * 9 + j] = h, d
					end
					if not coarse then break end
				end
			end
			for i = 0, 15 do
				for j = 0, 15 do
					local k = key(c.x * 16 + i, c.z * 16 + j)
					if coarse then
						local g, u, v = (i // 2) * 9 + j // 2, if i % 2 == 0 then 0.25 else 0.75, if j % 2 == 0 then 0.25 else 0.75
						heights[k] = (grid[g] * (1 - u) + grid[g + 9] * u) * (1 - v) + (grid[g + 1] * (1 - u) + grid[g + 10] * u) * v
						dists[k] = gd[g]
						continue
					end
					local x, z = x0 + i * 4 + 2, z0 + j * 4 + 2
					local h, edge, d, under = eval(x, z, near)
					if under then hidden[k] = true end
					if h then
						if h > LOW and #list > 0 then h = withFlats(x, z, h, edge, list) end
						heights[k] = h; dists[k] = d
					end
				end
			end
			breathe()
		end
		-- высоты -> воксели: слой снега, на крутом скала
		local Air, Snow, Rock = Enum.Material.Air, o.ground or Enum.Material.Snow, o.steep or Enum.Material.Slate -- Slate в Terrain нарисован как скала; у Rock поверхность рваная
		local plain = not o.patch and not o.from
		-- земля в точке: пятна второго материала; у начала участка ещё проступает земля предыдущего
		local function surface(x: number, z: number): Enum.Material
			if plain then return Snow end
			local g, p = Snow, o.patch
			local fr = o.from
			if fr then
				local d = math.sqrt((x - fr.p.X) ^ 2 + (z - fr.p.Z) ^ 2) / 230
				if d < 1 and math.noise(x / 24, z / 24, 3.3) * 0.8 + 0.5 > d then g, p = fr.ground, fr.patch end
			end
			-- bare — круг без травы вокруг середины площадки: иначе она растёт сквозь воду
			for _, f in flats do
				local q = f.cf.Position
				if f.bare and (x - q.X) ^ 2 + (z - q.Z) ^ 2 < f.bare ^ 2 then return p or Enum.Material.Snow end
			end
			if p and math.noise(x / 46, z / 46, 8.1) + math.noise(x / 13, z / 13, 2.7) * 0.35 > 0.14 then return p end
			return g
		end
		local chunks: {Chunk} = {}
		local hs, lows, mats, thick = table.create(256, 0), table.create(256, 0), table.create(256, Snow), table.create(256, 4)
		for _, c in order do
			if stop() then return chunks end
			local bx, bz = c.x * 16, c.z * 16
			local mine, solid, lo, hi = 0, 0, math.huge, -math.huge
			for i = 0, 15 do
				for j = 0, 15 do
					local n = i * 16 + j + 1
					local at = key(bx + i, bz + j)
					local h: number? = heights[at]
					local d = math.min(dists[at] or 0, 990)
					local was = owner[at]
					if h and was and math.floor(was) ~= id and (was % 1) * 1000 <= d then h = nil end -- чужая дорога ближе
					hs[n] = h or -math.huge
					lows[n] = if h then 0 else math.huge -- не наш столбик
					if not h then continue end
					owner[at] = id + d / 1000
					mine += 1
					if h < LOW then continue end
					solid += 1
					local low, top = h, h
					for k = 1, 4 do
						local q = heights[key(bx + i + (if k == 1 then 1 elseif k == 2 then -1 else 0), bz + j + (if k == 3 then 1 elseif k == 4 then -1 else 0))]
						if q and q > LOW then low = math.min(low, q); top = math.max(top, q) end
					end
					-- уклон по широкой основе: граница скалы и снега ровная, а поверхность крутого склона без ступенек
					local function at2(p: number, q: number): number
						local v = heights[key(bx + i + p, bz + j + q)]
						return if v and v > LOW then v else h
					end
					local g = math.sqrt((at2(2, 0) - at2(-2, 0)) ^ 2 + (at2(0, 2) - at2(0, -2)) ^ 2) / 16
					-- толще на крутом, но не выше соседей: иначе у края пропасти скала вылезает над дорогой
					thick[n] = math.min(4 * math.min(math.sqrt(1 + g * g), 3), 2 * (top - h) + 4)
					lows[n] = low - 9
					mats[n] = if g > 1.15 + math.noise((bx + i) / 13, (bz + j) / 13, 2.2) * 0.45 then Rock else surface((bx + i) * 4, (bz + j) * 4)
					lo = math.min(lo, low - 9); hi = math.max(hi, h + thick[n] / 2)
				end
			end
			local ck = key(c.x, c.z)
			local span = spans[ck]
			if solid == 0 and not (span and mine > 0) then
				for i = 0, 255 do
					local k = key(bx + i // 16, bz + i % 16)
					if owner[k] and math.floor(owner[k]) == id then owner[k] = nil end
				end
				continue
			end
			local y0, y1 = if solid > 0 then math.floor(lo / 4) else span[1], if solid > 0 then math.ceil(hi / 4) + 2 else span[2]
			-- здесь уже есть земля соседнего участка: наши столбики чистим на всю её высоту
			if span then y0 = math.min(y0, span[1]); y1 = math.max(y1, span[2]) end
			spans[ck] = {y0, y1}
			local region = Region3.new(Vector3.new(bx * 4, y0 * 4, bz * 4), Vector3.new(bx * 4 + CELL, y1 * 4, bz * 4 + CELL))
			local H = y1 - y0
			local M: any, O: any
			if mine < 256 then
				-- часть столбиков чужая (соседний участок): их не трогаем
				M, O = workspace.Terrain:ReadVoxels(region, 4)
			else
				M, O = table.create(16), table.create(16)
				for i = 1, 16 do
					local mx, ox = table.create(H), table.create(H)
					for y = 1, H do mx[y] = table.create(16, Air); ox[y] = table.create(16, 0) end
					M[i] = mx; O[i] = ox
				end
			end
			for i = 0, 15 do
				local mx, ox = M[i + 1], O[i + 1]
				for j = 0, 15 do
					local n = i * 16 + j + 1
					local h = hs[n]
					if lows[n] == math.huge then continue end
					if span and mine < 256 then for y = 1, H do mx[y][j + 1] = Air; ox[y][j + 1] = 0 end end
					if h < LOW then continue end
					local mat, th = mats[n], thick[n]
					for y = math.max(1, math.floor(lows[n] / 4) - y0 + 1), H do
						local f = (h - (y0 + y - 0.5) * 4) / th + 0.5
						if f <= 0 then break end
						mx[y][j + 1] = mat
						ox[y][j + 1] = math.min(f, 1)
					end
				end
			end
			workspace.Terrain:WriteVoxels(region, 4, M, O)
			table.insert(chunks, {x = bx * 4, z = bz * 4, y0 = y0 * 4, y1 = y1 * 4, id = id})
			breathe()
		end
		table.clear(dists)
		return chunks
	end

	return self
end

-- земля, насыпанная поверх рельефа (свод тоннеля): уборка участка снимет её до высоты y
local tops: {[number]: number} = {}
function Relief.raise(p: Vector3, y: number)
	local k = key(p.X // CELL, p.Z // CELL)
	tops[k] = math.max(tops[k] or -math.huge, math.ceil(y / 4) * 4)
end

-- убрать землю участка: соседнюю на стыках не трогаем
function Relief.clear(chunks: {Chunk})
	local clock = os.clock()
	for _, was in chunks do
		local tk = key(was.x // CELL, was.z // CELL)
		local c = if tops[tk] and tops[tk] > was.y1 then table.clone(was) else was
		if c ~= was then c.y1 = tops[tk]; tops[tk] = nil end
		local a, b = Vector3.new(c.x, c.y0, c.z), Vector3.new(c.x + CELL, c.y1, c.z + CELL)
		local bx, bz = c.x // 4, c.z // 4
		local ours, others = {}, false
		for i = 0, 15 do
			for j = 0, 15 do
				local k = key(bx + i, bz + j)
				local who = owner[k]
				if who and math.floor(who) == c.id then ours[i * 16 + j + 1] = true; owner[k] = nil elseif who then others = true end
			end
		end
		if not others then spans[key(c.x // CELL, c.z // CELL)] = nil end
		if others then
			local region = Region3.new(a, b)
			local M, O = workspace.Terrain:ReadVoxels(region, 4)
			for i = 1, 16 do
				for y = 1, (c.y1 - c.y0) / 4 do
					local m, oc = (M :: any)[i][y], (O :: any)[i][y]
					for j = 1, 16 do
						if ours[(i - 1) * 16 + j] then m[j] = Enum.Material.Air; oc[j] = 0 end
					end
				end
			end
			workspace.Terrain:WriteVoxels(region, 4, M, O)
		else
			workspace.Terrain:FillBlock(CFrame.new((a + b) / 2), b - a, Enum.Material.Air)
		end
		if os.clock() - clock > C.Budget then task.wait(); clock = os.clock() end
	end
end

return Relief
