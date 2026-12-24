# Новые местности (раздел Wilds): горячие источники, грибной лес, часовой завод. Запуск: sh blender/fast_build.sh Wilds blender/hq_wilds.py 10
# 1 единица = 1 stud, низ на z = 0, перёд и вход смотрят в -Y (к дороге). Ворота (SpringGate, MushArch, GearArch): дорога вдоль Y, свободно |x| <= 36.
# Движутся (Shared.Movers): RollGear — начало в центре, ось вдоль Y, PressHead — низ бойка на z = 0.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq import *
import kit
import sculpt as sc
V = Vector; PI = math.pi; R = math.radians; HP = PI / 2
PALETTE.update({
    "Sand": ((236, 200, 138), "Sand"), "SandA": ((222, 164, 98), "Sandstone"), "SandB": ((198, 126, 74), "Sandstone"), "SandC": ((240, 200, 142), "Sandstone"), "Cactus": ((70, 142, 84), "Grass"), "CactusDark": ((48, 110, 70), "Grass"),
    "Flower": ((255, 104, 150), "SmoothPlastic"), "FlowerY": ((255, 210, 80), "SmoothPlastic"), "PalmTrunk": ((150, 108, 66), "Slate"), "Leaf": ((74, 158, 74), "Grass"), "LeafDark": ((48, 122, 62), "Grass"), "Coco": ((96, 62, 40), "Fabric"),
    "Oasis": ((64, 196, 206), "SmoothPlastic"), "Gold": ((255, 205, 80), "Metal"), "Lapis": ((40, 92, 190), "SmoothPlastic"), "Lamp": ((255, 206, 110), "Neon"), "Reed": ((130, 160, 74), "Grass"),
    "Lime": ((246, 236, 214), "Limestone"), "LimeOrange": ((238, 166, 88), "Limestone"), "LimeYellow": ((248, 214, 110), "Limestone"), "Turq": ((74, 210, 214), "SmoothPlastic"), "TurqDeep": ((28, 132, 176), "SmoothPlastic"), "Algae": ((104, 176, 96), "SmoothPlastic"), "Bubble": ((214, 250, 250), "SmoothPlastic"),
    "Torii": ((214, 62, 44), "SmoothPlastic"), "ToriiDark": ((52, 46, 52), "SmoothPlastic"), "Stone": ((136, 140, 150), "Slate"), "StoneDark": ((98, 102, 116), "Slate"), "Tile": ((58, 78, 104), "SmoothPlastic"), "Rope": ((222, 200, 150), "Fabric"), "Paper": ((255, 240, 214), "SmoothPlastic"), "Ice": ((178, 226, 250), "Ice"), "Cloth": ((44, 84, 150), "Fabric"),
    "Stem": ((236, 222, 204), "SmoothPlastic"), "StemDark": ((196, 176, 170), "SmoothPlastic"), "CapTeal": ((26, 150, 160), "SmoothPlastic"), "CapViolet": ((128, 78, 200), "SmoothPlastic"), "CapPink": ((226, 86, 150), "SmoothPlastic"), "Gill": ((206, 180, 226), "SmoothPlastic"),
    "GlowTeal": ((110, 255, 226), "Neon"), "GlowViolet": ((206, 140, 255), "Neon"), "Root": ((98, 74, 70), "Slate"), "Moss": ((70, 138, 104), "Grass"), "Pod": ((174, 196, 84), "SmoothPlastic"), "PodDark": ((112, 132, 54), "SmoothPlastic"),
    "Brass": ((226, 176, 82), "Metal"), "Copper": ((196, 112, 72), "Metal"), "Steel": ((120, 130, 146), "Metal"), "SteelDark": ((60, 66, 80), "Metal"), "Hazard": ((255, 196, 0), "SmoothPlastic"), "Black": ((34, 34, 40), "SmoothPlastic"),
    "ToyRed": ((214, 48, 52), "SmoothPlastic"), "ToyBlue": ((52, 116, 214), "SmoothPlastic"), "ToyGreen": ((58, 164, 96), "SmoothPlastic"), "ToyYellow": ((255, 204, 70), "SmoothPlastic"), "ToyWhite": ((250, 246, 238), "SmoothPlastic"), "Skin": ((244, 196, 160), "SmoothPlastic"),
    "BrickRed": ((156, 74, 60), "Slate"), "Snow": ((246, 250, 255), "Snow"), "Melon": ((240, 74, 78), "SmoothPlastic"), "MelonRind": ((52, 142, 70), "SmoothPlastic"), "MelonPale": ((226, 240, 190), "SmoothPlastic"), "WaterBlue": ((62, 156, 232), "SmoothPlastic"), "PopBlue": ((96, 206, 255), "Ice"), "PopPink": ((255, 130, 180), "Ice"), "Foam": ((240, 250, 255), "SmoothPlastic")})
for k in ("Lamp", "GlowTeal", "GlowViolet"): EMISSIVE.add(k)
RU = {}
def quat(d): return V(d).normalized().to_track_quat('Z', 'Y').to_euler()
def bar(m, mat, a, b, r, n=8, r2=None):
    a, b = V(a), V(b); L = (b - a).length; r2 = r2 or r; e = min(r, r2) * .25; P(m, mat, sk.lathe([(r - e, 0), (r, e), (r2, L - e), (r2 - e, L)], n), a, quat(b - a), ax=2)
def bx(m, mat, sx, sy, sz, loc, rot=(0, 0, 0), r=.12): P(m, mat, rbox(sx, sy, sz, r), loc, rot)
def turn(m, mat, prof, loc, rot=(0, 0, 0), n=16, **k): P(m, mat, sk.lathe(prof, n, **k), loc, rot, grain=(1, 0, 0) if mat in WOODS else None)
def sph(r, n=12, k=8): return kit.ico(r, 2) if n <= 8 else sk._sphere(r, n, k, (1, 1, 1))     # ровно столько граней, сколько просим
def ball(m, mat, r, loc, n=12, k=8): P(m, mat, sph(r, n, k), loc)
def slab(m, mat, sx, sy, sz, loc, seed=1, rot=(0, 0, 0), w=.03):
    """тёсаный камень: коробка со сдвинутыми углами"""
    q = random.Random(seed); bm = kit.box(sx, sy, sz, .07 * min(sx, sy, sz), 1); f = {}
    for v in bm.verts:
        o = f.setdefault(tuple(int(c > 0) for c in v.co), V((q.uniform(-1, 1) * sx, q.uniform(-1, 1) * sy, q.uniform(-1, 1) * sz)) * w); v.co += o
    P(m, mat, bm, loc, rot)
def wob(r, z, n, seed, k=.1, c=(0, 0), sy=1):
    """неровный круг"""
    return [(c[0] + r * w * math.cos(a), c[1] + sy * r * w * math.sin(a), z) for a in [2 * PI * i / n for i in range(n)] for w in [1 + k * math.sin(2 * a + seed) + k * .6 * math.sin(3 * a + 2.3 * seed)]]
def blob(m, mat, prof, seed=1.0, n=16, k=.1, c=(0, 0, 0), sy=1):
    """неровное тело вращения: prof — (радиус, высота) снизу вверх"""
    P(m, mat, loft([[(x + c[0], y + c[1], z + c[2]) for x, y, z in wob(r, z, n, seed, k, sy=sy)] for r, z in prof]))
def dune(m, sx, sy, h, loc=(0, 0, -.3), seed=2.0, mat="Sand", n=20): P(m, mat, snow_pad(sx, sy, h, seed, n), loc)
def cog(m, mat, z, r, t, loc, rot=(0, 0, 0), hub=None, spokes=5):
    """шестерня: обод, спицы, ступица; ось по Y"""
    M = Matrix.Translation(V(loc)) @ Euler(rot).to_matrix().to_4x4()
    P(m, mat, gear(z, r * .84, r, t, r * .62), loc, rot); h = hub or mat
    for i in range(spokes):
        a = 2 * PI * i / spokes; q = M @ V((r * .38 * math.cos(a), 0, r * .38 * math.sin(a)))
        P(m, h, rbox(r * .66, t * .6, r * .15, .05), q, (Euler(rot).to_matrix() @ Euler((0, -a, 0)).to_matrix()).to_euler())
    P(m, h, sk.lathe([(r * .2, -t * .62), (r * .22, -t * .5), (r * .22, t * .5), (r * .2, t * .62)], 14), loc, (Euler(rot).to_matrix() @ Euler((-HP, 0, 0)).to_matrix()).to_euler())

