"""Рисованные камни, валуны, скальные столбы, лёд, сугробы и лавина: то, что стоит у дороги в каждом биоме.
sh blender/roadside_all.sh blender/paint_stones.py ПАПКА ПАПКА_ЛОГОВ Модель ...
Низ у многих ниже нуля: модель утоплена в снег, чтобы на склоне не было щели. Размеры и точка опоры — как у прежних моделей."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import volcanokit as vk
from volcanokit import vor, chunk, loft, jag, warp
from paint_campkit import *
import paintkit as pk
from mathutils import noise as nz
ROCK, ROCK2, ROCK3 = C(132, 142, 176), C(116, 124, 160), C(152, 156, 184); SNOWC, SNOWB, SNOWD = C(240, 247, 255), C(206, 226, 246), C(172, 204, 238)
ICE1, ICED, DEEP = C(150, 206, 242), C(88, 152, 216), C(48, 92, 168)
def cool(c): return c * .46 + C(44, 48, 116) * .2
def rk(z=1.0, S=2.6, snow=.62, strata=0.0, moss=0.0):
    """камень: плиты с тёмными щелями и светлой кромкой, как у рисованной скалы на земле; сверху снег"""
    def f(k):
        P = k.P + np.stack([noise(k.P, .5 / S * 2, s) for s in (5, 6, 7)], 1) * S * .16; c = k.col.copy()
        e, h, h2 = vor(P * [1, 1, .8 if not strata else 1.6], S, 3); k.over(lite(c), (h > .6) * .30); k.over(cool(c), (h < .3) * .34); k.over(C(140, 124, 172), (h2 > .72) * .28); k.over(C(120, 158, 186), (h2 < .2) * .3)
        k.over(cool(c), sm(.1, .7, fbm(k.P, 1.1 / S, 6)) * .4); k.over(lite(c), sm(.1, .7, noise(k.P, (2.4 / S, 2.4 / S, .9 / S), 9)) * .2)
        if strata: q = np.sin(P[:, 2] * strata + 1.2 * noise(k.P, .18, 4)); k.over(cool(c), sm(.55, .95, q) * .5); k.over(lite(c), sm(-.6, -.95, q) * .35)
        w = min(.09, S * .024); br = sm(-.45, .1, noise(k.P, .55 / S, 12)); k.over(cool(cool(c)), sm(w * 2.4, w * .8, e) * .85 * br); k.over(lite(lite(c)), sm(w * 2.4, w * 3.2, e) * sm(w * 6, w * 4, e) * .55 * (k.N[:, 2] > -.2) * br)
        l = k.N @ np.array([-.45, -.5, .74]); k.over(lite(c), sm(.35, .95, l) * .35); k.over(cool(c), sm(.1, -.7, l) * .35)
        n = k.N[:, 2] + .34 * fbm(k.P, 1.5 / S, 8); k.over(cool(c), sm(snow - .12, snow, n) * .3); u = sm(snow, snow + .07, n); k.over(SNOWB, u); k.over(SNOWC, u * sm(snow + .1, snow + .3, n))
        b = sm(1.0 * z, -.4 * z, k.P[:, 2] - .8 * fbm(k.P, .6, 5)); k.over(SNOWB, b * .85)
    return f
def snow(k):
    """снег: намёты ветра голубыми дугами, искры"""
    k.over(SNOWB, sm(.92, .3, k.N[:, 2]) * .9); k.over(SNOWD, sm(.25, -.45, k.N[:, 2]) * .8); n = fbm(k.P, .32, 5); k.over(SNOWB, sm(0, .6, n) * .55)
    w = np.sin(k.P[:, 1] * 2.1 + k.P[:, 2] * 1.2 + 2.6 * noise(k.P, .3, 8)); k.over(SNOWD, sm(.80, .97, w) * .7 * sm(.05, .5, n + .3)); k.over(WHITE, sm(-.8, -.97, w) * .5)
    d, h = dots(k, 1.4, .04, 6, 0, .5); k.over(WHITE, sm(.05, -.03, d) * .9)
def cap(bm, h=.6, lo=.55, out=.12, seed=1, floor=.6, long_=0):
    """пухлая снежная шапка по верхним граням камня bm (в осях модели)"""
    s = bm.copy(); s.normal_update(); bmesh.ops.delete(s, geom=[f for f in s.faces if f.normal.z < lo or f.calc_center_median().z < floor], context='FACES')
    if not s.faces: s.free(); return
    for l in list(s.verts.layers.float_vector.values()): s.verts.layers.float_vector.remove(l)
    bmesh.ops.remove_doubles(s, verts=s.verts, dist=.02); bmesh.ops.triangulate(s, faces=s.faces); long = [e for e in s.edges if e.calc_length() > max(h * 1.9, long_)]
    if long: bmesh.ops.subdivide_edges(s, edges=long, cuts=1); bmesh.ops.triangulate(s, faces=s.faces)
    edge = [e for e in s.edges if len(e.link_faces) == 1]; B = {v for e in edge for v in e.verts}; bp = [v.co.copy() for v in B]; s.normal_update(); nb = {v: v.normal.copy() for v in B}
    for v in s.verts:
        if v in B: continue
        d = min((v.co - p).length for p in bp); v.co.z += h * min(1, d / (h * 1.5)) ** .5 * (1 + .25 * nz.noise(v.co * .5))
    ring = {v: [e.other_vert(v) for e in v.link_edges if len(e.link_faces) == 1] for v in B}                 # край сглаживается: без острых зубцов
    for _ in range(3):
        new = {v: v.co * .5 + sum((o.co for o in ring[v]), Vector()) / len(ring[v]) * .5 for v in B}
        for v, p in new.items(): v.co = p
    mid = bmesh.ops.extrude_edge_only(s, edges=edge); mv = [g for g in mid["geom"] if isinstance(g, bmesh.types.BMVert)]; me_ = [g for g in mid["geom"] if isinstance(g, bmesh.types.BMEdge)]
    low = [g for g in bmesh.ops.extrude_edge_only(s, edges=me_)["geom"] if isinstance(g, bmesh.types.BMVert)]; cc = sum(bp, Vector()) / len(bp)
    for v in B: v.co.z += h * .55
    for v in mv: q = Vector((v.co.x - cc.x, v.co.y - cc.y, 0)); v.co += q.normalized() * h * .22 if q.length > .1 else Vector(); v.co.z += h * .2
    for v in low: v.co.z -= h * .22
    bmesh.ops.recalc_face_normals(s, faces=s.faces)
    if sum(f.normal.z * f.calc_area() for f in s.faces) < 0: bmesh.ops.reverse_faces(s, faces=s.faces)
    add(SNOWC, s, kind="cream0", fn=snow, dens=.8)
def stone(size, at, rot=(0, 0, 0), seed=1, n=22, col=ROCK, S=None, h=.6, bev=.09, flat=.35, snowlo=.62, capped=True, z=1.0):
    bm = chunk(size, seed, n, bev, flat); bm.transform(Matrix.Translation(Vector(at)) @ Euler(rot).to_matrix().to_4x4()); c = bm.copy(); add(col, bm, kind="rock0", fn=rk(z, S or min(size) * .62, snowlo))
    if capped: cap(c, h, floor=at[2] * .3 + .4)
    c.free()
def drift(c, rx, ry, h, seed=1, nu=16, nv=7, low=-1.2, lean=.35, a=0.0):
    """сугроб: гребень сдвинут по ветру, один склон круче"""
    q = random.Random(seed); bm = bmesh.new(); w = [q.uniform(.86, 1.12) for _ in range(nu)]; g = []
    for j in range(nv + 1):
        t = j / nv; row = []
        for i in range(nu):
            p = 2 * PI * i / nu; r = (1 - t) * w[i]; x, y = math.cos(p) * r, math.sin(p) * r; z = h * (1 - (1 - t) ** 2.0) ** 1.15 if j else 0; z *= 1 + .16 * math.sin(x * 4 + seed); y += lean * (z / h) ** 1.4 * .55; row.append(bm.verts.new((x * rx, y * ry, z if j else 0)))
        g.append(row)
    sk = [bm.verts.new((v.co.x * 1.05, v.co.y * 1.05, low)) for v in g[0]]
    for i in range(nu): bm.faces.new((sk[i], sk[(i + 1) % nu], g[0][(i + 1) % nu], g[0][i]))
    for j in range(nv):
        for i in range(nu): bm.faces.new((g[j][i], g[j][(i + 1) % nu], g[j + 1][(i + 1) % nu], g[j + 1][i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.01); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(SNOWC, bm, c, (0, 0, a), kind="cream0", fn=snow, dens=.8)
def foot(pts, seed=1):
    for i, (x, y, r, h) in enumerate(pts): drift((x, y, -.1), r, r * .8, h, seed + i, 11, 4, -1.6, .2, i * 1.3)

# ---------------------------------------------------------------- камни
def StoneA(): item("StoneA", 1024, note="Камень", smooth=26); stone((4.6, 3.9, 4.0), (-.6, .2, .6), (.1, -.12, .3), 3, 24, h=.7); stone((2.2, 1.9, 1.7), (3.6, -1.9, .1), (0, .2, 1), 9, 16, ROCK3, h=.4); foot([(-4.2, -2.4, 2.6, 1.0), (3.4, 2.6, 2.7, 1.1)], 4)
def StoneB(): item("StoneB", 1024, note="Плоский камень", smooth=28); stone((5.6, 4.6, 3.0), (-.8, .3, .8), (.16, .1, .5), 12, 24, ROCK2, h=.75); stone((2.9, 2.5, 2.1), (4.0, -2.6, .3), (0, -.2, .4), 5, 18, ROCK, h=.5); foot([(-4.8, -3.0, 2.9, 1.1), (3.2, 3.8, 3.0, 1.2)], 9)
def StoneC(): item("StoneC", 1024, note="Стоячий камень", smooth=28); stone((3.3, 2.9, 7.0), (-.4, .2, 2.8), (.10, .16, .4), 7, 26, h=.7, S=2.6, z=1.6); stone((2.3, 2.0, 2.6), (2.7, -1.7, .7), (.2, -.2, 1.4), 15, 18, ROCK3, h=.45); foot([(-3.0, -2.2, 2.3, 1.0), (1.9, 2.9, 2.3, .9)], 14)
def StoneD(): item("StoneD", 1024, note="Валун в снегу", smooth=28); stone((4.6, 4.1, 2.5), (.2, 0, 0), (-.08, .1, 1.1), 21, 22, ROCK3, h=.8); drift((-1.2, 2.2, -.1), 4.6, 3.2, 1.5, 6, 14, 5); foot([(3.8, -2.6, 2.4, .8)], 5)
def StoneE():
    item("StoneE", 1024, note="Скала", smooth=28); stone((7.0, 6.2, 8.6), (-1.4, .8, 1.6), (.08, -.14, .7), 31, 30, h=1.0, S=3.6, z=1.8); stone((5.0, 4.2, 5.2), (5.0, -2.6, .8), (-.1, .22, .2), 17, 24, ROCK2, h=.8, S=3.2, z=1.6); stone((3.2, 2.8, 2.6), (-5.4, -5.0, .3), (.1, 0, 2), 8, 18, ROCK3, h=.55); foot([(-1.2, -6.6, 4.0, 1.4), (4.4, 5.0, 4.2, 1.6), (8.0, 1.0, 2.6, 1.0)], 21)
def StoneF(): item("StoneF", 1024, note="Три камня", smooth=28); stone((3.4, 3.0, 3.7), (-2.2, .8, .5), (.1, .1, .2), 41, 22, h=.6); stone((2.9, 2.6, 2.3), (2.6, 1.4, .3), (0, -.1, 1), 43, 20, ROCK2, h=.55); stone((2.0, 1.7, 1.5), (.9, -2.9, .1), (.1, 0, 2), 47, 16, ROCK3, h=.4); foot([(-3.6, -2.4, 2.3, .8), (3.8, -1.6, 2.2, .8)], 30)
def BoulderA(): item("BoulderA", 1024, note="Валун", smooth=28); stone((4.5, 4.2, 3.4), (0, 0, 2.7), (.05, .08, .2), 52, 26, flat=.6, h=.55, bev=.11, z=.4)
def BoulderB(): item("BoulderB", 1024, note="Лежачий валун", smooth=28); stone((3.7, 4.8, 2.3), (0, -.4, 1.7), (.06, -.08, .1), 55, 24, ROCK2, flat=.6, h=.5, bev=.11, z=.4)
def BoulderC(): item("BoulderC", 1024, note="Большой валун", smooth=28); stone((5.6, 5.0, 5.5), (0, 0, 4.4), (-.06, .1, .8), 58, 30, ROCK, flat=.6, h=.8, bev=.10, z=.5, S=3.2)
def PassBoulderA(): item("PassBoulderA", 1024, note="Валун перевала", smooth=28); stone((7.4, 6.6, 5.4), (-.3, .2, 3.4), (.07, -.08, .4), 63, 30, h=.9, S=3.6, z=.8); stone((2.6, 2.4, 2.2), (5.5, -4.6, 1.1), (0, .2, 1), 66, 18, ROCK3, h=.45)
def PassBoulderB(): item("PassBoulderB", 1024, note="Валун перевала", smooth=28); stone((5.7, 5.2, 4.3), (0, .2, 2.7), (-.08, .1, 1.2), 69, 28, ROCK2, h=.75, S=3.2, z=.7); stone((1.9, 1.7, 1.5), (-4.2, -3.6, .8), (0, 0, .5), 71, 16, ROCK3, h=.35)
def RocksSnow():
    item("RocksSnow", 512, note="Камешки в снегу", smooth=28)
    for i, (x, y, r) in enumerate(((-1.6, .4, 1.25), (.7, 1.0, .95), (1.5, -.9, 1.15), (-.4, -1.3, .75), (2.6, .5, .6))): stone((r * 1.1, r, r * 1.05), (x, y, r * .35), (.1 * i, .1, i), 80 + i, 16, (ROCK, ROCK3, ROCK2)[i % 3], h=.24, S=1.1, z=.3)
    drift((0, .1, -.1), 3.1, 2.4, .42, 3, 14, 3, -.6, .1)

# ---------------------------------------------------------------- скальные столбы
def pillar(name, H, R, seed, lean=(0, 0), waist=.6, n=11, layers=9, rubble=3, S=5.0):
    item(name, 1024, note="Скальный столб", smooth=28); q = random.Random(seed); ph = [q.uniform(.84, 1.16) for _ in range(n)]; zs = [-1.6]; z = 0.0; secs = []; led = []
    hs = [q.uniform(.6, 1.6) for _ in range(layers)]; s = sum(hs); hs = [h * H * .955 / s for h in hs]
    def r_at(t): return R * (1.08 - .5 * sm(0, .28, np.float32(t)) * (1 - waist) * 2 + .12 * sm(.62, .85, np.float32(t)) - .34 * sm(.86, 1, np.float32(t)))
    def ring(z, r, j, e=.05): c = z / H; return [((r * ph[i] * (1 + .13 * math.sin(i * 2.3 + j * 1.9 + seed)) + q.uniform(-e, e) * R) * math.cos(2 * PI * i / n + j * .10) + lean[0] * c * c * H, (r * ph[i] * (1 + .13 * math.sin(i * 2.3 + j * 1.9 + seed)) + q.uniform(-e, e) * R) * math.sin(2 * PI * i / n + j * .10) + lean[1] * c * c * H, z + q.uniform(-1, 1) * .022 * H * (0 < z < H * .97)) for i in range(n)]
    secs.append(ring(-1.6, r_at(0) * 1.12, 0)); z = 0
    for j, h in enumerate(hs):
        k = q.uniform(1.0, 1.16) if j % 2 else q.uniform(.78, .92); r = r_at((z + h / 2) / H) * k; g = min(.16 * h, .75); secs += [ring(z + g * .3, r * .93, j), ring(z + g * 1.6, r, j), ring(z + h - g * 1.5, r * .985, j), ring(z + h - g * .2, r * .90, j)]; z += h
    bm = loft(secs); top = bm.copy(); add(ROCK, bm, kind="rock0", fn=rk(2.2, S, .60, 1.1)); cap(top, .75, .72, .22, seed, H * .05, 3.4); top.free()
    for i in range(rubble): a = i * 2.2 + seed; d = R * 1.18; r = R * q.uniform(.26, .42); stone((r * 1.1, r, r * .95), (d * math.cos(a), d * math.sin(a), r * .35), (.1, .2, a), seed * 3 + i, 16, (ROCK2, ROCK3)[i % 2], h=.4, S=1.9, capped=False, snowlo=.5)
    foot([(R * 1.05 * math.cos(a), R * 1.05 * math.sin(a), R * .5, 1.1) for a in (seed + 1.1, seed + 3.3, seed + 5.4)], seed)
def PillarA(): pillar("PillarA", 30, 5.4, 4, (.03, 0), .80, 10, 5)
def PillarB(): pillar("PillarB", 40, 6.4, 8, (-.02, .02), .78, 11, 6)
def PillarC(): pillar("PillarC", 21.6, 7.6, 15, (.02, -.02), .76, 12, 5, 4, 4.4)
def PillarD(): pillar("PillarD", 35, 4.4, 22, (.05, .02), .82, 9, 6, 2)

# ---------------------------------------------------------------- лёд
def icefn(S=2.4, snow=.7):
    def f(k):
        z = k.P[:, 2]; k.over(ICED, sm(2.2 * S, 0, z) * .5); k.over(DEEP, sm(.9 * S, -.4, z) * .45); lay = np.sin(k.L @ np.array([.7, .3, 1.6]) * 2.4 / S + 1.4 * noise(k.P, .4 / S, 4)); k.over(lite(ICE1), sm(.5, .85, lay) * .5); k.over(ICED, sm(-.55, -.9, lay) * .45)
        e, h, h2 = vor(k.P * [1, 1, .7], S, 5); k.over(ICE1, (h > .6) * .35); k.over(ICED, (h < .28) * .35); k.over(C(150, 170, 240), (h2 > .75) * .25); k.over(C(236, 250, 255), sm(.09 * S, .02 * S, e) * .6); k.over(DEEP, sm(.018 * S, .004 * S, e) * .4)
        d, h = dots(k, S * .6, .12, 9, 0, .45); k.over(WHITE, sm(.05, -.05, np.abs(d + .05 * S) - .02 * S) * .35)
        n = k.N[:, 2] + .3 * fbm(k.P, 1.3 / S, 8); u = sm(snow, snow + .08, n); k.over(SNOWB, u); k.over(SNOWC, u * sm(snow + .12, snow + .3, n)); k.over(SNOWB, sm(.6, -.3, z - .5 * fbm(k.P, .7, 5)) * .8)
    return f
def ice(size, at, rot=(0, 0, 0), seed=1, n=16, h=.5, S=2.4, capped=True, bev=.07):
    bm = chunk(size, seed, n, bev, .6); bm.transform(Matrix.Translation(Vector(at)) @ Euler(rot).to_matrix().to_4x4()); c = bm.copy(); add(ICE1, bm, kind="candy0", fn=icefn(S))
    if capped: cap(c, h, .7, .1, seed, at[2] * .5)
    c.free()
def slabice(w, d, l, at, rot, seed, h=.45):
    """вздыбленная льдина: неровная плита"""
    q = random.Random(seed); m = 7; R = [q.uniform(.82, 1.12) for _ in range(m)]; f = lambda s, y: [(w * s * R[i] * math.cos(2 * PI * i / m), y, l * s * R[i] * math.sin(2 * PI * i / m)) for i in range(m)]
    bm = loft([f(.90, -d / 2), f(1, -d * .32), f(1, d * .32), f(.90, d / 2)]); bm.transform(Matrix.Translation(Vector(at)) @ Euler(rot).to_matrix().to_4x4()); c = bm.copy(); add(ICE1, bm, kind="candy0", fn=icefn(2.6, .75)); cap(c, h, .6, .1, seed, .8); c.free()
def IceBlockA(): item("IceBlockA", 512, note="Глыба льда", smooth=28); ice((3.2, 3.3, 2.3), (0, 0, 1.5), (.08, .1, .3), 5, 16, .5); ice((1.2, 1.1, .9), (2.4, -2.5, .5), (0, .2, 1), 8, 12, .25, 1.6); drift((-1.4, 1.8, -.1), 2.0, 1.6, .7, 4, 10, 3, -.5)
def IceBlockB(): item("IceBlockB", 512, note="Стоячая глыба льда", smooth=28); ice((1.9, 1.7, 3.6), (-.2, .2, 2.7), (.08, .1, .5), 12, 18, .35); ice((1.3, 1.2, 1.9), (1.3, -1.1, 1.0), (.1, .25, 1), 14, 14, .25, 1.8)
def PressureRidge():
    item("PressureRidge", 1024, note="Гряда торосов", smooth=28); q = random.Random(6)
    for i in range(11): x = -13.4 + i * 2.68; r = 1 - abs(x) / 21; slabice(q.uniform(1.9, 2.7), q.uniform(.8, 1.3), (2.1 + 1.5 * q.random()) * r + .6, (x, q.uniform(-1.0, 1.2), .3 + .8 * r), (q.uniform(-.6, .6), q.uniform(-.5, .5), q.uniform(-.7, .7)), 30 + i, .38)
    for i in range(6): x = -13 + i * 5.2; drift((x, (-1.9, 2.0)[i % 2], -.1), 3.0, 1.6, .9, i + 3, 11, 3, -1.0, .1)

# ---------------------------------------------------------------- сугробы и лавина
def dune(name, L, D, h, seed, y0=0.0, flat=False, low=-1.0, size=512):
    """длинный намёт: гребень волной, по ветру полого, под гребнем круто"""
    item(name, size, note="Сугроб"); N = 20; S = []; q = random.Random(seed)
    for i in range(N + 1):
        t = -1 + 2 * i / N; x = t * L / 2; m = max(.03, 1 - abs(t) ** 2.6); hh = h * m * (1 + .13 * math.sin(t * 5 + seed) + .06 * math.sin(t * 11 + seed * 2)); w = D / 2 * (.35 + .65 * m ** .6); s = .22 * D * math.sin(t * 2.4 + seed) * .5; e = q.uniform(-.06, .06) * h
        if flat: P = [(-1, low), (-1, 0), (-.72, .30), (-.42, .62), (-.12, .92), (.12, 1.0), (.18, .9), (.2, low)]; S.append([(x, (a + .0) * w * 1.6 + y0 + (s * .3 if a < .1 else 0), z * hh + e * (0 < z < 1) if z > 0 else z) for a, z in P])
        else: P = [(-1, low), (-1, 0), (-.7, .22), (-.35, .58), (-.02, .93), (.16, 1.0), (.34, .84), (.52, .42), (.82, .1), (1, 0), (1, low)]; S.append([(x, a * w + y0 + s, z * hh + e * (0 < z < 1) if z > 0 else z) for a, z in P])
    add(SNOWC, loft(S), kind="cream0", fn=snow)
def DriftA(): dune("DriftA", 9, 7.2, 2.6, 2)
def DriftB(): dune("DriftB", 14.6, 8, 3.1, 5)
def DriftC(): dune("DriftC", 16.6, 11, 1.7, 9)
def SnowdriftLong(): dune("SnowdriftLong", 24, 8, 3.3, 12, low=-.4)
def DriftWall(): dune("DriftWall", 13.6, 7.0, 3.9, 7, -.6, True)
def clump(name, r, seed, size=256):
    item(name, size, note="Ком снега"); q = random.Random(seed); B = [((0, 0, r * .75), r * .74)] + [((r * .5 * math.cos(i * 1.25), r * .5 * math.sin(i * 1.25), r * (.75 + q.uniform(-.35, .35))), r * q.uniform(.34, .52)) for i in range(6)]
    add(SNOWC, blobs(B, r * .14, 260, 3), kind="cream0", fn=snow)
def SnowClumpS(): clump("SnowClumpS", 1.0, 3)
def SnowClumpM(): clump("SnowClumpM", 2.0, 5)
def SnowClumpL(): clump("SnowClumpL", 3.4, 8)
def AvalancheWall():
    item("AvalancheWall", 1024, note="Вал лавины"); q = random.Random(4); B = []
    for i in range(15): x = -27 + i * 3.86; B += [((x, q.uniform(-2, 4), 5 + q.uniform(-1, 1)), q.uniform(5.2, 6.6)), ((x + 1.5, q.uniform(-4, -1), 10.5 + q.uniform(-1.5, 1.5)), q.uniform(4.4, 6.4))]
    for i in range(16): B.append(((q.uniform(-28, 28), q.uniform(-9.5, -6), q.uniform(2, 15)), q.uniform(2.0, 3.6)))
    def f(k):
        snow(k); e, h, _ = vor(k.P + 1.5 * np.stack([noise(k.P, .2, s) for s in (2, 3, 4)], 1), 5.5, 4); k.over(SNOWD, sm(.9, .1, e) * .5); k.over(WHITE, sm(1.2, 2.2, e) * .6 * (k.N[:, 2] > -.1)); k.over(C(150, 184, 228), sm(-.1, -.7, k.N[:, 2]) * .6); k.over(C(164, 194, 234), sm(7, 0, k.P[:, 2]) * .4)
    add(SNOWC, blobs(B, .95, 2200, 4, 0), kind="cream0", fn=f)

ALL = {f.__name__: f for f in (StoneA, StoneB, StoneC, StoneD, StoneE, StoneF, BoulderA, BoulderB, BoulderC, PassBoulderA, PassBoulderB, RocksSnow, PillarA, PillarB, PillarC, PillarD, IceBlockA, IceBlockB, PressureRidge, DriftA, DriftB, DriftC, DriftWall, SnowdriftLong, SnowClumpS, SnowClumpM, SnowClumpL, AvalancheWall)}
def soften():
    """холодные тени вместо лиловых; без затемнения у нуля (низ утоплен в снег) и пол под самым низом"""
    ao = pk._ao; pt = pk.paint
    def f(*a):
        o = bpy.data.objects.get("floor"); m = bpy.context.view_layer.objects.active
        if o and m: o.location.z = min(v.co.z for v in m.data.vertices) - .02
        return ao(*a)
    pk._ao = f; pk.paint = lambda k, part, H: np.clip((pt(k, part, 1e9) - VIOLET * .056) / .877, 0, 1)
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 58, 140) * .2
    soften(); run(ALL)
