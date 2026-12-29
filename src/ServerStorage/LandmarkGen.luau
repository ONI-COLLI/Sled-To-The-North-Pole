--!strict
-- Четыре больших места на своих километрах (Config.Landmarks): метеостанция, водопад, деревня оленеводов, ледокол.
-- TrackGen строит под место ровный прямой кусок дороги и зовёт LandmarkGen.build; что внутри происходит — LandmarkService.
-- Начало координат моделей — ось дороги на поверхности, место стоит со стороны -X (водопад — с обеих сторон).
-- Табличек и меток нет: место видно само.
local CollectionService = game:GetService("CollectionService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Dress = require(script.Parent.Dress)
local Relief = require(script.Parent.Relief)
local C = Config.Landmarks

local LandmarkGen = {}

-- len — ровный кусок дороги; cliff — вид земли по бокам (Relief: 2 — скалы вплотную, 3 — спокойное поле); ice — лёд на дороге;
-- flats — ровная земля под моделью в её координатах
type Flat = {x: number, hx: number, hz: number, margin: number}
export type Shape = {len: number, cliff: number, ice: boolean?, flats: {Flat}}
LandmarkGen.SHAPES = {
	WeatherStation = { len = 130, cliff = 3, flats = {{x = -75, hx = 38, hz = 36, margin = 40}} },
	FrozenFalls = { len = 230, cliff = 2, ice = true, flats = {{x = -46, hx = 12, hz = 100, margin = 14}, {x = 46, hx = 12, hz = 100, margin = 14}} },
	HerdersVillage = { len = 150, cliff = 3, flats = {{x = -76, hx = 40, hz = 44, margin = 40}} },
	Icebreaker = { len = 230, cliff = 3, flats = {{x = -65, hx = 30, hz = 84, margin = 44}} },
} :: {[string]: Shape}

local WARM = Color3.fromRGB(255, 190, 100)
local CYAN = Color3.fromRGB(110, 215, 255)

local function ghost(name: string, cf: CFrame, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = Vector3.one; p.CFrame = cf; p.Transparency = 1
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end
local function light(cf: CFrame, color: Color3, range: number, brightness: number, parent: Instance): PointLight
	local l = Instance.new("PointLight"); l.Color = color; l.Range = range; l.Brightness = brightness
	l.Parent = ghost("Light", cf, parent)
	return l
end
local function smoke(cf: CFrame, color: Color3, size: number, rise: number, opacity: number, parent: Instance): Smoke
	local s = Instance.new("Smoke"); s.Color = color; s.Size = size; s.RiseVelocity = rise; s.Opacity = opacity
	s.Parent = ghost("Smoke", cf, parent)
	return s
end
local function tagged(p: BasePart?, tag: string)
	if p then CollectionService:AddTag(p, tag) end
end

type Ctx = {
	m: Model, look: Model, L: CFrame, rng: Random,
	crate: (CFrame) -> BasePart,
	item: (string, CFrame, number?) -> (),
	part: (string, CFrame) -> (),
	piece: (string) -> BasePart?,
}
local FILL: {[string]: (Ctx) -> ()} = {}

-- домик на холме (пол на высоте 8.5) без света: генератору нужно топливо, тогда откроется ящик внутри
function FILL.WeatherStation(c: Ctx)
	tagged(c.piece("Generator"), "LandmarkGenerator")
	tagged(c.piece("Beacon"), "LandmarkBeacon")
	local box = c.crate(CFrame.new(-66.5, 8.5, -2.6)) -- подальше от генератора: подсказки не должны спорить
	box.Name = "StationCrate"
	box:SetAttribute("Locked", "The lock has no power. Start the generator outside")
	box:SetAttribute("Items", 3) -- генератор забирает две канистры: внутри точно есть что взять
	box:SetAttribute("ScrapMin", C.StationScrap[1]); box:SetAttribute("ScrapMax", C.StationScrap[2])
	local win = c.piece("Window")
	if win then win:SetAttribute("LitColor", win.Color); win.Color = Color3.fromRGB(38, 48, 62); win.Material = Enum.Material.SmoothPlastic end
	light(c.L * CFrame.new(-70, 14.5, 2), WARM, 22, 0.8, c.m).Enabled = false
	local sm = smoke(c.L * CFrame.new(-74, 13, 18), Color3.fromRGB(70, 72, 78), 2, 6, 0.3, c.m); sm.Enabled = false
	-- печка внутри: загорится вместе со светом
	local stove = ghost("StationStove", c.L * CFrame.new(-72.5, 10.5, 8), c.m)
	stove:SetAttribute("Heater", true)
	-- топлива на одну заправку хватает на месте, второе надо привезти или нарубить
	c.item(if c.rng:NextNumber() < 0.5 then "FuelCan" else "Firewood", CFrame.new(-60, 8.3, 12))
	c.item("FlareGun", CFrame.new(-73, 11.7, 3.4), 0.5)
	c.item("Tea", CFrame.new(-72.5, 11.7, 0))
end

local NESTS = {{39, -26}, {40, 22}, {-39, -12}, {-40, 30}, {39, 44}, {-39, -40}, {-39, 62}, {39, -58}}
function FILL.FrozenFalls(c: Ctx)
	local old = c.piece("Crystal")
	if old then old:Destroy() end
	for _, v in NESTS do
		local x = v[1] - math.sign(v[1]) * 1.5
		local k = Dress.put("IceCrystal", c.L * CFrame.new(x, -0.3, v[2]) * CFrame.Angles(0, c.rng:NextNumber(0, 6.28), 0), c.m, c.rng:NextNumber(2.4, 3.4))
		if k then
			k.Name = "CrystalNode"
			k:SetAttribute("HP", Config.Places.CrystalHits)
			CollectionService:AddTag(k, "CrystalNode")
			local l = Instance.new("PointLight"); l.Color = CYAN; l.Range = 16; l.Brightness = 0.9; l.Parent = k:FindFirstChild("Crystal")
		end
	end
	c.item("Pickaxe", CFrame.new(-35.5, 0.2, -30))
	c.crate(CFrame.new(35.5, 0, 8) * CFrame.Angles(0, 0.3, 0))
	-- холодный свет в стене водопада: ночью арка видна издалека
	for _, z in {-14, 14} do light(c.L * CFrame.new(-37, 14, z), CYAN, 45, 1.1, c.m) end
	light(c.L * CFrame.new(0, 30, 0), CYAN, 50, 0.8, c.m)
end

function FILL.HerdersVillage(c: Ctx)
	local ember = c.piece("Ember")
	if ember then
		local f = Instance.new("Fire"); f.Size = 6; f.Heat = 9; f.Parent = ember
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 80); l.Range = 30; l.Brightness = 1; l.Parent = ember
		tagged(ember, "Campfire")
	end
	tagged(c.piece("TraderCounter"), "LandmarkTrader")
	for _, v in {{-93, -19, 0.6}, {-99, -25, 2.4}, {-95, -28, 4.4}} do
		local d = Dress.put("Deer", c.L * CFrame.new(v[1], 0, v[2]) * CFrame.Angles(0, v[3], 0), c.m)
		if d then CollectionService:AddTag(d, "Critter") end
	end
	-- упряжку продают у калитки загона; купленная ложится рядом
	local gate = ghost("ReindeerSale", c.L * CFrame.new(-82, 2, -22), c.m)
	tagged(gate, "LandmarkReindeer")
	-- дым из чумов виден с дороги
	for _, v in {{-66, 15, -20}, {-88, 17, 6}, {-64, 13, 26}} do
		smoke(c.L * CFrame.new(v[1], v[2] + 1, v[3]), Color3.fromRGB(205, 210, 216), 5, 9, 0.35, c.m)
	end
	for _, z in {-14, 26} do light(c.L * CFrame.new(-41, 6, z), WARM, 22, 0.6, c.m) end
	c.item("Fish", CFrame.new(-53, 0.2, 31))
	c.item("Firewood", CFrame.new(-62, 0.2, 9))
	c.item("Tea", CFrame.new(-66, 0.2, 10), 0.6)
end

local HOLD = {{-56.5, -4.8, 0}, {-55.2, 1.2, 0}, {-81, -6, 0.3}, {-46, 12.5, -0.2}} -- два в разломе, за кораблём, снаружи у борта: проходы свободны
function FILL.Icebreaker(c: Ctx)
	tagged(c.piece("Beacon"), "LandmarkBeacon")
	local n = c.rng:NextInteger(C.HoldCrates[1], C.HoldCrates[2])
	for i = 1, math.min(n, #HOLD) do
		local v = HOLD[i]
		c.crate(CFrame.new(v[1], 1.1, v[2]) * CFrame.Angles(0, v[3], 0))
	end
	c.part(if c.rng:NextNumber() < 0.5 then "Rockets" else "Propeller", CFrame.new(-43.5, 1.3, -9))
	c.item("FuelCan", CFrame.new(-53, 1.3, 6))
	c.item("Ammo", CFrame.new(-52.2, 1.3, -1.9))
	c.item("Dynamite", CFrame.new(-79.5, 1.4, 3), 0.6)
	light(c.L * CFrame.new(-60, 7, 0), Color3.fromRGB(255, 150, 80), 26, 1.4, c.m)
	light(c.L * CFrame.new(-62, 33, 28), WARM, 40, 1.4, c.m)
	-- логово у носа: стая с альфой ждёт всегда. Метка на дороге, откуда выходят волки — DenAt
	local wm = ghost("WolfTrigger", c.L * CFrame.new(0, 3, -70), c.m)
	wm:SetAttribute("DenAt", (c.L * CFrame.new(-42, 0, -91)).Position) -- перед входом: ближе волки попадают в сугроб и глыбы
	wm:SetAttribute("Alpha", true)
	tagged(wm, "WolfTrigger")
end

-- c — центр ровного куска на поверхности, вперёд -Z; side 1 — место справа, -1 — слева.
-- Возвращает модель (в мир её ставит TrackGen, когда готова земля) и площадки для рельефа
function LandmarkGen.build(a: {id: string, cf: CFrame, side: number, stage: number, rng: Random, crate: (Instance, CFrame, number, boolean) -> BasePart}): (Model?, {any})
	local shape = LandmarkGen.SHAPES[a.id]
	local L = a.cf * CFrame.Angles(0, if a.side > 0 then math.pi else 0, 0)
	local m = Instance.new("Model"); m.Name = "Landmark_" .. a.id
	m:SetAttribute("Stage", a.stage); m:SetAttribute("Landmark", a.id)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- видно издалека
	local look = Dress.place(a.id, L, m)
	if not look then
		warn("[LandmarkGen] no model " .. a.id)
		m:Destroy()
		return nil, {}
	end

	local flats = {}
	for _, f in shape.flats do
		table.insert(flats, {cf = L * CFrame.new(f.x, 0, 0), hx = f.hx, hz = f.hz, y = L.Position.Y - Relief.SKIN, margin = f.margin})
	end
	FILL[a.id]({
		m = m, look = look, L = L, rng = a.rng,
		crate = function(cf: CFrame): BasePart return a.crate(m, L * cf, a.stage, true) end,
		item = function(id: string, cf: CFrame, chance: number?)
			if a.rng:NextNumber() > (chance or 1) then return end
			local g = ghost("PropSpawn", L * cf, m)
			g:SetAttribute("ItemId", id)
			CollectionService:AddTag(g, "PropSpawn")
		end,
		part = function(id: string, cf: CFrame)
			local g = ghost("PartSpawn", L * cf, m)
			g:SetAttribute("Exact", id)
			CollectionService:AddTag(g, "PartSpawn")
		end,
		piece = function(name: string): BasePart?
			local p = look:FindFirstChild(name)
			return if p and p:IsA("BasePart") then p else nil
		end,
	})
	for _, d in m:GetChildren() do
		if d.Name == "WolfTrigger" and d:IsA("BasePart") then d.CFrame = CFrame.lookAlong(d.Position, a.cf.LookVector) end
	end
	return m, flats
end

return LandmarkGen
