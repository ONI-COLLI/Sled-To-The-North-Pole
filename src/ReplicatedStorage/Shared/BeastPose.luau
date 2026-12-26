--!strict
-- Движения зверей на костях (модели из blender/live_beasts.py: MeshPart Skin и Bone). Устроен как WolfPose и ничего не знает об игре:
-- ему дают скорость, поворот, взгляд и состояние, он ставит кости. Четыре вида тела: четыре лапы, две ноги, тюлень, птица.
-- Ступня в опоре стоит на месте и едет назад ровно со скоростью зверя, поэтому не скользит.
-- Углы в градусах: кивок + поднимает нос и выносит лапу вперёд, поворот + влево, вперёд — это −Z.
-- Длины — в «волчьих» единицах: зверь любого роста делится на s, и числа походки подходят всем.
local BeastPose = {}

export type Input = { speed: number, turn: number, act: string, limp: boolean?, dead: boolean?, look: Vector3?, air: number? } -- air: птица, скорость вверх
type Leg = { name: string, front: boolean, side: number, off1: Vector3, v1: Vector3, v2: Vector3, foot: Vector3, toe: Vector3 }
export type Rig = {
	kind: string, spec: any, skin: BasePart, bones: {[string]: Bone}, rest: {[string]: Vector3}, base: {[string]: CFrame}, legs: {Leg}, s: number,
	p: number, now: number, seed: number, act: string, w: {[string]: number}, P: {[string]: number},
	doing: string?, doT: number, deadT: number?, limp: number, look: Vector3, k: number, v: number, turn: number, flap: number,
}

---------------------------------------------------------------- звери
-- h — высота меша при масштабе 1; root — кость Root над землёй; F, B — где стоят левые ступни; dead — насколько ложится мёртвый
local SPEC: {[string]: any} = {
	Fox = { body = "quad", h = 3.199, root = Vector3.new(0, 1.65, 0.15), F = Vector3.new(-0.325, 0, -0.86), B = Vector3.new(-0.325, 0, 0.925), u = 0.478, dead = -2.4, stride = 0.92 },
	Husky = { body = "quad", h = 4.7677, root = Vector3.new(0, 2.376, 0.216), F = Vector3.new(-0.501, 0, -1.238), B = Vector3.new(-0.501, 0, 1.332), u = 0.689, dead = -2.35, stride = 1 },
	PolarBear = { body = "quad", h = 7.5214, root = Vector3.new(0, 4.5, 0.4), F = Vector3.new(-1.4, 0, -2.75), B = Vector3.new(-1.4, 0, 2.95), u = 1.304, dead = -1.7, stride = 1.05, heavy = true },
}
BeastPose.SPEC = SPEC

