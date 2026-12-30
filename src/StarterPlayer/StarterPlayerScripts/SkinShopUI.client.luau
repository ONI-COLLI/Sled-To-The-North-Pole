--!strict
-- Магазин лобби без окон: камера встаёт перед зданием, стрелками листаешь то, что перед ней.
-- У лавки ролей это двойник игрока в вещах роли (ReplicatedStorage.RoleGear), у мастерской — настоящие сани внутри гаража, с полным
-- набором деталей (их собирает сервер, ShopLookService). Видит всё это только сам игрок.
-- Покупка и выбор — RequestSkin (SkinService). Точку сцены ставит LobbyCamp: метка ShopStage, перёд — к камере.
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Controls = require(Shared:WaitForChild("Controls"))
local Grip = require(Shared:WaitForChild("Grip"))
local Season = require(Shared:WaitForChild("Season"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestSkin = Remotes:WaitForChild("RequestSkin") :: RemoteFunction
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local C = Ui.Colors
local LOCKED = Ui.Colors.Row -- тихое серое слово
local GOLD = Color3.fromRGB(255, 226, 140)

---------------------------------------------------------------- что продаётся
local function num(attr: string): number return (player:GetAttribute(attr) :: number?) or 0 end
local function hasId(attr: string, id: string): boolean
	return string.find("," .. ((player:GetAttribute(attr) :: string?) or "") .. ",", "," .. id .. ",", 1, true) ~= nil
end
local function kitText(role: any): string
	local out, count = {}, {}
	for _, id in role.Kit do count[id] = (count[id] or 0) + 1 end
	for _, id in role.Kit do
		local n = count[id]
		if n then
			table.insert(out, Config.Cargo.Items[id].Title .. (if n > 1 then " x" .. n else ""))
			count[id] = nil
		end
	end
	if role.Scrap then table.insert(out, role.Scrap .. " scrap") end
	return if #out > 0 then "Starts with: " .. table.concat(out, ", ") else ""
end
-- вещь на витрине: on — выбрана, own — куплена, do — что послать серверу
type Item = { id: string, title: string, icon: string?, text: string, kit: string, price: number, poles: number,
	event: boolean?, bells: boolean?, on: () -> boolean, own: () -> boolean, buy: string, equip: string, wear: string, worn: string }
type Tab = { title: string, list: () -> {Item} }

-- у праздничной вещи под описанием идёт отсчёт до конца праздника
local function kitLine(it: Item): string
	if not it.event then return it.kit end
	local left = Season.left()
	return if left > 0 then ("New Year only: %s left"):format(Season.text(left)) else "From the New Year event"
end
-- новогоднее видно только в праздник и тем, кто его купил
local function forSale(list: {Item}): {Item}
	local out: {Item} = {}
	for _, it in list do if not it.event or Season.newYear() or it.own() then table.insert(out, it) end end
	return out
end
local function roles(list: {any}, owned: string, equipped: string, default: string, buy: string, equip: string): {Item}
	local out: {Item} = {}
	for _, r in list do
		table.insert(out, { id = r.Id, title = r.Title, icon = r.Icon, text = select(2, Ui.split(r.Text)), kit = if r.Event then "" else kitText(r), price = r.Price, poles = 0,
			event = r.Event ~= nil, bells = r.Bells,
			on = function() return (player:GetAttribute(equipped) or default) == r.Id end,
			own = function() return r.Price == 0 or hasId(owned, r.Id) end,
			buy = buy, equip = equip, wear = "Choose", worn = "Chosen ✓" })
	end
	return out
end
local classItems = roles(Config.Classes, "OwnedClasses", "Class", Config.DefaultClass, "buyClass", "equipClass")
local sledRoles = roles(Config.SledRoles, "OwnedSledRoles", "SledRole", Config.DefaultSledRole, "buySledRole", "equipSledRole")
local skins: {Item} = {}
for _, s in Config.Skins do
	local poles = (s :: any).Poles or 0
	table.insert(skins, { id = s.Id, title = s.Title, icon = nil, text = if (s :: any).Event then "Sled skin. Find gifts on the road and bring them to camps" elseif poles > 0 then ("Reach the North Pole %d times, not on Easy"):format(poles) else "Sled skin", kit = "", price = s.Price, poles = poles,
		on = function() return (player:GetAttribute("EquippedSkin") or Config.DefaultSkin) == s.Id end,
		own = function() return s.Price == 0 or hasId("OwnedSkins", s.Id) end,
		event = (s :: any).Event ~= nil, bells = (s :: any).Bells,
		buy = "buy", equip = "equip", wear = "Equip", worn = "Equipped ✓" })
end
-- всё праздничное ещё и на своей вкладке: в общем списке оно последнее, и до него не долистывают
local function festive(...: {Item}): {Item}
	local out: {Item} = {}
	if Season.newYear() then for _, list in { ... } do for _, it in list do if it.event then table.insert(out, it) end end end end
	return out
end
local TABS: {[string]: {Tab}} = {
	ROLES = { { title = "Roles", list = function() return forSale(classItems) end }, { title = "🎁 New Year", list = function() return festive(classItems) end } },
	SLEDS = { { title = "Sleds", list = function() return forSale(sledRoles) end }, { title = "Skins", list = function() return forSale(skins) end },
		{ title = "🎁 New Year", list = function() return festive(sledRoles, skins) end } },
}
local SLED_AT = CFrame.new(1.6, 0, 0) * CFrame.Angles(0, math.rad(55), 0) -- сани стоят в гараже неподвижно: боком, нос чуть к зрителю

---------------------------------------------------------------- надписи и кнопки
local gui = Instance.new("ScreenGui"); gui.Name = "SkinShop"; gui.ResetOnSpawn = false; gui.DisplayOrder = 7
Ui.autoScale(gui, true)
-- прозрачная подложка на весь экран: её тянут, чтобы повернуть; пока она видна, курсор свободен (ViewCamera)
local root = Instance.new("Frame"); root.Name = "Root"; root.Size = UDim2.fromScale(1, 1); root.BackgroundTransparency = 1; root.Active = true; root.Visible = false
root:SetAttribute("Menu", true); root.Parent = gui

local tabBar = Instance.new("Frame"); tabBar.BackgroundTransparency = 1; tabBar.AnchorPoint = Vector2.new(0.5, 0); tabBar.Position = UDim2.new(0.5, 0, 0, 4); tabBar.Size = UDim2.fromOffset(1000, 34); tabBar.Parent = root
do
	local l = Instance.new("UIListLayout"); l.FillDirection = Enum.FillDirection.Horizontal; l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Padding = UDim.new(0, 18); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = tabBar
end
-- карточка внизу: название, что даёт, кнопка; стрелки по бокам от неё, вид на сани и двойника свободен
local TOUCH = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local WIDE, BTN = 400, if TOUCH then 40 else 32
local card = Ui.pill(root, UDim2.fromOffset(WIDE, 100), UDim2.new(0.5, 0, 1, -14), Vector2.new(0.5, 1)); card.Active = true
local head = Ui.label(card, "", 28, { Size = UDim2.new(1, 0, 0, 32), TextTruncate = Enum.TextTruncate.AtEnd })
local place = Ui.label(card, "", 15, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, -18), TextColor3 = Color3.fromRGB(206, 216, 228) })
local info = Ui.label(card, "", 16, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true })
local kit = Ui.label(card, "", 15, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextColor3 = GOLD, TextWrapped = true })
local act = Instance.new("TextButton"); act.Size = UDim2.new(1, 0, 0, BTN)
act.BorderSizePixel = 0; act.Font = Ui.Font; act.TextSize = 24; act.TextColor3 = C.White; act.Text = ""
do
	-- строки одна под другой; пустая места не занимает
	local body = Instance.new("Frame"); body.BackgroundTransparency = 1; body.Position = UDim2.fromOffset(0, 34); body.Size = UDim2.new(1, 0, 0, 0); body.AutomaticSize = Enum.AutomaticSize.Y; body.Parent = card
	local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 5); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = body
	for i, g in { info, kit, act } :: {any} do g.LayoutOrder = i; g.Parent = body end
	for _, t in { info, kit } do
		t.Visible = false
		t:GetPropertyChangedSignal("Text"):Connect(function() t.Visible = t.Text ~= "" end)
	end
	card.Size = UDim2.fromOffset(WIDE, 0); card.AutomaticSize = Enum.AutomaticSize.Y
	local pad = Instance.new("UIPadding"); pad.PaddingBottom = UDim.new(0, 2); pad.Parent = card
