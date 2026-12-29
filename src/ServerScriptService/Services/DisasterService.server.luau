--!strict
-- Большие катастрофы (выбирает и отсчитывает их EventService, RunInfo.Event). Правила здесь, вид — у игроков (DisasterFX):
--  Tornado    — смерч ходит поперёк дороги навстречу саням, тянет к себе сани, людей и лежащие вещи; в середине подбрасывает
--  Thunder    — залпы молний в случайные места рядом с санями: каждое место видно заранее (круг и столб света)
--               Попала: удар и заглохший мотор, а электромотор, наоборот, заряжается
--  Quake      — поперёк дороги раскрываются трещины: перепрыгнуть (Ctrl) или переползти медленно
--  DeepFreeze — три волны мороза: греет только огонь — костёр, факел, печка, работающий котёл; вдвоём теплее
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Shelter = require(ReplicatedStorage.Shared.Shelter)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local E = Config.Events :: any
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "DisasterFx"; Fx.Parent = Remotes
local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)

local function tell(p: Player, text: string, kind: string) Remotes.Notify:FireClient(p, text, kind) end
local function sledBase(): BasePart?
	local s = RunState.sled()
	return s and s.PrimaryPart
end
local function distance(): number return (RunState.get("Distance") :: number?) or 0 end
local function half(sec: any): number return ((sec.biome and sec.biome.width) or 60) / 2 end

---------------------------------------------------------------- смерч
type Twister = { dist: number, phase: number, t: number, tick: number, thrown: number }
local tw: Twister? = nil
-- вещь лежит сама по себе: не в руках и не закреплена
local function loose(m: Instance): BasePart?
	if not m:IsA("Model") or m:GetAttribute("Attached") or m:GetAttribute("Holder") or m:GetAttribute("CrowCarried") or not m:IsDescendantOf(workspace) then return nil end
	return m.PrimaryPart
end
-- вещь у дороги лежит неподвижно, пока её не взяли. Под открытым небом смерч её поднимает, в доме и подземелье — нет
local sheltered: {[Model]: boolean} = setmetatable({}, { __mode = "k" }) :: any
local function roofed(from: Vector3, skip: Instance): boolean
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { skip }; rp.RespectCanCollide = true
	return workspace:Raycast(from, Vector3.yAxis * 45, rp) ~= nil
end
-- поднятое ветром: улеглось — снова лежит неподвижно; унесло в пропасть — вернётся туда, где лежало
local woken: {[Model]: {home: CFrame, calm: number}} = setmetatable({}, { __mode = "k" }) :: any
task.spawn(function()
	while true do
		task.wait(1)
		for m, w in woken do
			local h = m.PrimaryPart
			if not h or not m:IsDescendantOf(workspace) or m:GetAttribute("Holder") or m:GetAttribute("Attached") or m:GetAttribute("CrowCarried") then woken[m] = nil continue end
			if h.Position.Y < w.home.Y - 25 then
				h.AssemblyLinearVelocity = Vector3.zero; h.AssemblyAngularVelocity = Vector3.zero
				h.Anchored = true
				h.CFrame = w.home
				woken[m] = nil
			elseif h.AssemblyLinearVelocity.Magnitude < 1 then
				w.calm += 1
				if w.calm >= 2 then h.Anchored = true; woken[m] = nil end
			else w.calm = 0 end
		end
	end
end)
local function wake(m: Model, h: BasePart): boolean
	if not h.Anchored then return true end
	if sheltered[m] then return false end
	if roofed(h.Position, m) then sheltered[m] = true return false end
	woken[m] = { home = h.CFrame, calm = 0 }
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.CollisionGroup = "Loose"; d.Massless = false; d.Anchored = false end end
	h.CanCollide = true
	h.CFrame += Vector3.yAxis * 0.4
	return true
