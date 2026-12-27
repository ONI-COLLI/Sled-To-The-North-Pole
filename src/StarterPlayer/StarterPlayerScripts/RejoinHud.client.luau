--!strict
-- Плашки в лобби. Сверху: вылетел из забега — «вернуться к группе» (RejoinService), своя поездка ждёт в лагере —
-- «продолжить» (TripService, атрибут игрока TripM); она одна, сначала группа. Справа сбоку: хозяин продолжил поездку,
-- в которой ты ехал, — «присоединиться» (RejoinService)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Iris = require(ReplicatedStorage.Shared.Iris)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui"); gui.Name = "RejoinHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 6
Ui.autoScale(gui)
local LEFT = Enum.TextXAlignment.Left
local function card(width: number, pos: UDim2, anchor: Vector2, yes: string, no: string)
	local box = Ui.pill(gui, UDim2.fromOffset(width, 104), pos, anchor)
	box.Visible = false
	local head = Ui.label(box, "", 20, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd })
	local info = Ui.label(box, "", 15, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 32), TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Ui.Colors.Grey })
	local a = Ui.button(box, yes, Ui.Colors.Green, { Size = UDim2.fromOffset(width - 144, 38), Position = UDim2.fromOffset(12, 58), TextSize = 17 })
	local b = Ui.button(box, no, nil, { Size = UDim2.fromOffset(110, 38), Position = UDim2.fromOffset(width - 122, 58), TextSize = 17 })
	-- на компьютере курсор спрятан (ViewCamera): без подсказки по кнопкам не попасть
	local hint = Ui.label(box, "Press Alt, then click", 14, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.new(0, 12, 1, 4), TextXAlignment = LEFT })
	Ui.ink(hint)
	local input = game:GetService("UserInputService")
	local function tip() hint.Visible = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and not Ui.isMenuOpen() end
	player:GetAttributeChangedSignal("MenuOpen"):Connect(tip)
	input:GetPropertyChangedSignal("PreferredInput"):Connect(tip)
	tip()
	return box, head, info, a, b
end
local box, head, info, go, no = card(380, UDim2.new(0.5, 0, 0, 84), Vector2.new(0.5, 0), "Continue", "Later")
local side, sideHead, sideInfo, joinIt, notNow = card(300, UDim2.new(1, -18, 0.5, 0), Vector2.new(1, 0.5), "Join", "Later")
gui.Parent = player:WaitForChild("PlayerGui")

local rejoin: RemoteEvent?, trip: RemoteEvent? = nil, nil
type Offer = { join: boolean, meters: number, people: number, name: string }
local offer: Offer? = nil -- забег, в который можно вернуться или приехать
local later = false -- поездку отложили: до следующего захода в лобби не напоминаем
local sent, joining = false, false -- joining: нажали «присоединиться», а не верхнюю плашку

local function riders(n: number): string return if n == 1 then "1 player in the sled" else n .. " players in the sled" end
local function show()
	local lobby = player:GetAttribute("InLobby") == true and player:GetAttribute("LoaderDone") == true
	local pad = player:GetAttribute("PartyPad") ~= nil
	local meters = player:GetAttribute("TripM") :: number?
	local back = if offer and not offer.join then offer else nil
	local call = if offer and offer.join then offer else nil
	if back then
		head.Text = "Your run is waiting"
		info.Text = ("%.1f km  ·  %s"):format(back.meters / 1000, riders(back.people))
		go.Text, no.Text = "Return", "Leave it"
	elseif meters then
		local falls = (player:GetAttribute("TripFalls") :: number?) or 0
		local left = Config.Trip.Returns - falls
		local crew = player:GetAttribute("TripCrew") :: string?
		head.Text = "Your trip is waiting"
		info.Text = ("%.1f km"):format(meters / 1000) .. (if falls == 0 then (if crew then "  ·  with " .. crew else "")
			elseif left > 0 then ("  ·  you left on the road, %d return left"):format(left) else "  ·  don't leave on the road again")
		go.Text, no.Text = "Continue", "Later"
	end
	if call then
		sideHead.Text = call.name
		sideInfo.Text = ("continues your trip  ·  %.1f km"):format(call.meters / 1000)
	end
	joinIt.Text = if sent and joining then "Leaving..." else "Join"
	if sent and not joining then go.Text = "Leaving..." end
	-- на площадке есть панель группы: «продолжить» есть и в ней. Справа место занято ею — «присоединиться» слева. В магазине не мешаем
	local shop = player:GetAttribute("SceneCam") == "shop"
	box.Visible = lobby and not pad and not shop and (back ~= nil or (meters ~= nil and not later))
	side.Visible = lobby and call ~= nil and not shop
	side.AnchorPoint = Vector2.new(if pad then 0 else 1, 0.5)
	side.Position = if pad then UDim2.new(0, 18, 0.5, 0) else UDim2.new(1, -18, 0.5, 0)
end
-- уезжаем без площадки: экран темнеет так же, как на спуске (LobbyScene)
local dark = false
local attempt = 0
local via: RemoteEvent? = nil -- по какой карточке уезжаем
local function free()
	sent = false; via = nil
	player:SetAttribute("Leaving", nil)
	if dark then dark = false; if player:GetAttribute("InLobby") == true then Iris.open(0.6) end end
end
for _, name in { "SceneCam", "PartyPad", "TripM", "TripFalls", "TripCrew", "LoaderDone" } do player:GetAttributeChangedSignal(name):Connect(show) end
player:GetAttributeChangedSignal("InLobby"):Connect(function() later = false; free(); show() end)

local function leave(r: RemoteEvent?)
	if sent or not r then return end
	sent = true; joining = offer ~= nil and offer.join and r == rejoin; show()
	via = r
	attempt += 1
	local me = attempt
	player:SetAttribute("Leaving", true)
	r:FireServer("go")
	dark = true
	Iris.say("Off to the North Pole", if joining then "Joining " .. (if offer then offer.name else "your friend") else "Back on the road")
	Iris.carry()
	Iris.close(1.4)
	task.delay(40, function() if sent and attempt == me then free(); show() end end)
end
local function refuse()
	offer = nil
	if rejoin then rejoin:FireServer("no") end
	show()
end
go.Activated:Connect(function() leave(if offer and not offer.join then rejoin else trip) end)
no.Activated:Connect(function()
	if sent then return end
	if offer and not offer.join then refuse() else later = true; show() end
end)
joinIt.Activated:Connect(function() if offer and offer.join then leave(rejoin) end end)
notNow.Activated:Connect(function() if not sent and offer and offer.join then refuse() end end)
task.spawn(function()
	local r = Remotes:WaitForChild("Rejoin", 60) :: RemoteEvent?
	if not r then return end
	rejoin = r
	r.OnClientEvent:Connect(function(what: string, meters: number?, people: number?, name: string?)
		if what == "return" or what == "join" then
			offer = { join = what == "join", meters = meters or 0, people = people or 0, name = name or "A friend" }
		else
			-- пропало чужое приглашение, а уезжаем в свою поездку: экран не трогаем
			if not (what == "gone" and sent and via ~= rejoin) then free() end
			if what == "gone" then offer = nil end
		end
		show()
	end)
end)
task.spawn(function()
	local r = Remotes:WaitForChild("Trip", 60) :: RemoteEvent?
	if not r then return end
	trip = r
	r.OnClientEvent:Connect(function() free(); show() end) -- уехать не вышло
	show()
end)
