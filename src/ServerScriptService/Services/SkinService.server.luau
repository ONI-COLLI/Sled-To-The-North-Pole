--!strict
-- Магазин скинов саней: покупка за ❄ и выбор. На санях всегда скин владельца группы (hostOf), кто бы ни правил.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Remotes = ReplicatedStorage.Remotes

local SKINS: {[string]: any} = {}
for _, s in Config.Skins do SKINS[s.Id] = s end
local DECOR: {[string]: any} = {}
for _, it in Config.Decor.Items do DECOR[it.Id] = it end
local CLASSES: {[string]: any} = {}
for _, c in Config.Classes do CLASSES[c.Id] = c end
local ROLES: {[string]: any} = {}
for _, r in Config.SledRoles do ROLES[r.Id] = r end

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
	Ui.setText((bb :: BillboardGui):FindFirstChild("Text") :: TextLabel, cls.Icon .. " " .. cls.Title)
	;(bb :: BillboardGui).Enabled = cls.Id ~= "Rider"
	-- звезда: дошёл до полюса. Себе не видна, чтобы не мешала
	if ((p:GetAttribute("Finishes") :: number?) or 0) > 0 and not head:FindFirstChild("PoleStar") then
		local s = Instance.new("BillboardGui"); s.Name = "PoleStar"; s.Size = UDim2.fromOffset(26, 26)
		s.StudsOffset = Vector3.new(0, 3.7, 0); s.MaxDistance = 120; s.LightInfluence = 0; s.PlayerToHideFrom = p
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.Text = "★"
		t.TextColor3 = Color3.fromRGB(255, 214, 80); t.TextStrokeTransparency = 0.3; t.Parent = s
		s.Parent = head
	end
end

-- вид саней собирает SledLook: модель скина из ServerStorage.Models.Sled поверх скрытого шаблона
local function applySkin(sled: Model, id: string)
	local skin = SKINS[id] or SKINS[Config.DefaultSkin]
	if sled:GetAttribute("Skin") == skin.Id and sled:FindFirstChild("Look") then return end
	SledLook.setSkin(sled, skin.Id)
end

local function getSled(): Model?
	local s = workspace:FindFirstChild("Sled")
	return if s and s:IsA("Model") then s else nil
end

-- владелец группы: кто собрал её в лобби (PartyHost ставит PartyService). Его нет — хозяин приватного сервера, если он здесь, иначе тот, кто зашёл на сервер раньше всех.
-- Вышел — владельцем становится следующий по времени входа
local joinedAt: {[Player]: number} = {}
local joinSeq = 0
local function hostOf(): Player?
	local host = workspace:GetAttribute("PartyHost")
	local h = if type(host) == "number" then Players:GetPlayerByUserId(host) else nil
	if h then return h end
	local owner = game.PrivateServerOwnerId
	if owner ~= 0 then
		local p = Players:GetPlayerByUserId(owner)
		if p then return p end
	end
	local best, bestT = nil, math.huge
	for _, p in Players:GetPlayers() do
		local t = joinedAt[p] or math.huge
		if t < bestT then best, bestT = p, t end
	end
	return best or Players:GetPlayers()[1]
end

local function refreshSled()
	local sled = getSled()
	if not sled then return end
	local who = hostOf()
	workspace:SetAttribute("GroupOwner", if who then who.UserId else nil)
	applySkin(sled, if who then DataService.equippedSkin(who) else Config.DefaultSkin)
	SledLook.setDecor(sled, if who then DataService.decorOf(who) else {})
	-- роль саней действует весь забег: после выезда её не меняем, даже если хозяин вышел
	if RunState.get("State") == "Waiting" or sled:GetAttribute("Role") == nil then
		SledLook.setRole(sled, if who then DataService.sledRole(who) else Config.DefaultSledRole)
	end
end

local function watchSled(sled: Instance)
	if sled.Name ~= "Sled" or not sled:IsA("Model") then return end
	-- сломанные сани выглядят сломанными
	sled:GetAttributeChangedSignal("Broken"):Connect(function() SledLook.refresh(sled :: Model) end)
	refreshSled()
