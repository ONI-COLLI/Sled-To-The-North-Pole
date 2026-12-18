--!strict
-- GUI-7: новый экран итогов вместо старого в RunHud. Слушает Remotes.RunResult.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "ResultsGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

local win = Ui.window(gui, "RUN OVER", {Name = "ResultsWindow", Width = 540, Height = 490})
local title = win:FindFirstChildWhichIsA("TextLabel") :: TextLabel
title.Name = "Title"

local reason = Ui.label(win, "", 17, {
	Name = "Reason",
	Position = UDim2.fromOffset(20, 52),
	Size = UDim2.new(1, -40, 0, 24),
	TextColor3 = Ui.Colors.Grey,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local pathBack, pathFill = Ui.bar(win, {
	Name = "PathBar",
	Position = UDim2.fromOffset(32, 84),
	Size = UDim2.new(1, -64, 0, 14),
})

local stats = Ui.label(win, "", 19, {
	Name = "Stats",
	Position = UDim2.fromOffset(38, 110),
	Size = UDim2.new(1, -76, 0, 104),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	LineHeight = 1.35,
})

local earned = Ui.label(win, "❄ 0", 34, {
	Name = "Earned",
	Position = UDim2.fromOffset(0, 220),
	Size = UDim2.new(1, 0, 0, 46),
	TextColor3 = Ui.Colors.Gold,
})

local record = Ui.label(win, "NEW RECORD!", 20, {
	Name = "Record",
	Position = UDim2.fromOffset(0, 270),
	Size = UDim2.new(1, 0, 0, 26),
	TextColor3 = Ui.Colors.Green,
	Visible = false,
})

local flight = Ui.label(win, "", 18, {
	Name = "Flight",
	Position = UDim2.fromOffset(0, 300),
	Size = UDim2.new(1, 0, 0, 24),
	Visible = false,
})

local x2 = Ui.button(win, "x2 Snowflakes", Ui.Colors.Gold, {
	Name = "DoubleButton",
	Position = UDim2.fromOffset(36, 338),
	Size = UDim2.fromOffset(224, 48),
	TextSize = 18,
	Visible = Config.Monetization.DoubleSnowflakesPass ~= 0,
})
x2.Activated:Connect(function()
	local id = Config.Monetization.DoubleSnowflakesPass
	if id ~= 0 then
		pcall(function() MarketplaceService:PromptGamePassPurchase(player, id) end)
	end
end)

local ready = Ui.button(win, "Ready", Ui.Colors.Green, {
	Name = "ReadyButton",
	Position = UDim2.fromOffset(280, 338),
	Size = UDim2.fromOffset(224, 48),
	TextSize = 20,
})

local readyStatus = Ui.label(win, "", 14, {
	Name = "ReadyStatus",
	Position = UDim2.fromOffset(0, 394),
	Size = UDim2.new(1, 0, 0, 20),
	TextColor3 = Ui.Colors.Grey,
})

local timer = Ui.label(win, "", 20, {
	Name = "Timer",
	Position = UDim2.fromOffset(0, 430),
	Size = UDim2.new(1, 0, 0, 28),
	TextColor3 = Ui.Colors.Gold,
})

local restartAt = 0
local countStart, countTarget = 0, 0
local shownEarned = -1

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

ready.Activated:Connect(function()
	local r = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("RunReady")
	if r and r:IsA("RemoteEvent") then
		r:FireServer()
		readyStatus.Text = "Ready sent"
	else
		readyStatus.Text = "Ready needs server support"
	end
end)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
Remotes.RunResult.OnClientEvent:Connect(function(r: any)
	local ok = r.success == true
	title.Text = if ok then "NORTH POLE REACHED!" else "RUN OVER"
	title.TextColor3 = if ok then Ui.Colors.Gold else Ui.Colors.Red
	reason.Text = r.reason or "Great teamwork!"
	local dist = tonumber(r.distance) or 0
	local total = tonumber(r.totalDistance) or Config.Track.FinishDistance
	pathFill.Size = UDim2.fromScale(math.clamp(dist / math.max(total, 1), 0, 1), 1)
	local t = tonumber(r.time) or 0
	stats.Text = ("Distance: %s m / %s m\nCamps: %d\nGifts: %d\nTime: %d:%02d"):format(
		fmt(dist), fmt(total), tonumber(r.stages) or 0, tonumber(r.gifts) or 0, t // 60, t % 60)

	-- Поля best / flight / ready могут отсутствовать — строки просто скрыты.
	record.Visible = r.best == true
	flight.Visible = type(r.flight) == "number"
	flight.Text = if type(r.flight) == "number" then ("Longest flight: %s m"):format(fmt(r.flight)) else ""

	local readyText = "Ready"
	if type(r.ready) == "table" then
		readyText = ("Ready %d/%d"):format(tonumber(r.ready.count) or 1, tonumber(r.ready.total) or 1)
	elseif type(r.ready) == "number" then
		readyText = ("Ready %d"):format(r.ready)
	elseif type(r.ready) == "string" then
		readyText = r.ready
	end
	ready.Text = readyText
	readyStatus.Text = ""
	restartAt = os.clock() + (tonumber(r.restartIn) or 10)
	countStart = os.clock()
	countTarget = tonumber(r.earned) or 0
	shownEarned = -1

	Ui.openWindow(gui, win)
	-- старый экран RunHud слушает то же событие: закрываем его после всех обработчиков
	task.defer(function()
		if win.Visible then Ui.openWindow(gui, win) end
	end)
end)

local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
info:GetAttributeChangedSignal("State"):Connect(function()
	local st = info:GetAttribute("State")
	if st == "Waiting" or st == "Riding" or st == "Camp" then win.Visible = false end
end)

RunService.Heartbeat:Connect(function()
	if not win.Visible then return end
	local alpha = math.clamp(os.clock() - countStart, 0, 1)
	local value = math.floor(countTarget * alpha)
	if value ~= shownEarned then
		shownEarned = value
		Ui.setText(earned, ("❄ %s"):format(fmt(value)))
	end
	local left = math.max(0, math.ceil(restartAt - os.clock()))
	timer.Text = ("New run in %d"):format(left)
end)
