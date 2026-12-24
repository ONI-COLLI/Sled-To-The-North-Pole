# Конфетная долина: постройки в рисованном стиле. Запуск как у paint_candy.py: -- Models/CandyPainted2 [Модель,Модель]
# SantaWorkshop: места внутри прежние (рычаг x 10.4 y 2, прилавок x -11.3, ящик x -9.6 y 2.6, проём |x| < 6 спереди).
# CandyGate: подвес на z 35, проезд |x| < 24. CandyHammer: построен от низа, точка подвеса на z = HAMMER_TOP.
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_candy import *
HAMMER_TOP = 34.8
GINGER = C(206, 134, 74); BERRY = C(226, 34, 58); GLASS = C(214, 240, 255)

def prism(poly, d, r=.12):
    """многоугольник (x, z), вытянутый по Y на d"""
    bm = bmesh.new(); a = [bm.verts.new((x, -d / 2, z)) for x, z in poly]; b = [bm.verts.new((x, d / 2, z)) for x, z in poly]; n = len(poly)
    bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if r: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, offset_type='OFFSET', segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
    return bm
def side(k): return np.where(np.abs(k.N[:, 0]) > .7, k.P[:, 1], k.P[:, 0])
def ginger(top, amp=1.5, step=1.9, seed=2, base=True):
    """пряничная стена: сверху стекает глазурь, снизу кремовый бортик, посередине дорожка из точек"""
    def f(k):
        h, z = side(k), k.P[:, 2]; crumbs(k, .8); d = z - (top - .5 - amp * drip(h / (step * 32) + .5, 32, seed)); k.shadow(sm(-.8, 0, d) * .5); k.over(CREAM, sm(-.07, .07, d)); k.glow(sm(.1, .3, d) * sm(.8, .4, d) * .5)
        if base:
            e = 1.5 + .35 * np.abs(np.sin(h * 1.6)) - z; k.shadow(sm(-.5, 0, e) * .4); k.over(C(255, 226, 234), sm(-.06, .06, e))
        q = np.hypot((h / 1.1 + .5) % 1 - .5, (z - (top - 3.6)) / 1.1); k.over(CREAM, sm(.22, .17, q))
    return f
def scales(cols, w, h):
    """чешуя из леденцовых кружков; k.L: x вдоль конька, |y| вниз по скату"""
    def f(k):
        u, v = k.L[:, 0] / w, np.abs(k.L[:, 1]) * 1.36 / h; r = np.floor(v); t = v - r
        arc = lambda q: .62 * np.sqrt(np.clip(1 - (2 * (((u + .5 * (q % 2)) % 1) - .5)) ** 2, 0, 1))
        a = arc(r - 1); up = t < a; own = np.where(up, r - 1, r); d = np.where(up, a - t, 9) * h; under = np.where(up, 9, t - a) * h
        i = np.floor(u + .5 * (own % 2)); c = np.mod(i + own * 2, len(cols)).astype(int); k.over(np.stack(cols)[c]); k.shadow(sm(.55, 0, under) * .55); k.glow(sm(.1, .22, d) * sm(.5, .3, d) * .8); k.shadow(sm(.09, 0, d) * .35)
        b = k.N[:, 2] < -.2; k.over(GINGER, b * 1.0)
    return f
def roof(L, half, drop, loc, cols, rot=0, wave=1.5, sag=.7, tw=2.0, th=2.0, thick=1.0, nx=24, ny=5):
    """двускатная крыша: конёк вдоль X, край волной; loc — верх конька"""
    z = lambda x, y: -drop * (1.1 * abs(y) / half - .1 * (y / half) ** 2) + sag * (2 * x / L) ** 2
    bm = bmesh.new(); Y = [half * j / ny for j in range(-ny, ny + 1)]; g = []
    for i in range(nx + 1):
        x = L * (i / nx - .5); g.append([bm.verts.new((x, y, z(x, y) - (wave * .5 if abs(abs(y) - half) < 1e-6 and i % 2 else 0))) for y in Y])
    for i in range(nx):
        for j in range(len(Y) - 1): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    r = bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add(cols[0], bm, loc, (0, 0, rot), kind="candy", fn=scales(cols, tw, th)); return z
def edge_rope(pts, r, col=CREAM, spr=True): add(col, tube(pts, r, 9, 5), kind="cream", fn=(lambda k: sprinkles(k, r * 1.5, RAINBOW, .12, .26, .6)) if spr else None)
def window(k):
    r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(C(255, 186, 70), sm(1.6, .2, r)); k.over(C(255, 246, 190), sm(1.1, .1, np.hypot(k.L[:, 0] + .3, k.L[:, 1] - .3))); k.over(CREAM, np.maximum(sm(.16, .1, np.abs(k.L[:, 0])), sm(.16, .1, np.abs(k.L[:, 1]))))
