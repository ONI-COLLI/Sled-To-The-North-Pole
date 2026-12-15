# Модели лобби (раздел 2). Запуск: blender --background --python lobby_models.py -- Models\Lobby [render]
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# ================================================================ 1. Домик у старта
def lodge():
    m = "StartLodge"
    W, D, H = 24.0, 18.0, 10.6          # ширина (X), глубина (Y), высота стен
    put(m, "Stone", box(W + 1.2, D + 1.2, 0.9, 0.15), (0, 0, 0.45))
    r = 0.55
    z0 = 0.9 + r
    k = 0
    while z0 + k * 1.04 < H:
        z = z0 + k * 1.04
        for sy in (-1, 1):   # передняя и задняя стены (вдоль X)
            put(m, "Wood", cyl(r, W + 1.8, 10, bevel=0.12), (0, sy * D / 2, z), (0, math.pi / 2, 0), smooth=True)
        for sx in (-1, 1):   # боковые (вдоль Y), со сдвигом — «в замок»
            put(m, "Wood", cyl(r, D + 1.8, 10, bevel=0.12), (sx * W / 2, 0, z + 0.52), (math.pi / 2, 0, 0), smooth=True)
        k += 1
    top = z0 + k * 1.04 - 0.3
    # фронтоны
    rise = 6.4
    for sx in (-1, 1):
        g = prism(gable(D / 2 + 0.3, rise + 0.6, D / 2 + 1.6), 0.7)
        put(m, "Wood", g, (sx * (W / 2 + 0.1), 0, top), (0, 0, math.pi / 2))
        # круглое окошко на фронтоне
        put(m, "Window", cyl(1.1, 0.3, 14), (sx * (W / 2 + 0.5), 0, top + 2.6), (0, math.pi / 2, 0))
        put(m, "LightWood", torus(1.2, 0.22, 16, 6), (sx * (W / 2 + 0.6), 0, top + 2.6), (0, math.pi / 2, 0), smooth=True)
    # крыша
    over = 1.6
    half = D / 2 + over
    ang = math.atan2(rise + 0.6, half)
    slope = math.hypot(half, rise + 0.6)
    for sy in (-1, 1):
        cy, cz = sy * half / 2, top + rise + 0.6 - (rise + 0.6) / 2
        nrm = Vector((0, sy * math.sin(ang), math.cos(ang)))
        rot = (sy * -ang, 0, 0)
        up = Vector((0, -sy * math.cos(ang), math.sin(ang)))
        L, c = ridge_span(slope, ang, 0.6, slope / 2)
        put(m, "RoofRed", box(W + 3.2, L, 0.6, 0.12), Vector((0, cy, cz)) + nrm * 0.3 + up * c, rot)
        L, c = ridge_span(slope, ang, 1.35, (slope + 0.3) / 2)
        put(m, "Snow", snowslab(W + 3.6, L, 0.8, seed=sy * 3.1), Vector((0, cy, cz)) + nrm * 0.95 + up * c, rot, smooth=True)
    rz = top + rise + 0.6 + 1.15 / math.cos(ang)
    put(m, "Snow", tube([(-(W / 2 + 1.8), 0, rz), (W / 2 + 1.8, 0, rz)], 0.7, 10), smooth=True)
    # труба
    put(m, "Stone", box(2.4, 2.4, 7.5, 0.15), (7, 3.5, top + 5.5))
    put(m, "Stone", box(2.9, 2.9, 0.5, 0.1), (7, 3.5, top + 9.4))
    put(m, "Snow", snowcap(3.0, 3.0, 0.7, 1.7), (7, 3.5, top + 9.65), smooth=True)
    # дверь, венок, фонарь
    fy = -D / 2 - r
    put(m, "DarkWood", box(3.6, 0.5, 6.4, 0.1), (0, fy - 0.1, 0.9 + 3.2))
    for x in (-1.25, 0, 1.25):
        put(m, "Wood", box(1.0, 0.2, 6.0, 0.05), (x, fy - 0.42, 0.9 + 3.2))
    for sx in (-1, 1):
        put(m, "LightWood", box(0.5, 0.7, 6.9, 0.08), (sx * 2.05, fy - 0.15, 0.9 + 3.45))
    put(m, "LightWood", box(4.6, 0.7, 0.5, 0.08), (0, fy - 0.15, 0.9 + 6.65))
    put(m, "Gold", sphere(0.22, 10, 6), (1.2, fy - 0.65, 0.9 + 3.0), smooth=True)
    put(m, "Needles", torus(0.95, 0.3, 18, 8), (0, fy - 0.7, 0.9 + 4.9), (math.pi / 2, 0, 0), smooth=True)
    put(m, "Red", box(0.7, 0.25, 0.5, 0.08), (0, fy - 1.0, 0.9 + 4.0))
    put(m, "Gold", box(0.7, 0.7, 1.0, 0.08), (3.0, fy - 1.0, 0.9 + 6.0))
    put(m, "Window", box(0.5, 0.5, 0.8, 0.05), (3.0, fy - 1.0, 0.9 + 6.0))
    # окна
    for sx in (-1, 1):
        x = sx * 7.2
        put(m, "Window", box(3.4, 0.3, 2.8), (x, fy - 0.1, 5.6))
        for dz in (-1.55, 1.55):
            put(m, "LightWood", box(4.2, 0.6, 0.4, 0.06), (x, fy - 0.25, 5.6 + dz))
        for dx in (-1.9, 0, 1.9):
            put(m, "LightWood", box(0.4 if dx else 0.22, 0.6, 3.1, 0.06), (x + dx, fy - 0.25, 5.6))
        put(m, "LightWood", box(3.4, 0.6, 0.22), (x, fy - 0.25, 5.6))
        put(m, "Snow", snowcap(4.4, 1.0, 0.4, sx * 2.0), (x, fy - 0.45, 5.6 - 1.75), smooth=True)
    # крыльцо
    put(m, "DarkWood", box(7.0, 3.2, 0.6, 0.08), (0, fy - 1.9, 0.6))
    put(m, "DarkWood", box(7.0, 1.6, 0.3, 0.08), (0, fy - 4.0, 0.15))
    put(m, "Snow", snowcap(2.2, 1.6, 0.4, 4.0), (-2.6, fy - 2.3, 0.9), smooth=True)
    TARGET[m] = (W + 3.6, D + 5, 20)
    NOTES[m] = "Домик у старта. Окна и фонарь — Neon."

