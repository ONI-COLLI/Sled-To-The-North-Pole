--!strict
-- M9: запчасти на дороге. Спавн у обочины, подбор, перенос, установка через
-- SledLook.install и отлёт при сильной аварии. Парные детали (Parts.<id>.Pair: полозья, фонари, решётки) находят
-- и ставят по одной. Удержание ЛКМ у саней — прикрепить, удержание Z — приварить: приваренную удар не срывает.
-- Если место занято, деталь встаёт поверх саней как груз (Strapped): довезти до второй такой же.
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
local Grip = require(ReplicatedStorage.Shared.Grip)

local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
if not PARTS.Enabled or not L or not L.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")
local CargoFit = require(ReplicatedStorage.Shared.CargoFit)

local loose: {[Model]: boolean} = {}
local carried: {[Player]: Model} = {}
-- подсказка установки: пока запчасть несут, она висит на санях (запчасть за спиной и в кадр не попадает)
local installPrompts: {[Model]: ProximityPrompt} = {}
local weldPrompts: {[Model]: ProximityPrompt} = {}
-- кто помогает нести тяжёлую деталь
local helpPrompts: {[Model]: ProximityPrompt} = {}
local helperOf: {[Model]: Player} = {}
local lastSection: any = nil
local spawnClock = 0

local quiet = false -- сани собирает запись забега (FitSled), а не игрок: без сообщений и звуков
local function notify(p: Player, text: string, kind: string?)
	if quiet then return end
	Remotes.Notify:FireClient(p, text, kind or "info")
end

local function notifyAll(text: string, kind: string?)
	if quiet then return end
	Remotes.Notify:FireAllClients(text, kind or "good")
end

-- звуки деталей: взяли, поставили (дерево или металл), сорвало. Играет SledAudio у всех, в точке мира
local Drag = require(game:GetService("ReplicatedStorage").Shared.Drag)
local Drag = require(game:GetService("ReplicatedStorage").Shared.Drag)
local PartSound = Instance.new("RemoteEvent"); PartSound.Name = "PartSound"; PartSound.Parent = Remotes
local function partSound(kind: string, pos: Vector3, metal: boolean?)
	if quiet then return end
	PartSound:FireAllClients(kind, pos, metal == true)
end
-- где игрок нажал ЛКМ на детали (Interact шлёт перед нажатием подсказки): за это место её и берут
local GrabAt = Instance.new("RemoteEvent"); GrabAt.Name = "GrabAt"; GrabAt.Parent = Remotes
local grabAt: {[Player]: {m: Model, pos: Vector3, t: number}} = {}
-- куда игрок смотрит, неся деталь, которой на санях нет места: туда её и привяжут (CargoGhost шлёт точку контура)
local strapAt: {[Player]: {m: Model, at: Vector3, turn: number, trailer: boolean, t: number}} = {}
GrabAt.OnServerEvent:Connect(function(p: Player, m: any, pos: any)
	if typeof(m) == "Instance" and m:IsA("Model") and typeof(pos) == "Vector3" then
		grabAt[p] = { m = m, pos = pos, t = os.clock() }
	elseif typeof(m) == "Instance" and m:IsA("Model") and type(pos) == "table" then
		local at, turn = pos.At, pos.Turn
		if typeof(at) == "Vector3" and at == at and at.Magnitude < 60 and type(turn) == "number" and turn == turn and math.abs(turn) < 1e4 then
			strapAt[p] = { m = m, at = at, turn = math.round(turn), trailer = pos.Trailer == true, t = os.clock() }
		end
	end
end)
Players.PlayerRemoving:Connect(function(p) grabAt[p] = nil; strapAt[p] = nil end)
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

-- поворот, в котором деталь лежит на снегу (Config: Lay): полозья на боку, а не на ребре
local function layOf(m: Model): CFrame
	local kind = m:GetAttribute("KitPart") :: string?
	if kind then return if Config.Kit.Items[kind].Shape == "Runner" then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity end
	local def = partDef((m:GetAttribute("PartId") :: string?) or "")
	return (def and def.Lay) or CFrame.identity
end
-- размер детали, когда она лежит
local function laidSize(m: Model, lay: CFrame): Vector3
	local _, s = m:GetBoundingBox()
	local x, y, z = lay.XVector * s.X, lay.YVector * s.Y, lay.ZVector * s.Z
	return Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
end

local function placeOnGround(m: Model, pos: Vector3, yaw: number)
	-- деталь ложится на снег, сугроб или пол сверху (Settle), а не под них, по наклону снега; накрыто деревом или камнем — рядом
	local lay = layOf(m)
	local size = laidSize(m, lay)
	pos = Settle.spot(pos, {m})
	local sled = RunState.sled()
	local function restAt(at: Vector3): CFrame return Settle.rest(at, yaw, size, {m}) * CFrame.new(0, size.Y / 2 + 0.04, 0) end
	-- занято другой деталью: сдвигаем вбок, пока не найдётся свободная полоса снега
	local others = {}
	for _, o in CollectionService:GetTagged("SledPartLoose") do
		if o ~= m and o:IsDescendantOf(workspace) and not o:GetAttribute("Carrier") and not o:GetAttribute("Strapped") then table.insert(others, o) end
	end
	local function busy(cf: CFrame): boolean
		if #others == 0 then return false end
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = others
		return #workspace:GetPartBoundsInBox(cf, size * Vector3.new(0.96, 1, 0.98), op) > 0
	end
	local at = restAt(pos)
	if busy(at) then
		local side = CFrame.Angles(0, yaw, 0).RightVector
		for k = 1, 16 do
			local off = side * (if k % 2 == 1 then 1 else -1) * math.ceil(k / 2) * math.max(1, size.X * 0.6)
			local try = Settle.spot(pos + off, {m})
			if math.abs(try.Y - pos.Y) > 4 then continue end
			local cf = restAt(try)
			if not busy(cf) then at = cf; pos = try break end
		end
	end
	centerAt(m, at * lay)
	-- рядом с санями деталь не плотная: иначе длинная может заклинить сани
	if sled and (sled:GetPivot().Position - pos).Magnitude < 24 then
		for _, d in allParts(m) do d.CanCollide = false end
		return
	end
	-- человек стоит прямо в ней: твёрдой станет, когда он отойдёт, иначе его подбросило бы
	local function stoodIn(): boolean
		local bb, bs = m:GetBoundingBox()
		for _, p in Players:GetPlayers() do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not r then continue end
			local o = bb:PointToObjectSpace(r.Position)
			if math.abs(o.X) < bs.X / 2 + 3.2 and math.abs(o.Y) < bs.Y / 2 + 3.2 and math.abs(o.Z) < bs.Z / 2 + 3.2 then return true end
		end
		return false
	end
	if stoodIn() then
		for _, d in allParts(m) do d.CanCollide = false end
		task.spawn(function()
			repeat task.wait(0.3) until not m.Parent or m:GetAttribute("Carrier") or not stoodIn()
			if m.Parent and not m:GetAttribute("Carrier") and not m:GetAttribute("Strapped") then for _, d in allParts(m) do d.CanCollide = true end end
		end)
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
	return if def then def.Pair or def.Title else "Sled part"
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
		if m and hum and (hum.SeatPart or hum.Health <= 0 or (hum.Parent :: Instance):GetAttribute("Frozen")) then
			dropCarried(p)
			-- погиб с деталью внизу: она ждёт у саней, иначе без водительского сиденья забегу конец
			local s = RunState.sled()
			local b = s and s.PrimaryPart
			if b and m.Parent and m:GetBoundingBox().Position.Y < b.Position.Y - 25 then placeOnGround(m, b.Position + b.CFrame.RightVector * 9, 0) end
			m = nil
		end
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
		-- у кого в руках кабель (TaskService), тому шаг замедляет он
		if p:GetAttribute("CarrySlow") ~= v and not (v == nil and p:GetAttribute("Cable")) then p:SetAttribute("CarrySlow", v) end
	end
end

-- полозья и лыжи только ставят: приварить их нельзя
local function isRunner(m: Model): boolean
	local kd = kitDef(m)
	if kd then return kd.Group == "Runners" end
	local def = partDef((m:GetAttribute("PartId") :: string?) or "")
	return def ~= nil and def.Slot == "Runners"
end

-- полозья и лыжи только ставят: приварить их нельзя
local function isRunner(m: Model): boolean
	local kd = kitDef(m)
	if kd then return kd.Group == "Runners" end
	local def = partDef((m:GetAttribute("PartId") :: string?) or "")
	return def ~= nil and def.Slot == "Runners"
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
	local weld = weldPrompts[m]
	if weld then weld.Enabled = canInstall and not isRunner(m) end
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

-- какие стороны слота заняты: своими полозьями, найденной штукой из пары или целой парой
local function sidesOf(sled: Model, slot: string): (string?, string?)
	local cur = sled:GetAttribute("Slot_" .. slot) :: string?
	if cur then local t = partDef(cur).Pair or partDef(cur).Title return t, t end
	local l, r = nil, nil
	if slot == "Runners" then
		if sled:GetAttribute("KitIn_RunnerL") then l = K.Items.RunnerL.Title end
		if sled:GetAttribute("KitIn_RunnerR") then r = K.Items.RunnerR.Title end
	end
	local half, _, side = SledLook.half(sled, slot)
	if half then
		if side < 0 then l = partDef(half).Pair else r = partDef(half).Pair end
	end
	return l, r
