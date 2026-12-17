# Особые места по пути (TZ_Stages, этап 4). Запуск: blender --background --python landmark_models.py -- Models\Landmarks [render]
# 1 единица = 1 stud. Начало координат — точка на оси дороги, дорога идёт вдоль Y (сани едут к -Y), низ на z = 0.
# Полоса |x| <= 38 свободна (самая широкая дорога 64), всё стоит при x > 38. Исключение — ледяная арка FrozenFalls над дорогой (низ арки выше 36).
# Чтобы место встало слева от дороги, модель поворачивают на 180° вокруг вертикали.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
R = math.radians
PI = math.pi

PALETTE.update({
    "Beacon":        ((255, 60, 60),   "Neon"),
    "Generator":     ((86, 104, 62),   "Metal"),
    "Hide":          ((158, 128, 96),  "Fabric"),
    "TraderCounter": ((205, 170, 120), "WoodPlanks"),
    "FishSilver":    ((176, 186, 198), "SmoothPlastic"),
    "HullRed":       ((168, 38, 34),   "Metal"),
    "HullDark":      ((36, 38, 46),    "Metal"),
    "Deck":          ((120, 84, 56),   "WoodPlanks"),
    "DenDark":       ((18, 20, 28),    "SmoothPlastic"),
    "IceArch":       ((168, 214, 240), "Ice"),
    "ArchSnow":      ((246, 250, 255), "Snow"),
})
EMISSIVE.update({"Beacon"})

def xf(bm, M):
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    return bm

def log(m, a, b, r=0.6, mat="Wood", n=8):
    a, b = Vector(a), Vector(b)
    d = b - a
    put(m, mat, cyl(r, d.length, n, bevel=0.05), (a + b) / 2, d.to_track_quat('Z', 'Y').to_euler(), smooth=True)

def rod(m, mat, a, b, r, n=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    put(m, mat, cyl(r, d.length, n), (a + b) / 2, d.to_track_quat('Z', 'Y').to_euler())

def lantern_post(m, x, y, h=7.0):
    put(m, "DarkWood", box(0.6, 0.6, h, 0.05), (x, y, h / 2))
    put(m, "DarkWood", box(1.8, 0.4, 0.4, 0.05), (x - 0.7, y, h - 0.2))
    put(m, "Window", box(0.8, 0.8, 1.0), (x - 1.4, y, h - 1.1))
    put(m, "Iron", box(1.1, 1.1, 0.2, 0.04), (x - 1.4, y, h - 0.5))

def loft(sections, cap=True):
    """sections: [(y, [(x, z), ...])] — замкнутые многоугольники одинаковой длины, обход против часовой при взгляде с -Y"""
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, z in poly] for y, poly in sections]
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    if cap:
        bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    return bm