def round_window(c, q, s=1.0, col=HOT):
    add(C(255, 206, 100), lathe([(1.75, 0), (1.7, .5), (0, .75)], 20), c, (PI2, 0, q), s, fn=window, dens=1.2); add(CREAM, torus(1.85, .36, 20, 8), c, (0, 0, q), s, fn=stripes([(col, .45)], 1.45, 1))
GUM = lambda r, h: [(r * .9, 0), (r, h * .12), (r * .97, h * .35), (r * .84, h * .62), (r * .6, h * .85), (r * .3, h * .97), (0, h)]
def gum(c, r, h, col, n=12): add(col, lathe(GUM(r, h), n), c, kind="sugar", dens=.9)
def gift(c, s, col, rib, a=0.0, h=1.0):
    def f(k):
        k.over(rib, np.maximum(sm(.15, .12, np.abs(k.L[:, 0] / s)), sm(.15, .12, np.abs(k.L[:, 1] / s)))); d, q = dots(k, s * .42, .13, 9, 0, .7)
        k.over(CREAM, sm(.03, -.03, d) * sm(.17, .2, np.abs(k.L[:, 0] / s)) * sm(.17, .2, np.abs(k.L[:, 1] / s)))
    add(col, rbox(s, s, s * h, s * .09), (c[0], c[1], c[2] + s * h / 2), (0, 0, a), fn=f)
    for e in (-1, 1): add(rib, torus(s * .19, s * .075, 12, 6), (c[0] + e * s * .2 * math.cos(a), c[1] + e * s * .2 * math.sin(a), c[2] + s * h + s * .15), (0, 0, a))
    add(rib, ball(s * .11, 8, 5), (c[0], c[1], c[2] + s * h + s * .08))
def cane(pts, r, pitch=3.4, n=12, sub=5): add(CREAM, tube(pts, r, n, sub), fn=stripes([(RED, .40), (CREAM, .16), (HOT, .10)], pitch))
def man(c, s, a=0):
    """пряничный человечек"""
    p = []
    for x, z, r, a0, a1 in ((0, 2.75, .78, -.9, PI + .9), (-1.25, 1.75, .36, PI2, 3 * PI2), (-.62, .3, .42, PI2 + .5, 2 * PI + .3)): p += [(x + r * math.cos(a0 + (a1 - a0) * i / 6), z + r * math.sin(a0 + (a1 - a0) * i / 6)) for i in range(7)]
    p += [(-x, z) for x, z in p[:6:-1]]
    def f(k):
        x, z = k.L[:, 0], k.L[:, 2]; crumbs(k, .3); fr = k.L[:, 1] < 0
        for u, v, r, cc in ((-.27, 2.95, .1, CHOC), (.27, 2.95, .1, CHOC), (0, 1.75, .13, BERRY), (0, 1.25, .13, C(72, 190, 110))): k.over(cc, sm(r + .02, r - .02, np.hypot(x - u, z - v)) * fr)
        d = np.abs(np.hypot(x, z - 2.8) - .42); k.over(CREAM, sm(.07, .03, d) * (z < 2.66) * fr); k.over(CREAM, sm(.07, .03, np.abs(z - .45 - .07 * np.sin(x * 14))) * (np.abs(x) > .3) * fr)
    add(GINGER, prism(p, .5, .1), c, (0, 0, a), s, kind="cookie", fn=f, dens=1.5)

