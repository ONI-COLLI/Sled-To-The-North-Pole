--!strict
-- Обязательные задачи на дороге (ставит TaskGen): что считается сделанным, запас нужных вещей, мороз и ветер на тропе.
-- Клиенту: атрибуты модели Line (что делать), Progress (0..1), Solved; вспышки и звуки — TaskFx.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shelter = require(ReplicatedStorage.Shared.Shelter)
local RunState = require(script.Parent.RunState)
local Dress = require(ServerStorage.Dress)
local C = Config.Tasks
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "TaskFx"; Fx.Parent = Remotes
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()

type Task = { m: Model, kind: string, gate: CFrame, camp: CFrame, trail: {Vector3}, solved: boolean, noise: ((number) -> ())?, need: (() -> number)?, bear: boolean? }
local tasks: {Task} = {}

local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end
local function notifyAll(text: string, kind: string?) Remotes.Notify:FireAllClients(text, kind or "good") end
local function alive(t: Task): boolean return t.m.Parent ~= nil and not t.solved end
local function line(t: Task, text: string) if t.m:GetAttribute("Line") ~= text then t.m:SetAttribute("Line", text) end end
-- как зовётся дом на поляне: у каждой преграды он разный (TaskSites)
local function say(t: Task): string return (t.m:GetAttribute("Say") :: string?) or "the end of the trail" end
local function progress(t: Task, k: number)
	k = math.floor(math.clamp(k, 0, 1) * 100 + 0.5) / 100
	if t.m:GetAttribute("Progress") ~= k then t.m:SetAttribute("Progress", k) end
end
local function part(t: Task, name: string): BasePart?
	local p = t.m:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end
local function named(m: Instance, name: string): {Model}
	local list = {}
	for _, d in m:GetChildren() do if d.Name == name and d:IsA("Model") then table.insert(list, d) end end
	return list
end
local function rootOf(p: Player): (BasePart?, Humanoid?)
	local c = p.Character
	local r, h = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
	if r and r:IsA("BasePart") and h and h.Health > 0 then return r, h end
	return nil, nil
end
local function sledPos(): Vector3?
	local s = RunState.sled()
	return s and s.PrimaryPart and s.PrimaryPart.Position
end
local function held(p: Player): (Model?, string?)
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == p.UserId and m:IsDescendantOf(workspace) then return m, m:GetAttribute("ItemId") :: string? end
	end
	return nil, nil
end
local function prompt(at: Vector3, parent: Instance, action: string, object: string, range: number, hold: number?): ProximityPrompt
	local g = Instance.new("Part"); g.Name = "Spot"; g.Anchored = true; g.Transparency = 1; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	g.Size = Vector3.one; g.CFrame = CFrame.new(at); g.Parent = parent
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold or 0; pr.MaxActivationDistance = range; pr.RequiresLineOfSight = false; pr.Parent = g
	return pr
end
local function solve(t: Task, text: string, at: Vector3, fx: string?)
	if t.solved then return end
	t.solved = true
	t.m:SetAttribute("Solved", true); t.m:SetAttribute("Progress", nil)
	RunState.addScrap(C.RubbleScrap)
	RunState.giveAll(text .. (" +%d scrap, +{n} ❄"):format(C.RubbleScrap), C.Reward, "good", function(p) return not p:GetAttribute("InLobby") end)
	if fx then Fx:FireAllClients(fx, at, t.gate) end
end
-- админка открывает дорогу без труда: атрибут Force = UserId
local function forced(t: Task, open: (Player) -> ())
	t.m:GetAttributeChangedSignal("Force"):Connect(function()
		local p = Players:GetPlayerByUserId((t.m:GetAttribute("Force") :: number?) or 0)
		if p and alive(t) then open(p) end
	end)
end
-- бросить модели из папки в стороны и убрать
local function scatter(box: Instance, from: Vector3, power: number)
	for _, m in box:GetChildren() do
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Name == "Solid" then d:Destroy() continue end
				d.Anchored = false; d.CanCollide = false
				local to = d.Position - from
				d.AssemblyLinearVelocity = (if to.Magnitude > 0.5 then to.Unit else Vector3.yAxis) * power * rng:NextNumber(0.6, 1.2) + Vector3.yAxis * power * 0.7
				d.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
			end
		end
	end
	Debris:AddItem(box, 3)
