# Конфетная долина: НОВЫЕ детали саней (в игре таких функций не было): колёса, беговое колесо, гейзер, крюк, шар, пушка, магнит.
# Модель лепится в 4 раза крупнее вокруг своей оси, at = [[x, y, z, поворот°], ...] — куда ставить на сани (координаты hq_sled.py, перёд -Y). -- Models/CandySled [Модель,...]
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_candy2 import *
S = 4; F = 1 / S; GREEN = C(76, 200, 120); LIC = C(74, 34, 60); BAR = [(RED, .40), (CREAM, .16), (HOT, .10)]
def s_(*p): return tuple(q * S for q in p)
def pts(L): return [s_(*p) for p in L]
def rod(L, r, pitch=.8, n=12, sub=5, cut=26, cols=BAR, base=CREAM): add(base, tube(pts(L), r * S, n, sub, cut=cut), fn=stripes(cols, pitch * S))
def lic(L, r, n=8, sub=4): rod(L, r, .22, n, sub, 26, [(C(120, 60, 100), .45)], LIC)                      # лакричный шнур
def disc(c, r, cols, rot, th=.3, turn=1.4, n=26):
    P_ = [(0, -th), (.55, -th * .96), (.82, -th * .8), (.96, -th * .42), (1, 0), (.96, th * .42), (.82, th * .8), (.55, th * .96), (0, th)]
    add(cols[0], lathe([(x * r * S, z * r * S) for x, z in P_], n), s_(*c), rot, fn=swirl_disc(cols, turn), dens=1.2)
def wafer(k): [k.over(C(176, 108, 52), sm(.2, .08, np.abs((k.L[:, i] / 2.4 + .5) % 1 - .5) * 2.4) * .7 * (np.abs(k.NL[:, i]) < .6)) for i in (0, 1)]; crumbs(k, .5)
def cookie(c, r, h, rot, n=22, teeth=0, col=WAFER, fn=None): add(col, lathe([(0, 0), (r * S * .94, 0), (r * S, h * S * .3), (r * S, h * S * .7), (r * S * .94, h * S), (0, h * S)], teeth * 4 if teeth else n, (lambda a, i: 1 + .09 * np.sign(math.sin(a * teeth * 2 * PI + .8))) if teeth else None), s_(*c), rot, kind="cookie", fn=fn or (lambda k: crumbs(k, .5)))
def close(bm): bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def drop(c, r, h, col, d=(0, 0, 1), n=10): add(col, lathe(GUM(r * S, h * S), n), s_(*c), tuple(Vector((0, 0, 1)).rotation_difference(Vector(d)).to_euler()), kind="sugar", dens=.9)
def bottle(loc, rot, s):
    def f(k):
        a = np.arctan2(k.L[:, 1], k.L[:, 0]); z = k.L[:, 2]; d, h = dots(k, 1.3, .22, 5, 0, .8); k.over(C(170, 240, 255), sm(.05, -.05, d) * .7); k.over(GLASS, sm(10.3, 10.5, z)); k.over(BERRY, sm(2.0, 1.94, np.abs(z - 5.2))); k.over(CREAM, sm(.16, .1, np.abs(np.abs(z - 5.2) - 1.7)))
        for q in range(4):
            x = ((a - (q * PI2 + PI / 4) + PI) % (2 * PI) - PI) * 3; y = z - 5.2; k.over(LEMON, np.maximum(sm(.08, 0, np.abs(x - .25 - .45 * y) - .32 * (1.3 - y)) * (y > -.1) * (y < 1.25), sm(.08, 0, np.abs(x + .2 - .45 * y) - .32 * (1.3 + y)) * (y < .1) * (y > -1.25)))
    add(C(52, 190, 232), lathe([(0, 0), (2.6, 0), (3.0, .5), (3.0, 2.8), (2.75, 3.3), (2.75, 7.1), (3.0, 7.6), (2.9, 9), (1.9, 11.3), (1.2, 12.6), (1.15, 13.6)], 26), loc, rot, s, fn=f)

