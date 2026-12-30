--!strict
-- Тепло: убывает в пути, растёт у костра. На нуле игрок замерзает, товарищ может отогреть.
-- Жара (Config.Heat, атрибут Heat 0..100): в жаркой местности тепло не тратится, зато растёт жара; на 100 игрок горит,
-- пока не остынет — в тени, в воде (детали с меткой HeatZone, атрибут HeatRate), от холодного питья или с помощью товарища.
-- RunInfo.Hot — насколько жарко сейчас (0..1, nil — не жарко): по нему шкала HEAT и вид погоды.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shelter = require(ReplicatedStorage.Shared.Shelter)
local RunState = require(script.Parent.RunState)
local W = Config.Warmth
local HT = Config.Heat
local CB = Config.ClassBonus
local DN = Config.DayNight
local Remotes = ReplicatedStorage.Remotes

local function isFirekeeper(p: Player): boolean return p:GetAttribute("Class") == "Firekeeper" end

local function nearFire(pos: Vector3): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if f:IsA("BasePart") and (f.Position - pos).Magnitude <= W.FireRadius then return true end
	end
	return false
end

-- стоит прямо в костре (горящем: у угля есть пламя Fire)
local function inFlame(root: BasePart): boolean
	for _, f in CollectionService:GetTagged("Campfire") do
		if not f:IsA("BasePart") or not f:FindFirstChildOfClass("Fire") then continue end
		local off = root.Position - f.Position
		if (off * Vector3.new(1, 0, 1)).Magnitude < math.max(f.Size.X, f.Size.Z) / 2 + W.FlameReach and off.Y > -2 and off.Y < 6 then return true end
	end
	return false
end

local function setFrozen(char: Model, frozen: boolean)
	if (char:GetAttribute("Frozen") == true) == frozen then return end
	char:SetAttribute("Frozen", frozen)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum then
		hum.WalkSpeed = if frozen then 0 else 16
		hum.JumpHeight = if frozen then 0 else 7.2
	end
	if not frozen then char:SetAttribute("ThawAt", nil) end
	-- ледяную глыбу рисует у каждого игрока FreezeFX
	local prompt = root and root:FindFirstChild("ThawPrompt", true) :: ProximityPrompt?
	if prompt then prompt.Enabled = frozen end
	local p = Players:GetPlayerFromCharacter(char)
	if frozen and p then Remotes.Notify:FireAllClients(p.DisplayName .. " froze! Look at them and hold E to warm them up", "warn") end
end

---------------------------------------------------------------- жара
local function heatOf(p: Player): number return (p:GetAttribute("Heat") :: number?) or 0 end
local FLAME = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 30)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 16)) })
local function flame(limb: BasePart, big: boolean)
	local e = Instance.new("ParticleEmitter"); e.Name = "HeatFire"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"; e.Color = FLAME; e.LightEmission = 0.55; e.LightInfluence = 0
	local k = if big then 1 else 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.8 * k), NumberSequenceKeypoint.new(1, 0.7 * k) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(2, 4); e.Acceleration = Vector3.new(0, 7, 0); e.Lifetime = NumberRange.new(0.4, 0.8); e.Rate = if big then 50 else 26
	e.SpreadAngle = Vector2.new(25, 25); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-60, 60); e.Parent = limb
end
local function setBurning(char: Model, on: boolean)
	if (char:GetAttribute("Burning") == true) == on then return end
	char:SetAttribute("Burning", if on then true else nil)
	local root = char:FindFirstChild("HumanoidRootPart")
	local prompt = root and root:FindFirstChild("DousePrompt", true) :: ProximityPrompt?
	if prompt then prompt.Enabled = on end
	for _, name in {"UpperTorso", "Torso", "Head", "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg"} do
		local limb = char:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then continue end
		local old = limb:FindFirstChild("HeatFire")
		if on and not old then
			flame(limb, name == "UpperTorso" or name == "Torso")
		elseif not on and old then old:Destroy() end
	end
	local p = Players:GetPlayerFromCharacter(char)
	if on and p then Remotes.Notify:FireAllClients(("🔥 %s is burning! Shade, water or a cold drink!"):format(p.DisplayName), "bad") end
end
local function hotNow(state: any): number
	local sec = RunState.section
	if not sec or not sec.biome or (state ~= "Riding" and state ~= "Camp") then return 0 end
	return sec.biome.hot or 0
