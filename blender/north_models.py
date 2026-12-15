# Северный полюс и дорога (раздел 9). Запуск: blender --background --python north_models.py -- Models\North [render]
# 1 единица = 1 stud, низ на z = 0, дорога идёт вдоль Y, перед смотрит в -Y.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

def candy(m, r, h, turns, loc=(0, 0, 0), seg=24, rings=None, mats=("Red", "White")):
    """Полосатый столб: спиральные полосы, каждая полоса — своим материалом."""
    rings = rings or max(16, int(h / r * 7))
    bms = [bmesh.new(), bmesh.new()]
    pts = [[Vector((math.cos(2 * math.pi * i / seg) * r, math.sin(2 * math.pi * i / seg) * r, h * k / rings)) + Vector(loc)
            for i in range(seg)] for k in range(rings + 1)]
    for k in range(rings):
        for i in range(seg):
            j = (i + 1) % seg
            stripe = int(((i + 0.5) / seg + turns * (k + 0.5) / rings) * 6) % 2
            b = bms[stripe]
            vs = [b.verts.new(p) for p in (pts[k][i], pts[k][j], pts[k + 1][j], pts[k + 1][i])]
            b.faces.new(vs)
    for b, mat in zip(bms, mats):
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-4)
        put(m, mat, b, smooth=True)
    put(m, mats[1], cyl(r, 0.1, seg), Vector(loc) + Vector((0, 0, h)), smooth=True)

def star(m, R, depth, loc, rot=(0, 0, 0), mat="BulbYellow"):
    prof = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = R if i % 2 == 0 else R * 0.45
        prof.append((math.cos(a) * rr, math.sin(a) * rr))
    put(m, mat, prism(prof, depth), loc, rot)

# ================================================================ 1. Арка «NORTH POLE» над дорогой
def north_arch():
    m = "NorthPoleArch"
    span, H = 104.0, 30.0
    for sx in (-1, 1):
        x = sx * span / 2
        put(m, "Ice", rock_mesh(4.0, (1.2, 1.2, 0.6), 2.0 + sx, rough=0.6), (x, 0, 0))
        candy(m, 1.8, H, 3.0, (x, 0, 2.0))
        put(m, "Gold", sphere(2.4, 14, 9), (x, 0, H + 3.8), smooth=True)
        put(m, "Snow", snowcap(4.0, 4.0, 1.0, sx * 2.0), (x, 0, H + 5.6), smooth=True)
        star(m, 2.6, 0.6, (x, 0, H + 8.6))
    # арочная балка-гирлянда: дуга из ёлочной хвои
    pts = []
    for i in range(25):
        t = i / 24
        x = -span / 2 + span * t
        pts.append(Vector((x, 0, H + 2.0 + 7.0 * math.sin(math.pi * t))))
    put(m, "Needles", tube(pts, 1.5, 10), smooth=True)
    put(m, "Snow", tube([p + Vector((0, 0, 1.2)) for p in pts], 0.9, 8), smooth=True)
    bulbs = ["BulbRed", "BulbYellow", "BulbBlue", "BulbGreen"]
    for i, p in enumerate(pts[1:-1]):
        for dy in (-1.4, 1.4):
            put(m, bulbs[(i + (dy > 0)) % 4], sphere(0.5, 8, 5), p + Vector((0, dy, -0.6)), smooth=True)
    # табло с надписью (SurfaceGui) под дугой
    bw, bh = 52.0, 10.0
    put(m, "Board", box(bw, 1.2, bh, 0.3), (0, 0, H - 4.0))
    put(m, "Gold", box(bw + 2.0, 1.4, 0.8, 0.2), (0, 0, H - 4.0 + bh / 2 + 0.4))
    put(m, "Gold", box(bw + 2.0, 1.4, 0.8, 0.2), (0, 0, H - 4.0 - bh / 2 - 0.4))
    for dx in (-bw / 2 - 0.4, bw / 2 + 0.4):
        put(m, "Gold", box(0.8, 1.4, bh + 1.6, 0.2), (dx, 0, H - 4.0))
    for sx in (-1, 1):
        put(m, "Rope", tube([(sx * 18, 0, H - 4.0 + bh / 2 + 0.8), (sx * 18, 0, H + 2.0 + 7.0 * math.sin(math.pi * (0.5 + sx * 18 / span)) - 1.2)], 0.25, 6), smooth=True)
    put(m, "Snow", snowslab(bw + 2.5, 1.8, 0.7, 4.0), (0, 0, H - 4.0 + bh / 2 + 1.1), smooth=True)
    TARGET[m] = (span + 8, 6, H + 12)
    NOTES[m] = "Арка 104 studs над дорогой (банки финиша ±49). Текст «NORTH POLE» — SurfaceGui на NorthPoleArch_Board, лицом в -Y."

