--!strict
-- M9: износ запчастей. Сильные удары снимают прочность; на нуле запчасть
-- висит без эффекта и чинится за металлолом на санях. Слот и эффекты — SledLook.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)

local PARTS = Config.Parts :: {[string]: any}
local L = Config.PartsLoot
local D = L and L.Durability
if not PARTS.Enabled or not L or not L.Enabled or not D then return end

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local store = ServerStorage:WaitForChild("Models"):WaitForChild("Sled")

local function notifyAll(text: string, kind: string?)
	Remotes.Notify:FireAllClients(text, kind or "info")
end

local function notify(p: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(p, text, kind or "info")
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function slots(): {string}
	local seen: {[string]: boolean} = {}
	local out: {string} = {}
	for _, def in PARTS do
		if type(def) == "table" and type(def.Slot) == "string" and not seen[def.Slot] then
			seen[def.Slot] = true
			table.insert(out, def.Slot)
		end
	end
	return out
end

local SLOTS = slots()

local function brokenModel(sled: Model, slot: string): Model?
	local m = sled:FindFirstChild("BrokenPart_" .. slot)
	return if m and m:IsA("Model") then m else nil
end

local function mountBroken(sled: Model, slot: string, id: string)
	local base = sled.PrimaryPart
	local def = PARTS[id]
	local source = def and store:FindFirstChild(def.Model)
	if not base or not source or not source:IsA("Model") then return end
	local old = brokenModel(sled, slot)
	if old then old:Destroy() end
	local m = source:Clone()
	m.Name = "BrokenPart_" .. slot
	m:PivotTo(base.CFrame)
	local primary: BasePart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = base; w.Part1 = d; w.Parent = d
			if not primary then primary = d end
		end
	end
	if not primary then m:Destroy(); return end
	m.PrimaryPart = primary
	m.Parent = sled

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RepairPartPrompt"
	prompt.ActionText = "Repair"
	prompt.ObjectText = def.Title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = primary
	prompt.Triggered:Connect(function(p: Player)
		if sled:GetAttribute("Broken_" .. slot) ~= id then return end
		if sled:GetAttribute("Slot_" .. slot) ~= nil then
			notify(p, "That slot already has a part", "warn")
			return
		end
		local root = rootOf(p)
		if not root or (root.Position - base.Position).Magnitude > 20 then return end
		if not RunState.spendScrap(D.RepairCost) then
			notify(p, ("Need %d ⚙ scrap to repair"):format(D.RepairCost), "warn")
			return
		end
		if old and old.Parent then old:Destroy() end
		local bm = brokenModel(sled, slot)
		if bm then bm:Destroy() end
		sled:SetAttribute("Broken_" .. slot, nil)
		sled:SetAttribute("PartHP_" .. slot, D.Max)
		local ok, reason = SledLook.install(sled, id)
		if not ok then
			RunState.addScrap(D.RepairCost)
			sled:SetAttribute("Broken_" .. slot, id)
			mountBroken(sled, slot, id)
			notify(p, reason, "warn")
			return
		end
		notifyAll(("%s repaired %s"):format(p.DisplayName, def.Title), "good")
	end)
end

local function damageParts(sled: Model, impact: number)
	for slot, id in SledLook.installed(sled) do
		if not (id == "RunnersSteel" and RunState.get("Up_Runners") == true) then
			local def = PARTS[id]
			local hp = (sled:GetAttribute("PartHP_" .. slot) :: number?) or D.Max
			hp -= impact * D.DamagePerImpact
			if hp <= 0 then
				local removed = SledLook.remove(sled, slot)
				if removed then
					sled:SetAttribute("PartHP_" .. slot, 0)
					sled:SetAttribute("Broken_" .. slot, removed)
					mountBroken(sled, slot, removed)
					notifyAll(("💥 %s broke! Repair it at the sled for %d ⚙"):format(def and def.Title or removed, D.RepairCost), "warn")
				end
			else
				sled:SetAttribute("PartHP_" .. slot, hp)
			end
		end
	end
end

RunState.SledCrashed.Event:Connect(function(impact: number)
	if impact < D.MinImpact then return end
	local sled = RunState.sled()
	if sled and sled.PrimaryPart then damageParts(sled, impact) end
end)

task.spawn(function()
	while true do
		task.wait(0.5)
		local sled = RunState.sled()
		if not sled or not sled.PrimaryPart then continue end
		for slot in SLOTS do
			local broken = sled:GetAttribute("Broken_" .. slot) :: string?
			if broken then
				if sled:GetAttribute("Slot_" .. slot) ~= nil then
					local bm = brokenModel(sled, slot)
					if bm then bm:Destroy() end
					sled:SetAttribute("Broken_" .. slot, nil)
					sled:SetAttribute("PartHP_" .. slot, nil)
				elseif not brokenModel(sled, slot) then
					mountBroken(sled, slot, broken)
				end
			end
		end
		for slot in SledLook.installed(sled) do
			if sled:GetAttribute("PartHP_" .. slot) == nil then
				sled:SetAttribute("PartHP_" .. slot, D.Max)
			end
		end
	end
end)
