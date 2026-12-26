"""Рисованные звери: лиса, хаски, белый медведь, тюлень, ледяной голем, йети, ворона, снежок йети.
sh blender/roadside_all.sh blender/paint_beasts.py Models/BeastsPainted ПАПКА_ЛОГОВ Fox Husky PolarBear Seal IceGolem Yeti Crow YetiSnowball
Форма — поле расстояний (sculpt.py), шерсть, глаза, морда — рисунок по точке поверхности. Картинка одна на зверя, меш — по костям:
Fox.blend — туловище, Fox_Head.blend, Fox_FrontLUp.blend ... Точки поворота — в AnimalRig.luau (RAW), морда в -Y, L = +x (у йети, голема и вороны L = -x)."""
import sys, os, glob; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_biomes import *
from paint_campkit import _h1
import sculpt as sc
from sculpt import ell, cone, chain, U, cut, mirror_x, inter
BONE, KEEP = ["Torso"], {}
def B(name): BONE[0] = name
_add = pk.add
def add(col, bm, *a, **k): _add(col, bm, *a, **k); ITEMS[CUR[0]]["parts"][-1]["bone"] = BONE[0]
def half(p, n): p = np.asarray(p, float); n = np.asarray(n, float) / np.linalg.norm(n); return lambda P: (P - p) @ n
def skin(f, lo, hi, tris, col, fn, voxel=None, dens=1.0, kind="fluff"):
    lo, hi = np.array(lo, float), np.array(hi, float); bm = sc.build(f, lo, hi, tris, voxel or max(.02, float(np.prod(hi - lo)) ** (1 / 3) / 62))["_"]; add(col, bm, kind=kind, fn=fn, dens=dens)
def surf(f, o, d):
    """точка кожи: от o наружу по d"""
    d = np.array(d, float); d /= np.linalg.norm(d); t = np.arange(0, 8, .02); P = np.array(o, float) + t[:, None] * d; v = f(P); i = np.nonzero(v > 0)[0]; return P[i[0]] if len(i) else P[0]
def tuft(p, n, d, L, w, col, fn, th=.32):
    """клок шерсти: корень в коже, загнут к кончику"""
    p, n, d = V(p), V(n).normalized(), V(d).normalized(); s = n.cross(d).normalized(); bm = bmesh.new(); R_ = []
    for t, k in ((-.12, 1.0), (.42, .82)): c = p + d * L * t + n * L * (.10 * t if t > 0 else -.12); R_.append([bm.verts.new(c + s * w * k * a + n * w * th * k * b) for a, b in ((-1, 0), (0, 1), (1, 0), (0, -1))])
    e = bm.verts.new(p + d * L + n * L * .16)
    for i in range(4): bm.faces.new((R_[0][i], R_[0][(i + 1) % 4], R_[1][(i + 1) % 4], R_[1][i])); bm.faces.new((R_[1][i], R_[1][(i + 1) % 4], e))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); q = np.array(p); dd = np.array(d)
    add(col, bm, kind="fluff", fn=lambda k: (fn(k), k.over(lite(k.col), sm(.35, 1.0, (k.P - q) @ dd / L) * .45), k.over(cool(k.col), sm(.25, -.1, (k.P - q) @ dd / L) * .12)), dens=.9)
def tufts(f, c, pts, col, fn, L, w, flow, seed=1):
    """клоки: pts — направления из точки c; flow(p, n) — куда лежит шерсть"""
    q = random.Random(seed)
    for d in pts: p = surf(f, c, d); n = V(sc.sdf_normals(f, p[None], .05)[0]); k = q.uniform(.8, 1.2); tuft(p, n, flow(p, n), L * k, w * k, col, fn)
def coat(k, along=(.42, 1.0, .42), size=.42, dark=.34, light=.34, seed=3):
    wh = 1 - .72 * sm(.55, .85, k.col.min(axis=1)) if k.col.max() <= 1.5 else 1 - .72 * sm(140, 217, k.col.min(axis=1))      # на белой шерсти пряди еле видны
    dark = dark * wh
    """шерсть мазками: вытянутые пряди, тень под каждой"""
    a = np.array(along, np.float32); a = a / a.max(); P = k.P + np.stack([noise(k.P, .5 / size, s) for s in (5, 6, 7)], 1) * size * .22
    for m, w in ((1.0, 1.0), (.5, .7)): q = P / (a * a * size * m * 1.5 + size * m * .10); n = noise(q, 1.0, seed + int(m * 4)); k.over(cool(k.col), sm(.12, .62, n) * dark * w); k.over(lite(k.col), sm(-.12, -.62, n) * light * w)
    n = fbm(k.P, .5 / size * .3, 9); k.over(lite(k.col), sm(.1, .6, n) * .22); k.over(cool(k.col), sm(-.1, -.6, n) * .22)
def eye(k, c, r, iris, out, pupil=.62, slit=1.0, rim=C(48, 34, 58), lid=.5, tall=1.0):
    n = V(out).normalized(); rt = V((0, 0, 1)).cross(n).normalized(); up = n.cross(rt); d = k.P - np.array(c, np.float32); u, v, w = d @ np.array(rt, np.float32), d @ np.array(up, np.float32) / tall, d @ np.array(n, np.float32); m = (np.abs(w) < r * 1.6) * (k.N @ np.array(n, np.float32) > -.1); e = np.hypot(u, v)
    k.over(rim, sm(r * 1.24, r * 1.12, e) * m); k.over(iris, sm(r * 1.02, r * .94, e) * m); k.over(cool(iris), sm(r * .0, r * .9, v) * sm(r * 1.0, r * .94, e) * m * .6); k.over(lite(lite(iris)), sm(-r * .1, -r * .8, v) * sm(r * .95, r * .86, e) * m * .6); k.over(C(26, 20, 40), sm(r * pupil, r * (pupil - .1), np.hypot(u * slit, v)) * m); k.over(rim, sm(r * (lid + .02), r * (lid + .14), v + .12 * np.abs(u)) * sm(r * 1.24, r * 1.12, e) * m)
    k.over(WHITE, sm(r * .32, r * .24, np.hypot(u + .32 * r, v - .30 * r)) * m); k.over(WHITE, sm(r * .16, r * .1, np.hypot(u - .34 * r, v + .4 * r)) * m * .85)
def seg(k, a, b):
    """расстояние до отрезка a-b"""
    a, b = np.array(a, np.float32), np.array(b, np.float32); d = b - a; t = np.clip((k.P - a) @ d / (d @ d), 0, 1); return np.linalg.norm(k.P - a - t[:, None] * d, axis=1)
def mouth(k, f, o, pts, w=.045, col=C(60, 34, 52), mirror=True):
    """линия рта: точки ложатся на кожу по лучу от o"""
    Q = [V(a).lerp(V(b), t / 4) for a, b in zip(pts, pts[1:]) for t in range(4)] + [V(pts[-1])]; Q = [surf(f, o, np.array(p) - np.array(o)) for p in Q]; d = np.minimum.reduce([seg(k, a, b) for a, b in zip(Q, Q[1:])])
    if mirror: d = np.minimum(d, np.minimum.reduce([seg(k, a * [-1, 1, 1], b * [-1, 1, 1]) for a, b in zip(Q, Q[1:])]))
    k.over(col, sm(w * 1.7, w * .8, d))