def SantaWorkshop():
    item("SantaWorkshop", note="Мастерская подарков")
    def floor_(k):
        x, y = k.P[:, 0], k.P[:, 1]
        for q in (x, y): k.over(C(176, 108, 52), sm(.22, .1, np.abs((q / 2.4 + .5) % 1 - .5) * 2.4) * .7)
        crumbs(k, .6)
    add(WAFER, rbox(29, 20, 1.6, .25), (0, .6, -.1), kind="cookie", fn=floor_); add(COOKIE, lathe([(6.6, -.4), (6.9, 0), (6.6, .4), (0, .5)], 28), (0, -11, 0), (0, 0, 0), (1, .55, 1), kind="cookie", fn=lambda k: crumbs(k, .5))
    w = ginger(11.4, 1.7)
    for s in (-1, 1): add(GINGER, rbox(1, 18, 11.6, .2), (s * 13.6, .8, 5.7), kind="cookie", fn=w); add(GINGER, rbox(6.4, 1, 11.6, .2), (s * 10.6, -8, 5.7), kind="cookie", fn=w)
    add(GINGER, rbox(28, 1, 11.6, .2), (0, 9.6, 5.7), kind="cookie", fn=w)
    for s in (-1, 1): add(GINGER, prism([(-9.2, 11), (9.2, 11), (9.2, 12.2), (0, 20.3), (-9.2, 12.2)], 1.12), (s * 13.6, .4, 0), (0, 0, PI2), kind="cookie", fn=lambda k: (crumbs(k, .8), k.over(CREAM, sm(.5, .42, np.abs(np.hypot(k.L[:, 0], (k.L[:, 2] - 15.2)) - 1.6)))))
    z = roof(33, 12, 11.2, (0, .4, 21.4), [HOT * .5 + PINK * .5, PINK, C(255, 206, 226)], 0, 1.5, .8, 2.2, 2.1)
    edge_rope([(x, .4, 21.6 + .8 * (x / 16.5) ** 2) for x in (-16.6, -8, 0, 8, 16.6)], .85)
    for x in (-13.2, -8.8, -4.4, 4.4, 13.2): gum((x, .4, 22.1 + .8 * (x / 16.5) ** 2), 1.0, 1.7, [MINT, LEMON, SKY, GRAPE, ORANGE][int(x + 14) // 5 % 5])
    for s in (-1, 1): edge_rope([(s * 16.6, y + .4, 21.4 + .5 + z(16.5, y) - .4) for y in (-12, -8, -4, 0, 4, 8, 12)], .7, CREAM, False)
    # проём: трости, балка, часы-пончик
    add(CREAM, rbox(15.6, 1.8, 2.0, .5, 2), (0, -8.7, 11.4), kind="cream", fn=lambda k: sprinkles(k, 1.5, RAINBOW, .12, .28, .65))
    for s in (-1, 1): cane([(s * 6.8, -9.8, 0), (s * 6.8, -9.8, 6), (s * 6.8, -9.8, 11.2)], .95, 3.0); gum((s * 6.8, -9.8, .3), 1.7, 1.2, HOT, 14); round_window((s * 10.5, -8.5, 6.2), 0, 1.15); [gum((s * 10.5 + d, -8.9, 2.6), .7, 1.1, c) for d, c in ((-1.6, LEMON), (0, MINT), (1.6, SKY))]; round_window((s * 14.1, 1, 6.2), s * PI2, 1.15, SKY)
    bm = lathe([(5.2, 0), (5.2, 4), (5.2, 8), (5.2, 12)], 28); bm.transform(Matrix.Translation(Vector((0, .4, 16.2))) @ Matrix.Rotation(PI2, 4, 'X'))
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, .4, 20.7), plane_no=(0, -.93, 1), clear_inner=True); add(DOUGH, bm, kind="cake", fn=lambda k: crumbs(k, .8))   # обрезано по скату
    def dial(k):
        x, y = k.L[:, 0], k.L[:, 1]; r = np.hypot(x, y)
        for i in range(12): a = PI * i / 6; k.over([BERRY, C(40, 170, 96)][i % 3 > 0], sm(.42 - .1 * (i % 3 > 0), .34 - .1 * (i % 3 > 0), np.hypot(x - 3.0 * math.sin(a), y - 3.0 * math.cos(a))))
        for a, L, q in ((.0, 2.3, .16), (1.05, 1.6, .22)): u = x * math.sin(a) + y * math.cos(a); v = x * math.cos(a) - y * math.sin(a); k.over(CHOC, sm(q + .04, q, np.abs(v)) * (u > -.3) * sm(L, L - .1, u))
        k.over(BERRY, sm(.42, .36, r))
    add(CREAM, lathe([(3.9, 0), (3.9, .3), (0, .5)], 30), (0, -11.7, 16.2), (PI2, 0, 0), kind="cream", fn=dial, dens=1.5)
    def glaze(k):
        b = k.W[:, 1]; f = np.abs(((b - .75 + .5) % 1) - .5); s = k.W[:, 0]; d = (.2 + .03 * np.sin(s * 2.3) + .02 * np.sin(s * 1.1 + 1) - f) * 9; k.shadow(sm(-.4, 0, d) * .5); k.over(PINK, sm(-.05, .05, d)); k.glow(sm(.06, .2, d) * sm(.7, .35, d) * .6); sprinkles(k, 1.5, RAINBOW, .1, .25, .8, sm(.4, .7, d))
    add(DOUGH, torus(4.75, 1.35, 36, 14), (0, -11.7, 16.2), kind="cream", fn=glaze, dens=1.2)
    for i in range(14): x = -15 + 30 * i / 13; add(RAINBOW[i % 6], ball(.5, 8, 6), (x, -11.75, 9.1 + .4 * (i % 2)), dens=.8)
    # труба-трость со сливками
    cane([(9, 4, 17.6), (9, 4, 21), (9, 4, 25)], 1.6, 4.6, 14); cream_rope(1.7, .9, 24.8, 26.2, 1.6, .75, .6, CREAM, None, 10, (9, 4)); mound(2.4, .8, CREAM, 3, False, (9, 4, 17.3))
    for x, y, c in ((14.4, 10.4, PINK), (-14.4, 10.4, CREAM), (15, -8.4, CREAM), (-15, -8.4, PINK)): mound(2.8, 1.3, c, int(x) % 5, False, (x, y, 0))
