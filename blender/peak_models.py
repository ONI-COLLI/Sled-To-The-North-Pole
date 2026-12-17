# Дальние горы для горизонта. Запуск: blender --background --python peak_models.py -- Models\Peaks
# Всё кольцо вершин — одна модель: Ring_Rock, Ring_Snow и Ring_Cloud (море облаков). 1 единица = 20 studs в игре (SpecialMesh.Scale).
# Так сделано нарочно: на низком качестве графики движок прячет далёкие детали, а у кольца камера всегда внутри границ,
# и оно видно всегда. Границы у всех трёх одинаковые (R, Z0, Z1), поэтому центр модели известен.
import bpy, sys, os, json, math, random
from mathutils import Vector, noise
out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

# имя: (зерно, высота, растяжение по x и y, острота, вершины (x, y, доля высоты))
PEAKS = {
    "PeakA": (3, 62, 1.0, 0.85, 1.25, [(0, 0, 1)]),
    "PeakB": (11, 48, 1.35, 0.7, 1.1, [(-12, 2, 1), (20, -4, 0.72)]),
    "PeakC": (23, 40, 1.6, 0.65, 1.0, [(0, 0, 0.85), (-30, 3, 0.6), (27, -2, 1)]),
    "Summit": (42, 92, 1.0, 0.95, 1.35, [(0, 0, 1), (17, 9, 0.62), (-20, 4, 0.5)]),
}
COLORS = {"Rock": ("#66707F", "Slate"), "Snow": ("#F3F9FF", "Snow")}
N = 34

def height(seed, hgt, sx, sy, sharp, tops, x, y):
    best = 0
    for tx, ty, k in tops:
        dx, dy = (x - tx) / sx, (y - ty) / sy
        r = math.hypot(dx, dy)
        a = math.atan2(dy, dx)
        # гребни расходятся от вершины лучами
        rib = 1 + 0.2 * math.sin(a * 3 + seed) + 0.12 * math.sin(a * 7 + seed * 2)
        t = max(0, 1 - r / (46 * rib))
        best = max(best, k * hgt * t ** sharp)
    n = noise.fractal(Vector((x * 0.06, y * 0.06, seed)), 1.0, 2.0, 4)
    return best + n * min(best, 18) * 0.35

# вершина, угол от направления дороги (градусы, плюс вправо), расстояние, масштаб, поворот, на сколько низ ниже облаков
RING = [
    ("Summit", 178, 125, 0.85, 20, 6),
    ("PeakA", 142, 135, 0.65, 80, 7.5), ("PeakB", -146, 130, 0.6, 10, 7),
    ("PeakC", 108, 125, 0.55, 160, 7.5), ("PeakA", -110, 130, 0.7, 200, 8.5),
    ("PeakB", 76, 135, 0.55, 300, 8), ("PeakC", -76, 125, 0.55, 40, 8),
    ("PeakA", 46, 140, 0.55, 130, 9.5), ("PeakB", -44, 140, 0.6, 220, 9.5),
    ("PeakC", 21, 150, 0.45, 20, 8.5), ("PeakA", -20, 150, 0.4, 300, 9.5),
]
R, Z0, Z1 = 300, -12, 90
COLORS["Cloud"] = ("#E2EEFA", "SmoothPlastic")
verts = {k: [] for k in COLORS}; tris = {k: [] for k in COLORS}

def tri(role, pts):
    n = len(verts[role]); verts[role] += [tuple(p) for p in pts]; tris[role].append((n, n + 1, n + 2))

