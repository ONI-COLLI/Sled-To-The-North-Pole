"""Рисованные вещи местностей: ледник (шпили, кристалл, арка, жеода), горелый лес (изба, пень), груда подарков.
sh blender/roadside_all.sh blender/paint_biomes.py Models/BiomesPainted ПАПКА_ЛОГОВ Модель ...
1 единица = 1 stud, низ на z = 0, перёд в -Y. IceArch стоит поперёк дороги: дорога вдоль Y, свободно |x| <= 36.
Места и размеры — как у прежних моделей раздела Models.Biomes (их читает TrackGen: PROPS, sights, arch). Источники, завод и грибы — paint_wilds.py."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_wonders import *
import paint_wonders as pw
VIOL = C(150, 128, 226); FROST = C(226, 244, 255)

def spire(p, d, r, L, seed=1, col=ICE1, n=7, snow_=.66, fr_=1.6):
    """большой ледяной кристалл: ломаные грани, скол у вершины, внутри трещины и блики"""
    q = random.Random(seed); w = [q.uniform(.84, 1.14) for _ in range(n)]; o = (q.uniform(-.3, .3) * r, q.uniform(-.3, .3) * r); tw = q.uniform(-.1, .1)
    g = lambda k, z, c=(0, 0), j=0: [(c[0] + r * k * w[i] * (1 + j * q.uniform(-1, 1)) * math.cos(2 * PI * i / n + tw * z / r), c[1] + r * k * w[i] * (1 + j * q.uniform(-1, 1)) * math.sin(2 * PI * i / n + tw * z / r), z + (j * r * q.uniform(-1.6, 1.6) if j else 0)) for i in range(n)]
    bm = loft([g(.84, 0), g(1, L * .10, j=.03), g(.96, L * .42, j=.05), g(.84, L * .74, (o[0] * .2, o[1] * .2), .08), g(.40, L * .90, (o[0] * .6, o[1] * .6), .05), g(.05, L, o)])
    e = (Euler(aim(d)).to_matrix() @ Euler((0, 0, seed * 1.3)).to_matrix()).to_euler()
    def f(k):
        t = k.L[:, 2] / L; c = k.col.copy(); a = np.arctan2(k.NL[:, 1], k.NL[:, 0]) / (2 * PI) * n; h = _h1(np.floor(a + .5) * 3.1 + seed)
        k.over(cool(c), (h < .32) * .42); k.over(lite(c), (h > .66) * .45); k.over(VIOL, ((h > .4) & (h < .54)) * .3); k.over(ICED, sm(.55, .0, t) * .5); k.over(DEEP, sm(.22, -.08, t) * .6); k.over(lite(c), sm(.55, 1.0, t) * .6)
        s = np.sin((k.L[:, 0] * .8 + k.L[:, 1] * .5 + k.L[:, 2] * .55) * 3.0 / r + 1.2 * noise(k.L, .5 / r, 3)); k.over(WHITE, sm(.82, .95, s) * .34); k.over(ICED, sm(-.84, -.96, s) * .3)
        e_ = vor(k.L * [1, 1, .42], r * 1.1, seed)[0]; u_ = sm(-.3, .25, noise(k.L, .55 / r, seed + 4)); k.over(WHITE, sm(.06 * r, .015 * r, e_) * u_ * .7); k.over(DEEP, sm(.015 * r, .0, e_) * u_ * .3)
        k.over(WHITE, sm(.05, 0, np.abs(t - .74 - .06 * noise(k.L, 1 / r, 5))) * .35)
        m = k.N[:, 2] + .3 * fbm(k.P, 1.2 / r, 8); k.over(SNOWB, sm(snow_, snow_ + .08, m)); k.over(SNOWC, sm(snow_ + .12, snow_ + .3, m)); k.over(SNOWB, sm(fr_, -.2, k.P[:, 2] - .8 * fbm(k.P, .6, 5)) * .9)
    add(col, bm, p, tuple(e), kind="candy0", fn=f)
from paint_campkit import _h1
def crown(n, R0, r, L, lean, seed, c=(0, 0), cols=(ICED, ICE1, PALE), tag=None):
    """мелкие осколки венком у подножия; tag — каждый третий светится"""
    q = random.Random(seed)
    for i in range(n):
        a = 2 * PI * i / n + q.uniform(-.3, .3); k = q.uniform(.7, 1.15); R1 = R0 * q.uniform(.8, 1.2); p, d = (c[0] + R1 * math.cos(a), c[1] + R1 * math.sin(a), -.6), (math.cos(a) * lean, math.sin(a) * lean, 1)
        shard(p, d, r * k, L * k, seed * 10 + i, cols[i % len(cols)], tag if tag and i % 3 == 0 else None)

# ================================================================ ледник
def IceSpireA():
    item("IceSpireA", 1024, note="Ледяной шпиль", smooth=26)
    spire((0, 0, -1.4), (.05, .08, 1), 4.7, 34.5, 1); spire((3.6, 1.2, -1.2), (.32, .05, 1), 3.1, 22, 2, PALE); spire((-3.4, -1.4, -1.2), (-.3, -.12, 1), 2.9, 19, 3, ICED); spire((-.6, 3.6, -1), (-.05, .4, 1), 2.4, 15, 4, PALE, 6); spire((1.4, -3.8, -1), (.12, -.42, 1), 2.1, 12, 5, ICE1, 6)
    crown(6, 6, 1.2, 6.2, .6, 2); foot([(-6.0, -3.6, 4.2, 1.7), (5.2, -4.6, 4.4, 1.6), (6.2, 3.6, 4.0, 1.5), (-4.6, 5.0, 4.2, 1.5), (0, -6.6, 3.6, 1.1)], 3)
def IceSpireB():
    item("IceSpireB", 1024, note="Два ледяных шпиля", smooth=26)
    spire((-2.6, 0, -1.2), (-.16, .02, 1), 3.8, 27.5, 11, PALE); spire((3.0, .4, -1.2), (.2, .05, 1), 3.4, 24, 12); spire((.4, -2.8, -1), (0, -.3, 1), 2.4, 15, 13, ICED); shard((0, 1.7, -.5), (.05, .22, 1), .95, 12, 14, tag="Blue"); spire((-5.0, 2.6, -1), (-.5, .3, 1), 1.7, 11, 15, ICE1, 6)
    crown(6, 5.6, 1.1, 5.8, .55, 4, cols=(ICE1, PALE), tag="Blue"); foot([(-5.2, -3.4, 3.8, 1.5), (4.8, -3.8, 4.0, 1.6), (5.2, 3.6, 3.6, 1.3), (-3.6, 4.6, 3.6, 1.3)], 6)
def IceSpireC():
    item("IceSpireC", 1024, note="Ледяной веер", smooth=26); q = random.Random(7)
    for i in range(9): a = -1.25 + 2.5 * i / 8; spire((4.5 * math.sin(a), q.uniform(-1.2, 1.2), -1), (math.sin(a) * .95, q.uniform(-.2, .2), math.cos(a)), 1.95, 17.5 - abs(i - 4) * 2.1, 20 + i, (ICE1, PALE, ICED)[i % 3], 6)
    crown(6, 4.6, 1.0, 4.8, .7, 8, cols=(PALE, ICE1)); foot([(-6.0, -2.4, 4.0, 1.4), (5.6, -2.8, 4.2, 1.5), (0, -4.0, 3.8, 1.3), (-2.8, 3.6, 3.8, 1.3), (5.0, 3.0, 3.4, 1.1)], 9)
def GlowCrystal():
    item("GlowCrystal", 512, note="Светящийся кристалл", smooth=26)
    spire((0, .2, -.4), (.05, .02, 1), 1.35, 9.6, 3, PALE, 6, .8, .5); crown(7, 1.9, .85, 5.6, .55, 5, cols=(ICE1, ICED, PALE))
    for i, (a, k, L) in enumerate(((-1.2, 1.25, 5.4), (.5, 1.3, 6.6), (2.4, 1.3, 6.2), (3.9, 1.4, 4.6), (-2.2, 2.7, 2.6), (-.4, 2.8, 2.9))): shard((k * math.cos(a), k * math.sin(a), -.4), (.32 * math.cos(a), .32 * math.sin(a), 1), .34 + .03 * L, L, 80 + i, tag="Blue")
    crown(5, 3.2, .6, 2.8, .8, 6, cols=(PALE, ICE1)); foot([(-2.4, -1.8, 2.3, .8), (2.4, -2.0, 2.2, .75), (2.6, 1.8, 2.0, .7), (-1.9, 2.3, 2.1, .7)], 4)

def arcbody(pts, radii, n, seed, sub=5, jit=.10, sq=1.0):
    """гнутое гранёное тело в плоскости XZ; возвращает (сетка, кольца, оси, радиусы)"""
    q = random.Random(seed); Q = pk.smooth_path(pts, sub); m = len(Q); R_ = np.interp(np.linspace(0, len(pts) - 1, m), range(len(pts)), radii); w = [q.uniform(.9, 1.1) for _ in range(n)]; secs, ax = [], []
    for i, c in enumerate(Q):
        t = (Q[min(i + 1, m - 1)] - Q[max(i - 1, 0)]).normalized(); u = V((-t.z, 0, t.x)); u = u if i == 0 or u.dot(ax[-1]) > 0 else -u; ax.append(u)
        secs.append([c + (u * math.cos(2 * PI * j / n) + V((0, 1, 0)) * math.sin(2 * PI * j / n) * sq) * R_[i] * w[j] * (1 + q.uniform(-jit, jit)) for j in range(n)])
    return loft(secs), Q, ax, R_
def IceArch():
    item("IceArch", 2048, note="Ледяная арка над дорогой", smooth=30); q = random.Random(5)
    half = [(44, 0, -2.5), (43.4, .4, 12), (37.4, 1.3, 26), (22, .6, 35.2), (0, 0, 38.8)]; pts = half + [(-x, -y, z) for x, y, z in half[:-1][::-1]]; rr = [8.0, 5.9, 4.8, 3.9, 3.4, 3.9, 4.8, 5.9, 8.0]
    bm, Q, ax, R_ = arcbody(pts, rr, 12, 5, 6, .09, 1.1); sgn = 1 if ax[len(Q) // 2].z > 0 else -1; U = [a * sgn for a in ax]
    def f(k):
        P = k.P; S = 5.0; a = np.arctan2(P[:, 2], P[:, 0]); c = k.col.copy(); k.over(DEEP, sm(8, -2, P[:, 2]) * .55); l = np.sin(a * 46 + 2.2 * noise(P, .16, 4)); k.over(lite(c), sm(.35, .85, l) * .5); k.over(ICED, sm(-.35, -.9, l) * .55)
        e, h, h2 = vor(P * [1, 1, .8], S, 5); k.over(PALE, (h > .62) * .4); k.over(ICED, (h < .28) * .4); k.over(VIOL, (h2 > .78) * .28); k.over(WHITE, sm(.22, .04, e) * sm(-.35, .25, noise(P, .22, 6)) * .6); k.over(DEEP, sm(.06, .0, e) * .25); e2 = vor(P, 1.9, 8)[0]; k.over(WHITE, sm(.07, .01, e2) * .28)
        k.over(DEEP, sm(-.25, -.95, k.N[:, 2]) * .45); m = k.N[:, 2] + .3 * fbm(P, .3, 8); k.over(SNOWB, sm(.55, .64, m)); k.over(SNOWC, sm(.68, .85, m)); k.over(SNOWB, sm(1.6, -.2, P[:, 2] - .8 * fbm(P, .6, 5)) * .9)
    add(ICE1, bm, kind="candy0", fn=f)
    # снег лежит сверху по всей дуге
    I = [i for i, p in enumerate(Q) if p.z > 27.5]; secs = []
    for n_, i in enumerate(I):
        e = .25 if n_ in (0, len(I) - 1) else 1.0; h = (1.5 + .4 * math.sin(i * 1.7)) * e; r = R_[i]; wd = (1.02 + .1 * math.sin(i * 2.3)) * (.6 if e < 1 else 1); Y = V((0, 1.1, 0))
        secs.append([Q[i] + U[i] * (r * u + h * o) + Y * (r * v * wd) for u, v, o in ((.35, -.92, 0), (.62, -.88, .2), (.92, -.5, .75), (1.02, 0, 1.0), (.92, .5, .75), (.62, .88, .2), (.35, .92, 0), (.4, 0, 0))])
    add(SNOWC, loft(secs), kind="cream0", fn=snow, dens=.7)
    ic = lambda p, r, L, s: add(ICE1, lathe([(0, -L), (r * .3, -L * .66), (r * .62, -L * .3), (r, .1), (r * .7, .9), (0, 1.0)], 7, lambda a, i: 1 + .1 * math.sin(a * 2 * PI * 2 + s)), p, (0, 0, s), kind="candy0", fn=lambda k: (k.over(WHITE, sm(-L * .5, 0, k.L[:, 2]) * .45), k.over(ICED, (np.sin(k.L[:, 2] * 3 + s) > .7) * .3)), dens=.8)
    for i in range(23):
        t = .16 + .68 * (i + q.uniform(-.3, .3)) / 22; j = int(t * (len(Q) - 1)); p = Q[j] - U[j] * R_[j] * .9
        if p.z > 23: ic((p.x, p.y + q.uniform(-1.8, 1.8), p.z + .3), q.uniform(.5, .95), min(q.uniform(1.8, 7.0), p.z - 24.5 if abs(p.x) > 24 else 7), i)
    # подножия: гранёные глыбы, кристаллы, сугробы
    for s in (-1, 1):
        for i, (x, y, r, L, dx, dy) in enumerate(((53, -3, 3.0, 17, .3, -.1), (50, 6.5, 2.5, 13, .16, .34), (48.6, -8.6, 2.2, 11, .1, -.42), (39.6, 7.6, 1.7, 7.6, -.2, .4))): spire((s * x, y, -1.2), (s * dx, dy, 1), r, L, 40 + i + 5 * (s > 0), (PALE, ICE1, ICED)[i % 3], 6)
        shard((s * 47, -7.4, -.5), (s * .02, -.3, 1), .9, 8.5, 60 + s, tag="Blue"); shard((s * 54.4, 3.6, -.5), (s * .4, .2, 1), .8, 7, 62 + s, tag="Blue"); shard((s * 41, -6.6, -.5), (-s * .1, -.4, 1), .7, 5.4, 64 + s, tag="Blue")
        foot([(s * 51, -8.4, 6.4, 2.3), (s * 40.5, -7.4, 4.6, 1.7), (s * 54.5, 2.4, 6.0, 2.4), (s * 47, 9.4, 6.4, 2.2), (s * 39.8, 5.6, 4.4, 1.6)], 5 + s); solid(s * 46.4, 0, 6, 13.6, 13.6, 15); solid(s * 42.4, .8, 19, 11.4, 11, 14, (0, -s * .36, 0)); solid(s * 31.5, 1, 31.5, 9, 9, 19, (0, -s * 1.02, 0)); solid(s * 12, .3, 37.6, 26, 7.4, 7.4, (0, s * .15, 0))
def IceGeode():
    item("IceGeode", 2048, note="Расколотая жеода", smooth=30); q = random.Random(3); c = V((0, 2.4, 6)); Rx, Ry, Rz = 13.4, 10.8, 11.4; A = V((0, -1, .16)).normalized(); X = V((1, 0, 0)); W = A.cross(X); NT, NF, T0 = 9, 24, .98; nz = pc.nz if hasattr(pc, "nz") else __import__("mathutils").noise
    jag_ = [T0 + .1 * math.sin(i * 1.9) + q.uniform(-.09, .09) for i in range(NF)]
    def pt(t, j, k): a = 2 * PI * j / NF; d = A * math.cos(t) + (X * math.cos(a) + W * math.sin(a)) * math.sin(t); return c + V((d.x * Rx, d.y * Ry, d.z * Rz)) * k, d
    def shell(k0, out, lo):
        bm = bmesh.new(); g = []
        for i in range(NT + 1):
            row = []
            for j in range(NF):
                t = jag_[j] + (PI - jag_[j]) * i / NT; p, d = pt(t, j, k0 * (1 + (.085 if out else .05) * nz.noise(V((math.sin(t) * math.cos(2 * PI * j / NF), math.sin(t) * math.sin(2 * PI * j / NF), math.cos(t))) * 2.6 + V((7, 0, 0))))); p.z = max(p.z, lo); row.append(bm.verts.new(p))
            g.append(row)
        for a, b in zip(g, g[1:]):
            for j in range(NF):
                try: bm.faces.new((a[j], a[(j + 1) % NF], b[(j + 1) % NF], b[j]))
                except ValueError: pass
        return bm, g
    bm, g = shell(1.0, True, -.9); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.02); bm.normal_update(); s_ = sum((f.calc_center_median() - c).dot(f.normal) for f in bm.faces)
    if s_ < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    cp = bm.copy(); add(C(112, 120, 164), bm, kind="rock0", fn=rk(1.6, 2.3, .66)); cap(cp, 1.0, .62, .15, 3, 8.5); cp.free()
    # изнутри: у края полосы агата, глубже — друза
    bm, g = shell(.80, False, .12); rim = [bm.verts.new(pt(jag_[j] - .05, j, .915)[0]) for j in range(NF)]; out = [bm.verts.new(pt(jag_[j], j, 1.0 * (1 + .085 * nz.noise(V((math.sin(jag_[j]) * math.cos(2 * PI * j / NF), math.sin(jag_[j]) * math.sin(2 * PI * j / NF), math.cos(jag_[j]))) * 2.6 + V((7, 0, 0)))))[0]) for j in range(NF)]
    for v in rim + out: v.co.z = max(v.co.z, -.9)
    for a, b in ((g[0], rim), (rim, out)):
        for j in range(NF): bm.faces.new((a[j], b[j], b[(j + 1) % NF], a[(j + 1) % NF]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update(); i_ = [f for f in bm.faces if (f.calc_center_median() - c).length < 8.6]
    if sum((f.calc_center_median() - c).dot(f.normal) for f in i_) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    c_, A_, R3 = np.array(c, np.float32), np.array(A, np.float32), np.array((Rx, Ry, Rz), np.float32)
    def druse(k):
        D = (k.P - c_) / R3; l = np.linalg.norm(D, axis=1); t = np.arccos(np.clip((D @ A_) / (l + 1e-5), -1, 1)); a = np.arctan2(D[:, 2], D[:, 0]); u = (t - T0 - .1 * np.sin(a * 3)) * 11 + (1 - l) * 13 + .7 * noise(k.P, .4, 4)      # расстояние от края внутрь
        e, h, h2 = vor(k.P, 1.5, 6); k.over(pick([C(66, 104, 200), C(96, 150, 226), C(140, 196, 244), C(124, 104, 214)], h)); k.over(WHITE, sm(.14, .02, e) * .7); k.over(DEEP, sm(.4, .75, h2) * .35); k.over(C(40, 58, 140), sm(5, 13, u) * .35)
        B = [(.0, .9, FROST), (.9, 1.5, C(108, 150, 226)), (1.5, 2.4, C(204, 226, 252)), (2.4, 2.9, C(88, 82, 184)), (2.9, 3.9, C(160, 146, 236)), (3.9, 4.5, C(236, 246, 255))]
        for x0, x1, q_ in B: k.over(q_, (u >= x0) * (u < x1) * 1.0)
        for x0, x1, q_ in B: k.over(WHITE, line(u - x1, .09) * .6)
        k.over(C(112, 120, 164), sm(.05, -.1, u)); k.over(SNOWB, sm(.55, .8, k.N[:, 2] + .3 * fbm(k.P, .5, 3)) * (k.P[:, 2] < 1.5)); k.over(SNOWC, sm(.8, 1, k.N[:, 2] + .3 * fbm(k.P, .5, 3)) * (k.P[:, 2] < 1.5))
    add(C(96, 150, 226), bm, kind="candy0", fn=druse, dens=1.15)
    for i in range(26):
        a = q.uniform(-1.3, 1.3); e = q.uniform(-.1, 1.15); d = V((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))); p = V((d.x * Rx * .80, c.y + d.y * Ry * .80, 6 + d.z * Rz * .80)); p.z = max(p.z, .1); L = q.uniform(2.6, 5.4)
        shard(p, -d + V((q.uniform(-.3, .3), 0, q.uniform(0, .4))), q.uniform(.5, .95), L, 100 + i, (ICE1, PALE, C(150, 128, 226), ICED)[i % 4], "Blue" if i % 4 == 1 else None)
    for i, (x, y, r, L, dx) in enumerate(((0, 8.2, 1.5, 8.6, 0), (-2.6, 7.4, 1.1, 6.2, -.25), (2.8, 7.6, 1.2, 6.8, .25), (-1.4, 5.8, .8, 3.8, -.2), (1.7, 5.6, .7, 3.2, .3))): spire((x, y, -.4), (dx, -.16, 1), r, L, 70 + i, (PALE, ICE1, VIOL)[i % 3], 6, .8, .5)
    shard((.4, 6.6, -.2), (.1, -.25, 1), .8, 5.4, 90, tag="Blue"); shard((-4.4, 6.6, -.2), (-.2, -.3, 1), .6, 3.4, 91, tag="Blue")
    for i, (x, y, r) in enumerate(((-12.6, -6.4, 1.6), (11.6, -7.6, 1.9), (9.4, -9.6, 1.0), (-9.6, -8.8, .9))): stone((r * 1.1, r, r * .9), (x, y, r * .3), (.1, .2, i), 95 + i, 16, C(112, 120, 164), h=.35, S=1.6, z=.3)
    foot([(-13.0, -2.0, 4.0, 1.8), (13.0, -2.6, 4.2, 1.9), (-9.0, 10.0, 5.4, 2.0), (8.6, 10.6, 5.6, 2.1), (0, 12.6, 5.0, 1.7)], 4)
    for i in range(7): a = R(-105 + 35 * i); solid(11.6 * math.sin(a), 2.4 + 9.2 * math.cos(a), 6, 7.6, 2.2, 13, (0, 0, -a))
    solid(0, 4.6, 16, 17, 13, 2.4); solid(0, 7.4, 1.6, 6.6, 4, 4)

# ================================================================ горелый лес
ASH, ASHD, BRICK = C(176, 168, 182), C(112, 102, 122), C(158, 84, 76)
def ashy(k):
    """пепел: серые пятна, угольки, у краёв снег"""
    n = fbm(k.P, .35, 4); k.over(ASHD, sm(0, .5, n) * .8); k.over(C(206, 200, 214), sm(-.1, -.6, n) * .7); d, h = dots(k, 1.3, .16, 5, .1, .6); k.over(CHAR, sm(.04, -.03, d) * .85)
def charred(hot=.0, c=(0, 0, 0), rad=6.0, end=True):
    """обугленное дерево: чёрные плитки угля, пепел сверху; hot — тлеет в щелях вокруг точки c"""
    c = np.array(c, np.float32)
    def f(k):
        a = k.W[:, 1] * 2 * PI; u = np.stack([np.cos(a) * 1.6, np.sin(a) * 1.6, k.W[:, 0] * .55], 1); e, h, h2 = vor(u, .62, 4); k.over(CHARL, (h > .62) * .6); k.over(shade(CHAR), (h < .3) * .6); k.over(shade(shade(CHAR)), sm(.1, .03, e) * .9); k.over(C(150, 138, 160), sm(.1, .16, e) * sm(.26, .18, e) * .3)
        if hot: g = sm(rad, rad * .3, np.linalg.norm(k.P - c, axis=1)) * hot * sm(-.2, .2, noise(k.P, .8, 3) + .1); k.over(C(255, 110, 40), sm(.13, .05, e) * g); k.over(C(255, 214, 120), sm(.06, .0, e) * g)
        n = k.N[:, 2] + .5 * fbm(k.P, 1.0, 8); k.over(ASH, sm(.62, .8, n) * .7); k.over(SNOWB, sm(.92, 1.05, n)); k.over(SNOWC, sm(1.05, 1.2, n))
        if end: t = np.abs(k.NL[:, 2]) > .9; r = np.hypot(k.L[:, 0], k.L[:, 1]); k.over(C(150, 96, 66), t * line((r * 4) % 1 - .5, .3) * .4)
    return f
def clog(a, b, r, col=CHAR, n=8, hot=0, c=(0, 0, 0), rad=6, seed=0):
    """обгорелое бревно с заострённым концом b"""
    a, b = V(a), V(b); L = (b - a).length; q = random.Random(int(L * 100) + seed); add(col, lathe([(0, 0), (r * .9, 0), (r, .12), (r * .97, L * .7), (r * .78, L * .9), (r * .34, L), (0, L + r * .25)], n, lambda t, i: 1 + (.16 * math.sin(t * 2 * PI * 2 + L) if i > 3 else .03 * math.sin(t * 12 + i))), a, aim(b - a), kind="matte", fn=charred(hot, c, rad), dens=.9)
def brickfn(w=1.5, h=.72, soot=0.0):
    cs = [BRICK, C(176, 98, 82), C(136, 70, 72), C(190, 118, 92)]
    def f(k):
        u = np.where(np.abs(k.N[:, 0]) > .6, k.P[:, 1], k.P[:, 0]) + 50; v = np.where(np.abs(k.N[:, 2]) > .7, k.P[:, 1], k.P[:, 2]) + 50 * h; r = np.floor(v / h); x = u / w + .5 * (r % 2); i = np.floor(x); d = np.minimum(np.minimum(x - i, i + 1 - x) * w, np.minimum(v - r * h, (r + 1) * h - v)); g = _h1(i * 7.1 + r * 3.3)
        k.over(pick(cs, np.clip(g, 0, .999))); k.over(lite(k.col), sm(.3, .12, (r + 1) * h - v) * .3); k.shadow(sm(.26, .1, v - r * h) * .3); k.over(C(206, 192, 190) * .8, sm(.075, .045, d)); k.shadow(sm(0, .7, fbm(k.P, .6, 3)) * .3)
        if soot: k.over(CHAR, np.clip(sm(.1, .5, fbm(k.P, .35, 7)) * soot + sm(soot * 9, soot * 15, k.P[:, 2]) * .5, 0, .85))
    return f
def CharStump():
    item("CharStump", 512, note="Обугленный пень", smooth=40); q = random.Random(3); n = 14; top = [q.uniform(2.4, 4.9) for _ in range(n)]; g = lambda k, z: [(1.75 * k * (1 + .06 * math.sin(i * 2.4)) * math.cos(2 * PI * i / n), 1.65 * k * (1 + .06 * math.sin(i * 2.4)) * math.sin(2 * PI * i / n), z(i)) for i in range(n)]
    bm = loft([g(1.6, lambda i: -.7), g(1.16, lambda i: .8), g(1.0, lambda i: top[i] * .6), g(.94, lambda i: top[i]), g(.66, lambda i: top[i] - .35), g(.58, lambda i: 1.5)])
    def f(k): a = np.arctan2(k.L[:, 1], k.L[:, 0]); r = np.hypot(k.L[:, 0], k.L[:, 1]); K_ = pk.K(**k.__dict__); K_.W = np.stack([k.L[:, 2], a / (2 * PI) + .5, a * 0], 1); charred(.9, (0, 0, .4), 3.4, False)(K_); k.col = K_.col; k.over(C(196, 92, 52), (r < 1.5) * (k.L[:, 2] < 2.6) * (k.L[:, 2] > 1.2) * sm(1.4, .7, r) * .7)
    add(CHAR, bm, kind="matte", fn=f, dens=1.2); G(lathe([(1.02, 0), (.7, .22), (0, .3)], 10, lambda a, i: 1 + .12 * math.sin(a * 2 * PI * 3)), (0, 0, 1.46), tag="Ember")
    for i in range(6): a = 2 * PI * i / 6 + .4; L = q.uniform(2.6, 3.9); lath(CHAR, [(1.2 * math.cos(a), 1.2 * math.sin(a), .9), (2.1 * math.cos(a + .1), 2.1 * math.sin(a + .1), .35), (L * math.cos(a + .25), L * math.sin(a + .25), -.45)], lambda t: .62 - .42 * t, 7, 3, charred(.5, (0, 0, .3), 3, False), "matte", .9)
    add(ASH, lathe([(1.05, -.5), (1, .0), (.72, .22), (.3, .3), (0, .3)], 18, lambda a, i: 1 + .08 * math.sin(a * 2 * PI * 3) + .05 * math.sin(a * 2 * PI * 7)), scale=(4.5, 3.5, 1), kind="matte0", fn=seq(ashy, lambda k: k.over(SNOWB, sm(.74, .92, np.hypot(k.P[:, 0] / 4.5, k.P[:, 1] / 3.5) + .14 * fbm(k.P, .8, 6)))), dens=.7)
    clog((2.2, -1.9, .3), (4.2, -.4, .45), .3, CHARL, 7, .4, (2.6, -1.5, .3), 2)
def BurntCabin():
    item("BurntCabin", 2048, note="Сгоревшая изба"); q = random.Random(4); HC = (5.2, 2.6, .8)
    def gr(k): ashy(k); d = np.hypot((k.P[:, 0] - 5.2) / 4.6, (k.P[:, 1] - 1.4) / 3.6); e = vor(k.P, 1.0, 4)[0]; k.over(C(82, 70, 88), sm(1.3, .6, d) * .8); k.over(C(255, 120, 50), sm(.1, .02, e) * sm(1.0, .3, d) * .9); r = np.hypot(k.P[:, 0] / 13.4, k.P[:, 1] / 11.2) + .1 * fbm(k.P, .4, 6); k.over(SNOWB, sm(.76, .86, r)); k.over(SNOWC, sm(.86, .96, r)); n = fbm(k.P, .22, 9); k.over(SNOWB, sm(.28, .36, n) * (d > 1.2) * .9)
    add(ASH, lathe([(1.03, -.7), (1, 0), (.9, .26), (.5, .36), (0, .36)], 26, lambda a, i: 1 + .05 * math.sin(a * 2 * PI * 3) + .03 * math.sin(a * 2 * PI * 7)), scale=(13.5, 11.2, 1), kind="matte0", fn=gr, dens=.75)
    # сруб: левая и задняя стены почти целы, правая и передняя сгорели
    for x in (-9, 9):
        for y in (-7, 7): clog((x, y, -.5), (x + q.uniform(-.3, .3), y, 9.6 if (x, y) == (-9, 7) else 7.6 if x < 0 else q.uniform(4.8, 7.4)), .74, CHAR, 9, .5 if x > 0 else 0, HC, 7)
    for i in range(9):
        z = .7 + i * 1.02; hot = .8 if i < 5 else .3; cx = 9.6 - max(0, i - 2) * 2.3 + q.uniform(-.8, .8); L = 7.6 - max(0, i - 1) * 1.6 + q.uniform(-.7, .7)
        if cx > -7: clog((-9.9, 7, z), (cx, 7, z + q.uniform(-.08, .08)), .56, CHAR if i % 2 else CHARL, 8, hot, HC, 6, i)
        if L > -5: clog((-9, 7.9, z + .5), (-9, -L, z + .5), .54, CHARL if i % 3 == 0 else CHAR, 8, 0, seed=i)
        if i < 4: clog((9, 7.9, z + .5), (9, q.uniform(-4, 2), z + .5), .54, CHAR if i % 2 else CHARL, 8, .7, HC, 6, i)
        if i < 3: clog((-9.9, -7, z), (-3.4 + q.uniform(-.8, .5), -7, z), .54, CHAR, 8, seed=i); clog((9.9, -7, z), (4.4 + q.uniform(-.5, .8), -7, z), .54, CHARL if i == 1 else CHAR, 8, .3, HC, 8, i)
    # косяк, упавшая дверь, стропила
    for s in (-1, 1): bx(CHARL, (.8, .9, 7.4 if s < 0 else 4.4), (s * 2.9, -7, 3.6 if s < 0 else 2.0), (0, .03 * s, 0), fn=seq(boards(9, 2, 0, joint=0), scorch(-1, 3)))
    bar((-3.4, -7, 7.3), (1.6, -6.7, 5.2), .8, .7, CHAR, scorch(-3, 2))
    with fr((.8, -9.6, .42), (0, .03, .5)): bx(C(92, 128, 124), (4.6, 6.8, .4), (0, 0, 0), fn=seq(boards(.95, 1, 0, .05, 0), lambda k: (k.over(CHAR, sm(-.1, .35, fbm(k.P, .35, 5) + k.L[:, 1] * .12)), k.over(SNOWB, sm(.12, .2, fbm(k.P, .5, 9)) * (k.N[:, 2] > .5)))), dens=1.1); [bx(IRON, (3.6, .5, .1), (-.4, y, .24), fn=iron_fn, kind="matte") for y in (-2.2, 2.2)]; add(IRON, torus(.3, .08, 10, 5), (1.7, .2, .32), (PI2, 0, 0), kind="matte", fn=iron_fn)
    for a, b, r in (((-8, 3, 8.4), (3.2, -5, .5), .5), ((-7, 6, 9.2), (6.2, 2, .6), .46), ((8.2, 6, 4.2), (0, -2.4, .5), .46), ((-9, -3, 6.2), (-3.4, -5.6, .5), .4)): clog(a, b, r, CHAR, 8, .5, HC, 6)
    # печь: труба, топка с жаром, чугунок
    B = brickfn(1.3, .66, .35); bx(BRICK, (4.6, 4.0, 4.6), (5.2, 4.4, 2.4), r=.1, fn=B, kind="matte", dens=1.1); bx(BRICK, (3.4, 3.2, .8), (5.2, 4.4, 5.0), r=.1, fn=B, kind="matte"); bx(BRICK, (2.6, 2.4, 8.2), (5.25, 4.5, 9.2), (.02, -.02, 0), r=.1, fn=B, kind="matte", dens=1.1); bx(STONE, (3.4, 3.1, .7), (5.2, 4.55, 13.3), (.05, .06, .05), .12, seq(stone_fn(1.4, .7), snowtop(.6)), "matte"); quilt(3.8, 6.6, 3.2, 5.8, 13.66, .5, 3)
    bx(STONE, (5.4, 1.0, .5), (5.2, 2.2, 4.0), r=.1, fn=seq(stone_fn(1.5, 1), snowtop(.7)), kind="matte"); add(C(40, 30, 44), prism([(-1.15, 0), (1.15, 0), (1.15, 1.5), (.7, 2.2), (0, 2.45), (-.7, 2.2), (-1.15, 1.5)], .16, 0), (5.2, 2.36, .55), kind="matte", fn=lambda k: (k.over(C(196, 74, 40), sm(1.6, .1, k.L[:, 2] + .4 * noise(k.P, 1.5, 3)) * .9)))
    for a, b in (((4.2, 1.5, .55), (6.4, 2.2, .7)), ((6.3, 1.4, .55), (4.5, 2.1, .95))): clog(a, b, .26, CHAR, 7, 1, (5.2, 1.8, .6), 2.5)
    for i in range(6): G(chunk(.3 + .08 * (i % 3), i, 9, 0, .6), (4.3 + i * .36, 1.9 - .3 * (i % 2), .62), tag="Ember")
    add(IRON, lathe([(0, 0), (.55, .05), (.82, .5), (.78, .95), (.6, 1.1), (.66, 1.22), (.52, 1.22), (.5, .9), (0, .8)], 12), (7.0, 2.2, 4.25), kind="matte", fn=iron_fn, dens=.8)
    # железная кровать, стол, табурет, ведро
    def irn(k): iron_fn(k); k.over(RUST, sm(.1, .4, fbm(k.P, .9, 7)) * .7); k.over(SNOWB, sm(.8, .95, k.N[:, 2]) * .7)
    with fr((-5.6, 4.2, .3), (0, .05, .06)):
        for x in (-2.8, 2.8):
            for y in (-1.3, 1.3): rod((x, y, 0), (x, y, 3.0 if x < 0 else 2.3), .14, IRON, 7, irn)
            rod((x, -1.3, 2.7 if x < 0 else 2.0), (x, 1.3, 2.7 if x < 0 else 2.0), .12, IRON, 6, irn); [rod((x, y, .9), (x, y, 2.7 if x < 0 else 2.0), .07, IRON, 5, irn, .4) for y in (-.65, 0, .65)]
        bx(CHARL, (5.6, 2.6, .5), (0, 0, 1.15), (0, .02, 0), .16, lambda k: (k.over(C(170, 150, 140), sm(-.1, .1, noise(k.L, (.6, 3, 1), 4))), k.over(CHAR, sm(-.05, .3, fbm(k.P, .5, 5))), k.over(SNOWB, sm(.15, .22, fbm(k.P, .5, 9)) * (k.N[:, 2] > .4))), "felt")
    bx(CHARL, (3.6, 2.2, .3), (-4.6, -2.4, 1.6), (.06, -.22, .3), fn=scorch(-.5, 2.2), dens=1.0); [clog((-4.6 + x, -2.4 + y, 0), (-4.6 + x, -2.4 + y, 1.5 + x * .25), .2, CHAR, 6) for x, y in ((-1.4, -.9), (-1.2, .9), (1.3, -.6))]
    add(STEEL, lathe([(0, 0), (.6, 0), (.78, 1.4), (.7, 1.42), (.54, .15), (0, .15)], 12), (1.4, -2.6, .75), (PI2 * .86, 0, .7), kind="matte", fn=irn)
    for i in range(8): p = (q.uniform(-6, 4), q.uniform(-4, 5), .5); L = q.uniform(1.6, 3.6); a = q.uniform(0, 3); bx(CHAR if i % 2 else CHARL, (L, .7, .22), p, (q.uniform(-.1, .1), q.uniform(-.1, .1), a), .04, scorch(-4, .4), "matte", .7)
    for x, y, a, b, h, i in ((-11.6, 1, 2.0, 7, 1.5, 1), (-2, 9.2, 8, 2.2, 1.6, 2), (10.8, 3, 2.0, 5, 1.2, 3), (-7.4, -8.8, 3.6, 1.8, 1.1, 4), (8, -8.6, 3.4, 1.7, 1.0, 5), (-7.2, .4, 1.6, 2.4, .7, 6)): drift((x, y, -.1), a, b, h, i, 13, 4, -.9, .15)
    solid(-3, 7, 3.2, 14, 1.1, 6.4); solid(-9, 2.4, 4.4, 1.1, 11.4, 8.8); solid(-9, -5.4, 1.7, 1.1, 4.2, 3.4); solid(9, 3.6, 2.2, 1.1, 9, 4.4); solid(-6.6, -7, 1.7, 6.6, 1.1, 3.4); solid(7.2, -7, 1.7, 5.6, 1.1, 3.4); solid(5.2, 4.4, 2.6, 4.6, 4.0, 5.2); solid(5.2, 4.5, 9, 2.7, 2.5, 9); solid(-5.6, 4.2, .9, 5.8, 2.8, 1.6); solid(-4.6, -2.4, .9, 3.4, 2.2, 1.6)
    for x, y, h in ((-9, -7, 7.6), (9, 7, 6), (9, -7, 6), (-9, 7, 9.4)): solid(x, y, h / 2, 1.5, 1.5, h)

# ================================================================ подарки
def present(c, s, h, col, rib, a=0.0, pat=0, bow_=True):
    """подарок: коробка, крышка, лента крестом, бант; pat — 0 горошек, 1 полосы, 2 звёзды"""
    def f(k):
        x, y, z = k.L.T; sx, sy = np.abs(k.NL[:, 0]) > .6, np.abs(k.NL[:, 1]) > .6; m = np.minimum(np.where(sx, 9, np.abs(x)), np.where(sy, 9, np.abs(y))); u = np.where(sx, y, x)
        if pat == 1: t = ((u + z * .8) / (.24 * s)) % 1; k.over(lite(lite(k.col)), sm(.5, .46, np.abs(t - .5) * 2) * .75)
        else:
            d, g = dots(k, .24 * s, .052 * s if pat == 0 else .035 * s, 4, .0 if pat == 0 else .05 * s, .9); k.over(CREAM, sm(.03, -.03, d) * .85)
        k.shadow(sm(.16 * s, .11 * s, m) * .5); k.over(rib, sm(.12 * s, .105 * s, m)); k.over(lite(rib), line(m - .06 * s, .025 * s) * .6)
    M = Tm(c, (0, 0, a))
    with fr(M=M):
        bx(col, (s, s, h * .84), (0, 0, h * .42), r=.05 * s, fn=f, kind="candy", dens=1.1); bx(lite(col) * .5 + col * .5, (s * 1.09, s * 1.09, h * .2), (0, 0, h * .9), r=.045 * s, fn=f, kind="candy", dens=1.1)
        if bow_:
            B = lambda k: (k.shadow(sm(.4, .0, np.abs(k.L[:, 0]) / s) * .4), k.over(lite(rib), line((k.W[:, 1] * 3) % 1 - .5, .2) * .4))
            for e in (-1, 1): add(rib, tube([(0, 0, h), (e * s * .24, -.02 * s, h + s * .24), (e * s * .42, 0, h + s * .16), (e * s * .26, .02 * s, h + s * .02), (0, 0, h + .02 * s)], lambda t: s * (.045 + .05 * math.sin(PI * t)), 7, 3), kind="candy", fn=B, dens=.8); bar((e * s * .05, 0, h + s * .05), (e * s * .34, -s * .2, h + s * .02), s * .13, s * .03, rib, lambda k: None, .01, .7, "candy")
            add(rib, ball(s * .095, 9, 6), (0, 0, h + s * .07), kind="candy", dens=.7)
def GiftPile():
    item("GiftPile", 1024, note="Груда подарков"); RD, GR, BL, YE, PU, TE = C(214, 58, 62), C(56, 154, 100), C(66, 138, 214), C(250, 192, 70), C(146, 92, 204), C(60, 174, 176)
    present((-3.4, .8, -.1), 5, 4.6, RD, YE, .2, 0, False); present((2.8, 1.4, -.1), 5.6, 3.6, GR, CREAM, -.25, 1, False); present((-.2, -3.6, -.1), 3.2, 3, BL, CREAM, .5, 2); present((2.4, 1.2, 3.55), 3.4, 3, PU, YE, .35, 0); present((4.8, -3.2, -.1), 2.5, 2.3, YE, RD, -.5, 1); present((-4, .8, 4.55), 2.7, 2.4, C(244, 236, 226), RD, -.3, 0); present((-6.6, -2.8, -.1), 2.2, 2.6, TE, YE, .7, 2); present((6.8, 2.2, -.1), 2.6, 2.0, RD, CREAM, .3, 1)
    # мишка, барабан, леденцовая трость
    FURB = C(196, 134, 84)
    with fr((1.2, -5.4, .0), (0, 0, .15), 1.0):
        fz = lambda k: (furry(k) if callable(furry) else None)
        add(FURB, lathe([(0, 0), (.75, .05), (1.0, .7), (.85, 1.4), (.5, 1.8), (0, 1.9)], 14), kind="felt", fn=lambda k: k.over(CREAM, sm(.62, .5, np.hypot(k.L[:, 0], k.L[:, 2] - .8)) * (k.L[:, 1] < 0))); add(FURB, ball(.82, 14, 9), (0, -.05, 2.3), kind="felt", fn=lambda k: (k.over(CREAM, sm(.4, .33, np.hypot(k.L[:, 0], k.L[:, 2] + .22)) * (k.L[:, 1] < 0)), k.over(COAL, sm(.13, .09, np.hypot(np.abs(k.L[:, 0]) - .3, k.L[:, 2] - .12)) * (k.L[:, 1] < 0)), k.over(COAL, sm(.14, .1, np.hypot(k.L[:, 0] * .8, k.L[:, 2] + .08)) * (k.L[:, 1] < 0))), dens=1.4)
        for s in (-1, 1): add(FURB, ball(.3, 9, 6), (s * .58, 0, 2.98), kind="felt", dens=.8, fn=lambda k: k.over(C(236, 170, 150), sm(.2, .14, np.hypot(k.L[:, 0], k.L[:, 2])) * (k.L[:, 1] < 0))); add(FURB, tube([(s * .7, 0, 1.45), (s * 1.15, -.3, 1.1), (s * 1.2, -.7, .8)], .28, 8, 2), kind="felt", dens=.8); add(FURB, tube([(s * .5, -.3, .35), (s * .75, -1.2, .35)], .36, 8, 2), kind="felt", dens=.8); add(CREAM, ball(.28, 8, 5), (s * .76, -1.42, .36), scale=(1, .4, 1), kind="felt", dens=.7)
        add(RD, torus(.55, .16, 14, 6), (0, 0, 1.68), (PI2, 0, 0), kind="felt", fn=cloth(CREAM, .3, 0), dens=.8)
    def dr(k): z = k.L[:, 2]; a = k.W[:, 1] * 8; t = np.abs((a % 1) - .5) * 2; side = np.abs(k.NL[:, 2]) < .5; k.over(YE, side * line(z - .3 - t * 1.0, .12)); k.over(YE, line(z - .12, .24) * side); k.over(YE, line(z - 1.48, .24) * side); k.over(CREAM, (k.NL[:, 2] > .7) * 1.0)
    add(C(196, 52, 66), lathe([(0, 0), (1.3, 0), (1.34, .1), (1.34, 1.5), (1.26, 1.6), (0, 1.56)], 18), (-3.4, -4.2, .15), (.0, .0, .3), kind="candy", fn=dr, dens=1.1); rod((-4.2, -4.6, 1.8), (-2.4, -3.6, 1.86), .09, WOODL, 6, lambda k: None); rod((-4.1, -3.7, 1.78), (-2.6, -4.7, 1.84), .09, WOODL, 6, lambda k: None)
    add(CREAM, tube([(7.6, -1.0, -.2), (7.8, -.8, 3.4), (7.9, -.7, 5.0), (7.3, -.8, 6.1), (6.3, -1.0, 6.2), (5.8, -1.1, 5.4)], .36, 9, 4), kind="candy", fn=lambda k: k.over(RD, sm(.5, .44, np.abs(((k.W[:, 0] * .55 + k.W[:, 1]) % 1) - .5) * 2)))
    for c, r, h in (((-3.4, .2, 4.5), 1.4, .5), ((3.6, 2.8, 3.55), 1.5, .5), ((6.9, 2.5, 1.95), 1.0, .4)): puff(c, r, h, 11)
    foot([(-7.4, .8, 3.0, 1.2), (-4.8, 3.6, 4.2, 1.5), (3.2, 4.4, 4.8, 1.6), (8.4, -.6, 2.4, 1.1), (2.8, -4.4, 3.0, .7), (-1.8, -5.4, 2.6, .7)], 3)

ALL = {f.__name__: f for f in (IceSpireA, IceSpireB, IceSpireC, GlowCrystal, IceArch, IceGeode, CharStump, BurntCabin, GiftPile)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