WY, WZ, WX = 7.9, 2.27, 4.2
def DonutWheel():
    item("DonutWheel", 1024, fit=F, at=[[WX, -WY, WZ, 0], [WX, WY, WZ, 0], [-WX, -WY, WZ, 180], [-WX, WY, WZ, 180]], note="Колесо-пончик, крутится вокруг X")
    def glaze(k):
        a = np.arctan2(k.L[:, 2], k.L[:, 0]); crumbs(k, .6); d = -k.L[:, 1] - (.1 + .4 * np.sin(a * 9) + .22 * np.sin(a * 5 + 1)); k.shadow(sm(-.8, 0, d) * .5); k.over(HOT * .75 + PINK * .25, sm(-.07, .07, d)); k.glow(sm(.12, .35, d) * sm(1.1, .5, d) * .6); sprinkles(k, 1.7, RAINBOW, .13, .32, .85, sm(.4, .8, d))
    add(DOUGH, torus(5.7, 2.75, 34, 14), (0, 0, 0), (0, 0, PI2), kind="cream", fn=glaze)
    for i in range(14): a = i * 2 * PI / 14; d = (0, math.cos(a), math.sin(a)); drop((-.1, 2.02 * d[1], 2.02 * d[2]), .3, .26, [CHOC, LIC][i % 2], d, 8)
    cookie((-.28, 0, 0), .85, .4, (0, PI2, 0)); disc((.3, 0, 0), .62, [BERRY, CREAM, BERRY, CREAM], (0, PI2, 0), .34, 1.2, 22)
def WheelArm():
    item("WheelArm", 512, fit=F, at=[[WX, -WY, WZ, 0], [WX, WY, WZ, 0], [-WX, -WY, WZ, 180], [-WX, WY, WZ, 180]], note="Крыло и пружина колеса")
    add(CHOC, close(torus(10.8, 3.7, 16, 10, .055, .445, lambda v: 1 / math.sqrt((math.cos(2 * PI * v) / .2) ** 2 + math.sin(2 * PI * v) ** 2))), (0, 0, 0), (0, 0, PI2), kind="choc", fn=lambda k: (k.over(CREAM, sm(3.0, 3.1, np.abs(k.L[:, 1]))), sprinkles(k, 1.8, RAINBOW, .13, .32, .8, sm(2.7, 2.4, np.abs(k.L[:, 1])))))
    rod([(-1.15, 0, 0), (-.7, 0, 0), (-.25, 0, 0)], .26, .5, 12, 3); lic([(-.98 + .13 * math.cos(q * PI2), .13 * math.sin(q * PI2), .2 + q * .1) for q in range(24)], .045, 6, 2)
    for y in (-2.45, 2.45): drop((-.55, y, 1.05), .3, .3, LEMON, (0, 0, -1))
def WheelNose():
    item("WheelNose", 256, fit=F, at=[[0, 0, 0, 0]], note="Держатели передней перекладины вместо загиба полозьев")
    for x in (-2, 2): rod([(x, -9.5, 2.6), (x, -10.6, 2.75), (x, -11.5, 3.1), (x, -11.75, 3.6)], .2, .7, 10, 3); drop((x, -11.75, 3.72), .32, .3, MINT)
RY, RZ = 12.45, 5.72
def RunWheel():
    item("RunWheel", 1024, fit=F, at=[[0, RY, RZ, 0]], note="Беговое колесо, крутится вокруг X")
    for x in (-1.75, 1.75): add(CREAM, torus(3.2 * S, .24 * S, 48, 8), s_(x, 0, 0), (0, 0, PI2), fn=stripes([(RED, .45)], 5, 0))
    for i in range(20): a = i * 2 * PI / 20; add([WAFER, C(255, 172, 206)][i % 2], rbox(13.4, 3.5, .8, .2), s_(0, 3.1 * math.cos(a), 3.1 * math.sin(a)), (a - PI2, 0, 0), kind="cookie", fn=wafer)
    for i in range(6): a = i * 2 * PI / 6; rod([(-1.75, .4 * math.cos(a), .4 * math.sin(a)), (-1.75, 3.1 * math.cos(a), 3.1 * math.sin(a))], .15, .8, 9, 3)
    disc((-1.75, 0, 0), .85, [HOT, CREAM, SKY, CREAM], (0, PI2, 0), .34)
    for i in range(10): a = i * 2 * PI / 10 + .15; drop((1.95, 3.2 * math.cos(a), 3.2 * math.sin(a)), .24, .22, [LEMON, MINT, GRAPE, ORANGE, SKY][i % 5], (1, 0, 0), 9)
