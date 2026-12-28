--!strict
-- Звуки загадок (камень, замок, лёд) и страница дневника на экране.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PuzzleFx") :: RemoteEvent

local Sfx = require(ReplicatedStorage.Shared:WaitForChild("Sfx"))
local Vfx = require(ReplicatedStorage.Shared:WaitForChild("Vfx"))
local Bells = require(ReplicatedStorage.Shared:WaitForChild("Bells"))

-- {звук из Shared/Sfx, громкость, скорость}
local SFX: {[string]: {any}} = {
	click = {"Clunk", 0.7, 1}, wrong = {"Whomp", 0.8, 0.85}, solved = {"Bell", 0.7, 1},
	door = {"StoneDoor", 0.7, 0.9}, ice = {"IceBreak", 0.9, 0.85}, icecrack = {"IceCrack", 0.8, 0.9}, fire = {"FireBurst", 0.7, 1}, page = {"Page", 0.6, 1},
	rock = {"RockHit", 0.8, 1}, crack = {"TreeCrack", 0.9, 0.9},
	bell = {"BigBell", 0.9, 0.9}, saw = {"Saw", 0.7, 1},
	rune1 = {"Triangle", 0.6, 0.7}, rune2 = {"Triangle", 0.6, 0.85}, rune3 = {"Triangle", 0.6, 1}, rune4 = {"Triangle", 0.6, 1.2},
}
local function play(kind: string, pos: Vector3)
	local s = SFX[kind]
	if s then Sfx.play(s[1], pos, s[2], s[3], 220) end
end

local gui = Instance.new("ScreenGui"); gui.Name = "Journal"; gui.ResetOnSpawn = false; gui.DisplayOrder = 4
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local INK = Color3.fromRGB(74, 54, 42)
local page = Instance.new("Frame"); page.Size = UDim2.fromOffset(380, 290); page.AnchorPoint = Vector2.new(0, 0.5)
do local s = Instance.new("UIScale"); s.Scale = 0.75; s.Parent = page end
page.BackgroundColor3 = Color3.fromRGB(244, 230, 192); page.BorderSizePixel = 0; page.Visible = false; page:SetAttribute("NoSkin", true); page.Parent = gui
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = page
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(168, 138, 96); s.Thickness = 3; s.Parent = page
	local g = Instance.new("UIGradient"); g.Rotation = 70; g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 208, 170)); g.Parent = page end
local function text(size: number, pos: UDim2, box: UDim2, font: Enum.Font): TextLabel
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Position = pos; t.Size = box; t.Font = font; t.TextSize = size
	t.TextColor3 = INK; t.TextWrapped = true; t.TextXAlignment = Enum.TextXAlignment.Left; t.TextYAlignment = Enum.TextYAlignment.Top
	t:SetAttribute("NoSkin", true); t.Parent = page
	return t
end
local date = text(26, UDim2.fromOffset(26, 20), UDim2.new(1, -52, 0, 30), Enum.Font.PatrickHand)
local body = text(23, UDim2.fromOffset(26, 60), UDim2.new(1, -52, 1, -104), Enum.Font.PatrickHand)
local foot = text(18, UDim2.new(0, 26, 1, -36), UDim2.new(1, -52, 0, 22), Enum.Font.PatrickHand)
foot.TextXAlignment = Enum.TextXAlignment.Right; foot.TextTransparency = 0.35
local shown = 0
local function journal(n: number, total: number, when: string, words: string)
	shown += 1
	local mine = shown
	date.Text = when; body.Text = words; foot.Text = ("page %d of %d"):format(n, total)
	page.Visible = true; page.Rotation = -8; page.Position = UDim2.new(0, -420, 0.5, 0)
	TweenService:Create(page, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = UDim2.new(0, 28, 0.5, 20), Rotation = -2}):Play()
	task.delay(Config.Journal.Show, function()
		if shown ~= mine then return end
		TweenService:Create(page, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(0, -440, 0.5, 40), Rotation = -10}):Play()
		task.wait(0.55)
		if shown == mine then page.Visible = false end
	end)
end

