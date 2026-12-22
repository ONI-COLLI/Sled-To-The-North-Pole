--!strict
-- M9: запчасти на дороге. Спавн у обочины, подбор, перенос, установка через
-- SledLook.install, замена (старая падает рядом) и отлёт при сильной аварии.
-- Слоты и эффекты — в Config.Parts и SledLook (Opus); этот модуль их не дублирует.
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Settle = require(game:GetService("ServerStorage").Settle)
local Heft = require(ReplicatedStorage.Shared.Heft)

local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
if not PARTS.Enabled or not L or not L.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")

local loose: {[Model]: boolean} = {}
local carried: {[Player]: Model} = {}
-- подсказка установки: пока запчасть несут, она висит на санях (запчасть за спиной и в кадр не попадает)
local installPrompts: {[Model]: ProximityPrompt} = {}
-- кто помогает нести тяжёлую деталь
local helpPrompts: {[Model]: ProximityPrompt} = {}
local helperOf: {[Model]: Player} = {}
local lastSection: any = nil
local spawnClock = 0

local function notify(p: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(p, text, kind or "info")
end

local function notifyAll(text: string, kind: string?)
	Remotes.Notify:FireAllClients(text, kind or "good")
end

-- звуки деталей: взяли, поставили (дерево или металл), сорвало. Играет SledAudio у всех, в точке мира
local PartSound = Instance.new("RemoteEvent"); PartSound.Name = "PartSound"; PartSound.Parent = Remotes
local function partSound(kind: string, pos: Vector3, metal: boolean?)
	PartSound:FireAllClients(kind, pos, metal == true)
end
-- где игрок нажал ЛКМ на детали (Interact шлёт перед нажатием подсказки): за это место её и берут
local GrabAt = Instance.new("RemoteEvent"); GrabAt.Name = "GrabAt"; GrabAt.Parent = Remotes
local grabAt: {[Player]: {m: Model, pos: Vector3, t: number}} = {}
GrabAt.OnServerEvent:Connect(function(p: Player, m: any, pos: any)
	if typeof(m) == "Instance" and m:IsA("Model") and typeof(pos) == "Vector3" then
		grabAt[p] = { m = m, pos = pos, t = os.clock() }
	end
end)
Players.PlayerRemoving:Connect(function(p) grabAt[p] = nil end)
-- бросить деталь из рук: клиент шлёт направление взгляда
local DropPart = Instance.new("RemoteEvent"); DropPart.Name = "DropPart"; DropPart.Parent = Remotes

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function partDef(id: string): any
	return PARTS[id]
end

local function allParts(m: Model): {BasePart}
	local list = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then table.insert(list, d) end
	end
	return list
end

local function primaryOf(m: Model): BasePart?
	local p = m.PrimaryPart
	if p and p:IsA("BasePart") then return p end
	local list = allParts(m)
	if #list > 0 then m.PrimaryPart = list[1]; return list[1] end
	return nil
end

-- точка опоры детали — центр саней, а не её собственный: ставим по центру габарита
local function centerAt(m: Model, target: CFrame)
	local pivot = m:GetPivot()
	local bbcf = m:GetBoundingBox()
	m:PivotTo(target * CFrame.new(-pivot:PointToObjectSpace(bbcf.Position)))
end

local function placeOnGround(m: Model, pos: Vector3, yaw: number)
	-- деталь ложится на снег, сугроб или пол сверху (Settle), а не под них; накрыто деревом или камнем — рядом
	local _, size = m:GetBoundingBox()
	pos = Settle.spot(pos, {m})
	local sled = RunState.sled()
	local y = Settle.height(CFrame.new(pos) * CFrame.Angles(0, yaw, 0), size, {m})
	centerAt(m, CFrame.new(pos.X, y + size.Y / 2 + 0.15, pos.Z) * CFrame.Angles(0, yaw, 0))
	-- рядом с санями деталь не плотная: иначе длинная может заклинить сани
	if sled and (sled:GetPivot().Position - pos).Magnitude < 24 then
		for _, d in allParts(m) do d.CanCollide = false end
	end
end

local K = Config.Kit

local function kitDef(m: Model): any
	local k = m:GetAttribute("KitPart") :: string?
	return k and K.Items[k]
end

local function kgOf(m: Model): number
	local id = (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) :: string?
	return (id and (L.Kg :: {[string]: number})[id]) or L.DefaultKg
end

local function isHeavy(m: Model): boolean
	local kd = kitDef(m)
	if kd then return kd.Heavy == true end
	return (L.Heavy :: {[string]: boolean})[m:GetAttribute("PartId") :: string] == true
end

local function titleOf(m: Model): string
	local kd = kitDef(m)
	if kd then return kd.Title end
	local def = partDef((m:GetAttribute("PartId") :: string?) or "")
	return if def then def.Title else "Sled part"
end

local function standing(p: Player): BasePart?
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum or hum.SeatPart or c:GetAttribute("Frozen") or c:GetAttribute("Ragdolled") then return nil end
	return rootOf(p)
end

local function helpCarry(h: Player, m: Model)
	local cp = Players:GetPlayerByUserId((m:GetAttribute("Carrier") :: number?) or 0)
	local cr, hr = cp and rootOf(cp), standing(h)
	if not cp or cp == h or not cr or not hr or helperOf[m] or carried[h] or not isHeavy(m) then return end
	if (cr.Position - hr.Position).Magnitude > L.HelpRange + 4 then return end
	helperOf[m] = h
	notifyAll(("%s helps %s carry the %s: stay close"):format(h.DisplayName, cp.DisplayName, titleOf(m)), "info")
end

local dropCarried: (Player, Vector3?) -> ()
-- CarrySlow на игроке: доля скорости с деталью в руках (OnFootService). С деталью в сани не сесть:
-- если игрока всё же усадили (возврат отставшего), деталь остаётся на снегу
local function tickCarriers()
	for _, p in Players:GetPlayers() do
		local m = carried[p]
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if m and hum and hum.SeatPart then dropCarried(p); m = nil end
		-- зацепилась за дерево или камень и осталась позади: выпускаем из рук
		local grab = m and m.PrimaryPart and m.PrimaryPart:FindFirstChild("KitGrab") :: Attachment?
		local r = rootOf(p)
		-- провалилась под снег (ниже ног): выпускаем, dropCarried положит к ногам
		local sunk = m and m.PrimaryPart and r and m.PrimaryPart.Position.Y < r.Position.Y - 12
		if sunk then
			dropCarried(p); m = nil; grab = nil
		end
		if m and grab and r and (grab.WorldPosition - r.Position).Magnitude > 11 then
			dropCarried(p); m = nil
			notify(p, "It got stuck and slipped out of your hands", "warn")
		end
		local slow = m ~= nil and isHeavy(m)
		if m and slow then
			local h = helperOf[m]
			if h then
				local hr, r = standing(h), rootOf(p)
				if h.Parent and hr and r and (hr.Position - r.Position).Magnitude <= L.HelpKeep then slow = false
				else helperOf[m] = nil; notify(p, "You carry it alone again", "warn") end
			end
		end
		-- шаг зависит от веса детали; тяжёлую в одиночку несут не быстрее HeavySpeedMul
		local v = if not m then nil else math.floor(Heft.walk(kgOf(m)) * 100 + 0.5) / 100
		if v and slow then v = math.min(v, L.HeavySpeedMul) end
		if p:GetAttribute("CarrySlow") ~= v then p:SetAttribute("CarrySlow", v) end
	end
end

local function setPrompts(m: Model, canTake: boolean, canInstall: boolean)
	local primary = primaryOf(m)
	if not primary then return end
	-- у длинной детали подсказка «взять» есть и в середине, и у обоих концов
	for _, d in primary:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "TakePrompt" then d.Enabled = canTake end
	end
	local install = installPrompts[m]
	if install then install.Enabled = canInstall end
	local help = helpPrompts[m]
	if help then help.Enabled = m:GetAttribute("Carrier") ~= nil and helperOf[m] == nil and #Players:GetPlayers() > 1 end
end

local spawnLoose: (string, Vector3, Instance, number, boolean?) -> Model?
-- снятая деталь помнит свой износ и топливо в баке
local function keepState(m: Model?, state: SledLook.State?)
	if not m or not state then return end
	m:SetAttribute("Wear", state.Wear); m:SetAttribute("Fuel", state.Fuel)
	m:SetAttribute("Q", if state.Q and state.Q < 1 then state.Q else nil)
	-- побывавшая сломанной деталь подписана: её статы хуже
	if state.Q and state.Q < 1 then
		for _, d in m:GetDescendants() do
			if d:IsA("ProximityPrompt") and string.sub(d.ObjectText, 1, 5) ~= "Bent " then d.ObjectText = "Bent " .. d.ObjectText end
		end
	end
end

-- снятая деталь ложится на снег; полозья — двумя отдельными лыжами
local function spawnOld(id: string, pos: Vector3, yaw: number, state: SledLook.State)
	for i = 1, if partDef(id).Slot == "Runners" then 2 else 1 do
		keepState(spawnLoose(id, pos + Vector3.new((i - 1) * 4, 0, 0), workspace.Track, yaw, SledLook.looksBent(state.Wear, state.Q)), state)
	end
end

local function halfState(sled: Model): SledLook.State
	return { Wear = sled:GetAttribute("Half_Wear") :: number?, Q = sled:GetAttribute("Half_Q") :: number? }
end

-- вторую лыжу пары искать полпути незачем: ближайшая впереди ненайденная деталь становится ею
local function bringSecond(id: string, from: Vector3)
	local best: Model?, bd = nil, math.huge
	for m in loose do
		local prim = primaryOf(m)
		local other = m:GetAttribute("PartId")
		if not prim or not other or m:GetAttribute("Carrier") or m:GetAttribute("Seen") then continue end
		local d = (prim.Position - from).Magnitude
		if other == id then return end
		if d > 350 and d < bd then best, bd = m, d end
	end
	if not best then return end
	local pos, parent = (primaryOf(best) :: BasePart).Position, best.Parent :: Instance
	best:Destroy()
	spawnLoose(id, pos, parent, math.random() * 6.28)
end

-- одна лыжа из рук: первая встаёт и ждёт вторую, со второй пара начинает работать
local function mountSki(p: Player, id: string, state: SledLook.State): (boolean, string)
	local def = partDef(id)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return false, "No sled" end
	local side = base.Position + base.CFrame.RightVector * 9
	local yaw = math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z)
	local half = sled:GetAttribute("Half_Id") :: string?
	local cur = sled:GetAttribute("Slot_Runners") :: string?
	if cur == id then return false, "Already installed" end
	if half == id then
		local h = halfState(sled)
		SledLook.setHalf(sled, nil)
		local ok, reason = SledLook.install(sled, id, { Wear = ((h.Wear or 100) + (state.Wear or 100)) / 2, Q = math.min(h.Q or 1, state.Q or 1) })
		if not ok then SledLook.setHalf(sled, id, h) return false, reason end
		notifyAll(("%s installed the second runner: %s"):format(p.DisplayName, def.Title), "built")
		if def.Text then notifyAll(def.Icon .. " " .. def.Text, "built") end
	else
		if half then
			local h = halfState(sled)
			SledLook.setHalf(sled, nil)
			keepState(spawnLoose(half, side, workspace.Track, yaw, SledLook.looksBent(h.Wear, h.Q)), h)
		elseif cur then
			local _, s = SledLook.remove(sled, "Runners")
			spawnOld(cur, side, yaw, s or {})
		end
		SledLook.setHalf(sled, id, state)
		notifyAll(("%s: 1 of 2 is on. Find the second!"):format(def.Title), "built")
		bringSecond(id, base.Position)
	end
	partSound("install", base.Position, true)
	return true, "Installed"
