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
local helpPrompts: {[Model]: ProximityPrompt} = {}
local helpers: {[Model]: {[Player]: boolean}} = {}
local helpedBy: {[Player]: Model} = {}
local lastSection: any = nil
local spawnClock = 0

local function notify(p: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(p, text, kind or "info")
end

local function notifyAll(text: string, kind: string?)
	Remotes.Notify:FireAllClients(text, kind or "good")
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

local function isHeavy(m: Model): boolean
	local id = m:GetAttribute("PartId") :: string?
	return id ~= nil and (L.Heavy :: {[string]: boolean})[id] == true
end

local function refreshDragging(p: Player, m: Model)
	if not isHeavy(m) then p:SetAttribute("Dragging", nil); return end
	local hs = helpers[m]
	p:SetAttribute("Dragging", hs == nil or next(hs) == nil)
end

local function clearHelpers(m: Model)
	local hs = helpers[m]
	if not hs then return end
	for h in hs do
		helpedBy[h] = nil
		h:SetAttribute("Helping", nil)
	end
	helpers[m] = nil
end

local function stopHelping(h: Player)
	local m = helpedBy[h]
	if not m then return end
	helpedBy[h] = nil
	h:SetAttribute("Helping", nil)
	local hs = helpers[m]
	if hs then
		hs[h] = nil
		if next(hs) == nil then helpers[m] = nil end
	end
	local cid = m:GetAttribute("Carrier") :: number?
	local cp = if cid then Players:GetPlayerByUserId(cid) else nil
	if cp then refreshDragging(cp, m) end
end

local function helpCarry(h: Player, m: Model)
	local cid = m:GetAttribute("Carrier") :: number?
	if not cid or h.UserId == cid or not isHeavy(m) then return end
	local carrier = Players:GetPlayerByUserId(cid)
	local cr = carrier and rootOf(carrier)
	local hr = rootOf(h)
	if not cr or not hr or (cr.Position - hr.Position).Magnitude > 14 then return end
	if helpedBy[h] and helpedBy[h] ~= m then stopHelping(h) end
	local hs = helpers[m]
	if not hs then hs = {}; helpers[m] = hs end
	hs[h] = true
	helpedBy[h] = m
	h:SetAttribute("Helping", true)
	if carrier then refreshDragging(carrier, m) end
	notifyAll(("%s helps carry %s"):format(h.DisplayName, (partDef(m:GetAttribute("PartId") :: string) or {}).Title or "part"), "info")
end

local function setPrompts(m: Model, canTake: boolean, canInstall: boolean)
	local primary = primaryOf(m)
	if not primary then return end
	local take = primary:FindFirstChild("TakePrompt") :: ProximityPrompt?
	local install = installPrompts[m]
	local help = helpPrompts[m]
	if take then take.Enabled = canTake end
	if install then install.Enabled = canInstall end
	if help then help.Enabled = m:GetAttribute("Carrier") ~= nil and isHeavy(m) end
end

local spawnLoose: (string, Vector3, Instance, number) -> Model?
-- снятая деталь помнит свой износ и топливо в баке
local function keepState(m: Model?, state: SledLook.State?)
	if m and state then m:SetAttribute("Wear", state.Wear); m:SetAttribute("Fuel", state.Fuel) end
end

local function installPart(p: Player, m: Model)
	local id = m:GetAttribute("PartId") :: string?
	if not id then return end
	local def = partDef(id)
	if not def then return end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local root = rootOf(p)
	local primary = primaryOf(m)
	if not sled or not base or not root or not primary then return end
	if (primary.Position - base.Position).Magnitude > L.InstallRange + 4 then
		notify(p, "Bring it closer to the sled", "warn")
		return
	end
	local oldId = sled:GetAttribute("Slot_" .. def.Slot) :: string?
	local oldState: SledLook.State = { Wear = sled:GetAttribute("Wear_" .. def.Slot) :: number?, Fuel = if def.Slot == "Engine" then sled:GetAttribute("Fuel") :: number? else nil }
	local ok, reason = SledLook.install(sled, id, { Wear = m:GetAttribute("Wear") :: number?, Fuel = m:GetAttribute("Fuel") :: number? })
	if not ok then
		notify(p, reason, "warn")
		return
	end
	clearHelpers(m)
	for cp, cm in carried do
		if cm == m then
			carried[cp] = nil
			cp:SetAttribute("Dragging", nil)
		end
	end
	loose[m] = nil
	m:Destroy()
	if oldId and oldId ~= id then
		local oldDef = partDef(oldId)
		local oldPos = base.Position + base.CFrame.RightVector * 8 + Vector3.new(0, 0, 2)
		keepState(spawnLoose(oldId, oldPos, workspace.Track, math.atan2(-base.CFrame.LookVector.X, -base.CFrame.LookVector.Z)), oldState)
		if oldDef then notifyAll(("%s swapped %s for %s; %s is on the snow"):format(p.DisplayName, oldDef.Title, def.Title, oldDef.Title), "good") end
	else
		notifyAll(("%s installed %s"):format(p.DisplayName, def.Title), "good")
		if def.Text then notifyAll(def.Icon .. " " .. def.Text, "good") end
	end
end

local function dropCarried(p: Player)
	local m = carried[p]
	carried[p] = nil
	if m then clearHelpers(m) end
	p:SetAttribute("Dragging", nil)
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
	setPrompts(m, false, false)
	local ip, sled = installPrompts[m], RunState.sled()
	if ip and sled and sled.PrimaryPart then ip.Parent = sled.PrimaryPart end
	local pid = m:GetAttribute("PartId") :: string?
	local heavy = pid ~= nil and (L.Heavy :: {[string]: boolean})[pid] == true
	refreshDragging(p, m)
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
	local def = partDef(m:GetAttribute("PartId") :: string) or {}
	notify(p, ("%s: bring it to the sled"):format(def.Title or "Sled part"), "info")
	if def.Text then notify(p, def.Icon .. " " .. def.Text, "info") end
end

spawnLoose = function(id: string, pos: Vector3, parent: Instance, yaw: number): Model?
	local def = partDef(id)
	if not def then return nil end
	local source = store:FindFirstChild(def.Model)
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
	local primary = primaryOf(m)
	if primary then
		local take = Instance.new("ProximityPrompt")
		take.Name = "TakePrompt"; take.ActionText = "Take"; take.ObjectText = def.Title
		take.HoldDuration = 0; take.MaxActivationDistance = L.TakeRange; take.RequiresLineOfSight = false
		take.Parent = primary
		take.Triggered:Connect(function(p: Player) takePart(p, m) end)

		local install = Instance.new("ProximityPrompt")
		install.Name = "InstallPrompt"; install.ActionText = "Install"; install.ObjectText = def.Title
		install.HoldDuration = 0; install.MaxActivationDistance = L.InstallRange; install.RequiresLineOfSight = false
		install.Enabled = false
		install.KeyboardKeyCode = Enum.KeyCode.F -- E занята: «Take» на запчасти и печка на санях
		install.Parent = primary
		installPrompts[m] = install
		install.Triggered:Connect(function(p: Player) installPart(p, m) end)

		local help = Instance.new("ProximityPrompt")
		help.Name = "HelpPrompt"; help.ActionText = "Help carry"; help.ObjectText = def.Title
		help.HoldDuration = 0; help.MaxActivationDistance = 14; help.RequiresLineOfSight = false
		help.Enabled = false
		help.Parent = primary
		helpPrompts[m] = help
		help.Triggered:Connect(function(h: Player) helpCarry(h, m) end)
	end
	CollectionService:AddTag(m, "SledPartLoose")
	loose[m] = true
	m.Destroying:Connect(function()
		loose[m] = nil
		clearHelpers(m)
		local ip = installPrompts[m]
		installPrompts[m] = nil
		if ip then ip:Destroy() end
		local hp = helpPrompts[m]
		helpPrompts[m] = nil
		if hp then hp:Destroy() end
		for p, cm in carried do
			if cm == m then
				carried[p] = nil
				p:SetAttribute("Dragging", nil)
			end
		end
	end)
	return m
end

-- какую деталь положить: ту, которой нет на санях и которых рядом лежит меньше; nil — всё уже стоит
-- prefer: сначала эта (мотор у заправки), если её ещё нет
local function pickPart(prefer: string?): string?
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local count: {[string]: number} = {}
	for m in loose do
		local prim = primaryOf(m)
		if prim and (not base or (prim.Position - base.Position).Magnitude < 4000) then
			local id = m:GetAttribute("PartId") :: string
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

RunState.SledCrashed.Event:Connect(function(impact: number)
	if impact < L.CrashMinImpact then return end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if not sled or not base then return end
	local installed = SledLook.installed(sled)
	local slots: {string} = {}
	for slot, partId in installed do
		-- полозья, купленные на верстаке, не отлетают: иначе улучшение пропало бы до конца забега
		if not (partId == "RunnersSteel" and RunState.get("Up_Runners") == true) then table.insert(slots, slot) end
	end
	if #slots == 0 then return end
	local slot = slots[math.random(1, #slots)]
	local id, state = SledLook.remove(sled, slot)
	if not id then return end
	local def = partDef(id)
	local right = base.CFrame.RightVector * (if math.random() < 0.5 then 8 else -8)
	keepState(spawnLoose(id, base.Position + right + base.CFrame.LookVector * 4, workspace.Track, math.random() * 6.28), state)
	if def then notifyAll("💥 A part flew off: " .. def.Title .. "! Pick it up", "warn") end
end)

RunState.RunReset.Event:Connect(function()
	local carriedList = {}
	for p, m in carried do table.insert(carriedList, m); carried[p] = nil end
	for _, m in carriedList do if m.Parent then m:Destroy() end end
	local looseList = {}
	for m in loose do table.insert(looseList, m) end
	for _, m in looseList do if m.Parent then m:Destroy() end end
	table.clear(carried)
	table.clear(loose)
	table.clear(helpers)
	table.clear(helpedBy)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Dragging", nil)
		p:SetAttribute("Helping", nil)
	end
	lastSection = nil
end)

Players.PlayerRemoving:Connect(function(p)
	stopHelping(p)
	dropCarried(p)
end)

RunService.Heartbeat:Connect(function(dt)
	local sec = RunState.section
	if sec ~= lastSection then
		lastSection = sec
		if sec then task.delay(1.5, spawnForSection, sec) end
	end

	spawnClock += dt
	if spawnClock >= 0.25 then
		spawnClock = 0
		local sled = RunState.sled()
		local base = sled and sled.PrimaryPart
		local helperModels = {}
		for m in helpers do table.insert(helperModels, m) end
		for _, m in helperModels do
			local hs = helpers[m]
			if not hs then continue end
			local cid = m:GetAttribute("Carrier") :: number?
			local cp = if cid then Players:GetPlayerByUserId(cid) else nil
			local cr = cp and rootOf(cp)
			local far: {Player} = {}
			for h in hs do
				local hr = rootOf(h)
				if not cr or not hr or (cr.Position - hr.Position).Magnitude > 22 then table.insert(far, h) end
			end
			for _, h in far do stopHelping(h) end
		end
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
			if primary and base then
				local near = (primary.Position - base.Position).Magnitude <= L.InstallRange
				setPrompts(m, carrierId == nil, near)
			elseif primary then
				setPrompts(m, carrierId == nil, false)
			end
		end
	end
end)

-- M9: другие серверные модули (например, магазин) могут положить запчасть рядом с санями.
local api = Instance.new("BindableFunction")
api.Name = "SledPartsApi"
api.Parent = ServerStorage
api.OnInvoke = function(action: any, id: any, pos: any, parent: any, yaw: any)
	if action == "spawn" and type(id) == "string" and typeof(pos) == "Vector3" and typeof(parent) == "Instance" then
		return spawnLoose(id, pos, parent, if type(yaw) == "number" then yaw else 0)
	end
	return nil
end