def SantaWorkshopIn():
    item("SantaWorkshopIn", note="Мастерская подарков: обстановка")
    # конвейер с подарками
    def belt(k): k.over(C(130, 74, 50), sm(.3, .2, np.abs((k.L[:, 0] / 1.5) % 1 - .5) * 1.5) * (k.N[:, 2] > .5))
    add(CHOC, rbox(16.4, 3, .7, .2), (-3, 5.2, 3), kind="choc", fn=belt)
    for y in (3.55, 6.85): cane([(-11.4, y, 3.1), (-3, y, 3.1), (5.4, y, 3.1)], .42, 1.6, 8, 3)
    for x in (-10, -3, 4): add(MINT, rbox(.9, 2.8, 2.4, .2), (x, 5.2, 1.7))
    for i, (x, c, r) in enumerate(((-9.4, BERRY, LEMON), (-6, SKY, CREAM), (-2.6, LEMON, HOT), (.8, C(80, 196, 120), RED), (4.0, GRAPE, LEMON))): gift((x, 5.2, 3.35), 1.8 + .3 * (i % 2), c, r, .15 * (i % 3 - 1))
    # автомат подарков с рычагом
    add(RED, lathe([(2.3, 0), (2.4, .4), (2.0, .9), (1.8, 3.2), (2.2, 3.7), (0, 3.8)], 20), (9.4, 5.4, .7)); add(GLASS, ball(2.4, 20, 12), (9.4, 5.4, 6.3), fn=gumballs(1.0, 7.2), dens=1.2); add(RED, lathe([(1.5, 0), (1.6, .3), (1.0, .8), (.35, 1), (.4, 1.4), (0, 1.6)], 16), (9.4, 5.4, 8.4))
    add(LEMON, lathe([(.9, 0), (.8, .3), (0, .35)], 16), (9.4, 3.55, 2.9), (PI2, 0, 0)); add(CHOC, tube([(10.8, 4.2, 3.2), (10.9, 3.2, 4), (10.9, 2.6, 5.4)], .2, 8, 4), kind="choc"); add(BERRY, ball(.55, 12, 8), (10.9, 2.5, 5.7))
    # прилавок
    add(WAFER, rbox(3.2, 8.4, .6, .15), (-11.3, -1, 3.35), kind="cookie", fn=lambda k: (k.over(C(176, 108, 52), sm(.16, .07, np.abs((k.P[:, 1] / 1.4 + .5) % 1 - .5) * 1.4) * .6), crumbs(k, .5)))
    for a in (-1.1, 1.1):
        for b in (-3.6, 3.6): cane([(-11.3 + a, -1 + b, .6), (-11.3 + a, -1 + b, 3.2)], .28, 1.1, 8, 3)
    man((-11.3, -3.7, 3.6), .85, .7)
    for x, y, s, c, r in ((18.2, -8, 3.0, BERRY, LEMON), (20.6, -5, 2.3, SKY, CREAM), (17.8, -4.6, 2.0, LEMON, HOT), (-18, -7.4, 2.8, C(80, 196, 120), RED), (-17.6, -3.8, 2.1, GRAPE, LEMON)): gift((x, y, -.1), s, c, r, x)
    lolly((14.6, -12, 0), 2.3, [HOT, CREAM, SKY, CREAM], .32, 5); lolly((-14.6, -12, 0), 2.3, [LEMON, CREAM, GRAPE, CREAM], .32, 5, 0, -1.4)