---------------------------------------------------------------- счёт
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local function smooth(x: number): number x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
-- 0 до a, плавно 1 к b, держит до c, плавно 0 к d
local function bump(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end
local function rot(p: number, y: number?, r: number?): CFrame
	return CFrame.fromOrientation(rad(p), rad(y or 0), rad(r or 0))
end
local function around(y: number, z: number): number return math.atan2(z, y) end
local function wrap(a: number): number return (a + pi) % (2 * pi) - pi end
local function mixAngles(P: any, soft: number) for f, x in P do P[f] = x * soft end end

-- кость из импорта может стоять повёрнутой: поворот считаем в осях зверя
local function put(rig: Rig, name: string, t: CFrame)
	local b = rig.bones[name]
	if not b then return end
	local a = rig.base[name]
	b.Transform = if a then a:Inverse() * t * a else t
end

---------------------------------------------------------------- сборка
-- nil — кости ещё не приехали (StreamingEnabled): попробовать позже
function BeastPose.rig(kind: string, skin: BasePart): Rig?
	local spec = SPEC[kind]
	if not spec then return nil end
	local bones: {[string]: Bone}, rest: {[string]: Vector3}, base: {[string]: CFrame} = {}, {}, {}
	for _, b in skin:GetDescendants() do if b:IsA("Bone") then bones[b.Name] = b end end
	for _, n in spec.bones do if not bones[n] then return nil end end
	local function turned(b: Instance): CFrame return if b:IsA("Bone") then turned(b.Parent :: Instance) * b.CFrame.Rotation else CFrame.identity end
	for n, b in bones do
		local a, up = turned(b), turned(b.Parent :: Instance)
		rest[n] = up * b.CFrame.Position
		local x, y, z = a:ToOrientation()
		if math.abs(x) + math.abs(y) + math.abs(z) > 0.01 then base[n] = a end
	end
	local s = spec.u * skin.Size.Y / spec.h
	local k = skin.Size.Y / spec.h
	local legs: {Leg} = {}
	local pairsOf = if spec.body == "quad" then { "Front", "Back" } elseif spec.body == "seal" then {} else { "Leg" }
	for _, f in pairsOf do
		for side, x in { L = -1, R = 1 } do
			local n = f .. side
			local at = (if f == "Front" then spec.F else spec.B) * Vector3.new(-x, 1, 1) / spec.u
			local top = if f == "Front" then rest.Chest else rest.Hips
			local low = (spec.root * k + top + rest[n .. "1"] + rest[n .. "2"] + rest[n .. "3"]) / s
			table.insert(legs, { name = n, front = f == "Front", side = x, off1 = rest[n .. "1"] / s, v1 = rest[n .. "2"] / s, v2 = rest[n .. "3"] / s, foot = at, toe = at - low })
		end
	end
	return { kind = kind, spec = spec, skin = skin, bones = bones, rest = rest, base = base, legs = legs, s = s, p = math.random(), now = 0, seed = math.random() * 50,
		act = "idle", w = { idle = 1 }, P = {}, doing = nil, doT = 0, deadT = nil, limp = 0, look = Vector3.zero, k = 0, v = 0, turn = 0, flap = 0 }
end

-- лапа: два сустава до пятки, третий держит стопу. parent — грудь или таз относительно земли; foot — куда ступить; phi — наклон стопы
local function solve(rig: Rig, leg: Leg, parent: CFrame, foot: Vector3, phi: number): (CFrame, CFrame, CFrame)
	local ankle = foot - CFrame.Angles(phi, 0, 0) * leg.toe
	local d = parent:PointToObjectSpace(ankle) - leg.off1
	local v1, v2 = leg.v1, leg.v2
	local restX = v1.X + v2.X
	local roll = math.atan2(d.X - restX, math.max(0.3, -d.Y))
	local y, z = -math.sqrt((d.X - restX) ^ 2 + d.Y ^ 2) * (if d.Y > 0.2 then -1 else 1), d.Z
	local L1, L2 = math.sqrt(v1.Y ^ 2 + v1.Z ^ 2), math.sqrt(v2.Y ^ 2 + v2.Z ^ 2)
	local far = math.sqrt(y * y + z * z)
	local over = math.clamp(far - (L1 + L2 - 0.02), 0, 0.4) -- не дотянулась: плечо немного подаётся вслед
	local shift = Vector3.new(0, y, z) / math.max(far, 0.01) * over
	local D = math.clamp(far - over, math.abs(L1 - L2) + 0.12 * (L1 + L2), L1 + L2 - 0.02)
	local a1, a2 = around(v1.Y, v1.Z), around(v2.Y, v2.Z)
	local to = around(y, z)
	local bend = math.sign(wrap(a1 - around(v1.Y + v2.Y, v1.Z + v2.Z)))
	local b1 = to + bend * math.acos(math.clamp((L1 * L1 + D * D - L2 * L2) / (2 * L1 * D), -1, 1))
	local ky, kz = L1 * cos(b1), L1 * sin(b1)
	local b2 = around(D * cos(to) - ky, D * sin(to) - kz)
	local t1 = wrap(b1 - a1)
	local t2 = wrap(b2 - a2 - t1)
	local lean = math.asin(math.clamp(parent.LookVector.Y, -1, 1))
	return CFrame.new(shift * rig.s) * CFrame.Angles(0, 0, roll) * CFrame.Angles(t1, 0, 0), CFrame.Angles(t2, 0, 0), CFrame.Angles(wrap(phi - lean - t1 - t2), 0, 0)
end

-- стойка: вес нынешней растёт, остальных тает
local function blend(rig: Rig, table_: {[string]: {[string]: number}}, act: string, e: number): {[string]: number}
	local P = rig.P
	for f in P do P[f] = 0 end
	rig.act = act
	rig.w[act] = rig.w[act] or 0
	for a, w in rig.w do
		w += ((if a == act then 1 else 0) - w) * e
		if (w < 0.004 and a ~= act) or not table_[a] then rig.w[a] = nil continue end
		rig.w[a] = w
		for f, x in table_[a] do P[f] = (P[f] or 0) + x * w end
	end
	return setmetatable(P, { __index = function() return 0 end }) :: any
end
local function root(rig: Rig, at: CFrame, offset: CFrame?)
	local s = rig.s
	local rest = CFrame.new(rig.spec.root / rig.spec.u * s)
	put(rig, "Root", rest:Inverse() * (offset or CFrame.identity) * CFrame.new(at.Position * s) * at.Rotation)
end

---------------------------------------------------------------- четыре лапы: лиса, хаски, медведь
-- y — высота тела; pitch — весь корпус; front/back — сдвиг ступней вперёд-назад; wide — шире;
-- free — передние лапы не на земле, а висят: f1, f2, f3 — их углы; coil — свернулся, поворот шеи и хвоста вбок
local QUAD: {[string]: {[string]: number}} = {
	idle = {},
	alert = { neck = 9, head = -5, ear = -12, tail = -12, y = 0.04 },
	sniff = { neck = -44, head = -8, chest = -8, y = -0.3, ear = 6, tail = 4, front = -0.25 },
	eat = { neck = -46, head = -20, chest = -19, y = -0.75, ear = 14, tail = -6, front = -0.45, wide = 0.12 },
	stalk = { y = -0.7, chest = -3, neck = -20, head = 17, ear = 8, tail = -10, tail2 = -14, jaw = -4 },
	run = { neck = -8, head = 5, ear = 14, tail = -14, jaw = -9 },
	snarl = { y = -0.18, neck = -13, head = 9, jaw = -25, ear = -14, tail = -26, tail2 = -10, chest = -3, front = -0.15, wide = 0.1 },
	crouch = { y = -1.0, pitch = -5, chest = -4, neck = -14, head = 22, jaw = -10, ear = 30, tail = -28, back = -0.25, front = -0.3 },
	fear = { y = -0.45, pitch = 7, neck = -16, head = 12, jaw = -12, ear = 32, tail = 26, tail2 = 14, front = -0.45, back = -0.3, wide = 0.1 },
	howl = { pitch = 4, chest = 5, neck = 24, head = 36, jaw = -16, ear = 26, tail = 6, front = 0.1 },
	sit = { pitch = 33, y = -0.86, hips = 8, back = -0.85, front = -0.02, neck = -16, head = -10, wide = 0.12, tail = -46, tail2 = 6 },
	beg = { pitch = 52, y = -0.55, hips = 4, back = -1.0, neck = -20, head = -18, free = 1, f1 = -8, f2 = 62, f3 = -48, tail = -62, wide = 0.12, ear = -8 },
	bow = { y = -0.85, pitch = -17, chest = -5, front = -1.0, back = 0.1, neck = 26, head = 6, jaw = -12, tail = -32, tail2 = -10, wide = 0.14, ear = -6 },
	lie = { y = -2.1, front = -0.95, back = -0.75, wide = 0.22, chest = 3, neck = 4, head = -6, tail = 8 },
	sleep = { y = -2.22, front = -0.8, back = -0.85, wide = 0.2, neck = -42, head = 12, coil = 1, tail = 6, ear = 20 },
	stand = { pitch = 68, y = 1.15, hips = 4, back = -1.2, neck = -34, head = -26, free = 1, f1 = 22, f2 = 34, f3 = -30, wide = 0.16, jaw = -6, tail = -58 },
}
local QUAD_DO = { bite = 0.42, leap = 0.66, flinch = 0.4, land = 0.5, dive = 1.7, dig = 1.6, shake = 0.9, swipe = 0.85, roar = 1.7, bark = 0.34, yawn = 1.8, start = 0.5 }
-- at — скорость, stride — путь за полный цикл, duty — доля цикла, когда лапа на земле
local GAIT = {
	{ at = 3.5, stride = 4.6, duty = 0.62, BackL = 0, FrontL = 0.25, BackR = 0.5, FrontR = 0.75, lift = 0.45, g = 0 },
	{ at = 10, stride = 7.4, duty = 0.4, BackL = 0, FrontL = 0.5, BackR = 0.5, FrontR = 1.0, lift = 0.75, g = 0 },
	{ at = 21, stride = 13.6, duty = 0.23, BackL = 0, BackR = 0.12, FrontR = 1.45, FrontL = 0.57, lift = 1.05, g = 1 },
}
local function gaitAt(G: any, v: number): {[string]: number}
	local out: {[string]: number} = {}
	local i = 1
	while i < #G - 1 and v >= G[i + 1].at do i += 1 end
	local a, b = G[i], G[i + 1]
	local t = math.clamp((v - a.at) / (b.at - a.at), 0, 1)
	for k, x in a do out[k] = x + (b[k] - x) * t end
	return out
end

local function quad(rig: Rig, dt: number, i: Input, offset: CFrame?)
	local spec = rig.spec
	local now = rig.now + rig.seed
	local e = 1 - math.exp(-dt * (if spec.heavy then 6 else 9))
	local v, av = rig.v, math.abs(rig.v)
	local act = if QUAD[i.act] then i.act else "idle"
	local P = blend(rig, spec.stance or QUAD, act, e)
	if spec.low then P.y *= spec.low; P.back *= spec.low; P.front *= spec.low end -- заяц и так сидит пригнувшись
	local w = rig.w
	local down = math.max(w.sleep or 0, w.lie or 0)

	local g = gaitAt(spec.gait or GAIT, av)
	local step = math.clamp(math.max(av / 1.6, math.abs(rig.turn) * 0.5), 0, 1) * (1 - down)
	rig.k += (step - rig.k) * e
	local k, gal = rig.k, g.g
	local stride = math.max(g.stride * (spec.stride or 1) * math.clamp(av / 3, 0.35, 1), 0.5)
	rig.p = (rig.p + (if av > 0.4 then v / stride else math.abs(rig.turn) * 0.35) * dt) % 1
	local p = rig.p
	local reach = stride * g.duty -- путь ступни в опоре
	local T = p * 2 * pi

	-- корпус в такт: рысь и шаг пружинят дважды за цикл, в галопе спина гнётся и разгибается
	local jump = spec.hop or 0 -- заяц: толкнулся задними, летит, приземлился на передние
	local curl = cos(T - 0.9 * 2 * pi) * gal * k
	local rock = cos(T - 0.2 * 2 * pi) * gal * k * (spec.rock or 1)
	local still = 1 - k
	local slow = if spec.heavy then 0.65 else 1
	local breath = sin(now * 2.1 * slow * (1 - 0.4 * down)) * still * (1 + 1.2 * down)
	local y = P.y + 0.13 * k * cos(2 * T - 0.8 * 2 * pi) * (0.45 + 0.75 * gal) - 0.12 * k + 0.03 * breath
		+ jump * k * (bump(p, 0.1, 0.32, 0.36, 0.58) + 0.35 * bump(p, 0.62, 0.8, 0.84, 1)) * math.clamp(av / 30, 0.35, 1)
	local pitch = P.pitch + 5 * rock
	local chest = P.chest - 9 * curl + 0.8 * breath
	local hips = P.hips + 13 * curl
	local waddle = if spec.heavy then 3.2 else 1.6
	local roll = math.clamp(-rig.turn * 5, -14, 14) * math.min(1, av / 8) + waddle * sin(T) * k * (1 - gal) + 1.2 * sin(now * 0.45) * still * (1 - down)
	local bend = math.clamp(rig.turn * 7, -20, 20)
	local swayX = (0.06 * sin(now * 0.45) * still + (if spec.heavy then 0.1 * sin(T) * k * (1 - gal) else 0)) * (1 - down)
	local neck = P.neck - 0.55 * (5 * rock - 9 * curl) + 1.5 * sin(2 * T) * k * (1 - gal) - 1.2 * breath
	local head = P.head - 0.3 * (5 * rock - 9 * curl) + 0.8 * breath
	local jaw = P.jaw - (if act == "run" then 5 * (0.5 + 0.5 * sin(2 * T)) * k else 0)
	local ear = P.ear + 12 * gal * k
	local tail = P.tail - 26 * gal * k - 5 * sin(2 * T) * k
	local tail2 = P.tail2 - 8 * gal * k + 5 * sin(2 * T - 1.2) * k
	local happy = (w.bow or 0) + (w.beg or 0) + 0.6 * (w.sit or 0)
	local wag = (9 * sin(T) * k + 5 * sin(now * 1.2) * still * (1 - down)) * (1 - 0.7 * (w.stalk or 0)) + 26 * sin(now * 13) * math.min(happy, 1)
	local coil = P.coil
	local forward, air, lay = 0, 0, 0 -- вперёд всем телом; лапы не на земле; лапы как у мёртвого
	local side = 0
	local free, f1, f2, f3 = P.free, P.f1, P.f2, P.f3
	local hitL, hitR = 0, 0 -- отдельный взмах левой и правой лапой
	local scrape = 0

	if act == "sniff" or act == "eat" then
		head += (if act == "eat" then 7 else 3.5) * sin(now * (if act == "eat" then 9 else 6.5))
		jaw -= if act == "eat" then 9 + 9 * sin(now * 9 + 1) else 0
		side = 9 * sin(now * 0.9)
	elseif act == "snarl" or act == "crouch" or act == "fear" then
		jaw += 2.5 * sin(now * 31) * (w.snarl or 0); head += 0.7 * sin(now * 27)
	elseif act == "howl" then
		neck += 2.5 * sin(now * 1.7); jaw += 1.5 * sin(now * 13)
	elseif act == "beg" then
		f1 += 9 * sin(now * 9); head += 4 * sin(now * 3)
	elseif act == "stand" then
		side = 8 * sin(now * 1.1); f1 += 5 * sin(now * 1.6)
	elseif act == "bow" then
		y += 0.12 * sin(now * 8); side = 10 * sin(now * 2.4)
	end
	local twitch = math.max(0, sin(now * 0.83) * sin(now * 1.71) - 0.72) * 60 * still

	-- разовое движение
	local air1, air2 = 0, 0
	if rig.doing then
		rig.doT += dt
		local len = (QUAD_DO :: any)[rig.doing] or 0.5
		local t = rig.doT / len
		if t >= 1 then rig.doing = nil
		elseif rig.doing == "bite" then
			-- замах с открытой пастью, рывок вперёд, челюсти щёлкают
			local wind, snap = bump(t, 0, 0.25, 0.32, 0.45), bump(t, 0.28, 0.45, 0.6, 1)
			jaw += (-34 - P.jaw) * math.max(wind, bump(t, 0.1, 0.2, 0.38, 0.47)) + (2 - P.jaw) * bump(t, 0.4, 0.47, 0.7, 1)
			neck += 13 * wind - 17 * snap; head += 6 * wind + 9 * snap; side += 12 * bump(t, 0.45, 0.6, 0.75, 1)
			forward += -0.3 * wind + 0.75 * snap; y -= 0.15 * snap; ear += 24 * bump(t, 0, 0.2, 0.7, 1)
		elseif rig.doing == "leap" then
			-- присел, вытянулся в воздухе передними лапами вперёд, приземлился
			local down_, fly, land = bump(t, 0, 0.14, 0.18, 0.3), bump(t, 0.16, 0.32, 0.6, 0.8), bump(t, 0.7, 0.84, 0.88, 1)
			local up = math.clamp((t - 0.18) / 0.6, 0, 1)
			y += -0.8 * down_ + 1.5 * 4 * up * (1 - up) - 0.55 * land
			pitch += (18 - 34 * up) * fly; chest += 5 * fly; hips -= 9 * fly
			neck += -8 * fly; ear += 26 * bump(t, 0, 0.2, 0.8, 1); tail -= 24 * fly
			air = fly; air1, air2 = 1.5, 1.9
		elseif rig.doing == "dive" then
			-- мышкование: присел, свечкой вверх, носом в снег, задние лапы торчат и болтаются
			local down_, fly = bump(t, 0, 0.12, 0.15, 0.22), bump(t, 0.15, 0.22, 0.4, 0.46)
			local up = math.clamp((t - 0.15) / 0.29, 0, 1)
			local stuck = bump(t, 0.36, 0.43, 0.76, 0.92)
			y += -0.9 * down_ + 3.6 * 4 * up * (1 - up) - 0.35 * stuck
			pitch += 34 * bump(t, 0.13, 0.2, 0.24, 0.34) - 62 * bump(t, 0.28, 0.42, 0.76, 0.94)
			hips -= 14 * stuck; neck -= 24 * bump(t, 0.28, 0.42, 0.76, 0.92); head -= 16 * bump(t, 0.28, 0.42, 0.76, 0.92)
			ear += 26 * stuck; tail -= 26 * bump(t, 0.2, 0.36, 0.7, 0.9); wag += 30 * sin(now * 17) * stuck; roll += 7 * sin(now * 12) * stuck
			air = math.max(fly, stuck * 0.9); air1, air2 = 0.5, 0.9
			forward += 0.7 * smooth(up) * (1 - smooth((t - 0.8) / 0.2))
		elseif rig.doing == "dig" then
			local h = bump(t, 0, 0.12, 0.86, 1)
			y -= 0.5 * h; pitch -= 13 * h; neck -= 24 * h; head -= 6 * h; tail -= 24 * h; wag += 14 * sin(now * 15) * h; scrape = h
		elseif rig.doing == "shake" then
			local h = bump(t, 0, 0.12, 0.7, 1)
			roll += 11 * sin(rig.doT * 42) * h; side += 16 * sin(rig.doT * 42 + 0.9) * h; wag += 26 * sin(rig.doT * 42 - 1.4) * h; ear += 24 * sin(rig.doT * 42) * h; y -= 0.15 * h
		elseif rig.doing == "swipe" then
			-- привстал и ударил правой лапой сверху
			local wind, hit = bump(t, 0, 0.34, 0.42, 0.6), bump(t, 0.4, 0.56, 0.7, 1)
			pitch += 24 * wind - 5 * hit; y += 0.42 * wind - 0.25 * hit; hitR = math.max(wind, hit * 0.9)
			f1 = 88 * wind + 20 * hit; f2 = 26 * wind + 4 * hit; f3 = 30 * wind - 20 * hit
			jaw -= 28 * math.max(wind, hit); neck -= 6 * wind; side += -14 * wind + 22 * hit; forward += 0.7 * hit; ear += 20 * wind; roll += 7 * wind - 8 * hit
		elseif rig.doing == "roar" then
			local h = bump(t, 0, 0.18, 0.78, 1)
			neck += 12 * h - 16 * bump(t, 0.12, 0.24, 0.7, 0.95); head += 9 * h; jaw -= 34 * bump(t, 0.1, 0.22, 0.76, 0.95) + 2 * sin(now * 37) * h; ear += 26 * h; chest += 4 * h
			side += 9 * sin(rig.doT * 5) * h; y -= 0.12 * h
		elseif rig.doing == "bark" then
			local h = bump(t, 0, 0.25, 0.45, 1)
			head += 13 * h; neck += 5 * h; jaw -= 26 * bump(t, 0.05, 0.25, 0.4, 0.75); forward += 0.18 * h; chest += 3 * h; y += 0.06 * h
		elseif rig.doing == "yawn" then
			local h = bump(t, 0, 0.35, 0.65, 1)
			head += 20 * h; neck += 6 * h; jaw -= 36 * h; ear += 26 * h; y -= 0.2 * h; forward -= 0.25 * h
		elseif rig.doing == "start" then
			local h = bump(t, 0, 0.2, 0.35, 1)
			y += 0.55 * h; neck += 16 * h; head -= 8 * h; ear -= 16 * h; tail -= 20 * h; air = bump(t, 0.05, 0.2, 0.3, 0.5) * 0.6; air1, air2 = 0.3, 0.3
		elseif rig.doing == "flinch" then
			local h = bump(t, 0, 0.16, 0.25, 1)
			y -= 0.35 * h; side += 26 * h; roll += 9 * h; neck -= 10 * h; head += 12 * h; jaw -= 20 * h; ear += 30 * h; tail += 22 * h; forward -= 0.25 * h
		elseif rig.doing == "land" then
			local h = bump(t, 0, 0.15, 0.3, 0.6)
			y -= 0.7 * h; pitch -= 13 * h; neck -= 16 * h; roll += 9 * sin(t * 40) * bump(t, 0.45, 0.55, 0.8, 1)
		end
	end

	-- хромота: левая передняя бережётся, корпус ныряет, пока на ней опора
	local limp = rig.limp * (1 - air)
	if limp > 0.01 then
		local u = (p - g.FrontL) % 1
		local hurt = limp * bump(u, 0, g.duty * 0.4, g.duty * 0.6, g.duty) * k
		y -= 0.2 * hurt; neck += 9 * hurt - 5 * limp; tail += 12 * limp; roll -= 3 * hurt
	end

	-- мёртвый: падает на бок, лапы обмякают
	local dead = 0
	if i.dead then
		rig.deadT = (rig.deadT or 0) + dt
		local t = rig.deadT :: number
		dead = smooth(t / (if spec.heavy then 0.7 else 0.45))
		y = y * (1 - dead) + spec.dead * smooth((t - 0.06) / (if spec.heavy then 0.62 else 0.42)) + 0.5 * bump(t, 0, 0.12, 0.14, 0.32) + 0.12 * bump(t, 0.6, 0.67, 0.68, 0.8)
		local soft = 1 - dead
		pitch *= soft; hips = hips * soft - 5 * dead; chest = chest * soft + 4 * dead; roll = roll * soft + 87 * dead
		neck = neck * soft - 12 * dead; head = head * soft + 5 * dead; jaw = jaw * soft - 15 * dead; ear = ear * soft + 18 * dead
		tail = tail * soft + 6 * dead; tail2 *= soft; wag *= soft; side *= soft; bend *= soft; twitch = 0; swayX *= soft; coil *= soft; free *= soft; hitR *= soft
		lay = dead
	end

	-- взгляд: шея и голова пополам, поворот тела сами догоняют
	local see = 1 - 0.65 * gal * k - 0.9 * (w.sleep or 0)
	local ly, lp = rig.look.Y * see, rig.look.X * see

	local at = spec.root / spec.u
	local body = CFrame.new(swayX, at.Y + y, at.Z - forward) * rot(pitch, 0, roll)
	local hipsT, chestT = rot(hips, -bend * 0.6 - 16 * coil), rot(chest, bend * 0.6 + 16 * coil)
	local s = rig.s
	local hipsW = body * CFrame.new(rig.rest.Hips / s) * hipsT
	local chestW = body * CFrame.new(rig.rest.Chest / s) * chestT
	root(rig, body, offset)
	put(rig, "Hips", hipsT)
	put(rig, "Chest", chestT)
	put(rig, "Neck", rot(neck + lp * 0.4, ly * 0.5 + bend * 0.5 + side * 0.5 + 58 * coil, -roll * 0.5 * (1 - dead)))
	put(rig, "Head", rot(head + lp * 0.6, ly * 0.5 + bend * 0.4 + side * 0.5 + 34 * coil, -roll * 0.3 * (1 - dead) + 12 * coil))
	put(rig, "Jaw", rot(math.clamp(jaw, -38, 0)))
	put(rig, "EarL", rot(ear + twitch))
	put(rig, "EarR", rot(ear + twitch * 0.2))
	put(rig, "Tail1", rot(tail, wag - bend * 0.5 - 62 * coil))
	put(rig, "Tail2", rot(tail2, wag * 1.2 - bend * 0.4 - 66 * coil))

	for _, leg in rig.legs do
		local n = leg.name
		if lay > 0.02 then
			-- без опоры: лапы вытянуты и чуть согнуты, у каждой свой угол, последний раз дёргаются
			local t = rig.deadT :: number
			local kick = 14 * sin(t * 19 + leg.side) * math.exp(-t * 3.2)
			local a = if leg.front then { 6 + leg.side * 9, -20, -22 } else { -4 + leg.side * 8, 10, -12 }
			for j = 1, 3 do
				local b = rig.bones[n .. j]
				local A = rig.base[n .. j]
				local now_ = if A then A * b.Transform * A:Inverse() else b.Transform
				put(rig, n .. j, now_:Lerp(rot(a[j] + kick * (if j == 1 then 1 else 0.6)), math.min(1, dt * 14)))
			end
			continue
		end
		local u = (p - g[n]) % 1
		local dz, up, phi
		if u < g.duty then
			local q = u / g.duty
			dz = (q - 0.5) * reach; up = 0
			phi = (if leg.front then 24 - 58 * q else 16 - 46 * q) * math.min(1, reach / 2.4)
		else
			local q = (u - g.duty) / (1 - g.duty)
			dz = (0.5 - smooth(q)) * reach
			up = g.lift * sin(pi * q) ^ 1.2
			local a, b = if leg.front then -34 else -30, if leg.front then 24 else 16
			phi = (a + (b - a) * smooth(q)) * math.min(1, reach / 2.4) - (if leg.front then 62 else 44) * sin(pi * q) ^ 1.3 * (0.45 + 0.55 * math.min(1, av / 14))
		end
		if av < 0.4 then dz = 0 end
		if spec.heavy then phi *= 0.55 end -- медведь ступает всей ступнёй
		if spec.flat and not leg.front then phi = math.min(0, phi * 1.2) end -- у зайца длинная стопа: пятка только вверх
		local limpK = if n == "FrontL" then limp else 0
		dz *= k * (1 - 0.45 * limpK); up = up * k + 0.12 * limpK * (1 - k); phi *= k
		local under = if leg.front then -0.1 else -0.35 -- в галопе задние заносятся под брюхо
		local foot = leg.foot + Vector3.new(leg.side * P.wide, up, dz + under * gal * k + (if leg.front then P.front else P.back))
		if scrape > 0 and leg.front then
			local c = now * 17 + (if leg.side > 0 then pi else 0)
			foot += Vector3.new(-leg.side * 0.18, 0.4 * math.max(0, sin(c)), -0.45 + 0.6 * cos(c)) * scrape; phi -= 26 * scrape
		end
		if air > 0 then
			foot = foot:Lerp(leg.foot + Vector3.new(0, y + (if leg.front then 1.35 else 0.55), if leg.front then -air1 else air2), math.min(air, 1))
			phi = phi * (1 - air) + (if leg.front then 34 else -62) * air
		end
		local A, B_, C_ = solve(rig, leg, if leg.front then chestW else hipsW, foot, rad(phi))
		local hung = if leg.front then math.max(free, if leg.side > 0 then hitR else hitL) else 0
		if hung > 0.01 then
			-- лапа висит у груди или занесена для удара
			A = A:Lerp(rot(f1, 0, leg.side * 5), hung); B_ = B_:Lerp(rot(f2), hung); C_ = C_:Lerp(rot(f3), hung)
		end
		put(rig, n .. "1", A); put(rig, n .. "2", B_); put(rig, n .. "3", C_)
	end
end
for _, k in { "Fox", "Husky", "PolarBear" } do
	SPEC[k].bones = { "Root", "Hips", "Chest", "Neck", "Head", "Jaw", "EarL", "EarR", "Tail1", "Tail2", "FrontL1", "FrontL2", "FrontL3", "FrontR1", "FrontR2", "FrontR3", "BackL1", "BackL2", "BackL3", "BackR1", "BackR2", "BackR3" }
end

---------------------------------------------------------------- общее
local BODY: {[string]: (Rig, number, Input, CFrame?) -> ()} = { quad = quad }
local DOES: {[string]: {[string]: number}} = { quad = QUAD_DO }
---------------------------------------------------------------- две ноги: йети и ледяной голем
-- aL/aR — рука вперёд, sL/sR — в сторону, eL/eR — локоть, hL/hR — кисть; lean — наклон груди (− вперёд); split — одна нога впереди
local BIPED: {[string]: {[string]: number}} = {
	idle = { aL = 4, aR = 4, eL = 14, eR = 14, sL = 4, sR = 4 },
	alert = { lean = 5, neck = 4, head = 3, aL = -4, aR = -4, eL = 20, eR = 20, sL = 12, sR = 12, wide = 0.1 },
	run = { lean = -17, neck = 10, head = 8, eL = 34, eR = 34, sL = 9, sR = 9, y = -0.18, jaw = -8 },
	roar = { lean = 11, neck = 9, head = 13, jaw = -34, aL = 34, aR = 34, sL = 52, sR = 52, eL = 74, eR = 74, y = -0.12, wide = 0.22 },
	hold = { lean = 4, aL = 58, aR = 58, eL = 42, eR = 42, sL = -7, sR = -7, neck = 2, y = -0.1 },
	guard = { lean = -9, aL = 52, aR = 52, eL = 52, eR = 52, sL = -9, sR = -9, neck = -6, head = 6, y = -0.7, wide = 0.25, jaw = -9 },
	eat = { y = -1.75, pitch = -4, lean = -10, wide = 0.4, feet = -1.5, aL = 34, aR = 44, eL = 96, eR = 108, sL = -12, sR = -14, neck = -9, head = -8 },
	sleep = { y = -1.35, lean = -34, pitch = -8, neck = -24, head = -16, aL = 42, aR = 42, eL = 62, eR = 62, sL = -12, sR = -12, wide = 0.1 },
	fear = { lean = -8, aL = 74, aR = 74, eL = 88, eR = 88, sL = 12, sR = 12, neck = -12, y = -0.5 },
	push = { lean = -24, aL = 74, aR = 74, eL = 16, eR = 16, neck = 16, head = 10, split = 0.9, y = -0.3 },
}
local BIPED_DO = { throw = 1.5, slam = 1.15, swipe = 0.8, flinch = 0.45, wave = 1.9, beat = 1.5, wake = 1.4, grab = 0.8, stomp = 1.0, scratch = 1.8 }
local STEPS = {
	{ at = 2.5, stride = 3.6, duty = 0.64, LegL = 0, LegR = 0.5, lift = 0.4, g = 0 },
	{ at = 11, stride = 8.2, duty = 0.46, LegL = 0, LegR = 0.5, lift = 0.75, g = 0.35 },
	{ at = 32, stride = 16.5, duty = 0.3, LegL = 0, LegR = 0.5, lift = 1.35, g = 1 },
}
local function biped(rig: Rig, dt: number, i: Input, offset: CFrame?)
	local spec = rig.spec
	local now = rig.now + rig.seed
	local stone = spec.stone == true -- камень: без дыхания, движения рывками тяжести
	local e = 1 - math.exp(-dt * (if stone then 5 else 7))
	local v, av = rig.v, math.abs(rig.v)
	local act = if BIPED[i.act] then i.act else "idle"
	local P = blend(rig, BIPED, act, e)
	local w = rig.w
	local down = math.max(w.sleep or 0, w.eat or 0)
	local g = gaitAt(STEPS, av)
	rig.k += (math.clamp(math.max(av / 1.8, math.abs(rig.turn) * 0.7), 0, 1) * (1 - down) - rig.k) * e
	local k, still = rig.k, 1 - rig.k
	local stride = math.max(g.stride * math.clamp(av / 2.5, 0.35, 1), 0.6)
	rig.p = (rig.p + (if av > 0.4 then v / stride else math.abs(rig.turn) * 0.45) * dt) % 1
	local T = rig.p * 2 * pi
	local reach = stride * g.duty
	local breath = if stone then 0.25 * sin(now * 0.8) else sin(now * 1.5 * (1 - 0.35 * (w.sleep or 0)))
	-- вес переносится на опорную ногу, плечи крутятся против таза
	local sway = sin(T - g.duty * pi) * k
	local bob = cos(2 * (T - g.duty * pi)) * k
	local swing = cos(T) * k
	local y = P.y - 0.1 * k - (0.12 + 0.12 * g.g) * bob + 0.02 * breath
	local x = -0.17 * sway * (1 - 0.6 * g.g) + 0.07 * sin(now * 0.5) * still * (1 - down)
	local pitch = P.pitch
	local roll = 3.4 * sway * (1 - 0.5 * g.g) + math.clamp(-rig.turn * 4, -9, 9) * math.min(1, av / 8) + 0.9 * sin(now * 0.5) * still * (1 - down)
	local twist = (8 + 6 * g.g) * swing
	local lean = P.lean + 1.6 * breath + 2.5 * bob * g.g
	local neck = P.neck - 1.1 * breath
	local head = P.head - 0.5 * breath
	local jaw = P.jaw - (if act == "run" then 6 * (0.5 + 0.5 * bob) * k else 0) - (if stone then 0 else 2.2 * math.max(0, breath) * still)
	local side, hroll, forward = 0, 1.5 * sin(now * 0.7) * still, 0
	local arm = (24 + 22 * g.g) * swing * (1 - math.clamp((w.hold or 0) + (w.guard or 0) + (w.push or 0), 0, 1) * 0.85)
	local aL, aR = P.aL + arm + 1.5 * breath, P.aR - arm + 1.5 * breath
	local sL, sR, eL, eR = P.sL + 1.2 * breath, P.sR + 1.2 * breath, P.eL + 10 * math.max(0, swing) * g.g, P.eR + 10 * math.max(0, -swing) * g.g
	local hL, hR = 6 * sin(now * 0.9) * still, 6 * sin(now * 0.8 + 1) * still
	local kickL, kickR = 0, 0
	if stone and w.sleep then eL -= 20 * w.sleep; eR -= 20 * w.sleep; aL -= 6 * w.sleep; aR -= 6 * w.sleep end -- глыба: кулаки лежат на снегу

	if act == "roar" then
		jaw += 2.4 * sin(now * 36); head += 1.2 * sin(now * 23); side = 8 * sin(now * 3.4)
		-- бьёт себя в грудь по очереди
		local b1, b2 = math.max(0, sin(now * 11)), math.max(0, -sin(now * 11))
		sL -= 46 * b1; eL += 34 * b1; sR -= 46 * b2; eR += 34 * b2
	elseif act == "eat" then
		jaw -= 8 + 8 * sin(now * 8); aR += 12 * sin(now * 2.6); eR += 12 * sin(now * 2.6); head += 3 * sin(now * 8); side = 6 * sin(now * 0.8)
	elseif act == "guard" then
		side = 16 * sin(now * 1.2)
	elseif act == "push" then
		y += 0.08 * sin(now * 6)
	end

	if rig.doing then
		rig.doT += dt
		local t = rig.doT / ((BIPED_DO :: any)[rig.doing] or 1)
		if t >= 1 then rig.doing = nil
		elseif rig.doing == "throw" then
			-- нагнулся и зачерпнул, занёс над головой, метнул всем телом (отпускает на 0,66)
			local scoop, wind, go = bump(t, 0, 0.2, 0.3, 0.46), bump(t, 0.32, 0.5, 0.56, 0.68), bump(t, 0.58, 0.68, 0.78, 1)
			y -= 0.62 * scoop + 0.25 * go; lean += -44 * scoop + 24 * wind - 30 * go; neck += 22 * scoop - 6 * wind; twist += 14 * scoop - 34 * wind + 38 * go
			aR += 46 * scoop + 172 * wind + 78 * go; eR += 16 * scoop + 66 * wind - 8 * go; sR += 4 * scoop + 2 * wind; aL += 46 * scoop + 52 * wind - 34 * go; sL += 8 * wind
			jaw -= 20 * go; forward += 0.45 * go - 0.2 * wind
		elseif rig.doing == "slam" then
			-- два кулака над головой и об землю (удар на 0,55)
			local up, hit = bump(t, 0, 0.34, 0.44, 0.56), bump(t, 0.45, 0.56, 0.72, 1)
			lean += 20 * up - 46 * hit; y += 0.15 * up - 0.95 * hit; aL += 158 * up + 62 * hit; aR += 158 * up + 62 * hit; eL += 34 * up - 10 * hit; eR += 34 * up - 10 * hit
			sL += -6 * up; sR += -6 * up; neck += 6 * up + 22 * hit; jaw -= 32 * math.max(up, hit); forward += 0.3 * hit
		elseif rig.doing == "swipe" then
			local wind, hit = bump(t, 0, 0.32, 0.4, 0.56), bump(t, 0.4, 0.56, 0.72, 1)
			twist += -40 * wind + 44 * hit; aR += 58 * wind + 74 * hit; sR += 66 * wind - 34 * hit; eR += 26 * wind + 6 * hit; lean -= 12 * hit; jaw -= 26 * math.max(wind, hit); forward += 0.5 * hit; y -= 0.3 * hit
		elseif rig.doing == "grab" then
			local h = bump(t, 0, 0.3, 0.6, 1)
			lean -= 38 * h; y -= 0.6 * h; aL += 62 * h; aR += 62 * h; eL += 10 * h; eR += 10 * h; sL -= 6 * h; sR -= 6 * h; neck += 20 * h; jaw -= 22 * h; forward += 0.5 * h
		elseif rig.doing == "wave" then
			local h = bump(t, 0, 0.15, 0.85, 1)
			aR += 22 * h; sR += 126 * h; eR += (14 + 26 * sin(now * 10)) * h; head += 5 * h; side += 8 * h; jaw -= 14 * h; hroll += 8 * h
		elseif rig.doing == "beat" then
			local h = bump(t, 0, 0.12, 0.86, 1)
			local b1, b2 = math.max(0, sin(now * 13)), math.max(0, -sin(now * 13))
			lean += 9 * h; aL += (44 - 6 * b1) * h; aR += (44 - 6 * b2) * h; sL += (34 - 44 * b1) * h; sR += (34 - 44 * b2) * h; eL += (74 + 22 * b1) * h; eR += (74 + 22 * b2) * h; jaw -= 24 * h; head += 9 * h
		elseif rig.doing == "scratch" then
			local h = bump(t, 0, 0.18, 0.8, 1)
			aL += 34 * h; sL += 38 * h; eL += (112 + 9 * sin(now * 19)) * h; hroll -= 14 * h; side += 12 * h
		elseif rig.doing == "wake" then
			-- камни расходятся: потянулся, стряхнул снег
			local h = bump(t, 0.05, 0.4, 0.66, 1)
			lean += 16 * h; aL += 20 * h; aR += 20 * h; sL += 62 * h; sR += 62 * h; eL += 50 * h; eR += 50 * h; head += 14 * h; jaw -= 30 * h; roll += 5 * sin(rig.doT * 30) * h
		elseif rig.doing == "stomp" then
			local up, hit = bump(t, 0, 0.36, 0.46, 0.56), bump(t, 0.5, 0.57, 0.7, 1)
			kickR = up; roll -= 9 * up; x -= 0.35 * up; y += 0.1 * up - 0.35 * hit; lean -= 12 * hit; sL += 30 * up; sR += 30 * up; jaw -= 24 * hit
		elseif rig.doing == "flinch" then
			local h = bump(t, 0, 0.16, 0.25, 1)
			lean += 14 * h; twist += 20 * h; y -= 0.3 * h; sL += 26 * h; sR += 26 * h; eL += 30 * h; eR += 30 * h; jaw -= 22 * h; forward -= 0.35 * h; head -= 10 * h
		end
	end

	local dead = 0
	if i.dead then
		-- подкосились колени, рухнул на спину
		rig.deadT = (rig.deadT or 0) + dt
		local t = rig.deadT :: number
		local knees, fell = smooth(t / 0.4), smooth((t - 0.25) / 0.6)
		dead = fell
		local soft = 1 - fell
		y = y * soft - 0.9 * knees * soft + spec.dead * fell + 0.2 * bump(t, 0.82, 0.9, 0.92, 1.05)
		pitch = pitch * soft + 86 * fell; lean = lean * soft - 12 * knees * soft + 5 * fell; roll *= soft; twist *= soft; neck = neck * soft - 14 * fell; head = head * soft - 8 * fell; jaw = jaw * soft - 18 * fell; side *= soft; x *= soft
		aL = aL * soft - 12 * fell; aR = aR * soft + 34 * fell; sL = sL * soft + 58 * fell; sR = sR * soft + 40 * fell; eL = eL * soft + 14 * fell; eR = eR * soft + 30 * fell; forward = forward * soft - 1.4 * fell
	end

	local ly, lp = rig.look.Y * (1 - 0.85 * (w.sleep or 0)), rig.look.X * (1 - 0.85 * (w.sleep or 0))
	local at, s = spec.root / spec.u, rig.s
	local body = CFrame.new(x, at.Y + y, at.Z - forward) * rot(pitch, 0, roll)
	local hipsT, chestT = rot(0, -twist * 0.5), rot(lean, twist + ly * 0.25)
	local hipsW = body * CFrame.new(rig.rest.Hips / s) * hipsT
	root(rig, body, offset)
	put(rig, "Hips", hipsT); put(rig, "Chest", chestT)
	put(rig, "Neck", rot(neck + lp * 0.4, ly * 0.35 - twist * 0.5 + side * 0.5, -roll * 0.5 * (1 - dead)))
	put(rig, "Head", rot(head + lp * 0.6, ly * 0.4 - twist * 0.3 + side * 0.5, -roll * 0.4 * (1 - dead) + hroll))
	put(rig, "Jaw", rot(math.clamp(jaw, -38, 0)))
	put(rig, "ArmL1", rot(aL, 0, -sL)); put(rig, "ArmL2", rot(eL)); put(rig, "ArmL3", rot(hL + eL * 0.12))
	put(rig, "ArmR1", rot(aR, 0, sR)); put(rig, "ArmR2", rot(eR)); put(rig, "ArmR3", rot(hR + eR * 0.12))
	for _, leg in rig.legs do
		local n = leg.name
		if dead > 0.02 then
			local a = { 26 + leg.side * 9, -34 + leg.side * 12, 6 }
			for j = 1, 3 do put(rig, n .. j, rot(a[j] * dead, 0, if j == 1 then leg.side * 9 * dead else 0)) end
			continue
		end
		local u = (rig.p - g[n]) % 1
		local dz, up, phi
		if u < g.duty then
			local q = u / g.duty
			dz = (q - 0.5) * reach; up = 0; phi = (14 - 34 * q) * math.min(1, reach / 3)
		else
			local q = (u - g.duty) / (1 - g.duty)
			dz = (0.5 - smooth(q)) * reach; up = g.lift * sin(pi * q) ^ 1.2
			phi = (-20 + 34 * smooth(q)) * math.min(1, reach / 3) - 34 * sin(pi * q) ^ 1.3 * (0.4 + 0.6 * g.g)
		end
		if av < 0.4 then dz = 0 end
		local lift = if leg.side > 0 then kickR else kickL
		local foot = leg.foot + Vector3.new(leg.side * (P.wide + 0.1 * lift), up * k + 1.5 * lift, dz * k + P.feet - 0.5 * lift + P.split * leg.side * 0.8)
		local A, B_, C_ = solve(rig, leg, hipsW, foot, rad(phi * k + (if P.feet < -0.2 then -P.feet * 24 else 0) - 14 * lift))
		put(rig, n .. "1", A); put(rig, n .. "2", B_); put(rig, n .. "3", C_)
	end
end

---------------------------------------------------------------- тюлень: ползёт волной, скользит на брюхе
local SEAL: {[string]: {[string]: number}} = {
	idle = { chest = 4, neck = 4 },
	alert = { chest = 17, neck = 14, head = -12, y = 0, tail = -8 },
	sleep = { chest = -5, neck = -14, head = 4, y = -0.05, roll = 8 },
	bark = { chest = 21, neck = 16, head = 6, tail = -14, y = 0.02 },
	slide = { chest = -4, neck = 12, head = -4, flip = -46, tail = -4, y = -0.08 },
	belly = { roll = 158, y = 0.35, neck = 10, head = 8, flip = 22, tail = 10 },
	fear = { chest = -5, neck = -10, y = -0.1, flip = -20 },
}
local SEAL_DO = { clap = 1.5, bark = 0.42, flinch = 0.4, nod = 0.9, slap = 1.0, toss = 0.8, yawn = 1.8 }
local function seal(rig: Rig, dt: number, i: Input, offset: CFrame?)
	local spec = rig.spec
	local now = rig.now + rig.seed
	local e = 1 - math.exp(-dt * 6)
	local act = if SEAL[i.act] then i.act else "idle"
	local P = blend(rig, SEAL, act, e)
	local w = rig.w
	local av = math.abs(rig.v)
	local slide = w.slide or 0
	rig.k += (math.clamp(math.max(av / 1.5, math.abs(rig.turn) * 0.6), 0, 1) - rig.k) * e
	local k, still = rig.k * (1 - slide), 1 - rig.k
	local stride = 2.6 * math.clamp(av / 3, 0.5, 1.5)
	rig.p = (rig.p + (math.max(av / stride, math.abs(rig.turn) * 0.3)) * dt * (1 - slide)) % 1
	local T = rig.p * 2 * pi
	local slow = 1 - 0.45 * (w.sleep or 0)
	local breath = sin(now * 1.7 * slow) * still
	-- грудь поднялась на ластах и упала вперёд, зад подтянулся следом
	local y = P.y + 0.3 * math.max(0, sin(T)) * k + 0.02 * breath
	local forward = 0.2 * sin(T + 0.9) * k
	local chest = P.chest + 15 * sin(T) * k + 1.4 * breath
	local hips = -9 * sin(T - 1.3) * k + 0.8 * breath
	local neck = P.neck - 9 * sin(T - 0.5) * k - breath
	local head = P.head - 3 * sin(T) * k
	local tail = P.tail + 14 * sin(T - 2.1) * k + 3 * sin(now * 0.8) * still
	local tail2 = 18 * sin(T - 2.8) * k + 7 * sin(now * 1.3) * still - 6 * sin(now * 9) * slide
	local sweep = P.flip + 26 * cos(T) * k + 4 * sin(now * 0.9) * still -- + вперёд
	local press = -13 * math.max(0, sin(T)) * k
	local roll = P.roll + math.clamp(-rig.turn * 6, -16, 16) * math.min(1, av / 5) + 1.2 * sin(now * 0.4) * still
	local jaw, side, wave = 0, 0, 0
	local upL, upR = press, press
	if act == "bark" then
		local b = math.max(0, sin(now * 9)) * (0.5 + 0.5 * (if sin(now * 1.4) > -0.3 then 1 else 0))
		jaw -= 26 * b; head += 9 * b; side = 9 * sin(now * 1.2)
	elseif act == "belly" then
		wave = 14 * sin(now * 4); sweep += 12 * sin(now * 4)
	end
	if rig.doing then
		rig.doT += dt
		local t = rig.doT / ((SEAL_DO :: any)[rig.doing] or 1)
		if t >= 1 then rig.doing = nil
		elseif rig.doing == "clap" then
			-- встал на грудь и хлопает ластами перед собой
			local h = bump(t, 0, 0.15, 0.86, 1)
			chest += 24 * h; neck += 9 * h; head -= 3 * h; y += 0.06 * h; jaw -= 13 * h; tail -= 16 * h
			local c = 0.5 + 0.5 * sin(rig.doT * 21)
			sweep += (44 + 30 * c) * h; upL -= 8 * h; upR -= 8 * h
		elseif rig.doing == "slap" then
			local h = bump(t, 0, 0.15, 0.8, 1)
			roll += 34 * h; upR += (34 + 34 * sin(rig.doT * 24)) * h
		elseif rig.doing == "bark" then
			local h = bump(t, 0, 0.25, 0.45, 1); jaw -= 28 * h; head += 12 * h; neck += 6 * h; chest += 4 * h
		elseif rig.doing == "toss" then
			-- подбросил рыбу носом
			local d, u = bump(t, 0, 0.3, 0.38, 0.55), bump(t, 0.42, 0.58, 0.7, 1)
			neck += -22 * d + 22 * u; head += -14 * d + 26 * u; chest += -4 * d + 14 * u; jaw -= 14 * u
		elseif rig.doing == "nod" then
			local h = bump(t, 0, 0.1, 0.8, 1); head += 14 * sin(rig.doT * 17) * h; neck += 6 * h
		elseif rig.doing == "yawn" then
			local h = bump(t, 0, 0.35, 0.65, 1); jaw -= 34 * h; head += 16 * h; neck += 8 * h
		elseif rig.doing == "flinch" then
			local h = bump(t, 0, 0.16, 0.25, 1); neck -= 16 * h; side += 24 * h; jaw -= 20 * h; upL += 20 * h; upR += 20 * h
		end
	end
	if i.dead then
		rig.deadT = (rig.deadT or 0) + dt
		local d = smooth((rig.deadT :: number) / 0.6)
		roll = roll * (1 - d) + 96 * d; y = y * (1 - d) + 0.2 * d; chest *= 1 - d; neck = neck * (1 - d) - 8 * d; jaw = jaw * (1 - d) - 14 * d; side *= 1 - d
	end
	local free = 1 - 0.8 * (w.sleep or 0) - 0.6 * (w.belly or 0)
	local ly, lp = rig.look.Y * free, rig.look.X * free
	local bend = math.clamp(rig.turn * 9, -24, 24)
	local at = spec.root / spec.u
	root(rig, CFrame.new(0, at.Y + y, at.Z - forward) * rot(0, 0, roll), offset)
	put(rig, "Hips", rot(hips, -bend * 0.5)); put(rig, "Chest", rot(chest, bend * 0.5 + ly * 0.2))
	put(rig, "Neck", rot(neck + lp * 0.4, ly * 0.4 + side * 0.5 + bend * 0.4, wave * 0.3)); put(rig, "Head", rot(head + lp * 0.6, ly * 0.4 + side * 0.5, -roll * 0.1))
	put(rig, "Jaw", rot(math.clamp(jaw, -36, 0)))
	put(rig, "Tail1", rot(tail, -bend * 0.5 + wave * 0.5)); put(rig, "Tail2", rot(tail2, wave))
	-- ласты: + sweep вперёд, + up вверх
	put(rig, "FlipL1", rot(0, -sweep * 0.7, -upL * 0.7)); put(rig, "FlipL2", rot(0, -sweep * 0.5, -upL * 0.6))
	put(rig, "FlipR1", rot(0, sweep * 0.7, upR * 0.7)); put(rig, "FlipR2", rot(0, sweep * 0.5, upR * 0.6))
end

---------------------------------------------------------------- птицы: ворона и снегирь
-- fold — крылья сложены (0 — летит), stand — ноги стоят на земле, crouch — присела
local BIRD: {[string]: {[string]: number}} = {
	fly = { pitch = -4 }, glide = { pitch = 2, glide = 1 },
	idle = { fold = 1, stand = 1, pitch = 20, neck = 6, head = -20 },
	alert = { fold = 1, stand = 1, pitch = 30, neck = 16, head = -36, y = 0.05 },
	peck = { fold = 1, stand = 1, pitch = -12, neck = -30, head = -20, y = -0.1 },
	sleep = { fold = 1, stand = 1, pitch = 12, neck = -10, head = -10, y = -0.16, tuck = 1 },
	fear = { fold = 0.45, stand = 1, pitch = -6, neck = 8, y = -0.16 },
}
local BIRD_DO = { caw = 0.7, hop = 0.36, preen = 1.8, peck = 0.42, ruffle = 0.8, land = 0.5, flinch = 0.35 }
local function bird(rig: Rig, dt: number, i: Input, offset: CFrame?)
	local spec = rig.spec
	local now = rig.now + rig.seed
	local e = 1 - math.exp(-dt * 11)
	local act = if BIRD[i.act] then i.act else "idle"
	local P = blend(rig, BIRD, act, e)
	local fold, stand = math.clamp(P.fold, 0, 1), P.stand
	local fly = 1 - stand
	local climb = math.clamp((i.air or 0) / 12, -1, 1)
	local rate = spec.flap * (1 + 0.35 * climb) * (1 - 0.92 * P.glide)
	rig.flap += dt * rate * 2 * pi * math.max(fly, 1 - fold)
	local T = rig.flap
	local amp = 34 * (1 + 0.3 * climb) * (1 - P.glide) * (1 - fold)
	local breath = sin(now * 3)
	-- птичья голова: замирает и резко поворачивается
	local beatN = math.floor(now * 1.4)
	local function hash(n: number): number local q = sin(n * 12.9898 + rig.seed) * 43758.5453; return (q - math.floor(q)) * 2 - 1 end
	local q = smooth((now * 1.4 - beatN) / 0.14)
	local jy, jp = (hash(beatN) * q + hash(beatN - 1) * (1 - q)), (hash(beatN + 77) * q + hash(beatN + 76) * (1 - q))
	local y = P.y + fly * (-0.1 * sin(T)) * (amp / 34) + 0.008 * breath * stand
	local pitch = P.pitch + fly * (climb * 22 + 3 * sin(T + 1))
	local roll = fly * math.clamp(-rig.turn * 22, -45, 45)
	local neck = P.neck - fly * climb * 9 + 2 * sin(T) * fly
	local head = P.head - fly * climb * 9 + jp * 9 * stand
	local yaw = jy * (34 * stand + 12 * fly) + rig.look.Y * 0.6 * stand
	local tail, tailY = -6 * climb * fly + 4 * sin(now * 2.2) * stand, 0
	local jaw, forward, open, rollHead = 0, 0, 0, 0
	local walkK = stand * math.clamp(math.abs(rig.v) / 1, 0, 1)
	if walkK > 0.05 then
		-- по земле скачет
		rig.p = (rig.p + dt * math.max(1.6, math.abs(rig.v) / 1.3)) % 1
		local h = sin(rig.p * pi) ^ 0.8 * walkK
		y += 0.34 * h; pitch += 12 * cos(rig.p * pi) * walkK; neck -= 8 * cos(rig.p * pi) * walkK
	end
	if act == "peck" then
		local c = math.max(0, sin(now * 7)); neck -= 16 * c; pitch -= 9 * c; jaw -= 14 * math.max(0, sin(now * 7 + 1.4))
	end
	if rig.doing then
		rig.doT += dt
		local t = rig.doT / ((BIRD_DO :: any)[rig.doing] or 1)
		if t >= 1 then rig.doing = nil
		elseif rig.doing == "caw" then
			local h = bump(t, 0, 0.2, 0.6, 1); neck -= 12 * h; head += 20 * h; pitch -= 12 * h * stand; jaw -= 30 * h; open = 0.16 * h; tail -= 14 * h
		elseif rig.doing == "peck" then
			local h = bump(t, 0, 0.4, 0.5, 1); neck -= 38 * h; pitch -= 24 * h; jaw -= 12 * h
		elseif rig.doing == "hop" then
			local h = sin(t * pi); y += 0.5 * h; open = 0.25 * h
		elseif rig.doing == "preen" then
			local h = bump(t, 0, 0.18, 0.82, 1); yaw = yaw * (1 - h) + 128 * h; neck -= 6 * h; head += (-22 + 8 * sin(now * 16)) * h; open = 0.12 * h
		elseif rig.doing == "ruffle" then
			local h = bump(t, 0, 0.2, 0.7, 1); roll += 9 * sin(rig.doT * 44) * h; open = 0.22 * h; tail -= 8 * h; tailY = 20 * sin(rig.doT * 40) * h
		elseif rig.doing == "land" then
			local h = bump(t, 0, 0.2, 0.4, 1); y -= 0.16 * h; open = 0.6 * h; pitch += 14 * h
		elseif rig.doing == "flinch" then
			local h = bump(t, 0, 0.16, 0.25, 1); roll += 26 * h; open = 0.5 * h; jaw -= 20 * h
		end
	end
	local spin = 0
	if i.dead then
		-- сложилась и падает кувырком
		rig.deadT = (rig.deadT or 0) + dt
		local d = smooth((rig.deadT :: number) / 0.25)
		spin = (rig.deadT :: number) * 520; fold = fold * (1 - d) + 0.35 * d; amp *= 1 - d; jaw = -16 * d
	end
	local at = spec.root / spec.u
	local body = CFrame.new(0, at.Y + y, at.Z - forward) * rot(pitch - spin * (if i.air and i.dead then 1 else 0), 0, roll)
	local s = rig.s
	root(rig, body, offset)
	put(rig, "Hips", CFrame.identity); put(rig, "Chest", rot(1.5 * breath * stand))
	put(rig, "Neck", rot(neck, yaw * 0.45)); put(rig, "Head", rot(head + rig.look.X * 0.4 * stand, yaw * 0.55, jy * 8 * stand + rollHead - 70 * P.tuck * 0.3))
	put(rig, "Jaw", rot(math.clamp(jaw, -34, 0))); put(rig, "Tail1", rot(tail - 12 * fold * stand, tailY - rig.turn * 8 * fly, roll * -0.3))
	local shut = math.clamp(fold - open, 0, 1)
	for side, name in { [-1] = "WingL", [1] = "WingR" } do
		local u1, u2, u3 = amp * sin(T), amp * 0.75 * sin(T - 0.8), amp * 0.8 * sin(T - 1.5)
		local rise = math.max(0, cos(T - 0.4)) * (amp / 34) -- на взмахе вверх крыло поджато
		local lift = 7 * P.glide * (1 - fold)
		put(rig, name .. "1", rot(-shut * spec.wing[4], -side * (shut * spec.wing[1] - 7 * (1 - shut)), side * (u1 + lift + shut * spec.wing[5])))
		put(rig, name .. "2", rot(0, -side * (shut * spec.wing[2] + 13 * rise), side * (u2 - 10 * rise)))
		put(rig, name .. "3", rot(0, -side * (shut * spec.wing[3] + 16 * rise), side * (u3 - 12 * rise + 6 * P.glide * (1 - fold))))
	end
	local hipsW = body * CFrame.new(rig.rest.Hips / s)
	for _, leg in rig.legs do
		local n = leg.name
		local lifted = if walkK > 0.05 then sin(rig.p * pi) * walkK else 0
		local foot = leg.foot + Vector3.new(0, 0.3 * lifted, 0)
		local A, B_, C_ = solve(rig, leg, hipsW, foot, 0)
		local f = math.max(fly, if i.dead then 1 else 0)
		put(rig, n .. "1", A:Lerp(rot(-58), f)); put(rig, n .. "2", B_:Lerp(rot(-20), f)); put(rig, n .. "3", C_:Lerp(rot(-46), f))
	end
end
BODY.biped = biped; BODY.seal = seal; BODY.bird = bird
DOES.biped = BIPED_DO; DOES.seal = SEAL_DO; DOES.bird = BIRD_DO
SPEC.Yeti = { body = "biped", h = 14.4951, root = Vector3.new(0, 4.6, 0.4), B = Vector3.new(-1.98, 0, -0.5), u = 1.333, dead = -2.05 }
SPEC.IceGolem = { body = "biped", h = 13.1013, root = Vector3.new(0, 3.5, 0.2), B = Vector3.new(-1.95, 0, -0.3), u = 1.014, dead = -1.2, stone = true }
SPEC.Seal = { body = "seal", h = 3.4203, root = Vector3.new(0, 1.1, 0.4), u = 1 }
SPEC.Crow = { body = "bird", h = 1.9353, root = Vector3.new(0, 0, 0.1), B = Vector3.new(-0.25, -0.88, 0), u = 1, flap = 2.6, wing = { 54, 20, 12, 0, -5 } }
SPEC.Bird = { body = "bird", h = 0.9766, root = Vector3.new(0, 0.425, 0.05), B = Vector3.new(-0.105, 0, -0.025), u = 0.45, flap = 8, wing = { 54, 20, 12, 0, -5 } }
-- заяц: обе задние сразу, потом передние; тело летит дугой
SPEC.Hare = { body = "quad", h = 3.3702, root = Vector3.new(0, 0.95, 0.35), F = Vector3.new(-0.25, 0, -0.62), B = Vector3.new(-0.5, 0, -0.15), u = 0.275, dead = -1.3, low = 0.35, flat = true, hop = 1.5, rock = 2.6, gait = {
	{ at = 6, stride = 7, duty = 0.3, BackL = 0, BackR = 0.02, FrontL = 0.5, FrontR = 0.54, lift = 0.5, g = 0.5 },
	{ at = 40, stride = 20, duty = 0.15, BackL = 0, BackR = 0.03, FrontL = 0.5, FrontR = 0.58, lift = 1.1, g = 1 },
	{ at = 110, stride = 36, duty = 0.09, BackL = 0, BackR = 0.03, FrontL = 0.48, FrontR = 0.57, lift = 1.5, g = 1 },
} }
local FEET = { "Root", "Hips", "Chest", "Neck", "Head", "Jaw", "LegL1", "LegL2", "LegL3", "LegR1", "LegR2", "LegR3" }
local function with(list: {string}, more: {string}): {string} local o = table.clone(list) for _, x in more do table.insert(o, x) end return o end
SPEC.Yeti.bones = with(FEET, { "ArmL1", "ArmL2", "ArmL3", "ArmR1", "ArmR2", "ArmR3" }); SPEC.IceGolem.bones = SPEC.Yeti.bones
SPEC.Crow.bones = with(FEET, { "Tail1", "WingL1", "WingL2", "WingL3", "WingR1", "WingR2", "WingR3" }); SPEC.Bird.bones = SPEC.Crow.bones
SPEC.Seal.bones = { "Root", "Hips", "Chest", "Neck", "Head", "Jaw", "Tail1", "Tail2", "FlipL1", "FlipL2", "FlipR1", "FlipR2" }
SPEC.Hare.bones = SPEC.Fox.bones
function BeastPose.play(rig: Rig, what: string)
	if DOES[rig.spec.body][what] then rig.doing = what; rig.doT = 0 end
end
-- offset — сдвиг всей картинки относительно Skin в осях земли под зверем (сглаживание движения)
function BeastPose.step(rig: Rig, dt: number, i: Input, offset: CFrame?)
	rig.now += dt
	rig.v += (i.speed / rig.s - rig.v) * (1 - math.exp(-dt * 12))
	rig.turn += (i.turn - rig.turn) * (1 - math.exp(-dt * 7))
	rig.limp += ((if i.limp then 1 else 0) - rig.limp) * (1 - math.exp(-dt * 9))
	local want = if i.look and not i.dead then i.look else Vector3.zero
	rig.look += (want - rig.look) * (1 - math.exp(-dt * 5))
	BODY[rig.spec.body](rig, dt, i, offset)
end

return BeastPose
