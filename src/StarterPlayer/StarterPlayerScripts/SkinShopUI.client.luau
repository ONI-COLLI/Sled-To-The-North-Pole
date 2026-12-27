--!strict
-- Окно магазина в лобби: скины саней, роли саней, украшения, роли игрока. Прилавок открывает свою вкладку (атрибут Tab подсказки).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestSkin = Remotes:WaitForChild("RequestSkin") :: RemoteFunction
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(16, 20, 28)
local CARD = Color3.fromRGB(40, 48, 62)
local PICK = Color3.fromRGB(232, 150, 40) -- выбрано или по карману
local WHITE = Color3.new(1, 1, 1)
local GREY = Color3.fromRGB(176, 190, 197)
local GREEN = Color3.fromRGB(64, 158, 96)
local BLUE = Color3.fromRGB(70, 88, 118)
local LOCKED = Color3.fromRGB(52, 60, 74)

local function corner(p: Instance, r: number) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(r, 0); c.Parent = p end
local function make(class: string, parent: Instance, props: {[string]: any}): any
	local i = Instance.new(class)
	for k, v in props do (i :: any)[k] = v end
	i.Parent = parent
	return i
end

local Ui = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui"))
local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {Name = "SkinShop", ResetOnSpawn = false, DisplayOrder = 3})
local scale = make("UIScale", gui, {})
local win = make("Frame", gui, {Size = UDim2.fromOffset(640, 470), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = DARK, BackgroundTransparency = 0.05, BorderSizePixel = 0, Visible = false})
corner(win, 0.05)
win:SetAttribute("Menu", true)
make("TextLabel", win, {Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Font = FONT, TextSize = 28, TextColor3 = WHITE, Text = "SHOP"})
local balance = make("TextLabel", win, {Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 40), BackgroundTransparency = 1, Font = FONT, TextSize = 16, TextColor3 = GREY, Text = ""})
local close = make("TextButton", win, {Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -54, 0, 6), BackgroundColor3 = Color3.fromRGB(198, 40, 40),
	Font = FONT, TextSize = 20, TextColor3 = WHITE, Text = "X"})
corner(close, 1)
close.Activated:Connect(function() win.Visible = false end)

-- вкладки
local tabs: {[string]: TextButton} = {}
local pages: {[string]: ScrollingFrame} = {}
local function selectTab(name: string)
	for n, b in tabs do
		b.BackgroundColor3 = if n == name then PICK else CARD
		pages[n].Visible = n == name
	end
end
for i, name in {"SLEDS", "SLED ROLES", "GARAGE", "ROLES"} do
	local b = make("TextButton", win, {Size = UDim2.fromOffset(148, 44), Position = UDim2.fromOffset(12 + (i - 1) * 156, 68), BackgroundColor3 = CARD,
		Font = FONT, TextSize = 20, TextColor3 = WHITE, Text = name})
	corner(b, 0.3)
	tabs[name] = b
	b.Activated:Connect(function() selectTab(name) end)
end

local list = make("ScrollingFrame", win, {Size = UDim2.new(1, -24, 1, -132), Position = UDim2.fromOffset(12, 122), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y})
make("UIGridLayout", list, {CellSize = UDim2.fromOffset(142, 158), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder})

