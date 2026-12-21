--!strict
-- Старт: лагерь экспедиции у начала дороги (свои постройки из Models.Base, не те, что у дороги; по ним разложены детали саней) и отдельное лобби,
-- где ждут забег и выбирают класс и вид саней. Строится один раз, между забегами не меняется.
-- Места для деталей — метки KitSpot (PartsService): Long — сюда ляжет полоз, Inside — под крышей, пол в самой метке.
local CollectionService = game:GetService("CollectionService")
local Dress = require(script.Parent.Dress)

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

---------------------------------------------------------------- лагерь у начала дороги
-- cf — начало трассы на поверхности площадки, вперёд -Z. Площадка: X ±45, Z от -10 до 110
function StartCamp.camp(cf: CFrame, area: Instance)
	local camp = Instance.new("Folder"); camp.Name = "StartCamp"; camp.Parent = workspace
	local g = cf * CFrame.new(0, GROUND, 0)
	local arch = Dress.put("StartArch", cf * CFrame.new(0, 0, 6), area, 2.9)
	local board = arch and arch:FindFirstChild("Board")
	if board and board:IsA("BasePart") then
		Dress.text(board, "START", WHITE, Enum.NormalId.Front)
		Dress.text(board, "START", WHITE, Enum.NormalId.Back)
	end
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

