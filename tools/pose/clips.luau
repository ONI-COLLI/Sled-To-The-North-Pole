-- Ролики: CLIPS = {{кадров в секунду, {act, скорость, разовое, секунд, мёртв, вверх}, ...}}; первый шаг прокручивается 1 с заранее
local function bone(n, p) local b = { Name = n, CFrame = CFrame.new(p), Transform = CFrame.identity }; b.IsA = function(_, c) return c == "Bone" end return b end
for ci, C in CLIPS do
	local list, by = {}, {}
	local skin = { Size = Vector3.new(1, HEIGHT, 1), IsA = function() return false end }
	for _, r in BONES do local b = bone(r[1], Vector3.new(r[3], r[4], r[5])); b.Parent = by[r[2]] or skin; by[r[1]] = b; table.insert(list, b) end
	skin.GetDescendants = function() return list end
	math.randomseed(7)
	local rig = assert(BeastPose.rig(KIND, skin), "нет костей"); rig.seed = 3; rig.p = 0
	local sub = 120 // C[1]
	local function step(s) BeastPose.step(rig, 1 / 120, { speed = s[2], turn = 0, act = s[1], dead = s[5], look = Vector3.zero, air = s[6] or 0 }) end
	for _ = 1, 150 do step({ C[2][1], C[2][2], "", 0, false, C[2][6] }) end
	for i = 2, #C do
		local s = C[i]
		if s[3] ~= "" then BeastPose.play(rig, s[3]) end
		for _ = 1, math.round(s[4] * C[1]) do
			for _ = 1, sub do step(s) end
			local w, out = {}, {}
			for _, b in list do
				local c = (w[b.Parent] or CFrame.new()) * b.CFrame * b.Transform; w[b] = c
				for _, x in { c.p.X, c.p.Y, c.p.Z } do table.insert(out, string.format("%.4f", x)) end
				for _, x in c.r do table.insert(out, string.format("%.4f", x)) end
			end
			print("F " .. ci .. " " .. table.concat(out, " "))
		end
	end
end
