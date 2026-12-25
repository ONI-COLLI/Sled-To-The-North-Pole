# Подземелье у дороги, рисованный стиль. Набор — paintkit.py. Комнаты складывает по-новому DungeonGen (Studio).
# Запуск: blender --background --factory-startup --python blender/paint_dungeon.py -- Models/DungeonPainted [Модель,Модель]
# 1 единица = 1 stud, перёд -Y (к дороге). DgEntrance: земля z = 0, пол подземелья z = -19, выход внизу y = 14.
# Комнаты: пол z = 0, внутри |x|,|y| <= 14, проёмы 7 x 8.5 посередине всех стен, стена 1. Коридор: длина 12 вдоль Y. Шаг комнат 42.
import os, sys, random; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paintkit import *
from paintkit import _h
STONE = C(126, 134, 162); STONE2 = C(104, 110, 142); STONE3 = C(148, 150, 170); DARK = C(52, 50, 84); FROST = C(214, 236, 252); SNOW = C(244, 250, 255)
ICE = C(120, 196, 240); ICE2 = C(70, 142, 214); WOOD = C(150, 96, 58); WOOD2 = C(118, 72, 48); IRON = C(74, 78, 98); CLOTH = C(196, 168, 120); GOLD = C(236, 178, 74)
R = 14.0; HW = 3.5; AH = 8.5; FLOOR = -19.0
hh = lambda a, b, s=0: _h(np.stack([a, b, a * 0], 1), s)

# ---------------------------------------------------------------- рисунок
def bricks(k, u, v, bw=3.4, bh=1.75, seed=0, cols=(STONE, STONE2, STONE3), joint=.13):
    """кладка: каждый камень своего цвета, свет сверху, тень снизу"""
    u = u + .16 * noise(k.P, .7, 3); v = v + .12 * noise(k.P, .8, 5); r = np.floor(v / bh); x = u / bw + .5 * (r % 2) + .35 * hh(r, r * 0 + 3, seed); c = np.floor(x); fx = (x - c) * bw; fy = v - r * bh; h = hh(c, r, seed)
    two = hh(c, r, seed + 2) > .72; fx = np.where(two, fx % (bw / 2), fx); w = np.where(two, bw / 2, bw)
    dx = np.minimum(fx, w - fx); dy = np.minimum(fy, bh - fy); q = .32; e = np.where((dx < q) & (dy < q), q - np.hypot(q - dx, q - dy), np.minimum(dx, dy))
    k.over(pick(list(cols), h)); k.over(k.col * (1 + .10 * fbm(k.P, .9, 8))[:, None]); m = sm(joint, joint + .06, e)
    k.over(lite(k.col), sm(.42, .2, bh - fy) * m * .55); k.over(shade(k.col), sm(.5, .1, fy) * m * .55); k.over(DARK, 1 - m)
    d, _ = dots(k, 1.3, .13, 9, .12, .45); k.shadow(sm(.05, -.05, d) * m * .5)
def flags(k, s=4.0, seed=4, cols=(STONE2, STONE, C(114, 122, 150))):
    x, y = k.P[:, 0], k.P[:, 1]; bricks(k, x, y, s * 1.12, s * .86, seed, cols, .12)
def frost(k, amt=1.0, top=5.0, seed=6, col=FROST):
    """иней ползёт от пола и пятнами"""
    n = fbm(k.P, .24, seed); z = k.P[:, 2] - k.z0; m = sm(-.12, .12, n * 1.1 + (top - z) / 9 - .55) * amt; k.over(col, m * .82); k.over(WHITE, sm(.45, .8, m) * sm(.1, .5, noise(k.P, .9, 2)) * .5)
def icy(k):
    a = noise(k.P, (.30, .30, .16), 2); k.over(ICE2, sm(.1, .6, a) * .7); k.over(lite(ICE), sm(.0, -.5, a) * .6); e = np.abs(noise(k.P, .42, 7)); k.over(WHITE, sm(.05, .0, e) * .7); k.over(ICE2 * .8, sm(.05, .09, e) * sm(.16, .1, e) * .4)
