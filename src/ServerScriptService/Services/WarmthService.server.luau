--!strict
-- Тепло: убывает в пути, растёт у костра. На нуле игрок замерзает, товарищ может отогреть.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local W = Config.Warmth
local CB = Config.ClassBonus
local DN = Config.DayNight
local Remotes = ReplicatedStorage.Remotes

local function isFirekeeper(p: Player): boolean return p:GetAttribute("Class") == "Firekeeper" end

local function nearFire(pos: Vector3): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - pos).Magnitude <= W.FireRadius then return true end
	end
	return false
end

local function setFrozen(char: Model, frozen: boolean)
	if (char:GetAttribute("Frozen") == true) == frozen then return end
	char:SetAttribute("Frozen", frozen)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum then
		hum.WalkSpeed = if frozen then 0 else 16
		hum.JumpHeight = if frozen then 0 else 7.2
	end
	local hl = char:FindFirstChild("FrozenHighlight")
	if frozen and not hl then
		local h = Instance.new("Highlight"); h.Name = "FrozenHighlight"
		h.FillColor = Color3.fromRGB(170, 225, 255); h.FillTransparency = 0.35
		h.OutlineColor = Color3.fromRGB(230, 250, 255); h.Parent = char
	elseif not frozen and hl then
		hl:Destroy()
	end
	local prompt = root and root:FindFirstChild("ThawPrompt") :: ProximityPrompt?
	if prompt then prompt.Enabled = frozen end
	local p = Players:GetPlayerFromCharacter(char)
	if frozen and p then Remotes.Notify:FireAllClients(p.DisplayName .. " froze! Hold E next to them to warm them up", "warn") end
end

local function setupChar(p: Player, char: Model)
	char:SetAttribute("Frozen", false)
	p:SetAttribute("Warmth", W.Max)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not root then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ThawPrompt"; prompt.ActionText = "Warm up"; prompt.ObjectText = p.DisplayName
	prompt.HoldDuration = W.ThawTime; prompt.MaxActivationDistance = 10; prompt.RequiresLineOfSight = false
	prompt.Enabled = false; prompt.Parent = root
	prompt.Triggered:Connect(function(helper)
		if helper == p then return end
		if not char:GetAttribute("Frozen") then return end
		p:SetAttribute("Warmth", if isFirekeeper(helper) then CB.FirekeeperThawTo else W.ThawTo)
		setFrozen(char, false)
		Remotes.Notify:FireAllClients(helper.DisplayName .. " warmed up " .. p.DisplayName, "good")
	end)
end

local function onPlayer(p: Player)
	p:SetAttribute("Warmth", W.Max)
	p.CharacterAdded:Connect(function(c) setupChar(p, c) end)
	if p.Character then task.spawn(setupChar, p, p.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do onPlayer(p) end

RunState.RunReset.Event:Connect(function()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Warmth", W.Max)
		if p.Character then setFrozen(p.Character, false) end
	end
end)

local DT = 0.25
while true do
	task.wait(DT)
	local state = RunState.get("State")
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and root and hum and hum.Health > 0 then
			local warmth = (p:GetAttribute("Warmth") :: number?) or W.Max
			local delta = 0
			local fk = isFirekeeper(p)
			if nearFire(root.Position) then
				delta = W.GainAtFire * (if fk then CB.FirekeeperGain else 1) * (if RunState.get("Night") then DN.FireGainMul else 1)
			elseif state == "Riding" then
				local cold = ((RunState.get("ColdMul") :: number?) or 1) * (if RunState.get("Night") then DN.ColdMul else 1) -- метель и ночь
				if cold > 1 and hum.SeatPart then
					-- под тентом метель слабее
					local sled = RunState.sled()
					local canopy = sled and hum.SeatPart:IsDescendantOf(sled) and sled:GetAttribute("BlizzardColdMul") :: number?
					if canopy then cold = math.max(1, cold * canopy) end
				end
				-- роль саней «Cozy Cabin»: тем, кто сидит, теплее
				local ride = if hum.SeatPart then RunState.sled() else nil
				if ride and (hum.SeatPart :: BasePart):IsDescendantOf(ride) then cold *= (ride:GetAttribute("WarmMul") :: number?) or 1 end
				delta = (if hum.SeatPart then -W.DrainRiding else -W.DrainOnFoot) * (if fk then CB.FirekeeperDrain else 1) * cold
			end
			-- мёд: холод тянет тепло слабее, пока действует (PropService)
			if delta < 0 and ((p:GetAttribute("FoodInsulateUntil") :: number?) or 0) > workspace:GetServerTimeNow() then
				delta *= (p:GetAttribute("FoodInsulate") :: number?) or 1
			end
			warmth = math.clamp(warmth + delta * DT, 0, W.Max)
			p:SetAttribute("Warmth", warmth)
			if warmth <= 0 then
				setFrozen(char, true)
			elseif char:GetAttribute("Frozen") and warmth >= W.ThawTo then
				setFrozen(char, false)
			end
		end
	end
end
