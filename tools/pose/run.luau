-- Кадры: SHOTS = {{act, скорость, поворот, секунд до кадра, разовое, секунд от его начала, мёртв, взгляд X, Y, вверх}}
local function bone(n, p) local b = { Name = n, CFrame = CFrame.new(p), Transform = CFrame.identity }; b.IsA = function(_, c) return c == "Bone" end return b end
for _, S in SHOTS do
	local list, by = {}, {}
	local skin = { Size = Vector3.new(1, HEIGHT, 1), IsA = function() return false end }
	for _, r in BONES do local b = bone(r[1], Vector3.new(r[3], r[4], r[5])); b.Parent = by[r[2]] or skin; by[r[1]] = b; table.insert(list, b) end
	skin.GetDescendants = function() return list end
	math.randomseed(7)
	local rig = assert(BeastPose.rig(KIND, skin), "нет костей")
	rig.seed = 3; rig.p = 0
	local dt, look = 1 / 60, Vector3.new(S[8] or 0, S[9] or 0, 0)
	local function go(sec, dead) for _ = 1, math.round(sec * 60) do BeastPose.step(rig, dt, { speed = S[2], turn = S[3], act = S[1], dead = dead, look = look, air = S[10] or 0 }) end end
	go(S[4], false)
	if S[5] and S[5] ~= "" then BeastPose.play(rig, S[5]); go(S[6], false) end
	if S[7] then go(S[7], true) end
	local w, out = {}, {}
	for _, b in list do
		local c = (w[b.Parent] or CFrame.new(ROOT0)) * b.CFrame * b.Transform; w[b] = c
		for _, x in { c.p.X, c.p.Y, c.p.Z } do table.insert(out, string.format("%.4f", x)) end
		for _, x in c.r do table.insert(out, string.format("%.4f", x)) end
	end
	print("F " .. table.concat(out, " "))
end
