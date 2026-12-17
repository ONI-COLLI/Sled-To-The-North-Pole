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

local win = Ui.window(gui, "RUN OVER", {Name = "ResultsWindow", Width = 520, Height = 540})
local title = win:FindFirstChildWhichIsA("TextLabel") :: TextLabel
title.Name = "Title"
local reason = Ui.label(win, "", 17, {Name = "Reason", Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, -32, 0, 24), TextColor3 = Ui.Colors.Grey})

local pathBack, pathFill = Ui.bar(win, {Name = "PathBar", Position = UDim2.fromOffset(32, 86), Size = UDim2.new(1, -64, 0, 14)})

local stats = Ui.label(win, "", 19, {
	Name = "Stats",
	Position = UDim2.fromOffset(36, 116),
	Size = UDim2.new(1, -72, 0, 110),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	LineHeight = 1.35,
})

local earned = Ui.label(win, "❄ 0", 34, {Name = "Earned", Position = UDim2.fromOffset(0, 236), Size = UDim2.new(1, 0, 0, 48), TextColor3 = Ui.Colors.Gold})
local record = Ui.label(win, "NEW RECORD!", 20, {Name = "Record", Position = UDim2.fromOffset(0, 286), Size = UDim2.new(1, 0, 0, 28), TextColor3 = Ui.Colors.Green, Visible = false})
local flight = Ui.label(win, "", 18, {Name = "Flight", Position = UDim2.fromOffset(0, 316), Size = UDim2.new(1, 0, 0, 26), Visible = false})

local x2 = Ui.button(win, "x2 Snowflakes", Ui.Colors.Gold, {
	Name = "DoubleButton",
	Position = UDim2.fromOffset(40, 352),
	Size = UDim2.fromOffset(200, 44),
	TextSize = 17,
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
	Position = UDim2.fromOffset(260, 352),
	Size = UDim2.fromOffset(220, 44),
	TextSize = 19,
})
local readyStatus = Ui.label(win, "", 14, {Name = "ReadyStatus", Position = UDim2.fromOffset(0, 402), Size = UDim2.new(1, 0, 0, 20), TextColor3 = Ui.Colors.Grey})
local timer = Ui.label(win, "", 19, {Name = "Timer", Position = UDim2.fromOffset(0, 446), Size = UDim2.new(1, 0, 0, 28), TextColor3 = Ui.Colors.Gold})

local restartAt = 0
local countStart, countTarget = 0, 0

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

ready.Activated:Connect(function()
	local r = ReplicatedStorage:WaitForChild("Remotes"):FindFirstChild("RunReady")
	if r and r:IsA("RemoteEvent") then
		r:FireServer()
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
	local dist = r.distance or 0
	local total = r.totalDistance or Config.Track.FinishDistance
	pathFill.Size = UDim2.fromScale(math.clamp(dist / math.max(total, 1), 0, 1), 1)
	local t = r.time or 0
	stats.Text = ("Distance: %s m / %s m\nCamps: %d\nGifts: %d\nTime: %d:%02d"):format(
		fmt(dist), fmt(total), r.stages or 0, r.gifts or 0, t // 60, t % 60)
	record.Visible = r.best == true
	flight.Visible = r.flight ~= nil
	if r.flight ~= nil then flight.Text = ("Longest flight: %s m"):format(fmt(r.flight)) end
	local readyText = "Ready"
	if type(r.ready) == "table" then
		readyText = ("Ready %d/%d"):format(r.ready.count or 1, r.ready.total or 1)
	elseif type(r.ready) == "number" then
		readyText = ("Ready %d"):format(r.ready)
	elseif type(r.ready) == "string" then
		readyText = r.ready
	end
	ready.Text = readyText
	readyStatus.Text = ""
	restartAt = os.clock() + (r.restartIn or 10)
	countStart = os.clock()
	countTarget = r.earned or 0
	Ui.openWindow(gui, win)
end)

local info = ReplicatedStorage:WaitForChild("RunInfo")
info:GetAttributeChangedSignal("State"):Connect(function()
	local st = info:GetAttribute("State")
	if st == "Waiting" or st == "Riding" or st == "Camp" then win.Visible = false end
end)

RunService.Heartbeat:Connect(function()
	if not win.Visible then return end
	local alpha = math.clamp((os.clock() - countStart), 0, 1)
	earned.Text = ("❄ %s"):format(fmt(countTarget * alpha))
	local left = math.max(0, math.ceil(restartAt - os.clock()))
	timer.Text = ("New run in %d"):format(left)
end)