# ================================================================ пустыня
def _scaled(bm, x, y, z):
    for v in bm.verts: v.co = V((v.co.x * x, v.co.y * y, v.co.z * z))
    return bm

# ================================================================ горячие источники
def basin(m, c, r, h, seed, water="Turq", mats=("LimeOrange", "Lime"), n=18):
    """чаша террасы: наплывы снаружи, вода внутри"""
    blob(m, mats[0], [(r * .72, -.5), (r * .8, h * .35), (r * .95, h * .7), (r * 1.0, h * .84)], seed, n, .08, c); blob(m, mats[1], [(r * 1.0, h * .82), (r * 1.06, h * .92), (r * 1.0, h), (r * .88, h * .97), (r * .84, h * .82)], seed, n, .08, c)
    P(m, water, loft([[(x + c[0], y + c[1], z + c[2]) for x, y, z in wob(r * .9, h * z_, n, seed, .08)] for z_ in (.84, .9)]))
    q = random.Random(int(seed * 10))
    for i in range(int(n * .7)): a = 2 * PI * i / (n * .7) + q.uniform(-.1, .1); w = 1 + .08 * math.sin(2 * a + seed) + .048 * math.sin(3 * a + 2.3 * seed); L = h * q.uniform(.3, .6); P(m, mats[1], sk.lathe([(.03, -L), (r * .07, -L * .4), (r * .1, 0)], 6), (c[0] + r * w * math.cos(a), c[1] + r * w * math.sin(a), c[2] + h * .9))
