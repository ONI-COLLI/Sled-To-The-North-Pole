--!strict
-- Места у дороги: TrackGen вызывает PlaceGen.build в конце постройки куска участка, когда известны все дороги.
-- Место стоит прямо на рельефе, входом к дороге: земля ровная только под постройкой и плавно уходит в склон (a.relief.flats).
-- Где ровного места нет (стены каньона, крутой склон), оно врезается в склон у самой дороги, с подходом.
-- Землю строит Relief, поэтому сами места TrackGen ставит в мир после неё:
-- build возвращает их список.
-- Добыча: ящики (LootService), предметы по меткам PropSpawn (PropService), кристаллы CrystalNode (PropService),
-- лунка FishSpot и подзорная труба Lookout (PlaceService).
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local Clutter = require(script.Parent.Clutter)
local Relief = require(script.Parent.Relief)
local DungeonGen = require(script.Parent.DungeonGen)
local P = Config.Places

local PlaceGen = {}

export type Row = Relief.Row
export type Road = Relief.Road
type Args = {
	rng: Random, roads: {Road}, folder: Folder, persist: Instance, stops: Instance, relief: any, stage: number, margin: number,
	crate: (Instance, CFrame, number, boolean) -> (),
	blocks: {{number}}?, -- куски с обязательными задачами (TaskGen)
	block: {number}?, -- кусок дороги с большим местом (LandmarkGen): от и до, метры
	yards: {Clutter.Yard}, -- дворы: Clutter обставит их, когда готова земля
	show: string?, -- заказ админки: только эти места по очереди, через запятую
	biome: string?, -- местность: у каждой есть своя постройка (Types.<вид>.Biome), она встаёт первой
}

local SNOW = Color3.fromRGB(245, 250, 255)
local FLAT = Vector3.new(1, 0, 1)

local function part(cls: string, name: string, size: Vector3, cf: CFrame, parent: Instance): BasePart
	local p = Instance.new(cls) :: BasePart
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = SNOW; p.Material = Enum.Material.Snow
	p.Parent = parent
	return p
end
local function ghost(name: string, cf: CFrame, parent: Instance): BasePart
	local p = part("Part", name, Vector3.one, cf, parent)
	p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	return p
end
local function light(cf: CFrame, color: Color3, range: number, brightness: number, parent: Instance)
	local l = Instance.new("PointLight"); l.Color = color; l.Range = range; l.Brightness = brightness
	l.Parent = ghost("Light", cf, parent)
end
local function smoke(cf: CFrame, color: Color3, size: number, rise: number, opacity: number, parent: Instance)
	local s = Instance.new("Smoke"); s.Color = color; s.Size = size; s.RiseVelocity = rise; s.Opacity = opacity
	s.Parent = ghost("Smoke", cf, parent)
end

-- метка с названием над местом: её включает подзорная труба с вышки. Лежит в постоянно загруженной модели
function PlaceGen.mark(title: string, icon: string, pos: Vector3, dist: number, parent: Instance)
	local g = ghost("PlaceMark", CFrame.new(pos), parent)
	g:SetAttribute("Title", icon .. " " .. title)
	g:SetAttribute("Dist", dist)
	CollectionService:AddTag(g, "PlaceMark")
end

---------------------------------------------------------------- добыча и свет по видам мест
-- L — начало координат модели (вход смотрит в -Z), m — модель места, look — вставленная модель
type Ctx = { m: Model, look: Model, L: CFrame, rng: Random, crate: (CFrame) -> BasePart, item: (string, CFrame, number?) -> (), part: (CFrame, number?, string?) -> (), rooms: {DungeonGen.Cell}?, biome: string? }
local WARM = Color3.fromRGB(255, 190, 100)
local CYAN = Color3.fromRGB(110, 215, 255)
local SIDEWAYS = CFrame.Angles(0, math.pi / 2, 0)