end

local function arrow(text: string, side: number): TextButton
	local size = if TOUCH then 48 else 44
	local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = UDim2.new(0.5, side * (WIDE / 2 + size / 2 + 8), 1, -58); b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = C.Dark; b.BorderSizePixel = 0; b.Font = Ui.Font; b.TextSize = 56; b.TextColor3 = C.White; b.Text = text
	b.Parent = root
	return b
end
local prevB, nextB = arrow("‹", -1), arrow("›", 1)
local exit = Instance.new("TextButton"); exit.AnchorPoint = Vector2.new(0, 1); exit.Position = UDim2.new(0, 16, 1, -14); exit.Size = UDim2.fromOffset(if TOUCH then 64 else 76, if TOUCH then 40 else 28)
exit.BackgroundColor3 = C.Dark; exit.BorderSizePixel = 0; exit.Text = ""; exit.Parent = root
do
	local function build()
		for _, d in exit:GetChildren() do if not d:IsA("UIScale") then d:Destroy() end end
		local x = 0
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			local cap, w = Controls.cap(exit, if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "B" else "E", 0.68)
			cap.Position = UDim2.fromOffset(0, 4); x = w + 8
		end
		Ui.label(exit, "Exit", 20, { Size = UDim2.new(1, -x, 1, 0), Position = UDim2.fromOffset(x, 0), TextXAlignment = Enum.TextXAlignment.Left })
	end
	build()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(build)