end

-- поставить деталь на сани; та, что стояла в слоте, ложится рядом с ними
local function mountPart(p: Player, id: string, state: SledLook.State): (boolean, string)
	local def = partDef(id)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not def or not sled or not base then return false, "No sled" end
	local oldId = sled:GetAttribute("Slot_" .. def.Slot) :: string?
	local oldState: SledLook.State = { Wear = sled:GetAttribute("Wear_" .. def.Slot) :: number?, Q = sled:GetAttribute("Q_" .. def.Slot) :: number?,
		Fuel = if def.Slot == "Engine" then sled:GetAttribute("Fuel") :: number? else nil }
	local ok, reason = SledLook.install(sled, id, state)
	if not ok then return false, reason end
	local half = if def.Slot == "Runners" then sled:GetAttribute("Half_Id") :: string? else nil
	if half then
		local h = halfState(sled)
		SledLook.setHalf(sled, nil)
		keepState(spawnLoose(half, base.Position + base.CFrame.RightVector * 9, workspace.Track, 0, SledLook.looksBent(h.Wear, h.Q)), h)
	end
	if oldId and oldId ~= id then
		local oldDef = partDef(oldId)
		local oldPos = base.Position + base.CFrame.RightVector * 8 + Vector3.new(0, 0, 2)
		spawnOld(oldId, oldPos, math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z), oldState)
		if oldDef then notifyAll(("%s swapped %s for %s; %s is on the snow"):format(p.DisplayName, oldDef.Title, def.Title, oldDef.Title), "built") end
	else
		notifyAll(("%s installed %s"):format(p.DisplayName, def.Title), "built")
		if def.Text then notifyAll(def.Icon .. " " .. def.Text, "built") end
	end
	partSound("install", base.Position, true)
	return true, "Installed"
end

-- сборка на старте: место детали на санях (SlotCF — CFrame её главной части в осях Base)
local function slotOf(m: Model, base: BasePart): CFrame?
	local sc = m:GetAttribute("SlotCF") :: CFrame?
	return sc and base.CFrame * sc
end

-- поставленная деталь видна на санях, пока её группа не собрана целиком (потом её заменяет меш скина)
local function showBuilt(sled: Model, base: BasePart, m: Model, group: string)
	local primary, slot = primaryOf(m), slotOf(m, base)
	if not primary or not slot then return end
	local folder = sled:FindFirstChild("KitBuilt") or Instance.new("Folder")
	folder.Name = "KitBuilt"; folder.Parent = sled
	local holder = Instance.new("Model"); holder.Name = "Built_" .. tostring(m:GetAttribute("KitPart"))
	holder:SetAttribute("Group", group); holder:SetAttribute("Kind", m:GetAttribute("KitPart"))
	holder.Parent = folder
	for _, d in allParts(m) do
		local c = d:Clone()
		for _, x in c:GetChildren() do if not x:IsA("SpecialMesh") then x:Destroy() end end
		c.CFrame = slot * primary.CFrame:ToObjectSpace(d.CFrame)
		c.Anchored = false; c.Massless = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
		c:SetAttribute("Group", group); c:SetAttribute("Kind", m:GetAttribute("KitPart"))
		c.Parent = holder
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = c; w.Parent = c
	end
end

