--!strict
-- Эффекты оружия на клиенте: вспышка, след пули, снежный фонтанчик, взрыв и звуки.
-- Стрелок вызывает их сразу у себя, остальным сервер присылает Remotes.GunFx.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local SFX = {
	Pistol = "rbxassetid://9117399569",
	Shotgun = "rbxassetid://9112912106",
	Revolver = "rbxassetid://9117399569",
	Rifle = "rbxassetid://9112912106",
	SMG = "rbxassetid://9117399569",
	Marksman = "rbxassetid://9112912106",
	LeverRifle = "rbxassetid://9117399569",
	Crossbow = "rbxassetid://9120093264",
	FlareGun = "rbxassetid://9112912106",
	GumBlaster = "rbxassetid://9120093264",
	GumTurret = "rbxassetid://9120093264",
	Reload = "rbxassetid://9114704367",
	Click = "rbxassetid://9120093264",
	Debris = "rbxassetid://9120828793",
}
local VOLUME: {[string]: number} = { Pistol = 0.6, Shotgun = 0.8, Revolver = 0.75, Rifle = 0.9, SMG = 0.45, Marksman = 1, LeverRifle = 0.7, Crossbow = 0.5, FlareGun = 0.6, GumBlaster = 0.5, GumTurret = 0.6, Reload = 0.8, Click = 0.8, Debris = 0.8 }

local WeaponFx = {}

local output: AudioDeviceOutput? = nil
local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire"); w.SourceInstance = from; w.TargetInstance = to; w.Parent = parent
end

local function marker(pos: Vector3, life: number): Part
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.one * 0.2; p.Position = pos; p.Parent = workspace
	Debris:AddItem(p, life)
	return p
end

-- pos = nil — звук «в голове» у самого стрелка (сани уезжают от точки выстрела)
function WeaponFx.sound(name: string, pos: Vector3?, speed: number?, cut: number?)
	local a = Instance.new("AudioPlayer")
	a.Asset = (SFX :: any)[name]; a.Volume = VOLUME[name]; a.PlaybackSpeed = speed or 1
	if pos then
		local p = marker(pos, 6)
		local e = Instance.new("AudioEmitter"); e.Parent = p
		a.Parent = p
		wire(a, e, p)
	else
		local out = output
		if not out then
			out = Instance.new("AudioDeviceOutput"); out.Name = "WeaponOutput"; out.Parent = SoundService
			output = out
		end
		a.Parent = SoundService
		wire(a, out :: AudioDeviceOutput, a)
	end
	a:Play()
	Debris:AddItem(a, cut or 6)
end

local function puff(pos: Vector3, count: number, size: number, color: Color3)
	local p = marker(pos, 2)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color); e.LightInfluence = 1
	e.Size = NumberSequence.new(size, size * 2.2); e.Transparency = NumberSequence.new(0.35, 1)
	e.Lifetime = NumberRange.new(0.35, 0.7); e.Speed = NumberRange.new(6, 14); e.SpreadAngle = Vector2.new(60, 60)
	e.Drag = 4; e.Enabled = false; e.Parent = p
	e:Emit(count)
end

WeaponFx.puff = puff

