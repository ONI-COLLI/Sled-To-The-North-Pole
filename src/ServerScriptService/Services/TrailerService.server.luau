--!strict
-- Прицеп (деталь Trailer, слот Hitch): не часть саней, а своя повозка на шарнире (TZ_Stages, этап 3).
-- SledLook ставит модель PartTrailer как обычную деталь (приварена к Base). Здесь мы её «отрываем»:
-- невидимое тело TrailerBody со своей массой, модель приварена к нему, шарнир BallSocket к крюку саней.
-- Боковое сцепление прицепа считает клиент водителя (SledController), без водителя — сервер (стояночный тормоз).
-- При сильной аварии прицеп может отцепиться: катится сам, груз из него разлетается. Обратно — Hitch (E) у крюка.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RunState = require(script.Parent.RunState)
local SledLook = require(script.Parent.SledLook)
local T = Config.Trailer
local Remotes = ReplicatedStorage.Remotes
local rng = Random.new()
local FLOOR = 0.62 / 2.4 -- PartTrailer.DarkWood: верх досок пола от низа детали (Models/Sled/Sled.blend: 1.10 / 1.72 / 3.50)

if not T or not T.Enabled then return end

type Rig = { sled: Model, model: Model, body: BasePart, joint: BallSocketConstraint, grip: VectorForce, sledAtt: Attachment, bodyAtt: Attachment, prompt: ProximityPrompt, rest: CFrame }
local rig: Rig? = nil

local function hitched(r: Rig): boolean return r.joint.Enabled end

-- самая низкая точка сталкивающихся деталей саней (по ней сани стоят на снегу), в координатах Base
local function groundY(sled: Model, base: BasePart): number
	local low = -base.Size.Y / 2
	for _, d in sled:GetChildren() do
		if d:IsA("BasePart") and d.CanCollide then
			local cf = base.CFrame:ToObjectSpace(d.CFrame)
			local y = cf.Position.Y - math.abs(cf.UpVector.Y) * d.Size.Y / 2
			if y < low then low = y end
		end
	end
	return low
end

local function teardown()
	local r = rig
	rig = nil
	if not r then return end
	if r.sled.Parent then r.sled:SetAttribute("TrailerHitched", nil) end
	for _, x in {r.joint, r.sledAtt, r.prompt} do if x and x.Parent then x:Destroy() end end
end

local function placeBehind(r: Rig)
	local base = r.sled.PrimaryPart :: BasePart
	r.body.AssemblyLinearVelocity = base.AssemblyLinearVelocity
	r.body.AssemblyAngularVelocity = Vector3.zero
	r.body.CFrame = base.CFrame * r.rest
end

local function setHitched(r: Rig, on: boolean)
	r.joint.Enabled = on
	r.prompt.Enabled = false
	r.prompt.ActionText = if on then "Unhitch" else "Hitch"
	r.sled:SetAttribute("TrailerHitched", on)
end

