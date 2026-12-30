--!strict
-- Обучение первого забега: карточка слева (что сделать и какой клавишей) и золотая метка на цели.
-- Новичок = при входе не прошёл ни одного участка (Best Stage = 0). Его ведёт guide(): шаг берётся из того, что сейчас
-- происходит, а не из счётчика, поэтому работает и в группе, и после смерти, и если что-то сделали за него.
-- TIPS — подсказки по случаю (волки, лавина, преграда): поверх шага, каждая один раз за заход, часть из них всем.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Controls = require(Shared:WaitForChild("Controls"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local Outline = require(Shared:WaitForChild("Outline"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local info = ReplicatedStorage:WaitForChild("RunInfo") :: Configuration
local player = Players.LocalPlayer

local STEPS = 8 -- шагов у новичка: площадка, GO, сиденье, полозья, сесть, черта, дорога, лагерь
local EVERY = Config.Track.CampEvery

-- key — действие из Controls.ACTS или сама клавиша (pad — она же на геймпаде); touch — что написать на телефоне
type Row = { key: string, pad: string?, text: string, touch: string }
type Card = { n: number?, title: string, rows: {Row}?, target: BasePart?, good: boolean? }

---------------------------------------------------------------- кто новичок
local newbie = false
task.spawn(function()
	local ls = player:WaitForChild("leaderstats", 60)
	local best = ls and ls:WaitForChild("Best Stage", 10) :: IntValue?
	newbie = best ~= nil and best.Value == 0
end)
-- проверка в Studio: атрибут ForceTutorial на workspace показывает обучение любому
if RunService:IsStudio() then
	task.spawn(function()
		while not newbie do
			task.wait(0.5)
			if workspace:GetAttribute("ForceTutorial") == true then newbie = true end
		end
	end)
end

---------------------------------------------------------------- карточка
local GOLD, GREEN = Ui.Colors.Gold, Color3.fromRGB(160, 236, 160)
local LEFT = Enum.TextXAlignment.Left
local WIDE = 290

local gui = Instance.new("ScreenGui"); gui.Name = "Tutorial"; gui.ResetOnSpawn = false; gui.DisplayOrder = 4
gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui, true)
local card = Instance.new("Frame"); card.Name = "Card"; card.BackgroundTransparency = 1; card.Visible = false
card.Position = UDim2.new(0, 16, 0.26, 0); card.Size = UDim2.fromOffset(WIDE, 0); card.AutomaticSize = Enum.AutomaticSize.Y
card.Parent = gui
local list = Instance.new("UIListLayout"); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Padding = UDim.new(0, 4); list.Parent = card
local head = Ui.label(card, "", 14, { LayoutOrder = 1, Size = UDim2.fromOffset(WIDE, 16), TextXAlignment = LEFT, TextColor3 = GOLD })
Ui.ink(head)
local title = Ui.label(card, "", 20, { LayoutOrder = 2, Size = UDim2.fromOffset(WIDE, 22), AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true })
Ui.ink(title)
gui.Parent = player:WaitForChild("PlayerGui")

local function touch(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Touch end
local function gamepad(): boolean return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad end

local rowsSign = ""
local function drawRows(rows: {Row}?)
	local sign = UserInputService.PreferredInput.Name
	for _, r in rows or {} do sign ..= "|" .. r.key .. r.text end
	if sign == rowsSign then return end
	rowsSign = sign
	for _, c in card:GetChildren() do if c.Name == "Row" then c:Destroy() end end
	for i, r in rows or {} do
		local line = Instance.new("Frame"); line.Name = "Row"; line.BackgroundTransparency = 1; line.LayoutOrder = 2 + i
		line.Size = UDim2.fromOffset(WIDE, 24)
		local x = 0
		if not touch() then
			local key = if Controls.ACTS[r.key] then Controls.key(r.key) elseif gamepad() then r.pad or r.key else r.key
			if key == "" then line:Destroy() continue end
			local cap, w = Controls.cap(line, key, 0.72)
			cap.AnchorPoint = Vector2.new(0, 0.5); cap.Position = UDim2.fromScale(0, 0.5)
			x = w + 8
		end
		local l = Ui.label(line, if touch() then r.touch else r.text, 16, { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x, 1, 0), TextXAlignment = LEFT, TextWrapped = touch() })
		Ui.ink(l)
		line.Parent = card
	end
end

---------------------------------------------------------------- метка на цели: над ней, а если она не в кадре — у края экрана
local markGui = Instance.new("ScreenGui"); markGui.Name = "TutorialMark"; markGui.ResetOnSpawn = false; markGui.DisplayOrder = 1
markGui.IgnoreGuiInset = true; markGui:SetAttribute("NoSkin", true); markGui.Enabled = false
-- значок и название цели, под ними большая стрелка. Оранжевый, а не золотой: на снегу золото теряется
local ORANGE = Color3.fromRGB(255, 138, 20)
local TALL = 132
local mark = Instance.new("Frame"); mark.AnchorPoint = Vector2.new(0.5, 1); mark.Size = UDim2.fromOffset(180, TALL); mark.BackgroundTransparency = 1; mark.Parent = markGui
local badge = Ui.icon(mark, "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(42, 42) })
local name = Ui.label(mark, "", 20, { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 42) })
Ui.ink(name).Thickness = 2.4
local far = Ui.label(mark, "", 16, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 63) })
Ui.ink(far).Thickness = 2
local arrow = Ui.label(mark, "▼", 50, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(52, 52), TextColor3 = ORANGE })
Ui.ink(arrow).Thickness = 3
-- рисованный вид: четыре стрелки на листе 512 (blender/ui_arrow.py), снег на них всегда сверху, поэтому не поворачиваем одну.
-- Картинка не загрузилась — остаётся прежняя
-- Луч — мягкий кружок (тот же, что у подарков), от края до середины: яркий у цели, кверху тает
local ARROW, RAY = "rbxassetid://71238596815574", "rbxassetid://80760924480234"
local AIM = { down = Vector2.new(0, 0), up = Vector2.new(256, 0), right = Vector2.new(0, 256), left = Vector2.new(256, 256) }
local drawn = Instance.new("ImageLabel"); drawn.Name = "Arrow"; drawn.BackgroundTransparency = 1; drawn.AnchorPoint = Vector2.new(0.5, 0.5)
drawn.Size = UDim2.fromOffset(68, 68); drawn.Image = ARROW; drawn.ImageRectSize = Vector2.new(256, 256); drawn.Parent = mark
local paintedArrow = false
local function showArrow() drawn.Visible = paintedArrow; arrow.Visible = not (paintedArrow and drawn.IsLoaded) end
Ui.onPaint(drawn, function(on) paintedArrow = on; showArrow() end)
drawn:GetPropertyChangedSignal("IsLoaded"):Connect(showArrow) -- приходит не всегда, поэтому ниже ещё и проверяем сами
markGui.Parent = player.PlayerGui
local target: BasePart? = nil