def gumballs(size, level, cols=None):
    """стеклянный шар: ниже level насыпаны жвачки"""
    cc = cols or [BERRY, HOT, LEMON, SKY, C(76, 200, 120), GRAPE, ORANGE, C(255, 250, 244)]
    def f(k):
        z = k.P[:, 2]; m = sm(level + .1 * size, level - .1 * size, z + .16 * size * np.sin(k.P[:, 0] * 2.2 / size) * np.cos(k.P[:, 1] * 2 / size)); k.over(C(150, 60, 120), m * .9)
        for s in (3, 6, 12, 1, 9):
            d, h = dots(k, size, .4, s, 0, 1); e = d / size; k.shadow(sm(.12, 0, e) * .5 * m); k.over(pick(cc, h), sm(.02, -.02, e) * m); k.glow(sm(-.18, -.32, e) * m)
        k.over(WHITE, sm(.12 * size, 0, np.abs(z - level - .2 * size)) * .35)
    return f

def CandyGate():
    item("CandyGate", note="Ворота с маятником")
    for s in (-1, 1):
        cane([(s * 27, 0, -4), (s * 27, 0, 10), (s * 27, 0, 22), (s * 27, 0, 34)], lambda t: 2.3 - .5 * t, 7, 16); mound(7.5, 4.4, PINK if s < 0 else MINT, 2 + s, True, (s * 27, 0, -3.4))
        lolly((s * 27, 0, 33.4), 5.2, [HOT, CREAM, GRAPE, CREAM] if s < 0 else [SKY, CREAM, MINT, CREAM], .34, 1.2, 0, 1.4 * s, 1.2)
        for q in (-1.9, 1.9): add(LEMON, torus(1.9, .5, 18, 8), (s * 27 + q * .95, -2.3, 29.6), (0, 0, 0), (1, 1, .72), kind="candy")
        add(LEMON, ball(.9, 12, 8), (s * 27, -2.5, 29.6))
    def roll(k):
        x, z, y = k.P[:, 0], k.P[:, 2], k.P[:, 1]; stripes([(CHOC, .3)], 3.4)(k); d = z - (34.9 - 1.1 * drip(x / 60 + .5, 30, 4)); d = np.where(np.abs(y) > .0, d, d); k.shadow(sm(-.6, 0, d) * .5); k.over(PINK, sm(-.07, .07, d)); k.glow(sm(.1, .25, d) * sm(.8, .4, d) * .6); sprinkles(k, 1.7, RAINBOW, .11, .27, .75, sm(.5, .9, d))
    add(WAFER, tube([(-28.4, 0, 35), (0, 0, 35), (28.4, 0, 35)], 1.75, 14, 10), kind="cookie", fn=roll, dens=1.1)
    for i, x in enumerate((-19, -14.2, -9.4, 9.4, 14.2, 19)): gum((x, 0, 36.4), 1.5, 2.4, [MINT, LEMON, HOT, GRAPE, SKY, ORANGE][i], 14)
    chip = lambda k: (crumbs(k, .5), (lambda d: (k.shadow(sm(.35, 0, d[0]) * .3), k.over(CHOC, sm(.06, -.06, d[0]))))(dots(k, 1.4, .2, 4, 0, .75)))
    for s in (-1, 1): add(COOKIE, lathe([(3.2, 0), (3.4, .4), (3.2, .9), (0, 1.15)], 26), (0, s * 1.5, 35), (-s * PI2, 0, 0), kind="cookie", fn=chip, dens=1.3)
    cream_rope(2.4, .9, 37.3, 39.6, 1.8, 1.0, .7, CREAM); cherry((0, 0, 40.6), 1.1)

def CandyHammer():
    item("CandyHammer", note="Леденец-молот"); T = HAMMER_TOP; c = T - 29
    cane([(0, 0, T), (0, 0, T - 12), (0, 0, T - 24.6)], .95, 3.2, 14, 8)
    P_ = [(0, -1), (.5, -.97), (.78, -.84), (.94, -.55), (1, -.15), (1, .15), (.94, .55), (.78, .84), (.5, .97), (0, 1)]
    add(HOT, lathe([(r * 5.5, z * 1.55) for r, z in P_], 40), (0, 0, c), (PI2, 0, 0), fn=swirl_disc([BERRY, CREAM, HOT, CREAM, GRAPE, CREAM], 1.5), dens=1.3)
    for s in (-1, 1): add(LEMON, torus(1.35, .42, 18, 8), (s * 1.6, 0, T - 23), (0, 0, 0), (1.15, 1.1, .8)); add(LEMON, tube([(0, -.9, T - 23), (s * 1.2, -1.1, T - 24.6), (s * 1.9, -1.0, T - 26.4)], .38, 8, 4))
    add(LEMON, ball(.95, 12, 8), (0, 0, T - 23), (0, 0, 0), (1, 1.35, 1)); add(LEMON, lathe([(1.5, -.35), (1.7, 0), (1.5, .35)], 16), (0, 0, T - .2))