# ================================================================ 2. Полосатый столб со звездой
def pole():
    m = "NorthPole"
    put(m, "Snow", snowcap(9.0, 9.0, 1.6, 1.0), (0, 0, -0.1), smooth=True)
    candy(m, 1.3, 20.0, 4.0, (0, 0, 0.5))
    put(m, "Gold", sphere(1.9, 14, 9), (0, 0, 21.9), smooth=True)
    star(m, 2.4, 0.7, (0, 0, 25.6))
    # табличка
    put(m, "SignBoard", box(7.0, 0.4, 2.2, 0.15), (0, -1.6, 12.0), (0, 0, 0.12))
    put(m, "Iron", box(0.2, 1.4, 0.2), (0, -0.9, 13.0))
    put(m, "Snow", snowslab(7.2, 0.7, 0.3, 2.0), (0, -1.6, 13.2), (0, 0, 0.12), smooth=True)
    for i in range(3):
        a = i * 2.1 + 0.4
        put(m, "GiftPaper", box(1.8, 1.8, 1.6, 0.06), (math.cos(a) * 3.2, math.sin(a) * 3.2, 1.0), (0, 0, a))
        put(m, "Gold", box(0.35, 1.9, 1.7, 0.03), (math.cos(a) * 3.2, math.sin(a) * 3.2, 1.0), (0, 0, a))
    TARGET[m] = (9, 9, 28)
    NOTES[m] = "Столб северного полюса 28 studs. Звезда — Neon + PointLight. Текст таблички — SurfaceGui на NorthPole_SignBoard."