end

-- куда встанет деталь: 1 справа, -1 слева (непарная — 0) или nil и причина.
-- Ставят только на пустое место: старую сначала снимают (удержание ЛКМ по ней)
local function placeFor(sled: Model, id: string): (number?, string)
	local def = partDef(id)
	local slot = def.Slot
	if not def.Pair then
		local cur = sled:GetAttribute("Slot_" .. slot) :: string?
		-- у прицепа нет «снять»: побитую сцепку меняют новой поверх
		local worn = slot == "Hitch" and ((sled:GetAttribute("Wear_" .. slot) :: number?) or 100) < 100
		if cur and not worn then return nil, ("Take off the %s first"):format(partDef(cur).Title) end
		return 0, ""
	end
	local l, r = sidesOf(sled, slot)
	if l and r then return nil, ("Take off one %s first"):format(if slot == "Runners" then "runner" else string.lower(l)) end
	local half = SledLook.half(sled, slot)
	if half and half ~= id then
		return nil, ("A %s needs its twin: find it, or take that one off"):format(string.lower(partDef(half).Pair))
	end
	return if not r then 1 else -1, ""
end

-- поставить деталь на сани, на свободное место
local function mountPart(p: Player, id: string, state: SledLook.State): (boolean, string)
	local def = partDef(id)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not def or not sled or not base then return false, "No sled" end
	local side, why = placeFor(sled, id)
	if not side then return false, why end
	local how = if (state.Weld or 0) > 0 then "welded" else "attached"
	local half, h, halfSide = SledLook.half(sled, def.Slot)
	if def.Pair and not half then
		-- первая из пары стоит и ждёт вторую
		SledLook.setHalf(sled, def.Slot, id, state, side)
		notifyAll(("%s 1/2 %s. Its twin is ahead"):format(def.Pair, how), "built")
		if def.Half then notifyAll(def.Icon .. " " .. def.Half, "built") end
	else
		if def.Pair then
			SledLook.setHalf(sled, def.Slot, nil)
			state = { Wear = ((h.Wear or 100) + (state.Wear or 100)) / 2, Q = math.min(h.Q or 1, state.Q or 1), Weld = (h.Weld or 0) + (state.Weld or 0) }
		end
		local ok, reason = SledLook.install(sled, id, state)
		if not ok then
			if def.Pair then SledLook.setHalf(sled, def.Slot, id, h, halfSide) end
			return false, reason
		end
		notifyAll(if def.Pair then ("%s %s: %s 2/2"):format(p.DisplayName, how, def.Pair) else ("%s %s: %s"):format(p.DisplayName, how, def.Title), "built")
		if def.Text then notifyAll(def.Icon .. " " .. def.Text, "built") end
	end
	partSound(if how == "welded" then "weld" else "install", base.Position, true)
	return true, "Installed"
end

-- Поставить деталь можно с любой стороны саней и у самого контура: важно, сколько до борта или до места детали.
-- Подсказка стоит рядом с игроком: Roblox прячет ту, что за краем экрана, поэтому у себя клиент держит её под прицелом (Interact)
local HULL = { X = 2.7, Front = -6.5, Back = 9 } -- корпус саней в осях Base
local function toSled(base: BasePart, pos: Vector3): number
	local lp = base.CFrame:PointToObjectSpace(pos)
	local dx = math.max(math.abs(lp.X) - HULL.X, 0)
	local dz = math.max(HULL.Front - lp.Z, lp.Z - HULL.Back, 0)
	return math.sqrt(dx * dx + dz * dz)
end
-- сколько до ближайшего места, куда её можно поставить: борт, контур детали (нос лыжи и упряжка далеко впереди корпуса)
-- или кузов прицепа, если она поедет грузом
local function toPlace(base: BasePart, m: Model, pos: Vector3): number
	local best = toSled(base, pos)
	local function box(of: BasePart, cf: CFrame, size: Vector3) -- cf в осях of
		local x, y, z = cf.XVector * size.X, cf.YVector * size.Y, cf.ZVector * size.Z
		local rx = (math.abs(x.X) + math.abs(y.X) + math.abs(z.X)) / 2
		local rz = (math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) / 2
		local lp = of.CFrame:PointToObjectSpace(pos) - cf.Position
		best = math.min(best, Vector2.new(math.max(math.abs(lp.X) - rx, 0), math.max(math.abs(lp.Z) - rz, 0)).Magnitude)
	end
	local slot, primary = m:GetAttribute("SlotCF") :: CFrame?, m.PrimaryPart
	if slot and primary then
		local bb, size = m:GetBoundingBox()
		box(base, slot * primary.CFrame:ToObjectSpace(bb), size)
	elseif m:GetAttribute("StrapLay") then
		local body = (base.Parent :: Instance):FindFirstChild("TrailerBody", true)
		local bed = body and body.Parent and body.Parent:FindFirstChild("TrailerBed")
		if bed and bed:IsA("BasePart") then box(bed, CFrame.identity, bed.Size) end
	end
	return best
end
local function installSpot(p: Player, base: BasePart): Attachment
	local name = "InstallSpot_" .. p.UserId
	local a = base:FindFirstChild(name) :: Attachment?
	if not a then
		local new = Instance.new("Attachment"); new.Name = name; new.Parent = base
		a = new
	end
	local root = rootOf(p)
	if root then
		local lp = base.CFrame:PointToObjectSpace(root.Position)
		local at = Vector3.new(0, lp.Y, math.clamp(lp.Z, HULL.Front + 1.5, HULL.Back - 1.5))
		local to = (at - lp) * Vector3.new(1, 0, 1)
		-- стоит в самих санях: точка перед ним, а не в нём
		at = lp + (if to.Magnitude < 3 then base.CFrame:VectorToObjectSpace(root.CFrame.LookVector) else to.Unit) * 3
		-- лишний раз не двигаем: новое место с сервера на кадр сбивало бы точку клиента
		local spot = a :: Attachment
		if (spot.Position - at).Magnitude > 4 then spot.Position = at end
	end
	return a :: Attachment
end
Players.PlayerRemoving:Connect(function(p)
	local sled = RunState.sled()
	local a = sled and sled.PrimaryPart and sled.PrimaryPart:FindFirstChild("InstallSpot_" .. p.UserId)
	if a then a:Destroy() end
end)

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
local function poseSled(sled: Model)
	local base = sled.PrimaryPart
	if not base or not base.Anchored or RunState.get("State") ~= "Waiting" then return end
	local home = sled:GetAttribute("KitHome")
	if typeof(home) ~= "CFrame" then
		home = base.CFrame
		sled:SetAttribute("KitHome", home)
	end
	-- найденные полозья держат сани так же, как полозья набора
	local l, r = sidesOf(sled, "Runners")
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
	for _, a in {"Slot_Runners", "HalfId_Runners", "HalfSide_Runners"} do
		sled:GetAttributeChangedSignal(a):Connect(function() poseSled(sled) end)
	end
end

local function installKit(p: Player, m: Model, kind: string, force: boolean?, weld: boolean?)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local kd = K.Items[kind]
	local root, slot = rootOf(p), base and slotOf(m, base)
	if not sled or not base or not kd or not root or not slot then return end
	if not force and toPlace(base, m, root.Position) > L.InstallReach + 3 then
		notify(p, "Bring it closer to the sled", "warn")
		return
	end
	if sled:GetAttribute("KitIn_" .. kind) then return end
	-- на месте этого полоза стоит найденный: сначала его снять
	if kd.Group == "Runners" then
		local l, r = sidesOf(sled, "Runners")
		local other = if kd.X < 0 then l else r
		if other then
			notify(p, ("Take off the %s first"):format(string.lower(other)), "warn")
			return
		end
	end
	showBuilt(sled, base, m, kd.Group)
	sled:SetAttribute("KitIn_" .. kind, true)
	sled:SetAttribute("KitGone_" .. kind, nil)
	poseSled(sled)
	-- прочность и качество детали едут с ней: побывавший сломанным полоз тормозит сани
	local q = (m:GetAttribute("Q") :: number?) or 1
	sled:SetAttribute("KitHP_" .. kind, (m:GetAttribute("Wear") :: number?) or 100)
	sled:SetAttribute("KitQ_" .. kind, if q < 1 then q else nil)
	sled:SetAttribute("KitWeld_" .. kind, if weld then true else nil)
	if q < 1 and kd.Group == "Runners" then
		sled:SetAttribute("SpeedMul", ((sled:GetAttribute("SpeedMul") :: number?) or 1) * Config.Damage.RunnerSlow)
		notify(p, "This runner is bent: the sled is slower with it", "warn")
	end
	if carried[p] == m then carried[p] = nil end
	loose[m] = nil
	m:Destroy()
	partSound(if weld then "weld" else "install", slot.Position, kd.Group == "Runners")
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
		notifyAll(("%s put on the %s. The sled is ready! Driver: press F to sit, then W"):format(p.DisplayName, kd.Title), "built")
		partSound("ready", base.Position)
	else
		notifyAll(("%s put on the %s (%d/%d)"):format(p.DisplayName, kd.Title, total - left, total), "built")
	end
