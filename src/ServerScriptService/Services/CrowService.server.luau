--!strict
-- Этап 2.3: вороны-воришки. Стая из 3 ворон раз в 2–3 участка налетает на сани,
-- каждая хватает один незакреплённый предмет из багажника (сани или прицеп) и улетает
-- от дороги на 80–120 studs. Попал в ворону — она роняет предмет; не попал — предмет
-- падает там, где ворона пропала. Закреплённые (Attached) и предметы в руках не трогают.
-- Вороны лежат в workspace.Wolves: по ним работает прицел и выстрелы (RunState.WolfShot).
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local anyConfig: any = Config
local C = anyConfig.Enemies and anyConfig.Enemies.Crows or {
	Enabled = true, Every = {2, 3}, Count = 3, HP = 1, FlyAway = {80, 120},
}
if C.Enabled == false then
	return
end

local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()
local SCALE = 0.85
local APPROACH_SPEED = 82
local ESCAPE_SPEED = 24 -- медленнее: 3.5–5 секунд, чтобы успеть выстрелить

local folder = workspace:FindFirstChild("Wolves")
if not folder or not folder:IsA("Folder") then
	local ok, got = pcall(function() return workspace:WaitForChild("Wolves", 8) end)
	folder = if ok and got and got:IsA("Folder") then got else nil
end
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Wolves"
	folder.Parent = workspace
end

local modelsRoot = ServerStorage:FindFirstChild("Models")
local crowSource = modelsRoot and modelsRoot:FindFirstChild("Crow")
if not crowSource then
	local enemies = modelsRoot and modelsRoot:FindFirstChild("Enemies")
	crowSource = enemies and enemies:FindFirstChild("Crow")
end
local birdSource = modelsRoot and modelsRoot:FindFirstChild("Creatures")
birdSource = birdSource and birdSource:FindFirstChild("Bird")

---------------------------------------------------------------- модель
type PartInfo = { part: BasePart, base: CFrame, wing: number, head: boolean? }
type Crow = {
	model: Model,
	body: BasePart,
	parts: {PartInfo},
	pos: Vector3,
	dir: Vector3,
	state: string, -- approach / escape
	slot: number,
	age: number,
	delay: number,
	target: Model?,
	item: Model?,
	escapeTarget: Vector3,
	escapeAt: number,
	hp: number,
	flap: number,
}

local function fallbackBody(m: Model, body: BasePart): {PartInfo}
	local list: {PartInfo} = {}
	local function add(name: string, size: Vector3, base: CFrame, color: Color3, wing: number)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = base
		p.Color = color; p.Material = Enum.Material.SmoothPlastic; p.Anchored = true
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Parent = m
		table.insert(list, { part = p, base = base, wing = wing })
	end
	body.Transparency = 0
	body.Size = Vector3.new(1.6, 1.4, 3.2)
	body.Color = Color3.fromRGB(34, 36, 44)
	body.Material = Enum.Material.Fabric
	add("WingL", Vector3.new(3.6, 0.28, 1.7), CFrame.new(-2.0, 0.35, 0), Color3.fromRGB(26, 28, 36), -1)
	add("WingR", Vector3.new(3.6, 0.28, 1.7), CFrame.new(2.0, 0.35, 0), Color3.fromRGB(26, 28, 36), 1)
	add("Beak", Vector3.new(0.5, 0.4, 1.0), CFrame.new(0, -0.1, -2.0), Color3.fromRGB(86, 88, 96), 0)
	return list
end

