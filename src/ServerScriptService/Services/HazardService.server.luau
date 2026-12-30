--!strict
-- Опасные места: лава (детали с меткой Lava). Наступил — обжёгся и отлетел, въехал на санях — авария; в лавовой реке (River) — гибель.
-- Опасности местностей (ставит HazardGen): RoadTrap — капканы и полыньи, Mover — катится, качается или бьёт струёй
-- (где она сейчас, считает Shared.Movers), Crumble — плита на краю карниза: под весом трескается и падает.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Ragdoll = require(script.Parent.RagdollService)
local Movers = require(ReplicatedStorage.Shared.Movers)
local SledLook = require(script.Parent.SledLook)
local Dress = require(game:GetService("ServerStorage").Dress)
local H = Config.Hazards
local Remotes = ReplicatedStorage.Remotes

local burnAt: {[Player]: number} = {}
local sledAt = 0
Players.PlayerRemoving:Connect(function(p) burnAt[p] = nil end)

local function inside(box: BasePart, pos: Vector3, up: number): boolean
	local lp = box.CFrame:PointToObjectSpace(pos)
	if math.abs(lp.Y) > box.Size.Y / 2 + up then return false end
	if box:GetAttribute("River") then return math.abs(lp.X) < box.Size.X / 2 and math.abs(lp.Z) < box.Size.Z / 2 end
	return (lp.X / box.Size.X) ^ 2 + (lp.Z / box.Size.Z) ^ 2 < 0.25
end
-- пересекает ли шар радиуса r сани: они длинные, поэтому меряем от прямоугольника полозьев
local function touchesSled(base: BasePart, pos: Vector3, r: number): boolean
	local lp = base.CFrame:PointToObjectSpace(pos)
	local dx, dz = math.max(math.abs(lp.X) - 2.8, 0), math.max(math.abs(lp.Z) - 8, 0)
	return dx * dx + dz * dz < r * r and math.abs(lp.Y) < r + 4
end
local function fx(kind: string, pos: Vector3) Remotes.PuzzleFx:FireAllClients(kind, pos) end
local function on(inst: Instance): boolean return inst:IsDescendantOf(workspace) end

-- горячее прибавляет жары (WarmthService)
local function scorch(p: Player, n: number) p:SetAttribute("Heat", math.min(Config.Heat.Max, ((p:GetAttribute("Heat") :: number?) or 0) + n)) end
local boilAt, sporeAt = 0, 0

---------------------------------------------------------------- капканы и полыньи
local function trap(z: BasePart, F: any, sled: Model?, base: BasePart?)
	local kind = z:GetAttribute("Trap")
	local r = z.Size.X / 2
	local hitSled = sled and base and not sled:GetAttribute("Broken") and touchesSled(base, z.Position, r * 0.75)
	if kind == "Trap" then
		local victim: any = nil
		for _, w in F.people() do
			if not w.riding and (w.root.Position - z.Position).Magnitude < r + 2 then victim = w end
		end
		if not hitSled and not victim then return end
		-- захлопнулся: больше не опасен
		CollectionService:RemoveTag(z, "RoadTrap")
		local m = z.Parent :: Instance
		if m:IsA("Model") then Dress.put("BearTrapShut", m:GetPivot(), m.Parent :: Instance); m:Destroy() end
		fx("door", z.Position)
		if victim then F.hurt(victim, z.Position, H.TrapDamage, 0, 14, "A bear trap! Look where you step") end
		if hitSled then
			SledLook.damage(sled :: Model, H.TrapWear, z.Position)
			F.hitSled(H.TrapCrash, z.Position, "The sled ran into a bear trap!")
		end
	elseif kind == "Boil" then
		if hitSled and os.clock() > boilAt then
			boilAt = os.clock() + 1.3
			fx("ice", z.Position)
			for _, w in F.people() do if w.riding then scorch(w.p, Config.Heat.Boil) end end
			Remotes.Notify:FireAllClients("Boiling water! Everyone on the sled is getting hot", "bad")
		end
		for _, w in F.people() do
			if not w.riding and (w.root.Position - z.Position).Magnitude < r + 1 then
				scorch(w.p, Config.Heat.Boil * 0.15)
				F.hurt(w, z.Position, H.BoilDamage, 0, 26, "Boiling water! Walk around the pools")
			end
		end
	elseif kind == "Hole" then
		if hitSled and os.clock() > sledAt then
			sledAt = os.clock() + 4
			fx("ice", z.Position)
			for _, w in F.people() do
				if w.riding then w.p:SetAttribute("Warmth", math.max(1, ((w.p:GetAttribute("Warmth") :: number?) or 100) - H.HoleCold)) end
			end
			F.hitSled(H.HoleCrash, z.Position, "The sled dived into an ice hole! Everyone is soaked")
		end
		for _, w in F.people() do
			if not w.riding and (w.root.Position - z.Position).Magnitude < r then F.hurt(w, z.Position, H.HoleDamage, H.HoleCold, 30, "Freezing water! Warm up by a fire") end
		end
	end