def springs():
    m = "TerraceA"; basin(m, (0, 0, 0), 6.4, 2.6, 1); basin(m, (1.8, 1.6, 2.2), 4.4, 2.6, 3, mats=("LimeYellow", "Lime")); basin(m, (2.8, 2.6, 4.6), 2.8, 2.4, 5); basin(m, (-5.6, -2.2, -.4), 3.0, 1.9, 7, "TurqDeep", ("LimeYellow", "Lime")); dune(m, 21, 18, 1.2, (0, 0, -.6), 2, "Lime"); RU[m] = "Известковые террасы"
    m = "TerraceB"; blob(m, "LimeOrange", [(4.8, -.5), (3.4, 1.5), (3.0, 4), (3.6, 6)], 2, 14); basin(m, (0, 0, 5.2), 5.4, 2.2, 4, mats=("LimeOrange", "Lime")); basin(m, (4.6, -2, -.2), 3.4, 2.0, 6, mats=("LimeYellow", "Lime"))
    for i in range(7): a = i * .9; P(m, "Lime", sk.lathe([(.05, 0), (.35, 1.4), (.5, 3)], 6), (4.4 * math.cos(a), 4.4 * math.sin(a), 2.8))
    dune(m, 17, 15, 1.1, (0, 0, -.6), 5, "Lime"); RU[m] = "Каменный гриб с водой"
    m = "SteamCone"; C = ("LimeOrange", "LimeYellow", "Lime", "LimeOrange", "Lime"); pr = [(4.6, -.4), (3.7, 1.1), (2.9, 2.3), (2.2, 3.6), (1.7, 4.9), (1.4, 6.0)]
    for i, (a, b) in enumerate(zip(pr, pr[1:])): blob(m, C[i], [a, (a[0] * 1.03, a[1] + .25), (b[0] * 1.02, b[1] - .15), (b[0] * .92, b[1])], 2 + i * .1, 14)
    blob(m, "Lime", [(1.4, 5.8), (1.6, 6.3), (1.1, 6.5), (.8, 5.6)], 2.4, 14); turn(m, "TurqDeep", [(1.0, 0), (0, .05)], (0, 0, 5.9), n=12, caps=False)
    for i in range(6): a = 2 * PI * i / 6 + .3; slab(m, "LimeYellow", 1.6, 1.2, 1, (5 * math.cos(a), 5 * math.sin(a), .2), i, (0, 0, a), .1)
    RU[m] = "Паровой конус"
    m = "SpringGate"
    for s in (-1, 1):
        x = s * 41; bar(m, "Torii", (x, 0, 1), (x - s * 2.2, 0, 39), 1.9, 16, 1.6); turn(m, "ToriiDark", [(2.5, 0), (2.6, .3), (2.4, 3.6), (2.0, 3.9)], (x, 0, .4)); slab(m, "Stone", 7.6, 7.6, 2.4, (x, 0, -.4), 3 + s, w=.02)
        for y in (-1, 1): bar(m, "Torii", (x, y * 5.4, .5), (x - s * .5, y * 5, 11), .95, 10); bx(m, "ToriiDark", 2.4, 2.4, .6, (x - s * .5, y * 5, 11.2), r=.1); turn(m, "ToriiDark", [(1.3, 0), (1.3, 1.6), (1.1, 1.8)], (x, y * 5.4, .2), n=10)
        for z in (5, 8.6): bx(m, "Torii", .9, 13, 1.1, (x - s * z * .055, 0, z), r=.12)
        dune(m, 15, 20, 1.3, (x, 0, -1.1), 2 + s, "Lime", 14)
    bx(m, "Torii", 88, 2.2, 2.4, (0, 0, 31.4), r=.25)
    P(m, "ToriiDark", loft([[(x, -2, z), (x, 2, z), (x, 2.3, z + 1.7), (x, -2.3, z + 1.7)] for x, z in [(u * 50, 40.2 + 3.4 * abs(u) ** 2.6) for u in (-1, -.85, -.65, -.4, 0, .4, .65, .85, 1)]])); P(m, "Torii", loft([[(x, -1.5, z), (x, 1.5, z), (x, 1.5, z + 2), (x, -1.5, z + 2)] for x, z in [(u * 47, 38.3 + 3.0 * abs(u) ** 2.6) for u in (-1, -.8, -.5, 0, .5, .8, 1)]]))
    bx(m, "Torii", 5, 1.6, 6.6, (0, 0, 35.4), r=.2); bx(m, "Gold", 3.6, .4, 4.8, (0, -.9, 35.4), r=.1); P(m, "Turq", sk.lathe([(1.2, 0), (0, .2)], 16, caps=False), (0, -1.1, 35.4), (HP, 0, 0))
    pts = [(x, -1.6, 29.6 - 3.2 * (1 - (x / 34) ** 2)) for x in range(-34, 35, 8)]; P(m, "Rope", rod(pts, .62, 8, 2))
    for i in range(1, 8): x, y, z = pts[i]; P(m, "Paper", plate([(-.7, 0), (.7, 0), (.2, -1.3), (1.0, -1.3), (-.3, -3.4), (-.2, -1.9), (-1, -1.9)][::-1], .14, None, .03), (x, -1.6, z - .4)) if i != 4 else None
    for s in (-1, 1): turn(m, "Gold", [(1.1, 0), (1.0, 1.0), (.5, 1.6), (.1, 1.7)], (s * 8, -1.6, 24.2), n=12); bar(m, "Rope", (s * 8, -1.6, 25.8), (s * 8, -1.6, 26.8), .14, 6)
    RU[m] = "Ворота тории"
    m = "SpringPool"
    Z = [("LimeOrange", 15.5, 14.0, .0, .5), ("LimeYellow", 14.1, 12.2, .42, .5), ("Algae", 12.3, 10.4, .4, .46), ("Turq", 10.5, 6.5, .38, .44)]
    for mat, a, b, z0, z1 in Z: P(m, mat, loft([wob(a, z0, 26, 3, .07), wob(b, z1, 26, 3, .07)], caps=False))
    P(m, "TurqDeep", loft([wob(6.6, .2, 26, 3, .07), wob(6.5, .45, 26, 3, .07)]))
    for i in range(10): a = 2 * PI * i / 10 + .2; slab(m, ("Stone", "Lime", "StoneDark")[i % 3], 2.6, 2, 1.6, (15 * math.cos(a), 15 * math.sin(a), .4), i, (0, 0, a), .1)
    for i in range(12): a = i * 2.4; r_ = 1.5 + .7 * i; ball(m, "Bubble", .25 + .04 * (i % 5), (r_ * math.cos(a), r_ * math.sin(a), .5), 8, 5)
    basin(m, (-9.5, 12.5, 0), 3.4, 3.2, 3, mats=("LimeYellow", "Lime")); basin(m, (-5, 14.5, 0), 2.6, 2.0, 5); RU[m] = "Радужный источник"
    m = "BoilPool"
    P(m, "LimeOrange", loft([wob(9.2, -.2, 20, 1, .07), wob(8.4, .4, 20, 1, .07), wob(7.4, .5, 20, 1, .07), wob(6.9, .1, 20, 1, .07)])); P(m, "Turq", loft([wob(7.2, .1, 20, 1, .07), wob(7.1, .22, 20, 1, .07)])); P(m, "TurqDeep", loft([wob(4.2, .2, 14, 2, .1), wob(4.1, .27, 14, 2, .1)]))
    q = random.Random(5)
    for i in range(14): a = i * 2.4; r_ = 1 + .42 * i; ball(m, "Bubble", q.uniform(.25, .7), (r_ * math.cos(a), r_ * math.sin(a), .24), 8, 5)
    RU[m] = "Кипящая лужа"

    m = "Bathhouse"     # купальня 30 x 20: слева ледяная купель, справа лавки, вход в середине
    for i in range(11): bx(m, "Wood", 30, 1.86, .6, (0, -9.4 + i * 1.88, 1.0), r=.05)
    for x in (-14, -5, 5, 14):
        for y in (-9.4, 9.4): bar(m, "Torii", (x, y, 0), (x, y, 10.6), .62, 12); turn(m, "ToriiDark", [(1, 0), (1, 1.2), (.8, 1.4)], (x, y, 0), n=10)
    for y in (-9.4, 9.4): bx(m, "Torii", 30, .9, 1.0, (0, y, 10.2), r=.1)
    for x in (-14, 14): bx(m, "Torii", .9, 19, 1.0, (x, 0, 10.2), r=.1)
    # задняя стена и бока: бумажные ширмы в рамах
    for x0, x1 in ((-13.4, -5.6), (-4.4, 4.4), (5.6, 13.4)):
        w = x1 - x0; c = (x0 + x1) / 2; bx(m, "Paper", w, .2, 8, (c, 9.4, 5.6), r=.04); [bx(m, "DarkWood", w, .36, .3, (c, 9.4, z), r=.05) for z in (1.6, 4.2, 6.8, 9.4)]; [bx(m, "DarkWood", .28, .36, 8, (x0 + w * k / 3, 9.4, 5.6), r=.05) for k in range(4)]
    for s in (-1, 1):
        bx(m, "Paper", .2, 11, 8, (s * 14, 3.4, 5.6), r=.04); [bx(m, "DarkWood", .36, 11, .3, (s * 14, 3.4, z), r=.05) for z in (1.6, 5.4, 9.4)]; [bx(m, "DarkWood", .36, .28, 8, (s * 14, -2 + k * 3.6, 5.6), r=.05) for k in range(4)]
    def hip(z, hx, hy, rise, inn):     # крыша с загнутыми углами
        def rg(k, dz):
            X, Y = hx * k + inn[0] * (1 - k), hy * k + inn[1] * (1 - k); o = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                nx, ny = {(-1, -1): (1, -1), (1, -1): (1, 1), (1, 1): (-1, 1), (-1, 1): (-1, -1)}[(a, b)]
                for t in (0, .3, .7): u, v = a + (nx - a) * t, b + (ny - b) * t; e = (2 * abs(t - .5)) ** 3; o.append((u * X, v * Y, z + dz + 1.7 * k ** 3 * e))
            return o
        K = (1, .82, .6, .35, 0); g = lambda k: rise * (1 - k) ** 1.45
        P(m, "Tile", loft([rg(1, -.5)] + [rg(k, g(k)) for k in K])); 
        for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): P(m, "ToriiDark", sweep([(a * (hx * k + inn[0] * (1 - k)), b * (hy * k + inn[1] * (1 - k)), z + g(k) + 1.7 * k ** 3 + .1) for k in K], ov(.8, .7, 8), None, 2))
    hip(11.2, 19, 14, 5.4, (8, 4)); bx(m, "Paper", 15, 7, 2.6, (0, 0, 17.4), r=.1); [bx(m, "Torii", .5, 7.4, 2.8, (x, 0, 17.4), r=.06) for x in (-7.4, -3.7, 0, 3.7, 7.4)]; hip(18.8, 11.5, 7, 4.4, (6, .5)); bx(m, "ToriiDark", 13, 1.2, 1.0, (0, 0, 23.4), r=.2); [P(m, "Gold", sweep([(s * 6, 0, 23.6), (s * 7, 0, 24.2), (s * 6.8, 0, 25.6)], ov(.6, .6, 8), [1, .8, .2], 3)) for s in (-1, 1)]
    # купель со льдом
    for i in range(16): a = 2 * PI * i / 16; bx(m, "LightWood", 1.86, .45, 3.0, (-8.4 + 4.5 * math.cos(a), 3.4 + 4.5 * math.sin(a), 2.6), (0, 0, a + HP), .06)
    for z in (1.9, 3.5): P(m, "Brass", ring(4.8, .14, 28, 5), (-8.4, 3.4, z))
    turn(m, "WaterBlue", [(4.4, 0), (4.4, .1)], (-8.4, 3.4, 3.3), n=22)
    for i, (x, y, s) in enumerate(((-10, 4.6, 1.5), (-7.2, 5.2, 1.2), (-8.6, 2.2, 1.7), (-6.4, 2.6, 1.0), (-10.8, 2.4, 1.0))): slab(m, "Ice", s, s, s, (x, y, 3.5), i, (.3 * i, .5, i), .05)
    # лавки, полотенца, кадки, занавеска
    bx(m, "LightWood", 2.4, 9, .35, (11.6, 3.6, 2.9), r=.06); [bx(m, "DarkWood", 2, .5, 1.6, (11.6, y, 1.9), r=.06) for y in (0, 3.6, 7.2)]
    for i in range(3): bx(m, ("Cloth", "Paper", "Torii")[i], 1.7, 1.2, .5, (11.6, 1 + i * 2.2, 3.35), r=.18)
    for x, y in ((8.2, 7), (6.2, 7.6)): turn(m, "SandC", [(.7, 0), (.95, 1.5), (.8, 1.5), (.62, .3)], (x, y, 1.3), n=12); P(m, "Brass", ring(.88, .07, 14, 5), (x, y, 2.2))
    for i in range(4): bx(m, "Cloth", 2.0, .16, 2.9, (-3.3 + i * 2.2, -9.4, 8.3), (.05 * (i % 2), 0, 0), .05); P(m, "Paper", sk.lathe([(.5, 0), (0, .05)], 12, caps=False), (-3.3 + i * 2.2, -9.52, 8.2), (HP, 0, 0))
    for s in (-1, 1):
        for x in (6.8, 13): ball(m, "Lamp", .9, (s * x, -10.6, 8.2), 12, 8); turn(m, "ToriiDark", [(.5, 0), (.5, .3)], (s * x, -10.6, 9.0), n=10); turn(m, "ToriiDark", [(.5, 0), (.5, .3)], (s * x, -10.6, 7.15), n=10)
    for i in range(2): slab(m, "Stone", 9 - i, 2.4, .7, (0, -11.6 - i * 2.2, .6 - i * .4), i, w=.02)
    dune(m, 46, 36, 1.2, (0, 0, -1), 4, "Lime", 24); RU[m] = "Купальня: горячие источники"