-- ракета: красный огонь, который медленно опускается и светит FLARE_TIME секунд
local FLARE_TIME = 12
local function flare(pos: Vector3)
	local p = marker(pos + Vector3.new(0, 1.5, 0), FLARE_TIME)
	p.Shape = Enum.PartType.Ball; p.Size = Vector3.one * 0.6; p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 60, 40); p.Transparency = 0
	local l = Instance.new("PointLight"); l.Range = 50; l.Brightness = 5; l.Color = Color3.fromRGB(255, 90, 60); l.Parent = p
	local e = Instance.new("ParticleEmitter"); e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 150, 120)); e.Size = NumberSequence.new(0.6, 2.2); e.Transparency = NumberSequence.new(0.4, 1)
	e.Lifetime = NumberRange.new(1, 2); e.Rate = 14; e.Speed = NumberRange.new(1, 2); e.Parent = p
	TweenService:Create(p, TweenInfo.new(FLARE_TIME, Enum.EasingStyle.Linear), { Position = pos + Vector3.new(0, 0.4, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(FLARE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Brightness = 0 }):Play()
end

local GUMS = { Color3.fromRGB(255, 92, 168), Color3.fromRGB(84, 214, 255), Color3.fromRGB(255, 214, 64), Color3.fromRGB(150, 232, 96), Color3.fromRGB(190, 110, 255) }
function WeaponFx.shot(id: string, from: Vector3, ends: {Vector3}, own: boolean)
	if id == "GumBlaster" or id == "GumTurret" then
		-- шарик жвачки летит на виду и лопается цветным облачком
		for _, to in ends do
			local color = GUMS[math.random(#GUMS)]
			local len = (to - from).Magnitude
			local t = math.clamp(len / 420, 0.04, 0.45)
			local b = marker(from, t + 0.1)
			b.Shape = Enum.PartType.Ball; b.Size = Vector3.one * (if id == "GumTurret" then 0.8 else 0.5); b.Color = color; b.Transparency = 0; b.CastShadow = false
			TweenService:Create(b, TweenInfo.new(t, Enum.EasingStyle.Linear), { Position = to }):Play()
			task.delay(t, function() b.Transparency = 1; puff(to, 5, 0.5, color) end)
		end
		WeaponFx.sound(id, if own then nil else from, if id == "GumTurret" then 1.5 else 1.8)
		return
	end
	if id == "Crossbow" then
		-- болт: без вспышки, тёмный след и тихий щелчок тетивы
		for _, to in ends do
			local len = (to - from).Magnitude
			if len > 1 then
				local t = marker(from, 0.18)
				t.Size = Vector3.new(0.05, 0.05, len); t.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
				t.Color = Color3.fromRGB(120, 90, 60); t.Transparency = 0.5; t.CastShadow = false
				TweenService:Create(t, TweenInfo.new(0.15), { Transparency = 1 }):Play()
			end
			puff(to, 4, 0.4, Color3.fromRGB(240, 246, 255))
		end
		WeaponFx.sound(id, if own then nil else from, 1.4)
		return
	end
	if id == "FlareGun" then
		for _, to in ends do flare(to) end
	end
	local f = marker(from, 0.07)
	f.Shape = Enum.PartType.Ball; f.Size = Vector3.one * (if id == "Shotgun" then 1.1 else 0.7)
	f.Material = Enum.Material.Neon; f.Color = Color3.fromRGB(255, 205, 110); f.Transparency = 0.15
	local l = Instance.new("PointLight"); l.Range = 18; l.Brightness = 4; l.Color = Color3.fromRGB(255, 190, 100); l.Parent = f
	for _, to in ends do
		local len = (to - from).Magnitude
		if len > 1 then
			local t = marker(from, 0.12)
			t.Size = Vector3.new(0.07, 0.07, len); t.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
			t.Material = Enum.Material.Neon; t.Color = Color3.fromRGB(255, 225, 150); t.Transparency = 0.35; t.CastShadow = false
			TweenService:Create(t, TweenInfo.new(0.1), { Transparency = 1 }):Play()
		end
		puff(to, if #ends > 1 then 3 else 8, 0.5, Color3.fromRGB(240, 246, 255))
	end
	WeaponFx.sound(id, if own then nil else from)
end

function WeaponFx.boom(pos: Vector3, soft: boolean?)
	if soft then
		-- жвачка лопается: цветные облака вместо огня
		for i = 1, 4 do puff(pos + Vector3.new(math.random() * 4 - 2, i * 0.6, math.random() * 4 - 2), 14, 2.4, GUMS[i]) end
		WeaponFx.sound("Shotgun", pos, 1.3)
		return
	end
	local x = Instance.new("Explosion")
	x.BlastPressure = 0; x.BlastRadius = 0; x.DestroyJointRadiusPercent = 0; x.ExplosionType = Enum.ExplosionType.NoCraters
	x.Position = pos; x.Parent = workspace
	puff(pos, 40, 3, Color3.fromRGB(225, 232, 242))
	local f = marker(pos, 0.2)
	local l = Instance.new("PointLight"); l.Range = 60; l.Brightness = 6; l.Color = Color3.fromRGB(255, 170, 80); l.Parent = f
	WeaponFx.sound("Shotgun", pos, 0.5)
	WeaponFx.sound("Debris", pos, 0.8)
end

return WeaponFx
