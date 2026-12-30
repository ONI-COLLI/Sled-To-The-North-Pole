--!strict
-- Площадка группы в лобби: панель справа (сцену рисует LobbyScene). Хозяин сначала выбирает места, кого пускать и режим
-- (Open = false, к нему ещё не сесть), потом сани открыты и до отъезда идёт время (Due): у хозяина GO, чтобы уехать раньше.
-- У остальных — кто в санях; у всех — выйти. Пошёл отсчёт — остаётся плашка сверху; ранний отъезд хозяин может отменить.
-- Состояние — атрибуты зоны (их ставит PartyService), действия — RemoteEvent PartyAction.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(ReplicatedStorage.Shared:WaitForChild("Ui"))
local C = Ui.Colors
local player = Players.LocalPlayer
local LEFT = Enum.TextXAlignment.Left
local WIDE = 236

local gui = Instance.new("ScreenGui"); gui.Name = "PartyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 5
Ui.autoScale(gui, true)

local function remote(): RemoteEvent? return ReplicatedStorage.Remotes:FindFirstChild("PartyAction") :: RemoteEvent? end
local function send(what: string, value: any?)
	local r = remote()
	if r then r:FireServer(what, value) end
end

-- плашка отсчёта
local pill = Ui.pill(gui, UDim2.fromOffset(180, 28), UDim2.new(0.5, 0, 0, 4), Vector2.new(0.5, 0)); pill.Visible = false
local pillText = Ui.label(pill, "", 22, {})

local dock = Ui.pill(gui, UDim2.fromOffset(WIDE, 100), UDim2.new(1, -16, 0.5, 0), Vector2.new(1, 0.5)); dock.Name = "Dock"; dock.Visible = false
-- цвет слова берётся из BackgroundColor3 (Ui.skin)
local function button(parent: Instance, text: string, w: number, h: number, size: number, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w, h); b.BackgroundColor3 = C.Row; b.BorderSizePixel = 0; b.Font = Ui.Font; b.TextSize = size; b.TextColor3 = C.White; b.Text = text
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Parent = parent
	b.Activated:Connect(fn)
	return b
end
local cancel = button(pill, "Cancel", 76, 24, 17, function() end) -- в самой плашке, справа
cancel.AnchorPoint = Vector2.new(1, 0.5); cancel.Position = UDim2.new(1, -4, 0.5, 0); cancel.BackgroundColor3 = C.Red; cancel.Visible = false

local PAD = 10
local INNER = WIDE - PAD * 2
local title = Ui.label(dock, "", 21, { TextXAlignment = LEFT, Size = UDim2.fromOffset(INNER, 24), TextTruncate = Enum.TextTruncate.AtEnd })
local LIMIT = if table.find(Config.Party.Admins, player.UserId) then Config.Party.AdminMax else Config.Party.Max
-- строка «название  ‹ значение ›»
type Step = { row: Frame, value: TextLabel, prev: TextButton, next: TextButton }
local STEP, VALUE = 26, 82
local function stepper(text: string, fn: (dir: number) -> ()): Step
	local row = Instance.new("Frame"); row.BackgroundTransparency = 1; row.Size = UDim2.fromOffset(INNER, 24); row.Parent = dock
	Ui.label(row, text, 17, { TextXAlignment = LEFT })
	local prev = button(row, "‹", STEP, 24, 28, function() fn(-1) end); prev.AnchorPoint = Vector2.new(1, 0); prev.Position = UDim2.new(1, -STEP - VALUE, 0, 0)
	local value = Ui.label(row, "", 17, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -STEP, 0, 0), Size = UDim2.new(0, VALUE, 1, 0) })
	local nextB = button(row, "›", STEP, 24, 28, function() fn(1) end); nextB.AnchorPoint = Vector2.new(1, 0); nextB.Position = UDim2.new(1, 0, 0, 0)
	for _, b in { prev, nextB } do b.BackgroundColor3 = C.Blue; b.Size = UDim2.new(0, STEP, 1, 0) end
	return { row = row, value = value, prev = prev, next = nextB }
