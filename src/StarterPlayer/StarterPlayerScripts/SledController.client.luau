--!strict
-- Управление санями на клиенте водителя, HUD, камера и эффекты аварий.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Plow = require(ReplicatedStorage.Shared.Plow)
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
local humanoid: Humanoid? = nil
local lastJump, lastReset = 0, 0
local grounded = false
local lastSled: Model? = nil
local shakeUntil, shakePower = 0, 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

---------------------------------------------------------------- HUD
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(30, 42, 56)
local gui = Instance.new("ScreenGui")
gui.Name = "SledHud"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = false
-- тот же масштаб, что и у RunHud, чтобы полоски не наезжали друг на друга на маленьких экранах
local uiScale = Instance.new("UIScale"); uiScale.Parent = gui
local function hudScale(): number
	local vp = camera.ViewportSize
	return math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.6, 1.2)
end

local function pill(size: UDim2, pos: UDim2, anchor: Vector2): Frame
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos; f.AnchorPoint = anchor
	f.BackgroundColor3 = DARK; f.BackgroundTransparency = 0.15
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
	f.Parent = gui
	return f
end

local speedPill = pill(UDim2.fromOffset(150, 46), UDim2.new(0.5, 0, 1, -20), Vector2.new(0.5, 1))
local speedLabel = Instance.new("TextLabel"); speedLabel.Size = UDim2.fromScale(1, 1); speedLabel.BackgroundTransparency = 1
speedLabel.Font = FONT; speedLabel.TextSize = 28; speedLabel.TextColor3 = Color3.new(1, 1, 1); speedLabel.Text = "0"; speedLabel.Parent = speedPill

-- топливо мотора: справа от скорости
local fuelPill = pill(UDim2.fromOffset(120, 46), UDim2.new(0.5, 85, 1, -20), Vector2.new(0, 1))
local fuelLabel = Instance.new("TextLabel"); fuelLabel.Size = UDim2.fromScale(1, 1); fuelLabel.BackgroundTransparency = 1
fuelLabel.Font = FONT; fuelLabel.TextSize = 22; fuelLabel.TextColor3 = Color3.new(1, 1, 1); fuelLabel.Text = ""; fuelLabel.Parent = fuelPill
fuelPill.Visible = false

local hpPill = pill(UDim2.fromOffset(230, 34), UDim2.fromOffset(16, 16), Vector2.zero)
local hpIcon = Instance.new("TextLabel"); hpIcon.Size = UDim2.fromOffset(44, 34); hpIcon.Position = UDim2.fromOffset(10, 0)
hpIcon.BackgroundTransparency = 1
hpIcon.Font = FONT; hpIcon.TextSize = 16; hpIcon.TextColor3 = Color3.new(1, 1, 1); hpIcon.TextXAlignment = Enum.TextXAlignment.Left; hpIcon.Text = "ICE"; hpIcon.Parent = hpPill
local hpBack = Instance.new("Frame"); hpBack.Position = UDim2.fromOffset(68, 10); hpBack.Size = UDim2.new(1, -80, 0, 14)
hpBack.BackgroundColor3 = Color3.fromRGB(58, 74, 92); hpBack.Parent = hpPill
Instance.new("UICorner", hpBack).CornerRadius = UDim.new(1, 0)
local hpFill = Instance.new("Frame"); hpFill.Size = UDim2.fromScale(1, 1); hpFill.BackgroundColor3 = Color3.fromRGB(120, 200, 255); hpFill.Parent = hpBack
Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)
local hpText = Instance.new("TextLabel"); hpText.Size = UDim2.fromScale(1, 1); hpText.BackgroundTransparency = 1
hpText.Font = FONT; hpText.TextSize = 13; hpText.TextColor3 = Color3.new(1, 1, 1); hpText.Text = "100"; hpText.Parent = hpBack