def RunStand():
    item("RunStand", 1024, fit=F, at=[[0, RY, 0, 0]], note="Станина бегового колеса")
    add(WAFER, rbox(19.4, 16.5, 1.1, .3), s_(0, 0, 2.08), kind="cookie", fn=wafer); z = RZ
    for y in (-1.75, 1.75): rod([(-2.3, y, 2.1), (-2.3, y * .55, 4.0), (-2.3, y * .1, z)], .2, .8, 11, 4); drop((-2.3, y, 2.15), .42, .4, HOT)
    add(LEMON, lathe([(1.7, 0), (1.9, .4), (1.9, 1.4), (1.4, 1.9), (0, 2)], 20), s_(-2.05, 0, z), (0, -PI2, 0)); cookie((-2.55, 0, z), .95, .3, (0, -PI2, 0), teeth=12); cookie((-2.55, .95, z - 1.35), .62, .3, (0, -PI2, 0), teeth=8, col=C(150, 88, 52)); drop((-2.84, 0, z), .3, .25, BERRY, (-1, 0, 0)); drop((-2.84, .95, z - 1.35), .22, .2, LEMON, (-1, 0, 0))
    for x in (-1.2, 1.2):
        for y in (-1.5, 1.5): add([SKY, LEMON, GREEN, GRAPE][int(x > 0) * 2 + int(y > 0)], ball(1.5, 14, 8), s_(x, y, 2.42))
    rod([(2.3, -1.7, 2.1), (2.3, -1.9, 4.4), (2.3, -1.9, 6.3), (1.9, -1.9, 7.3), (1.0, -1.9, 7.6), (.2, -1.9, 7.5)], .14, .7, 10, 4); drop((2.3, -1.7, 2.15), .38, .36, MINT); lic([(.2, -1.9, 7.5), (.18, -1.9, 7.0), (.2, -1.9, 6.75)], .04, 6, 3)          # приманка перед носом бегуна
    def glz(k): a = np.arctan2(k.L[:, 2], k.L[:, 0]); d = k.L[:, 1] - (-.1 + .16 * np.sin(a * 7)); crumbs(k, .4); k.over(SKY, sm(-.04, .04, d)); sprinkles(k, .8, RAINBOW, .13, .3, .8, sm(.2, .4, d))
    add(DOUGH, torus(1.45, .8, 22, 10), s_(.2, -1.9, 6.25), kind="cream", fn=glz)
