--!strict
-- Вес того, что несут в руках (детали саней, предметы). Килограммы — в Config (Cargo.Kg, PartsLoot.Kg).
-- Сила руки у всех одна: держит вес вещи и ещё STRENGTH кг сверху. Лёгкое прилипает к руке сразу,
-- тяжёлое отстаёт, раскачивается и медленно поднимается. Поднять человека или сани этой силой нельзя,
-- поэтому на вещи в руках не взлететь.
local Heft = {}

Heft.MASS_PER_KG = 0.3 -- масса Roblox на килограмм
Heft.STRENGTH = 10     -- кг сверх веса вещи, на которые хватает руки

-- плотность всех частей, чтобы вся вещь весила kg
-- (масса меша считается по его форме, а не по габариту, поэтому сначала меряем массу при плотности 1)
function Heft.apply(parts: {BasePart}, kg: number)
	local one = PhysicalProperties.new(1, 0.6, 0.1, 1, 1)
	local mass = 0
	for _, d in parts do
		d.CustomPhysicalProperties = one
		if not d.Massless then mass += d.Mass end
	end
	if mass <= 0 then return end
	local pp = PhysicalProperties.new(math.clamp(kg * Heft.MASS_PER_KG / mass, 0.01, 100), 0.6, 0.1, 1, 1)
	for _, d in parts do d.CustomPhysicalProperties = pp end
end

-- предел силы удержания: вес вещи плюс сила руки
function Heft.force(kg: number): number
	return (kg + Heft.STRENGTH) * Heft.MASS_PER_KG * workspace.Gravity
end

-- предел скорости вещи: выше бега, чтобы вещь не отставала от тела и руки не дёргались
Heft.MAX_SPEED = 100

-- жёсткость хвата: лёгкое идёт за рукой сразу, тяжёлое чуть запаздывает и качается
function Heft.resp(kg: number): number
	return math.clamp(50 - kg * 1.2, 12, 50)
end

-- доля шага с вещью в руках
function Heft.walk(kg: number): number
	return math.clamp(1 - kg / 90, 0.5, 1)
end

return Heft
