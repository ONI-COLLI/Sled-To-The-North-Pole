--!strict
-- Ящики в лагерях (металлолом, иногда подарок) и подарки на трассе.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local L = Config.Loot
local Remotes = ReplicatedStorage.Remotes
local Dress = require(game:GetService("ServerStorage").Dress)

local giftsFolder = Instance.new("Folder"); giftsFolder.Name = "Gifts"; giftsFolder.Parent = workspace
local rng = Random.new()

-- во время северного сияния подарки дороже
local function giftValue(): number
	return math.floor(Config.Rewards.Gift * ((RunState.get("GiftMul") :: number?) or 1))
end
local function giftBonus()
	local v = giftValue()
	for _, p in Players:GetPlayers() do RunState.give(p, v) end
end

-- вид ящика: модель закрытого или открытого ящика внутри детали-ящика (без модели ящик просто бледнеет)
local function setLook(crate: BasePart, opened: boolean)
	if crate:GetAttribute("NoLook") then return end -- ящик нарисован моделью места (груз с парашютом)
	local want = if opened then "LootCrateOpen" else "LootCrate"
	local look = crate:FindFirstChild("LootCrate") or crate:FindFirstChild("LootCrateOpen")
	if not look or not look:IsA("Model") then crate.Transparency = if opened then 0.55 else 0 return end
	if look.Name == want then return end
	local cf, scale = look:GetPivot(), look:GetScale()
	if Dress.put(want, cf, crate, scale) then look:Destroy() end
end

-- ящики
local function setupCrate(crate: Instance)
	if not crate:IsA("BasePart") then return end
	local prompt = crate:FindFirstChild("OpenPrompt") :: ProximityPrompt?
	if not prompt then
		local np = Instance.new("ProximityPrompt")
		np.Name = "OpenPrompt"; np.ActionText = "Open"; np.ObjectText = "Crate"
		np.HoldDuration = 1; np.MaxActivationDistance = math.max(10, crate.Size.X / 2 + 7); np.RequiresLineOfSight = false
		np.Parent = crate
		prompt = np
		-- заметная метка над ящиком
		local bb = Instance.new("BillboardGui"); bb.Name = "CrateMarker"
		bb.Size = UDim2.fromOffset(110, 44); bb.StudsOffset = Vector3.new(0, 4, 0)
		bb.AlwaysOnTop = true; bb.MaxDistance = 150; bb.Parent = crate
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1)
		tl.BackgroundColor3 = Color3.fromRGB(255, 160, 0); tl.BackgroundTransparency = 0.1
		tl.Font = Enum.Font.FredokaOne; tl.TextSize = 18; tl.TextColor3 = Color3.new(1, 1, 1)
		tl.Parent = bb; require(game:GetService("ReplicatedStorage").Shared.Ui).setText(tl, "⚙ SCRAP\nhold E")
		local uc = Instance.new("UICorner"); uc.CornerRadius = UDim.new(0.3, 0); uc.Parent = tl
		np.Triggered:Connect(function(player)
			if crate:GetAttribute("Opened") then return end
			crate:SetAttribute("Opened", true)
			np.Enabled = false
			bb.Enabled = false
			setLook(crate :: BasePart, true)
			-- у больших ящиков своя добыча (атрибуты ставит PlaceGen)
			local scrap = rng:NextInteger((crate:GetAttribute("ScrapMin") :: number?) or L.CrateScrap[1], (crate:GetAttribute("ScrapMax") :: number?) or L.CrateScrap[2])
			local scav = player:GetAttribute("Class") == "Scavenger"
			if scav then scrap = math.floor(scrap * Config.ClassBonus.ScavengerScrap + 0.5) end
			RunState.addScrap(scrap)
			local text = ("+%d ⚙ scrap%s"):format(scrap, if scav then " (Scavenger)" else "")
			local gifts = (crate:GetAttribute("Gifts") :: number?) or (if rng:NextNumber() < L.CrateGiftChance then 1 else 0)
			if gifts > 0 then
				for _ = 1, gifts do
					RunState.addGift()
					giftBonus()
				end
				text ..= (if gifts == 1 then " and a gift! +%d snowflakes" else " and " .. gifts .. " gifts! +%d snowflakes"):format(giftValue() * gifts)
			end
			Remotes.Notify:FireAllClients(player.DisplayName .. ": " .. text, "good")
			RunState.CrateOpened:Fire(player, crate)
		end)
	end
