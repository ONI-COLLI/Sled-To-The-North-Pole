--!strict
-- Подземелье для PlaceGen: вход у дороги, лестница вниз и 3–5 комнат, каждый раз в новом порядке.
-- Без сундуков: добыча лежит на полу, столах и полках. Настройки — Config.Dungeon, модели — Models.Dungeon (blender/paint_dungeon.py).
-- Комнаты стоят на сетке с шагом 42: (i, j) — вдоль дороги и от неё; первая (0, 0) под входом, пол на 19 ниже земли.
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local D = Config.Dungeon

local DungeonGen = {}
export type Cell = { i: number, j: number }

local STEP, FIRST, FLOOR = 42, 29, -19
DungeonGen.Half = 15
DungeonGen.CUT = 4.5 -- верх выемки под землёй: земля тоньше провалится, толще пролезет сквозь потолок
DungeonGen.Bury = 14 -- на столько можно подсыпать склон над комнатой
local SIDES = { {0, 1}, {1, 0}, {0, -1}, {-1, 0} } -- +Z, +X, -Z, -X
local YAW = { 0, math.pi / 2, math.pi, -math.pi / 2 }

local function key(i: number, j: number): number return i * 10 + j end
function DungeonGen.center(c: Cell): Vector3 return Vector3.new(c.i * STEP, FLOOR, FIRST + c.j * STEP) end

