"""Карта занятых клеток 2x2 studs для расстановки хлама (Clutter.luau).
blender --background --factory-startup --python blender/footprint.py -- <выход.luau>  Система координат — модель в Roblox: x = -x, z = y."""
import bpy, sys, math
out = sys.argv[sys.argv.index("--") + 1]
L = ["--!strict", "-- Создано blender/footprint.py: занятые клетки 2x2 studs под постройками (# — занято, строки идут по Z, символы по X).",
     "return {"]
for f, names in (("Models/Places/Places.blend", None), ("Models/Stops/Stops.blend", ("StopHut", "AbandonedTruck"))):
    bpy.ops.wm.open_mainfile(filepath=f)
    G = {}
    for o in bpy.data.objects:
        n = o.name.split("_")[0]
        if o.type != 'MESH' or (names and n not in names) or n == "Ground" or "_" not in o.name: continue
        me = o.data; me.calc_loop_triangles(); cells = G.setdefault(n, set())
        for t in me.loop_triangles:
            a, b, c = (o.matrix_world @ me.vertices[i].co for i in t.vertices)
            if max(a.z, b.z, c.z) < 0.15 or min(a.z, b.z, c.z) > 6: continue
            k = max(1, math.ceil(max((a - b).length, (a - c).length, (b - c).length)))
            for i in range(k + 1):
                for j in range(k + 1 - i):
                    p = a + (b - a) * (i / k) + (c - a) * (j / k)
                    if 0.15 < p.z < 6: cells.add((math.floor(-p.x / 2), math.floor(p.y / 2)))
    for n, c in sorted(G.items()):
        x0, x1 = min(x for x, _ in c), max(x for x, _ in c); z0, z1 = min(z for _, z in c), max(z for _, z in c)
        L.append(f"\t{n} = {{ X = {x0}, Z = {z0}, Rows = {{")
        for z in range(z0, z1 + 1): L.append('\t\t"' + "".join("#" if (x, z) in c else "." for x in range(x0, x1 + 1)) + '",')
        L.append("\t} },")
L.append("}")
open(out, "w", encoding="utf-8", newline="\n").write("\n".join(L) + "\n")
