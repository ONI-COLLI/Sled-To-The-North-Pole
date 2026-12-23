--!strict
-- Обводка предмета одним контуром по силуэту: один Highlight на весь предмет, а не рамка на каждую деталь.
-- Невидимые детали (физика под моделью) Highlight не обводит сам.
local Outline = {}
Outline.__index = Outline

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
	color: Color3, fill: number, target: Instance?, line: Highlight?,
}, Outline))

-- fill — прозрачность заливки: 1 — только контур; меньше — предмет ещё и подсвечен (тот, на который смотрят)
function Outline.new(color: Color3?, fill: number?): Outline
	return setmetatable({
		color = color or Color3.fromRGB(255, 176, 0), -- белый на снегу не виден
		fill = fill or 1,
		target = nil :: Instance?,
		line = nil :: Highlight?,
	}, Outline)
end

function Outline.set(self: Outline, target: Instance?)
	if self.target == target then return end
	self.target = target
	if self.line then self.line:Destroy(); self.line = nil end
	if not target or not (target:IsA("Model") or target:IsA("BasePart")) then return end
	local h = Instance.new("Highlight")
	-- большого зверя целиком не заливаем: только контур
	h.FillTransparency = if target and target:IsA("Model") and target:GetExtentsSize().Y > 9 then 1 else self.fill
	h.FillColor = self.color
	h.OutlineColor = self.color
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded -- сквозь стены и сани не светится
	h.Adornee = target
	h.Parent = home()
	self.line = h
end

return Outline