end

-- приварить деталь поверх саней как груз: ложится на борта или на то, что под ней, и едет с санями
local function strap(p: Player, m: Model, sled: Model, base: BasePart)
	local root = rootOf(p)
	if not root then return end
	primaryOf(m)
	-- место считает CargoFit, как у остального груза: на полу, на бортах или на том, что уже лежит, и никогда в воздухе
	local want = strapAt[p]
	if want and (want.m ~= m or os.clock() - want.t > 4) then want = nil end
	local f = if want and want.trailer then CargoFit.trailer(sled, m) else CargoFit.sled(sled, m)
	local near = base.CFrame:PointToObjectSpace(root.Position)
	local place = if f then CargoFit.fit(f, CargoFit.item(m, layOf(m)),
		if want then want.at else Vector3.new(math.clamp(near.X, -2.5, 2.5), f.floor, math.clamp(near.Z, -4, 12)), if want then want.turn else 0, true) else nil
	if not f or not place then notify(p, "No room on the sled", "warn") return end
	local to = f.carrier
	carried[p] = nil
	helperOf[m] = nil
	for _, d in allParts(m) do
		for _, n in {"KitGrab", "KitHold", "KitDamp", "HoldWeld", "CarryWeld"} do local o = d:FindFirstChild(n); if o then o:Destroy() end end
	end
	local move = to.CFrame * place.at * (primaryOf(m) :: BasePart).CFrame:Inverse()
	for _, d in allParts(m) do d.CFrame = move * d.CFrame end
	for _, d in allParts(m) do
		-- твёрдая только для других вещей (группа Cargo, PropService): на неё тоже можно класть
		d.CollisionGroup = "Cargo"; d.CustomPhysicalProperties = nil
		d.Massless = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true
		local w = Instance.new("WeldConstraint"); w.Name = "StrapWeld"; w.Part0 = to; w.Part1 = d; w.Parent = d
		d.Anchored = false
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("CarryLong", nil); m:SetAttribute("SolidFor", nil)
	m:SetAttribute("StrapLay", nil)
	m:SetAttribute("OnTrailer", if to ~= base then true else nil)
	m:SetAttribute("Strapped", true)
	for _, pr in {installPrompts[m] :: any, weldPrompts[m] :: any} do if pr then pr.Parent = primaryOf(m) end end
	m.Parent = sled
	partSound("weld", base.Position, true)
	notifyAll(("%s strapped on top as cargo"):format(titleOf(m)), "built")
end

local function installPart(p: Player, m: Model, weld: boolean?)
	if carried[p] ~= m then return end
	if isRunner(m) then weld = nil end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local root = rootOf(p)
	local primary = primaryOf(m)
	if not sled or not base or not root or not primary then return end
	local kind = m:GetAttribute("KitPart") :: string?
	if kind then installKit(p, m, kind, false, weld) return end
	local id = m:GetAttribute("PartId") :: string?
	if not id then return end
	if toPlace(base, m, root.Position) > L.InstallReach + 3 then
		notify(p, "Bring it closer to the sled", "warn")
		return
	end
	-- места нет: деталь едет грузом, поставили её или приварили
	if not placeFor(sled, id) then strap(p, m, sled, base) return end
	local ok, reason = mountPart(p, id, { Wear = m:GetAttribute("Wear") :: number?, Fuel = m:GetAttribute("Fuel") :: number?, Q = m:GetAttribute("Q") :: number?,
		Weld = if weld then 1 else nil })
	if not ok then
		notify(p, reason, "warn")
		return
	end
	carried[p] = nil
	loose[m] = nil
	m:Destroy()
end

-- бросок (ЛКМ коротким нажатием): деталь летит по физике и, когда уляжется, ложится на снег как обычно
-- true — провалилась (под снег, под карту): тогда кладём к бросившему
local function throwFlight(m: Model, vel: Vector3, root: BasePart?, deep: number?): boolean
	local primary = primaryOf(m)
	if not primary then return false end
	for _, d in allParts(m) do
		for _, n in {"KitGrab", "KitHold", "KitDamp", "HoldWeld"} do local x = d:FindFirstChild(n); if x then x:Destroy() end end
		-- брошенная сразу после взятия ещё не твёрдая (Lifting): без этого пролетела бы сквозь снег под карту
		if d.CollisionGroup == "Lifting" then d.CollisionGroup = "Held" end
		d.CanCollide = true; d.Massless = false -- в руках короткая деталь без коллизии и веса
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("CarryLong", nil)
	-- отцепленная от тела остаётся у бросившего: полёт он уже начал у себя
	local by = root and Players:GetPlayerFromCharacter(root.Parent)
	if by then pcall(function() primary:SetNetworkOwner(by) end) end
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
		if primary.Position.Y < y0 - (deep or 30) then fell = true break end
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
		for _, n in {"KitGrab", "KitHold", "KitDamp", "HoldWeld"} do local x = d:FindFirstChild(n); if x then x:Destroy() end end
		d.CollisionGroup = "Default"; d.CustomPhysicalProperties = nil
		d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("CarryLong", nil); m:SetAttribute("SolidFor", nil); m:SetAttribute("StrapLay", nil)
	local prim = primaryOf(m)
	for _, pr in {installPrompts[m] :: any, weldPrompts[m] :: any} do if pr and prim then pr.Parent = prim end end
	m.Parent = workspace.Track
	local face = if root then root.CFrame.LookVector else (primaryOf(m) :: BasePart).CFrame.LookVector
	local yaw = math.atan2(-face.X, -face.Z)
	placeOnGround(m, pos, yaw)
	setPrompts(m, true, false)
end

-- за что деталь держат: с боков от точки near (в осях bb) ищем лучами саму деталь, а не её габарит —
-- трубку фонаря, доску лыжи. ax — вдоль чего идут лучи, ys — на каких высотах искать. Точки в осях bb
local function sidesAt(m: Model, bb: CFrame, size: Vector3, near: Vector3, ax: Vector3, ys: {number}): (Vector3?, Vector3?)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { m }
	local along = if ax == Vector3.xAxis then Vector3.zAxis else Vector3.xAxis
	local half, len = math.abs(size:Dot(ax)) / 2 + 0.3, math.abs(size:Dot(along)) / 2 - 0.1
	for _, shift in {0, 0.35, -0.35, 0.7, -0.7} do
		local s = math.clamp(near:Dot(along) + shift, -len, len)
		for _, y in ys do
			local mid = along * s + Vector3.yAxis * (y * size.Y)
			local a = workspace:Raycast(bb * (mid - ax * half), bb:VectorToWorldSpace(ax * half * 2), rp)
			local b = workspace:Raycast(bb * (mid + ax * half), bb:VectorToWorldSpace(-ax * half * 2), rp)
			if a and b then return bb:PointToObjectSpace(a.Position), bb:PointToObjectSpace(b.Position) end
		end
	end
	return nil, nil
end

-- широкую деталь (печка, плуг) за бока не обхватить: ищем лучами её ближнюю к игроку грань, места под две ладони рядом
local function faceAt(m: Model, bb: CFrame, size: Vector3, near: Vector3, from: Vector3): (Vector3?, Vector3?)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { m }
	local at = bb * near
	local to = (at - from) * Vector3.new(1, 0, 1)
	if to.Magnitude < 0.1 then return nil, nil end
	-- вперёд — вдоль той горизонтальной оси детали, что ближе к взгляду на неё
	local fwd, best = to.Unit, 0
	for _, v in {bb.XVector, bb.YVector, bb.ZVector} do
		local d = v:Dot(to.Unit)
		if math.abs(v.Y) < 0.5 and math.abs(d) > best then best = math.abs(d); fwd = (v * math.sign(d) * Vector3.new(1, 0, 1)).Unit end
	end
	local side = fwd:Cross(Vector3.yAxis)
	local reach = size.Magnitude + 1
	-- из всех пар мест — самая близкая к игроку, к точке хвата по высоте и к ширине плеч
	local pa: Vector3?, pb: Vector3?, score = nil, nil, math.huge
	for y = -1.4, 1.41, 0.2 do
		for _, x in {0.5, 0.7, 0.9, 1.1, 1.3} do
			local o = at + Vector3.yAxis * y - fwd * (reach / 2)
			local a = workspace:Raycast(o - side * x, fwd * reach, rp)
			local b = workspace:Raycast(o + side * x, fwd * reach, rp)
			if a and b and math.abs(a.Distance - b.Distance) < 0.6 then
				local s = math.max(a.Distance, b.Distance) + math.abs(y) * 0.6 + math.abs(x - 0.7) * 0.5
				if s < score then
					score = s; pa = bb:PointToObjectSpace(a.Position); pb = bb:PointToObjectSpace(b.Position)
				end
			end
		end
	end
	return pa, pb
end