def SodaGeyser():
    item("SodaGeyser", 1024, fit=F, at=[[0, 12.2, 0, 0]], note="Гейзер из газировки"); add(WAFER, rbox(19, 13.5, 1.1, .3), s_(0, -.6, 2.1), kind="cookie", fn=wafer); t = -2.27; d = Vector((0, -math.sin(t), math.cos(t)))
    for x in (-1.45, 1.45):
        o = Vector((x, -1.0, 5.55)); q = lambda l: tuple(o + d * l); bottle(s_(*q(0)), (t, 0, 0), (1.42, 1.42, 1.2)); add(LEMON, lathe([(1.7, 0), (1.9, .3), (1.8, .9), (2.5, 2.0), (3.6, 3.2), (3.4, 3.4), (2.1, 2.2), (0, 1.6)], 22), s_(*q(3.85)), (t, 0, 0))
        add(CREAM, blobs([((0, 0, 2.4), 1.8), ((1.3, .6, 3.4), 1.3), ((-1.2, -.8, 3.4), 1.4), ((.1, 1.3, 3.9), 1.1), ((0, -.4, 4.7), 1.0)], .4, 260, 4), s_(*q(3.85)), (t, 0, 0), kind="cream")
        for l in (.85, 2.1): add(CREAM, torus(4.5, .5, 24, 8), s_(*q(l)), (t + PI2, 0, 0), fn=stripes([(RED, .45)], 2.6, 1))
        for y, z in ((-.75, 4.3), (.75, 3.2)): rod([(x, y, 2.15), (x, y, z)], .2, .7, 10, 3); drop((x, y, 2.15), .4, .36, GRAPE)
    for i, c in enumerate((MINT, CREAM, MINT, CREAM, MINT, CREAM, MINT)): add(c, lathe([(0, 0), (1.7, 0), (2.0, .4), (2.0, 1.1), (1.7, 1.5), (0, 1.5)], 18), s_(0, -1.0, 2.35 + i * .37), kind="matte")            # пачка мятных таблеток под рычагом
    rod([(0, -1.0, 4.9), (0, -1.0, 6.2)], .15, .5, 10, 3); rod([(-.95, -1.0, 6.25), (0, -1.0, 6.25), (.95, -1.0, 6.25)], .2, .6, 11, 3); [add(BERRY, ball(1.15, 12, 8), s_(x, -1.0, 6.25)) for x in (-.95, .95)]
    lic([(0, -.6, 2.9), (0, .1, 3.5), (.7, .3, 4.1), (1.2, .1, 4.4)], .09); lic([(0, -.6, 2.9), (0, .1, 3.5), (-.7, .3, 4.1), (-1.2, .1, 4.4)], .09)
def GumHook():
    item("GumHook", 1024, fit=F, at=[[0, -8, 4.85, 0]], note="Гарпун с жвачкой: корпус"); D_ = (PI2, 0, 0)
    add(LEMON, lathe([(5.2, 0), (5.4, .5), (4.4, 1.2), (2.2, 1.9), (1.8, 3.2), (0, 3.3)], 26), fn=lambda k: k.over(HOT, sm(.25, .15, np.abs(np.hypot(k.L[:, 0], k.L[:, 1]) - 4.2)))); [drop((1.12 * math.cos(a), 1.12 * math.sin(a), .16), .17, .16, MINT) for a in np.arange(8) * PI / 4 + .2]
    for x in (-.62, .62): cookie((x + .09, 0, 1.15), .5, .18, (0, -PI2, 0)); add(LEMON, ball(.7, 10, 6), s_(x * 1.22, 0, 1.15))
    def body(k): z = k.L[:, 2]; a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI); k.over(CREAM, sm(.06, -.06, np.abs((a * 6 + z * .16) % 1 - .5) - .2) * (z > 1.2) * (z < 7.4)); k.over(LEMON, sm(.3, .2, np.abs(z - 1.0)) + sm(.3, .2, np.abs(z - 7.6)))
    add(HOT, lathe([(0, 0), (1.5, .2), (2.1, .8), (2.1, 5.5), (1.9, 8.4), (0, 8.4)], 22), s_(0, 1.0, 1.15), D_, fn=body); add(BERRY, lathe([(1.9, 0), (2.1, .3), (2.2, 1.0), (3.3, 2.6), (3.1, 2.8), (1.7, 1.4), (0, 1.3)], 22), s_(0, -1.0, 1.15), D_, fn=lambda k: k.over(CREAM, sm(2.2, 2.3, k.L[:, 2])))
    for x in (-.78, .52): cookie((x, 1.95, .95), .72, .2, (0, PI2, 0), fn=lambda k: (crumbs(k, .5), k.over(PINK, sm(.3, .2, np.abs(np.hypot(k.L[:, 0], k.L[:, 1]) - 1.8)))))
    for i in range(5): add(LIC, torus(2.1, .32, 22, 7), s_(-.46 + i * .22, 1.95, .95), (0, 0, PI2), fn=stripes([(C(120, 60, 100), .45)], .9))          # катушка лакричного троса
    lic([(.1, 1.8, 1.5), (.1, .9, 1.74), (.05, -.2, 1.74), (0, -1.0, 1.7), (0, -1.65, 1.25)], .08); [rod([(x, .6, 1.1), (x, 1.3, 1.05), (x, 1.95, .95)], .13, .4, 9, 3) for x in (-.68, .68)]; [drop((x, 1.95, .95), .2, .16, MINT, (x, 0, 0)) for x in (-.8, .8)]
