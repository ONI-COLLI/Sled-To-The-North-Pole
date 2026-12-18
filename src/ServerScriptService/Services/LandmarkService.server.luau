--!strict
-- Этап 4: особые места по пути (TZ_Stages). Что происходит внутри:
--   LandmarkGenerator (метеостанция) — генератор: 2 канистры топлива или полено рядом,
--     держать E 2 с; награда — ящик с 30–40 ⚙ и инструментом + прогноз на 2 участка.
--   LandmarkTrader (деревня оленеводов) — 1 подарок → 10 ⚙, рыба → тепло всем,
--     оленья упряжка за 60 ⚙ (только здесь).
--   LandmarkHold (ледокол) — 3–4 ящика LootCrate и деталь двигателя (мотор или ракеты).
-- Теги на детали моделей ставит Opus (TrackGen/PlaceGen); своих табличек и меток сервис не создаёт.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()

local anyConfig: any = Config
local L = anyConfig.Landmarks or {
	Enabled = true,
	StationScrap = {30, 40},
	TradeGiftScrap = 10,
	ReindeerCost = 60,
	HoldCrates = {3, 4},
}
if L.Enabled == false then
	return
end

local ITEMS = Config.Cargo.Items
local StationScrap = L.StationScrap or {30, 40}
local TradeGiftScrap = tonumber(L.TradeGiftScrap) or 10
local ReindeerCost = tonumber(L.ReindeerCost) or 60
local HoldCrates = L.HoldCrates or {3, 4}
local TRAILER_TAG = "LandmarkHold"

