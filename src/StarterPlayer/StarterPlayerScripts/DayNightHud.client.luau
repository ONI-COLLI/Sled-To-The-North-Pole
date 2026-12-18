--!strict
-- Этап 1 (ночь): значок солнца/луны рядом с плашкой дистанции и тонкая полоска
-- до смены дня и ночи. Часы считаются как в WeatherFX/DayNightService:
-- RunInfo.ClockBase + ClockRate * (GetServerTimeNow() - ClockAt), % 24.
-- Если Config.DayNight отсутствует или Enabled = false, HUD не создаётся.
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

local function clockNow(): number?
	-- Основной путь — атрибуты DayNightService; Clock оставлен запасным для старых сборок.
	local direct = tonumber(info:GetAttribute("Clock"))
	if direct ~= nil then
		return ((direct % 24) + 24) % 24
	end
	local base = tonumber(info:GetAttribute("ClockBase"))
	if base == nil then return nil end
	local at = tonumber(info:GetAttribute("ClockAt")) or workspace:GetServerTimeNow()
	local rate = tonumber(info:GetAttribute("ClockRate")) or 0
	return (((base + rate * (workspace:GetServerTimeNow() - at)) % 24) + 24) % 24
end

-- Возвращает phase ("day"/"night") и долю (0..1) оставшейся части фазы до рассвета/заката.
local function compute(clock: number): (string, number)
	local nightFrom = tonumber(dn.NightFrom) or tonumber(dn.NightStart) or 18.4
	local nightTo = tonumber(dn.NightTo) or tonumber(dn.NightEnd) or 5.6
	local nightFromNorm = ((nightFrom % 24) + 24) % 24
	local nightToNorm = ((nightTo % 24) + 24) % 24
	local isNight = if nightFromNorm > nightToNorm
		then (clock >= nightFromNorm or clock < nightToNorm)
		else (clock >= nightFromNorm and clock < nightToNorm)
	local daySpan = (nightFromNorm - nightToNorm) % 24
	if daySpan <= 0 then daySpan = 24 end
	local nightSpan = 24 - daySpan
	if isNight then
		local left = (nightToNorm - clock) % 24
		return "night", math.clamp(left / math.max(nightSpan, 0.01), 0, 1)
	end
	local left = (nightFromNorm - clock) % 24
	return "day", math.clamp(left / math.max(daySpan, 0.01), 0, 1)
end

local function setPhase(newPhase: string)
	if newPhase == phase then return end
	phase = newPhase
	if icon then icon:Destroy() end
	-- Ключи ☀/🌙 есть в листе иконок Opus (Ui.ICON).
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
	local clock = clockNow()
	if clock == nil then
		pill.Visible = false
		return
	end
	pill.Visible = true
	local p, frac = compute(clock)
	setPhase(p)
	barFill.Size = UDim2.fromScale(frac, 1)
end

info:GetAttributeChangedSignal("Clock"):Connect(refresh)
info:GetAttributeChangedSignal("ClockBase"):Connect(refresh)
info:GetAttributeChangedSignal("ClockAt"):Connect(refresh)
info:GetAttributeChangedSignal("ClockRate"):Connect(refresh)
RunService.Heartbeat:Connect(refresh)
refresh()
