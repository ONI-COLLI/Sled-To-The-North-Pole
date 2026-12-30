--!strict
-- Выбыл (жизни кончились): игрок летает призраком рядом с друзьями (фигуру ставит GhostService, вид — GhostFX, здесь полёт и камера).
-- За каким другом лететь, решает сервер (SpectateService, атрибут Watching). Друг едет — призрака несёт рядом сам, клавиши добавляют своё.
-- Камера обычная, как от третьего лица: мышь крутит, колесо приближает. Призрака ещё нет — камера у друга. Пока выбыл, SceneCam = "watch":
-- по нему прячутся чужие шкалы и пояс, а список клавиш сбоку (KeyHints) показывает, что умеет призрак.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Controls = require(Shared:WaitForChild("Controls"))
local Ui = require(Shared:WaitForChild("Ui"))
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Spectate") :: RemoteEvent
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local haunt = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Ghost") :: RemoteEvent
local G = Config.Ghost
local NEAR, FAR, FIRST = 6, 30, 13 -- отъезд камеры: ближе, дальше, в начале
local ASK = 4 -- секунд ждём второго нажатия «в лобби»
local GREY = Color3.fromRGB(214, 224, 236)

---------------------------------------------------------------- имя друга снизу; на телефоне рядом стрелки и выход
local gui = Instance.new("ScreenGui"); gui.Name = "Spectate"; gui.ResetOnSpawn = false; gui.DisplayOrder = 3; gui.Enabled = false
gui:SetAttribute("NoSkin", true)
Ui.autoScale(gui, true)
local box = Instance.new("Frame"); box.BackgroundTransparency = 1; box.AnchorPoint = Vector2.new(0.5, 1)
box.Position = UDim2.new(0.5, 0, 1, -14); box.Size = UDim2.fromOffset(420, 52); box.Parent = gui
local small = Ui.label(box, "Watching", 15, { Size = UDim2.new(1, 0, 0, 18), TextColor3 = GREY })
Ui.ink(small)
local name = Ui.label(box, "", 26, { Size = UDim2.new(1, -110, 0, 32), Position = UDim2.fromOffset(55, 18), TextTruncate = Enum.TextTruncate.AtEnd })
Ui.ink(name)
local function tap(text: string, at: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton"); b.BackgroundTransparency = 1; b.Font = Ui.Font; b.Text = text; b.TextSize = 32
	b.TextColor3 = Color3.new(1, 1, 1); b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = at; b.Size = size; b.Parent = box
	Ui.ink(b)
	return b
end
local left = tap("<", UDim2.new(0, 30, 0, 30), UDim2.fromOffset(52, 52))
local right = tap(">", UDim2.new(1, -30, 0, 30), UDim2.fromOffset(52, 52))
local home = tap("Back to the lobby", UDim2.new(0.5, 0, 0, -22), UDim2.fromOffset(220, 44)); home.TextSize = 17
local warmTap = tap("Warm", UDim2.new(0.5, -110, 0, -66), UDim2.fromOffset(110, 48)); warmTap.TextSize = 20
local scareTap = tap("Scare", UDim2.new(0.5, 110, 0, -66), UDim2.fromOffset(110, 48)); scareTap.TextSize = 20
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- смотрим
local on = false
local askAt = -99

local function friend(): Player?
	local id = player:GetAttribute("Watching")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end
local function ghost(): Model?
	local f = workspace:FindFirstChild("Ghosts")
	local g = f and f:FindFirstChild("Ghost_" .. player.UserId)
	return if g and g:IsA("Model") and g.PrimaryPart then g else nil
end
local function ready(name: string): boolean return ((player:GetAttribute(name) :: number?) or 0) <= workspace:GetServerTimeNow() end
local function draw()
	local q = friend()
	local asking = os.clock() - askAt < ASK
	small.Text = if asking then (if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tap again to leave your friends" else ("Press %s again to leave your friends"):format(Controls.key("GoHome")))
		elseif q then (if ghost() then "You are a ghost beside" else "Watching") else ""
	local text = if q then q.DisplayName else "Waiting for friends"
	gui.Enabled = on and not Ui.isMenuOpen() -- под окном итогов имя не нужно
	if name.Text ~= text then name.Text = text; Ui.pop(name, 1.08) end
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	left.Visible = touch; right.Visible = touch; home.Visible = touch
	local g = ghost() ~= nil
	warmTap.Visible = touch and g and ready("GhostWarmAt"); scareTap.Visible = touch and g and ready("GhostScareAt")
end
local function start()
	if on then return end
	on = true
	askAt = -99
	player:SetAttribute("SceneCam", "watch")
	player:SetAttribute("FirstPerson", false)
	-- сначала ставим ровно на FIRST, потом отпускаем колесо
	player.CameraMinZoomDistance = 0.5; player.CameraMaxZoomDistance = FIRST; player.CameraMinZoomDistance = FIRST
	task.delay(0.3, function()
		if not on then return end
		player.CameraMaxZoomDistance = FAR; player.CameraMinZoomDistance = NEAR
	end)
	draw()
end
local function finish()
	if not on then return end
	on = false
	gui.Enabled = false
	player:SetAttribute("SceneCam", nil) -- обычную камеру вернёт ViewCamera
end
-- тело ещё лежит — видно, отчего погиб; сервер уберёт его через пару секунд
local function sync()
	if not player:GetAttribute("Spectating") then finish() elseif not player.Character then start() end
end
player:GetAttributeChangedSignal("Spectating"):Connect(sync)
player:GetPropertyChangedSignal("Character"):Connect(sync)
player:GetAttributeChangedSignal("Watching"):Connect(function() if on then draw() end end)
sync()

---------------------------------------------------------------- клавиши
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")
local function action(id: string, codes: {Enum.KeyCode}): InputAction
	local a = Instance.new("InputAction"); a.Name = id; a.Type = Enum.InputActionType.Bool
	for _, c in codes do
		local k = Instance.new("InputBinding"); k.Name = c.Name; k.KeyCode = c; k.Parent = a
	end
	a.Parent = ctx
	return a
end
-- на телефоне без персонажа Roblox прячет свой стик и прыжок: призрак рисует свои
local pad = Instance.new("Frame"); pad.Name = "Stick"; pad.AnchorPoint = Vector2.new(0.5, 0.5); pad.Position = UDim2.new(0, 120, 1, -130); pad.Size = UDim2.fromOffset(130, 130)
pad.BackgroundColor3 = Color3.new(1, 1, 1); pad.BackgroundTransparency = 0.82; pad.Active = true; pad.Visible = false; pad.Parent = gui
local knob = Instance.new("Frame"); knob.AnchorPoint = Vector2.new(0.5, 0.5); knob.Position = UDim2.fromScale(0.5, 0.5); knob.Size = UDim2.fromOffset(54, 54)
knob.BackgroundColor3 = Color3.new(1, 1, 1); knob.BackgroundTransparency = 0.45; knob.Parent = pad
for _, f in { pad, knob } do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f end
local finger: InputObject? = nil
local pull, lift = Vector2.zero, 0
local function drag(i: InputObject)
	local half = pad.AbsoluteSize / 2
	local v = (Vector2.new(i.Position.X, i.Position.Y) - pad.AbsolutePosition - half) / half.X
	pull = if v.Magnitude > 1 then v.Unit else v
	knob.Position = UDim2.fromScale(0.5 + pull.X * 0.5, 0.5 + pull.Y * 0.5)
end
local function letGo() finger = nil; pull = Vector2.zero; knob.Position = UDim2.fromScale(0.5, 0.5) end
pad.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch and not finger then finger = i; drag(i) end end)
UserInputService.InputChanged:Connect(function(i) if i == finger then drag(i) end end)
UserInputService.InputEnded:Connect(function(i) if i == finger then letGo() end end)
for _, q in { { "Up", -150, 1 }, { "Down", -90, -1 } } do
	local b = Instance.new("TextButton"); b.BackgroundTransparency = 1; b.Font = Ui.Font; b.Text = q[1] :: string; b.TextSize = 22; b.TextColor3 = Color3.new(1, 1, 1)
	b.AnchorPoint = Vector2.new(0.5, 0.5); b.Position = UDim2.new(1, -90, 1, q[2] :: number); b.Size = UDim2.fromOffset(110, 54); b.Name = "Lift"; b.Visible = false; b.Parent = gui
	Ui.ink(b)
	b.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then lift = q[3] :: number end end)
	b.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch and lift == q[3] then lift = 0 end end)