def GumHookTip():
    item("GumHookTip", 512, fit=F, at=[[0, -9.75, 6.0, 0]], note="Липкий крюк на тросе, вылетает отдельно")
    rod([(0, .6, 0), (0, -.9, 0)], .15, .5, 10, 3); add(HOT * .6 + PINK * .4, blobs([((0, -4.6, 0), 2.0), ((1.3, -4.0, .8), 1.1), ((-1.2, -4.2, -.8), 1.2), ((.3, -5.2, -1.2), 1.1), ((-.6, -5.0, 1.3), 1.1)], .3, 520, 4))
    for i in range(3): a = i * 2 * PI / 3 + PI2; c, s = math.cos(a), math.sin(a); rod([(0, -1.0, 0), (.35 * c, -1.75, .35 * s), (.85 * c, -1.75, .85 * s), (1.05 * c, -1.2, 1.05 * s), (.98 * c, -.85, .98 * s)], .13, .45, 9, 4)
def GumBalloon():
    item("GumBalloon", 1024, fit=F, at=[[0, 1.8, 0, 0]], note="Шар из жвачки, надутый"); R_ = (4.6, 6.4, 4.1); cz = 14.4
    def gumskin(k):
        a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI); z = k.L[:, 2]; k.over(PINK, sm(-.3, .9, z) * .55); k.over(WHITE, sm(.03, -.03, np.hypot((k.L[:, 0] - .52) * 1.0, (k.L[:, 1] + .42) * 1.5) - .2) * (z > 0) * .85); k.over(WHITE, sm(.02, -.02, np.hypot(k.L[:, 0] - .3, k.L[:, 1] + .72) - .06) * (z > 0) * .85); k.over(HOT, sm(.05, .02, np.abs((a * 8) % 1 - .5)) * .35)
    add(HOT * .55 + PINK * .45, ball(1, 36, 22), s_(0, 0, cz), scale=s_(*R_), fn=gumskin, dens=.8)
    add(HOT, lathe([(2.6, 0), (1.5, -1.6), (1.7, -2.4), (2.6, -3.2), (0, -2.9)], 18), s_(0, 0, cz - R_[2] + .25)); add(LEMON, torus(1.9, .5, 18, 8), s_(0, 0, cz - R_[2] - .2), D90)
    E_ = lambda a, p, q=1.012: (R_[0] * q * math.cos(a) * math.cos(p), R_[1] * q * math.sin(a) * math.cos(p), cz + R_[2] * q * math.sin(p))
    rod([E_(i * 2 * PI / 28, .12) for i in range(29)], .16, 1.0, 9, 2, 20)
    for i in range(8):
        a = i * PI / 4 + PI / 8; e = (math.copysign(2.95, math.cos(a)), math.copysign(6.8, math.sin(a)), 5.9); lic([E_(a, p) for p in (.12, -.15, -.42, -.66)] + [tuple(.55 * u + .45 * v for u, v in zip(E_(a, -.8), e)), e], .085, 7, 3); drop(E_(a, .12, 1.03), .34, .3, [LEMON, SKY, MINT, ORANGE][i % 4], (math.cos(a) / R_[0], math.sin(a) / R_[1], 0))
    for x in (-2.95, 2.95):
        for y in (-6.8, 6.8): add(BERRY, ball(1.3, 14, 8), s_(x, y, 5.85))
