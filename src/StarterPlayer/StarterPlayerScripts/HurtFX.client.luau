--!strict
-- Видно, что больно: красный край экрана с той стороны, откуда ударили, глухой звук, лёгкий толчок камеры
-- и полоска здоровья, которая есть только у раненого. Здоровья мало — края тихо пульсируют.
-- Камеру сам не трогает (Vfx.shake) и цветокоррекцию не создаёт: её ведёт WeatherFX. Огонь и холод показывают HeatFX и DisasterFX.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sfx = require(Shared:WaitForChild("Sfx"))
local Ui = require(Shared:WaitForChild("Ui"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local wolfAlert = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WolfAlert") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local RED, FLAT = Color3.fromRGB(196, 22, 16), Vector3.new(1, 0, 1)
local LOW = 0.35 -- ниже этой доли здоровья края пульсируют
local KEEP = 5 -- секунд после удара видна полоска; ниже половины здоровья — всё время

-- своя полоска вместо стандартной полоски Roblox
pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end)

---------------------------------------------------------------- края экрана, как у HeatFX. side, front — с какой стороны от взгляда
local gui = Instance.new("ScreenGui"); gui.Name = "HurtFX"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = -3; gui.Enabled = false
gui:SetAttribute("NoSkin", true)
type Edge = { f: Frame, side: number, front: number }
local edges: {Edge} = {}
for _, d in {
	{ size = UDim2.fromScale(1, 0.26), pos = UDim2.fromScale(0, 0), rot = 90, side = 0, front = 1 },
	{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0.7), rot = -90, side = 0, front = -1 },
	{ size = UDim2.fromScale(0.22, 1), pos = UDim2.fromScale(0, 0), rot = 0, side = -1, front = 0 },
	{ size = UDim2.fromScale(0.22, 1), pos = UDim2.fromScale(0.78, 0), rot = 180, side = 1, front = 0 },
} do
	local f = Instance.new("Frame"); f.Name = "Edge"; f.Size = d.size; f.Position = d.pos; f.BorderSizePixel = 0
	f.BackgroundColor3 = RED; f.BackgroundTransparency = 1
	local g = Instance.new("UIGradient"); g.Rotation = d.rot
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.5), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f; f.Parent = gui
	table.insert(edges, { f = f, side = d.side, front = d.front })
end
gui.Parent = playerGui

---------------------------------------------------------------- полоска: справа от тепла, той же краской
local hud = Instance.new("ScreenGui"); hud.Name = "HealthHud"; hud.ResetOnSpawn = false; hud.DisplayOrder = 2
Ui.autoScale(hud, true)
local pill, fill = Ui.meter(hud, "", RED)
pill.Name = "Health"; pill.Visible = false
Ui.label(pill, "HP", 14, { Size = UDim2.fromOffset(22, 18) })
-- на телефоне справа от тепла места на поясе: там полоска стоит над стопкой шкал и значков деталей
local function place()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	pill.Position = if touch then Ui.vitalAt(4) else Ui.vitalAt(0) + UDim2.fromOffset(142, 0)
end
place()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
hud.Parent = playerGui

---------------------------------------------------------------- удар
local pulse = 0
local from: Vector2? = nil -- откуда ударили: X — вправо от взгляда, Y — вперёд; nil — со всех сторон
local shownAt, loudAt, knockAt = -99, -99, -99
local knockSide: Vector2? = nil
local body: Humanoid? = nil

local function away(): boolean return player:GetAttribute("InLobby") == true or player:GetAttribute("SceneCam") ~= nil end
-- сторону запоминаем в миг удара: сбитого с ног камера сразу показывает сзади (ViewCamera), и «слева» стало бы «снизу»
local function sideOf(dir: Vector3): Vector2
	local right = workspace.CurrentCamera.CFrame.RightVector
	return Vector2.new(dir:Dot(right), dir:Dot(Vector3.yAxis:Cross(right)))
end
local function hit(power: number, side: Vector2?, shake: boolean, gap: number)
	if away() then return end
	if side or pulse < 0.15 then from = side end
	pulse = math.max(pulse, math.clamp(power, 0, 1))
	local now = os.clock()
	if now - loudAt < gap then return end
	loudAt = now
	Sfx.play("Whomp", nil, 0.3 + 0.4 * math.min(1, power), 1.3)
	if shake then Vfx.shake(0.25 + 0.35 * math.min(1, power)) end
