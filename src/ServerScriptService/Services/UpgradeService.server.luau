--!strict
-- Верстак в лагере: улучшения саней за металлолом, действуют до конца забега.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage.Remotes
local lastCall: {[Player]: number} = {}

local function setupBench(wb: Instance)
	if wb:IsA("BasePart") and not wb:FindFirstChild("UpgradePrompt") then
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "UpgradePrompt"; pr.ActionText = "Upgrade sled"; pr.ObjectText = "Workbench"
		pr.HoldDuration = 0; pr.MaxActivationDistance = 12; pr.RequiresLineOfSight = false
		pr:SetAttribute("OpensUI", "Workbench")
		pr.Parent = wb
	end
end
for _, wb in CollectionService:GetTagged("Workbench") do setupBench(wb) end
CollectionService:GetInstanceAddedSignal("Workbench"):Connect(setupBench)

local function nearWorkbench(p: Player): boolean
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then return false end
	for _, wb in CollectionService:GetTagged("Workbench") do
		if wb:IsA("BasePart") and (wb.Position - r.Position).Magnitude < 20 then return true end
	end
	return false
end

-- поставить следующий уровень: после покупки и когда забег продолжается после вылета (RejoinService)
local function apply(id: string, level: number): boolean
	local up = (Config.Upgrades :: any)[id]
	local sled = RunState.sled()
	if not up or not up.Mul[level] or not sled then return false end
	RunState.upgrades[id] = level
	RunState.set("Up_" .. id, level)
	-- броня: детали получают меньше урона (SledLook.damage)
	local attr = if id == "Armor" then "PartArmor" elseif id == "Wax" then "SpeedMul" else "SteerMul"
	sled:SetAttribute(attr, ((sled:GetAttribute(attr) :: number?) or 1) * up.Mul[level])
	return true
end
RunState.setUpgrade = apply

Remotes.RequestUpgrade.OnServerInvoke = function(p: Player, id: any)
	local now = os.clock()
	if lastCall[p] and now - lastCall[p] < 0.3 then return false, "Too fast" end
	lastCall[p] = now
	if type(id) ~= "string" then return false, "Bad request" end
	local up = (Config.Upgrades :: any)[id]
	if not up then return false, "Unknown upgrade" end
	if RunState.get("State") ~= "Camp" then return false, "Stop the sled in the camp first" end
	if not nearWorkbench(p) then return false, "Go to the workbench" end
	local level = (RunState.upgrades[id] or 0) + 1
	local cost = up.Cost[level]
	if not cost then return false, "Already at max level" end
	local sled = RunState.sled()
	if not sled then return false, "No sled" end
	if not RunState.spendScrap(cost) then return false, ("Need %d ⚙ scrap: open the crates in camp"):format(cost) end
	apply(id, level)
	Remotes.Notify:FireAllClients(("%s upgraded %s to level %d"):format(p.DisplayName, up.Title, level), "good")
	return true, "Installed"
end

Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
