--!strict
-- Дальний план: вершины на горизонте и море облаков под дорогой. Только вид, у каждого игрока свой.
-- Всё едет вместе с камерой: до вершин не доехать. Позади всегда главная вершина, с которой спускаемся,
-- впереди просвет со светом полюса. Куда «вперёд», известно по кольцу, по которому идёт дорога.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local H = Config.Horizon
local peaks = ReplicatedStorage:WaitForChild("Peaks")

local folder = Instance.new("Folder"); folder.Name = "Horizon"; folder.Parent = workspace

-- Кольцо вершин и облака до горизонта (blender/peak_models.py). Каждая из трёх деталей — одна модель на весь круг:
-- отдельные далёкие вершины движок на низком качестве графики прячет, а внутри границ кольца камера всегда.
local SCALE = 20
local parts: {BasePart} = {}
local offsets: {CFrame} = {} -- от точки под камерой на уровне облаков, -Z вдоль дороги
for _, name in {"Rock", "Snow", "Cloud"} do
	local src = peaks:WaitForChild(name, 20)
	if src and src:IsA("MeshPart") then
		local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.one
		p.Color = src.Color; p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.FileMesh; m.MeshId = src.MeshId
		m.Scale = Vector3.one * SCALE; m.Parent = p
		p.Parent = folder
		table.insert(parts, p); table.insert(offsets, CFrame.new(src.Position * SCALE)) -- src стоит так, что уровень облаков на нуле
	end
end

-- клубы: стоят в мире, при движении переставляются вперёд
local GRID, N = 620, 3
local puffs: {{part: BasePart, i: number, j: number}} = {}
for i = -N, N do
	for j = -N, N do
		local p = Instance.new("Part"); p.Name = "Cloud"; p.Shape = Enum.PartType.Ball; p.Size = Vector3.one * 100
		p.Color = Color3.fromRGB(240, 247, 255); p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p
		p.Parent = folder
		table.insert(puffs, {part = p, i = i, j = j})
	end
end

local level: number? = nil
local lastCell = Vector3.new(math.huge, 0, 0)
local lastLevel = math.huge
local cfs = table.create(#parts) :: {CFrame}

RunService.PreRender:Connect(function(dt)
	local cam = workspace.CurrentCamera.CFrame.Position
	local sled = workspace:FindFirstChild("Sled")
	local ref = if sled and sled:IsA("Model") and sled.PrimaryPart then sled.PrimaryPart.Position else cam
	local goal = ref.Y - H.CloudDrop
	if not level or math.abs(goal - level) > 400 then level = goal end
	level = (level :: number) + (goal - (level :: number)) * math.clamp(dt * 0.7, 0, 1)
	local y = level :: number

	local rv = (ref - H.Center) * Vector3.new(1, 0, 1)
	local fwd = if rv.Magnitude > 1 then Vector3.new(-rv.Z, 0, rv.X).Unit else Vector3.new(0, 0, -1)
	local origin = CFrame.lookAlong(Vector3.new(cam.X, y, cam.Z), fwd)
	for i, off in offsets do cfs[i] = origin * off end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)

	local cell = Vector3.new(math.round(cam.X / GRID), 0, math.round(cam.Z / GRID))
	if cell ~= lastCell or math.abs(y - lastLevel) > 2 then
		lastCell, lastLevel = cell, y
		for _, q in puffs do
			local cx, cz = cell.X + q.i, cell.Z + q.j
			local a, b, c = math.noise(cx * 0.73, cz * 0.91, 1.7), math.noise(cx * 0.57, cz * 0.83, 8.1), math.noise(cx * 0.93, cz * 0.61, 4.4)
			local s = 520 + a * 420
			q.part.CFrame = CFrame.new((cx + b * 0.8) * GRID, y - 14 + c * 26, (cz + a * 0.8) * GRID) * CFrame.Angles(0, b * 6, 0)
			;(q.part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh).Scale = Vector3.new(s / 100, 0.9 + c * 0.5, s * 0.75 / 100)
		end
	end
end)
