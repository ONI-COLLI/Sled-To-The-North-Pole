--!strict
-- Чёрный круг: темнота сходится от углов экрана к середине и так же расходится. Пока экран закрыт, на нём
-- подпись и бегущее кольцо. Тот же вид у экрана загрузки (ReplicatedFirst.Loader), поэтому переезд выглядит одним кадром.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Iris = {}
Iris.Color = Color3.fromRGB(9, 12, 20)
local SOFT = 9 -- ступеней мягкого края

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui"); gui.Name = "Iris"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 9000; gui.Enabled = false
gui:SetAttribute("NoSkin", true)
local full = Instance.new("Frame"); full.Size = UDim2.fromScale(1, 1); full.BackgroundColor3 = Iris.Color; full.BorderSizePixel = 0; full.Visible = false; full.Active = true; full.Parent = gui
local rings: {{f: Frame, s: UIStroke}} = {}
for i = 0, SOFT do
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.BackgroundTransparency = 1; f.Parent = gui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = f
	local s = Instance.new("UIStroke"); s.Color = Iris.Color; s.Transparency = if i == 0 then 0 else 0.78; s.Parent = f -- мягкий край: темнота копится слой за слоем, без швов между кольцами
	rings[i + 1] = { f = f, s = s }
end
local function text(size: number, y: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.AnchorPoint = Vector2.new(0.5, 0.5); t.Position = UDim2.new(0.5, 0, 0.5, y); t.Size = UDim2.new(1, -40, 0, size * 1.6)
	t.Font = Enum.Font.BuilderSansBold; t.TextSize = size; t.TextColor3 = color; t.TextWrapped = true; t.Parent = full
	return t
end
local head = text(30, 74, Color3.new(1, 1, 1))
local note = text(17, 108, Color3.fromRGB(150, 170, 196))
local wheel = Instance.new("Frame"); wheel.AnchorPoint = Vector2.new(0.5, 0.5); wheel.Position = UDim2.new(0.5, 0, 0.5, -6); wheel.Size = UDim2.fromOffset(74, 74); wheel.BackgroundTransparency = 1; wheel.Parent = full
local turn: UIGradient
do
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = wheel
	local s = Instance.new("UIStroke"); s.Thickness = 6; s.Color = Color3.fromRGB(150, 205, 255); s.Parent = wheel
	turn = Instance.new("UIGradient")
	turn.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.25), NumberSequenceKeypoint.new(0.75, 0.9), NumberSequenceKeypoint.new(1, 0.9) })
	turn.Parent = s
end
gui.Parent = player:WaitForChild("PlayerGui")

local now = 1 -- 1 — открыто, 0 — темно
local job = 0
-- размер круга сразу, без движения
local function draw(k: number)
	now = math.clamp(k, 0, 1)
	gui.Enabled = now < 0.999
	full.Visible = now < 0.004
	local vp = workspace.CurrentCamera.ViewportSize
	local reach = vp.Magnitude / 2
	local r = now * (reach + 90)
	local w = math.min(8, r / (SOFT + 2))
	for i, q in rings do
		q.f.Visible = not full.Visible
		local inner = math.max(1, r - (i - 1) * w)
		q.f.Size = UDim2.fromOffset(inner * 2, inner * 2)
		q.s.Thickness = reach * 1.15
	end
end
function Iris.set(k: number)
	job += 1
	draw(k)
end
function Iris.value(): number return now end
function Iris.say(title: string, line: string?)
	head.Text = title; note.Text = line or ""
end
local function go(to: number, seconds: number)
	job += 1
	local me, from, t0 = job, now, os.clock()
	if from == to then return end
	task.spawn(function()
		while me == job do
			local t = math.clamp((os.clock() - t0) / seconds, 0, 1)
			local e = if to < from then 1 - (1 - t) ^ 2 else t * t -- закрывается с замедлением у середины, открывается с разгоном
			draw(from + (to - from) * e)
			if t >= 1 then break end
			RunService.RenderStepped:Wait()
		end
	end)
end
function Iris.close(seconds: number?) go(0, seconds or 1) end
function Iris.open(seconds: number?) go(1, seconds or 0.8) end

-- тот же тёмный экран на время переезда между серверами
function Iris.carry()
	pcall(function()
		local g = Instance.new("ScreenGui"); g.Name = "TeleportDark"; g.IgnoreGuiInset = true; g.DisplayOrder = 9500; g.ResetOnSpawn = false
		local f = full:Clone(); f.Visible = true; f.Parent = g
		TeleportService:SetTeleportGui(g)
	end)
end

RunService.RenderStepped:Connect(function()
	if full.Visible then turn.Rotation = os.clock() * 260 % 360 end
end)
return Iris
