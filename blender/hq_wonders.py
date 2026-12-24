# Постройки местностей (у каждой своя) и опасности дороги: раздел Wonders. Запуск: sh blender/fast_build.sh Wonders blender/hq_wonders.py 10
# 1 единица = 1 stud, низ на z = 0, вход смотрит в -Y (к дороге). Где добыча и что делает постройка — PlaceGen.FILL и WonderService.
# Опасности ставит src/ServerStorage/HazardGen.luau: RollLog и RollRock — начало в центре, CandyHammer — в точке подвеса,
# мостики (SpanIce, SpanBasalt, RopeSpan) — верх полотна на z = 0, дорога вдоль Y.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq import *
import kit
import sculpt as sc
V = Vector; PI = math.pi; R = math.radians; HP = PI / 2
PALETTE.update({
    "Snow": ((246, 250, 255), "Snow"), "Stone": ((122, 130, 146), "Slate"), "StoneDark": ((86, 94, 110), "Slate"), "Ore": ((255, 196, 70), "Neon"), "Gem": ((120, 226, 255), "Neon"),
    "Steel": ((112, 122, 136), "Metal"), "SteelDark": ((58, 66, 78), "Metal"), "Rust": ((150, 82, 50), "CorrodedMetal"), "Brass": ((230, 180, 84), "Metal"), "Rope": ((206, 178, 128), "Fabric"),
    "RedPaint": ((206, 54, 48), "SmoothPlastic"), "RedRoof": ((176, 44, 44), "SmoothPlastic"), "GreenPaint": ((54, 140, 92), "SmoothPlastic"), "Cloth": ((214, 200, 170), "Fabric"), "ClothTorn": ((186, 180, 166), "Fabric"), "Fur": ((122, 88, 62), "Fabric"), "FurPale": ((206, 190, 168), "Fabric"),
    "Antler": ((226, 212, 180), "SmoothPlastic"), "Lamp": ((255, 206, 110), "Neon"), "IcePale": ((206, 234, 250), "Glacier"), "IceBlue": ((150, 206, 240), "Ice"), "IceDeep": ((92, 160, 214), "Ice"),
    "Water": ((18, 44, 74), "SmoothPlastic"), "Basalt": ((66, 60, 68), "Basalt"), "BasaltTop": ((92, 86, 92), "Slate"), "Lava": ((255, 104, 24), "Neon"), "LavaHot": ((255, 200, 90), "Neon"),
    "Char": ((40, 36, 37), "Slate"), "CharLight": ((92, 84, 82), "Slate"), "Ember": ((255, 110, 36), "Neon"), "GlassRed": ((255, 84, 70), "Neon"), "GlassBlue": ((90, 170, 255), "Neon"), "GlassGold": ((255, 210, 90), "Neon"),
    "Bark": ((104, 70, 46), "Slate"), "Cut": ((222, 184, 132), "SmoothPlastic"), "CandyRed": ((226, 40, 58), "SmoothPlastic"), "CandyWhite": ((255, 250, 250), "SmoothPlastic"), "CandyPink": ((255, 134, 180), "SmoothPlastic"),
    "CandyGreen": ((62, 190, 104), "SmoothPlastic"), "CandyBlue": ((84, 176, 255), "SmoothPlastic"), "CandyYellow": ((255, 208, 66), "SmoothPlastic"), "Icing": ((255, 252, 250), "SmoothPlastic"),
    "Canvas": ((206, 178, 120), "Fabric"), "CanvasDark": ((150, 126, 84), "Fabric"), "Dirt": ((132, 106, 76), "Ground"), "Bone": ((236, 226, 200), "Limestone"), "Gold": ((255, 205, 80), "Metal")})
for k in ("Ore", "Gem", "Lamp", "Lava", "LavaHot", "Ember", "GlassRed", "GlassBlue", "GlassGold"): EMISSIVE.add(k)
RU = {}
def quat(d): return V(d).normalized().to_track_quat('Z', 'Y').to_euler()
def bar(m, mat, a, b, r, n=8, r2=None):
    a, b = V(a), V(b); L = (b - a).length; r2 = r2 or r; e = min(r, r2) * .25; P(m, mat, sk.lathe([(r - e, 0), (r, e), (r2, L - e), (r2 - e, L)], n), a, quat(b - a), ax=2)
def bx(m, mat, sx, sy, sz, loc, rot=(0, 0, 0), r=.12): P(m, mat, rbox(sx, sy, sz, r), loc, rot)
def pad(m, sx, sy, h, loc=(0, 0, -.3), seed=2.0, n=22): P(m, "Snow", snow_pad(sx, sy, h, seed, n), loc)
def cap(m, sx, sy, h, loc, seed=1): P(m, "Snow", snow_pad(sx, sy, h, seed, 14), loc)
def slab(m, mat, sx, sy, sz, loc, seed=1, rot=(0, 0, 0), w=.035):
    """тёсаный камень: коробка со сдвинутыми углами"""
    q = random.Random(seed); bm = kit.box(sx, sy, sz, .09 * min(sx, sy, sz), 1); f = {}
    for v in bm.verts:
        k = tuple(int(c > 0) for c in v.co); o = f.setdefault(k, V((q.uniform(-1, 1) * sx, q.uniform(-1, 1) * sy, q.uniform(-1, 1) * sz)) * w); v.co += o
    P(m, mat, bm, loc, rot)
def quad(m, mat, pts, t):
    """доска или плита по четырём углам верха, толщина t вниз по нормали"""
    p = [V(a) for a in pts]; n = (p[1] - p[0]).cross(p[3] - p[0]).normalized(); n = n if n.z >= 0 else -n; P(m, mat, loft([[tuple(a) for a in p], [tuple(a - n * t) for a in p]]))
def crystal(m, mat, base, d, r, L, seed=1, n=6, tip=.3):
    q = random.Random(seed); w = [q.uniform(.86, 1.12) for _ in range(n)]; a0 = q.uniform(0, PI); off = (q.uniform(-.3, .3) * r, q.uniform(-.3, .3) * r)
    g = lambda k, z, o=(0, 0): [(o[0] + r * k * w[i] * math.cos(a0 + 2 * PI * i / n), o[1] + r * k * w[i] * math.sin(a0 + 2 * PI * i / n), z) for i in range(n)]
    P(m, mat, loft([g(.86, 0), g(1, L * .12), g(.88, L * (1 - tip)), g(.05, L, off)]), base, quat(d))
def roof(m, mat, x0, x1, y, z, rise, over=1.2, t=.45, snow=True, miss=(), n=9):
    """двускатная крыша, конёк вдоль X; доски вдоль ската, miss — каких досок нет"""
    H = y + over; k = rise / y; W = (x1 - x0) / n; q = random.Random(int(x1 * 7 + z))
    for s in (-1, 1):
        for i in range(n):
            if (s, i) in miss: continue
            a = x0 + i * W + .03; b = a + W - .06; dz = q.uniform(-.06, .06); e = q.uniform(-.2, .2)
            quad(m, mat, [(a, 0, z + rise + dz), (b, 0, z + rise + dz), (b, s * (H + e), z - over * k + dz), (a, s * (H + e), z - over * k + dz)], t)
    bar(m, mat, (x0 - .2, 0, z + rise + .1), (x1 + .2, 0, z + rise + .1), .34)
    if snow:
        for s in (-1, 1):
            g = lambda x, h: [(x, s * .0, z + rise + h * 1.1), (x, s * H * .5, z + rise - k * H * .5 + h * 1.25), (x, s * (H - .35), z - over * k + .15 + h * .8), (x, s * (H + .1), z - over * k + .02), (x, s * H * .5, z + rise - k * H * .5 - .05), (x, 0, z + rise - .05)]
            P(m, "Snow", loft([g(x0 + .5, .15), g(x0 + 1.4, .75), g((x0 + x1) / 2, .95), g(x1 - 1.4, .75), g(x1 - .5, .15)]))
def logs(m, mat, a, b, n, r=.62, z=.5):
    """стена из брёвен от a до b"""
    a, b = V((a[0], a[1], 0)), V((b[0], b[1], 0)); d = (b - a).normalized() * .45
    for i in range(n): h = V((0, 0, z + r + i * r * 1.72)); bar(m, mat, a - d + h, b + d + h, r, 8)
def lantern(m, loc, s=1.0):
    x, y, z = loc; P(m, "SteelDark", sk.lathe([(.36 * s, 0), (.4 * s, .12 * s), (.3 * s, .2 * s)], 8), (x, y, z - .5 * s)); P(m, "Lamp", sk.lathe([(.26 * s, 0), (.3 * s, .3 * s), (.24 * s, .7 * s)], 8), (x, y, z - .32 * s)); P(m, "SteelDark", sk.lathe([(.42 * s, 0), (.1 * s, .4 * s), (0, .42 * s)], 8), (x, y, z + .36 * s))
def stripes(m, a, b, r, n, c=("CandyRed", "CandyWhite"), seg=12):
    a, b = V(a), V(b)
    for i in range(n): P(m, c[i % 2], sk.lathe([(r, 0), (r, (b - a).length / n)], seg), a.lerp(b, i / n), quat(b - a), ax=2)
def crate(m, loc, s=2.4, rot=0, mat="LightWood"): 
    bx(m, mat, s, s, s * .9, (loc[0], loc[1], loc[2] + s * .45), (0, 0, rot), .08)
    for z in (.1, .8): bx(m, "DarkWood", s + .16, s + .16, s * .12, (loc[0], loc[1], loc[2] + s * z + .06), (0, 0, rot), .04)
def bush(m, loc, r=1.0): cap(m, r * 2, r * 2, r * .6, loc, loc[0])

