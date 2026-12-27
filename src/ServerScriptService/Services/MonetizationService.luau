--!strict
-- Геймпасс x2 Snowflakes и товар «мгновенный ремонт». ID задаются в Config.Monetization (0 = выключено).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local M = Config.Monetization

local RunService = game:GetService("RunService")
local PASS = M.DoubleSnowflakesPass

local MonetizationService = {}
local double: {[Player]: boolean} = {} -- nil — Roblox ещё не ответил
local owed: {[Player]: number} = {} -- заработано, пока ответа не было: владельцу доплатим
local mock: {[Player]: boolean} = {} -- пробная покупка в Studio: сам Roblox о ней не знает
local payOwed: ((Player, number) -> ())? = nil
local repairHandler: ((Player) -> boolean)? = nil

function MonetizationService.hasDouble(p: Player): boolean return double[p] == true end
function MonetizationService.owe(p: Player, amount: number)
	if PASS ~= 0 and double[p] == nil and p.Parent then owed[p] = (owed[p] or 0) + amount end
end
function MonetizationService.setOwedHandler(fn: (Player, number) -> ()) payOwed = fn end
function MonetizationService.setRepairHandler(fn: (Player) -> boolean) repairHandler = fn end

-- спросить Roblox, есть ли геймпасс. false — не ответил, прежнее знание остаётся.
-- Атрибут DoubleFlakes: true — владелец, false — можно предложить, nil — не предлагаем
local function check(p: Player): boolean
	local ok, owns = pcall(function() return MarketplaceService:UserOwnsGamePassAsync(p.UserId, PASS) end)
	if not p.Parent then return true end
	if not ok then return false end
	local has = owns == true or mock[p] == true
	double[p] = has
	local sum = owed[p]
	owed[p] = nil
	if has and sum and payOwed then payOwed(p, sum) end
	p:SetAttribute("DoubleFlakes", if has then true
		elseif M.DoubleSnowflakesOpen or table.find(M.DoubleSnowflakesTesters, p.UserId) then false else nil)
	return true
end
-- при входе, а потом раз в минуту: купить могли на сайте, пробный доступ — кончиться
local function watch(p: Player)
	local wait = 3
	while p.Parent do
		if check(p) then wait = 60 else wait = math.min(wait * 2, 60) end
		task.wait(wait)
	end
end

if PASS ~= 0 then
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do task.spawn(watch, p) end
	Players.PlayerRemoving:Connect(function(p) double[p] = nil; owed[p] = nil; mock[p] = nil end)
	-- событию самому не верим: его можно подделать. Верим ответу Roblox, он к этому времени уже обновлён
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p: any, passId: number, bought: boolean)
		if not bought or passId ~= PASS then return end
		if RunService:IsStudio() then mock[p] = true end
		local had = double[p] == true
		for n = 1, 6 do
			if check(p) and double[p] then break end
			if not p.Parent then return end
			task.wait(n)
		end
		if double[p] and not had then
			ReplicatedStorage.Remotes.Notify:FireClient(p, "x2 ❄ is on. Thank you!", "good")
		end
	end)
end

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