# ================================================================ 1. Метеостанция (~15 км)
def weather_station():
    m = "WeatherStation"
    cx, cy, top = 76.0, 4.0, 8.0
    hill = lumpy(cyl(30, top, 24, r2=22), 0.9, 0.12, 2.0)
    put(m, "Snow", hill, (cx, cy, top / 2), smooth=True)
    for k, (x, y, s) in enumerate([(52, -18, 6), (98, 22, 7), (60, 26, 5), (100, -16, 6)]):
        rk = rock_mesh(s, (1.2, 1, 0.8), 10 + k, 2)
        put(m, "Snow", snow_on(rk, s, 0.6, 10 + k), (x, y, 0), smooth=True); put(m, "Rock", rk, (x, y, 0))
    # подъём от дороги
    ang = math.atan2(top, 16)
    put(m, "Snow", box(8, 18, 1.2, 0.3), (48, -6, top / 2 - 0.4), (ang, 0, -PI / 2))
    for k in range(8):
        x = 41 + k * 2.0
        put(m, "DarkWood", box(1.4, 7, 0.35, 0.05), (x, -6, 0.6 + (x - 40) * top / 16))
    # домик станции, вход смотрит к дороге (-X)
    hx, hy = 70.0, 2.0
    W, D, H = 12.0, 16.0, 8.0
    z0 = top
    for sx in (-1, 1):
        put(m, "White", box(W, 0.6, H, 0.05), (hx, hy + sx * D / 2, z0 + H / 2))
    put(m, "White", box(0.6, D, H, 0.05), (hx + W / 2, hy, z0 + H / 2))
    put(m, "White", box(0.6, 5.0, H, 0.05), (hx - W / 2, hy - 5.5, z0 + H / 2))
    put(m, "White", box(0.6, 5.0, H, 0.05), (hx - W / 2, hy + 5.5, z0 + H / 2))
    put(m, "White", box(0.6, 6.0, 2.2, 0.05), (hx - W / 2, hy, z0 + H - 1.1))
    put(m, "DoorGreen", box(0.3, 2.9, 5.6, 0.04), (hx - W / 2 - 1.4, hy - 1.6, z0 + 2.8), (0, 0, R(-60)))
    for y in (hy - 5.5, hy + 5.5):
        put(m, "Window", box(0.2, 2.6, 2.2), (hx - W / 2 - 0.25, y, z0 + 4.8))
    put(m, "Red", box(W + 0.8, D + 0.8, 0.5, 0.05), (hx, hy, z0 + 0.25))
    put(m, "Steel", box(W + 2.4, D + 2.4, 0.8, 0.1), (hx, hy, z0 + H + 0.4))
    put(m, "Snow", snowslab(W + 2.2, D + 2.2, 1.0, 1.3), (hx, hy, z0 + H + 1.1), smooth=True)
    put(m, "Red", box(W - 1, 0.3, 1.2), (hx, hy - D / 2 - 0.3, z0 + H - 1.2))           # красная полоса
    # внутри: стол с приборами и печка
    put(m, "DarkWood", box(3, 6, 3, 0.05), (hx + 3.5, hy, z0 + 1.5))
    put(m, "Board", box(0.3, 4, 2.6, 0.05), (hx + 5.4, hy, z0 + 4.6))
    put(m, "Iron", cyl(1.0, 3.0, 12), (hx + 2.5, hy + 6, z0 + 1.5), smooth=True)
    # мачта: решётчатая, красно-белая, ~48 studs над холмом
    mx, my, mh = 86.0, -8.0, 48.0
    legs = [(math.cos(a) * 2.4, math.sin(a) * 2.4) for a in (0, 2 * PI / 3, 4 * PI / 3)]
    seg = 6.0
    for i in range(int(mh / seg)):
        za, zb = top + i * seg, top + (i + 1) * seg
        ka, kb = 1 - 0.55 * i * seg / mh, 1 - 0.55 * (i + 1) * seg / mh
        mat = "Red" if i % 2 == 0 else "White"
        for j, (lx, ly) in enumerate(legs):
            rod(m, mat, (mx + lx * ka, my + ly * ka, za), (mx + lx * kb, my + ly * kb, zb), 0.28)
            nx, ny = legs[(j + 1) % 3]
            rod(m, "Steel", (mx + lx * ka, my + ly * ka, za), (mx + nx * kb, my + ny * kb, zb), 0.1, 4)
    zt = top + mh
    put(m, "Steel", cyl(0.2, 5, 6), (mx, my, zt + 2.5))
    put(m, "Beacon", sphere(0.9, 10, 7), (mx, my, zt + 5.3), smooth=True)
    for k in (0.45, 0.8):
        put(m, "Beacon", sphere(0.5, 8, 5), (mx + 1.3, my, top + mh * k), smooth=True)
    for (lx, ly) in legs:                                                   # растяжки
        a = Vector((mx + lx * 0.55, my + ly * 0.55, top + mh * 0.7)); b = Vector((mx + lx * 7, my + ly * 7, top))
        rod(m, "Rope", a, b, 0.06, 4)
        put(m, "Iron", box(0.8, 0.8, 0.6), b + Vector((0, 0, 0.3)))
    # анемометр, будка для приборов, антенна-тарелка
    put(m, "Steel", cyl(0.18, 9, 6), (60, 16, top + 4.5))
    for a in (0, 2 * PI / 3, 4 * PI / 3):
        c = Vector((60 + math.cos(a) * 1.4, 16 + math.sin(a) * 1.4, top + 9))
        rod(m, "Steel", (60, 16, top + 9), c, 0.06, 4)
        put(m, "Red", sphere(0.45, 8, 5, (1, 1, 0.8)), c, smooth=True)
    put(m, "White", box(2.6, 2.0, 2.4, 0.05), (62, -10, top + 4.2))
    for sx in (-1, 1):
        put(m, "White", box(0.25, 0.25, 3.2), (62 + sx * 1.0, -10, top + 1.6))
    put(m, "Steel", cyl(0.25, 4.5, 6), (90, 14, top + 2.25))
    put(m, "Steel", sphere(2.6, 16, 6, (1, 1, 0.35)), (90, 14, top + 5.2), (R(-50), 0, R(-140)), smooth=True)
    # генератор под навесом (тег LandmarkGenerator на детали Generator)
    gx, gy = 70.0, 18.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "DarkWood", box(0.5, 0.5, 5.5), (gx + sx * 3.5, gy + sy * 2.6, top + 2.75))
    put(m, "DarkWood", box(8.6, 6.6, 0.4, 0.05), (gx, gy, top + 5.7), (R(6), 0, 0))
    put(m, "Snow", snowslab(8.4, 6.4, 0.7, 2.2), (gx, gy, top + 6.2), (R(6), 0, 0), smooth=True)
    put(m, "Generator", box(4.4, 2.6, 2.6, 0.2, 2), (gx, gy, top + 1.3))
    put(m, "Iron", cyl(0.9, 2.7, 12), (gx - 1.0, gy - 1.35, top + 1.6), (R(90), 0, 0), smooth=True)
    put(m, "Iron", cyl(0.2, 3.0, 6), (gx + 1.6, gy + 0.5, top + 4.0))
    put(m, "Rust", cyl(1.1, 4.0, 12), (gx + 6.5, gy, top + 1.15), (0, R(90), 0), smooth=True)
    rod(m, "Coal", (gx + 4.5, gy, top + 1.2), (gx + 2.2, gy, top + 1.5), 0.12, 5)
    put(m, "BulbRed", sphere(0.25, 8, 5), (gx - 2.25, gy + 0.6, top + 2.0), smooth=True)
    TARGET[m] = (72, 56, 61.2)
    NOTES[m] = ("Метеостанция на снежном холме справа от дороги (вершина холма z = 8). Мачта с маяком (Beacon — Neon, мигает кодом). "
                "Генератор (деталь Generator) под навесом — на неё тег LandmarkGenerator. Вход в домик со стороны дороги.")
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 2. Ледяной водопад (~35 км)
def frozen_falls():
    m = "FrozenFalls"
    random.seed(21)
    # скалы по обе стороны: дорога идёт между ними
    for side in (-1, 1):
        for k, y in enumerate(range(-80, 81, 26)):
            h = 2.2 + random.uniform(0, 0.6) + (0.5 if abs(y) < 30 else 0)
            s = random.uniform(15, 19)
            rk = rock_mesh(s, (0.95, 1.15, h), side * 30 + k, 2, rough=0.9, flat=0.3)
            x = side * (46 + s * 0.8)
            put(m, "Snow", snow_on(rk, s, 0.55, side * 30 + k, cuts=2), (x, y, 0), smooth=True)
            put(m, "Rock", rk, (x, y, 0))
    # водопад на правой стене: сосульки-колонны и ледяная стена за ними
    curtain = lumpy(box(10, 40, 62, 1.0, 3), 1.6, 0.08, 7.0)
    put(m, "Ice", curtain, (49, 0, 31), smooth=True)
    for k in range(18):
        y = -18 + k * 36 / 17 + random.uniform(-0.8, 0.8)
        top_z = random.uniform(54, 64); r = random.uniform(1.6, 3.2)
        put(m, "Ice", cyl(r, top_z, 8, r2=r * 0.55), (43.5 + random.uniform(-0.6, 0.6), y, top_z / 2), smooth=True)
    put(m, "Ice", lumpy(cyl(10, 1.6, 20, r2=8.5), 0.4, 0.3, 3.0), (50, 0, 0.8), smooth=True)
    # ледяная арка над дорогой
    def arch(A, B, zc, depth, t=7.0, n=28):
        bm = bmesh.new()
        def ring(A, B):
            return [(A * math.cos(PI * i / n), zc + B * math.sin(PI * i / n)) for i in range(n + 1)]
        inner, outer = ring(A, B), ring(A + t, B + t)
        poly = outer + list(reversed(inner))
        return loft([(-depth / 2, poly), (-depth / 4, [(x * 1.02, z + 1.2) for x, z in poly]), (depth / 4, [(x * 1.02, z + 1.2) for x, z in poly]), (depth / 2, poly)])
    a = lumpy(arch(46, 24, 16, 22), 1.2, 0.09, 5.0, keep_bottom=False)
    put(m, "IceArch", a, (0, 0, 0), smooth=True)
    put(m, "ArchSnow", lumpy(arch(52.6, 30.6, 16, 21, 1.6), 0.6, 0.12, 6.0, keep_bottom=False), (0, 0, 0), smooth=True)
    for k in range(22):                                                     # сосульки под аркой, концы выше 36 над дорогой
        x = -40 + k * 80 / 21
        under = 16 + 24 * math.sqrt(max(0.0, 1 - (x / 46) ** 2))
        L = min(random.uniform(2.5, 7.0), max(1.0, under - 36))
        for y in (-8, 2, 9):
            yy = y + random.uniform(-2, 2)
            put(m, "IceArch", cyl(0.6, L, 6, r2=0.05), (x, yy, under - L / 2 + 0.4), (PI, 0, 0), smooth=True)
    # ледяные кристаллы у подножия скал (кирка, тег CrystalNode)
    for k, (x, y) in enumerate([(39, -26), (40, 22), (-39, -12), (-40, 30), (39, 44), (-39, -40)]):
        for j in range(4):
            a1 = random.uniform(-0.5, 0.5); h = random.uniform(2.5, 5.0)
            put(m, "Crystal", cyl(0.6, h, 6, r2=0.08), (x + random.uniform(-1, 1), y + random.uniform(-1, 1), h / 2 - 0.2), (a1, random.uniform(-0.4, 0.4), 0))
    TARGET[m] = (127, 186, 71)
    NOTES[m] = ("Ледяной водопад: дорога идёт между скалами под ледяной аркой (низ арки над осью дороги z ≈ 40, кончики сосулек выше 36). "
                "Ширина прохода между скалами ≥ 76. Crystal — 6 гнёзд кристаллов у скал (тег CrystalNode). Скалы и стена водопада — твёрдые; арка с сосульками (IceArch, ArchSnow) без столкновений.")
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 3. Деревня оленеводов (~55 км)
def chum(m, x, y, r=7.0, h=14.0, seed=0.0):
    put(m, "Hide", lumpy(cyl(r, h, 16, r2=0.9), 0.15, 0.6, seed), (x, y, h / 2), smooth=True)
    for k in range(9):
        a = 2 * PI * k / 9
        log(m, (x + math.cos(a) * r * 0.98, y + math.sin(a) * r * 0.98, 0), (x - math.cos(a) * 1.0, y - math.sin(a) * 1.0, h + 4.0), 0.18, "Wood", 6)
    put(m, "DarkWood", prism([(-1.8, 0), (1.8, 0), (0, 5.4)], 0.3), (x - r * 0.84, y, 0.1), (0, 0, PI / 2 + 0.0))
    put(m, "Snow", snowcap(r * 2.6, r * 2.6, 0.9, seed), (x, y, 0), smooth=True)
    for k in range(3):                                                       # полосы орнамента
        put(m, "Red", cyl(r * (0.83 - k * 0.07) + 0.06, 0.4, 16, r2=r * (0.8 - k * 0.07) + 0.06), (x, y, 2.6 + k * 1.1))