def ChocoFountain():
    item("ChocoFountain", note="Шоколадный фонтан")
    milk = C(134, 74, 46)
    def flow(k):
        a = k.W[:, 1] * 2 * PI; s = noise(np.stack([np.cos(a) * 6, np.sin(a) * 6, k.P[:, 2] * .22], 1), 1.0, 4); k.over(milk, sm(.0, .5, s) * .8); k.over(C(196, 122, 80), sm(.35, .7, s) * .5)
    def pool(k): r = np.hypot(k.L[:, 0], k.L[:, 1]); a = np.arctan2(k.L[:, 1], k.L[:, 0]); w = np.sin(r * 2.2 + .5 * np.sin(a * 5)); k.over(milk, sm(.35, .9, w) * .8); k.over(C(196, 122, 80), sm(.8, 1, w) * .5)
    add(WAFER, lathe([(13, -.6), (13.6, 0), (13.4, 3.2), (12.4, 3.5), (12, 3.2)], 44), kind="cookie", fn=lambda k: (waffle(2.0)(k), crumbs(k, .6)))
    edge_rope([(12.9 * math.cos(2 * PI * i / 24), 12.9 * math.sin(2 * PI * i / 24), 3.5 + .15 * (i % 2)) for i in range(25)], 1.0); add(CHOC, lathe([(12.6, 0), (6, .15), (0, .2)], 40), (0, 0, 2.7), kind="choc", fn=pool)
    add(CREAM, tube([(0, 0, 2), (0, 0, 9), (0, 0, 21)], lambda t: 2.3 - .9 * t, 16, 5), fn=stripes([(HOT, .4), (CREAM, .2), (LEMON, .1)], 5))
    for q, (R_, z, z2, n, m, col) in enumerate(((8.8, 9.6, 2.8, 40, 8, COOKIE), (6.0, 15.4, 9.9, 34, 6, C(255, 190, 210)), (3.5, 20.4, 15.8, 28, 5, C(150, 224, 236)))):
        def bowl(k, z=z, R_=R_, m=m, q=q): a = np.arctan2(k.P[:, 1], k.P[:, 0]) / (2 * PI); crumbs(k, .7); d = k.P[:, 2] - (z + .1 - 1.5 * drip(a + q * .13, m * 3, q)); k.shadow(sm(-.5, 0, d) * .5); k.over(CHOC, sm(-.07, .07, d)); k.glow(sm(.12, .3, d) * sm(.8, .45, d) * .5)
        add(col, lathe([(1.2, z - 3.2), (R_ * .45, z - 2.8), (R_ * .8, z - 1.7), (R_, z - .3), (R_ + .15, z + .25), (R_ - .15, z + .55), (R_ * .6, z + .4), (0, z + .5)], n), kind="cream", fn=bowl)
        for i in range(m):                                               # струи с просветами
            a = 2 * PI * (i + .35 * q) / m; w = .3 * ((i * 5) % 3 - 1); c_, s_ = math.cos(a), math.sin(a); f = lambda r, h: (r * c_, r * s_, h)
            add(CHOC, tube([f(R_ - 1.6, z + .35), f(R_ - .1, z + .62), f(R_ + .75, z - .6), f(R_ + 1.0, (z + z2) / 2), f(R_ + 1.05, z2 - .4)], lambda t, w=w: 1.0 + w * .4 - .25 * math.sin(PI * min(1, t * 1.1)) + .35 * max(0, t - .85) / .15, 10, 4), kind="choc", fn=flow)
    add(CHOC, lathe([(3.0, 0), (2.6, 1.2), (1.7, 2.2), (.8, 2.8), (0, 3)], 22), (0, 0, 21.2), kind="choc", fn=flow)
    def berry(c, r, a=(0, 0, 0)):
        def f(k): d, h = dots(k, r * .5, .12, 5, .06, .9); k.over(LEMON, sm(.03, -.03, d)); k.over(C(255, 120, 110), sm(.55, .9, k.L[:, 2] / r) * .5)
        add(BERRY, lathe([(0, -1.35 * r), (.42 * r, -1.0 * r), (.82 * r, -.3 * r), (r, .3 * r), (.8 * r, .75 * r), (0, .9 * r)], 14), c, a, fn=f)
        add(C(84, 176, 84), lathe([(1.0 * r, .62 * r), (.45 * r, .98 * r), (0, 1.0 * r)], 14, lambda q, i: 1 if i else .55 + .55 * abs(math.cos(q * 7 * PI))), c, a, kind="matte")
    berry((0, 0, 25.5), 1.8, (PI, 0, 0))
    for i, (a, r, s) in enumerate(((.3, 15.6, 1.9), (.52, 15.2, 1.4), (2.5, 15.8, 2.1), (4.0, 15.4, 1.8), (5.2, 15.7, 2.0), (5.42, 15.6, 1.3))): berry((r * math.cos(a), r * math.sin(a), s * .75), s, (1.9, .3 * i, a + PI2))
    for a in (1.2, 3.3, 4.7): mound(3.0, 1.6, PINK if a > 2 else CREAM, int(a * 3), True, (15.2 * math.cos(a), 15.2 * math.sin(a), 0))
    for a, b in ((-.55, .16), (.35, -.2)): add(WAFER, lathe([(0, 0), (.8, .1), (.85, 9), (0, 9.1)], 12), (-2.8 + 5.4 * (a > 0), -.6, 20.5), (.12, a, 0), kind="cookie", fn=stripes([(CHOC, .3)], 2.4))