-- рычаг: резко вниз, пауза, обратно с лёгким качанием. hinge — ось вращения в мире
local function pull(lever: BasePart, hinge: CFrame)
	local rest = hinge:ToObjectSpace(lever.CFrame)
	local t0 = os.clock()
	play("click", hinge.Position)
	local clunk = false
	local con: RBXScriptConnection
	con = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local k = 0
		if t < 0.36 then k = (t / 0.36) ^ 2
		elseif t < 0.75 then
			local s = t - 0.36
			k = 1 - 0.07 * math.exp(-s * 12) * math.sin(s * 40)
			if not clunk then clunk = true; play("door", hinge.Position) end
		elseif t < 2.6 then
			local s = t - 0.75
			k = math.exp(-s * 3.2) * math.cos(s * 5)
		end
		if t >= 2.6 or not lever.Parent then con:Disconnect(); k = 0 end
		lever.CFrame = hinge * CFrame.Angles(math.rad(-65) * k, 0, 0) * rest
	end)
end

---------------------------------------------------------------- отклик построек: что видно, когда сработало действие
local rgb = Color3.fromRGB
local GOLD, SNOW, ICE = rgb(255, 208, 110), rgb(238, 244, 255), rgb(150, 214, 255)
local function puff(pos: Vector3, n: number, r: number, color: Color3, up: number?)
	Vfx.burst(pos, n, { tex = "smoke", color = Vfx.tint(color), size = { 0, r * 0.4, 1, r }, life = { 0.9, 2.2 }, speed = { 2, 7 }, drag = 1.2, accel = Vector3.new(0, up or 2, 0), light = 1 })
end
local function sparks(pos: Vector3, n: number, color: Color3, speed: number)
	Vfx.burst(pos, n, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), color), size = { 0, 0.55, 1, 0 }, life = { 0.4, 1.1 }, speed = { speed * 0.4, speed }, accel = Vector3.new(0, -16, 0), drag = 0.8, glow = 1, bright = 3 })
end
local function bits(pos: Vector3, n: number, a: Color3, b: Color3, up: number)
	Vfx.chunks(pos, { n = n, size = { 0.2, 0.7 }, speed = { 4, 12 }, up = { up * 0.6, up }, color = { a, b } })
end
-- на каждом, кого согрело и вылечило, поднимаются искры
local function heal(color: Color3)
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or p:GetAttribute("InLobby") == true then continue end
		Vfx.burst(root.Position - Vector3.yAxis * 1.5, 22, { tex = "spark", color = Vfx.tint(Color3.new(1, 1, 1), color), size = { 0, 0, 0.3, 0.6, 1, 0 }, life = { 0.9, 1.7 }, speed = { 2, 6 }, spread = { 70, 70 }, accel = Vector3.new(0, 7, 0), glow = 1, bright = 2 })
		Vfx.light(root.Position, color, 12, 0.7, 1.1)
	end
	Vfx.flash(0.07, color, 0.9)
end
-- L — начало постройки, P — где стояла подсказка
local SHOW: {[string]: (Model, CFrame, Vector3, boolean?) -> ()} = {}
-- бревно отходит назад и три раза бьёт в колокол
function SHOW.Temple(m, L, _, again)
	local bell, log = m:FindFirstChild("Bell", true), m:FindFirstChild("Striker", true)
	local mouth = L * Vector3.new(0, 8, 0)
	local top, beam = L * CFrame.new(0, 11.2, 0), L * CFrame.new(-5.6, 11.8, 0)
	if log and log:IsA("BasePart") then
		local rest = beam:ToObjectSpace(log.CFrame)
		local t0 = os.clock()
		local con: RBXScriptConnection
		con = RunService.PreRender:Connect(function()
			local t = os.clock() - t0
			local k = 0
			local n = math.floor(t / 1.7)
			local s = t - n * 1.7
			if n < 3 then
				-- 0.65 с замах, 0.2 с удар, дальше отскок
				if s < 0.65 then k = -math.sin(s / 0.65 * math.pi / 2)
				elseif s < 0.85 then k = -1 + 1.55 * ((s - 0.65) / 0.2) ^ 2
				else k = 0.55 * math.max(0, 1 - (s - 0.85) / 0.85) ^ 2 end
			else
				local q = t - 5.1
				k = -0.3 * math.exp(-q * 1.2) * math.sin(q * 3)
			end
			if t > 8 or not log.Parent then con:Disconnect(); k = 0 end
			log.CFrame = beam * CFrame.Angles(0, 0, math.rad(18) * k) * rest
		end)
	end
	for i = 0, 2 do
		task.delay(0.85 + i * 1.7, function()
			if not m.Parent then return end
			local k = 1 - i * 0.2
			Sfx.play("BigBell", mouth, 1.1 * k, 0.9, 420)
			if bell and bell:IsA("BasePart") then Bells.hit(bell, top, 0.62 * k, 3.4, 0.5) end
			Bells.wave(mouth, 1.1 * k, L * Vector3.new(0, 3.2, 0))
			-- с крыши осыпается снег
			for x = -1, 1 do for z = -1, 1, 2 do puff(L * Vector3.new(x * 11, 13, z * 10), 3, 3.5, SNOW, -9) end end
			if i == 0 and not again then heal(GOLD) end -- лечит только первый звон
		end)
	end
