"""Живые звери на костях: лиса, хаски, белый медведь, тюлень, йети, голем, ворона, снегирь, заяц (сборка — creature.py, раскраска из paint_beasts.py).
sh blender/roadside_all.sh blender/live_beasts.py Models/BeastsLive ПАПКА_ЛОГОВ Fox Husky PolarBear Seal Yeti IceGolem Crow Bird Hare"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from creature import *
import creature as cr

# ---------------------------------------------------------------- четыре лапы: кости и поля
def quad(sh, el, wr, fo, hi, kn, ho, bo, r, paw, tail, spine, neck, head, jaw, ear):
    """точки левых лап; r = радиусы (плечо, локоть, запястье, бедро, колено, пятка); paw — полуоси ступни"""
    J = {"Root": (None, spine[0]), "Hips": ("Root", spine[1]), "Chest": ("Root", spine[2]), "Neck": ("Chest", neck), "Head": ("Neck", head), "Jaw": ("Head", jaw), "EarL": ("Head", ear), "Tail1": ("Hips", tail[0]), "Tail2": ("Tail1", tail[1]),
         "FrontL1": ("Chest", sh), "FrontL2": ("FrontL1", el), "FrontL3": ("FrontL2", wr), "BackL1": ("Hips", hi), "BackL2": ("BackL1", kn), "BackL3": ("BackL2", ho)}
    up = lambda p, z: (p[0], p[1], p[2] + z)
    F = {"FrontL1": U(ell((sh[0] * .92, sh[1] + .1, sh[2] - .1), (r[0] * 1.0, r[0] * 1.35, r[0] * 1.7)), cone(sh, el, r[0] * .9, r[1] * 1.15), k=r[0] * .5), "FrontL2": cone(el, wr, r[1], r[2]),
         "FrontL3": U(cone(wr, up(fo, paw[2] * 1.1), r[2], r[2] * .96), ell((fo[0], fo[1] - paw[1] * .3, paw[2] * .92), paw), k=r[2] * .8),
         "BackL1": U(ell((hi[0] * .92, hi[1] + .05, hi[2] - .25), (r[3] * .95, r[3] * 1.45, r[3] * 1.6)), cone((hi[0], hi[1], hi[2] - .3), kn, r[3] * .95, r[4] * 1.1), k=r[3] * .5), "BackL2": cone(kn, ho, r[4], r[5]),
         "BackL3": U(cone(ho, up(fo_ := bo, paw[2] * 1.1), r[5], r[5] * .95), ell((bo[0], bo[1] - paw[1] * .3, paw[2] * .92), paw), k=r[5] * .8)}
    return pair(J), pair(F)
def legs(F): return U(*[F[k + s + str(i)] for k in ("Front", "Back") for s in "LR" for i in (1, 2, 3)], k=.12)
def toes(k, x, y, w, front, z=.4, gap=.33, col=None):
    """бороздки между пальцами"""
    u = np.abs(np.abs(k.P[:, 0]) - x); k.over(cool(cool(k.col)) if col is None else col, sm(w * .13, w * .05, np.abs(u - w * gap)) * (k.P[:, 1] < y) * (np.abs(k.P[:, 1] - y) < front) * (k.P[:, 2] < z) * .9)

def dog2(n, cfg):
    pal, col, w, g = cfg["paint"], cfg["col"], cfg["w"], cfg["leg"]; x = .62 * (w * .5 + .5); T = cfg["tail"]; Tp, Tr = T
    J, F = quad((x, -1.55, 3.05), (x * 1.08, -1.05, 2.25), (x * 1.08, -1.5, .92), (x * 1.08, -1.72, 0), (x * .96, 1.55, 3.15), (x * 1.1, 1.05, 2.15), (x * 1.08, 2.05, 1.15), (x * 1.08, 1.85, 0),
                (.42 * g, .27 * g, .215 * g, .52 * g, .30 * g, .20 * g), (.31, .46, .22), [Tp[0], Tp[cfg.get("bend", 2)]], ((0, .3, 3.3), (0, .3, 3.35), (0, .15, 3.35)), (0, -1.7, 3.55), (0, -2.75, 4.3), cfg["jaw"], cfg["ear"])
    m = cfg.get("bend", 2); F["Tail1"] = chain(Tp[:m + 1], Tr[:m + 1], k=.2); F["Tail2"] = chain(Tp[m:], Tr[m:], k=.2)
    F["Chest"] = U(ell((0, -1.15, 3.1), (1.0 * w, 1.6, 1.18 * cfg["h"])), ell((0, -.1, 3.14), (.86 * w, 1.1, .96)), k=.6); F["Hips"] = U(ell((0, .7, 3.12), (.82 * w, 1.1, .9)), ell((0, 1.55, 3.08), (.92 * w, 1.1, 1.0)), k=.6)
    F["Neck"] = U(cone((0, -1.8, 3.45), (0, -2.75, 4.2), 1.0 * w, .74), ell((0, -2.15, 3.05), (.82 * w, .68, 1.0)), k=.5); H, ears, E = cfg["head"](); F["EarL"] = ears; F["EarR"] = (lambda q: lambda P: q(P * np.array([-1, 1, 1])))(ears); F["Head"] = H
    z0, kk, yc = cfg["lip"]; up, jw = jaws(H, z0, kk, yc); F["Jaw"] = jw; cr.rig(n, J, F, .15, dict(F=(x * 1.08, -1.72, 0), B=(x * 1.08, 1.85, 0), Root=(0, .3, 3.3)))
    trunk = cut(U(F["Chest"], F["Hips"], k=.7), ell((0, .5, 1.75), (1.5, 1.5, .5)), .6); body = U(U(trunk, F["Neck"], k=.6), legs(F), k=.28); body = U(body, U(F["Tail1"], F["Tail2"], k=.2), k=.25); full = U(body, up, k=.35); whole = U(body, H, k=.35); E["f"] = whole; cfg["E"].update(E)
    h = half((0, -2.35, 3.85), (0, -1, .6)); lo, hi = cfg["box"]
    def bodyp(k): pal(k); toes(k, x * 1.08, 9, .62, 99, .34) if 0 else None; [toes(k, x * 1.08, y - .30, .60, .8, .36) for y in (-1.72, 1.85)]
    def headp(k): pal(k); inmouth(k, z0, kk, yc, True, H)
    def jawp(k): pal(k); inmouth(k, z0, kk, yc, False, H)
    cr.hide(full, h, np.minimum(lo, (-1.5, -5.6, 2.7)), np.maximum(hi, (1.5, -1.6, 6.8)), cfg["tris"], 900, col, bodyp, headp, .05)
    skin(jw, (-1.0, -5.6, 3.2), (1.0, yc + .5, z0 + .3), 190, col, jawp, dens=1.6, voxel=.035); last(bone="Jaw")
    tip = cfg["tip"]; on("Jaw", C(250, 128, 140), loft([[(q * .19 * a, y, z0 + kk * (y - yc) + .02 + b * .05) for q, b in ((-1, 0), (0, 1), (1, 0), (0, -1))] for y, a in ((yc + .1, .8), (yc - .45, 1.0), (tip + .42, .85), (tip + .26, .3))], .03), kind="candy", fn=lambda k: k.shadow(line(k.P[:, 0], .03) * (k.N[:, 2] > .3) * .5), dens=1)
    for s in (-1, 1):
        zz = lambda y: z0 + kk * (y - yc); fang("Head", (s * cfg["fw"], tip + .34, zz(tip + .34) + .04), (0, 0, -1), .20, .055); fang("Jaw", (s * (cfg["fw"] - .05), tip + .24, zz(tip + .24) - .05), (0, 0, 1), .16, .05)
        for j in range(3): y = tip + .55 + .2 * j; fang("Head", (s * (cfg["fw"] + .03 + .03 * j), y, zz(y) + .03), (0, 0, -1), .09, .05)
    cfg["extra"](whole); fl = lambda p, n: (0, .9 if p[1] > -1.6 else .25, -.42)
    tuftsw(body, (0, -2.0, 3.0), [(math.sin(a) * .9, -1.0, b) for a, b in ((-.9, -.1), (-.45, -.35), (0, -.55), (.45, -.35), (.9, -.1), (-.35, .1), (.35, .1), (0, -.05))], col, pal, .8, .3, lambda p, n: (0, -.25, -1), 3)
    tuftsw(body, (0, 1.6, 2.9), [(s, .3 + .3 * i, -.35 - .1 * i) for s in (-1, 1) for i in range(3)], col, pal, .6, .24, lambda p, n: (0, .7, -.8), 5)
    tuftsw(body, (0, -1.6, 3.4), [(q, y, 1) for q, y in ((0, -.4), (-.3, .1), (.3, .1), (0, .6))], col, pal, .62, .26, lambda p, n: (0, 1, -.16), 7)
    q = random.Random(4); tf = U(F["Tail1"], F["Tail2"], k=.2)
    for i in range(1, len(Tp) - 1):
        d = (V(Tp[i + 1]) - V(Tp[i - 1])).normalized(); o = d.orthogonal().normalized()
        for j in range(5): a = 2 * PI * j / 5 + i; r = Matrix.Rotation(a, 3, d) @ o; p = surf(tf, Tp[i], r); tuftw(p, r, d + r * .25, q.uniform(.7, .95), .3, col, pal)
def Fox():
    item("Fox", 1024, note="Лиса", fit=.5, smooth=60); OR, ORD, WH, SOCK = C(244, 126, 44), C(204, 84, 40), C(255, 244, 226), C(74, 46, 56); E = {}
    def pal(k):
        x, y, z = k.P.T; n = .16 * noise(k.P, 2.6, 4) + .10 * noise(k.P, 5.5, 8); k.over(ORD, sm(3.5, 4.0, z + n) * (y > -2.2) * .55 * sm(-.0, .4, k.N[:, 2])); wb = sm(.06, -.06, np.where(y > -2.6, z - 2.42 - n + .25 * np.abs(x), 9)) * (y < 2.2); wc = sm(.62, .50, np.abs(x) + n) * sm(3.72, 3.6, z) * (y < -1.9) * (y > -3.3); k.over(WH, np.maximum(wb * (z > 1.9), wc * (z > 1.75)))
        ch = sm(.06, -.06, z - (4.12 + .34 * sm(.25, .8, np.abs(x)) + n * .7)) * (y < -2.75); k.over(WH, ch); k.over(WH, sm(5.75, 6.0, y + n * 1.6)); k.over(SOCK, sm(1.42, 1.18, z + n * .8) * (y < 3)); k.over(SOCK, sm(5.75, 5.95, z + n * .4) * (y < -2.4)); coat(k, (.4, 1, .55), .36)
        if (y < -4).any():
            k.over(C(255, 206, 190), sm(-.25, -.45, k.N[:, 1]) * (z > 5.28) * sm(.24, .15, np.abs(np.abs(x) - .66 - (z - 5.4) * .16)) * sm(5.95, 5.6, z) * .9); [eye(k, E[s], .215, C(255, 178, 52), (s * .62, -1, .25), .62, 1.35) for s in (-1, 1)]; k.over(C(60, 34, 52), sm(.05, .02, np.abs(z - 3.98 - .06 * (y + 3.95))) * (y < -3.9) * (y > -4.12) * .7)
    def head():
        ear = cut(ell((.66, -3.0, 5.55), (.40, .17, .86), (R(-8), R(12), 0)), ell((.68, -3.24, 5.5), (.22, .12, .52), (R(-8), R(12), 0)), .06)
        f = U(ell((0, -3.35, 4.62), (.98, .92, .84)), mirror_x(ell((.52, -3.35, 4.25), (.56, .56, .46))), cone((0, -3.9, 4.34), (0, -5.0, 4.14), .46, .21), cone((0, -3.8, 4.0), (0, -4.78, 3.92), .36, .15), mirror_x(ell((.36, -3.8, 4.95), (.28, .3, .16))), k=.26); f = U(f, mirror_x(ear), k=.12); return f, ear, {s: surf(f, (s * .42, -3.4, 4.62), (s * .16, -1, .06)) for s in (-1, 1)}
    def extra(f): on("Head", BLK, ball(.19, 9, 6), (0, -5.17, 4.24), (0, 0, 0), (1.2, .9, .9), kind="candy")
    dog2("Fox", dict(E=E, paint=pal, col=OR, w=.94, h=.96, tris=1700, head=head, extra=extra, leg=.92, lip=(3.98, .06, -3.95), tip=-5.2, fw=.13, jaw=(0, -3.7, 3.98), ear=(.6, -3.0, 5.0), box=((-1.7, -3.4, -.05), (1.7, 7.2, 5.2)), bend=2, tail=([(0, 2.35, 3.5), (0, 3.4, 3.25), (0, 4.7, 3.05), (0, 5.9, 3.2), (0, 6.75, 3.6)], [.26, .66, .95, .74, .12]))); cr.SK["Fox"]["fit"] = .5
def Husky():
    item("Husky", 1024, note="Хаски", fit=.72, smooth=60); GR, GRD, WH = C(122, 134, 168), C(74, 78, 114), C(252, 250, 250); E = {}
    def pal(k):
        x, y, z = k.P.T; n = .14 * noise(k.P, 2.6, 4) + .09 * noise(k.P, 5.5, 8); k.over(GRD, sm(3.55, 3.95, z + n) * (y > -2.6) * (y < 2.4) * .75); wb = sm(.06, -.06, np.where(y > -2.7, z - 2.62 - n + .3 * np.abs(x) * (y > -1.6), 9)) * (y < 2.6); wc = sm(.74, .60, np.abs(x) + n) * sm(3.95, 3.8, z) * (y < -1.9) * (y > -3.4); k.over(WH, np.maximum(wb, wc)); k.over(WH, sm(1.75, 1.5, z + n) * (y < 3)); k.over(WH, sm(.0, .25, y - 3.4 - (z - 4.3) * .55 + n) * (y > 2.6) * .95)
        fm = (y < -2.75); m1 = sm(.06, -.06, z - 4.30 - n * .5 - .1 * np.abs(x)); m2 = sm(.05, -.05, np.hypot(np.abs(x) - .42, (z - 4.98) * 1.3) - .24); m4 = sm(.07, -.07, np.hypot(np.abs(x) - .62, z - 4.42) - .40); k.over(GRD, fm * sm(4.4, 4.7, z + n) * .55); k.over(WH, fm * np.clip(m1 + m2 + m4, 0, 1)); coat(k, (.4, 1, .55), .36)
        if (y < -4).any(): k.over(C(246, 186, 186), sm(-.25, -.45, k.N[:, 1]) * (z > 5.36) * sm(.2, .12, np.abs(np.abs(x) - .58 - (z - 5.5) * .12)) * sm(5.95, 5.7, z) * .9); [eye(k, E[s], .20, C(92, 196, 255), (s * .55, -1, .2), .55, 1.0) for s in (-1, 1)]
    def head():
        ear = cut(ell((.58, -3.0, 5.6), (.32, .16, .62), (R(-8), R(9), 0)), ell((.59, -3.2, 5.58), (.17, .11, .38), (R(-8), R(9), 0)), .05)
        f = U(ell((0, -3.3, 4.62), (1.0, .92, .86)), mirror_x(ell((.5, -3.35, 4.25), (.6, .58, .5))), cone((0, -3.85, 4.30), (0, -4.8, 4.13), .54, .32), cone((0, -3.7, 3.98), (0, -4.65, 3.88), .44, .22), mirror_x(ell((.36, -3.8, 4.98), (.3, .3, .17))), k=.26); f = U(f, mirror_x(ear), k=.12); return f, ear, {s: surf(f, (s * .42, -3.4, 4.62), (s * .14, -1, .05)) for s in (-1, 1)}
    def extra(f):
        on("Head", BLK, ball(.22, 9, 6), (0, -5.1, 4.3), (0, 0, 0), (1.25, .85, .9), kind="candy")
        on("Neck", C(222, 60, 58), torus(1.08, .17, 20, 6, sec=lambda t: 1.0), (0, -2.12, 3.62), (R(-38), 0, 0), (1.06, 1, 1.06), kind="cream", fn=lambda k: k.over(C(255, 214, 96), sm(.09, .05, np.abs(((k.W[:, 0] * 2.2) % 1) - .5) * .5) * line(k.L[:, 1], .1))); on("Neck", C(255, 206, 80), lathe([(0, -.05), (.24, -.05), (.26, 0), (.24, .05), (0, .05)], 10), (0, -3.02, 2.72), (PI2 * .8, 0, 0), kind="candy")
    dog2("Husky", dict(E=E, paint=pal, col=GR, w=1.08, h=1.04, tris=1700, head=head, extra=extra, leg=1.12, lip=(3.94, .06, -3.95), tip=-5.12, fw=.2, jaw=(0, -3.65, 3.94), ear=(.54, -3.0, 5.15), box=((-1.8, -3.4, -.05), (1.8, 3.95, 6.3)), bend=2, tail=([(0, 2.3, 3.6), (0, 3.0, 4.25), (0, 3.15, 5.05), (0, 2.6, 5.6), (0, 1.95, 5.45)], [.3, .48, .56, .46, .1]))); cr.SK["Husky"]["fit"] = .72

# ---------------------------------------------------------------- белый медведь
def PolarBear():
    item("PolarBear", 1024, note="Белый медведь", smooth=60); BF, CREAMY = C(246, 246, 250), C(250, 232, 200); E = {}; n = "PolarBear"
    J, F = quad((1.25, -2.3, 3.95), (1.4, -1.75, 2.65), (1.4, -2.4, 1.15), (1.4, -2.75, 0), (1.2, 2.85, 3.95), (1.42, 2.05, 2.55), (1.4, 3.3, 1.2), (1.4, 2.95, 0), (1.05, .84, .72, 1.2, .9, .74), (.98, 1.28, .46), [(0, 4.9, 4.8), (0, 5.2, 4.75)], ((0, .4, 4.5), (0, .5, 4.6), (0, .2, 4.6)), (0, -3.2, 5.0), (0, -5.3, 5.55), (0, -6.55, 5.05), (1.05, -5.6, 6.5))
    F["Chest"] = U(ell((0, -1.9, 4.45), (2.1, 2.5, 2.2)), ell((0, -.2, 4.4), (2.15, 1.8, 2.15)), ell((0, -2.0, 5.8), (1.2, 1.5, .95)), k=1.2); F["Hips"] = U(ell((0, 1.4, 4.35), (2.2, 2.4, 2.2)), ell((0, 3.0, 4.35), (2.0, 1.9, 2.05)), k=1.0); F["Neck"] = cone((0, -3.4, 5.0), (0, -5.4, 5.5), 1.75, 1.3); F["Tail1"] = ell((0, 5.0, 4.7), (.5, .5, .5)); F["Tail2"] = ell((0, 5.35, 4.6), (.25, .25, .25))
    ear = cut(ell((1.08, -5.6, 6.85), (.44, .24, .46), (0, R(20), 0)), ell((1.1, -5.85, 6.88), (.24, .12, .26), (0, R(20), 0)), .06); F["EarL"] = ear; F["EarR"] = lambda P: ear(P * np.array([-1, 1, 1]))
    H = U(ell((0, -6.0, 5.75), (1.42, 1.3, 1.22)), cone((0, -6.8, 5.45), (0, -8.0, 5.25), .86, .60), cone((0, -6.6, 4.95), (0, -7.75, 4.82), .72, .44), mirror_x(ell((.8, -6.2, 5.3), (.72, .8, .72))), mirror_x(ell((.5, -6.9, 6.25), (.42, .35, .2))), k=.4); H = U(H, mirror_x(ear), k=.12); F["Head"] = H; z0, kk, yc = 4.98, .05, -6.95; up, jw = jaws(H, z0, kk, yc, .45); F["Jaw"] = jw
    cr.rig(n, J, F, .32, dict(F=(1.4, -2.75, 0), B=(1.4, 2.95, 0), Root=(0, .4, 4.5))); trunk = U(U(F["Chest"], F["Hips"], k=1.4), F["Neck"], k=1.1); body = U(U(trunk, legs(F), k=.7), F["Tail1"], k=.3); full = U(body, up, k=.5); whole = U(body, H, k=.5); E.update({s: surf(whole, (s * .62, -6.3, 5.95), (s * .1, -1, .12)) for s in (-1, 1)})
    def pal(k):
        x, y, z = k.P.T; m = noise(k.P, .8, 4); k.over(CREAMY, sm(4.3, 2.6, z + m * .4) * .45 * (y > -5)); k.over(C(196, 210, 240), sm(.1, -.6, k.N[:, 2]) * .4); k.over(CREAMY, sm(-6.9, -7.7, y) * .4); coat(k, (.42, 1, .5), .8, .26, .2)
        for yy in (-2.75, 2.95): toes(k, 1.4, yy - .85, 1.9, 1.4, .7, .14); toes(k, 1.4, yy - .85, 1.9, 1.4, .7, .40)
        if (y < -7).any(): [eye(k, E[s], .20, C(74, 48, 44), (s * .5, -1, .25), .6, 1, lid=.45) for s in (-1, 1)]; k.over(C(236, 170, 176), (z > 6.6) * sm(-.2, -.45, k.N[:, 1]) * sm(.28, .18, np.hypot(np.abs(x) - 1.12, (z - 6.9) * .9)) * .8); k.over(BLK, sm(.05, .02, np.abs(x)) * (y < -8.4) * (z > z0) * .8)
    h = half((0, -4.2, 5.2), (0, -1, .2)); cr.hide(full, h, np.minimum((-3, -6.2, -.05), (-2.4, -9.2, 3.3)), np.maximum((3, 5.9, 8), (2.4, -3.2, 7.8)), 1900, 950, BF, pal, lambda k: (pal(k), inmouth(k, z0, kk, yc, True, H)), .07, 1.6)
    skin(jw, (-1.6, -9, 3.6), (1.6, yc + .7, 5.4), 220, BF, lambda k: (pal(k), inmouth(k, z0, kk, yc, False, H)), dens=1.5, voxel=.055); last(bone="Jaw"); on("Head", BLK, ball(.34, 10, 6), (0, -8.52, 5.56), (0, 0, 0), (1.25, .8, .85), kind="candy"); zz = lambda y: z0 + kk * (y - yc)
    on("Jaw", C(232, 118, 136), loft([[(q * .36 * a, y, zz(y) + .02 + b * .09) for q, b in ((-1, 0), (0, 1), (1, 0), (0, -1))] for y, a in ((-6.8, .8), (-7.4, 1.0), (-7.85, .85), (-8.05, .3))], .03), kind="candy", fn=lambda k: k.shadow(line(k.P[:, 0], .05) * (k.N[:, 2] > .3) * .5))
    for s in (-1, 1):
        fang("Head", (s * .36, -8.18, zz(-8.18) + .06), (0, 0, -1), .42, .11); fang("Jaw", (s * .28, -8.0, zz(-8.0) - .08), (0, 0, 1), .34, .10); [fang("Head", (s * (.42 + .04 * j), -7.75 + .35 * j, zz(-7.75 + .35 * j) + .05), (0, 0, -1), .17, .09) for j in range(3)]; [fang("Head", (s * .12, -8.42, zz(-8.4) + .05), (0, 0, -1), .14, .07)]
        for i in range(4): p = surf(whole, (0, -5.9, 5.4), (s, .1 + .2 * i, -.3 - .2 * i)); tuftw(p, (s, 0, 0), (s * .3, .8, -.6), .95, .38, BF, pal)
        for L, yy in (("Front", -2.75), ("Back", 2.95)):
            for q in (-.62, -.2, .2, .62): on(L + side(s) + "3", BLK, tube([(s * 1.4 + q, yy - 1.45, .42), (s * 1.4 + q * 1.05, yy - 1.75, .36), (s * 1.4 + q * 1.08, yy - 1.95, .1)], lambda t: .12 * (1 - .8 * t), 5, 2), kind="candy", dens=.8)
    back = lambda p, n: (0, .75, -.6); tuftsw(trunk, (0, -2.2, 4.2), [(math.sin(a), -.2, -math.cos(a)) for a in (-.4, 0, .4)] + [(math.sin(a), .9, -math.cos(a)) for a in (-.5, 0, .5)], BF, pal, 1.0, .42, back, 3); tuftsw(trunk, (0, 1.4, 4.2), [(math.sin(a), .1, -math.cos(a)) for a in (-.8, -.3, .3, .8)], BF, pal, 1.0, .42, back, 4); tuftsw(body, (0, -1.8, 5.2), [(x, y, 1) for x, y in ((-.3, -.5), (.3, -.5), (0, 0), (-.35, .4), (.35, .4))], BF, pal, .9, .46, lambda p, n: (0, 1, -.2), 6)

# ---------------------------------------------------------------- тюлень
def Seal():
    item("Seal", 1024, note="Тюлень", smooth=60); SG, SD, SL = C(150, 168, 206), C(92, 104, 150), C(240, 240, 246); E = {}; n = "Seal"
    J = pair({"Root": (None, (0, .4, 1.1)), "Hips": ("Root", (0, .6, 1.1)), "Chest": ("Root", (0, .2, 1.15)), "Neck": ("Chest", (0, -1.2, 1.5)), "Head": ("Neck", (0, -1.75, 2.1)), "Jaw": ("Head", (0, -2.72, 1.92)), "Tail1": ("Hips", (0, 2.1, .85)), "Tail2": ("Tail1", (0, 3.45, .5)), "FlipL1": ("Chest", (1.0, -.7, .7)), "FlipL2": ("FlipL1", (1.65, -.65, .38))})
    F = {"Chest": U(ell((0, -.2, 1.25), (1.34, 1.7, 1.18)), ell((0, -1.2, 1.4), (1.12, 1.2, 1.15)), k=.5), "Hips": ell((0, 1.1, 1.12), (1.32, 1.7, 1.08)), "Tail1": cone((0, 2.2, .85), (0, 3.5, .5), .80, .40), "Tail2": U(*[ell((q * .52, 4.2, .36), (.4, .85, .14), (0, 0, R(-q * 28))) for q in (-1, 1)], k=.15)}
    F.update(pair({"FlipL1": cone((.95, -.7, .75), (1.6, -.66, .42), .42, .30), "FlipL2": ell((1.95, -.5, .28), (.72, .46, .13), (0, R(12), R(-26)))}))
    H = U(ell((0, -2.2, 2.4), (1.02, 1.0, .94)), mirror_x(ell((.3, -3.02, 2.1), (.38, .36, .3))), ell((0, -2.9, 1.82), (.42, .42, .26)), k=.2); F["Head"] = H; F["Neck"] = cone((0, -1.2, 1.6), (0, -1.9, 2.15), 1.08, .92); z0, kk, yc = 1.9, .04, -2.7; up, jw = jaws(H, z0, kk, yc, .3); F["Jaw"] = jw; cr.rig(n, J, F, .2, dict(Root=(0, .4, 1.1)))
    base = U(U(F["Chest"], F["Hips"], k=.8), F["Tail1"], k=.6); base = U(base, F["Tail2"], F["FlipL1"], F["FlipR1"], k=.3); base = U(base, F["FlipL2"], F["FlipR2"], k=.18); base = U(base, F["Neck"], k=.5); full = U(base, up, k=.4); whole = U(base, H, k=.4); E.update({s: surf(whole, (s * .44, -2.3, 2.6), (s * .2, -1, .08)) for s in (-1, 1)})
    def pal(k):
        x, y, z = k.P.T; m = noise(k.P, .9, 4); k.over(SL, sm(1.15, .55, z + m * .25) * (y > -2)); k.over(SD, sm(1.7, 2.3, z + m * .3) * (y > -1.6) * .45); d, h = dots(k, .95, .30, 6, 0, .8); k.over(SD, sm(.06, -.05, d) * (.45 + .4 * h) * sm(.7, 1.1, z) * (y > -2.0)); d, h = dots(k, .5, .22, 9, 0, .6); k.over(SL, sm(.04, -.03, d) * .4 * sm(.9, 1.3, z) * (y > -2)); k.over(cool(k.col), line((np.abs(x) * 5 + y * 1.2) % 1 - .5, .12) * ((np.abs(x) > 1.6) + (y > 4.0)) * .5); coat(k, (.6, 1, .6), .5, .10, .14)
        if (y < -2.8).any():
            k.over(SL, sm(.44, .32, np.hypot(np.abs(x) - .28, (z - 2.02) * .95)) * (y < -2.5)); [eye(k, E[s], .25, C(52, 44, 66), (s * .5, -1, .15), .72, 1, rim=C(36, 30, 50), lid=.75) for s in (-1, 1)]; d, _ = dots(k, .17, .16, 4, 0, .8); k.over(SD, sm(.02, -.01, d) * sm(.34, .24, np.hypot(np.abs(x) - .3, z - 2.1)) * (y < -2.9)); k.over(BLK, sm(.035, .015, np.abs(x)) * (y < -3.2) * (z > z0) * (z < 2.3))
            for s in (-1, 1): k.over(SD, sm(.13, .08, np.hypot(k.P[:, 1] + 2.05, z - 2.72)) * (np.abs(x) > .7) * .8)
    h = half((0, -1.65, 1.75), (0, -.8, .8)); cr.hide(full, h, np.minimum((-2.9, -3, -.05), (-1.5, -3.8, .9)), np.maximum((2.9, 5.3, 3.2), (1.5, -.9, 3.6)), 1500, 800, SG, pal, lambda k: (pal(k), inmouth(k, z0, kk, yc, True, H)), .05, 1.6, kind="cream")
    skin(jw, (-.9, -3.7, 1.3), (.9, yc + .5, 2.2), 170, SG, lambda k: (pal(k), inmouth(k, z0, kk, yc, False, H)), dens=1.5, voxel=.04, kind="cream"); last(bone="Jaw"); on("Head", BLK, ball(.17, 9, 6), (0, -3.42, 2.32), (0, 0, 0), (1.3, .7, .85), kind="candy")
    for s in (-1, 1):
        for i in range(3): on("Head", SL, tube([(s * .42, -3.25, 2.12 - .09 * i), (s * .85, -3.4, 2.14 - .15 * i), (s * 1.2, -3.25, 2.02 - .21 * i)], lambda t: .022 * (1.1 - t), 3, 2), kind="matte", dens=.6)

# ---------------------------------------------------------------- йети
def Yeti():
    item("Yeti", 1024, note="Йети", smooth=60); FU, FUD, SK_, SKD = C(232, 240, 252), C(150, 178, 226), C(108, 128, 196), C(74, 84, 150); E = {}; n = "Yeti"; sh, el, wr = (3.1, .2, 9.6), (4.4, -.4, 6.5), (4.7, -1.0, 3.8); hp, kn, an = (1.7, .3, 4.1), (1.95, -.35, 2.45), (2.0, .2, .95); w = (wr[0], wr[1], wr[2] - .9)
    J = pair({"Root": (None, (0, .4, 4.6)), "Hips": ("Root", (0, .4, 4.7)), "Chest": ("Root", (0, .5, 5.9)), "Neck": ("Chest", (0, .1, 9.9)), "Head": ("Neck", (0, -.4, 10.5)), "Jaw": ("Head", (0, -1.95, 10.35)), "LegL1": ("Hips", hp), "LegL2": ("LegL1", kn), "LegL3": ("LegL2", an), "ArmL1": ("Chest", sh), "ArmL2": ("ArmL1", el), "ArmL3": ("ArmL2", wr)})
    hf = U(ell(w, (1.15, 1.15, 1.05)), *[cone((wr[0] + q * .58, wr[1] - .4, wr[2] - 1.5), (wr[0] + q * .62, wr[1] - .75, wr[2] - 2.5), .40, .30) for q in (-1, 0, 1)], cone((wr[0] - .8, wr[1] - .6, wr[2] - .9), (wr[0] - 1.25, wr[1] - 1.1, wr[2] - 1.7), .36, .28), k=.2)
    F = {"Hips": U(ell((0, .4, 4.7), (2.75, 2.2, 1.7)), ell((0, .4, 5.4), (2.9, 2.3, 1.4)), k=.6), "Chest": U(ell((0, .3, 6.6), (3.1, 2.45, 2.0)), ell((0, .2, 7.9), (3.6, 2.8, 2.7)), ell((0, 1.0, 9.9), (3.0, 2.2, 1.8)), k=1.0), "Neck": cone((0, .2, 9.9), (0, -.6, 10.6), 1.9, 1.7)}
    F.update(pair({"LegL1": cone((1.65, .3, 4.2), kn, 1.55, 1.2), "LegL2": cone(kn, an, 1.18, 1.0), "LegL3": U(cone(an, (1.98, 0, .85), .95, .8), ell((1.98, -.6, .5), (1.2, 1.7, .52)), *[ell((1.98 + q * .72, -2.15, .42), (.40, .5, .4)) for q in (-1, 0, 1)], k=.25), "ArmL1": U(ell(sh, (1.5, 1.6, 1.55)), cone(sh, el, 1.35, 1.12), k=.5), "ArmL2": U(ell(el, (1.12, 1.12, 1.2)), cone(el, wr, 1.15, .98), k=.3), "ArmL3": hf}))
    H = U(ell((0, -1.0, 11.2), (1.95, 1.75, 1.75)), ell((0, -2.35, 10.75), (1.45, .8, 1.0)), ell((0, -2.55, 11.95), (1.5, .45, .36), (R(-12), 0, 0)), ell((0, -2.75, 10.05), (1.2, .75, .52)), k=.4); H = cut(H, mirror_x(ell((.62, -3.1, 11.35), (.36, .28, .3))), .1); F["Head"] = H; z0, kk, yc = 10.28, .0, -1.95; up, jw = jaws(H, z0, kk, yc, .5, .02); F["Jaw"] = jw; cr.rig(n, J, F, .34, dict(B=(1.98, -.5, 0), Root=(0, .4, 4.6)))
    trunk = U(F["Hips"], F["Chest"], k=1.2); body = U(trunk, U(*[F["Leg" + s + i] for s in "LR" for i in "123"], k=.35), k=.7); body = U(body, F["Neck"], k=.7); body = U(body, U(*[F["Arm" + s + i] for s in "LR" for i in "12"], k=.4), k=.55); full = U(body, up, k=.6); whole = U(body, H, k=.6); E.update({s: surf(whole, (s * .62, -1.6, 11.36), (0, -1, 0)) for s in (-1, 1)})
    def fur_(k): x, y, z = k.P.T; k.over(FUD, sm(.0, -.7, k.N[:, 2]) * .4); k.over(FUD, sm(4.6, .6, z) * .38); coat(k, (.5, .5, 1), .95, .34, .3); k.over(WHITE, sm(.3, .8, k.N[:, 2]) * .4)
    def pal(k):
        fur_(k); x, y, z = k.P.T; m_ = .3 * noise(k.P, 1.1, 5) + .16 * noise(k.P, 2.8, 7); fr_ = k.N[:, 1] < -.2; ch = sm(.10, -.06, np.hypot(x / 1.75, (z - 8.0) / 1.65) - 1 + m_ * .55) * fr_ * (y < -1.0) * (z < 9.75); fa = sm(.08, -.05, np.hypot(x / 1.42, (z - 10.85) / 1.35) - 1 + m_ * .22) * (y < -1.9) * (z > 9.45); ft = sm(1.05, .8, z + m_) * (y < 1.2); m = np.maximum(np.maximum(ch, fa), ft); s = k.col.copy(); sk = np.broadcast_to(SK_, s.shape).copy(); k.col = sk; k.over(lite(SK_), sm(-.1, .7, k.N[:, 2]) * .4); k.over(SKD, sm(.1, .6, fbm(k.P, .7, 3)) * .5); k.over(SKD, line(x, .07) * ch * .8); k.over(SKD, line(np.abs(z - 8.15 + .28 * np.cos(x * 1.7)), .06) * ch * (np.abs(x) < 1.35) * .7); sk = k.col; k.col = mix(s, sk, m); k.over(SKD, line(m - .5, .35) * .4)
        if (z > 11).any(): [eye(k, E[s], .30, C(255, 206, 60), (s * .2, -1, 0), .42, 1.0, rim=C(44, 40, 86), lid=.42) for s in (-1, 1)]; k.over(SKD, sm(.16, .08, np.hypot(np.abs(x) - .22, (z - 10.88) * 1.2)) * (y < -2.6)); k.over(SKD, line(np.abs(z - 11.02 - .1 * np.cos(x * 5)), .05) * (np.abs(x) < .35) * (y < -2.6) * .8)
        if (z < .9).any(): k.over(SKD, sm(.10, .04, np.abs(np.abs(np.abs(x) - 1.98) - .36)) * (y < -1.7) * (z < .8) * .9)
    h = half((0, -.75, 10.1), (0, -.6, 1)); cr.hide(full, h, np.minimum((-6.2, -3.6, -.05), (-2.7, -3.9, 8.6)), np.maximum((6.2, 3.8, 12.4), (2.7, 1.6, 13.6)), 2100, 900, FU, pal, lambda k: (pal(k), inmouth(k, z0, kk, yc, True, H)), .09, 1.6)
    skin(jw, (-1.7, -3.8, 9.2), (1.7, yc + .7, 10.6), 260, SK_, lambda k: (pal(k), inmouth(k, z0, kk, yc, False, H)), voxel=.06, dens=1.4); last(bone="Jaw")
    on("Jaw", C(214, 92, 116), loft([[(q * .55 * a, y, z0 + .02 + b * .12) for q, b in ((-1, 0), (0, 1), (1, 0), (0, -1))] for y, a in ((-1.9, .8), (-2.5, 1.0), (-2.95, .8), (-3.1, .3))], .03), kind="candy", fn=lambda k: k.shadow(line(k.P[:, 0], .06) * (k.N[:, 2] > .3) * .5)); HR = C(226, 206, 176)
    for s in (-1, 1):
        on("Head", HR, tube([(s * 1.2, -.9, 12.2), (s * 2.3, -.7, 12.7), (s * 2.9, -1.2, 13.6), (s * 2.55, -1.9, 14.3)], lambda t: .44 * (1 - .86 * t), 9, 4), kind="matte", fn=lambda k: (k.over(C(142, 104, 106), sm(1.6, .2, k.W[:, 0]) * .7), k.shadow(line((k.W[:, 0] * 2.0) % 1 - .5, .16) * .45), k.over(CREAM, sm(2.6, 3.6, k.W[:, 0]) * .6))); on("Jaw", CREAM, tube([(s * .62, -3.2, 10.0), (s * .66, -3.42, 10.4), (s * .6, -3.36, 10.85)], lambda t: .17 * (1 - .85 * t), 6, 3), kind="candy")
        for j in range(3): fang("Head", (s * (.2 + .3 * j), -3.02 + .12 * j, z0 + .1), (0, 0, -1), .26 + .1 * (j == 1), .11, CREAM); fang("Jaw", (s * (.12 + .24 * j), -3.2 + .06 * j, z0 - .08), (0, 0, 1), .16, .09, CREAM) if j < 2 else None
        def hp_(k): k.over(lite(SK_), sm(-.1, .7, k.N[:, 2]) * .4); k.over(SKD, sm(.1, .6, fbm(k.P, .8, 3)) * .5); k.over(SKD, line((k.P[:, 2] * 2.2) % 1 - .5, .12) * (k.P[:, 2] < 2.1) * .6)
        hm = F["Arm" + side(s) + "3"]; skin(hm, (s * wr[0] - 1.9, wr[1] - 1.9, wr[2] - 3.0), (s * wr[0] + 1.9, wr[1] + 1.4, wr[2] + .3), 300, SK_, hp_, voxel=.09, dens=.9); last(bone="Arm" + side(s) + "3")
        def claw(k): k.over(SKD, sm(.1, .3, k.W[:, 0]) * .3)
        for q in (-1, 0, 1): on("Arm" + side(s) + "3", CREAM, tube([(s * (wr[0] + q * .62), wr[1] - .8, wr[2] - 2.45), (s * (wr[0] + q * .64), wr[1] - .98, wr[2] - 2.75), (s * (wr[0] + q * .64), wr[1] - .98, wr[2] - 3.0)], lambda t: .19 * (1 - .8 * t), 5, 2), kind="candy", dens=.8)
    hd = lambda p, n: (n.x * .35, .25, -1) if p[2] < 11.8 else (n.x * .5, .9, .2)
    tuftsw(whole, (0, -1.0, 11.0), [(s * 1.0, -.45 + .4 * i, -.35 - .1 * i) for s in (-1, 1) for i in range(3)] + [(x, -.9, 1.0) for x in (-.7, -.25, .25, .7)] + [(x, -.2, 1.0) for x in (-.4, .4)], FU, fur_, 1.2, .5, hd, 3)
    dn = lambda p, n: (n.x * .2, n.y * .2, -1)
    for z, m, L, o in ((9.4, 10, 1.6, .1), (7.2, 9, 1.6, .4), (5.0, 9, 1.4, .2)): tuftsw(trunk, (0, .2, z), [d for d in [(math.sin(a), -math.cos(a), 0) for a in [2 * PI * (i + o) / m for i in range(m)]] if not (abs(d[0]) < .45 and d[1] < 0 and z > 6)], FU, fur_, L, .7, dn, int(z))
    for s in (-1, 1):
        for i, z in ((1, 3.2), (2, 1.6)): tuftsw(F["Leg" + side(s) + str(i)], (s * 1.95, 0, z), [(math.sin(a), -math.cos(a), 0) for a in [2 * PI * (i + .3 * z) / 6 for i in range(6)] if abs(math.sin(a) + s) > .55], FU, fur_, 1.2, .55, dn, int(z * 3) + s)
        arm = U(F["Arm" + side(s) + "1"], F["Arm" + side(s) + "2"], k=.4)
        for c, z in ((sh, 9.0), (el, 6.6), (wr, 4.2)): tuftsw(arm, (s * (c[0] if z != 9.0 else 3.6), c[1], z), [d for d in [(math.sin(b), -math.cos(b), 0) for b in [2 * PI * (i + .3 * z) / 6 for i in range(6)]] if not (z > 8.9 and d[0] * s < -.2)], FU, fur_, 1.4 if z > 5 else 1.1, .58, dn, int(z) + s)

# ---------------------------------------------------------------- ледяной голем: каждый камень на своей кости
def IceGolem():
    item("IceGolem", 1024, note="Ледяной голем", smooth=28); DP = C(104, 172, 232); ri = rockice; MID = C(120, 196, 250); n = "IceGolem"
    J = pair({"Root": (None, (0, .2, 3.5)), "Hips": ("Root", (0, .2, 3.6)), "Chest": ("Root", (0, .35, 4.7)), "Neck": ("Chest", (0, -.2, 9.4)), "Head": ("Neck", (0, -.6, 9.9)), "Jaw": ("Head", (0, -1.0, 9.8)), "LegL1": ("Hips", (1.55, .2, 3.3)), "LegL2": ("LegL1", (1.8, -.25, 2.1)), "LegL3": ("LegL2", (1.9, .1, 1.0)), "ArmL1": ("Chest", (3.7, .2, 8.4)), "ArmL2": ("ArmL1", (4.8, -.1, 6.1)), "ArmL3": ("ArmL2", (5.2, -.7, 3.6))}); cr.rig(n, J, {}, .3, dict(B=(1.95, -.3, 0), Root=(0, .2, 3.5)))
    for s in (-1, 1):
        L = "Leg" + side(s); B(L + "3"); ri((1.6, 1.95, .85), (s * 2.0, -.35, .62), (0, 0, s * .1), 3 + s, 14, capped=False, col=DP); B(L + "2"); ri((1.2, 1.25, .95), (s * 1.85, .0, 1.55), (0, s * .1, 1), 5 + s, 14, capped=False); B(L + "1"); ri((1.25, 1.3, .95), (s * 1.65, .1, 2.7), (.1, 0, .4), 7 + s, 13, capped=False, col=DP)
    B("Hips"); ri((2.2, 1.8, 1.25), (0, .2, 3.8), (0, 0, .3), 9, 18, capped=False, col=DP); B("Chest"); ri((3.6, 2.5, 2.7), (0, .35, 6.9), (.08, 0, .2), 11, 24, 2.2, .5); ri((1.9, 1.7, 1.5), (-3.0, .6, 9.0), (0, -.2, .5), 13, 16, h=.45); ri((1.9, 1.7, 1.5), (3.0, .6, 9.0), (0, .2, 1.5), 15, 16, h=.45); ri((1.5, 1.2, 1.1), (0, 1.6, 9.2), (0, 0, .7), 16, 14, capped=False)
    [spike((x, y, z), d, r, L, i + 20, (PALE, MID)[i % 2]) for i, (x, y, z, d, r, L) in enumerate(((-1.6, 1.8, 8.4, (-.4, .8, 1), .62, 3.4), (1.7, 1.8, 8.4, (.4, .8, 1), .66, 3.7), (0, 2.0, 7.6, (0, 1, .7), .6, 3.0), (-3.4, 1.2, 9.4, (-.6, .5, 1), .45, 2.6), (3.5, 1.2, 9.4, (.6, .5, 1), .45, 2.5), (-.5, 2.4, 5.8, (-.2, 1, .3), .42, 2.0)))]
    [spike((x, -1.7, z), (x * .5, -.8, e), .34, 1.6, 30 + i, MID) for i, (x, z, e) in enumerate(((-.9, 6.0, .6), (.95, 6.2, .8), (-.6, 7.7, 1.0), (.7, 7.8, 1.2), (.1, 5.6, -.6)))]
    B("Head"); ri((1.5, 1.4, 1.25), (0, -.9, 10.4), (.05, .05, .2), 21, 18, 1.2, .3); ri((1.35, .5, .34), (0, -2.15, 10.98), (.25, 0, 0), 25, 12, 1.0, capped=False, col=PALE); [spike((x, -.3 + abs(x) * .3, 11.1), (x * .5, .25, 1), .32, 2.0 - abs(x) * .7, 40 + i, (PALE, MID)[i % 2]) for i, x in enumerate((-1.0, -.4, .3, .95))]
    B("Jaw"); ri((1.15, .85, .55), (0, -1.75, 9.65), (.1, 0, .1), 23, 12, 1.0, capped=False, col=DP); [spike((x, -2.35, 9.35), (0, -.1, -1), .13, .6, 50 + i, PALE) for i, x in enumerate((-.5, -.15, .2, .55))]; [spike((x, -2.3, 9.9), (0, -.2, 1), .12, .45, 56 + i, PALE) for i, x in enumerate((-.6, .62))]
    for s in (-1, 1):
        A = "Arm" + side(s); B(A + "1"); ri((1.25, 1.3, 1.3), (s * 4.3, .1, 7.9), (0, s * .2, .4), 31 + s, 14, capped=False); ri((1.1, 1.15, 1.2), (s * 4.7, -.05, 6.5), (0, s * -.15, 1), 33 + s, 14, capped=False, col=DP); B(A + "2"); ri((1.45, 1.5, 1.5), (s * 5.1, -.4, 4.5), (.1, 0, .5), 35 + s, 16, h=.35); [spike((s * 6.0, -.2 + .7 * i, 5.0), (s * 1, .3 * i, .8), .34, 1.7, 60 + i + s, PALE) for i in (0, 1)]
        B(A + "3"); ri((1.6, 1.6, 1.25), (s * 5.2, -1.0, 2.4), (.1, 0, 1.5), 37 + s, 16, capped=False, col=DP); [ri((.42, .55, .6), (s * 5.2 + q * .9, -2.3, 1.6), (0, 0, q), 70 + int(q * 2) + s, 9, .8, capped=False) for q in (-1, 0, 1)]

# ---------------------------------------------------------------- ворона
def feather(bone, base, p, d, L, w, pal, n=(0, 0, 1), t=.05):
    CB, CBL, CV = base; d = V(d).normalized(); n = V(n); s = d.cross(n).normalized(); n = s.cross(d); bm = bmesh.new(); O = [(0, .35), (.25, .9), (.7, 1.0), (.92, .7), (1.0, 0)]; up = [[bm.verts.new(V(p) + d * L * a + s * w * b * e + n * (t * z - .10 * L * a * a)) for a, b in O[:-1]] for e, z in ((-1, 0), (0, 1), (1, 0), (0, -1))]; tip = bm.verts.new(V(p) + d * L - n * .10 * L)
    for i in range(4): a, b = up[i], up[(i + 1) % 4]; [bm.faces.new((a[j], b[j], b[j + 1], a[j + 1])) for j in range(3)]; bm.faces.new((a[3], b[3], tip))
    bm.faces.new([u[0] for u in up]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); P0, dd, ss = np.array(p), np.array(d), np.array(s)
    def ff(k): u = (k.P - P0) @ dd / L; v = (k.P - P0) @ ss / w; k.over(CBL, sm(.3, .9, k.N[:, 2]) * .35); k.over(CV, sm(.5, 1, u) * .3); k.over(cool(CB) * .7, sm(.35, .0, u) * .5); k.over(CBL, line(v, .10) * .7); k.over(cool(CB) * .7, line((u * 7 + np.abs(v) * 1.2) % 1 - .5, .14) * .3); k.over(CBL, sm(.72, .95, np.abs(v)) * .3)
    on(bone, CB, bm, kind="matte", fn=ff, dens=.9)
def Crow():
    item("Crow", 512, note="Ворона", smooth=55, fit=.5); K_ = 2.0; q3 = lambda *p: tuple(v * K_ for v in p); CB, CBL, CV = C(66, 66, 104), C(98, 112, 178), C(108, 78, 158); E = {}; n = "Crow"; Q = lambda d: {k: (a, q3(*b)) for k, (a, b) in d.items()}
    J = pair(Q({"Root": (None, (0, .1, 0)), "Hips": ("Root", (0, .15, 0)), "Chest": ("Root", (0, 0, .02)), "Neck": ("Chest", (0, -.7, .2)), "Head": ("Neck", (0, -.98, .3)), "Jaw": ("Head", (0, -1.3, .16)), "Tail1": ("Hips", (0, .95, .02)), "WingL1": ("Chest", (.45, -.08, .18)), "WingL2": ("WingL1", (1.05, -.14, .16)), "WingL3": ("WingL2", (1.6, -.2, .15)), "LegL1": ("Hips", (.24, .1, -.35)), "LegL2": ("LegL1", (.25, -.02, -.56)), "LegL3": ("LegL2", (.25, .12, -.76))}))
    F = {"Chest": ell(q3(0, -.15, .02), q3(.66, .85, .62)), "Hips": ell(q3(0, .45, -.02), q3(.62, .85, .56)), "Neck": ell(q3(0, -.75, .15), q3(.55, .5, .52)), "Head": ell(q3(0, -1.05, .32), q3(.55, .56, .52))}; F.update(pair({"WingL1": cone(q3(.5, -.05, .17), q3(1.05, -.12, .16), .36 * K_, .24 * K_), "WingL2": cone(q3(1.05, -.12, .16), q3(1.6, -.2, .15), .24 * K_, .17 * K_), "WingL3": cone(q3(1.6, -.2, .15), q3(2.0, -.22, .15), .17 * K_, .12 * K_)}))
    fl = lambda g: lambda P: g(P * np.array([1, 1, 2.0]) - np.array([0, 0, .16 * K_])); W_ = U(*[fl(F["Wing" + s + i]) for s in "LR" for i in "123"], k=.3); f = U(U(F["Chest"], F["Hips"], F["Neck"], k=.5), F["Head"], k=.35); F["Tail1"] = ell(q3(0, 1.4, 0), q3(.4, .5, .1)); cr.rig(n, J, F, .22, dict(B=q3(.25, 0, -.88), Root=q3(0, .1, 0))); E.update({s: surf(f, q3(s * .22, -1.05, .42), (s * .75, -1, .1)) for s in (-1, 1)}); base = (CB, CBL, CV); BK = C(250, 176, 66)
    def pal(k):
        y, z = k.P[:, 1], k.P[:, 2]; k.over(CBL, sm(.2, .9, k.N[:, 2]) * .5); k.over(CV, sm(.1, .7, noise(k.P, .8, 4)) * .35); coat(k, (.45, 1, .45), .5, .4, .5)
        if (y < -2.2).any(): [eye(k, E[s], .26, C(255, 214, 70), (s * .9, -1, .1), .45, 1, rim=C(34, 30, 56), lid=.55) for s in (-1, 1)]
    soft(f, q3(-1, -1.9, -.9), q3(1, 1.5, 1.05), 620, CB, pal, voxel=.07, dens=1.3); soft(W_, q3(-2.3, -.8, -.2), q3(2.3, .6, .5), 330, CB, pal, voxel=.06)
    on("Head", BK, loft([[(x * K_, y * K_, z * K_) for x, z in ((-w, zc), (0, zc + u), (w, zc), (0, zc - d))] for y, w, zc, u, d in ((-1.42, .22, .28, .20, .02), (-1.72, .17, .26, .16, .02), (-2.05, .05, .13, .09, .03))], .04), kind="candy", fn=lambda k: k.over(C(196, 104, 60), sm(-1.8 * K_, -2.05 * K_, k.P[:, 1]) * .6)); on("Jaw", BK, loft([[(x * K_, y * K_, z * K_) for x, z in ((-w, zc), (0, zc + .03), (w, zc), (0, zc - d))] for y, w, zc, d in ((-1.3, .18, .2, .16), (-1.55, .15, .2, .13), (-1.88, .05, .11, .05))], .03), kind="candy")
    for i in range(3): tuftw(q3((i - 1) * .16, -1.0, .8), (0, 0, 1), (0, .8, .7), .62, .2, CB, pal)
    [feather("Tail1", base, q3(i * .10, 1.0, .02 + .01 * abs(i)), (i * .22, 1, -.02), 2.9 - .12 * abs(i), .42, pal) for i in (-2, -1, 1, 2, 0)]
    for s in (-1, 1):
        L = "Leg" + side(s); BL = BK * .8; B(L + "1"); soft(cone(q3(s * .24, .1, -.38), q3(s * .25, -.02, -.56), .22, .13), q3(s * .25 - .3, -.3, -.75), q3(s * .25 + .3, .4, -.2), 50, CB, pal, voxel=.05); last(bone=L + "1"); B(L + "2"); lath(BL, [q3(s * .25, -.02, -.54), q3(s * .25, .12, -.76)], .09, 5, 1, None, "candy"); last(bone=L + "2"); [(lath(BL, [q3(s * .25, .12, -.76), q3(s * .25 + i * .12, (-.2 if i != 9 else .3), -.86)], .06, 4, 1, None, "candy"), last(bone=L + "3")) for i in (-1, 0, 1)]
        for i in range(9): t = i / 8; a = 1.45 - 1.25 * t ** 1.5; feather("Wing" + side(s) + ("1" if t < .34 else "2" if t < .7 else "3"), base, q3(s * (.55 + 1.45 * t), .05 - .15 * t, .12), (s * math.cos(a), math.sin(a), 0), (1.0 + .55 * math.sin(t * PI * .7)) * K_, .36, pal)
        for i in range(5): t = i / 4; feather("Wing" + side(s) + ("1" if t < .4 else "2" if t < .8 else "3"), base, q3(s * (.55 + 1.2 * t), -.08 - .08 * t, .24), (s * (.25 + .35 * t), 1, .02), .62 * K_, .32, pal)
    cr.SK[n]["fit"] = .5

# ---------------------------------------------------------------- снегирь
def Bird():
    item("Bird", 512, note="Снегирь", smooth=55, fit=.25); RB, GREY, BK_ = C(226, 84, 70), C(140, 152, 184), C(46, 48, 72); FW = C(236, 236, 246); n = "Bird"; base = (BK_, C(104, 112, 158), C(70, 66, 110)); E = {}
    J = pair({"Root": (None, (0, .2, 1.7)), "Hips": ("Root", (0, .3, 1.7)), "Chest": ("Root", (0, 0, 1.8)), "Neck": ("Chest", (0, -.6, 2.5)), "Head": ("Neck", (0, -.75, 2.8)), "Jaw": ("Head", (0, -1.5, 2.92)), "Tail1": ("Hips", (0, 1.7, 1.9)), "WingL1": ("Chest", (.95, -.3, 2.2)), "WingL2": ("WingL1", (1.9, -.2, 2.2)), "WingL3": ("WingL2", (2.7, -.1, 2.2)), "LegL1": ("Hips", (.42, .2, .95)), "LegL2": ("LegL1", (.42, -.05, .6)), "LegL3": ("LegL2", (.42, .15, .25))})
    F = {"Chest": ell((0, -.2, 1.85), (1.18, 1.2, 1.2)), "Hips": U(ell((0, .6, 1.75), (1.05, 1.1, 1.05)), ell((0, 1.3, 1.9), (.6, .8, .55)), k=.4), "Neck": ell((0, -.6, 2.45), (.88, .8, .8)), "Head": ell((0, -.8, 3.05), (.9, .9, .87)), "Tail1": ell((0, 2.4, 1.9), (.5, .8, .15))}; F.update(pair({"WingL1": cone((1.0, -.25, 2.2), (1.9, -.2, 2.2), .34, .26), "WingL2": cone((1.9, -.2, 2.2), (2.7, -.1, 2.2), .26, .2), "WingL3": cone((2.7, -.1, 2.2), (3.3, 0, 2.2), .2, .12)}))
    f = U(F["Chest"], F["Hips"], F["Neck"], F["Head"], k=.35); cr.rig(n, J, F, .22, dict(B=(.42, -.1, 0), Root=(0, .2, 1.7))); E.update({s: surf(f, (s * .4, -.9, 3.2), (s * .75, -1, .1)) for s in (-1, 1)})
    def pal(k):
        x, y, z = k.P.T; m = .1 * noise(k.P, 2.2, 4); k.over(GREY, sm(-.1, .35, k.N[:, 2] + .5 * k.N[:, 1])); k.over(lite(RB), sm(.3, .8, -k.N[:, 1]) * .35); k.over(FW, sm(1.2, 1.7, y) * sm(.2, -.2, k.N[:, 2])); k.over(BK_, np.maximum(sm(3.3, 3.45, z - .28 * y - .22 + m), sm(-1.42, -1.55, y))); coat(k, (.5, 1, .5), .4, .24, .24); [eye(k, E[s], .17, C(90, 52, 44), (s * .9, -1, .1), .7, 1, rim=C(24, 22, 40), lid=.8) for s in (-1, 1)]
    soft(f, (-1.5, -2, .5), (1.5, 2.4, 4.1), 620, RB, pal, voxel=.07, dens=1.3); W_ = U(*[(lambda g: lambda P: g(P * np.array([1, 1, 2.2]) - np.array([0, 0, 2.64])))(F["Wing" + s + i]) for s in "LR" for i in "123"], k=.15); soft(W_, (-3.7, -.9, 1.8), (3.7, .6, 2.6), 200, BK_, lambda k: k.over(GREY, sm(.1, .7, k.N[:, 2]) * .4), voxel=.06)
    NK = C(74, 70, 92); on("Head", NK, lathe([(0, -.1), (.3, 0), (.2, .3), (0, .62)], 8), (0, -1.55, 3.08), (PI2, 0, 0), (1, .62, 1), kind="candy"); on("Jaw", NK, lathe([(0, -.1), (.24, 0), (.16, .25), (0, .48)], 8), (0, -1.55, 2.92), (PI2, 0, 0), (1, .45, 1), kind="candy")
    [feather("Tail1", base, (i * .14, 1.7, 1.95), (i * .16, 1, -.04), 1.9 - .1 * abs(i), .26, pal) for i in (-1.5, -.5, .5, 1.5)]
    for s in (-1, 1):
        L = "Leg" + side(s); LG = C(110, 84, 84); lath(LG, [(s * .42, .2, .95), (s * .42, -.05, .6)], .12, 5, 1, None, "matte"); last(bone=L + "1"); lath(LG, [(s * .42, -.05, .6), (s * .42, .15, .25)], .08, 5, 1, None, "matte"); last(bone=L + "2"); [(lath(LG, [(s * .42, .15, .25), (s * .42 + i * .2, -.4, .05)], .06, 4, 1, None, "matte"), last(bone=L + "3")) for i in (-1, 0, 1)]
        for i in range(8): t = i / 7; a = 1.4 - 1.15 * t ** 1.4; feather("Wing" + side(s) + ("1" if t < .34 else "2" if t < .7 else "3"), base, (s * (1.1 + 2.1 * t), .1 - .1 * t, 2.16), (s * math.cos(a), math.sin(a), 0), 1.5 + .7 * math.sin(t * PI * .7), .3, pal)
        for i in range(4): t = i / 3; feather("Wing" + side(s) + ("1" if t < .5 else "2"), (GREY, FW, GREY), (s * (1.05 + 1.5 * t), -.1, 2.32), (s * .3, 1, .02), .85, .3, pal)
    cr.SK[n]["fit"] = .25

# ---------------------------------------------------------------- заяц
def Hare():
    item("Hare", 512, note="Заяц", smooth=60); FUR, FURB, PINK, DARK = C(240, 240, 248), C(190, 204, 232), C(240, 160, 164), C(44, 40, 62); n = "Hare"; E = {}
    J = pair({"Root": (None, (0, .35, .95)), "Hips": ("Root", (0, .4, .95)), "Chest": ("Root", (0, .15, 1.0)), "Neck": ("Chest", (0, -.35, 1.25)), "Head": ("Neck", (0, -.4, 1.6)), "Jaw": ("Head", (0, -.8, 1.55)), "EarL": ("Head", (.17, -.28, 2.02)), "Tail1": ("Hips", (0, 1.25, .8)), "Tail2": ("Tail1", (0, 1.4, .82)), "FrontL1": ("Chest", (.24, -.3, .85)), "FrontL2": ("FrontL1", (.26, -.12, .58)), "FrontL3": ("FrontL2", (.25, -.5, .28)), "BackL1": ("Hips", (.42, .7, .85)), "BackL2": ("BackL1", (.5, .1, .62)), "BackL3": ("BackL2", (.5, .92, .24))})
    F = {"Chest": U(ell((0, -.1, 1.0), (.48, .6, .62)), ell((0, -.3, 1.2), (.36, .36, .38)), k=.2), "Hips": U(ell((0, .5, .88), (.6, .78, .7)), ell((0, .9, .68), (.52, .5, .5)), k=.3), "Neck": ell((0, -.32, 1.42), (.32, .32, .34)), "Tail1": ell((0, 1.36, .82), (.22, .22, .22)), "Tail2": ell((0, 1.5, .86), (.14, .14, .14))}
    F.update(pair({"FrontL1": cone((.24, -.3, .85), (.26, -.12, .58), .21, .15), "FrontL2": cone((.26, -.12, .58), (.25, -.5, .28), .145, .12), "FrontL3": U(cone((.25, -.5, .28), (.25, -.6, .12), .12, .11), ell((.25, -.68, .1), (.14, .22, .1)), k=.08), "BackL1": U(ell((.44, .55, .7), (.26, .58, .46)), cone((.42, .7, .8), (.5, .12, .6), .3, .2), k=.2), "BackL2": cone((.5, .12, .6), (.5, .9, .26), .2, .13), "BackL3": U(cone((.5, .9, .24), (.5, .5, .13), .13, .12), ell((.5, .25, .12), (.17, .5, .12)), k=.1), "EarL": lambda P: cone((.19, -.26, 2.1), (.36, -.02, 3.2), .17, .11)((P - np.array([.27, -.14, 2.6])) * np.array([1, 1.0, 1]) + np.array([.27, -.14, 2.6]))}))
    H = U(ell((0, -.42, 1.75), (.42, .46, .42)), ell((0, -.76, 1.68), (.27, .28, .24)), mirror_x(ell((.12, -.88, 1.64), (.15, .15, .12))), ell((0, -.78, 1.5), (.2, .22, .1)), k=.12); F["Head"] = H; z0, kk, yc = 1.555, .0, -.78; up, jw = jaws(H, z0, kk, yc, .12, .008); F["Jaw"] = jw
    cr.rig(n, J, F, .09, dict(F=(.25, -.62, 0), B=(.5, -.15, 0), Root=(0, .35, .95))); body = U(U(F["Chest"], F["Hips"], k=.35), F["Neck"], k=.25); body = U(body, U(*[F[k + s + i] for k in ("Front", "Back") for s in "LR" for i in "123"], k=.1), k=.12); body = U(body, F["Tail1"], F["Tail2"], k=.08); full = U(body, up, k=.15); whole = U(body, H, k=.15); E.update({s: surf(whole, (s * .2, -.55, 1.84), (s, -.75, .05)) for s in (-1, 1)})
    def fur_(k): m = noise(k.P, (5, 5, 1.6), 3); k.over(FURB, sm(.1, .7, m) * .5); k.over(WHITE, sm(-.1, -.7, m) * .6); k.over(FURB, sm(.2, -.5, k.N[:, 2]) * .6); k.over(C(214, 196, 190), sm(.1, .6, fbm(k.P, 1.3, 7)) * .3); coat(k, (.5, 1, .6), .2, .2, .2)
    def pal(k):
        fur_(k); x, y, z = k.P.T; [eye(k, E[s], .115, C(120, 66, 52), (s * 1.0, -.7, .08), .72, 1, rim=C(48, 32, 46), lid=.8) for s in (-1, 1)]; d = np.linalg.norm((k.P - np.array([0, -1.03, 1.72], np.float32)) * [1, .7, 1.3], axis=1); k.over(PINK, sm(.10, .075, d)); k.over(DARK, line(x, .018) * (y < -.85) * (z < 1.68) * (z > z0) * .8); k.over(PINK, sm(.17, .05, np.linalg.norm(np.stack([np.abs(x) - .36, y + .74, z - 1.62], 1), axis=1)) * .5)
    h = half((0, -.3, 1.45), (0, -.45, 1)); cr.hide(full, h, np.minimum((-.9, -1.1, -.03), (-.6, -1.2, 1.1)), np.maximum((.9, 1.75, 2.0), (.6, .2, 2.3)), 1100, 560, FUR, pal, lambda k: (pal(k), inmouth(k, z0, kk, yc, True, H)), .026, 1.6); skin(jw, (-.4, -1.1, 1.3), (.4, yc + .2, 1.65), 90, FUR, lambda k: (pal(k), inmouth(k, z0, kk, yc, False, H)), voxel=.02, dens=1.4); last(bone="Jaw")
    for s in (-1, 1):
        def ear(k): fur_(k); k.over(PINK, (k.NL[:, 1] < -.35) * sm(.13, .07, np.abs(k.L[:, 0])) * sm(.05, .2, k.L[:, 2]) * sm(1.2, 1.0, k.L[:, 2]) * .85); k.over(DARK, sm(1.12, 1.2, k.L[:, 2]))
        on("Ear" + side(s), FUR, warp(lathe([(0, -.1), (.12, 0), (.2, .35), (.21, .75), (.14, 1.15), (0, 1.38)], 10), lambda x, y, z: (x, y * .42 + .10 * z * z * .5, z)), (s * .17, -.3, 2.02), (-.14, s * .16, 0), kind="fluff", fn=ear); on("Head", C(250, 250, 255), tube([(s * .16, -1.0, 1.66), (s * .4, -1.02, 1.68), (s * .6, -.9, 1.62)], lambda t: .008 * (1.2 - t), 3, 2), kind="matte", dens=.5)
        fang("Head", (s * .035, -.98, 1.58), (0, 0, -1), .09, .04)
ALL = {f.__name__: f for f in (Fox, Husky, PolarBear, Seal, Yeti, IceGolem, Crow, Bird, Hare)}
if __name__ == "__main__": start(ALL)