-- сани на старте закреплены и стоят на том, что уже поставлено: без полозьев лежат днищем на снегу,
-- с одним — завалены на сторону без полоза, с обоими — ровно. Иначе одинокий полоз «висит» под санями
local RUN_LIFT = 1.16 -- от днища (Base) до низа полоза
-- что уже стоит в слоте: деталь набора той же группы, найденная деталь, одна лыжа из пары.
-- Новую деталь ставят только на пустое место: старую сначала снимают (ЛКМ по ней)
local function slotBusy(sled: Model, slot: string, newId: string?): string?
	for k, it in K.Items do
		if it.Group == slot and sled:GetAttribute("KitIn_" .. k) then return it.Title end
	end
	local cur = sled:GetAttribute("Slot_" .. slot) :: string?
	if cur then return partDef(cur).Title end
	local half = if slot == "Runners" then sled:GetAttribute("Half_Id") :: string? else nil
	if half and half ~= newId then return partDef(half).Title end
	return nil
end
local function poseSled(sled: Model)
	local base = sled.PrimaryPart
	if not base or not base.Anchored or RunState.get("State") ~= "Waiting" then return end
	local home = sled:GetAttribute("KitHome")
	if typeof(home) ~= "CFrame" then
		home = base.CFrame
		sled:SetAttribute("KitHome", home)
	end
	-- найденные полозья держат сани так же, как полозья набора: пара — ровно, одна лыжа стоит справа
	local pair = sled:GetAttribute("Slot_Runners") ~= nil
	local l = pair or sled:GetAttribute("KitIn_RunnerL")
	local r = pair or sled:GetAttribute("Half_Id") ~= nil or sled:GetAttribute("KitIn_RunnerR")
	local pose = CFrame.identity
	if l and r then
		pose = CFrame.identity
	elseif l or r then
		local x = (K.Items[if l then "RunnerL" else "RunnerR"].X :: number) -- стоит на этом полозе
		local half = base.Size.X / 2
		local th = math.atan2(RUN_LIFT, half + math.abs(x)) * (if l then -1 else 1)
		local pivot = CFrame.new(x, -base.Size.Y / 2 - RUN_LIFT, 0)
		pose = pivot * CFrame.Angles(0, 0, th) * pivot:Inverse()
	else
		pose = CFrame.new(0, -RUN_LIFT, 0)
	end
	local offset = base.CFrame:ToObjectSpace(sled:GetPivot())
	sled:PivotTo((home :: CFrame) * pose * offset)
end

local poseWatched: {[Model]: boolean} = setmetatable({}, { __mode = "k" }) :: any
local function watchPose(sled: Model)
	if poseWatched[sled] then return end
	poseWatched[sled] = true
	for _, a in {"Slot_Runners", "Half_Id"} do
		sled:GetAttributeChangedSignal(a):Connect(function() poseSled(sled) end)
	end
end

local function installKit(p: Player, m: Model, kind: string, force: boolean?)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local kd = K.Items[kind]
	local root, slot = rootOf(p), base and slotOf(m, base)
	if not sled or not base or not kd or not root or not slot then return end
	if not force and (root.Position - slot.Position).Magnitude > K.SlotRange + 3 then
		notify(p, "Bring it to the glowing spot on the sled", "warn")
		return
	end
	if sled:GetAttribute("KitIn_" .. kind) then return end
	-- на месте полозьев стоят найденные лыжи: сначала их снять
	local other = sled:GetAttribute("Slot_" .. kd.Group) or (kd.Group == "Runners" and sled:GetAttribute("Half_Id"))
	if other then
		notify(p, ("Take off the %s first"):format(partDef(other :: string).Title), "warn")
		return
	end
	showBuilt(sled, base, m, kd.Group)
	sled:SetAttribute("KitIn_" .. kind, true)
	poseSled(sled)
	-- прочность и качество детали едут с ней: побывавший сломанным полоз тормозит сани
	local q = (m:GetAttribute("Q") :: number?) or 1
	sled:SetAttribute("KitHP_" .. kind, (m:GetAttribute("Wear") :: number?) or 100)
	sled:SetAttribute("KitQ_" .. kind, if q < 1 then q else nil)
	if q < 1 and kd.Group == "Runners" then
		sled:SetAttribute("SpeedMul", ((sled:GetAttribute("SpeedMul") :: number?) or 1) * Config.Damage.RunnerSlow)
		notify(p, "This runner is bent: the sled is slower with it", "warn")
	end
	if carried[p] == m then carried[p] = nil end
	loose[m] = nil
	m:Destroy()
	partSound("install", slot.Position, kd.Group == "Runners")
	-- группа собрана: её детали убираем, возвращаем меш скина и украшение
	local done, left, total = true, 0, 0
	for k, it in K.Items do
		total += 1
		if not sled:GetAttribute("KitIn_" .. k) then
			left += 1
			if it.Group == kd.Group then done = false end
		end
	end
	if done then
		-- собранные сиденья так и остаются на санях (они детальнее меша скина); полозья и сиденья-украшения заменяет меш
		local keep = kd.Group == "Seats" and sled:GetAttribute("Decor_Seats") == nil
		local folder = sled:FindFirstChild("KitBuilt")
		if folder and not keep then for _, c in folder:GetChildren() do if c:GetAttribute("Group") == kd.Group then c:Destroy() end end end
		if kd.Group == "Seats" then sled:SetAttribute("KitSeatLook", keep) end
		SledLook.setKit(sled, kd.Group, true)
		SledLook.bendAll(sled)
	end
	if left == 0 then
		sled:SetAttribute("Built", true)
		notifyAll(("%s put on the %s. The sled is ready! Driver: jump onto the front seat, then W"):format(p.DisplayName, kd.Title), "built")
		partSound("ready", base.Position)
	else
		notifyAll(("%s put on the %s (%d/%d)"):format(p.DisplayName, kd.Title, total - left, total), "built")
	end
end

local function installPart(p: Player, m: Model)
	local kind = m:GetAttribute("KitPart") :: string?
	if kind then installKit(p, m, kind) return end
	local id = m:GetAttribute("PartId") :: string?
	if not id then return end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local root = rootOf(p)
	local primary = primaryOf(m)
	if not sled or not base or not root or not primary then return end
	if (primary.Position - base.Position).Magnitude > L.InstallRange + 4 then
		notify(p, "Bring it closer to the sled", "warn")
		return
	end
	-- место занято: старую деталь сначала снимают, детали друг на друга не ставятся (покраска меняется сразу)
	local slot = partDef(id).Slot
	local busy = slot ~= "Paint" and slotBusy(sled, slot, id)
	if busy then
		notify(p, ("Take off the %s first"):format(busy), "warn")
		return
	end
	local ok, reason = (if partDef(id).Slot == "Runners" then mountSki else mountPart)(p, id, { Wear = m:GetAttribute("Wear") :: number?, Fuel = m:GetAttribute("Fuel") :: number?, Q = m:GetAttribute("Q") :: number? })
	if not ok then
		notify(p, reason, "warn")
		return
	end
	if carried[p] == m then
		carried[p] = nil
	end
	loose[m] = nil
	m:Destroy()
end

-- бросок (ЛКМ коротким нажатием): деталь летит по физике и, когда уляжется, ложится на снег как обычно
-- true — провалилась (под снег, под карту): тогда кладём к бросившему
local function throwFlight(m: Model, vel: Vector3, root: BasePart?): boolean
	local primary = primaryOf(m)
	if not primary then return false end
	for _, d in allParts(m) do
		for _, n in {"KitGrab", "KitHold", "KitDamp"} do local x = d:FindFirstChild(n); if x then x:Destroy() end end
		-- брошенная сразу после взятия ещё не твёрдая (Lifting): без этого пролетела бы сквозь снег под карту
		if d.CollisionGroup == "Lifting" then d.CollisionGroup = "Carried" end
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("CarryLong", nil)
	-- в полёте деталь остаётся у бросившего: перенос в мир отдал бы физику серверу и сбросил скорость броска
	m:SetAttribute("Flying", true)
	-- физикой в полёте по-прежнему владеет бросивший: скорость он задал у себя (Interact), так полёт плавный.
	-- Ушёл из игры — летит у сервера с той же скоростью
	if not root then
		pcall(function() primary:SetNetworkOwner(nil) end)
		primary.AssemblyLinearVelocity = vel
	end
	local t0, still, y0, fell = os.clock(), 0, primary.Position.Y, false
	while m.Parent and os.clock() - t0 < 5 and not m:GetAttribute("Carrier") do
		local dt = task.wait(0.1)
		if primary.Position.Y < y0 - 30 then fell = true break end
		if primary.AssemblyLinearVelocity.Magnitude < 1.5 then still += dt else still = 0 end
		if still > 0.4 and os.clock() - t0 > 0.4 then break end
	end
	m:SetAttribute("Flying", nil)
	return fell