-- столб света над далёкой целью и контур вокруг близкой
local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
foot.Name = "TutorialFoot"; top.Name = "TutorialTop"; foot.Parent = workspace.Terrain; top.Parent = workspace.Terrain
local ray = Instance.new("Beam"); ray.Name = "TutorialRay"; ray.Attachment0 = foot; ray.Attachment1 = top; ray.FaceCamera = true; ray.Segments = 1
ray.Width0 = 2.6; ray.Width1 = 1.4; ray.LightEmission = 0.4; ray.LightInfluence = 0; ray.Color = ColorSequence.new(ORANGE); ray.Enabled = false
ray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
Ui.onPaint(ray, function(on)
	ray.Texture = if on then RAY else ""; ray.TextureMode = Enum.TextureMode.Stretch; ray.TextureSpeed = 0; ray.TextureLength = if on then 0.48 else 1; ray.Segments = if on then 10 else 1
	-- верх картинки ложится на Attachment0, поэтому у рисованного луча концы переставлены
	ray.Attachment0 = if on then top else foot; ray.Attachment1 = if on then foot else top
	ray.Width0 = if on then 6.5 else 2.6; ray.Width1 = if on then 9 else 1.4
	ray.LightEmission = if on then 0.25 else 0.4
	ray.Color = ColorSequence.new(if on then Color3.fromRGB(255, 196, 96) else ORANGE)
	ray.Transparency = if on then NumberSequence.new(0) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) })
end)
ray.Parent = workspace.Terrain
local ring = Outline.new(ORANGE, 1)

-- что это за цель: значок, название, что обвести
local function describe(t: BasePart): (string, string, Instance?)
	if t:HasTag("PartyPad") then return "🛷", "Start here", nil end
	if t:HasTag("Campfire") then return "🔥", "Fire", nil end
	if t:HasTag("Workbench") then return "🔧", "Workbench", t.Parent end
	if t:HasTag("LootCrate") then return "📦", "Crate", t end
	if t:HasTag("SkinShop") then return "🛷", "Workshop", nil end
	if t.Name == "DriverSeat" then return "🪑", "Front seat", nil end
	local m: Instance? = t
	while m and m ~= workspace do
		local kit, item = m:GetAttribute("KitPart"), m:GetAttribute("ItemId")
		if m.Name == "KitGhost" then return "🔧", "Put it here", nil end
		if m.Name == "Sled" then return "🛷", "Your sled", nil end
		if m.Name == "Wolves" then return "🐺", "Wolves", nil end
		if m:HasTag("Barrier") then return "⚠", "Road blocked", nil end
		if type(kit) == "string" and Config.Kit.Items[kit] then
			local d = Config.Kit.Items[kit]
			return if d.Group == "Seats" then "🪑" else "🎿", d.Title, m
		end
		if type(item) == "string" then
			local d = (Config.Cargo.Items :: any)[item]
			return (d and d.Icon) or "📦", (d and d.Title) or item, m
		end
		m = m.Parent
	end
	return "★", "Here", nil
