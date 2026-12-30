--!strict
-- Что показывает админка: вкладки и строки. Окно (AdminUI) рисует список, сервер (AdminService) по нему же проверяет команды.
-- Do: Biome — новая дорога в этой местности; Seg — кусок дороги (TrackGen.showSeg); Place — место у дороги (PlaceGen);
-- Mark — большое место; Camp, Pole — лагерь и полюс; Beast, Wolves, Crows, Deer — звери; Event — событие; Tool — инструмент;
-- Item — предмет в руки; Part — деталь на сани; Role, Skin, Class — роль саней, раскраска, роль игрока на этот забег.
-- Вкладки «Предметы», «Детали» и «Вид» собираются из Config сами: новая вещь попадает сюда без правки списка.
-- Levels — у куска дороги есть трудность 1…3 (кнопки на плитке); To — метка вещи, к которой подвести игрока.
-- Acts — маленькие кнопки на плитке: {команда, подпись}. Any — можно построить в любой местности. Group — подзаголовок.
local Config = require(script.Parent.Config)
export type Item = { Id: string, Name: string, Text: string, Do: string, Arg: string?, Biome: string?, Biomes: {string}?, Segs: {string}?,
	Icon: string?, Group: string?, Any: boolean?, Acts: {{string}}?, Short: string?, Levels: boolean?, To: string? }
export type Tab = { Id: string, Name: string, Icon: string, Items: {Item} }

local function row(kind: string, id: string, name: string, text: string, more: {[string]: any}?): Item
	local it: any = { Id = id, Name = name, Text = text, Do = kind, Arg = id }
	for k, v in more or {} do it[k] = v end
	return it
end

-- русские подписи: в Config тексты для игроков английские. Нет подписи — берётся текст из Config
local RU: {[string]: string} = {
	Pickaxe = "Кирка: камни", Axe = "Топор: деревья", Shovel = "Лопата: лёд с полозьев", Torch = "Факел: пугает волков",
	Food = "Горячий суп", Fish = "Рыба", Beans = "Фасоль", Cocoa = "Какао", Chocolate = "Шоколад", Coffee = "Кофе: быстрее бег", Tea = "Термос чая", Bread = "Хлеб",
	CanStew = "Тушёнка", CanFish = "Рыбные консервы", CanPeas = "Горошек", CanPeach = "Персики", Sausages = "Сосиски", Apple = "Яблоко", Honey = "Мёд: холод слабее",
	EnergyBar = "Батончик: быстрее бег", Canteen = "Фляга с горячим", Meat = "Мясо: любят волки", ColdWater = "Холодная вода: от жары", IcePop = "Мороженое: от жары", Watermelon = "Арбуз: от жары",
	GingerMan = "Пряничный человечек", Donut = "Пончик", SweetCupcake = "Кекс", CottonCandy = "Сладкая вата: быстрый бег", HotChoco = "Горячий шоколад",
	HeartCore = "Каменное сердце титана", BunkerNote = "Листок с кодом ближайшего бункера", Firewood = "Дрова: костёр", FuelCan = "Канистра", Battery = "Батарея", Stone = "Камень: на весы", Planks = "Доски: для моста",
	GiftRed = "Красный подарок", GiftBlue = "Синий подарок", GiftGold = "Золотой подарок",
	GiftBig = "Огромный подарок: внутри 3", GiftHop = "Прыгучий подарок", GiftCozy = "Тёплый подарок", GiftBoom = "Подарок-фейерверк", Medkit = "Аптечка: вернуть друга или жизнь",
	StickyGum = "Жвачка: чинит сани", FizzBottle = "Газировка: любой мотор", Ammo = "Патроны", Dynamite = "Динамит", GumBomb = "Жвачная бомба", GumBlaster = "Жвачный автомат",
	Pistol = "Пистолет", Shotgun = "Дробовик", Revolver = "Револьвер", Rifle = "Охотничья винтовка", SMG = "Пистолет-пулемёт", Marksman = "Снайперская винтовка",
	LeverRifle = "Рычажная винтовка", Crossbow = "Арбалет", FlareGun = "Ракетница",
	RunnersSteel = "Стальные полозья: +10% скорости", Skis = "Широкие лыжи: глубокий снег", Spikes = "Шипы: не скользят", Tracks = "Гусеницы: через завалы", Hover = "Воздушная подушка",
	DonutWheels = "Колёса-пончики", Sail = "Парус", Reindeer = "Упряжка оленей", Huskies = "Упряжка хаски", Boiler = "Паровой котёл: дрова", Jet = "Турбина", Propeller = "Пропеллер",
	EMotor = "Электромотор", Rockets = "Ракеты: рывок", RunWheel = "Беличье колесо", SodaGeyser = "Содовый гейзер", MagmaEngine = "Мотор «Сердце вулкана»", MagmaMaw = "Броня «Пасть»",
	GumTurret = "Жвачная турель", CandyMagnet = "Два магнита", Plow = "Плуг", WolfGuard = "Щиты от волков", Canopy = "Крыша", Stove = "Печка", Trailer = "Прицеп", Lanterns = "Фонари",
	Rider = "Без бонуса", Mechanic = "Аварии слабее", Lumberjack = "Рубит вдвое быстрее", Scavenger = "Больше лома из ящиков", Cook = "Еда греет сильнее", Hunter = "Сильнее выстрелы",
	Firekeeper = "Греется вдвое быстрее", Scout = "Быстрее ходит", Pyro = "Q: салют светит и пугает зверей", ["Role:Chime"] = "Раз в минуту рывок и тепло", Stuntman = "Аварии и падения слабее",
	["Role:Basic"] = "Простые сани", ["Role:Grip"] = "Сцепление и руль", ["Role:Warm"] = "Тепло всем", ["Role:Hauler"] = "Груз почти не мешает", ["Role:Tough"] = "Крепкие детали", ["Role:Swift"] = "Быстрее на 12%, детали слабее",
}
-- строки из таблицы Config: порядок задаёт groups, внутри группы — по названию
local function made(kind: string, from: {[string]: any}, groups: {string}, groupOf: (string, any) -> string, acts: {{string}}?): {Item}
	local list = {}
	for id, def in from do
		if type(def) == "table" and def.Title then
			table.insert(list, row(kind, id, def.Title, RU[id] or def.Text or "", { Icon = def.Icon, Group = groupOf(id, def), Acts = acts }))
		end
	end
	local place = {}
	for i, g in groups do place[g] = i end
	table.sort(list, function(a, b)
		local x, y = place[a.Group :: string] or 99, place[b.Group :: string] or 99
		return if x ~= y then x < y else a.Name < b.Name
	end)
	return list
