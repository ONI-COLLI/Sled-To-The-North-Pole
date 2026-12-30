--!strict
-- Толкание саней руками, как в Long Drive: зажал ПКМ, глядя на сани вблизи, и идёшь —
-- сани едут туда, куда ты идёшь, сила приложена в точке, где лежат руки (можно развернуть сани за край).
-- Сила — отдельный VectorForce на каждого толкающего; растёт с числом людей. Руки — атрибут Pushing (Hands).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)

local P = Config.Push
if not P or not P.Enabled then return end
local REACH = 7 -- как далеко от рук до точки на санях

local remote = Instance.new("RemoteEvent"); remote.Name = "PushSled"; remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
type Hold = { sled: Model, base: BasePart, att: Attachment, force: VectorForce } -- base — рама саней или тело прицепа
local holds: {[Player]: Hold} = {}
local function stopHold(p: Player)
	local h = holds[p]
	holds[p] = nil
	if h then h.att:Destroy(); h.force:Destroy() end
end
local function trailerOf(sled: Model): BasePart?
	local m = sled:FindFirstChild("Part_Hitch")
	return m and m:FindFirstChild("TrailerBody") :: BasePart?
end
-- клиент: ("start", сани, точка касания, взялись ли за прицеп) / ("stop")
remote.OnServerEvent:Connect(function(p: Player, what: any, sled: any, at: any, onTrailer: any)
	stopHold(p)
	if what ~= "start" or typeof(sled) ~= "Instance" or not sled:IsA("Model") or not CollectionService:HasTag(sled, "Sled") then return end
	if typeof(at) ~= "Vector3" or at ~= at then return end
	local tb = if onTrailer == true then trailerOf(sled) else nil
	local base = tb or sled.PrimaryPart
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not base or not root or (root.Position - at).Magnitude > REACH + 3 or (p.Character :: Model):GetAttribute("Frozen") then return end
	if tb and (tb.Position - at).Magnitude > tb.Size.Magnitude then return end
	if base.Anchored and RunState.get("State") == "Waiting" then -- до выезда сани закреплены: говорим, а не молчим
		local n = ReplicatedStorage.Remotes:FindFirstChild("Notify") :: RemoteEvent?
		if n then n:FireClient(p, "The sled is parked. Sit in front and press W to set off", "info") end
		return
	end
	local att = Instance.new("Attachment"); att.Name = "PushHand_" .. p.UserId
	att.WorldPosition = at; att.Parent = base
	att.Position = base.CFrame:PointToObjectSpace(at)
	local f = Instance.new("VectorForce"); f.Name = "PushHand_" .. p.UserId
	f.Attachment0 = att; f.RelativeTo = Enum.ActuatorRelativeTo.World; f.ApplyAtCenterOfMass = false; f.Force = Vector3.zero
	f.Parent = base
	holds[p] = { sled = sled, base = base, att = att, force = f }
end)
Players.PlayerRemoving:Connect(stopHold)

type Rig = { attachment: Attachment, force: VectorForce, wall: BasePart, weld: WeldConstraint, placed: number?, lo: Vector3?, hi: Vector3? }
local rigs: {[Model]: Rig} = {}

-- габарит видимых частей саней в осях base (упор и невидимые детали не в счёт)
local function extents(sled: Model, base: BasePart): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in sled:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "PushWall" and d.Transparency < 1 then
			local cf = base.CFrame:ToObjectSpace(d.CFrame)
			local h = d.Size / 2
			for _, k in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
				Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
				local v = cf * (h * k)
				lo = lo:Min(v); hi = hi:Max(v)
			end
		end
	end
	return lo, hi
end

local SKIRT = 1.8
-- упор ставится на стоянке: к тому времени у саней уже есть багажник и украшения
local function placeWall(sled: Model, base: BasePart, rig: Rig)
	local lo, hi = extents(sled, base)
	if lo.X == math.huge then return end
	rig.lo, rig.hi = lo, hi
	local wall = rig.wall
	-- низ упора выше полозьев: с одним полозом сани накренены, угол упора цеплял снег, и они крутились вокруг него
	local cf = base.CFrame * CFrame.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2 + 1 + SKIRT / 2, hi.Z - 0.3)
	if (wall.CFrame.Position - cf.Position).Magnitude < 0.05 and (wall.Size.X - (hi.X - lo.X)) ^ 2 < 0.01 then return end
	-- сварку на время снимаем: иначе CFrame упора двигает все сани
	rig.weld.Enabled = false
	wall.Size = Vector3.new(hi.X - lo.X, math.max(1, hi.Y - lo.Y - SKIRT), 0.6)
	wall.CFrame = cf
	rig.weld.Enabled = true