local function pick(rng: Random, list: {string}): string return list[rng:NextInteger(1, #list)] end

local FILL: {[string]: (Ctx) -> ()} = {}

function FILL.Hut(c: Ctx)
	c.crate(CFrame.new(-7.6, 0.5, -4.6))
	local gun = c.rng:NextNumber() < 0.6
	if gun then
		c.item(if c.rng:NextNumber() < 0.5 then "Shotgun" else "Pistol", CFrame.new(-0.6, 5.35, 7.7) * SIDEWAYS)
	else
		c.item(pick(c.rng, {"Axe", "Pickaxe"}), CFrame.new(-0.6, 5.35, 7.6) * SIDEWAYS)
	end
	c.item(if gun then "Ammo" else "Food", CFrame.new(-0.7, 3.35, 5.1))
	c.item("Firewood", CFrame.new(-5, 0, -13), 0.8)
	c.part(CFrame.new(12, 0, -18.5), 0.7)
	local ember = c.look:FindFirstChild("Ember")
	if ember then
		local f = Instance.new("Fire"); f.Size = 2; f.Heat = 2; f.Parent = ember
		CollectionService:AddTag(ember, "Campfire") -- печь греет, как костёр
	end
	light(c.L * CFrame.new(-4, 4, 2), WARM, 26, 1.6, c.m)
	light(c.L * CFrame.new(4.2, 6, -11.5), WARM, 18, 0.8, c.m)
	smoke(c.L * CFrame.new(-6.6, 19.4, 4.6), Color3.fromRGB(200, 205, 212), 5, 8, 0.3, c.m)
end

local CLUSTERS = {{5.6, 4.5, 1.2}, {-5.8, 2, 1}, {-0.6, 9.2, 1.5}, {6.8, -5, 0.8}, {-6.9, -7.5, 0.7}}
function FILL.Cave(c: Ctx)
	local old = c.look:FindFirstChild("Crystal")
	if old then old:Destroy() end
	for i, v in CLUSTERS do
		if i <= 3 or c.rng:NextNumber() < 0.7 then
			local k = Dress.put("IceCrystal", c.L * CFrame.new(v[1], 0.1, v[2]) * CFrame.Angles(0, c.rng:NextNumber(0, 6.28), 0), c.m, v[3] * 1.9)
			if k then
				k.Name = "CrystalNode"
				k:SetAttribute("HP", P.CrystalHits)
				CollectionService:AddTag(k, "CrystalNode")
				local l = Instance.new("PointLight"); l.Color = CYAN; l.Range = 11; l.Brightness = 0.6; l.Parent = k:FindFirstChild("Crystal")
			end
		end
	end
	if c.rng:NextNumber() < 0.5 then c.crate(CFrame.new(-1.8, 0.28, 4.5) * CFrame.Angles(0, 0.4, 0)) end
	c.item("Pickaxe", CFrame.new(-4, 0, -13)) -- кристаллы бьют киркой
	c.part(CFrame.new(10, 0, -22), 0.5)
end

function FILL.Fishing(c: Ctx)
	local spot = ghost("FishSpot", c.L * CFrame.new(0, 1, -3.4), c.m)
	CollectionService:AddTag(spot, "FishSpot")
	c.item(pick(c.rng, {"Firewood", "Food"}), CFrame.new(-1, 0.4, 5), 0.8)
	light(c.L * CFrame.new(0, 4, 4), WARM, 16, 1.2, c.m)
	c.part(CFrame.new(12, 0, -14), 0.7)
end

function FILL.Tower(c: Ctx)
	-- невидимая ферма вдоль лестницы: по ней персонаж лезет
	local t = Instance.new("TrussPart"); t.Name = "Climb"; t.Anchored = true; t.Transparency = 1; t.CastShadow = false
	t.Size = Vector3.new(2, 26, 2)
	t.CFrame = c.L * CFrame.new(0, 13, -9.4) * CFrame.Angles(math.atan2(3.2, 28.8), 0, 0)
	t.Parent = c.m
	local scope = ghost("Lookout", c.L * CFrame.new(-2.6, 30, 2.2), c.m)
	CollectionService:AddTag(scope, "Lookout")
	c.crate(CFrame.new(3.6, 26.3, 3.4))
	c.item(pick(c.rng, {"Ammo", "Food", "Dynamite"}), CFrame.new(4, 26.3, -3.5))
	light(c.L * CFrame.new(0, 33.6, 0), WARM, 30, 1.8, c.m)
	c.part(CFrame.new(11, 0, -13), 0.5)
end

function FILL.Airdrop(c: Ctx)
	local b = part("Part", "AirdropCrate", Vector3.new(8, 5.5, 7), c.L * CFrame.new(0.3, 2.7, -0.3), c.m)
	b.Transparency = 1; b.CanCollide = false; b.CanQuery = false
	b:SetAttribute("NoLook", true) -- вид даёт модель места
	b:SetAttribute("Stage", c.m:GetAttribute("Stage"))
	b:SetAttribute("ScrapMin", P.AirdropScrap[1]); b:SetAttribute("ScrapMax", P.AirdropScrap[2])
	c.part(CFrame.new(10, 0, -19), 0.6)
	b:SetAttribute("Items", 2)
	CollectionService:AddTag(b, "LootCrate")
	smoke(c.L * CFrame.new(6.35, 2, -3.9), Color3.fromRGB(230, 70, 60), 7, 14, 0.5, c.m)
	light(c.L * CFrame.new(6.35, 2.6, -3.9), Color3.fromRGB(255, 90, 60), 24, 2, c.m)
end

function FILL.Plane(c: Ctx)
	c.part(CFrame.new(12, 0, -18.5))
	c.crate(CFrame.new(-9.5, 0, -6.5) * CFrame.Angles(0, 0.5, 0))
	c.crate(CFrame.new(9, 0, 7) * CFrame.Angles(0, -0.3, 0))
	c.item("Shovel", CFrame.new(-6.2, 0, 3), 0.7)
	c.item("Dynamite", CFrame.new(-6, 0, 6), 0.7)
	c.item("Pistol", CFrame.new(-7, 0, 0.6), 0.3)
	c.item("FuelCan", CFrame.new(-8, 0, 4.5), 0.6)
	smoke(c.L * CFrame.new(0, 6.5, -11), Color3.fromRGB(60, 62, 68), 6, 10, 0.35, c.m)
end

function FILL.Gas(c: Ctx)
	c.part(CFrame.new(12, 0, -19.5), 1, "Propeller")
	c.item("FuelCan", CFrame.new(-7, 0.4, -5))
	c.item("FuelCan", CFrame.new(7, 0.4, -5), 0.6)
	c.crate(CFrame.new(6.2, 0.4, 11))
	c.item("Food", CFrame.new(3.4, 4.05, 7.9))
	c.item("Shovel", CFrame.new(-4.7, 7.45, 12.3), 0.5)
	c.item("Ammo", CFrame.new(-2.6, 7.45, 12.3))
	c.item(pick(c.rng, {"Torch", "Firewood", "Dynamite"}), CFrame.new(-7, 0.4, -2.5))
	light(c.L * CFrame.new(0, 8, 7), WARM, 22, 0.7, c.m)
	for _, x in {-5, 5} do light(c.L * CFrame.new(x, 12.4, -6.2), WARM, 22, 0.6, c.m) end
end

-- своя постройка местности
for kind, fill in require(script.Parent.WonderGen)({ ghost = ghost, light = light, smoke = smoke }) do FILL[kind] = fill end
-- места с загадками
for kind, fill in require(script.Parent.PuzzleGen)({ ghost = ghost, light = light }) do FILL[kind] = fill end

-- подземелье: комнаты под землёй, проём для них вырезает PlaceGen.dig после постройки рельефа
function FILL.Dungeon(c: Ctx) DungeonGen.fill(c, c.rooms :: any, c.biome) end
PlaceGen.dig = DungeonGen.dig
PlaceGen.FILL = FILL -- этими же домами TaskGen обставляет поляны у преград

---------------------------------------------------------------- расстановка
function PlaceGen.build(a: Args): {Model}
	local made: {Model} = {}
	if not P.Enabled then return made end
	local rng = a.rng
	local total = 0
	local kinds: {string} = {}
	local own: string? = nil -- постройка этой местности: нужна на участке обязательно и один раз
	for k, d in P.Types :: {[string]: any} do
		if d.Biome then
			if d.Biome == a.biome then own = k end
		else table.insert(kinds, k); total += d.Weight end
	end
	table.sort(kinds) -- порядок не должен зависеть от хеша: трасса повторяется по зерну
	local last: {string} = {} -- три последних вида: места не повторяются подряд
	-- проверка из Studio: workspace.DebugPlaces = "Runes,Bunker" — только эти места по очереди
	local forced = a.show or if game:GetService("RunService"):IsStudio() then workspace:GetAttribute("DebugPlaces") :: string? else nil
	local queue = if forced then string.split(forced, ",") else {}
	local turn, misses = 0, 0
	local function pickKind(): string
		if #queue > 0 then return queue[turn % #queue + 1] end
		if own and misses % 3 ~= 2 then return own end -- не встаёт здесь — иногда уступает обычному месту
		while true do
			local x = rng:NextNumber() * total
			for _, k in kinds do
				x -= (P.Types :: any)[k].Weight
				if x <= 0 then
					if not table.find(last, k) then return k end
					break
				end
			end
		end
	end

	-- точки всех дорог через ~30 studs: место не должно задеть ни одну
	local near: {{p: Vector3, half: number}} = {}
	for _, road in a.roads do
		for i = 2, #road.rows do
			local r0, r1 = road.rows[i - 1], road.rows[i]
			local n = math.max(1, math.ceil((r1.dist - r0.dist) / 30))
			for k = 0, n do table.insert(near, {p = r0.p:Lerp(r1.p, k / n), half = math.max(r0.w, r1.w) / 2 + 8}) end
		end
	end
	local taken: {Vector3} = {}
	for _, s in a.stops:GetChildren() do
		local pad = s:FindFirstChild("Pad")
		if pad and pad:IsA("BasePart") then table.insert(taken, pad.Position) end
	end

	-- far — место в низине или на террасе (P.Far)
	local function try(road: Road, at: number, kind: string, side: number, cut: boolean, far: boolean?): boolean
		if a.block and at > a.block[1] - 90 and at < a.block[2] + 90 then return false end
		for _, b in a.blocks or {} do if at > b[1] - 160 and at < b[2] + 60 then return false end end
		local def = (P.Types :: any)[kind]
		local src = Dress.source(def.Model)
		if not src then return false end
		local rows = road.rows
		local k = 1
		while k < #rows - 1 and rows[k + 1].dist < at do k += 1 end
		local r0, r1 = rows[k], rows[k + 1]
		-- у карниза и каменного прохода постройка срезала бы скалу: вышел бы объезд
		for _, r in rows do if (r :: any).cliff and math.abs(r.dist - at) < 75 then return false end end
		local pos = r0.p:Lerp(r1.p, math.clamp((at - r0.dist) / math.max(r1.dist - r0.dist, 0.01), 0, 1))
		local fwd = ((r1.p - r0.p) * FLAT).Unit
		local away = fwd:Cross(Vector3.yAxis).Unit * side
		local w = math.max(r0.w, r1.w)
		local bcf, size = src:GetBoundingBox()
		local off = src:GetPivot():PointToObjectSpace(bcf.Position)
		local hx, hz = size.X / 2 + 2, size.Z / 2 + 2
		if def.Pad then hx, hz, off = def.Pad[1], def.Pad[2], Vector3.new(0, off.Y, 0) end
		local nearest = w / 2 + 8 + 14 + hz - off.Z
		if cut then nearest += rng:NextNumber(0, 25) end
		local span = if far then P.Far.Side else def.Side
		local lateral = if cut then nearest else math.max(nearest, rng:NextNumber(span[1], span[2]))
		if lateral + off.Z + hz > P.MaxSide then return false end
		local o = pos + away * lateral
		local flatL = CFrame.lookAt(o, o - away)
		local padCF = flatL * CFrame.new(off.X, 0, off.Z)
		for _, t in taken do
			if ((t - padCF.Position) * FLAT).Magnitude < 60 + math.max(hx, hz) then return false end
		end
		for _, q in near do
			local lp = padCF:PointToObjectSpace(q.p)
			local dx, dz = math.max(math.abs(lp.X) - hx, 0), math.max(math.abs(lp.Z) - hz, 0)
			if dx * dx + dz * dz < (q.half + 8) ^ 2 then return false end
		end
		local low = pos.Y - 3
		local sum, hmin, hmax = 0, math.huge, -math.huge
		for _, q in {Vector3.zero, Vector3.new(-hx, 0, -hz), Vector3.new(hx, 0, -hz), Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz)} do
			local v = padCF * q
			local h = a.relief.rough(v.X, v.Z)
			if not h then return false end
			sum += h; hmin = math.min(hmin, h); hmax = math.max(hmax, h)
		end
		local y
		if cut then
			-- врезаем в склон, но не в отвесную стену и не над обрывом
			if hmax - low > P.MaxCut or low - hmin > P.MaxFill then return false end
			y = math.clamp(sum / 5, low - 2, low + P.MaxRise) + Relief.SKIN
		else
			-- на своём рельефе: почти ровно, и от дороги можно дойти и доехать
			local lim = if far then P.Far else P
			if hmax - hmin > lim.Uneven or hmin < low - lim.Below or hmax > low + lim.Above then return false end
			if far and math.abs((hmin + hmax) / 2 - low) < P.Far.Off then return false end
			local last: number? = nil
			for d = w / 2 + 14, lateral + off.Z - hz, 12 do
				local v = pos + away * d
				local h = a.relief.rough(v.X, v.Z)
				if not h or (last and math.abs(h - last) > 12 * lim.PathSlope) then return false end
				last = h
			end
			y = (hmin + hmax) / 2 + Relief.SKIN
		end
		if def.Deep then y = math.round((y - DungeonGen.CUT) / 4) * 4 + DungeonGen.CUT end -- над комнатами остаётся ровно один слой вокселей
		local L = flatL + Vector3.new(0, y - o.Y, 0)
		padCF += Vector3.new(0, y - o.Y, 0)

		-- комнатам под землёй нужна крыша из земли, без дороги и чужих площадок над ними
		local rooms: {DungeonGen.Cell}? = nil
		local bury = {} -- над этими комнатами склон ниже крыши: подсыпаем
		if def.Deep then
			rooms = DungeonGen.plan(rng, function(at: Vector3): boolean
				local half = DungeonGen.Half
				local o = L * CFrame.new(at)
				for _, q in {Vector3.zero, Vector3.new(-half, 0, -half), Vector3.new(half, 0, -half), Vector3.new(-half, 0, half), Vector3.new(half, 0, half)} do
					local v = o * q
					local h = a.relief.rough(v.X, v.Z)
					if not h or h < y - DungeonGen.Bury then return false end
					if h < y - Relief.SKIN - 0.3 then bury[at] = true end
				end
				for _, t in taken do
					if ((t - o.Position) * FLAT).Magnitude < half + 45 then return false end
				end
				for _, q in near do
					local lp = o:PointToObjectSpace(q.p)
					local dx, dz = math.max(math.abs(lp.X) - half, 0), math.max(math.abs(lp.Z) - half, 0)
					if dx * dx + dz * dz < (q.half + 14) ^ 2 then return false end
				end
				return true
			end)
			if not rooms then return false end
			for _, r in rooms do
				local at = DungeonGen.center(r)
				local o = L * CFrame.new(at.X, 0, at.Z)
				table.insert(taken, o.Position)
				if bury[at] then table.insert(a.relief.flats, {cf = o, hx = 19, hz = 19, y = y - Relief.SKIN, margin = 26}) end
			end
		end

		local m = Instance.new("Model"); m.Name = "Place_" .. kind
		m:SetAttribute("Stage", a.stage); m:SetAttribute("Kind", kind)
		m:SetAttribute("Dist", math.floor(at)); m:SetAttribute("Fork", road.side) -- где стоит: листок с кодом бункера кладут до него (PuzzleService)
		CollectionService:AddTag(m, "RoadPlace")
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local pad = part("Part", "Pad", Vector3.new(hx * 2, 1, hz * 2), padCF * CFrame.new(0, -0.5, 0), m) -- только отметка места
		pad.Transparency = 1; pad.CanCollide = false; pad.CanQuery = false; pad.CanTouch = false; pad.CastShadow = false
		local ground = y - Relief.SKIN
		-- подход от дороги к врезанному месту
		local from, to = w / 2 + 4, lateral + off.Z - hz
		if cut and to > from then
			local mid = pos + away * ((from + to) / 2)
			table.insert(a.relief.flats, {cf = CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(mid.X, y, mid.Z) - away), hx = 13, hz = (to - from) / 2, y = low, y2 = ground, margin = 26})
		end
		table.insert(a.relief.flats, {cf = padCF, hx = hx, hz = hz, y = ground, margin = if cut then 32 else 24})

		local look = Dress.place(def.Model, L, m)
		if not look then m:Destroy() return false end
		local ctx: Ctx = {
			m = m, look = look, L = L, rng = rng, rooms = rooms, biome = a.biome,
			crate = function(cf: CFrame): BasePart return (a.crate :: any)(m, L * cf, a.stage, true) end,
			item = function(id: string, cf: CFrame, chance: number?)
				if rng:NextNumber() > (chance or 1) then return end
				local g = ghost("PropSpawn", L * cf, m)
				g:SetAttribute("ItemId", id)
				CollectionService:AddTag(g, "PropSpawn")
			end,
			-- деталь саней (какая — решает PartsService); длинные лежат вдоль дороги
			part = function(cf: CFrame, chance: number?, prefer: string?)
				if rng:NextNumber() > (chance or 1) then return end
				local g = ghost("PartSpawn", L * cf * SIDEWAYS, m)
				g:SetAttribute("Prefer", prefer)
				CollectionService:AddTag(g, "PartSpawn")
			end,
		}
		FILL[kind](ctx)
		-- страница дневника: у загадок место своё, у остальных — у входа
		if not m:FindFirstChild("JournalSpot") and rng:NextNumber() < Config.Journal.Chance then
			CollectionService:AddTag(ghost("JournalSpot", L * CFrame.new(rng:NextNumber(-4, 4), 0, off.Z - hz + 1), m), "JournalSpot")
		end
		table.insert(a.yards, Clutter.yard(m, kind, L, padCF, hx, hz))
		PlaceGen.mark(def.Title, def.Icon, L.Position + Vector3.new(0, size.Y + 6, 0), at, a.persist)
		if def.Wolves and rng:NextNumber() < def.Wolves then
			local wm = ghost("WolfTrigger", CFrame.lookAt(pos, pos + fwd) + Vector3.new(0, 3, 0), m)
			CollectionService:AddTag(wm, "WolfTrigger")
		end
		table.insert(made, m)
		table.insert(taken, padCF.Position)
		table.insert(last, 1, kind); last[4] = nil
		return true
	end

	local count = 0
	for _, road in a.roads do
		local rows = road.rows
		if #rows < 2 then continue end
		local gap = if a.show then {270, 330} else P.Gap -- для показа места стоят чаще
		local at = rows[1].dist + rng:NextNumber(P.First[1], P.First[2])
		local stopAt = rows[#rows].dist - a.margin
		while at < stopAt do
			local side = road.side or (if rng:NextNumber() < 0.5 then -1 else 1)
			local kind = pickKind()
			local ok = false
			for k = 1, 7 do
				-- сначала ищем место подальше на рельефе, потом врезаемся в склон у дороги
				local s = if not road.side and k % 2 == 0 then -side else side
				if try(road, at, kind, s, k > 5) then ok = true break end
			end
			if ok then
				count += 1; turn += 1; misses = 0
				if kind == own then own = nil end
				at += rng:NextNumber(gap[1], gap[2])
			else
				at += 50; misses += 1
			end
			task.wait()
		end
	end
	-- низины и террасы: их видно с дороги, но до постройки надо съехать вниз или подняться
	local function weighted(list: {[string]: number}): string
		local names, sum = {}, 0
		for k, w in list do table.insert(names, k); sum += w end
		table.sort(names)
		local x = rng:NextNumber() * sum
		for _, k in names do x -= list[k]; if x <= 0 then return k end end
		return names[1]
	end
	local want, farCount = if a.show then 0 else rng:NextInteger(P.Far.Count[1], P.Far.Count[2]), 0
	for _, road in a.roads do
		local rows = road.rows
		if #rows < 2 or farCount >= want then continue end
		local at, stopAt = rows[1].dist + P.First[1], rows[#rows].dist - a.margin
		local k = 1
		while at < stopAt and farCount < want do
			while k < #rows - 1 and rows[k + 1].dist < at do k += 1 end
			local r0, r1 = rows[k], rows[k + 1]
			local pos = r0.p:Lerp(r1.p, math.clamp((at - r0.dist) / math.max(r1.dist - r0.dist, 0.01), 0, 1))
			local right = ((r1.p - r0.p) * FLAT).Unit:Cross(Vector3.yAxis)
			local done = false
			for _, side in if rng:NextNumber() < 0.5 then {1, -1} else {-1, 1} do
				if road.side and side ~= road.side then continue end
				local v = pos + right * side * 200
				local h = a.relief.rough(v.X, v.Z)
				if not h or math.abs(h - pos.Y) < P.Far.Off then continue end
				local kind = weighted(if h < pos.Y then P.Far.Low else P.Far.High)
				for _ = 1, 4 do
					if try(road, at, kind, side, false, true) then done = true break end
				end
				if done then break end
			end
			if done then count += 1; farCount += 1; at += P.Far.Gap else at += 45 end
			task.wait()
		end
	end
	a.folder:SetAttribute("FarPlaces", farCount)
	a.folder:SetAttribute("PlaceCount", count)
	return made
end

return PlaceGen