# ================================================================ постройки
def sawmill():
    m = "Sawmill"      # навес 34 x 20, пила в середине, колесо справа
    for i in range(10): bx(m, "Wood", 34, 1.9, .5, (0, -8.6 + i * 1.92, .25), r=.05)
    for x in (-16, -5.5, 5.5, 16):
        for y in (-8.6, 8.6): bar(m, "DarkWood", (x, y, 0), (x, y, 10.4), .55, 8); slab(m, "StoneDark", 2, 2, 1, (x, y, .3), x + y)
        bar(m, "DarkWood", (x, -9.4, 10.3), (x, 9.4, 10.3), .42)
        for s in (-1, 1): bar(m, "DarkWood", (x, s * 8.4, 7.4), (x, s * 5.6, 10.1), .28)
    for y in (-8.6, 8.6): bar(m, "DarkWood", (-17.5, y, 10.6), (17.5, y, 10.6), .45)
    roof(m, "Wood", -18.5, 18.5, 9.2, 10.9, 6.2, 2.2, n=11)
    for i in range(5): bx(m, "Wood", 34, .35, 1.3, (0, 8.7, 1.4 + i * 1.42), r=.05)
    # стол и диск пилы
    for y in (-2.1, 2.1): bx(m, "DarkWood", 17, .7, .7, (0, y, 3.1), r=.08); [bx(m, "DarkWood", .7, .7, 2.6, (x, y, 1.7), r=.08) for x in (-7.6, 0, 7.6)]
    for x in (-6, -3, 3, 6): bar(m, "Steel", (x, -2.4, 3.55), (x, 2.4, 3.55), .3, 10)
    P(m, "Steel", gear(26, 2.75, 3.1, .18, .5), (0, 0, 3.9)); P(m, "SteelDark", sk.lathe([(.8, -.35), (.9, 0), (.8, .35)], 14), (0, 0, 3.9), AL)
    bar(m, "Bark", (-8.6, 0, 5.0), (-.4, .75, 5.0), 1.1, 12); P(m, "Cut", sk.lathe([(1.02, 0), (0, .02)], 12, caps=False), (-8.62, 0, 5.0), (0, -HP, 0)); bar(m, "Bark", (.8, 1.1, 4.9), (8.2, 1.2, 4.9), .72, 10); bar(m, "Bark", (.8, -1.2, 4.9), (8.2, -1.3, 4.9), .72, 10)
    # мотор и ремень
    bx(m, "RedPaint", 3, 3.4, 2.6, (11, 4.6, 1.9), r=.25); P(m, "SteelDark", sk.lathe([(1.2, 0), (1.3, .1), (1.3, .5), (1.2, .6)], 18), (11, 2.8, 2.3), (HP, 0, 0)); bar(m, "SteelDark", (11.8, 5.4, 3), (11.8, 5.4, 12), .32, 10); bar(m, "Steel", (.4, 2.6, 3.9), (11, 2.6, 2.4), .1, 6)
    # брёвна слева и доски справа
    for i, (dx, z) in enumerate(((-2.4, 1.1), (0, 1.1), (2.4, 1.1), (-1.2, 3.1), (1.2, 3.1), (0, 5.1))): bar(m, "Bark", (-22 + dx, -7, z), (-22 + dx + .1, 7.5, z), 1.12, 12); P(m, "Cut", sk.lathe([(1.0, 0), (0, .02)], 12, caps=False), (-22 + dx, -7.02, z), (HP, 0, 0))
    for i in range(5): [bx(m, "LightWood", 1.35, 9, .42, (12 + k * 1.45, -3.5, .75 + i * .55), (0, 0, .02 * (i % 3 - 1)), .05) for k in range(3)]
    # водяное колесо
    c = V((21.5, 1, 6))
    for s in (-1, 1):
        P(m, "DarkWood", ring(6.6, .34, 28, 6), c + V((s * 1.3, 0, 0)), (0, HP, 0)); 
        for k in range(4): a = PI * k / 4; bar(m, "DarkWood", c + V((s * 1.3, 6.5 * math.cos(a), 6.5 * math.sin(a))), c + V((s * 1.3, -6.5 * math.cos(a), -6.5 * math.sin(a))), .22, 6)
    for k in range(14): a = 2 * PI * k / 14; bx(m, "Wood", 2.9, .3, 1.7, c + V((0, 6.7 * math.cos(a), 6.7 * math.sin(a))), (a - HP, 0, 0), .05)
    bar(m, "SteelDark", c - V((5, 0, 0)), c + V((2.4, 0, 0)), .4, 10)
    cap(m, 7, 14, 1.2, (-22, .5, 5.7), 4); lantern(m, (-5.5, -9.6, 8.2)); lantern(m, (5.5, -9.6, 8.2)); pad(m, 56, 30, 1.0, (0, 0, -.8), 3, 26); RU[m] = "Лесопилка: сосновый лес"

def lodge():
    m = "TrapperLodge" # дом зверолова 20 x 14 с крыльцом, вход в середине
    for i in range(7): bx(m, "Wood", 21, 2.0, .6, (0, -6 + i * 2.05, .5), r=.05)
    for s in (-1, 1): logs(m, "DarkWood", (s * 10, -7), (s * 10, 7), 8); logs(m, "DarkWood", (s * 10, -7), (s * 3, -7), 8)
    logs(m, "DarkWood", (-10, 7), (10, 7), 8); bar(m, "DarkWood", (-10.6, -7, 9.6), (10.6, -7, 9.6), .62)
    for s in (-1, 1): bx(m, "Wood", .7, 1.5, 8, (s * 2.9, -7, 4.8), r=.08)
    bx(m, "Wood", 6.6, 1.5, .7, (0, -7, 8.9), r=.08)
    # крыша поперёк: конёк вдоль X
    roof(m, "Wood", -12.4, 12.4, 7.6, 10.0, 6.6, 2.4, n=9)
    for s in (-1, 1):
        for i in range(5): h = i * 1.15; w = 6.8 - h * 1.12; bar(m, "DarkWood", (s * 10, -w, 10.6 + h), (s * 10, w, 10.6 + h), .58)
    # рога над входом
    for s in (-1, 1):
        P(m, "Antler", sweep([(s * .3, -10.4, 11.2), (s * 1.9, -10.9, 11.8), (s * 3.6, -10.8, 13.2), (s * 3.9, -10.4, 15.2)], ov(.5, .5, 8), [1, .9, .75, .3], 4))
        for a, b in (((1.6, 11.6), (1.9, 13.6)), ((2.7, 12.4), (2.5, 14.4)), ((3.5, 13.1), (5.0, 14.4))): bar(m, "Antler", (s * a[0], -10.8, a[1]), (s * b[0], -10.8, b[1]), .2, 7, .06)
    P(m, "Antler", sc.mesh_bm(sc.U(sc.ell((0, -10.4, 10.6), (.95, .8, 1.1)), sc.ell((0, -11.0, 9.7), (.6, .7, .9)), k=.4), (-2, -13, 8), (2, -8, 12.5), 420, .16))
    # крыльцо, шкуры на рамах
    for i in range(3): bx(m, "Wood", 12, 1.3, .4, (0, -8.4 - i * 1.35, .45 - i * .06), r=.05)
    for s, f in ((-1, "Fur"), (1, "FurPale")):
        x = s * 15.4
        for d in (-1, 1): bar(m, "Wood", (x + d * 2.4, -8 - d * s * .5, 0), (x + d * 2.4, -8 - d * s * .5, 7.6), .22, 7)
        for z in (.9, 7): bar(m, "Wood", (x - 2.9, -8 + s * .55, z), (x + 2.9, -8 - s * .55, z), .2, 7)
        o = [(-1.3, 0), (-2, .7), (-1.5, 1.4), (-1.35, 3), (-2.1, 4), (-1.5, 4.7), (-.5, 4.4), (0, 5.2), (.5, 4.4), (1.5, 4.7), (2.1, 4), (1.35, 3), (1.5, 1.4), (2, .7), (1.3, 0), (0, .5)]
        P(m, f, plate(o, .2, None, .06), (x, -8, 1.4), (0, 0, -s * .19))
    # коптильня: рыба и мясо
    for y in (0, 5): bar(m, "DarkWood", (14.6, y - 1.3, 0), (14.6, y, 6), .24, 7); bar(m, "DarkWood", (14.6, y + 1.3, 0), (14.6, y, 6), .24, 7)
    bar(m, "DarkWood", (14.6, -.8, 5.8), (14.6, 5.8, 5.8), .2, 7)
    for i in range(5): P(m, "RedPaint" if i % 2 else "Steel", sk.lathe([(.05, 0), (.42, .5), (.5, 1.1), (.28, 1.9), (.05, 2.2)], 8), (14.6, .4 + i * 1.05, 3.3))
    # внутри: печь, кровать, стол
    slab(m, "Stone", 4.4, 3.4, 5, (-7, 4.6, 3), 5); slab(m, "Stone", 2.4, 2.2, 12, (-7, 5.2, 11), 6); bx(m, "SteelDark", 2, .3, 1.8, (-7, 2.9, 2.2), r=.1); bx(m, "Ember", 1.4, .2, 1.1, (-7, 2.75, 2.1), r=.05); cap(m, 3, 3, .8, (-7, 5.2, 16.8), 2)
    bx(m, "Wood", 3.6, 7, 1.1, (7.4, 2.4, 1.5), r=.12); bx(m, "Fur", 3.4, 5, .5, (7.4, 1.6, 2.25), r=.2); bx(m, "FurPale", 2.8, 1.4, .7, (7.4, 5, 2.4), r=.28)
    bx(m, "LightWood", 4.4, 2.6, .35, (0, 5, 3.4), r=.06); [bx(m, "DarkWood", .4, .4, 2.6, (sx * 1.8, 5 + sy * .9, 2.0), r=.05) for sx in (-1, 1) for sy in (-1, 1)]
    lantern(m, (0, 0, 8.2), 1.2); lantern(m, (4.6, -8.3, 7)); pad(m, 48, 30, 1.0, (0, 0, -.7), 5, 26); RU[m] = "Дом зверолова: глухая тайга"

