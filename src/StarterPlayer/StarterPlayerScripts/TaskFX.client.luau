--!strict
-- Обязательные задачи глазами игрока: строка «что делать» слева сверху, ветер на тропе, удары и звуки (TaskService).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sfx = require(Shared:WaitForChild("Sfx"))
local Bells = require(Shared:WaitForChild("Bells"))
local Ui = require(Shared:WaitForChild("Ui"))
local Vfx = require(Shared:WaitForChild("Vfx"))
local Shelter = require(Shared:WaitForChild("Shelter"))
local Fx = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TaskFx") :: RemoteEvent
local player = Players.LocalPlayer
local SNOW, ICE = Color3.fromRGB(240, 246, 253), Color3.fromRGB(170, 222, 250)

---------------------------------------------------------------- строка задачи
local gui = Instance.new("ScreenGui"); gui.Name = "TaskHud"; gui.ResetOnSpawn = false; gui.DisplayOrder = 3; gui.Enabled = false
local fit = Ui.autoScale(gui, true)
local WIDE = 240
-- справа, под уведомлениями (RunHud): слева сверху у Roblox чат
local box = Ui.pill(gui, UDim2.fromOffset(WIDE, 40), UDim2.new(1, -16, 0, 84), Vector2.new(1, 0))
Ui.soft(box)
local text = Ui.label(box, "", 15, { Size = UDim2.new(1, 0, 0, 110), Position = UDim2.fromOffset(0, 6), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top })
local back, fill = Ui.bar(box, { Size = UDim2.new(0, 120, 0, 4), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 1, -6) })
gui.Parent = player:WaitForChild("PlayerGui")

local function here(): Vector3?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r.Position else nil
end
local shown: Model? = nil
local function refresh()
	local pos = here()
	local best: Model?, bd = nil, 330
	if pos then
		for _, m in CollectionService:GetTagged("RoadTask") do
			if not m:IsA("Model") or m:GetAttribute("Solved") or not m:GetAttribute("Line") then continue end
			local g, c = m:GetAttribute("Gate") :: CFrame?, m:GetAttribute("Camp") :: CFrame?
			for _, q in { g, c } do
				local d = (q.Position - pos).Magnitude
				if d < bd then best, bd = m, d end
			end
		end
	end
	shown = best
	gui.Enabled = best ~= nil and not Ui.isMenuOpen()
	if not best then return end
	text.Text = best:GetAttribute("Line") :: string
	local k = best:GetAttribute("Progress") :: number?
	back.Visible = k ~= nil
	game:GetService("TweenService"):Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromScale(k or 0, 1)}):Play()
	-- высота по самому тексту: AutomaticSize под UIScale теряет последнюю строку
	box.Size = UDim2.fromOffset(WIDE, text.TextBounds.Y / math.max(fit.Scale, 0.01) + 12 + (if k then 7 else 0))
end

---------------------------------------------------------------- ветер на тропе
local host = Vfx.ghost(Vector3.new(46, 24, 46), workspace)
local flakes = Vfx.emitter(host, { tex = "flakes", color = Vfx.tint(SNOW), size = { 0, 1.2, 1, 1.6 }, alpha = { 0, 1, 0.15, 0.35, 0.8, 0.5, 1, 1 }, life = { 0.9, 1.5 }, speed = { 26, 40 }, spread = { 12, 12 }, dir = Enum.NormalId.Right, rate = 0 })
local streak = Vfx.emitter(host, { tex = "gust", color = Vfx.tint(SNOW), size = { 0, 5, 1, 11 }, alpha = { 0, 1, 0.3, 0.82, 0.7, 0.88, 1, 1 }, life = { 0.8, 1.3 }, speed = { 30, 46 }, spread = { 8, 8 }, dir = Enum.NormalId.Right, rate = 0 })
local bed: any = nil
local wind, dir, push, pushTo = 0, Vector3.xAxis, Vector3.zero, 0
local function calmSound() if bed then bed:stop(); bed = nil end end

