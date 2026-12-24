--!strict
--!native
-- Рельеф вокруг дороги: склоны, обрывы, хребты, каньоны, ущелья под мостами. Всё из Terrain.
-- TrackGen отдаёт оси всех дорог участка. Высота земли в точке зависит от расстояния до дороги и вида местности,
-- вид меняется вдоль дороги плавно. Под самой дорогой земли нет: её держат детали.
-- Соседние участки делят землю по плоскости стыка, поэтому высота на стыке у обоих одинаковая (вид NEUTRAL).
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Movers = require(game:GetService("ReplicatedStorage").Shared.Movers)
local C = Config.Relief

local Relief = {}

-- a — высота склона (меньше нуля — обрыв), run — на сколько растянут, st — где начинается от края дороги
export type Side = {a: number, run: number, st: number}
export type Row = {p: Vector3, dist: number, w: number, up: Vector3?, bridge: boolean?, fill: boolean?, cliff: number?, crack: number?} -- cliff: обрыв у самого края, -1 слева, 1 справа, 2 — скалы с обеих сторон, 3 — ровное поле, 5 — пологий лес у тропинки, ±6 — узкий карниз, 7 — жёлоб; crack: трещина такой глубины; fill: под дорогой тоже земля
export type Road = {rows: {Row}, side: number?, openStart: boolean?, openEnd: boolean?, startW: number?}
-- площадка: земля ровная на высоте y, от краёв плавно переходит в склон. y2 — высота дальнего края (+Z), если это съезд
export type Flat = {cf: CFrame, hx: number, hz: number, y: number, y2: number?, margin: number}
export type Chunk = {x: number, z: number, y0: number, y1: number, mask: {boolean}?}

local STEP = 8          -- шаг точек вдоль дороги
local SIGMA2 = 2 * 18 ^ 2
local CELL = 64         -- сторона куска в studs: 16 x 16 столбиков
local FLAT = Vector3.new(1, 0, 1)
local LIP = 3.1         -- земля у дороги ниже полотна (воксели рисуются на 2 выше заданного, выходит около 1): обочина уходит под снег
local NEUTRAL: Side = {a = 60, run = 170, st = 60}
local ABYSS: Side = {a = -300, run = 62, st = 1}   -- карниз: пропасть сразу за обочиной
local CRAG: Side = {a = 120, run = 52, st = 16}   -- и скала с другой стороны
local CALM: Side = {a = 18, run = 180, st = 105}  -- поле у большого места (LandmarkGen)
local GLADE: Side = {a = 26, run = 170, st = 70}  -- пологий лес вокруг объездной тропинки
local LEDGE: Side = {a = -300, run = 40, st = 0.5} -- узкий карниз: пропасть у самого полотна
local WALL: Side = {a = 120, run = 34, st = 2}     -- и отвесная скала с другой стороны
local TROUGH: Side = {a = Movers.Trough.a, run = Movers.Trough.run, st = Movers.Trough.st} -- жёлоб: по бортам катаются брёвна
local INNER: Side = {a = 28, run = 140, st = 50} -- между дорогами развилки

-- виды местности: слева, справа
local function side(rng: Random, a0: number, a1: number, r0: number, r1: number, s0: number, s1: number): Side
	return {a = rng:NextNumber(a0, a1), run = rng:NextNumber(r0, r1), st = rng:NextNumber(s0, s1)}
end
local KINDS: {[string]: (Random) -> (Side, Side)} = {
	Valley = function(rng) return side(rng, 45, 95, 150, 210, 60, 95), side(rng, 45, 95, 150, 210, 60, 95) end,
	Ledge = function(rng)
		local wall, drop = side(rng, 80, 140, 55, 90, 45, 75), side(rng, -300, -300, 110, 150, 45, 70)
		if rng:NextNumber() < 0.5 then return wall, drop end
		return drop, wall
	end,
	Ridge = function(rng) return side(rng, -300, -300, 130, 180, 50, 80), side(rng, -300, -300, 130, 180, 50, 80) end,
	Open = function(rng) return side(rng, 14, 36, 150, 200, 110, 150), side(rng, 14, 36, 150, 200, 110, 150) end,
	Walls = function(rng) return side(rng, 85, 140, 40, 62, 40, 65), side(rng, 85, 140, 40, 62, 40, 65) end,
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
	half: number, hw: number, depth: number, la: number, lr: number, ls: number, ra: number, rr: number, rs: number, term: number, fill: boolean,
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
				half = b.w / 2, hw = b.w / 2, depth = 0, la = 0, lr = 1, ls = 0, ra = 0, rr = 1, rs = 0, term = 0, fill = a.fill == true or b.crack ~= nil})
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
			-- трещина поперёк дороги узкая, стенки у неё отвесные
			if d > 0 then out[first + i].depth = if b[3] > 0 then b[3] * smooth(d / 9) else C.GorgeDepth * smooth((d - 4) / 34) end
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
			if cliffs[i] == 5 then l, r = GLADE, GLADE elseif cliffs[i] == 7 then l, r = TROUGH, TROUGH elseif cliffs[i] == 6 then l, r = WALL, LEDGE elseif cliffs[i] == -6 then l, r = LEDGE, WALL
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

