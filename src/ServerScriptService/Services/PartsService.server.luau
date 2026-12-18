--!strict
-- M9: запчасти на дороге. Спавн у обочины, подбор, перенос, установка через
-- SledLook.install, замена (старая падает рядом) и отлёт при сильной аварии.
-- Слоты и эффекты — в Config.Parts и SledLook (Opus); этот модуль их не дублирует.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)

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
	-- длинная деталь может лечь поперёк снежного борта: берём самую высокую точку под ней
	local _, size = m:GetBoundingBox()
	local flat = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local y = -math.huge
	local sled = RunState.sled()
	local skip: {Instance} = {m}
	if sled then table.insert(skip, sled) end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	local rp = RaycastParams.new(); rp.FilterDescendantsInstances = skip
	for x = -1, 1 do
		for z = -2, 2 do
			local p = flat * Vector3.new(x * size.X * 0.45, 10, z * size.Z * 0.24)
			local hit = workspace:Raycast(p, Vector3.new(0, -60, 0), rp)
			if hit then y = math.max(y, hit.Position.Y) end
		end
	end
	if y == -math.huge then y = pos.Y end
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

-- Dragging на игроке: несёт тяжёлое один (замедляет OnFootService)
local function tickCarriers()
	for _, p in Players:GetPlayers() do
		local m = carried[p]
		local slow = m ~= nil and isHeavy(m)
		if m and slow then
			local h = helperOf[m]
			if h then
				local hr, r = standing(h), rootOf(p)
				if h.Parent and hr and r and (hr.Position - r.Position).Magnitude <= L.HelpKeep then slow = false
				else helperOf[m] = nil; notify(p, "You carry it alone again", "warn") end
			end
		end
		local v = if slow then true else nil
		if p:GetAttribute("Dragging") ~= v then p:SetAttribute("Dragging", v) end
	end
end

local function setPrompts(m: Model, canTake: boolean, canInstall: boolean)
	local primary = primaryOf(m)
	if not primary then return end
	local take = primary:FindFirstChild("TakePrompt") :: ProximityPrompt?
	local install = installPrompts[m]
	if take then take.Enabled = canTake end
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
	if oldId and oldId ~= id then
		local oldDef = partDef(oldId)
		local oldPos = base.Position + base.CFrame.RightVector * 8 + Vector3.new(0, 0, 2)
		keepState(spawnLoose(oldId, oldPos, workspace.Track, math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z), SledLook.looksBent(oldState.Wear, oldState.Q)), oldState)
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
	for _, d in allParts(m) do
		local c = d:Clone()
		for _, x in c:GetChildren() do if not x:IsA("SpecialMesh") then x:Destroy() end end
		c.CFrame = slot * primary.CFrame:ToObjectSpace(d.CFrame)
		c.Anchored = false; c.Massless = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
		c:SetAttribute("Group", group); c:SetAttribute("Kind", m:GetAttribute("KitPart"))
		c.Parent = folder
		local w = Instance.new("WeldConstraint"); w.Part0 = base; w.Part1 = c; w.Parent = c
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
	showBuilt(sled, base, m, kd.Group)
	sled:SetAttribute("KitIn_" .. kind, true)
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
	-- группа собрана: бруски убираем, возвращаем меш скина и украшение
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
	local ok, reason = mountPart(p, id, { Wear = m:GetAttribute("Wear") :: number?, Fuel = m:GetAttribute("Fuel") :: number?, Q = m:GetAttribute("Q") :: number? })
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

