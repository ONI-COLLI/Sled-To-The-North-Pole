--!strict
-- Звери у дороги, у каждого своё дело:
--  PolarBear — спит; разбудишь (подошёл, проехал рядом, выстрелил) — гонится, бьёт пешего и сани. Мясо
--  IceGolem  — похож на глыбу льда; рядом оживает и кидает льдины в сани. Рассыпается на кристалл и снежинки
--  LavaSlime — прыгает к дороге и взрывается о сани или человека
--  Fox       — ведёт к тайнику, если идти за ней
--  Husky     — потерявшийся вожак упряжки: накормишь мясом или рыбой — впряжёт в сани всю команду
--  Seal      — погладишь, поделится рыбой
-- Тело — неподвижная невидимая коробка, её двигает сервер; лапы и голову шевелит WolfFX. Все лежат в workspace.Wolves:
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
local BODY: {[string]: {High: number, Size: Vector3, Scale: number?}} = {
	PolarBear = { High = 3.4, Size = Vector3.new(3.6, 4, 8.4) },
	IceGolem = { High = 5.6, Size = Vector3.new(6, 9, 9) },
	LavaSlime = { High = 1.8, Size = Vector3.new(3.6, 3.2, 5) },
	Fox = { High = 1.3, Size = Vector3.new(1.1, 1.3, 3) },
	Husky = { High = 1.7, Size = Vector3.new(1.4, 1.6, 3.4) },
	Seal = { High = 1.2, Size = Vector3.new(2, 1.8, 4.6) },
}
type Beast = { kind: string, m: Model, body: BasePart, pos: Vector3, look: Vector3, high: number, hp: number, state: string, t: number, home: Vector3, away: Vector3,
	next: number, hop: number, sink: number, stash: Vector3?, told: boolean?, prompt: ProximityPrompt?, turned: number }
local beasts: {Beast} = {}

local function make(kind: string, at: Vector3, look: Vector3, away: Vector3): Beast?
	local src = Dress.source(kind)
	local def = BODY[kind]
	if not src then return nil end
	local m = Instance.new("Model"); m.Name = kind
	local body = Instance.new("Part"); body.Name = "Body"; body.Size = def.Size; body.Transparency = 1; body.Anchored = true
	body.CanCollide = false; body.CanQuery = false; body.CanTouch = false; body.Parent = m
	local model = src:Clone()
	model:PivotTo(CFrame.new(0, -def.High, 0))
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.Anchored = false
			d.Parent = m
		end
	end
	model:Destroy()
	AnimalRig.rig(m, body, kind, CFrame.new(0, -def.High, 0), 1)
	m.PrimaryPart = body
	local pos = at + Vector3.yAxis * def.High
	m:PivotTo(CFrame.lookAlong(pos, look))
	m.Parent = folder
	local b: Beast = { kind = kind, m = m, body = body, pos = pos, look = look, high = def.High, hp = (B[kind].HP :: number?) or 2, state = "idle", t = 0, home = at, away = away,
		next = 0, hop = 0, sink = 0, turned = 0 }
	table.insert(beasts, b)
	return b
end
local function remove(b: Beast)
	local i = table.find(beasts, b)
	if i then table.remove(beasts, i) end
	b.m:Destroy()
end
local function fall(b: Beast, dir: Vector3)
	local i = table.find(beasts, b); if i then table.remove(beasts, i) end
	b.m:SetAttribute("Dead", true); b.m:SetAttribute("Sleep", nil)
	if b.prompt then b.prompt:Destroy() end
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
	if not s or not base or s:GetAttribute("Broken") or os.clock() < sledAt then return false end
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
-- идти к точке; упёрся — пробует обойти сбоку
local function walk(b: Beast, to: Vector3, speed: number, dt: number): number
	local d = (to - b.pos) * FLAT
	if d.Magnitude < 0.3 then return d.Magnitude end
	local dir = d.Unit
	b.look = flat(b.look:Lerp(dir, math.min(1, dt * 6)))
	local dist = math.min(speed * dt, d.Magnitude)
	if not step(b, dir, dist, 3) then
		b.turned = if b.turned == 0 then (if rng:NextNumber() < 0.5 then 1 else -1) else b.turned
		local side = Vector3.new(-dir.Z, 0, dir.X) * b.turned
		if not step(b, side, dist, 3) then b.turned = -b.turned end
	end
	return d.Magnitude