end
local moveAct = Instance.new("InputAction"); moveAct.Name = "GhostMove"; moveAct.Type = Enum.InputActionType.Direction2D
for i, set in { { Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.A, Enum.KeyCode.D }, { Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right } } do
	local k = Instance.new("InputBinding"); k.Name = "Keys" .. i; k.Up = set[1]; k.Down = set[2]; k.Left = set[3]; k.Right = set[4]; k.Parent = moveAct
end
do
	local k = Instance.new("InputBinding"); k.Name = "Stick"; k.KeyCode = Enum.KeyCode.Thumbstick1; k.Parent = moveAct
	moveAct.Parent = ctx
end
local upAct, downAct = action("GhostUp", { Enum.KeyCode.Space, Enum.KeyCode.ButtonA }), action("GhostDown", { Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL2 })
local fastAct = action("GhostFast", { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 })
local function stick(): Vector2
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if pad.Visible ~= touch then
		pad.Visible = touch
		for _, b in gui:GetChildren() do if b.Name == "Lift" then (b :: TextButton).Visible = touch end end
	end
	if touch then return Vector2.new(pull.X, -pull.Y) end
	return moveAct:GetState()
end

---------------------------------------------------------------- полёт: скорость друга (если он едет) и своя
local own, carry = Vector3.zero, Vector3.zero
local flown: Model? = nil
local ground = RaycastParams.new(); ground.FilterType = Enum.RaycastFilterType.Include; ground.FilterDescendantsInstances = { workspace.Terrain }
local function fly(g: Model, near: BasePart?, dt: number)
	local root = g.PrimaryPart :: BasePart
	local lv, ao = root:FindFirstChildOfClass("LinearVelocity"), root:FindFirstChildOfClass("AlignOrientation")
	if not lv or not ao then return end
	if flown ~= g then flown = g; own = Vector3.zero; carry = if near then near.AssemblyLinearVelocity else Vector3.zero end
	local dir = Vector3.zero
	if not player:GetAttribute("MenuOpen") and not UserInputService:GetFocusedTextBox() then
		local m, cf = stick(), camera.CFrame
		dir = cf.LookVector * m.Y + cf.RightVector * m.X + Vector3.yAxis * ((if upAct:GetState() then 1 else 0) - (if downAct:GetState() then 1 else 0) + lift)
		if dir.Magnitude > 1 then dir = dir.Unit end
	end
	local moving = dir.Magnitude > 0.05
	local want = dir * (if fastAct:GetState() then G.Fast else G.Speed)
	local ride = Vector3.zero
	-- друг под землёй (подземелье, грот, тоннель): призрак проходит сквозь снег и держится ближе
	local under = near ~= nil and workspace:Raycast(near.Position, Vector3.new(0, 60, 0), ground) ~= nil
	if near then
		local off = near.Position + Vector3.yAxis * (if under then 1.5 else 4) - root.Position
		local d = off.Magnitude
		if d > G.Leash * 2 then -- друга перенесло: лагерь, сани собрали заново
			g:PivotTo(CFrame.new(near.Position + Vector3.new(4, 6, 4)) * root.CFrame.Rotation)
			own = Vector3.zero
			return
		end
		local fv = near.AssemblyLinearVelocity
		if fv.Magnitude < 400 then ride = fv * math.clamp((fv.Magnitude - 16) / 14, 0, 1) end
		local limit = if under then (if moving then 26 else 7) elseif moving then G.Leash else G.Near
		if d > limit then want += off.Unit * math.min((d - limit) * 1.6, 90) end
	end
	own = own:Lerp(want, 1 - math.exp(-dt * 5))
	carry = carry:Lerp(ride, 1 - math.exp(-dt * 9))
	local v = own + carry
	-- в снег не проваливается
	-- луч идёт с высоты друга, если тот выше: вышел из подземелья — призрак всплывает за ним
	local top = math.max(root.Position.Y, if near then near.Position.Y else -math.huge) + 4
	local hit = if under then nil else workspace:Raycast(Vector3.new(root.Position.X, top, root.Position.Z), Vector3.new(0, root.Position.Y - 3.5 - top, 0), ground)
	if hit then v = Vector3.new(v.X, math.max(v.Y, math.min(60, (hit.Position.Y + 3.2 - root.Position.Y) * 6)), v.Z) end
	lv.VectorVelocity = v
	local flat = (if own.Magnitude > 4 then own elseif carry.Magnitude > 10 then carry else root.CFrame.LookVector) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.05 then
		local ahead = math.clamp((own + carry * 0.5).Magnitude / 45, 0, 1)
		ao.CFrame = CFrame.lookAt(Vector3.zero, flat) * CFrame.Angles(math.rad(-34 * ahead), 0, 0)
	end
