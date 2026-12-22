--!strict
-- Лобби: поляна далеко от трассы, где все появляются. Посередине костёр, по бокам две лавки
-- (роли игрока; мастерская саней: скины, украшения, роли саней), впереди площадки для групп (PartyService).
-- Модели — ServerStorage.Models.LobbyHub (blender/hq_lobby.py). Пока модели нет в месте, её заменяют простые детали.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dress = require(script.Parent.Dress)
local Config = require(ReplicatedStorage.Shared.Config)

local LobbyCamp = {}

local WHITE = Color3.new(1, 1, 1)
local WARM = Color3.fromRGB(255, 190, 100)
local LEFT = CFrame.Angles(0, math.pi / 2, 0)   -- перёд модели смотрит в -X
local RIGHT = CFrame.Angles(0, -math.pi / 2, 0) -- перёд модели смотрит в +X
local BACK = CFrame.Angles(0, math.pi, 0)
local FIRS = {"FirMidA", "FirMidB", "FirMidC", "FirTallA", "FirTallB", "FirTallC", "FirGiantA", "FirYoungB", "BirchA", "BirchB"}
local CLEAR = 112      -- радиус ровной поляны
LobbyCamp.PadSize = Vector3.new(24, 14, 36) -- зона площадки
LobbyCamp.PadTop = 0.6 -- высота настила
LobbyCamp.SledUp = 1.6 -- Base саней над землёй

local function ghost(name: string, cf: CFrame, parent: Instance, size: Vector3?): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Size = size or Vector3.one; p.CFrame = cf; p.Transparency = 1
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end
local function block(name: string, cf: CFrame, size: Vector3, color: Color3, mat: Enum.Material, parent: Instance): BasePart
	local p = ghost(name, cf, parent, size)
	p.Transparency = 0; p.Color = color; p.Material = mat; p.CanCollide = true; p.CanQuery = true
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
		local l = Instance.new("PointLight"); l.Color = WARM; l.Range = 26; l.Brightness = 0.8; l.Parent = w
	end
end
-- доска модели (роль Board) или своя, если модели нет
local function boardOf(m: Model?, cf: CFrame, size: Vector3, parent: Instance): BasePart
	local b = m and m:FindFirstChild("Board")
	if b and b:IsA("BasePart") then return b end
	return block("Board", cf, size, Color3.fromRGB(58, 40, 28), Enum.Material.Wood, parent)
end
-- поверхность для надписи перед доской: у импортированного меша свои оси, SurfaceGui на нём ложится как попало
local function signFace(cf: CFrame, size: Vector3, parent: Instance): BasePart
	return ghost("Sign", cf, parent, Vector3.new(size.X, size.Y, 0.05))
end

-- невидимые столкновения: у самих моделей их нет, а оболочка меша целой лавки закрыла бы вход. {x, y, z, ширина, высота, глубина}
type Solid = {number}
local function solids(at: CFrame, list: {Solid}, parent: Instance)
	for _, s in list do
		local p = ghost("Solid", at * CFrame.new(s[1], s[2], s[3]), parent, Vector3.new(s[4], s[5], s[6]))
		p.CanCollide = true
	end
end

---------------------------------------------------------------- поляна
-- высота снега в точке: ровная поляна на 2 ниже cf, за ней холмы. Считаем, а не ищем лучом: луч видит новую землю только со следующего кадра
local function height(c: Vector3, x: number, z: number): number
	local t = math.clamp((math.sqrt((x - c.X) ^ 2 + (z - c.Z) ^ 2) - CLEAR) / 40, 0, 1)
	return c.Y - 2 + t * t * (3 - 2 * t) * (34 + 16 * math.noise(x / 40, z / 40, 3.3))
