--!strict
-- Какой быть каждой преграде: порядок по дороге, дом, тропа, звери и находка (строит TaskGen, порядок ведёт RunManager).
-- Порядок преград один и тот же в каждом забеге, а всё остальное другое. Номер забега (spin, растёт с каждой поездкой хозяина)
-- и номер преграды дают место в кругу: внутри одного забега тропа, звери и находка не повторяются, а в следующем у той же
-- преграды всё уже другое.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local Sites = {}

-- 12, 24, 36… км. Дальше (без полюса) — по кругу
Sites.ORDER = { "Tunnel", "PowerGate", "SnowDam", "Drawbridge", "BrokenBridge", "IceWall", "PowerGate", "Drawbridge" }
Sites.COLD = { IceWall = true, SnowDam = true } :: {[string]: boolean} -- в жарких местах их не бывает: ждут следующего участка

---------------------------------------------------------------- дома
-- Fill — чем обставить (виды мест из PlaceGen: своя добыча и своё дело по E), At — где стоит на поляне (вход к тропе, -Z),
-- Say — как дом зовётся в подсказке, Stock — где лежит нужная вещь, если не во дворе (от дома), Crate — ещё ящик во дворе,
-- Cold — не для жары, Lake — озеро за домом, Near — что стоит вокруг: {модель, x, z, поворот, размер, столкновение}
export type House = { Id: string, Model: string?, Fill: string?, Say: string, At: CFrame, Stock: {CFrame}?, Crate: boolean?, Cold: boolean?, Lake: boolean?, Near: {{any}}? }
Sites.HOUSES = {
	Tunnel = {
		{ Id = "Hut", Model = "HunterHut", Fill = "Hut", Say = "the hunter's hut", At = CFrame.new(-12, 0, 8), Crate = true, Lake = true,
			Stock = { CFrame.new(8, 0.8, 3), CFrame.new(-5, 0.8, -3), CFrame.new(3, 0.8, 3) },
			Near = { {"Woodpile", 12, 14, -0.4, 1, 0.85}, {"LogFallen", -35, -12, 0.6, 1, 0.8} } },
		{ Id = "Mine", Model = "MineGate", Fill = "Mine", Say = "the old mine", At = CFrame.new(0, 0, 12), Crate = true,
			Stock = { CFrame.new(5, 0.3, 3), CFrame.new(-4.5, 0.3, 4), CFrame.new(12, 0, -19) },
			Near = { {"MineCart", 26, -17, 0.7, 1, 0}, {"StoneA", 36, -4, 1, 1.1, 0.8}, {"StoneC", -36, -2, 2, 1, 0.8} } },
		{ Id = "Plane", Model = "CrashedPlane", Fill = "Plane", Say = "the crashed plane", At = CFrame.new(0, 0, 12),
			Stock = { CFrame.new(-13, 0, -20), CFrame.new(-6, 0, 6), CFrame.new(16, 0, -14) },
			Near = { {"FirBroken", -34, -8, 1.2, 1, 0}, {"LogFallen", 33, -14, 2, 1, 0.8}, {"BarrelRust", 22, -20, 0, 1, 0.8} } },
	},
	PowerGate = {
		{ Id = "Radio", Model = "RadioShack", Say = "the radio shack", At = CFrame.new(6, 0, 10), Near = { {"FuelDepot", -26, 14, 0.5, 1, 0.8} } },
		{ Id = "Gas", Model = "GasStation", Fill = "Gas", Say = "the gas station", At = CFrame.new(0, 0, 13), Crate = true,
			Near = { {"CarBuried", 32, -14, 0.8, 1, 0}, {"TireStack", -32, -8, 0, 1, 0.8} } },
		{ Id = "Clock", Model = "ClockTower", Fill = "ClockTower", Say = "the clock tower", At = CFrame.new(0, 0, 12), Crate = true,
			Near = { {"GearStack", 33, -6, 0.8, 0.8, 0.7}, {"PipeStack", -34, 4, 0.4, 0.7, 0.7} } },
		{ Id = "Mush", Model = "MushHouse", Fill = "MushHouse", Say = "the mushroom house", At = CFrame.new(0, 0, 18), Crate = true,
			Near = { {"MushC", 32, -10, 0.8, 0.9, 0.3}, {"MushC", -34, 0, 2.4, 1.1, 0.3} } },
	},
	SnowDam = {
		{ Id = "Tower", Model = "Watchtower", Fill = "Tower", Say = "the watchtower", At = CFrame.new(-8, 0, 12), Crate = true,
			Near = { {"Woodshed", 24, 12, -0.4, 1, 0.85}, {"SnowFence", -34, -8, 1.3, 1, 0.8} } },
		{ Id = "Ship", Model = "FrozenShip", Fill = "Ship", Say = "the frozen ship", At = CFrame.new(0, 0, 13), Cold = true,
			Near = { {"IceSpireC", -36, -14, 0.5, 0.6, 0.7}, {"PressureRidge", 30, -20, 0.9, 0.6, 0.8} } },
		{ Id = "Temple", Model = "MountainTemple", Fill = "Temple", Say = "the mountain temple", At = CFrame.new(0, 0, 12), Crate = true,
			Near = { {"PineS", -32, -12, 0, 1.2, 0.2}, {"PineS", 33, -2, 1, 1, 0.2}, {"StoneC", -33, 8, 2, 1, 0.8} } },
	},
	Drawbridge = {
		{ Id = "Quarry", Say = "the quarry", At = CFrame.new(0, 0, 0), Crate = true,
			Near = { {"MineCart", 14, 6, 0.7, 1, 0}, {"OreLift", -16, 14, 0.4, 1, 0}, {"StoneC", 32, 24, 1, 1.2, 0.8}, {"StoneA", 16, 34, 2, 1.4, 0.8}, {"StoneC", -8, 36, 3, 1.3, 0.8}, {"StoneA", -32, 26, 4, 1.2, 0.8}, {"StoneC", -36, 2, 5, 1.1, 0.8} } },
		{ Id = "Dig", Model = "DigSite", Fill = "DigSite", Say = "the mammoth dig", At = CFrame.new(0, 0, 10),
			Near = { {"BonePile", -34, -10, 0.4, 1, 0.7}, {"StoneA", 38, -3, 1, 1, 0.8} } },
		{ Id = "Cave", Model = "IceCave", Fill = "Cave", Say = "the ice cave", At = CFrame.new(0, 0, 15), Crate = true, Cold = true,
			Near = { {"IceSpireC", 39, -3, 1, 0.6, 0.7}, {"GlowCrystal", -32, -8, 0, 0.7, 0.7} } },
		{ Id = "Airdrop", Model = "Airdrop", Fill = "Airdrop", Say = "the airdrop", At = CFrame.new(-4, 0, 6),
			Near = { {"ExpeditionTent", 22, 18, -0.5, 1, 0}, {"StoneC", -34, 4, 1, 1.2, 0.8}, {"StoneA", -26, 30, 2, 1.2, 0.8} } },
	},
	BrokenBridge = {
		{ Id = "Sawmill", Model = "Sawmill", Fill = "Sawmill", Say = "the sawmill", At = CFrame.new(-4, 0, 14), Near = { {"PlankPile", 32, -2, 0.7, 1.1, 0.8} } },
		{ Id = "Lodge", Model = "TrapperLodge", Fill = "Lodge", Say = "the trapper's lodge", At = CFrame.new(0, 0, 24), Crate = true,
			Near = { {"DogKennel", -35, 2, 1.57, 1, 0}, {"PlankPile", 33, -4, 0.3, 1, 0.8} } },
		{ Id = "Burnt", Model = "BurntHall", Fill = "BurntHall", Say = "the burnt hall", At = CFrame.new(0, 0, 26), Crate = true,
			Near = { {"CharStump", -30, -10, 0.9, 1, 0.7}, {"CharStump", 36, 5, 2, 1.2, 0.7}, {"PlankPile", 36, -7, 0.3, 1, 0.8} } },
	},
	IceWall = {
		{ Id = "Bath", Model = "Bathhouse", Fill = "Bathhouse", Say = "the bathhouse", At = CFrame.new(0, 0, 14), Crate = true,
			Near = { {"Woodpile", 32, -6, 0.6, 1.1, 0.85}, {"Snowman", -34, -6, 0.6, 0.8, 0.6} } },
		{ Id = "Cabin", Model = "CampCabin", Say = "the woodcutter's cabin", At = CFrame.new(-10, 0, 10),
			Near = { {"Woodshed", 20, 10, -0.3, 1, 0}, {"ChopBlock", 12, -4, 0, 1, 0.8}, {"LogFallen", -34, -8, 1, 1.1, 0.8} } },
		{ Id = "Workshop", Model = "SantaWorkshop", Fill = "Workshop", Say = "Santa's workshop", At = CFrame.new(0, 0, 12), Crate = true,
			Near = { {"CandyCane", -36, -22, 0.4, 0.6, 0.2}, {"CandyCane", 37, -20, 2.6, 0.6, 0.2}, {"Snowman", 30, -2, -0.6, 0.8, 0.6} } },
	},
} :: {[string]: {House}}