def GumMachine():
    item("GumMachine", note="Автомат с жвачкой")
    def body(k): z = k.P[:, 2]; k.over(CREAM, sm(.16, .1, np.abs(z - 3.2)) + sm(.16, .1, np.abs(z - 10.2))); d, h = dots(k, 2.6, .2, 5, 0, .8); k.over(HOT, sm(.06, -.06, d) * sm(3.9, 4.3, z) * sm(9.6, 9.2, z))
    add(BERRY, lathe([(7.4, 0), (7.8, .7), (7.4, 1.7), (5.9, 2.8), (5.5, 4), (5.4, 9), (5.9, 10), (6.9, 10.8), (6.9, 11.6), (5.6, 12.2), (0, 12.3)], 36), fn=body)
    add(GLASS, ball(8.6, 34, 20), (0, 0, 19.2), fn=gumballs(2.5, 23.4), dens=1.25); add(LEMON, torus(5.9, .55, 30, 8), (0, 0, 12.6), (PI2, 0, 0))
    add(BERRY, lathe([(5.6, -.4), (5.9, .3), (5.2, 1.3), (3.2, 2.5), (1.2, 3.1), (1.0, 3.8), (0, 3.9)], 30), (0, 0, 26.2), fn=lambda k: k.over(CREAM, sm(.2, .12, np.abs(k.L[:, 2] - .25)))); add(LEMON, ball(1.5, 16, 10), (0, 0, 31))
    # замок с ручкой, дверца, жвачки у ног
    add(CREAM, lathe([(2.0, 0), (2.1, .5), (1.8, .8), (0, .9)], 24), (0, -5.2, 7.6), (PI2, 0, 0), kind="matte", fn=lambda k: k.over(SKY, sm(.12, .06, np.abs(np.hypot(k.L[:, 0], k.L[:, 1]) - 1.45)))); add(LEMON, rbox(2.9, .7, .8, .25, 2), (0, -6.4, 7.6), (0, .6, 0)); add(LEMON, ball(.6, 12, 8), (0, -6.5, 7.6))
    add(CHOC, prism([(-1.7, 0), (1.7, 0), (1.7, 1.9), (1.0, 2.7), (-1.0, 2.7), (-1.7, 1.9)], 1.2, .15), (0, -5.6, 2.5), kind="choc"); add(CREAM, tube([(-2, -6.2, 2.3), (-2, -6.2, 4.4), (-1.1, -6.2, 5.5), (1.1, -6.2, 5.5), (2, -6.2, 4.4), (2, -6.2, 2.3)], .32, 8, 3), fn=stripes([(RED, .45)], 1.4))
    for x, y, r, c in ((1.4, -9.2, 1.3, SKY), (-2.6, -10.3, 1.5, LEMON), (4.2, -8.6, 1.1, HOT), (-6.4, -8.2, 1.7, C(76, 200, 120)), (8.4, -4.8, 1.6, GRAPE), (-9.2, 1.4, 1.4, ORANGE), (6.3, 8.0, 1.6, BERRY)): add(c, ball(r, 14, 8), (x, y, r - .1), dens=.9)
    for a, c in ((.4, PINK), (2.6, CREAM), (4.0, MINT)): mound(3.2, 1.4, c, int(a * 3), True, (8.2 * math.cos(a), 8.2 * math.sin(a), 0))