-- у саней HP нет: плашка слева вверху — шкала наледи на полозьях, видна, пока лёд есть.
-- Какие детали стоят на санях: значки, справа от шкалы (или на её месте)
local partsRow = Instance.new("Frame"); partsRow.Name = "PartsRow"; partsRow.Position = UDim2.fromOffset(16, 16); partsRow.Size = UDim2.fromOffset(190, 34)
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
		local size = if e == "❌" or e == "⚠" then 14 else 26 -- отметка поломки рядом с деталью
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
		local worst, missing = 100, false
		for kind, it in Config.Kit.Items :: {[string]: any} do
			if it.Group ~= group then continue end
			if m:GetAttribute("KitIn_" .. kind) then worst = math.min(worst, (m:GetAttribute("KitHP_" .. kind) :: number?) or 100)
			elseif m:GetAttribute("Built") ~= nil then missing = true end
		end
		if missing then table.insert(list, icon .. "❌") elseif worst < Config.Care.Warn then table.insert(list, icon .. "⚠") end
	end
	return table.concat(list, " ")
end

local hint = Instance.new("TextLabel"); hint.AnchorPoint = Vector2.new(0.5, 1); hint.Position = UDim2.new(0.5, 0, 1, -74)
hint.Size = UDim2.fromOffset(640, 28); hint.BackgroundTransparency = 1; hint.Font = FONT; hint.TextSize = 22
hint.TextColor3 = Color3.new(1, 1, 1); hint.TextStrokeTransparency = 0.5; hint.Text = ""; hint.Parent = gui

local popup = Instance.new("TextLabel"); popup.AnchorPoint = Vector2.new(0, 0.5); popup.Position = UDim2.new(0, 24, 0.45, 0); popup.TextXAlignment = Enum.TextXAlignment.Left
popup.Size = UDim2.fromOffset(420, 64); popup.BackgroundTransparency = 1; popup.Font = FONT; popup.TextSize = 44
popup.TextColor3 = Color3.fromRGB(255, 193, 7); popup.TextStrokeColor3 = Color3.fromRGB(74, 45, 0); popup.TextStrokeTransparency = 0
popup.Text = ""; popup.Visible = false; popup.Parent = gui
local popupScale = Instance.new("UIScale"); popupScale.Parent = popup

-- сенсорная кнопка сброса (рядом со стандартной кнопкой прыжка); работает через InputAction ResetSled
local resetBtn = Instance.new("TextButton"); resetBtn.Name = "ResetButton"
resetBtn.AnchorPoint = Vector2.new(1, 1); resetBtn.Position = UDim2.new(1, -190, 1, -50); resetBtn.Size = UDim2.fromOffset(96, 96)
resetBtn.BackgroundColor3 = DARK; resetBtn.BackgroundTransparency = 0.25; resetBtn.Font = FONT; resetBtn.TextSize = 15
resetBtn.TextColor3 = Color3.new(1, 1, 1); resetBtn.TextSize = 22; resetBtn.Text = "RESET"; resetBtn.Visible = false; resetBtn.Parent = gui
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = resetBtn end
do local st = Instance.new("UIStroke"); st.Color = Color3.new(1, 1, 1); st.Transparency = 0.5; st.Thickness = 2; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = resetBtn end

local boostBtn = resetBtn:Clone(); boostBtn.Name = "BoostButton"; boostBtn.Text = "BOOST"; boostBtn.Position = UDim2.new(1, -190, 1, -156); boostBtn.Parent = gui

gui.Parent = player:WaitForChild("PlayerGui")

local function showPopup(text: string)
	popup.Text = text; popup.Visible = true; popup.TextTransparency = 0; popup.TextStrokeTransparency = 0
	popupScale.Scale = 0.4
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
	isDriver = seatPart ~= nil and seatPart:IsA("VehicleSeat")
	seat = if isDriver then seatPart :: VehicleSeat else nil
	drive = base:FindFirstChild("Drive") :: VectorForce
	turn = base:FindFirstChild("Turn") :: Torque
	local track = workspace:FindFirstChild("Track")
	rayParams.FilterDescendantsInstances = if track then {track, workspace.Terrain} else {workspace.Terrain}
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

