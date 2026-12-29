"""Новогодняя ёлка у дороги (под ней лежат подарки): пышные ярусы лап, бант-лента, шары, звезда, гирлянда.
Собрать: blender --background --factory-startup --python blender/paint_newyear_tree.py -- Models/NewYearTreePainted [geo]
  geo — не печь картинку заново, взять готовый набор украшений из временной папки (когда правится только форма ёлки или расстановка).
Снимки: blender --background --factory-startup --python blender/paint_newyear_tree_view.py -- ПАПКА [размер] [виды]
Меши (4 MeshPart): Tree — хвоя, снег, ствол на общей картинке Models/TreesPainted/T_Trees.png; Decor — всё нарядное на T_NewYearTree.png;
BulbsA и BulbsB — лампочки через одну, без картинки (в Studio Neon, мигают по очереди). Ноль — земля под стволом, 1 единица = 1 stud.
Украшения печатаются по одному образцу (paintkit) и расставляются копиями с общей развёрткой: так картинка остаётся чёткой."""
import os, sys, tempfile, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_trees as PT
from paint_gifts import *
from mathutils.bvhtree import BVHTree
UP = V((0, 0, 1)); lerp = PT.lerp; NAME = "NewYearTree"
VEL, HEM, GLD, NAVY, DEEP = C(200, 26, 44), C(255, 206, 92), C(255, 190, 50), C(26, 74, 178), C(150, 18, 40)
CELL = {}; STEP = 3.0; XC = lambda i: (i - 6) * STEP                                    # образцы стоят в ряд, у каждого своя клетка

# ================================================================ образцы украшений (своя картинка)
def cell(name): CELL[name] = len(CELL); return XC(CELL[name])
R0 = .5; BC = -.70                                                                       # шар: радиус образца, центр ниже петли
def bauble(name, col, fn):
    x = cell(name); Z = 1.2
    def f(k):
        p = k.l / R0; a = np.arctan2(p[:, 0], -p[:, 1]); z = p[:, 2]; fn(k, a, z)
        k.shadow(sm(.2, -1, z) * .38); k.glow(sm(.2, .9, z) * .22); d = k.N @ np.float32([-.42, -.72, .55]); k.over(WHITE, sm(.93, .965, d) * .95); q = k.N @ np.float32([.60, -.62, -.50]); k.over(mix(lite(k.col), C(150, 190, 255)[None], np.full(len(k.col), .35)), sm(.80, 1.0, q) * .45)
        k.shadow(sm(.78, .97, z) * .4)
    A(col, ball(R0, 14, 6), (x, 0, Z + BC), kind="matte", fn=f, dens=1.15)
    A(GLD, lathe([(.17, 0), (.17, .10), (0, .15)], 6), (x, 0, Z + BC + R0 - .035), kind="candy", fn=lambda k: k.shadow(sm(.3, .9, np.cos(k.W[:, 1] * 2 * PI * 7)) * .5 * (k.l[:, 2] < .1)), dens=.8)
    A(GLD, torus(.08, .026, 5, 3), (x, 0, Z - .01), kind="candy", dens=.6)
def around(a, z, n, r=1.0):
    """плоские координаты рисунка, повторённого n раз вокруг шара"""
    t = ((a / (2 * PI / n) + .5) % 1 - .5) * 2 * PI / n; c = np.sqrt(np.clip(1 - z * z, 0, 1)); return np.sin(t) * c, z, np.cos(t) * c
def b_flake(ink, dot):
    def g(k, a, z):
        u, v, w = around(a, z, 3); d = flake_d(u, v, .60, .0, .11) + 9 * (w < .1); k.shadow(sm(.06, 0, d) * .3); k.over(ink, sm(.012, -.012, d)); t = a + PI / 3
        for s, r in ((.52, .055), (-.52, .055), (0, .085)): u, v, w = around(t, z, 3); k.over(dot, sm(.012, -.012, np.hypot(u, v - s) - r) * (w > 0))
        k.over(dot, line(np.abs(z) - .80, .035))
    return g
def b_swirl(ink, thin):
    def g(k, a, z): t = (a / (2 * PI) * 6 + z * .9) % 1; q = np.abs(t - .5); k.over(ink, sm(.20, .17, q)); k.over(thin, line(q - .29, .035))
    return g
def b_stars(ink, rim):
    def g(k, a, z):
        u, v, w = around(a, z, 5); d = star_d(u, v, .30) + 9 * (w < .1); k.shadow(sm(.06, 0, d) * .3); k.over(ink, sm(.012, -.012, d)); k.over(rim, line(np.abs(z) - .46, .05)); u, v, w = around(a + PI / 5, z, 5); k.over(ink, sm(.012, -.012, np.hypot(u, v) - .05))
        for s in (.68, -.68): u, v, w = around(a, z - s, 8); c = np.sqrt(np.clip(1 - z * z, 0, 1)); k.over(ink, sm(.012, -.012, np.hypot(((a / (2 * PI / 8) + .5) % 1 - .5) * 2 * PI / 8 * c, z - s) - .045))
    return g
def b_zig(ink, thin):
    def g(k, a, z): t = np.abs(((a / (2 * PI) * 8) % 1) - .5) * 2; q = z + (t - .5) * .34; k.over(ink, line(q, .22) * 1.0); k.over(thin, np.maximum(line(q - .24, .05), line(q + .24, .05))); k.over(thin, line(np.abs(z) - .74, .045))
    return g
def b_glit(c2):
    def g(k, a, z):
        d, h = dots(k, .085, .30, 5, 0, .75); k.over(c2, sm(.01, -.01, d) * (.35 + .65 * h)); k.shadow(sm(.35, .8, noise(k.P, 2.2, 3)) * .15)
    return g