pages.SLEDS = list
local function rowPage(name: string): ScrollingFrame
	local f = make("ScrollingFrame", win, {Size = UDim2.new(1, -24, 1, -132), Position = UDim2.fromOffset(12, 122), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false})
	make("UIListLayout", f, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
	pages[name] = f
	return f
end

local buttons: {[string]: TextButton} = {}
local refresh: () -> ()

local function hasId(attr: string, id: string): boolean
	return string.find("," .. ((player:GetAttribute(attr) :: string?) or "") .. ",", "," .. id .. ",", 1, true) ~= nil
end
local function flash(b: TextButton, msg: string)
	b.TextSize = 13; Ui.setText(b, msg)
	task.delay(1.6, function() b.TextSize = 18; refresh() end)
end

-- гараж: украшения саней по слотам, превью модели в ViewportFrame
local garage = make("Frame", win, {Size = UDim2.new(1, -24, 1, -132), Position = UDim2.fromOffset(12, 122), BackgroundTransparency = 1, Visible = false})
pages.GARAGE = garage :: any
local slotBar = make("Frame", garage, {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1})
make("UIListLayout", slotBar, {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder})
local decorList = make("ScrollingFrame", garage, {Size = UDim2.new(1, 0, 1, -42), Position = UDim2.fromOffset(0, 42), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y})
make("UIGridLayout", decorList, {CellSize = UDim2.fromOffset(142, 150), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder})
local decorButtons: {[string]: TextButton} = {}
local decorCards: {[string]: Frame} = {}
local slotButtons: {[string]: TextButton} = {}
local builtView: {[string]: boolean} = {}
local currentSlot = "Paint"
local decorStore = ReplicatedStorage:WaitForChild("SledDecor", 10)

local function fillView(vp: ViewportFrame, id: string)
	local src = decorStore and decorStore:FindFirstChild(id)
	if not src or not src:IsA("Model") then return end
	local m = src:Clone()
	m:PivotTo(CFrame.identity)
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local cam = Instance.new("Camera"); cam.FieldOfView = 30; cam.Parent = vp
	-- вписать по ширине окна (126x72): длинные вещи смотрим сбоку
	local span = math.max(size.X, size.Z, size.Y * 1.75)
	local dir = if size.Z > size.X * 1.5 then Vector3.new(-1, 0.55, -0.4) else Vector3.new(-0.7, 0.45, -1)
	cam.CFrame = CFrame.lookAt(cf.Position + dir.Unit * (span / 2 / 0.469 * 1.1 + math.min(size.X, size.Z) / 2), cf.Position)
	vp.CurrentCamera = cam
end

-- снятое с продажи (полозья) видно только тем, у кого оно уже есть
local NOT_SOLD = Config.Decor.NotSold :: {[string]: boolean}
local function hidden(slot: string, id: string): boolean
	return NOT_SOLD[slot] == true and not hasId("OwnedDecor", id)
end
local function showSlot(slot: string)
	currentSlot = slot
	for id, c in decorCards do
		local on = c:GetAttribute("Slot") == slot and not hidden(slot, id)
		c.Visible = on
		if on and not builtView[id] then
			builtView[id] = true
			local vp = c:FindFirstChild("View")
			if vp then fillView(vp :: ViewportFrame, id) end
		end
	end
	for sid, b in slotButtons do b.BackgroundColor3 = if sid == slot then PICK else CARD end
end

for i, sl in Config.Decor.Slots do
	local b = make("TextButton", slotBar, {Size = UDim2.fromOffset(80, 34), BackgroundColor3 = CARD, Font = FONT, TextSize = 16, TextColor3 = WHITE, Text = sl.Title, LayoutOrder = i})
	corner(b, 0.3)
	slotButtons[sl.Id] = b
	b.Activated:Connect(function() showSlot(sl.Id) end)
end
for i, it in Config.Decor.Items do
	local card = make("Frame", decorList, {BackgroundColor3 = CARD, BorderSizePixel = 0, LayoutOrder = i, Visible = false})
	card:SetAttribute("Slot", it.Slot)
	corner(card, 0.1)
	decorCards[it.Id] = card
	if it.Slot == "Paint" then
		local pic = make("Frame", card, {Size = UDim2.fromOffset(110, 56), Position = UDim2.fromOffset(16, 12), BackgroundTransparency = 1})
		local body = make("Frame", pic, {Size = UDim2.fromOffset(96, 34), Position = UDim2.fromOffset(7, 4), BackgroundColor3 = it.Body, BorderSizePixel = 0}); corner(body, 0.25)
		make("Frame", body, {Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = it.Trim, BorderSizePixel = 0})
		local run = make("Frame", pic, {Size = UDim2.fromOffset(110, 8), Position = UDim2.fromOffset(0, 44), BackgroundColor3 = it.Trim, BorderSizePixel = 0}); corner(run, 1)
	else
		make("ViewportFrame", card, {Name = "View", Size = UDim2.fromOffset(126, 72), Position = UDim2.fromOffset(8, 4), BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(170, 170, 180), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -0.5)})
	end
	make("TextLabel", card, {Size = UDim2.new(1, -8, 0, 22), Position = UDim2.fromOffset(4, 76), BackgroundTransparency = 1, Font = FONT, TextSize = 16,
		TextColor3 = WHITE, Text = it.Title, TextTruncate = Enum.TextTruncate.AtEnd})
	local b = make("TextButton", card, {Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 1, -48), Font = FONT, TextSize = 18, TextColor3 = WHITE,
		BackgroundColor3 = LOCKED, Text = ""})
	corner(b, 0.25)
	decorButtons[it.Id] = b
	b.Activated:Connect(function()
		local ok, msg = RequestSkin:InvokeServer(if hasId("OwnedDecor", it.Id) then "equipDecor" else "buyDecor", it.Id)
		if not ok then flash(b, msg) end
	end)