# ================================================================ 3. Домик Санты
def santa_house():
    m = "SantaHouse"
    W, D, H = 30.0, 22.0, 12.0
    put(m, "Stone", box(W + 1.6, D + 1.6, 1.4, 0.2), (0, 0, 0.7))
    lr = 0.65
    n = int(H / (lr * 1.8))
    for k in range(n):
        z = 1.4 + lr + k * lr * 1.8
        for sy in (-1, 1):
            put(m, "Wood", cyl(lr, W + 2.0, 10, bevel=0.1), (0, sy * D / 2, z), (0, math.pi / 2, 0), smooth=True)
        for sx in (-1, 1):
            put(m, "Wood", cyl(lr, D + 2.0, 10, bevel=0.1), (sx * W / 2, 0, z + lr * 0.9), (math.pi / 2, 0, 0), smooth=True)
    put(m, "LightWood", box(W - 1, D - 1, H, 0.1), (0, 0, 1.4 + H / 2))       # внутренний объём, закрывает щели
    top = 1.4 + n * lr * 1.8
    rise = 9.0
    for sx in (-1, 1):
        put(m, "Wood", prism(gable(D / 2, rise + 0.6, D / 2 + 2.0), 1.0), (sx * W / 2, 0, top), (0, 0, math.pi / 2))
        put(m, "Window", cyl(1.6, 0.4, 14), (sx * (W / 2 + 0.55), 0, top + 3.0), (0, math.pi / 2, 0))
        put(m, "LightWood", torus(1.6, 0.25, 16, 6), (sx * (W / 2 + 0.7), 0, top + 3.0), (0, math.pi / 2, 0), smooth=True)
    over = 2.0
    half = D / 2 + over
    ang = math.atan2(rise + 0.6, half)
    slope = math.hypot(half, rise + 0.6)
    for sy in (-1, 1):
        cy, cz = sy * half / 2, top + (rise + 0.6) / 2
        nrm = Vector((0, sy * math.sin(ang), math.cos(ang)))
        rot = (sy * -ang, 0, 0)
        up = Vector((0, -sy * math.cos(ang), math.sin(ang)))
        L, c = ridge_span(slope, ang, 0.7, slope / 2)
        put(m, "RoofRed", box(W + 4.0, L, 0.7, 0.12), Vector((0, cy, cz)) + nrm * 0.35 + up * c, rot)
        L, c = ridge_span(slope, ang, 1.6, slope * 0.475)
        put(m, "Snow", snowslab(W + 4.4, L, 1.0, sy * 2.7), Vector((0, cy, cz)) + nrm * 1.1 + up * c, rot, smooth=True)
        # гирлянда по свесу крыши
        ey = sy * (half - 0.3)
        ez = top + 0.1
        for i in range(15):
            x = -W / 2 - 1.5 + i * (W + 3) / 14
            put(m, ["BulbRed", "BulbYellow", "BulbBlue", "BulbGreen"][i % 4], sphere(0.38, 8, 5), (x, ey, ez - 0.6 - 0.35 * math.sin(i * math.pi / 2) ** 2), smooth=True)
        # провод гирлянды: от свеса через каждую лампочку
        wire = [(-W / 2 - 1.5 + i * (W + 3) / 14, ey, ez - 0.6 - 0.35 * math.sin(i * math.pi / 2) ** 2 + 0.3) for i in range(15)]
        put(m, "Rope", tube([(wire[0][0] - 0.6, ey, ez + 0.1)] + wire + [(wire[-1][0] + 0.6, ey, ez + 0.1)], 0.07, 5), smooth=True)
        for i in range(0, 15, 2):
            x = -W / 2 - 1.5 + i * (W + 3) / 14
            put(m, "Ice", cyl(0.2, 1.6, 6, r2=0.02), (x + 0.6, ey, ez - 1.1), (math.pi, 0, 0), smooth=True)
    rz = top + rise + 0.6 + 1.4 / math.cos(ang)
    put(m, "Snow", tube([(-(W / 2 + 2.2), 0, rz), (W / 2 + 2.2, 0, rz)], 0.85, 10), smooth=True)
    # труба
    put(m, "Stone", box(3.2, 3.2, 9.0, 0.15), (8.0, 3.5, top + 6.0))
    put(m, "Snow", snowcap(3.8, 3.8, 1.0, 3.3), (8.0, 3.5, top + 10.5), smooth=True)
    # фасад: зелёная дверь, окна, венок, крыльцо, леденцы
    fy = -D / 2 - lr
    put(m, "DoorGreen", box(5.0, 0.6, 8.0, 0.12), (0, fy - 0.2, 1.4 + 4.0))
    put(m, "Gold", sphere(0.3, 10, 6), (1.7, fy - 0.6, 1.4 + 3.8), smooth=True)
    put(m, "LightWood", box(6.4, 0.9, 0.6, 0.08), (0, fy - 0.3, 1.4 + 8.3))
    for sx in (-1, 1):
        put(m, "LightWood", box(0.6, 0.9, 8.6, 0.08), (sx * 3.0, fy - 0.3, 1.4 + 4.3))
    put(m, "Needles", torus(1.3, 0.42, 18, 8), (0, fy - 0.75, 1.4 + 6.0), (math.pi / 2, 0, 0), smooth=True)
    put(m, "Red", box(0.8, 0.3, 0.6, 0.1), (0, fy - 1.15, 1.4 + 5.0))
    for sx in (-1, 1):
        wx = sx * 9.5
        put(m, "Window", box(5.0, 0.4, 4.2), (wx, fy - 0.05, 7.6))
        put(m, "LightWood", box(5.0, 0.6, 0.3), (wx, fy - 0.2, 7.6))
        put(m, "LightWood", box(0.3, 0.6, 4.2), (wx, fy - 0.2, 7.6))
        put(m, "LightWood", box(5.8, 1.0, 0.45, 0.08), (wx, fy - 0.3, 5.3))
        put(m, "Snow", snowcap(5.8, 1.0, 0.5, sx), (wx, fy - 0.3, 5.5), smooth=True)
        put(m, "Red", box(1.5, 0.35, 4.4, 0.1), (wx + sx * 3.3, fy - 0.25, 7.6))
        candy(m, 0.3, 4.5, 1.5, (sx * 4.8, fy - 2.6, 0.0), seg=12, rings=24)
        put(m, "Red", torus(0.9, 0.3, 14, 6, ), (sx * 4.8 - sx * 0.9, fy - 2.6, 4.5), (math.pi / 2, 0, 0), smooth=True)
    put(m, "DarkWood", box(10.0, 4.0, 1.4, 0.1), (0, fy - 2.4, 0.7))
    put(m, "DarkWood", box(8.0, 1.6, 0.7, 0.08), (0, fy - 5.0, 0.35))
    for i, (x, c) in enumerate(((-7.5, "GiftPaper"), (-6.0, "Green"), (6.5, "Blue"))):
        sz = 1.6 + 0.4 * (i % 2)
        put(m, c, box(sz, sz, sz, 0.06), (x, fy - 3.4, sz / 2), (0, 0, 0.3 * i))
        put(m, "Gold", box(0.3, sz + 0.05, sz + 0.05, 0.02), (x, fy - 3.4, sz / 2), (0, 0, 0.3 * i))
    TARGET[m] = (W + 5, D + 9, top + rise + 3)
    NOTES[m] = "Домик Санты 30x22 из брёвен у столба. Окна и лампочки — Neon, дверь — WoodPlanks."