# ================================================================ грибной лес
def mush(m, loc, h, r, cap="CapTeal", glow="GlowTeal", lean=(0, 0), seed=1, stem=None, n=18, spots=9, flat=.55):
    """гриб: изогнутая ножка с юбкой, шляпка с пластинками и светящимися пятнами"""
    x, y, z = loc; q = random.Random(seed); s0 = stem or r * .26; top = V((x + lean[0], y + lean[1], z + h)); hc = r * flat
    P(m, "Stem", sweep([(x, y, z - .4), (x + lean[0] * .1, y + lean[1] * .1, z + h * .3), (x + lean[0] * .5, y + lean[1] * .5, z + h * .68), top + V((0, 0, hc * .2))], ov(2 * s0, 2 * s0, 10), [1.5, .95, .82, .9], 3))
    k = V((x + lean[0] * .62, y + lean[1] * .62, z + h * .76)); P(m, "StemDark", sk.lathe([(s0 * .8, .3), (s0 * 1.25, .1), (s0 * 1.9, -s0 * 1.0), (s0 * 1.7, -s0 * .9), (s0 * .8, 0)], 10), k)
    pr = [(r * .97, -hc * .12), (r, 0), (r * .93, hc * .32), (r * .72, hc * .68), (r * .4, hc * .92), (r * .02, hc)]
    P(m, cap, sk.lathe(pr, n), top); P(m, "Gill", sk.lathe([(s0 * .9, hc * .3), (r * .55, hc * .12), (r * .96, -hc * .1)], n, caps=False), top)
    P(m, glow, ring(r * .985, r * .035, n, 4), top + V((0, 0, -hc * .1)))
    for i in range(spots):
        t = (.25 + .6 * ((i * .382) % 1)); a = i * 2.4 + seed; rr = r * t; zz = hc * math.sqrt(max(0, 1 - (t * .98) ** 2.3)); nr = V((math.cos(a) * t * flat * 1.7, math.sin(a) * t * flat * 1.7, 1)); w = r * q.uniform(.07, .14)
        P(m, glow, sk.lathe([(w, -.08 * r * .3), (w * .9, w * .25), (0, w * .42)], 8, caps=False), top + V((math.cos(a) * rr, math.sin(a) * rr, zz - .01 * r)), quat(nr))