local function buildCrow(): (Model, BasePart, {PartInfo})
	local m = Instance.new("Model"); m.Name = "Crow"
	local body = Instance.new("Part"); body.Name = "Body"
	body.Size = Vector3.new(2.0, 2.2, 3.2)
	body.Transparency = 1; body.Anchored = true; body.CanCollide = false
	body.CanQuery = false; body.CanTouch = false; body.CastShadow = false
	body.Parent = m
	m.PrimaryPart = body

	local list: {PartInfo} = {}
	local src = if crowSource and crowSource:IsA("Model") then crowSource elseif birdSource and birdSource:IsA("Model") then birdSource else nil
	if src then
		local look = src:Clone()
		look:ScaleTo(SCALE)
		look:PivotTo(CFrame.new())
		local skin = look:FindFirstChild("Skin")
		if skin and skin:IsA("BasePart") then
			-- ворона на костях: крыльями машет у игрока BeastFX
			skin.Anchored = false; skin.CanCollide = false; skin.CanQuery = false; skin.CanTouch = false; skin.Massless = true
			local w = Instance.new("Weld"); w.Part0 = body; w.Part1 = skin; w.C0 = skin.CFrame; w.Parent = skin
			skin.Parent = m
			m:SetAttribute("Live", true); m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			look:Destroy()
			return m, body, list
		end
		for _, d in look:GetDescendants() do
			if d:IsA("BasePart") then
				local cf = d.CFrame
				d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
				if src == birdSource then
					-- запасной путь: Bird из Creatures, перекрашиваем в чёрный на месте
					if string.find(string.lower(d.Name), "beak") then d.Color = Color3.fromRGB(86, 88, 96)
					else d.Color = Color3.fromRGB(34, 36, 44) end
				end
				local wing = 0
				if string.find(d.Name, "WingL") then wing = -1
				elseif string.find(d.Name, "WingR") then wing = 1 end
				d.Parent = m
				table.insert(list, { part = d, base = cf, wing = wing, head = string.find(d.Name, "Head") ~= nil })
			end
		end
		look:Destroy()
	else
		list = fallbackBody(m, body)
	end
	return m, body, list
end

local function placeCrow(crow: Crow, dt: number)
	if #crow.parts == 0 then
		local f = crow.dir * Vector3.new(1, 0, 1) -- наклон на взлёте делает BeastFX
		crow.body.CFrame = CFrame.lookAlong(crow.pos, if f.Magnitude > 0.05 then f.Unit else crow.body.CFrame.LookVector)
		return
	end
	local root = CFrame.lookAt(crow.pos, crow.pos + (if crow.dir.Magnitude > 0.01 then crow.dir else Vector3.new(0, 0, -1)))
	crow.body.CFrame = root
	crow.flap += dt * (if crow.state == "escape" then 15 else 11)
	local flap = math.sin(crow.flap) * 32
	-- корпус клюёт в такт взмахам, голова вертится, высматривая груз
	local tilt = CFrame.Angles(math.rad(5 * math.sin(crow.flap + 1)), 0, 0)
	local neck = CFrame.new(0, 0.15 * SCALE, -0.7 * SCALE)
	local headCF = neck * CFrame.Angles(math.rad(-5 * math.sin(crow.flap + 1)), math.rad(25 * math.sin(crow.age * 1.7 + crow.slot)), 0) * neck:Inverse()
	root = root * tilt
	for _, info in crow.parts do
		local cf = info.base
		if info.head then
			info.part.CFrame = root * headCF * cf
		elseif info.wing ~= 0 then
			local sx = (if cf.X < 0 then -0.5 else 0.5) * SCALE -- плечо с той стороны, где крыло
			local pivot = CFrame.new(sx, 0.15 * SCALE, 0)
			local localCF = pivot * CFrame.Angles(0, 0, math.rad(info.wing * flap)) * pivot:Inverse() * cf
			info.part.CFrame = root * localCF
		else
			info.part.CFrame = root * cf
		end
	end
end

