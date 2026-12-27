# Вещи ролей для лавки: девять шапок/ранец на аватар игрока и ключ в руку, рисованный стиль.
# Запуск: blender --background --factory-startup --python blender/paint_rolegear.py -- Models/RoleGearPainted [Модель,Модель]
# Перёд -Y (в Studio -Z, как лицо аватара), 1 единица = 1 stud. Точка опоры (0, 0, 0):
#   шапки — макушка лысой головы (HatAttachment), голова 1.2 x 1.2 x 1.2 вниз от неё; ранец — середина спины (BodyBackAttachment), растёт в +Y;
#   ключ — середина рукояти, длинная ось Y, губки в -Y, плоскость ключа YZ.
# Лепится в S раз крупнее и на LIFT выше пола (тени и кромки paintkit рассчитаны на крупное), build возвращает размер и место.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_campkit import *
S, LIFT = 5.0, 1.6; FRONT = -PI2
FUR, LEATHER, DARK, STEEL, WHT = C(250, 242, 228), C(150, 92, 58), C(56, 48, 62), C(186, 198, 220), C(250, 248, 246)

def gear(name, note, size=1024, **m): item(name, size, note=note, fit=1 / S, shift=(0, 0, -LIFT), **m)
def A(col, bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=1, kind="felt", fn=None, dens=1.0):
    """add в размерах stud; внутри fn: k.p точка в модели, k.l в куске — тоже в stud"""
    s = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    def g(k): k.p = k.P / S - np.float32([0, 0, LIFT]); k.l = k.L; fn(k)
    add(col, bm, V((loc[0], loc[1], loc[2] + LIFT)) * S, rot, tuple(q * S for q in s), kind=kind, fn=g if fn else None, dens=dens)

# ---------------------------------------------------------------- формы
class Dome:
    """купол шапки: радиус rx на высоте zc, верх zc + h; p — полнота (2 — эллипс, больше — квадратнее)"""
    def __init__(s, rx, h, zc, p=2.0): s.rx, s.h, s.zc, s.p = rx, h, zc, p
    def r(s, z): return s.rx * max(0, 1 - max(0, (z - s.zc) / s.h) ** s.p) ** (1 / s.p)
    def z(s, r): return s.zc + s.h * max(0, 1 - min(1, r / s.rx) ** s.p) ** (1 / s.p)
    def at(s, a, z, o=0): r = s.r(z) + o; return (r * math.cos(a), r * math.sin(a), z)
    def prof(s, z0, m=8, lip=.07):
        P = [(s.rx - lip, z0 + .1), (s.rx - lip, z0), (s.rx, z0)] if lip else [(s.rx, z0)]
        for i in range(m + 1): t = PI2 * i / m; P.append((s.rx * math.cos(t) ** (2 / s.p) if i < m else 0, s.zc + s.h * math.sin(t) ** (2 / s.p)))
        return P if abs(z0 - s.zc) > .02 else P[:-m - 1] + P[-m:]
    def lathe(s, z0, n=24, m=8, lip=.07): return lathe(s.prof(z0, m, lip), n)
    def arch(s, x, y0, y1, n=10, o=0.0):
        """дуга спереди назад на расстоянии x от середины"""
        return [(x, y0 + (y1 - y0) * (.5 - .5 * math.cos(PI * i / n)), s.z(math.hypot(x, y0 + (y1 - y0) * (.5 - .5 * math.cos(PI * i / n)))) + o) for i in range(n + 1)]