def mushrooms():
    m = "MushA"; mush(m, (0, 0, 0), 21, 7.6, "CapTeal", "GlowTeal", (2.2, .6), 2, 1.5, 22, 13); mush(m, (3.4, -2, 0), 7, 2.7, "CapTeal", "GlowTeal", (1, -.6), 3, .6, 14, 5); mush(m, (-3, 1.6, 0), 4.6, 1.9, "CapViolet", "GlowViolet", (-.8, .4), 5, .5, 12, 4); dune(m, 10, 9, .9, seed=2, mat="Moss", n=14); RU[m] = "Большой светящийся гриб"
    m = "MushB"
    for i, (x, y, h, r) in enumerate(((0, 0, 13, 2.6), (2.6, 1.0, 9.5, 2.1), (-2.4, .8, 10.8, 2.2), (1.0, -2.4, 6.6, 1.7), (-1.6, -2.2, 5, 1.4), (3.6, -1.4, 4.4, 1.2))): mush(m, (x, y, 0), h, r, "CapViolet", "GlowViolet", (x * .5, y * .5), i, .42, 13, 5, .95)
    dune(m, 10, 9, .8, seed=4, mat="Moss", n=14); RU[m] = "Семейка колокольчиков"
    m = "MushC"; mush(m, (0, 0, 0), 8.6, 7.4, "CapPink", "GlowViolet", (.6, 0), 4, 1.7, 22, 11, .42); mush(m, (5, 3, 0), 4.6, 3.2, "CapPink", "GlowViolet", (1.0, .4), 6, .8, 15, 6, .45); dune(m, 11, 10, .8, seed=6, mat="Moss", n=14); RU[m] = "Широкий гриб"
    m = "MushArch"; q = random.Random(3)
    for j, (o, r0) in enumerate(((0, 3.2), (2.1, 2.2), (4.2, 1.9))):
        pts = []
        for i in range(13): t = PI * i / 12; tw = t * 3 + o; pts.append((-44 * math.cos(t) + 1.8 * math.cos(tw), 2.4 * math.sin(tw), 39 * math.sin(t) ** .8 - 3 + 1.8 * math.sin(tw + 1)))
        P(m, "Root", sweep(pts, ov(2 * r0, 2 * r0, 8), [1.5, 1.2, 1, .95, .9, .85, .85, .85, .9, .95, 1, 1.2, 1.5], 2))
    for i, t in enumerate((.12, .22, .33, .42, .5, .58, .67, .78, .88)):
        a = PI * t; x, z = -44 * math.cos(a), 39 * math.sin(a) ** .8 - 1.2; s = (3.6, 2.4, 3.0, 2.2, 3.8, 2.4, 3.2, 2.6, 3.4)[i]; mush(m, (x, -.6 if i % 2 else .8, z), s * 1.5, s, ("CapTeal", "CapPink", "CapViolet")[i % 3], ("GlowTeal", "GlowViolet", "GlowViolet")[i % 3], (-math.cos(a) * s, -.6, 0), i, s * .22, 14, 6, .6)
    for i in range(9): t = .16 + .085 * i; a = PI * t; x, z = -44 * math.cos(a), 39 * math.sin(a) ** .8 - 6; L = q.uniform(2.5, 6); bar(m, "Moss", (x, 0, z + 2), (x, 0, z - L), .14, 5); ball(m, "GlowTeal" if i % 2 else "GlowViolet", .5, (x, 0, z - L), 8, 6)
    for s in (-1, 1): mush(m, (s * 50, -4, 0), 10, 5, "CapViolet" if s > 0 else "CapTeal", "GlowViolet" if s > 0 else "GlowTeal", (s, -1), 7 + s, 1.1, 18, 8); dune(m, 24, 20, 2.4, (s * 45, 0, -2), 3 + s, "Moss", 16)
    RU[m] = "Арка из корней"
    m = "MushRing"
    for i in range(9):
        a = 2 * PI * i / 9 + HP + .35
        if i == 8: continue
        s = (2.6, 1.8, 3.2, 2.2, 3.6, 2.0, 2.9, 2.3)[i]; mush(m, (12 * math.cos(a), 12 * math.sin(a), 0), s * 2.1, s, ("CapPink", "CapTeal", "CapViolet")[i % 3], ("GlowViolet", "GlowTeal", "GlowViolet")[i % 3], (.6 * math.cos(a), .6 * math.sin(a), 0), i, s * .24, 15, 7)
    slab(m, "StoneDark", 4.4, 3.2, 7.4, (0, 0, 3.4), 3, (0, .06, .2), .05)
    for i, z in enumerate((2.2, 3.8, 5.4)): P(m, "GlowTeal", plate([(-.8, -.1), (-.1, .5), (.7, .1), (.15, -.1), (.2, -.6), (-.2, -.2)][::-1], .16, None, .02), (0, -1.72, z), (0, i * 1.2, .2))
    for i in range(6): a = i * 1.05; slab(m, "Stone", 1.7, 1.3, .8, (4.4 * math.cos(a), 4.4 * math.sin(a), .3), i, (0, 0, a), .1)
    dune(m, 30, 30, .7, seed=3, mat="Moss", n=22); RU[m] = "Ведьмин круг"
    m = "SporePod"
    for x, y, r in ((0, 0, 3.1), (3.3, 1.5, 1.5), (-3.0, 1.7, 1.3), (-1.8, -3, 1.2)):
        P(m, "Pod", sk.lathe([(r * .55, -.3), (r * .96, r * .3), (r, r * .62), (r * .8, r * .98), (r * .46, r * 1.16), (r * .4, r * 1.32), (r * .3, r * 1.3), (r * .24, r * .9)], 14), (x, y, 0))
        P(m, "GlowTeal", sk.lathe([(r * .28, 0), (0, .03)], 10, caps=False), (x, y, r * 1.12))
        for i in range(int(6 * r / 1.6)): a = i * 2.4; t = .3 + .5 * ((i * .38) % 1); P(m, "PodDark", sk.lathe([(r * .14, -.05), (r * .1, r * .08), (0, r * .1)], 7, caps=False), (x + r * .98 * math.cos(a), y + r * .98 * math.sin(a), r * t), quat((math.cos(a), math.sin(a), .1)))
    dune(m, 11, 10, .4, (0, 0, -.2), 2, "Moss", 14); RU[m] = "Споровик"

    m = "MushHouse"     # дом в грибе: ножка — круглая стена радиусом 11, вход 8 спереди
    N = 22; Rw = 11; gap = 2     # две секции впереди пустые
    for i in range(N):
        a = -HP + 2 * PI * (i + .5) / N; 
        if i in (0, N - 1): continue
        w = 2 * Rw * math.tan(PI / N) + .1; win = i in (5, 16)
        for z0, z1 in (((0, 4), (7.6, 12.6)) if win else ((0, 12.6),)):
            r0, r1 = Rw + 1.6 * (1 - z0 / 13) ** 2, Rw + 1.6 * (1 - z1 / 13) ** 2; c, s = math.cos(a), math.sin(a); g = lambda r, z, k: (c * r - s * k, s * r + c * k, z)
            P(m, "Stem" if i % 2 else "StemDark", loft([[g(r0 - 1.2, z0, -w * .47), g(r0, z0, -w / 2 * r0 / Rw), g(r0, z0, w / 2 * r0 / Rw), g(r0 - 1.2, z0, w * .47)], [g(Rw + .6 - 1.2, (z0 + z1) / 2, -w * .47), g(Rw + .4, (z0 + z1) / 2, -w * .52), g(Rw + .4, (z0 + z1) / 2, w * .52), g(Rw + .6 - 1.2, (z0 + z1) / 2, w * .47)], [g(r1 - 1.2, z1, -w * .47), g(r1, z1, -w / 2), g(r1, z1, w / 2), g(r1 - 1.2, z1, w * .47)]]))
        if win: P(m, "Lamp", rbox(.3, w - .4, 3.6, .05), (Rw * math.cos(a), Rw * math.sin(a), 5.8), (0, 0, a)); [P(m, "DarkWood", rbox(.7, *q_, .06), (Rw * 1.02 * math.cos(a), Rw * 1.02 * math.sin(a), 5.8), (0, 0, a)) for q_ in ((.25, 3.6), (w, .25))]
    top = V((0, 0, 12.4))
    P(m, "CapPink", sk.lathe([(18.2, -1.0), (18.8, .2), (17.6, 3.6), (13.6, 7.6), (7.4, 10.2), (.05, 11.2)], 30), top); P(m, "Gill", sk.lathe([(.05, 1.6), (9, 1.4), (18.1, -.9)], 30, caps=False), top); P(m, "GlowViolet", ring(18.5, .3, 36, 6), top + V((0, 0, -.7)))
    for i in range(17): t = .28 + .62 * ((i * .382) % 1); a = i * 2.4 + .5; hh = 11.2 * (1 - t ** 2.6) ** .75; w = (1.0, 1.7, 1.3)[i % 3]; P(m, "Stem", sk.lathe([(w, -.4), (w * .9, w * .2), (0, w * .36)], 12, caps=False), top + V((18.6 * t * math.cos(a), 18.6 * t * math.sin(a), hh - .1)), quat((math.cos(a) * t * 1.1, math.sin(a) * t * 1.1, 1)))
    for s in (-1, 1): bar(m, "DarkWood", (s * 4.4, -11.6, 0), (s * 4.0, -11.6, 8.4), .7, 9)
    P(m, "Root", sweep([(-4.1, -11.6, 8.2), (-2.6, -11.7, 10.4), (0, -11.8, 11.2), (2.6, -11.7, 10.4), (4.1, -11.6, 8.2)], ov(1.3, 1.3, 9), None, 3))
    [bx(m, "Wood", 1.72, 2 * math.sqrt(11.6 ** 2 - max(0, abs(x) - .8) ** 2), .5, (x, 0, .25), r=.04) for x in [-10.4 + i * 1.74 for i in range(13)]]; bar(m, "Stone", (8, 7, 17), (8.6, 7.6, 27), 1.5, 9); turn(m, "StoneDark", [(1.9, 0), (2.0, .8), (1.6, 1.0)], (8.6, 7.6, 26.4), n=10)
    # внутри: котёл, полки, стол
    turn(m, "SteelDark", [(1.2, 0), (2.4, .9), (2.6, 2.1), (2.1, 3.1), (2.4, 3.4), (1.9, 3.3), (1.8, 2.6)], (0, 5, 1.0), n=18); turn(m, "GlowTeal", [(1.95, 0), (0, .12)], (0, 5, 3.7), n=16, caps=False); [bar(m, "DarkWood", (1.9 * math.cos(a), 5 + 1.9 * math.sin(a), .5), (1.4 * math.cos(a), 5 + 1.4 * math.sin(a), 1.8), .25, 6) for a in (.5, 2.6, 4.7)]
    for i in range(3): ball(m, "GlowTeal", .3, (-.8 + i * .8, 4.6 + .4 * (i % 2), 3.95), 8, 5)
    for z in (3.4, 5.8): bx(m, "Wood", 1.6, 7, .3, (-8.6, 2.5, z), (0, 0, -.1), .05)
    for i in range(6): x = -8.5; y = -.2 + (i % 3) * 2.2; z = 3.55 if i < 3 else 5.95; turn(m, ("GlowTeal", "GlowViolet", "CapPink")[i % 3], [(.35, 0), (.5, .4), (.3, .9), (.16, 1.2)], (x, y, z), n=9); turn(m, "LightWood", [(.2, 0), (.2, .25)], (x, y, z + 1.2), n=7)
    turn(m, "LightWood", [(2.2, 0), (2.3, .1), (2.3, .4)], (6.6, 3, 3), n=16); bar(m, "DarkWood", (6.6, 3, .4), (6.6, 3, 3.1), .5, 8)
    for x, y in ((7.6, -.6), (4.2, 5.2)): mush(m, (x, y, .4), 1.7, 1.2, "CapViolet", "GlowViolet", (0, 0), 3, .5, 12, 3, .4)
    mush(m, (-15.5, -8, 0), 6.4, 3.2, "CapTeal", "GlowTeal", (-1, -.5), 4, .8, 15, 7); mush(m, (16.4, -7, 0), 4.4, 2.4, "CapViolet", "GlowViolet", (1, 0), 6, .6, 14, 5); mush(m, (14.8, -10, 0), 2.6, 1.4, "CapTeal", "GlowTeal", (.4, 0), 8, .4, 12, 3)
    for i in range(3): slab(m, "Stone", 3.4, 2.4, .5, (.6 * (-1) ** i, -13.6 - i * 3, .15), i, (0, 0, .3 * i), .08)
    dune(m, 46, 42, 1.2, (0, 0, -1), 3, "Moss", 24); RU[m] = "Дом в грибе: грибной лес"

# ================================================================ часовой завод
def block(m, c, s, mat, a=0, tilt=0):
    x, y, z = c; bx(m, mat, s, s, s, (x, y, z + s / 2), (tilt, 0, a), .12 * s); rt = Euler((tilt, 0, a)).to_matrix()
    for i, d in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))): P(m, "ToyWhite", rbox(s * .72, .12, s * .72, .05), V((x, y, z + s / 2)) + rt @ V((d[0] * s / 2, d[1] * s / 2, 0)), (tilt, 0, a + (HP if d[0] else 0)))
    for i, d in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))): P(m, mat, plate([(s * .2 * math.cos(HP + k * PI / 5) * (1 if k % 2 == 0 else .45), s * .22 * math.sin(HP + k * PI / 5) * (1 if k % 2 == 0 else .45)) for k in range(10)], .1, None, .01), V((x, y, z + s / 2)) + rt @ V((d[0] * (s / 2 + .08), d[1] * (s / 2 + .08), 0)), (tilt, 0, a + (HP if d[0] else 0)))