end
-- геймпасс x2 ❄: справа внизу над счётчиком. Есть, только если сервер разрешил предложить (DoubleFlakes = false) и цена известна;
-- окно покупки открывается только по нажатию
local PASS = Config.Monetization.DoubleSnowflakesPass
local pass = Instance.new("TextButton"); pass.Name = "DoublePass"; pass.AnchorPoint = Vector2.new(1, 1); pass.Position = UDim2.new(1, -16, 1, -40); pass.Size = UDim2.fromOffset(250, 42)
pass.BackgroundColor3 = C.Dark; pass.BorderSizePixel = 0; pass.Text = ""; pass.Visible = false; pass.Parent = root
local passPrice = Ui.label(pass, "", 17, { Size = UDim2.fromOffset(74, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 2), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right })
Ui.label(pass, "Double snowflakes", 17, { Size = UDim2.new(1, -78, 0, 20), Position = UDim2.fromOffset(0, 2), TextXAlignment = Enum.TextXAlignment.Right })
Ui.label(pass, "Every trip, except first-time rewards", 13, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 23), TextColor3 = Color3.fromRGB(206, 216, 228), TextXAlignment = Enum.TextXAlignment.Right })
-- на узком экране (телефон) место справа внизу занимает стрелка: кнопка встаёт выше неё
local function placePass()
	local s = gui:FindFirstChild("AutoScale")
	local narrow = root.AbsoluteSize.X / (if s and s:IsA("UIScale") then s.Scale else 1) < 1040
	pass.Position = UDim2.new(1, -16, 1, if narrow then -92 else -40)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePass)
local function passCap()
	local old = pass:FindFirstChild("Key")
	if old then old:Destroy() end
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then return end
	local cap, w = Controls.cap(pass, "Y", 0.6)
	cap.Position = UDim2.new(0, -w - 8, 0.5, -9)
end
passCap()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(passCap)
local paying = false -- открыто окно покупки Roblox: Enter и Space не должны заодно купить вещь за снежинки
local pricing = false
local function syncPass()
	local offer = PASS ~= 0 and player:GetAttribute("DoubleFlakes") == false
	pass.Visible = offer and passPrice.Text ~= ""
	if not offer or passPrice.Text ~= "" or pricing or not root.Visible then return end
	pricing = true
	task.spawn(function()
		local ok, data = pcall(function() return MarketplaceService:GetProductInfoAsync(PASS, Enum.InfoType.GamePass) end)
		pricing = false
		if ok and data and data.IsForSale and data.PriceInRobux then
			passPrice.Text = utf8.char(0xE002) .. " " .. data.PriceInRobux -- цена всегда из Roblox: у игрока она может быть своя
			syncPass()
		end
	end)
end
player:GetAttributeChangedSignal("DoubleFlakes"):Connect(syncPass)
root:GetPropertyChangedSignal("Visible"):Connect(function() placePass(); syncPass() end)
local function offerPass()
	if not pass.Visible then return end
	paying = true
	if not pcall(function() MarketplaceService:PromptGamePassPurchase(player, PASS) end) then paying = false end
end
pass.Activated:Connect(offerPass)
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function() task.wait(0.3); paying = false end)
gui.Parent = player:WaitForChild("PlayerGui")
-- вещи ролей грузим заранее, иначе при перелистывании рука секунду пустая
task.spawn(function()
	local store = ReplicatedStorage:WaitForChild("RoleGear", 60)
	if store and player:GetAttribute("InLobby") ~= false then pcall(function() game:GetService("ContentProvider"):PreloadAsync({ store }) end) end
end)

---------------------------------------------------------------- сцена
local tabs: {Tab} = {}
local tabButtons: {TextButton} = {}
local tab, index = 1, 1
local items: {Item} = {}
local where = CFrame.identity -- точка сцены
local kind = ""
local from, fov0, since = CFrame.identity, 70, 0
local stageBox: Folder? = nil
local session = 0

local yaw, yawTo, drag, dragged = 0, 0, false, -10 -- поворот двойника у лавки ролей (сани не крутятся); dragged — когда крутили руками
local hop = 0 -- подпрыгивает при покупке

-- двойник игрока
type Rig = { model: Model, hum: Humanoid, root: BasePart, lift: number, gear: {Model}, hold: AnimationTrack?, cheer: AnimationTrack? }
local rig: Rig? = nil
local spin = 0 -- оборот при смене роли, 1 → 0
local swapTo: string? = nil

