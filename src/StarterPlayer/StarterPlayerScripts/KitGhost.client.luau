--!strict
-- Сборка саней на старте: пока игрок несёт деталь набора (KitPart), на её месте на санях
-- светится силуэт этой детали. Видит только тот, кто несёт. Место — атрибут SlotCF детали
-- (CFrame её главной части в осях Base, ставит PartsService).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer

local ghost: Model? = nil
local source: Model? = nil
local offsets: {[BasePart]: CFrame} = {}
local light: Highlight? = nil

local function clear()
	if ghost then ghost:Destroy() end
	ghost, source, light = nil, nil, nil
	table.clear(offsets)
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
			c.Material = Enum.Material.Neon -- на белом снегу бледный силуэт не видно
			c.Color = Color3.fromRGB(90, 210, 255)
			c.Transparency = 0.35
			c.Parent = g
			offsets[c] = primary.CFrame:ToObjectSpace(d.CFrame)
		end
	end
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromRGB(120, 220, 255)
	h.OutlineColor = Color3.fromRGB(255, 255, 255)
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = g
	g.Parent = workspace -- локально, другим не видно; под камерой Highlight не рисуется
	ghost, source, light = g, m, h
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
	if light then
		local k = (math.sin(os.clock() * 4) + 1) / 2 -- силуэт мерцает
		light.FillTransparency = 0.35 + 0.35 * k
		light.OutlineTransparency = 0.1 * k
	end
end)