end

dropCarried = function(p: Player, throwVel: Vector3?)
	local m = carried[p]
	carried[p] = nil
	if m then helperOf[m] = nil end
	if not m or not m.Parent then return end
	local root = rootOf(p)
	if throwVel then
		local fell = throwFlight(m, throwVel, root)
		if not m.Parent or m:GetAttribute("Carrier") then return end
		if not fell then root = nil end -- лежит там, куда долетела; провалилась — к бросившему
	end
	-- кладём там, где деталь сейчас висит, а не под ногами; ушла далеко или провалилась под снег — к ногам
	local pos = m:GetBoundingBox().Position
	if root and ((pos - root.Position).Magnitude > 16 or pos.Y < root.Position.Y - 12) then pos = root.Position end
	for _, d in allParts(m) do
		local w = d:FindFirstChild("CarryWeld"); if w then w:Destroy() end
		for _, n in {"KitGrab", "KitHold", "KitDamp"} do local x = d:FindFirstChild(n); if x then x:Destroy() end end
		d.CollisionGroup = "Default"; d.CustomPhysicalProperties = nil
		d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("CarryLong", nil)
	local ip, prim = installPrompts[m], primaryOf(m)
	if ip and prim then ip.Parent = prim end
	m.Parent = workspace.Track
	local face = if root then root.CFrame.LookVector else (primaryOf(m) :: BasePart).CFrame.LookVector
	local yaw = math.atan2(-face.X, -face.Z)
	placeOnGround(m, pos, yaw)
	setPrompts(m, true, false)
end

local function takePart(p: Player, m: Model)
	local char = p.Character
	local root = rootOf(p)
	local primary = primaryOf(m)
	if not char or not root or not primary then return end
	if char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then return end
	if m:GetAttribute("Carrier") then return end
	if m:GetAttribute("Flying") then return end
	do -- до ближней точки детали, а не до её середины: длинную берут и с края
		local bcf, bsz = m:GetBoundingBox()
		local lp = bcf:PointToObjectSpace(root.Position)
		local near = bcf * Vector3.new(math.clamp(lp.X, -bsz.X / 2, bsz.X / 2), math.clamp(lp.Y, -bsz.Y / 2, bsz.Y / 2), math.clamp(lp.Z, -bsz.Z / 2, bsz.Z / 2))
		if (near - root.Position).Magnitude > L.TakeRange + 4 then return end
	end
	if carried[p] then dropCarried(p) end
	m:SetAttribute("Carrier", p.UserId)
	m:SetAttribute("Seen", true)
	carried[p] = m
	partSound("take", primary.Position, not kitDef(m) or kitDef(m).Group == "Runners")
	setPrompts(m, false, false)
	local ip, sled = installPrompts[m], RunState.sled()
	if ip and sled and sled.PrimaryPart then
		-- деталь набора ставят у её места на санях, а не где угодно рядом
		local kind = m:GetAttribute("KitPart") :: string?
		local sc = m:GetAttribute("SlotCF") :: CFrame?
		if kind and sc then
			local base = sled.PrimaryPart :: BasePart
			local att = base:FindFirstChild("KitSlot_" .. kind) :: Attachment?
			if not att then
				local a = Instance.new("Attachment"); a.Name = "KitSlot_" .. kind; a.Parent = base
				att = a
			end
			(att :: Attachment).CFrame = sc
			ip.MaxActivationDistance = K.SlotRange
			ip.Parent = att
		else
			ip.Parent = sled.PrimaryPart
		end
	end
	-- несут по физике, как в жизни: деталь висит на точке хвата у руки, остальное качается и волочится по снегу.
	-- Хват — ближний к игроку край длинной детали или верх короткой. Деталь твёрдая для всего мира (группа Carried:
	-- деревья, камни, постройки, сани), но не для людей. Точку у руки двигает клиент несущего (PartsCarry), он владеет физикой
	local parts = allParts(m)
	local bb, size = m:GetBoundingBox()
	local lp = bb:PointToObjectSpace(root.Position)
	local long = math.max(size.X, size.Z) > 6
	local grabLocal = Vector3.new(0, size.Y / 2 - 0.25, 0)
	-- нажал ЛКМ на деталь — берут ровно за это место
	local at = grabAt[p]
	grabAt[p] = nil
	local clicked = at and at.m == m and os.clock() - at.t < 2 and bb:PointToObjectSpace(at.pos) or nil
	if clicked and math.abs(clicked.X) <= size.X / 2 + 0.6 and math.abs(clicked.Y) <= size.Y / 2 + 0.6 and math.abs(clicked.Z) <= size.Z / 2 + 0.6 then
		grabLocal = clicked
		if long then m:SetAttribute("CarryLong", true) end
	elseif long then
		local ax = if size.X > size.Z then Vector3.xAxis else Vector3.zAxis
		local half = math.max(size.X, size.Z) / 2 - 0.6
		grabLocal += ax * math.clamp(lp:Dot(ax), -half, half)
		-- за край у самого полоза, а не за верх загнутого носка: так задний конец ложится на снег
		grabLocal = Vector3.new(grabLocal.X, -size.Y / 2 + math.min(0.6, size.Y / 2), grabLocal.Z)
		m:SetAttribute("CarryLong", true)
	end
	-- пока летит к руке (полсекунды) — ни с чем не сталкивается (группа Lifting из PropService):
	-- деталь, лежавшая в санях, иначе выстрелит наружу и упрётся в сани. Потом — Carried
	-- только если деталь лежит в санях или вплотную к ним: лежащая на снегу сразу твёрдая, иначе провалится сквозь снег
	local lifting = PhysicsService:IsCollisionGroupRegistered("Lifting") and (function(): boolean
		local s = RunState.sled()
		if not s then return false end
		local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = {s}
		return #workspace:GetPartBoundsInBox(bb, size, op) > 0
	end)()
	for _, d in parts do
		d.Anchored = false; d.CanCollide = true; d.CollisionGroup = if lifting then "Lifting" else "Carried"
		d.CanTouch = false; d.CanQuery = false; d.Massless = false
		if d ~= primary then
			local w = Instance.new("WeldConstraint"); w.Name = "CarryWeld"; w.Part0 = primary; w.Part1 = d; w.Parent = d
		end
	end
	task.delay(0.5, function()
		if carried[p] ~= m or not m.Parent then return end
		for _, d in parts do if d.Parent and d.CollisionGroup == "Lifting" then d.CollisionGroup = "Carried" end end
	end)
	-- у каждой детали свой вес (PartsLoot.Kg): лёгкая идёт за рукой сразу, тяжёлая отстаёт и качается.
	-- Сила руки ограничена (Heft), поэтому деталью нельзя приподнять сани или себя
	local kg = kgOf(m)
	Heft.apply(parts, kg)
	m:SetAttribute("Kg", kg)
	local att = Instance.new("Attachment"); att.Name = "KitGrab"; att.Parent = primary
	att.WorldPosition = bb * grabLocal
	local mass = primary.AssemblyMass
	local ap = Instance.new("AlignPosition"); ap.Name = "KitHold"; ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att; ap.ApplyAtCenterOfMass = false; ap.Responsiveness = Heft.resp(kg); ap.MaxVelocity = Heft.MAX_SPEED
	ap.MaxForce = Heft.force(kg); ap.Position = root.Position + root.CFrame.LookVector * 3; ap.Parent = primary
	-- лёгкое трение в воздухе: качается, но не крутится юлой
	local av = Instance.new("AngularVelocity"); av.Name = "KitDamp"; av.Attachment0 = att; av.RelativeTo = Enum.ActuatorRelativeTo.World
	av.AngularVelocity = Vector3.zero; av.MaxTorque = mass * 25; av.Parent = primary
	m.Parent = char
	pcall(function() primary:SetNetworkOwner(p) end)
	local def = partDef((m:GetAttribute("PartId") :: string?) or "") or {}
	notify(p, ("%s: carry it to the sled, then hold LMB. Click LMB to throw"):format(titleOf(m)), "info")
	if def.Text then notify(p, def.Icon .. " " .. def.Text, "info") end
