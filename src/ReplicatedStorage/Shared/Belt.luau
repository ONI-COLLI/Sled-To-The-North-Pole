--!strict
-- Пояс: что можно убрать из рук за спину. Одно правило для сервера (PropService) и подсказок (BeltHud, KeyHints)
local Config = require(script.Parent:WaitForChild("Config"))
local C = Config.Cargo

local Belt = { SLOTS = 3 }

-- почему вещь нельзя убрать; nil — можно
function Belt.why(id: string): string?
	local def = (C.Items :: {[string]: any})[id]
	if not def then return "This does not fit on your back" end
	if def.Gift then return "Gifts ride on the sled, not on your back" end -- лагерь считает подарки на санях и в руках
	if ((C.Kg :: {[string]: number})[id] or 1) > C.BeltKg then return ("%s: too heavy for your back"):format(def.Title) end
	return nil
end

return Belt
