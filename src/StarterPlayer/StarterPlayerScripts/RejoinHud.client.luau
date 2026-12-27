--!strict
-- Маленькая плашка сверху в лобби: вылетел из забега — «вернуться к группе» (RejoinService), своя поездка ждёт
-- в лагере — «продолжить» (TripService, атрибут игрока TripM). Плашка одна: сначала группа, она ждёт недолго
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui"); gui.Name = "RejoinHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 6; gui.Enabled = false
Ui.autoScale(gui)
local box = Ui.pill(gui, UDim2.fromOffset(380, 104), UDim2.new(0.5, 0, 0, 84), Vector2.new(0.5, 0))
local head = Ui.label(box, "Your run is waiting", 20, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left })
local info = Ui.label(box, "", 15, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 32), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.Colors.Grey })
local go = Ui.button(box, "Return", Ui.Colors.Green, { Size = UDim2.fromOffset(236, 38), Position = UDim2.fromOffset(12, 58), TextSize = 17 })
local no = Ui.button(box, "Leave it", nil, { Size = UDim2.fromOffset(110, 38), Position = UDim2.fromOffset(258, 58), TextSize = 17 })
gui.Parent = player:WaitForChild("PlayerGui")

local rejoin: RemoteEvent?, trip: RemoteEvent? = nil, nil
local group: { meters: number, people: number }? = nil -- забег, в который можно вернуться
local later = false -- поездку отложили: до следующего захода в лобби не напоминаем
local sent = false

local function show()
	local lobby = player:GetAttribute("InLobby") == true and player:GetAttribute("LoaderDone") == true
	local meters = player:GetAttribute("TripM") :: number?
	if group then
		local n = group.people
		head.Text = "Your run is waiting"
		info.Text = ("%.1f km  ·  %s"):format(group.meters / 1000, if n > 1 then n .. " players in the sled" elseif n == 1 then "1 player in the sled" else "starts where you stopped")
		go.Text, no.Text = "Return", "Leave it"
	elseif meters then
		local falls = (player:GetAttribute("TripFalls") :: number?) or 0
		local left = Config.Trip.Returns - falls
		head.Text = "Your trip is waiting"
		info.Text = ("%.1f km"):format(meters / 1000) .. (if falls == 0 then "" elseif left > 0 then ("  ·  you left on the road, %d return left"):format(left) else "  ·  don't leave on the road again")
		go.Text, no.Text = "Continue", "Later"
	end
	if sent then go.Text = "Leaving..." end
	-- на площадке открыто окно группы: «продолжить» есть и в нём
	gui.Enabled = lobby and player:GetAttribute("PartyPad") == nil and (group ~= nil or (meters ~= nil and not later))
end
player:GetAttributeChangedSignal("PartyPad"):Connect(show)
player:GetAttributeChangedSignal("TripM"):Connect(show)
player:GetAttributeChangedSignal("TripFalls"):Connect(show)
player:GetAttributeChangedSignal("LoaderDone"):Connect(show)
player:GetAttributeChangedSignal("InLobby"):Connect(function() later = false; sent = false; show() end)

go.Activated:Connect(function()
	local r = if group then rejoin else trip
	if sent or not r then return end
	sent = true; show()
	r:FireServer("go")
	task.delay(30, function() if sent then sent = false; show() end end)
end)
no.Activated:Connect(function()
	if group then
		group = nil
		if rejoin then rejoin:FireServer("no") end
	else
		later = true
	end
	show()
end)
task.spawn(function()
	local r = Remotes:WaitForChild("Rejoin", 60) :: RemoteEvent?
	if not r then return end
	rejoin = r
	r.OnClientEvent:Connect(function(what: string, meters: number?, people: number?)
		group = if what == "offer" then { meters = meters or 0, people = people or 0 } else nil
		sent = false
		show()
	end)
end)
task.spawn(function()
	local r = Remotes:WaitForChild("Trip", 60) :: RemoteEvent?
	if not r then return end
	trip = r
	r.OnClientEvent:Connect(function() sent = false; show() end) -- уехать не вышло
	show()
end)