def star_mesh(R=1.26, r=.62, th=.16, top=.42, rim=.12):
    """гранёная звезда в плоскости XZ: ободок и гранёная пирамидка с обеих сторон"""
    bm = bmesh.new(); ring = lambda k_, y: [bm.verts.new((math.sin(PI * j / 5) * q, y, math.cos(PI * j / 5) * q)) for j in range(10) for q in ((R if j % 2 == 0 else r) * k_,)]
    for s in (-1, 1):
        o, i, c = ring(1, s * th * .6), ring(1 - rim, s * th * 1.05), bm.verts.new((0, s * top, 0)); s < 0 and globals().__setitem__("_o", o)
        for j in range(10): j2 = (j + 1) % 10; bm.faces.new((o[j], o[j2], i[j2], i[j])); bm.faces.new((i[j], i[j2], c))
        if s > 0: [bm.faces.new((_o[j], _o[(j + 1) % 10], o[(j + 1) % 10], o[j])) for j in range(10)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def star_fn(k):
    x, z = k.l[:, 0], k.l[:, 2]; a = (np.arctan2(x, z) / (2 * PI) * 5 + 40) % 1; q = np.hypot(x, z); d = star_d(x, z, 1.26); side = np.where(np.floor(np.arctan2(x, z) / (2 * PI) * 10 + 40) % 2 == 0, 1.0, 0.0); inn = sm(-.075, -.095, d)
    k.over(C(255, 226, 116), inn * side); k.over(C(244, 150, 34), inn * (1 - side) * .9); k.over(C(255, 246, 196), inn * sm(.55, .0, q) * .75); k.over(C(255, 240, 170), line(d + .085, .028) * .9); k.over(C(236, 136, 34), sm(-.03, .0, d) * .5)
STR = 4.0; RW = .5; TRIM = .985                                                                         # образец ленты: длина и ширина
def strip():
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); n = 8
    for y, s in ((-.12, 1), (.12, -1)):
        g = [[bm.verts.new((STR * (i / n - .5), y, RW * (j - .5))) for j in (0, 1)] for i in range(n + 1)]
        for p, q in zip(g, g[1:]):
            f = bm.faces.new((p[0], q[0], q[1], p[1]) if s > 0 else (p[0], p[1], q[1], q[0]))
            for l in f.loops: l[W] = (l.vert.co.x, l.vert.co.z / RW + .5, 0)
    return bm
def strip_fn(k):
    v = k.W[:, 1]; e = np.minimum(v, 1 - v); x = k.W[:, 0]; n = noise(k.P, .9, 3); k.shadow(sm(.05, .7, n) * .45); k.glow(sm(-.05, -.7, n) * .4); k.glow(line(v - .52, .2) * .25)
    k.over(DEEP, sm(.20, .17, e) * .8); k.over(HEM, sm(.155, .135, e)); k.over(C(255, 236, 170), line(e - .085, .03) * .9); k.over(C(214, 130, 40), sm(.02, .0, e) * .7)
    # узор на ёлке идёт туда и обратно: на повороте (край образца) стоит точка, она симметрична, звёзды — между точками
    p = STR * TRIM / 8; u, w = ((x / p) % 1 - .5) * p, (v - .5) * RW; k.over(HEM, sm(.006, -.006, star_d(w, u, .082))); u = ((x / p + .5) % 1 - .5) * p; k.over(HEM, sm(.006, -.006, np.hypot(u, w) - .024))
def cane_mesh():
    """ноль — внутри крючка: сквозь него проходит лапа"""
    r = .2; P = [(-r, 0, -.16)] + [(-r * math.cos(t), 0, r * math.sin(t)) for t in (0, PI / 4, PI2, 3 * PI / 4, PI)] + [(r, 0, -1.02)]; return tube(P, .088, 6, 1)