local function dropCarried(p: Player)
	local m = carried[p]
	carried[p] = nil
	if m then helperOf[m] = nil end
	if not m or not m.Parent then return end
	local root = rootOf(p)
	local pos = if root then root.Position else Vector3.zero
	for _, d in allParts(m) do
		local w = d:FindFirstChild("CarryWeld"); if w then w:Destroy() end
		d.Anchored = true; d.CanCollide = true; d.CanTouch = false; d.CanQuery = true; d.Massless = false
	end
	m:SetAttribute("Carrier", nil)
	local ip, prim = installPrompts[m], primaryOf(m)
	if ip and prim then ip.Parent = prim end
	m.Parent = workspace.Track
	local yaw = if root then math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z) else 0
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
	if (primary.Position - root.Position).Magnitude > L.TakeRange + 4 then return end
	if carried[p] then dropCarried(p) end
	m:SetAttribute("Carrier", p.UserId)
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
	local parts = allParts(m)
	for _, d in parts do
		d.Anchored = false; d.CanCollide = false; d.CanTouch = false; d.CanQuery = false; d.Massless = true
	end
	-- несут над головой
	local _, size = m:GetBoundingBox()
	centerAt(m, root.CFrame * CFrame.new(L.CarryOffset + Vector3.new(0, size.Y / 2, 0)))
	for _, d in parts do
		local w = Instance.new("WeldConstraint")
		w.Name = "CarryWeld"; w.Part0 = root; w.Part1 = d; w.Parent = d
	end
	m.Parent = char
	local def = partDef((m:GetAttribute("PartId") :: string?) or "") or {}
	notify(p, ("%s: bring it to the sled, then F"):format(titleOf(m)), "info")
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
		take.Parent = primary
		take.Triggered:Connect(function(p: Player) takePart(p, m) end)

		local install = Instance.new("ProximityPrompt")
		install.Name = "InstallPrompt"; install.ActionText = "Install"; install.ObjectText = title
		install.HoldDuration = 0; install.MaxActivationDistance = L.InstallRange; install.RequiresLineOfSight = false
		install.Enabled = false
		install.KeyboardKeyCode = Enum.KeyCode.F -- E занята: «Take» на запчасти и печка на санях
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
	-- побитая запчасть лежит на снегу погнутой моделью
	local source = (bent and store:FindFirstChild(def.Model .. "Bent")) or store:FindFirstChild(def.Model)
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

-- деталь набора из брусков: та же форма, что runner() и seat() в blender/sled_models.py,
-- цвет и материал — скина этих саней (или украшения той же роли). Меш скина один на обе лыжи
-- и на все сиденья, поэтому по одной детали его не нести.
local function blend(x: number, y: number, z: number): Vector3
	return Vector3.new(x, z - 1.6, y) -- точка генератора Blender (перёд −Y, земля z 0) → оси Base
end