end
-- вода остужает, горячий источник греет: сумма по деталям, внутри которых стоит игрок
local function zoneRate(pos: Vector3): number
	local sum = 0
	for _, z in CollectionService:GetTagged("HeatZone") do
		if not z:IsA("BasePart") then continue end
		local lp = z.CFrame:PointToObjectSpace(pos)
		if math.abs(lp.X) < z.Size.X / 2 and math.abs(lp.Y) < z.Size.Y / 2 + 1 and math.abs(lp.Z) < z.Size.Z / 2 then sum += (z:GetAttribute("HeatRate") :: number?) or 0 end
	end
	return sum
end
local shadeRay = RaycastParams.new(); shadeRay.FilterType = Enum.RaycastFilterType.Exclude
local function shaded(root: BasePart, char: Model): boolean
	local skip: {Instance} = {char}
	local sled = RunState.sled()
	if sled then table.insert(skip, sled) end
	shadeRay.FilterDescendantsInstances = skip
	return workspace:Raycast(root.Position + Vector3.yAxis * 2, Vector3.yAxis * 42, shadeRay) ~= nil
end
-- сколько жары прибавляется в секунду
local function heatRate(p: Player, char: Model, root: BasePart, hum: Humanoid, hot: number, state: any, fire: boolean): number
	if hot <= 0 then return -HT.Away end
	if state == "Camp" then return -HT.Camp end
	local seat = hum.SeatPart
	if not seat and not fire and shaded(root, char) then return -HT.Shade end
	local rate = (if seat then HT.Riding else HT.OnFoot) * hot * ((RunState.get("HeatMul") :: number?) or 1) * RunState.mul("Cold")
	if RunState.get("Night") then rate *= HT.Night end
	if isFirekeeper(p) then rate *= CB.FirekeeperDrain end
	local sled = RunState.sled()
	if seat and sled and seat:IsDescendantOf(sled) then
		if root.AssemblyLinearVelocity.Magnitude > HT.BreezeAt then rate *= HT.Breeze end
		if sled:GetAttribute("BlizzardColdMul") then rate *= HT.Canopy end -- тент даёт тень
		if ((sled:GetAttribute("WarmMul") :: number?) or 1) < 0.99 then rate *= HT.Cabin end -- «Cozy Cabin» закрывает и от жары (после смены роли атрибут равен 1)
	end
	return rate + (if fire then HT.Fire else 0)
end
-- обжёгся у костра: ноги коротко горят
local singedAt: {[Player]: number} = {}
local function singe(p: Player, char: Model, hum: Humanoid, dt: number)
	if hum.Health <= W.FlameDamage * dt then char:SetAttribute("DeathCause", "burned in the campfire") end -- сцена гибели: огонь, а не падение
	hum:TakeDamage(W.FlameDamage * dt)
	if os.clock() - (singedAt[p] or 0) > 4 then Remotes.Notify:FireClient(p, "Ouch! Step out of the fire", "warn") end
	singedAt[p] = os.clock()
	for _, name in {"LeftLowerLeg", "RightLowerLeg", "Left Leg", "Right Leg"} do
		local limb = char:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") or limb:FindFirstChild("HeatFire") then continue end
		flame(limb, false)
		local e = limb:FindFirstChild("HeatFire") :: ParticleEmitter
		task.delay(0.9, function() e.Enabled = false; task.wait(0.9); e:Destroy() end)
	end
end
Players.PlayerRemoving:Connect(function(p) singedAt[p] = nil end)
local warned: {[Player]: boolean} = {}
Players.PlayerRemoving:Connect(function(p) warned[p] = nil end)