def grid(P, Q, nu, nv, W=lambda u, v: (u, v), back=True):
    """пластина: P(u, v) — лицо, Q(u, v) — изнанка (back=False — не строить, она прижата к куполу)"""
    bm = bmesh.new(); L = bm.loops.layers.float_vector.new("W"); F, B = ([[bm.verts.new(f(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)] for f in (P, Q))
    def face(q):
        f = bm.faces.new([x[0] for x in q])
        for l, x in zip(f.loops, q): l[L] = (*W(*x[1]), 0)
    for i in range(nu):
        for j in range(nv):
            c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; [face([(G_[a][b], (a / nu, b / nv)) for a, b in (c if G_ is F else c[::-1])]) for G_ in ((F, B) if back else (F,))]
    E = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    for (a, b), (c, d) in zip(E, E[1:] + E[:1]): face([(F[a][b], (a / nu, b / nv)), (B[a][b], (a / nu, b / nv)), (B[c][d], (c / nu, d / nv)), (F[c][d], (c / nu, d / nv))])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if not back: bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    return bm
def panel(ac, hw, z0, z1, r, th, nu=8, nv=6, top=lambda u: 0, bot=lambda u: 0, back=False):
    """выгнутая накладка вокруг головы: ac — середина (угол), hw(v) — полуширина, r(z) — радиус изнанки, th — толщина, края скруглены"""
    def f(o):
        def g(u, v):
            q = 2 * u - 1; a = ac + hw(v) * q; z = z0 + bot(u) + (z1 + top(u) - z0 - bot(u)) * v; e = (1 - .75 * abs(q) ** 5) * (1 - .75 * abs(2 * v - 1) ** 7); R = r(z) + (th * e if o else 0); return (R * math.cos(a), R * math.sin(a), z)
        return g
    return grid(f(1), f(0), nu, nv, back=back)
def visor(hw, r0, ext, z, droop, th=.06, nu=12, nv=3, side=.1, lift=0):
    """козырёк спереди"""
    def f(o):
        def g(u, v): q = 2 * u - 1; a = FRONT + hw * q; R = r0 + ext * v * (1 - abs(q) ** 2.6) ** .6 + .02 * v; return (R * math.cos(a), R * math.sin(a), z - droop * v * v - side * q * q * (.3 + .7 * v) + lift * v + (th * (1 - .5 * v ** 4) if o else 0))
        return g
    return grid(f(1), f(0), nu, nv)
def brim(r0, r1, z, th=.07, n=28, m=2):
    """поля кругом: r1(a) — край, z(a, t) — высота, t 0..1 от головы"""
    bm = bmesh.new(); L = bm.loops.layers.float_vector.new("W"); g = []; row = [(i / m, 1) for i in range(m + 1)] + [(1.02, .5)] + [(i / m, 0) for i in range(m, -1, -1)]
    for i in range(n): a = 2 * PI * i / n; g.append([bm.verts.new(((r0 + (r1(a) - r0) * t) * math.cos(a), (r0 + (r1(a) - r0) * t) * math.sin(a), z(a, min(t, 1)) + th * (o - .5))) for t, o in row])
    for i in range(n):
        for j in range(len(row) - 1):
            f = bm.faces.new((g[i][j], g[i][j + 1], g[(i + 1) % n][j + 1], g[(i + 1) % n][j]))
            for l, w in zip(f.loops, ((j, i), (j + 1, i), (j + 1, i + 1), (j, i + 1))): l[L] = (row[w[0]][0], w[1] / n, 0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def pillow(x, y, z, p=4.0, c=4):
    """набитый мешок: куб, раздутый до суперэллипсоида"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=c - 1, use_grid_fill=True)
    for v in bm.verts:
        q = V([math.sin(t * PI2 * .92) / math.sin(PI2 * .92) for t in v.co]); d = sum(abs(t) ** p for t in q) ** (1 / p); q = q / d; v.co = (q.x * x / 2, q.y * y / 2, q.z * z / 2)
    return bm
def plate(P, th, b=.03, pair=False):
    """пластина по контуру P [(y, z)], толщина по X, кромка снята"""
    n = len(P); ar = sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n)); P = P if ar > 0 else P[::-1]; I = []
    for i in range(n):
        a, o, c = V(P[i - 1]), V(P[i]), V(P[(i + 1) % n]); d1, d2 = (o - a).normalized(), (c - o).normalized(); m = V((-d1.y - d2.y, d1.x + d2.x)).normalized(); I.append(o + m * b / max(.5, m.dot(V((-d1.y, d1.x)))))
    bm = bmesh.new(); R = [[bm.verts.new((x, q[0], q[1])) for q in L] for x, L in ((-th / 2, I), (-th / 2 + b, P), (th / 2 - b, P), (th / 2, I))]
    for A_, B_ in zip(R, R[1:]): [bm.faces.new((A_[i], A_[(i + 1) % n], B_[(i + 1) % n], B_[i])) for i in range(n)]
    if pair: [bm.faces.new((L[i], L[i + 1], L[n - 2 - i], L[n - 1 - i]) if n - 2 - i > i + 1 else (L[i], L[i + 1], L[n - 1 - i])) for L in (R[0], R[3]) for i in range((n - 1) // 2)]       # контур симметричный
    else: bmesh.ops.triangulate(bm, faces=[bm.faces.new(R[0]), bm.faces.new(R[3])])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def ribbon(P, x, w, t, sub=2):
    """ремень шириной w (по X) вдоль пути P [(y, z)]"""
    Q = smooth_path([(0, *q) for q in P], sub); n = len(Q); N = []
    for i in range(n): d = Q[min(i + 1, n - 1)] - Q[max(i - 1, 0)]; N.append(V((0, -d.z, d.y)).normalized())
    f = lambda o: (lambda u, v: Q[round(v * (n - 1))] + N[round(v * (n - 1))] * (t * o) + V((x + w * (u - .5), 0, 0))); return grid(f(1), f(0), 1, n - 1)
def cube(x, y, z): bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(x, y, z), verts=bm.verts); return bm
def T(pts, r, n=8, sub=3): return tube(pts, r, n, sub)
def wool(bm, k, seed=1):
    """кудлатость: вершины внутрь-наружу"""
    q = random.Random(seed); c = sum((v.co for v in bm.verts), V()) / len(bm.verts)
    for v in bm.verts: v.co += (v.co - c).normalized() * q.uniform(-k, k)
    return bm

# ---------------------------------------------------------------- рисунок
def fur_fn(dark=None, f=1.5, down=True):
    """мех: пряди, вытянутые вниз"""
    def g(k):
        w = np.float32([1, 1, .38 if down else 1]); n = noise(k.P * w, f * 1.6, 4); m = noise(k.P * w, f * 3.4, 9); k.shadow(sm(.05, .65, n) * .5); k.glow(sm(-.05, -.6, n) * .55); k.shadow(sm(.25, .7, m) * .3); k.glow(sm(-.25, -.7, m) * .35)
        if dark is not None: k.over(dark, sm(.1, .6, fbm(k.P * w, f * .7, 2)) * .5)
    return g
def sherpa(k): d, h = dots(k, .7, .42, 5, 0, 1, surf=k.P); k.over(C(214, 190, 172), sm(-.12, .1, d) * .75); k.over(WHITE, sm(-.1, -.26, d) * .8)
_RT = np.array(Euler((.7, .5, .3)).to_matrix(), np.float32)
def tuft(k): p = k.P @ _RT; n, m = fbm(p, 1.3, 3), noise(p, 3.1, 6); k.over(C(206, 206, 224), sm(-.1, .5, n) * .55); k.over(C(190, 190, 214), sm(.2, .7, m) * .35); k.over(WHITE, sm(0, -.4, n) * .9)
def knit(N, h, colour=None):
    """вязка косичками; colour(ряд, столбик) -> где кремовая нитка"""
    def g(k):
        u = k.W[:, 1] * N; c = np.floor(u); t = np.abs(2 * (u - c) - 1); v = k.W[:, 0] / h + .6 * t; r = np.floor(v); q = v - r
        if colour: k.over(FUR, colour(r, c) * 1.0)
        k.shadow(sm(.3, .04, q) * .6); k.shadow(sm(.72, 1, t) * .55); k.glow(sm(.35, .6, q) * sm(1, .75, q) * sm(.9, .4, t) * .55)
    return g
def ribs(n, a=.5):
    def g(k): t = np.abs(2 * ((k.W[:, 1] * n) % 1) - 1); k.shadow(sm(.55, 1, t) * a); k.glow(sm(.45, 0, t) * a * .8)
    return g
def scuffs(k): n = fbm(k.P, .7, 3); k.shadow(sm(.05, .7, n) * .35); k.glow(sm(-.1, -.7, n) * .35)
def star_d(x, y, r):
    """пятиконечная звезда: < 0 внутри"""
    a = (np.arctan2(x, y) / (2 * PI) * 5 + .5) % 1 - .5; a = np.abs(a) * 2 * PI / 5; q = np.hypot(x, y); px, py = q * np.sin(a), q * np.cos(a); ri = r * .46; ax, ay = 0, r; bx_, by = ri * math.sin(PI / 5), ri * math.cos(PI / 5); L = math.hypot(bx_ - ax, by - ay); return ((px - ax) * (ay - by) + (py - ay) * (bx_ - ax)) / L
def flame_d(x, y, r):
    """язык пламени высотой 2r: < 0 внутри"""
    t = np.clip(y / r * .5 + .5, 0, 1); w = 1.25 * r * np.sqrt(t + .02) * (1 - t) ** .85; return np.where(np.abs(y) > r, .2, np.abs(x - .16 * r * np.sin(t * 5.2 + .4) * t) - w)

# ---------------------------------------------------------------- шапки
def GearRider():
    gear("GearRider", "Каюр: вязаная шапка с помпоном", smooth=80); d = Dome(.77, .98, -.24, 2.1); bm = d.lathe(-.32, 24, 9, 0)
    zig = lambda r, c: ((r == 4 + np.abs((c % 4) - 2)) | (r == 9))
    A(RED, bm, fn=knit(24, .125, zig), dens=1.2)
    A(FUR, lathe([(.72, -.33), (.73, -.45), (.83, -.48), (.92, -.4), (.94, -.26), (.91, -.12), (.82, -.05), (.74, -.07)], 24), fn=ribs(24, .55), kind="cream", dens=1.1)
    A(FUR, wool(ball(.38, 14, 9), .04, 4), (0, 0, .94), fn=tuft)

def GearMechanic():
    gear("GearMechanic", "Механик: каска с фонариком"); Y = C(252, 178, 44); d = Dome(.80, .80, -.34, 2.3)
    def body(k): scuffs(k); k.over(DARK, line(k.p[:, 2] + .17, .075)); k.over(ORANGE, line(k.p[:, 2] + .17, .115) * (1 - line(k.p[:, 2] + .17, .085)) * .9)
    A(Y, d.lathe(-.36, 26, 8, .08), kind="candy", fn=body)
    for x, r in ((0, .1), (-.3, .065), (.3, .065)): y = math.sqrt(d.r(-.05) ** 2 - x * x); A(Y, T(d.arch(x, -y, y, 8, -.035 if x else -.03), r, 6, 1), kind="candy", dens=.8)
    A(Y, brim(.76, lambda a: .95 + .27 * max(0, -math.sin(a)) ** 3, lambda a, t: -.35 - .07 * t * t, .075, 28), kind="candy", fn=scuffs)
    A(DARK, rbox(.34, .2, .3, .05), (0, -.76, -.05), kind="candy", dens=.8)
    A(STEEL, lathe([(0, 0), (.17, 0), (.19, .06), (.23, .22), (.245, .28), (.21, .3), (.19, .255), (0, .25)], 16), (0, -.8, -.03), (PI2, 0, 0), kind="candy", fn=lambda k: (k.over(C(255, 236, 150), sm(.2, .185, np.hypot(k.l[:, 0], k.l[:, 1])) * (k.l[:, 2] > .2)), k.over(WHITE, sm(.1, .05, np.hypot(k.l[:, 0], k.l[:, 1])) * (k.l[:, 2] > .2)), k.over(GOLD, (k.l[:, 2] > .2) * line(np.hypot(k.l[:, 0], k.l[:, 1]) - .225, .03))), dens=1.2)

def GearLumberjack():
    gear("GearLumberjack", "Лесоруб: клетчатая ушанка"); d = Dome(.79, .84, -.34, 2.4); BL = C(48, 36, 48)
    def chk(a, b): k_ = lambda q: ((q % 1) < .5) * 1.0; return k_(a), k_(b)
    def paintp(k, a, b):
        p, q = chk(a, b); k.over(BL, np.where(p + q > 1.5, .97, np.where(p + q > .5, .58, 0))); s = noise(np.stack([k.P[:, 0] + k.P[:, 2], k.P[:, 1] - k.P[:, 2], k.P[:, 2]], 1), 2.6, 3); k.shadow(sm(.2, .7, s) * .2); k.glow(sm(-.2, -.7, s) * .15)
    crown = lambda k: paintp(k, np.arctan2(k.p[:, 1], k.p[:, 0]) / (2 * PI) * 12 + .25 + 20, k.W[:, 0] / .36 + .1)
    A(RED, d.lathe(-.42, 24, 7, .07), fn=crown, dens=1.1)
    A(RED, visor(.95, .74, .36, -.37, .06, .07, 10, 2, .06), fn=lambda k: paintp(k, k.p[:, 0] / .36 + .25 + 20, k.p[:, 1] / .36 + 20), dens=1.1)
    R = lambda z: d.r(z) - .01; edge = sherpa
    A(FUR, panel(FRONT, lambda v: .72 - .1 * v, -.36, .12, R, .13, 8, 5, lambda u: .06 * (1 - (2 * u - 1) ** 2)), kind="cream", fn=edge)
    A(FUR, panel(PI2, lambda v: .8 - .05 * v, -.5, .0, R, .11, 8, 4), kind="cream", fn=edge, dens=.9)
    for s in (-1, 1):
        a = 0 if s > 0 else PI; A(FUR, panel(a, lambda v: .8 * (1 - .55 * v ** 2.2), -.5, .36, R, .15, 7, 5), kind="cream", fn=edge)
        A(LEATHER, T([d.at(a, z, o) for z, o in ((.2, .1), (.33, .1), (.42, .03))] + [(s * .2, 0, d.z(.2) + .03), (s * .03, 0, .55)], .035, 5, 1), kind="matte", dens=.8)
        A(LEATHER, T([(s * .02, 0, .56), (s * .16, -.05, .68), (s * .3, -.09, .66), (s * .28, -.09, .55), (s * .02, -.02, .55)], .038, 5, 2), kind="matte", dens=.8); A(LEATHER, T([(s * .02, -.03, .56), (s * .12, -.2, .55), (s * .17, -.36, .47)], .036, 5, 2), kind="matte", dens=.8)
    A(LEATHER, ball(.075, 6, 4), (0, -.03, .57), kind="matte", dens=.8)

def GearCook():
    gear("GearCook", "Повар: колпак", smooth=80); wob = lambda u, i: 1 + (0, 0, 0, 0, .015, .06, .075, .07, .055, .03, 0)[min(i, 10)] * math.cos(u * 2 * PI * 8)
    def f(k): z = k.p[:, 2]; t = np.abs(2 * ((k.W[:, 1] * 8) % 1) - 1); m = sm(.02, .16, z); k.shadow(sm(.62, 1, t) * m * .42); k.glow(sm(.5, .0, t) * m * .5); k.shadow(line(z - .02, .045) * .5); k.over(RED, line(z + .38, .055)); q = np.abs(2 * ((k.W[:, 1] * 16) % 1) - 1); k.shadow(sm(.7, 1, q) * sm(.02, .1, z) * sm(.45, .15, z) * .4)
    A(WHT, lathe([(.7, -.36), (.7, -.47), (.8, -.47), (.8, .0), (.84, .1), (1.02, .34), (1.1, .6), (1.06, .84), (.88, 1.06), (.52, 1.2), (0, 1.22)], 32, wob), kind="cream", fn=f, dens=1.0)
    bm = lathe([(0, 0), (.09, 0), (.09, .03), (.055, .055), (0, .05)], 10); A(GOLD, bm, (.0, -.79, -.2), (PI2, 0, 0), kind="candy", dens=.8)

def GearHunter():
    gear("GearHunter", "Охотник: меховая ушанка"); d = Dome(.79, .82, -.34, 2.3); F = C(150, 94, 60); DK = C(92, 54, 46); SU = C(196, 138, 86); R = lambda z: d.r(z) - .01; fz = fur_fn(DK, 1.1)
    def crown(k): scuffs(k); a = np.arctan2(k.p[:, 1], k.p[:, 0]) / (2 * PI) * 4 + .5; t = np.abs((a % 1) - .5) * 2 * PI / 4 * np.hypot(k.p[:, 0], k.p[:, 1]); k.over(DK, sm(.022, .008, t) * .8); k.over(FUR, line(t - .055, .014) * (((k.W[:, 0] / .09) % 1) < .6) * .8)
    A(SU, d.lathe(-.42, 24, 8, .07), fn=crown); jag = lambda s: (lambda u: .035 * math.sin(u * 17 + s))
    A(F, panel(FRONT, lambda v: .78 - .1 * v, -.4, .16, R, .19, 10, 5, lambda u: .1 * (1 - (2 * u - 1) ** 2) + .03 * math.sin(u * 19)), kind="cream", fn=fz, dens=1.1)
    A(F, panel(PI2, lambda v: .85, -.72, -.08, R, .17, 9, 5, jag(1), jag(2)), kind="cream", fn=fz)
    for s in (-1, 1):
        a = 0 if s > 0 else PI; A(F, panel(a, lambda v: .62 + .2 * v if v > .25 else .5 + .68 * v, -1.16, .06, lambda z: R(z) + .04 * sm(-.6, -1.1, np.float32(z)), .2, 7, 6, jag(3), lambda u: .13 * (2 * u - 1) ** 2, True), kind="cream", fn=fz, dens=1.1)
    A(GOLD, lathe([(0, 0), (.1, 0), (.1, .025), (.06, .05), (0, .045)], 12), (0, -.95, -.1), (PI2, 0, 0), kind="candy", dens=.9)

def GearFirekeeper():
    gear("GearFirekeeper", "Хранитель огня: пожарный шлем"); d = Dome(.80, .86, -.34, 2.1); RD = C(214, 48, 46)
    A(RD, d.lathe(-.36, 26, 8, .08), kind="candy", fn=lambda k: (scuffs(k), k.over(DARK, line(k.p[:, 2] + .24, .075)), k.over(GOLD, line(k.p[:, 2] + .24, .11) * (1 - line(k.p[:, 2] + .24, .08)))))
    back = lambda a: max(0, math.sin(a)) ** 2; A(RD, brim(.76, lambda a: 1.0 + .3 * back(a) + .04 * max(0, -math.sin(a)), lambda a, t: -.36 - .06 * t - .16 * back(a) * t * t, .075, 28), kind="candy", fn=lambda k: (scuffs(k), k.over(GOLD, sm(.86, .93, k.W[:, 0]) * .95)))
    A(RD, T(d.arch(0, -.77, .77, 10, .005), .085, 6, 1), kind="candy", fn=lambda k: k.over(GOLD, sm(.045, .06, k.p[:, 2] - np.float32(d.zc) - d.h * np.sqrt(np.clip(1 - (k.p[:, 1] / d.rx) ** 2, 0, 1)))), dens=.9)
    for i in range(6):
        a = (i % 3 - 1) * .85 + (0 if i < 3 else PI); P = [d.at(a, z, -.012) for z in (-.14, .05, .24, .38, .47)]; A(RD, T(P, .045, 5, 1), kind="candy", dens=.7)
    SH = [(-.24, .3), (-.13, .36), (0, .44), (.13, .36), (.24, .3), (.27, .08), (.22, -.12), (.12, -.25), (0, -.32), (-.12, -.25), (-.22, -.12), (-.27, .08)]
    def badge(k):
        x, y = k.l[:, 1], k.l[:, 2]; r = np.max(np.stack([np.abs(x) / .27, np.abs(y - .05) / .37]), 0); k.shadow(sm(.3, .9, fbm(k.P, .9, 3)) * .3); f = flame_d(x, y - .05, .25); k.over(C(150, 78, 40), sm(.035, .02, f)); k.over(C(232, 62, 40), sm(.008, -.008, f)); g_ = flame_d(x, y + .02, .165); k.over(C(255, 150, 48), sm(.008, -.008, g_)); g_ = flame_d(x, y + .08, .095); k.over(C(255, 232, 130), sm(.008, -.008, g_))
    A(GOLD, plate(SH, .1, .03), (0, -.8, .08), (Euler((-.42, 0, 0)).to_matrix() @ Euler((0, 0, -PI2)).to_matrix()).to_euler(), kind="candy", fn=badge, dens=1.6)

def GearScout():
    gear("GearScout", "Разведчик: лётный шлем с очками"); d = Dome(.77, .78, -.36, 2.3); L_ = C(158, 94, 56); R = lambda z: d.r(z) - .01
    def crown(k): scuffs(k); t = np.abs(k.p[:, 0]); s = np.abs(t - .17); k.over(DARK, sm(.02, .008, s) * .7 * (k.p[:, 2] > -.1)); k.over(FUR, line(s - .045, .013) * (((k.p[:, 1] - k.p[:, 2] * np.sign(k.p[:, 1])) / .09 + 40) % 1 < .6) * .85 * (k.p[:, 2] > -.1))
    A(L_, d.lathe(-.44, 22, 7, .07), kind="matte", fn=crown)
    A(L_, panel(PI2, lambda v: .95, -.78, -.3, R, .07, 9, 3), kind="matte", fn=scuffs, dens=.8)
    for s in (-1, 1):
        a = 0 if s > 0 else PI; A(L_, panel(a, lambda v: .34 + .38 * min(1, v * 1.6) ** .7, -1.12, -.22, R, .1, 7, 5), kind="matte", fn=lambda k: (scuffs(k), k.over(FUR, line(np.minimum(np.minimum(k.W[:, 0], 1 - k.W[:, 0]) * 1.1, k.W[:, 1] * .9) - .1, .016) * ((((k.p[:, 1] + k.p[:, 2]) / .09 + 40) % 1) < .6) * .85)))
        A(DARK, lathe([(0, 0), (.15, 0), (.16, .03), (.12, .07), (0, .075)], 10), (s * .85, 0, -.62), (0, s * PI2, 0), kind="matte", fn=lambda k: k.over(GOLD, sm(.075, .06, np.hypot(k.l[:, 0], k.l[:, 1])) * (k.l[:, 2] > .03)), dens=.8)
        A(L_ * .6, cube(.05, .3, .1), (s * .845, -.02, -.92), kind="matte", dens=.8); A(GOLD, cube(.06, .12, .15), (s * .85, -.05, -.92), kind="candy", dens=.8)
    A(FUR, T([(.62, -.3, -.54), (.53, -.57, -.47), (.27, -.75, -.38), (0, -.79, -.36), (-.27, -.75, -.38), (-.53, -.57, -.47), (-.62, -.3, -.54)], 0.08, 6, 2), kind="cream", fn=sherpa)
    A(DARK, grid(lambda u, v: ((d.r(-.1) + .035) * math.cos(FRONT + .4 + (2 * PI - .8) * u), (d.r(-.1) + .035) * math.sin(FRONT + .4 + (2 * PI - .8) * u), -.18 + .16 * v), lambda u, v: ((d.r(-.1) - .05) * math.cos(FRONT + .4 + (2 * PI - .8) * u), (d.r(-.1) - .05) * math.sin(FRONT + .4 + (2 * PI - .8) * u), -.18 + .16 * v), 18, 1, back=False), kind="matte", fn=lambda k: k.over(RED, line(k.p[:, 2] + .1, .035) * .9), dens=.7)
    def lens(k): r = np.hypot(k.l[:, 0], k.l[:, 1]); q = (k.l[:, 2] > .1) * sm(.235, .22, r); k.over(C(92, 186, 236), q); k.over(C(40, 104, 178), q * sm(.1, -.2, k.p[:, 2] + .06) * .8); w = k.p[:, 0] - np.sign(k.p[:, 0]) * .3 + (k.p[:, 2] + .05) * .8; k.over(WHITE, q * np.maximum(line(w + .05, .07), line(w - .06, .028)) * .85); k.over(DARK, (k.l[:, 2] > .1) * line(r - .235, .02) * .8)
    for s in (-1, 1): A(GOLD, lathe([(.29, -.05), (.3, .11), (.27, .165), (.235, .16), (.225, .13), (0, .15)], 14), (s * .3, -.74, -.05), (PI2 - .12, 0, s * .26), kind="candy", fn=lens, dens=1.2)
    A(DARK, rbox(.16, .12, .12, .03), (0, -.86, -.05), kind="matte", dens=.8)

def GearStuntman():
    gear("GearStuntman", "Каскадёр: открытый шлем"); BLU = C(40, 96, 196); RX, RZ, ZC, p = .86, .92, -.4, 2.5; n, m = 32, 10
    def zb(a): t = abs(((a - FRONT + PI) % (2 * PI)) - PI); return -.3 - .66 * float(sm(.72, 1.02, np.float32(t)))                    # край: лоб высоко, щёки и затылок низко
    def pt(a, z, o=0): r = (RX + o) * max(0, 1 - (abs(z - ZC) / (RZ if z > ZC else 1.05)) ** p) ** (1 / p); return V((r * math.cos(a), r * math.sin(a), z))
    AN = [FRONT + PI * (2 * i / n - 1) for i in range(n)]; bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); top = bm.verts.new((0, 0, ZC + RZ)); g = []
    for a in AN:
        row = []; z0 = zb(a)
        for j in range(1, m + 1):
            t = j / m; zt = ZC + RZ; z = zt - (zt - z0) * (.55 * (1 - math.cos(t * PI2)) + .45 * t * t); row.append(bm.verts.new(pt(a, z)))
        q = pt(a, z0); k_ = 1 - .09 / max(.1, math.hypot(q.x, q.y)); row.append(bm.verts.new((q.x * k_, q.y * k_, z0))); row.append(bm.verts.new((q.x * k_, q.y * k_, z0 + .1))); g.append(row)
    for i in range(n):
        A_, B_ = g[i], g[(i + 1) % n]; bm.faces.new((top, A_[0], B_[0])); [bm.faces.new((A_[j], A_[j + 1], B_[j + 1], B_[j])) for j in range(len(A_) - 1)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.dot(f.calc_center_median() - V((0, 0, -.4))) for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    def f(k):
        x, y, z = k.p.T; a = np.abs(x); k.shadow(sm(.2, .8, fbm(k.P, .5, 3)) * .12); k.over(RED, sm(.012, -.012, a - .19)); k.over(BLU, sm(.012, -.012, np.abs(a - .29) - .055)); k.over(WHT, sm(.01, -.006, star_d(x, z - .13, .165)) * (y < -.4)); side = np.abs(k.NL[:, 0]) > .35; s = star_d(y - .06, z + .28, .3); k.over(BLU, sm(.045, .03, s) * side); k.over(WHT, sm(.012, -.002, s) * side); k.over(RED, sm(-.022, -.036, s) * side)
    A(WHT, bm, kind="candy", fn=f, dens=1.2); E = [pt(a, zb(a), -.02) for a in [FRONT + PI + 2 * PI * i / 36 for i in range(37)]]; A(DARK, T(E, .05, 6, 1), kind="matte", dens=.7)
    A(BLU, visor(.82, .8, .32, -.27, .03, .07, 12, 3, .08, .02), kind="candy", fn=lambda k: (scuffs(k), k.over(WHT, sm(.012, -.012, np.abs(np.abs(k.p[:, 0]) - .21) - .025)), k.over(RED, sm(.012, -.012, np.abs(k.p[:, 0]) - .19))))
    for s in (-1, 1): A(STEEL, lathe([(0, 0), (.07, 0), (.07, .03), (.04, .05), (0, .05)], 8), (s * .6, -.6, -.2), (PI2, 0, s * .8), kind="candy", dens=.8)

# ---------------------------------------------------------------- ранец и ключ
def GearScavenger():
    gear("GearScavenger", "Собиратель: набитый ранец"); CN = C(122, 138, 82); TAN = C(214, 170, 108); BR = C(128, 76, 50)
    wk = lambda k: (cloth()(k), k.shadow(sm(.15, .6, noise(k.P * np.float32([1, 1, .5]), .9, 6)) * .2))
    A(CN, pillow(1.7, .88, 1.62, 5, 4), (0, .42, -.16), fn=lambda k: (wk(k), k.over(BR, sm(-.6, -.62, k.p[:, 2] + .03 * noise(k.P, .8, 2))), k.over(FUR, line(k.p[:, 2] + .56, .014) * (((k.p[:, 0] + k.p[:, 1]) / .09 + 40) % 1 < .6) * .8)))
    A(BR, pillow(1.8, 1.0, .46, 4, 3), (0, .45, .56), fn=lambda k: (scuffs(k), k.over(TAN, line(k.p[:, 2] - .44, .016) * (((k.p[:, 0] + k.p[:, 1]) / .09 + 40) % 1 < .6) * .9)), kind="matte")
    A(TAN, pillow(.86, .36, .74, 4, 3), (0, .88, -.44), fn=wk); A(BR, pillow(.92, .3, .26, 4, 3), (0, .93, -.14), kind="matte", fn=scuffs, dens=.9); A(GOLD, rbox(.12, .05, .14, .02), (0, 1.08, -.2), kind="candy", dens=.8)
    for s in (-1, 1): A(TAN, rbox(.13, .06, .62, .02), (s * .56, .86, .22), (.07, 0, 0), kind="matte", dens=.8); A(GOLD, rbox(.19, .06, .15, .02), (s * .56, .9, .12), kind="candy", dens=.8)
    # скатка: полосатое одеяло, на торцах спираль
    def roll(k):
        r = np.hypot(k.l[:, 0], k.l[:, 1]); z = k.l[:, 2]; end = np.abs(k.NL[:, 2]) > .7; a = np.arctan2(k.l[:, 1], k.l[:, 0]) / (2 * PI); cloth()(k); [k.over(c, (np.abs(np.abs(z) - q) < w) * ~end * 1.0) for c, q, w in ((FUR, .95, .055), (GOLD, .82, .035), (FUR, .2, .04))]; k.over(FUR, end * line((r / .085 - a) % 1 - .5, .2))
    A(BLUE, lathe([(0, -1.12), (.29, -1.12), (.35, -1.07), (.35, 1.07), (.29, 1.12), (0, 1.12)], 16), (0, .42, 1.06), (0, PI2, 0), fn=roll, dens=1.1); [A(BR, torus(.35, .045, 14, 4), (s * .52, .42, 1.06), (0, 0, PI2), kind="matte", dens=.8) for s in (-1, 1)]
    # боковой карман с термосом и фонарь; сковорода с другой стороны
    A(TAN, pillow(.32, .56, .6, 4, 3), (-.94, .42, -.5), fn=wk, dens=.9); A(RED, lathe([(0, 0), (.15, 0), (.16, .04), (.16, .44), (.11, .52), (.11, .62), (0, .63)], 10), (-.95, .42, -.34), kind="candy", fn=lambda k: k.over(FUR, np.maximum(sm(.5, .52, k.l[:, 2]), line(k.l[:, 2] - .36, .05))), dens=.8)
    x, y, z = 1.03, .34, -.42; ir = C(92, 92, 116); A(ir, T([(.8, y, .16), (.98, y, .15), (x, y, .02), (x, y, z + .3)], .03, 5, 2), kind="matte", dens=.7)
    A(ir, lathe([(0, -.26), (.17, -.26), (.18, -.2), (.13, -.17), (.13, .15), (.18, .17), (.09, .28), (0, .3)], 10), (x, y, z), kind="matte", fn=lambda k: (k.over(C(255, 214, 110), (np.abs(k.l[:, 2]) < .155) * 1.0), k.over(C(255, 246, 200), sm(.12, .03, np.abs(k.l[:, 2])) * .7), k.over(ir, (np.abs(k.l[:, 2]) < .155) * line((k.W[:, 1] * 5) % 1 - .5, .16))), dens=1.1)

def GearScavengerStraps():
    """необязательные лямки к ранцу: та же точка опоры, туловище 2 x 1.6 x 1"""
    gear("GearScavengerStraps", "Лямки ранца на обычное туловище", 512)
    for s in (-1, 1): A(C(150, 92, 58), ribbon([(.1, .5), (.04, .78), (-.16, .88), (-.5, .885), (-.86, .87), (-1.05, .72), (-1.07, .3), (-1.065, -.2), (-1.04, -.5), (-.94, -.66)], s * .6, .24, -.07), kind="matte", fn=lambda k: (scuffs(k), k.over(FUR, line(np.abs(k.W[:, 0] - .5) - .34, .05) * (((k.W[:, 1] * 26) % 1) < .6) * .85)), dens=1); A(GOLD, rbox(.32, .07, .18, .03), (s * .6, -1.1, .22), kind="candy")


def GearWrench():
    """длина 2.2 по Y: губки в -Y, рукоять до +.85"""
    gear("GearWrench", "Механик: разводной ключ", smooth=30); ST = C(196, 206, 226)
    A(RED, plate([(-.62, -.14), (-.4, -.125), (-.1, -.12), (.2, -.135), (.45, -.165)] + [(.66 + .19 * math.cos(t), .19 * math.sin(t)) for t in [-1.9 + 3.8 * i / 12 for i in range(13)]] + [(.45, .165), (.2, .135), (-.1, .12), (-.4, .125), (-.62, .14)], .26, .06, True), kind="candy", fn=lambda k: (k.over(DARK, sm(.065, .055, np.hypot(k.p[:, 1] - .66, k.p[:, 2])) * (np.abs(k.NL[:, 0]) > .5)), k.over(STEEL, line(np.hypot(k.p[:, 1] - .66, k.p[:, 2]) - .08, .025) * (np.abs(k.NL[:, 0]) > .5)), k.over(FUR, (np.abs(k.p[:, 1] - np.float32(.4)) < .03) * 1.0), k.over(FUR, (np.abs(k.p[:, 1] + np.float32(.45)) < .03) * 1.0)), dens=1.2)
    H = [(-.55, -.13), (-.55, .13), (-.7, .24), (-.84, .4), (-.98, .47), (-1.34, .47), (-1.36, .4), (-1.3, .2), (-1.02, .14), (-.98, .08), (-.98, -.3), (-.9, -.42), (-.78, -.4), (-.68, -.24)]
    met = scuffs; A(ST, plate(H, .32, .045), kind="candy", fn=met, dens=1.2)
    A(ST * .82, plate([(-.92, -.02), (-1.02, -.02), (-1.08, -.1), (-1.32, -.14), (-1.36, -.24), (-1.33, -.42), (-1.2, -.5), (-.92, -.5)], .24, .04), kind="candy", fn=met, dens=1.1)
    A(GOLD, lathe([(0, -.16), (.1, -.16), (.115, -.13), (.115, .13), (.1, .16), (0, .16)], 12), (0, -.8, -.12), scale=(1.75, .95, 1), kind="candy", fn=lambda k: k.over(C(130, 74, 40), line((k.l[:, 2] / .075 + k.W[:, 1] + 20) % 1 - .5, .2) * .8), dens=1.1)

ALL = {f.__name__: f for f in (GearRider, GearMechanic, GearLumberjack, GearScavenger, GearScavengerStraps, GearCook, GearHunter, GearFirekeeper, GearScout, GearStuntman, GearWrench)}
if __name__ == "__main__": run(ALL)