end

---------------------------------------------------------------- поведение: THINK[kind](зверь, dt, время, люди, сани, скорость саней)
local THINK: {[string]: (Beast, number, number, {Walker}, BasePart?, number) -> ()} = {}
local SPAWN: {[string]: (Vector3, Vector3) -> ()} = {} -- (место, направление от дороги)

function SPAWN.PolarBear(at, away)
	local b = make("PolarBear", at, flat(away:Cross(Vector3.yAxis)), away)
	if b then b.state = "sleep"; b.sink = 2.3; b.m:SetAttribute("Sleep", true) end
end
local function wakeBear(b: Beast, now: number)
	b.state = "up"; b.t = now
	b.m:SetAttribute("Sleep", nil)
	Remotes.WolfAlert:FireAllClients("bite", b.pos)
	notifyAll("🐺 You woke a polar bear! Run or fight", "warn")
end
function THINK.PolarBear(b, dt, now, list, base, speed)
	local D = B.PolarBear
	if b.state == "sleep" then
		local _, wd = nearest(list, b.pos, true)
		local s = base and base.Parent
		local motor = s and Config.Motors[s:GetAttribute("Engine") or ""]
		local loud = s and ((s:GetAttribute("EngineOn") == true and motor and motor.Loud) or speed > 45)
		if wd < D.Wake or (loud and base and (base.Position - b.pos).Magnitude < D.Hear) then wakeBear(b, now) end
		return
	end
	b.sink = math.max(0, b.sink - dt * 3)
	if b.state == "up" then
		if now - b.t > 0.9 then b.state = "chase"; b.t = now end
	elseif b.state == "chase" then
		local w, wd = nearest(list, b.pos, true)
		local rider = false
		if not w or wd > 90 then w, wd = nearest(list, b.pos); rider = true end
		if not w or now - b.t > D.Chase or wd > 200 or nearFire(b.pos, 22) then b.state = "home" return end
		if wd > (if rider then 7 else 4.5) then walk(b, w.root.Position, if rider then D.SledSpeed else D.Speed, dt)
		elseif now > b.next then
			b.next = now + 1.6
			Remotes.WolfAlert:FireAllClients("bite", b.pos)
			if rider then
				if hitSled(D.Crash, b.pos, "The bear hit the sled!") then b.state = "home" end
			else hurt(w, b.pos, D.Damage, D.Cold, 40, "The bear knocked you down!") end
		end
	else
		if walk(b, b.home, D.Speed * 0.6, dt) < 2 then b.state = "sleep"; b.m:SetAttribute("Sleep", true) end
	end
	if b.state == "sleep" then b.sink = 2.3 end
end

function SPAWN.IceGolem(at, away)
	local b = make("IceGolem", at, -away, away)
	if b then b.state = "sleep"; b.sink = 3.2; b.m:SetAttribute("Pose", "sleep") end
end
local flying: {{m: Model, from: Vector3, vel: Vector3, t: number, b: Beast}} = {}
local G = 70 -- тяжесть для льдины
function THINK.IceGolem(b, dt, now, list, base, _speed)
	local D = B.IceGolem
	local w, wd = nearest(list, b.pos)
	if b.state == "sleep" then
		if w and wd < D.Wake then
			b.state = "awake"; b.t = now; b.next = now + 1.6
			b.m:SetAttribute("Pose", nil)
			notifyAll("That was not a rock! An ice golem wakes", "warn")
			Remotes.WolfAlert:FireAllClients("hit", b.pos)
		end
		return
	end
	b.sink = math.max(0, b.sink - dt * 3)
	if not w or wd > D.Range then return end
	b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 3)))
	if b.state == "throw" then
		if now < b.t then return end
		b.state = "awake"; b.next = now + D.Every; b.m:SetAttribute("Pose", nil)
		-- в сани целит с упреждением, в пешего — туда, где он стоит
		local from = b.pos + Vector3.yAxis * 6
		local target = w.root
		local vel = if w.riding and base then base.AssemblyLinearVelocity else Vector3.zero
		local T = math.clamp((target.Position - from).Magnitude / 85, 0.8, 2.4)
		local aim = target.Position + vel * T * 0.92 + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
		local shard = Dress.put("BigShard", CFrame.new(from), folder.Parent :: Instance, 1.5)
		if shard then table.insert(flying, { m = shard, from = from, vel = (aim - from) / T + Vector3.yAxis * G * T / 2, t = 0, b = b }) end
	elseif now > b.next then
		b.state = "throw"; b.t = now + 0.85; b.m:SetAttribute("Pose", "throw")
	elseif not w.riding and wd > 14 then walk(b, w.root.Position, D.Speed, dt) end
