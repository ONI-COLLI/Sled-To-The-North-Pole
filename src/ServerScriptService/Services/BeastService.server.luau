--!strict
-- Звери у дороги, у каждого своё дело:
--  PolarBear — спит; разбудишь (подошёл, проехал рядом, выстрелил) — гонится, бьёт пешего и сани. Мясо
--  IceGolem  — похож на глыбу льда; рядом оживает и кидает льдины в сани. Рассыпается на кристалл и снежинки
--  LavaSlime — прыгает к дороге и взрывается о сани или человека
--  Fox       — ведёт к тайнику, если идти за ней
--  Husky     — потерявшийся вожак упряжки: накормишь мясом или рыбой — впряжёт в сани всю команду
--  Seal      — погладишь, поделится рыбой
--  Yeti      — кидает снежки, догоняет сани и уносит с них деталь. Отдаст, если подстрелить или накормить мясом
--  BearFamily — медведица с медвежонком переходят дорогу: пропустишь — подарок, заденешь — погоня
--  HuskyRace  — три хаски бегут наперегонки с санями; SealRoad — тюлени разлеглись на дороге: тормози
-- Тело — неподвижная невидимая коробка, её двигает сервер. Кости шевелит у игрока BeastFX: стойка — атрибут Act, движение — Do (слизня — WolfFX).
-- Опасный удар виден заранее: замах, потом удар, и только если цель ещё рядом. Все лежат в workspace.Wolves:
-- так по ним работают прицел и выстрелы (RunState.WolfShot).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local Dress = require(ServerStorage.Dress)
local SledLook = require(script.Parent.SledLook)
local B = Config.Beasts
if not B.Enabled then return end
local ITEMS = Config.Cargo.Items :: {[string]: any}
local Remotes = ReplicatedStorage.Remotes
local folder = workspace:WaitForChild("Wolves")
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()

local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end
local function notifyAll(text: string, kind: string?) Remotes.Notify:FireAllClients(text, kind or "info") end
local function boom(pos: Vector3) Remotes.GunFx:FireAllClients("boom", pos) end
local function flat(v: Vector3): Vector3
	v *= FLAT
	return if v.Magnitude > 0.05 then v.Unit else Vector3.zAxis
end

---------------------------------------------------------------- земля
local feet = RaycastParams.new(); feet.FilterType = Enum.RaycastFilterType.Exclude; feet.RespectCanCollide = true
local feetAt = 0
local function ground(pos: Vector3): number?
	if os.clock() > feetAt then
		feetAt = os.clock() + 1
		local list: {Instance} = { folder }
		local s = RunState.sled(); if s then table.insert(list, s) end
		for _, p in Players:GetPlayers() do if p.Character then table.insert(list, p.Character) end end
		for _, m in CollectionService:GetTagged("Prop") do table.insert(list, m) end
		feet.FilterDescendantsInstances = list
	end
	local hit = workspace:Raycast(pos + Vector3.yAxis * 6, Vector3.yAxis * -60, feet) or workspace:Raycast(pos + Vector3.yAxis * 60, Vector3.yAxis * -160, feet)
	return if hit and hit.Material ~= Enum.Material.Water then hit.Position.Y else nil
end

---------------------------------------------------------------- тело
-- High — центр тела над землёй; Size — коробка (по длине Z считается, куда попадает пуля)
-- Model — чья модель, Name — имя у игроков (по нему BeastFX выбирает голос)
local BODY: {[string]: {High: number, Size: Vector3, Scale: number?, Model: string?, Name: string?}} = {
	PolarBear = { High = 3.8, Size = Vector3.new(4.4, 5, 11) },
	BearMother = { High = 3.8, Size = Vector3.new(4.4, 5, 11), Model = "PolarBear", Name = "PolarBear" },
	BearCub = { High = 1.5, Size = Vector3.new(1.8, 2.2, 4.6), Model = "PolarBear", Scale = 0.42 },
	RaceDog = { High = 2.2, Size = Vector3.new(1.7, 2.6, 5.4), Model = "Husky", Name = "Husky" },
	RoadSeal = { High = 1.4, Size = Vector3.new(3, 2.4, 6.6), Model = "Seal", Name = "Seal" },
	IceGolem = { High = 5.6, Size = Vector3.new(6, 9, 9) },
	LavaSlime = { High = 1.8, Size = Vector3.new(3.6, 3.2, 5) },
	Fox = { High = 1.5, Size = Vector3.new(1.2, 2, 4.4) },
	Husky = { High = 2.2, Size = Vector3.new(1.7, 2.6, 5.4) },
	Seal = { High = 1.4, Size = Vector3.new(3, 2.4, 6.6) },
	Yeti = { High = 6.8, Size = Vector3.new(6, 12, 8) },
}
type Beast = { kind: string, m: Model, body: BasePart, pos: Vector3, look: Vector3, high: number, hp: number, state: string, t: number, home: Vector3, away: Vector3,
	next: number, hop: number, sink: number, stash: Vector3?, told: boolean?, prompt: ProximityPrompt?, turned: number,
	held: Model?, grip: CFrame?, lost: number?, balls: number?, bait: Model?, baitAt: number?, lair: Vector3?,
	n: number, swung: boolean?, back: string?, mate: Beast?, far: Vector3?, group: any?, via: Vector3?, viaTill: number?, probe: number?, path: {Vector3}?,
	near: number?, guard: boolean? } -- near: живёт у поляны (TaskSites): просыпается, только когда подошли на столько, и далеко не гонится. guard: ждёт у поляны
local beasts: {Beast} = {}
-- стойка держится, пока не сменят; движение — один раз
local function act(b: Beast, what: string) if b.m:GetAttribute("Act") ~= what then b.m:SetAttribute("Act", what) end end
local function doing(b: Beast, what: string) b.n += 1; b.m:SetAttribute("Do", what .. ":" .. b.n) end

local function make(kind: string, at: Vector3, look: Vector3, away: Vector3): Beast?
	local def = BODY[kind]
	local src = Dress.source(def.Model or kind)
	if not src then return nil end
	local m = Instance.new("Model"); m.Name = def.Name or kind; m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local body = Instance.new("Part"); body.Name = "Body"; body.Size = def.Size; body.Transparency = 1; body.Anchored = true
	body.CanCollide = kind ~= "LavaSlime" and kind ~= "RaceDog"; body.CollisionGroup = "Animal"; body.CanQuery = false; body.CanTouch = false; body.Parent = m
	local model = src:Clone()
	if def.Scale then model:ScaleTo(def.Scale) end
	model:PivotTo(CFrame.new(0, -def.High, 0))
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false
			d.Parent = m
		end
	end
	model:Destroy()
	local skin = m:FindFirstChild("Skin") :: BasePart?
	if skin then
		-- зверь на костях: одна шкура; у голема ещё светящиеся сердце и глаза
		m:SetAttribute("Live", true)
		for _, d in m:GetChildren() do
			if not d:IsA("BasePart") or d == body then continue end
			local w = Instance.new("Weld"); w.Part0 = if d == skin then body else skin; w.Part1 = d
			w.C0 = (w.Part0 :: BasePart).CFrame:ToObjectSpace(d.CFrame); w.Parent = d
		end
	else
		AnimalRig.rig(m, body, kind, CFrame.new(0, -def.High, 0), 1)
	end
	m.PrimaryPart = body
	local pos = at + Vector3.yAxis * def.High
	m:PivotTo(CFrame.lookAlong(pos, look))
	m.Parent = folder
	local b: Beast = { kind = kind, m = m, body = body, pos = pos, look = look, high = def.High, hp = (B[kind] and B[kind].HP :: number?) or 2, state = "idle", t = 0, home = at, away = away,
		next = 0, hop = 0, sink = 0, turned = 0, n = 0 }
	table.insert(beasts, b)
	return b
end
-- йети выпускает украденную деталь: она ложится на снег
local function release(b: Beast)
	local m = b.held
	if not m then return end
	b.held = nil
	local parts = script.Parent:FindFirstChild("PartsService")
	local land = parts and parts:FindFirstChild("LandPart")
	if m.Parent and land and land:IsA("BindableFunction") then
		local at = b.pos + b.look * 4 - Vector3.yAxis * b.high
		task.spawn(function() land:Invoke(m, at) end)
	end
end
local function remove(b: Beast)
	release(b)
	local i = table.find(beasts, b)
	if i then table.remove(beasts, i) end
	b.m:Destroy()
