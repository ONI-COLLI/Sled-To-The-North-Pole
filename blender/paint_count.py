"""Счёт треугольников без покраски: blender --background --python blender/paint_count.py -- скрипт Модель,Модель"""
import sys, os, importlib, collections; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); A = sys.argv[sys.argv.index("--") + 1:]; m = importlib.import_module(A[0])
import paintkit as pk
if hasattr(m, "soften"): m.soften()
for n in A[1].split(","):
    m.ALL[n](); c = collections.Counter(); a = collections.Counter()
    for p in pk.ITEMS[n]["parts"]: q = p["kind"] + str(tuple(int(v * 255) for v in p["color"])); c[q] += sum(len(f.verts) - 2 for f in p["bm"].faces); a[q] += sum(f.calc_area() for f in p["bm"].faces)
    print("COUNT", n, sum(c.values()), [(k, v, round(a[k])) for k, v in c.most_common(7)])