end
local function flyShards(dt: number, list: {Walker}, base: BasePart?)
	for i = #flying, 1, -1 do
		local s = flying[i]
		s.t += dt
		local p = s.from + s.vel * s.t - Vector3.yAxis * G * s.t * s.t / 2
		s.m:PivotTo(CFrame.new(p) * CFrame.Angles(s.t * 5, s.t * 3, 0))
		local y = ground(p) or -1e5
		local D = B.IceGolem
		local onSled = base ~= nil and (base.Position - p).Magnitude < D.Radius
		if p.Y <= y + 1 or onSled or s.t > 5 then
			table.remove(flying, i); s.m:Destroy()
			Remotes.PuzzleFx:FireAllClients("ice", p)
			if base and (base.Position - p).Magnitude < D.Radius + 2 then hitSled(D.Crash, s.from, "An ice boulder hit the sled!") end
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
	local atSled = base ~= nil and w.riding and (base.Position - b.pos).Magnitude < 8 and speed > 4
	if atSled or (not w.riding and wd < 4.5) then
		local pos = b.pos
		remove(b); boom(pos)
		if atSled then hitSled(D.Crash, pos, "A lava slime blew up on the sled!") else hurt(w, pos, D.Damage, -15, 38, "The slime blew up!") end
	end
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
			local chest = Dress.place("Stash", CFrame.lookAlong(b.stash :: Vector3, -away), workspace.Track:FindFirstChild("Section_" .. tostring(RunState.get("Stage"))) or workspace)
			if not chest then remove(b) return end
			local spot = Instance.new("Attachment"); spot.Position = Vector3.zero
			local core = chest:FindFirstChildWhichIsA("BasePart") :: BasePart
			spot.Parent = core; spot.WorldPosition = b.stash + Vector3.yAxis * 1.5
			local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Open"; pr.ObjectText = "the stash"; pr.HoldDuration = 0.8; pr.MaxActivationDistance = 10
			pr.RequiresLineOfSight = false; pr.Parent = spot
			pr.Triggered:Connect(function(p: Player)
				if not pr.Enabled then return end
				pr.Enabled = false
				local scrap = rng:NextInteger(B.Fox.Scrap[1], B.Fox.Scrap[2])
				RunState.addScrap(scrap)
				for _, q in Players:GetPlayers() do RunState.give(q, B.Fox.Flakes) end
				local loot = {"Dynamite", "Honey", "Battery", "FuelCan", "FlareGun", "Ammo", "Torch", "EnergyBar"}
				for k = 1, 2 do drop(loot[rng:NextInteger(1, #loot)], (b.stash :: Vector3) - away * (2.5 + k), 1) end
				notifyAll(("%s opened the fox's stash: +%d scrap, +%d snowflakes"):format(p.DisplayName, scrap, B.Fox.Flakes), "good")
				Debris:AddItem(chest, 40)
			end)
			return
		end
	end
end
function THINK.Fox(b, dt, now, list, _base, _speed)
	local D = B.Fox
	if b.state == "flee" then
		b.look = b.away
		if not step(b, b.away, D.Speed * 1.3 * dt, 4) or now - b.t > 6 then remove(b) end
		return
	end
	local w, wd = nearest(list, b.pos, true)
	if not w then
		-- смотрит на проезжающих
		local r, rd = nearest(list, b.pos)
		if r and rd < 120 then b.look = flat(b.look:Lerp(flat(r.root.Position - b.pos), math.min(1, dt * 4))) end
		return
	end
	if wd > D.Notice then return end
	if not b.told then b.told = true; notify(w.p, "The fox looks at you, then runs off. Follow it?", "info") end
	local stash = b.stash :: Vector3
	local left = ((stash - b.pos) * FLAT).Magnitude
	if left < 4 then b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4))) return end
	if wd < D.Lead then walk(b, stash, D.Speed, dt)
	else b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4))) end -- отстали: ждёт и оглядывается
