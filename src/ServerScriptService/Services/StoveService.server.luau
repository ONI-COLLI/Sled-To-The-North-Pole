--!strict
-- M8: печка на санях. Одно полено горит 60 с и греет всех в 12 studs.
-- Печка не трогает SledService и WarmthService: она добавляет тепло игрокам
-- через их атрибут Warmth. При Config.Stove.Enabled = false ничего не делает.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)

local S = Config.Stove
if not S or not S.Enabled then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local configured: {[Model]: boolean} = {}

local function notifyAll(text: string)
	Remotes.Notify:FireAllClients(text, "good")
end

local function stoveAvailable(sled: Model): boolean
	return not S.RequiresPart or sled:GetAttribute("HasStove") == true
end

local function burning(sled: Model): boolean
	return ((sled:GetAttribute("StoveUntil") :: number?) or 0) > os.clock()
end

local function takeFirewood(p: Player): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model")
			and m:GetAttribute("ItemId") == "Firewood"
			and m:GetAttribute("Holder") == p.UserId
			and m:IsDescendantOf(workspace)
		then
			m:Destroy()
			return true
		end
	end
	return false
end

-- подсказка печки видна, только когда кто-то держит полено: иначе она перехватывает E
-- у запчастей и предметов рядом с санями
local function someoneHoldsFirewood(): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("ItemId") == "Firewood" and m:GetAttribute("Holder") ~= nil and m:IsDescendantOf(workspace) then return true end
	end
	return false
end

local function setupSled(sled: Instance)
	-- шаблон в ServerStorage тоже с меткой Sled: его не трогаем, иначе копия получит лишнюю подсказку без обработчика
	if not sled:IsA("Model") or configured[sled] or not sled:IsDescendantOf(workspace) then return end
	local base = sled.PrimaryPart
	if not base then return end
	configured[sled] = true

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StovePrompt"
	prompt.ActionText = "Add firewood"
	prompt.ObjectText = "Sled stove"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = S.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = base

	prompt.Triggered:Connect(function(p: Player)
		if not stoveAvailable(sled) then
			Remotes.Notify:FireClient(p, "Install a stove on the sled first", "warn")
			return
		end
		if ((sled:GetAttribute("StoveUntil") :: number?) or 0) - os.clock() > S.BurnTime then
			Remotes.Notify:FireClient(p, "The stove is full. Save the wood for later", "info")
			return
		end
		if not takeFirewood(p) then
			Remotes.Notify:FireClient(p, "Bring firewood to the stove", "warn")
			return
		end
		local now = os.clock()
		local untilAt = (sled:GetAttribute("StoveUntil") :: number?) or 0
		untilAt = if untilAt > now then untilAt + S.BurnTime else now + S.BurnTime
		sled:SetAttribute("StoveUntil", untilAt)
		notifyAll(p.DisplayName .. " fed the sled stove 🔥 +60 s")
	end)

	sled.Destroying:Connect(function()
		configured[sled] = nil
	end)
end

for _, sled in CollectionService:GetTagged("Sled") do task.spawn(setupSled, sled) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(setupSled)

RunState.RunReset.Event:Connect(function()
	local sled = RunState.sled()
	if sled then sled:SetAttribute("StoveUntil", 0) end
end)

task.spawn(function()
	while true do
		task.wait(0.25)
		local sled = RunState.sled()
		if not sled or not sled.PrimaryPart then continue end
		local prompt = sled.PrimaryPart:FindFirstChild("StovePrompt") :: ProximityPrompt?
		if prompt then prompt.Enabled = stoveAvailable(sled) and someoneHoldsFirewood() end
		local on = burning(sled) and stoveAvailable(sled)
		sled:SetAttribute("StoveBurning", on)
		SledLook.setStoveFire(sled, on)
		if not on then continue end
		local base = sled.PrimaryPart
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - base.Position).Magnitude <= S.Radius then
				local w = (p:GetAttribute("Warmth") :: number?) or Config.Warmth.Max
				p:SetAttribute("Warmth", math.min(Config.Warmth.Max, w + S.WarmthPerSec * 0.25))
			end
		end
	end
end)