-- какие комнаты поместятся: fits(середина в осях входа) — хватает ли земли сверху; nil — места нет
function DungeonGen.plan(rng: Random, fits: (Vector3) -> boolean): {Cell}?
	local rooms: {Cell} = {{i = 0, j = 0}}
	if not fits(DungeonGen.center(rooms[1])) then return nil end
	local seen = {[key(0, 0)] = true}
	local want = rng:NextInteger(D.Rooms[1], D.Rooms[2])
	local edge: {Cell} = {{i = -1, j = 0}, {i = 1, j = 0}, {i = 0, j = 1}}
	while #rooms < want and #edge > 0 do
		local c = table.remove(edge, rng:NextInteger(1, #edge)) :: Cell
		if seen[key(c.i, c.j)] then continue end
		seen[key(c.i, c.j)] = true
		if not fits(DungeonGen.center(c)) then continue end
		table.insert(rooms, c)
		for _, s in SIDES do
			local i, j = c.i + s[1], c.j + s[2]
			if math.abs(i) <= 1 and j >= 0 and j <= 1 and not seen[key(i, j)] then table.insert(edge, {i = i, j = j}) end
		end
	end
	return if #rooms >= D.Rooms[1] then rooms else nil
end

-- вынуть землю там, где лестница и комнаты; вызывать после Relief.build
function DungeonGen.dig(m: Model)
	local L, list = m:GetAttribute("DigAt") :: CFrame?, m:GetAttribute("DigRooms") :: string?
	if not L or not list then return end
	local function air(at: Vector3, size: Vector3) workspace.Terrain:FillBlock(L * CFrame.new(at), size, Enum.Material.Air) end
	air(Vector3.new(0, -9, 0.6), Vector3.new(12.5, 24, 27))
	for _, s in string.split(list, ";") do
		local v = string.split(s, ",")
		air(Vector3.new(tonumber(v[1]) :: number, -DungeonGen.CUT - 9, tonumber(v[2]) :: number), Vector3.new(tonumber(v[3]) :: number, 18, tonumber(v[4]) :: number))
	end
end

local function weighted(rng: Random, list: {[string]: number}): string
	local names, sum = {}, 0
	for n, w in list do table.insert(names, n); sum += w end
	table.sort(names) -- порядок не зависит от хеша
	local x = rng:NextNumber() * sum
	for _, n in names do x -= list[n]; if x <= 0 then return n end end
	return names[#names]
end

local WARM, COLD = Color3.fromRGB(255, 176, 92), Color3.fromRGB(130, 205, 255)

function DungeonGen.fill(c: any, rooms: {Cell}, biome: string?)
	local rng: Random, m: Model, L: CFrame = c.rng, c.m, c.L
	local dug = {}
	local has = {}
	for _, r in rooms do has[key(r.i, r.j)] = true end

	local function place(name: string, cf: CFrame, scale: number?)
		local src = Dress.source(name)
		if not src then return end
		local x = src:Clone()
		if scale then x:ScaleTo(scale) end
		x:PivotTo(cf); x.Parent = m
	end
	local function light(cf: CFrame, color: Color3, range: number, brightness: number): BasePart
		local g = Instance.new("Part"); g.Name = "Light"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
		g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false; g.CFrame = cf
		local l = Instance.new("PointLight"); l.Color = color; l.Range = range; l.Brightness = brightness; l.Parent = g
		g.Parent = m
		return g
	end
	-- вещь лежит там, где её положили. Имя не PropSpawn: Clutter поднял бы метку на снег
	local function loot(cf: CFrame, id: string?)
		local g = Instance.new("Part"); g.Name = "DeepSpawn"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
		g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
		g.CFrame = cf * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		g:SetAttribute("ItemId", id or (if biome == "Candy" and rng:NextNumber() < D.CandyShare then weighted(rng, Config.Cargo.CandyItems) else weighted(rng, D.Loot)))
		CollectionService:AddTag(g, "PropSpawn"); g.Parent = m
	end

	light(L * CFrame.new(0, 6.5, -9), WARM, 16, 1)
	light(L * CFrame.new(0, -9.5, 8.5), WARM, 18, 1)

	local last = #rooms -- в самой дальней комнате обязательно лежит находка
	for n, r in rooms do
		if DungeonGen.center(r).Magnitude > DungeonGen.center(rooms[last]).Magnitude then last = n end
	end
	for n, r in rooms do
		local at = DungeonGen.center(r)
		local C = L * CFrame.new(at)
		local ice = n > 1 and rng:NextNumber() < D.IceRooms
		place(if ice then "DgFrost" else "DgRoom", C)
		table.insert(dug, ("%d,%d,34,34"):format(at.X, at.Z))
		-- проёмы: к соседям коридор, к лестнице открыто, остальные заложены
		for k, s in SIDES do
			local i, j = r.i + s[1], r.j + s[2]
			if has[key(i, j)] then
				if k <= 2 then
					local mid = at + Vector3.new(s[1], 0, s[2]) * (STEP / 2)
					place("DgHall", L * CFrame.new(mid) * CFrame.Angles(0, YAW[k], 0))
					table.insert(dug, if k == 1 then ("%d,%d,10,13"):format(mid.X, mid.Z) else ("%d,%d,13,10"):format(mid.X, mid.Z))
				end
			elseif not (r.i == 0 and r.j == 0 and k == 3) then
				place("DgPlug", C * CFrame.Angles(0, YAW[k], 0) * CFrame.new(0, 0, 14.6))
			end
		end
		-- восемь мест у стен: факелы, полки, хлам
		local slots = {}
		for k = 1, 4 do for _, x in {-8, 8} do table.insert(slots, C * CFrame.Angles(0, YAW[k], 0) * CFrame.new(x, 0, 0)) end end
		for k = #slots, 2, -1 do local q = rng:NextInteger(1, k); slots[k], slots[q] = slots[q], slots[k] end
		for k = 1, D.Torches do
			local w = slots[k]
			place("DgTorch", w * CFrame.new(0, 4.4, 13.9))
			local g = light(w * CFrame.new(0, 7.6, 12.5), if ice then COLD else WARM, 24, 1.1)
			local f = Instance.new("Fire"); f.Size = 2; f.Heat = 3
			if ice then f.Color = COLD; f.SecondaryColor = Color3.fromRGB(60, 120, 255) end
			f.Parent = g
		end
		for k = D.Torches + 1, D.Torches + 2 do
			local w = slots[k] * CFrame.new(0, 0, 12.6)
			place("DgShelf", w, 0.8)
			for _, y in {0.95, 3.0} do
				if rng:NextNumber() < D.ShelfChance then loot(w * CFrame.new(rng:NextNumber(-1.8, 1.8), y, -0.2)) end
			end
		end
		if rng:NextNumber() < 0.75 then place("DgJunk", slots[D.Torches + 3] * CFrame.new(0, 0, 10.4), 0.75) end
		-- середина: стол или колонна
		local mid = C * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		local what = rng:NextNumber()
		if what < 0.5 or n == last then
			place("DgTable", mid)
			loot(mid * CFrame.new(1.2, 3.35, 0), if n == last then weighted(rng, D.Best) else nil)
			-- в самом большом подземелье на столе может лежать аптечка
			if n == last and #rooms >= D.Rooms[2] and rng:NextNumber() < D.Medkit.Big then loot(mid * CFrame.new(-2.4, 3.35, 0.2), "Medkit")
			elseif rng:NextNumber() < 0.6 then loot(mid * CFrame.new(-2.4, 3.35, 0.2)) end
			if n == last then
				-- у стола ещё и деталь саней: какая — решает PartsService
				local g = Instance.new("Part"); g.Name = "DeepPart"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
				g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
				g.CFrame = mid * CFrame.new(0, 0.6, 6.4) * CFrame.Angles(0, math.pi / 2, 0) -- вдоль стола, а не сквозь него
				g:SetAttribute("Compact", true)
				CollectionService:AddTag(g, "PartSpawn"); g.Parent = m
			end
		elseif what < 0.8 then place("DgPillar", mid) end
		local a = rng:NextNumber(0, 6.28)
		local count = rng:NextInteger(D.Floor[1], D.Floor[2])
		for k = 1, count do
			local q = a + k * 6.28 / count + rng:NextNumber(-0.4, 0.4)
			loot(C * CFrame.new(math.cos(q) * rng:NextNumber(6.2, 8.4), 0.1, math.sin(q) * rng:NextNumber(6.2, 8.4)))
		end
	end
	m:SetAttribute("DigAt", L); m:SetAttribute("DigRooms", table.concat(dug, ";")); m:SetAttribute("Rooms", #rooms)
end

return DungeonGen
