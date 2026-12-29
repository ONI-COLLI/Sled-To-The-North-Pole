--!strict
-- Группы в лобби. Игрок заходит на площадку и становится её хозяином: выбирает, сколько мест (1–4, админ до 8) и кого пускать
-- (всех, друзей, никого). По кнопке GO вся группа уезжает на отдельный сервер того же места, где идёт только её забег;
-- после забега — обратно в лобби. В Studio переезда нет: группа едет к саням на этом же сервере.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local Season = require(ReplicatedStorage.Shared.Season)
local Stats = require(script.Parent.Stats)
local P = Config.Party
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local function notify(p: Player, text: string, kind: string?) Remotes.Notify:FireClient(p, text, kind or "info") end

---------------------------------------------------------------- переезд
-- не удалось начать: Roblox даёт параметры, чтобы отправить игрока туда же, где уже остальные
local retries: {[Player]: number} = {}
TeleportService.TeleportInitFailed:Connect(function(p: Player, result: Enum.TeleportResult, msg: string, placeId: number, options: any)
	warn(("[Party] teleport failed for %d: %s %s"):format(p.UserId, result.Name, msg))
	local n = (retries[p] or 0) + 1
	retries[p] = n
	if n > 3 then return end
	task.delay(2 * n, function()
		if p.Parent == Players then pcall(TeleportService.TeleportAsync, TeleportService, placeId, {p}, options) end
	end)
end)

local function here(list: {Player}): {Player}
	local out = {}
	for _, p in list do if p.Parent == Players then table.insert(out, p) end end
	return out
end

-- сохранить всех разом. На новом сервере данные читаются заново, поэтому без записи не уезжаем
local function saveAll(list: {Player}): boolean
	local left, ok = #list, true
	for _, p in list do
		task.spawn(function()
			if not DataService.flush(p) then ok = false end
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 20 do task.wait(0.1) end
	return ok and left <= 0
end

-- отправить и дождаться, пока уедут. true — все уехали
local function send(list: {Player}, options: TeleportOptions?): boolean
	for _, p in list do retries[p] = nil end
	local ok, err = false, nil :: any
	for try = 1, 3 do
		local now = here(list)
		if #now == 0 then return true end
		ok, err = pcall(function() return TeleportService:TeleportAsync(game.PlaceId, now, options) end)
		if ok then break end
		warn("[Party] TeleportAsync: " .. tostring(err))
		task.wait(1.5 * try)
	end
	if not ok then return false end
	local t0 = os.clock()
	while #here(list) > 0 and os.clock() - t0 < P.TeleportTimeout do task.wait(0.25) end
	return #here(list) == 0
end

---------------------------------------------------------------- сервер забега: хозяин группы и дорога назад
if RunState.Kind == "Run" then
	local modeSet = false
	local function onPlayer(p: Player)
		-- Host ставит сервер лобби; от него зависят только вид и роль саней
		local ok, join = pcall(function() return p:GetJoinData() end)
		local data = ok and join and join.TeleportData
		local host = type(data) == "table" and data.Host
		if type(host) == "number" and workspace:GetAttribute("PartyHost") == nil then workspace:SetAttribute("PartyHost", host) end
		-- режим нового забега привозит первый приехавший. У продолженной поездки он в самой записи (RunSave.restore), здесь его нет
		if type(data) == "table" and type(data.Mode) == "string" and not modeSet then
			modeSet = true
			RunState.set("Mode", RunState.goodMode(data.Mode))
		end
		-- чья это поездка (TripService); nil — запись в лагерях не ведётся
		if type(data) == "table" and type(data.Owner) == "number" then workspace:SetAttribute("TripOwner", data.Owner) end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do onPlayer(p) end
	RunState.BackToLobby.OnInvoke = function(): boolean
		local list = Players:GetPlayers()
		if not saveAll(list) then
			for _, p in list do notify(p, "Couldn't save your progress, so the group stays here", "warn") end
			return false
		end
		if not send(list, nil) then return false end
		-- пока группа уезжала, мог приехать опоздавший: ему здесь тоже делать нечего
		local late = Players:GetPlayers()
		return #late == 0 or (saveAll(late) and send(late, nil))
	end
	return
end

---------------------------------------------------------------- лобби: площадки
type Pad = { index: number, zone: BasePart, model: Model, members: {Player}, owner: Player?, max: number, mode: string, level: string, -- mode: кого пускать; level: режим забега (Config.Modes)
	
	goAt: number?, trip: boolean, busy: boolean, sled: Model?, labels: {TextLabel},
	run: any, seats: {Seat}, home: {[Seat]: CFrame}, seatOf: {[Player]: Seat}, sat: {[Player]: boolean}, tryAt: {[Player]: number},
	idle: number } -- idle: сколько секунд хозяин ничего не делает, пока его ждут
local pads: {Pad} = {}
local padOf: {[Player]: Pad} = {}
local MODES = { Open = "OPEN", Friends = "FRIENDS ONLY", Closed = "CLOSED" }
local COLOR = { Idle = Color3.fromRGB(255, 235, 190), Open = Color3.fromRGB(90, 220, 110), Friends = Color3.fromRGB(70, 170, 255), Closed = Color3.fromRGB(240, 70, 60) }

-- сани-витрина: вид и роль, без физики; kit — с полным набором деталей
local function dressSled(m: Model, skin: string, role: string, kit: boolean?)
	SledLook.setSkin(m, skin)
	if kit then SledLook.showKit(m) end
	SledLook.setRole(m, role)
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
end
local function showSled(at: BasePart): Model
	local m = Instance.new("Model"); m.Name = "DisplaySled"
	local b = Instance.new("Part"); b.Name = "Base"; b.Size = Vector3.one; b.CFrame = at.CFrame; b.Transparency = 1
	b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.Parent = m
	m.PrimaryPart = b
	m.Parent = at.Parent
	return m
end

local function textRows(sign: BasePart, rows: {number}): {TextLabel}
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40; sg.LightInfluence = 0; sg.Parent = sign
	local out, y = {}, 0
	for _, h in rows do
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, h); t.Position = UDim2.fromScale(0, y); t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne; t.TextScaled = true; t.TextColor3 = Color3.new(1, 1, 1); t.Text = ""; t.Parent = sg
		y += h
		table.insert(out, t)
	end
	return out
