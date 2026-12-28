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

-- Шар, бревно, валун и шестерня катятся по настоящему склону без проскальзывания: сервер снимает поперечный профиль земли
-- (атрибут Path, HazardGen), отсюда путь середины шара, его скорость (вниз разгоняется, вверх теряет ход) и поворот.
-- Path — высоты через каждые STEP studs от -Wide до Wide; нет его — склон жёлоба по формуле.
Movers.STEP = 2
type Track = { path: string, x: {number}, y: {number}, s: {number}, n: number } -- точки через равные доли времени: слева направо
local tracks: {[Instance]: Track} = setmetatable({}, { __mode = "k" }) :: any
local G2 = 140 -- притяжение при качении (сплошной шар: 5/7 обычного)
local function rollTrack(m: Instance): Track
	local path = (m:GetAttribute("Path") :: string?) or ""
	local old = tracks[m]
	if old and old.path == path then return old end
	local r, half, span = m:GetAttribute("R") :: number, m:GetAttribute("Half") :: number, m:GetAttribute("Span") :: number
	local h: {number} = {}
	for v in string.gmatch(path, "[^,]+") do table.insert(h, tonumber(v) or 0) end
	local st = Movers.STEP
	if #h < 9 then
		table.clear(h)
		local n = math.ceil((span + 6) / st)
		for i = -n, n do table.insert(h, bank(math.abs(i * st) - half)) end
	end
	local n = #h
	local x0 = -(n - 1) / 2 * st
	-- мелкие неровности шар не чувствует
	for _ = 1, 4 do
		local was = table.clone(h)
		for i = 2, n - 1 do h[i] = (was[i - 1] + 2 * was[i] + was[i + 1]) / 4 end
	end
	-- середина шара — на радиус от склона по нормали
	local cx, cy = {}, {}
	for i = 1, n do
		local k = (h[math.min(n, i + 1)] - h[math.max(1, i - 1)]) / ((math.min(n, i + 1) - math.max(1, i - 1)) * st)
		local l = math.sqrt(1 + k * k)
		cx[i] = x0 + (i - 1) * st - k / l * r
		cy[i] = h[i] + r / l
	end
	-- катается между двумя точками одной высоты
	local mid = (n + 1) // 2
	local a, b, top = 1, n, -math.huge
	local la, lb = -math.huge, -math.huge
	for i = 1, n do
		if math.abs(cx[i]) > span then continue end
		if i < mid then la = math.max(la, cy[i]) else lb = math.max(lb, cy[i]) end
	end
	top = math.min(la, lb)
	a = mid; while a > 1 and cy[a] < top do a -= 1 end
	b = mid; while b < n and cy[b] < top do b += 1 end
	if a == b then a = math.max(1, mid - 1); b = math.min(n, mid + 1) end -- ямы нет: шар качнётся на месте
	local ds, v, t = {}, {}, { [a] = 0 }
	local s = { [a] = 0 }
	for i = a, b do v[i] = math.sqrt(2 * G2 * math.clamp(top - cy[i], 0, 16)) end -- глубже 16 уже не разгоняется: от шара на дороге должно хватать времени увернуться
	for i = a + 1, b do
		ds[i] = math.sqrt((cx[i] - cx[i - 1]) ^ 2 + (cy[i] - cy[i - 1]) ^ 2)
		s[i] = s[i - 1] + ds[i]
		t[i] = t[i - 1] + 2 * ds[i] / math.max(v[i] + v[i - 1], 6)
	end
	local N, all = 160, math.max(t[b], 0.01)
	local out: Track = { path = path, x = {}, y = {}, s = {}, n = N }
	local j = a + 1
	for q = 0, N do
		local want = all * q / N
		while j < b and t[j] < want do j += 1 end
		local k = math.clamp((want - t[j - 1]) / math.max(t[j] - t[j - 1], 1e-4), 0, 1)
		-- у верхней точки шар замирает плавно, а не разворачивается рывком
		if j == a + 1 then k = k * k elseif j == b then k = 1 - (1 - k) ^ 2 end
		out.x[q + 1] = cx[j - 1] + (cx[j] - cx[j - 1]) * k
		out.y[q + 1] = cy[j - 1] + (cy[j] - cy[j - 1]) * k
		out.s[q + 1] = s[j - 1] + (s[j] - s[j - 1]) * k
	end
	tracks[m] = out
	return out
end

-- место модели и сила: 0 — безопасно, 1 — вот-вот начнётся, 2 — опасно
function Movers.at(m: Instance, t: number): (CFrame, number)
	local get = function(k: string): any return m:GetAttribute(k) end
	local cf: CFrame, T: number, ph: number = get("CF"), get("Period"), get("Phase")
	local kind = get("Mover")
	if kind == "Roll" then
		-- катается поперёк дороги с борта на борт, как шар в жёлобе
		local tr = rollTrack(m)
		local u = (t / T + ph) % 1 * 2
		if u > 1 then u = 2 - u end
		local q = u * tr.n
		local i = math.min(math.floor(q), tr.n - 1)
		local k = q - i
		local function mix(l: {number}): number return l[i + 1] + (l[i + 2] - l[i + 1]) * k end
		return cf * CFrame.new(mix(tr.x), mix(tr.y), 0) * CFrame.Angles(0, 0, -mix(tr.s) / (get("R") :: number)), 2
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
