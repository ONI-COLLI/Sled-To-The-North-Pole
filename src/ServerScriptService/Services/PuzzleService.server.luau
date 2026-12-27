--!strict
-- Загадки в местах у дороги (ставит PuzzleGen) и страницы дневника экспедиции.
--  Runes  — нажать четыре камня в порядке, который показан на стене; ошибся — гаснут, обдаёт холодом
--  Bunker — код из трёх цифр на двери; цифры написаны снаружи на стенах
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
	for _, p in Players:GetPlayers() do RunState.give(p, Z.Flakes) end
	notifyAll(("%s +%d snowflakes"):format(text, Z.Flakes))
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
local ROMAN = {"I", "II", "III"}
function START.Bunker(m, L)
	local door = named(m, "BunkerDoor")[1]
	if not door then return end
	local code, now, faces = {}, {}, {}
	for i = 1, 3 do code[i] = rng:NextInteger(1, 9); repeat now[i] = rng:NextInteger(1, 9) until now[i] ~= code[i] end
	for i = 1, 3 do
		local dial = Instance.new("Model"); dial.Name = "Dial"; dial.Parent = door
		local cf = door:GetPivot() * CFrame.new(1.4 - (i - 1) * 1.4, 2.9, -0.98)
		local face, text = digitFace(Vector3.new(1.15, 1.25, 0.3), cf, dial, Color3.fromRGB(236, 232, 214), Color3.fromRGB(30, 34, 42))
		text.Text = tostring(now[i]); faces[i] = text
		local pr = prompt(cf, dial, "Turn", "dial " .. ROMAN[i], 8)
		local _ = face
		pr.Triggered:Connect(function()
			if m:GetAttribute("Solved") then return end
			now[i] = now[i] % 9 + 1
			faces[i].Text = tostring(now[i])
			sound("click", cf.Position)
			for k = 1, 3 do if now[k] ~= code[k] then return end end
			for _, d in door:GetDescendants() do if d:IsA("ProximityPrompt") then d.Enabled = false end end
			solve(m, "🔓 The bunker is open!", L.Position)
			sound("door", cf.Position)
			slide(door, door:GetPivot() * CFrame.new(0, -9.6, 0), 2.2)
		end)
	end
	-- цифры краской на стенах: слева, справа и сзади, по лучу до бетона
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {m}
	local sides = {{Vector3.new(-34, 5.6, 1), Vector3.new(1, 0, 0)}, {Vector3.new(34, 5.6, 1), Vector3.new(-1, 0, 0)}, {Vector3.new(4, 5.6, 32), Vector3.new(0, 0, -1)}}
	rng:Shuffle(sides)
	for i, s in sides do
		local hit = workspace:Raycast(L * s[1], L:VectorToWorldSpace(s[2]) * 34, rp)
		local out = -L:VectorToWorldSpace(s[2])
		local pos = if hit then hit.Position else L * (s[1] + s[2] * 20)
		local plate, text = digitFace(Vector3.new(2.6, 3.2, 0.2), CFrame.lookAt(pos + out * 0.12, pos + out), m, Color3.fromRGB(214, 178, 52), Color3.fromRGB(36, 34, 30))
		plate.Name = "Clue"
		text.Text = ROMAN[i] .. "\n" .. code[i]
	end
end

---------------------------------------------------------------- святилище
function START.Shrine(m, L)
	local ice = named(m, "ShrineIce")[1]
	local bowls = named(m, "Brazier")
	if not ice then return end
	local lit, untilT = 0, 0
	local fires: {BasePart} = {}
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
			table.insert(fires, f)
			sound("fire", cf.Position)
			lit += 1
			if lit == 1 then
				untilT = os.clock() + Z.ShrineTime
				notifyAll(("🔥 1/%d. Hurry, the wind blows them out"):format(#bowls), "info")
				local mine = untilT
				task.delay(Z.ShrineTime, function()
					if m:GetAttribute("Solved") or untilT ~= mine or not m.Parent then return end
					lit = 0
					for _, x in fires do x:Destroy() end
					table.clear(fires)
					for _, x in bowls do local q = x:FindFirstChildWhichIsA("ProximityPrompt", true); if q then q.Enabled = true end end
					notifyAll("The wind blew the fires out", "warn"); sound("wrong", L.Position)
				end)
			end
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
				if open then reveal(m) end
				sound("door", shut.Position)
				slide(gate, shut * CFrame.new(0, if open then -9.7 else 0, 0), 1.6)
			end
			if taken then solve(m, "🗝 The vault is yours!", L.Position) break end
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
		for _, q in Players:GetPlayers() do RunState.give(q, J.Flakes) end
		sound("page", pos)
		Fx:FireAllClients("journal", read, #J.Pages, J.Pages[read][1], J.Pages[read][2])
		notifyAll(("%s found page %d/%d: +%d snowflakes"):format(p.DisplayName, read, #J.Pages, J.Flakes))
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
	local all = read >= #J.Pages
	Fx:FireAllClients("journal", read, #J.Pages, "The last page", if all
		then "\"You took your time,\" he said, and hung six coats by the fire. All of us were already there. If you read this, come in. There is a coat for you."
		else "The ending is torn out. The missing pages are still somewhere on the road.")
	if all then
		for _, q in Players:GetPlayers() do RunState.give(q, J.Flakes * 5) end
		notifyAll(("The whole story is found! +%d snowflakes"):format(J.Flakes * 5))
	end
end)
