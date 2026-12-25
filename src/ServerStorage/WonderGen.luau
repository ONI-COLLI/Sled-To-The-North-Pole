--!strict
-- Своя постройка каждой местности для PlaceGen: добыча внутри, свет и дым. Что она даёт по E — в WonderService:
-- он находит постройку по метке Wonder, атрибутам Wonder (вид) и Origin (начало координат, вход смотрит в -Z).
-- Размеры — из blender/hq_wonders.py (x зеркально, y вверх, z от дороги).
local CollectionService = game:GetService("CollectionService")
local Dress = require(script.Parent.Dress)

type Help = {
	ghost: (string, CFrame, Instance) -> BasePart,
	light: (CFrame, Color3, number, number, Instance) -> (),
	smoke: (CFrame, Color3, number, number, number, Instance) -> (),
}
return function(h: Help): {[string]: (any) -> ()}
	local WARM, CYAN, RED = Color3.fromRGB(255, 190, 100), Color3.fromRGB(110, 225, 255), Color3.fromRGB(255, 120, 50)
	local GREY, DARK = Color3.fromRGB(200, 205, 212), Color3.fromRGB(60, 62, 68)
	local function lamp(c: any, x: number, y: number, z: number, color: Color3?, range: number?)
		h.light(c.L * CFrame.new(x, y, z), color or WARM, (range or 24) * 0.8, 0.55, c.m)
	end
	-- костёр, у которого греются: деталь с меткой Campfire
	local function hearth(c: any, x: number, y: number, z: number, size: number)
		local g = h.ghost("Hearth", c.L * CFrame.new(x, y, z), c.m)
		local f = Instance.new("Fire"); f.Size = size; f.Heat = 3; f.Parent = g
		CollectionService:AddTag(g, "Campfire")
	end
	local FILL: {[string]: (any) -> ()} = {}

	function FILL.Sawmill(c)
		c.crate(CFrame.new(-8.5, 0.5, 6.5)); c.crate(CFrame.new(9, 0.5, 6) * CFrame.Angles(0, 0.4, 0))
		c.item("Axe", CFrame.new(3, 0.6, -6)); c.item("Firewood", CFrame.new(12, 0.6, -5)); c.item("Firewood", CFrame.new(12.5, 0.6, -2), 0.7)
		c.part(CFrame.new(0, 0, -20))
		lamp(c, 5.5, 8, -9.6); lamp(c, -5.5, 8, -9.6)
	end
	function FILL.Lodge(c)
		c.crate(CFrame.new(-3.6, 0.85, 4.6))
		c.item("Rifle", CFrame.new(3.6, 0.9, 1.5), 0.5); c.item("Ammo", CFrame.new(3.4, 0.9, -3)); c.item("Meat", CFrame.new(-14.6, 0.2, 2.5))
		c.part(CFrame.new(-8, 0, -18))
		hearth(c, 7, 2.2, 2.4, 3)
		lamp(c, 0, 8, 0); lamp(c, -4.6, 7, -8.6, WARM, 16)
		h.smoke(c.L * CFrame.new(7, 17.4, 5.2), GREY, 5, 8, 0.3, c.m)
	end
	function FILL.Ship(c)
		c.crate(CFrame.new(3, 1.7, 3)); c.crate(CFrame.new(-3.4, 1.7, 3.4) * CFrame.Angles(0, -0.3, 0))
		c.item("Fish", CFrame.new(0, 2, 1.6)); c.item("FlareGun", CFrame.new(5, 2, -0.6), 0.6)
		c.part(CFrame.new(9, 0, -19))
		lamp(c, 0, 9, -1, WARM, 30)
	end
	function FILL.Mine(c)
		c.crate(CFrame.new(-2.2, 0, 8.8) * CFrame.Angles(0, 0.3, 0))
		c.item("Pickaxe", CFrame.new(7.5, 0, -8)); c.item("Dynamite", CFrame.new(2.6, 0.2, 7)); c.item("Dynamite", CFrame.new(-7.5, 0, -9), 0.5)
		c.part(CFrame.new(-9, 0, -19))
		lamp(c, 4.6, 7, -7.8); lamp(c, 0, 6, 10.5, CYAN, 20)
	end
	function FILL.Temple(c)
		c.crate(CFrame.new(-6.5, 3.05, 4)); c.item("Tea", CFrame.new(6.5, 3.1, 3.5)); c.item("Honey", CFrame.new(7.5, 3.1, 2), 0.6)
		c.part(CFrame.new(13, 0, -18))
		lamp(c, 9, 6.4, -13.6, WARM, 18); lamp(c, -9, 6.4, -13.6, WARM, 18); lamp(c, 0, 11, 0, WARM, 26)
	end
	function FILL.Palace(c)
		c.crate(CFrame.new(5.6, 0.6, 1)); c.crate(CFrame.new(-5.6, 0.6, 1))
		c.item("Crossbow", CFrame.new(3, 0.7, -1), 0.4); c.item("Battery", CFrame.new(-3, 0.7, 0))
		c.part(CFrame.new(10, 0, -18), 1, if c.rng:NextNumber() < 0.5 then "Hover" else nil)
		lamp(c, 0, 8, 4, CYAN, 34); lamp(c, 0, 12, -9, CYAN, 24)
	end
	function FILL.Forge(c)
		c.crate(CFrame.new(7, 0.75, 3)); c.item("FuelCan", CFrame.new(11, 0.8, -4)); c.item("Pickaxe", CFrame.new(9.5, 0.8, 0), 0.6)
		c.part(CFrame.new(8, 0, -18)); c.part(CFrame.new(-8, 0, -18), 0.6)
		hearth(c, 0, 3.2, 2.6, 4)
		lamp(c, 0, 5, 1, RED, 30); lamp(c, -9.2, 6, -7, RED, 20)
		h.smoke(c.L * CFrame.new(0, 26.5, 7.4), DARK, 9, 14, 0.45, c.m)
	end
	function FILL.BurntHall(c)
		c.crate(CFrame.new(6.4, 0.7, 6) * CFrame.Angles(0, -0.4, 0)); c.item("Torch", CFrame.new(-2.4, 0.8, 3)); c.item("CanStew", CFrame.new(2.6, 0.8, 3.4))
		c.item("Shotgun", CFrame.new(-6, 0.8, 6), 0.4)
		c.part(CFrame.new(-10, 0, -17))
		lamp(c, 0, 6.5, 4.4, WARM, 26); lamp(c, 0, 11.6, 6.5, Color3.fromRGB(255, 160, 200), 16)
		h.smoke(c.L * CFrame.new(-5, 8, 4), DARK, 6, 6, 0.25, c.m)
	end
	function FILL.DigSite(c)
		-- кости в раскопе: рёбра и череп, вход между палаткой и помостом
		Dress.put("RibCage", c.L * CFrame.new(1.5, 0.1, 7) * CFrame.Angles(0, math.pi / 2, 0), c.m, 0.7, 0.6)
		Dress.put("MammothSkull", c.L * CFrame.new(-1, 0, -1.5), c.m, 0.6, 0.6)
		c.crate(CFrame.new(14.5, 0.4, -1)); c.item("Shovel", CFrame.new(6, 0.5, 9)); c.item("CanFish", CFrame.new(13, 3.4, 5.4)); c.item("Canteen", CFrame.new(16, 3.4, 5.4), 0.7)
		c.crate(CFrame.new(-16, 6.4, 4))
		c.part(CFrame.new(4, 0, -19))
		lamp(c, 14.5, 7, -4.8); lamp(c, -12, 9, -5.8)
	end
	function FILL.Workshop(c)
		c.crate(CFrame.new(-9.6, 0.75, -2.8) * CFrame.Angles(0, -math.pi / 2, 0)); c.item("HotChoco", CFrame.new(11.2, 3.8, -0.4)); c.item("GingerMan", CFrame.new(11.4, 3.8, -2.6), 0.7); c.item("Donut", CFrame.new(11.2, 3.8, -4.2), 0.7)
		c.part(CFrame.new(11, 0, -19))
		lamp(c, 0, 9, 0, WARM, 32); lamp(c, 0, 14, -13, WARM, 20)
		h.smoke(c.L * CFrame.new(-9, 26, 4), GREY, 6, 9, 0.35, c.m)
	end
	function FILL.Bathhouse(c)
		c.crate(CFrame.new(0, 1.3, 6.4)); c.item("ColdWater", CFrame.new(-6, 1.6, 6)); c.item("IcePop", CFrame.new(-7.6, 1.6, 6.4)); c.item("Tea", CFrame.new(-8, 1.6, 1), 0.6)
		c.part(CFrame.new(13, 0, -18))
		-- купель со льдом: в ней сразу остываешь
		local tub = h.ghost("Tub", c.L * CFrame.new(8.4, 6, 3.4), c.m)
		tub.Size = Vector3.new(9, 6, 9); tub:SetAttribute("HeatRate", -30)
		CollectionService:AddTag(tub, "HeatZone")
		lamp(c, 7, 8, -10.6, RED, 18); lamp(c, -7, 8, -10.6, RED, 18); lamp(c, 0, 9.6, 2, WARM, 30)
	end
	function FILL.MushHouse(c)
		c.crate(CFrame.new(5, 0.5, -4.6) * CFrame.Angles(0, 0.5, 0)); c.item("Honey", CFrame.new(-6.4, 3.7, 3)); c.item("Torch", CFrame.new(-5, 0.7, -4), 0.7)
		c.part(CFrame.new(-10, 0, -19))
		lamp(c, 0, 5, 5, CYAN, 26); lamp(c, 0, 10, 0, Color3.fromRGB(210, 150, 255), 26)
		h.smoke(c.L * CFrame.new(-8.6, 27.4, 7.6), GREY, 5, 7, 0.3, c.m)
	end
	function FILL.ClockTower(c)
		c.crate(CFrame.new(6, 0.6, -3) * CFrame.Angles(0, 0.3, 0)); c.item("Battery", CFrame.new(-8, 4, 2.4)); c.item("FuelCan", CFrame.new(-3, 0.7, 5.4), 0.7)
		c.part(CFrame.new(-9, 0, -17)); c.part(CFrame.new(9, 0, -17), 0.5)
		lamp(c, 0, 10, 0, WARM, 32); lamp(c, 7.4, 9.6, -10.6, WARM, 16); lamp(c, -7.4, 9.6, -10.6, WARM, 16)
	end
	local out: {[string]: (any) -> ()} = {}
	for kind, fill in FILL do
		out[kind] = function(c)
			fill(c)
			c.m:SetAttribute("Wonder", kind); c.m:SetAttribute("Origin", c.L)
			CollectionService:AddTag(c.m, "Wonder")
		end
	end
	return out
end