local function animOf(char: Model, name: string): Animation?
	local a = char:FindFirstChild("Animate")
	local f = a and a:FindFirstChild(name)
	return f and f:FindFirstChildWhichIsA("Animation") :: Animation?
end
local function makeRig(): Rig?
	local char = player.Character
	if not char or not char:FindFirstChildOfClass("Humanoid") then return nil end
	local was = char.Archivable
	char.Archivable = true
	local m = char:Clone()
	char.Archivable = was
	if not m then return nil end
	m.Name = "Mannequin"
	for _, d in m:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("BillboardGui") or d:IsA("Tool") or d:IsA("ProximityPrompt") or d:IsA("Highlight") or d:IsA("Sound") then d:Destroy() end
	end
	for _, d in m:GetChildren() do if d:IsA("Model") or d.Name == "RoleWear" then d:Destroy() end end -- вещь, что была в руках, и вещи своей роли (RoleWear)
	for _, d in m:GetDescendants() do
		local was = d:GetAttribute("WearT")
		if d:IsA("BasePart") and type(was) == "number" then d.Transparency = was end -- причёска, спрятанная под шапкой роли
	end
	for _, t in CollectionService:GetTags(m) do CollectionService:RemoveTag(m, t) end
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then m:Destroy() return nil end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.EvaluateStateMachine = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = d == hrp; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
	end
	-- своя шапка мешала бы шапке роли; причёска остаётся
	for _, a in m:GetChildren() do
		if a:IsA("Accessory") then
			local h = a:FindFirstChild("Handle")
			if h and h:FindFirstChild("HatAttachment") then a:Destroy() end
		end
	end
	m.Parent = stageBox
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then animator = Instance.new("Animator"); (animator :: Animator).Parent = hum end
	local function load(name: string, pr: Enum.AnimationPriority, loop: boolean): AnimationTrack?
		local a = animOf(char, name)
		if not a then return nil end
		local ok, t = pcall(function() return (animator :: Animator):LoadAnimation(a) end)
		if not ok then return nil end
		t.Priority = pr; t.Looped = loop
		return t
	end
	for _, t in (animator :: Animator):GetPlayingAnimationTracks() do t:Stop(0) end
	local idle = load("idle", Enum.AnimationPriority.Idle, true)
	if idle then idle:Play(0) end
	return { model = m, hum = hum, root = hrp, lift = hum.HipHeight + hrp.Size.Y / 2, gear = {}, hold = load("toolnone", Enum.AnimationPriority.Action, true), cheer = load("cheer", Enum.AnimationPriority.Action2, false) }
end
-- вещи в кулаке: как повернуть модель в ладони (ось ладони смотрит вперёд, по предплечью) и где у неё хват
local HOLD: {[string]: CFrame} = {
	Axe = CFrame.new(0, 1.7, 0) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, 0.22), -- лезвием наружу, а не в голову
	Shovel = CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, 0.2), Torch = CFrame.new(0, 1.15, 0) * CFrame.Angles(0, 0, 0.2), Dynamite = CFrame.new(0, 0.7, 0),
	EnergyBar = CFrame.new(0, 0, 0.6) * CFrame.Angles(-math.pi / 2, 0, 0), Coffee = CFrame.new(0, 0.35, 0),
	Rifle = CFrame.new(0, 0.33, 0.6) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, 0, 0.2), RepairKit = CFrame.new(0, 1.45, 0),
	GearWrench = CFrame.new(0, 0, 0.35) * CFrame.Angles(0, 0, 1.2) * CFrame.Angles(-math.pi / 2, 0, 0), -- губками вверх, боком к зрителю
	GearRocket = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, 0.2), -- палочка в кулаке, головка вверх
	Soup = CFrame.new(0, 0.35, 0) * CFrame.Angles(0, math.pi, 0), -- ложкой наружу: иначе она закрывает лицо
}
-- у этих древко проходит сквозь кулак, остальные лежат на ладони
local SHAFT: {[string]: boolean} = { Axe = true, Shovel = true, Torch = true, Rifle = true, GearRocket = true }
local function wear(r: Rig, role: string)
	for _, g in r.gear do g:Destroy() end
	table.clear(r.gear)
	local store = ReplicatedStorage:FindFirstChild("RoleGear")
	local set = store and store:FindFirstChild(role)
	local held = false
	for _, src in (if set then set:GetChildren() else {}) :: {any} do
		local part: BasePart?, at: CFrame
		if src.Name == "Hand" then
			part, at = Grip.hand(r.model, "Right")
			held = true
		else
			part = r.model:FindFirstChild(if src.Name == "Head" then "Head" else "UpperTorso") :: BasePart?
			local a = part and part:FindFirstChild(if src.Name == "Head" then "HatAttachment" else "BodyBackAttachment")
			at = if a and a:IsA("Attachment") then a.CFrame elseif part then (if src.Name == "Head" then CFrame.new(0, part.Size.Y / 2, 0) else CFrame.new(0, 0, part.Size.Z / 2)) else CFrame.identity
			at = CFrame.new(at.Position)
		end
		if not part then continue end
		local g = src:Clone() :: Model
		if src.Name == "Head" then g:ScaleTo(math.clamp(part.Size.X / 1.2, 0.8, 1.6))
		elseif g:GetAttribute("Item") == "EnergyBar" then g:ScaleTo(1.5) end -- в кулаке иначе не разглядеть
		local id = g:GetAttribute("Item") :: string
		if src.Name == "Hand" and SHAFT[id] then at *= CFrame.new(0, 0, part.Size.X * 0.4) end
		g:PivotTo(part.CFrame * at * (HOLD[id] or CFrame.identity):Inverse())
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") then
				local w = Instance.new("WeldConstraint"); w.Part0 = part; w.Part1 = d; w.Parent = d
			end
		end
		g.Parent = r.model
		table.insert(r.gear, g)
	end
	-- причёска торчала бы сквозь шапку
	local hat = set ~= nil and set:FindFirstChild("Head") ~= nil
	for _, a in r.model:GetChildren() do
		local h = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if h and h:IsA("BasePart") and h:FindFirstChild("HairAttachment") then h.LocalTransparencyModifier = if hat then 1 else 0 end
	end
	if r.hold then if held then r.hold:Play(0.1) else r.hold:Stop(0.1) end end
