--!strict
-- Плашки в лобби, маленькие, стопкой слева внизу (на телефоне — слева посередине: внизу джойстик). Вылетел из забега — «вернуться к группе» (RejoinService), своя поездка ждёт в лагере —
-- «продолжить» (TripService, атрибут игрока TripM); она одна, сначала группа. Над ней: хозяин продолжил поездку,
-- в которой ты ехал, — «присоединиться» (RejoinService)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Controls = require(ReplicatedStorage.Shared.Controls)
local Iris = require(ReplicatedStorage.Shared.Iris)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui"); gui.Name = "RejoinHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 6
Ui.autoScale(gui, true)
local LEFT = Enum.TextXAlignment.Left
local input = game:GetService("UserInputService")
local WIDE = 270
local pile = Instance.new("Frame"); pile.BackgroundTransparency = 1; pile.Size = UDim2.fromOffset(WIDE, 0); pile.AutomaticSize = Enum.AutomaticSize.Y; pile.Parent = gui
do
	local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 12); l.SortOrder = Enum.SortOrder.LayoutOrder; l.Parent = pile
	local function place()
		local touch = input.PreferredInput == Enum.PreferredInput.Touch
		pile.AnchorPoint = Vector2.new(0, if touch then 0.5 else 1)
		pile.Position = if touch then UDim2.new(0, 16, 0.42, 0) else UDim2.new(0, 16, 1, -14)
	end
	place()
	input:GetPropertyChangedSignal("PreferredInput"):Connect(place)
end
local function card(order: number, yes: string, no: string)
	local box = Ui.pill(pile, UDim2.fromOffset(WIDE, 60)); box.LayoutOrder = order
	box.Visible = false
	local head = Ui.label(box, "", 19, { Size = UDim2.new(1, 0, 0, 22), TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd })
	local info = Ui.label(box, "", 14, { Size = UDim2.new(1, 0, 0, 17), Position = UDim2.fromOffset(0, 23), TextXAlignment = LEFT, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Color3.fromRGB(206, 216, 228) })
	local a = Ui.button(box, yes, Ui.Colors.Green, { Size = UDim2.fromOffset(104, 28), TextSize = 22, TextXAlignment = LEFT })
	local b = Ui.button(box, no, Ui.Colors.Row, { Size = UDim2.fromOffset(74, 28), TextSize = 18, TextXAlignment = LEFT })
	-- на компьютере курсор спрятан (ViewCamera): без подсказки по кнопкам не попасть
	local hint = Instance.new("Frame"); hint.BackgroundTransparency = 1; hint.AnchorPoint = Vector2.new(1, 0); hint.Size = UDim2.fromOffset(84, 18); hint.Position = UDim2.new(1, 0, 0, 2); hint.Parent = box
	local cap, w = Controls.cap(hint, "Alt", 0.6)
	cap.Position = UDim2.fromOffset(0, 0)
	Ui.label(hint, "+ click", 14, { Size = UDim2.new(1, -w - 5, 1, 0), Position = UDim2.fromOffset(w + 5, 0), TextXAlignment = LEFT })
	local function tip()
		hint.Visible = input.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and not Ui.isMenuOpen()
		head.Size = UDim2.new(1, if hint.Visible then -92 else 0, 0, 22)
	end
	player:GetAttributeChangedSignal("MenuOpen"):Connect(tip)
	input:GetPropertyChangedSignal("PreferredInput"):Connect(tip)
	tip()
	-- пустая вторая строка места не занимает
	local function fit()
		local y = if info.Text ~= "" then 42 else 25
		local h = a.Size.Y.Offset
		a.Position = UDim2.fromOffset(0, y); b.Position = UDim2.fromOffset(120, y)
		box.Size = UDim2.fromOffset(WIDE, y + h)
	end
	info:GetPropertyChangedSignal("Text"):Connect(fit)
	fit()
	return box, head, info, a, b
end
local side, sideHead, sideInfo, joinIt, notNow = card(1, "Join", "Later")
local box, head, info, go, no = card(2, "Continue", "Later")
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
		head.Text = ("Your run  ·  %.1f km"):format(back.meters / 1000)
		info.Text = riders(back.people)
		go.Text, no.Text = "Return", "Leave it"
	elseif meters then
		local falls = (player:GetAttribute("TripFalls") :: number?) or 0
		local left = Config.Trip.Returns - falls
		local crew = player:GetAttribute("TripCrew") :: string?
		head.Text = ("Your trip  ·  %.1f km"):format(meters / 1000)
		local kind = (Config.Modes :: any)[player:GetAttribute("TripMode") or "Medium"].Title
		info.Text = if falls == 0 then kind .. (if crew then "  ·  with " .. crew else "")
			elseif left > 0 then ("You left on the road, %d return left"):format(left) else "Don't leave on the road again"
		go.Text, no.Text = "Continue", "Later"
	end
	if call then
		sideHead.Text = call.name
		sideInfo.Text = ("continues your trip  ·  %.1f km"):format(call.meters / 1000)
	end
	joinIt.Text = if sent and joining then "Leaving..." else "Join"
	if sent and not joining then go.Text = "Leaving..." end
	-- на площадке «продолжить» есть и в панели группы. В магазине не мешаем
	local shop = player:GetAttribute("SceneCam") == "shop"
	local mine, theirs = lobby and not pad and not shop and (back ~= nil or (meters ~= nil and not later)), lobby and call ~= nil and not shop
	Ui.show(box, mine)
	Ui.show(side, theirs)
	player:SetAttribute("LobbyCard", if mine or theirs then true else nil) -- совет новичку ждёт (Tutorial)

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
	Iris.say(if not joining and player:GetAttribute("TripMode") == "Endless" then "Off on the endless road" else "Off to the North Pole", if joining then "Joining " .. (if offer then offer.name else "your friend") else "Back on the road")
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
