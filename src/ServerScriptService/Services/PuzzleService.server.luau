--!strict
-- Загадки в местах у дороги (ставит PuzzleGen) и страницы дневника экспедиции.
--  Runes  — нажать четыре камня в порядке, который показан на стене; ошибся — гаснут, обдаёт холодом
--  Bunker — код из четырёх цифр на двери; он записан на листке (предмет BunkerNote), который лежит в доме по пути
--  Shrine — зажечь факелом четыре жаровни, пока первая не погасла: лёд растает
--  Vault  — держать нажатыми обе плиты: встать или положить что-то тяжёлое
--  Lab    — рычаги переключают соседние лампы, нужны все четыре
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local Dress = require(ServerStorage.Dress)
local Settle = require(ServerStorage.Settle)
local Z, J = Config.Puzzles, Config.Journal
local Remotes = ReplicatedStorage.Remotes
local Fx = Instance.new("RemoteEvent"); Fx.Name = "PuzzleFx"; Fx.Parent = Remotes
local rng = Random.new()

local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end
local function notifyAll(text: string, kind: string?) Remotes.Notify:FireAllClients(text, kind or "good") end
local function sound(kind: string, pos: Vector3) Fx:FireAllClients(kind, pos) end

local function ghost(name: string, cf: CFrame, parent: Instance, size: Vector3?): BasePart
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size or Vector3.one; p.CFrame = cf
	p.Transparency = 1; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Parent = parent
	return p
end
local function prompt(at: CFrame, parent: Instance, action: string, object: string, range: number, hold: number?): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action; pr.ObjectText = object; pr.HoldDuration = hold or 0
	pr.MaxActivationDistance = range; pr.RequiresLineOfSight = false
	pr.Parent = ghost("Spot", at, parent)
	return pr
end
local function named(m: Instance, name: string): {Model}
	local list = {}
	for _, d in m:GetChildren() do if d.Name == name and d:IsA("Model") then table.insert(list, d) end end
	return list
end
local function glow(m: Model, role: string, on: boolean, lit: Color3, dark: Color3)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name == role then
			d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			d.Color = if on then lit else dark
			local l = d:FindFirstChildOfClass("PointLight")
			if on and not l then l = Instance.new("PointLight"); (l :: PointLight).Color = lit; (l :: PointLight).Range = 14; (l :: PointLight).Brightness = 1.4; (l :: PointLight).Parent = d end
			if l then l.Enabled = on end
		end
	end
end
-- сдвинуть модель за время (двери, ворота, плиты)
local moving: {[Model]: number} = {}
local function slide(m: Model, to: CFrame, time: number, done: (() -> ())?)
	local id = (moving[m] or 0) + 1; moving[m] = id
	local from = m:GetPivot()
	task.spawn(function()
		local t = 0
		while t < 1 and m.Parent and moving[m] == id do
			t = math.min(1, t + RunService.Heartbeat:Wait() / time)
			m:PivotTo(from:Lerp(to, t * t * (3 - 2 * t)))
		end
		if not m.Parent then moving[m] = nil elseif moving[m] == id and done then done() end
	end)
end
-- дверь открыта: добыча за ней появляется, ящики отперты
local function reveal(m: Model)
	if m:GetAttribute("Revealed") then return end
	m:SetAttribute("Revealed", true)
	for _, d in m:GetDescendants() do
		if d:GetAttribute("Prize") then d:SetAttribute("Locked", nil) end
		local tag = d:GetAttribute("Held") :: string?
		if tag then d:SetAttribute("Held", nil); CollectionService:AddTag(d, tag) end
	end
end
-- загадка решена: награда всем
local function solve(m: Model, text: string, at: Vector3)
	if m:GetAttribute("Solved") then return end
	m:SetAttribute("Solved", true)
	reveal(m)
	RunState.giveAll(text .. " +{n} snowflakes", Z.Flakes, "good")
	sound("solved", at)
end
local function heldItem(p: Player): string?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == p.UserId and m:IsDescendantOf(workspace) then return m:GetAttribute("ItemId") :: string? end
	end
	return nil
end
local function near(pos: Vector3, r: number): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and (c:GetPivot().Position - pos).Magnitude < r then return true end
	end
	return false
end

local START: {[string]: (Model, CFrame) -> ()} = {}
local CYAN, STONE = Color3.fromRGB(96, 226, 255), Color3.fromRGB(44, 78, 92)