def wood(k, ax=0, s=1.0):
    g = [k.L[:, 0], k.L[:, 1], k.L[:, 2]]; f = [2.6 / s] * 3; f[ax] = .28 / s; a = noise(k.L, f, 4); k.over(shade(k.col), sm(.1, .5, a) * .6); k.over(lite(k.col), sm(-.2, -.6, a) * .45)
def at(z0, f):
    def g(k): k.z0 = z0; f(k)
    return g
def wallfn(ice=False):
    cols = (C(108, 142, 186), C(88, 120, 170), C(134, 164, 200)) if ice else (STONE, STONE2, STONE3)
    def f(k):
        n = np.abs(k.N); u = np.where(n[:, 0] > n[:, 1], k.P[:, 1], k.P[:, 0]); fl = k.N[:, 2] > .75
        bricks(k, u, k.P[:, 2] - k.z0, 3.4, 1.75, 1, cols); a = k.col.copy(); flags(k, 4, 4, cols if ice else (STONE2, STONE, C(114, 122, 150))); k.col = np.where(fl[:, None], k.col, a)
        frost(k, .95 if ice else .6, 7.5 if ice else 3.2)
        if ice: m = sm(.02, .16, fbm(k.P, .11, 9)); b = k.col.copy(); icy(k); k.col = mix(b, k.col, m)
    return f

# ---------------------------------------------------------------- формы
ARCH = [(-HW, 0), (-HW, 5.4)] + [(-HW * math.cos(PI * i / 8), 5.4 + 3.1 * math.sin(PI * i / 8)) for i in range(1, 8)] + [(HW, 5.4), (HW, 0)]
def faces(polys):
    """грани как есть (видны с одной стороны): список списков точек, обход против часовой со стороны взгляда"""
    bm = bmesh.new()
    for p in polys: bm.faces.new([bm.verts.new(q) for q in p])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); return bm
def archwall(x, z0, top, f, w=0):
    """стена с проёмом из четырёхугольников: x — полуширина, f(x, z) -> точка"""
    q = [[f(-x, z0), f(-HW, z0), f(-HW, top), f(-x, top)], [f(HW, z0), f(x, z0), f(x, top), f(HW, top)]]
    for a, b in zip(ARCH[1:-1], ARCH[2:-1]): q.append([f(a[0], z0 + a[1]), f(b[0], z0 + b[1]), f(b[0], top), f(a[0], top)])
    return q
def prism(poly, d, r=.12):
    bm = bmesh.new(); a = [bm.verts.new((x, -d / 2, z)) for x, z in poly]; b = [bm.verts.new((x, d / 2, z)) for x, z in poly]; n = len(poly); bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if r: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, offset_type='OFFSET', segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
    return bm
