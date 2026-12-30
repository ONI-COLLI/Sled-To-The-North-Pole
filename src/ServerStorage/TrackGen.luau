--!strict
-- Генератор участков трассы во время игры. Участок = дорога ~2.5 км вниз по склону и лагерь в конце.
-- В участке: биом, развилки (безопасно / рискованно), стоянки с лутом, обрывы, завалы, волки.
-- Каждый следующий участок строится в другом месте мира с высоты 1500: сани переносятся туда из лагеря.
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local PlaceGen = require(script.Parent.PlaceGen)
local LandmarkGen = require(script.Parent.LandmarkGen)
local Clutter = require(script.Parent.Clutter)
local Relief = require(script.Parent.Relief)
local HazardGen = require(script.Parent.HazardGen)
local TaskGen = require(script.Parent.TaskGen)

local TrackGen = {}

-- убрать землю участка (рельеф строит Relief)
function TrackGen.clearTerrain(sec: any)
	local chunks = sec and sec.terrain
	if not chunks then return end
	sec.terrain = nil
	Relief.clear(chunks)
end

export type Biome = {
	Id: string, Title: string, width: number, ice: boolean?, canyon: boolean?, density: number, decor: string,
	turn: {number}, radius: {number}, slope: {number}, bridges: number?, barriers: number,
	-- чем покрыта земля (patch — пятнами), крутые склоны, цвет и материал дороги; arch — ворота над дорогой, sights — большие вещи у дороги
	ground: Enum.Material?, patch: Enum.Material?, steep: Enum.Material?, road: Color3?, roadMat: Enum.Material?, arch: string?, sights: {string}?,
	curb: {Color3}?, rocks: string?, roadTex: string?, -- curb — полосатые обочины; rocks — модель вместо камней; roadTex — своя картинка дороги
	hot: number?, noLogs: boolean?, -- hot — жара 0..1 (Config.Heat); noLogs — завалы только из камней
}
local M = Enum.Material
TrackGen.BIOMES = {
	Forest = { Id = "Forest", Title = "Pine Forest", width = 60, density = 0.4, decor = "pines", turn = {24, 56}, radius = {170, 290}, slope = {6, 9}, barriers = 0.3 },
	Taiga  = { Id = "Taiga", Title = "Deep Taiga", width = 54, density = 0.5, decor = "dense", turn = {26, 54}, radius = {170, 280}, slope = {7, 10}, barriers = 0.35 },
	Frozen = { Id = "Frozen", Title = "Frozen River", width = 64, ice = true, density = 0.32, decor = "sparse", turn = {16, 34}, radius = {320, 440}, slope = {4, 6}, barriers = 0.25 },
	Canyon = { Id = "Canyon", Title = "Canyon", width = 50, canyon = true, density = 0.45, decor = "cliffs", turn = {28, 52}, radius = {160, 240}, slope = {7, 10}, bridges = 0.3, barriers = 0.35 },
	Rocky  = { Id = "Rocky", Title = "Rocky Pass", width = 56, density = 0.45, decor = "rocks", turn = {28, 56}, radius = {160, 270}, slope = {7, 10}, barriers = 0.55 },
	Glacier = { Id = "Glacier", Title = "Crystal Glacier", width = 60, density = 0.36, decor = "icefield", turn = {24, 50}, radius = {180, 300}, slope = {6, 9}, barriers = 0.3,
		ground = M.Glacier, patch = M.Snow, steep = M.Glacier, road = Color3.fromRGB(206, 232, 252), arch = "IceArch", sights = {"IceGeode"} },
	Volcano = { Id = "Volcano", Title = "Ash Volcano", width = 58, density = 0.5, decor = "lava", turn = {26, 54}, radius = {160, 260}, slope = {6, 9}, barriers = 0.45, hot = 1, noLogs = true,
		ground = M.Basalt, patch = M.Ground, steep = M.CrackedLava, road = Color3.fromRGB(104, 98, 104), roadMat = M.Sand, arch = "BasaltGate", sights = {"LavaPool", "LavaVent"} },
	Burnt = { Id = "Burnt", Title = "Burnt Forest", width = 54, density = 0.55, decor = "burnt", turn = {26, 54}, radius = {160, 260}, slope = {7, 10}, barriers = 0.5, hot = 0.6,
		ground = M.Ground, patch = M.Snow, steep = M.Slate, road = Color3.fromRGB(176, 172, 176), sights = {"BurntCabin"} },
	Bones = { Id = "Bones", Title = "Mammoth Graveyard", width = 64, density = 0.42, decor = "bones", turn = {22, 48}, radius = {200, 320}, slope = {5, 8}, barriers = 0.35,
		ground = M.Sand, patch = M.Snow, steep = M.Sandstone, road = Color3.fromRGB(232, 218, 192), roadMat = M.Sand, arch = "RibGate", sights = {"MammothSkull", "MammothFrozen"} },
	Candy = { Id = "Candy", Title = "Candy Valley", width = 60, density = 0.45, decor = "candy", turn = {24, 52}, radius = {170, 290}, slope = {6, 9}, barriers = 0.3,
		ground = M.Salt, patch = M.Asphalt, steep = M.Limestone, road = Color3.fromRGB(226, 160, 108), roadMat = M.Sand, arch = "DonutArch", sights = {"CakeHouse", "SundaePeak", "ChocoFountain", "GumMachine", "GingerHouse"}, -- цвета Salt, Asphalt и Limestone заданы у Terrain: глазурь, крем, шоколад
		curb = {Color3.fromRGB(206, 24, 48), Color3.fromRGB(255, 248, 240)}, rocks = "CookieRock",
		roadTex = "rbxassetid://124362565332091" }, -- assets/road_candy.png
	Springs = { Id = "Springs", Title = "Hot Springs", width = 58, density = 0.4, decor = "springs", turn = {26, 54}, radius = {170, 280}, slope = {6, 9}, barriers = 0.35, hot = 0.75, noLogs = true,
		ground = M.Grass, patch = M.Snow, steep = M.Slate, road = Color3.fromRGB(238, 226, 204), roadMat = M.Sand, arch = "SpringGate", sights = {"SpringPool"} },
	Mushroom = { Id = "Mushroom", Title = "Glowcap Forest", width = 56, density = 0.45, decor = "mushrooms", turn = {26, 56}, radius = {160, 270}, slope = {6, 9}, barriers = 0.35, noLogs = true,
		ground = M.LeafyGrass, patch = M.Mud, steep = M.Slate, road = Color3.fromRGB(150, 122, 140), roadMat = M.Ground, arch = "MushArch", sights = {"MushRing"} },
	Clockwork = { Id = "Clockwork", Title = "Clockwork Works", width = 58, density = 0.42, decor = "gears", turn = {28, 56}, radius = {160, 270}, slope = {6, 9}, barriers = 0.35, noLogs = true,
		ground = M.Snow, patch = M.Pavement, steep = M.Brick, road = Color3.fromRGB(176, 182, 196), roadMat = M.Cobblestone, arch = "GearArch", sights = {"ToyTrain"} },
} :: {[string]: Biome}
TrackGen.ORDER = {"Forest", "Taiga", "Frozen", "Canyon", "Rocky"} -- обычные: чередуются с необычными
TrackGen.STRANGE = {"Glacier", "Volcano", "Burnt", "Bones", "Candy", "Springs", "Mushroom", "Clockwork"}

local OVERLAP = 6
local LAP = 2.5 -- нахлёст обычного полотна: чем он короче, тем меньше излом следов на повороте. Наружный край расходится до 1,7 (turn: шаг 2,5°)
local recent: {string} = {} -- какие опасности дороги (RoadGen) были последними, помним и между участками
local JOINT_DROP = 0.1 -- меньше нельзя: на перекрытии текстура дороги рисуется дважды и видны полосы
local LEVEL_STEP = 0.004 -- насколько выравнивается наклон дороги вбок на одном стыке (рад)
local SNOW = Color3.fromRGB(245, 250, 255)
local SNOW_SHADE = Color3.fromRGB(222, 236, 250)
local ICE = Color3.fromRGB(176, 222, 245)
local ROCK = Color3.fromRGB(88, 92, 108)
local WOOD = Color3.fromRGB(110, 76, 50)
local DARKWOOD = Color3.fromRGB(70, 48, 32)
local RUST = Color3.fromRGB(140, 70, 40)
local METAL = Color3.fromRGB(70, 78, 88)
-- лес по видам местности: {модель, вес, размер от, до}. Высоты моделей — Dress.H
local WOODS: {[string]: {{any}}} = {
	pines = {{"FirYoungA", 9, 0.7, 1.3}, {"FirYoungB", 9, 0.8, 1.4}, {"FirMidA", 12, 0.8, 1.25}, {"FirMidB", 8, 0.85, 1.2}, {"FirMidC", 10, 0.8, 1.25}, {"FirTallA", 11, 0.85, 1.2}, {"FirTallB", 6, 0.85, 1.15}, {"FirTallC", 9, 0.8, 1.2},
		{"FirGiantA", 4, 0.85, 1.15}, {"FirLean", 3, 0.8, 1.2}, {"FirTwin", 4, 0.85, 1.15}, {"PineTallA", 6, 0.8, 1.1}, {"PineTallB", 4, 0.8, 1.1}, {"BirchA", 5, 0.8, 1.15}, {"BirchB", 5, 0.8, 1.2}, {"FirDead", 2, 0.8, 1.1}, {"FirBroken", 1.5, 0.8, 1.1}, {"BushBare", 4, 0.8, 1.5}},
	dense = {{"FirYoungB", 8, 0.8, 1.5}, {"FirMidA", 8, 0.9, 1.3}, {"FirMidB", 10, 0.9, 1.3}, {"FirTallA", 14, 0.9, 1.25}, {"FirTallB", 14, 0.85, 1.25}, {"FirTallC", 10, 0.9, 1.2}, {"FirGiantA", 8, 0.8, 1.15}, {"FirGiantB", 9, 0.8, 1.1},
		{"FirBent", 7, 0.8, 1.25}, {"FirTwin", 6, 0.9, 1.2}, {"FirLean", 3, 0.9, 1.2}, {"FirDead", 5, 0.8, 1.2}, {"FirBroken", 3, 0.9, 1.2}, {"Larch", 5, 0.9, 1.2}},
	sparse = {{"BirchA", 9, 0.8, 1.15}, {"BirchB", 10, 0.8, 1.2}, {"OakBare", 6, 0.8, 1.2}, {"Larch", 8, 0.75, 1.1}, {"BushBare", 14, 0.8, 1.6}, {"FirYoungA", 10, 0.8, 1.4}, {"FirMidB", 6, 0.8, 1.1}, {"FirDead", 4, 0.7, 1}, {"PineLow", 4, 0.8, 1.1}, {"BareTree", 4, 0.8, 1.1}},
	rocks = {{"PineLow", 14, 0.75, 1.2}, {"PineTallB", 8, 0.75, 1.05}, {"PineTallA", 4, 0.8, 1}, {"Larch", 8, 0.75, 1.1}, {"FirYoungA", 9, 0.8, 1.4}, {"FirMidC", 8, 0.8, 1.1}, {"FirBent", 6, 0.8, 1.1}, {"FirLean", 6, 0.8, 1.1}, {"FirDead", 5, 0.7, 1}, {"FirBroken", 3, 0.8, 1.1}, {"BushBare", 8, 0.8, 1.4}},
	cliffs = {{"PineLow", 12, 0.75, 1.15}, {"FirYoungB", 8, 0.8, 1.3}, {"Larch", 7, 0.7, 1.05}, {"FirDead", 4, 0.7, 1}, {"BushBare", 8, 0.8, 1.4}, {"FirMidC", 5, 0.8, 1.1}},
	road = {{"FirMidA", 5, 1, 1}, {"FirMidC", 4, 1, 1}, {"FirMidB", 3, 1, 1}}, -- препятствия: размер задаёт вызов
	burnt = {{"CharTreeA", 12, 0.8, 1.3}, {"CharTreeB", 10, 0.8, 1.3}, {"CharTreeC", 8, 0.8, 1.25}, {"FirDead", 5, 0.8, 1.2}, {"FirBroken", 3, 0.8, 1.2}},
	burntroad = {{"CharTreeA", 5, 1, 1}, {"CharTreeB", 4, 1, 1}},
	candy = {{"CottonTree", 13, 0.7, 1.4}, {"CandyCane", 12, 0.7, 1.5}, {"Lollipop", 9, 0.8, 1.6}},
	candyroad = {{"CottonTree", 5, 1, 1}, {"Lollipop", 4, 1, 1}, {"CandyCane", 4, 1, 1}},
	springs = {{"BirchA", 8, 0.8, 1.1}, {"PineLow", 10, 0.8, 1.2}, {"Larch", 7, 0.8, 1.1}, {"BushBare", 6, 0.8, 1.4}},
	mushrooms = {{"MushA", 14, 0.7, 1.5}, {"MushC", 10, 0.8, 1.6}},
	mushroomsroad = {{"MushC", 5, 1, 1}, {"MushA", 4, 1, 1}},
	gears = {{"BlockTower", 7, 0.7, 1.2}, {"Nutcracker", 6, 0.8, 1.3}, {"XmasTree", 9, 0.8, 1.3}, {"FirMidA", 8, 0.8, 1.2}},
	gearsroad = {{"Nutcracker", 4, 1, 1}, {"BlockTower", 4, 1, 1}},
	icefield = {{"BirchB", 5, 0.8, 1.1}, {"BushBare", 8, 0.8, 1.4}, {"FirDead", 4, 0.7, 1}},
	bones = {{"FirDead", 6, 0.7, 1}, {"BushBare", 10, 0.8, 1.5}, {"BareTree", 6, 0.8, 1.2}},
}
-- чем заставлена необычная местность: {модель, вес, размер от, до, доля габарита для столкновения}; "tree" и "rock" — обычные дерево и камень
local PROPS: {[string]: {{any}}} = {
	icefield = {{"IceSpireA", 10, 0.6, 1.7, 0.55}, {"IceSpireB", 10, 0.6, 1.6, 0.55}, {"IceSpireC", 9, 0.7, 1.5, 0.6}, {"GlowCrystal", 9, 0.7, 1.8, 0.6}, {"IceBlockA", 4, 0.8, 1.5, 0.8}, {"PressureRidge", 4, 0.8, 1.2}, {"tree", 5}, {"rock", 4}},
	lava = {{"BasaltA", 12, 0.7, 1.8, 0.75}, {"BasaltB", 12, 0.7, 1.7, 0.75}, {"LavaRock", 12, 0.6, 1.7, 0.7}, {"CharStump", 6, 0.8, 1.4, 0.6}, {"rock", 8}},
	burnt = {{"tree", 40}, {"CharStump", 9, 0.8, 1.5, 0.6}, {"LogFallen", 4, 0.9, 1.5, 0.7}, {"rock", 6}},
	bones = {{"TuskPair", 7, 0.7, 1.5, 0.5}, {"BonePile", 9, 0.8, 1.6, 0.6}, {"RibCage", 6, 0.6, 1.2, 0.6}, {"GrassDry", 16, 1.2, 2.4}, {"tree", 6}, {"rock", 9}},
	springs = {{"tree", 16}, {"TerraceA", 6, 0.7, 1.2, 0.7}, {"TerraceB", 8, 0.7, 1.4, 0.6}, {"SteamCone", 9, 0.7, 1.6, 0.6}, {"GrassDry", 5, 1, 2}},
	mushrooms = {{"tree", 34}, {"MushB", 12, 0.8, 1.6, 0.35}, {"GlowCrystal", 3, 0.5, 1, 0.6}},
	gears = {{"tree", 24}, {"GearStack", 8, 0.7, 1.3, 0.6}, {"PipeStack", 9, 0.8, 1.4, 0.5}, {"GiftPile", 2, 0.6, 1, 0.75}},
	candy = {{"tree", 40}, {"Cupcake", 7, 0.7, 1.5, 0.7}, {"Gumdrops", 10, 0.8, 2, 0.75}, {"CookieRock", 7, 0.6, 1.4, 0.7}, {"SundaePeak", 3, 0.7, 1.7, 0.6}},
}
-- толщина ствола для столкновения (радиус у земли при размере 1); остальным хватает высоты x 0.04
local TRUNK = {FirTwin = 3, FirBroken = 1.2, OakBare = 1.4, PineTallA = 1.4, PineTallB = 1.3, PineLow = 1.1, BirchA = 0.8, BirchB = 0.6, BushBare = 0,
	MushA = 1.9, MushC = 2, CottonTree = 1.3, CandyCane = 1.4, BlockTower = 4.2, Nutcracker = 2.8}
