-- DM2: таблицы лута для Config.POI.
-- Это данные для Opus; M7 подключит их к точкам интереса.
-- Ожидаемые значения — средние за одно посещение, не гарантия.
return {
	Enabled = true,
	MinPerSection = 2,
	MaxPerSection = 3,
	MinSpacing = 500, -- studs между точками

	Types = {
		Hut = {
			Title = "Hunter's Hut",
			Weight = 30,
			MinDist = 60,
			MaxDist = 150,
			Time = 35, -- секунд на обыск
			Risk = "none",
			Loot = {
				Scrap = {8, 20},
				GiftChance = 0.35,
				ItemChance = 0.2,
				Items = {"Axe", "Pickaxe", "Kit"},
			},
			Expected = { Scrap = 14, Snowflakes = 1.75 },
		},

		Truck = {
			Title = "Abandoned Truck",
			Weight = 20,
			MinDist = 60,
			MaxDist = 150,
			Time = 50,
			Risk = "wolf pack may arrive",
			Loot = {
				Scrap = {20, 36},
				GiftChance = 0.15,
				KitChance = 0.6,
				Crates = 2,
				RequiresPickaxe = true,
			},
			Expected = { Scrap = 28, Snowflakes = 0.75 },
		},

		Cave = {
			Title = "Ice Cave",
			Weight = 15,
			MinDist = 80,
			MaxDist = 180,
			Time = 75,
			Risk = "cold x2, needs torch",
			Loot = {
				Crystals = {1, 3},
				CrystalValue = {6, 12},
				ScrapChance = 0.25,
				Scrap = {4, 8},
			},
			Expected = { Scrap = 1.5, Snowflakes = 18 },
		},

		Fishing = {
			Title = "Ice Fishing Hole",
			Weight = 15,
			MinDist = 40,
			MaxDist = 100,
			Time = 20,
			Risk = "thin ice nearby",
			Loot = {
				Food = {1, 2},
				HoldTime = 5,
			},
			Expected = { Scrap = 0, Snowflakes = 0, Food = 1.5 },
		},

		Watchtower = {
			Title = "Watchtower",
			Weight = 10,
			MinDist = 80,
			MaxDist = 180,
			Time = 20,
			Risk = "none",
			Loot = {
				RevealDistance = 2000,
				RevealPOI = true,
			},
			Expected = { Scrap = 0, Snowflakes = 0 },
		},

		Airdrop = {
			Title = "Crashed Cargo",
			Weight = 10,
			MinDist = 150,
			MaxDist = 250,
			Time = 60,
			Risk = "far from the road, smoke marks it",
			Loot = {
				Scrap = {15, 30},
				Gifts = {1, 3},
				PartChance = 0.5,
				RarePart = true,
			},
			Expected = { Scrap = 22.5, Snowflakes = 10 },
		},
	},
}