D90 = (PI2, 0, 0)
def BubblePack():
    item("BubblePack", 512, fit=F, at=[[0, 8.75, 5.95, 0]], note="Шар свёрнутый: рулон жвачки с дудкой")
    add(HOT * .6 + PINK * .4, lathe([(0, -7.2), (2.2, -7.2), (2.6, -6.8), (2.6, 6.8), (2.2, 7.2), (0, 7.2)], 22), s_(0, 0, .66), (0, PI2, 0), kind="cream", fn=lambda k: (k.over(CREAM, (np.abs(k.L[:, 2]) > 7.0) * sm(.1, 0, np.abs((np.hypot(k.L[:, 0], k.L[:, 1]) / .8 + np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI)) % 1 - .5) - .18)), k.shadow(sm(.16, .05, np.abs((k.L[:, 2] / 1.1) % 1 - .5)) * .25)))
    for x in (-1.15, 1.15): add(LEMON, torus(2.75, .42, 22, 8), s_(x, 0, .66), (0, 0, PI2)); drop((x, 0, 1.36), .26, .24, MINT)
    add(SKY, lathe([(.8, 0), (.95, .3), (.95, 2.2), (1.4, 3.6), (2.7, 4.9), (2.5, 5.1), (1.0, 3.9), (0, 3.4)], 20), s_(0, 0, 1.2), fn=lambda k: k.over(CREAM, sm(.2, .12, np.abs(k.L[:, 2] - 1.2)) + sm(4.6, 4.7, k.L[:, 2]))); add(PINK, ball(2.0, 18, 11), s_(0, 0, 2.62), fn=lambda k: k.over(WHITE, sm(.1, 0, np.hypot(k.L[:, 0] + .7, k.L[:, 2] - 1.1) - .35) * (k.L[:, 1] < 0)))
TY, TZ = 16.35, 5.0
def GumTurretBase():
    item("GumTurretBase", 512, fit=F, at=[[0, TY, 0, 0]], note="Жвачкомёт на турели: стойка"); add(WAFER, rbox(14.4, 11, 1.2, .3), s_(0, 0, 1.95), kind="cookie", fn=wafer)
    for x in (-1.3, 1.3): rod([(x, 1.1, 1.8), (x, -.7, 1.3), (x, -2.85, .75)], .17, .7, 9, 4)
    add(BERRY, lathe([(4.4, 0), (4.7, .5), (4.2, 1.2), (2.4, 2.0), (1.7, 3.4), (1.6, 7.6), (2.2, 8.4), (2.4, 9.2), (0, 9.4)], 24), s_(0, 0, 2.1), fn=lambda k: k.over(CREAM, sm(.05, -.05, np.abs((np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * 3 + k.L[:, 2] * .22) % 1 - .5) - .22) * (k.L[:, 2] > 2.2) * (k.L[:, 2] < 8))); [drop((.95 * math.cos(a), .95 * math.sin(a), 2.4), .18, .17, LEMON) for a in np.arange(6) * PI / 3]
