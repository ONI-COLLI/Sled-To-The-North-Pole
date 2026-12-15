# Природа по биомам (раздел 7). Запуск: blender --background --python nature_models.py -- Models\Nature [render]
# 1 единица = 1 stud, низ на z = 0. Модели ставятся сотнями — держим мало треугольников.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# ---------------------------------------------------------------- ярус ёлки + снег, лежащий точно на его гранях
def tier(r, h, n, seed, snow_frac=0.5, droop=0.22):
    random.seed(int(seed * 1000) + 7)
    star = [1.0 if i % 2 == 0 else 0.74 for i in range(n)]
    jit = [random.uniform(0.9, 1.1) for _ in range(n)]
    ang = [2 * math.pi * i / n + seed for i in range(n)]

    def pt(i, t, out=0.0):
        rr = r * star[i] * jit[i] * (1 - t)
        z = h * t - droop * h * (1 - t) * (1.0 if i % 2 == 0 else 0.35)
        d = Vector((math.cos(ang[i]), math.sin(ang[i]), 0))
        return d * (rr + out) + Vector((0, 0, z + out * 0.6))

    g = bmesh.new()
    bot = [g.verts.new(pt(i, 0)) for i in range(n)]
    apex = g.verts.new((0, 0, h))
    cen = g.verts.new((0, 0, h * 0.15))
    for i in range(n):
        j = (i + 1) % n
        g.faces.new((bot[i], bot[j], apex))
        g.faces.new((bot[j], bot[i], cen))
    bmesh.ops.recalc_face_normals(g, faces=g.faces[:])

    s = bmesh.new()
    off = r * 0.03
    ring = [s.verts.new(pt(i, 1 - snow_frac * (0.75 + 0.35 * random.random()) * (1.0 if i % 2 == 0 else 0.8), off)) for i in range(n)]
    top = s.verts.new((0, 0, h + off * 1.5))
    for i in range(n):
        s.faces.new((ring[i], ring[(i + 1) % n], top))
    bmesh.ops.recalc_face_normals(s, faces=s.faces[:])
    for f in s.faces:
        if f.normal.z < 0:
            f.normal_flip()
    bmesh.ops.solidify(s, geom=s.faces[:], thickness=r * 0.04)
    return g, s

def conifer(m, H, tiers, r0, r1, seed, trunk_r, snow_frac=0.5, n=14, base=0.16, ov=1.55):
    put(m, "Bark", cyl(trunk_r, H * 0.5, 8, r2=trunk_r * 0.6), (0, 0, H * 0.25), smooth=True)
    z = H * base
    span = H * (1 - base)
    th = span / tiers * ov
    for k in range(tiers):
        t = k / max(1, tiers - 1)
        r = r0 + (r1 - r0) * t
        h = th * (1 - 0.25 * t)
        zz = H * base + (span - th * 0.75) * t
        g, s = tier(r, h, n, seed + k * 1.37, snow_frac)
        put(m, "Needles", g, (0, 0, zz), (0, 0, k * 0.4), smooth=False)
        put(m, "Snow", s, (0, 0, zz), (0, 0, k * 0.4), smooth=True)
    put(m, "Snow", snowcap(trunk_r * 8, trunk_r * 7, H * 0.02 + 0.3, seed), (0, 0, -0.05), smooth=True)
    TARGET[m] = (r0 * 2, r0 * 2, H)

# ================================================================ Pine Forest
def pines():
    conifer("PineS", 15, 4, 4.8, 1.6, 0.3, 0.45, 0.85)
    conifer("PineM", 22, 5, 6.6, 1.8, 1.9, 0.6, 0.85)
    conifer("PineL", 30, 6, 8.4, 2.0, 3.7, 0.8, 0.85)
    for k, h in (("PineS", 15), ("PineM", 22), ("PineL", 30)):
        NOTES[k] = f"Ёлка {h} studs. Столкновение — только ствол (цилиндр), крона без CanCollide."

def pine_rock():
    m = "PineRock"
    rock = rock_mesh(3.5, (1.4, 1.1, 0.6), 2.2)
    sn = snow_on(rock, 3.5, 0.5, 2.2)
    put(m, "Rock", rock, (0, 0, 0), (0, 0, 0.4))
    put(m, "Snow", sn, (0, 0, 0), (0, 0, 0.4), smooth=True)
    TARGET[m] = (10, 8, 4.5)
    NOTES[m] = "Камень со снежной шапкой (снег повторяет грани)."