end
local shown: BasePart? = nil
local round: Instance? = nil

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

RunService.PreRender:Connect(function()
	local t, cam = target, workspace.CurrentCamera
	local on = t ~= nil and t:IsDescendantOf(workspace) and cam ~= nil and gui.Enabled
	markGui.Enabled = on
	if not on or not t or not cam then
		ray.Enabled = false; ring:set(nil); shown = nil
		return
	end
	if shown ~= t then
		shown = t
		local icon, text, what = describe(t)
		Ui.setIcon(badge, icon); name.Text = text; round = what
	end
	local r = root()
	local d = if r then (t.Position - r.Position).Magnitude else 0
	far.Text = if d > 25 then ("%d m"):format(math.round(d / 5) * 5) else ""
	ring:set(if d < 120 then round else nil)
	local head = t.Position + Vector3.yAxis * t.Size.Y / 2
	ray.Enabled = d > 14
	if ray.Enabled then
		foot.WorldPosition = head
		top.WorldPosition = head + Vector3.yAxis * math.clamp(d * 0.5, 16, 60)
	end
	local vp = cam.ViewportSize
	local p = cam:WorldToViewportPoint(head + Vector3.yAxis * 0.8)
	local bob = math.sin(os.clock() * 5) * 5
	local MX, TOP, LOW = 110, 80 + TALL, 150
	local x, y, side = p.X, p.Y - 6, 0
	if p.Z <= 0 then
		-- за спиной: подсказываем, в какую сторону повернуться
		side = if cam.CFrame:PointToObjectSpace(head).X >= 0 then 1 else -1
		y = vp.Y * 0.55
	elseif x < MX or x > vp.X - MX then
		side = if x < MX then -1 else 1
	end
	if side ~= 0 then
		x = if side > 0 then vp.X - MX else MX
		if side < 0 then y = math.max(y, vp.Y * 0.45 + TALL + 26) end -- слева висит карточка шага: метка под ней
	end
	-- цель вся выше метки: стрелка смотрит вверх (у высокой цели низ может быть под меткой)
	local over = side == 0 and y < TOP - TALL * 0.6 and cam:WorldToViewportPoint(t.Position - Vector3.yAxis * t.Size.Y / 2).Y < TOP
	mark.Position = UDim2.fromOffset(x, math.clamp(y, TOP, math.max(TOP, vp.Y - LOW)))
	if paintedArrow and arrow.Visible and drawn.IsLoaded then showArrow() end
	arrow.Rotation = if side ~= 0 then -90 * side elseif over then 180 else 0
	arrow.Position = if side ~= 0 then UDim2.new(0.5, side * (62 + bob), 0, 21) else UDim2.new(0.5, 0, 1, -26 + bob)
	drawn.Position = arrow.Position
	drawn.ImageRectOffset = if side > 0 then AIM.right elseif side < 0 then AIM.left elseif over then AIM.up else AIM.down
end)

---------------------------------------------------------------- вспомогательное
local function sled(): Model?
	local s = workspace:FindFirstChild("Sled")
	return if s and s:IsA("Model") then s else nil
end
local function sledBase(): BasePart?
	local s = sled()
	return s and s.PrimaryPart
end
-- Built тут не годится: у продолженной поездки он стоит, даже если сидений не хватает (PartsService, fitSled)
local function has(kind: string): boolean
	local s = sled()
	if not s then return false end
	local group = Config.Kit.Items[kind].Group
	return s:GetAttribute("KitIn_" .. kind) == true or s:GetAttribute("Kit_" .. group) ~= false or s:GetAttribute("Slot_" .. group) ~= nil
end
local function moving(): boolean
	local b = sledBase()
	return b ~= nil and b.AssemblyLinearVelocity.Magnitude > Config.Sled.ExitSpeed
end
-- сидит ли в санях и за рулём ли
local function seat(): (boolean, boolean)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local sp = hum and hum.SeatPart
	local s = sled()
	if sp and s and sp:IsDescendantOf(s) then return true, sp:IsA("VehicleSeat") end
	return false, false
end
local function partOf(m: Instance): BasePart?
	if m:IsA("BasePart") then return m end
	if m:IsA("Model") then return m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true) end
	return nil
end
-- деталь набора, которая лежит и ждёт, чтобы её взяли
local function looseKit(kinds: {string}): BasePart?
	local track, r = workspace:FindFirstChild("Track"), root()
	local best: BasePart?, bd = nil, math.huge
	for _, m in if track then track:GetChildren() else {} do
		local kind = m:GetAttribute("KitPart")
		if not kind or not table.find(kinds, kind) or has(kind) then continue end
		local p = partOf(m)
		local d = if p and r then (p.Position - r.Position).Magnitude else 1e6
		if p and d < bd then best, bd = p, d end
	end
	return best
end
-- деталь в руках у игрока
local function carrying(): Instance?
	local c = player.Character
	for _, m in if c then c:GetChildren() else {} do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then return m end
	end
	return nil