---------------------------------------------------------------- тропы
-- шаги по порядку: T — поворот (плюс — вперёд по ходу дороги), G — прямо столько studs, S — уклон (минус — в гору),
-- Fire — костёр, Do — чем кусок опасен: Traps, Holes, Roll; Rope — верёвочный мост такой длины; Tent — привал.
-- Lamps — фонари вдоль тропы (к воротам без тока столбы ставятся всегда), Line — чем обставлены края: {модель, шаг, размер, столкновение, свет}
export type Step = { T: number?, G: number?, S: number?, Fire: boolean?, Do: string?, Rope: number?, Tent: boolean? }
export type Trail = { Id: string, Lamps: boolean?, Line: {any}?, Steps: {Step} }
Sites.TRAILS = {
	{ Id = "Lamps", Lamps = true, Steps = { { G = 62 }, { T = -27 }, { G = 58, Fire = true }, { T = 60 }, { G = 86, Fire = true }, { T = -43 }, { G = 70, Fire = true } } },
	{ Id = "Traps", Line = { "FenceBroken", 52, 0.9, 0.7 },
		Steps = { { G = 56 }, { T = 32 }, { G = 72, Do = "Traps", Fire = true }, { T = -58 }, { G = 84, Do = "Traps", Fire = true }, { T = 26 }, { G = 50 } } },
	{ Id = "Rope", Line = { "RocksSnow", 44, 1.4, 0.7 },
		Steps = { { G = 76 }, { T = -18 }, { G = 44, Fire = true }, { Rope = 60 }, { G = 44, Fire = true }, { T = 30 }, { G = 60 } } },
	{ Id = "Climb", Line = { "SnowFence", 34, 1, 0.8 },
		Steps = { { G = 46 }, { T = 44, S = -2 }, { G = 66, S = -5, Fire = true }, { T = -84, S = -5 }, { G = 84, S = -6, Fire = true }, { T = 48, S = -5 }, { G = 50, S = -3 }, { G = 30, S = 0, Fire = true } } },
	{ Id = "Stream", Line = { "DriftB", 36, 0.9 },
		Steps = { { G = 50 }, { T = -36, Do = "Ice" }, { G = 76, Do = "Holes", Fire = true }, { T = 62, Do = "Ice" }, { G = 80, Do = "Holes", Fire = true }, { T = -30, Do = "Ice" }, { G = 46 } } },
	{ Id = "Stones", Line = { "BoulderB", 58, 0.9, 0.8 },
		Steps = { { G = 70 }, { T = 16 }, { G = 40, Fire = true }, { G = 132, Do = "Roll" }, { T = -34 }, { G = 64, Fire = true } } },
	{ Id = "Camp", Line = { "DriftWall", 78, 0.9 },
		Steps = { { G = 64 }, { T = -20 }, { G = 70 }, { T = 42 }, { G = 100, Tent = true }, { T = -26 }, { G = 60, Fire = true } } },
	{ Id = "Glow", Line = { "GlowCrystal", 30, 0.55, 0.7, Color3.fromRGB(110, 225, 255) },
		Steps = { { G = 54 }, { T = 26 }, { G = 48 }, { T = -52 }, { G = 58, Fire = true }, { T = 52 }, { G = 58 }, { T = -26 }, { G = 48, Fire = true } } },
} :: {Trail}

