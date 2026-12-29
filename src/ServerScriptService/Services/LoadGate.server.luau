--!strict
-- Перед дорогой экран загрузки (ReplicatedFirst.Loader) открывается у всей группы вместе. Сервер знает, сколько человек уехало
-- из лобби, построена ли дорога и кто уже загрузился (атрибут игрока OnRoad). Все готовы — GateOpen.
-- Тех, кто не доехал или завис, долго не ждём. Открылось один раз — опоздавшие грузятся сами, никого не задерживая.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunState = require(script.Parent.RunState)

local LATE = 20  -- столько ждём тех, кто выехал, но не появился
local LIMIT = 60 -- дольше этого не держим никого

local call = Instance.new("RemoteEvent"); call.Name = "LoadReady"; call.Parent = ReplicatedStorage:WaitForChild("Remotes")
call.OnServerEvent:Connect(function(p: Player)
	if not p:GetAttribute("InLobby") then p:SetAttribute("OnRoad", true) end
end)

local need = 0
local open = false
local first: number? = nil -- когда приехал первый
RunState.LeaveLobby.Event:Connect(function(list: {Player}) if not open then need = #list end end)
if RunState.Kind == "Run" then
	local function onPlayer(p: Player)
		local ok, join = pcall(function() return p:GetJoinData() end)
		local data = ok and join and join.TeleportData
		local n = type(data) == "table" and data.Size
		if type(n) == "number" and n == n and not open then need = math.clamp(math.floor(n), need, 8) end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
end

-- группа уже едет, а игрок ещё грузится: пеший стоял бы один на дороге и замёрз, не увидев игры. Держим его у саней
local moved: {[Player]: number} = {}
Players.PlayerRemoving:Connect(function(p) moved[p] = nil end)
local function keep(p: Player)
	local state = RunState.get("State")
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if (state ~= "Riding" and state ~= "Camp") or not base or not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 or hum.SeatPart then return end
	if (root.Position - base.Position).Magnitude < 100 or os.clock() - (moved[p] or 0) < 1.5 then return end
	moved[p] = os.clock()
	RunState.admin.near(p)
end

while true do
	task.wait(0.2)
	local here, ready = 0, 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InLobby") then
			if p:GetAttribute("OnRoad") then p:SetAttribute("OnRoad", nil) end
			continue
		end
		here += 1
		if p:GetAttribute("OnRoad") then ready += 1 elseif open then pcall(keep, p) end
	end
	local built = RunState.sections[RunState.get("Stage")] ~= nil and RunState.get("Opening") ~= true
	workspace:SetAttribute("RoadReady", built)
	if here == 0 then
		if first then first = nil; open = false; need = 0; workspace:SetAttribute("GateOpen", nil); workspace:SetAttribute("GateNeed", nil) end
		continue
	end
	local now = os.clock()
	local since = first or now
	first = since
	if open then continue end
	workspace:SetAttribute("GateNeed", math.max(here, if now - since > LATE then 0 else need))
	if (built and ready >= here and (here >= need or now - since > LATE)) or now - since > LIMIT then
		open = true
		workspace:SetAttribute("GateOpen", true)
	end
end