end

-- лежащая деталь: подсказки «взять», «поставить», «помочь нести»
local function armLoose(m: Model)
	local title = titleOf(m)
	local primary = primaryOf(m)
	if primary then
		local take = Instance.new("ProximityPrompt")
		take.Name = "TakePrompt"; take.ActionText = "Take"; take.ObjectText = title
		take.HoldDuration = 0; take.MaxActivationDistance = L.TakeRange; take.RequiresLineOfSight = false
		-- берут и ставят левой кнопкой мыши (Interact: ЛКМ жмёт подсказки с атрибутом Mouse), клавиша не нужна
		take.KeyboardKeyCode = Enum.KeyCode.Unknown; take:SetAttribute("Mouse", true)
		take.Parent = primary
		take.Triggered:Connect(function(p: Player) takePart(p, m) end)
		-- длинная деталь (полоз, лыжи): ещё по подсказке у каждого конца, иначе с края её не видно
		local bcf, bsz = m:GetBoundingBox()
		if math.max(bsz.X, bsz.Z) > 6 then
			local ax = if bsz.X > bsz.Z then Vector3.xAxis else Vector3.zAxis
			local half = math.max(bsz.X, bsz.Z) / 2
			for i, sgn in {-1, 1} do
				local a = Instance.new("Attachment"); a.Name = "TakeEnd" .. i
				a.Parent = primary
				a.WorldPosition = bcf * (ax * sgn * (half - 1.5))
				local e = take:Clone()
				e.Parent = a
				e.Triggered:Connect(function(p: Player) takePart(p, m) end)
			end
		end

		local install = Instance.new("ProximityPrompt")
		install.Name = "InstallPrompt"; install.ActionText = "Install"; install.ObjectText = title
		install.HoldDuration = L.InstallTime; install.MaxActivationDistance = L.InstallRange; install.RequiresLineOfSight = false
		install.Enabled = false
		install.KeyboardKeyCode = Enum.KeyCode.Unknown; install:SetAttribute("Mouse", true) -- удержание ЛКМ
		install.Parent = primary
		installPrompts[m] = install
		install.Triggered:Connect(function(p: Player) installPart(p, m) end)

		if isHeavy(m) then
			local help = Instance.new("ProximityPrompt")
			help.Name = "HelpPrompt"; help.ActionText = "Help carry"; help.ObjectText = title
			help.HoldDuration = 0; help.MaxActivationDistance = L.HelpRange; help.RequiresLineOfSight = false
			help.Enabled = false
			help.Parent = primary
			helpPrompts[m] = help
			help.Triggered:Connect(function(h: Player) helpCarry(h, m) end)
		end
	end
	CollectionService:AddTag(m, "SledPartLoose")
	loose[m] = true
	m.Destroying:Connect(function()
		loose[m] = nil
		helpPrompts[m] = nil; helperOf[m] = nil
		local ip = installPrompts[m]
		installPrompts[m] = nil
		if ip then ip:Destroy() end
		for p, cm in carried do if cm == m then carried[p] = nil end end
	end)
end

spawnLoose = function(id: string, pos: Vector3, parent: Instance, yaw: number, bent: boolean?): Model?
	local def = partDef(id)
	if not def then return nil end
	-- побитая запчасть лежит на снегу погнутой моделью; полозья — по одной лыже
	local name = if def.Slot == "Runners" and store:FindFirstChild(def.Model .. "One") then def.Model .. "One" else def.Model
	local source = (bent and store:FindFirstChild(name .. "Bent")) or store:FindFirstChild(name)
	if not source or not source:IsA("Model") then return nil end
	local m = source:Clone()
	m.Name = "Loose_" .. id
	m:SetAttribute("PartId", id)
	local parts = allParts(m)
	if #parts == 0 then m:Destroy(); return nil end
	m.PrimaryPart = parts[1]
	for _, d in parts do
		d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	placeOnGround(m, pos, yaw)
	m.Parent = parent
	armLoose(m)
	return m
end

-- деталь набора: меши HandRunner, HandSeatBack и HandSeat из blender/sled_models.py стоят в осях Base,
-- цвет и материал — скина этих саней (или украшения той же роли). Меш скина один на обе лыжи
-- и на все сиденья, поэтому по одной детали его не нести.
local KIT_TINT = { ClassicTrim = "Trim", LightWood = "Wood" }

local function lookOf(sled: Model, role: string, decor: string?): (Color3, Enum.Material)
	local dm = decor and sled:FindFirstChild("Decor_" .. decor)
	if dm then
		-- у украшения берём деталь той же роли, а если её нет — самую крупную
		local best: BasePart?, size = nil, 0
		for _, d in dm:GetDescendants() do
			if not d:IsA("BasePart") or ((d:GetAttribute("T0") :: number?) or d.Transparency) >= 1 then continue end
			if string.match(d.Name, "^%u%l+(%u%l+)$") == role then return d.Color, d.Material end
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > size then best, size = d, v end
		end
		if best then return best.Color, best.Material end
	end
	local look = sled:FindFirstChild("Look")
	if look then
		for _, d in look:GetChildren() do
			if d:IsA("BasePart") and string.match(d.Name, "^%u%l+(%u%l+)$") == role then return d.Color, d.Material end
		end
	end
	return Color3.fromRGB(90, 90, 100), Enum.Material.Metal
end

local function buildKit(sled: Model, base: BasePart, kind: string): Model
	local kd = K.Items[kind]
	local gr = K.Groups[kd.Group]
	local m = Instance.new("Model"); m.Name = "Kit_" .. kind
	m:SetAttribute("KitPart", kind)
	local src = store:FindFirstChild(if kd.Shape == "Runner" then "HandRunner" elseif kd.Back then "HandSeatBack" else "HandSeat")
	local at = base.CFrame * CFrame.new(kd.X or 0, 0, kd.Z or 0)
	local col, mat = lookOf(sled, gr.Role, gr.Decor)
	local tc, tm = lookOf(sled, "Trim", nil)
	for _, d in (src :: Instance):GetChildren() do
		if not d:IsA("BasePart") then continue end
		local c = d:Clone()
		local tint = KIT_TINT[c.Name] or kd.Group
		c:SetAttribute("KitTint", tint)
		if tint == "Trim" then c.Color = tc; c.Material = tm
		elseif tint == kd.Group then c.Color = col; c.Material = mat; m.PrimaryPart = c end
		c.CFrame = at * d.CFrame
		c.Parent = m
	end
	m:SetAttribute("SlotCF", base.CFrame:ToObjectSpace((m.PrimaryPart :: BasePart).CFrame))
	return m
end