end

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid", 15)
	if not hum or not hum:IsA("Humanoid") or player.Character ~= char then return end
	body = hum; pulse = 0; shownAt = -99
	local last = hum.Health
	hum.HealthChanged:Connect(function(h)
		local lost = (last - h) / math.max(1, hum.MaxHealth) * 100
		last = h
		if lost <= 0.05 then return end
		shownAt = os.clock()
		if lost < 4 and char:GetAttribute("Burning") == true then return end -- горит: края рисует HeatFX
		-- толчок (RagdollService) сервер ставит сразу после урона: сторона удара известна чуть позже
		task.delay(0.06, function()
			if player.Character ~= char then return end
			hit(0.4 + lost / 45, if os.clock() - knockAt < 0.4 then knockSide else nil, lost >= 4, if lost >= 4 then 0.5 else 1.2)
		end)
	end)
	-- сбили с ног
	char:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		local kind, launch = char:GetAttribute("RagKind"), char:GetAttribute("LaunchVel")
		if char:GetAttribute("Ragdolled") ~= true or kind == "Bail" then return end -- Bail — спрыгнул сам
		local crash = kind == "Crash"
		local flat = if typeof(launch) == "Vector3" then launch * FLAT else Vector3.zero
		-- тело летит от удара; из саней — вперёд, к тому, во что врезались
		knockSide = if flat.Magnitude > 1 then sideOf(flat.Unit * (if crash then 1 else -1)) else nil
		knockAt = os.clock()
		-- здоровье цело — слабый толчок; если его отняли, удар по силе покажет HealthChanged
		task.delay(0.1, function()
			if player.Character ~= char or os.clock() - shownAt < 0.3 then return end
			hit(0.3, knockSide, not crash, 0.5) -- при аварии камеру уже трясёт SledController
		end)
	end)
end
player.CharacterAdded:Connect(watch)
if player.Character then task.spawn(watch, player.Character) end

-- укус волка: здоровье цело, тепло упало рывком. Событие шлют всем, свой укус узнаём по теплу
local biteAt, coldAt = -99, -9
local bitePos = Vector3.zero
local function bitten()
	if math.abs(biteAt - coldAt) > 0.3 then return end
	biteAt = -99; coldAt = -9
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - bitePos).Magnitude > 40 then return end
	if os.clock() - knockAt < 0.4 then hit(0.4, knockSide, true, 0.5) return end
	local pack = workspace:FindFirstChild("Wolves")
	local dir: Vector3?, best = nil, 16
	for _, m in (if pack then pack:GetChildren() else {}) do
		if not m:IsA("Model") then continue end
		local gap = (m:GetPivot().Position - root.Position) * FLAT
		if gap.Magnitude > 0.1 and gap.Magnitude < best then best = gap.Magnitude; dir = gap.Unit end
	end
	hit(0.4, if dir then sideOf(dir) else nil, true, 0.5)
end
local warm = (player:GetAttribute("Warmth") :: number?) or 100
player:GetAttributeChangedSignal("Warmth"):Connect(function()
	local w = (player:GetAttribute("Warmth") :: number?) or 100
	local drop = warm - w
	warm = w
	if drop > 0.9 then coldAt = os.clock(); bitten() end -- обычный укус — 1,5 (Config.Wolves), холод за шаг отнимает меньше
end)
wolfAlert.OnClientEvent:Connect(function(kind: string, pos: Vector3)
	if kind == "bite" then biteAt = os.clock(); bitePos = pos; bitten() end
end)

---------------------------------------------------------------- каждый кадр
RunService.PreRender:Connect(function(dt)
	local hum, now = body, os.clock()
	local share = if hum and hum.Parent then math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1) else 1
	local off = away()
	local hurt = not off and share > 0 and share < 0.995
	Ui.show(pill, hurt and (share < 0.5 or now - shownAt < KEEP), false)
	local beat = 0.5 + 0.5 * math.sin(now * 5)
	if hurt then
		fill.Size = UDim2.fromScale(share, 1)
		fill.BackgroundColor3 = if share < LOW then RED:Lerp(Color3.new(1, 1, 1), 0.45 * beat) else RED
	end
	pulse *= math.exp(-dt * 1.9)
	local low = if hurt and share < LOW then (0.18 + 0.3 * (1 - share / LOW)) * (0.55 + 0.45 * beat) else 0
	local on = not off and (pulse > 0.02 or low > 0)
	gui.Enabled = on
	if not on then return end
	local side = from
	for _, e in edges do
		local k = if side then 0.25 + 0.85 * math.max(0, e.side * side.X + e.front * side.Y) else 0.8
		e.f.BackgroundTransparency = 1 - math.clamp(math.max(pulse * k, low), 0, 0.9)
	end
end)
