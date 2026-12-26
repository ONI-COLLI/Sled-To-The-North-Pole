--!strict
-- Постройки с загадками для PlaceGen: что стоит и где добыча. Сама загадка (код, порядок рун, рычаги) — в PuzzleService:
-- он находит место по метке Puzzle и атрибутам Puzzle (вид) и Origin (начало координат, вход смотрит в -Z).
-- Размеры — из blender/hq_mystery.py (x зеркально, y вверх, z от дороги).
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local Z = Config.Puzzles

return function(h: { ghost: (string, CFrame, Instance) -> BasePart, light: (CFrame, Color3, number, number, Instance) -> () }): {[string]: (any) -> ()}
	local CYAN, WARM = Color3.fromRGB(110, 225, 255), Color3.fromRGB(255, 190, 100)
	local function start(c: any, kind: string)
		c.m:SetAttribute("Puzzle", kind); c.m:SetAttribute("Origin", c.L)
		CollectionService:AddTag(c.m, "Puzzle")
	end
	-- главный ящик загадки: заперт, пока её не решили; внутри много
	local function prize(c: any, cf: CFrame, why: string)
		local b = c.crate(cf)
		b:SetAttribute("Locked", why); b:SetAttribute("Prize", true)
		b:SetAttribute("ScrapMin", Z.Scrap[1]); b:SetAttribute("ScrapMax", Z.Scrap[2]); b:SetAttribute("Items", 3)
	end
	local function page(c: any, cf: CFrame)
		CollectionService:AddTag(h.ghost("JournalSpot", c.L * cf, c.m), "JournalSpot")
	end
	local GUNS = {"Rifle", "Revolver", "Shotgun", "Crossbow", "LeverRifle", "Marksman", "SMG"}
	local FILL: {[string]: (any) -> ()} = {}

	-- четыре камня вокруг алтаря, порядок — на стене позади
	function FILL.Runes(c)
		local at = {{-14, -5}, {14, -5}, {-13, 9}, {13, 9}}
		for i = #at, 2, -1 do local j = c.rng:NextInteger(1, i); at[i], at[j] = at[j], at[i] end
		for i, k in {"A", "B", "C", "D"} do
			local p = c.L * CFrame.new(at[i][1], 0, at[i][2])
			Dress.place("RuneStone" .. k, CFrame.lookAt(p.Position, (c.L * CFrame.new(0, 0, -9)).Position), c.m)
		end
		Dress.place("RuneWall", c.L * CFrame.new(0, 0, 20), c.m)
		prize(c, CFrame.new(0, 1.3, -3.4), "The runes hold it shut. Read the wall")
		h.light(c.L * CFrame.new(0, 7, 0), CYAN, 30, 1, c.m)
		c.part(CFrame.new(-19, 0, -19), 0.7)
		page(c, CFrame.new(3.5, 1.6, 2.5))
	end

	-- за дверью склад. Код из трёх цифр написан снаружи, по цифре на стене
	function FILL.Bunker(c)
		Dress.place("BunkerDoor", c.L * CFrame.new(0, 0.1, -8.4), c.m)
		prize(c, CFrame.new(-0.9, 0.4, 5.3), "It will not budge") -- слева стол с рацией, справа шкаф
		local side = c.crate(CFrame.new(-6.5, 0.4, -1) * CFrame.Angles(0, 1.2, 0))
		side:SetAttribute("Locked", "It will not budge"); side:SetAttribute("Prize", true)
		c.item(GUNS[c.rng:NextInteger(1, #GUNS)], CFrame.new(-6.4, 3.7, 6.4) * CFrame.Angles(0, math.pi / 2, 0))
		c.item("Ammo", CFrame.new(-4, 3.7, 6.3))
		c.item("Battery", CFrame.new(2.4, 0.4, 6.8))
		c.item("CanStew", CFrame.new(3, 0.4, 5.5)); c.item("CanPeach", CFrame.new(3.6, 0.4, 4.2))
		c.part(CFrame.new(4.5, 0.4, 0.5), 1, if c.rng:NextNumber() < 0.6 then "Jet" else nil)
		h.light(c.L * CFrame.new(0, 9, 1), WARM, 26, 1.5, c.m)
		page(c, CFrame.new(1.2, 0.4, 1.4))
	end

	-- лёд перед нишей тает, когда горят все четыре жаровни
	function FILL.Shrine(c)
		Dress.place("ShrineIce", c.L * CFrame.new(0, 0, -4.2), c.m)
		for _, v in {{-13, -15}, {13, -15}, {-19.5, -1}, {19.5, -1}} do Dress.place("Brazier", c.L * CFrame.new(v[1], 0, v[2]), c.m) end
		c.item("Torch", CFrame.new(3.5, 0.2, -17)); c.item("Torch", CFrame.new(-3.5, 0.2, -17), 0.6)
		prize(c, CFrame.new(0, 0.6, 1.2), "Frozen solid")
		c.item("Honey", CFrame.new(-3.6, 0.65, 3))
		c.part(CFrame.new(-20, 0, -20), 0.6)
		h.light(c.L * CFrame.new(0, 9, 2), CYAN, 24, 1.2, c.m)
		page(c, CFrame.new(3.8, 0.65, 2))
	end

	-- ворота открыты, пока на обеих плитах стоит кто-то или лежит что-то тяжёлое
	function FILL.Vault(c)
		Dress.place("VaultGate", c.L * CFrame.new(0, 0.1, -5), c.m)
		for _, x in {-11, 11} do
			Dress.place("PressPlate", c.L * CFrame.new(x, 0.1, -16), c.m); Dress.place("PressPad", c.L * CFrame.new(x, 0.1, -16), c.m)
		end
		c.item("Firewood", CFrame.new(17, 0, -9)); c.item("Firewood", CFrame.new(-17, 0, -7), 0.7)
		prize(c, CFrame.new(0, 0.6, 2.2), "Stand inside to open it")
		c.item(GUNS[c.rng:NextInteger(1, #GUNS)], CFrame.new(-3.9, 0.6, 0) * CFrame.Angles(0, 0.4, 0))
		c.item("Dynamite", CFrame.new(3.9, 0.6, 1))
		h.light(c.L * CFrame.new(0, 8, 2), Color3.fromRGB(150, 120, 255), 22, 1.3, c.m)
		c.part(CFrame.new(18, 0, -19), 0.6)
		page(c, CFrame.new(3.4, 0.6, 4))
	end

	-- станция без света: щит с рычагами снаружи
	function FILL.Lab(c)
		Dress.place("PowerPanel", c.L * CFrame.new(-14, 0, -14), c.m)
		prize(c, CFrame.new(6.5, 2.15, 1) * CFrame.Angles(0, -0.3, 0), "No power. Find the fuse box")
		c.item("Battery", CFrame.new(-7, 5.2, 5.6)); c.item("Coffee", CFrame.new(5.2, 5.2, 5.8), 0.8)
		c.item("FuelCan", CFrame.new(-8.5, 2.15, 0))
		c.part(CFrame.new(18, 0, -16), 1, "EMotor")
		page(c, CFrame.new(8.8, 5.25, 5.7))
	end
	local out: {[string]: (any) -> ()} = {}
	-- добыча за дверью появится, когда дверь откроют (PuzzleService.reveal): иначе её берут сквозь стену
	local SHUT = { Bunker = true, Shrine = true, Vault = true }
	local function hide(c: any)
		for _, d in c.m:GetChildren() do
			if d.Name == "PropSpawn" or d.Name == "PartSpawn" or d.Name == "JournalSpot" then
				local lp = c.L:PointToObjectSpace(d.Position)
				if math.abs(lp.X) < 10.5 and lp.Z > -4 and lp.Z < 10 then
					CollectionService:RemoveTag(d, d.Name); d:SetAttribute("Held", d.Name)
				end
			end
		end
	end
	for kind, fill in FILL do
		out[kind] = function(c)
			fill(c)
			if SHUT[kind] then hide(c) end
			start(c, kind)
		end
	end
	return out
end