end
local function ground(cf: CFrame)
	local N = 80 -- столбиков по 4 studs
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
			local h = height(c, x, z) - 2 -- поверхность Terrain выходит на 2 выше записанного (измерено)
			for y = 1, H do
				local f = (h - (lo.Y + (y - 1) * 4)) / 4
				if f <= 0 then break end
				mats[i][y][k] = Enum.Material.Snow; occ[i][y][k] = math.min(f, 1)
			end
		end
	end
	workspace.Terrain:WriteVoxels(Region3.new(lo, lo + Vector3.new(N * 4, H * 4, N * 4)), 4, mats :: any, occ :: any)
end

---------------------------------------------------------------- площадка группы
-- at — середина площадки на земле, вход в -Z, сани смотрят в +Z (от входа)
local function pad(i: number, at: CFrame, lobby: Instance)
	local S = LobbyCamp.PadSize
	local m = Instance.new("Model"); m.Name = "Pad" .. i
	local look = Dress.put("PartyPad", at, m)
	-- настил: ровная коробка, чтобы на него заходили не прыгая
	local deck = block("Deck", at * CFrame.new(0, LobbyCamp.PadTop / 2, 0), Vector3.new(S.X, LobbyCamp.PadTop, S.Z), Color3.fromRGB(150, 98, 60), Enum.Material.WoodPlanks, m)
	if look then deck.Transparency = 1 end
	for _, z in {-1, 1} do
		local ramp = Instance.new("WedgePart"); ramp.Name = "Ramp"; ramp.Anchored = true; ramp.CastShadow = false
		ramp.Size = Vector3.new(S.X, LobbyCamp.PadTop, 3); ramp.Color = deck.Color; ramp.Material = deck.Material; ramp.Transparency = deck.Transparency
		ramp.CFrame = at * CFrame.new(0, LobbyCamp.PadTop / 2, z * (S.Z / 2 + 1.5)) * (if z > 0 then BACK else CFrame.identity)
		ramp.Parent = m
	end
	-- светящаяся кромка: цвет показывает, можно ли войти (PartyService красит всё с именем Glow)
	if not (look and look:FindFirstChild("Glow")) then
		for _, x in {-1, 1} do
			local g = block("Glow", at * CFrame.new(x * (S.X / 2 - 0.3), LobbyCamp.PadTop + 0.1, 0), Vector3.new(0.4, 0.2, S.Z), WHITE, Enum.Material.Neon, m)
			g.CanCollide = false
		end
	end
	if look then
		solids(at, { {-11.4, 4.7, -17.1, 0.8, 9.4, 0.8}, {11.4, 4.7, -17.1, 0.8, 9.4, 0.8}, {-7.7, 8.5, 17.4, 0.9, 17, 0.9}, {7.7, 8.5, 17.4, 0.9, 17, 0.9} }, m)
	end
	local boardCF = at * CFrame.new(0, 13.1, S.Z / 2 - 1)
	boardOf(look, boardCF, Vector3.new(13, 5, 0.5), m)
	signFace(boardCF * CFrame.new(0, 0, -0.5), Vector3.new(12, 4.2, 0), m)

	local zone = ghost("Zone", at * CFrame.new(0, S.Y / 2, 0), m, S)
	zone:SetAttribute("Index", i)
	CollectionService:AddTag(zone, "PartyPad")
	ghost("SledSpot", at * CFrame.new(0, LobbyCamp.PadTop + LobbyCamp.SledUp, 0) * BACK, m)
	ghost("Exit", at * CFrame.new(0, 3.5, -S.Z / 2 - 9) * BACK, m)
	for _, x in {-1, 1} do light(at * CFrame.new(x * 10.6, 7, -S.Z / 2 + 1), 18, 0.6, m) end
	-- хозяин открывает отсюда окно группы ещё раз
	local pr = Instance.new("ProximityPrompt"); pr.Name = "PartyPrompt"; pr.ActionText = "Group settings"; pr.ObjectText = ""
	pr.HoldDuration = 0; pr.MaxActivationDistance = 14; pr.RequiresLineOfSight = false; pr.Enabled = false
	pr:SetAttribute("OpensUI", "Party")
	pr.Parent = ghost("SettingsSpot", at * CFrame.new(-9.5, 4, -S.Z / 2 + 3), m)
	m.Parent = lobby