local function setupChar(p: Player, char: Model)
	char:SetAttribute("Frozen", false)
	-- вышел замёрзшим и вернулся: выход не греет
	local back = if p:GetAttribute("InLobby") then nil else RunState.back[p.UserId]
	if back then RunState.back[p.UserId] = nil; RunState.cold[p.UserId] = nil end
	p:SetAttribute("Warmth", back or W.Max)
	local kept = if p:GetAttribute("InLobby") then nil else RunState.heat[p.UserId]
	if kept then RunState.heat[p.UserId] = nil end
	p:SetAttribute("Heat", kept or math.min(heatOf(p), HT.Respawn))
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not root then return end
	-- спасают того, на кого смотрят: точку держит под прицелом и включает подсказку клиент (Interact)
	local spot = Instance.new("Attachment"); spot.Name = "AidSpot"; spot.Parent = root
	local douse = Instance.new("ProximityPrompt")
	douse.Name = "DousePrompt"; douse.ActionText = "Put out the fire"; douse.ObjectText = p.DisplayName
	douse.HoldDuration = HT.Douse; douse.MaxActivationDistance = W.AidRange; douse.RequiresLineOfSight = false
	douse.Enabled = false; douse.Parent = spot
	douse.Triggered:Connect(function(helper)
		if helper == p or not char:GetAttribute("Burning") then return end
		p:SetAttribute("Heat", HT.DouseTo)
		setBurning(char, false)
		Remotes.Notify:FireAllClients(helper.DisplayName .. " put out " .. p.DisplayName, "good")
	end)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ThawPrompt"; prompt.ActionText = "Warm up"; prompt.ObjectText = p.DisplayName
	prompt.HoldDuration = W.ThawTime; prompt.MaxActivationDistance = W.AidRange; prompt.RequiresLineOfSight = false
	prompt.Enabled = false; prompt.Parent = spot
	-- пока греют, лёд у всех на глазах тает (FreezeFX)
	local by: {[Player]: number} = {} -- кто греет и с какого времени: лёд тает по самому раннему
	local function melt()
		local now, first = workspace:GetServerTimeNow(), nil :: number?
		for h, t in by do
			if h.Parent ~= Players or now - t > W.ThawTime + 1 then by[h] = nil elseif not first or t < first then first = t end
		end
		char:SetAttribute("ThawAt", if char:GetAttribute("Frozen") then first else nil)
	end
	prompt.PromptButtonHoldBegan:Connect(function(helper)
		if helper == p or not char:GetAttribute("Frozen") then return end
		by[helper] = workspace:GetServerTimeNow()
		melt()
		task.delay(W.ThawTime + 1.2, melt) -- конец удержания мог и не прийти
	end)
	prompt.PromptButtonHoldEnded:Connect(function(helper) by[helper] = nil; melt() end)
	prompt.Triggered:Connect(function(helper)
		if helper == p then return end
		if not char:GetAttribute("Frozen") then return end
		-- помощник отдаёт половину своего тепла; замёрзший и погибший не помогают, погибшего не отогреть
		local hc, hum = helper.Character, char:FindFirstChildOfClass("Humanoid")
		if p.Character ~= char or not hum or hum.Health <= 0 or not hc or hc:GetAttribute("Frozen") then return end
		local has = (helper:GetAttribute("Warmth") :: number?) or 0
		local give = has / 2
		if give < 5 then
			Remotes.Notify:FireClient(helper, "You are too cold to share warmth. Light a fire!", "warn")
			return
		end
		helper:SetAttribute("Warmth", has - give * (if isFirekeeper(helper) then CB.FirekeeperShare else 1))
		p:SetAttribute("Warmth", math.min(W.Max, ((p:GetAttribute("Warmth") :: number?) or 0) + give))
		setFrozen(char, false)
		Remotes.Notify:FireAllClients(helper.DisplayName .. " shared warmth with " .. p.DisplayName, "good")
	end)
end