---------------------------------------------------------------- груз
local function looseCandidates(base: BasePart): {Model}
	local list: {Model} = {}
	local sled = base.Parent
	local apron = Config.Cargo.AttachZone
	local trailer = sled and sled:FindFirstChild("TrailerBody", true)
	local tz = Config.Trailer and Config.Trailer.AttachZone

	local function inZone(pos: Vector3): boolean
		local lp = base.CFrame:PointToObjectSpace(pos)
		if lp.X >= apron.Min.X - 1 and lp.X <= apron.Max.X + 1
			and lp.Y >= apron.Min.Y - 1 and lp.Y <= apron.Max.Y + 1
			and lp.Z >= apron.Min.Z - 1 and lp.Z <= apron.Max.Z + 1 then return true end
		if trailer and trailer:IsA("BasePart") and tz then
			local lt = (trailer :: BasePart).CFrame:PointToObjectSpace(pos)
			if lt.X >= tz.Min.X - 1 and lt.X <= tz.Max.X + 1
				and lt.Y >= tz.Min.Y - 1 and lt.Y <= tz.Max.Y + 1
				and lt.Z >= tz.Min.Z - 1 and lt.Z <= tz.Max.Z + 1 then return true end
		end
		return false
	end

	for _, m in CollectionService:GetTagged("Prop") do
		if m:IsA("Model") and m.PrimaryPart and m:IsDescendantOf(workspace) then
			if m:GetAttribute("Attached") ~= true and m:GetAttribute("Holder") == nil
				and m:GetAttribute("CrowCarried") ~= true and inZone(m.PrimaryPart.Position) then
				table.insert(list, m)
			end
		end
	end
	return list
end

-- Захват: если Opus добавил RunState.CrowTake (событие PropService) — спрашиваем его;
-- иначе серверный fallback для незакреплённого предмета (Attached не true, Holder nil).
local function takeItem(crow: Crow, prop: Model): boolean
	if not prop or not prop.Parent or not prop.PrimaryPart then return false end
	if prop:GetAttribute("Attached") == true or prop:GetAttribute("Holder") ~= nil or prop:GetAttribute("CrowCarried") == true then return false end
	local ev = (RunState :: any).CrowTake
	if ev then
		local ok, allowed = pcall(function() return ev:Invoke(prop) end)
		if not ok or allowed == false then return false end
	end
	prop:SetAttribute("CrowCarried", true)
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = true end
	end
	crow.item = prop
	return true
end

local function dropCarried(crow: Crow, pos: Vector3, vel: Vector3?)
	local prop = crow.item
	crow.item = nil
	if not prop or not prop.Parent then return end
	prop:SetAttribute("CrowCarried", nil)
	if prop.PrimaryPart then prop:PivotTo(CFrame.new(pos)) end
	for _, d in prop:GetDescendants() do
		if d:IsA("BasePart") then d.Anchored = false end
	end
	local h = prop.PrimaryPart
	if h then
		h.AssemblyLinearVelocity = vel or Vector3.zero
		h.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
	end
end

local function groundBelow(pos: Vector3, exclude: {Instance}): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -260, 0), params)
	return if hit then hit.Position + Vector3.new(0, 2.5, 0) else pos - Vector3.new(0, 20, 0)
end

---------------------------------------------------------------- стая
local crows: {Crow} = {}
local nextStage: number? = nil
local lastRaid = 0

local function clearRaid(killItems: boolean)
	for _, c in crows do
		if c.item then
			if killItems and c.item.Parent then
				c.item:Destroy()
			else
				dropCarried(c, c.pos, nil)
			end
		end
		c.model:Destroy()
	end
	table.clear(crows)
end

local function beginEscape(c: Crow, base: BasePart, carry: boolean)
	c.state = "escape"
	local right = base.CFrame.RightVector
	local fwd = base.CFrame.LookVector * Vector3.new(1, 0, 1)
	local side = if c.slot % 2 == 0 then 1 else -1
	local away = (right * side + fwd * rng:NextNumber(-0.25, 0.25))
	away = if away.Magnitude > 0.1 then away.Unit else right
	local range = C.FlyAway or {80, 120}
	local dist = rng:NextNumber(tonumber(range[1]) or 80, tonumber(range[2]) or 120)
	c.escapeTarget = base.Position + away * dist + Vector3.new(0, 26 + c.slot * 4, 0)
	c.escapeAt = c.age + (if carry then 10 else 6)