local function build(sled: Model)
	teardown()
	local base = sled.PrimaryPart
	local m = sled:FindFirstChild("Part_Hitch")
	if not base or not m or not m:IsA("Model") or m:FindFirstChild("TrailerBody") then return end
	-- снять сварку деталей модели с Base
	local parts: {BasePart} = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			for _, w in d:GetChildren() do if w:IsA("WeldConstraint") then w:Destroy() end end
		end
	end
	local cf, size = m:GetBoundingBox()
	local lcf = base.CFrame:ToObjectSpace(cf)
	local floor = groundY(sled, base)
	local h = 1.4
	local body = Instance.new("Part")
	body.Name = "TrailerBody"; body.Transparency = 1; body.CastShadow = false
	body.Size = Vector3.new(size.X * 0.9, h, size.Z * 0.85)
	local rest = CFrame.new(lcf.Position.X, floor + h / 2, lcf.Position.Z + size.Z * 0.04)
	body.CFrame = base.CFrame * rest
	-- масса саней: сумма деталей (AssemblyMass у закреплённых саней в лагере — бесконечность)
	local sledMass = 0
	for _, d in sled:GetDescendants() do
		if d:IsA("BasePart") and not d.Massless and not d:IsDescendantOf(m) then sledMass += d:GetMass() end
	end
	local mass = sledMass * T.MassShare
	local vol = body.Size.X * body.Size.Y * body.Size.Z
	body.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(mass / vol, 0.01, 100), 0.01, 0, 100, 1)
	body.CanQuery = false; body.CanTouch = false
	body.Parent = m
	for _, p in parts do
		local w = Instance.new("WeldConstraint"); w.Part0 = body; w.Part1 = p; w.Parent = p
	end
	m.PrimaryPart = body
	-- дно и борта кузова для груза: тело прицепа — глухая коробка выше досок, вещи лежали бы над ними
	do
		local lo, hi = Vector3.one * 1e3, Vector3.one * -1e3
		for _, p in parts do
			if p.Name ~= "DarkWood" or p.Transparency >= 0.95 then continue end
			local at = body.CFrame:ToObjectSpace(p.CFrame)
			local x, y, z = at.XVector * p.Size.X, at.YVector * p.Size.Y, at.ZVector * p.Size.Z
			local r = Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) / 2
			-- в DarkWood слиты доски пола и стойки бортов: пол не на верху детали, а на FLOOR её высоты
			local top = if r.Y > 0.5 then at.Position.Y + r.Y * (2 * FLOOR - 1) else at.Position.Y + r.Y
			lo = lo:Min(at.Position - r); hi = hi:Max(Vector3.new(at.Position.X + r.X, top, at.Position.Z + r.Z))
		end
		if lo.X > hi.X then lo = body.Size / -2; hi = body.Size / 2 end
		local mid, s = (lo + hi) / 2, hi - lo
		local function plate(name: string, size: Vector3, at: Vector3)
			local d = Instance.new("Part"); d.Name = name; d.Size = size; d.CFrame = body.CFrame * CFrame.new(at)
			d.Transparency = 1; d.CastShadow = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = body; w.Part1 = d; w.Parent = d
			d.Parent = m
		end
		plate("TrailerBed", Vector3.new(s.X, 0.4, s.Z), Vector3.new(mid.X, hi.Y - 0.2, mid.Z))
		for _, k in {-1, 1} do
			plate("TrailerRail", Vector3.new(0.3, 1.3, s.Z), Vector3.new(mid.X + k * (s.X / 2 - 0.15), hi.Y + 0.65, mid.Z))
			plate("TrailerRail", Vector3.new(s.X, 1.3, 0.3), Vector3.new(mid.X, hi.Y + 0.65, mid.Z + k * (s.Z / 2 - 0.15)))
		end
	end
	-- прицеп не толкается о сани
	for _, d in sled:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and d ~= body and not d:IsDescendantOf(m) then
			local nc = Instance.new("NoCollisionConstraint"); nc.Part0 = body; nc.Part1 = d; nc.Parent = body
		end
	end
	-- шарнир: кольцо дышла (перед прицепа) — крюк саней. Ось вперёд: от крюка к прицепу
	local front = lcf.Position.Z - size.Z / 2
	local hitchPos = Vector3.new(0, floor + 1, front)
	-- BallSocket: конус UpperAngle и закрутка — вокруг оси X вложений, ось X смотрит назад, на прицеп
	local sledAtt = Instance.new("Attachment"); sledAtt.Name = "TrailerHitch"
	sledAtt.CFrame = CFrame.fromMatrix(hitchPos, Vector3.zAxis, Vector3.yAxis)
	sledAtt.Parent = base
	local bodyAtt = Instance.new("Attachment"); bodyAtt.Name = "Ring"
	bodyAtt.CFrame = rest:ToObjectSpace(sledAtt.CFrame)
	bodyAtt.Parent = body
	local joint = Instance.new("BallSocketConstraint")
	joint.Name = "TrailerJoint"; joint.Attachment0 = sledAtt; joint.Attachment1 = bodyAtt
	joint.LimitsEnabled = true; joint.UpperAngle = T.Yaw
	joint.TwistLimitsEnabled = true; joint.TwistLowerAngle = -8; joint.TwistUpperAngle = 8
	joint.Restitution = 0; joint.Parent = base
	-- сила сцепления и тормоза (задают клиент водителя или сервер)
	local ga = Instance.new("Attachment"); ga.Name = "GripAtt"; ga.Parent = body
	local grip = Instance.new("VectorForce"); grip.Name = "TrailerGrip"; grip.Attachment0 = ga
	grip.RelativeTo = Enum.ActuatorRelativeTo.World; grip.ApplyAtCenterOfMass = true; grip.Force = Vector3.zero; grip.Parent = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HitchPrompt"; prompt.ActionText = "Hitch"; prompt.ObjectText = "Trailer"
	prompt.KeyboardKeyCode = Enum.KeyCode.T; prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3 -- на E рядом стоит «снять деталь»
	prompt:SetAttribute("Always", true) -- строка видна вместе с подсказкой соседней детали (Interact)
	prompt.HoldDuration = 1; prompt.MaxActivationDistance = 12; prompt.RequiresLineOfSight = false; prompt.Enabled = false
	prompt.Parent = sledAtt
	local r: Rig = { sled = sled, model = m, body = body, joint = joint, grip = grip, sledAtt = sledAtt, bodyAtt = bodyAtt, prompt = prompt, rest = rest }
	local pulling = false
	prompt.Triggered:Connect(function(p: Player)
		if rig ~= r or pulling or base.AssemblyLinearVelocity.Magnitude > 4 then return end
		if hitched(r) then
			-- отцепили руками: прицеп стоит там, где оставили, груз на месте
			setHitched(r, false)
			pcall(function() body:SetNetworkOwner(nil) end)
			Remotes.Notify:FireAllClients(("🔗 %s unhitched the trailer"):format(p.DisplayName), "info")
			return
		end
		if sled:GetAttribute("Broke_Hitch") then
			Remotes.Notify:FireClient(p, "The hitch is worn out. Put a new trailer on", "warn")
			return
		end
		-- подтягиваем к крюку плавно: шарнир на расстоянии дёрнул бы сани
		pulling = true
		prompt.Enabled = false
		body.Anchored = true
		local tw = game:GetService("TweenService"):Create(body, TweenInfo.new(0.7, Enum.EasingStyle.Sine), { CFrame = base.CFrame * rest })
		tw:Play(); tw.Completed:Wait()
		pulling = false
		if rig ~= r or not body.Parent then return end
		placeBehind(r)
		grip.Force = Vector3.zero
		body.Anchored = false
		setHitched(r, true)
		Remotes.Notify:FireAllClients("🔗 Trailer hitched", "good")
	end)
	body.Destroying:Connect(function() if rig == r then teardown() end end)
	rig = r
	setHitched(r, true)
