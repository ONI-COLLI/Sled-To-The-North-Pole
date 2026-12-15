--!strict
-- Геймпасс x2 Snowflakes и товар «мгновенный ремонт». ID задаются в Config.Monetization (0 = выключено).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local M = Config.Monetization

local MonetizationService = {}
local doubleOwners: {[Player]: boolean} = {}
local repairHandler: ((Player) -> boolean)? = nil

function MonetizationService.hasDouble(p: Player): boolean return doubleOwners[p] == true end
function MonetizationService.setRepairHandler(fn: (Player) -> boolean) repairHandler = fn end

local function checkPass(p: Player)
	if M.DoubleSnowflakesPass == 0 then return end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, p.UserId, M.DoubleSnowflakesPass)
	if ok and owns then doubleOwners[p] = true end
end
Players.PlayerAdded:Connect(checkPass)
for _, p in Players:GetPlayers() do task.spawn(checkPass, p) end
Players.PlayerRemoving:Connect(function(p) doubleOwners[p] = nil end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p, passId, bought)
	if bought and passId == M.DoubleSnowflakesPass then doubleOwners[p] = true end
end)

if M.InstantRepairProduct ~= 0 then
	MarketplaceService.ProcessReceipt = function(receipt)
		local p = Players:GetPlayerByUserId(receipt.PlayerId)
		if not p then return Enum.ProductPurchaseDecision.NotProcessedYet end
		if receipt.ProductId == M.InstantRepairProduct and repairHandler and repairHandler(p) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