-- цвет деталей набора под текущий скин и украшения: скин игрока приходит уже после раскладки
local function paintKit(sled: Model)
	local tc, tm = lookOf(sled, "Trim", nil)
	local function paint(root: Instance)
		for _, d in root:GetDescendants() do
			local t = d:IsA("BasePart") and d:GetAttribute("KitTint") :: string?
			if t == "Trim" then
				(d :: BasePart).Color = tc; (d :: BasePart).Material = tm
			elseif t and K.Groups[t] then
				local col, mat = lookOf(sled, K.Groups[t].Role, K.Groups[t].Decor);
				(d :: BasePart).Color = col; (d :: BasePart).Material = mat
			end
		end
	end
	for _, m in workspace.Track:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("KitPart") then paint(m) end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then for _, m in p.Character:GetChildren() do if m:IsA("Model") and m:GetAttribute("KitPart") then paint(m) end end end
	end
	local folder = sled:FindFirstChild("KitBuilt")
	if folder then paint(folder) end
end
local painted: {[Model]: boolean} = setmetatable({}, { __mode = "k" }) :: any
local function watchLook(sled: Model)
	if painted[sled] then return end
	painted[sled] = true
	local queued = false
	sled.ChildAdded:Connect(function(c)
		if queued or (c.Name ~= "Look" and string.sub(c.Name, 1, 6) ~= "Decor_") then return end
		queued = true
		task.delay(0.3, function() queued = false; if sled.Parent then paintKit(sled) end end)
	end)
end

-- свободное ровное место вокруг старта: не под крышей, не в дереве, не на обрыве
local function scatterSpot(base: BasePart): Vector3?
	local sc = K.Scatter
	if not sc then return nil end
	local rp = RaycastParams.new()
	local skip: {Instance} = { base.Parent :: Instance }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	rp.FilterDescendantsInstances = skip
	local area = workspace.Track:FindFirstChild("StartArea")
	local op = OverlapParams.new(); op.FilterDescendantsInstances = skip
	for _ = 1, 20 do
		local a, r = math.random() * 6.28, sc.Min + math.random() * (sc.Max - sc.Min)
		local at = base.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local hit = workspace:Raycast(at + Vector3.yAxis * 80, Vector3.yAxis * -200, rp)
		if hit and hit.Normal.Y > 0.85 and math.abs(hit.Position.Y - base.Position.Y) < sc.Drop
			and (hit.Instance == workspace.Terrain or (area and hit.Instance:IsDescendantOf(area))) then
			local busy = false
			for _, d in workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.yAxis * 3), Vector3.new(9, 4, 9), op) do
				if d ~= workspace.Terrain and d ~= hit.Instance then busy = true break end
			end
			if not busy then return hit.Position end
		end
	end
	return nil
end