def clockface(m, c, r, hands=(.9, 2.6)):
    x, y, z = c; P(m, "ToyWhite", sk.lathe([(r, 0), (r, .3), (0, .32)], 30, caps=False), (x, y, z), (HP, 0, 0)); P(m, "Brass", ring(r * 1.03, r * .1, 32, 8), (x, y - .15, z), (HP, 0, 0))
    for k in range(12): a = PI * k / 6; P(m, "Black", rbox(r * .07, .12, r * (.22 if k % 3 == 0 else .12), .02), (x + r * .82 * math.sin(a), y - .36, z + r * .82 * math.cos(a)), (0, a, 0))
    for a, L, w in ((hands[0], .5, .1), (hands[1], .76, .07)): P(m, "ToyRed", rbox(r * w, .14, r * L, .02), (x + r * L / 2 * math.sin(a), y - .5, z + r * L / 2 * math.cos(a)), (0, a, 0))
    P(m, "Brass", sk.lathe([(r * .1, 0), (r * .08, .25)], 10), (x, y - .4, z), (HP, 0, 0))
def clockwork():
    m = "GearStack"; cog(m, "Brass", 18, 7.2, 1.8, (0, 0, 4.2), (.12, 0, .1), "Copper", 6); cog(m, "Copper", 13, 4.6, 1.6, (8.4, -1.4, 2.6), (-.3, 0, -.3), "Brass", 5); cog(m, "Steel", 11, 3.3, 1.2, (-5.2, -4, .7), (HP - .12, 0, 0), "SteelDark", 4); dune(m, 24, 14, 1.8, (1, 0, -.7), 3, "Snow"); RU[m] = "Груда шестерней"
    m = "PipeStack"
    for x, y, h, r, c in ((0, 0, 17, 1.7, "Copper"), (4.4, 1, 11.5, 1.3, "Steel"), (-4, .8, 9, 1.1, "Brass")):
        bar(m, c, (x, y, -.4), (x, y, h), r, 14); [turn(m, "SteelDark", [(r, 0), (r * 1.22, .1), (r * 1.22, .7), (r, .8)], (x, y, z), n=14) for z in (.6, h * .5, h - .9)]; turn(m, c, [(r * .9, 0), (r * 1.5, .9), (r * 1.4, 1.2), (r * .8, .8)], (x, y, h), n=14)
    P(m, "Copper", rod([(0, -1, 5), (0, -3, 5), (2.2, -3.2, 5), (4.4, -3, 5), (4.4, 0, 5)], .7, 9, 4)); P(m, "ToyRed", ring(1.2, .2, 18, 6), (2.2, -4.4, 5), (HP, 0, 0)); [P(m, "ToyRed", rbox(2.2, .2, .22, .04), (2.2, -4.4, 5), (0, a, 0)) for a in (0, HP)]; bar(m, "SteelDark", (2.2, -3.2, 5), (2.2, -4.6, 5), .22, 7); clockface(m, (-4, -1.3, 6), 1.5, (4, 1)); dune(m, 16, 12, 1.3, seed=4, mat="Snow", n=16); RU[m] = "Трубы с паром"
    m = "Nutcracker"
    turn(m, "ToyGreen", [(3.4, 0), (3.5, .3), (3.3, 1.2)], (0, 0, 0), n=18)
    for s in (-1, 1):
        bar(m, "Black", (s * 1.1, 0, 1.1), (s * 1.1, 0, 3.6), 1.0, 12, .95); P(m, "Black", _scaled(sph(1, 12, 7), 1.0, 1.5, .7), (s * 1.1, -.6, 1.7)); bar(m, "ToyWhite", (s * 1.1, 0, 3.6), (s * 1.1, 0, 6.4), .92, 12); bar(m, "ToyRed", (s * 2.6, 0, 11), (s * 3.1, -.2, 7.4), .72, 10, .62); ball(m, "Skin", .66, (s * 3.15, -.25, 6.9), 10, 7); turn(m, "Gold", [(.4, 0), (1.25, .2), (1.2, .5), (.3, .8)], (s * 2.4, 0, 10.9), n=12)
    turn(m, "ToyRed", [(1.9, 0), (2.2, .3), (2.0, 1.6), (2.3, 4.4), (1.9, 5.2), (1.0, 5.4)], (0, 0, 6.2), n=18); P(m, "Black", ring(2.07, .3, 20, 6), (0, 0, 7.3)); bx(m, "Gold", 1.1, .4, .9, (0, -2.2, 7.3), r=.08)
    for z in (8.5, 9.6, 10.6): bx(m, "Gold", 2.4, .3, .22, (0, -2.12 - (z - 8) * .06, z), r=.05); [ball(m, "Gold", .24, (s * 1.2, -2.05, z), 8, 5) for s in (-1, 1)]
    turn(m, "Skin", [(1.0, 0), (1.7, .5), (1.75, 2.2), (1.5, 2.7)], (0, 0, 11.5), n=16); bx(m, "ToyWhite", 1.8, .3, .85, (0, -1.72, 12.2), r=.06); [bx(m, "Black", .05, .34, .8, (x, -1.75, 12.2), r=.01) for x in (-.45, 0, .45)]; P(m, "ToyWhite", _scaled(sph(1, 12, 7), 1.3, .4, .9), (0, -1.5, 11.4)); [P(m, "Black", sph(.2, 8, 5), (s * .62, -1.62, 13.5)) for s in (-1, 1)]; P(m, "Skin", sph(.3, 8, 6), (0, -1.86, 13.1)); [P(m, "Black", sweep([(0, -1.85, 12.8), (s * .7, -1.9, 12.9), (s * 1.2, -1.6, 13.2)], ov(.28, .2, 6), [1, .9, .2], 3)) for s in (-1, 1)]
    turn(m, "Black", [(1.7, 0), (1.75, .2), (2.0, 2.9), (1.7, 3.2)], (0, 0, 14), n=18); P(m, "Gold", ring(1.78, .2, 20, 6), (0, 0, 14.2)); P(m, "Gold", plate([(.7 * math.cos(HP + k * PI / 5) * (1 if k % 2 == 0 else .5), .7 * math.sin(HP + k * PI / 5) * (1 if k % 2 == 0 else .5)) for k in range(10)], .2, None, .02), (0, -1.95, 15.6)); turn(m, "ToyRed", [(.2, 0), (.5, .5), (.35, 1.6), (.05, 2.2)], (0, -.6, 17), n=9); cap_ = snow_pad(3.4, 3.4, .6, 2, 12); P(m, "Snow", cap_, (0, 0, 17.1)); dune(m, 10, 10, 1.0, seed=2, mat="Snow", n=14); RU[m] = "Щелкунчик"
    m = "BlockTower"; block(m, (0, 0, -.3), 5, "ToyRed", .2); block(m, (5.4, .8, -.3), 4.2, "ToyBlue", -.3); block(m, (1.8, .2, 4.5), 4.2, "ToyYellow", .5); block(m, (1.2, 0, 8.6), 3.4, "ToyGreen", -.1); block(m, (-4.8, -2.4, 0), 3.2, "ToyYellow", .9, .5); P(m, "Snow", snow_pad(4, 4, .7, 3, 12), (1.2, 0, 11.9)); dune(m, 17, 12, 1.1, (.6, 0, -.4), 5, "Snow", 16); RU[m] = "Кубики великана"
    m = "GearArch"
    for s in (-1, 1):
        x = s * 43
        for k in range(5): slab(m, "BrickRed", 8.6 - k * .25, 8.6 - k * .25, 7.4, (x, 0, 3 + k * 7.4), k + 3 * s, w=.012); bx(m, "SteelDark", 9 - k * .25, 9 - k * .25, .8, (x, 0, 6.8 + k * 7.4), r=.12)
        cog(m, "Brass", 16, 6, 1.2, (x - s * .5, -5.4, 14), (0, s * .1, 0), "Copper", 5); cog(m, "Copper", 11, 3.6, 1.0, (x - s * 3.2, -5.2, 22.4), (0, .2, 0), "Brass", 4); bar(m, "Copper", (x + s * 5.4, 0, 0), (x + s * 5.4, 0, 30), 1.0, 12); turn(m, "Copper", [(1, 0), (1.6, .8), (1.4, 1.2), (.8, .8)], (x + s * 5.4, 0, 30), n=12); P(m, "Snow", snow_pad(10, 10, 1.4, 2 + s, 14), (x, 0, 37)); ball(m, "Lamp", 1.1, (x - s * 4.9, -3, 30), 10, 7); dune(m, 20, 18, 1.8, (x, 0, -1.6), 3 + s, "Snow", 16)
    for y in (-2.4, 2.4): bx(m, "SteelDark", 84, .9, 1.4, (0, y, 38), r=.12); bx(m, "SteelDark", 84, .9, 1.4, (0, y, 32), r=.12); [bar(m, "Steel", (-39 + i * 6, y, 32 if i % 2 else 38), (-33 + i * 6, y, 38 if i % 2 else 32), .4, 6) for i in range(13)]
    cog(m, "Brass", 24, 8.6, 1.6, (0, -3.6, 37), (0, 0, 0), "Copper", 8); clockface(m, (0, -4.8, 37), 4.6, (10.2, 1.2)); [cog(m, "Copper", 14, 4.6, 1.2, (s * 12.4, -3.4, 36), (0, .13, 0), "Brass", 5) for s in (-1, 1)]; P(m, "Snow", snow_pad(60, 6, 1.0, 3, 20), (0, 0, 38.6)); RU[m] = "Ворота-шестерни"
    m = "ToyTrain"
    for y in (-2.6, 2.6): bx(m, "Steel", 40, .5, .5, (0, y, .7), r=.08)
    for i in range(14): bx(m, "DarkWood", 1.3, 8, .5, (-19 + i * 2.9, 0, .3), r=.06)
    bx(m, "ToyBlue", 15, 6, 1.4, (-9, 0, 4), r=.2); bar(m, "ToyRed", (-15, 0, 7.4), (-5.5, 0, 7.4), 2.8, 20); P(m, "Brass", sk.lathe([(2.6, 0), (2.2, .8), (0, 1.1)], 20, caps=False), (-15, 0, 7.4), (0, -HP, 0)); [P(m, "Gold", ring(2.85, .2, 24, 6), (x, 0, 7.4), (0, HP, 0)) for x in (-13.4, -10, -6.8)]
    turn(m, "Black", [(.9, 0), (1.0, 2.4), (1.8, 3.8), (1.6, 4.1), (1.0, 3.6)], (-13, 0, 9.8), n=14); turn(m, "Gold", [(1.1, 0), (1.1, .8), (.3, 1.5)], (-9, 0, 10), n=12); bx(m, "ToyGreen", 5.6, 6.4, 7.6, (-3, 0, 8.4), r=.25); bx(m, "ToyYellow", 6.8, 7.6, .8, (-3, 0, 12.6), r=.2); [bx(m, "Lamp", 3, .2, 2.6, (-3, s * 3.22, 9.6), r=.08) for s in (-1, 1)]; ball(m, "Lamp", .8, (-16.2, 0, 9.6), 10, 7); P(m, "ToyYellow", loft([[(-17, -3, 1.2), (-17, 3, 1.2), (-17, 3, 3.6), (-17, -3, 3.6)], [(-19.6, -.4, 1.0), (-19.6, .4, 1.0), (-17.4, .4, 3.6), (-17.4, -.4, 3.6)]]))
    for x, r_ in ((-14, 1.8), (-9.4, 1.8), (-3, 2.5), (6, 1.7), (13.5, 1.7)):
        for s in (-1, 1): P(m, "ToyYellow", sk.lathe([(r_, -.4), (r_ * 1.05, 0), (r_, .4)], 18), (x, s * 3, .9 + r_), (HP, 0, 0)); P(m, "ToyRed", sk.lathe([(r_ * .5, -.5), (r_ * .5, .5)], 12), (x, s * 3, .9 + r_), (HP, 0, 0))
    bx(m, "ToyRed", 12, 6.2, 1, (9.8, 0, 4), r=.2); [bx(m, "ToyYellow", 12, .5, 2.6, (9.8, s * 2.9, 5.6), r=.12) for s in (-1, 1)]; [bx(m, "ToyYellow", .5, 6, 2.6, (9.8 + s * 5.8, 0, 5.6), r=.12) for s in (-1, 1)]; bar(m, "SteelDark", (-1, 0, 3.4), (4, 0, 3.6), .4, 7)
    for i, (x, y, s, c) in enumerate(((6.4, -.8, 3, "ToyBlue"), (10, .8, 3.4, "ToyGreen"), (13.4, -.6, 2.8, "ToyRed"))): bx(m, c, s, s, s, (x, y, 4.6 + s / 2), (0, 0, i * .3), .14); bx(m, "ToyWhite", s + .1, .5, s + .1, (x, y, 4.6 + s / 2), (0, 0, i * .3), .05); bx(m, "ToyWhite", .5, s + .1, s + .1, (x, y, 4.6 + s / 2), (0, 0, i * .3), .05)
    P(m, "Snow", snow_pad(6, 7, .8, 2, 14), (-3, 0, 12.9)); dune(m, 48, 20, 1.2, (0, 0, -1), 4, "Snow", 22); RU[m] = "Игрушечный поезд"

    m = "ClockTower"     # башня 22 x 18: внизу открытая мастерская (вход 10), наверху часы
    bx(m, "SteelDark", 22, 18, .6, (0, 0, .3), r=.05)
    for s in (-1, 1):
        for k in range(4): slab(m, "BrickRed", 2, 18, 3.2, (s * 10.4, 0, 2 + k * 3.2), k + 5 * s, w=.01); slab(m, "BrickRed", 4.4, 2, 3.2, (s * 7.6, -8.2, 2 + k * 3.2), k + 9 * s, w=.012)
        bar(m, "Brass", (s * 5.2, -9.4, 0), (s * 5.2, -9.4, 12), .55, 12); turn(m, "Brass", [(.9, 0), (1, .4), (.8, 1)], (s * 5.2, -9.4, 0), n=12)
    for k in range(4): slab(m, "BrickRed", 19, 2, 3.2, (0, 8.2, 2 + k * 3.2), k + 40, w=.008)
    bx(m, "SteelDark", 24, 20, 1.2, (0, 0, 13.8), r=.2); bx(m, "Brass", 11.6, .6, 1.6, (0, -10.0, 12.4), r=.12)
    for k in range(4): slab(m, "BrickRed", 16 - k * .3, 14 - k * .3, 4.6, (0, 0, 16.6 + k * 4.6), k + 60, w=.008)
    bx(m, "SteelDark", 18, 16, 1.2, (0, 0, 33.2), r=.2); clockface(m, (0, -7.5, 25.6), 5.6, (10.4, 1.3))
    for s in (-1, 1): cog(m, "Brass", 16, 4.6, 1.0, (s * 8.7, -2, 22), (0, 0, HP), "Copper", 5); cog(m, "Copper", 11, 2.8, .9, (s * 8.7, 3.6, 27), (0, .2, HP), "Brass", 4)
    P(m, "Copper", loft([[(a * w, b * w * .9, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((9.8, 33.8), (9.6, 34.4), (6.4, 37.4), (3.4, 42), (.3, 50))])); bar(m, "Brass", (0, 0, 49.5), (0, 0, 54), .22, 7); cog(m, "Brass", 10, 1.8, .4, (0, 0, 54.6), (0, 0, 0), None, 4); P(m, "Snow", loft([[(a * w, b * w * .9, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((9.7, 34.6), (9.2, 35.4), (6.6, 38), (6.3, 37.6))]))
    # мастерская: паровой котёл, верстак, шестерни на стене, ключ
    bar(m, "Copper", (-6, 5, .6), (-6, 5, 8), 2.4, 18); turn(m, "Copper", [(2.4, 0), (1.8, 1.2), (.4, 1.8)], (-6, 5, 8), n=18); [P(m, "Brass", ring(2.45, .18, 22, 6), (-6, 5, z)) for z in (1.4, 4.2, 7.4)]; bx(m, "Lamp", 1.6, .3, 1.2, (-6, 2.55, 2.6), r=.08); P(m, "SteelDark", ring(1.1, .2, 16, 6), (-6, 2.5, 2.6), (HP, 0, 0)); bar(m, "Copper", (-6, 5, 9.6), (-6, 5, 13.4), .5, 10)
    cog(m, "Brass", 18, 3.6, .6, (1, 6.9, 7.6), (0, 0, 0), "Copper", 6); cog(m, "Copper", 11, 2.1, .6, (6.2, 6.9, 6.2), (0, .18, 0), "Brass", 5); cog(m, "Steel", 9, 1.5, .5, (5.2, 6.9, 9.8), (0, .1, 0), "SteelDark", 4)
    bx(m, "Wood", 3, 8, .5, (8, 1, 3.4), r=.08); [bx(m, "DarkWood", .5, .5, 2.8, (8 + a, 1 + b, 1.9), r=.05) for a in (-1.1, 1.1) for b in (-3.4, 3.4)]; cog(m, "Brass", 10, .9, .3, (8, -1.4, 3.85), (HP, 0, 0), None, 4); bar(m, "Steel", (7.4, 1.2, 3.85), (8.6, 3, 3.85), .16, 6); block(m, (8, 3.6, 3.65), 1.2, "ToyBlue", .4)
    # большой рычаг
    bx(m, "SteelDark", 2.4, 2, 2.4, (0, 3.6, 1.7), r=.2); bar(m, "Steel", (0, 3.4, 2.6), (0, 2.2, 6), .22, 8); ball(m, "ToyRed", .55, (0, 2.15, 6.2), 12, 8)
    for s in (-1, 1): ball(m, "Lamp", .75, (s * 7.4, -9.9, 9.6), 10, 7); turn(m, "SteelDark", [(.9, 0), (.2, .7)], (s * 7.4, -9.9, 10.2), n=10)
    dune(m, 42, 34, 1.2, (0, 0, -1), 6, "Snow", 24); RU[m] = "Часовая башня: завод игрушек"

    m = "PressFrame"     # пресс у края: две стойки по сторонам полосы 18, сверху балка с цилиндром (высота 21)
    for s in (-1, 1):
        x = s * 11.4; bx(m, "SteelDark", 3, 6, 21, (x, 0, 10), r=.25); bx(m, "Hazard", 3.2, 6.2, 1.5, (x, 0, 2.4), r=.1); bx(m, "Black", 3.24, 6.24, .5, (x, 0, 2.4), r=.05); bx(m, "Hazard", 3.2, 6.2, 1.5, (x, 0, 5.4), r=.1); bar(m, "Steel", (s * 9.4, 0, .4), (s * 9.4, 0, 20), .42, 10); [P(m, "Brass", rivet(.24), (x, -3.05, z), (HP, 0, 0)) for z in (8, 11, 14, 17)]; P(m, "Snow", snow_pad(5.6, 8.4, 1.1, 2 + s, 14), (x, 0, -.4))
    bx(m, "ToyRed", 27, 7, 4, (0, 0, 21.4), r=.35); bar(m, "Copper", (0, 0, 22), (0, 0, 27), 2.4, 18); turn(m, "Brass", [(2.4, 0), (2.8, .2), (2.8, .9), (1.6, 1.5)], (0, 0, 26.6), n=18); [cog(m, "Brass", 12, 2.2, .7, (s * 7, -3.8, 21.4), (0, .1, 0), "Copper", 5) for s in (-1, 1)]; ball(m, "Lamp", .7, (0, -3.8, 21.4), 10, 7); P(m, "Snow", snow_pad(24, 6.6, .9, 3, 18), (0, 0, 23.3)); RU[m] = "Станина пресса"
    m = "PressHead"
    bx(m, "Steel", 17.6, 6.6, 3.0, (0, 0, 1.7), r=.3); bx(m, "SteelDark", 17, 6, .7, (0, 0, .35), r=.12); bx(m, "Hazard", 17.8, 6.8, .7, (0, 0, 1.6), r=.1); [bx(m, "Black", 1.1, 6.86, .72, (-7.6 + i * 2.17, 0, 1.6), (0, .5, 0), .02) for i in range(8)]; bar(m, "Steel", (0, 0, 3), (0, 0, 20), 1.3, 14); [turn(m, "Brass", [(.8, 0), (.95, .2), (.95, 1.2), (.7, 1.4)], (s * 7.4, 0, 3.1), n=10) for s in (-1, 1)]; RU[m] = "Боёк пресса"
    m = "RollGear"; cog(m, "Brass", 16, 5, 3.0, (0, 0, 0), (0, 0, 0), "Copper", 6); [P(m, "Copper", ring(3.6, .28, 28, 6), (0, s * 1.5, 0), (HP, 0, 0)) for s in (-1, 1)]; [P(m, "SteelDark", rivet(.3), (3.6 * math.cos(a), s * 1.7, 3.6 * math.sin(a)), (-s * HP, 0, 0)) for s in (-1, 1) for a in [PI * k / 4 for k in range(8)]]; RU[m] = "Шестерня, катится через дорогу"

# ================================================================ холодное питьё и еда
def cold():
    m = "ColdWater"
    turn(m, "WaterBlue", [(.42, 0), (.5, .06), (.5, .5), (.46, .56), (.5, .62), (.5, 1.25), (.36, 1.6), (.2, 1.72)], (0, 0, 0), n=20); turn(m, "ToyWhite", [(.24, 0), (.25, .05), (.25, .26), (.2, .3)], (0, 0, 1.7), n=16); turn(m, "ToyWhite", [(.505, 0), (.515, .03), (.515, .42), (.505, .45)], (0, 0, .72), n=20)
    for k in range(3): P(m, "PopBlue", rbox(.05, .04, .3, .01), (0, -.53, .95), (0, k * PI / 3, 0))
    TARGET[m] = None; RU[m] = "Холодная вода"
    m = "IcePop"
    o = [(-.32, .5), (-.32, 1.45), (-.24, 1.72), (0, 1.82), (.24, 1.72), (.32, 1.45), (.32, .5)]
    P(m, "PopPink", plate([(x, z) for x, z in o if z <= 1.1] and [(-.32, .5), (-.32, 1.06), (.32, 1.06), (.32, .5)], .3, None, .05)); P(m, "PopBlue", plate([(-.32, 1.04), (-.32, 1.45), (-.24, 1.72), (0, 1.82), (.24, 1.72), (.32, 1.45), (.32, 1.04)], .3, None, .05)); [P(m, "Foam", rbox(.07, .33, .62, .02), (x, 0, .98)) for x in (-.13, .13)]; P(m, "LightWood", rbox(.16, .08, .66, .03), (0, 0, .3), ax=2); RU[m] = "Фруктовый лёд"
    m = "Watermelon"; N = 12
    def arc(r, y): return [(r * math.cos(PI + PI * i / N), y, .95 + r * math.sin(PI + PI * i / N)) for i in range(N + 1)]
    for mat, r1, r0, t in (("MelonRind", .95, .84, .38), ("MelonPale", .85, .77, .36), ("Melon", .78, 0, .34)):
        a = arc(r1, 0); b = arc(r0, 0)[::-1] if r0 else []
        P(m, mat, plate([(p[0], p[2]) for p in a + b], t, None, .02))
    for x, z in ((-.45, .72), (-.15, .78), (.18, .74), (.48, .7), (-.28, .45), (.05, .48), (.32, .42), (-.02, .24)): [P(m, "Black", _scaled(kit.ico(1, 1), .045, .03, .075), (x, s * .175, z)) for s in (-1, 1)]
    RU[m] = "Ломтик арбуза"

only = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else None
springs(); mushrooms(); clockwork(); cold()
if only:
    for m in list(MODELS):
        if m not in only: MODELS.pop(m)
for m in MODELS:
    NOTES[m] = RU[m]
    lo = [min(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]; hi = [max(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]
    TARGET[m] = tuple(round(h - l, 2) for l, h in zip(lo, hi))
AUDIT_SKIP.update({m: {"floating"} for m in MODELS})
build("Wilds", kit.OUT)
