--!strict
-- Места у дороги: TrackGen вызывает PlaceGen.build в конце постройки куска участка, когда известны все дороги.
-- Место стоит на ровной площадке за бортом, входом к дороге; деревья перед ним убраны, через борт ведёт снежный съезд.
-- Добыча: ящики (LootService), предметы по меткам PropSpawn (PropService), кристаллы CrystalNode (PropService),
-- лунка FishSpot и подзорная труба Lookout (PlaceService).
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local P = Config.Places

local PlaceGen = {}

export type Row = {p: Vector3, dist: number, w: number}
export type Road = {rows: {Row}, side: number?}
type Args = {
	rng: Random, roads: {Road}, folder: Folder, persist: Instance, decor: Instance, stops: Instance, terrain: {any}, stage: number, margin: number,
	crate: (Instance, CFrame, number, boolean) -> (),
}

local SNOW = Color3.fromRGB(245, 250, 255)
local FLAT = Vector3.new(1, 0, 1)
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = {workspace.Terrain}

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
type Ctx = { m: Model, look: Model, L: CFrame, rng: Random, crate: (CFrame) -> (), item: (string, CFrame, number?) -> (), part: (CFrame, number?, string?) -> () }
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
	c.part(CFrame.new(12, 0, -18.5), 0.4)
	local ember = c.look:FindFirstChild("Ember")
	if ember then
		local f = Instance.new("Fire"); f.Size = 2; f.Heat = 2; f.Parent = ember
		CollectionService:AddTag(ember, "Campfire") -- печь греет, как костёр
	end
	light(c.L * CFrame.new(-4, 4, 2), WARM, 26, 1.6, c.m)
	light(c.L * CFrame.new(4.2, 6, -11.5), WARM, 18, 1.4, c.m)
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
	c.item("Torch", CFrame.new(-4, 0, -13), 0.5)
end

function FILL.Fishing(c: Ctx)
	local spot = ghost("FishSpot", c.L * CFrame.new(0, 1, -3.4), c.m)
	CollectionService:AddTag(spot, "FishSpot")
	c.item(pick(c.rng, {"Firewood", "Food"}), CFrame.new(-1, 0.4, 5), 0.8)
	light(c.L * CFrame.new(0, 4, 4), WARM, 16, 1.2, c.m)
end

function FILL.Tower(c: Ctx)
	-- невидимая ферма вдоль лестницы: по ней персонаж лезет
	local t = Instance.new("TrussPart"); t.Name = "Climb"; t.Anchored = true; t.Transparency = 1; t.CastShadow = false
	t.Size = Vector3.new(2, 26, 2)
	t.CFrame = c.L * CFrame.new(0, 13, -9.4) * CFrame.Angles(math.atan2(3.2, 28.8), 0, 0)
	t.Parent = c.m
	local scope = ghost("Lookout", c.L * CFrame.new(-2.6, 30, 2.2), c.m)
	CollectionService:AddTag(scope, "Lookout")
	if c.rng:NextNumber() < 0.6 then c.crate(CFrame.new(3.6, 26.3, 3.4)) end
	c.item(pick(c.rng, {"Ammo", "Food", "Dynamite"}), CFrame.new(4, 26.3, -3.5))
	light(c.L * CFrame.new(0, 33.6, 0), WARM, 30, 1.8, c.m)
end

function FILL.Airdrop(c: Ctx)
	local b = part("Part", "AirdropCrate", Vector3.new(8, 5.5, 7), c.L * CFrame.new(0.3, 2.7, -0.3), c.m)
	b.Transparency = 1; b.CanCollide = false; b.CanQuery = false
	b:SetAttribute("NoLook", true) -- вид даёт модель места
	b:SetAttribute("Stage", c.m:GetAttribute("Stage"))
	b:SetAttribute("ScrapMin", P.AirdropScrap[1]); b:SetAttribute("ScrapMax", P.AirdropScrap[2])
	b:SetAttribute("Gifts", c.rng:NextInteger(P.AirdropGifts[1], P.AirdropGifts[2]))
	b:SetAttribute("Items", 2)
	CollectionService:AddTag(b, "LootCrate")
	smoke(c.L * CFrame.new(6.35, 2, -3.9), Color3.fromRGB(230, 70, 60), 7, 14, 0.5, c.m)
	light(c.L * CFrame.new(6.35, 2.6, -3.9), Color3.fromRGB(255, 90, 60), 24, 2, c.m)
end

function FILL.Plane(c: Ctx)
	c.part(CFrame.new(12, 0, -18.5))
	c.crate(CFrame.new(-9.5, 0, -6.5) * CFrame.Angles(0, 0.5, 0))
	c.crate(CFrame.new(9, 0, 7) * CFrame.Angles(0, -0.3, 0))
	c.item("Kit", CFrame.new(-6.2, 0, 3), 0.7)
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
	c.item("Kit", CFrame.new(-4.7, 7.45, 12.3), 0.5)
	c.item("Ammo", CFrame.new(-2.6, 7.45, 12.3))
	c.item(pick(c.rng, {"Torch", "Firewood", "Dynamite"}), CFrame.new(-7, 0.4, -2.5))
	light(c.L * CFrame.new(0, 8, 7), WARM, 22, 1.4, c.m)
	for _, x in {-5, 5} do light(c.L * CFrame.new(x, 12.4, -6.2), WARM, 22, 1.4, c.m) end
end