-- вид собранных деталей, которые носят свёрнутыми: по нему клиент рисует контур на санях
task.spawn(function()
	local f = Instance.new("Folder"); f.Name = "GhostModels"
	for _, def in PARTS do
		local src = type(def) == "table" and def.Pack and def.Model and store:FindFirstChild(def.Model)
		if not src or f:FindFirstChild(def.Model) then continue end
		local c = src:Clone()
		for _, d in c:GetDescendants() do if not (d:IsA("BasePart") or d:IsA("Model")) then d:Destroy() end end
		c.Parent = f
	end
	f.Parent = game:GetService("ReplicatedStorage")
end)

local function takePart(p: Player, m: Model)
	local char = p.Character
	local root = rootOf(p)
	local primary = primaryOf(m)
	if not char or not root or not primary or p:GetAttribute("InLobby") then return end
	if char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then return end
	if m:GetAttribute("Carrier") then return end
	if m:GetAttribute("Flying") then return end
	do -- до ближней точки детали, а не до её середины: длинную берут и с края
		local bcf, bsz = m:GetBoundingBox()
		local lp = bcf:PointToObjectSpace(root.Position)
		local near = bcf * Vector3.new(math.clamp(lp.X, -bsz.X / 2, bsz.X / 2), math.clamp(lp.Y, -bsz.Y / 2, bsz.Y / 2), math.clamp(lp.Z, -bsz.Z / 2, bsz.Z / 2))
		if (near - root.Position).Magnitude > L.TakeRange + 4 then return end
	end
	if m:GetAttribute("Strapped") then -- приварена поверх саней: снимают со стоящих
		local s = RunState.sled()
		if not standing(p) or (s and s.PrimaryPart and s.PrimaryPart.AssemblyLinearVelocity.Magnitude > 4) then notify(p, "Stop the sled first", "warn") return end
		for _, d in allParts(m) do
			local w = d:FindFirstChild("StrapWeld"); if w then w:Destroy() end
			d.Massless = false; d.CollisionGroup = "Default"
		end
		m:SetAttribute("Strapped", nil); m:SetAttribute("OnTrailer", nil)
	end
	if carried[p] then dropCarried(p) end
	m:SetAttribute("Carrier", p.UserId)
	m:SetAttribute("Seen", true)
	carried[p] = m
	partSound("take", primary.Position, not kitDef(m) or kitDef(m).Group == "Runners")
	setPrompts(m, false, false)
	local ip, wp, sled = installPrompts[m], weldPrompts[m], RunState.sled()
	if ip and wp and sled and sled.PrimaryPart then
		local spot = installSpot(p, sled.PrimaryPart)
		ip.Parent = spot; wp.Parent = spot
		ip:SetAttribute("For", p.UserId); wp:SetAttribute("For", p.UserId) -- чужую подсказку клиент не показывает
		if not m:GetAttribute("KitPart") then
			-- куда она встанет: по SlotCF клиент рисует контур (KitGhost)
			local id = m:GetAttribute("PartId") :: string
			local def = partDef(id)
			local side = placeFor(sled, id)
			local src = if not def.Pair then store:FindFirstChild(def.Model) else store:FindFirstChild(def.Model .. (if side == -1 then "OneL" else "One"))
			local first = src and src:FindFirstChild(primary.Name)
			m:SetAttribute("StrapLay", if side then nil else layOf(m)) -- места нет: клиент покажет, куда её привязать
			m:SetAttribute("SlotCF", if side and not def.Pack and first and first:IsA("BasePart") then first.CFrame else nil)
			-- свёрнутая деталь (тент, колёса): контур — готовый вид из GhostModels, он уже в осях Base
			m:SetAttribute("GhostName", if side and def.Pack and src then src.Name else nil)
		end
	end
	-- всё в руках приварено к телу, без веса и столкновений: не крутится в прыжке, не толкает сани и не поднимает игрока.
	-- Короткую и громоздкую (сиденье, печка, плуг) несут перед собой за бока, длинную (лыжа, полоз, упряжка) волочат за то
	-- место, где взяли: дальний конец лежит на снегу и обходит препятствия (Shared/Drag считает это у несущего)
	local parts = allParts(m)
	local bb, size = m:GetBoundingBox()
	local lp = bb:PointToObjectSpace(root.Position)
	-- длинное и громоздкое волочат за край, остальное (сиденье, фонарь) несут перед собой в двух руках за бока
	local long = math.max(size.X, size.Z) > 10
	local grabLocal = if long then Vector3.new(0, size.Y / 2 - 0.25, 0) else Vector3.zero
	-- нажал ЛКМ на деталь — берут ровно за это место
	local at = grabAt[p]
	grabAt[p] = nil
	local clicked = long and at and at.m == m and os.clock() - at.t < 2 and bb:PointToObjectSpace(at.pos) or nil
	if clicked and math.abs(clicked.X) <= size.X / 2 + 0.6 and math.abs(clicked.Y) <= size.Y / 2 + 0.6 and math.abs(clicked.Z) <= size.Z / 2 + 0.6 then
		grabLocal = clicked
		m:SetAttribute("CarryLong", true)
	elseif long then
		local ax = if size.X > size.Z then Vector3.xAxis else Vector3.zAxis
		local half = math.max(size.X, size.Z) / 2 - 0.6
		grabLocal += ax * math.clamp(lp:Dot(ax), -half, half)
		-- за край у самого полоза, а не за верх загнутого носка: так задний конец ложится на снег
		grabLocal = Vector3.new(grabLocal.X, -size.Y / 2 + math.min(0.6, size.Y / 2), grabLocal.Z)
		m:SetAttribute("CarryLong", true)
	end
	do -- ладони: у длинной — по бокам доски там, где взяли, у остальных — у ближнего к себе края (вперёд -Z)
		for _, d in parts do d.CanQuery = true end
		local a: Vector3?, b: Vector3?
		if long then
			a, b = sidesAt(m, bb, size, grabLocal, if size.X > size.Z then Vector3.zAxis else Vector3.xAxis, {-0.47, -0.42, -0.35, -0.25, -0.1, 0.1, 0.3})
			if a and b and (a - b).Magnitude < 3 then grabLocal = (a + b) / 2 end
		else
			a, b = sidesAt(m, bb, size, Vector3.new(0, 0, size.Z / 2 - 0.35), Vector3.xAxis, {-0.2, -0.35, 0, 0.2, 0.35, -0.45})
		end
		local face = not (a and b and (a - b).Magnitude < 3) -- шире плеч: берут за ближнюю грань
		if face then
			-- короткую повернут к игроку её задом (+Z), поэтому и грань ищем оттуда
			local from = if long then root.Position else bb * Vector3.new(0, 0, size.Z / 2 + 3)
			a, b = faceAt(m, bb, size, grabLocal, from)
			if long and a and b then
				-- нажал далеко от этой грани — держат там, где нажал
				if not clicked or ((a + b) / 2 - grabLocal).Magnitude < 2.5 then grabLocal = (a + b) / 2 else a = nil; b = nil end
			end
		end
		m:SetAttribute("HoldFace", if face and a then true else nil)
		m:SetAttribute("HoldL", a); m:SetAttribute("HoldR", b)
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
		d.Anchored = false; d.CanCollide = false; d.CollisionGroup = if lifting then "Lifting" else "Held"
		d.CanTouch = false; d.CanQuery = false; d.Massless = false
		if d ~= primary then
			local w = Instance.new("WeldConstraint"); w.Name = "CarryWeld"; w.Part0 = primary; w.Part1 = d; w.Parent = d
		end
	end
	task.delay(0.5, function()
		if carried[p] ~= m or not m.Parent then return end
		for _, d in parts do if d.Parent and d.CollisionGroup == "Lifting" then d.CollisionGroup = "Held" end end
	end)
	-- у каждой детали свой вес (PartsLoot.Kg): лёгкая идёт за рукой сразу, тяжёлая отстаёт и качается.
	-- Сила руки ограничена (Heft), поэтому деталью нельзя приподнять сани или себя
	local kg = kgOf(m)
	Heft.apply(parts, kg)
	m:SetAttribute("Kg", kg)
	-- коробка детали (оси — как на санях) относительно несущей части: по ней клиенты ставят деталь и ладони
	m:SetAttribute("HoldBox", primary.CFrame:ToObjectSpace(bb)); m:SetAttribute("HoldSize", size)
	m:SetAttribute("HoldGrab", if long then grabLocal else nil)
	for _, d in parts do d.Massless = true end
	local w = Instance.new("Weld"); w.Name = "HoldWeld"
	w.Part0 = root; w.Part1 = primary
	w.C0 = root.CFrame:ToObjectSpace(primary.CFrame) -- сначала там, где лежала; к рукам подводят клиенты (Hands)
	w.Parent = primary
	local rest = (if long then Drag.rest(size, grabLocal) else CFrame.new(Grip.front(size))) * primary.CFrame:ToObjectSpace(bb):Inverse()
	task.delay(0.35, function() if w.Parent then w.C0 = rest end end)
	m:SetAttribute("SolidFor", p.UserId) -- твёрдая для саней только у несущего (PartsCarry): толкнуть сани ею нельзя
	m.Parent = char
	local def = partDef((m:GetAttribute("PartId") :: string?) or "") or {}
	notify(p, ("%s: bring it to the sled"):format(titleOf(m)), "info")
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
		-- Unknown ставить нельзя: у кнопок мыши код тоже Unknown, и движок сам отдавал подсказке любой клик —
		-- рядом с деталью ПКМ не толкала сани, а короткий ЛКМ не бросал. F15 на клавиатуре нет
		take.KeyboardKeyCode = Enum.KeyCode.F15; take:SetAttribute("Mouse", true)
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
		install.Name = "InstallPrompt"; install.ActionText = "Attach"; install.ObjectText = title
		install.HoldDuration = L.InstallTime; install.MaxActivationDistance = L.InstallReach + 8; install.RequiresLineOfSight = false
		install.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow -- лежащая рядом деталь не перебивает
		install.Enabled = false
		install.KeyboardKeyCode = Enum.KeyCode.F15; install:SetAttribute("Mouse", true) -- удержание ЛКМ
		install.Parent = primary
		installPrompts[m] = install
		install.Triggered:Connect(function(p: Player) installPart(p, m) end)
		-- приварить: дольше держать, зато удар не сорвёт
		local weld = Instance.new("ProximityPrompt")
		weld.Name = "WeldPrompt"; weld.ActionText = "Weld"; weld.ObjectText = title
		weld.HoldDuration = L.WeldTime; weld.MaxActivationDistance = L.InstallReach + 8; weld.RequiresLineOfSight = false
		weld.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
		weld.Enabled = false
		weld.KeyboardKeyCode = Enum.KeyCode.Z; weld.GamepadKeyCode = Enum.KeyCode.ButtonY
		weld.Parent = primary
		weldPrompts[m] = weld
		weld.Triggered:Connect(function(p: Player) installPart(p, m, true) end)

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
		local wp = weldPrompts[m]
		weldPrompts[m] = nil
		if wp then wp:Destroy() end
		for p, cm in carried do if cm == m then carried[p] = nil end end
	end)
