# Конфетная долина, рисованный стиль (набор paintkit.py). Всё съедобное, круглое и в сахаре.
# Запуск: blender --background --factory-startup --python blender/paint_candy.py -- Models/CandyPainted [Модель,Модель]
# 1 единица = 1 stud, низ на z = 0, перёд -Y. DonutArch: дорога вдоль Y, свободно |x| <= 36.
import os, sys, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paintkit import *
R = random.Random(5)
RED, PINK, HOT, CREAM, MINT, SKY, LEMON, GRAPE, ORANGE = C(232, 38, 62), C(255, 150, 190), C(250, 84, 150), C(255, 242, 220), C(122, 222, 176), C(108, 196, 250), C(255, 214, 82), C(170, 108, 232), C(255, 150, 62)
CHOC, DOUGH, WAFER, COOKIE, VANILLA, STRAW = C(98, 52, 34), C(226, 164, 96), C(232, 178, 104), C(206, 138, 76), C(255, 232, 180), C(255, 170, 190)
RAINBOW = [RED, LEMON, SKY, MINT, GRAPE, ORANGE, C(255, 255, 250)]

def stripes(cols, pitch, turns=1.0, soft=.02):
    """косые полосы вдоль трубки: cols = [(цвет, доля)]"""
    def f(k):
        x = (k.W[:, 0] / pitch + k.W[:, 1] * turns) % 1; a = 0
        for c, w in cols: k.over(c, sm(a - soft, a, x) * sm(a + w + soft, a + w, x)); a += w
    return f
CANE = stripes([(RED, .40), (CREAM, .16), (HOT, .10)], 5.0)
def mound(r, h, color=PINK, seed=1, spr=True, loc=(0, 0, 0)):
    """кремовый холмик у подножия с посыпкой"""
    n = 9; B = [((loc[0], loc[1], loc[2] - h * .1), (r * .8, r * .8, h))] + [((loc[0] + r * .62 * math.cos(2 * PI * i / n + seed), loc[1] + r * .62 * math.sin(2 * PI * i / n + seed), loc[2]), (r * .34, r * .34, h * (.45 + .25 * ((i * 7 + seed) % 3) / 2))) for i in range(n)]
    add(color, blobs(B, r * .07, 420, 6, loc[2] - .05), kind="cream", fn=(lambda k: sprinkles(k, r * .22, RAINBOW, .12, .26, .55)) if spr else None)
def cream_rope(R0, R1, z0, z1, turns, r0, r1, color, fn=None, n=10, c=(0, 0)):
    m = int(turns * 12); pts = [(c[0] + (R0 + (R1 - R0) * i / m) * math.cos(2 * PI * turns * i / m), c[1] + (R0 + (R1 - R0) * i / m) * math.sin(2 * PI * turns * i / m), z0 + (z1 - z0) * i / m) for i in range(m + 1)]
    add(color, tube(pts, lambda t: r0 + (r1 - r0) * t, n, 1), kind="cream", fn=fn)
def cherry(c, r):
    def f(k): k.over(C(150, 8, 40), sm(.1, -.7, k.N[:, 2]) * .5)
    add(C(214, 22, 50), ball(r, 18, 10), c, fn=f); add(C(110, 150, 60), tube([(c[0], c[1], c[2] + r * .8), (c[0] + r * .2, c[1], c[2] + r * 1.7), (c[0] + r * .8, c[1], c[2] + r * 2.4)], r * .1, 6, 4), kind="matte")
def pleats(n, c2, amp=.45):
    def f(k): w = np.cos(k.W[:, 1] * n * 2 * PI); k.over(c2, sm(-.1, .3, w)); k.shadow(sm(.55, 0, np.abs(w)) * amp * .5)
    return f
def waffle(size, dark=C(176, 108, 52)):
    """вафельная клетка по развёртке W: тёмные канавки, светлый край"""
    def f(k):
        r = np.hypot(k.L[:, 0], k.L[:, 1]); u = k.W[:, 1] * 2 * PI * max(float(np.percentile(r, 75)), .1); v = k.W[:, 0]
        for s in (1, -1):
            d = np.abs(((u + s * v) / size) % 1 - .5) * size; k.over(dark, sm(size * .13, size * .05, d) * .85); k.glow(sm(size * .2, size * .16, d) * sm(size * .1, size * .14, d) * .6)
    return f
