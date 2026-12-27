--!strict
-- Земля лобби: ровная поляна, холмы вокруг и склон за площадками, по которому уезжают группы.
-- Одна и та же формула строит снег (LobbyCamp, сервер) и ведёт по нему сани (LobbyScene, у каждого игрока).
local Hill = {}

Hill.CLEAR = 112 -- радиус ровной поляны
Hill.EDGE = 90   -- за сколько от середины начинается склон (в сторону -Z)
Hill.LONG = 400  -- докуда он тянется
Hill.PadTop = 0.6 -- высота настила площадки
Hill.SledUp = 1.6 -- Base саней над землёй
local STEEP = 0.46

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function drop(q: number): number
	return if q <= 0 then 0 else STEEP * (q - 16 * (1 - math.exp(-q / 16)))
end

-- высота снега: c — середина лобби, поляна на 2 ниже неё
function Hill.height(c: Vector3, x: number, z: number): number
	local dx, dz = x - c.X, z - c.Z
	local hill = smooth((math.sqrt(dx * dx + dz * dz) - Hill.CLEAR) / 40) * (34 + 16 * math.noise(x / 40, z / 40, 3.3))
	-- в полосе склона холмов нет: они стоят по его бокам и спускаются вместе с ним
	local lane = (1 - smooth((math.abs(dx) - 96) / 34)) * smooth((-dz - 76) / 20)
	return c.Y - 2 + hill * (1 - lane) - drop(-dz - Hill.EDGE)
end

-- гора напротив склона: закрывает изнанку стартовой горы, которая иначе видна вдали над облаками
Hill.RidgeFrom, Hill.RidgeTo, Hill.RidgeHalf = 400, 760, 440
function Hill.ridge(c: Vector3, x: number, z: number): number
	local dx, d = math.abs(x - c.X), c.Z - z
	local along = 1 - smooth(math.abs(d - 640) / (if d < 640 then 240 else 120))
	local wide = 1 - smooth((dx - 275) / 160)
	local rough = math.noise(x / 105, z / 140, 7.7) * 90 + math.noise(x / 34, z / 34, 2.1) * 22
	local top = -230 + (345 + rough) * along * wide
	-- низ склона доходит до подножия
	return c.Y + math.max(top, Hill.height(c, x, z) - c.Y - 120 * smooth((dx - 140) / 40))
end

-- сколько сани проехали через t секунд после старта: сначала трогаются, у края разгоняются
function Hill.travel(t: number): number
	return 9 * math.clamp(t, 0, 6.4) ^ 1.9
end

-- где сани на пути: spot — их место на площадке, s — сколько проехали
function Hill.path(c: Vector3, spot: CFrame, s: number): CFrame
	if s <= 0 then return spot end
	local fwd = (spot.LookVector * Vector3.new(1, 0, 1)).Unit
	local function at(d: number): Vector3
		local p = spot.Position + fwd * d
		return Vector3.new(p.X, Hill.height(c, p.X, p.Z) + Hill.PadTop * (1 - smooth((d - 17) / 5)), p.Z)
	end
	local front, back, mid = at(s + 7), at(s - 7), at(s)
	local dir = (front - back).Unit
	local y = math.max(mid.Y, (front.Y + back.Y) / 2)
	local p = Vector3.new(mid.X, y, mid.Z)
	return CFrame.lookAt(p, p + dir) * CFrame.new(0, Hill.SledUp, 0)
end

return Hill