end

local function setupSled(sled: Instance)
	-- шаблон в ServerStorage тоже с меткой Sled: ему упор не нужен (иначе копия приедет в новые сани)
	if not sled:IsA("Model") or rigs[sled] or not sled:IsDescendantOf(workspace) then return end
	local base = sled.PrimaryPart
	if not base then return end
	for _, c in sled:GetChildren() do if c.Name == "PushWall" then c:Destroy() end end
	local att = Instance.new("Attachment")
	att.Name = "PushAttach"
	att.Parent = base
	local force = Instance.new("VectorForce")
	force.Name = "PushForce"
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = base
	-- невидимый упор у заднего края: багажник низкий, без упора толкающий заходит на сани.
	-- с прицепом упор выключен, чтобы не цеплять его на поворотах. Место — placeWall
	local wall = Instance.new("Part")
	wall.Name = "PushWall"
	wall.Transparency = 1; wall.Massless = true; wall.CanQuery = false; wall.CanTouch = false
	wall.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	wall.Size = Vector3.new(1, 1, 0.6)
	wall.CFrame = base.CFrame
	wall.Parent = sled
	local weld = Instance.new("WeldConstraint"); weld.Part0 = base; weld.Part1 = wall; weld.Parent = wall
	local function syncWall() wall.CanCollide = sled:GetAttribute("Slot_Hitch") ~= "Trailer" end
	syncWall()
	sled:GetAttributeChangedSignal("Slot_Hitch"):Connect(syncWall)
	rigs[sled] = { attachment = att, force = force, wall = wall, weld = weld }
	sled.Destroying:Connect(function()
		rigs[sled] = nil
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)

-- кто сейчас толкает: атрибут Pushing на персонаже, по нему клиент ставит руки на сани (Hands)
local pushing: {[Model]: boolean} = {}
local pushed: {[Model]: boolean} = {} -- сани, которые сейчас толкают (SledService не держит их стояночным тормозом)

-- сколько весит то, что стоит и лежит на санях: детали набора (KitIn_*), найденные детали (Slot_*)
-- и прикреплённый груз. LoadKg — всё вместе (для толчка руками), CargoKg — только груз (для разгона на ходу)
local L, C = Config.PartsLoot, Config.Cargo
local loadAt = 0
local function weighSled(sled: Model, base: BasePart)
	local kit, cargo = 0, 0
	for attr, v in sled:GetAttributes() do
		local kind = string.match(attr, "^KitIn_(%w+)$")
		local half = type(v) == "string" and string.match(attr, "^HalfId_%a+$") ~= nil
		local slotId = if type(v) == "string" and (half or string.match(attr, "^Slot_%a+$")) then v else nil
		local id = if kind and v then kind else slotId
		-- вес в Kg — за штуку: у парных деталей в слоте стоят две
		local n = if slotId and not half and (Config.Parts :: any)[slotId] and (Config.Parts :: any)[slotId].Pair then 2 else 1
		if id then kit += ((L.Kg :: {[string]: number})[id] or L.DefaultKg) * n end
	end
	for _, m in CollectionService:GetTagged("Prop") do
		local h = m:IsA("Model") and m.PrimaryPart
		local w = h and h:FindFirstChild("PropWeld") :: WeldConstraint?
		if w and w.Part0 == base and m:GetAttribute("Attached") then
			cargo += (C.Kg :: {[string]: number})[m:GetAttribute("ItemId") :: string] or 1
		end
	end
	-- детали, приваренные поверх саней как груз (PartsService)
	for _, m in sled:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Strapped") then
			local id = (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) :: string?
			cargo += (id and (L.Kg :: {[string]: number})[id]) or L.DefaultKg
		end
	end
	local function set(n: string, x: number)
		x = math.floor(x * 10 + 0.5) / 10
		if sled:GetAttribute(n) ~= x then sled:SetAttribute(n, x) end
	end
	set("LoadKg", kit + cargo)
	set("CargoKg", cargo)