end
-- детали саней на снегу тоже подхватывает: летят по физике и снова ложатся (PartsService)
local tossed: {[Model]: number} = setmetatable({}, { __mode = "k" }) :: any
local function tossParts(pos: Vector3)
	local now, n = os.clock(), 0
	for _, m in CollectionService:GetTagged("SledPartLoose") do
		local h = m:IsA("Model") and (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true))
		if not h or m:GetAttribute("Carrier") or m:GetAttribute("Strapped") or m:GetAttribute("Flying") or not m:IsDescendantOf(workspace) then continue end
		local d = (pos - h.Position) * FLAT
		if d.Magnitude > E.Tornado.Loot * 0.6 or math.abs(h.Position.Y - pos.Y) > 30 or now - (tossed[m] or -99) < 9 then continue end
		tossed[m] = now
		if roofed(h.Position, m) then continue end
		local inward = if d.Magnitude > 1 then d.Unit else Vector3.xAxis
		SledLook.Lifted:Fire(m, inward * 34 + inward:Cross(Vector3.yAxis) * 30 + Vector3.yAxis * rng:NextNumber(52, 74))
		n += 1
		if n >= 2 then return end
	end
end
-- сани в воронке: поднимаются по спирали, теряют детали, груз и прицеп, потом их выбрасывает обратно к дороге
type Carry = { sled: Model, base: BasePart, t: number, pos: Vector3, to: Vector3, ang: number, y: number, r: number, turn: CFrame, tear: number, spilled: boolean }
local carry: Carry? = nil
local function letGo()
	local c = carry
	carry = nil
	if not c or not c.sled.Parent or not c.base.Parent then return end
	c.base.Anchored = false
	c.sled:SetAttribute("Placing", nil)
	local off = (c.to - c.base.Position) * FLAT
	local vel = (if off.Magnitude > 45 then off.Unit * 45 else off) + Vector3.yAxis * 12
	c.base.AssemblyLinearVelocity = vel
	RunState.ForceCrash:Fire(E.Tornado.Impact, vel)
	Remotes.Notify:FireAllClients("The tornado tore the sled apart! Collect the pieces", "bad")
end
local function scatter(base: BasePart, chance: number)
	for _, m in CollectionService:GetTagged("Prop") do
		local h = m:IsA("Model") and m.PrimaryPart
		if not h or m:GetAttribute("Holder") or not m:GetAttribute("Attached") or (h.Position - base.Position).Magnitude > 40 or rng:NextNumber() > chance then continue end
		local w = h:FindFirstChild("PropWeld"); if w then w:Destroy() end
		for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Massless = false; d.CollisionGroup = "Loose" end end
		h.CanCollide = true
		m:SetAttribute("Attached", false); m:SetAttribute("OnTrailer", nil)
		m.Parent = workspace
		h.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-40, 40), rng:NextNumber(24, 50), rng:NextNumber(-40, 40))
	end
end
local function whirl(c: Carry, dt: number)
	local D = E.Tornado
	c.t += dt
	if not c.sled.Parent or not c.base.Parent then carry = nil return end
	local k = math.min(1, c.t / D.Lift)
	local ease = k * k * (3 - 2 * k)
	c.ang += dt * (2.6 + 3.2 * ease)
	c.r += (8 + 7 * k - c.r) * math.min(1, dt * 2.5)
	local at = Vector3.new(c.pos.X + math.cos(c.ang) * c.r, c.y + D.High * ease, c.pos.Z + math.sin(c.ang) * c.r)
	local tilt = math.min(1, c.t * 1.5)
	c.base.CFrame = CFrame.new(at) * CFrame.Angles(0, -c.ang, 0) * CFrame.Angles(math.sin(c.t * 2.7) * 0.4 * tilt, 0, (0.35 + math.sin(c.t * 2.1) * 0.35) * tilt)
	if not c.spilled and c.t > 0.7 then
		c.spilled = true
		c.sled:SetAttribute("DropTrailer", os.clock())
		scatter(c.base, D.Spill)
	end
	c.tear -= dt
	if c.tear <= 0 then c.tear = D.Tear; SledLook.tear(c.sled, 1) end
	if k >= 1 then letGo() end
