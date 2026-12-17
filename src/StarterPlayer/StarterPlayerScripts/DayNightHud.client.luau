--!strict
-- Этап 1 (ночь): маленький значок солнца/луны рядом с плашкой дистанции и
-- тонкая полоска до смены дня и ночи. Читает RunInfo.Clock и Config.DayNight.
-- Настройки и часы ведёт Opus; если Config.DayNight ещё нет или Enabled=false, HUD не создаётся.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local anyConfig: any = Config
local dn = anyConfig.DayNight
if type(dn) ~= "table" or dn.Enabled == false then
	return
end

local Ui = require(ReplicatedStorage.Shared.Ui)
local player = Players.LocalPlayer
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration

local gui = Instance.new("ScreenGui")
gui.Name = "DayNightHudGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
Ui.autoScale(gui)
gui.Parent = player:WaitForChild("PlayerGui")

-- RunHud.stagePill: верх по центру, 360x40, правый край = центр + 180.
local pill = Ui.pill(gui, UDim2.fromOffset(92, 40), UDim2.new(0.5, 188, 0, 16), Vector2.new(0, 0))
pill.Name = "DayNightPill"

local barBack, barFill = Ui.bar(pill, {
	Name = "PhaseBar",
	Position = UDim2.fromOffset(38, 17),
	Size = UDim2.fromOffset(44, 6),
})

local icon: ImageLabel? = nil
local phase = ""

local function readConfig(): (number, number, number?)
	local dayLength = tonumber(dn.DayLength) or 780
	local nightShare = math.clamp(tonumber(dn.NightShare) or 0.3, 0.01, 0.99)
	local nightStart = tonumber(dn.NightStart)
	local nightEnd = tonumber(dn.NightEnd)
	if nightStart and nightEnd then
		return dayLength, nightShare, nil
	end
	-- если Opus не задал границы, считаем ночь симметричной вокруг полуночи
	return dayLength, nightShare, nightShare * 12
end

-- Возвращает phase ("day"/"night") и долю (0..1) до следующей смены.
local function compute(clock: number): (string, number, number?)
	local dayLength, nightShare, half = readConfig()
	local nightStart = tonumber(dn.NightStart)
	local nightEnd = tonumber(dn.NightEnd)
	if nightStart and nightEnd and half == nil then
		local nightLen = if nightStart > nightEnd then (24 - nightStart + nightEnd) else (nightEnd - nightStart)
		local dayLen = 24 - nightLen
		local isNight = clock >= nightStart or clock < nightEnd
		if isNight then
			local left = if clock >= nightStart then (24 - clock + nightEnd) else (nightEnd - clock)
			return "night", math.clamp(left / math.max(nightLen, 0.01), 0, 1), nightLen
		end
		local left = nightStart - clock
		if left < 0 then left += 24 end
		return "day", math.clamp(left / math.max(dayLen, 0.01), 0, 1), dayLen
	end
	local h = half :: number
	local isNight = clock >= 24 - h or clock < h
	if isNight then
		local left = if clock >= 24 - h then (24 - clock + h) else (h - clock)
		return "night", math.clamp(left / math.max(2 * h, 0.01), 0, 1), 2 * h
	end
	local left = (24 - h) - clock
	return "day", math.clamp(left / math.max(24 - 2 * h, 0.01), 0, 1), 24 - 2 * h
end

local function setPhase(newPhase: string)
	if newPhase == phase then return end
	phase = newPhase
	if icon then icon:Destroy() end
	-- Opus: ключи иконок ☀ (солнце) и 🌙 (луна) добавить в assets/icons/build.py и Ui.ICON.
	icon = Ui.icon(pill, if newPhase == "night" then "🌙" else "☀", {
		Name = "PhaseIcon",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.fromOffset(9, 9),
	})
	if newPhase == "night" then
		barFill.BackgroundColor3 = Color3.fromRGB(120, 188, 255)
	else
		barFill.BackgroundColor3 = Ui.Colors.Gold
	end
end

local function refresh()
	local clock = tonumber(info:GetAttribute("Clock"))
	if clock == nil then
		pill.Visible = false
		return
	end
	pill.Visible = true
	clock = ((clock % 24) + 24) % 24
	local p, frac, _ = compute(clock)
	setPhase(p)
	barFill.Size = UDim2.fromScale(frac, 1)
end

info:GetAttributeChangedSignal("Clock"):Connect(refresh)
RunService.Heartbeat:Connect(function()
	refresh()
end)
refresh()
