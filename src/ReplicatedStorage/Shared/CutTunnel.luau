--!strict
-- Катсцена 12 км, завал в тоннеле. Герои — сами игроки группы (или один игрок).
-- В завале осталась дыра со светом. Самый первый в санях вот-вот чихнёт; сосед успевает зажать ему рот. Пронесло! Сосед хлопает его
-- по макушке — и от хлопка он чихает. Свод закрывает дыру, все сидят серые от пыли. «Boom?» — и камера показывает динамит у дома.
-- Место съёмки постоянное: копия саней перед тоннелем. x вправо, y вверх, z навстречу саням от точки Gate.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Actors = require(Shared:WaitForChild("Actors"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Vfx = require(Shared:WaitForChild("Vfx"))

local A, V, rgb = CFrame.Angles, Vector3.new, Color3.fromRGB
local limbs = Actors.limbs
local M = {}

-- начало каждого кадра
local T1, T2, T3, T4, T5, T6, T7, T8 = 0, 1.9, 3.5, 5.0, 6.45, 9.15, 12.1, 13.7
M.LEN = 15.1
local SNEEZE, PEBBLE, FALL = T5 + 0.05, T5 + 1.05, T5 + 1.35
M.MARKS = { T1, T2, T3, T4, T5, T6, T7, T8 }
local GREY = rgb(150, 146, 142)
local SEATS = { "DriverSeat", "Seat2", "Seat3", "Seat4", "Rail1", "Rail2", "Rail3", "Rail4" }
local SPOTS = { V(0, 0.6, -3.9), V(0, 0.6, -0.3), V(0, 0.6, 3.3), V(0, 0.6, 6.9), V(-2.75, 1.75, 1.5), V(2.75, 1.75, 1.5), V(-2.75, 1.75, 5.1), V(2.75, 1.75, 5.1) }
local HIP = 1.686 -- таз выше сиденья
local GLOW = 1

local function cl(x: number): number return math.clamp(x, 0, 1) end
local function ease(x: number): number x = cl(x); return x * x * (3 - 2 * x) end
local function mix(p: Actors.Pose, q: Actors.Pose, k: number): Actors.Pose
	local o: Actors.Pose = {}
	for n, v in p do o[n] = v:Lerp(q[n] or v, k) end
	for n, v in q do if not p[n] then o[n] = v end end
	return o
end

-- какие камни закрывают дыру: верхние в середине
function M.lid(task: Model): {Model}
	local gate, box = task:GetAttribute("Gate") :: CFrame, task:FindFirstChild("Rubble")
	local list = {}
	for _, b in (if box then box:GetChildren() else {}) :: {Instance} do
		if not b:IsA("Model") or not string.find(b.Name, "^Boulder") then continue end
		local l = gate:PointToObjectSpace((b:GetBoundingBox()).Position)
		if l.Y > 7.5 and l.X > -2 and l.X < 10 then table.insert(list, b) end
	end
	return list
end

---------------------------------------------------------------- позы сидя
local SIT = { LeftHip = { 1.5, 0, -0.1 }, RightHip = { 1.5, 0, 0.1 }, LeftKnee = { -1.35 }, RightKnee = { -1.35 } }
local function sit(more: {[string]: {number}}): Actors.Pose
	local t = table.clone(SIT) :: any
	for k, v in more do t[k] = v end
	return limbs(t)
end
local WHEEL = sit({ LeftShoulder = { 0.85, 0, 0.12 }, RightShoulder = { 0.85, 0, -0.12 }, LeftElbow = { 0.55 }, RightElbow = { 0.55 } })
local REST = sit({ LeftShoulder = { 0.55, 0, -0.05 }, RightShoulder = { 0.55, 0, 0.05 }, LeftElbow = { 0.6 }, RightElbow = { 0.6 } })
local BACK = sit({ LeftShoulder = { 0.9, 0, -0.35 }, RightShoulder = { 0.9, 0, 0.35 }, LeftElbow = { 1.9 }, RightElbow = { 1.9 }, Waist = { 0.42 }, Neck = { 0.8 } })
local MUM = sit({ LeftShoulder = { 1.58, 0, 0.7 }, RightShoulder = { 1.58, 0, -0.7 }, LeftElbow = { 1.7, 0, 0.8 }, RightElbow = { 1.7, 0, -0.8 }, Waist = { 0 }, Neck = { -0.12 } }) -- сам себе зажал рот
local REACH = sit({ LeftShoulder = { 1.62, 0, 0.18 }, RightShoulder = { 1.62, 0, -0.18 }, LeftElbow = { 0.55, 0.5 }, RightElbow = { 0.55, -0.5 }, Waist = { -0.42 }, Neck = { 0.25 } }) -- сосед зажимает рот переднему
local ALARM = sit({ LeftShoulder = { 1.5, 0, -0.35 }, RightShoulder = { 1.5, 0, 0.35 }, LeftElbow = { 1.5 }, RightElbow = { 1.5 }, Waist = { 0.22 }, Neck = { 0.05 } })
local EYES = sit({ LeftShoulder = { 1.7, 0, 0.45 }, RightShoulder = { 1.7, 0, -0.45 }, LeftElbow = { 2.1 }, RightElbow = { 2.1 }, Waist = { -0.1 }, Neck = { -0.25 } })
local PHEW = sit({ LeftShoulder = { 0.25, 0, -0.12 }, RightShoulder = { 0.25, 0, 0.12 }, LeftElbow = { 0.3 }, RightElbow = { 0.3 }, Waist = { -0.28 }, Neck = { -0.3 } })
local WIPE = sit({ LeftShoulder = { 0.3, 0, -0.1 }, RightShoulder = { 1.95, 0, -0.35 }, LeftElbow = { 0.4 }, RightElbow = { 1.9 }, Waist = { 0.12 }, Neck = { 0.1 } })
local PROUD = sit({ LeftShoulder = { 0.35, 0, -0.35 }, RightShoulder = { 0.4, 0, 0.3 }, LeftElbow = { 1 }, RightElbow = { 0.8 }, Waist = { 0.2 }, Neck = { 0.15 } })
local FOLD = sit({ LeftShoulder = { 0.6, 0, -0.35 }, RightShoulder = { 0.6, 0, 0.35 }, LeftElbow = { 0.7 }, RightElbow = { 0.7 }, Waist = { -1.15 }, Neck = { -0.45 } })
local STARE = sit({ LeftShoulder = { 0.6, 0, -0.1 }, RightShoulder = { 0.6, 0, 0.1 }, LeftElbow = { 0.6 }, RightElbow = { 0.6 }, Waist = { 0.12 }, Neck = { 0.5 } })
local DUCK = sit({ LeftShoulder = { 2.7, 0, 0.35 }, RightShoulder = { 2.7, 0, -0.35 }, LeftElbow = { 1.9 }, RightElbow = { 1.9 }, Waist = { -0.55 }, Neck = { -0.5 } })
local HUNCH = sit({ LeftShoulder = { 0.75, 0, 0.3 }, RightShoulder = { 0.75, 0, -0.3 }, LeftElbow = { 2.2 }, RightElbow = { 2.2 }, Waist = { -0.4 }, Neck = { -0.2 } })
local BOOM = sit({ LeftShoulder = { 1.6, 0, -1.25 }, RightShoulder = { 1.6, 0, 1.25 }, LeftElbow = { 0.25 }, RightElbow = { 0.25 }, Waist = { 0.18 }, Neck = { 0.25 } })
local SULK = sit({ LeftShoulder = { 0.5, 0, 0.25 }, RightShoulder = { 0.5, 0, -0.25 }, LeftElbow = { 1.6 }, RightElbow = { 1.6 }, Waist = { 0.02 }, Neck = { -0.05 } })

---------------------------------------------------------------- съёмочная площадка
type Man = { a: Actors.Actor, grey: Actors.Actor?, seat: CFrame, i: number, rail: number, dusty: boolean, seed: number }
function M.build(ctx: any): any
	local S: any = { ctx = ctx, men = {}, fell = {}, lid = M.lid(ctx.task), done = {} }
	local gate: CFrame, box: Folder = ctx.gate, ctx.box
	S.at = function(x: number, y: number, z: number): Vector3 return gate * V(x, y, z) end
	-- копия саней: без седоков, скриптов и крыши
	local real, high = workspace:FindFirstChild("Sled"), 2.4
	local stand = gate * CFrame.new(-3, 0, 28) * A(-math.rad(1), 0, 0)
	if real and real:IsA("Model") then
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
		local skip: {Instance} = { real }
		for _, c in ctx.cast do table.insert(skip, c.char) end
		rp.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(real:GetPivot().Position + V(0, 2, 0), V(0, -12, 0), rp)
		if hit then high = math.clamp(real:GetPivot().Position.Y - hit.Position.Y, 1.6, 3.6) end
		S.base = stand * CFrame.new(0, 0.49 + high, 0)
		local m = ctx.copy(real) :: Model?
		if m then
			for _, n in { "Part_Top" } do local d = m:FindFirstChild(n, true); if d then d:Destroy() end end
			m:PivotTo(S.base); m.Parent = box; S.sled = m
		end
	end
	S.base = S.base or stand * CFrame.new(0, 0.49 + high, 0)
	for i, c in ctx.cast do
		if i > #SEATS then break end
		local a = Actors.make(c.char, c.name, box)
		if not a then continue end
		local d = S.sled and S.sled:FindFirstChild(SEATS[i], true)
		local seat = if d and d:IsA("BasePart") then d.CFrame else S.base * CFrame.new(SPOTS[i]) * (if i > 4 then A(0, if i % 2 == 1 then math.pi / 2 else -math.pi / 2, 0) else CFrame.identity)
		local grey: Actors.Actor? = nil
		if #S.men > 0 or #ctx.cast == 1 then
			grey = Actors.make(c.char, c.name, box)
			if grey then Actors.dust(grey, GREY); Actors.show(grey, false, box) end
		end
		table.insert(S.men, { a = a, grey = grey, seat = seat * CFrame.new(0, HIP, 0), i = i, rail = if i > 4 then (if i % 2 == 1 then -1 else 1) else 0, dusty = false, seed = i * 1.7 })
	end
	S.solo = #S.men <= 1
	-- камни, которые упадут: настоящие спрятаны, падают копии
	for _, b in S.lid do
		local m = ctx.copy(b)
		if m then m.Parent = nil; table.insert(S.fell, { m = m, at = b:GetPivot(), real = b, spin = A(math.random() * 2 - 1, math.random() * 2, math.random() * 2 - 1) }) end
	end
	table.sort(S.fell, function(p, q) return p.at.Position.Y < q.at.Position.Y end)
	-- тёплый свет из дыры
	local function lamp(x: number, y: number, z: number, color: Color3, range: number, power: number): PointLight
		local p = Vfx.ghost(Vector3.one, box); p.CFrame = CFrame.new(S.at(x, y, z))
		local l = Instance.new("PointLight"); l.Color = color; l.Range = range; l.Brightness = power; l.Parent = p
		return l
	end
	S.glow = lamp(4, 13, -17, rgb(255, 196, 110), 32, GLOW)
	-- белый день по ту сторону: виден в дыру, пока её не закроет
	local day = Vfx.ghost(V(16, 16, 16), box); day.Shape = Enum.PartType.Ball; day.Material = Enum.Material.Neon; day.Color = rgb(190, 225, 255); day.Transparency = 0; day.CFrame = CFrame.new(S.at(4, 15, -30))
	S.day = day
	-- чем меньше людей, тем ближе камера
	local rows = math.clamp(#S.men, 1, 4) - 1
	S.face, S.lens = 24.4 + rows * 1.25, 30 + rows * 4.4
	-- шашка у дома: если её унесли или поляна далеко, ставим копию
	local camp = ctx.task:GetAttribute("Camp") :: CFrame?
	if camp then
		local spot = camp * V(3, 0, -6)
		local best, bd = nil, 9
		for _, m in ctx.props() do
			if m:GetAttribute("ItemId") == "Dynamite" and not m:GetAttribute("Holder") then
				local d = (m:GetPivot().Position - spot).Magnitude
				if d < bd then best, bd = m, d end
			end
		end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = ctx.props(); rp.RespectCanCollide = true
		local hit = workspace:Raycast(spot + V(0, 8, 0), V(0, -24, 0), rp)
		if hit then
			S.camp = CFrame.new(hit.Position) * camp.Rotation
			local stock = ReplicatedStorage:FindFirstChild("RoleGear")
			local src = if best then best else stock and stock:FindFirstChild("Hand", true) and (stock :: any):FindFirstChild("Stuntman") and (stock :: any).Stuntman:FindFirstChild("Hand")
			if src then
				local m = ctx.copy(src)
				if m then
					-- стоит на снегу; у вещи в руках «вверх» бывает другим, поэтому выпрямляем
					m:PivotTo(CFrame.new(m:GetPivot().Position))
					local cf, size = m:GetBoundingBox()
					m:PivotTo(S.camp * CFrame.new(0, size.Y / 2 - 0.2, 0) * A(0, 0.5, 0.06) * CFrame.new(cf.Position):ToObjectSpace(m:GetPivot()))
					S.stick = m; S.real = best
				end
			end
		end
	end
	return S
end

function M.destroy(S: any)
	for _, m in S.men do Actors.destroy(m.a); if m.grey then Actors.destroy(m.grey) end end
	for _, f in S.fell do f.m:Destroy() end
	if S.stick then S.stick:Destroy() end
end

---------------------------------------------------------------- звук и эффекты по времени
local function smoke(pos: Vector3, n: number, r: number, speed: number, c1: Color3, c2: Color3, life: number)
	Vfx.burst(pos, n, { tex = "smoke", color = Vfx.tint(c1, c2), size = { 0, r * 0.4, 1, r }, life = { life * 0.5, life }, speed = { speed * 0.3, speed }, spread = { 80, 80 }, drag = 1.5 })
end
local D1, D2 = rgb(150, 146, 144), rgb(206, 202, 198)
function M.cues(S: any): {{any}}
	local list: {{any}} = {}
	local function at(t: number, f: () -> ()) table.insert(list, { t, f }) end
	local say, snd = S.ctx.say, S.ctx.sound
	local pile = S.at(3, 12, -9)
	local function first(): Vector3 local h = S.men[1] and S.men[1].a.head; return if h then h.Position else S.at(-3, 7, 24) end
	at(0.1, function() Sfx.play("Creak", nil, 0.25, 0.7) end)
	local function crumbs(n: number)
		for k = 1, n do Vfx.burst(S.at(k * 3 - 3, 18, 1), 5, { tex = "smoke", color = Vfx.tint(D2), size = { 0, 0.7, 1, 2 }, life = { 0.8, 1.4 }, speed = { 1, 3 }, accel = V(0, -26, 0), light = 1 }) end
		Vfx.chunks(S.at(2, 17, 1), { n = 4, size = { 0.3, 0.7 }, speed = { 1, 4 }, up = { 0, 2 }, color = { rgb(122, 128, 142), rgb(150, 156, 170) } })
	end
	at(0.85, function() Sfx.play("Pebbles", nil, 0.6, 1.1); crumbs(3) end)
	-- три вдоха: «а… а… А…»
	for k, dt in { 0.2, 0.75, 1.3 } do
		at(T2 + dt - 0.08, function() snd("sneeze", 0.35 + k * 0.12, 0.85 + k * 0.16, 0, 0.36, 0.03, 0.1); if k ~= 2 then say(S.men[1], if k == 1 then "Ah..." else "AH...", 0.5) end end)
	end
	at(T3 + 0.18, function() snd("cloth", 0.6, 0.9, 0.2, 0.4, 0, 0.2); snd("thud", 0.22, 1.3) end)
	at(T3 + 0.5, function() snd("mutter", 0.12, 1.7, 0, 0.3, 0, 0.1) end)
	at(T4 + 0.05, function() snd("gust", 0.16, 1.5, 0, 0.7, 0.1, 0.4) end)
	for _, dt in { 0.62, 0.98 } do at(T4 + dt, function() snd("cloth", 0.55, 1.35, 0.2, 0.22, 0, 0.1); snd("thud", 0.16, 1.9) end) end
	at(T4 + 1.12, function() snd("sneeze", 0.7, 1.3, 0, 0.3, 0, 0.05) end)
	at(SNEEZE, function()
		snd("sneeze", 1.15, 0.95, 0.4, 0.6, 0, 0.12); snd("whomp", 0.35, 1.3)
		say(S.men[1], "CHOO!", 0.75, true)
		local h = S.men[1] and S.men[1].a.root.CFrame or S.base
		smoke((h * CFrame.new(0, 0.6, -2)).Position, 7, 3, 12, rgb(235, 242, 250), rgb(255, 255, 255), 0.9)
	end)
	at(PEBBLE, function() Sfx.play("Pebbles", nil, 0.8, 1.3); crumbs(1) end)
	at(FALL - 0.12, function() Sfx.play("Crack", nil, 1); Sfx.play("Sub", nil, 1) end)
	at(FALL + 0.2, function() Sfx.play("RockHit", nil, 1.1, 0.8); smoke(pile, 14, 13, 22, D1, D2, 2.4) end)
	at(FALL + 0.45, function() Sfx.play("RockRoll", nil, 1, 0.9); Sfx.play("RockHit", nil, 0.9, 0.7)
		for k = -1, 1 do smoke(S.at(2 + k * 8, 5, -2), 12, 16, 34, D1, D2, 2.6) end
		Vfx.chunks(S.at(3, 9, -4), { n = 14, size = { 0.6, 1.8 }, speed = { 10, 24 }, up = { 6, 20 }, color = { rgb(122, 128, 142), rgb(150, 156, 170) } })
	end)
	at(FALL + 0.7, function() for k = -1, 1 do smoke(S.at(-1 + k * 7, 4, 12), 10, 18, 26, D1, D2, 2.2) end end)
	at(T6 + 0.2, function() Sfx.play("Pebbles", nil, 0.5, 0.8) end)
	at(T6 + 1.62, function() Sfx.play("Sub", nil, 0.5, 1.2); say(S.men[1], "...Boom?", 1.1) end)
	at(T7 + 0.1, function() Sfx.play("Sub", nil, 0.3, 1.4) end)
	at(T8 + 0.35, function() Sfx.play("Pebbles", nil, 0.5, 1) end)
	_ = first
	return list
end

---------------------------------------------------------------- кадр: где камера и что делают люди
local function bump(t: number, up: number, down: number): number -- быстро вверх, медленно вниз
	return if t < 0 then 0 elseif t < up then ease(t / up) else 1 - ease((t - up) / down)
end
local function posed(S: any, m: Man, t: number, dt: number, cut: boolean)
	local first = m.i == 1
	local wave = (m.i - 1) * 0.07
	local rate = if cut then math.huge else 14
	local pose = if first then WHEEL else REST
	local seat, turn = m.seat, CFrame.identity -- turn — корпус сидящих на бортах к середине
	local face = "calm"
	local more: Actors.Pose
	local s = math.sin(t * 2.2 + m.seed)
	if t < T2 then
		local up = ease((t - 0.15 - wave) / 1)
		more = mix(pose, STARE, up * 0.8)
		if m.i == 4 then more = mix(more, sit({ RightShoulder = { 2.2, 0, 0.1 }, RightElbow = { 0.1 } }), ease((t - 0.5) / 0.4) * (if t > 0.5 then 1 else 0)) end
		local duck = bump(t - 0.9 - wave, 0.1, 0.5)
		more = mix(more, sit({ Waist = { -0.3 }, Neck = { -0.35 }, LeftShoulder = { 0.9, 0, -0.5 }, RightShoulder = { 0.9, 0, 0.5 } }), duck)
		face = if up > 0.5 then "awe" else "calm"
	elseif t < T3 then
		local q = t - T2
		local k = math.max(bump(q - 0.12, 0.13, 0.4) * 0.4, bump(q - 0.67, 0.13, 0.5) * 0.7, ease((q - 1.2) / 0.16))
		if first then
			more = mix(mix(WHEEL, S.solo and MUM or WHEEL, ease((q - 0.9) / 0.5) * 0.35), BACK, k); face = if k > 0.3 then "squint" else "calm"
			more.Neck = more.Neck * A(math.sin(t * 40) * 0.03 * k, 0, 0)
		elseif m.rail ~= 0 then more = mix(REST, ALARM, ease((q - 0.5 - wave) / 0.5)); face = "awe"
		else more = mix(REST, ALARM, ease((q - 0.35 - wave) / 0.3) * (0.5 + 0.5 * k)); face = "awe" end
	elseif t < T4 then
		local q = t - T3
		local shake = bump(q - 0.42, 0.06, 0.22) -- чих проглочен: обоих тряхнуло
		local jolt = A(math.sin(t * 55) * 0.05 * shake, 0, 0)
		if first then
			more = mix(BACK, if S.solo then MUM else mix(WHEEL, sit({ Neck = { 0.12 } }), 1), ease(q / 0.2)); face = if q > 0.15 then "shut" else "squint"
			more.Waist = (more.Waist or CFrame.identity) * jolt * A(-0.25 * shake, 0, 0)
			if q > 0.9 then face = "awe" end
		elseif m.i == 2 then
			more = mix(ALARM, REACH, ease(q / 0.2)); seat *= CFrame.new(0, 0.55 * ease(q / 0.2), -1.35 * ease(q / 0.2)); face = "awe"
			more.Waist *= jolt
		elseif m.i == 3 then more = mix(ALARM, sit({ LeftShoulder = { 1.5, 0, -0.05 }, RightShoulder = { 1.5, 0, 0.05 }, LeftElbow = { 0.2 }, RightElbow = { 0.2 }, Waist = { -0.25 }, Neck = { 0.1 } }), ease((q - 0.1) / 0.25)); face = "shut"
		elseif m.i == 4 then more = mix(ALARM, EYES, ease((q - 0.05) / 0.2)); face = "shut"
		else more = mix(ALARM, sit({ RightShoulder = { 1.6, 0, -0.55 }, RightElbow = { 2.2 }, LeftShoulder = { 0.5 }, LeftElbow = { 0.6 } }), ease(q / 0.25)); face = "awe" end
	elseif t < T5 then
		local q = t - T4
		local out = ease((q - 0.05 - wave) / 0.3)
		local late = ease((q - 1.08) / 0.12) -- после второго хлопка голова снова уходит назад
		if first then
			if S.solo then
				local pat = math.max(bump(q - 0.52, 0.1, 0.16), bump(q - 0.88, 0.1, 0.16))
				local own = sit({ LeftShoulder = { 0.4, 0, -0.3 }, LeftElbow = { 0.9 }, RightShoulder = { 2.75 - pat * 0.12, 0, -0.18 }, RightElbow = { 1.75 + pat * 0.45 }, Waist = { 0.12 }, Neck = { 0.05 - pat * 0.22 } })
				more = mix(mix(MUM, PROUD, out), own, ease((q - 0.3) / 0.2))
			else
				local pat = math.max(bump(q - 0.6, 0.05, 0.18), bump(q - 0.96, 0.05, 0.12))
				more = mix(WHEEL, PHEW, out); more.Neck = A(0.05 - pat * 0.3, 0, 0)
			end
			more = mix(more, BACK, late); face = if late > 0.3 then "squint" else "smile"
		elseif m.i == 2 then
			local near = 1 - ease((q - 1.15) / 0.3)
			seat *= CFrame.new(0, 0.55 * near, -1.35 * near)
			local pat = math.max(bump(q - 0.5, 0.1, 0.16), bump(q - 0.86, 0.1, 0.16))
			local hand = sit({ LeftShoulder = { 0.6, 0, -0.1 }, LeftElbow = { 0.7 }, RightShoulder = { 2.15 - pat * 0.38, 0, -0.12 }, RightElbow = { 0.35 }, Waist = { -0.3 }, Neck = { 0.15 } })
			more = mix(REACH, hand, ease((q - 0.1) / 0.3)); face = "smile"
			rate = if cut then math.huge else 24
		elseif m.i == 3 then more = mix(PHEW, WIPE, ease((q - 0.35) / 0.25)); face = "smile"
		elseif m.i == 4 then more = mix(EYES, sit({ LeftShoulder = { 0.2, 0, -0.5 }, RightShoulder = { 0.2, 0, 0.5 }, LeftElbow = { 0.3 }, RightElbow = { 0.3 }, Waist = { 0.4 }, Neck = { 0.4 } }), out); face = "smile"
		else more = mix(REST, PHEW, out); if m.rail > 0 then more.LeftKnee = A(-1.2 + math.sin(t * 9) * 0.3, 0, 0); more.RightKnee = A(-1.2 - math.sin(t * 9) * 0.3, 0, 0) end; face = "smile" end
	elseif t < T6 then
		local duck = ease((t - FALL - 0.1 - wave) / 0.16)
		if first then
			more = mix(BACK, FOLD, ease((t - SNEEZE) / 0.09)); rate = if cut then math.huge else 40; face = "shut"
			if S.solo then
				more = mix(more, STARE, ease((t - SNEEZE - 0.5) / 0.35)); more = mix(more, DUCK, duck)
				if t > SNEEZE + 0.5 then face = "awe" end
			end
		else
			local jump = bump(t - SNEEZE - 0.02, 0.05, 0.3)
			more = mix(mix(REST, STARE, ease((t - SNEEZE - 0.35 - wave) / 0.4)), DUCK, math.max(duck, jump * 0.35)); face = "awe"
		end
	else
		local q = t - T6
		if first and not S.solo then
			local up = ease((q - 0.3) / 0.45)
			local look = ease((q - 0.85) / 0.25) * (1 - ease((q - 1.25) / 0.15))
			more = mix(FOLD, SULK, up)
			more = mix(more, HUNCH, ease((q - 1.3) / 0.14)); more = mix(more, BOOM, ease((q - 1.58) / 0.1))
			-- оглядывается на серых соседей через плечо, к камере
			more.Neck = (more.Neck or CFrame.identity) * A(0, -1.15 * math.max(look, 0.75 * ease((q - 1.5) / 0.2)), 0)
			more.Waist = (more.Waist or CFrame.identity) * A(0, -0.55 * math.max(look, 0.7 * ease((q - 1.5) / 0.2)), 0)
			face = if q > 1.55 then "smile" else "awe"; rate = if cut then math.huge else 22
		elseif first then
			local turned = ease((q - 0.8) / 0.55)
			more = mix(DUCK, SULK, ease((q - 0.75) / 0.35)); more = mix(more, HUNCH, ease((q - 1.36) / 0.14)); more = mix(more, BOOM, ease((q - 1.6) / 0.1))
			more.Neck = A(0, -1.2 * turned, 0); more.Waist = (more.Waist or CFrame.identity) * A(0, -0.4 * turned, 0)
			face = if q > 1.6 then "smile" else "calm"; rate = if cut then math.huge else 22
		else
			-- статуи: стоят как прятались, поворачиваются только головы, все разом
			more = mix(DUCK, SULK, ease((q - 0.78) / 0.16)); more.Neck = A(0.12 * ease((q - 0.78) / 0.12), 0, 0); face = "sad"
			if q > 1.75 + wave then more = mix(more, sit({ Waist = { -0.05 }, Neck = { -0.1, math.sin(t * 7) * 0.4 } }), ease((q - 2.1 - wave) / 0.3)) end -- качают головами
		end
	end
	-- на бортах сидят боком: голова и плечи к тому, на что смотрят остальные
	if m.rail ~= 0 then
		local to = if t < T2 or (t >= T5 and t < FALL) then 1 elseif t < T4 or (t > T6 + 0.75) then 0.85 else 0.2
		more = table.clone(more)
		more.Waist = (more.Waist or CFrame.identity) * A(0, 0.55 * to * m.rail, 0)
		more.Neck = A(0, 0.75 * to * m.rail, 0) * (more.Neck or CFrame.identity)
	end
	more.Waist = (more.Waist or CFrame.identity) * A(s * 0.015, 0, 0)
	Actors.pose(m.a, seat * turn, "sit", t, m.seed, dt, rate, more, nil, true)
	Actors.look(m.a, face)
	if m.grey then Actors.pose(m.grey, seat * turn, "sit", t, m.seed, dt, rate, more, nil, true) end
end

local function shot(S: any, a: Vector3, b: Vector3, fov: number): (CFrame, number)
	return CFrame.lookAt(S.at(a.X, a.Y, a.Z), S.at(b.X, b.Y, b.Z)), fov
end
-- t — секунды сцены; возвращает камеру, угол и насколько экран серый от пыли
function M.draw(S: any, t: number, dt: number, cut: boolean): (CFrame, number, number)
	local back = t < T2 or (t >= T5 and t < T6)
	for _, m in S.men :: {Man} do
		local dusty = m.grey ~= nil and t >= T6 and t < T6 + 1.72 + (if S.solo then 0 else (m.i - 1) * 0.08)
		if m.dusty ~= dusty then
			Actors.show(m.a, not dusty, S.ctx.box); Actors.show(m.grey :: Actors.Actor, dusty, S.ctx.box)
			if m.dusty and not dusty then
				local pos = m.a.root.Position + V(0, 0.8, 0)
				smoke(pos + (S.base.LookVector * -1.2), if S.solo then 5 else 8, 2.8, 8, D1, D2, 0.8); S.ctx.sound("cloth", 0.4, 1 + m.i * 0.1, 0.2, 0.3, 0, 0.15)
			end
			m.dusty = dusty
		end
		if t < T7 then posed(S, m, t, dt, cut) end
	end
	-- камни
	for i, f in S.fell do
		local k = (t - FALL - (i - 1) * 0.075) / 0.34
		if t >= T6 then
			if f.m.Parent then f.m.Parent = nil end
			S.ctx.hole(false)
		elseif k > 0 then
			if not f.m.Parent then f.m.Parent = S.ctx.box end
			local up = 13 * (1 - math.min(1, k) ^ 2)
			f.m:PivotTo((f.at + V(0, up, 0)) * CFrame.identity:Lerp(f.spin, 1 - math.min(1, k)))
		end
	end
	S.glow.Brightness = GLOW * (1 - ease((t - FALL - 0.1) / 0.35)) * (0.92 + 0.08 * math.sin(t * 9))
	S.day.Transparency = if t < FALL + 0.75 then 0 else 1
	if S.stick then
		local on = t >= T7 and t < T8
		if on and not S.stick.Parent then S.stick.Parent = S.ctx.box end
		if not on and S.stick.Parent then S.stick.Parent = nil end
	end
	if S.sled and t >= T7 and S.sled.Parent then
		S.sled.Parent = nil
		for _, m in S.men do Actors.show(m.a, false, S.ctx.box) end
	end

	local dust = ease((t - FALL - 0.55) / 0.55) * (1 - ease((t - T6 - 0.05) / 0.6))
	local rock = math.max(0, 1 - (t - FALL - 0.2) / 0.9) * (if t > FALL + 0.2 then 1 else 0) * S.ctx.shake
	if back then
		local k = if t < T2 then t / (T2 - T1) else 0.6 + 0.4 * (t - T5) / (T6 - T5)
		local cf, fov = shot(S, V(3.4 - k * 0.2, 10.8 - k * 0.3, 47 - k * 3), V(1.6, 9.2, -10), 45)
		local n = t * 42
		return cf * A(math.sin(n) * 0.02 * rock, math.sin(n * 1.3) * 0.02 * rock, math.sin(n * 0.8) * 0.025 * rock), fov, dust
	elseif t < T3 or (t >= T4 and t < T5) then
		local cf, fov = shot(S, V(4.2, 9.8, 14.5), V(-3, 5.9, S.face), S.lens)
		return cf, fov, 0
	elseif t < T4 then
		local cf, fov = shot(S, V(if S.solo then 1.4 else 3.2, 9.1, 15.6), V(-3, 6.4, 24.9), if S.solo then 27 else 32)
		return cf, fov, 0
	elseif t < T7 then
		local k = ease((t - T6 - 1.35) / 0.9)
		local cf, fov = shot(S, V(4.2 - k * 0.6, 9.8 - k * 0.5, 14.5 + k * 0.6), V(-3, 5.9, S.face - k * (S.face - 24.4) * 0.5), S.lens - k * 3)
		return cf, fov, dust
	elseif t < T8 and S.camp and S.stick then
		local k = (t - T7) / (T8 - T7)
		return CFrame.lookAt(S.camp * V(2.7 - k * 0.5, 1.25, -4.6 + k * 0.7), S.camp * V(-0.2, 0.75, 1)), 46, 0
	end
	local cf, fov = shot(S, V(2, 6, 17 - math.max(0, t - T8) * 0.5), V(3, 9, -10), 58)
	return cf, fov, 0
end
-- поляны нет или шашки нет: этот кадр пропускаем
function M.skip(S: any, t: number): number return if t >= T7 and t < T8 and not (S.camp and S.stick) then T8 else t end

return M
