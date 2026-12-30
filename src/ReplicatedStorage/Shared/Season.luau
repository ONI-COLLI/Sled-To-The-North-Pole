--!strict
-- Идёт ли праздник. Время — UTC, одно и то же на сервере и у игроков.
local Config = require(script.Parent:WaitForChild("Config"))

local Season = {}
-- часы сервера: у игрока на компьютере время бывает сбито, и таймер разошёлся бы с магазином
local function clock(): number return workspace:GetServerTimeNow() end
function Season.newYear(): boolean
	local now = clock()
	return now >= Config.NewYear.From and now < Config.NewYear.To
end
-- праздник прошёл: колокольчики меняют на снежинки
function Season.over(): boolean return clock() >= Config.NewYear.To end
-- сколько секунд до конца праздника; 0 — он не идёт
function Season.left(): number return if Season.newYear() then math.max(0, Config.NewYear.To - clock()) else 0 end
-- «15d 16h», «5h 12m», «4m 09s»
function Season.text(s: number): string
	s = math.floor(s)
	if s >= 86400 then return ("%dd %dh"):format(s // 86400, s % 86400 // 3600) end
	if s >= 3600 then return ("%dh %02dm"):format(s // 3600, s % 3600 // 60) end
	return ("%dm %02ds"):format(s // 60, s % 60)
end
return Season