end
local function fall(b: Beast, dir: Vector3)
	release(b)
	local i = table.find(beasts, b); if i then table.remove(beasts, i) end
	b.m:SetAttribute("Dead", true); b.m:SetAttribute("Sleep", nil)
	if b.prompt then b.prompt:Destroy() end
	b.body.CanCollide = false
	if b.m:GetAttribute("Live") then Debris:AddItem(b.m, 9) return end -- падает сам, на кости
	b.body.CanCollide = true; b.body.Anchored = false
	b.body.AssemblyLinearVelocity = flat(dir) * 14 + Vector3.yAxis * 12
	b.body.AssemblyAngularVelocity = b.body.CFrame.LookVector * 4
	Debris:AddItem(b.m, 9)
end

---------------------------------------------------------------- цели и удары
type Walker = { p: Player, char: Model, root: BasePart, riding: boolean }
local function people(): {Walker}
	local list: {Walker} = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") or p:GetAttribute("InScene") then continue end
		local c = p.Character
		local hum, r = c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and hum and r and hum.Health > 0 and not c:GetAttribute("Ragdolled") and not c:GetAttribute("Frozen") then
			table.insert(list, { p = p, char = c, root = r, riding = hum.SeatPart ~= nil })
		end
	end
	return list
end
local function nearest(list: {Walker}, pos: Vector3, walking: boolean?): (Walker?, number)
	local best: Walker?, bd = nil, math.huge
	for _, w in list do
		if walking and w.riding then continue end
		local d = (w.root.Position - pos).Magnitude
		if d < bd then best, bd = w, d end
	end
	return best, bd
end
local hurtAt: {[Player]: number} = {}
Players.PlayerRemoving:Connect(function(p) hurtAt[p] = nil end)
local function hurt(w: Walker, from: Vector3, damage: number, cold: number, push: number, text: string?)
	if (hurtAt[w.p] or 0) > os.clock() then return end
	hurtAt[w.p] = os.clock() + 2.5
	local hum = w.char:FindFirstChildOfClass("Humanoid")
	w.char:SetAttribute("HurtBy", text or ""); w.char:SetAttribute("HurtAt", os.clock()) -- от чего погиб, если это был последний удар (DeathService)
	if hum then hum:TakeDamage(damage) end
	if cold ~= 0 then w.p:SetAttribute("Warmth", math.clamp(((w.p:GetAttribute("Warmth") :: number?) or 100) - cold, 1, Config.Warmth.Max)) end
	Ragdoll.enable(w.char, flat(w.root.Position - from) * push + Vector3.yAxis * push * 0.8)
	Ragdoll.recover(w.char, 1.5, 5)
	if text then notify(w.p, text, "bad") end
end
local sledAt = 0
local function hitSled(impact: number, from: Vector3, text: string): boolean
	local s = RunState.sled()
	local base = s and s.PrimaryPart
	if not s or not base or s:GetAttribute("Broken") or s:GetAttribute("InScene") or os.clock() < sledAt then return false end
	sledAt = os.clock() + 3
	RunState.ForceCrash:Fire(impact, base.AssemblyLinearVelocity * 0.5 + flat(base.Position - from) * 22 + Vector3.yAxis * 14)
	notifyAll(text, "bad")
	return true
end
local function drop(id: string, pos: Vector3, n: number)
	for k = 1, n do
		task.spawn(function() RunState.MakeProp:Invoke(id, CFrame.new(pos + Vector3.new(math.cos(k * 2.1) * 1.6, 1.2, math.sin(k * 2.1) * 1.6))) end)
	end
end
local function nearFire(pos: Vector3, r: number): Vector3?
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - pos).Magnitude < r then return f.Position end
	end
	return nil
end
local function heldItem(p: Player): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == p.UserId and m:IsDescendantOf(workspace) then return m end
	end
	return nil
end
local function prompt(b: Beast, action: string, object: string, range: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.MaxActivationDistance = range; pr.RequiresLineOfSight = false
	pr.HoldDuration = 0.5; pr.Parent = b.body
	b.prompt = pr
	return pr
end

-- шаг по земле: на стену выше Climb не лезет. Возвращает, получилось ли
local function step(b: Beast, dir: Vector3, dist: number, climb: number): boolean
	local np = b.pos + dir * dist
	local y = ground(np - Vector3.yAxis * b.high)
	if not y or math.abs(y - (b.pos.Y - b.high)) > climb then return false end
	b.pos = Vector3.new(np.X, y + b.high, np.Z)
	return true
end
-- по прямой от a до b можно пройти: земля есть и нигде не обрывается
local function clearWay(a: Vector3, b: Vector3): boolean
	local d = (b - a) * FLAT
	local n = math.max(1, math.ceil(d.Magnitude / 3))
	local y = ground(a)
	if not y then return false end
	for i = 1, n do
		local h = ground(Vector3.new(a.X, y, a.Z) + d * (i / n))
		if not h or math.abs(h - y) > 3.4 then return false end
		y = h
	end
	return true
end
-- впереди яма или стена: ищем путь вокруг по клеткам 6x6. Куда не дойти, туда хотя бы поближе
local CELL, REACH = 6, 17
local SIDES = { {1, 0, 1}, {-1, 0, 1}, {0, 1, 1}, {0, -1, 1}, {1, 1, 1.414}, {1, -1, 1.414}, {-1, 1, 1.414}, {-1, -1, 1.414} }
local function detour(b: Beast, to: Vector3)
	if time() < (b.probe or 0) then return end
	b.probe = time() + 1.2
	local foot = b.pos - Vector3.yAxis * b.high
	local goal = (to - foot) * FLAT
	if goal.Magnitude < 4 then return end
	type Node = { x: number, z: number, y: number, g: number, f: number, from: Node?, done: boolean? }
	local function left(x: number, z: number): number return (goal - Vector3.new(x, 0, z) * CELL).Magnitude end
	local first: Node = { x = 0, z = 0, y = foot.Y, g = 0, f = left(0, 0) }
	local seen: {[number]: Node} = { [0] = first }
	local open: {Node} = { first }
	local best: Node = first
	for _ = 1, 340 do
		local k = 0
		for i, n in open do if k == 0 or n.f < open[k].f then k = i end end
		if k == 0 then break end
		local n = open[k]
		open[k] = open[#open]; open[#open] = nil
		n.done = true
		if left(n.x, n.z) < left(best.x, best.z) then best = n end
		if left(n.x, n.z) < CELL then break end
		for _, s in SIDES do
			local x, z = n.x + s[1], n.z + s[2]
			if math.abs(x) > REACH or math.abs(z) > REACH then continue end
			local id = x * 100 + z
			local was = seen[id]
			local g = n.g + s[3] * CELL
			if was and (was.done or was.g <= g) then continue end
			local at = Vector3.new(foot.X + x * CELL, n.y, foot.Z + z * CELL)
			local y = ground(at)
			local mid = y and ground(at - Vector3.new(s[1], 0, s[2]) * CELL / 2)
			if not y or not mid then continue end
			local limit = if n == first and y > n.y then 9 else 4.5 -- из осыпи у края ещё можно выбраться наверх
			if math.abs(y - n.y) > limit * s[3] or math.abs(mid - n.y) > limit then continue end
			local m: Node = { x = x, z = z, y = y, g = g, f = g + left(x, z), from = n }
			if was then local i = table.find(open, was); if i then open[i] = m end else table.insert(open, m) end
			seen[id] = m
		end
	end
	if left(best.x, best.z) > goal.Magnitude - 3 then return end
	local path: {Vector3} = {}
	local n: Node? = best
	while n and n ~= first do table.insert(path, foot + Vector3.new(n.x, 0, n.z) * CELL); n = n.from end -- ближняя точка в конце
	b.via = table.remove(path)
	b.path = path
	b.viaTill = time() + 2.5
end
-- идти к точке; упёрся — ищет обход, а не топчется у края
local function walk(b: Beast, to: Vector3, speed: number, dt: number): number
	local d = (to - b.pos) * FLAT
	if d.Magnitude < 0.3 then return d.Magnitude end
	local whole = d.Magnitude
	if b.via then
		local v = ((b.via :: Vector3) - b.pos) * FLAT
		if v.Magnitude < 1.5 and b.path and #b.path > 0 and time() < (b.viaTill or 0) then
			b.via = table.remove(b.path); b.viaTill = time() + 2.5
			v = ((b.via :: Vector3) - b.pos) * FLAT
		end
		if v.Magnitude < 1.5 or time() > (b.viaTill or 0) then b.via = nil; b.path = nil else d = v end
	end
	local dir = d.Unit
	b.look = flat(b.look:Lerp(dir, math.min(1, dt * 6)))
	local dist = math.min(speed * dt, d.Magnitude)
	local lip = ground(b.pos - Vector3.yAxis * b.high + dir * 2.5)
	local edge = not lip or b.pos.Y - b.high - lip > 4 -- впереди обрыв: на осыпь не сходит
	if edge or not step(b, dir, dist, 3) then
		b.turned = if b.turned == 0 then (if rng:NextNumber() < 0.5 then 1 else -1) else b.turned
		local side = Vector3.new(-dir.Z, 0, dir.X) * b.turned
		if not step(b, side, dist, 3) then b.turned = -b.turned end
		if time() >= (b.probe or 0) then b.via = nil; b.path = nil end
		detour(b, to)
	end
	return whole
end

---------------------------------------------------------------- поведение: THINK[kind](зверь, dt, время, люди, сани, скорость саней)
local THINK: {[string]: (Beast, number, number, {Walker}, BasePart?, number) -> ()} = {}
local SPAWN: {[string]: (Vector3, Vector3) -> ()} = {} -- (место, направление от дороги)

-- от точки до корпуса саней (не до середины: сани длинные)
local function gapTo(base: BasePart?, p: Vector3): number
	if not base then return math.huge end
	local l, h = base.CFrame:PointToObjectSpace(p), base.Size / 2
	return (l - Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y + 3), math.clamp(l.Z, -h.Z, h.Z))).Magnitude