def herders_village():
    m = "HerdersVillage"
    random.seed(31)
    chum(m, 66, -20, 7.5, 15, 1.0); chum(m, 88, 6, 8.5, 17, 2.0); chum(m, 64, 26, 6.5, 13, 3.0)
    # костёр в центре (тег Campfire на деталь Ember)
    fx, fy = 70.0, 4.0
    for k in range(9):
        a = 2 * PI * k / 9
        put(m, "Stone", rock_mesh(0.7, (1.2, 1, 0.8), k, 1), (fx + math.cos(a) * 2.3, fy + math.sin(a) * 2.3, 0))
    for k in range(4):
        a = PI * k / 4
        log(m, (fx + math.cos(a) * 1.6, fy + math.sin(a) * 1.6, 0.3), (fx - math.cos(a) * 1.6, fy - math.sin(a) * 1.6, 0.6), 0.3, "Wood", 6)
    put(m, "Ember", ico(1.0, 1, (1.3, 1.3, 1.6)), (fx, fy, 1.2))
    put(m, "Ash", cyl(2.0, 0.2, 12), (fx, fy, 0.1))
    for a in (0.6, 2.6, 4.4):                                                # брёвна-скамейки
        put(m, "Wood", cyl(0.6, 5, 8, bevel=0.05), (fx + math.cos(a) * 6, fy + math.sin(a) * 6, 0.6), (0, PI / 2, a + PI / 2), smooth=True)
    # тотем у дороги с рогами — его видно издалека
    tx, ty = 47.0, -4.0
    put(m, "Wood", cyl(1.1, 20, 10, bevel=0.1), (tx, ty, 10), smooth=True)
    for k, z in enumerate((5, 10, 15)):
        put(m, "DarkWood", torus(1.15, 0.25, 14, 5), (tx, ty, z), smooth=True)
        put(m, "Red" if k % 2 else "Blue", box(0.5, 1.6, 1.4, 0.1), (tx - 1.15, ty, z + 2.0))
        put(m, "Coal", box(0.3, 0.5, 0.3), (tx - 1.25, ty - 0.4, z + 2.6)); put(m, "Coal", box(0.3, 0.5, 0.3), (tx - 1.25, ty + 0.4, z + 2.6))
    for sy in (-1, 1):
        b = Vector((tx, ty + sy * 0.7, 20.0))
        tip = b + Vector((0, sy * 4.5, 5.0))
        put(m, "Antler", tube([b, b + Vector((0, sy * 2.0, 2.2)), tip], 0.3, 6), smooth=True)
        for t in (0.35, 0.7):
            p = b.lerp(tip, t)
            put(m, "Antler", tube([p, p + Vector((sy * 0.2, sy * 0.4, 2.0))], 0.2, 5), smooth=True)
    # загон для оленей (оленей ставит код: 3 модели Deer внутри)
    kx, ky, kr = 96.0, -22.0, 12.0
    n = 16
    for k in range(n):
        a = 2 * PI * k / n
        p = (kx + math.cos(a) * kr, ky + math.sin(a) * kr)
        if k == 8:
            continue                                                         # калитка к деревне
        log(m, (p[0], p[1], 0), (p[0], p[1], 4.2), 0.3, "Wood", 6)
        a2 = 2 * PI * (k + 1) / n
        q = (kx + math.cos(a2) * kr, ky + math.sin(a2) * kr)
        if k + 1 == 8:
            continue
        for z in (1.6, 3.4):
            log(m, (p[0], p[1], z), (q[0], q[1], z), 0.18, "Wood", 5)
    for (x, y) in [(92, -26), (100, -18)]:
        put(m, "Straw", lumpy(sphere(1.0, 10, 7, (2.0, 1.8, 1.2)), 0.2, 1.0, x), (x, y, 0.6), smooth=True)
    put(m, "DarkWood", box(1.6, 5, 1.0, 0.1), (98, -28, 0.5))
    # прилавок торговца под навесом, лицом к дороге (тег LandmarkTrader на деталь TraderCounter)
    sx0, sy0 = 50.0, 16.0
    put(m, "TraderCounter", box(2.2, 7.0, 3.2, 0.1), (sx0, sy0, 1.6))
    for sy in (-1, 1):
        for dx in (-1.5, 2.5):
            put(m, "Wood", cyl(0.25, 7.0, 6), (sx0 + dx, sy0 + sy * 4.0, 3.5))
    put(m, "Hide", box(6.0, 9.4, 0.3, 0.1), (sx0 + 0.5, sy0, 7.0), (0, R(-10), 0))
    put(m, "Snow", snowslab(5.8, 9.2, 0.6, 4.0), (sx0 + 0.5, sy0, 7.5), (0, R(-10), 0), smooth=True)
    for k in range(3):
        put(m, "Hide", lumpy(sphere(1.0, 10, 7, (1.0, 0.7, 0.45)), 0.08, 1.4, k), (sx0 + 0.2, sy0 - 2.2 + k * 2.2, 3.5), smooth=True)
    # вешала с рыбой
    rx, ry = 56.0, 34.0
    for sy in (-1, 1):
        rod(m, "Wood", (rx - 1.5, ry + sy * 4, 0), (rx, ry + sy * 4, 5.5), 0.2); rod(m, "Wood", (rx + 1.5, ry + sy * 4, 0), (rx, ry + sy * 4, 5.5), 0.2)
    rod(m, "Wood", (rx, ry - 4.3, 5.3), (rx, ry + 4.3, 5.3), 0.18)
    for k in range(6):
        y = ry - 3.2 + k * 1.28
        put(m, "FishSilver", sphere(1.0, 8, 5, (0.25, 0.45, 1.1)), (rx, y, 4.0), smooth=True)
    lantern_post(m, 42.0, -14.0); lantern_post(m, 42.0, 26.0)
    for (x, y, a, b, h, sd) in [(80, 30, 10, 8, 1.6, 1), (106, 4, 9, 12, 1.8, 2), (76, -36, 12, 6, 1.4, 3)]:
        put(m, "Snow", snowcap(a, b, h, sd), (x, y, 0), smooth=True)
    TARGET[m] = (72, 72, 25.4)
    NOTES[m] = ("Деревня оленеводов справа от дороги: 3 чума, костёр в центре (Ember — тег Campfire), тотем с рогами у дороги, "
                "загон (центр (96, -22) в Blender, 3 модели Deer ставит код), прилавок (TraderCounter — тег LandmarkTrader), вешала с рыбой.")
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 4. Ледокол во льду (~75 км)
def icebreaker():
    m = "Icebreaker"
    random.seed(41)
    cx = 64.0                    # ось корабля
    B, keel, deck = 14.0, -6.0, 15.0
    def beam(y):
        if y < -26:
            t = min(1.0, (-26 - y) / 38)
            return B * max(0.06, math.sqrt(1 - t * t))
        if y > 44:
            return B * (1 - 0.25 * (y - 44) / 16)
        return B
    def sec(b, zlo=keel):
        return [(-b, deck), (-b, 8), (-0.97 * b, 2), (-0.85 * b, -2), (-0.5 * b, -4.6), (0, zlo), (0.5 * b, -4.6), (0.85 * b, -2), (0.97 * b, 2), (b, 8), (b, deck)]
    def hull(y0, y1, n, M):
        ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
        red = loft([(y, [(cx + x, z) for x, z in sec(beam(y))]) for y in ys])
        dk = loft([(y, [(cx - beam(y) + 0.3, deck), (cx + beam(y) - 0.3, deck), (cx + beam(y) - 0.3, deck + 0.4), (cx - beam(y) + 0.3, deck + 0.4)]) for y in ys])
        put(m, "HullRed", xf(red, M)); put(m, "Deck", xf(dk, M))
        for s in (-1, 1):
            strip = loft([(y, [(cx + s * (beam(y) + 0.02), 7.5), (cx + s * (beam(y) + 0.32), 7.5), (cx + s * (beam(y) + 0.32), deck + 1.2), (cx + s * (beam(y) + 0.02), deck + 1.2)][::s]) for y in ys])
            put(m, "HullDark", xf(strip, M))
            rail = tube([(cx + s * (beam(y) - 0.4), y, deck + 2.6) for y in ys], 0.12, 5, caps=True)
            put(m, "Steel", xf(rail, M))
    # нос задран ледовым сжатием, корма стоит; между ними разлом с грузом
    Mbow = Matrix.Translation((0, -8, 0)) @ Matrix.Rotation(R(-7), 4, 'X') @ Matrix.Translation((0, 8, 0)) @ Matrix.Translation((0, 0, 1.5))
    Mst = Matrix.Translation((cx, 0, 0)) @ Matrix.Rotation(R(-4), 4, 'Y') @ Matrix.Translation((-cx, 0, 0))
    hull(-64, -8, 14, Mbow)
    hull(8, 60, 12, Mst)
    for y, M in ((-7.8, Mbow), (7.8, Mst)):                                  # тёмный разлом: видно трюм
        put(m, "DenDark", xf(box(2 * B - 4, 0.3, 14, 0.05), M @ Matrix.Translation((cx, y, 5.5))))
    def P(mat, bm, loc, M=Mst, rot=(0, 0, 0)):
        bm = xf(bm, Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4())
        put(m, mat, xf(bm, M))
    # надстройка на корме: мостик в два яруса, окна, труба, мачта
    P("White", box(24, 14, 9, 0.2), (cx, 36, deck + 4.9))
    P("White", box(18, 9, 6, 0.2), (cx, 34, deck + 12.4))
    P("Steel", box(26, 15, 0.5, 0.1), (cx, 36, deck + 9.6))
    P("Steel", box(20, 10, 0.5, 0.1), (cx, 34, deck + 15.6))
    P("Snow", snowslab(19.5, 9.5, 0.8, 1.0), (cx, 34, deck + 16.3))
    for k in range(6):
        P("Window", box(2.2, 0.2, 1.6), (cx - 7.5 + k * 3.0, 29.4, deck + 13.0))
    for k in range(4):
        P("Window", box(2.4, 0.2, 1.8), (cx - 7 + k * 4.6, 28.9, deck + 5.8))
    P("Yellow", cyl(3.0, 11, 14), (cx, 44, deck + 14.0))
    P("Red", cyl(3.06, 2.2, 14), (cx, 44, deck + 16.5))
    P("Coal", cyl(2.4, 0.4, 14), (cx, 44, deck + 19.4))
    P("Steel", cyl(0.35, 18, 6), (cx, 30, deck + 24.6))
    P("Steel", box(7, 0.3, 0.3), (cx, 30, deck + 29.5))
    P("Beacon", sphere(0.6, 8, 5), (cx, 30, deck + 33.8))
    for sx in (-1, 1):
        P("Window", sphere(0.4, 8, 5), (cx + sx * 3.3, 30, deck + 29.2))
    P("Snow", snowslab(22, 12, 1.0, 2.0), (cx, 50, deck + 0.9))
    # кран на носу
    MB = Mbow
    P("Yellow", cyl(1.1, 6, 10), (cx, -30, deck + 3.4), MB)
    P("Yellow", box(1.2, 16, 1.2, 0.1), (cx, -36, deck + 8.5), MB, (R(-28), 0, 0))
    rod(m, "Rope", MB @ Vector((cx, -43, deck + 12.0)), MB @ Vector((cx, -43, deck + 3.0)), 0.06, 4)
    P("Olive", box(4, 4, 3, 0.1), (cx, -43, deck + 1.9), MB)
    P("Snow", snowslab(16, 22, 1.0, 3.0), (cx, -38, deck + 0.9), MB)
    # лёд вокруг: торосы и плоская льдина
    put(m, "Ice", lumpy(box(48, 150, 1.2, 0.3, 3), 0.3, 0.1, 2.0), (cx, 0, 0.6), smooth=True)
    for k in range(16):
        a = 2 * PI * k / 16
        x = cx + math.cos(a) * 22 * (1.0 if math.cos(a) > 0 else 0.85); y = math.sin(a) * 60
        if x < 44:
            continue
        rk = rock_mesh(random.uniform(3, 5.5), (1.4, 0.9, 0.9), 50 + k, 1, rough=0.7, flat=0.4)
        put(m, "Ice", rk, (x, y, 0.8), (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), a))
    # разлом: груз высыпался на лёд (ящики LootCrate ставит код), сорванная палуба навесом
    put(m, "Deck", box(10, 13, 0.5, 0.1), (cx - 2, 0, 6.0), (0, R(28), R(8)))
    for (x, y, s, mat) in [(cx + 4, -2, 3.2, "Olive"), (cx + 8, 3, 2.6, "Rust"), (cx - 6, 4, 2.4, "DarkWood"), (cx + 1, 5, 2.0, "Olive")]:
        put(m, mat, box(s * 1.4, s, s, 0.1), (x, y, 1.2 + s / 2), (0, 0, random.uniform(-0.6, 0.6)))
    for k in range(4):
        put(m, "Rust", cyl(1.0, 2.8, 12), (cx + 10 + random.uniform(-1, 1), -4 + k * 2.4, 1.2 + 1.0), (PI / 2, 0, random.uniform(0, 3)), smooth=True)
    # волчье логово в сугробе у носа
    put(m, "Snow", lumpy(sphere(1.0, 16, 10, (9, 8, 6)), 0.5, 0.3, 4.0), (cx - 6, -70, 0.3), smooth=True)
    put(m, "DenDark", sphere(1.0, 12, 8, (3.2, 1.0, 2.6)), (cx - 12.6, -70, 2.2), (0, 0, PI / 2 - 0.4), smooth=True)
    for k in range(5):
        put(m, "White", cyl(0.18, 1.6, 5), (cx - 15 - k * 0.8, -72 + k * 1.1, 0.3), (PI / 2, 0, k * 0.9))
    TARGET[m] = (90, 150, 50)
    NOTES[m] = ("Ледокол, вмёрзший справа от дороги (ось корабля x = 64 в Blender, нос к -Y задран). Посередине разлом корпуса: "
                "груз на льду и сорванная палуба навесом — сюда код ставит 3–4 ящика LootCrate (вокруг (64, 0)). "
                "Волчье логово (DenDark — вход) у носа, около (52, -70): отсюда выбегает стая с альфа-волком. Beacon на мачте.")
    AUDIT_SKIP[m] = {"floating", "zfight"}

weather_station(); frozen_falls(); herders_village(); icebreaker()
finish("Landmarks", "Landmarks.blend")
