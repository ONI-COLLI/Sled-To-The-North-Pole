"""Рисованный финиш: арка «NORTH POLE», полосатый столб, домик Санты.
sh blender/roadside_all.sh blender/paint_north.py Models/NorthPainted ПАПКА_ЛОГОВ NorthPoleArch NorthPole SantaHouse
Места — как у прежнего раздела Models.North (их читает TrackGen): перёд в -Y, низ на z = 0. Буквы вылеплены, табличка SurfaceGui больше не нужна.
Огни: "" жёлтые, BRed, BBlue, BGreen — лампочки, Window — окна дома."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_wonders import *
from paint_biomes import present, brickfn
from paint_candy import stripes
BRICK = C(156, 84, 76)
_fr, _solid, STACK = fr, solid, []
class fr(_fr):
    """рамка, которая переносит и невидимые стенки"""
    def __enter__(s): STACK.append(s.M); return super().__enter__()
    def __exit__(s, *a): STACK.pop(); return super().__exit__(*a)
def solid(x, y, z, sx, sy, sz, rot=(0, 0, 0)):
    M = Tm((x, y, z), rot)
    for F in reversed(STACK): M = F @ M
    _solid(*M.translation, sx, sy, sz, tuple(M.to_euler()))
LAYOUT = {"NorthPoleArch": ["NorthPoleArch", "ArchSign"], "SantaHouse": ["SantaHouse", "SantaYard"]}
CN = C(222, 48, 58); CW_ = C(255, 246, 236); PINE, PINED = C(48, 138, 98), C(24, 90, 82); NAVY = C(44, 58, 112); DOOR = C(44, 132, 92)
def cane(p, turns=1.0): return seq(stripes([(CN, .40), (CW_, .16), (C(244, 104, 110), .08), (CW_, .36)], p, turns), lambda k: k.shadow(sm(.1, .7, fbm(k.P, .4, 3)) * .15))
def needles(k):
    P = k.P + np.stack([noise(k.P, 1.4, s) for s in (5, 6, 7)], 1) * .25; e, h, _ = vor(P / [1, 1, .6], .62, 3); k.over(PINED, (h < .4) * .6); k.over(C(96, 182, 118), (h > .62) * .55); k.over(C(16, 62, 66), sm(.12, .02, e) * .55); k.over(SNOWB, sm(.66, .74, k.N[:, 2] + .3 * noise(k.P, .9, 6))); k.over(SNOWC, sm(.76, .92, k.N[:, 2] + .3 * noise(k.P, .9, 6)))
def starbm(R, d, r=.12): return prism([(math.sin(i * PI / 5) * (R if i % 2 == 0 else R * .48), math.cos(i * PI / 5) * (R if i % 2 == 0 else R * .48)) for i in range(10)], d, r)
GL = {"N": [[(0, 0), (0, 1)], [(.06, .94), (.94, .06)], [(1, 0), (1, 1)]], "O": [[(.5 + .5 * math.cos(a), .5 + .5 * math.sin(a)) for a in [2 * PI * i / 12 for i in range(13)]]], "R": [[(0, 0), (0, 1), (.62, 1), (.95, .88), (.95, .62), (.62, .48), (0, .48)], [(.5, .48), (1, 0)]], "T": [[(0, 1), (1, 1)], [(.5, 1), (.5, 0)]],
      "H": [[(0, 0), (0, 1)], [(1, 0), (1, 1)], [(0, .5), (1, .5)]], "P": [[(0, 0), (0, 1), (.62, 1), (.95, .88), (.95, .60), (.62, .46), (0, .46)]], "L": [[(0, 1), (0, 0), (.9, 0)]], "E": [[(.92, 1), (0, 1), (0, 0), (.92, 0)], [(0, .5), (.75, .5)]]}
def seg_tube(P, r, n=8):
    """труба с острыми углами: на каждом изломе сечение ставится по биссектрисе; плоская сзади"""
    P = [V((x, 0, z)) for x, z in P]; bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []; L = 0; closed = (P[0] - P[-1]).length < 1e-4
    for i, p in enumerate(P):
        a = (p - P[i - 1]).normalized() if i else ((P[-1] - P[-2]).normalized() if closed else (P[1] - p).normalized()); b = (P[i + 1] - p).normalized() if i < len(P) - 1 else ((P[1] - P[0]).normalized() if closed else a); t = (a + b).normalized(); s = V((t.z, 0, -t.x)); m = min(1 / max(.35, s.dot(V((b.z, 0, -b.x)))), 1.7); e = r * .55 if not closed else 0; q = p - t * e if i == 0 else (p + t * e if i == len(P) - 1 else p)
        L += (p - P[i - 1]).length if i else 0; g.append(([bm.verts.new(q + s * r * m * math.cos(c) + V((0, -1, 0)) * r * .85 * math.sin(c)) for c in [2 * PI * j / n for j in range(n)]], L))
    for (x, u), (y, v) in zip(g, g[1:]):
        for j in range(n):
            f = bm.faces.new((x[j], y[j], y[(j + 1) % n], x[(j + 1) % n]))
            for l, w in zip(f.loops, ((u, j / n), (v, j / n), (v, (j + 1) / n), (u, (j + 1) / n))): l[W] = (*w, 0)
    if not closed: bm.faces.new(g[0][0]); bm.faces.new(g[-1][0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def letters(text, c, h, r, a=0.0, wr=.72, gap=.42, fn=None, col=CREAM, dens=.9):
    """вылепленная надпись, середина в c, лицом в -Y (a = PI — назад)"""
    w = h * wr; step = w + h * gap; L = sum(step if ch != " " else step * .62 for ch in text) - h * gap; x = -L / 2
    with fr(c, (0, 0, a)):
        for ch in text:
            if ch == " ": x += step * .62; continue
            for st in GL[ch]: add(col, seg_tube([(x + u * w, (v - .5) * h) for u, v in st], r), kind="candy", fn=fn or cane(r * 4.2), dens=dens)
            x += step
def lamps(pts, r=.42, tags=("BRed", "", "BBlue", "BGreen")):
    for i, p in enumerate(pts): G(ball(r, 7, 5), p, scale=(1, 1, 1.25), tag=tags[i % 4]); add(C(60, 74, 90), lathe([(r * .5, 0), (r * .55, r * .5), (0, r * .6)], 6), V(p) + V((0, 0, r * 1.05)), kind="matte", dens=.5)
def bell(c, R_, a=0):
    with fr(c, (0, a, 0)):
        add(GOLD, lathe([(0, 0), (.32 * R_, -.02 * R_), (.55 * R_, -.3 * R_), (.66 * R_, -1.0 * R_), (.98 * R_, -1.5 * R_), (1.04 * R_, -1.68 * R_), (.9 * R_, -1.66 * R_), (.5 * R_, -1.0 * R_), (0, -.9 * R_)], 16), kind="candy", fn=lambda k: (k.over(C(214, 140, 50), line(k.L[:, 2] / R_ + 1.32, .06) * .8), k.over(C(214, 140, 50), line(k.L[:, 2] / R_ + .5, .05) * .8), top_snow(.8)(k))); add(IRON, ball(.24 * R_, 9, 6), (0, 0, -1.72 * R_), kind="candy", dens=.6); add(CN, torus(.3 * R_, .11 * R_, 10, 6), (0, 0, .2 * R_), kind="candy", dens=.6)
def bow(c, s, a=0, col=CN):
    with fr(c, (0, 0, a)):
        for e in (-1, 1): add(col, tube([(0, 0, 0), (e * s * .6, -.1 * s, s * .5), (e * s * 1.05, 0, s * .2), (e * s * .65, .05 * s, -s * .15), (0, 0, 0)], lambda t: s * (.10 + .14 * math.sin(PI * t)), 7, 3), kind="candy", dens=.7); bar((e * s * .1, 0, -s * .1), (e * s * .6, -.05 * s, -s * 1.25), s * .3, s * .08, col, lambda k: None, .02, .7, "candy")
        add(col, ball(s * .24, 9, 6), (0, -.08 * s, .02 * s), kind="candy", dens=.6)

def NorthPoleArch():
    item("NorthPoleArch", 2048, note="Арка на финише: ворота 104 через дорогу"); X0, H = 52.0, 30.0
    for s in (-1, 1):
        x = s * X0; [stone(sz, (x + dx, dy, .8), (0, 0, a), 7 + i + s, 18, ICE1, 1.6, .5) for i, (sz, dx, dy, a) in enumerate((((3.0, 2.8, 1.8), 0, .3, .4), ((1.7, 1.5, 1.3), s * -3.4, -1.2, 1.1), ((1.5, 1.6, 1.0), s * 2.8, -1.8, 2.0)))]
        add(CW_, tube([(x, 0, .5), (x, 0, H * .5), (x, 0, H + 2)], 2.0, 14, 6), kind="candy", fn=cane(7.0), dens=.8); solid(x, 0, H / 2, 4.2, 4.2, H + 4)
        for z, r in ((3.2, 2.5), (H + 1.4, 2.6)): add(GOLD, lathe([(0, -.6), (r, -.6), (r + .15, -.35), (r + .15, .35), (r, .6), (0, .6)], 16), (x, 0, z), kind="candy", fn=lambda k: (k.shadow(line((k.W[:, 1] * 16) % 1 - .5, .18) * .35), top_snow(.8)(k)), dens=.7)
        add(CN, ball(2.7, 16, 10), (x, 0, H + 4.3), kind="candy", fn=lambda k: (k.over(CW_, line(k.L[:, 2], .5)), k.over(GOLD, line(np.abs(k.L[:, 2]) - .72, .12)), top_snow(.62)(k)), dens=.8); puff((x, 0, H + 6.3), 1.7, .8, 11); add(GOLD, lathe([(.5, 0), (.4, 1.2), (0, 1.3)], 8), (x, 0, H + 6.6), kind="candy", dens=.6); G(starbm(2.7, .8, .16), (x, 0, H + 10.2))
        wreath((x, -2.35, 17.5), 2.3); bow((x, -3.0, 19.6), 1.5); wreath((x, 2.35, 17.5), 2.3, PI); bow((x, 3.0, 19.6), 1.5, PI)
        [present((x + s * dx, dy, -.1), sz, h, c1, c2, a, p) for dx, dy, sz, h, c1, c2, a, p in ((5.6, -1.0, 3.6, 3.2, C(66, 138, 214), CREAM, .3, 2), (5.0, 2.6, 2.8, 4.0, C(56, 154, 100), GOLD, -.2, 1), (8.6, 1.4, 2.6, 2.2, CN, GOLD, .7, 0))]; drift((x + s * 3, 1.5, 0), 9, 5.5, 1.1, 3 + s)
        lantern((x - s * 2.9, 0, 12.2), 1.5, .9); bar((x - s * 1.6, 0, 14.6), (x - s * 3.2, 0, 14.6), .35, .35, IRON, iron_fn, kind="matte")
    P_ = [V((-X0 + 2 * X0 * t, 0, H + 1.0 + 8.0 * math.sin(PI * t))) for t in np.linspace(.022, .978, 27)]
    bm = tube(P_, lambda t: 1.75 + .22 * math.sin(t * 150), 10, 1); add(PINE, bm, kind="matte", fn=needles, dens=.7)
    for q in P_[2:-2:2]: puff((q.x, 0, q.z + 1.25), 1.5, .55, 9)
    lamps([V((q.x, dy, q.z - .75)) for i, q in enumerate(P_[1:-1]) for dy in ((-1.75, 1.75) if i % 2 == 0 else (1.75, -1.75))][:50], .5)
    for t in (.12, .19, .81, .88): z = H + 1 + 8 * math.sin(PI * t); add(GOLD if t in (.12, .88) else C(66, 138, 214), ball(1.0, 12, 8), (-X0 + 2 * X0 * t, 0, z - 3.2), kind="candy", fn=lambda k: k.over(CW_, line(k.L[:, 2], .22)), dens=.7); rod((-X0 + 2 * X0 * t, 0, z - 2.3), (-X0 + 2 * X0 * t, 0, z - 1.2), .08, GOLD, 5)
def ArchSign():
    item("ArchSign", 2048, note="Доска NORTH POLE на арке финиша"); H = 30.0
    bw, bh, zc = 54.0, 10.4, 26.0
    add(NAVY, rbox(bw, 1.2, bh, .3), (0, 0, zc), kind="wood", fn=seq(boards(bh / 5, 0, 2, joint=0), lambda k: (k.over(C(76, 104, 176), sm(.1, .6, fbm(k.P, .16, 4)) * .5), k.over(CW_, sm(.04, -.03, dots(k, 2.6, .13, 5, .06, .8)[0]) * .9), k.over(SNOWB, sm(-3.6, -5.0, k.L[:, 2] + .7 * noise(k.P, .35, 3)) * .85))), dens=.75)
    for e in (-1, 1): log((-bw / 2 - 1.0, 0, zc + e * (bh / 2 + .3)), (bw / 2 + 1.0, 0, zc + e * (bh / 2 + .3)), .95, CW_, 10, cane(5.5), .7, "candy"); log((e * (bw / 2 + .3), 0, zc - bh / 2 - .8), (e * (bw / 2 + .3), 0, zc + bh / 2 + .8), .95, CW_, 10, cane(5.5), .7, "candy"); [add(GOLD, ball(1.35, 11, 7), (e * (bw / 2 + .3), 0, zc + g * (bh / 2 + .3)), kind="candy", dens=.6) for g in (-1, 1)]
    ledge(-bw / 2, bw / 2, 0, zc + bh / 2 + 1.1, 1.7, 1.1, seed=4); icicles(-bw / 2 + 1, bw / 2 - 1, 0, zc - bh / 2 - 1.1, 26, 5, lo=.8, hi=2.4)
    for a in (0, PI): letters("NORTH POLE", (0, -.95 if a == 0 else .95, zc), 6.1, .62, a, .56, .27, lambda k: (k.over(GOLD, line((k.W[:, 0] / 2.6 + k.W[:, 1]) % 1 - .5, .16) * .0), k.over(C(255, 214, 120), sm(.2, -.6, k.L[:, 2] / 3.2) * .55)), C(255, 240, 214), 1.0)
    for s in (-1, 1): z = H + 1 + 8 * math.sin(PI * (.5 + s * 19 / 104)); rope((s * 19, 0, zc + bh / 2 + 1.1), (s * 19, 0, z - 1), .22)
    bell((-1.7, -.6, H + 6.6), 1.5, .3); bell((1.7, -.6, H + 6.6), 1.5, -.3); bow((0, -1.6, H + 7.2), 1.9); G(starbm(3.0, .9, .18), (0, 0, H + 13.2)); add(GOLD, lathe([(.7, 0), (.5, 1.3), (0, 1.4)], 8), (0, 0, H + 10.2), kind="candy", dens=.6)

def NorthPole():
    item("NorthPole", 1024, note="Столб Северного полюса"); drift((0, 0, 0), 5.6, 5.2, 1.7, 3); H = 20.5
    add(CW_, tube([(0, 0, .5), (0, 0, 10), (0, 0, H)], 1.45, 14, 6), kind="candy", fn=cane(5.0)); solid(0, 0, H / 2, 3, 3, H)
    for z, r in ((2.0, 1.95), (H, 1.95)): add(GOLD, lathe([(0, -.5), (r, -.5), (r + .12, -.3), (r + .12, .3), (r, .5), (0, .5)], 16), (0, 0, z), kind="candy", fn=lambda k: (k.shadow(line((k.W[:, 1] * 14) % 1 - .5, .18) * .35), top_snow(.8)(k)), dens=.8)
    def globe(k):
        n = fbm(k.L, .55, 6); k.over(C(74, 168, 226), np.ones(len(n))); k.over(C(120, 196, 236), sm(-.1, -.5, n)); k.over(C(110, 184, 112), sm(.08, .13, n)); k.over(C(70, 140, 98), sm(.3, .5, n) * .7); w = sm(1.05, 1.25, k.L[:, 2] + .3 * noise(k.L, 1.4, 3)); k.over(SNOWB, w); k.over(SNOWC, sm(1.3, 1.6, k.L[:, 2] + .3 * noise(k.L, 1.4, 3))); k.over(SNOWC, sm(-1.5, -1.75, k.L[:, 2]))
    add(C(74, 168, 226), ball(2.15, 18, 11), (0, 0, H + 2.4), (0, R(16), 0), kind="candy", fn=globe, dens=1.2); add(GOLD, torus(2.45, .16, 26, 6), (0, 0, H + 2.4), (0, R(16), 0), kind="candy", dens=.7); G(starbm(2.4, .8, .15), (0, 0, H + 7.5)); add(GOLD, lathe([(.5, 0), (.35, 1.0), (0, 1.1)], 8), (0, 0, H + 4.4), kind="candy", dens=.6)
    def scarf(k): u = k.W[:, 0]; k.over(CREAM, line((u / 1.5) % 1 - .5, .22)); k.shadow(line((k.W[:, 1] * 9) % 1 - .5, .2) * .2)
    add(C(44, 128, 176), torus(1.75, .52, 20, 8, sec=lambda t: 1), (0, 0, 15.6), (PI2 + .08, 0, 0), kind="felt", fn=scarf, dens=.8); [bar((.7 + .5 * i, -1.65, 15.5), (.9 + .9 * i, -2.1, 12.6 - .7 * i), .95, .26, C(44, 128, 176), lambda k: (k.over(CREAM, line((k.L[:, 0] / 1.2) % 1 - .5, .22) if np.ptp(k.L[:, 0]) > np.ptp(k.L[:, 2]) else line((k.L[:, 2] / 1.2) % 1 - .5, .22))), .06, .8, "felt") for i in (0, 1)]
    with fr((.3, -1.95, 9.4), (0, R(-4), 0)):
        add(WOODL, prism([(-4.6, -1.35), (3.8, -1.35), (5.5, 0), (3.8, 1.35), (-4.6, 1.35), (-4.0, 0)], .5, .12), kind="wood", fn=seq(boards(1.35, 0, 2, joint=0), lambda k: k.over(WOODD, sm(.0, .1, np.maximum(np.abs(k.L[:, 2]) - 1.1, k.L[:, 0] - 4.6)) * .7)), dens=1.1); letters("NORTH POLE", (-.05, -.36, 0), 1.12, .135, 0, .54, .27, lambda k: None, CN, 1.3); ledge(-4.4, 3.8, 0, 1.36, .8, .45, seed=5); [add(IRON, ball(.18, 7, 4), (x, -.3, z), kind="candy", dens=.6) for x in (-3.9,) for z in (-.9, .9)]
    [present((3.4 * math.cos(a), 3.4 * math.sin(a), .5), s, h, c1, c2, a, p) for a, s, h, c1, c2, p in ((-1.0, 2.2, 2.0, C(66, 138, 214), CREAM, 2), (-2.3, 2.5, 1.7, CN, GOLD, 0), (.7, 2.3, 2.6, C(56, 154, 100), CREAM, 1), (2.4, 1.9, 1.6, C(146, 92, 204), GOLD, 2))]; lantern((-1.9, -2.6, 4.6), 1.1, .8); bar((-1.2, -1.0, 6.5), (-2.1, -2.8, 6.5), .24, .24, IRON, iron_fn, kind="matte")

W, D = 30.0, 22.0; FY = -11.0
def SantaHouse():
    item("SantaHouse", 2048, note="Домик Санты"); n = 9; top = 1.1 + 8 * 1.114 + 1.28
    bx(STONE, (W + 2.4, D + 2.4, 1.5), (0, 0, .4), fn=seq(stone_fn(1.8, .9), snowtop(.6)), dens=.5); solid(0, 0, top / 2, W + 1.6, D + 1.6, top)
    logwall((-15, FY), (15, FY), n, z=1.1); logwall((-15, 11), (15, 11), n, z=1.1); [logwall((s * 15, -11), (s * 15, 11), n, z=1.1) for s in (-1, 1)]
    rf = Roof(W + 5.0, 13.6, top - 1.0, 21.4, .14, .45); rf.tiles(CN, .6, 10, 6); rf.snow(.6, .60, 1.35, 3, 26); solid(0, 0, 15.5, W + 4, 15, 9)
    for s in (-1, 1): rf.end(s * 15, 11.4, WOODL, .7, top - .2, boards(1.3, 2, 1, joint=0), .8); rake(rf, s * (W / 2 + 2.6), CW_, 1.1, .5); win((s * 15.1, 0, 15.6), 2.6, 2.6, s * PI2, CREAM, sill=False, t=.9); win((s * 15.1, -5, 6.2), 3.2, 3.4, s * PI2, CREAM, t=1.6); win((s * 15.1, 5, 6.2), 3.2, 3.4, s * PI2, CREAM, t=1.6); snowflake((s * 15.55, 0, 18.6), 1.0, CREAM, .18, (0, 0, PI2))
    icicles(-16.5, 16.5, -13.5, top - .9, 22, 5, lo=.6, hi=1.7); icicles(-16.5, 16.5, 13.5, top - .9, 20, 8, lo=.6, hi=1.7)
    for s in (-1, 1):
        pts = [(-16.4 + i * 32.8 / 18, s * 13.95, top - 1.15 - .45 * (i % 2)) for i in range(19)]; lath(C(40, 74, 70), [V(p) + V((0, 0, .6)) for p in pts], .09, 4, 1, None, "matte", .4); lamps([p for p in pts if s < 0 or abs(p[0]) < 99], .4)
    # труба
    cx, cy = 8.5, 4.0; bx(BRICK, (3.8, 3.8, 11), (cx, cy, 19.2), r=.12, fn=seq(brickfn(1.5, .75), frost(24, .6, out=True)), dens=.8); bx(STONE, (4.6, 4.6, 1.0), (cx, cy, 24.9), r=.2, fn=seq(stone_fn(1.2, 1), snowtop(.7)), dens=.7); puff((cx, cy, 25.3), 2.1, 1.0, 12); add(CN, lathe([(1.0, 0), (.9, 1.7), (1.1, 1.9), (0, 1.9)], 12), (cx, cy, 25.6), kind="matte", fn=snowtop(.7), dens=.7)
    # окна фасада со ставнями и ящиками
    def shut(k): boards(.8, 2, 0, .05, 0)(k); k.over(CREAM, sm(.10, .02, np.hypot(k.L[:, 0], k.L[:, 2] - .3) - .42) * (np.abs(k.NL[:, 1]) > .5))
    for s in (-1, 1):
        x = s * 9.4; win((x, FY, 6.4), 4.6, 4.2, 0, CREAM, t=1.6, mull=(1, 1)); [bx(DOOR, (1.7, .3, 5.0), (x + e * 3.55, FY - .85, 6.4), r=.05, fn=shut) for e in (-1, 1)]; bx(CN, (5.6, 1.2, .9), (x, FY - 1.35, 3.3), r=.1, fn=seq(boards(.45, 0, 2, joint=0), snowtop(.8))); [add(PINE, ball(.62, 8, 5), (x + i * .95, FY - 1.35, 3.95), kind="matte", fn=needles, dens=.6) for i in (-2, -1, 0, 1, 2)]; [add(CN if i % 2 else GOLD, ball(.24, 7, 4), (x + i * .95 + .3, FY - 1.75, 4.2), kind="candy", dens=.5) for i in (-2, -1, 0, 1)]
    win((-9.4, 11, 6.4), 4.0, 3.6, PI, CREAM, t=1.6); win((0, 11, 6.4), 4.0, 3.6, PI, CREAM, t=1.6)
    # крыльцо
    def dr(k): boards(1.0, 2, 0, .05, 0)(k); f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(GOLD, np.maximum(line(z - 2.9, .28), line(z + 2.9, .28)) * (x < 1.6) * f); k.shadow(line(np.maximum(np.abs(x) - 2.1, np.abs(z) - 3.7), .10) * f * .6)
    bx(DOOR, (5.0, .5, 8.2), (0, FY - .75, 5.2), r=.08, fn=dr, dens=1.3); add(GOLD, ball(.32, 9, 6), (1.8, FY - 1.2, 4.9), kind="candy"); wreath((0, FY - 1.25, 6.9), 1.35); bow((0, FY - 1.75, 5.7), .8); [bx(CREAM, (.8, 1.0, 8.9), (s * 2.95, FY - .8, 5.4), r=.08, fn=boards(9, 2, 0, joint=0)) for s in (-1, 1)]; bx(CREAM, (7.2, 1.1, .8), (0, FY - .8, 9.8), r=.08, fn=boards(9, 0, 2, joint=0))
    bx(WOODD, (11, 5.2, .5), (0, FY - 3.4, 1.0), fn=seq(boards(1.1, 1, 0), snowtop(.9, .5))); bx(STONE, (10.6, 4.8, .9), (0, FY - 3.4, .4), fn=stone_fn(1.5, .8), dens=.5); [bx(WOODD, (7.6, 1.3, .4), (0, FY - 6.4 - i * 1.1, .75 - i * .4), fn=seq(boards(1.3, 1, 0, joint=0), snowtop(.85, .6))) for i in (0, 1)]; solid(0, FY - 3.4, .6, 11, 5.2, 1.3)
    pr = Roof(7.0, 6.6, 9.9, 14.2, .12, .1, PI2, (0, FY - 3.2)); pr.tiles(CN, .5, 4, 5); pr.snow(.5, .66, 1.0, 5, 10); rake(pr, -3.6, CW_, .9, .45)
    pr.end(-2.6, 5.6, WOODL, .4, 9.9, boards(1.1, 2, 1, joint=0), .9); G(starbm(1.05, .4, .06), (0, FY - 6.2, 11.9)) 
    for s in (-1, 1): add(CW_, tube([(s * 4.8, FY - 5.6, .8), (s * 4.8, FY - 5.6, 5.5), (s * 4.8, FY - 5.6, 10.1)], .55, 11, 4), kind="candy", fn=cane(2.4)); solid(s * 4.8, FY - 5.6, 5, 1.1, 1.1, 9.5); [add(GOLD, lathe([(0, -.25), (.85, -.25), (.9, 0), (.85, .25), (0, .25)], 11), (s * 4.8, FY - 5.6, z), kind="candy", dens=.6) for z in (1.5, 9.9)]
    log((-5.4, FY - 5.6, 10.2), (5.4, FY - 5.6, 10.2), .42, CREAM, 9); lantern((-3.6, FY - 5.6, 8.0), 1.0, .9); lamps([(x, FY - 6.75, 9.9 + (6.4 - abs(x)) * .62) for x in (-5.6, -4.0, -2.4, 2.4, 4.0, 5.6)], .34)
def SantaYard():
    item("SantaYard", 1024, note="Двор Санты: подарки, мешок, сани, почта, ёлка")
    drift((-15.5, FY - 1.5, 0), 5.0, 2.8, 1.5, 3); drift((15.5, FY - 1.5, 0), 5.2, 2.8, 1.6, 5); drift((-16.8, 3, 0), 2.8, 7, 1.7, 7); drift((16.8, 2, 0), 2.8, 8, 1.8, 9); drift((0, 13, 0), 15, 2.8, 1.5, 11)
    # мешок с подарками
    with fr((-7.6, FY - 4.4, 0), (0, R(-6), 0)):
        add(C(196, 60, 62), lathe([(0, 0), (1.9, .1), (2.35, .9), (2.3, 2.2), (1.8, 3.3), (1.2, 3.9), (1.5, 4.5), (1.2, 4.5), (.9, 4.0), (0, 3.7)], 14, lambda a, i: 1 + .05 * math.sin(a * 2 * PI * 5 + i)), kind="felt", fn=lambda k: (cloth()(k), k.over(CREAM, sm(.1, 0, np.abs(k.W[:, 1] - .72) * 14 - 1) * sm(.1, 0, np.abs(k.L[:, 2] - 1.9) - .7) * .0))); add(GOLD, torus(1.25, .2, 14, 6), (0, 0, 3.85), (PI2, 0, 0), kind="candy", dens=.7)
        present((-.3, 0, 3.6), 1.5, 1.5, C(66, 138, 214), CREAM, .4, 2); add(CW_, tube([(.6, -.2, 3.6), (.75, -.3, 5.2), (.4, -.5, 5.8), (-.1, -.6, 5.4)], .19, 7, 3), kind="candy", fn=cane(.9)); solid(0, 0, 2, 4, 4, 4)
    [present((x, y, -.05), s, h, c1, c2, a, p) for x, y, s, h, c1, c2, a, p in ((-11.0, FY - 4.8, 2.6, 2.3, C(56, 154, 100), GOLD, .3, 1), (-10.4, FY - 7.2, 1.8, 1.6, CN, CREAM, -.4, 0), (7.4, FY - 3.6, 2.4, 2.8, C(146, 92, 204), GOLD, .2, 2), (9.6, FY - 5.0, 2.1, 1.7, GOLD, CN, .7, 0))]
    # ёлка
    tx, ty = 14.0, FY - 5.8; log((tx, ty, -.3), (tx, ty, 2.2), .55, WOODD, 8); solid(tx, ty, 4, 2.4, 2.4, 8)
    for i, (z, r, h) in enumerate(((1.6, 3.4, 3.4), (3.7, 2.7, 3.0), (5.6, 1.9, 2.6), (7.3, 1.15, 2.2))): add(PINE, lathe([(0, .5), (r * .6, .25), (r, 0), (r * .98, .22), (r * .55, h * .5), (r * .22, h * .85), (0, h)], 13, lambda a, j: 1 + .09 * math.cos(a * 2 * PI * 6.5)), (tx, ty, z), (0, 0, i * .5), kind="matte", fn=needles); lamps([(tx + (r + .05) * math.cos(a), ty + (r + .05) * math.sin(a), z + .2) for a in [2 * PI * (j + .4 * i) / (6 - i) for j in range(6 - i)]], .26)
    G(starbm(.95, .35, .06), (tx, ty, 10.2))
    # почта
    mx, my = -14.2, FY - 7.0; log((mx, my, -.2), (mx, my, 3.4), .3, WOODL, 8); add(CN, loft([[(mx + x * .9, my + y, 4.2 + z) for x, z in [(-1, -.8), (1, -.8), (1, .25), (.7, .8), (0, 1.05), (-.7, .8), (-1, .25)]] for y in (-1.4, 1.4)], .08), kind="candy", fn=lambda k: (k.over(CREAM, sm(.05, -.03, np.maximum(np.abs(k.P[:, 0] - mx) - .55, np.abs(k.P[:, 2] - 4.2) - .3)) * (k.N[:, 1] < -.6)), k.over(CN, sm(.05, 0, np.abs(np.abs(k.P[:, 0] - mx) * .55 - (4.5 - k.P[:, 2]) + .0) - .02) * (np.abs(k.P[:, 0] - mx) < .5) * (k.N[:, 1] < -.6) * (k.P[:, 2] > 3.95)), top_snow(.6)(k)), dens=1.2); bar((mx + .95, my, 4.4), (mx + .95, my, 5.7), .12, .12, GOLD, None, .02, .6, "candy"); bar((mx + .95, my - .35, 5.5), (mx + .95, my + .35, 5.5), .1, .5, GOLD, None, .02, .6, "candy")
    # салазки у стены
    with fr((11.2, FY - 1.9, 3.4), (R(74), 0, .0)):
        for e in (-1, 1): lath(CN, [(e * .9, 2.6, 0), (e * .9, -2.0, 0), (e * .9, -3.0, .4), (e * .9, -3.2, 1.0)], .16, 6, 3, None, "candy"); [bar((e * .9, y, 0), (e * .9, y, .7), .2, .2, CN, None, .03, .6, "candy") for y in (-1.5, 1.6)]
        [slab(WOODL, (.55, 4.8, .16), (x, -.2, .8)) for x in (-.9, -.3, .3, .9)]
ALL = {f.__name__: f for f in (NorthPoleArch, ArchSign, NorthPole, SantaHouse, SantaYard)}
if __name__ == "__main__": soften(); run(ALL)