-- высота земли в точке по дорогам рядом. nil — не наша земля (за стыком или далеко), -inf — под дорогой пусто;
-- второе значение — расстояние до края полотна
local function eval(x: number, z: number, near: {Sample}): (number?, number)
	local best, bd = nil :: Sample?, math.huge
	for _, s in near do
		local dx, dz = x - s.x, z - s.z
		local d = dx * dx + dz * dz
		if d < bd then bd = d; best = s end
	end
	if not best or bd > REACH * REACH then return nil, 0 end
	local b = best :: Sample
	local along = (x - b.x) * b.fx + (z - b.z) * b.fz
	if b.term ~= 0 and along * b.term > 0 then return nil, 0 end
	local dist = math.sqrt(math.max(0, bd - math.min(along * along, STEP * STEP / 4)))
	local edge = dist
	local W, y, hw, a, run, st, depth = 0, 0, 0, 0, 0, 0, 0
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
			depth += w * s.depth
			if dx * s.rx + dz * s.rz < 0 then a += w * s.la; run += w * s.lr; st += w * s.ls
			else a += w * s.ra; run += w * s.rr; st += w * s.rs end
			-- край полотна считает только точка, напротив которой мы стоим: у въезда в лагерь ширина меняется резко
			if math.abs(dx * s.fx + dz * s.fz) <= STEP then edge = math.min(edge, math.abs(dx * s.rx + dz * s.rz) - s.half) end
		end
	end
	y /= W; hw /= W; a /= W; run /= W; st /= W; depth /= W
	if edge < -5 and depth < 12 and not b.fill then return -math.huge, edge end
	local h = y - LIP
	local t = dist - hw - 8
	if t > 2 then h += math.noise(x / 23, z / 23, 5.5) * 1.1 * smooth((t - 2) / 14) end
	t -= st
	if t > 0 then
		local k = 1 - math.exp(-1.7 * (t / run) ^ 1.5)
		local n = math.noise(x / 118, z / 118, 1.3) + 0.45 * math.noise(x / 47, z / 47, 7.7) + 0.2 * math.noise(x / 19, z / 19, 3.1)
		-- на пологом месте бугры низкие: там ездят
		h += a * k + n * (3 + 0.3 * math.min(math.abs(a), 130)) * smooth(t / 110)
		-- край мира закрыт горами
		if a > 0 then h += 80 * math.min(1, a / 14) * smooth((dist - REACH + 85) / 85) end
	end
	if depth > 0 then
		-- ущелье под мостом прорезает и склоны по бокам
		h += (y - LIP - C.GorgeDepth + math.max(0, dist - hw) * 0.12 + 5 * math.noise(x / 31, z / 31, 9.1) - h) * depth / C.GorgeDepth
	end
	return h, edge
end

local function key(ix: number, iz: number): number return (ix + 500000) * 1048576 + (iz + 500000) end
local LOW = -1e6

-- o.roads: оси дорог участка; o.steep — чем покрыты крутые склоны
Relief.SKIN = 2.1 -- ровная земля видна на столько выше заданной высоты: воксели (2) и чуть-чуть запаса