def rock(size, seed, n=18, bev=.08):
    q = random.Random(seed); bm = bmesh.new()
    for i in range(n):
        z = 1 - 2 * (i + .5) / n; a = i * 2.4 + q.uniform(-.4, .4); r = math.sqrt(1 - z * z); s = q.uniform(.82, 1.05); bm.verts.new((r * math.cos(a) * s * size[0], r * math.sin(a) * s * size[1], z * s * size[2]))
    o = bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.delete(bm, geom=list({g for g in o["geom_interior"] + o["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=.3, verts=bm.verts, edges=bm.edges); bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bev * min(size), offset_type='OFFSET', segments=1, profile=.5, affect='EDGES', clamp_overlap=True); return bm
def stonefn(k): d = fbm(k.P, .6, 4); k.over(lite(k.col), sm(.1, .5, d) * .4); k.over(shade(k.col), sm(-.1, -.5, d) * .4)
def snowtop(k, a=.45): k.over(SNOW, sm(a, a + .2, k.N[:, 2] + .2 * noise(k.P, .6, 2)))
def stone(c, bm, loc=(0, 0, 0), rot=(0, 0, 0), snow=False, **q):
    def f(k): stonefn(k); (snowtop(k) if snow else None)
    add(c, bm, loc, rot, kind="stone", fn=q.pop("fn", None) or f, **q)
def snow(balls, vox=.5, tris=500, floor=0.0, col=SNOW): add(col, blobs(balls, vox, tris, 8, floor), kind="cream", fn=lambda k: k.over(C(196, 222, 246), sm(.2, -.5, k.N[:, 2]) * .6))
def icicle(x, y, z, h, r, c=ICE): add(c, lathe([(0, -h), (r * .45, -h * .55), (r, 0), (0, .1)], 6), (x, y, z), fn=lambda k: k.over(WHITE, sm(.0, .8, k.L[:, 2] / h + 1) * .5), dens=.7)
def archtrim(y, out=1, col=STONE3, w=.95, d=.7, base=0.0):
    """каменный обвод проёма: отдельные клинья"""
    P = [(x * .982, z - .07 if z > 6 else z) for x, z in ARCH]; O = [(-HW - w, 0), (-HW - w, 5.4)] + [(-(HW + w) * math.cos(PI * i / 8), 5.4 + (3.1 + w) * math.sin(PI * i / 8)) for i in range(1, 8)] + [(HW + w, 5.4), (HW + w, 0)]; B = []
    for i in range(len(P) - 1):
        seg = 3 if i in (0, len(P) - 2) else 1
        for j in range(seg):
            l = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t); B.append([l(P[i], P[i + 1], j / seg), l(P[i], P[i + 1], (j + 1) / seg), l(O[i], O[i + 1], (j + 1) / seg), l(O[i], O[i + 1], j / seg)])
    return [([(x, z + base) for x, z in b], d) for b in B]

def shell(name, ice):
    """комната: видна только изнутри"""
    item(name, 2048, note="Комната подземелья, " + ("ледяная" if ice else "каменная")); H1, H2, T = 9.6, 12.2, 8.5; pol = []
    rot = lambda p, a: (p[0] * math.cos(a) - p[1] * math.sin(a), p[0] * math.sin(a) + p[1] * math.cos(a), p[2])
    for s in range(4):
        a = s * PI2; pol += archwall(R, 0, H1, lambda x, z: rot((x, R, z), a))          # стена y = +R, смотрит на -Y
        for p, q in zip(ARCH, ARCH[1:]): pol.append([rot(v, a) for v in ((p[0], R, p[1]), (p[0], R + 1, p[1]), (q[0], R + 1, q[1]), (q[0], R, q[1]))])
        pol.append([rot(v, a) for v in ((-R, R, H1), (R, R, H1), (T, T, H2), (-T, T, H2))]); pol.append([rot(v, a) for v in ((-HW, R, 0), (HW, R, 0), (HW, R + 1, 0), (-HW, R + 1, 0))])
    pol.append([(-R, -R, 0), (R, -R, 0), (R, R, 0), (-R, R, 0)]); pol.append([(-T, T, H2), (T, T, H2), (T, -T, H2), (-T, -T, H2)]); add(STONE, faces(pol), kind="stone", fn=at(0, wallfn(ice)), dens=1.0)
    q = random.Random(5 if ice else 2); c1 = C(116, 150, 194) if ice else STONE3; c2 = C(98, 130, 180) if ice else STONE
    for s in range(4):
        a = s * PI2
        for b, d in archtrim(0): stone(c1 * q.uniform(.92, 1.06), prism(b, d + q.uniform(0, .2), .1), rot((0, R, 0), a), (0, 0, a))
        for i in range(7): x = q.choice((-1, 1)) * q.uniform(6, 11.5); z = q.choice((1, 3, 4, 5)) * 1.75 - .87; stone(q.choice((c1, c2)), rbox(q.uniform(1.8, 3.2), .7 + .05 * i, 1.55 - .02 * i, .16), rot((x, R - .1, z), a), (0, 0, a))
        x = rot((R - 1.1, R - 1.1, 0), a)                                                                # угловой столб с рёбрами свода
        stone(c2, rbox(2.4, 2.4, 1.3, .2), (x[0], x[1], .6)); stone(c1, rbox(1.8, 1.8, 7.2, .25), (x[0], x[1], 4.6)); stone(c2, rbox(2.6, 2.6, 1.1, .3), (x[0], x[1], 8.6))
        g = rot((T, T, 0), a); add(c1, tube([(x[0], x[1], 9), (g[0], g[1], H2 - .1), (0, 0, H2 - .1)], .55, 6, 1), kind="stone", fn=stonefn, dens=.8)
        stone(c2, rbox(2 * R, .55, .7, .12), rot((0, R - .2, H1), a), (0, 0, a))
    stone(c1, lathe([(0, -.9), (1.0, -.7), (1.7, 0), (1.7, .6), (0, .6)], 8), (0, 0, H2 - .2))
    if ice:
        for i in range(26): x, y = q.uniform(-12, 12), q.uniform(-12, 12); icicle(x, y, H2 + .1 - max(0, max(abs(x), abs(y)) - T) * .47, q.uniform(1.2, 3.4), q.uniform(.25, .55))
        for s, (x, y) in enumerate(((-10.4, 10.2), (10.6, -10), (10.2, 10.6))):
            for i in range(4): h = q.uniform(2.6, 6.8); add(ICE, lathe([(.7, -.5), (.95, h * .5), (.6, h * .82), (0, h)], 6), (x + q.uniform(-1.4, 1.4), y + q.uniform(-1.4, 1.4), 0), (q.uniform(-.25, .25), q.uniform(-.25, .25), i), kind="candy", fn=icy)
        snow([((-10.5, -10.5, 0), (3.6, 3.4, 2.4)), ((-7.4, -11.6, 0), (2.4, 2, 1.3)), ((-11.8, -7.4, 0), (1.8, 2.4, 1.2))], .5, 420)
    else:
        for i in range(9): a = q.uniform(0, 6.28); d = q.uniform(11.4, 12.6); x, y = d * (1 if math.cos(a) > 0 else -1), q.uniform(5, 11) * q.choice((-1, 1)); s = q.uniform(.4, .95); stone(q.choice((c1, c2)), rock((s * 1.2, s, s * .8), i + 40, 14), (x, y, .3) if i % 2 else (y, x, .3), (0, 0, a))
        snow([((-11.4, 11.4, 0), (2.8, 2.8, 1.5)), ((-8.6, 12.2, 0), (2, 1.6, .9))], .45, 260)
def DgRoom(): shell("DgRoom", False)
def DgFrost(): shell("DgFrost", True)
def DgHall():
    item("DgHall", 1024, note="Коридор"); L = 6.0; pol = [[(p[0], -L, p[1]), (p[0], L, p[1]), (q[0], L, q[1]), (q[0], -L, q[1])] for p, q in zip(ARCH, ARCH[1:])]; pol.append([(-HW, -L, 0), (HW, -L, 0), (HW, L, 0), (-HW, L, 0)])
    def f(k):
        bricks(k, k.P[:, 1], np.where(k.P[:, 2] > 5.4, 5.4 + 3.4 * np.arctan2(k.P[:, 2] - 5.4, np.abs(k.P[:, 0]) + .01), k.P[:, 2]), 3.0, 1.7, 2); a = k.col.copy(); flags(k, 3.5, 6); k.col = np.where((k.N[:, 2] > .75)[:, None], k.col, a); frost(k, .6, 3)
    add(STONE, faces(pol), kind="stone", fn=at(0, f)); q = random.Random(8)
    for y in (-3, 3):
        for b, d in archtrim(0, w=.01): pass
        I = [(x * .9, z * .955 if z > .1 else 0) for x, z in ARCH]
        for i in range(len(ARCH) - 1): stone(STONE3 * q.uniform(.93, 1.05), prism([I[i], I[i + 1], ARCH[i + 1], ARCH[i]], 1.3, .08), (0, y, 0))
    for i in range(5): s = q.uniform(.25, .5); stone(STONE2, rock((s * 1.2, s, s * .8), i, 13), (q.choice((-1, 1)) * 2.6, q.uniform(-5, 5), .12), (0, 0, i))
def DgPlug():
    item("DgPlug", 1024, note="Заложенный проём"); q = random.Random(3); w = 1.75
    for r in range(5):
        x = -HW - .2 + (0 if r % 2 else -.9)
        while x < HW:
            b = q.uniform(1.6, 2.5); a, c = max(x, -HW - .2), min(x + b, HW + .2); x += b;
            if c - a > .5: stone(q.choice((STONE, STONE2, STONE3)), rbox(c - a - .06, 1.1, w - .06, .18), ((a + c) / 2, q.uniform(-.18, .18), r * w + w / 2), (0, q.uniform(-.02, .02), q.uniform(-.03, .03)), fn=lambda k: (stonefn(k), setattr(k, "z0", 0), frost(k, .6, 3)))
    add(DARK, faces([[(-HW - .1, .3, 0), (HW + .1, .3, 0), (HW + .1, .3, 9), (-HW - .1, .3, 9)]]), kind="stone", dens=.4)
    for i in range(11): s = q.uniform(.5, 1.25); x = q.uniform(-3.3, 3.3); stone(q.choice((STONE, STONE2)), rock((s * 1.2, s, s * .85), i + 9, 15), (x, -.9 - q.uniform(0, 1.3), s * .45), (0, 0, i), snow=i % 3 == 0)

# ---------------------------------------------------------------- вход
def DgEntrance():
    item("DgEntrance", 2048, note="Вход: каменный дом над лестницей"); q = random.Random(12); W = 4.0; ys, ye = -10.0, 12.0; N = 16; dz = -FLOOR / N; run = (ye - ys) / N
    fn = at(FLOOR, wallfn()); prof = [(-12, 8.6), (-6, 8.6), (13, -10.2), (14, -10.2)]                    # потолок спуска
    for s in (-1, 1):
        ps = [[(-12, -1), (ys, -1.6), (-6, 8.6), (-12, 8.6)], [(ys, -1.6), (ye, FLOOR - 1), (13, -10.2), (-6, 8.6)], [(ye, FLOOR - 1), (14, FLOOR - 1), (14, -10.2), (13, -10.2)]]; ps = [[(s * W, y, z) for y, z in p] for p in ps]; add(STONE, faces([p if s < 0 else p[::-1] for p in ps]), kind="stone", fn=fn)
    pol = [[(-W, a[0], a[1]), (-W, b[0], b[1]), (W, b[0], b[1]), (W, a[0], a[1])] for a, b in zip(prof, prof[1:])]
    pol += archwall(W, FLOOR, -10.2, lambda x, z: (x, 14, z)); pol.append([(-W, ye - .2, FLOOR), (W, ye - .2, FLOOR), (W, 14, FLOOR), (-W, 14, FLOOR)]); add(STONE, faces(pol), kind="stone", fn=fn)
    for i in range(N): stone(STONE3 * q.uniform(.9, 1.04), rbox(2 * W - .02, run + .5, dz + .25, .13), (0, ys + run * (i + .5) + .2, -dz * (i + .5) - .12 - dz * .5 + .1), fn=lambda k: (stonefn(k), k.over(FROST, sm(.55, .8, k.N[:, 2] + .5 * noise(k.P, .5, 4)) * .8 * sm(-16, -4, k.P[:, 2]))))
    out = lambda k: (setattr(k, "z0", -.6), wallfn()(k), snowtop(k, .6))
    for s in (-1, 1):
        stone(STONE, rbox(2.8, 24.5, 9.6, .2), (s * 5.6, .4, 4.2), fn=out, dens=.95); stone(STONE2, rbox(6.6, 28.6, 1.7, .3), (s * 7.4, .2, .15), fn=out)
        for y in (-6.4, .4, 7.2): stone(STONE3, prism([(0, 0), (1.9, 0), (.7, 8.2), (0, 8.6)] if s > 0 else [(0, 0), (0, 8.6), (-.7, 8.2), (-1.9, 0)], 1.9, .18), (s * 6.95, y, .6), fn=out)
    stone(STONE, rbox(14, 2.6, 9.6, .2), (0, 12.2 + .6, 4.2), fn=out); stone(STONE2, rbox(21.2, 3.4, 1.7, .3), (0, 13.8, .15), fn=out)
    stone(STONE2, rbox(9.4, 3.6, .9, .15), (0, -11.6, -.25), fn=lambda k: (stonefn(k), snowtop(k, .75))); stone(STONE3, rbox(11.5, 2.4, .7, .15), (0, -14.4, -.1), snow=True)
    A = [(x * (W + .07) / HW, z + .2 if z else -.4) for x, z in ARCH]; face = [(-8.6, -.4), *A, (8.6, -.4), (8.6, 9.6), (0, 15.4), (-8.6, 9.6)]; stone(STONE, prism(face, 2.4, .16), (0, -12.4, 0), fn=out, dens=1.1)
    for b, d in archtrim(0, w=1.25, d=.9): stone(STONE3 * q.uniform(.94, 1.06), prism([(x * W / HW, z) for x, z in b], d + q.uniform(0, .15), .1), (0, -13.7, .1))
    for s in (-1, 1):
        stone(STONE2, rbox(2.9, 2.9, 1.6, .22), (s * 7.3, -15.0, .7), snow=True); stone(STONE3, lathe([(1.15, 0), (1.05, 3.5), (.98, 7.0), (1.25, 7.3)], 14), (s * 7.3, -15.0, 1.4)); stone(STONE2, rbox(2.9, 2.9, 1.2, .3), (s * 7.3, -15.0, 9.2), snow=True)
        P = [(0, 15.9), (0, 14.7), (s * 10.0, 8.5), (s * 10.0, 9.6)]; stone(STONE2, prism(P if s < 0 else P[::-1], 30.2, .15), (0, -1.0, 0), fn=out)
        S = [(0, 17.3), (0, 15.8), (s * 10.5, 9.3), (s * 10.9, 9.9), (s * 9.6, 11.6)]; add(SNOW, prism(S if s < 0 else S[::-1], 31.4, .45), (0, -1.0, 0), kind="cream", fn=lambda k: k.over(C(190, 218, 246), sm(.35, -.3, k.N[:, 2] + .15 * noise(k.P, .4, 3)) * .7), dens=.8)
        for i in range(11): icicle(s * 10.2, -15.6 + i * 2.9 + q.uniform(-.7, .7), 9.2, q.uniform(1.0, 2.8), q.uniform(.22, .42))
        for x in (2.5, 5.2, 7.9): icicle(s * x, -15.9, 14.9 - x * .62, q.uniform(.8, 1.9), .28)
        snow([((s * 10.6, 8, 0), (3.2, 5, 2.6)), ((s * 10.8, 1.5, 0), (2.6, 4, 1.7)), ((s * 10.2, 13.2, 0), (4, 3, 2.2))], .6, 330, -.6); snow([((s * 10.5, -13.6, 0), (2.4, 3, 1.6)), ((s * 11.4, -10.2, 0), (2.4, 3, 1.1))], .5, 200, -.6)
    y = -14.0; add(ICE, torus(1.55, .22, 20, 6), (0, y, 11.6), fn=lambda k: k.over(WHITE, sm(.3, .8, k.N[:, 2]) * .6))                                   # снежинка над входом
    for i in range(3):
        a = i * PI / 3; add(ICE, rbox(.34, .5, 3.0, .08), (0, y, 11.6), (0, a, 0), fn=lambda k: k.over(WHITE, sm(.3, .8, k.N[:, 2]) * .6))
        for t in (-1, 1):
            for g in (-1, 1): add(ICE, rbox(.24, .4, .8, .06), (math.sin(a) * t * .95 + math.sin(a + g * .9) * t * .3, y, 11.6 + math.cos(a) * t * .95 + math.cos(a + g * .9) * t * .3), (0, a + g * .9, 0), fn=lambda k: k.over(WHITE, .3))

# ---------------------------------------------------------------- обстановка: на полках, столе и полу лежит добыча
def DgShelf():
    item("DgShelf", 1024, note="Стеллаж: полки z 1.0, 3.6, 6.2"); q = random.Random(4); w = lambda ax: (lambda k: (wood(k, ax), snowtop(k, 1.2)))
    for x in (-3.9, 3.9):
        for y in (-.95, .95): add(WOOD2, rbox(.5, .5, 7.6, .08), (x, y, 3.8), kind="wood", fn=w(2))
        add(WOOD2, rbox(.34, 2.4, .5, .06), (x, 0, 6.9), kind="wood", fn=w(1))
    for z in (.82, 3.42, 6.02):
        for y in (-.72, .02, .76): add([WOOD, C(164, 108, 66), C(140, 88, 54)][int(z * 7 + y * 3) % 3], rbox(8.6 + q.uniform(-.2, .2), .7, .34, .07), (0, y, z), (0, 0, q.uniform(-.01, .01)), kind="wood", fn=w(0))
    add(WOOD2, rbox(8.9, .3, .4, .06), (0, 1.15, 5.0), (0, .72, 0), kind="wood", fn=w(0)); add(IRON, rbox(.62, .62, .5, .05), (-3.9, -.95, 6.0)); add(IRON, rbox(.62, .62, .5, .05), (3.9, -.95, 6.0))
    for x in (-2.6, .3, 2.9): icicle(x, -1.0, 5.86, q.uniform(.5, 1.1), .16)
def DgTable():
    item("DgTable", 1024, note="Стол: верх z 3.2"); q = random.Random(4)
    for i in range(4): add([WOOD, C(164, 108, 66), C(140, 88, 54)][i % 3], rbox(8.6 + q.uniform(-.25, .25), 1.02, .42, .08), (0, -1.6 + i * 1.07, 2.98), kind="wood", fn=lambda k: wood(k, 0))
    for x in (-3.3, 3.3):
        for y in (-1.3, 1.3): add(WOOD2, rbox(.6, .6, 2.8, .1), (x, y, 1.4), (0, 0, .02), kind="wood", fn=lambda k: wood(k, 2))
        add(WOOD2, rbox(.45, 3.2, .45, .08), (x, 0, .9), kind="wood", fn=lambda k: wood(k, 1))
    add(WOOD2, rbox(6.6, .4, .4, .08), (0, 0, .9), kind="wood", fn=lambda k: wood(k, 0))
    add(CLOTH, rbox(2.9, 2.1, .05, .02), (-2.1, -.1, 3.22), (0, 0, .16), kind="cloth", fn=lambda k: (k.over(C(140, 100, 66), sm(.05, .0, np.abs(noise(k.L, 1.1, 5))) * .6), k.over(C(206, 60, 60), sm(.12, .06, np.minimum(np.hypot(k.L[:, 0] - .8, k.L[:, 1] - .4), np.hypot(k.L[:, 0] + .7, k.L[:, 1] + .5))))))
    add(GOLD, lathe([(.5, 0), (.5, .1), (.16, .18), (.14, .3), (0, .3)], 10), (3.5, 1.1, 3.19)); add(C(250, 240, 214), lathe([(.2, 0), (.2, .8), (.12, .92), (0, .92)], 8), (3.5, 1.1, 3.4), kind="cream")
def barrel(x, y, z, rot, broken=False, s=1.0):
    pr = [(0, 0), (1.15, 0), (1.42, .9), (1.5, 1.7), (1.42, 2.5), (1.15, 3.4), (1.0, 3.4), (1.05, 2.9), (0, 2.9)]
    def f(k):
        a = k.W[:, 1] * 14; e = np.abs((a % 1) - .5); k.over(pick([WOOD, WOOD2, C(164, 108, 66)], hh(np.floor(a) % 14, a * 0))); k.over(DARK, sm(.44, .48, e) * .8); z = k.L[:, 2]
        for b in (.6, 2.75): m = sm(.26, .2, np.abs(z - b)) * (np.hypot(k.L[:, 0], k.L[:, 1]) > 1.1); k.over(IRON, m); k.over(lite(IRON), m * sm(.05, .15, z - b) * .6)
    add(WOOD, lathe(pr, 16), (x, y, z), rot, s, kind="wood", fn=f)
def DgJunk():
    item("DgJunk", 1024, note="Бочки, мешки, доски"); q = random.Random(6); barrel(-1.9, .9, 0, (0, 0, .3)); barrel(1.2, 1.6, 0, (0, 0, 1.2), s=.86); barrel(.2, -1.5, 1.35, (PI2, 0, 1.0), s=.92)
    for x, y, s in ((3.3, .4, 1.0), (3.0, -1.3, .8)):
        add(CLOTH, blobs([((0, 0, .7), (1.1, .95, .95)), ((0, 0, 1.5), (.55, .5, .55)), ((0, 0, 2.05), (.5, .42, .2))], .16, 260, 5, 0), (x, y, 0), (0, 0, x), s, kind="cloth", fn=lambda k: (k.over(shade(CLOTH), sm(.2, .6, noise(k.L, (2.6, 2.6, .8), 3)) * .5), k.over(WOOD2, sm(.12, .06, np.abs(k.L[:, 2] - 1.78)))))
    for i in range(6): add([WOOD, WOOD2][i % 2], rbox(q.uniform(2.4, 4.2), .6, .2, .05), (q.uniform(-3.4, 1), -2.4 + q.uniform(-.8, .5), .12 + i * .17), (q.uniform(-.06, .06), q.uniform(-.06, .06), q.uniform(-1, 1)), kind="wood", fn=lambda k: wood(k, 0))
    snow([((-3.2, 2.3, 0), (1.5, 1.2, .8)), ((2.6, 2.6, 0), (1.3, 1, .6))], .3, 160)
def DgPillar():
    item("DgPillar", 1024, note="Сломанная колонна"); q = random.Random(9); fl = lambda k: (stonefn(k), k.shadow(sm(.35, .9, np.cos(k.W[:, 1] * 12 * 2 * PI)) * .5 * (np.abs(k.NL[:, 2]) < .6)), setattr(k, "z0", 0), frost(k, .6, 2.5))
    stone(STONE2, rbox(4.0, 4.0, 1.1, .25), (0, 0, .5)); stone(STONE3, lathe([(1.7, 0), (1.75, .3), (1.45, .7), (1.38, 4.6), (1.1, 5.2), (.4, 4.9), (0, 5.5)], 18, lambda a, i: 1 if i < 4 else 1 + .22 * math.sin(a * 2 * PI * 2 + i)), (0, 0, 1.0), fn=fl)
    stone(STONE3, lathe([(0, -1.5), (1.1, -1.6), (1.38, -1.2), (1.38, 1.3), (1.0, 1.5), (0, 1.3)], 18), (4.0, -.4, 1.3), (PI2, .1, .5), fn=fl); stone(STONE2, rbox(3.3, 3.3, 1.0, .3), (-3.3, -1.2, 1.1), (.5, .35, .4), snow=True)
    for i in range(9): a = i * .75; s = q.uniform(.35, .85); d = q.uniform(2.6, 4.6); stone(q.choice((STONE, STONE2)), rock((s * 1.2, s, s * .85), i + 20, 14), (d * math.cos(a), d * math.sin(a), s * .4), (0, 0, a), snow=i % 3 == 0)
def DgTorch():
    item("DgTorch", 512, note="Факел на стене: стена y = 0, огонь (0, -1.25, 2.9)"); add(IRON, rbox(.9, .22, 1.7, .08), (0, -.1, .85)); add(IRON, tube([(0, -.15, .5), (0, -.7, .45), (0, -.95, .9)], .13, 8, 3))
    add(WOOD, lathe([(0, -1.0), (.16, -1.0), (.24, .9), (0, .9)], 9), (0, -1.0, 1.4), (.16, 0, 0), kind="wood", fn=lambda k: wood(k, 2, .4)); add(IRON, lathe([(.26, 0), (.52, .75), (.44, .75), (.25, .15), (0, .15)], 10), (0, -1.15, 2.05), (.1, 0, 0)); add(C(255, 170, 60), rock((.4, .4, .32), 3, 12), (0, -1.2, 2.75), kind="cream")

if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; ALL = [DgEntrance, DgRoom, DgFrost, DgHall, DgPlug, DgShelf, DgTable, DgJunk, DgPillar, DgTorch]; want = A[1].split(",") if len(A) > 1 else None
    for f in ALL:
        if not want or f.__name__ in want: f()
    build(A[0])
