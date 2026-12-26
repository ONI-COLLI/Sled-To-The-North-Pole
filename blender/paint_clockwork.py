"""Рисованные вещи местности «Часовой завод»: шестерни, трубы, кубики, щелкунчик, пресс, катящаяся шестерня, ворота, игрушечный поезд, часовая башня.
sh blender/roadside_all.sh blender/paint_clockwork.py Models/BiomesPainted ПАПКА_ЛОГОВ Модель ...
Места и размеры — как у прежних моделей раздела Models.Wilds (их читают TrackGen, HazardGen, WonderGen). Перёд в -Y, низ на z = 0; RollGear — центр в нуле, ось вдоль Y."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_biomes import *
from paint_campkit import _h1
LAYOUT = {"GearArch": ["GearArch", "GearArchTop"], "ClockTower": ["ClockTower", "ClockTop"]}
COPPER, IVORY = C(208, 112, 76), C(252, 242, 220); TRED, TBLU, TYEL, TGRN = C(220, 62, 58), C(60, 130, 214), C(250, 194, 68), C(62, 158, 100); PATINA = C(98, 176, 160)

def metal(k):
    """латунь и медь: мягкие пятна, царапины, местами зелёный налёт"""
    n = fbm(k.P, .6, 4); k.shadow(sm(0, .7, n) * .4); k.over(lite(k.col), sm(0, -.6, n) * .4); s = noise(k.P, (.7, .7, 3.2), 8); k.over(lite(k.col), sm(.45, .7, s) * .35); k.over(PATINA, sm(.34, .55, fbm(k.P, .9, 11)) * .45)
def snowy(lo=.72): return lambda k: (lambda m: (k.over(SNOWB, sm(lo, lo + .08, m)), k.over(SNOWC, sm(lo + .1, lo + .26, m))))(k.N[:, 2] + .3 * fbm(k.P, .7, 6))
def ringgear(R, n, t, r0, h=None):
    """венец: n зубьев, толщина t, отверстие r0; плоскость XZ, ось Y"""
    h = h or R * .17; O = []
    for i in range(n):
        for f, rr in ((-.27, R - h), (-.15, R), (.15, R), (.27, R - h)): a = 2 * PI * (i + f) / n; O.append((rr * math.cos(a), rr * math.sin(a)))
    m = len(O); I = [(r0 * math.cos(math.atan2(z, x)), r0 * math.sin(math.atan2(z, x))) for x, z in O]; bm = bmesh.new(); V_ = [[bm.verts.new((x, y, z)) for x, z in L] for L, y in ((O, -t / 2), (O, t / 2), (I, t / 2), (I, -t / 2))]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        for i in range(m): j = (i + 1) % m; bm.faces.new((V_[a][i], V_[a][j], V_[b][j], V_[b][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def gear(c, R, n, t, rot=(0, 0, 0), col=BRASS, col2=COPPER, spokes=5, sn=.74, hub=True, dens=1.0):
    r0 = R * .62; h = R * .17
    def f(k): metal(k); r = np.hypot(k.L[:, 0], k.L[:, 2]) / R; fl = np.abs(k.NL[:, 1]) > .6; k.over(lite(k.col), sm(.93, .97, r) * fl * .6); k.shadow(line(r - .80, .035) * fl * .75); k.over(lite(k.col), line(r - .765, .02) * fl * .5); k.shadow(sm(.68, .62, r) * fl * .5); k.shadow(~fl * (r < .75) * .45); snowy(sn)(k)
    def g(k): metal(k); r = np.hypot(k.L[:, 0], k.L[:, 2]); snowy(sn)(k)
    with fr(c, rot):
        add(col, ringgear(R, n, t, r0, h), kind="matte0", fn=f, dens=dens)
        for i in range(spokes): a = 2 * PI * i / spokes + .3; add(col2, prism([(R * .12, -R * .085), (R * .66, -R * .055), (R * .66, R * .055), (R * .12, R * .085)], t * .56, .04 * R ** .5), (0, 0, 0), (0, -a, 0), kind="matte", fn=g, dens=dens)
        add(col2, lathe([(0, -t * .62), (R * .17, -t * .62), (R * .2, -t * .5), (R * .2, t * .5), (R * .17, t * .62), (0, t * .62)], 12), (0, 0, 0), (PI2, 0, 0), kind="matte", fn=g, dens=dens)
        if hub: add(col, lathe([(R * .1, t * .6), (R * .1, t * .78), (R * .05, t * .86), (0, t * .86)], 8), (0, 0, 0), (PI2, 0, 0), kind="candy", dens=.7)
        if R > 3: [add(col2, lathe([(R * .035, 0), (R * .03, R * .025), (0, R * .035)], 6), (R * .7 * math.cos(2 * PI * (i + .5) / 8), -t / 2, R * .7 * math.sin(2 * PI * (i + .5) / 8)), (PI2, 0, 0), kind="matte", dens=.6) for i in range(8)]
def clock(c, R, hands=(10.2, 2.0), dens=1.8):
    """циферблат лицом в -Y: латунный обод, метки, стрелки"""
    def f(k):
        x, z = k.L[:, 0] / R, k.L[:, 1] / R; r = np.hypot(x, z); a = np.arctan2(x, z) / (2 * PI) * 12; d = np.abs(a - np.round(a)); q = np.round(a).astype(int) % 3 == 0; k.over(C(255, 222, 160), sm(.55, 1.0, r) * .55); k.over(DARK, (d * 2 * PI / 12 * r < np.where(q, .042, .022)) * (r > np.where(q, .64, .72)) * (r < .86)); k.over(COPPER, line(r - .92, .025)); k.over(COPPER, line(r - .52, .02)); s = np.abs(np.arctan2(np.sin(6 * np.arctan2(z, x)), 1)); k.over(TRED, sm(.03, -.03, r - .30 - .12 * np.cos(np.arctan2(z, x) * 6)) * .35)
    with fr(c): add(IVORY, lathe([(R * 1.0, 0), (R, .25), (0, .3)], 30), (0, 0, 0), (PI2, 0, 0), kind="matte", fn=f, dens=dens); add(BRASS, torus(R * 1.05, R * .11, 32, 8), (0, -.2, 0), kind="candy", fn=metal, dens=.9)
    for i in range(12): a = PI * i / 6; add(COPPER, ball(R * .045, 6, 3, 0), (c[0] + R * 1.05 * math.sin(a), c[1] - .2 - R * .1, c[2] + R * 1.05 * math.cos(a)), (PI2, 0, 0), kind="candy", dens=.5)
    for h, L, w, y in ((hands[0], .5, .1, .42), (hands[1], .78, .07, .56)): a = 2 * PI * h / 12; add(TRED if L < .6 else C(60, 56, 84), prism([(-w * R * .5, -R * .14), (w * R * .5, -R * .14), (w * R * .7, R * L * .7), (0, R * L), (-w * R * .7, R * L * .7)], .12, 0), (c[0], c[1] - y, c[2]), (0, a, 0), kind="matte", dens=1.0)
    add(BRASS, lathe([(R * .11, 0), (R * .09, .2), (0, .26)], 10), (c[0], c[1] - .5, c[2]), (PI2, 0, 0), kind="candy", dens=.7)
def pipe(p, r, col, n=12, sub=3, dens=.9): add(col, tube(p, r, n, sub), kind="candy", fn=seq(metal, snowy(.8)), dens=dens)
def flange(c, r, col=IRON, rot=(0, 0, 0), h=.7, bolts=8):
    add(col, lathe([(r * .98, -h / 2), (r * 1.26, -h / 2), (r * 1.3, -h * .3), (r * 1.3, h * .3), (r * 1.26, h / 2), (r * .98, h / 2)], 14), c, rot, kind="matte", fn=lambda k: (iron_fn(k), k.over(lite(k.col), line(k.L[:, 2], .1) * .4)), dens=.8)
    M = Tm(c, rot)
    for i in range(bolts): a = 2 * PI * i / bolts; add(BRASS, lathe([(r * .09, 0), (r * .08, .12), (0, .15)], 6), M @ V((r * 1.14 * math.cos(a), r * 1.14 * math.sin(a), h / 2)), rot, kind="candy", dens=.5)
def valve(c, R, col=TRED): add(col, torus(R, R * .16, 18, 6), c, kind="candy", dens=.8); [bar((c[0] - R * math.cos(a), c[1], c[2] - R * math.sin(a)), (c[0] + R * math.cos(a), c[1], c[2] + R * math.sin(a)), R * .16, R * .16, col, lambda k: None, .03, .6, "candy") for a in (.4, .4 + PI2)]; add(BRASS, ball(R * .2, 8, 5), c, kind="candy", dens=.6)
def hazard(k, u, w=1.3): t = ((u + k.L[:, 2]) / w) % 1; k.over(C(66, 58, 80), sm(.5, .46, t) + sm(.96, 1.0, t))

def star(u, v, r):
    """пятиконечная звезда: расстояние до края"""
    a = np.arctan2(u, v) / (2 * PI) * 5; f = np.abs(a - np.round(a)) * 2 * PI / 5; h = np.hypot(u, v); x, y = h * np.cos(f), h * np.sin(f); bx_, by_ = r * .46 * math.cos(PI / 5), r * .46 * math.sin(PI / 5); L = math.hypot(bx_ - r, by_); return ((x - r) * by_ - y * (bx_ - r)) / L
def block(c, s, col, a=0, tilt=0, sym=0):
    """деревянный кубик: цветная рамка, светлое поле, рисунок"""
    def f(k):
        x, y, z = k.L.T / s; N = np.abs(k.NL); u = np.where(N[:, 0] > .6, y, x); v = np.where(N[:, 2] > .6, y, z); c0 = k.col.copy(); m = np.maximum(np.abs(u), np.abs(v)); k.over(IVORY, sm(.375, .36, m)); k.shadow(line(m - .385, .03) * .5); k.over(lite(c0), line(m - .455, .03) * .5); g = noise(k.P, (1.2, 1.2, .3), 5); k.shadow(sm(.3, .7, g) * .2); w = np.where(N[:, 0] > .6, 1, 0) + np.where(N[:, 2] > .6, 2, 0) + sym
        d = np.full(len(u), 9., np.float32); d = np.where(w % 3 == 0, star(u, v + .02, .30), d); hr = np.hypot(np.abs(u) - .115, v - .08) - .135; tri = np.maximum(np.abs(u) * .78 + (-v) * .62 - .185, v - .08); d = np.where(w % 3 == 1, np.minimum(hr, tri), d); ang = np.arctan2(v, u); rr = np.hypot(u, v); arm = np.abs(((ang / (2 * PI) * 6) % 1) - .5) * 2; d = np.where(w % 3 == 2, np.where(rr < .28, np.minimum((1 - arm) * rr * .52 - .028, np.hypot(rr - .19, (1 - arm) * rr * .52) - .055), 1), d)
        k.over(c0, sm(.012, -.012, d)); k.over(lite(c0), sm(.25, -.3, v) * sm(.0, -.02, d) * .3); snowy(.86)(k); k.over(WOODL, sm(.488, .5, np.sort(np.abs(k.L / s), axis=1)[:, 1]) * sm(.0, .4, noise(k.P, 1.4, 9)) * .8)
    bx(col, (s, s, s), (c[0], c[1], c[2] + s / 2), (tilt, 0, a), .07 * s, f, "candy", 1.2)

# ================================================================ вещи у дороги
def GearStack():
    item("GearStack", 1024, note="Груда шестерней", smooth=35); gear((0, 0, 4.4), 7.2, 18, 1.8, (.12, 0, .1), BRASS, COPPER, 6); gear((8.6, -1.5, 2.8), 4.7, 13, 1.6, (-.3, 0, -.3), COPPER, BRASS, 5); gear((-5.4, -4.2, .8), 3.4, 11, 1.2, (PI2 - .14, 0, 0), STEEL, IRON, 4, .9); gear((-9.2, 1.2, 1.0), 2.5, 10, .9, (.5, .3, .5), COPPER, BRASS, 4)
    log((4.2, -4.6, .5), (9.2, -5.6, .7), .32, STEEL, 8, iron_fn, kind="matte"); foot([(-3.6, 2.4, 6.2, 2.0), (5.0, 2.8, 6.0, 1.9), (11.6, .4, 3.0, 1.2), (2.0, -3.4, 3.8, .9), (-9.4, -.6, 3.2, 1.0)], 3)
def PipeStack():
    item("PipeStack", 1024, note="Трубы с паром")
    for x, y, h, r, c in ((0, 0, 17, 1.7, COPPER), (4.4, 1, 11.5, 1.3, STEEL), (-4, .8, 9, 1.1, BRASS)):
        pipe([(x, y, -.4), (x, y, h * .5), (x, y, h)], r, c, 16, 1); [flange((x, y, z), r) for z in (.7, h * .5, h - .9)]; add(c, lathe([(r * .9, 0), (r * 1.5, .9), (r * 1.55, 1.3), (r * 1.32, 1.35), (r * 1.1, .8), (r * .8, .1), (0, 0)], 16), (x, y, h), kind="candy", fn=lambda k: (metal(k), k.over(C(60, 48, 70), sm(r * 1.25, r * .9, np.hypot(k.L[:, 0], k.L[:, 1])) * (k.NL[:, 2] > .1) * .85), snowy(.86)(k)))
    pipe([(0, -1, 5), (0, -2.9, 5), (2.2, -3.3, 5), (4.4, -2.9, 5), (4.4, 0, 5)], .72, COPPER, 10, 4); flange((2.2, -3.3, 5), .72, IRON, (0, PI2, 0), .5, 0); rod((2.2, -3.4, 5), (2.2, -4.6, 5), .22, IRON, 7); valve((2.2, -4.5, 5), 1.25); pipe([(-4, .8, 3), (-4, 3.0, 3), (0, 3.4, 3.2), (4.4, 3.4, 3), (4.4, 1, 3)], .55, BRASS, 9, 4)
    clock((-4, -.45, 6), 1.5, (10.5, 1.8), 1.4); foot([(-4.0, -2.2, 3.6, 1.1), (3.2, -2.4, 3.8, 1.0), (5.4, 2.6, 2.8, 1.1), (-4.6, 3.0, 3.0, 1.1), (.8, 4.6, 4.0, 1.3)], 4); icicles(-.9, 1.4, -1.1, 4.4, 3, 4, 0, .4, 1.0)
def BlockTower():
    item("BlockTower", 1024, note="Кубики великана"); block((0, 0, -.3), 5, TRED, .2); block((5.4, .8, -.3), 4.2, TBLU, -.3, 0, 1); block((1.8, .2, 4.65), 4.2, TYEL, .5, 0, 2); block((1.2, 0, 8.8), 3.4, TGRN, -.1, 0, 1); block((-4.9, -2.5, -.1), 3.2, C(150, 96, 208), .9, .5)
    puff((1.2, 0, 12.1), 1.75, .75, 13); puff((5.9, .9, 3.8), 1.5, .5, 11); foot([(-3.0, 2.6, 4.2, 1.3), (4.0, -2.8, 4.0, 1.1), (6.2, 2.4, 2.6, 1.0), (-5.0, -.4, 2.4, .9), (-1.2, -3.6, 3.0, .8)], 5)
def Nutcracker():
    item("Nutcracker", 1024, note="Щелкунчик"); SKIN = C(250, 206, 168); BLK = C(62, 54, 78); Gp = lambda k: None
    add(TGRN, lathe([(0, 0), (3.5, 0), (3.65, .25), (3.55, 1.0), (3.35, 1.25), (0, 1.25)], 20), (0, 0, 0), kind="candy", fn=lambda k: (k.over(TYEL, line(k.L[:, 2] - .62, .22) * (np.abs(k.NL[:, 2]) < .5)), k.over(SNOWC, sm(.3, .36, fbm(k.P, .6, 4) + .1) * (k.N[:, 2] > .6))))
    for s in (-1, 1):
        add(BLK, lathe([(1.0, 0), (1.05, .2), (.92, 1.4), (1.02, 2.5), (1.08, 2.7), (.95, 2.72)], 13), (s * 1.12, 0, 1.2), kind="candy", fn=lambda k: k.over(TYEL, line(k.L[:, 2] - 2.55, .2))); add(BLK, ball(1, 12, 7), (s * 1.12, -.62, 1.75), scale=(1.02, 1.5, .7), kind="candy"); add(IVORY, lathe([(.9, 0), (.98, 1.2), (1.05, 3.0)], 13), (s * 1.12, 0, 3.7), kind="matte", fn=lambda k: k.over(TRED, line(np.arctan2(k.L[:, 1], k.L[:, 0]) + (0 if s > 0 else PI), .22)))
        add(TRED, tube([(s * 2.45, 0, 11.0), (s * 3.0, -.1, 9.2), (s * 3.1, -.3, 7.5)], lambda t: .78 - .1 * t, 11, 2), kind="candy", fn=lambda k: k.over(TYEL, line(k.P[:, 2] - 7.9, .3))); add(IVORY, ball(.68, 11, 7), (s * 3.12, -.35, 6.95), kind="candy"); add(TYEL, lathe([(0, .8), (.7, .72), (1.2, .4), (1.32, .1), (1.2, -.08), (.4, -.05)], 14), (s * 2.45, 0, 10.9), kind="candy", fn=lambda k: k.shadow(line(np.hypot(k.L[:, 0], k.L[:, 1]) - .85, .1) * .5))
        [add(TYEL, tube([(s * 2.45 + 1.15 * math.cos(a), 1.15 * math.sin(a), 11.0), (s * 2.45 + 1.25 * math.cos(a), 1.25 * math.sin(a), 10.3)], .12, 5, 1), kind="candy", dens=.5) for a in [i * .7 for i in range(9)]]
    def coat(k):
        x, z = k.L[:, 0], k.L[:, 2]; fr_ = k.NL[:, 1] < -.1; k.over(TYEL, line(x, .16) * fr_ * .9)
        for h in (2.4, 3.3, 4.2): k.over(TYEL, line(z - h + .12 * np.abs(x), .17) * (np.abs(x) < 1.35) * fr_)
        k.over(BLK, sm(.36, .32, np.abs(z - 1.15))); k.over(TYEL, line(z - .15, .22))
    add(TRED, lathe([(2.05, 0), (2.15, .3), (1.98, 1.2), (2.2, 3.0), (2.35, 4.4), (1.95, 5.2), (1.0, 5.45), (0, 5.45)], 20), (0, 0, 6.2), kind="candy", fn=coat, dens=1.3); bx(TYEL, (1.15, .45, .95), (0, -2.05, 7.35), r=.08, fn=lambda k: k.over(BLK, (np.maximum(np.abs(k.L[:, 0]) / .35, np.abs(k.L[:, 2]) / .27) < 1) * 1.0), kind="candy"); [add(TYEL, ball(.26, 8, 5), (s * 1.3, -1.9, 6.2 + h), kind="candy", dens=.7) for s in (-1, 1) for h in (2.3, 3.2, 4.1)]
    def face(k):
        x, z = k.L[:, 0], k.L[:, 2]; f = k.NL[:, 1] < 0; ax = np.abs(x); k.over(C(244, 138, 120), sm(.42, .1, np.hypot(ax - .98, z - 1.35)) * f * .8); k.over(WHITE, sm(.03, -.03, np.hypot((ax - .58) / 1.0, (z - 2.0) / 1.25) - .29) * f); k.over(C(56, 110, 190), sm(.03, -.03, np.hypot(ax - .56, z - 1.96) - .19) * f); k.over(BLK, sm(.02, -.02, np.hypot(ax - .56, z - 1.96) - .11) * f); k.over(BLK, line(z - 2.52 + .25 * (ax - .6) ** 2 * 2 - .1 * ax, .13) * (ax > .2) * (ax < 1.05) * f)
    add(SKIN, lathe([(1.0, 0), (1.68, .5), (1.8, 1.4), (1.76, 2.3), (1.55, 2.8), (0, 2.8)], 18), (0, 0, 11.5), kind="candy", fn=face, dens=1.6)
    bx(IVORY, (1.7, .4, .8), (0, -1.68, 12.1), r=.06, fn=lambda k: (k.over(BLK, line((k.L[:, 0] / .42 + .5) % 1 - .5, .1)), k.over(BLK, line(k.L[:, 2], .06))), kind="candy", dens=1.3)
    add(WHITE, lathe([(0, -1.5), (.5, -1.2), (1.15, -.4), (1.3, .2), (.9, .4), (0, .35)], 12), (0, -1.15, 11.75), (.0, 0, 0), (1.0, .62, 1), kind="cream", fn=lambda k: k.shadow(line((np.arctan2(k.L[:, 1], k.L[:, 0]) * 3 + .4 * np.sin(k.L[:, 2] * 4)) % 1 - .5, .16) * .4)); add(SKIN, ball(.33, 9, 6), (0, -1.86, 13.05), kind="candy"); [add(BLK, tube([(0, -1.86, 12.72), (s * .65, -1.95, 12.72), (s * 1.15, -1.7, 13.0), (s * 1.3, -1.5, 13.35)], lambda t: .19 * (1 - .75 * t), 7, 3), kind="candy", dens=.7) for s in (-1, 1)]; [add(WHITE, ball(.6, 9, 6), (s * 1.55, .1, 12.5), scale=(.7, 1.1, 1.3), kind="cream", dens=.7) for s in (-1, 1)]
    add(BLK, lathe([(1.7, 0), (1.95, .05), (1.95, .4), (1.78, .5), (2.05, 2.9), (2.12, 3.15), (1.9, 3.25), (0, 3.25)], 20), (0, 0, 14.0), kind="candy", fn=lambda k: (k.over(TYEL, line(k.L[:, 2] - .24, .24)), k.over(TYEL, line(k.L[:, 2] - 3.02, .2)), k.over(TYEL, sm(.03, -.03, star(k.L[:, 0], k.L[:, 2] - 1.75, .85)) * (k.L[:, 1] < 0)))); add(TRED, tube([(0, -1.7, 16.3), (0, -2.1, 17.4), (0, -1.9, 18.5), (0, -1.4, 19.2)], lambda t: .16 + .42 * math.sin(PI * min(1, t * .9 + .1)), 9, 3), kind="felt", fn=lambda k: k.shadow(line((k.W[:, 1] * 6 + k.W[:, 0] * .8) % 1 - .5, .2) * .4)); puff((.1, .3, 17.2), 1.6, .55, 12); [puff((s * 2.5, 0, 11.6), .75, .3, 9) for s in (-1, 1)]; foot([(-2.8, 2.0, 3.0, .9), (3.0, 1.8, 3.0, .9), (2.6, -2.6, 2.6, .6), (-3.2, -1.8, 2.4, .6)], 2)

# ================================================================ опасности
def PressFrame():
    item("PressFrame", 2048, note="Станина пресса")
    for s in (-1, 1):
        x = s * 11.4
        def post(k): iron_fn(k); z = k.L[:, 2]; e = np.maximum(np.abs(k.L[:, 0]) / 1.5, np.abs(k.L[:, 1]) / 3); k.over(lite(k.col), sm(.9, .97, np.where(np.abs(k.NL[:, 1]) > .6, np.abs(k.L[:, 0]) / 1.5, np.abs(k.L[:, 1]) / 3)) * .35); b = (z < -3.4) & (z > -9.6); k.over(TYEL, b * 1.0); t = ((np.where(np.abs(k.NL[:, 1]) > .6, k.L[:, 0], k.L[:, 1]) + z) / 1.7) % 1; k.over(C(66, 58, 80), b * (sm(.5, .46, t) + sm(.97, 1, t))); k.shadow(line(z + 3.4, .15) * .8); k.over(RUST, b * sm(.3, .5, fbm(k.P, .9, 6)) * .5)
        bx(IRON, (3.0, 6.0, 21), (x, 0, 10), r=.25, fn=post, kind="matte"); bx(IRON, (4.2, 7.2, 1.0), (x, 0, .3), r=.18, fn=seq(iron_fn, snowy(.7)), kind="matte"); log((s * 9.5, 0, .5), (s * 9.5, 0, 20), .45, STEEL, 11, iron_fn, kind="matte"); [add(BRASS, lathe([(.32, 0), (.28, .16), (0, .22)], 7), (x + e, -3.0, z), (PI2, 0, 0), kind="candy", dens=.6) for z in (8, 11, 14, 17) for e in (-.9, .9)]; flange((s * 9.5, 0, 18.4), .5, BRASS, h=.7, bolts=0)
        add(C(82, 74, 100), prism([(0, 0), (4.4, 0), (0, 4.6)], .9, .1), (x - s * 1.4, 0, 19.6), (0, PI if s > 0 else PI, 0) if s > 0 else (PI, 0, 0), kind="matte", fn=iron_fn); foot([(x + s * 1.8, -3.6, 2.8, 1.2), (x + s * 2.2, 2.6, 3.0, 1.4)], 3 + s); solid(x, 0, 10, 3.2, 6.2, 21)
    def beam(k): x, z = k.L[:, 0], k.L[:, 2]; f = np.abs(k.NL[:, 1]) > .6; n = fbm(k.P, .5, 4); k.shadow(sm(0, .7, n) * .3); k.over(lite(k.col), sm(1.6, 1.9, z) * .4); k.over(IVORY, f * line(np.abs(z) - 1.35, .16)); k.over(RUST, sm(.32, .5, fbm(k.P, .8, 9)) * .6)
    bx(TRED, (27, 7, 4), (0, 0, 21.4), r=.3, fn=beam, kind="candy"); add(COPPER, lathe([(2.6, -.1), (2.6, .3), (2.35, .5), (2.35, 3.6), (2.7, 3.8), (2.75, 4.6), (1.7, 5.3), (0, 5.5)], 18), (0, 0, 23.2), kind="candy", fn=lambda k: (metal(k), k.over(BRASS, sm(3.65, 3.75, k.L[:, 2])), snowy(.9)(k))); [gear((s * 7, -3.95, 21.4), 2.3, 12, .7, (0, .1, 0), BRASS, COPPER, 5) for s in (-1, 1)]; G(ball(.85, 12, 7), (0, -3.7, 21.4), tag="Ember"); add(IRON, torus(1.0, .24, 16, 6), (0, -3.6, 21.4), kind="matte", dens=.8)
    for s in (-1, 1): pipe([(s * 2.0, 0, 25.0), (s * 4.2, 0, 25.6), (s * 5.6, 0, 24.6), (s * 5.8, 0, 23.0)], .42, BRASS, 8, 3); quilt(*((6.6, 13.3) if s > 0 else (-13.3, -6.6)), -3.2, 3.2, 23.4, .8, 4 + s)
    icicles(-13, 13, -3.4, 19.5, 11, 5, 0, .4, 1.3); solid(0, 0, 21.4, 27, 7, 4)
def PressHead():
    item("PressHead", 1024, note="Боёк пресса")
    def st(k): iron_fn(k); z, x = k.L[:, 2], np.where(np.abs(k.NL[:, 0]) > .6, k.L[:, 1], k.L[:, 0]); b = (np.abs(z + .1) < .62) & (np.abs(k.NL[:, 2]) < .5); k.over(TYEL, b * 1.0); t = ((x + z) / 1.9) % 1; k.over(C(66, 58, 80), b * (sm(.5, .47, t) + sm(.97, 1, t))); k.over(lite(k.col), line(z - 1.2, .12) * .4); k.shadow(line(np.abs(z + .1) - .66, .1) * .7)
    bx(STEEL, (17.7, 6.7, 3.0), (0, 0, 1.75), r=.28, fn=st, kind="matte", dens=1.1); bx(IRON, (16.6, 5.8, .6), (0, 0, .3), r=.12, fn=lambda k: (iron_fn(k), k.over(lite(k.col), sm(.1, .4, noise(k.P, 1.1, 5)) * .4)), kind="matte"); bx(IRON, (6.4, 4.6, .9), (0, 0, 3.6), r=.15, fn=iron_fn, kind="matte"); log((0, 0, 3.8), (0, 0, 20), 1.3, STEEL, 16, lambda k: (iron_fn(k), k.over(WHITE, line(np.arctan2(k.L[:, 1], k.L[:, 0]) + 2.0, .22) * .45), k.over(BRASS, line(k.P[:, 2] - 6.0, .35))), kind="matte"); flange((0, 0, 4.4), 1.4, BRASS, h=.8)
    for s in (-1, 1): add(BRASS, lathe([(1.1, 0), (1.15, .2), (.95, .4), (.95, 1.3), (.7, 1.6), (0, 1.6)], 12), (s * 7.0, 0, 3.2), kind="candy", fn=metal); [add(BRASS, lathe([(.3, 0), (.26, .15), (0, .2)], 7), (s * x, y, 3.24), kind="candy", dens=.6) for x in (4.6, 8.0) for y in (-2.5, 2.5)]
def RollGear():
    item("RollGear", 1024, note="Шестерня, катится через дорогу", smooth=35); gear((0, 0, 0), 5, 16, 3.0, (0, 0, 0), BRASS, COPPER, 6, 2.0, True, 1.2)
    for s in (-1, 1): add(COPPER, torus(3.62, .3, 28, 6), (0, s * 1.5, 0), kind="candy", fn=metal); [add(IRON, lathe([(.34, 0), (.3, .2), (0, .3)], 7), (3.62 * math.cos(PI * i / 4), s * 1.72, 3.62 * math.sin(PI * i / 4)), (-s * PI2, 0, 0), kind="matte", dens=.6) for i in range(8)]

# ================================================================ ворота
def GearArch():
    item("GearArch", 2048, note="Ворота-шестерни: башни", smooth=35); B = brickfn(2.7, 1.3, 0); BB = seq(B, lambda k: (k.over(SNOWB, sm(.4, .5, fbm(k.P, .35, 7)) * .0), k.over(SNOWB, sm(.6, .8, k.N[:, 2]))))
    for s in (-1, 1):
        x = s * 43
        for i in range(5): w = 8.6 - i * .25; bx(BRICK, (w, w, 7.2), (x, 0, 3 + i * 7.4), r=.14, fn=BB, kind="matte"); bx(IRON, (w + .7, w + .7, .9), (x, 0, 6.8 + i * 7.4), r=.12, fn=seq(iron_fn, snowy(.7)), kind="matte"); [add(BRASS, lathe([(.24, 0), (.2, .14), (0, .18)], 6), (x + e, -(w + .7) / 2, 6.8 + i * 7.4), (PI2, 0, 0), kind="candy", dens=.5) for e in (-3.2, 3.2)]
        bx(STONE, (10.4, 10.4, 1.8), (x, 0, .2), r=.2, fn=stoneslab(2.6, .7), kind="matte"); gear((x - s * .5, -5.4, 14), 6, 16, 1.2, (0, s * .1, 0), BRASS, COPPER, 5); gear((x - s * 3.2, -5.2, 22.6), 3.6, 11, 1.0, (0, .2, 0), COPPER, BRASS, 4); gear((x + s * 1.9, -5.2, 27.0), 2.5, 9, .9, (0, .1, 0), STEEL, IRON, 4)
        pipe([(x + s * 5.6, 0, -.3), (x + s * 5.6, 0, 15), (x + s * 5.6, 0, 30)], 1.0, COPPER, 12, 1); [flange((x + s * 5.6, 0, z), 1.0, IRON, h=.7, bolts=6) for z in (1.2, 11, 21, 29.2)]; add(COPPER, lathe([(.9, 0), (1.6, .8), (1.65, 1.2), (1.4, 1.25), (.8, .3), (0, .2)], 12), (x + s * 5.6, 0, 30), kind="candy", fn=seq(metal, snowy(.86))); pipe([(x + s * 5.6, 0, 8), (x + s * 5.6, -4.6, 8), (x + s * 2, -5.2, 8.0), (x + s * 1.0, -4.4, 6.0)], .55, BRASS, 9, 4); valve((x + s * 5.4, -5.3, 8.4), 1.0)
        G(rbox(1.7, .3, 2.6, .05), (x, -4.05, 31.6)); bx(IRON, (2.3, .4, .4), (x, -4.15, 33.0), r=.06, fn=iron_fn, kind="matte"); bx(IRON, (2.3, .4, .4), (x, -4.15, 30.2), r=.06, fn=iron_fn, kind="matte"); [bx(IRON, (.3, .4, 3), (x + e, -4.15, 31.6), r=.05, fn=iron_fn, kind="matte") for e in (-1, 0, 1)]
        quilt(x - 4.2, x + 4.2, -4.2, 4.2, 37.2, 1.3, 3 + s, None, 1.6); lantern((x - s * 5.6, -3, 28.6), 1.5, .6); bar((x - s * 3.8, -3, 31.6), (x - s * 6.2, -3, 31.6), .4, .4, IRON, iron_fn, .05, .8, "matte"); foot([(x - s * 5.0, -4.4, 3.4, 1.1), (x + s * 3.0, -6.6, 5.0, 1.6), (x + s * 7.4, 2.4, 4.4, 1.7), (x - s * .5, 6.8, 5.4, 1.8)], 3 + s); solid(x, 0, 18, 8.8, 8.8, 38); solid(x + s * 5.6, 0, 15, 2.4, 2.4, 31)
def GearArchTop():
    item("GearArchTop", 2048, note="Ворота-шестерни: ферма и часы", smooth=35)
    for y in (-2.4, 2.4): [bx(IRON, (79, .95, 1.4), (0, y, z), r=.12, fn=seq(iron_fn, lambda k: (k.over(TYEL, (np.abs(k.P[:, 0]) > 30) * (np.abs(k.NL[:, 1]) > .6) * 0)), snowy(.7)), kind="matte") for z in (32, 38)]; [bar((-39 + i * 6, y, 32.4 if i % 2 else 37.6), (-33 + i * 6, y, 37.6 if i % 2 else 32.4), .7, .4, STEEL, iron_fn, .05, .8, "matte") for i in range(13)]; [add(BRASS, lathe([(.42, 0), (.36, .2), (0, .28)], 7), (-39 + i * 6, y + (.48 if y > 0 else -.48), 32 if i % 2 else 38), (-PI2 if y > 0 else PI2, 0, 0), kind="candy", dens=.6) for i in range(14)]
    [bx(IRON, (.7, 4.2, .7), (-36 + i * 12, 0, z), r=.08, fn=iron_fn, kind="matte") for i in range(7) for z in (32, 38)]; pipe([(-38, 0, 35), (-10, 0, 35.2), (0, 0, 35), (10, 0, 34.8), (38, 0, 35)], .7, COPPER, 9, 2)
    gear((0, -3.6, 37), 8.7, 24, 1.6, (0, 0, 0), BRASS, COPPER, 8, .7); clock((0, -4.7, 37), 4.6, (10.2, 1.9)); [gear((s * 12.5, -3.4, 36), 4.7, 14, 1.2, (0, .13, 0), COPPER, BRASS, 5, .7) for s in (-1, 1)]; [gear((s * 19.2, -3.3, 34.4), 2.9, 11, 1.0, (0, .1, 0), STEEL, IRON, 4, .7) for s in (-1, 1)]
    for s in (-1, 1): quilt(*((10, 38) if s > 0 else (-38, -10)), -2.9, 2.9, 38.65, .9, 5 + s, None, 2.4); [icicles(s * 24 - 12, s * 24 + 12, y, 31.4, 10, 7 + s, 0, .5, 1.7) for y in (-2.4,)]; [lantern((s * x, -2.6, 28.8), 1.5, 1.0) for x in (9, 26)]
    solid(0, 0, 35, 84, 6, 7)

# ================================================================ игрушечный поезд
def wheel(c, r, col=TYEL, col2=TRED, side=-1):
    def f(k): q = np.hypot(k.L[:, 0], k.L[:, 1]) / r; a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * 8; out = np.abs(k.NL[:, 2]) > .5; k.over(col2, out * sm(.76, .73, q)); k.over(col, out * sm(.76, .73, q) * sm(.24, .2, np.abs(a - np.round(a))) * 1.0); k.over(col, out * sm(.3, .27, q)); k.over(IVORY, out * line(q - .87, .05)); k.shadow(out * line(q - .75, .04) * .7)
    add(col, lathe([(0, -.5), (r * .74, -.5), (r * .78, -.6), (r * 1.0, -.6), (r * 1.05, -.45), (r * 1.05, .4), (r, .5), (0, .5)], 20), c, (PI2, 0, 0), kind="candy", fn=f, dens=1.2); add(TBLU, lathe([(r * .16, .45), (r * .15, .8), (0, .95)], 9), c, (PI2 if side < 0 else -PI2, 0, 0), kind="candy", dens=.7)
def ToyTrain():
    item("ToyTrain", 2048, note="Игрушечный поезд")
    for i in range(14): bx(WOODD, (1.4, 8.2, .55), (-19 + i * 2.9, .1 * (-1) ** i, .25), (0, 0, .02 * (-1) ** i), .08, seq(boards(9, 1, 0), snowy(.75)), dens=.7)
    [bx(STEEL, (40, .55, .55), (0, y, .75), r=.08, fn=seq(iron_fn, snowy(.8)), kind="matte", dens=.7) for y in (-2.6, 2.6)]
    trim = lambda c2, w, h: (lambda k: (lambda u, z: (k.over(c2, (np.abs(k.NL[:, 2]) < .5) * line(np.maximum(np.abs(u) - w, np.abs(z) - h), .13)), k.shadow(sm(.3, .7, noise(k.P, (.4, .4, 1.6), 6)) * .2)))(np.where(np.abs(k.NL[:, 1]) > .5, k.L[:, 0], k.L[:, 1] * w / 2.4), k.L[:, 2]))
    bx(TBLU, (15.4, 6, 1.5), (-9.2, 0, 4), r=.2, fn=trim(TYEL, 7.1, .42), kind="candy")
    def boil(k): x = k.P[:, 0]; k.over(TYEL, sm(.5, .44, np.abs(((x + 13.4) / 3.3 + .5) % 1 - .5) * 3.3)); k.over(IVORY, line(np.abs(k.P[:, 2] - 7.4) - .0, .16) * (np.abs(((x + 13.4) / 3.3 + .5) % 1 - .5) * 3.3 > .5) * .9); k.over(SNOWB, sm(.80, .88, k.N[:, 2] + .3 * fbm(k.P, .6, 6))); k.over(SNOWC, sm(.9, 1.02, k.N[:, 2] + .3 * fbm(k.P, .6, 6)))
    add(TRED, lathe([(2.7, 0), (2.85, .2), (2.85, 9.4), (0, 9.4)], 22), (-15, 0, 7.4), (0, PI2, 0), kind="candy", fn=boil); [add(TYEL, torus(2.88, .2, 24, 6), (x, 0, 7.4), (0, 0, PI2), kind="candy", dens=.8) for x in (-13.4, -10.1, -6.8)]
    def nose(k): y, z = k.L[:, 1], k.L[:, 0]; f = k.NL[:, 2] > .2; ay = np.abs(y); u = -z; k.over(IVORY, sm(.05, -.05, np.hypot(ay - .95, (u - .55) / 1.2) - .52) * f); k.over(DARK, sm(.04, -.04, np.hypot(ay - .85, (u - .45) / 1.2) - .3) * f); k.over(TRED, line(np.hypot(y, u + .1) - 1.35, .2) * (u < -.55) * f); k.over(C(244, 130, 110), sm(.4, .1, np.hypot(ay - 1.75, u + .45)) * f * .8)
    add(TYEL, lathe([(2.75, 0), (2.6, .5), (2.1, .9), (0, 1.15)], 22), (-15, 0, 7.4), (0, -PI2, 0), kind="candy", fn=nose, dens=1.6); add(TRED, ball(.42, 9, 6), (-16.3, 0, 7.4), kind="candy", dens=.8)
    add(C(66, 58, 82), lathe([(1.05, -.4), (.95, .4), (1.05, 2.2), (1.85, 3.6), (1.95, 4.1), (1.6, 4.2), (1.0, 3.4), (0, 3.2)], 16), (-13, 0, 10.2), kind="candy", fn=lambda k: (k.over(TYEL, line(k.L[:, 2] - 3.85, .28)), k.over(TRED, line(k.L[:, 2] - .4, .25)), snowy(.9)(k))); add(TYEL, lathe([(1.2, -.4), (1.2, .5), (1.0, 1.1), (.35, 1.5), (.2, 1.8), (0, 1.85)], 14), (-9, 0, 10.2), kind="candy", fn=lambda k: k.over(TRED, line(k.L[:, 2] - .3, .2)))
    def cab(k): trim(TYEL, 2.4, 3.3)(k)
    bx(TGRN, (5.6, 6.4, 3.4), (-3, 0, 6.2), r=.2, fn=trim(TYEL, 2.4, 1.2), kind="candy"); [bx(TGRN, (.7, .7, 4.6), (-3 + a * 2.4, b * 2.8, 10), r=.1, kind="candy") for a in (-1, 1) for b in (-1, 1)]; bx(TGRN, (5.6, 6.4, .8), (-3, 0, 11.9), r=.12, kind="candy"); [G(rbox(4.0, .24, 3.4, .04), (-3, s * 2.95, 9.7)) for s in (-1, 1)]; [G(rbox(.24, 4.8, 3.4, .04), (-3 + s * 2.55, 0, 9.7)) for s in (-1, 1)]; [slab(TYEL, (.2, .34, 3.5), (-3, s * 2.98, 9.7), kind="candy") for s in (-1, 1)]; [slab(TYEL, (4.1, .28, .2), (-3, s * 2.98, 9.7), kind="candy") for s in (-1, 1)]
    bx(TYEL, (7.0, 7.8, .8), (-3, 0, 12.6), r=.25, fn=lambda k: k.over(TRED, line(k.L[:, 2], .22) * (np.abs(k.NL[:, 2]) < .5)), kind="candy"); quilt(-6.2, .2, -3.6, 3.6, 12.98, .85, 4); G(ball(.85, 12, 7), (-16.0, 0, 10.6)); add(IRON, lathe([(.95, -.5), (.98, .3), (.8, .5), (0, .55)], 12), (-15.6, 0, 10.6), (0, PI2, 0), kind="matte", fn=iron_fn, dens=.7)
    add(TYEL, loft([[(-16.9, -3, 1.1), (-16.9, 3, 1.1), (-16.9, 3, 3.6), (-16.9, -3, 3.6)], [(-19.8, -.5, .9), (-19.8, .5, .9), (-17.4, .5, 3.6), (-17.4, -.5, 3.6)]], .12), kind="candy", fn=lambda k: k.over(TRED, sm(.5, .44, np.abs((k.P[:, 1] * .9) % 1 - .5) * 2)))
    for x, r_ in ((-14, 1.8), (-9.4, 1.8), (-3, 2.5), (6, 1.7), (13.5, 1.7)): [wheel((x, s * 3.1, 1.0 + r_), r_, side=s) for s in (-1, 1)]
    for s in (-1, 1): bar((-14, s * 3.95, 2.6), (-3, s * 3.95, 3.0), .5, .3, STEEL, iron_fn, .06, .8, "matte"); [add(TYEL, ball(.36, 8, 5), (x, s * 4.1, z), kind="candy", dens=.6) for x, z in ((-14, 2.6), (-9.4, 2.75), (-3, 3.0))]
    bx(TRED, (12.2, 6.2, 1.0), (9.8, 0, 4), r=.18, fn=trim(IVORY, 5.6, .22), kind="candy"); PL = lambda k: (k.over(TRED, sm(.03, -.03, star((k.L[:, 0] / 2.4 + 50.5) % 1 - .5, k.L[:, 2] / 2.4, .3)) * (np.abs(k.NL[:, 1]) > .5)), snowy(.8)(k)); [bx(TYEL, (12.2, .55, 2.6), (9.8, s * 2.9, 5.6), r=.12, fn=PL, kind="candy") for s in (-1, 1)]; [bx(TYEL, (.55, 6, 2.6), (9.8 + s * 5.8, 0, 5.6), r=.12, fn=snowy(.8), kind="candy") for s in (-1, 1)]; log((-.8, 0, 3.6), (4, 0, 3.7), .4, IRON, 8, iron_fn, kind="matte"); add(BRASS, torus(.55, .16, 12, 6), (2.0, 0, 3.7), kind="candy", dens=.7)
    present((6.4, -.8, 4.5), 3, 2.8, TBLU, IVORY, .1, 0); present((10, .8, 4.5), 3.4, 3.2, TGRN, TRED, .3, 1); present((13.4, -.6, 4.5), 2.7, 2.7, C(150, 96, 208), TYEL, .6, 2); add(TRED, ball(1.1, 14, 9), (8.2, 1.6, 7.5) if False else (12.6, 1.9, 5.6), kind="candy", fn=lambda k: k.over(IVORY, sm(.5, .44, np.abs((np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * 5) % 1 - .5) * 2)))
    foot([(-19.6, -4.6, 3.4, 1.1), (-8.0, 5.6, 4.6, 1.3), (3.6, -4.8, 3.6, 1.0), (18.4, 4.0, 4.2, 1.4), (17.8, -4.2, 3.4, 1.1), (5.0, 5.4, 4.0, 1.1), (-17.0, 5.0, 3.6, 1.2)], 4); solid(9.8, 0, 5, 12.4, 6.4, 5.6); solid(-3, 0, 7.6, 5.8, 6.6, 10.6); solid(-10.6, 0, 5.6, 10, 6, 9.4); solid(-18, 0, 2.2, 3, 5, 3)

# ================================================================ часовая башня
def tilez(h=1.5, w=1.7):
    """медная чешуя рядами по высоте"""
    def f(k): u = np.where(np.abs(k.N[:, 1]) > np.abs(k.N[:, 0]), k.P[:, 0], k.P[:, 1]); v = k.P[:, 2] / h; i = np.floor(v); g = v - i; t = (u / w + .5 * (i % 2)) + 40; c = np.floor(t); t = t - c; low = g < .34 * (1 - np.abs(2 * t - 1) ** 2.2) * 0; q = _h1(c * 3.1 + i * 7.7); k.over(PATINA, (q > .62) * .55); k.over(lite(k.col), (q < .3) * .35); k.shadow(sm(.72, 1.0, g) * .55); k.over(lite(k.col), sm(.3, .05, g) * .35); k.over(C(92, 52, 64), sm(.07, .03, np.minimum(t, 1 - t)) * .7); k.over(PATINA, sm(.2, .5, fbm(k.P, .3, 5)) * .6)
    return f
def ClockTower():
    item("ClockTower", 2048, note="Часовая башня: мастерская", smooth=35); B = brickfn(2.4, 1.15, 0); IN = C(196, 150, 120)
    def wallf(k): B(k); ins = (np.abs(k.P[:, 0]) < 9.5) & (np.abs(k.P[:, 1]) < 7.4); k.over(C(226, 188, 144), ins * .55); k.over(WOODD, ins * (k.P[:, 2] < 3.6) * (np.abs(k.NL[:, 2]) < .5)); u = np.where(np.abs(k.N[:, 0]) > .6, k.P[:, 1], k.P[:, 0]); k.over(GAP, ins * (k.P[:, 2] < 3.6) * line((u / 1.3) % 1 - .5, .07)); k.over(BRASS, ins * line(k.P[:, 2] - 3.7, .3)); k.over(SNOWB, sm(1.4, .2, k.P[:, 2] - .6 * fbm(k.P, .5, 4)) * ~ins * .8)
    def flo(k): boards(1.5, 0, 1)(k); top = k.N[:, 2] > .5; x, y = k.P[:, 0], k.P[:, 1]; k.over(C(66, 58, 82), top * (((np.floor(x / 2.2) + np.floor(y / 2.2)) % 2) < .5) * .32); k.over(SNOWB, sm(-7.2, -9.0, y + 1.0 * fbm(k.P, .5, 5)) * top * .9)
    bx(STONE, (23.4, 19.4, .8), (0, 0, 0), r=.12, fn=seq(stone_fn(2.2, 1), snowy(.7)), kind="matte", dens=.6); bx(WOOD, (22, 18, .3), (0, 0, .5), r=.04, fn=flo, dens=1.0); solid(0, 0, -.2, 22, 18, 1.6)
    for s in (-1, 1): bx(BRICK, (2, 18, 12.8), (s * 10.4, 0, 7), r=.1, fn=wallf, kind="matte"); bx(BRICK, (4.6, 2, 12.8), (s * 7.6, -8.2, 7), r=.1, fn=wallf, kind="matte"); solid(s * 10.4, 0, 6.8, 2, 18, 13); solid(s * 7.6, -8.2, 6.8, 4.4, 2, 13)
    bx(BRICK, (19, 2, 12.8), (0, 8.2, 7), r=.1, fn=wallf, kind="matte"); solid(0, 8.2, 6.8, 19, 2, 13); [bx(STONE, (1.3, 1.3, 1.5), (sx * 11.1, sy * 8.7, 1.4 + 2.6 * j), r=.12, fn=stoneslab(3, .9), kind="matte", dens=.7) for sx in (-1, 1) for sy in (-1, 1) for j in range(5)]
    for s in (-1, 1):
        log((s * 5.2, -9.5, .3), (s * 5.2, -9.5, 12), .6, BRASS, 13, metal, kind="candy"); [add(COPPER, lathe([(.6, -.4), (.95, -.35), (.95, .35), (.6, .4)], 13), (s * 5.2, -9.5, z), kind="candy", fn=metal, dens=.7) for z in (.8, 6, 11.2)]; solid(s * 5.2, -9.5, 6, 1.2, 1.2, 12); [(G(rbox(.3, 3.0, 3.6, .05), (s * 11.42, y, 7.6)), [bx(IRON, (.5, 3.8, .4), (s * 11.5, y, 7.6 + e), r=.05, fn=iron_fn, kind="matte") for e in (-1.9, 0, 1.9)], [bx(IRON, (.5, .35, 4.0), (s * 11.5, y + e, 7.6), r=.05, fn=iron_fn, kind="matte") for e in (-1.6, 1.6)]) for y in (-3.6, 3.6)]
        lantern((s * 7.4, -10.3, 9.2), 1.35, .3); bar((s * 7.4, -9.2, 11.4), (s * 7.4, -10.9, 11.4), .4, .4, IRON, iron_fn, .05, .8, "matte")
    bx(BRASS, (11.8, .8, 1.7), (0, -10.0, 12.3), r=.15, fn=lambda k: (metal(k), k.over(TRED, (np.abs(k.L[:, 0]) < 5.4) * (np.abs(k.L[:, 2]) < .55) * (k.NL[:, 1] < -.5)), k.over(IVORY, sm(.03, -.03, star((k.L[:, 0] / 1.5 + 50.5) % 1 - .5, k.L[:, 2] / 1.5, .28)) * (np.abs(k.L[:, 0]) < 5.2) * (k.NL[:, 1] < -.5))), kind="candy", dens=1.3); bx(IRON, (24, 20, 1.3), (0, 0, 13.9), r=.2, fn=seq(iron_fn, snowy(.7), lambda k: k.over(WOODD, (k.NL[:, 2] < -.6) * 1.0)), kind="matte", dens=.8); solid(0, 0, 13.8, 24, 20, 1.2)
    for s in (-1, 1): quilt(*((8.4, 11.6) if s > 0 else (-11.6, -8.4)), -9.6, 9.6, 14.5, .8, 5 + s)
    quilt(-8.2, 8.2, -9.6, -7.2, 14.5, .8, 8); quilt(-8.2, 8.2, 7.2, 9.6, 14.5, .8, 9); icicles(-11, 11, -9.9, 13.3, 12, 5, 0, .4, 1.3)
    # котёл
    def bo(k): metal(k); a = np.arctan2(k.L[:, 1], k.L[:, 0]); k.shadow(line((k.L[:, 2] * .42) % 1 - .5, .05) * .5); k.over(C(255, 150, 70), sm(3.2, 1.2, np.hypot(k.P[:, 0] + 6, k.P[:, 2] - 2.4)) * (k.P[:, 1] < 4) * .35)
    add(COPPER, lathe([(2.5, 0), (2.5, 7.4), (2.3, 8.0), (1.7, 8.8), (.6, 9.2), (0, 9.2)], 20), (-6, 5, .6), kind="candy", fn=bo, dens=1.1); [add(BRASS, torus(2.54, .2, 22, 6), (-6, 5, z), (PI2, 0, 0), kind="candy", fn=metal, dens=.7) for z in (1.3, 4.6, 7.8)]; add(IRON, torus(1.25, .28, 18, 7), (-6, 2.55, 2.6), kind="matte", fn=iron_fn); G(lathe([(1.1, 0), (.6, .1), (0, .12)], 14), (-6, 2.6, 2.6), (PI2, 0, 0), tag="Ember"); [slab(IRON, (.16, .2, 2.1), (-6 + e, 2.42, 2.6), kind="matte", dens=.6) for e in (-.55, 0, .55)]; pipe([(-6, 5, 9.6), (-6, 5, 11.6), (-6, 5, 13.4)], .55, COPPER, 10, 1); clock((-6, 2.5, 6.3), .95, (8.5, 1.2), 1.3); pipe([(-8.4, 5, 5), (-9.0, 3, 5), (-9.0, -2, 5), (-9.0, -5, 7), (-9.0, -5.6, 13)], .32, BRASS, 8, 3); valve((-8.6, .5, 5.0) if False else (-3.0, 4.4, 5.4), .7); rod((-3.6, 5, 5.4), (-3.0, 4.5, 5.4), .16, BRASS, 6, metal); solid(-6, 5, 4.8, 4.9, 4.9, 9)
    heap((-8.2, 1.6, .6), 1.1, 1.4, .8, CHAR, 3)
    # шестерни на стене, верстак, рычаг
    gear((1, 6.8, 7.8), 3.7, 18, .6, (0, 0, 0), BRASS, COPPER, 6, 9); gear((6.4, 6.8, 6.2), 2.2, 11, .6, (0, .18, 0), COPPER, BRASS, 5, 9); gear((5.4, 6.8, 10.2), 1.7, 9, .5, (0, .1, 0), STEEL, IRON, 4, 9); gear((-2.6, 6.8, 11.2), 1.5, 9, .5, (0, .1, 0), COPPER, BRASS, 4, 9)
    bx(WOOD, (3, 8.2, .5), (8, 1, 3.45), r=.08, fn=boards(1.0, 1, 0)); [bx(WOODD, (.5, .5, 2.8), (8 + a, 1 + b, 1.9), r=.05) for a in (-1.1, 1.1) for b in (-3.6, 3.6)]; bx(WOODD, (2.6, 7.4, .25), (8, 1, 1.5), r=.04); solid(8, 1, 1.95, 3, 8.2, 3.5); gear((8.2, -1.2, 3.86), 1.0, 10, .3, (PI2, 0, 0), BRASS, COPPER, 4, 9, False); block((8.4, 4.4, 3.7), 1.1, TBLU, .4); block((7.4, 4.7, 3.7), .8, TYEL, .1, 0, 1); block((8.0, 4.5, .0) if False else (8.2, 2.6, 1.6), 1.3, TRED, .3, 0, 2); block((7.8, -.6, 1.6), 1.2, TGRN, -.2)
    bar((7.2, .1, 3.86), (8.6, .9, 3.86), .26, .14, STEEL, iron_fn, .03, .9, "matte"); [log((9.32, y, 6.4 + .2 * i), (9.32, y, 7.8), .1, WOODL, 6, lambda k: None) for i, y in enumerate((-1.2, -.4, .4))]; [bx(STEEL, (.22, .6, .7), (9.3, y, 6.3), r=.04, fn=iron_fn, kind="matte") for y in (-1.2, -.4, .4)]; bx(WOODD, (.25, 3.2, .4), (9.35, -.4, 7.9), r=.04)
    bx(IRON, (2.5, 2.1, 2.2), (0, 3.6, 1.7), r=.2, fn=lambda k: (iron_fn(k), k.over(TYEL, line(np.abs(k.L[:, 2]) - .75, .3) * (np.abs(k.NL[:, 2]) < .5)), k.over(C(66, 58, 80), line(np.abs(k.L[:, 2]) - .75, .3) * (np.abs(k.NL[:, 2]) < .5) * (((k.L[:, 0] + k.L[:, 1] + k.L[:, 2]) * 1.4) % 1 < .5))), kind="matte", dens=1.2); bx(BRASS, (.9, 1.7, .3), (0, 3.4, 2.9), r=.06, fn=metal, kind="candy"); log((0, 3.4, 2.6), (0, 2.2, 6), .22, STEEL, 9, iron_fn, kind="matte"); add(TRED, ball(.62, 12, 8), (0, 2.15, 6.2), kind="candy"); solid(0, 3.6, 1.7, 2.4, 2, 2.6)
    rod((0, 0, 13.4), (0, 0, 11.6), .1, IRON, 6); G(ball(.7, 10, 6), (0, 0, 10.7)); add(IRON, lathe([(1.5, 0), (.5, .7), (.2, .8), (0, .8)], 12), (0, 0, 11.0), kind="matte", fn=iron_fn, dens=.8)
    # снаружи: трубы по углу, ящик угля, сугробы
    for s in (-1, 1): pipe([(s * 12.2, 6.4, -.3), (s * 12.2, 6.4, 8), (s * 12.2, 6.4, 15.0), (s * 9.4, 6.4, 16.2)], .7, COPPER, 10, 2); [flange((s * 12.2, 6.4, z), .7, IRON, h=.5, bolts=0) for z in (1.6, 7, 12)]
    block((13.6, -7.4, -.2), 2.8, TBLU, .3); block((13.2, -7.2, 2.6), 2.0, TYEL, .8, 0, 1); gear((-14.0, -6.2, 1.8), 3.0, 12, 1.0, (.3, 0, -.5), BRASS, COPPER, 5); foot([(-13.6, -3.0, 4.6, 1.6), (15.4, -4.2, 4.2, 1.5), (14.0, 2.4, 4.4, 1.6), (-14.4, 5.4, 4.6, 1.7), (-6.4, 11.4, 6.0, 1.9), (6.8, 11.8, 6.2, 1.8), (-8.4, -11.4, 4.0, 1.1), (9.2, -11.6, 4.2, 1.1)], 6)
def ClockTop():
    item("ClockTop", 2048, note="Часовая башня: часы и крыша", smooth=35); B = brickfn(2.6, 1.2, 0)
    for i in range(4): bx(BRICK, (16 - i * .3, 14 - i * .3, 4.5), (0, 0, 16.7 + i * 4.6), r=.14, fn=B, kind="matte", dens=.9)
    for i in range(1, 4): bx(COPPER, (16.4 - i * .3, 14.4 - i * .3, .5), (0, 0, 14.4 + i * 4.6), r=.08, fn=seq(metal, snowy(.8)), kind="candy", dens=.7)
    [bx(STONE, (1.5, 1.5, 1.7), (sx * 7.6, sy * 6.6, 15.6 + 2.5 * j), r=.12, fn=stoneslab(3, .95), kind="matte", dens=.6) for sx in (-1, 1) for sy in (-1, 1) for j in range(7)]; bx(IRON, (18.2, 16.2, 1.3), (0, 0, 33.2), r=.2, fn=seq(iron_fn, snowy(.75)), kind="matte"); [bx(BRASS, (.7, .9, 1.1), (x, s * 7.7, 32.1), r=.06, fn=metal, kind="candy", dens=.6) for x in (-7, -3.5, 0, 3.5, 7) for s in (-1, 1)]
    bx(STONE, (13.4, .8, 13.4), (0, -6.9, 25.2), r=.3, fn=seq(stoneslab(3, .95), lambda k: k.shadow(line(np.maximum(np.abs(k.L[:, 0]), np.abs(k.L[:, 2])) - 6.1, .14) * .6)), kind="matte"); clock((0, -7.5, 25.4), 5.6, (10.4, 1.95)); clock_b = [(s * 5.4, 25.4 + e * 5.4) for s in (-1, 1) for e in (-1, 1)]; [add(BRASS, lathe([(.55, 0), (.48, .25), (0, .4)], 9), (x, -7.35, z), (PI2, 0, 0), kind="candy", dens=.6) for x, z in clock_b]
    for s in (-1, 1): gear((s * 8.7, -2, 22), 4.6, 16, 1.0, (0, 0, PI2), BRASS, COPPER, 5); gear((s * 8.7, 3.8, 27.2), 2.9, 11, .9, (0, .2, PI2), COPPER, BRASS, 4); gear((s * 8.6, 4.2, 20.2), 2.0, 9, .8, (0, .1, PI2), STEEL, IRON, 4); G(rbox(.3, 2.2, 3.0, .05), (s * 7.95, -3.2, 29.4)); [bx(IRON, (.5, 2.9, .4), (s * 8.0, -3.2, 29.4 + e), r=.05, fn=iron_fn, kind="matte") for e in (-1.6, 0, 1.6)]
    sq = lambda w, z: [(a * w, b * w * .9, z) for a, b in ((-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0))]
    add(COPPER, loft([sq(w, z) for w, z in ((9.9, 33.7), (10.0, 34.3), (7.9, 35.8), (6.2, 37.8), (4.7, 40.4), (3.1, 43.6), (1.5, 47), (.35, 50.2))]), kind="matte", fn=tilez()); add(SNOWC, loft([[(x * (1 + .05 * math.sin(i * 2.1 + z)), y * (1 + .05 * math.cos(i * 1.7 + z)), z) for i, (x, y, z) in enumerate(sq(w, z))] for w, z in ((9.9, 34.35), (9.95, 35.0), (8.6, 36.1), (6.9, 37.8), (6.0, 38.9), (5.5, 39.1))]), kind="cream0", fn=snow, dens=.7)
    [lath(BRASS, [(a * 9.9, b * 8.9, 34.4), (a * 6.3, b * 5.7, 37.9), (a * 3.2, b * 2.9, 43.6), (a * .4, b * .4, 50.2)], lambda t: .34 - .12 * t, 6, 3, metal, "candy") for a in (-1, 1) for b in (-1, 1)]
    for s in (-1, 1):      # слуховые окна с часами-кукушкой
        with fr((0, s * -5.4, 38.4), (0, 0, 0 if s > 0 else PI)): bx(WOOD, (3.0, 2.6, 3.0), (0, 0, 0), r=.08, fn=boards(.8, 2, 0, joint=0)); add(TRED, prism([(-2.3, 1.2), (2.3, 1.2), (0, 3.3)], 3.4, .1), (0, -.1, 0), kind="matte", fn=snowy(.55)); G(lathe([(.95, 0), (0, .05)], 12), (0, -1.36, .1), (PI2, 0, 0)); add(BRASS, torus(1.0, .16, 14, 5), (0, -1.4, .1), kind="candy", dens=.7)
    rod((0, 0, 49.6), (0, 0, 53.6), .24, BRASS, 8, metal); add(BRASS, ball(.6, 10, 6), (0, 0, 50.6), kind="candy", fn=metal, dens=.7); gear((0, 0, 54.8), 1.9, 10, .45, (0, 0, 0), BRASS, COPPER, 4); bar((-3.2, 0, 52.4), (3.0, 0, 52.4), .26, .16, IRON, iron_fn, .04, .8, "matte"); add(TRED, prism([(3.0, 51.8), (4.2, 52.4), (3.0, 53.0)], .2, .03), kind="matte", dens=.8); icicles(-8.6, 8.6, -8.0, 32.6, 9, 4, 0, .5, 1.5); solid(0, 0, 23.8, 16, 14, 19); solid(0, 0, 36, 18, 16, 5)

ALL = {f.__name__: f for f in (GearStack, PipeStack, BlockTower, Nutcracker, PressFrame, PressHead, RollGear, GearArch, GearArchTop, ToyTrain, ClockTower, ClockTop)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