def headpart(f, h, over): return inter(lambda P: f(P) + np.clip(-h(P) * .3, 0, .09), lambda P: -(h(P) + over), .02)
def side(s): return "L" if s > 0 else "R"
BLK = C(48, 42, 64)

# ---------------------------------------------------------------- лиса и хаски: кости волка
LEG = {"Front": ((-1.8, 2.9), (-1.7, 1.55), (-1.85, .2)), "Back": ((1.75, 2.9), (2.25, 1.6), (1.95, .2))}
def dog(cfg):
    pal = cfg["paint"]; col = cfg["col"]; w = cfg["w"]
    torso = U(ell((0, -1.15, 3.1), (1.0 * w, 1.6, 1.18 * cfg["h"])), ell((0, .35, 3.12), (.84 * w, 1.4, .92)), ell((0, 1.55, 3.08), (.92 * w, 1.1, 1.02)), k=.7); torso = cut(torso, ell((0, .5, 1.75), (1.5, 1.5, .5)), .6)
    neck = U(cone((0, -1.8, 3.45), (0, -2.75, 4.2), 1.0 * w, .74), ell((0, -2.15, 3.05), (.82 * w, .68, 1.0)), k=.5); head = cfg["head"](); allf = U(U(torso, neck, k=.6), head, k=.35); cutp = ((0, -2.35, 3.85), (0, -1, .6)); h = half(*cutp)
    B("Torso"); skin(inter(allf, h, .02), (-1.7, -3.4, 1.4), (1.7, 3.1, 5.2), cfg["tris"], col, pal); B("Head"); skin(headpart(allf, h, .35), (-1.5, -5.6, 2.7), (1.5, -1.6, 6.8), 760, col, pal, dens=1.7); cfg["extra"](allf)
    B("Torso"); fl = lambda p, n: (0, .9 if p[1] > -1.6 else .25, -.42)
    tufts(allf, (0, -2.0, 3.0), [(math.sin(a) * .9, -1.0, b) for a, b in ((-.9, -.1), (-.45, -.35), (0, -.55), (.45, -.35), (.9, -.1), (-.35, .1), (.35, .1), (0, -.05))], col, pal, .8, .3, lambda p, n: (0, -.25, -1), 3)
    tufts(allf, (0, 1.6, 2.9), [(s, .3 + .3 * i, -.5 - .12 * i) for s in (-1, 1) for i in range(3)], col, pal, .7, .27, lambda p, n: (0, .7, -.8), 5)
    B("Tail"); t = cfg["tail"]; tf = chain(*t, k=.25); skin(tf, *cfg["tailbox"], 240, col, pal); q = random.Random(4); P_ = t[0]
    for i in range(1, len(P_) - 1):
        d = (V(P_[i + 1]) - V(P_[i - 1])).normalized(); o = d.orthogonal().normalized()
        for j in range(5): a = 2 * PI * j / 5 + i; r = Matrix.Rotation(a, 3, d) @ o; p = surf(tf, P_[i], r); tuft(p, r, d + r * .25, q.uniform(.7, .95), .3, col, pal)
    for s in (-1, 1):
        x = s * .72 * (w * .5 + .5)
        for kind, (a, b, c) in LEG.items():
            B(kind + side(s) + "Up"); g = cfg["leg"]
            if kind == "Front": up = U(ell((x * .92, a[0], a[1] - .25), (.46, .66, .88)), cone((x, a[0], a[1] - .4), (x, *b), .42 * g, .28 * g), k=.35); low = U(cone((x, *b), (x, c[0] + .05, .42), .245 * g, .22 * g), ell((x, c[0] - .16, .22), (.33, .46, .22)), k=.18)
            else: up = U(ell((x * .9, a[0] + .1, a[1] - .3), (.56, .9, .95)), cone((x, a[0] + .3, a[1] - .5), (x, *b), .48 * g, .28 * g), k=.45); low = U(cone((x, *b), (x, c[0] + .25, .85), .24 * g, .20 * g), cone((x, c[0] + .25, .85), (x, c[0], .38), .20 * g, .20 * g), ell((x, c[0] - .16, .22), (.33, .46, .22)), k=.15)
            skin(up, (x - 1.0, min(a[0], b[0]) - 1.1, b[1] - .4), (x + 1.0, max(a[0], b[0]) + 1.1, 3.8), 110, col, pal, dens=.8); B(kind + side(s) + "Low")
            def low_(k, x=x, y=c[0]): pal(k); u = k.P[:, 0] - x; k.over(cool(cool(k.col)), line(np.abs(u) - .11, .035) * (k.P[:, 1] < y - .36) * (k.P[:, 2] < .34) * .9)
            skin(low, (x - .6, min(b[0], c[0]) - .8, -.02), (x + .6, max(b[0], c[0]) + .8, b[1] + .4), 130, col, low_, dens=.8)
def Fox():
    item("Fox", 1024, note="Лиса: ведёт к тайнику", fit=.5, smooth=60); OR, ORD, WH, SOCK = C(244, 126, 44), C(204, 84, 40), C(255, 244, 226), C(74, 46, 56)
    def pal(k):
        x, y, z = k.P.T; n = .16 * noise(k.P, 2.6, 4) + .10 * noise(k.P, 5.5, 8); k.over(ORD, sm(3.5, 4.0, z + n) * (y > -2.2) * .55 * sm(-.0, .4, k.N[:, 2])); wb = sm(.06, -.06, np.where(y > -2.6, z - 2.50 - n + .25 * np.abs(x), 9)) * (y < 2.2); wc = sm(.62, .50, np.abs(x) + n) * sm(3.72, 3.6, z) * (y < -1.9) * (y > -3.3); k.over(WH, np.maximum(wb, wc) * (z > 1.75))
        ch = sm(.06, -.06, z - (4.12 + .34 * sm(.25, .8, np.abs(x)) + n * .7)) * (y < -2.75); k.over(WH, ch); k.over(WH, sm(5.75, 6.0, y + n * 1.6)); k.over(SOCK, sm(1.36, 1.14, z + n * .8) * (y < 3)); k.over(SOCK, sm(5.75, 5.95, z + n * .4) * (y < -2.4)); coat(k, (.4, 1, .55), .36)
        if (y < -4).any():
            k.over(C(255, 206, 190), sm(-.25, -.45, k.N[:, 1]) * (z > 5.28) * sm(.24, .15, np.abs(np.abs(x) - .66 - (z - 5.4) * .16)) * sm(5.95, 5.6, z) * .9)
            [eye(k, E[s], .215, C(255, 178, 52), (s * .62, -1, .25), .62, 1.35) for s in (-1, 1)]; mouth(k, E['f'], (0, -3.7, 4.1), [(0, -5.3, 3.98), (.25, -4.9, 3.86), (.5, -4.4, 3.90), (.72, -4.0, 4.06)], .04); mouth(k, E['f'], (0, -3.7, 4.1), [(0, -5.3, 4.1), (0, -5.3, 3.98)], .04, BLK)
    E = {}
    def head():
        f = U(ell((0, -3.35, 4.62), (.98, .92, .84)), mirror_x(ell((.52, -3.35, 4.25), (.56, .56, .46))), cone((0, -3.9, 4.32), (0, -5.0, 4.08), .46, .22), mirror_x(ell((.36, -3.8, 4.95), (.28, .3, .16))), k=.32); f = U(f, mirror_x(ell((.66, -3.0, 5.55), (.40, .17, .86), (R(-8), R(12), 0))), k=.12); f = cut(f, mirror_x(ell((.68, -3.24, 5.5), (.22, .12, .52), (R(-8), R(12), 0))), .06); E.update({s: surf(f, (s * .42, -3.4, 4.62), (s * .16, -1, .06)) for s in (-1, 1)}); E['f'] = f; return f
    def extra(f): add(BLK, ball(.19, 9, 6), (0, -5.17, 4.17), (0, 0, 0), (1.2, .9, .9), kind="candy")
    dog(dict(paint=pal, col=OR, w=.94, h=.96, tris=760, head=head, extra=extra, leg=.9, cheek=1.15, tail=([(0, 2.35, 3.5), (0, 3.4, 3.25), (0, 4.7, 3.05), (0, 5.9, 3.2), (0, 6.75, 3.6)], [.26, .66, .95, .74, .12]), tailbox=((-1.4, 1.9, 1.7), (1.4, 7.2, 4.9))))