end
local function heldItem(): string?
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == player.UserId then return m:GetAttribute("ItemId") :: string? end
	end
	return nil
end
local function nearest(tag: string, filter: ((BasePart) -> boolean)?, maxDist: number): BasePart?
	local r = root()
	if not r then return nil end
	local best, bd = nil, maxDist
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) and (not filter or filter(inst)) then
			local d = (inst.Position - r.Position).Magnitude
			if d < bd then best, bd = inst, d end
		end
	end
	return best
end
local function closed(c: BasePart): boolean return not c:GetAttribute("Opened") and not c:GetAttribute("Locked") end
local function num(name: string): number return (info:GetAttribute(name) :: number?) or 0 end
local function warmth(): number return (player:GetAttribute("Warmth") :: number?) or 100 end

local done: {[string]: boolean} = {}
local timed: {[string]: number} = {} -- подсказки «показать N секунд»: когда закончить
local function during(id: string, secs: number): boolean
	if done[id] then return false end
	if not timed[id] then timed[id] = os.clock() + secs end
	if os.clock() >= timed[id] then done[id] = true return false end
	return true
end

-- детали саней берут и ставят подсказкой (ProximityPrompt): на геймпаде это X, а не курок
local TAKE: Row = { key = "LMB", pad = "X", text = "Aim at it and click", touch = "Aim at it and tap the round button" }
local PUT: Row = { key = "LMB", pad = "X", text = "Hold on the blue outline", touch = "Hold the round button at the blue outline" }
local SIT: Row = { key = "Sit", text = "Sit down", touch = "Tap SIT" }
local OUT: Row = { key = "Bail", text = "Get out", touch = "Jump to get out" }
local GO: Row = { key = "W", pad = "Stick", text = "Go", touch = "Push the stick forward" }
local BRAKE: Row = { key = "S", pad = "Stick", text = "Brake", touch = "Pull the stick back" }
-- сидит сзади, а за рулём никого
local function nobodyDrives(): boolean
	local s = sled()
	local front = s and s:FindFirstChild("DriverSeat")
	return front ~= nil and front:IsA("VehicleSeat") and front.Occupant == nil
end
local function frontCard(n: number): Card
	local s = sled()
	return { n = n, title = "Nobody drives! Get out and sit in the front seat", rows = { OUT, SIT }, target = s and s:FindFirstChild("DriverSeat") :: BasePart? }
end

-- «садись»; если все места заняты, а сидений не хватает — «поставь ещё одно» (сервер без сиденья не посадит)
local function sitCard(n: number, text: string): Card
	local s = sled()
	local missing = false
	for i = 1, 4 do
		if not has("Seat" .. i) then missing = true continue end
		local at = s and s:FindFirstChild(if i == 1 then "DriverSeat" else "Seat" .. i)
		if at and (at:IsA("Seat") or at:IsA("VehicleSeat")) and at.Occupant == nil then return { n = n, title = text, rows = { SIT }, target = sledBase() } end
	end
	if not missing then return { n = n, title = text, rows = { SIT }, target = sledBase() } end
	local p = looseKit({ "Seat2", "Seat3", "Seat4" })
	return { n = n, title = "No free seat! Find one and put it on the sled", rows = if p then { TAKE } else nil, target = p }
end

---------------------------------------------------------------- шаги новичка
local finished = false
local bye = 0 -- до какого времени показывать прощание
local function finish(goodbye: boolean)
	finished = true
	if goodbye then bye = os.clock() + 6 end
	if player:GetAttribute("AdminGuide") then Remotes:WaitForChild("AdminAction"):FireServer("Tools", "guide") end -- прошёл до конца: плитка в админке гаснет
end

local function lobbyStep(): Card?
	local trip = player:GetAttribute("TripM") ~= nil
	if trip and not player:GetAttribute("AdminGuide") then return nil end -- поездка уже есть: её предлагает карточка RejoinHud
	local index = player:GetAttribute("PartyPad")
	local zone: BasePart?, bd = nil, math.huge
	local r = root()
	for _, z in CollectionService:GetTagged("PartyPad") do
		if not z:IsA("BasePart") then continue end
		if index then
			if z:GetAttribute("Index") == index then zone = z end
		elseif r and not z:GetAttribute("Busy") and not z:GetAttribute("GoAt") and z:GetAttribute("Owner") == nil then
			local d = (z.Position - r.Position).Magnitude
			if d < bd then zone, bd = z, d end
		end
	end
	if not index then
		if player:GetAttribute("SceneCam") ~= nil then return nil end
		return { n = 1, title = "Get in a sled to start your trip", rows = {
			{ key = "W A S D", pad = "Stick", text = "Walk", touch = "Walk with the stick" },
			{ key = "Run", text = "Run", touch = "Push it further to run" },
		}, target = zone }
	end
	if not zone or zone:GetAttribute("GoAt") or zone:GetAttribute("Busy") then return nil end
	if trip and zone:GetAttribute("Owner") == player.UserId then return { n = 2, title = "Continue your saved trip. A new run would replace it" } end
	if zone:GetAttribute("Owner") == player.UserId then
		return { n = 2, title = if zone:GetAttribute("Open") then "Others can get in now. Press GO! to leave right away" else "Pick players and mode on the right, then press the green button" }
	end
	return { n = 2, title = ("Wait for %s to start"):format(tostring(zone:GetAttribute("OwnerName") or "the owner")) }
