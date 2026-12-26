--!strict
-- Большие катастрофы (выбирает и отсчитывает их EventService, RunInfo.Event). Правила здесь, вид — у игроков (DisasterFX):
--  Tornado    — смерч ходит поперёк дороги навстречу саням, тянет к себе сани, людей и лежащие вещи; в середине подбрасывает
--  Thunder    — метка молнии ведёт сани и замирает: едешь прямо — попадёт, свернул или затормозил — мимо.
--               Попала: удар и заглохший мотор, а электромотор, наоборот, заряжается
--  Quake      — поперёк дороги раскрываются трещины: перепрыгнуть (Ctrl) или переползти медленно
--  DeepFreeze — три волны мороза: греет только огонь — костёр, факел, печка, работающий котёл; вдвоём теплее
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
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
	local h = m.PrimaryPart
	return if h and not h.Anchored then h else nil
end
local function tornado(dt: number)
	local D, F = E.Tornado, RunState.field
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
	if not p then return end
	local right = dir:Cross(Vector3.yAxis)
	local pos = p + right * math.sin(w.t * D.Turn + w.phase) * (half(sec) + D.Swing)
	-- у обрыва воронка не проваливается: держится высоты дороги
	local y = F.ground(pos)
	pos = Vector3.new(pos.X, if y then math.clamp(y, p.Y - 10, p.Y + 12) else p.Y, pos.Z)
	RunState.set("Twister", pos)

	local off = (pos - base.Position) * FLAT
	local far = off.Magnitude
	if far < D.Radius and far > 0.5 then
		local k = (1 - far / D.Radius) ^ 1.2
		local inward = off.Unit
		RunState.set("Wind", (inward + inward:Cross(Vector3.yAxis) * 0.6) * D.Pull * k)
		if far < D.Core and os.clock() > w.thrown and not base.Anchored and not (base.Parent :: Instance):GetAttribute("Broken") then
			w.thrown = os.clock() + 7
			RunState.ForceCrash:Fire(D.Impact, base.AssemblyLinearVelocity * 0.3 + inward:Cross(Vector3.yAxis) * 34 + Vector3.yAxis * 40)
			Remotes.Notify:FireAllClients("The tornado threw the sled!", "bad")
			Fx:FireAllClients("impact", "snow", base.Position, 12)
		end
	else
		RunState.set("Wind", nil)
	end
	for _, who in F.people() do
		if not who.riding and ((who.root.Position - pos) * FLAT).Magnitude < D.Core + 3 then F.hurt(who, pos - who.root.CFrame.LookVector, D.Damage, 8, 62, "The tornado picked you up!") end
	end
	-- лежащие вещи закручивает и уносит вверх
	local n = 0
	for _, m in CollectionService:GetTagged("Prop") do
		local h = loose(m)
		if h and n < 14 then
			local d = (pos - h.Position) * FLAT
			if d.Magnitude < D.Radius * 0.7 and d.Magnitude > 1 and h.Position.Y < pos.Y + 70 then
				n += 1
				local s = 1 - d.Magnitude / (D.Radius * 0.7)
				h.AssemblyLinearVelocity += (d.Unit * 60 + d.Unit:Cross(Vector3.yAxis) * 70 + Vector3.yAxis * (30 + 60 * s)) * s * step * 2.4
			end
		end
	end
end

---------------------------------------------------------------- гроза
type Aim = { phase: string, t: number, who: Player?, pos: Vector3 }
local aim: Aim? = nil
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
	local a = aim
	if not a then
		if since < nextBolt then return end
		-- едут — целит в сани, стоят — в того, кто ходит
		local who: Player? = nil
		if not driven() then
			local list = {}
			for _, w in F.people() do if not w.riding then table.insert(list, w.p) end end
			if #list == 0 then nextBolt = since + 1 return end
			who = list[rng:NextInteger(1, #list)]
		end
		aim = { phase = "track", t = 0, who = who, pos = Vector3.zero }
		Fx:FireAllClients("track", who, D.Track, D.Radius)
		return
	end
	a = a :: Aim
	a.t += dt
	if a.phase == "track" and a.t >= D.Track then
		local c = a.who and a.who.Character
		local part = if a.who then (c and c:FindFirstChild("HumanoidRootPart") :: BasePart?) else base
		if not part then aim = nil; nextBolt = since + 1 return end
		-- замирает там, где цель окажется, если ничего не менять
		local v = part.AssemblyLinearVelocity * FLAT
		local q = part.Position + (if v.Magnitude > 110 then v.Unit * 110 else v) * D.Lock
		a.pos = Vector3.new(q.X, F.ground(q) or (part.Position.Y - 3), q.Z); a.phase = "lock"; a.t = 0
		Fx:FireAllClients("lock", a.pos, D.Lock, D.Radius)
	elseif a.phase == "lock" and a.t >= D.Lock then
		aim = nil
		nextBolt = since + D.Every * rng:NextNumber(0.8, 1.25)
		Fx:FireAllClients("strike", a.pos, D.Radius, true)
		strikeSled(a.pos, D.Radius + 1)
		for _, w in F.people() do
			if not w.riding and (w.root.Position - a.pos).Magnitude < D.Radius then F.hurt(w, a.pos, D.Damage, 0, 44, "Lightning! Leave the circle when it stops") end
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
	tw, aim = nil, nil
	since, nextBolt, nextFar, nextRift, pulse, charging = 0, 2.2, 0.8, 1.5, 1, false
end
RunState.info:GetAttributeChangedSignal("Event"):Connect(function()
	kind = (RunState.get("Event") :: string?) or ""
	reset()
end)
RunState.RunReset.Event:Connect(function() table.clear(rifts); reset() end)
Players.PlayerRemoving:Connect(function(p) if aim and aim.who == p then aim = nil end end)

RunService.Heartbeat:Connect(function(dt)
	if RunState.get("State") ~= "Riding" or not RunState.field.hurt then return end
	rideRifts(dt)
	if kind == "" then return end
	since += dt
	if kind == "Tornado" then tornado(dt)
	elseif kind == "Thunder" then thunder(dt, since)
	elseif kind == "Quake" then quake(since)
	elseif kind == "DeepFreeze" then freeze(since) end
end)
