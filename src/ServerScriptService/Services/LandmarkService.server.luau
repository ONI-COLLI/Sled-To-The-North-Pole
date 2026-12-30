--!strict
-- Что происходит в больших местах (их ставит LandmarkGen): генератор метеостанции, обмен и упряжка в деревне, маяки.
-- Кристаллы, ящики, предметы и стая ледокола работают через свои сервисы.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local C = Config.Landmarks
local ITEMS = Config.Cargo.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes

local function notify(p: Player, text: string, kind: string) Remotes.Notify:FireClient(p, text, kind) end
local function notifyAll(text: string, kind: string) Remotes.Notify:FireAllClients(text, kind) end

local function onTag(tag: string, setup: (BasePart, Model) -> ())
	local function add(x: Instance)
		if not x:IsA("BasePart") or x:GetAttribute("Ready") or not x:IsDescendantOf(workspace) then return end
		local m: Instance? = x
		while m and not m:GetAttribute("Landmark") do m = m.Parent end
		if not m or not m:IsA("Model") then return end
		x:SetAttribute("Ready", true)
		setup(x, m)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, x in CollectionService:GetTagged(tag) do add(x) end
end

local function prompt(at: Vector3, parent: BasePart, action: string, object: string, hold: number, range: number): ProximityPrompt
	local a = Instance.new("Attachment"); a.Parent = parent; a.WorldPosition = at
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold
	pr.MaxActivationDistance = range; pr.RequiresLineOfSight = false
	pr.Parent = a
	return pr
end

-- предмет в руках игрока
local function heldItem(p: Player): (Model?, string?)
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == p.UserId and m:IsDescendantOf(workspace) then
			return m, m:GetAttribute("ItemId") :: string?
		end
	end
	return nil, nil
end

---------------------------------------------------------------- метеостанция
local FORECAST = { Blizzard = "❄ Radio: blizzard after camp %d", Avalanche = "⚠ Radio: avalanche after camp %d",
	Aurora = "✨ Radio: aurora after camp %d", Meteors = "Radio: meteors after camp %d", Gale = "Radio: strong wind after camp %d",
	Rockfall = "Radio: rockfall after camp %d", Eruption = "Radio: an eruption after camp %d", TreeFall = "Radio: rotten trees after camp %d",
	Heatwave = "Radio: a heatwave after camp %d", ThinIce = "Radio: thin ice after camp %d", Tornado = "Radio: a tornado after camp %d", Thunder = "Radio: a thunderstorm after camp %d",
	Quake = "Radio: earth tremors after camp %d", DeepFreeze = "Radio: a deep freeze after camp %d", GiftDrop = "Radio: Santa's mail after camp %d", Midnight = "🔔 Radio: New Year chimes after camp %d", Clear = "☀ Radio: clear sky after camp %d" }
local function powerOn(m: Model)
	for _, d in m:GetDescendants() do
		if d.Name == "Window" and d:IsA("BasePart") and d:GetAttribute("LitColor") then
			d.Color = d:GetAttribute("LitColor") :: Color3; d.Material = Enum.Material.Neon
		elseif d:IsA("PointLight") or d:IsA("Smoke") then d.Enabled = true
		elseif d:GetAttribute("Heater") then
			local f = Instance.new("Fire"); f.Size = 2; f.Heat = 2; f.Parent = d
			CollectionService:AddTag(d, "Campfire") -- внутри тепло
		elseif d.Name == "StationCrate" then d:SetAttribute("Locked", nil) end
	end
	RunState.Did:Fire("Puzzle", 1)
	RunState.addScrap(C.GeneratorScrap)
	RunState.giveAll(("⚡ Generator is on! The crate in the house is unlocked. +%d scrap, +{n} snowflakes"):format(C.GeneratorScrap), Config.Puzzles.Flakes, "good")
	local plan = RunState.Forecast:Invoke(C.ForecastStages) :: {string}
	local stage = (RunState.get("Stage") :: number?) or 1
	for i, kind in plan do
		task.delay(1 + i * 1.5, function() notifyAll(((FORECAST :: any)[kind] or kind):format(stage + i - 1), "info") end)
	end