end
local function tornado(dt: number)
	local D, F = E.Tornado, RunState.field
	if carry then whirl(carry, dt) return end
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return end
	local dist = distance()
	local w = tw
	if not w then
		w = { dist = dist + D.Start, phase = rng:NextNumber(0, 6.28), t = 0, tick = 0, thrown = 0 }
		tw = w
	end
	w = w :: Twister
	w.t += dt; w.tick += dt
	local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
	-- идёт навстречу: сближаются не быстрее, чем можно успеть выбрать сторону
	w.dist += (speed - math.max(D.Close, speed * D.Pace)) * dt
	if w.dist < dist - D.Behind then w.dist = dist + D.Start; w.phase = rng:NextNumber(0, 6.28) end
	if w.tick < 0.1 then return end
	local step = w.tick
	w.tick = 0
	local p, dir = F.roadPoint(sec, math.clamp(w.dist, sec.startDist, sec.endDist - 4))
	if not p then RunState.set("Wind", nil); RunState.set("Twister", nil) return end -- за развилкой, которую ещё не выбрали
	local right = dir:Cross(Vector3.yAxis)
	local pos = p + right * math.sin(w.t * D.Turn + w.phase) * (half(sec) + D.Swing)
	-- рядом с санями воронку тянет к ним: просто стоять и ждать, пока пройдёт мимо, опасно
	local near = 1 - math.clamp(((base.Position - pos) * FLAT).Magnitude / (D.Radius * 1.3), 0, 1)
	if os.clock() > w.thrown then pos += (base.Position - pos):Dot(right) * right * near * (if speed < 12 then 1.4 else 0.5) end
	-- у обрыва воронка не проваливается: держится высоты дороги
	local y = F.ground(pos)
	pos = Vector3.new(pos.X, if y then math.clamp(y, p.Y - 10, p.Y + 12) else p.Y, pos.Z)
	RunState.set("Twister", pos)

	local off = (pos - base.Position) * FLAT
	local far = off.Magnitude
	if far < D.Far and far > 0.5 then
		-- тянет издалека: сначала едва, у воронки — изо всех сил
		local k = (1 - far / D.Far) ^ 1.5
		local inward = off.Unit
		if os.clock() < w.thrown then k *= D.Ease end -- только что бросил: можно уйти
		RunState.set("Wind", (inward + inward:Cross(Vector3.yAxis) * 0.6) * D.Pull * k)
		local sled = base.Parent :: Model
		if far < D.Grab and os.clock() > w.thrown and not base.Anchored and not sled:GetAttribute("Broken") and not sled:GetAttribute("Placing") then
			w.thrown = os.clock() + D.Lift + D.Rest
			RunState.set("Wind", nil)
			sled:SetAttribute("Placing", true) -- падения и возвраты пока не считаются
			base.Anchored = true
			carry = { sled = sled, base = base, t = 0, pos = pos, to = p + dir * 14 + Vector3.yAxis * 3, ang = math.atan2(-off.Z, -off.X), y = base.Position.Y, r = far, turn = base.CFrame.Rotation, tear = 0.5, spilled = false }
			Remotes.Notify:FireAllClients("The tornado has the sled! Hold on!", "bad")
			Fx:FireAllClients("impact", "snow", base.Position, 12)
		end
	else
		RunState.set("Wind", nil)
	end
	for _, who in F.people() do
		if not who.riding and ((who.root.Position - pos) * FLAT).Magnitude < D.Core + 3 and not roofed(who.root.Position, who.root.Parent :: Instance) then F.hurt(who, pos - who.root.CFrame.LookVector, D.Damage, 8, 62, "The tornado picked you up!") end
	end
	tossParts(pos)
	-- лежащие вещи закручивает и уносит вверх
	local n = 0
	for _, m in CollectionService:GetTagged("Prop") do
		local h = loose(m)
		if h and n < 18 then
			local d = (pos - h.Position) * FLAT
			if d.Magnitude < D.Loot and d.Magnitude > 1 and h.Position.Y < pos.Y + 70 and h.Position.Y > pos.Y - 30 and wake(m :: Model, h) then
				n += 1
				local s = 1 - d.Magnitude / D.Loot
				h.AssemblyLinearVelocity += (d.Unit * 60 + d.Unit:Cross(Vector3.yAxis) * 70 + Vector3.yAxis * (30 + 60 * s)) * s * step * 2.4
			end
		end
	end