end

function SPAWN.Husky(at, away)
	if RunState.sled() and (RunState.sled() :: Model):GetAttribute("Engine") == "Huskies" then SPAWN.Fox(at, away) return end
	local b = make("Husky", at, -away, away)
	if not b then return end
	local pr = prompt(b, "Feed", "the lost husky", B.Husky.FeedRange)
	pr.Triggered:Connect(function(p: Player)
		local m = heldItem(p)
		local id = m and m:GetAttribute("ItemId") :: string?
		if not m or not (id == "Meat" or id == "Fish" or id == "Sausages" or id == "CanStew" or id == "CanFish") then
			notify(p, "It is hungry. Bring meat, sausages or fish", "warn") return
		end
		m:Destroy(); pr.Enabled = false
		local give = script.Parent:FindFirstChild("PartsService")
		give = give and give:FindFirstChild("GivePart")
		local ok, how = false, ""
		if give and give:IsA("BindableFunction") then ok, how = give:Invoke(p, "Huskies", true) end
		notifyAll(if ok then (if how == "mounted" then "The husky barks: its whole team pulls your sled now!" else "The husky brought its harness. Put it on the sled") else "The husky wags its tail", "good")
		Remotes.WolfAlert:FireAllClients("howl", b.pos)
		b.state = "flee"; b.t = time()
	end)
end
function THINK.Husky(b, dt, now, list, _base, _speed)
	if b.state == "flee" then
		if now - b.t > 1.5 then remove(b) end
		return
	end
	local w, wd = nearest(list, b.pos)
	if w and wd < 140 then
		b.look = flat(b.look:Lerp(flat(w.root.Position - b.pos), math.min(1, dt * 4)))
		if not b.told and wd < 90 then b.told = true; notifyAll("A lost husky whines by the road", "info") end
		if not w.riding and wd > 6 and wd < 34 then walk(b, w.root.Position, 8, dt) end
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
				drop("Fish", b.pos + b.look * 3, 1)
				p2:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((p2:GetAttribute("Warmth") :: number?) or 0) + 5))
				notifyAll(("%s made friends with a seal: a fish as a gift"):format(p2.DisplayName), "good")
				if left <= 0 then pr.Enabled = false end
			end)
		end
	end
end
function THINK.Seal(b, dt, now, _list, _base, _speed)
	if b.state == "flee" then
		if now - b.t > 5 then remove(b) else step(b, b.away, 9 * dt, 3); b.look = b.away end
	elseif now > b.next then
		b.next = now + rng:NextNumber(5, 12)
		b.home = b.pos + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
	elseif ((b.home - b.pos) * FLAT).Magnitude > 0.5 and b.next - now > 3 then walk(b, b.home, 2, dt) end
end

