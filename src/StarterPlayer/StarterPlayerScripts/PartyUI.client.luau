--!strict
-- Площадка группы в лобби: панель справа (сцену рисует LobbyScene). У хозяина — сколько мест, кого пускать и GO,
-- у остальных — кто в санях; у всех — выйти. Пошёл отсчёт — остаётся плашка сверху, у хозяина с отменой.
-- Состояние — атрибуты зоны (их ставит PartyService), действия — RemoteEvent PartyAction.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(ReplicatedStorage.Shared:WaitForChild("Ui"))
local C = Ui.Colors
local player = Players.LocalPlayer
local LEFT = Enum.TextXAlignment.Left
local WIDE = 312

local gui = Instance.new("ScreenGui"); gui.Name = "PartyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 5
Ui.autoScale(gui)

local function remote(): RemoteEvent? return ReplicatedStorage.Remotes:FindFirstChild("PartyAction") :: RemoteEvent? end
local function send(what: string, value: any?)
	local r = remote()
	if r then r:FireServer(what, value) end
end

-- плашка отсчёта
local pill = Ui.pill(gui, UDim2.fromOffset(280, 34), UDim2.new(0.5, 0, 0, 12), Vector2.new(0.5, 0)); pill.Visible = false
local pillText = Ui.label(pill, "", 17, {})

local dock = Ui.pill(gui, UDim2.fromOffset(WIDE, 100), UDim2.new(1, -22, 0.5, 0), Vector2.new(1, 0.5)); dock.Name = "Dock"; dock.Visible = false
dock.BackgroundTransparency = 0.22
dock:SetAttribute("NoSkin", true)
do
	local c = dock:FindFirstChildOfClass("UICorner")
	if c then c.CornerRadius = UDim.new(0, 12) end
end
-- своя подсветка вместо Ui.button: там цвет запоминается при создании, а здесь он меняется
local function button(parent: Instance, text: string, w: number, h: number, size: number, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w, h); b.BackgroundColor3 = C.Row; b.BorderSizePixel = 0; b.Font = Ui.Font; b.TextSize = size; b.TextColor3 = C.White; b.Text = text
	b.TextTruncate = Enum.TextTruncate.AtEnd
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = b
	b.Parent = parent
	b.Activated:Connect(fn)
	return b
end
local cancel = button(gui, "Cancel", 110, 34, 16, function() end)
cancel.AnchorPoint = Vector2.new(0.5, 0); cancel.Position = UDim2.new(0.5, 0, 0, 52); cancel.BackgroundColor3 = C.Red; cancel.Visible = false

local PAD = 16
local INNER = WIDE - PAD * 2
local title = Ui.label(dock, "", 21, { TextXAlignment = LEFT, Size = UDim2.fromOffset(INNER, 26), TextTruncate = Enum.TextTruncate.AtEnd })
local function caption(text: string): TextLabel
	return Ui.label(dock, text, 14, { TextXAlignment = LEFT, TextColor3 = C.Grey, Size = UDim2.fromOffset(INNER, 18) })
end
local sizeCap = caption("How many players")
local LIMIT = if table.find(Config.Party.Admins, player.UserId) then Config.Party.AdminMax else Config.Party.Max
local sizes: {TextButton} = {}
local CELL = (INNER - (LIMIT - 1) * 6) / LIMIT
for i = 1, LIMIT do sizes[i] = button(dock, tostring(i), CELL, 38, 17, function() send("max", i) end) end
local modeCap = caption("Who can join")
local modes: {[string]: TextButton} = {}
local MODES = { {"Open", "Everyone"}, {"Friends", "Friends"}, {"Closed", "Nobody"} }
for _, m in MODES do modes[m[1]] = button(dock, m[2], (INNER - 12) / 3, 38, 15, function() send("mode", m[1]) end) end
local names = Ui.label(dock, "", 17, { TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextTruncate = Enum.TextTruncate.AtEnd })
local note = Ui.label(dock, "", 14, { TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.Grey, TextWrapped = true })
-- у хозяина есть поездка в лагере: сначала — продолжить её, едет вся группа
local keepOn = button(dock, "", INNER, 48, 20, function() send("trip") end); keepOn.BackgroundColor3 = C.Green
local go = button(dock, "GO!", INNER, 48, 24, function() send("go") end)
local out = button(dock, "Leave", INNER, 34, 16, function() send("leave") end)

local zone: BasePart? = nil
local function mine(): boolean return zone ~= nil and zone:GetAttribute("Owner") == player.UserId end
-- хозяин отменяет отъезд, пассажир выходит
cancel.Activated:Connect(function() send(if mine() then "cancel" else "leave") end)