---------------------------------------------------------------- руны
function START.Runes(m, L)
	local kinds = {"A", "B", "C", "D"}
	rng:Shuffle(kinds)
	for i, k in kinds do Dress.place("RuneSign" .. k, L * CFrame.new(4.8 - (i - 1) * 3.2, 2.1, 19.4), m) end
	local got = 0
	local stones: {[string]: Model} = {}
	local busy = false
	for _, k in kinds do
		local s = named(m, "RuneStone" .. k)[1]
		if not s then return end
		stones[k] = s
		glow(s, "Rune", false, CYAN, STONE)
		local pr = prompt(s:GetPivot() * CFrame.new(0, 4, 0), s, "Touch", "the rune", 9)
		pr.Triggered:Connect(function(p: Player)
			if busy or m:GetAttribute("Solved") then return end
			if kinds[got + 1] == k then
				got += 1
				glow(s, "Rune", true, CYAN, STONE); pr.Enabled = false
				sound("rune" .. got, s:GetPivot().Position)
				if got == 4 then solve(m, "🔮 The runes awake!", L.Position) end
				return
			end
			busy = true
			for _, st in stones do glow(st, "Rune", true, Color3.fromRGB(255, 70, 60), STONE) end
			sound("wrong", s:GetPivot().Position)
			p:SetAttribute("Warmth", math.max(1, ((p:GetAttribute("Warmth") :: number?) or 100) - Z.WrongCold))
			notify(p, "A cold breath. The wall knows the order", "warn")
			task.delay(1.1, function()
				got = 0; busy = false
				for _, st in stones do
					glow(st, "Rune", false, CYAN, STONE)
					local q = st:FindFirstChildWhichIsA("ProximityPrompt", true); if q then q.Enabled = true end
				end
			end)
		end)
	end
end

---------------------------------------------------------------- бункер
local function digitFace(size: Vector3, cf: CFrame, parent: Instance, back: Color3, ink: Color3): (BasePart, TextLabel)
	local p = Instance.new("Part"); p.Name = "Digit"; p.Anchored = true; p.CanCollide = false; p.CanTouch = false
	p.Size = size; p.CFrame = cf; p.Color = back; p.Material = Enum.Material.Metal; p.Parent = parent
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 60
	sg.LightInfluence = 0.4; sg.Parent = p
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.FredokaOne
	t.TextScaled = true; t.TextColor3 = ink; t.Parent = sg
	return p, t
end
local ROMAN = {"I", "II", "III", "IV"}
-- Код записан на листке. Лист лежит в доме, мимо которого едут до бункера; нет такого дома — у брошенной палатки на обочине.
-- У самой двери листка не бывает. Пропал совсем (пропасть, участок убрали) — новый ляжет в палатке позади
-- Диски сами дверь не открывают: код проверяет ручка, а после ошибки замок заедает — подбирать бессмысленно
type Bunker = { m: Model, L: CFrame, code: number, where: string, at: number, found: boolean, wait: number, told: {[Player]: boolean} }
local bunkers: {Bunker} = {}
local UP = Vector3.yAxis
local HOUSE = { Hut = true, Gas = true, Dungeon = true, Lab = true, Sawmill = true, Lodge = true, Ship = true, Mine = true, Temple = true, Palace = true, Forge = true,
	BurntHall = true, Bathhouse = true, MushHouse = true, MushGrotto = true, MushVillage = true, ClockTower = true, Workshop = true }
local SHUT = { Bunker = true, Vault = true, Shrine = true } -- закрыты своей загадкой: листок туда не кладём

local function notes(): {Model}
	local list = {}
	for _, n in CollectionService:GetTagged("Prop") do
		if not n:IsA("Model") or n:GetAttribute("ItemId") ~= "BunkerNote" then continue end
		-- листок за спиной лежит в ServerStorage без PrimaryPart (BeltService), но он у игрока
		if n:GetAttribute("OnBelt") or (n.PrimaryPart and n:IsDescendantOf(workspace) and not n:GetAttribute("CrowCarried")) then table.insert(list, n) end
	end
	return list
end
local function owned(code: number): boolean
	for _, b in bunkers do if b.code == code then return true end end
	return false
end
local function newCode(): number
	while true do
		local code = 0
		for _ = 1, 4 do code = code * 10 + rng:NextInteger(1, 9) end
		local free = not owned(code)
		for _, n in notes() do if n:GetAttribute("Code") == code then free = false end end
		if free then return code end
	end