end

local function resetCrates()
	for _, crate in CollectionService:GetTagged("LootCrate") do
		if crate:IsA("BasePart") then
			setupCrate(crate)
			crate:SetAttribute("Opened", false)
			setLook(crate, false)
			local pr = crate:FindFirstChild("OpenPrompt") :: ProximityPrompt?
			if pr then pr.Enabled = true end
			local mk = crate:FindFirstChild("CrateMarker") :: BillboardGui?
			if mk then mk.Enabled = true end
		end
	end
end

-- подарки на трассе
local function makeGift(cf: CFrame, parent: Instance): Model
	local m = Instance.new("Model"); m.Name = "Gift"
	local box = Instance.new("Part"); box.Name = "Box"; box.Size = Vector3.new(3, 3, 3); box.CFrame = cf
	box.Color = Color3.fromRGB(229, 57, 53); box.Material = Enum.Material.SmoothPlastic
	box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false; box.Parent = m
	for _, sz in {Vector3.new(3.1, 3.1, 0.6), Vector3.new(0.6, 3.1, 3.1)} do
		local r = Instance.new("Part"); r.Name = "Ribbon"; r.Size = sz; r.CFrame = cf
		r.Color = Color3.fromRGB(255, 193, 7); r.Material = Enum.Material.Neon
		r.Anchored = true; r.CanCollide = false; r.CanQuery = false; r.CanTouch = false; r.Parent = m
	end
	local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(255, 200, 80); light.Range = 10; light.Brightness = 1.5; light.Parent = box
	CollectionService:AddTag(light, "GiftLight") -- ночью WeatherFX делает свет ярче
	if Dress.put("Gift", cf * CFrame.new(0, -1.5, 0), m, 1.1) then Dress.hide(m) end
	m.PrimaryPart = box
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = parent
	return m
end

-- подарки появляются вместе с участком трассы и удаляются вместе с ним
local gifts: {Model} = {}
local function onGiftSpawn(mk: Instance)
	if not mk:IsA("BasePart") or mk:GetAttribute("Spawned") then return end
	mk:SetAttribute("Spawned", true)
	table.insert(gifts, makeGift(mk.CFrame, mk.Parent or giftsFolder))
end
CollectionService:GetInstanceAddedSignal("GiftSpawn"):Connect(onGiftSpawn)
for _, mk in CollectionService:GetTagged("GiftSpawn") do onGiftSpawn(mk) end

local function collect(g: Model, who: Player?)
	local idx = table.find(gifts, g)
	if not idx then return end
	table.remove(gifts, idx)
	g:Destroy()
	RunState.addGift()
	giftBonus()
	Remotes.Notify:FireAllClients(("%s grabbed a gift! +%d snowflakes"):format(if who then who.DisplayName else "The sled", giftValue()), "good")
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.1 then return end
	acc = 0
	if #gifts == 0 then return end
	local sled = RunState.sled()
	local sledPos = sled and sled.PrimaryPart and sled.PrimaryPart.Position
	local driver: Player? = nil
	if sled then
		local seat = sled:FindFirstChild("DriverSeat") :: VehicleSeat?
		local occ = seat and seat.Occupant
		driver = occ and Players:GetPlayerFromCharacter(occ.Parent)
	end
	local roots: {{any}} = {}
	for _, p in Players:GetPlayers() do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then table.insert(roots, {p, r.Position}) end
	end
	for i = #gifts, 1, -1 do
		local g = gifts[i]
		if not g.Parent or not g.PrimaryPart then table.remove(gifts, i) continue end
		local gp = (g.PrimaryPart :: BasePart).Position
		if sledPos and (sledPos - gp).Magnitude < L.GiftPickupRadius + 3 then
			collect(g, driver)
		else
			for _, pr in roots do
				if (pr[2] - gp).Magnitude < L.GiftPickupRadius then collect(g, pr[1]) break end
			end
		end
	end
end)

CollectionService:GetInstanceAddedSignal("LootCrate"):Connect(setupCrate)
RunState.RunReset.Event:Connect(resetCrates)
resetCrates()