end

spawnLoose = function(id: string, pos: Vector3, parent: Instance, yaw: number, bent: boolean?): Model?
	local def = partDef(id)
	if not def then return nil end
	-- побитая запчасть лежит на снегу погнутой моделью; парная — одной штукой, тент — скаткой
	local name = def.Pack or (if def.Pair then def.Model .. "One" else def.Model)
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
			local lay = layOf(m)
			centerAt(m, CFrame.new(place.Position + Vector3.yAxis * (laidSize(m, lay).Y / 2 + 0.05)) * CFrame.Angles(0, yaw, 0) * lay)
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
	local lay = layOf(m)
	centerAt(m, CFrame.new(pos.X, (if hit then hit.Position.Y else pos.Y) + laidSize(m, lay).Y / 2 + 0.05, pos.Z) * CFrame.Angles(0, yaw, 0) * lay)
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
	sled:SetAttribute("KitLaid", nil); sled:SetAttribute("FirstKit", nil)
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
		sled:SetAttribute("KitWeld_" .. kind, nil); sled:SetAttribute("KitGone_" .. kind, nil)
	end
	poseSled(sled)
	watchPose(sled)
	for kind in K.Items do spawnKit(sled, kind) end
	watchLook(sled)
	paintKit(sled)
	sled:SetAttribute("KitLaid", true)
end

-- первый забег новичка: переднее сиденье и полозья переезжают к саням, чтобы выехать за пару минут (Config.Kit.First).
-- Остальные сиденья остаются во дворе. Кто новичок, видно, только когда приехал хозяин группы, поэтому ждём его
local function firstKit()
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not K.Enabled or not K.First or not sled or not base or RunState.get("State") ~= "Waiting" or RunState.resumed then return end
	if sled:GetAttribute("KitLaid") ~= true or sled:GetAttribute("FirstKit") then return end
	local host = workspace:GetAttribute("TripOwner")
	local new = false
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") or p:GetAttribute("DataLoaded") ~= true then continue end
		if p:GetAttribute("AdminGuide") then new = true end -- обучение включили из админки
		if host and p.UserId ~= host then continue end
		local ls = p:FindFirstChild("leaderstats")
		local best = ls and ls:FindFirstChild("Best Stage")
		if best and (best :: IntValue).Value == 0 or workspace:GetAttribute("ForceTutorial") == true then new = true end
	end
	if not new then return end
	sled:SetAttribute("FirstKit", true)
	local yaw = math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z)
	for _, m in workspace.Track:GetChildren() do
		local at = m:IsA("Model") and K.First[m:GetAttribute("KitPart") :: string]
		if at and not m:GetAttribute("Seen") then placeOnGround(m, base.CFrame * at, yaw) end -- Seen: деталь уже брали
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		firstKit()
	end
end)

-- какую деталь положить: случайную по весам Find, но не ту, что уже стоит на санях или лежит рядом.
-- О второй половине пары заботится ensureSecond. prefer: сначала эта (мотор у заправки), если её ещё нет
local function pickPart(prefer: string?, compact: boolean?): string?
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local near: {[string]: boolean} = {}
	for m in loose do
		local prim = primaryOf(m)
		local id = m:GetAttribute("PartId") :: string?
		if id and prim and (not base or (prim.Position - base.Position).Magnitude < 4000) then near[id] = true end
	end
	local function free(id: string): boolean
		if near[id] then return false end
		local slot = partDef(id).Slot
		if sled and sled:GetAttribute("Slot_" .. slot) == id then return false end
		-- ищут пару: лишних полозьев другого вида и третьей такой же не кладём
		return not (sled and sled:GetAttribute("HalfId_" .. slot))
	end
	if prefer and free(prefer) then return prefer end
	local sec = RunState.section
	local candy = sec ~= nil and sec.biome ~= nil and sec.biome.Id == "Candy"
	local total, list = 0, {} :: {{id: string, w: number}}
	for _, id in L.LaunchSet do
		if compact and partDef(id).Slot == "Runners" then continue end -- в комнату полозья не помещаются
		local w = (L.Find :: {[string]: number})[id] or 1
		-- детали вулкана и конфетной долины попадаются только там
		if id == "MagmaEngine" or id == "MagmaMaw" then
			if not (sec and sec.biome and sec.biome.Id == "Volcano") then continue end
			w *= 6
		elseif (Config.CandyParts.Set :: {[string]: boolean})[id] then
			if not candy then continue end
			w *= Config.CandyParts.FindMul
		end
		if free(id) then total += w; table.insert(list, { id = id, w = w }) end
	end
	local r = math.random() * total
	for _, x in list do
		r -= x.w
		if r <= 0 then return x.id end
	end
	return nil
end

-- пройденные метры, на которых лежит точка: ближайший узел осевой линии построенных участков
local function roadDist(pos: Vector3): number?
	local best, d = math.huge, nil :: number?
	for _, sec in RunState.sections do
		for _, n in sec.spine do
			local k = ((n.pos - pos) * Vector3.new(1, 0, 1)).Magnitude
			if k < best then best, d = k, n.dist end
		end
	end
	return if best < 600 then d else nil
end