end
function SPAWN.PolarBear(at, away)
	local b = make("PolarBear", at, flat(away:Cross(Vector3.yAxis)), away)
	if b then b.state = "sleep"; act(b, "sleep") end
end
local function wakeBear(b: Beast, now: number)
	b.state = "up"; b.t = now; b.next = 0
	act(b, "idle"); doing(b, "roar")
	notifyAll("🐺 You woke a polar bear! Run or fight", "warn")
end
function THINK.PolarBear(b, dt, now, list, base, speed)
	local D = B.PolarBear
	if b.state == "sleep" then
		if now < b.next then return end -- напугана салютом
		local _, wd = nearest(list, b.pos, true)
		local s = base and base.Parent
		local motor = s and Config.Motors[s:GetAttribute("Engine") or ""]
		local loud = s and ((s:GetAttribute("EngineOn") == true and motor and motor.Loud) or speed > 45)
		if wd < D.Wake or (loud and base and RunState.get("Event") ~= "Midnight" and (base.Position - b.pos).Magnitude < D.Hear) then wakeBear(b, now) end
		return
	end
	if b.state == "up" then
		local w = nearest(list, b.pos)
		if w then b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 3))) end
		if now - b.t > 1.5 then b.state = "chase"; b.t = now end
	elseif b.state == "hit" then
		-- оскалился, занёс лапу, ударил: успел отойти — мимо
		local k = now - b.hop
		local w, wd = nearest(list, b.pos, true)
		if not w or wd > 40 then w, wd = nearest(list, b.pos) end
		if not w then b.swung = nil; b.state = "chase"; b.next = now + 1.1; act(b, "idle") return end
		local riding = w.riding
		if k < 0.5 then b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 6))) end
		if riding and base and gapTo(base, b.pos) > 5 then walk(b, base.Position, D.SledSpeed, dt) end -- бежит рядом с санями
		if k > 0.3 and not b.swung then b.swung = true; doing(b, "swipe") end
		if k > 0.75 then
			b.swung = nil; b.state = "chase"; b.next = now + 1.1; act(b, "idle")
			if riding then
				if gapTo(base, b.pos) < 10 and hitSled(D.Crash, b.pos, "The bear hit the sled!") then b.state = "home" end
			elseif wd < 12 and flat(w.root.Position - b.pos):Dot(b.look) > 0.3 then hurt(w, b.pos, D.Damage, D.Cold, 40, "The bear knocked you down!") end
		end
	elseif b.state == "chase" then
		local w, wd = nearest(list, b.pos, true)
		local rider = false
		if not w or wd > 90 then w, wd = nearest(list, b.pos); rider = true end
		if not w and now - b.t < D.Chase then return end -- сбил с ног: стоит над лежащим, а не ложится спать
		if not w or now - b.t > D.Chase or wd > 200 or nearFire(b.pos, 22) then b.state = "home" return end
		if (if rider then gapTo(base, b.pos) else wd) > (if rider then 7 else 9) then walk(b, w.root.Position, if rider then D.SledSpeed else D.Speed, dt)
		elseif now > b.next then b.state = "hit"; b.hop = now; b.swung = nil; act(b, "snarl") end
	else
		if walk(b, b.home, D.Speed * 0.6, dt) < 2 then b.state = "sleep"; act(b, "sleep") end
	end
end

function SPAWN.IceGolem(at, away)
	local b = make("IceGolem", at, -away, away)
	if b then b.state = "sleep"; act(b, "sleep") end
end
local flying: {{m: Model, from: Vector3, vel: Vector3, t: number, snow: boolean}} = {}
local G = 70 -- тяжесть для льдины
-- в сани целит с упреждением, в пешего — туда, где он стоит
local function hurl(b: Beast, w: Walker, base: BasePart?, model: string, scale: number, snow: boolean)
	local from = b.pos + Vector3.yAxis * 6
	local vel = if w.riding and base then base.AssemblyLinearVelocity else Vector3.zero
	local T = math.clamp((w.root.Position - from).Magnitude / 85, 0.8, 2.4)
	local aim = w.root.Position + vel * T * 0.92 + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
	local m = Dress.put(model, CFrame.new(from), folder.Parent :: Instance, scale)
	if m then table.insert(flying, { m = m, from = from, vel = (aim - from) / T + Vector3.yAxis * G * T / 2, t = 0, snow = snow }) end
end
function THINK.IceGolem(b, dt, now, list, base, _speed)
	local D = B.IceGolem
	local w, wd = nearest(list, b.pos)
	if b.state == "sleep" then
		if w and wd < (b.near or D.Wake) then
			b.state = "awake"; b.t = now; b.next = now + 1.8
			act(b, "idle"); doing(b, "wake")
			notifyAll("That was not a rock! An ice golem wakes", "warn")
			Remotes.WolfAlert:FireAllClients("hit", b.pos)
		end
		return
	end
	if not w or wd > (if b.near then b.near + 25 else D.Range) or now - b.t < 1.3 and b.state == "awake" then return end
	b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 3)))
	if b.state == "throw" then
		if now < b.t then return end
		b.state = "awake"; b.next = now + D.Every; b.t = 0
		hurl(b, w, base, "BigShard", 1.5, false)
	elseif now > b.next then
		b.state = "throw"; b.t = now + 1; doing(b, "throw") -- отпускает глыбу на первой секунде броска
	elseif not w.riding and wd > 14 then walk(b, w.root.Position, D.Speed, dt) end
end
local function flyShards(dt: number, list: {Walker}, base: BasePart?)
	for i = #flying, 1, -1 do
		local s = flying[i]
		local D = if s.snow then B.Yeti else B.IceGolem
		-- за кадр глыба пролетает несколько studs: путь мелкими шагами, иначе перескочит сани
		local p, landed = s.from, false
		for _ = 1, 4 do
			s.t += dt / 4
			p = s.from + s.vel * s.t - Vector3.yAxis * G * s.t * s.t / 2
			landed = p.Y <= (ground(p) or -1e5) + 1 or gapTo(base, p) < 3 or s.t > 5
			if landed then break end
		end
		s.m:PivotTo(CFrame.new(p) * CFrame.Angles(s.t * 5, s.t * 3, 0))
		if landed then
			table.remove(flying, i); s.m:Destroy()
			if s.snow then
				-- снежок не ломает: залепляет полозья, пешего сбивает с ног
				Remotes.WolfAlert:FireAllClients("hit", p)
				local sled = base and base.Parent
				if sled and gapTo(base, p) < 6 then
					sled:SetAttribute("Ice", math.min(95, ((sled:GetAttribute("Ice") :: number?) or 0) + B.Yeti.Ice))
					notifyAll("A giant snowball! The runners are icing up", "warn")
				end
				for _, w in list do if not w.riding and (w.root.Position - p).Magnitude < D.Radius then hurt(w, p, B.Yeti.BallDamage, B.Yeti.Cold, 34, "The yeti hit you with a snowball!") end end
				continue
			end
			Remotes.PuzzleFx:FireAllClients("ice", p)
			if gapTo(base, p) < 6 then hitSled(D.Crash, s.from, "An ice boulder hit the sled!") end
			for _, w in list do if not w.riding and (w.root.Position - p).Magnitude < D.Radius then hurt(w, p, D.Damage, 8, 34, "The golem hit you with ice!") end end
		end
	end
end

function SPAWN.LavaSlime(at, away)
	for i = 1, rng:NextInteger(B.LavaSlime.Count[1], B.LavaSlime.Count[2]) do
		local p = at + Vector3.new(math.cos(i * 2) * 8, 0, math.sin(i * 2) * 8)
		local y = ground(p)
		if y then
			local b = make("LavaSlime", Vector3.new(p.X, y, p.Z), -away, away)
			if b then
				b.next = rng:NextNumber(0, 1)
				local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 120, 40); l.Range = 16; l.Brightness = 2; l.Parent = b.body
			end
		end
	end
