--!strict
-- Старт: лагерь экспедиции у начала дороги (свои постройки из Models.Base, не те, что у дороги; по ним разложены детали саней).
-- Лобби — отдельно, в LobbyCamp. Строится один раз, между забегами не меняется.
-- Места для деталей — метки KitSpot (PartsService): Long — сюда ляжет полоз, Inside — под крышей, пол в самой метке.
local CollectionService = game:GetService("CollectionService")
local Dress = require(script.Parent.Dress)
local Festive = require(script.Parent.Festive)

local StartCamp = {}

local WHITE = Color3.new(1, 1, 1)
local WARM = Color3.fromRGB(255, 190, 100)
local LEFT = CFrame.Angles(0, math.pi / 2, 0)   -- перёд модели смотрит в -X
local RIGHT = CFrame.Angles(0, -math.pi / 2, 0) -- перёд модели смотрит в +X
local BACK = CFrame.Angles(0, math.pi, 0)
local GROUND = -1 -- снег вокруг площадки старта ниже неё на столько (Relief: ровная земля у первой дороги)
local FIRS = {"FirMidA", "FirMidB", "FirMidC", "FirTallA", "FirTallB", "FirTallC", "FirGiantA", "FirYoungB", "BirchA", "BirchB"}

local function ghost(name: string, cf: CFrame, parent: Instance): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.one; p.CFrame = cf; p.Transparency = 1
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end
local function light(cf: CFrame, range: number, brightness: number, parent: Instance)
	local l = Instance.new("PointLight"); l.Color = WARM; l.Range = range; l.Brightness = brightness
	l.Parent = ghost("Light", cf, parent)
end
local function lamp(cf: CFrame, parent: Instance)
	local m = Dress.put("LampPost", cf, parent)
	local w = m and m:FindFirstChild("Window")
	if w then
		local l = Instance.new("PointLight"); l.Color = WARM; l.Range = 26; l.Brightness = 1.6; l.Parent = w
	end
end
-- поверхность снега; nil, если земли ещё нет
local function land(x: number, y: number, z: number): number?
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {workspace.Terrain}
	local hit = workspace:Raycast(Vector3.new(x, y + 60, z), Vector3.new(0, -120, 0), rp)
	return if hit then hit.Position.Y else nil