local function notify(p: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(p, text, kind or "info")
end
local function notifyAll(text: string, kind: string?)
	Remotes.Notify:FireAllClients(text, kind or "good")
end

local function landmarkModelOf(part: BasePart): Model?
	local at: Instance? = part.Parent
	while at and at ~= workspace do
		if at:IsA("Model") then return at end
		at = at.Parent
	end
	return nil
end

local function groundPoint(pos: Vector3, exclude: {Instance}?, lift: number?): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude or {}
	local hit = workspace:Raycast(pos + Vector3.new(0, lift or 30, 0), Vector3.new(0, -160, 0), params)
	return if hit then hit.Position else pos - Vector3.new(0, 10, 0)
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearbyProps(center: Vector3, radius: number, itemIds: {string}?): {Model}
	local list: {Model} = {}
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m.PrimaryPart and m:IsDescendantOf(workspace) then
			local id = m:GetAttribute("ItemId") :: string?
			if id and (not itemIds or table.find(itemIds, id)) and not m:GetAttribute("CrowCarried") then
				if (m.PrimaryPart.Position - center).Magnitude <= radius then table.insert(list, m) end
			end
		end
	end
	return list
end

local function consumeProp(m: Model)
	if m and m.Parent then m:Destroy() end
end

-- отслеживаем созданное нами, чтобы RunReset/повторная настройка не плодили ящики и маркеры
local spawnedBy: {[Instance]: {Instance}} = {}
local function track(owner: Instance, inst: Instance)
	local list = spawnedBy[owner]
	if not list then list = {}; spawnedBy[owner] = list end
	table.insert(list, inst)
end
local function clearTracked(owner: Instance)
	local list = spawnedBy[owner]
	if not list then return end
	for _, inst in list do
		if inst.Parent then inst:Destroy() end
	end
	spawnedBy[owner] = nil
end

local function makeMarkerAndSpawn(parent: Instance, pos: Vector3, tag: string, attrs: {[string]: any}): Part
	local g = Instance.new("Part")
	g.Name = tag
	g.Size = Vector3.one
	g.Anchored = true
	g.Transparency = 1
	g.CanCollide = false
	g.CanQuery = false
	g.CanTouch = false
	g.CastShadow = false
	g.CFrame = CFrame.new(pos)
	for k, v in attrs do g:SetAttribute(k, v) end
	g.Parent = parent
	CollectionService:AddTag(g, tag)
	return g
end

---------------------------------------------------------------- метеостанция
local generatorPrompt: {[Instance]: ProximityPrompt} = {}
local generatorDone: {[Instance]: boolean} = {}
local forecastLeft = 0
local lastForecastStage = 0

local function repairGenerator(owner: BasePart, p: Player)
	if generatorDone[owner] or owner:GetAttribute("Done") == true then return end
	local pos = owner.Position
	local items = nearbyProps(pos, 26, {"FuelCan", "Firewood"})
	local cans, wood = {}, {}
	for _, m in items do
		local id = m:GetAttribute("ItemId")
		if id == "FuelCan" then table.insert(cans, m) elseif id == "Firewood" then table.insert(wood, m) end
	end
	local fuelOK = #cans >= 2
	local woodOK = #wood >= 1
	if not fuelOK and not woodOK then
		notify(p, "The generator needs 2 fuel cans or 1 firewood nearby", "warn")
		return
	end
	if fuelOK then
		consumeProp(cans[1]); consumeProp(cans[2])
	else
		consumeProp(wood[1])
	end
	generatorDone[owner] = true
	owner:SetAttribute("Done", true)
	local pr = generatorPrompt[owner]
	if pr then pr.Enabled = false end
	local glow = owner:FindFirstChild("GeneratorGlow") :: PointLight?
	if not glow then
		glow = Instance.new("PointLight"); glow.Name = "GeneratorGlow"; glow.Parent = owner
	end
	(glow :: PointLight).Color = Color3.fromRGB(120, 220, 255)
	(glow :: PointLight).Range = 18
	(glow :: PointLight).Brightness = 2

	-- ящик с 30–40 ломом (LootService) и инструмент (PropSpawn → PropService)
	local model = landmarkModelOf(owner)
	local holder = model or owner.Parent
	local center = groundPoint(owner.Position + Vector3.new(4, 2, 4), {owner})
	local crate = Instance.new("Part")
	crate.Name = "WeatherStationCrate"
	crate.Size = Vector3.new(4, 3.6, 3.6)
	crate.CFrame = CFrame.new(center + Vector3.new(0, 1.9, 0))
	crate.Color = Color3.fromRGB(130, 86, 48)
	crate.Material = Enum.Material.Wood
	crate.Anchored = true
	crate.CanCollide = true
	crate.CanQuery = true
	crate.CanTouch = false
	crate:SetAttribute("ScrapMin", tonumber(StationScrap[1]) or 30)
	crate:SetAttribute("ScrapMax", tonumber(StationScrap[2]) or 40)
	crate:SetAttribute("Gifts", 0)
	crate:SetAttribute("Opened", false)
	crate.Parent = holder
	CollectionService:AddTag(crate, "LootCrate")
	track(owner, crate)

	local tools = {"Pickaxe", "Axe", "Shovel"}
	local tool = tools[rng:NextInteger(1, #tools)]
	local markerParent = model or (if holder and holder:IsA("Folder") then holder else owner.Parent)
	local toolPos = center + Vector3.new(5, 1.5, 0)
	local marker = makeMarkerAndSpawn(markerParent or workspace, toolPos, "PropSpawn", {ItemId = tool})
	track(owner, marker)

	forecastLeft = 2
	lastForecastStage = tonumber(RunState.get("Stage")) or 1
	notifyAll("📡 Weather station online! Generator repaired — a supply crate and a tool are by the station", "good")
end

local function setupGenerator(owner: BasePart)
	if generatorPrompt[owner] then return end
	local pr = owner:FindFirstChild("GeneratorPrompt") :: ProximityPrompt?
	if not pr then
		pr = Instance.new("ProximityPrompt")
		pr.Name = "GeneratorPrompt"
		pr.ActionText = "Repair generator"
		pr.ObjectText = "Weather station"
		pr.HoldDuration = 2
		pr.MaxActivationDistance = 12
		pr.RequiresLineOfSight = false
		pr.Parent = owner
	end
	local prompt = pr :: ProximityPrompt
	generatorPrompt[owner] = prompt
	if owner:GetAttribute("Done") == true then prompt.Enabled = false end
	prompt.Triggered:Connect(function(p: Player)
		repairGenerator(owner, p)
	end)
end

---------------------------------------------------------------- деревня оленеводов
local tradePrompt: {[Instance]: boolean} = {}
local lastTrade: {[Player]: number} = {}
local traderReady: {[Instance]: boolean} = {}

local function crowsCooldown(p: Player): boolean
	local now = os.clock()
	if now - (lastTrade[p] or 0) < 0.6 then return false end
	lastTrade[p] = now
	return true
end

local function findMountPart(): BindableFunction?
	local services = script.Parent
	local partsService = services:FindFirstChild("PartsService")
	local api = if partsService then partsService:FindFirstChild("MountPart") else nil
	return if api and api:IsA("BindableFunction") then api else nil
end

local function setupTrader(owner: BasePart)
	if traderReady[owner] then return end
	traderReady[owner] = true

	-- три отдельные точки у прилавка, чтобы все три предложения были видны сразу
	local hostParent: Instance = owner.Parent or owner
	local offsets = {Vector3.new(-2.6, 0, 0), Vector3.new(0, 0, 2.6), Vector3.new(2.6, 0, 0)}
	local hostIndex = 0
	local function makePrompt(name: string, action: string, hold: number): ProximityPrompt
		local h = Instance.new("Part")
		h.Name = "TraderSpot_" .. name
		h.Size = Vector3.new(0.4, 0.4, 0.4)
		h.Anchored = true
		h.Transparency = 1
		h.CanCollide = false
		h.CanQuery = false
		h.CanTouch = false
		h.CastShadow = false
		hostIndex += 1
		h.CFrame = owner.CFrame * CFrame.new(offsets[hostIndex] :: Vector3)
		h.Parent = hostParent
		local pr = Instance.new("ProximityPrompt")
		pr.Name = name
		pr.ActionText = action
		pr.ObjectText = "Trader"
		pr.HoldDuration = hold
		pr.MaxActivationDistance = 13
		pr.RequiresLineOfSight = false
		pr.Parent = h
		return pr
	end

	local gift = makePrompt("TradeGiftPrompt", "Trade gift for scrap", 0)
	gift.Triggered:Connect(function(p: Player)
		if not crowsCooldown(p) then return end
		local gifts = tonumber(RunState.get("Gifts")) or 0
		if gifts < 1 then
			notify(p, "No gifts to trade. Bring a gift from the road", "warn")
			return
		end
		RunState.set("Gifts", gifts - 1)
		RunState.addScrap(TradeGiftScrap)
		notifyAll(("%s traded 1 gift for +%d ⚙ scrap"):format(p.DisplayName, TradeGiftScrap), "good")
	end)

	local fish = makePrompt("CookFishPrompt", "Cook fish for everyone", 1)
	fish.Triggered:Connect(function(p: Player)
		if not crowsCooldown(p) then return end
		local near = nearbyProps(owner.Position, 22, {"Fish"})
		if #near == 0 then
			notify(p, "Bring a fresh fish to the village fire", "warn")
			return
		end
		consumeProp(near[1])
		local gain = tonumber(ITEMS.Fish.Warmth) or 35
		for _, q in Players:GetPlayers() do
			local cur = tonumber(q:GetAttribute("Warmth")) or 100
			q:SetAttribute("Warmth", math.min(Config.Warmth.Max, cur + gain))
		end
		notifyAll(("%s cooked fresh fish: everyone warms up +%d"):format(p.DisplayName, gain), "good")
	end)

	local buy = makePrompt("BuyReindeerPrompt", "Buy reindeer team", 1)
	buy.Triggered:Connect(function(p: Player)
		if not crowsCooldown(p) then return end
		if owner:GetAttribute("ReindeerSold") == true then
			notify(p, "The reindeer team is already sold", "info")
			return
		end
		local sled = RunState.sled()
		if not sled then notify(p, "No sled", "warn") return end
		if sled:GetAttribute("Slot_Engine") == "Reindeer" then
			notify(p, "The reindeer team is already hitched", "info")
			return
		end
		local mount = findMountPart()
		if not mount then
			notify(p, "Reindeer team is not available right now", "warn")
			return
		end
		if (tonumber(RunState.get("Scrap")) or 0) < ReindeerCost then
			notify(p, ("Need %d ⚙ scrap for the reindeer team"):format(ReindeerCost), "warn")
			return
		end
		if not RunState.spendScrap(ReindeerCost) then return end
		local ok, reason = mount:Invoke(p, "Reindeer")
		if not ok then
			RunState.addScrap(ReindeerCost) -- не встала — вернуть лом
			notify(p, tostring(reason or "The reindeer team cannot be hitched"), "warn")
			return
		end
		owner:SetAttribute("ReindeerSold", true)
		buy.Enabled = false
		notifyAll(("%s bought the reindeer team for %d ⚙"):format(p.DisplayName, ReindeerCost), "good")
	end)
end

---------------------------------------------------------------- ледокол
local holdReady: {[Instance]: boolean} = {}

local function makeCrateAt(pos: Vector3, parent: Instance, idx: number): Part
	local crate = Instance.new("Part")
	crate.Name = "IcebreakerCrate" .. idx
	crate.Size = Vector3.new(4, 4, 4)
	crate.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
	crate.Color = Color3.fromRGB(132, 88, 50)
	crate.Material = Enum.Material.Wood
	crate.Anchored = true
	crate.CanCollide = true
	crate.CanQuery = true
	crate.CanTouch = false
	crate:SetAttribute("Opened", false)
	crate.Parent = parent
	CollectionService:AddTag(crate, "LootCrate")
	return crate
end

local function setupHold(owner: BasePart)
	if holdReady[owner] then return end
	holdReady[owner] = true
	local model = landmarkModelOf(owner)
	local holder = model or owner.Parent
	local center = owner.Position
	local count = rng:NextInteger(tonumber(HoldCrates[1]) or 3, tonumber(HoldCrates[2]) or 4)
	local baseAngle = rng:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local ang = baseAngle + (i - 1) * (math.pi * 2 / count) + rng:NextNumber(-0.25, 0.25)
		local rad = 6 + rng:NextNumber(0, 6)
		local flat = center + Vector3.new(math.cos(ang) * rad, 0, math.sin(ang) * rad)
		local spot = groundPoint(Vector3.new(flat.X, center.Y, flat.Z), {owner}, 3)
		local crate = makeCrateAt(spot, holder, i)
		track(owner, crate)
	end
	-- деталь двигателя: мотор или ракеты (PartsService сам выберет по Prefer и положит у места)
	local prefer = if rng:NextNumber() < 0.5 then "Propeller" else "Rockets"
	local marker = makeMarkerAndSpawn(holder or workspace, center + Vector3.new(7, 2, 7), "PartSpawn", {Prefer = prefer})
	track(owner, marker)
end

---------------------------------------------------------------- теги
local handled: {[Instance]: boolean} = {}

local function onTag(tag: string, setup: (BasePart) -> ())
	local function add(x: Instance)
		if x:IsA("BasePart") and not handled[x] then
			handled[x] = true
			setup(x)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, x in CollectionService:GetTagged(tag) do add(x) end
end

onTag("LandmarkGenerator", setupGenerator)
onTag("LandmarkTrader", setupTrader)
onTag(TRAILER_TAG, setupHold)

local function resetAll()
	-- прогноз сбрасывается на новый забег
	forecastLeft = 0
	lastForecastStage = 0
	table.clear(lastTrade)
	local gens = {}
	for owner in generatorPrompt do table.insert(gens, owner) end
	for _, owner in gens do
		if owner:IsDescendantOf(workspace) then
			clearTracked(owner)
			generatorDone[owner] = nil
			(owner :: BasePart):SetAttribute("Done", false)
			local pr = generatorPrompt[owner]
			if pr then pr.Enabled = true end
		end
	end
	local traders = {}
	for owner in traderReady do table.insert(traders, owner) end
	for _, owner in traders do
		if owner:IsDescendantOf(workspace) then
			(owner :: BasePart):SetAttribute("ReindeerSold", false)
			local pr = owner:FindFirstChild("BuyReindeerPrompt", true) :: ProximityPrompt?
			if pr then pr.Enabled = true end
		end
	end
	local holds = {}
	for owner in holdReady do table.insert(holds, owner) end
	for _, owner in holds do
		clearTracked(owner)
		holdReady[owner] = nil
		if owner:IsDescendantOf(workspace) then
			setupHold(owner :: BasePart)
		end
	end
	-- удалённые модели (вместе с участком) просто забываем
	local stale = {}
	for owner in spawnedBy do
		if not owner:IsDescendantOf(workspace) then table.insert(stale, owner) end
	end
	for _, owner in stale do spawnedBy[owner] = nil end
end

RunState.RunReset.Event:Connect(resetAll)

---------------------------------------------------------------- прогноз погоды и обновление
local function forecastLabel(kind: string): string
	local low = string.lower(kind)
	if string.find(low, "blizzard") then return "Blizzard expected — prepare warm clothes" end
	if string.find(low, "avalanche") then return "Avalanche risk ahead — keep moving" end
	if string.find(low, "aurora") then return "Northern lights tonight — gifts give x2" end
	if string.find(low, "clear") or string.find(low, "none") then return "Clear skies" end
	return kind
end

RunService.Heartbeat:Connect(function()
	if forecastLeft <= 0 then return end
	local stage = tonumber(RunState.get("Stage")) or 1
	if stage <= lastForecastStage then return end
	lastForecastStage = stage
	forecastLeft -= 1
	-- Opus может выставлять RunInfo.Forecast (Blizzard/Avalanche/Aurora/Clear) в EventService.
	-- Без атрибута просто напоминаем, что станция работает.
	local fc = RunState.info:GetAttribute("Forecast")
	if type(fc) == "string" and fc ~= "" then
		notifyAll("📡 Weather station forecast: " .. forecastLabel(fc), "info")
	else
		notifyAll("📡 Weather station forecast: radio signal clear", "info")
	end
end)
