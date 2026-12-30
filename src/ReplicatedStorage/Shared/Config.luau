--!strict
-- Все числа баланса в одном месте. Подбираются на тестах.
return {
	PaintedUi = true, -- рисованный интерфейс, как экран загрузки. false — прежний вид у всех
	Sled = {
		Drag = 0.0026,          -- сопротивление воздуха (на v^2)
		SnowResistance = 6,     -- постоянное замедление на снегу, studs/s^2
		Grip = 8,               -- боковое сцепление полозьев, 1/s
		IceGrip = 0.55,          -- доля сцепления на льду
		IceResistance = 0.4,    -- доля сопротивления на льду (по льду быстрее)
		PushAccel = 18,
		PushMaxSpeed = 25,
		ReverseAccel = 18,
		ReverseMaxSpeed = 8,
		BrakeDecel = 45,
		SteerRate = 1.1,
		SteerResponse = 10,
		AirSteer = 0.25,
		AntiRoll = 40,
		AntiRollDamping = 6,
		JumpPower = 45,
		JumpCooldown = 4,
		ExitSpeed = 8,
		GroundRay = 3.2,
		ParkingBrake = 4,
		-- сани без водителя: на ходу (быстрее CoastStart) катятся сами, через CoastFree секунд начинают вязнуть и встают
		CoastStart = 9, CoastBail = 5, CoastStop = 2.5, CoastFree = 5, CoastDrag = 0.008, CoastSink = 5,
		Bail = { Keep = 0.85, Side = 18, Up = 26, RagTime = 1.1 }, -- прыжок с саней на ходу (Space)
		FallPenalty = 20,       -- падение с трассы: урон случайной детали
	},
	-- Физика катания (аркада, не симулятор): состояния Stick / Carve / Slide,
	-- 4 точки контакта полозьев, склон, ритм толчка, вес пассажиров и кооп-наклон/прыжок.
	Ride = {
		-- 4 сэмпла земли под полозьями (локальные X/Z относительно Base)
		SampleX = 2.2, SampleFront = 7.5, SampleBack = -7.0,
		SampleLift = 2.8, SampleReach = 7.5, GroundMinHits = 1,
		-- Толчок: W — импульс-«клевок», повтор в ритме усиливает; удержание — слабее
		PushHoldMul = 0.9, PushKickVel = 3.2, PushKickFade = 0.65,
		PushKickCooldown = 0.24, PushCadenceMin = 0.18, PushCadenceMax = 0.62,
		PushRhythmBonus = 0.25, PushRhythmMax = 3,
		-- Стояние: статическое трение держит на пологом склоне, пока не толкнули
		StaticSlope = 0.16, StickSpeed = 1.2, StickDamp = 9,
		-- Сопротивление и склоны
		SnowResistMul = 1.0, IceResistMul = 1.0,
		DeepSnowDragMul = 1.0, DeepSnowResistMul = 1.0,
		DownhillResistReduce = 0.22, UphillResistAdd = 0.4,
		-- Сцепление и срыв (Slide)
		GripMul = 1.0, IceGripMul = 0.85, DeepSnowGripMul = 0.8,
		SlipStart = 7.5, IceSlipMul = 0.55, DeepSlipMul = 0.8, SlipRecover = 3.0,
		SlideGripMul = 0.32, SlideSteerMul = 0.65, CounterSteerGrip = 1.25,
		CarveGripBonus = 1.2, CarveResistReduce = 0.12, DriftExitBoost = 0.06,
		SideSlopeSlide = 0.15, WornGripLoss = 0.3,
		-- Руль: скорость, инерция, помощь на малой скорости
		SteerGain = 1.0, SteerFullSpeed = 18.0, SteerMinFactor = 0.32,
		SteerHighFalloff = 0.35, LowSpeedSteerAssist = 0.28,
		-- Вес и баланс: пассажиры и прицеп
		PassengerLoad = 0.05, PassengerBrakeLoad = 0.06,
		PassengerGripBonus = 0.06, PassengerTurnPenalty = 0.06,
		RearGripBonus = 0.15, FrontGripBonus = 0.05, RearTurnPenalty = 0.1,
		BalanceRange = 10.0, TrailerAccelLoad = 0.06, TrailerGripMul = 1.0,
		CargoLoad = 0.012, -- груз на санях (атрибут CargoKg): 30 кг — разгон на ~26% слабее
		-- Кооп: наклон пассажиров A/D и синхронный подскок Space
		CoopLeanSteer = 0.55, CoopLeanRoll = 6.0,
		CoopHopWindow = 0.32, CoopHopBonus = 0.35, PassengerHopWobble = 0.9,
		-- Воздух, кочки, приземление
		AirSteerMul = 1.0, DragMul = 1.0,
		BumpHeight = 2.0, BumpKick = 1.0, BumpCooldown = 0.5,
		LandingSpeed = 14.0, LandingSlow = 0.04, LandingWobble = 0.4,
		-- не хватает полозьев: с одним сани кренятся и их тянет в сторону, без обоих ползут на брюхе — толчок слабый, везёт склон
		Runners = {
			[1] = { Push = 0.95, MaxSpeed = 0.75, Grip = 0.65, Steer = 0.7, Resist = 0.5, Drag = 2, Pull = 0.08 },
			[0] = { Push = 0.9, MaxSpeed = 0.4, Grip = 0.22, Steer = 0.35, Resist = 1, Drag = 3.5, Pull = 0 },
		},
		RunnerTilt = 0.2, -- крен без одного полоза, рад
		-- снежный завал в каменном проходе: сам не проедешь — толкают сзади пешком, выручают гусеницы, широкие лыжи, мотор
		Drift = { Push = 0.2, Drag = 2.2, Resist = 8, Skis = 0.45, SkisPush = 0.7, Tracks = 0.2, TracksPush = 1.3 },
		-- смола на Кладбище мамонтов: вязко и медленно, но выехать можно самому
		Tar = { Push = 0.75, Drag = 1.2, Resist = 2.5, Skis = 0.6, SkisPush = 0.85, Tracks = 0.3, TracksPush = 1 },
		-- верёвочный мост качается сам, сани едут вместе с ним (RopeBridge.client). До скорости Safe — чуть-чуть (Calm),
		-- к скорости Full — на Side studs вбок; Rate — как часто, Roll — крен на stud сдвига, Sag — прогиб под санями
		Planks = { Safe = 16, Full = 46, Calm = 0.22, Side = 2.5, Rate = 2.1, Roll = 0.045, Sag = 0.7 },
		Debug = false,
	},
	-- урон по деталям: у саней своего HP нет. Удар достаётся ближней к нему детали (запчасть или
	-- полоз/сиденье), она гнётся. Сильный удар может её сорвать: она лежит рядом, но целее не становится.
	-- На нуле от ударов деталь разлетается насовсем. От работы (мотор, лёд) она только отлетает и слабеет (Q).
	-- Насовсем не ломаются переднее сиденье и последний полоз (без них не ехать) и упряжка: они только отлетают.
	Damage = {
		KnockAt = 18,        -- удар по детали от этой силы может её сорвать
		KnockChance = 0.55,
		BrokenWear = 50,     -- прочность сломанной детали, когда её ставят обратно
		BrokenQ = 0.6, MinQ = 0.3, -- качество после каждой поломки умножается на BrokenQ
		RunnerSlow = 0.9,    -- сломанный полоз: множитель скорости саней
		BendAngle = 14, BendShift = 0.3, -- насколько гнётся разбитая деталь: градусы и studs (полозья и сиденья скина)
		BentAt = 0.22,       -- запчасть и полозья скина меняются на погнутую модель (Part<Имя>Bent, Sleigh<Скин>Bent): прочность ниже ~69% или уже ломалась
		BodyBentAt = 0.25,   -- корпус меняется на погнутый, когда средний изгиб всех деталей саней не меньше этого
		SeatLean = 16,       -- на сколько градусов кренится разбитое сиденье или полоз, собранные руками
	},
	Crash = {
		MinImpact = 32, ImpactWindow = 0.15, DamagePerImpact = 0.6, MaxDamage = 55,
		-- удар такой силы срывает с саней ещё столько деталей (неприваренных): они разлетаются в стороны
		Tear = {{40, 1}, {55, 2}, {75, 3}, {92, 5}},
		TearMin = 0.6, -- броня и роли ослабляют и отрыв деталей, но не сильнее чем до такой доли удара
		WeldHold = 0.75, -- приваренная деталь в стольких случаях удерживается
		Splash = 0.5,    -- второй по близости детали достаётся такая доля удара
		TearWear = 15,   -- сорванная с саней деталь теряет столько прочности
		-- наезд на пешего: игрок отлетает, а для саней это не авария. MinSpeed — с какой скорости сближения, Lead — на сколько
		-- секунд вперёд смотрим (задержка сети), Damage — урон {слабый, сильный}: сильный со скорости Full. Наезд не убивает
		Ram = { MinSpeed = 15, Full = 55, Damage = {8, 25}, Lead = 0.1, Keep = 1.1, Side = 20, Up = 32, RagTime = 1.2, Calm = 0.6 },
		RagdollTime = 1.8, RagdollMax = 6, -- встаём, когда тело остановилось: не раньше и не позже
		EjectForwardMul = 0.95, EjectUp = 55, EjectSide = 14, ImmunityTime = 3,
	},
	-- жара (WarmthService): в жаркой местности (TrackGen.BIOMES, поле hot 0..1) не мёрзнут, а перегреваются. Числа — в секунду при hot = 1
	Heat = { Max = 100, Warn = 70, Calm = 78, -- на Max игрок загорается и горит, пока не остынет до Calm
		Riding = 0.5, OnFoot = 0.75, BreezeAt = 32, Breeze = 0.7, -- на скорости обдувает
		Night = 0.35, Canopy = 0.5, Cabin = 0.75, Fire = 3, -- ночью и под тентом легче, у костра жарче
		Shade = 2, Camp = 5, Away = 2.5, WarmBack = 0.7, -- остываем: под крышей, в лагере, в холодной местности; тепло в жару само возвращается
		Damage = 4, Respawn = 25, Douse = 1.5, DouseTo = 45, -- урон огня; товарищ тушит, держа E
		Lava = 25, Geyser = 25, FireHit = 12, Boil = 16, Storm = 14 },
	Warmth = {
		Max = 100,
		DrainRiding = 0.35,     -- в секунду, когда едешь: 100 тепла на ~4,8 мин (два участка)
		DrainOnFoot = 0.35,     -- пешком вне лагеря (база; всё вместе считает OnFoot)
		GainAtFire = 12,
		FireRadius = 18,
		ThawTime = 3,           -- сколько держать E, чтобы отогреть товарища
		AidRange = 14,          -- с какого расстояния отогревают и тушат: нужно смотреть на товарища
		ThawTo = 30,            -- с этого тепла замёрзший оттаивает у огня
		FarCold = 4, FarAt = 40000, -- холод к полюсу: у старта x1, к 40-му км x5 (пешком — четверть прибавки)
		FlameDamage = 9, FlameReach = 0.9, -- кто стоит в самом костре, теряет столько здоровья в секунду
	},
	Loot = {
		CrateScrap = {4, 10},
		FarMul = 0.6, -- чем дальше от старта, тем богаче ящик: у полюса лома в 1,6 раза больше
	},
	Upgrades = {
		-- по уровням: Cost — цена в ⚙, Mul — множитель (броня: урона по деталям). Полозьев верстак не даёт: их находят в пути,
		-- здесь только мазь для тех, что стоят
		Armor    = { Title = "Armor",    Cost = {30, 60, 100, 150, 220}, Mul = {0.8, 0.85, 0.85, 0.9, 0.9}, Text = {"Parts take 20% less damage", "15% less damage again", "15% less damage again", "10% less damage again", "10% less damage again"} },
		Wax      = { Title = "Runner wax", Cost = {30, 60, 100, 150, 220}, Mul = {1.06, 1.04, 1.04, 1.02, 1.02}, Text = {"+6% top speed", "+4% top speed", "+4% top speed", "+2% top speed", "+2% top speed"} },
		Steering = { Title = "Steering", Cost = {35, 70, 110, 160, 230}, Mul = {1.2, 1.1, 1.1, 1.05, 1.05}, Text = {"+20% steering and brakes", "+10% steering and brakes", "+10% steering and brakes", "+5% steering and brakes", "+5% steering and brakes"} },
	},
	UpgradeOrder = {"Armor", "Wax", "Steering"},

	-- скины саней за ❄ (навсегда). Весь путь до полюса — около 1100 ❄ (первый — до 2067). Poles — сколько раз надо дойти до полюса, прежде чем купить.
	-- Body: корпус · Trim: окантовка · Metal: полозья · Seat: сиденья · Lamp: фонарь
	Skins = {
		{ Id = "Classic", Title = "Classic", Price = 0,
		  Body = Color3.fromRGB(196, 40, 28), Trim = Color3.fromRGB(218, 133, 65), Metal = Color3.fromRGB(58, 74, 92), Seat = Color3.fromRGB(105, 64, 40), Lamp = Color3.fromRGB(253, 234, 141) },
		{ Id = "Candy", Title = "Candy Cane", Price = 50,
		  Body = Color3.fromRGB(245, 245, 245), Trim = Color3.fromRGB(220, 30, 40), Metal = Color3.fromRGB(190, 195, 200), Seat = Color3.fromRGB(220, 30, 40), Lamp = Color3.fromRGB(255, 90, 90) },
		{ Id = "Pine", Title = "Pine Forest", Price = 120,
		  Body = Color3.fromRGB(40, 110, 60), Trim = Color3.fromRGB(240, 240, 230), Metal = Color3.fromRGB(90, 60, 40), Seat = Color3.fromRGB(150, 100, 60), Lamp = Color3.fromRGB(255, 220, 120), BodyMaterial = Enum.Material.Wood },
		{ Id = "Ice", Title = "Ice Crystal", Price = 250,
		  Body = Color3.fromRGB(150, 215, 255), Trim = Color3.fromRGB(235, 250, 255), Metal = Color3.fromRGB(200, 230, 255), Seat = Color3.fromRGB(80, 150, 220), Lamp = Color3.fromRGB(120, 230, 255), BodyMaterial = Enum.Material.Ice, TrimMaterial = Enum.Material.Neon },
		{ Id = "Ginger", Title = "Gingerbread", Price = 400,
		  Body = Color3.fromRGB(160, 95, 45), Trim = Color3.fromRGB(255, 250, 240), Metal = Color3.fromRGB(200, 40, 50), Seat = Color3.fromRGB(240, 120, 160), Lamp = Color3.fromRGB(255, 170, 60), BodyMaterial = Enum.Material.Sand },
		{ Id = "Midnight", Title = "Midnight", Price = 700,
		  Body = Color3.fromRGB(25, 25, 35), Trim = Color3.fromRGB(170, 70, 255), Metal = Color3.fromRGB(60, 60, 75), Seat = Color3.fromRGB(60, 30, 90), Lamp = Color3.fromRGB(190, 110, 255), TrimMaterial = Enum.Material.Neon },
		{ Id = "Gold", Title = "Golden Sleigh", Price = 1200,
		  Body = Color3.fromRGB(230, 180, 40), Trim = Color3.fromRGB(255, 250, 220), Metal = Color3.fromRGB(150, 30, 40), Seat = Color3.fromRGB(150, 30, 40), Lamp = Color3.fromRGB(255, 230, 120), BodyMaterial = Enum.Material.Foil, TrimMaterial = Enum.Material.Neon },
		-- не продаётся: дают за куранты новогоднего ивента
		{ Id = "NewYear", Title = "Midnight 2027", Price = 100, Bells = true, Event = "NewYear",
		  Body = Color3.fromRGB(26, 34, 104), Trim = Color3.fromRGB(255, 190, 60), Metal = Color3.fromRGB(70, 84, 170), Seat = Color3.fromRGB(150, 30, 50), Lamp = Color3.fromRGB(255, 220, 130) },
		{ Id = "Aurora", Title = "Aurora", Price = 1800, Poles = 2,
		  Body = Color3.fromRGB(20, 160, 150), Trim = Color3.fromRGB(120, 255, 170), Metal = Color3.fromRGB(110, 60, 200), Seat = Color3.fromRGB(30, 60, 110), Lamp = Color3.fromRGB(150, 255, 220), BodyMaterial = Enum.Material.Glass, TrimMaterial = Enum.Material.Neon },
	},
	-- новогодний ивент «Полночь» (NewYearService): только в эти дни (UTC). Goal — сколько курантов до праздничной раскраски саней
	-- Rings = false: кольца-куранты («Полночь») на дороге не появляются, праздник — только подарки (Gifts)
	NewYear = { Rings = false, From = 1798416000, To = 1800014400, Until = "January 14", Every = 2, Flake = 2 }, -- Every — на каждом втором участке; Flake — сколько колокольчиков станут одной снежинкой после праздника
	-- праздничные подарки (GiftService): довёз до лагеря — подарок записан каждому в поездке, один к одному (Gift у предмета). На них покупают вещи праздника.
	-- Step — через сколько метров дороги место с подарком, First — не раньше, Camp — не ближе к лагерю, Side — от края дороги, Tree — доля мест под обычным деревом,
	-- Pair — шанс, что лежат два рядом, House — у построек: шанс, что подарок есть, и шанс второго; Gold — доля золотых (они только красивее), Ahead — не появляются ближе к саням.
	-- Новогодние ёлки: Pine — через сколько метров, PineSide — от края дороги, PineGifts — сколько подарков под ёлкой
	Gifts = { Step = {550, 950}, First = 450, Camp = 240, Side = {5, 15}, Tree = 0.45, Pair = 0.6, House = {0.85, 0.5}, Pine = {6500, 9500}, PineSide = {16, 34}, PineGifts = {1, 5}, Gold = 0.12, Ahead = 420,
		-- особые подарки: Extra — доля среди всех, Kinds — веса. Hop — убегает от того, кто ближе Range; Cozy — греет всех в Range на Warm тепла в секунду
		Extra = 0.25, Kinds = { GiftBig = 2, GiftHop = 3, GiftCozy = 3, GiftBoom = 3 },
		Hop = { Range = 20, Speed = 15, Up = 22, Every = 0.85 }, Cozy = { Range = 12, Warm = 0.35 } },
	-- Bells = true у раскраски, роли и саней: цена в новогодних подарках (в сохранении поле Chimes), купить можно только в праздник
	-- призрак выбывшего (GhostService, Spectate): Speed и Fast — свой полёт, studs/s; Near — без клавиш держится не дальше от друга, Leash — дальше не улететь.
	-- Дыхание: Warm тепла другу в WarmRange (в жарких местах столько же жары долой), раз в WarmEvery секунд. Крик: звери в ScareRadius разбегаются на ScareTime
	Ghost = { Speed = 26, Fast = 46, Near = 24, Leash = 90, Warm = 12, WarmRange = 16, WarmEvery = 45, ScareRadius = 75, ScareTime = 6, ScareEvery = 60 },
	-- роль «Pyrotechnician» (PyroService): Light — сколько секунд висят огни, Radius — кого пугает, Calm — сколько секунд звери не нападают
	Firework = { Cooldown = 45, Light = 10, Radius = 170, Calm = 8 },
	-- сани «Midnight Express» (ChimeSledService): раз в Every секунд езды бьют часы — рывок на Boost studs/s за Time секунд (не быстрее Top) и тепло всем в санях
	MidnightSled = { Every = 60, Warn = 3, Boost = 14, Time = 0.9, Top = 95, Warm = 10, MinSpeed = 8, Ahead = 70 },
	DefaultSkin = "Classic",
	-- с какими деталями сани показывают в мастерской лобби: на них видно и цвета скина
	Showcase = { "Spikes", "Canopy", "WolfGuard", "Lanterns", "Plow", "Propeller", "Stove" },
	-- украшения саней. Сняты с игры 27.12.2026: их нигде не купить и не надеть, на санях их нет. Купленное лежит в сохранениях игроков.
	-- Описания и модели оставлены: они нужны SledLook и заданиям (TaskGen)
	Decor = {
		Slots = {
			{ Id = "Paint", Title = "Paint" }, { Id = "Runners", Title = "Runners" }, { Id = "Seats", Title = "Seats" },
			{ Id = "Nose", Title = "Nose" }, { Id = "Rear", Title = "Rear" }, { Id = "Sides", Title = "Sides" }, { Id = "Topper", Title = "Flag" },
		},
		-- не продаётся: лыжи и полозья больше не покупают. Кто купил раньше, видит свои и может их надеть
		NotSold = { Runners = true },
		-- какую часть штатного вида саней прятать (роль меша в модели скина)
		Hide = { Runners = "Metal", Seats = "Seat" },
		Items = {
			{ Id = "RunSwan", Slot = "Runners", Title = "Swan Neck", Price = 70 },
			{ Id = "RunTwin", Slot = "Runners", Title = "Twin Blades", Price = 100 },
			{ Id = "RunRacer", Slot = "Runners", Title = "Racing Blades", Price = 140 },
			{ Id = "RunSkis", Slot = "Runners", Title = "Wooden Skis", Price = 80 },
			{ Id = "RunCandy", Slot = "Runners", Title = "Candy Cane", Price = 110 },
			{ Id = "RunFrost", Slot = "Runners", Title = "Frost Blades", Price = 220 },
			{ Id = "RunRoyal", Slot = "Runners", Title = "Royal Gold", Price = 340 },
			{ Id = "RunTruss", Slot = "Runners", Title = "Truss Runners", Price = 130 },
			{ Id = "RunTube", Slot = "Runners", Title = "Chrome Tube", Price = 180 },
			{ Id = "RunSkate", Slot = "Runners", Title = "Ice Skates", Price = 150 },
			{ Id = "SeatSofa", Slot = "Seats", Title = "Plush Sofa", Price = 70 },
			{ Id = "SeatThrone", Slot = "Seats", Title = "Royal Throne", Price = 400 },
			{ Id = "SeatBucket", Slot = "Seats", Title = "Racing Buckets", Price = 140 },
			{ Id = "SeatBench", Slot = "Seats", Title = "Wooden Benches", Price = 40 },
			{ Id = "SeatFur", Slot = "Seats", Title = "Fur Pelts", Price = 100 },
			{ Id = "SeatGifts", Slot = "Seats", Title = "Gift Cushions", Price = 110 },
			{ Id = "SeatKnit", Slot = "Seats", Title = "Cozy Knit", Price = 50 },
			{ Id = "SeatSaddle", Slot = "Seats", Title = "Saddles", Price = 80 },
			{ Id = "SeatSnow", Slot = "Seats", Title = "Snow Cushions", Price = 130 },
			{ Id = "NoseStar", Slot = "Nose", Title = "North Star", Price = 50 },
			{ Id = "NoseBell", Slot = "Nose", Title = "Big Bell", Price = 70 },
			{ Id = "NoseDeer", Slot = "Nose", Title = "Reindeer Head", Price = 180 },
			{ Id = "NoseSnowman", Slot = "Nose", Title = "Little Snowman", Price = 100 },
			{ Id = "NoseCrystal", Slot = "Nose", Title = "Ice Crystal", Price = 150 },
			{ Id = "NoseBow", Slot = "Nose", Title = "Red Bow", Price = 30 },
			{ Id = "NoseCandle", Slot = "Nose", Title = "Candle", Price = 50 },
			{ Id = "NosePenguin", Slot = "Nose", Title = "Penguin", Price = 130 },
			{ Id = "NoseHorn", Slot = "Nose", Title = "Brass Horn", Price = 80 },
			{ Id = "NoseWreath", Slot = "Nose", Title = "Wreath", Price = 60 },
			{ Id = "RearSpoiler", Slot = "Rear", Title = "Spoiler", Price = 140 },
			{ Id = "RearTree", Slot = "Rear", Title = "Christmas Tree", Price = 100 },
			{ Id = "RearGifts", Slot = "Rear", Title = "Gift Stack", Price = 80 },
			{ Id = "RearAntlers", Slot = "Rear", Title = "Antlers", Price = 110 },
			{ Id = "RearFins", Slot = "Rear", Title = "Rocket Fins", Price = 170 },
			{ Id = "RearBells", Slot = "Rear", Title = "Bell Row", Price = 70 },
			{ Id = "RearFlags", Slot = "Rear", Title = "Twin Pennants", Price = 40 },
			{ Id = "RearCanes", Slot = "Rear", Title = "Candy Canes", Price = 50 },
			{ Id = "SideLights", Slot = "Sides", Title = "Garland Lights", Price = 80 },
			{ Id = "SideBells", Slot = "Sides", Title = "Jingle Bells", Price = 60 },
			{ Id = "SideWings", Slot = "Sides", Title = "Angel Wings", Price = 350 },
			{ Id = "SideFlames", Slot = "Sides", Title = "Hot Flames", Price = 140 },
			{ Id = "SideStripes", Slot = "Sides", Title = "Racing Stripes", Price = 50 },
			{ Id = "SideFlakes", Slot = "Sides", Title = "Snowflakes", Price = 70 },
			{ Id = "SideIcicles", Slot = "Sides", Title = "Icicles", Price = 100 },
			{ Id = "SideGarland", Slot = "Sides", Title = "Pine Garland", Price = 80 },
			{ Id = "SideGold", Slot = "Sides", Title = "Gold Studs", Price = 300 },
			{ Id = "TopSnowFlag", Slot = "Topper", Title = "Snowflake Flag", Price = 30 },
			{ Id = "TopChecker", Slot = "Topper", Title = "Checkered Flag", Price = 50 },
			{ Id = "TopCandyFlag", Slot = "Topper", Title = "Candy Flag", Price = 30 },
			{ Id = "TopBalloon", Slot = "Topper", Title = "Red Balloon", Price = 50 },
			{ Id = "TopStar", Slot = "Topper", Title = "Star Pole", Price = 80 },
			{ Id = "TopWindsock", Slot = "Topper", Title = "Windsock", Price = 40 },
			{ Id = "TopPennants", Slot = "Topper", Title = "Pennant String", Price = 60 },
			{ Id = "TopLantern", Slot = "Topper", Title = "Lantern Pole", Price = 100 },
			{ Id = "PaintFrost", Slot = "Paint", Title = "Frost", Price = 50, Body = Color3.fromRGB(240, 248, 255), Trim = Color3.fromRGB(120, 190, 240), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintEmber", Slot = "Paint", Title = "Ember", Price = 140, Body = Color3.fromRGB(35, 30, 32), Trim = Color3.fromRGB(255, 120, 30), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintMint", Slot = "Paint", Title = "Mint", Price = 50, Body = Color3.fromRGB(150, 230, 190), Trim = Color3.fromRGB(250, 250, 245), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintRoyal", Slot = "Paint", Title = "Royal Purple", Price = 180, Body = Color3.fromRGB(90, 40, 150), Trim = Color3.fromRGB(240, 190, 60), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintBubblegum", Slot = "Paint", Title = "Bubblegum", Price = 70, Body = Color3.fromRGB(246, 140, 180), Trim = Color3.fromRGB(255, 250, 250), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintForest", Slot = "Paint", Title = "Deep Forest", Price = 80, Body = Color3.fromRGB(30, 80, 45), Trim = Color3.fromRGB(220, 180, 70), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintOcean", Slot = "Paint", Title = "Ocean", Price = 100, Body = Color3.fromRGB(25, 70, 150), Trim = Color3.fromRGB(80, 220, 240), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintSunset", Slot = "Paint", Title = "Sunset", Price = 110, Body = Color3.fromRGB(250, 130, 40), Trim = Color3.fromRGB(150, 50, 170), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintSnowman", Slot = "Paint", Title = "Snowman", Price = 80, Body = Color3.fromRGB(245, 245, 245), Trim = Color3.fromRGB(35, 35, 40), BodyMaterial = Enum.Material.Snow },
			{ Id = "PaintElf", Slot = "Paint", Title = "Elf", Price = 60, Body = Color3.fromRGB(40, 150, 60), Trim = Color3.fromRGB(210, 40, 45), BodyMaterial = Enum.Material.SmoothPlastic },
			{ Id = "PaintChrome", Slot = "Paint", Title = "Chrome", Price = 600, Body = Color3.fromRGB(200, 205, 215), Trim = Color3.fromRGB(40, 42, 48), BodyMaterial = Enum.Material.Foil },
			{ Id = "PaintCocoa", Slot = "Paint", Title = "Hot Cocoa", Price = 70, Body = Color3.fromRGB(110, 65, 40), Trim = Color3.fromRGB(245, 230, 205), BodyMaterial = Enum.Material.SmoothPlastic },
		},
	},


	-- роли игрока за ❄ (навсегда, выбирается одна; менять можно только в лобби). Text — пассивный бонус (числа в ClassBonus),
	-- Kit — предметы у саней в начале забега, Scrap — ⚙ команде. В сохранениях и атрибутах роль по-прежнему Class
	Classes = {
		{ Id = "Rider", Title = "Rider", Icon = "🛷", Price = 0, Text = "No bonus. Pure skill!", Kit = {"Chocolate"} },
		{ Id = "Mechanic", Title = "Mechanic", Icon = "🔧", Price = 300, Text = "While you ride, crashes hurt the sled 25% less", Kit = {}, Scrap = 30 },
		{ Id = "Lumberjack", Title = "Lumberjack", Icon = "🪓", Price = 100, Text = "Chop and mine 2x faster, +1 log from every tree", Kit = {"Firewood"} },
		{ Id = "Scavenger", Title = "Scavenger", Icon = "🎒", Price = 150, Text = "+50% ⚙ scrap from crates you open", Kit = {"Torch"}, Scrap = 20 },
		{ Id = "Cook", Title = "Cook", Icon = "🍲", Price = 250, Text = "Food warms or cools you 50% more, friends nearby get a share", Kit = {"CanStew"} },
		{ Id = "Hunter", Title = "Hunter", Icon = "🔫", Price = 350, Text = "Your shots hurt wolves and beasts 50% more", Kit = {"Pistol", "Ammo"} },
		{ Id = "Firekeeper", Title = "Firekeeper", Icon = "🔥", Price = 500, Text = "Warm up 2x faster, freeze and overheat 15% slower, thawing friends costs you half", Kit = {"Firewood", "Torch"} },
		{ Id = "Scout", Title = "Scout", Icon = "⛸", Price = 350, Text = "You walk and run 15% faster", Kit = {"Coffee", "EnergyBar"} },
		{ Id = "Stuntman", Title = "Stuntman", Icon = "🤸", Price = 200, Text = "Your crashes hurt the sled 30% less, falls hurt you 2x less", Kit = {"Dynamite"} },
		{ Id = "Pyro", Title = "Pyrotechnician", Icon = "🚀", Price = 150, Bells = true, Event = "NewYear", Text = "Q: a firework lights the road for 10 seconds and scares wolves and beasts away", Kit = {} },
	} :: {any},
	DefaultClass = "Rider",

	-- роли саней за ❄ (навсегда). Действует роль хозяина группы, как и скин; на санях видна моделью Model
	-- (ServerStorage.Models.SledRoles). Mul и Set — атрибуты саней, как у Parts: SpeedMul, SteerMul, GripMul (сцепление),
	-- WarmMul (холод для тех, кто сидит), PartArmor (урон по деталям), LoadMul (вес груза). Kit — предметы у саней на старте
	SledRoles = {
		{ Id = "Basic", Title = "Basic Sled", Icon = "🛷", Price = 0, Text = "Just a good sled", Mul = {}, Kit = {} },
		{ Id = "Grip", Title = "Trailblazer", Icon = "⛸", Price = 100, Text = "+35% grip, +10% steering", Model = "RoleGrip", Mul = { GripMul = 1.35, SteerMul = 1.1 }, Kit = {"Shovel"} },
		{ Id = "Warm", Title = "Cozy Cabin", Icon = "🔥", Price = 500, Text = "Riders freeze 15% slower, overheat 25% slower", Model = "RoleWarm", Mul = { WarmMul = 0.85 }, Kit = {"Cocoa"} },
		{ Id = "Hauler", Title = "Freighter", Icon = "🎒", Price = 200, Text = "Cargo weighs 60% less and rarely falls off", Model = "RoleHauler", Mul = { LoadMul = 0.4 }, Kit = {"Food", "Firewood", "FuelCan"} },
		{ Id = "Tough", Title = "Ironclad", Icon = "🛡", Price = 350, Text = "Parts take 35% less damage, fewer fly off, 4% slower", Model = "RoleTough", Mul = { PartArmor = 0.65, SpeedMul = 0.96 }, Kit = {} },
		{ Id = "Swift", Title = "Comet", Icon = "🚀", Price = 450, Text = "+12% top speed, parts take 10% more damage", Model = "RoleSwift", Mul = { SpeedMul = 1.12, PartArmor = 1.1 }, Kit = {} },
		{ Id = "Chime", Title = "Midnight Express", Icon = "🔔", Price = 250, Bells = true, Event = "NewYear", Text = "Every minute of riding the clock strikes: a push forward and warmth for everyone on board", Model = "RoleChime", Mul = {}, Kit = {} },
	} :: {any},
	DefaultSledRole = "Basic",

	-- лобби: зоны-площадки, где собирается группа (PartyService). MaxPlayers места в Roblox должно быть больше 4: лобби общее
	Party = {
		Pads = 4, Max = 4,
		Admins = { 11691010253 }, AdminMax = 8, -- UserId тех, кто может собрать группу больше обычной
		Countdown = 5,        -- секунд от нажатия GO до отъезда
		TeleportTimeout = 25, -- не уехали за столько — площадка снова свободна
		-- площадку не занимают надолго. Setup — хозяин выбирает режим и места, другие сесть не могут; не успел — высадка.
		-- Gather — потом сани открыты столько секунд и уезжают сами. Again — не успевший не берёт площадку снова, если её ждут другие
		Setup = 20, Gather = 30, Again = 15,
	},
	-- поездка, которая ждёт в лагере того, кто собрал группу (TripService)
	Trip = {
		Returns = 2, -- столько раз из одного лагеря можно выйти в дороге; выход в самом лагере не считается
		Cargo = 40,  -- вещей с саней в записи
		Near = 40,   -- лежит ближе к саням — тоже своё
		Free = 150,  -- столько метров за чертой лагеря выход ещё считается выходом в лагере
		Every = 25,  -- как часто обновлять запись, секунд
		Crew = 12,   -- столько попутчиков помнит поездка: их зовут, когда хозяин её продолжает
	},
-- режим забега: его выбирает хозяин группы в лобби (PartyService), лежит в RunInfo.Mode. Medium — обычная игра, все множители 1.
-- Mul — снежинки, кроме разовых наград (RunState.give). Grow — в Endless +0,1 за каждые 10 км, но не больше MulMax.
-- Cold — холод и жара (выше 1,5 нельзя: печка перестанет греть), Wear — урон и износ деталей, Loot — лом и вещи, Back — тепло после гибели,
-- Events — шанс непогоды. Over — сколько прибавить в Endless, пока сложность растёт с 1 до 2.
-- Сложность участка: From на втором, 1 на FullAt, не больше Max (RunState.diff). Первый участок у всех одинаковый: его строят до выбора режима.
-- Road (TrackGen.knobs): Gap — промежутки между опасностями, Wide — ширина дороги, Abyss — обрывы, Level — раньше или позже трудные виды, Soft — опасности местностей в лёгком виде.
-- Pole — полюс идёт в счёт (звезда, Aurora, стенд рекордов, Endless). NoPole — дорога без конца. Poles — сколько раз сначала дойти до полюса
ModeOrder = { "Easy", "Medium", "Hard", "Endless" },
Modes = {
	Easy = { Title = "Easy", Pay = "x0.6 snowflakes", Text = "Warm and calm. No Pole star", Mul = 0.6, Cold = 0.7, Wear = 0.6, Loot = 1.25, Back = 1.5, Events = 0.7,
		From = 0, FullAt = 24, Max = 0.6, Pole = false, Road = { Gap = 1.6, Wide = 1.15, Abyss = 0.6, Level = 0.6, Soft = true } },
	Medium = { Title = "Medium", Pay = "x1 snowflakes", Text = "The usual road", Mul = 1, From = 0, FullAt = 14, Max = 1, Pole = true, Road = {} },
	Hard = { Title = "Hard", Pay = "x1.6 snowflakes", Text = "Cold, narrow road, less loot", Mul = 1.6, Cold = 1.25, Wear = 1.35, Loot = 0.85,
		From = 0.25, FullAt = 10, Max = 1, Pole = true, Road = { Gap = 0.7, Wide = 0.9, Abyss = 1.6, Level = 1.6 } },
	Endless = { Title = "Endless", Pay = "x1 to x3 snowflakes", Text = "No finish, harder and harder", Mul = 1, Grow = 0.1, MulMax = 3, Over = { Cold = 0.25, Wear = 0.2, Loot = -0.15 },
		From = 0, FullAt = 14, Max = 2, Pole = false, NoPole = true, Poles = 1, Road = {} },
} :: {[string]: any},
-- сложность растёт с номером участка: d = 0 на первом, d = 1 на FullAt и дальше
Difficulty = {
	FullAt = 14,
	BarrierMul = 1.3,   -- шанс завала x(1 + 1.3d)
	TreeMul = 0.5,      -- деревьев на дороге x(1 + 0.5d)
	StopGapMul = 0.8,   -- стоянки реже: интервал x(1 + 0.8d)
	CampCratesMin = 3,  -- ящиков в лагере: от 5 до 3 (зато дальние богаче: Loot.FarMul)
	ExtraWolfPacks = 2, -- дополнительные стаи на участке
	WolfCountAdd = 2, WolfSpeedAdd = 5,
	EventChanceAdd = 0.25,
	-- Endless дальше FullAt: сложность растёт с 1 до 2 к участку OverAt (~200 км). При 2: промежутки между опасностями x(1 - OverGap), дорога x(1 - OverWide), обрывов x(1 + OverAbyss)
	OverAt = 56, OverGap = 0.5, OverWide = 0.3, OverAbyss = 0.8,
	WidthMin = 34, EdgeMin = 21, -- уже этого обычная дорога и дорога над пропастью от режима не становятся
	AvalancheSpeedAdd = 5, AvalancheMaxAdd = 3,
},
-- день и ночь (TZ_Stages, этап 1): часы забега ведёт DayNightService, свет рисует WeatherFX.
-- Ночь — время, когда солнце Roblox за горизонтом; часы ночью идут быстрее, чтобы ночь заняла NightShare дня.
DayNight = {
	Enabled = true,
	DayLength = 780,      -- секунд на полные сутки
	NightShare = 0.3,     -- доля суток, которая приходится на ночь (~4 мин)
	NightFrom = 18.4, NightTo = 5.6, -- часы (Lighting.ClockTime), когда ночь
	Fade = 1.2,           -- часов на сумерки и рассвет
	StartClock = 9,       -- время на старте забега и в лобби
	Warn = 30,            -- за сколько секунд до темноты сообщение
	ColdMul = 1.5,        -- холод ночью (умножается вместе с метелью)
	FireGainMul = 1.3,    -- у костра ночью греет быстрее
	PackAdd = 1,          -- волков в стае ночью больше
	NightPackAfter = 35,  -- секунд ночной езды без стаи — и приходит ночная стая (одна на участок)
	HeadlightRange = 50,  -- фара саней ночью (SpotLight, предел Roblox 60)
	LanternBrightness = 5, -- фонари (деталь Lanterns) ночью ярче, днём 3
	SurviveReward = 4,   -- снежинок каждому, кто пережил ночь в забеге
},
-- погодные ивенты: не больше одного на участок, со второго участка
Events = {
	FirstSection = 2,
	Chance = 0.7,
	Weights = { Blizzard = 4, Avalanche = 3, Aurora = 3, Meteors = 2, Gale = 3, GiftDrop = 1, Tornado = 3, Thunder = 3, Quake = 2, DeepFreeze = 2 },
	-- веса по местности: эти числа вместо общих
	Where = {
		Forest = { TreeFall = 5, Thunder = 5 }, Taiga = { TreeFall = 5, Thunder = 4, DeepFreeze = 4 }, Frozen = { ThinIce = 7, Avalanche = 1, DeepFreeze = 6, Quake = 0 },
		Canyon = { Rockfall = 7, Quake = 6, Tornado = 5 }, Rocky = { Rockfall = 7, Quake = 5, Tornado = 4 }, Glacier = { ThinIce = 4, Rockfall = 4, DeepFreeze = 6, Quake = 4 },
		Springs = { Heatwave = 5, Rockfall = 3, Blizzard = 0, Avalanche = 1, DeepFreeze = 0, Quake = 4 }, Mushroom = { Meteors = 4, Aurora = 5, TreeFall = 3, Avalanche = 0, Thunder = 5 },
		Clockwork = { GiftDrop = 6, Blizzard = 4, Thunder = 6 }, Volcano = { Heatwave = 3, Eruption = 12, Blizzard = 0, Avalanche = 0, Gale = 1, Aurora = 1, Quake = 8, DeepFreeze = 0, Tornado = 1 },
		Burnt = { Heatwave = 2, Blizzard = 0, Eruption = 2, TreeFall = 5, Meteors = 5, Thunder = 6, DeepFreeze = 0 }, Bones = { Meteors = 6, Gale = 5, Tornado = 6, Quake = 4 },
		Candy = { GiftDrop = 9, Blizzard = 1, Avalanche = 1, Meteors = 0, Tornado = 5, Thunder = 1 },
	} :: {[string]: {[string]: number}},
	Second = 0.65, SecondAt = {0.55, 0.78}, -- шанс второго события на участке и где оно начнётся
	Reward = 2, -- снежинки всем, кто пережил камнепад, метеоры, извержение, тонкий лёд
	-- падающее с неба (SkyService): Every — раз во сколько секунд, Fall — сколько летит (тень на земле видна всё это время),
	-- Aim — доля упавших точно по ходу саней, Radius — кого задело, Impact — удар по саням
	Rockfall = { Duration = 26, Every = 1.1, Fall = 1.9, Aim = 0.35, Radius = 7, Impact = 38, Damage = 25 },
	Meteors = { Duration = 30, Every = 1.0, Fall = 2.1, Aim = 0.3, Radius = 8, Impact = 46, Damage = 35, OreEvery = 4, OreHits = 3 },
	Eruption = { Duration = 32, Every = 0.9, Fall = 2.2, Aim = 0.3, Radius = 7, Impact = 42, Damage = 30, Pool = 14 },
	TreeFall = { Duration = 28, Every = 3.2, Impact = 40, Damage = 30, Stay = 60, Chops = 3 }, -- Stay — пролежит столько секунд, если не срубить за Chops ударов
	ThinIce = { Duration = 28, Grace = 5, MinSpeed = 13, Break = 3.4, Impact = 45, Cold = 25 },
	Heatwave = { Duration = 40, HeatMul = 2.2 }, -- зной: перегреваешься быстрее
	Gale = { Duration = 38, ColdMul = 1.4, Accel = 17 },
	GiftDrop = { Duration = 32, Every = 4.5, Fall = 6, Scrap = {8, 16}, Flakes = 1 },
	-- катастрофы (DisasterService). Смерч: Start — где встаёт впереди, Close/Pace — как быстро сближается (не меньше Close, доля скорости саней),
	-- Turn и Swing — как ходит поперёк дороги, Radius — откуда тянет, Core — где подбрасывает, Pull — сила ветра
	Tornado = { Duration = 44, Start = 250, Behind = 120, Close = 17, Pace = 0.5, Turn = 0.5, Swing = 26, Radius = 85, Core = 13,
		Far = 190, Pull = 40, Slip = 4, Rest = 16, Ease = 0.3, Loot = 75, -- Rest — столько секунд после броска сани не поднимает и тянет вполсилы (Ease)
		 -- тянет издалека: Far — откуда, Pull — у самой воронки, Slip — во сколько раз слабеет сцепление, Loot — вещи
		 Impact = 62, Damage = 30, Grab = 17, Lift = 3.6, High = 46, Tear = 0.5, Spill = 0.7 }, -- Grab — отсюда поднимает сани; Lift — секунд несёт, High — на какую высоту, Tear — раз в столько секунд отрывает деталь
	-- гроза: залп из Count молний в случайные места рядом с санями (Near — ближе и дальше по дороге от того места, где они окажутся),
	-- Warn — сколько секунд видно место удара, Far — дальние молнии, Stall — мотор молчит, Charge — заряд электромотору
	Thunder = { Duration = 38, Every = 2.6, Count = {2, 4}, Warn = 2.4, Near = {-25, 60}, Radius = 8, Far = {1.3, 2.8}, Impact = 44, Damage = 35, Stall = 5, Charge = 40 },
	-- землетрясение: Warn — трещина видна, но закрыта, Stay — сколько зияет, медленнее MinSpeed — переползает, Clear — на сколько подпрыгнуть
	Quake = { Duration = 34, Every = 6, Warn = 1.7, Ahead = 30, Stay = 22, MinSpeed = 11, Clear = 0.9, Impact = 40, Wear = 18 },
	-- ледяной фронт: At — секунды волн, Charge — предупреждение, Cold — сколько тепла снимает, Ice — льда на полозья, Huddle — «вдвоём теплее»
	DeepFreeze = { Duration = 42, At = {12, 24, 36}, Charge = 4, Cold = 20, Ice = 18, Huddle = 6, ColdMul = 1.5 },
	StartAt = {0.12, 0.35}, -- доля длины участка
	Blizzard = { Duration = 60, ColdMul = 2.2 },
	-- буран: на полозья липнут снег и лёд (атрибут саней Ice, 0–100). Чем больше, тем медленнее сани;
	-- на 100 не едут вовсе (толкать можно). Сбивают лопатой, после бурана лёд медленно сходит сам
	Ice = { Enabled = true, Rate = 1.8, Melt = 0.4, StoveMelt = 1.2, SlowFrom = 20, MinSpeedMul = 0.3, ShovelRange = 18 },
	Aurora = { Duration = 55, LootMul = 2 },
	-- «Полночь»: Count ворот-часов через Gap, первые — в First впереди, R — радиус, Up — высота середины; Push — толчок саням, Top — быстрее не толкает
	-- Slack — запас секунд в начале, Spare — сколько можно накопить, MissTime — штраф за промах; Pace — от какой до какой скорости считать время;
	-- GoldR и GoldBells — узкие золотые ворота; Posts — столбы с колокольчиками; Levels, Narrow, Spin, HandHit — чем дальше, тем труднее
	Midnight = { Duration = 30, Count = 12, Gap = 72, First = 120, Sway = 0.9, R = 9.5, Up = 6.5, Push = 9, Top = 85, Full = 4,
		Slack = 8, Spare = 14, MissTime = 1, GoldTime = 1.5, StarEvery = 6, Pace = {26, 75}, Forks = 3, GoldR = 5.5, GoldBells = 3,
		Posts = 5, PostTime = 2.5, PostHit = 3.6, PostBell = Vector3.new(0, 9.4, -3.2), Levels = 6, Narrow = 0.35, Spin = 1.5, HandHit = 0.5 },
	Avalanche = { Warning = 4, Duration = 40, StartBehind = 150, Speed = 60, Accel = 14, MaxSpeed = 105, -- числа объяснены в EventService.startAvalanche
		NearGap = 90, FarGap = 220, NearMul = 0.9, FarMul = 1.3, PaceUp = 0.35, PaceDecay = 1.5,
		Impact = 95, Reward = 4, Width = 100, Height = 34, KnockRadius = 60 },
},
-- звери у дороги (BeastService). PerSection — встреч на участок (на дальних больше), Where — вес по местности, Any — в любой
Beasts = {
	Enabled = true, PerSection = {3, 5}, Ahead = 480, Behind = 520, Side = {14, 60},
	Any = { PolarBear = 3, Fox = 3, Husky = 1.6, BearFamily = 2.2, HuskyRace = 1.8 },
	Where = {
		Forest = { Yeti = 1.5 }, Taiga = { Yeti = 3 }, Canyon = { Yeti = 2 },
		Frozen = { Seal = 4, SealRoad = 4, PolarBear = 4, IceGolem = 1.5, Yeti = 2 }, Glacier = { IceGolem = 7, Seal = 3, SealRoad = 3, Yeti = 3 }, Volcano = { LavaSlime = 10, PolarBear = 0, Fox = 1, BearFamily = 0, HuskyRace = 0.6 },
		Burnt = { LavaSlime = 4, Fox = 3 }, Bones = { PolarBear = 5, IceGolem = 1 }, Springs = { PolarBear = 1, LavaSlime = 4 },
		Mushroom = { Fox = 5, Yeti = 1, PolarBear = 2 }, Clockwork = { Husky = 3, IceGolem = 3, PolarBear = 1 }, Candy = { Fox = 4, Husky = 3, PolarBear = 1 }, Rocky = { PolarBear = 4, Yeti = 4 },
	},
	-- йети: не больше одного на участок, с участка From. Balls — снежков до погони, Ice — сколько льда на полозья от снежка,
	-- Drop — урон, после которого бросает украденную деталь, Run — сколько секунд уносит, Guard — сколько сидит с ней
	Yeti = { HP = 16, From = 2, Wake = 230, Balls = 3, Every = 1.9, Near = 95, Radius = 7, BallDamage = 12, Ice = 15, Speed = 24, SledSpeed = 58, Chase = 12,
		Damage = 30, Cold = 12, Crash = 34, Drop = 4, Run = 4.5, Guard = 75, Meat = 3, Scrap = 25, Flakes = 4, Gift = 15 },
	PolarBear = { HP = 9, Wake = 24, Hear = 48, Speed = 18, Chase = 14, SledSpeed = 44, Damage = 30, Cold = 12, Crash = 34, Meat = 3, Scrap = 8 },
	IceGolem = { HP = 11, Wake = 120, Range = 190, Every = 3.4, Speed = 7, Crash = 40, Damage = 25, Radius = 8, Scrap = 12, Flakes = 2 },
	LavaSlime = { HP = 1.5, Count = {2, 4}, Wake = 85, Speed = 25, Crash = 46, Damage = 18, Scrap = 3,
			Touch = 3.5, Blast = 9, Burn = 12, Heat = 15, SledDamage = 26 },
	Fox = { Notice = 70, Lead = 24, Speed = 26, Stash = {90, 150}, Scrap = {15, 25}, Flakes = 2 },
	Husky = { FeedRange = 9 },
	Seal = { Fish = 2 },
	-- медведица с медвежонком: Start — за сколько до саней выходят, Play — сколько медвежонок сидит посреди дороги, Personal — ближе не подходить
	BearFamily = { Start = 180, Speed = 12, Play = 4, Personal = 11, Flakes = 3 },
	-- гонка: Speed ± Sway — бег собак, Time — секунд до финиша
	HuskyRace = { Speed = 43, Sway = 7, Time = 14, Flakes = 3, Scrap = 10 },
	-- тюлени на дороге: Quiet — скорость, при которой не пугаются, Crash — удар, если наехал
	SealRoad = { Fish = 2, Quiet = 20, Crash = 20 },
},
-- лава: урон игроку, как часто жжёт, удар по саням
Hazards = { LavaDamage = 25, LavaEvery = 1.5, LavaCrash = 45,
	-- опасности местностей (HazardGen ставит, HazardService бьёт): урон людям, износ детали саней, сила удара (Crash)
	TrapDamage = 30, TrapWear = 18, TrapCrash = 36, HoleDamage = 15, HoleCold = 30, HoleCrash = 38,
	CrumbleTime = 0.8, MoverDamage = 30, GeyserCrash = 42, BoilDamage = 14, SporeDamage = 5, Dizzy = 3.5, FireDamage = 9, FireWear = 14, FireEvery = 0.9,
},
-- груз в санях: физические предметы в багажнике, при сильной аварии вылетают
Cargo = {
	Start = {"Axe", "Food", "Firewood"}, -- остальное находят в пути
	GrabRange = 14, -- с какого расстояния можно схватить предмет
	ThrowSpeed = 45,
	BeltKg = 6.5, -- тяжелее этого за спину не убрать (Shared/Belt)
	-- зона саней, в которой можно прикрепить предмет (в координатах Base)
	AttachZone = { Min = Vector3.new(-5, -2, -11), Max = Vector3.new(5, 7, 16) },
	-- вес в руках, кг (Shared/Heft): лёгкое прилипает к руке, тяжёлое отстаёт, качается и замедляет шаг
	Kg = { Pickaxe = 4, Axe = 3, Food = 1.2, Fish = 1, Beans = 0.6, Cocoa = 0.9, Chocolate = 0.2,
		Coffee = 0.4, Tea = 1.4, Bread = 0.7, CanStew = 0.6, CanFish = 0.5, CanPeas = 0.5, CanPeach = 0.6,
		Sausages = 0.8, Apple = 0.2, Honey = 1.1, GiftRed = 2.2, GiftBlue = 2.2, GiftGold = 2.6, GiftBig = 11, GiftHop = 1.8, GiftCozy = 2.2, GiftBoom = 2.2, Medkit = 1.8, EnergyBar = 0.1, Canteen = 1.5, ColdWater = 1.2, IcePop = 0.2, Watermelon = 0.9,
		Firewood = 7, Shovel = 2.5, FuelCan = 14, Ammo = 2.5, Torch = 0.8, Dynamite = 1.5, Battery = 8, Meat = 2, Stone = 12, Planks = 9,
		Pistol = 1.1, Shotgun = 3.6, Revolver = 1.4, Rifle = 4, SMG = 3, Marksman = 6.5, LeverRifle = 3.6, Crossbow = 4.5, FlareGun = 0.8,
		GingerMan = 0.4, Donut = 0.3, SweetCupcake = 0.3, CottonCandy = 0.1, HotChoco = 0.8, StickyGum = 0.3, FizzBottle = 1.6, GumBomb = 1.4, GumBlaster = 2.8, BunkerNote = 0.1 },
	AttachHold = 1, -- сколько держать ЛКМ, чтобы прикрепить предмет к саням
	HotItems = { ColdWater = 14, IcePop = 8, Watermelon = 8 }, -- в ящиках жаркой местности добавляются к обычным
	-- лут конфетной долины: CandyShare — доля предметов отсюда в пряничном сундуке, CandyChance — шанс, что предмет вообще есть
	CandyItems = { GingerMan = 4, Donut = 4, SweetCupcake = 3, CottonCandy = 3, HotChoco = 3, StickyGum = 3, FizzBottle = 3, GumBomb = 3, GumBlaster = 1.5 },
	CandyShare = 0.75, CandyChance = 0.65,
	SpillImpact = 35, SpillChance = 0.6, SpillTwo = 55, -- авария сильнее 35: предмет может вылететь
	CrateItemChance = 0.4, CrateFarAdd = 0.25, -- шанс вещи в ящике: у старта и сколько прибавляется к полюсу
	PartyFood = 0.15, -- за каждого игрока сверх первого: шанс, что в ящике ещё и еда
	PartyFoods = { Food = 3, Beans = 3, Bread = 3, CanStew = 2, CanFish = 2, CanPeach = 2, Tea = 2, Cocoa = 2, Sausages = 2 },
	CrateItems = { FuelCan = 3, Battery = 2.5, Food = 3, Beans = 3, Cocoa = 2, Chocolate = 3, Firewood = 4, Ammo = 7, Shovel = 2, Torch = 2, Dynamite = 2,
		Pickaxe = 2, Axe = 1, Pistol = 1.4, Revolver = 0.6, Shotgun = 0.5, Rifle = 0.4,
		Coffee = 2, Tea = 2, Bread = 3, CanStew = 1.5, CanFish = 1.5, CanPeas = 1.5, CanPeach = 1.5, Sausages = 2, Apple = 3, Honey = 1, EnergyBar = 2, Canteen = 2,
		SMG = 0.4, Marksman = 0.2, LeverRifle = 0.4, Crossbow = 0.5, FlareGun = 0.8 },
	AmmoRange = 24, -- коробка патронов не дальше этого от стрелка (хватает от руля до багажника)
	BoulderScrap = {5, 9},
	Items = {
		Pickaxe  = { Title = "Pickaxe", Icon = "⛏", Text = "Breaks rock piles", Breaks = "Boulder" },
		Axe      = { Title = "Axe", Icon = "🪓", Text = "Cuts 2 trees, then it is blunt: only for log piles and wolves", Breaks = "LogPile" },
		Food     = { Title = "Hot Soup", Icon = "🍲", Text = "+50 warmth", Warmth = 50 },
		Fish     = { Title = "Fresh Fish", Icon = "🐟", Text = "+35 warmth", Warmth = 35 },
		Beans    = { Title = "Canned Beans", Icon = "🍲", Text = "+40 warmth", Warmth = 40 },
		Cocoa    = { Title = "Hot Cocoa", Icon = "🍲", Text = "+60 warmth", Warmth = 60 },
		Chocolate = { Title = "Chocolate", Icon = "🍲", Text = "+20 warmth", Warmth = 20 },
		-- Sips — сколько раз можно съесть или отпить (по Warmth за раз); Speed — быстрее бег {во сколько, секунд};
		-- Insulate — холод тянет тепло слабее {во сколько, секунд}
		Coffee   = { Title = "Hot Coffee", Icon = "🍲", Text = "+25 warmth, run faster for 30 s", Warmth = 25, Speed = {1.25, 30} },
		Tea      = { Title = "Thermos of Tea", Icon = "🍲", Text = "3 sips, +30 warmth each", Warmth = 30, Sips = 3 },
		Bread    = { Title = "Bread Loaf", Icon = "🍲", Text = "2 bites, +20 warmth each", Warmth = 20, Sips = 2 },
		-- консервы: одна банка, разные этикетки (Models.Supply.Can*)
		CanStew  = { Title = "Canned Stew", Icon = "🍲", Text = "+45 warmth", Warmth = 45 },
		CanFish  = { Title = "Canned Fish", Icon = "🐟", Text = "+35 warmth", Warmth = 35 },
		CanPeas  = { Title = "Canned Peas", Icon = "🍲", Text = "+25 warmth, a little faster for 30 s", Warmth = 25, Speed = {1.1, 30} },
		CanPeach = { Title = "Canned Peaches", Icon = "🍲", Text = "+30 warmth, the cold bites less for 40 s", Warmth = 30, Insulate = {0.7, 40} },
		Sausages = { Title = "Sausages", Icon = "🍲", Text = "4 bites, +12 warmth each", Warmth = 12, Sips = 4 },
		Apple    = { Title = "Apple", Icon = "🍲", Text = "+10 warmth, a little faster for 20 s", Warmth = 10, Speed = {1.1, 20} },
		Honey    = { Title = "Jar of Honey", Icon = "🍲", Text = "+30 warmth, the cold bites half as hard for 60 s", Warmth = 30, Insulate = {0.5, 60} },
		EnergyBar = { Title = "Energy Bar", Icon = "🍲", Text = "+15 warmth, run faster for 45 s", Warmth = 15, Speed = {1.2, 45} },
		-- Cool — сколько жары снимает за раз
		BunkerNote = { Title = "Bunker Paper", Icon = "🗝", Text = "The door code of an old bunker" }, -- PuzzleService
		ColdWater = { Title = "Cold Water", Icon = "❄", Text = "3 sips, -35 heat each", Cool = 35, Sips = 3 },
		IcePop   = { Title = "Ice Pop", Icon = "❄", Text = "-45 heat", Cool = 45 },
		Watermelon = { Title = "Watermelon", Icon = "❄", Text = "2 bites, -30 heat each", Cool = 30, Sips = 2 },
		Canteen  = { Title = "Hot Water Flask", Icon = "🍲", Text = "3 sips, +18 warmth each", Warmth = 18, Sips = 3 },
		Firewood = { Title = "Firewood", Icon = "🔥", Text = "Make a campfire anywhere (45 s)", FireTime = 45 },
		Shovel   = { Title = "Shovel", Icon = "⛏", Text = "Knocks ice off the runners", Clear = 25 },
		FuelCan  = { Title = "Fuel Can", Icon = "⛽", Text = "Fuel for the propeller motor", Fuel = 50, Handle = true },
		Battery  = { Title = "Battery", Icon = "🔧", Text = "Charges the electric motor and the hover pads", Charge = 60 },
		Stone    = { Title = "Stone", Icon = "⛏", Text = "Heavy. Put it on a scale" },
		Planks   = { Title = "Planks", Icon = "🪓", Text = "Lay them on a broken bridge" },
		Meat     = { Title = "Raw Meat", Icon = "🍲", Text = "+20 warmth. Wolves and dogs love it", Warmth = 20 },
		-- оружие: Mag патронов в магазине, Damage за дробинку (у волка Wolves.HP), RoundCost патронов из коробки за выстрел
		Pistol   = { Title = "Pistol", Icon = "🔫", Text = "Shoots wolves", Gun = true, Mag = 6, Damage = 1, Pellets = 1, Spread = 0.4, Range = 260, Cooldown = 0.3, Reload = 1.3, RoundCost = 1, Zoom = 58, Sight = "Iron" },
		Shotgun  = { Title = "Shotgun", Icon = "💥", Text = "Strong up close", Gun = true, Mag = 2, Damage = 0.5, Pellets = 8, Spread = 4, Range = 90, Cooldown = 0.55, Reload = 1.8, RoundCost = 2, Zoom = 62, Sight = "Iron" },
		Revolver = { Title = "Revolver", Icon = "🔫", Text = "Hits hard, slow to reload", Gun = true, Mag = 6, Damage = 2, Pellets = 1, Spread = 0.6, Range = 220, Cooldown = 0.55, Reload = 2.2, RoundCost = 1, Zoom = 55, Sight = "Iron" },
		Rifle    = { Title = "Hunting Rifle", Icon = "🔫", Text = "One shot, one wolf. Far range", Gun = true, Mag = 4, Damage = 3, Pellets = 1, Spread = 0.1, Range = 480, Cooldown = 1, Reload = 2.4, RoundCost = 2, Zoom = 30, Sight = "Scope" },
		-- Zoom — поле зрения при прицеливании (ПКМ), Sight: Iron (мушка), RedDot (коллиматор), Scope (оптика). Auto — стреляет, пока зажата ЛКМ
		SMG      = { Title = "SMG", Icon = "🔫", Text = "Sprays bullets while you hold the trigger", Gun = true, Auto = true, Mag = 24, Damage = 0.6, Pellets = 1, Spread = 1.8, Range = 170, Cooldown = 0.09, Reload = 1.8, RoundCost = 1, Zoom = 58, Sight = "Iron" },
		Marksman = { Title = "Marksman Rifle", Icon = "🔫", Text = "Big scope, hits very hard, very far", Gun = true, Mag = 5, Damage = 4, Pellets = 1, Spread = 0.03, Range = 720, Cooldown = 1.3, Reload = 2.6, RoundCost = 2, Zoom = 14, Sight = "Scope" },
		LeverRifle = { Title = "Lever Rifle", Icon = "🔫", Text = "Red dot sight, 8 quick shots", Gun = true, Mag = 8, Damage = 1.6, Pellets = 1, Spread = 0.2, Range = 380, Cooldown = 0.5, Reload = 2.4, RoundCost = 1, Zoom = 45, Sight = "RedDot" },
		Crossbow = { Title = "Crossbow", Icon = "🔫", Text = "Silent and strong, one bolt at a time", Gun = true, Mag = 1, Damage = 3.5, Pellets = 1, Spread = 0.05, Range = 260, Cooldown = 0.4, Reload = 1.4, RoundCost = 1, Zoom = 48, Sight = "RedDot", Silent = true },
		FlareGun = { Title = "Flare Gun", Icon = "🔫", Text = "Lights up the dark where it lands", Gun = true, Mag = 1, Damage = 1.5, Pellets = 1, Spread = 0.3, Range = 200, Cooldown = 0.4, Reload = 1.6, RoundCost = 1, Zoom = 60, Sight = "Iron", Flare = 12 },
		-- Gift — сколько колокольчиков каждому за подарок, довезённый до лагеря (GiftService)
		GiftRed  = { Title = "Red Gift", Icon = "🎁", Text = "Bring it to a camp. Gifts buy New Year things in the lobby", Gift = 1 },
		GiftBlue = { Title = "Blue Gift", Icon = "🎁", Text = "Bring it to a camp. Gifts buy New Year things in the lobby", Gift = 1 },
		GiftGold = { Title = "Golden Gift", Icon = "🎁", Text = "Bring it to a camp. Gifts buy New Year things in the lobby", Gift = 1 },
		-- Hold — столько секунд держать ЛКМ, чтобы использовать (PropClient): случайный щелчок такую вещь не тратит
		GiftBig  = { Title = "Huge Gift", Icon = "🎁", Text = "Heavy! Unwrap it before the camp: there are 3 gifts inside", Gift = 1, Unwrap = 3, Hold = 1.5 },
		GiftHop  = { Title = "Hopping Gift", Icon = "🎁", Text = "It runs away. Catch it and it drops one more gift", Gift = 1, Hop = true },
		GiftCozy = { Title = "Cozy Gift", Icon = "🎁", Text = "It slowly warms everyone around. Bring it to a camp", Gift = 1, Cozy = true },
		GiftBoom = { Title = "Firework Gift", Icon = "🎁", Text = "Bring it to a camp or launch it: beasts run away", Gift = 1, Rocket = true, Hold = 0.8 },
		-- аптечка: друга-призрака возвращает GhostService (E), себе потраченную жизнь — PropService. Лежит только в редких подземельях (Dungeon.Medkit)
		Medkit   = { Title = "Medkit", Icon = "🛟", Text = "Look at a friend's ghost and hold E to bring them back. Or use it to get your own life back", Medkit = true, Handle = true, Hold = 2.5 },
		Ammo     = { Title = "Ammo Box", Icon = "📦", Text = "Keep it near to reload", Rounds = 18 },
		Torch    = { Title = "Torch", Icon = "🕯", Text = "Wolves keep away while you hold it", BurnTime = 120, WolfFear = 10 },
		-- конфетная долина. Patch — чинит самую разбитую деталь саней; AnyMotor — годится любому мотору; Soft — взрыв жвачки: сани и людей не трогает
		GingerMan = { Title = "Gingerbread Man", Icon = "🍲", Text = "+25 warmth, run faster for 40 s", Warmth = 25, Speed = {1.2, 40} },
		Donut    = { Title = "Donut", Icon = "🍲", Text = "2 bites, +25 warmth each", Warmth = 25, Sips = 2 },
		SweetCupcake = { Title = "Cupcake", Icon = "🍲", Text = "+30 warmth, the cold bites half as hard for 90 s", Warmth = 30, Insulate = {0.5, 90} },
		CottonCandy = { Title = "Cotton Candy", Icon = "🍲", Text = "+10 warmth, run very fast for 20 s", Warmth = 10, Speed = {1.45, 20} },
		HotChoco = { Title = "Hot Chocolate", Icon = "🍲", Text = "3 sips, +35 warmth each", Warmth = 35, Sips = 3 },
		StickyGum = { Title = "Sticky Gum", Icon = "🔧", Text = "Fixes the most broken part of the sled", Patch = true },
		FizzBottle = { Title = "Fizz Bottle", Icon = "⛽", Text = "Refuels any motor", Fuel = 60, AnyMotor = true },
		GumBomb  = { Title = "Gum Bomb", Icon = "🧨", Text = "Blows up rocks, logs and wolves. Never hurts your sled", Fuse = 2, Throw = 32, Radius = 18, Damage = 6, SledDamage = 0, Soft = true },
		GumBlaster = { Title = "Gum Blaster", Icon = "🔫", Text = "Sprays gumballs while you hold the trigger", Gun = true, Auto = true, Mag = 40, Damage = 0.7, Pellets = 1, Spread = 2.4, Range = 150, Cooldown = 0.12, Reload = 2, RoundCost = 0.5, NoAim = true }, -- NoAim — ПКМ не целится: шар закрывал бы весь вид
		Dynamite = { Title = "Dynamite", Icon = "🧨", Text = "Blows up rocks, logs and wolves. Throw it and run: it can kill you too", Fuse = 2.5, Throw = 28, Radius = 15, Damage = 5, SledDamage = 20, Kill = 6.5, Hurt = 75 }, -- Kill — ближе этого бросивший погибает, Hurt — урон людям у самого края Kill

	},
},
-- рубка деревьев топором. Размеры: ниже Heights[1], ниже Heights[2], выше
Trees = {
	Range = 8,             -- от игрока до ствола
	Heights = {22, 33},
	Hits = {4, 5, 6},
	Logs = {1, 1, 2},      -- поленьев с дерева
	AxeTrees = 2,          -- столько деревьев валит один топор, потом он тупой
	FallTime = 1.5,
	SledDamage = 10,       -- дерево упало на сани
},
-- камни и льдины у дороги: киркой, как деревья топором. R — половина ширины камня
Mining = {
	Sizes = {5, 8},        -- R меньше Sizes[1], меньше Sizes[2], больше
	Hits = {4, 5, 6},
	Scrap = {4, 8},
	CrystalChance = 0.2, CrystalFlakes = 1, -- вместо лома: снежинки каждому
},
-- места у дороги: изба, пещера, лунка, вышка, груз, самолёт, заправка. Без знаков: игрок замечает их сам
Places = {
	Enabled = true,
	First = {260, 480},  -- первое место от начала дороги
	Gap = {600, 950},    -- между местами
	EndMargin = 320,     -- не ближе к концу дороги (там лагерь)
	MaxCut = 85, MaxFill = 30, -- насколько место можно врезать в склон и насколько насыпать над обрывом, studs
	MaxRise = 9,         -- место, врезанное в склон, не выше этого над снегом у дороги
	MaxSide = 262,       -- дальше от оси дороги мест не ставим (ближе, чем OffRoad.StormAt)
	-- место на своём рельефе: перепад земли под ним, уклон пути от дороги, насколько ниже и выше дороги
	Uneven = 15, PathSlope = 0.55, Below = 25, Above = 55,
	-- постройки в низинах и на террасах: сколько на участок, расстояние от оси, насколько выше или ниже дороги и что там стоит
	Far = { Count = {2, 3}, Side = {165, 236}, Off = 24, Below = 80, Above = 80, Uneven = 20, PathSlope = 0.9, Gap = 380,
		Low = { Fishing = 24, Cave = 20, Plane = 16, Hut = 16, Airdrop = 12, Bunker = 12 },
		High = { Tower = 26, Lab = 16, Runes = 16, Shrine = 16, Hut = 14, Airdrop = 12 } },
	-- Weight — как часто, Side — расстояние от оси дороги до центра, Wolves — шанс стаи на дороге рядом
	Types = {
		Hut     = { Title = "Hunter's Hut", Icon = "🏚", Model = "HunterHut", Weight = 26, Side = {85, 200} },
		Cave    = { Title = "Ice Cave", Icon = "💎", Model = "IceCave", Weight = 16, Side = {100, 220} },
		Fishing = { Title = "Fishing Hole", Icon = "🎣", Model = "FishingHole", Weight = 14, Side = {80, 180} },
		Tower   = { Title = "Watchtower", Icon = "🔭", Model = "Watchtower", Weight = 12, Side = {80, 210} },
		Airdrop = { Title = "Airdrop", Icon = "🪂", Model = "Airdrop", Weight = 12, Side = {130, 220}, Wolves = 0.5 },
		Plane   = { Title = "Crashed Plane", Icon = "🛩", Model = "CrashedPlane", Weight = 10, Side = {100, 205}, Wolves = 0.4 },
		Gas     = { Title = "Gas Station", Icon = "⛽", Model = "GasStation", Weight = 14, Side = {75, 135} },
		-- своя постройка каждой местности (WonderGen строит, WonderService награждает): по одной на участок
		Sawmill  = { Title = "Sawmill", Icon = "🪚", Model = "Sawmill", Weight = 0, Biome = "Forest", Side = {70, 150}, Pad = {29, 16} },
		Lodge    = { Title = "Trapper's Lodge", Icon = "🦌", Model = "TrapperLodge", Weight = 0, Biome = "Taiga", Side = {70, 150}, Pad = {24, 16} },
		Ship     = { Title = "Frozen Ship", Icon = "⚓", Model = "FrozenShip", Weight = 0, Biome = "Frozen", Side = {70, 150}, Pad = {31, 17} },
		Mine     = { Title = "Old Mine", Icon = "⛏", Model = "MineGate", Weight = 0, Biome = "Canyon", Side = {75, 150}, Pad = {27, 21} },
		Temple   = { Title = "Mountain Temple", Icon = "🔔", Model = "MountainTemple", Weight = 0, Biome = "Rocky", Side = {70, 150}, Pad = {25, 20} },
		Palace   = { Title = "Ice Palace", Icon = "👑", Model = "IcePalace", Weight = 0, Biome = "Glacier", Side = {75, 160}, Pad = {27, 21} },
		Forge    = { Title = "Lava Forge", Icon = "🔨", Model = "LavaForge", Weight = 0, Biome = "Volcano", Side = {70, 150}, Pad = {22, 16} },
		BurntHall = { Title = "Burnt Hall", Icon = "🕯", Model = "BurntHall", Weight = 0, Biome = "Burnt", Side = {70, 150}, Pad = {24, 17} },
		DigSite  = { Title = "Mammoth Dig", Icon = "🦣", Model = "DigSite", Weight = 0, Biome = "Bones", Side = {70, 150}, Pad = {24, 16} },
		Bathhouse = { Title = "Bathhouse", Icon = "❄", Model = "Bathhouse", Weight = 0, Biome = "Springs", Side = {70, 150}, Pad = {24, 20} },
		MushHouse = { Title = "Mushroom House", Icon = "🔮", Model = "MushHouse", Weight = 0, Biome = "Mushroom", Side = {70, 150}, Pad = {22, 22} },
		ClockTower = { Title = "Clock Tower", Icon = "🔧", Model = "ClockTower", Weight = 0, Biome = "Clockwork", Side = {70, 150}, Pad = {20, 17} },
		Workshop = { Title = "Santa's Workshop", Icon = "🎁", Model = "SantaWorkshop", Weight = 0, Biome = "Candy", Side = {70, 150}, Pad = {25, 18} },
		-- подземелье: лестница вниз и комнаты с добычей на полу и полках (DungeonGen)
		Dungeon = { Title = "Dungeon", Icon = "🕯", Model = "DgEntrance", Weight = 34, Side = {70, 150}, Pad = {13, 18}, Deep = true },
		-- места с загадками (PuzzleGen строит, PuzzleService ведёт). Pad — площадка больше самой постройки: {полширины, полглубины}
		Runes   = { Title = "Rune Circle", Icon = "🔮", Model = "RuneAltar", Weight = 24, Side = {75, 160}, Pad = {25, 27} },
		Bunker  = { Title = "Old Bunker", Icon = "🔒", Model = "Bunker", Weight = 24, Side = {85, 190} },
		Shrine  = { Title = "Frozen Shrine", Icon = "❄", Model = "Shrine", Weight = 22, Side = {80, 180}, Pad = {24, 24} },
		Vault   = { Title = "Ice Vault", Icon = "🗝", Model = "Vault", Weight = 22, Side = {80, 180}, Pad = {21, 23} },
		Lab     = { Title = "Polar Lab", Icon = "📡", Model = "PolarLab", Weight = 22, Side = {85, 170}, Pad = {25, 20} },
	},
	CrystalHits = 2, CrystalFlakes = {1, 2}, -- кристалл в пещере: ударов киркой и ❄ всем
	FishTime = 3, FishCount = 3,             -- держать E у лунки; рыбы в одной лунке
	AirdropScrap = {18, 30},
	LookRange = 2000, LookTime = 120,        -- с вышки видно места на столько вперёд и столько секунд
},
-- подземелье (DungeonGen): сколько комнат, вещей на полу комнаты, шанс вещи на полке, доля ледяных комнат.
-- Loot — что валяется, Best — находка на столе в самой дальней комнате; CandyShare — доля сладостей в конфетной долине
Dungeon = {
	Rooms = {3, 5}, Floor = {1, 2}, ShelfChance = 0.35, IceRooms = 0.4, Torches = 2, CandyShare = 0.4,
	Loot = { Firewood = 4, FuelCan = 3, Battery = 2, Ammo = 4, Torch = 3, Dynamite = 2, Pickaxe = 2, Shovel = 2, Axe = 1.5,
		Beans = 3, CanStew = 2, CanFish = 2, CanPeas = 2, CanPeach = 2, Bread = 2, Tea = 1.5, Coffee = 2, Chocolate = 2, Honey = 1,
		EnergyBar = 2, Canteen = 1, Pistol = 1.5, Revolver = 1, FlareGun = 1 },
	Best = { Shotgun = 3, Rifle = 3, LeverRifle = 3, Crossbow = 3, SMG = 2, Marksman = 1.5 },
	Medkit = { Big = 0.25, Grotto = 0.3 }, -- аптечка на столе дальней комнаты: шанс в самом большом подземелье и в грибном гроте; в обычных её нет
},
-- что даёт постройка местности: один раз на постройку
Wonders = { Flakes = 3, Hold = 1.5, MineScrap = 20, PalaceFlakes = 10, DigScrap = 22, ForgeScrap = 10, ClockScrap = 18, Morning = 8 },
-- загадки: награда всем, вес на плите; дневник экспедиции: где лежат страницы и сколько за них дают
Puzzles = { Flakes = 10, Scrap = {28, 40}, PlateKg = 2, WrongCold = 10,
	-- листок с кодом бункера: не ближе NoteAhead к саням и NoteGap к двери (метры дороги). Пропал совсем — через NoteLost секунд
	-- ожидания у двери новый ляжет в палатке на NoteBack метров раньше. Jam — на сколько секунд заедает замок: ошибка за ошибкой дольше
	NoteAhead = 150, NoteGap = 220, NoteBack = {170, 260}, NoteLost = 30, Jam = {4, 8, 15} },
Journal = { Flakes = 5, Chance = 0.4, Show = 14, Pages = {
	{ "Nov 3, 1928", "Six of us, two sleds, one map drawn by a man who never came home. The Pole hums at night, he wrote. We laughed." },
	{ "Nov 19, 1928", "Old stones stand along the road. Touch them in the order the wall shows and they sing. Eriksen wept and could not say why." },
	{ "Dec 2, 1928", "We dug the bunker for the winter. I wrote the door code on a paper and left it in a house on the road. My memory freezes first." },
	{ "Dec 9, 1928", "The dogs refuse to pull. Something white walks behind us and never leaves tracks. It keeps its distance. For now." },
	{ "Dec 14, 1928", "Two fires melt the shrine. Inside we found gifts. Fresh paper. No footprints but ours." },
	{ "Dec 17, 1928", "The ground burns under the ice. The mountain is awake. Halvorsen says it is not a mountain at all, it is a chimney." },
	{ "Dec 21, 1928", "Only two of us left on the road. The others stayed in the valley of lights. They looked happy. I could not make them leave." },
	{ "Dec 24, 1928", "I see it. A house with smoke over the roof, where no house can be. Someone opens the door. He knows my name." },
} },
-- обязательные задачи: дорога перекрыта, пока её не откроют (TaskGen, TaskService)
Tasks = {
	Enabled = true,
	EveryKm = 12,           -- преграда на 12, 24, 36… км; рядом большое место — чуть раньше (до Early метров) или на следующем участке
	Head = 500, Tail = 950, Early = 1500, -- Head и Tail — не ближе стольких метров к началу и концу участка
	LastEarly = 2000, Late = 3.5, -- последняя преграда перед полюсом раньше на столько метров; на сколько участков преграда может опоздать
	Reward = 3,             -- снежинок каждому
	RubbleScrap = 12,
	MeltTime = 40,          -- секунд, за которые лёд растопил бы один огонь; два — вдвое быстрее. Одного хватает только на половину
	WoodStock = 3,          -- дров, которые всегда можно найти
	BridgeNeed = 40, PersonKg = 14, BridgeSpeed = 16, -- кг, чтобы мост лёг; вес человека; градусов в секунду
	CableLen = 104, CableSlow = 0.82,
	Noise = { Horn = 14, Shot = 13, Blast = 65, Bell = 24, Motor = 2.5, Decay = 2.6 }, -- шум до обвала 100, Decay — в секунду
	BuryRange = 46,         -- кто ближе к валу, того сметает
	Planks = 4,
	Wind = { Cold = 1.25, Shelter = 24, Every = {7, 12}, Time = 1.6, Push = 6 }, -- тропа: холод в секунду, укрытие у костра, порывы
},
-- большие места на своих километрах (LandmarkGen, LandmarkService). Без знаков и меток: видно самих.
-- На участке с таким местом нет развилки, погода начинается после него
Landmarks = {
	Enabled = true,
	List = {
		{ Id = "WeatherStation", Km = 15 },
		{ Id = "FrozenFalls", Km = 35 },
		{ Id = "HerdersVillage", Km = 55 },
		{ Id = "Icebreaker", Km = 75 },
	},
	Before = 160, After = 110,  -- спокойная дорога до и после ровного куска, studs
	HoldTime = 1.2,
	GeneratorFuel = 2, GeneratorScrap = 15, StationScrap = {30, 40}, ForecastStages = 2, -- метеостанция: топлива, ⚙ в ящике, на сколько участков прогноз
	-- деревня: сколько вещей купят и по какой цене, ⚙; рыба ещё и греет всех в SoupRange
	TradeLimit = 8, TradeDefault = 4, SoupRange = 40, ReindeerCost = 60,
	TradePrice = { Fish = 8, FuelCan = 7, Dynamite = 8, Ammo = 5, Firewood = 3, Pistol = 12, Revolver = 14, Shotgun = 16, Rifle = 18,
		SMG = 18, Marksman = 22, LeverRifle = 18, Crossbow = 16, FlareGun = 10 },
	HoldCrates = {3, 4},        -- ящиков в разломе ледокола
},
-- обстановка вокруг мест и стоянок (Clutter): сугробы, шины, ветки, хлам
Clutter = {
	Enabled = true,
	Amount = 1.25,           -- множитель количества вещей
	Reach = 22,              -- на столько studs вокруг площадки
	WallDrifts = {3, 5},     -- сугробы у стен
	RimDrifts = {4, 7},      -- сугробы вокруг двора
},
-- лес и камни за дорогой (TrackGen)
Forest = {
	Step = 6, StepDense = 5, -- одно дерево или камень на столько studs дороги с каждой стороны (Dense — тайга)
	Width = 285,               -- на столько от края дороги
	Glade = -0.2,              -- поляны: чем больше, тем их больше (шум от -0.5 до 0.5)
	Grove = {10, 18},          -- деревьев и камней в роще за каждой постройкой
	StopSide = 55,             -- стоянки дальше от дороги на случайную величину до этой
},
-- рельеф вокруг дороги (Relief) и дальний план (Horizon на клиенте)
Relief = {
	Reach = 380,         -- досюда холмы и низины, дальше поднимаются горы
	Outer = 560,         -- земля на столько от оси дороги: метель (OffRoad) убивает раньше
	Segment = {320, 620}, -- длина отрезка одного вида местности
	RoadFade = 260,      -- на скольких studs дорога прошлой местности переходит в новую
	Blend = 160,         -- переход между видами
	GorgeDepth = 130,    -- ущелье под мостом
	Budget = 0.008,      -- секунд работы за кадр при постройке
	StartBudget = 0.03,  -- то же для первого участка: никто ещё не едет
	-- как часто какой вид: долина, обрыв с одной стороны, гребень, поле, стены с двух сторон,
	-- Terrace — низина и терраса, Basin — низины с обеих сторон (туда можно съехать)
	Kinds = {
		Forest = { Valley = 35, Ledge = 20, Ridge = 10, Terrace = 35, Basin = 10 },
		Taiga  = { Valley = 40, Ledge = 20, Terrace = 40 },
		Frozen = { Open = 45, Valley = 15, Ledge = 10, Basin = 20, Terrace = 20 },
		Canyon = { Walls = 50, Ledge = 25, Terrace = 25 },
		Rocky  = { Ledge = 35, Valley = 15, Ridge = 20, Terrace = 30 },
		Glacier = { Walls = 25, Ledge = 25, Valley = 20, Terrace = 30 },
		Volcano = { Ledge = 35, Ridge = 20, Valley = 20, Terrace = 25 },
		Burnt  = { Valley = 35, Ledge = 25, Terrace = 40 },
		Bones  = { Open = 45, Valley = 20, Basin = 35 },
		Candy  = { Valley = 35, Open = 25, Terrace = 40 },
		Springs = { Valley = 30, Ledge = 20, Open = 10, Terrace = 40 },
		Mushroom = { Valley = 40, Ledge = 20, Terrace = 40 },
		Clockwork = { Walls = 25, Valley = 25, Ledge = 20, Terrace = 30 },
	},
	FallBelow = 88, -- сани ниже дороги на столько: возврат (низины до 75 — не падение)
},
-- вне дороги ездить можно, но далеко от неё сначала подсказка, потом метель, которая убивает (OffRoadService).
-- расстояния — от оси ближайшей дороги; придорожные места стоят не дальше Places.MaxSide
OffRoad = {
	HintAt = 190,   -- подсказка со стрелкой к дороге, ветер усиливается
	StormAt = 285,  -- начинается смертельная метель
	FullAt = 345,   -- полная сила
	Cold = 16,      -- тепла в секунду при полной силе
	-- пешком далеко от саней: метель начинается на SledAt studs, полная (но слабее, SledMax) на SledFull
	SledAt = 480, SledFull = 640, SledMax = 0.6,
	Damage = 40,    -- здоровья в секунду, когда тепла не осталось
	Harsh = 2,      -- ещё дальше метель злее: к концу земли холод и урон растут на столько
	PitAt = 88, PitFull = 125, -- дно обрыва: ниже дороги на столько начинается и набирает силу метель
	SnowDrag = 0.12, SnowResist = 3, -- глубокий снег тормозит сани: доля скорости и постоянная часть
	WindDrag = 0.6, -- то же от метели при полной силе
	Climb = 0.5,    -- по целине сани толкают в гору с таким уклоном (синус угла)
},
Horizon = {
	Center = Vector3.new(12000, 1500, 0), -- центр большого кольца, по которому идёт дорога (RunManager)
	CloudDrop = 210,     -- море облаков ниже саней на столько
},
-- бесконечная трасса: участки генерируются на ходу, в конце каждого лагерь
Track = {
	FirstLength = 3000,
	SectionLength = {3400, 3800},
	CampEvery = 2, -- лагерь в конце каждого второго участка: между лагерями около 7 км
	ForkChance = 0.75, -- доля участков с развилкой (две дороги расходятся насовсем, без знаков; дальше едем по выбранной)
	FinishDistance = 100000, -- Северный полюс
	-- старт с базового лагеря: участки 4, 7, 10, ... (~каждые 10 км), открывается, когда игрок доехал до этого лагеря
	StartEvery = 3,
	StartScrapPerStage = 15, -- с собой в дорогу: ⚙ на улучшения за пропущенные лагеря
	SlotX = 8000, -- участки строятся поочерёдно в двух местах мира
	SectionReward = {6, 1, 12}, -- ❄ за участок: 6 + 1 за каждый следующий, не больше 12; лагерь платит сразу за CampEvery участков
	Milestone = 10000, MilestoneReward = 10, -- каждые 10 км
},
-- волки: стая выбегает на контрольных точках. Быстрее толкания ногами, медленнее спуска
Wolves = {
	Ahead = 420,    -- стая появляется у дороги, когда сани ближе этого, и ждёт там
	WakeDist = 75,  -- бросается, когда игрок ближе этого или в неё выстрелили
	Side = {26, 58}, -- от края дороги
	PassedDist = 380, -- проехали мимо: стая исчезает
	SafeDist = 600, SafeTime = 90, -- стаи не приходят, пока сани не отъехали от старта на SafeDist и не прошло SafeTime секунд езды
	Count = 3,
	Speed = 31,
	ChaseTime = 20, -- погоня недолгая: не «душат» всю дорогу
	BaitRange = 60, BaitTime = 14, -- мясо на снегу: с какого расстояния учуют и сколько волко-секунд едят
	GiveUpDist = 170,
	BiteRange = 9, BiteDamage = 3, BiteCooldown = 2, -- сани волки не трогают: кусают едущих
	RiderBiteWarmth = 0.5, -- сколько тепла теряет едущий за укус: BiteDamage (у вожака Alpha.Bite) x это; по одному укусу за BiteCooldown на игрока
	KnockRange = 4, KnockWarmth = 6, KnockRagdoll = 1.5, KnockCooldown = 9,
	FireFear = 26, -- ближе к огню не подходят
	HP = 3, Scrap = 2, -- здоровье волка и лом за убитого
	HitStun = 0.5,     -- раненый волк спотыкается
	Rest = 75,         -- после ушедшей или перебитой стаи столько секунд волков нет
},
-- сборка саней руками на старте (как в The Long Drive): голый кузов, рядом лежат полозья и сиденья,
-- каждая деталь отдельно. Несут к саням (E), у подсвеченного силуэта ставят (удержание ЛКМ).
-- Без полозьев не уехать, без сидений некуда сесть. Группа: какая роль скина (SledLook) скрыта, пока
-- группа не собрана вся; до тех пор поставленные детали видны отдельными брусками.
-- Shape и X/Z/Back повторяют runner() и seat() из blender/sled_models.py. Lay — где лежит, в осях саней
-- (x вправо, z назад)
Kit = {
	Enabled = true,
	Groups = {
		Runners = { Role = "Metal", Decor = "Runners" },
		Seats   = { Role = "Seat", Decor = "Seats" },
	},
	Items = {
		RunnerL = { Title = "Left runner", Group = "Runners", Shape = "Runner", X = -2.6, Lay = Vector3.new(16, 0, 14) },
		RunnerR = { Title = "Right runner", Group = "Runners", Shape = "Runner", X = 2.6, Lay = Vector3.new(19, 0, 14) },
		Seat1   = { Title = "Front seat", Group = "Seats", Shape = "Seat", Z = -3.9, Back = true, Lay = Vector3.new(-18, 0, 6) },
		Seat2   = { Title = "Seat", Group = "Seats", Shape = "Seat", Z = -0.3, Back = true, Lay = Vector3.new(-18, 0, 10) },
		Seat3   = { Title = "Seat", Group = "Seats", Shape = "Seat", Z = 3.3, Back = true, Lay = Vector3.new(-18, 0, 14) },
		Seat4   = { Title = "Back seat", Group = "Seats", Shape = "Seat", Z = 6.9, Back = false, Lay = Vector3.new(-18, 0, 18) },
	},
	-- детали на старте раскиданы вокруг саней: от Min до Max шагов, не ниже и не выше саней больше чем на Drop
	Scatter = { Min = 26, Max = 80, Drop = 14 },
	-- первый забег в жизни (Best Stage хозяина группы = 0): эти детали лежат на виду перед санями, остальные ищут во дворе
	First = { Seat1 = Vector3.new(-9, 0, -17), RunnerL = Vector3.new(-14, 0, -12), RunnerR = Vector3.new(-17, 0, -12) },
},
-- новые враги (TZ_Stages, этап 2)
Enemies = {
	-- альфа-волк бежит со стаей: с участка From днём с шансом DayChance, ночью всегда.
	-- пока жив, стая не убегает; убит — стая бежит, команде Scrap ⚙, добившему Flakes ❄
	Alpha = { Enabled = true, From = 6, DayChance = 0.3, HP = 8, Bite = 6, SpeedAdd = 4, Scrap = 10, Flakes = 2 },
	-- олени: днём в лесу и тайге стадо переходит дорогу впереди саней, раз за участок с шансом Chance.
	-- наезд — авария и Damage саням; выстрел пугает стадо, оно убегает с дороги
	Deer = { Enabled = true, HP = 3, Meat = 2, Chance = 0.4, Count = {4, 7}, Damage = 15, Biomes = {"Forest", "Taiga"},
		AheadTime = 4, Ahead = {100, 260}, Cross = 30, Speed = 9, FleeSpeed = 30, MinSledSpeed = 25, After = {15, 60},
		-- олени у дороги: Wake — с какого расстояния оживают, Shy — ближе подпускают только с едой в руках (Food).
		-- Накормил — бежит рядом с санями Help секунд и тянет: скорость в HelpMul раз выше, потом выкапывает подарок
		Wild = { Wake = 190, Max = 7, Shy = 24, Feed = 9, Help = 90, HelpMul = 1.15, Bump = 26,
			Food = { Apple = true, Bread = true, EnergyBar = true, Honey = true, GingerMan = true, SweetCupcake = true, Donut = true, CottonCandy = true, Watermelon = true },
			Gifts = { "FuelCan", "Battery", "Honey", "Dynamite", "Ammo", "Torch" } } },
	-- вороны-воришки (CrowService): раз в Every участков стая из Count ворон уносит незакреплённый груз
	-- из саней и прицепа на FlyAway studs в сторону от дороги; попал в ворону — она роняет предмет
	Crows = { Enabled = true, Every = {2, 3}, Count = 3, HP = 1, FlyAway = {80, 120} },
},
	ClassBonus = {
		ScavengerScrap = 1.5,
		FirekeeperGain = 2, FirekeeperDrain = 0.85, FirekeeperShare = 0.5,
		StuntmanDamage = 0.7, StuntmanRagdoll = 0.5,
		StuntmanFall = 0.5, StuntmanFallKill = 1.2, -- падение пешком: урон и скорость, с которой оно убивает
		CookShare = 0.4, CookRange = 16,            -- повар ест: друзьям рядом достаётся такая доля его тепла
		LumberjackLogs = 1,                         -- столько поленьев сверх обычного с дерева
		MechanicDamage = 0.75, LumberjackHits = 2, CookWarmth = 1.5, HunterDamage = 1.5, ScoutSpeed = 1.15,
	},
	-- снежинки за путь. Считаем километры, которые игрок проехал сам (RunManager): друг, севший у полюса, получит долю.
	-- Marks — один раз за всё время: {км, ❄}; FirstCamp — первый лагерь, FirstPole — первый полюс
	Rewards = { Finish = 300, FullKm = 80, -- со стольких своих км полюс платит всё, меньше — долю
		PoleKm = 50,                       -- столько своих км, чтобы полюс засчитался
		FirstPole = 200, FirstCamp = 20, NoDeath = 150,
		Marks = { {1, 10}, {10, 20}, {20, 30}, {30, 40}, {40, 50}, {50, 60}, {60, 70}, {70, 80}, {80, 90}, {90, 100} } },
	Run = {
		Lives = 2,              -- столько жизней на забег: погиб последнюю — дальше летишь призраком рядом с друзьями (GhostService)
		ReviveTime = 3,         -- держать E на призраке друга с аптечкой в руках: столько секунд
		OutShow = 2,            -- выбыли все, сцена гибели почти кончилась: через столько секунд забег кончается
		LegFull = 0.8,          -- проехал с группой такую долю пути до лагеря — награда лагеря целиком, меньше — по доле
		OutWait = 90,           -- последний живой вылетел из игры: столько секунд ждём, что он вернётся
		RepairTimeout = 30,     -- сани сломаны и не починены → забег провален
		FrozenFailTime = 4,     -- все замёрзли дольше этого → провал
		-- первый раз за забег не провал: у саней загорается запасной костёр (секунд), всем столько тепла
		LastFire = { Warmth = 80, Time = 60 },
		ColdBack = 15,          -- вышел замёрзшим и вернулся: столько тепла, а не полная шкала
		RestartDelay = 45,      -- праздник на полюсе: столько секунд до лобби
		FinishShow = 7,         -- через столько секунд после финиша показать итоги
		-- падение пешком: с такой скорости удар о землю бьёт, с такой убивает (studs/с)
		FallHurt = 108, FallKill = 160,
		Back = { Max = 50, Min = {30, 20, 15} }, -- гибель: возвращаешься со своим теплом, но не больше Max и не меньше Min (1-я, 2-я, 3-я и дальше за забег)
		FallTear = 3,           -- сани упали в пропасть: столько деталей оторвёт
		FarFromSled = 600,
	},
	-- запчасти саней (ТЗ, раздел 5А). Slot — в слоте стоит одна запчасть; Model — имя в ServerStorage.Models.Sled.
	-- Mul умножает атрибут саней, Add прибавляет, Set выставляет. В игре работают SpeedMul, SteerMul
	-- и всё у деталей с Icon и Text (их находят по дороге, только они изнашиваются); атрибуты остальных (Set) ждут своих механик.
	-- Pair — на санях их две, а находят и ставят по одной; значение — название одной штуки. Модели <Model>One и <Model>OneL
	-- (правая и левая). Прибавка — от пары; один фонарь светит за себя, одна решётка держит половину волков (Half — подпись).
	-- Lay — поворот детали, когда она лежит на снегу; Pack — модель, которой она лежит (тент скатан в рулон).
	Parts = {
		Enabled = true,
		RunnersSteel = { Slot = "Runners", Title = "Steel runners", Pair = "Steel runner", Model = "PartRunnersSteel", Lay = CFrame.Angles(0, 0, math.pi / 2), Mul = { SpeedMul = 1.1 },
			Icon = "⛸", Text = "+10% speed. Ice wears them twice as fast" },
		Skis         = { Slot = "Runners", Title = "Wide skis", Pair = "Wide ski", Model = "PartSkis",         Set = { DeepSnowProof = true },
			Icon = "🎿", Text = "Half the drag in deep snow. Climbs steeper hills" },
		Spikes       = { Slot = "Runners", Title = "Spiked runners", Pair = "Spiked runner", Model = "PartSpikes", Lay = CFrame.Angles(0, 0, math.pi / 2),       Mul = { SpeedMul = 0.95 }, Set = { IceGrip = true },
			Icon = "🦔", Text = "Much better grip on ice. -5% speed" },
		Tracks       = { Slot = "Runners", Title = "Tracks", Pair = "Track", Model = "PartTracks",       Mul = { SpeedMul = 0.85 }, Set = { DeepSnowProof = true, DriftProof = true },
			Icon = "🚜", Text = "Drive through blocked passes and deep snow. -15% speed" },
		Hover        = { Slot = "Runners", Title = "Hover cushion", Model = "PartHover",        Mul = { SpeedMul = 1.1, SteerMul = 0.75 }, Set = { Hover = true, DeepSnowProof = true, DriftProof = true },
			Icon = "🛷", Text = "+10% speed. Floats over drifts and thin ice. Turns and brakes worse" },
		Sail         = { Slot = "Engine", Title = "Sail",            Model = "PartSail",     Set = { Engine = "Sail" },
			Icon = "⛺", Text = "Free wind while you hold W. Twice as strong in storms" },
		Reindeer     = { Slot = "Engine", Title = "Reindeer team",   Model = "PartReindeer", Lay = CFrame.new(0, -1.35, 0) * CFrame.Angles(math.rad(6.6), 0, 0), Set = { Engine = "Reindeer" },
			Icon = "🦌", Text = "Pulls without fuel while you hold W. Weaker at night and in blizzards" },
		Boiler       = { Slot = "Engine", Title = "Steam boiler",    Model = "PartBoiler",   Set = { Engine = "Boiler" },
			Icon = "🔥", Text = "Shift: steam power. Eats firewood, warms the crew, loves hills" },
		Jet          = { Slot = "Engine", Title = "Jet turbine",     Model = "PartJet",      Set = { Engine = "Jet" },
			Icon = "🚀", Text = "Shift: insane speed. Drinks fuel twice as fast" },
		Huskies      = { Slot = "Engine", Title = "Husky team",      Model = "PartHuskies",  Set = { Engine = "Huskies" },
			Icon = "🐺", Text = "Six dogs pull while you hold W, day and night" },
		Propeller    = { Slot = "Engine", Title = "Propeller motor", Model = "PartEngine",   Set = { Engine = "Propeller" },
			Icon = "🚁", Text = "Driver: hold Shift to boost. Burns fuel" },
		EMotor       = { Slot = "Engine", Title = "Electric motor",  Model = "PartEMotor",   Set = { Engine = "EMotor" },
			Icon = "🔧", Text = "Shift: silent, wolves don't hear it. Runs on batteries" },
		Rockets      = { Slot = "Engine", Title = "Firework rockets", Model = "PartRockets", Set = { Engine = "Rockets" },
			Icon = "🚀", Text = "Driver: Shift for a rocket dash. 3 per camp" },
		DonutWheels = { Slot = "Runners", Title = "Donut wheels", Pair = "Donut wheel", Model = "PartDonutWheels", Pack = "PartDonutWheelsPack", Mul = { SpeedMul = 1.05 }, Set = { RollOver = true },
			Icon = "🛷", Text = "+5% speed. Roll right over small rocks and logs. Slippery on ice" },
		RunWheel     = { Slot = "Engine", Title = "Run wheel",       Model = "PartRunWheel", Set = { Engine = "RunWheel" },
			Icon = "🤸", Text = "Get in with F, run with W: no fuel. Shift swaps the runner" },
		SodaGeyser   = { Slot = "Engine", Title = "Soda geyser",     Model = "PartSodaGeyser", Set = { Engine = "SodaGeyser" },
			Icon = "💥", Text = "Bumps shake the soda. Shift: blast the sled up and forward" },
		GumTurret    = { Slot = "Rear",   Title = "Gum turret",      Model = "PartGumTurret", Set = { GumTurret = true },
			Icon = "🔫", Text = "Riders with empty hands: hold right mouse to shoot" },
		CandyMagnet  = { Slot = "Sides",  Title = "Candy magnets", Pair = "Candy magnet", Half = "One magnet reaches half as far", Model = "PartCandyMagnet",
			Icon = "🎁", Text = "Pull small roadside finds onto the sled while you ride" },
		Plow      = { Slot = "Front",  Title = "Snow plow",  Model = "PartPlow",      Mul = { SpeedMul = 0.95 }, Set = { PlowDamageMul = 0.5 },
			Icon = "🚜", Text = "Smashes 3 rock or log piles at speed, then breaks" },
		WolfGuard = { Slot = "Sides",  Title = "Wolf guards", Pair = "Wolf guard", Half = "One guard stops every second bite", Model = "PartWolfGuard", Set = { WolfProof = true },
			Icon = "🛡", Text = "Two guards: wolves can't bite riders" },
		Canopy    = { Slot = "Top",    Title = "Canopy",     Model = "PartCanopy", Pack = "PartCanopyPack",    Set = { BlizzardColdMul = 0.65 },
			Icon = "⛺", Text = "Riders freeze a third slower at night, in storms and in the far north" },
		Stove     = { Slot = "Rear",   Title = "Stove",      Model = "PartStove",     Set = { HasStove = true },
			Icon = "🔥", Text = "Add firewood to warm everyone" },
		Trailer   = { Slot = "Hitch",  Title = "Trailer",    Model = "PartTrailer",   Mul = { SteerMul = 0.85 }, Set = { CargoMul = 2 },
			Icon = "🔗", Text = "More room for cargo, turns slower. Can break loose" },
		Lanterns  = { Slot = "Lights", Title = "Lanterns", Pair = "Lantern", Half = "One lantern lights its side of the road", Model = "PartLanterns",  Set = { LightRange = 2 },
			Icon = "💡", Text = "Two lanterns: see further in blizzards" },
	},
	-- Геймпасс x2 ❄: DoubleSnowflakesPass = 0 — выключен совсем. С номером, но пока DoubleSnowflakesOpen = false, кнопку видят только
	-- DoubleSnowflakesTesters (UserId) — для пробной покупки; true — видят все
	Monetization = { DoubleSnowflakesPass = 0, DoubleSnowflakesOpen = false, DoubleSnowflakesTesters = {} :: {number}, InstantRepairProduct = 0 },
	Camera = { BaseFov = 70, MaxFov = 92, FovSpeed = 100, ShakeTime = 0.45, ShakeMax = 1.2 },

	-- M2: высота в HUD. Считается из Distance, не из Y.
	Altitude = { StartMeters = 8848, Milestone = 1000 },

	-- M6: награда за стиль. Считает сервер; при Enabled = false игра ведёт себя как раньше.
	Style = {
		Enabled = true,
		CapPerSection = 8,
		AirTime = { MinTime = 2, Height = 6, StudsPerFlake = 100 },
		NearMiss = { Distance = 4, MinSpeed = 30, Reward = 1, Cooldown = 2 },
		CleanRun = { Distance = 1000, Reward = 2 },
		Drift = { MinTime = 1.5, MinLateral = 8, MinSpeed = 12, Reward = 1, Cooldown = 4 },
	},

	-- M7: правила пешей игры. Сани ждут, отставший возвращается, тепло уходит быстрее.
	OnFoot = {
		Enabled = true,
		WalkSpeed = 16,
		ShoulderMul = 0.7,
		ShoulderDistance = 120,
		WaitDistance = 60,
		LeftBehindDistance = 400,
		LeftBehindTime = 20,
		ReturnWarmth = 30,
		DrainRiding = 0.35, -- как Config.Warmth.DrainRiding
		OnFootMul = 1.3,    -- пешком у дороги: 0,46 в секунду, ~3,7 мин
		WildMul = 2,        -- дальше ShoulderDistance (самолёт, груз): 0,7 в секунду, ~2,4 мин
		TorchBonus = 0.5,
		-- пешком по ледяной дороге: разгон и торможение с инерцией (IceSlide на клиенте)
		IceSlide = true, IceSpeed = 17, IceAccel = 20, IceFriction = 5,
		HornCooldown = 3, -- гудок саней (H)
		-- бег на Shift пешком: выносливость тратится на бегу, копится, когда не бежишь.
		-- Выдохся до нуля — бежать снова можно, когда наберётся Recover
		Sprint = { Mul = 1.6, Max = 100, Drain = 16, Regen = 22, RegenDelay = 0.8, Recover = 35 },
	},

	-- мотор с винтом: тянет, пока водитель держит кнопку и есть топливо
	Engine = {
		Thrust = 30,               -- studs/s^2
		FadeFrom = 75, FadeTo = 100, -- на этих скоростях тяга сходит на нет
		Tank = 100, StartFuel = 50, -- сколько топлива в найденном моторе
		Burn = 2,                  -- топлива в секунду
		NoiseTime = 40,            -- через столько секунд работы на шум приходит стая волков
	},
	-- моторы на Shift: тяга и на каких скоростях она сходит на нет, расход из бака в секунду, чем заправлять.
	-- Loud — слышат волки и медведи; Warm — греет едущих; Climb — груз не мешает; Refill — сколько даёт одно полено
	Motors = {
		Propeller = { Thrust = 30, FadeFrom = 75, FadeTo = 100, Burn = 2, Item = "FuelCan", Loud = true },
		Jet = { Thrust = 46, FadeFrom = 95, FadeTo = 128, Burn = 4, Item = "FuelCan", Loud = true },
		EMotor = { Thrust = 23, FadeFrom = 58, FadeTo = 76, Burn = 1.4, Item = "Battery" },
		Boiler = { Thrust = 25, FadeFrom = 48, FadeTo = 66, Burn = 1.1, Item = "Firewood", Refill = 40, Warm = 1.5, Climb = true, Loud = true },
	} :: {[string]: any},
	-- парус: тянет, пока держат W; в метель и шквал сильнее
	Sail = { Thrust = 9, MaxSpeed = 48, StormMul = 2.2, StormSpeed = 78 },
	Huskies = { Thrust = 17, MaxSpeed = 54, NightMul = 1 },
	-- прицеп на шарнире (TrailerService): масса — доля от саней, поворот до Yaw°, отцепка при ударе сильнее DetachAt
	Trailer = {
		Enabled = true,
		MassShare = 0.4,
		Yaw = 70,
		DetachAt = {45, 60}, DetachChance = {0.25, 0.5},
		SpillLoose = 0.6, SpillAttached = 0.25,
		HitchWear = 30, HitchRange = 14, -- HitchRange — с какого расстояния до крюка прицеп можно прицепить
		LostFar = 900, -- брошен дальше этого (или упал под карту) — потерян, крюк свободен
		Grip = 7,
		AttachZone = { Min = Vector3.new(-3.2, -1, -6.5), Max = Vector3.new(3.2, 6, 6.5) }, -- в координатах TrailerBody
	},
	-- детали конфетной долины (CandySledService, SledController): Set — какие это, FindMul — во сколько раз чаще они в долине
	CandyParts = {
		Set = { DonutWheels = true, CandyMagnet = true, RunWheel = true, SodaGeyser = true, GumTurret = true },
		FindMul = 6,
		-- пончики переезжают камни и брёвна не выше MaxTop на скорости от MinSpeed; на льду сцепление слабее
		Wheels = { MaxTop = 7, MinSpeed = 12, IceGrip = 0.45, Radius = 2.23 },
		-- беличье колесо: бегун тратит силы (0–100), уставший тянет слабо; без бегуна водитель крутит сам, на Crank от силы
		RunWheel = { Thrust = 24, MaxSpeed = 60, Drain = 5, Regen = 7, Tired = 40, MinPower = 0.3, Crank = 0.45, CrankDrain = 7, Warm = 0.8 },
		-- гейзер: давление растёт от кочек (Bump за stud/с рывка) и понемногу на ходу (Roll в секунду); прыжок с Min
		Geyser = { Min = 30, Bump = 0.45, Roll = 1.5, Up = {24, 56}, Forward = {8, 26}, Cooldown = 1, Wear = 4 },
		Turret = { Mag = 40, Refill = 6, RefillDelay = 1.2, Cooldown = 0.16, Damage = 0.8, Range = 170, Spread = 1.2, Wear = 0.04 },
		Magnet = { Range = 26, Half = 15, MaxKg = 3, MinSpeed = 6 },
	},
	-- ракеты: Shift — заряд горит Time секунд и разгоняет сани на Accel в секунду, пока они медленнее MaxSpeed;
	-- заряды восстанавливаются в лагере
	Rockets = { Charges = 3, Time = 3, Accel = 24, MaxSpeed = 95 },
	-- оленья упряжка: тянет без топлива, пока водитель держит W
	Reindeer = { Thrust = 14, MaxSpeed = 45, NightMul = 0.7 },
	-- износ деталей: 100 новая, 0 сломана и не работает, пока не починят
	Care = {
		PlowUses = 3,       -- отвал: столько завалов сносит, потом разваливается
		GuardBite = 1.5,    -- решётка: за укус, который она отбила
		EngineRun = 0.6,    -- мотор: за секунду работы
		CanopyBlizzard = 0.25, -- тент: за секунду метели
		RunnersIce = 0.2, RunnersSteelIce = 0.4, -- полозья: за 100 studs по льду и камню
		Warn = 40,          -- ниже — предупреждение: ещё один-два сильных удара, и детали нет
	},

	-- M8: печка на санях. Одно полено = 60 с; греет сидящих и стоящих рядом.
	Stove = {
		Enabled = true,
		RequiresPart = true, -- печка должна стоять на санях (слот Rear)
		BurnTime = 60,
		WarmthPerSec = 4,
		Radius = 12,
		PromptDistance = 14,
	},

	-- M8: толкание саней пешком. Сила растёт с числом толкающих.
	Push = {
		Enabled = true, -- посадка теперь по E (SledService), касание сиденья больше не сажает
		Behind = 1, -- толкающий стоит за задним краем саней: от «на 1 stud внутрь»…
		Reach = 6,  -- …до 6 studs позади
		MinDot = 0.4,
		-- толчок руками (ПКМ): сила одного толкающего, кг·studs/с². Ускорение = Force / вес саней,
		-- вес = BodyKg (рама) + LoadKg (поставленные детали и груз, считает PushService):
		-- пустая рама ~27 studs/с², собранные сани ~13, с грузом в 30 кг ~10
		Force = 1100, BodyKg = 40,
		Friction = 0.5, -- трение, пока сани толкают руками (стояночный тормоз в это время отпущен)
		HoldBrake = 20, -- стоящие сани, которые никто не толкает: держит сильнее, чтобы их не сдвигал предмет в руках
		MaxSpeed = 12,
		MaxPushers = 4,
	},

	-- M9: где и как искать запчасти. Слоты и эффекты — в Config.Parts (Opus).
	PartsLoot = {
		Enabled = true,
		LaunchSet = { "Plow", "WolfGuard", "Canopy", "Lanterns", "Stove", "Propeller", "RunnersSteel", "Spikes", "Skis", "Tracks", "Rockets", "Hover", "Sail", "Boiler", "EMotor", "Jet",
			"DonutWheels", "CandyMagnet", "RunWheel", "SodaGeyser", "GumTurret" },
		SpawnPerSection = 2, -- в лесу за участок; ещё 2–3 лежат у изб, заправок и самолётов
		-- как часто попадается деталь (вес). Полозья — в четырёх находках из десяти: купить их нельзя
		Find = { Skis = 3, RunnersSteel = 3, Spikes = 2, Tracks = 1, Lanterns = 2, WolfGuard = 2,
			Plow = 2, Canopy = 2, Stove = 2, Propeller = 1.6, Rockets = 1.3, Hover = 0.7, Sail = 1.4, Boiler = 1.3, EMotor = 1.3, Jet = 0.7,
			DonutWheels = 0.5, CandyMagnet = 0.4, RunWheel = 0.4, SodaGeyser = 0.4, GumTurret = 0.4 }, -- в долине чаще: CandyParts.FindMul
		-- вторая половина пары (и полоз, если на санях меньше двух) всегда есть впереди: в стольких studs от саней
		-- и в стольких от края дороги, чтобы её было видно
		Second = { Ahead = {350, 700}, Side = {6, 20}, Every = 2 },
		SideOffset = {42, 85}, -- от края дороги: за первыми деревьями
		TakeRange = 14,
		InstallReach = 7,           -- деталь ставят, подойдя к саням с любой стороны: столько studs до борта
		InstallTime = 1.2,          -- держать ЛКМ у саней: прикрепить
		WeldTime = 2.5,             -- держать Z: приварить. Удар приваренную не срывает, снимать её дольше (WeldOffTime)
		WeldOffTime = 3,
		OffTime = 1.1, OffRange = 9, -- держать E, чтобы снять деталь со стоящих саней
		CrashMinImpact = 45,
		-- тяжёлую деталь один несёт медленно, с помощником рядом — обычным шагом
		Heavy = { Plow = true, Canopy = true, Stove = true, Propeller = true, Trailer = true, Reindeer = true, Boiler = true, Jet = true, RunWheel = true, SodaGeyser = true },
		CarrySpeedMul = 0.65, HeavySpeedMul = 0.45, HelpRange = 14, HelpKeep = 22,
		-- вес деталей в руках, кг (Shared/Heft); шаг с деталью — Heft.walk(кг), тяжёлая без помощника — не быстрее HeavySpeedMul
		Kg = { RunnerL = 9, RunnerR = 9, Seat1 = 8, Seat2 = 7, Seat3 = 7, Seat4 = 3,
			RunnersSteel = 11, Skis = 8, Spikes = 13, Tracks = 20, Hover = 18,
			Sail = 10, Reindeer = 60, Boiler = 45, Propeller = 34, EMotor = 26, Rockets = 22, Jet = 32, Huskies = 16,
			Plow = 40, WolfGuard = 14, Canopy = 24, Stove = 42, Trailer = 50, Lanterns = 3,
			DonutWheels = 12, CandyMagnet = 7, RunWheel = 34, SodaGeyser = 32, GumTurret = 24 },
		DefaultKg = 12,
		-- цены в лагере, ⚙ за штуку: фонарь и решётка — по одной. Полозьев и моторов в продаже нет, их находят
		ShopOrder = { "Lanterns", "WolfGuard", "Canopy", "Plow", "Stove", "Trailer" },
		ShopCost = { Lanterns = 12, WolfGuard = 15, Canopy = 25, Plow = 30, Stove = 30, Trailer = 40 },
		PlowMinSpeed = 28, -- отвал сносит завал на этой скорости (сам отвал изнашивается: Care.PlowHit)
	},
}
