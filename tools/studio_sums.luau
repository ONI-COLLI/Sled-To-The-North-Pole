-- Выполнить в Studio через execute_luau (Edit). Печатает для каждого скрипта: путь, длину в байтах, контрольную сумму.
-- Вывод сравнить с `python tools/check_sync.py` (см. README).
local out = {}
for _, svc in {"ServerScriptService", "ServerStorage", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPlayer", "StarterPack"} do
	for _, d in game:GetService(svc):GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			local s, sum = d.Source, 0
			for i = 1, #s do sum = (sum * 31 + string.byte(s, i)) % 4294967296 end
			table.insert(out, ("%s %d %d"):format(d:GetFullName(), #s, sum))
		end
	end
end
table.sort(out)
return table.concat(out, "\n")
