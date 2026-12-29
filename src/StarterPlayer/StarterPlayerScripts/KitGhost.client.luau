--!strict
-- Пока игрок несёт деталь саней, на месте, куда она встанет (SlotCF ставит PartsService), на санях
-- светится контур этой детали. Видит только тот, кто несёт. Контур — одна обводка по форме самой модели:
-- почти прозрачная копия детали в руках и один Highlight на неё.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local COLOR = Color3.fromRGB(0, 150, 255)

local ghost: Model? = nil
local line: Highlight? = nil
local source: Model? = nil
local placeOf: any = nil -- место, по которому собран контур: пока деталь несут, оно может смениться
local function spotOf(m: Model): any return m:GetAttribute("SlotCF") or m:GetAttribute("GhostName") end
local parts: {BasePart} = {}
local offsets: {CFrame} = {} -- в осях Base
local places: {CFrame} = {}

local function clear()
	if ghost then ghost:Destroy() end
	ghost, line, source = nil, nil, nil
	table.clear(parts); table.clear(offsets); table.clear(places)
end

local function carried(): Model?
	local c = player.Character
	if not c then return nil end
	for _, m in c:GetChildren() do
		if m:IsA("Model") and (m:GetAttribute("KitPart") or m:GetAttribute("PartId")) and (m:GetAttribute("SlotCF") or m:GetAttribute("GhostName")) and m.PrimaryPart and not m:GetAttribute("Flying") and not m:GetAttribute("Why") then return m end
	end
	return nil
end

local function sledBase(): BasePart?
	for _, s in CollectionService:GetTagged("Sled") do
		if s:IsA("Model") and s:IsDescendantOf(workspace) and s.PrimaryPart then return s.PrimaryPart end
	end
	return nil
end

local function build(m: Model)
	clear()
	local slot = (m:GetAttribute("SlotCF") :: CFrame?) or CFrame.identity
	local main = (m.PrimaryPart :: BasePart).CFrame
	-- тент и колёса носят свёрнутыми: показываем, какими они станут (их вид уже стоит в осях Base)
	local look: Model = m
	local name = m:GetAttribute("GhostName") :: string?
	if name then
		local f = game:GetService("ReplicatedStorage"):FindFirstChild("GhostModels")
		local full = f and f:FindFirstChild(name)
		if full and full:IsA("Model") then look = full; main = CFrame.identity end
	end
	local g = Instance.new("Model"); g.Name = "KitGhost"
	for _, d in look:GetDescendants() do
		if not d:IsA("BasePart") or d.Transparency >= 1 then continue end
		local c = d:Clone()
		c:ClearAllChildren() -- без креплений и подсказок
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
		-- Highlight не обводит прозрачные детали, кроме стеклянных: стекло почти не видно, а контур есть
		c.Material = Enum.Material.Glass; c.Transparency = 0.98; c.Color = COLOR
		if c:IsA("MeshPart") then c.TextureID = "" end
		c.Parent = g
		parts[#parts + 1] = c
		offsets[#parts] = slot * main:ToObjectSpace(d.CFrame)
	end
	local h = Instance.new("Highlight")
	h.FillColor = COLOR; h.OutlineColor = COLOR
	h.FillTransparency = 0.8
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- место под деталь видно и через борт
	h.Adornee = g
	h.Parent = g
	g.Parent = workspace -- локально, другим не видно
	ghost, line, source, placeOf = g, h, m, spotOf(m)
end

RunService.RenderStepped:Connect(function()
	local m = carried()
	local base = sledBase()
	if not m or not base then
		if ghost then clear() end
		return
	end
	if m ~= source or spotOf(m) ~= placeOf then build(m) end
	local h = line
	if not h then return end
	local cf = base.CFrame
	for i in parts do places[i] = cf * offsets[i] end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	local k = (math.sin(os.clock() * 4) + 1) / 2 -- контур мерцает
	h.OutlineTransparency = 0.3 * k
	h.FillTransparency = 0.78 + 0.14 * k
end)
