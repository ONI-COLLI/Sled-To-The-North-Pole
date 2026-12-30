--!strict
-- Призрак выбывшего. Жизни кончились, но друзья ещё едут: рядом с ними летает снежный призрак игрока.
-- Это отдельная фигура в workspace.Ghosts, а не персонаж (p.Character остаётся nil): поэтому его не видят звери, не берёт холод,
-- он не считается живым и ничего не может взять или сломать. Летает сам игрок — физика фигуры у него (Spectate), как она выглядит у всех — GhostFX.
-- Призрак умеет две вещи: греть друга дыханием и распугивать зверей. Аптечка в руках друга возвращает его в игру.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local G = Config.Ghost

local folder = Instance.new("Folder"); folder.Name = "Ghosts"; folder.Parent = workspace
local remote = Instance.new("RemoteEvent"); remote.Name = "Ghost"; remote.Parent = Remotes

local ICE, PALE, EYE = Color3.fromRGB(92, 158, 240), Color3.fromRGB(150, 200, 255), Color3.fromRGB(24, 38, 78)
local THIN = { Hand = 0.4, LowerLeg = 0.6, UpperLeg = 0.42, Foot = 0.82 } -- ноги тают к низу

local function notify(p: Player, text: string, kind: string) Remotes.Notify:FireClient(p, text, kind) end
local function playing(q: Player): boolean return q.Parent == Players and not q:GetAttribute("InLobby") and not RunState.isOut(q) end
local function rootOf(q: Player?): BasePart?
	local c = q and q.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") and hum and hum.Health > 0 then r else nil
end
local function friendOf(p: Player): Player?
	local id = p:GetAttribute("Watching")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

---------------------------------------------------------------- фигура: тело игрока без человека внутри
local function build(p: Player): Model?
	local ok, m = pcall(function() return Players:CreateHumanoidModelFromDescriptionAsync(RunState.lookOf(p), Enum.HumanoidRigType.R15) end)
	if not ok or not m then
		ok, m = pcall(function() return Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15) end)
		if not ok or not m then warn("[GhostService] " .. p.Name .. ": " .. tostring(m)) return nil end
	end
	local g = Instance.new("Model"); g.Name = "Ghost_" .. p.UserId
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then m:Destroy() return nil end
	-- суставы становятся сварками с тем же именем: их качает GhostFX
	local welds: {Weld} = {}
	local function weld(name: string, a: BasePart, b: BasePart, ca: CFrame, cb: CFrame)
		local w = Instance.new("Weld"); w.Name = name; w.Part0 = a; w.Part1 = b; w.C0 = ca; w.C1 = cb
		table.insert(welds, w)
	end
	for _, j in m:GetDescendants() do
		if j:IsA("AnimationConstraint") then
			local a, b = j.Attachment0, j.Attachment1
			if a and b and a.Parent and b.Parent then weld(j.Name, a.Parent :: BasePart, b.Parent :: BasePart, a.CFrame, b.CFrame) end
		elseif j:IsA("Motor6D") and j.Part0 and j.Part1 then weld(j.Name, j.Part0, j.Part1, j.C0, j.C1)
		elseif j:IsA("Accessory") then
			-- шапка, причёска, крылья: место — по точке крепления с тем же именем
			local h = j:FindFirstChildWhichIsA("BasePart")
			local at = h and h:FindFirstChildOfClass("Attachment")
			local to: Attachment? = nil
			if at then
				for _, x in m:GetDescendants() do
					if x:IsA("Attachment") and x.Name == at.Name and x.Parent and x.Parent.Parent == m then to = x break end
				end
			end
			if h and at and to then weld("Wear", to.Parent :: BasePart, h, to.CFrame, at.CFrame) end
		end
	end
	local worn: {[BasePart]: boolean} = { [root] = true }
	for _, w in welds do worn[w.Part1 :: BasePart] = true end
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or not worn[d] then continue end
		d.Parent = g
		for _, x in d:GetChildren() do if not x:IsA("SpecialMesh") then x:Destroy() elseif x.TextureId ~= "" then x.TextureId = "" end end
		if d:IsA("MeshPart") then d.TextureID = "" end
		d.Material = Enum.Material.SmoothPlastic
		d.Color = if d.Name == "Head" then PALE else ICE
		local t = 0.26
		for k, v in THIN do if d.Name:find(k, 1, true) then t = v end end
		d.Transparency = if d == root then 1 else t
		d.Anchored = false; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.CastShadow = false; d.Massless = d ~= root
	end
	for _, w in welds do if (w.Part0 :: BasePart).Parent == g and (w.Part1 :: BasePart).Parent == g then w.Parent = w.Part1 end end
	m:Destroy()
	-- глаза
	local head = g:FindFirstChild("Head") :: BasePart?
	if head then
		for _, x in { -0.22, 0.22 } do
			local e = Instance.new("Part"); e.Name = "Eye"; e.Size = Vector3.new(0.2, 0.32, 0.1); e.Color = EYE; e.Material = Enum.Material.SmoothPlastic
			e.CanCollide = false; e.CanQuery = false; e.CanTouch = false; e.CastShadow = false; e.Massless = true
			local s = Instance.new("SpecialMesh"); s.MeshType = Enum.MeshType.Sphere; s.Parent = e
			local w = Instance.new("Weld"); w.Name = "Eye"; w.Part0 = head; w.Part1 = e; w.C0 = CFrame.new(x, 0.08, -head.Size.Z * 0.47); w.Parent = e
			e.Parent = g
		end
	end
	-- светлый край: на белом снегу голубое тело без него теряется
	local rim = Instance.new("Highlight"); rim.Name = "Rim"; rim.FillColor = Color3.fromRGB(120, 185, 255); rim.FillTransparency = 0.8
	rim.OutlineColor = Color3.fromRGB(225, 242, 255); rim.OutlineTransparency = 0.15; rim.DepthMode = Enum.HighlightDepthMode.Occluded; rim.Parent = g
	-- светлый край: на белом снегу голубое тело без него теряется
	local rim = Instance.new("Highlight"); rim.Name = "Rim"; rim.FillColor = Color3.fromRGB(120, 185, 255); rim.FillTransparency = 0.8
	rim.OutlineColor = Color3.fromRGB(225, 242, 255); rim.OutlineTransparency = 0.15; rim.DepthMode = Enum.HighlightDepthMode.Occluded; rim.Parent = g
	local light = Instance.new("PointLight"); light.Color = Color3.fromRGB(150, 200, 255); light.Range = 18; light.Brightness = 1.1; light.Parent = root
	-- полёт: скорость и поворот задаёт клиент-хозяин
	local fly = Instance.new("Attachment"); fly.Name = "Fly"; fly.Parent = root
	local v = Instance.new("LinearVelocity"); v.Attachment0 = fly; v.RelativeTo = Enum.ActuatorRelativeTo.World; v.ForceLimitsEnabled = false; v.VectorVelocity = Vector3.zero; v.Parent = root
	local o = Instance.new("AlignOrientation"); o.Mode = Enum.OrientationAlignmentMode.OneAttachment; o.Attachment0 = fly; o.MaxTorque = 1e7; o.Responsiveness = 14; o.Parent = root
	g.PrimaryPart = root
	return g
