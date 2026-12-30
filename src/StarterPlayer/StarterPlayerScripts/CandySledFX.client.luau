--!strict
-- Детали конфетной долины у игрока: крутит колёса и турель, ведёт бег в беличьем колесе, стреляет из турели, звуки.
-- Shift у водителя с гейзером — в SledController: там сила и земля под санями.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CandySled = require(Shared:WaitForChild("CandySled"))
local WeaponFx = require(Shared:WaitForChild("WeaponFx"))
local K = Config.CandyParts
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CandySled") :: RemoteEvent
local player = Players.LocalPlayer
local ctx = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayerContext")

local function action(name: string, key: Enum.KeyCode, pad: Enum.KeyCode): InputAction
	local a = Instance.new("InputAction"); a.Name = name
	for _, code in { key, pad } do
		local b = Instance.new("InputBinding"); b.KeyCode = code; b.Parent = a
	end
	a.Parent = ctx
	return a
end
local shift = action("CandyShift", Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL1)
local fire = action("CandyFire", Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2)

local function sledNow(): Model?
	local s = workspace:FindFirstChild("Sled")
	return if s and s:IsA("Model") and s.PrimaryPart then s else nil
end
local function mySeat(sled: Model): BasePart?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local s = hum and hum.SeatPart
	return if s and s:IsDescendantOf(sled) then s else nil
end

local function iced(): boolean return player.Character ~= nil and player.Character:GetAttribute("Frozen") == true end

---------------------------------------------------------------- Shift: крутить колесо или поменяться с бегуном
local cranked = false
shift.Pressed:Connect(function()
	local sled = sledNow()
	local seat = sled and mySeat(sled)
	if not sled or not seat or sled:GetAttribute("Engine") ~= "RunWheel" or iced() then return end
	if seat:IsA("VehicleSeat") then cranked = true; remote:FireServer("crank", true)
	elseif seat.Name ~= "RunSeat" then remote:FireServer("swap") end
end)
shift.Released:Connect(function()
	if cranked then cranked = false; remote:FireServer("crank", false) end
end)

---------------------------------------------------------------- бег в колесе
local held = false
task.spawn(function()
	local w = ctx:WaitForChild("RideThrottleUp") :: InputAction
	w.Pressed:Connect(function() held = true end)
	w.Released:Connect(function() held = false end)
end)
local track: AnimationTrack? = nil
local kind = ""
-- своё движение поверх сидячей позы: бежит или стоит
local function pose(want: string)
	if want == kind then return end
	kind = want
	if track then track:Stop(0.2); track:Destroy(); track = nil end
	if want == "" then return end
	local c = player.Character
	local animate = c and c:FindFirstChild("Animate")
	local set = animate and animate:FindFirstChild(want)
	local anim = set and set:FindFirstChildOfClass("Animation")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not anim or not animator then return end
	local t = animator:LoadAnimation(anim)
	t.Priority = Enum.AnimationPriority.Action; t.Looped = true
	t:Play(0.15)
	track = t
end
player.CharacterAdded:Connect(function() track = nil; kind = "" end)

local sentRun = false
local function tickRun(sled: Model?)
	local seat = sled and mySeat(sled)
	local inWheel = seat ~= nil and seat.Name == "RunSeat"
	local run = inWheel and held and not iced()
	if run ~= sentRun then sentRun = run; remote:FireServer("run", run) end
	pose(if not inWheel then "" elseif run then "run" else "idle")
	if track and run and sled then track:AdjustSpeed(0.7 + 0.8 * ((sled:GetAttribute("RunPower") :: number?) or 1)) end
end

---------------------------------------------------------------- турель
local aiming = false
local sentAim = 0
local myAim: Vector3? = nil
local function handsBusy(): boolean
	for _, m in CollectionService:GetTagged("Prop") do
		if m:GetAttribute("Holder") == player.UserId then return true end
	end
	return false