def crumbs(k, s=.5, dark=C(150, 88, 42)):
    d, h = dots(k, s, .2, 31, .1, .7); k.over(dark, sm(.05, -.05, d) * .5); k.over(lite(k.col), fbm(k.P, 1 / s, 7) * .25)

# ---------------------------------------------------------------- деревья и кусты
def CandyCane():
    item("CandyCane", note="Дерево-трость")
    add(CREAM, tube([(0, 0, -1), (.3, 0, 6), (-.2, 0, 13), (.2, 0, 18.5), (2.2, 0, 21.8), (5.2, 0, 21.6), (6.6, 0, 18.6), (6.2, 0, 17)], lambda t: 1.35 - .5 * t, 14, 5), fn=CANE)
    for a, z, s in ((2.5, 8.6, 1.0), (4.4, 12.4, .8), (1.0, 14.6, .62)):
        d = lambda q, h: (math.cos(a) * q * s, math.sin(a) * q * s, z + h * s)
        add(CREAM, tube([d(0, 0), d(2.2, 1.8), d(4.0, 4.4), d(5.9, 5.9), d(7.8, 5.0), d(8.2, 2.9)], lambda t: (.82 - .3 * t) * s, 10, 4), fn=stripes([(RED, .42), (CREAM, .14), (HOT, .1)], 3.4))
    mound(4.4, 1.9, PINK, 2)
def swirl_disc(cols, turn=1.4, arms=None):
    def f(k):
        r = np.hypot(k.L[:, 0], k.L[:, 1]); q = r / np.percentile(r, 99); a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * np.sign(k.L[:, 2] + 1e-4); x = (a * (arms or len(cols)) + turn * q * len(cols) * .5) % len(cols)
        for i, c in enumerate(cols): k.over(c, sm(i - .06, i + .06, x) * sm(i + 1.06, i + .94, x)); k.shadow(sm(.07, 0, np.abs(x - i)) * .22)
        k.over(cols[0], sm(.13, .10, q))
    return f
def lolly(c, r, cols, th=.42, stick=9, tilt=0, turn=1.4, dens=1.3):
    P_ = [(0, -th), (.55, -th * .96), (.82, -th * .8), (.96, -th * .42), (1, 0), (.96, th * .42), (.82, th * .8), (.55, th * .96), (0, th)]
    add(cols[0], lathe([(x * r, z * r) for x, z in P_], 28), (c[0], c[1], c[2] + stick + r * .92), (PI2, tilt, 0), fn=swirl_disc(cols, turn), dens=dens)
    add(CREAM, tube([(c[0], c[1], c[2] - 1), (c[0], c[1], c[2] + stick + .6)], r * .1, 10, 3), fn=stripes([(HOT, .3)], r * .55))
def Lollipop():
    item("Lollipop", note="Леденцы на палочке")
    lolly((0, 0, 0), 4.9, [HOT, CREAM, GRAPE, CREAM], .3, 9.4); lolly((-4.2, .9, 0), 2.7, [SKY, CREAM, MINT, CREAM], .32, 5.2, .1, -1.4, 1.1); lolly((3.7, -1.2, 0), 2.0, [LEMON, CREAM, ORANGE, CREAM], .34, 3.8, -.12, 1.4, 1.1)
    mound(4.6, 1.5, MINT, 4)
def CottonTree():
    item("CottonTree", note="Дерево из сахарной ваты")
    add(CREAM, tube([(0, 0, -1), (.5, 0, 4), (-.3, 0, 8), (.2, 0, 12)], lambda t: 1.25 - .55 * t, 12, 5), fn=stripes([(SKY, .4), (CREAM, .2), (GRAPE, .08)], 4.2))
    B = [((0, 0, 15.5), 5.2)] + [((4.4 * math.cos(a), 4.4 * math.sin(a), 13.2 + (i % 2) * 1.6), 3.3 + .5 * (i % 3)) for i, a in enumerate(np.arange(7) * 2 * PI / 7)] + [((2.4 * math.cos(a), 2.4 * math.sin(a), 19.4), 2.9) for a in (0.4, 2.5, 4.6)] + [((.3, 0, 22.4), 2.1)]
    def fluff(k):
        q = k.P - [0, 0, 16]; a = np.arctan2(q[:, 1], q[:, 0]); z = k.P[:, 2]; n = fbm(k.P, .35, 3)
        k.over(C(255, 122, 184), sm(19, 11, z + 2 * n) * .75); k.over(C(255, 214, 238), sm(17, 23, z + 2 * n) * .8); k.over(C(188, 160, 255), sm(.25, .7, fbm(k.P, .22, 9)) * .6)
        u = np.stack([a * 6 + .5 * z, z * 1.1 - a * 1.5, n * 2], 1); s = noise(u, (1.2, 3.2, 1), 5); k.glow(sm(.15, .7, s) * .55); k.shadow(sm(-.2, -.75, s) * .28)
    add(PINK, blobs(B, .42, 1900, 5), kind="fluff", fn=fluff); mound(3.6, 1.3, CREAM, 6)