end

-- роли игрока и саней: одинаковые строки «значок, название, бонус, что даёт на старте, кнопка»
type RoleSet = { list: {any}, page: string, owned: string, equipped: string, default: string, buy: string, equip: string, buttons: {[string]: TextButton} }
local ROLESETS: {RoleSet} = {
	{ list = Config.Classes, page = "ROLES", owned = "OwnedClasses", equipped = "Class", default = Config.DefaultClass, buy = "buyClass", equip = "equipClass", buttons = {} },
	{ list = Config.SledRoles, page = "SLED ROLES", owned = "OwnedSledRoles", equipped = "SledRole", default = Config.DefaultSledRole, buy = "buySledRole", equip = "equipSledRole", buttons = {} },
}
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
for _, set in ROLESETS do
	local page = rowPage(set.page)
	for i, role in set.list do
		local row = make("Frame", page, {Size = UDim2.new(1, -12, 0, 90), BackgroundColor3 = CARD, BorderSizePixel = 0, LayoutOrder = i})
		corner(row, 0.15)
		Ui.icon(row, role.Icon, {Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(10, 18)})
		local function line(text: string, y: number, h: number, size: number, color: Color3)
			make("TextLabel", row, {Size = UDim2.new(1, -230, 0, h), Position = UDim2.fromOffset(74, y), BackgroundTransparency = 1, Font = FONT, TextSize = size,
				TextColor3 = color, Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true})
		end
		line(role.Title, 4, 26, 22, WHITE)
		line(select(2, Ui.split(role.Text)), 30, 32, 15, GREY)
		line(kitText(role), 62, 24, 14, Color3.fromRGB(255, 226, 140))
		local b = make("TextButton", row, {Size = UDim2.fromOffset(140, 50), Position = UDim2.new(1, -150, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5),
			Font = FONT, TextSize = 18, TextColor3 = WHITE, BackgroundColor3 = LOCKED, Text = ""})
		corner(b, 0.25)
		set.buttons[role.Id] = b
		b.Activated:Connect(function()
			if player:GetAttribute(set.equipped) == role.Id then return end
			local owned = role.Price == 0 or hasId(set.owned, role.Id)
			local ok, msg = RequestSkin:InvokeServer(if owned then set.equip else set.buy, role.Id)
			if not ok then flash(b, msg) end
		end)
	end
end
for i, skin in Config.Skins do
	local card = make("Frame", list, {BackgroundColor3 = CARD, BorderSizePixel = 0, LayoutOrder = i})
	corner(card, 0.1)
	-- мини-сани из цветов скина
	local pic = make("Frame", card, {Size = UDim2.fromOffset(110, 56), Position = UDim2.fromOffset(16, 10), BackgroundTransparency = 1})
	local body = make("Frame", pic, {Size = UDim2.fromOffset(96, 30), Position = UDim2.fromOffset(7, 4), BackgroundColor3 = skin.Body, BorderSizePixel = 0}); corner(body, 0.25)
	make("Frame", body, {Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = skin.Trim, BorderSizePixel = 0})
	make("Frame", pic, {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(84, 10), BackgroundColor3 = skin.Lamp, BorderSizePixel = 0})
	local runner = make("Frame", pic, {Size = UDim2.fromOffset(110, 8), Position = UDim2.fromOffset(0, 40), BackgroundColor3 = skin.Metal, BorderSizePixel = 0}); corner(runner, 1)
	make("TextLabel", card, {Size = UDim2.new(1, -8, 0, 26), Position = UDim2.fromOffset(4, 70), BackgroundTransparency = 1, Font = FONT, TextSize = 18,
		TextColor3 = WHITE, Text = skin.Title, TextScaled = false, TextTruncate = Enum.TextTruncate.AtEnd})
	local b = make("TextButton", card, {Size = UDim2.new(1, -20, 0, 46), Position = UDim2.new(0, 10, 1, -56), Font = FONT, TextSize = 18, TextColor3 = WHITE,
		BackgroundColor3 = LOCKED, AutoButtonColor = true, Text = ""})
	corner(b, 0.25)
	buttons[skin.Id] = b
	b.Activated:Connect(function()
		local owned = string.find("," .. (player:GetAttribute("OwnedSkins") or "") .. ",", "," .. skin.Id .. ",", 1, true) ~= nil
		if player:GetAttribute("EquippedSkin") == skin.Id then return end
		local ok, msg = RequestSkin:InvokeServer(if owned then "equip" else "buy", skin.Id)
		if not ok then flash(b, msg) end
	end)