-- положить деталь у дороги впереди саней; false — дорога впереди ещё не построена
local function putAhead(id: string, from: number): boolean
	local S = L.Second
	local want = from + S.Ahead[1] + math.random() * (S.Ahead[2] - S.Ahead[1])
	local stage = (RunState.get("Stage") :: number?) or 1
	for i = stage, stage + 1 do
		local sec = RunState.sections[i]
		if not sec or #sec.spine < 2 then continue end
		local sp = sec.spine
		-- конец участка — лагерь: туда не кладём, берём начало следующего
		local at = math.max(want, sp[1].dist + 150)
		if at > sp[#sp].dist - 250 then continue end
		local k = 1
		while k < #sp - 1 and sp[k + 1].dist < at do k += 1 end
		local a, b = sp[k], sp[k + 1]
		local dir = (b.pos - a.pos) * Vector3.new(1, 0, 1)
		if dir.Magnitude < 0.1 then continue end
		local right = Vector3.new(-dir.Unit.Z, 0, dir.Unit.X)
		local half = if sec.biome and sec.biome.width then sec.biome.width / 2 else 30
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
		local s = if math.random() < 0.5 then 1 else -1
		local parent = workspace.Track:FindFirstChild("Section_" .. i) or workspace.Track
		for try = 1, 12 do
			-- не нашли ровного места на обочине — кладём прямо у края дороги
			local off = if try > 8 then half - 4 else half + S.Side[1] + math.random() * (S.Side[2] - S.Side[1])
			local p = a.pos:Lerp(b.pos, math.random()) + right * (if try % 2 == 0 then s else -s) * off
			local hit = workspace:Raycast(p + Vector3.yAxis * 60, Vector3.yAxis * -140, rp)
			if hit and hit.Normal.Y > 0.85 and math.abs(hit.Position.Y - a.pos.Y) < 14 and hit.Material ~= Enum.Material.Water then
				return spawnLoose(id, hit.Position, parent, math.random() * 6.28) ~= nil
			end
		end
	end
	return false
end

-- вторая половина пары всегда есть впереди: ищут её по дороге, а не гадают, выпадет ли она.
-- То же с полозом, если на санях их меньше двух, а снятый или слетевший остался далеко
local function ensureSecond()
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local state = RunState.get("State")
	if not sled or not base or (state ~= "Riding" and state ~= "Camp") then return end
	local here = roadDist(base.Position)
	if not here then return end
	local want: {[string]: boolean} = {}
	local onSled: {[string]: number} = {}
	for id, def in PARTS do
		if type(def) == "table" and def.Pair and sled:GetAttribute("HalfId_" .. def.Slot) == id then onSled[id] = 1; want[id] = true end
	end
	local ahead: {[string]: number} = {}
	local runnerNear = false
	for m in loose do
		local prim = primaryOf(m)
		if not prim then continue end
		local id = m:GetAttribute("PartId") :: string?
		local def = id and partDef(id)
		local d = (prim.Position - base.Position).Magnitude
		local kd = kitDef(m)
		if d < 150 and ((kd and kd.Group == "Runners") or (def and def.Slot == "Runners")) then runnerNear = true end
		if not id or not def or not def.Pair then continue end
		local road = roadDist(prim.Position)
		if d < 150 or (road and road > here) then ahead[id] = (ahead[id] or 0) + 1 end
		-- одну уже подобрали и везут с собой: ей тоже ищем пару
		if m:GetAttribute("Seen") and d < 150 and sled:GetAttribute("Slot_" .. def.Slot) ~= id and not sled:GetAttribute("HalfId_" .. def.Slot) then
			want[id] = true
		end
	end
	for id in want do
		if (onSled[id] or 0) + (ahead[id] or 0) < 2 then putAhead(id, here) end
	end
	-- без полоза не едут: ничего не ищут и рядом ничего нет — кладём любой впереди
	-- пара к фонарю или решётке полозу не помеха: разбитый полоз больше не лежит рядом, замена нужна всегда
	local runnerWanted = false
	for id in want do if partDef(id).Slot == "Runners" then runnerWanted = true end end
	if not runnerWanted and not runnerNear and ((sled:GetAttribute("RunnersOn") :: number?) or 2) < 2 then
		if not (ahead.Skis or ahead.RunnersSteel) then putAhead(if math.random() < 0.5 then "Skis" else "RunnersSteel", here) end
	end
end
task.spawn(function()
	while true do
		task.wait(L.Second.Every)
		ensureSecond()
	end
end)

-- деталь у заправки, самолёта, избы: метку PartSpawn ставит PlaceGen
local function onPartSpawn(g: Instance)
	if not g:IsA("BasePart") or g:GetAttribute("Used") or not g:IsDescendantOf(workspace) then return end
	g:SetAttribute("Used", true)
	-- Exact: ровно эта деталь (большие места), Prefer: сначала эта, если её ещё нет
	local id = (g:GetAttribute("Exact") :: string?) or pickPart(g:GetAttribute("Prefer") :: string?, g:GetAttribute("Compact") == true)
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
	for k = 1, math.floor(L.SpawnPerSection * RunState.mul("Loot") + math.random()) do
		local id = pickPart()
		if not id then return end
		local idx = math.clamp(math.floor(#sec.spine * (0.25 + 0.4 * ((k - 1) % 2) + (if k > 2 then 0.17 else 0) + 0.1 * math.random())), 1, #sec.spine - 1)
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
	sled:SetAttribute("KitWeld_" .. name, nil)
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

-- с сиденья, которое снимают, встают; остальные сидят дальше
local function standUp(sled: Model, name: string)
	local s = sled:FindFirstChild(if name == "Seat1" then "DriverSeat" else name)
	if s and (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then s.Occupant.Sit = false end
end

-- держать E у детали на стоящих санях: она снимается и остаётся в руках
local function takeOff(p: Player, pr: ProximityPrompt)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local root = standing(p)
	local what, name = pr:GetAttribute("What"), pr:GetAttribute("Part") :: string
	if not sled or not base or not root or carried[p] or p:GetAttribute("InLobby") or not pr:IsDescendantOf(sled) then return end
	if (root.Position - (pr.Parent :: Attachment).WorldPosition).Magnitude > L.OffRange + 5 then return end
	if base.AssemblyLinearVelocity.Magnitude > 4 then notify(p, "Stop the sled first", "warn") return end
	-- занятое место из-под человека не выдёргивают: замёрзший на нём и встать не может
	local taken = if what == "Kit" then sled:FindFirstChild(if name == "Seat1" then "DriverSeat" else name)
		elseif name == "Engine" and sled:GetAttribute("Slot_Engine") == "RunWheel" then sled:FindFirstChild("RunSeat") else nil
	if taken and (taken:IsA("Seat") or taken:IsA("VehicleSeat")) and taken.Occupant then notify(p, "Someone is sitting there", "warn") return end
	local pos = root.Position
	local m: Model? = nil
	if what == "Kit" then
		if not sled:GetAttribute("KitIn_" .. name) then return end
		standUp(sled, name)
		local hp, q = detachKit(sled, base, name)
		m = spawnKit(sled, name, pos)
		keepState(m, { Wear = hp, Q = q })
	elseif what == "Half" then
		local id, h = SledLook.half(sled, name)
		if not id then return end
		SledLook.setHalf(sled, name, nil)
		m = spawnLoose(id, pos, workspace.Track, 0, SledLook.looksBent(h.Wear, h.Q))
		keepState(m, h)
	else
		local id, s = SledLook.remove(sled, name)
		if not id or not s then return end
		m = spawnLoose(id, pos, workspace.Track, 0, SledLook.looksBent(s.Wear, s.Q))
		keepState(m, s)
		-- сняли одну из пары, вторая осталась на своей стороне
		if partDef(id).Pair then SledLook.setHalf(sled, name, id, { Wear = s.Wear, Q = s.Q, Weld = if (s.Weld or 0) > 1 then 1 else nil }, -((pr:GetAttribute("Side") :: number?) or 1)) end
	end
	partSound("off", base.Position, true)
	SledLook.bendAll(sled)
	if m then takePart(p, m) end
end

-- подсказки «снять» у каждой стоящей детали. Кому их показывать, решает клиент (Interact)
local function syncOff(sled: Model, base: BasePart)
	local want: {[string]: {any}} = {}
	local pairUp = sled:GetAttribute("Slot_Runners") ~= nil
	for kind, it in K.Items do
		if sled:GetAttribute("KitIn_" .. kind) and not (pairUp and it.Group == "Runners") then
			want["Off_" .. kind] = {"Kit", kind, Vector3.new((it.X or 0) * 1.2, if it.X then 0 else 1.2, it.Z or 0), it.Title, 0, sled:GetAttribute("KitWeld_" .. kind) == true}
		end
	end
	for slot, id in SledLook.installed(sled) do
		local m = sled:FindFirstChild("Part_" .. slot)
		if slot == "Hitch" or not m or not m:IsA("Model") then continue end -- прицеп отцепляют отдельно
		local at = base.CFrame:PointToObjectSpace(m:GetBoundingBox().Position)
		local welds = (sled:GetAttribute("Weld_" .. slot) :: number?) or 0
		local def = partDef(id)
		if def.Pair then
			-- у пары подсказка с каждой стороны: снимают ту, на которую смотрят
			for _, s in {-1, 1} do
				want["Off_Slot" .. slot .. (if s < 0 then "L" else "R")] = {"Slot", slot, Vector3.new(3.2 * s, if slot == "Runners" then 0 else at.Y, if slot == "Runners" then 0 else at.Z), def.Pair, s, welds > 1}
			end
		else
			want["Off_Slot" .. slot] = {"Slot", slot, at, def.Title, 0, welds > 0}
		end
	end
	for _, slot in {"Runners", "Lights", "Sides"} do
		local id, h, s = SledLook.half(sled, slot)
		local m = sled:FindFirstChild("Half_" .. slot)
		if not id or not m or not m:IsA("Model") then continue end
		local at = base.CFrame:PointToObjectSpace(m:GetBoundingBox().Position)
		want["Off_Half" .. slot] = {"Half", slot, Vector3.new(3.2 * s, if slot == "Runners" then 0 else at.Y, if slot == "Runners" then 0 else at.Z), partDef(id).Pair, s, h.Weld ~= nil}
	end
	for _, a in base:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 4) == "Off_" then
			local w = want[a.Name]
			local pr = a:FindFirstChildOfClass("ProximityPrompt")
			if w and pr and pr.ObjectText == w[4] and pr:GetAttribute("Side") == w[5] and pr:GetAttribute("Welded") == w[6] then want[a.Name] = nil else a:Destroy() end
		end
	end
	for name, w in want do
		local a = Instance.new("Attachment"); a.Name = name; a.Position = w[3]
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "TakeOffPrompt"; pr.ActionText = "Remove"; pr.ObjectText = w[4]
		pr.HoldDuration = if w[6] then L.WeldOffTime else L.OffTime; pr.MaxActivationDistance = L.OffRange; pr.RequiresLineOfSight = false
		pr:SetAttribute("What", w[1]); pr:SetAttribute("Part", w[2])
		pr:SetAttribute("Side", w[5]); pr:SetAttribute("Welded", w[6])
		pr.Parent = a
		a.Parent = base
		CollectionService:AddTag(pr, "TakeOffPrompt")
		pr.Triggered:Connect(function(p: Player) takeOff(p, pr) end)
	end
end

-- деталь сорвало (SledLook.damage / wear): снимаем с саней и кладём рядом. Чинить её нельзя:
-- сломанную (broken) можно поставить обратно, но она слабее и её прибавки меньше
local D = Config.Damage
-- дорога рядом с санями: туда возвращается то, что унесло в пропасть. Только твёрдая земля: над трещиной отступаем назад
local function roadSide(): Vector3?
	local sec, at, ground = RunState.section, RunState.field.roadPoint, RunState.field.ground
	if not sec or not at or not ground then return nil end
	local dist = (RunState.get("Distance") :: number?) or 0
	for back = 0, 96, 8 do
		local p, dir = at(sec, math.clamp(dist - back, sec.startDist, sec.endDist - 4))
		if not p then continue end
		local q = p + dir:Cross(Vector3.yAxis) * (math.random() * 16 - 8)
		local y = ground(q)
		if y and math.abs(y - p.Y) < 6 then return Vector3.new(q.X, y + 2, q.Z) end
	end
	return nil
end
-- own — деталь игроков: над ней метка, и вместе с участком она не исчезнет. home — откуда подняло: туда и вернётся
local function fling(m: Model, prim: BasePart, vel: Vector3, own: boolean, home: Vector3?)
	for _, d in allParts(m) do
		d.CollisionGroup = "Held"; d.CanCollide = true; d.CanTouch = false; d.Massless = false
		if d ~= prim and not d:FindFirstChild("CarryWeld") then
			local w = Instance.new("WeldConstraint"); w.Name = "CarryWeld"; w.Part0 = prim; w.Part1 = d; w.Parent = d
		end
	end
	for _, d in allParts(m) do d.Anchored = false end
	prim.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
	if own then m:SetAttribute("Torn", workspace:GetServerTimeNow()) end -- у игроков над ней метка (Interact)
	task.spawn(function()
		local fell = throwFlight(m, vel, nil, 150)
		if not m.Parent or m:GetAttribute("Carrier") then return end
		local pos = m:GetBoundingBox().Position
		-- улетела под карту или в пропасть: лежит у дороги. Высоту меряем от дороги: сами сани могут быть в воздухе (смерч)
		local sled = RunState.sled()
		local beside = sled and sled:GetPivot().Position
		local sec, at = RunState.section, RunState.field.roadPoint
		local road = if sec and at then (at(sec, math.clamp((RunState.get("Distance") :: number?) or 0, sec.startDist, sec.endDist - 4))) else nil
		local ref = home or road or beside or pos
		if fell or pos.Y < ref.Y - 25 then pos = home or roadSide() or beside or pos end
		for _, d in allParts(m) do
			local w = d:FindFirstChild("CarryWeld"); if w then w:Destroy() end
			d.CollisionGroup = "Default"; d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
		end
		if own then m.Parent = workspace.Track end
		placeOnGround(m, pos, math.random() * 6.28)
		setPrompts(m, true, false)
	end)
end
local function flyOff(m: Model?, base: BasePart)
	local prim = m and primaryOf(m)
	if not m or not prim then return end
	local side = if math.random() < 0.5 then 1 else -1
	local out = (base.CFrame.RightVector * side + base.CFrame.LookVector * (math.random() * 1.6 - 0.6)).Unit
	m:PivotTo(m:GetPivot() + (base.Position + out * 5 + Vector3.yAxis * 4 - m:GetBoundingBox().Position))
	fling(m, prim, base.AssemblyLinearVelocity * Vector3.new(0.5, 0, 0.5) + out * (16 + math.random() * 20) + Vector3.yAxis * (26 + math.random() * 16), true)
end
SledLook.Lifted.Event:Connect(function(m: Model, vel: Vector3)
	local prim = primaryOf(m)
	if not prim or not m.Parent or m:GetAttribute("Carrier") or m:GetAttribute("Strapped") or m:GetAttribute("Flying") then return end
	local home = m:GetBoundingBox().Position
	m:PivotTo(m:GetPivot() + Vector3.yAxis * 1.5)
	fling(m, prim, vel, m:GetAttribute("KitPart") ~= nil or m:GetAttribute("Seen") == true or m:GetAttribute("Torn") ~= nil, home)
end)
-- gone — разбита насовсем: остаются одни обломки. Последний полоз насовсем не ломается: без него сани еле ползут
SledLook.Knocked.Event:Connect(function(sled: Model, what: string, name: string, broken: boolean, gone: boolean)
	local base = sled.PrimaryPart
	if not base or sled ~= RunState.sled() then return end
	local side = base.CFrame.RightVector * (if math.random() < 0.5 then 8 else -8)
	local pos = base.Position + side - base.CFrame.LookVector * (2 + math.random() * 6)
	-- сняли полоз, и больше ни одного не осталось
	local function noRunners(): boolean
		local l, r = sidesOf(sled, "Runners")
		return not l and not r
	end
	-- одна штука из пары, вторая уже потеряна
	if what == "Half" then
		sled:SetAttribute("Knock_" .. name, nil)
		local id, h = SledLook.half(sled, name)
		local old = sled:FindFirstChild("Half_" .. name)
		if not id then return end
		local bits = if gone and old then old:Clone() else nil
		SledLook.setHalf(sled, name, nil)
		if name == "Runners" and noRunners() then gone = false end
		if gone then
			if bits then SledLook.shatter(bits :: Model, base) end
		else
			if broken then
				h.Q = math.max(D.MinQ, (h.Q or 1) * D.BrokenQ)
				h.Wear = D.BrokenWear
			end
			local flown = spawnLoose(id, pos, workspace.Track, math.random() * 6.28, SledLook.looksBent(h.Wear, h.Q))
			keepState(flown, h)
			flyOff(flown, base)
		end
		partSound(if broken then "break" else "off", pos, true)
		if os.clock() - ((sled:GetAttribute("Thief") :: number?) or -9) > 1 then
			notifyAll((if gone then "💥 %s is smashed to pieces! Find a new one" elseif broken then "💥 %s broke off! It is weaker now"
				else "💥 %s flew off! Put it back"):format(partDef(id).Pair), if gone then "bad" else "warn")
		end
		return
	end
	if what == "Slot" then
		-- обломки: сама деталь, а у пары — одна её штука с той стороны, куда ударило
		local cur = partDef((sled:GetAttribute("Slot_" .. name) :: string?) or "")
		local from: Instance? = sled:FindFirstChild("Part_" .. name)
		if cur and cur.Pair then
			from = (side:Dot(base.CFrame.RightVector) < 0 and store:FindFirstChild(cur.Model .. "OneL")) or store:FindFirstChild(cur.Model .. "One")
		end
		local bits = if gone and from and from:IsA("Model") then from:Clone() else nil
		local id, state = SledLook.remove(sled, name)
		if not id or not state then return end
		local twinQ = state.Q -- вторая штука пары новее не становится
		-- звери разбежались, а не разбились: упряжку можно вернуть
		if SledLook.isTeam(id) or (name == "Runners" and not partDef(id).Pair and noRunners()) then gone = false end
		if gone then
			if bits then
				if cur and cur.Pair then bits:PivotTo(base.CFrame) end
				SledLook.shatter(bits, base)
			end
		else
			if broken then
				state.Q = math.max(D.MinQ, (state.Q or 1) * D.BrokenQ)
				state.Wear = D.BrokenWear
			end
			local flown = spawnLoose(id, pos, workspace.Track, math.random() * 6.28, SledLook.looksBent(state.Wear, state.Q))
			keepState(flown, state)
			flyOff(flown, base)
		end
		-- отлетела одна из пары: та, что ближе к месту падения. Приваренная, если была одна, остаётся
		if partDef(id).Pair then
			SledLook.setHalf(sled, name, id, { Wear = if broken then 40 else math.max(state.Wear or 100, 40), Q = twinQ, Weld = state.Weld }, if side:Dot(base.CFrame.RightVector) > 0 then -1 else 1)
		end
		partSound(if broken then "break" else "off", pos, true)
		local def = partDef(id)
		if def and os.clock() - ((sled:GetAttribute("Thief") :: number?) or -9) > 1 then
			notifyAll(if gone then ("💥 %s is smashed to pieces! Find a new one"):format(def.Pair or def.Title)
				elseif broken then ("💥 %s broke off! It is weaker now"):format(def.Pair or def.Title)
				else ("💥 %s flew off! Put it back"):format(def.Pair or def.Title), if gone then "bad" else "warn")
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
	-- насовсем ломаются полоз (если остался второй) и задние сиденья. Переднее нет: без него не ехать. Сиденье остаётся,
	-- и если иначе не всем хватит мест (стоящие сиденья и четыре места на бортах)
	if gone then
		local can = not noRunners()
		if kd.Group == "Seats" then
			local places = 4
			for k, it in K.Items do if it.Group == "Seats" and sled:GetAttribute("KitIn_" .. k) then places += 1 end end
			can = name ~= "Seat1" and places >= #Players:GetPlayers()
		end
		if can then
			if kd.Group == "Seats" then sled:SetAttribute("KitGone_" .. name, true) end
			SledLook.shatter(buildKit(sled, base, name), base)
			partSound("break", pos, kd.Group == "Runners")
			notifyAll((if kd.Group == "Runners" then "💥 The %s is smashed to pieces! Look for a new one ahead" else "💥 The %s is smashed to pieces! Sit on the side of the sled"):format(string.lower(kd.Title)), "bad")
			return
		end
	end
	if broken then
		q = math.max(D.MinQ, q * D.BrokenQ)
		hp = D.BrokenWear
	end
	local m = spawnKit(sled, name, pos)
	if m then keepState(m, { Wear = hp, Q = q }); flyOff(m, base) end
	partSound(if broken then "break" else "off", pos, kd.Group == "Runners")
	if os.clock() - ((sled:GetAttribute("Thief") :: number?) or -9) > 1 then
		notifyAll(("💥 The %s came off! Put it back"):format(string.lower(kd.Title)), "warn")
	end
end)

-- для проверок из Studio: workspace:SetAttribute("DebugSled", "build") ставит все детали набора,
-- "hit 30" бьёт сани на 30 (деталь гнётся или отлетает), "take Skis" даёт деталь в руки. "build" зовёт и админка
do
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

-- йети (BeastService) бросил украденную деталь: ложится на снег, её снова можно взять
local land = Instance.new("BindableFunction"); land.Name = "LandPart"; land.Parent = script
land.OnInvoke = function(m: Model, pos: Vector3)
	if not m.Parent or not primaryOf(m) then return end
	for _, d in allParts(m) do
		local w = d:FindFirstChild("CarryWeld"); if w then w:Destroy() end
		d.CollisionGroup = "Default"; d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	m:SetAttribute("Carrier", nil); m:SetAttribute("Flying", nil)
	m:SetAttribute("Torn", workspace:GetServerTimeNow())
	m.Parent = workspace.Track
	placeOnGround(m, pos, math.random() * 6.28)
	setPrompts(m, true, false)
end

-- продолженный забег (RunSave): сани собраны ровно так, как записано. Нового набора нет: чего нет в записи, то потеряно
-- keep: сани пропали посреди забега, лежащее на снегу остаётся как было
local function fitSled(p: Player, sled: Model, base: BasePart, list: {any}, keep: boolean?)
	if not keep then
		for q, m in table.clone(carried) do if m:GetAttribute("KitPart") then dropCarried(q) end end
		for kind in K.Items do if sled:GetAttribute("KitIn_" .. kind) then detachKit(sled, base, kind) end end
		for m in table.clone(loose) do if m:GetAttribute("KitPart") then m:Destroy() end end
	end
	local seat, n = false, 0
	local function spare(s: any)
		local at = (base.CFrame * CFrame.new(-11 - n // 4 * 5, 0, -7 + n % 4 * 5)).Position
		n += 1
		local m = if K.Items[s.Id] then spawnKit(sled, s.Id, at) else spawnLoose(s.Id, at, workspace.Track, 0, SledLook.looksBent(s.W, s.Q))
		keepState(m, { Wear = s.W, Q = s.Q, Fuel = s.Fuel })
		if m then m:SetAttribute("Seen", true) end
	end
	for _, s in list do
		local def = partDef(s.Id)
		if s.Id == "Seat1" then seat = true end
		if s.In == "Kit" and K.Items[s.Id] then
			local m = buildKit(sled, base, s.Id)
			m:SetAttribute("Wear", s.W); m:SetAttribute("Q", s.Q)
			installKit(p, m, s.Id, true, (s.Weld or 0) > 0)
		elseif type(def) == "table" and s.In == "Half" then
			SledLook.setHalf(sled, def.Slot, s.Id, { Wear = s.W, Q = s.Q, Weld = s.Weld }, s.Side)
		elseif type(def) == "table" and s.In == "Slot" then
			SledLook.install(sled, s.Id, { Wear = s.W, Q = s.Q, Weld = s.Weld, Fuel = s.Fuel })
		elseif type(def) == "table" or K.Items[s.Id] then
			spare(s)
		end
	end
	-- сиденья, которых нет в записи, разбиты или потеряны: вместо них открыты борта
	local have: {[string]: boolean} = {}
	for _, s in list do have[s.Id] = true end
	for kind, kd in K.Items do
		if kd.Group == "Seats" and kind ~= "Seat1" and not have[kind] then sled:SetAttribute("KitGone_" .. kind, true) end
	end
	-- без переднего сиденья не тронуться: потерянное лежит у саней погнутым
	if not seat and not keep then spare({ Id = "Seat1", W = D.BrokenWear, Q = D.BrokenQ }) end
	sled:SetAttribute("Built", sled:GetAttribute("KitIn_Seat1") == true) -- остальное вокруг старта искать нечего
	SledLook.bendAll(sled)
	poseSled(sled)
end
-- новые сани вместо пропавших (RunManager): голый корпус получает записанные детали прямо на дороге
local again = Instance.new("BindableFunction"); again.Name = "RebuildSled"; again.Parent = script
again.OnInvoke = function(list: {any}): boolean
	local sled, by, t0 = RunState.sled(), nil :: Player?, os.clock()
	while sled and sled.Parent and os.clock() - t0 < 25 do
		by = nil
		for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") and rootOf(q) then by = q end end
		if by and sled:FindFirstChild("Look") then break end
		task.wait(0.2)
	end
	local base = sled and sled.PrimaryPart
	if not sled or not sled.Parent or not base or not by then return false end
	for group in K.Groups do SledLook.setKit(sled, group, false) end
	watchPose(sled); watchLook(sled)
	quiet = true
	local ok, err = pcall(fitSled, by, sled, base, list, true)
	quiet = false
	if not ok then warn("[Parts] rebuild: " .. tostring(err)) end
	sled:SetAttribute("KitLaid", true)
	paintKit(sled)
	return ok
end
local fit = Instance.new("BindableFunction"); fit.Name = "FitSled"; fit.Parent = script
fit.OnInvoke = function(p: Player, list: {any}): boolean
	-- набор раскладывает startKit, когда построен участок: собираем после него, иначе он всё снимет
	local total, t0, calm = 0, os.clock(), 0
	for _ in K.Items do total += 1 end
	-- первый мог уже выйти, а остальные ждут сани
	local function builder(): Player?
		if p.Parent == Players and rootOf(p) then return p end
		for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") and rootOf(q) then return q end end
		return nil
	end
	while calm < 4 do
		-- все вышли, а сервер ещё не закрылся: ждём вернувшегося, иначе он получил бы голые сани и запись без деталей
		if #Players:GetPlayers() == 0 then t0 = os.clock(); calm = 0; task.wait(0.5) continue end
		if os.clock() - t0 > 90 then break end
		task.wait(0.25)
		local sled, n = RunState.sled(), 0
		for kind in K.Items do if sled and sled:GetAttribute("KitIn_" .. kind) then n += 1 end end
		for m in loose do if m.Parent and m:GetAttribute("KitPart") then n += 1 end end
		calm = if n >= total and builder() then calm + 1 else 0
	end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local by = builder()
	if not sled or not base or not by then return false end
	quiet = true
	local ok, err = pcall(fitSled, by, sled, base, list)
	quiet = false
	if not ok then warn("[Parts] fit: " .. tostring(err)) end
	return ok
end

-- магазин в лагере (PartsShopService): одна купленная штука — в руки, а если они заняты, на снег рядом
local api = Instance.new("BindableFunction"); api.Name = "GivePart"; api.Parent = script
-- mount: сразу на сани, если они недалеко; что стояло на этом месте, ложится рядом (упряжка из деревни)
api.OnInvoke = function(p: Player, id: string, mount: boolean?): (boolean, string)
	local root = standing(p)
	if not root then return false, "Stand up first" end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if mount and sled and base and (base.Position - root.Position).Magnitude < 320 then
		local slot = partDef(id).Slot
		if sled:GetAttribute("Slot_" .. slot) then
			local old, st = SledLook.remove(sled, slot)
			if old then keepState(spawnLoose(old, base.Position + base.CFrame.RightVector * 10, workspace.Track, 0, SledLook.looksBent(st and st.Wear, st and st.Q)), st) end
		end
		if mountPart(p, id, { Wear = 100 }) then return true, "mounted" end
	end
	local m = spawnLoose(id, root.Position + root.CFrame.LookVector * 4, workspace.Track, 0)
	if not m then return false, "Try again" end
	if carried[p] then return true, "It is on the snow next to you" end
	takePart(p, m)
	return true, "It is in your hands: put it on the sled"
end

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
			if m:GetAttribute("Strapped") then
				setPrompts(m, base ~= nil and base.AssemblyLinearVelocity.Magnitude < 4, false)
			elseif primary and base then
				-- «Attach» — только с деталью в руках и рядом с санями, с любой стороны
				local near = false
				local cp = carrierId and Players:GetPlayerByUserId(carrierId)
				local r = cp and rootOf(cp)
				if cp and r then
					near = toPlace(base, m, r.Position) <= L.InstallReach
					if near then installSpot(cp, base) end
				end
				setPrompts(m, carrierId == nil, near)
			elseif primary then
				setPrompts(m, carrierId == nil, false)
			end
		end
	end
end)