def Husky():
    item("Husky", 1024, note="Хаски: потерявшийся пёс и собачья упряжка", fit=.72, smooth=60); GR, GRD, WH = C(122, 134, 168), C(74, 78, 114), C(252, 250, 250); E = {}
    def pal(k):
        x, y, z = k.P.T; n = .14 * noise(k.P, 2.6, 4) + .09 * noise(k.P, 5.5, 8); k.over(GRD, sm(3.55, 3.95, z + n) * (y > -2.6) * (y < 2.4) * .75); wb = sm(.06, -.06, np.where(y > -2.7, z - 2.62 - n + .3 * np.abs(x) * (y > -1.6), 9)) * (y < 2.6); wc = sm(.74, .60, np.abs(x) + n) * sm(3.95, 3.8, z) * (y < -1.9) * (y > -3.4); k.over(WH, np.maximum(wb, wc)); k.over(WH, sm(1.75, 1.5, z + n) * (y < 3)); k.over(WH, sm(.0, .25, y - 3.4 - (z - 4.3) * .55 + n) * (y > 2.6) * .95)
        fm = (y < -2.75); m1 = sm(.06, -.06, z - 4.30 - n * .5 - .1 * np.abs(x)); m2 = sm(.05, -.05, np.hypot(np.abs(x) - .42, (z - 4.98) * 1.3) - .24); m3 = sm(.05, -.05, np.abs(x) - .10 - .03 * n) * sm(4.2, 4.4, z) * sm(5.3, 5.0, z); m4 = sm(.07, -.07, np.hypot(np.abs(x) - .62, z - 4.42) - .40); k.over(GRD, fm * sm(4.4, 4.7, z + n) * .55); k.over(WH, fm * np.clip(m1 + m2 + m4 + m3 * 0, 0, 1)); coat(k, (.4, 1, .55), .36)
        if (y < -4).any():
            k.over(C(246, 186, 186), sm(-.25, -.45, k.N[:, 1]) * (z > 5.36) * sm(.2, .12, np.abs(np.abs(x) - .58 - (z - 5.5) * .12)) * sm(5.95, 5.7, z) * .9)
            [eye(k, E[s], .20, C(92, 196, 255), (s * .55, -1, .2), .55, 1.0) for s in (-1, 1)]; mouth(k, E['f'], (0, -3.6, 4.1), [(0, -5.2, 3.94), (.3, -4.9, 3.80), (.6, -4.4, 3.84), (.82, -4.0, 4.04)], .045); mouth(k, E['f'], (0, -3.6, 4.1), [(0, -5.2, 4.1), (0, -5.2, 3.94)], .045, BLK)
    def head():
        f = U(ell((0, -3.3, 4.62), (1.0, .92, .86)), mirror_x(ell((.5, -3.35, 4.25), (.6, .58, .5))), cone((0, -3.85, 4.28), (0, -4.8, 4.06), .54, .34), mirror_x(ell((.36, -3.8, 4.98), (.3, .3, .17))), k=.3); f = U(f, mirror_x(ell((.58, -3.0, 5.6), (.32, .16, .62), (R(-8), R(9), 0))), k=.12); f = cut(f, mirror_x(ell((.59, -3.2, 5.58), (.17, .11, .38), (R(-8), R(9), 0))), .05); E.update({s: surf(f, (s * .42, -3.4, 4.62), (s * .14, -1, .05)) for s in (-1, 1)}); E['f'] = f; return f
    def extra(f):
        add(BLK, ball(.22, 9, 6), (0, -5.1, 4.22), (0, 0, 0), (1.25, .85, .9), kind="candy"); add(C(250, 128, 140), rbox(.34, .5, .08, .03), (0, -4.86, 3.68), (R(38), 0, 0), kind="candy", fn=lambda k: k.shadow(line(k.L[:, 0], .03) * .5), dens=1.2)
        B("Torso"); add(C(222, 60, 58), torus(1.08, .17, 20, 6, sec=lambda t: 1.0), (0, -2.12, 3.62), (R(-38), 0, 0), (1.06, 1, 1.06), kind="cream", fn=lambda k: k.over(C(255, 214, 96), sm(.09, .05, np.abs(((k.W[:, 0] * 2.2) % 1) - .5) * .5) * line(k.L[:, 1], .1))); add(C(255, 206, 80), lathe([(0, -.05), (.24, -.05), (.26, 0), (.24, .05), (0, .05)], 10), (0, -3.02, 2.72), (PI2 * .8, 0, 0), kind="candy")
    dog(dict(paint=pal, col=GR, w=1.08, h=1.04, tris=760, head=head, extra=extra, leg=1.12, cheek=.95, tail=([(0, 2.3, 3.6), (0, 3.0, 4.25), (0, 3.15, 5.05), (0, 2.6, 5.6), (0, 1.95, 5.45)], [.3, .48, .56, .46, .1]), tailbox=((-.9, 1.4, 3.0), (.9, 3.9, 6.3))))

