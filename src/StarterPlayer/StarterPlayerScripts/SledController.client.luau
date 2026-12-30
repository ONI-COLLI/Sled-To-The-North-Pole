--!strict
-- Управление санями на клиенте водителя, HUD, камера и эффекты аварий.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Plow = require(ReplicatedStorage.Shared.Plow)
local CandySled = require(ReplicatedStorage.Shared:WaitForChild("CandySled"))
local Upright = require(ReplicatedStorage.Shared:WaitForChild("Upright"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local S = Config.Sled
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local sled: Model? = nil
local base: BasePart? = nil
local seat: VehicleSeat? = nil
local drive: VectorForce? = nil
local turn: Torque? = nil
local isDriver = false
local goSent = 0
local satAt = 0 -- когда сели: тем же нажатием Space, которым запрыгнули, не выпрыгиваем
local humanoid: Humanoid? = nil
local lastJump = 0
local grounded = false
local lastSled: Model? = nil
local shakeUntil, shakePower = 0, 0
local R = Config.Ride
local wedgedAt: number? = nil -- с какого момента сани почти стоят
local freedAt = -99 -- последний рывок из клина
local ride = {
	sliding = false, pushHeld = false, lastKick = -99, rhythm = 0,
	was = -1, kick = 0, acc = 0, fovAt = os.clock(), -- обзор: прошлая скорость и рывок
	lastBump = -99, wasGrounded = true, lastUpVel = 0,
	rolledAt = -99, softUntil = -99, sodaAt = -99, -- детали конфетной долины
}
-- Защита физики. Одна нецелая сила (NaN, бесконечность) уносила сани в пустоту навсегда: водитель видел огромное
-- отрицательное число вместо скорости. Поэтому силы проверяются, а испорченные сани возвращаются на последнее целое место
local function under(x: Vector3, cap: number): boolean return x.Magnitude < cap end -- NaN и бесконечность дают false
local function tame(x: Vector3, cap: number): Vector3
	local n = x.Magnitude
	if n < cap then return x end
	if n ~= n or n == math.huge then return Vector3.zero end
	return x * (cap / n)
end
local guard = { cf = nil :: CFrame?, base = nil :: BasePart?, tp = nil :: any, back = nil :: CFrame?, faultAt = -99, joint = nil :: Constraint?, jointAt = 0 }
local function fault(what: string)
	if os.clock() - guard.faultAt < 1 then return end
	guard.faultAt = os.clock()
	warn("[SledFault] " .. what)
	local r = Remotes:FindFirstChild("SledFault") :: RemoteEvent?
	if r then r:FireServer(string.sub(what, 1, 400)) end
end
local passengerLean: {[number]: number} = {}
local passengerHopAt: {[number]: number} = {}
local passengerHopSeq: {[number]: number} = {}
local coopWindowUntil, coopPending = 0, 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

---------------------------------------------------------------- HUD
local FONT = Ui.Font
local DARK = Ui.Colors.Dark
local gui = Instance.new("ScreenGui")
gui.Name = "SledHud"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = false
-- тот же масштаб, что и у RunHud, чтобы полоски не наезжали друг на друга на маленьких экранах
local uiScale = Instance.new("UIScale"); uiScale.Parent = gui
local function hudScale(): number
	return Ui.hudScale()
end

-- скорость — просто число снизу по центру, топливо мотора — мелко справа от неё
local speedPill = Ui.label(gui, "0", 28, { Size = UDim2.fromOffset(80, 28), Position = UDim2.new(0.5, 0, 1, -12), AnchorPoint = Vector2.new(0.5, 1) })
local speedLabel = speedPill
local fuelPill = Ui.label(gui, "", 15, { Size = UDim2.fromOffset(90, 18), Position = UDim2.new(0.5, 38, 1, -15), AnchorPoint = Vector2.new(0, 1), TextXAlignment = Enum.TextXAlignment.Left, Visible = false })
local fuelLabel = fuelPill
local hpPill, hpFill = Ui.meter(gui, "❄", Color3.fromRGB(120, 200, 255))
hpPill.Visible = false

-- у саней HP нет: снежинка — шкала наледи на полозьях, видна, пока лёд есть.
-- Какие детали стоят на санях: значки над шкалами
local partsRow = Instance.new("Frame"); partsRow.Name = "PartsRow"; partsRow.AnchorPoint = Vector2.new(0, 1); partsRow.Size = UDim2.fromOffset(190, 16)
partsRow.BackgroundTransparency = 1; partsRow.Parent = gui
local partsList = Instance.new("UIListLayout"); partsList.FillDirection = Enum.FillDirection.Horizontal; partsList.VerticalAlignment = Enum.VerticalAlignment.Center
partsList.SortOrder = Enum.SortOrder.LayoutOrder; partsList.Padding = UDim.new(0, 2); partsList.Parent = partsRow
local partsShown = ""
local function showParts(icons: string)
	if icons == partsShown then return end
	partsShown = icons
	for _, c in partsRow:GetChildren() do if c:IsA("ImageLabel") then c:Destroy() end end
	for i, cp in utf8.codes(icons) do
		local e = utf8.char(cp)
		local size = if e == "❌" or e == "⚠" then 9 else 16 -- отметка поломки рядом с деталью
		if e ~= " " and cp ~= 0xFE0F then Ui.icon(partsRow, e, {Size = UDim2.fromOffset(size, size), LayoutOrder = i}) end
	end
end
local function partIcons(m: Model): string
	local list = {}
	for _, id in Config.PartsLoot.LaunchSet do
		local def = (Config.Parts :: any)[id]
		if m:GetAttribute("Slot_" .. def.Slot) == id then
			local wear = (m:GetAttribute("Wear_" .. def.Slot) :: number?) or 100
			table.insert(list, def.Icon .. (if wear < Config.Care.Warn then "⚠" else ""))
		end
	end
	-- полозья и сиденья: значок появляется, когда деталь сильно побита (⚠) или её нет (❌)
	for group, icon in { Runners = "🎿", Seats = "🛷" } do
		if group == "Runners" and m:GetAttribute("Slot_Runners") then continue end -- стоит найденная пара: полозья есть
		local worst, missing = 100, false
		for kind, it in Config.Kit.Items :: {[string]: any} do
			if it.Group ~= group then continue end
			if m:GetAttribute("KitIn_" .. kind) then worst = math.min(worst, (m:GetAttribute("KitHP_" .. kind) :: number?) or 100)
			elseif group == "Runners" then missing = missing or ((m:GetAttribute("RunnersOn") :: number?) or 2) < 2 -- на его месте может стоять найденный
			elseif m:GetAttribute("Built") ~= nil then missing = true end
		end
		if missing then table.insert(list, icon .. "❌") elseif worst < Config.Care.Warn then table.insert(list, icon .. "⚠") end
	end
	return table.concat(list, " ")
end

local hint = Instance.new("TextLabel"); hint.AnchorPoint = Vector2.new(0.5, 1); hint.Position = UDim2.new(0.5, 0, 1, -74)
hint.Size = UDim2.fromOffset(640, 28); hint.BackgroundTransparency = 1; hint.Font = FONT; hint.TextSize = 22
hint.TextColor3 = Color3.new(1, 1, 1); hint.TextStrokeTransparency = 0.5; hint.Text = ""; hint.Parent = gui

local popup = Instance.new("TextLabel"); popup.AnchorPoint = Vector2.new(0, 0.5); popup.Position = UDim2.new(0, 18, 0.5, 0); popup.TextXAlignment = Enum.TextXAlignment.Left
popup.Size = UDim2.fromOffset(420, 22); popup.BackgroundTransparency = 1; popup.Font = FONT; popup.TextSize = 21
popup.TextColor3 = Color3.fromRGB(255, 193, 7); popup.TextStrokeColor3 = Color3.fromRGB(74, 45, 0); popup.TextStrokeTransparency = 0
popup.Text = ""; popup.Visible = false; popup.Parent = gui
local popupScale = Instance.new("UIScale"); popupScale.Parent = popup

-- сенсорные кнопки рядом со стандартной кнопкой прыжка
local hopBtn = Instance.new("TextButton"); hopBtn.Name = "HopButton"
hopBtn.AnchorPoint = Vector2.new(1, 1); hopBtn.Position = UDim2.new(1, -144, 1, -40); hopBtn.Size = UDim2.fromOffset(56, 56)
hopBtn.BackgroundColor3 = DARK; hopBtn.BackgroundTransparency = 0.25; hopBtn.Font = FONT; hopBtn.TextSize = 12
hopBtn.TextColor3 = Color3.new(1, 1, 1); hopBtn.Text = "HOP"; hopBtn.Visible = false; hopBtn.Parent = gui
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = hopBtn end
do local st = Instance.new("UIStroke"); st.Color = Color3.new(1, 1, 1); st.Transparency = 0.7; st.Thickness = 1; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = hopBtn end
local boostBtn = hopBtn:Clone(); boostBtn.Name = "BoostButton"; boostBtn.Text = "BOOST"; boostBtn.Position = UDim2.new(1, -144, 1, -104); boostBtn.Parent = gui

gui.Parent = player:WaitForChild("PlayerGui")

local function showPopup(text: string)
	popup.Text = text; popup.Visible = true; popup.TextTransparency = 0; popup.TextStrokeTransparency = 0
	popupScale.Scale = 0.7
	TweenService:Create(popupScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(1.8, function()
		if popup.Text ~= text then return end
		TweenService:Create(popup, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	end)
end

---------------------------------------------------------------- seats
local function findSled(seatPart: Instance?): Model?
	local m = seatPart and seatPart:FindFirstAncestorOfClass("Model")
	if m and CollectionService:HasTag(m, "Sled") then return m end
	return nil
end

local function leave()
	if drive then drive.Force = Vector3.zero end
	if turn then turn.Torque = Vector3.zero end
	sled, base, seat, drive, turn, isDriver = nil, nil, nil, nil, nil, false
	if humanoid then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
end

local function onSeated()
	local hum = humanoid
	if not hum then return end
	local seatPart = hum.SeatPart
	local m = findSled(seatPart)
	if not m or not m.PrimaryPart then leave() return end
	sled = m; lastSled = m
	base = m.PrimaryPart
	satAt = os.clock()
	isDriver = seatPart ~= nil and seatPart:IsA("VehicleSeat")
	seat = if isDriver then seatPart :: VehicleSeat else nil
	drive = base:FindFirstChild("Drive") :: VectorForce
	turn = base:FindFirstChild("Turn") :: Torque
	local track = workspace:FindFirstChild("Track")
	rayParams.FilterDescendantsInstances = if track then {track, workspace.Terrain} else {workspace.Terrain}
	if isDriver then
		ride.sliding = false; ride.pushHeld = false; ride.lastKick = -99; ride.rhythm = 0
		ride.lastBump = -99; ride.wasGrounded = true; ride.lastUpVel = 0
		coopWindowUntil = 0; coopPending = 0
		table.clear(passengerHopSeq) -- пока вёл другой, пассажиры могли прыгать
	end
end

local function onCharacter(char: Model)
	leave()
	humanoid = char:WaitForChild("Humanoid") :: Humanoid
	local hum = humanoid :: Humanoid
	hum:GetPropertyChangedSignal("SeatPart"):Connect(onSeated)
	onSeated()
end
if player.Character then task.spawn(onCharacter, player.Character) end
player.CharacterAdded:Connect(onCharacter)

-- у саней не карабкаемся: борт и стойки Humanoid принимает за лестницу, и Space отбрасывал прочь вместо посадки
task.spawn(function()
	while true do
		task.wait(0.1)
		local hum = humanoid
		local root = hum and hum.RootPart
		if not hum or not root then continue end
		local s = workspace:FindFirstChild("Sled")
		local b = if s and s:IsA("Model") then s.PrimaryPart else nil
		local near = false
		if b then
			local lp = b.CFrame:PointToObjectSpace(root.Position)
			near = math.abs(lp.X) < 8 and math.abs(lp.Z) < 17 and math.abs(lp.Y) < 10
		end
		if hum:GetStateEnabled(Enum.HumanoidStateType.Climbing) == near then
			hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, not near)
		end
	end
end)

---------------------------------------------------------------- кооп: вес, наклон и синхронный подскок пассажиров
local doJump: (() -> ())? = nil
local rideInput = Remotes:WaitForChild("RideInput") :: RemoteEvent

local function onboardPassengers(): (number, number, number, {[number]: BasePart})
	local count, leanSum, zSum, zN = 0, 0, 0, 0
	local ids: {[number]: BasePart} = {}
	if not sled or not base then return 0, 0, 0, ids end
	local cf = base.CFrame
	for _, p in Players:GetPlayers() do
		if p ~= player then
			local c = p.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			local sp = hum and hum.SeatPart
			if sp and sp:IsA("Seat") and not sp:IsA("VehicleSeat") and sp:IsDescendantOf(sled) then
				count += 1
				leanSum += passengerLean[p.UserId] or 0
				local lp = cf:PointToObjectSpace(sp.Position)
				zSum += lp.Z; zN += 1
				ids[p.UserId] = sp
			end
		end
	end
	local avgZ = if zN > 0 then zSum / zN else 0
	local lean = if count > 0 then math.clamp(leanSum / count, -1, 1) else 0
	local balance = math.clamp(avgZ / math.max(R.BalanceRange, 0.1), -1, 1)
	return count, lean, balance, ids
end

-- Ввод пассажира: A/D наклоняют, Ctrl — подскок в такт с водителем. Шлём на сервер,
-- сервер пересылает клиенту водителя (у него network owner физики).
local leanL, leanR = false, false
local localHopSeq = 0
local lastSentLean: number? = nil
local lastSentHop = -1
local lastRideSend = 0

local function localPassenger(): boolean
	local hum = humanoid
	local sp = hum and hum.SeatPart
	return sled ~= nil and sp ~= nil and sp:IsA("Seat") and not sp:IsA("VehicleSeat") and sp:IsDescendantOf(sled)
end

local function keyAction(name: string, code: Enum.KeyCode): InputAction
	local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
	local old = ctx:FindFirstChild(name)
	if old and old:IsA("InputAction") then return old end
	local a = Instance.new("InputAction"); a.Name = name; a.Parent = ctx
	local b = Instance.new("InputBinding"); b.Name = "KeyboardBinding"; b.KeyCode = code; b.Parent = a
	return a
end
local leanLAction = keyAction("RideLeanLeft", Enum.KeyCode.A)
local leanRAction = keyAction("RideLeanRight", Enum.KeyCode.D)
local throttleUpAction = keyAction("RideThrottleUp", Enum.KeyCode.W)
local throttleDownAction = keyAction("RideThrottleDown", Enum.KeyCode.S)
local hopAction = keyAction("RideHop", Enum.KeyCode.LeftControl)
do
	local pad = Instance.new("InputBinding"); pad.Name = "GamepadBinding"; pad.KeyCode = Enum.KeyCode.ButtonR1; pad.Parent = hopAction
	local touch = Instance.new("InputBinding"); touch.Name = "TouchBinding"; touch.UIButton = hopBtn; touch.Parent = hopAction
end

-- F: сесть в сани или встать. На сенсоре — кнопка, видна пешему у саней
local sitAction = keyAction("SitSled", Enum.KeyCode.F)
do
	local pad = Instance.new("InputBinding"); pad.Name = "GamepadBinding"; pad.KeyCode = Enum.KeyCode.ButtonSelect; pad.Parent = sitAction
	local sitBtn = hopBtn:Clone(); sitBtn.Name = "SitButton"; sitBtn.Visible = false; sitBtn.Parent = hopBtn.Parent
	if sitBtn:IsA("TextButton") then sitBtn.Text = "SIT" end
	local touch = Instance.new("InputBinding"); touch.Name = "TouchBinding"; touch.UIButton = sitBtn; touch.Parent = sitAction
	task.spawn(function()
		while true do
			task.wait(0.2)
			local s = workspace:FindFirstChild("Sled")
			local b = if s and s:IsA("Model") then s.PrimaryPart else nil
			local root = humanoid and humanoid.RootPart
			sitBtn.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and sled == nil and b ~= nil and root ~= nil and (b.Position - root.Position).Magnitude < 16
		end
	end)
end
sitAction.Pressed:Connect(function()
	if UserInputService:GetFocusedTextBox() or player:GetAttribute("MenuOpen") then return end
	(Remotes:WaitForChild("SitSled") :: RemoteEvent):FireServer(camera.CFrame.Position, camera.CFrame.LookVector)
end)

-- замёрзший ничем не управляет: ни газом, ни рулём, ни мотором, ни подскоком
local function iced(): boolean
	if player:GetAttribute("InScene") then return true end -- смотрит катсцену
	local c = player.Character
	return c ~= nil and c:GetAttribute("Frozen") == true
end
local function actionDown(a: InputAction): boolean
	if iced() then return false end
	local ok, res = pcall(function() return a:GetState() end)
	return ok and res == true
end

local function sendRideInput(force: boolean?)
	if not localPassenger() then return end
	local now = os.clock()
	local lean = (if actionDown(leanRAction) then 1 else 0) - (if actionDown(leanLAction) then 1 else 0)
	if force or lean ~= lastSentLean or localHopSeq ~= lastSentHop or now - lastRideSend > 0.25 then
		lastSentLean = lean; lastSentHop = localHopSeq; lastRideSend = now
		rideInput:FireServer(lean, localHopSeq)
	end
end

local keyW, keyS = false, false
leanLAction.Pressed:Connect(function() leanL = true; sendRideInput(true) end)
leanLAction.Released:Connect(function() leanL = false; sendRideInput(true) end)
leanRAction.Pressed:Connect(function() leanR = true; sendRideInput(true) end)
leanRAction.Released:Connect(function() leanR = false; sendRideInput(true) end)
throttleUpAction.Pressed:Connect(function() keyW = true end)
throttleUpAction.Released:Connect(function() keyW = false end)
throttleDownAction.Pressed:Connect(function() keyS = true end)
throttleDownAction.Released:Connect(function() keyS = false end)
hopAction.Pressed:Connect(function()
	if iced() then return end
	localHopSeq += 1
	sendRideInput(true)
	if isDriver and doJump then doJump() end
end)

rideInput.OnClientEvent:Connect(function(uid: number, lean: number, hop: number)
	if not isDriver then return end
	local id = tonumber(uid) or 0
	passengerLean[id] = math.clamp(tonumber(lean) or 0, -1, 1)
	local h = tonumber(hop) or 0
	local now = os.clock()
	local seen = passengerHopSeq[id] or h -- только сел за руль: прошлые подскоки не считаем
	passengerHopSeq[id] = math.max(seen, h)
	if h > seen and now - (passengerHopAt[id] or -999) > 0.3 then
		passengerHopAt[id] = now
		if coopWindowUntil > now and coopPending > 0 and base and not base.Anchored then
			coopPending -= 1
			base:ApplyImpulse(base.CFrame.UpVector * base.AssemblyMass * S.JumpPower * R.CoopHopBonus)
		elseif base and not base.Anchored then
			base:ApplyAngularImpulse(base.CFrame.LookVector * base.AssemblyMass * R.PassengerHopWobble * (if id % 2 == 0 then 1 else -1))
		end
	end
end)

---------------------------------------------------------------- input
doJump = function()
	local b = base
	if not (isDriver and b) then return end
	if b.Anchored or b.AssemblyLinearVelocity.Magnitude < S.ExitSpeed then return end
	if not grounded or time() - lastJump < S.JumpCooldown then return end
	lastJump = time()
	local now = os.clock()
	local n, _, _, ids = onboardPassengers()
	local synced = 0
	for uid in ids do
		if now - (passengerHopAt[uid] or -999) <= R.CoopHopWindow then synced += 1 end
	end
	local power = S.JumpPower * (1 + R.CoopHopBonus * synced)
	if n > synced then
		coopWindowUntil = now + R.CoopHopWindow
		coopPending = n - synced
	else
		coopWindowUntil = 0
		coopPending = 0
	end
	b:ApplyImpulse(b.CFrame.UpVector * b.AssemblyMass * power)
end
-- Space на ходу — прыжок с саней: кубарем в сторону (A — влево, иначе вправо), сани едут дальше сами.
-- На малой скорости встаёт сам Humanoid
local bailRemote = Remotes:WaitForChild("SledBail") :: RemoteEvent
local bailSent = 0
UserInputService.JumpRequest:Connect(function()
	local b = base
	if not sled or not b or b.Anchored or b.AssemblyLinearVelocity.Magnitude < S.ExitSpeed then return end
	if os.clock() - satAt < 0.8 or os.clock() - bailSent < 0.5 or iced() then return end
	bailSent = os.clock()
	bailRemote:FireServer(if actionDown(leanLAction) then -1 else 1)
end)

-- true — сани целы. Испорчены (место, скорость или масса не число): сил не даём и возвращаем их туда, где всё было цело.
-- Зовём до физики и сразу после неё: уйди такое место на сервер, сани оказались бы под картой, и движок удалил бы их
local function sound(x: BasePart): boolean
	return under(x.AssemblyLinearVelocity, 1500) and under(x.AssemblyAngularVelocity, 500) and under(x.Position, 1e6) and x.CFrame.UpVector.Magnitude > 0.5
end
local function healSled(b: BasePart): boolean
	local whole = sound(b)
	local body = sled and sled:GetAttribute("TrailerHitched") and sled:FindFirstChild("TrailerBody", true)
	local tb = if body and body:IsA("BasePart") then body else nil
	local tpNow = sled and sled:GetAttribute("Teleported")
	if guard.base ~= b or guard.tp ~= tpNow then
		-- сервер переставил сани: старое место не годится. Но если они у нас сломаны, другого места мы не знаем
		if whole then guard.cf, guard.back = b.CFrame, nil elseif guard.base ~= b then guard.cf, guard.back = nil, nil end
		guard.base, guard.tp = b, tpNow
	end
	local mass = b.AssemblyMass
	if whole and mass > 0 and mass < 1e6 and (not tb or sound(tb)) then
		if tb then guard.back = b.CFrame:ToObjectSpace(tb.CFrame) end
		local joint = guard.joint
		if joint and os.clock() > guard.jointAt then guard.joint = nil; joint.Enabled = sled ~= nil and sled:GetAttribute("TrailerHitched") == true end
		return true
	end
	if drive then drive.Force = Vector3.zero end
	if turn then turn.Torque = Vector3.zero end
	local grip = sled and sled:FindFirstChild("TrailerGrip", true)
	if grip and grip:IsA("VectorForce") then grip.Force = Vector3.zero end
	if whole and not (mass > 0 and mass < 1e6) then
		local who = ""
		for _, p in b:GetConnectedParts(true) do if (p :: BasePart).Anchored then who = p:GetFullName() break end end
		fault("mass " .. tostring(mass) .. " anchored=" .. who)
		return false
	end
	fault(("body v=%s pos=%s mass=%s trailer=%s"):format(tostring(b.AssemblyLinearVelocity), tostring(b.Position), tostring(mass), if tb then tostring(tb.Position) else "-"))
	if guard.cf then
		b.CFrame = guard.cf + Vector3.yAxis * 0.5 -- не PivotTo: он считает от нынешнего, испорченного места
		b.AssemblyLinearVelocity = Vector3.zero; b.AssemblyAngularVelocity = Vector3.zero
		if tb and not tb.Anchored then
			-- сцепка помнит испорченную силу и в следующем же кадре сломала бы сани снова: отпускаем её на миг
			local joint = b:FindFirstChild("TrailerJoint")
			if joint and joint:IsA("Constraint") then joint.Enabled = false; guard.joint = joint; guard.jointAt = os.clock() + 0.2 end
			tb.CFrame = b.CFrame * (guard.back or CFrame.new(0, 0, 14))
			tb.AssemblyLinearVelocity = Vector3.zero; tb.AssemblyAngularVelocity = Vector3.zero
		end
	end
	return false
end

-- перевернулись: сани сами встают на полозья
local righting = Upright.new()
RunService.Heartbeat:Connect(function(dt)
	local m, b = sled, base
	if isDriver and m and b and not b.Anchored and not healSled(b) then return end
	if isDriver and m and b then Upright.step(righting, m, b, dt) else Upright.clear(righting) end
end)

-- мотор: тянет, пока держат кнопку (Shift / L1 / экранная). Действие-образец ResetSled осталось от кнопки сброса, само оно выключено
local sample = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("SledContext"):WaitForChild("ResetSled") :: InputAction
sample:WaitForChild("TouchBinding"); sample:WaitForChild("GamepadBinding"); sample:WaitForChild("KeyboardBinding")
local boostAction = sample:Clone() :: InputAction
sample.Enabled = false
boostAction.Name = "EngineBoost"
;(boostAction:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.LeftShift
;(boostAction:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.ButtonL1
;(boostAction:FindFirstChild("TouchBinding") :: InputBinding).UIButton = boostBtn
boostAction.Parent = sample.Parent
local boostHeld, boostSent = false, false
boostAction.Pressed:Connect(function() boostHeld = true end)
boostAction.Released:Connect(function() boostHeld = false end)
local engineInput = Remotes:WaitForChild("EngineInput") :: RemoteEvent
local function hasEngine(m: Model?): boolean return m ~= nil and Config.Motors[m:GetAttribute("Engine") or ""] ~= nil end
local function engineOf(m: Model?): string? return if m then m:GetAttribute("Engine") :: string? else nil end
-- ракеты: Shift — один рывок, заряд тратит сервер (EngineInput "rocket"), тянем, пока не прошло RocketUntil
boostAction.Pressed:Connect(function()
	if iced() then return end
	if isDriver and engineOf(sled) == "Rockets" and (((sled :: Model):GetAttribute("RocketCharges") :: number?) or 0) > 0 then
		(Remotes:WaitForChild("EngineInput") :: RemoteEvent):FireServer("rocket")
	elseif isDriver and engineOf(sled) == "SodaGeyser" and base and not base.Anchored and grounded then
		-- содовый гейзер: всё накопленное давление уходит в прыжок вверх и вперёд
		local G = Config.CandyParts.Geyser
		local p = ((sled :: Model):GetAttribute("SodaPressure") :: number?) or 0
		if p < G.Min or os.clock() - ride.sodaAt < G.Cooldown then return end
		ride.sodaAt = os.clock(); ride.softUntil = os.clock() + 3
		local k = p / 100
		local look = (base.CFrame.LookVector * Vector3.new(1, 0, 1))
		look = if look.Magnitude > 0.05 then look.Unit else Vector3.zero
		base:ApplyImpulse((Vector3.yAxis * (G.Up[1] + (G.Up[2] - G.Up[1]) * k) + look * (G.Forward[1] + (G.Forward[2] - G.Forward[1]) * k)) * base.AssemblyMass)
		;(Remotes:WaitForChild("CandySled") :: RemoteEvent):FireServer("soda")
	end
end)
local function boosting(): boolean
	return boostHeld and isDriver and not iced() and hasEngine(sled) and (((sled :: Model):GetAttribute("Fuel") :: number?) or 0) > 0
end

-- винт крутится у всех, пока мотор работает, и плавно останавливается
local bladeSpeed, bladeAngle = 0, 0
RunService.PreRender:Connect(function(dt)
	local s = workspace:FindFirstChild("Sled")
	local on = s ~= nil and s:GetAttribute("EngineOn") == true
	bladeSpeed += ((if on then 30 else 0) - bladeSpeed) * math.clamp(dt * 2.5, 0, 1)
	if bladeSpeed < 0.1 or not s then return end
	local part = s:FindFirstChild("Part_Engine")
	local weld = part and part:FindFirstChild("Blade", true)
	if weld and weld:IsA("Weld") then
		bladeAngle = (bladeAngle + bladeSpeed * dt) % (2 * math.pi)
		weld.C0 = CFrame.new(weld.C0.Position) * CFrame.Angles(0, 0, bladeAngle)
	end
end)

local HINTS = {
	[Enum.PreferredInput.KeyboardAndMouse] = "W push · A/D steer · S brake · Ctrl hop · Space bail out",
	[Enum.PreferredInput.Gamepad] = "Stick: steer & brake · R1 hop · A bail out",
	[Enum.PreferredInput.Touch] = "Stick: steer · pull back: brake",
}
local function driverHint(): string
	local text = HINTS[UserInputService.PreferredInput] or HINTS[Enum.PreferredInput.KeyboardAndMouse]
	if hasEngine(sled) and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		text ..= if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then " · L1 boost" else " · Shift boost"
	elseif engineOf(sled) == "Rockets" and UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		local n = (((sled :: Model):GetAttribute("RocketCharges") :: number?) or 0)
		text ..= ("%s rocket ×%d"):format(if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then " · L1" else " · Shift", n)
	end
	return text
end

-- подсказка «деталь можно снять»: пешему у стоящих саней с пустыми руками, всего 20 секунд за игру
local offHintLeft, offHintAt = 20, 0
local function takeOffHint(hs: Model): boolean
	local base, char = hs.PrimaryPart, player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local state = ReplicatedStorage.RunInfo:GetAttribute("State")
	if offHintLeft <= 0 or player:GetAttribute("InLobby") or (state ~= "Riding" and state ~= "Camp") or not base or not char or not root then return false end
	if (root.Position - base.Position).Magnitude > 13 or base.AssemblyLinearVelocity.Magnitude > 4 then return false end
	for _, m in char:GetChildren() do if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) then return false end end
	local now = os.clock()
	if now - offHintAt < 1 then offHintLeft -= now - offHintAt end
	offHintAt = now
	return true
end

---------------------------------------------------------------- crash fx
local function snowBurst(pos: Vector3, impact: number)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.one; p.Position = pos; p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255)); e.LightEmission = 0.2
	e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 3.5)})
	e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1)})
	e.Speed = NumberRange.new(15, 40); e.SpreadAngle = Vector2.new(180, 180); e.Lifetime = NumberRange.new(0.6, 1.2)
	e.Acceleration = Vector3.new(0, -30, 0); e.Drag = 3; e.Rate = 0; e.Parent = p
	e:Emit(math.clamp(math.floor(impact * 1.2), 30, 120))
	game:GetService("Debris"):AddItem(p, 2)