end

-- сани на витрине: каждый вид просим у сервера один раз
local cache: {[string]: Model} = {}
local onStage: Model? = nil
local drop = 0 -- новые сани опускаются на место, 1 → 0
local puff: ParticleEmitter? = nil
local wanted = ""
local asking = false
local queue: {any} = {}
local function keyOf(q: any): string return q.skin .. "|" .. q.role end
-- вид саней показываем в своём скине, скин — на своём виде саней
local function lookFor(it: Item): any
	if it.buy == "buySledRole" then return { skin = (player:GetAttribute("EquippedSkin") :: string?) or Config.DefaultSkin, role = it.id } end
	return { skin = it.id, role = (player:GetAttribute("SledRole") :: string?) or Config.DefaultSledRole }
end
local function present(key: string, dir: number)
	if key ~= wanted or not stageBox then return end
	local m = cache[key]
	if not m or m == onStage then return end
	if onStage then
		(onStage :: Model).Parent = nil
		if puff then (puff :: ParticleEmitter):Emit(26) end
	end
	onStage = m; drop = 1
	m.Parent = stageBox
end
-- снежная пыль под санями, когда их меняют
local function makePuff()
	local p = Instance.new("Part"); p.Name = "Puff"; p.Size = Vector3.new(26, 0.2, 9); p.Transparency = 1; p.Anchored = true
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CFrame = where * CFrame.new(0, 0.2, 0); p.Parent = stageBox
	local e = Instance.new("ParticleEmitter"); e.Enabled = false; e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(240, 246, 255)); e.LightInfluence = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9); e.Speed = NumberRange.new(2, 6); e.SpreadAngle = Vector2.new(70, 70); e.RotSpeed = NumberRange.new(-60, 60); e.Rotation = NumberRange.new(0, 360)
	e.Parent = p
	puff = e
end
local function pump()
	if asking then return end
	asking = true
	local me = session
	task.spawn(function()
		while me == session and #queue > 0 do
			local q = table.remove(queue, 1)
			local key = keyOf(q)
			if not cache[key] then
				local remote = Remotes:FindFirstChild("ShopLook") :: RemoteFunction?
				local ok, m
				for _ = 1, 4 do
					ok, m = pcall(function() return if remote then remote:InvokeServer(q.skin, q.role) else nil end)
					if me ~= session or (ok and m) then break end
					task.wait(0.15) -- слишком часто: сервер просит подождать
				end
				if me ~= session then break end
				if ok and typeof(m) == "Instance" and m:IsA("Model") then cache[key] = m:Clone() end
			end
			if q.show then present(key, q.dir) end
		end
		if me == session then asking = false end
	end)
end