end
-- взрыв слайма бьёт всех рядом: саням гнёт и срывает детали, сидящих в них обжигает, пеших сбивает с ног
local function slimeBlast(pos: Vector3)
	local D = B.LavaSlime
	boom(pos)
	local s = RunState.sled()
	local base = s and s.PrimaryPart
	local list = people() -- до удара: авария высаживает всех из саней
	if s and base and gapTo(base, pos) < D.Blast and not s:GetAttribute("Broken") then
		-- второй взрыв подряд уже не авария, но детали портит
		if not hitSled(D.Crash, pos, "A lava slime blew up on the sled!") then SledLook.damage(s, D.SledDamage, pos) end
	end
	for _, w in list do
		if not w.riding then
			if (w.root.Position - pos).Magnitude < D.Blast then hurt(w, pos, D.Damage, -15, 38, "The slime blew up!") end
		elseif gapTo(base, pos) < D.Blast then
			local hum = w.char:FindFirstChildOfClass("Humanoid")
			w.char:SetAttribute("HurtBy", "slime"); w.char:SetAttribute("HurtAt", os.clock())
			if hum then hum:TakeDamage(D.Burn) end
			w.p:SetAttribute("Heat", math.min(Config.Heat.Max - 5, ((w.p:GetAttribute("Heat") :: number?) or 0) + D.Heat))
		end
	end
end
function THINK.LavaSlime(b, dt, now, list, base, speed)
	local D = B.LavaSlime
	-- прыжок: летит по дуге, между прыжками сидит
	b.hop = math.max(0, b.hop - dt)
	local w, wd = nearest(list, b.pos)
	local goal = if w then w.root.Position else b.pos
	if base and w and w.riding then goal = base.Position + base.AssemblyLinearVelocity * math.clamp(wd / 60, 0, 1.2) end
	if b.hop > 0 then
		if w and wd < D.Wake * 1.4 then walk(b, goal, D.Speed, dt) end
	elseif now > b.next then
		b.next = now + (if wd < D.Wake then 0.75 else rng:NextNumber(1.5, 3)); b.hop = 0.55
	end
	if not w then return end
	if (w.riding and gapTo(base, b.pos) < D.Touch) or (not w.riding and wd < 4.5) then
		local pos = b.pos
		remove(b); slimeBlast(pos)
	end
end

-- лиса нырнула в снег у клада: на этом месте остаётся сугроб, его надо раскопать
local function buried(b: Beast)
	local at, away = b.stash :: Vector3, b.away
	local home = workspace.Track:FindFirstChild("Section_" .. tostring(RunState.get("Stage"))) or workspace
	local mound = Dress.put("SnowClumpM", CFrame.new(at - Vector3.yAxis * 1.1) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), home, 1.15)
	if not mound then return end
	local core = mound:FindFirstChildWhichIsA("BasePart") :: BasePart
	local spot = Instance.new("Attachment"); spot.Parent = core; spot.WorldPosition = at + Vector3.yAxis * 1.5
	local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Dig"; pr.ObjectText = "where the fox dived"; pr.HoldDuration = 2; pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false; pr.Parent = spot
	pr.Triggered:Connect(function(p: Player)
		if not pr.Enabled then return end
		pr.Enabled = false
		mound:Destroy()
		local chest = Dress.place("Stash", CFrame.lookAlong(at, -away), home)
		local scrap = rng:NextInteger(B.Fox.Scrap[1], B.Fox.Scrap[2])
		RunState.addScrap(scrap)
		local loot = {"Dynamite", "Honey", "Battery", "FuelCan", "FlareGun", "Ammo", "Torch", "EnergyBar"}
		for k = 1, 2 do drop(loot[rng:NextInteger(1, #loot)], at - away * (2.5 + k), 1) end
		RunState.giveAll(("%s dug up the fox's stash: +%d scrap, +{n} snowflakes"):format(p.DisplayName, scrap), B.Fox.Flakes, "good")
		if b.m.Parent and b.state ~= "flee" then act(b, "bow"); doing(b, "bark"); b.state = "glad"; b.t = time() end
		if chest then Debris:AddItem(chest, 40) end
	end)
end
function SPAWN.Fox(at, away)
	-- тайник дальше от дороги, но куда можно дойти
	local right = away:Cross(Vector3.yAxis)
	for _ = 1, 10 do
		local s = at + away * rng:NextNumber(B.Fox.Stash[1] * 0.4, B.Fox.Stash[2] * 0.7) + right * rng:NextNumber(-1, 1) * B.Fox.Stash[2]
		local y = ground(s)
		if y and math.abs(y - at.Y) < 26 and (s - at).Magnitude > B.Fox.Stash[1] * 0.8 then
			local b = make("Fox", at, -away, away)
			if not b then return end
			b.stash = Vector3.new(s.X, y, s.Z)
			act(b, "sniff")
			return
		end
	end
end
function THINK.Fox(b, dt, now, list, _base, _speed)
	local D = B.Fox
	if b.state == "flee" then
		b.look = b.away; act(b, "run")
		if not step(b, b.away, D.Speed * 1.3 * dt, 4) or now - b.t > 6 then remove(b) end
		return
	elseif b.state == "glad" then
		if now - b.t > 5 then b.state = "flee"; b.t = now end
		return
	end
	local w, wd = nearest(list, b.pos, true)
	if not w then
		-- сидит и смотрит на проезжающих, тявкает: остановись
		local r, rd = nearest(list, b.pos)
		if b.state == "idle" and r and rd < 120 then
			b.look = flat(b.look:Lerp(flat(r.root.Position - b.pos), math.min(1, dt * 4))); act(b, "sit")
			if now > b.next then b.next = now + 3; doing(b, "bark") end
		end
		return
	end
	if b.state == "dug" then
		-- клад показала: сидит рядом и ждёт, пока раскопают
		if now - b.t > 1.8 then act(b, "sit"); b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4))) end
		return
	end
	if wd > D.Notice then return end
	if not b.told then b.told = true; notify(w.p, "The fox looks at you, then runs off. Follow it?", "info") end
	local stash = b.stash :: Vector3
	local left = ((stash - b.pos) * FLAT).Magnitude
	if left < 5 then
		-- прыгает свечкой и ныряет носом в снег: копать здесь
		b.state = "dug"; b.t = now; b.look = flat(stash - b.pos); act(b, "idle"); doing(b, "dive")
		notify(w.p, "The fox dives into the snow. Dig there!", "info")
		task.delay(0.8, function() if b.m.Parent then buried(b) end end)
		return
	end
	if wd < D.Lead then act(b, "idle"); walk(b, stash, D.Speed, dt)
	else -- отстали: садится, оглядывается и зовёт
		act(b, "sit"); b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4)))
		if now > b.next then b.next = now + 2.6; doing(b, "bark") end
	end
end

local FOOD: {[string]: boolean} = { Meat = true, Fish = true, Sausages = true, CanStew = true, CanFish = true }
function SPAWN.Husky(at, away)
	if RunState.sled() and (RunState.sled() :: Model):GetAttribute("Engine") == "Huskies" then SPAWN.Fox(at, away) return end
	local b = make("Husky", at, -away, away)
	if not b then return end
	local pr = prompt(b, "Feed", "the lost husky", B.Husky.FeedRange)
	pr.Triggered:Connect(function(p: Player)
		local m = heldItem(p)
		local id = m and m:GetAttribute("ItemId") :: string?
		if not m or not id or not FOOD[id] then
			notify(p, "It is hungry. Bring meat, sausages or fish", "warn") return
		end
		m:Destroy(); pr.Enabled = false
		local give = script.Parent:FindFirstChild("PartsService")
		give = give and give:FindFirstChild("GivePart")
		local ok, how = false, ""
		if give and give:IsA("BindableFunction") then ok, how = give:Invoke(p, "Huskies", true) end
		notifyAll(if ok then (if how == "mounted" then "The husky barks: its whole team pulls your sled now!" else "The husky brought its harness. Put it on the sled") else "The husky wags its tail", "good")
		b.state = "happy"; b.t = time(); act(b, "bow"); doing(b, "bark")
	end)
end
function THINK.Husky(b, dt, now, list, _base, _speed)
	if b.state == "flee" then
		b.look = b.away; act(b, "run")
		if not step(b, b.away, 30 * dt, 4) or now - b.t > 5 then remove(b) end
		return
	elseif b.state == "happy" then
		if now > b.next then b.next = now + 0.9; doing(b, "bark") end
		if now - b.t > 3.5 then remove(b) end
		return
	end
	local w, wd = nearest(list, b.pos)
	-- вдали воет, рядом служит на задних лапах
	act(b, if not w or wd > 34 or w.riding then (if now % 11 < 4.5 then "howl" else "idle") elseif wd < 11 then "beg" else "idle")
	if w and wd < 140 then
		b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4)))
		if not b.told and wd < 90 then b.told = true; notifyAll("A lost husky whines by the road", "info") end
		if not w.riding and wd > 7 and wd < 34 then walk(b, w.root.Position, 8, dt) end
	end