end
-- данные игрока загружаются позже появления саней: перекрашиваем, когда скин стал известен
local function watchPlayer(p: Player)
	p:GetAttributeChangedSignal("Class"):Connect(function() updateTag(p) end)
	p:GetAttributeChangedSignal("Finishes"):Connect(function() updateTag(p) end)
	p.CharacterAdded:Connect(function(c) c:WaitForChild("Head", 5); updateTag(p) end)
	if p.Character then task.spawn(updateTag, p) end
	joinSeq += 1
	joinedAt[p] = joinSeq
	local function changed()
		if hostOf() == p then refreshSled() end
	end
	p:GetAttributeChangedSignal("EquippedSkin"):Connect(changed)
	p:GetAttributeChangedSignal("Decor"):Connect(changed)
	p:GetAttributeChangedSignal("SledRole"):Connect(changed)
end
workspace:GetAttributeChangedSignal("PartyHost"):Connect(function() refreshSled() end)
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do watchPlayer(p) end

workspace.ChildAdded:Connect(watchSled)
for _, c in workspace:GetChildren() do task.spawn(watchSled, c) end

local function nearShop(p: Player): boolean
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then return false end
	for _, s in CollectionService:GetTagged("SkinShop") do
		if s:IsA("BasePart") and (s.Position - r.Position).Magnitude < ((s:GetAttribute("Reach") :: number?) or 14) + 6 then return true end
	end
	return false
end

local lastCall: {[Player]: number} = {}
Remotes.RequestSkin.OnServerInvoke = function(p: Player, action: any, id: any)
	local now = os.clock()
	if lastCall[p] and now - lastCall[p] < 0.3 then return false, "Too fast" end
	lastCall[p] = now
	if type(action) ~= "string" or type(id) ~= "string" then return false, "Bad request" end
	if not nearShop(p) then return false, "Go to the shop in the lobby" end
	-- классы
	if action == "buyClass" or action == "equipClass" then
		local cls = CLASSES[id]
		if not cls then return false, "Unknown class" end
		if not p:GetAttribute("InLobby") then return false, "Change your role in the lobby" end
		local ok, msg
		if action == "buyClass" then
			ok, msg = DataService.buyClass(p, id, cls.Price)
			if ok then Remotes.Notify:FireAllClients(("%s is now a %s %s!"):format(p.DisplayName, cls.Icon, cls.Title), "good") end
		else
			ok, msg = DataService.equipClass(p, id)
		end
		return ok, msg
	end
	-- роли саней
	if action == "buySledRole" or action == "equipSledRole" then
		local role = ROLES[id]
		if not role then return false, "Unknown sled role" end
		if not p:GetAttribute("InLobby") then return false, "Change the sled role in the lobby" end
		if action == "equipSledRole" then return DataService.equipSledRole(p, id) end
		local ok, msg = DataService.buySledRole(p, id, role.Price)
		if ok then Remotes.Notify:FireAllClients(("%s turned the sled into %s %s!"):format(p.DisplayName, role.Icon, role.Title), "good") end
		return ok, msg
	end
	-- украшения саней: покупка надевает; equip на надетом — снять
	if action == "buyDecor" or action == "equipDecor" then
		local def = DECOR[id]
		if not def then return false, "Unknown item" end
		local ok, msg
		if action == "buyDecor" then
			if (Config.Decor.NotSold :: {[string]: boolean})[def.Slot] then return false, "Runners are not for sale: find them on the road" end
			ok, msg = DataService.buyDecor(p, id, def.Slot, def.Price)
		else
			local on = DataService.decorOf(p)[def.Slot] == id
			ok, msg = DataService.equipDecor(p, if on then nil else id, def.Slot)
		end
		if ok and hostOf() == p then refreshSled() end
		return ok, msg
	end
	local skin = SKINS[id]
	if not skin then return false, "Unknown skin" end
	local ok, msg
	if action == "buy" then
		if ((p:GetAttribute("Finishes") :: number?) or 0) < (skin.Poles or 0) then return false, ("Reach the North Pole %d times first"):format(skin.Poles) end
		ok, msg = DataService.buySkin(p, id, skin.Price)
		if ok then Remotes.Notify:FireAllClients(("%s bought the %s sled!"):format(p.DisplayName, skin.Title), "good") end
	elseif action == "equip" then
		ok, msg = DataService.equipSkin(p, id)
	else
		return false, "Bad request"
	end
	if ok then
		if hostOf() == p then refreshSled()
		elseif action == "equip" then msg = "Saved: the group owner's sled skin is shown" end
	end
	return ok, msg
end

Players.PlayerRemoving:Connect(function(p)
	lastCall[p] = nil
	local was = hostOf() == p
	joinedAt[p] = nil
	if was then task.defer(refreshSled) end
end)