# ================================================================ 2. Забор (секция 12 studs, ставится цепочкой)
def fence():
    m = "Fence"
    L = 12.0
    for sx in (-1, 1):
        put(m, "Wood", cyl(0.42, 4.4, 10, bevel=0.08), (sx * L / 2, 0, 2.2), smooth=True)
        put(m, "Snow", snowcap(1.2, 1.2, 0.5, sx), (sx * L / 2, 0, 4.4), smooth=True)
    for z in (1.4, 3.0):
        put(m, "Wood", box(L, 0.35, 0.55, 0.08), (0, 0.35, z))
    put(m, "Snow", snowslab(L, 0.7, 0.35, 5.0), (0, 0.35, 3.45), smooth=True)
    n = 8
    for i in range(n):
        x = -L / 2 + (i + 0.5) * L / n
        h = 3.6 + (0.15 if i % 2 else 0)
        put(m, "LightWood", box(0.75, 0.22, h, 0.06), (x, 0.05, h / 2 + 0.1))
        put(m, "LightWood", cyl(0.53, 0.5, 4, r2=0.02), (x, 0.05, h + 0.35), (0, 0, math.pi / 4))
    TARGET[m] = (L + 1, 1.2, 5)
    NOTES[m] = "Секция забора 12 studs: ставь цепочкой с шагом 12."

# ================================================================ 3. Флажки (гирлянда на двух столбах)
def bunting():
    m = "Bunting"
    span, top, sag = 20.0, 11.5, 2.4
    for sx in (-1, 1):
        put(m, "Wood", cyl(0.38, top + 0.5, 10, bevel=0.06), (sx * span / 2, 0, (top + 0.5) / 2), smooth=True)
        put(m, "Snow", snowcap(1.1, 1.1, 0.5, sx * 2), (sx * span / 2, 0, top + 0.5), smooth=True)
        put(m, "Red", sphere(0.42, 10, 6), (sx * span / 2, 0, top + 1.1), smooth=True)
    def rope_z(x):
        t = x / (span / 2)
        return top - sag * (1 - t * t)
    pts = [(x, 0, rope_z(x)) for x in [-span / 2 + span * i / 24 for i in range(25)]]
    put(m, "Rope", tube(pts, 0.07, 6), smooth=True)
    colors = ["Red", "Yellow", "Green", "Blue"]
    n = 11
    for i in range(n):
        x = -span / 2 + (i + 1) * span / (n + 1)
        z = rope_z(x)
        tri = prism([(-0.7, 0), (0.7, 0), (0, -1.8)], 0.08)
        slope = math.atan(2 * sag * x / (span / 2) ** 2)
        put(m, colors[i % 4], tri, (x, 0, z), (0, slope, 0))
    TARGET[m] = (span + 1, 1, top + 1.6)
    NOTES[m] = "Два столба с гирляндой флажков."