---------------------------------------------------------------- расстановка
function PlaceGen.build(a: Args)
	if not P.Enabled then return end
	local rng = a.rng
	local total = 0
	local kinds: {string} = {}
	for k, d in P.Types :: {[string]: any} do table.insert(kinds, k); total += d.Weight end
	table.sort(kinds) -- порядок не должен зависеть от хеша: трасса повторяется по зерну
	local last = ""
	local function pickKind(): string
		while true do
			local x = rng:NextNumber() * total
			for _, k in kinds do
				x -= (P.Types :: any)[k].Weight
				if x <= 0 then
					if k ~= last then return k end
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
	local deco: {{inst: Instance, p: Vector3, big: boolean}} = {}
	for _, d in a.decor:GetChildren() do
		local pos = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
		if pos then table.insert(deco, {inst = d, p = pos, big = d.Name == "CliffRock" or string.sub(d.Name, 1, 6) == "Pillar"}) end
	end
	local taken: {Vector3} = {}
	for _, s in a.stops:GetChildren() do
		local pad = s:FindFirstChild("Pad")
		if pad and pad:IsA("BasePart") then table.insert(taken, pad.Position) end
	end

	local function try(road: Road, at: number, kind: string, side: number): boolean
		local def = (P.Types :: any)[kind]
		local src = Dress.source(def.Model)
		if not src then return false end
		local rows = road.rows
		local k = 1
		while k < #rows - 1 and rows[k + 1].dist < at do k += 1 end
		local r0, r1 = rows[k], rows[k + 1]
		local pos = r0.p:Lerp(r1.p, math.clamp((at - r0.dist) / math.max(r1.dist - r0.dist, 0.01), 0, 1))
		local fwd = ((r1.p - r0.p) * FLAT).Unit
		local away = fwd:Cross(Vector3.yAxis).Unit * side
		local w = math.max(r0.w, r1.w)
		local bcf, size = src:GetBoundingBox()
		local off = src:GetPivot():PointToObjectSpace(bcf.Position)
		local hx, hz = size.X / 2 + 6, size.Z / 2 + 6
		local lateral = math.max(w / 2 + 8 + 14 + hz - off.Z, rng:NextNumber(def.Side[1], def.Side[2]))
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
		-- снег под местом: должен быть везде и почти ровный
		local lo, hi, sum = math.huge, -math.huge, 0
		for ix = -1, 1 do
			for iz = -1, 1 do
				local q = (padCF * CFrame.new(ix * hx, 0, iz * hz)).Position
				local hit = workspace:Raycast(q + Vector3.new(0, 40, 0), Vector3.new(0, -90, 0), ray)
				if not hit then return false end
				lo = math.min(lo, hit.Position.Y); hi = math.max(hi, hit.Position.Y); sum += hit.Position.Y
			end
		end
		if hi - lo > P.MaxSlope then return false end
		local y = sum / 9
		local L = flatL + Vector3.new(0, y - o.Y, 0)
		padCF += Vector3.new(0, y - o.Y, 0)

		local m = Instance.new("Model"); m.Name = "Place_" .. kind
		m:SetAttribute("Stage", a.stage); m:SetAttribute("Kind", kind)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		part("Part", "Pad", Vector3.new(hx * 2, 9, hz * 2), padCF * CFrame.new(0, -4.5, 0), m)
		-- вокруг площадки снег чуть ниже, над ней снег срезан (TrackGen.carveTerrain)
		local tcf, tsize = padCF * CFrame.new(0, -6.2, 0), Vector3.new(hx * 2 + 16, 10, hz * 2 + 16)
		workspace.Terrain:FillBlock(tcf, tsize, Enum.Material.Snow)
		table.insert(a.terrain, {cf = tcf, size = tsize, hole = {cf = padCF * CFrame.new(0, 7, 0), size = Vector3.new(hx * 2 + 1, 24, hz * 2 + 1)}})
		for _, d in deco do
			if d.inst.Parent then
				local mg = if d.big then 26 else 9
				local a1, a2 = padCF:PointToObjectSpace(d.p), L:PointToObjectSpace(d.p)
				if (math.abs(a1.X) < hx + mg and math.abs(a1.Z) < hz + mg)
					or (math.abs(a2.X) < 14 + mg and a2.Z < 0 and a2.Z > -lateral) then
					d.inst:Destroy()
				end
			end
		end
		-- съезд с борта наружу (верх борта на 4 выше дороги, снег на 3 ниже)
		local rp = pos + away * (w / 2 + 8 + 7) + Vector3.new(0, 0.4, 0)
		part("WedgePart", "Step", Vector3.new(14, 7.2, 14), CFrame.lookAt(rp, rp + away), m)

		local look = Dress.place(def.Model, L, m)
		if not look then m:Destroy() return false end
		local ctx: Ctx = {
			m = m, look = look, L = L, rng = rng,
			crate = function(cf: CFrame) a.crate(m, L * cf, a.stage, true) end,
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
		PlaceGen.mark(def.Title, def.Icon, L.Position + Vector3.new(0, size.Y + 6, 0), at, a.persist)
		if def.Wolves and rng:NextNumber() < def.Wolves then
			local wm = ghost("WolfTrigger", CFrame.lookAt(pos, pos + fwd) + Vector3.new(0, 3, 0), m)
			CollectionService:AddTag(wm, "WolfTrigger")
		end
		m.Parent = a.folder
		table.insert(taken, padCF.Position)
		last = kind
		return true
	end

	local count = 0
	for _, road in a.roads do
		local rows = road.rows
		if #rows < 2 then continue end
		local at = rows[1].dist + rng:NextNumber(P.First[1], P.First[2])
		local stopAt = rows[#rows].dist - a.margin
		while at < stopAt do
			local side = road.side or (if rng:NextNumber() < 0.5 then -1 else 1)
			local kind = pickKind()
			if try(road, at, kind, side) or (not road.side and try(road, at, kind, -side)) then
				count += 1
				at += rng:NextNumber(P.Gap[1], P.Gap[2])
			else
				at += 50
			end
			task.wait()
		end
	end
	a.folder:SetAttribute("Places", count)
end

return PlaceGen
