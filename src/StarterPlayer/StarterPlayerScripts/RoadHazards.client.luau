--!strict
-- Двигает опасности на дороге (метка Mover): катит брёвна и валуны, качает леденцы, зажигает огонь и гейзеры.
-- Место считает Shared.Movers по общему времени, поэтому сервер ничего не пересылает, а удар совпадает с картинкой.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Movers = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Movers"))
local out = game:GetService("SoundService"):WaitForChild("PuzzleOutput", 20)
local rgb = Color3.fromRGB
local FAR = 520
-- картинка захлопнутого капкана: грузим заранее, иначе в первый раз он секунду серый
task.spawn(function() game:GetService("ContentProvider"):PreloadAsync({ "rbxassetid://87136844284175" }) end)

type Live = { m: Model, kind: string, look: string?, jets: {ParticleEmitter}, light: PointLight?, state: number, side: number }
local live: {[Model]: Live} = {}

local function noise(asset: string, volume: number, speed: number, pos: Vector3)
	local d = (workspace.CurrentCamera.CFrame.Position - pos).Magnitude
	if not out or d > 120 then return end
	local a = Instance.new("AudioPlayer"); a.Asset = asset; a.Volume = volume * (1 - d / 120); a.PlaybackSpeed = speed; a.Parent = out
	local w = Instance.new("Wire"); w.SourceInstance = a; w.TargetInstance = out; w.Parent = a
	a:Play()
	task.delay(4, function() a:Destroy() end)
end

local function jet(parent: Instance, tex: string, color: ColorSequence, size: {number}, speed: {number}, life: {number}, rate: number, glow: number, spread: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = tex; e.Color = color; e.LightEmission = glow; e.LightInfluence = 1 - glow
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size[1]), NumberSequenceKeypoint.new(1, size[2]) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(speed[1], speed[2]); e.Lifetime = NumberRange.new(life[1], life[2]); e.Rate = rate
	e.SpreadAngle = Vector2.new(spread, spread); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-60, 60)
	e.EmissionDirection = Enum.NormalId.Top; e.Enabled = false; e.Parent = parent
	return e
end
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"

local function add(inst: Instance)
	if not inst:IsA("Model") or live[inst] or not inst:IsDescendantOf(workspace) then return end
	local L: Live = { m = inst, kind = inst:GetAttribute("Mover") :: string, look = inst:GetAttribute("Look") :: string?, jets = {}, state = -1, side = 0 }
	if L.kind == "Vent" then
		local flame = L.look == "Flame"
		local spore = L.look == "Spore"
		local host = Instance.new("Part"); host.Name = "Jet"; host.Anchored = true; host.CanCollide = false; host.CanQuery = false; host.CanTouch = false; host.Transparency = 1
		host.Size = if flame then Vector3.new(7, 0.4, 3) else Vector3.new(2.4, 0.4, 2.4)
		host.CFrame = (inst:GetAttribute("CF") :: CFrame) * CFrame.new(0, 0.6, 0); host.Parent = inst
		if spore then
			host.Size = Vector3.new(7, 1, 7)
			L.jets = { jet(host, SMOKE, ColorSequence.new(rgb(206, 255, 120)), {0.3, 0.7}, {3, 7}, {0.8, 1.5}, 18, 0.7, 30),
				jet(host, SMOKE, ColorSequence.new(rgb(190, 240, 90), rgb(214, 150, 255)), {4, 9}, {4, 9}, {1.2, 2}, 42, 0.35, 70) }
		elseif flame then
			local hot = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 226, 120)), ColorSequenceKeypoint.new(0.5, rgb(255, 120, 30)), ColorSequenceKeypoint.new(1, rgb(120, 30, 16)) })
			L.jets = { jet(host, SMOKE, ColorSequence.new(rgb(70, 66, 66)), {1.2, 3.4}, {3, 6}, {1, 1.8}, 9, 0, 14), jet(host, FIRE, hot, {5.4, 1.4}, {9, 17}, {0.5, 0.95}, 60, 1, 12) }
		else
			L.jets = { jet(host, SMOKE, ColorSequence.new(rgb(236, 240, 244)), {1, 4}, {5, 10}, {0.7, 1.3}, 24, 0.2, 16), jet(host, SMOKE, ColorSequence.new(rgb(255, 236, 214), rgb(200, 206, 214)), {3, 9}, {46, 74}, {0.6, 1.1}, 150, 0.35, 7),
				jet(host, FIRE, ColorSequence.new(rgb(255, 170, 70)), {1.2, 0.3}, {40, 80}, {0.7, 1.2}, 40, 1, 14) }
		end
		local l = Instance.new("PointLight"); l.Color = if spore then rgb(190, 255, 110) elseif flame then rgb(255, 150, 60) else rgb(255, 190, 120); l.Range = 22; l.Brightness = 0; l.Parent = host
		L.light = l
	end
	live[inst] = L
end
CollectionService:GetInstanceAddedSignal("Mover"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Mover"):Connect(function(m) live[m :: Model] = nil end)
for _, m in CollectionService:GetTagged("Mover") do add(m) end

RunService.PreRender:Connect(function()
	local t = workspace:GetServerTimeNow()
	local eye = workspace.CurrentCamera.CFrame.Position
	for m, L in live do
		local at = m:GetAttribute("CF") :: CFrame
		if not at or (at.Position - eye).Magnitude > FAR then
			if L.state > 0 then for _, e in L.jets do e.Enabled = false end; L.state = -1 end
			continue
		end
		local cf, power = Movers.at(m, t)
		if L.kind == "Vent" then
			if power ~= L.state then
				local was = L.state
				L.state = power
				for k, e in L.jets do e.Enabled = if k == 1 then power >= 1 else power == 2 end
				if L.light then L.light.Brightness = if power == 2 then 3 else 0 end
				if power == 2 and was == 1 then noise(if L.look == "Flame" then "rbxassetid://9112912106" else "rbxassetid://9120801590", 0.35, if L.look == "Flame" then 0.8 else 0.5, at.Position) end
			end
		else
			m:PivotTo(cf)
			if L.kind == "Press" then
				-- грохот удара о дорогу
				if power ~= L.state then
					if power == 2 and L.state == 1 then task.delay(0.25, noise, "rbxassetid://9118047781", 0.7, 0.45, at.Position) end
					L.state = power
				end
				continue
			end
			-- прокатилось или пронеслось через середину дороги
			local side = math.sign(at:PointToObjectSpace(cf * (if L.kind == "Swing" then Vector3.new(0, -20, 0) else Vector3.zero)).X)
			if side ~= L.side then
				if L.side ~= 0 then noise("rbxassetid://9118047781", 0.3, if L.kind == "Swing" then 1.5 else 0.6, cf.Position) end
				L.side = side
			end
		end
	end
end)