end

---------------------------------------------------------------- лавка
-- counter — место прилавка относительно модели; board — место вывески
local function shop(model: string, title: string, prompt: string, tab: string, at: CFrame, counter: Vector3, board: Vector3, boardSize: Vector3, walls: {Solid}, lobby: Instance)
	local look = Dress.put(model, at, lobby)
	if look then solids(at, walls, lobby) end
	local c = ghost("Counter", at * CFrame.new(counter), lobby, Vector3.new(6, 3.4, 2))
	if not look then
		c.Transparency = 0; c.Color = Color3.fromRGB(150, 98, 60); c.Material = Enum.Material.Wood; c.CanCollide = true
	end
	boardOf(look, at * CFrame.new(board), boardSize, lobby)
	Dress.text(signFace(at * CFrame.new(board) * CFrame.new(0, 0, -0.5), boardSize * 0.9, lobby), title, WHITE, Enum.NormalId.Front)
	local pr = Instance.new("ProximityPrompt"); pr.Name = "ShopPrompt"; pr.ActionText = prompt; pr.ObjectText = ""
	pr.HoldDuration = 0; pr.MaxActivationDistance = 13; pr.RequiresLineOfSight = false
	pr:SetAttribute("OpensUI", "Shop"); pr:SetAttribute("Tab", tab)
	pr.Parent = c
	CollectionService:AddTag(c, "SkinShop")
	light(at * CFrame.new(counter + Vector3.new(0, 5, -1)), 22, 0.7, lobby)
end