end

local function startStep(): Card?
	local seated, driver = seat()
	local held = carrying()
	local kind = held and held:GetAttribute("KitPart") :: string?
	if held then
		local n = if not has("Seat1") then 3 else 4
		-- место на санях отмечает контур (KitGhost): метка стоит на нём
		local ghost = workspace:FindFirstChild("KitGhost")
		return { n = n, title = if kind == "Seat1" then "Bring the seat to the sled" else "Bring it to the sled", rows = { PUT }, target = (ghost and partOf(ghost)) or sledBase() }
	end
	-- с предметом в руках деталь не взять
	if not seated and heldItem() and not (has("Seat1") and has("RunnerL") and has("RunnerR")) then
		return { n = if has("Seat1") then 4 else 3, title = "Your hands are full, put that down first", rows = {
			{ key = "Put", text = "Hold at the sled to load it", touch = "Hold the round button at the sled" },
			{ key = "Drop", text = "Or throw it", touch = "Or tap DROP" },
		} }
	end
	if not has("Seat1") then
		local p = looseKit({ "Seat1" })
		return { n = 3, title = if p then "Take the front seat" else "The sled needs a front seat", rows = if p then { TAKE } else nil, target = p }
	end
	local on = (if has("RunnerL") then 1 else 0) + (if has("RunnerR") then 1 else 0)
	local skid = if on < 2 then looseKit({ "RunnerL", "RunnerR" }) else nil
	if not seated then
		local p = skid
		if p then return { n = 4, title = ("Now add the runners  %d/2"):format(on), rows = { TAKE }, target = p } end
		-- друзьям нужны свои места, они лежат во дворе
		local people, seats = 0, 0
		for _, q in Players:GetPlayers() do if not q:GetAttribute("InLobby") then people += 1 end end
		for i = 1, 4 do if has("Seat" .. i) then seats += 1 end end
		if seats < math.min(people, 4) then
			p = looseKit({ "Seat2", "Seat3", "Seat4" })
			if p then return { n = 4, title = ("Find a seat for every friend  %d/%d"):format(seats, math.min(people, 4)), rows = { TAKE }, target = p } end
		end
		return sitCard(5, "Ready! Get in the sled")
	end
	-- сел раньше времени: без полозьев сани еле ползут
	if driver and skid and during("skids", 15) then
		return { n = 4, title = ("The sled is slow without runners  %d/2"):format(on), rows = { OUT }, target = skid }
	end
	if driver then return { n = 6, title = "Ride over the red line to start", rows = { GO } } end
	if nobodyDrives() then return frontCard(5) end
	return { n = 6, title = "Hold on, your friend drives" }
end

local outAt: number? = nil -- когда вышел из саней
local metAt: number? = nil -- на каком метре въехали в первый лагерь
local fromStage: number? = nil -- на каком участке обучение включили из админки: ведёт до ближайшего лагеря
local function roadStep(): Card?
	local seated, driver = seat()
	local campAt, dist = num("CampAt"), num("Distance")
	-- въехали в первый лагерь на пути: номер участка вырос
	local first = math.ceil(math.max(1, fromStage or num("StartStage")) / EVERY) * EVERY
	if num("Stage") > first then
		-- в самом лагере сани могут ещё раз тронуться: прощаемся, только когда он позади
		metAt = metAt or dist
		if dist > (metAt :: number) + 350 then finish(done.camp) return nil end
		if done.camp then return if driver then { n = 8, title = if info:GetAttribute("Mode") == "Endless" then "Ride on, as far as you can" else "Ride on to the North Pole", rows = { GO } } else nil end
		return { n = 7, title = "The camp! Stop near the fire", rows = if driver then { BRAKE } else nil, target = nearest("Campfire", nil, 500) }
	end
	if seated and not driver and nobodyDrives() then return frontCard(7) end
	if seated then outAt = nil else outAt = outAt or os.clock() end
	if outAt and os.clock() - outAt > 6 and not heldItem() and not carrying() then
		return sitCard(7, "Get back in the sled when you are ready")
	end
	if driver and during("steer", 10) then
		return { n = 7, title = "Dodge the trees, crashes break the sled", rows = {
			{ key = "Steer", text = "Steer", touch = "Steer with the stick" },
			{ key = "S", pad = "Stick", text = "Brake", touch = "Pull it back to brake" },
			{ key = "Hop", text = "Hop over small things", touch = "HOP jumps over small things" },
		} }
	elseif seated and not driver and during("lean", 8) then
		return { n = 7, title = "Help the driver", rows = { { key = "Lean", text = "Lean into the turns", touch = "Lean into the turns" } } }
	end
	if during("warm", 9) then return { n = 7, title = "Watch your warmth below. Food and fire bring it back" } end
	local left = campAt - dist
	return { n = 7, title = if left > 50 then ("Ride to the camp  %.1f km"):format(math.max(0.1, left / 1000)) else "Ride to the camp" }
