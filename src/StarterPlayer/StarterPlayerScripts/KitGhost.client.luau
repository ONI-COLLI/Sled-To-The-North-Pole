--!strict
-- Сборка саней на старте: пока игрок несёт деталь набора (KitPart), на её месте на санях
-- светится контур этой детали. Видит только тот, кто несёт. Место — атрибут SlotCF детали
-- (CFrame её главной части в осях Base, ставит PartsService).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer

local ghost: Model? = nil
local source: Model? = nil
local offsets: {[BasePart]: CFrame} = {}
local lines: {SelectionBox} = {}
local COLOR = Color3.fromRGB(110, 230, 255)

local function clear()
	if ghost then ghost:Destroy() end
	ghost, source = nil, nil
	table.clear(offsets)
	table.clear(lines)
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

local function build(m: Model)
	clear()
	local primary = m.PrimaryPart
	if not primary then return end
	local g = Instance.new("Model"); g.Name = "KitGhost"
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d:Clone()
			for _, x in c:GetChildren() do if not x:IsA("SpecialMesh") then x:Destroy() end end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
			-- сама деталь невидима, видны только рёбра (SelectionBox); Highlight в Play не рисовался
			c.Transparency = 1
			local b = Instance.new("SelectionBox")
			b.Adornee = c
			b.LineThickness = 0.06
			b.Color3 = COLOR
			b.SurfaceColor3 = COLOR
			b.SurfaceTransparency = 0.85
			b.Parent = c
			lines[#lines + 1] = b
			c.Parent = g
			offsets[c] = primary.CFrame:ToObjectSpace(d.CFrame)
		end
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
	local sc = m:GetAttribute("SlotCF") :: CFrame
	local slot = base.CFrame * sc
	for d, off in offsets do d.CFrame = slot * off end
	local k = (math.sin(os.clock() * 4) + 1) / 2 -- контур мерцает
	for _, b in lines do b.Transparency = 0.45 * k end
end)