-- cf — центр поляны, площадки в -Z. Возвращает точку появления
function LobbyCamp.build(cf: CFrame): CFrame
	local lobby = Instance.new("Model"); lobby.Name = "Lobby"
	lobby.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	ground(cf)
	local snow = cf * CFrame.new(0, -2, 0) -- поверхность снега (ground: ниже cf на 2)

	-- площадки дугой, вход к костру
	local n = Config.Party.Pads
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 36
		local z = -66 + math.abs(x) * 0.12
		pad(i, snow * CFrame.new(x, 0, z) * CFrame.Angles(0, -x * 0.004, 0) * BACK, lobby)
	end

	-- слева роли игрока, справа мастерская саней с выставочными санями (их меняет PartyService)
	shop("OutfitterShop", "ROLES", "Choose your role", "ROLES", snow * CFrame.new(-62, 0, 2) * RIGHT, Vector3.new(0, 1.8, -5), Vector3.new(0, 11.4, -6.6), Vector3.new(10, 2.8, 0.4),
		{ {0, 0.22, 0.8, 18.4, 0.45, 11.4}, {-8.6, 5, 0.8, 0.6, 10, 11}, {8.6, 5, 0.8, 0.6, 10, 11}, {0, 5, 6, 17.6, 10, 0.6}, {0, 1.7, -5, 12.8, 3.4, 2.4} }, lobby)
	for _, x in {-8.6, 8.6} do -- тёмная подложка в боковых стенах: между досками модели виден просвет
		local b = block("Backing", snow * CFrame.new(-62, 0, 2) * RIGHT * CFrame.new(x, 5.25, 0.8), Vector3.new(0.08, 9.4, 9.5), Color3.fromRGB(92, 60, 38), Enum.Material.Wood, lobby)
		b.CanCollide = false
	end
	local w = snow * CFrame.new(66, 0, 2) * LEFT
	shop("SledWorkshop", "SLED WORKSHOP", "Skins and sled roles", "SLEDS", w, Vector3.new(-16, 1.8, -5), Vector3.new(0, 13.6, -9.2), Vector3.new(16, 3, 0.4),
		{ {0, 0.25, 0.5, 42.4, 0.5, 18.2}, {-20.5, 5.5, 0.5, 0.7, 11, 17.6}, {20.5, 5.5, 0.5, 0.7, 11, 17.6}, {0, 5.5, 9, 41.6, 11, 0.6}, {-10.6, 5.7, -8, 0.9, 11.4, 0.9},
			{-15.9, 1.7, -5, 7.8, 3.4, 2.4}, {8, 1.9, 7.4, 18, 3.8, 2.4}, {5, 2.2, 0, 24, 4.4, 6.4} }, lobby)
	local show = ghost("ShowSled", w * CFrame.new(4, 0.5 + LobbyCamp.SledUp, 0) * LEFT, lobby)
	CollectionService:AddTag(show, "ShowSled")
	signFace(w * CFrame.new(4, 9.6, -8.4), Vector3.new(14, 1.8, 0), show)
	light(w * CFrame.new(4, 9, -4), 34, 0.8, lobby)

	-- костёр посередине
	local fireAt = snow
	if Dress.put("CampFire", fireAt, lobby) then
		local ember = ghost("Ember", fireAt * CFrame.new(0, 1.5, 0), lobby)
		local f = Instance.new("Fire"); f.Size = 6; f.Heat = 10; f.Parent = ember
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 80); l.Range = 28; l.Brightness = 1.2; l.Parent = ember
		for _, a in {-0.9, 0.9, 2.3, -2.3} do Dress.put("CampBench", fireAt * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 11), lobby, 1, 0.9) end
	end

	-- за спиной появления: ёлка, домики
	Dress.put("ChristmasTree", snow * CFrame.new(0, 0, 74), lobby, 1.3, 0.3)
	Dress.put("StartLodge", snow * CFrame.new(-44, 0, 72) * CFrame.Angles(0, -0.55, 0), lobby, 1, 0.85)
	Dress.put("CampCabin", snow * CFrame.new(44, 0, 74) * CFrame.Angles(0, 0.55, 0), lobby, 1, 0.85)
	Dress.put("Snowman", snow * CFrame.new(-24, 0, 40) * CFrame.Angles(0, -0.5, 0), lobby, 1, 0.6)
	Dress.put("Snowman", snow * CFrame.new(26, 0, 44) * CFrame.Angles(0, 0.6, 0), lobby, 0.8, 0.6)
	Dress.put("Woodpile", snow * CFrame.new(-46, 0, 34), lobby, 1, 0.9)
	Dress.put("Bunting", snow * CFrame.new(-38, 0, -34), lobby)
	Dress.put("Bunting", snow * CFrame.new(38, 0, -34), lobby)
	for _, v in {Vector3.new(-24, 0, 18), Vector3.new(24, 0, 18), Vector3.new(-26, 0, -26), Vector3.new(26, 0, -26), Vector3.new(0, 0, 58)} do lamp(snow * CFrame.new(v), lobby) end

	local rng = Random.new(77)
	for k = 1, 52 do
		local a = k / 52 * 6.283 + rng:NextNumber(-0.05, 0.05)
		local r = rng:NextNumber(114, 144)
		local w3 = cf * Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
		Dress.put(FIRS[rng:NextInteger(1, #FIRS)], CFrame.new(w3.X, height(cf.Position, w3.X, w3.Z) - 0.6, w3.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), lobby, rng:NextNumber(0.8, 1.25))
	end
	-- невидимое кольцо: с поляны не уйти
	for k = 0, 23 do
		local wall = ghost("Wall", cf * CFrame.Angles(0, k * math.pi / 12, 0) * CFrame.new(0, 40, -134), lobby, Vector3.new(37, 120, 2))
		wall.CanCollide = true
	end
	lobby.Parent = workspace

	local at = cf * CFrame.new(0, 1.5, 34)
	local spawnPad = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnPad then spawnPad.CFrame = snow * CFrame.new(0, 0.1, 34) end
	return at
end

return LobbyCamp