-- камни: {модель, ширина, высота к ширине}
local ROCKS = {{"StoneA", 11, 0.42}, {"StoneB", 14.5, 0.38}, {"StoneC", 8.8, 1.1}, {"StoneD", 11.4, 0.22}, {"StoneE", 16.9, 0.7}, {"StoneF", 10.8, 0.4}, {"BoulderA", 10.5, 0.6}, {"BoulderB", 10.5, 0.6}}
local BOULDERS = {"BoulderA", "BoulderB", "BoulderC"}
local PILLARS = {"PillarA", "PillarB", "PillarC", "PillarD"}
local EXTRA = {"Bush", "Bush", "Stump", "SnowdriftA", "SnowdriftB", "SnowdriftLong", "Deer", "Hare"}
local EXTRA_ICE = {"BareTree", "BareTree", "PressureRidge", "SnowdriftLong", "IceBlockB"}
local UPCYL = CFrame.Angles(0, 0, math.pi / 2)
local BOUNCY = PhysicalProperties.new(0.9, 0.02, 0.35, 100, 1)
-- бортов у дороги нет: это накатанный снег, по краям полотно пологой обочиной уходит под сугроб
local ROAD_TEX = "rbxassetid://74418933495348" -- assets/road_snow2.png
local TEX_LEN = 48
local SHOULDER = 12
local SHOULDER_TILT = math.rad(13)

---------------------------------------------------------------- примитивы
local function part(props: {[string]: any}, parent: Instance): BasePart
	local cls = props.Class or "Part"
	props.Class = nil
	local p = Instance.new(cls) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do (p :: any)[k] = v end
	p.Parent = parent
	return p
end
local function tag(inst: Instance, t: string) CollectionService:AddTag(inst, t) end
local function flatCF(pos: Vector3, yaw: number): CFrame return CFrame.new(pos) * CFrame.Angles(0, yaw, 0) end
local function marker(name: string, cf: CFrame, parent: Instance, attrs: {[string]: any}?): BasePart
	local p = part({Name = name, Size = Vector3.new(2, 2, 2), CFrame = cf, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false}, parent)
	if attrs then for k, v in attrs do p:SetAttribute(k, v) end end
	return p
end
local function signText(board: BasePart, text: string, color: Color3, face: Enum.NormalId?)
	local sg = Instance.new("SurfaceGui"); sg.Face = face or Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 24; sg.LightInfluence = 0; sg.Parent = board
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.FredokaOne
	t.TextScaled = true; t.TextColor3 = color; t.Text = text; t.Parent = sg
end

-- во сколько раз режим забега меняет дорогу участка (Config.Modes[...].Road). Первый участок у всех одинаковый: его строят до выбора режима
function TrackGen.knobs(index: number, road: any, difficulty: number): any
	local D = Config.Difficulty
	local r = if index == 1 or not road then {} else road
	local over = math.clamp(difficulty - 1, 0, 1)
	local gap, abyss = (r.Gap or 1) * (1 - D.OverGap * over), (r.Abyss or 1) * (1 + D.OverAbyss * over)
	-- danger — промежуток между обязательными обрывами: в Easy без этого они заняли бы место других опасностей
	return { over = over, gap = gap, abyss = abyss, danger = gap / math.min(abyss, 1), wide = (r.Wide or 1) * (1 - D.OverWide * over), level = r.Level or 1, soft = r.Soft == true }
end
function TrackGen.width(id: string, k: any): number
	local w = TrackGen.BIOMES[id].width
	return if k.wide == 1 then w else math.max(Config.Difficulty.WidthMin, w * k.wide)
end

