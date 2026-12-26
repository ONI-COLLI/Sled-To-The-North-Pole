--!strict
-- Живые звери на костях у игрока: лиса, хаски, медведь, тюлень, йети, голем, ворона, снегирь, заяц (BeastPose; волки — PackFX, олени — DeerFX).
-- Кого двигает сервер (workspace.Wolves: BeastService, CrowService) — по невидимому Body сглаживаем место и ставим кости под скорость.
-- Атрибуты: Act — стойка, Do — разовое движение «имя:номер», Dead — убит. Упряжка (тег TeamAnimal) приварена к саням: только лапы, голова, звук.
-- Зайцы и снегири у дороги (тег Critter) живут только здесь: подъедешь близко — заяц ускачет, птицы вспорхнут.
-- StreamingEnabled: ничего не ждём, каждый кадр смотрим, на месте ли Skin, и собираем кости заново, когда он появился.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local BeastPose = require(Shared.BeastPose)
local WeaponFx = require(Shared.WeaponFx)
local Sfx = require(Shared.Sfx)

local FAR = 380        -- дальше не шевелим, studs
local FADE = 6.3       -- через столько секунд убитый тает (сервер убирает через 9)
local SNOW = Color3.fromRGB(236, 243, 255)

-- body — чей скелет; eye — высота глаз; see — с какого расстояния следит за игроком; len — на какой длине мерить уклон; heavy — тяжёлые шаги
local KIND: {[string]: {body: string, eye: number, see: number, len: number, heavy: number?}} = {
	Fox = { body = "Fox", eye = 2.4, see = 90, len = 1.6 },
	Husky = { body = "Husky", eye = 3.8, see = 90, len = 2.4 },
	PolarBear = { body = "PolarBear", eye = 5.5, see = 110, len = 4.5, heavy = 1 },
	BearCub = { body = "PolarBear", eye = 2.3, see = 70, len = 1.9 },
	Seal = { body = "Seal", eye = 2, see = 60, len = 3 },
	Yeti = { body = "Yeti", eye = 12, see = 260, len = 0, heavy = 1.4 },
	IceGolem = { body = "IceGolem", eye = 10, see = 190, len = 0, heavy = 1.6 },
	Crow = { body = "Crow", eye = 0, see = 0, len = 0 },
	Hare = { body = "Hare", eye = 1.8, see = 60, len = 0.8 },
	Bird = { body = "Bird", eye = 0.6, see = 30, len = 0 },
}

type Beast = { kind: string, k: any, mode: string, rig: BeastPose.Rig?, skin: BasePart?, seen: CFrame, last: Vector3, lastAt: number, vel: Vector3,
	doing: string?, tryAt: number, lookAt: number, glance: Vector3, act: string, actAt: number, doAt: number, deadAt: number?, puffs: {{at: number, n: number, size: number, front: number}},
	voice: AudioPlayer?, feet: AudioPlayer?, stopAt: number, talkAt: number, stepWas: number, tilt: number, tiltTo: number, tiltAt: number, fall: number, landed: boolean,
	home: CFrame?, flee: number?, dir: Vector3, cores: {{weld: Weld, bone: Bone, rel: CFrame}}?,
	lids: {{part: BasePart, mesh: SpecialMesh, size: Vector3, head: CFrame, neck: CFrame}}?, shut: number }
local all: {[Model]: Beast} = {}

local function add(m: Instance, mode: string)
	local k = KIND[m.Name]
	if not k or not m:IsA("Model") or all[m] or not m:GetAttribute("Live") then return end
	local now = os.clock()
	all[m] = { kind = m.Name, k = k, mode = mode, rig = nil, skin = nil, seen = CFrame.identity, last = Vector3.zero, lastAt = 0, vel = Vector3.zero, doing = nil, tryAt = 0,
		lookAt = 0, glance = Vector3.zero, act = "idle", actAt = now + math.random() * 8, doAt = now + 2 + math.random() * 8, deadAt = nil, puffs = {}, voice = nil, feet = nil,
		stopAt = 0, talkAt = now + 1 + math.random() * 9, stepWas = 0, tilt = 0, tiltTo = 0, tiltAt = 0, fall = 0, landed = false, home = nil, flee = nil, dir = Vector3.zero, cores = nil, lids = nil, shut = 0 }