# ---------------------------------------------------------------- белый медведь
def PolarBear():
    item("PolarBear", 1024, note="Белый медведь", smooth=60); BF, CREAMY = C(246, 246, 250), C(250, 232, 200); E = {}
    torso = U(ell((0, -1.9, 4.45), (2.1, 2.5, 2.2)), ell((0, 1.0, 4.35), (2.2, 2.8, 2.2)), ell((0, 3.0, 4.35), (2.0, 1.9, 2.05)), ell((0, -2.0, 5.8), (1.2, 1.5, .95)), k=1.4); neck = cone((0, -3.4, 5.0), (0, -5.4, 5.5), 1.75, 1.3)
    head = U(ell((0, -6.0, 5.75), (1.42, 1.3, 1.22)), cone((0, -6.8, 5.35), (0, -8.0, 5.1), .86, .62), mirror_x(ell((.8, -6.2, 5.3), (.72, .8, .72))), mirror_x(ell((.5, -6.9, 6.25), (.42, .35, .2))), k=.45); head = U(head, mirror_x(ell((1.08, -5.6, 6.85), (.44, .24, .46), (0, R(20), 0))), k=.12); head = cut(head, mirror_x(ell((1.1, -5.85, 6.88), (.24, .12, .26), (0, R(20), 0))), .06)
    f = U(U(torso, neck, k=1.1), head, k=.5); f = U(f, ell((0, 5.0, 4.7), (.5, .5, .5)), k=.3); E.update({s: surf(f, (s * .62, -6.3, 5.95), (s * .1, -1, .12)) for s in (-1, 1)})
    def pal(k):
        x, y, z = k.P.T; n = noise(k.P, .8, 4); k.over(CREAMY, sm(4.3, 2.6, z + n * .4) * .45 * (y > -5)); k.over(C(196, 210, 240), sm(.1, -.6, k.N[:, 2]) * .4); k.over(CREAMY, sm(-6.9, -7.7, y) * .4); coat(k, (.42, 1, .5), .8, .26, .2)
        if (y < -7).any(): [eye(k, E[s], .20, C(74, 48, 44), (s * .5, -1, .25), .6, 1, lid=.45) for s in (-1, 1)]; mouth(k, f, (0, -6.4, 5.3), [(0, -9, 5.05), (.6, -8.7, 4.82), (1.1, -7.8, 4.86), (1.3, -7.2, 5.1)], .06); mouth(k, f, (0, -6.4, 5.3), [(0, -9, 5.4), (0, -9, 5.05)], .06, BLK); k.over(C(236, 170, 176), (z > 6.6) * sm(-.2, -.45, k.N[:, 1]) * sm(.28, .18, np.hypot(np.abs(x) - 1.12, (z - 6.9) * .9)) * .8)
    h = half((0, -4.2, 5.2), (0, -1, .2)); B("Torso"); skin(inter(f, h, .02), (-3, -6.2, 1.4), (3, 5.9, 8), 900, BF, pal); B("Head"); skin(headpart(f, h, .6), (-2.4, -9.2, 3.3), (2.4, -3.2, 7.8), 780, BF, pal, dens=1.7); add(BLK, ball(.34, 10, 6), (0, -8.52, 5.42), (0, 0, 0), (1.25, .8, .85), kind="candy")
    for s in (-1, 1):
        for i in range(4): p = surf(f, (0, -5.9, 5.4), (s, .1 + .2 * i, -.3 - .2 * i)); tuft(p, (s, 0, 0), (s * .3, .8, -.6), .95, .38, BF, pal)
    B("Torso"); tufts(f, (0, -2.2, 4.2), [(math.sin(a), -.2, -math.cos(a)) for a in (-1.2, -.8, -.4, 0, .4, .8, 1.2)] + [(math.sin(a), .9, -math.cos(a)) for a in (-1.0, -.5, 0, .5, 1.0)], BF, pal, 1.0, .42, lambda p, n: (0, .75, -.6), 3); tufts(f, (0, 1.8, 4.2), [(math.sin(a), .4, -math.cos(a)) for a in (-1.2, -.8, -.3, .3, .8, 1.2)], BF, pal, 1.0, .42, lambda p, n: (0, .75, -.6), 4); tufts(f, (0, -1.8, 5.2), [(x, y, 1) for x, y in ((-.3, -.5), (.3, -.5), (0, 0), (-.35, .4), (.35, .4))], BF, pal, .9, .4, lambda p, n: (0, 1, .15), 6)
    for s in (-1, 1):
        x = s * 1.35
        for kind, (y, yk, yf) in {"Front": (-2.5, -2.55, -2.8), "Back": (2.9, 3.2, 2.9)}.items():
            B(kind + side(s) + "Up"); up = U(ell((x * .95, y, 3.5), (1.0, 1.35, 1.7)), cone((x, y, 3.0), (x, yk, 1.9), 1.0, .85), k=.5); skin(up, (x - 1.8, y - 1.9, .8), (x + 1.8, y + 1.9, 5.6), 150, BF, pal, dens=.8); B(kind + side(s) + "Low")
            low = U(cone((x, yk, 2.0), (x, yf, .6), .74, .8), ell((x, yf - .4, .42), (1.0, 1.3, .46)), k=.3)
            def lp(k, x=x, y=yf): pal(k); u = k.P[:, 0] - x; k.over(cool(cool(k.col)), sm(.06, .02, np.minimum(np.abs(np.abs(u) - .56), np.abs(u)) if False else np.abs(np.abs(u) - .28)) * (k.P[:, 1] < y - 1.0) * (k.P[:, 2] < .75) * .9)
            skin(low, (x - 1.3, yf - 2.0, -.02), (x + 1.3, yk + 1.2, 3.1), 200, BF, lp, dens=.8)
            for q in (-.62, 0, .62): add(BLK, tube([(x + q, yf - 1.5, .42), (x + q * 1.05, yf - 1.8, .36), (x + q * 1.08, yf - 2.0, .1)], lambda t: .13 * (1 - .8 * t), 5, 2), kind="candy", dens=.8)