end
local ITEM_GROUPS = {"Оружие", "Инструменты", "Топливо и материалы", "Еда и питьё", "Подарки"}
local SLOT = { Engine = "Моторы и упряжки", Runners = "Полозья", Front = "Спереди", Sides = "По бокам", Top = "Крыша", Rear = "Сзади", Hitch = "Прицеп", Lights = "Свет" } :: {[string]: string}
local looks: {Item} = {}
for _, r in Config.SledRoles do table.insert(looks, row("Role", r.Id, r.Title, RU["Role:" .. r.Id] or r.Text, { Id = "Role:" .. r.Id, Icon = r.Icon, Group = "Роль саней" })) end
for _, r in Config.Classes do table.insert(looks, row("Class", r.Id, r.Title, RU[r.Id] or r.Text, { Id = "Class:" .. r.Id, Icon = r.Icon, Group = "Роль игрока" })) end
for _, r in Config.Skins do table.insert(looks, row("Skin", r.Id, r.Title, "Раскраска саней", { Id = "Skin:" .. r.Id, Icon = "🛷", Group = "Раскраска" })) end

local List: {Tab} = {
	{ Id = "Tools", Name = "Главное", Icon = "⚙", Items = {
		row("Tool", "god", "God Mode", "Не умираешь и не мёрзнешь", { Icon = "🛡", Group = "Игроки" }),
		row("Tool", "guide", "Tutorial", "Обучение новичка, вкл/выкл", { Icon = "💡", Group = "Игроки" }),
		row("Tool", "paint", "Painted UI", "Рисованный интерфейс, у себя", { Icon = "🎛", Group = "Игроки" }), -- сервер не нужен, см. AdminUI
		row("Tool", "over", "Run Over Screen", "Итоги проигрыша, посмотреть у себя", { Icon = "❄", Group = "Игроки" }), -- тоже у себя (EndFX)
		row("Tool", "won", "Victory Screen", "Итоги победы, посмотреть у себя", { Icon = "★", Group = "Игроки" }),
		row("Tool", "heal", "Heal Everyone", "Здоровье, тепло и жизни всем: выбывшие возвращаются", { Icon = "🔥", Group = "Игроки" }),
		row("Tool", "sled", "To the Sled", "Перенести меня к саням", { Icon = "🛷", Group = "Игроки" }),
		row("Tool", "gather", "Everyone to Me", "Собрать игроков рядом", { Icon = "🤸", Group = "Игроки" }),
		row("Tool", "scrap", "+100 Scrap", "Лом команде", { Icon = "⚙", Group = "Игроки" }),
		row("Tool", "flakes", "+100 Snowflakes", "Снежинки мне, насовсем", { Icon = "❄", Group = "Игроки" }),
		row("Tool", "build", "Build Sled", "Собрать сани целиком", { Icon = "🔧", Group = "Сани" }),
		row("Tool", "fix", "Fix Sled", "Починить все детали", { Icon = "✨", Group = "Сани" }),
		row("Tool", "fuel", "Full Tank", "Полный бак мотора", { Icon = "⛽", Group = "Сани" }),
		row("Tool", "hit", "Hit Sled", "Удар: детали гнутся и летят", { Icon = "💥", Group = "Сани" }),
		row("Tool", "strip", "Remove Parts", "Снять всё навесное", { Icon = "❌", Group = "Сани" }),
		row("Tool", "morning", "Morning", "Утро, 8:00", { Icon = "☀", Group = "Мир" }),
		row("Tool", "day", "Day", "День, 12:00", { Icon = "☀", Group = "Мир" }),
		row("Tool", "evening", "Evening", "Вечер, 18:00", { Icon = "🌙", Group = "Мир" }),
		row("Tool", "night", "Night", "Ночь, 22:00", { Icon = "🌙", Group = "Мир" }),
		row("Tool", "calm", "Stop Event", "Остановить событие", { Icon = "❌", Group = "Мир" }),
		row("Tool", "clear", "Clear Animals", "Убрать всех зверей", { Icon = "🐺", Group = "Мир" }),
		row("Tool", "clean", "Clear Items", "Убрать вещи, что валяются рядом", { Icon = "📦", Group = "Мир" }),
		row("Mode", "mode", "Run Mode", "Режим: лёгкий, средний, трудный, без конца", { Icon = "🎿", Group = "Мир", Acts = { {"Easy", "Л"}, {"Medium", "С"}, {"Hard", "Т"}, {"Endless", "Б"} } }),
		row("Tool", "restart", "New Run", "Обычный забег заново", { Icon = "🚀", Group = "Мир" }),
	} },
	{ Id = "Items", Name = "Предметы", Icon = "🎒", Items = made("Item", Config.Cargo.Items :: any, ITEM_GROUPS, function(_, d)
		return if d.Gun or d.Fuse or d.Rounds then ITEM_GROUPS[1] elseif d.Breaks or d.Clear or d.WolfFear then ITEM_GROUPS[2] elseif d.Warmth or d.Cool or d.Medkit then ITEM_GROUPS[4] elseif d.Gift then ITEM_GROUPS[5] else ITEM_GROUPS[3]
	end, { {"many", "×5"} }) },
	{ Id = "Parts", Name = "Детали саней", Icon = "🔧", Items = made("Part", Config.Parts :: any, { SLOT.Engine, SLOT.Runners, SLOT.Front, SLOT.Sides, SLOT.Top, SLOT.Rear, SLOT.Hitch, SLOT.Lights }, function(_, d)
		return SLOT[d.Slot] or d.Slot
	end, { {"hand", "В руки"} }) },
	{ Id = "Look", Name = "Роли и вид", Icon = "🛷", Items = looks },
	{ Id = "Biomes", Name = "Биомы", Icon = "🌲", Items = {
		row("Biome", "Forest", "Pine Forest", "Сосновый лес", { Segs = {"detour", "logroll"} }),
		row("Biome", "Taiga", "Deep Taiga", "Глухая тайга", { Segs = {"traps", "detour"} }),
		row("Biome", "Frozen", "Frozen River", "Замёрзшая река, скользко", { Segs = {"holes"} }),
		row("Biome", "Canyon", "Canyon", "Каньон с мостами", { Segs = {"rope", "shelf"} }),
		row("Biome", "Rocky", "Rocky Pass", "Скалистый перевал", { Segs = {"shelf", "rockroll"} }),
		row("Biome", "Glacier", "Crystal Glacier", "Ледник с кристаллами", { Segs = {"crevasse", "arch", "sight:IceGeode"} }),
		row("Biome", "Volcano", "Ash Volcano", "Вулкан, пепел и лава", { Segs = {"lava", "geysers", "arch", "sight:LavaPool", "sight:LavaVent"} }),
		row("Biome", "Burnt", "Burnt Forest", "Сгоревший лес", { Segs = {"fire", "detour", "sight:BurntCabin"} }),
		row("Biome", "Bones", "Mammoth Graveyard", "Кладбище мамонтов", { Segs = {"tar", "arch", "sight:MammothSkull", "sight:MammothFrozen"} }),
		row("Biome", "Candy", "Candy Valley", "Конфетная долина", { Segs = {"gumroll", "arch", "sight:CakeHouse", "sight:ChocoFountain", "choco", "sight:GumMachine", "sight:SundaePeak", "sight:GingerHouse", "hammers"} }),
		row("Biome", "Springs", "Hot Springs", "Горячие источники: жарко", { Segs = {"boil", "geysers", "arch", "sight:SpringPool"} }),
		row("Biome", "Mushroom", "Glowcap Forest", "Грибной лес", { Segs = {"spores", "detour", "arch", "sight:MushRing"} }),
		row("Biome", "Clockwork", "Clockwork Works", "Часовой завод", { Segs = {"presses", "gearroll", "arch", "sight:ToyTrain"} }),
	} },
	{ Id = "Animals", Name = "Звери", Icon = "🐺", Items = {
		row("Wolves", "pack", "Wolves", "Стая волков у дороги"),
		row("Wolves", "alpha", "Alpha Wolf", "Стая с вожаком"),
		row("Beast", "PolarBear", "Polar Bear", "Белый медведь"),
		row("Beast", "Yeti", "Yeti", "Кидает снежки, крадёт деталь"),
		row("Beast", "IceGolem", "Ice Golem", "Ледяной голем, бросает лёд"),
		row("Beast", "LavaSlime", "Lava Slime", "Лавовый слизень"),
		row("Beast", "Fox", "Fox", "Лиса"),
		row("Beast", "Husky", "Husky", "Потерявшаяся хаски"),
		row("Beast", "Seal", "Seal", "Тюлень"),
		row("Beast", "BearFamily", "Bear Family", "Медведица с медвежонком переходят дорогу"),
		row("Beast", "HuskyRace", "Husky Race", "Хаски бегут наперегонки с санями"),
		row("Beast", "SealRoad", "Seals on Road", "Тюлени спят на дороге"),
		row("Deer", "herd", "Deer", "Стадо переходит дорогу"),
		row("Crows", "raid", "Crows", "Вороны воруют вещи"),
	} },
	{ Id = "Dungeons", Name = "Данжи", Icon = "🕯", Items = {
		row("Place", "Dungeon", "Dungeon", "Подземелье: 3–5 комнат, добыча лежит на полу", { Icon = "🕯", Group = "Подземелья" }),
		row("Place", "Dungeon", "Candy Dungeon", "То же в конфетной долине: ещё и сладости", { Id = "DungeonCandy", Biome = "Candy", Icon = "🕯", Group = "Подземелья" }),
		row("Place", "MushGrotto", "Glowing Grotto", "Грибной лес: тёмный грот, путь по свету грибов", { Biome = "Mushroom", Icon = "🕯", Group = "Подземелья" }),
		row("Place", "Bunker", "Old Bunker", "Код двери на листке: в доме по пути или у двери", { Icon = "🔧", Group = "Загадки" }),
		row("Place", "Shrine", "Frozen Shrine", "Зажечь два огня", { Icon = "🔥", Group = "Загадки" }),
		row("Place", "Vault", "Ice Vault", "Груз на плиты", { Icon = "❄", Group = "Загадки" }),
		row("Place", "Lab", "Polar Lab", "Полярная лаборатория", { Icon = "💡", Group = "Загадки" }),
		row("Place", "Runes", "Rune Circle", "Руны в нужном порядке", { Icon = "✨", Group = "Загадки" }),
	} },
	{ Id = "Places", Name = "Места", Icon = "⛺", Items = {
		row("Place", "Sawmill", "Sawmill", "Лес: лесопилка, даёт дрова", { Biome = "Forest" }),
		row("Place", "Lodge", "Trapper's Lodge", "Тайга: дом зверолова, мясо и арбалет", { Biome = "Taiga" }),
		row("Place", "Ship", "Frozen Ship", "Река: корабль во льду, топливо", { Biome = "Frozen" }),
		row("Place", "Mine", "Old Mine", "Каньон: шахта, запчасти", { Biome = "Canyon" }),
		row("Place", "Temple", "Mountain Temple", "Перевал: колокол греет и лечит", { Biome = "Rocky" }),
		row("Place", "Palace", "Ice Palace", "Ледник: трон, снежинки", { Biome = "Glacier" }),
		row("Place", "Forge", "Lava Forge", "Вулкан: кузница чинит сани", { Biome = "Volcano" }),
		row("Place", "BurntHall", "Burnt Hall", "Горелый лес: свечи лечат", { Biome = "Burnt" }),
		row("Place", "DigSite", "Mammoth Dig", "Кладбище: раскоп, запчасти", { Biome = "Bones" }),
		row("Place", "Workshop", "Santa's Workshop", "Конфеты: станок с подарками", { Biome = "Candy" }),
		row("Place", "Bathhouse", "Bathhouse", "Источники: купель остужает и лечит", { Biome = "Springs" }),
		row("Place", "MushHouse", "Mushroom House", "Грибной лес: зелье скорости", { Biome = "Mushroom" }),
		row("Place", "MushVillage", "Mushroom Village", "Грибной лес: деревня на грибах, вверх батутами", { Biome = "Mushroom" }),
		row("Place", "ClockTower", "Clock Tower", "Завод: часы на утро", { Biome = "Clockwork" }),
		row("Place", "Hut", "Hunter's Hut", "Избушка охотника"),
		row("Place", "Cave", "Ice Cave", "Ледяная пещера"),
		row("Place", "Fishing", "Fishing Hole", "Лунка для рыбалки"),
		row("Place", "Tower", "Watchtower", "Вышка с трубой"),
		row("Place", "Airdrop", "Airdrop", "Груз с парашютом"),
		row("Place", "Plane", "Crashed Plane", "Упавший самолёт"),
		row("Place", "Gas", "Gas Station", "Заправка"),
		row("Seg", "Cabin", "Cabin", "Хижина с костром у дороги", { Biome = "Forest" }),
		row("Seg", "Truck", "Abandoned Truck", "Брошенный грузовик", { Biome = "Forest" }),
		row("Camp", "camp", "Camp", "Лагерь с магазином"),
		row("Mark", "WeatherStation", "Weather Station", "Большое место, 15 км"),
		row("Mark", "FrozenFalls", "Frozen Falls", "Большое место, 35 км"),
		row("Mark", "HerdersVillage", "Herders Village", "Большое место, 55 км"),
		row("Mark", "Icebreaker", "Icebreaker", "Большое место, 75 км"),
		row("Mark", "Titan", "Titan Forge", "Вулкан: титан-кузнец, на 10 минут", { Biome = "Volcano" }),
		row("Pole", "finish", "North Pole", "Финиш, 100 км"),
		row("Seg", "sight:IceGeode", "Ice Geode", "Ледяная жеода", { Biome = "Glacier" }),
		row("Seg", "sight:BurntCabin", "Burnt Cabin", "Сгоревший дом", { Biome = "Burnt" }),
		row("Seg", "sight:MammothSkull", "Mammoth Skull", "Череп мамонта", { Biome = "Bones" }),
		row("Seg", "sight:MammothFrozen", "Frozen Mammoth", "Мамонт во льду", { Biome = "Bones" }),
		row("Seg", "sight:MammothFrozen", "Ice Chest", "Сундук во льду: разбить киркой или растопить", { Id = "IceChest", Biome = "Bones", Icon = "🧊", To = "IceChest" }),
		row("Seg", "sight:CakeHouse", "Cake House", "Дом-торт", { Biome = "Candy" }),
		row("Seg", "sight:SundaePeak", "Sundae Peak", "Гора-пломбир", { Biome = "Candy" }),
		row("Seg", "sight:ChocoFountain", "Chocolate Fountain", "Фонтан: греет и лечит всех", { Biome = "Candy" }),
		row("Seg", "sight:GumMachine", "Gumball Machine", "Автомат: случайный приз", { Biome = "Candy" }),
		row("Seg", "sight:GingerHouse", "Gingerbread House", "Домик с сундуком у двери", { Biome = "Candy" }),
		row("Seg", "sight:SpringPool", "Rainbow Spring", "Радужный источник, горячий", { Biome = "Springs" }),
		row("Seg", "sight:MushRing", "Singing Ring", "Поющий круг: повторить мелодию по шляпкам", { Biome = "Mushroom" }),
		row("Seg", "sight:ToyTrain", "Toy Train", "Игрушечный поезд", { Biome = "Clockwork" }),
	} },
	{ Id = "Events", Name = "События", Icon = "⚠", Items = {
		row("Event", "Blizzard", "Blizzard", "Метель, быстро мёрзнешь"),
		row("Event", "Avalanche", "Avalanche", "Лавина догоняет сзади"),
		row("Event", "Heatwave", "Heatwave", "Зной: жара вдвое сильнее", { Biomes = {"Springs", "Volcano", "Burnt"} }),
		row("Event", "Gale", "Side Wind", "Боковой ветер сносит сани"),
		row("Event", "Meteors", "Meteor Shower", "Падают метеоры"),
		row("Event", "Rockfall", "Rockfall", "Камнепад", { Biomes = {"Canyon", "Rocky", "Glacier"} }),
		row("Event", "Eruption", "Eruption", "Извержение, лавовые бомбы", { Biomes = {"Volcano", "Burnt"} }),
		row("Event", "TreeFall", "Falling Trees", "Деревья падают на дорогу", { Biomes = {"Forest", "Taiga", "Burnt"} }),
		row("Event", "ThinIce", "Thin Ice", "Тонкий лёд: не стоять", { Biomes = {"Frozen", "Glacier"} }),
		row("Event", "Tornado", "Tornado", "Смерч: тянет сани и вещи"),
		row("Event", "Thunder", "Thunderstorm", "Гроза: метка молнии, увернуться"),
		row("Event", "Quake", "Earthquake", "Трещины поперёк дороги, прыжок Ctrl"),
		row("Event", "DeepFreeze", "Deep Freeze", "Волны мороза, спасает огонь"),
		row("Event", "Aurora", "Northern Lights", "Сияние, вдвое больше лома"),
		row("Event", "GiftDrop", "Santa's Mail", "Подарки с неба"),
		if Config.NewYear.Rings then row("Event", "Midnight", "New Year Midnight", "Новый год: 12 ворот-курантов, салют") else nil,
	} },
	{ Id = "Road", Name = "Дорога", Icon = "🎿", Items = {
		row("Seg", "straight", "Straight", "Обычная прямая", { Biome = "Forest" }),
		row("Seg", "turn", "Turn", "Обычный поворот", { Biome = "Forest" }),
		row("Seg", "sbend", "S-bend", "Змейка из двух поворотов", { Biome = "Forest" }),
		row("Seg", "corner", "Sharp Corner", "Резкий поворот 90–150°", { Biome = "Forest" }),
		row("Seg", "zigzag", "Zigzag", "2–3 резких поворота подряд", { Biome = "Forest" }),
		row("Seg", "hairpin", "Hairpin", "Крутой поворот над обрывом", { Biome = "Forest" }),
		row("Seg", "drop", "Steep Slope", "Крутой спуск", { Biome = "Forest" }),
		row("Seg", "narrow", "Narrow Road", "Дорога вдвое уже", { Biome = "Forest" }),
		row("Seg", "field", "Open Field", "Поляна со слаломом", { Biome = "Forest" }),
		row("Seg", "gates", "Stone Gates", "Каменные ворота", { Biome = "Forest" }),
		row("Seg", "fork", "Fork", "Развилка", { Biome = "Forest" }),
		row("Seg", "bridge", "Bridge", "Мост в каньоне", { Biome = "Canyon" }),
		row("Seg", "arch", "Ice Arch", "Ледяная арка", { Id = "archGlacier", Biome = "Glacier" }),
		row("Seg", "arch", "Basalt Gate", "Базальтовые ворота", { Id = "archVolcano", Biome = "Volcano" }),
		row("Seg", "arch", "Rib Gate", "Ворота из рёбер", { Id = "archBones", Biome = "Bones" }),
		row("Seg", "arch", "Donut Arch", "Арка-пончик", { Id = "archCandy", Biome = "Candy" }),
		row("Seg", "arch", "Torii Gate", "Красные ворота", { Id = "archSprings", Biome = "Springs" }),
		row("Seg", "arch", "Mushroom Gate", "Ворота сквозь ствол гриба", { Id = "archMushroom", Biome = "Mushroom" }),
		row("Seg", "arch", "Gear Gate", "Ворота-шестерни", { Id = "archClockwork", Biome = "Clockwork" }),
	} },
	{ Id = "Tasks", Name = "Задачи", Icon = "⛏", Items = {
		row("Seg", "task:Tunnel", "Blocked Tunnel", "Взорвать завал", { Biome = "Forest" }),
		row("Seg", "task:IceWall", "Ice Wall", "Зажечь две чаши", { Biome = "Forest" }),
		row("Seg", "task:Drawbridge", "Drawbridge", "Вес на весы", { Biome = "Forest" }),
		row("Seg", "task:PowerGate", "Power Gate", "Протянуть кабель", { Biome = "Forest" }),
		row("Seg", "task:SnowDam", "Snow Dam", "Обрушить шумом", { Biome = "Forest" }),
		row("Seg", "task:BrokenBridge", "Broken Bridge", "Уложить доски", { Biome = "Forest" }),
	} },
	{ Id = "Danger", Name = "Опасности", Icon = "💥", Items = {
		row("Seg", "knife", "Knife Ridge", "Гребень горы", { Biome = "Rocky" }),
		row("Seg", "torn", "Torn Road", "Рваная дорога", { Biome = "Rocky" }),
		row("Seg", "rivers", "Snow Rivers", "Снежные реки", { Biome = "Rocky" }),
		row("Seg", "tilt", "Tilted Road", "Косая дорога", { Biome = "Rocky" }),
		row("Seg", "cloud", "Black Cloud", "Чёрная туча", { Biome = "Rocky" }),
		row("Seg", "detour", "Broken Road", "Обрыв без забора, объезд тропинкой", { Biome = "Forest" }),
		row("Seg", "logroll", "Rolling Logs", "Лес: брёвна катаются через дорогу", { Biome = "Forest" }),
		row("Seg", "traps", "Bear Traps", "Тайга: капканы", { Biome = "Taiga" }),
		row("Seg", "holes", "Ice Holes", "Река: полыньи", { Biome = "Frozen" }),
		row("Seg", "rope", "Rope Bridge", "Каньон: качается на скорости", { Biome = "Canyon" }),
		row("Seg", "shelf", "Narrow Ledge", "Перевал: узкий карниз, край осыпается", { Biome = "Rocky" }),
		row("Seg", "rockroll", "Rolling Boulders", "Перевал: катаются валуны", { Biome = "Rocky" }),
		row("Seg", "crevasse", "Crevasses", "Ледник: трещины с узким мостиком", { Biome = "Glacier" }),
		row("Seg", "lava", "Lava Rivers", "Вулкан: лавовые реки", { Biome = "Volcano" }),
		row("Seg", "geysers", "Geysers", "Вулкан: гейзеры по очереди", { Biome = "Volcano" }),
		row("Seg", "fire", "Wildfire", "Горелый лес: огонь слева и справа", { Biome = "Burnt" }),
		row("Seg", "tar", "Tar Pits", "Кладбище: сани вязнут в смоле", { Biome = "Bones" }),
		row("Seg", "ghost", "Ghost Mammoth", "Кладбище: проехать у призрака между ног", { Biome = "Bones" }),
		row("Seg", "tusk", "Tusk Jump", "Кладбище: с разгона по бивню через пропасть", { Biome = "Bones" }),
		row("Seg", "hammers", "Candy Hammers", "Конфеты: леденцы-маятники", { Biome = "Candy" }),
		row("Seg", "gumroll", "Rolling Gumballs", "Конфеты: катаются шары жвачки", { Biome = "Candy" }),
		row("Seg", "choco", "Chocolate Pools", "Конфеты: сани вязнут в шоколаде", { Biome = "Candy" }),
		row("Seg", "boil", "Boiling Pools", "Источники: кипящие лужи", { Biome = "Springs" }),
		row("Seg", "spores", "Spore Pods", "Грибной лес: споры путают руль", { Biome = "Mushroom" }),
		row("Seg", "presses", "Presses", "Завод: прессы падают на дорогу", { Biome = "Clockwork" }),
		row("Seg", "gearroll", "Rolling Gears", "Завод: катаются шестерни", { Biome = "Clockwork" }),
		row("Seg", "cliffside", "Cliffside", "Карниз: стена и пропасть", { Biome = "Rocky" }),
		row("Seg", "ridge", "Ridge", "Гребень, пропасть с двух сторон", { Biome = "Rocky" }),
		row("Seg", "pass", "Snowdrift Pass", "Завал между скалами", { Biome = "Rocky" }),
		row("Seg", "Boulder", "Boulder Block", "Валуны поперёк дороги", { Biome = "Rocky" }),
		row("Seg", "LogPile", "Log Block", "Брёвна поперёк дороги", { Biome = "Forest" }),
		row("Seg", "logs", "Fallen Trees", "Змейка между брёвнами", { Biome = "Forest" }),
		row("Seg", "sight:LavaPool", "Lava Pool", "Озеро лавы, жжёт", { Biome = "Volcano" }),
		row("Seg", "sight:LavaVent", "Lava Vent", "Лавовый кратер", { Biome = "Volcano" }),
		row("Seg", "sight:MeteorCrater", "Meteor Crater", "Кратер метеорита", { Biome = "Volcano" }),
		row("Seg", "sight:LavaTube", "Lava Tube", "Лавовый грот", { Biome = "Volcano" }),
	} },
}

