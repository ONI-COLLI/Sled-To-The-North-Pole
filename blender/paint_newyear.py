"""Новогодний набор: шапка и ракета роли «Пиротехник», накладка саней «Midnight Sled» (часы, гирлянда, колокольчики), стрелка часов, придорожный колокол.
blender --background --factory-startup --python blender/paint_newyear.py -- Models/NewYearPainted [Модель,Модель]
Точки опоры:
  GearPyro      — макушка лысой головы (HatAttachment), как у шапок paint_rolegear.py
  GearRocket    — середина хвата на палочке; длинная ось Z, головка ракеты вверх
  RoleChime     — сани: центр Base = (0, 0, 1.6), перёд -Y, земля z 0 (как RoleWarm и другие накладки paint_sledkit.py)
  RoleChimeHand — та же система координат, показывает 12; ось вращения проходит через AXLE вдоль Y (в Studio — вдоль Z)
  NewYearBell   — верх верёвочной петли, колокол висит вниз и качается вокруг неё
Часы стоят на правом переднем углу капота (для водителя справа): в первом лице они видны целиком, а дорога по центру свободна."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_rolegear as RG, paint_sledkit as SK
from paint_rolegear import *
A = RG.A; NAVY, NAVYL, RIB = C(40, 54, 128), C(52, 80, 172), C(34, 48, 124); BRASS, BRZ = C(246, 176, 60), C(176, 104, 48); DIAL = C(255, 243, 214); REDB, TEAL = C(214, 48, 54), C(44, 176, 170); CHAR = C(50, 40, 50); PINE = C(46, 124, 84)
AXLE = (-1.95, -9.5, 5.66)                                                       # центр часов на санях, оси Blender

def B(col, bm, loc=(0, 0, 0), rot=(0, 0, 0), kind="candy", fn=None, dens=1.0, scale=1):
    """add в stud для моделей без подъёма над полом: k.p — точка в модели, k.L — в куске, всё в stud"""
    def g(k): k.p = k.P / SK.S; fn(k)
    s = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    add(col, bm, V(loc) * SK.S, rot, tuple(q * SK.S for q in s), kind=kind, fn=g if fn else None, dens=dens)

# ---------------------------------------------------------------- формы и рисунок
def strip(P, H, t):
    """лента вдоль точек P: H(доля) — вектор полуширины, t — толщина. W = (длина, доля поперёк)"""
    P = [V(p) for p in P]; n = len(P); bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []; d = 0
    for i, p in enumerate(P):
        T_ = (P[min(i + 1, n - 1)] - P[max(i - 1, 0)]).normalized(); h = V(H(i / (n - 1))); N = T_.cross(h).normalized() * t / 2; d += (p - P[i - 1]).length if i else 0
        g.append([(bm.verts.new(q), d, w) for q, w in ((p + h + N, 0), (p - h + N, 1), (p - h - N, 1), (p + h - N, 0))])
    for a, b in zip(g, g[1:]):
        for j in range(4):
            q = (a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]); f = bm.faces.new([x[0] for x in q])
            for l, x in zip(f.loops, q): l[W] = (x[1], x[2], 0)
    for r in (g[0], g[-1]):
        f = bm.faces.new([x[0] for x in r])
        for l, x in zip(f.loops, r): l[W] = (x[1], x[2], 0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def hem(c, w=.1, at=.13): return lambda k: (k.shadow(sm(.1, .7, noise(k.P, .8, 3)) * .3), k.over(c, line(np.minimum(k.W[:, 1], 1 - k.W[:, 1]) - at, w)))
def bowparts(s, tails=True, sub=2, ts=2):
    """бант лицом в -Y: петли, хвосты, узел — список форм"""
    O = []
    for e in (-1, 1):
        P = smooth_path([(0, -.05 * s, 0), (e * .42 * s, -.24 * s, .1 * s), (e * .86 * s, -.16 * s, .2 * s), (e * .9 * s, .1 * s, .2 * s), (e * .45 * s, .2 * s, .08 * s), (0, .05 * s, 0)], sub)
        O.append(strip(P, lambda t, e=e: V((-e * .05, 0, 1)) * s * (.11 + .21 * math.sin(PI * t) ** .8), .06 * s))
        if tails: O.append(strip(smooth_path([(e * .05 * s, -.08 * s, -.02 * s), (e * .3 * s, -.2 * s, -.35 * s), (e * .42 * s, -.2 * s, -.72 * s), (e * .62 * s, -.27 * s, -1.05 * s)], ts), lambda t, e=e: V((1, 0, e * .35 + t * e * .25)) * s * (.09 + .09 * t), .05 * s))
    return O, rbox(.3 * s, .34 * s, .3 * s, .09 * s)
def bellbm(R_, n):
    """колокольчик: верх в 0, раструб радиусом R_, высота 1.6 R_"""
    return lathe([(q * R_, z * R_) for q, z in (((0, 0), (.36, -.03), (.56, -.26), (.64, -.8), (.8, -1.25), (1.03, -1.5), (1.03, -1.62), (.9, -1.62), (0, -1.1)) if n > 9 else ((0, 0), (.5, -.08), (.64, -.75), (1.03, -1.5), (.95, -1.62), (0, -1.1)))], n)
def brass(R_):
    def g(k): z = k.L[:, 2] / R_; r = np.hypot(k.L[:, 0], k.L[:, 1]) / R_; gild(k); k.over(BRZ, line(z + .42, .05) * .75); k.over(BRZ, line(z + 1.32, .05) * .75); k.over(C(120, 62, 44), (k.N[:, 2] < -.3) * sm(1.0, .85, r) * .8)
    return g
def needles(L_, w, droop, n=6):
    """еловая веточка: зубчатая пластина вдоль +X, конец опущен"""
    P = [(0, .05 * w)]
    for i in range(n): u = (i + .5) / n; f = (1 - .75 * ((i + .3) / n) ** 1.6) * (.62 if i == 0 else 1); P += [(L_ * (u + .5 / n + .05), w * f), (L_ * (i + 1) / n * .98, w * f * .48)]
    P[-1] = (L_ * 1.06, 0); Q = P + [(x, -y) for x, y in P[-2:0:-1]]; Q.append((0, -.05 * w)); bm = bmesh.new(); T_, B_ = ([bm.verts.new((x, y, z)) for x, y in Q] for z in (.045, -.045)); m = len(Q); [bm.faces.new((T_[i], T_[(i + 1) % m], B_[(i + 1) % m], B_[i])) for i in range(m)]
    c = [bm.faces.new(T_), bm.faces.new(B_[::-1])]; bm.normal_update(); bmesh.ops.triangulate(bm, faces=c)
    for v in bm.verts: t = v.co.x / L_; v.co.z += -droop * t * t - .25 * abs(v.co.y)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def pine_fn(L_, w):
    def g(k): x, y = k.L[:, 0] / L_, np.abs(k.L[:, 1]) / w; t = ((x - y * .32) * 13) % 1; k.shadow(line(t - .5, .3) * .6); k.over(C(126, 190, 112), sm(.45, .95, y + .25 * x) * .75); k.over(C(28, 78, 66), sm(.12, .04, y) * .7); k.over(C(236, 246, 255), sm(.55, .8, fbm(k.P, .9, 5) + .35 * k.N[:, 2]) * .9)
    return g
def cut(bm, a=25):
    """разрезать рёбра круче a градусов: у тонких пластин сглаживание через фаску даёт чёрные пятна"""
    bm.normal_update(); bmesh.ops.split_edges(bm, edges=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(a)]); return bm
def platec(P, t, b=.02):
    """RG.plate для вогнутого контура: крышки делятся на треугольники уже с нормалью, иначе заполняются и вырезы"""
    ar = sum(P[i - 1][0] * P[i][1] - P[i][0] * P[i - 1][1] for i in range(len(P))); P = P if ar > 0 else P[::-1]; n = len(P); I = []
    for i in range(n): a, o, c = V(P[i - 1]), V(P[i]), V(P[(i + 1) % n]); d, e = (o - a).normalized(), (c - o).normalized(); m = V((-d.y - e.y, d.x + e.x)).normalized(); I.append(o + m * b / max(.5, m.dot(V((-d.y, d.x)))))
    bm = bmesh.new(); R_ = [[bm.verts.new((x, q[0], q[1])) for q in L] for x, L in ((-t / 2, I), (-t / 2 + b, P), (t / 2 - b, P), (t / 2, I))]
    for p, q in zip(R_, R_[1:]): [bm.faces.new((p[i], p[(i + 1) % n], q[(i + 1) % n], q[i])) for i in range(n)]
    c = [bm.faces.new(R_[0][::-1]), bm.faces.new(R_[3])]; bm.normal_update(); bmesh.ops.triangulate(bm, faces=c); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return cut(bm)
def starplate(r, t, k=.48, b=.02): return platec([(math.sin(i * PI / 5) * r * (1 if i % 2 == 0 else k), math.cos(i * PI / 5) * r * (1 if i % 2 == 0 else k)) for i in range(10)], t, b)
def gild(k):
    """золото без пластикового блика: мягкая полоса света слева и отсвет справа"""
    k.shadow(sm(.1, .7, fbm(k.P, .35, 3)) * .22); n = k.N; k.over(C(255, 232, 150), sm(.45, .95, n @ np.array([-.6, -.5, .62])) * .5); k.over(C(255, 232, 150), sm(.6, .98, n @ np.array([.62, .5, .6])) * .35); k.over(C(236, 140, 70), sm(.5, 1, n @ np.array([.5, -.6, -.6])) * .35); k.over(BRZ, sm(.0, -.75, n[:, 2]) * .35)
def burst(k, u, v, r, cols, n=12, c0=WHITE):
    """нарисованный залп: лучи с огоньками на концах; u, v — от середины"""
    q = np.hypot(u, v) / r; a = np.arctan2(v, u) / (2 * PI) * n; i = np.round(a); d = (a - i) * 2 * PI / n * q; i = i % n; L_ = np.where(i % 2 == 0, 1.0, .68); col = pick(cols, ((i // 1) % len(cols) + .5) / len(cols))
    k.over(mix(k.col, lite(cols[0])[None], np.full(len(q), .5)), sm(1.1, .1, q) * .35); k.over(col, line(d, .055 + .05 * q) * sm(.16, .24, q) * sm(L_ - .06, L_ - .14, q)); k.over(col, sm(.085, .055, np.hypot(q - L_ + .03, d))); k.over(WHITE, sm(.045, .02, np.hypot(q - L_ + .03, d)) * .8); k.over(c0, sm(.13, .08, q))

# ---------------------------------------------------------------- шапка пиротехника
def GearPyro():
    gear("GearPyro", "Пиротехник: ночной цилиндр с ракетами и часиками", smooth=50)
    def bend(p): t = max(0, p[2]) / 1.05; return V((p[0] + .17 * t * t, p[1] + .05 * t * t, p[2] - .16 * t * t * p[0]))
    wob = lambda u, i: 1 + (0 if i < 5 else .012 * math.sin(u * 2 * PI * 3 + i) + .012 * math.cos(u * 4 * PI + 1 + i * .7))
    bm = lathe([(.72, -.24), (.73, -.36), (.79, -.36), (.785, -.1), (.775, .12), (.785, .38), (.82, .66), (.865, .84), (.875, .93), (.82, 1.0), (.62, 1.0), (.42, .97), (0, .96)], 28, wob)
    for v in bm.verts: v.co = bend(v.co)
    ad = lambda a, c: (a - c + PI) % (2 * PI) - PI
    def crown(k):
        scuffs(k); a = k.W[:, 1] * 2 * PI; z = k.p[:, 2]; k.shadow(line(z - .02, .1) * .35)
        for a0, z0, r, cs, n in ((FRONT + .52, .5, .33, [BRASS, C(255, 226, 140)], 12), (FRONT - .42, .62, .22, [C(255, 104, 96), C(255, 176, 150)], 10), (PI2 - .5, .48, .33, [C(86, 214, 206), C(190, 246, 236)], 12), (PI2 + .75, .55, .24, [BRASS, C(255, 226, 140)], 10), (.1, .38, .2, [C(255, 104, 96), C(255, 176, 150)], 10)): burst(k, ad(a, a0) * .82, z - z0, r, cs, n)
        d, h = dots(k, .3, .055, 5, 0, .55, surf=k.p); k.over(C(255, 224, 150), sm(.006, -.006, d) * (z < .92) * (z > .06) * .9); r = np.hypot(k.p[:, 0] - .17, k.p[:, 1]); k.over(NAVYL, (z > .8) * sm(.8, .7, r) * .5); k.over(BRASS, (k.NL[:, 2] > .5) * line(r - .7, .035) * (z > .8))
        q = ad(a, FRONT + 1.15); e = z - .72 - 1.0 * np.abs(q) ** 1.6 + .06 * noise(k.p, 9, 4) - 3 * sm(.8, .5, r) * (z > .85); k.over(C(150, 84, 60), sm(-.1, -.02, e) * .7); k.over(C(255, 140, 50), line(e + .005, .05) * .95); k.over(CHAR, sm(.0, .03, e))
    A(NAVY, bm, fn=crown, dens=1.15)
    a0 = FRONT + .72; near = lambda a: abs((a - a0 + PI) % (2 * PI) - PI)
    r1 = lambda a: 1.17 + .03 * math.cos(2 * a) - .11 * math.exp(-(near(a) / .13) ** 2) - .05 * math.exp(-((near(a) - .3) / .1) ** 2); zz = lambda a, t: -.37 + (.17 * math.cos(a) ** 2 - .05 * max(0, -math.sin(a))) * t * t + .03 * math.sin(a * 3 + 1) * t * t
    def br(k):
        scuffs(k); t = k.W[:, 0]; a = np.arctan2(k.p[:, 1], k.p[:, 0]); q = np.abs(ad(a, a0)); k.over(BRASS, line(t - .93, .09)); n = .05 * noise(k.p, 9, 4)
        e = np.hypot(q * 1.0, (t - 1.02) * .5) + n; k.over(C(150, 84, 60), sm(.5, .36, e) * .75); k.over(C(255, 140, 50), line(e - .33, .05)); k.over(C(255, 214, 120), line(e - .33, .02)); k.over(CHAR, sm(.32, .29, e))
    A(NAVY, RG.brim(.74, r1, zz, .08, 40), fn=br)
    def band(k): v = k.p[:, 2]; k.over(BRZ, line(v + .30, .03) * .8); k.over(BRZ, line(v + .055, .03) * .8); t = (k.W[:, 1] * 22) % 1; k.over(REDB, sm(.075, .06, np.abs(t - .5) * .25 + np.abs(v + .178)))
    A(BRASS, lathe([(.77, -.345), (.83, -.335), (.835, -.02), (.775, -.0)], 28), kind="candy", fn=band)
    def face(k):
        x, y = k.l[:, 0], k.l[:, 1]; r = np.hypot(x, y); f = k.l[:, 2] > .055; d = f * sm(.205, .195, r); k.over(DIAL, d); a = (np.arctan2(x, y) / (2 * PI) * 12 + .5) % 1 - .5; k.over(NAVY, d * line(a * .52 * r / .2, .035) * sm(.135, .145, r) * sm(.19, .185, r))
        for an, L_, w in ((-.5, .095, .034), (.0, .145, .026)): s, c = math.sin(an), math.cos(an); u, v = x * s + y * c, x * c - y * s; k.over(CHAR, d * sm(w * .5 + .004, w * .5 - .004, np.maximum(np.abs(v), np.abs(u - L_ / 2) - L_ / 2 + w * .5)))
        k.over(REDB, d * sm(.03, .022, r))
    A(BRASS, lathe([(.19, -.06), (.255, -.05), (.275, .02), (.26, .085), (.22, .1), (.2, .065), (0, .065)], 18), (0, -.84, -.16), (PI2 - .02, 0, 0), kind="candy", fn=face, dens=1.6)
    for a, z, tilt, ln, cb, cc in ((PI + .52, .04, .27, .95, REDB, BRASS), (PI + .17, .13, .22, 1.04, BRASS, REDB), (PI - .18, .02, .27, .92, TEAL, BRASS)):
        M = Euler((0, 0, a)).to_matrix() @ Euler((0, tilt, 0)).to_matrix() @ Euler(((a - PI - .17) * -.75, 0, 0)).to_matrix(); e = M.to_euler(); p = V((.905 * math.cos(a), .905 * math.sin(a), z))
        def tint(k, cb=cb, cc=cc): z_ = k.l[:, 2]; w = ((z_ / .17 + k.W[:, 1]) % 1); k.over(DIAL, line(w - .5, .3) * (z_ < .455)); k.over(cc, line(z_ - .42, .07)); k.over(cc, (z_ > .462) * 1.0); k.over(lite(cc), (z_ > .62) * sm(.62, .75, z_) * .6)
        A(cb, lathe([(0, 0), (.085, 0), (.105, .025), (.105, .455), (.15, .465), (.085, .62), (0, .76)], 9), p, e, ln, kind="candy", fn=tint, dens=1.1)
        A(WOODL, cube(.044, .044, .5), p - M @ V((0, 0, .2)), e, kind="wood", dens=.7)

# ---------------------------------------------------------------- ракета в руку
def GearRocket():
    gear("GearRocket", "Пиротехник: ракета на палочке, хват в (0, 0, 0)", 512, smooth=46)
    A(WOODL, RG.rbox(.11, .11, 1.34, .022), (0, 0, -.02), kind="wood", fn=lambda k: (k.shadow(sm(.1, .7, noise(k.p, (9, 9, 1.6), 5)) * .5), k.glow(sm(-.1, -.7, noise(k.p, (9, 9, 1.6), 5)) * .5), k.over(CHAR, sm(.36, .52, k.p[:, 2]) * .55)), dens=1.0)
    A(C(230, 196, 140), lathe([(.05, -.17), (.082, -.15), (.082, .15), (.05, .17)], 8), (0, 0, 0), kind="matte", fn=lambda k: (k.shadow(line((k.l[:, 2] / .06 + k.W[:, 1]) % 1 - .5, .25) * .6)), dens=.9)
    def body(k):
        z = k.l[:, 2]; s = ((z / .36 + k.W[:, 1] * 1) % 1); k.over(DIAL, sm(.03, -.0, np.abs(s - .5) - .24)); [k.over(BRASS, line(z - q, .1)) for q in (.055, .925)]; [k.over(BRZ, line(z - q, .018) * .7) for q in (.11, .87)]; k.over(CHAR, (k.NL[:, 2] < -.6) * sm(.2, .12, np.hypot(k.l[:, 0], k.l[:, 1])))
    A(REDB, lathe([(0, .04), (.13, .04), (.15, 0), (.215, 0), (.23, .03), (.215, .1), (.215, .88), (.23, .94), (.19, .98)], 16), (0, 0, .54), kind="candy", fn=body, dens=1.2)
    def cone(k): z = k.l[:, 2]; a = k.W[:, 1] * 5; k.over(BRASS, line(z - .025, .05)); u = ((a % 1) - .5) * .9 * (.44 - z); k.over(C(255, 226, 140), sm(.006, -.004, star_d(u, z - .15, .052)))
    A(C(40, 92, 206), lathe([(.18, .0), (.285, -.015), (.295, .02), (.17, .22), (.06, .41), (0, .44)], 16), (0, 0, 1.49), kind="candy", fn=cone, dens=1.2)
    for s in (-1, 1): A(BRASS, starplate(.17, .07), (0, s * .225, 1.02), (0, 0, PI2), kind="candy", fn=lambda k: k.over(C(255, 232, 150), sm(.09, .03, np.hypot(k.l[:, 1], k.l[:, 2])) * .7), dens=1.3)
    A(DIAL, tube([(.11, -.04, .6), (.13, -.09, .44), (.21, -.12, .36), (.3, -.1, .4), (.36, -.09, .5)], .033, 6, 2), kind="matte", fn=lambda k: (k.over(REDB, line((k.W[:, 0] / S / .07 + k.W[:, 1]) % 1 - .5, .22)), k.over(C(255, 140, 50), sm(.33, .36, k.p[:, 0]))), dens=.9)

# ---------------------------------------------------------------- сани «Midnight Sled»
def dialface(k):
    r = np.hypot(k.L[:, 0], k.L[:, 1]); a = np.arctan2(k.L[:, 1], k.L[:, 0]); k.shadow(sm(.7, .97, r) * .28); k.glow(sm(.55, 0, r) * .5); k.over(NAVY, line(r - .885, .02)); k.over(BRASS, line(r - .5, .035)); t = (a / (2 * PI) * 60) % 1 - .5; k.over(NAVY, line(t * 2 * PI / 60 * r, .02) * sm(.835, .845, r) * sm(.89, .88, r))
    q = np.abs((a / (2 * PI) * 8 + .5) % 1 - .5) * 2 * PI / 8; L_ = np.where(np.round(a / (2 * PI) * 8) % 2 == 0, .43, .29); d = r * np.sin(q) - .30 * (L_ - r * np.cos(q)); k.over(C(150, 190, 232), sm(.012, -.012, d) * .75); k.over(C(108, 152, 210), sm(.012, -.012, d) * (np.sin(a * 8) > 0) * .55); k.over(BRASS, sm(.09, .08, r))
def enamel(k): scuffs(k); d, h = dots(k, .34 , .10, 6, 0, .5); k.over(C(255, 220, 140), sm(.006, -.006, d) * .95)
def bulb(k):
    """лампа: свет поверх теней, горячая середина"""
    z = np.abs(k.L[:, 2] + .21); k.over(C(255, 150, 44), .85); k.over(C(255, 200, 84), sm(.17, .04, z) * .9); k.over(C(255, 240, 176), sm(.09, .0, z) * .9); k.over(C(214, 92, 36), sm(-.1, -.03, k.L[:, 2]) * .8)
def RoleChime():
    SK.kit_item("RoleChime", 1024, "Midnight Sled: уличные часы на носу, гирлянда с колокольчиками и лампами. Стрелка — RoleChimeHand"); cx, cy, cz = AXLE; Yp = (-PI2, 0, 0)
    # часы
    B(NAVY, lathe([(1.0, -.33), (1.0, .33)], 28), AXLE, Yp, fn=enamel)
    for s in (-1, 1):
        rot = (-s * PI2, 0, 0); B(BRASS, lathe([(.98, .19), (1.12, .23), (1.12, .38), (1.02, .44), (.92, .3)], 28), AXLE, rot, "matte", fn=lambda k: (gild(k), k.over(BRZ, line(np.hypot(k.L[:, 0], k.L[:, 1]) - .95, .03) * .8)), dens=.9); B(DIAL, lathe([(.935, .302), (0, .302)], 28), AXLE, rot, "matte", dialface, 1.25)
        for i in range(12):
            a = i * PI / 6; big = i % 3 == 0; q = .72 if big else .75; p = V(AXLE) + V((q * math.sin(a), s * .33, q * math.cos(a)))
            if i == 0: B(BRASS, starplate(.15, .07), p, (0, 0, PI2), fn=lambda k: k.over(BRZ, (np.abs(k.NL[:, 0]) < .5) * .7), dens=1.1)
            else:
                bm = cube(.115 if big else .07, .07, .24 if big else .17); bm.normal_update(); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y * s < -.9], context='FACES'); B(BRASS, bm, p, (0, a, 0), fn=lambda k: k.over(BRZ, (np.abs(k.NL[:, 1]) < .5) * .6), dens=1.0)
    B(BRASS, lathe([(.16, -.06), (.17, .02), (.07, .06), (.12, .14), (.09, .22), (0, .27)], 7), (cx, cy, cz + 1.05), kind="matte", fn=gild, dens=.8)
    # подставка: стоит на кромке капота, спереди опирается на его лоб
    B(NAVY, SK.loft([[(cx + a * w, y0 if b < 0 else y1, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for w, y0, y1, z in ((.2, -9.62, -9.3, 3.55), (.34, -9.76, -9.2, 3.9), (.6, -9.86, -9.0, 4.3), (.6, -9.86, -9.0, 4.48), (.62, -9.74, -9.26, 4.62), (.55, -9.74, -9.26, 4.84))], .05), fn=lambda k: (enamel(k), k.over(BRASS, line(k.p[:, 2] - 4.39, .12))))
    B(BRASS, ball(.17, 7, 4), (cx, -9.56, 3.5), kind="matte", fn=gild, dens=.7)
    for s in (-1, 1): B(BRASS, tube([(cx + s * .55, cy + .1, 4.5), (cx + s * 1.0, cy + .12, 4.5), (cx + s * 1.16, cy + .12, 4.78), (cx + s * .96, cy + .1, 4.98), (cx + s * .84, cy + .1, 4.84)], .075, 6, 1), kind="matte", fn=gild, dens=.7)
    # гирлянда по поручням
    Y = [-4.6 + 2.4 * i for i in range(6)]; rz = lambda y: SK.rail_z(y) + .1
    for s in (-1, 1):
        for i, y in enumerate(Y):
            B(RIB, lathe([(.2, -.17), (.28, -.13), (.28, .13), (.2, .17)], 7), (s * 2.95, y, rz(y)), (PI2 + math.atan2(rz(y + .4) - rz(y - .4), .8), 0, PI if s < 0 else 0), "felt", lambda k: k.over(BRASS, line(np.abs(k.L[:, 2]) - .1, .035)), .8)
            p = (s * 3.4, y, rz(y) - .03); B(BRASS, lathe([(0, .14), (.13, .02), (.1, -.06)], 6), p, kind="matte", fn=gild, dens=.7)
            B(C(255, 150, 40), lathe([(.09, -.03), (.175, -.17), (.155, -.3), (0, -.42)], 7), p, kind="matte", dens=.9); ITEMS["RoleChime"]["parts"][-1]["late"] = bulb
        for y0, y1 in zip(Y, Y[1:]):
            P = [(s * (3.2 + .16 * math.sin(PI * t)), y0 + (y1 - y0) * t, rz(y0) + (rz(y1) - rz(y0)) * t - .34 * math.sin(PI * t) ** .85) for t in (0, .16, .38, .62, .84, 1)]; B(RIB, strip(P, lambda t: (0, 0, .15), .06), kind="felt", fn=hem(BRASS, .12, .15), dens=.85)
            m = [(p + q) / 2 for p, q in zip(P[2], P[3])]; B(BRASS, bellbm(.24, 7), (m[0] + s * .09, m[1], m[2] - .1), kind="matte", fn=brass(.24), dens=.85); B(BRZ, cube(.09, .09, .1), (m[0] + s * .09, m[1], m[2] - .1 - .23 * 1.68), dens=.6)
        # большие колокола на передних углах
        bx_, by_ = s * 3.52, -10.12; B(BRASS, tube([(s * 3.0, -9.3, 4.36), (s * 3.12, -9.5, 4.78), (s * 3.36, -9.9, 4.96), (bx_, by_, 4.82), (bx_, by_, 4.6)], .08, 6, 2), kind="matte", fn=gild, dens=.7)
        B(BRASS, bellbm(.46, 12), (bx_, by_, 4.62), kind="matte", fn=brass(.46)); B(BRZ, ball(.13, 7, 5), (bx_, by_, 3.86), dens=.6)
    # бант с колокольчиками на другом углу капота
    O, kn = bowparts(.78, ts=1); at = (1.95, -9.42, 4.72); [B(RIB, b, at, (-.12, 0, 0), "felt", hem(BRASS, .09), .9) for b in O]; B(RIB, kn, V(at) + V((0, -.02, .02)), (-.12, 0, 0), "felt", dens=.8)

def RoleChimeHand():
    """две зеркальные стрелки на одной оси; крутить вокруг AXLE"""
    SK.kit_item("RoleChimeHand", 256, "Стрелка часов Midnight Sled: ось через AXLE вдоль Y"); H = [(.0, .87), (.125, .62), (.1, .51), (.05, .45), (.045, -.1), (.11, -.2), (.085, -.3), (0, -.34)]; H = H + [(-y, z) for y, z in H[-2:0:-1]]
    gold = lambda k: (k.over(C(112, 58, 40), (np.abs(k.NL[:, 0]) < .8) * .9), k.over(C(255, 214, 110), line(k.L[:, 1], .03) * sm(.12, .2, k.L[:, 2]) * .7))
    for s in (-1, 1): B(C(232, 140, 34), platec(H, .07, .026), V(AXLE) + V((0, s * .425, 0)), (0, 0, PI2), "matte", gold); B(C(232, 140, 34), lathe([(.12, -.02), (.115, .06), (0, .09)], 8), V(AXLE) + V((0, s * .44, 0)), (-s * PI2, 0, 0), fn=lambda k: k.over(REDB, sm(.06, .045, np.hypot(k.L[:, 0], k.L[:, 1])) * (k.L[:, 2] > .06)))
    B(BRZ, lathe([(.05, -.42), (.05, .42)], 6), AXLE, (PI2, 0, 0), dens=.6)

# ---------------------------------------------------------------- придорожный колокол
def NewYearBell():
    SK.kit_item("NewYearBell", 512, "Новогодний колокол у дороги: верх петли в (0, 0, 0)"); z0 = -.62
    B(ROPE, tube([(0, 0, -.72), (.2, 0, -.5), (.2, 0, -.22), (0, 0, -.065), (-.2, 0, -.22), (-.2, 0, -.5), (0, 0, -.72)], .068, 6, 2), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] / SK.S / .13 + k.W[:, 1]) % 1 - .5, .25) * .6), dens=.8)
    def body(k):
        z = k.p[:, 2] - z0; r = np.hypot(k.p[:, 0], k.p[:, 1]); a = k.W[:, 1]; out = k.N[:, 2] > -.55; k.shadow(sm(.1, .7, fbm(k.P, .3, 3)) * .15)
        for c, w, q in ((.60, .085, .8), (.67, .03, .55), (.12, .06, .6), (.33, .05, .4)): k.over(C(255, 236, 160), line(np.abs((a - c + .5) % 1 - .5), w) * sm(-.05, -.3, z) * out * q)
        for c in (.86, .46, .23): k.over(C(224, 132, 52), line(np.abs((a - c + .5) % 1 - .5), .10) * out * .5)
        [k.over(BRZ, line(z - q, .045) * out * .85) for q in (-.55, -1.80, -1.98)]; k.over(REDB, line(z + 1.89, .12) * out * .95)
        t = ((a * 7) % 1 - .5) * 2 * PI * .76 / 7; d = star_d(t, z + 1.2, .21); k.over(BRZ, line(d - .012, .022) * out * .75); k.over(C(255, 244, 196), sm(.008, -.01, d) * out); u = ((a * 7 + .5) % 1 - .5) * 2 * PI * .76 / 7; k.over(REDB, sm(.05, .035, np.hypot(u, z + 1.2)) * out)
        k.over(C(104, 54, 42), sm(-.5, -.62, k.N[:, 2]) * sm(1.06, .98, r) * .9)
    B(BRASS, lathe([(0, z0), (.32, z0 - .03), (.53, z0 - .17), (.645, z0 - .43), (.7, z0 - .95), (.8, z0 - 1.5), (.97, z0 - 1.9), (1.13, z0 - 2.1), (1.13, z0 - 2.22), (1.0, z0 - 2.23), (0, z0 - 1.4)], 22), kind="matte", fn=body, dens=1.1)
    B(BRZ, lathe([(.06, 0), (.07, -.62), (.26, -.8), (.22, -1.02), (0, -1.1)], 8), (0, 0, -1.98), kind="matte", fn=gild, dens=.7)
    for i, (a, L_) in enumerate(((-.42, 1.12), (PI + .42, 1.12), (.7, .95), (PI - .7, .95))): B(PINE, needles(L_, .3, .3, 5), (.08 * math.cos(a), .08 * math.sin(a) + .02, z0 + .05), (0, .1, a), "matte", pine_fn(L_, .3), 1.0)
    O, kn = bowparts(.8, ts=1); at = (0, -.32, z0 - .02); [B(REDB, b, at, (-.3, 0, 0), "matte", hem(C(255, 128, 112), .1), 1.0) for b in O]; B(REDB, kn, at, (-.3, 0, 0), "matte", dens=.8)
    for x, y, z in ((.2, .2, .1), (-.16, .26, .12), (.0, .34, .02)): B(C(232, 60, 60), ball(.11, 5, 4), (x, y, z0 + z), dens=.6)

ALL = {f.__name__: f for f in (GearPyro, GearRocket, RoleChime, RoleChimeHand, NewYearBell)}
if __name__ == "__main__":
    A_ = sys.argv[sys.argv.index("--") + 1:]; names = A_[1].split(",") if len(A_) > 1 else list(ALL)
    if not any(n.startswith("Gear") for n in names): SK.soften()                      # вещи роли красятся как paint_rolegear.py, остальное как paint_sledkit.py: собирать отдельно
    elif not all(n.startswith("Gear") for n in names): sys.exit("Gear* и остальные модели собирать разными запусками")
    run(ALL)