# ---------------------------------------------------------------- тюлень
def Seal():
    item("Seal", 1024, note="Тюлень у воды: даёт рыбу", smooth=60); SG, SD, SL = C(150, 168, 206), C(92, 104, 150), C(240, 240, 246); E = {}
    body = U(ell((0, .5, 1.2), (1.4, 2.5, 1.16)), ell((0, -1.2, 1.4), (1.15, 1.3, 1.2)), cone((0, 2.2, .85), (0, 3.7, .45), .82, .34), k=.7); fl = U(*[ell((q * .52, 4.2, .36), (.4, .8, .14), (0, 0, R(-q * 28))) for q in (-1, 1)], k=.15); arms = mirror_x(ell((1.6, -.65, .36), (.85, .5, .14), (0, R(16), R(-26))))
    head = U(ell((0, -2.2, 2.4), (1.02, 1.0, .94)), mirror_x(ell((.3, -3.02, 2.08), (.38, .36, .32))), ell((0, -2.95, 1.9), (.4, .35, .3)), k=.22); f = U(U(body, fl, arms, k=.35), head, k=.6); E.update({s: surf(f, (s * .44, -2.3, 2.6), (s * .2, -1, .08)) for s in (-1, 1)})
    def pal(k):
        x, y, z = k.P.T; n = noise(k.P, .9, 4); k.over(SL, sm(1.15, .55, z + n * .25) * (y > -2)); k.over(SD, sm(1.7, 2.3, z + n * .3) * (y > -1.6) * .45); d, h = dots(k, .95, .30, 6, 0, .8); k.over(SD, sm(.06, -.05, d) * (.45 + .4 * h) * sm(.7, 1.1, z) * (y > -2.0)); d, h = dots(k, .5, .22, 9, 0, .6); k.over(SL, sm(.04, -.03, d) * .4 * sm(.9, 1.3, z) * (y > -2)); k.over(cool(k.col), line((np.abs(x) * 5 + y * 1.2) % 1 - .5, .12) * ((np.abs(x) > 1.7) + (y > 4.0)) * .5); coat(k, (.6, 1, .6), .5, .10, .14)
        if (y < -2.8).any():
            k.over(SL, sm(.42, .3, np.hypot(np.abs(x) - .28, (z - 2.06) * 1.05)) * (y < -2.5)); [eye(k, E[s], .25, C(52, 44, 66), (s * .5, -1, .15), .72, 1, rim=C(36, 30, 50), lid=.75) for s in (-1, 1)]; d, _ = dots(k, .17, .16, 4, 0, .8); k.over(SD, sm(.02, -.01, d) * sm(.34, .24, np.hypot(np.abs(x) - .3, z - 2.06)) * (y < -2.9)); mouth(k, f, (0, -2.3, 2.1), [(0, -3.5, 1.96), (.25, -3.5, 1.80), (.6, -3.3, 1.84)], .03); mouth(k, f, (0, -2.3, 2.1), [(0, -3.5, 2.2), (0, -3.5, 1.96)], .03, BLK)
            for s in (-1, 1): k.over(SD, sm(.13, .08, np.hypot(k.P[:, 1] + 2.05, z - 2.72)) * (np.abs(x) > .7) * .8)
    h = half((0, -1.65, 1.75), (0, -.8, .8)); B("Torso"); skin(inter(f, h, .02), (-2.7, -3, -.05), (2.7, 5.2, 3.2), 780, SG, pal, kind="cream"); B("Head"); skin(headpart(f, h, .28), (-1.5, -3.8, .9), (1.5, -.9, 3.6), 620, SG, pal, dens=1.6, kind="cream"); add(BLK, ball(.17, 9, 6), (0, -3.42, 2.3), (0, 0, 0), (1.3, .7, .85), kind="candy")
    for s in (-1, 1):
        for i in range(3): add(SL, tube([(s * .42, -3.25, 2.1 - .1 * i), (s * .85, -3.4, 2.12 - .16 * i), (s * 1.2, -3.25, 2.0 - .22 * i)], lambda t: .022 * (1.1 - t), 3, 2), kind="matte", dens=.6)

# ---------------------------------------------------------------- ледяной голем
def rockice(size, at, rot=(0, 0, 0), seed=1, n=18, S=1.6, h=.35, col=ICE1, snow_=.72, capped=True):
    bm = chunk([q * 1.15 for q in size], seed, n, .07, .6); bm.transform(Tm(at, rot)); c = bm.copy()
    def f(k): P = k.P; k.P = P + np.array([0, 0, 50], np.float32); icefn(S, snow_)(k); k.P = P; e = vor(k.P, S * .9, 3)[0]; k.over(C(110, 220, 255), sm(.10 * S, .02 * S, e) * .4); k.over(cool(k.col), sm(-.1, -.8, k.N[:, 2]) * .35); k.over(lite(k.col), sm(.2, .8, k.N @ np.array([-.45, -.5, .74])) * .3)
    add(col, bm, kind="candy0", fn=f)
    if capped: cap2(c, h, seed)
    c.free()
def cap2(c, h, seed):
    n = len(ITEMS[CUR[0]]["parts"]); zs = [v.co.z for v in c.verts]; cap(c, h, .6, .1, seed, (min(zs) + max(zs)) / 2)
    for p in ITEMS[CUR[0]]["parts"][n:]: p["bone"] = BONE[0]
def spike(p, d, r, L, seed, col, tag=None):
    n = len(ITEMS[CUR[0]]["parts"]); shard(p, d, r, L, seed, col, tag)
    for q in ITEMS[CUR[0]]["parts"][n:]: q["bone"] = BONE[0]
def IceGolem():
    item("IceGolem", 1024, note="Ледяной голем", smooth=28); DP = C(104, 172, 232); B("Torso")
    for s in (-1, 1): rockice((1.75, 2.0, .85), (s * 2.0, -.35, .62), (0, 0, s * .1), 3 + s, 14, capped=False, col=DP); rockice((1.3, 1.35, 1.35), (s * 1.8, .1, 2.0), (0, s * .1, 1), 5 + s, 14, capped=False)
    rockice((2.2, 1.8, 1.3), (0, .2, 3.6), (0, 0, .3), 9, 18, capped=False, col=DP); rockice((3.6, 2.5, 2.7), (0, .35, 6.9), (.08, 0, .2), 11, 24, 2.2, .5); rockice((1.9, 1.7, 1.5), (-3.0, .6, 9.0), (0, -.2, .5), 13, 16, h=.45); rockice((1.9, 1.7, 1.5), (3.0, .6, 9.0), (0, .2, 1.5), 15, 16, h=.45); rockice((1.5, 1.2, 1.1), (0, 1.6, 9.2), (0, 0, .7), 16, 14, capped=False)
    [spike((x, y, z), d, r, L, i + 20, (PALE, C(120, 196, 250))[i % 2]) for i, (x, y, z, d, r, L) in enumerate(((-1.6, 1.8, 8.4, (-.4, .8, 1), .62, 3.4), (1.7, 1.8, 8.4, (.4, .8, 1), .66, 3.7), (0, 2.0, 7.6, (0, 1, .7), .6, 3.0), (-3.4, 1.2, 9.4, (-.6, .5, 1), .45, 2.6), (3.5, 1.2, 9.4, (.6, .5, 1), .45, 2.5), (-.5, 2.4, 5.8, (-.2, 1, .3), .42, 2.0)))]
    shard((0, -1.4, 6.0), (.05, -.35, 1), .82, 2.7, 4, tag="Blue"); [spike((x, -1.7, z), (x * .5, -.8, e), .34, 1.6, 30 + i, C(120, 196, 250)) for i, (x, z, e) in enumerate(((-.9, 6.0, .6), (.95, 6.2, .8), (-.6, 7.7, 1.0), (.7, 7.8, 1.2), (.1, 5.6, -.6)))]
    B("Head"); rockice((1.5, 1.4, 1.25), (0, -.9, 10.4), (.05, .05, .2), 21, 18, 1.2, .3); rockice((1.15, .85, .55), (0, -1.75, 9.65), (.1, 0, .1), 23, 12, 1.0, capped=False, col=DP); rockice((1.35, .5, .34), (0, -2.15, 10.98), (.25, 0, 0), 25, 12, 1.0, capped=False, col=PALE)
    [G(prism([(-.36, -.08), (.3, -.2), (.38, .1), (-.3, .2)] if s > 0 else [(-.3, -.2), (.36, -.08), (.3, .2), (-.38, .1)], .3, .05), (s * .55, -2.2, 10.45), tag="BlueHead") for s in (-1, 1)]; [spike((x, -.3 + abs(x) * .3, 11.1), (x * .5, .25, 1), .32, 2.0 - abs(x) * .7, 40 + i, (PALE, C(120, 196, 250))[i % 2]) for i, x in enumerate((-1.0, -.4, .3, .95))]; [spike((x, -2.35, 9.35), (0, -.1, -1), .13, .6, 50 + i, PALE) for i, x in enumerate((-.5, -.15, .2, .55))]
    for s, bn in ((-1, "ArmL"), (1, "ArmR")):
        B(bn); rockice((1.25, 1.3, 1.3), (s * 4.3, .1, 7.9), (0, s * .2, .4), 31 + s, 14, capped=False); rockice((1.1, 1.15, 1.4), (s * 4.95, -.15, 6.0), (0, s * -.15, 1), 33 + s, 14, capped=False, col=DP); rockice((1.45, 1.5, 1.6), (s * 5.2, -.6, 3.8), (.1, 0, .5), 35 + s, 16, h=.35); rockice((1.6, 1.6, 1.15), (s * 5.2, -1.0, 2.0), (.1, 0, 1.5), 37 + s, 16, capped=False, col=DP)
        [spike((s * 6.1, -.4 + .7 * i, 4.4), (s * 1, .3 * i, .8), .34, 1.7, 60 + i + s, PALE) for i in (0, 1)]; [rockice((.42, .55, .5), (s * 5.2 + q * .9, -2.35, 1.35), (0, 0, q), 70 + int(q * 2) + s, 9, .8, capped=False) for q in (-1, 0, 1)]

