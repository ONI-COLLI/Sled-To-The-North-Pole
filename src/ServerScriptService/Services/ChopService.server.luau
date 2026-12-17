--!strict
-- M7: рубка деревьев на обочине. Топор в руках, 4–6 ударов, полено Firewood
-- как физический предмет (тег Prop, ItemId = Firewood).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local S = Config.OnFoot
if not S or not S.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local lastSection: any = nil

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

local function hasAxe(p: Player): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model")
			and m:GetAttribute("ItemId") == "Axe"
			and m:GetAttribute("Holder") == p.UserId
			and m:IsDescendantOf(workspace)
		then
			return true
		end
	end
	return false
end

-- просит PropService создать настоящее полено из Models.Gear.Items
local function spawnFirewoodMarker(pos: Vector3)
	local g = Instance.new("Part")
	g.Name = "PropSpawn"
	g.Anchored = true; g.Transparency = 1; g.Size = Vector3.one
	g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	g.CFrame = CFrame.new(pos)
	g:SetAttribute("ItemId", "Firewood")
	g:SetAttribute("Pop", true)
	g.Parent = workspace.Track
	CollectionService:AddTag(g, "PropSpawn")
end

local function distanceToLine(spine: {{pos: Vector3, dist: number}}, pos: Vector3): number
	local px, pz = pos.X, pos.Z
	local best = math.huge
	if #spine == 1 then
		return math.sqrt((spine[1].pos.X - px) ^ 2 + (spine[1].pos.Z - pz) ^ 2)
	end
	for i = 1, #spine - 1 do
		local a, b = spine[i].pos, spine[i + 1].pos
		local abx, abz = b.X - a.X, b.Z - a.Z
		local len2 = abx * abx + abz * abz
		local t = if len2 > 0 then math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / len2, 0, 1) else 0
		local dx, dz = a.X + abx * t - px, a.Z + abz * t - pz
		local d = dx * dx + dz * dz
		if d < best then best = d end
	end
	return math.sqrt(best)
end

local function nearRoad(pos: Vector3): boolean
	local sec = RunState.section
	if not sec or not sec.spine then return true end
	local best = distanceToLine(sec.spine, pos)
	for _, side in sec.sideRoads or {} do best = math.min(best, distanceToLine(side, pos)) end
	return best <= S.ShoulderDistance + 15
end

local function setupTree(m: Model)
	if m:GetAttribute("ChopSet") then return end
	if not table.find(S.TreeNames, m.Name) then return end
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if #parts == 0 then return end
	local host = m:FindFirstChild("Bark", true) :: BasePart?
	if not host or not host:IsA("BasePart") then host = parts[1] end
	if not nearRoad(host.Position) then return end
	m:SetAttribute("ChopSet", true)
	local hp = math.random(S.ChopHits[1], S.ChopHits[2])
	m:SetAttribute("ChopHP", hp)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ChopPrompt"
	prompt.ActionText = "Chop"
	prompt.ObjectText = "Tree"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = S.ChopRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	prompt.Triggered:Connect(function(p: Player)
		local char = p.Character
		local root = rootOf(p)
		if not char or not root or char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then return end
		if not hasAxe(p) then
			notify(p, "Need a 🪓 Axe to chop trees", "warn")
			return
		end
		if (host.Position - root.Position).Magnitude > S.ChopRange + 4 then return end
		local left = ((m:GetAttribute("ChopHP") :: number?) or 1) - 1
		if left > 0 then
			m:SetAttribute("ChopHP", left)
			Remotes.WolfAlert:FireAllClients("hit", root.Position)
			notify(p, ("🪓 %d more hits"):format(left))
			return
		end
		prompt.Enabled = false
		local bbcf, size = m:GetBoundingBox()
		local ground = Vector3.new(bbcf.Position.X, bbcf.Position.Y - size.Y / 2, bbcf.Position.Z)
		m:Destroy()
		spawnFirewoodMarker(ground + Vector3.new(0, 0.5, 0))
		notifyAll(p.DisplayName .. " chopped a tree! Free 🔥 firewood", "good")
	end)
end

local function scanSection()
	local stage = RunState.get("Stage")
	local folder = workspace.Track:FindFirstChild("Section_" .. tostring(stage))
	if not folder then return end
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") then setupTree(d) end
	end
end

RunService.Heartbeat:Connect(function()
	local sec = RunState.section
	if sec ~= lastSection then
		lastSection = sec
		if sec then task.delay(1.5, scanSection) end
	end
end)

RunState.RunReset.Event:Connect(function()
	lastSection = nil
end)