# ================================================================ 4. Табличка START (текст — SurfaceGui на детали Board)
def start_sign():
    m = "StartSign"
    for sx in (-1, 1):
        put(m, "Wood", cyl(0.32, 7.5, 8, bevel=0.06), (sx * 3.6, 0.35, 3.75), smooth=True)
    put(m, "Board", box(8.0, 0.4, 5.0), (0, 0, 5.0))
    for dz in (-2.65, 2.65):
        put(m, "DarkWood", box(8.8, 0.7, 0.4, 0.08), (0, 0, 5.0 + dz))
    for dx in (-4.2, 4.2):
        put(m, "DarkWood", box(0.4, 0.7, 5.7, 0.08), (dx, 0, 5.0))
    for sy in (-1, 1):
        put(m, "RoofRed", box(9.6, 1.6, 0.25, 0.06), (0, sy * 0.65, 8.05), (sy * -0.55, 0, 0))
    put(m, "Snow", snowslab(9.8, 2.2, 0.35, 2.2), (0, 0, 8.4), smooth=True)
    TARGET[m] = (9.8, 2.2, 8.8)
    NOTES[m] = "Деталь StartSign_Board (8x5) — сюда SurfaceGui с текстом, лицом в -Y (Front)."

# ================================================================ 5. Доска рекордов
def leaderboard():
    m = "Leaderboard"
    W, H, z = 16.0, 10.0, 8.0
    for sx in (-1, 1):
        put(m, "Wood", box(0.9, 0.9, 13.6, 0.1), (sx * (W / 2 + 0.6), 0.3, 6.8))
        put(m, "Snow", snowcap(1.5, 1.5, 0.5, sx * 3), (sx * (W / 2 + 0.6), 0.3, 13.6), smooth=True)
    put(m, "Board", box(W, 0.5, H), (0, 0, z))
    for dz in (-(H / 2 + 0.25), H / 2 + 0.25):
        put(m, "DarkWood", box(W + 1.2, 0.8, 0.5, 0.1), (0, 0, z + dz))
    for dx in (-(W / 2 + 0.25), W / 2 + 0.25):
        put(m, "DarkWood", box(0.5, 0.8, H + 1.0, 0.1), (dx, 0, z))
    put(m, "Gold", box(W * 0.55, 0.3, 1.4, 0.1), (0, -0.35, z + H / 2 - 1.0))
    for sy in (-1, 1):
        put(m, "RoofRed", box(W + 3.2, 2.2, 0.3, 0.08), (0, sy * 0.95, 14.0), (sy * -0.5, 0, 0))
    put(m, "Snow", snowslab(W + 3.4, 2.9, 0.45, 7.7), (0, 0, 14.5), smooth=True)
    for sx in (-1, 1):
        put(m, "DarkWood", box(0.25, 1.8, 0.25), (sx * W * 0.3, -0.9, 13.3))
        put(m, "Window", sphere(0.45, 10, 6), (sx * W * 0.3, -1.8, 13.0), smooth=True)
    TARGET[m] = (W + 3.4, 3, 15)
    NOTES[m] = "Деталь Leaderboard_Board (16x10) — SurfaceGui со списком рекордов; Gold — плашка заголовка."