# ---------------------------------------------------------------- йети
def Yeti():
    item("Yeti", 2048, note="Йети", smooth=60); FU, FUD, SK, SKD = C(232, 240, 252), C(150, 178, 226), C(108, 128, 196), C(74, 84, 150); E = {}
    legs = mirror_x(U(ell((1.9, .3, 3.3), (1.55, 1.65, 2.3)), ell((1.95, .1, 1.45), (1.35, 1.45, 1.5)), k=.6)); feet = mirror_x(U(ell((1.95, -.6, .5), (1.2, 1.7, .55)), *[ell((1.95 + q * .72, -2.15, .42), (.40, .5, .4)) for q in (-1, 0, 1)], k=.2)); torso = U(ell((0, .4, 5.3), (3.0, 2.4, 2.2)), ell((0, .2, 7.9), (3.6, 2.8, 2.8)), ell((0, 1.0, 10.1), (3.0, 2.3, 1.9)), mirror_x(ell((2.7, .3, 9.7), (1.3, 1.5, 1.3))), k=1.2)
    head = U(ell((0, -1.0, 11.2), (1.95, 1.75, 1.75)), ell((0, -2.35, 10.7), (1.45, .8, 1.05)), ell((0, -2.55, 11.95), (1.5, .45, .36), (R(-12), 0, 0)), ell((0, -2.95, 10.35), (1.05, .5, .5)), k=.4); head = cut(head, mirror_x(ell((.62, -3.1, 11.35), (.36, .28, .3))), .1); f = U(U(U(legs, torso, k=.9), feet, k=.3), head, k=.7); E.update({s: surf(f, (s * .62, -1.6, 11.36), (0, -1, 0)) for s in (-1, 1)})
    def fur_(k): x, y, z = k.P.T; k.over(FUD, sm(.0, -.7, k.N[:, 2]) * .4); k.over(FUD, sm(4.6, .6, z) * .38); coat(k, (.5, .5, 1), .95, .34, .3); k.over(WHITE, sm(.3, .8, k.N[:, 2]) * .4)
    def pal(k):
        fur_(k); x, y, z = k.P.T; n = .3 * noise(k.P, 1.1, 5) + .16 * noise(k.P, 2.8, 7); fr_ = k.N[:, 1] < -.2; ch = sm(.10, -.06, np.hypot(x / 1.75, (z - 8.1) / 1.65) - 1 + n * .55) * fr_ * (y < -1.0) * (z < 9.95); fa = sm(.08, -.05, np.hypot(x / 1.42, (z - 10.95) / 1.25) - 1 + n * .22) * (y < -1.9) * (z > 9.6); ft = sm(1.15, .9, z + n) * (y < .9); m = np.maximum(np.maximum(ch, fa), ft); s = k.col.copy(); sk = np.broadcast_to(SK, s.shape).copy(); k.col = sk; k.over(lite(SK), sm(-.1, .7, k.N[:, 2]) * .4); k.over(SKD, sm(.1, .6, fbm(k.P, .7, 3)) * .5); k.over(SKD, line(x, .07) * ch * .8); k.over(SKD, line(np.abs(z - 8.25 + .28 * np.cos(x * 1.7)), .06) * ch * (np.abs(x) < 1.35) * .7); sk = k.col; k.col = mix(s, sk, m); k.over(SKD, line(m - .5, .35) * .4)
        if (z > 11).any():
            [eye(k, E[s], .30, C(255, 206, 60), (s * .2, -1, 0), .42, 1.0, rim=C(44, 40, 86), lid=.42) for s in (-1, 1)]; q = np.maximum(np.abs(x) - .86 + .25 * np.abs(z - 10.28), np.abs(z - 10.28 + .10 * np.cos(x * 2.4)) - .26); k.over(C(52, 26, 58), sm(.05, -.03, q) * (y < -2.6)); k.over(C(214, 92, 116), sm(.05, -.05, np.hypot(x / .5, (z - 10.08) / .14) - 1) * (y < -2.6)); k.over(SKD, sm(.16, .08, np.hypot(np.abs(x) - .22, (z - 10.88) * 1.2)) * (y < -2.6)); k.over(SKD, line(np.abs(z - 11.02 - .1 * np.cos(x * 5)), .05) * (np.abs(x) < .35) * (y < -2.6) * .8)
        if (z < .9).any(): k.over(SKD, sm(.10, .04, np.abs(np.abs(np.abs(x) - 1.95) - .36)) * (y < -1.7) * (z < .8) * .9)
    h = half((0, -.75, 10.3), (0, -.6, 1)); B("Torso"); skin(inter(f, h, .02), (-4.4, -3.4, -.05), (4.4, 3.8, 12.4), 1500, FU, pal, voxel=.15); B("Head"); skin(headpart(f, h, .45), (-2.7, -3.9, 8.6), (2.7, 1.6, 13.6), 1000, FU, pal, voxel=.09, dens=1.7)
    HR = C(226, 206, 176)
    for s in (-1, 1): add(HR, tube([(s * 1.2, -.9, 12.2), (s * 2.3, -.7, 12.7), (s * 2.9, -1.2, 13.6), (s * 2.55, -1.9, 14.3)], lambda t: .44 * (1 - .86 * t), 9, 4), kind="matte", fn=lambda k: (k.over(C(142, 104, 106), sm(1.6, .2, k.W[:, 0]) * .7), k.shadow(line((k.W[:, 0] * 2.0) % 1 - .5, .16) * .45), k.over(CREAM, sm(2.6, 3.6, k.W[:, 0]) * .6))); add(CREAM, tube([(s * .56, -3.35, 10.02), (s * .58, -3.5, 10.4), (s * .52, -3.42, 10.78)], lambda t: .15 * (1 - .85 * t), 6, 3), kind="candy")
    hd = lambda p, n: (n.x * .35, .25, -1) if p[2] < 11.8 else (n.x * .5, .9, .5)
    tufts(f, (0, -1.0, 11.0), [(s * 1.0, -.55 + .4 * i, -.35 - .1 * i) for s in (-1, 1) for i in range(4)] + [(x, -.9, 1.0) for x in (-.7, -.25, .25, .7)] + [(x, -.2, 1.0) for x in (-.5, 0, .5)] + [(x, -1.0, -.95) for x in (-.7, -.35, 0, .35, .7)], FU, fur_, 1.3, .5, hd, 3)
    B("Torso"); dn = lambda p, n: (n.x * .2, n.y * .2, -1)
    for z, m, L, o in ((9.6, 12, 1.7, .1), (7.2, 11, 1.7, .4), (5.0, 11, 1.6, .2)): tufts(f, (0, .2, z), [d for d in [(math.sin(a), -math.cos(a), 0) for a in [2 * PI * (i + o) / m for i in range(m)]] if not (abs(d[0]) < .45 and d[1] < 0 and z > 6)], FU, fur_, L, .66, dn, int(z))
    for s in (-1, 1): [tufts(f, (s * 1.95, .1, z), [(math.sin(a), -math.cos(a), 0) for a in [2 * PI * (i + .3 * z) / 7 for i in range(7)] if abs(math.sin(a) + s) > .55], FU, fur_, 1.3, .52, dn, int(z * 3) + s) for z in (2.7, 1.5)]
    for s, bn in ((-1, "ArmL"), (1, "ArmR")):
        B(bn); sh, el, wr = (s * 3.3, .2, 9.7), (s * 4.4, -.4, 6.4), (s * 4.7, -1.0, 3.6); a = U(ell(sh, (1.6, 1.7, 1.6)), cone(sh, el, 1.35, 1.12), ell(el, (1.2, 1.2, 1.35)), cone(el, wr, 1.18, 1.0), k=.5); w = (wr[0], wr[1], wr[2] - .9); hf = U(ell(w, (1.15, 1.15, 1.05)), *[cone((wr[0] + q * .58, wr[1] - .4, wr[2] - 1.5), (wr[0] + q * .62, wr[1] - .75, wr[2] - 2.5), .40, .30) for q in (-1, 0, 1)], cone((wr[0] - s * .8, wr[1] - .6, wr[2] - .9), (wr[0] - s * 1.25, wr[1] - 1.1, wr[2] - 1.7), .36, .28), k=.2)
        skin(a, (min(sh[0], wr[0]) - 2, -2.6, 2.2), (max(sh[0], wr[0]) + 2, 2.2, 11.6), 380, FU, fur_, voxel=.13, dens=.9)
        def hp_(k): k.over(lite(SK), sm(-.1, .7, k.N[:, 2]) * .4); k.over(SKD, sm(.1, .6, fbm(k.P, .8, 3)) * .5); k.over(SKD, line((k.P[:, 2] * 2.2) % 1 - .5, .12) * (k.P[:, 2] < 2.1) * .6)
        skin(hf, (wr[0] - 1.9, wr[1] - 1.9, wr[2] - 3.0), (wr[0] + 1.9, wr[1] + 1.4, wr[2] + .3), 340, SK, hp_, voxel=.09, dens=.9)
        for c, z in ((sh, 9.3), (el, 6.6), (wr, 4.0)): cc = (c[0] if z != 9.3 else s * 3.6, c[1], z); tufts(a, cc, [d for d in [(math.sin(b), -math.cos(b), 0) for b in [2 * PI * (i + .3 * z) / 7 for i in range(7)]] if not (z > 9 and d[0] * s < -.2)], FU, fur_, 1.5 if z > 5 else 1.2, .56, dn, int(z) + s)