def Gumdrops():
    item("Gumdrops", 512, note="Мармеладки в сахаре")
    P_ = lambda r, h: [(r * .9, 0), (r, h * .12), (r * .97, h * .35), (r * .84, h * .62), (r * .6, h * .85), (r * .3, h * .97), (0, h)]
    for c, r, h, x, y in ((C(72, 200, 110), 2.6, 4.4, -1.9, .9), (HOT, 2.0, 3.3, 2.1, -.2), (LEMON, 1.5, 2.4, -.1, -2.7), (GRAPE, 1.15, 1.8, 3.6, -2.6)): add(c, lathe(P_(r, h), 18), (x, y, -.1), (.05 * y, .04 * x, 0), kind="sugar")
def Cupcake():
    item("Cupcake", note="Кекс-великан")
    add(HOT, lathe([(3.6, -.2), (4.9, 5.6), (5.05, 5.7), (4.6, 5.5)], 48, lambda a, i: 1 + .035 * math.cos(a * 24 * 2 * PI)), kind="matte", fn=pleats(24, CREAM)); add(DOUGH, lathe([(4.7, 5.2), (5.3, 6), (5.1, 6.9), (3.8, 7.4), (0, 7.5)], 24), kind="cake", fn=crumbs)
    f = lambda k: sprinkles(k, 1.25, RAINBOW, .11, .27, .6)
    cream_rope(4.1, 1.1, 7.4, 13.2, 3.1, 1.75, 1.0, C(255, 190, 214), f); add(C(255, 176, 206), lathe([(3.9, 6.6), (3.2, 9), (1.6, 12.4), (.6, 14.1), (0, 14.3)], 16), kind="cream"); cherry((0, 0, 14.9), 1.45)
# ---------------------------------------------------------------- большие
def syrup(z0, n, seed, col=CHOC, amp=4.0, c=(0, 0)):
    """сироп стекает сверху: край круглыми потёками, под ним тень, по краю блик"""
    def f(k):
        a = np.arctan2(k.P[:, 1] - c[1], k.P[:, 0] - c[0]) / (2 * PI); e = z0 - amp * drip(a, n, seed); d = k.P[:, 2] - e
        k.shadow(sm(-amp * .3, 0, d) * .5); m = sm(-.12, .12, d); k.over(col, m); k.glow(sm(.15, .4, d) * sm(1.1, .5, d) * .55)
    return f
