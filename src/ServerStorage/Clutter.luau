--!strict
-- Обстановка вокруг мест у дороги: сугробы у стен и вокруг двора, шины, ветки, хлам по теме места. Всё лежит по рельефу, с его наклоном.
-- Clutter.yard запоминает двор, когда место построено; Clutter.dress расставляет, когда готова земля (Relief.build).
-- Свободное место ищется по карте постройки (Footprint): вещи не стоят внутри стен, перед входом, на ящиках и на метках добычи.
-- Мелочь и снег без столкновений, у тяжёлых вещей — невидимая коробка (Solid).
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local Footprint = require(script.Parent.Footprint)
local C = Config.Clutter

local Clutter = {}

type Map = {X: number, Z: number, Rows: {string}}
export type Yard = {
	m: Model, kind: string, L: CFrame, map: Map?, turn: number,
	cf: CFrame, hx: number, hz: number,      -- постройка: центр на земле и половины сторон
	keep: {Vector3},                        -- добыча и метки: не загораживать
}
type Item = {string | number} -- {модель, от, до}

-- R — радиус на земле, Solid — доля габарита для столкновения
local INFO: {[string]: {R: number, Solid: number?}} = {
	TireFlat = {R = 2.2}, TireStack = {R = 3, Solid = 0.75}, TireStuck = {R = 2.6, Solid = 0.5},
	BranchA = {R = 3.4}, BranchB = {R = 2.6}, BranchPile = {R = 3.2}, LogFallen = {R = 4.6, Solid = 0.7},
	BarrelRust = {R = 1.9, Solid = 0.6}, BarrelFallen = {R = 2.4, Solid = 0.6}, CrateBroken = {R = 3, Solid = 0.5},
	PlankPile = {R = 3.6}, Pallet = {R = 2.8, Solid = 0.85}, ChopBlock = {R = 2.8, Solid = 0.4}, OldSled = {R = 3.2},
	SkisStuck = {R = 2}, FenceBroken = {R = 4.4}, FishCrate = {R = 1.8}, BucketTin = {R = 1.4}, CableSpool = {R = 2.8, Solid = 0.7},
	SandBags = {R = 3.8, Solid = 0.75}, TarpHeap = {R = 3.6, Solid = 0.8}, MetalScrap = {R = 3}, Suitcase = {R = 2.2}, Cone = {R = 1.3},
	TrashBags = {R = 2.4}, RocksSnow = {R = 3.2, Solid = 0.6}, GrassDry = {R = 1.5}, Bones = {R = 3.4}, CarBuried = {R = 8.5, Solid = 0.5},
	Woodpile = {R = 4.2, Solid = 0.9}, Bush = {R = 2.4}, Stump = {R = 2.4, Solid = 0.5}, IceBlockA = {R = 4.5, Solid = 0.8}, IceBlockB = {R = 3, Solid = 0.8},
}