end

RunService.Heartbeat:Connect(function()
	table.clear(pushing)
	table.clear(pushed)
	if os.clock() > loadAt then
		loadAt = os.clock() + 0.5
		for _, s in CollectionService:GetTagged("Sled") do
			if s:IsA("Model") and s.PrimaryPart then weighSled(s, s.PrimaryPart) end
		end
	end
	table.clear(pushed) -- кого толкают, считаем заново каждый кадр
	for sled, rig in rigs do
		local base = sled.PrimaryPart
		if not base or not base.Parent then continue end
		local state = RunState.get("State")
		local forward = Vector3.new(base.CFrame.LookVector.X, 0, base.CFrame.LookVector.Z)
		if forward.Magnitude > 0.01 then forward = forward.Unit end
		if (base.Anchored or not rig.lo) and os.clock() - (rig.placed or 0) > 1 then
			rig.placed = os.clock()
			placeWall(sled, base, rig)
		end
		if (state ~= "Riding" and state ~= "Camp" and state ~= "Waiting") or base.Anchored then
			rig.force.Force = Vector3.zero
			continue
		end
		rig.force.Force = Vector3.zero
	end
	-- руки на санях: толкаем туда, куда идёт человек (не дальше REACH и не быстрее MaxSpeed)
	local count: {[BasePart]: number} = {}
	for p, h in holds do
		local base = h.base
		local main = h.sled.PrimaryPart
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local state = RunState.get("State")
		if not base.Parent or not main or not h.sled.Parent or not hum or not root or hum.Health <= 0 or hum.SeatPart or (char :: Model):GetAttribute("Ragdolled") or (char :: Model):GetAttribute("Frozen")
			or (root.Position - h.att.WorldPosition).Magnitude > REACH + 2 then
			stopHold(p)
			continue
		end
		pushing[char :: Model] = true
		-- где руки — видят все (Hands); обновляем не каждый кадр
		local at = h.att.WorldPosition
		local was = (char :: Model):GetAttribute("PushAt") :: Vector3?
		if not was or (was - at).Magnitude > 0.3 then (char :: Model):SetAttribute("PushAt", at) end
		local move = hum.MoveDirection * Vector3.new(1, 0, 1)
		local n = (count[base] or 0) + 1
		count[base] = n
		-- прицеп на крюке едет вместе с санями: толкают обоих, за что бы ни взялись. Отцепленный — сам по себе
		local tb = trailerOf(h.sled)
		local both = tb ~= nil and h.sled:GetAttribute("TrailerHitched") == true
		local free = both or base == main -- сани тоже поедут
		-- держат и идут — толкают, даже на пределе скорости (иначе тормоз стоящих саней дёргал бы их)
		if move.Magnitude >= 0.1 and not base.Anchored and free then pushed[h.sled] = true end
		if base.Anchored or (state ~= "Riding" and state ~= "Camp" and state ~= "Waiting") or move.Magnitude < 0.1 or n > P.MaxPushers
			or base.AssemblyLinearVelocity:Dot(move.Unit) > P.MaxSpeed then
			h.force.Force = Vector3.zero
		else
			-- чем тяжелее сани с деталями и грузом, тем медленнее разгоняются от толчка
			local kg = P.BodyKg + (if free then (h.sled:GetAttribute("LoadKg") :: number?) or 0 else 0)
			local mass = if both and tb then main.AssemblyMass + tb.AssemblyMass else base.AssemblyMass
			h.force.Force = move.Unit * mass * P.Force / kg
		end
	end
	for _, s in CollectionService:GetTagged("Sled") do
		local v = if pushed[s :: Model] then true else nil
		if s:GetAttribute("Pushed") ~= v then s:SetAttribute("Pushed", v) end
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c then
			local v = if pushing[c] then true else nil
			if c:GetAttribute("Pushing") ~= v then c:SetAttribute("Pushing", v) end
			if not v and c:GetAttribute("PushAt") then c:SetAttribute("PushAt", nil) end
		end
	end
end)