end

---------------------------------------------------------------- вернуть аптечкой: подсказка на призраке, на кого смотрят — решает Interact
local function heldKit(helper: Player): Model?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m:GetAttribute("Holder") == helper.UserId and m:IsDescendantOf(workspace) then
			local def = Config.Cargo.Items[m:GetAttribute("ItemId") :: string]
			if def and def.Medkit then return m end
		end
	end
	return nil
end
-- где встать вернувшемуся: рядом с помощником, где под ногами твёрдо и между ними нет стены. Негде — на его же месте
local solid = RaycastParams.new(); solid.FilterType = Enum.RaycastFilterType.Exclude; solid.RespectCanCollide = true
local function standBy(root: BasePart): CFrame
	local skip: {Instance} = { folder }
	for _, q in Players:GetPlayers() do if q.Character then table.insert(skip, q.Character) end end
	solid.FilterDescendantsInstances = skip
	for _, o in { Vector3.new(0, 0, 4), Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, -4) } do
		local to = root.CFrame:VectorToWorldSpace(o)
		if workspace:Raycast(root.Position, to * 1.4, solid) then continue end
		if workspace:Raycast(root.Position + to, Vector3.new(0, -5, 0), solid) then return root.CFrame + to + Vector3.yAxis * 0.5 end
	end
	return root.CFrame + Vector3.yAxis * 0.5
end
local function addPrompt(p: Player, g: Model)
	local spot = Instance.new("Attachment"); spot.Name = "AidSpot"; spot.Parent = g.PrimaryPart
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "RevivePrompt"; pr.ActionText = "Bring back"; pr.ObjectText = p.DisplayName
	pr.HoldDuration = Config.Run.ReviveTime; pr.MaxActivationDistance = Config.Warmth.AidRange; pr.RequiresLineOfSight = false
	pr.Parent = spot
	pr.Triggered:Connect(function(helper: Player)
		local hc, root = helper.Character, rootOf(helper)
		if g.Parent ~= folder or not RunState.isOut(p) or not playing(helper) or not hc or not root or hc:GetAttribute("Frozen") then return end
		local kit = heldKit(helper)
		if not kit then notify(helper, "Hold a medkit to bring a friend back", "warn") return end
		if not RunState.TakeProp:Invoke(kit) then return end
		kit:Destroy()
		-- пеший друг — тело появится рядом с ним; едет или на ходу — у саней
		local hum = hc:FindFirstChildOfClass("Humanoid")
		local at = if hum and not hum.SeatPart and hum.FloorMaterial ~= Enum.Material.Air then standBy(root) else nil
		local pos = (g.PrimaryPart :: BasePart).Position
		RunState.reviveOne(p, at)
		remote:FireAllClients("revive", pos)
		Remotes.Notify:FireAllClients(("%s brought %s back to life"):format(helper.DisplayName, p.DisplayName), "good")
	end)