end

onTag("LandmarkGenerator", function(gen, m)
	local fuel = 0
	local pr = prompt(gen.Position, gen, "Add fuel", ("Generator 0/%d"):format(C.GeneratorFuel), C.HoldTime, 11)
	pr.Triggered:Connect(function(p: Player)
		if fuel >= C.GeneratorFuel then return end
		local item, id = heldItem(p)
		if not item or (id ~= "FuelCan" and id ~= "Firewood") then
			notify(p, "Bring a fuel can or firewood in your hands", "warn")
			return
		end
		item:Destroy()
		fuel += 1
		pr.ObjectText = ("Generator %d/%d"):format(fuel, C.GeneratorFuel)
		if fuel < C.GeneratorFuel then
			notifyAll(("%s fueled the generator: %d/%d"):format(p.DisplayName, fuel, C.GeneratorFuel), "good")
			return
		end
		pr.Enabled = false
		powerOn(m)
	end)
end)

---------------------------------------------------------------- деревня
onTag("LandmarkTrader", function(counter, _m)
	local left = C.TradeLimit
	local pr = prompt(counter.Position + Vector3.new(0, 1.5, 0), counter, "Sell item", "Herders' counter", 0.6, 11)
	pr.Triggered:Connect(function(p: Player)
		if left <= 0 then return end
		local item, id = heldItem(p)
		if not item or not id then
			notify(p, "Hold an item to sell it for ⚙ scrap", "info")
			return
		end
		if ITEMS[id] and (ITEMS[id].Medkit or ITEMS[id].Gift) then notify(p, "The herders won't take this. Keep it", "info") return end
		local price = (C.TradePrice :: any)[id] or C.TradeDefault
		left -= 1
		item:Destroy()
		RunState.addScrap(price)
		notifyAll(("%s sold %s: +%d ⚙ scrap"):format(p.DisplayName, (ITEMS[id] and ITEMS[id].Title) or id, price), "good")
		if id == "Fish" then
			-- уху варят на всех, кто рядом
			for _, q in Players:GetPlayers() do
				local r = q.Character and q.Character:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") and (r.Position - counter.Position).Magnitude < C.SoupRange and q:GetAttribute("Warmth") then
					q:SetAttribute("Warmth", Config.Warmth.Max)
				end
			end
			notifyAll("🍲 Herders made fish soup: everyone nearby is warm!", "good")
		end
		if left <= 0 then
			pr.Enabled = false
			notifyAll("The herders have nothing left to trade", "info")
		end
	end)
end)

onTag("LandmarkReindeer", function(gate, m)
	local pr = prompt(gate.Position, gate, ("Buy for %d ⚙"):format(C.ReindeerCost), "Reindeer team", 1, 13)
	pr.Triggered:Connect(function(p: Player)
		if not pr.Enabled then return end
		if not RunState.spendScrap(C.ReindeerCost) then
			notify(p, ("Need %d ⚙ scrap"):format(C.ReindeerCost), "warn")
			return
		end
		-- олени сами бегут к саням и запрягаются; сани далеко — упряжка в руках или рядом с покупателем
		local give = script.Parent:WaitForChild("PartsService"):WaitForChild("GivePart") :: BindableFunction
		local ok, how = give:Invoke(p, "Reindeer", true)
		if not ok then
			RunState.addScrap(C.ReindeerCost)
			notify(p, how, "warn")
			return
		end
		pr.Enabled = false
		notifyAll(if how == "mounted" then "🦌 Reindeer team bought and harnessed! Hold W: they pull" else "🦌 Reindeer team bought! Carry it to the sled", "built")
	end)
end)

---------------------------------------------------------------- маяки: мигают, пока место стоит в мире
local beacons: {[BasePart]: Color3} = {}
onTag("LandmarkBeacon", function(b) beacons[b] = b.Color end)
local on = true
while true do
	task.wait(if on then 1.3 else 0.7)
	on = not on
	for b, color in beacons do
		if not b:IsDescendantOf(workspace) then beacons[b] = nil continue end
		b.Color = if on then color else Color3.fromRGB(70, 26, 28)
		b.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end
