"""Рисованные мелочи у дороги и во дворах: бочки, ящики, доски, шины, старые сани, занесённая машина, мусор.
sh blender/roadside_all.sh blender/paint_clutter.py Models/ClutterPainted ПАПКА_ЛОГОВ Модель ...
Размеры и точка опоры — как у прежних моделей; снежная подушка уходит под землю, чтобы на склоне не было щели."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_stones import *
import paint_stones as ps
from volcanokit import prism
SNOW = SNOWC; RUBBER, RUST, TEAL, OLIVE, BONE, STRAW, BARK = C(66, 66, 92), C(190, 104, 66), C(60, 142, 160), C(122, 134, 96), C(236, 226, 204), C(226, 186, 104), C(116, 80, 72)
# ---------------------------------------------------------------- рисунок
def top_snow(lo=.6, f=.9, a=1.0):
    def g(k): q = k.N[:, 2] - lo + .5 * fbm(k.P, f, 8); k.over(SNOWB, sm(-.02, .06, q) * a); k.over(SNOWC, sm(.08, .2, q) * a)
    return g
def low_snow(z=.5, a=.9):
    def g(k): q = z - k.P[:, 2] + .5 * fbm(k.P, .9, 5); k.over(SNOWB, sm(-.05, .12, q) * a); k.over(SNOWC, sm(.1, .3, q) * a)
    return g
def rusty(col=RUST, a=.5, f=.8):
    def g(k):
        n = fbm(k.P, f, 12); k.shadow(sm(0, .6, fbm(k.P, .9, 2)) * .35); k.glow(sm(.2, .7, noise(k.P, 2.2, 4)) * .3); u = sm(.5 - a, .62 - a, n); k.over(shade(col), u * .9); k.over(col, sm(.56 - a, .75 - a, n)); d, h = dots(k, .5, .12, 5, 0, .5); k.over(C(230, 150, 92), sm(.03, -.03, d) * u * .7)
        s = noise(k.P, (3, 3, .35), 7); k.over(col, sm(.25, .6, s) * .5 * (np.abs(k.N[:, 2]) < .5))
    return g
def tyre(k):
    """протектор шашками, светлый борт"""
    r = np.hypot(k.L[:, 0], k.L[:, 2]); w = k.W[:, 1]; a = k.W[:, 0]; out = np.minimum(w, 1 - w) < .17; side = ~out; t = (a * 2.1 + np.where(w < .5, .0, .5)) % 1; k.over(shade(shade(k.col)), out * sm(.36, .30, np.abs(t - .5) * 1.0 + .12) * .0); k.over(shade(shade(k.col)), out * line(t - .5, .32) * .8); k.over(lite(k.col), out * line(np.abs(t - .5) - .3, .16) * .4); k.over(shade(shade(k.col)), line(np.minimum(w, 1 - w) - .175, .03) * .8); k.over(lite(k.col), side * line(np.minimum(w, 1 - w) - .27, .05) * .5)
def tire(c, R=1.75, r=.62, rot=(PI2, 0, 0), snow_=.62, rim=False):
    sq = lambda t: (1.0 + .16 * abs(math.sin(4 * PI * t)) ** 1.5)
    add(RUBBER, torus(R - r, r, 18, 8, sec=sq), c, rot, kind="matte", fn=seq(tyre, top_snow(snow_, 1.1)))
    if rim: add(IRON, lathe([(0, -.12), (R - r * 1.7, -.16), (R - r * 1.5, .2), (R - r * 1.75, .22), (.42, .02), (.3, .2), (0, .22)], 14), c, (rot[0] - PI2, rot[1], rot[2]), kind="matte", fn=rusty(RUST, .6))
def bed(rx, ry, h=.3, seed=1, at=(0, 0), a=0.0): drift((at[0], at[1], -.08), rx, ry, h, seed, 14, 3, -.9, .12, a)
def board(a, b, w, t=.26, col=WOOD, roll=0.0, snow_=.62, j=0):
    """старая доска от a до b, концы сломаны"""
    a, b = V(a), V(b); d = b - a; L = d.length; bm = rbox(w, t, L, .05); q = random.Random(int(L * 91 + w * 37 + j))
    for v in bm.verts: v.co.z += q.uniform(0, .34) * (-1 if v.co.z > 0 else 1) * (1 + abs(v.co.x) / w)
    M = Vector((0, 0, 1)).rotation_difference(d).to_matrix() if abs(d.normalized().z) > .9 else d.to_track_quat('Z', 'Y').to_matrix(); e = (M @ Euler((0, 0, roll)).to_matrix()).to_euler()
    add(col, bm, (a + b) / 2, tuple(e), kind="wood", fn=seq(boards(9, 2, 0, joint=0), nail(L, w), top_snow(snow_, .8)))
def nail(L, w):
    def g(k):
        for s in (-1, 1): k.over(IRON * .6, sm(.1, .06, np.hypot(k.L[:, 0], k.L[:, 2] - s * (L / 2 - .7))) * .9)
        k.over(WOODL, sm(L / 2 - .3, L / 2 - .1, np.abs(k.L[:, 2]) + .1 * noise(k.L, 5, 2)) * .7)
    return g
def branch(pts, r, twigs=(), snow_=.5):
    f = seq(round_fn(False), lambda k: k.over(shade(k.col), sm(.2, .6, noise(np.stack([k.W[:, 0] * 1.2, np.cos(k.W[:, 1] * 2 * PI) * 2, np.sin(k.W[:, 1] * 2 * PI) * 2], 1), 1.5, 3)) * .5), top_snow(snow_, 1.0))
    P = [V(p) for p in pts]; add(BARK, tube(P, lambda t: r * (1 - .72 * t), 7, 2), kind="wood", fn=f); n = len(P) - 1
    g = seq(round_fn(False), top_snow(.82, 1.2))
    for i, (t, d, l) in enumerate(twigs):
        x = t * n; j = min(int(x), n - 1); p = P[j].lerp(P[j + 1], x - j); q = V(d).normalized() * l; s = V((q.y, -q.x, 0)) * (.22 if i % 2 else -.22); r1 = r * (1 - .7 * t) * .72; m = p + q * .5 + s * .6 + V((0, 0, .05 * l))
        add(BARK, tube([p, m, p + q + V((0, 0, .12 * l))], lambda u, r1=r1: r1 * (1 - .75 * u), 5, 1), kind="wood", fn=g, dens=.9); add(BARK, tube([m, m + q * .3 - s * 1.4 + V((0, 0, .15 * l))], lambda u, r1=r1: r1 * .6 * (1 - .8 * u), 4, 1), kind="wood", fn=g, dens=.8)

# ---------------------------------------------------------------- дерево
def Pallet():
    item("Pallet", 512, note="Поддон в снегу"); R = (.03, .05, .12); M = Euler(R).to_matrix(); P = lambda x, y, z: M @ V((x, y, z)) + V((-.3, .2, .35))
    for x in (-1.85, 0, 1.85): bx(WOODD, (.42, 4.1, .5), P(x, 0, .25), R, .05, seq(boards(9, 1, 2, joint=0), low_snow(.35)))
    for i in range(5): board(P(-2.2, -1.78 + i * .89, .62), P(2.2, -1.78 + i * .89, .62), .68, .24, WOODL if i % 2 else WOOD, j=i)
    bed(2.9, 2.6, .35, 3, (-.4, .4)); puff(P(-.8, .6, .7), 1.3, .5, 12)
def PlankPile():
    item("PlankPile", 512, note="Куча досок"); q = random.Random(3); C_ = [WOOD, WOODL, WOODD, WOOD, WOODL]
    for i in range(9): a = q.uniform(-.55, .55) + (.0 if i < 5 else .5); L = q.uniform(5.0, 7.4); x, y, z = q.uniform(-.5, .6), -1.9 + (i % 5) * .95 + q.uniform(-.2, .2), .22 + (.3 if i > 4 else 0) + i * .03; d = V((math.cos(a) * L / 2, math.sin(a) * L / 2, q.uniform(-.12, .14))); board(V((x, y, z)) - d, V((x, y, z)) + d, .82, .24, C_[i % 5], j=i)
    bed(3.6, 2.8, .34, 5); puff((1.2, .6, .75), 1.1, .45, 11)
def CrateBroken():
    item("CrateBroken", 512, note="Разбитый ящик"); c = V((-.3, .3, 0)); s = 3.0; cr = V((0, 0, 0))
    for y in (-1, 1):
        for i in range(3):
            if y < 0 and i == 2: continue
            x1 = 1.5 if not (y < 0 and i == 1) else .1; board(c + V((-1.5, y * 1.4, .45 + i * .92)), c + V((x1, y * 1.4, .45 + i * .92)), .22, .84, (WOODL, WOOD, WOODL)[i], j=i + y * 7)
    for i in range(3): board(c + V((-1.42, -1.4, .45 + i * .92)), c + V((-1.42, 1.4, .45 + i * .92)), .22, .84, (WOOD, WOODL, WOOD)[i], j=i + 20)
    for x, y, h in ((-1.4, -1.45, 2.9), (-1.4, 1.45, 3.0), (1.45, 1.45, 2.8), (1.4, -1.45, 1.3)): bx(WOODD, (.36, .36, h), c + V((x, y, h / 2)), (0, 0, 0), .05, seq(boards(9, 2, 0, joint=0), top_snow(.6)))
    def straw(k): d, h = dots(k, .5, .05, 4, .4, .95); k.over(shade(STRAW), sm(.05, -.02, d) * .7); d, h = dots(k, .42, .04, 8, .4, .9); k.over(lite(STRAW), sm(.04, -.02, d)); top_snow(.72, .7)(k)
    add(STRAW, blobs([((0, 0, .5), (1.25, 1.2, .9)), ((.9, -1.2, .1), (1.2, 1.0, .55)), ((-.5, .4, 1.0), (.7, .7, .6))], .16, 380, 4, -.1), c, kind="matte", fn=straw); board((1.4, -2.7, .25), (3.4, -1.3, .32), .8, .22, WOODL, j=3); board((-2.9, -2.4, .2), (-.8, -2.8, .3), .8, .22, WOOD, j=5); bed(3.5, 3.1, .3, 7)
def FishCrate():
    item("FishCrate", 512, note="Ящик с рыбой", fit=.5); w, d, h = 5.6, 3.7, 1.9
    for y in (-1, 1):
        for i in range(2): board((-w / 2, y * d / 2, .5 + i * .85), (w / 2, y * d / 2, .5 + i * .85), .2, .72, (WOODL, WOOD)[i], j=i + y)
    for x in (-1, 1):
        for i in range(2): board((x * w / 2, -d / 2, .5 + i * .85), (x * w / 2, d / 2, .5 + i * .85), .2, .72, (WOOD, WOODL)[i], j=i + 9 * x)
        for y in (-1, 1): bx(WOODD, (.34, .34, h), (x * (w / 2 - .25), y * (d / 2 - .25), h / 2), (0, 0, 0), .05, boards(9, 2, 0, joint=0))
    add(SNOWC, blobs([((x, y, 1.0), (1.2, 1.0, .55)) for x in (-1.7, 0, 1.7) for y in (-.8, .8)], .22, 260, 3), kind="cream0", fn=snow)
    def fish(k):
        k.over(C(96, 142, 176), sm(-.05, .25, k.L[:, 2])); k.over(C(238, 240, 246), sm(-.02, -.2, k.L[:, 2])); x = k.L[:, 0]; d, h = dots(k, .3, .22, 3, 0, .9); k.shadow(line(d, .05) * .35 * (x < .7)); k.over(C(70, 104, 142), line(x - .8, .1) * .8); e = np.hypot(x - 1.12, k.L[:, 2] - .06); k.over(WHITE, sm(.14, .11, e)); k.over(C(30, 30, 48), sm(.08, .05, e)); k.gloss(.6)
    for i, (x, y, a, z) in enumerate(((-1.1, -.5, .3, 1.7), (.9, .3, -.5, 1.75), (.2, -.9, 2.9, 1.85), (-.6, .9, .1, 1.7))):
        add(C(150, 186, 206), warp(lathe([(0, -1.5), (.16, -1.25), (.42, -.4), (.46, .3), (.34, .95), (0, 1.45)], 10), lambda x, y, z: (z, x * .55, y)), (x, y, z), (.25, 0, a), kind="candy", fn=fish)
        add(C(96, 142, 176), prism([(-1.25, 0), (-1.95, .55), (-1.75, 0), (-1.95, -.55)], .1, .02), (x, y, z), (.25, 0, a), kind="candy", dens=.8)
def OldSled():
    item("OldSled", 512, note="Старые сани в снегу"); R = (.10, -.13, .12); M = Euler(R).to_matrix(); P = lambda x, y, z: M @ V((x, y, z)) + V((-.1, .5, .25))
    for y in (-1.05, 1.05): lath(C(170, 62, 58), [P(-3.6, y, .1), P(-1, y, .05), P(2.2, y, .1), P(3.5, y, .55), P(3.7, y, 1.35), P(3.0, y, 1.7)], .19, 8, 4, seq(boards(9, 0, 2, joint=0), top_snow(.7)))
    for x in (-2.7, -.4, 1.9):
        for y in (-1.05, 1.05): bar(P(x, y, .1), P(x, y * .9, 1.05), .26, .3, WOODD)
        board(P(x, -1.35, 1.05), P(x, 1.35, 1.05), .5, .24, WOODD, j=int(x * 9))
    for i, y in enumerate((-.95, -.32, .32, .95)): board(P(-3.3 + (.9 if i == 1 else 0), y, 1.25), P((2.4, 2.5, .6, 2.3)[i], y, 1.25), .56, .22, (WOOD, WOODL, WOOD, WOODL)[i], j=i)
    add(ROPE, tube([P(3.2, -.9, 1.5), P(4.0, 0, .9), P(3.2, .9, 1.5)], .09, 6, 4), kind="matte", dens=.6); puff(P(-1.6, .3, 1.3), 1.1, .5, 12); bed(4.0, 1.9, .5, 6, (-.6, .6)); foot2(((-3.0, 1.0, 1.6, .9), (2.0, -1.0, 1.3, .5)))
def foot2(p):
    for i, (x, y, r, h) in enumerate(p): drift((x, y, -.1), r, r * .8, h, i + 3, 10, 3, -.8, .2, i)
def FenceBroken():
    item("FenceBroken", 1024, note="Сломанный забор")
    for x, h, r in ((-5.0, 3.2, (0, .06, 0)), (-1.0, 3.0, (.05, -.10, 0)), (2.8, 2.3, (-.1, .28, 0)), (5.0, 1.6, (.1, .1, 0))):
        t = Euler(r).to_matrix() @ V((0, 0, h)); log((x, 0, -.8), V((x, 0, 0)) + t, .30, WOODD, 9, seq(round_fn(), top_snow(.6), low_snow(.4)))
        if h > 2: puff(V((x, 0, -.04)) + t, .42, .3, 9)
    board((-5.4, -.32, 2.35), (-.6, -.36, 2.2), .2, .52, WOOD); board((-5.5, -.32, 1.25), (-.7, -.34, 1.15), .2, .52, WOODL); board((-1.3, -.42, 2.1), (3.1, -.42, .55), .2, .52, WOOD, .0, j=4); board((1.6, -1.7, .2), (5.4, -1.0, .35), .52, .2, WOODL, j=7); board((2.3, .9, .15), (4.6, 1.7, .3), .5, .2, WOOD, j=9)
    bed(5.2, 1.7, .55, 4, (-.6, .3)); bed(2.6, 1.7, .4, 8, (3.6, -.4))
def ChopBlock():
    item("ChopBlock", 512, note="Колода с полешками"); add(BARK, lathe([(1.5, -.4), (1.42, .3), (1.32, 1.3), (1.22, 1.5), (0, 1.52)], 13, lambda a, i: 1 + .07 * math.sin(a * 2 * PI * 3) * (i < 3)), (-.4, .2, 0), kind="wood", fn=seq(round_fn(), lambda k: k.over(shade(shade(WOODL)), (k.N[:, 2] > .8) * np.maximum(line(k.L[:, 0] * .8 + k.L[:, 1] * .6 - .1, .05), line(k.L[:, 0] * .3 - k.L[:, 1] + .3, .04)) * .8), low_snow(.35)))
    def half(k): k.over(BARK, (k.NL[:, 1] > .15) * 1.0); k.over(WOODL, (k.NL[:, 1] <= .15) * 1.0); s = noise(k.L, (4, 4, .4), 3); k.shadow(sm(.1, .7, s) * .4); top_snow(.72, .9)(k)
    for i, (x, y, z, a, b) in enumerate(((1.9, -.9, .35, .4, 0), (2.1, .7, .35, -.5, .4), (-2.0, -1.5, .3, 2.0, 0), (.6, -1.9, .3, 1.2, .3), (1.8, .0, .85, .1, 0))):
        n = 7; pts = [(.55 * math.cos(PI * j / (n - 1)), .55 * math.sin(PI * j / (n - 1))) for j in range(n)]; bm = loft([[(px, py, s) for px, py in pts] for s in (-.95, .95)]); add(WOODL, bm, (x, y, z), (PI2, b, a), kind="wood", fn=half)
    for i in range(6): slab(WOODL, (.35, .12, .05), (-1.7 + i * .7, -1.3 - .5 * math.sin(i * 2), .3), (.2, .1 * i, i), fn=None)
    bed(3.0, 2.2, .22, 9)
def BranchA(): item("BranchA", 512, note="Сломанная ветка"); branch([(-3.2, .5, .35), (-1.2, .1, .5), (1.0, -.3, .55), (3.3, -.2, .9)], .34, [(.25, (.5, 1, .3), 1.7), (.42, (.6, -1, .4), 1.9), (.6, (.6, 1, .5), 1.6), (.75, (.8, -.9, .3), 1.3), (.5, (.2, .4, 1), 1.0)]); foot2(((-1.6, .4, 1.5, .5), (1.6, -.2, 1.4, .45)))
def BranchB(): item("BranchB", 256, note="Ветка"); branch([(-2.0, -.3, .25), (-.6, .1, .35), (.8, .1, .4), (2.2, -.4, .6)], .24, [(.3, (.5, 1, .3), 1.2), (.5, (.6, -1, .4), 1.1), (.72, (.7, .9, .4), .9)]); foot2(((-.4, .1, 1.2, .35),))
def BranchPile():
    item("BranchPile", 512, note="Куча веток"); q = random.Random(8)
    for i in range(8): a = i * PI / 8 + q.uniform(-.2, .2); L = q.uniform(2.3, 3.0); d = V((math.cos(a), math.sin(a), 0)); z = .35 + i * .16; branch([-d * L + V((0, 0, z * .7)), V((q.uniform(-.2, .2), q.uniform(-.2, .2), z + .25)), d * L + V((0, 0, z * .7 + q.uniform(0, .5)))], q.uniform(.2, .32), [(.65, (d.x + d.y, d.y - d.x, .3), 1.0), (.8, (d.x - d.y, d.y + d.x, .5), .8)])
    bed(2.9, 2.8, .4, 3); puff((0, 0, 1.38), 1.0, .5, 11)

# ---------------------------------------------------------------- железо и резина
def drumfn(col, a=.45): return seq(rusty(RUST, a, .7), lambda k: (k.shadow(np.maximum(line(k.L[:, 2] - 1.15, .16), line(k.L[:, 2] - 2.4, .16)) * .6), k.glow(np.maximum(line(k.L[:, 2] - 1.27, .1), line(k.L[:, 2] - 2.52, .1)) * .7), k.shadow(sm(1.02, .96, np.hypot(k.L[:, 0], k.L[:, 1])) * (np.abs(k.NL[:, 2]) > .7) * .3)), top_snow(.65))
DRUM = [(0, 0), (1.1, 0), (1.16, .08), (1.12, .2), (1.12, 1.05), (1.2, 1.15), (1.2, 1.25), (1.12, 1.35), (1.12, 2.3), (1.2, 2.4), (1.2, 2.5), (1.12, 2.6), (1.12, 3.45), (1.17, 3.55), (1.1, 3.62), (1.0, 3.6), (.98, 3.42), (0, 3.42)]
def BarrelRust(): item("BarrelRust", 512, note="Ржавая бочка"); add(TEAL, lathe(DRUM, 14), (0, 0, -.25), (.05, -.06, .4), kind="matte", fn=drumfn(TEAL, .5)); add(IRON, lathe([(0, 0), (.2, 0), (.2, .14), (0, .16)], 7), (.5, -.3, 3.2), (.05, -.06, 0), kind="matte", fn=iron_fn, dens=.7); puff((-.35, .3, 3.12), .75, .5, 11); bed(2.0, 1.7, .5, 5, (-.4, .4))
def BarrelFallen(): item("BarrelFallen", 512, note="Лежащая бочка"); add(C(196, 84, 62), lathe(DRUM, 14), (-2.0, .6, .85), (PI2, .1, PI2 - .25), kind="matte", fn=drumfn(RED, .35)); ps.drift((-.8, .9, -.1), 2.2, 1.5, 1.0, 4, 13, 4, -.9, .3); add(C(52, 44, 72), lathe([(0, .02), (.9, .03), (1.25, 0), (1.3, -.1)], 12, lambda a, i: 1 + .18 * math.sin(a * 2 * PI * 3) * (i > 0)), (1.75, -.9, .16), kind="choc0", dens=.8); bed(2.6, 2.1, .16, 9, (-.6, .2))
def BucketTin():
    item("BucketTin", 256, note="Ведро"); f = seq(rusty(RUST, .25, 1.4), lambda k: (k.shadow(np.maximum(line(k.L[:, 2] - .35, .06), line(k.L[:, 2] - 1.1, .06)) * .5), k.glow(sm(.5, 1, np.sin(np.arctan2(k.L[:, 1], k.L[:, 0]) * 3)) * .4)), top_snow(.75))
    add(C(150, 162, 188), lathe([(0, 0), (.62, 0), (.66, .05), (.86, 1.38), (.93, 1.42), (.93, 1.5), (.84, 1.5), (.8, 1.38), (.66, .5), (0, .45)], 14), (-.1, 0, .1), (.12, .1, 0), kind="matte", fn=f); add(IRON, torus(.9, .05, 12, 5, .5, 1.0), (-.02, -.1, 1.6), (.75, 0, .5), kind="matte", dens=.6); puff((-.02, -.08, 1.05), .68, .55, 11); bed(1.35, 1.3, .35, 3, (-.3, .25))
def CableSpool():
    item("CableSpool", 512, note="Катушка кабеля"); T = (.05, -.08, .3)
    def disk(k): boards(.85, 0, 1, joint=0)(k); r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(IRON * .8, line(r - 2.28, .09) * .8); [k.over(IRON * .6, sm(.17, .12, np.hypot(k.L[:, 0] - 1.5 * math.cos(a), k.L[:, 1] - 1.5 * math.sin(a)))) for a in (.4, 2.5, 4.6)]; top_snow(.7)(k)
    M = Euler(T).to_matrix()
    for z in (.05, 3.3): add(WOODL, lathe([(0, 0), (2.4, 0), (2.5, .1), (2.5, .34), (2.4, .44), (0, .44)], 18), M @ V((0, 0, z)), T, kind="wood", fn=disk)
    add(C(62, 60, 92), lathe([(1.4, 0)] + [(1.62 + .12 * (i % 2), .18 + i * .22) for i in range(13)] + [(1.4, 2.9)], 16), M @ V((0, 0, .45)), T, kind="matte", fn=lambda k: (k.shadow(line((k.L[:, 2] - .18) / .44 % 1 - .0, .5) * .5), k.glow(line((k.L[:, 2] - .18) / .44 % 1 - .5, .4) * .4)))
    add(C(62, 60, 92), tube([M @ V((1.7, -.4, .8)), (2.3, -1.2, .25), (2.9, -.6, .2), (3.0, .6, .2), (2.4, 1.6, .25)], .16, 7, 4), kind="matte", dens=.7); puff(M @ V((-.3, .2, 3.7)), 1.75, .65, 14); bed(3.0, 2.8, .45, 4, (-.2, -.1))
def TireFlat(): item("TireFlat", 512, note="Колесо в снегу"); tire((0, 0, .45), 1.85, .62, (PI2 + .07, .05, 0), .9, True); bed(2.4, 2.2, .3, 4, (.7, -.4)); puff((.55, .4, .55), 1.0, .4, 10)
def TireStack():
    item("TireStack", 512, note="Стопка шин")
    for i, (x, y) in enumerate(((0, 0), (.16, -.1), (-.12, .1))): tire((x - .2, y + .2, .45 + i * 1.08), 1.8, .62, (PI2 + .03 * (i - 1), .05 * (i - 1), i), .7 if i == 2 else .95)
    tire((1.95, -1.15, 1.35), 1.7, .58, (.42, 0, .75), .6, True); puff((-.3, .3, 3.05), 1.15, .7, 12); bed(3.1, 2.7, .45, 7, (-.4, .3))
def TireStuck(): item("TireStuck", 512, note="Шина торчит из снега"); tire((0, .1, .95), 2.0, .66, (.16, .1, .2), .55); ps.drift((-.5, .5, -.1), 3.0, 2.0, .95, 3, 14, 4, -.9, -.2)
def MetalScrap():
    item("MetalScrap", 512, note="Обломки металла")
    def sheet(at, s, rot, col, seed):
        q = random.Random(seed); n = 8; m = 4; S = []
        for i in range(n + 1): x = s[0] * (i / n - .5); z = .13 * (1 if i % 2 else -1) + .35 * math.sin(i * .8 + seed) * .4; e = q.uniform(-.2, .2); S.append([(x, -s[1] / 2 + e, z), (x, s[1] / 2 + e * .6, z + .1), (x, s[1] / 2 + e * .6, z + .17), (x, -s[1] / 2 + e, z + .07)])
        add(col, loft(S), at, rot, kind="matte", fn=seq(rusty(RUST, .42), top_snow(.8)))
    sheet((-1.0, .5, .7), (4.0, 2.6), (.28, .1, .3), C(136, 148, 176), 2); sheet((1.2, -.8, .4), (3.0, 2.0), (-.12, -.16, -.5), C(196, 92, 66), 5); lath(IRON, [(-2.6, -1.4, .3), (0, -1.8, .5), (2.5, -.4, 1.5)], .17, 8, 3, rusty(RUST, .5), "matte"); lath(C(136, 148, 176), [(.8, 1.7, .2), (1.4, 1.1, 1.3), (2.3, 1.2, 1.7)], .2, 8, 3, rusty(RUST, .4), "matte")
    n = 10; pts = [(r * math.cos(2 * PI * i / (2 * n)), r * math.sin(2 * PI * i / (2 * n))) for i in range(2 * n) for r in ((1.0 if i % 2 else .78),)]; add(IRON, prism(pts, .3, .04), (1.7, 1.0, .55), (1.15, .2, 0), kind="matte", fn=seq(rusty(RUST, .5), lambda k: (k.over(shade(shade(IRON)), sm(.34, .28, np.hypot(k.L[:, 0], k.L[:, 2]))), k.shadow(line(np.hypot(k.L[:, 0], k.L[:, 2]) - .6, .08) * .7)))); bed(3.0, 2.5, .32, 6)
def Cone():
    item("Cone", 256, note="Дорожный конус"); O = C(246, 118, 48); f = seq(lambda k: (k.over(WHITE * .96, np.maximum(line(k.L[:, 2] - 1.05, .36), line(k.L[:, 2] - 1.75, .28))), k.shadow(sm(.1, .6, fbm(k.P, 1.6, 4)) * .3)), top_snow(.8)); T = (.1, -.14, 0)
    bx(O, (1.75, 1.75, .24), (0, 0, .12), T, .08, seq(lambda k: k.shadow(sm(0, .6, fbm(k.P, 1.4, 3)) * .3), top_snow(.62))); add(O, lathe([(.66, 0), (.6, .1), (.16, 2.25), (.1, 2.35), (0, 2.36)], 13), (0, 0, .2), T, kind="candy", fn=f); puff((-.33, -.25, 2.42), .24, .2, 8); bed(1.35, 1.25, .35, 5, (-.3, .3))
def CarBuried():
    item("CarBuried", 1024, note="Занесённая машина"); R = (.09, .07, 0); M = Euler(R).to_matrix(); P = lambda x, y, z: M @ V((x, y, z)) + V((0, .4, -.6)); RD = C(202, 70, 60)
    # профиль сбоку: капот -Y, салон, багажник
    prof = [(-7.6, .9), (-7.7, 1.9), (-7.2, 2.6), (-3.4, 3.05), (-1.6, 4.75), (2.6, 4.85), (4.6, 3.3), (7.0, 3.05), (7.4, 2.4), (7.3, .9)]
    def sec(x, k, dz=0): return [(x, y * (1 - .02 * k), z - k * (.18 if z > 3.2 else .03) + dz) for y, z in prof]
    def paint_car(k):
        k.over(lite(RD), sm(2.7, 3.0, k.L[:, 2]) * .15); x, y, z = k.L.T; up = z > 3.12; sd = np.abs(k.NL[:, 0]) > .55
        rusty(RUST, .28, .5)(k)
        for a, b in ((-1.35, .55), (.95, 3.1)):                                      # боковые стёкла
            lo = 3.25; m = sd * sm(0, .08, y - a - np.maximum(0, (z - lo)) * (.55 if a < 0 else 0)) * sm(0, .08, b - y - np.maximum(0, (z - lo)) * (.75 if a > 0 else 0)) * sm(0, .08, z - lo) * sm(0, .08, 4.45 - z); k.over(C(56, 60, 92), m); k.over(C(150, 184, 220), m * sm(.3, .8, np.sin((y + z) * 2.2)) * .7)
        fr = (np.abs(k.NL[:, 0]) < .5) * (np.abs(k.NL[:, 1]) > .25) * sm(0, .1, z - 3.2) * sm(0, .1, 4.55 - z) * sm(0, .1, 2.6 - np.abs(x)); k.over(C(56, 60, 92), fr); k.over(C(150, 184, 220), fr * sm(.3, .8, np.sin(x * 1.6 + z * 2)) * .7); k.over(WHITE, fr * line(np.abs(x * .5 + (z - 3.9) * 1.6) , .05) * .4)
        for a in (-3.2, .75, 3.6): k.over(shade(shade(RD)), sd * line(y - a, .07) * (z < 3.25) * .8)
        k.over(CREAM, sd * line(z - 2.1, .2) * .9); k.over(C(210, 216, 230), sd * sm(.05, 0, np.maximum(np.abs(y - 2.7) - .32, np.abs(z - 2.65) - .07)))
        f = (k.NL[:, 1] < -.6) * (y < -7); k.over(C(56, 56, 84), f * sm(.05, 0, np.maximum(np.abs(x) - 1.5, np.abs(z - 1.75) - .38))); k.over(C(200, 206, 222), f * line((z * 4) % 1 - .5, .4) * sm(.05, 0, np.maximum(np.abs(x) - 1.45, np.abs(z - 1.75) - .33)))
        top_snow(.66, .4)(k)
    bm = loft([sec(-3.15, 1), sec(-3.0, .4), sec(3.0, .4), sec(3.15, 1)]); add(RD, bm, P(0, 0, 0), R, kind="matte", fn=paint_car)
    for s in (-1, 1): add(C(255, 236, 180), lathe([(0, .16), (.34, .12), (.46, 0), (.46, -.2)], 12), P(s * 2.2, -7.62, 1.95), (PI2, 0, 0), kind="candy"); bx(C(190, 198, 216), (.5, .3, .35), P(s * 3.4, -2.2, 3.3), R, .08, iron_fn, "matte")
    bx(C(176, 186, 208), (6.6, .5, .55), P(0, -7.85, 1.0), R, .12, rusty(RUST, .3), "matte")
    for s in (-1, 1):
        for y in (-4.9, 4.7): add(RUBBER, torus(.95, .42, 16, 8), P(s * 3.0, y, .75), (0, 0, PI2), kind="matte", fn=tyre); add(IRON, lathe([(0, .2), (.3, .18), (.62, .06), (.66, -.1)], 10), P(s * 3.12, y, .75), (0, s * PI2, 0), kind="matte", fn=rusty(RUST, .4))
    n = 12; S = []                                                                   # снег: крыша, капот, занос сбоку и сзади
    def quilt(x0, x1, y0, y1, z, h, seed):
        q = random.Random(seed); S = []
        for i in range(9): t = i / 8; e = max(.12, 1 - abs(2 * t - 1) ** 4); y = y0 + (y1 - y0) * t; w = (x1 - x0) / 2 * (.9 + .1 * e) * q.uniform(.94, 1.03); c = (x0 + x1) / 2; zz = z(y); S.append([P(c - w, y, zz - .12), P(c - w * 1.02, y, zz + h * .45 * e), P(c - w * .7, y, zz + h * .92 * e), P(c, y, zz + h * e * q.uniform(.92, 1.1)), P(c + w * .7, y, zz + h * .92 * e), P(c + w * 1.02, y, zz + h * .45 * e), P(c + w, y, zz - .12)])
        add(SNOWC, loft(S), kind="cream0", fn=snow)
    quilt(-2.75, 2.75, -1.5, 2.7, lambda y: 4.72, .85, 3); quilt(-2.8, 2.9, -7.0, -3.5, lambda y: 2.62 + (y + 7.2) * .11, .6, 6); quilt(-2.9, 2.8, 4.7, 7.1, lambda y: 3.1, .7, 8)
    ps.drift((-3.0, 3.6, -.1), 4.3, 5.6, 2.3, 5, 16, 5, -1.0, .1); ps.drift((3.4, 5.4, -.1), 3.9, 4.0, 1.9, 9, 14, 5, -1.0, .1); ps.drift((3.6, -4.6, -.1), 3.4, 4.0, 1.0, 11, 14, 4, -1.0, .1); ps.drift((-3.4, -5.6, -.1), 3.0, 3.2, .9, 13, 13, 4, -1.0, .1)

# ---------------------------------------------------------------- ткань и прочее
def SandBags():
    item("SandBags", 512, note="Мешки с песком"); q = random.Random(5)
    def bag(k): cloth()(k); u = np.stack([k.L[:, 0], k.L[:, 1], k.L[:, 2]], 1); k.shadow(np.maximum(sm(.75, .95, np.sin(u[:, 0] * 22)), sm(.75, .95, np.sin(u[:, 2] * 22))) * .14); k.shadow(line(np.abs(k.L[:, 0]) - .98, .07) * .7); top_snow(.7)(k)
    for z, n, off in ((.42, 4, 0), (1.18, 3, .1), (1.94, 2, -.1)):
        for i in range(n):
            bm = rbox(2.3, 1.45, .84, .34, 2)
            for v in bm.verts: t = abs(v.co.x) / 1.15; v.co.z *= 1 - .38 * t ** 5; v.co.y *= 1 - .12 * t ** 4
            add(C(214, 188, 146) if (i + n) % 2 else C(196, 172, 136), bm, ((i - (n - 1) / 2) * 1.95 + off, q.uniform(-.1, .1), z), (q.uniform(-.05, .05), q.uniform(-.05, .05), q.uniform(-.12, .12)), kind="matte", fn=bag)
    ledge(-1.7, 1.6, 0, 2.32, 1.1, .42, 0, 3); bed(4.0, 1.5, .4, 4, (0, .7))
def TarpHeap():
    item("TarpHeap", 512, note="Груз под брезентом"); T = C(82, 140, 150)
    def f(k): e = np.sin(k.P[:, 0] * 2.2 + 3 * noise(k.P, .35, 3)) * np.sin(k.P[:, 1] * 1.6 + 2 * noise(k.P, .4, 6)); k.shadow(sm(.25, .8, e) * .45); k.glow(sm(-.3, -.85, e) * .45); k.over(CREAM, np.maximum(line(np.abs(k.P[:, 0] - .2) - 1.2, .1), 0) * .0); top_snow(.8, .5)(k)
    add(T, blobs([((-1.0, .5, .9), (2.0, 1.9, 1.6)), ((1.5, .3, .7), (1.8, 1.9, 1.3)), ((.2, -.9, .3), (2.7, 1.4, .8)), ((-2.2, -.2, .2), (1.2, 1.5, .7)), ((.1, .6, 1.6), (1.3, 1.2, .9))], .2, 700, 5, -.2), kind="matte", fn=f)
    for x in (-1.3, 1.3): add(ROPE, tube([(x, -2.4, .15), (x, -1.7, 1.05), (x * .9, -.5, 1.95 + .3 * (x < 0)), (x * .9, .7, 2.45), (x, 2.0, 1.55), (x, 2.75, .1)], .11, 6, 4), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 2 + k.W[:, 1]) % 1 - .5, .22) * .45), dens=.7); add(WOODD, lathe([(.12, 0), (.14, .7), (0, .74)], 6), (x, -2.55, -.1), (-.4, 0, 0), kind="wood")
    puff((-.3, .8, 2.3), 1.35, .6, 13); bed(3.7, 3.0, .35, 8, (.4, -.3))
def TrashBags():
    item("TrashBags", 512, note="Мешки с мусором")
    def f(k): s = noise(np.stack([np.arctan2(k.L[:, 1], k.L[:, 0]) * 2.2, k.L[:, 2] * .5, k.L[:, 2] * 0], 1), 2.2, 4); k.shadow(sm(.15, .7, s) * .5); k.glow(sm(-.15, -.7, s) * .55); top_snow(.72, .8)(k); k.gloss(.5, .9)
    for i, (x, y, s, c) in enumerate(((-.6, .4, 1.25, C(66, 72, 112)), (1.1, -.2, 1.05, C(78, 66, 108)), (-.2, -1.2, .85, C(60, 82, 118)))): add(c, lathe([(0, -.1), (.8, -.05), (1.0, .4), (.95, .95), (.6, 1.45), (.2, 1.68), (.16, 1.8), (.36, 2.1), (.2, 2.05), (0, 1.95)], 13, lambda a, j, i=i: 1 + .09 * math.sin(a * 2 * PI * 5 + i * 2) + .05 * math.sin(a * 2 * PI * 3)), (x, y, 0), (.1 * (i - 1), .12 * (1 - i), i), s, kind="matte", fn=f); add(GOLD, torus(.19 * s, .06 * s, 8, 5), V((x, y, 1.72 * s)) + V((.12 * (1 - i) * 1.7 * s, -.1 * (i - 1) * 1.7 * s, 0)), (PI2, 0, 0), kind="matte", dens=.5)
    bed(2.3, 2.2, .35, 4, (-.5, .1))
def Suitcase():
    item("Suitcase", 512, note="Раскрытый чемодан"); RD = C(186, 74, 60); T = (.04, .05, .25); M = Euler(T).to_matrix(); P = lambda x, y, z: M @ V((x, y, z)) + V((0, 0, .05))
    def case(k): cloth()(k); x, y, z = np.abs(k.L).T; k.over(GOLD * .85, sm(.02, 0, .3 - np.minimum(1.25 - x, 9) + 0 * y) * 0); k.over(WOODD, np.maximum(line(x - .75, .2), 0) * .9); top_snow(.8, .8)(k)
    bx(RD, (2.5, 1.7, .55), P(-.2, 0, .3), T, .1, case, "matte"); bx(C(238, 212, 170), (2.2, 1.4, .1), P(-.2, 0, .56), T, .03, cloth(), "matte"); bx(RD, (2.5, .5, 1.6), P(-.2, 1.05, 1.0), (T[0] - .28, T[1], T[2]), .1, case, "matte"); bx(C(238, 212, 170), (2.2, .1, 1.3), P(-.2, .78, .98), (T[0] - .28, T[1], T[2]), .03, cloth(), "matte")
    add(C(76, 128, 190), blobs([((-.7, -.1, .75), (.55, .5, .28)), ((-.3, -.7, .5), (.5, .5, .25)), ((-.6, -1.1, .15), (.6, .4, .2))], .1, 220, 3), kind="matte", fn=cloth(CREAM, .35)); add(CREAM, blobs([((.4, .1, .75), (.6, .45, .25)), ((.9, -.4, .6), (.4, .35, .2))], .1, 160, 3), kind="matte", fn=cloth(C(226, 96, 80), .3)); bx(TEAL, (.55, .8, .2), (1.75, -.6, .25), (0, .1, .5), .04, lambda k: k.over(CREAM, (np.abs(k.NL[:, 0]) > .7) * 1.0), "matte")
    bx(C(64, 60, 88), (.5, .35, .3), (-2.0, -.6, .3), (0, 0, .4), .05, iron_fn, "matte"); bed(2.4, 1.4, .22, 6, (-.1, .1))
def SkisStuck():
    item("SkisStuck", 512, note="Лыжи в снегу"); SK = C(214, 70, 62)
    def ski(k): z = k.L[:, 2]; k.over(CREAM, line(z - 4.1, .5)); k.over(TEAL, line(z - 3.3, .3)); k.over(CREAM, sm(.05, .02, np.abs(k.L[:, 0])) * (z < 3) * .8); k.over(IRON, sm(.2, .25, np.abs(k.L[:, 0])) * .5); top_snow(.8)(k)
    for x, r, y in ((-.75, (.05, -.15, .1), 0), (.7, (-.03, .13, -.15), .15)):
        S = [[(sx * w, y0 + sy, z) for sx, sy in ((-1, -.05), (1, -.05), (1, .06), (-1, .06))] for z, w, y0 in ((-1.0, .26, 0), (1.5, .24, 0), (4.4, .27, 0), (5.1, .27, -.12), (5.6, .2, -.35), (5.85, .08, -.5))]; add(SK, loft(S), (x, y, 0), r, kind="candy", fn=ski); M = Euler(r).to_matrix(); bx(IRON, (.6, .3, .55), M @ V((0, -.15, 2.1)) + V((x, y, 0)), r, .05, iron_fn, "matte")
    for x, r in ((-1.8, (.1, -.3, 0)), (1.7, (.16, .26, 0))): M = Euler(r).to_matrix(); add(C(120, 134, 170), lathe([(.07, -.6), (.07, 4.0), (0, 4.02)], 6), (x * .7, .5, 0), r, kind="matte"); add(C(58, 58, 88), lathe([(.1, 3.5), (.13, 3.6), (.12, 4.2), (.16, 4.3), (0, 4.36)], 7), (x * .7, .5, 0), r, kind="matte"); add(RED, torus(.34, .05, 10, 4), M @ V((0, 0, .55)) + V((x * .7, .5, 0)), (PI2 + r[0], r[1], 0), kind="matte", dens=.5)
    bed(1.9, 1.4, .6, 5, (0, .2))
def GrassDry():
    item("GrassDry", 256, note="Сухая трава"); q = random.Random(3)
    for i in range(17): a = q.uniform(0, 6.28); o = q.uniform(.05, .45); l = q.uniform(1.2, 2.2); d = V((math.cos(a), math.sin(a), 0)); w = V((-d.y, d.x, 0)) * .085; b = q.uniform(.3, .85); p = [d * o + V((0, 0, -.15)), d * (o + b * .3) + V((0, 0, l * .55)), d * (o + b) + V((0, 0, l * .92))]; bm = loft([[p[0] - w, p[0] + w, p[0] + w + d * .05, p[0] - w + d * .05], [p[1] - w * .8, p[1] + w * .8, p[1] + w * .8 + d * .05, p[1] - w * .8 + d * .05], [p[2] - w * .15, p[2] + w * .15, p[2] + w * .15 + d * .02, p[2] - w * .15 + d * .02]]); add(STRAW if i % 3 else C(200, 148, 88), bm, kind="matte", fn=lambda k: (k.shadow(sm(1.0, 0, k.P[:, 2]) * .5), k.glow(sm(1.0, 2, k.P[:, 2]) * .5)))
    bed(1.4, 1.25, .35, 2)
def Bones():
    item("Bones", 512, note="Кости"); f = lambda k: (k.shadow(sm(.1, .6, fbm(k.P, 1.4, 3)) * .35), k.over(C(196, 172, 146), sm(.2, .6, fbm(k.P, .9, 8)) * .5), top_snow(.8, .8)(k))
    for i in range(5): x = -2.6 + i * .8; h = 1.9 - abs(i - 1.8) * .22; [add(BONE, tube([(x, .3, .55), (x - .05, .3 + s * .75, h * .75 + .2), (x - .12, .3 + s * 1.15, h * .45), (x - .2, .3 + s * .95, .0)], lambda t: .15 * (1 - .5 * t), 5, 2), kind="matte", fn=f) for s in (-1, 1)]
    for i in range(9): add(BONE, lathe([(0, -.2), (.2, -.17), (.26, 0), (.2, .17), (0, .2)], 7), (-3.1 + i * .47, .3, .5 - .02 * i), (0, PI2, 0), kind="matte", fn=f, dens=.8)
    def skull(k): f(k); [k.over(C(52, 40, 66), sm(.05, -.03, np.hypot((k.L[:, 0] - .15) / 1.0, (k.L[:, 2] - .18)) - .24) * (np.abs(k.NL[:, 1]) > .3)) for _ in (0,)]; k.over(C(52, 40, 66), sm(.04, -.02, np.hypot(k.L[:, 1] * 1.4, k.L[:, 2] + .12) - .16) * (k.L[:, 0] > 1.0))
    add(BONE, blobs([((0, 0, .1), (.72, .56, .52)), ((.75, 0, -.08), (.62, .34, .34)), ((1.2, 0, -.14), (.3, .28, .24))], .1, 320, 3), (2.3, -.3, .75), (.1, .15, -.4), kind="matte", fn=skull)
    for s in (-1, 1): add(C(176, 146, 122), tube([(2.0, -.25 + s * .4, 1.2), (1.6, -.2 + s * 1.1, 1.7), (1.9, -.2 + s * 1.45, 2.4)], lambda t: .15 * (1 - .8 * t), 6, 3), kind="wood", fn=round_fn(False))
    add(BONE, lathe([(0, -1.0), (.24, -.92), (.26, -.72), (.12, -.55), (.12, .55), (.26, .72), (.24, .92), (0, 1.0)], 8), (.6, -1.3, .3), (PI2, .2, 1.2), kind="matte", fn=f); bed(3.6, 1.6, .4, 5, (-.3, .2))

ALL = {f.__name__: f for f in (Pallet, PlankPile, CrateBroken, FishCrate, OldSled, FenceBroken, ChopBlock, BranchA, BranchB, BranchPile, BarrelRust, BarrelFallen, BucketTin, CableSpool, TireFlat, TireStack, TireStuck, MetalScrap, Cone, CarBuried, SandBags, TarpHeap, TrashBags, Suitcase, SkisStuck, GrassDry, Bones)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