# ================================================================ 6. Ёлка с гирляндой
def xmas_tree():
    m = "ChristmasTree"
    put(m, "DarkWood", cyl(1.0, 3.2, 10), (0, 0, 1.6), smooth=True)
    tiers = 5
    prof = []   # (z, радиус) для гирлянды
    for i in range(tiers):
        rb = 8.0 - 1.35 * i
        h = 6.2 - 0.3 * i
        zb = 2.6 + i * 4.0
        bm = cyl(rb, h, 18, r2=0.35)
        bm.verts.ensure_lookup_table()
        k = 0
        for v in bm.verts:
            if v.co.z < -h / 2 + 0.01 and (v.co.x ** 2 + v.co.y ** 2) > 0.5:
                if k % 2 == 0:
                    v.co.x *= 1.12; v.co.y *= 1.12; v.co.z -= 0.45
                k += 1
        put(m, "Needles", bm, (0, 0, zb + h / 2), (0, 0, i * 0.3), smooth=False)
        prof.append((zb, rb))
    top = 2.6 + (tiers - 1) * 4.0 + 6.2 - 0.3 * (tiers - 1)

    def radius_at(z):
        best = 0.5
        for zb, rb in prof:
            h = 6.2
            if zb <= z <= zb + h:
                best = max(best, rb * (1 - (z - zb) / h) + 0.35 * (z - zb) / h)
        return best + 0.25

    # гирлянда-мишура и лампочки по спирали
    turns, n = 3.4, 140
    z0, z1 = 3.4, top - 2.4
    pts = []
    for i in range(n + 1):
        t = i / n
        z = z0 + (z1 - z0) * t
        a = t * turns * 2 * math.pi
        rr = radius_at(z)
        pts.append((math.cos(a) * rr, math.sin(a) * rr, z))
    put(m, "Gold", tube(pts, 0.14, 6), smooth=True)
    bulbs = ["BulbRed", "BulbYellow", "BulbBlue", "BulbGreen"]
    nb = 44
    for i in range(nb):
        t = (i + 0.5) / nb
        z = z0 + 0.9 + (z1 - z0 - 0.4) * t
        a = t * turns * 2 * math.pi + math.pi
        rr = radius_at(z) + 0.1
        put(m, bulbs[i % 4], sphere(0.36, 10, 6), (math.cos(a) * rr, math.sin(a) * rr, z), smooth=True)
    # звезда
    star = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = 1.8 if i % 2 == 0 else 0.75
        star.append((math.cos(a) * rr, math.sin(a) * rr))
    put(m, "BulbYellow", prism(star, 0.6), (0, 0, top + 1.2))
    # подарки под ёлкой
    for (x, y, s, c, rot) in [(-4.5, -5.0, 2.0, "Red", 0.3), (3.8, -5.6, 1.6, "Blue", -0.4), (0.5, -7.0, 1.3, "Green", 0.9)]:
        put(m, c, box(s, s, s * 0.9, 0.08), (x, y, s * 0.45), (0, 0, rot))
        put(m, "Gold", box(s + 0.06, 0.3, s * 0.9 + 0.06), (x, y, s * 0.45), (0, 0, rot))
        put(m, "Gold", box(0.3, s + 0.06, s * 0.9 + 0.06), (x, y, s * 0.45), (0, 0, rot))
    put(m, "Snow", lumpy(cyl(9.5, 0.6, 24), 0.25, 0.4, 9.0), (0, 0, 0.3), smooth=True)
    TARGET[m] = (19, 19, top + 3)
    NOTES[m] = "Ёлка ~27 studs: лампочки и звезда — Neon, мишура — Metal."

# ================================================================ 7. Снеговик
def snowman():
    m = "Snowman"
    put(m, "Snow", lumpy(sphere(2.7, 20, 12, (1, 1, 0.9)), 0.12, 0.8, 1.0, False), (0, 0, 2.35), smooth=True)
    put(m, "Snow", lumpy(sphere(1.95, 20, 12), 0.1, 0.9, 2.0, False), (0, 0, 5.75), smooth=True)
    put(m, "Snow", sphere(1.4, 20, 12), (0, 0, 8.55), smooth=True)
    for sx in (-1, 1):
        put(m, "Coal", sphere(0.17, 8, 5), (sx * 0.5, -1.25, 8.9), smooth=True)
    for i, a in enumerate((-0.6, -0.3, 0.0, 0.3, 0.6)):
        put(m, "Coal", sphere(0.12, 8, 5), (math.sin(a) * 1.25, -math.cos(a) * 1.15, 8.1 - abs(a) * 0.5 - 0.1), smooth=True)
    put(m, "Carrot", cyl(0.26, 1.7, 10, r2=0.02), (0, -2.15, 8.55), (math.pi / 2, 0, 0), smooth=True)
    for k, z in enumerate((6.4, 5.7, 5.0)):
        put(m, "Coal", sphere(0.2, 8, 5), (0, -1.92 + abs(z - 5.7) * 0.12, z), smooth=True)
    # руки-ветки
    for sx in (-1, 1):
        pts = [(sx * 1.7, 0, 6.2), (sx * 3.2, -0.2, 7.1), (sx * 4.4, -0.3, 8.0)]
        put(m, "DarkWood", tube(pts, 0.13, 6), smooth=True)
        put(m, "DarkWood", tube([(sx * 3.6, -0.25, 7.4), (sx * 4.2, -0.3, 7.0)], 0.09, 5), smooth=True)
        put(m, "DarkWood", tube([(sx * 4.0, -0.28, 7.7), (sx * 4.3, -0.3, 8.6)], 0.08, 5), smooth=True)
    # шапка и шарф
    put(m, "Coal", cyl(1.45, 0.16, 18), (0, 0, 9.65), smooth=True)
    put(m, "Coal", cyl(0.95, 1.7, 18), (0, 0, 10.55), smooth=True)
    put(m, "Red", cyl(0.97, 0.35, 18), (0, 0, 9.95), smooth=True)
    put(m, "Red", torus(1.35, 0.32, 22, 8), (0, 0, 7.35), smooth=True)
    put(m, "Red", box(0.75, 0.3, 2.4, 0.1), (0.75, -1.4, 6.3), (0.2, 0.15, 0.1))
    TARGET[m] = (9, 5.5, 11.5)
    NOTES[m] = "Снеговик ~11 studs."