def ship():
    m = "FrozenShip"   # деревянный корабль вмёрз бортом к дороге: пролом 11 в середине борта
    L = 24; T = (R(-7), 0, 0)
    def hull(x, k):    # точка борта: k 0 — киль, 1 — верх
        f = (1 - abs(x / L) ** 2.6) ** .5 if abs(x) < L else 0; w = 9.4 * f * (.18 + .82 * math.sin(HP * min(1, k * 1.15))); up = 4.4 * (x / L) ** 2 + (1.6 if x > 12 else 0)
        return w + .25, -1.2 + k * (12.4 + up)
    def rot(p): v = V(p); v.rotate(Euler(T)); return tuple(v)
    N = 12; K = 7; xs = [-L + 2 * L * i / N for i in range(N + 1)]
    for s in (-1, 1):
        for k in range(K):
            run = []
            def flush():
                if len(run) > 1: P(m, "DarkWood" if k in (0, K - 1) else "Wood", loft(run), ax=0)
                run.clear()
            for x in xs:
                if s < 0 and k >= 1 and -5.8 < x < 5.8 and k < K - (0 if abs(x) < 3 else 1): flush(); continue
                a, za = hull(x, k / K); b, zb = hull(x, (k + 1) / K - .012)
                run.append([rot((x, s * a, za)), rot((x, s * b, zb)), rot((x, s * (b - .55), zb)), rot((x, s * max(a - .55, .02), za))])
            flush()
    for x in (-18, -12, -6, 6, 12, 18):    # шпангоуты торчат выше борта
        for s in (-1, 1): P(m, "DarkWood", sweep([rot((x, s * (hull(x, k)[0] - .75), hull(x, k)[1])) for k in (.05, .35, .7, 1.12)], ov(.7, .9, 8), None, 3))
    for x in (-3.4, 0, 3.4): P(m, "DarkWood", sweep([rot((x, -(hull(x, k)[0] - .3), hull(x, k)[1])) for k in (.02, .16, .26 + .05 * (x > 0))], ov(.7, .9, 8), [1, .9, .4], 3))
    for i in range(8): bx(m, "Wood", 34, 1.5, .4, rot((0, -5.4 + i * 1.55, 1.2)), T, .05)       # пол трюма
    for i in range(9): x = -19 + i * 1.6; bx(m, "Wood", 1.5, 2 * hull(x, 1)[0] - 1, .4, rot((x, 0, hull(x, 1)[1] - 1.6)), T, .05)
    for i in range(9): x = 7 + i * 1.5; bx(m, "Wood", 1.4, 2 * hull(x, 1)[0] - 1, .4, rot((x, 0, hull(x, 1)[1] - 1.6)), T, .05)
    # мачты, реи, рваные паруса
    for x, h in ((-11, 34), (12, 27)):
        bar(m, "DarkWood", rot((x, 0, 1)), rot((x, 0, h)), .75, 10, .4)
        for z, w in ((h * .56, 9), (h * .82, 6.4)):
            bar(m, "DarkWood", rot((x - w, -.7, z)), rot((x + w, -.7, z + .8)), .32, 8, .24); q = random.Random(int(z)); n = 7
            top = [(x - w * .92 + 1.84 * w * i / n, z - .25 + .8 * (i / n)) for i in range(n + 1)]
            for i in range(n):
                if q.random() < .22: continue
                d = q.uniform(2.6, 6.4); (xa, za), (xb, zb) = top[i], top[i + 1]; quad_ = [rot((xa + .06, -1.0, za)), rot((xb - .06, -1.0, zb)), rot((xb - .3, -1.9, zb - d)), rot((xa + .3, -1.9, za - d * q.uniform(.7, 1)))]
                P(m, "ClothTorn", loft([[quad_[j] for j in range(4)], [tuple(V(quad_[j]) + V((0, .14, 0))) for j in range(4)]]))
        P(m, "Wood", sk.lathe([(1.1, 0), (1.5, .3), (1.6, 1.7), (1.4, 1.7), (1.3, .5), (0, .4)], 12, caps=False), rot((x, 0, h * .9)), T)
    bar(m, "DarkWood", rot((22, 0, 17.6)), rot((33, 0, 22.5)), .6, 8, .3)
    for a, b in (((12, 0, 26), (32, 0, 22)), ((-11, 0, 33), (12, 0, 26)), ((-11, 0, 33), (-22, 0, 16)), ((-11, 0, 30), (-14, -8, 11)), ((-11, 0, 30), (-8, -9, 11)), ((12, 0, 24), (15, -8, 12))): bar(m, "Rope", rot(a), rot(b), .11, 5)
    # лёд вокруг и сосульки
    q = random.Random(4)
    for i in range(13):
        a = PI * 2 * i / 13; x, y = 25 * math.cos(a), 11.5 * math.sin(a) + .5
        if y < -6 and abs(x) < 9: continue
        slab(m, ("IcePale", "IceBlue", "IceDeep")[i % 3], q.uniform(5, 8), q.uniform(3, 5), q.uniform(2.4, 5), (x, y, .8), i, (q.uniform(-.5, .5), q.uniform(-.4, .4), a), .09)
    for x in (-16, -13.5, -9, 9.5, 13, 17): w, z = hull(x, 1); P(m, "IceBlue", sk.lathe([(.02, -2.6), (.3, -.6), (.42, 0)], 6), rot((x, -w - .15, z - .1)))
    crate(m, rot((-9, 2, 1.5)), 2.6, .3); crate(m, rot((-12, 1, 1.5)), 2.2, -.2); 
    for x, y in ((9, 2.8), (11.4, 1.4), (10, -.6)): P(m, "Wood", sk.lathe([(.95, 0), (1.25, .8), (1.3, 1.5), (1.25, 2.2), (.95, 3)], 14), rot((x, y, 1.4)), T); P(m, "SteelDark", ring(1.27, .09, 16, 5), rot((x, y, 2.4)), T); P(m, "SteelDark", ring(1.27, .09, 16, 5), rot((x, y, 3.4)), T)
    lantern(m, rot((0, 0, 9)), 1.5); bar(m, "SteelDark", rot((0, 0, 9.4)), rot((0, 0, 12.2)), .08, 5); bar(m, "DarkWood", rot((-6.4, 0, 12.3)), rot((6.6, 0, 12.3)), .5, 8)
    pad(m, 62, 34, 1.3, (0, 0, -.7), 7, 28); RU[m] = "Замёрзший корабль: река"

def mine():
    m = "MineGate"     # штольня 10 x 9 в скале, копёр справа, вагонетка на рельсах
    f = sc.facets(sc.U(sc.ell((0, 8, 3), (19, 13, 15)), sc.ell((-13, 9, 0), (10, 9, 11)), sc.ell((13, 10, 0), (9, 9, 9)), k=4), 1.7, .16, 5)
    f2 = sc.cut(f, sc.rbox((0, 0, 4.3), (4.9, 13.5, 4.9), .8), .3)
    P(m, "Stone", sc.mesh_bm(sc.inter(f2, lambda p: -p[..., 2] - 1.2, .05), (-26, -8, -1.4), (25, 24, 20), 1500, .7, .4))
    top = lambda w, d, h, c, s_: P(m, "Snow", sc.mesh_bm(sc.inter(sc.offset(f, .55) if hasattr(sc, "offset") else (lambda p: f(p) - .55), (lambda p: -(p[..., 2] - c[2] - .9 * __import__("numpy").sin(p[..., 0] * .5 + s_) - .6 * __import__("numpy").sin(p[..., 1] * .7))), .5), (c[0] - w, c[1] - d, c[2] - 2.5), (c[0] + w, c[1] + d, c[2] + h), 700, .8, .4))
    top(26, 16, 14, (0, 9, 11), 1)
    for y in (-6.6, -1, 4.6, 10):
        for s in (-1, 1): bar(m, "DarkWood", (s * 4.6, y, -.2), (s * 4.3, y, 9.0), .62, 8)
        bar(m, "DarkWood", (-5.9, y, 9.3), (5.9, y, 9.3), .7, 8)
        if y < -5: [bar(m, "DarkWood", (s * 4.5, y, 6.6), (s * 2.2, y, 9), .35) for s in (-1, 1)]
    for i in range(6): bx(m, "Wood", 1.7, 17, .3, (-4.4 + i * 1.76, 1.6, 10), r=.05)
    bx(m, "Wood", 8.6, .4, 2.1, (0, -7.6, 11.2), (R(-6), 0, .02), .08); P(m, "RedPaint", plate([(0, .8), (.8, 0), (0, -.8), (-.8, 0)], .16, None, .03), (-2.8, -7.9, 11.2)); P(m, "SteelDark", kit.box(3.6, .14, .3), (1.3, -7.88, 11.5)); P(m, "SteelDark", kit.box(2.8, .14, .3), (.9, -7.86, 10.9))
    # рельсы и вагонетка с рудой
    for s in (-1, 1): bx(m, "Rust", .3, 30, .4, (s * 1.6, -3, .75), r=.05)
    for i in range(12): bx(m, "DarkWood", 5, .8, .4, (0, -17 + i * 2.5, .4), r=.06)
    y = -11.5; P(m, "Steel", loft([[(sx * a, y + sy * b, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in ((1.3, 1.9, 1.7), (2.1, 2.9, 4.3), (1.95, 2.75, 4.3), (1.2, 1.8, 2.2))]))
    P(m, "SteelDark", kit.box(4.5, 6.1, .35), (0, y, 4.3)) if False else [bx(m, "SteelDark", a, b, .35, (px, y + py, 4.3), r=.06) for a, b, px, py in ((4.5, .3, 0, 2.95), (4.5, .3, 0, -2.95), (.3, 6, 2.15, 0), (.3, 6, -2.15, 0))]
    for sx in (-1, 1):
        for sy in (-1, 1): P(m, "SteelDark", sk.lathe([(.7, -.2), (.8, 0), (.62, .2)], 14), (sx * 1.6, y + sy * 1.5, 1.45), (0, HP, 0))
    q = random.Random(3)
    for i in range(9): P(m, "StoneDark" if i % 3 else "Ore", facet_rock(q.uniform(.7, 1.1), i), (q.uniform(-1.2, 1.2), y + q.uniform(-1.9, 1.9), 4.3 + q.uniform(-.1, .6)))
    # копёр с колесом
    c = (17.5, -2)
    for sx in (-1, 1):
        for sy in (-1, 1): bar(m, "DarkWood", (c[0] + sx * 3.6, c[1] + sy * 3.6, 0), (c[0] + sx * 1.3, c[1] + sy * 1.3, 21), .5, 8)
    for z, w in ((6, 2.95), (12.5, 2.25), (19, 1.6)):
        for sx, sy, ex, ey in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)): bar(m, "DarkWood", (c[0] + sx * w, c[1] + sy * w, z), (c[0] + ex * w, c[1] + ey * w, z), .3, 7)
    for s in (-1, 1): bar(m, "Wood", (c[0] - 2.9 * s, c[1] - 3.1, 6), (c[0] + 2.2 * s, c[1] - 2.4, 12.4), .22, 6)
    P(m, "Rust", ring(2.7, .28, 26, 6), (c[0], c[1], 22.4), (0, HP, 0)); [bar(m, "Rust", (c[0], c[1] - 2.6 * math.cos(a), 22.4 - 2.6 * math.sin(a)), (c[0], c[1] + 2.6 * math.cos(a), 22.4 + 2.6 * math.sin(a)), .13, 6) for a in (0, PI / 3, 2 * PI / 3)]
    bar(m, "SteelDark", (c[0] - 1.6, c[1], 22.4), (c[0] + 1.6, c[1], 22.4), .3, 10); bar(m, "Rope", (c[0], c[1] - 2.7, 22.4), (6, -4, 1), .12, 5)
    for x, y, z, s in ((-3.6, 11, 1, 1.4), (3.9, 12.6, 2, 1.1), (-4.2, 12.6, 5, .9), (3.8, 11, 6.6, .8)): crystal(m, "Gem", (x, y, z - 1), (-x * .12, -.8, .7), .5 * s, 2.6 * s, int(z * 3))
    lantern(m, (-4.6, -7.6, 7), 1.2); lantern(m, (2.8, 3, 8.2), 1.1); pad(m, 54, 40, 1.0, (0, 0, -.8), 4, 26); RU[m] = "Шахта: каньон"