end

function SPAWN.Seal(at, away)
	for i = 1, rng:NextInteger(2, 3) do
		local p = at + Vector3.new(math.cos(i * 2.2) * 6, 0, math.sin(i * 2.2) * 6)
		local y = ground(p)
		local b = y and make("Seal", Vector3.new(p.X, y, p.Z), flat(Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))), away)
		if b then
			local left = B.Seal.Fish
			local pr = prompt(b, "Pet", "the seal", 9)
			pr.Triggered:Connect(function(p2: Player)
				if left <= 0 then return end
				left -= 1
				doing(b, "clap"); b.next = time() + 5; b.home = b.pos
				task.delay(1.5, function() if b.m.Parent then doing(b, "toss") end end)
				task.delay(2, function() if b.m.Parent then drop("Fish", b.pos + b.look * 6, 1) end end)
				p2:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p2:GetAttribute("Warmth") :: number?) or 0) + 5))
				notifyAll(("%s made friends with a seal: a fish as a gift"):format(p2.DisplayName), "good")
				if left <= 0 then pr.Enabled = false end
			end)
		end
	end
end
function THINK.Seal(b, dt, now, _list, _base, _speed)
	if b.state == "flee" then
		act(b, "slide")
		if now - b.t > 4 then remove(b) else step(b, b.away, 16 * dt, 3); b.look = b.away end
	elseif now > b.next then
		b.next = now + rng:NextNumber(5, 12)
		b.home = b.pos + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
	elseif ((b.home - b.pos) * FLAT).Magnitude > 0.5 and b.next - now > 3 then walk(b, b.home, 2, dt) end
end

---------------------------------------------------------------- йети
local GIFTS = {"Honey", "Dynamite", "FuelCan", "Battery", "FlareGun", "StickyGum"}
-- Pose — чем занят (по нему думает), Act и Do — как это выглядит
local function setPose(b: Beast, p: string?)
	if b.m:GetAttribute("Pose") == p then return end
	b.m:SetAttribute("Pose", p)
	if p == "throw" then act(b, "idle"); doing(b, "throw") else act(b, p or "idle") end