function Relief.new(o: {roads: {Road}, rng: Random, biome: string, steep: Enum.Material?, cancelled: (() -> boolean)?, budget: number?,
	ground: Enum.Material?, patch: Enum.Material?, from: {p: Vector3, ground: Enum.Material, patch: Enum.Material?}?})
	local samples: {Sample} = {}
	for _, road in o.roads do buildSamples(road, o.rng, o.biome, samples) end
	local flats: {Flat} = {}
	local heights: {[number]: number} = {} -- столбик 4x4 -> высота

	local self = {flats = flats}

	local function nearOf(x: number, z: number, reach: number): {Sample}
		local bd = math.huge
		for _, s in samples do
			local dx, dz = x - s.x, z - s.z
			local d = dx * dx + dz * dz
			if d < bd then bd = d end
		end
		local list = {}
		if math.sqrt(bd) - reach / 2 > REACH then return list end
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
		local r = math.ceil(REACH / CELL)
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
			for i = 0, 15 do
				for j = 0, 15 do
					local x, z = x0 + i * 4 + 2, z0 + j * 4 + 2
					local h, edge = eval(x, z, near)
					if h then
						if h > LOW and #list > 0 then h = withFlats(x, z, h, edge, list) end
						heights[key(c.x * 16 + i, c.z * 16 + j)] = h
					end
				end
			end
			breathe()
		end
		-- высоты -> воксели: слой снега, на крутом скала
		local Air, Snow, Rock = Enum.Material.Air, o.ground or Enum.Material.Snow, o.steep or Enum.Material.Rock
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
			if p and math.noise(x / 46, z / 46, 8.1) + math.noise(x / 13, z / 13, 2.7) * 0.35 > 0.14 then return p end
			return g
		end
		local chunks: {Chunk} = {}
		local hs, lows, mats = table.create(256, 0), table.create(256, 0), table.create(256, Snow)
		for _, c in order do
			if stop() then return chunks end
			local bx, bz = c.x * 16, c.z * 16
			local mine, solid, lo, hi = 0, 0, math.huge, -math.huge
			local mask: {boolean} = table.create(256, false)
			for i = 0, 15 do
				for j = 0, 15 do
					local n = i * 16 + j + 1
					local h = heights[key(bx + i, bz + j)]
					hs[n] = h or -math.huge
					if not h then continue end
					mine += 1; mask[n] = true
					if h < LOW then continue end
					solid += 1
					local low, top = h, h
					for k = 1, 4 do
						local q = heights[key(bx + i + (if k == 1 then 1 elseif k == 2 then -1 else 0), bz + j + (if k == 3 then 1 elseif k == 4 then -1 else 0))]
						if q and q > LOW then low = math.min(low, q); top = math.max(top, q) end
					end
					lows[n] = low - 9
					mats[n] = if top - low > 10.5 + math.noise((bx + i) / 7, (bz + j) / 7, 2.2) * 6 then Rock else surface((bx + i) * 4, (bz + j) * 4)
					lo = math.min(lo, low - 9); hi = math.max(hi, h)
				end
			end
			if solid == 0 then continue end
			local y0, y1 = math.floor(lo / 4), math.ceil(hi / 4) + 2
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
					if h < LOW then continue end
					local mat = mats[n]
					for y = math.max(1, math.floor(lows[n] / 4) - y0 + 1), H do
						local f = (h - (y0 + y - 1) * 4) / 4
						if f <= 0 then break end
						mx[y][j + 1] = mat
						ox[y][j + 1] = math.min(f, 1)
					end
				end
			end
			workspace.Terrain:WriteVoxels(region, 4, M, O)
			table.insert(chunks, {x = bx * 4, z = bz * 4, y0 = y0 * 4, y1 = y1 * 4, mask = if mine < 256 then mask else nil})
			breathe()
		end
		return chunks
	end

	return self
end

-- убрать землю участка: соседнюю на стыках не трогаем
function Relief.clear(chunks: {Chunk})
	local clock = os.clock()
	for _, c in chunks do
		local a, b = Vector3.new(c.x, c.y0, c.z), Vector3.new(c.x + CELL, c.y1, c.z + CELL)
		local mask = c.mask
		if mask then
			local region = Region3.new(a, b)
			local M, O = workspace.Terrain:ReadVoxels(region, 4)
			for i = 1, 16 do
				for y = 1, (c.y1 - c.y0) / 4 do
					local m, oc = (M :: any)[i][y], (O :: any)[i][y]
					for j = 1, 16 do
						if mask[(i - 1) * 16 + j] then m[j] = Enum.Material.Air; oc[j] = 0 end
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
