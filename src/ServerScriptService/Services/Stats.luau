--!strict
-- Счётчики для Creator Dashboard: воронка заезда, где гибнут и откуда уходят, куда тратят снежинки.
-- В Studio ничего не отправляем: последние события лежат в Stats.last, их видно в проверках.
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Stats = {}
Stats.last = {} :: {string}
Stats.runId = HttpService:GenerateGUID(false)

local F = Enum.AnalyticsCustomFieldKeys
local FUNNEL = { "Departed", "1 km", "First camp", "10 km", "30 km", "50 km", "70 km", "North Pole" }
local STEP: {[string]: number} = {}
for i, name in FUNNEL do STEP[name] = i end
local passed: {[Player]: {[string]: boolean}} = {}
game:GetService("Players").PlayerRemoving:Connect(function(p) task.defer(function() passed[p] = nil end) end)

local function send(what: string, f: () -> ())
	table.insert(Stats.last, what)
	if #Stats.last > 60 then table.remove(Stats.last, 1) end
	if RunService:IsStudio() then return end
	local ok, err = pcall(f)
	if not ok then warn("[Stats] " .. what .. ": " .. tostring(err)) end
end

-- километры по десяткам: значений поля должно быть немного
local function band(km: number): string
	if km >= 100 then return "100+ km" end
	local k = math.clamp(km // 10 * 10, 0, 90)
	return ("%d-%d km"):format(k, k + 10)
end

function Stats.newRun()
	Stats.runId = HttpService:GenerateGUID(false)
	table.clear(passed)
end

-- шаг заезда, каждый один раз на игрока
function Stats.step(p: Player, name: string)
	local set = passed[p]
	if not set then set = {}; passed[p] = set end
	if set[name] or not STEP[name] then return end
	set[name] = true
	Stats.first(p, name)
	send(("step %s %s"):format(p.Name, name), function()
		AnalyticsService:LogFunnelStepEvent(p, "Run", Stats.runId .. p.UserId, STEP[name], name)
	end)
end

-- первые минуты новичка: на каком шаге бросают игру. Шаги идут через два сервера, лобби и забег; повторы Roblox сам не считает
local ONBOARD = { "Joined the lobby", "Stepped on a pad", "Pressed GO", "Arrived", "Front seat on", "Sat in the sled", "Departed", "1 km", "First camp" }
local FIRST: {[string]: number} = {}
for i, name in ONBOARD do FIRST[name] = i end
local begun: {[Player]: {[string]: boolean}} = {}
game:GetService("Players").PlayerRemoving:Connect(function(p) task.defer(function() begun[p] = nil end) end)
function Stats.first(p: Player, name: string)
	local set = begun[p]
	if not set then set = {}; begun[p] = set end
	if set[name] or not FIRST[name] then return end
	set[name] = true
	send(("first %s %s"):format(p.Name, name), function()
		AnalyticsService:LogOnboardingFunnelStepEvent(p, FIRST[name], name)
	end)
end

-- событие в пути: где (десяток км), местность и что именно
function Stats.event(p: Player, name: string, km: number, biome: string?, detail: string?)
	send(("%s %s %s %s %s"):format(name, p.Name, band(km), biome or "-", detail or "-"), function()
		AnalyticsService:LogCustomEvent(p, name, math.floor(km), {
			[F.CustomField01.Name] = band(km), [F.CustomField02.Name] = biome or "none", [F.CustomField03.Name] = detail or "none",
		})
	end)
end

function Stats.earned(p: Player, amount: number, balance: number, what: string, coin: string?)
	if amount <= 0 then return end
	send(("earned %s %d %s"):format(p.Name, amount, what), function()
		AnalyticsService:LogEconomyEvent(p, Enum.AnalyticsEconomyFlowType.Source, coin or "Snowflakes", amount, balance, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, what)
	end)
end
function Stats.spent(p: Player, amount: number, balance: number, what: string, coin: string?)
	if amount <= 0 then return end
	send(("spent %s %d %s"):format(p.Name, amount, what), function()
		AnalyticsService:LogEconomyEvent(p, Enum.AnalyticsEconomyFlowType.Sink, coin or "Snowflakes", amount, balance, Enum.AnalyticsEconomyTransactionType.Shop.Name, what)
	end)
end

return Stats