end
local function befriend(b: Beast, who: string?)
	local had = b.held ~= nil
	release(b)
	b.state = "friend"; b.t = time(); b.bait = nil
	setPose(b, "eat")
	if b.prompt then b.prompt.Enabled = false end
	RunState.addScrap(B.Yeti.Gift)
	drop(GIFTS[rng:NextInteger(1, #GIFTS)], b.pos + b.look * 6 - Vector3.yAxis * (b.high - 1), 1)
	notifyAll((if who then who .. " fed the yeti!" else "The yeti loved the meat!") .. " It left a gift" .. (if had then " and your part" else ""), "good")
end
function SPAWN.Yeti(at, away)
	for _, x in beasts do if x.kind == "Yeti" then return end end
	local b = make("Yeti", at, -away, away)
	if not b then return end
	b.state = "watch"
	prompt(b, "Feed", "the yeti", 15).Triggered:Connect(function(p: Player)
		local m = heldItem(p)
		local id = m and m:GetAttribute("ItemId") :: string?
		if not m or not id or not FOOD[id] then notify(p, "It is hungry. Bring meat, sausages or fish", "warn") return end
		m:Destroy()
		befriend(b, p.DisplayName)
	end)
end
local function goHome(b: Beast, now: number)
	b.state = "home"; b.t = now; setPose(b, nil)
end
local function roar(b: Beast, now: number)
	b.state = "roar"; b.t = now; setPose(b, "roar")
	Remotes.WolfAlert:FireAllClients("roar", b.pos)
	notifyAll("A YETI! It steals parts. Weld them or throw it meat", "warn")
end
-- только что сорванная деталь ещё летит: йети ловит её
local function catch(b: Beast, base: BasePart): boolean
	local now = workspace:GetServerTimeNow()
	for _, m in CollectionService:GetTagged("SledPartLoose") do
		local torn = m:GetAttribute("Torn") :: number?
		if not m:IsA("Model") or not torn or now - torn > 1.5 or m:GetAttribute("Carrier") then continue end
		local cf, size = m:GetBoundingBox()
		if (cf.Position - base.Position).Magnitude > 60 then continue end
		m:SetAttribute("Carrier", 0) -- занята: игроки её не возьмут, полёт в PartsService закончится сам
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false end end
		b.held = m
		-- длинной стороной поперёк груди
		b.grip = (if size.Z > size.X then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity) * cf:ToObjectSpace(m:GetPivot())
		local part = (Config.Parts :: any)[m:GetAttribute("PartId") or ""]
		notifyAll(("The yeti stole the %s! Shoot it or feed it"):format(if part then part.Title else "seat"), "bad")
		return true
	end
	return false
end
local function meatNear(pos: Vector3, r: number): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("ItemId") == "Meat" and m.PrimaryPart and not m:GetAttribute("Holder") and not m:GetAttribute("Attached")
			and m:IsDescendantOf(workspace) and (m.PrimaryPart.Position - pos).Magnitude < r then return m end
	end
	return nil
end
function THINK.Yeti(b, dt, now, list, base, _speed)
	local D = B.Yeti
	local function pose(p: string?) setPose(b, p) end
	local function face(at: Vector3) b.look = flat(b.look:Lerp(flat(at - b.pos), math.min(1, dt * 5))) end
	if b.state == "friend" then
		if now - b.t > 12 then remove(b)
		elseif now - b.t > 6.2 then pose(nil); walk(b, b.pos + b.away * 20, 12, dt)
		elseif now - b.t > 4 and b.m:GetAttribute("Pose") then pose(nil); doing(b, "wave") end -- поел и машет на прощание
		return
	elseif b.state == "smash" then
		-- кулаки над головой и об землю; удар на 0,63 с: успел отбежать — мимо
		local k = now - b.hop
		local walker = nearest(list, b.pos, true)
		if walker and k < 0.4 then face(walker.root.Position) end
		if k > 0.65 and not b.swung then
			b.swung = true
			local at = b.pos + b.look * 5
			for _, x in list do
				if not x.riding and ((x.root.Position - at) * FLAT).Magnitude < 9 then hurt(x, b.pos, D.Damage, D.Cold, 46, "The yeti knocked you down!") end
			end
		elseif k > 1.15 then b.state = b.back or "home"; b.swung = nil; b.next = now + (if b.state == "guard" then 2 else 1.2) end
		return
	end
	local function smash() b.back = b.state; b.state = "smash"; b.hop = now; b.swung = nil; doing(b, "slam") end
	-- мясо на снегу важнее всего
	if b.state ~= "watch" then
		if now > (b.baitAt or 0) then b.baitAt = now + 0.4; b.bait = meatNear(b.pos, 55) end
		local meat = b.bait
		if meat and meat.Parent and meat.PrimaryPart and not meat:GetAttribute("Holder") then
			pose(if b.held then "hold" else nil)
			if walk(b, meat.PrimaryPart.Position, D.Speed, dt) < 5 then meat:Destroy(); befriend(b) end
			return
		end
	end
	local w, wd = nearest(list, b.pos)
	if b.state == "watch" then
		if w and wd < 300 then face(w.root.Position) end
		if w and wd < (b.near or D.Wake) and now > b.next and RunState.get("Event") ~= "Midnight" then roar(b, now) end -- во время курантов дорога свободна
	elseif b.state == "roar" then
		if w then face(w.root.Position) end
		if now - b.t > 1.3 then b.state = "throw"; b.balls = D.Balls; b.next = now; b.turned = 0; pose(nil) end
	elseif b.state == "throw" then
		if not w or wd > 300 then goHome(b, now) return end
		face(w.root.Position)
		if b.m:GetAttribute("Pose") == "throw" then
			if now > b.t then
				pose(nil); b.next = now + D.Every; b.balls = (b.balls or 1) - 1
				hurl(b, w, base, "YetiSnowball", 1.3, true)
			end
		elseif wd < D.Near or (b.balls or 0) <= 0 then b.state = "chase"; b.t = now
		elseif now > b.next then pose("throw"); b.t = now + 1 end -- снежок уходит с руки на первой секунде броска
	elseif b.state == "chase" then
		if not w or now - b.t > D.Chase or wd > (if b.near then b.near + 40 else 260) or nearFire(b.pos, 22) then goHome(b, now) return end
		local walker, fd = nearest(list, b.pos, true)
		if walker and fd < 30 then
			if fd > 10 then walk(b, walker.root.Position, D.Speed, dt)
			elseif now > b.next then smash() end
		elseif base then
			local gap = ((base.Position - b.pos) * FLAT).Magnitude
			if gap > 11 then walk(b, base.Position + base.AssemblyLinearVelocity * math.clamp(gap / D.SledSpeed, 0, 1.2), D.SledSpeed, dt) return end
			doing(b, "grab")
			if SledLook.steal(base.Parent :: Model) then b.state = "grab"; b.t = now
			else hitSled(D.Crash, b.pos, "The yeti hit the sled!"); goHome(b, now) end
		end
	elseif b.state == "grab" then
		if base and catch(b, base) then
			b.state = "run"; b.t = now; b.lost = 0; pose("hold")
			-- в лес с той стороны, где стоит, чтобы не бежать через сани
			local side = flat(b.pos - base.Position)
			local out = if b.away:Dot(side) >= 0 then b.away else -b.away
			b.lair = b.pos + out * 110
		elseif now - b.t > 1.2 then goHome(b, now) end
	elseif b.state == "run" then
		if walk(b, b.lair :: Vector3, 30, dt) < 4 or now - b.t > D.Run then b.state = "guard"; b.t = now; pose("guard") end
	elseif b.state == "guard" then
		local walker, fd = nearest(list, b.pos, true)
		if walker and fd < 60 then face(walker.root.Position) end
		if walker and fd < 11 and now > b.next then smash()
		elseif now - b.t > D.Guard then
			release(b); notifyAll("The yeti got bored and dropped your part", "info"); goHome(b, now)
		end
	else
		if walk(b, b.home, D.Speed, dt) < 3 or now - b.t > 12 then b.state = "watch"; b.next = now + 25 end
	end
end

---------------------------------------------------------------- выстрелы и взрывы
local function wound(b: Beast, by: Player, damage: number, dir: Vector3)
	local now = time()
	if b.kind == "BearMother" or b.kind == "BearCub" then
		local mother = if b.kind == "BearMother" then b else b.mate
		if mother then mother.group.enrage(now) end
		if b.kind == "BearCub" then doing(b, "flinch") return end
	end
	if b.kind == "Fox" or b.kind == "Husky" or b.kind == "Seal" or b.kind == "RaceDog" or b.kind == "RoadSeal" then
		if b.state ~= "flee" then
			b.state = "flee"; b.t = now
			if b.prompt then b.prompt.Enabled = false end
			notify(by, "It ran away. It only wanted to be friends", "warn")
		end
		return
	end
	if b.state == "sleep" and b.kind == "PolarBear" then wakeBear(b, now) end
	b.hp -= damage
	if b.hp > 0 then doing(b, "flinch") end
	if b.kind == "Yeti" and b.hp > 0 then
		if b.state == "watch" then roar(b, now)
		elseif b.held then
			b.lost = (b.lost or 0) + damage
			if b.lost :: number >= B.Yeti.Drop then
				release(b); goHome(b, now)
				notifyAll(("%s made the yeti drop the part!"):format(by.DisplayName), "good")
			end
		end
	end
	if b.hp > 0 then return end
	if b.kind == "Yeti" then
		local D = B.Yeti
		setPose(b, nil)
		fall(b, dir); drop("Meat", b.pos - Vector3.yAxis * (b.high - 1.5), D.Meat); RunState.addScrap(D.Scrap)
		RunState.giveAll(("%s beat the yeti: +%d scrap, +{n} snowflakes"):format(by.DisplayName, D.Scrap), D.Flakes, "good")
		return
	end
	if b.kind == "PolarBear" then
		fall(b, dir); drop("Meat", b.pos, B.PolarBear.Meat); RunState.addScrap(B.PolarBear.Scrap)
		notifyAll(("%s took down the bear: meat and +%d scrap"):format(by.DisplayName, B.PolarBear.Scrap), "good")
	elseif b.kind == "IceGolem" then
		local D = B.IceGolem
		local at = b.pos - Vector3.yAxis * b.high
		remove(b); Remotes.PuzzleFx:FireAllClients("ice", at)
		RunState.addScrap(D.Scrap)
		-- на месте остаётся кристалл: его добивают киркой
		local k = Dress.put("GlowCrystal", CFrame.new(at), workspace.Track:FindFirstChild("Section_" .. tostring(RunState.get("Stage"))) or workspace, 0.8)
		if k then k.Name = "CrystalNode"; k:SetAttribute("HP", Config.Places.CrystalHits); CollectionService:AddTag(k, "CrystalNode") end
		RunState.giveAll(("%s shattered the golem: +%d scrap, +{n} snowflakes"):format(by.DisplayName, D.Scrap), D.Flakes, "good")
	else
		local at = b.pos
		remove(b); slimeBlast(at); RunState.addScrap(B.LavaSlime.Scrap)
	end
end
RunState.WolfShot.Event:Connect(function(by: Player, model: Model, damage: number, dir: Vector3)
	for _, b in beasts do if b.m == model then wound(b, by, damage, dir) return end end
end)
RunState.Blast.Event:Connect(function(by: Player, pos: Vector3, radius: number, damage: number)
	for i = #beasts, 1, -1 do
		local b = beasts[i]
		if b and (b.pos - pos).Magnitude < radius + 4 then wound(b, by, damage, b.pos - pos) end
	end
end)

-- салют пиротехника: кто нападал, бросает и уходит; спящих не будит, мирных не трогает
RunState.Scare.Event:Connect(function(pos: Vector3, radius: number, calm: number)
	local now = time()
	for _, b in beasts do
		if (b.pos - pos).Magnitude > radius then continue end
		if b.kind == "PolarBear" and (b.state == "up" or b.state == "chase" or b.state == "hit") then
			b.swung = nil; b.state = "home"; b.next = now + calm; act(b, "idle"); doing(b, "flinch")
		elseif b.kind == "Yeti" and (b.state == "roar" or b.state == "throw" or b.state == "chase" or b.state == "grab" or b.state == "smash" and b.back ~= "guard") then
			b.swung = nil; b.back = nil
			doing(b, "flinch"); goHome(b, now)
		elseif b.kind == "IceGolem" and b.state ~= "sleep" then
			b.state = "awake"; b.t = 0; b.next = now + calm; doing(b, "flinch")
		elseif b.kind == "LavaSlime" then b.hop = 0; b.next = now + calm end
	end
end)

---------------------------------------------------------------- встречи по дороге
type Meet = { at: number, kind: string }
local plans: {[number]: {Meet}} = {}
local function planFor(stage: number, sec: any): {Meet}
	local list: {Meet} = {}
	plans[stage] = list
	if RunState.admin.calm == stage then return list end
	local weights: {[string]: number} = {}
	for k, v in B.Any :: {[string]: number} do weights[k] = v end
	for k, v in ((B.Where :: any)[sec.biome.Id] or {}) :: {[string]: number} do weights[k] = v end
	if stage < B.Yeti.From then weights.Yeti = nil :: any end
	local D = Config.Difficulty
	local diff = math.min(RunState.diff(stage), math.clamp((stage - 1) / (D.FullAt - 1), 0, 1)) -- зверей не больше, чем в Medium
	local n = math.floor(B.PerSection[1] + (B.PerSection[2] - B.PerSection[1]) * diff + 0.5)
	local from, to = sec.startDist + (if stage == 1 then 700 else 260), sec.endDist - 420
	local last = ""
	for i = 1, n do
		local total = 0
		for k, w in weights do if k ~= last then total += w end end
		local x = rng:NextNumber() * total
		for k, w in weights do
			if k == last then continue end
			x -= w
			if x <= 0 then last = k break end
		end
		table.insert(list, { at = from + (to - from) * (i - rng:NextNumber(0.2, 0.8)) / n, kind = last })
		if last == "Yeti" then weights.Yeti = nil :: any end -- один на участок
	end
	return list
end
local function roadPoint(sec: any, at: number): (Vector3?, Vector3)
	local sp = sec.spine
	for k = 1, #sp - 1 do
		local a, b = sp[k], sp[k + 1]
		if at >= a.dist and at <= b.dist and b.dist > a.dist then return a.pos:Lerp(b.pos, (at - a.dist) / (b.dist - a.dist)), flat(b.pos - a.pos) end
	end
	return nil, Vector3.zAxis
end
---------------------------------------------------------------- события на дороге
-- где ставим: half — половина дороги, off — от её оси до зверя, sec и at — участок и место на нём (заполняет place)
local spot = { half = 30, off = 0, sec = nil :: any, at = 0 }
-- событие стоит у самой обочины, тюлени — прямо на дороге
local NEAR: {[string]: {number}} = { BearFamily = {5, 12}, HuskyRace = {4, 8} }
local function onGround(p: Vector3): Vector3
	return Vector3.new(p.X, ground(p) or p.Y, p.Z)
end

-- Медведица с медвежонком: сани близко — выходят на дорогу. Посреди дороги медвежонок садится играть, мать ждёт его.
-- Пропустили — медвежонок откопает подарок. Задели, выстрелили или подошли пешком к медвежонку — мать гонится.
function SPAWN.BearFamily(at, away)
	local right = away:Cross(Vector3.yAxis)
	local far = onGround(at - away * spot.off * 2)
	if math.abs(far.Y - at.Y) > 12 then return end
	local b = make("BearMother", at, -away, away)
	if not b then return end
	local c = make("BearCub", onGround(at + away * 8 + right * 4), -away, away)
	if not c then remove(b) return end
	b.mate, c.mate, b.far, c.far = c, b, far, onGround(far + right * 5)
	c.lost = spot.off + 2 -- столько ему останется до той стороны, когда он дойдёт до середины
	act(b, "sniff"); act(c, "sit")
	local g = { seen = false, enrage = nil :: any }
	b.group = g; c.group = g
	function g.enrage(now: number)
		if b.kind ~= "BearMother" then return end
		b.kind = "PolarBear"; b.home = far; b.state = "up"; b.t = now
		c.state = "flee"; c.t = now
		act(b, "idle"); doing(b, "roar"); act(c, "run")
		notifyAll("You scared the cub! The mother is furious", "bad")
	end
end
function THINK.BearMother(b, dt, now, list, base, speed)
	local D, c = B.BearFamily, b.mate :: Beast
	local g, far = b.group, b.far :: Vector3
	if b.state == "gone" then
		if now - b.t > 2.6 then act(b, "idle"); walk(b, b.pos - b.away * 30, D.Speed, dt) end
		if now - b.t > 14 then remove(b) end
		return
	end
	local gap = gapTo(base, b.pos)
	-- к медвежонку подошли пешком: мать злится, даже если сани стоят далеко
	local _, wd = nearest(list, c.pos, true)
	if wd < D.Personal then g.enrage(now) return end
	if b.state == "idle" then
		if gap > D.Start or speed < 3 and gap > 70 or RunState.get("Event") == "Midnight" then return end -- во время курантов дорога свободна
		b.state = "cross"; b.t = now; c.state = "cross"; act(b, "idle"); act(c, "idle"); doing(b, "bark")
		notifyAll("A bear and her cub cross the road. Slow down!", "warn")
		return
	end
	if gap < 120 then g.seen = true end
	-- задели
	local ram = speed > 9 and gap < 3.5
	if ram or (speed > 6 and gapTo(base, c.pos) < 2.5) then
		if ram then hitSled(B.PolarBear.Crash, b.pos, "You hit a bear!") end
		g.enrage(now) return
	end
	local behind = (b.pos - c.pos):Dot(-b.away)
	local left = ((far - b.pos) * FLAT).Magnitude
	if behind > 13 or left < 3 then
		-- оборачивается и зовёт
		act(b, "alert"); b.look = flat(b.look:Lerp(flat(c.pos - b.pos), math.min(1, dt * 3)))
		if now > b.next then b.next = now + 2.2; doing(b, "bark") end
	else act(b, "idle"); walk(b, far, D.Speed, dt) end
	if left < 3 and c.state == "there" or now - b.t > 45 then
		b.state = "gone"; b.t = now; c.state = "gone"; c.t = now
		if g.seen then
			doing(c, "dig")
			task.delay(1.6, function()
				if not c.m.Parent then return end
				drop("Honey", c.pos + b.away * 3, 1); doing(c, "bark")
				RunState.giveAll("They crossed safely. The cub dug up honey for you: +{n} snowflakes", D.Flakes, "good")
			end)
		end
	end
end
function THINK.BearCub(b, dt, now, list, _base, _speed)
	local D, far = B.BearFamily, b.far :: Vector3
	if b.state == "flee" then
		walk(b, b.pos - b.away * 30, 26, dt)
		if now - b.t > 6 then remove(b) end
	elseif b.state == "gone" then
		if now - b.t > 3 then act(b, "idle"); walk(b, b.pos - b.away * 30, D.Speed * 1.1, dt) end
		if now - b.t > 14 then remove(b) end
	elseif b.state == "cross" then
		local left = ((far - b.pos) * FLAT).Magnitude
		if not b.told and left < (b.lost or 40) then
			-- дошёл до середины — и уселся
			b.told = true; b.state = "play"; b.t = now; act(b, "sit")
		elseif left < 3 then b.state = "there"; act(b, "sit")
		else act(b, "idle"); walk(b, far, D.Speed * 1.05, dt) end
	elseif b.state == "play" then
		local w = nearest(list, b.pos)
		if w then b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 3))) end
		local k = now - b.t
		if k > 1.4 and not b.swung then b.swung = true; act(b, "stand") end
		if k > D.Play then b.state = "cross"; doing(b, "bark") end
	end