end

refresh = function()
	local flakes = (player:GetAttribute("Snowflakes") :: number?) or 0
	Ui.setText(balance, ("You have %d ❄  ·  earn more by riding further"):format(flakes))
	local ownedStr = "," .. ((player:GetAttribute("OwnedSkins") :: string?) or "Classic") .. ","
	local equipped = player:GetAttribute("EquippedSkin") or Config.DefaultSkin
	for _, skin in Config.Skins do
		local b = buttons[skin.Id]
		if equipped == skin.Id then
			Ui.setText(b, "Equipped ✓"); b.BackgroundColor3 = GREEN
		elseif string.find(ownedStr, "," .. skin.Id .. ",", 1, true) or skin.Price == 0 then
			Ui.setText(b, "Equip"); b.BackgroundColor3 = BLUE
		elseif ((player:GetAttribute("Finishes") :: number?) or 0) < ((skin :: any).Poles or 0) then
			Ui.setText(b, ("North Pole %d/%d"):format((player:GetAttribute("Finishes") :: number?) or 0, (skin :: any).Poles)); b.BackgroundColor3 = LOCKED
		else
			Ui.setText(b, ("❄ %d"):format(skin.Price))
			b.BackgroundColor3 = if flakes >= skin.Price then PICK else LOCKED
		end
	end
	local worn = "," .. ((player:GetAttribute("Decor") :: string?) or "") .. ","
	for slot in NOT_SOLD do
		local any = false
		for _, it in Config.Decor.Items do if it.Slot == slot and hasId("OwnedDecor", it.Id) then any = true end end
		slotButtons[slot].Visible = any
	end
	for _, it in Config.Decor.Items do
		local b = decorButtons[it.Id]
		if string.find(worn, "," .. it.Slot .. ":" .. it.Id .. ",", 1, true) then
			Ui.setText(b, "On ✓"); b.BackgroundColor3 = GREEN
		elseif hasId("OwnedDecor", it.Id) then
			Ui.setText(b, "Equip"); b.BackgroundColor3 = BLUE
		else
			Ui.setText(b, ("❄ %d"):format(it.Price))
			b.BackgroundColor3 = if flakes >= it.Price then PICK else LOCKED
		end
	end
	for _, set in ROLESETS do
		local current = player:GetAttribute(set.equipped) or set.default
		for _, role in set.list do
			local b = set.buttons[role.Id]
			if current == role.Id then
				Ui.setText(b, "Selected ✓"); b.BackgroundColor3 = GREEN
			elseif role.Price == 0 or hasId(set.owned, role.Id) then
				Ui.setText(b, "Select"); b.BackgroundColor3 = BLUE
			else
				Ui.setText(b, ("❄ %d"):format(role.Price))
				b.BackgroundColor3 = if flakes >= role.Price then PICK else LOCKED
			end
		end
	end
end
selectTab("SLEDS")
showSlot("Paint")
for _, a in {"Finishes", "Snowflakes", "OwnedSkins", "EquippedSkin", "OwnedClasses", "Class", "OwnedSledRoles", "SledRole", "OwnedDecor", "Decor"} do player:GetAttributeChangedSignal(a):Connect(refresh) end
refresh()

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt:GetAttribute("OpensUI") == "Shop" then
		local tab = prompt:GetAttribute("Tab")
		if type(tab) == "string" and tabs[tab] then selectTab(tab) end
		refresh()
		win.Visible = true
	end
end)

-- закрыть, если отошли от лавки
RunService.Heartbeat:Connect(function()
	local vp = camera.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
	if not win.Visible then return end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = false
	for _, s in CollectionService:GetTagged("SkinShop") do
		if r and s:IsA("BasePart") and (s.Position - r.Position).Magnitude < 22 then near = true end
	end
	if not near then win.Visible = false end
end)
