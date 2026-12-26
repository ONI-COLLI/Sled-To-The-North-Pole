--!strict
-- Метки над деталями, которые сорвало с саней (атрибут Torn, ставит PartsService): название, расстояние и обводка,
-- пока деталь не подняли. Видно сквозь снег и деревья, но не дальше RANGE и не дольше LIFE.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Outline = require(ReplicatedStorage.Shared:WaitForChild("Outline"))
local player = Players.LocalPlayer
local LIFE, RANGE = 120, 400
local ORANGE = Color3.fromRGB(255, 176, 60)

type Mark = { gui: BillboardGui, dist: TextLabel, outline: Outline.Outline }
local marks: {[Model]: Mark} = {}

local function titleOf(m: Model): string
	local id, kit = m:GetAttribute("PartId") :: string?, m:GetAttribute("KitPart") :: string?
	local def = id and (Config.Parts :: any)[id]
	if def then return def.Pair or def.Title end
	local k = kit and (Config.Kit.Items :: any)[kit]
	return if k then k.Title else "Sled part"
end

local function text(size: number, y: number, parent: Instance): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, size + 6)
	t.Position = UDim2.fromOffset(0, y)
	t.Font = Enum.Font.BuilderSansBold
	t.TextSize = size
	t.TextColor3 = ORANGE
	t.TextStrokeColor3 = Color3.fromRGB(10, 22, 44)
	t.TextStrokeTransparency = 0.2
	t:SetAttribute("NoSkin", true)
	t.Parent = parent
	return t
end

local function add(m: Model)
	local prim = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
	if not prim then return end
	local g = Instance.new("BillboardGui")
	g.Name = "TornMark"
	g.Adornee = prim
	g.Size = UDim2.fromOffset(220, 54)
	g.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	g.AlwaysOnTop = true
	g.MaxDistance = RANGE
	g.ResetOnSpawn = false
	text(15, 6, g).Text = titleOf(m)
	local d = text(12, 24, g)
	d.TextColor3 = Color3.new(1, 1, 1)
	g.Parent = player:WaitForChild("PlayerGui")
	local o = Outline.new()
	o:set(m)
	marks[m] = { gui = g, dist = d, outline = o }
end

local function drop(m: Model)
	local k = marks[m]
	if not k then return end
	marks[m] = nil
	k.gui:Destroy()
	k.outline:set(nil)
end

while true do
	task.wait(0.25)
	local now = workspace:GetServerTimeNow()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local track = workspace:FindFirstChild("Track")
	if track then
		for _, m in track:GetChildren() do
			local at = m:GetAttribute("Torn") :: number?
			if at and now - at < LIFE and not marks[m :: Model] and m:IsA("Model") and not m:GetAttribute("Carrier") then add(m) end
		end
	end
	for m, k in marks do
		local at = m:GetAttribute("Torn") :: number?
		if not m.Parent or m.Parent ~= track or not at or now - at >= LIFE or m:GetAttribute("Carrier") then drop(m) continue end
		k.dist.Text = if root then ("%d m"):format((m:GetPivot().Position - root.Position).Magnitude) else ""
	end
end