end
local function forget(m: Instance) all[m :: any] = nil end
local folder = workspace:WaitForChild("Wolves")
folder.ChildAdded:Connect(function(m) add(m, "server") end)
folder.ChildRemoved:Connect(forget)
for _, m in folder:GetChildren() do add(m, "server") end
for tag, mode in { Critter = "wild", TeamAnimal = "team" } do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(m) add(m, mode) end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(forget)
	for _, m in CollectionService:GetTagged(tag) do add(m, mode) end
end

---------------------------------------------------------------- голоса: настоящие записи (Pro Sound Effects из библиотеки Roblox)
-- {записи, громкость, высота, сколько секунд играть}
local YAP = { 9113955086, 9113955372, 9113956187 }
local WHINE = { 9113951583, 9113952398 }
local ROCK = { 9125869107, 9125869108, 9125869141 }
local VOICE: {[string]: {[string]: {any}}} = {
	Fox = { bark = { YAP, 0.35, 1.6, 0.9 }, hurt = { WHINE, 0.45, 1.35, 1.2 }, talk = { YAP, 0.25, 1.75, 0.7 } },
	Husky = { bark = { YAP, 0.5, 1.02, 1 }, hurt = { WHINE, 0.5, 1, 1.6 }, talk = { WHINE, 0.35, 1.05, 1.8 }, howl = { { 9120789309, 9120789596 }, 0.5, 1.12, 6 } },
	PolarBear = { roar = { { 9117733732, 9117733728 }, 0.5, 0.9, 2.4 }, bark = { { 9117733910 }, 0.45, 0.95, 1.2 }, hurt = { { 9117733910 }, 0.6, 1.1, 1.4 }, talk = { { 9117733910 }, 0.25, 0.8, 1.4 },
		snore = { { 9116308556, 9116308567 }, 0.35, 0.72, 2 } },
	BearCub = { bark = { { 9117733910 }, 0.3, 1.9, 0.8 }, hurt = { { 9117733910 }, 0.4, 2.1, 0.8 }, talk = { { 9117733910 }, 0.22, 2, 0.7 } },
	Seal = { bark = { YAP, 0.45, 0.62, 1.4 }, hurt = { YAP, 0.5, 0.75, 1.2 }, talk = { YAP, 0.3, 0.6, 1.4 }, clap = { { 9114447546, 9114447775 }, 0.3, 1.25, 1.5 } },
	Yeti = { bark = { { 9116291909 }, 0.6, 0.66, 1.6 }, hurt = { { 9116297868 }, 0.6, 0.72, 2 }, talk = { { 9116308556, 9116308567 }, 0.4, 0.6, 2 } },
	IceGolem = { bark = { ROCK, 0.5, 0.75, 1.4 }, hurt = { ROCK, 0.6, 1.05, 1.2 }, wake = { { 9118586709 }, 0.7, 0.8, 3 }, talk = { { 9114858761, 9114858775 }, 0.35, 0.75, 2.5 } },
	Crow = { bark = { { 9118066001, 9118066003, 9118066302, 9118066673, 9118066963, 9118066964, 9118067220 }, 0.5, 1, 1.4 }, hurt = { { 9118066003, 9118066673 }, 0.6, 1.2, 1 } },
	Bird = { talk = { { 9117236763 }, 0.18, 1.5, 1.6 }, flap = { { 9113444792 }, 0.35, 1.1, 1.8 } },
	Hare = {},
}
VOICE.Crow.talk = VOICE.Crow.bark
-- какое движение каким голосом
local SAYS: {[string]: string} = { roar = "roar", bark = "bark", caw = "bark", swipe = "bark", flinch = "hurt", wake = "wake", throw = "bark", grab = "bark", clap = "clap", toss = "clap", yawn = "talk" }
local PAWS = "rbxassetid://9114127078"  -- лапы по снегу, 30 с
local STOMP = "rbxassetid://9125965296" -- тяжёлый шаг в снег
local HEAR = 120
local function player(skin: BasePart, far: number): AudioPlayer
	local e = Instance.new("AudioEmitter"); e.Parent = skin
	e:SetDistanceAttenuation({ [0] = 1, [12] = 0.8, [40] = 0.35, [far] = 0 })
	local p = Instance.new("AudioPlayer"); p.Parent = skin
	local wire = Instance.new("Wire"); wire.SourceInstance = p; wire.TargetInstance = e; wire.Parent = p
	return p