local clock = 0
RunService.Heartbeat:Connect(function(dt)
	clock += dt
	if clock > 0.2 then clock = 0; refresh() end
	local want = ((player:GetAttribute("TrailWind") :: number?) or 0) * Shelter.felt(0) -- в доме ветра нет
	wind += (want - wind) * math.min(1, dt * 1.6)
	local cam = workspace.CurrentCamera
	if wind < 0.02 or not cam then flakes.Rate = 0; streak.Rate = 0; calmSound() return end
	local gusting = os.clock() < pushTo
	local k = wind * (if gusting then 2 else 1)
	host.CFrame = CFrame.lookAlong(cam.CFrame.Position + cam.CFrame.LookVector * 14 - dir * 16, dir:Cross(Vector3.yAxis))
	flakes.Rate = 60 * k; streak.Rate = 7 * k
	bed = bed or Sfx.bed("WindCold")
	bed:set(0.32 * wind + (if gusting then 0.3 else 0), 1)
	-- порыв сносит шаг: к костру или идти против него
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if gusting and r and r:IsA("BasePart") and hum and hum.FloorMaterial ~= Enum.Material.Air and not hum.SeatPart then
		-- на верёвочном мосту не сносит: перил нет, под ним пропасть
		local rp = RaycastParams.new(); rp.FilterDescendantsInstances = { c :: Instance }
		local under = workspace:Raycast(r.Position, Vector3.yAxis * -9, rp)
		if not (under and CollectionService:HasTag(under.Instance, "RopeDeck")) then r.CFrame += push * dt end
	end
end)

---------------------------------------------------------------- удары
local ON: {[string]: (any, any, any) -> ()} = {}
local function snowBurst(pos: Vector3, n: number, r: number, up: number)
	Vfx.burst(pos, n, { tex = "smoke", color = Vfx.tint(SNOW), size = { 0, r * 0.4, 1, r }, life = { 1, 2.4 }, speed = { up * 0.4, up }, spread = { 70, 70 }, drag = 1.6, light = 1 })
end
function ON.gust(d: Vector3, _, k: number)
	dir = d; push = d * Config.Tasks.Wind.Push * k; pushTo = os.clock() + Config.Tasks.Wind.Time
	Sfx.play("Gust", nil, 0.5)
end
function ON.rubble(pos: Vector3)
	Vfx.shake(1, pos, 260)
	for i = -1, 1 do Vfx.burst(pos + Vector3.new(i * 9, -3, 0), 14, { tex = "smoke", color = Vfx.tint(Color3.fromRGB(150, 152, 162), Color3.fromRGB(205, 210, 220)), size = { 0, 6, 1, 17 }, life = { 1.6, 3.6 }, speed = { 8, 26 }, drag = 1.5 }) end
	Vfx.chunks(pos - Vector3.yAxis * 8, { n = 18, size = { 0.8, 2.4 }, speed = { 14, 36 }, up = { 22, 46 }, color = { Color3.fromRGB(122, 128, 142), Color3.fromRGB(150, 156, 170) } })
	Sfx.play("RockHit", pos, 1.2, 0.8, 420); Sfx.play("RockRoll", pos, 1, 0.9, 420)
end
function ON.ice(pos: Vector3)
	for i = -2, 2 do Vfx.burst(pos + Vector3.new(i * 7, 2, 0), 8, { tex = "smoke", color = Vfx.tint(SNOW), size = { 0, 4, 1, 12 }, life = { 1.4, 2.8 }, speed = { 4, 12 }, accel = Vector3.new(0, 5, 0) }) end
	Sfx.play("IceBreak", pos, 1.1, 0.85, 380); Sfx.play("Steam", pos, 0.8, 0.9, 300)
end
function ON.feed(pos: Vector3)
	Vfx.burst(pos, 14, { tex = "fire", size = { 0, 2, 1, 5 }, life = { 0.5, 1 }, speed = { 6, 14 }, spread = { 25, 25 }, accel = Vector3.new(0, 10, 0), glow = 0.8 })
	Sfx.play("FireBurst", pos, 0.7, 1.1, 160)
