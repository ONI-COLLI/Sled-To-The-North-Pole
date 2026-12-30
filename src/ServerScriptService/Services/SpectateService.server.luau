--!strict
-- Выбывшие: жизни кончились (Config.Run.Lives, считает RunManager), тела больше нет (BodyService). За кем смотреть,
-- решает сервер: атрибут Watching — UserId друга. Вокруг друга и подгружается мир (ReplicationFocus): своего тела нет.
-- Камера, имя и клавиши — в Spectate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local HOLD = 2.5 -- друг, за которым смотрели, выбыл или вышел: столько секунд ещё видно, что случилось

local remote = Instance.new("RemoteEvent"); remote.Name = "Spectate"; remote.Parent = Remotes

-- друг ещё в забеге. Погибший, который сейчас вернётся, тоже в счёте
local function playing(q: Player?): boolean
	return q ~= nil and q.Parent == Players and not q:GetAttribute("InLobby") and not RunState.isOut(q)
end
local function rootOf(q: Player?): BasePart?
	local c = q and q.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
local function target(p: Player): Player?
	local id = p:GetAttribute("Watching")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end
-- следующий друг по кругу; dir — в какую сторону
local function step(p: Player, dir: number)
	local list = {}
	for _, q in Players:GetPlayers() do if q ~= p and playing(q) then table.insert(list, q) end end
	if #list == 0 then p:SetAttribute("Watching", nil) return end
	local cur = target(p)
	local i = if cur then table.find(list, cur) else nil
	local q = if i then list[(i - 1 + dir) % #list + 1] else list[1]
	p:SetAttribute("Watching", q.UserId)
end

local lostAt: {[Player]: number} = {}
local going: {[Player]: boolean} = {}
local pressAt: {[Player]: number} = {}
Players.PlayerRemoving:Connect(function(p) lostAt[p] = nil; going[p] = nil; pressAt[p] = nil end)

local function goHome(p: Player)
	if going[p] then return end
	going[p] = true
	if RunState.Kind == "Run" then
		Remotes.Notify:FireClient(p, "Going back to the lobby...", "info")
		local ok, done = pcall(function() return RunState.GoHome:Invoke(p) end)
		if (not ok or not done) and p.Parent == Players then Remotes.Notify:FireClient(p, "Couldn't get you to the lobby. Try again", "warn") end
	else
		p:SetAttribute("InLobby", true) -- Studio: лобби на этом же сервере
		p:SetAttribute("Spectating", nil)
	end
	going[p] = nil
end
remote.OnServerEvent:Connect(function(p: Player, what: any)
	if not p:GetAttribute("Spectating") or os.clock() - (pressAt[p] or 0) < 0.15 then return end
	pressAt[p] = os.clock()
	if what == "next" then step(p, 1) elseif what == "prev" then step(p, -1) elseif what == "home" then goHome(p) end
end)

while true do
	task.wait(0.25)
	for _, p in Players:GetPlayers() do
		if not p:GetAttribute("Spectating") then
			if p:GetAttribute("Watching") ~= nil then p:SetAttribute("Watching", nil) end
			if lostAt[p] or p.ReplicationFocus then lostAt[p] = nil; p.ReplicationFocus = nil end
			continue
		end
		if p.Character then continue end -- тело ещё лежит: видно, отчего погиб
		-- холод и жара больше не его: иначе края экрана остались бы ледяными
		p:SetAttribute("Warmth", Config.Warmth.Max); p:SetAttribute("Heat", 0)
		local q = target(p)
		if playing(q) then lostAt[p] = nil
		else
			local since = lostAt[p] or os.clock()
			lostAt[p] = since
			if q == nil or os.clock() - since > HOLD then lostAt[p] = nil; step(p, 1); q = target(p) end
		end
		local sled = RunState.sled()
		local focus = rootOf(q) or (if sled then sled.PrimaryPart else nil)
		if focus and p.ReplicationFocus ~= focus then p.ReplicationFocus = focus end
	end
end