end

---------------------------------------------------------------- гроза
type Bolt = { pos: Vector3, at: number }
local bolts: {Bolt} = {}
local nextBolt, nextFar = 0, 0
local function driven(): boolean
	local s = RunState.sled()
	if not s then return false end
	for _, c in s:GetChildren() do if (c:IsA("Seat") or c:IsA("VehicleSeat")) and c.Occupant then return true end end
	return false
end
local function strikeSled(pos: Vector3, hitR: number)
	local D, F = E.Thunder, RunState.field
	local sled, base = RunState.sled(), sledBase()
	if not sled or not base or ((base.Position - pos) * FLAT).Magnitude > hitR or math.abs(base.Position.Y - pos.Y) > 16 then return end
	local id = (sled:GetAttribute("Engine") :: string?) or ""
	local M = Config.Motors[id]
	if M and M.Item == "Battery" then
		sled:SetAttribute("Fuel", math.min(Config.Engine.Tank, ((sled:GetAttribute("Fuel") :: number?) or 0) + D.Charge))
		Remotes.Notify:FireAllClients("⚡ Lightning charged the electric motor!", "good")
	elseif M then
		sled:SetAttribute("StallUntil", workspace:GetServerTimeNow() + D.Stall)
	end
	F.hitSled(D.Impact, pos - base.CFrame.LookVector, if M and M.Item ~= "Battery" then "Lightning hit the sled! The motor died for a moment" else "Lightning hit the sled!")
end
local function thunder(dt: number, since: number)
	local D, F = E.Thunder, RunState.field
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return end
	-- далёкие удары у дороги: никого не задевают, но поджигают деревья и пугают
	if since > nextFar then
		nextFar = since + rng:NextNumber(D.Far[1], D.Far[2])
		local p, dir = F.roadPoint(sec, distance() + rng:NextNumber(40, 260))
		if p then
			local q = p + dir:Cross(Vector3.yAxis) * (if rng:NextNumber() < 0.5 then 1 else -1) * (half(sec) + rng:NextNumber(18, 90))
			local y = F.ground(q)
			if y and ((q - base.Position) * FLAT).Magnitude > 34 then Fx:FireAllClients("strike", Vector3.new(q.X, y, q.Z), 9, false) end
		end
	end
	if since > nextBolt then
		nextBolt = since + D.Every * rng:NextNumber(0.8, 1.25)
		-- едут — вокруг того места, где сани окажутся; стоят — вокруг того, кто ходит
		local spots: {Vector3} = {}
		local speed = math.min(110, (base.AssemblyLinearVelocity * FLAT).Magnitude)
		local walker: Vector3? = nil
		if not driven() then
			local list = {}
			for _, w in F.people() do if not w.riding then table.insert(list, w.root.Position) end end
			if #list > 0 then walker = list[rng:NextInteger(1, #list)] end
		end
		for i = 1, rng:NextInteger(D.Count[1], D.Count[2]) do
			for _ = 1, 8 do
				local q: Vector3? = nil
				if walker then
					local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(3, 34)
					q = walker + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				else
					local p, dir = F.roadPoint(sec, distance() + speed * D.Warn + rng:NextNumber(D.Near[1], D.Near[2]))
					if p then q = p + dir:Cross(Vector3.yAxis) * rng:NextNumber(-1, 1) * half(sec) * 0.95 end
				end
				if not q then break end
				local y = F.ground(q)
				if not y or math.abs(y - base.Position.Y) > 30 then continue end
				local free = true
				for _, s in spots do if ((s - q) * FLAT).Magnitude < D.Radius * 2 then free = false break end end
				if free then
					local pos = Vector3.new(q.X, y, q.Z)
					local late = (i - 1) * 0.28 -- бьют по очереди, а не разом
					table.insert(spots, pos)
					table.insert(bolts, { pos = pos, at = os.clock() + D.Warn + late })
					Fx:FireAllClients("spot", pos, D.Warn + late, D.Radius)
					break
				end
			end
		end
	end