# ================================================================ Deep Taiga: высокие густые ели
def spruces():
    conifer("SpruceA", 40, 8, 9.0, 1.6, 5.1, 0.9, 0.8, n=16, base=0.1, ov=1.8)
    NOTES["SpruceA"] = "Высокая густая ель 40 studs, узкая."
    conifer("SpruceB", 46, 9, 9.8, 1.4, 8.3, 1.0, 0.98, n=16, base=0.08, ov=1.9)
    NOTES["SpruceB"] = "Ель 46 studs, сильно засыпана снегом."
    conifer("SpruceC", 34, 7, 10.0, 2.4, 11.9, 0.9, 0.6, n=12, base=0.14, ov=1.6)
    NOTES["SpruceC"] = "Ель 34 studs, широкая, мало снега."

# ================================================================ Frozen River
def ice_block(m, size, scale, seed, tilt):
    ice = rock_mesh(size, scale, seed, sub=1, rough=0.7, flat=0.4)
    sn = snow_on(ice, size, 0.6, seed, cuts=3, depth=0.6)
    put(m, "Ice", ice, (0, 0, 0), (tilt, 0, seed))
    put(m, "Snow", sn, (0, 0, 0), (tilt, 0, seed), smooth=True)
    TARGET[m] = (size * scale[0] * 2.2, size * scale[1] * 2.2, size * scale[2] * 1.8)

def ice_blocks():
    ice_block("IceBlockA", 3.5, (1.3, 1.0, 0.7), 1.1, 0.0)
    NOTES["IceBlockA"] = "Ледяная глыба ~9x7x4. Материал Ice, можно Transparency 0.1."
    ice_block("IceBlockB", 3.0, (0.9, 0.8, 1.4), 2.6, 0.15)
    NOTES["IceBlockB"] = "Ледяная глыба стоячая ~6x5x7."

def pressure_ridge():
    m = "PressureRidge"
    random.seed(77)
    L = 30.0
    for i in range(9):
        x = -L / 2 + 1.5 + i * (L - 3) / 8 + random.uniform(-0.6, 0.6)
        w = random.uniform(4.0, 6.5)
        h = random.uniform(4.5, 8.0) * (1 - 0.5 * abs(x) / L)
        slab = box(w, 1.6, h, 0.2)
        rx = random.choice((-1, 1)) * random.uniform(0.35, 0.7)
        rot = (rx, random.uniform(-0.2, 0.2), random.uniform(-0.3, 0.3))
        loc = (x, random.uniform(-1.2, 1.2), h * 0.32)
        put(m, "Ice", slab.copy(), loc, rot)
        sn = snow_on(slab, 2.0, 0.7, i, cuts=2, depth=0.5, fill=False)
        put(m, "Snow", sn, loc, rot, smooth=True)
    put(m, "Snow", snowcap(L * 0.9, 6.0, 1.0, 3.3), (0, 0, -0.1), smooth=True)
    TARGET[m] = (L, 9, 8)
    NOTES[m] = "Торосы: гряда ледяных плит 30 studs. Столкновение — Hull или выключить."

def bare_tree():
    m = "BareTree"
    random.seed(19)

    def branch(p, d, L, r, depth):
        q = p + d * L
        mid = p + d * L * 0.5 + Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)) * L * 0.08
        put(m, "Bark", tube([p, mid, q], r, 6 if depth < 2 else 5, caps=True), smooth=True)
        if depth >= 3:
            return
        for k in range(2 if depth else 3):
            a = random.uniform(0, 2 * math.pi)
            side = Vector((math.cos(a), math.sin(a), 0))
            nd = (d * 0.75 + side * random.uniform(0.45, 0.8)).normalized()
            branch(q, nd, L * random.uniform(0.55, 0.7), r * 0.6, depth + 1)
        if depth == 0:
            put(m, "Snow", sphere(r * 1.3, 8, 5, (1, 1, 0.4)), q + Vector((0, 0, r * 0.6)), smooth=True)

    branch(Vector((0, 0, 0)), Vector((0.05, 0, 1)).normalized(), 9.0, 0.7, 0)
    put(m, "Snow", snowcap(5.0, 4.5, 0.6, 1.0), (0, 0, -0.05), smooth=True)
    TARGET[m] = (14, 14, 20)
    NOTES[m] = "Голое дерево ~18 studs (берег реки)."