def GingerHouse():
    item("GingerHouse", note="Пряничный домик")
    w = ginger(9.0, 1.4, 1.7, 5)
    add(GINGER, rbox(12, 11, 9.4, .3), (0, 0, 4.4), kind="cookie", fn=w)
    def heart(k):
        x, z = k.P[:, 0] / 1.5, (k.P[:, 2] - 11.9) / 1.5; h = np.hypot(x, z * 1.12 - .75 * np.sqrt(np.abs(x))); crumbs(k, .8); m = (np.abs(k.N[:, 1]) > .7) * 1.0; k.over(CREAM, sm(1.42, 1.34, h) * m); k.over(BERRY, sm(1.04, .97, h) * m)
    add(GINGER, prism([(-6, 8.6), (6, 8.6), (6, 9.4), (0, 16.6), (-6, 9.4)], 10.8, .1), kind="cookie", fn=heart)
    z = roof(14.4, 8.2, 10.4, (0, 0, 17.8), [C(104, 206, 180), MINT, C(196, 244, 224)], PI2, 1.2, .5, 1.8, 1.8, .9, 18, 5)
    edge_rope([(0, y, 18.1 + .5 * (y / 7.2) ** 2) for y in (-7.3, -3.6, 0, 3.6, 7.3)], .65)
    for s in (-1, 1): edge_rope([(y, s * 7.3, 18.0 + z(7.2, y) - .25) for y in (-8.2, -5.4, -2.7, 0, 2.7, 5.4, 8.2)], .62, CREAM, False)
    gum((0, -7.2, 18.8), 1.0, 1.7, HOT, 14)
    def door(k):
        x, zz = k.L[:, 0], k.L[:, 2]; k.over(C(130, 74, 50), sm(.09, .04, np.abs((x / 1.0 + .5) % 1 - .5))); k.over(LEMON, sm(.3, .25, np.hypot(x - 1.0, zz - 2.8)))
    arch = [(-1.9, 0), (1.9, 0), (1.9, 3.6)] + [(1.9 * math.cos(PI * i / 8), 3.6 + 1.9 * math.sin(PI * i / 8)) for i in range(1, 8)] + [(-1.9, 3.6)]
    add(CHOC, prism(arch, .7, .1), (0, -5.6, .5), kind="choc", fn=door, dens=1.3); cane([(-2.3, -5.9, 0), (-2.3, -5.9, 3.8), (-1.7, -5.9, 5.7), (0, -5.9, 6.6), (1.7, -5.9, 5.7), (2.3, -5.9, 3.8), (2.3, -5.9, 0)], .42, 1.7, 10, 4)
    for s in (-1, 1): round_window((s * 4.2, -5.6, 4.6), 0, .72); round_window((s * 6.1, 0, 4.8), s * PI2, .95, SKY); cane([(s * 6.2, -5.9, -.5), (s * 6.2, -5.9, 5), (s * 6.2, -5.9, 8.8)], .6, 2.2)
    add(COOKIE, lathe([(3.4, -.4), (3.6, .1), (3.4, .5), (0, .6)], 22), (0, -7.6, 0), kind="cookie", fn=lambda k: crumbs(k, .5))
    add(BERRY, rbox(2.4, 2.4, 6.5, .3), (3.9, 2.8, 15.2), fn=lambda k: (lambda h: k.over(CREAM, sm(.12, .06, np.minimum(np.abs((k.P[:, 2] / 1.1) % 1 - .5) * 1.1, 9))))(0)); cream_rope(1.4, .7, 18.7, 19.8, 1.5, .7, .5, CREAM)
    for m_, v in ((ITEMS["GingerHouse"]["parts"][-1], (3.9, 2.8, 0)),): m_["bm"].transform(Matrix.Translation(Vector(v)))
    man((-5.6, -9.0, -.1), 1.15, .25); man((5.2, -9.6, -.1), .9, -.3)
    for i, (x, y, c) in enumerate(((7.6, -6.6, MINT), (8.6, -4.6, LEMON), (-8.0, -5.4, HOT), (-8.2, 3.4, GRAPE), (8.0, 4.2, ORANGE))): gum((x, y, -.1), 1.3 - .12 * i, 2.0 - .15 * i, c, 14)
    for x, y, c in ((-6.6, 6, PINK), (6.6, 6.2, CREAM), (-7.4, -1, CREAM)): mound(2.4, 1.2, c, int(x) % 5, False, (x, y, 0))

ALL2 = dict(SantaWorkshop=SantaWorkshop, SantaWorkshopIn=SantaWorkshopIn, CandyGate=CandyGate, CandyHammer=CandyHammer, ChocoFountain=ChocoFountain, GumMachine=GumMachine, GingerHouse=GingerHouse)
if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; names = A[1].split(",") if len(A) > 1 else list(ALL2)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in names: ALL2[n]()
    build(A[0])