end
local function heard(b: Beast): boolean return (b.seen.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < HEAR end
local function say(b: Beast, what: string)
	b.talkAt = os.clock() + 7 + math.random() * 13
	local v, skin = VOICE[b.kind][what], b.skin
	if not v or not skin or not heard(b) then return end
	local p = b.voice
	if not p or p.Parent ~= skin then p = player(skin, HEAR); b.voice = p end
	local a = p :: AudioPlayer
	a:Stop()
	a.Asset = "rbxassetid://" .. v[1][math.random(#v[1])]
	a.Volume = v[2]; a.PlaybackSpeed = v[3] * (0.94 + math.random() * 0.12); a.TimePosition = 0
	a:Play()
	b.stopAt = os.clock() + v[4]
end
-- лёгкие шуршат лапами (громкость от скорости), тяжёлые ступают: удар и облачко снега на каждый шаг
local function steps(b: Beast, speed: number, dt: number)
	local skin, rig = b.skin :: BasePart, b.rig :: BeastPose.Rig
	if b.k.heavy then
		local half = math.floor(rig.p * 2)
		if half == b.stepWas then return end
		b.stepWas = half
		if speed < 2 then return end
		if heard(b) then
			local p = b.feet
			if not p or p.Parent ~= skin then p = player(skin, HEAR); b.feet = p; (p :: AudioPlayer).Asset = STOMP end
			local a = p :: AudioPlayer
			a.Volume = 0.22 * b.k.heavy; a.PlaybackSpeed = 1.15 - 0.2 * b.k.heavy + math.random() * 0.1; a.TimePosition = 0; a:Play()
			WeaponFx.puff(b.seen.Position + Vector3.yAxis * 0.3, 4, 0.9 * b.k.heavy, SNOW)
		end
		return
	end
	local want = if speed > 3 and b.k.eye > 1 then math.clamp(0.06 + speed / 110, 0, 0.3) * (if b.mode == "team" then 0.6 else 1) else 0
	local p = b.feet
	if not p or p.Parent ~= skin then
		if want == 0 or not heard(b) then return end
		p = player(skin, HEAR); b.feet = p
		local a = p :: AudioPlayer
		a.Asset = PAWS; a.Looping = true; a.Volume = 0; a.TimePosition = math.random() * 25
	end
	local a = p :: AudioPlayer
	a.Volume += (want - a.Volume) * (1 - math.exp(-dt * 8))
	a.PlaybackSpeed = math.clamp(1.15 + speed / 70, 1.15, 1.8)
	if want > 0 and not a.IsPlaying then a:Play() elseif want == 0 and a.IsPlaying and a.Volume < 0.02 then a:Stop() end
end

---------------------------------------------------------------- земля и взгляд
local feet = RaycastParams.new(); feet.FilterType = Enum.RaycastFilterType.Exclude; feet.RespectCanCollide = true
local feetAt = 0
local function floor(p: Vector3, up: number, down: number): number?
	if os.clock() > feetAt then
		feetAt = os.clock() + 1
		local list: {Instance} = { folder }
		local s = workspace:FindFirstChild("Sled"); if s then table.insert(list, s) end
		for _, q in Players:GetPlayers() do if q.Character then table.insert(list, q.Character) end end
		feet.FilterDescendantsInstances = list
	end
	local hit = workspace:Raycast(p + Vector3.yAxis * up, Vector3.yAxis * -(up + down), feet)
	return if hit then hit.Position.Y else nil
end
-- уклон под длинным зверем: иначе на горке у медведя нос в снегу, а зад в воздухе
local function slope(b: Beast, dist: number, now: number, dt: number)
	if b.k.len > 0 and dist < 170 and now > b.tiltAt then
		b.tiltAt = now + 0.12
		local at, f = b.seen.Position, b.seen.LookVector * b.k.len
		local y1, y2 = floor(at + f, 5, 8), floor(at - f, 5, 8)
		b.tiltTo = if y1 and y2 then math.clamp(math.atan2(y1 - y2, b.k.len * 2), -0.5, 0.5) else 0
	end
	b.tilt += (b.tiltTo - b.tilt) * (1 - math.exp(-dt * 7))
end
local function lookFor(b: Beast, near: Vector3?, act: string, now: number): Vector3
	if near and act ~= "sniff" and act ~= "eat" and act ~= "peck" and act ~= "sleep" then
		local at = b.seen:PointToObjectSpace(near) - Vector3.new(0, b.k.eye, 0)
		local yaw = math.deg(math.atan2(-at.X, -at.Z))
		if math.abs(yaw) < 125 then
			return Vector3.new(math.clamp(math.deg(math.atan2(at.Y, math.sqrt(at.X ^ 2 + at.Z ^ 2))), -30, 28), math.clamp(yaw, -80, 80), 0)
		end
	end
	if act == "run" then return Vector3.zero end
	if now > b.lookAt then
		b.lookAt = now + 1.6 + math.random() * 3.5
		b.glance = Vector3.new(math.random(-8, 8), math.random(-45, 45), 0)
	end
	return b.glance
end
local function puff(b: Beast, after: number, n: number, size: number, front: number?)
	table.insert(b.puffs, { at = os.clock() + after, n = n, size = size, front = front or 0 })
end

---------------------------------------------------------------- у голема светится сердце и глаза: детали ездят за костями
local function cores(b: Beast, m: Model, skin: BasePart)
	local list = {}
	for name, bone in { CoreChest = "Chest", CoreHead = "Head" } do
		local p, j = m:FindFirstChild(name), (b.rig :: BeastPose.Rig).bones[bone]
		local w = p and p:FindFirstChildOfClass("Weld")
		if not w or not j then return end
		-- место у кости в покое
		table.insert(list, { weld = w, bone = j, rel = j.WorldCFrame:ToObjectSpace(skin.CFrame * w.C0) })
	end
	b.cores = list
end

---------------------------------------------------------------- веки: глаза нарисованы на шкуре, во сне их закрывают выпуклые веки
-- at и out — место левого глаза и куда он смотрит (в осях модели), r — радиус века, neck — доля шеи в коже у глаза
local LIDS: {[string]: any} = {
	PolarBear = { at = Vector3.new(0.718, 6.067, -7.275), out = Vector3.new(0.55, 0.24, -0.82), r = 0.32, neck = 0.07, fur = Color3.fromRGB(240, 240, 242), lash = Color3.fromRGB(70, 58, 84) },
	Seal = { at = Vector3.new(0.575, 2.654, -2.974), out = Vector3.new(0.51, 0.27, -0.82), r = 0.35, neck = 0.12, fur = Color3.fromRGB(200, 210, 232), lash = Color3.fromRGB(44, 38, 62) },
}
-- кость в покое относительно кожи: WorldCFrame не годится, в нём уже повороты родителей
local function rest(j: Instance): CFrame
	local cf = CFrame.identity
	while j:IsA("Bone") do cf = j.CFrame * cf; j = j.Parent :: Instance end
	return cf
end
local function lidParts(b: Beast, m: Model, skin: BasePart)
	local L, bones = LIDS[b.kind], (b.rig :: BeastPose.Rig).bones
	if not L or not bones.Head or not bones.Neck then return end
	local list = {}
	local zero, head, neck = skin.CFrame:ToObjectSpace(skin:GetPivot()), rest(bones.Head), rest(bones.Neck)
	for _, side in { -1, 1 } do
		local flip = Vector3.new(side, 1, 1)
		local at, out = L.at * flip, (L.out * flip).Unit
		for i = 1, 2 do -- тёмный край ресниц и само веко поверх
			local p = Instance.new("Part"); p.Name = "Lid"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic; p.Color = if i == 1 then L.lash else L.fur
			local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Sphere; mesh.Parent = p
			-- ресницы площе века и чуть ниже: из-под него видна только тонкая дуга
			p.Size = if i == 1 then Vector3.new(L.r * 1.8, L.r * 1.8, L.r * 0.45) else Vector3.new(L.r * 2, L.r * 2, L.r * 0.95)
			local cf = zero * CFrame.lookAt(at, at + out) * CFrame.new(0, if i == 1 then -L.r * 0.22 else 0, if i == 1 then -0.03 else 0)
			table.insert(list, { part = p, mesh = mesh, size = p.Size, head = head:ToObjectSpace(cf), neck = neck:ToObjectSpace(cf) })
			p.Parent = m
		end
	end
	b.lids = list
end
local function dropLids(b: Beast)
	for _, l in b.lids or {} do l.part:Destroy() end
	b.lids = nil
end
-- веко опускается сверху вниз, просыпается зверь быстро; у голема во сне гаснут глаза
local function lids(b: Beast, m: Model, skin: BasePart, sleep: boolean, dt: number)
	local to = if sleep then 1 else 0
	if b.shut == to and not (sleep and b.lids) then return end
	b.shut = math.clamp(b.shut + (if sleep then dt / 0.7 else -dt / 0.2), 0, 1)
	if b.kind == "IceGolem" then
		local eyes = m:FindFirstChild("CoreHead")
		if eyes and eyes:IsA("BasePart") then eyes.LocalTransparencyModifier = b.shut end
		return
	end
	if b.shut == 0 then dropLids(b) return end
	if not b.lids then lidParts(b, m, skin) end
	if not b.lids then return end
	local bones = (b.rig :: BeastPose.Rig).bones
	local head, neck, part = bones.Head.TransformedWorldCFrame, bones.Neck.TransformedWorldCFrame, LIDS[b.kind].neck
	for _, l in b.lids do
		l.mesh.Scale = Vector3.new(1, b.shut, 1)
		l.part.CFrame = (head * l.head):Lerp(neck * l.neck, part) * CFrame.new(0, l.size.Y / 2 * (1 - b.shut), 0)
	end
end

---------------------------------------------------------------- разовое движение: голос и снег
local function perform(b: Beast, what: string)
	BeastPose.play(b.rig :: BeastPose.Rig, what)
	local v = SAYS[what]
	if v then say(b, v) end
	if what == "dive" then puff(b, 0.74, 16, 1.2, 1.6); puff(b, 1.35, 6, 0.8, 1.6)
	elseif what == "dig" then for i = 0, 6 do puff(b, 0.25 + i * 0.17, 4, 0.7, 1.5) end
	elseif what == "wake" then puff(b, 0.2, 14, 2.6, 0); puff(b, 0.8, 14, 2.2, 0); Sfx.play("IceBreak", b.seen.Position, 0.6, 0.85, 200)
	elseif what == "slam" then puff(b, 0.62, 18, 2.4, 6); task.delay(0.62, Sfx.play, "Stomp", b.seen.Position, 0.6, 0.9, 200)
	elseif what == "stomp" then puff(b, 0.56, 12, 2, 2); task.delay(0.56, Sfx.play, "Stomp", b.seen.Position, 0.5, 1, 160)
	elseif what == "throw" and b.kind == "Yeti" then puff(b, 0.35, 8, 1.4, 5) end
end

---------------------------------------------------------------- дикая мелочь у дороги
local RUN = { Hare = 44, Bird = 24 }
-- снегири улетают не куда попало, а в сторону ближайшего сундука или детали саней: спугнул — смотри, куда полетели
local function findFrom(pos: Vector3): Vector3?
	local best: Vector3?, bd = nil, 340
	for _, tag in { "SledPartLoose", "LootCrate" } do
		for _, x in CollectionService:GetTagged(tag) do
			if not x:IsDescendantOf(workspace) or x:GetAttribute("Opened") or x:GetAttribute("Carrier") then continue end
			local p = if x:IsA("Model") then x:GetPivot().Position elseif x:IsA("BasePart") then x.Position else nil
			if not p then continue end
			local d = (p - pos).Magnitude
			if d > 25 and d < bd then best, bd = p, d end
		end
	end
	return best
end
local function wild(b: Beast, m: Model, near: Vector3?, nd: number, now: number, dt: number): (string, number, number?)
	if not b.home then
		-- трасса ставит зверька на глаз: опускаем точно на снег
		local y = floor(b.seen.Position, 4, 8)
		if y then b.seen = b.seen.Rotation + Vector3.new(b.seen.X, y, b.seen.Z) end
	end
	local home = b.home or b.seen
	b.home = home
	if b.kind == "Bird" then
		if b.flee then
			local t = now - b.flee
			if t < 7 then
				b.vel = b.vel:Lerp(b.dir * RUN.Bird + Vector3.yAxis * (if t < 2.5 then 13 else 4), 1 - math.exp(-dt * 4))
				b.seen = CFrame.lookAlong(b.seen.Position + b.vel * dt, b.dir)
				if t > 6 then (b.skin :: BasePart).LocalTransparencyModifier = t - 6 end
				return "fly", RUN.Bird, b.vel.Y
			end
			(b.skin :: BasePart).LocalTransparencyModifier = 1
			if t > 45 and (home.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > 90 then
				b.flee = nil; b.seen = home; b.vel = Vector3.zero; (b.skin :: BasePart).LocalTransparencyModifier = 0
			end
			return "fly", 0, 0
		end
		if near and nd < 26 then
			b.flee = now + math.random() * 0.3
			local away = (b.seen.Position - near) * Vector3.new(1, 0, 1)
			local find = findFrom(b.seen.Position)
			if find then
				away = (find - b.seen.Position) * Vector3.new(1, 0, 1)
				Players.LocalPlayer:SetAttribute("BirdsFlew", os.clock()) -- подсказка один раз (Tutorial)
			end
			b.dir = (CFrame.Angles(0, (math.random() - 0.5) * (if find then 0.24 else 1), 0) * (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis))
			say(b, "flap")
			return "fly", 0, 0
		end
		if now > b.actAt then b.act = if b.act == "peck" then "idle" else "peck"; b.actAt = now + 1.5 + math.random() * 4 end
		if now > b.doAt then b.doAt = now + 2 + math.random() * 5; BeastPose.play(b.rig :: BeastPose.Rig, ({ "hop", "ruffle", "preen", "hop" })[math.random(4)]) end
		return b.act, 0, nil
	end
	-- заяц: насторожился, подпрыгнул и поскакал зигзагом
	if b.flee then
		local t = now - b.flee
		if t < 0.3 then return "alert", 0, nil end
		if t > 6 or (t > 1.6 and nd > 75) then b.flee = nil; b.act = "alert"; b.actAt = now + 3; b.vel = Vector3.zero; b.home = b.seen; return "alert", 0, nil end
		local dir = CFrame.Angles(0, 0.6 * math.sin(t * 4.2 + b.tryAt), 0) * b.dir
		local at = b.seen.Position + dir * RUN.Hare * dt
		local y = floor(at, 4, 7)
		if y and math.abs(y - b.seen.Position.Y) < 2.5 then
			b.seen = CFrame.new(at.X, b.seen.Position.Y + (y - b.seen.Position.Y) * (1 - math.exp(-dt * 16)), at.Z) * b.seen.Rotation:Lerp(CFrame.lookAlong(Vector3.zero, dir), 1 - math.exp(-dt * 12))
			return "run", RUN.Hare, nil
		end
		b.dir = CFrame.Angles(0, if math.random() < 0.5 then 1 else -1, 0) * b.dir -- упёрся: сворачивает
		return "run", RUN.Hare * 0.5, nil
	end
	if near and nd < 34 then
		b.flee = now
		local away = (b.seen.Position - near) * Vector3.new(1, 0, 1)
		b.dir = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		BeastPose.play(b.rig :: BeastPose.Rig, "start"); puff(b, 0.35, 7, 0.9)
		return "alert", 0, nil
	elseif near and nd < 60 then return "alert", 0, nil end
	if now > b.actAt then b.act = ({ "idle", "sniff", "eat", "idle", "beg" })[math.random(5)]; b.actAt = now + 2.5 + math.random() * 5 end
	return b.act, 0, nil
end

---------------------------------------------------------------- кадр
RunService.PreRender:Connect(function(dt)
	if next(all) == nil then return end
	local now = os.clock()
	local eye = workspace.CurrentCamera.CFrame.Position
	local heads: {Vector3} = {}
	for _, p in Players:GetPlayers() do
		local h = p.Character and p.Character:FindFirstChild("Head")
		if h and h:IsA("BasePart") then table.insert(heads, h.Position) end
	end
	local step = math.min(dt, 0.1)
	for m, b in all do
		local skin = b.skin
		if not skin or skin.Parent ~= m then
			b.rig = nil; b.skin = nil; b.cores = nil; b.shut = 0
			dropLids(b)
			local s = m:FindFirstChild("Skin")
			if not s or not s:IsA("BasePart") or now < b.tryAt then continue end
			b.tryAt = now + 0.2
			local rig = BeastPose.rig(b.k.body, s)
			if not rig then continue end
			b.rig = rig; b.skin = s; skin = s
			b.seen = s:GetPivot(); b.last = b.seen.Position; b.lastAt = now; b.vel = Vector3.zero; b.home = nil; b.flee = nil
			b.doing = m:GetAttribute("Do") :: string? -- старое движение не повторяем
			if b.kind == "IceGolem" then cores(b, m, s) end
		end
		local rig, s = b.rig :: BeastPose.Rig, skin :: BasePart
		local real = s:GetPivot()
		local dist = (real.Position - eye).Magnitude
		if dist > FAR then
			if b.mode ~= "wild" then b.seen = real; b.last = real.Position; b.lastAt = now end
			continue
		end
		local near: Vector3?, nd = nil, b.k.see
		for _, h in heads do
			local r = (h - b.seen.Position).Magnitude
			if r < nd then near, nd = h, r end
		end
		if b.stopAt > 0 and now > b.stopAt then
			b.stopAt = 0
			if b.voice then b.voice:Stop() end
		end
		for i = #b.puffs, 1, -1 do
			local p = b.puffs[i]
			if now > p.at then table.remove(b.puffs, i); WeaponFx.puff((b.seen * CFrame.new(0, 0.4, -p.front)).Position, p.n, p.size, SNOW) end
		end
		local dead = m:GetAttribute("Dead") == true

		if b.mode == "wild" then
			local act, speed, air = wild(b, m, near, nd, now, dt)
			if now > b.talkAt and b.kind == "Bird" and not b.flee then say(b, "talk") end
			slope(b, dist, now, dt)
			m:PivotTo(b.seen * CFrame.Angles(b.tilt, 0, 0))
			if b.kind == "Hare" then steps(b, speed, dt) end
			BeastPose.step(rig, step, { speed = speed, turn = 0, act = act, look = lookFor(b, near, act, now), air = air })
			continue
		end

		if b.mode == "team" then
			local moved = real.Position - b.last
			b.last = real.Position; b.lastAt = now
			if moved.Magnitude < 15 then b.vel = b.vel:Lerp(moved / math.max(dt, 1e-3), 1 - math.exp(-dt * 8)) end
			local turned = select(2, b.seen:ToObjectSpace(real):ToOrientation())
			b.seen = real
			local go = b.vel:Dot(real.LookVector)
			local act = if math.abs(go) > 4 then "run" else "idle" -- сидя сбруя отстаёт от спины: в упряжке стоят
			if now > b.doAt then
				b.doAt = now + 6 + math.random() * 16
				if act == "run" then perform(b, "bark") else BeastPose.play(rig, if math.random() < 0.5 then "shake" else "yawn") end
			end
			steps(b, math.abs(go), dt)
			BeastPose.step(rig, step, { speed = go, turn = turned / math.max(dt, 1e-3), act = act, look = lookFor(b, nil, "idle", now) * (if act == "run" then 0.2 else 0.6) })
			continue
		end

		-- сервер присылает место рывками: ведём зверя по скорости и плавно подтягиваем к настоящему месту
		local was = b.seen
		if b.kind == "Crow" and dead then
			-- подбитая ворона падает кувырком
			if not b.deadAt then b.deadAt = now; say(b, "hurt"); WeaponFx.puff(was.Position, 8, 0.8, Color3.fromRGB(40, 42, 52)) end
			if not b.landed then
				b.fall += 70 * dt
				local at = was.Position + (b.vel * Vector3.new(0.6, 0, 0.6) - Vector3.yAxis * b.fall) * dt
				local y = floor(was.Position, 2, 200)
				if y and at.Y < y + 0.6 then at = Vector3.new(at.X, y + 0.6, at.Z); b.landed = true; WeaponFx.puff(at, 12, 1.2, SNOW) end
				b.seen = CFrame.new(at) * was.Rotation
			end
			s.LocalTransparencyModifier = math.clamp((now - (b.deadAt :: number) - 3.2) / 1, 0, 1)
			BeastPose.step(rig, step, { speed = 0, turn = 0, act = "fly", dead = true, air = if b.landed then nil else -10 }, real:ToObjectSpace(b.seen))
			continue
		end
		local moved = real.Position - b.last
		if moved.Magnitude > 1e-3 then
			local gap = math.max(now - b.lastAt, dt)
			if moved.Magnitude / gap < 190 then b.vel = b.vel:Lerp(moved / gap, 1 - math.exp(-gap * 14)) end
			b.last = real.Position; b.lastAt = now
		elseif now - b.lastAt > 0.12 then
			b.vel *= math.exp(-dt * 14)
		end
		local pos = was.Position + b.vel * dt
		local miss = real.Position - pos
		pos = if miss.Magnitude > 14 then real.Position else pos + miss * (1 - math.exp(-dt * 9))
		b.seen = CFrame.new(pos) * was.Rotation:Lerp(real.Rotation, 1 - math.exp(-dt * 9))
		local turned = select(2, was:ToObjectSpace(b.seen):ToOrientation())
		local go = b.vel:Dot(b.seen.LookVector)

		local act = (m:GetAttribute("Act") :: string?) or (if b.kind == "Crow" then "fly" else "idle")
		if act ~= b.act then
			b.act = act
			if act == "howl" then say(b, "howl") end
		end
		-- в бою и на бегу стойка бега ставится сама
		if act == "idle" and math.abs(go) > 9 then act = "run" end
		local doing = m:GetAttribute("Do") :: string?
		if doing ~= b.doing then
			b.doing = doing
			if doing and not dead then perform(b, string.match(doing, "^%a+") or "") end
		end
		if now > b.talkAt and not dead then say(b, if act == "sleep" and VOICE[b.kind].snore then "snore" else "talk") end
		-- стоит без дела: отряхнулся, зевнул, похлопал ластами
		if now > b.doAt and not dead then
			b.doAt = now + 6 + math.random() * 12
			if math.abs(go) < 1 and (act == "idle" or act == "sit") then
				local r = math.random()
				if b.kind == "Seal" then perform(b, if r < 0.3 then "slap" elseif r < 0.6 then "yawn" else "nod")
				elseif b.kind == "Yeti" then perform(b, if r < 0.5 then "scratch" else "beat")
				elseif b.kind ~= "IceGolem" and act == "idle" then perform(b, if r < 0.6 then "shake" else "yawn") end
			elseif b.kind == "Crow" then perform(b, "caw") end
		end
		if dead then
			if not b.deadAt then b.deadAt = now; say(b, "hurt"); puff(b, 0.55, 16, 1.6 * (b.k.heavy or 0.7)) end
			s.LocalTransparencyModifier = math.clamp((now - (b.deadAt :: number) - FADE) / 1.6, 0, 1)
		end
		if b.kind == "Seal" and act == "slide" and math.abs(go) > 6 and now > b.lookAt then b.lookAt = now + 0.12; WeaponFx.puff(b.seen.Position + Vector3.yAxis * 0.3, 3, 0.9, SNOW) end
		if b.kind ~= "Crow" then
			slope(b, dist, now, dt)
			steps(b, if dead then 0 else math.abs(go), dt)
		end
		BeastPose.step(rig, step, {
			speed = if dead then 0 else go, turn = turned / math.max(dt, 1e-3), act = act, dead = dead,
			look = lookFor(b, near, act, now), air = if b.kind == "Crow" then b.vel.Y else nil,
		}, real:ToObjectSpace(b.seen * CFrame.Angles(b.tilt, 0, 0)))
		lids(b, m, s, act == "sleep" and not dead, dt)
		if b.cores then
			for _, c in b.cores do c.weld.C0 = s.CFrame:ToObjectSpace(c.bone.TransformedWorldCFrame * c.rel) end
		end
	end
end)
