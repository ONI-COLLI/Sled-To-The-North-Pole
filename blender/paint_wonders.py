"""Рисованные «чудеса» — своя постройка каждой местности и ловушки к ней (раздел Models.Wonders).
sh blender/roadside_all.sh blender/paint_wonders.py Models/WondersPainted ПАПКА_ЛОГОВ Деталь ...
Большая постройка — две детали со своими картинками (LAYOUT). Вход смотрит в -Y (в Roblox -Z), x зеркально, места добычи — в WonderGen.luau.
Светящиеся куски: без метки — тёплый свет, Ember — угли и огонь, Blue — кристаллы. Столкновения — solid()."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_landmarks import *
import paint_landmarks as pl
LAYOUT = {"Sawmill": ["Sawmill", "SawmillYard"], "TrapperLodge": ["TrapperLodge", "LodgeYard"], "FrozenShip": ["FrozenShip", "ShipRig"], "MineGate": ["MineGate", "MineRock"],
          "MountainTemple": ["MountainTemple", "TempleRoof"], "IcePalace": ["IcePalace", "PalaceTowers"], "BurntHall": ["BurntHall", "BurntTower"],
          "BearTrap": ["BearTrap"], "BearTrapShut": ["BearTrapShut"], "FirePile": ["FirePile"], "IceHole": ["IceHole"], "RollLog": ["RollLog"], "RollRock": ["RollRock"]}
prism = vk.prism; BRASS, CHAR, CHARL, TILE = C(226, 162, 70), C(74, 62, 78), C(112, 90, 92), C(54, 134, 138)
def sol(M, x, y, z, sx, sy, sz, rot=(0, 0, 0)): q = M @ Tm((x, y, z), rot); solid(*q.translation, sx, sy, sz, tuple(q.to_euler()))
def wallbox(a, b, c, t=.8):
    """коробка-столкновение по плоскости: a-b вдоль низа, c — точка над a"""
    a, b, c = V(a), V(b), V(c); u = (b - a); v = c - a; v = v - u.normalized() * v.dot(u.normalized()); n = v.cross(u).normalized(); m = Matrix((u.normalized(), n, v.normalized())).transposed(); p = a + u / 2 + v / 2
    if m.determinant() < 0: m = Matrix((u.normalized(), -n, v.normalized())).transposed()
    solid(*p, u.length, t, v.length, tuple(m.to_euler()))
def shard(p, d, r, L, seed=1, col=ICE1, tag=None, n=6):
    """кристалл гранями: светлая вершина, тёмный корень"""
    q = random.Random(seed); w = [q.uniform(.86, 1.14) for _ in range(n)]; o = (q.uniform(-.25, .25) * r, q.uniform(-.25, .25) * r); g = lambda k, z, c=(0, 0): [(c[0] + r * k * w[i] * math.cos(2 * PI * i / n), c[1] + r * k * w[i] * math.sin(2 * PI * i / n), z) for i in range(n)]
    bm = loft([g(.8, 0), g(1, L * .14), g(.86, L * .68), g(.06, L, o)]); e = V(aim(d)); e = (Euler(e).to_matrix() @ Euler((0, 0, seed)).to_matrix()).to_euler()
    if tag is not None: G(bm, p, tuple(e), tag=tag); return
    def f(k): t = k.L[:, 2] / L; c = k.col.copy(); k.over(cool(c), sm(.45, -.1, t) * .75); k.over(lite(c), sm(.5, 1, t) * .7); a = np.arctan2(k.NL[:, 1], k.NL[:, 0]); k.over(WHITE, (np.sin(a * 3 + seed) > .55) * .35); k.over(cool(c), (np.sin(a * 2 + seed * 2) < -.6) * .3); k.over(WHITE, sm(.05, .0, np.abs(t - .68)) * .5)
    add(col, bm, p, tuple(e), kind="candy0", fn=f, dens=.9)
def heap(c, rx, ry, h, col, seed=1):
    """кучка опилок, угля, руды"""
    q = random.Random(seed); add(col, lathe([(1.06, -.15), (1, 0), (.62, .55), (.25, .92), (0, 1)], 12, lambda a, i: 1 + .12 * math.sin(a * 2 * PI * 3 + seed + i)), c, (0, 0, seed), (rx, ry, h), "matte", lambda k: (k.shadow(sm(.1, .6, noise(k.P, 2.2, 4)) * .4), k.glow(sm(-.1, -.6, noise(k.P, 2.2, 4)) * .5), k.shadow(sm(.05, -.03, dots(k, .3, .2, 5, 0, .5)[0]) * .25)))
def logwall(a, b, n, r=.64, z=.55, col=WOOD, ext=.9, skip=()):
    """сруб от a до b: n брёвен"""
    a, b = V((*a, 0)), V((*b, 0)); d = (b - a).normalized() * ext
    for i in range(n):
        if i in skip: continue
        h = V((0, 0, z + r + i * r * 1.74)); log(a - d + h, b + d + h, r, col * (1, .93, 1.05)[i % 3], 8, seq(round_fn(), frost(1.6, .7, out=True)), .75)

# ================================================================ лесопилка: сосновый лес
def Sawmill():
    item("Sawmill", 2048, note="Лесопилка"); q = random.Random(3)
    def deck(k): boards(1.55, 0, 1, .03)(k); d = np.maximum(np.abs(k.P[:, 0]) - 14.5, np.abs(k.P[:, 1]) - 7.6) + 1.3 * fbm(k.P, .5, 6); k.over(SNOWB, sm(.6, .9, d) * (k.N[:, 2] > .5)); k.over(SNOWC, sm(.9, 1.4, d) * (k.N[:, 2] > .5)); s = np.hypot(k.P[:, 0] * .5, k.P[:, 1] * 1.0) + 1.6 * noise(k.P, .8, 4); k.over(C(240, 206, 142), sm(4.2, 2.6, s) * .75 * (k.N[:, 2] > .5))
    bx(WOODL * .94, (34, 20, .6), (0, 0, .2), r=.08, fn=deck, dens=.9); solid(0, 0, .2, 34, 20, .6)
    for x in (-16, -5.5, 5.5, 16):
        for y in (-8.6, 8.6): log((x, y, .4), (x, y, 10.3), .56, WOOD, 9, seq(round_fn(), frost(1.9, .8)), .8); stone((1.5, 1.4, .75), (x, y, .35), (0, 0, x), int(x * 3 + y), 14, ROCK3, 1.4, .3, z=.5); solid(x, y, 5, 1.2, 1.2, 10)
        log((x, -9.6, 10.3), (x, 9.6, 10.3), .44, WOODD, 8, dens=.7)
        for s in (-1, 1): bar((x, s * 8.4, 7.2), (x, s * 5.4, 10.1), .5, .5, WOOD)
    for y in (-8.6, 8.6):
        log((-18, y, 10.75), (18, y, 10.75), .5, WOOD, 9, dens=.7)
        for x in (-16, -5.5, 5.5, 16):
            for s in (-1, 1):
                if abs(x + s * 2.6) < 17: bar((x, y, 7.4), (x + s * 2.6, y, 10.3), .42, .42, WOOD)
    rf = Roof(37.4, 11.4, 10.05, 17.6, .16, .4); rf.tiles(TILE, .5, 9, 5); rf.snow(.5, .6, 1.25, 7, 26)
    def gab(k):
        boards(1.3, 2, 1, .05)(k); y, z = k.P[:, 1], k.P[:, 2] - 13.2; r = np.hypot(y, z); a = np.arctan2(z, y); R_ = 1.75 + .28 * ((a / (2 * PI) * 18) % 1); k.over(WOODD, sm(.35, .2, r - R_)); k.over(STEEL, sm(.06, -.02, r - R_)); k.over(lite(STEEL), sm(.05, 0, np.abs(r - 1.1) - .08) * .8); k.over(RED, sm(.5, .42, r))
    for s in (-1, 1):
        rf.end(s * 16, 9.0, WOODL, .4, 10.6, gab, 1.0); rake(rf, s * 18.75, WOODD, .9, .42)
    for x in (-11, 0, 11):
        for s in (-1, 1): bar((x, s * 10.6, rf.z(x, .93) - .18), (x, 0, rf.z(x, 0) - .2), .4, .36, WOOD, dens=.6)
    an = math.atan2(8, 11.4); [solid(0, s * 5.7, 14.1, 37.4, 13.7, .8, (-s * an, 0, 0)) for s in (-1, 1)]
    icicles(-18, 18, -11.35, 10.0, 20, 4, 0, .5, 1.7)
    # задняя стена: доски и окно, инструмент
    bx(WOODL, (33.4, .4, 8.4), (0, 8.8, 4.7), r=.05, fn=seq(boards(1.4, 0, 2, .07), frost(2.0, .7, out=True)), dens=.8); solid(0, 8.8, 4.8, 33, .7, 8.8); win((-9, 8.8, 5.6), 3.6, 2.6, PI, t=.6); win((5.4, 8.8, 5.6), 3.2, 2.6, PI, t=.6)
    for s in (-1, 1): [bar((s * 16, -8.4, z), (s * 16, 8.4, z), .3, .5, WOOD) for z in (2.0, 3.6)]; solid(s * 16, 0, 2.3, .5, 17, 3.4)
    def sawb(k): iron_fn(k); k.over(lite(STEEL), line(k.L[:, 2] + .05, .16) * .7)
    with fr((-2.2, 8.4, 5.6), (0, .25, 0)): add(STEEL, prism([(-2.2, .28), (-2.2, -.3)] + [(-2.2 + (i + .5) * .3, (-.62 if i % 2 == 0 else -.36)) for i in range(14)] + [(2.2, -.3), (2.2, .28)], .1, 0), kind="matte", fn=sawb); [log((s * 2.3, 0, -.5), (s * 2.3, 0, .8), .14, RED, 6, lambda k: None) for s in (-1, 1)]
    for i, x in enumerate((1.2, 2.2)): log((x, 8.45, 3.6), (x + .1, 8.45, 6.8), .12, WOODL, 6); add((RED, STEEL)[i], loft([[(x - .5, y, 6.9), (x - .5, y, 6.2), (x + .2, y * .8 + 1.7, 6.35), (x + .2, y * .8 + 1.7, 6.75)] for y in (8.36, 8.54)]), kind="matte", fn=lambda k, x=x: k.over(STEEL, sm(x - .2, x - .3, k.P[:, 0])))
    # станина, ролики, бревно, пила
    for y in (-2.15, 2.15): bx(WOOD, (17.4, .75, .75), (0, y, 3.1), fn=boards(9, 0, 2, joint=0)); [bx(WOODD, (.75, .75, 2.4), (x, y, 1.7), fn=boards(9, 2, 0, joint=0)) for x in (-7.8, 0, 7.8)]; [bar((x, y, .9), (x + s * 2.6, y, 2.8), .4, .4, WOODD) for x, s in ((-7.6, 1), (7.6, -1), (0, 1), (0, -1))]
    for x in (-7.8, 7.8): bx(WOODD, (.6, 4, .6), (x, 0, 2.2), fn=boards(9, 1, 0, joint=0))
    for x in (-6.4, -3.6, 3.6, 6.4): log((x, -2.5, 3.62), (x, 2.5, 3.62), .32, STEEL, 9, iron_fn, .7, "matte"); [add(RED, lathe([(0, 0), (.46, 0), (.46, .2), (0, .24)], 9), (x, s * 2.5, 3.62), (-s * PI2, 0, 0), kind="candy", dens=.7) for s in (-1, 1)]
    N = 22; blade = [(3.15 * (1.0 if j else .87) * math.cos(2 * PI * (i + (0 if j else .28)) / N), 3.15 * (1.0 if j else .87) * math.sin(2 * PI * (i + (0 if j else .28)) / N)) for i in range(N) for j in (0, 1)]
    def bl(k): r = np.hypot(k.L[:, 0], k.L[:, 2]); k.shadow(sm(.3, .8, np.sin(r * 9)) * .25); k.over(WHITE, sm(2.65, 2.85, r) * .6); k.over(WHITE, sm(.86, .98, np.cos(2 * np.arctan2(k.L[:, 2], k.L[:, 0]) - 1.2)) * .55); k.over(RED, sm(.05, -.05, np.abs(r - 1.45) - .22)); k.over(C(190, 116, 80), sm(.25, .55, fbm(k.P, .9, 3)) * .5)
    add(STEEL, prism(blade, .2, 0), (0, 0, 3.95), kind="candy0", fn=bl, dens=1.5); [add(IRON, lathe([(0, 0), (.85, 0), (.8, .3), (.35, .42), (0, .42)], 12), (0, s * .1, 3.95), (-s * PI2, 0, 0), kind="matte", fn=iron_fn) for s in (-1, 1)]
    bar((-1.5, .75, 6.9), (1.5, .75, 6.9), .4, .3, RED, lambda k: None, kind="candy"); lath(RED, [(-3.1, .75, 3.9), (-2.7, .75, 5.9), (-1.4, .75, 6.95)], .18, 6, 3, lambda k: None, "candy"); lath(RED, [(3.1, .75, 3.9), (2.7, .75, 5.9), (1.4, .75, 6.95)], .18, 6, 3, lambda k: None, "candy")
    log((-9.4, 0, 5.0), (-.3, 0, 5.0), 1.12, BARK, 13, seq(round_fn(), top_snow(.86, .8, .8)), 1.1)
    def half(k): f = np.abs(k.NL[:, 1]) > .95; k.over(WOODL, (f | (np.abs(k.NL[:, 0]) > .8)) * 1.0); k.shadow(f * sm(.2, .7, noise(k.L, (.25, 1, 2.2), 5)) * .4); k.over(WOODD, f * line((np.abs(k.L[:, 2]) * 2.4) % 1 - .5, .2) * .35)
    for s in (-1, 1): add(BARK, loft([[(x, s * 1.1 * math.sin(PI * i / 7), -1.1 * math.cos(PI * i / 7)) for i in range(8)] for x in (.6, 8.8)]), (0, s * .28, 5.0), (0, 0, s * .03), kind="wood", fn=half)
    heap((.3, -.5, .45), 2.3, 1.5, 1.1, C(242, 208, 146), 4); heap((-1.4, 1.0, .45), 1.5, 1.2, .6, C(236, 198, 134), 7)
    solid(0, 0, 2, 17.4, 5.2, 3.2); solid(-4.8, 0, 5, 9.2, 2.2, 2.2); solid(4.7, 0, 5, 8.4, 2.8, 2.0)
    # мотор с ремнём и трубой
    def mot(k): k.shadow(sm(.1, .6, fbm(k.P, .8, 3)) * .3); f = k.NL[:, 0] > .5; k.over(DARK, (f | (k.NL[:, 0] < -.5)) * line((k.L[:, 2] * 2.6) % 1 - .5, .3) * (np.abs(k.L[:, 1]) < 1.1) * .8); k.over(CREAM, line(k.L[:, 2] - .55, .3) * (np.abs(k.NL[:, 1]) > .5)); k.over(GOLD, sm(.4, .34, np.hypot(k.L[:, 0], k.L[:, 2] + .3)) * (np.abs(k.NL[:, 1]) > .5))
    bx(RED, (3.2, 3.2, 2.5), (13.0, 5.4, 1.95), r=.24, fn=mot, kind="candy"); bx(IRON, (3.7, 3.6, .5), (13.0, 5.4, .7), r=.1, fn=iron_fn, kind="matte"); solid(13, 5.4, 1.9, 3.7, 3.6, 3.0); add(IRON, lathe([(0, 0), (1.25, 0), (1.3, .1), (1.3, .5), (1.2, .55), (.4, .35), (0, .35)], 16), (13.0, 3.8, 2.3), (PI2, 0, 0), kind="matte", fn=iron_fn)
    for z, e in ((3.4, .55), (1.25, -.5)): bar((.4, 3.5, 3.95 + e), (13.0, 3.5, z), .12, .45, DARK, lambda k: None, .02, .5, "matte")
    add(IRON, lathe([(0, 0), (.7, 0), (.7, .5), (0, .5)], 12), (0, 3.75, 3.95), (PI2, 0, 0), kind="matte", fn=iron_fn); rod((0, .3, 3.95), (0, 3.6, 3.95), .2, STEEL, 7)
    rod((14, 6.4, 3), (14, 6.4, 16.2), .36, IRON, 9); add(IRON, lathe([(.8, 0), (.85, .1), (.15, .6), (0, .62)], 9), (14, 6.4, 16.4), kind="matte", fn=iron_fn); puff((14, 6.4, 16.75), .62, .4, 9)
    for x in (-5.5, 5.5): lantern((x, -9.7, 8.0), .95, .7); bar((x, -8.6, 10.2), (x, -10.1, 10.2), .3, .3)
    for x, a, b, h, i in ((-10.5, 5.5, 1.5, .9, 1), (10.8, 5.0, 1.4, .8, 2)): drift((x, -11.2, -.1), a, b, h, i, 13, 4, -.8, .1)
    drift((0, 11.2, -.1), 15, 2.0, 1.5, 5, 18, 4, -.8, .1)

def SawmillYard():
    item("SawmillYard", 1024, note="Лесопилка: колесо, брёвна, доски"); c = V((21.5, 1, 6.2)); q = random.Random(5)
    wet = lambda k: (k.over(ICE1, sm(.2, .5, noise(k.P, (.6, .6, .9), 4) - (k.P[:, 2] - 6) * .06) * .75), k.over(SNOWC, sm(.55, .7, k.N[:, 2] + .3 * fbm(k.P, .9, 5))))
    for s in (-1, 1):
        add(WOOD, torus(6.5, .42, 26, 6), c + V((s * 1.3, 0, 0)), (0, 0, PI2), kind="wood", fn=wet)
        for k in range(4): a = PI * k / 4 + .2; bar(c + V((s * 1.3, 6.3 * math.cos(a), 6.3 * math.sin(a))), c - V((-s * 1.3, 6.3 * math.cos(a), 6.3 * math.sin(a))), .5, .4, WOODL)
        add(IRON, lathe([(0, 0), (1.0, 0), (.95, .35), (.4, .5), (0, .5)], 12), c + V((s * 1.5, 0, 0)), (0, s * PI2, 0), kind="matte", fn=iron_fn)
    for k in range(14): a = 2 * PI * k / 14; bx(WOODL if k % 2 else WOOD, (2.7, .26, 1.9), c + V((0, 6.7 * math.cos(a), 6.7 * math.sin(a))), (a - PI2, 0, 0), .05, seq(boards(.9, 0, 2, joint=0), wet), dens=.8)
    rod(c - V((5.3, 0, 0)), c + V((2.6, 0, 0)), .4, IRON, 9)
    bar((24.6, 1, 0), (24.6, 1, 6.6), .8, .8, WOODD); [bar((24.6, 1 + s * 3.4, 0), (24.6, 1, 5.2), .5, .5, WOODD) for s in (-1, 1)]
    # жёлоб с замёрзшей водой
    for y in (7.5, 13): [bar((21.5 + s * 1.7, y, 0), (21.5 + s * 1.1, y, 13.5), .5, .5, WOODD) for s in (-1, 1)]; bar((19.6, y, 13.3), (23.4, y, 13.3), .5, .5, WOOD)
    bx(WOOD, (2.6, 13.6, .3), (21.5, 8.2, 13.7), fn=boards(.9, 1, 0, joint=0)); [bx(WOODL, (.3, 13.6, 1.2), (21.5 + s * 1.3, 8.2, 14.2), fn=boards(.6, 1, 2, joint=0)) for s in (-1, 1)]; bx(ICE1, (2.3, 13.4, .5), (21.5, 8.2, 14.1), r=.1, fn=fallfn_y, kind="candy0")
    add(ICE1, loft([[(21.5 + x * w, y + d * .5 * (1 - x * x), z + d * .2) for x, d in ((-1, 0), (-.5, 1), (0, 1.2), (.5, 1), (1, 0), (.5, -.8), (0, -.9), (-.5, -.8))] for y, z, w in ((2.2, 14.3, 1.1), (1.1, 14.1, 1.15), (.3, 13.2, 1.2), (.0, 12.2, .9), (.0, 10.8, .4))]), kind="candy0", fn=pl.fallfn)
    icicles(20.4, 22.6, 1.0, 13.9, 5, 5, 0, .8, 2.2)
    for s in (-1, 1): icicles(3, 14.5, -(21.5 + s * 1.4), 13.6, 7, 6 + s, PI2, .5, 1.5)
    add(ICE1, lathe([(1.03, -.4), (1, .16), (.6, .2), (0, .2)], 18, lambda a, i: 1 + .08 * math.sin(a * 2 * PI * 4)), (21.5, 1, 0), (0, 0, 0), (4.6, 9.4, 1), "candy0", lambda k: (icefn(2.6, 2)(k), k.over(SNOWC, sm(.75, .95, np.hypot((k.P[:, 0] - 21.5) / 4.6, (k.P[:, 1] - 1) / 9.4) + .15 * fbm(k.P, .7, 4)))))
    solid(21.5, 1, 6, 3.2, 13, 12)
    # штабель брёвен
    for i, (dx, z) in enumerate(((-2.45, 1.15), (0, 1.15), (2.45, 1.15), (-1.22, 3.25), (1.22, 3.25), (0, 5.35))): log((-22 + dx, -7.2 + q.uniform(-.5, .5), z), (-22 + dx + .1, 7.4 + q.uniform(-.5, .5), z), 1.16, BARK * (1, 1.12, .9)[i % 3], 11, seq(round_fn(), top_snow(.5, .5, .95), low_snow(.8)))
    for s in (-1, 1): [log((-22 + s * 3.9, y, -.2), (-22 + s * 4.2, y, 4.2), .3, WOOD, 7) for y in (-4.4, 4.6)]
    quilt(-23.3, -20.7, -6.6, 6.8, 6.35, .8, 3); solid(-22, 0, 1.2, 7.4, 14.6, 2.4); solid(-22, 0, 3.4, 4.8, 14.6, 2.2); solid(-22, 0, 5.6, 2.4, 14.4, 2.2)
    # штабель досок
    for i in range(5):
        for j in range(3): bx((WOODL, C(236, 190, 126), WOODL * .92)[(i + j) % 3], (1.4, 9 + .4 * ((i * j) % 3), .42), (11.95 + j * 1.46, -3.6 + .1 * (i % 2), .75 + i * .62), (0, 0, .015 * (i % 3 - 1)), .05, boards(9, 1, 0, joint=0), dens=.8)
        if i < 4: [slab(WOODD, (4.4, .3, .2), (13.4, y, 1.06 + i * .62)) for y in (-6.6, -.8)]
    solid(13.4, -3.6, 1.9, 4.5, 9.4, 3.2)
    # колода с топором, пень, тележка снега вокруг
    stump = lambda x, y, r, h: log((x, y, -.3), (x, y, h), r, BARK, 12, round_fn()); stump(-13, -13.0, 1.4, 1.6); stump(-9.6, -14.2, 1.0, .9); solid(-13, -13, .8, 2.5, 2.5, 1.6)
    log((-13.4, -13, 1.7), (-11.6, -13.4, 3.6), .13, WOODL, 6); add(STEEL, loft([[(-14.1, y, 1.35), (-14.0, y, 2.2), (-13.1, y * 1 + 0, 2.25), (-13.2, y, 1.65)] for y in (-13.12, -12.88)]), kind="matte", fn=lambda k: k.over(RED, sm(-13.6, -13.5, k.P[:, 0])))
    for x, y, a, b, h, i in ((-22, -9.4, 4.6, 2.0, 1.1, 1), (-22.5, 10, 5.0, 2.4, 1.4, 2), (26.4, -3, 2.0, 5.0, 1.3, 3), (18.5, 13.5, 4.4, 2.0, 1.2, 4), (-26.6, 1.5, 1.8, 6.0, 1.2, 6)): drift((x, y, -.1), a, b, h, i, 13, 4, -.9, .15)
def fallfn_y(k): n = noise(k.P, (1.2, .1, 1), 5); k.over(C(198, 236, 254), sm(.1, .55, n) * .8); k.over(ICED, sm(.05, -.6, n) * .6); k.over(SNOWC, sm(.4, .7, fbm(k.P, .5, 7) + .2))

# ================================================================ дом зверолова: глухая тайга
def TrapperLodge():
    item("TrapperLodge", 2048, note="Дом зверолова"); q = random.Random(4); LF = seq(round_fn(), frost(1.7, .7, out=True))
    bx(STONE, (21.6, 15.4, .9), (0, 0, .15), fn=seq(stone_fn(1.6, .8), snowtop(.6)), dens=.5); bx(WOODL, (20, 14, .3), (0, 0, .67), r=.04, fn=boards(1.35, 1, 0), dens=.8); solid(0, 0, .4, 21.4, 15.2, .8)
    for s in (-1, 1): logwall((s * 10, -7), (s * 10, 7), 8); logwall((s * 10, -7), (s * 3.2, -7), 8, ext=.35)
    for s in (-1, 1): [log((s * 10, -7, .55 + .64 + i * 1.114), (s * 11, -7, .55 + .64 + i * 1.114), .64, WOOD * (1, .93, 1.05)[i % 3], 8, LF, .7) for i in range(8)]
    logwall((-10, 7), (10, 7), 8); top = .55 + 7 * 1.114 + 1.28; solid(0, 7, 5, 21.4, 1.3, 9.4)
    for s in (-1, 1): solid(s * 10, 0, 5, 1.3, 15.2, 9.4); solid(s * 6.7, -7, 5, 7.2, 1.3, 9.4)
    log((-3.6, -7, 9.0), (3.6, -7, 9.0), .62, WOOD, 9); solid(0, -7, 9.4, 7, 1.3, 1.6)
    # косяк и дверь
    for s in (-1, 1): bx(WOODL, (.7, 1.7, 7.9), (s * 2.95, -7, 4.8), fn=boards(9, 2, 0, joint=0))
    bx(WOODL, (7.0, 1.75, .7), (0, -7, 8.7), fn=boards(9, 0, 2, joint=0)); a = R(-104)
    def dr(k): boards(.95, 2, 0, .05, 0)(k); k.over(IRON, np.maximum(line(k.L[:, 2] - 2.4, .3), line(k.L[:, 2] + 2.4, .3)) * (k.L[:, 0] < 1.8)); x, z = k.L[:, 0], k.L[:, 2]; k.over(CREAM, sm(.12, 0, np.hypot(x, z) - .95)); k.over(RED, sm(.08, 0, np.hypot(x, z) - .72)); [k.over(CREAM, sm(.05, -.02, np.hypot(x - u, z - v) - r)) for u, v, r in ((0, -.14, .26), (-.32, .18, .13), (0, .32, .13), (.32, .18, .13))]
    hc = V((2.7, -7.75, .85)); bx(C(58, 120, 104), (5.0, .4, 7.4), hc + V((math.cos(a) * 2.5, math.sin(a) * 2.5, 3.7)), (0, 0, a), fn=dr, dens=1.2); solid(*(hc + V((math.cos(a) * 2.5, math.sin(a) * 2.5, 3.7))), 5, .5, 7.4, (0, 0, a))
    for x in (-6.8, 6.8): win((x, -7, 5.2), 2.8, 2.6, 0, RED, t=1.55); [bx(C(58, 120, 104), (1.4, .26, 3.3), (x + s * 2.6, -7.75, 5.2), fn=boards(.7, 2, 0, .05, 0)) for s in (-1, 1)]
    win((-10, -1.6, 5.2), 2.8, 2.6, -PI2, RED, t=1.55); win((10, -3.6, 5.2), 2.6, 2.6, PI2, RED, t=1.55)
    # крыша и навес над входом
    rf = Roof(24.8, 8.9, 8.5, 16.6, .16, .4); rf.tiles(C(168, 74, 66), .5, 8, 5); rf.snow(.5, .58, 1.2, 3, 22)
    for s in (-1, 1):
        rf.end(s * 10, 7.2, WOODL, .6, top - .2, boards(1.2, 2, 1, joint=0), .9); rake(rf, s * 12.45, WOODD, .9, .42); win((s * 10, 0, 12.2), 1.7, 1.7, s * PI2, CREAM, sill=False, t=.9); solid(s * 10, 0, 12.4, .8, 9, 6)
    an = math.atan2(8.35, 8.9); [solid(0, s * 4.45, 12.5, 24.8, 12.2, .8, (-s * an, 0, 0)) for s in (-1, 1)]; icicles(-12, -4.4, -8.85, 8.42, 5, 6); icicles(4.4, 12, -8.85, 8.42, 5, 7)
    pr = Roof(5.6, 4.6, 8.2, 11.9, .12, .1, PI2, (0, -10.2)); pr.tiles(C(168, 74, 66), .4, 3, 4); pr.snow(.4, .62, .85, 5, 8); solid(0, -10.2, 10.6, 8, 5.6, 1)
    for s in (-1, 1): log((s * 3.7, -12.0, .2), (s * 3.7, -12.0, 8.6), .42, WOODL, 9, seq(round_fn(), frost(1.6))); solid(s * 3.7, -12, 4.4, .9, .9, 8.6); bar((s * 3.7, -12, 6.6), (s * 1.9, -12, 8.5), .4, .4, WOOD); bar((s * 3.7, -12.2, 8.5), (s * 3.7, -7.6, 8.5), .5, .5, WOOD)
    log((-4.5, -12.0, 8.5), (4.5, -12.0, 8.5), .42, WOODL, 9)
    for s in (-1, 1): bar((s * 4.7, -12.75, 8.15), (0, -12.75, 12.0), .8, .35, WOODD)
    # череп с рогами на фронтоне навеса
    B = V((0, -12.6, 9.3)); bone = lambda k: (k.shadow(sm(.1, .6, noise(k.P, 1.6, 3)) * .25), k.over(C(196, 160, 128), sm(.3, .7, noise(k.P, (3, 3, .8), 5)) * .4))
    def sk_(k): bone(k); f = k.NL[:, 1] < .1; [k.over(COAL, sm(.03, -.05, np.hypot((k.L[:, 0] - s * .42) * 1.1, k.L[:, 2] - .25) - .23) * f) for s in (-1, 1)]; [k.over(COAL, sm(.03, -.03, np.hypot((k.L[:, 0] - s * .13) * 1.6, k.L[:, 2] + 1.05) - .15) * f) for s in (-1, 1)]
    add(BONE, loft([[(w * math.cos(2 * PI * i / 10), d * math.sin(2 * PI * i / 10), z) for i in range(10)] for z, w, d in ((-1.35, .22, .2), (-1.2, .36, .34), (-.5, .42, .42), (.05, .72, .5), (.5, .74, .52), (.85, .45, .36), (.95, .15, .15))]), B, kind="cream", fn=sk_, dens=2)
    for s in (-1, 1):
        for P_, w in (([(.4, 0, .75), (1.5, -.2, 1.0), (2.9, -.2, 2.1), (3.3, 0, 3.9)], .26), ([(1.5, -.2, 1.0), (1.6, -.4, 2.5)], .18), ([(2.3, -.2, 1.55), (2.3, -.4, 3.3)], .18), ([(3.0, -.2, 2.3), (4.2, -.3, 3.2)], .18)): lath(BONE, [B + V((s * x, y, z)) for x, y, z in P_], lambda t, w=w: w * (1 - .6 * t), 7, 3, bone, "cream")
    # крыльцо
    bx(WOODL, (12, 4.6, .4), (0, -10.0, .5), fn=seq(boards(1.1, 0, 1), top_snow(1.02, .6)), dens=.9); solid(0, -10, .4, 12, 4.6, .6); bx(WOOD, (7, 1.3, .35), (0, -12.9, .2), fn=boards(1.2, 0, 1)); solid(0, -12.9, .15, 7, 1.3, .4)
    lantern((4.6, -8.7, 6.4), .9, .5); firewood(-10.6, -8.6, .1, 6, 3, 1.7, .4, .86); solid(-8.4, -8.6, 1.3, 5.2, 1.7, 2.6); ledge(-10.8, -6, -8.6, 2.55, 1.6, .45, seed=8)
    # очаг с трубой: огонь ставит WonderGen
    fx, fy = -7, 4.9
    for s in (-1, 1): bx(STONE, (1.0, 3.0, 3.4), (fx + s * 1.75, fy, 2.5), r=.12, fn=stone_fn(1.0, .65))
    bx(STONE * .9, (4.5, 3.0, 1.7), (fx, fy, 5.0), r=.12, fn=stone_fn(1.1, .65)); bx(C(60, 50, 66), (2.6, .5, 3.6), (fx, fy + 1.2, 2.5), kind="matte", fn=stone_fn(1.0, .65)); bx(STONE * .85, (4.9, 4.2, .4), (fx, fy - .5, 1.0), fn=stone_fn(1.0, .5)); bx(WOODL, (5.2, 1.0, .4), (fx, fy - 1.5, 4.35), fn=boards(9, 0, 1, joint=0))
    for y, aa in ((-.2, .2), (.4, -.25)): log((fx - 1.0, fy + y - .5, 1.4), (fx + 1.0, fy + y - .5 + aa, 1.45), .24, CHARL, 7, round_fn())
    for i in range(5): G(ball(.22, 6, 4), (fx - .8 + i * .4, fy - .6 + .2 * (i % 2), 1.35), tag="Ember")
    can((fx - 1.6, fy - 1.6, 4.55), 1.0, GREEN); add(RED, lathe([(0, 0), (.5, 0), (.56, .28), (.38, .66), (.16, .74), (0, .9)], 11), (fx + 1.3, fy - 1.6, 4.55), kind="candy", fn=lambda k: k.over(CREAM, line(k.L[:, 2] - .32, .13)))
    solid(fx, fy, 3.2, 4.6, 3.2, 5.4); chimney(fx, 5.4, 5.7, 17.0, 2.3); solid(fx, 5.4, 11.5, 2.4, 2.4, 11)
    # постель под мехом
    bx(WOOD, (3.8, 7.2, .7), (7.3, 2.6, 1.6), fn=boards(1.0, 1, 2, joint=0)); [log((7.3 + sx * 1.75, 2.6 + sy * 3.4, .8), (7.3 + sx * 1.75, 2.6 + sy * 3.4, 3.8 if sy > 0 else 2.8), .28, WOODL, 8) for sx in (-1, 1) for sy in (-1, 1)]; bx(CREAM, (3.5, 6.8, .6), (7.3, 2.6, 2.15), r=.24, kind="felt", fn=cloth()); solid(7.3, 2.6, 1.7, 3.9, 7.3, 1.9)
    bx(HIDED, (3.95, 4.8, .55), (7.3, 1.6, 2.4), r=.25, kind="felt", fn=seq(hide, lambda k: (k.over(CREAM, sm(2.0, 2.3, k.L[:, 1] + .3 * noise(k.P, 1.6, 4)))))); bx(C(240, 240, 250), (2.9, 1.4, .6), (7.3, 5.2, 2.6), (.12, 0, 0), .26, cloth(), "felt"); bx(WOODL, (3.4, .3, 1.5), (7.3, 6.0, 3.0), fn=boards(.75, 0, 2, joint=0))
    # стол: карта, нож, лампа; табурет, трофей
    bx(WOODL, (4.6, 2.8, .36), (0, 5.0, 3.42), fn=boards(.92, 0, 1, joint=0)); [log((sx * 1.8, 5 + sy * .9, .8), (sx * 1.8, 5 + sy * .9, 3.3), .22, WOODD, 7) for sx in (-1, 1) for sy in (-1, 1)]; solid(0, 5, 2.2, 4.6, 2.8, 2.8)
    def mp(k): n = fbm(k.L, .9, 4); k.over(C(150, 204, 232), sm(-.02, .06, n) * .8); k.over(C(150, 120, 90), line(n, .05) * .8); k.over(RED, line(k.L[:, 0] - .4 * np.sin(k.L[:, 1] * 3), .07) * (((k.L[:, 1] * 4) % 1) < .6)); k.over(RED, sm(.03, -.03, np.minimum(np.abs(k.L[:, 0] - k.L[:, 1] - .1), np.abs(k.L[:, 0] + k.L[:, 1] - .9)) - .05) * (np.hypot(k.L[:, 0] - .5, k.L[:, 1] - .4) < .25))
    bx(CREAM, (2.2, 1.6, .05), (.2, 4.7, 3.63), (0, 0, .12), .01, mp, "cream", 1.8); lantern((-1.6, 5.6, 4.35), .8); add(STEEL, loft([[(1.5, 4.3, 3.66), (1.62, 4.3, 3.66), (1.62, 4.3, 3.7), (1.5, 4.3, 3.7)], [(1.45, 5.2, 3.66), (1.7, 5.2, 3.66), (1.7, 5.2, 3.7), (1.45, 5.2, 3.7)]]), kind="candy"); log((1.58, 5.2, 3.72), (1.6, 5.8, 3.72), .11, WOODD, 6)
    add(WOODL, lathe([(0, 0), (.85, 0), (.86, .26), (0, .3)], 11), (-.6, 2.5, 2.1), kind="wood"); [log((-.6 + .65 * math.cos(b), 2.5 + .65 * math.sin(b), .8), (-.6 + .45 * math.cos(b), 2.5 + .45 * math.sin(b), 2.15), .12, WOODD, 6) for b in (0, 2.1, 4.2)]
    add(WOODD, lathe([(0, 0), (.95, 0), (.9, .25), (0, .3)], 11), (0, 6.35, 6.8), (PI2, 0, 0), kind="wood")
    for s in (-1, 1): [lath(BONE, [(s * x, 6.2 - y, 6.8 + z) for x, y, z in P_], lambda t, w=w: w * (1 - .55 * t), 6, 3, bone, "cream") for P_, w in (([(.2, .1, .1), (1.2, .5, .4), (2.0, .6, 1.3)], .16), ([(1.2, .5, .4), (1.2, .8, 1.3)], .11))]
    bx(WOODL, (4.2, 1.2, .22), (7.0, 5.9, 6.4), fn=boards(.6, 0, 1, joint=0)); shelfgoods(5.2, 8.7, 5.9, 6.5, 5, 4)
    # шкура на полу, капканы на стене, балка с фонарём
    o = [(-1.4, -2.6), (-2.6, -2.2), (-1.9, -1.2), (-1.7, .6), (-2.8, 1.5), (-1.9, 2.0), (-.7, 1.7), (-.6, 2.7), (0, 3.0), (.6, 2.7), (.7, 1.7), (1.9, 2.0), (2.8, 1.5), (1.7, .6), (1.9, -1.2), (2.6, -2.2), (1.4, -2.6), (0, -2.0)]
    add(HIDED, prism(o, .16, 0), (0, -1.6, .9), (PI2, 0, 0), kind="felt", fn=seq(furry, lambda k: k.over(CREAM, sm(.5, .1, np.abs(k.L[:, 0])) * .35)))
    for x in (-6, 0, 6): log((x, -6.8, 9.9), (x, 6.8, 9.9), .34, WOOD, 8, dens=.6)
    lantern((0, 0, 8.0), .95, .5)
    for x, y, a_, b, h, i in ((-6.5, 8.9, 5.0, 1.8, 1.4, 1), (5.5, 9.0, 6.0, 1.7, 1.2, 2), (12.3, 1.0, 1.6, 5.5, 1.3, 3), (-12.2, 1.5, 1.6, 5.0, 1.2, 4), (8.6, -9.0, 2.6, 1.4, .8, 5)): drift((x, y, -.1), a_, b, h, i, 14, 4, -.8, .15)

def LodgeYard():
    item("LodgeYard", 1024, note="Дом зверолова: рамы со шкурами, вяленая рыба"); q = random.Random(8)
    O = [(-1.3, 0), (-2.1, .5), (-1.6, 1.4), (-1.4, 3), (-2.2, 4), (-1.6, 4.7), (-.6, 4.4), (0, 5.3), (.6, 4.4), (1.6, 4.7), (2.2, 4), (1.4, 3), (1.6, 1.4), (2.1, .5), (1.3, 0), (0, .6)]
    for s, col in ((-1, HIDED), (1, C(238, 226, 214))):
        with fr((s * 15.6, -8, 0), (0, 0, -s * .22)):
            for d in (-1, 1): log((d * 2.7, 0, -.4), (d * 2.55, .1, 8.0), .26, WOODL, 8, seq(round_fn(), frost(1.4))); puff((d * 2.55, .1, 7.95), .4, .35, 8)
            for z in (.9, 7.1): log((-3.3, -.15, z), (3.3, -.15, z), .22, WOOD, 7)
            add(col, prism([(x * 1.02, z) for x, z in O], .2, .05), (0, -.1, 1.45), kind="felt", fn=seq(furry, hide if s < 0 else (lambda k: k.over(C(150, 130, 136), sm(.1, .5, noise(k.L, .8, 6)) * .5)), lambda k: k.over(C(226, 196, 170), sm(.12, .05, np.abs(k.NL[:, 1]) - .5) * 0)), dens=1.1)
            for x, z in ((-2.1, .5), (-2.2, 4), (2.1, .5), (2.2, 4), (-1.5, 2.6), (1.5, 2.6)): rope((x * .98, -.1, 1.45 + z), (math.copysign(2.62, x), 0, 1.45 + z * 1.05), .06)
            for x, z in ((-1.4, 4.7), (0, 5.3), (1.4, 4.7)): rope((x, -.1, 1.45 + z), (x * 1.2, -.1, 7.1), .06)
        solid(s * 15.6, -8, 4, 6, .8, 8, (0, 0, -s * .22))
    # вешала: рыба и окорока (Roblox x -14.6)
    for y in (-.6, 6.2):
        for s in (-1, 1): log((14.6 + s * 1.7, y, -.4), (14.6 - s * .35, y, 7.0), .26, WOODL, 7, seq(round_fn(), frost(1.3)))
    log((14.6, -1.6, 6.5), (14.6, 7.2, 6.5), .24, WOOD, 7); ledge(-1.4, 7.0, 0, 6.72, .5, .28, PI2, 3, (14.6, 0, 0))
    def ham(k): k.over(C(250, 214, 196), sm(.3, .6, noise(k.L, (1.2, 1.2, .8), 4)) * .7); k.over(CREAM, sm(-.35, -.55, k.L[:, 2] * 1.0 + 1.6))
    for i in range(6):
        y = .5 + i * .95; rope((14.6, y, 6.5), (14.6, y, 5.6), .06)
        if i % 3 == 2: add(C(196, 84, 78), lathe([(0, -2.2), (.36, -2.05), (.62, -1.5), (.5, -.8), (.18, -.3), (.16, 0), (0, 0)], 10), (14.6, y, 5.6), kind="candy", fn=ham); add(BONE, ball(.2, 7, 5), (14.6, y, 5.65), kind="cream")
        else: pl.fish((14.6, y, 4.5), PI2 * 0 + q.uniform(-.2, .2), 1.05, (C(150, 180, 214), C(226, 140, 110))[i % 2])
    solid(14.6, 2.8, 6.6, .8, 8, 1.2); [solid(14.6, y, 3.5, .9, .9, 7) for y in (-.9, 6.5)]
    # снегоступы и нарты у стены, бочка, пни, ели
    def shoe(k): u, v = (k.L[:, 0] * 2.6) % 1, (k.L[:, 2] * 2.6) % 1; k.over(CREAM, np.maximum(line(u - .5, .2), line(v - .5, .2)) * .9)
    for i, x in enumerate((-13.0, -14.8)):
        with fr((x, 6.6 - i * .2, 2.6), (.16, .12 - .2 * i, 0)): lath(WOODL, [(0, 0, -2.6), (-.5, 0, -1.2), (-.85, 0, .6), (-.6, 0, 1.8), (0, 0, 2.2), (.6, 0, 1.8), (.85, 0, .6), (.5, 0, -1.2), (0, 0, -2.6)], .13, 6, 2); add(C(150, 110, 84), prism([(-.45, -1.2), (-.78, .6), (-.5, 1.7), (0, 2.0), (.5, 1.7), (.78, .6), (.45, -1.2)], .05, 0), kind="felt", fn=shoe, dens=1.5); [bar((-.8, 0, z), (.8, 0, z), .2, .2, WOOD) for z in (-.5, .8)]
    log((-15.6, 7.4, -.3), (-11.8, 7.4, 4.2), .2, WOOD, 7); log((-15.8, 7.4, 4.0), (-11.9, 7.4, 4.0), .22, WOOD, 7); log((-11.9, 7.4, -.3), (-11.9, 7.4, 4.6), .24, WOODL, 7); log((-15.8, 7.4, -.3), (-15.8, 7.4, 4.6), .24, WOODL, 7)
    barrel((13.4, -3.6, -.1), 1.0, snow=True); barrel((15.9, -3.0, -.1), .9, snow=True); solid(14.6, -3.3, 1.5, 4.6, 2.6, 3)
    log((-14.0, -2.5, -.3), (-14.0, -2.5, 1.7), 1.5, BARK, 12); solid(-14, -2.5, .8, 2.7, 2.7, 1.7); log((-14.1, -2.5, 1.8), (-13.0, -1.9, 4.2), .13, WOODL, 6); add(STEEL, loft([[(-14.9, y, 1.4), (-14.8, y, 2.4), (-13.8, y, 2.35), (-13.9, y, 1.7)] for y in (-2.62, -2.38)]), kind="matte", fn=lambda k: k.over(RED, sm(-14.4, -14.3, k.P[:, 0])))
    for i in range(3): log((-16.5 + i * .9, -4.6, .35), (-16.1 + i * .9, -2.4 - i * .5, .4), .34, WOODL, 7)
    for x, y, h, i in ((-20, 9.5, 13, 1), (20.5, 10.5, 15, 2), (21.5, -1, 10, 3), (-20.5, -3, 9, 4)): pine(x, y, 0, h, i); drift((x, y - .6, -.1), 2.6, 2.0, .9, i, 11, 3, -.8, .1); solid(x, y, 4, 1.4, 1.4, 8)
    for x, y, a, b, h, i in ((15.6, -9.6, 3.6, 1.4, .7, 1), (-15.6, -9.6, 3.6, 1.4, .7, 2), (17.4, 3, 1.8, 4.4, 1.0, 3), (-14, 9.4, 3.8, 1.5, 1.1, 5)): drift((x, y, -.1), a, b, h, i, 13, 4, -.8, .1)

# ================================================================ замёрзший корабль: река
HX = Matrix.Rotation(R(-6), 4, 'X'); HL = 24.0
def sheer(x): return 11.4 + 4.4 * (x / HL) ** 2 + (1.2 * sm(9, 13, x) if x > 9 else 0) + (2.6 * sm(-12.5, -14.5, x) if x < -12 else 0)
def hw(x, k):
    """половина ширины корпуса: x вдоль, k 0 — киль, 1 — планширь; корма (-x) тупая"""
    x = max(-HL, min(HL, x)); f = (1 - abs(x / HL) ** 2.4) ** .5 if x > 0 else (1 - .52 * abs(x / HL) ** 4) ** .5; return 9.5 * f * (.2 + .8 * math.sin(PI2 * min(1, k * 1.1))) + .15
def hp(x, k, s, o=0): return V((x, s * max(.03, hw(x, k) - o), -1.4 + k * (sheer(x) + 1.4)))
def FrozenShip():
    item("FrozenShip", 2048, note="Замёрзший корабль: корпус"); q = random.Random(4); K = 9; XS = [-24, -20.5, -17, -14, -12.4, -9.5, -7.4, -5.7, -2.8, 0, 2.8, 5.7, 7.6, 10, 12.4, 15, 17.6, 20, 22, 23.4, 23.97]; W2 = HX
    I3 = np.array(HX.inverted().to_3x3(), np.float32)
    def paintf(k):
        Q = k.P @ I3.T; x, z = Q[:, 0], Q[:, 2]; sh_ = np.interp(x, np.linspace(-24, 24, 97), [sheer(v) for v in np.linspace(-24, 24, 97)]).astype(np.float32); u = (z + 1.4) / (sh_ + 1.4) * 11; i = np.floor(u); t = u - i; h = pl._hh(i * 3.1); k.shadow(h * .3); k.glow((1 - h) * .22)
        s_ = noise(np.stack([x * .16, u * 2.4, i], 1), 1.5, 5); k.shadow(sm(.1, .7, s_) * .4); k.glow(sm(-.2, -.8, s_) * .4); k.over(RED, (i == 9) * 1.0); k.over(CREAM, np.maximum(line(u - 9, .16), line(u - 10, .16))); k.over(C(60, 128, 132), (i == 10) * 1.0)
        k.shadow((i >= 9) * sm(.05, .5, fbm(k.P, .6, 7)) * .6); k.over(WOODL * .8, (i >= 9) * sm(.18, .4, fbm(k.P, .8, 9)) * .9); e = np.minimum(t, 1 - t); k.over(GAP, sm(.09, .03, e) * .9); k.glow(sm(.09, .14, t) * sm(.3, .18, t) * .4); j = (x + i * 3.3 + 60) % 7.5; k.over(GAP, line(j - 3.7, .1) * .8); [k.over(IRON * .7, sm(.13, .08, np.hypot(j - 3.7 - o, (t - .5) * 1.1)) * .8) for o in (-.4, .4)]
        inn = (Q[:, 1] * (k.N @ I3.T)[:, 1]) < 0; k.over(shade(k.col), inn * .35); d = 2.3 - k.P[:, 2] + 1.3 * fbm(k.P, .55, 5); k.over(C(176, 218, 246), sm(-1.4, .1, d) * .7); k.over(SNOWB, sm(.0, .5, d)); k.over(SNOWC, sm(.4, 1.0, d))
        dr = noise(np.stack([x * .9, z * .12, Q[:, 1] * .1], 1), 1.0, 8); k.over(C(206, 232, 250), sm(.35, .6, dr) * sm(6, 12, z) * .8); k.over(SNOWC, sm(.72, .82, k.N[:, 2]))
    for s in (-1, 1):
        bm = bmesh.new(); hole = lambda i, k: s < 0 and k >= 1 and 7 <= i <= 10; jt = {(i, k): q.uniform(-.9, .7) for i in (7, 11) for k in range(K + 1)}
        X = lambda i, k: XS[i] + (jt[i, k] * (1 if i == 7 else -1) if s < 0 and k > 1 and (i, k) in jt else 0)
        O, N_ = ({(i, k): bm.verts.new(hp(X(i, k), k / K, s, o)) for i in range(len(XS)) for k in range(K + 1)} for o in (0, .55))
        for i in range(len(XS) - 1):
            for k in range(K):
                if hole(i, k): continue
                bm.faces.new((O[i, k], O[i + 1, k], O[i + 1, k + 1], O[i, k + 1])); bm.faces.new((N_[i, k], N_[i, k + 1], N_[i + 1, k + 1], N_[i + 1, k]))
                for a, b, out in (((i, k), (i, k + 1), i == 0 or hole(i - 1, k)), ((i + 1, k), (i + 1, k + 1), i == len(XS) - 2 or hole(i + 1, k)), ((i, k), (i + 1, k), k == 0 or hole(i, k - 1)), ((i, k + 1), (i + 1, k + 1), k == K - 1 or hole(i, k + 1))):
                    if out: bm.faces.new((O[a], O[b], N_[b], N_[a]))
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        with fr(M=W2): add(WOOD, bm, kind="wood", fn=paintf)
        for i in range(0, len(XS) - 1):                                                       # столкновения по обводу
            if s < 0 and 7 <= i <= 10: continue
            if i % 2 and i not in (11,) and not (s < 0 and i == 5): continue
            j = min(len(XS) - 1, i + (1 if (s < 0 and i == 11) else 2)); j = min(j, 7) if s < 0 and i < 7 else j
            for a, b in ((.12, .5), (.5, 1.0)): wallbox(W2 @ hp(XS[i], a, s, .3), W2 @ hp(XS[j], a, s, .3), W2 @ hp(XS[i], b, s, .3), .8)
    with fr(M=W2):
        # планширь, корма с окнами, шпангоуты
        lath(WOODL, [hp(x, 1.0, 1, .2) + V((0, 0, .15)) for x in XS[:-1]] + [V((24.3, 0, sheer(24) + .2))], .36, 7, 1, seq(round_fn(False), top_snow(.5, .7))); [lath(WOODL, [hp(x, 1.0, -1, .2) + V((0, 0, .15)) for x in L_], .36, 7, 1, seq(round_fn(False), top_snow(.5, .7))) for L_ in (XS[:7] + [-6.4], [6.6] + XS[12:-1] + [24.3])]
        T_ = [hp(-24, k / K, s, .1) for s, R_ in ((-1, range(K + 1)), (1, range(K, -1, -1))) for k in R_]; add(WOOD, loft([[p + V((d, 0, 0)) for p in T_] for d in (0, .5)]), kind="wood", fn=seq(boards(1.2, 1, 2, .04), top_snow(.6), low_snow(2.4)))
        zc = 12.0
        for y in (-3.9, 0, 3.9): win((-24.2, y, zc), 2.5, 2.8, -PI2, GOLD * .95, t=.5, sill=False)
        bx(WOODL, (.7, 13.2, .6), (-24.3, 0, 9.7), fn=boards(9, 1, 2, joint=0)); bx(WOODL, (.7, 12.4, .6), (-24.3, 0, 14.4), fn=boards(9, 1, 2, joint=0)); ledge(-6.2, 6.2, 0, 14.7, .9, .45, PI2, 4, (-24.4, 0, 0)); [lath(GOLD, [(-24.5, s * 5.9, 9.4), (-24.8, s * 6.3, 11.8), (-24.5, s * 6.0, 14.6)], .32, 7, 3, lambda k: None, "candy") for s in (-1, 1)]
        for x in (-17, -7.6, 7.8, 13, 18):
            for s in (-1, 1): lath(WOODD, [hp(x, k, s, .85) for k in (.1, .35, .65, 1.12)], .42, 6, 1)
        for x in (-3.6, 0, 3.4): lath(WOODD, [hp(x, k, 1, .85) for k in (.1, .35, .65, 1.08)], .42, 6, 1)
        for i in range(5): x = -6.2 + q.uniform(-.2, .3); z = 2.6 + i * 2.0; board(hp(x - 2.0, (z + 1.4) / 13, -1, -.15), hp(x + q.uniform(1.0, 2.4), (z + 1.4) / 13, -1, -.35) + V((0, 0, q.uniform(-.5, .4))), .9, .22, WOOD, 0, .9, i)
        for i in range(4): x = 6.6; z = 3.2 + i * 2.3; board(hp(x + 1.8, (z + 1.4) / 13, -1, -.15), hp(x - q.uniform(.8, 2.0), (z + 1.4) / 13, -1, -.4) + V((0, 0, q.uniform(-.6, .3))), .9, .22, WOOD, 0, .9, i + 9)
        # палубы на носу и корме, бимс с фонарём
        def dk(x0, x1, dz, n):
            xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]; w = lambda x: hw(x, .9) - .5; add(C(196, 150, 104), loft([[(x, -w(x), sheer(x) - dz - .4), (x, w(x), sheer(x) - dz - .4), (x, w(x), sheer(x) - dz), (x, -w(x), sheer(x) - dz)] for x in xs]), kind="wood", fn=seq(boards(1.1, 0, 1, .03), lambda k: (k.over(SNOWB, sm(.0, .2, fbm(k.P, .22, 5) + .1) * (k.NL[:, 2] > .5)), k.over(SNOWC, sm(.15, .35, fbm(k.P, .22, 5) + .1) * (k.NL[:, 2] > .5))), lambda k: k.shadow((k.NL[:, 2] < -.5) * .4)), dens=.8)
        dk(-23.9, -14, 4.6, 4); dk(-14.6, -6.6, 1.7, 4); dk(6.8, 22.5, 1.7, 6)
        for x in (-6.7, 6.9): bx(WOODD, (.7, 2 * hw(x, .85) - 1, .8), (x, 0, sheer(x) - 2.1), fn=boards(9, 1, 2, joint=0))
        bar((-6.7, 0, sheer(0) - .9), (6.9, 0, sheer(0) - .9), .7, .8, WOODD)
        # каюта на корме: стена с дверью, окна, крыша-полуют
        hz = sheer(-13) - 1.7; W_ = 2 * hw(-14, .95) - 1.4; bx(WOODL, (.5, W_, 5.4), (-14.4, 0, hz + 2.7), fn=boards(1.1, 2, 1, .05), dens=.9); [win((-14.4, s * 4.3, hz + 3.0), 2.1, 2.0, PI2, CREAM, t=.7) for s in (-1, 1)]
        bx(TILE, (.4, 2.8, 4.4), (-14.1, 0, hz + 2.2), fn=lambda k: (boards(.7, 2, 1, .04, 0)(k), k.over(GOLD, sm(.22, .16, np.hypot(k.L[:, 1] - .9, k.L[:, 2]))), k.over(IRON, np.maximum(line(k.L[:, 2] - 1.4, .24), line(k.L[:, 2] + 1.4, .24)) * (k.L[:, 1] < .2)))); [bx(CREAM, (.6, .4, 4.8), (-14.2, s * 1.6, hz + 2.4), fn=boards(9, 2, 1, joint=0)) for s in (-1, 1)]; bx(CREAM, (.6, 3.8, .45), (-14.2, 0, hz + 4.7), fn=boards(9, 1, 2, joint=0))
        xs = [-24.6, -21, -17.5, -13.2]; w = lambda x: hw(max(-24, x), 1) + .3; zz = lambda x: hz + 5.5 + .5 * ((x + 14) / 10) ** 2; add(C(196, 150, 104), loft([[(x, -w(x), zz(x)), (x, w(x), zz(x)), (x, w(x), zz(x) + .45), (x, -w(x), zz(x) + .45)] for x in xs]), kind="wood", fn=seq(boards(1.1, 0, 1), top_snow(.7, .4)))
        for s in (-1, 1):
            [log((x, s * (w(x) - .5), zz(x) + .4), (x, s * (w(x) - .5), zz(x) + 2.6), .2, WOODL, 7) for x in (-24, -20.5, -17, -13.8)]; lath(RED, [(x, s * (w(x) - .5), zz(x) + 2.7) for x in (-24.2, -20.5, -17, -13.6)], .22, 7, 1, top_snow(.6, .8), "candy")
        lath(RED, [(-24.1, y, zz(-24) + 2.7) for y in (-w(-24) + .5, 0, w(-24) - .5)], .22, 7, 1, top_snow(.6, .8), "candy"); bm_ = zz(-19) + .45; quilt(-23.6, -14.4, -7.4, 7.4, bm_ - .05, .7, 4, None, 2.0)
        lantern((-24.9, 0, zz(-24) + 4.6), 1.1); rod((-24.2, 0, zz(-24)), (-24.9, 0, zz(-24) + 3.7), .16, IRON)
        # штурвал перед каютой, люк, бочки на баке
        with fr((-11.6, 0, hz + 2.6), (0, 0, PI2)): add(WOODL, torus(1.15, .16, 18, 6), kind="wood"); [bar((1.65 * math.cos(a), 0, 1.65 * math.sin(a)), (-1.65 * math.cos(a), 0, -1.65 * math.sin(a)), .16, .16, WOODD) for a in (0, PI / 4, PI2, 3 * PI / 4)]; add(GOLD, ball(.28, 8, 6), kind="candy")
        bx(WOOD, (.7, .7, 2.4), (-12.2, 0, hz + 1.2)); barrel((15.5, 3.4, sheer(15.5) - 1.75), .9, snow=True); barrel((17.4, 2.2, sheer(17) - 1.75), .85, snow=True)
        cr = V((12, -3.8, sheer(12) - 1.7)); crate(cr, 2.2, .3, WOOD, True); add(IRON, lathe([(0, 0), (.9, 0), (1.0, .5), (.85, .9), (0, .9)], 12), (15.8, -3.6, sheer(15.8) - 1.7), kind="matte", fn=iron_fn)
        # носовая фигура: золотой завиток, якорь
        lath(GOLD, [(23.6, 0, 9.5), (25.0, 0, 11.6), (26.4, 0, 13.6), (27.4, 0, 15.6), (26.9, 0, 17.0), (25.7, 0, 16.6), (25.9, 0, 15.6)], lambda t: .62 - .34 * t, 9, 3, lambda k: k.shadow(line((k.W[:, 0] * 1.1) % 1 - .5, .16) * .5), "candy")
        for s in (-1, 1): a = hp(16.5, .78, s, -.25); add(IRON, ball(.4, 8, 5), a, kind="matte"); [lath(IRON, [a + V((x, s * .25, z)) for x, z in P_], .16, 6, 2, iron_fn, "matte") for P_ in ([(0, 0), (0, -3.4)], [(-1.3, -2.2), (-.9, -3.1), (0, -3.5), (.9, -3.1), (1.3, -2.2)], [(-.8, -.7), (.8, -.7)])]
    icd = [(-22, 1), (-18, 1), (-15.4, 1), (-10, 1), (9, 1), (13, 1), (17, 1), (20.5, 1), (-20, -1), (-16, -1), (-11, -1), (-8.2, -1), (8.6, -1), (11.5, -1), (15, -1), (19, -1)]
    for i, (x, s) in enumerate(icd):
        p = HX @ hp(x, .97, s, -.15); L = q.uniform(1.6, 4.2); add(ICE1, lathe([(0, -L), (.14, -L * .6), (.34, -L * .2), (.45, .1), (0, .4)], 7), p, (0, 0, i), kind="candy0", fn=lambda k: (k.over(WHITE, sm(-2.4, .2, k.L[:, 2]) * .7), k.over(ICED, line(k.W[:, 1] - .5, .2) * .4)), dens=.7)
    # трюм: ровный лёд внутри, настил, груз; сходни
    def fl(k): boards(1.45, 0, 1, .03)(k); n = fbm(k.P, .3, 6) + sm(4.5, 7.5, np.abs(k.P[:, 1])) * .6; k.over(C(176, 218, 246), sm(-.0, .15, n) * (k.N[:, 2] > .5) * .9); k.over(SNOWC, sm(.25, .5, n) * (k.N[:, 2] > .5))
    add(WOOD, loft([[(x, -hw(x, .32) + .3 if abs(x) < 6 else -hw(x, .16) + .3, z) for x in XS_] + [(x, hw(x, .22) - .1, z) for x in XS_[::-1]] for XS_ in ([-20, -12, -6.1, -5.6, 5.4, 5.9, 12, 19],) for z in (.6, 1.68)]), kind="wood", fn=fl, dens=.9); solid(0, 0, 1.0, 38, 14.5, 1.36); solid(0, -7.0, 1.0, 11.5, 2.6, 1.36)
    def rp(k): boards(1.2, 1, 0, .05, 0)(k); top_snow(1.05, .8)(k)
    bx(WOODL, (6.4, 7.0, .4), (0, -11.0, .72), (.262, 0, 0), .06, rp); [bar((x, -14.3, .05), (x, -7.6, 1.86), .4, .3, WOODD) for x in (-2.6, 2.6)]; solid(0, -11.0, .72, 6.4, 7.0, .4, (.262, 0, 0))
    chest = V((-8.6, 1.9, 1.7)); bx(C(150, 84, 62), (3.6, 2.4, 1.7), chest + V((0, 0, .85)), (0, 0, .1), fn=seq(boards(.8, 0, 2, .04, 0), lambda k: k.over(GOLD, np.maximum(line(np.abs(k.L[:, 0]) - 1.2, .3), sm(1.65, 1.7, np.abs(k.L[:, 0])))))); add(C(150, 84, 62), loft([[(x, 1.2 * math.cos(PI * i / 6), .9 * math.sin(PI * i / 6)) for i in range(7)] for x in (-1.8, 1.8)]), chest + V((-.1, 1.3, 2.3)), (-.95, 0, .1), kind="wood", fn=lambda k: (boards(.7, 0, 1, .04, 0)(k), k.over(GOLD, line(np.abs(k.L[:, 0]) - 1.2, .3)))); solid(*(chest + V((0, 0, .9))), 3.8, 2.6, 1.9); heap(chest + V((0, 0, 1.45)), 1.5, .95, .55, GOLD, 3)
    crate((-11.8, 3.6, 1.7), 2.4, -.2); crate((-11.7, 3.4, 4.1), 1.8, .3); crate((-12.2, .4, 1.7), 2.0, .1); solid(-12, 2.6, 3.2, 3.0, 4.6, 3.6)
    for x, y in ((9.2, 3.2), (11.7, 1.4), (9.6, .4)): barrel((x, y, 1.65), 1.05)
    solid(10.2, 1.8, 3.2, 4.8, 5.0, 3.2); barrel((12.9, -2.2, 2.75), 1.0, WOOD, .4)
    add(C(228, 204, 160), loft([[(x, 5.6 + 1.0 * math.cos(PI * (1 + i / 8)) * 1.0, 6.4 - 1.6 * (1 - (x / 3.4) ** 2) + .7 * math.sin(PI * (1 + i / 8)) + .5) for i in range(9)] for x in (-3.4, -2.2, -.8, .8, 2.2, 3.4)]), kind="felt", fn=cloth(RED, 1.0, 0)); [rope((s * 3.4, 5.6, 6.8), (s * 4.4, 6.8, 8.4), .1) for s in (-1, 1)]
    lantern((0, -1.0, 8.2), 1.2, .8); drift((-14.5, -2, 1.5), 3.4, 3.0, 1.8, 3, 12, 4, -.4, .1); drift((14.8, .5, 1.5), 3.2, 3.2, 1.6, 4, 12, 4, -.4, .1); drift((4.9, -6.6, 1.0), 2.0, 1.5, 1.2, 6, 11, 4, -.8, .1)
    for x0, x1, dz in ((-23.8, -6.6, 1.9), (6.8, 21, 1.9)): xm = (x0 + x1) / 2; sol(HX, xm, 0, sheer(xm) - dz, x1 - x0, 15 if x0 < 0 else 12, .6)
    sol(HX, -19, 0, 17.6, 11, 15, .6); sol(HX, -14.4, 0, 14, .6, 14, 6)

def ShipRig():
    item("ShipRig", 2048, note="Замёрзший корабль: мачты, паруса, лёд"); q = random.Random(9)
    sail = C(244, 228, 198)
    with fr(M=HX):
        for x, h, nm in ((-10, 33, 0), (11.5, 27, 1)):
            log((x, 0, 1), (x, 0, h), .72, WOODL, 10, seq(round_fn(), lambda k: k.over(RED, line((k.P[:, 2] / 5.2) % 1 - .5, .12))), .7); add(WOODL, ball(.55, 8, 6), (x, 0, h + .2), kind="wood")
            for j, (z, w) in enumerate(((h * .6, 8.8), (h * .85, 6.2))):
                tl = (.06, -.09)[(j + nm) % 2]; Y = lambda u: V((x + u * w, -.95, z + u * w * tl)); log(Y(-1.06), Y(1.06), .33, WOOD, 8, seq(round_fn(), top_snow(.55, .9)), .7); add(ROPE, torus(.78, .13, 10, 5), (x, -.1, z), (PI2, 0, 0), kind="matte", dens=.5)
                nx, H_ = 12, (7.4, 6.0)[j]; low = [q.uniform(.55, 1.0) if q.random() > .25 else q.uniform(.22, .45) for _ in range(nx + 1)]; bm = bmesh.new(); g = []
                for i in range(nx + 1):
                    u = i / nx * 1.88 - .94; c_ = []
                    for m_ in range(5): t = m_ / 4 * low[i]; c_.append(bm.verts.new(Y(u) + V((-u * t * .8 + (q.uniform(-.15, .15) if m_ == 4 else 0), -.25 - 1.7 * math.sin(PI * min(1, t * .9)) * (1 - u * u * .6), -.2 - t * H_))))
                    g.append(c_)
                [bm.faces.new((a[m_], b[m_], b[m_ + 1], a[m_ + 1])) for a, b in zip(g, g[1:]) for m_ in range(4)]
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                def sf(k, x=x, w=w, z=z, H_=H_):
                    u = (k.L[:, 0] - x) / w; f = (u * 3.2 + 40) % 1; k.shadow(line(np.minimum(f, 1 - f), .03) * .6); k.over(C(206, 84, 78), (np.floor(u * 3.2 + 40) % 3 == 1) * .92); n = fbm(k.P, .5, 4); k.shadow(sm(.05, .6, n) * .4); k.over(CREAM, sm(.3, .6, fbm(k.P, .8, 9)) * .4); t = (z - k.L[:, 2]) / H_; k.over(C(160, 130, 120), sm(.45, 1.1, t + .3 * n) * .5)
                    pu, pv = k.L[:, 0] - x + w * .42, k.L[:, 2] - z + H_ * .32; m = np.maximum(np.abs(pu), np.abs(pv)); k.over(C(224, 178, 104), sm(.95, .9, m)); k.over(WOODD, line(m - .8, .08) * (((pu + pv) * 3 % 1) < .6)); k.over(SNOWC, sm(.12, .0, t + .12 * noise(k.P, 1.2, 5)))
                add(sail, bm, kind="felt", fn=sf, dens=1.1)
            if nm == 0:
                add(WOODL, lathe([(0, 0), (1.35, 0), (1.75, 1.7), (1.95, 1.75), (1.95, 2.0), (1.6, 2.0), (1.25, .3), (0, .3)], 14), (x, 0, h * .93), kind="wood", fn=lambda k: (lambda i, t: (k.shadow(pl._hh(i) * .4), k.over(GAP, sm(.1, .03, np.minimum(t, 1 - t)) * .8)))(np.floor(k.W[:, 1] * 14), (k.W[:, 1] * 14) % 1)); puff((x, 0, h * .93 + .5), 1.3, .5)
        # флаг, бушприт, снасти, ванты
        fx = [(-10 - .3 - i * .75, .35 * math.sin(i * 1.1), 0) for i in range(8)]; bm = bmesh.new(); r_ = [[bm.verts.new((a, b, 36.2 - j * 2.5 - i * .05)) for j in (0, 1)] for i, (a, b, _) in enumerate(fx)]; [bm.faces.new((a[0], b[0], b[1], a[1])) for a, b in zip(r_, r_[1:])]
        rod((-10, 0, 33), (-10, 0, 36.6), .14, WOODD); add(RED, bm, kind="felt", fn=lambda k: (k.over(CREAM, line(k.P[:, 2] - 34.0 - (k.P[:, 1]) * .1, .5) * 0), k.over(CREAM, sm(.75, .65, np.hypot(k.L[:, 0] + 12.6, k.L[:, 2] - 34.9))), k.over(BLUE, sm(.42, .34, np.hypot(k.L[:, 0] + 12.6, k.L[:, 2] - 34.9)))))
        log((20.5, 0, 15.6), (33, 0, 22.6), .55, WOODL, 9, seq(round_fn(), top_snow(.5, .8)), .7)
        for a, b, d in (((11.5, 0, 26), (32, 0, 22), 1), ((-10, 0, 32.5), (11.5, 0, 26), 1.6), ((-10, 0, 32.5), (-23.6, 0, 21), .8), ((11.5, 0, 17), (29, 0, 20.4), .8)): rope(a, b, .11, d)
        for x, h in ((-10, 24), (11.5, 20)):
            for s in (-1, 1):
                B_ = [hp(x + e, 1.0, s, .3) for e in (-2.4, 0, 2.4)]; T = V((x, s * .5, h)); [rope(b, T, .1) for b in B_]
                for j in range(1, 6): t = j / 7; a, b = B_[0].lerp(T, t), B_[2].lerp(T, t); rope(a, b, .07)
    # лёд вокруг корпуса: поле, торосы, сугробы
    def fld(k):
        n = fbm(k.P, .16, 4); k.over(ICED, sm(.0, .5, n) * .45); k.over(C(206, 238, 254), sm(-.1, -.5, n) * .6); e, h, h2 = vor(k.P * [1, 1, 0] + np.stack([noise(k.P, .3, s) for s in (5, 6, 7)], 1) * [1, 1, 0], 6.5, 5); k.over(WHITE, sm(.2, .05, e) * .8 * (h2 > .35)); k.over(DEEP, sm(.06, .0, e) * .5 * (h2 > .35)); d = np.hypot(k.P[:, 0] / 29, k.P[:, 1] / 16) + .16 * fbm(k.P, .22, 7); k.over(SNOWB, sm(.80, .87, d)); k.over(SNOWC, sm(.86, .96, d)); k.over(SNOWC, sm(.25, .45, fbm(k.P, .2, 12)))
    add(ICE1, lathe([(1.02, -.5), (1, .06), (.94, .16), (.45, .18), (0, .18)], 32, lambda a, i: 1 + .05 * math.sin(a * 2 * PI * 5 + 1) + .03 * math.sin(a * 2 * PI * 9)), scale=(29, 15.6, 1), kind="candy0", fn=fld, dens=.8)
    for i in range(17):
        a = 2 * PI * i / 17 + .1; x, y = 25.6 * math.cos(a), 11.3 * math.sin(a) + .4
        if y < -4 and abs(x) < 9.5: continue
        l = q.uniform(2.4, 4.0); slabice(q.uniform(2.6, 4.0), q.uniform(1.0, 1.7), l, (x, y, .9), (q.uniform(-.55, .55), q.uniform(-.45, .45), a + PI2 + q.uniform(-.5, .5)), 40 + i, .42); solid(x, y, 1.4, 3.6, 3.6, 3)
        if i % 2: ice((1.4, 1.3, 1.2), (x * 1.06 + q.uniform(-2, 2), y * 1.18, .3), (.2, .1, i), 60 + i, 14, .3, 1.8)
    for x, y, a, b, h, i in ((-15, 11.6, 7, 2.6, 1.8, 1), (4, 12.0, 9, 2.4, 1.6, 2), (18, 10.6, 5, 2.4, 1.5, 3), (-13.5, -9.6, 4.0, 1.9, 1.4, 4), (13, -10.2, 4.4, 2.0, 1.5, 5), (-26.5, -3, 2.4, 5, 1.6, 6)): drift((x, y, 0), a, b, h, i, 15, 5, -.8, .15)

# ================================================================ шахта: каньон
ORE = C(120, 98, 150)
def rkd(S_=1.0, snow_=.9):
    """камень без снега у земли: руда в вагонетке, катящийся валун"""
    def f(k): P = k.P; k.P = P + np.array([0, 0, 100], np.float32); rk(1.0, S_, snow_)(k); k.P = P
    return f
def MineGate():
    item("MineGate", 2048, note="Шахта: крепь, рельсы, копёр"); q = random.Random(3)
    # свод штольни: толстая каменная труба, закрывает щели между глыбами и крепью
    A_ = [(-5.3, 0), (-5.5, 3), (-5.4, 6), (-5.2, 9.0), (-4.2, 10.4), (-1.5, 10.9), (1.5, 10.9), (4.2, 10.4), (5.2, 9.0), (5.4, 6), (5.5, 3), (5.3, 0)]; Y_ = [-5.4, -3, 0, 3.5, 7, 10.5, 13.6]; bm = bmesh.new()
    inn = [[bm.verts.new(V((x, y, z)) + (nz.noise_vector(V((x, y * .6, z)) * .55) * (.7 if 0 < j < 6 else .25) if 0 < z else V())) for x, z in A_] for j, y in enumerate(Y_)]; out = [[bm.verts.new((x * 1.62 + q.uniform(-.5, .5), y + q.uniform(-.7, .4) * (y < 0), (z * 1.30 + .4) + q.uniform(-.5, .5) if z else -.8)) for x, z in A_] for y in (-5.2, 6)]
    for a, b in zip(inn, inn[1:]): [bm.faces.new((a[i], b[i], b[i + 1], a[i + 1])) for i in range(11)]
    [bm.faces.new((inn[0][i], inn[0][i + 1], out[0][i + 1], out[0][i])) for i in range(11)]; [bm.faces.new((out[0][i], out[0][i + 1], out[1][i + 1], out[1][i])) for i in range(11)]; bm.faces.new(inn[-1])
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); c0 = V((0, 4, 5)); F_ = [f for f in bm.faces if abs(f.calc_center_median().x) < 5 and 1 < f.calc_center_median().y < 12]
    if sum(f.normal.dot(c0 - f.calc_center_median()) for f in F_) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    def rkf(k):
        rk(.6, 3.0, 2, moss=0)(k); i = (np.abs(k.P[:, 0]) < 6.2) & (k.P[:, 1] > -4.8) & (k.P[:, 2] < 11.6); k.over(C(96, 84, 136), i * .35); g = np.exp(-np.hypot(k.P[:, 0] / 6, np.hypot(k.P[:, 1] - 12.5, (k.P[:, 2] - 3.6)) / 6)); k.over(C(90, 210, 250), i * np.clip(g * 1.5, 0, 1) * .6); g = np.exp(-np.hypot(k.P[:, 0] + 3, np.hypot(k.P[:, 1] + 4, k.P[:, 2] - 6)) / 4); k.over(C(255, 196, 120), i * g * .5)
        d, h = dots(k, 1.7, .05, 9, 0, .5); k.over(C(130, 226, 255), sm(.04, -.04, d) * i)
    add(ROCK, bm, kind="rock0", fn=rkf, dens=.9)
    for s in (-1, 1): solid(s * 7.3, 4.2, 5, 4, 19, 11)
    solid(0, 4.2, 12.0, 17, 19, 2.4); solid(0, 14.6, 5, 15, 2, 12)
    add(C(150, 134, 148), loft([[(-5.6, y, -.5), (5.6, y, -.5), (5.6, y, .05), (1.8, y, .12), (-1.8, y, .12), (-5.6, y, .05)] for y in (-6.5, 0, 7, 13.8)]), kind="matte", fn=lambda k: (k.shadow(sm(0, .6, fbm(k.P, .7, 4)) * .5), k.shadow(sm(.05, -.04, dots(k, .8, .22, 4, 0, .7)[0]) * .4), k.over(SNOWC, sm(-3.6, -5.6, k.P[:, 1] + 1.4 * fbm(k.P, .6, 6)))))
    # крепь
    for j, y in enumerate((-6.4, -1, 4.6, 9.4)):
        for s in (-1, 1): log((s * 4.75, y, -.4), (s * 4.4, y, 9.3), .6, WOOD, 9, seq(round_fn(), frost(1.6) if y < -5 else (lambda k: None)), .9); bar((s * 4.4, y, 6.6), (s * 2.3, y, 9.1), .5, .5, WOODD)
        log((-6.1, y, 9.5), (6.1, y, 9.5), .66, WOOD, 9)
    for i in range(6): bx(WOODL * (.92 + .04 * (i % 3)), (1.6, 17.2, .3), (-4.4 + i * 1.76, 1.6, 10.2), r=.05, fn=boards(9, 1, 0, joint=0), dens=.7)
    ledge(-6.0, 6.0, -6.4, 10.05, 1.3, .7, seed=5); icicles(-5.6, 5.6, -6.9, 9.05, 8, 5, 0, .5, 1.6)
    # вывеска: скрещённые кирки на щите
    with fr((0, -7.5, 11.9), (R(-6), 0, 0)):
        bx(C(132, 80, 62), (8.4, .45, 3.0), (0, 0, 0), fn=boards(1.0, 0, 2, .02, 0)); [bx(WOODL, (.6, .7, 3.6), (s * 4.2, 0, 0), fn=boards(9, 2, 0, joint=0)) for s in (-1, 1)]; ledge(-4.5, 4.5, 0, 1.5, .9, .5, seed=7)
        for s in (-1, 1): log((s * 1.35, -.42, -1.15), (-s * 1.0, -.42, .85), .15, WOODL, 7); lath(STEEL, [(-s * 2.0, -.5, .35), (-s * 1.5, -.5, .95), (-s * .75, -.5, 1.1), (-s * .1, -.5, .75)], lambda t: .22 * (1.15 - abs(2 * t - 1) * .8), 7, 3, lambda k: None, "candy")
        for s in (-1, 1): add(GOLD, prism([(0, .5), (.42, 0), (0, -.5), (-.42, 0)], .2, .05), (s * 3.1, -.3, 0), kind="candy")
    # рельсы, шпалы, вагонетка с рудой
    for s in (-1, 1): bx(IRON, (.3, 30, .34), (s * 1.6, -3, .66), r=.05, fn=rusty(RUST, .5), kind="matte", dens=.8)
    for i in range(12): bx(WOODD * 1.25, (5, .9, .4), (.1 * ((i * 7) % 3 - 1), -17 + i * 2.5, .32), (0, 0, .04 * ((i * 5) % 3 - 1)), .07, seq(boards(9, 0, 1, joint=0), top_snow(.95, .9) if i < 4 else (lambda k: None)), dens=.8)
    y = -11.5
    def tub(k): k.shadow(line((k.L[:, 1] / 1.45 + 20.5) % 1 - .5, .06) * .5 * (np.abs(k.N[:, 0]) > .5)); k.over(CREAM, line(k.P[:, 2] - 3.1, .5) * .9); rusty(RUST, .42, .9)(k); k.over(lite(STEEL), sm(.09, .04, np.hypot(((k.P[:, 0] + k.P[:, 1]) * 1.6) % 1 - .5, (k.P[:, 2] - 4.05)) * .8) * .8)
    add(C(196, 82, 66), loft([[(sx * a, y + sy * b, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in ((1.3, 1.9, 1.75), (2.1, 2.9, 4.3), (1.95, 2.75, 4.3), (1.2, 1.8, 2.4))], .05), kind="matte", fn=tub)
    for a, b, px, py in ((4.6, .35, 0, 2.95), (4.6, .35, 0, -2.95), (.35, 6.2, 2.15, 0), (.35, 6.2, -2.15, 0)): bx(IRON, (a, b, .36), (px, y + py, 4.32), r=.08, fn=iron_fn, kind="matte")
    bx(IRON, (2.6, 4.6, .4), (0, y, 1.6), r=.08, fn=iron_fn, kind="matte")
    for sx in (-1, 1):
        for sy in (-1, 1): add(IRON, lathe([(0, 0), (.72, 0), (.8, .1), (.8, .22), (.66, .3), (.3, .22), (.22, .42), (0, .44)], 13), (sx * 1.42, y + sy * 1.5, 1.5), (0, sx * PI2, 0), kind="matte", fn=iron_fn)
    for i in range(10):
        p = V((q.uniform(-1.2, 1.2), y + q.uniform(-1.9, 1.9), 4.2 + q.uniform(-.1, .5)))
        if i % 3 == 0: shard(p, (q.uniform(-.5, .5), q.uniform(-.5, .5), 1), .4, 1.5, i, C(110, 214, 248))
        else: add((ORE, ROCK, ROCK2)[i % 3], chunk(q.uniform(.7, 1.05), i, 12, .1, .6), p, kind="rock0", fn=rkd(1.0, .9))
    solid(0, y, 2.6, 4.8, 6.3, 4.0)
    # копёр: четыре ноги, раскосы, колесо, трос
    X, Yc = 17.5, -5.0; leg = lambda sx, sy, z: V((X + sx * (3.6 - 2.3 * z / 21), Yc + sy * (3.6 - 2.3 * z / 21), z))
    for sx in (-1, 1):
        for sy in (-1, 1): log(leg(sx, sy, -.5), leg(sx, sy, 21), .5, WOOD, 8, seq(round_fn(), frost(1.8)), .7)
    S4 = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for j, z in enumerate((6, 12.5, 19)):
        for a, b in zip(S4, S4[1:] + S4[:1]): bar(leg(*a, z), leg(*b, z), .5, .42, WOODL)
        z0 = (0.6, 6, 12.5)[j]
        for i, (a, b) in enumerate(zip(S4, S4[1:] + S4[:1])): bar(leg(*a, z0 + .3), leg(*b, z - .3), .36, .3, WOODD) if (i + j) % 2 else bar(leg(*b, z0 + .3), leg(*a, z - .3), .36, .3, WOODD)
    bx(WOODL, (4.4, 4.4, .35), (X, Yc, 19.5), fn=seq(boards(.9, 0, 1), top_snow(.8, .7))); W_ = V((X, Yc, 22.8)); rot = (0, 0, PI2)
    add(IRON, torus(2.6, .3, 24, 7), W_, rot, kind="matte", fn=rusty(RUST, .55)); [bar(W_ + V((0, 2.5 * math.cos(a), 2.5 * math.sin(a))), W_ - V((0, 2.5 * math.cos(a), 2.5 * math.sin(a))), .24, .24, C(196, 82, 66), lambda k: None, kind="matte") for a in (.3, .3 + PI / 3, .3 + 2 * PI / 3)]; rod(W_ - V((1.6, 0, 0)), W_ + V((1.6, 0, 0)), .3, STEEL, 9)
    for s in (-1, 1): bar((X + s * 1.35, Yc - 1.6, 19.6), (X + s * 1.35, Yc, 22.9), .4, .35, WOOD); bar((X + s * 1.35, Yc + 1.6, 19.6), (X + s * 1.35, Yc, 22.9), .4, .35, WOOD)
    rope(W_ + V((0, -2.75, 0)), (8.5, -9.0, .8), .11, .8); rope(W_ + V((0, 2.7, 0)), (X, Yc + 1.4, .4), .11); solid(X, Yc, 10, 6, 6, 21)
    add(WOODL, lathe([(0, 0), (.85, 0), (.95, .1), (.95, .3), (.55, .4), (.55, 1.4), (.95, 1.5), (.95, 1.7), (.85, 1.8), (0, 1.8)], 12), (8.2, -9.2, 1.0), (0, PI2, 0), kind="wood", fn=lambda k: k.over(ROPE, line(k.L[:, 2] - .9, .9))) ; solid(9.0, -9.2, .9, 2, 2, 1.8)
    # жила в глубине
    for i in range(15):
        a = i * 2.4; k_ = math.sqrt(i / 15); x, z = 2.5 * k_ * math.cos(a), 3.7 + 2.5 * k_ * math.sin(a); L = 4.6 * (1 - .5 * k_) * q.uniform(.85, 1.15); shard((x * .55, 13.3, 3.7 + (z - 3.7) * .55), (x * .42, -1, (z - 3.7) * .42 + .12), .72 * (1 - .4 * k_), L, i + 3, (C(40, 176, 250), C(90, 214, 255), C(84, 120, 246))[i % 3], "Blue" if i % 4 == 2 else None)
    for i, (x, y_, z, s) in enumerate(((-5.2, 8.2, .3, 1), (5.3, 11.0, .2, 1), (-5.3, 1.6, 6.0, 1), (5.3, 2.4, 5.4, 1), (5.4, 7.2, 7.8, .8), (-5.2, 11.4, 7.0, .9))):
        sx = -math.copysign(1, x); x *= 1.05; shard((x, y_, z), (sx * .8, -.3, .6), .45 * s, 2.4 * s, 20 + i, C(120, 190, 250)); shard((x, y_ + .7, z + .2), (sx * .7, .4, .8), .3 * s, 1.6 * s, 30 + i, tag="Blue" if i % 2 else None)
    # инструмент, ящики, фонари, отвал
    lantern((-4.6, -7.5, 6.9), 1.0, .8); bar((-4.6, -6.6, 9.2), (-4.6, -7.9, 9.2), .3, .3); lantern((3.0, 3.6, 7.6), .9, .6)
    crate((8.4, -13.6, -.1), 2.5, .3, RED, True); crate((10.8, -12.8, -.1), 2.1, -.2, WOOD, True); solid(9.6, -13.2, 1.2, 5, 3, 2.6); barrel((-9.4, -11.6, -.1), 1.0, snow=True); solid(-9.4, -11.6, 1.5, 2.3, 2.3, 3)
    log((7.6, -11.6, .2), (7.9, -7.4, 4.8), .13, WOODL, 6) if False else None
    log((-7.0, -6.7, .1), (-7.6, -5.7, 5.0), .13, WOODL, 6); add(STEEL, loft([[(-7.0 + w, -6.75 - d, z) for w, d in ((-a, 0), (a, 0), (a * .9, .08), (-a * .9, .08))] for z, a in ((.0, .3), (.4, .55), (1.4, .6))]), kind="matte")
    for i in range(12): a = q.uniform(0, 6.3); add((ORE, ROCK, ROCK3)[i % 3], chunk(q.uniform(.6, 1.3), 50 + i, 12, .1, .5), (-13.5 + 2.8 * math.cos(a) * q.random(), -11.5 + 2.2 * math.sin(a) * q.random(), q.uniform(.1, 1.0)), (0, 0, i), kind="rock0", fn=rkd(1.1, .7))
    drift((-13.5, -11.5, -.1), 4.2, 3.4, .9, 3, 14, 4); solid(-13.5, -11.5, .8, 5, 4, 1.8); heap((8.2, -11.0, 0), 0.01, .01, .01, ORE) if False else None

def MineRock():
    item("MineRock", 2048, note="Шахта: скалы", smooth=22); q = random.Random(5)
    B_ = [((7.6, 10.5, 9.4), (-13.6, 5.5, 3.2), .1, 1, ROCK), ((7.4, 9.6, 8.0), (13.6, 8.8, 2.8), -.2, 2, ROCK2), ((11.0, 10.4, 5.6), (-1.5, 7.0, 15.6), .3, 3, ROCK), ((11.5, 7.6, 11.5), (2.0, 22.6, 5.0), .1, 4, ROCK2), ((8.4, 7.6, 7.4), (-14.5, 17.0, 3.0), .5, 5, ROCK3), ((6.4, 5.8, 4.4), (4.6, 6.6, 18.6), .8, 6, ROCK3),
          ((4.6, 4.8, 5.0), (-20.6, .6, 1.4), .4, 7, ROCK3), ((4.6, 4.2, 3.6), (21.4, 14.5, .8), .2, 8, ROCK), ((3.4, 3.2, 5.2), (-10.6, -2.4, 2.4), .7, 9, ROCK2), ((3.0, 2.8, 3.8), (10.6, 1.0, 1.6), .3, 10, ROCK3), ((4.0, 3.4, 2.4), (-6.5, 1.2, 14.2), .2, 11, ROCK3), ((3.6, 3.2, 2.2), (7.6, 2.4, 13.2), .9, 12, ROCK2)]
    for i, (s, p, a, sd, col) in enumerate(B_):
        bm = chunk(s, 60 + sd * 3, 20 if s[0] > 6 else 15, .045, .6 if p[2] > 8 else .35); bm.transform(Tm(p, (q.uniform(-.08, .08), q.uniform(-.08, .08), a))); c = bm.copy(); add(col, bm, kind="rock0", fn=cliff(max(3.5, min(s) * .75)), dens=.9); cap(c, min(1.7, min(s) * .24), .62, floor=2.5, long_=5); c.free(); solid(*p, s[0] * 1.55, s[1] * 1.55, s[2] * 1.6, (0, 0, a))
    for i, (x, y) in enumerate(((-20.5, -5.0), (22.5, 6.5), (-22.8, 11.5), (15.5, 20.5))): stone((q.uniform(1.6, 2.4), 1.7, q.uniform(1.4, 2.0)), (x, y, .4), (.1, .1, i), 90 + i, 16, (ROCK, ROCK3)[i % 2], h=.45)
    for x, y, h, i in ((-5.0, 9.0, 8.5, 1), (5.4, 13.5, 6.5, 2)): pass
    pine(-18.5, 9.0, 8.6, 9, 3); pine(15.5, 13.0, 9.2, 8, 4); pine(-22.5, 5.5, 0, 9, 5)
    for x, y, a, b, h, i in ((-17, -5.5, 6, 2.6, 1.9, 1), (12.0, -1.6, 3.0, 2.2, 1.4, 2), (-8.2, -6.3, 2.2, 1.5, 1.1, 3), (23.5, 10, 2.6, 5, 1.7, 4), (-23.0, 14, 3, 5, 1.8, 5), (2, 27.0, 10, 2.4, 1.6, 6), (8.4, -5.0, 2.4, 1.5, 1.0, 7)): drift((x, y, -.1), a, b, h, i, 15, 5, -.9, .15)

# ================================================================ горный храм: перевал
PIL, TRIM = C(204, 66, 58), C(250, 196, 84)
def stoneslab(sz=2.2, lo=.75): return seq(stone_fn(sz, 1.02), lambda k: (k.over(lite(k.col), sm(.8, .98, k.N[:, 2]) * .25), k.over(SNOWB, sm(lo, lo + .12, fbm(k.P, .3, 4) + .5) * (k.N[:, 2] > .5)), k.over(SNOWC, sm(lo + .1, lo + .3, fbm(k.P, .3, 4) + .5) * (k.N[:, 2] > .5))))
def MountainTemple():
    item("MountainTemple", 2048, note="Горный храм: основание, колонны, колокол"); q = random.Random(2)
    for i, (w, d, z) in enumerate(((32, 26, 0), (28, 22, 1.0), (24.5, 18.5, 2.0))): bx((STONE, STONE * 1.06, STONE * 1.12)[i], (w, d, 1.1), (0, 0, z + .5), r=.14, fn=stoneslab(2.4, .55 if i < 2 else .95), kind="matte", dens=.8); solid(0, 0, z + .5, w, d, 1.1)
    def flo(k): x, y = k.P[:, 0], k.P[:, 1]; u, v = (x / 2.05 + 50.5) % 1, (y / 2.05 + 50.5) % 1; h = pl._hh(np.floor(x / 2.05 + 50.5) * 3.7 + np.floor(y / 2.05 + 50.5) * 9.1); k.shadow(h * .3); k.glow((1 - h) * .25); k.over(C(110, 104, 130), sm(.05, .02, np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))) * .8); r = np.hypot(x, y); k.over(PIL, line(r - 4.3, .3) * .9); k.over(TRIM, line(r - 3.8, .16)); k.over(TRIM, sm(.12, .0, np.abs(np.sin(np.arctan2(y, x) * 4)) * r - .25) * (r < 3.6) * .9)
    bx(C(186, 178, 190), (22.6, 16.6, .14), (0, 0, 3.0), r=.03, fn=flo, kind="matte", dens=1.0); solid(0, 0, 2.9, 22.6, 16.6, .3)
    for i in range(4): bx(STONE * 1.1, (9.4, 1.75, .8), (0, -10.15 - i * 1.5, 2.5 - i * .72), r=.12, fn=stoneslab(2.2, .8), kind="matte"); solid(0, -10.15 - i * 1.5, 2.5 - i * .72, 9.4, 1.75, .8)
    for s in (-1, 1):
        add(STONE * .9, loft([[(s * 5.7 + e, y, z) for y, z in ((-8.8, 1.8), (-15.6, -.2), (-15.6, 1.0), (-14.8, 1.35), (-8.8, 4.2))] for e in (-.75, .75)], .12), kind="matte", fn=seq(stone_fn(1.6, .9), top_snow(.62, .6))); solid(s * 5.7, -12.2, 1.9, 1.6, 7, 2, (R(23), 0, 0))
        # каменные фонари
        X = s * 9; Y = -13.6; bx(STONE, (2.7, 2.7, 1.2), (X, Y, .5), r=.12, fn=seq(stone_fn(1.5, .8), low_snow(.6)), kind="matte"); add(STONE * 1.05, lathe([(0, 0), (1.05, 0), (.8, .5), (.72, 2.6), (1.1, 3.3), (1.55, 3.6), (1.55, 3.95), (0, 3.95)], 8), (X, Y, 1.1), (0, 0, PI / 8), kind="matte", fn=stoneslab(1.4, 2)); G(lathe([(0, 0), (.72, 0), (.72, 1.5), (0, 1.5)], 8), (X, Y, 5.05), (0, 0, PI / 8))
        for a in range(4): bx(STONE, (.45, .45, 1.6), (X + .82 * math.cos(PI / 4 + a * PI2), Y + .82 * math.sin(PI / 4 + a * PI2), 5.8), (0, 0, PI / 4 + a * PI2), .06, lambda k: None, "matte")
        add(STONE * .95, lathe([(0, 0), (1.95, -.15), (2.15, .1), (1.7, .5), (.8, 1.2), (.35, 1.5), (.45, 1.8), (.2, 2.15), (0, 2.3)], 8, lambda a, i: 1.06 if i == 2 and abs((a * 4) % 1 - .0) < .01 else 1), (X, Y, 6.6), (0, 0, PI / 8), kind="matte", fn=seq(stoneslab(1.4, 2), top_snow(.55, 1.0))); solid(X, Y, 3.6, 2.6, 2.6, 7.4)
    # колонны и балки
    def pil(k): k.over(TRIM, np.maximum(line(k.P[:, 2] - 4.2, .26), line(k.P[:, 2] - 11.0, .26))); k.over(C(48, 116, 118), sm(11.15, 11.2, k.P[:, 2])); k.over(TRIM, line((k.W[:, 1] * 8) % 1 - .5, .22) * (k.P[:, 2] > 11.4) * (k.P[:, 2] < 12.2)); k.shadow(sm(.1, .6, noise(k.P, (1.6, 1.6, .35), 5)) * .3); k.over(SNOWC, sm(.5, .2, k.P[:, 2] - 3.1 - .4 * noise(k.P, 1.2, 4)) * (np.abs(k.P[:, 0]) > 9))
    for x in (-10, -3.8, 3.8, 10):
        for y in (-7, 7): add(PIL, lathe([(.62, 0), (.62, 9.6), (0, 9.6)], 12), (x, y, 3.05), kind="candy", fn=pil); add(STONE, lathe([(0, 0), (1.0, 0), (1.05, .25), (.75, .6), (0, .6)], 10), (x, y, 3.0), kind="matte"); solid(x, y, 8, 1.3, 1.3, 10)
    def bm_(ax):
        def f(k): u = k.P[:, ax]; k.over(TRIM, line(np.abs(k.L[:, 2]) - .42, .1)); a = (u / 2.3 + 40) % 1; k.over(C(48, 116, 118), (np.abs(a - .5) < .3) * (np.abs(k.L[:, 2]) < .3) * 1.0); k.over(TRIM, sm(.28, .2, np.hypot((a - .5) * 2.3, k.L[:, 2]))); k.over(CREAM, sm(.13, .08, np.hypot((a - .5) * 2.3, k.L[:, 2])))
        return f
    for y in (-7, 7): bx(PIL, (24, 1.0, 1.15), (0, y, 12.8), r=.1, fn=bm_(0), kind="candy", dens=1.1); bx(C(48, 116, 118), (21.6, .55, .6), (0, y, 11.3), r=.06, fn=lambda k: k.over(TRIM, line(k.L[:, 2], .1)), kind="candy")
    for x in (-10, 10): bx(PIL, (1.0, 15.2, 1.15), (x, 0, 12.8), r=.1, fn=bm_(1), kind="candy", dens=1.1)
    for x in (-10, -3.8, 3.8, 10):
        for y in (-7, 7):
            for s in (-1, 1):
                if abs(x + s) < 10.5: add(C(48, 116, 118), prism([(0, 0), (s * 1.7, 0), (s * 1.5, -.35), (s * .9, -.5), (s * .5, -1.2), (0, -1.5)], .35, .04), (x + s * .5, y, 11.05), kind="candy", fn=lambda k: k.over(TRIM, sm(.3, .24, np.hypot(np.abs(k.L[:, 0]) - .5, k.L[:, 2] + .45))))
    # перила сзади и с боков
    for a, b in (((-10, 7), (-3.8, 7)), ((-3.8, 7), (3.8, 7)), ((3.8, 7), (10, 7)), ((-10, -7), (-10, 7)), ((10, -7), (10, 7)), ((-10, -7), (-3.8, -7)), ((3.8, -7), (10, -7))):
        a, b = V((*a, 0)), V((*b, 0)); L = (b - a).length; [bar(a + V((0, 0, z)), b + V((0, 0, z)), .3 if z < 5 else .42, .3, PIL, lambda k: k.over(SNOWC, sm(.6, .75, k.N[:, 2] + .3 * fbm(k.P, .9, 4)) * (k.P[:, 2] > 5)), kind="candy") for z in (3.9, 5.3)]; n = round(L / 1.55)
        for i in range(1, n): p = a.lerp(b, i / n); slab(PIL * .9, (.22, .22, 1.4), p + V((0, 0, 4.6)), kind="candy")
        m = (a + b) / 2; solid(m.x, m.y, 4.3, max(.5, abs(b.x - a.x)), max(.5, abs(b.y - a.y)), 2.6)
    # колокол: рельеф и надписи волной, било на верёвках
    bar((-10, 0, 12.1), (10, 0, 12.1), .9, .8, WOODD); [bar((s * 1.2, -1.0, 11.6), (s * 1.2, 1.0, 11.6), .3, .3, IRON, iron_fn, kind="matte") for s in (-1, 1)]; add(IRON, torus(.55, .18, 12, 6), (0, 0, 10.95), (0, 0, 0), kind="matte", fn=iron_fn)
    def bel(k):
        z = k.L[:, 2]; a = k.W[:, 1]; k.shadow(np.maximum.reduce([line(z - v, .12) for v in (.75, 1.75, 3.5)]) * .7); k.glow(np.maximum.reduce([line(z - v, .1) for v in (.9, 1.9, 3.65)]) * .8); u = (a * 12) % 1 - .5; b = (z > 2.05) * (z < 3.35); k.shadow(line(np.hypot(u * 1.0, (z - 2.7) * .75) - .32, .09) * b * .6); k.glow(sm(.2, .1, np.hypot(u, (z - 2.7) * .75)) * b * .7)
        w = z - 1.3 - .16 * np.sin(a * 2 * PI * 14); k.shadow(line(w, .13) * .7); d, h = dots(k, .55, .14, 5, 0, 1); k.glow(sm(.03, -.03, d) * (z > 3.7) * .7); k.over(C(96, 170, 150), sm(.2, .5, fbm(k.P, .9, 8)) * .45)
    add(BRASS, lathe([(1.9, .3), (2.2, 0), (2.5, .05), (2.45, .4), (2.2, .9), (1.95, 1.8), (1.75, 3.2), (1.55, 4.1), (1.0, 4.7), (.35, 4.85), (0, 4.85)], 26), (0, 0, 5.7), kind="candy", fn=bel, dens=1.6); add(shade(BRASS), lathe([(1.45, 3.9), (1.7, 1.8), (1.9, .3)], 20), (0, 0, 5.7), kind="matte"); lath(IRON, [(0, 0, 10.2), (0, 0, 5.6)], .14, 6, 1, iron_fn, "matte"); add(IRON, ball(.5, 10, 7), (0, 0, 5.5), kind="matte", fn=iron_fn); solid(0, 0, 8, 4.4, 4.4, 5)
    log((2.75, -.4, 7.3), (8.4, -.4, 7.6), .48, WOODL, 10, seq(round_fn(), lambda k: k.over(PIL, np.maximum(line(k.W[:, 0] - 1.2, .4), line(k.W[:, 0] - 5.0, .4))))); [rope((x, -.4, 7.7), (x, -.1, 11.8), .08) for x in (4, 7.2)]; solid(5.6, -.4, 7.5, 5.6, 1, 1)
    # флажки, сундук-подставка с благовониями, коврик
    fl_ = [RED, GOLD, TEAL, CREAM, BLUE]
    for s in (-1, 1):
        a, b = V((s * 10, -7.6, 11.4)), V((s * 9, -13.4, 8.7)); m = (a + b) / 2 - V((0, 0, 1.0)); rope(a, b, .06, 1.0)
        for i in range(6): t = (i + .7) / 6.4; p = (a.lerp(m, t * 2) if t < .5 else m.lerp(b, t * 2 - 1)) - V((0, 0, .1)); bm = bmesh.new(); vs = [bm.verts.new(v) for v in ((0, -.36, 0), (0, .36, 0), (.12, .3, -.85), (.1, 0, -.65), (.12, -.3, -.85))]; bm.faces.new(vs); add(fl_[i % 5], bm, p, kind="felt", dens=1.2)
    add(BRASS, lathe([(0, 0), (.7, 0), (.5, .3), (.9, .8), (1.0, 1.3), (.8, 1.35), (.7, 1.0), (0, .95)], 14), (-2.2, 4.8, 3.1), kind="candy", fn=lambda k: k.shadow(line(k.L[:, 2] - .75, .1) * .5)); [log((-2.2 + .3 * math.cos(a), 4.8 + .3 * math.sin(a), 4.0), (-2.2 + .5 * math.cos(a), 4.8 + .5 * math.sin(a), 5.7), .05, C(170, 80, 60), 5) for a in (0, 2, 4)]; [G(ball(.09, 6, 4), (-2.2 + .5 * math.cos(a), 4.8 + .5 * math.sin(a), 5.75), tag="Ember") for a in (0, 2, 4)]
    for x, y, a, b, h, i in ((-14.5, 11.6, 4, 2.4, 1.8, 1), (13.5, 12.0, 5, 2.2, 1.6, 2), (16.8, -4, 2.0, 6, 1.7, 3), (-16.8, 1, 2.0, 6, 1.6, 4), (13.0, -13.8, 2.6, 1.8, 1.3, 5), (-13.0, -13.6, 2.6, 1.8, 1.2, 6), (0, 13.4, 7, 1.8, 1.3, 7)): drift((x, y, -.1), a, b, h, i, 14, 4, -.8, .15)

def pagoda(w, d, z, h, tw, td, col, th=.55, seed=1):
    """крыша с загнутыми углами: черепица рядами, гребни, снег сверху"""
    q = random.Random(seed); N, M_ = 9, 6; ev = lambda t: z + h * t ** 1.7
    def pt(e, u, t, o=0, k_=1.0):
        a, b = w + (tw - w) * t, d + (td - d) * t; sx, sy, ex, ey = ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1))[e]; c = abs(2 * u - 1) ** 4 * (1 - t) ** 2; g = 1 + .05 * c; return V((a * (sx + (ex - sx) * u) * g * k_, b * (sy + (ey - sy) * u) * g * k_, ev(t) + 2.0 * c + o))
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); L_ = [0.0]
    for i in range(M_): L_.append(L_[-1] + (pt(0, .5, i / M_) - pt(0, .5, (i + 1) / M_)).length)
    for e in range(4):
        wd = 2 * (w if e % 2 == 0 else d); top = [[bm.verts.new(pt(e, i / N, j / M_, th)) for i in range(N + 1)] for j in range(M_ + 1)]; bot = [[bm.verts.new(pt(e, i / N, j / M_, -.15, .99)) for i in range(N + 1)] for j in (0, 3, M_)]; js = (0, 3, M_)
        for j in range(M_):
            for i in range(N):
                f = bm.faces.new((top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i])); [l.__setitem__(W, (L_[M_] - L_[jj], (ii / N - .5) * wd * (1 - .45 * jj / M_), 0)) for l, (ii, jj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)))]
        for j in range(2):
            for i in range(N): bm.faces.new((bot[j][i], bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1]))
        for i in range(N): bm.faces.new((bot[0][i], bot[0][i + 1], top[0][i + 1], top[0][i]))
    under = V((0, 0, -1)); bm.normal_update()
    sh = shingles(1.25, 1.3)
    def f(k): ed = np.abs(k.NL[:, 2]) < .3; dn = k.NL[:, 2] < -.05; sh(k); k.over(PIL, dn * 1.0); k.over(TRIM, dn * line((k.P[:, 0] * .5 + 40) % 1 - .5, .10) * .9); k.over(TRIM, dn * line((k.P[:, 1] * .5 + 40) % 1 - .5, .10) * .9); k.over(TRIM, (ed & ~dn) * 1.0)
    add(col, bm, kind="matte", fn=f)
    # снег: верхняя часть каждого ската, нижний край волнами
    bm = bmesh.new()
    for e in range(4):
        g = []; n = 16
        for i in range(n + 1): u = i / n; x = u * (w if e % 2 == 0 else d); t0 = .34 + .10 * math.sin(x * 1.1 + e * 2 + seed) + .05 * math.sin(x * 2.3 + e); e_ = 0 if i in (0, n) else 1; g.append([bm.verts.new(pt(e, u, t, th + o)) for t, o in ((t0, -.1), (t0 + .01, .4), (t0 + .10, .72), (.75, .8), (1.0, .75))])
        for a, b in zip(g, g[1:]): [bm.faces.new((a[j], b[j], b[j + 1], a[j + 1])) for j in range(4)]
    add(SNOWC, bm, kind="cream0", fn=snow, dens=.8)
    for e in range(4): lath(TRIM, [pt(e, 0, t, th + .25) for t in (.42, .28, .14, 0)] + [pt(e, 0, 0, th + .9) + (pt(e, 0, 0) - pt(e, 0, .1)).normalized() * .7], lambda t: .32, 7, 3, lambda k: k.shadow(line((k.W[:, 0] * 1.2) % 1 - .5, .14) * .5), "candy"); p = pt(e, 0, 0, -.1); rope(p, p - V((0, 0, .8)), .05); add(BRASS, lathe([(0, 0), (.3, 0), (.26, .3), (.12, .5), (0, .52)], 8), p - V((0, 0, 1.3)), kind="candy", dens=.8)
def TempleRoof():
    item("TempleRoof", 2048, note="Горный храм: крыши"); pagoda(14.4, 11, 13.5, 5.2, 6.4, 4.4, TILE, seed=2)
    bx(PIL, (12.4, 8.6, .9), (0, 0, 18.9), r=.1, fn=lambda k: k.over(TRIM, line(np.abs(k.L[:, 2]) - .3, .1)), kind="candy")
    for s in (-1, 1): bx(CREAM, (9.6, .3, 3.0), (0, s * 3, 20.4), kind="matte"); bx(CREAM, (.3, 6, 3.0), (s * 5, 0, 20.4), kind="matte"); [G(rbox(2.3, .3, 1.7, .04), (x, s * 3.1, 20.5)) for x in (-3.1, 0, 3.1)]; [G(rbox(.3, 1.9, 1.7, .04), (s * 5.1, y, 20.5)) for y in (-1.5, 1.5)]
    for s in (-1, 1):
        for x in (-3.1, 0, 3.1): [slab(PIL, (.14, .4, 1.9), (x + e * .57, s * 3.12, 20.5), kind="candy") for e in (-1, 0, 1)]; slab(PIL, (2.5, .4, .14), (x, s * 3.12, 20.5), kind="candy")
        for y in (-1.5, 1.5): [slab(PIL, (.4, .14, 1.9), (s * 5.12, y + e * .5, 20.5), kind="candy") for e in (-1, 0, 1)]
        bx(PIL, (10.6, .55, .5), (0, s * 3, 21.7), kind="candy"); bx(PIL, (.55, 6.4, .5), (s * 5, 0, 21.7), kind="candy")
    for x in (-5, -1.65, 1.65, 5):
        for y in (-3, 3): log((x, y, 19.2), (x, y, 22.2), .36, PIL, 9, lambda k: None, kind="candy")
    pagoda(8.6, 6.6, 22.0, 5.6, 1.2, .8, TILE, seed=5)
    add(TRIM, lathe([(0, 0), (1.35, 0), (1.45, .3), (.7, .8), (1.0, 1.5), (.45, 2.3), (.65, 2.9), (.3, 3.5), (.12, 5.0), (0, 5.2)], 14), (0, 0, 27.7), kind="candy", fn=lambda k: k.shadow(line(k.L[:, 2] - .7, .1) * .4)); solid(0, 0, 15.4, 26, 19, 3); solid(0, 0, 20.5, 11, 7, 5); solid(0, 0, 25, 12, 9, 3)
    for s in (-1, 1): icicles(-11, 11, s * 11.0, 13.4, 13, 6 + s, 0, .5, 1.6)

# ================================================================ ледяной дворец: ледник
PALE, VIO, SEAM = C(186, 224, 250), C(96, 118, 214), C(236, 250, 255)
def iceb(sz=2.6, course=1.5, top=1e3, lit=0.0):
    """стена из ледяных блоков: светлые швы, глубина внизу синее, косые блики внутри"""
    def g(k):
        z = k.P[:, 2] / course + 30; i = np.floor(z); an = np.abs(k.N[:, 0]) > np.abs(k.N[:, 1]); side = np.where(an, k.P[:, 1], k.P[:, 0]); x = side / sz + (i % 2) * .5 + 30; j = np.floor(x); h = pl._hh(i * 5.3 + j * 2.9); wl = np.abs(k.N[:, 2]) < .6; k.over(ICED, sm(.6, 0, k.P[:, 2] / 16) * .5); k.over(lite(PALE), (h > .66) * .4 * wl); k.over(ICED, (h < .25) * .35 * wl); k.over(VIO, ((h > .4) & (h < .5)) * .22 * wl)
        s_ = np.sin((side + k.P[:, 2] * .9) * 1.15 + h * 6); k.over(WHITE, sm(.86, .97, s_) * .35 * wl); e = np.minimum(np.minimum(z - i, 1 - z + i) * course, np.minimum(x - j, 1 - x + j) * sz); k.over(SEAM, sm(.12, .04, e) * .85 * wl); k.over(ICED, sm(.10, .16, e) * sm(.3, .16, e) * .3 * wl); d, hh = dots(k, 1.7, .05, 6, 0, .5); k.over(WHITE, sm(.05, -.03, d))
        k.over(SNOWB, sm(.6, .7, k.N[:, 2] + .2 * fbm(k.P, .6, 5))); k.over(SNOWC, sm(.7, .85, k.N[:, 2] + .2 * fbm(k.P, .6, 5))); q = 1.3 - k.P[:, 2] + .9 * fbm(k.P, .6, 5); k.over(SNOWC, sm(.0, .5, q) * wl)
    return g
def flat_ice(k): n = fbm(k.P, .5, 4); k.over(lite(k.col), sm(.05, .5, n) * .45); k.over(ICED, sm(-.05, -.5, n) * .4); k.over(WHITE, sm(.86, .97, np.sin((k.P[:, 0] + k.P[:, 1] * .4 + k.P[:, 2] * .8) * 1.3)) * .35)
def IcePalace():
    item("IcePalace", 2048, note="Ледяной дворец: стены, зал, трон"); q = random.Random(9)
    def wl(c, s): bx(PALE, s, c, r=.16, fn=iceb(), kind="candy0", dens=.9); solid(*c, *s)
    for s in (-1, 1): wl((s * 8.2, -5, 6.0), (7.2, 2.6, 13)); wl((s * 12, 2.2, 6.0), (2.4, 13.5, 13))
    wl((0, 9.4, 6.0), (24, 2.4, 13)); bx(PALE, (22, 2.5, 4.2), (0, -5, 14.1), r=.14, fn=iceb(), kind="candy0"); solid(0, -5, 14.2, 22, 2.6, 4)
    # зал: пол с дорожкой, потолок
    def flo(k):
        x, y = k.P[:, 0], k.P[:, 1]; flat_ice(k); u, v = (x / 2.6 + 40.5) % 1, (y / 2.6 + 40) % 1; k.over(SEAM, sm(.05, .02, np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v))) * .7); d = np.abs(x); k.over(C(70, 92, 196), sm(1.95, 1.85, d) * (y < 3.2)); k.over(GOLD, line(d - 1.6, .16) * (y < 3.2)); a = np.abs((y * .45 + 40) % 1 - .5) * 2.2; k.over(CREAM, line(a + d * .9 - .8, .14) * (d < 1.4) * (y < 3.2))
    bx(ICE1, (22, 15, 1.0), (0, 2, .1), r=.08, fn=flo, kind="candy0", dens=1.1); solid(0, 2, .1, 24, 15, 1.0)
    bx(ICE1, (24, 15, 1.1), (0, 2, 12.3), r=.1, fn=seq(flat_ice, lambda k: k.over(DEEP, (k.N[:, 2] < -.5) * .25)), kind="candy0", dens=.7); solid(0, 2, 12.3, 24, 15, 1.2); quilt(-10.8, 10.8, -3.6, 8.2, 12.85, 1.2, 4, None, 2.2)
    for i in range(3): bx(ICE1, (11 - i * .6, 1.7, .5), (0, -7.0 - i * 1.4, .36 - i * .16), r=.1, fn=flat_ice, kind="candy0"); solid(0, -7.0 - i * 1.4, .36 - i * .16, 11 - i * .6, 1.7, .5)
    # ворота: стрельчатая арка
    for s in (-1, 1): bx(C(120, 170, 236), (1.6, 3.4, 10.6), (s * 5.3, -5.1, 5.6), r=.2, fn=iceb(9, 1.5), kind="candy0"); solid(s * 5.3, -5.1, 5.6, 1.6, 3.4, 10.6); bx(PALE, (2.3, 4.0, .9), (s * 5.3, -5.1, 10.9), r=.16, fn=flat_ice, kind="candy0")
    P_ = [(-5.2, 11), (-4.4, 13), (-2.6, 14.6), (0, 16.0), (2.6, 14.6), (4.4, 13), (5.2, 11)]; add(C(120, 170, 236), loft([[(x * o, y, 11 + (z - 11) * o2) for o, o2, y in ((1.16, 1.18, -6.7), (.86, .80, -6.7), (.86, .80, -3.5), (1.16, 1.18, -3.5))] for x, z in P_], .1), kind="candy0", fn=flat_ice); add(PALE, prism([(-4.75, 11.3), (4.75, 11.3), (3.9, 13.0), (0, 15.0), (-3.9, 13.0)], 2.9, 0), (0, -5.0, .1), kind="candy0", fn=flat_ice)
    for i in range(5): x = -3.2 + i * 1.6; add(ICE1, lathe([(0, -1.6 - .8 * (i % 2)), (.12, -.9), (.3, 0), (0, .3)], 6), (x, -6.0, 11.35), kind="candy0", dens=.6)
    snowflake((0, -7.1, 18.2), 1.9, WHITE, .4); add(C(96, 140, 226), lathe([(0, 0), (2.5, 0), (2.6, .2), (2.3, .4), (0, .4)], 24), (0, -6.55, 18.2), (PI2, 0, 0), kind="candy0", fn=lambda k: (flat_ice(k), k.over(GOLD, line(np.hypot(k.L[:, 0], k.L[:, 1]) - 2.3, .22)))); bx(PALE, (4.4, 2.2, 5), (0, -5.2, 17.6), r=.3, fn=iceb(), kind="candy0")
    for i in range(11):
        x = -10.2 + i * 2.04
        if abs(x) > 2.6: bx(PALE, (1.2, 2.7, 1.3), (x, -5, 16.8), r=.14, fn=flat_ice, kind="candy0", dens=.8); puff((x, -5, 17.4), .62, .4, 8)
    # окна-бойницы синим светом, гербы на стенах
    for s in (-1, 1):
        for x in (7.6, 10.0): G(prism([(-.42, -1.5), (.42, -1.5), (.42, 1.0), (0, 1.8), (-.42, 1.0)], 2.75, 0), (s * x, -5, 7.4), tag="Blue"); add(C(120, 170, 236), prism([(-.75, -1.8), (.75, -1.8), (.75, 1.1), (0, 2.3), (-.75, 1.1)], .3, .05), (s * x, -6.28, 7.4), kind="candy0") if False else [bar((s * x + e * .6, -6.4, 5.7), (s * x + e * .6, -6.4, 8.6), .3, .35, C(120, 170, 236), flat_ice, kind="candy0") for e in (-1, 1)]; [bar((s * x + e * .62, -6.4, 8.5), (s * x, -6.4, 9.6), .3, .35, C(120, 170, 236), flat_ice, kind="candy0") for e in (-1, 1)]; bx(PALE, (.5, .5, .5), (s * x, -6.42, 9.62), (0, PI / 4, 0), .05, flat_ice, "candy0"); bx(PALE, (1.9, .7, .35), (s * x, -6.4, 5.5), fn=flat_ice, kind="candy0")
        for y in (-.5, 4.6): G(prism([(-.42, -1.5), (.42, -1.5), (.42, 1.0), (0, 1.8), (-.42, 1.0)], 2.55, 0), (s * 12, y, 7.4), (0, 0, PI2), tag="Blue")
        def ban(k): x, z = k.L[:, 0], k.L[:, 2]; k.over(GOLD, line(np.abs(x) - 1.0, .12)); r = np.hypot(x, z - .4); a = np.arctan2(z - .4, x); arm = np.abs(np.sin((np.abs((a / (PI / 3)) % 1 - .5) - .5) * PI / 3)) * r; k.over(WHITE, sm(.1, .05, arm) * (r < .85)); k.over(WHITE, sm(.1, .05, np.abs(arm - (r - .4) * .7)) * (r > .4) * (r < .72)); k.shadow(sm(.1, .7, noise(k.L, (1.6, 1, .3), 4)) * .3)
        add(C(70, 92, 196), prism([(-1.2, 2.6), (1.2, 2.6), (1.2, -1.8), (0, -2.8), (-1.2, -1.8)], .14, .03), (s * 5.4, 8.08, 7.6), kind="felt", fn=ban, dens=1.2); log((s * 5.4 - 1.5, 8.05, 10.3), (s * 5.4 + 1.5, 8.05, 10.3), .14, GOLD, 7, lambda k: None, kind="candy")
        # колонны в зале
        for y in (-1.6, 6.6): add(PALE, lathe([(0, 0), (.95, 0), (1.0, .35), (.62, .8), (.55, 5), (.62, 10), (1.0, 10.8), (1.05, 11.3), (0, 11.3)], 8), (s * 9.3, y, .55), (0, 0, PI / 8), kind="candy0", fn=flat_ice); solid(s * 9.3, y, 6, 1.4, 1.4, 11)
        shard((s * 8.9, 4.2, .4), (-s * .12, -.1, 1), .75, 4.6, 44 + s, tag="Blue"); shard((s * 10.0, 3.4, .4), (-s * .2, -.15, 1), .55, 3.2, 46 + s); shard((s * 9.9, 5.2, .4), (s * .05, .1, 1), .6, 3.8, 48 + s); solid(s * 9.6, 4.3, 2, 2.6, 2.8, 4)
    # трон с короной
    bx(C(120, 170, 236), (7.4, 5.4, .55), (0, 5.4, .8), r=.12, fn=flat_ice, kind="candy0"); bx(PALE, (5.6, 4.0, .45), (0, 5.9, 1.25), r=.1, fn=flat_ice, kind="candy0"); solid(0, 5.4, .8, 7.4, 5.4, .6); solid(0, 5.9, 1.3, 5.6, 4, .45); bx(ICE1, (3.4, 2.6, 1.5), (0, 6.2, 2.2), r=.2, fn=flat_ice, kind="candy0"); bx(C(70, 92, 196), (2.6, 2.2, .4), (0, 6.0, 3.1), r=.18, kind="felt", fn=cloth(GOLD, 1.3, 0)); solid(0, 6.2, 2.3, 4.4, 2.8, 2.2)
    for s in (-1, 1): bx(PALE, (.7, 2.5, .5), (s * 1.75, 6.0, 4.0), r=.14, fn=flat_ice, kind="candy0"); bx(ICE1, (.6, .6, 1.4), (s * 1.75, 5.0, 3.1), r=.1, fn=flat_ice, kind="candy0"); add(GOLD, ball(.32, 9, 6), (s * 1.75, 4.8, 4.35), kind="candy")
    for i in range(7): L = 7.6 - abs(i - 3) * 1.15; x = -1.9 + i * .633; shard((x, 7.4, 2.0), ((i - 3) * .075, .05, 1), .5, L, i + 30, ICE1 if i % 2 else PALE)
    shard((0, 7.0, 5.4), (0, -.05, 1), .5, 1.7, 77, tag="Blue"); solid(0, 7.5, 5, 4.4, .8, 6)
    C_ = V((0, 5.8, 3.5)); add(GOLD, lathe([(.62, 0), (.72, 0), (.72, .32), (.62, .32)], 14), C_, kind="candy", fn=lambda k: k.over(C(90, 200, 250), sm(.12, .08, np.hypot(((k.W[:, 1] * 7) % 1 - .5) * .6, k.L[:, 2] - .16)))); [add(GOLD, prism([(-.17, 0), (.17, 0), (0, .55)], .08, 0), C_ + V((.67 * math.cos(a), .67 * math.sin(a), .28)), (0, 0, a + PI2), kind="candy") for a in [2 * PI * i / 7 for i in range(7)]]
    # люстра
    add(PALE, torus(2.1, .22, 18, 6), (0, 1.5, 9.4), (PI2, 0, 0), kind="candy0", fn=flat_ice); [rope((2.1 * math.cos(a), 1.5 + 2.1 * math.sin(a), 9.5), (0, 1.5, 11.6), .06) for a in (0, 2.1, 4.2)]
    for i in range(8): a = 2 * PI * i / 8; p = V((2.1 * math.cos(a), 1.5 + 2.1 * math.sin(a), 9.2)); G(lathe([(0, -.8), (.2, -.25), (0, .1)], 6), p, tag="Blue") if i % 2 else add(ICE1, lathe([(0, -1.2), (.2, -.3), (0, .1)], 6), p, kind="candy0", dens=.7)

def PalaceTowers():
    item("PalaceTowers", 2048, note="Ледяной дворец: башни и кристаллы"); q = random.Random(4)
    def tower(x, y, r, h, tip, col, sd):
        n = 8; g = lambda k, z: [(x + r * k * math.cos(2 * PI * i / n + PI / 8), y + r * k * math.sin(2 * PI * i / n + PI / 8), z) for i in range(n)]
        add(col, loft([g(1.22, -.8), g(1.18, 1.6), g(1.0, 2.6), g(.94, h * .55), g(.94, h - 1.8), g(1.2, h - .4), g(1.24, h + .9), g(1.0, h + .9), g(1.0, h + .4)], .12), kind="candy0", fn=iceb(2.2, 1.5), dens=.9)
        add(C(120, 170, 236), lathe([(r * .9, 0), (r * 1.04, .06), (r * 1.06, .3), (r * 1.0, .55), (r * .9, .55)], n), (x, y, h * .52), (0, 0, PI / 8), kind="candy0", fn=flat_ice, dens=.7)
        for i in range(n): a = 2 * PI * i / n; bx(PALE, (.62, r * .5, 1.1), (x + r * 1.06 * math.cos(a), y + r * 1.06 * math.sin(a), h + 1.3), (0, 0, a), .1, seq(flat_ice, top_snow(.5, .8)), "candy0", .7)
        def sp(k):
            t = (k.P[:, 2] - h) / tip; a = np.arctan2(k.P[:, 1] - y, k.P[:, 0] - x); v = (t * 7 + 20); i = np.floor(v); f = v - i; u = (a / (2 * PI) * 16 + .5 * (i % 2) + 20) % 1; k.shadow(sm(.35, 0, f) * .5); k.glow(sm(.5, .95, f) * .35); k.over(DEEP, sm(.09, .03, np.minimum(u, 1 - u)) * .5); s_ = a * 1.5 + t * 9 + .5 * fbm(k.P, .6, 5); k.over(SNOWC, sm(.35, .55, np.sin(s_) + sm(.75, 1, t) * 1.5 + .1) * (k.N[:, 2] > -.1))
        add(C(84, 104, 206), loft([g(1.06, h + .5), g(1.0, h + 1.0), g(.62, h + tip * .36), g(.3, h + tip * .7), g(.05, h + tip)]), kind="candy0", fn=sp, dens=1.0); G(ball(.5, 8, 6), (x, y, h + tip + .3), tag="Blue"); add(GOLD, lathe([(0, 0), (.42, 0), (.3, .3), (0, .4)], 8), (x, y, h + tip - .25), kind="candy", dens=.8)
        a0 = [-PI2] + ([PI / 4 * 3] if x < -5 else [PI / 4] if x > 5 else [])
        for z in (h * .32, h * .74):
            for a in (-PI2, 0, PI) if abs(x) > 5 else (-PI2,):
                if (a == 0 and x < 0) or (a == PI and x > 0): continue
                p = (x + r * .9 * math.cos(a), y + r * .9 * math.sin(a), z); G(prism([(-.45, -1.1), (.45, -1.1), (.45, .7), (0, 1.5), (-.45, .7)], .3, 0), p, (0, 0, a + PI2), tag="Blue"); add(C(120, 170, 236), prism([(-.8, -1.5), (.8, -1.5), (.8, .85), (0, 2.1), (-.8, .85)], .14, .03), p, (0, 0, a + PI2), kind="candy0", fn=flat_ice, dens=.8)
        solid(x, y, (h + 1) / 2, r * 2, r * 2, h + 1); solid(x, y, h + tip * .35, r * 1.2, r * 1.2, tip * .7); icicles(x - r * .44, x + r * .44, y - r * 1.13, h - .35, 4, sd, 0, .5, 1.6)
    tower(-13.5, -5, 3.4, 15, 9.5, PALE, 1); tower(13.5, -5, 3.4, 15, 9.5, PALE, 2); tower(-9.5, 9.4, 4.0, 22, 11, ICE1, 3); tower(9.5, 9.4, 3.6, 19, 10, ICE1, 4); tower(0, 12.7, 4.6, 29, 14, PALE, 5)
    for i in range(14):
        a = 2 * PI * i / 14 + .15; x, y = 20.5 * math.cos(a), 1.5 + 15 * math.sin(a)
        if y < -5 and abs(x) < 9.5: continue
        for j in range(3): r = (1.35, .85, .6)[j]; shard((x + (0, 1.6, -1.4)[j], y + (0, .8, -.9)[j], -.8), (math.cos(a + j) * .32, math.sin(a + j) * .32, 1), r, r * q.uniform(3.8, 5.2), i * 3 + j, (ICE1, PALE, C(120, 160, 240))[(i + j) % 3], "Blue" if (i % 4 == 1 and j == 2) else None)
        solid(x, y, 1.8, 3, 3, 4.6); drift((x * 1.04, y * 1.04, -.1), 3.2, 2.2, 1.0, i, 11, 3, -.8, .1, a)

# ================================================================ обгоревший дом с колокольней: горелый лес
def scorch(z0, z1, seed=5, ax=0):
    """снизу краска цела, выше обуглено; по границе тлеет"""
    def g(k):
        n = 1.7 * fbm(k.P, .33, seed) + .5 * noise(k.P, 1.4, seed + 1); t = (k.P[:, 2] - z0) / (z1 - z0) + n * .45; k.over(WOOD * .8, sm(.0, .25, t) * .8); k.over(CHARL, sm(.25, .45, t)); k.over(CHAR, sm(.42, .7, t)); c_ = vor(k.P * [1, 1, .6], .9, 4)[0]; k.over(shade(CHAR), sm(.09, .03, c_) * sm(.45, .7, t) * .7); k.over(C(255, 140, 60), sm(.07, .0, np.abs(t - .44)) * sm(.0, .3, noise(k.P, .7, 9)) * .8)
    return g
def BurntHall():
    item("BurntHall", 2048, note="Обгоревший дом"); q = random.Random(5); PAINT = C(226, 206, 184)
    bx(STONE * .9, (19.4, 17.8, .7), (0, .8, .05), fn=seq(stone_fn(1.6, .8), snowtop(.6)), dens=.5); solid(0, .8, .2, 18.6, 17.2, .75)
    def flo(k): boards(1.5, 0, 1)(k); n = fbm(k.P, .22, 6); k.over(CHAR, sm(.0, .3, n) * (k.N[:, 2] > .5) * .85); d = np.hypot(k.P[:, 0] - 6.5, k.P[:, 1] - 3.0) + 1.5 * noise(k.P, .6, 4); k.over(CHAR, sm(4.4, 3.2, d) * (k.N[:, 2] > .5)); k.over(RED * .85, (np.abs(k.P[:, 0]) < 1.5) * (k.P[:, 1] < 3.6) * (k.N[:, 2] > .5) * (n < .22)); k.over(GOLD * .85, line(np.abs(k.P[:, 0]) - 1.2, .14) * (k.P[:, 1] < 3.6) * (k.N[:, 2] > .5) * (n < .2)); k.over(SNOWC, sm(.3, .5, fbm(k.P, .35, 11) + sm(-3, -7, k.P[:, 1]) * .25 + sm(4, 9, k.P[:, 0]) * .3) * (k.N[:, 2] > .5))
    bx(WOOD, (18, 16.4, .3), (0, .8, .5), r=.04, fn=flo, dens=1.0)
    def wall(x0, y0, x1, y1, n, hs, z1=9.0):
        a, b = V((x0, y0, 0)), V((x1, y1, 0)); d = (b - a) / n; ang = math.atan2(d.y, d.x); L = d.length
        for i in range(n):
            h = hs(i / (n - 1)) * q.uniform(.92, 1.06); c = a + d * (i + .5); j = [q.uniform(-.8, .8) for _ in range(3)]
            if h < .6: continue
            P_ = [(-L / 2 + .03, 0), (L / 2 - .03, 0), (L / 2 - .03, h + j[0]), (L * .12, h + j[1] * .4 - .4), (-L * .2, h + j[2] + .3), (-L / 2 + .03, h - .3)]
            with fr((c.x, c.y, .4), (0, 0, ang)): add(PAINT, prism([(x, max(0, z)) for x, z in P_], .5, .04), kind="wood", fn=seq(boards(9, 2, 0, joint=0), scorch(3.0 + q.uniform(-.8, .8), min(h, z1), 5)))
    wall(-9, -7.4, -9, 9, 11, lambda t: 9.4); wall(9, -7.4, 9, 9, 11, lambda t: 9.0 - 5.6 * max(0, 1 - abs(t - .72) * 3.4)); wall(-9, 9, 9, 9, 12, lambda t: 9.2 + 6.4 * (1 - abs(2 * t - 1))); wall(-9, -7.4, -3.4, -7.4, 4, lambda t: 9.2 + 2.6 * t); wall(3.4, -7.4, 9, -7.4, 4, lambda t: 8.8 - 4.6 * t)
    solid(-9, .8, 5, .8, 17, 9.6); solid(9, -4, 4.4, .8, 7, 8); solid(9, 4.6, 1.8, .8, 9, 3.4); solid(0, 9, 5, 18.6, .8, 9.6); solid(0, 9, 12, 8, .8, 6); solid(-6.2, -7.4, 5, 5.8, .8, 9.6); solid(6.2, -7.4, 3.4, 5.8, .8, 6)
    for x in (-8.6, 8.6): [bar((x, -7.2, z), (x, 8.8, z), .4, .5, CHARL, scorch(1, 5)) for z in ((3.4, 7.0) if x < 0 else (2.8,))]
    for s in (-1, 1): bx(CHARL, (.95, .9, 8.7), (s * 3.35, -7.4, 4.75), fn=seq(boards(9, 2, 0, joint=0), scorch(1.5, 8))); bx(CHARL, (.9, .9, 9.2), (s * 9, 9, 5), fn=seq(boards(9, 2, 0, joint=0), scorch(1.5, 8)))
    bx(CHARL, (.9, .9, 9.4), (-9, -7.4, 5.0), fn=scorch(1.5, 8)); bx(CHARL, (8.4, 1.25, 1.1), (0, -7.4, 9.4), (0, .03, 0), .1, scorch(6, 9)); solid(0, -7.4, 9.4, 8, 1, 1)
    # стропила, конёк, остатки кровли слева под снегом
    for i in range(6):
        y = -7 + i * 3.1; bar((-10.0, y, 9.2), (0, y, 17.0), .6, .45, CHAR, scorch(5, 13)); bar((9.8, y, 9.4), (0, y, 17), .6, .45, CHAR, scorch(5, 13)) if i > 2 else bar((3.6 + i * 1.2, y, 14.2 - i * .9), (0, y, 17), .55, .42, CHAR, scorch(5, 13))
        if i in (0, 2, 4): bar((-5.6, y, 12.6), (5.6 if i > 2 else -1.0, y, 12.6 if i > 2 else 13.4), .45, .4, CHARL, scorch(8, 14))
    log((0, -8.6, 17.1), (0, 10, 17.1), .42, CHAR, 8, scorch(5, 13))
    ang = math.atan2(8.2, 10.6)
    for i in range(8):
        if i in (5,): continue
        y = -7.6 + i * 2.35; e = (0, 1.8, .3, 0, 3.4, 0, .6, 0)[i]; a, b = V((-10.9 + e * .8, y, 9.0 + e * .62)), V((-.2, y, 17.5)); board(a, b, 2.2, .3, C(150, 84, 76), PI2 * 0, 2, i) if False else add(C(152, 86, 78), rbox((b - a).length, 2.24, .3, .06), (a + b) / 2, (0, -ang, 0), kind="matte", fn=seq(shing2, scorch(8 + 2 * (i % 2), 15)))
    for i in (4, 6, 7): y = -7.6 + i * 2.35; e = (0, 0, 0, 0, 4.2, 0, 2.2, .3)[i]; a, b = V((10.9 - e * .8, y, 9.0 + e * .62)), V((.2, y, 17.5)); add(C(152, 86, 78), rbox((b - a).length, 2.24, .3, .06), (a + b) / 2, (0, ang, 0), kind="matte", fn=seq(shing2, scorch(8, 15)))
    M_ = Tm((-5.5, 0, 13.4), (0, -ang, 0)); quilt(-3.6, 5.6, -8.4, 2.2, .15, .8, 3, M_); quilt(-4.6, 5.0, 4.6, 9.6, .15, .7, 5, M_); solid(-5.5, .8, 13.4, 13.4, 18.4, .6, (0, -ang, 0))
    # витраж
    def rose(k):
        x, z = k.L[:, 0], k.L[:, 2]; r = np.hypot(x, z); a = np.arctan2(z, x) / (2 * PI) + .5; i = np.floor(a * 12); t = a * 12 - i; k.over(pick([C(236, 74, 84), C(255, 196, 70), C(70, 150, 236)], ((i % 3) + .5) / 3), 1.0 * (r > .75)); k.over(C(255, 226, 130), sm(.74, .7, r)); i2 = np.floor(a * 6 + .25); k.over(pick([C(120, 214, 170), C(178, 116, 226)], ((i2 % 2) + .5) / 2), (r > 1.62) * (np.abs(t - .5) < .28) * 1.0); k.over(WHITE, sm(.3, .8, np.sin((x + z) * 3)) * .3); w = np.maximum.reduce([line(np.minimum(t, 1 - t) * r * .52, .09) * (r > .75), line(r - .75, .13), line(r - 1.62, .1), line(r - 2.28, .16)]); k.over(DARK, w)
    add(CREAM, lathe([(0, -.16), (2.34, -.16), (2.34, .16), (0, .16)], 28), (0, 8.72, 11.6), (PI2, 0, 0), kind="candy0", fn=lambda k: rose(K2(k)), dens=1.9); add(CHARL, torus(2.5, .3, 26, 7), (0, 8.7, 11.6), kind="matte", fn=scorch(9, 16))
    # алтарь со свечами
    bx(STONE, (6, 2.6, 2.7), (0, 5.8, 1.95), r=.12, fn=stone_fn(1.6, .9), kind="matte"); bx(STONE * 1.15, (6.9, 3.2, .5), (0, 5.8, 3.55), r=.12, fn=stoneslab(3, 2), kind="matte"); solid(0, 5.8, 2.1, 6.8, 3.0, 3.3)
    add(C(196, 60, 66), loft([[(x, 4.12, 1.6 + .25 * math.sin(x * 9)), (x, 4.12, 3.84), (x, 7.0, 3.84), (x, 7.0, 3.8), (x, 4.16, 3.78), (x, 4.17, 1.6 + .25 * math.sin(x * 9))] for x in [-1.3 + i * .325 for i in range(9)]]), kind="felt", fn=lambda k: (k.over(GOLD, line(np.abs(k.P[:, 0]) - 1.05, .12)), k.over(GOLD, sm(.42, .36, np.abs(np.hypot(k.P[:, 0], k.P[:, 2] - 2.9) - .3) + .3) * (k.N[:, 1] < -.5)), k.shadow(sm(.1, .7, noise(k.P, (1.6, 1, .4), 3)) * .3)))
    for i, (x, y, h) in enumerate(((-2.8, 5.6, 1.2), (-2.2, 5.0, .7), (-1.9, 6.2, 1.6), (1.8, 5.2, .9), (2.4, 6.1, 1.8), (2.9, 5.3, 1.1), (0, 6.5, 1.3))): add(CREAM, lathe([(0, -.02), (.42, 0), (.3, .12), (.22, .2), (.2, h), (.12, h + .02), (0, h - .04)], 9, lambda a, j: 1 + (.2 * math.sin(a * 19) if j == 1 else 0)), (x, y, 3.8), kind="cream", fn=lambda k: k.glow(sm(h * .5, h, k.L[:, 2]) * .6)); G(lathe([(0, 0), (.13, .16), (.06, .42), (0, .62)], 6), (x, y, 3.82 + h))
    # скамьи, упавшая балка, угли, сугробы внутри
    for s in (-1, 1):
        for j, y in enumerate((-3.6, -.2)):
            with fr((s * 5.3, y, .6), (0, .03 * s * j, .06 * (j * 2 - 1) * s)): bx(WOOD, (4.6, 1.2, .3), (0, 0, 1.35), fn=seq(boards(.6, 0, 1, joint=0), scorch(2.0, 4.0, 3))); bx(WOOD, (4.6, .3, 1.6), (0, .6, 2.4), fn=seq(boards(.8, 0, 2, joint=0), scorch(1.6, 3.6, 8))); [bx(WOODD, (.35, 1.3, 2.9 if False else 1.4), (d * 2.1, 0, .7)) for d in (-1, 1)]
            solid(s * 5.3, y + .2, 1.5, 4.8, 1.6, 2.6)
    log((3.6, -1.4, .9), (8.8, 4.6, 6.4), .5, CHAR, 8, scorch(-4, 2)); log((8.4, 1.0, .8), (4.4, 6.6, 1.1), .42, CHAR, 7, scorch(-4, 2)); heap((7.4, 3.0, .55), 1.5, 1.4, .7, C(66, 56, 70), 3); [G(ball(.2 + .06 * (i % 3), 6, 4), (7.4 + 1.0 * math.cos(i * 2.4) * (i / 7), 3.0 + 1.0 * math.sin(i * 2.4) * (i / 7), 1.15 - .4 * (i / 7)), tag="Ember") for i in range(1, 8)]; solid(6.6, 2.6, 1.2, 1.2, 3.6, 1.6)
    drift((-7.0, 6.9, .45), 1.9, 1.7, 1.1, 5, 11, 4, -.3, .1); drift((6.0, -5.8, .45), 2.6, 1.4, .8, 6, 12, 4, -.3, .1); drift((-6.2, -5.9, .45), 2.2, 1.2, .7, 9, 12, 4, -.3, .1)
    bx(C(150, 84, 76), (3.4, .35, 7.2), (-2.6, -10.6, .55), (R(82), 0, R(24)), .08, seq(boards(.85, 2, 0, .05, 0), lambda k: (k.over(IRON, np.maximum(line(k.L[:, 2] - 2.2, .3), line(k.L[:, 2] + 2.2, .3))), top_snow(.95, .8)(k), k.over(CHAR, sm(1.5, 3.2, k.L[:, 2] + noise(k.P, 1, 4)))))); solid(-2.6, -10.6, .5, 3.4, 7.2, .5, (0, 0, R(24)))
    for x, y, a, b, h, i in ((11.0, 2.5, 1.9, 5.5, 1.5, 1), (0, 11.2, 8, 2.0, 1.6, 2), (6.8, -9.6, 3.6, 1.8, 1.1, 3), (-10.6, 6, 1.6, 4.0, 1.3, 4)): drift((x, y, -.1), a, b, h, i, 14, 4, -.8, .15)
class K2:
    """рисунок диска: плоскость XY заготовки становится XZ"""
    def __init__(s, k): s.k = k; s.L = k.L[:, [0, 2, 1]]; s.N = k.N
    def over(s, c, a=1.0): s.k.over(c, a)
def shing2(k): x, y = k.L[:, 0], k.L[:, 1]; v = x / 1.2 + 20; i = np.floor(v); f = v - i; u = (y / 1.1 + .5 * (i % 2) + 20) % 1; k.shadow(sm(.3, 0, f) * .6); k.over(GAP, sm(.09, .03, np.minimum(u, 1 - u)) * .7); k.shadow(pl._hh(i * 3 + np.floor(y / 1.1 + .5 * (i % 2)) * 7) * .35)

def BurntTower():
    item("BurntTower", 2048, note="Обгоревшая колокольня"); q = random.Random(6); M = Tm((-13.2, -5.6, 0), (R(3), R(-5), 0))
    with fr(M=M):
        for sx in (-1, 1):
            for sy in (-1, 1): bar((sx * 3, sy * 3, -1), (sx * 2.75, sy * 2.75, 24), .85, .85, CHARL, seq(boards(9, 2, 0, joint=0), scorch(4, 22, 7)))
        for i in range(8):
            for s, r in ((-1, 0), (1, 0), (-1, PI2), (1, PI2)):
                if (i, s, r) in ((3, -1, 0), (6, 1, PI2), (5, -1, PI2), (7, -1, 0), (2, 1, 0)): continue
                bx(C(226, 206, 184), (5.7, .4, 1.78), (s * 2.95 if r else 0, 0 if r else s * 2.95, 1.2 + i * 1.9), (0, q.uniform(-.02, .02) if not r else 0, r), .07, seq(boards(.92, 0, 2, .03, 5.0), scorch(3 + i * .3, 13, 7)), dens=.9)
        for a, b in (((-2.9, -3.05, 4.9), (2.9, -3.05, 8.8)), ((-2.9, -3.05, 14.2), (2.9, -3.05, 16)), ((3.05, -2.9, 9.4), (3.05, 2.9, 12.8))): bar(a, b, .5, .3, CHARL, scorch(4, 16))
        with fr((0, -3.2, 5.8)): win((0, 0, 0), 1.7, 2.0, 0, CHARL, t=.5) if False else None
        for z in (16.6, 23.6): bx(CHARL, (7.3, 7.3, .7), (0, 0, z), r=.1, fn=seq(boards(1.2, 0, 1), scorch(12, 20, 3), top_snow(.8, .5)))
        for s in (-1, 1):
            for z in (18.6,): bar((-2.8, s * 2.8, z), (2.8, s * 2.8, z), .3, .3, CHAR, scorch(8, 17)); bar((s * 2.8, -2.8, z), (s * 2.8, 2.8, z), .3, .3, CHAR, scorch(8, 17)) if s > 0 else None
            for e in (-1, 1): bar((e * 2.7, s * 2.8, 21.2), (e * 1.0, s * 2.8, 23.2), .4, .35, CHAR, scorch(8, 17)); bar((s * 2.8, e * 2.7, 21.2), (s * 2.8, e * 1.0, 23.2), .4, .35, CHAR, scorch(8, 17))
        # шатёр: четыре ската, на одном дыра до стропил
        lv = [(5.6, 23.9), (4.4, 25.2), (3.3, 27.4), (2.2, 30.2), (1.05, 33.2), (.12, 36.2)]; cr = lambda r, j: V((r * math.cos(PI / 4 + PI2 * j), r * math.sin(PI / 4 + PI2 * j), 0))
        for j in range(4):
            bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []
            for r, z in lv: a, b = cr(r, j), cr(r, j + 1); g.append([bm.verts.new(a.lerp(b, u) + V((0, 0, z))) for u in (0, .33, .66, 1)])
            for m in range(5):
                for i in range(3):
                    if j == 3 and (m, i) in ((1, 1), (2, 1), (2, 2), (1, 2)) or j == 0 and (m, i) in ((3, 1), (0, 0)): continue
                    f = bm.faces.new((g[m][i], g[m][i + 1], g[m + 1][i + 1], g[m + 1][i])); [l.__setitem__(W, (36 - l.vert.co.z, ((l.vert.co - (g[0][0].co + g[0][3].co) / 2).dot((g[0][3].co - g[0][0].co).normalized())), 0)) for l in f.loops]
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.28); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            add(C(152, 86, 78), bm, kind="matte", fn=seq(shingles(1.2, 1.1), scorch(26, 36, 9), lambda k: k.over(SNOWC, sm(.28, .42, fbm(k.P, .3, 5) + .12) * (k.N[:, 2] > .1))))
            lath(CHAR, [cr(r + .12, j) + V((0, 0, z + .1)) for r, z in lv], .24, 6, 1, scorch(24, 34)); bar(cr(4.9, j + .5) * .72 + V((0, 0, 24.4)), (0, 0, 35.4), .3, .3, CHAR, scorch(8, 17))
        rod((0, 0, 35.6), (0, 0, 39.4), .17, IRON, 7); bar((-2.3, 0, 38), (2.1, 0, 38), .16, .16, IRON, iron_fn, kind="matte"); add(GOLD, prism([(1.9, -.65), (3.4, 0), (1.9, .65)], .2, .03), (0, 0, 38), kind="candy"); add(GOLD, prism([(-1.4, 0), (-2.8, .8), (-2.4, 0), (-2.8, -.8)], .2, .03), (0, 0, 38), kind="candy"); add(GOLD, ball(.35, 8, 6), (0, 0, 39.5), kind="candy")
        add(BRASS, lathe([(1.35, .2), (1.6, 0), (1.75, .08), (1.4, .9), (1.12, 2.1), (.75, 2.75), (.2, 2.9), (0, 2.9)], 18), (0, 0, 19.0), (0, R(6), 0), kind="candy", fn=lambda k: (k.shadow(np.maximum(line(k.L[:, 2] - .5, .12), line(k.L[:, 2] - 1.9, .1)) * .6), k.over(CHAR, sm(.1, .5, fbm(k.P, .8, 4)) * .6))); add(shade(BRASS), lathe([(.9, 2.2), (1.35, .2)], 16), (0, 0, 19.0), kind="matte"); add(IRON, ball(.35, 8, 6), (0, 0, 18.8), kind="matte"); rod((0, 0, 19), (0, 0, 21.4), .1); bar((-2.9, 0, 22.3), (2.9, 0, 22.3), .55, .5, CHARL, scorch(12, 20)); rope((.1, 0, 18.6), (.5, .4, 9.5), .09, .2)
        quilt(-3.5, 3.5, -3.5, 3.5, 16.95, .5, 4, None, 1.8)
    sol(M, 0, 0, 11.6, 6.4, 6.4, 25); sol(M, 0, 0, 28, 4, 4, 9)
    for x, y, a, b, h, i in ((-13.4, -10.0, 4.4, 1.9, 1.5, 1), (-17.4, -5, 1.8, 4.0, 1.4, 2), (-13.4, -1.4, 3.4, 1.4, 1.2, 3)): drift((x, y, -.1), a, b, h, i, 14, 4, -.8, .15)
    for i, (x, y, a, L) in enumerate(((-9.6, -12.0, .5, 5.0), (-18.6, -10.4, 1.9, 4.4), (-7.4, -11.4, 2.6, 3.4))): log((x, y, .35), (x + L * math.cos(a), y + L * math.sin(a), .5 + .2 * i), .38, CHAR, 7, seq(scorch(-4, 2), top_snow(.6, .8)))
    # обгоревшие стволы вокруг
    for i, (x, y, h) in enumerate(((13.5, 9.5, 13), (17.5, -2.0, 9), (-20.5, 6.5, 14), (-16.0, 12.5, 8.5))):
        lath(CHAR, [(x, y, -.5), (x + .2, y, h * .35), (x - .1, y + .2, h * .7), (x + .3, y, h)], lambda t, h=h: .62 * h / 11 * (1 - .75 * t), 8, 3, seq(scorch(-6, 3), lambda k: k.over(SNOWC, sm(.45, .65, k.N[:, 0] * -.8 + .3 * fbm(k.P, .7, 4)) * .9))); solid(x, y, h / 2, 1.2, 1.2, h)
        for j in range(4): z = h * (.4 + .14 * j); a = j * 2.2 + i; L = h * .16; lath(CHAR, [(x, y, z), (x + L * .6 * math.cos(a), y + L * .6 * math.sin(a), z + L * .25), (x + L * math.cos(a), y + L * math.sin(a), z + L * .7)], lambda t, h=h: .2 * h / 11 * (1 - .7 * t), 6, 2, seq(scorch(-6, 3), top_snow(.45, 1.0)), dens=.7)
        drift((x, y - .3, -.1), 2.0, 1.6, .8, i, 11, 3, -.8, .1)

# ================================================================ ловушки
def trap(name, note, shut):
    item(name, 512, note=note, smooth=40); met = seq(iron_fn, rusty(RUST, .55, 1.1)); t = R(64) if shut else R(16); rr = 2.5
    add(SNOWC, lathe([(1.05, -.3), (1, .0), (.75, .12), (0, .15)], 16, lambda a, i: 1 + .08 * math.sin(a * 2 * PI * 3) + .05 * math.sin(a * 2 * PI * 7)), scale=(3.6, 3.1, 1), kind="cream0", fn=snow, dens=.6)
    for s, r in ((5.4, 0), (4.6, PI2)): bx(IRON, (s, .55, .22), (0, 0, .22), (0, 0, r), .05, met, "matte")
    def pan(k): r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(C(214, 62, 54), sm(.78, .72, r)); k.over(CREAM, line(r - .5, .12)); rusty(RUST, .36, 1.4)(k)
    add(IRON, lathe([(0, 0), (.95, 0), (1.05, .1), (.95, .22), (0, .24)], 14), (0, 0, .32 if not shut else .26), kind="matte", fn=pan, dens=1.4)
    for s in (-1, 1):
        pt = lambda a, r: V((r * math.cos(a), s * r * math.sin(a) * math.cos(t), .38 + r * math.sin(a) * math.sin(t))); A_ = [PI * i / 12 for i in range(13)]; up = V((0, -s * math.sin(t), math.cos(t))) if not shut else V((0, -s, .22)).normalized()
        sec = []
        for a in A_: o = (pt(a, rr) - V((0, 0, .38))).normalized(); c = pt(a, rr); sec.append([c + o * u + up * v for u, v in ((-.16, -.14), (.2, -.14), (.2, .14), (-.16, .14))])
        add(C(150, 112, 104), loft(sec, .04), kind="matte", fn=met, dens=1.3)
        for i in range(1, 12): b = pt(PI * i / 12, rr + .02) + up * .1; add(STEEL, lathe([(0, -.08), (.27, -.08), (.21, .3), (.02, (.95 if i % 2 else .72) * (1.25 if shut and (i + (s > 0)) % 2 else 1))], 6), b, aim(up), kind="candy", fn=lambda k: k.over(RUST, sm(.35, .05, k.L[:, 2]) * .7), dens=1.1)
        lath(IRON, [(s * 2.3, -.35, .3), (s * 3.3, -.42, .75 if shut else .5), (s * 3.75, 0, .8 if shut else .55), (s * 3.3, .42, .75 if shut else .5), (s * 2.3, .35, .3)], .15, 7, 3, met, "matte"); add(IRON, lathe([(0, 0), (.3, 0), (.34, .12), (.2, .26), (0, .28)], 8), (s * 2.55, 0, .35), kind="matte", fn=met)
    for i in range(7): add(IRON, torus(.24, .075, 10, 5), (3.95 + i * .33, .1 + .13 * i, .2 + (.05 if i % 2 else 0)), (PI2 if i % 2 else .15, 0, .35), (1.25, 1, 1), kind="matte", fn=met, dens=.8)
    log((6.35, 1.15, -.6), (6.5, 1.2, 1.5), .17, WOODD, 7); add(RED, loft([[(6.45 + x, 1.2 + .1 * math.sin(x * 5), z) for z in (1.4 - x * .15, .95 + x * .05)] + [(6.45 + x, 1.26 + .1 * math.sin(x * 5), z) for z in (.95 + x * .05, 1.4 - x * .15)] for x in (0, .3, .6, .9)]), kind="felt")
def BearTrap(): trap("BearTrap", "Капкан", False)
def BearTrapShut(): trap("BearTrapShut", "Капкан захлопнулся", True)
def FirePile():
    item("FirePile", 512, note="Горящие головни"); q = random.Random(3)
    def ash(k): k.over(C(150, 140, 152), sm(.0, .4, fbm(k.P, .7, 4)) * .7); r = np.hypot(k.P[:, 0] / 4.9, k.P[:, 1] / 2.6); k.over(SNOWB, sm(.82, .98, r + .12 * fbm(k.P, .9, 6))); g = sm(.55, .1, r); e = vor(k.P, .8, 4)[0]; k.over(C(255, 120, 50), g * sm(.12, .02, e) * .9); k.over(C(255, 206, 110), g * sm(.05, .0, e) * .8)
    add(C(72, 60, 76), lathe([(1.04, -.3), (1, .02), (.6, .2), (0, .3)], 18, lambda a, i: 1 + .07 * math.sin(a * 2 * PI * 4) + .04 * math.sin(a * 2 * PI * 7)), scale=(4.7, 2.5, 1), kind="matte", fn=ash, dens=.8)
    def em(k):
        round_fn()(k); k.over(CHAR, .55); e, h, _ = vor(k.L * [1, 1, .6], .62, 4); d = np.hypot(k.P[:, 0] / 3.2, k.P[:, 1] / 1.6); g = sm(1.2, .3, d); k.over(shade(CHAR), sm(.09, .03, e) * .8); k.over(C(255, 116, 44), sm(.13, .03, e) * g); k.over(C(255, 214, 120), sm(.06, .0, e) * g); k.over(C(178, 170, 180), sm(.45, .7, k.N[:, 2] + .5 * fbm(k.P, 1.2, 8)) * .5 * (1 - g))
    for a, b, r in (((-4.3, -.9, .45), (3.6, .5, .75), .58), ((-3.3, 1.1, .5), (3.9, -1.0, 1.0), .52), ((-1.9, -1.9, .4), (1.1, 1.9, 1.35), .44), ((-2.9, 1.7, .4), (-.3, -1.5, 1.45), .4), ((3.4, 1.7, .35), (.6, -.4, 1.3), .36)): log(a, b, r, WOODD, 9, em, 1.1, "matte")
    for i in range(9): a = i * 2.4; G(chunk(.36 + .1 * (i % 3), i, 9, 0, .6), (2.5 * math.sqrt((i + .5) / 9) * math.cos(a), 1.2 * math.sqrt((i + .5) / 9) * math.sin(a), .42 + .16 * (i % 2)), tag="Ember")
def IceHole():
    item("IceHole", 1024, note="Полынья", smooth=30); q = random.Random(2)
    def wat(k):
        r = np.hypot(k.P[:, 0], k.P[:, 1]) / 7.4; n = fbm(k.P, .35, 4); k.over(C(28, 62, 140), sm(1.0, .4, r + .12 * n)); k.over(C(18, 40, 104), sm(.55, .1, r + .15 * n)); k.over(C(96, 170, 226), sm(.86, .98, r + .06 * noise(k.P, 1.1, 5))); w = np.sin(r * 26 + 3 * n); k.over(C(120, 190, 238), sm(.9, .99, w) * sm(.95, .4, r) * .45 * (noise(k.P, .6, 9) > -.1))
    add(C(40, 88, 170), lathe([(7.5, 0), (0, .02)], 24), (0, 0, .1), kind="matte0", fn=wat, dens=.9)
    a = 0.0; i = 0
    while a < 2 * PI - .2:
        w = q.uniform(1.3, 2.5); da = w / 7.9; a += da; m = 6; l = q.uniform(1.0, 1.7); R_ = [q.uniform(.8, 1.18) for _ in range(m)]; f = lambda s, z: [(w * s * R_[j] * math.cos(2 * PI * j / m + .5), l * s * R_[j] * math.sin(2 * PI * j / m + .5), z) for j in range(m)]; h = q.uniform(.5, 1.05); o = q.uniform(-.2, .5)
        bm = loft([f(.92, -h * .8), f(1, 0), f(.94, h * .4)]); bm.transform(Tm(((7.8 + o) * math.cos(a), (7.8 + o) * math.sin(a), .2), (q.uniform(-.38, .06), q.uniform(-.2, .2), a + PI2 + q.uniform(-.25, .25)))); add(ICE1, bm, kind="candy0", fn=seq(icefn(1.8, 2), lambda k: (k.over(SNOWB, sm(-.1, .05, fbm(k.P, .55, 6)) * (k.N[:, 2] > .6)), k.over(SNOWC, sm(.0, .2, fbm(k.P, .55, 6)) * (k.N[:, 2] > .6))))); a += da * .82; i += 1
    for i in range(9): a = 2 * PI * i / 9 + .3; drift((9.1 * math.cos(a), 9.1 * math.sin(a), -.05), 1.5, 1.0, .4, i, 10, 3, -.4, .1, a + PI2) if i % 3 else ice((.8, .7, .6), (8.9 * math.cos(a), 8.9 * math.sin(a), .1), (.2, .1, i), i, 12, .15, 1.2, False)
    for x, y, r_, a in ((-2.5, 1.5, 1.8, 0), (2.7, -1.9, 1.5, 1), (1.7, 3.5, 1.1, 2), (-3.0, -3.2, .9, 3)):
        m = 7; R_ = [q.uniform(.8, 1.12) for _ in range(m)]; f = lambda s, z: [(r_ * s * R_[j] * math.cos(2 * PI * j / m), r_ * s * R_[j] * math.sin(2 * PI * j / m), z) for j in range(m)]; add(ICE1, loft([f(.96, -.1), f(1, .12), f(.9, .26)]), (x, y, .12), (.03, -.03, a), kind="candy0", fn=lambda k: (icefn(1.5, 2)(k), k.over(SNOWC, sm(.0, .3, fbm(k.P, .8, 6)) * (k.N[:, 2] > .7))))
def RollLog():
    item("RollLog", 1024, note="Бревно, катится через дорогу"); wb = lambda a, i: 1 + .035 * math.sin(a * 2 * PI * 3 + i) + .02 * math.sin(a * 2 * PI * 7 - i)
    def brk(k):
        t = k.W[:, 1] * 2 * PI; z = k.L[:, 2]; u = np.stack([np.cos(t) * 5, np.sin(t) * 5, z * .32], 1); e, h, h2 = vor(u, 1.25, 4); k.shadow((h < .35) * .35); k.glow((h > .65) * .3); k.over(shade(shade(BARK)), sm(.2, .07, e) * .85); k.glow(sm(.2, .3, e) * sm(.45, .32, e) * .4)
        n = fbm(k.P, .5, 7); k.over(C(122, 166, 110), sm(.3, .5, n) * .7); k.over(SNOWB, sm(.28, .36, fbm(k.P, .42, 12))); k.over(SNOWC, sm(.36, .5, fbm(k.P, .42, 12))); m = sm(7.1, 7.4, np.abs(z)); k.over(WOODL, m * (noise(k.P, 1.6, 3) > -.1) * .8)
    add(BARK, lathe([(2.42, -8), (2.6, -7.7), (2.62, -4), (2.55, 0), (2.62, 4), (2.6, 7.7), (2.42, 8)], 20, wb), (0, 0, 0), (PI2, 0, 0), kind="wood", fn=brk)
    def cut(k): r = np.hypot(k.L[:, 0], k.L[:, 1]); a = np.arctan2(k.L[:, 1], k.L[:, 0]); n = .09 * fbm(k.L, .9, 3); k.over(WOODD, line((r * 1.9 + n * 6) % 1 - .5, .2) * .65); k.over(BARK, sm(2.18, 2.28, r)); k.over(WOODD, sm(.07, .02, np.abs(np.sin(a * 1.5 + 1)) * r) * (r > .5) * (r < 1.9) * .7); k.over(C(186, 110, 74), sm(.4, .3, r))
    for s in (-1, 1): add(WOODL, lathe([(0, 0), (1.2, 0), (2.44, -.02), (2.44, -.2)], 20, lambda a, i: wb(a, 0)), (0, s * 8.02, 0), (-s * PI2, 0, 0), kind="wood", fn=cut, dens=1.2)
    for a, y, L in ((.5, -4.4, 1.3), (2.4, .6, 1.0), (4.3, 4.6, 1.4), (5.5, -1.4, .9), (1.4, 5.6, .8)): d = V((math.cos(a), .25, math.sin(a))).normalized(); p = V((0, y, 0)); log(p + d * 2.0, p + d * (2.6 + L), .5, BARK, 9, round_fn(), .9)
def RollRock():
    item("RollRock", 1024, note="Валун, катится через дорогу", smooth=26); bm = chunk((4.75, 4.6, 4.65), 27, 38, .1, .7)
    def f(k): P = k.P.copy(); rkd(3.0, 9)(k); n = fbm(P, .22, 6); k.over(SNOWB, sm(.24, .30, n)); k.over(SNOWC, sm(.3, .42, n)); m = fbm(P, .25, 13); k.over(C(150, 210, 246), sm(.32, .4, m) * (n < .22) * .8); k.over(WHITE, line(m - .33, .03) * (n < .22) * .8)
    add(ROCK, bm, kind="rock0", fn=f)

ALL = {f.__name__: f for f in (Sawmill, SawmillYard, TrapperLodge, LodgeYard, FrozenShip, ShipRig, MineGate, MineRock, MountainTemple, TempleRoof, IcePalace, PalaceTowers, BurntHall, BurntTower, BearTrap, BearTrapShut, FirePile, IceHole, RollLog, RollRock)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