-- места для деталей вокруг старта расставляет StartCamp: в ангаре, палатке, радиорубке, у склада топлива, за деревьями.
-- Long — сюда ляжет полоз, Inside — под крышей (пол известен, землю не ищем)
local usedSpots: {[BasePart]: boolean} = {}
local function kitSpot(kind: string): BasePart?
	local long = K.Items[kind].Shape == "Runner"
	local list = {}
	for _, s in CollectionService:GetTagged("KitSpot") do
		if s:IsA("BasePart") and s:IsDescendantOf(workspace) and not usedSpots[s] and (s:GetAttribute("Long") == true) == long then table.insert(list, s) end
	end
	if #list == 0 then return nil end
	local s = list[math.random(1, #list)]
	usedSpots[s] = true
	return s
end

-- at — куда положить (деталь сорвало в пути); без него — где-то вокруг старта
local function spawnKit(sled: Model, kind: string, at: Vector3?): Model?
	local base = sled.PrimaryPart
	if not base then return nil end
	local m = buildKit(sled, base, kind)
	for _, d in allParts(m) do
		d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	m.Parent = workspace.Track
	if at then
		placeOnGround(m, at, math.random() * 6.28)
		armLoose(m)
		return m
	end
	local place = kitSpot(kind)
	if place then
		local _, yaw = place.CFrame:ToOrientation()
		if place:GetAttribute("Inside") then
			local _, size = m:GetBoundingBox()
			centerAt(m, CFrame.new(place.Position + Vector3.yAxis * (size.Y / 2 + 0.05)) * CFrame.Angles(0, yaw, 0))
		else
			placeOnGround(m, place.Position, yaw)
		end
		armLoose(m)
		return m
	end
	-- мест не хватило: где-нибудь на ровном вокруг старта
	local spot = scatterSpot(base)
	if spot then
		placeOnGround(m, spot, math.random() * 6.28)
		armLoose(m)
		return m
	end
	-- места не нашлось: кладём рядком у саней. Земля только площадка старта и рельеф
	local pos = base.CFrame * K.Items[kind].Lay
	local yaw = math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain, workspace.Track:FindFirstChild("StartArea") or workspace.Terrain }
	local hit = workspace:Raycast(pos + Vector3.yAxis * 20, Vector3.yAxis * -80, rp)
	local _, size = m:GetBoundingBox()
	centerAt(m, CFrame.new(pos.X, (if hit then hit.Position.Y else pos.Y) + size.Y / 2 + 0.15, pos.Z) * CFrame.Angles(0, yaw, 0))
	armLoose(m)
	return m
end

-- новый забег: голый кузов, детали лежат по бокам
local function startKit()
	if not K.Enabled then return end
	local sled: Model?
	for _ = 1, 40 do
		sled = RunState.sled()
		if sled and sled.PrimaryPart and sled:FindFirstChild("Look") and RunState.get("State") == "Waiting" then break end
		task.wait(0.25)
	end
	if not sled or not sled.PrimaryPart or RunState.get("State") ~= "Waiting" then return end
	sled:SetAttribute("Built", false)
	for group in K.Groups do SledLook.setKit(sled, group, false) end
	-- снег вокруг старта строится вместе с первым участком: раньше него детали легли бы под снег
	for _ = 1, 160 do
		if RunState.sections[RunState.get("Stage") :: number] or not sled.Parent then break end
		task.wait(0.25)
	end
	if not sled.Parent or RunState.get("State") ~= "Waiting" then return end
	table.clear(usedSpots)
	-- старт и RunReset оба зовут сюда: прежний набор убираем, чтобы детали не лежали дважды
	for _, m in workspace.Track:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("KitPart") then m:Destroy() end
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c then for _, m in c:GetChildren() do if m:IsA("Model") and m:GetAttribute("KitPart") then m:Destroy() end end end
	end
	local folder = sled:FindFirstChild("KitBuilt")
	if folder then folder:Destroy() end
	sled:SetAttribute("KitSeatLook", nil)
	for kind in K.Items do
		sled:SetAttribute("KitIn_" .. kind, nil)
		sled:SetAttribute("KitHP_" .. kind, nil); sled:SetAttribute("KitQ_" .. kind, nil); sled:SetAttribute("Knock_" .. kind, nil)
	end
	poseSled(sled)
	watchPose(sled)
	for kind in K.Items do spawnKit(sled, kind) end
	watchLook(sled)
	paintKit(sled)
end

-- какую деталь положить: ту, которой нет на санях и которых рядом лежит меньше; nil — всё уже стоит
-- prefer: сначала эта (мотор у заправки), если её ещё нет
local function pickPart(prefer: string?): string?
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local count: {[string]: number} = {}
	for m in loose do
		local prim = primaryOf(m)
		local id = m:GetAttribute("PartId") :: string?
		if id and prim and (not base or (prim.Position - base.Position).Magnitude < 4000) then
			count[id] = (count[id] or 0) + 1
		end
	end
	-- на санях одна лыжа: первой ищем ей пару
	local half = sled and sled:GetAttribute("Half_Id") :: string?
	if half and not count[half] then return half end
	if prefer and not count[prefer] and not (sled and sled:GetAttribute("Slot_" .. partDef(prefer).Slot) == prefer) then return prefer end
	local best: {string}, bestN = {}, math.huge
	for _, id in L.LaunchSet do
		if sled and sled:GetAttribute("Slot_" .. partDef(id).Slot) == id then continue end
		local n = count[id] or 0
		if n < bestN then best, bestN = {id}, n elseif n == bestN then table.insert(best, id) end
	end
	return if #best > 0 then best[math.random(1, #best)] else nil
end

-- деталь у заправки, самолёта, избы: метку PartSpawn ставит PlaceGen
local function onPartSpawn(g: Instance)
	if not g:IsA("BasePart") or g:GetAttribute("Used") or not g:IsDescendantOf(workspace) then return end
	g:SetAttribute("Used", true)
	-- Exact: ровно эта деталь (большие места), Prefer: сначала эта, если её ещё нет
	local id = (g:GetAttribute("Exact") :: string?) or pickPart(g:GetAttribute("Prefer") :: string?)
	local look = g.CFrame.LookVector
	if id then spawnLoose(id, g.Position, (g.Parent :: Instance).Parent :: Instance, math.atan2(-look.X, -look.Z)) end
	g:Destroy()
end
CollectionService:GetInstanceAddedSignal("PartSpawn"):Connect(onPartSpawn)
for _, g in CollectionService:GetTagged("PartSpawn") do task.spawn(onPartSpawn, g) end

local function spawnForSection(sec: any)
	if not L.Enabled or not sec or not sec.spine or #sec.spine < 2 then return end
	if RunState.section ~= sec then return end
	local stage = (RunState.get("Stage") :: number?) or 1
	local parent = workspace.Track:FindFirstChild("Section_" .. tostring(stage)) or workspace.Track
	local half = if sec.biome and sec.biome.width then sec.biome.width / 2 else 30
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	for k = 1, L.SpawnPerSection do
		local id = pickPart()
		if not id then return end
		local idx = math.clamp(math.floor(#sec.spine * (0.3 + 0.2 * (k - 1))), 1, #sec.spine - 1)
		local a, b = sec.spine[idx], sec.spine[idx + 1]
		local dir = Vector3.new(b.pos.X - a.pos.X, 0, b.pos.Z - a.pos.Z)
		if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, -1) else dir = dir.Unit end
		local perp = Vector3.new(-dir.Z, 0, dir.X)
		local side = if (stage + k) % 2 == 0 then 1 else -1
		-- не на обочине, а в лесу за первыми деревьями, где не круто
		for try = 1, 10 do
			local at = a.pos + perp * (if try > 5 then -side else side) * (half + L.SideOffset[1] + math.random() * (L.SideOffset[2] - L.SideOffset[1]))
			local hit = workspace:Raycast(at + Vector3.yAxis * 90, Vector3.yAxis * -200, rp)
			if hit and hit.Normal.Y > 0.8 and math.abs(hit.Position.Y - a.pos.Y) < 35 then
				spawnLoose(id, hit.Position, parent, math.random() * 6.28)
				break
			end
		end
	end
end

-- снять деталь набора с саней; возвращает её прочность и качество
local function detachKit(sled: Model, base: BasePart, name: string): (number, number)
	local kd = K.Items[name]
	local q = (sled:GetAttribute("KitQ_" .. name) :: number?) or 1
	local hp = (sled:GetAttribute("KitHP_" .. name) :: number?) or 100
	if q < 1 and kd.Group == "Runners" then
		sled:SetAttribute("SpeedMul", ((sled:GetAttribute("SpeedMul") :: number?) or 1) / Config.Damage.RunnerSlow)
	end
	local whole = sled:GetAttribute("Kit_" .. kd.Group) ~= false
	sled:SetAttribute("KitIn_" .. name, nil)
	sled:SetAttribute("KitHP_" .. name, nil); sled:SetAttribute("KitQ_" .. name, nil); sled:SetAttribute("Knock_" .. name, nil)
	sled:SetAttribute("Built", false)
	-- группа больше не целая: меш скина прячем, оставшиеся детали показываем по одной
	local folder = sled:FindFirstChild("KitBuilt")
	if folder then for _, c in folder:GetChildren() do if c:GetAttribute("Kind") == name then c:Destroy() end end end
	if whole then
		for k, it in K.Items do
			local shown = false
			if folder then for _, c in folder:GetChildren() do if c:GetAttribute("Kind") == k then shown = true break end end end
			if it.Group == kd.Group and k ~= name and sled:GetAttribute("KitIn_" .. k) and not shown then
				local tmp = buildKit(sled, base, k)
				showBuilt(sled, base, tmp, kd.Group)
				tmp:Destroy()
			end
		end
		SledLook.setKit(sled, kd.Group, false)
	end
	poseSled(sled)
	return hp, q
end

local function seatedAny(sled: Model): boolean
	for _, s in sled:GetDescendants() do
		if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then return true end
	end
	return false
end

-- держать E у детали на стоящих санях: она снимается и остаётся в руках
local function takeOff(p: Player, pr: ProximityPrompt)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local root = standing(p)
	local what, name = pr:GetAttribute("What"), pr:GetAttribute("Part") :: string
	if not sled or not base or not root or carried[p] or not pr:IsDescendantOf(sled) then return end
	if (root.Position - (pr.Parent :: Attachment).WorldPosition).Magnitude > L.OffRange + 5 then return end
	if base.AssemblyLinearVelocity.Magnitude > 4 then notify(p, "Stop the sled first", "warn") return end
	if seatedAny(sled) then notify(p, "Everyone has to get off the sled first", "warn") return end
	local pos = root.Position
	local m: Model? = nil
	if what == "Kit" then
		if not sled:GetAttribute("KitIn_" .. name) then return end
		local hp, q = detachKit(sled, base, name)
		m = spawnKit(sled, name, pos)
		keepState(m, { Wear = hp, Q = q })
	elseif what == "Half" then
		local id, h = sled:GetAttribute("Half_Id") :: string?, halfState(sled)
		if not id then return end
		SledLook.setHalf(sled, nil)
		m = spawnLoose(id, pos, workspace.Track, 0, SledLook.looksBent(h.Wear, h.Q))
		keepState(m, h)
	else
		local id, s = SledLook.remove(sled, name)
		if not id or not s then return end
		m = spawnLoose(id, pos, workspace.Track, 0, SledLook.looksBent(s.Wear, s.Q))
		keepState(m, s)
		if name == "Runners" then SledLook.setHalf(sled, id, s) end -- сняли одну лыжу, вторая осталась
	end
	partSound("off", base.Position, true)
	SledLook.bendAll(sled)
	if m then takePart(p, m) end
end

-- подсказки «снять» у каждой стоящей детали. Кому их показывать, решает клиент (Interact)
local function syncOff(sled: Model, base: BasePart)
	local want: {[string]: {any}} = {}
	local over = sled:GetAttribute("Slot_Runners") ~= nil or sled:GetAttribute("Half_Id") ~= nil
	for kind, it in K.Items do
		if sled:GetAttribute("KitIn_" .. kind) and not (over and it.Group == "Runners") then
			want["Off_" .. kind] = {"Kit", kind, Vector3.new((it.X or 0) * 1.2, if it.X then 0 else 1.2, it.Z or 0), it.Title}
		end
	end
	for slot, id in SledLook.installed(sled) do
		local m = sled:FindFirstChild("Part_" .. slot)
		if slot == "Hitch" or not m or not m:IsA("Model") then continue end -- прицеп отцепляют отдельно
		local at = base.CFrame:PointToObjectSpace(m:GetBoundingBox().Position)
		want["Off_Slot" .. slot] = {"Slot", slot, if slot == "Runners" then Vector3.new(3.2, 0, 0) else at, partDef(id).Title}
	end
	local half = sled:GetAttribute("Half_Id") :: string?
	if half then want.Off_Half = {"Half", "Runners", Vector3.new(3.2, 0, 0), partDef(half).Title} end
	for _, a in base:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 4) == "Off_" then
			local w = want[a.Name]
			local pr = a:FindFirstChildOfClass("ProximityPrompt")
			if w and pr and pr.ObjectText == w[4] then want[a.Name] = nil else a:Destroy() end
		end
	end
	for name, w in want do
		local a = Instance.new("Attachment"); a.Name = name; a.Position = w[3]
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "TakeOffPrompt"; pr.ActionText = "Remove"; pr.ObjectText = w[4]
		pr.HoldDuration = L.OffTime; pr.MaxActivationDistance = L.OffRange; pr.RequiresLineOfSight = false
		pr:SetAttribute("What", w[1]); pr:SetAttribute("Part", w[2])
		pr.Parent = a
		a.Parent = base
		CollectionService:AddTag(pr, "TakeOffPrompt")
		pr.Triggered:Connect(function(p: Player) takeOff(p, pr) end)
	end
end

-- деталь сорвало (SledLook.damage / wear): снимаем с саней и кладём рядом. Чинить её нельзя:
-- сломанную (broken) можно поставить обратно, но она слабее и её прибавки меньше
local D = Config.Damage
SledLook.Knocked.Event:Connect(function(sled: Model, what: string, name: string, broken: boolean)
	local base = sled.PrimaryPart
	if not base or sled ~= RunState.sled() then return end
	local side = base.CFrame.RightVector * (if math.random() < 0.5 then 8 else -8)
	local pos = base.Position + side - base.CFrame.LookVector * (2 + math.random() * 6)
	if what == "Slot" then
		local id, state = SledLook.remove(sled, name)
		if not id or not state then return end
		if broken then
			state.Q = math.max(D.MinQ, (state.Q or 1) * D.BrokenQ)
			state.Wear = D.BrokenWear
		end
		keepState(spawnLoose(id, pos, workspace.Track, math.random() * 6.28, SledLook.looksBent(state.Wear, state.Q)), state)
		if name == "Runners" then SledLook.setHalf(sled, id, { Wear = math.max(state.Wear or 100, 40), Q = state.Q }) end -- отлетела одна лыжа
		partSound(if broken then "break" else "off", pos, true)
		local def = partDef(id)
		if def then
			notifyAll(if broken then ("💥 %s broke and fell off! Find a new one, or put this one back: it is weaker now"):format(def.Title)
				else ("💥 %s flew off! Pick it up and put it back"):format(def.Title), "warn")
		end
		return
	end
	local kd = K.Items[name]
	if not kd or not sled:GetAttribute("KitIn_" .. name) then sled:SetAttribute("Knock_" .. name, nil) return end
	local hp, q = detachKit(sled, base, name)
	if kd.Group == "Seats" then
		-- без сиденья не усидеть
		local s = sled:FindFirstChild(if name == "Seat1" then "DriverSeat" else name)
		if s and (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then s.Occupant.Sit = false end
	end
	if broken then
		q = math.max(D.MinQ, q * D.BrokenQ)
		hp = D.BrokenWear
	end
	local m = spawnKit(sled, name, pos)
	if m then keepState(m, { Wear = hp, Q = q }) end
	partSound(if broken then "break" else "off", pos, kd.Group == "Runners")
	notifyAll(if kd.Group == "Runners" then ("💥 The %s came off! The sled drags to one side without it: put it back (hold LMB)"):format(string.lower(kd.Title))
		else ("💥 The %s came off! Put it back (hold LMB) to sit again"):format(string.lower(kd.Title)), "warn")
end)

-- для проверок из Studio: workspace:SetAttribute("DebugSled", "build") ставит все детали набора,
-- "hit 30" бьёт сани на 30 (деталь гнётся или отлетает), "take Skis" даёт деталь в руки
if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("DebugSled"):Connect(function()
		local cmd = workspace:GetAttribute("DebugSled")
		if type(cmd) ~= "string" then return end
		workspace:SetAttribute("DebugSled", nil)
		local sled = RunState.sled()
		local p = Players:GetPlayers()[1]
		if not sled or not p then return end
		if cmd == "build" then
			for _, m in workspace.Track:GetChildren() do
				local kind = m:IsA("Model") and m:GetAttribute("KitPart") :: string?
				if kind then installKit(p, m :: Model, kind, true) end
			end
		else
			local id = string.match(cmd, "^take (%w+)$")
			local root = rootOf(p)
			if id and root and not carried[p] then takePart(p, spawnLoose(id, root.Position, workspace.Track, 0)) end
			local n = tonumber(string.match(cmd, "^hit (%d+)$"))
			if n then SledLook.damage(sled, n, nil) end
		end
	end)
end

RunState.RunReset.Event:Connect(function()
	local carriedList = {}
	for p, m in carried do table.insert(carriedList, m); carried[p] = nil end
	for _, m in carriedList do if m.Parent then m:Destroy() end end
	local looseList = {}
	for m in loose do table.insert(looseList, m) end
	for _, m in looseList do if m.Parent then m:Destroy() end end
	table.clear(carried)
	table.clear(loose)
	lastSection = nil
	task.defer(startKit)
end)
task.defer(startKit) -- первый забег уже ждёт на старте

Players.PlayerRemoving:Connect(function(p)
	dropCarried(p)
end)
DropPart.OnServerEvent:Connect(function(p: Player, vel: any)
	if not carried[p] then return end
	local v = if typeof(vel) == "Vector3" and vel.Magnitude == vel.Magnitude then vel else Vector3.zero
	if v.Magnitude > 60 then v = v.Unit * 60 end
	task.spawn(dropCarried, p, v)
end)

-- магазин в лагере (PartsShopService) ставит купленную деталь тем же путём
local api = Instance.new("BindableFunction"); api.Name = "MountPart"; api.Parent = script
api.OnInvoke = function(p: Player, id: string) return mountPart(p, id, {}) end

RunService.Heartbeat:Connect(function(dt)
	local sec = RunState.section
	if sec ~= lastSection then
		lastSection = sec
		if sec then task.delay(1.5, spawnForSection, sec) end
	end

	spawnClock += dt
	if spawnClock >= 0.25 then
		spawnClock = 0
		tickCarriers()
		local sled = RunState.sled()
		local base = sled and sled.PrimaryPart
		if sled and base then syncOff(sled, base) end
		for m in loose do
			if not m.Parent then
				loose[m] = nil
				continue
			end
			local carrierId = m:GetAttribute("Carrier") :: number?
			if carrierId then
				local cp = Players:GetPlayerByUserId(carrierId)
				if not cp or not cp.Character or m.Parent ~= cp.Character then
					for p, cm in carried do if cm == m then dropCarried(p) break end end
				end
			end
			local primary = primaryOf(m)
			if m:GetAttribute("KitPart") then
				-- деталь набора: «Install» только в руках и у её места на санях
				local near = false
				local cp = carrierId and Players:GetPlayerByUserId(carrierId)
				local r = cp and rootOf(cp)
				local slot = base and slotOf(m, base)
				if r and slot then near = (r.Position - slot.Position).Magnitude <= K.SlotRange end
				setPrompts(m, carrierId == nil, near)
			elseif primary and base then
				local near = (primary.Position - base.Position).Magnitude <= L.InstallRange
				setPrompts(m, carrierId == nil, near)
			elseif primary then
				setPrompts(m, carrierId == nil, false)
			end
		end
	end
end)