end

local function detach(r: Rig)
	setHitched(r, false)
	pcall(function() r.body:SetNetworkOwner(nil) end)
	SledLook.wear(r.sled, "Hitch", T.HitchWear)
	-- груз из прицепа: закреплённый вылетает реже, незакреплённый чаще
	local spilled = 0
	local bcf, bsize = r.body.CFrame, r.body.Size + Vector3.new(1, 8, 1)
	for _, m in CollectionService:GetTagged("Prop") do
		local h = m:IsA("Model") and m.PrimaryPart
		if h and not m:GetAttribute("Holder") then
			local lp = bcf:PointToObjectSpace(h.Position)
			local inside = math.abs(lp.X) < bsize.X / 2 and lp.Y > -1 and lp.Y < bsize.Y and math.abs(lp.Z) < bsize.Z / 2
			local onTrailer = m:GetAttribute("OnTrailer") == true
			if inside or onTrailer then
				local attached = m:GetAttribute("Attached") == true
				if rng:NextNumber() < (if attached then T.SpillAttached else T.SpillLoose) then
					if attached then
						local w = h:FindFirstChild("PropWeld"); if w then w:Destroy() end
						for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Massless = false end end
						h.CanCollide = true
						m:SetAttribute("Attached", false)
						m:SetAttribute("OnTrailer", nil)
						m.Parent = workspace
					end
					h.AssemblyLinearVelocity = r.body.AssemblyLinearVelocity * 0.6 + Vector3.new(rng:NextNumber(-14, 14), rng:NextNumber(22, 36), rng:NextNumber(-14, 14))
					spilled += 1
				end
			end
		end
	end
	Remotes.Notify:FireAllClients(("🔗 The trailer broke loose!%s %s"):format(if spilled > 0 then (" %d items flew out."):format(spilled) else "",
		if r.sled:GetAttribute("Broke_Hitch") then "The hitch is worn out: you need a new trailer" else "Back up to it and hold T at the hitch"), "warn")
end

