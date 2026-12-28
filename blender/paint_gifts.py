"""Подарки новогоднего события: собирать по миру и везти на санях в лагерь. Рисованный стиль, одна сетка и одна картинка 512 на модель.
blender --background --factory-startup --python blender/paint_gifts.py -- Models/GiftsPainted [Модель,Модель]
Потом: paint_export.py -- Models/GiftsPainted Models/GiftsPainted/fbx/Имя.fbx Имя ; снимки — paint_gifts_view.py
Точка опоры — середина низа, 1 единица = 1 stud. Подарки падают и катятся, поэтому дно тоже раскрашено и лента идёт под ним."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_rolegear as RG
from paint_rolegear import *
A = RG.A
PAPER_R, PAPER_B, PAPER_G = C(206, 38, 48), C(18, 122, 158), C(248, 172, 38)
CRM, HONEY, BRZ = C(255, 244, 218), C(250, 200, 92), C(178, 100, 40)
RIB_R, RIB_G = C(214, 40, 50), C(20, 92, 62)

# ---------------------------------------------------------------- коробка и лента по ней
class Box:
    """мягкая коробка x * y * z, низ на z0. Линии сетки идут по краям ленты (cx, cy — где лента, w — её полуширина), поэтому лента лежит точно по граням"""
    def __init__(s, x, y, z, r, w, puff=.04, z0=0, cx=0, cy=0, twist=0, mid=True, top=True, bottom=True, inner=None):
        s.h = V((x / 2, y / 2, z / 2)); s.r, s.w, s.puff, s.z0, s.c, s.twist, s.top, s.bottom, s.inner = r, w, puff, z0, (cx, cy), twist, top, bottom, inner
        f = lambda h, m: [-h, r - h, *m, h - r, h]; s.tx, s.ty = f(s.h.x, (cx - w, cx + w)), f(s.h.y, (cy - w, cy + w)); s.tz = f(s.h.z, (0,) if mid else ())
        if not top: s.tz = s.tz[:-1]
    def at(s, p, o=0):
        """точка куба -> точка мягкой коробки, o — наружу"""
        h, r = s.h, s.r; q = V([max(r - h[i], min(h[i] - r, p[i])) for i in range(3)]); d = V(p) - q; c = q + (d.normalized() * (r + o) if d.length > 1e-6 else d); e = c.copy(); B = lambda i: max(0, 1 - (c[i] / h[i]) ** 2) ** .7
        for a in range(3):
            if a == 2 and c.z < 0: continue                                              # дно ровное: подарок стоит
            b, g = [i for i in range(3) if i != a]; e[a] += s.puff * B(b) * B(g) * min(1, abs(c[a]) / h[a]) ** 4 * (1 if c[a] > 0 else -1)
        t = s.twist * c.z / h.z; e += V((math.sin(c.z * 3 + c.y * 2), math.sin(c.x * 3 + 1), 0)) * s.puff * .18
        return V((e.x * math.cos(t) - e.y * math.sin(t), e.x * math.sin(t) + e.y * math.cos(t), e.z + h.z + s.z0))
    def mesh(s):
        bm = bmesh.new(); vs = {}
        def v(i, j, k):
            if (i, j, k) not in vs: vs[i, j, k] = bm.verts.new(s.at((s.tx[i], s.ty[j], s.tz[k])))
            return vs[i, j, k]
        nx, ny, nz = len(s.tx) - 1, len(s.ty) - 1, len(s.tz) - 1
        for i in range(nx):
            for j in range(ny):
                if s.top: bm.faces.new((v(i, j, nz), v(i + 1, j, nz), v(i + 1, j + 1, nz), v(i, j + 1, nz)))
                if s.bottom or not (0 < i < nx - 1 and 0 < j < ny - 1): bm.faces.new((v(i, j, 0), v(i, j + 1, 0), v(i + 1, j + 1, 0), v(i + 1, j, 0)))
        for k in range(nz):
            for i in range(nx): bm.faces.new((v(i, 0, k), v(i + 1, 0, k), v(i + 1, 0, k + 1), v(i, 0, k + 1))); bm.faces.new((v(i, ny, k), v(i, ny, k + 1), v(i + 1, ny, k + 1), v(i + 1, ny, k)))
            for j in range(ny): bm.faces.new((v(0, j, k), v(0, j, k + 1), v(0, j + 1, k + 1), v(0, j + 1, k))); bm.faces.new((v(nx, j, k), v(nx, j + 1, k), v(nx, j + 1, k + 1), v(nx, j, k + 1)))
        return bm
    def band(s, axis, t, part="loop"):
        """лента вокруг коробки в плоскости x = cx (axis 0) или y = cy (axis 1); t — толщина. part: loop — кругом, cap — по крышке до её низа, cup — от верха вниз и под дном"""
        U = (s.ty, s.tx)[axis]; Z = s.tz; hz = s.h.z; up = [(U[-1], z) for z in Z[1:]]; dn = [(U[0], z) for z in Z[::-1][1:]]; tp = [(u, hz) for u in U[::-1][1:]]; bt = [(u, -hz) for u in U[1:]]
        P = {"loop": up + tp + dn + bt, "cap": [(U[-2], -hz), (U[-1], -hz)] + up + tp + dn + [(U[1], -hz)], "cup": [(U[0], z) for z in Z[::-1]] + bt + up}[part]
        bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []; d = 0; c = s.c[axis]
        for i, (u, z) in enumerate(P):
            p = lambda e, o: s.at((c + e * s.w, u, z) if axis == 0 else (u, c + e * s.w, z), o); d += (p(0, 0) - s.at((c, *P[i - 1]) if axis == 0 else (P[i - 1][0], c, P[i - 1][1]))).length if i else 0
            g.append([(bm.verts.new(p(e, o)), d, q) for e, o, q in ((-1, -.02, 0), (-1, t, .001), (1, t, .999), (1, -.02, 1))])
        if part == "loop": g.append([(a[0], d + .05, a[2]) for a in g[0]])
        for a, b in zip(g, g[1:]):
            for j in range(3):
                q = (a[j], a[j + 1], b[j + 1], b[j]); f = bm.faces.new([x[0] for x in q])
                for l, x in zip(f.loops, q): l[W] = (x[1], x[2], 0)
        bm.normal_update(); m = sum((v.co for v in bm.verts), V()) / len(bm.verts)
        if sum(f.normal.dot(f.calc_center_median() - m) * f.calc_area() for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return bm

def satin(P, H, t, notch=0):
    """пухлая лента вдоль P: H(доля) — вектор полуширины, t — толщина посередине, к краям тоньше; notch — вырез ласточкиным хвостом. W = (доля длины, доля поперёк, 0)"""
    P = [V(p) for p in P]; n = len(P); bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []
    for i, p in enumerate(P):
        T_ = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); h = V(H(i / (n - 1))); N = T_.cross(h).normalized() * t / 2; c = p - T_ * (notch if i == n - 1 else 0)
        g.append([(bm.verts.new(q), i / (n - 1), w) for q, w in ((p + h + N * .5, 0), (c + N, .5), (p - h + N * .5, 1), (p - h - N * .5, 1), (c - N, .5), (p + h - N * .5, 0))])
    def face(q):
        f = bm.faces.new([x[0] for x in q])
        for l, x in zip(f.loops, q): l[W] = (x[1], x[2], 0)
    for a, b in zip(g, g[1:]):
        for j in range(6): face((a[j], a[(j + 1) % 6], b[(j + 1) % 6], b[j]))
    for r in (g[0], g[-1]): face((r[0], r[1], r[4], r[5])); face((r[1], r[2], r[3], r[4]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def loop_(a, L_, up, wd, t, n=7, lift=0.0, lean=0.0):
    """петля банта от узла в сторону a: длина L_, высота up, ширина на конце 2 * wd"""
    d, sd = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0)); K_ = [(0, .02), (.5, -.02 + lift * .5), (.9, .16 + lift), (1.0, .5 + lift), (.8, .9 + lift), (.42, .86 + lift * .5), (0, .38)]
    Q = smooth_path([d * L_ * x + V((0, 0, up * z)) + sd * lean * x for x, z in K_], 6); s = [0]
    for p, q in zip(Q, Q[1:]): s.append(s[-1] + (q - p).length)
    P = [Q[min(range(len(Q)), key=lambda j: abs(s[j] - s[-1] * i / n))] for i in range(n + 1)]
    return satin(P, lambda u: sd * wd * (.36 + .64 * math.sin(PI * u) ** .7), t)
def tail(pts, w0, w1, t, notch, n=4):
    Q = smooth_path(pts, 4); P = [Q[round(i * (len(Q) - 1) / n)] for i in range(n + 1)]; d = V((Q[-1].x - Q[0].x, Q[-1].y - Q[0].y, 0)).normalized(); sd = V((-d.y, d.x, 0)); return satin(P, lambda u: sd * (w0 + (w1 - w0) * u), t, notch)
def knot(x, y, z):
    return pillow(x, y, z, 3.2, 2)

# ---------------------------------------------------------------- рисунок
def ribbon_fn(hemc, at=.1, w=.055, velvet=False):
    """лента вокруг коробки: кайма у краёв, тонкие нити"""
    def g(k):
        e = np.minimum(k.W[:, 1], 1 - k.W[:, 1]); k.shadow(sm(.1, .7, noise(k.P, .9, 3)) * (.35 if velvet else .18)); k.glow(sm(-.1, -.7, noise(k.P, .9, 3)) * (.3 if velvet else .25)); k.over(hemc, line(e - at, w))
    return g
def bow_fn(hemc, at=.11, w=.05, a=.45):
    """бант: кайма и складки, что расходятся от узла"""
    def g(k):
        u, v = k.W[:, 0], k.W[:, 1]; e = np.minimum(v, 1 - v); q = np.minimum(u, 1 - u); f = np.cos(v * 2 * PI * 3); k.shadow(sm(.0, 1, f) * sm(.34, .04, q) * a); k.glow(sm(-.1, -1, f) * sm(.34, .04, q) * a); k.glow(sm(.2, .5, q) * line(v - .5, .3) * .35); k.over(hemc, line(e - at, w))
    return g
def knot_fn(a=.4): return lambda k: (k.shadow(sm(.2, 1, np.cos(k.l[:, 0] * 46 + 2 * np.sin(k.l[:, 2] * 14))) * a), k.glow(sm(-.2, -1, np.cos(k.l[:, 0] * 46 + 2 * np.sin(k.l[:, 2] * 14))) * a))
def face_uv(k, c):
    """(ось грани, u, v): u, v — плоские координаты на грани от середины коробки"""
    p = k.l - np.float32(c); n = np.argmax(np.abs(k.NL), 1); return n, np.where(n == 0, p[:, 1], p[:, 0]), np.where(n == 2, p[:, 1], p[:, 2])
def flake_d(x, y, r, rot=0.0, w=.095):
    """снежинка: < 0 внутри"""
    q = np.hypot(x, y); a = np.arctan2(y, x) + rot; a = ((a / (PI / 3) + .5) % 1 - .5) * PI / 3; u, v = q * np.cos(a), np.abs(q * np.sin(a)); w = w * r; d = np.maximum(v - w, u - r)
    d = np.minimum(d, np.maximum(np.abs((u - .5 * r) - v) * .707 - w * .8, v - .3 * r)); return np.minimum(d, u - .24 * r)
def crumple(k, a=1.0):
    """бумага: широкие мягкие заломы"""
    n = noise(k.P, .42, 4); k.shadow(sm(.1, .8, n) * .28 * a); k.glow(sm(-.1, -.8, n) * .3 * a); q = np.abs(noise(k.P, .55, 9)); k.glow(sm(.07, .0, q) * .16 * a)

# ---------------------------------------------------------------- модели
def GiftRed():
    gear("GiftRed", "Красный подарок: снежинки, медовая лента", 512, smooth=75); t = .03; X, H_ = 1.12, .97; b = Box(X, X, H_, .1, .115, .05, t, twist=.05)
    F = [(.31, .17, .165, .2), (-.31, -.14, .165, .5), (.3, -.23, .1, .1), (-.3, .23, .1, .3)]; D = [(.17, -.06), (.44, -.06), (-.44, .08), (-.17, .08), (.43, -.36), (-.18, -.35), (.17, .36), (-.43, .36)]
    def paper(k):
        crumple(k); n, u, v = face_uv(k, (0, 0, t + H_ / 2)); m = np.where(np.isin(n, (0,)), -1.0, 1.0) * np.where(np.where(n == 2, 0, np.take_along_axis(k.NL, n[:, None], 1)[:, 0]) < 0, -1, 1); u = u * m; d = np.full(len(u), 9.0)
        k.shadow(sm(.2, .12, np.abs(np.where(n == 2, np.minimum(np.abs(u), np.abs(v)), u))) * .3)
        for x, y, r, rot in F: d = np.minimum(d, flake_d(u - x, v - y, r, rot) + 9 * (n == 2))
        for x, y in D: d = np.minimum(d, np.hypot(u - x, v - y) - .032 + 9 * (n == 2))
        for x, y, rot in ((.36, .33, .2), (-.36, -.33, .5), (.35, -.35, 0), (-.35, .35, .4)): d = np.minimum(d, flake_d(u - x, v - y, .125, rot) + 9 * (n != 2))
        k.shadow(sm(.03, .0, d) * .3); k.over(CRM, sm(.006, -.006, d))
    A(PAPER_R, b.mesh(), kind="matte", fn=paper, dens=1.1)
    for ax, th in ((0, t), (1, t * .55)): A(HONEY, b.band(ax, th), kind="matte", fn=ribbon_fn(C(255, 240, 196), .14, .06), dens=1.0)
    z = t + H_ + .06; f = bow_fn(C(255, 240, 196), .13, .06)
    for a, L_, up, wd in ((.45, .5, .31, .17), (.45 + PI, .5, .31, .17), (.45 + PI2, .4, .25, .15), (.45 - PI2, .4, .25, .15)): A(HONEY, loop_(a, L_, up, wd, .055, 7), (0, 0, z - .01), kind="matte", fn=f, dens=1.0)
    for a in (-.42, PI - .42): c, s = math.cos(a), math.sin(a); A(HONEY, tail([(c * .05, s * .05, z + .03), (c * .25, s * .25, z + .06), (c * .4, s * .4, z + .015), (c * .53, s * .53, z + .0)], .07, .12, .045, .08, 3), kind="matte", fn=f, dens=.9)
    A(HONEY, knot(.25, .25, .21), (0, 0, z + .1), (0, 0, .45), kind="matte", fn=knot_fn(), dens=1.0)

def GiftBlue():
    gear("GiftBlue", "Синий подарок: полосы, красная лента, бирка", 512, smooth=75); t = .03; X, Y_, H_ = 1.65, 1.03, .6; cx = -.26; b = Box(X, Y_, H_, .09, .105, .045, t, cx=cx, twist=-.03)
    def paper(k):
        crumple(k, .8); p = k.l; x, y, zz = p[:, 0], p[:, 1], p[:, 2]; s = (x + .5 * zz) / .27; q = np.abs((s + 40) % 1 - .5); k.over(CRM, sm(.155, .13, q)); k.over(C(120, 206, 220), line(q - .3, .035) * .9)
        # торцы — бумага сложена конвертом: гладкая, с треугольным клапаном
        e = sm(-.006, .006, np.abs(x) - X / 2 + .055); k.over(PAPER_B, e); f = (zz - t - .05) * .72 - np.abs(np.abs(y) - Y_ / 2 + .04) * .72; k.glow(e * sm(-.008, .008, f) * .3); k.shadow(e * sm(-.07, 0, f) * sm(.006, -.006, f) * .6); k.over(C(150, 216, 226), e * line(f - .012, .016) * .8)
        k.shadow(sm(.2, .11, np.minimum(np.abs(p[:, 0] - cx), 9 * (np.abs(k.NL[:, 1]) > .7) + np.abs(p[:, 1]))) * .25)
    A(PAPER_B, b.mesh(), kind="matte", fn=paper, dens=1.1)
    for ax, th in ((0, t), (1, t * .55)): A(RIB_R, b.band(ax, th), kind="matte", fn=ribbon_fn(C(255, 128, 108), .15, .06), dens=1.0)
    z = t + H_ + .06; f = bow_fn(C(255, 128, 108), .13, .055)
    for a, L_, up in ((.3, .54, .29), (.3 + PI, .5, .27)): A(RIB_R, loop_(a, L_, up, .19, .06, 7), (cx, 0, z - .01), kind="matte", fn=f, dens=1.0)
    for a, L_ in ((-.95, .62), (-2.0, .54), (1.75, .5)): c, s = math.cos(a), math.sin(a); A(RIB_R, tail([(cx + c * .05, s * .05, z + .05), (cx + c * L_ * .4, s * L_ * .4, z + .08), (cx + c * L_ * .75, s * L_ * .75, z + .02), (cx + c * L_, s * L_, z + .012)], .075, .115, .045, .07, 3), kind="matte", fn=f, dens=.9)
    A(RIB_R, knot(.2, .3, .24), (cx, 0, z + .09), (0, .0, .3), kind="matte", fn=knot_fn(), dens=1.0)
    # бирка
    P = [(-.2, -.06), (-.13, -.125), (.2, -.125), (.2, .125), (-.13, .125), (-.2, .06)]; bm = bmesh.new(); lo, hi = ([bm.verts.new((x, y, zz)) for x, y in P] for zz in (-.02, .02)); bm.faces.new(hi); bm.faces.new(lo[::-1]); [bm.faces.new((lo[i], lo[(i + 1) % 6], hi[(i + 1) % 6], hi[i])) for i in range(6)]
    def tag(k): x, y = k.l[:, 0], k.l[:, 1]; k.over(C(226, 188, 128), sm(.095, .105, np.maximum(np.abs(y), np.abs(x - .03) - .065)) * .85); k.over(BRZ, sm(.034, .026, np.hypot(x + .135, y))); k.over(RIB_R, sm(.006, -.006, star_d(y, x - .055, .078)))
    A(CRM, bm, (.42, -.2, z + .035), (.0, .1, -.42), kind="matte", fn=tag, dens=1.5)
    A(C(150, 92, 52), tube([(cx + .06, -.02, z + .07), (.02, -.1, z + .1), (.2, -.12, z + .09), (.31, -.15, z + .055)], .018, 4, 1), kind="matte", dens=.6)

def GiftGold():
    gear("GiftGold", "Золотой подарок (редкий): крышка, бархатная лента, бубенец", 512, smooth=75); t = .03; w = .115; b = Box(.95, .95, 1.06, .08, w, .035, t, twist=.03, mid=False, top=False); zl = t + .86; l = Box(1.05, 1.05, .28, .06, w, .035, zl, twist=.0, mid=False, bottom=False)
    def paper(k):
        crumple(k, .7); n, u, v = face_uv(k, (0, 0, .46)); c = .36; p, q = (u + v) / c, (u - v) / c; e = np.minimum(np.abs((p + 40.5) % 1 - .5), np.abs((q + 40.5) % 1 - .5)); k.over(C(206, 112, 30), line(e, .055) * .85); k.over(C(255, 214, 110), line(e - .1, .05) * .5)
        i, j = np.floor(p + 40) + .5 - 40, np.floor(q + 40) + .5 - 40; x, y = (i + j) * c / 2, (i - j) * c / 2; k.over(CRM, sm(.006, -.006, star_d(u - x, v - y, .07)) * (np.abs(x) < .4) * (np.abs(x) > .1))
        k.shadow(sm(zl - .14, zl, k.l[:, 2]) * .45)
    A(PAPER_G, b.mesh(), kind="matte", fn=paper, dens=1.1)
    def lid(k): crumple(k, .7); zz = k.l[:, 2]; k.over(C(206, 104, 28), (np.abs(k.NL[:, 2]) < .7) * line(zz - zl - .075, .035) * .9); k.over(C(255, 226, 130), (np.abs(k.NL[:, 2]) < .7) * line(zz - zl - .125, .03) * .8)
    A(C(255, 188, 56), l.mesh(), kind="matte", fn=lid, dens=1.05)
    for ax, th in ((0, t), (1, t * .55)): A(RIB_G, b.band(ax, th, "cup"), kind="felt", fn=ribbon_fn(HONEY, .1, .05, True), dens=.95); A(RIB_G, l.band(ax, th, "cap"), kind="felt", fn=ribbon_fn(HONEY, .1, .05, True), dens=.95)
    z = zl + .28 + .06; f = bow_fn(HONEY, .1, .045, .6)
    for a, L_, up, wd in ((0, .55, .4, .2), (PI, .55, .4, .2), (PI2, .47, .33, .18), (-PI2, .47, .33, .18)): A(RIB_G, loop_(a + .4, L_, up, wd, .065, 6 if L_ > .5 else 5), (0, 0, z - .01), kind="felt", fn=f, dens=1.0)
    for a in (-.4, PI - .4): c, s = math.cos(a), math.sin(a); A(RIB_G, tail([(c * .05, s * .05, z + .03), (c * .3, s * .3, z + .06), (c * .52, s * .52, z + .0), (c * .575, s * .575, z - .21)], .075, .125, .045, .08, 3), kind="felt", fn=f, dens=.9)
    A(RIB_G, knot(.27, .27, .2), (0, 0, z + .1), (0, 0, .4), kind="felt", dens=.8)
    def bell(k):
        zz, r = k.l[:, 2] / .17, np.hypot(k.l[:, 0], k.l[:, 1]) / .17; k.over(C(255, 240, 180), sm(.5, .95, k.N @ np.array([-.45, -.6, .66])) * .8); k.over(C(230, 130, 50), sm(.1, -.8, zz) * .6); k.over(BRZ, line(np.abs(zz + .08) - .1, .05) * .9); x, y = np.abs(k.l[:, 0]) / .17, np.abs(k.l[:, 1]) / .17; top = zz > .1; k.over(C(84, 44, 34), top * np.maximum(sm(.1, .06, np.minimum(x, y)) * sm(.62, .56, r), sm(.16, .12, np.hypot(np.maximum(x, y) - .6, np.minimum(x, y)))))
    A(C(255, 196, 66), ball(.175, 9, 5), (0, 0, z + .28), (.5, 0, .4), kind="matte", fn=bell, dens=1.3)

ALL = {f.__name__: f for f in (GiftRed, GiftBlue, GiftGold)}
if __name__ == "__main__": run(ALL)