# ---------------------------------------------------------------- ворона
def Crow():
    item("Crow", 512, note="Ворона: крадёт груз", smooth=55, fit=.5); K_ = 2.0; q3 = lambda *p: tuple(v * K_ for v in p); CB, CBL, CV = C(66, 66, 104), C(98, 112, 178), C(108, 78, 158); E = {}
    body = U(ell(q3(0, .1, 0), q3(.68, 1.15, .64)), ell(q3(0, -.75, .15), q3(.55, .5, .52)), k=.4); hd = U(ell(q3(0, -1.05, .32), q3(.55, .56, .52)), k=.2); f = U(body, hd, k=.35); E.update({s: surf(f, q3(s * .22, -1.05, .42), (s * .75, -1, .1)) for s in (-1, 1)})
    def pal(k):
        y, z = k.P[:, 1], k.P[:, 2]; k.over(CBL, sm(.2, .9, k.N[:, 2]) * .5); k.over(CV, sm(.1, .7, noise(k.P, .8, 4)) * .35); coat(k, (.45, 1, .45), .5, .4, .5)
        if (y < -2.2).any(): [eye(k, E[s], .26, C(255, 214, 70), (s * .9, -1, .1), .45, 1, rim=C(34, 30, 56), lid=.55) for s in (-1, 1)]
    h = half(q3(0, -.72, .15), (0, -1, .15)); B("Torso"); skin(inter(f, h, .02), q3(-1.0, -1.4, -.9), q3(1.0, 1.5, .95), 340, CB, pal); B("Head"); skin(headpart(f, h, .3), q3(-.8, -1.9, -.6), q3(.8, -.3, 1.05), 300, CB, pal, dens=1.6)
    BK = C(250, 176, 66); add(BK, loft([[(x * K_, y * K_, z * K_) for x, z in ((-w, zc), (0, zc + u), (w, zc), (0, zc - d))] for y, w, zc, u, d in ((-1.42, .22, .28, .20, .06), (-1.72, .17, .26, .16, .05), (-2.05, .05, .13, .09, .03))], .04), kind="candy", fn=lambda k: k.over(C(196, 104, 60), sm(-1.8 * K_, -2.05 * K_, k.P[:, 1]) * .6)); add(BK, loft([[(x * K_, y * K_, z * K_) for x, z in ((-w, zc), (0, zc + .03), (w, zc), (0, zc - d))] for y, w, zc, d in ((-1.4, .17, .18, .14), (-1.85, .05, .08, .05))], .03), kind="candy")
    for i in range(3): tuft(q3((i - 1) * .16, -1.0, .8), (0, 0, 1), (0, .8, .7), .62, .2, CB, pal)
    def feather(p, d, L, w, n=(0, 0, 1), t=.05):
        d = V(d).normalized(); n = V(n); s = d.cross(n).normalized(); n = s.cross(d); bm = bmesh.new(); O = [(0, .35), (.25, .9), (.7, 1.0), (.92, .7), (1.0, 0)]; up = [[bm.verts.new(V(p) + d * L * a + s * w * b * e + n * (t * z - .10 * L * a * a)) for a, b in O[:-1]] for e, z in ((-1, 0), (0, 1), (1, 0), (0, -1))]; tip = bm.verts.new(V(p) + d * L - n * .10 * L)
        for i in range(4):
            a, b = up[i], up[(i + 1) % 4]; [bm.faces.new((a[j], b[j], b[j + 1], a[j + 1])) for j in range(3)]; bm.faces.new((a[3], b[3], tip))
        bm.faces.new([u[0] for u in up]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); P0, dd, ss = np.array(p), np.array(d), np.array(s)
        def ff(k): u = (k.P - P0) @ dd / L; v = (k.P - P0) @ ss / w; k.over(CBL, sm(.3, .9, k.N[:, 2]) * .35); k.over(CV, sm(.5, 1, u) * .3); k.over(C(40, 38, 68), sm(.35, .0, u) * .5); k.over(CBL, line(v, .10) * .7); k.over(C(40, 38, 68), line((u * 7 + np.abs(v) * 1.2) % 1 - .5, .14) * .3); k.over(CBL, sm(.72, .95, np.abs(v)) * .3)
        add(CB, bm, kind="matte", fn=ff, dens=.9)
    B("Torso"); [feather(q3(i * .10, 1.0, .02 + .01 * abs(i)), (i * .22, 1, -.02), 2.9 - .12 * abs(i), .42) for i in (-2, -1, 1, 2, 0)]
    for s in (-1, 1): lath(BK * .8, [q3(s * .24, .15, -.5), q3(s * .25, .45, -.72)], .10, 5, 1, None, "candy"); [lath(BK * .8, [q3(s * .25, .45, -.72), q3(s * .25 + i * .12, .25 - .05 * (i == 0), -.86)], .06, 4, 1, None, "candy") for i in (-1, 0, 1)]
    for p in ITEMS["Crow"]["parts"]: p.setdefault("bone", "Torso")
    for s, bn in ((-1, "WingL"), (1, "WingR")):
        B(bn); wf = U(ell(q3(s * .7, -.05, .15), q3(.62, .46, .16)), cone(q3(s * .9, -.12, .15), q3(s * 2.0, -.22, .16), .30 * K_, .13 * K_), k=.4); skin(wf, q3(min(s * .0, s * 2.3), -.8, -.2), q3(max(s * .0, s * 2.3), .6, .5), 160, CB, pal)
        for i in range(9): t = i / 8; a = 1.45 - 1.25 * t ** 1.5; feather(q3(s * (.55 + 1.45 * t), .05 - .15 * t, .12), (s * math.cos(a), math.sin(a), 0), (1.0 + .55 * math.sin(t * PI * .7)) * K_, .36, t=.05)
        for i in range(5): t = i / 4; feather(q3(s * (.55 + 1.2 * t), -.08 - .08 * t, .24), (s * (.25 + .35 * t), 1, .02), .62 * K_, .32, t=.05)
