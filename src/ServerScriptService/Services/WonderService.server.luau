--!strict
-- Постройки местностей (ставит WonderGen): у каждой одно действие по E, один раз на постройку.
--  Sawmill — дрова, Lodge — мясо и арбалет, Ship — топливо и консервы, Mine — запчасти и снежинки, Temple — колокол греет и лечит всех,
--  Palace — снежинки всем, Forge — чинит сани, BurntHall — лечит и греет всех, DigSite — запчасти, Workshop — подарки,
--  Bathhouse — остужает и лечит всех, MushHouse — зелье: быстрый бег и защита от холода, ClockTower — переводит часы на утро
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local W = Config.Wonders
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()

-- постройка и место, куда падает награда
type Ctx = { m: Model, L: CFrame, p: Player, drop: CFrame }
local function make(c: Ctx, list: {string})
	for i, id in list do
		local a = i * 2.4
		task.spawn(function() RunState.MakeProp:Invoke(id, c.L * c.drop * CFrame.new(math.cos(a) * 1.7, 0.4 + i * 0.25, math.sin(a) * 1.7)) end)
	end
end
local function comfort()
	for _, q in Players:GetPlayers() do
		local hum = q.Character and q.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			hum.Health = hum.MaxHealth
			if q:GetAttribute("Warmth") then q:SetAttribute("Warmth", Config.Warmth.Max) end
			if q:GetAttribute("Heat") then q:SetAttribute("Heat", 0) end
		end
	end
end
local function repair(): boolean
	local sled = RunState.sled()
	if not sled then return false end
	for slot in SledLook.installed(sled) do SledLook.fix(sled, slot) end
	for kind in Config.Kit.Items :: {[string]: any} do
		if sled:GetAttribute("KitIn_" .. kind) then sled:SetAttribute("KitHP_" .. kind, 100) end
	end
	SledLook.bendAll(sled)
	return true
end
local GIFTS = {"GumBlaster", "GumBomb", "FizzBottle", "StickyGum", "HotChoco", "CottonCandy", "SweetCupcake", "GumBomb", "FlareGun", "LeverRifle", "Ammo", "GingerMan"}
-- подарки вылетают из автомата по одному, на середину комнаты
local function spit(c: Ctx, list: {string})
	for i, id in list do
		task.delay((i - 1) * 0.28, function()
			local at = c.L * CFrame.new(-6.7, 3.4, 2.2)
			local item = RunState.MakeProp:Invoke(id, at) :: Model?
			local h = item and item.PrimaryPart
			if not h then return end
			h.AssemblyLinearVelocity = c.L:VectorToWorldSpace(Vector3.new(rng:NextNumber(7, 12), 34, -4 - i * 2.5))
			h.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-6, 6), rng:NextNumber(-8, 8))
			Remotes.PuzzleFx:FireAllClients("click", at.Position)
		end)
	end
end
local GUMBALLS = {"GumBomb", "StickyGum", "FizzBottle", "CottonCandy", "Donut", "GumBlaster"}

