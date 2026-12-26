-- Кусочек Roblox для запуска BeastPose без Studio: Vector3, CFrame, Bone. Склеивает blender/live_view.py
local V = {}; V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) elseif k == "Unit" then return v / math.max(v.Magnitude, 1e-9) end return V[k] end
local Vector3 = {}
function Vector3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V.__div = function(a, b) if type(b) == "number" then return Vector3.new(a.X / b, a.Y / b, a.Z / b) end return Vector3.new(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
function V.Lerp(a, b, t) return a + (b - a) * t end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
Vector3.zero = Vector3.new(); Vector3.one = Vector3.new(1, 1, 1); Vector3.xAxis = Vector3.new(1); Vector3.yAxis = Vector3.new(0, 1); Vector3.zAxis = Vector3.new(0, 0, 1)
local CFrame, M = {}, {}
local function mk(p, r) return setmetatable({ p = p, r = r }, M) end
M.__index = function(c, k)
	if k == "Position" then return c.p elseif k == "Rotation" then return mk(Vector3.new(), c.r) elseif k == "LookVector" then return Vector3.new(-c.r[3], -c.r[6], -c.r[9]) end
	return M[k]
end
local function ap(r, v) return Vector3.new(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function mm(a, b) local o = {} for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j] end end return o end
M.__mul = function(a, b) if getmetatable(b) == V then return a.p + ap(a.r, b) end return mk(a.p + ap(a.r, b.p), mm(a.r, b.r)) end
function M.Inverse(c) local r = c.r; local t = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }; return mk(-ap(t, c.p), t) end
function M.PointToObjectSpace(c, v) return c:Inverse() * v end
function M.ToOrientation(c) local r = c.r; return math.asin(math.clamp(-r[6], -1, 1)), math.atan2(r[3], r[9]), math.atan2(r[4], r[5]) end
local function q(r) -- матрица -> кватернион
	local t = r[1] + r[5] + r[9]
	if t > 0 then local s = math.sqrt(t + 1) * 2; return { (r[8] - r[6]) / s, (r[3] - r[7]) / s, (r[4] - r[2]) / s, s / 4 }
	elseif r[1] > r[5] and r[1] > r[9] then local s = math.sqrt(1 + r[1] - r[5] - r[9]) * 2; return { s / 4, (r[2] + r[4]) / s, (r[3] + r[7]) / s, (r[8] - r[6]) / s }
	elseif r[5] > r[9] then local s = math.sqrt(1 + r[5] - r[1] - r[9]) * 2; return { (r[2] + r[4]) / s, s / 4, (r[6] + r[8]) / s, (r[3] - r[7]) / s }
	else local s = math.sqrt(1 + r[9] - r[1] - r[5]) * 2; return { (r[3] + r[7]) / s, (r[6] + r[8]) / s, s / 4, (r[4] - r[2]) / s } end
end
function M.Lerp(a, b, t)
	local x, y = q(a.r), q(b.r); local d = 0 for i = 1, 4 do d += x[i] * y[i] end
	local n, l = {}, 0 for i = 1, 4 do n[i] = x[i] * (1 - t) + y[i] * t * (if d < 0 then -1 else 1); l += n[i] ^ 2 end
	l = math.sqrt(l); local X, Y, Z, W = n[1] / l, n[2] / l, n[3] / l, n[4] / l
	return mk(a.p:Lerp(b.p, t), { 1 - 2 * (Y * Y + Z * Z), 2 * (X * Y - Z * W), 2 * (X * Z + Y * W), 2 * (X * Y + Z * W), 1 - 2 * (X * X + Z * Z), 2 * (Y * Z - X * W), 2 * (X * Z - Y * W), 2 * (Y * Z + X * W), 1 - 2 * (X * X + Y * Y) })
end
local I = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
function CFrame.new(x, y, z) if type(x) == "table" then return mk(x, I) end return mk(Vector3.new(x, y, z), I) end
local function X(a) local c, s = math.cos(a), math.sin(a); return { 1, 0, 0, 0, c, -s, 0, s, c } end
local function Y(a) local c, s = math.cos(a), math.sin(a); return { c, 0, s, 0, 1, 0, -s, 0, c } end
local function Z(a) local c, s = math.cos(a), math.sin(a); return { c, -s, 0, s, c, 0, 0, 0, 1 } end
function CFrame.Angles(x, y, z) return mk(Vector3.new(), mm(mm(X(x), Y(y)), Z(z))) end
function CFrame.fromOrientation(x, y, z) return mk(Vector3.new(), mm(mm(Y(y), X(x)), Z(z))) end
CFrame.identity = CFrame.new(0, 0, 0)