end

---------------------------------------------------------------- плита на краю карниза
local cracked: {[BasePart]: number} = {}
local function crumble(s: BasePart, F: any, base: BasePart?)
	if cracked[s] then return end
	local function over(pos: Vector3, pad: number): boolean
		local lp = s.CFrame:PointToObjectSpace(pos)
		return math.abs(lp.X) < s.Size.X / 2 + pad and math.abs(lp.Z) < s.Size.Z / 2 + pad and lp.Y > 0 and lp.Y < 8
	end
	local loaded = false
	if base then for _, sx in {-2.4, 2.4} do for _, sz in {-7, 0, 7} do loaded = loaded or over(base.CFrame * Vector3.new(sx, 0, sz), 0) end end end
	if not loaded then for _, w in F.people() do if not w.riding and over(w.root.Position, 0) then loaded = true end end end
	if not loaded then return end
	cracked[s] = os.clock()
	fx("crack", s.Position)
	task.spawn(function()
		local at = s.CFrame
		for k = 1, 7 do
			s.CFrame = at * CFrame.new((math.random() - 0.5) * 0.25, -0.05 * k, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.03)
			task.wait(H.CrumbleTime / 7)
		end
		cracked[s] = nil
		CollectionService:RemoveTag(s, "Crumble")
		fx("rock", s.Position)
		s.CanCollide = false; s.Anchored = false
		s.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 3
		Debris:AddItem(s, 4)
	end)
end

---------------------------------------------------------------- катится, качается, бьёт
local WORDS = { RollLog = "A log rolled into the sled!", RollRock = "A boulder smashed into the sled!", CandyHammer = "The giant candy hit the sled!", GeyserVent = "A geyser threw the sled up!", FirePile = "The sled is on fire!",
	Gumball = "A giant gumball smashed into the sled!", RollGear = "A giant gear rolled into the sled!", PressHead = "The press crushed the sled!" }
local FOOT = { RollLog = "A log knocked you down!", RollRock = "A boulder knocked you down!", CandyHammer = "Whack! Wait for the candy to swing away", GeyserVent = "The geyser scalded you!", FirePile = "Fire! Wait until it goes down",
	Gumball = "A giant gumball knocked you down!", RollGear = "A giant gear knocked you down!", PressHead = "Squash! Go when the press is up" }
local flameAt = 0
-- разбитые сани, застрявшие на пути, не бьём снова и снова: пока не отъехали, есть время собрать детали
local REST, AWAY = 25, 30
local struckAt, struckPos = -REST, Vector3.zero
local function moving(m: Model, F: any, list: {any}, sled: Model?, base: BasePart?)
	local t = workspace:GetServerTimeNow()
	local cf, power = Movers.at(m, t)
	local kind = m:GetAttribute("Mover")
	if power < 2 then return end
	local name = m.Name
	local pos, r = cf.Position, 0
	if kind == "Vent" then r = m:GetAttribute("Radius") :: number
	else
		r = m:GetAttribute("R") :: number
		if kind == "Swing" then pos = (cf * CFrame.new(0, -(m:GetAttribute("Arm") :: number), 0)).Position end
	end
	if name == "SporePod" then
		-- споры не бьют, а кружат голову: руль работает наоборот (SledController), пешком идёшь медленно
		local onSled = base ~= nil and touchesSled(base, pos, r - 2)
		local caught = onSled and os.clock() > sporeAt
		if caught then sporeAt = os.clock() + H.Dizzy + 1; Remotes.Notify:FireAllClients("Dizzy spores! Left is right, right is left", "warn") end
		for _, w in list do
			if (if w.riding then caught else (w.root.Position - pos).Magnitude < r and ((w.p:GetAttribute("DizzyUntil") :: number?) or 0) < t) then
				w.p:SetAttribute("DizzyUntil", t + H.Dizzy)
				;(w.char:FindFirstChildOfClass("Humanoid") :: Humanoid):TakeDamage(H.SporeDamage)
				if not w.riding then w.p:SetAttribute("FoodSpeed", 0.55); w.p:SetAttribute("FoodSpeedUntil", t + H.Dizzy); Remotes.Notify:FireClient(w.p, "Dizzy spores! Hold on a moment", "warn") end
			end
		end
		return
	end
	-- бревно длинное: ближайшая его точка
	local half = ((m:GetAttribute("Len") :: number?) or 0) / 2 - r * 0.6
	local axis = (m:GetAttribute("CF") :: CFrame).LookVector
	local function near(q: Vector3): Vector3 return if half > 0 then pos + axis * math.clamp((q - pos):Dot(axis), -half, half) else pos end
	if base and sled and not sled:GetAttribute("Broken") and touchesSled(base, near(base.Position), r) then
		if name == "FirePile" then
			if os.clock() > flameAt then
				flameAt = os.clock() + H.FireEvery
				SledLook.damage(sled, H.FireWear, pos)
				for _, w in list do if w.riding then w.char:SetAttribute("HurtBy", "fire"); w.char:SetAttribute("HurtAt", os.clock()); scorch(w.p, Config.Heat.FireHit); (w.char:FindFirstChildOfClass("Humanoid") :: Humanoid):TakeDamage(H.FireDamage) end end
				Remotes.Notify:FireAllClients(WORDS[name], "bad")
			end
		elseif os.clock() - struckAt < REST and os.clock() - struckAt > 1 and (base.Position - struckPos).Magnitude < AWAY then -- передышка
		elseif name == "GeyserVent" then struckAt, struckPos = os.clock(), base.Position; for _, w in list do if w.riding then scorch(w.p, Config.Heat.Geyser) end end; F.hitSled(H.GeyserCrash, pos - Vector3.yAxis * 4, WORDS[name])
		else struckAt, struckPos = os.clock(), base.Position; F.hitSled((m:GetAttribute("Hit") :: number?) or 45, pos, WORDS[name] or "The sled was hit!") end
	end
	for _, w in list do
		if not w.riding and (w.root.Position - near(w.root.Position)).Magnitude < r + (if kind == "Vent" then 0 else 1.6) then
			F.hurt(w, pos, if name == "FirePile" then H.FireDamage * 2 else H.MoverDamage, 0, if name == "GeyserVent" then 60 else 34, FOOT[name])
		end
	end