end

Remotes.CrashHappened.OnClientEvent:Connect(function(pos: Vector3, impact: number)
	snowBurst(pos, impact)
	local dist = (camera.CFrame.Position - pos).Magnitude
	if dist < 120 then
		shakeUntil = time() + Config.Camera.ShakeTime
		shakePower = Config.Camera.ShakeMax * math.clamp(impact / 70, 0.4, 1.4) * (1 - dist / 120)
	end
end)

Remotes.FlightResult.OnClientEvent:Connect(function(studs: number)
	if studs >= 8 then showPopup(string.format("+%d studs flight!", studs)) end
end)

RunService.RenderStepped:Connect(function()
	if localPassenger() then sendRideInput() end
	if time() < shakeUntil and player:GetAttribute("SceneCam") ~= "cut" then
		local k = (shakeUntil - time()) / Config.Camera.ShakeTime
		local a = shakePower * k
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * a * 4), math.rad((math.random() - 0.5) * a * 4), 0)
			+ Vector3.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	end
end)

---------------------------------------------------------------- simulation
local deckCarry = 0 -- боковая скорость моста под санями в прошлом кадре
RunService.PreSimulation:Connect(function(dt)
	-- HUD
	-- после сброса забега старые сани удалены: берём новые из workspace
	if lastSled and not lastSled.Parent then
		local cur = workspace:FindFirstChild("Sled")
		lastSled = if cur and cur:IsA("Model") then cur else nil
	end
	local hs = sled or lastSled
	if hs and hs.Parent then
		local ice = hs:GetAttribute("Ice") :: number? or 0
		hpPill.Visible = ice > 0.5
		-- стопка слева внизу: тепло, над ним жара (RunHud), потом наледь и детали
		local at = if Ui.heatShown() then 2 else 1
		hpPill.Position = Ui.vitalAt(at)
		partsRow.Position = Ui.vitalAt(if ice > 0.5 then at + 1 else at)
		showParts(partIcons(hs))
		hpFill.Size = UDim2.fromScale(math.clamp(ice / 100, 0, 1), 1)
		hpFill.BackgroundColor3 = if ice >= 80 then Color3.fromRGB(229, 57, 53) else Color3.fromRGB(120, 200, 255)
	else
		hpPill.Visible = false
		showParts("")
	end
	local char = player.Character
	if Ui.isMenuOpen() or player:GetAttribute("SceneCam") == "watch" then
		hint.Text = ""
	elseif char and char:GetAttribute("Ragdolled") then
		hint.Text = ""
	elseif char and char:GetAttribute("Frozen") then
		hint.Text = "You are frozen! Wait for a friend to warm you up" .. (if #Players:GetPlayers() > 1 then ". Leaving costs a life" else "")
	elseif hs and (hs:GetAttribute("RunnersOn") :: number? or 2) < 2 and ReplicatedStorage.RunInfo:GetAttribute("State") == "Riding" then
		hint.Text = if hs:GetAttribute("RunnersOn") == 0 then "No runners: the sled only slides downhill. Find some, bring them here and hold LMB"
			else "One runner: the sled pulls to the side. Bring the other one here and hold LMB"
	elseif hs and (hs:GetAttribute("Ice") :: number? or 0) >= 100 then
		hint.Text = "Runners are frozen! Get off, take the shovel and knock the ice off (click near the sled)"
	elseif isDriver then
		hint.Text = driverHint()
	elseif hs and takeOffHint(hs) then
		hint.Text = "Aim at a part of the sled: hold E to take it off"
	elseif not sled and hs and ReplicatedStorage.RunInfo:GetAttribute("State") == "Riding" then
		hint.Text = "Run back and sit in the sled"
	else
		hint.Text = ""
	end

	uiScale.Scale = hudScale()
	hopBtn.Visible = isDriver and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	boostBtn.Visible = hopBtn.Visible and (hasEngine(sled) or engineOf(sled) == "SodaGeyser")
	local fuel = sled and sled:GetAttribute("Fuel") :: number?
	local soda = if engineOf(sled) == "SodaGeyser" then ((sled :: Model):GetAttribute("SodaPressure") :: number?) or 0 else nil
	local runner = if engineOf(sled) == "RunWheel" then ((sled :: Model):GetAttribute("RunEnergy") :: number?) or 100 else nil
	fuelPill.Visible = fuel ~= nil or soda ~= nil or runner ~= nil
	if soda then
		Ui.setText(fuelLabel, ("💥 %d%%"):format(soda))
		fuelLabel.TextColor3 = if soda >= Config.CandyParts.Geyser.Min then Color3.fromRGB(255, 170, 215) else Color3.new(1, 1, 1)
	elseif runner then
		Ui.setText(fuelLabel, ("🤸 %d%%"):format(runner))
		fuelLabel.TextColor3 = if runner < Config.CandyParts.RunWheel.Tired then Color3.fromRGB(255, 120, 90) else Color3.new(1, 1, 1)
	end
	if fuel then
		Ui.setText(fuelLabel, ("⛽ %d%%"):format(math.ceil(fuel / Config.Engine.Tank * 100)))
		fuelLabel.TextColor3 = if fuel < 20 then Color3.fromRGB(255, 120, 90) else Color3.new(1, 1, 1)
	end
	local boost = boosting()
	if boost ~= boostSent then boostSent = boost; engineInput:FireServer(boost) end
	local b, hum = base, humanoid
	speedPill.Visible = b ~= nil
	if not b or not hum then
		-- прицеливание из оружия сужает обзор (PropClient)
		camera.FieldOfView = (player:GetAttribute("AimFov") :: number?) or Config.Camera.BaseFov
		ride.kick, ride.acc, ride.was = 0, 0, -1
		return
	end
	local v = b.AssemblyLinearVelocity
	local speed = v.Magnitude
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, speed < S.ExitSpeed and not iced())
	speedLabel.Text = string.format("%d", if speed < 1e4 then math.floor(speed + 0.5) else 0)
	local fovT = math.clamp(speed / Config.Camera.FovSpeed, 0, 1) ^ 1.15
	-- на разгоне обзор распахивается сильнее и мягко возвращается
	local now = os.clock()
	local step = math.clamp(now - ride.fovAt, 1 / 240, 0.1)
	local flat = (v * Vector3.new(1, 0, 1)).Magnitude
	if ride.was < 0 then ride.was = flat end
	ride.acc += ((flat - ride.was) / step - ride.acc) * math.min(1, step * 6) -- сглажено: от тряски обзор не растёт
	local gain = math.clamp((ride.acc - 8) / 26, 0, 1) * 7 * (if GuiService.ReducedMotionEnabled then 0 else 1)
	ride.kick += (gain - ride.kick) * math.min(1, step * (if gain > ride.kick then 4 else 1.4))
	ride.was, ride.fovAt = flat, now
	camera.FieldOfView = (player:GetAttribute("AimFov") :: number?) or (Config.Camera.BaseFov + (Config.Camera.MaxFov - Config.Camera.BaseFov) * fovT + ride.kick)

	local st, dr, tq = seat, drive, turn
	if not (isDriver and st and dr and tq) then return end
	if iced() then st.ThrottleFloat = 0; st.SteerFloat = 0; boostHeld = false end -- замёрз за рулём: сани катятся сами
	-- старт без отсчёта: на стоянке «вперёд» отправляет сани в путь
	if b.Anchored and (st.ThrottleFloat > 0 or actionDown(throttleUpAction)) and os.clock() - goSent > 0.5 and ReplicatedStorage.RunInfo:GetAttribute("State") == "Waiting" then
		goSent = os.clock()
		local r = Remotes:FindFirstChild("StartRun") :: RemoteEvent?
		if r then r:FireServer() end
	end
	if b.Anchored then dr.Force = Vector3.zero; tq.Torque = Vector3.zero; return end
	if not healSled(b) then return end
	-- с намертво обледеневшими полозьями сани не едут: только трение. Без полозьев льду не на чем намерзать
	local runners = (sled and sled:GetAttribute("RunnersOn") :: number?) or 2
	local RN = (R.Runners :: {[number]: any})[runners]
	local I = Config.Events.Ice
	local ice = (sled and sled:GetAttribute("Ice") :: number?) or 0
	if ice >= 100 and runners > 0 then
		local vel = b.AssemblyLinearVelocity
		dr.Force = -vel * b.AssemblyMass * 3; tq.Torque = Vector3.zero
		return
	end

	-- отвал: завал впереди больше не преграда (ломает его сервер)
	local pile = sled and Plow.target(sled)
	if pile then
		pile:SetAttribute("Plowed", true)
		for _, d in pile:GetDescendants() do
			if d:IsA("BasePart") then d.CanCollide = false end
		end
	end

	local cf = b.CFrame
	local look, right, up = cf.LookVector, cf.RightVector, cf.UpVector
	local m = b.AssemblyMass
	-- колёса-пончики: невысокий камень или бревно сани переезжают подскоком, а не врезаются
	if sled and sled:GetAttribute("RollOver") == true then
		local rise = CandySled.roll(sled)
		if rise and grounded and os.clock() - ride.rolledAt > 0.6 then
			ride.rolledAt = os.clock(); ride.softUntil = os.clock() + 2
			b:ApplyImpulse(Vector3.yAxis * m * math.sqrt(2 * workspace.Gravity * rise))
		end
	end
	-- после прыжка на колёсах или гейзере сани садятся мягко: приземление не считается аварией
	if os.clock() < ride.softUntil and v.Y < -26 then b:ApplyImpulse(Vector3.yAxis * m * (-26 - v.Y)) end
	local trailerHitched = sled ~= nil and sled:GetAttribute("TrailerHitched") == true
	local passengers, coopLean, balance, _ = onboardPassengers()
	-- Отладка физики из Studio: server ставит workspace:SetAttribute("DebugRide*", число)
	local dbgPass = tonumber(workspace:GetAttribute("DebugRidePassengers"))
	if dbgPass then
		passengers = math.clamp(math.floor(dbgPass), 0, 4)
		coopLean = math.clamp(tonumber(workspace:GetAttribute("DebugRideLean")) or 0, -1, 1)
		balance = math.clamp(tonumber(workspace:GetAttribute("DebugRideBalance")) or 1, -1, 1)
	end
	-- груз на санях (CargoKg, считает PushService) тоже тянет назад
	local cargoKg = (if sled then (sled:GetAttribute("CargoKg") :: number?) else nil) or 0
	cargoKg *= (sled and sled:GetAttribute("LoadMul") :: number?) or 1 -- роль саней «Freighter»
	local heavy = math.min(passengers, 4) -- ввосьмером сани не тяжелее, чем с четырьмя пассажирами
	local loadMul = 1 / (1 + R.PassengerLoad * heavy + (if trailerHitched then R.TrailerAccelLoad else 0) + R.CargoLoad * cargoKg)
	local brakeMul = 1 / (1 + R.PassengerBrakeLoad * heavy)
	local gripLoadMul = 1 + R.PassengerGripBonus * heavy + R.RearGripBonus * math.max(balance, 0) + R.FrontGripBonus * math.max(-balance, 0)
	local turnLoadMul = 1 / (1 + R.PassengerTurnPenalty * heavy + R.RearTurnPenalty * math.max(balance, 0))

	-- 4 точки контакта: покрытие и нормаль под каждым полозом
	local normalSum, hits, iceHits, deepHits, driftHits, tarHits, plankHits = Vector3.zero, 0, 0, 0, 0, 0, 0
	local flowSum, tiltHits = Vector3.zero, 0 -- снежная река и косая дорога (RoadGen)
	local heights: {[number]: number} = {}
	local samples = {
		Vector3.new(-R.SampleX, 0, R.SampleFront), Vector3.new(R.SampleX, 0, R.SampleFront),
		Vector3.new(-R.SampleX, 0, R.SampleBack), Vector3.new(R.SampleX, 0, R.SampleBack),
	}
	for i, s in samples do
		local origin = cf:PointToWorldSpace(s) + up * R.SampleLift
		local h = workspace:Raycast(origin, -up * R.SampleReach, rayParams)
		if h then
			hits += 1
			if h.Normal.Magnitude > 0.5 then normalSum += h.Normal end
			heights[i] = h.Position.Y
			if h.Instance:GetAttribute("Surface") == "Ice" then iceHits += 1 end
			local sf = h.Instance:GetAttribute("Surface")
			if sf == "Drift" then driftHits += 1 elseif sf == "Tar" then tarHits += 1 elseif sf == "Planks" then plankHits += 1 elseif sf == "Tilt" then tiltHits += 1 end
			flowSum += (h.Instance:GetAttribute("Flow") :: Vector3?) or Vector3.zero
			if h.Instance:IsA("Terrain") or h.Instance.Name == "Shoulder" then deepHits += 1 end
		end
	end
	local centerHit = workspace:Raycast(cf.Position, -up * S.GroundRay, rayParams)
	grounded = hits >= R.GroundMinHits or centerHit ~= nil
	-- у суммы нулевой длины нет направления (.Unit даёт NaN)
	local groundNormal = if normalSum.Magnitude > 0.1 then normalSum.Unit elseif centerHit then centerHit.Normal else up
	if not (groundNormal.Magnitude > 0.5) then groundNormal = up end
	if hits > 0 and up.Y > 0.5 and speed < 300 then guard.cf = cf end
	-- заклинило: сани почти стоят, но задрали нос на камень (часто их сзади подпирает прицеп). Лучи до земли не
	-- достают, и без этого W и S не работали бы. Толчок включаем, назад тянем сильнее и опускаем нос (ниже)
	if speed > 3 then wedgedAt = nil elseif not wedgedAt then wedgedAt = os.clock() end
	local wedged = wedgedAt ~= nil and os.clock() - wedgedAt > 0.6 and (not grounded or math.abs(look.Y) > 0.4)
	if wedged then grounded = true end
	-- S на заклиненных санях: раз в секунду рывок назад и вверх вместе с прицепом, пока не соскочат
	if wedged and math.abs(look.Y) > 0.4 and os.clock() - freedAt > 1 and (st.ThrottleFloat < -0.1 or actionDown(throttleDownAction) or (tonumber(workspace:GetAttribute("DebugRideThrottle")) or 0) < 0) then
		freedAt = os.clock()
		local back = Vector3.new(-look.X, 0, -look.Z)
		back = if back.Magnitude > 0.05 then back.Unit else -right:Cross(Vector3.yAxis)
		b:ApplyImpulse((back * 22 + Vector3.yAxis * 16) * m)
		local tbody = if trailerHitched and sled then sled:FindFirstChild("TrailerBody", true) else nil
		if tbody and tbody:IsA("BasePart") then tbody:ApplyImpulse((back * 26 + Vector3.yAxis * 6) * tbody.AssemblyMass) end
	end
	local iceRatio = if hits > 0 then iceHits / hits else 0
	local deepRatio = if hits > 0 then deepHits / hits else 0
	local onIce = iceRatio >= 0.5 or (hits == 0 and centerHit ~= nil and centerHit.Instance:GetAttribute("Surface") == "Ice")
	local offRoad = deepRatio >= 0.5 or (hits == 0 and centerHit ~= nil and (centerHit.Instance:IsA("Terrain") or centerHit.Instance.Name == "Shoulder"))
	local maxH, minH = -math.huge, math.huge
	for _, y in heights do
		maxH = math.max(maxH, y); minH = math.min(minH, y)
	end
	local heightSpread = if hits >= 2 then maxH - minH else 0

	-- склон: гравитация уже есть в физике Roblox; используем нормаль для трения, руля и уклона
	local slopeG = Vector3.zero
	if hits > 0 then
		local g = Vector3.new(0, -workspace.Gravity, 0)
		slopeG = g - groundNormal * g:Dot(groundNormal)
	end
	local slopeMag = slopeG.Magnitude
	local downLook = if slopeMag > 0.05 then look:Dot(slopeG) / slopeMag else 0 -- + вниз вперёд
	local sideSlope = right:Dot(slopeG) -- + вниз вправо

	local speedMul = (sled and sled:GetAttribute("SpeedMul") :: number?) or 1
	-- наледь: от SlowFrom до 100 предельная скорость падает до MinSpeedMul
	local iceMul = if ice > I.SlowFrom then 1 - (1 - I.MinSpeedMul) * (ice - I.SlowFrom) / (100 - I.SlowFrom) else 1
	speedMul *= iceMul
	speedMul *= (sled and sled:GetAttribute("DeerHelp") :: number?) or 1 -- накормленный олень тянет вместе с нами (DeerService)
	local inDrift = hits > 0 and (driftHits + tarHits) / hits >= 0.5
	local pushMax = S.PushMaxSpeed * iceMul * (if RN then RN.MaxSpeed else 1)
	local steerMul = ((sled and sled:GetAttribute("SteerMul") :: number?) or 1) * (if RN then RN.Steer else 1)
	if RN then loadMul *= RN.Push end

	local kThrottle = (if actionDown(throttleUpAction) then 1 else 0) - (if actionDown(throttleDownAction) then 1 else 0)
	local kSteer = (if actionDown(leanRAction) then 1 else 0) - (if actionDown(leanLAction) then 1 else 0)
	local throttle = if math.abs(st.ThrottleFloat) > 0.02 then st.ThrottleFloat else kThrottle
	local steer = if math.abs(st.SteerFloat) > 0.02 then st.SteerFloat else kSteer
	local dbgThrottle = tonumber(workspace:GetAttribute("DebugRideThrottle"))
	local dbgSteer = tonumber(workspace:GetAttribute("DebugRideSteer"))
	if dbgThrottle then throttle = math.clamp(dbgThrottle, -1, 1) end
	-- надышался спор (HazardService): руль наоборот
	if ((player:GetAttribute("DizzyUntil") :: number?) or 0) > workspace:GetServerTimeNow() then steer = -steer end
	if dbgSteer then steer = math.clamp(dbgSteer, -1, 1) end
	local fwd = v:Dot(look)
	-- верёвочный мост качается вбок и везёт сани с собой: боковую скорость меряем от моста, поэтому полозья по доскам не скользят
	local carry = if plankHits >= 2 then right:Dot((b:GetAttribute("DeckCarry") :: Vector3?) or Vector3.zero) else 0
	-- снежная река тоже везёт: боковую скорость меряем от потока
	local flow = if hits > 0 then flowSum / hits else Vector3.zero
	local flowing = flow.Magnitude > 0.5
	if flowing then carry = right:Dot(flow) end
	local lateral = v:Dot(right) - carry
	local speedAbs = math.abs(fwd)

	-- предельная скорость ~ 1/sqrt(drag), поэтому делим на квадрат множителя
	local force = -v * speed * m * S.Drag * R.DragMul / (speedMul * speedMul) * (if RN then RN.Drag else 1)
	local engine = engineOf(sled)
	local motor = Config.Motors[engine or ""]
	if boost and motor then
		force += look * m * motor.Thrust * (1 - math.clamp((fwd - motor.FadeFrom) / (motor.FadeTo - motor.FadeFrom), 0, 1)) * (if motor.Climb then math.max(loadMul, 0.95) else loadMul)
	end
	if engine == "Rockets" and workspace:GetServerTimeNow() < (((sled :: Model):GetAttribute("RocketUntil") :: number?) or 0) then
		-- заряд горит ровно, к пределу скорости тяга сходит на нет
		local RK = Config.Rockets
		force += look * m * RK.Accel * math.clamp((RK.MaxSpeed - fwd) / 15, 0, 1) * loadMul
	elseif engine == "RunWheel" and grounded and throttle >= 0 then
		-- беличье колесо: силу бегуна (RunPower 0–1) считает сервер
		local RW = Config.CandyParts.RunWheel
		local power = ((sled :: Model):GetAttribute("RunPower") :: number?) or 0
		force += look * m * RW.Thrust * power * math.clamp((RW.MaxSpeed - fwd) / 12, 0, 1) * math.max(loadMul, 0.7)
	elseif engine == "Sail" and throttle > 0 then
		local SL = Config.Sail
		local ev = ReplicatedStorage.RunInfo:GetAttribute("Event")
		local storm = ev == "Blizzard" or ev == "Gale"
		force += look * m * SL.Thrust * (if storm then SL.StormMul else 1) * math.clamp(((if storm then SL.StormSpeed else SL.MaxSpeed) - fwd) / 15, 0, 1) * throttle * loadMul
	elseif (engine == "Reindeer" or engine == "Huskies") and grounded and throttle > 0 then
		local RD = (Config :: any)[engine]
		local info = ReplicatedStorage.RunInfo
		local weak = info:GetAttribute("Night") == true or info:GetAttribute("Event") == "Blizzard"
		local mul = if weak then RD.NightMul else 1
		if fwd < RD.MaxSpeed * mul then force += look * m * RD.Thrust * mul * throttle * loadMul end
	end

	-- боковой ветер (событие Gale)
	local wind = ReplicatedStorage.RunInfo:GetAttribute("Wind") :: Vector3?
	-- смерч тянет и стоящие сани, а сцепление полозьев тем слабее, чем он ближе: иначе снос был бы не виден
	local twist = 0
	if wind and ReplicatedStorage.RunInfo:GetAttribute("Event") == "Tornado" then
		local TW = Config.Events.Tornado
		twist = wind.Magnitude / TW.Pull
		if speed > 3 or wind.Magnitude > S.SnowResistance then force += wind * m end
	elseif wind and speed > 3 then force += wind * m * loadMul end

	-- целина: глубокий снег тормозит, в гору сани толкают; метель вдали от дороги не даёт разогнаться
	local O = Config.OffRoad
	local storm = (player:GetAttribute("Storm") :: number?) or 0
	if storm > 0 then force -= v * m * O.WindDrag * storm end
	local skis = sled ~= nil and sled:GetAttribute("DeepSnowProof") == true
	if offRoad then
		if speed > 1 then
			force -= (v * O.SnowDrag + v.Unit * O.SnowResist) * m * (if skis then 0.5 else 1) * R.DeepSnowDragMul
		end
	end
	-- снежный завал в проходе
	if inDrift then
		local DR = if tarHits > driftHits then R.Tar else R.Drift
		local tracks = sled ~= nil and sled:GetAttribute("DriftProof") == true
		loadMul *= if tracks then DR.TracksPush elseif skis then DR.SkisPush else DR.Push
		if speed > 0.5 then force -= (v * DR.Drag + v.Unit * DR.Resist) * m * (if tracks then DR.Tracks elseif skis then DR.Skis else 1) end
	end
	-- вдоль саней поток разгоняет только до своей скорости, и толчок мотора или ногой его пересиливает
	if flowing then
		local f = look:Dot(flow)
		force += look * m * math.clamp((if f > 0 then math.max(f - fwd, 0) else math.min(f - fwd, 0)) * 2, -10, 10)
	end
	if plankHits >= 2 then
		force += right * m * math.clamp((carry - deckCarry) / math.max(dt, 1 / 240), -30, 30)
		deckCarry = carry
	else
		deckCarry = 0
	end
	-- в гору сани толкают и на дороге: без этого на спуске задним ходом не отъехать от камня
	if offRoad or grounded then
		if (throttle > 0 and fwd < S.PushMaxSpeed) or (throttle < 0 and fwd > -S.ReverseMaxSpeed and fwd <= 2) then
			local rise = look.Y * math.sign(throttle)
			if rise > 0 then
				-- прицеп тоже тянет вниз: его вес держим вместе с весом саней
				local tbody = if trailerHitched and sled then sled:FindFirstChild("TrailerBody", true) else nil
				local hold = m + (if tbody and tbody:IsA("BasePart") then tbody.AssemblyMass else 0)
				force += look * throttle * hold * workspace.Gravity * math.min(rise, O.Climb * (if skis then 1.5 else 1))
			end
		end
	end

	if grounded then
		-- Толчок: импульс на нажатие W, ритмичные повторные толчки усиливаются; удержание слабее
		local pushing = throttle > 0.15
		local justPush = pushing and not ride.pushHeld
		ride.pushHeld = pushing
		if pushing and justPush then
			local now = os.clock()
			if now - ride.lastKick >= R.PushKickCooldown then
				local cadence = now - ride.lastKick
				if cadence >= R.PushCadenceMin and cadence <= R.PushCadenceMax then
					ride.rhythm = math.min(ride.rhythm + 1, R.PushRhythmMax)
				else
					ride.rhythm = 0
				end
				ride.lastKick = now
				local speedFrac = math.clamp(fwd / math.max(pushMax, 1), 0, 1)
				local kickFade = math.clamp(1 - speedFrac, 0, 1) ^ math.max(R.PushKickFade, 0.05)
				if kickFade > 0 then
					b:ApplyImpulse(look * m * R.PushKickVel * (1 + ride.rhythm * R.PushRhythmBonus) * kickFade * math.min(1, loadMul))
				end
			end
		end
		-- Статическое трение: стоим на пологом склоне, пока не толкнули; ниже порога не ползём
		if not pushing and math.abs(throttle) < 0.1 and speed < R.StickSpeed and hits > 0 and not flowing then
			local slopeFrac = slopeMag / math.max(workspace.Gravity, 0.01)
			if slopeFrac < R.StaticSlope then force -= slopeG * m end
			force -= v * m * R.StickDamp * math.clamp(1 - twist * 6, 0, 1)
		end
		-- Сцепление и срыв: обычное — Carve, превысили боковой порог — Slide
		local spikes = sled ~= nil and sled:GetAttribute("IceGrip") == true
		local grip = if onIce and not spikes then S.Grip * S.IceGrip else S.Grip
		local roleGrip = (sled and sled:GetAttribute("GripMul") :: number?) or 1 -- роль саней «Trailblazer»
		grip *= R.GripMul * gripLoadMul * (if RN then RN.Grip else 1) * roleGrip
		if onIce then grip *= R.IceGripMul * (if sled and sled:GetAttribute("RollOver") == true then Config.CandyParts.Wheels.IceGrip else 1) end
		if offRoad then grip *= R.DeepSnowGripMul end
		local wear = (sled and sled:GetAttribute("Wear_Runners") :: number?) or 100
		if wear < 30 then grip *= 1 - R.WornGripLoss * ((30 - wear) / 30) end
		local slipStart = R.SlipStart * (if onIce then R.IceSlipMul else 1) * (if offRoad then R.DeepSlipMul else 1) * roleGrip
		if not ride.sliding and math.abs(lateral) > slipStart and speed > 2 then
			ride.sliding = true
		elseif ride.sliding and (math.abs(lateral) < R.SlipRecover or speed < 2) then
			ride.sliding = false
			if fwd > 4 then b:ApplyImpulse(look * m * math.max(0, fwd) * R.DriftExitBoost) end
		end
		local slidingNow = ride.sliding
		if slidingNow then
			grip *= R.SlideGripMul
			if math.abs(steer) > 0.15 and lateral * steer > 0 then grip *= R.CounterSteerGrip end
		elseif math.abs(steer) > 0.15 and math.abs(lateral) < slipStart * 0.75 then
			grip *= R.CarveGripBonus
		end
		if twist > 0 then grip /= 1 + twist * Config.Events.Tornado.Slip end
		force -= right * lateral * m * grip
		force += right * sideSlope * m * R.SideSlopeSlide
		local resist = if onIce then S.SnowResistance * S.IceResistance else S.SnowResistance
		resist *= R.SnowResistMul * (if onIce then R.IceResistMul else 1)
		if offRoad then resist *= R.DeepSnowResistMul end
		if downLook > 0 then
			resist *= 1 - R.DownhillResistReduce * downLook
		else
			resist *= 1 + R.UphillResistAdd * -downLook
		end
		if not slidingNow and math.abs(steer) > 0.15 then resist *= 1 - R.CarveResistReduce end
		if RN then resist += RN.Resist end
		if speed > 1 then force -= v.Unit * m * resist end

		-- Бугры: перепад высот между точками подбрасывает сани
		local nowt = os.clock()
		if heightSpread > R.BumpHeight and hits >= 2 and nowt - ride.lastBump > R.BumpCooldown and speed > 6 then
			ride.lastBump = nowt
			b:ApplyImpulse(up * m * R.BumpKick)
			b:ApplyAngularImpulse(look * m * R.LandingWobble * (if lateral >= 0 then 1 else -1))
		end

		-- Привод/тормоз/задний ход
		if throttle > 0 and fwd < pushMax then
			force += look * m * S.PushAccel * R.PushHoldMul * throttle * loadMul
		elseif throttle < 0 then
			if fwd > 2 then
				force -= look * m * S.BrakeDecel * steerMul * -throttle * brakeMul
			elseif fwd > -S.ReverseMaxSpeed then
				force -= look * m * S.ReverseAccel * -throttle * loadMul * (if wedged then 2.5 else 1)
			end
		end
	end

	-- Приземление: гасим часть скорости и даём крен, если упали с высоты
	if not ride.wasGrounded and grounded then
		local impact = math.max(0, -(ride.lastUpVel or 0))
		if impact > R.LandingSpeed then
			b:ApplyImpulse(-look * m * math.min(20, math.max(0, fwd) * math.min(0.4, R.LandingSlow * (impact - R.LandingSpeed)))) -- не больше 20: потерю от 32 сервер считает аварией
			b:ApplyAngularImpulse(look * m * R.LandingWobble * (if lateral >= 0 then 1 else -1) * math.min(3, impact / R.LandingSpeed))
		end
	end
	ride.wasGrounded = grounded
	ride.lastUpVel = v:Dot(up)
	if not (force.Magnitude < math.huge) then
		fault(("force n=%s hits=%d v=%s speedMul=%s m=%s ice=%s"):format(tostring(groundNormal), hits, tostring(v), tostring(speedMul), tostring(m), tostring(ice)))
	end
	dr.Force = tame(force, m * 3000)

	local ang = b.AssemblyAngularVelocity
	local speedFactor = math.clamp(speedAbs / math.max(R.SteerFullSpeed, 1), 0, 1) * (1 - R.SteerHighFalloff * math.clamp(speedAbs / 100, 0, 1))
	speedFactor = math.max(speedFactor, R.SteerMinFactor) + R.LowSpeedSteerAssist * (1 - math.clamp(speedAbs / math.max(R.SteerFullSpeed, 1), 0, 1))
	local coopSteer = if passengers > 0 then coopLean * R.CoopLeanSteer else 0
	-- без одного полоза сани тянет в его сторону
	local gap = (sled and sled:GetAttribute("RunnerGap") :: number?) or 0
	local pull = if RN and grounded then gap * RN.Pull * math.clamp(speedAbs / 12, 0, 1) else 0
	local steering = math.clamp(steer + coopSteer + pull, -1.35, 1.35)
	local slideSteer = if ride.sliding then R.SlideSteerMul else 1
	local targetYaw = -steering * S.SteerRate * steerMul * speedFactor * R.SteerGain * slideSteer * (if fwd >= -1 then 1 else -1)
	local yawGain = (if grounded then 1 else S.AirSteer) * R.AirSteerMul
	local torque = up * (targetYaw - ang:Dot(up)) * m * 33 * S.SteerResponse * yawGain * turnLoadMul
	-- на качающемся мосту сани держатся вровень с досками, а не с горизонтом
	local level = if plankHits >= 2 or tiltHits >= 2 then right:Dot(groundNormal) else right.Y
	torque += look * ((level + gap * R.RunnerTilt) * S.AntiRoll - ang:Dot(look) * S.AntiRollDamping) * m * 6
	if wedged and math.abs(throttle) > 0.1 then torque -= right * look.Y * m * 900 end
	if passengers > 0 then
		torque += look * (coopLean * R.CoopLeanRoll) * m * 6
	end
	if not (torque.Magnitude < math.huge) then fault(("torque ang=%s steer=%s speedAbs=%s"):format(tostring(ang), tostring(steering), tostring(speedAbs))) end
	tq.Torque = tame(torque, m * 20000)

	if R.Debug or workspace:GetAttribute("DebugRide") == true then
		_G.RideDebug = {
			fwd = fwd, lateral = lateral, sliding = ride.sliding, grounded = grounded,
			onIce = onIce, offRoad = offRoad, slope = downLook, sideSlope = sideSlope,
			rhythm = ride.rhythm, passengers = passengers, lean = coopLean, balance = balance,
			heightSpread = heightSpread, throttle = throttle, steer = steer, keyW = actionDown(throttleUpAction), keyS = actionDown(throttleDownAction),
		}
	end

	-- прицеп (TrailerService): водитель держит его физику — боковое сцепление полозьев, как у саней
	local tb = sled and sled:GetAttribute("TrailerHitched") and sled:FindFirstChild("TrailerBody", true)
	local tg = tb and tb:FindFirstChild("TrailerGrip")
	if tb and tg and tb:IsA("BasePart") and tg:IsA("VectorForce") then
		local tcf = tb.CFrame
		local tv = tb.AssemblyLinearVelocity
		local tHit = workspace:Raycast(tcf.Position, -tcf.UpVector * 3, rayParams)
		if tHit then
			local tr = tcf.RightVector
			local tOnIce = tHit.Instance:GetAttribute("Surface") == "Ice" and sled:GetAttribute("IceGrip") ~= true
			local tGrip = Config.Trailer.Grip * (if tOnIce then S.IceGrip else 1) * R.TrailerGripMul
			local stream = (tHit.Instance:GetAttribute("Flow") :: Vector3?) or Vector3.zero -- снежная река несёт и прицеп
			tg.Force = if tb.AssemblyMass < 1e6 then tame(-tr * (tv - stream):Dot(tr) * tb.AssemblyMass * tGrip, 1e7) else Vector3.zero
		else
			tg.Force = Vector3.zero
		end
	end
end)