-- Wait — через сколько секунд после нажатия даётся награда (сначала видно действие), Again — через сколько можно повторить, уже без награды.
-- at — где подсказка, drop — куда падает награда; run возвращает текст для всех и сколько снежинок дать каждому ({n} в тексте)
local DO: {[string]: { Act: string, Name: string, At: CFrame, Drop: CFrame, Sound: string, Run: (Ctx) -> (string, number?), Hinge: CFrame?, Wait: number?, Again: number? }} = {
	Sawmill = { Act = "Start the saw", Name = "Old saw", At = CFrame.new(0, 4.6, -3), Drop = CFrame.new(0, 1.2, -5.6), Sound = "saw",
		Run = function(c) make(c, {"Firewood", "Firewood"}); return "The saw still works: fresh firewood" end },
	Lodge = { Act = "Search the table", Name = "Trapper's table", At = CFrame.new(0, 4.2, 4.4), Drop = CFrame.new(0, 1.6, 1), Sound = "door",
		Run = function(c) make(c, {"Meat", "Meat", "Meat", "Crossbow"}); return "The trapper left meat and a crossbow" end },
	Ship = { Act = "Open the hold", Name = "Ship's hold", At = CFrame.new(8, 3.6, 0.6), Drop = CFrame.new(1, 2.4, 0), Sound = "door",
		Run = function(c) make(c, {"FuelCan", "FuelCan", "CanFish", "CanPeach"}); return "The hold is full of fuel and cans" end },
	Mine = { Act = "Break the vein", Name = "Crystal vein", At = CFrame.new(0, 3.6, 10.6), Drop = CFrame.new(0, 1, 6), Sound = "crack",
		Run = function() RunState.addScrap(W.MineScrap); return ("The vein cracked: +%d scrap, +{n} snowflakes"):format(W.MineScrap), W.Flakes end },
	Temple = { Act = "Ring the bell", Name = "Temple bell", At = CFrame.new(0, 7, -1.5), Drop = CFrame.new(), Sound = "", Wait = 0.85, -- один раз; бьёт бревно, звук и волны — в PuzzleFX
		Run = function() comfort(); return "The bell warms and heals everyone. +{n} snowflakes", W.Flakes end },
	Palace = { Act = "Take the crown", Name = "Ice throne", At = CFrame.new(0, 4.4, 4.4), Drop = CFrame.new(), Sound = "ice",
		Run = function() return "The frozen crown breaks into snow: +{n} snowflakes", W.PalaceFlakes end },
	Forge = { Act = "Forge new iron", Name = "Anvil", At = CFrame.new(1, 6, -4.4), Drop = CFrame.new(), Sound = "", Wait = 1.7,
		Run = function() RunState.addScrap(W.ForgeScrap); repair(); return ("Hot iron! Every sled part is like new, +%d scrap"):format(W.ForgeScrap) end },
	BurntHall = { Act = "Rest by the candles", Name = "Candles", At = CFrame.new(0, 4.6, 3.8), Drop = CFrame.new(0, 1.2, 1.4), Sound = "fire",
		Run = function(c) comfort(); make(c, {"Bread", "Tea"}); return "The candles still burn. Everyone is warm and healed" end },
	DigSite = { Act = "Dig", Name = "Mammoth bones", At = CFrame.new(-1, 3, -5), Drop = CFrame.new(), Sound = "rock",
		Run = function() RunState.addScrap(W.DigScrap); return ("Old sled iron under the bones: +%d scrap, +{n} snowflakes"):format(W.DigScrap), W.Flakes end },
	Bathhouse = { Act = "Dive into the ice tub", Name = "Ice tub", At = CFrame.new(5.4, 4, 0.4), Drop = CFrame.new(), Sound = "ice",
		Run = function() comfort(); return "Refreshing! Everyone is cool and healed. +{n} snowflakes", W.Flakes end },
	MushHouse = { Act = "Drink the brew", Name = "Bubbling cauldron", At = CFrame.new(0, 5, 2.4), Drop = CFrame.new(), Sound = "solved",
		Run = function()
			comfort()
			local now = workspace:GetServerTimeNow()
			for _, q in Players:GetPlayers() do
				q:SetAttribute("FoodSpeed", 1.35); q:SetAttribute("FoodSpeedUntil", now + 120)
				q:SetAttribute("FoodInsulate", 0.35); q:SetAttribute("FoodInsulateUntil", now + 180)
			end
			return "Glowing brew! Everyone runs faster, and the cold barely bites. +{n} snowflakes", W.Flakes
		end },
	ClockTower = { Act = "Wind the clock", Name = "Tower lever", At = CFrame.new(0, 5.4, 1.4), Drop = CFrame.new(), Sound = "",
		Run = function() workspace:SetAttribute("DebugClock", W.Morning); RunState.addScrap(W.ClockScrap); return ("The clock strikes and it is morning again! +%d scrap"):format(W.ClockScrap) end },
	-- большие вещи конфетной долины у дороги (TrackGen, sight)
	ChocoFountain = { Act = "Drink hot chocolate", Name = "Chocolate fountain", At = CFrame.new(0, 4.6, -14), Drop = CFrame.new(0, 1, -18.5), Sound = "fire",
		Run = function(c) comfort(); make(c, {"HotChoco"}); return "Hot chocolate for everyone: warm and healed, and a mug to go" end },
	GumMachine = { Act = "Turn the knob", Name = "Gumball machine", At = CFrame.new(0, 5, -7.4), Drop = CFrame.new(0, 1, -10.5), Sound = "solved",
		Run = function(c)
			local id = GUMBALLS[rng:NextInteger(1, #GUMBALLS)]
			make(c, {id}); return ("The gumball machine drops a prize: %s"):format((Config.Cargo.Items :: any)[id].Title)
		end },
	Workshop = { Act = "Pull the lever", Name = "Gift machine", At = CFrame.new(-10.4, 5, 2), Drop = CFrame.new(-4, 1.4, 0.6), Sound = "solved",
		Hinge = CFrame.new(-10.8, 3.2, 4.2), -- ось детали Lever: её опускает PuzzleFX
		Run = function(c)
			local list = {}
			for i = 1, 3 do table.insert(list, table.remove(GIFTS, rng:NextInteger(1, #GIFTS)) :: string) end
			for _, id in list do table.insert(GIFTS, id) end
			spit(c, list); return "The machine rattles and drops three gifts"
		end },
}

local function setup(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) or m:GetAttribute("WonderReady") then return end
	local kind, L = m:GetAttribute("Wonder") :: string?, m:GetAttribute("Origin") :: CFrame?
	local def = kind and DO[kind]
	if not def or not L then return end
	m:SetAttribute("WonderReady", true)
	local g = Instance.new("Part"); g.Name = "Spot"; g.Anchored = true; g.Size = Vector3.one; g.CFrame = L * def.At
	g.Transparency = 1; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = def.Act; pr.ObjectText = def.Name; pr.HoldDuration = W.Hold
	pr.MaxActivationDistance = 9; pr.RequiresLineOfSight = false
	pr.Parent = g
	g.Parent = m
	pr.Triggered:Connect(function(p: Player)
		local again = m:GetAttribute("Used")
		if again and not def.Again then return end
		if not pr.Enabled then return end
		m:SetAttribute("Used", true)
		if def.Again then
			pr.Enabled = false
			task.delay(def.Again, function() if pr.Parent then pr.Enabled = true end end)
		else pr:Destroy() end
		local lever = def.Hinge and m:FindFirstChild("Lever", true)
		if lever then
			Remotes.PuzzleFx:FireAllClients("lever", lever, L * (def.Hinge :: CFrame))
			task.wait(0.4) -- рычаг дошёл донизу
		end
		Remotes.PuzzleFx:FireAllClients("wonder", kind, m, L, g.Position, again)
		if again then return end
		if def.Wait then task.wait(def.Wait) end
		local text, n = def.Run({ m = m, L = L, p = p, drop = def.Drop })
		Remotes.PuzzleFx:FireAllClients(def.Sound, g.Position)
		if n then RunState.giveAll(text, n, "good") else Remotes.Notify:FireAllClients(text, "good") end
	end)
end
CollectionService:GetInstanceAddedSignal("Wonder"):Connect(setup)
for _, m in CollectionService:GetTagged("Wonder") do setup(m) end