end

-- точка над санями: вокруг самих саней камера оказалась бы внутри кузова
local above = Instance.new("Part"); above.Name = "WatchPoint"; above.Size = Vector3.one; above.Transparency = 1
above.Anchored = true; above.CanCollide = false; above.CanQuery = false; above.CanTouch = false
RunService:BindToRenderStep("Spectate", Enum.RenderPriority.Camera.Value - 1, function(dt)
	if not on then
		if above.Parent then above.Parent = nil end
		return
	end
	local q = friend()
	local char = q and q.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local body = char and char:FindFirstChild("HumanoidRootPart")
	local sled = workspace:FindFirstChild("Sled")
	-- друг далеко и ещё не подгрузился: пока видно сани
	local base = if sled and sled:IsA("Model") then sled.PrimaryPart else nil
	local g = ghost()
	if g then fly(g, if body and body:IsA("BasePart") then body else base, dt) end
	local at: Instance? = if g then g.PrimaryPart elseif hum and body then hum elseif base then above else nil
	if at == above and base then above.CFrame = CFrame.new(base.Position + Vector3.yAxis * 8) end
	above.Parent = if at == above then workspace else nil
	if at and camera.CameraSubject ~= at then (camera :: any).CameraSubject = at end
	if camera.CameraType ~= Enum.CameraType.Custom then camera.CameraType = Enum.CameraType.Custom end
end)
task.spawn(function()
	while true do
		task.wait(0.25)
		if on then draw() end
	end
end)

