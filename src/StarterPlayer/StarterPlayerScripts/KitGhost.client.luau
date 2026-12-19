--!strict
-- Сборка саней на старте: пока игрок несёт деталь набора (KitPart), на её месте на санях
-- светится цельный контур этой детали. Видит только тот, кто несёт. Контур — тонкая светящаяся линия
-- по форме полоза или сиденья (Config.Kit), а не рамка на каждой части: рамки накладывались друг на друга.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local K = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).Kit :: any
local player = Players.LocalPlayer
local COLOR = Color3.fromRGB(110, 230, 255)
local THICK = 0.08

local ghost: Model? = nil
local source: Model? = nil
local lines: {BasePart} = {}
local offsets: {CFrame} = {}
local places: {CFrame} = {}

local function clear()
	if ghost then ghost:Destroy() end
	ghost, source = nil, nil
	table.clear(lines); table.clear(offsets); table.clear(places)
end

local function carried(): Model?
	local c = player.Character
	if not c then return nil end
	for _, m in c:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("KitPart") and m:GetAttribute("SlotCF") then return m end
	end
	return nil
end

local function sledBase(): BasePart?
	for _, s in CollectionService:GetTagged("Sled") do
		if s:IsA("Model") and s:IsDescendantOf(workspace) and s.PrimaryPart then return s.PrimaryPart end
	end
	return nil
end

-- линия от p до q в осях Base
local function wire(parent: Instance, p: Vector3, q: Vector3)
	local d = q - p
	if d.Magnitude < 0.01 then return end
	local w = Instance.new("Part")
	w.Shape = Enum.PartType.Cylinder
	w.Size = Vector3.new(d.Magnitude + THICK * 0.6, THICK, THICK)
	w.Material = Enum.Material.Neon
	w.Color = COLOR
	w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
	w.Parent = parent
	lines[#lines + 1] = w
	local side = if math.abs(d.Unit.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	offsets[#lines] = CFrame.fromMatrix((p + q) / 2, d.Unit, side:Cross(d.Unit).Unit)
end

-- боковой контур (z — вдоль саней, y — высота, замкнутый) с двух сторон и перемычки между ними
local function frame(parent: Instance, loop: {Vector2}, x0: number, x1: number, bridges: {number})
	for i, a in loop do
		local b = loop[i % #loop + 1]
		for _, x in {x0, x1} do wire(parent, Vector3.new(x, a.Y, a.X), Vector3.new(x, b.Y, b.X)) end
	end
	for _, i in bridges do
		local a = loop[i]
		wire(parent, Vector3.new(x0, a.Y, a.X), Vector3.new(x1, a.Y, a.X))
	end
end

-- полоз: ровная лента, спереди завиток. Точки — середина ленты (z, y в осях Base), нос гладкой кривой
local function runnerLoop(): ({Vector2}, {number})
	local key = { Vector2.new(13.95, -0.95), Vector2.new(13.1, -1.3), Vector2.new(-9.5, -1.3), Vector2.new(-10.6, -1.1),
		Vector2.new(-11.5, -0.45), Vector2.new(-12, 0.4), Vector2.new(-12.05, 1.3), Vector2.new(-11.7, 2), Vector2.new(-11.1, 2.25) }
	local mid: {Vector2} = { key[1], key[2] }
	for i = 3, #key - 1 do
		local a, b, c, d = if i == 3 then key[3] + Vector2.new(1, 0) else key[i - 1], key[i], key[i + 1], key[math.min(i + 2, #key)]
		for s = 0, 2 do
			local t = s / 3
			mid[#mid + 1] = 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ^ 3)
		end
	end
	mid[#mid + 1] = key[#key]
	local up: {Vector2}, down: {Vector2} = {}, {}
	for i, p in mid do
		local d = (mid[math.min(i + 1, #mid)] - mid[math.max(i - 1, 1)]).Unit
		local n = Vector2.new(d.Y, -d.X) * 0.3
		up[i], down[i] = p + n, p - n
	end
	local loop = table.clone(up)
	for i = #down, 1, -1 do loop[#loop + 1] = down[i] end
	return loop, { 1, #mid, #mid + 1, #loop }
end

local function build(m: Model)
	clear()
	local kd = K.Items[m:GetAttribute("KitPart") :: string]
	if not kd then return end
	local g = Instance.new("Model"); g.Name = "KitGhost"
	if kd.Shape == "Runner" then
		local loop, bridges = runnerLoop()
		frame(g, loop, kd.X - 0.42, kd.X + 0.42, bridges)
	else
		local z = kd.Z
		local loop = { Vector2.new(z - 1.38, 0.36), Vector2.new(z - 1.38, 0.9) }
		if kd.Back then
			for _, p in { Vector2.new(z + 1.02, 0.9), Vector2.new(z + 1.2, 2.32), Vector2.new(z + 1.68, 2.32), Vector2.new(z + 1.5, 0.36) } do loop[#loop + 1] = p end
		else
			loop[#loop + 1] = Vector2.new(z + 1.38, 0.9); loop[#loop + 1] = Vector2.new(z + 1.38, 0.36)
		end
		local all = {}
		for i in loop do all[i] = i end
		frame(g, loop, -1.4, 1.4, all)
	end
	g.Parent = workspace -- локально, другим не видно
	ghost, source = g, m
end

RunService.RenderStepped:Connect(function()
	local m = carried()
	local base = sledBase()
	if not m or not base then
		if ghost then clear() end
		return
	end
	if m ~= source then build(m) end
	if not ghost then return end
	local cf = base.CFrame
	local k = 0.45 * (math.sin(os.clock() * 4) + 1) / 2 -- контур мерцает
	for i, w in lines do
		places[i] = cf * offsets[i]
		w.Transparency = k
	end
	workspace:BulkMoveTo(lines, places, Enum.BulkMoveMode.FireCFrameChanged)
end)