function TrackGen.new(seed: number)
	local rng = Random.new(seed)
	local G = {}

	local function chooseTree(kind: string): {any}
		local list = WOODS[kind] or WOODS.pines
		local total = 0
		for _, d in list do total += d[2] end
		local x = rng:NextNumber() * total
		for _, d in list do
			x -= d[2]
			if x <= 0 then return d end
		end
		return list[1]
	end

	-- base — точка на земле. height — высота для деревьев-препятствий на дороге (у них сталкивается и крона)
	local function tree(base: Vector3, kind: string, parent: Instance, height: number?): Model
		local d = chooseTree(kind)
		local name = d[1]
		local scale = if height then height / Dress.H[name] else rng:NextNumber(d[3], d[4])
		local H = if name == "BushBare" then 0 else Dress.H[name] * scale
		local m = Instance.new("Model"); m.Name = "Pine"
		local r = if height then height / 19 else ((TRUNK :: any)[name] or Dress.H[name] * 0.04) * scale
		if r > 0 then
			-- лес за дорогой: сталкиваемся только со стволом
			local th = math.min(H * 0.6, 14) + 2
			part({Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(th, r * 2, r * 2), CFrame = CFrame.new(base + Vector3.new(0, th / 2 - 2, 0)) * UPCYL, Transparency = 1, CastShadow = false}, m)
		end
		if height then
			part({Name = "Tier1", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height * 0.24, height * 0.46, height * 0.46), CFrame = CFrame.new(base + Vector3.new(0, height * 0.45, 0)) * UPCYL, Transparency = 1, CastShadow = false}, m)
		end
		local look = Dress.put(name, flatCF(base, rng:NextNumber(0, 6.28)), m, scale)
		local snow = look and look:FindFirstChild("Snow")
		if snow and snow:IsA("BasePart") then snow.CastShadow = false end
		-- рубка (Shared.Trees): опора — низ ствола, H — высота
		m.WorldPivot = CFrame.new(base)
		if H > 0 then
			m:SetAttribute("H", H)
			tag(m, "ChopTree")
		end
		m.Parent = parent
		return m
	end

	local CHEST = "LootCrate" -- вид ящика (в конфетной долине — пряничный сундук), ставит G.build
	local RK: string? = nil -- чем заменены камни (biome.rocks), ставит G.build
	local function rock(base: Vector3, scale: number, parent: Instance): Model
		local d = if RK then {RK, 16.2, 0.68} else ROCKS[rng:NextInteger(1, #ROCKS)]
		local w = 8.75 * scale
		local m = Instance.new("Model"); m.Name = "Rock"
		local cf = flatCF(base - Vector3.new(0, 0.25 * scale, 0), rng:NextNumber(0, 6.28))
		local sz = Vector3.new(w * 0.8, w * (d[3] :: number), w * 0.6)
		local stone = part({Name = "Stone", Size = sz, CFrame = cf * CFrame.new(0, sz.Y * 0.42, 0), Color = ROCK, Material = Enum.Material.Slate, Transparency = 1, CastShadow = false}, m)
		Dress.swap(Dress.put(d[1] :: string, cf, m, w / (d[2] :: number), -1), stone)
		m.WorldPivot = CFrame.new(base); m:SetAttribute("R", sz.X / 2)
		tag(m, "MineRock") -- разбивают киркой (PropService)
		m.Parent = parent
		return m
	end

	local function crate(parent: Instance, cf: CFrame, stage: number, stop: boolean): BasePart
		local c = part({Name = "Crate", Size = Vector3.new(4.5, 4, 4.5), CFrame = cf * CFrame.new(0, 2, 0), Color = Color3.fromRGB(160, 110, 60), Material = Enum.Material.WoodPlanks}, parent)
		part({Name = "CrateBand", Size = Vector3.new(4.6, 0.6, 4.6), CFrame = c.CFrame, Color = Color3.fromRGB(55, 71, 79), Material = Enum.Material.Metal, CanQuery = false}, c)
		if Dress.put(CHEST, cf, c, 1.15) then Dress.hide(c) end
		if CHEST ~= "LootCrate" then c:SetAttribute("Look", CHEST) end
		c:SetAttribute("Stage", stage)
		if stop then c:SetAttribute("StopCrate", true) end
		tag(c, "LootCrate")
		return c
	end

	local function fireBarrel(parent: Instance, cf: CFrame)
		local b = part({Name = "FireBarrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 3, 3), CFrame = cf * CFrame.new(0, 2, 0) * UPCYL, Color = RUST, Material = Enum.Material.CorrodedMetal}, parent)
		local _ = b
		local ember = part({Name = "Ember", Size = Vector3.new(2.2, 0.4, 2.2), CFrame = cf * CFrame.new(0, 4.1, 0), Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, CanCollide = false}, parent)
		local f = Instance.new("Fire"); f.Size = 4; f.Heat = 6; f.Parent = ember
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 70); l.Range = 18; l.Brightness = 2; l.Parent = ember
		tag(ember, "Campfire")
		if Dress.put("FireBarrel", cf, parent) then b.Transparency = 1; ember.Transparency = 1 end
	end

	-- стоянка за бортом. L: -Z смотрит на дорогу
	local function cabin(m: Model, L: CFrame, stage: number)
		part({Name = "Floor", Size = Vector3.new(18, 0.6, 15), CFrame = L * CFrame.new(0, 0.3, 0), Color = DARKWOOD, Material = Enum.Material.WoodPlanks}, m)
		local H = 9
		local function wall(size: Vector3, cf: CFrame) part({Name = "Wall", Size = size, CFrame = cf, Color = WOOD, Material = Enum.Material.WoodPlanks}, m) end
		wall(Vector3.new(18, H, 1), L * CFrame.new(0, H / 2, 7))
		wall(Vector3.new(1, H, 15), L * CFrame.new(-8.5, H / 2, 0))
		wall(Vector3.new(1, H, 15), L * CFrame.new(8.5, H / 2, 0))
		wall(Vector3.new(6, H, 1), L * CFrame.new(-6, H / 2, -7))
		wall(Vector3.new(6, H, 1), L * CFrame.new(6, H / 2, -7))
		wall(Vector3.new(6, 2.5, 1), L * CFrame.new(0, H - 1.25, -7))
		for _, s in {-1, 1} do
			local roof = L * CFrame.new(0, H + 2, s * 4.2) * CFrame.Angles(math.rad(s * 28), 0, 0)
			part({Name = "Roof", Size = Vector3.new(20, 0.8, 9.6), CFrame = roof, Color = DARKWOOD, Material = Enum.Material.Wood}, m)
			part({Name = "RoofSnow", Size = Vector3.new(20.4, 0.7, 9.8), CFrame = roof * CFrame.new(0, 0.7, 0), Color = SNOW, Material = Enum.Material.Snow}, m)
		end
		wall(Vector3.new(1, 4.4, 13), L * CFrame.new(-8.5, H + 2, 0))
		wall(Vector3.new(1, 4.4, 13), L * CFrame.new(8.5, H + 2, 0))
		local lamp = part({Name = "Lamp", Size = Vector3.new(1.4, 1.4, 1.4), CFrame = L * CFrame.new(0, H + 0.2, -8), Color = Color3.fromRGB(255, 200, 90), Material = Enum.Material.Neon}, m)
		local pl = Instance.new("PointLight"); pl.Range = 24; pl.Brightness = 2; pl.Color = Color3.fromRGB(255, 190, 100); pl.Parent = lamp
		fireBarrel(m, L * CFrame.new(-4, 0.6, 3))
		crate(m, L * CFrame.new(4.5, 0.6, 3.5), stage, true)
		crate(m, L * CFrame.new(5, 0, -11) * CFrame.Angles(0, math.rad(20), 0), stage, true)
		local hut = Dress.put("StopHut", L, m, 1, -1)
		if hut then Dress.hide(m, {"Floor", "Wall", "Roof", "RoofSnow", "Lamp"}); Dress.swap(hut, m, {"Wall", "Roof", "RoofSnow", "Lamp"}) end
	end
	local function truck(m: Model, L: CFrame, stage: number)
		local T = L * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(6)) * CFrame.new(0, -0.6, 0)
		part({Name = "Chassis", Size = Vector3.new(8, 1.6, 20), CFrame = T * CFrame.new(0, 2.2, 0), Color = METAL, Material = Enum.Material.Metal}, m)
		part({Name = "Cargo", Size = Vector3.new(8.4, 7, 12), CFrame = T * CFrame.new(0, 6.5, 3.5), Color = RUST, Material = Enum.Material.CorrodedMetal}, m)
		part({Name = "CargoSnow", Size = Vector3.new(8.6, 0.8, 12.2), CFrame = T * CFrame.new(0, 10.4, 3.5), Color = SNOW, Material = Enum.Material.Snow}, m)
		part({Name = "Cab", Size = Vector3.new(8, 5.5, 6), CFrame = T * CFrame.new(0, 5.75, -6.5), Color = Color3.fromRGB(40, 90, 140), Material = Enum.Material.Metal}, m)
		part({Name = "CabSnow", Size = Vector3.new(8.2, 0.6, 6.2), CFrame = T * CFrame.new(0, 8.8, -6.5), Color = SNOW, Material = Enum.Material.Snow}, m)
		for _, z in {-6.5, 6} do for _, x in {-4.3, 4.3} do
			part({Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 3.6, 3.6), CFrame = T * CFrame.new(x, 1.8, z) * UPCYL, Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.Rubber}, m)
		end end
		crate(m, L * CFrame.new(-6, 0, -4), stage, true)
		crate(m, L * CFrame.new(7, 0, -3) * CFrame.Angles(0, math.rad(-15), 0), stage, true)
		crate(m, L * CFrame.new(0, 0, 7) * CFrame.Angles(0, math.rad(35), 0), stage, true)
		local old = Dress.put("AbandonedTruck", T, m, 1, -1)
		if old then local list = {"Chassis", "Cargo", "CargoSnow", "Cab", "CabSnow", "Wheel"}; Dress.hide(m, list); Dress.swap(old, m, list) end
	end

	-- завал поперёк дороги с узким проездом сбоку. Ломается инструментом (CargoService)
	local function barrier(parent: Instance, cf: CFrame, w: number, kind: string, gapSide: number?)
		local m = Instance.new("Model"); m.Name = kind
		local g = gapSide or (if rng:NextNumber() < 0.5 then -1 else 1)
		local gap = 15
		local span = w - gap
		local cx = -g * gap / 2
		if kind == "Boulder" then
			local n = math.ceil(span / 11)
			for i = 1, n do
				local x = cx - span / 2 + (i - 0.5) * (span / n)
				local s = rng:NextNumber(9, 12)
				local bx = part({Name = "Boulder", Size = Vector3.new(s, s * 0.8, s * 0.9), CFrame = cf * CFrame.new(x, s * 0.3, rng:NextNumber(-2, 2)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2)),
					Color = Color3.fromRGB(105, 100, 98), Material = Enum.Material.Slate}, m)
				local k = Dress.put(RK or BOULDERS[rng:NextInteger(1, 3)], flatCF(bx.Position - Vector3.new(0, s * 0.3, 0), rng:NextNumber(0, 6.28)), m, s / (if RK then 14 else 10.6), -1)
				if k then bx.Transparency = 1; Dress.swap(k, bx) end
			end
		else
			for i, h in {1.2, 1.2, 3.2} do
				local z = if i == 1 then -1.3 elseif i == 2 then 1.3 else 0
				part({Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(span, 2.6, 2.6), CFrame = cf * CFrame.new(cx, h, z) * CFrame.Angles(0, rng:NextNumber(-0.05, 0.05), 0),
					Color = Color3.fromRGB(110, 72, 44), Material = Enum.Material.Wood}, m)
			end
			part({Name = "SnowCap", Size = Vector3.new(span, 0.6, 2.4), CFrame = cf * CFrame.new(cx, 4.6, 0), Color = SNOW, Material = Enum.Material.Snow, CanCollide = false}, m)
			if Dress.put("FallenTree", cf * CFrame.new(cx, 0, 0) * CFrame.Angles(0, if g > 0 then 0 else math.pi, 0), m, span / 62) then Dress.hide(m) end
		end
		m:SetAttribute("Kind", kind)
		m:SetAttribute("HP", if kind == "Boulder" then 5 else 4)
		local anchor = m:FindFirstChildWhichIsA("BasePart") :: BasePart
		m.PrimaryPart = anchor
		local bb = Instance.new("BillboardGui"); bb.Name = "Hint"; bb.Size = UDim2.fromOffset(150, 40); bb.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
		bb.MaxDistance = 160; bb.AlwaysOnTop = false; bb.LightInfluence = 0; bb.Adornee = anchor; bb.Parent = m
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextStrokeColor3 = Color3.fromRGB(12, 18, 30); t.TextStrokeTransparency = 0.3
		t.Font = Enum.Font.FredokaOne; t.TextSize = 18; t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = if kind == "Boulder" then "⛏ break with Pickaxe" else "🪓 chop with Axe"; t.Parent = bb
		Dress.flatten(m)
		tag(m, "Barrier")
		m.Parent = parent
	end

	---------------------------------------------------------------- участок
	-- o.yaw: курс на старте (продолжение предыдущего участка), o.center: центр большого кольца, по которому идёт бесконечная дорога
	function G.build(o: {index: number, origin: Vector3, startDist: number, length: number, final: boolean, biome: string, parent: Instance, platform: boolean, difficulty: number?, yaw: number?, center: Vector3?, ring: number?, continued: boolean?, nextWidth: number?, cancelled: (() -> boolean)?, landmark: {Id: string, Km: number}?})
		local K = TrackGen.knobs(o.index, (o :: any).mode and (o :: any).mode.Road, o.difficulty or 0)
		local biome = TrackGen.BIOMES[o.biome]
		if K.wide ~= 1 then biome = table.clone(biome); biome.width = TrackGen.width(o.biome, K) end
		local stageIdx = o.index
		local folder = Instance.new("Folder"); folder.Name = "Section_" .. stageIdx
		folder:SetAttribute("Stage", stageIdx); folder:SetAttribute("Biome", biome.Id)
		local Road = Instance.new("Model"); Road.Name = "Road"; Road.ModelStreamingMode = Enum.ModelStreamingMode.Persistent; Road.Parent = folder
		local Decor = Instance.new("Folder"); Decor.Name = "Decor"; Decor.Parent = folder
		local Obst = Instance.new("Model"); Obst.Name = "Obstacles"; Obst.ModelStreamingMode = Enum.ModelStreamingMode.Persistent; Obst.Parent = folder
		local Markers = Instance.new("Folder"); Markers.Name = "Markers"; Markers.Parent = folder
		local Stops = Instance.new("Folder"); Stops.Name = "Stops"; Stops.Parent = folder
		folder.Parent = o.parent
		local ROADC, ROADM = biome.road or SNOW, biome.roadMat or Enum.Material.Snow
		RK = biome.rocks
		CHEST = if biome.Id == "Candy" then "CandyChest" else "LootCrate"

		type Cursor = { P: Vector3, yaw: number, planePos: Vector3, planeUp: Vector3, dist: number, sinceCp: number, spine: boolean, slope: number?, side: {{pos: Vector3, dist: number}}?, cps: {any}?, w: number?, cliff: number?, stake: number? }
		local yaw0 = o.yaw or 0
		local function newCursor(p: Vector3): Cursor
			return { P = p, yaw = yaw0, planePos = p, planeUp = Vector3.yAxis, dist = o.startDist, sinceCp = 1e9, spine = true,
				slope = if o.continued then 0 else nil }
		end
		-- куда должна идти дорога: по касательной к кольцу, с поправкой к его радиусу (мир не уходит далеко от центра)
		local function aimYaw(p: Vector3): number
			local C = o.center
			if not C then return 0 end
			local rv = Vector3.new(p.X - C.X, 0, p.Z - C.Z)
			local r = rv.Magnitude
			if r < 1 then return 0 end
			local radial = rv / r
			local tangent = Vector3.new(-radial.Z, 0, radial.X)
			local corr = math.clamp((r - (o.ring or 12000)) / 3000, -1, 1) * 0.7
			local d = (tangent - radial * corr).Unit
			return math.atan2(-d.X, -d.Z)
		end
		-- курс саней относительно нужного (-pi..pi)
		local function relYaw(c: Cursor): number
			local a = c.yaw - aimYaw(c.P)
			return (a + math.pi) % (2 * math.pi) - math.pi
		end
		local function copy(c: Cursor): Cursor return table.clone(c) end

		local checkpoints: {{cf: CFrame, dist: number, tol: number}} = {}
		-- деревья и камни за бортом ставим после рельефа: до него не известна высота земли
		local decorQueue: {{p: Vector3, env: any}} = {}
		local yards: {Clutter.Yard} = {}
		local stopPads: {{cf: CFrame, hx: number, hz: number, y: number, margin: number, bare: number?}} = {}
		local spine: {{pos: Vector3, dist: number}} = {}
		-- оси двух дорог после развилки; основная ось (spine) на развилке кончается, выбранную дорогу к ней добавит RunManager
		local sideRoads: {{{pos: Vector3, dist: number}}} = {}
		-- заказ админки (AdminService): какие куски дороги построить подряд и где они начинаются
		local show = (o :: any).show
		local queue: {string} = if show and show.segs then table.clone(show.segs) else {}
		local shows: {[string]: {cf: CFrame, dist: number}} = {}
		local function noteShow(key: string, c: any) shows[key] = {cf = flatCF(c.P, c.yaw), dist = c.dist} end

		-- o.cursor: достраиваем участок от конца дороги, выбранной на развилке
		local cur = newCursor(o.origin)
		cur.w = (o :: any).startW
		if (o :: any).cursor then cur = table.clone((o :: any).cursor); cur.side = nil; cur.cps = nil end
		local startCF = flatCF(o.origin, yaw0) * CFrame.new(0, 1.65, 22)
		if o.platform then
			part({Name = "StartPlatform", Size = Vector3.new(90, 4, 120), CFrame = flatCF(o.origin + Vector3.new(0, -2, 0), 0) * CFrame.new(0, 0, 50), Color = SNOW, Material = Enum.Material.Snow}, Road)
			part({Name = "StartGround", Size = Vector3.new(420, 3, 230), CFrame = flatCF(o.origin + Vector3.new(0, -3.6, 0), 0) * CFrame.new(0, 0, 112), Color = SNOW_SHADE, Material = Enum.Material.Snow}, Road)
			part({Name = "BackWall", Size = Vector3.new(90, 8, 6), CFrame = flatCF(o.origin, 0) * CFrame.new(0, 2, 113), Color = SNOW, Material = Enum.Material.Snow}, Road)
		end
		-- оси дорог с шириной: по ним PlaceGen ставит места за бортом
		local mainRoad: PlaceGen.Road = {rows = {}}
		local roadOf: {[any]: PlaceGen.Road} = {}
		local placeRoads: {PlaceGen.Road} = {mainRoad}
		local extraRoads: {any} = {} -- старая дорога у обрыва (HazardGen): только для рельефа
		local function addSpine(c: Cursor, bridge: boolean?, crack: number?)
			local road = if c.side then roadOf[c.side] else mainRoad
			if road then table.insert(road.rows, {p = c.P, dist = c.dist, w = c.w or biome.width, up = c.planeUp, bridge = bridge, cliff = c.cliff, crack = crack} :: any) end
			if c.side then table.insert(c.side, {pos = c.P, dist = c.dist})
			elseif c.spine then table.insert(spine, {pos = c.P, dist = c.dist}) end
		end
		addSpine(cur, false)

		type Env = { width: number, ice: boolean, canyon: boolean, density: number, decor: string, side: number?, cpTol: number, axis: {p: Vector3, right: Vector3}? }
		-- сложность участка (0..1): больше деревьев и завалов, меньше стоянок
		local D = Config.Difficulty
		local diff = math.clamp(o.difficulty or 0, 0, 2)
		local soft = math.min(diff, 1) -- стоянки и ящики дальше обычного предела не редеют
		local baseEnv: Env = { width = biome.width, ice = biome.ice == true, canyon = biome.canyon == true, density = math.min(0.9, biome.density * (1 + D.TreeMul * diff)), decor = biome.decor,
			side = nil, cpTol = 120 }
		local barrierChance = math.min(0.85, biome.barriers * (1 + D.BarrierMul * diff))

		local function decorAt(base: Vector3, env: Env)
			local d = env.decor
			local r = rng:NextNumber()
			local props = PROPS[d]
			if props then
				local total = 0
				for _, q in props do total += q[2] end
				local x = rng:NextNumber() * total
				for _, q in props do
					x -= q[2]
					if x > 0 then continue end
					if q[1] == "tree" then tree(base, d, Decor)
					elseif q[1] == "rock" then rock(base, rng:NextNumber(0.8, 1.7) ^ 2, Decor)
					else Dress.put(q[1], flatCF(base - Vector3.new(0, 0.4, 0), rng:NextNumber(0, 6.28)), Decor, rng:NextNumber(q[3], q[4]), q[5]) end
					break
				end
				return
			end
			if d ~= "cliffs" and rng:NextNumber() < 0.14 then
				local list = if d == "sparse" then EXTRA_ICE else EXTRA
				local name = list[rng:NextInteger(1, #list)]
				local ex = Dress.put(name, flatCF(base + Vector3.new(rng:NextNumber(-9, 9), -0.3, rng:NextNumber(-9, 9)), rng:NextNumber(0, 6.28)), Decor)
				if ex and name == "BareTree" then ex:SetAttribute("H", 18); tag(ex, "ChopTree") end
				if ex and name == "Stump" then
					-- у пня клюют снегири: подъедешь — вспорхнут (BeastFX). Без случайных чисел: трасса не сдвигается
					for i = 1, 3 do
						local q = ex:GetPivot().Position + Vector3.new(math.cos(i * 2.2 + base.X) * (2.6 + i * 0.5), 0.3, math.sin(i * 2.2 + base.X) * (2.6 + i * 0.5))
						local bird = Dress.put("Bird", flatCF(q, i * 2.4 + base.Z), Decor, 1.25)
						if bird then tag(bird, "Critter") end
					end
				end
				if ex and (name == "Deer" or name == "Hare") then tag(ex, "Critter") end -- у дороги: голова шевелится (CritterFX)
			end
			if d == "cliffs" then
				if r < 0.28 then
					local h = rng:NextNumber(30, 80)
					local cr = part({Name = "CliffRock", Size = Vector3.new(rng:NextNumber(25, 45), h, rng:NextNumber(25, 45)), CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
						Color = ROCK, Material = Enum.Material.Slate, CanQuery = false}, Decor)
					local pn = PILLARS[rng:NextInteger(1, 4)]
					local k = Dress.put(pn, flatCF(base - Vector3.new(0, 4, 0), rng:NextNumber(0, 6.28)), Decor, math.min(h / Dress.H[pn], 2.2), -1)
					if k then cr.Transparency = 1; Dress.swap(k, cr) end
				elseif r < 0.68 then tree(base, d, Decor)
				elseif r < 0.85 then rock(base, rng:NextNumber(1, 3), Decor) end
			elseif d == "rocks" then
				if r < 0.42 then rock(base, rng:NextNumber(0.8, 1.8) ^ 2, Decor) else tree(base, d, Decor) end
			elseif d == "sparse" then
				if r < 0.55 then tree(base, d, Decor)
				elseif r < 0.68 then rock(base, rng:NextNumber(0.8, 2.2), Decor)
				elseif r < 0.85 then
					local s = rng:NextNumber(4, 10)
					local im = Instance.new("Model"); im.Name = "Ice"
					local ic = part({Name = "IceChunk", Size = Vector3.new(s, s * 0.7, s * 1.2), CFrame = CFrame.new(base + Vector3.new(0, s * 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
						Color = ICE, Material = Enum.Material.Glacier, Transparency = 0.15, CanQuery = false}, im)
					if Dress.put(if s > 7 then "IceBlockA" else "IceBlockB", flatCF(base - Vector3.new(0, 0.5, 0), rng:NextNumber(0, 6.28)), im, s / 8, -1) then ic.Transparency = 1; Dress.swap(im:FindFirstChildOfClass("Model"), ic) end
					im.WorldPivot = CFrame.new(base); im:SetAttribute("R", s / 2); im:SetAttribute("Ice", true)
					tag(im, "MineRock")
					im.Parent = Decor
				end
			elseif d == "dense" then
				if r < 0.9 then tree(base, d, Decor) else rock(base, rng:NextNumber(0.9, 1.6) ^ 2, Decor) end
			else
				if r < 0.82 then tree(base, d, Decor) else rock(base, rng:NextNumber(0.85, 1.65) ^ 2, Decor) end
			end
		end

		-- один кусок дороги
		type PieceOpts = { width: number?, bridge: boolean?, camp: boolean?, noObst: boolean?, noDecor: boolean?, tr: boolean?, drift: boolean?, gap: number?, rope: {[string]: any}?, bank: number?, flare: number? } -- bank — наклон полотна вбок (синус), набирается по чуть-чуть на каждом куске
		local piece: (Cursor, number, number, Env, PieceOpts) -> CFrame
		-- дорога прошлой местности: в начале участка плавно сменяется своей (картинки накладываются одна на другую)
		local prevB: Biome? = if o.continued and (o :: any).prevBiome and (o :: any).prevBiome ~= biome.Id then TrackGen.BIOMES[(o :: any).prevBiome] else nil
		local FADE = Config.Relief.RoadFade
		-- рваный край: над пропастью полотно обломано, а не отрезано. edge — середина торца на поверхности, вперёд — в пропасть
		local function brink(edge: CFrame, w: number, shoulders: boolean)
			local set = if biome.Id == "Volcano" then "BrinkRock" else "BrinkSnow"
			local tint = if set == "BrinkRock" then nil else biome.road
			local n = math.max(1, math.round(w / 20))
			local k0 = rng:NextInteger(0, 1)
			for k = 1, n do
				Dress.fit(set .. (if (k + k0) % 2 == 0 then "A" else "B"), edge * CFrame.new((k - 0.5) * w / n - w / 2, 0.02, 0), Obst, Vector3.new(w / n / 24, 1, 1), tint)
			end
			if not shoulders then return end
			for _, sx in {-1, 1} do
				Dress.fit(set .. (if sx * (k0 - 0.5) > 0 then "A" else "B"), edge * CFrame.new(sx * w / 2, 0, 0) * CFrame.Angles(0, 0, -sx * SHOULDER_TILT) * CFrame.new(sx * SHOULDER / 2, 0.02, 0), Obst, Vector3.new((SHOULDER + 0.8) / 24, 1, 1), tint)
			end
		end
		-- новый кусок лежит чуть ниже прошлого, и на стыке видна полоска-ступенька. Её накрывает тонкая накладка без физики:
		-- от края прошлого куска полого уходит под новый. from — край прошлого (верх, середина), to — верх нового, look — с кого взять вид
		local function seam(from: CFrame, to: CFrame, w: number, len: number, look: BasePart)
			local function above(z: number): number
				return math.max(to:PointToObjectSpace((from * CFrame.new(-w / 2, 0, z)).Position).Y, to:PointToObjectSpace((from * CFrame.new(w / 2, 0, z)).Position).Y)
			end
			local step = above(0)
			if step < 0.02 or step > 2 then return end
			local reach = math.min(math.clamp(step * 24, 2, 10), len - 0.5)
			if reach < 1 then return end
			local p = part({Name = "Seam", Size = Vector3.new(w, 1, reach), CFrame = from * CFrame.Angles(-math.atan((math.max(above(-reach), 0) + 0.04) / reach), 0, 0) * CFrame.new(0, -0.5, -reach / 2),
				Color = look.Color, Material = look.Material, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false}, Road)
			for _, t in look:GetChildren() do
				if t:IsA("Texture") then
					local own = t:Clone(); own.StudsPerTileU = w; own.OffsetStudsV = (t.OffsetStudsV + LAP) % TEX_LEN; own.Parent = p
				end
			end
		end
		function piece(c: Cursor, len: number, slopeDeg: number, env: Env, opts: PieceOpts): CFrame
			-- дорога становится круче: уклон меняем по 1° на коротких кусках, иначе на перегибе торчит край предыдущего куска
			if not opts.camp and not opts.tr and c.slope and slopeDeg > c.slope + 1.2 then
				local from = c.slope :: number
				local steps = math.ceil(slopeDeg - from)
				for k = 1, steps - 1 do
					piece(c, 8, from + (slopeDeg - from) * k / steps, env, {width = opts.width, bridge = opts.bridge, noObst = true, noDecor = true, tr = true})
				end
			end
			c.slope = slopeDeg
			local OVERLAP = if opts.bridge or opts.gap or opts.camp then OVERLAP else LAP
			local s = math.rad(slopeDeg)
			local fwd = CFrame.Angles(0, c.yaw, 0).LookVector
			local dir = (fwd * math.cos(s) + Vector3.new(0, -math.sin(s), 0)).Unit
			local right = fwd:Cross(Vector3.yAxis).Unit
			local w = opts.width or (if opts.camp then 170 else env.width)
			-- лагерь ровный: стык проверяем только по полосе саней, иначе широкий лагерь опускается ступенькой
			local probe = {-12, 0, 12}
			if not opts.camp then
				-- стык без ступеньки: край нового куска лежит в плоскости предыдущего (в повороте выходит вираж),
				-- а наклон вбок на каждом стыке чуть-чуть убирается, чтобы после поворота дорога снова стала ровной
				local pu = c.planeUp
				local rb = (right - pu * right:Dot(pu)).Unit
				local ry = rb.Y
				local ny = if opts.bank then ry + math.clamp(opts.bank - ry, -0.022, 0.022) else ry - math.sign(ry) * math.min(math.abs(ry), LEVEL_STEP)
				right = right * math.sqrt(1 - ny * ny) + Vector3.yAxis * ny
				dir = (dir - right * dir:Dot(right)).Unit
				-- проверяем только полосу, где едут сани: края дороги от выравнивания меняются на доли студа
				probe = {-12, 0, 12}
			end
			local up = right:Cross(dir).Unit
			local drop = 0
			for _, lx in probe do
				local p = c.P + right * lx
				local d = p - c.planePos
				local planeY = c.planePos.Y - (c.planeUp.X * d.X + c.planeUp.Z * d.Z) / c.planeUp.Y
				drop = math.max(drop, p.Y - planeY)
			end
			c.P -= Vector3.yAxis * (drop + JOINT_DROP)
			local center = c.P + dir * ((len + OVERLAP) / 2)
			local cf = CFrame.fromMatrix(center, right, up)
			c.planePos = c.P
			c.planeUp = up
			local ice = env.ice and not opts.camp
			-- env.look = "faint": еле заметная тропинка цвета земли; env.thin: карниз без обочин; opts.gap: полотна нет, под ним трещина такой глубины
			local faint, thin = (env :: any).look == "faint", (env :: any).thin == true
			local ROADC, ROADM = ROADC, ROADM
			local iceC, iceM = ICE, Enum.Material.Glacier
			-- mine: сколько своей дороги, 0 — ещё вся прошлая
			local mine = 1
			if prevB and not faint and not opts.camp and not c.side then
				mine = math.clamp((c.dist + len / 2 - o.startDist) / FADE, 0, 1)
				mine = mine * mine * (3 - 2 * mine)
			end
			if prevB and mine < 1 then
				local pc, pm = if prevB.ice then ICE else (prevB.road or SNOW), if prevB.ice then Enum.Material.Glacier else (prevB.roadMat or Enum.Material.Snow)
				ROADC = pc:Lerp(ROADC, mine); iceC = pc:Lerp(iceC, mine)
				if mine < 0.5 then ROADM = if prevB.ice then Enum.Material.Snow else pm; iceM = pm end
			end
			-- начало и конец пропасти
			local open = opts.gap ~= nil or opts.bridge == true
			local cc = c :: any
			local last = cc.last -- край прошлого куска, если это обычное полотно (seam)
			cc.last = nil
			if open and not cc.open and cc.edge then
				brink(cc.edge, cc.edgeW, cc.edgeWide)
				if opts.rope then Dress.put("RopePost", cc.edge * CFrame.new(0, 0, 2.5), Obst) end
			elseif not open and cc.open then
				local far = cf * CFrame.new(0, 0, (len + OVERLAP) / 2) * CFrame.Angles(0, math.pi, 0)
				brink(far, w, not thin)
				if cc.roped then Dress.put("RopePost", far * CFrame.new(0, 0, 2.5), Obst) end
			end
			cc.open = open; cc.roped = opts.rope ~= nil
			cc.edge = cf * CFrame.new(0, 0, -(len + OVERLAP) / 2); cc.edgeW = w; cc.edgeWide = not thin and not faint
			if faint then
				ROADM = biome.ground or Enum.Material.Snow
				ROADC = workspace.Terrain:GetMaterialColor(ROADM):Lerp(Color3.new(0.45, 0.47, 0.52), 0.1)
			end
			if not opts.gap then
			local road = part({Name = "Road", Size = Vector3.new(w, 4, len + OVERLAP), CFrame = cf * CFrame.new(0, -2, 0),
				Color = if ice then iceC else ROADC, Material = if ice then iceM else ROADM}, Road)
			cc.road = road
			if ice then road:SetAttribute("Surface", "Ice") end
			if opts.drift then
				-- снежный завал: полотно без следов, сугробы сани проминают
				road:SetAttribute("Surface", "Drift"); road.Color = SNOW; road.Material = Enum.Material.Snow
				for _ = 1, math.max(1, math.round(len / 4)) do
					local k = rng:NextInteger(1, 3)
					Dress.put(({"DriftA", "DriftB", "DriftC"})[k], cf * CFrame.new(rng:NextNumber(-6, 6), rng:NextNumber(-1, -0.4), rng:NextNumber(-len / 2, len / 2)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Decor, rng:NextNumber(0.8, 1.15))
				end
			end
			if opts.rope then
				road.Material = Enum.Material.WoodPlanks; road.Color = Color3.fromRGB(150, 104, 66); road:SetAttribute("Surface", "Planks")
				-- пролёт лежит внутри полотна: RopeBridge.client качает их вместе. RopeU — где пролёт на мосту (0..1), RopeL — длина моста
				local span = Dress.fit("RopeSpan", cf, road, Vector3.new(1, 1, len / 10))
				if span then road.Transparency = 1; road.CastShadow = false end
				for k, v in opts.rope do road:SetAttribute(k, v) end
				tag(road, "RopeDeck")
			elseif opts.bridge then
				local seen = false
				local n = math.max(1, math.round(len / 20))
				for k = 1, n do
					if Dress.fit("TimberSpan", cf * CFrame.new(0, 0.02, len / 2 + OVERLAP / 2 - (k - 0.5) * len / n), Obst, Vector3.new(w / 50, 1, len / n / 20)) then seen = true end
				end
				if seen then road.Transparency = 1; road.CastShadow = false end
				for _, sx in {-1, 1} do
					part({Transparency = if seen then 1 else 0, CastShadow = not seen, Name = "BridgeRail", Size = Vector3.new(1.2, 3, len + OVERLAP), CFrame = cf * CFrame.new(sx * (w / 2 - 0.6), 1.5, 0), Color = Color3.fromRGB(120, 78, 46), Material = Enum.Material.WoodPlanks, CustomPhysicalProperties = BOUNCY}, Road)
				end
				road.Material = Enum.Material.WoodPlanks; road.Color = Color3.fromRGB(150, 104, 66); road:SetAttribute("Surface", nil)
			end
			if not opts.bridge then
				local full = len + OVERLAP
				local function shoulder(size: Vector3, offset: CFrame): BasePart
					return part({Name = "Shoulder", Size = size, CFrame = cf * offset, Color = ROADC, Material = ROADM}, Road)
				end
				local sw = if faint then 5 else SHOULDER
				local now = { top = cf * CFrame.new(0, 0, -full / 2), w = w, sw = sw, side = {} :: {[number]: CFrame} }
				local flare = opts.flare or 0
				local splay = math.atan(flare / len)
				-- длина обочины: повёрнутой нужен запас, чтобы у наружного края не было щели
				local long = full / math.cos(splay) + 2 * math.max(0, sw * math.tan(math.abs(splay)) - 1)
				-- верх обочины, её середина (от cf)
				local function rim(sx: number): CFrame
					return CFrame.new(sx * (w - math.abs(flare)) / 2, 0, 0) * CFrame.Angles(0, -sx * splay, 0) * CFrame.Angles(0, 0, -sx * SHOULDER_TILT) * CFrame.new(sx * sw / 2, 0, 0)
				end
				local function sides(sx: number, look: BasePart)
					local top = cf * rim(sx)
					now.side[sx] = top * CFrame.new(0, 0, -long / 2)
					if last and last.side[sx] and last.sw == sw and not opts.camp then seam(last.side[sx], top, sw, len, look) end
				end
				local curbs = if prevB and mine < 0.5 then prevB.curb else biome.curb
				for _, sx in {-1, 1} do
					if thin then break end
					local curb = if faint or ice or opts.camp or opts.drift then nil else curbs
					if curb then
						-- полосатая обочина: куски двух цветов по очереди
						local n = math.max(1, math.round(full / 20))
						local first: BasePart? = nil
						for k = 1, n do
							local b = part({Name = "Shoulder", Size = Vector3.new(sw, 3, long / n), Color = curb[(math.floor(c.dist / 20 + 0.5) + k) % 2 + 1], Material = Enum.Material.SmoothPlastic,
								CFrame = cf * rim(sx) * CFrame.new(0, -1.5, long / 2 - (k - 0.5) * long / n)}, Road)
							first = first or b
						end
						sides(sx, first :: BasePart)
						continue
					end
					sides(sx, shoulder(Vector3.new(sw, 3, long), rim(sx) * CFrame.new(0, -1.5, 0)))
				end
				if opts.camp then
					-- лагерь шире дороги: пологий заезд и с торцов
					for _, sz in {-1, 1} do
						shoulder(Vector3.new(w, 3, SHOULDER), CFrame.new(0, 0, sz * full / 2) * CFrame.Angles(sz * SHOULDER_TILT, 0, 0) * CFrame.new(0, -1.5, sz * SHOULDER / 2))
					end
				elseif not opts.drift then
					if prevB and mine < 0.995 and not prevB.ice then
						local px = Instance.new("Texture")
						px.Texture = prevB.roadTex or ROAD_TEX; px.Face = Enum.NormalId.Top; px.ZIndex = 2; px.Transparency = mine
						px.Color3 = if prevB.roadTex then prevB.roadTint or Color3.fromRGB(222, 198, 190) elseif prevB.road then prevB.road:Lerp(Color3.new(1, 1, 1), 0.15) else Color3.new(1, 1, 1)
						px.StudsPerTileU = w; px.StudsPerTileV = TEX_LEN; px.OffsetStudsV = c.dist % TEX_LEN
						px.Parent = road
					end
					if ice then else
					local tx = Instance.new("Texture")
					if prevB and prevB.ice then tx.Transparency = 1 - mine end
					tx.Texture = ROAD_TEX; tx.Face = Enum.NormalId.Top; tx.Color3 = if biome.road then ROADC:Lerp(Color3.new(1, 1, 1), 0.15) else Color3.new(1, 1, 1)
					tx.StudsPerTileU = w; tx.StudsPerTileV = TEX_LEN
					tx.OffsetStudsV = -(c.dist + len) % TEX_LEN
					if faint then tx.Transparency = 0.62
					elseif biome.roadTex then tx.Texture = biome.roadTex; tx.Color3 = Color3.fromRGB(222, 198, 190) end -- чуть темнее: на солнце картинка бледнеет
					tx.OffsetStudsV = c.dist % TEX_LEN -- картинка идёт от ближнего края куска: так на стыках нет сдвига
					tx.Parent = road
					end
				end
				if last then seam(last.top, cf, last.w, len, road) end
				if not opts.camp then cc.last = now end
			end
			end

			-- окружение (на развилке — не дальше середины между дорогами)
			if not opts.bridge and not opts.noDecor then
				local count = math.floor(len / (if env.decor == "dense" then Config.Forest.StepDense else Config.Forest.Step))
				for _ = 1, count do
					for _, sx in {-1, 1} do
						local along = rng:NextNumber(-len / 2, len / 2)
						local lat = sx * (w / 2 + 14 + Config.Forest.Width * rng:NextNumber() ^ 1.25)
						local p = (cf * CFrame.new(lat, -2, -along)).Position
						-- рощи и поляны
						if math.noise(p.X / 95, p.Z / 95, 6.6) < Config.Forest.Glade and rng:NextNumber() < 0.65 then continue end
						if not env.axis or (p - env.axis.p):Dot(env.axis.right) * (env.side or 1) > 10 then table.insert(decorQueue, {p = p, env = env}) end
					end
				end
			end

			-- препятствия на дороге
			if not opts.camp and not opts.bridge and not opts.noObst then
				local slots = math.floor(len / 60)
				for i = 1, slots do
					if rng:NextNumber() < env.density then
						local along = -len / 2 + (i - 0.5) * (len / slots)
						local lat = rng:NextNumber(-(w / 2 - 8), w / 2 - 8)
						local base = (cf * CFrame.new(lat, -0.3, -along)).Position
						local rocky = env.canyon or env.decor == "rocks" or env.decor == "sparse" or env.decor == "lava" or env.decor == "icefield" or env.decor == "bones" or env.decor == "springs"
						if rng:NextNumber() < 0.6 and not rocky then tree(base, if WOODS[env.decor .. "road"] then env.decor .. "road" else "road", Obst, 15 * rng:NextNumber(1, 1.5)) else rock(base, rng:NextNumber(0.8, 1.3), Obst) end
					end
				end
			end

			-- вешки по краю обрыва: столбик с красной полосой, сани не держит
			local cliff = c.cliff
			if cliff == 4 then cliff = if rng:NextNumber() < 0.5 then -1 else 1 end -- гребень: вешки то слева, то справа
			if cliff and math.abs(cliff) == 1 and not opts.bridge and not opts.camp then
				c.stake = (c.stake or 0) + len
				if (c.stake :: number) >= 22 then
					c.stake = 0
					local at = (cf * CFrame.new(cliff * (w / 2 + 2), 0, 0)).Position
					local up = CFrame.new(at) * CFrame.Angles(0, c.yaw, 0) * CFrame.Angles(0, 0, cliff * -rng:NextNumber(0, 0.16))
					part({Name = "Stake", Size = Vector3.new(0.5, 6, 0.5), CFrame = up * CFrame.new(0, 2, 0), Color = DARKWOOD, Material = Enum.Material.Wood, CanCollide = false, CanQuery = false, CanTouch = false}, Decor)
					part({Name = "StakeBand", Size = Vector3.new(0.6, 0.9, 0.6), CFrame = up * CFrame.new(0, 4.2, 0), Color = Color3.fromRGB(214, 48, 40), CanCollide = false, CanQuery = false, CanTouch = false}, Decor)
				end
			end

			cf = CFrame.fromMatrix(c.P + dir * (len / 2), right, up)
			c.P = c.P + dir * len
			c.dist += len
			c.sinceCp += len
			c.w = if thin then math.max(4, w - 14) else w -- у карниза пропасть начинается прямо у полотна
			addSpine(c, opts.bridge or opts.gap ~= nil, opts.gap)
			if c.sinceCp >= 250 and not opts.camp then
				c.sinceCp = 0
				table.insert(c.cps or checkpoints, {cf = flatCF(c.P + Vector3.new(0, 3, 0), c.yaw), dist = c.dist, tol = env.cpTol})
			end
			return cf
		end

		-- дорога плавно меняет ширину
		local function taper(c: Cursor, len: number, w0: number, w1: number, slope: number, env: Env)
			local n = math.max(2, math.ceil(math.abs(w1 - w0) / 2)) -- мелкими шагами: край без ступенек
			-- flare: на сколько за кусок отходит каждый край. Обочина идёт вдоль этой линии, а не лесенкой
			for k = 1, n do piece(c, len / n, slope, env, {width = w0 + (w1 - w0) * k / n, noObst = true, flare = (w1 - w0) / n / 2}) end
		end

		-- стоянка с лутом рядом с куском дороги cf (центр куска на поверхности)
		local function stop(cf: CFrame, w: number, side: number, kind: string)
			local fwd = (cf.LookVector * Vector3.new(1, 0, 1)).Unit
			local right = fwd:Cross(Vector3.yAxis).Unit
			local away = right * side
			local roadY = cf.Position.Y
			local extra = rng:NextNumber(0, Config.Forest.StopSide)
			local c0 = cf.Position + away * (w / 2 + 8 + 14 + extra)
			local center = Vector3.new(c0.X, roadY, c0.Z)
			local L = CFrame.lookAt(center, center - away)
			local m = Instance.new("Model"); m.Name = "Stop_" .. kind
			m:SetAttribute("Stage", stageIdx); m:SetAttribute("Kind", kind)
			tag(m, "LootStop")
			table.insert(stopPads, {cf = L, hx = 16, hz = 15, y = roadY - Relief.SKIN, margin = 28})
			if extra > 6 then
				-- подход от дороги
				local mid = cf.Position + away * (w / 2 + 4 + extra / 2)
				local at = Vector3.new(mid.X, roadY, mid.Z)
				table.insert(stopPads, {cf = CFrame.lookAt(at, at - away), hx = 10, hz = extra / 2, y = roadY - 3.1, y2 = roadY - Relief.SKIN, margin = 24})
			end
			part({Name = "Pad", Size = Vector3.new(32, 1, 30), CFrame = L * CFrame.new(0, -0.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false}, m) -- только отметка места
			if kind == "Cabin" then cabin(m, L, stageIdx) else truck(m, L, stageIdx) end
			if rng:NextNumber() < 0.55 then
				local ps = marker("PartSpawn", L * CFrame.new(if kind == "Cabin" then -8 else 4, 0, -13) * CFrame.Angles(0, math.pi / 2, 0), m)
				tag(ps, "PartSpawn")
			end
			PlaceGen.mark(if kind == "Cabin" then "Cabin" else "Abandoned Truck", "⚙", center + Vector3.new(0, 22, 0), cur.dist, Obst)
			-- знак за 70 studs, на обочине
			local sb = (cf * CFrame.new(side * (w / 2 + 4), -1, 70)).Position
			local sy = sb.Y
			part({Name = "SignPost", Size = Vector3.new(0.8, 8, 0.8), CFrame = CFrame.new(sb.X, sy + 3, sb.Z), Color = DARKWOOD, Material = Enum.Material.Wood, CanCollide = false}, m)
			local board = part({Name = "Sign", Size = Vector3.new(12, 5, 0.4), CFrame = CFrame.lookAt(Vector3.new(sb.X, sy + 8.5, sb.Z), Vector3.new(sb.X, sy + 8.5, sb.Z) - fwd), Color = Color3.fromRGB(255, 193, 7), CanCollide = false}, m)
			local lsp = Vector3.new(sb.X, sy + 0.5, sb.Z)
			local lsm = Dress.put("LootSign", CFrame.lookAt(lsp, lsp - fwd), m)
			local lsb = lsm and lsm:FindFirstChild("SignYellow")
			if lsb and lsb:IsA("BasePart") then board.Transparency = 1; Dress.hide(m, {"SignPost"}); board = lsb end
			signText(board, (if kind == "Cabin" then "⚙ LOOT + 🔥 FIRE\n" else "⚙ LOOT\n") .. (if side > 0 then "→" else "←"), Color3.fromRGB(30, 42, 56))
			table.insert(yards, Clutter.yard(m, kind, L, L, 15, 14, if kind == "Cabin" then 0 else math.rad(90)))
			m.Parent = Stops
		end

		local function straight(c: Cursor, len: number, slope: number, env: Env, extra: {bridge: boolean?, noObst: boolean?, stop: string?, barrier: string?}?)
			local e = extra or {}
			-- после поворота дорога ещё наклонена вбок: дробим прямую на короткие куски, чтобы она быстрее выровнялась
			local rh = CFrame.Angles(0, c.yaw, 0).LookVector:Cross(Vector3.yAxis).Unit
			local roll = math.abs((rh - c.planeUp * rh:Dot(c.planeUp)).Unit.Y)
			local n = math.max(1, math.ceil(len / (if roll > 0.008 then 40 else 200)))
			local mid = math.ceil(n / 2)
			for i = 1, n do
				local pcf = piece(c, len / n, slope, env, {bridge = e.bridge, noObst = e.noObst or (e.barrier ~= nil and i == mid)})
				if i == mid and e.stop and not e.bridge then
					stop(pcf, env.width, env.side or (if rng:NextNumber() < 0.5 then -1 else 1), e.stop)
				end
				if i == mid and e.barrier and not e.bridge then
					barrier(Obst, pcf, env.width, e.barrier)
				end
				task.wait()
			end
		end
		local function turn(c: Cursor, angle: number, radius: number, slope: number, env: Env, noObst: boolean?)
			local steps = math.ceil(math.abs(angle) / 2.5)
			local stepA = math.rad(angle / steps)
			local segLen = radius * math.abs(stepA)
			for k = 1, steps do
				c.yaw += stepA / 2
				piece(c, segLen, slope, env, {noObst = noObst})
				c.yaw += stepA / 2
				if k % 4 == 0 then task.wait() end
			end
		end

		---------------------------------------------------------------- развилка
		-- без знаков и подсказок: что на какой дороге, игрок узнаёт сам
		-- дороги расходятся насовсем: здесь строится начало обеих (~1 км), остаток участка — от той, куда свернули сани
		local RISKS = {"Ice", "Wolves", "Rocks"}
		local forkRoads: {any}? = nil
		local function fork(c: Cursor)
			local w = baseEnv.width
			local slope = rng:NextNumber(biome.slope[1], biome.slope[1] + 1.5)
			-- после поворота дорога наклонена вбок: выравниваем, чтобы обе ветки начались на одной высоте
			straight(c, 160, slope, baseEnv, {noObst = true})
			taper(c, 70, w, 2 * w, slope, baseEnv)
			local A = c.P
			local yaw0 = c.yaw
			local fwd0 = CFrame.Angles(0, yaw0, 0).LookVector
			local right0 = fwd0:Cross(Vector3.yAxis).Unit
			local safeSide = if rng:NextNumber() < 0.5 then -1 else 1
			local risks = table.clone(RISKS)
			if baseEnv.ice then table.remove(risks, 1) end
			local risk = risks[rng:NextInteger(1, #risks)]

			local roads: {any} = {}
			for _, m in {-1, 1} do
				local safe = m == safeSide
				local bc = copy(c)
				bc.P = A + right0 * (m * w / 2)
				bc.side = {{pos = bc.P, dist = bc.dist}}
				table.insert(sideRoads, bc.side :: any)
				local placeRoad: PlaceGen.Road = {rows = {{p = bc.P, dist = bc.dist, w = w}}, side = m}
				roadOf[bc.side] = placeRoad
				table.insert(placeRoads, placeRoad)
				bc.cps = {}
				bc.sinceCp = 0
				local env: Env = table.clone(baseEnv)
				env.side = m
				env.axis = {p = A, right = right0}
				env.cpTol = 55
				if safe then
					env.density = 0.1
				else
					if risk == "Ice" then env.ice = true
					elseif risk == "Rocks" then env.density = 0.75 end
				end
				if not safe and risk == "Wolves" then
					local wm = marker("WolfTrigger", flatCF(bc.P + fwd0 * 120 + Vector3.new(0, 3, 0), yaw0), Markers)
					tag(wm, "WolfTrigger")
				end
				-- положительный yaw поворачивает влево, поэтому правая дорога (m = 1) поворачивает на -30
				turn(bc, -m * 30, 260, slope, env)
				straight(bc, 300, slope, env, {
					-- на спокойной дороге стоянка попадается реже, чтобы по виду нельзя было выучить «правильную»
					stop = if not safe or rng:NextNumber() < 0.4 then (if rng:NextNumber() < 0.5 then "Cabin" else "Truck") else nil,
				})
				if not safe and risk == "Rocks" then
					straight(bc, 200, slope, env, {barrier = if rng:NextNumber() < 0.5 then "Boulder" else "LogPile"})
				else
					straight(bc, 200, slope, env, {noObst = safe})
				end
				turn(bc, m * 12, 400, slope, env)
				straight(bc, 320, slope, env, {})
				table.insert(roads, {pts = bc.side, cps = bc.cps, cursor = bc, wolves = not safe and risk == "Wolves"})
			end
			forkRoads = roads
		end

		---------------------------------------------------------------- лагерь и финиш
		local endTrigger: BasePart
		local parking: CFrame = startCF
		local campCF: CFrame? = nil
		local endW: number? = nil -- с какой шириной кончился участок без лагеря
		local function setEnd(cf: CFrame)
			endTrigger = marker("StageEnd", cf, Markers, {Stage = stageIdx})
			endTrigger.Size = Vector3.new(120, 12, 4)
		end
		-- участок кончается без лагеря: ровная дорога, ширина уже следующего участка
		local function junction()
			for _ = 1, 40 do
				local rh = CFrame.Angles(0, cur.yaw, 0).LookVector:Cross(Vector3.yAxis).Unit
				if math.abs((rh - cur.planeUp * rh:Dot(cur.planeUp)).Unit.Y) < 0.004 then break end
				piece(cur, 14, biome.slope[1], baseEnv, {noObst = true})
			end
			local w1 = o.nextWidth or baseEnv.width
			if math.abs(w1 - baseEnv.width) > 1 then taper(cur, 60, baseEnv.width, w1, 4, baseEnv) end
			endW = w1
			local entry = flatCF(cur.P, cur.yaw)
			setEnd(entry * CFrame.new(0, 6, -20))
			piece(cur, 40, 2, baseEnv, {width = w1, noObst = true, noDecor = true})
			piece(cur, 40, 0, baseEnv, {width = w1, noObst = true, noDecor = true})
			parking = flatCF(cur.P, cur.yaw) * CFrame.new(0, 1.65, 30)
		end
		local function camp()
			noteShow("camp", cur)
			local entryCF = flatCF(cur.P, cur.yaw)
			if not o.final then setEnd(entryCF * CFrame.new(0, 6, -20)) end
			local campM = Instance.new("Model"); campM.Name = "Camp"
			campM:SetAttribute("Stage", stageIdx)
			local cf = piece(cur, 200, 0, baseEnv, {camp = true})
			local c = flatCF(cf.Position, cur.yaw)
			campCF = c
			parking = c * CFrame.new(0, 1.65, 30)
			local fireBase = c * CFrame.new(38, 0, -10)
			local logs = Instance.new("Model"); logs.Name = "Campfire"
			for i = 0, 3 do
				part({Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(6, 1.2, 1.2), CFrame = fireBase * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(96, 62, 38), Material = Enum.Material.Wood}, logs)
			end
			local ember = part({Name = "Ember", Size = Vector3.new(3, 1, 3), CFrame = fireBase * CFrame.new(0, 1.2, 0), Color = Color3.fromRGB(255, 140, 40), Material = Enum.Material.Neon, CanCollide = false}, logs)
			local fire = Instance.new("Fire"); fire.Size = 7; fire.Heat = 12; fire.Color = Color3.fromRGB(255, 150, 50); fire.SecondaryColor = Color3.fromRGB(255, 220, 120); fire.Parent = ember
			local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(255, 170, 80); light.Range = 30; light.Brightness = 2; light.Parent = ember
			for i = 1, 6 do
				local a = i * math.pi / 3
				part({Name = "Stone", Size = Vector3.new(2.2, 1.4, 2.2), CFrame = fireBase * CFrame.new(math.cos(a) * 4.2, 0.7, math.sin(a) * 4.2), Color = ROCK, Material = Enum.Material.Slate}, logs)
			end
			tag(ember, "Campfire")
			if Dress.put("CampFire", fireBase, logs) then Dress.hide(logs) end
			logs.Parent = campM
			for _, off in {Vector3.new(0, 0, 11), Vector3.new(11, 0, 0), Vector3.new(-11, 0, 0)} do
				part({Name = "Bench", Size = Vector3.new(8, 1.2, 2), CFrame = CFrame.lookAt((fireBase * CFrame.new(off)).Position + Vector3.new(0, 1, 0), fireBase.Position + Vector3.new(0, 1, 0)), Color = Color3.fromRGB(120, 78, 46), Material = Enum.Material.WoodPlanks}, campM)
			end
			for _, off in {Vector3.new(0, 0, 11), Vector3.new(11, 0, 0), Vector3.new(-11, 0, 0)} do
				local k = Dress.put("CampBench", CFrame.lookAt((fireBase * CFrame.new(off)).Position, fireBase.Position), campM, 1, -1)
				if k then Dress.hide(campM, {"Bench"}); Dress.swap(k, campM, {"Bench"}) end
			end
			local wbCF = c * CFrame.new(38, 0, 28) * CFrame.Angles(0, math.pi / 2, 0)
			local wb = Instance.new("Model"); wb.Name = "Workbench"
			local top = part({Name = "Top", Size = Vector3.new(10, 1, 5), CFrame = wbCF * CFrame.new(0, 3.5, 0), Color = Color3.fromRGB(150, 104, 66), Material = Enum.Material.WoodPlanks}, wb)
			for _, x in {-4.3, 4.3} do for _, z in {-1.8, 1.8} do
				part({Name = "Leg", Size = Vector3.new(0.8, 3, 0.8), CFrame = wbCF * CFrame.new(x, 1.5, z), Color = Color3.fromRGB(96, 62, 38), Material = Enum.Material.Wood}, wb)
			end end
			part({Name = "Anvil", Size = Vector3.new(2.4, 1.4, 1.4), CFrame = wbCF * CFrame.new(-2, 4.7, 0), Color = Color3.fromRGB(55, 71, 79), Material = Enum.Material.Metal}, wb)
			part({Name = "Wrench", Size = Vector3.new(3, 0.3, 0.6), CFrame = wbCF * CFrame.new(2.4, 4.15, 0.5), Color = Color3.fromRGB(255, 193, 7), Material = Enum.Material.Metal}, wb)
			tag(top, "Workbench")
			local bench = Dress.put("Workbench", wbCF, wb, 1, -1)
			if bench then Dress.hide(wb); Dress.swap(bench, wb) end
			wb.Parent = campM
			local crateSpots = {Vector3.new(-45, 0, -40), Vector3.new(-60, 0, 10), Vector3.new(-40, 0, 55), Vector3.new(60, 0, 60), Vector3.new(65, 0, -50)}
			local crateCount = math.max(D.CampCratesMin, #crateSpots - math.floor(soft * (#crateSpots - D.CampCratesMin) + 0.5))
			for ci, off in crateSpots do
				if ci > crateCount then break end
				crate(campM, c * CFrame.new(off) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), stageIdx, false)
			end
			for _, off in {Vector3.new(-62, 0, -10), Vector3.new(-62, 0, 40)} do
				local hc = c * CFrame.new(off) * CFrame.Angles(0, -math.pi / 2, 0)
				local cab = Instance.new("Model"); cab.Name = "Cabin"
				part({Name = "Walls", Size = Vector3.new(18, 10, 14), CFrame = hc * CFrame.new(0, 5, 0), Color = Color3.fromRGB(140, 90, 52), Material = Enum.Material.WoodPlanks}, cab)
				part({Class = "WedgePart", Name = "RoofL", Size = Vector3.new(20, 5, 8), CFrame = hc * CFrame.new(0, 12.5, 3.6), Color = Color3.fromRGB(183, 36, 36)}, cab)
				part({Class = "WedgePart", Name = "RoofR", Size = Vector3.new(20, 5, 8), CFrame = hc * CFrame.new(0, 12.5, -3.6) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(183, 36, 36)}, cab)
				part({Name = "RoofSnow", Size = Vector3.new(20.4, 0.8, 1.2), CFrame = hc * CFrame.new(0, 15.1, 0), Color = SNOW, Material = Enum.Material.Snow, CanCollide = false}, cab)
				local win = part({Name = "Window", Size = Vector3.new(3, 3, 0.4), CFrame = hc * CFrame.new(4, 5.5, -7.1), Color = Color3.fromRGB(255, 214, 120), Material = Enum.Material.Neon}, cab)
				local wl = Instance.new("PointLight"); wl.Color = Color3.fromRGB(255, 190, 100); wl.Range = 14; wl.Parent = win
				local house = Dress.put("CampCabin", hc, cab, 1, -1)
				if house then Dress.hide(cab); Dress.swap(house, cab) end
				cab.Parent = campM
			end
			local sign = part({Name = "Sign", Size = Vector3.new(24, 6, 1), CFrame = c * CFrame.new(-62, 9, 80), Color = Color3.fromRGB(120, 78, 46), Material = Enum.Material.WoodPlanks, CanCollide = false}, campM)
			for _, x in {-10, 10} do part({Name = "SignPost", Size = Vector3.new(1, 9, 1), CFrame = c * CFrame.new(-62 + x, 4.5, 80), Color = Color3.fromRGB(96, 62, 38), Material = Enum.Material.Wood}, campM) end
			local csm = Dress.put("CampSign", c * CFrame.new(-62, 0, 80), campM)
			local csb = csm and csm:FindFirstChild("SignBoard")
			if csb and csb:IsA("BasePart") then sign.Transparency = 1; Dress.hide(campM, {"SignPost"}); sign = csb end
			for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do
				signText(sign, (if o.final then ("SANTA'S VILLAGE\n%.1f km") else "CAMP " .. ((o :: any).campNo or stageIdx) .. "\n%.1f km"):format(cur.dist / 1000), Color3.new(1, 1, 1), face)
			end
			Dress.campExtras(c, campM)
			campM.Parent = folder
		end

		-- Северный полюс: арка и столб перед лагерем, дорога идёт дальше
		local function finish()
			noteShow("finish", cur)
			local entry = flatCF(cur.P, cur.yaw)
			local cf = piece(cur, 160, 0, {width = 90, ice = false, canyon = false, density = 0, decor = "pines", cpTol = 120}, {camp = true, noObst = true})
			local c = flatCF(cf.Position, cur.yaw)
			local arch = Instance.new("Model"); arch.Name = "FinishArch"
			local ac = entry * CFrame.new(0, 0, -80)
			setEnd(ac * CFrame.new(0, 6, 0)) -- финиш — под аркой
			for _, sx in {-1, 1} do
				for i = 0, 6 do
					part({Name = "Post", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 3.4, 3.4), CFrame = ac * CFrame.new(sx * 40, 2 + i * 4, 0) * UPCYL,
						Color = if i % 2 == 0 then Color3.fromRGB(229, 57, 53) else Color3.new(1, 1, 1)}, arch)
				end
			end
			local banner = part({Name = "Banner", Size = Vector3.new(84, 8, 1.5), CFrame = ac * CFrame.new(0, 31, 0), Color = Color3.fromRGB(229, 57, 53), CanCollide = false}, arch)
			for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do signText(banner, "NORTH POLE", Color3.new(1, 1, 1), face) end
			local nam = Dress.place("NorthPoleArch", ac, arch)
			local nab = nam and nam:FindFirstChild("Board")
			if nam and nam:GetAttribute("Painted") then
				Dress.strip(arch) -- буквы на новой арке объёмные
			elseif nab and nab:IsA("BasePart") then
				Dress.strip(arch)
				for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do Dress.text(nab, "NORTH POLE", Color3.new(1, 1, 1), face) end
			end
			arch.Parent = folder
			local poleCF = c * CFrame.new(-30, 0, 0)
			for i = 0, 9 do
				part({Name = "NorthPole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 3, 3), CFrame = poleCF * CFrame.new(0, 1.5 + i * 3, 0) * UPCYL,
					Color = if i % 2 == 0 then Color3.fromRGB(229, 57, 53) else Color3.new(1, 1, 1)}, Decor)
			end
			local star = part({Name = "PoleStar", Shape = Enum.PartType.Ball, Size = Vector3.new(4, 4, 4), CFrame = poleCF * CFrame.new(0, 33, 0), Color = Color3.fromRGB(255, 214, 80), Material = Enum.Material.Neon}, Decor)
			local sl = Instance.new("PointLight"); sl.Range = 40; sl.Brightness = 2; sl.Color = Color3.fromRGB(255, 220, 120); sl.Parent = star
			if Dress.put("NorthPole", poleCF, Decor) then star.Transparency = 1; Dress.hide(Decor, {"NorthPole"}) end
			Dress.place("SantaHouse", c * CFrame.new(-70, 0, -30) * CFrame.Angles(0, -math.pi / 2, 0), Decor)
		end

		---------------------------------------------------------------- сборка участка
		local endAt = o.startDist + o.length - 220
		-- не больше одной развилки на участок и не на каждом участке
		-- на участке с большим местом развилки нет: иначе его можно было бы не встретить
		local forksLeft = if not o.final and not o.landmark and not (o :: any).cursor and rng:NextNumber() < Config.Track.ForkChance then 1 else 0
		local nextFork = o.startDist + rng:NextInteger(500, 1200)
		local nextStop = o.startDist + rng:NextInteger(300, 700)
		-- завал поперёк дороги (пробить плугом, киркой или протиснуться): хотя бы раз в километр, иначе особые куски вытесняют все завалы
		local nextWall = o.startDist + (if o.index == 1 then rng:NextInteger(1500, 2000) else rng:NextInteger(450, 850))
		-- стаи волков: одна в середине, на сложных участках больше
		local wolfAts: {number} = {o.startDist + o.length * rng:NextNumber(0.4, 0.55)}
		local extraPacks = math.floor(math.min(diff, math.clamp((stageIdx - 1) / (D.FullAt - 1), 0, 1)) * D.ExtraWolfPacks + 0.35) -- волков ни в одном режиме не больше, чем в Medium
		if extraPacks >= 1 then table.insert(wolfAts, o.startDist + o.length * rng:NextNumber(0.72, 0.82)) end
		if extraPacks >= 2 then table.insert(wolfAts, 1, o.startDist + o.length * rng:NextNumber(0.18, 0.26)) end
		if (o :: any).wolfAts then wolfAts = (o :: any).wolfAts end
		if show and show.calm then wolfAts = {}; forksLeft = 0; nextWall = 1e9 end
		local wolfIdx = 1
		local MAXYAW = math.rad(40)

		-- особые куски трассы, чтобы каждый заезд ощущался по-новому
		local SEGMENTS = { basic = 40, sbend = 14, drop = 10, narrow = 8, field = 8, hairpin = 8, cliffside = 9, pass = 5, gates = 9,
			corner = 20, zigzag = 10, logs = 9, ridge = 7, arch = if biome.arch then 9 else 0, sight = if biome.sights then 11 else 0 }
		SEGMENTS.basic = 26
		if biome.canyon then SEGMENTS.narrow = 0; SEGMENTS.field = 2 end
		if biome.ice then SEGMENTS.drop = 4; SEGMENTS.hairpin = 5; SEGMENTS.cliffside = 10 end
		if biome.ice then SEGMENTS.corner = 10; SEGMENTS.zigzag = 5 end
		if o.index == 1 then SEGMENTS.hairpin *= 0.5; SEGMENTS.cliffside *= 0.6; SEGMENTS.corner *= 0.6; SEGMENTS.zigzag *= 0.4; SEGMENTS.ridge *= 0.4 end -- первый участок спокойнее
		-- у каждой местности свой набор: одни куски чаще, других нет, и свои опасности
		for k, mul in HazardGen.MIX[biome.Id] or {} do SEGMENTS[k] = (SEGMENTS[k] or 0) * mul end
		local own: {[string]: number} = HazardGen.OWN[biome.Id] or {}
		for k, wgt in own do SEGMENTS[k] = wgt * (if o.index == 1 then 0.5 else 1) end
		if K.abyss ~= 1 then
			for _, k in {"hairpin", "cliffside", "ridge"} do SEGMENTS[k] = (SEGMENTS[k] or 0) * K.abyss end
			if K.abyss < 1 then for k in own do SEGMENTS[k] *= K.abyss end end
		end
		local nextOwn = cur.dist + (if o.index == 1 then rng:NextInteger(650, 900) else rng:NextInteger(200, 450)) * K.gap -- своя опасность: каждые 450–800 метров
		local lastOwn = ""
		local ownBuilt = false -- на участке уже стоит хотя бы одна своя опасность
		local function pickOwn(): string
			local total = 0
			for k, wgt in own do if k ~= lastOwn then total += wgt end end
			local x = rng:NextNumber() * total
			for k, wgt in own do
				if k ~= lastOwn then x -= wgt; if x <= 0 then return k end end
			end
			return next(own) or "basic"
		end
		-- опасности самой дороги (RoadGen): две-три на участок, последние три не повторяются
		local nextRoad = cur.dist + (if o.index == 1 then rng:NextInteger(1000, 1400) else rng:NextInteger(250, 650)) * K.gap
		if show and show.calm then nextOwn = 1e9; nextRoad = 1e9 end
		local function pickRoad(): string
			local total = 0
			for k, wgt in HazardGen.ROAD do if not table.find(recent, k) then total += wgt end end
			local x = rng:NextNumber() * total
			for k, wgt in HazardGen.ROAD do
				if not table.find(recent, k) then x -= wgt; if x <= 0 then return k end end
			end
			return "knife"
		end
		if show and show.calm then for k in SEGMENTS do if k ~= "basic" then SEGMENTS[k] = 0 end end end
		local lastKind = "basic"
		-- обрыв будет точно: не выпал сам — ставим его, когда подошло расстояние
		local nextDanger = cur.dist + (if o.index == 1 then rng:NextInteger(800, 1200) else rng:NextInteger(300, 700)) * K.danger
		local nextPass = cur.dist + (if o.index == 1 then rng:NextInteger(900, 1400) else rng:NextInteger(250, 1100)) -- завал в проходе: примерно раз в 2 км
		local nextCorner = cur.dist + (if o.index == 1 then rng:NextInteger(850, 1150) else rng:NextInteger(200, 700)) -- резкие повороты: каждые 600–950
		if biome.hot then nextPass = 1e9 end -- в жаре снежных завалов нет
		if show and show.calm then nextDanger = 1e9; nextPass = 1e9; nextCorner = 1e9 end
		local function pickSegment(): string
			local total = 0
			for k, wgt in SEGMENTS do if k == "basic" or k ~= lastKind then total += wgt end end
			local x = rng:NextNumber() * total
			for k, wgt in SEGMENTS do
				if k == "basic" or k ~= lastKind then
					x -= wgt
					if x <= 0 then lastKind = k return k end
				end
			end
			return "basic"
		end
		-- валун, который сани не сдвинут
		local function boulder(cf: CFrame, s: number)
			local at = flatCF(cf.Position, rng:NextNumber(0, 6.28))
			local b = part({Name = "PassRock", Shape = Enum.PartType.Cylinder, Size = Vector3.new(s * 0.95, s * 0.86, s * 0.86), CFrame = CFrame.new(at.Position + Vector3.new(0, s * 0.27, 0)) * UPCYL, Color = ROCK, Material = Enum.Material.Slate}, Obst)
			local big = rng:NextNumber() < 0.5
			local k = Dress.put(RK or (if big then "PassBoulderA" else "PassBoulderB"), at - Vector3.new(0, s * 0.08, 0), Obst, s / (if big or RK then 14 else 11), -1)
			if k then b.Transparency = 1; b.CastShadow = false; Dress.swap(k, b) end
		end
		-- каменный ряд поперёк дороги с одним проёмом: gx — где проём, gap — его ширина, reach — докуда ряд тянется
		local function rockRow(cf: CFrame, gx: number, gap: number, reach: number)
			for _, sx in {-1, 1} do
				local x = gx + sx * gap / 2
				while x * sx < reach do
					local s = rng:NextNumber(10, 14)
					boulder(cf * CFrame.new(x + sx * s * 0.43, -0.4, rng:NextNumber(-2, 2)), s)
					x += sx * s * 0.8
				end
			end
		end
		-- припасы в кольце камней у дороги: вход узкий, только пешком
		local function stash(cf: CFrame, w: number, side: number)
			local fwd = (cf.LookVector * Vector3.new(1, 0, 1)).Unit
			local away = fwd:Cross(Vector3.yAxis).Unit * side
			local at = cf.Position + away * (w / 2 + 34)
			local L = CFrame.lookAt(at, at - away) -- -Z к дороге
			local mid = cf.Position + away * (w / 2 + 13)
			table.insert(stopPads, {cf = L, hx = 15, hz = 15, y = at.Y - Relief.SKIN, margin = 26})
			table.insert(stopPads, {cf = CFrame.lookAt(mid, mid - away), hx = 9, hz = 9, y = at.Y - 3.1, y2 = at.Y - Relief.SKIN, margin = 24})
			for k = 1, 7 do
				local a = math.pi * 2 * k / 8 - math.pi / 2 -- место k = 0 (к дороге) пустое: это вход
				boulder(L * CFrame.new(math.cos(a) * 13.5, -0.4, math.sin(a) * 13.5), rng:NextNumber(9, 11.5))
			end
			local m = Instance.new("Model"); m.Name = "Stash"
			part({Name = "Pad", Size = Vector3.new(30, 1, 30), CFrame = L * CFrame.new(0, -0.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false}, m) -- отметка места для PlaceGen
			Dress.put("OldSled", L * CFrame.new(2, 0, 5) * CFrame.Angles(0, 1.2, 0), m, 1, -1)
			crate(m, L * CFrame.new(-5, 0, 2) * CFrame.Angles(0, 0.4, 0), stageIdx, true)
			local foods = if biome.hot then {"ColdWater", "IcePop", "Watermelon"} elseif biome.Id == "Candy" then {"GingerMan", "Donut", "SweetCupcake", "HotChoco"} else {"Food", "Beans", "Cocoa", "Chocolate"}
			for k = 1, rng:NextInteger(2, 3) do
				local g = marker("PropSpawn", L * CFrame.new(k * 2.6 - 4, 0, -3), m, {ItemId = foods[rng:NextInteger(1, #foods)]})
				tag(g, "PropSpawn")
			end
			m.Parent = Stops
		end
		local afterRelief: {() -> ()} = {} -- что ставят на готовую землю (TaskGen)
		local tools = { crate = crate, stage = stageIdx, sideRoads = sideRoads, roadOf = roadOf, after = afterRelief, hot = biome.hot ~= nil,
			steep = biome.steep or Enum.Material.Slate, ground = biome.ground or Enum.Material.Snow, cur = cur, piece = piece, straight = straight, turn = turn, taper = taper, base = baseEnv, rng = rng, Road = Road, Obst = Obst, Decor = Decor,
			pads = stopPads, decor = decorQueue, roads = extraRoads, main = mainRoad, part = part, tag = tag, copy = copy, flatCF = flatCF, relYaw = relYaw,
			brink = brink, tint = biome.road, rocky = biome.Id == "Volcano", color = ROADC, mat = ROADM, easy = (o.index == 1 or K.soft) and not show,
			-- для RoadGen: картинка дороги и трудность по пройденному пути
			biome = biome.Id, tex = biome.roadTex or ROAD_TEX, texColor = if biome.roadTex then biome.roadTint or Color3.fromRGB(222, 198, 190) elseif biome.road then ROADC:Lerp(Color3.new(1, 1, 1), 0.15) else Color3.new(1, 1, 1),
			level = if show then (show :: any).level or workspace:GetAttribute("DebugLevel") or 2 elseif o.startDist * K.level < 24000 then 1 elseif o.startDist * K.level < 60000 then 2 else 3,
			wide = K.wide }
		local roadSpans: {{number}} = {}
		local function special(kind: string, slope: number, sightName: string?)
			folder:SetAttribute("Seg_" .. kind, ((folder:GetAttribute("Seg_" .. kind) :: number?) or 0) + 1)
			if HazardGen.has(kind) then
				ownBuilt = ownBuilt or own[kind] ~= nil
				local from = cur.dist
				HazardGen.build(kind, tools)
				-- где стоят опасности дороги: рядом с ними не начинаются лавины и смерчи (RunState.roadAhead)
				if HazardGen.ROAD[kind] then table.insert(roadSpans, {from + 60, cur.dist - 50}) end
				return
			end
			local w = baseEnv.width
			-- резкий поворот на angle градусов (плюс — влево); снаружи пропасть, камни или лес
			local function sharp(sign: number, angle: number)
				local s = 3
				local env: Env = table.clone(baseEnv)
				env.cpTol = 62
				local outer = rng:NextNumber()
				local R0 = if biome.ice then rng:NextNumber(105, 135) else rng:NextNumber(56, 82)
				local abyss = outer < 0.45
				if abyss then cur.cliff = sign end -- поворот влево — обрыв справа
				straight(cur, 40, s, env, {noObst = true})
				local steps = math.ceil(angle / 4)
				local stepA = math.rad(sign * angle / steps)
				for k = 1, steps do
					cur.yaw += stepA / 2
					local pcf = piece(cur, R0 * math.abs(stepA), s, env, {noObst = true, noDecor = k % 3 ~= 0})
					cur.yaw += stepA / 2
					if not abyss and outer < 0.85 and k % 3 == 1 then boulder(pcf * CFrame.new(sign * (w / 2 + 5), -0.6, 0), rng:NextNumber(10, 14)) end
					if k % 4 == 0 then task.wait() end
				end
				straight(cur, 50, s, env, {noObst = true})
				cur.cliff = nil
			end
			if kind == "corner" then
				-- поворот на 90–150 градусов: дорога сначала отгибается в другую сторону, потом резко сворачивает
				local ry = math.deg(relYaw(cur))
				local sign = if ry > 0 then -1 else 1
				local a = if biome.ice then rng:NextNumber(80, 105) else rng:NextNumber(90, 150)
				local pre = -sign * a / 2 - ry -- на столько довернуть перед поворотом
				if math.abs(pre) > 5 then turn(cur, pre, rng:NextNumber(130, 180), 4, baseEnv) end
				straight(cur, rng:NextInteger(50, 110), 4, baseEnv, {noObst = true})
				sharp(sign, a)
			elseif kind == "zigzag" then
				-- два-три резких поворота подряд
				local ry = math.deg(relYaw(cur))
				local sign = if ry > 0 then -1 else 1
				local a = rng:NextNumber(90, 125)
				local pre = -sign * a / 2 - ry
				if math.abs(pre) > 5 then turn(cur, pre, 140, 4, baseEnv) end
				for _ = 1, rng:NextInteger(2, 3) do
					straight(cur, rng:NextInteger(70, 130), 4, baseEnv, {noObst = true})
					sharp(sign, a)
					sign = -sign
				end
			elseif kind == "logs" then
				-- поваленные деревья то слева, то справа: змейка между ними
				local s = math.min(slope, biome.slope[1] + 1)
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local span = w * 0.62
				local what = if WOODS[biome.decor .. "road"] or biome.decor == "pines" or biome.decor == "dense" then "LogPile" else "Boulder"
				straight(cur, 50, s, baseEnv, {noObst = true})
				for _ = 1, rng:NextInteger(3, 5) do
					local pcf = piece(cur, 24, s, baseEnv, {noObst = true})
					barrier(Obst, pcf * CFrame.new(side * (w / 2 - span / 2) - side * 7.5, 0, 0), span + 15, what, -side)
					straight(cur, rng:NextInteger(75, 105), s, baseEnv, {noObst = true})
					side = -side
				end
			elseif kind == "ridge" then
				-- гребень: узкая дорога, пропасть с обеих сторон
				local env: Env = table.clone(baseEnv)
				env.width = math.max(30 + (D.EdgeMin - 30) * K.over, w * 0.6)
				taper(cur, 60, w, env.width, 5, baseEnv)
				cur.cliff = 4
				local sign = if relYaw(cur) > 0 then -1 else 1
				for _ = 1, rng:NextInteger(2, 3) do
					straight(cur, rng:NextInteger(60, 110), 5, env, {noObst = true})
					turn(cur, sign * rng:NextNumber(25, 45), rng:NextNumber(130, 190), 5, env, true)
					sign = -sign
				end
				cur.cliff = nil
				taper(cur, 60, env.width, w, 5, baseEnv)
			elseif kind == "arch" then
				straight(cur, 70, biome.slope[1], baseEnv, {noObst = true})
				local pcf = piece(cur, 40, biome.slope[1], baseEnv, {noObst = true, noDecor = true})
				Dress.place(biome.arch :: string, flatCF(pcf.Position - Vector3.new(0, 1, 0), cur.yaw), Obst)
				straight(cur, 60, biome.slope[1], baseEnv, {})
			elseif kind == "sight" then
				-- большая вещь у дороги, рядом бывает ящик; у лавы тепло, но трогать её нельзя
				local list = (if sightName then {sightName} else biome.sights) :: {string}
				local name = list[rng:NextInteger(1, #list)]
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local pcf = piece(cur, 60, biome.slope[1], baseEnv, {noObst = true, noDecor = true})
				local fwd = (pcf.LookVector * Vector3.new(1, 0, 1)).Unit
				local away = fwd:Cross(Vector3.yAxis).Unit * side
				local at = pcf.Position + away * (w / 2 + 40)
				local S = CFrame.lookAt(at, at - away) -- -Z к дороге
				table.insert(stopPads, {cf = S, hx = 22, hz = 20, y = at.Y - Relief.SKIN, margin = 34, bare = if name == "SpringPool" then 23 else nil})
				local mid = pcf.Position + away * (w / 2 + 12)
				table.insert(stopPads, {cf = CFrame.lookAt(mid, mid - away), hx = 12, hz = 8, y = at.Y - 3.1, y2 = at.Y - Relief.SKIN, margin = 24})
				local m = Instance.new("Model"); m.Name = "Sight_" .. name
				part({Name = "Pad", Size = Vector3.new(44, 1, 40), CFrame = S * CFrame.new(0, -0.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false}, m)
				Dress.place(name, S, m)
				if name == "LavaPool" then
					local hot = part({Name = "Lava", Size = Vector3.new(20, 2.4, 20), CFrame = S * CFrame.new(0, 0, 0), Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false}, m)
					tag(hot, "Lava"); tag(hot, "Campfire")
					local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 120, 40); l.Range = 40; l.Brightness = 2.5; l.Parent = hot
				end
				if name == "SpringPool" then
					-- в горячем источнике греешься (WarmthService)
					local water = part({Name = "Water", Size = Vector3.new(19, 9, 19), CFrame = S * CFrame.new(0, 2, 0), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false}, m)
					water:SetAttribute("HeatRate", 5)
					tag(water, "HeatZone")
				end
				if name == "ChocoFountain" or name == "GumMachine" then
					-- одно действие по E, как у построек местностей (WonderService)
					m:SetAttribute("Wonder", name); m:SetAttribute("Origin", S)
					tag(m, "Wonder")
				end
				if name == "GingerHouse" then
					-- сундук у двери пряничного домика: в нём точно есть предметы
					crate(m, S * CFrame.new(5.2, 0, -9.4) * CFrame.Angles(0, -0.25, 0), stageIdx, true):SetAttribute("Items", 2)
				elseif rng:NextNumber() < 0.7 then crate(m, S * CFrame.new(-17, 0, -8) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), stageIdx, true) end
				m.Parent = Stops
				straight(cur, 60, biome.slope[1], baseEnv, {})
			elseif kind == "sbend" then
				-- змейка: два поворота в разные стороны подряд
				local a = rng:NextNumber(26, 44)
				local sign = if rng:NextNumber() < 0.5 then -1 else 1
				if relYaw(cur) + math.rad(sign * a) > MAXYAW or relYaw(cur) + math.rad(sign * a) < -MAXYAW then sign = -sign end
				local R = rng:NextNumber(150, 230)
				local s = math.min(slope, biome.slope[1] + 2)
				turn(cur, sign * a, R, s, baseEnv)
				straight(cur, rng:NextInteger(40, 90), s, baseEnv, {noObst = true})
				turn(cur, -sign * a, R, s, baseEnv)
			elseif kind == "hairpin" then
				-- крутой поворот над обрывом: сначала дорога отгибается, потом разворачивается в другую сторону. Не притормозил — улетел
				local ry = math.deg(relYaw(cur))
				local sign = if ry > 0 then -1 else 1 -- плюс — влево
				local s = math.min(slope, biome.slope[1] + 1)
				local pre = math.clamp(34 + sign * ry, 0, 60) -- до 34 градусов в обратную сторону
				if pre > 6 then turn(cur, -sign * pre, rng:NextNumber(190, 260), s, baseEnv) end
				straight(cur, 60, s, baseEnv, {noObst = true})
				cur.cliff = sign -- обрыв с внешней стороны: поворот влево — справа
				straight(cur, 40, s, baseEnv, {noObst = true})
				turn(cur, sign * rng:NextNumber(62, 76), if biome.ice then rng:NextNumber(170, 210) else rng:NextNumber(105, 150), s, baseEnv, true)
				straight(cur, 60, s, baseEnv, {noObst = true})
				cur.cliff = nil
			elseif kind == "cliffside" then
				-- карниз: с одной стороны стена, с другой пропасть у самого края; дорога петляет и становится уже
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local env: Env = table.clone(baseEnv)
				env.width = math.max(24, w * 0.7)
				env.density = baseEnv.density * 0.5
				taper(cur, 60, w, env.width, slope, baseEnv)
				cur.cliff = side
				local sign = if relYaw(cur) > 0 then -1 else 1
				local s = math.min(slope, biome.slope[1] + 2)
				for _ = 1, rng:NextInteger(2, 4) do
					straight(cur, rng:NextInteger(70, 130), s, env, {})
					turn(cur, sign * rng:NextNumber(22, 40), if biome.ice then rng:NextNumber(260, 330) else rng:NextNumber(140, 220), s, env, true)
					sign = -sign
				end
				cur.cliff = nil
				taper(cur, 60, env.width, w, slope, baseEnv)
			elseif kind == "pass" then
				-- снежный завал в узком проходе между скалами: сани вязнут. Толкать пешком, найти гусеницы или поесть в тайнике рядом
				local env: Env = table.clone(baseEnv)
				env.width = 30
				stash(piece(cur, 50, biome.slope[1], baseEnv, {noObst = true, noDecor = true}), w, if rng:NextNumber() < 0.5 then -1 else 1)
				taper(cur, 90, w, 30, biome.slope[1], baseEnv)
				cur.cliff = 2
				for k = 1, 8 do
					local pcf = piece(cur, 10, if k < 3 then 4 else 2.5, env, {noObst = true, noDecor = true, drift = true})
					rockRow(pcf, rng:NextNumber(-1, 1), rng:NextNumber(14.5, 17), if k == 1 or k == 5 then 40 else 14)
				end
				piece(cur, 20, 4, env, {noObst = true, noDecor = true})
				cur.cliff = nil
				taper(cur, 60, 30, w, biome.slope[1], baseEnv)
			elseif kind == "gates" then
				-- каменные ворота вразнобой: притормози и пролезь в проём
				local s = math.min(slope, biome.slope[1] + 1)
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				straight(cur, 50, s, baseEnv, {noObst = true})
				for _ = 1, rng:NextInteger(2, 4) do
					local pcf = piece(cur, 30, s, baseEnv, {noObst = true})
					rockRow(pcf, side * rng:NextNumber(0.1, 0.5) * (w / 2 - 10), rng:NextNumber(15, 18), w / 2 + 10)
					straight(cur, rng:NextInteger(50, 80), s, baseEnv, {noObst = true})
					side = -side
				end
			elseif kind == "drop" then
				-- крутой спуск, потом пологий выкат
				straight(cur, 60, biome.slope[2] + 3, baseEnv, {noObst = true})
				straight(cur, rng:NextInteger(160, 240), math.min(biome.slope[2] + 7, 17), baseEnv, {noObst = rng:NextNumber() < 0.5})
				straight(cur, 60, biome.slope[1], baseEnv, {noObst = true})
				straight(cur, 100, 3, baseEnv, {})
			elseif kind == "narrow" then
				-- узкое место: дорога вдвое уже
				local env: Env = table.clone(baseEnv)
				env.width = math.max(25, w / 2) -- уже нельзя: деревья стоят и здесь
				env.density = baseEnv.density * 0.25
				taper(cur, 120, w, env.width, slope, baseEnv)
				straight(cur, rng:NextInteger(200, 300), slope, env, {})
				taper(cur, 60, env.width, w, slope, baseEnv)
			elseif kind == "field" then
				-- широкая поляна с деревьями-слаломом
				local env: Env = table.clone(baseEnv)
				env.width = w * 2
				env.density = math.min(0.9, baseEnv.density * 1.6)
				taper(cur, 80, w, w * 2, slope, baseEnv)
				straight(cur, rng:NextInteger(250, 350), slope, env, {})
				taper(cur, 140, w * 2, w, slope, baseEnv)
			end
		end

		-- большое место на своём километре: ровный прямой кусок, вокруг земля под модель
		local landmarkAt: number? = if o.landmark then math.clamp(o.landmark.Km * 1000, o.startDist + 380, math.max(o.startDist + 380, endAt - 700)) else nil
		local landmarkModel: Model? = nil
		local landmarkSpan: {number}? = nil
		local function landmark(id: string)
			landmarkAt = nil
			noteShow(id, cur)
			local LC = Config.Landmarks
			local shape = LandmarkGen.SHAPES[id]
			local slope = biome.slope[1]
			local off = relYaw(cur)
			if math.abs(off) > math.rad(20) then turn(cur, -math.deg(off), 420, slope, baseEnv, true) end
			-- убрать остаток виража, чтобы место не стояло боком к дороге
			for _ = 1, 40 do
				local rh = CFrame.Angles(0, cur.yaw, 0).LookVector:Cross(Vector3.yAxis).Unit
				if math.abs((rh - cur.planeUp * rh:Dot(cur.planeUp)).Unit.Y) < 0.004 then break end
				piece(cur, 14, slope, baseEnv, {noObst = true})
			end
			local from = cur.dist
			cur.cliff = shape.cliff
			piece(cur, LC.Before, slope, baseEnv, {noObst = true})
			local env: Env = table.clone(baseEnv)
			if shape.ice then env.ice = true end
			local cf = piece(cur, shape.len, 0, env, {noObst = true, noDecor = true})
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			local m, flats = LandmarkGen.build({id = id, cf = flatCF(cf.Position, cur.yaw), side = side, stage = stageIdx, rng = rng, crate = crate})
			for _, f in flats do table.insert(stopPads, f) end
			landmarkModel = m
			piece(cur, LC.After, slope, baseEnv, {noObst = true})
			cur.cliff = nil
			landmarkSpan = {from, cur.dist}
			-- обычная стая не приходит к самому месту
			while wolfAts[wolfIdx] and wolfAts[wolfIdx] < cur.dist + 250 do wolfIdx += 1 end
			folder:SetAttribute("Landmark", id)
		end

		-- обязательная задача (TaskGen): дорога перекрыта, рядом тропа к месту, где есть всё нужное
		local taskAt: number? = if (o :: any).task then o.startDist + (o :: any).task.At else nil
		local taskSpans: {{number}} = {}
		local taskModels: {Model} = {}
		local function roadTask(kind: string, plan: any?)
			taskAt = nil
			local off = relYaw(cur)
			if math.abs(off) > math.rad(14) then turn(cur, -math.deg(off), 340, biome.slope[1], baseEnv, true) end
			for _ = 1, 40 do
				local rh = CFrame.Angles(0, cur.yaw, 0).LookVector:Cross(Vector3.yAxis).Unit
				if math.abs((rh - cur.planeUp * rh:Dot(cur.planeUp)).Unit.Y) < 0.004 then break end
				piece(cur, 14, biome.slope[1], baseEnv, {noObst = true})
			end
			noteShow("task:" .. kind, cur)
			local from = cur.dist
			table.insert(taskModels, TaskGen.build(kind, tools, plan))
			table.insert(taskSpans, {from, cur.dist})
			while wolfAts[wolfIdx] and wolfAts[wolfIdx] < cur.dist + 200 do wolfIdx += 1 end
			folder:SetAttribute("Task", kind)
		end

		-- кусок по заказу админки: перед ним короткая прямая, туда ставят сани
		local function showSeg(key: string)
			local s = biome.slope[1]
			local mid = rng:NextNumber(biome.slope[1], biome.slope[2])
			straight(cur, 60, s, baseEnv, {noObst = true})
			noteShow(key, cur)
			straight(cur, 50, s, baseEnv, {noObst = true})
			local sight = string.match(key, "^sight:(%w+)$")
			local job = string.match(key, "^task:(%w+)$")
			if job then roadTask(job)
			elseif sight then special("sight", s, sight)
			elseif key == "Boulder" or key == "LogPile" then straight(cur, 150, mid, baseEnv, {barrier = key})
			elseif key == "Cabin" or key == "Truck" then straight(cur, 200, s, baseEnv, {stop = key})
			elseif key == "bridge" then straight(cur, 250, 3.5, baseEnv, {bridge = true})
			elseif key == "straight" then straight(cur, 300, mid, baseEnv)
			elseif key == "turn" then
				turn(cur, (if relYaw(cur) > 0 then -1 else 1) * rng:NextNumber(biome.turn[1], biome.turn[2]), rng:NextNumber(biome.radius[1], biome.radius[2]), s, baseEnv)
			else special(key, mid) end
		end

		if prevB and cur.dist < o.startDist + 1 then
			-- прошлый участок мог кончиться дорогой другой ширины (его строили до выбора режима)
			local n, w0, w1 = math.ceil(FADE / 13), (o :: any).startW or baseEnv.width, baseEnv.width
			for k = 1, n do piece(cur, 13, biome.slope[1], baseEnv, {noObst = true, width = w0 + (w1 - w0) * k / n, flare = (w1 - w0) / n / 2}) end
		else
			local w0 = (o :: any).startW or baseEnv.width
			if math.abs(w0 - baseEnv.width) > 1 then taper(cur, 60, w0, baseEnv.width, biome.slope[1], baseEnv) end
			straight(cur, 150, biome.slope[1], baseEnv, {noObst = true})
		end
		while cur.dist < endAt or #queue > 0 do
			if o.landmark and landmarkAt and cur.dist >= landmarkAt then landmark(o.landmark.Id) end
			if taskAt and cur.dist >= taskAt then roadTask((o :: any).task.Kind, (o :: any).task.Plan) end
			if #queue > 0 then
				local key = table.remove(queue, 1) :: string
				local off = relYaw(cur)
				if math.abs(off) > math.rad(if key == "fork" then 10 else 32) then turn(cur, -math.deg(off), 300, biome.slope[1], baseEnv, true) end
				if key == "fork" then
					noteShow(key, cur)
					fork(cur)
					break
				end
				showSeg(key)
				continue
			end
			-- стая волков на основной дороге (проверяем перед любым куском, чтобы не пропустить из-за развилки)
			if wolfAts[wolfIdx] and cur.dist >= wolfAts[wolfIdx] and not (landmarkAt and cur.dist > landmarkAt - 450) and not (taskAt and cur.dist > taskAt - 450) then
				wolfIdx += 1
				local wm = marker("WolfTrigger", flatCF(cur.P + Vector3.new(0, 3, 0), cur.yaw), Markers)
				tag(wm, "WolfTrigger")
			end
			if forksLeft > 0 and not taskAt and cur.dist >= nextFork and cur.dist < endAt - 1200 and not ownBuilt and next(own) then
				-- на развилке участок кончается: своя опасность местности должна встретиться раньше
				lastOwn = pickOwn(); lastKind = lastOwn
				nextOwn = cur.dist + rng:NextInteger(750, 1150) * K.gap
				special(lastOwn, biome.slope[1])
				continue
			elseif forksLeft > 0 and not taskAt and cur.dist >= nextFork and cur.dist < endAt - 1200 then
				forksLeft -= 1
				-- перед развилкой выравниваем курс, чтобы ветки не ушли в сторону
				local off = relYaw(cur)
				if math.abs(off) > math.rad(10) then turn(cur, -math.deg(off), 450, biome.slope[1], baseEnv) end
				fork(cur)
				break
			else
				local r = rng:NextNumber()
				local slope = rng:NextNumber(biome.slope[1], biome.slope[2])
				if cur.dist >= nextWall and cur.dist < endAt - 450 then
					nextWall = cur.dist + rng:NextInteger(850, 1350) * math.max(0.55, 1 - 0.3 * diff)
					straight(cur, 150, slope, baseEnv, {barrier = if biome.decor == "rocks" or biome.canyon or biome.noLogs or rng:NextNumber() < 0.6 then "Boulder" else "LogPile"})
					continue
				end
				if cur.dist >= nextRoad and cur.dist < endAt - 700 and not (landmarkAt and cur.dist > landmarkAt - 600) and not (taskAt and cur.dist > taskAt - 600) then
					local k = pickRoad()
					table.insert(recent, 1, k); recent[4] = nil
					special(k, slope)
					lastKind = k
					-- после неё передышка: обычный обрыв и крутой поворот не сразу
					nextRoad = cur.dist + rng:NextInteger(900, 1400) * K.gap - 150 * tools.level * K.gap
					nextDanger = math.max(nextDanger, cur.dist + 450 * K.danger); nextCorner = math.max(nextCorner, cur.dist + 350 / math.min(K.gap, 1)); nextOwn = math.max(nextOwn, cur.dist + 300)
					continue
				end
				local kind = pickSegment()
				local edge: string? = nil
				if cur.dist >= nextDanger then
					edge = if rng:NextNumber() < (if biome.ice then 0.25 else 0.45) then "hairpin" else "cliffside"
					kind = edge :: string
				end
				if cur.dist >= nextCorner then kind = if rng:NextNumber() < 0.35 then "zigzag" else "corner" end
				if kind == "corner" or kind == "zigzag" then nextCorner = cur.dist + (if o.index == 1 then rng:NextInteger(950, 1300) else rng:NextInteger(600, 950)) + (if kind == "zigzag" then 500 else 250); lastKind = kind end
				if cur.dist >= nextPass then kind = "pass" end
				if cur.dist >= nextOwn and next(own) then kind = pickOwn() end
				if edge and K.abyss > 1 and rng:NextNumber() < K.abyss - 1 then kind = edge :: string end -- Hard и Endless: обрыв реже уступает место другим кускам
				if own[kind] then nextOwn = cur.dist + (if o.index == 1 then rng:NextInteger(900, 1300) else rng:NextInteger(750, 1150)) * K.gap; lastOwn = kind; lastKind = kind end
				if o.index == 1 and cur.dist < o.startDist + 450 and kind ~= "sbend" and kind ~= "field" and kind ~= "sight" and kind ~= "arch" then kind = "basic" end
				if kind == "pass" then
					if cur.dist < nextPass - 600 then kind = "gates" else nextPass = cur.dist + rng:NextInteger(1800, 2600) end
				end -- сразу у старта обрыва нет
				if kind == "hairpin" or kind == "cliffside" then nextDanger = cur.dist + rng:NextInteger(700, 1150) * K.danger; lastKind = kind end
				if kind == "logs" then nextWall = math.max(nextWall, cur.dist + 800) end
				if kind ~= "basic" and cur.dist < endAt - (if kind == "zigzag" then 1100 elseif own[kind] or kind == "hairpin" or kind == "cliffside" or kind == "corner" or kind == "ridge" or kind == "logs" then 750 else 450) then
					special(kind, slope)
				elseif biome.bridges and r < biome.bridges * 0.5 then
					straight(cur, rng:NextInteger(2, 3) * 100, rng:NextNumber(3, 4), baseEnv, {bridge = true})
				elseif r < 0.5 then
					local len = rng:NextInteger(3, 6) * 50 -- длинных скучных прямых нет
					local extra: {[string]: any} = {}
					if cur.dist >= nextStop then
						extra.stop = if rng:NextNumber() < 0.5 then "Cabin" else "Truck"
						nextStop = cur.dist + rng:NextInteger(650, 900) * (1 + D.StopGapMul * soft)
					elseif rng:NextNumber() < barrierChance and o.index > 1 or (o.index == 1 and cur.dist > 900 and rng:NextNumber() < 0.2) then
						extra.barrier = if biome.decor == "rocks" or biome.canyon or biome.noLogs or rng:NextNumber() < 0.5 then "Boulder" else "LogPile"
					end
					straight(cur, len, slope, baseEnv, extra :: any)
				else
					local a = rng:NextNumber(biome.turn[1], biome.turn[2])
					local sign = if rng:NextNumber() < 0.5 then -1 else 1
					local ry = relYaw(cur)
					if ry > MAXYAW * 0.6 then sign = -1 elseif ry < -MAXYAW * 0.6 then sign = 1 end
					-- сильно ушли с курса: поворачиваем ровно на нужный угол
					if math.abs(ry) > MAXYAW then a = math.min(math.deg(math.abs(ry)) - 10, 60) end
					turn(cur, sign * a, rng:NextNumber(biome.radius[1], biome.radius[2]), math.min(slope, biome.slope[1] + 2), baseEnv)
				end
			end
		end
		if not forkRoads then
			if o.final then finish() end
			if o.final or (o :: any).camp ~= false then camp() else junction() end
		end
		---------------------------------------------------------------- рельеф, места и лес
		local tail = (o :: any).cursor ~= nil
		local reliefRoads: {Relief.Road} = {}
		for i, road in placeRoads do
			local rr: Relief.Road = {rows = road.rows, side = road.side}
			if i == 1 then
				rr.openStart = tail or o.continued
				rr.openEnd = not forkRoads
				if o.continued and not tail and (o :: any).afterCamp ~= false then rr.startW = 170 end -- начинаемся на выезде из лагеря
				if not rr.openStart then
					-- старт: за спиной поляна со склонами вокруг
					rr.rows = table.clone(road.rows)
					local back = -CFrame.Angles(0, yaw0, 0).LookVector
					table.insert(rr.rows, 1, {p = o.origin + back * 230, dist = o.startDist - 230, w = 180, fill = true})
					rr.rows[2] = {p = o.origin, dist = o.startDist, w = 180, up = Vector3.yAxis}
				end
			else
				rr.openEnd = true
			end
			table.insert(reliefRoads, rr)
		end
		for _, r in extraRoads do table.insert(reliefRoads, r) end
		-- невыбранная дорога развилки кончается: за ней не пустота, а снежное поле с горами
		for _, c in (o :: any).deadEnds or {} do
			local f = CFrame.Angles(0, c.yaw, 0).LookVector
			table.insert(reliefRoads, {openStart = true, rows = {{p = c.P, dist = c.dist, w = baseEnv.width, fill = true}, {p = c.P + f * 90, dist = c.dist + 90, w = baseEnv.width, fill = true}}})
		end
		local relief = Relief.new({roads = reliefRoads, rng = rng, biome = biome.Id, steep = biome.steep or (if biome.ice then Enum.Material.Glacier else Enum.Material.Slate), cancelled = o.cancelled,
			ground = biome.ground, patch = biome.patch, from = if prevB then {p = o.origin, ground = prevB.ground or Enum.Material.Snow, patch = prevB.patch} else nil,
			budget = if o.continued then nil else Config.Relief.StartBudget})
		for _, f in stopPads do table.insert(relief.flats, f) end
		local places = PlaceGen.build({
			rng = rng, roads = placeRoads, folder = folder, persist = Obst, stops = Stops, relief = relief, stage = stageIdx, crate = crate, yards = yards, block = landmarkSpan, blocks = taskSpans, biome = biome.Id, show = if show then show.places else nil,
			margin = Config.Places.EndMargin + (if o.final then 160 else 0),
		})
		local terrainBlocks = relief.build()
		-- своё зерно: обстановка не сдвигает остальную трассу
		local yardRng = Random.new(seed + stageIdx * 7919)
		local used: {{p: Vector3, r: number}} = {}
		for _, yard in yards do
			if o.cancelled and o.cancelled() then break end
			for _, u in Clutter.dress(yard, yardRng, relief.ground) do table.insert(used, u) end
			-- роща за постройкой и по бокам: вход и дорога остаются открыты
			for _ = 1, yardRng:NextInteger(Config.Forest.Grove[1], Config.Forest.Grove[2]) do
				local a = yardRng:NextNumber(-0.35, math.pi + 0.35)
				local away = yardRng:NextNumber(1, 1.9)
				local p = yard.cf * Vector3.new(math.cos(a) * (yard.hx + 22) * away, 0, math.sin(a) * (yard.hz + 22) * away)
				table.insert(decorQueue, {p = p, env = baseEnv})
			end
			task.wait()
		end
		for _, m in places do PlaceGen.dig(m); m.Parent = folder end
		if landmarkModel then landmarkModel.Parent = folder end
		for _, f in afterRelief do
			if o.cancelled and o.cancelled() then break end
			f()
		end
		for _, m in taskModels do m.Parent = folder; tag(m, "RoadTask") end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {workspace.Terrain}
		local clock, budget = os.clock(), if o.continued then Config.Relief.Budget else Config.Relief.StartBudget
		-- у границы деревья и камни двух местностей стоят вперемешку: чем дальше от неё, тем меньше чужих
		local nextB = if o.nextBiome and o.nextBiome ~= biome.Id then TrackGen.BIOMES[o.nextBiome] else nil
		local mix = Random.new(seed + stageIdx * 131)
		local prevEnv, nextEnv = table.clone(baseEnv), table.clone(baseEnv)
		if prevB then prevEnv.decor = prevB.decor end
		if nextB then nextEnv.decor = nextB.decor end
		for _, d in decorQueue do
			if o.cancelled and o.cancelled() then break end
			if prevB and mix:NextNumber() > (d.p - o.origin).Magnitude / 300 + 0.15 then d.env = prevEnv
			elseif nextB and not forkRoads and mix:NextNumber() * 0.5 > (d.p - cur.P).Magnitude / 260 + 0.08 then d.env = nextEnv end
			local y = relief.ground(d.p.X, d.p.Z)
			local big = d.env.decor == "cliffs"
			local clear = y ~= nil
			if clear then
				for _, f in relief.flats do
					local lp = f.cf:PointToObjectSpace(Vector3.new(d.p.X, f.cf.Position.Y, d.p.Z))
					local mg = if big then 22 else 14
					if math.abs(lp.X) < f.hx + mg and math.abs(lp.Z) < f.hz + mg then clear = false break end
				end
			end
			if clear then
				-- на отвесных местах ничего не растёт
				local a, b = relief.ground(d.p.X + 6, d.p.Z), relief.ground(d.p.X, d.p.Z + 6)
				local tilt = if a and b then math.max(math.abs(a - y :: number), math.abs(b - y :: number)) / 6 else 0
				if tilt < 1.1 then
					-- не на вещах двора и не на тропинке ко входу
					for _, u in used do
						if (u.p.X - d.p.X) ^ 2 + (u.p.Z - d.p.Z) ^ 2 < (u.r + 3.5) ^ 2 then clear = false break end
					end
					for _, q in yards do
						local lp = q.L:PointToObjectSpace(d.p)
						if math.abs(lp.X) < 9 and lp.Z < 0 and lp.Z > -60 then clear = false break end
					end
					local hit = if clear then workspace:Raycast(Vector3.new(d.p.X, (y :: number) + 30, d.p.Z), Vector3.new(0, -60, 0), rp) else nil
					if hit then decorAt(hit.Position - Vector3.new(0, 0.2 + tilt * 1.6, 0), d.env) end
				end
			end
			if os.clock() - clock > budget then task.wait(); clock = os.clock() end
		end
		folder:SetAttribute("Places", #places) -- участок готов
		if forkRoads then
			-- участок не закончен: RunManager ждёт, куда свернут сани, и достраивает его (o.cursor)
			local left = table.move(wolfAts, wolfIdx, #wolfAts, 1, {})
			-- участок показа бывает длиннее заказанного: конец — всегда за развилкой
			local goal = o.startDist + o.length
			if show then goal = math.max(goal, cur.dist + 1300) end
			return {
				folder = folder, index = stageIdx, biome = biome, startCF = startCF, checkpoints = checkpoints, spine = spine, sideRoads = sideRoads,
				startDist = o.startDist, endDist = goal, parking = parking, final = false, terrain = terrainBlocks,
				endPos = cur.P, endYaw = cur.yaw, shows = shows, fork = {roads = forkRoads, wolfAts = left, endAt = goal}, roadSpans = roadSpans,
			}
		end

		table.sort(checkpoints, function(a, b) return a.dist < b.dist end)
		folder:SetAttribute("Length", cur.dist - o.startDist)
		return {
			folder = folder, index = stageIdx, biome = biome, startCF = startCF, checkpoints = checkpoints, spine = spine, sideRoads = sideRoads,
			startDist = o.startDist, endDist = cur.dist, endTrigger = endTrigger, parking = parking, final = o.final, terrain = terrainBlocks, landmark = landmarkSpan, roadSpans = roadSpans,
			endPos = cur.P, endYaw = cur.yaw, campCF = campCF, endW = endW, shows = shows,
		}
	end

	return G
end

return TrackGen
