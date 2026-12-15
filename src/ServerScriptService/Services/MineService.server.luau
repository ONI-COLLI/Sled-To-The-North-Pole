--!strict
-- M7: разбор камней и льда киркой. 4–6 ударов; с шансом даёт металлолом
-- или кристалл (❄ всем игрокам). Модель после добычи исчезает.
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

local function hasPickaxe(p: Player): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model")
			and m:GetAttribute("ItemId") == "Pickaxe"
			and m:GetAttribute("Holder") == p.UserId
			and m:IsDescendantOf(workspace)
		then
			return true
		end
	end
	return false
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

local function setupRock(m: Model)
	if m:GetAttribute("MineSet") then return end
	if not table.find(S.MineNames, m.Name) then return end
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if #parts == 0 then return end
	local host = m:FindFirstChild("Stone", true) :: BasePart?
	if not host or not host:IsA("BasePart") then host = parts[1] end
	if not nearRoad(host.Position) then return end
	m:SetAttribute("MineSet", true)
	local hp = math.random(S.MineHits[1], S.MineHits[2])
	m:SetAttribute("MineHP", hp)
	local isIce = string.find(m.Name, "Ice") ~= nil

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MinePrompt"
	prompt.ActionText = "Mine"
	prompt.ObjectText = if isIce then "Ice" else "Rock"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = S.MineRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = host
	prompt.Triggered:Connect(function(p: Player)
		local char = p.Character
		local root = rootOf(p)
		if not char or not root or char:GetAttribute("Frozen") or char:GetAttribute("Ragdolled") then return end
		if not hasPickaxe(p) then
			notify(p, "Need a ⛏ Pickaxe to break rocks", "warn")
			return
		end
		if (host.Position - root.Position).Magnitude > S.MineRange + 4 then return end
		local left = ((m:GetAttribute("MineHP") :: number?) or 1) - 1
		if left > 0 then
			m:SetAttribute("MineHP", left)
			Remotes.WolfAlert:FireAllClients("hit", root.Position)
			notify(p, ("⛏ %d more hits"):format(left))
			return
		end
		prompt.Enabled = false
		m:Destroy()
		Remotes.WolfAlert:FireAllClients("hit", root.Position)
		if math.random() < S.CrystalChance then
			for _, pl in Players:GetPlayers() do
				if pl.Character and pl.Character:FindFirstChildOfClass("Humanoid") then
					RunState.give(pl, S.CrystalReward)
				end
			end
			notifyAll(("%s mined a crystal! +%d ❄"):format(p.DisplayName, S.CrystalReward), "good")
		else
			local scrap = math.random(S.ScrapReward[1], S.ScrapReward[2])
			RunState.addScrap(scrap)
			notifyAll(("%s broke %s: +%d ⚙ scrap"):format(p.DisplayName, if isIce then "ice" else "rock", scrap), "good")
		end
	end)
end

local function scanSection()
	local stage = RunState.get("Stage")
	local folder = workspace.Track:FindFirstChild("Section_" .. tostring(stage))
	if not folder then return end
	for _, d in folder:GetDescendants() do
		if d:IsA("Model") then setupRock(d) end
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
