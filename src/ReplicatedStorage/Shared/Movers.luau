--!strict
-- Движущиеся опасности на дороге: где они в момент t. Сервер по этой формуле ловит удары (HazardService),
-- клиент по ней же двигает модель (RoadHazards), поэтому картинка и удар совпадают без пересылки.
-- Модель с меткой Mover и атрибутами: Mover — вид, CF — точка на дороге (-Z вперёд), Period, Phase и свои у каждого вида.
local Movers = {}

-- склоны жёлоба, по которым катятся брёвна и валуны: те же числа у Relief (TROUGH)
Movers.Trough = { a = 46, run = 60, st = 6 }

-- высота земли на расстоянии d от края дороги
local function bank(d: number): number
	if d <= 0 then return 0 end
	local T = Movers.Trough
	local h = -math.min(d, 8) / 8
	local t = d - 8 - T.st
	if t > 0 then h += T.a * (1 - math.exp(-1.7 * (t / T.run) ^ 1.5)) end
	return h
end

-- место модели и сила: 0 — безопасно, 1 — вот-вот начнётся, 2 — опасно
function Movers.at(m: Instance, t: number): (CFrame, number)
	local get = function(k: string): any return m:GetAttribute(k) end
	local cf: CFrame, T: number, ph: number = get("CF"), get("Period"), get("Phase")
	local kind = get("Mover")
	if kind == "Roll" then
		-- катается поперёк дороги с борта на борт, как шар в жёлобе
		local x = get("Span") * math.cos(2 * math.pi * (t / T + ph))
		local r: number = get("R")
		return cf * CFrame.new(x, bank(math.abs(x) - get("Half")) + r, 0) * CFrame.Angles(0, 0, -x / r), 2
	elseif kind == "Swing" then
		-- маятник: начало модели — точка подвеса
		local a = get("Angle") * math.sin(2 * math.pi * (t / T + ph))
		return cf * CFrame.new(0, get("High"), 0) * CFrame.Angles(0, 0, a), 2
	elseif kind == "Press" then
		-- пресс: падает, лежит, медленно поднимается, ждёт наверху, перед ударом дрожит
		local u, H = (t / T + ph) % 1, get("High")
		local y = if u < 0.07 then H * (1 - (u / 0.07) ^ 2) elseif u < 0.28 then 0 elseif u < 0.58 then H * (u - 0.28) / 0.3 else H
		if u > 0.84 then y += 0.14 * math.sin(t * 60) end
		return cf * CFrame.new(0, y, 0), if u < 0.41 then 2 elseif u > 0.84 then 1 else 0
	end
	-- струя: ждёт, шипит, бьёт
	local u = (t / T + ph) % 1
	local duty: number, warn: number = get("Duty"), get("Warn")
	return cf, if u < duty then 2 elseif u > 1 - warn then 1 else 0
end

return Movers