def facet_rock(r, seed):
    q = random.Random(seed); bm = kit.ico(r, 1)
    for v in bm.verts: v.co *= q.uniform(.78, 1.15)
    return bm

def temple():
    m = "MountainTemple" # беседка с колоколом: две крыши, красные колонны
    for i, (w, d, z) in enumerate(((32, 26, 0), (28, 22, 1.0), (24.5, 18.5, 2.0))): slab(m, "StoneDark" if i % 2 else "Stone", w, d, 1.1, (0, 0, z + .5), i + 3, w=.006)
    for i in range(4): slab(m, "Stone", 9.4, 1.6, .75, (0, -10.2 - i * 1.5, 2.5 - i * .72), i + 9, w=.01)
    for s in (-1, 1):
        slab(m, "StoneDark", 1.6, 7.4, 1.6, (s * 5.7, -12.2, 1.9), 4, (R(24), 0, 0), .02); slab(m, "Stone", 2.6, 2.6, 5.2, (s * 9, -13.6, 2.4), 7 + s, w=.03); slab(m, "StoneDark", 3.4, 3.4, .8, (s * 9, -13.6, 5.2), 2); P(m, "Lamp", sk.lathe([(.7, 0), (.9, .4), (.7, 1.3)], 8), (s * 9, -13.6, 5.5)); P(m, "StoneDark", sk.lathe([(2.0, 0), (1.9, .3), (.7, 1.3), (.3, 1.9), (0, 2.0)], 8), (s * 9, -13.6, 6.8), (0, 0, PI / 8)); cap(m, 2.8, 2.8, .6, (s * 9, -13.6, 7.7), 3)
    for x in (-10, -3.8, 3.8, 10):
        for y in (-7, 7): bar(m, "RedPaint", (x, y, 3), (x, y, 12.6), .62, 12); P(m, "Gold", sk.lathe([(.8, 0), (.85, .3), (.7, .5)], 12), (x, y, 3)); P(m, "Gold", sk.lathe([(.66, 0), (.85, .3), (.8, .55)], 12), (x, y, 11.8))
    for y in (-7, 7): bx(m, "RedPaint", 23, .9, 1.1, (0, y, 12.8), r=.1); bx(m, "GreenPaint", 21.4, .5, .5, (0, y, 11.3), r=.06)
    for x in (-10, 10): bx(m, "RedPaint", .9, 14.6, 1.1, (x, 0, 12.8), r=.1)
    def pag(w, d, z, h, tw, td):     # крыша с загнутыми углами
        N = 6; ps = []
        for lay in range(6):
            t = lay / 5; a = w + (tw - w) * t; b = d + (td - d) * t; zz = z + h * (t ** 1.7); row = []
            for sx, sy, ex, ey in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)):
                for i in range(N): u = i / N; k = abs(2 * u - 1) ** 4 * (1 - t) ** 2; row.append((a * (sx + (ex - sx) * u) * (1 + .05 * k), b * (sy + (ey - sy) * u) * (1 + .05 * k), zz + 1.9 * k))
            ps.append(row)
        P(m, "RedRoof", loft([[(x, y, q_ - .7) for x, y, q_ in ps[0]]] + ps))
        for sx in (-1, 1):
            for sy in (-1, 1): P(m, "Gold", sweep([(sx * (w + (tw - w) * t) * (1.05 if t == 0 else 1), sy * (d + (td - d) * t) * (1.05 if t == 0 else 1), z + h * t ** 1.7 + (1.95 * (1 - t) ** 2) + .1) for t in (0, .2, .4, .7, 1)], ov(.55, .55, 7), None, 2)); P(m, "Gold", sk.sphere(.45, 8, 6), (sx * w * 1.06, sy * d * 1.06, z + 2.15))
        up = [[(x * .985, y * .985, q_ + .14) for x, y, q_ in ps[1]]] + [[(x * .98, y * .98, q_ + .75) for x, y, q_ in r_] for r_ in ps[2:5]] + [[(x * .7, y * .7, q_ + .5) for x, y, q_ in ps[5]]]
        P(m, "Snow", loft(up))
    pag(14.4, 11, 13.6, 5.2, 6.4, 4.4)
    for x in (-5, 5):
        for y in (-3, 3): bar(m, "RedPaint", (x, y, 18.4), (x, y, 22), .4, 10)
    bx(m, "RedPaint", 11, 7, .8, (0, 0, 21.8), r=.1); pag(8.4, 6.4, 22, 5.6, 1.2, .8)
    P(m, "Gold", sk.lathe([(1.1, 0), (.6, .6), (.9, 1.3), (.35, 2.2), (.5, 2.8), (.08, 4.4), (0, 4.5)], 14), (0, 0, 27.4))
    # колокол
    bar(m, "DarkWood", (-9.8, 0, 11.8), (9.8, 0, 11.8), .5, 8); bar(m, "SteelDark", (0, 0, 10.2), (0, 0, 11.6), .25, 8)
    P(m, "Brass", sk.lathe([(2.2, 0), (2.45, .15), (2.3, .7), (1.85, 1.6), (1.65, 3.2), (1.4, 4.1), (.7, 4.6), (0, 4.7)], 24, caps=False), (0, 0, 5.8)); P(m, "Gold", ring(1.95, .12, 24, 6), (0, 0, 7.2)); P(m, "Gold", ring(1.68, .1, 24, 6), (0, 0, 9)); P(m, "SteelDark", sk.lathe([(0, 0), (.45, .15), (.5, .5), (.2, .9), (.12, 3), (0, 3)], 10), (0, 0, 5.4))
    bar(m, "Wood", (2.9, -.4, 7.4), (8, -.4, 7.6), .42, 10); [bar(m, "Rope", (x, -.4, 7.7), (x, 0, 11.6), .08, 5) for x in (4, 7)]
    pad(m, 50, 40, 1.0, (0, 0, -.9), 3, 26); RU[m] = "Горный храм с колоколом: перевал"

def palace():
    m = "IcePalace"    # ледяной дворец: ворота 9 x 11, зал с троном
    q = random.Random(9); seed = 0
    def tower(x, y, r, h, tip, mat):
        n = 8; g = lambda k, z: [(x + r * k * math.cos(2 * PI * i / n + PI / 8), y + r * k * math.sin(2 * PI * i / n + PI / 8), z) for i in range(n)]
        P(m, mat, loft([g(1.18, -1), g(1.05, 2.5), g(.95, h * .55), g(.95, h - 1.2), g(1.22, h), g(1.22, h + 1.3), g(1, h + 1.3)]))
        for i in range(n): a = 2 * PI * i / n + PI / 8; crystal(m, "IcePale", (x + r * 1.08 * math.cos(a), y + r * 1.08 * math.sin(a), h + .9), (math.cos(a) * .15, math.sin(a) * .15, 1), .42, 2.4, i)
        g2 = lambda k, z: [(x + r * k * math.cos(2 * PI * i / n + PI / 8), y + r * k * math.sin(2 * PI * i / n + PI / 8), z) for i in range(n)]
        P(m, "IceDeep", loft([g2(.95, h + 1.2), g2(.55, h + 1.2 + tip * .4), g2(.03, h + 1.2 + tip)])); P(m, "Gem", sk.sphere(.42, 8, 6), (x, y, h + 1.2 + tip))
        for z in (h * .45, h * .72): bx(m, "Gem", .9, .3, 2, (x, y - r * .93, z), r=.12)
    tower(-13.5, -5, 3.4, 15, 9, "IceBlue"); tower(13.5, -5, 3.4, 15, 9, "IceBlue"); tower(-9.5, 9, 4.0, 22, 11, "IcePale"); tower(9.5, 9, 3.6, 19, 10, "IcePale"); tower(0, 12.5, 4.6, 30, 14, "IceBlue")
    for s in (-1, 1): slab(m, "IcePale", 7, 2.6, 13, (s * 8, -5, 5.6), 3 + s, w=.02); slab(m, "IceBlue", 2.4, 13, 12.5, (s * 12, 2, 5.4), 5 + s, w=.02); slab(m, "IceDeep", 1.5, 3.4, 11, (s * 5.1, -5.2, 5), 8 + s, w=.02)
    P(m, "IceDeep", sweep([(-5.1, -5.2, 10), (-4, -5.2, 13), (0, -5.2, 15.6), (4, -5.2, 13), (5.1, -5.2, 10)], ov(1.6, 3.2, 8, 4), None, 4)); slab(m, "IcePale", 21, 2.4, 3.6, (0, -5, 14.6), 15, w=.015)
    for i in range(9): crystal(m, "IceBlue", (-9 + i * 2.25, -5, 16), (0, 0, 1), .6, 2.8 + 1.8 * (4 - abs(i - 4)) / 4, i + 4)
    slab(m, "IceBlue", 24, 2.4, 12.5, (0, 9.4, 5.4), 17, w=.015); slab(m, "IcePale", 23, 15, .9, (0, 2, .1), 18, w=.008); slab(m, "IceBlue", 24, 15, 1.2, (0, 2, 12.2), 19, w=.01); pad(m, 22, 13, 1.6, (0, 2.4, 12.6), 4, 20)
    for i in range(3): slab(m, "IceBlue", 11 - i, 1.5, .5, (0, -7.4 - i * 1.4, .4 - i * .12), i, w=.01)
    # трон
    slab(m, "IceDeep", 7, 5, .9, (0, 5.4, .9), 21, w=.01); slab(m, "IcePale", 3.6, 3, 2, (0, 5.8, 2.2), 22, w=.02)
    for i in range(7): crystal(m, "Gem" if i == 3 else ("IceBlue", "IcePale")[i % 2], (-1.8 + i * .6, 7.3, 2), ((i - 3) * .07, .06, 1), .5, 7.4 - abs(i - 3) * 1.2, i + 30)
    for s in (-1, 1): crystal(m, "IceBlue", (s * 2.1, 4.9, 1.2), (s * .06, 0, 1), .5, 3.2, 40 + s); crystal(m, "Gem", (s * 8.4, 5, .3), (-s * .1, -.1, 1), .75, 5, 44 + s); crystal(m, "IceBlue", (s * 9.6, 4.2, .3), (-s * .25, -.1, 1), .6, 3.6, 46 + s)
    for i in range(12):
        a = PI * (.1 + 1.0 * i / 6) if i < 6 else -PI * (.1 + (i - 6) / 6)
        x, y = 20 * math.cos(a), 1 + 15 * math.sin(a)
        if y < -4 and abs(x) < 9: continue
        crystal(m, ("IceBlue", "IcePale", "IceDeep")[i % 3], (x, y, -.8), (math.cos(a) * .35, math.sin(a) * .35, 1), q.uniform(.9, 1.6), q.uniform(4, 8), i + 60)
    pad(m, 54, 42, 1.0, (0, 1, -.9), 6, 28); RU[m] = "Ледяной дворец: ледник"

