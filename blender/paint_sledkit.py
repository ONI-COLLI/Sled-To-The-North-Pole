"""Рисованные накладки ролей саней, реактивная турбина, упряжь хаски, винтовка.
sh blender/roadside_all.sh blender/paint_sledkit.py Models/SledKitPainted ПАПКА_ЛОГОВ RoleGrip RoleWarm RoleTough RoleHauler RoleSwift SwiftBody SwiftTrim PartJet PartHuskies Rifle
Координаты саней (blender/hq_sled.py): центр Base = (0, 0, 1.6), перёд -Y, земля z 0. Лепится в S раз крупнее, в игровой размер переводит fit.
SwiftBody и SwiftTrim — прозрачная картинка из теней и бликов: под ней виден цвет скина (детали ClassicBody и ClassicTrim красит SledLook.tint). В Studio ставить через SurfaceAppearance, AlphaMode Overlay: TextureID прозрачность не учитывает.
JetCore — светящееся сопло: огонь и свет вешает CareService. Винтовка: ствол в -Y, размер и хват прежние."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_wonders import *
from paint_clockwork import metal, snowy, valve, gear, COPPER, TYEL
from paint_biomes import present
from paint_campkit import _h1
S = 3.0; X = 3.12
def sc(p): return tuple(q * S for q in p)
def Bx(col, s, c, rot=(0, 0, 0), r=.04, fn=None, kind="matte", dens=1.0): add(col, rbox(*sc(s), r * S), sc(c), rot, kind=kind, fn=fn, dens=dens)
def Tb(col, pts, r, n=8, sub=3, fn=None, kind="matte", dens=.9): add(col, tube([sc(p) for p in pts], (lambda t: r(t) * S) if callable(r) else r * S, n, sub), kind=kind, fn=fn, dens=dens)
def Lt(col, prof, c, rot=(0, 0, 0), n=14, fn=None, kind="matte", dens=1.0): add(col, lathe([(a * S, b * S) for a, b in prof], n), sc(c), rot, kind=kind, fn=fn, dens=dens)
def Lf(col, secs, r=.03, fn=None, kind="matte", dens=1.0): add(col, loft([[sc(p) for p in q] for q in secs], r * S), kind=kind, fn=fn, dens=dens)
def Tr(col, R_, r, c, rot=(0, 0, 0), n=16, m=6, fn=None, kind="matte", dens=.8, scale=1): add(col, torus(R_ * S, r * S, n, m), sc(c), rot, scale=scale, kind=kind, fn=fn, dens=dens)
def Bl(col, r, c, kind="candy", n=9, dens=.7, fn=None): add(col, ball(r * S, n, max(5, n * 2 // 3)), sc(c), kind=kind, dens=dens, fn=fn)
def Br(col, a, b, w, t, fn=None, kind="matte", r=.03, dens=.9): bar(sc(a), sc(b), w * S, t * S, col, fn, r * S, dens, kind)
def Gl(bm, c, rot=(0, 0, 0), tag=""): bm.transform(Matrix.Translation(V(c)) @ Euler(rot).to_matrix().to_4x4()); G(bm, tag=tag)
def flank(poly, x0, x1): return [[(x, y, z) for y, z in poly] for x in (x0, x1)]
def Fl(col, poly, x0, x1, at=(0, 0), r=.03, fn=None, kind="matte", dens=1.0): Lf(col, flank([(y + at[0], z + at[1]) for y, z in poly], x0, x1), r, fn, kind, dens)
IR, IRL, STL, BR, YL = C(78, 84, 112), C(112, 120, 150), C(186, 198, 220), C(232, 174, 78), C(250, 196, 62)
def steel(k): n = fbm(k.P, .35, 3); k.over(lite(k.col), sm(0, .6, n) * .35); k.over(cool(k.col), sm(0, -.6, n) * .4); s = noise(k.P, (.5, .5, 2.6), 8); k.over(lite(lite(k.col)), sm(.5, .72, s) * .35)
def edge(w=.16, a=.6): return lambda k: k.over(lite(lite(k.col)), sm(.2, .75, k.cv) * a) if hasattr(k, "cv") else None
def rivets(col, s, x, pts, r=.075): [Lt(col, [(r * 1.25, 0), (r * 1.1, r * .7), (0, r)], (s * x, y, z), (0, s * PI2, 0), 7, dens=.6) for y, z in pts]
def hz(u, w): t = (u / w) % 1; return sm(.46, .5, t) * sm(1.0, .96, t)
TOP = [(-5.6, 4.42), (-5.12, 4.23), (-4.4, 4.0), (-3.5, 3.85), (-2.4, 3.75), (-1.04, 3.7), (.4, 3.7), (1.73, 3.75), (3.0, 3.85), (4.24, 4.0), (5.4, 4.2), (6.45, 4.46), (7.4, 4.75), (8.32, 5.08), (9.0, 5.35)]
def rail_z(y): return float(np.interp(y, [a for a, _ in TOP], [b for _, b in TOP]))
def kit_item(n, size, note, s=3.0): global S; S = s; item(n, size, note=note, fit=1 / s, nofloor=1)

def RoleGrip():
    kit_item("RoleGrip", 1024, "Trailblazer: шипы и цепи на полозьях, ледовые якоря")
    for s in (-1, 1):
        x = s * 2.6
        for i in range(9):
            y = -8.4 + i * 2.5; Bx(IR, (1.06, .62, .12), (x, y, .62), fn=steel, dens=.8)
            for k in (-1, 1): Bx(IR, (.12, .62, .6), (x + k * .5, y, .36), fn=steel, dens=.7); Lf(STL, [[(x + k * (.52 + a), y + b, z) for a, b in ((-.05, -w), (.13, -w), (.13, w), (-.05, w))] for z, w in ((.44, .26), (.2, .2), (-.04, .03))], .01, steel, dens=.7)
        for y in (-7.1, -2.1, 2.9, 7.9):
            for j in range(5): Tr(STL, .2, .062, (x + s * .56, y - .56 + j * .28, .74 + .04 * (j % 2)), ((PI2 if j % 2 else 0), 0, PI2), 9, 5, steel, dens=.55)
        def strap(k): steel(k); u, z = k.L[:, 1] / S, k.L[:, 2] / S; k.over(YL, hz(u + z * 1.0, 1.7) * (np.abs(k.NL[:, 0]) > .6) * sm(.21, .19, np.abs(z))); k.shadow(line(np.abs(z) - .22, .03) * .5)
        Bx(IR, (.14, 13.6, .58), (s * (X + .06), 1.6, 1.62), fn=strap); rivets(STL, s, X + .13, [(-4.95 + i * 2.62, 1.62) for i in range(6)], .1)
        Bx(IR, (.36, .9, 1.0), (s * (X + .12), 10.6, 1.7), r=.07, fn=steel); Tr(YL, .26, .085, (s * (X + .36), 10.6, 1.95), (0, 0, PI2), 12, 6, kind="candy")
        for k in (-1, 0, 1): Tb(STL, [(s * (X + .3), 10.6 + k * .28, 1.85), (s * (X + .55), 11.4 + k * .36, 1.75), (s * (X + .6), 12.05 + k * .44, 1.25), (s * (X + .55), 12.05 + k * .44, .5)], lambda t: .15 * (1.1 - .95 * t ** 2), 7, 3, steel)
        for k, (y, z) in enumerate(((-11.35, 1.0), (-11.9, 1.6), (-12.1, 2.3))): Bx(IR, (1.0, .36, .36), (x, y + .2, z + .1), r=.06, fn=steel); Lt(STL, [(.21, 0), (.14, .4), (0, .85)], (x, y, z), aim((0, -1, -.75 + k * .4)), 8, steel)

def RoleWarm():
    kit_item("RoleWarm", 1024, "Cozy Cabin: мех и плед на поручнях, медные грелки. Угли — Ember")
    def fur_(k):
        P = k.P + np.stack([noise(k.P, .8, q) for q in (5, 6, 7)], 1) * .35
        for m in (1.0, .5): n = noise(P / np.array([.35, .55, 1.3]) / m, 1.0, 4 + int(m * 4)); k.over(C(200, 170, 160), sm(.1, .55, n) * .55); k.over(WHITE, sm(-.1, -.5, n) * .6)
    def plaid(k): y, z = k.P[:, 1] / S, k.P[:, 2] / S; k.over(C(140, 32, 52), np.maximum(line((y * 2.4) % 1 - .5, .28), line((z * 2.4) % 1 - .5, .28)) * .7); k.over(CREAM, np.maximum(line((y * 2.4 + .25) % 1 - .5, .05), line((z * 2.4 + .25) % 1 - .5, .05)) * .8)
    for s in (-1, 1):
        def drape(y0, y1, n, out, inn, fat, col, fn, wav):
            secs = []
            for i in range(n + 1):
                y = y0 + (y1 - y0) * i / n; z = rail_z(y) + .1; f = fat * (.8 if i in (0, n) else 1 + .12 * math.sin(i * 2.3)); q = .07 * math.sin(i * 1.9 + wav); c = X - .17; secs.append([(s * a, y, b) for a, b in [(c + .22 + f, z - out - q), (c + .24 + f * 1.25, z - out * .5), (c + .2 + f, z + .1), (c, z + .26 + f * .9), (c - .2 - f, z + .1), (c - .24 - f * 1.25, z - inn * .5), (c - .22 - f, z - inn + q), (c - .2, z - inn), (c - .2, z), (c, z + .16), (c + .2, z), (c + .2, z - out)]])
            Lf(col, secs, 0, fn, "felt")
        drape(-4.8, 7.4, 12, .3, .8, .19, C(246, 234, 216), fur_, 0)
        for y in (-2.3, 2.1, 5.6): drape(y - .75, y + .75, 3, .42, 1.0, .26, C(204, 48, 56), plaid, y); [Bl(YL, .12, (s * (X + .33), y + k, rail_z(y) - .34), n=7) for k in (-.55, .55)]
        x = s * (X + .42); Tb(COPPER, [(x, -5.0, 1.62), (x, 2, 1.62), (x, 8.8, 1.62)], .14, 8, 2, metal, "candy"); Tb(COPPER, [(x, 8.8, 1.62), (x, 9.45, 1.8), (x, 9.6, 2.5), (x, 9.6, 5.5)], .15, 8, 4, metal, "candy"); Lt(IR, [(.22, 0), (.36, .12), (.36, .26), (0, .6)], (x, 9.6, 5.6), n=10, fn=seq(steel, snowy(.75))); Tr(BR, .2, .06, (x, 9.6, 4.2), (PI2, 0, 0), 10, 5, kind="candy")
        for y in (-3.2, 1.4, 6.0):
            Lt(COPPER, [(.18, -.98), (.42, -.82), (.48, -.6), (.48, .6), (.42, .82), (.18, .98)], (x, y, 1.62), (PI2, 0, 0), 14, lambda k: (metal(k), k.over(lite(k.col), line((k.W[:, 1] * 14) % 1 - .5, .1) * .3)), "candy"); [Tr(IR, .5, .075, (x, y + k, 1.62), (0, 0, 0), 14, 6, steel) for k in (-.64, .64)]
            Gl(rbox(.18, .9, .4, .03), (x + s * .4, y, 1.64), tag="Ember"); [Bx(IR, (.09, .09, .56), (x + s * .5, y - .42 + k * .28, 1.64), r=.01, dens=.6) for k in range(4)]; [Bx(IR, (.13, 1.08, .11), (x + s * .49, y, 1.64 + k * .26), r=.02, fn=steel, dens=.7) for k in (-1, 1)]; [Bx(IR, (.36, .14, .26), (s * (X + .1), y + k, 1.62), fn=steel, dens=.7) for k in (-.8, .8)]

def RoleTough():
    kit_item("RoleTough", 1024, "Ironclad: клёпаные плиты и бампер с клыками")
    def plate_(k): steel(k); n = fbm(k.P, .5, 7); k.over(C(172, 104, 84), sm(.32, .55, n) * .5); s = noise(k.P, (.4, 2.4, 2.4), 9); k.over(STL, sm(.55, .7, s) * .5)
    for s in (-1, 1):
        ys = [-5.5, -2.6, .3, 3.2, 6.1, 8.95]
        for a, b in zip(ys, ys[1:]): a, b = a + .04, b - .04; Fl(IRL, [(a, 1.36), (a + .16, 1.2), (b - .16, 1.2), (b, 1.36), (b, 2.0), (a, 2.0)], s * X, s * (X + .2), r=.04, fn=plate_); rivets(STL, s, X + .19, [(y, z) for y in (a + .28, b - .28) for z in (1.42, 1.8)], .095)
        for y in ys[1:-1]: Bx(STL, (.18, .34, .96), (s * (X + .24), y, 1.6), r=.05, fn=steel)
        Fl(IRL, [(7.9, 3.45), (9.1, 3.45), (9.1, 5.2), (8.7, 5.0), (7.9, 4.75)], s * X, s * (X + .17), r=.04, fn=plate_); rivets(STL, s, X + .16, [(8.12, 3.7), (8.88, 3.7), (8.12, 4.5), (8.88, 4.88)], .09)
        def eyep(k):
            plate_(k); y, z = k.P[:, 1] / S, k.P[:, 2] / S; dy, dz = (y + 7.35), z - 3.0; r = np.hypot(dy, dz); a = ((np.arctan2(dy, dz) / (2 * PI) * 6 + .5) % 1 - .5) * PI / 3; u, v = r * np.cos(a), np.abs(r * np.sin(a)); k.over(C(58, 62, 92), sm(1.04, 1.0, r)); k.over(CREAM, np.maximum(line(v, .085) * sm(.86, .82, u), np.maximum(line(u - v * .9 - .48, .085), line(u - v * .9 - .22, .07)) * sm(.26, .22, v)) * sm(.92, .88, r)); k.over(YL, line(r - .98, .07)); k.over(YL, hz(y * .9 + z, .8) * sm(1.95, 1.9, z))
        Fl(IRL, [(-9.05, 1.35), (-5.7, 1.35), (-5.7, 4.25), (-6.7, 4.45), (-7.8, 4.55), (-8.7, 4.4), (-9.2, 3.9), (-9.3, 3.2)], s * X, s * (X + .17), r=.04, fn=eyep, dens=1.2); rivets(STL, s, X + .16, [(-8.75, 1.6), (-7.4, 1.6), (-5.95, 1.6), (-5.95, 2.8), (-5.95, 4.0), (-7.0, 4.22), (-8.0, 4.28), (-8.98, 2.6)], .09)
    P_ = [(-3.55, -8.0, 1.75), (-3.5, -9.2, 1.75), (-2.9, -9.95, 1.75), (0, -10.25, 1.75), (2.9, -9.95, 1.75), (3.5, -9.2, 1.75), (3.55, -8.0, 1.75)]
    for a, b in zip(P_, P_[1:]): d = (V(b) - V(a)).normalized() * .12; Br(IR, V(a) - d, V(b) + d, .7, .44, plate_, r=.09)
    Tb(STL, [(x, y - .02, z + .78) for x, y, z in P_[1:-1]], .17, 8, 2, steel)
    for x, y in ((-2.75, -9.98), (-1.0, -10.2), (1.0, -10.2), (2.75, -9.98)): Bx(STL, (.26, .34, 1.2), (x, y + .1, 2.1), r=.05, fn=steel); Lf(C(255, 244, 220), [[(x + a * k, y - .14 + b, z) for a, b in ((-.3, .1), (0, -.26), (.3, .1), (0, .22))] for z, k in ((1.6, 1), (1.1, .82), (.5, .08))], .02, lambda k: k.over(C(214, 170, 140), sm(1.2, 1.6, k.P[:, 2] / S) * .6), "candy")
    for s in (-1, 1): Br(IR, (s * 1.5, -8.9, 1.75), (s * 1.5, -10.1, 1.75), .44, .34, steel)

def RoleHauler():
    kit_item("RoleHauler", 2048, "Freighter: боковые багажники с ящиками, мешками и бочонками")
    for s in (-1, 1):
        x0, x1 = X + .02, X + 1.35; xc = s * (x0 + .66)
        for k in range(3): Br(WOODL * (1, .92, 1.04)[k], (s * (x0 + .24 + k * .44), -4.6, 1.72), (s * (x0 + .24 + k * .44), 8.2, 1.72), .42, .15, boards(9, 0, 1, joint=8), "wood")
        for y in (-4.2, -.1, 4.0, 7.8): Br(IR, (s * (x0 - .02), y, 1.56), (s * x1, y, 1.56), .3, .16, steel); Br(IR, (s * x0, y, 1.15), (s * (x1 - .15), y, 1.5), .2, .14, steel); Br(IR, (s * (x1 + .02), y, 1.5), (s * (x1 + .02), y, 2.62), .18, .18, steel); Bl(YL, .15, (s * (x1 + .02), y, 2.7), n=7)
        for z in (2.1, 2.5): Tb(ROPE, [(s * (x1 + .02), -4.2, z), (s * (x1 + .07), -2.1, z - .1), (s * (x1 + .02), -.1, z), (s * (x1 + .07), 2, z - .1), (s * (x1 + .02), 4, z), (s * (x1 + .07), 6, z - .1), (s * (x1 + .02), 7.8, z)], .07, 5, 1, lambda k: k.shadow(line((k.W[:, 0] * .8 + k.W[:, 1]) % 1 - .5, .2) * .5))
        def crate_(y, L, H, col=WOODL):
            z = 1.8 + H / 2
            def f(k): boards(H * S / 3, np.where(np.abs(k.NL[:, 0]) > .6, 1, 0)[0] if False else 1, 2, joint=0)(k); u = np.where(np.abs(k.NL[:, 0]) > .6, k.L[:, 1] / S / L, k.L[:, 0] / S); w = k.L[:, 2] / S; fr_ = np.maximum(sm(.36, .38, np.abs(u) * (1 if True else 1)), sm(H / 2 - .17, H / 2 - .14, np.abs(w))) * (np.abs(k.NL[:, 2]) < .6); k.over(WOODD * 1.25, fr_ * .85); k.shadow(line(np.abs(u) - .355, .015) * .5 * (np.abs(k.NL[:, 2]) < .6))
            Bx(col, (1.1, L, H), (xc, y, z), r=.05, fn=f, kind="wood", dens=1.1); add(SNOWC, rbox(.9 * S, L * S * .8, .16 * S, .07 * S), sc((xc, y, z + H / 2 + .05)), kind="felt", fn=snow_fn, dens=.6); [rivets(BR, s, X + 1.22, [(y + a * (L / 2 - .12), z + b * (H / 2 - .1)) for a in (-1, 1)], .06) for b in (-1, 1)]
        if s > 0: crate_(-3.1, 1.9, 1.15); crate_(5.7, 2.4, 1.0, WOOD); sacks = (.2, 1.5); by = 3.4; Lt(C(58, 132, 172), [(0, -.62), (.3, -.62), (.34, -.55), (.34, .55), (.3, .62), (0, .62)], (xc, 5.7, 3.2), (PI2, 0, 0), 12, seq(cloth(), lambda k: k.over(CREAM, line(np.abs(k.L[:, 2] / S) - .34, .09))), "felt")
        else: crate_(.9, 2.3, 1.15, WOOD); crate_(6.6, 1.8, 1.25); sacks = (-3.3, -2.0); by = 3.6; Bx(C(196, 58, 60), (.8, 1.1, .7), (xc, .9, 3.35), (0, 0, .2), .06, lambda k: k.over(YL, line(k.L[:, 1], .16 * S)), "candy")
        for i, y in enumerate(sacks): Lt((C(206, 172, 120), C(186, 146, 108))[i], [(.44, 0), (.6, .14), (.63, .5), (.5, .87), (.2, 1.06), (.17, 1.13), (.3, 1.3), (0, 1.22)], (xc, y, 1.78), n=12, fn=lambda k: (cloth()(k), k.shadow(line((k.W[:, 1] * 10 + .3 * noise(k.P, .7, 3)) % 1 - .5, .12) * .25 * sm(.7, 1.0, k.L[:, 2] / S))), kind="felt"); Tr(ROPE, .19, .06, (xc, y, 2.88), (PI2, 0, 0), 9, 5)
        def keg(k): a = (k.W[:, 1] * 12) % 1; k.shadow(sm(.06, .02, np.minimum(a, 1 - a)) * .7); k.over(lite(k.col), (_h1(np.floor(k.W[:, 1] * 12)) > .5) * .3); z = k.L[:, 2] / S; k.over(IRL, np.maximum(line(z - .22, .09), line(z - 1.08, .09)) * (np.abs(k.NL[:, 2]) < .7))
        Lt(WOOD, [(.46, 0), (.56, .3), (.58, .65), (.56, 1.0), (.46, 1.3), (.4, 1.24), (0, 1.24)], (xc, by, 1.79), n=14, fn=keg, kind="wood")

def aero(prof): return [(u, a) for u, a in ((0, 0), (.25, .8), (.6, 1), (1, .05), (1, -.05), (.6, -1), (.25, -.8))]
def panel(k): k.shadow(line((k.P[:, 1] / S / 2.6) % 1 - .5, .02) * .55); k.over(WHITE, line((k.P[:, 1] / S / 2.6 + .03) % 1 - .5, .02) * .4); n = fbm(k.P, .2, 4); k.shadow(sm(.1, .7, n) * .15)
def swift_body():
    for s in (-1, 1): Lf(WHITE, [[(s * (X - .04 + a * w), y, (z0 + z1) / 2 + b * (z1 - z0) / 2) for a, b in ((0, -1), (.6, -.85), (1, -.25), (1, .3), (.6, .88), (0, 1))] for y, w, z0, z1 in ((-8.6, .02, 1.55, 1.7), (-7.2, .24, 1.35, 1.9), (-4.5, .46, 1.22, 2.0), (0, .55, 1.18, 2.02), (5, .46, 1.2, 2.0), (9, .26, 1.32, 1.92), (12.2, .02, 1.58, 1.72))], .0, panel, "candy")
def swift_trim():
    for s in (-1, 1):
        sec = lambda y0, y1, z, t, dx: [(s * (X - .1 + dx + a * t), y0 + (y1 - y0) * u, z) for u, a in aero(0)]; Lf(WHITE, [sec(6.2, 9.3, 4.35, .16, 0), sec(7.5, 10.4, 5.4, .14, .12), sec(9.2, 11.6, 6.7, .11, .3), sec(10.4, 12.3, 7.4, .07, .4)], 0, panel, "candy", 1.2)
        wing = lambda x, y0, y1, z, t: [(s * x, y0 + (y1 - y0) * u, z + a * t) for u, a in aero(0)]; Lf(WHITE, [wing(X - .1, -8.4, -6.0, 1.75, .15), wing(X + .8, -7.8, -5.9, 1.66, .12), wing(X + 1.5, -7.0, -5.8, 1.6, .07)], 0, panel, "candy", 1.2)
def SwiftBody(): kit_item("SwiftBody", 512, "Comet: обтекатели, цвет скина"); swift_body()
def SwiftTrim(): kit_item("SwiftTrim", 512, "Comet: плавники и крылышки, цвет отделки скина"); swift_trim()
def RoleSwift():
    kit_item("RoleSwift", 512, "Comet: молнии, кромки и выхлоп поверх обтекателей")
    for s in (-1, 1):
        for i, (y, L, o) in enumerate(((-5.2, 5.0, .0), (.6, 4.8, .06), (6.0, 2.8, -.12))): Fl(BR, [(y, 1.5), (y + L * .55, 1.5), (y + L * .5, 1.62), (y + L, 1.66), (y + L * .42, 1.82), (y + L * .47, 1.70), (y, 1.72)], s * (X + .3), s * (X + .54 + o), r=.01, fn=lambda k: k.over(lite(lite(k.col)), sm(1.6, 1.75, k.P[:, 2] / S) * .6), kind="candy")
        sec = lambda y0, y1, z, t, dx: [(s * (X - .1 + dx + a * t), y0 + (y1 - y0) * u, z) for u, a in aero(0)]; Lf(BR, [sec(10.35, 12.35, 7.36, .12, .4), sec(10.8, 12.5, 7.65, .08, .43)], 0, None, "candy"); Bx(BR, (.16, 1.55, .7), (s * (X + 1.5), -6.35, 1.66), r=.05, kind="candy")
        for k in range(3): Lt(STL, [(.14, 0), (.2, .1), (.2, .92), (.16, 1.05), (.12, .95), (.12, .7), (0, .7)], (s * (X + .3), 9.55 + k * .02, 1.28 + k * .38), (-PI2, 0, 0), 11, lambda q: (steel(q), q.over(C(60, 48, 78), (q.L[:, 2] / S < .85) * (np.hypot(q.L[:, 0], q.L[:, 1]) / S < .125) * (q.L[:, 2] / S > .3)), q.over(C(150, 90, 170), sm(.7, 1.0, q.L[:, 2] / S) * .5)))

def PartJet():
    kit_item("PartJet", 1024, "Реактивная турбина на корме", 4.0); c = (0, 13.2, 6.0); OG = C(244, 122, 50); E = (-PI2, 0, 0)
    def shell(k): y = k.L[:, 2] / S; steelish = fbm(k.P, .25, 4); k.shadow(sm(.1, .7, steelish) * .25); k.over(C(255, 246, 232), np.maximum(line(y + 1.6, .24), line(y - .9, .12))); k.over(C(255, 246, 232), sm(.05, -.02, np.abs(np.abs((k.W[:, 1] * 8) % 1 - .5) * 1.0 - (y + .35) * .8) - .10) * (np.abs(y + .35 - .32) < .34) * .0); k.over(C(70, 66, 92), sm(1.9, 2.15, y) * .8); k.over(C(150, 90, 150), line(y - 2.1, .25) * .45); k.shadow(line((k.W[:, 1] * 8) % 1 - .5, .025) * .5); k.over(C(44, 36, 62), (np.hypot(k.L[:, 0], k.L[:, 1]) / S < 1.52) * (y < -1.0) * .7)
    Lt(OG, [(0, -1.4), (1.42, -1.4), (1.42, -2.2), (1.5, -2.95), (1.62, -3.06), (1.78, -2.95), (1.94, -2.5), (2.0, -1.6), (2.0, 1.2), (1.8, 2.2), (1.42, 3.0), (1.26, 3.02), (1.42, 2.0), (1.42, 1.5)], c, E, 26, shell, "candy", 1.2)
    Lt(STL, [(1.48, -3.0), (1.6, -3.14), (1.76, -3.02), (1.8, -2.8), (1.7, -2.8)], c, E, 26, steel, dens=.9); [Lt(IR, [(1.98, y - .14), (2.1, y - .1), (2.1, y + .1), (1.98, y + .14)], c, E, 24, steel, dens=.7) for y in (-.5, 1.35)]
    Lt(BR, [(0, -3.0), (.3, -2.85), (.52, -2.35), (.55, -1.7), (0, -1.6)], c, E, 14, lambda k: k.over(C(214, 60, 54), line((k.W[:, 1] + k.L[:, 2] / S * .5) * 2 % 1 - .5, .3) * .9), "candy")
    for i in range(12):
        a = 2 * PI * i / 12; M = Matrix.Translation(sc(c)) @ Matrix.Rotation(-a, 4, 'Y'); bm = loft([[(r * S, y * S, z * S) for y, z in ((-2.25, -w), (-2.18, -w), (-1.75, w), (-1.82, w))] for r, w in ((.45, .10), (1.42, .24))]); bm.transform(M); add(STL, bm, kind="matte", fn=steel, dens=.8)
    Gl(lathe([(.72, 2.35), (1.3, 2.3), (1.26, 2.55), (.72, 2.65)], 20), c, E, tag="JetCore"); Lt(IR, [(.78, 1.6), (.72, 2.5), (.3, 3.4), (0, 3.6)], c, E, 14, lambda k: (steel(k), k.over(C(255, 130, 60), sm(2.3, 2.7, k.L[:, 2] / S) * sm(3.4, 2.7, k.L[:, 2] / S) * .6)))
    for s in (-1, 1):
        Lf(OG, [[(s * x, 13.2 + y, 6 + dz + z) for y, z in ((a, -t), (b, -t * .8), (b, t * .8), (a, t))] for x, a, b, dz, t in ((1.9, -1.4, 1.3, 0, .15), (3.3, .1, 1.6, .5, .09))], .03, lambda k: k.over(C(255, 246, 232), sm(2.85, 2.95, np.abs(k.P[:, 0]) / S)), "candy")
        for a, b in (((1.2, 12.3, 4.6), (1.8, 12.0, 2.6)), ((1.2, 14.0, 4.6), (1.8, 13.2, 2.6))): Br(IR, (s * a[0], a[1], a[2]), (s * b[0], b[1], b[2]), .34, .3, steel)
        Bx(IR, (.9, 2.1, .34), (s * 1.8, 12.6, 2.5), r=.07, fn=steel); [Lt(BR, [(.17, 0), (.15, .1), (0, .13)], (s * 1.8, y, 2.66), n=6, dens=.6) for y in (11.85, 13.35)]
        Lt(C(212, 52, 54), [(0, -1.1), (.4, -1.0), (.52, -.8), (.52, .8), (.4, 1.0), (0, 1.1)], (s * 1.15, 12.6, 3.6), (PI2, 0, 0), 14, lambda k: (k.over(CREAM, line(k.L[:, 2] / S, .3)), k.over(C(48, 40, 66), sm(.03, 0, np.abs(k.L[:, 2] / S) + np.abs((k.W[:, 1] * 6) % 1 - .5) * .3 - .10))), "candy"); Tb(C(70, 66, 92), [(s * 1.15, 11.6, 3.9), (s * 1.5, 11.0, 4.5), (s * 1.6, 11.7, 5.3)], .11, 7, 4)
    Lf(OG, [[(x, 13.2 + y, 7.9) for x, y in ((-.15, -1.2), (.15, -1.2), (.15, 1.4), (-.15, 1.4))], [(x, 13.2 + y, 9.3) for x, y in ((-.08, .5), (.08, .5), (.08, 1.8), (-.08, 1.8))]], .03, lambda k: (k.over(C(255, 246, 232), sm(8.75, 8.85, k.P[:, 2] / S)), snowy(.9)(k)), "candy"); Bx(IR, (4.6, .55, .44), (0, 12.6, 2.9), r=.08, fn=lambda k: (steel(k), k.over(YL, hz(k.L[:, 0] / S + k.L[:, 2] / S, .7) * .95)))
    Lt(CREAM, [(0, 0), (.3, 0), (.34, .06), (.3, .12), (0, .1)], (1.05, 11.9, 7.62), (R(35), R(25), 0), 14, lambda k: (k.over(C(214, 60, 54), sm(.1, .2, k.L[:, 0] / S) * (np.hypot(k.L[:, 0], k.L[:, 1]) / S < .26)), k.over(C(44, 36, 62), line(k.L[:, 0] - k.L[:, 1] * .6, .10) * (k.L[:, 0] > 0) * (np.hypot(k.L[:, 0], k.L[:, 1]) / S < .24))), "candy", 1.2)

def PartHuskies():
    kit_item("PartHuskies", 1024, "Собачья упряжка: потяг и шлейки на шесть собак", 4.0); RDC = C(212, 50, 58)
    def web(k): k.over(lite(k.col), line((k.W[:, 0] / S * 3.2) % 1 - .5, .12) * .35); k.shadow(line(np.abs((k.W[:, 1] * 2) % 1 - .5) - .3, .05) * .4)
    Tb(RDC, [(0, -11.6, 2.9), (0, -14, 2.2), (0, -18, 1.9), (0, -23.0, 1.9)], .13, 7, 3, lambda k: k.over(CREAM, line((k.W[:, 0] / S * 1.1 + k.W[:, 1]) % 1 - .5, .18))); Tr(BR, .32, .1, (0, -11.6, 2.95), (0, 0, 0), 12, 6, kind="candy")
    for y in (-14.2, -18.2, -22.2):
        Bl(BR, .22, (0, y + 1.6, 2.0), n=8)
        for s in (-1, 1):
            x = s * 1.35; Tb(ROPE, [(0, y + 1.6, 2.0), (x * .7, y + 1.9, 2.3), (x, y + 1.5, 2.85)], .075, 5, 2); Tb(ROPE, [(0, y - 1.2, 1.95), (x * .6, y - 1.3, 2.3), (x, y - 1.3, 2.4)], .065, 5, 2)
            for yy, r in ((y - 1.05, .94), (y + .25, .87)): Tr(RDC, r, .12, (x, yy, 2.32), (0, 0, 0), 18, 6, web, "felt")
            Bx(RDC, (.3, 2.9, .14), (x, y + .1, 3.24), (R(-3), 0, 0), .05, lambda k: k.over(BR, np.maximum(line(np.abs(k.L[:, 1] / S) - .5, .12), line(np.abs(k.L[:, 1] / S) - 1.2, .12))), "felt"); [Bl(BR, .15, (x, yy, 2.32 - r), n=7) for yy, r in ((y - 1.05, .94), (y + .25, .87))]

def Rifle():
    kit_item("Rifle", 1024, "Винтовка с прицелом: ствол в -Y", 14.0); GM, WD = C(84, 90, 122), C(178, 104, 62)
    def ovs(y, zc, w, h, n=10, p=2.6): return [(w / 2 * math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)), y, zc + h / 2 * math.copysign(abs(math.sin(a)) ** (2 / p), math.sin(a))) for a in [2 * PI * (i + .5) / n for i in range(n)]]
    def wd(k): P = k.P; n = noise(P, (.5, .06, .5), 5); k.over(cool(k.col), sm(.0, .5, n) * .55); k.over(lite(k.col), sm(-.05, -.5, n) * .5); y = P[:, 1] / S; k.shadow(line((np.sin(P[:, 2] * .9 + n * 1.4)), .2) * .12); k.over(C(120, 60, 50), sm(.1, .0, np.abs(np.abs(y + .75) - .42) - .03) * 0)
    ST = [(2.2, .27, .27, .62), (2.0, .3, .29, .6), (1.6, .37, .29, .5), (1.25, .42, .25, .36), (1.02, .45, .24, .29), (.86, .47, .27, .31), (.6, .47, .32, .32), (-.2, .47, .32, .3), (-.9, .49, .29, .25), (-1.5, .53, .25, .19), (-1.66, .55, .17, .1)]
    def wood_(k): wd(k); y, z = k.P[:, 1] / S, k.P[:, 2] / S; g = np.maximum(line(((y + z) * 16) % 1 - .5, .2), line(((y - z) * 16) % 1 - .5, .2)); k.shadow(g * sm(.03, 0, np.abs(y + .85) - .45) * sm(.02, 0, np.abs(z - .47) - .07) * .6)
    Lf(WD, [ovs(*q) for q in ST], 0, wood_, "wood", 1.1); Tb(WD, [(0, .98, .44), (0, 1.06, .24), (0, 1.17, .06), (0, 1.21, -.04)], lambda t: .125 - .015 * math.sin(t * PI), 9, 2, wd, "wood"); Lf(C(60, 52, 74), [ovs(2.2, .27, .29, .65), ovs(2.31, .27, .27, .62)], 0, None)
    Lf(GM, [ovs(*q, 8, 3.4) for q in ((.88, .6, .16, .18), (.78, .62, .24, .27), (-.2, .62, .25, .28), (-.34, .63, .19, .2))], 0, steel); Bx(C(44, 38, 60), (.03, .42, .11), (.12, .22, .66), r=.005); Bx(BR, (.03, .30, .06), (.127, .22, .65), r=.01, kind="candy")
    Lt(GM, [(.1, .28), (.095, .6), (.075, 1.0), (.068, 2.2), (.105, 2.23), (.105, 2.45), (.09, 2.48), (.045, 2.48), (.045, 2.4), (0, 2.4)], (0, 0, .64), (PI2, 0, 0), 14, lambda k: (steel(k), k.over(C(44, 38, 60), line(np.abs(k.L[:, 2] / S - 2.34) - .045, .02) * (np.abs(k.NL[:, 2]) < .5)), k.over(BR, line(k.L[:, 2] / S - 2.2, .03)), k.over(C(36, 30, 50), (np.hypot(k.L[:, 0], k.L[:, 1]) / S < .05) * (k.L[:, 2] / S > 2.3))), "matte"); Br(C(60, 52, 74), (0, -1.66, .59), (0, -1.5, .59), .2, .16)
    Bx(GM, (.12, .18, .08), (0, -2.05, .70), r=.015); Lf(C(214, 60, 54), [[(-.02, -2.08, .72), (.02, -2.08, .72), (.02, -2.02, .72), (-.02, -2.02, .72)], [(-.014, -2.07, .85), (.014, -2.07, .85), (.014, -2.03, .85), (-.014, -2.03, .85)]], 0, None, "candy")
    Lt(C(66, 60, 88), [(0, -.62), (.125, -.62), (.14, -.7), (.165, -.7), (.17, -.5), (.15, -.45), (.095, -.3), (.095, .3), (.13, .4), (.145, .44), (.145, .64), (.12, .67), (.1, .62), (0, .62)], (0, .1, .96), (-PI2, 0, 0), 16, lambda k: (steel(k), k.over(BR, line(k.L[:, 2] / S + .5, .03)), (lambda r, y: (k.over(C(96, 196, 246), sm(.13, .12, r) * (np.abs(k.NL[:, 2]) > .6)), k.over(WHITE, line(k.L[:, 0] / S - k.L[:, 1] / S * .6 - .03, .025) * sm(.12, .11, r) * (np.abs(k.NL[:, 2]) > .6) * .8)))(np.hypot(k.L[:, 0], k.L[:, 1]) / S, k.L[:, 2] / S)), "candy", 1.2)
    for c, e in (((0, .1, 1.04), (0, 0, 0)), ((.08, .1, .96), (0, PI2, 0))): Lt(GM, [(.065, 0), (.065, .06), (.08, .07), (.08, .13), (0, .14)], c, e, 10, lambda k: k.over(C(214, 60, 54), (k.NL[:, 2] > .7) * sm(.05, .04, np.hypot(k.L[:, 0], k.L[:, 1]) / S)), dens=.8)
    for y in (-.13, .33): Tr(BR, .115, .025, (0, y, .96), (0, 0, 0), 12, 5, kind="candy"); Bx(GM, (.14, .11, .14), (0, y, .8), r=.02, fn=steel)
    Tb(STL, [(.08, .62, .64), (.2, .64, .62), (.31, .68, .52)], .036, 7, 2, steel); Bl(C(60, 52, 74), .078, (.325, .69, .49), n=9); Tb(GM, [(0, .77, .34), (0, .75, .19), (0, .6, .13), (0, .4, .15), (0, .32, .32)], .032, 6, 3, steel); Tb(STL, [(0, .56, .34), (0, .52, .27), (0, .55, .2)], .026, 6, 2)
    Bx(GM, (.2, .42, .14), (0, .1, .29), r=.03, fn=steel); add(C(150, 92, 66), loft([[(x + dx, y, z + dz) for dx, dz in ((-.016, -.08), (.016, -.08), (.016, .08), (-.016, .08))] for x, y, z in ((-.0, 1.85, -.03), (-.05, 1.3, -.2), (-.07, .8, -.27), (-.07, .3, -.27), (-.06, -.2, -.17), (-.05, -.7, .02), (0, -1.25, .36))]), scale=S, kind="felt", fn=lambda k: k.over(CREAM, line((k.P[:, 1] * .9) % 1 - .5, .25) * 0), dens=.8)
    [Lt(BR, [(0, -.03), (.06, -.03), (.06, .03), (0, .03)], (0, y, z), (0, PI2, 0), 9, None, "candy", .8) for y, z in ((1.85, -.0), (-1.25, .40))]; Lt(BR, [(0, 0), (.11, 0), (.11, .02), (0, .03)], (-.145, 1.75, .3), (0, -PI2, 0), 14, lambda k: k.over(C(214, 60, 54), sm(.05, .04, np.hypot(k.L[:, 0], k.L[:, 1]) / S) * 1.0), "candy")
ALL = {f.__name__: f for f in (RoleGrip, RoleWarm, RoleTough, RoleHauler, RoleSwift, SwiftBody, SwiftTrim, PartJet, PartHuskies, Rifle)}
def overlay(D, n):
    """белая раскраска -> полупрозрачная: тень тёмным, блик белым; под ней цвет скина"""
    f = os.path.abspath(os.path.join(D, f"T_{n}.png")); im = bpy.data.images.load(f, check_existing=False); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(-1, 4); L = a[:, :3].mean(1); o = np.empty_like(a); b = float(np.percentile(L[a[:, 3] > .5] if (a[:, 3] > .5).any() else L, 70)); d = np.clip((b - L) / b * 1.15, 0, .85); g = np.clip((L - b) / max(.02, 1 - b), 0, 1) * .22; o[:, :3] = np.where((d > 0)[:, None], np.array([.16, .10, .30], np.float32), 1); o[:, 3] = np.maximum(d, g)
    t = bpy.data.images.new("ov" + n, w, h, alpha=True); t.pixels.foreach_set(o.ravel()); t.filepath_raw = f; t.file_format = 'PNG'; t.save()
if __name__ == "__main__": soften(); run(ALL); D_ = sys.argv[sys.argv.index("--") + 1]; [overlay(D_, n) for n in ("SwiftBody", "SwiftTrim") if n in ITEMS]
