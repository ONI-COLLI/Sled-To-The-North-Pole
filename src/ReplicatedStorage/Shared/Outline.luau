--!strict
-- Обводка предмета рёбрами (SelectionBox на каждую видимую деталь).
-- Highlight в этом месте в Play не рисуется, поэтому рёбра.
local Outline = {}
Outline.__index = Outline

local MAX_PARTS = 24
local folder: Folder? = nil
local function home(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "Outlines"
		f.Parent = workspace -- создаётся на клиенте: видит только сам игрок
		folder = f
	end
	return folder :: Folder
end

export type Outline = typeof(setmetatable({} :: {
	color: Color3, thickness: number, target: Instance?, boxes: {SelectionBox},
}, Outline))

function Outline.new(color: Color3?, thickness: number?): Outline
	return setmetatable({
		color = color or Color3.new(1, 1, 1),
		thickness = thickness or 0.05,
		target = nil :: Instance?,
		boxes = {} :: {SelectionBox},
	}, Outline)
end

function Outline.set(self: Outline, target: Instance?)
	if self.target == target then return end
	self.target = target
	for _, b in self.boxes do b:Destroy() end
	table.clear(self.boxes)
	if not target then return end
	local parts: {Instance} = {}
	if target:IsA("BasePart") and target.Transparency < 0.95 then table.insert(parts, target) end
	for _, d in target:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			table.insert(parts, d)
			if #parts > MAX_PARTS then break end
		end
	end
	-- слишком много деталей: одна рамка на весь предмет
	if #parts > MAX_PARTS and (target:IsA("Model") or target:IsA("BasePart")) then parts = {target} end
	for _, p in parts do
		local b = Instance.new("SelectionBox")
		b.LineThickness = self.thickness
		b.Color3 = self.color
		b.SurfaceTransparency = 1
		b.Adornee = p :: any
		b.Parent = home()
		table.insert(self.boxes, b)
	end
end

return Outline