# ================================================================ Canyon: скалы-столбы и стены
def column(m, H, r, seed, lean=0.0):
    random.seed(int(seed * 100))
    z = 0.0
    k = 0
    while z < H - r * 0.6:
        t = z / H
        rr = r * (1.0 - 0.4 * t) * random.uniform(0.85, 1.1)
        hh = min(rr * random.uniform(1.1, 1.6), H - z + rr * 0.3)
        chunk = rock_mesh(rr, (1.0, random.uniform(0.8, 1.0), hh / rr * 0.6), seed + k * 1.7, rough=0.8, flat=0.5)
        sn = snow_on(chunk, rr, 0.6, seed + k, cuts=2)
        loc = (lean * z + random.uniform(-0.3, 0.3) * rr * 0.3, random.uniform(-0.2, 0.2) * rr, z)
        rot = (0, 0, random.uniform(0, 6.28))
        put(m, "Rock", chunk, loc, rot)
        put(m, "Snow", sn, loc, rot, smooth=True)
        z += hh * 0.72
        k += 1
    put(m, "Snow", snowcap(r * 3.2, r * 3.0, 1.2, seed), (0, 0, -0.1), smooth=True)
    TARGET[m] = (r * 3, r * 3, H + 2)

def pillars():
    column("PillarA", 30, 5.0, 1.3)
    column("PillarB", 42, 6.0, 2.9, lean=0.04)
    column("PillarC", 22, 7.0, 4.4)
    column("PillarD", 36, 4.0, 6.1, lean=-0.05)
    for k in ("PillarA", "PillarB", "PillarC", "PillarD"):
        NOTES[k] = "Скала-столб каньона; на уступах лежит снег. Столкновение — Hull."

def canyon_wall():
    m = "CanyonWall"
    L, T, H = 80.0, 10.0, 40.0
    bm = box(L, T, H)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=9, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co
        zt = (z + H / 2) / H
        if y < 0 and -H / 2 + 0.1 < z < H / 2 - 0.1:
            strata = 1.6 * ((zt * 6) % 1.0)                    # слои-уступы
            v.co.y -= 3.0 * noise.noise(Vector((x / 14, 0.3, z / 9))) + strata - 1.6
        if z > H / 2 - 0.1:
            v.co.z += 2.0 * noise.noise(Vector((x / 10, y / 6, 2.0)))
    for v in bm.verts:
        v.co.z += H / 2
    bm.normal_update()
    put(m, "Rock", bm.copy(), (0, 0, 0))
    put(m, "Snow", snow_on(bm, 8.0, 0.6, 3.3, cuts=0, depth=1.0), (0, 0, 0), smooth=True)
    TARGET[m] = (L, T + 6, H + 3)
    NOTES[m] = "Кусок стены каньона 80x40, лицо в -Y, ставится цепочкой вдоль дороги. Столкновение — Box."

# ================================================================ Rocky Pass
def pass_boulders():
    for name, size, sc, seed in (("PassBoulderA", 6.0, (1.3, 1.0, 0.8), 3.1), ("PassBoulderB", 4.5, (1.0, 1.3, 1.0), 5.9)):
        rock = rock_mesh(size, sc, seed)
        sn = snow_on(rock, size, 0.58, seed)
        put(name, "Rock", rock, (0, 0, 0), (0, 0, seed))
        put(name, "Snow", sn, (0, 0, 0), (0, 0, seed), smooth=True)
        put(name, "Snow", snowcap(size * 2.8, size * 2.4, size * 0.2, seed), (0, 0, -0.05), smooth=True)
        TARGET[name] = (size * sc[0] * 2.4, size * sc[1] * 2.4, size * sc[2] * 1.8)
        NOTES[name] = f"Крупный валун у дороги ~{round(size * sc[0] * 2)} studs (декор, CanCollide off)."