# ================================================================ 8. Сугробы (2 варианта)
def drift(name, sx, sy, sz, seed):
    bm = ico(1.0, 4, (sx / 2, sy / 2, sz))
    for v in bm.verts:
        if v.co.z < 0:
            v.co.z = 0
    lumpy(bm, sz * 0.25, 0.45, seed)
    put(name, "Snow", bm, (0, 0, 0), smooth=True)
    TARGET[name] = (sx, sy, sz)
    NOTES[name] = "Сугроб, низ плоский — ставь чуть утопленным в землю."

# ================================================================ 9. Арка «старт» над дорогой (текст — на StartArch_Board)
def start_arch():
    m = "StartArch"
    gap, hgt = 26.0, 16.0
    for sx in (-1, 1):
        x = sx * (gap / 2 + 1.3)
        put(m, "Stone", box(3.6, 3.6, 1.6, 0.2), (x, 0, 0.8))
        put(m, "Wood", cyl(1.25, hgt, 14, bevel=0.15), (x, 0, 1.6 + hgt / 2), smooth=True)
        for i in range(4):
            put(m, "Rope", torus(1.3, 0.12, 18, 6), (x, 0, 3.5 + i * 3.4), smooth=True)
        put(m, "Snow", snowcap(3.2, 3.2, 0.9, sx * 4), (x, 0, 1.6 + hgt), smooth=True)
    beamZ = 1.6 + hgt - 1.6
    put(m, "Wood", cyl(0.95, gap + 6.5, 14, bevel=0.12), (0, 0, beamZ), (0, math.pi / 2, 0), smooth=True)
    put(m, "Snow", snowslab(gap + 5.5, 1.7, 0.5, 6.6), (0, 0, beamZ + 0.85), smooth=True)
    bz = beamZ - 3.6
    put(m, "Board", box(18.0, 0.5, 4.6), (0, -0.2, bz))
    for dz in (-2.5, 2.5):
        put(m, "RoofRed", box(19.0, 0.8, 0.5, 0.1), (0, -0.2, bz + dz))
    for dx in (-9.4, 9.4):
        put(m, "RoofRed", box(0.5, 0.8, 5.5, 0.1), (dx, -0.2, bz))
    for dx in (-7.0, 7.0):
        put(m, "Rope", tube([(dx, -0.2, bz + 2.7), (dx, 0, beamZ - 0.8)], 0.1, 6), smooth=True)
    # лампочки под бревном
    bulbs = ["BulbRed", "BulbYellow", "BulbBlue", "BulbGreen"]
    n = 15
    pts = []
    for i in range(n + 1):
        x = -gap / 2 + gap * i / n
        pts.append((x, -1.0, beamZ - 1.0 - 0.6 * math.sin(math.pi * i / n * 3) ** 2))
    put(m, "Rope", tube(pts, 0.06, 5), smooth=True)
    for i in range(1, n):
        x, y, z = pts[i]
        put(m, bulbs[i % 4], sphere(0.32, 10, 6, (1, 1, 1.3)), (x, y, z - 0.35), smooth=True)
    TARGET[m] = (gap + 6.5, 3.6, hgt + 2.6)
    NOTES[m] = "Арка над дорогой, проезд 26 studs. StartArch_Board (18x4.6) — SurfaceGui «START»."

# ---------------------------------------------------------------- построить всё
lodge(); fence(); bunting(); start_sign(); leaderboard(); xmas_tree(); snowman()
drift("SnowdriftA", 9, 6, 2.4, 3.0); drift("SnowdriftB", 5.5, 4.5, 2.8, 8.0); start_arch()

finish("Lobby", "Lobby.blend")