---------------------------------------------------------------- события
RunState.SledCrashed.Event:Connect(function(impact: number)
	local r = rig
	if not r or not hitched(r) then return end
	local chance = if impact >= T.DetachAt[2] then T.DetachChance[2] elseif impact >= T.DetachAt[1] then T.DetachChance[1] else 0
	if chance > 0 and rng:NextNumber() < chance then detach(r) end
end)

local function watch(sled: Instance)
	if not sled:IsA("Model") or sled.Name ~= "Sled" then return end
	local function sync()
		if sled:GetAttribute("Slot_Hitch") == "Trailer" then
			task.defer(function()
				if sled.Parent and sled:GetAttribute("Slot_Hitch") == "Trailer" and not (rig and rig.sled == sled and rig.body.Parent) then build(sled) end
			end)
		elseif rig and rig.sled == sled then
			teardown()
		end
	end
	sled:GetAttributeChangedSignal("Slot_Hitch"):Connect(sync)
	-- торнадо отрывает прицеп
	sled:GetAttributeChangedSignal("DropTrailer"):Connect(function()
		local r = rig
		if r and r.sled == sled and hitched(r) and sled:GetAttribute("DropTrailer") then detach(r) end
	end)
	-- сброс саней: прицепленный прицеп едет с ними, отцепленный остаётся там, где стоит
	sled:GetAttributeChangedSignal("Teleported"):Connect(function()
		local r = rig
		if not r or r.sled ~= sled or not hitched(r) then return end
		task.defer(function() if rig == r then placeBehind(r) end end)
	end)
	-- владелец физики прицепа — водитель, как у саней
	sled:GetAttributeChangedSignal("Driver"):Connect(function()
		local r = rig
		if not r or r.sled ~= sled or not hitched(r) then return end
		local uid = sled:GetAttribute("Driver") :: number?
		local p = uid and Players:GetPlayerByUserId(uid)
		pcall(function() r.body:SetNetworkOwner(p) end)
	end)
	sync()
end
for _, s in CollectionService:GetTagged("Sled") do task.spawn(watch, s) end
CollectionService:GetInstanceAddedSignal("Sled"):Connect(watch)

-- без водителя (и отцепленный) прицеп держит сервер: тормоз на склоне, отцепленный катится и встаёт
RunService.Heartbeat:Connect(function()
	local r = rig
	if not r or not r.body.Parent then return end
	local base = r.sled.PrimaryPart
	if not base then return end
	if r.body.Anchored then r.grip.Force = Vector3.zero return end -- у закреплённого масса бесконечна
	if hitched(r) then r.prompt.Enabled = base.AssemblyLinearVelocity.Magnitude < 3 end
	local driverHere = hitched(r) and r.sled:GetAttribute("Driver") ~= nil
	-- закреплённый груз мог отдать физику прицепа тому, кто его бросил (как у саней, см. SledService)
	local owner = if driverHere then Players:GetPlayerByUserId(r.sled:GetAttribute("Driver") :: number) else nil
	pcall(function() if not r.body.Anchored and r.body:GetNetworkOwner() ~= owner then r.body:SetNetworkOwner(owner) end end)
	if driverHere then return end
	local b = r.body
	local v = b.AssemblyLinearVelocity
	local up = b.CFrame.UpVector
	local g = Vector3.new(0, -workspace.Gravity, 0)
	local gSlope = g - up * g:Dot(up)
	local m = b.AssemblyMass
	local right = b.CFrame.RightVector
	if hitched(r) then
		-- сани толкают руками — тормоз прицепа отпущен, как у саней
		r.grip.Force = -(gSlope + v * (if r.sled:GetAttribute("Pushed") then Config.Push.Friction else 4)) * m
	else
		r.grip.Force = -(right * v:Dot(right) * 6 + v * 0.6 + gSlope * 0.8) * m
		-- рядом с крюком — можно прицепить
		r.prompt.Enabled = not b.Anchored and base.AssemblyLinearVelocity.Magnitude < 3 and (r.sledAtt.WorldPosition - r.bodyAtt.WorldPosition).Magnitude < T.HitchRange
		-- сам не возвращается. Остался далеко позади или упал — потерян: крюк свободен для нового
		if (b.Position - base.Position).Magnitude > T.LostFar or b.Position.Y < base.Position.Y - 260 then
			local sled = r.sled
			teardown()
			SledLook.remove(sled, "Hitch")
			Remotes.Notify:FireAllClients("🔗 The trailer is lost far behind", "warn")
		end
	end
end)