end
-- удары из уже показанных мест: доходят, даже если гроза только что кончилась
local function fireBolts()
	local D, F = E.Thunder, RunState.field
	for i = #bolts, 1, -1 do
		local b = bolts[i]
		if os.clock() < b.at then continue end
		table.remove(bolts, i)
		Fx:FireAllClients("strike", b.pos, D.Radius, true)
		strikeSled(b.pos, D.Radius + 1)
		for _, w in F.people() do
			if not w.riding and (w.root.Position - b.pos).Magnitude < D.Radius then F.hurt(w, b.pos, D.Damage, 0, 44, "Lightning! Leave the glowing circle") end
		end
	end
end

---------------------------------------------------------------- землетрясение
type Rift = { p: Vector3, dir: Vector3, right: Vector3, half: number, pts: {Vector3}, openAt: number, till: number, side: number? }
local rifts: {Rift} = {}
local nextRift, rest, riftId = 0, 2.5, 0
local flew = 0 -- когда сани последний раз были в воздухе: приземлиться на самый край трещины не считается ударом
local function newRift(): boolean
	local D, F = E.Quake, RunState.field
	local sec, base = RunState.section, sledBase()
	if not sec or not base then return false end
	local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
	local p, dir = F.roadPoint(sec, distance() + math.max(speed * (D.Warn + 0.9), 24) + D.Ahead)
	if not p then return false end
	local right, h = dir:Cross(Vector3.yAxis), half(sec) * 1.2
	-- не на мосту и не у провала: под всей трещиной должна быть земля
	local pts = {}
	for i = 0, 8 do
		local q = p + right * (i / 4 - 1) * h + dir * (if i == 0 or i == 8 then 0 else rng:NextNumber(-3, 3))
		local y = F.ground(q)
		if not y or (math.abs(y - p.Y) > 5 and i > 1 and i < 7) then return false end
		table.insert(pts, Vector3.new(q.X, y, q.Z))
	end
	for _, r in rifts do if (r.p - p).Magnitude < 45 then return false end end
	local now = os.clock()
	table.insert(rifts, { p = p, dir = dir, right = right, half = h, pts = pts, openAt = now + D.Warn, till = now + D.Warn + D.Stay })
	riftId += 1
	Fx:FireAllClients("rift", riftId, pts, D.Warn, D.Stay)
	return true
end
local function quake(since: number)
	local D = E.Quake
	if since > nextRift then nextRift = since + (if newRift() then D.Every * rng:NextNumber(0.85, 1.2) else 0.6) end
end
-- трещины живут и после толчков: их ещё объезжать
local function rideRifts(dt: number)
	if #rifts == 0 then return end
	local D, base, sled, now = E.Quake, sledBase(), RunState.sled(), os.clock()
	local gy = if base then RunState.field.ground(base.Position) else nil
	if base and gy then
		-- на какой высоте сани едут обычно: по ней видно, что они сейчас в прыжке
		local h = base.Position.Y - gy
		if h - rest > D.Clear then flew = now end
		if h > 0.4 and h < 5 then rest += (h - rest) * math.min(1, dt * (if h < rest then 6 else 0.7)) end
	end
	for i = #rifts, 1, -1 do
		local r = rifts[i]
		if now > r.till then table.remove(rifts, i) continue end
		if not base or not sled then continue end
		local off = base.Position - r.p
		local lat, along = off:Dot(r.right), off:Dot(r.dir)
		if math.abs(lat) > r.half or math.abs(along) > 60 or math.abs(off.Y) > 25 then r.side = nil continue end
		local k = math.clamp((lat / r.half + 1) * 4 + 1, 1, 8.999)
		local a, b = r.pts[math.floor(k)], r.pts[math.floor(k) + 1]
		local line = a:Lerp(b, k % 1)
		local side = math.sign((base.Position - line):Dot(r.dir))
		local was = r.side
		r.side = side
		if was and was ~= side and now > r.openAt and not sled:GetAttribute("Hover") then
			local speed = (base.AssemblyLinearVelocity * FLAT).Magnitude
			local air = base.Position.Y - line.Y - rest
			if air < D.Clear and now - flew > 0.18 and speed > D.MinSpeed then
				if RunState.field.hitSled(D.Impact, line - r.dir * was * -4, "The sled hit a crack! Jump over it with Ctrl") then SledLook.wear(sled, "Runners", D.Wear) end
				Fx:FireAllClients("impact", "rock", line, 7)
			end
		end
	end