---------------------------------------------------------------- кто мешает кадру
local hiddenParts: {[Instance]: number} = {}
local hiddenGuis: {[Instance]: boolean} = {}
local hiddenNames: {[Humanoid]: Enum.HumanoidDisplayDistanceType} = {}
local function hideTree(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if (d :: any).LocalTransparencyModifier ~= 1 then
				if hiddenParts[d] == nil then hiddenParts[d] = (d :: any).LocalTransparencyModifier end
				(d :: any).LocalTransparencyModifier = 1
			end
		elseif (d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("Light")) and d.Enabled then hiddenGuis[d] = true; d.Enabled = false end
	end
end
local function clearView()
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if not c then continue end
		if p ~= player and (c:GetPivot().Position - where.Position).Magnitude > 70 then continue end
		hideTree(c)
		local hum = c:FindFirstChildOfClass("Humanoid")
		if hum and not hiddenNames[hum] then hiddenNames[hum] = hum.DisplayDistanceType; hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	end
	-- сани на выставке стоят на том же месте
	if kind == "SLEDS" then
		for _, s in CollectionService:GetTagged("ShowSled") do
			hideTree(s)
			local d = s.Parent and s.Parent:FindFirstChild("DisplaySled")
			if d then hideTree(d) end
		end
	end
end
-- выставочные сани сервер пересобирает каждые 9 секунд: новые детали прячем сразу
local showConns: {RBXScriptConnection} = {}
local function watchShow()
	if kind ~= "SLEDS" then return end
	for _, s in CollectionService:GetTagged("ShowSled") do
		local d = s.Parent and s.Parent:FindFirstChild("DisplaySled")
		if d then
			table.insert(showConns, d.DescendantAdded:Connect(function(x)
				if x:IsA("BasePart") or x:IsA("Decal") then hiddenParts[x] = 0; (x :: any).LocalTransparencyModifier = 1
				elseif x:IsA("Light") and x.Enabled then hiddenGuis[x] = true; x.Enabled = false end
			end))
		end
	end
end
local function restoreView()
	for _, c in showConns do c:Disconnect() end
	table.clear(showConns)
	for d, was in hiddenParts do (d :: any).LocalTransparencyModifier = was end
	for g in hiddenGuis do
		local on = true
		if g.Name == "ClassTag" then -- пока листали, роль могли сменить: у обычного ездока таблички нет
			local c = g:FindFirstAncestorOfClass("Model")
			local p = c and Players:GetPlayerFromCharacter(c)
			on = p ~= nil and (p:GetAttribute("Class") or Config.DefaultClass) ~= Config.DefaultClass
		end
		(g :: any).Enabled = on
	end
	for h, was in hiddenNames do h.DisplayDistanceType = was end
	table.clear(hiddenParts); table.clear(hiddenGuis); table.clear(hiddenNames)
end

---------------------------------------------------------------- показать и купить
local busy = false
local function refresh()
	local it = items[index]
	if not it then return end
	local flakes = num("Snowflakes")
	local text, color
	if it.on() then text = it.worn; color = C.Green
	elseif it.own() then text = it.wear; color = C.Orange
	elseif it.bells then text = ("🎁 %d"):format(it.price); color = if num("Chimes") >= it.price then C.Orange else LOCKED
	elseif num("Finishes") < it.poles then text = ("North Pole %d / %d"):format(num("Finishes"), it.poles); color = LOCKED
	else text = ("❄ %d"):format(it.price); color = if flakes >= it.price then C.Orange else LOCKED end
	Ui.setText(act, text); act.BackgroundColor3 = color
	Ui.setText(place, ("%d / %d"):format(index, #items)) -- снежинки и подарки игрока видны внизу справа (RunHud)
end
local function view(it: Item)
	if kind ~= "ROLES" then return end
	-- рюкзак за спиной: к камере вполоборота спиной
	local store = ReplicatedStorage:FindFirstChild("RoleGear")
	local set = store and store:FindFirstChild(it.id)
	yawTo = if set and set:FindFirstChild("Back") then math.rad(142) else 0
end
local function select(i: number, dir: number)
	if #items == 0 then return end
	index = (i - 1) % #items + 1
	local it = items[index]
	Ui.setText(head, (if it.icon then it.icon .. " " else "") .. it.title)
	info.Text = it.text; kit.Text = kitLine(it)
	if dir ~= 0 then Ui.pop(head, 0.85) end
	prevB.Visible = #items > 1; nextB.Visible = #items > 1
	dragged = -10
	view(it)
	refresh()
	if kind == "ROLES" then
		if dir == 0 then
			swapTo = nil; spin = 0 -- вкладку сменили на полпути: начатая смена роли уже не нужна
			if rig then wear(rig, it.id) end
		else swapTo = it.id; spin = 1 end
	else
		local q = lookFor(it)
		wanted = keyOf(q)
		if cache[wanted] then present(wanted, if dir == 0 then 1 else dir)
		else
			table.clear(queue) -- пролистали мимо: то, что не успели спросить, уже не нужно
			table.insert(queue, { skin = q.skin, role = q.role, show = true, dir = if dir == 0 then 1 else dir })
			pump()
		end
	end
end
local function setTab(i: number)
	tab = i
	items = tabs[i].list()
	for k, b in tabButtons do b.BackgroundColor3 = if k == i then C.Orange else C.Row end
	local at = 1
	for k, it in items do if it.on() then at = k end end
	select(at, if onStage then 1 else 0)
end
local function buildTabs()
	for _, b in tabButtons do b:Destroy() end
	table.clear(tabButtons)
	tabs = {}
	for _, t in TABS[kind] do if #t.list() > 0 then table.insert(tabs, t) end end
	tabBar.Visible = #tabs > 1
	for i, t in tabs do
		local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(20 + #t.title * 12, if TOUCH then 34 else 28); b.LayoutOrder = i; b.BorderSizePixel = 0
		b.Font = Ui.Font; b.TextSize = 21; b.TextColor3 = C.White; Ui.setText(b, t.title)
		b.Parent = tabBar
		tabButtons[i] = b
		b.Activated:Connect(function() if tab ~= i then setTab(i) end end)
	end
end

local function press()
	local it = items[index]
	if not it or busy or paying then return end
	if it.on() then return end
	busy = true
	local own = it.own()
	local ok, done, msg = pcall(function() return RequestSkin:InvokeServer(if own then it.equip else it.buy, it.id) end)
	busy = false
	if not root.Visible then return end
	if ok and done then
		if not own then Sfx.play("Coins", nil, 0.7) end
		hop = 1
		if rig and rig.cheer and kind == "ROLES" then rig.cheer:Play(0.15) end
		refresh()
	else
		Ui.setText(act, if ok then tostring(msg) else "Try again")
		act.TextSize = 18
		task.delay(1.6, function() act.TextSize = 24; refresh() end)
	end
end
-- мышь и палец под окном покупки сюда не попадут: значит, оно закрыто, даже если Roblox об этом не сказал
act.Activated:Connect(function() paying = false; press() end)
task.spawn(function()
	local was = Season.newYear()
	while true do
		task.wait(1)
		local it, now = items[index], Season.newYear()
		if player:GetAttribute("SceneCam") == "shop" then
			if was and not now then buildTabs(); setTab(1) -- праздник кончился, пока смотрели: его вкладки больше нет
			elseif it and it.event then kit.Text = kitLine(it) end
		end
		was = now
	end
end)
prevB.Activated:Connect(function() select(index - 1, -1) end)
nextB.Activated:Connect(function() select(index + 1, 1) end)
for _, a in { "Finishes", "Chimes", "Snowflakes", "OwnedSkins", "EquippedSkin", "OwnedClasses", "Class", "OwnedSledRoles", "SledRole" } do
	player:GetAttributeChangedSignal(a):Connect(function() if root.Visible then refresh() end end)
end

---------------------------------------------------------------- клавиши
local ctx = Instance.new("InputContext"); ctx.Name = "ShopContext"; ctx.Priority = 3000; ctx.Sink = true; ctx.Enabled = false
local function action(name: string, keys: {Enum.KeyCode}, fn: () -> ())
	local a = Instance.new("InputAction"); a.Name = name; a.Type = Enum.InputActionType.Bool
	for _, k in keys do local b = Instance.new("InputBinding"); b.Name = k.Name; b.KeyCode = k; b.Parent = a end
	a.Parent = ctx
	a.Pressed:Connect(function() if root.Visible and os.clock() - since > 0.25 then fn() end end)
end
local K = Enum.KeyCode
local close: () -> ()
action("Prev", { K.Left, K.A, K.DPadLeft }, function() select(index - 1, -1) end)
action("Next", { K.Right, K.D, K.DPadRight }, function() select(index + 1, 1) end)
action("TabPrev", { K.Up, K.W, K.ButtonL1 }, function() if #tabs > 1 then setTab((tab - 2) % #tabs + 1) end end)
action("TabNext", { K.Down, K.S, K.ButtonR1 }, function() if #tabs > 1 then setTab(tab % #tabs + 1) end end)
action("Buy", { K.Return, K.Space, K.ButtonA }, press)
action("Pass", { K.ButtonY }, function() if not paying then offerPass() end end)
action("Exit", { K.E, K.ButtonB }, function() close() end)
ctx.Parent = player:WaitForChild("PlayerScripts")

-- повернуть двойника мышью или пальцем
local lastX: number? = nil
local finger: InputObject? = nil -- какой палец крутит; второй не мешает
root.InputBegan:Connect(function(io: InputObject)
	if kind ~= "ROLES" then return end
	if io.UserInputType == Enum.UserInputType.Touch then
		if finger then return end
		finger = io
	elseif io.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	drag = true; lastX = io.Position.X
end)
UserInputService.InputEnded:Connect(function(io: InputObject)
	if io.UserInputType == Enum.UserInputType.MouseButton1 or io == finger then drag = false; finger = nil end
end)
UserInputService.InputChanged:Connect(function(io: InputObject)
	if io.UserInputType ~= Enum.UserInputType.MouseMovement and io.UserInputType ~= Enum.UserInputType.Touch then return end
	if finger and io ~= finger then return end
	local x = io.Position.X
	if drag and lastX and root.Visible then
		yaw += (x - lastX) * 0.011
		yawTo = yaw; dragged = os.clock()
	end
	lastX = x
end)

---------------------------------------------------------------- войти и выйти
local function rootPart(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function open(which: string)
	if root.Visible or not TABS[which] or player:GetAttribute("SceneCam") then return end
	local stage: BasePart? = nil
	for _, s in CollectionService:GetTagged("ShopStage") do if s:IsA("BasePart") and s:GetAttribute("Tab") == which then stage = s end end
	local me = rootPart()
	if not stage or not me then return end
	kind = which; where = stage.CFrame
	session += 1
	asking, busy, paying, drag, finger = false, false, false, false, nil
	table.clear(queue)
	stageBox = Instance.new("Folder"); (stageBox :: Folder).Name = "ShopScene"; (stageBox :: Folder).Parent = workspace
	from, fov0, since = camera.CFrame, camera.FieldOfView, os.clock()
	Ui.closeAll()
	player:SetAttribute("SceneCam", "shop")
	me.Anchored = true -- стоит на месте, пока листает: стрелки и A/D заняты
	ProximityPromptService.Enabled = false
	ctx.Enabled = true
	if kind == "ROLES" then rig = makeRig() else makePuff() end
	yaw, spin, hop, drop, swapTo = 0, 0, 0, 0, nil
	root.Visible = true
	buildTabs()
	setTab(1)
	clearView()
	watchShow()
	Sfx.play("Page", nil, 0.5)
end
local shut = true
close = function()
	if player:GetAttribute("SceneCam") ~= "shop" then return end
	session += 1
	root.Visible = false
	ctx.Enabled = false
	ProximityPromptService.Enabled = true
	restoreView()
	local me = rootPart()
	if me then me.Anchored = false end
	if stageBox then stageBox:Destroy(); stageBox = nil end
	for _, m in cache do m:Destroy() end
	table.clear(cache)
	onStage, puff = nil, nil
	rig = nil
	camera.FieldOfView = fov0
	player:SetAttribute("SceneCam", nil)
end
exit.Activated:Connect(close)
root:GetPropertyChangedSignal("Visible"):Connect(function() if not root.Visible then close() end end) -- открыли другое окно
player.CharacterAdded:Connect(close)
player:GetAttributeChangedSignal("InLobby"):Connect(function() if player:GetAttribute("InLobby") ~= true then close() end end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensUI") == "Shop" then open((prompt:GetAttribute("Tab") :: string?) or "SLEDS") end
end)

local function smooth(t: number): number t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local acc = 0
RunService:BindToRenderStep("ShopScene", Enum.RenderPriority.Camera.Value + 3, function(dt)
	if player:GetAttribute("SceneCam") ~= "shop" then return end
	acc += dt
	if acc > 0.2 then acc = 0; clearView() end
	-- себя прячем каждый кадр: надели вещь роли — камера Roblox заново показывает всё тело
	if player.Character then hideTree(player.Character) end
	local now = os.clock()
	local k = 1 - math.exp(-dt * 7)
	hop = math.max(0, hop - dt * 2.2)
	local bump = math.sin(hop * math.pi) * (if kind == "ROLES" then 0.5 else 0.9)
	-- двойник, пока его не крутят, покачивается
	if kind == "ROLES" and now - dragged > 4 then
		local it = items[index]
		if dragged > 0 and it then dragged = -10; view(it) end
		local d = (yawTo + math.sin(now * 0.7) * 0.22 - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += d * k
	end

	if kind == "ROLES" then
		local r = rig
		if r then
			if spin > 0 then
				spin = math.max(0, spin - dt / 0.42)
				if spin < 0.5 and swapTo then wear(r, swapTo); swapTo = nil end
			end
			local e = 1 - spin
			r.root.CFrame = where * CFrame.new(0, r.lift + bump + math.sin(spin * math.pi) * 0.5, 0) * CFrame.Angles(0, yaw + smooth(e) * 2 * math.pi, 0)
		end
	elseif onStage then
		drop = math.max(0, drop - dt / 0.3)
		onStage:PivotTo(where * CFrame.new(0, 1.6 + bump + drop * drop * 2.2, 0) * SLED_AT)
	end

	local eye, look
	if kind == "ROLES" then
		eye = where * Vector3.new(0, 3.9, -11.5); look = where * Vector3.new(0, 2.2, 0)
	else
		eye = where * Vector3.new(0, 13, -29); look = where * Vector3.new(0, 1.2, 0) -- под навесом, взгляд вниз на сани
	end
	local go = smooth((now - since) / 0.8)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = from:Lerp(CFrame.lookAt(eye, look), go)
	camera.FieldOfView = fov0 + (50 - fov0) * go
	camera.Focus = where
end)