-- что лежит во дворе: первым — крупное, ему труднее найти место
local YARD: {[string]: {Item}} = {
	Hut = {{"Woodpile", 1, 1}, {"LogFallen", 1, 1}, {"FenceBroken", 1, 2}, {"OldSled", 1, 1}, {"ChopBlock", 1, 1}, {"BarrelRust", 1, 2}, {"SkisStuck", 1, 1}, {"BucketTin", 1, 2}, {"BranchA", 1, 2}},
	Cabin = {{"FenceBroken", 1, 1}, {"LogFallen", 0, 1}, {"ChopBlock", 1, 1}, {"TireStack", 0, 1}, {"OldSled", 0, 1}, {"BarrelRust", 1, 2}, {"BucketTin", 1, 1}, {"PlankPile", 1, 1}, {"BranchB", 1, 2}},
	Truck = {{"TireStack", 1, 1}, {"TarpHeap", 1, 1}, {"TireStuck", 1, 1}, {"TireFlat", 2, 4}, {"BarrelFallen", 1, 1}, {"CrateBroken", 1, 2}, {"MetalScrap", 1, 1}, {"Cone", 1, 3}, {"BranchB", 0, 1}},
	Gas = {{"TireStack", 1, 2}, {"Pallet", 1, 1}, {"TireFlat", 2, 3}, {"TireStuck", 0, 1}, {"BarrelRust", 2, 3}, {"BarrelFallen", 1, 1}, {"TrashBags", 1, 2}, {"Cone", 2, 3}},
	Plane = {{"TarpHeap", 1, 1}, {"BranchPile", 1, 1}, {"MetalScrap", 3, 5}, {"CrateBroken", 1, 1}, {"TireFlat", 1, 2}, {"Suitcase", 3, 4}, {"BarrelFallen", 1, 1}, {"BranchA", 1, 2}},
	Airdrop = {{"LogFallen", 0, 1}, {"TarpHeap", 1, 1}, {"CrateBroken", 2, 3}, {"PlankPile", 1, 1}, {"BranchPile", 1, 1}, {"BranchA", 2, 3}, {"MetalScrap", 0, 1}},
	Tower = {{"SandBags", 2, 3}, {"CableSpool", 1, 1}, {"FenceBroken", 1, 2}, {"PlankPile", 1, 1}, {"BarrelRust", 1, 2}, {"CrateBroken", 1, 1}, {"TireFlat", 0, 1}, {"BucketTin", 0, 1}},
	Cave = {{"IceBlockA", 1, 2}, {"IceBlockB", 1, 2}, {"RocksSnow", 3, 4}, {"Bones", 1, 1}, {"CrateBroken", 0, 1}, {"BranchB", 1, 2}, {"SkisStuck", 0, 1}},
	Fishing = {{"OldSled", 1, 1}, {"IceBlockA", 1, 1}, {"FishCrate", 2, 3}, {"BarrelRust", 1, 1}, {"BucketTin", 1, 2}, {"Pallet", 0, 1}, {"SkisStuck", 0, 1}, {"BranchB", 1, 1}},
}
-- что растёт и лежит вокруг двора, на склоне
local AROUND: {Item} = {{"Stump", 1, 3}, {"Bush", 2, 4}, {"RocksSnow", 2, 3}, {"LogFallen", 0, 1}, {"BranchA", 1, 2}, {"BranchB", 1, 2}, {"GrassDry", 4, 7}}
-- крупное, чему на площадке мало места
local WRECK: {[string]: {Item}} = {Gas = {{"CarBuried", 1, 1}}, Truck = {{"CarBuried", 0, 1}}, Cabin = {{"CarBuried", 0, 1}}}
local DRIFTS = {"DriftA", "DriftB", "DriftC"}
local MAPS = {Hut = "HunterHut", Cabin = "StopHut", Truck = "AbandonedTruck", Gas = "GasStation", Plane = "CrashedPlane", Airdrop = "Airdrop", Tower = "Watchtower", Cave = "IceCave", Fishing = "FishingHole"}
local STANDS = {TireStack = true, BarrelRust = true, ChopBlock = true, SkisStuck = true, CableSpool = true, Cone = true, GrassDry = true, Stump = true, BucketTin = true, Bush = true, TireStuck = true, FenceBroken = true}
local LANE = 6 -- проход от дороги ко входу: половина ширины

-- cf — центр верхней грани площадки; turn — поворот модели относительно L
function Clutter.yard(m: Model, kind: string, L: CFrame, cf: CFrame, hx: number, hz: number, turn: number?): Yard
	local keep = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Crate" or d.Name == "PropSpawn" or d.Name == "PartSpawn" or d.Name == "AirdropCrate" or d.Name == "FireBarrel") then
			table.insert(keep, d.Position)
		end
	end
	return {m = m, kind = kind, L = L, map = (Footprint :: any)[(MAPS :: any)[kind]], turn = turn or 0, cf = cf, hx = hx, hz = hz, keep = keep}
end

