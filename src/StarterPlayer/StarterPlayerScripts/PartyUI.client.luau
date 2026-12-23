--!strict
-- Площадка группы в лобби: окно хозяина (сколько мест, кого пускать, GO) и плашка для остальных.
-- Состояние — атрибуты зоны (их ставит PartyService), действия — RemoteEvent PartyAction.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(ReplicatedStorage.Shared:WaitForChild("Ui"))
local C = Ui.Colors
local player = Players.LocalPlayer
local OFF = Color3.fromRGB(96, 110, 125)

local gui = Instance.new("ScreenGui"); gui.Name = "PartyUI"; gui.ResetOnSpawn = false; gui.DisplayOrder = 5
Ui.autoScale(gui)

-- плашка сверху: что с группой, пока окно закрыто
local pill = Ui.pill(gui, UDim2.fromOffset(460, 46), UDim2.new(0.5, 0, 0, 16), Vector2.new(0.5, 0))
pill.Visible = false
local pillText = Ui.label(pill, "", 20, {})

local win = Ui.window(gui, "YOUR GROUP", { Name = "Party", Width = 460, Height = 452 })
local function caption(text: string, y: number)
	Ui.label(win, text, 18, { Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, y), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Grey })
end

local function remote(): RemoteEvent? return ReplicatedStorage.Remotes:FindFirstChild("PartyAction") :: RemoteEvent? end
local function send(what: string, value: any?)
	local r = remote()
	if r then r:FireServer(what, value) end
end
-- своя подсветка вместо Ui.button: там цвет запоминается при создании, а здесь он меняется
local function button(text: string, size: UDim2, pos: UDim2, fn: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = size; b.Position = pos; b.BackgroundColor3 = OFF; b.BorderSizePixel = 0; b.Font = Ui.Font; b.TextSize = 20; b.TextColor3 = C.White; b.Text = text
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = b
	b.Parent = win
	b.Activated:Connect(fn)
	return b
end

caption("How many players", 60)
local sizes: {TextButton} = {}
local LIMIT = if table.find(Config.Party.Admins, player.UserId) then Config.Party.AdminMax else Config.Party.Max
local GAP = if LIMIT > 4 then 8 else 12
local CELL = (420 - (LIMIT - 1) * GAP) / LIMIT
for i = 1, LIMIT do
	sizes[i] = button(tostring(i), UDim2.fromOffset(CELL, 48), UDim2.fromOffset(20 + (i - 1) * (CELL + GAP), 88), function() send("max", i) end)
end
caption("Who can join", 146)
local modes: {[string]: TextButton} = {}
for i, m in { {"Open", "Everyone"}, {"Friends", "Friends"}, {"Closed", "Nobody"} } do
	modes[m[1]] = button(m[2], UDim2.fromOffset(132, 48), UDim2.fromOffset(20 + (i - 1) * 144, 174), function() send("mode", m[1]) end)
end
caption("In the group", 232)
local names = Ui.label(win, "", 20, { Size = UDim2.new(1, -40, 0, 100), Position = UDim2.fromOffset(20, 258), TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top })
local zone: BasePart? = nil
local go = button("GO!", UDim2.new(1, -40, 0, 60), UDim2.new(0, 20, 1, -78), function()
	send(if zone and zone:GetAttribute("GoAt") then "cancel" else "go")
end)
go.TextSize = 28

local function mine(): boolean return zone ~= nil and zone:GetAttribute("Owner") == player.UserId end

local function refresh()
	local z = zone
	if not z then win.Visible = false; pill.Visible = false return end
	local count, max = (z:GetAttribute("Count") :: number?) or 0, (z:GetAttribute("Max") :: number?) or Config.Party.Max
	local mode, busy = z:GetAttribute("Mode"), z:GetAttribute("Busy") == true
	local goAt = z:GetAttribute("GoAt") :: number?
	local left = if goAt then math.max(0, math.ceil(goAt - workspace:GetServerTimeNow())) else 0
	for i, b in sizes do b.BackgroundColor3 = if i == max then C.Orange elseif i < count then Color3.fromRGB(60, 68, 78) else C.Blue end
	for id, b in modes do b.BackgroundColor3 = if id == mode then C.Orange else C.Blue end
	local list = string.split((z:GetAttribute("Names") :: string?) or "", "\n")
	-- больше четырёх имён не влезает столбиком: по два в строке
	if #list > 4 then
		local rows = {}
		for i = 1, #list, 2 do table.insert(rows, list[i] .. (if list[i + 1] then "  ·  " .. list[i + 1] else "")) end
		list = rows
	end
	names.Text = table.concat(list, "\n")
	go.BackgroundColor3 = if busy then OFF elseif goAt then C.Red else C.Green
	go.Text = if busy then "Leaving..." elseif goAt then ("Cancel (%d)"):format(left) else ("GO!  %d / %d"):format(count, max)
	if not mine() then win.Visible = false end
	pill.Visible = not win.Visible
	pillText.Text = if busy then "Off to the North Pole!"
		elseif goAt then ("Leaving in %d"):format(left)
		elseif mine() then ("Your group: %d / %d"):format(count, max)
		else ("%d / %d  ·  waiting for %s to start"):format(count, max, tostring(z:GetAttribute("OwnerName") or "the owner"))
end

-- подсказка «настройки группы» видна только хозяину
local function setPrompt(z: BasePart?, on: boolean)
	local spot = z and z.Parent and z.Parent:FindFirstChild("SettingsSpot")
	local pr = spot and spot:FindFirstChildOfClass("ProximityPrompt")
	if pr then pr.Enabled = on end
end

local conn: RBXScriptConnection? = nil
local wasMine = false
local function update()
	refresh()
	local m = mine()
	setPrompt(zone, m)
	-- окно открывается само, когда игрок стал хозяином
	if m and not wasMine then Ui.openWindow(gui, win); refresh() end
	wasMine = m
end
local function onPad()
	local index = player:GetAttribute("PartyPad")
	setPrompt(zone, false)
	if conn then conn:Disconnect(); conn = nil end
	zone = nil
	wasMine = false
	if index then
		for _, z in CollectionService:GetTagged("PartyPad") do
			if z:IsA("BasePart") and z:GetAttribute("Index") == index then zone = z end
		end
	end
	if zone then conn = zone.AttributeChanged:Connect(update) end
	update()
end
player:GetAttributeChangedSignal("PartyPad"):Connect(onPad)
win:GetPropertyChangedSignal("Visible"):Connect(function() if zone then pill.Visible = not win.Visible end end)
ProximityPromptService.PromptTriggered:Connect(function(pr)
	if pr:GetAttribute("OpensUI") == "Party" and mine() then Ui.openWindow(gui, win); refresh() end
end)

-- отсчёт на кнопке и плашке
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	if zone and zone:GetAttribute("GoAt") then refresh() end
end)

gui.Parent = player:WaitForChild("PlayerGui")
onPad()