def GumTurretGun():
    item("GumTurretGun", 1024, fit=F, at=[[0, TY, TZ, 0]], note="Жвачкомёт: ствол, смотрит назад (+Y)"); B_ = (-PI2, 0, 0)
    for x in (-.72, .72): cookie((x + .1, 0, .0), .42, .2, (0, -PI2, 0))
    add(HOT, lathe([(0, -4.6), (1.9, -4.4), (2.5, -3.6), (2.5, 2.2), (2.2, 2.8), (0, 2.8)], 24), s_(0, 0, .1), B_, fn=lambda k: k.over(CREAM, sm(.05, -.05, np.abs((np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * 8) % 1 - .5) - .16) * (np.abs(k.L[:, 2] + .7) < 2.4)))
    for i in range(6): a = i * PI / 3; rod([(.36 * math.cos(a), .6, .1 + .36 * math.sin(a)), (.36 * math.cos(a), 1.9, .1 + .36 * math.sin(a)), (.36 * math.cos(a), 3.1, .1 + .36 * math.sin(a))], .16, .7, 9, 3); add(CHOC, lathe([(.45, 0), (0, .1)], 8), s_(.36 * math.cos(a), 3.19, .1 + .36 * math.sin(a)), B_, kind="choc")
    for y in (1.5, 2.8): add(LEMON, lathe([(1.2, -.4), (2.35, -.4), (2.5, 0), (2.35, .4), (1.2, .4)], 22), s_(0, y, .1), B_)
    add(WAFER, lathe([(2.6, 0), (6.4, 0), (6.8, .4), (6.4, .8), (2.6, .8)], 28), s_(0, .55, .35), B_, kind="cookie", fn=lambda k: (crumbs(k, .5), k.over(PINK, sm(.1, -.1, np.hypot(k.L[:, 0], k.L[:, 1]) - 5.6 - .25 * np.sin(np.arctan2(k.L[:, 1], k.L[:, 0]) * 9)) * (k.L[:, 2] > .5)), sprinkles(k, 1.3, RAINBOW, .12, .28, .8, (k.L[:, 2] > .5) * sm(5.2, 5, np.hypot(k.L[:, 0], k.L[:, 1])))))
    add(LEMON, lathe([(1.7, 0), (2.0, .3), (1.6, 1.0)], 18), s_(0, -.45, .66)); add(GLASS, ball(3.0, 22, 13), s_(0, -.45, 1.55), fn=gumballs(1.25, 6.9), dens=1.2); add(BERRY, lathe([(1.7, 0), (1.9, .2), (1.2, .8), (.4, 1.0), (.45, 1.4), (0, 1.6)], 16), s_(0, -.45, 2.18))
    for x in (-.55, .55): rod([(x * .5, -1.0, .1), (x, -1.35, .15), (x, -1.6, .5)], .11, .35, 9, 3); add(CHOC, ball(.75, 10, 7), s_(x, -1.62, .55), kind="choc")
def CandyMagnet():
    item("CandyMagnet", 1024, fit=F, at=[[2.95, 2.5, 0, 0], [-2.95, 2.5, 0, 180]], note="Магнит, по одному на борт")
    drop((0, 0, 3.95), .42, .4, HOT); rod([(0, 0, 4.0), (0, 0, 5.4), (0, 0, 6.6), (.45, 0, 7.35), (1.15, 0, 7.4), (1.5, 0, 6.9)], .17, .8, 11, 4)
    c = [(1.5, .78 * math.cos(a), 5.75 + .78 * math.sin(a)) for a in np.linspace(0, PI, 9)]; P_ = [(1.5, .78, 4.75), (1.5, .78, 5.25)] + c + [(1.5, -.78, 5.25), (1.5, -.78, 4.75)]
    def mag(k): x = k.P[:, 2] / S; k.over(CREAM, sm(5.12, 5.08, x)); k.over(LEMON, sm(.06, .03, np.abs(x - 5.14))); k.over(HOT, sm(.03, -.03, np.abs((k.W[:, 0] / 5) % 1 - .5) - .12) * (x > 5.2) * .8)
    add(BERRY, tube(pts(P_), .3 * S, 14, 3, cut=16), fn=mag); add(LEMON, torus(1.0, .32, 16, 7), s_(1.5, 0, 6.85), (0, 0, PI2))
    for y, z, r, col in ((.78, 4.38, .24, SKY), (-.78, 4.4, .22, GREEN), (.5, 4.2, .17, ORANGE), (-.52, 4.16, .18, GRAPE)): add(col, ball(r * S, 12, 8), s_(1.5, y, z))

ALL4 = {f.__name__: f for f in (DonutWheel, WheelArm, WheelNose, RunWheel, RunStand, SodaGeyser, GumHook, GumHookTip, GumBalloon, BubblePack, GumTurretBase, GumTurretGun, CandyMagnet)}
if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; names = A[1].split(",") if len(A) > 1 else list(ALL4)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in names: ALL4[n]()
    build(A[0])