def forge():
    m = "LavaForge"    # кузница на лаве: горн с трубой, наковальня, молот
    slab(m, "BasaltTop", 32, 22, 1.2, (0, 0, .1), 2, w=.006)
    for i, (x, y, h) in enumerate([(-15, -9, 9), (15, -9, 9), (-15, 0, 10.5), (15, 0, 10.5), (-15, 9, 12), (15, 9, 12), (-10, 10, 12), (10, 10, 12), (-5, 10.4, 11), (5, 10.4, 11), (0, 10.6, 12), (-15, -4.5, 7), (15, -4.5, 7), (-15, 4.6, 11), (15, 4.6, 11)]):
        n = 6; r = 2.7 if y > 8 or abs(y) == 4.5 or y == 4.6 else 2.2; a0 = i * .4; g = lambda k, z: [(x + r * k * math.cos(2 * PI * j / n + a0), y + r * k * math.sin(2 * PI * j / n + a0), z) for j in range(n)]
        P(m, "Basalt" if i % 3 else "BasaltTop", loft([g(1.05, -1), g(1, h - .3), g(.88, h)]))
    # крыша из плит
    for s in (-1, 1):
        for i in range(4): slab(m, "BasaltTop" if i % 2 else "Basalt", 8.7, 23.5, 1.2, (-13 + i * 8.7, 0, 0) if False else (s * (12.6 - i * 3.9), 1, 11.8 + i * 1.7), i + s * 5, (0, s * R(23), 0), .012) if i < 4 and i % 1 == 0 and i < 3 else None
    slab(m, "Basalt", 6.4, 24, 1.3, (0, 1, 17.2), 12, w=.01)
    for y in (-9.4, 9.8): bar(m, "SteelDark", (-14.6, y, 10.8), (14.6, y, 10.8), .5, 8); bar(m, "SteelDark", (0, y, 10.8), (0, y, 16.8), .4, 8)
    # горн и труба
    slab(m, "Stone", 11, 5.4, 6, (0, 6.4, 3.4), 7, w=.012); bx(m, "Basalt", 7.4, 1, 4, (0, 3.7, 3.8), r=.2); P(m, "Lava", kit.box(6.2, .3, 2.9), (0, 3.15, 3.7)); P(m, "LavaHot", kit.box(4.2, .3, 1.3), (0, 3.05, 3.1))
    for x in (-2.4, -.8, .8, 2.4): bar(m, "SteelDark", (x, 2.9, 2.1), (x, 2.9, 5.3), .17, 6)
    n = 8; g = lambda r, z: [(r * math.cos(2 * PI * j / n + PI / 8), 7.4 + r * math.sin(2 * PI * j / n + PI / 8), z) for j in range(n)]
    P(m, "Stone", loft([g(3.8, 6), g(3.2, 12), g(2.6, 24), g(3.3, 24.4), g(3.3, 26), g(2.2, 26), g(1.8, 24)])); P(m, "Lava", sk.lathe([(1.95, 0), (0, .3)], 12, caps=False), (0, 7.4, 24.8))
    for z in (10, 15, 20): P(m, "SteelDark", ring(3.45 - z * .045, .24, 16, 6), (0, 7.4, z))
    # лавовый жёлоб и котёл
    for s in (-1, 1): bx(m, "Basalt", .8, 12, 1.0, (9.2 + s * 1.5, 1, 1.0), r=.12)
    P(m, "Lava", kit.box(2.3, 12, .35), (9.2, 1, 1.05)); P(m, "SteelDark", sk.lathe([(0, 0), (1.6, .2), (2.4, 1.2), (2.6, 2.8), (2.75, 3.0), (2.45, 3.1), (2.2, 2.6), (0, 2.5)], 18, caps=False), (9.2, -7.2, 1)); P(m, "LavaHot", sk.lathe([(2.25, 0), (0, .15)], 18, caps=False), (9.2, -7.2, 3.6))
    # наковальня и большой молот
    c = (-1, -4.4); slab(m, "DarkWood" if False else "StoneDark", 3.6, 3, 2, (c[0], c[1], 1.6), 6, w=.02)
    P(m, "Steel", loft([[(c[0] + a * sx, c[1] + b * sy, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in ((1.5, 1.1, 2.6), (1.4, 1.0, 3.0), (.8, .65, 3.4), (.8, .65, 3.9), (2.0, 1.0, 4.4), (2.1, 1.05, 5.2))])); P(m, "Steel", sk.lathe([(.85, 0), (.6, 1.2), (.06, 2.6)], 12), (c[0] + 2.0, c[1], 4.75), (0, HP, 0)); bx(m, "Lava", 2.6, .4, .22, (c[0] - .3, c[1], 5.32), (0, 0, .2), .06)
    bar(m, "DarkWood", (-4.2, -5.2, 1), (-6.4, -4, 7.6), .28, 8); bx(m, "SteelDark", 3.2, 1.7, 1.7, (-6.5, -3.95, 8), (0, R(18), .1), .22)
    bx(m, "SteelDark", 7, .5, 3.6, (-12.4, 3, 5), (0, 0, HP), .1)
    for i, (y, L) in enumerate(((.6, 2.6), (2, 3.2), (3.4, 2.4), (4.8, 3))): bar(m, "DarkWood", (-11.8, y, 6 - L), (-11.8, y, 6), .13, 6); bx(m, "Steel", .5, 1.0, .8, (-11.8, y, 6 - L), r=.08)
    pad(m, 0.1, 0.1, .1, (0, 0, 0), 1, 6) if False else None
    for i in range(8): a = PI * i / 7; slab(m, "Basalt", 4, 3, 2.2, (19 * math.cos(a), 1 + 13 * math.sin(a), .2), i + 50, (0, .2, a), .1)
    RU[m] = "Кузница на лаве: вулкан"

def chapel():
    m = "BurntHall"  # обгоревший дом с колокольней: башня слева от входа накренилась, полкрыши нет
    for i in range(9): bx(m, "CharLight" if i % 3 else "Char", 18, 1.7, .5, (0, -6.8 + i * 1.75, .4), r=.05)
    q = random.Random(5)
    def wall(x0, y0, x1, y1, n, hs):
        a, b = V((x0, y0, 0)), V((x1, y1, 0)); d = (b - a) / n; ang = math.atan2(d.y, d.x)
        for i in range(n):
            h = hs(i / (n - 1)) * q.uniform(.9, 1.05); c = a + d * (i + .5)
            if h > .5: P(m, "Char" if q.random() < .6 else "CharLight", loft([[(sx * (d.length / 2 - .04), sy * .32, z + (.7 * sx * (1 if i % 2 else -1) if z > 1 else 0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z in (0, h)]), c + V((0, 0, .4)), (0, 0, ang))
    wall(-9, -7.4, -9, 9, 10, lambda t: 9.6); wall(9, -7.4, 9, 9, 10, lambda t: 9.2 - 6 * max(0, .55 - t)); wall(-9, 9, 9, 9, 11, lambda t: 9.4 + 6.4 * (1 - abs(2 * t - 1))); wall(-9, -7.4, -3.2, -7.4, 4, lambda t: 9.4 + 3 * t); wall(3.2, -7.4, 9, -7.4, 4, lambda t: 9 - 5 * t)
    bx(m, "Char", 7.4, .9, .9, (0, -7.4, 9.3), (0, .06, 0), .1); [bx(m, "Char", .9, .9, 9, (s * 3.4, -7.4, 4.8), r=.1) for s in (-1, 1)]
    for i in range(6):       # стропила
        y = -7 + i * 3.1; bar(m, "Char", (-9.8, y, 9.4), (0, y, 17), .34, 6); 
        if i > 1: bar(m, "Char", (9.8, y, 9.4), (0, y, 17), .34, 6)
        else: bar(m, "Char", (4.5 + i, y, 13 - i), (0, y, 17), .32, 6)
    bar(m, "Char", (0, -8, 17), (0, 9.6, 17), .42, 7)
    for i in range(7):
        if i in (2, 5): continue
        y0 = -8 + i * 2.55; quad(m, "Char" if i % 2 else "CharLight", [(-10.8, y0, 9), (-10.8, y0 + 2.4, 9), (-.2, y0 + 2.4, 17.4), (-.2, y0, 17.4)], .3)
    for i in (4, 6): y0 = -8 + i * 2.55; quad(m, "Char", [(10.8, y0, 9), (10.8, y0 + 2.4, 9), (.2, y0 + 2.4, 17.4), (.2, y0, 17.4)], .3)
    # башня
    T = Euler((R(3), R(5), 0)); o = V((-13.2, -5.6, 0)); W = lambda p: (o + (lambda v: (v.rotate(T), v)[1])(V(p)))
    for sx in (-1, 1):
        for sy in (-1, 1): bar(m, "Char", W((sx * 3, sy * 3, -1)), W((sx * 2.7, sy * 2.7, 24)), .5, 7)
    for i in range(8):
        for s, r in ((-1, 0), (1, 0), (-1, HP), (1, HP)):
            if (i, s, r) in ((3, -1, 0), (6, 1, HP), (5, -1, HP), (7, -1, 0)): continue
            bx(m, "Char" if (i + s) % 3 else "CharLight", 5.8, .35, 1.75, W((s * 2.95 if r else 0, 0 if r else s * 2.95, 1.2 + i * 1.9)), (T.x, T.y, r), .06)
    bx(m, "Char", 7, 7, .7, W((0, 0, 16.6)), T, .1); bx(m, "Char", 7, 7, .7, W((0, 0, 23.8)), T, .1); n = 4
    P(m, "Char", loft([[tuple(W((r * math.cos(PI / 4 + HP * j), r * math.sin(PI / 4 + HP * j), z))) for j in range(4)] for r, z in ((5.6, 24.1), (2.6, 29), (.1, 36))])); bar(m, "SteelDark", W((0, 0, 35.4)), W((0, 0, 39)), .2, 7); bar(m, "SteelDark", W((-2.2, 0, 38)), W((2, 0, 38)), .14, 6); P(m, "Gold", plate([(0, -.6), (1.5, 0), (0, .6)], .2, None, .03), W((1.9, 0, 38)), T); P(m, "Gold", plate([(0, 0), (-1.3, .8), (-.9, 0), (-1.3, -.8)], .2, None, .03), W((-1.4, 0, 38)), T)
    P(m, "Brass", sk.lathe([(1.5, 0), (1.65, .1), (1.3, 1), (1.05, 2.2), (.5, 2.7), (0, 2.8)], 18, caps=False), W((0, 0, 19)), T); bar(m, "Char", W((-2.8, 0, 22.2)), W((2.8, 0, 22.2)), .28, 6)
    # витраж уцелел, алтарь со свечами
    for i in range(12):
        a0, a1 = 2 * PI * i / 12 + .04, 2 * PI * (i + 1) / 12 - .04
        P(m, ("GlassRed", "GlassGold", "GlassBlue")[i % 3], plate([(.7 * math.cos(a0), .7 * math.sin(a0)), (2.3 * math.cos(a0), 2.3 * math.sin(a0)), (2.3 * math.cos(a1), 2.3 * math.sin(a1)), (.7 * math.cos(a1), .7 * math.sin(a1))], .2, None, .02), (0, 8.55, 11.6))
    P(m, "SteelDark", ring(2.45, .2, 28, 6), (0, 8.5, 11.6), (HP, 0, 0)); P(m, "GlassGold", sk.lathe([(.62, 0), (0, .1)], 12, caps=False), (0, 8.5, 11.6), (HP, 0, 0))
    slab(m, "Stone", 6, 2.6, 3, (0, 5.6, 2), 3, w=.015); slab(m, "StoneDark", 6.8, 3.2, .5, (0, 5.6, 3.6), 4, w=.01)
    for x, h in ((-2.6, 1.1), (-1.9, .7), (1.8, .9), (2.6, 1.3)): bar(m, "Cream", (x, 5.6, 3.8), (x, 5.6, 3.8 + h), .22, 8); P(m, "Ember", sk.lathe([(.02, 0), (.14, .15), (.02, .5)], 6), (x, 5.6, 3.85 + h))
    for s in (-1, 1):
        for y in (-3.4, .2): bx(m, "Char", 4.6, .9, .35, (s * 5.2, y, 1.9), (0, .04 * s, .05 * y), .06); bx(m, "Char", 4.6, .3, 1.5, (s * 5.2, y + .6, 2.9), (0, 0, .05 * y), .06); [bx(m, "Char", .3, .8, 1.4, (s * 5.2 + d * 1.9, y, 1.1), r=.05) for d in (-1, 1)]
    bar(m, "Char", (4, -1, .8), (9.6, 5, 6.6), .5, 7); cap(m, 5, 4, 1.4, (6.4, 4.6, .4), 3); cap(m, 8, 5, .8, (-6, -2, .3), 5); pad(m, 46, 34, 1.0, (-2, 0, -.8), 4, 24); RU[m] = "Обгоревший дом с башней: горелый лес"

def dig():
    m = "DigSite"      # раскоп: шатёр слева, помост справа; кости мамонта ставит PlaceGen (RibCage, MammothSkull)
    P(m, "Dirt", snow_pad(44, 30, 1.1, 4, 26), (0, 1, -.6))
    def tent(c, w, d, h):
        x, y = c
        for s in (-1, 1): quad(m, "Canvas" if s < 0 else "CanvasDark", [(x, y - d, h), (x, y + d, h), (x + s * w, y + d, .4), (x + s * w, y - d, .4)], .18)
        P(m, "CanvasDark", loft([[(x - w, y + d - .1, .4), (x + w, y + d - .1, .4), (x + .1, y + d - .1, h), (x - .1, y + d - .1, h)], [(x - w, y + d + .1, .4), (x + w, y + d + .1, .4), (x + .1, y + d + .1, h), (x - .1, y + d + .1, h)]]))
        for yy in (-d + .3, d - .3): bar(m, "Wood", (x, y + yy, 0), (x, y + yy, h + .6), .24, 7)
        bar(m, "Wood", (x, y - d - .5, h - .1), (x, y + d + .5, h - .1), .22, 7)
        for s in (-1, 1): [(bar(m, "Rope", (x + s * w * .7, y + e * d, h * .33), (x + s * (w + 2.4), y + e * d * 1.1, .1), .07, 5), bar(m, "DarkWood", (x + s * (w + 2.4), y + e * d * 1.1, -.2), (x + s * (w + 2.7), y + e * d * 1.12, 1), .14, 6)) for e in (-1, 1)]
    tent((-14.5, 2), 6, 6.4, 9.4)
    bx(m, "LightWood", 5.4, 2.8, .35, (-14.5, 5.6, 3), r=.06); [bx(m, "DarkWood", .35, .35, 2.8, (-14.5 + a * 2.3, 5.6 + b, 1.5), r=.05) for a in (-1, 1) for b in (-1, 1)]
    P(m, "Bone", sweep([(-16.4, 5.4, 3.5), (-15, 5.8, 3.7), (-13.6, 5.4, 3.6)], ov(.4, .4, 8), [1.3, .7, 1.3], 3)); bx(m, "Cream", 1.7, 1.2, .08, (-12.9, 5.8, 3.25), (0, 0, .3), .02); P(m, "Steel", ring(.5, .09, 16, 6), (-14.2, 5, 3.32)); bar(m, "DarkWood", (-14.0, 4.5, 3.32), (-13.6, 3.9, 3.32), .1, 6)
    # помост с воротом
    for x in (12, 20):
        for y in (-5, 7): bar(m, "Wood", (x, y, -.4), (x, y, 11.4), .4, 8)
    for z in (5.6, 11): [bar(m, "Wood", (11.2, y, z), (20.8, y, z), .32, 7) for y in (-5, 7)]; [bar(m, "Wood", (x, -5.8, z), (x, 7.8, z), .32, 7) for x in (12, 20)]
    for i in range(5): bx(m, "LightWood", 1.75, 13.4, .35, (12.5 + i * 1.8, 1, 6.1), r=.05)
    bar(m, "Wood", (12, -5, .4), (12, 7, 5.6), .2, 6); bar(m, "Wood", (20, 7, .4), (20, -5, 5.6), .2, 6)
    for i in range(6): bar(m, "Wood", (14.4, -7.4 + i * .42, .9 + i * .95), (17.6, -7.4 + i * .42, .9 + i * .95), .17, 6)
    for x in (14.4, 17.6): bar(m, "Wood", (x, -7.8, -.2), (x, -4.9, 6.6), .2, 6)
    bar(m, "DarkWood", (12, 1, 11.2), (6.4, 1, 13.4), .34, 7); P(m, "SteelDark", sk.lathe([(.7, -.2), (.55, 0), (.7, .2)], 14), (6.6, 1, 13), (HP, 0, 0)); bar(m, "Rope", (6.2, 1, 12.6), (6.2, 1, 7.4), .1, 5); P(m, "SteelDark", ring(.5, .13, 14, 6), (6.2, 1, 7), (HP, 0, 0))
    # ограждение из колышков с лентой, тачка, лопаты, ящики
    pts = [(-7.6, -9.6), (-3.6, -11.4), (3.8, -11.4), (8.4, -9.4)]
    for x, y in pts: bar(m, "Wood", (x, y, -.4), (x, y, 3), .18, 6)
    for (a, b), (c, d) in ((pts[0], pts[1]), (pts[2], pts[3])): quad(m, "RedPaint", [(a, b, 2.7), (c, d, 2.6), (c, d + .06, 2.2), (a, b + .06, 2.3)], .06)
    P(m, "Rust", loft([[(9.4 + a * sx, -7 + b * sy, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in ((.8, 1.1, 1.1), (1.5, 1.9, 2.6), (1.4, 1.8, 2.6), (.7, 1.0, 1.4))])); P(m, "SteelDark", ring(.6, .16, 16, 6), (9.4, -9.2, .7), (0, HP, 0)); [bar(m, "Wood", (9.4 + s * .7, -8.8, .9), (9.4 + s * 1.2, -3.4, 2.2), .13, 6) for s in (-1, 1)]; P(m, "Dirt", snow_pad(2.4, 3.2, .7, 2, 10), (9.4, -7, 2.3))
    for x, r_ in ((-6.4, .25), (-5.6, -.2)): bar(m, "Wood", (x, 9.5, 0), (x + r_, 10, 5), .13, 6); P(m, "Steel", loft([[(x - .5, 9.4, 1.0), (x + .5, 9.4, 1.0), (x + .5, 9.5, 1.0), (x - .5, 9.5, 1.0)], [(x - .35, 9.3, -.4), (x + .35, 9.3, -.4), (x + .35, 9.36, -.4), (x - .35, 9.36, -.4)]]))
    crate(m, (-7.4, 3.4, .2), 2.6, .3); crate(m, (-7.2, 6.4, .2), 2.2, -.2); lantern(m, (-14.5, -4.8, 7.6), 1.3); lantern(m, (12, -5.7, 9.6), 1.3); RU[m] = "Раскоп мамонта: кладбище"

def workshop():
    m = "SantaWorkshop" # мастерская подарков: колонны-леденцы, конвейер, часы, труба
    for i in range(10): bx(m, "LightWood", 28, 1.9, .5, (0, -8 + i * 1.92, .45), r=.05)
    for s in (-1, 1):
        bx(m, "RedPaint", .9, 18, 11, (s * 13.6, .8, 5.8), r=.12); bx(m, "RedPaint", 6.2, .9, 11, (s * 10.6, -8, 5.8), r=.12); bx(m, "Icing", 6.6, 1.2, .8, (s * 10.6, -8, 1.0), r=.12); bx(m, "Icing", 6.6, 1.2, .7, (s * 10.6, -8, 11.2), r=.12)
        x = s * 10.5; bx(m, "Icing", 3.8, .5, 4.6, (x, -8.5, 6.2), r=.14); bx(m, "Lamp", 3.0, .4, 3.8, (x, -8.62, 6.2), r=.08); bx(m, "Icing", .3, .3, 3.8, (x, -8.8, 6.2), r=.05); bx(m, "Icing", 3, .3, .3, (x, -8.8, 6.2), r=.05); cap(m, 4.6, 1.6, .6, (x, -8.8, 3.7), 2)
        stripes(m, (s * 6.7, -9.6, .4), (s * 6.7, -9.6, 11.4), .8, 9); P(m, "CandyYellow", sk.sphere(1.1, 10, 6), (s * 6.7, -9.6, 12))
    bx(m, "RedPaint", 28, .9, 11, (0, 9.6, 5.8), r=.12); bx(m, "GreenPaint", 15, 1.3, 1.6, (0, -8.6, 11.6), r=.16)
    roof(m, "DarkWood", -15.4, 15.4, 9.6, 11.6, 9.4, 2.0, n=9)
    for s, y in ((-1, -8.1), (1, 9.7)): P(m, "RedPaint", loft([[(-13.4, y + d, 11.3), (13.4, y + d, 11.3), (.2, y + d, 20.6), (-.2, y + d, 20.6)] for d in (-.4, .4)])) if False else None
    for x in (-13.6, 13.6): P(m, "RedPaint", loft([[(x + d, -8.4, 11.2), (x + d, 10, 11.2), (x + d, .4, 20.4), (x + d, -.4, 20.4)] for d in (-.4, .4)]))
    # фронтон с часами над входом
    P(m, "GreenPaint", plate([(-6.4, 0), (6.4, 0), (6.4, 3), (0, 9.2), (-6.4, 3)], 1.0, None, .1), (0, -10.4, 12)); [bar(m, "Snow", (s * 6.9, -10.4, 15), (0, -10.4, 21.7), .75, 8) for s in (-1, 1)]
    for s in (-1, 1): bx(m, "GreenPaint", .8, 5, 3, (s * 6.0, -8, 13.5), r=.1); quad(m, "Snow", [(0, -10.6, 21.9), (0, -3, 21.9), (s * 7.2, -3, 14.9), (s * 7.2, -10.6, 14.9)], .7)
    P(m, "Icing", sk.lathe([(2.7, 0), (2.7, .3), (0, .32)], 28, caps=False), (0, -10.9, 16), (HP, 0, 0)); P(m, "Gold", ring(2.75, .26, 30, 8), (0, -11.1, 16), (HP, 0, 0)); bar(m, "SteelDark", (0, -11.35, 16), (0, -11.35, 18), .16, 6); bar(m, "SteelDark", (0, -11.35, 16), (1.2, -11.35, 16.7), .18, 6)
    for k in range(12): a = 2 * PI * k / 12; P(m, "CandyRed" if k % 3 == 0 else "CandyGreen", sk.sphere(.2 if k % 3 else .3, 8, 5), (2.2 * math.cos(a), -11.2, 16 + 2.2 * math.sin(a)))
    # гирлянда
    C = ("CandyRed", "CandyYellow", "CandyGreen", "CandyBlue")
    for i in range(16): u = i / 15; x = -13 + 26 * u; P(m, C[i % 4], kit.ico(.42, 1), (x, -10.9 if abs(x) < 7 else -9.2, 10.3 - 1.1 * math.sin(PI * ((u * 4) % 1))))
    # труба с дымоходом-леденцом
    stripes(m, (9, 4, 13), (9, 4, 25), 1.5, 6, seg=16); P(m, "Icing", ring(1.6, .4, 20, 8), (9, 4, 25)); cap(m, 4, 4, .8, (9, 4, 25.1), 3)
    # конвейер с подарками, верстак, шестерни
    bx(m, "SteelDark", 18, 3, .5, (-2, 5.2, 3), r=.1); bx(m, "GreenPaint", 18.4, .4, 1.1, (-2, 3.6, 3), r=.1); bx(m, "GreenPaint", 18.4, .4, 1.1, (-2, 6.8, 3), r=.1); [bx(m, "GreenPaint", .6, 3, 2.6, (x, 5.2, 1.6), r=.08) for x in (-10, -2, 6)]
    for i, x in enumerate((-9, -5.4, -1.8, 1.8, 5)):
        c = C[i % 4]; s_ = 1.9 + .3 * (i % 2); bx(m, c, s_, s_, s_, (x, 5.2, 3.3 + s_ / 2), (0, 0, .15 * (i % 3 - 1)), .1); bx(m, "Icing", s_ + .1, .4, s_ + .1, (x, 5.2, 3.3 + s_ / 2), (0, 0, .15 * (i % 3 - 1)), .04); bx(m, "Icing", .4, s_ + .1, s_ + .1, (x, 5.2, 3.3 + s_ / 2), (0, 0, .15 * (i % 3 - 1)), .04)
    bx(m, "RedPaint", 5, 4, 6, (9.4, 5.4, 3.6), r=.3); P(m, "Gold", gear(12, 1.35, 1.75, .4, .4), (9.4, 3.2, 4.6)); P(m, "Gold", gear(9, .85, 1.2, .4, .3), (7.6, 3.2, 2.8)); bar(m, "SteelDark", (11.2, 3.3, 5.6), (11.2, 2.2, 6.6), .16, 7); P(m, "CandyRed", sk.sphere(.42, 10, 7), (11.2, 2.1, 6.7)); P(m, "Lamp", sk.sphere(.55, 10, 7), (9.4, 5.4, 6.9))
    bx(m, "DarkWood", 3, 8, .5, (-11.3, -1, 3.4), r=.08); [bx(m, "DarkWood", .5, .5, 2.8, (-11.3 + a, -1 + b, 1.9), r=.05) for a in (-1.1, 1.1) for b in (-3.4, 3.4)]
    # сани-игрушка и мишка на верстаке
    P(m, "Fur", sc.mesh_bm(sc.U(sc.ell((0, 0, .8), (.7, .6, .8)), sc.ball((0, 0, 1.9), .58), sc.ball((-.45, 0, 2.35), .22), sc.ball((.45, 0, 2.35), .22), sc.ell((-.7, -.3, 1.1), (.25, .3, .5)), sc.ell((.7, -.3, 1.1), (.25, .3, .5)), sc.ell((-.4, -.6, .3), (.3, .5, .28)), sc.ell((.4, -.6, .3), (.3, .5, .28)), k=.12), (-1.6, -1.6, -.2), (1.6, 1.2, 3), 700, .09), (-11.3, -2.8, 3.65), (0, 0, HP))
    bx(m, "CandyBlue", 1.2, 1.8, .7, (-11.2, 1.2, 4.2), r=.12); [P(m, "CandyYellow", sk.lathe([(.3, -.08), (.34, 0), (.3, .08)], 10), (-11.2 + a, 1.2 + b, 3.9), (0, HP, 0)) for a in (-.65, .65) for b in (-.55, .55)]
    for i, (x, y, s_) in enumerate(((17.5, -8, 2.8), (19.6, -5.6, 2.1), (17.8, -5, 1.8), (-18, -7.4, 2.6), (-17.4, -4.6, 1.9))): c = C[(i + 1) % 4]; bx(m, c, s_, s_, s_, (x, y, s_ / 2), (0, 0, i * .5), .12); bx(m, "CandyYellow", s_ + .1, .4, s_ + .1, (x, y, s_ / 2), (0, 0, i * .5), .04); bx(m, "CandyYellow", .4, s_ + .1, s_ + .1, (x, y, s_ / 2), (0, 0, i * .5), .04)
    lantern(m, (0, 0, 9.6), 1.5); pad(m, 50, 34, 1.0, (0, 0, -.8), 5, 26); RU[m] = "Мастерская подарков: рождественская долина"

# ================================================================ опасности на дороге
def hazards():
    m = "RollLog"; g = lambda k, y: [(2.6 * k * (1 + .05 * math.sin(3 * a + y)) * math.cos(a), y, 2.6 * k * (1 + .05 * math.sin(3 * a + y)) * math.sin(a)) for a in [2 * PI * i / 14 for i in range(14)]]
    P(m, "Bark", loft([g(.97, -8), g(1, -7.6), g(1, -2), g(.97, 3), g(1, 7.6), g(.96, 8)]))
    for s in (-1, 1): P(m, "Cut", sk.lathe([(2.4, 0), (2.3, .1), (0, .12)], 14, caps=False), (0, s * 8, 0), (-s * HP, 0, 0)); [P(m, "Bark", ring(r, .07, 16, 4), (0, s * 8.12, 0), (HP, 0, 0)) for r in (.8, 1.5)]
    for a, y, L in ((.5, -4.4, 1.6), (2.4, .6, 1.3), (4.3, 4.6, 1.7), (5.5, -1.4, 1.1)): d = V((math.cos(a), .25, math.sin(a))); bar(m, "Bark", d * 2.1 + V((0, y, 0)), d * (2.4 + L) + V((0, y, 0)), .5, 8, .36); P(m, "Cut", sk.lathe([(.32, 0), (0, .03)], 8, caps=False), d * (2.4 + L) + V((0, y, 0)), quat(d))
    RU[m] = "Бревно, катится через дорогу"
    m = "RollRock"; f = sc.facets(sc.ball((0, 0, 0), 4.7), .85, .3, 8); P(m, "Stone", sc.mesh_bm(f, (-6, -6, -6), (6, 6, 6), 520, .34, .2))
    f = sc.facets(sc.ell((.7, .5, 2.9), (3.0, 3.1, 2.0)), .4, .4, 3); P(m, "Snow", sc.mesh_bm(f, (-4, -4, 0), (5, 5, 6), 260, .3, .2)); RU[m] = "Валун, катится через дорогу"
    for m, open_ in (("BearTrap", True), ("BearTrapShut", False)):
        P(m, "SteelDark", kit.box(4.6, .5, .2, .05), (0, 0, .15)); P(m, "SteelDark", kit.box(.5, 4.2, .2, .05), (0, 0, .15)); P(m, "Rust", sk.lathe([(.95, 0), (1.0, .12), (.8, .2), (0, .22)], 14, caps=False), (0, 0, .28))
        for s in (-1, 1):
            t = R(14) if open_ else R(82); pt = lambda a, r: (r * math.cos(a), s * r * math.sin(a) * math.cos(t), .35 + r * math.sin(a) * math.sin(t))
            A = [PI * i / 10 for i in range(11)]; P(m, "Rust", sweep([pt(a, 2.2) for a in A[::2]], ov(.34, .3, 8), None, 3))
            for a in A[1:10]:
                b = V(pt(a, 2.15)); up = V((0, -s * math.sin(t), math.cos(t))) if open_ else V((0, -s, .1)); P(m, "Steel", sk.lathe([(.24, 0), (.02, .85)], 5), b, quat(up))
            P(m, "SteelDark", rod([(s * 2.2, 0, .3), (s * 2.9, 0, .5), (s * 3.3, .35, .25), (s * 2.6, .5, .2)], .14, 6, 3))
        for i in range(6): P(m, "SteelDark", ring(.24, .07, 10, 5), (3.4 + i * .36, .3 + .12 * i, .14), (HP if i % 2 else 0, 0, .3))
        bar(m, "SteelDark", (5.7, 1, -.3), (5.8, 1.05, .9), .16, 6); P(m, "Snow", snow_pad(5.6, 5.2, .22, 3, 12), (0, 0, -.06)); RU[m] = "Капкан" if open_ else "Капкан захлопнулся"
    m = "IceHole"; q = random.Random(2); P(m, "Water", sk.lathe([(7.4, 0), (0, .01)], 22, caps=False), (0, 0, .1))
    for i in range(13): a = 2 * PI * i / 13; slab(m, ("IcePale", "IceBlue", "IceDeep")[i % 3], q.uniform(2.6, 3.8), q.uniform(1.5, 2.3), q.uniform(.5, .9), (7.5 * math.cos(a), 7.5 * math.sin(a), .2), i, (q.uniform(-.25, .1), q.uniform(-.2, .2), a + HP), .09)
    for x, y, r_ in ((-2.4, 1.4, 1.7), (2.6, -1.8, 1.4), (1.6, 3.4, 1.0)): P(m, "IcePale", plate([(r_ * w * math.cos(2 * PI * i / 7), r_ * w * math.sin(2 * PI * i / 7)) for i, w in enumerate((1, .8, 1.1, .9, 1, .75, 1.05))], .24, None, .05), (x, y, .18), (HP, 0, 0))
    RU[m] = "Полынья"
    m = "SpanIce"; N = 9; Y = [-20 + 40 * i / (N - 1) for i in range(N)]; q = random.Random(6)
    def sec(y, w, top, bot, j): e = [q.uniform(-.35, .35) for _ in range(6)]; return [(-w + e[0], y, top), (w + e[1], y, top), (w + .3 + e[2], y, top - .9), (w * .62 + e[3], y, bot), (-w * .62 + e[4], y, bot), (-w - .3 + e[5], y, top - .9)]
    P(m, "IceBlue", loft([sec(y, 7.9, -.12, -2.2 - 6.5 * abs(y / 20) ** 2, i) for i, y in enumerate(Y)]))
    P(m, "Snow", loft([[(-7.7 + .3 * math.sin(y), y, -.2), (-7.4 + .3 * math.sin(y), y, .02), (7.4 + .3 * math.sin(y * 1.3), y, .02), (7.7 + .3 * math.sin(y * 1.3), y, -.2)] for y in Y]))
    for i in range(12): s = -1 if i % 2 else 1; y = -13 + i * 2.4; P(m, "IcePale", sk.lathe([(.03, -q.uniform(1.6, 4)), (.45, -.4), (.6, 0)], 6), (s * q.uniform(5, 7.6), y, -1.1))
    RU[m] = "Снежный мостик через трещину"
    m = "SpanBasalt"; q = random.Random(8)
    P(m, "Basalt", loft([sec(y, 7.7, -.15, -2.6 - 6 * abs(y / 20) ** 2, i) for i, y in enumerate(Y)]))
    for i in range(8):
        for k in range(3): slab(m, "BasaltTop" if (i + k) % 2 else "Basalt", 4.9, 4.7, .5, (-5.1 + k * 5.1, -17.4 + i * 4.98, -.24), i * 3 + k, (0, 0, q.uniform(-.05, .05)), .02)
    for i in range(7): s = -1 if i % 2 else 1; P(m, "Lava", plate([(-1.6, 0), (-.4, .16), (.6, -.1), (1.7, .06), (.6, .16), (-.5, .4)], .12, None, .02), (s * 7.9, -14 + i * 4.6, -1.3), (0, 0, HP))
    RU[m] = "Базальтовый мостик через лаву"
    m = "RopeSpan"; q = random.Random(3)
    for i in range(13):
        if i == 8: bx(m, "DarkWood", 6.2, 1.2, .35, (-3.2, -10 + (i + .5) * 20 / 13, -.2), (0, .02, .06), .05); continue
        bx(m, "Wood" if i % 3 else "DarkWood", 12.8 + q.uniform(-.7, .5), 1.32, .36, (q.uniform(-.2, .2), -10 + (i + .5) * 20 / 13, -.18), (0, 0, q.uniform(-.03, .03)), .05)
    for s in (-1, 1):
        bar(m, "Rope", (s * 5.4, -10, -.5), (s * 5.4, 10, -.5), .2, 6); P(m, "Rope", rod([(s * 6.9, -10, 4.2), (s * 6.8, -4, 3.3), (s * 6.8, 4, 3.3), (s * 6.9, 10, 4.2)], .16, 6, 3))
        for y in (-6, -2, 2, 6): bar(m, "Rope", (s * 6.8, y, 3.4), (s * 6.0, y, -.3), .09, 5)
        bar(m, "DarkWood", (s * 6.8, -10, -1), (s * 6.95, -10, 5), .3, 7); P(m, "Rope", ring(.42, .12, 10, 5), (s * 6.93, -10, 4.2))
    RU[m] = "Пролёт верёвочного моста"
    m = "GeyserVent"; q = random.Random(4); n = 14; g = lambda k, z: [(3.6 * k * (1 + .12 * math.sin(3 * a + k)) * math.cos(a), 3.6 * k * (1 + .12 * math.sin(2 * a + k)) * math.sin(a), z) for a in [2 * PI * i / n for i in range(n)]]
    P(m, "Basalt", loft([g(1.15, -.4), g(1.0, .25), g(.62, 1.0), g(.45, 1.15), g(.36, .8), g(.3, .3)])); P(m, "Lava", sk.lathe([(1.5, 0), (0, .1)], 12, caps=False), (0, 0, .5))
    for i in range(5): a = 2 * PI * i / 5 + .3; P(m, "Lava", plate([(-.1, -1.2), (.12, -.4), (-.05, .5), (.1, 1.3), (-.16, .5), (.02, -.4)], .1, None, .01), (2.5 * math.cos(a), 2.5 * math.sin(a), .62), (HP - R(33), 0, a - HP))
    for i in range(6): a = 2 * PI * i / 6; slab(m, "BasaltTop", 1.4, 1.0, .8, (4 * math.cos(a), 4 * math.sin(a), .1), i, (0, 0, a), .1)
    RU[m] = "Жерло гейзера"
    m = "FirePile"
    for a, b, r_ in (((-3.6, -.8, .5), (3.4, .5, .6), .55), ((-3, .9, .55), (3.2, -.9, .9), .5), ((-1.6, -1.6, .4), (1.0, 1.7, 1.2), .42), ((-2.6, 1.5, .4), (-.4, -1.3, 1.2), .36)): bar(m, "Char", a, b, r_, 8, r_ * .8)
    for i in range(9): a = i * 2.4; P(m, "Ember", kit.ico(.4, 1), (2.6 * math.sqrt(i / 9) * math.cos(a), 1.2 * math.sqrt(i / 9) * math.sin(a), .35 + .3 * (i % 2)))
    P(m, "CharLight", snow_pad(8.4, 5, .3, 2, 14), (0, 0, -.05)); RU[m] = "Горящие головни"
    m = "CandyGate"
    for s in (-1, 1):
        stripes(m, (s * 27, 0, -4), (s * 27, 0, 34), 1.7, 14, seg=14); P(m, "Icing", snow_pad(9, 8, 2.4, 2 + s, 16), (s * 27, 0, -3.4)); P(m, "CandyYellow", sk.sphere(2.4, 16, 10), (s * 27, 0, 36.4)); P(m, "CandyGreen", ring(1.85, .45, 20, 8), (s * 27, 0, 30))
    stripes(m, (-27, 0, 35), (27, 0, 35), 1.3, 18, ("CandyGreen", "CandyWhite"), 14); cap(m, 50, 3.2, 1.0, (0, 0, 35.9), 3)
    P(m, "Gold", sk.lathe([(1.9, -1.1), (2.1, -.8), (2.1, .8), (1.9, 1.1)], 20), (0, 0, 35), (HP, 0, 0)); [P(m, "CandyPink", sk.sphere(.8, 12, 8), (x, -1.5, 35)) for x in (-18, -9, 9, 18)]; RU[m] = "Ворота с маятником"
    m = "CandyHammer"; stripes(m, (0, 0, 0), (0, 0, -24.4), .85, 13, seg=12)
    for i, c in enumerate(("CandyRed", "CandyWhite")):
        for k in range(4):
            a0 = 2 * PI * (2 * k + i) / 8; sw = []
            for j in range(9):
                r_ = .5 + 4.9 * j / 8; sw.append(r_)
            o = [(r_ * math.cos(a0 + .16 * r_), r_ * math.sin(a0 + .16 * r_)) for r_ in sw] + [(r_ * math.cos(a0 + PI / 4 + .16 * r_), r_ * math.sin(a0 + PI / 4 + .16 * r_)) for r_ in (5.4,)] + [(r_ * math.cos(a0 + PI / 4 + .16 * r_), r_ * math.sin(a0 + PI / 4 + .16 * r_)) for r_ in sw[::-1][1:]]
            P(m, c, plate(o, 2.6, None, .16), (0, 0, -29))
    P(m, "CandyPink", ring(5.45, .62, 34, 10), (0, 0, -29), (HP, 0, 0)); [P(m, "CandyYellow", sk.sphere(.95, 14, 9), (0, s * 1.3, -29)) for s in (-1, 1)]; P(m, "CandyGreen", ring(1.0, .4, 16, 8), (0, 0, -23.4)); RU[m] = "Леденец-маятник"

sawmill(); lodge(); ship(); mine(); temple(); palace(); forge(); chapel(); dig(); workshop(); hazards()
for m in MODELS:
    NOTES[m] = RU[m]
    lo = [min(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]; hi = [max(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]
    TARGET[m] = tuple(round(h - l, 2) for l, h in zip(lo, hi))
AUDIT_SKIP.update({m: {"floating"} for m in MODELS})
build("Wonders", kit.OUT)