---------------------------------------------------------------- input
UserInputService.JumpRequest:Connect(function()
	local b = base
	if not (isDriver and b) then return end
	if b.AssemblyLinearVelocity.Magnitude < S.ExitSpeed then return end
	if not grounded or time() - lastJump < S.JumpCooldown then return end
	lastJump = time()
	b:ApplyImpulse(b.CFrame.UpVector * b.AssemblyMass * S.JumpPower)
end)

local function resetSled()
	local b, m = base, sled
	if not (isDriver and b and m) then return end
	if time() - lastReset < S.ResetCooldown then return end
	lastReset = time()
	local look = b.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
	look = look.Unit
	local pos = b.Position + Vector3.yAxis * 4
	local hit = workspace:Raycast(pos, Vector3.yAxis * -30, rayParams)
	local up = if hit then hit.Normal else Vector3.yAxis
	if hit then pos = hit.Position + up * 2 end
	local right = look:Cross(up).Unit
	m:PivotTo(CFrame.fromMatrix(pos, right, up))
	b.AssemblyLinearVelocity = Vector3.zero
	b.AssemblyAngularVelocity = Vector3.zero
end

-- сброс саней: R / Y на геймпаде / экранная кнопка (Input Action System)
local resetAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("SledContext"):WaitForChild("ResetSled") :: InputAction
;(resetAction:WaitForChild("TouchBinding") :: InputBinding).UIButton = resetBtn
resetAction.Pressed:Connect(resetSled)

-- мотор: тянет, пока держат кнопку (Shift / L1 / экранная). Действие делаем по образцу сброса
local boostAction = resetAction:Clone() :: InputAction
boostAction.Name = "EngineBoost"
;(boostAction:FindFirstChild("KeyboardBinding") :: InputBinding).KeyCode = Enum.KeyCode.LeftShift
;(boostAction:FindFirstChild("GamepadBinding") :: InputBinding).KeyCode = Enum.KeyCode.ButtonL1
;(boostAction:FindFirstChild("TouchBinding") :: InputBinding).UIButton = boostBtn
boostAction.Parent = resetAction.Parent
local boostHeld, boostSent = false, false
boostAction.Pressed:Connect(function() boostHeld = true end)
boostAction.Released:Connect(function() boostHeld = false end)
local engineInput = Remotes:WaitForChild("EngineInput") :: RemoteEvent
local function hasEngine(m: Model?): boolean return m ~= nil and m:GetAttribute("Engine") == "Propeller" end
local function engineOf(m: Model?): string? return if m then m:GetAttribute("Engine") :: string? else nil end
-- ракеты: Shift — один рывок, заряд тратит сервер (EngineInput "rocket"), тянем, пока не прошло RocketUntil
boostAction.Pressed:Connect(function()
	if isDriver and engineOf(sled) == "Rockets" and (((sled :: Model):GetAttribute("RocketCharges") :: number?) or 0) > 0 then
		(Remotes:WaitForChild("EngineInput") :: RemoteEvent):FireServer("rocket")
	end
end)
local function boosting(): boolean
	return boostHeld and isDriver and hasEngine(sled) and (((sled :: Model):GetAttribute("Fuel") :: number?) or 0) > 0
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
	[Enum.PreferredInput.KeyboardAndMouse] = "W push · A/D steer · S brake · Space jump · R reset",
	[Enum.PreferredInput.Gamepad] = "Stick: steer & brake · A jump · Y reset",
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
	if time() < shakeUntil then
		local k = (shakeUntil - time()) / Config.Camera.ShakeTime
		local a = shakePower * k
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * a * 4), math.rad((math.random() - 0.5) * a * 4), 0)
			+ Vector3.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	end
end)