end
local MODES = { {"Open", "Everyone"}, {"Friends", "Friends"}, {"Closed", "Nobody"} }
local least, most, modeAt = 1, 1, 1 -- сколько уже в санях, сколько мест, кого пускаем (номер в MODES)
local sizeStep = stepper("Players", function(dir)
	local v = math.clamp(most + dir, math.max(1, least), LIMIT)
	if v ~= most then send("max", v) end
end)
local modeStep = stepper("Join", function(dir) send("mode", MODES[(modeAt - 1 + dir) % #MODES + 1][1]) end)
-- режим забега (Config.Modes). Под строкой — сколько снежинок и чем отличается; это видят и пассажиры
local ORDER = Config.ModeOrder
local level = 2
local levelStep = stepper("Mode", function(dir) send("level", ORDER[(level - 1 + dir) % #ORDER + 1]) end)
local GOLD = Color3.fromRGB(255, 214, 102)
local payText = Ui.label(dock, "", 17, { TextXAlignment = LEFT, TextColor3 = GOLD }); payText.Size = UDim2.fromOffset(INNER, 20)
local levelText = Ui.label(dock, "", 14, { TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(206, 216, 228), TextTruncate = Enum.TextTruncate.AtEnd }); levelText.Size = UDim2.fromOffset(INNER, 16)
local names = Ui.label(dock, "", 16, { TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(206, 216, 228), TextTruncate = Enum.TextTruncate.AtEnd })
local note = Ui.label(dock, "", 14, { TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = C.Grey, TextWrapped = true })
-- у хозяина есть поездка в лагере: сначала — продолжить её, едет вся группа
local keepOn = button(dock, "", INNER, 32, 22, function() send("trip") end); keepOn.BackgroundColor3 = C.Green
keepOn.TextXAlignment = LEFT
local zone: BasePart? = nil
local go = button(dock, "GO!", INNER, 32, 32, function() send(if zone and zone:GetAttribute("Open") == true then "go" else "open") end) -- сначала открывает места, потом отправляет
local out = button(dock, "Leave", INNER, 26, 18, function() send("leave") end)
go.TextXAlignment = LEFT; out.TextXAlignment = LEFT

local function mine(): boolean return zone ~= nil and zone:GetAttribute("Owner") == player.UserId end
-- до конца сбора ещё есть время: отъезд хозяин начал сам, раньше срока (PartyService проверяет так же)
local function early(): boolean
	local z = zone
	local goAt, due = z and z:GetAttribute("GoAt") :: number?, z and z:GetAttribute("Due") :: number?
	return goAt ~= nil and due ~= nil and due - goAt > 2
end
local function left(): number
	local due = zone and zone:GetAttribute("Due") :: number?
	return if due then math.max(0, math.ceil(due - workspace:GetServerTimeNow())) else 0
end
-- хозяин отменяет ранний отъезд, остальные выходят
cancel.Activated:Connect(function() send(if mine() and early() then "cancel" else "leave") end)

local function refresh()
	local z = zone
	local busy = z ~= nil and z:GetAttribute("Busy") == true
	local goAt = z and z:GetAttribute("GoAt") :: number?
	local docked = z ~= nil and not busy and not goAt
	Ui.show(dock, docked)
	Ui.show(pill, z ~= nil and (busy or goAt ~= nil))
	if not z then return end
	cancel.Visible = goAt ~= nil
	cancel.Text = if mine() and early() then "Cancel" else "Leave"
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch -- пальцу нужны кнопки выше
	local id = (z:GetAttribute("RunMode") :: string?) or "Medium"
	local run = (Config.Modes :: any)[id]
	if goAt then
		local sec = math.max(1, math.ceil(goAt - workspace:GetServerTimeNow()))
		local m = z:GetAttribute("TripM") :: number?
		pillText.Text = ("Leaving in %d"):format(sec) .. (if m then ("  ·  %.1f km"):format(m / 1000) else "") .. "  ·  " .. run.Title
		pill.Size = UDim2.fromOffset(if m then 430 else 340, if touch then 40 else 30)
		cancel.Size = UDim2.fromOffset(76, if touch then 32 else 24)
		pillText.Size = UDim2.new(1, -84, 1, 0)
	elseif busy then
		pillText.Text = if run.NoPole then "Off on the endless road!" else "Off to the North Pole!"
		pill.Size = UDim2.fromOffset(300, 30); pillText.Size = UDim2.fromScale(1, 1)
	end
	if not docked then return end

	local own = mine()
	local open = z:GetAttribute("Open") == true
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
	title.Text = if own and not open then ("Choose  ·  %d s"):format(left())
		else (if own then "Your sled" else ((z:GetAttribute("OwnerName") :: string?) or "Group") .. "'s sled") .. ("  %d/%d"):format(count, max)
	put(title, 24, 2)
	names.Text = table.concat(list, "\n")
	names.Size = UDim2.fromOffset(INNER, #list * 19)
	put(names, #list * 19, 10)
	for _, g in { sizeStep.row, modeStep.row, levelStep.row, keepOn, go, note } :: {GuiObject} do g.Visible = false end
	local low = if touch then 36 else 26
	local high = if touch then 40 else 34
	local half = (INNER - 6) / 2
	-- закрытый режим: хозяин ещё не дошёл до полюса. Проверяет сервер (PartyService: locked)
	local shut = own and not open and run.Poles ~= nil and not table.find(Config.Party.Admins, player.UserId) and ((player:GetAttribute("Finishes") :: number?) or 0) < run.Poles
	payText.Text = if shut then "Locked" elseif own and not open then run.Pay else run.Title .. ": " .. run.Pay
	payText.TextColor3 = if shut then C.Grey else GOLD
	levelText.Text = if shut then "Reach the North Pole first" else run.Text
	if own and not open then
		least, most = count, max
		sizeStep.value.Text = tostring(max)
		sizeStep.prev.TextTransparency = if max <= math.max(1, count) then 0.7 else 0
		sizeStep.next.TextTransparency = if max >= LIMIT then 0.7 else 0
		sizeStep.row.Size = UDim2.fromOffset(INNER, low)
		put(sizeStep.row, low, 4)
		for i, m in MODES do if m[1] == z:GetAttribute("Mode") then modeAt = i end end
		modeStep.value.Text = MODES[modeAt][2]
		modeStep.row.Size = UDim2.fromOffset(INNER, low)
		put(modeStep.row, low, 4)
		level = table.find(ORDER, id) or 2
		levelStep.value.Text = run.Title
		levelStep.value.TextTransparency = if shut then 0.5 else 0
		levelStep.row.Size = UDim2.fromOffset(INNER, low)
		put(levelStep.row, low, 2)
		put(payText, 20, 0)
		put(levelText, 16, 10)
		local meters = player:GetAttribute("TripM") :: number?
		if meters then
			local sure = ((player:GetAttribute("AskNewRun") :: number?) or 0) > workspace:GetServerTimeNow()
			keepOn.Text = ("Continue  %.1f km"):format(meters / 1000)
			keepOn.Size = UDim2.fromOffset(INNER, high)
			put(keepOn, high, 6)
			go.Text = if sure then "Yes, new" else "New run"; go.TextSize = 18; go.Size = UDim2.fromOffset(half, low + 2)
			go.BackgroundColor3 = if shut then C.Row elseif sure then C.Red else C.Blue
			put(go, low + 2, -1)
			out.Size = UDim2.fromOffset(half, low + 2)
			put(out, low + 2, 5, half + 6)
			note.Text = if sure then "Your saved trip will be gone. Press again" else ("Saved trip: %s. New run replaces it"):format((Config.Modes :: any)[player:GetAttribute("TripMode") or "Medium"].Title)
			note.TextColor3 = if sure then C.White else C.Grey
			note.Size = UDim2.fromOffset(INNER, 32)
			put(note, 32, PAD - 2)
		else
			-- ждать некого — едет сразу, иначе открывает сани остальным
			local alone = max <= count or modeAt == 3
			go.Text = if alone then "GO!" elseif modeAt == 2 then "Let friends in" else "Let players in"
			go.TextSize = if alone then 32 else 24; go.Size = UDim2.fromOffset(INNER, high); go.BackgroundColor3 = if shut then C.Row else C.Green
			put(go, high, 6)
		end
	else
		put(payText, 20, 0)
		put(levelText, 16, 8)
		local m = z:GetAttribute("TripM") :: number?
		note.Text = if not open then ("%s is choosing the mode"):format(tostring(z:GetAttribute("OwnerName") or "The owner"))
			else ("Leaves by itself in %d s"):format(left()) .. (if m then ("\nContinues from %.1f km"):format(m / 1000) else "")
		note.TextColor3 = C.White; note.Size = UDim2.fromOffset(INNER, 32)
		put(note, 32, 6)
		if own then
			go.Text = "GO!"; go.TextSize = 32; go.Size = UDim2.fromOffset(INNER, high); go.BackgroundColor3 = C.Green
			put(go, high, 6)
		end
	end
	if not (own and not open and player:GetAttribute("TripM")) then
		out.Size = UDim2.fromOffset(INNER, low + 2)
		put(out, low + 2, PAD)
	end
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
player:GetAttributeChangedSignal("Finishes"):Connect(refresh) -- от него зависит, закрыт ли Endless
player:GetAttributeChangedSignal("AskNewRun"):Connect(function()
	refresh()
	task.delay(6.2, refresh)
end)

-- отсчёт на плашке и в панели
local acc, was = 0, -1
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	if not zone then return end
	local now = left()
	if zone:GetAttribute("GoAt") or now ~= was then was = now; refresh() end
end)

gui.Parent = player:WaitForChild("PlayerGui")
onPad()
