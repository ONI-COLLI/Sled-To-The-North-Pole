--!strict
-- Гибель в забеге: от чего погиб игрок (по этому сцена DeathFX выбирает движения и слова) и когда ставить новое тело.
-- Пока идёт сцена, у игрока атрибут Dying: BodyService ждёт, а игрок просит тело сам, когда экран уже закрыт (или пропустил сцену).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunState = require(script.Parent.RunState)
local remote = Instance.new("RemoteEvent"); remote.Name = "DeathScene"; remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
local LONG = 16 -- секунд: дольше сцену не ждём (игрок мог зависнуть)

-- слова из сообщения об ударе (BeastService.hurt пишет его в HurtBy) → причина
local WORDS = {
	{ "crash", { "trap" } }, -- «bear trap» — капкан, а не медведь
	{ "beast", { "bear", "yeti", "golem", "mammoth", "crab", "wolf", "wolves" } },
	{ "heat", { "slime", "lava", "steam", "boiling", "fire", "geyser", "burn", "lightning" } },
	{ "cold", { "freezing", "snow", "ice" } },
}
local HOT = require(game:GetService("ReplicatedStorage").Shared.Config).Heat.Max
local function kindOf(p: Player, char: Model): (string, string?)
	local cause = ((char:GetAttribute("DeathCause") :: string?) or ""):lower()
	if cause:find("dynamite") then return "blast", nil end
	if cause:find("campfire") then return "heat", "BURNED IN THE CAMPFIRE" end
	if cause:find("lava") then return "heat", "SWALLOWED BY LAVA" end
	if cause:find("abyss") or cause:find("fell") then return "fall", if cause:find("abyss") then nil else "FELL TO THE GROUND" end
	if cause:find("scorch") or cause:find("heat") or cause:find("burn") then return "heat", nil end
	if cause:find("froze") or cause:find("blizzard") or cause:find("storm") then return "cold", nil end
	if char:GetAttribute("Burning") then return "heat", nil end
	-- метель вдали от дороги убивает, только когда кончилось тепло (в жарком краю — когда жар полный)
	if p:GetAttribute("Storm") then
		if RunState.get("Hot") then
			if ((p:GetAttribute("Heat") :: number?) or 0) >= HOT then return "heat", "THE SCORCHING WIND TOOK YOU" end
		elseif ((p:GetAttribute("Warmth") :: number?) or 100) <= 0 then return "cold", "LOST FAR FROM THE ROAD" end
	end
	if os.clock() - ((char:GetAttribute("HurtAt") :: number?) or -99) < 6 then
		local text = ((char:GetAttribute("HurtBy") :: string?) or ""):lower()
		for _, w in WORDS do for _, k in w[2] :: {string} do if text:find(k, 1, true) then return w[1] :: string, nil end end end
		return "crash", nil
	end
	if RunState.get("Hot") then return "heat", nil end
	return "crash", nil
end
local function spaced(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (s:gsub("^ ", ""))
end

local at: {[Player]: number} = {}
Players.PlayerRemoving:Connect(function(p) at[p] = nil end)
local function done(p: Player)
	if not at[p] then return end
	at[p] = nil
	p:SetAttribute("Dying", nil)
end
-- зовёт RunManager, когда жизнь уже списана
function RunState.deathScene(p: Player, char: Model)
	local kind, word = kindOf(p, char)
	local last = RunState.isOut(p)
	local solo = true
	for _, q in Players:GetPlayers() do if q ~= p and not q:GetAttribute("InLobby") and not RunState.isOut(q) then solo = false end end
	local mark = os.clock()
	at[p] = mark
	p:SetAttribute("Dying", true)
	remote:FireClient(p, { kind = kind, word = word, last = last, solo = last and solo, ghost = last and not solo, note = spaced((RunState.get("Distance") :: number?) or 0) .. " m" })
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		for _, q in Players:GetPlayers() do if q ~= p and not q:GetAttribute("InLobby") then remote:FireClient(q, "flash", root.Position) end end
	end
	task.delay(LONG, function() if at[p] == mark then done(p) end end)
end
remote.OnServerEvent:Connect(function(p: Player, what: any)
	if what == "body" then done(p) end
end)