for k, (name, ang, dist, scale, turn, low) in enumerate(RING):
    seed, hgt, sx, sy, sharp, tops = PEAKS[name]
    rnd = random.Random(seed + k * 100)
    ext, P = 56, []
    for i in range(N + 1):
        for j in range(N + 1):
            x = (i / N * 2 - 1) * ext * sx + (rnd.uniform(-1, 1) if 0 < i < N else 0)
            y = (j / N * 2 - 1) * ext * sy + (rnd.uniform(-1, 1) if 0 < j < N else 0)
            P.append((x, y, height(seed, hgt, sx, sy, sharp, tops, x, y)))
    a, t0 = math.radians(ang), math.radians(turn)
    # в Studio вперёд это -Z, вправо X; Blender (x, y, z) -> Studio (-x, z, y)
    cx, cy = -math.sin(a) * dist, -math.cos(a) * dist
    W = [((x * math.cos(t0) - y * math.sin(t0)) * scale + cx, (x * math.sin(t0) + y * math.cos(t0)) * scale + cy, z * scale - low) for x, y, z in P]
    for i in range(N):
        for j in range(N):
            q = (i * (N + 1) + j, (i + 1) * (N + 1) + j, (i + 1) * (N + 1) + j + 1, i * (N + 1) + j + 1)
            for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                if max(W[v][2] for v in t) < -1: continue  # под облаками не видно
                v = [Vector(P[m]) for m in t]
                nz = (v[1] - v[0]).cross(v[2] - v[0]).normalized().z
                z = sum(p.z for p in v) / 3
                snow = nz > 0.62 - 0.3 * (z / hgt) + rnd.uniform(-0.07, 0.07)  # снег на пологом и у вершины
                tri("Snow" if snow else "Rock", [W[m] for m in t])

# море облаков: рядом ровное (там клубы ставит Horizon), дальше пологие волны
rings, segs = [0, 20, 40, 55, 70, 85, 100, 115, 130, 150, 175, 205, 245, 299], 72
def cloud(r, a):
    x, y = math.cos(a) * r, math.sin(a) * r
    k = min(max((r - 40) / 40, 0), 1)
    return (x, y, k * (1.1 + 3.2 * noise.noise(Vector((x * 0.045, y * 0.045, 3.3))) + 1.2 * noise.noise(Vector((x * 0.13, y * 0.13, 8.1)))))
for i in range(len(rings) - 1):
    for s in range(segs):
        a, b = s / segs * 2 * math.pi, (s + 1) / segs * 2 * math.pi
        p = [cloud(rings[i], a), cloud(rings[i + 1], a), cloud(rings[i + 1], b), cloud(rings[i], b)]
        tri("Cloud", (p[0], p[1], p[2]))
        if i > 0: tri("Cloud", (p[0], p[2], p[3]))

manifest = {"Ring": {"parts": {}, "bounds": {"R": R, "Z0": Z0, "Z1": Z1}, "studs_per_unit": 20}}
for role, (col, mat) in COLORS.items():
    for sx, sy, z in ((1, 1, Z0), (-1, -1, Z0), (1, -1, Z1), (-1, 1, Z1)):  # крошечные уголки держат границы
        e = 0.02
        tri(role, ((sx * R, sy * R, z), (sx * (R - e), sy * R, z), (sx * R, sy * (R - e), z)))
    me = bpy.data.meshes.new("Ring_" + role); me.from_pydata(verts[role], [], tris[role]); me.update()
    o = bpy.data.objects.new("Ring_" + role, me); bpy.context.collection.objects.link(o)
    mt = bpy.data.materials.new(role); mt.diffuse_color = [int(col[i:i + 2], 16) / 255 for i in (1, 3, 5)] + [1]
    me.materials.append(mt)
    manifest["Ring"]["parts"][o.name] = {"color": col, "material": mat, "tris": len(tris[role])}
    print(o.name, len(tris[role]), "tris")
json.dump({"models": manifest}, open(os.path.join(out, "manifest.json"), "w"), indent=1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(out, "Peaks.blend")))
# снимок для проверки: вид назад, на главную вершину
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); bpy.context.collection.objects.link(cam)
cam.location = (0, 0, 11); cam.rotation_euler = (math.radians(95), 0, 0); cam.data.clip_end = 2000; cam.data.lens = 18
sc = bpy.context.scene; sc.camera = cam; sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "MATERIAL"
sc.render.resolution_x, sc.render.resolution_y = 1500, 600
sc.render.filepath = os.path.abspath(os.path.join(out, "Peaks_preview.png")); bpy.ops.render.render(write_still=True)