local function refresh()
	local z = zone
	local busy = z ~= nil and z:GetAttribute("Busy") == true
	local goAt = z and z:GetAttribute("GoAt") :: number?
	dock.Visible = z ~= nil and not busy and not goAt
	pill.Visible = z ~= nil and (busy or goAt ~= nil)
	cancel.Visible = z ~= nil and goAt ~= nil
	cancel.Text = if mine() then "Cancel" else "Leave"
	if not z then return end
	if goAt then
		local left = math.max(1, math.ceil(goAt - workspace:GetServerTimeNow()))
		local m = z:GetAttribute("TripM") :: number?
		pillText.Text = ("Leaving in %d"):format(left) .. (if m then ("  ·  from %.1f km"):format(m / 1000) else "")
	elseif busy then
		pillText.Text = "Off to the North Pole!"
	end
	if not dock.Visible then return end

	local own = mine()
	local count, max = (z:GetAttribute("Count") :: number?) or 0, (z:GetAttribute("Max") :: number?) or Config.Party.Max
	local list = string.split((z:GetAttribute("Names") :: string?) or "", "\n")
	-- больше четырёх имён не влезает столбиком: по два в строке
	if #list > 4 then
		local rows = {}
		for i = 1, #list, 2 do table.insert(rows, list[i] .. (if list[i + 1] then "  ·  " .. list[i + 1] else "")) end
		list = rows
	end
	local y = PAD - 2
	local function put(g: GuiObject, h: number, gap: number, x: number?)
		g.Visible = true
		g.Position = UDim2.fromOffset(PAD + (x or 0), y)
		if gap >= 0 then y += h + gap end
	end
	title.Text = (if own then "Your sled" else ((z:GetAttribute("OwnerName") :: string?) or "Group") .. "'s sled") .. ("  %d / %d"):format(count, max)
	put(title, 26, 6)
	names.Text = table.concat(list, "\n")
	names.Size = UDim2.fromOffset(INNER, #list * 21)
	put(names, #list * 21, 12)
	for _, g in { sizeCap, modeCap, keepOn, go, note } :: {GuiObject} do g.Visible = false end
	for _, b in sizes do b.Visible = false end
	for _, b in modes do b.Visible = false end
	if own then
		put(sizeCap, 18, 4)
		for i, b in sizes do
			b.BackgroundColor3 = if i == max then C.Orange elseif i < count then C.Row else C.Blue
			put(b, 38, -1, (i - 1) * (CELL + 6))
		end
		y += 48
		put(modeCap, 18, 4)
		for i, m in MODES do
			local b = modes[m[1]]
			b.BackgroundColor3 = if m[1] == z:GetAttribute("Mode") then C.Orange else C.Blue
			put(b, 38, -1, (i - 1) * ((INNER - 12) / 3 + 6))
		end
		y += 52
		local meters = player:GetAttribute("TripM") :: number?
		if meters then
			local sure = ((player:GetAttribute("AskNewRun") :: number?) or 0) > workspace:GetServerTimeNow()
			keepOn.Text = ("Continue  %.1f km"):format(meters / 1000)
			put(keepOn, 48, 8)
			go.Text = if sure then "Yes, new run" else "New run"; go.TextSize = 17; go.Size = UDim2.fromOffset(INNER, 38)
			go.BackgroundColor3 = if sure then C.Red else C.Blue
			put(go, 38, 6)
			note.Text = if sure then "Sure? Your saved trip will be gone. Press again" else "A new run replaces your saved trip at its first camp"
			note.TextColor3 = if sure then C.White else C.Grey
			note.Size = UDim2.fromOffset(INNER, 34)
			put(note, 34, 8)
		else
			go.Text = "GO!"; go.TextSize = 24; go.Size = UDim2.fromOffset(INNER, 48); go.BackgroundColor3 = C.Green
			put(go, 48, 8)
		end
	else
		note.Text = ("Waiting for %s to start"):format(tostring(z:GetAttribute("OwnerName") or "the owner"))
		note.TextColor3 = C.Grey; note.Size = UDim2.fromOffset(INNER, 34)
		put(note, 34, 6)
	end
	put(out, 34, PAD)
	dock.Size = UDim2.fromOffset(WIDE, y)
end

local conn: RBXScriptConnection? = nil
local function onPad()
	local index = player:GetAttribute("PartyPad")
	if conn then conn:Disconnect(); conn = nil end
	zone = nil
	if index then
		for _, z in CollectionService:GetTagged("PartyPad") do
			if z:IsA("BasePart") and z:GetAttribute("Index") == index then zone = z end
		end
	end
	if zone then conn = zone.AttributeChanged:Connect(refresh) end
	refresh()
end
player:GetAttributeChangedSignal("PartyPad"):Connect(onPad)
player:GetAttributeChangedSignal("TripM"):Connect(refresh)
player:GetAttributeChangedSignal("AskNewRun"):Connect(function()
	refresh()
	task.delay(6.2, refresh)
end)

-- отсчёт на плашке
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	if zone and zone:GetAttribute("GoAt") then refresh() end
end)

gui.Parent = player:WaitForChild("PlayerGui")
onPad()
