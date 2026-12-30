"""Аптечка полярника (очень редкая): кремовый чемоданчик на длинной стороне, кожаные углы, латунные застёжки, сердце со снежинкой. Рисованный стиль, одна сетка и одна картинка 512.
blender --background --factory-startup --python blender/paint_medkit.py -- Models/MedkitPainted
Потом: paint_export.py -- Models/MedkitPainted Models/MedkitPainted/fbx/Medkit.fbx Medkit ; снимки — paint_medkit_view.py
Точка опоры — середина низа, 1 единица = 1 stud, перёд -Y, ручка вверху. Знак — сердце, а не красный крест: крест охраняется законом."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_rolegear as RG
from paint_rolegear import *
from paint_gifts import flake_d
A = RG.A
CASE, HIDE, GRIP, BRASS, HEART = C(255, 242, 214), C(98, 50, 32), C(150, 78, 40), C(250, 172, 40), C(226, 30, 46)
WEAR, THREAD, BRZ, SHINE = C(206, 156, 98), C(236, 190, 124), C(158, 80, 28), C(255, 236, 150)
HX, HZ, D, Z0, RC, B = .82, .51, .28, .03, .2, .085; ZC, TOP = Z0 + HZ, Z0 + 2 * HZ                     # полуразмеры коробки, радиус угла спереди, фаска
DEG = PI / 180

# ---------------------------------------------------------------- форма чемоданчика
def outline(leg=None, corner=None, n=4):
    """[(точка (x, z), нормаль)] по контуру: весь контур или один угол с прямыми хвостами leg = (по бокам, по верху и низу)"""
    P = []
    for c in range(4) if corner is None else (corner,):
        sx, sz = ((1, 1), (-1, 1), (-1, -1), (1, -1))[c]; m = V((sx * (HX - RC), ZC + sz * (HZ - RC))); q = [(m + RC * V((math.cos(a), math.sin(a))), V((math.cos(a), math.sin(a)))) for a in [(c * 90 + 90 * i / n) * DEG for i in range(n + 1)]]
        if leg: a, b = q[0], q[-1]; t = lambda v: V((-v.y, v.x)); u, w = leg if c % 2 == 0 else leg[::-1]; q = [(a[0] - t(a[1]) * u, a[1])] + q + [(b[0] + t(b[1]) * w, b[1])]
        P += q
    return P
def skin(p, n, side, phi, o=0):
    """точка на боку (phi 0), фаске и лицевой грани (phi 90); side -1 — перёд, o — наружу"""
    q = p + n * (-B + (B + o) * math.cos(phi)); return V((q.x, side * (D - B + (B + o) * math.sin(phi)), q.y))
def puffy(x, z): return .028 * max(0, 1 - (x / HX) ** 2) ** .8 * max(0, 1 - ((z - ZC) / HZ) ** 2) ** .8
def rings(R, cap=True, closed=True):
    bm = bmesh.new(); g = [[bm.verts.new(p) for p in r] for r in R]; n = len(R[0])
    for a, b in zip(g, g[1:]): [bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])) for i in range(n if closed else n - 1)]
    if cap: bm.faces.new(g[0]); bm.faces.new(g[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def case():
    P = outline(); inner = lambda s, k: [V((p.x * k, s * (D + puffy(p.x * k, ZC + (p.y - ZC) * k)), ZC + (p.y - ZC) * k)) for p, _ in P]
    return rings([inner(-1, .62)] + [[skin(p, n, -1, f * DEG) for p, n in P] for f in (90, 45, 0)] + [[skin(p, n, 1, f * DEG) for p, n in P] for f in (0, 45, 90)] + [inner(1, .62)])
def around(P, prof):
    """поясок по контуру: prof [(y, наружу)]"""
    return rings([[V(((p + n * o).x, y, (p + n * o).y)) for p, n in P] for y, o in prof], cap=False)
def cap(corner, side, o=.03, leg=(.13, .055)):
    """кожаный угол на одной половине: бок, фаска и закруглённый язык на лицевой грани. W = (длина вдоль, номер ряда, расстояние до края поперёк) в stud"""
    P = outline(leg, corner); n = len(P) - 1; s = [0]
    for a, b in zip(P, P[1:]): s.append(s[-1] + (b[0] - a[0]).length)
    a, b = (skin(*P[i], side, PI2, o) for i in (0, -1)); c = sum((skin(*q, side, PI2, o) for q in P[2:5]), V()) / 3; inw = ((a + b) / 2 - c); inw.y = 0; inw.normalize()
    def row(j, i, d):
        t = s[i] / s[-1]
        if j == 0: q = P[i][0] + P[i][1] * d; return V((q.x, side * .062, q.y))
        if j < 4: return skin(*P[i], side, (0, 45, 90)[j - 1] * DEG, d)
        q = a.lerp(b, t) + inw * (.03 + .075 * math.sin(PI * t)); q.y = side * (D + d + puffy(q.x, q.z)); return q
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); F = [[bm.verts.new(row(j, i, o)) for i in range(n + 1)] for j in range(5)]
    E = [(0, i) for i in range(n + 1)] + [(j, n) for j in range(1, 5)] + [(4, i) for i in range(n - 1, -1, -1)] + [(j, 0) for j in range(3, 0, -1)]; G_ = [bm.verts.new(row(j, i, -.012)) for j, i in E]
    def face(q):
        f = bm.faces.new([x[0] for x in q])
        for l, x in zip(f.loops, q): l[W] = x[1]
    w = lambda j, i: (s[i], j, (0, D - B - .062, D - B, (F[3][i].co - F[4][i].co).length, 0)[j])
    for j in range(4):
        for i in range(n): face([(F[y][x], w(y, x)) for y, x in ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))])
    for k in range(len(E)):
        m = (k + 1) % len(E); face([(F[E[k][0]][E[k][1]], w(*E[k])), (G_[k], w(*E[k])), (G_[m], w(*E[m])), (F[E[m][0]][E[m][1]], w(*E[m]))])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def strap(x, w, o, down):
    """латунная скоба через верх: с лицевой грани на заднюю"""
    p, n = V((x, TOP)), V((0, 1)); half = lambda s, d: [skin(p, n, s, f * DEG, d) for f in (90, 60, 30, 0)]
    def path(d): f, b = half(-1, d), half(1, d); e = lambda q, s: V((x, s * (D + d + puffy(x, q.z - down)), q.z - down)); return [e(f[0], -1)] + f + b[::-1] + [e(b[0], 1)]
    U, L = path(o), path(-.015); m = len(U) - 1; X = lambda u, k: V(((u - .5) * w * k, 0, 0)); return grid(lambda u, v: U[round(v * m)] + X(u, 1), lambda u, v: L[round(v * m)] + X(u, 1.08), 1, m)
def heart(n=26):
    """контур сердца высотой ~1, середина в нуле: [(x, z)]"""
    P = []
    for i in range(n): t = 2 * PI * i / n; P.append((16 * math.sin(t) ** 3 / 32, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t) + 2.5) / 32))
    return P
def hrings(L, w, cap_=False):
    """кольца по сердцу: L [(масштаб, наружу от грани)], перёд в -Y"""
    H = heart(); R = [[V((x * w * k, -(D + .02 + y), z * w * k)) for x, z in H] for k, y in L]; bm = rings(R, cap=False)
    if cap_:
        bm.verts.ensure_lookup_table(); n = len(H); r = [bm.verts[len(bm.verts) - n + i] for i in range(n)]; c = bm.verts.new((0, -(D + .02 + cap_), 0)); [bm.faces.new((r[i], r[(i + 1) % n], c)) for i in range(n)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.y * f.calc_area() for f in bm.faces) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm

# ---------------------------------------------------------------- рисунок
def rr(x, z, hx, hz, r): qx, qz = np.abs(x) - hx + r, np.abs(z) - hz + r; return np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - r
TURN = np.array(Euler((.7, .5, .9)).to_matrix(), np.float32)                                                      # шум наискось к граням: без квадратных пятен
def case_fn(k):
    p = k.l; x, y, z = p[:, 0], p[:, 1], p[:, 2] - ZC; face = np.abs(k.NL[:, 1]) > .8; n = noise(k.P, .55, 3); k.shadow(sm(.15, .8, n) * .16); k.glow(sm(-.1, -.8, n) * .3)
    d = rr(x, z, HX, HZ, RC)
    t = np.arctan2(np.abs(y) - D + B, d + B); on = (np.abs(y) > D - B - .01) * (d > -B - .01)                                                        # потёртость идёт по самой фаске
    k.over(WEAR, on * sm(.7, .05, np.abs(t - PI / 4) + .3 * fbm(k.P @ TURN, 1.7, 8)) * sm(-.2, .5, fbm(k.P @ TURN, .9, 5)) * .5)
    k.over(BRZ, sm(.2, .8, fbm(k.P @ TURN, 1.1, 11)) * sm(-.24, -.1, d) * sm(-B * .4, -B * 1.3, d) * face * .16)
    a = np.where(np.abs(x) / HX > np.abs(z) / HZ, z, x); k.shadow(face * line(d + .125, .022) * .3); k.over(C(190, 116, 62), face * line(d + .125, .014) * ((a / .085 + 40) % 1 < .62))      # строчка
def low(col, a):
    """низ после общей тени: тёплый цвет вместо лилового — чемоданчик катается, дно видно"""
    def f(k): k.over(col[None] * (.6 + .4 * k.ao[:, None]), sm(.0, -.85, k.N[:, 2]) * a)
    ITEMS[CUR[0]]["parts"][-1]["late"] = f
def tongue_edge():
    """край кожаного языка на лицевой грани, угол 0: [(x, z - ZC)] — тот же расчёт, что в cap()"""
    P = outline((.13, .055), 0); s = [0]
    for a, b in zip(P, P[1:]): s.append(s[-1] + (b[0] - a[0]).length)
    f = lambda i: skin(*P[i], 1, PI2, .03); a, b = f(0), f(-1); c = sum((f(i) for i in (2, 3, 4)), V()) / 3; inw = (a + b) / 2 - c; inw.y = 0; inw.normalize()
    return [((q := a.lerp(b, i / 24) + inw * (.03 + .075 * math.sin(PI * i / 24))).x, q.z - ZC) for i in range(25)]
def along(x, z, L):
    """расстояние до ломаной и длина вдоль неё"""
    best, at, s = np.full(len(x), 9., np.float32), np.zeros(len(x), np.float32), 0
    for (ax, az), (bx, bz) in zip(L, L[1:]):
        l = math.hypot(bx - ax, bz - az); t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / l ** 2, 0, 1); d = np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az)); m = d < best; best[m] = d[m]; at[m] = s + t[m] * l; s += l
    return best, at
def hide_fn(k):
    n = noise(k.P, 1.0, 3); k.over(C(150, 86, 50), sm(.0, -.7, n) * .55); k.shadow(sm(.1, .8, n) * .4); u, v, ev = k.W.T; eu = np.minimum(u, u.max() - u); e = np.minimum(eu, ev)
    x, y, z = np.abs(k.l[:, 0]), np.abs(k.l[:, 1]), np.abs(k.l[:, 2] - ZC); face = y > D - .004; q = np.where(ev < eu, u, y)
    r, at = along(x, z, tongue_edge()); cut = np.minimum(z - HZ + RC + .13, x - HX + RC + .055); e = np.where(face, np.minimum(r, np.maximum(cut, 0)), e); zc = z - HZ + RC + .13; q = np.where(face, np.where(cut < r, np.where(zc < x - HX + RC + .055, x, z), at), q)      # на лицевой грани — по настоящему краю языка
    k.over(C(190, 124, 72), sm(.022, .0, e) * .8); k.over(THREAD, line(e - .042, .013) * (q / .062 % 1 < .62) * .95)
def brass_fn(k):
    n = noise(k.P, 1.1, 4); k.over(SHINE, sm(.45, .98, k.N @ np.float32([-.45, -.6, .66])) * .6); k.over(C(222, 128, 44), sm(-.1, -.9, k.N[:, 2]) * .5); k.over(BRZ, sm(.25, .8, n) * .35); k.glow(sm(-.2, -.8, n) * .35)
def clasp_fn(k):
    brass_fn(k); x = np.abs(k.W[:, 0] - .5); k.over(BRZ, line(x - .36, .06) * .8); k.over(SHINE, line(x - .29, .05) * .6)
def latch_fn(k):
    brass_fn(k); x, y, t = k.l[:, 0], k.l[:, 1], k.NL[:, 2] > .7; k.over(BRZ, t * line(rr(x, y, .085, .1, .03), .018) * .9); k.over(C(84, 44, 30), t * np.maximum(sm(.03, .022, np.hypot(x, y - .025)), (np.abs(x) < .012) * (y < .025) * (y > -.055)))
def grip_fn(k):
    u = k.W[:, 0]; s = u / max(float(u.max()), 1e-6); n = noise(k.P, 1.1, 6); k.shadow(sm(.1, .8, n) * .35); k.glow(sm(-.1, -.8, n) * .35); k.over(C(214, 140, 80), sm(.5, 1, k.N[:, 2]) * .45); k.over(THREAD, line(np.abs(k.l[:, 1]) - .034, .012) * ((s * 15) % 1 < .62) * (k.NL[:, 2] > 0) * .9)
def heart_fn(k):
    x, z = k.l[:, 0], k.l[:, 2]; n = noise(k.P, .7, 2); k.over(C(150, 12, 44), sm(.05, -.42, z + .25 * n * .3) * .45); k.over(C(255, 96, 84), sm(.06, .32, z + .1 * n) * .45)
    d = flake_d(x, z - .005, .195, PI2, .125); k.shadow(sm(.035, .0, d) * .4); k.over(C(255, 253, 248), sm(.006, -.006, d))

# ---------------------------------------------------------------- модель
def Medkit():
    gear("Medkit", "Аптечка полярника: сердце со снежинкой", 512, smooth=50)
    A(CASE, case(), kind="matte", fn=case_fn, dens=1.0); low(C(226, 200, 164), .75)
    A(BRASS, around(outline(), [(-.062, -.012), (-.05, .022), (.05, .022), (.062, -.012)]), kind="matte", fn=brass_fn, dens=.7)
    for c in range(4):
        for s in (-1, 1): A(HIDE, cap(c, s), kind="matte", fn=hide_fn, dens=1.0); low(C(88, 48, 34), .6)
    for x in (-.46, .46):
        A(BRASS, strap(x, .19, .036, .055), kind="matte", fn=clasp_fn, dens=1.0)
        A(BRASS, rbox(.23, .27, .1, .03), (x, 0, TOP + .06), kind="matte", fn=latch_fn, dens=1.1)
        for s in (-1, 1): A(BRASS, ball(.036, 8, 3, 0), (x, s * (D + .026), TOP - B - .012), (-s * PI2, 0, 0), kind="matte", fn=brass_fn, dens=.7)
    # ручка
    A(GRIP, tube([(-.25, 0, TOP + .03), (-.245, 0, TOP + .13), (-.17, 0, TOP + .205), (0, 0, TOP + .225), (.17, 0, TOP + .205), (.245, 0, TOP + .13), (.25, 0, TOP + .03)], lambda t: .04 + .018 * math.sin(PI * t), 8, 2), scale=(1, 1.35, 1), kind="matte", fn=grip_fn, dens=1.0)
    for x in (-.25, .25): A(BRASS, rbox(.14, .2, .09, .03), (x, 0, TOP + .05), kind="matte", fn=brass_fn, dens=.8)
    # сердце с двух сторон
    for a in (0, PI):
        A(BRASS, hrings([(1.1, -.03), (1.085, .025), (1.03, .042), (.985, .02)], .8), (0, 0, ZC), (0, 0, a), kind="matte", fn=brass_fn, dens=.9)
        A(HEART, hrings([(1.0, .015), (.93, .05), (.62, .072)], .8, .078), (0, 0, ZC), (0, 0, a), kind="matte", fn=heart_fn, dens=1.45)

ALL = {"Medkit": Medkit}
if __name__ == "__main__": run(ALL)