def SundaePeak():
    item("SundaePeak", note="Гора-пломбир")
    def scoop(col, spec):
        def f(k):
            k.over(lite(col), sm(.15, .6, fbm(k.P, .35, 4)) * .5); d, h = dots(k, 2.6, .13, 8, .1, .6); k.over(spec, sm(.12, -.12, d) * .85)
            z = k.P[:, 2]; k.shadow(sm(1.4, .0, z) * .2)
        return f
    skirt = lambda c, r, n, h, s: [((c[0] + r * math.cos(2 * PI * i / n + s), c[1] + r * math.sin(2 * PI * i / n + s), c[2]), (r * .27, r * .27, h * (.7 + .5 * ((i * 5) % 4) / 3))) for i in range(n)]
    add(C(255, 176, 196), blobs([((-8, 1, 7), 10.4)] + skirt((-8, 1, 1.6), 9.4, 13, 2.6, 0), .8, 1500, 5, 0), kind="cream", fn=scoop(C(255, 176, 196), C(214, 40, 84)))
    add(C(170, 236, 204), blobs([((9, 0, 6), 9.2)] + skirt((9, 0, 1.4), 8.4, 12, 2.4, 1), .8, 1300, 5, 0), kind="cream", fn=scoop(C(170, 236, 204), CHOC))
    s = scoop(VANILLA, C(226, 170, 90)); y = syrup(24.5, 11, 3, CHOC, 6.5, (0, .5))
    add(VANILLA, blobs([((0, .5, 20), 9.6)] + skirt((0, .5, 14.4), 8.6, 12, 2.2, .5), .8, 1500, 5), kind="cream", fn=lambda k: (s(k), y(k)))
    add(WAFER, lathe([(5.4, 0), (5.6, .5), (5.2, .9), (0, 15)], 24), (2.2, -.4, 28), (.12, .3, 0), kind="cookie", fn=waffle(1.9), dens=1.1)
    for x, a in ((-7.2, -.42), (-5.4, -.3)): add(WAFER, lathe([(0, 0), (.9, .1), (.95, 10), (0, 10.1)], 14), (x, 2, 23.5), (0, a, 0), kind="cookie", fn=stripes([(CHOC, .3)], 2.6));
    cherry((-10.2, -5.0, 16.6), 2.2)
def DonutArch():
    item("DonutArch", note="Ворота-пончик")
    Rm, r = 45.5, 8.6
    def glaze(k):
        b = k.W[:, 1]; s = k.W[:, 0] / (2 * PI * Rm); f = np.abs(((b - .75 + .5) % 1) - .5); e = .185 + .035 * np.sin(s * 2 * PI * 15) + .022 * np.sin(s * 2 * PI * 37 + 1) + .02 * np.sin(s * 2 * PI * 9 + 2); d = (e - f) * 2 * PI * r
        k.over(C(250, 206, 140), sm(6, 1, np.abs(k.L[:, 1]) + 1.5 * fbm(k.P, .2, 3)) * .7); d2, h = dots(k, 1.6, .1, 5, 0, .5); k.over(C(188, 120, 62), sm(.1, -.1, d2) * .4)
        k.shadow(sm(-1.5, 0, d) * .55); m = sm(-.12, .12, d); k.over(HOT * .35 + PINK * .65, m); k.glow(sm(.2, .7, d) * sm(1.9, 1.0, d) * .7); k.over(C(255, 178, 210), m * sm(-.2, .7, fbm(k.P, .12, 8)) * .5); sprinkles(k, 5.2, RAINBOW, .085, .23, .85, sm(1.4, 2.2, d))
    add(DOUGH, torus(Rm, r, 44, 16, -.03, .53, lambda b: 1.07 if abs(((b - .75 + .5) % 1) - .5) < .2 else 1), kind="cream", fn=glaze)
    for x in (-46, 46): mound(15, 4.6, CREAM, 3, True, (x, 0, 0))