end

local moveT = 0
RunService.Heartbeat:Connect(function(dt: number)
	moveT += dt
	if moveT < 0.05 then return end
	moveT = 0
	local F = RunState.field
	local all = CollectionService:GetTagged("Mover")
	if #all == 0 or not F.people then return end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local list = F.people()
	for _, m in all do
		if not m:IsA("Model") or not on(m) then continue end
		local at = (m:GetAttribute("CF") :: CFrame).Position
		local close = base ~= nil and (base.Position - at).Magnitude < 130
		if not close then for _, w in list do if (w.root.Position - at).Magnitude < 130 then close = true break end end end
		if close then moving(m, F, list, sled, base) end
	end
end)

while true do
	task.wait(0.2)
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	local F = RunState.field
	if F.people then
		for _, z in CollectionService:GetTagged("RoadTrap") do if z:IsA("BasePart") and on(z) then trap(z, F, sled, base) end end
		for _, s in CollectionService:GetTagged("Crumble") do if s:IsA("BasePart") and on(s) then crumble(s, F, base) end end
	end
	for _, box in CollectionService:GetTagged("Lava") do
		if not box:IsA("BasePart") or not box:IsDescendantOf(workspace) then continue end
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if char and root and hum and hum.Health > 0 and not hum.SeatPart and (burnAt[p] or 0) < os.clock() and inside(box, root.Position, 3.5) then
				burnAt[p] = os.clock() + H.LavaEvery
				scorch(p, Config.Heat.Lava)
				char:SetAttribute("HurtBy", "lava"); char:SetAttribute("HurtAt", os.clock())
				hum:TakeDamage(if box:GetAttribute("River") then 100 else H.LavaDamage)
				local away = (root.Position - box.Position) * Vector3.new(1, 0, 1)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				Ragdoll.enable(char, away * 48 + Vector3.yAxis * 42)
				Ragdoll.recover(char, 1.2, 4)
				Remotes.Notify:FireClient(p, "🔥 Lava burns! Stay on the edge", "bad")
			end
		end
		if base and sled and not sled:GetAttribute("Broken") and os.clock() > sledAt and inside(box, base.Position, 5) then
			sledAt = os.clock() + 4
			if box:GetAttribute("River") then
				RunState.ReturnSled:Fire("The sled fell into the lava! What is left is back on the road.", true, "fell into the lava")
				continue
			end
			local away = (base.Position - box.Position) * Vector3.new(1, 0, 1)
			away = if away.Magnitude > 0.1 then away.Unit else base.CFrame.LookVector
			RunState.ForceCrash:Fire(H.LavaCrash, away * 45 + Vector3.yAxis * 25)
			Remotes.Notify:FireAllClients("🔥 The sled hit the lava!", "bad")
		end
	end
end