---------------------------------------------------------------- лобби
-- cf — центр поляны на снегу, ворота к саням в -Z. Возвращает точку появления и зону ворот
function StartCamp.lobby(cf: CFrame): (CFrame, CFrame, Vector3)
	local lobby = Instance.new("Model"); lobby.Name = "Lobby"
	lobby.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- поляна в кольце снежных холмов: 80 столбиков по 4 studs
	local N, R = 80, 84
	local c = cf.Position
	local lo = Vector3.new(math.floor(c.X / 4) * 4 - N * 2, math.floor(c.Y / 4) * 4 - 16, math.floor(c.Z / 4) * 4 - N * 2)
	local H = 20
	local mats, occ = table.create(N), table.create(N)
	for i = 1, N do
		mats[i], occ[i] = table.create(H), table.create(H)
		for y = 1, H do mats[i][y] = table.create(N, Enum.Material.Air); occ[i][y] = table.create(N, 0) end
		for k = 1, N do
			local x, z = lo.X + i * 4 - 2, lo.Z + k * 4 - 2
			local d = math.sqrt((x - c.X) ^ 2 + (z - c.Z) ^ 2)
			if d > N * 2 - 2 then continue end
			local t = math.clamp((d - R) / 44, 0, 1)
			local h = c.Y - 2 + t * t * (3 - 2 * t) * (34 + 16 * math.noise(x / 40, z / 40, 3.3))
			for y = 1, H do
				local f = (h - (lo.Y + (y - 1) * 4)) / 4
				if f <= 0 then break end
				mats[i][y][k] = Enum.Material.Snow; occ[i][y][k] = math.min(f, 1)
			end
		end
	end
	workspace.Terrain:WriteVoxels(Region3.new(lo, lo + Vector3.new(N * 4, H * 4, N * 4)), 4, mats :: any, occ :: any)

	local gate = cf * CFrame.new(0, 0, -66)
	local arch = Dress.put("StartArch", gate, lobby, 1.5)
	local board = arch and arch:FindFirstChild("Board")
	if board and board:IsA("BasePart") then
		Dress.text(board, "TO THE SLED", WHITE, Enum.NormalId.Front)
		Dress.text(board, "TO THE SLED", WHITE, Enum.NormalId.Back)
	end
	-- светящаяся завеса в проёме: пройти сквозь неё
	local veil = ghost("Veil", gate * CFrame.new(0, 8, 0), lobby)
	veil.Size = Vector3.new(32, 16, 0.4); veil.Transparency = 0.55; veil.Material = Enum.Material.Neon; veil.Color = Color3.fromRGB(150, 220, 255)
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 40; pe.Lifetime = NumberRange.new(1, 2); pe.Speed = NumberRange.new(1, 4); pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new(0.5); pe.Transparency = NumberSequence.new(0.2, 1); pe.LightEmission = 0.6; pe.Parent = veil
	light(gate * CFrame.new(0, 10, 4), 40, 1.6, lobby)

	Dress.put("ChristmasTree", cf * CFrame.new(0, 0, -8), lobby, 1.1, 0.3)
	Dress.put("StartLodge", cf * CFrame.new(54, 0, -14) * LEFT, lobby, 1, 0.85)
	Dress.put("CampCabin", cf * CFrame.new(50, 0, 30) * LEFT, lobby, 1, 0.85)
	Dress.put("CampCabin", cf * CFrame.new(-46, 0, 42) * RIGHT, lobby, 1, 0.85)
	Dress.put("Snowman", cf * CFrame.new(-24, 0, -44) * RIGHT, lobby, 1, 0.6)
	Dress.put("Snowman", cf * CFrame.new(28, 0, -46) * LEFT, lobby, 0.8, 0.6)
	local sign = Dress.put("StartSign", cf * CFrame.new(22, 0, 14) * CFrame.Angles(0, 2.4, 0), lobby, 1.4)
	local sb = sign and sign:FindFirstChild("Board")
	if sb and sb:IsA("BasePart") then Dress.text(sb, "SLED TO THE\nNORTH POLE", WHITE, Enum.NormalId.Front) end
	Dress.put("Bunting", cf * CFrame.new(-38, 0, -58), lobby)
	Dress.put("Bunting", cf * CFrame.new(38, 0, -58), lobby)
	Dress.put("Woodpile", cf * CFrame.new(36, 0, 16), lobby, 1, 0.9)
	local fireAt = cf * CFrame.new(16, 0, 34)
	if Dress.put("CampFire", fireAt, lobby) then
		local ember = ghost("Ember", fireAt * CFrame.new(0, 1.5, 0), lobby)
		local f = Instance.new("Fire"); f.Size = 6; f.Heat = 10; f.Parent = ember
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 80); l.Range = 28; l.Brightness = 2; l.Parent = ember
		for k = 0, 2 do Dress.put("CampBench", fireAt * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, 10), lobby, 1, 0.9) end
	end
	for _, v in {Vector3.new(-22, 0, 18), Vector3.new(24, 0, -24), Vector3.new(-20, 0, -30), Vector3.new(34, 0, 46)} do lamp(cf * CFrame.new(v), lobby) end
	local rng = Random.new(77)
	for k = 1, 46 do
		local a = k / 46 * 6.283 + rng:NextNumber(-0.05, 0.05)
		local r = rng:NextNumber(82, 122)
		local x, z = math.sin(a) * r, math.cos(a) * r
		if math.abs(x) < 24 and z < 0 then continue end
		local w = cf * Vector3.new(x, 0, z)
		local y = land(w.X, w.Y, w.Z)
		if y then tree(FIRS[rng:NextInteger(1, #FIRS)], Vector3.new(w.X, y - 0.4, w.Z), rng:NextNumber(0.8, 1.25), rng:NextNumber(0, 6.28), lobby) end
	end
	-- невидимое кольцо: с поляны не уйти
	for k = 0, 23 do
		local w = ghost("Wall", cf * CFrame.Angles(0, k * math.pi / 12, 0) * CFrame.new(0, 40, -118), lobby)
		w.Size = Vector3.new(32, 120, 2); w.CanCollide = true
	end
	lobby.Parent = workspace

	-- лавка саней и классов переезжает сюда со старта
	local hub = workspace:FindFirstChild("Hub")
	if hub and hub:IsA("Model") then
		local counter = hub:FindFirstChild("Counter")
		if counter and counter:IsA("BasePart") then
			hub:PivotTo(hub:GetPivot() + ((cf * CFrame.new(-34, 1.7, 4)).Position - counter.Position))
		end
	end
	local pad = workspace:FindFirstChildOfClass("SpawnLocation")
	if pad then pad.CFrame = cf * CFrame.new(0, 0.1, 40) end
	return cf * CFrame.new(0, 3, 40), gate, Vector3.new(17, 20, 4)
end

return StartCamp