end

local function campStep(): Card?
	done.camp = true
	local seated, driver = seat()
	if not seated then done.walked = true end
	if during("saved", 7) then
		return { n = 8, title = "Your first camp! The trip is saved here", rows = if seated then { OUT } else nil, target = nearest("Campfire", nil, 300) }
	end
	if not done.walked then
		return { n = 8, title = "Get out: a fire, crates and a workbench are here", rows = { OUT }, target = nearest("Campfire", nil, 300) }
	end
	if not seated then
		if not done.fire then
			local fire, r = nearest("Campfire", nil, 300), root()
			if not fire or not r or warmth() >= 95 or ((fire.Position - r.Position).Magnitude < Config.Warmth.FireRadius and warmth() > 80) then done.fire = true
			else return { n = 8, title = "Warm up at the fire", target = fire } end
		end
		local cost = math.huge
		local bought = false
		for _, id in Config.UpgradeOrder do
			cost = math.min(cost, (Config.Upgrades :: any)[id].Cost[1])
			if num("Up_" .. id) > 0 then bought = true end
		end
		if not bought and num("Scrap") >= cost then
			local bench = nearest("Workbench", nil, 300)
			if bench then return { n = 8, title = "You have enough scrap, upgrade the sled", rows = { { key = "Interact", text = "Open the workbench", touch = "Tap the round button at the workbench" } }, target = bench } end
		end
		if not bought then
			local crate = nearest("LootCrate", closed, 160)
			if crate then return { n = 8, title = "Open the crates, there is scrap inside", rows = { { key = "Interact", text = "Hold to open", touch = "Hold the round button" } }, target = crate } end
		end
		return sitCard(8, "Done here? Get in and ride on")
	end
	if driver then return { n = 8, title = if info:GetAttribute("Mode") == "Endless" then "Ride on, as far as you can" else "Ride on to the North Pole", rows = { GO } } end
	return if nobodyDrives() then frontCard(8) else { n = 8, title = "Your friend drives on when everyone is ready" }
end

local function guide(): Card?
	if os.clock() < bye then return { title = "That's all you need. Good luck!", good = true } end
	if finished or not newbie or player:GetAttribute("KeysOff") == true then return nil end
	if player:GetAttribute("InLobby") then return if player:GetAttribute("LoaderDone") == true then lobbyStep() else nil end
	if player:GetAttribute("SceneCam") ~= nil then return nil end
	local st = info:GetAttribute("State")
	if st == "Waiting" then return if info:GetAttribute("Opening") == true then nil else startStep() elseif st == "Riding" then return roadStep() elseif st == "Camp" then return campStep() end
	return nil
end

---------------------------------------------------------------- подсказки по случаю
local crashedAt, howledAt = -100, -100
Remotes:WaitForChild("CrashHappened").OnClientEvent:Connect(function(pos: Vector3)
	local b = sledBase()
	if b and (b.Position - pos).Magnitude < 40 then crashedAt = os.clock() end
end)
Remotes:WaitForChild("WolfAlert").OnClientEvent:Connect(function(kind: string)
	if kind == "howl" then howledAt = os.clock() end
end)
-- груз, который лежит у саней после аварии: только то, что на них ехало, а не находки у дороги
local rode: {[Instance]: boolean} = setmetatable({}, { __mode = "k" }) :: any
task.spawn(function()
	while true do
		task.wait(1)
		if done.spill then continue end
		for _, m in CollectionService:GetTagged("Prop") do if m:GetAttribute("Attached") then rode[m] = true end end
	end
end)
local function spilled(maxDist: number): BasePart?
	local b = sledBase()
	if not b then return nil end
	local best, bd = nil, maxDist
	for _, m in CollectionService:GetTagged("Prop") do
		if not rode[m] or not m:IsDescendantOf(workspace) or m:GetAttribute("Attached") or m:GetAttribute("Holder") then continue end
		local p = partOf(m)
		if p and (p.Position - b.Position).Magnitude < bd then best, bd = p, (p.Position - b.Position).Magnitude end
	end
	return best
end

-- есть ли такой инструмент на санях или в руках
local function onBoard(id: string): boolean
	for i = 1, 3 do if player:GetAttribute("Belt" .. i) == id then return true end end -- за спиной (BeltService)
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("ItemId") == id and (m:GetAttribute("Attached") or m:GetAttribute("Holder")) then return true end
	end
	return false
end

