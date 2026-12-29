--!strict
-- Места у дороги (их ставит PlaceGen): рыбалка у лунки и подзорная труба на вышке.
-- Ящики открывает LootService, предметы и кристаллы — PropService.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local P = Config.Places
local Remotes = ReplicatedStorage.Remotes

local function makePrompt(spot: BasePart, action: string, object: string, hold: number, range: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold
	pr.MaxActivationDistance = range; pr.RequiresLineOfSight = false
	pr.Parent = spot
	return pr
end

local function onTag(tag: string, setup: (BasePart) -> ())
	local function add(x: Instance)
		if x:IsA("BasePart") and not x:GetAttribute("Ready") then x:SetAttribute("Ready", true); setup(x) end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	for _, x in CollectionService:GetTagged(tag) do add(x) end
end

-- лунка: держать E, рыба выпрыгивает на лёд
onTag("FishSpot", function(spot)
	local left = P.FishCount
	local pr = makePrompt(spot, "Fish", "Ice hole", P.FishTime, 10)
	pr.Triggered:Connect(function(p: Player)
		if left <= 0 then return end
		left -= 1
		local g = Instance.new("Part"); g.Name = "PropSpawn"; g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
		g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
		g.CFrame = spot.CFrame * CFrame.new(0, 1, 0)
		g:SetAttribute("ItemId", "Fish"); g:SetAttribute("Pop", true)
		g.Parent = spot.Parent
		CollectionService:AddTag(g, "PropSpawn")
		Remotes.Notify:FireAllClients(p.DisplayName .. " caught a fish 🐟", "good")
		if left <= 0 then pr.Enabled = false end
	end)
end)

-- подзорная труба: над местами впереди на время появляются названия
-- row: издали надписи стоят кучно, поэтому дальние подняты выше
local function showMark(mark: BasePart, meters: number, row: number)
	local old = mark:FindFirstChild("Spotted"); if old then old:Destroy() end
	local bb = Instance.new("BillboardGui"); bb.Name = "Spotted"; bb.Size = UDim2.fromOffset(170, 44)
	bb.SizeOffset = Vector2.new(0, 0.5 + row * 1.1)
	bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.Parent = mark
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextStrokeColor3 = Color3.fromRGB(12, 18, 30); t.TextStrokeTransparency = 0.3
	t.Font = Enum.Font.FredokaOne; t.TextSize = 19; t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = ("%s\n%d m"):format(mark:GetAttribute("Title") :: string, meters); t.Parent = bb
	task.delay(P.LookTime, function() bb:Destroy() end)
end

onTag("Lookout", function(spot)
	local pr = makePrompt(spot, "Look around", "Spyglass", 1, 8)
	pr.Triggered:Connect(function(p: Player)
		if not spot:GetAttribute("Paid") then
			spot:SetAttribute("Paid", true)
			RunState.giveAll("🔭 What a view! +{n} snowflakes", Config.Wonders.Flakes, "good")
		end
		local here = (RunState.get("Distance") :: number?) or 0
		local seen: {{mark: BasePart, d: number}} = {}
		for _, mark in CollectionService:GetTagged("PlaceMark") do
			if mark:IsA("BasePart") and mark:IsDescendantOf(workspace) then
				local d = (mark.Position - spot.Position).Magnitude
				if d > 60 and d < P.LookRange and ((mark:GetAttribute("Dist") :: number?) or 0) > here + 30 then
					table.insert(seen, {mark = mark, d = d})
				end
			end
		end
		table.sort(seen, function(x, y) return x.d < y.d end)
		for i, v in seen do showMark(v.mark, math.floor(v.d / 10) * 10, i - 1) end
		local n = #seen
		if n == 0 then
			Remotes.Notify:FireClient(p, "🔭 Only snow ahead...", "info")
		else
			Remotes.Notify:FireAllClients(("🔭 %s spotted %d %s ahead"):format(p.DisplayName, n, if n == 1 then "place" else "places"), "good")
		end
	end)
end)