end
function ON.chain(pos: Vector3) Sfx.play("Creak", pos, 0.9, 0.8, 240) end
function ON.clank(pos: Vector3) Sfx.play("Clunk", pos, 0.9, 1, 220); snowBurst(pos, 6, 5, 9) end
function ON.zap(pos: Vector3)
	Vfx.burst(pos, 22, { tex = "spark", color = Vfx.tint(Color3.fromRGB(190, 230, 255)), size = { 0, 0.7, 1, 0 }, life = { 0.2, 0.5 }, speed = { 10, 26 }, glow = 1 })
	Vfx.light(pos, Color3.fromRGB(150, 210, 255), 30, 5, 0.35)
	Sfx.play("Arc", pos, 0.7, 1.1, 200)
end
function ON.gate(pos: Vector3) ON.zap(pos + Vector3.yAxis * 12); Sfx.play("StoneDoor", pos, 1.3, 0.8, 380) end
-- верёвку дёрнули вниз — колокол качнулся, со второго качания бьёт ещё раз, тише
function ON.bell(pos: Vector3?, m: Instance?, frame: CFrame?)
	Sfx.play("BigBell", pos, 1.2, 1, 620)
	if not pos or not m or not frame then return end
	local bell, rope = m:FindFirstChild("Bell"), m:FindFirstChild("Rope")
	local hinge = CFrame.new(pos + Vector3.yAxis * 1.4) * frame.Rotation
	if bell and bell:IsA("Model") then Bells.hit(bell, hinge, 2.1, 4.2, 0.7) end
	if rope and rope:IsA("BasePart") then Bells.hit(rope, hinge, 1.5, 3.1, 0.8) end
	Bells.wave(pos, 1.2, frame.Position - Vector3.yAxis * 3)
	snowBurst(pos, 8, 4, 8)
	task.delay(1.5, function()
		if not m.Parent then return end
		Sfx.play("BigBell", pos, 0.6, 1.02, 500); Bells.wave(pos, 0.7, frame.Position - Vector3.yAxis * 3)
	end)
end
function ON.planks(pos: Vector3) Sfx.play("WoodCrash", pos, 0.8, 1.2, 200); snowBurst(pos, 5, 4, 7) end
local function ledge(gate: CFrame): Vector3
	return (gate * CFrame.new(math.random(-22, 22), 26, -10 - math.random() * 18)).Position
end
function ON.crumbs(pos: Vector3, gate: CFrame, k: number)
	for _ = 1, 2 + math.floor(k * 5) do
		Vfx.burst(ledge(gate), 5, { tex = "smoke", color = Vfx.tint(SNOW), size = { 0, 1.5, 1, 4 }, life = { 1, 1.8 }, speed = { 1, 4 }, accel = Vector3.new(0, -24, 0), light = 1 })
	end
	Vfx.shake(0.12 + k * 0.25, pos, 200)
	Sfx.play("SnowFall", pos, 0.5 + k * 0.5, 1, 260)
end
function ON.rumble(pos: Vector3, gate: CFrame)
	Vfx.shake(0.6, pos, 260); Sfx.play("IceGroan", pos, 1.2, 0.7, 420); Sfx.play("Slide", pos, 0.8, 0.8, 420)
	for i = 0, 7 do task.delay(i * 0.2, function() ON.crumbs(pos, gate, 0.7) end) end
end
function ON.snow(pos: Vector3, gate: CFrame)
	Vfx.shake(1, pos, 280)
	for i = 0, 5 do
		task.delay(i * 0.16, function()
			for sx = -2, 2 do snowBurst((gate * CFrame.new(sx * 9, 5 - i * 0.5, -14 + i * 9)).Position, 7, 15, 24) end
		end)
	end
	Sfx.play("SnowFall", pos, 1.6, 0.7, 500); Sfx.play("Slide", pos, 1.4, 0.75, 500); Sfx.play("Whomp", pos, 0.9, 0.7, 400)
end
_ = ICE
Fx.OnClientEvent:Connect(function(what: string, a: any, b: any, k: any)
	local f = ON[what]
	if f then f(a, b, k) end
end)
