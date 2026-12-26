--!strict
-- Звери-декорации у дороги (тег Critter: олень, заяц): стоят на месте, но живые —
-- голова оглядывается, олень пасётся, заяц прислушивается. Детали головы — «Материал-Head».
-- Точка шеи — из AnimalRig; начало координат модели (WorldPivot) — как в Blender, так ставит импорт.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalRig = require(ReplicatedStorage.Shared.AnimalRig)

local NEAR = 140 -- дальше не шевелим: не видно
type Critter = { model: Model, kind: string, parts: {{part: BasePart, rel: CFrame}}, neck: CFrame,
	look: number, lookTo: number, nextAt: number, seed: number }
local list: {[Model]: Critter} = {}
local rels: {[BasePart]: CFrame} = setmetatable({}, {__mode = "k"}) :: any -- место детали у шеи: снимаем один раз, пока её не повернули

local function add(m: Instance)
	if not m:IsA("Model") or list[m] or m:GetAttribute("Live") then return end -- на костях: BeastFX
	local pv = AnimalRig.PIVOTS[m.Name]
	if not (pv and pv.Head) then return end
	local neck = m:GetPivot() * CFrame.new(pv.Head.at * m:GetScale())
	local parts: {{part: BasePart, rel: CFrame}} = {}
	local function head(d: Instance)
		if not (d:IsA("BasePart") and string.match(d.Name, "%-Head$")) then return end
		for _, p in parts do if p.part == d then return end end
		local rel = rels[d] or neck:ToObjectSpace(d.CFrame)
		rels[d] = rel
		table.insert(parts, { part = d, rel = rel })
	end
	for _, d in m:GetDescendants() do head(d) end
	-- детали приходят к игроку позже самой модели (стриминг) и вдали уходят снова
	m.DescendantAdded:Connect(head)
	m.DescendantRemoving:Connect(function(d)
		for i, p in parts do if p.part == d then table.remove(parts, i); break end end
	end)
	list[m] = { model = m, kind = m.Name, parts = parts, neck = neck, look = 0, lookTo = 0, nextAt = 0, seed = math.random() * 10 }
end
CollectionService:GetInstanceAddedSignal("Critter"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Critter"):Connect(function(m) list[m :: any] = nil end)
for _, m in CollectionService:GetTagged("Critter") do task.spawn(add, m) end

RunService.PreRender:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	local eye = cam.CFrame.Position
	for m, c in list do
		if not m.Parent then list[m] = nil; continue end
		if (c.neck.Position - eye).Magnitude > NEAR then continue end
		if now > c.nextAt then -- новый взгляд: заяц дёргается быстро, олень плавно
			c.nextAt = now + (if c.kind == "Hare" then 0.6 + math.random() * 1.6 else 2 + math.random() * 3)
			c.lookTo = (math.random() * 2 - 1) * (if c.kind == "Hare" then 30 else 45)
		end
		c.look += (c.lookTo - c.look) * math.min(1, dt * (if c.kind == "Hare" then 10 else 2.5))
		local pitch
		if c.kind == "Deer" then -- то пасётся, то поднимает голову
			pitch = -40 * math.clamp(math.sin(now * 0.35 + c.seed) * 2, 0, 1)
		else -- заяц: кивает носом и прислушивается
			pitch = 6 * math.max(0, math.sin(now * 3 + c.seed)) ^ 3
		end
		local cf = c.neck * AnimalRig.angles(pitch, c.look, 0)
		for _, p in c.parts do p.part.CFrame = cf * p.rel end
	end
end)