type Tip = { id: string, new: boolean?, check: () -> Card? } -- new — только новичку
local TIPS: {Tip} = {
	{ id = "wolves", check = function()
		if os.clock() - howledAt > 7 or not during("wolves", 7) then return nil end
		local pack = workspace:FindFirstChild("Wolves")
		local wolf = pack and pack:FindFirstChild("Wolf")
		return { title = "Wolves! Shoot them or ride fast. They are afraid of fire", target = wolf and partOf(wolf) }
	end },
	{ id = "avalanche", check = function()
		local ev = info:GetAttribute("Event")
		if (ev ~= "AvalancheWarn" and ev ~= "Avalanche") or not during("avalanche", 7) then return nil end
		return { title = "Avalanche! Keep going and don't crash" }
	end },
	{ id = "blizzard", check = function()
		if info:GetAttribute("Event") ~= "Blizzard" or not during("blizzard", 9) then return nil end
		return { title = "A blizzard drains warmth fast. Eat something hot or light firewood" }
	end },
	{ id = "spill", check = function()
		if info:GetAttribute("State") ~= "Riding" or os.clock() - crashedAt > 25 or heldItem() then return nil end
		local prop = spilled(70)
		if not prop or not during("spill", 10) then return nil end
		return { title = "Your cargo fell off! Put it back on the sled", rows = {
			{ key = "Take", text = "Take", touch = "Tap the round button to take" },
			{ key = "Put", text = "Hold to put it down", touch = "Hold it at the sled to put down" },
		}, target = prop }
	end },
	{ id = "barrier", check = function()
		if info:GetAttribute("State") ~= "Riding" then return nil end
		local r = root()
		if not r then return nil end
		for _, b in CollectionService:GetTagged("Barrier") do
			local p = partOf(b)
			if not p or not p:IsDescendantOf(workspace) or (p.Position - r.Position).Magnitude > 130 then continue end
			if not during("barrier", 12) then return nil end
			-- сбоку всегда есть проход (TrackGen); разбить можно, если нужный инструмент едет с собой
			local kind = b:GetAttribute("Kind") or (p.Parent and p.Parent:GetAttribute("Kind"))
			local tool = if kind == "LogPile" then "Axe" else "Pickaxe"
			local _, driver = seat()
			local fell = b.Name ~= "Boulder" and b.Name ~= "LogPile" -- дерево, упавшее поперёк (SkyService): прохода может не быть
			if moving() or not onBoard(tool) then
				return { title = if fell then "A tree fell on the road! Stop and chop it" else "The road is blocked! Go around, there is a gap at one side", rows = if driver then { BRAKE } else nil, target = p }
			end
			return { title = if fell then "Chop the tree with the axe" else ("Go around it, or break it with the %s"):format(tool:lower()), rows = if seat() then { OUT } else {
				{ key = "Take", text = "Take it from the sled", touch = "Tap the round button to take it" },
				{ key = "Use", text = "Hit", touch = "Tap it again to hit" },
			}, target = p }
		end
		return nil
	end },
	{ id = "chop", check = function()
		if info:GetAttribute("State") ~= "Riding" or seat() or heldItem() ~= "Axe" then return nil end
		for _, m in CollectionService:GetTagged("Prop") do -- тупым топором деревья не рубят
			if m:GetAttribute("Holder") == player.UserId and ((m:GetAttribute("Chops") :: number?) or 1) <= 0 then return nil end
		end
		if not during("chop", 8) then return nil end
		return { title = "One axe cuts only 2 trees. Save them for the cold", rows = { { key = "Use", text = "Hit a tree", touch = "Tap the round button to hit a tree" } } }
	end },
	-- придорожная стоянка с лутом: пока новичок не открыл там первый ящик
	{ id = "stop", new = true, check = function()
		if info:GetAttribute("State") ~= "Riding" then return nil end
		local r = root()
		if not r then return nil end
		if warmth() < 45 and not done.cold then return nil end -- замерзает: важнее поесть
		local best: BasePart?, bd = nil, 110
		for _, stop in CollectionService:GetTagged("LootStop") do
			for _, c in stop:GetChildren() do
				if not c:IsA("BasePart") or not c:HasTag("LootCrate") then continue end
				local d = (c.Position - r.Position).Magnitude
				if d > 110 then continue end
				if c:GetAttribute("Opened") then done.stop = true return nil end
				if closed(c) and d < bd then best, bd = c, d end
			end
		end
		if not best or not during("stop", 45) then return nil end
		local seated, driver = seat()
		if not seated then return { title = "Open the crate", rows = { { key = "Interact", text = "Hold to open", touch = "Hold the round button" } }, target = best } end
		if moving() then return { title = "Crates by the road! Stop if you want loot", rows = if driver then { BRAKE } else nil, target = best } end
		return { title = "Get out and open the crates, or ride on", rows = { OUT }, target = best }
	end },
	{ id = "cold", new = true, check = function()
		if info:GetAttribute("State") ~= "Riding" or warmth() > 55 then return nil end
		-- на телефоне у едущего водителя вместо кнопки «взять» стоит прыжок
		if player:GetAttribute("TouchRide") then return { title = "You are getting cold! Stop and eat something", rows = { BRAKE } } end
		if not during("cold", 9) then return nil end
		return { title = "You are getting cold! Eat something", rows = {
			{ key = "Take", text = "Take food from the sled", touch = "Tap the round button to take food" },
			{ key = "Use", text = "Eat it", touch = "Tap it again to eat" },
		} }
	end },
	-- магазин: всем, когда хватает на первый скин
	{ id = "shop", check = function()
		if not player:GetAttribute("InLobby") or player:GetAttribute("SceneCam") ~= nil or player:GetAttribute("PartyPad") then return nil end
		if ((player:GetAttribute("OwnedSkins") :: string?) or "Classic") ~= "Classic" then done.shop = true return nil end
		local cheapest = math.huge
		for _, s in Config.Skins do if s.Price > 0 then cheapest = math.min(cheapest, s.Price) end end
		if ((player:GetAttribute("Snowflakes") :: number?) or 0) < cheapest or player:GetAttribute("LobbyCard") then return nil end
		if not during("shop", 10) then return nil end
		return { title = "You can buy a new sled look in the workshop", target = nearest("SkinShop", nil, 1000) }
	end },
}