end
-- бункер ещё впереди или рядом
local function ahead(b: Bunker): boolean
	return ((b.m:GetAttribute("Dist") :: number?) or math.huge) > ((RunState.get("Distance") :: number?) or 0) - 300
end

-- места, мимо которых проедут до бункера: сначала дома, потом остальные, ближние чаще
local function hostsOf(b: Bunker): {Model}
	local dist, fork = (b.m:GetAttribute("Dist") :: number?) or 0, b.m:GetAttribute("Fork")
	local from = math.max((RunState.get("Distance") :: number?) or 0, (RunState.get("StartDist") :: number?) or 0) + Z.NoteAhead
	local list: {Model}, rank: {[Model]: number} = {}, {}
	for _, h in CollectionService:GetTagged("RoadPlace") do
		local kind, at, side = h:GetAttribute("Kind") :: string?, h:GetAttribute("Dist") :: number?, h:GetAttribute("Fork")
		if not h:IsA("Model") or not h:IsDescendantOf(workspace) or not kind or not at or SHUT[kind] or at < from or at > dist - Z.NoteGap then continue end
		if side ~= nil and (side ~= fork or h.Parent ~= b.m.Parent) then continue end -- стоит на другой дороге развилки
		rank[h] = (if HOUSE[kind] then 0 else 1e6) + (dist - at) * rng:NextNumber(0.5, 1.5)
		table.insert(list, h)
	end
	table.sort(list, function(x, y) return rank[x] < rank[y] end)
	return list
end

local floorRay = RaycastParams.new(); floorRay.FilterType = Enum.RaycastFilterType.Exclude; floorRay.RespectCanCollide = true
local solid = OverlapParams.new(); solid.FilterType = Enum.RaycastFilterType.Exclude; solid.RespectCanCollide = true; solid.MaxParts = 1
solid.FilterDescendantsInstances = { workspace.Terrain }
local function skipThings()
	local skip: {Instance} = CollectionService:GetTagged("Prop")
	for _, x in CollectionService:GetTagged("LootCrate") do table.insert(skip, x) end
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	local sled = RunState.sled(); if sled then table.insert(skip, sled) end
	floorRay.FilterDescendantsInstances = skip
end
-- листок ляжет сюда: ровно, свободно, и пол видимый (у построек бывают невидимые коробки, на них он висел бы в воздухе)
local function flat(hit: RaycastResult?, slope: number): boolean
	return hit ~= nil and hit.Normal.Y > slope and hit.Instance.Name ~= "Road" and hit.Material ~= Enum.Material.Water
		and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + UP * 1.3), Vector3.new(1.6, 1.8, 1.6), solid) == 0
		and math.abs(Settle.spot(hit.Position).Y - hit.Position.Y) < 0.5