local function onPlayer(p: Player)
	p:SetAttribute("Warmth", W.Max)
	p.CharacterAdded:Connect(function(c) setupChar(p, c) end)
	if p.Character then task.spawn(setupChar, p, p.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do onPlayer(p) end

RunState.RunReset.Event:Connect(function()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Warmth", W.Max); p:SetAttribute("Heat", 0)
		if p.Character then setFrozen(p.Character, false); setBurning(p.Character, false) end
	end
end)

local DT = 0.25
local chillAt = -99 -- когда напоминали про замёрзшего на санях
while true do
	task.wait(DT)
	local state = RunState.get("State")
	local hot = hotNow(state)
	local shown = if hot > 0 then hot else nil
	if RunState.get("Hot") ~= shown then RunState.set("Hot", shown) end
	-- замёрзшие на санях студят остальных: везти их «грузом» и греть одного невыгодно
	local aboard, awake = 0, 0
	local sledNow = RunState.sled()
	for _, q in Players:GetPlayers() do
		local c = q.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if c and sledNow and h and h.Health > 0 and h.SeatPart and h.SeatPart:IsDescendantOf(sledNow) then
			aboard += 1
			if not c:GetAttribute("Frozen") then awake += 1 end
		end
	end
	local share = if awake > 0 then aboard / awake else 1
	if share > 1 and state == "Riding" and hot <= 0 and os.clock() - chillAt > 25 then
		chillAt = os.clock()
		for _, q in Players:GetPlayers() do
			local c = q.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if c and h and h.SeatPart and not c:GetAttribute("Frozen") then Remotes.Notify:FireClient(q, "A frozen friend chills the sled. Warm them up!", "warn") end
		end
	end
	local cozy: {Vector3} = {} -- тёплые подарки: греют всех рядом, и в санях тоже; два рядом теплее не делают
	for _, m in CollectionService:GetTagged("Gift") do
		if m:IsA("Model") and m:GetAttribute("ItemId") == "GiftCozy" and m:IsDescendantOf(workspace) then table.insert(cozy, m:GetPivot().Position) end
	end
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and root and hum and hum.Health > 0 and not p:GetAttribute("InScene") then -- смотрит катсцену (CutService): время для него стоит
			local warmth = (p:GetAttribute("Warmth") :: number?) or W.Max
			local delta = 0
			local fk = isFirekeeper(p)
			local fire = nearFire(root.Position)
			local lobby = p:GetAttribute("InLobby") == true
			if fire and not lobby and not hum.SeatPart and inFlame(root) then
				singe(p, char, hum, DT)
				if hum.Health <= 0 then Remotes.Notify:FireAllClients(("☠ %s stood in the fire for too long"):format(p.DisplayName), "bad") continue end
			end
			local heat = if lobby then 0 else math.clamp(heatOf(p) + (heatRate(p, char, root, hum, hot, state, fire) + zoneRate(root.Position)) * DT, 0, HT.Max)
			p:SetAttribute("Heat", heat)
			if heat >= HT.Max then setBurning(char, true) elseif heat <= HT.Calm then setBurning(char, false) end
			if heat >= HT.Warn and not warned[p] then
				warned[p] = true
				Remotes.Notify:FireClient(p, "You are overheating! Find shade, water or a cold drink", "warn")
			elseif heat < HT.Warn - 25 then warned[p] = nil end
			if char:GetAttribute("Burning") then
				hum:TakeDamage(HT.Damage * DT)
				if hum.Health <= 0 then Remotes.Notify:FireAllClients(("☠ %s burned up in the heat"):format(p.DisplayName), "bad") continue end
			end
			if fire then
				delta = W.GainAtFire * (if fk then CB.FirekeeperGain else 1) * (if RunState.get("Night") then DN.FireGainMul else 1)
			elseif hot > 0 and not lobby then
				delta = HT.WarmBack * hot -- в жару не мёрзнут
			elseif state == "Riding" and not lobby then
				local storm = (RunState.get("ColdMul") :: number?) or 1
				if storm > 1 and Shelter.roofed(char, RunState.sled()) then storm = 1 end -- в доме, пещере и тоннеле метель не студит
				local cold = storm * (if RunState.get("Night") then DN.ColdMul else 1) -- метель и ночь
				local far = W.FarCold * math.min(1, ((RunState.get("Distance") :: number?) or 0) / W.FarAt)
				cold += if hum.SeatPart then far else far / 4 -- чем ближе полюс, тем холоднее; пешком не так продувает
				if cold > 1 and hum.SeatPart then
					-- под тентом метель слабее
					local sled = RunState.sled()
					local canopy = sled and hum.SeatPart:IsDescendantOf(sled) and sled:GetAttribute("BlizzardColdMul") :: number?
					if canopy then cold = math.max(1, cold * canopy) end
				end
				-- роль саней «Cozy Cabin»: тем, кто сидит, теплее
				local ride = if hum.SeatPart then RunState.sled() else nil
				if ride and (hum.SeatPart :: BasePart):IsDescendantOf(ride) then cold *= ((ride:GetAttribute("WarmMul") :: number?) or 1) * share end
				delta = (if hum.SeatPart then -W.DrainRiding else -W.DrainOnFoot) * (if fk then CB.FirekeeperDrain else 1) * cold * RunState.mul("Cold")
			end
			if hot <= 0 and not lobby and not char:GetAttribute("Frozen") then
				for _, at in cozy do
					if (at - root.Position).Magnitude < Config.Gifts.Cozy.Range then delta += Config.Gifts.Cozy.Warm break end
				end
			end
			-- мёд: холод тянет тепло слабее, пока действует (PropService)
			if delta < 0 and ((p:GetAttribute("FoodInsulateUntil") :: number?) or 0) > workspace:GetServerTimeNow() then
				delta *= (p:GetAttribute("FoodInsulate") :: number?) or 1
			end
			warmth = math.clamp(warmth + delta * DT, 0, W.Max)
			p:SetAttribute("Warmth", warmth)
			if warmth <= 0 then
				setFrozen(char, true)
			elseif char:GetAttribute("Frozen") and warmth >= W.ThawTo then
				setFrozen(char, false)
			end
		end
	end
end