def YetiSnowball():
    item("YetiSnowball", 512, note="Снежок йети", smooth=40); B("Torso"); q = random.Random(3); BL = [((0, 0, 1.6), 1.38)] + [((1.0 * math.cos(i * 2.4) * math.sqrt(1 - (1 - i / 5.5) ** 2), 1.0 * math.sin(i * 2.4) * math.sqrt(1 - (1 - i / 5.5) ** 2), 1.6 + (1 - i / 5.5)), q.uniform(.55, .72)) for i in range(11)]
    def sn(k): P = k.P; k.P = P + np.array([0, 0, 30], np.float32); snow(k); k.P = P; k.over(SNOWD, sm(.25, .02, vor(k.P, 1.0, 4)[0]) * .3); [k.over(C(150, 184, 236), sm(.10, .05, np.abs(np.linalg.norm((k.P - np.array(c)) * [1, 1, .55], axis=1) - .1) - .12) * .6) for c in ((.5, -1.3, 2.0), (-.1, -1.45, 2.05), (-.65, -1.25, 1.95))]
    _add(SNOWC, blobs(BL, .14, 420, 3), kind="cream0", fn=sn); [rockice((.42, .36, .34), (1.35 * math.cos(a), 1.35 * math.sin(a), z), (a, 0, a), i, 9, .8, capped=False) for i, (a, z) in enumerate(((.4, 2.1), (2.6, 1.2), (4.4, 2.4), (5.4, .8)))]
ALL = {f.__name__: f for f in (Fox, Husky, PolarBear, Seal, IceGolem, Yeti, Crow, YetiSnowball)}

def split_bones(out):
    """общий меш зверя -> по мешу на кость: Имя.blend (туловище) и Имя_Кость.blend, картинка одна"""
    for n, pid in KEEP.items():
        bones = [p.get("bone", "Torso") for p in ITEMS[n]["parts"]] if n in ITEMS else []
        if len(set(bones)) < 2: continue
        f = os.path.join(out, n + ".blend"); fit = 1
        with bpy.data.libraries.load(os.path.abspath(f)) as (a, b): b.objects = [n]
        src = b.objects[0]; src.name = "src"; mat = src.data.materials[0]; info = json.load(open(f[:-6] + ".json", encoding="utf8")); info["bones"] = {}
        for bn in dict.fromkeys(["Torso"] + bones):
            me = src.data.copy(); bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in range(len(pid)) if bones[pid[i] - 1] != bn], context='FACES'); bm.to_mesh(me); bm.free(); nm = n if bn == "Torso" else f"{n}_{bn}"; ob = bpy.data.objects.new(nm, me); me.name = nm; info["bones"][bn] = len(me.polygons)
            bpy.data.libraries.write(os.path.abspath(os.path.join(out, nm + ".blend")), {ob}, fake_user=True); bpy.data.objects.remove(ob)
        json.dump(info, open(f[:-6] + ".json", "w", encoding="utf8"), ensure_ascii=False); print("BONES", n, info["bones"], flush=True)
if __name__ == "__main__":
    import json
    ov = pk.uv_overlap
    def keep(me, size):
        a = np.empty(len(me.polygons), np.int32); me.attributes["pid"].data.foreach_get("value", a); KEEP[me.name] = a.copy(); return ov(me, size)
    pk.uv_overlap = keep; pk.shade = lambda c: c * .56 + C(64, 58, 140) * .2
    soften(); run(ALL); split_bones(sys.argv[sys.argv.index("--") + 1])