end
-- пол внутри: в пределах видимости от вещей и ящиков, которые там уже лежат, — значит, до него можно дойти
local function floorIn(h: Model): RaycastResult?
	local pad = h:FindFirstChild("Pad")
	if not pad or not pad:IsA("BasePart") then return nil end
	local list: {Vector3} = {}
	for _, x in CollectionService:GetTagged("LootCrate") do
		if x:IsA("BasePart") and x:IsDescendantOf(h) and not x:GetAttribute("Locked") and not x:GetAttribute("NoLook") then table.insert(list, x.Position) end
	end
	for _, x in CollectionService:GetTagged("Prop") do
		if x:IsA("Model") and x.PrimaryPart and x.PrimaryPart.Anchored and not CollectionService:HasTag(x, "Gift") and (x.PrimaryPart.Position - pad.Position).Magnitude < 65 then
			table.insert(list, x.PrimaryPart.Position)
		end
	end
	if #list == 0 then return nil end
	skipThings()
	for try = 1, 120 do
		if try % 20 == 0 then task.wait(); skipThings() end
		local under = workspace:Raycast(list[rng:NextInteger(1, #list)] + UP * 0.3, UP * -9, floorRay)
		if not under then continue end
		local a = rng:NextNumber(0, 6.28)
		local eye, step = under.Position + UP * 1.4, Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(1.5, 7)
		if workspace:Raycast(eye, step, floorRay) then continue end -- за стеной
		local hit = workspace:Raycast(eye + step, UP * -6, floorRay)
		if not hit or not flat(hit, 0.95) then continue end
		if try <= 80 and not workspace:Raycast(hit.Position + UP, UP * 24, floorRay) then continue end -- сначала ищем под крышей
		return hit
	end
	return nil
end

local function putNote(b: Bunker, at: Vector3, up: Vector3, parent: Instance)
	local n = RunState.MakeProp:Invoke("BunkerNote", CFrame.new(at)) :: Model?
	local h = n and n.PrimaryPart
	if not n or not h then return end
	local a = rng:NextNumber(0, 6.28)
	n:PivotTo(CFrame.fromMatrix(at + up * 0.13, Vector3.new(math.cos(a), 0, math.sin(a)):Cross(up).Unit, up))
	h.Anchored = true -- лежит, пока не взяли, как вся добыча
	n:SetAttribute("Code", b.code)
	n.Parent = parent
end
-- точка дороги на d-м метре: место, направление, участок
local function roadAt(d: number): (Vector3?, Vector3?, any)
	for _, sec in RunState.sections do
		local sp = sec.spine
		if not sp or #sp < 2 or not sec.folder or not sec.folder.Parent or d < sp[1].dist or d > sp[#sp].dist then continue end
		for k = 1, #sp - 1 do
			local a, c = sp[k], sp[k + 1]
			if c.dist < d or c.dist - a.dist < 0.1 then continue end
			local dir = (c.pos - a.pos) * Vector3.new(1, 0, 1)
			if dir.Magnitude > 0.1 then return a.pos:Lerp(c.pos, math.clamp((d - a.dist) / (c.dist - a.dist), 0, 1)), dir.Unit, sec end
		end
	end
	return nil, nil, nil
end
-- брошенная палатка у дороги около d-го метра, листок — у чемодана перед ней. false — ровного места нет
local function camp(b: Bunker, d: number): boolean
	skipThings()
	for try = 1, 60 do
		if try % 15 == 0 then task.wait(); skipThings() end
		local p, dir, sec = roadAt(d + rng:NextNumber(-1, 1) * math.min(90, try * 3))
		if not p or not dir then continue end
		local out = Vector3.new(-dir.Z, 0, dir.X) * (if rng:NextNumber() < 0.5 then 1 else -1)
		local half = if sec.biome and sec.biome.width then sec.biome.width / 2 else 30
		local top = workspace:Raycast(p + out * (half + rng:NextNumber(13, 22)) + UP * 50, UP * -90, floorRay)
		if not top or top.Instance ~= workspace.Terrain or top.Material == Enum.Material.Water or top.Normal.Y < 0.93 or math.abs(top.Position.Y - p.Y) > 9 then continue end
		if #workspace:GetPartBoundsInBox(CFrame.new(top.Position + UP * 6), Vector3.new(16, 10, 16), solid) > 0 then continue end
		local case = workspace:Raycast(top.Position - out * 8 + dir * 2 + UP * 6, UP * -12, floorRay)
		local paper = workspace:Raycast(top.Position - out * 9 - dir * 1.5 + UP * 6, UP * -12, floorRay)
		if not case or not paper or not flat(paper, 0.85) then continue end
		Dress.put("Tent", CFrame.lookAlong(top.Position - UP * 0.25, -out), sec.folder, 1, -1)
		Dress.put("Suitcase", CFrame.lookAlong(case.Position, dir), sec.folder)
		putNote(b, paper.Position, paper.Normal, sec.folder)
		b.where = "by an old tent"; b.at = d
		return true
	end
	return false
end
-- нет дома по пути: палатка, как можно дальше от двери, но впереди саней
local function byRoad(b: Bunker)
	local dist = (b.m:GetAttribute("Dist") :: number?) or 0
	local here = math.max((RunState.get("Distance") :: number?) or 0, (RunState.get("StartDist") :: number?) or 0)
	local d = math.max(dist - Z.NoteGap - rng:NextNumber(0, 160), here + 60)
	if camp(b, math.min(d, dist - 90)) then return end
	for back = 120, 420, 60 do if camp(b, dist - back) then return end end
end
local function hideNote(b: Bunker)
	for _, h in hostsOf(b) do
		local hit = floorIn(h)
		local parent = h.Parent
		if not hit or not parent then continue end
		local kind = h:GetAttribute("Kind") :: string
		b.where = if kind == "Dungeon" or kind == "MushGrotto" then "in a dungeon" elseif HOUSE[kind] then "in a house" else "in a camp"
		b.at = (h:GetAttribute("Dist") :: number?) or 0
		putNote(b, hit.Position, hit.Normal, parent)
		return
	end
	byRoad(b)
end

-- где искать листок: место и сколько ехать до него назад
local function whereIs(b: Bunker): string
	local back = ((b.m:GetAttribute("Dist") :: number?) or 0) - b.at
	return ("The code is on a paper %s, about %d m back down the road"):format(b.where, math.max(1, math.round(back / 50)) * 50)
end
-- раз в секунду: где листок, кому подсказать, не пора ли положить новый
local function watchNote(b: Bunker)
	local mine: Model?, held, spare: Model? = nil, false, nil
	for _, n in notes() do
		local code = (n:GetAttribute("Code") :: number?) or 0
		local taken = n:GetAttribute("Holder") ~= nil or n:GetAttribute("Attached") == true
		if code < 1000 and ahead(b) then code = b.code; n:SetAttribute("Code", code) end -- пустой листок из админки или старый, на три цифры
		if code == b.code then
			if taken or not mine then mine = n; held = taken end
		elseif code ~= 0 and taken and not owned(code) then spare = n end
	end
	-- везут листок от бункера, которого уже нет (проехали или продолжили поездку): он откроет этот
	if spare and ahead(b) and not (mine and b.found) then
		if mine then mine:Destroy() end
		b.code = spare:GetAttribute("Code") :: number
		mine = spare; held = true
	end
	if held and mine and not b.found then
		b.found = true
		local id = mine:GetAttribute("Holder")
		local p = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
		if p then notify(p, "This paper has the door code of an old bunker", "good") end
	end
	local door = (b.L * CFrame.new(0, 3, -10)).Position
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if b.told[p] or not c or (c:GetPivot().Position - door).Magnitude > 22 then continue end
		b.told[p] = true
		notify(p, if held then "Locked. Turn the dials to the code on your paper and pull the handle" else "Locked. " .. whereIs(b), "info")
	end
	-- листка нет (или он на дне пропасти), а у двери ждут
	local pos = mine and mine:GetPivot().Position
	local lost = pos == nil or (mine :: Model):GetAttribute("Holder") == nil and door.Y - pos.Y > 90
	if not lost then b.wait = 0 return end
	if not near(door, 60) then return end
	b.wait += 1
	if b.wait < Z.NoteLost then return end
	b.wait = 0
	if mine and RunState.TakeProp:Invoke(mine) then mine:Destroy() end
	if not camp(b, ((b.m:GetAttribute("Dist") :: number?) or 0) - rng:NextNumber(Z.NoteBack[1], Z.NoteBack[2])) then byRoad(b) end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and (c:GetPivot().Position - door).Magnitude < 90 then notify(p, "The old paper is lost. " .. whereIs(b), "good") end
	end
end
function START.Bunker(m, L)
	local door = named(m, "BunkerDoor")[1]
	if not door then return end
	local b: Bunker = { m = m, L = L, code = newCode(), where = "by the road", at = ((m:GetAttribute("Dist") :: number?) or 0) - Z.NoteGap, found = false, wait = 0, told = {} }
	table.insert(bunkers, b)
	local now, faces = {}, {}
	for i = 1, 4 do repeat now[i] = rng:NextInteger(1, 9) until now[i] ~= b.code // 10 ^ (4 - i) % 10 end
	for i = 1, 4 do
		local dial = Instance.new("Model"); dial.Name = "Dial"; dial.Parent = door
		local cf = door:GetPivot() * CFrame.new(2.1 - (i - 1) * 1.4, 3.2, -0.98)
		local face, text = digitFace(Vector3.new(1.15, 1.25, 0.3), cf, dial, Color3.fromRGB(236, 232, 214), Color3.fromRGB(30, 34, 42))
		text.Text = tostring(now[i]); faces[i] = text
		local pr = prompt(cf, dial, "Turn", "dial " .. ROMAN[i], 8)
		local _ = face
		pr.Triggered:Connect(function()
			if m:GetAttribute("Solved") then return end
			now[i] = now[i] % 9 + 1
			faces[i].Text = tostring(now[i])
			sound("click", cf.Position)
		end)
	end
	-- ручка проверяет код
	local at = door:GetPivot() * CFrame.new(0, 1.5, -0.7)
	Dress.put("PanelLever", at, door, 1.2)
	local pull = prompt(at * CFrame.new(0, 0, -0.9), door, "Open", "the bunker", 8)
	local wrong = 0
	pull.Triggered:Connect(function(p: Player)
		if m:GetAttribute("Solved") then return end
		if now[1] * 1000 + now[2] * 100 + now[3] * 10 + now[4] ~= b.code then
			wrong += 1
			local jam = Z.Jam[math.min(wrong, #Z.Jam)]
			sound("wrong", at.Position)
			notify(p, ("Wrong code. The lock is jammed for %d s"):format(jam), "warn")
			pull.Enabled = false
			task.delay(jam, function() if pull.Parent and not m:GetAttribute("Solved") then pull.Enabled = true end end)
			return
		end
		for _, d in door:GetDescendants() do if d:IsA("ProximityPrompt") then d.Enabled = false end end
		solve(m, "🔓 The bunker is open!", L.Position)
		sound("door", at.Position)
		slide(door, door:GetPivot() * CFrame.new(0, -9.6, 0), 2.2)
		-- листок своё отслужил
		for _, n in notes() do
			if n:GetAttribute("Code") == b.code and (n:GetAttribute("OnBelt") or RunState.TakeProp:Invoke(n)) then n:Destroy() end
		end
	end)
	task.spawn(function()
		-- участок ещё обставляют: ждём, пока он готов и вещи в домах легли
		local t0 = os.clock()
		while m.Parent and not m.Parent:GetAttribute("Places") and os.clock() - t0 < 90 do task.wait(0.5) end
		task.wait(1)
		if m.Parent then hideNote(b) end
		while m.Parent and not m:GetAttribute("Solved") do
			task.wait(1)
			if m.Parent and not m:GetAttribute("Solved") then watchNote(b) end
		end
		table.remove(bunkers, table.find(bunkers, b))
	end)
end

---------------------------------------------------------------- святилище
function START.Shrine(m, L)
	local ice = named(m, "ShrineIce")[1]
	local bowls = named(m, "Brazier")
	if not ice then return end
	local lit = 0 -- огонь не гаснет: спешить не надо
	for _, b in bowls do
		local cf = b:GetPivot() * CFrame.new(0, 4.6, 0)
		local pr = prompt(cf, b, "Light", "the brazier", 10)
		pr.Triggered:Connect(function(p: Player)
			if m:GetAttribute("Solved") then return end
			if heldItem(p) ~= "Torch" then notify(p, "🕯 You need a burning torch in your hands", "warn") return end
			pr.Enabled = false
			local f = ghost("BowlFire", cf, b, Vector3.new(2, 0.5, 2))
			local fire = Instance.new("Fire"); fire.Size = 6; fire.Heat = 10; fire.Parent = f
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 70); l.Range = 18; l.Brightness = 0.9; l.Parent = f
			CollectionService:AddTag(f, "Campfire")
			sound("fire", cf.Position)
			lit += 1
			if lit < #bowls then notifyAll(("🔥 %d/%d. Light the other one too"):format(lit, #bowls), "info") end
			if lit < #bowls then return end
			solve(m, "❄ The ice wall melts!", L.Position)
			sound("ice", ice:GetPivot().Position)
			for i = 1, 40 do
				for _, d in ice:GetChildren() do if d:IsA("BasePart") then d.Transparency = math.max(d.Transparency, i / 40); if i > 24 then d.CanCollide = false end end end
				ice:PivotTo(ice:GetPivot() * CFrame.new(0, -0.17, 0))
				task.wait(0.06)
			end
			ice:Destroy()
		end)
	end
end

---------------------------------------------------------------- склеп
function START.Vault(m, L)
	local gate, pads = named(m, "VaultGate")[1], named(m, "PressPad")
	if not gate or #pads < 2 then return end
	local shut = gate:GetPivot()
	local rest: {CFrame} = {}
	local was: {boolean} = {}
	for i, pad in pads do rest[i] = pad:GetPivot(); was[i] = false; glow(pad, "Rune", false, CYAN, STONE) end
	local open, told = false, false
	local prize: Instance? = nil
	for _, d in m:GetDescendants() do if d:GetAttribute("Prize") then prize = d end end
	local function loaded(at: CFrame): boolean
		local function on(pos: Vector3): boolean
			local lp = at:PointToObjectSpace(pos)
			return math.abs(lp.X) < 3.3 and math.abs(lp.Z) < 3.3 and lp.Y > -1.5 and lp.Y < 6
		end
		for _, p in Players:GetPlayers() do
			local c = p.Character
			if c and on(c:GetPivot().Position) then return true end
		end
		for _, tag in {"Prop", "SledPartLoose"} do
			for _, x in CollectionService:GetTagged(tag) do
				if x:IsA("Model") and x.PrimaryPart and not x:GetAttribute("Holder") and not x:GetAttribute("Carrier") and on(x.PrimaryPart.Position) then
					local kg = (x:GetAttribute("Kg") :: number?) or (Config.Cargo.Kg :: any)[x:GetAttribute("ItemId") or ""] or 5
					if kg >= Z.PlateKg then return true end
				end
			end
		end
		return false
	end
	task.spawn(function()
		while m.Parent do
			task.wait(0.2)
			if not near(L.Position, 130) then task.wait(1) continue end
			local n = 0
			for i, pad in pads do
				local on = loaded(rest[i])
				if on then n += 1 end
				if on ~= was[i] then
					was[i] = on
					glow(pad, "Rune", on, CYAN, STONE)
					slide(pad, rest[i] * CFrame.new(0, if on then -0.35 else 0, 0), 0.25)
					sound("click", rest[i].Position)
				end
			end
			if n == 1 and not told then told = true; notifyAll("The gate shakes. Another plate needs weight", "info") end
			local inside = near(L * Vector3.new(0, 3, 2), 7)
			local taken = prize ~= nil and prize:GetAttribute("Opened") == true
			local want = n == #pads or taken or (open and inside)
			if want ~= open then
				open = want
				if open then solve(m, "🗝 The vault is open!", L.Position) end -- награда сразу, как легли грузы
				sound("door", shut.Position)
				slide(gate, shut * CFrame.new(0, if open then -9.7 else 0, 0), 1.6)
			end
			if taken then break end
		end
	end)
end

---------------------------------------------------------------- станция
function START.Lab(m, L)
	local panel = named(m, "PowerPanel")[1]
	if not panel then return end
	local base = panel:GetPivot()
	local OFF, ON = Color3.fromRGB(92, 60, 58), Color3.fromRGB(120, 255, 140)
	local lamps: {BasePart}, levers: {Model}, up, on = {}, {}, {}, {true, true, true, true}
	local rests: {CFrame} = {}
	local function draw()
		for i, l in lamps do
			l.Material = if on[i] then Enum.Material.Neon else Enum.Material.SmoothPlastic
			l.Color = if on[i] then ON else OFF
		end
	end
	local function flip(i: number) for k = i - 1, i + 1 do if on[k] ~= nil then on[k] = not on[k] end end end
	local ready = false
	for i = 1, 4 do
		local x = 2.7 - (i - 1) * 1.8
		local l = Instance.new("Part"); l.Name = "Lamp"; l.Shape = Enum.PartType.Ball; l.Size = Vector3.one * 0.85; l.Anchored = true; l.CanCollide = false
		l.CastShadow = false; l.CFrame = base * CFrame.new(x, 5.6, -0.7); l.Parent = m
		lamps[i] = l
		local lever = Dress.place("PanelLever", base * CFrame.new(x, 3.5, -0.75), m) :: Model
		if not lever then return end
		levers[i] = lever; rests[i] = base * CFrame.new(x, 3.5, -0.75); up[i] = false
		lever:PivotTo(rests[i] * CFrame.Angles(math.rad(-35), 0, 0))
		local pr = prompt(rests[i] * CFrame.new(0, 0, -0.8), lever, "Pull", "lever " .. i, 8)
		pr.Triggered:Connect(function()
			if not ready or m:GetAttribute("Solved") then return end
			up[i] = not up[i]
			slide(lever, rests[i] * CFrame.Angles(math.rad(if up[i] then 35 else -35), 0, 0), 0.18)
			flip(i); draw()
			sound("click", rests[i].Position)
			for _, v in on do if not v then return end end
			for _, v in levers do local q = v:FindFirstChildWhichIsA("ProximityPrompt", true); if q then q.Enabled = false end end
			for _, x in {-8, 0, 8} do
				local g = ghost("LabLight", L * CFrame.new(x, 10, 0), m)
				local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 226, 180); pl.Range = 22; pl.Brightness = 0.45; pl.Parent = g
				if x == 0 then g.CFrame = L * CFrame.new(0, 4, 2); CollectionService:AddTag(g, "Campfire") end -- заработал обогреватель
			end
			solve(m, "⚡ The lab has power!", L.Position)
		end)
	end
	-- перемешиваем нажатиями из решённого вида: решение есть всегда
	repeat for _ = 1, 5 do flip(rng:NextInteger(1, 4)) end until not (on[1] and on[2] and on[3] and on[4])
	draw(); ready = true
end

---------------------------------------------------------------- запуск
local function setup(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) or m:GetAttribute("PuzzleReady") then return end
	local kind, L = m:GetAttribute("Puzzle") :: string?, m:GetAttribute("Origin") :: CFrame?
	if not kind or not L or not START[kind] then return end
	m:SetAttribute("PuzzleReady", true)
	local ok, err = pcall(START[kind], m, L)
	if not ok then warn("[PuzzleService] " .. kind .. ": " .. tostring(err)) end
end
CollectionService:GetInstanceAddedSignal("Puzzle"):Connect(function(m) task.defer(setup, m) end)
for _, m in CollectionService:GetTagged("Puzzle") do setup(m) end

---------------------------------------------------------------- дневник экспедиции: страницы читают по порядку, где бы их ни нашли
local read = 0
local lastPage: (number?) -> () -- конец истории (ниже)
RunState.set("Pages", 0)
local function pageAt(spot: Instance)
	if not spot:IsA("BasePart") or not spot:IsDescendantOf(workspace) or spot:GetAttribute("Used") then return end
	spot:SetAttribute("Used", true)
	if read >= #J.Pages then return end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = {spot}
	local hit = workspace:Raycast(spot.Position + Vector3.yAxis * 3, Vector3.yAxis * -12, rp)
	local at = if hit then hit.Position else spot.Position
	local page = Dress.place("JournalPage", CFrame.new(at + Vector3.yAxis * 0.02) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), spot.Parent :: Instance)
	if not page then return end
	page:ScaleTo(1.25)
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 226, 150); l.Range = 9; l.Brightness = 1.5
	local pr = prompt(page:GetPivot() * CFrame.new(0, 0.6, 0), page, "Read", "the journal page", 9)
	l.Parent = pr.Parent
	pr.Triggered:Connect(function(p: Player)
		if not page.Parent then return end
		local pos = page:GetPivot().Position
		page:Destroy()
		if read >= #J.Pages then notify(p, "The page is blank") return end
		read += 1
		RunState.set("Pages", read)
		sound("page", pos)
		Fx:FireAllClients("journal", read, #J.Pages, J.Pages[read][1], J.Pages[read][2])
		RunState.giveAll(("%s found page %d/%d: +{n} snowflakes"):format(p.DisplayName, read, #J.Pages), J.Flakes, "good")
		if read >= #J.Pages and RunState.mode().NoPole then task.delay(12, lastPage) end -- полюса не будет: конец истории сразу
	end)
end
CollectionService:GetInstanceAddedSignal("JournalSpot"):Connect(function(s) task.defer(pageAt, s) end)
for _, s in CollectionService:GetTagged("JournalSpot") do pageAt(s) end
RunState.RunReset.Event:Connect(function() read = 0; RunState.set("Pages", 0) end)
RunState.Resumed.Event:Connect(function(s: any)
	read = math.clamp(tonumber(s.Pages) or 0, 0, #J.Pages)
	RunState.set("Pages", read)
end)

-- у полюса дневник заканчивается: кто собрал все страницы, узнаёт конец
RunState.info:GetAttributeChangedSignal("State"):Connect(function()
	if RunState.get("State") ~= "Finished" or read == 0 then return end
	task.wait(3)
	lastPage(Config.Run.FinishShow + 16) -- страница — когда закроются итоги (EndFX), иначе они её накроют
end)
function lastPage(later: number?)
	if read == 0 then return end
	local all = read >= #J.Pages
	if all then
		RunState.giveAll("The whole story is found! +{n} snowflakes", J.Flakes * 5, "good")
	end
	if later then
		task.wait(later)
		if RunState.get("State") ~= "Finished" then return end
	end
	Fx:FireAllClients("journal", read, #J.Pages, "The last page", if all
		then "\"You took your time,\" he said, and hung six coats by the fire. All of us were already there. If you read this, come in. There is a coat for you."
		else "The ending is torn out. The missing pages are still somewhere on the road.")
end