end
function SHOW.Sawmill(m, L, p)
	for i = 0, 11 do
		task.delay(i * 0.14, function()
			if not m.Parent then return end
			Vfx.burst(p, 7, { tex = "soft", color = Vfx.tint(rgb(226, 178, 112)), size = { 0, 0.35, 1, 0.1 }, life = { 0.5, 1.2 }, speed = { 8, 18 }, spread = { 35, 35 }, accel = Vector3.new(0, -22, 0) })
			Vfx.shake(0.07, p, 40)
			if i % 3 == 0 then bits(p, 3, rgb(214, 160, 96), rgb(160, 108, 62), 12) end
		end)
	end
	puff(p, 8, 5, rgb(222, 196, 160))
end
function SHOW.Lodge(_, _, p) puff(p, 9, 4, rgb(214, 204, 190)); sparks(p, 8, GOLD, 9) end
function SHOW.Ship(_, _, p)
	Sfx.play("Creak", p, 0.9, 0.8, 200)
	puff(p, 12, 6, SNOW); bits(p, 8, rgb(150, 106, 66), rgb(236, 243, 255), 16); Vfx.shake(0.2, p, 50)
end
function SHOW.Mine(_, _, p)
	Vfx.chunks(p, { n = 22, size = { 0.3, 1.1 }, speed = { 6, 18 }, up = { 12, 26 }, color = { ICE, rgb(120, 170, 255), SNOW }, sharp = true, hot = rgb(120, 200, 255) })
	sparks(p, 30, ICE, 26); puff(p, 4, 3.5, rgb(176, 214, 240))
	Vfx.light(p, ICE, 30, 1.6, 0.8); Vfx.shake(0.5, p, 70)
end
function SHOW.Palace(_, _, p)
	Vfx.chunks(p, { n = 16, size = { 0.2, 0.8 }, speed = { 5, 14 }, up = { 12, 24 }, color = { ICE, SNOW }, sharp = true })
	for i = 0, 5 do
		task.delay(i * 0.2, function()
			Vfx.burst(p + Vector3.yAxis * (1 + i), 12, { tex = "flakes", color = Vfx.tint(SNOW, ICE), size = { 0, 0.6, 1, 1.4 }, life = { 1.5, 3 }, speed = { 6, 16 }, drag = 1.6, accel = Vector3.new(0, -3, 0), glow = 0.6 })
		end)
	end
	Vfx.light(p, ICE, 50, 4, 1.6); Vfx.shake(0.3, p, 60)
end
-- три удара молотом, затем искры на самих санях
function SHOW.Forge(m, _, p)
	for i = 0, 2 do
		task.delay(i * 0.55, function()
			if not m.Parent then return end
			Sfx.play("Clunk", p, 1, 1.25 + i * 0.08, 240)
			sparks(p, 26, rgb(255, 150, 50), 30); Vfx.light(p, rgb(255, 140, 60), 34, 5, 0.4); Vfx.shake(0.22, p, 40)
		end)
	end
	task.delay(1.7, function()
		Sfx.play("Bell", p, 0.7, 1, 240)
		local sled = workspace:FindFirstChild("Sled")
		if not sled or not sled:IsA("Model") then return end
		local cf = sled:GetPivot()
		for z = -1, 1 do for x = -1, 1, 2 do sparks(cf * Vector3.new(x * 3, 1.5, z * 8), 14, rgb(255, 170, 70), 16) end end
		Vfx.light(cf.Position, rgb(255, 160, 80), 40, 4, 1)
	end)
end
function SHOW.BurntHall(_, _, p)
	Vfx.burst(p, 16, { tex = "fire", size = { 0, 1.4, 1, 3.6 }, life = { 0.5, 1.1 }, speed = { 4, 10 }, spread = { 35, 35 }, accel = Vector3.new(0, 9, 0), glow = 0.9 })
	sparks(p, 20, rgb(255, 160, 70), 14); Vfx.light(p, rgb(255, 170, 90), 44, 4, 1.6); heal(rgb(255, 176, 96))