---------------------------------------------------------------- выстрелы и взрывы
local function wound(b: Beast, by: Player, damage: number, dir: Vector3)
	local now = time()
	if b.kind == "Fox" or b.kind == "Husky" or b.kind == "Seal" then
		if b.state ~= "flee" then
			b.state = "flee"; b.t = now
			if b.prompt then b.prompt.Enabled = false end
			notify(by, "It ran away. It only wanted to be friends", "warn")
		end
		return
	end
	if b.state == "sleep" and b.kind == "PolarBear" then wakeBear(b, now) end
	b.hp -= damage
	if b.hp > 0 then return end
	if b.kind == "PolarBear" then
		fall(b, dir); drop("Meat", b.pos, B.PolarBear.Meat); RunState.addScrap(B.PolarBear.Scrap)
		notifyAll(("%s took down the bear: meat and +%d scrap"):format(by.DisplayName, B.PolarBear.Scrap), "good")
	elseif b.kind == "IceGolem" then
		local D = B.IceGolem
		local at = b.pos - Vector3.yAxis * b.high
		remove(b); Remotes.PuzzleFx:FireAllClients("ice", at)
		RunState.addScrap(D.Scrap)
		for _, q in Players:GetPlayers() do RunState.give(q, D.Flakes) end
		-- на месте остаётся кристалл: его добивают киркой
		local k = Dress.put("GlowCrystal", CFrame.new(at), workspace.Track:FindFirstChild("Section_" .. tostring(RunState.get("Stage"))) or workspace, 0.8)
		if k then k.Name = "CrystalNode"; k:SetAttribute("HP", Config.Places.CrystalHits); CollectionService:AddTag(k, "CrystalNode") end
		notifyAll(("%s shattered the golem: +%d scrap, +%d snowflakes"):format(by.DisplayName, D.Scrap, D.Flakes), "good")
	else
		local at = b.pos
		remove(b); boom(at); RunState.addScrap(B.LavaSlime.Scrap)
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

---------------------------------------------------------------- встречи по дороге
type Meet = { at: number, kind: string }
local plans: {[number]: {Meet}} = {}
local function planFor(stage: number, sec: any): {Meet}
	local list: {Meet} = {}
	plans[stage] = list
	local weights: {[string]: number} = {}
	for k, v in B.Any :: {[string]: number} do weights[k] = v end
	for k, v in ((B.Where :: any)[sec.biome.Id] or {}) :: {[string]: number} do weights[k] = v end
	local D = Config.Difficulty
	local diff = math.clamp((stage - 1) / (D.FullAt - 1), 0, 1)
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
local function place(kind: string, sec: any, at: number): boolean
	local p, dir = roadPoint(sec, at)
	if not p then return false end
	local half = ((sec.biome.width :: number?) or 60) / 2
	for try = 1, 14 do
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		local away = dir:Cross(Vector3.yAxis) * side
		local q = p + away * (half + rng:NextNumber(B.Side[1], B.Side[2])) + dir * rng:NextNumber(-25, 25)
		local y = ground(q)
		if y and math.abs(y - p.Y) < (if try < 9 then 10 else 18) then
			local n = workspace:Raycast(Vector3.new(q.X, y + 4, q.Z), Vector3.yAxis * -8, feet)
			if n and n.Normal.Y > 0.86 and n.Instance == workspace.Terrain then
				SPAWN[kind](Vector3.new(q.X, y, q.Z), away)
				return true
			end
		end
	end
	return false
end
RunState.field = { people = people, hurt = hurt, hitSled = hitSled, ground = ground, roadPoint = roadPoint }
-- проверка из Studio: workspace.DebugBeast = "kill" — застрелить всех; workspace.DebugBeast = "PolarBear" — встреча в 130 метрах впереди
workspace:GetAttributeChangedSignal("DebugBeast"):Connect(function()
	local kind = workspace:GetAttribute("DebugBeast")
	if not RunService:IsStudio() or type(kind) ~= "string" then return end
	if kind == "kill" then
		for _, b in table.clone(beasts) do wound(b, Players:GetPlayers()[1], 99, Vector3.xAxis) end
		workspace:SetAttribute("DebugBeast", nil)
	end
	if not SPAWN[kind] then return end
	local dist = (RunState.get("Distance") :: number?) or 0
	if RunState.section then place(kind, RunState.section, dist + 130) end
	workspace:SetAttribute("DebugBeast", nil)
end)

local function clear()
	for i = #beasts, 1, -1 do beasts[i].m:Destroy() end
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
			for i = #beasts, 1, -1 do if (beasts[i].pos - base.Position).Magnitude > B.Behind + 80 then remove(beasts[i]) end end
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
		end
	end
	flyShards(dt, list, base)
end)