def rock_ledge():
    m = "RockLedge"
    for i, (x, y, z, s) in enumerate(((0, 0, 0, 1.0), (3.0, 2.5, 3.2, 0.8), (-2.0, 4.5, 6.0, 0.65))):
        slab = rock_mesh(7.0 * s, (1.8, 1.1, 0.45), 4.0 + i, rough=0.6, flat=0.5)
        sn = snow_on(slab, 7.0 * s, 0.6, i)
        put(m, "Rock", slab, (x, y, z), (0, 0, 0.3 * i))
        put(m, "Snow", sn, (x, y, z), (0, 0, 0.3 * i), smooth=True)
    TARGET[m] = (26, 18, 12)
    NOTES[m] = "Скальный выступ: три плиты лесенкой, снег на верхних гранях."

# ================================================================ Для всех биомов
def bush():
    m = "Bush"
    for i, (x, y, s) in enumerate(((0, 0, 1.0), (1.4, 0.6, 0.75), (-1.2, 0.5, 0.7), (0.3, -1.1, 0.6))):
        b = lumpy(ico(1.6 * s, 2, (1.1, 1.0, 0.8)), 0.25 * s, 1.4, i * 2.3, keep_bottom=False)
        put(m, "Needles", b.copy(), (x, y, 1.0 * s), (0, 0, i), smooth=False)
        put(m, "Snow", snow_on(b, 1.6 * s, 0.62, i, cuts=1, depth=0.8), (x, y, 1.0 * s), (0, 0, i), smooth=True)
    TARGET[m] = (5, 4.5, 3)
    NOTES[m] = "Куст хвойный, CanCollide off."

def stump():
    m = "Stump"
    put(m, "Bark", lumpy(cyl(1.2, 1.8, 12, r2=1.05), 0.08, 2.0, 1.0), (0, 0, 0.9), smooth=True)
    put(m, "LightWood", cyl(1.0, 0.06, 12), (0, 0, 1.81))
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.4
        put(m, "Bark", tube([(math.cos(a) * 0.8, math.sin(a) * 0.8, 0.6), (math.cos(a) * 1.7, math.sin(a) * 1.7, 0.15), (math.cos(a) * 2.2, math.sin(a) * 2.2, -0.1)], 0.32, 6), smooth=True)
    put(m, "Snow", snowcap(1.9, 1.6, 0.35, 2.0), (0.15, 0.1, 1.84), smooth=True)
    put(m, "Snow", snowcap(5.0, 4.6, 0.6, 3.0), (0, 0, -0.05), smooth=True)
    TARGET[m] = (5, 5, 2.4)
    NOTES[m] = "Пень. Столкновение — цилиндр."

def snowdrift_long():
    m = "SnowdriftLong"
    d = lumpy(ico(1.0, 3, (12.0, 4.0, 2.6)), 0.5, 0.35, 4.4)
    for v in d.verts:
        if v.co.z < 0:
            v.co.z = 0
        v.co.z *= 1 + 0.25 * math.sin(v.co.x * 0.35)
    put(m, "Snow", d, (0, 0, 0), smooth=True)
    TARGET[m] = (25, 8, 3.5)
    NOTES[m] = "Длинный сугроб вдоль дороги (25 studs). Короткие сугробы — SnowdriftA/B из лобби."

def icicles():
    m = "IcicleRow"
    L = 8.0
    top = 3.0
    put(m, "Snow", lumpy(box(L, 1.4, 0.6, 0.25, 3), 0.08, 1.5, 2.0, keep_bottom=False), (0, 0, top + 0.3), smooth=True)
    random.seed(5)
    x = -L / 2 + 0.3
    while x < L / 2 - 0.3:
        ln = random.uniform(0.8, 2.6)
        r = random.uniform(0.12, 0.22)
        put(m, "Ice", cyl(r, ln, 6, r2=0.02), (x, random.uniform(-0.3, 0.3), top - ln / 2 + 0.05), (math.pi, 0, 0), smooth=True)
        x += random.uniform(0.35, 0.7)
    TARGET[m] = (L, 1.4, 3.2)
    NOTES[m] = "Ряд сосулек 8 studs: вешается под крышу, на край скалы или моста. Модель стоит на z=0 (низ самой длинной сосульки ~0.4), полка снега на z=3–3.6."

pines(); pine_rock(); spruces(); ice_blocks(); pressure_ridge(); bare_tree()
pillars(); canyon_wall(); pass_boulders(); rock_ledge()
bush(); stump(); snowdrift_long(); icicles()
finish("Nature", "Nature.blend")