-- пока идёт сцена гибели, те же кнопки её пропускают: призраку они достаются чуть позже
local sceneAt = -99
player:GetAttributeChangedSignal("DeathScene"):Connect(function() sceneAt = os.clock() end)
local function key(id: string, codes: {Enum.KeyCode}, fn: () -> ())
	action(id, codes).Pressed:Connect(function()
		if player:GetAttribute("DeathScene") or os.clock() - sceneAt < 0.6 then return end
		if on and not Ui.isMenuOpen() and not UserInputService:GetFocusedTextBox() then fn() end
	end)
end
local function goHome()
	if os.clock() - askAt < ASK then askAt = -99; remote:FireServer("home") else askAt = os.clock() end
	draw()
end
local function warm() if ghost() and ready("GhostWarmAt") then haunt:FireServer("warm") end end
local function scare() if ghost() and ready("GhostScareAt") then haunt:FireServer("scare") end end
key("WatchNext", { Enum.KeyCode.F, Enum.KeyCode.ButtonR1 }, function() remote:FireServer("next") end)
key("WatchPrev", { Enum.KeyCode.ButtonL1 }, function() remote:FireServer("prev") end)
key("GoHome", { Enum.KeyCode.B, Enum.KeyCode.ButtonY }, goHome)
key("GhostWarm", { Enum.KeyCode.E, Enum.KeyCode.ButtonX }, warm)
key("GhostScare", { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }, scare)
left.Activated:Connect(function() remote:FireServer("prev") end)
right.Activated:Connect(function() remote:FireServer("next") end)
home.Activated:Connect(goHome)
warmTap.Activated:Connect(warm)
scareTap.Activated:Connect(scare)