end

-- Три хаски бегут рядом с санями. Кто впереди к концу гонки, тот и победил
function SPAWN.HuskyRace(at, away)
	local s = RunState.sled()
	local right = away:Cross(Vector3.yAxis)
	local g = { sec = spot.sec, at = spot.at, half = spot.half, run = false, t = 0, dist = 0, dogs = {} :: {Beast}, done = false }
	for i = 1, 3 do
		local d = make("RaceDog", onGround(at + right * (i - 2) * 6), -away, away)
		if d then d.group = g; d.balls = i; act(d, "sit"); table.insert(g.dogs, d) end
	end
	if not s and #g.dogs == 0 then return end
end
function THINK.RaceDog(b, dt, now, _list, base, speed)
	local D, g = B.HuskyRace, b.group
	local i = b.balls :: number
	if b.state == "flee" then
		act(b, "run")
		walk(b, b.pos + b.away * 30, 26, dt)
		if now - b.t > 5 then remove(b) end
		return
	elseif b.state == "glad" then
		if base then b.look = flat(b.look:Lerp(flat(base.Position - b.pos), math.min(1, dt * 5))) end
		if now - b.t > 6 then b.state = "flee"; b.t = now end
		return
	end
	if not g.run then
		if base then
			b.look = flat(b.look:Lerp(flat(base.Position - b.pos), math.min(1, dt * 4)))
			local gap = gapTo(base, b.pos)
			if gap < 150 and now > b.next then b.next = now + 1.2 + i * 0.4; act(b, "bow"); doing(b, "bark") end
			if i == 1 and gap < 55 and speed > 5 then
				g.run = true; g.t = now; g.dist = math.max(g.at, ((RunState.get("Distance") :: number?) or 0) + 6)
				notifyAll("Huskies want to race! Stay ahead of them", "warn")
			end
		end
		return
	end
	local mine = (RunState.get("Distance") :: number?) or 0
	if i == 1 then g.dist += (D.Speed + D.Sway * math.sin((now - g.t) * 0.9)) * math.min(1, (now - g.t) / 1.5 + 0.4) * dt end
	local p, dir = roadPoint(g.sec, g.dist - (i - 1) * 7)
	local over = now - g.t > D.Time or not p
	if over then
		if not g.done then
			g.done = true
			local win = mine > g.dist - 4
			if win then
				RunState.addScrap(D.Scrap)
				RunState.giveAll(("You outran the huskies! +{n} snowflakes, +%d scrap"):format(D.Scrap), D.Flakes, "good")
			else notifyAll("The huskies win this one. Faster next time!", "info") end
			for _, d in g.dogs do
				d.state = "glad"; d.t = now + rng:NextNumber(0, 0.6)
				act(d, if win then "bow" else "howl"); doing(d, "bark")
			end
		end
		return
	end
	act(b, "run")
	-- бегут по краю дороги, с той стороны, где ждали
	local side = b.away:Dot(dir:Cross(Vector3.yAxis))
	local to = (p :: Vector3) + dir:Cross(Vector3.yAxis) * (if side >= 0 then 1 else -1) * (math.min(g.half - 5, 17) + (i % 2) * 5)
	local far = ((to - b.pos) * FLAT).Magnitude
	if far > 90 then b.pos = onGround(to) + Vector3.yAxis * b.high -- застряла: догоняет сразу
	else walk(b, to, math.clamp(far * 3, 0, D.Speed * 1.6), dt) end
	if far < 4 then b.look = flat(b.look:Lerp(dir, math.min(1, dt * 6))) end
	if now > b.next then b.next = now + rng:NextNumber(1.6, 3.4); doing(b, "bark") end
end

