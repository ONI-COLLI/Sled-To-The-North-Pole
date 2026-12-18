-- Детали корпуса саней поверх мешей скина. Запускать в Studio (Edit) из командной строки.
-- Добавляет в каждую модель ServerStorage.Models.Sled.Sleigh<Skin> около 213 Part с атрибутом Detail:
-- изогнутые борта с поручнем и завитком, передний щиток, фонари, бубенцы, подкосы, полосы, заклёпки, снежинку.
-- Имена деталей — <Skin>Body / <Skin>Trim / <Skin>Frame / <Skin>Lamp: их красит SledLook так же, как меши.
-- Повторный запуск сначала удаляет прежние детали. Координаты — относительно опоры модели (= Base саней).
local store = game.ServerStorage.Models.Sled
local RGB = Color3.fromRGB
local M = Enum.Material
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball

local function detail(model: Model): number
	for _, c in model:GetChildren() do if c:GetAttribute("Detail") then c:Destroy() end end
	local piv = model:GetPivot()
	local skin
	for _, c in model:GetChildren() do
		local s, r = string.match(c.Name, "^(%u%l+)(%u%l+)$")
		if r == "Body" then skin = s end
	end
	if not skin then return 0 end
	local function look(role) local p = model:FindFirstChild(skin .. role) return p.Color, p.Material end
	local n = 0
	local function add(name, size, cf, color, mat, shape)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = piv * cf; p.Color = color; p.Material = mat
		p.Shape = shape or Enum.PartType.Block; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.CastShadow = size.Magnitude > 1.5
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p:SetAttribute("Detail", true); p.Parent = model; n += 1
		return p
	end
	local function role(r, size, cf, shape) local c, m = look(r) return add(skin .. r, size, cf, c, m, shape) end
	local function tube(r, a, b, d)
		return role(r, Vector3.new((b - a).Magnitude + d * 0.3, d, d), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0), CYL)
	end
	local function ball(r, p, d) return role(r, Vector3.one * d, CFrame.new(p), BALL) end
	local gold, goldM = RGB(255, 200, 60), M.Metal

	for _, sx in {-1, 1} do
		-- борт: высокий сзади, плавно спускается к передку; по верху поручень
		local prof = {{9.0, 3.75}, {7.4, 3.15}, {5.4, 2.6}, {3.0, 2.25}, {0.4, 2.1}, {-2.4, 2.15}, {-4.4, 2.4}, {-5.6, 2.8}}
		local x = sx * 2.95
		for i = 1, #prof - 1 do
			local a = Vector3.new(x, prof[i][2], prof[i][1]); local b = Vector3.new(x, prof[i + 1][2], prof[i + 1][1])
			local H = math.max(a.Y, b.Y) - 1.15
			role("Body", Vector3.new(0.16, H, (b - a).Magnitude + 0.05), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -H / 2, 0))
			tube("Trim", a + Vector3.new(0, 0.1, 0), b + Vector3.new(0, 0.1, 0), 0.3)
			ball("Trim", a + Vector3.new(0, 0.1, 0), 0.3)
		end
		-- завиток поручня сзади: спираль
		local cy, cz = 3.5, 9.42
		local a0 = math.atan2(3.85 - cy, 9.0 - cz)
		local prev
		for i = 0, 11 do
			local t = i / 11; local ang = a0 - t * math.pi * 2.4; local r = 0.55 * (1 - 0.72 * t)
			local p = Vector3.new(x, cy + math.sin(ang) * r, cz + math.cos(ang) * r)
			if prev then tube("Trim", prev, p, 0.26 - 0.08 * t) end
			prev = p
		end
		ball("Trim", prev, 0.36)
		ball("Trim", Vector3.new(x, 2.9, -5.6), 0.44)
		-- полосы и заклёпки по борту
		local xo = sx * 3.17
		role("Trim", Vector3.new(0.05, 0.09, 13.6), CFrame.new(xo, 1.42, 1.2))
		role("Trim", Vector3.new(0.05, 0.05, 13.6), CFrame.new(xo, 1.28, 1.2))
		for z = -5, 8, 1.3 do role("Frame", Vector3.one * 0.14, CFrame.new(xo, 0.6, z), BALL) end
		-- снежинка
		local e = CFrame.new(xo, 0.98, 3.0)
		for k = 0, 2 do role("Trim", Vector3.new(0.05, 0.07, 0.78), e * CFrame.Angles(math.rad(60 * k), 0, 0)) end
		role("Trim", Vector3.one * 0.2, e, BALL)
		for k = 0, 5 do role("Trim", Vector3.one * 0.1, e * CFrame.Angles(math.rad(60 * k), 0, 0) * CFrame.new(0, 0, 0.39), BALL) end
		-- бубенцы на ремне
		add("Strap", Vector3.new(0.05, 0.14, 6.2), CFrame.new(xo, 1.66, -0.6), RGB(70, 42, 26), M.Fabric)
		for z = -3.4, 2.2, 0.8 do
			add("Bell", Vector3.one * 0.3, CFrame.new(sx * 3.26, 1.56, z), gold, goldM, BALL)
			add("BellSlit", Vector3.new(0.04, 0.04, 0.2), CFrame.new(sx * 3.4, 1.5, z), RGB(60, 40, 10), M.Metal)
		end
		-- подкосы от полозьев к кузову
		for _, z in {-6, 0, 6} do
			for _, dz in {-1.5, 1.5} do tube("Frame", Vector3.new(sx * 2.6, -1.05, z), Vector3.new(sx * 2.6, -0.42, z + dz), 0.2) end
			ball("Frame", Vector3.new(sx * 2.6, -1.05, z), 0.34)
		end
		-- фонарь на стойке у передка
		local f = CFrame.new(sx * 2.75, 2.9, -5.1)
		role("Frame", Vector3.new(0.9, 0.16, 0.16), f * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, 0, math.pi / 2), CYL)
		role("Frame", Vector3.new(0.56, 0.08, 0.56), f * CFrame.new(0, 0.82, 0))
		role("Lamp", Vector3.new(0.4, 0.52, 0.4), f * CFrame.new(0, 1.12, 0))
		for _, cx in {-0.22, 0.22} do for _, cz2 in {-0.22, 0.22} do role("Frame", Vector3.new(0.06, 0.56, 0.06), f * CFrame.new(cx, 1.12, cz2)) end end
		role("Frame", Vector3.new(0.6, 0.1, 0.6), f * CFrame.new(0, 1.43, 0))
		role("Frame", Vector3.new(0.38, 0.12, 0.38), f * CFrame.new(0, 1.54, 0))
		role("Trim", Vector3.one * 0.2, f * CFrame.new(0, 1.68, 0), BALL)
	end
	-- передний щиток: невысокий завиток над капотом (не выше 3.2: не закрывает вид водителю)
	local dash = {{-5.6, 2.82}, {-6.7, 3.1}, {-7.8, 3.2}, {-8.7, 3.05}, {-9.3, 2.7}}
	for i = 1, #dash - 1 do
		local a = Vector3.new(0, dash[i][2], dash[i][1]); local b = Vector3.new(0, dash[i + 1][2], dash[i + 1][1])
		role("Body", Vector3.new(5.9, 0.16, (b - a).Magnitude + 0.06), CFrame.lookAt((a + b) / 2, b))
		for _, sx in {-1, 1} do local o = Vector3.new(sx * 2.95, 0.06, 0); tube("Trim", a + o, b + o, 0.26) end
	end
	role("Trim", Vector3.new(6.2, 0.42, 0.42), CFrame.new(0, 2.62, -9.36), CYL)
	for _, sx in {-1, 1} do ball("Trim", Vector3.new(sx * 3.1, 2.62, -9.36), 0.56) end
	-- валик по верху спинки и щели между досками пола
	role("Trim", Vector3.new(6.3, 0.44, 0.44), CFrame.new(0, 3.95, 8.7), CYL)
	local dc, dm = model.DarkWood.Color, model.DarkWood.Material
	for z = -5.2, 8.2, 0.9 do add("DarkWood", Vector3.new(5.4, 0.03, 0.05), CFrame.new(0, 0.42, z), Color3.new(dc.R * 0.6, dc.G * 0.6, dc.B * 0.6), dm) end
	return n
end

for _, m in store:GetChildren() do
	if m:IsA("Model") and string.match(m.Name, "^Sleigh") and m.Name ~= "SleighBroken" then print(m.Name, detail(m)) end
end