function Clutter.dress(y: Yard, rng: Random, ground: (number, number) -> number?): {{p: Vector3, r: number}}
	-- настоящая поверхность снега: воксели сглаживаются, и земля выше расчётной
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {workspace.Terrain}
	local top = y.L.Position.Y
	local function land(x: number, z: number): number?
		local h = ground(x, z)
		if not h then return nil end
		local hit = workspace:Raycast(Vector3.new(x, h + 30, z), Vector3.new(0, -60, 0), rp)
		return if hit then hit.Position.Y else h
	end
	-- добыча вне постройки ложится на склон
	for _, d in y.m:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "PropSpawn" or d.Name == "PartSpawn") then
			local lp = y.cf:PointToObjectSpace(d.Position)
			if math.abs(lp.X) > y.hx or math.abs(lp.Z) > y.hz then
				local h = land(d.Position.X, d.Position.Z)
				if h then d.CFrame += Vector3.new(0, h + 0.1 - d.Position.Y, 0) end
			end
		end
	end
	if not C.Enabled then return {} end
	local box = Instance.new("Folder"); box.Name = "Clutter"
	-- расстановка не дольше бюджета за кадр: рядом едут игроки
	local clock = os.clock()
	local function breathe()
		if os.clock() - clock > Config.Relief.Budget then task.wait(); clock = os.clock() end
	end
	local map, back = y.map, CFrame.Angles(0, -y.turn, 0)
	local inv = y.cf:Inverse() * y.L -- из осей входа в оси площадки
	local put: {{p: Vector3, r: number, name: string?}} = {}
	for _, k in y.keep do table.insert(put, {p = y.L:PointToObjectSpace(k) * Vector3.new(1, 0, 1), r = 2.6}) end

	local function busy(x: number, z: number): boolean -- x, z в осях входа
		if not map then return false end
		local q = back * Vector3.new(x, 0, z)
		local row = map.Rows[math.floor(q.Z / 2) - map.Z + 1]
		local c = math.floor(q.X / 2) - map.X + 1
		return row ~= nil and c >= 1 and string.sub(row, c, c) == "#"
	end
	local function open(x: number, z: number, r: number, gap: number): boolean
		if z < 2 and math.abs(x) < LANE + r * 0.8 then return false end
		for _, q in put do
			if (q.p.X - x) ^ 2 + (q.p.Z - z) ^ 2 < (q.r + r + gap) ^ 2 then return false end
		end
		for k = 0, 15 do
			local a, d = k * math.pi / 4, if k < 8 then r + 0.6 else r * 0.5
			if busy(x + math.cos(a) * d, z + math.sin(a) * d) then return false end
		end
		return not busy(x, z)
	end
	-- высота и наклон земли; nil — дорога или слишком круто
	local function level(x: number, z: number, r: number): (number?, Vector3)
		local w = y.L * Vector3.new(x, 0, z)
		local up = Vector3.yAxis
		local h = land(w.X, w.Z)
		if not h then return nil, up end
		local d = r * 0.8 + 1
		local e: {number} = {}
		for k = 0, 3 do
			local a = k * math.pi / 2
			local near = land(w.X + math.cos(a) * d, w.Z + math.sin(a) * d)
			if not near or math.abs(near - h) > d * 0.6 then return nil, up end
			-- до дороги остаётся запас
			if not ground(w.X + math.cos(a) * (r + 9), w.Z + math.sin(a) * (r + 9)) then return nil, up end
			e[k + 1] = near
		end
		h = (h * 2 + (e[1] + e[2] + e[3] + e[4]) / 4) / 3
		return h - top, Vector3.new(e[3] - e[1], 2 * d, e[4] - e[2]).Unit
	end
	local function set(name: string, x: number, z: number, h: number, up: Vector3, yaw: number, scale: number, r: number, solid: number?)
		-- лежачее повторяет склон, стоячее наклоняется чуть-чуть
		if STANDS[name] then
			h -= r * 0.5 * math.sqrt(1 - up.Y * up.Y) / up.Y -- нижний край не висит над склоном
			up = Vector3.yAxis:Lerp(up, 0.35).Unit
		end
		local at = y.L * CFrame.new(x, h, z) * CFrame.Angles(0, yaw, 0)
		local k = Dress.put(name, CFrame.new(at.Position) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, up) * at.Rotation, box, scale, solid)
		if not k then return end
		for _, d in k:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Snow" or r < 2.5) then d.CastShadow = false end
		end
		table.insert(put, {p = Vector3.new(x, 0, z), r = r, name = name})
	end

	-- снег, наметённый к стенам: идём снаружи к постройке, пока не упрёмся
	if map then
		local want = rng:NextInteger(C.WallDrifts[1], C.WallDrifts[2])
		for _ = 1, want * 8 do
			if want <= 0 then break end
			breathe()
			local side = rng:NextInteger(1, 3)
			local dir = if side == 1 then Vector3.new(-1, 0, 0) elseif side == 2 then Vector3.new(1, 0, 0) else Vector3.new(0, 0, -1)
			local across = Vector3.new(dir.Z, 0, -dir.X)
			local from = -dir * 34 + across * rng:NextNumber(-12, 12)
			local function hit(o: number): number
				for t = 0, 34 do
					local q = from + across * o + dir * (t + 0.5) -- середина шага: край клетки одинаков с любой стороны дома
					if busy(q.X, q.Z) then return t end
				end
				return 99
			end
			local t = hit(0)
			if t < 34 and math.abs(hit(-3) - t) <= 2 and math.abs(hit(3) - t) <= 2 then
				local q = from + dir * t -- ровно у края стены: ближе сугроб пролез бы внутрь дома
				local s = rng:NextNumber(0.75, 1.3)
				local clear = not (q.Z < 0 and math.abs(q.X) < LANE + 5)
				for _, o in put do if ((o.p - (q - dir * 3)) :: Vector3).Magnitude < o.r + 3.5 * s then clear = false end end
				local h, up = nil :: number?, Vector3.yAxis
				if clear then h, up = level(q.X, q.Z, 3) end
				if h then
					-- спина модели (+Z) смотрит в стену
					set("DriftWall", q.X, q.Z, h - 0.1, up, math.atan2(dir.X, dir.Z), s, 3 * s)
					want -= 1
				end
			end
		end
	end

	local function scatter(list: {Item}, near: boolean)
		for _, it in list do
			local name = it[1] :: string
			local info = INFO[name]
			local n = math.floor(rng:NextInteger(it[2] :: number, it[3] :: number) * C.Amount + 0.5)
			for _ = 1, n do
				breathe()
				-- из нескольких свободных мест берём ближайшее к постройке и другим вещам: хлам лежит кучками
				local best, bx, bz, bh, bs, bup = math.huge, 0, 0, 0, 1, Vector3.yAxis
				for _ = 1, 45 do
					-- двор — овал вокруг постройки, без прямых краёв
					local a = rng:NextNumber(0, 6.28)
					local k = if near then rng:NextNumber(0.3, 1.35) else 1.35
					local out = if near then 0 else rng:NextNumber(0, C.Reach)
					local p = Vector3.new(math.cos(a) * ((y.hx + 5) * k + out), 0, math.sin(a) * ((y.hz + 5) * k + out))
					local q = inv:Inverse() * p
					local s = rng:NextNumber(0.95, 1.25)
					if open(q.X, q.Z, info.R * s, 0.5) then
						local h, up = level(q.X, q.Z, info.R * s)
						if h then
							local d = if near then q.Magnitude * 0.4 else rng:NextNumber(0, 12)
							local side = math.huge
							for _, o in put do
								local far = (o.p - q).Magnitude
								side = math.min(side, far - o.r)
								if o.name == name and far < 18 then d += 18 - far end -- одинаковые не рядом
							end
							d += math.min(side, 30)
							if d < best then best, bx, bz, bh, bs, bup = d, q.X, q.Z, h, s, up end
						end
					end
				end
				if best < math.huge then set(name, bx, bz, bh - 0.1, bup, rng:NextNumber(0, 6.28), bs, info.R * bs, info.Solid) end
			end
		end
	end
	scatter(YARD[y.kind] or {}, true)
	scatter(WRECK[y.kind] or {}, false)

	for _ = 1, rng:NextInteger(C.RimDrifts[1], C.RimDrifts[2]) do
		breathe()
		for _ = 1, 14 do
			local a, k = rng:NextNumber(0, 6.28), rng:NextNumber(0.95, 1.9)
			local q = inv:Inverse() * Vector3.new(math.cos(a) * (y.hx + 4) * k, 0, math.sin(a) * (y.hz + 4) * k)
			local s = rng:NextNumber(0.8, 1.5)
			if open(q.X, q.Z, 4 * s, -2) then
				local h, up = level(q.X, q.Z, 4 * s)
				if h then
					set(DRIFTS[rng:NextInteger(1, 3)], q.X, q.Z, h - 0.2, up, rng:NextNumber(0, 6.28), s, 3.6 * s)
					break
				end
			end
		end
	end
	scatter(AROUND, false)
	box.Parent = y.m
	local used = {}
	for _, o in put do table.insert(used, {p = y.L * o.p, r = o.r}) end
	return used
end

return Clutter
