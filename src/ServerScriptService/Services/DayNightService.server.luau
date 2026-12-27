--!strict
-- День и ночь (TZ_Stages, этап 1). Сервер ведёт часы забега в атрибутах RunInfo:
--  ClockBase — часы (0–24) в момент ClockAt (workspace:GetServerTimeNow()), ClockRate — часов в секунду (0 — часы стоят).
--  Сейчас = (ClockBase + ClockRate * (GetServerTimeNow() - ClockAt)) % 24. Так считает и клиент (WeatherFX), без рывков.
--  Night — ночь ли сейчас. Часы идут в Riding и Camp, в остальное время стоят.
-- Ночью: холоднее (WarmthService), стаи больше и приходит ночная стая (WolfService), сияние (EventService),
-- фара саней, фонари ярче; на рассвете — награда тем, кто был в забеге всю ночь.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local DN = Config.DayNight
local Remotes = ReplicatedStorage.Remotes
local info = RunState.info

local DAY_HOURS = (DN.NightFrom - DN.NightTo) % 24
local NIGHT_HOURS = 24 - DAY_HOURS
local DAY_RATE = DAY_HOURS / (DN.DayLength * (1 - DN.NightShare))
local NIGHT_RATE = NIGHT_HOURS / (DN.DayLength * DN.NightShare)

local function now(): number return workspace:GetServerTimeNow() end
local function isNight(c: number): boolean return c >= DN.NightFrom or c < DN.NightTo end

local function clock(): number
	local base = (info:GetAttribute("ClockBase") :: number?) or DN.StartClock
	local at = (info:GetAttribute("ClockAt") :: number?) or now()
	local rate = (info:GetAttribute("ClockRate") :: number?) or 0
	return (base + rate * (now() - at)) % 24
end

local function setClock(c: number, running: boolean)
	c %= 24
	info:SetAttribute("ClockBase", c)
	info:SetAttribute("ClockAt", now())
	info:SetAttribute("ClockRate", if running then (if isNight(c) then NIGHT_RATE else DAY_RATE) else 0)
end

if not DN.Enabled then
	setClock(14.2, false)
	info:SetAttribute("Night", false)
	return
end

local function running(): boolean
	local st = RunState.get("State")
	return st == "Riding" or st == "Camp"
end

setClock(DN.StartClock, false)
info:SetAttribute("Night", false)

local warned = false
local nightCrew: {[Player]: boolean}? = nil

info:GetAttributeChangedSignal("State"):Connect(function()
	local run = running()
	if run ~= (((info:GetAttribute("ClockRate") :: number?) or 0) > 0) then setClock(clock(), run) end
end)

RunState.RunReset.Event:Connect(function()
	setClock(DN.StartClock, running())
	info:SetAttribute("Night", false)
	warned = false
	nightCrew = nil
end)

-- забег продолжен: то же время суток, ночь не пропустить
RunState.Resumed.Event:Connect(function(s: any)
	if type(s.Clock) == "number" then setClock(s.Clock, running()) end
end)

Players.PlayerRemoving:Connect(function(p)
	if nightCrew then nightCrew[p] = nil end
end)

-- для проверок из Studio: workspace:SetAttribute("DebugClock", 18) — перевести часы
workspace:GetAttributeChangedSignal("DebugClock"):Connect(function()
	local c = workspace:GetAttribute("DebugClock")
	if type(c) == "number" then setClock(c, running()) end
	workspace:SetAttribute("DebugClock", nil)
end)

---------------------------------------------------------------- фара и фонари
local function updateLights(night: boolean)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return end
	local a = base:FindFirstChild("NightLight") :: Attachment?
	if not a then
		local att = Instance.new("Attachment")
		att.Name = "NightLight"
		att.CFrame = CFrame.new(0, 2.5, -base.Size.Z / 2 - 0.5) * CFrame.Angles(math.rad(-8), 0, 0)
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front; l.Angle = 70; l.Brightness = 2.5; l.Shadows = false
		l.Range = DN.HeadlightRange; l.Color = Color3.fromRGB(255, 232, 190); l.Enabled = false
		l.Parent = att
		att.Parent = base
		a = att
	end
	local l = (a :: Attachment):FindFirstChildOfClass("SpotLight")
	if l and l.Enabled ~= night then l.Enabled = night end
	-- фонари (деталь Lanterns) ночью ярче
	for _, d in sled:GetDescendants() do
		if d:IsA("SpotLight") and d.Parent and d.Parent.Name == "Headlight" then
			d.Brightness = if night then DN.LanternBrightness else 3
		end
	end
end

---------------------------------------------------------------- часы
while true do
	task.wait(0.5)
	local ok, err = pcall(function()
		local c = clock()
		local night = isNight(c)
		local run = running()
		-- часы перешли границу дня и ночи: новая скорость хода
		if run then
			local want = if night then NIGHT_RATE else DAY_RATE
			if math.abs(((info:GetAttribute("ClockRate") :: number?) or 0) - want) > 1e-6 then setClock(c, true) end
		end
		if run and not night and not warned and ((DN.NightFrom - c) % 24) / DAY_RATE <= DN.Warn then
			warned = true
			Remotes.Notify:FireAllClients("🌙 Night is falling. Wolves are hungrier", "warn")
		end
		if night ~= (info:GetAttribute("Night") == true) then
			info:SetAttribute("Night", night)
			if night then
				nightCrew = {}
				for _, p in Players:GetPlayers() do (nightCrew :: any)[p] = true end
			else
				warned = false
				if nightCrew and run then
					for p in nightCrew do RunState.give(p, DN.SurviveReward) end
					Remotes.Notify:FireAllClients(("☀ Dawn! You survived the night +%d ❄"):format(DN.SurviveReward), "good")
				end
				nightCrew = nil
			end
		end
		updateLights(night)
	end)
	if not ok then warn("[DayNightService] " .. tostring(err)) end
end