---------------------------------------------------------------- показ
local step = 0 -- самый дальний показанный шаг
local wasTitle = "" -- его последняя строка
local cheer = 0 -- до какого времени хвалим за пройденный шаг
local function show(c: Card?)
	target = c and c.target
	-- своё «сделай это» есть на карточке: RunHud не повторяет его сверху
	player:SetAttribute("Guide", if c and c.n then true else nil)
	if not c then Ui.show(card, false) return end
	local n = c.n
	local up = n ~= nil and n > step and step > 0
	if n and n > step then
		step = n
		if up then cheer = os.clock() + 1.1; Sfx.play("Triangle", nil, 0.25) end
	end
	if n and os.clock() < cheer and wasTitle ~= "" then
		-- миг похвалы: прошлый шаг зелёным, потом следующий
		Ui.setText(head, "✓ Done"); head.TextColor3 = GREEN
		title.Text = wasTitle; title.TextColor3 = GREEN
		drawRows(nil)
		target = nil
		Ui.show(card, true)
		return
	end
	local good = c.good == true
	head.TextColor3 = GOLD
	Ui.setText(head, if n then ("First trip  %d/%d"):format(n, STEPS) else "")
	head.Visible = n ~= nil
	title.TextColor3 = if good then GREEN else Color3.new(1, 1, 1)
	if n then wasTitle = c.title end
	if title.Text ~= c.title then
		-- цифры меняются на месте, новая строка чуть подпрыгивает
		local same = title.Text:gsub("[%d%.]+", "") == c.title:gsub("[%d%.]+", "")
		title.Text = c.title
		if not same then Ui.pop(card, 1.05) end
	end
	drawRows(c.rows)
	Ui.show(card, true)
end

local function pick(): Card?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 or char:GetAttribute("Ragdolled") or char:GetAttribute("Frozen") then return nil end
	if player:GetAttribute("RoadPoint") then return nil end -- заблудился: дорогу назад показывает OffRoadHUD
	for _, tip in TIPS do
		if done[tip.id] or (tip.new and (not newbie or finished)) then continue end
		local c = tip.check()
		if c then return c end
	end
	return guide()
end

---------------------------------------------------------------- кнопка в админке
-- включили: обучение с начала, чей бы ни был профиль; выключили: карточка гаснет.
-- С площадки в лобби поездка уходит на другой сервер, атрибут там пропадает: включение помнит TeleportSetting
local function switch()
	local on = player:GetAttribute("AdminGuide") == true
	pcall(function() TeleportService:SetTeleportSetting("AdminGuide", on) end)
	finished = not on
	if not on then return end
	newbie = true
	table.clear(done); table.clear(timed)
	step, wasTitle, cheer, bye = 0, "", 0, 0
	outAt, metAt = nil, nil
	local st, stage = info:GetAttribute("State"), num("Stage")
	fromStage = if st == "Riding" then stage elseif st == "Camp" then math.max(1, stage - 1) else nil
end
player:GetAttributeChangedSignal("AdminGuide"):Connect(switch)
info:GetAttributeChangedSignal("State"):Connect(function()
	if info:GetAttribute("State") == "Waiting" then fromStage = nil end
end)
task.spawn(function()
	local ok, was = pcall(function() return TeleportService:GetTeleportSetting("AdminGuide") end)
	if ok and was == true and not player:GetAttribute("AdminGuide") then Remotes:WaitForChild("AdminAction"):FireServer("Tools", "guide") end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	gui.Enabled = not Ui.isMenuOpen() or player:GetAttribute("CursorFree") == true or player:GetAttribute("PartyPad") ~= nil -- под окном карточка не нужна
	acc += dt
	if acc < 0.2 then return end
	acc = 0
	show(pick())
end)
