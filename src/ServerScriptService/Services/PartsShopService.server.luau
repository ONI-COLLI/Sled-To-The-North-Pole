--!strict
-- M9: покупка деталей саней на верстаке в лагере за металлолом: по одной штуке, в руки. Полозьев в продаже нет.
-- Окно рисует PartsShopHud, деталь выдаёт PartsService (GivePart), ставит игрок сам. Здесь только проверки и оплата.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local L = Config.PartsLoot
if not Config.Parts.Enabled or not L.Enabled then return end

local give = script.Parent:WaitForChild("PartsService"):WaitForChild("GivePart") :: BindableFunction
local buy = Instance.new("RemoteFunction"); buy.Name = "BuyPart"; buy.Parent = ReplicatedStorage.Remotes
local lastCall: {[Player]: number} = {}

local function nearWorkbench(p: Player): boolean
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then return false end
	for _, wb in CollectionService:GetTagged("Workbench") do
		if wb:IsA("BasePart") and (wb.Position - r.Position).Magnitude < 20 then return true end
	end
	return false
end

buy.OnServerInvoke = function(p: Player, id: any): (boolean, string)
	local now = os.clock()
	if lastCall[p] and now - lastCall[p] < 0.3 then return false, "Too fast" end
	lastCall[p] = now
	local cost = if type(id) == "string" then (L.ShopCost :: {[string]: number})[id] else nil
	if not cost then return false, "This part is not for sale" end
	if RunState.get("State") ~= "Camp" then return false, "Stop the sled in the camp first" end
	if not nearWorkbench(p) then return false, "Go to the workbench" end
	if not RunState.spendScrap(cost) then return false, ("Need %d ⚙ scrap"):format(cost) end
	local ok, reason = give:Invoke(p, id)
	if not ok then RunState.addScrap(cost) end -- не выдали: вернуть лом
	return ok, reason
end

Players.PlayerRemoving:Connect(function(p) lastCall[p] = nil end)