end
-- дерево, которое можно рубить (как у дороги, TrackGen)
local function tree(name: string, pos: Vector3, scale: number, yaw: number, parent: Instance)
	local H = Dress.H[name] * scale
	local m = Instance.new("Model"); m.Name = "Pine"
	local th, r = math.min(H * 0.6, 14) + 2, Dress.H[name] * 0.04 * scale
	local t = Instance.new("Part"); t.Name = "Trunk"; t.Shape = Enum.PartType.Cylinder; t.Size = Vector3.new(th, r * 2, r * 2)
	t.CFrame = CFrame.new(pos + Vector3.new(0, th / 2 - 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	t.Transparency = 1; t.CastShadow = false; t.Anchored = true; t.Parent = m
	Dress.put(name, CFrame.new(pos) * CFrame.Angles(0, yaw, 0), m, scale)
	m.WorldPivot = CFrame.new(pos)
	m:SetAttribute("H", H)
	CollectionService:AddTag(m, "ChopTree")
	m.Parent = parent
end

---------------------------------------------------------------- снег поверх плиты старта
function StartCamp.yard(cf: CFrame, slab: BasePart)
	local terrain = workspace.Terrain
	local top = slab.Position.Y + slab.Size.Y / 2
	local lo = Vector3.new(math.floor((cf.X - 72) / 4) * 4, math.floor((top - 14) / 4) * 4, math.floor((cf.Z - 40) / 4) * 4)
	local n = Vector3.new(36, 5, 44)
	local region = Region3.new(lo, lo + n * 4)
	local mats, occ = terrain:ReadVoxels(region, 4)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local skip: {Instance} = {slab}
	for _, x in {workspace:FindFirstChild("Sled"), workspace:FindFirstChild("StartCamp")} do table.insert(skip, x :: Instance) end
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	rp.FilterDescendantsInstances = skip
	local c = slab.Position
	for ix = 1, n.X do
		for iz = 1, n.Z do
			local x, z = lo.X + ix * 4 - 2, lo.Z + iz * 4 - 2
			-- скруглённый прямоугольник чуть меньше плиты; d — сколько до него снаружи
			local qx, qz = math.max(0, math.abs(x - c.X) - (slab.Size.X / 2 - 9)), math.max(0, math.abs(z - c.Z) - (slab.Size.Z / 2 - 9))
			local front = z < c.Z
			local d = math.sqrt(qx * qx + qz * qz) - 8 + math.noise(x / 17, z / 17, 3) * (if front then 1 else 5)
			local k = 1 - math.clamp(d / (if front then 22 else 15), 0, 1)
			if k <= 0 then continue end
			local hit = workspace:Raycast(Vector3.new(x, top + 0.5, z), Vector3.yAxis * -20, rp)
			if not hit then continue end
			k = k * k * (3 - 2 * k)
			local h = hit.Position.Y + (top - 0.05 - hit.Position.Y) * k
			for iy = 1, n.Y do
				local bottom = lo.Y + (iy - 1) * 4
				local o = math.clamp((h - bottom - 2) / 4, 0, 1) -- поверхность проходит через середины ячеек
				if o > occ[ix][iy][iz] then
					occ[ix][iy][iz] = o
					if mats[ix][iy][iz] == Enum.Material.Air then mats[ix][iy][iz] = Enum.Material.Snow end
				end
			end
		end
	end
	terrain:WriteVoxels(region, 4, mats, occ)
end

---------------------------------------------------------------- лагерь у начала дороги
-- cf — начало трассы на поверхности площадки, вперёд -Z. Площадка: X ±45, Z от -10 до 110
function StartCamp.camp(cf: CFrame, area: Instance)
	local camp = Instance.new("Folder"); camp.Name = "StartCamp"; camp.Parent = workspace
	local g = cf * CFrame.new(0, GROUND, 0)
	-- арку START со столбами убрали: начало дороги видно и так
	lamp(g * CFrame.new(-52, 0, 22), camp)
	lamp(g * CFrame.new(52, 0, 46) * BACK, camp)
	lamp(g * CFrame.new(-40, 0, 122), camp)

	local function spot(at: CFrame, long: boolean?, inside: boolean?)
		local p = ghost("KitSpot", at, camp)
		p:SetAttribute("Long", long); p:SetAttribute("Inside", inside)
		CollectionService:AddTag(p, "KitSpot")
	end
	local blocks: {{p: Vector3, r: number}} = {}
	-- постройка лагеря экспедиции (Models.Base). Войти можно: столкновения как у модели. L — вход, смотрит в -Z
	local function place(name: string, kind: string, at: CFrame): CFrame
		local L = g * at
		local m = Instance.new("Model"); m.Name = "Start_" .. kind
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local src = Dress.source(name)
		if src then
			local bcf, size = src:GetBoundingBox()
			local off = src:GetPivot():PointToObjectSpace(bcf.Position)
			Dress.place(name, L, m)
			table.insert(blocks, {p = (L * CFrame.new(off.X, 0, off.Z)).Position, r = math.max(size.X, size.Z) / 2 + 6})
		end
		m.Parent = camp
		return L
	end
	-- мелочь: вид без столкновений и невидимая коробка
	local function prop(name: string, at: CFrame, solid: number?)
		Dress.put(name, g * at, camp, 1, solid or 0.85)
		table.insert(blocks, {p = (g * at).Position, r = 8})
	end

	-- ангар за стартом, ворота к дороге: сани будто только что выкатили
	local hangar = place("SledHangar", "Hangar", CFrame.new(0, 0, 136))
	spot(hangar * CFrame.new(-5, 0.7, -1), false, true)
	spot(hangar * CFrame.new(6, 0.7, 2), false, true)
	spot(hangar * CFrame.new(0, 0.7, -6) * LEFT, true, true)
	light(hangar * CFrame.new(0, 9, 0), 34, 1.4, camp)

	local tent = place("ExpeditionTent", "Tent", CFrame.new(-70, 0, 34) * RIGHT)
	spot(tent * CFrame.new(0, 0.3, -3), false, true)
	light(tent * CFrame.new(0, 6, 0), 20, 1.2, camp)

	local radio = place("RadioShack", "Radio", CFrame.new(74, 0, 28) * LEFT)
	spot(radio * CFrame.new(-2.5, 0.9, -1.2), false, true)
	light(radio * CFrame.new(0, 5, 0), 16, 1.2, camp)

	local fuel = place("FuelDepot", "Fuel", CFrame.new(76, 0, 92) * LEFT)
	spot(fuel * CFrame.new(1, 0, -6.5))
	spot(fuel * CFrame.new(0, 0, -13) * LEFT, true)

	local shed = place("Woodshed", "Woodshed", CFrame.new(-74, 0, 98) * RIGHT)
	spot(shed * CFrame.new(0, 0, -11) * LEFT, true)

	local kennel = place("DogKennel", "Kennel", CFrame.new(-44, 0, 150) * CFrame.Angles(0, 0.5, 0))
	spot(kennel * CFrame.new(-9, 0, -5))
	place("Outhouse", "Outhouse", CFrame.new(46, 0, 152) * CFrame.Angles(0, -0.6, 0))

	-- костёр у стоянки: погреться, пока собирают сани
	local fire = g * CFrame.new(-34, 1, 74)
	if Dress.put("CampFire", fire, camp) then
		local e = ghost("Ember", fire * CFrame.new(0, 0.9, 0), camp)
		e.Size = Vector3.new(3, 0.6, 3)
		local f = Instance.new("Fire"); f.Size = 9; f.Heat = 12; f.Parent = e
		local l = Instance.new("PointLight"); l.Color = WARM; l.Range = 32; l.Brightness = 1.6; l.Parent = e
		CollectionService:AddTag(e, "Campfire")
		for _, off in {Vector3.new(0, 0, 9), Vector3.new(-9, 0, 0)} do
			Dress.put("CampBench", CFrame.lookAt((fire * CFrame.new(off)).Position, fire.Position), camp, 1, 0.85)
		end
		prop("Woodpile", CFrame.new(-44, 0.4, 84) * CFrame.Angles(0, 0.5, 0))
	end
	prop("Workbench", CFrame.new(36, 1, 86) * LEFT)
	prop("BarrelRust", CFrame.new(44, 0.6, 77))
	prop("CableSpool", CFrame.new(-47, 0.4, 58) * CFrame.Angles(0, 0.7, 0))
	prop("OldSled", CFrame.new(44, 0.5, 20) * CFrame.Angles(0, 1.1, 0))
	prop("SkisStuck", CFrame.new(-46, 0.4, 44))
	prop("SandBags", CFrame.new(-34, 0.6, -5) * CFrame.Angles(0, 0.15, 0))
	prop("SandBags", CFrame.new(35, 0.6, -5) * CFrame.Angles(0, -0.2, 0))

	-- в праздник: ёлка между палаткой и сараем, её видно со двора
	if Festive.tree(g * CFrame.new(-58, -0.3, 66) * RIGHT, camp, 18) then table.insert(blocks, {p = (g * CFrame.new(-58, 0, 66)).Position, r = 14}) end

	-- груз экспедиции, забор от ветра
	prop("SupplyPallet", CFrame.new(30, 0, 116) * CFrame.Angles(0, 0.3, 0))
	prop("SupplyPallet", CFrame.new(-30, 0, 118) * CFrame.Angles(0, -0.4, 0))
	prop("SupplyPallet", CFrame.new(58, 0, 58) * CFrame.Angles(0, 1.2, 0))
	spot(g * CFrame.new(34, 0, 110))
	for k = 0, 4 do prop("SnowFence", CFrame.new(-96, 0, 8 + k * 12.5) * RIGHT * CFrame.Angles(0, (k % 2) * 0.06, 0), 0.9) end
	for k = 0, 3 do prop("SnowFence", CFrame.new(100, 0, 50 + k * 12.5) * LEFT, 0.9) end
	-- чуть дальше, за первыми деревьями
	for _, s in {Vector3.new(-118, 0, 24), Vector3.new(-122, 0, 84), Vector3.new(124, 0, 50), Vector3.new(-40, 0, 176)} do spot(g * CFrame.new(s)) end
	for _, s in {Vector3.new(-112, 0, 118), Vector3.new(118, 0, 18), Vector3.new(96, 0, 148)} do spot(g * CFrame.new(s) * CFrame.Angles(0, s.X, 0), true) end
	for _, p in camp:GetChildren() do
		if p.Name == "KitSpot" and p:IsA("BasePart") then
			table.insert(blocks, {p = p.Position, r = if p:GetAttribute("Long") then 14 else 6})
		end
	end

	-- Двор. Сани стоят на ровной плите StartPlatform; саму плиту не видно, поверх неё лежит снег: он плавно
	-- сходит к земле вокруг и к дороге. Землю первого участка каждый забег строят заново, поэтому снег проверяем постоянно
	local slab = area:FindFirstChild("StartPlatform")
	if slab and slab:IsA("BasePart") then
		slab.Transparency = 1; slab.CastShadow = false
		task.spawn(function()
			while camp.Parent do
				task.wait(1.5)
				local top = cf.Position.Y
				local built, low = true, false
				for _, q in {Vector3.new(-34, 0, 6), Vector3.new(34, 0, 6), Vector3.new(-34, 0, 100), Vector3.new(34, 0, 100), Vector3.new(0, 0, 40)} do
					local w = cf * q
					local y = land(w.X, w.Y, w.Z)
					if not y then built = false elseif y < top - 0.45 then low = true end
				end
				if built and low then
					task.wait(0.5) -- соседние куски земли ещё дописываются
					StartCamp.yard(cf, slab)
				end
			end
		end)
	end

	-- лес ставим, когда вокруг старта готова земля (Relief первого участка); она каждый раз одинаковая
	task.spawn(function()
		local c = tent.Position
		while not land(c.X, c.Y, c.Z) do task.wait(0.5) end
		task.wait(1)
		local rng = Random.new(2812)
		local placed: {Vector3} = {}
		for _ = 1, 900 do
			if #placed >= 110 then break end
			local x, z = rng:NextNumber(-165, 165), rng:NextNumber(-2, 225)
			if math.abs(x) < 52 and z < 128 then continue end -- лес и между постройками, но не на площадке у дороги
			local w = g * Vector3.new(x, 0, z)
			local clear = true
			for _, b in blocks do if ((b.p - w) * Vector3.new(1, 0, 1)).Magnitude < b.r then clear = false break end end
			for _, q in placed do if ((q - w) * Vector3.new(1, 0, 1)).Magnitude < 9 then clear = false break end end
			local y = if clear then land(w.X, w.Y, w.Z) else nil
			if not y or math.abs(y - w.Y) > 14 then continue end
			local name = FIRS[rng:NextInteger(1, #FIRS)]
			tree(name, Vector3.new(w.X, y - 0.3, w.Z), rng:NextNumber(0.8, 1.2), rng:NextNumber(0, 6.28), camp)
			table.insert(placed, w)
			if #placed % 10 == 0 then task.wait() end
		end
	end)
end

return StartCamp