def cane_fn(k): t = (k.W[:, 0] / .27 + k.W[:, 1]) % 1; k.over(RED, sm(.29, .22, np.abs(t - .5))); k.over(C(255, 150, 140), line(np.abs(t - .5) - .36, .03) * .8)
def tape(P, H, t, notch=0):
    """satin с сечением в четыре точки: вдвое меньше треугольников"""
    P = [V(p) for p in P]; n = len(P); bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []
    for i, p in enumerate(P):
        T_ = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); h = V(H(i / (n - 1))); N = T_.cross(h).normalized() * t / 2; g.append([(bm.verts.new(q), i / (n - 1), w) for q, w in ((p + h + N, 0), (p - h + N, 1), (p - h - N, 1), (p + h - N, 0))])
    def face(q):
        f = bm.faces.new([x[0] for x in q])
        for l, x in zip(f.loops, q): l[W] = (x[1], x[2], 0)
    for a, b in zip(g, g[1:]): [face((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j])) for j in range(4)]
    face(g[0]); face(g[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def flat_bow(x, z):
    """бант, развёрнутый лицом в -Y: две петли, два хвоста, узел"""
    f = bow_fn(C(255, 244, 200), .13, .06, .5); L_ = [(.02, .0), (.34, .20), (.60, .22), (.66, .0), (.56, -.17), (.30, -.10), (.02, .0)]
    for s in (-1, 1):
        Q = smooth_path([V((s * a, -.10 - .10 * math.sin(PI * i / 6), b)) for i, (a, b) in enumerate(L_)], 1)
        A(GLD, tape(Q, lambda u: V((0, .20 * (.35 + .65 * math.sin(PI * u) ** .7), 0)), .06), (x, -.0, z), kind="matte", fn=f, dens=.95)
        A(GLD, tape([(s * .03, -.10, -.02), (s * .17, -.16, -.32), (s * .33, -.10, -.70)], lambda u, s=s: V((.075 + .055 * u, 0, .03 * s)), .045, .07), (x, 0, z), kind="matte", fn=f, dens=.9)
    A(GLD, knot(.24, .30, .26), (x, -.14, z), kind="matte", fn=knot_fn(.35), dens=.9)
def bell(x, z):
    def g(k): r = np.hypot(k.l[:, 0], k.l[:, 1]) / .2; zz = k.l[:, 2]; k.over(C(255, 240, 180), sm(.6, .95, k.N @ np.float32([-.45, -.7, .55])) * .8); k.over(C(230, 130, 50), sm(-.05, -.33, zz) * .5); k.over(BRZ, line(zz + .27, .03) * .8); k.over(DEEP, sm(-.40, -.41, zz) * .6)
    A(GLD, lathe([(0, .0), (.10, -.02), (.16, -.12), (.19, -.27), (.27, -.42), (.16, -.37), (0, -.37)], 8), (x, 0, z), kind="candy", fn=g, dens=.9); A(C(206, 120, 40), ball(.08, 5, 3), (x, 0, z - .42), kind="candy", dens=.6)
def bucket(x, z):
    """красное ведро с золотыми обручами, внутри снег"""
    def f(k):
        a = np.arctan2(k.l[:, 0], -k.l[:, 1]); zz = k.l[:, 2]; t = ((a / (2 * PI / 6) + .5) % 1 - .5) * 2 * PI / 6 * 1.05; d = flake_d(t, zz - .66, .27, 0, .1); t2 = ((a / (2 * PI / 6)) % 1 - .5) * 2 * PI / 6 * 1.05; k.shadow(sm(.3, .8, noise(k.P, .6, 3)) * .25); out = (np.abs(k.NL[:, 2]) < .8)
        k.shadow(sm(.05, 0, d) * .3 * out); k.over(CRM, sm(.01, -.01, d) * out); k.over(HEM, sm(.01, -.01, star_d(t2, zz - .66, .13)) * out); k.over(DEEP, np.maximum(line(zz - .33, .03), line(zz - .99, .03)) * .7)
    A(VEL, lathe([(.92, -.05), (1.16, 1.10), (1.04, 1.12)], 16), (x, 0, z), kind="candy", fn=f, dens=1.0)
    hoop = lambda k: (k.over(C(255, 240, 176), line(k.W[:, 0] - .09, .05) * .8), k.over(C(214, 120, 36), sm(.8, 1, np.cos(k.W[:, 1] * 2 * PI * 18)) * .6))
    A(GLD, lathe([(1.13, 1.0), (1.26, 1.05), (1.26, 1.17), (1.16, 1.23), (1.0, 1.2), (.97, 1.08)], 16), (x, 0, z), kind="candy", fn=hoop, dens=.8)
    A(GLD, lathe([(.94, .12), (1.02, .13), (1.055, .28), (.97, .30)], 16), (x, 0, z), kind="candy", fn=hoop, dens=.8)
    A(SNOW, lathe([(1.06, 1.10), (.82, 1.27), (.0, 1.42)], 10), (x, 0, z), kind="felt", fn=snow_fn, dens=.6)
def kit(tmp):
    gear(NAME, "Новогодняя ёлка", 1024, smooth=62)
    bauble("bRed", C(214, 24, 40), b_flake(CRM, HEM)); bauble("bBlue", NAVY, b_stars(HEM, C(130, 200, 255))); bauble("bGold", GLD, b_swirl(C(206, 34, 44), C(255, 244, 200)))
    bauble("bRed2", C(196, 18, 40), b_glit(C(255, 120, 110))); bauble("bBlue2", C(22, 88, 200), b_flake(C(238, 248, 255), C(140, 214, 255))); bauble("bGold2", C(255, 180, 40), b_zig(C(255, 244, 206), C(226, 120, 30)))
    x = cell("star"); A(GLD, star_mesh(), (x, 0, 1.2), kind="matte", fn=star_fn, dens=.95); A(GLD, lathe([(0, .1), (.17, .02), (.22, -.3), (.30, -.62), (.0, -.5)], 9), (x, 0, 1.2 - .5), kind="candy", dens=.6)
    cell("_"); x = cell("strip"); A(VEL, strip(), (x, 0, 1), kind="felt", fn=strip_fn, dens=1.1); cell("__")
    x = cell("cane"); A(CRM, cane_mesh(), (x, 0, 1.2), kind="candy", fn=cane_fn, dens=.95)
    x = cell("bow"); flat_bow(x, 1.2); bell(x, .98)
    x = cell("bucket"); bucket(x, .3); build(tmp)
ORIG = dict(star=1.2, strip=1, cane=1.2, bow=1.2, bucket=.3)

# ================================================================ хвоя (общая картинка деревьев)
#      (уровень кончиков, радиус, высота до ствола, лап, строка картинки)
TIERS = [(2.75, 5.05, 4.1, 10, "firB"), (4.75, 4.4, 3.8, 9, "firB"), (6.65, 3.7, 3.4, 8, "firB"), (8.4, 3.0, 3.0, 7, "firC"), (9.95, 2.3, 2.7, 6, "firC"), (11.3, 1.6, 2.35, 5, "firC")]
HI = [(0, .66), (.17, .90), (.30, .83), (.5, 1.08), (.70, .83), (.83, .90)]; LO = [(0, .66), (.26, .92), (.5, 1.08), (.74, .92)]
class Skirt:
    """юбка из лап: спины выпуклые, края рваные, кончики загнуты вверх. hi — подробная, нижняя в ярусе; без hi — верхняя, накрывает её со сдвигом на пол-лапы"""
    def __init__(s, z, R, h, k, row, seed, rot, hi, top=False):
        s.z, s.R, s.h, s.k, s.row, s.hi, s.top, s.rot = z, R, h, k, row, hi, top, rot; q = s.q = random.Random(seed); s.L = [q.uniform(.92, 1.08) for _ in range(k)]; s.Z = [q.uniform(-.05, .05) * R for _ in range(k)]; s.da = [q.uniform(-.10, .10) for _ in range(k)]; s.sh = q.randrange(12); s.v = {}; s.cols = HI if hi else LO
        s.rows = (.0 if top and hi else .40, .64, .85, 1.0) if hi else (.0 if top else .12, .62, 1.0)
    def per(s, X, u):
        a = u - .5; i = math.floor(a); t = a - i; t = t * t * (3 - 2 * t); return X[i % s.k] * (1 - t) + X[(i + 1) % s.k] * t
    def ang(s, u): return s.rot + 2 * PI * (u + s.per(s.da, u)) / s.k
    def prof(s, x): b = min(x, .87); return s.h * (1 - (b / .9) ** 1.22) + .30 * s.R * max(0, x - .87)
    def pt(s, u, ef, x, o=0.0):
        """u — угол в лапах, ef — длина луча, x — доля от ствола, o — выше хвои"""
        a = s.ang(u); l = s.per(s.L, u); x = x * (1 - (1 - ef * l) * x ** 2); c = math.cos(2 * PI * (u - .5)); c = c if c > 0 else c * .8; g = math.sin(PI * min(1, x * .80)); r = s.R * x * (1 + .05 * c * g); return V((r * math.cos(a), r * math.sin(a), s.z + s.prof(x) + c * s.R * .085 * g + s.per(s.Z, u) * x + o))
    def tip(s, j): return s.v[j % s.k, .5, len(s.rows) - 1]
    def ridge(s, j, x):
        """точка на хребте лапы j"""
        x = max(s.rows[0], min(1, x))
        for a in range(len(s.rows) - 1):
            if s.rows[a] <= x <= s.rows[a + 1]: t = (x - s.rows[a]) / (s.rows[a + 1] - s.rows[a]); return s.v[j % s.k, .5, a].lerp(s.v[j % s.k, .5, a + 1], t)
    def build(s, inner):
        """inner(r, угол) — высота нижней юбки: низ уходит в неё, щели нет; None — низ на виду, закрыт до ствола"""
        vs, nr, fs = [], [], []; VV = (.10, .38, .72, .985) if s.hi else (.05, .46, .985); G = []
        for r, x in enumerate(s.rows):
            g = []; few = [(0, .66), (.5, 1.08)]
            for j in range(s.k):
                for m, ef in (few if r == 0 else s.cols): p = s.pt(j + m, ef, x); s.v[j, m, r] = p; g.append((j + m, p))
            G.append(g + [(s.k, g[0][1])])
        ix = []
        for r, g in enumerate(G):
            row = []
            for u, p in g: a = s.ang(u); w = ((u % 1) - .5) * 1.5 * s.rows[r] if u % 1 else 0; row.append((u, len(vs))); vs.append((p, ((s.sh + u) / 12, PT.V(s.row, VV[r])))); nr.append(V((math.cos(a + w * 2 * PI / s.k), math.sin(a + w * 2 * PI / s.k), 0)) * .72 + UP * (.62 if u % 1 else .25))
            ix.append(row)
        for A_, B_ in zip(ix, ix[1:]): fs += stitch(A_, B_)
        PT.add("Tree", vs, fs, nr, .72)
        # низ
        vu, nu, fu, E = [], [], [], []
        for u, p in G[-1]: a = s.ang(u); E.append((u, len(vu))); vu.append((p, ((s.sh + u) / 12, PT.V("firA", .62)))); nu.append(V((math.cos(a), math.sin(a), 0)) * .8 - UP * .7)
        def ring(rr, zf, v):
            g = []
            for j in range(2 * s.k + 1): u = j / 2; o = j % 2; a = s.ang(u % s.k); r = s.R * rr[o]; g.append((u, len(vu))); vu.append((V((r * math.cos(a), r * math.sin(a), zf(r, a, o, u % s.k))), ((s.sh + u) / 12, PT.V("firA", v)))); nu.append(V((math.cos(a), math.sin(a), 0)) * .1 - UP * .7)
            return g
        # кончики загнуты вверх, поэтому низ повторяет последний ряд спины со сдвигом вниз: так он нигде её не протыкает
        g2 = []
        for u, p in G[-2]: r = math.hypot(p.x, p.y); a = s.ang(u); z = p.z - (.07 if s.hi else .02) * s.R; g2.append((u, len(vu))); vu.append((V((p.x, p.y, z if s.hi else min(z, inner(r, a)))), ((s.sh + u) / 12, PT.V("firA", .36 if s.hi else .24)))); nu.append(V((math.cos(a), math.sin(a), 0)) * .1 - UP * .7)
        fu += [f[::-1] for f in stitch(g2, E)]
        if s.hi: g3 = ring((.38, .46), lambda r, a, o, u: inner(r, a) if inner else s.z + s.h * .20 + (.25 if o else 0), .14); fu += [f[::-1] for f in stitch(g3, g2)]
        if inner is None:
            for j in range(s.k): vu.append((V((0, 0, s.z + s.h * .36)), ((s.sh + j + .5) / 12, PT.V("firA", .03)))); nu.append(-UP); c = len(vu) - 1; fu += [(g3[2 * j][1], g3[2 * j + 1][1], c)[::-1], (g3[2 * j + 1][1], g3[2 * j + 2][1], c)[::-1]]
        PT.add("Tree", vu, fu, nu, .75)
    def on(s, j, u, x):
        """точка на готовой сетке лапы j: u поперёк 0..1, x вдоль"""
        x = max(s.rows[0], min(s.rows[-1], x)); a = max(i for i in range(len(s.rows) - 1) if s.rows[i] <= x); t = (x - s.rows[a]) / (s.rows[a + 1] - s.rows[a])
        def row(r):
            c = sorted(m for (jj, m, rr) in s.v if jj == 0 and rr == r) + [1.0]; i = max(i for i in range(len(c) - 1) if c[i] <= u); w = (u - c[i]) / (c[i + 1] - c[i]); g = lambda m: s.v[(j + (m == 1.0)) % s.k, m % 1.0, r]; return g(c[i]).lerp(g(c[i + 1]), w)
        return row(a).lerp(row(a + 1), t)
    def drift(s, j, x, du, dx, th):
        """снег на лапе: шапка вдоль хребта, к кончику сползает языками; лежит точно на хвое, край утоплен"""
        n = 8; q = s.q; a = s.ang(j + .5); d = V((math.cos(a), math.sin(a), 0)); N = (UP * .85 + d * .5).normalized(); P = [(s.on(j, .5, x) + N * th, 0)]
        rim = [(.5 + du * w * math.sin(b), x - (dx if math.cos(b) > 0 else min(dx, .94 - x)) * w * math.cos(b)) for i in range(n) for b, w in ((2 * PI * (i + .5 + q.uniform(-.12, .12)) / n, (q.uniform(1.08, 1.2) if i % 2 else q.uniform(.72, .82)) if 2 <= i <= 5 else q.uniform(.86, 1.08)),)]; ux = lambda a_, b_, t: (a_[0] + (b_[0] - a_[0]) * t, a_[1] + (b_[1] - a_[1]) * t)
        for i in range(n): P.append((s.on(j, *ux((.5, x), rim[i], .72)) + N * th * .8, 1))
        E = [s.on(j, *r) - N * .06 for r in rim]                                          # край не должен висеть и между своими точками
        for _ in range(3):
            for i in range(n):
                i2 = (i + 1) % n; g = max((E[i].lerp(E[i2], t) - s.on(j, *ux(rim[i], rim[i2], t))).dot(N) for t in (.25, .5, .75)) + .03
                if g > 0: E[i] = E[i] - N * g; E[i2] = E[i2] - N * g
        P += [(e, 2) for e in E]
        C_ = P[0][0]; V_ = [(p, (.13 * j + (p - C_).dot(UP.cross(d)) / 7 + .4, PT.V("snow", (.30, .50, .93)[k]))) for p, k in P]; F = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [f for i in range(n) for f in ((1 + i, 1 + n + i, 1 + n + (i + 1) % n), (1 + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n))]
        PT.add("Tree", V_, F, [N * .8 + (p - C_).normalized() * (1.2 if k == 2 else .6 if k else 0) for p, k in P], .85, want=lambda c: c - (C_ - N * .7))
def stitch(A_, B_):
    """сшить два ряда точек [(угол, номер)] с разным шагом: A — внутренний, B — наружный"""
    i = j = 0; F = []
    while i < len(A_) - 1 or j < len(B_) - 1:
        if j == len(B_) - 1 or (i < len(A_) - 1 and A_[i + 1][0] + A_[i][0] < B_[j + 1][0] + B_[j][0] - 1e-6): F.append((A_[i][1], B_[j][1], A_[i + 1][1])); i += 1
        else: F.append((A_[i][1], B_[j][1], B_[j + 1][1])); j += 1
    return F
CNT = {}
def foliage():
    PT.PARTS.clear(); T_ = []; c_ = [0]
    def mark(n): k = len(PT.PARTS["Tree"]["f"]); CNT[n] = k - c_[0]; c_[0] = k
    PT.limb([(0, 0, 1.2), (.03, 0, 2.6), (0, 0, 5.2)], lambda t: .52 - .08 * t, "bark", 8, 1, "Tree"); n = len(TIERS)
    for i, (z, R, h, k, row) in enumerate(TIERS):
        rot = i * 2.39 + .35; last = i == n - 1; m = Skirt(z, R, h, k, row, 500 + i, rot, True, last); T_.append(m)
        def under(*S): return lambda r, a: min(sk.z + sk.prof(r / sk.R) - .055 * sk.R for sk in S) - .08
        m.build(under(T_[-2], T_[-2].over) if i else None)
        o = Skirt(z + h * (.37 if not last else .42), R * (.72 if not last else .66), h * (.66 if not last else .62), k - (i < 5), TIERS[min(n - 1, i + 1)][4], 600 + i, rot + PI / k, False, last); o.build(under(m)); m.over = o
    mark("trunk+fir"); q = random.Random(77)
    for i, t in enumerate(T_):
        for j in range(t.k):
            if (j * 5 + i * 3) % 9 < 2: t.drift(j, q.uniform(.75, .79), q.uniform(.22, .27), q.uniform(.15, .20), (.12 + .026 * t.R) * .75)
        o = getattr(t, "over", None)
        for j in range(o.k if o else 0):
            if (j * 4 + i * 2) % 7 < 2: o.drift(j, q.uniform(.75, .80), q.uniform(.21, .26), q.uniform(.16, .21), (.11 + .022 * t.R) * .75)
    mark("snow")
    # ветки, что держат нижний ярус: видно только стоя под ёлкой
    for j in range(0, T_[0].k, 2): p = T_[0].v[j, .5, 2]; d = V((p.x, p.y, 0)).normalized(); PT.limb([d * .3 + UP * 3.3, d * 2.2 + UP * 3.6, d * 3.9 + UP * 3.35], lambda t: .17 * (1 - .86 * t), "bark", 5, 1, "Tree", u0=j * .17)
    mark("twigs")
    # низкая снежная юбка вокруг ведра
    vs, fs, n = [], [], 12; q = random.Random(5); w = [q.uniform(.88, 1.12) for _ in range(n)]
    for r, z, v in ((1.1, .34, .10), (2.2, .20, .42), (3.4, -.12, .97)):
        for j in range(n + 1): a = 2 * PI * j / n; g = r * (w[j % n] if r > 1 else 1); vs.append(((g * math.cos(a), g * math.sin(a), z), (j / n, PT.V("snow", v))))
    for r in range(2):
        for j in range(n): a = r * (n + 1) + j; b = a + n + 1; fs += [(a, b, b + 1), (a, b + 1, a + 1)]
    PT.add("Tree", vs, fs, [V((p[0][0], p[0][1], 0)).normalized() * .35 + UP for p in vs], .6, want=lambda c: UP); return T_

# ================================================================ расстановка
class Out:
    """меш из копий образцов и лент; у каждой вершины точка и нормаль, у угла развёртка"""
    def __init__(s): s.v, s.f, s.uv, s.n = [], [], [], []
    def put(s, m, M):
        o = len(s.v); R = M.to_3x3().inverted().transposed(); s.v += [M @ p for p in m["v"]]; s.f += [tuple(i + o for i in f) for f in m["f"]]; s.uv += m["uv"]; s.n += [(R @ n).normalized() for n in m["n"]]
    def mesh(s, name, mat):
        me = bpy.data.meshes.new(name); me.from_pydata(s.v, [], s.f)
        if s.uv: uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", [c for q in s.uv for c in q])
        me.shade_smooth(); me.normals_split_custom_set(s.n); me.materials.append(mat); return finish(name, me)
def finish(name, me): o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def load_kit(tmp):
    """разобрать испечённый набор по клеткам"""
    with bpy.data.libraries.load(os.path.join(tmp, NAME + ".blend")) as (a, b): b.objects = [NAME]
    o = b.objects[0]; me = o.data; mat = me.materials[0]; inv = {round(XC(i), 3): n for n, i in CELL.items()}; K_ = {}; uv = me.uv_layers.active.data; cn = me.corner_normals
    for p in me.polygons:
        c = p.center; i = min(CELL.values(), key=lambda i: abs(XC(i) - c.x)); n = next(q for q, w in CELL.items() if w == i)
        if n[0] == "_": n = "strip"
        m = K_.setdefault(n, dict(v=[], f=[], uv=[], n=[], ix={})); z0 = ORIG.get(n, 1.2); f = []
        for l in p.loop_indices:
            vi = me.loops[l].vertex_index
            if vi not in m["ix"]: m["ix"][vi] = len(m["v"]); m["v"].append(me.vertices[vi].co - V((XC(CELL[n]), 0, z0)))
            f.append(m["ix"][vi]); m["uv"].append(tuple(uv[l].uv)); m["n"].append(cn[l].vector.copy())
        m["f"].append(tuple(f))
    return K_, mat
def strip_map(m):
    """развёртка образца ленты -> функция (сторона, вдоль 0..STR, поперёк 0..1) -> uv"""
    R = {}
    for s in (-1, 1):
        rows, U = [], []; k = 0
        for f in m["f"]:
            for i in f:
                p = m["v"][i]
                if p.y * s > 0: rows.append((p.x, p.z, 1)); U.append(m["uv"][k])
                k += 1
        A_, e, *_ = np.linalg.lstsq(np.array([tuple(r) for r in rows]), np.array(U), rcond=None); assert abs(np.array(rows) @ A_ - np.array(U)).max() < 2e-3, "лента развёрнута кусками"; R[s] = A_
    return lambda s, x, w: tuple(np.array(((x - .5) * STR * TRIM, (w - .5) * RW * .97, 1)) @ R[s])
def swag(T_, start, x0, x1, sag, seg, top=None, end=None):
    """гирлянда виток за витком сверху вниз: опирается на хребты лап, между ними провисает. top — откуда начать на макушке (доля от ствола), end — лапа нижнего яруса, где закончить. Возвращает точки [(точка, наружу, доля яруса)]"""
    P = []; th = start
    for t in reversed(T_):
        j0 = min(range(t.k), key=lambda j: abs((t.ang(j + .5) - th + PI) % (2 * PI) - PI)); 
        if P and ((t.ang(j0 + .5) - th + PI) % (2 * PI) - PI) < .05: j0 += 1
        n = t.k if end is None or t is not T_[0] else (end - j0) % t.k + 1; a0 = top if top is not None and t is T_[-1] else x0
        for i in range(n): P.append((t.ridge(j0 + i, a0 + (x1 - a0) * i / max(1, n - 1)), t))
        th = t.ang((j0 + n - 1) % t.k + .5)
    Q = []
    for (a, t), (b, t2) in zip(P, P[1:]):
        d = (b - a).length; n = seg(d)
        for i in range(n):
            u = i / n; ra, rb = math.hypot(a.x, a.y), math.hypot(b.x, b.y); aa, ab = math.atan2(a.y, a.x), math.atan2(b.y, b.x); w = (ab - aa + PI) % (2 * PI) - PI; g = aa + w * u; r = lerp(ra, rb, u); chord = r - .5 * d * w * .5 * u * (1 - u); z = lerp(a.z, b.z, u) - 4 * sag * d * u * (1 - u); Q.append([V((chord * math.cos(g), chord * math.sin(g), z)), t])
    Q.append([P[-1][0], P[-1][1]]); return Q
def outward(p, up=.42): return (V((p.x, p.y, 0)).normalized() * .78 + UP * up).normalized()
def clear(bvh, p, n, need, reach=.9):
    """вытолкнуть точку из хвои наружу"""
    h = bvh.ray_cast(p + n * reach, -n, reach + need); return max(0, reach + need - h[3]) if h[0] is not None else 0
def ribbon_mesh(out, Q, bvh, UVF, wid, knot_):
    """лента: начало выходит из-под звезды, конец уходит в узел банта knot_; ни одна иголка не торчит сквозь лицо"""
    C_ = [q[0].copy() for q in Q]; C_ = [C_[0]] + [C_[i] * .5 + (C_[i - 1] + C_[i + 1]) * .25 for i in range(1, len(C_) - 1)] + [C_[-1]]; N = [outward(p) for p in C_]; W = [wid(q[1]) for q in Q]; n_ = len(C_)
    for i, w in ((0, .45), (1, .8), (-1, .5), (-2, .8)): W[i] *= w
    side = lambda i: (C_[min(i + 1, n_ - 1)] - C_[max(i - 1, 0)]).normalized().cross(N[i]).normalized(); D = [0.0] * n_
    for _ in range(7):
        S = [side(i) for i in range(n_)]; add = [0.0] * n_
        for i in range(1, n_ - 2):
            for t in (0, .15, .3, .45, .6, .75, .9):
                n = N[i].lerp(N[i + 1], t).normalized(); g = max(clear(bvh, (C_[i] + S[i] * W[i] * e).lerp(C_[i + 1] + S[i + 1] * W[i + 1] * e, t), n, .08) for e in (-.5, -.35, -.2, 0, .2, .35, .5))
                add[i] = max(add[i], g * min(1, 2 - 2 * t)); add[i + 1] = max(add[i + 1], g * min(1, 2 * t))
        D2 = [min(.62, d + a) for d, a in zip(D, add)]; D2 = [max(D2[i], .4 * (D2[max(i - 1, 0)] + D2[min(i + 1, n_ - 1)])) for i in range(n_)]; C_ = [c + n * (b - a) for c, n, a, b in zip(C_, N, D, D2)]; D = D2
    C_[0] = C_[0] - N[0] * (D[0] + .30); C_[-1] = knot_.copy()
    print("RIBBON push max", round(max(D), 2), "mean", round(sum(D) / n_, 2))
    S_ = [0.0]
    for i in range(1, len(C_)): S_.append(S_[-1] + (C_[i] - C_[i - 1]).length * RW / W[i])
    # узор идёт по образцу туда и обратно; повороты посажены ровно на стыки отрезков
    K_ = round(S_[-1] / STR); ks = [0] + [min(range(len(S_)), key=lambda i: abs(S_[i] - S_[-1] * k / K_)) for k in range(1, K_)] + [len(S_) - 1]; g = []
    for k, (a, b) in enumerate(zip(ks, ks[1:])):
        for i in range(a, b):
            q = []
            for j in (i, i + 1): t = (S_[j] - S_[a]) / (S_[b] - S_[a]); e = side(j) * W[j] / 2; q.append((C_[j], e if e.z < 0 else -e, N[j], t if k % 2 == 0 else 1 - t))
            g.append(q)
    for (c, e, n, a), (c2, e2, n2, b) in g:
        for m in (1, -1):                                                               # лицо и изнанка, толщины почти нет
            q = [(c + n * .001 * m - e, n, a, 1), (c + n * .001 * m + e, n, a, 0), (c2 + n2 * .001 * m + e2, n2, b, 0), (c2 + n2 * .001 * m - e2, n2, b, 1)]
            if (q[1][0] - q[0][0]).cross(q[2][0] - q[0][0]).dot(n * m) < 0: tr = ((2, 1, 0), (3, 2, 0))
            else: tr = ((0, 1, 2), (0, 2, 3))
            for t in tr: k = len(out.v); out.v += [q[i][0] for i in t]; out.f.append((k, k + 1, k + 2)); out.uv += [UVF(-m, q[i][2], q[i][3]) for i in t]; out.n += [q[i][1] * m for i in t]
    return C_
def bulb_mesh(L=.36, r=.115, n=7):
    bm = lathe([(0, -.02), (r * .62, .0), (r, L * .36), (r * .72, L * .70), (0, L)], n); bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update(); bm.verts.index_update(); m = dict(v=[v.co.copy() for v in bm.verts], f=[tuple(v.index for v in f.verts) for f in bm.faces], uv=[], n=[]); [m["n"].append(l.vert.normal.copy()) for f in bm.faces for l in f.loops]; return m
def at(p, face, s=1.0, tilt=0.0, roll=0.0):
    """место украшения: местный -Y смотрит наружу по лучу face"""
    a = math.atan2(face.y, face.x) + PI2; return Matrix.Translation(p) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(tilt, 4, 'X') @ Matrix.Rotation(roll, 4, 'Y') @ Matrix.Scale(s, 4)
BOWS, CANES, BALLS = [(2, -1.75), (0, -1.1), (1, 2.0)], [(1, -1.05), (0, -2.3), (3, -2.3), (2, 1.0), (0, 1.9)], (6, 5, 5, 4, 3, 1)     # ярус и угол (−1.57 — перёд); шаров на ярус
def plan(T_):
    """что висит на какой лапе; цвет шара выбирается так, чтобы рядом не было такого же"""
    use, R = {}, []; dif = lambda a, b: abs((a - b + PI) % (2 * PI) - PI)
    for n, L_ in (("bow", BOWS), ("cane", CANES)):
        for i, a in L_: t = T_[i]; j = min((j for j in range(t.k) if (i, j) not in use), key=lambda j: dif(t.ang(j + .5), a)); use[i, j] = n
    for i, t in enumerate(T_):
        for _ in range(BALLS[i]): busy = [j for (a, j) in use if a == i]; use[i, max((j for j in range(t.k) if (i, j) not in use), key=lambda j: (min([min((j - b) % t.k, (b - j) % t.k) for b in busy] or [9]), dif(t.ang(j + .5), PI2) if not busy else -j))] = "ball"
    B = ("bRed", "bGold", "bBlue2", "bRed2", "bGold2", "bBlue"); done = []
    for (i, j), n in sorted(use.items()):
        p = T_[i].tip(j)
        if n == "ball":
            cost = lambda c: sum(((c.strip("2") == d.strip("2")) * 1.0 + (c == d) * .8) / (p - q).length_squared for d, q in done) + .02 * sum(d == c for d, _ in done); n = min(B, key=cost); done.append((n, p))
        R.append((T_[i], j, n))
    return R
def main(D, geo):
    tmp = os.path.join(os.environ.get("XTREE_TMP") or tempfile.gettempdir(), "newyear_tree_kit"); bpy.ops.wm.read_factory_settings(use_empty=True); os.makedirs(D, exist_ok=True)
    if geo: globals()["build"] = lambda _: None
    kit(tmp); bpy.ops.wm.read_factory_settings(use_empty=True)
    shutil.copy(os.path.join(tmp, f"T_{NAME}.png"), D); KT, mat = load_kit(tmp); im = next(n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE').image; im.filepath = os.path.abspath(os.path.join(D, f"T_{NAME}.png")); im.reload(); mat.name = NAME
    print("KIT", {n: len(m["f"]) for n, m in KT.items()})
    T_ = foliage(); d = PT.PARTS["Tree"]; bvh = BVHTree.FromPolygons(d["v"], d["f"]); dec = Out(); q = random.Random(9)
    dec.put(KT["bucket"], Matrix.Rotation(.15, 4, 'Z') @ Matrix.Scale(1.22, 4)); dec.put(KT["star"], Matrix.Translation((0, 0, 13.93)) @ Matrix.Rotation(-PI / 4, 4, 'Z'))         # звезда плоская: повёрнута на 45°, чтобы с дороги её не было видно ребром
    PL = plan(T_); jb = next(j for t, j, n in PL if n == "bow" and t is T_[0]); hang = {}
    for t, j, n in PL:
        if n == "bow": p = t.tip(j); f = V((p.x, p.y, 0)); hang[t, j] = at(p - f.normalized() * .06 + UP * .02, f, .92 + .03 * t.R, -.12, q.uniform(-.08, .08))
    R_ = swag(T_, PI2, .66, .84, .09, lambda d: 4 if d > 1.7 else 3, .30, jb); kr = len(dec.v); ribbon_mesh(dec, R_, bvh, strip_map(KT["strip"]), lambda t: .30 + .045 * t.R, hang[T_[0], jb] @ V((0, -.05, 0)))
    RV = dec.v[kr:]
    # гирлянда: провод в меше Tree (тёмная хвоя общей картинки), лампочки через одну
    W_ = swag(T_, -PI2 + .6, .66, .92, .10, lambda d: 3 if d > 2.9 else 2, .34); wp = []
    for p, t in W_: n = outward(p); wp.append(p + n * (clear(bvh, p, n, .05) + .03))
    wp[0] -= outward(wp[0]) * .3; wp[-1] -= outward(wp[-1]) * .14
    uvw = (.125, PT.V("firA", .03)); vs, fs, nr = [], [], []
    for i, p in enumerate(wp):
        d_ = (wp[min(i + 1, len(wp) - 1)] - wp[max(i - 1, 0)]).normalized(); n = outward(p); s_ = d_.cross(n).normalized(); n = s_.cross(d_)
        for e in range(3): g = 2 * PI * e / 3 + PI2; o = s_ * math.cos(g) + n * math.sin(g); vs.append((p + o * .034, uvw)); nr.append(o)
        if i: a_ = 3 * i - 3; fs += [f for e in range(3) for f in ((a_ + e, a_ + 3 + (e + 1) % 3, a_ + (e + 1) % 3), (a_ + e, a_ + 3 + e, a_ + 3 + (e + 1) % 3))]
    # шары висят на петле и отклоняются наружу ровно настолько, чтобы не утонуть в ленте, проводе и хвое; не хватило наклона — шар чуть меньше
    tri = lambda n: [(i, i + 1, i + 2) for i in range(0, n, 3)]; BT = [(bvh, .0), (BVHTree.FromPolygons(RV, tri(len(RV))), .02), (BVHTree.FromPolygons([v[0] for v in vs], fs), .02)]; HC = []
    for t, j, n in PL:
        p = t.tip(j); f = V((p.x, p.y, 0)); u = f.normalized()
        if n == "bow": dec.put(KT[n], hang[t, j]); HC.append((hang[t, j] @ V((0, -.1, 0)), .30, p)); continue
        if n == "cane": dec.put(KT[n], at(p - u * .12 - UP * .09, f, 1.0 + .03 * t.R, 0, q.uniform(-.12, .12))); continue
        s0 = (.74 + .062 * t.R) * q.uniform(.94, 1.05) * (.92 if n.endswith("2") else 1); ro = q.uniform(-.06, .06); best = None
        for k_ in (1, .95, .9, .85):
            for a_ in range(0, 11):
                M = at(p - u * .10 - UP * .02, f, s0 * k_, -.04 * a_, ro); c = M @ V((0, 0, BC)); pen = max(R0 * s0 * k_ + g - b_.find_nearest(c)[3] for b_, g in BT); w = max(0, pen) * 10 + a_ * .02 + (1 - k_) * 3
                if best is None or w < best[0]: best = (w, M, c, k_, a_, pen)
        dec.put(KT[n], best[1]); HC += [(best[2], R0 * s0 * best[3], p), (best[1] @ V((0, 0, -.1)), .12, p)]
        if best[3] < 1 or best[5] > .01 or best[4] > 5: print("BALL", n, [round(x, 2) for x in best[2]], "scale", best[3], "tilt", round(best[4] * .04, 2), "still in", round(best[5], 3))
    c0 = {}; PT.add("Tree", vs, fs, nr, 1, want=None)
    d = PT.PARTS["Tree"]; bm_ = bulb_mesh(); B = [Out(), Out()]; ln = [0]
    for x, z in zip(wp, wp[1:]): ln.append(ln[-1] + (z - x).length)
    N_ = 2 * (900 // len(bm_["f"])); i = 0
    def spot(L_):
        i = max(i for i in range(len(wp) - 1) if ln[i] <= L_); return wp[i].lerp(wp[i + 1], (L_ - ln[i]) / (ln[i + 1] - ln[i]))
    for k in range(N_):
        L0 = ln[-1] * (k + .5) / N_; best = None
        for e in range(0, 14):                                                          # лампочка отъезжает по проводу от шара, петли, банта
            for sg in (1, -1):
                L_ = L0 + sg * e * .06; p = spot(L_); n = outward(p, .30 if k % 4 < 2 else .75); m_ = min((p + n * .17 - c).length - r_ - .2 for c, r_, _ in HC); w = max(0, -m_) * 10 + e * .06
                if best is None or w < best[0]: best = (w, p, n, m_)
        _, p, n, m_ = best; B[k % 2].put(bm_, Matrix.Translation(p - n * .01) @ UP.rotation_difference(n).to_matrix().to_4x4())
        if m_ < -.03: print("BULB close", [round(x, 2) for x in p], round(m_, 2))
    print("TREE PARTS", CNT, "wire", len(fs), "ribbon", 4 * (len(R_) - 1)); print("STRING", round(ln[-1], 1), "bulbs", N_)
    tm = PT.material("Models/TreesPainted/T_Trees.png"); me = bpy.data.meshes.new("Tree"); me.from_pydata(d["v"], [], d["f"]); uv = me.uv_layers.new(name="UVMap")
    for l in me.loops: uv.data[l.index].uv = d["uv"][l.vertex_index]
    me.shade_smooth(); me.normals_split_custom_set([d["n"][l.vertex_index] for l in me.loops]); me.materials.append(tm); O = [finish("Tree", me), dec.mesh("Decor", mat)]
    for n, o, c in (("BulbsA", B[0], (1, .72, .22)), ("BulbsB", B[1], (1, .16, .22))): m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = 1; O.append(o.mesh(n, m))
    # паспорт: оси Roblox (x = -x, y = z, z = y), центр от нуля на земле
    J, rows = [], []; lim = dict(Tree=4500, Decor=7000, BulbsA=900, BulbsB=900)
    for o in O:
        P = [v.co for v in o.data.vertices]; lo, hi = (V([g(p[i] for p in P) for i in range(3)]) for g in (min, max)); c, s = (lo + hi) / 2, hi - lo; n = len(o.data.polygons); assert all(len(p.vertices) == 3 for p in o.data.polygons); print("MESH", o.name, n, "OVER" if n > lim[o.name] else "", [round(x, 2) for x in s])
        J.append(dict(name=o.name, tris=n, size=[round(x, 3) for x in (s.x, s.z, s.y)], center=[round(x, 3) + 0.0 for x in (-c.x, c.z, c.y)], texture={"Tree": "Models/TreesPainted/T_Trees.png", "Decor": f"Models/NewYearTreePainted/T_{NAME}.png"}.get(o.name))); rows.append(f"{o.name}|{-c.x:.3f},{c.z:.3f},{c.y:.3f}|{s.x:.3f},{s.z:.3f},{s.y:.3f}|{n}")
    json.dump(dict(note="Новогодняя ёлка; размеры и центры в осях Roblox от точки на земле под стволом. Нарядная сторона: -Z. Звезда плоская, её лицо смотрит в +X -Z (45°) и в обратную сторону: ставить -Z к дороге так, чтобы игроки подъезжали со стороны +X", tris=sum(m["tris"] for m in J), meshes=J), open(os.path.join(D, "newyear_tree.json"), "w", encoding="utf8"), ensure_ascii=False, indent=1)
    bpy.context.preferences.filepaths.save_version = 0; bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(D, NAME + ".blend"))); bpy.ops.file.make_paths_relative(); bpy.ops.wm.save_mainfile()
    # FBX как у paint_export.py; общая картинка деревьев внутрь не кладётся (она уже есть в игре)
    nt = tm.node_tree; [nt.nodes.remove(x) for x in list(nt.nodes) if x.type == 'TEX_IMAGE']; im.filepath = os.path.abspath(os.path.join(D, f"T_{NAME}.png")); os.makedirs(os.path.join(D, "fbx"), exist_ok=True); out = os.path.abspath(os.path.join(D, "fbx", NAME + ".fbx"))
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in O]; bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False, path_mode='COPY', embed_textures=True)
    open(out[:-4] + ".txt", "w").write("\n".join(rows)); print("DONE")
if __name__ == "__main__": AR = sys.argv[sys.argv.index("--") + 1:]; main(AR[0], "geo" in AR[1:])