local function lookOf(sled: Model, role: string, decor: string?): (Color3, Enum.Material)
	local dm = decor and sled:FindFirstChild("Decor_" .. decor)
	if dm then
		for _, d in dm:GetDescendants() do
			if d:IsA("BasePart") and ((d:GetAttribute("T0") :: number?) or d.Transparency) < 1 then return d.Color, d.Material end
		end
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
	local col, mat = lookOf(sled, gr.Role, gr.Decor)
	local tc, tm = lookOf(sled, "Trim", nil)
	local function brick(cf: CFrame, size: Vector3, c: Color3?, mt: Enum.Material?, shape: Enum.PartType?, tint: string?): Part
		local d = Instance.new("Part")
		d.Shape = shape or Enum.PartType.Block
		d.Size = size; d.CFrame = base.CFrame * cf
		d.Color = c or col; d.Material = mt or mat
		d:SetAttribute("KitTint", tint or (if c then "Trim" else kd.Group))
		d.TopSurface = Enum.SurfaceType.Smooth; d.BottomSurface = Enum.SurfaceType.Smooth
		d.Parent = m
		return d
	end
	local function bar(p: Vector3, q: Vector3, w: number, t: number, ext: number)
		local dir = (q - p).Unit
		brick(CFrame.fromMatrix((p + q) / 2, Vector3.xAxis, dir:Cross(Vector3.xAxis)), Vector3.new(w, t, (q - p).Magnitude + ext))
	end
	if kd.Shape == "Runner" then
		local x = kd.X
		m.PrimaryPart = brick(CFrame.new(blend(x, 1.85, 0.3)), Vector3.new(0.8, 0.6, 22.7))
		bar(blend(x, 13.1, 0.3), blend(x, 13.9, 0.65), 0.8, 0.6, 0)
		local pts = { {0, 0.3}, {-1.1, 0.5}, {-2.0, 1.15}, {-2.5, 2.0}, {-2.55, 2.9}, {-2.2, 3.6}, {-1.6, 3.85} }
		for i = 1, #pts - 1 do
			bar(blend(x, -9.5 + pts[i][1], pts[i][2]), blend(x, -9.5 + pts[i + 1][1], pts[i + 1][2]), 0.8, 0.5, 0.35)
		end
		brick(CFrame.new(blend(x, -11.0, 3.9)), Vector3.one * 0.84, tc, tm, Enum.PartType.Ball)
	else
		-- сиденье: мягкая подушка с валиком и швами на деревянной раме, у спинки — валик, стойки и пуговицы
		local z = kd.Z
		local WOOD, WM = Color3.fromRGB(92, 60, 38), Enum.Material.WoodPlanks
		local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
		m.PrimaryPart = brick(CFrame.new(0, 0.66, z), Vector3.new(2.5, 0.36, 2.3))
		brick(CFrame.new(0, 0.44, z), Vector3.new(2.7, 0.14, 2.6), WOOD, WM, nil, "Wood")
		brick(CFrame.new(0, 0.68, z - 1.15), Vector3.new(2.5, 0.44, 0.44), nil, nil, CYL)
		for _, sx in {-0.42, 0.42} do brick(CFrame.new(sx, 0.845, z), Vector3.new(0.05, 0.02, 2.2), tc, tm) end
		if kd.Back then
			local back = CFrame.new(0, 1.42, z + 1.3) * CFrame.Angles(0.14, 0, 0)
			brick(back, Vector3.new(2.4, 1.3, 0.3))
			brick(back * CFrame.new(0, 0.66, 0), Vector3.new(2.5, 0.4, 0.4), nil, nil, CYL)
			brick(back * CFrame.new(0, -0.05, 0.2), Vector3.new(2.6, 1.4, 0.12), WOOD, WM, nil, "Wood")
			for _, sx in {-1.3, 1.3} do
				brick(back * CFrame.new(sx, -0.25, 0.08), Vector3.new(0.18, 1.9, 0.22), WOOD, WM, nil, "Wood")
				brick(back * CFrame.new(sx, 0.78, 0.08), Vector3.one * 0.3, tc, tm, BALL)
			end
			for _, sx in {-0.6, 0.6} do
				for _, sy in {-0.25, 0.3} do brick(back * CFrame.new(sx, sy, -0.16), Vector3.one * 0.14, tc, tm, BALL) end
			end
		end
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
	-- детали раскиданы вокруг старта: их ищут по округе (как в The Long Drive)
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
		spawnKit(sled, kind)
	end
	for group in K.Groups do SledLook.setKit(sled, group, false) end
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
	local id = pickPart(g:GetAttribute("Prefer") :: string?)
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
	for k = 1, L.SpawnPerSection do
		local id = pickPart()
		if not id then return end
		local idx = math.clamp(math.floor(#sec.spine * (0.3 + 0.2 * (k - 1))), 1, #sec.spine - 1)
		local a, b = sec.spine[idx], sec.spine[idx + 1]
		local dir = Vector3.new(b.pos.X - a.pos.X, 0, b.pos.Z - a.pos.Z)
		if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, -1) else dir = dir.Unit end
		local perp = Vector3.new(-dir.Z, 0, dir.X)
		local side = if (stage + k) % 2 == 0 then 1 else -1
		local pos = a.pos + perp * side * (half + L.SideOffset)
		local yaw = math.atan2(-dir.X, -dir.Z)
		spawnLoose(id, pos, parent, yaw)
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
	local q = (sled:GetAttribute("KitQ_" .. name) :: number?) or 1
	local hp = (sled:GetAttribute("KitHP_" .. name) :: number?) or 100
	if q < 1 and kd.Group == "Runners" then
		sled:SetAttribute("SpeedMul", ((sled:GetAttribute("SpeedMul") :: number?) or 1) / D.RunnerSlow)
	end
	local whole = sled:GetAttribute("Kit_" .. kd.Group) ~= false
	sled:SetAttribute("KitIn_" .. name, nil)
	sled:SetAttribute("KitHP_" .. name, nil); sled:SetAttribute("KitQ_" .. name, nil); sled:SetAttribute("Knock_" .. name, nil)
	sled:SetAttribute("Built", false)
	-- группа больше не целая: меш скина прячем, оставшиеся детали показываем брусками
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
	if kd.Group == "Seats" then
		-- без сиденья не усидеть
		for _, s in sled:GetDescendants() do
			if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then s.Occupant.Sit = false end
		end
	end
	if broken then
		q = math.max(D.MinQ, q * D.BrokenQ)
		hp = D.BrokenWear
	end
	local m = spawnKit(sled, name, pos)
	if m then keepState(m, { Wear = hp, Q = q }) end
	partSound(if broken then "break" else "off", pos, kd.Group == "Runners")
	notifyAll(if kd.Group == "Runners" then ("💥 The %s came off! The sled won't go without it: put it back (F)"):format(string.lower(kd.Title))
		else ("💥 The %s came off! Put it back (F) to sit again"):format(string.lower(kd.Title)), "warn")
end)

-- для проверок из Studio: workspace:SetAttribute("DebugSled", "build") ставит все детали набора,
-- "hit 30" бьёт сани на 30 (деталь гнётся или отлетает)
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