end

---------------------------------------------------------------- ледяной фронт
local pulse, charging = 1, false
local WARM = { Torch = true }
local function heated(root: BasePart, p: Player, riding: boolean): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - root.Position).Magnitude < Config.Warmth.FireRadius then return true end
	end
	for _, l in CollectionService:GetTagged("Lava") do
		if l:IsA("BasePart") and (l.Position - root.Position).Magnitude < l.Size.Magnitude / 2 + 12 then return true end
	end
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and WARM[m:GetAttribute("ItemId") :: any] and m:GetAttribute("Holder") and m.PrimaryPart and (m.PrimaryPart.Position - root.Position).Magnitude < 7 then return true end
	end
	local sled, base = RunState.sled(), sledBase()
	if sled and base and (riding or (base.Position - root.Position).Magnitude < 13) then
		if ((sled:GetAttribute("StoveUntil") :: number?) or 0) > os.clock() then return true end
		local M = Config.Motors[(sled:GetAttribute("Engine") :: string?) or ""]
		if M and M.Warm and sled:GetAttribute("EngineOn") then return true end
	end
	return false
end
local function freeze(since: number)
	local D = E.DeepFreeze
	local at = D.At[pulse]
	if not at then return end
	if not charging and since > at - D.Charge then charging = true; Fx:FireAllClients("chill", D.Charge) end
	if since < at then return end
	charging = false; pulse += 1
	local all = RunState.field.people()
	for _, w in all do
		if heated(w.root, w.p, w.riding) then
			tell(w.p, "The fire kept you warm", "good"); Fx:FireClient(w.p, "freeze", true)
			continue
		end
		-- в доме и подземелье волна не достаёт
		if Shelter.roofed(w.root.Parent :: Model, RunState.sled()) then tell(w.p, "The roof kept the cold out", "good") continue end
		local near = 0
		for _, o in all do if o ~= w and (o.root.Position - w.root.Position).Magnitude < D.Huddle then near += 1 end end
		local loss = D.Cold * (if near > 0 then 0.55 else 1)
		w.p:SetAttribute("Warmth", math.max(3, ((w.p:GetAttribute("Warmth") :: number?) or 100) - loss))
		tell(w.p, if near > 0 then "Freezing! Huddling helped a little" else "Freezing! Next time stay by a fire or a torch", "bad")
		Fx:FireClient(w.p, "freeze", false)
	end
	local sled = RunState.sled()
	if sled and not (((sled:GetAttribute("StoveUntil") :: number?) or 0) > os.clock()) then sled:SetAttribute("Ice", math.min(90, ((sled:GetAttribute("Ice") :: number?) or 0) + D.Ice)) end
end

---------------------------------------------------------------- ход событий
local kind, since = "", 0
local function reset()
	if tw then RunState.set("Twister", nil); RunState.set("Wind", nil) end
	letGo()
	tw = nil
	since, nextBolt, nextFar, nextRift, pulse, charging = 0, 2.2, 0.8, 1.5, 1, false
end
RunState.info:GetAttributeChangedSignal("Event"):Connect(function()
	kind = (RunState.get("Event") :: string?) or ""
	reset()
end)
RunState.RunReset.Event:Connect(function() table.clear(rifts); table.clear(bolts); carry = nil; reset() end)

RunService.Heartbeat:Connect(function(dt)
	if RunState.get("State") ~= "Riding" or not RunState.field.hurt then return end
	rideRifts(dt)
	fireBolts()
	if kind == "" then return end
	since += dt
	if kind == "Tornado" then tornado(dt)
	elseif kind == "Thunder" then thunder(dt, since)
	elseif kind == "Quake" then quake(since)
	elseif kind == "DeepFreeze" then freeze(since) end
end)