end

---------------------------------------------------------------- поставить, вернуть потерявшегося, убрать
local making: {[Player]: boolean} = {}
local function near(focus: BasePart): CFrame
	return CFrame.new(focus.Position + focus.CFrame:VectorToWorldSpace(Vector3.new(5, 0, 5)) * Vector3.new(1, 0, 1) + Vector3.yAxis * 6) * CFrame.Angles(0, select(2, focus.CFrame:ToOrientation()), 0)
end
local function wanted(p: Player): boolean
	return p.Parent == Players and p:GetAttribute("Spectating") == true and not p:GetAttribute("InLobby") and p.Character == nil
end
local function make(p: Player)
	if making[p] then return end
	making[p] = true
	local g = build(p)
	making[p] = nil
	local focus = p.ReplicationFocus :: BasePart?
	if not g then return end
	if not wanted(p) or not focus then g:Destroy() return end
	g:SetAttribute("Owner", p.UserId); g:SetAttribute("Title", p.DisplayName)
	addPrompt(p, g)
	g:PivotTo(near(focus))
	g.Parent = folder
	local root = g.PrimaryPart :: BasePart
	pcall(function() root:SetNetworkOwner(p) end)
	p:SetAttribute("GhostWarmAt", 0); p:SetAttribute("GhostScareAt", workspace:GetServerTimeNow() + 5)
end
local function ghostOf(p: Player): Model? return folder:FindFirstChild("Ghost_" .. p.UserId) :: Model? end
Players.PlayerRemoving:Connect(function(p)
	making[p] = nil
	local g = ghostOf(p)
	if g then g:Destroy() end
end)

---------------------------------------------------------------- что умеет
remote.OnServerEvent:Connect(function(p: Player, what: any)
	local g = ghostOf(p)
	local root = g and g.PrimaryPart
	if not root or not wanted(p) then return end
	local now = workspace:GetServerTimeNow()
	if what == "warm" then
		if ((p:GetAttribute("GhostWarmAt") :: number?) or 0) > now then return end
		local best: Player?, bestD = nil, G.WarmRange
		for _, q in Players:GetPlayers() do
			local r = if playing(q) then rootOf(q) else nil
			local d = if r then (r.Position - root.Position).Magnitude else math.huge
			-- выбирает того, за кем летит, если он рядом
			if q == friendOf(p) then d -= 6 end
			if d < bestD then best, bestD = q, d end
		end
		local r = rootOf(best)
		if not best or not r then notify(p, "Fly closer to a friend", "warn") return end
		if (best.Character :: Model):GetAttribute("Frozen") then notify(p, "A ghost can't melt the ice. A living friend can", "warn") return end
		p:SetAttribute("GhostWarmAt", now + G.WarmEvery)
		if RunState.get("Hot") then
			best:SetAttribute("Heat", math.max(0, ((best:GetAttribute("Heat") :: number?) or 0) - G.Warm))
			notify(best, p.DisplayName .. " cools you down", "good")
		else
			best:SetAttribute("Warmth", math.min(Config.Warmth.Max, ((best:GetAttribute("Warmth") :: number?) or 0) + G.Warm))
			notify(best, ("%s warms you: +%d"):format(p.DisplayName, G.Warm), "good")
		end
		remote:FireAllClients("warm", p.UserId, best.UserId, RunState.get("Hot") == true)
	elseif what == "scare" then
		if ((p:GetAttribute("GhostScareAt") :: number?) or 0) > now then return end
		p:SetAttribute("GhostScareAt", now + G.ScareEvery)
		remote:FireAllClients("scare", p.UserId)
		task.wait(0.25)
		if root.Parent then RunState.Scare:Fire(root.Position, G.ScareRadius, G.ScareTime) end
	end
end)

while true do
	task.wait(0.25)
	for _, p in Players:GetPlayers() do
		local g = ghostOf(p)
		if not wanted(p) then
			if g then g:Destroy() end
			continue
		end
		local focus = p.ReplicationFocus :: BasePart?
		if not focus or not focus:IsDescendantOf(workspace) then continue end
		local root = g and g.PrimaryPart
		if g and not root then g:Destroy(); g = nil end
		if not g then
			local any = false
			for _, q in Players:GetPlayers() do if q ~= p and playing(q) then any = true end end
			if any then task.spawn(make, p) end
		elseif root then
			local d = (root.Position - focus.Position).Magnitude
			if d ~= d or d > G.Leash * 3 then g:PivotTo(near(focus)) end
		end
	end
end
