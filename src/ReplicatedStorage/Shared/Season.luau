--!strict
-- Идёт ли праздник. Время — UTC, одно и то же на сервере и у игроков.
local Config = require(script.Parent:WaitForChild("Config"))

local Season = {}
function Season.newYear(): boolean
	local now = DateTime.now().UnixTimestamp
	return now >= Config.NewYear.From and now < Config.NewYear.To
end
-- праздник прошёл: колокольчики меняют на снежинки
function Season.over(): boolean return DateTime.now().UnixTimestamp >= Config.NewYear.To end
return Season
