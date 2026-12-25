--!strict
-- Верёвочный мост качается сам: полотно (метка RopeDeck) и доски на нём двигаются вместе, сани и люди едут с мостом, а не скользят по нему.
-- Чем быстрее едут сани, тем сильнее размах (Config.Ride.Planks); проехали или остановились — мост медленно успокаивается.
-- Качание считается по общему времени, поэтому у всех игроков мост в одном и том же месте.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FAR = 420

type Look = { p: BasePart, rel: CFrame }
type Deck = { p: BasePart, home: CFrame, top: CFrame, u: number, half: number, looks: {Look} }
type Bridge = { decks: {Deck}, len: number, amp: number, sag: number, at: number, phase: number, x: number? }
local bridges: {[number]: Bridge} = {}

local function looksOf(d: Deck)
	table.clear(d.looks)
	for _, x in d.p:GetDescendants() do
		if x:IsA("BasePart") then table.insert(d.looks, { p = x, rel = d.home:ToObjectSpace(x.CFrame) }) end
	end
end
local function add(p: Instance)
	if not p:IsA("BasePart") or not p:IsDescendantOf(workspace) then return end
	local id, u, len = p:GetAttribute("RopeId") :: number?, p:GetAttribute("RopeU") :: number?, p:GetAttribute("RopeL") :: number?
	if not id or not u or not len then return end
	local b = bridges[id]
	if not b then b = { decks = {}, len = len, amp = 0, sag = 0, at = 0.5, phase = (id % 63) / 10 }; bridges[id] = b end
	local d: Deck = { p = p, home = p.CFrame, top = p.CFrame * CFrame.new(0, p.Size.Y / 2, 0), u = u, half = p.Size.Z / 2, looks = {} }
	looksOf(d)
	table.insert(b.decks, d)
end
local function drop(p: Instance)
	for id, b in bridges do
		for i, d in b.decks do
			if d.p == p then table.remove(b.decks, i) break end
		end
		if #b.decks == 0 then bridges[id] = nil end
	end
end
for _, p in CollectionService:GetTagged("RopeDeck") do add(p) end
CollectionService:GetInstanceAddedSignal("RopeDeck"):Connect(function(p) task.defer(add, p) end)
CollectionService:GetInstanceRemovedSignal("RopeDeck"):Connect(drop)

local moved: {BasePart}, places: {CFrame} = {}, {}
RunService.PreSimulation:Connect(function(dt)
	if not next(bridges) then return end
	local P = Config.Ride.Planks
	local eye = workspace.CurrentCamera.CFrame.Position
	local sled = workspace:FindFirstChild("Sled")
	local base = if sled and sled:IsA("Model") then sled.PrimaryPart else nil
	table.clear(moved); table.clear(places)
	local t = workspace:GetServerTimeNow() % 6000
	for _, b in bridges do
		local first = b.decks[1]
		if not first or (first.home.Position - eye).Magnitude > FAR + b.len then continue end
		-- сани на мосту: где и как быстро
		local on = false
		if base then
			for _, d in b.decks do
				local lp = d.home:PointToObjectSpace(base.Position)
				if math.abs(lp.X) < d.p.Size.X / 2 + 3 and math.abs(lp.Z) <= d.half and lp.Y > -3 and lp.Y < 14 then
					on = true
					b.at = d.u - lp.Z / b.len
					break
				end
			end
		end
		local speed = if on and base then base.AssemblyLinearVelocity.Magnitude else 0
		local want = P.Calm + (P.Side - P.Calm) * math.clamp((speed - P.Safe) / (P.Full - P.Safe), 0, 1)
		b.amp += (want - b.amp) * (1 - math.exp(-dt * (if want > b.amp then 1.5 else 0.45)))
		b.sag += ((if on then P.Sag else 0) - b.sag) * (1 - math.exp(-dt * 5))
		local w = P.Rate
		local swing, rush = math.sin(w * t + b.phase), math.cos(w * t + b.phase) * w
		-- сдвиг моста в точке u: вбок, вверх-вниз (волна и прогиб под санями). У берегов мост стоит на месте
		local function shift(u: number): (number, number, number)
			local k = math.sin(math.pi * math.clamp(u, 0, 1))
			local near = (u - b.at) * b.len / 26
			return b.amp * k * swing, 0.16 * b.amp * k * math.sin(1.7 * w * t + u * 9) - b.sag * k * math.exp(-near * near), k
		end
		-- куда уходит мост под санями: и от качания, и от того, что они едут по изогнутому полотну (читает SledController)
		if on and base then
			local x = shift(b.at)
			if b.x then base:SetAttribute("DeckCarry", first.home.RightVector * math.clamp((x - b.x) / math.max(dt, 1 / 240), -12, 12)) end
			b.x = x
		else
			b.x = nil
		end
		for _, d in b.decks do
			local du = d.half / b.len
			local x0, y0 = shift(d.u - du)
			local x1, y1 = shift(d.u + du)
			local x, _, k = shift(d.u)
			local yaw, pitch = -math.atan((x1 - x0) / (2 * d.half)), math.atan((y1 - y0) / (2 * d.half))
			local top = d.top * CFrame.new(x, (y0 + y1) / 2, 0) * CFrame.Angles(pitch, yaw, x * P.Roll)
			local cf = top * CFrame.new(0, -d.p.Size.Y / 2, 0)
			-- скорость полотна: по ней едут люди и её читает SledController
			d.p.AssemblyLinearVelocity = d.top:VectorToWorldSpace(Vector3.new(b.amp * k * rush, 0, 0))
			table.insert(moved, d.p); table.insert(places, cf)
			if #d.looks == 0 then looksOf(d) end
			for _, l in d.looks do table.insert(moved, l.p); table.insert(places, cf * l.rel) end
		end
	end
	if #moved > 0 then workspace:BulkMoveTo(moved, places, Enum.BulkMoveMode.FireCFrameChanged) end
end)