---------------------------------------------------------------- simulation
RunService.PreSimulation:Connect(function()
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
		partsRow.Position = UDim2.fromOffset(if ice > 0.5 then 254 else 16, 16)
		showParts(partIcons(hs))
		hpFill.Size = UDim2.fromScale(math.clamp(ice / 100, 0, 1), 1)
		hpFill.BackgroundColor3 = if ice >= 80 then Color3.fromRGB(229, 57, 53) else Color3.fromRGB(120, 200, 255)
		hpText.Text = if ice >= 100 then "FROZEN" else ("%d%%"):format(ice)
	else
		hpPill.Visible = false
		showParts("")
	end
	local char = player.Character
	if Ui.isMenuOpen() then
		hint.Text = ""
	elseif char and char:GetAttribute("Ragdolled") then
		hint.Text = ""
	elseif char and char:GetAttribute("Frozen") then
		hint.Text = "You are frozen! Wait for a friend to warm you up"
	elseif hs and hs:GetAttribute("Kit_Runners") == false and ReplicatedStorage.RunInfo:GetAttribute("State") == "Riding" then
		hint.Text = "A runner came off! Carry it back to the sled and put it on (F)"
	elseif hs and (hs:GetAttribute("Ice") :: number? or 0) >= 100 then
		hint.Text = "Runners are frozen! Get off, take the shovel and knock the ice off (click near the sled)"
	elseif isDriver then
		hint.Text = driverHint()
	elseif not sled and hs and ReplicatedStorage.RunInfo:GetAttribute("State") == "Riding" then
		hint.Text = "Run back and sit in the sled"
	else
		hint.Text = ""
	end

	uiScale.Scale = hudScale()
	resetBtn.Visible = isDriver and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	boostBtn.Visible = resetBtn.Visible and hasEngine(sled)
	local fuel = sled and sled:GetAttribute("Fuel") :: number?
	fuelPill.Visible = fuel ~= nil
	if fuel then
		Ui.setText(fuelLabel, ("⛽ %d%%"):format(math.ceil(fuel / Config.Engine.Tank * 100)))
		fuelLabel.TextColor3 = if fuel < 20 then Color3.fromRGB(255, 120, 90) else Color3.new(1, 1, 1)
	end
	local boost = boosting()
	if boost ~= boostSent then boostSent = boost; engineInput:FireServer(boost) end
	local b, hum = base, humanoid
	speedPill.Visible = b ~= nil
	if not b or not hum then
		camera.FieldOfView = Config.Camera.BaseFov
		return
	end
	local v = b.AssemblyLinearVelocity
	local speed = v.Magnitude
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, speed < S.ExitSpeed)
	speedLabel.Text = string.format("%d", math.floor(speed + 0.5))
	local fovT = math.clamp(speed / Config.Camera.FovSpeed, 0, 1)
	camera.FieldOfView = Config.Camera.BaseFov + (Config.Camera.MaxFov - Config.Camera.BaseFov) * fovT

	local st, dr, tq = seat, drive, turn
	if not (isDriver and st and dr and tq) then return end
	-- старт без отсчёта: на стоянке «вперёд» отправляет сани в путь
	if b.Anchored and st.ThrottleFloat > 0 and os.clock() - goSent > 0.5 and ReplicatedStorage.RunInfo:GetAttribute("State") == "Waiting" then
		goSent = os.clock()
		local r = Remotes:FindFirstChild("StartRun") :: RemoteEvent?
		if r then r:FireServer() end
	end
	if b.Anchored then dr.Force = Vector3.zero; tq.Torque = Vector3.zero; return end
	-- без полоза или с намертво обледеневшими полозьями сани не едут: только трение
	local I = Config.Events.Ice
	local ice = (sled and sled:GetAttribute("Ice") :: number?) or 0
	if (sled and sled:GetAttribute("Kit_Runners") == false) or ice >= 100 then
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
	local hit = workspace:Raycast(cf.Position, -up * S.GroundRay, rayParams)
	grounded = hit ~= nil
	local onIce = hit ~= nil and hit.Instance:GetAttribute("Surface") == "Ice"
	local speedMul = (sled and sled:GetAttribute("SpeedMul") :: number?) or 1
	-- наледь: от SlowFrom до 100 предельная скорость падает до MinSpeedMul
	local iceMul = if ice > I.SlowFrom then 1 - (1 - I.MinSpeedMul) * (ice - I.SlowFrom) / (100 - I.SlowFrom) else 1
	speedMul *= iceMul
	local steerMul = (sled and sled:GetAttribute("SteerMul") :: number?) or 1

	local throttle, steer = st.ThrottleFloat, st.SteerFloat
	local fwd = v:Dot(look)
	-- предельная скорость ~ 1/sqrt(drag), поэтому делим на квадрат множителя
	local force = -v * speed * m * S.Drag / (speedMul * speedMul)
	if boost then
		local E = Config.Engine
		force += look * m * E.Thrust * (1 - math.clamp((fwd - E.FadeFrom) / (E.FadeTo - E.FadeFrom), 0, 1))
	end
	local engine = engineOf(sled)
	if engine == "Rockets" and workspace:GetServerTimeNow() < (((sled :: Model):GetAttribute("RocketUntil") :: number?) or 0) then
		force += look * m * Config.Rockets.Boost / Config.Rockets.Time
	elseif engine == "Reindeer" and grounded and throttle > 0 then
		local RD = Config.Reindeer
		local info = ReplicatedStorage.RunInfo
		local weak = info:GetAttribute("Night") == true or info:GetAttribute("Event") == "Blizzard"
		local mul = if weak then RD.NightMul else 1
		if fwd < RD.MaxSpeed * mul then force += look * m * RD.Thrust * mul * throttle end
	end

	-- целина: глубокий снег тормозит, в гору сани толкают (иначе из низины не вернуться); метель вдали от дороги не даёт разогнаться
	local O = Config.OffRoad
	local offRoad = hit ~= nil and (hit.Instance:IsA("Terrain") or hit.Instance.Name == "Shoulder")
	local storm = (player:GetAttribute("Storm") :: number?) or 0
	if storm > 0 then force -= v * m * O.WindDrag * storm end
	-- широкие лыжи: по целине вдвое меньше торможение и в гору легче
	local skis = sled ~= nil and sled:GetAttribute("DeepSnowProof") == true
	if offRoad then
		if speed > 1 then force -= (v * O.SnowDrag + v.Unit * O.SnowResist) * m * (if skis then 0.5 else 1) end
		if (throttle > 0 and fwd < S.PushMaxSpeed) or (throttle < 0 and fwd > -S.ReverseMaxSpeed and fwd <= 2) then
			local rise = look.Y * math.sign(throttle)
			if rise > 0 then force += look * throttle * m * workspace.Gravity * math.min(rise, O.Climb * (if skis then 1.5 else 1)) end
		end
	end

	if grounded then
		-- шипы: на льду держат, как на снегу
		local spikes = sled ~= nil and sled:GetAttribute("IceGrip") == true
		local grip = if onIce and not spikes then S.Grip * S.IceGrip else S.Grip
		local resist = if onIce then S.SnowResistance * S.IceResistance else S.SnowResistance
		force -= right * v:Dot(right) * m * grip
		if speed > 1 then force -= v.Unit * m * resist end
		if throttle > 0 and fwd < S.PushMaxSpeed * iceMul then
			force += look * m * S.PushAccel * throttle
		elseif throttle < 0 then
			if fwd > 2 then
				force -= look * m * S.BrakeDecel * steerMul * -throttle
			elseif fwd > -S.ReverseMaxSpeed then
				force -= look * m * S.ReverseAccel * -throttle
			end
		end
	end
	dr.Force = force

	local ang = b.AssemblyAngularVelocity
	local speedFactor = math.clamp(math.abs(fwd) / 25, 0, 1) * (1 - 0.4 * math.clamp(math.abs(fwd) / 100, 0, 1))
	speedFactor = math.max(speedFactor, 0.35) -- можно развернуться и на месте
	local targetYaw = -steer * S.SteerRate * steerMul * speedFactor * (if fwd >= -1 then 1 else -1)
	local yawGain = if grounded then 1 else S.AirSteer
	local torque = up * (targetYaw - ang:Dot(up)) * m * 33 * S.SteerResponse * yawGain
	torque += look * (right.Y * S.AntiRoll - ang:Dot(look) * S.AntiRollDamping) * m * 6
	tq.Torque = torque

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
			local tGrip = Config.Trailer.Grip * (if tOnIce then S.IceGrip else 1)
			tg.Force = -tr * tv:Dot(tr) * tb.AssemblyMass * tGrip
		else
			tg.Force = Vector3.zero
		end
	end
end)