-- Тюлени разлеглись на дороге. Подъехал тихо — хлопают, кидают рыбу и уползают; влетел — разъезжаются на брюхе, кто не успел — под полозья
function SPAWN.SealRoad(at, away)
	local g = { fish = B.SealRoad.Fish, told = false, scared = false }
	local along = away:Cross(Vector3.yAxis)
	for i = 1, 5 do
		local p = onGround(at + away * ((i - 3) / 2.4 * (spot.half - 7)) + along * rng:NextNumber(-9, 9))
		local b = make("RoadSeal", p, flat(Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))), away * (if i > 3 or i == 3 and rng:NextNumber() < 0.5 then 1 else -1))
		if b then b.group = g; b.lost = spot.half; act(b, if i % 2 == 0 then "idle" else "sleep") end
	end
end
function THINK.RoadSeal(b, dt, now, _list, base, speed)
	local D, g = B.SealRoad, b.group
	local gap = gapTo(base, b.pos)
	if b.state == "flee" or b.state == "slide" then
		-- скользит с дороги, постепенно тормозя
		act(b, "slide")
		local k = now - b.t
		local dir = flat(b.away + b.look * 0.2)
		b.look = flat(b.look:Lerp(dir, math.min(1, dt * 7)))
		if k > 0.25 and k < 2.6 then step(b, dir, 34 * (1 - k / 2.8) * dt, 4) end
		if gap < 2 and speed > 12 and not b.told then
			b.told = true; doing(b, "flinch")
			hitSled(D.Crash, b.pos, "You bumped into the seals!")
		end
		if k > 3 then act(b, "alert") end
		if k > 9 then remove(b) end
		return
	end
	if gap < 170 and not g.told and speed > 3 then g.told = true; notifyAll("Seals are napping on the road. Slow down!", "warn") end
	if b.state == "idle" then
		if gap < 18 + speed * 0.45 and speed > D.Quiet then
			b.state = "slide"; b.t = now; doing(b, "bark"); g.scared = true
		elseif gap < 34 then
			b.state = "clap"; b.t = now + rng:NextNumber(0, 0.9); act(b, "alert")
		end
	elseif b.state == "clap" then
		if speed > D.Quiet and gap < 16 then b.state = "slide"; b.t = now; doing(b, "bark") return end
		if base then b.look = flat(b.look:Lerp(flat(base.Position - b.pos), math.min(1, dt * 4))) end
		local k = now - b.t
		if k > 0.4 and not b.swung then
			b.swung = true; doing(b, "clap")
		elseif k > 2.1 and not b.back then
			b.back = "tossed"
			if g.fish > 0 and not g.scared then
				g.fish -= 1; doing(b, "toss")
				task.delay(0.5, function() if b.m.Parent then drop("Fish", b.pos + b.look * 6, 1) end end)
				if g.fish == 0 then notifyAll("The seals liked your manners: fish for the crew!", "good") end
			end
		elseif k > 3.4 then
			act(b, "idle")
			walk(b, b.pos + b.away * 20, 8, dt)
			if k > 13 then b.state = "slide"; b.t = now - 3 end
		end
	end
end

local function place(kind: string, sec: any, at: number): boolean
	local p, dir = roadPoint(sec, at)
	if not p then return false end
	local half = ((sec.biome.width :: number?) or 60) / 2
	spot.half, spot.sec, spot.at, spot.off = half, sec, at, 0
	if kind == "SealRoad" then
		local y = ground(p)
		if not y or math.abs(y - p.Y) > 6 then return false end
		SPAWN.SealRoad(Vector3.new(p.X, y, p.Z), dir:Cross(Vector3.yAxis))
		return true
	end
	local side_ = NEAR[kind] or B.Side
	for try = 1, 14 do
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local away = dir:Cross(Vector3.yAxis) * side
		local off = half + rng:NextNumber(side_[1], side_[2])
		local q = p + away * off + dir * rng:NextNumber(-25, 25)
		local y = ground(q)
		if y and math.abs(y - p.Y) < (if try < 9 then 10 else 18) then
			local n = workspace:Raycast(Vector3.new(q.X, y + 4, q.Z), Vector3.yAxis * -8, feet)
			if n and n.Normal.Y > 0.86 and n.Instance == workspace.Terrain then
				-- медведица переходит дорогу: там, где между обочинами нет ям
				if kind == "BearFamily" and try < 13 and not clearWay(Vector3.new(q.X, y, q.Z), q - away * off * 2) then continue end
				spot.off = off
				SPAWN[kind](Vector3.new(q.X, y, q.Z), away)
				return true
			end
		end
	end
	return false
end
RunState.field = { people = people, hurt = hurt, hitSled = hitSled, ground = ground, roadPoint = roadPoint,
	spawn = function(kind: string, at: Vector3, away: Vector3, near: number?, guard: boolean?) -- spawn: TitanService, TaskService
		local had = #beasts
		if SPAWN[kind] then SPAWN[kind](at, away) end
		for i = had + 1, #beasts do beasts[i].near = near; beasts[i].guard = guard end
	end }
-- проверка из Studio: workspace.DebugBeast = "kill" — застрелить всех; "hurt" — ранить всех на 2; workspace.DebugBeast = "PolarBear" — встреча в 130 метрах впереди
workspace:GetAttributeChangedSignal("DebugBeast"):Connect(function()
	local kind = workspace:GetAttribute("DebugBeast")
	if type(kind) ~= "string" then return end
	if kind == "clear" then
		for _, b in table.clone(beasts) do remove(b) end
		workspace:SetAttribute("DebugBeast", nil)
		return
	end
	if kind == "kill" or kind == "hurt" then
		for _, b in table.clone(beasts) do wound(b, Players:GetPlayers()[1], if kind == "kill" then 99 else 2, Vector3.xAxis) end
		workspace:SetAttribute("DebugBeast", nil)
	end
	if not SPAWN[kind] then return end
	local dist = (RunState.get("Distance") :: number?) or 0
	workspace:SetAttribute("DebugSpot", nil)
	for _, b in table.clone(beasts) do if b.kind == kind and kind == "Yeti" then remove(b) end end
	-- рядом с обрывом зверя не поставить: ищем место дальше по дороге
	local had = #beasts
	for _, d in {130, 100, 160, 200, 240, 300, 360, 130, 160, 200, 240, 300} do
		-- лиса может не появиться и на ровном месте: ей нужен ещё тайник
		if RunState.section and place(kind, RunState.section, dist + d) and #beasts > had then
			workspace:SetAttribute("DebugSpot", beasts[#beasts].pos) -- куда смотреть (AdminService)
			break
		end
	end
	workspace:SetAttribute("DebugBeast", nil)
end)

local function clear()
	for i = #beasts, 1, -1 do
		local held = beasts[i].held
		if held then held:Destroy() end
		beasts[i].m:Destroy()
	end
	table.clear(beasts)
	for _, s in flying do s.m:Destroy() end
	table.clear(flying)
end
RunState.RunReset.Event:Connect(function() clear(); table.clear(plans) end)

local planAt = 0
RunService.Heartbeat:Connect(function(dt)
	local now = time()
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local state = RunState.get("State")
	if now > planAt then
		planAt = now + 0.5
		local sec = RunState.section
		if state == "Riding" and sec and base then
			local dist = (RunState.get("Distance") :: number?) or 0
			local stage = (RunState.get("Stage") :: number?) or 1
			for i = stage, stage + 1 do
				local s = RunState.sections[i]
				if not s or s.final or not s.biome then continue end
				local plan = plans[i] or planFor(i, s)
				for k = #plan, 1, -1 do
					if plan[k].at < dist + B.Ahead then
						local meet = table.remove(plan, k) :: Meet
						if meet.at > dist + 90 then place(meet.kind, s, meet.at) end
						break
					end
				end
			end
		end
		if base then
			-- у поляны ждёт и тогда, когда сани остались далеко у ворот: тропа бывает длиннее 600
			for i = #beasts, 1, -1 do if (beasts[i].pos - base.Position).Magnitude > (if beasts[i].guard then 1000 else B.Behind + 80) then remove(beasts[i]) end end
		end
	end
	if #beasts == 0 and #flying == 0 then return end
	if state ~= "Riding" and state ~= "Camp" then return end
	local list = people()
	local speed = if base then base.AssemblyLinearVelocity.Magnitude else 0
	for _, b in table.clone(beasts) do
		THINK[b.kind](b, dt, now, list, base, speed)
		if b.body.Anchored and b.m.Parent then
			local y = -b.sink
			if b.kind == "LavaSlime" and b.hop > 0 then y += math.sin(b.hop / 0.55 * math.pi) * 5 end
			b.body.CFrame = CFrame.lookAlong(b.pos + Vector3.yAxis * y, b.look)
			if b.held and b.held.Parent and b.grip then b.held:PivotTo(b.body.CFrame * CFrame.new(0, 0.4, -4.4) * b.grip) end
		end
	end
	flyShards(dt, list, base)
end)