def CakeHouse():
    item("CakeHouse", note="Дом-торт")
    def tier(col, glz, z1, n, seed, amp, band):
        def f(k):
            z = k.P[:, 2]; a = np.arctan2(k.P[:, 1], k.P[:, 0]) / (2 * PI); w = np.sin(z * 2.6 + .5 * np.sin(a * 60)); crumbs(k, .9, col * .82)
            if band is not None: k.over(band, sm(.35, .2, np.abs(((z - (z1 - 6.2)) / 1.0)) - .15)); k.shadow(sm(.7, .4, np.abs(z - (z1 - 6.2))) * .1)
            e = z1 - .9 - amp * drip(a, n, seed); d = z - e; k.shadow(sm(-1.1, 0, d) * .5); k.over(glz, sm(-.1, .1, d)); k.glow(sm(.1, .35, d) * sm(1.0, .5, d) * .6)
            sprinkles(k, 1.7, RAINBOW, .1, .26, .6, sm(.4, .9, d) * sm(.2, .7, k.N[:, 2]))
        return f
    T_ = lambda r, h: [(r * .985, 0), (r, .6), (r, h - 1.6), (r * .985, h - .7), (r * .94, h - .15), (r * .85, h), (0, h + .1)]
    add(C(255, 226, 170), lathe(T_(14, 13), 40), (0, 0, -.5), kind="cake", fn=tier(C(255, 226, 170), C(255, 146, 188), 12.5, 22, 2, 3.4, HOT))
    add(C(186, 236, 220), lathe(T_(10.4, 9), 34), (0, 0, 12.3), kind="cake", fn=tier(C(186, 236, 220), CREAM, 21.3, 18, 5, 2.8, None))
    add(C(255, 170, 200), lathe(T_(7, 7), 28), (0, 0, 21), kind="cake", fn=tier(C(255, 170, 200), CHOC, 28, 13, 7, 2.6, None))
    cream_rope(4.9, 2.6, 28.9, 31.6, 2.4, 1.9, 1.5, C(255, 214, 228)); add(WAFER, lathe([(4.6, 0), (4.8, .5), (4.4, .9), (0, 11.5)], 22), (0, 0, 31.6), (0, .06, 0), kind="cookie", fn=waffle(1.6)); cherry((.7, 0, 43.4), 1.5)
    for R_, z, n, cs in ((14.0, .5, 20, [PINK]), (12.2, 12.8, 14, [HOT, LEMON, SKY, MINT, GRAPE]), (8.7, 21.6, 12, [CREAM, HOT])):
        for i in range(n):
            a = 2 * PI * (i + .5) / n
            if z < 1 and abs(((a - 1.5 * PI + PI) % (2 * PI)) - PI) < .42: continue
            add(cs[i % len(cs)], ball(1.25 if z < 1 else 1.05, 10, 5, -.2), (R_ * math.cos(a), R_ * math.sin(a), z), kind="cream" if len(cs) == 1 else "sugar", dens=.8)
    # дверь — круглое печенье, окна-леденцы, навес на тростях
    def door(k):
        x, y = k.L[:, 0], k.L[:, 1]; r = np.hypot(x, y); crumbs(k, .5); d, h = dots(k, 1.5, .2, 4, 0, .75); k.shadow(sm(.35, 0, d) * .3); k.over(CHOC, sm(.06, -.06, d) * sm(4.0, 3.8, r)); k.shadow(sm(.2, .05, np.abs(x)) * sm(4.1, 3.9, r) * .8)
        for q in (-.75, .75): k.over(LEMON, sm(.06, -.06, np.hypot(x - q, y) - .32))
    add(COOKIE, lathe([(4.2, 0), (4.35, .3), (4.2, .8), (3.6, 1.0), (0, 1.05)], 30), (0, -13.5, 4.3), (PI2, 0, 0), kind="cookie", fn=door, dens=1.4); add(CREAM, torus(4.7, .62, 30, 10), (0, -13.9, 4.3), fn=stripes([(RED, .45)], 2.95, 1))
    def window(k):
        r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(C(255, 186, 70), sm(1.6, .2, r)); k.over(C(255, 246, 190), sm(1.1, .1, np.hypot(k.L[:, 0] + .3, k.L[:, 1] - .3))); k.over(CREAM, np.maximum(sm(.16, .1, np.abs(k.L[:, 0])), sm(.16, .1, np.abs(k.L[:, 1]))))
    for a, R_, z, s in ((-.95, 13.6, 6.4, 1.15), (.95, 13.6, 6.4, 1.15), (0, 10.1, 16.6, 1.25), (-1.25, 10.1, 16.6, .95), (1.25, 10.1, 16.6, .95), (0, 6.75, 24.2, .9), (PI, 13.6, 6.4, 1.15), (2.4, 10.1, 16.6, .95), (-2.4, 10.1, 16.6, .95)):
        q = -PI2 + a; c = (R_ * math.cos(q), R_ * math.sin(q), z); add(C(255, 206, 100), lathe([(1.75, 0), (1.7, .5), (0, .75)], 20), c, (PI2, 0, q + PI2), s, fn=window, dens=1.2); add(CREAM, torus(1.85, .36, 20, 8), (c[0] * 1.02, c[1] * 1.02, z), (0, 0, q + PI2), s, fn=stripes([(HOT, .45)], 1.45, 1))
    for x in (-6.6, 6.6): add(CREAM, tube([(x, -18.6, -1), (x, -18.6, 5), (x, -18.5, 10), (x * .92, -18.3, 12.4)], .72, 12, 4), fn=stripes([(RED, .4), (CREAM, .16), (HOT, .1)], 3.2)); mound(1.9, .9, PINK, 2, False, (x, -18.6, 0))
    def awn(k): x = (k.L[:, 0] / 2.4) % 1; k.over(HOT, sm(.47, .53, x) * sm(1.0, .97, x)); k.shadow(sm(.1, 0, np.minimum(np.abs(x - .5), np.minimum(x, 1 - x))) * .25)
    bm = bmesh.new(); g = [[bm.verts.new((-8.4 + 16.8 * i / 14, -19.4 + 7.0 * j / 5, 11.2 + 3.0 * math.sin(PI * i / 14) * (.7 + .3 * j / 5) + 1.7 * (j / 5) - (.55 if j == 0 and i % 2 else 0))) for j in range(6)] for i in range(15)]
    for i in range(14):
        for j in range(5): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=.5); add(CREAM, bm, kind="cream", fn=awn)
    add(COOKIE, lathe([(4.6, -.4), (4.9, .1), (4.6, .55), (0, .7)], 26), (0, -18.4, 0), kind="cookie", fn=lambda k: crumbs(k, .5)); lolly((11.5, -13.5, 0), 2.3, [HOT, CREAM, SKY, CREAM], .32, 4.6, 0, 1.4, 1.1); lolly((-11.5, -13.5, 0), 2.3, [LEMON, CREAM, GRAPE, CREAM], .32, 4.6, 0, -1.4, 1.1)