end
fire.Pressed:Connect(function()
	local sled = sledNow()
	if sled and sled:GetAttribute("GumTurret") and mySeat(sled) and not player:GetAttribute("MenuOpen") and not iced() and not handsBusy() then aiming = true end
end)
local function stopAim()
	if not aiming then return end
	aiming = false; myAim = nil
	remote:FireServer("aim", nil)
end
fire.Released:Connect(stopAim)
local function tickAim(sled: Model?)
	if not aiming then return end
	if not sled or not sled:GetAttribute("GumTurret") or not mySeat(sled) or iced() then stopAim() return end
	if os.clock() - sentAim < 0.08 then return end
	sentAim = os.clock()
	local cam = workspace.CurrentCamera.CFrame
	local at = CandySled.aim(cam.Position, cam.LookVector, K.Turret.Range, 1)
	local base = sled.PrimaryPart :: BasePart
	myAim = base.CFrame:VectorToObjectSpace(at - base.CFrame * CandySled.PIVOT).Unit
	remote:FireServer("aim", at)
end

---------------------------------------------------------------- вращение
local roll, spin, spinSpeed = 0, 0, 0
local gunAt = CFrame.identity
local function turn(m: Instance?, angle: number)
	if not m then return end
	for _, d in m:GetChildren() do
		local w = d:FindFirstChild("Roll")
		if w and w:IsA("Weld") then w.C0 = CFrame.new(w.C0.Position) * CFrame.Angles(-angle, 0, 0) end
	end
end
RunService.PreRender:Connect(function(dt: number)
	local sled = sledNow()
	tickRun(sled)
	tickAim(sled)
	if not sled then return end
	local base = sled.PrimaryPart :: BasePart
	if sled:GetAttribute("Slot_Runners") == "DonutWheels" or sled:GetAttribute("HalfId_Runners") == "DonutWheels" then
		local d = base.AssemblyLinearVelocity:Dot(base.CFrame.LookVector) / K.Wheels.Radius * dt
		if math.abs(d) < 1e3 then roll = (roll + d) % (2 * math.pi) end -- NaN сюда не попадёт: он остался бы в колёсах навсегда
		turn(sled:FindFirstChild("Part_Runners"), roll)
		turn(sled:FindFirstChild("Half_Runners"), roll)
	end
	local engine = sled:FindFirstChild("Part_Engine")
	local drum = engine and engine:FindFirstChild("SpinWheel")
	local rw = drum and drum:FindFirstChild("RunSpin")
	if rw and rw:IsA("Weld") then
		spinSpeed += (((sled:GetAttribute("RunPower") :: number?) or 0) * 6 - spinSpeed) * math.clamp(dt * 4, 0, 1)
		spin = (spin + spinSpeed * dt) % (2 * math.pi)
		rw.C0 = CFrame.new(rw.C0.Position) * CFrame.Angles(-spin, 0, 0)
	end
	local rear = sled:FindFirstChild("Part_Rear")
	local gun = rear and rear:FindFirstChild("TurretGun")
	local aw = gun and gun:FindFirstChild("Aim")
	if aw and aw:IsA("Weld") then
		-- ствол модели смотрит назад (+Z)
		local dir = myAim or (sled:GetAttribute("TurretAim") :: Vector3?) or Vector3.zAxis
		if math.abs(dir.Y) < 0.98 then gunAt = gunAt:Lerp(CFrame.lookAt(Vector3.zero, -dir), math.clamp(dt * 14, 0, 1)) end
		aw.C0 = CFrame.new(CandySled.PIVOT) * gunAt
	end
end)

---------------------------------------------------------------- звуки
remote.OnClientEvent:Connect(function(what: string, pos: Vector3, k: number?)
	if what == "soda" then
		WeaponFx.sound("Whoosh", pos, 0.7)
		WeaponFx.sound("Glug", pos, 1.6)
		WeaponFx.puff(pos, 14, 2.5 + 2 * (k or 0.5), Color3.fromRGB(255, 215, 235))
	elseif what == "magnet" then
		WeaponFx.sound("Click", pos, 2)
	end
end)