---------------------------------------------------------------- подписи, подзаголовки и кнопки на плитках
local SHORT = { Forest = "Лес", Taiga = "Тайга", Frozen = "Река", Canyon = "Каньон", Rocky = "Перевал", Glacier = "Ледник", Volcano = "Вулкан", Burnt = "Горелый лес",
	Bones = "Кладбище", Candy = "Конфеты", Springs = "Источники", Mushroom = "Грибы", Clockwork = "Завод" } :: {[string]: string}
-- эти куски дороги есть в любой местности: где строить, выбирают в окне
local ANY = {}
local LEVELS = { knife = true, torn = true, rivers = true, tilt = true, cloud = true } -- куски RoadGen: чем труднее, тем уже и длиннее
for _, k in {"straight", "turn", "sbend", "corner", "zigzag", "hairpin", "drop", "narrow", "field", "gates", "fork", "detour", "cliffside", "ridge", "pass", "Boulder", "logs", "LogPile", "Cabin", "Truck", "knife", "torn", "rivers", "tilt", "cloud"} do ANY[k] = true end
for _, tab in List do
	for _, it in tab.Items do
		local arg = it.Arg or ""
		it.Icon = it.Icon or tab.Icon
		if tab.Id == "Biomes" then it.Short = SHORT[it.Id] or it.Name end
		if it.Do == "Place" then
			it.Any = it.Biome == nil
			it.Acts = { {"in", if it.Group == "Подземелья" then "Внутрь" else "К двери"} }
		elseif it.Do == "Seg" and (ANY[arg] or tab.Id == "Tasks") then it.Any = true end
		if it.Do == "Seg" and LEVELS[arg] then it.Levels = true; it.Acts = { {"1", "1"}, {"2", "2"}, {"3", "3"} } end
		if tab.Id == "Tasks" then it.Acts = { {"camp", "Поляна"}, {"solve", "Открыть"} } end
		if arg == "task:Tunnel" then table.insert(it.Acts, {"scene", "Сцена"}) end
		if tab.Id == "Places" then
			it.Group = if it.Do == "Seg" then (if it.Any then "Встречаются везде" else "Диковины у дороги") elseif it.Do ~= "Place" then "Большие места и лагерь"
				elseif it.Biome then "Своя постройка местности" else "Встречаются везде"
		elseif tab.Id == "Danger" then it.Group = if it.Levels then "Опасна сама дорога: сложность 1, 2, 3" elseif it.Any then "В любой местности" else SHORT[it.Biome or ""]
		elseif tab.Id == "Road" then it.Group = if arg == "arch" then "Ворота местностей" elseif it.Any then "Повороты и дорога" else SHORT[it.Biome or ""] end
	end
end
return List