---------------------------------------------------------------- звери и находки
-- кто живёт у поляны. Quiet — никого. В жаре белых зверей нет (HOT)
Sites.MOBS = { "Wolves", "Husky", "PolarBear", "Seal", "Yeti", "Fox", "IceGolem", "Quiet" }
local HOT = { PolarBear = "LavaSlime", Yeti = "LavaSlime", IceGolem = "LavaSlime", Seal = "Fox", Husky = "Fox" } :: {[string]: string}
-- просыпается, только когда подошли: иначе с поляны его не миновать
Sites.NEAR = { Yeti = 44, IceGolem = 40 } :: {[string]: number}
-- что лежит у звериного логова. Part — деталь саней
Sites.FINDS = { {"Part"}, {"Shotgun", "Ammo"}, {"FuelCan", "FuelCan"}, {"Honey", "Chocolate", "Tea"}, {"Battery", "EnergyBar"}, {"LeverRifle", "Ammo"}, {"Dynamite", "Dynamite"}, {"Crossbow", "Canteen"} }

---------------------------------------------------------------- выбор
export type Plan = { House: House, Trail: Trail, Mob: string, Find: {string} }

function Sites.kindAt(mark: number): string return Sites.ORDER[(mark - 1) % #Sites.ORDER + 1] end

-- на каком метре преграда номер mark. Последняя перед полюсом — чуть раньше: на 96-м км уже его участок
function Sites.meters(mark: number, endless: boolean): number
	local at = mark * Config.Tasks.EveryKm * 1000
	return if not endless and mark == #Sites.ORDER then at - Config.Tasks.LastEarly else at
end

local function ring<T>(list: {T}, k: number): T return list[k % #list + 1] end
local function byId(list: {any}, id: string?): any
	for _, d in list do if d.Id == id then return d end end
	return nil
end

-- want — заказ для проверок: "дом:тропа:зверь", любую часть можно пропустить
function Sites.plan(kind: string, mark: number, spin: number, biome: string?, hot: boolean?, want: string?): Plan
	local ask = string.split(want or "", ":")
	local list = Sites.HOUSES[kind]
	local at = mark - 1
	-- у второй такой же преграды в забеге дом из другой половины списка
	local again = 0
	for k = 1, at % #Sites.ORDER do if Sites.ORDER[k] == kind then again += 1 end end
	local h = spin + at // #Sites.ORDER + again * math.max(1, #list // 2)
	local house: House? = nil
	for k = 0, #list - 1 do
		local d = ring(list, h + k)
		-- своя постройка местности и так стоит на этом участке
		local own = d.Fill and (Config.Places.Types :: any)[d.Fill]
		if (hot and d.Cold) or (biome and own and own.Biome == biome) then continue end
		house = d
		break
	end
	local mob = ring(Sites.MOBS, at + spin * 5)
	if table.find(Sites.MOBS, ask[3]) then mob = ask[3] end
	if hot then mob = HOT[mob] or mob end
	return {
		House = byId(list, ask[1]) or house or list[1],
		Trail = byId(Sites.TRAILS, ask[2]) or ring(Sites.TRAILS, at + spin * 3),
		Mob = mob,
		Find = ring(Sites.FINDS, at + spin * 7),
	}
end

return Sites
