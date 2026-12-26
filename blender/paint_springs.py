"""Рисованные вещи местностей: горячие источники (террасы, паровой конус, радужный источник, кипящая лужа, ворота тории, купальня) и грибной лес (три гриба, споровик).
sh blender/roadside_all.sh blender/paint_springs.py Models/BiomesPainted ПАПКА_ЛОГОВ Модель ...
Места и размеры — как у прежних моделей раздела Models.Wilds (их читают TrackGen, HazardGen, WonderGen). Перёд в -Y, низ на z = 0."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_biomes import *
from paint_campkit import _h1
LAYOUT = {"SpringGate": ["SpringGate", "SpringGateTop"], "Bathhouse": ["Bathhouse", "BathRoof"]}
LIME, LIMO, LIMY, LIMB = C(248, 234, 212), C(234, 150, 78), C(250, 206, 112), C(196, 108, 72)
TURQ, TURD, ALG, FOAM = C(76, 212, 216), C(24, 118, 182), C(106, 178, 98), C(234, 252, 250)

def water(cx, cy, R0, deep=1.0, S=1.2):
    """вода источника: глубина синяя, у края светлее, сетка бликов, пена у берега"""
    def f(k):
        d = np.hypot(k.P[:, 0] - cx, k.P[:, 1] - cy) / R0 + .07 * noise(k.P, 2.4 / R0, 4); k.over(TURD, sm(.80, .15, d) * .9 * deep); k.over(C(150, 240, 226), sm(.62, .98, d) * .6)
        P = k.P + np.stack([noise(k.P, .7, s) for s in (3, 4, 5)], 1) * .4; e = vor(P * [1, 1, 0], S, 3)[0]; k.over(FOAM, sm(.13, .03, e) * sm(-.3, .3, noise(k.P, .45, 8)) * .5); k.over(FOAM, sm(.9, .97, d) * .75)
    return f
def tuff(z0, z1, seed=1, wet=True):
    """натёчный известняк: цветные пояса, потёки, светлый край"""
    def f(k):
        z = k.P[:, 2]; t = (z - z0) / (z1 - z0) + .10 * noise(k.P, (.9, .9, .3), seed); b = (t * 3.2 + .25 * noise(k.P, .5, seed + 2)) % 1; a = np.arctan2(k.L[:, 1], k.L[:, 0])
        k.over(LIMO, sm(.75, .2, t)); k.over(LIMB, sm(.25, -.1, t) * .75); k.over(LIMY, sm(.3, .5, t) * sm(.86, .6, t) * .8); k.over(lite(k.col), sm(.4, .0, np.abs(b - .5)) * .35); k.shadow(sm(.06, .0, np.minimum(b, 1 - b)) * .45)
        s = noise(np.stack([k.P[:, 0] * 2.0, k.P[:, 1] * 2.0, z * .22], 1), 1.0, seed + 5); k.over(LIME, sm(.12, .42, s) * .75 * sm(-.2, .5, t)); k.over(LIMB, sm(-.2, -.6, s) * .45); k.over(LIME, sm(.74, .92, t + .1 * s)); k.over(WHITE, sm(.5, .9, k.N[:, 2]) * sm(.7, .95, t) * .5)
    return f
def drips(c, r, z, n, seed, lo, hi, w=.34):
    q = random.Random(seed)
    for i in range(n):
        a = 2 * PI * (i + q.uniform(-.25, .25)) / n; L = q.uniform(lo, hi); ww = w * q.uniform(.75, 1.25)
        add(LIME, lathe([(0, -L), (ww * .4, -L * .6), (ww, -.1), (ww * .8, .3), (0, .34)], 5), (c[0] + r * math.cos(a), c[1] + r * math.sin(a), z), kind="cream0", fn=lambda k: (k.over(LIMO, sm(-.3, -1.6, k.L[:, 2]) * .7), k.over(LIMY, sm(0, -.7, k.L[:, 2]) * .4)), dens=.7)
def basin(c, r, h, seed, n=18, deep=1.0, drip=True):
    """чаша с водой: узкое тело, широкий наплывной край, капельники"""
    q = random.Random(seed); f1, f2 = q.uniform(0, 6), q.uniform(0, 6); W = lambda a, i: 1 + (.055 * math.sin(a * 2 * PI * 3 + f1) + .04 * math.sin(a * 2 * PI * 5 + f2)); x, y, z = c
    add(LIME, lathe([(r * .80, -.6), (r * .74, h * .22), (r * .80, h * .5), (r * .98, h * .74), (r * 1.06, h * .88), (r * 1.03, h * .99), (r * .94, h * 1.02), (r * .885, h * .84)], n, W), c, kind="cream", fn=tuff(z, z + h, seed), dens=1.0)
    add(TURQ, lathe([(r * .91, 0), (r * .5, .03), (0, .04)], n, W), (x, y, z + h * .90), kind="candy0", fn=water(x, y, r * .9, deep))
    if drip: drips(c, r * .94, z + h * .80, max(8, int(r * 3.4)), seed, h * .18, h * .5, .12 * r ** .5 + .12)
def fall(a, b, w):
    """струя через край чаши"""
    a, b = V(a), V(b); m = V((b.x * .7 + a.x * .3, b.y * .7 + a.y * .3, a.z - .25)); add(TURQ, tube([a, m, b], lambda t: w * (1 - .25 * t), 7, 4), kind="candy", fn=lambda k: (k.over(FOAM, sm(.1, .5, np.sin(k.W[:, 1] * 2 * PI * 5 + k.W[:, 0] * .4)) * .8), k.over(FOAM, sm(.9, .1, k.P[:, 2] - b.z))), dens=.8)
    for i in range(3): add(FOAM, ball(w * (.55 + .15 * i), 7, 4), (b.x + w * (i - 1) * .8, b.y - .1 * i, b.z), kind="cream", dens=.6)
def limebed(rx, ry, h, seed, at=(0, 0), n=24, snow_=.80):
    """известковая корка вокруг источника, к краям уходит под снег"""
    f1 = seed * 1.7; add(LIME, lathe([(1.04, -.7), (1.0, .0), (.90, h * .55), (.70, h * .85), (.4, h), (0, h)], n, lambda a, i: 1 + .06 * math.sin(a * 2 * PI * 3 + f1) + .035 * math.sin(a * 2 * PI * 7 + f1 * 2)), (*at, 0), (0, 0, 0), (rx, ry, 1), kind="cream", dens=.75,
        fn=lambda k: (k.over(LIMY, sm(-.1, .4, fbm(k.P, .3, seed)) * .75), k.over(LIMO, sm(.15, .5, fbm(k.P, .24, seed + 3)) * .7), k.over(LIMB, sm(.06, .0, np.abs(noise(k.P, .3, seed + 6))) * .35), (lambda r: (k.over(SNOWB, sm(snow_, snow_ + .08, r)), k.over(SNOWC, sm(snow_ + .08, snow_ + .18, r))))(np.hypot((k.P[:, 0] - at[0]) / rx, (k.P[:, 1] - at[1]) / ry) + .12 * fbm(k.P, .5, 8))))
def bubbles(P_, seed=1):
    for i, (x, y, z, r) in enumerate(P_): add(FOAM, ball(r, 8, 4, 0), (x, y, z), kind="candy", fn=lambda k: (k.over(TURQ, sm(.75, .1, k.NL[:, 2]) * .65), k.over(WHITE, sm(.9, .97, k.N @ np.array([-.45, -.45, .77])))), dens=.8)

# ================================================================ горячие источники
def TerraceA():
    item("TerraceA", 1024, note="Известковые террасы"); limebed(11.2, 9.2, .9, 2); basin((0, 0, 0), 6.4, 2.7, 1, 22); basin((1.8, 1.6, 2.2), 4.4, 2.7, 3, 18); basin((2.8, 2.6, 4.6), 2.8, 2.5, 5, 14); basin((-5.8, -2.4, -.2), 3.1, 1.9, 7, 14, drip=False)
    fall((.9, .7, 6.75), (.0, -.1, 4.75), .42); fall((-1.6, -.9, 4.6), (-2.9, -1.9, 2.5), .46); fall((-4.6, -3.0, 2.45), (-5.4, -3.4, 1.6), .36); bubbles([(1.2, -3.4, 2.45, .36), (.2, -4.2, 2.45, .24), (3.6, -2.4, 2.45, .3), (3.4, 1.2, 6.85, .26)]); foot([(9.0, -5.0, 3.4, 1.0), (-8.8, 4.6, 3.6, 1.1), (4.2, 7.4, 3.8, 1.1)], 3)
def TerraceB():
    item("TerraceB", 1024, note="Каменный гриб с водой"); limebed(7.9, 7.8, .8, 5, (0, .4))
    add(LIME, lathe([(5.1, -.5), (4.2, .6), (3.4, 2.2), (3.1, 3.8), (3.5, 5.2), (4.4, 6.0), (0, 6.1)], 16, lambda a, i: 1 + .07 * math.sin(a * 2 * PI * 3 + 1) + .05 * math.sin(a * 2 * PI * 5)), kind="cream", fn=tuff(-1, 8, 2)); basin((0, 0, 5.2), 5.4, 2.4, 4, 20); drips((0, 0), 4.5, 6.2, 11, 6, 1.6, 3.4, .42); basin((4.8, -2.6, -.2), 3.3, 2.0, 6, 14, drip=False)
    fall((3.9, -2.9, 7.5), (4.9, -3.4, 1.7), .5); bubbles([(5.8, -1.8, 1.65, .28), (1.0, 1.6, 7.4, .34), (-1.6, -.8, 7.4, .24)]); foot([(-5.8, -4.8, 3.2, 1.0), (-5.6, 5.0, 3.4, 1.1)], 4)
def SteamCone():
    item("SteamCone", 1024, note="Паровой конус"); limebed(5.7, 5.7, .6, 3, snow_=.88)
    add(LIME, lathe([(4.9, -.5), (4.5, .5), (3.75, .95), (3.8, 1.35), (2.9, 2.1), (2.95, 2.55), (2.2, 3.4), (2.2, 3.85), (1.65, 4.8), (1.75, 5.5), (1.62, 6.35), (1.3, 6.55), (1.02, 6.2), (.9, 5.7)], 18, lambda a, i: 1 + .06 * math.sin(a * 2 * PI * 3 + i * .5) + .045 * math.sin(a * 2 * PI * 7 + i)), kind="cream", fn=tuff(-1.5, 7.2, 4), dens=1.1); add(TURQ, lathe([(1.05, 0), (0, .06)], 12), (0, 0, 5.85), kind="candy0", fn=water(0, 0, 1.1)); bubbles([(.3, .2, 5.9, .3), (-.4, -.2, 5.9, .22)])
    drips((0, 0), 1.6, 6.2, 9, 4, .5, 1.5, .24)
    for i in range(5): a = 2 * PI * i / 5 + .3; stone((.95, .75, .65), (4.95 * math.cos(a), 4.95 * math.sin(a), .25), (.1, .2, a), i + 3, 12, (LIMY, C(226, 178, 120))[i % 2], h=.2, S=1.2, z=.2)
def BoilPool():
    item("BoilPool", 1024, note="Кипящая лужа"); W = lambda a, i: 1 + .05 * math.sin(a * 2 * PI * 3 + 1) + .035 * math.sin(a * 2 * PI * 5 + 2)
    add(LIMO, lathe([(9.25, -.3), (8.7, .30), (8.1, .46), (7.5, .46), (7.0, .12), (6.6, .1)], 30, W), kind="cream", fn=lambda k: (lambda r: (k.over(LIMY, sm(8.6, 7.8, r)), k.over(LIME, line(r - 7.55, .4) * .9), k.over(LIMB, sm(8.5, 9.1, r) * .8), k.over(LIMB, sm(.07, .0, vor(k.P * [1, 1, 0], 1.5, 4)[0]) * .65)))(np.hypot(k.P[:, 0], k.P[:, 1]) + .5 * noise(k.P, .5, 3)))
    add(TURQ, lathe([(7.25, 0), (4, .06), (0, .08)], 30, W), (0, 0, .18), kind="candy0", fn=water(0, 0, 7.1, S=1.7)); q = random.Random(5); bubbles([((1 + .42 * i) * math.cos(i * 2.4), (1 + .42 * i) * math.sin(i * 2.4), .2, q.uniform(.3, .8)) for i in range(14)])
    for i in range(7): a = i * .9 + .3; r = 8.5; stone((.55, .45, .4), (r * math.cos(a), r * math.sin(a), .35), (0, .2, a), i, 10, (LIME, C(214, 160, 116))[i % 2], h=.1, S=1.2, z=0)
def SpringPool():
    item("SpringPool", 2048, note="Радужный источник"); W = lambda a, i: 1 + .05 * math.sin(a * 2 * PI * 3 + .6) + .03 * math.sin(a * 2 * PI * 5 + 2)
    def f(k):
        r = np.hypot(k.P[:, 0], k.P[:, 1]) / (1 + .05 * np.sin(np.arctan2(k.P[:, 1], k.P[:, 0]) * 3 + .6)) + .7 * fbm(k.P, .28, 4) + .35 * noise(k.P, .9, 6); a = np.arctan2(k.P[:, 1], k.P[:, 0])
        for r0, c in ((14.4, LIMO), (12.7, LIMY), (11.2, ALG), (9.9, TURQ), (6.6, C(36, 150, 206)), (4.2, TURD)): k.over(c, sm(r0 + .35, r0 - .35, r))
        for r0 in (14.4, 12.7, 11.2, 9.9): k.over(lite(k.col), line(r - r0 + .1, .16) * .7)
        s = noise(np.stack([np.cos(a) * 9, np.sin(a) * 9, r * .25], 1), 1.0, 7); k.over(LIMB, sm(.25, .6, s) * sm(9.9, 11.5, r) * sm(16, 14, r) * .55); k.over(LIMY, sm(-.3, -.6, s) * sm(9.9, 11, r) * .5)
        P = k.P + np.stack([noise(k.P, .7, q) for q in (3, 4, 5)], 1) * .4; k.over(FOAM, sm(.14, .03, vor(P * [1, 1, 0], 1.9, 3)[0]) * sm(9.6, 8.8, r) * sm(-.3, .3, noise(k.P, .4, 8)) * .5); k.over(FOAM, line(r - 9.75, .12) * .8); k.over(SNOWB, sm(15.2, 15.7, r)); k.over(SNOWC, sm(15.6, 16.2, r))
    add(LIME, lathe([(15.9, -.4), (15.2, .22), (14.0, .5), (12.2, .52), (10.4, .44), (9.7, .36), (6, .36), (0, .36)], 40, W), kind="matte0", fn=f, dens=1.3)
    basin((-9.5, 12.0, 0), 3.4, 3.2, 3, 16); basin((-5, 14.0, 0), 2.7, 2.0, 5, 14); fall((-8.2, 9.0, 2.9), (-7.6, 8.4, .4), .5); fall((-4.2, 11.6, 1.9), (-3.9, 11.0, .4), .36); q = random.Random(4)
    for i in range(12): a = i * 2.4; r_ = 1.5 + .62 * i; bubbles([(r_ * math.cos(a), r_ * math.sin(a), .34, .28 + .06 * (i % 5))])
    for i in range(11):
        a = 2 * PI * i / 11 + .35
        if 1.7 < a < 2.5 or i in (8,): continue
        s = q.uniform(.9, 1.5); stone((1.5 * s, 1.15 * s, .95 * s), (15.2 * math.cos(a), 15.2 * math.sin(a), .35), (.1, .15, a), i + 20, 14, (ROCK, C(206, 176, 150), ROCK2)[i % 3], h=.3, S=1.5, z=.3)
    # каменный фонарь и ковш на пеньке
    with fr((11.6, 9.4, .1), (0, 0, .5)):
        SF = seq(stoneslab(2.0, .8)); bx(STONE, (2.0, 2.0, .6), (0, 0, .3), r=.1, fn=SF, kind="matte"); add(STONE, lathe([(.55, 0), (.4, .3), (.42, 1.3), (.8, 1.7)], 8), (0, 0, .6), kind="matte", fn=SF); bx(STONE, (1.7, 1.7, .35), (0, 0, 2.4), r=.08, fn=SF, kind="matte"); G(rbox(.9, .9, .95, .05), (0, 0, 3.0)); [bx(STONE, (.24, .24, 1.0), (x * .52, y * .52, 3.0), r=.03, fn=SF, kind="matte", dens=.6) for x in (-1, 1) for y in (-1, 1)]
        add(STONE, loft([[(a * w, b * w, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((1.35, 3.5), (1.3, 3.75), (.6, 4.25), (.25, 4.4))], .05), kind="matte", fn=SF); add(STONE, ball(.3, 8, 5), (0, 0, 4.6), kind="matte", fn=SF, dens=.6); puff((0, 0, 4.2), .7, .3, 9)
    foot([(13.6, -9.4, 3.2, .9), (-14.6, -7.0, 3.6, 1.0), (-13.8, 9.8, 3.4, 1.1), (9.4, 13.4, 3.8, 1.1), (1.8, 15.6, 3.4, .9)], 5)

TORII, TDARK, GOLDC = C(222, 76, 56), C(66, 58, 82), C(250, 196, 84)
def lacquer(k): b = fbm(k.P, .4, 3); k.over(lite(k.col), sm(.1, .6, b) * .3); k.shadow(sm(-.1, -.6, b) * .35); s = noise(k.P, (2.2, 2.2, .25), 6); k.shadow(sm(.3, .7, s) * .35); k.over(WOOD, sm(.46, .56, fbm(k.P, .7, 9)) * .55); k.over(SNOWB, sm(.72, .82, k.N[:, 2] + .3 * fbm(k.P, .6, 4))); k.over(SNOWC, sm(.84, .98, k.N[:, 2] + .3 * fbm(k.P, .6, 4)))
def SpringGate():
    item("SpringGate", 2048, note="Ворота тории: столбы")
    for s in (-1, 1):
        x = s * 41; T = lambda z: x - s * .058 * z
        add(TORII, tube([(T(0), 0, .6), (T(20), 0, 20), (T(39.6), 0, 39.6)], lambda t: 2.0 - .35 * t, 16, 4), kind="candy", fn=lacquer); add(TDARK, lathe([(2.6, 0), (2.75, .3), (2.7, 1.6), (2.45, 3.6), (2.5, 4.0), (2.05, 4.3)], 16), (T(2), 0, .5), kind="matte", fn=lambda k: (iron_fn(k), k.over(GOLDC, line(k.L[:, 2] - 3.8, .22)), k.over(GOLDC, line(k.L[:, 2] - 1.0, .12))))
        for z in (13.5, 27): add(GOLDC, lathe([(1.95, -.35), (2.1, -.3), (2.1, .3), (1.95, .35)], 16), (T(z), 0, z), kind="candy", dens=.7)
        bx(STONE, (7.6, 7.6, 1.6), (x, 0, .1), r=.2, fn=stoneslab(2.6, .7), kind="matte"); bx(STONE * .88, (5.8, 5.8, .7), (x, 0, 1.0), r=.15, fn=stoneslab(2.2, .75), kind="matte")
        for y in (-1, 1):
            add(TORII, tube([(x, y * 5.6, .4), (T(11), y * 5.0, 11)], lambda t: 1.0 - .12 * t, 11, 1), kind="candy", fn=lacquer); add(TDARK, lathe([(1.35, 0), (1.42, .2), (1.35, 1.7), (1.05, 1.95)], 12), (x, y * 5.55, .2), kind="matte", fn=lambda k: (iron_fn(k), k.over(GOLDC, line(k.L[:, 2] - 1.6, .13)))); bx(TDARK, (2.7, 2.7, .6), (T(11), y * 5.0, 11.2), r=.1, fn=seq(iron_fn, snowtop(.6)), kind="matte"); puff((T(11), y * 5.0, 11.45), 1.25, .55, 10)
            bx(STONE, (3.4, 3.4, .9), (x, y * 5.6, -.1), r=.15, fn=stoneslab(1.8, .7), kind="matte")
        for z in (5, 8.6): bx(TORII, (.95, 13, 1.15), (T(z), 0, z), r=.12, fn=lacquer, kind="candy"); [bx(GOLDC, (1.1, .5, 1.3), (T(z), y * 6.4, z), r=.06, fn=lambda k: None, kind="candy", dens=.6) for y in (-1, 1)]
        # каменный фонарь у столба
        with fr((s * 47.5, -5.6, 0), (0, 0, .2 * s), 1.5):
            SF = stoneslab(1.6, .8); bx(STONE, (2.0, 2.0, .6), (0, 0, .2), r=.1, fn=SF, kind="matte"); add(STONE, lathe([(.55, 0), (.4, .3), (.42, 1.3), (.8, 1.7)], 8), (0, 0, .5), kind="matte", fn=SF); bx(STONE, (1.7, 1.7, .35), (0, 0, 2.3), r=.08, fn=SF, kind="matte"); G(rbox(.9, .9, .95, .05), (0, 0, 2.9)); [bx(STONE, (.24, .24, 1.0), (a * .52, b * .52, 2.9), r=.03, fn=SF, kind="matte", dens=.6) for a in (-1, 1) for b in (-1, 1)]
            add(STONE, loft([[(a * w, b * w, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, z in ((1.35, 3.4), (1.3, 3.65), (.6, 4.15), (.25, 4.3))], .05), kind="matte", fn=SF); puff((0, 0, 4.1), .75, .34, 9)
        foot([(s * 44.6, -9.0, 4.6, 1.5), (s * 47.0, 6.8, 5.0, 1.7), (s * 38.6, 5.6, 3.4, 1.1), (s * 51.2, -1.4, 3.6, 1.3)], 5 + s); solid(s * 40, 0, 20, 4.2, 4.2, 40, (0, -s * .058, 0)); solid(s * 40.8, 0, 5.8, 2.2, 13.4, 12); solid(s * 47.5, -5.6, 3, 2.6, 2.6, 6.4)
def SpringGateTop():
    item("SpringGateTop", 2048, note="Ворота тории: верх"); bx(TORII, (88, 2.2, 2.4), (0, 0, 31.4), r=.25, fn=lacquer, kind="candy"); [bx(TDARK, (.8, 2.6, 2.8), (s * 44, 0, 31.4), r=.1, fn=iron_fn, kind="matte") for s in (-1, 1)]; [bx(GOLDC, (1.6, 2.5, 2.7), (s * 34.0, 0, 31.4), r=.1, fn=lambda k: k.shadow(line(np.abs(k.L[:, 0]) - .5, .1) * .5), kind="candy") for s in (-1, 1)]
    U = (-1, -.85, -.65, -.4, -.2, 0, .2, .4, .65, .85, 1)
    add(TORII, loft([[(x, -1.6, z), (x, 1.6, z), (x, 1.6, z + 2.1), (x, -1.6, z + 2.1)] for x, z in [(u * 47, 38.2 + 3.0 * abs(u) ** 2.6) for u in U]], .15), kind="candy", fn=lacquer); add(TDARK, loft([[(x, -2.1, z), (x, 2.1, z), (x, 2.5, z + 1.9), (x, -2.5, z + 1.9)] for x, z in [(u * 50, 40.2 + 3.4 * abs(u) ** 2.6) for u in U]], .15), kind="matte", fn=lambda k: (iron_fn(k), k.over(GOLDC, line(np.abs(k.P[:, 0]) - 49.0, .7) * (np.abs(k.N[:, 2]) < .7)), k.over(GOLDC, (np.abs(k.NL[:, 0]) > .8) * 1.0)))
    q = random.Random(3); secs = []
    for i in range(27): u = -1 + 2 * i / 26; e = .3 if i in (0, 26) else q.uniform(.8, 1.2); w = 2.6 * (.75 if i in (0, 26) else q.uniform(.98, 1.08)); z = 42.0 + 3.4 * abs(u) ** 2.6; secs.append([(u * 49.4, -w, z), (u * 49.4, -w * 1.02, z + .5 * e), (u * 49.4, -w * .55, z + 1.2 * e), (u * 49.4, w * .55, z + 1.2 * e), (u * 49.4, w * 1.02, z + .5 * e), (u * 49.4, w, z)])
    add(SNOWC, loft(secs), kind="cream0", fn=snow, dens=.7); quilt(-42, -4, -1.0, 1.0, 32.55, .6, 4, None, 2.6); quilt(4, 42, -1.0, 1.0, 32.55, .6, 6, None, 2.6)
    # табличка: золотая рама, волна источника
    bx(TORII, (5, 1.6, 6.6), (0, 0, 35.4), r=.2, fn=lacquer, kind="candy")
    def wave(k):
        f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(C(40, 86, 140), (np.abs(x) < 1.75) * (np.abs(z) < 2.35) * f); k.over(LIMY, sm(1.0, .92, np.hypot(x, z - .9)) * f); w_ = z + .9 - .28 * np.sin(x * 3.4); k.over(TURQ, sm(.05, -.05, w_) * (np.abs(x) < 1.75) * (z > -2.35) * f)
        for i in range(3): k.over(FOAM, line(w_ + i * .55, .13) * (np.abs(x) < 1.75) * (z > -2.35) * f)
    bx(GOLDC, (4.2, .5, 5.4), (0, -1.0, 35.4), r=.12, fn=wave, kind="candy", dens=1.6)
    pts = [(x, -1.7, 29.4 - 3.2 * (1 - (x / 34) ** 2)) for x in range(-34, 35, 4)]
    add(C(228, 200, 146), tube(pts, lambda t: .45 + .5 * math.sin(PI * t), 9, 2), kind="felt", fn=lambda k: (k.shadow(line((k.W[:, 0] * .55 + k.W[:, 1] * 2) % 1 - .5, .16) * .7), k.over(lite(k.col), line((k.W[:, 0] * .55 + k.W[:, 1] * 2) % 1 - .15, .16) * .4), k.over(SNOWB, sm(.75, .9, k.N[:, 2]) * .8)))
    for i, x in enumerate((-28, -20, -12, -4, 4, 12, 20, 28)):
        z = 29.2 - 3.2 * (1 - (x / 34) ** 2)
        if i % 2: bx(CREAM, (.1, .1, .1), (x, -1.7, z)); add(WHITE, prism([(-.8, .2), (.8, .2), (.35, -1.3), (1.15, -1.3), (.25, -2.7), (.9, -2.7), (-.5, -4.6), (-.25, -3.1), (-.95, -3.1), (-.3, -1.7), (-1.1, -1.7)], .16, 0), (x, -1.9, z - .5), kind="matte", fn=lambda k: k.over(C(206, 214, 236), sm(.0, .1, np.sin(k.L[:, 2] * 4.4)) * .5), dens=.8)
        else: add(C(228, 200, 146), lathe([(0, .3), (.4, .1), (.55, -.5), (.4, -.8), (.75, -2.6), (0, -2.5)], 9), (x, -1.7, z - .5), kind="felt", fn=lambda k: (k.shadow(line((k.W[:, 1] * 12) % 1 - .5, .2) * .5), k.over(TORII, line(k.L[:, 2] + .75, .2))), dens=.8)
    for s in (-1, 1): add(GOLDC, lathe([(0, 1.9), (.3, 1.85), (.65, 1.6), (1.05, .9), (1.2, .1), (1.05, -.05), (0, .3)], 14), (s * 8, -1.7, 23.4), kind="candy", fn=lambda k: k.shadow(line(k.L[:, 2] - .55, .12) * .6)); rope((s * 8, -1.7, 25.2), (s * 8, -1.7, 26.2), .16); add(TORII, tube([(s * 8, -1.7, 23.5), (s * 8.1, -1.7, 22.4), (s * 8, -1.7, 21.4)], lambda t: .12 + .25 * t, 7, 2), kind="felt", dens=.6)
    solid(0, 0, 31.4, 88, 2.4, 2.6); solid(0, 0, 40.6, 98, 4, 5)

BTILE = C(74, 92, 158)
def shoji(k_, w, h):
    """ширма: бумага светится изнутри, тонкая решётка"""
    def f(k): x, z = k.L[:, 0], k.L[:, 2]; u, v = (x / w + .5) * k_, (z / h + .5) * 4; k.over(C(255, 232, 190), sm(.9, .1, np.hypot(x / w, z / h) * 1.2) * .8); e = np.minimum(np.abs(u - np.round(u)) * w / k_, np.abs(v - np.round(v)) * h / 4); k.shadow(sm(.34, .1, e) * .3); k.over(WOODD, sm(.12, .09, e)); d = noise(k.P, 1.6, 4); k.over(WHITE, sm(.3, .6, d) * .25)
    return f
def Bathhouse():
    item("Bathhouse", 2048, note="Купальня: горячие источники"); q = random.Random(4)
    bx(STONE, (31.4, 21.6, .9), (0, 0, .25), r=.15, fn=seq(stone_fn(2.0, .9), snowtop(.6)), kind="matte", dens=.6)
    def flo(k): boards(1.5, 0, 1)(k); top = k.N[:, 2] > .5; d = np.hypot(k.P[:, 0] + 8.4, k.P[:, 1] - 3.4); k.over(C(120, 84, 92), sm(7.2, 5.0, d + .8 * noise(k.P, .8, 3)) * top * .45); k.over(TURQ, sm(.35, .5, fbm(k.P, .5, 8)) * sm(7.4, 5.2, d) * top * .35); k.over(SNOWB, sm(-7.4, -9.6, k.P[:, 1] + 1.2 * fbm(k.P, .4, 6)) * top * .9)
    bx(WOODL, (30, 20.4, .6), (0, 0, 1.0), r=.06, fn=flo, dens=1.1)
    for x in (-14, -5, 5, 14):
        for y in (-9.4, 9.4): log((x, y, .4), (x, y, 11), .66, TORII, 12, lacquer, kind="candy"); add(TDARK, lathe([(1.05, 0), (1.1, .15), (1.02, 1.3), (.75, 1.5)], 12), (x, y, .9), kind="matte", fn=lambda k: (iron_fn(k), k.over(GOLDC, line(k.L[:, 2] - 1.1, .12))), dens=.8); solid(x, y, 5.6, 1.5, 1.5, 10)
    for y in (-9.4, 9.4): bx(TORII, (30, .9, 1.0), (0, y, 10.2), r=.1, fn=lacquer, kind="candy")
    for x in (-14, 14): bx(TORII, (.9, 19, 1.0), (x, 0, 10.2), r=.1, fn=lacquer, kind="candy")
    PAP = C(250, 238, 214)
    for x0, x1 in ((-13.4, -5.6), (5.6, 13.4)): w = x1 - x0; bx(PAP, (w, .3, 8.2), ((x0 + x1) / 2, 9.4, 5.5), r=.02, fn=shoji(4, w, 8.2), kind="matte", dens=1.1); [bx(WOODD, (w, .5, .5), ((x0 + x1) / 2, 9.4, z), r=.05) for z in (1.5, 9.5)]
    for s in (-1, 1): bx(PAP, (11, .3, 8.2), (s * 14, 3.4, 5.5), (0, 0, PI2), .02, shoji(5, 11, 8.2), "matte", 1.1); [bx(WOODD, (11.2, .5, .5), (s * 14, 3.4, z), (0, 0, PI2), .05) for z in (1.5, 9.5)]; bx(WOODD, (.7, .7, 8.6), (s * 14, -2.2, 5.4), r=.06)
    # роспись на задней стене: гора, солнце, волны
    def mural(k):
        f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(C(126, 200, 232), f * 1.0); k.over(C(255, 224, 176), sm(1.2, -1.6, z) * f * .8); k.over(TORII, sm(.92, .86, np.hypot(x - 2.3, z - 1.7)) * f); m = 2.4 - .95 * np.abs(x + .7) ** .95 + .16 * noise(k.P, 1.1, 5); k.over(C(70, 104, 170), sm(-.04, .04, m - z) * f); k.over(WHITE, sm(-.04, .04, m - z) * sm(1.0, 1.1, z + .35 * np.abs(((x * 1.5) % 1) - .5) * 2) * f)
        for i in range(3): w_ = z + 1.5 + i * .75 - .22 * np.abs(np.sin(x * 1.7 + i * 1.2)); k.over((C(64, 176, 200), C(40, 140, 186), C(28, 104, 160))[i], sm(.04, -.04, w_) * f); k.over(FOAM, line(w_ + .07, .12) * f)
    bx(CREAM, (8.2, .3, 6.2), (0, 9.3, 6.2), r=.02, fn=mural, kind="matte", dens=1.6); [bx(WOODD, (8.8, .55, .5), (0, 9.3, z), r=.06) for z in (3.0, 9.4)]; [bx(WOODD, (.5, .45, 6.0), (s * 4.2, 9.3, 6.2), r=.06) for s in (-1, 1)]; bx(WOOD, (8.8, .4, 1.8), (0, 9.4, 2.1), r=.04, fn=boards(1.1, 2, 0, joint=0)); solid(0, 9.4, 5.7, 28, .8, 9); [solid(s * 14, 3.4, 5.7, .8, 11.4, 9) for s in (-1, 1)]
    # купель со льдом
    def tub(k): a = k.W[:, 1] * 18; i = np.floor(a); t = a - i; r = np.hypot(k.L[:, 0], k.L[:, 1]); s_ = np.abs(k.NL[:, 2]) < .6; k.over(pick([WOODL, C(214, 158, 104), C(236, 188, 132)], np.clip(_h1(i * 3.3), 0, .999))); k.shadow(sm(.12, .03, np.minimum(t, 1 - t)) * .8); k.shadow(sm(.9, .0, k.L[:, 2]) * .35 * s_); k.over(ICED, sm(4.35, 4.2, r) * sm(2.6, 2.0, k.L[:, 2]) * .5)
    add(WOODL, lathe([(4.55, 0), (4.75, .1), (4.85, 2.9), (4.7, 3.05), (4.35, 3.05), (4.25, 2.9), (4.2, 1.6)], 24), (-8.4, 3.4, 1.3), kind="wood", fn=tub, dens=1.2); [add(BRASS, torus(4.9, .15, 26, 5), (-8.4, 3.4, z), (PI2, 0, 0), kind="candy", dens=.7) for z in (2.0, 3.7)]
    add(TURQ, lathe([(4.3, 0), (2, .04), (0, .05)], 20), (-8.4, 3.4, 3.5), kind="candy0", fn=lambda k: (water(-8.4, 3.4, 4.3)(k), k.over(ICE1, .35)))
    for i, (x, y, s) in enumerate(((-10, 4.8, 1.0), (-7.1, 5.3, .85), (-8.8, 2.0, 1.15), (-6.2, 2.7, .75), (-10.8, 2.6, .7))): ice((s * 1.1, s, s * .8), (x, y, 3.6), (.3 * i, .3, i), i + 4, 12, .16, 1.3)
    solid(-8.4, 3.4, 2.35, 9, 9, 2.1, (0, 0, .39)); log((-3.2, 5.4, 1.4), (-4.2, 4.6, 5.0), .1, WOODL, 6, lambda k: None); bx(WOODL, (1.8, 2.2, 1.0), (-2.9, 4.0, 1.8), (0, 0, .2), .06); bx(WOODL, (1.7, 1.2, .5), (-3.4, 2.4, 1.5), (0, 0, .2), .06)
    # лавки, полотенца, кадки, полка с кувшинами
    bx(WOODL, (2.5, 9.2, .4), (11.6, 3.6, 2.9), r=.08); [bx(WOODD, (2.1, .5, 1.6), (11.6, y, 1.95), r=.06) for y in (0, 3.6, 7.2)]; solid(11.6, 3.6, 2.2, 2.4, 9, 1.8)
    for i, (y, n) in enumerate(((.6, 3), (3.4, 2), (6.4, 3))):
        for j in range(n): bx((C(74, 140, 206), CREAM, TORII, TURQ)[(i + j) % 4], (1.8 - .1 * j, 1.35, .42), (11.6, y, 3.32 + j * .4), (0, 0, .06 * (-1) ** j), .16, cloth(CREAM if (i + j) % 4 != 1 else TORII, .5, 0), "felt")
    BK = lambda k: (tub_(k), None); tub_ = lambda k: (k.shadow(sm(.14, .03, np.minimum((k.W[:, 1] * 10) % 1, 1 - (k.W[:, 1] * 10) % 1)) * .7), k.over(BRASS, line(k.L[:, 2] - .4, .13)), k.over(BRASS, line(k.L[:, 2] - 1.15, .13)))
    for x, y in ((8.8, 8.2), (6.4, 8.3), (9.2, -1.8)): add(WOODL, lathe([(.7, 0), (.95, 1.5), (.82, 1.52), (.68, .5), (0, .5)], 12), (x, y, 1.3), kind="wood", fn=BK); add(TURQ, lathe([(.8, 0), (0, .02)], 10), (x, y, 2.45), kind="candy0", dens=.6)
    # занавески, фонари
    def nor(i):
        def f(k): x, z = k.L[:, 0], k.L[:, 2]; k.shadow(sm(.2, .7, np.sin(x * 5)) * .25); k.over(CREAM, sm(.05, -.05, z + 1.15) * 0); u = x + .0; [k.over(CREAM, line(u - o - .18 * np.sin(z * 4.5), .16) * (np.abs(z + .05) < .55)) for o in (-.42, 0, .42)]; k.over(CREAM, line(np.hypot(x / 1.0, (z + .75) / .42) - .8, .2) * (z < -.62)); k.over(CREAM, line(z - 1.28, .14))
        return f
    for i in range(4): x = -3.3 + i * 2.2; add(C(46, 88, 160), loft([[(-1.02, .08 * math.sin(3 * a), a), (1.02, .08 * math.sin(3 * a + 1), a), (1.02, .08 * math.sin(3 * a + 1) + .14, a), (-1.02, .08 * math.sin(3 * a) + .14, a)] for a in (1.45, .7, 0, -.7, -1.45)]), (x, -9.5, 8.3), (.05 * (i % 2), 0, 0), kind="felt", fn=nor(i), dens=1.4)
    rod((-4.6, -9.45, 9.75), (4.6, -9.45, 9.75), .1, WOODD, 6, lambda k: None)
    for s in (-1, 1):
        for x in (6.8, 13): c = (s * x, -10.6, 7.9); G(lathe([(.45, -.95), (.85, -.6), (1.0, 0), (.85, .6), (.45, .95)], 10), c); [add(TDARK, lathe([(0, -.1), (.55, -.1), (.55, .12), (0, .14)], 10), (c[0], c[1], c[2] + e), kind="matte", dens=.6) for e in (-1.0, 1.0)]; [add(TORII, torus(rr, .05, 12, 4), (c[0], c[1], c[2] + e), (PI2, 0, 0), kind="matte", dens=.5) for e, rr in ((-.45, .93), (0, 1.01), (.45, .93))]; rope((c[0], c[1], c[2] + 1.1), (c[0], c[1], 10.4), .06); add(TORII, tube([(c[0], c[1], c[2] - 1.1), (c[0], c[1], c[2] - 1.9)], .12, 6, 1), kind="felt", dens=.5)
    for i, (w, y, z) in enumerate(((9, -11.6, .45), (8, -13.8, .1))): bx(STONE, (w, 2.5, .9), (0, y, z), r=.12, fn=stoneslab(2.2, .7), kind="matte"); solid(0, y, z, w, 2.4, .9)
    solid(0, 0, .65, 30, 20.6, 1.3)
    # бамбук, камни, пар-озерцо, сугробы
    for s, x, y in ((1, 17.0, -8.4), (-1, -17.2, -6.4), (1, 17.6, 6.4)):
        for j in range(3): xx, yy, h = x + .9 * math.cos(j * 2.2), y + .9 * math.sin(j * 2.2), 7.5 - j * 1.4; log((xx, yy, -.3), (xx + .4 * s, yy, h), .24, C(120, 176, 92), 7, lambda k: k.shadow(line((k.W[:, 0] * .7) % 1 - .5, .08) * .8), dens=.6, kind="candy"); [add(C(94, 160, 86), prism([(0, 0), (.8, .3), (2.2, 0), (.8, -.3)], .06, 0), (xx + .35 * s, yy, h - .5 - .8 * m), (.4, .5 + .2 * m, m * 2.1 + j), kind="matte", dens=.6, fn=lambda k: k.over(SNOWB, sm(.3, .7, k.N[:, 2]) * .6)) for m in range(4)]
    limebed(4.2, 3.4, .7, 4, (-17.0, 3.4), 18, .95); basin((-17.4, 3.4, 0), 2.7, 1.9, 6, 14)
    for i, (x, y, r) in enumerate(((16.4, -12, 1.3), (-15.8, -11.6, 1.5), (-13.4, -13.2, .9))): stone((r * 1.2, r, r * .85), (x, y, .3), (0, .1, i), i + 30, 14, ROCK, h=.35, S=1.5, z=.3)
    foot([(-10.4, -13.6, 4.2, 1.2), (10.8, -13.0, 4.6, 1.3), (18.0, 1.0, 3.4, 1.4), (12.0, 13.0, 5.6, 1.7), (-11.4, 13.0, 5.8, 1.8), (0, 13.4, 5.0, 1.5), (-18.4, -2.0, 3.0, 1.2)], 3)
def BathRoof():
    item("BathRoof", 2048, note="Купальня: крыши"); pagoda(19.4, 14.2, 10.9, 5.6, 8.0, 4.4, BTILE, seed=3)
    bx(TORII, (16.4, 8.6, .8), (0, 0, 16.3), r=.1, fn=lacquer, kind="candy"); bx(CREAM, (14.6, 6.6, 2.8), (0, 0, 17.8), kind="matte", fn=lambda k: k.over(C(255, 226, 180), .5))
    for s in (-1, 1):
        for x in (-5.4, -1.8, 1.8, 5.4): G(rbox(2.7, .3, 1.6, .04), (x, s * 3.3, 17.8)); [slab(TORII, (.14, .42, 1.8), (x + e * .7, s * 3.36, 17.8), kind="candy") for e in (-1, 0, 1)]; slab(TORII, (2.8, .36, .14), (x, s * 3.36, 17.8), kind="candy")
        for y in (-1.7, 1.7): G(rbox(.3, 2.4, 1.6, .04), (s * 7.3, y, 17.8)); [slab(TORII, (.42, .14, 1.8), (s * 7.36, y + e * .6, 17.8), kind="candy") for e in (-1, 0, 1)]
        [log((x, s * 3.4, 16.5), (x, s * 3.4, 19.4), .34, TORII, 8, lacquer, kind="candy") for x in (-7.3, -3.6, 0, 3.6, 7.3)]
    pagoda(11.6, 7.2, 18.9, 4.4, 6.0, .7, BTILE, seed=6); bx(TDARK, (13.2, 1.3, 1.1), (0, 0, 23.7), r=.2, fn=seq(iron_fn, lambda k: k.over(GOLDC, line(k.L[:, 2] + .1, .16) * (np.abs(k.NL[:, 2]) < .5))), kind="matte"); quilt(-6.0, 6.0, -.55, .55, 24.25, .55, 5)
    for s in (-1, 1): add(GOLDC, tube([(s * 6.3, 0, 23.8), (s * 7.4, 0, 24.4), (s * 7.5, 0, 25.6), (s * 6.7, 0, 26.4)], lambda t: .5 * (1 - .8 * t), 8, 3), kind="candy"); icicles(-15, 15, s * 14.2, 11.0, 15, 6 + s, 0, .5, 1.6)
    # медный знак источника на верхнем скате
    solid(0, 0, 12.6, 34, 24, 1.4); solid(0, 0, 18, 15, 7, 6); solid(0, 0, 20.6, 20, 11, 2)

# ================================================================ грибной лес
STEM, STEM2, CTEAL, CVIO, CPINK = C(236, 222, 204), C(190, 168, 172), C(26, 150, 160), C(128, 78, 200), C(226, 86, 150); MOSSC, MOSSD, MOSSL = C(70, 138, 104), C(44, 98, 88), C(118, 180, 112)
GLOWC = {"Teal": C(120, 255, 228), "Violet": C(216, 156, 255)}
def mossfn(k): n = fbm(k.P, .4, 5); k.over(MOSSD, sm(.0, .5, n) * .7); k.over(MOSSL, sm(-.1, -.5, n) * .7); d, h = dots(k, .7, .16, 5, 0, .7); k.over(lite(MOSSL), sm(.05, -.04, d) * h * .8); k.over(SNOWB, sm(.32, .4, fbm(k.P, .3, 9)) * (k.N[:, 2] > .4) * .9)
def mossbed(rx, ry, h, seed): f1 = seed * 1.3; add(MOSSC, lathe([(1.03, -.6), (1, 0), (.86, h * .7), (.5, h), (0, h * 1.05)], 20, lambda a, i: 1 + .08 * math.sin(a * 2 * PI * 3 + f1) + .05 * math.sin(a * 2 * PI * 7 + f1)), (0, 0, 0), (0, 0, 0), (rx, ry, 1), kind="felt", fn=mossfn, dens=.8)
def mushr(x, y, h, r, col, tag, seed=1, lean=(0, 0), s0=None, dome=2.2, kh=.55, n=22, m=10, spots=10, z=0, skirt=True):
    """гриб: изогнутая ножка с юбкой, шляпка куполом, светящиеся пятна, пластинки снизу"""
    q = random.Random(seed); lx, ly = lean; s0 = s0 or r * .24; hc = r * kh; T = V((x + lx, y + ly, z + h)); gl = GLOWC[tag]; a_ = math.atan2(ly, lx); tilt = min(.24, math.hypot(lx, ly) / h * .9)
    def stem(k): u = k.W[:, 1]; zz = k.P[:, 2] - z; w = noise(np.stack([np.cos(u * 2 * PI) * 3, np.sin(u * 2 * PI) * 3, zz * .12 / s0], 1), 1.4, seed); k.shadow(sm(.1, .5, w) * .4); k.over(lite(STEM), sm(-.1, -.5, w) * .4); k.over(STEM2, sm(s0 * 2.6, 0, zz) * .6); k.over(MOSSC, sm(s0 * 1.4, 0, zz + .5 * s0 * noise(k.P, 1 / s0, 4)) * .9); k.over(gl, sm(h * .62, h, zz) * .22)
    add(STEM, tube([(x, y, z - .5), (x + lx * .1, y + ly * .1, z + h * .3), (x + lx * .5, y + ly * .5, z + h * .68), T + V((0, 0, hc * .3))], lambda t: s0 * (1.55 - .8 * min(1, t / .5) + .12 * t), m, 4), kind="cream", fn=stem)
    if skirt: j = V((x + lx * .6, y + ly * .6, z + h * .76)); add(STEM, lathe([(s0 * .75, s0 * .4), (s0 * 1.2, s0 * .15), (s0 * 2.0, -s0 * .9), (s0 * 1.9, -s0 * 1.1), (s0 * .8, -s0 * .1)], m + 4, lambda a, i: 1 + (.09 * math.sin(a * 2 * PI * 6) if i in (2, 3) else 0)), j, (0, tilt * .7, a_), kind="cream", fn=lambda k: k.shadow(line((k.W[:, 1] * 16) % 1 - .5, .22) * .45), dens=.8)
    H = lambda t: hc * max(0, 1 - t ** dome) ** (1 / dome); P = [(s0 * .7, hc * .34), (r * .55, hc * .16), (r * .93, -hc * .06), (r * .99, -hc * .10), (r * 1.01, hc * .02)] + [(r * t, max(H(t), hc * .1)) for t in (.96, .86, .7, .5, .28)] + [(0, hc)]
    S = [(r * t * math.cos(a), r * t * math.sin(a), H(t), r * q.uniform(.07, .135)) for i in range(spots) for t, a in ((.92 * math.sqrt((i + .45) / spots), i * 2.39996 + seed),)]
    def cp(k):
        X, Y, Z = k.L.T; rr = np.hypot(X, Y) / r; un = (k.NL[:, 2] < -.02) & (Z < hc * .36) ; c = k.col.copy(); a = np.arctan2(Y, X); k.over(cool(c), sm(.45, 1, rr) * .5 * ~un); k.over(lite(c), sm(.6, .0, rr) * .3 * ~un); s = noise(np.stack([np.cos(a) * 5, np.sin(a) * 5, rr], 1), 1.0, seed); k.over(cool(c), sm(.1, .6, s) * sm(.2, .8, rr) * .4 * ~un)
        d = np.full(len(X), 9e9, np.float32)
        for sx, sy, sz, w in S: d = np.minimum(d, np.sqrt((X - sx) ** 2 + (Y - sy) ** 2 + (Z - sz) ** 2) / w)
        k.over(cool(cool(c)), sm(1.7, 1.15, d) * .55 * ~un); k.over(lite(gl), sm(1.12, 1.02, d) * ~un); k.over(gl, line(Z - hc * .02, hc * .07) * (rr > .9) * ~un * .9)
        g = (a / (2 * PI) * int(22 + r * 3)) % 1; k.over(STEM, un * 1.0); k.over(STEM2, un * sm(.3, .5, np.abs(g - .5)) * .9); k.over(gl, un * sm(.2, .0, np.abs(g - .5)) * .55); k.shadow(un * sm(.45, .1, rr) * .5)
        k.over(SNOWB, sm(.90, .95, k.N[:, 2] + .25 * fbm(k.P, .8 / r * 3, 6)) * ~un * (d > 1.3)); k.over(SNOWC, sm(.96, 1.02, k.N[:, 2] + .25 * fbm(k.P, .8 / r * 3, 6)) * ~un * (d > 1.3))
    e = Euler((0, tilt, 0)).to_matrix(); R_ = (Euler((0, 0, a_)).to_matrix() @ e @ Euler((0, 0, -a_)).to_matrix()).to_euler(); add(col, lathe(P, n, lambda a, i: 1 + .02 * math.sin(a * 2 * PI * 3 + seed)), T, tuple(R_), kind="candy", fn=cp, dens=1.1)
    with fr(tuple(T), tuple(R_)):
        for sx, sy, sz, w in S:
            t = math.hypot(sx, sy) / r; nr = V((sx * kh * 1.6 / r, sy * kh * 1.6 / r, 1)); G(lathe([(w * .92, -.12 * w), (w * .8, w * .26), (w * .4, w * .42), (0, w * .46)], 7), (sx, sy, sz - .02 * r), aim(nr), tag=tag)
def MushA():
    item("MushA", 1024, note="Большой светящийся гриб"); mossbed(5, 4.6, .8, 2); mushr(0, 0, 21.4, 7.6, CTEAL, "Teal", 2, (2.2, .6), 1.5, n=26, m=12, spots=13); mushr(3.6, -2.2, 7, 2.7, CTEAL, "Teal", 3, (1, -.6), .6, n=14, spots=6); mushr(-3, 1.6, 4.6, 1.9, CVIO, "Violet", 5, (-.8, .4), .5, n=13, m=8, spots=5); mushr(-1.8, -3.0, 2.6, 1.2, CPINK, "Violet", 6, (-.4, -.4), .34, n=11, m=7, spots=4)
def MushB():
    item("MushB", 1024, note="Семейка колокольчиков"); mossbed(5.0, 4.5, .7, 4)
    for i, (x, y, h, r) in enumerate(((0, 0, 13, 2.7), (2.6, 1.0, 9.5, 2.2), (-2.4, .8, 10.8, 2.3), (1.0, -2.4, 6.6, 1.8), (-1.6, -2.2, 5, 1.5), (3.6, -1.4, 4.4, 1.3))): mushr(x, y, h, r, (CVIO, C(152, 92, 214), C(108, 70, 190))[i % 3], "Violet", i, (x * .5, y * .5), .42, 2.0, .98, 15, 8, 7)
def MushC():
    item("MushC", 1024, note="Широкий гриб"); mossbed(5.6, 5.0, .7, 6); mushr(0, 0, 8.6, 7.6, CPINK, "Violet", 4, (.6, 0), 1.75, 2.4, .43, 26, 12, 12); mushr(5, 3.2, 4.6, 3.2, CPINK, "Violet", 6, (1.0, .4), .8, 2.3, .45, 16, 9, 7); mushr(-4.4, -2.6, 2.4, 1.5, CTEAL, "Teal", 8, (-.5, -.3), .4, n=12, m=7, spots=5)
def SporePod():
    item("SporePod", 1024, note="Споровик"); POD, PD, PL = C(168, 204, 84), C(92, 132, 70), C(214, 232, 128); mossbed(6.2, 4.5, .4, 2)
    for i, (x, y, r) in enumerate(((0, 0, 3.1), (3.4, 1.4, 1.5), (-3.1, 1.6, 1.35), (-1.9, -2.9, 1.2), (2.4, -2.5, .8))):
        def f(k, r=r): a = np.arctan2(k.L[:, 1], k.L[:, 0]); zz = k.L[:, 2] / r; g = (a / (2 * PI) * 9) % 1; k.over(PD, sm(.5, .0, zz) * .7); k.over(PL, sm(.5, 1.1, zz) * .6); k.shadow(sm(.14, .0, np.minimum(g, 1 - g)) * sm(1.2, .9, zz) * .6); k.over(lite(PL), line(g - .4, .16) * sm(1.15, .6, zz) * .35); d, h = dots(k, r * .42, .12 * r, 4, 0, .7); k.over(CPINK, sm(.05, -.05, d) * (zz < 1.1) * (zz > .25) * .85); k.over(lite(CPINK), sm(-.02, -.12 * r, d) * (zz < 1.1) * (zz > .25) * .6); k.over(CPINK, sm(1.2, 1.32, zz) * .85); k.over(C(70, 40, 90), sm(.3 * r, .24 * r, np.hypot(k.L[:, 0], k.L[:, 1])) * (zz > .8) * .8)
        nn = 18 if r > 2 else 12; add(POD, lathe([(r * .55, -.4), (r * .95, r * .25), (r * 1.02, r * .6), (r * .84, r * .96), (r * .5, r * 1.14), (r * .43, r * 1.32), (r * .36, r * 1.36), (r * .28, r * 1.26), (r * .24, r * .95)], nn, lambda a, j: 1 + (.035 * math.cos(a * 2 * PI * 9) if j < 4 else .05 * math.sin(a * 2 * PI * 5) if j < 7 else 0)), (x, y, 0), (0, 0, i), kind="candy", fn=f, dens=1.2); G(lathe([(r * .27, 0), (r * .15, r * .1), (0, r * .13)], 8), (x, y, r * 1.12), tag="Teal")
        if r > 1.3: [G(ball(.09 * r ** .5, 5, 3), (x + r * (.25 + .12 * j) * math.cos(j * 2.4 + i), y + r * (.25 + .12 * j) * math.sin(j * 2.4 + i), r * (1.5 + .1 * j)), tag="Teal") for j in range(3)]
    for i in range(7): a = i * .9; x, y = 5.1 * math.cos(a), 3.7 * math.sin(a); [add(MOSSL if j % 2 else MOSSC, prism([(-.16, 0), (.16, 0), (.05, 1.3), (0, 1.5)], .07, 0), (x + .2 * j, y, .1), (.2 * (j - 1), .35 * (j - 1), a + j), kind="matte", dens=.6) for j in range(3)]

ALL = {f.__name__: f for f in (TerraceA, TerraceB, SteamCone, BoilPool, SpringPool, SpringGate, SpringGateTop, Bathhouse, BathRoof, MushA, MushB, MushC, SporePod)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