end

local START: {[string]: (Task) -> ()} = {}

---------------------------------------------------------------- тоннель: взрыв рядом с завалом
function START.Tunnel(t)
	forced(t, function(p) RunState.Blast:Fire(p, (part(t, "Plug") :: BasePart).Position, 1, 0) end)
	line(t, ("Blow up the rubble. No dynamite? Take the trail to %s"):format(say(t)))
	local plug = part(t, "Plug") :: BasePart
	local con: RBXScriptConnection
	con = RunState.Blast.Event:Connect(function(by: Player, pos: Vector3, radius: number)
		if not alive(t) then con:Disconnect() return end
		local lp = plug.CFrame:PointToObjectSpace(pos)
		local h = plug.Size / 2
		local off = lp - Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
		if off.Magnitude > math.min(radius, 13) then return end
		con:Disconnect()
		plug:Destroy()
		local box = t.m:FindFirstChild("Rubble")
		if box then scatter(box, plug.Position + t.gate.LookVector * -4 - Vector3.yAxis * 5, 34) end
		solve(t, ("%s opened the tunnel!"):format(by.DisplayName), plug.Position, "rubble")
	end)
end

---------------------------------------------------------------- ледяная стена: два огня топят лёд
-- чаша зажигается один раз и горит всегда. Факел остаётся в руках, дрова и топливо сгорают. Обратно лёд не намерзает
local FUEL = { Firewood = true, FuelCan = true, FizzBottle = true } :: {[string]: boolean}
function START.IceWall(t)
	line(t, ("Melt the ice: light both fire bowls. There is wood at %s"):format(say(t)))
	local ice = t.m:FindFirstChild("Ice") :: Instance
	local slabs: {{m: Model, at: CFrame, h: number}} = {}
	for _, s in named(ice, "Slab") do table.insert(slabs, { m = s, at = s:GetPivot(), h = s:GetExtentsSize().Y }) end
	local bowls, lit = named(t.m, "Hearth"), 0
	for _, b in bowls do
		local em = b:FindFirstChild("Ember")
		if em and em:IsA("BasePart") then em.Material = Enum.Material.SmoothPlastic; em.Color = Color3.fromRGB(60, 46, 42) end
		local pr = prompt(b:GetPivot().Position + Vector3.yAxis * 4, t.m, "Light the fire", "Fire bowl", 11, 0.4)
		pr.Triggered:Connect(function(p: Player)
			if not alive(t) or not pr.Enabled then return end
			local item, id = held(p)
			if not item or not id or not (id == "Torch" or FUEL[id]) then notify(p, "Bring a torch, firewood or a fuel can in your hands", "warn") return end
			pr.Enabled = false
			if id ~= "Torch" then item:Destroy() end
			lit += 1
			notifyAll(("🔥 %s lit a fire bowl: %d of %d"):format(p.DisplayName, lit, #bowls), "good")
			if em and em:IsA("BasePart") then
				local f = Instance.new("Fire"); f.Heat = 14; f.Size = 12; f.Parent = em
				local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 70); l.Range = 36; l.Brightness = 2; l.Parent = em
				em.Material = Enum.Material.Neon; em.Color = Color3.fromRGB(255, 120, 40); CollectionService:AddTag(em, "Campfire")
			end
			Fx:FireAllClients("feed", b:GetPivot().Position + Vector3.yAxis * 7)
			line(t, if lit < #bowls then "This fire will not go out. Light the other bowl too" else "Both fires are burning. The ice is melting")
		end)
	end
	t.need = function() return if lit >= #bowls then 0 else C.WoodStock end
	local melt, shown = 0, -1
	while alive(t) do
		local dt = task.wait(0.25)
		-- один огонь растопит только свою половину
		melt = math.max(melt, math.min(melt + lit / C.MeltTime * dt, lit / math.max(#bowls, 1)))
		if t.m:GetAttribute("Force") then melt = 1 end
		progress(t, melt)
		if math.abs(melt - shown) > 0.006 then
			shown = melt
			for _, s in slabs do s.m:PivotTo(s.at * CFrame.new(0, -s.h * 0.92 * melt, 0)) end
		end
		if melt >= 1 then
			local plug = part(t, "Plug"); if plug then plug:Destroy() end
			ice:Destroy()
			for _, m in CollectionService:GetTagged("Prop") do if m:GetAttribute("TaskWood") then m:Destroy() end end -- запас задачи с собой не увезти
			solve(t, "The ice melted and all the wood here burned up. The road is open!", t.gate.Position, "ice")
		end
	end
end

---------------------------------------------------------------- подъёмный мост: вес на весах
function START.Drawbridge(t)
	local deck, scale = t.m:FindFirstChild("Deck") :: Model, t.m:FindFirstChild("Scale") :: Model
	local top = scale:FindFirstChild("Top") :: BasePart
	local down, rest = deck:GetAttribute("Down") :: CFrame, scale:GetPivot()
	local kg = Config.Cargo.Kg :: {[string]: number}
	local base = top.CFrame
	local function load(): number
		local sum = 0
		local function on(pos: Vector3): boolean
			local lp = base:PointToObjectSpace(pos)
			return math.abs(lp.X) < 4.9 and math.abs(lp.Z) < 4.9 and lp.Y > -1 and lp.Y < 10
		end
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("Holder") and not m:GetAttribute("Attached") and on(m.PrimaryPart.Position) then
				sum += kg[m:GetAttribute("ItemId") :: string] or 1
			end
		end
		for _, p in Players:GetPlayers() do
			local r, h = rootOf(p)
			if r and h and not h.SeatPart and on(r.Position) then
				sum += C.PersonKg
				local item, id = held(p)
				if item and id then sum += kg[id] or 1 end
			end
		end
		return sum
	end
	local UP = 74
	line(t, ("Weigh down the scale to lower the bridge: stones from %s, cargo or friends"):format(say(t)))
	local angle, moving, last, sum = UP, false, -1, 0
	local tick = 0
	while alive(t) do
		local dt = RunService.Heartbeat:Wait()
		local sled = sledPos()
		if not sled or (sled - t.gate.Position).Magnitude > 700 then task.wait(0.5) continue end
		tick += dt
		if tick > 0.2 then
			tick = 0; sum = if t.m:GetAttribute("Force") then C.BridgeNeed else load()
			line(t, ("The scale lowers the bridge: %d of %d kg. Put stones from %s, cargo or friends on it"):format(sum, C.BridgeNeed, say(t)))
			progress(t, sum / C.BridgeNeed)
			if sum ~= last then last = sum; scale:PivotTo(rest * CFrame.new(0, -0.55 * math.min(1, sum / C.BridgeNeed), 0)) end
		end
		-- на мосту кто-то есть: он не поднимается
		local busy, crossed = false, false
		local function over(pos: Vector3)
			local lp = down:PointToObjectSpace(pos)
			if math.abs(lp.X) < 15 and lp.Z < 6 and lp.Z > -56 and lp.Y > -6 then busy = true end
			return lp.Z < -58 and math.abs(lp.X) < 40
		end
		if over(sled) then crossed = true end
		for _, p in Players:GetPlayers() do local r = rootOf(p); if r then over(r.Position) end end
		local want = UP * (1 - math.clamp(sum / C.BridgeNeed, 0, 1))
		if want > angle and busy then want = angle end
		local was = angle
		angle += math.clamp(want - angle, -C.BridgeSpeed * dt, C.BridgeSpeed * 0.6 * dt)
		if math.abs(angle - was) > 0.001 then
			if not moving then moving = true; Fx:FireAllClients("chain", down.Position) end
			deck:PivotTo(down * CFrame.Angles(math.rad(angle), 0, 0))
		elseif moving then
			moving = false
			if angle < 0.5 then Fx:FireAllClients("clank", (down * CFrame.new(0, 0, -48)).Position) end
		end
		if crossed and angle < 1 then
			deck:PivotTo(down)
			solve(t, "The bridge is behind you!", down.Position)
		end
	end
end

---------------------------------------------------------------- ворота без тока: кабель от столба к столбу
function START.PowerGate(t)
	line(t, ("No power. Bring the cable from %s, pole by pole"):format(say(t)))
	local poles = named(t.m, "Lamp")
	table.sort(poles, function(a, b) return (a:GetAttribute("N") :: number) > (b:GetAttribute("N") :: number) end)
	local panel, reel, door = t.m:FindFirstChild("Panel") :: Model, t.m:FindFirstChild("Reel") :: Model, t.m:FindFirstChild("Door") :: Model
	local nodes: {{pos: Vector3, m: Model, at: Attachment}} = {}
	local function node(m: Model, up: number)
		local pos = m:GetPivot().Position + Vector3.yAxis * up
		local g = Instance.new("Part"); g.Name = "Plug"; g.Shape = Enum.PartType.Ball; g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
		g.Size = Vector3.one * 0.6; g.Color = Color3.fromRGB(40, 44, 52); g.Material = Enum.Material.Metal; g.CFrame = CFrame.new(pos); g.Parent = t.m
		local a = Instance.new("Attachment"); a.Parent = g
		table.insert(nodes, { pos = pos, m = m, at = a })
	end
	node(reel, 1.8) -- из витков катушки, а не из крышки
	for _, p in poles do node(p, 7.5) end
	node(panel, 5)
	local function cable(a: Attachment, b: Attachment, len: number): RopeConstraint
		local r = Instance.new("RopeConstraint"); r.Attachment0 = a; r.Attachment1 = b; r.Length = len; r.Visible = true; r.Thickness = 0.28; r.Color = BrickColor.new("Really black"); r.Parent = a
		return r
	end
	local at, who, rope, hand, pr = 1, nil :: Player?, nil :: RopeConstraint?, nil :: Attachment?, nil :: ProximityPrompt?
	local take: () -> ()
	local function free()
		if who then who:SetAttribute("CarrySlow", nil); who:SetAttribute("Cable", nil) end
		who = nil
		if rope then rope:Destroy(); rope = nil end
		if hand then hand:Destroy(); hand = nil end
	end
	local function spot(i: number, action: string, object: string): ProximityPrompt
		if pr and pr.Parent then (pr.Parent :: Instance):Destroy() end
		local base = nodes[i].m:GetPivot().Position
		pr = prompt(base + Vector3.yAxis * 3.5, t.m, action, object, 11, 0.3)
		return pr :: ProximityPrompt
	end
	local function plug(p: Player)
		if p ~= who then RunState.hint(p, "Only the one carrying the cable can plug it in") return end
		local from, to = nodes[at], nodes[at + 1]
		free()
		cable(from.at, to.at, (from.pos - to.pos).Magnitude * 1.006)
		at += 1
		to.m:SetAttribute("Powered", true)
		for _, d in to.m:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Window" then
				local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 205, 120); l.Range = 26; l.Brightness = 1; l.Parent = d
			end
		end
		Fx:FireAllClients("zap", to.pos)
		progress(t, (at - 1) / (#nodes - 1))
		if at < #nodes then take() return end
		if pr and pr.Parent then (pr.Parent :: Instance):Destroy() end
		-- ток пошёл: створка уходит вверх
		local gl = part(t, "GateLight")
		local l = gl and gl:FindFirstChildOfClass("PointLight"); if l then l.Color = Color3.fromRGB(110, 255, 140) end
		local from0 = door:GetPivot()
		solve(t, "The power is on, the gate is opening!", door:GetPivot().Position, "gate")
		task.spawn(function()
			local k = 0
			while k < 1 and door.Parent do
				k = math.min(1, k + RunService.Heartbeat:Wait() / 3.2)
				door:PivotTo(from0 * CFrame.new(0, 19 * k * k * (3 - 2 * k), 0))
			end
		end)
	end
	take = function()
		local first = at == 1
		spot(at, "Take the cable", if first then "Cable reel" else "Cable").Triggered:Connect(function(p: Player)
			if who or not alive(t) then return end
			local r, h = rootOf(p)
			if not r or not h or h.SeatPart then return end
			who = p
			p:SetAttribute("CarrySlow", C.CableSlow); p:SetAttribute("Cable", true)
			hand = Instance.new("Attachment"); hand.Position = Vector3.new(1.1, -0.2, -0.8); hand.Parent = r
			rope = cable(nodes[at].at, hand, C.CableLen)
			local live = rope :: RopeConstraint
			live.Visible = false -- это только поводок: кабель от столба до кисти каждый клиент рисует у себя (Hands)
			live:SetAttribute("Holder", p.UserId)
			CollectionService:AddTag(live, "HeldCable")
			notify(p, if at == #nodes - 1 then "Plug it into the panel at the gate" else "Carry the cable to the next pole")
			Fx:FireAllClients("clank", nodes[at].pos)
			spot(at + 1, "Plug in", if at + 1 == #nodes then "Gate panel" else "Pole").Triggered:Connect(plug)
		end)
	end
	take()
	progress(t, 0)
	while alive(t) do
		task.wait(0.2)
		local boss = t.m:GetAttribute("Force") and Players:GetPlayerByUserId(t.m:GetAttribute("Force") :: number)
		if boss and at < #nodes then
			if who ~= boss then free(); who = boss end
			plug(boss)
			continue
		end
		local p = who
		if not p then continue end
		local r, h = rootOf(p)
		if r and h and h.SeatPart == nil and (r.Position - nodes[at].pos).Magnitude < C.CableLen + 3 then continue end
		free()
		if r then notify(p, "The cable slipped out of your hands. Take it from the last pole", "warn") end
		take()
	end
	free()
end

---------------------------------------------------------------- снежный вал: шум
function START.SnowDam(t)
	line(t, ("Bring the snow down with noise: horn, shots, dynamite or the bell in the yard of %s. Then keep away!"):format(say(t)))
	local noise = 0
	t.noise = function(n: number)
		noise = math.min(130, noise + n)
	end
	local rope = part(t, "BellRope")
	if rope then
		local bellAt = 0
		local pr = prompt(rope.Position, t.m, "Ring the bell", "Bell rope", 10, 0.25)
		t.m:GetAttributeChangedSignal("Solved"):Once(function() pr.Enabled = false end) -- снег сошёл: звонить больше незачем
		pr.Triggered:Connect(function()
			if not alive(t) or os.clock() < bellAt then return end
			bellAt = os.clock() + 2.6
			Fx:FireAllClients("bell", rope:GetAttribute("Top"), rope.Parent, rope.CFrame)
			if alive(t) then noise = math.min(130, noise + C.Noise.Bell) end
		end)
	end
	-- у храма свой большой колокол: бьёт трижды, и снег его слышит
	local site = t.m:FindFirstChild("Site")
	if site and site:GetAttribute("Wonder") == "Temple" then
		site:GetAttributeChangedSignal("Used"):Once(function() if alive(t) then noise = math.min(130, noise + C.Noise.Bell * 3) end end)
	end
	local seen, sent = 0, 0
	while alive(t) do
		local dt = task.wait(0.2)
		local s = RunState.sled()
		if s and s.PrimaryPart and s:GetAttribute("EngineOn") and (s.PrimaryPart.Position - t.gate.Position).Magnitude < 160 then
			local motor = Config.Motors[s:GetAttribute("Engine") or ""]
			if motor and motor.Loud then noise += C.Noise.Motor * dt end
		end
		if noise > seen + 6 and os.clock() > sent then sent = os.clock() + 0.7; Fx:FireAllClients("crumbs", t.gate.Position, t.gate, noise / 100) end
		noise = if t.m:GetAttribute("Force") then 100 else math.max(0, noise - C.Noise.Decay * dt)
		seen = noise
		progress(t, noise / 100)
		if noise < 100 then continue end
		-- сходит: полторы секунды гула, потом снег сметает всех, кто стоит под валом
		line(t, "It is coming down! Run!")
		Fx:FireAllClients("rumble", t.gate.Position, t.gate)
		task.wait(1.7)
		local box, plug = t.m:FindFirstChild("Snow"), part(t, "Plug")
		if not box then break end
		Fx:FireAllClients("snow", t.gate.Position, t.gate)
		local function under(pos: Vector3): boolean
			local lp = t.gate:PointToObjectSpace(pos)
			return lp.Z < C.BuryRange and lp.Z > -50 and math.abs(lp.X) < 40
		end
		for _, w in RunState.field.people() do
			if under(w.root.Position) and not w.riding then RunState.field.hurt(w, (t.gate * CFrame.new(0, 0, -20)).Position, 22, 30, 42, "The snow swept you away! Next time stand farther") end
		end
		local sp = sledPos()
		if sp and under(sp) then RunState.field.hitSled(48, (t.gate * CFrame.new(0, 0, -20)).Position, "The snow hit the sled!") end
		if plug then plug:Destroy() end
		local list = {}
		for _, d in box:GetChildren() do if d:IsA("Model") then table.insert(list, { m = d, at = d:GetPivot(), k = if d.Name == "Clump" then 1.6 else 1, x = rng:NextNumber(-8, 8) }) end end
		local k = 0
		while k < 1 and box.Parent do
			k = math.min(1, k + RunService.Heartbeat:Wait() / 1.7)
			for _, d in list do d.m:PivotTo(d.at + t.gate.RightVector * d.x * k - t.gate.LookVector * (15 * k) - Vector3.yAxis * ((if d.k > 1 then 44 else 26) * k * k)) end
		end
		box:Destroy()
		solve(t, "The snow came down, the road is open!", t.gate.Position)
	end
end
local function loud(pos: Vector3, n: number, range: number)
	for _, t in tasks do
		if t.noise and alive(t) and (t.gate.Position - pos).Magnitude < range then t.noise(n) end
	end
end
RunState.Loud.Event:Connect(function(pos: Vector3) loud(pos, C.Noise.Shot, 260) end)
RunState.Blast.Event:Connect(function(_by: Player, pos: Vector3) loud(pos, C.Noise.Blast, 260) end)
local hornAt = 0
task.spawn(function()
	(Remotes:WaitForChild("SledHorn") :: RemoteEvent).OnServerEvent:Connect(function(p: Player)
		local r, h = rootOf(p)
		if not r or not h or not h.SeatPart or os.clock() < hornAt or (h.Parent and h.Parent:GetAttribute("Frozen")) then return end
		hornAt = os.clock() + Config.OnFoot.HornCooldown
		loud(r.Position, C.Noise.Horn, 240)
	end)
end)

---------------------------------------------------------------- мост без настила: доски по одной связке
function START.BrokenBridge(t)
	local near, len = t.m:GetAttribute("Gap") :: CFrame, t.m:GetAttribute("GapLen") :: number
	local n, laid = C.Planks, 0
	local step = (len + 4) / n
	local pr: ProximityPrompt
	local function count()
		line(t, ("Lay the bridge: %d of %d. Planks are at %s, the sled fits the trail"):format(laid, n, say(t)))
		progress(t, laid / n)
	end
	local function lay(p: Player)
		if not alive(t) then return end
		local item, id = held(p)
		if not t.m:GetAttribute("Force") then
			if not item or id ~= "Planks" then notify(p, ("Bring a bundle of planks from %s"):format(say(t)), "warn") return end
			item:Destroy()
		end
		laid += 1
		local at = near * CFrame.new(0, 0, 2 - (laid - 0.5) * step)
		local deck = Instance.new("Part"); deck.Name = "Road"; deck.Anchored = true; deck.Transparency = 1; deck.CastShadow = false; deck.Material = Enum.Material.WoodPlanks
		deck.Size = Vector3.new(22, 1.6, step + 0.1); deck.CFrame = at * CFrame.new(0, -0.8, 0); deck.Parent = t.m
		Dress.fit("TimberSpan", at * CFrame.new(0, 0.02, 0), deck, Vector3.new(22 / 50, 0.12, step / 20))
		Fx:FireAllClients("planks", at.Position)
		count()
		local spot = pr.Parent :: BasePart
		spot.CFrame = near * CFrame.new(0, 1.5, 1.5 - laid * step)
		if laid >= n then
			spot:Destroy()
			solve(t, "The bridge is whole again!", near.Position)
		else notifyAll(("%s laid the planks: %d of %d"):format(p.DisplayName, laid, n)) end
	end
	pr = prompt((near * CFrame.new(0, 1.5, 1.5)).Position, t.m, "Lay the planks", "Bridge", 12, 0.6)
	pr.Triggered:Connect(lay)
	forced(t, function(p)
		while alive(t) do lay(p); task.wait(0.35) end
	end)
	t.need = function() return n - laid end
	count()
end

---------------------------------------------------------------- запас: без нужной вещи дорогу не открыть, поэтому она не кончается
-- докуда от ворот считать своим: поляна бывает и дальше 520
local function reach(t: Task): number return math.max(520, (t.camp.Position - t.gate.Position).Magnitude + 80) end
local function stock(t: Task, first: boolean)
	local id = t.m:GetAttribute("Stock") :: string?
	if not id then return end
	local spots = {}
	for _, g in t.m:GetChildren() do if g.Name == "Stock" and g:IsA("BasePart") then table.insert(spots, g) end end
	if #spots == 0 then return end
	local function busy(g: BasePart): boolean
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and m.PrimaryPart and (m.PrimaryPart.Position - g.Position).Magnitude < 3 then return true end
		end
		return false
	end
	local have = 0
	if not first then
		for _, m in CollectionService:GetTagged("Prop") do
			if m:IsA("Model") and m:GetAttribute("ItemId") == id and m.PrimaryPart and m:IsDescendantOf(workspace) then
				local pos = m.PrimaryPart.Position
				if (pos - t.gate.Position).Magnitude < reach(t) and pos.Y > t.gate.Position.Y - 60 then have += 1 end
			end
		end
	end
	local want = if first then #spots elseif t.need then t.need() else (t.m:GetAttribute("StockMin") :: number?) or 1
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local skip: {Instance} = {}
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	rp.FilterDescendantsInstances = skip
	for _, g in spots do
		if have >= want then break end
		if busy(g) then continue end
		local hit = workspace:Raycast(g.Position + Vector3.yAxis * 3, Vector3.yAxis * -12, rp)
		local m = RunState.MakeProp:Invoke(id, CFrame.new(if hit then hit.Position else g.Position) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.new(0, 0.3, 0)) :: Model?
		if m then
			m.Parent = t.m.Parent
			if id == "Firewood" then m:SetAttribute("TaskWood", true) end
			local bcf, size = m:GetBoundingBox()
			if hit then m:PivotTo(m:GetPivot() + Vector3.yAxis * (hit.Position.Y + 0.05 - bcf.Position.Y + size.Y / 2)) end
			local h = m.PrimaryPart
			if h then h.Anchored = true end -- лежит, пока не возьмут: не скатится, пока рядом никого нет
			have += 1
		end
	end
end

local function begin(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) or m:GetAttribute("Ready") then return end
	m:SetAttribute("Ready", true)
	local kind = m:GetAttribute("Kind") :: string
	local pts: {Vector3} = {}
	for _, d in m:GetChildren() do if d.Name == "TrailPoint" and d:IsA("BasePart") then table.insert(pts, d.Position) end end
	local t: Task = { m = m, kind = kind, gate = m:GetAttribute("Gate") :: CFrame, camp = m:GetAttribute("Camp") :: CFrame, trail = pts, solved = false }
	table.insert(tasks, t)
	task.spawn(function()
		task.wait(1)
		stock(t, true)
		START[kind](t)
	end)
end
CollectionService:GetInstanceAddedSignal("RoadTask"):Connect(begin)
for _, m in CollectionService:GetTagged("RoadTask") do begin(m) end

---------------------------------------------------------------- тропа
-- стоит на тропе задачи: метель «далеко от саней» сюда не приходит (OffRoadService)
function RunState.onTrail(pos: Vector3): boolean
	for _, t in tasks do
		if ((t.camp.Position - pos) * FLAT).Magnitude < 240 then return true end -- лиса ведёт к кладу за поляну
		for _, q in t.trail do if ((q - pos) * FLAT).Magnitude < 85 then return true end end
	end
	return false
end
-- сани стоят у закрытой дороги: погода и лавины ждут (EventService)
function RunState.taskNear(range: number?): boolean
	local s = sledPos()
	if not s then return false end
	for _, t in tasks do if alive(t) and (t.gate.Position - s).Magnitude < (range or 420) then return true end end
	return false
end
local function warmAt(pos: Vector3): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - pos).Magnitude < C.Wind.Shelter then return true end
	end
	return false
end

local gustAt, stockAt = os.clock() + 6, 0
while true do
	local dt = task.wait(0.5)
	for i = #tasks, 1, -1 do if not tasks[i].m.Parent then table.remove(tasks, i) end end
	local now = os.clock()
	local gust = now > gustAt
	if gust then gustAt = now + rng:NextNumber(C.Wind.Every[1], C.Wind.Every[2]) end
	for _, p in Players:GetPlayers() do
		local r, h = rootOf(p)
		if p:GetAttribute("InScene") then r, h = nil, nil end -- смотрит катсцену
		local k = 0
		if r and h and not h.SeatPart and #tasks > 0 and not RunState.get("Hot") then
			for _, t in tasks do
				local near, idx = math.huge, 0
				for n, q in t.trail do
					local d = ((q - r.Position) * FLAT).Magnitude
					if d < near then near, idx = d, n end
				end
				if near < 75 and idx >= 3 then
					k = math.clamp((idx - 2) / 4, 0.3, 1)
					-- на поляне за домом и деревьями тише
					if (t.camp.Position - r.Position).Magnitude < 60 then k = 0.3 end
				end
			end
		end
		-- у места своя охрана: ждёт и тех, кто пришёл пешком, и тех, кто приехал на санях
		if r and h then
			for _, t in tasks do
				local beast = t.m:GetAttribute("Beast") :: string?
				local spot = beast and part(t, "BeastSpot")
				if beast and spot and not t.bear and alive(t) and (r.Position - spot.Position).Magnitude < 170 then
					t.bear = true
					local y = RunState.field.ground(spot.Position)
					local away = (spot.Position - r.Position) * FLAT
					RunState.field.spawn(beast, Vector3.new(spot.Position.X, y or spot.Position.Y, spot.Position.Z), if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis, t.m:GetAttribute("BeastNear") :: number?, true)
				end
			end
		end
		local safe = k > 0 and (warmAt((r :: BasePart).Position) or Shelter.roofed(p.Character :: Model, RunState.sled()))
		local want = if k > 0 then (if safe then 0.25 else k) else nil
		if p:GetAttribute("TrailWind") ~= want then p:SetAttribute("TrailWind", want) end
		if k > 0 and not safe then
			local cold = C.Wind.Cold * RunState.mul("Cold") * k * (if p:GetAttribute("Class") == "Firekeeper" then Config.ClassBonus.FirekeeperDrain else 1) * dt
			p:SetAttribute("Warmth", math.max(0, ((p:GetAttribute("Warmth") :: number?) or 100) - cold))
			if gust and k > 0.3 then
				local a = rng:NextNumber(0, 6.28)
				Fx:FireClient(p, "gust", Vector3.new(math.cos(a), 0, math.sin(a)), nil, k)
			end
		end
	end
	if now > stockAt then
		stockAt = now + 9
		for _, t in tasks do
			local s = sledPos()
			if alive(t) and s and (s - t.gate.Position).Magnitude < reach(t) then stock(t, false) end
		end
	end
end
