--!strict
-- Магазин скинов саней: покупка за ❄ и выбор. На санях виден скин водителя.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage.Remotes

local SKINS: {[string]: any} = {}
for _, s in Config.Skins do SKINS[s.Id] = s end
local CLASSES: {[string]: any} = {}
for _, c in Config.Classes do CLASSES[c.Id] = c end

-- значок класса над головой: команда видит, кто что умеет
local function updateTag(p: Player)
	local char = p.Character
	local head = char and char:FindFirstChild("Head")
	if not head then return end
	local cls = CLASSES[(p:GetAttribute("Class") :: string?) or "Rider"] or CLASSES.Rider
	local bb = head:FindFirstChild("ClassTag") :: BillboardGui?
	if not bb then
		local nb = Instance.new("BillboardGui"); nb.Name = "ClassTag"
		nb.Size = UDim2.fromOffset(150, 26); nb.StudsOffset = Vector3.new(0, 2.6, 0); nb.MaxDistance = 90; nb.LightInfluence = 0
		local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne; t.TextSize = 18; t.TextColor3 = Color3.fromRGB(255, 193, 7); t.TextStrokeTransparency = 0.3; t.Parent = nb
		nb.Parent = head
		bb = nb
	end
	((bb :: BillboardGui):FindFirstChild("Text") :: TextLabel).Text = cls.Icon .. " " .. cls.Title
	;(bb :: BillboardGui).Enabled = cls.Id ~= "Rider"
end

-- какие детали саней красить какой частью скина
local ROLE = {
	Base = "Body", Rail = "Body", Backrest = "Body", Hood = "Body",
	RailTrim = "Trim", HoodTrim = "Trim", BackTrim = "Trim",
	Runner = "Metal", RunnerCurl = "Metal", Strut = "Metal",
	DriverSeat = "Seat", Seat2 = "Seat", Seat3 = "Seat", Seat4 = "Seat",
	Lantern = "Lamp",
}
local DEFAULT_MAT = { Body = Enum.Material.SmoothPlastic, Trim = Enum.Material.SmoothPlastic, Metal = Enum.Material.Metal, Seat = Enum.Material.Fabric, Lamp = Enum.Material.Neon }

local function applySkin(sled: Model, id: string)
	local skin = SKINS[id] or SKINS[Config.DefaultSkin]
	if sled:GetAttribute("Skin") == skin.Id then return end
	sled:SetAttribute("Skin", skin.Id)
	for _, d in sled:GetDescendants() do
		local role = d:IsA("BasePart") and ROLE[d.Name]
		if role then
			local part = d :: BasePart
			part.Color = skin[role]
			part.Material = skin[role .. "Material"] or DEFAULT_MAT[role]
		end
		if d:IsA("PointLight") and d.Parent and d.Parent.Name == "Lantern" then (d :: PointLight).Color = skin.Lamp end
	end
end

local function getSled(): Model?
	local s = workspace:FindFirstChild("Sled")
	return if s and s:IsA("Model") then s else nil
end

local function driverOf(sled: Model): Player?
	local seat = sled:FindFirstChild("DriverSeat") :: VehicleSeat?
	local hum = seat and seat.Occupant
	return hum and Players:GetPlayerFromCharacter(hum.Parent) or nil
end

-- сани без водителя на старте показывают скин того, кто последним выбрал
local lastChooser: Player? = nil

local function refreshSled()
	local sled = getSled()
	if not sled then return end
	local driver = driverOf(sled)
	local who = driver or (if lastChooser and lastChooser.Parent then lastChooser else Players:GetPlayers()[1])
	applySkin(sled, if who then DataService.equippedSkin(who) else Config.DefaultSkin)
end

local function watchSled(sled: Instance)
	if sled.Name ~= "Sled" or not sled:IsA("Model") then return end
	local seat = sled:WaitForChild("DriverSeat", 5) :: VehicleSeat?
	if seat then seat:GetPropertyChangedSignal("Occupant"):Connect(refreshSled) end
	refreshSled()
end
-- данные игрока загружаются позже появления саней: перекрашиваем, когда скин стал известен
local function watchPlayer(p: Player)
	p:GetAttributeChangedSignal("Class"):Connect(function() updateTag(p) end)
	p.CharacterAdded:Connect(function(c) c:WaitForChild("Head", 5); updateTag(p) end)
	if p.Character then task.spawn(updateTag, p) end
	p:GetAttributeChangedSignal("EquippedSkin"):Connect(function()
		local sled = getSled()
		if not sled then return end
		local d = driverOf(sled)
		if d == p or (d == nil and RunState.get("State") == "Waiting") then refreshSled() end
	end)
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do watchPlayer(p) end

workspace.ChildAdded:Connect(watchSled)
for _, c in workspace:GetChildren() do task.spawn(watchSled, c) end

local function nearShop(p: Player): boolean
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then return false end
	for _, s in CollectionService:GetTagged("SkinShop") do
		if s:IsA("BasePart") and (s.Position - r.Position).Magnitude < 20 then return true end
	end
	return false
end

local lastCall: {[Player]: number} = {}
Remotes.RequestSkin.OnServerInvoke = function(p: Player, action: any, id: any)
	local now = os.clock()
	if lastCall[p] and now - lastCall[p] < 0.3 then return false, "Too fast" end
	lastCall[p] = now
	if type(action) ~= "string" or type(id) ~= "string" then return false, "Bad request" end
	if not nearShop(p) then return false, "Go to the sled shop" end
	-- классы
	if action == "buyClass" or action == "equipClass" then
		local cls = CLASSES[id]
		if not cls then return false, "Unknown class" end
		if RunState.get("State") ~= "Waiting" then return false, "Change class before the ride" end
		local ok, msg
		if action == "buyClass" then
			ok, msg = DataService.buyClass(p, id, cls.Price)
			if ok then Remotes.Notify:FireAllClients(("%s is now a %s %s!"):format(p.DisplayName, cls.Icon, cls.Title), "good") end
		else
			ok, msg = DataService.equipClass(p, id)
		end
		return ok, msg
	end
	local skin = SKINS[id]
	if not skin then return false, "Unknown skin" end
	local ok, msg
	if action == "buy" then
		ok, msg = DataService.buySkin(p, id, skin.Price)
		if ok then Remotes.Notify:FireAllClients(("%s bought the %s sled!"):format(p.DisplayName, skin.Title), "good") end
	elseif action == "equip" then
		ok, msg = DataService.equipSkin(p, id)
	else
		return false, "Bad request"
	end
	if ok then
		lastChooser = p
		local state = RunState.get("State")
		local sled = getSled()
		if sled and (driverOf(sled) == p or (driverOf(sled) == nil and state == "Waiting")) then refreshSled() end
	end
	return ok, msg
end

Players.PlayerRemoving:Connect(function(p)
	lastCall[p] = nil
	if lastChooser == p then lastChooser = nil end
end)