end
function SHOW.DigSite(m, _, p)
	for i = 0, 2 do
		task.delay(i * 0.4, function()
			if not m.Parent then return end
			bits(p - Vector3.yAxis * 1.5, 9, rgb(120, 104, 92), SNOW, 20); puff(p - Vector3.yAxis, 5, 4, rgb(210, 204, 200))
			Sfx.play("Pebbles", p, 0.8, 0.9, 160); Vfx.shake(0.15, p, 40)
		end)
	end
	task.delay(1.2, sparks, p, 18, GOLD, 16)
end
function SHOW.Bathhouse(_, _, p)
	Sfx.play("Splash", p, 0.9, 1, 200)
	Vfx.burst(p, 30, { tex = "soft", color = Vfx.tint(rgb(200, 232, 255)), size = { 0, 0.5, 1, 0.15 }, life = { 0.6, 1.1 }, speed = { 12, 24 }, spread = { 38, 38 }, accel = Vector3.new(0, -34, 0), glow = 0.3 })
	puff(p, 14, 7, SNOW, 5); heal(ICE)
end
function SHOW.MushHouse(m, _, p)
	local GREEN = rgb(130, 255, 170)
	for i = 0, 5 do
		task.delay(i * 0.18, function()
			if not m.Parent then return end
			Vfx.burst(p, 8, { tex = "glow", color = Vfx.tint(GREEN, rgb(190, 130, 255)), size = { 0, 0.3, 0.8, 1.1, 1, 0 }, life = { 0.9, 1.7 }, speed = { 2, 6 }, spread = { 40, 40 }, accel = Vector3.new(0, 4, 0), glow = 1 })
		end)
	end
	Vfx.light(p, GREEN, 36, 3.5, 1.8); heal(GREEN)
end
function SHOW.ClockTower(m, L, p)
	local top = L * Vector3.new(0, 26, 0)
	for i = 0, 2 do
		task.delay(i * 1.3, function()
			if not m.Parent then return end
			Sfx.play("BigBell", top, 1.1 - i * 0.2, 1.1, 460); Bells.wave(top, 1.3, L * Vector3.new(0, 1, 0)); sparks(p, 10, GOLD, 14)
		end)
	end
	Vfx.flash(0.18, rgb(255, 226, 170), 2)
end
function SHOW.ChocoFountain(m, _, p)
	local CHOCO = rgb(112, 62, 38)
	for i = 0, 4 do
		task.delay(i * 0.2, function()
			if not m.Parent then return end
			Vfx.burst(p, 10, { tex = "soft", color = Vfx.tint(CHOCO), size = { 0, 0.7, 1, 0.25 }, life = { 0.7, 1.3 }, speed = { 12, 22 }, spread = { 40, 40 }, accel = Vector3.new(0, -32, 0) })
		end)
	end
	puff(p, 8, 6, SNOW, 6); heal(rgb(255, 190, 130))
end
local SWEET = { rgb(255, 92, 120), rgb(255, 214, 86), rgb(110, 214, 255), rgb(150, 230, 130), rgb(206, 140, 255) }
local function confetti(p: Vector3, n: number)
	Vfx.chunks(p, { n = n, size = { 0.15, 0.4 }, speed = { 6, 16 }, up = { 16, 30 }, color = SWEET })
	sparks(p, 16, GOLD, 20)
end
function SHOW.GumMachine(_, _, p) confetti(p, 18); Vfx.shake(0.2, p, 40); Sfx.play("Coins", p, 0.7, 1, 160) end
function SHOW.Workshop(_, L, _) confetti(L * Vector3.new(-6.7, 5, 1), 22); Sfx.play("SleighBells", L * Vector3.new(-6.7, 5, 1), 0.6, 1, 160) end

Fx.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any, e: any)
	if kind == "wonder" then
		local f = SHOW[a]
		if f and typeof(b) == "Instance" and b:IsA("Model") then f(b, c, d, e) end
		return
	end
	-- загадка решена: золотая вспышка на месте, где её решили
	if kind == "solved" and typeof(a) == "Vector3" then
		Vfx.burst(a, 1, { tex = "ring", color = Vfx.tint(GOLD), size = { 0, 2, 1, 16 }, alpha = { 0, 0.3, 1, 1 }, life = { 0.8, 0.8 }, speed = { 0.02, 0.02 }, glow = 0.8 })
		sparks(a, 26, GOLD, 20); Vfx.light(a, GOLD, 34, 3.5, 1)
	end
	if kind == "lever" then
		if typeof(a) == "Instance" and a:IsA("BasePart") and typeof(b) == "CFrame" then pull(a, b) end
		return
	end
	if kind == "journal" then journal(a, b, c, d) else play(kind, a) end
end)