# ================================================================ 4. Северное сияние (занавес)
def aurora():
    m = "Aurora"
    L, H = 320.0, 70.0
    nx, nz = 48, 4
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    grid = []
    for i in range(nx + 1):
        t = i / nx
        x = -L / 2 + L * t
        y = 30 * math.sin(t * math.pi * 2.2) + 12 * math.sin(t * 13.0)
        col = []
        for k in range(nz + 1):
            v = k / nz
            col.append(bm.verts.new((x + 6 * v * math.sin(t * 9), y + 10 * v, H * v)))
        grid.append(col)
    for i in range(nx):
        for k in range(nz):
            f = bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
            for l, (ii, kk) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
                l[uv].uv = (ii / nx * 4.0, kk / nz)
    put(m, "Aurora", bm, smooth=True)
    TARGET[m] = (L, 80, H)
    NOTES[m] = ("Занавес сияния 320x70, ставится высоко в небе (Y≈+400) над финишем. Лучше — Beam с T_Aurora_Color "
                "(LightEmission=1, чёрное становится прозрачным); меш — запасной вариант: Transparency 0.3, CastShadow off.")

# ================================================================ 5. Снежный бортик дороги (повторяемый кусок)
def bank_mesh(path, width, height, seed, taper_ends=False):
    """Вал снега вдоль ломаной path (XY): профиль-горб, на стыках сечение одинаковое (бесшовно)."""
    prof = [(-width / 2, 0), (-width * 0.32, height * 0.55), (-width * 0.12, height * 0.95), (width * 0.1, height),
            (width * 0.3, height * 0.65), (width / 2, 0)]
    bm = bmesh.new()
    rows = []
    n = len(path)
    total = sum((Vector(path[i + 1]) - Vector(path[i])).length for i in range(n - 1))
    acc = 0.0
    for i, p in enumerate(path):
        p = Vector((p[0], p[1], 0))
        q = Vector((*path[min(i + 1, n - 1)], 0)); o = Vector((*path[max(i - 1, 0)], 0))
        d = (q - o).normalized()
        side = Vector((-d.y, d.x, 0))
        if i:
            acc += (p - Vector((*path[i - 1], 0))).length
        t = acc / total
        env = math.sin(math.pi * t) if not taper_ends else min(1.0, 4 * min(t, 1 - t))
        row = []
        for j, (sx, sz) in enumerate(prof):
            bump = 0.0 if j in (0, len(prof) - 1) else env * (0.35 * height * noise.noise(Vector((acc / 9.0, j * 0.7, seed))))
            hz = sz * (min(1.0, 0.2 + 4 * min(t, 1 - t)) if taper_ends else 1.0)
            row.append(bm.verts.new(p + side * (sx + bump * 0.6) + Vector((0, 0, max(0.0, hz + bump)))))
        rows.append(row)
    for i in range(n - 1):
        for j in range(len(prof) - 1):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    if not taper_ends:
        bm.faces.new(list(reversed(rows[0]))); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm

def road_bank():
    m = "RoadBank"
    L = 40.0
    path = [(0, -L / 2 + L * i / 16) for i in range(17)]
    put(m, "Snow", bank_mesh(path, 8.0, 4.0, 1.7), smooth=True)
    random.seed(3)
    for i in range(3):
        put(m, "Snow", lumpy(ico(1.0, 2, (1.2, 1.0, 0.7)), 0.12, 1.0, i), (random.uniform(-2, 2), random.uniform(-14, 14), random.uniform(2.8, 3.6)), smooth=True)
    TARGET[m] = (8, L, 4.6)
    NOTES[m] = ("Бортик 40 studs вдоль Y, сечение 8x4; концы одинаковые — ставится цепочкой встык по краю дороги. "
                "Столкновение — Hull (или оставить нынешние Banks-блоки невидимыми).")

# ================================================================ 6. Воронка на выезде из лагеря
def camp_funnel():
    m = "CampFunnel"
    # как в TrackGen: от (±89, -42) до (±(nextWidth/2 + 4), -102); здесь nextWidth = 64 и начало сдвинуто в y = 0
    for sx in (-1, 1):
        a = Vector((sx * 89, 0)); b = Vector((sx * 36, -60))
        path = [tuple(a.lerp(b, i / 14)) for i in range(15)]
        put(m, "Snow", bank_mesh(path, 9.0, 5.0, 3.0 + sx, taper_ends=False), smooth=True)
        for i, t in enumerate((0.2, 0.5, 0.8)):
            p = a.lerp(b, t)
            put(m, "Wood", cyl(0.3, 6.0, 8), (p.x - sx * 5.5, p.y, 3.0), smooth=True)
            put(m, "Red" if i % 2 == 0 else "Yellow", prism([(0, 0), (2.0, -0.6), (0, -1.2)], 0.08), (p.x - sx * 5.5, p.y, 5.8), (0, 0, math.pi if sx > 0 else 0))
    TARGET[m] = (190, 64, 6)
    NOTES[m] = ("Воронка выезда из лагеря: два вала от ширины лагеря (±89) к ширине дороги (±36 при ширине 64). "
                "Начало воронки — y=0, конец — y=-60 (по ходу движения). Для другой ширины дороги — масштаб по X.")

north_arch(); pole(); santa_house(); aurora(); road_bank(); camp_funnel()
finish("North", "North.blend")