end

local function spawnRaid(base: BasePart)
	clearRaid(false)
	local count = math.clamp(tonumber(C.Count) or 3, 1, 6)
	local candidates = looseCandidates(base)
	-- перемешиваем, чтобы вороны не всегда тащили первый предмет
	for i = #candidates, 2, -1 do
		local j = rng:NextInteger(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end
	local fwd = base.CFrame.LookVector * Vector3.new(1, 0, 1)
	fwd = if fwd.Magnitude > 0.1 then fwd.Unit else Vector3.new(0, 0, -1)
	local right = fwd:Cross(Vector3.yAxis)
	for i = 1, count do
		local model, body, parts = buildCrow()
		local side = i - (count + 1) / 2
		local pos = base.Position - fwd * (36 + i * 4) + right * (side * 11) + Vector3.new(0, 20 + i * 2, 0)
		local dir = ((base.Position + Vector3.new(0, 8, 0)) - pos)
		dir = if dir.Magnitude > 0.1 then dir.Unit else fwd
		local c: Crow = {
			model = model, body = body, parts = parts, pos = pos, dir = dir,
			state = "approach", slot = i, age = 0, delay = (i - 1) * 0.35,
			target = candidates[i], item = nil, escapeTarget = pos,
			escapeAt = 0, hp = tonumber(C.HP) or 1, flap = i * 1.7,
		}
		model:SetAttribute("Crow", true)
		model.Parent = folder
		placeCrow(c, 0)
		table.insert(crows, c)
	end
	lastRaid = time()
	Remotes.Notify:FireAllClients("Crows! They steal loose cargo — shoot them", "warn")
end

local function removeCrow(index: number)
	local c = table.remove(crows, index) :: Crow
	c.model:Destroy()
end

local function killCrow(c: Crow, by: Player?, dir: Vector3?)
	c.model:SetAttribute("Dead", true)
	if c.item then
		local id = c.item:GetAttribute("ItemId") :: string?
		local def = id and (Config.Cargo.Items :: any)[id]
		dropCarried(c, c.pos, (if dir then dir * 10 else Vector3.zero) + Vector3.new(0, 4, 0))
		if by then
			local what = if def then (" " .. tostring(def.Icon) .. " " .. tostring(def.Title)) else ""
			Remotes.Notify:FireAllClients(("%s shot a crow! It dropped the%s cargo"):format(by.DisplayName, what), "good")
		end
	elseif by then
		Remotes.Notify:FireAllClients(("%s shot a crow down!"):format(by.DisplayName), "good")
	end
	if by then RunState.addScrap(rng:NextInteger(2, 4)) end -- блестящее, что она натаскала
	for i, c2 in crows do
		if c2 == c then table.remove(crows, i); break end
	end
	if #c.parts == 0 then Debris:AddItem(c.model, 5) else c.model:Destroy() end -- на костях: падает кувырком у игрока
end

---------------------------------------------------------------- выстрелы и взрывы
RunState.WolfShot.Event:Connect(function(by: Player, model: Model, damage: number, dir: Vector3)
	for _, c in crows do
		if c.model == model then
			c.hp -= damage
			if c.hp <= 0 then killCrow(c, by, dir) end
			return
		end
	end
end)

RunState.Blast.Event:Connect(function(by: Player, pos: Vector3, radius: number, _damage: number)
	for i = #crows, 1, -1 do
		local c = crows[i]
		if (c.pos - pos).Magnitude < radius then killCrow(c, by, (c.pos - pos)) end
	end
end)

RunState.RunReset.Event:Connect(function()
	clearRaid(true)
	nextStage = nil
	lastRaid = 0
end)

-- админка и проверки из Studio: workspace:SetAttribute("DebugCrows", os.clock()) запускает налёт сразу, "clear" убирает ворон
workspace:GetAttributeChangedSignal("DebugCrows"):Connect(function()
	if workspace:GetAttribute("DebugCrows") == "clear" then clearRaid(false) return end
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart
	if base and #crows == 0 then spawnRaid(base) end
end)

---------------------------------------------------------------- обновление
RunService.Heartbeat:Connect(function(dt)
	local now = time()
	local state = RunState.get("State")
	local sled = RunState.sled()
	local base = sled and sled.PrimaryPart

	-- запуск налёта: раз в 2–3 участка, только на ходу и если есть что тащить
	if #crows == 0 then
		if C.Enabled == false or state ~= "Riding" or not base then return end
		local stage = tonumber(RunState.get("Stage")) or 1
		if nextStage == nil then
			local every = C.Every or {2, 3}
			nextStage = stage + rng:NextInteger(tonumber(every[1]) or 2, tonumber(every[2]) or 3)
			return
		end
		if stage >= (nextStage :: number) and now - lastRaid > 8 then
			if #looseCandidates(base) > 0 then
				spawnRaid(base)
			else
				local every = C.Every or {2, 3}
				nextStage = stage + rng:NextInteger(tonumber(every[1]) or 2, tonumber(every[2]) or 3)
			end
		end
		return
	end

	-- летим: approach — к багажнику, escape — от дороги на 80–120 studs и исчезаем
	for i = #crows, 1, -1 do
		local c = crows[i]
		c.age += dt
		if c.state == "approach" then
			if not base or state ~= "Riding" then
				-- сани остановились/пропали: улетаем без добычи
				if base then beginEscape(c, base, false) else dropCarried(c, c.pos, nil); removeCrow(i); continue end
			else
				local slotSide = c.slot - 2
				local dest = base.CFrame:PointToWorldSpace(Vector3.new(slotSide * 2.4, 7 + c.slot * 1.2, 11))
				if c.age >= c.delay then
					local flat = dest - c.pos
					local dist = flat.Magnitude
					if dist > 0.05 then c.dir = flat.Unit end
					-- догоняем сани на любой их скорости
					local step = math.min((APPROACH_SPEED + base.AssemblyLinearVelocity.Magnitude) * dt, dist)
					c.pos += c.dir * step
					if dist < 5 or c.age > c.delay + 5 then
						local got = false
						local target = c.target
						if target and target.Parent and target.PrimaryPart then
							if target:GetAttribute("Attached") ~= true and target:GetAttribute("Holder") == nil
								and target:GetAttribute("CrowCarried") ~= true then
								got = takeItem(c, target)
							end
						end
						beginEscape(c, base, got)
					end
				else
					c.pos += Vector3.new(0, math.sin(c.age * 4 + c.slot) * 0.4, 0)
				end
			end
		else
			local flat = c.escapeTarget - c.pos
			local dist = flat.Magnitude
			if dist > 0.05 then c.dir = flat.Unit end
			c.pos += c.dir * math.min(ESCAPE_SPEED * dt, dist)
			if c.item then
				local carryCF = CFrame.lookAt(c.pos - Vector3.new(0, 2.1, 0), c.pos - Vector3.new(0, 2.1, 0) + c.dir)
				c.item:PivotTo(carryCF)
			end
			if dist < 4 or c.age > c.escapeAt then
				if c.item then
					local exclude: {Instance} = {c.model}
					if sled then table.insert(exclude, sled) end
					for _, q in Players:GetPlayers() do if q.Character then table.insert(exclude, q.Character) end end
					local spot = groundBelow(c.escapeTarget, exclude)
					dropCarried(c, spot, Vector3.zero)
				end
				removeCrow(i)
				continue
			end
		end
		placeCrow(c, dt)
	end
end)