def Gumball():
    item("Gumball", 512, note="Катящийся леденец-великан")
    def f(k):
        z = k.L[:, 2] / 6; a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI); x = (a * 8 + 1.1 * z) % 2; k.over(CREAM, sm(.95, 1.05, x) * sm(2, 1.94, x)); k.over(LEMON, sm(.09, .05, np.abs(x - 1.5)) * .9); k.over(SKY, sm(.83, .86, np.abs(z))); k.over(CREAM, sm(.96, .975, np.abs(z)))
    add(HOT, ball(6, 28, 16), (0, 0, 6), fn=f)
def CookieRock():
    item("CookieRock", note="Скала из печенья")
    def chips(k):
        crumbs(k, .7); r = np.hypot(k.L[:, 0], k.L[:, 1]); d, h = dots(k, 2.3, .2, 14, .12, .75); k.shadow(sm(.5, 0, d) * .35); k.over(CHOC, sm(.08, -.08, d)); k.over(C(140, 82, 58), sm(.06, -.10, d + .30) * .5)
    def sand(k):
        a = k.W[:, 1]; r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(C(120, 70, 52), sm(.5, .2, np.abs(r - 3.4)) * .6); x = np.abs((a * 20) % 1 - .5); k.over(C(130, 78, 58), sm(.16, .1, np.hypot((x - .25) * 1.2, (r - 4.4) * .5)) * .8); d, h = dots(k, .6, .16, 3, 0, .6); k.over(C(52, 26, 20), sm(.04, -.04, d) * .6)
    disc = lambda r, t: lathe([(0, 0), (r * .92, .02), (r, t * .25), (r, t * .75), (r * .92, t), (0, t * 1.12)], 26)
    add(COOKIE, disc(6.4, 1.9), (-1.2, 1.4, 4.4), (1.32, .12, .25), kind="cookie", fn=chips)
    add(C(74, 40, 32), disc(4.9, 1.1), (4.0, -2.0, 3.2), (1.2, -.2, -.5), kind="cookie", fn=sand); add(CREAM, disc(4.5, 1.0), (4.0 - .42, -2.0 - .9, 3.2 + .37), (1.2, -.2, -.5), kind="cream"); add(C(74, 40, 32), disc(4.9, 1.1), (4.0 - .8, -2.0 - 1.72, 3.2 + .7), (1.2, -.2, -.5), kind="cookie", fn=sand)
    add(COOKIE, disc(3.6, 1.5), (-4.6, -3.0, .1), (.12, .1, 0), kind="cookie", fn=chips); mound(6.6, 1.5, PINK, 5)

ALL = dict(CandyCane=CandyCane, Lollipop=Lollipop, CottonTree=CottonTree, Gumdrops=Gumdrops, Cupcake=Cupcake, SundaePeak=SundaePeak, DonutArch=DonutArch, CakeHouse=CakeHouse, Gumball=Gumball, CookieRock=CookieRock)
if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; names = A[1].split(",") if len(A) > 1 else list(ALL)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in names: ALL[n]()
    build(A[0])