end

-- доска, кромка и атрибуты зоны (по ним рисует окно PartyUI)
local function sync(pad: Pad)
	local z = pad.zone
	local names = {}
	for _, p in pad.members do table.insert(names, p.DisplayName) end
	z:SetAttribute("Owner", if pad.owner then pad.owner.UserId else nil)
	z:SetAttribute("OwnerName", if pad.owner then pad.owner.DisplayName else nil)
	z:SetAttribute("Max", pad.max); z:SetAttribute("Mode", pad.mode); z:SetAttribute("Count", #pad.members)
	z:SetAttribute("Names", table.concat(names, "\n")); z:SetAttribute("GoAt", pad.goAt); z:SetAttribute("Busy", pad.busy)
	-- когда сани тронулись (по часам сервера): по нему каждый игрок сам ведёт их по склону (LobbyScene). Отменили — nil, сани на месте
	z:SetAttribute("Slide", if pad.goAt then pad.goAt - P.Countdown elseif pad.busy then z:GetAttribute("Slide") or workspace:GetServerTimeNow() - P.Countdown else nil)
	z:SetAttribute("TripM", if pad.trip and pad.goAt and pad.owner then pad.owner:GetAttribute("TripM") else nil)
	-- продолжают поездку — режим у неё свой
	local level = RunState.goodMode(if pad.trip and pad.owner then pad.owner:GetAttribute("TripMode") else pad.level)
	z:SetAttribute("RunMode", level)
	local full = #pad.members >= pad.max
	local head, big, foot = pad.labels[1], pad.labels[2], pad.labels[3]
	local color = COLOR.Idle
	if not pad.owner then
		head.Text, big.Text, foot.Text = "GROUP " .. pad.index, "STEP IN", "TO START A RUN"
	else
		head.Text = pad.owner.DisplayName .. "'s group"
		big.Text = ("%d / %d"):format(#pad.members, pad.max)
		foot.Text = if pad.busy then "LEAVING..." elseif pad.goAt then "GET READY!" else string.upper(level) .. "  ·  " .. (if full then "FULL" else MODES[pad.mode])
		color = if full or pad.busy then COLOR.Closed else (COLOR :: any)[pad.mode]
	end
	foot.TextColor3 = color
	for _, d in pad.model:GetDescendants() do
		if d.Name == "Glow" and d:IsA("BasePart") then d.Color = color end
	end
end

-- сколько мест может открыть этот хозяин: у админов (Config.Party.Admins) больше
local function limitOf(p: Player): number
	return if table.find(P.Admins, p.UserId) then P.AdminMax else P.Max
end

-- режим ещё закрыт: сначала дойти до полюса (Finishes ставит только сервер, до загрузки профиля там 0). Админам открыто всё
local function locked(p: Player, level: string): boolean
	local need = (Config.Modes :: any)[level].Poles
	return need ~= nil and not table.find(P.Admins, p.UserId) and ((p:GetAttribute("Finishes") :: number?) or 0) < need
end

local function setOwner(pad: Pad, p: Player?)
	pad.owner = p
	pad.goAt, pad.trip, pad.idle = nil, false, 0
	local spot = pad.model:FindFirstChild("SledSpot")
	if spot and spot:IsA("BasePart") then
		if pad.sled then pad.sled:Destroy() end
		local m = showSled(spot)
		pad.sled = m
		-- пустая площадка: простые сани ждут пассажиров
		if p then dressSled(m, DataService.equippedSkin(p), DataService.sledRole(p))
		else dressSled(m, Config.DefaultSkin, Config.DefaultSledRole) end
	end
	if not p then pad.max, pad.mode, pad.level = P.Max, "Open", "Medium" return end
	-- один на площадке — его прошлый выбор; место хозяина перешло — выбор группы остаётся
	if #pad.members <= 1 then pad.level = DataService.runMode(p) end
	if locked(p, pad.level) then pad.level = "Medium" end
	-- админ сразу открывает все места; к обычному игроку большая группа переходит без новых мест
	if #pad.members <= 1 then pad.max = limitOf(p)
	else pad.max = math.max(math.min(pad.max, limitOf(p)), #pad.members) end
end

---------------------------------------------------------------- места в санях площадки
local function humOf(p: Player): Humanoid?
	local c = p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function standUp(p: Player)
	local hum = humOf(p)
	local s = hum and hum.SeatPart
	if not hum or not s or not s:GetAttribute("PadSeat") then return end
	local w = s:FindFirstChild("SeatWeld")
	if w then w:Destroy() end -- иначе перенос утащил бы за собой сиденье
	hum.Sit = false
end
local function sitDown(p: Player, pad: Pad)
	local hum = humOf(p)
	if not hum or hum.Health <= 0 or hum.SeatPart then return end
	local seat = pad.seatOf[p]
	if not seat then
		local used = {}
		for _, s in pad.seatOf do used[s] = true end
		for _, s in pad.seats do if not used[s] and not s.Occupant then seat = s break end end
		if not seat then return end
		pad.seatOf[p] = seat
	end
	-- перенос сидящего (RunManager) мог утащить сиденье за собой
	local home = pad.home[seat :: Seat]
	if home and ((seat :: Seat).Position - home.Position).Magnitude > 0.5 then (seat :: Seat).CFrame = home end
	(seat :: Seat):Sit(hum)
end

local function leave(p: Player)
	local pad = padOf[p]
	if not pad then return end
	padOf[p] = nil
	p:SetAttribute("PartyPad", nil)
	standUp(p)
	pad.seatOf[p], pad.sat[p], pad.tryAt[p] = nil, nil, nil
	local i = table.find(pad.members, p)
	if i then table.remove(pad.members, i) end
	if pad.owner == p then setOwner(pad, pad.members[1]) end -- хозяином становится следующий; отсчёт отменяется
	if #pad.members == 0 then pad.busy = false; pad.run = nil end
	sync(pad)
end

local function join(p: Player, pad: Pad)
	padOf[p] = pad
	table.insert(pad.members, p)
	pad.idle = 0
	if not pad.owner then setOwner(pad, p) end
	Stats.first(p, "Stepped on a pad")
	p:SetAttribute("PartyPad", pad.index)
	sitDown(p, pad) -- вошёл — сразу в санях
	pad.tryAt[p] = os.clock() + 0.8
	sync(pad)
end

local shoved: {[Player]: number} = {} -- только что вывели: площадка пока не ловит
local function pushOut(p: Player, pad: Pad, why: string?)
	local exit = pad.model:FindFirstChild("Exit")
	local c = p.Character
	if c and exit and exit:IsA("BasePart") then
		shoved[p] = os.clock() + 1.5
		c:PivotTo(exit.CFrame)
		-- сразу после саней место персонажа решает компьютер игрока, и первый перенос может пропасть
		task.spawn(function()
			for _ = 1, 8 do
				task.wait(0.12)
				if p.Character ~= c or not c.Parent or padOf[p] then return end
				if (c:GetPivot().Position - exit.Position).Magnitude > 9 then c:PivotTo(exit.CFrame) end
			end
		end)
	end
	if why then notify(p, why, "warn") end
end

-- можно ли войти; проверка дружбы ждёт ответа Roblox, поэтому идёт отдельно от цикла
local asking: {[Player]: boolean} = {}
local function inside(z: BasePart, pos: Vector3): boolean
	local lp, h = z.CFrame:PointToObjectSpace(pos), z.Size / 2
	return math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z
end
local going: {[Player]: boolean} = {} -- уезжает в свою поездку или к друзьям: площадки его не ловят
local asked: {[Player]: number} = {} -- спросили про новый забег вместо поездки
local tripAt: {[Player]: number} = {}
local function tryJoin(p: Player, pad: Pad)
	if asking[p] or going[p] or os.clock() < (shoved[p] or 0) then return end
	if pad.owner == nil then join(p, pad) return end
	if pad.busy or pad.goAt then pushOut(p, pad, "This group is already leaving") return end
	if #pad.members >= pad.max then pushOut(p, pad, "This group is full") return end
	if pad.mode == "Closed" then pushOut(p, pad, "This group is closed") return end
	if pad.mode == "Open" then join(p, pad) return end
	asking[p] = true
	task.spawn(function()
		local owner = pad.owner :: Player
		local ok, yes = pcall(function() return p:IsFriendsWithAsync(owner.UserId) end)
		asking[p] = nil
		if p.Parent ~= Players or padOf[p] or going[p] then return end
		-- прошёл мимо, пока ждали: посадка притянула бы его через всё лобби
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not p:GetAttribute("InLobby") or not inside(pad.zone, root.Position) then return end
		if not ok or not yes then pushOut(p, pad, ("Only friends of %s can join"):format(owner.DisplayName)) return end
		-- пока ждали ответа, всё могло измениться
		if pad.owner ~= owner or pad.busy or pad.goAt or #pad.members >= pad.max or pad.mode == "Closed" then return end
		join(p, pad)
	end)
end

---------------------------------------------------------------- отъезд
-- Поездку записывают в лагерях тому, кто собрал группу (Owner). Trip — её номер, если продолжают старую.
-- Shut — хозяин закрыл группу: попутчиков из лобби не зовём; Pals — зовём только его друзей (RejoinService)
local function runOptions(host: Player, trip: string?, mode: string, size: number, level: string?): TeleportOptions -- level — режим, только у нового забега
	local options = Instance.new("TeleportOptions")
	local run = HttpService:GenerateGUID(false)
	options.ReservedServerId = run
	options:SetTeleportData({ Host = host.UserId, Run = run, Owner = host.UserId, Trip = trip, Shut = mode == "Closed", Pals = mode == "Friends", At = os.time(), Size = size, Mode = level }) -- Size: скольких ждать на экране загрузки (LoadGate)
	return options
end

-- игрок уезжает к друзьям (RejoinService). false — его группа уже отправляется
RunState.QuitPad.OnInvoke = function(p: Player, on: boolean): boolean
	if not on then going[p] = nil return true end
	local pad = padOf[p]
	if going[p] or (pad and pad.busy) then return false end
	going[p] = true
	if pad then leave(p); pushOut(p, pad) end -- не вышло уехать — стоит рядом, а не снова в чужих санях
	return true
end

-- продолжить поездку одному, без площадки: из плашки в лобби. Друзья приедут следом
RunState.StartTrip.OnInvoke = function(p: Player): boolean
	if going[p] or p.Parent ~= Players or not DataService.trip(p) or os.clock() < (tripAt[p] or 0) then return false end
	tripAt[p] = os.clock() + 3 -- каждый вызов — запрос в хранилище
	local pad = padOf[p]
	if pad and pad.busy then return false end
	if RunState.Kind == "Studio" and RunState.get("State") ~= "Waiting" then notify(p, "A run is already going on this test server", "warn") return false end
	going[p] = true
	if pad then leave(p) end -- группа уезжает без него
	local function stay(why: string): boolean
		going[p] = nil
		if p.Parent == Players then notify(p, why, "warn") end
		return false
	end
	local ok, trip = DataService.claimTrip(p)
	if not ok then return stay("Couldn't open your trip. Try again") end
	if not trip then return stay("That trip is already over") end
	if RunState.Kind == "Studio" then
		workspace:SetAttribute("PartyHost", p.UserId); workspace:SetAttribute("TripOwner", p.UserId)
		RunState.LeaveLobby:Fire({p})
		RunState.Continue:Fire(p, trip.Id)
		task.delay(5, function() going[p] = nil end) -- пока переносим к саням, площадка его не ловит
		return true
	end
	if not saveAll({p}) then return stay("Couldn't save your progress. Try again") end
	if not send({p}, runOptions(p, trip.Id, "Open", 1)) then return stay("Couldn't start the trip. Try again") end
	going[p] = nil
	return true
end

local function launch(pad: Pad)
	pad.goAt = nil
	local owner = pad.owner
	if not owner then return end
	local old = pad.trip
	local run = {} -- этот отъезд; площадку могла уже занять другая группа
	pad.run = run
	pad.busy = true
	sync(pad)
	local list = table.clone(pad.members)
	local function cancel(why: string)
		for _, p in here(list) do notify(p, why, "warn") end
		if pad.goAt or pad.run ~= run then return end -- площадку уже занял другой хозяин, и у него идёт отсчёт: его выбор не трогаем
		pad.busy, pad.trip = false, false
		sync(pad)
	end
	local id: string? = nil
	if old then
		if RunState.Kind == "Studio" and RunState.get("State") ~= "Waiting" then cancel("A run is already going on this test server") return end
		local ok, trip = DataService.claimTrip(owner)
		if not ok then cancel("Couldn't open the trip. Try again") return end
		if not trip then cancel("That trip is already over") return end
		id = trip.Id
		-- пока открывали, хозяин ушёл: чужую поездку без него не начинаем
		if pad.owner ~= owner then cancel("The group owner left") return end
		list = table.clone(pad.members)
	end
	if RunState.Kind == "Studio" then
		if RunState.get("State") ~= "Waiting" then cancel("A run is already going on this test server") return end
		if not id then RunState.set("Mode", pad.level) end -- до leave: последний вышедший сбрасывает выбор площадки
		workspace:SetAttribute("PartyHost", owner.UserId); workspace:SetAttribute("TripOwner", owner.UserId)
		for _, p in list do going[p] = true; leave(p) end -- пока переносим к саням, площадка их не ловит
		task.wait(0.1)
		RunState.LeaveLobby:Fire(here(list))
		if id then RunState.Continue:Fire(owner, id) end
		task.delay(6, function() for _, p in list do going[p] = nil end end)
		return
	end
	if not saveAll(list) then cancel("Couldn't save your progress. Try again") return end
	list = table.clone(pad.members) -- кто-то мог выйти, пока сохраняли
	if #list == 0 then return end
	-- новый хозяин мог бы так потерять свою поездку: его про новый забег не спрашивали
	if pad.owner ~= owner then cancel("The group owner left") return end
	if not send(list, runOptions(owner, id, pad.mode, #list, if id then nil else pad.level)) then cancel("Couldn't start the run. Try again") end
end

local lastCall: {[Player]: number} = {}
local action = Instance.new("RemoteEvent"); action.Name = "PartyAction"; action.Parent = Remotes
action.OnServerEvent:Connect(function(p: Player, what: any, value: any)
	local now = os.clock()
	if (lastCall[p] or 0) > now then return end
	lastCall[p] = now + 0.12
	local pad = padOf[p]
	if pad and what == "leave" and not pad.busy then
		leave(p)
		pushOut(p, pad)
		return
	end
	if not pad or pad.owner ~= p or pad.busy then return end
	pad.idle = 0
	if what == "max" and type(value) == "number" and value == value then
		pad.max = math.clamp(math.floor(value), math.max(1, #pad.members), math.max(limitOf(p), #pad.members))
	elseif what == "mode" and type(value) == "string" and (MODES :: any)[value] then
		pad.mode = value
	elseif what == "level" and not pad.goAt and type(value) == "string" and (Config.Modes :: any)[value] then
		pad.level = value -- закрытый посмотреть можно, но GO с ним не сработает
		if not locked(p, value) then DataService.setRunMode(p, value) end
	elseif what == "go" and not pad.goAt then
		-- запись не прочиталась: в ней может ждать поездка, и новый забег молча стёр бы её. DataService пробует ещё
		if RunState.Kind ~= "Studio" and not DataService.isLoaded(p) then notify(p, "Your progress is still loading. Try again in a moment", "warn") return end
		if locked(p, pad.level) then notify(p, "Endless opens after you reach the North Pole on Medium or Hard", "warn") return end
		-- своя поездка ждёт: новый забег её сменит, поэтому переспрашиваем
		if DataService.trip(p) and now > (asked[p] or 0) then
			asked[p] = now + 6
			p:SetAttribute("AskNewRun", workspace:GetServerTimeNow() + 6) -- кнопка в PartyUI
			return
		end
		asked[p] = nil
		pad.trip = false
		pad.goAt = workspace:GetServerTimeNow() + P.Countdown
		for _, q in pad.members do Stats.first(q, "Pressed GO") end
	elseif what == "trip" and not pad.goAt and DataService.trip(p) then
		pad.trip = true -- продолжить поездку хозяина всей группой
		pad.goAt = workspace:GetServerTimeNow() + P.Countdown
	elseif what == "cancel" then
		pad.goAt, pad.trip = nil, false
	else
		return
	end
	sync(pad)
end)

Players.PlayerRemoving:Connect(function(p)
	leave(p)
	lastCall[p] = nil; asking[p] = nil; retries[p] = nil; going[p] = nil
	asked[p] = nil; tripAt[p] = nil; shoved[p] = nil
end)

---------------------------------------------------------------- запуск
local function addPad(z: Instance)
	if not z:IsA("BasePart") or not z.Parent or not z.Parent:IsA("Model") then return end
	for _, q in pads do if q.zone == z then return end end
	local model = z.Parent :: Model
	local sign = model:WaitForChild("Sign", 10)
	if not sign or not sign:IsA("BasePart") then return end
	local pad: Pad = { index = (z:GetAttribute("Index") :: number?) or #pads + 1, zone = z, model = model, members = {}, owner = nil,
		max = P.Max, mode = "Open", level = "Medium", goAt = nil, trip = false, busy = false, sled = nil, labels = textRows(sign, {0.26, 0.48, 0.26}),
		run = nil, seats = {}, home = {}, seatOf = {}, sat = {}, tryAt = {}, idle = 0 }
	local seats = model:WaitForChild("Seats", 10)
	if seats then
		for k = 1, #seats:GetChildren() do
			local s = seats:FindFirstChild("PadSeat" .. k) :: Seat
			table.insert(pad.seats, s); pad.home[s] = s.CFrame
		end
	end
	table.insert(pads, pad)
	setOwner(pad, nil)
	sync(pad)
end
CollectionService:GetInstanceAddedSignal("PartyPad"):Connect(addPad)
for _, z in CollectionService:GetTagged("PartyPad") do addPad(z) end

-- Хозяин отошёл от компьютера, а его ждут — попутчики в санях или те, кому не хватило площадки: место хозяина переходит дальше.
-- Одного на площадке, пока никто не ждёт, не трогаем: он может ждать друга
local function idleOwners(dt: number)
	local full = #pads > 0
	for _, pad in pads do if not pad.owner then full = false break end end
	if full then
		full = false
		for _, q in Players:GetPlayers() do if q:GetAttribute("InLobby") and not padOf[q] and not going[q] then full = true break end end
	end
	for _, pad in pads do
		local p = pad.owner
		if not p or pad.busy or pad.goAt or not (full or #pad.members > 1) then pad.idle = 0 continue end
		local was = pad.idle
		pad.idle += dt
		if pad.idle >= P.IdleOut then
			leave(p)
			pushOut(p, pad, "You didn't press GO, so your place went to the others")
			full = false -- одной площадки хватит
		elseif was < P.IdleWarn and pad.idle >= P.IdleWarn then
			notify(p, ("Others are waiting: press GO in %d seconds or lose your place"):format(P.IdleOut - P.IdleWarn), "warn")
		end
	end
end

task.spawn(function()
	while true do
		idleOwners(task.wait(0.2))
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local at: Pad? = nil
			-- данные ещё грузятся: на площадке показали бы чужой вид саней
			if root and root:IsA("BasePart") and p:GetAttribute("InLobby") and p:GetAttribute("DataLoaded") ~= nil then
				for _, pad in pads do if inside(pad.zone, root.Position) then at = pad break end end
			end
			local mine = padOf[p]
			if mine and mine == at then
				local hum = humOf(p)
				if hum and mine.seatOf[p] and hum.SeatPart == mine.seatOf[p] then mine.sat[p] = true
				elseif mine.sat[p] and not mine.busy and not mine.goAt then leave(p); pushOut(p, mine) -- спрыгнул — вышел из группы
				elseif os.clock() > (mine.tryAt[p] or 0) then mine.tryAt[p] = os.clock() + 0.8; sitDown(p, mine) end
				continue
			end
			if mine == at then continue end
			if mine then
				local off = mine.goAt ~= nil or mine.busy
				leave(p)
				if off and not at then pushOut(p, mine) end -- выпал на ходу: не оставляем на склоне
			end
			if at then tryJoin(p, at) end
		end
		for _, pad in pads do
			if pad.goAt and not pad.busy and workspace:GetServerTimeNow() >= pad.goAt then task.spawn(launch, pad) end
		end
	end
end)

---------------------------------------------------------------- выставочные сани в мастерской: по очереди показывают роли
local function runShow(at: Instance)
	if not at:IsA("BasePart") then return end
	local sign = at:WaitForChild("Sign", 10)
	local label = if sign and sign:IsA("BasePart") then textRows(sign, {1})[1] else nil
	local m = showSled(at)
	local i, was = 0, ""
	while at:IsDescendantOf(workspace) do
		local role = Config.SledRoles[i % #Config.SledRoles + 1]
		local skin = Config.Skins[i % #Config.Skins + 1]
		if Season.newYear() then
			-- в праздник на витрине стоят новогодние сани в новогодней раскраске
			for _, r in Config.SledRoles do if (r :: any).Event then role = r end end
			for _, s in Config.Skins do if (s :: any).Event then skin = s end end
		else
			if (skin :: any).Event then skin = Config.Skins[1] end
			if (role :: any).Event then role = Config.SledRoles[1] end
		end
		local key = skin.Id .. role.Id
		if key ~= was then
			was = key
			dressSled(m, skin.Id, role.Id, true)
			if label then label.Text = role.Title .. ": " .. role.Text end
		end
		i += 1
		task.wait(9)
	end
end
CollectionService:GetInstanceAddedSignal("ShowSled"):Connect(runShow)
for _, s in CollectionService:GetTagged("ShowSled") do task.spawn(runShow, s) end
