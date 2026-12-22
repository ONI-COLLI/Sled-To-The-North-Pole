# Особые места по пути (раздел Landmarks) на наборе hq.py.  Запуск: sh blender/fast_build.sh Landmarks blender/hq_landmarks.py 4
# 1 единица = 1 stud, (0, 0, 0) — ось дороги, дорога вдоль Y, сани едут к -Y. Полоса |x| <= 38 свободна, место стоит при x > 38.
# В Roblox X зеркален: точка (x, y, z) здесь = (-x, z, y) там. На координаты и имена (Generator, Beacon, Window, Ember, TraderCounter,
# Crystal, BulbRed) опирается src/ServerStorage/LandmarkGen.luau.
# Столкновения: детальные меши сквозные, ходят и бьются о простые блоки из solid(); они пишутся в Models/Landmarks/collide.json,
# в Studio из них делаются невидимые детали. Своим мешем сталкиваются только роли из MESH_SOLID.
import os, sys, math, random, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hq_lobby as lob                                    # помощники: доски, крыша, фонарь, полушубок, бочка
import hq
from hq import *
from hq_lobby import board, post, cap, stamp, lamp, snowflake, roof, gable_end, rot_x, coat, barrel, ITEMS, IGRAIN
import kit
MODELS.clear(); GRAIN.clear(); TARGET.clear(); NOTES.clear(); hq._COUNT.clear(); lob.R_.seed(5)
V = Vector; PI = math.pi; R = math.radians
PALETTE.update({
    "Beacon": ((255, 60, 60), "Neon"), "Generator": ((226, 142, 34), "Metal"), "WallRed": ((166, 52, 44), "Wood"),
    "Trim": ((238, 236, 228), "SmoothPlastic"), "Drum": ((44, 104, 158), "Metal"), "Map": ((226, 208, 160), "Fabric"),
    "Blanket": ((52, 92, 140), "Fabric"), "Balloon": ((240, 236, 226), "SmoothPlastic"), "Hill": ((246, 250, 255), "Snow"),
    "Hide": ((176, 138, 98), "Fabric"), "HideDark": ((112, 78, 54), "Fabric"), "TraderCounter": ((150, 98, 60), "Wood"),
    "FishSilver": ((176, 186, 198), "SmoothPlastic"), "HullRed": ((168, 38, 34), "Metal"), "HullDark": ((36, 38, 46), "Metal"),
    "Deck": ((140, 98, 62), "Wood"), "DenDark": ((18, 20, 28), "SmoothPlastic"), "IceArch": ((168, 214, 240), "Ice"),
    "IceDeep": ((104, 170, 214), "Ice"), "ArchSnow": ((246, 250, 255), "Snow"), "Olive": ((86, 104, 62), "Metal"), "Rib": ((96, 44, 38), "Metal")})
EMISSIVE.add("Beacon")
hq.WOODS = tuple(hq.WOODS) + ("WallRed", "Deck", "TraderCounter")
for k in ("WallRed", "Deck", "TraderCounter"): TEXMAP.pop(k, None)
rnd = random.Random(12)
MESH_SOLID = {}                                           # модель -> {роль: способ столкновения в Studio}
SOLID = {}

# ---------------------------------------------------------------- помощники
def solid(m, mat, size, loc, rot=(0, 0, 0)):
    """невидимый блок столкновений; mat — материал Roblox (по нему звучат шаги)"""
    T = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0))); q = Euler(rot).to_matrix() if not isinstance(rot, Matrix) else rot
    S = T @ q @ Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0)))       # местные оси блока в Studio: (x, z, y) здесь
    if S.determinant() < 0: S.col[0] = -S.col[0]
    c = T @ V(loc)
    SOLID.setdefault(m, []).append({"m": mat, "s": [round(size[0], 3), round(size[2], 3), round(size[1], 3)],
        "p": [round(v, 3) for v in c], "r": [round(S[i][j], 5) for i in range(3) for j in range(3)]})
def solid_ab(m, mat, a, b, w, t, up=(0, 0, 1)):
    """блок столкновений от a до b, как board"""
    a, b = V(a), V(b); x = (b - a).normalized(); z = V(up); z = (z - x * z.dot(x)).normalized(); y = z.cross(x)
    solid(m, mat, ((b - a).length, w, t), (a + b) / 2, Matrix((x, y, z)).transposed())
def bar(m, mat, a, b, r, n=8, grain=None):
    """прямая труба или жердь"""
    a, b = V(a), V(b); d = b - a
    P(m, mat, sk.lathe([(r, 0), (r, d.length)], n), a, d.to_track_quat('Z', 'Y').to_euler(), ax=2, grain=grain)
def trunk(m, mat, a, b, r, n=9, grain=None, r2=None):
    """бревно: торцы скруглены, чуть сужается"""
    a, b = V(a), V(b); L = (b - a).length; r2 = r2 or r * .92; e = r * .22
    P(m, mat, sk.lathe([(r - e, 0), (r, e), (r2, L - e), (r2 - e, L)], n), a, (b - a).to_track_quat('Z', 'Y').to_euler(), ax=2, grain=grain)
def box_at(m, mat, a, b, r=.04, segs=1):
    """брусок по двум углам"""
    a, b = V(a), V(b); P(m, mat, rbox(*[abs(q) for q in b - a], r, segs), (a + b) / 2)
def proto(name, fn):
    """заготовка в начале координат; ставится через stamp(m, name, место, поворот)"""
    fn(name); ITEMS[name] = MODELS.pop(name); IGRAIN[name] = GRAIN.pop(name, {})
def wall(m, axis, fix, a0, a1, z0, z1, n, holes, mat, t):
    """стена из досок вдоль оси axis (0 — x, 1 — y) с проёмами [(от, до, ряд снизу, ряд сверху)]"""
    h = (z1 - z0) / n
    for i in range(n):
        cuts = sorted((max(a0, p), min(a1, q)) for p, q, lo, hi in holes if lo <= i < hi); s = a0
        for p, q in cuts + [(a1, a1)]:
            if p - s > .15:
                e = [(p2, fix) if axis == 0 else (fix, p2) for p2 in (s + .015, p - .015)]; z = z0 + h * (i + .5)
                board(m, mat, (*e[0], z), (*e[1], z), h - .04, t, (0, 1, 0) if axis == 0 else (1, 0, 0))
            s = max(s, q)
def frame(m, axis, fix, c, z, w, h, depth, mat="Trim", b=.3, sill=True):
    """окно насквозь: стекло, наличники с двух сторон, переплёт, полка снега"""
    pt = lambda a, z2, off=0: (a, fix + off, z2) if axis == 0 else (fix + off, a, z2)
    sz = lambda a, z2, t: (a, t, z2) if axis == 0 else (t, a, z2)
    P(m, "Window", kit.box(*sz(w + .1, h + .1, .08)), pt(c, z))
    for s in (-1, 1):
        P(m, mat, rbox(*sz(b, h + 2 * b, depth), .04), pt(c + s * (w / 2 + b / 2 - .03), z))
        P(m, mat, rbox(*sz(w + .02, b, depth), .04), pt(c, z + s * (h / 2 + b / 2 - .03)))
    P(m, mat, kit.box(*sz(.12, h, .2)), pt(c, z)); P(m, mat, kit.box(*sz(w, .12, .19)), pt(c, z))
def snow_line(m, pts, w, h, seed=0, mat="Snow"):
    """валик снега вдоль ломаной: пологий верх, неровный край"""
    pts = [V(p) for p in pts]; secs = []; n = len(pts)
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]); d.z = 0; d.normalize(); s = V((-d.y, d.x, 0)); k = .35 if i in (0, n - 1) else .85 + .3 * math.sin(i * 2.1 + seed)
        secs.append([p + s * (w / 2 * a) + V((0, 0, h * k * b)) for a, b in ((-.98, -.12), (-1.04, .3), (-.62, .85), (0, 1.0), (.62, .85), (1.04, .3), (.98, -.12), (0, -.14))])
    P(m, mat, loft(secs))
def drift(m, x, y, a, b, h, seed=1, mat="Snow", n=20):
    P(m, mat, snow_pad(a, b, h, seed, n), (x, y, -.05 if h < 3 else -.2))
def rock(s, sc=(1, 1, 1), seed=0, n=26, bev=.07, z=0.0):
    """гранёный камень: выпуклая оболочка случайных точек с фаской; низ срезан на z"""
    q = random.Random(seed); bm = bmesh.new()
    for k in range(n):
        u = 1 - 2 * (k + .5) / n; a = k * 2.39996 + q.uniform(-.35, .35); r = math.sqrt(1 - u * u); g = s * q.uniform(.82, 1.08)
        bm.verts.new((math.cos(a) * r * g * sc[0], math.sin(a) * r * g * sc[1], max(z - .3, u * g * sc[2])))
    h = bmesh.ops.convex_hull(bm, input=bm.verts[:]); bmesh.ops.delete(bm, geom=list({v for v in h["geom_interior"] + h["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=.16, verts=bm.verts[:], edges=bm.edges[:])
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=s * bev, segments=1, affect='EDGES', clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm
def snow_over(src, h, reach=.95, lim=.42, n=16):
    """шапка снега на камне: повторяет верх, край сходит на нет там, где склон крутой"""
    from mathutils.bvhtree import BVHTree
    t = BVHTree.FromBMesh(src); top = max(src.verts, key=lambda v: v.co.z).co.copy(); R0 = max(math.hypot(v.co.x, v.co.y) for v in src.verts); bm = bmesh.new(); rows = []; Z = top.z + 5
    down = lambda x, y: t.ray_cast(V((x, y, Z)), V((0, 0, -1)))
    c = V((top.x * .5, top.y * .5, 0)); edge = []
    for k in range(n):
        a = 2 * PI * k / n; r = 0
        while r < R0 * reach:
            g = down(c.x + math.cos(a) * (r + R0 * .05), c.y + math.sin(a) * (r + R0 * .05))
            if g[0] is None or g[1].z < lim: break
            r += R0 * .05
        edge.append(max(r, R0 * .12))
    edge = [(edge[k - 1] + 2 * edge[k] + edge[(k + 1) % n]) / 4 for k in range(n)]
    for f, up in ((1.0, -.12), (1.0, .4), (.86, .85), (.55, 1.0), (.25, 1.0)):
        rows.append([])
        for k in range(n):
            a = 2 * PI * k / n; x, y = c.x + math.cos(a) * edge[k] * f, c.y + math.sin(a) * edge[k] * f; g = down(x, y); rows[-1].append(bm.verts.new((x, y, (g[0].z if g[0] else 0) + h * up)))
    g = down(c.x, c.y); m0 = bm.verts.new((c.x, c.y, (g[0].z if g[0] else top.z) + h))
    for a, b in zip(rows, rows[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n): bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], m0))
    return bm
def boulder(m, x, y, z, s, sc, seed, snow=True, mat="Rock"):
    rk = rock(s, sc, seed)
    if snow: P(m, "Snow", snow_over(rk, .09 * s), (x, y, z))
    P(m, mat, rk, (x, y, z))
def pillar(m, mat, loc, r, h):
    """круглый столб столкновений: loc — середина низа"""
    x, y, z = loc; SOLID.setdefault(m, []).append({"m": mat, "k": "c", "s": [round(h, 3), round(2 * r, 3), round(2 * r, 3)], "p": [round(-x, 3), round(z + h / 2, 3), round(y, 3)], "r": [0, -1, 0, 1, 0, 0, 0, 0, 1]})
def backing(m, axis, fix, a0, a1, z0, z1, holes):
    """сплошной тёмный лист за досками: щели не светятся. holes [(от, до, низ, верх)]"""
    xs = sorted({a0, a1, *[v for h in holes for v in h[:2]]})
    for a, b in zip(xs, xs[1:]):
        hs = [h for h in holes if h[0] <= (a + b) / 2 <= h[1]]
        for p, q in ([(z0, z1)] if not hs else [(z0, hs[0][2]), (hs[0][3], z1)]):
            if q - p > .05: P(m, "DarkWood", kit.box(*((b - a, .05, q - p) if axis == 0 else (.05, b - a, q - p))), ((a + b) / 2, fix, (p + q) / 2) if axis == 0 else (fix, (a + b) / 2, (p + q) / 2), ax=axis)
def gable(m, x, yf, yb, ze, zr, z0, mat, t=.24, h=.95):
    """фронтон: доски со скошенными концами прямо под крышу"""
    yr = (yf + yb) / 2; hw = lambda z: (yb - yf) / 2 * (zr - z) / (zr - ze) - .25; z = z0
    while hw(z) > .15:
        a, b = hw(z), max(.03, hw(min(z + h - .04, zr - .3))); top = min(h - .04, zr - .3 - z)
        P(m, mat, plate([(-a, 0), (a, 0), (b, top), (-b, top)], t, r=.03), (x, yr, z), (0, 0, PI2), ax=0); z += h
    P(m, "DarkWood", plate([(-hw(z0) + .1, 0), (hw(z0) - .1, 0), (0, zr - z0 - .5)], .05), (x, yr, z0), (0, 0, PI2), ax=0)
def drum(m, loc, rot=(0, 0, 0), mat="Drum", r=1.05, h=3.1):
    """железная бочка: рёбра жёсткости, завальцованные края, две пробки"""
    M = Euler(rot).to_matrix(); A = lambda mt, bm, p=(0, 0, 0): P(m, mt, bm, V(loc) + M @ V(p), rot)
    pr = [(r * .93, .06), (r * 1.03, .02), (r * 1.03, .13), (r, .17)]
    for t in (.34, .66): pr += [(r, h * t - .11), (r * 1.045, h * t - .04), (r * 1.045, h * t + .04), (r, h * t + .11)]
    A(mat, sk.lathe(pr + [(r, h - .17), (r * 1.03, h - .13), (r * 1.03, h - .02), (r * .93, h - .06), (r * .92, h - .12), (0, h - .12)], 18))
    A("Steel", sk.lathe([(.16, 0), (.16, .09), (.1, .12), (0, .12)], 8), (r * .55, 0, h - .13)); A("Steel", sk.lathe([(.1, 0), (.1, .07), (0, .08)], 8), (-r * .6, .1, h - .13))
def dial(m, x, y, z, r, a):
    """круглый прибор лицом к -X: a — угол стрелки"""
    ry = (0, -PI2, 0)
    P(m, "Coal", sk.lathe([(r * 1.16, 0), (r * 1.16, .07), (r * .98, .1)], 14, caps=False), (x, y, z), ry)
    P(m, "Cream", sk.lathe([(r, .05), (0, .05)], 14, caps=False), (x, y, z), ry)
    P(m, "Red", kit.box(.03, r * .13, r * .8), (x - .065, y - math.sin(a) * r * .32, z + math.cos(a) * r * .32), (a, 0, 0))
    P(m, "Coal", sk.lathe([(r * .14, 0), (0, .03)], 6, caps=False), (x - .07, y, z), ry)

# ================================================================ 1. Метеостанция (~15 км)
def generator(m):
    """дизель-генератор на салазках: длина по X, щиток смотрит в -X, низ z = 0"""
    X, Y = 2.35, 1.15
    for s in (-1, 1):                                                          # рама из гнутой трубы: одна дуга на сторону
        y = s * Y
        P(m, "Coal", rod([(-X - .35, y, .42), (-X, y, .16), (0, y, .14), (X, y, .16), (X + .35, y, .42)], .13, 8, 3))
        P(m, "Coal", rod([(-X + .1, y, .16), (-X + .1, y, 2.5), (-X + .45, y, 2.98), (0, y, 3.0), (X - .45, y, 2.98), (X - .1, y, 2.5), (X - .1, y, .16)], .11, 8, 4))
        for x in (-1.5, 1.5): P(m, "Tire", sk.lathe([(.2, 0), (.22, .1), (.16, .3), (.2, .4)], 10), (x, y * .8, .22))
    for x in (-X + .1, X - .1):
        for z in (.2, 2.45): bar(m, "Coal", (x, -Y, z), (x, Y, z), .09)
    P(m, "GunMetal", rbox(3.9, 1.7, .14, .03), (0, 0, .66))                       # поддон
    # альтернатор: круглый, с рёбрами и решёткой на торце
    pr = [(.5, 0), (.8, .06)]
    for k in range(5): pr += [(.86, .16 + k * .27), (.86, .28 + k * .27), (.7, .3 + k * .27), (.7, .41 + k * .27)]
    P(m, "Steel", sk.lathe(pr + [(.84, 1.52), (.84, 1.66), (.6, 1.72)], 18), (-1.72, 0, 1.62), (0, PI2, 0))
    P(m, "GunMetal", rbox(.9, 1.1, .3, .04), (-.9, 0, .84))
    # двигатель: картер, цилиндр с рёбрами охлаждения, крышка с болтами
    P(m, "GunMetal", rbox(1.7, 1.35, 1.15, .1, 2), (.85, 0, 1.28))
    P(m, "GunMetal", rbox(.95, .95, 1.0, .03), (.85, 0, 2.1))
    for k in range(6): P(m, "Steel", rbox(1.4, 1.4, .06, .015), (.85, 0, 1.94 + k * .115))
    for sx in (-1, 1):
        for sy in (-1, 1): P(m, "Coal", rivet(.09, 6), (.85 + sx * .7, -.68 if sy < 0 else .68, 1.28 + sx * .4), (sy * -PI2, 0, 0))
    P(m, "Red", rbox(.85, .1, .5, .03), (.85, -.7, 1.3))                            # крышка масла
    P(m, "Coal", sk.lathe([(.13, 0), (.15, .1), (.1, .2), (0, .22)], 8), (.3, -.62, 1.5), (PI2, 0, 0))
    # маховик со стартером на торце +X и ручка-шнур
    P(m, "Generator", sk.lathe([(.86, 0), (.9, .08), (.9, .36), (.74, .52), (.3, .56)], 18, caps=False), (1.68, 0, 1.45), (0, PI2, 0))
    for k in range(8):
        a = k * PI / 4; P(m, "Coal", kit.box(.05, .1, .34), (2.23, math.sin(a) * .5, 1.45 + math.cos(a) * .5), (-a, 0, 0))
    P(m, "Coal", sk.lathe([(.3, .5), (.3, .62), (0, .64)], 12, caps=False), (1.68, 0, 1.45), (0, PI2, 0))
    P(m, "Red", rod([(2.05, -.72, 2.05), (2.05, -1.02, 2.05)], .09, 8, 1)); P(m, "Cream", rod([(2.05, -.55, 1.95), (2.05, -.85, 2.05)], .03, 5, 1))
    # воздушный фильтр и свеча со стороны -Y
    P(m, "Coal", sk.lathe([(.36, 0), (.42, .06), (.42, .3), (.34, .38), (0, .4)], 14), (-.05, -.55, 2.18), (PI2, 0, 0))
    P(m, "Steel", sk.lathe([(.12, .38), (.12, .46), (0, .48)], 6), (-.05, -.55, 2.18), (PI2, 0, 0))
    P(m, "Red", rod([(.85, -.7, 2.2), (.95, -1.0, 2.25), (.7, -1.02, 1.8), (.45, -.72, 1.6)], .045, 6, 4)); P(m, "Cream", sk.lathe([(.07, 0), (.07, .2), (.04, .26)], 8), (.85, -.68, 2.2), (PI2, 0, 0))
    # глушитель со стороны +Y, выхлоп уходит вбок и вверх
    P(m, "Rust", sk.lathe([(.12, -.12), (.2, 0), (.34, .06), (.34, 1.5), (.2, 1.56), (.12, 1.68)], 14), (.35, 1.12, 2.12), (0, PI2, 0))
    for x in (.7, 1.6): P(m, "Steel", sk.lathe([(.36, -.05), (.375, 0), (.36, .05)], 14, caps=False), (x, 1.12, 2.12), (0, PI2, 0))
    P(m, "Rust", rod([(.85, .6, 1.8), (.6, .95, 1.8), (.3, 1.1, 1.95), (.25, 1.12, 2.12)], .11, 8, 4))
    P(m, "Rust", rod([(1.95, 1.12, 2.12), (3.4, 1.12, 2.12), (3.95, .9, 2.3), (4.0, 0, 3.0), (4.0, 0, 5.1)], .13, 8, 5))
    P(m, "Rust", sk.lathe([(.2, 0), (.2, .1), (.13, .12)], 8), (4, 0, 5.02)); P(m, "Rust", rbox(.44, .4, .05, .015), (4.08, 0, 5.22), (0, -.5, 0))
    # бак: штампованный, со швом, крышка и поплавковый указатель
    P(m, "Generator", rbox(3.9, 2.02, .84, .24, 3), (0, 0, 3.04)); P(m, "Coal", rbox(4.02, 2.14, .09, .03), (0, 0, 2.98))
    P(m, "Coal", sk.lathe([(.3, 0), (.3, .08), (.36, .1), (.36, .26), (.3, .32), (0, .33)], 12), (.85, 0, 3.44)); P(m, "Steel", rbox(.62, .1, .1, .03), (.85, 0, 3.8))
    P(m, "Steel", sk.lathe([(.2, 0), (.2, .06), (.15, .08)], 10), (-.6, 0, 3.44)); P(m, "Red", sk.lathe([(.14, .05), (0, .1)], 8), (-.6, 0, 3.45))
    # щиток: приборы, розетки, рубильник, сигнальная лампа
    P(m, "GunMetal", rbox(.5, 2.0, 1.75, .07, 2), (-2.2, 0, 1.55)); P(m, "Generator", rbox(.06, 1.84, 1.58, .02), (-2.46, 0, 1.55))
    x = -2.48
    dial(m, x, -.48, 1.98, .27, .7); dial(m, x, .16, 1.98, .27, -.5)
    P(m, "Coal", sk.lathe([(.2, 0), (.2, .08), (.15, .1)], 12), (x, .66, 1.98), (0, -PI2, 0)); P(m, "BulbRed", kit.sphere(.15, 10, 6), (x - .1, .66, 1.98))
    for y in (-.52, .02):
        P(m, "Coal", sk.lathe([(.23, 0), (.23, .1), (.17, .12), (.16, .05), (0, .05)], 12), (x, y, 1.3), (0, -PI2, 0))
        for k in (-1, 1): P(m, "Steel", kit.box(.03, .05, .12), (x - .06, y + k * .07, 1.3))
    P(m, "Coal", rbox(.1, .34, .62, .03), (x - .02, .6, 1.3)); P(m, "Red", rbox(.36, .16, .16, .04), (x - .16, .6, 1.42), (0, .5, 0))
    P(m, "Yellow", plate([(-.18, -.14), (.18, -.14), (0, .18)], .03), (x - .01, -.5, .93), (0, 0, PI2)); P(m, "Coal", plate([(.02, .1), (-.05, -.02), (0, -.02), (-.02, -.11), (.05, .01), (0, .01)], .03, r=.004), (x - .025, -.5, .92), (0, 0, PI2))
    for sy in (-1, 1):
        for sz in (-1, 1): P(m, "Steel", rivet(.045, 6), (x, sy * .84, 1.55 + sz * .7), (0, -PI2, 0))
def beacon_lamp(m, x, y, z, s):
    P(m, "Coal", sk.lathe([(.7 * s, -.75 * s), (.75 * s, -.6 * s), (.6 * s, -.5 * s)], 12), (x, y, z))
    P(m, "Beacon", sk.lathe([(.55 * s, -.52 * s), (.62 * s, -.1 * s), (.5 * s, .4 * s), (.25 * s, .62 * s), (0, .68 * s)], 14, caps=False), (x, y, z))
    for k in range(4):
        a = k * PI2 + .4; P(m, "Coal", rod([(x + math.cos(a) * .68 * s, y + math.sin(a) * .68 * s, z - .55 * s), (x + math.cos(a) * .74 * s, y + math.sin(a) * .74 * s, z + .2 * s), (x, y, z + .85 * s)], .05 * s, 5, 3))
def weather_station():
    m = "WeatherStation"; top = 8.0; z0 = 8.5
    # холм
    hill = sk.lathe([(31, -.6), (30.4, .5), (27.5, 3.2), (24.8, 6.2), (23.2, 7.5), (21.6, 7.95), (11, 8.0), (0, 8.0)], 40, caps=False)
    for v in hill.verts:
        r = math.hypot(v.co.x, v.co.y); a = math.atan2(v.co.y, v.co.x)
        if r > 22: k = 1 + .05 * math.sin(3 * a + 1) * (r - 22) / 9 + .025 * math.sin(7 * a); v.co.x *= k; v.co.y *= k
    for v in hill.verts:                                                      # вырез под лестницу
        x, y = v.co.x + 76, v.co.y + 4
        if abs(y + 6) < 6 and x < 57.2: v.co.z = min(v.co.z, (x - 40.6) * .497 - .95)
    P(m, "Hill", hill, (76, 4, 0)); MESH_SOLID[m] = {"Hill": "Hull", "Rock": "Precise"}
    for x, y, s, sc in ((51.5, -19, 6.5, (1.2, 1, .85)), (99, 22, 7, (1.2, 1, .8)), (57, 25, 5.5, (1, 1.2, .8)), (101, -15, 6, (1, 1.2, .9))): boulder(m, x, y, -.3, s, sc, int(x))
    # лестница: косоуры, проступи, столбики с верёвкой
    A, B = V((40.6, 0, 0)), V((57.4, 0, 8.35)); n = 14
    for y in (-9.2, -2.8):
        board(m, "DarkWood", (40.3, y, .1), (57.4, y, 8.1), .9, .3, (0, 1, 0))
    for k in range(n):
        p = A.lerp(B, (k + .5) / n); board(m, "Wood", (p.x, -9.4 + rnd.uniform(-.1, .1), p.z + .16), (p.x, -2.6 + rnd.uniform(-.1, .1), p.z + .16), 1.12, .2)
        if k % 3 == 1: P(m, "Snow", snow_pad(.9, 1.6 + rnd.random(), .16, k, 10), (p.x, (-8.6, -3.5)[k % 2], p.z + .25))
    solid_ab(m, "Wood", (40.0, -6, -.45), (57.6, -6, 8.05), 7, .8)
    for y in (-9.45, -2.55):
        q = [A.lerp(B, t) for t in (.04, .36, .68, 1.0)]
        for p in q:
            post(m, p.x, y, 3.6, .42, z=p.z - .5); cap(m, p.x, y, p.z + 3.1, .3)
        for a, b in zip(q, q[1:]): P(m, "Rope", rod([(a.x + (b.x - a.x) * t, y, a.z + (b.z - a.z) * t + 2.75 - 1.7 * t * (1 - t)) for t in (.02, .3, .7, .98)], .09, 6, 3))
    # домик: снаружи красная обшивка, внутри светлая; вход со стороны дороги (-X)
    X0, X1, Y0, Y1, zt = 64.0, 76.0, -6.0, 10.0, 16.5
    rows = 9; rh = (zt - z0) / rows; wz = z0 + rh * 5.5; wh = rh * 3                  # окна занимают ряды 4–6
    door = (.6, 4.4, 0, 7); W = lambda c, w: (c - w / 2, c + w / 2, 4, 7)
    F, S1, S2, BK = [door, W(-2.9, 2.4), W(7.3, 2.4)], [W(68.4, 2.4), W(72.8, 2.4)], [], []
    for mat, d, t in (("WallRed", .13, .24), ("LightWood", -.13, .2)):
        wall(m, 1, X0 - d, Y0 - d, Y1 + d, z0 - (.3 if d > 0 else 0), zt, rows, F, mat, t); wall(m, 1, X1 + d, Y0 - d, Y1 + d, z0 - (.3 if d > 0 else 0), zt, rows, BK, mat, t)
        wall(m, 0, Y0 - d, X0 - (.01 if d > 0 else -.06), X1 + (.01 if d > 0 else -.06), z0 - (.3 if d > 0 else 0), zt, rows, S1, mat, t); wall(m, 0, Y1 + d, X0 - (.01 if d > 0 else -.06), X1 + (.01 if d > 0 else -.06), z0 - (.3 if d > 0 else 0), zt, rows, S2, mat, t)
    H = lambda L: [(a, b, z0 + lo * rh, z0 + hi * rh) for a, b, lo, hi in L]
    for ax_, f_, a_, b_, L in ((1, X0, Y0, Y1, F), (1, X1, Y0, Y1, []), (0, Y0, X0, X1, S1), (0, Y1, X0, X1, [])): backing(m, ax_, f_, a_, b_, z0 - .3, zt, H(L))
    for x in (X0 - .1, X1 + .1):
        for y in (Y0 - .1, Y1 + .1): P(m, "Trim", rbox(.62, .62, 8.7, .06), (x, y, 12.4))
    for x in (X0, X1):
        for y in (Y0, Y1): P(m, "DarkWood", kit.box(.42, .42, 8), (x, y, z0 + 3.95), ax=2)
    for c, w in ((-2.9, 2.4), (7.3, 2.4)): frame(m, 1, X0, c, wz, w, wh, .62); P(m, "Snow", snow_pad(.6, 2.7, .3, c, 12), (X0 - .3, c, wz - wh / 2 - .02))
    for c in (68.4, 72.8): frame(m, 0, Y0, c, wz, 2.4, wh, .62); P(m, "Snow", snow_pad(2.7, .6, .3, c, 12), (c, Y0 - .3, wz - wh / 2 - .02))
    dh = rh * 7                                                                    # дверь: коробка и распахнутое полотно
    for y in (.6 - .13, 4.4 + .13): P(m, "Trim", rbox(.62, .3, dh + .1, .04), (X0, y, z0 + dh / 2))
    P(m, "Trim", rbox(.62, 4.36, .3, .04), (X0, 2.5, z0 + dh + .12))
    def leaf(q):
        for k in range(4): board(q, "RoofBlue", (.47 + k * .92, 0, .1), (.47 + k * .92, 0, dh - .15), .88, .2, (0, 1, 0))
        for z in (1.0, dh - 1.1): board(q, "DarkWood", (.12, -.15, z), (3.6, -.15, z), .5, .12, (0, 1, 0)); board(q, "DarkWood", (.12, .15, z), (3.6, .15, z), .5, .12, (0, 1, 0))
        for z in (1.0, dh - 1.1): P(q, "Iron", rbox(1.3, .06, .26, .02), (.6, -.23, z)); P(q, "Iron", sk.lathe([(.1, -.25), (.1, .25)], 8), (0, -.12, z))
        for s in (-1, 1): P(q, "Steel", rod([(3.3, s * .1, 2.7), (3.3, s * .36, 2.75), (3.3, s * .36, 3.25), (3.3, s * .1, 3.3)], .055, 6, 3))
    proto("_leaf", leaf); stamp(m, "_leaf", (X0 - .4, 4.45, z0 + .02), (0, 0, R(163))); solid(m, "Wood", (3.7, .3, dh), (X0 - .4 - 1.77, 4.45 + .54, z0 + dh / 2), (0, 0, R(163)))
    P(m, "Trim", rbox(.5, 16.2, .42, .05), (X0 - .14, 2, zt + .05))
    P(m, "Trim", rbox(.5, 16.2, .42, .05), (X1 + .14, 2, zt + .05))
    for x in (X0 - .13, X1 + .13): gable(m, x, -7.4, 11.4, 15.9, 21.4, zt + .2, "WallRed")
    roof(m, "RoofBlue", 62.3, 77.7, -7.4, 11.4, 15.9, 21.4, 1.4)
    for y in (-7.45, 11.45):
        for i in range(12):
            x = 62.8 + 14.4 * (i + rnd.uniform(.15, .85)) / 12; L = rnd.uniform(.4, 1.3); P(m, "Ice", sk.lathe([(0, -L), (.05, -L * .6), (.12, 0)], 6, caps=False), (x, y, 15.85))
    proto("_flake", lambda q: snowflake(q, "Trim", (0, 0, 0), 1.25, .16)); stamp(m, "_flake", (X0 - .4, 2, 18.7), (0, 0, PI2))
    # фундамент и крыльцо
    for y in (Y0 + .1, Y1 - .1): P(m, "Stone", rbox(12.4, .7, .8, .08), (70, y, 8.05))
    for x in (X0 + .1, X1 - .1): P(m, "Stone", rbox(.7, 15.4, .8, .08), (x, 2, 8.05))
    for k in range(3): board(m, "Wood", (61.0 + k * .95 + .3, -.4, 8.25), (61.0 + k * .95 + .3, 5.4, 8.25), .9, .2)
    for y in (0, 2.5, 5): board(m, "DarkWood", (60.9, y, 8.05), (63.8, y, 8.05), .3, .24)
    solid(m, "Wood", (3.2, 5.8, .8), (62.3, 2.5, 7.93))
    # пол, потолок с балками
    for k in range(12):
        c = (-1.5, 4.2, 1.0)[k % 3]; x = X0 + .5 + k
        for a, b in ((Y0 + .1, c), (c, Y1 - .1)): board(m, "Wood", (x, a + .015, z0 - .1), (x, b - .015, z0 - .1), .96, .2)
    P(m, "DarkWood", kit.box(11.6, 15.6, .05), (70, 2, z0 - .22), ax=1)
    for k in range(9): board(m, "LightWood", (X0 + .7 + k * 1.33, Y0, zt - .06), (X0 + .7 + k * 1.33, Y1, zt - .06), 1.29, .12)
    for y in (-2.4, 2, 6.4): board(m, "DarkWood", (X0 + .2, y, zt - .35), (X1 - .2, y, zt - .35), .45, .5)
    solid(m, "Wood", (12, 16, .8), (70, 2, z0 - .4)); solid(m, "Wood", (15.4, 18.8, .5), (70, 2, zt + .3))
    for a, b, za, zb in ((-6.3, .5, z0, zt), (4.5, 10.3, z0, zt), (.5, 4.5, z0 + dh, zt)): solid(m, "Wood", (.6, b - a, zb - za), (X0, (a + b) / 2, (za + zb) / 2))
    solid(m, "Wood", (.6, 16.6, 8), (X1, 2, z0 + 4)); solid(m, "Wood", (12, .6, 8), (70, Y0, z0 + 4)); solid(m, "Wood", (12, .6, 8), (70, Y1, z0 + 4))
    # стол радиста у дальней стены
    for k in range(4): board(m, "Wood", (72.05 + k * .95, -1.8, 10.9), (72.05 + k * .95, 5.2, 10.9), .92, .2)
    for y in (-1.4, 4.8):
        for x in (71.95, 75.1): post(m, x, y, 2.3, .34, z=z0)
        board(m, "DarkWood", (72.0, y, 10.5), (75.2, y, 10.5), .5, .2, (0, 1, 0))
    board(m, "DarkWood", (71.95, -1.3, 10.5), (71.95, 4.7, 10.5), .5, .2, (1, 0, 0)); solid(m, "Wood", (4, 7, 2.5), (73.5, 1.7, 9.75))
    for k, y in enumerate((3.9, 2.9)): P(m, "DarkWood", rbox(.12, .9, .42, .03), (71.8, y, 10.35), ax=1) ; P(m, "Steel", sk.lathe([(.06, 0), (.08, .1), (0, .13)], 8), (71.74, y, 10.35), (0, -PI2, 0))
    # радиостанция: два блока, шкалы, ручки, решётка динамика
    for y, w, h in ((.35, 2.2, 1.7), (2.35, 1.6, 1.35)):
        P(m, "Olive", rbox(1.3, w, h, .08, 2), (74.9, y, 11.08 + h / 2)); P(m, "Steel", rbox(.06, w - .16, h - .16, .02), (74.24, y, 11.08 + h / 2))
        for s in (-1, 1): P(m, "Coal", rbox(1.1, .16, .1, .02), (74.9, y + s * w * .36, 11.04))
    x = 74.2; dial(m, x, -.25, 12.28, .3, .8); dial(m, x, .5, 12.28, .3, -.6); P(m, "Window", kit.box(.05, .52, .2), (x, 1.15, 12.35))
    for y, z, r in ((-.4, 11.55, .16), (.05, 11.55, .1), (.4, 11.55, .1), (.95, 11.6, .2), (1.85, 11.5, .13), (2.25, 11.5, .13)): P(m, "Coal", sk.lathe([(r, 0), (r * .92, .16), (0, .17)], 10), (x + .02, y, z), (0, -PI2, 0)); P(m, "Cream", kit.box(.02, .03, r), (x - .15, y, z + r * .4))
    for k in range(5): P(m, "Coal", rbox(.05, .7, .06, .015), (x - .01, 2.05, 11.75 + k * .12))
    P(m, "Window", kit.sphere(.07, 8, 5), (x - .02, 2.75, 12.15)); P(m, "Window", kit.sphere(.07, 8, 5), (x - .02, 2.75, 11.9))
    P(m, "Coal", rod([(73.3, 1.55, 11.05), (73.3, 1.55, 11.5), (73.2, 1.5, 11.75)], .05, 6, 3)); P(m, "Steel", sk.lathe([(.1, 0), (.15, .1), (.15, .26), (0, .34)], 10), (73.22, 1.51, 11.7), (0, -.5, 0)); P(m, "Coal", sk.lathe([(.32, 0), (.3, .1), (.08, .14)], 12), (73.3, 1.55, 11.0))
    P(m, "Coal", rod([(75.0, 1.0, 12.75), (75.0, .4, 13.2), (75.0, -.2, 12.75)], .05, 6, 4)); [P(m, "Leather", sk.lathe([(.24, 0), (.26, .1), (.18, .2), (0, .2)], 12), (75.0, y, 12.78), (0, 0, 0)) for y in (1.0, -.2)]
    # карта маршрута, бумаги, настольная лампа
    P(m, "Map", rbox(.04, 3.6, 2.1, .01), (75.72, 1.7, 14.6)); board(m, "DarkWood", (75.7, -.2, 15.7), (75.7, 3.6, 15.7), .16, .16, (1, 0, 0)); board(m, "DarkWood", (75.7, -.2, 13.5), (75.7, 3.6, 13.5), .16, .16, (1, 0, 0))
    P(m, "Red", rod([(75.69, .3, 13.9), (75.69, 1.0, 14.3), (75.69, 1.5, 14.1), (75.69, 2.3, 14.8), (75.69, 2.8, 15.2)], .035, 5, 4)); P(m, "Red", kit.sphere(.11, 8, 5), (75.68, 2.85, 15.25))
    for o, c in (([(-.8, -.5), (-.1, -.7), (.5, -.3), (.2, .2), (-.6, .1)], (2.6, 14.2)), ([(-.5, -.4), (.4, -.3), (.5, .3), (-.2, .4)], (.7, 15.0))): P(m, "Blanket", plate(o, .02, r=.005), (75.69, c[0], c[1]), (0, 0, PI2))
    for a, (px, py), r in ((0, (72.9, -.9), .2), (1, (73.1, -.75), -.25), (2, (72.4, 4.4), .1)): P(m, "Cream", rbox(.95, .7, .025, .006), (px, py, 11.02 + a % 2 * .025), (0, 0, r))
    P(m, "Coal", sk.lathe([(.36, 0), (.34, .1), (.1, .15)], 14), (74.9, 4.5, 11.0)); P(m, "Coal", rod([(74.9, 4.5, 11.1), (74.9, 4.5, 12.0), (74.6, 4.4, 12.6), (74.2, 4.3, 12.6)], .05, 6, 4)); P(m, "Blanket", sk.lathe([(.5, 0), (.3, .3), (.12, .42), (0, .44)], 14, caps=False), (74.1, 4.28, 12.2), (0, .2, 0)); P(m, "Window", kit.sphere(.17, 8, 6), (74.12, 4.28, 12.28))
    # табурет, койка, полушубок у двери, полка с припасами
    P(m, "Wood", sk.lathe([(.62, 0), (.7, .06), (.7, .16), (.6, .22), (0, .22)], 16), (70.4, 1.2, 10.1), grain=(0, 1, 0))
    for k in range(4):
        a = k * PI2 + PI / 4; bar(m, "DarkWood", (70.4 + math.cos(a) * .62, 1.2 + math.sin(a) * .62, z0), (70.4 + math.cos(a) * .4, 1.2 + math.sin(a) * .4, 10.15), .1, 7, (0, 0, 1))
    bar(m, "DarkWood", (70.4 - .38, 1.2 - .38, 9.1), (70.4 + .38, 1.2 + .38, 9.1), .06, 6, (1, 0, 0)); solid(m, "Wood", (1.3, 1.3, 1.8), (70.4, 1.2, 9.4))
    for x in (69.4, 75.4):
        for y in (-5.5, -3.2): post(m, x, y, 2.6 if x > 70 else 2.0, .32, z=z0)
        board(m, "DarkWood", (x, -5.4, 10.0), (x, -3.3, 10.0), .7, .16, (1, 0, 0))
    for y in (-5.5, -3.2): board(m, "DarkWood", (69.5, y, 9.75), (75.3, y, 9.75), .5, .16, (0, 1, 0))
    P(m, "Cream", rbox(5.7, 2.2, .42, .12, 2), (72.4, -4.35, 10.1)); P(m, "Blanket", rbox(3.9, 2.34, .5, .12, 2), (71.5, -4.35, 10.12)); P(m, "Red", rbox(.4, 2.38, .52, .1), (73.3, -4.35, 10.125)); P(m, "Cream", rbox(1.0, 1.7, .4, .16, 2), (74.6, -4.35, 10.42)); solid(m, "Fabric", (6.2, 2.6, 1.85), (72.4, -4.4, 9.4))
    proto("_coat", lambda q: coat(q, "CoatRed", 0, 0, 0)); stamp(m, "_coat", (64.95, 5.9, 14.6), (0, 0, PI2)); P(m, "Iron", rod([(64.3, 5.9, 14.7), (64.9, 5.9, 14.7)], .06, 6, 1))
    lob.shelf(m, 66.0, 70.0, 9.2, 12.4, 1.1); stamp(m, "Beans", (66.7, 9.2, 12.5)); stamp(m, "Thermos", (68.4, 9.2, 12.5)); stamp(m, "RepairKit", (69.4, 9.2, 12.5), (0, 0, .2), .7)
    # печка: чугунная, на ножках, дверца к входу; труба сквозь крышу
    sx, sy = 72.5, 8.0
    P(m, "Steel", rbox(3.2, 3.2, .08, .03), (sx, sy, z0 + .03))
    P(m, "Iron", sk.lathe([(.7, .5), (.95, .6), (1.05, .95), (1.0, 1.25), (1.12, 1.6), (1.12, 2.1), (.98, 2.5), (.8, 2.75), (.98, 2.82), (.98, 2.95), (.3, 3.02)], 18), (sx, sy, z0))
    for k in range(4):
        a = k * PI2 + PI / 4; P(m, "Iron", rod([(sx + math.cos(a) * .7, sy + math.sin(a) * .7, z0 + .75), (sx + math.cos(a) * .95, sy + math.sin(a) * .95, z0 + .4), (sx + math.cos(a) * 1.0, sy + math.sin(a) * 1.0, z0 + .05)], .11, 6, 3))
    P(m, "GunMetal", rbox(.16, .95, .75, .05), (sx - 1.08, sy, z0 + 1.85)); P(m, "Coal", rbox(.06, .6, .36, .02), (sx - 1.17, sy, z0 + 1.88))
    for k in range(3): P(m, "GunMetal", kit.box(.05, .07, .36), (sx - 1.2, sy - .18 + k * .18, z0 + 1.88))
    P(m, "Steel", rod([(sx - 1.15, sy + .4, z0 + 1.6), (sx - 1.4, sy + .42, z0 + 1.6)], .05, 6, 1)); P(m, "GunMetal", rbox(.3, 1.0, .1, .03), (sx - 1.1, sy, z0 + 1.3))
    P(m, "GunMetal", sk.lathe([(.42, 2.95), (.42, 3.05), (.34, 3.1), (.34, 7.9)], 12, caps=False), (sx, sy, z0)); P(m, "GunMetal", sk.lathe([(.55, 7.7), (.55, 7.95)], 12), (sx, sy, z0))
    P(m, "GunMetal", sk.lathe([(.46, 9.0), (.46, 13.2)], 12), (sx, sy, z0)); P(m, "Steel", sk.lathe([(.8, 9.3), (.5, 9.9)], 12, caps=False), (sx, sy, z0))
    for z in (11, 13.1): P(m, "Steel", sk.lathe([(.5, -.08), (.54, 0), (.5, .08)], 12, caps=False), (sx, sy, z0 + z))
    P(m, "GunMetal", sk.lathe([(.85, 13.5), (.85, 13.56), (0, 14.0)], 12), (sx, sy, z0)); [P(m, "Steel", kit.box(.05, .05, .5), (sx + a, sy + b, z0 + 13.4)) for a, b in ((.42, 0), (-.42, 0), (0, .42), (0, -.42))]
    pillar(m, "Metal", (sx, sy, z0), 1.15, 3.0)
    for i, (y, z) in enumerate(((9.35, .3), (9.35, .84), (8.75, .3))): trunk(m, "Wood", (74.3, y, z0 + z), (75.7, y, z0 + z), .28, 9, (1, 0, 0))
    lamp(m, 70, 2, 16.0, .9)
    # поленница под свесом, лопата у двери
    for i in range(3):
        for k in range(7 - i): trunk(m, "Wood", (65.6 + k * .66 + i * .33, -8.0, 8.33 + i * .56), (65.6 + k * .66 + i * .33, -6.35, 8.33 + i * .56), .31, 8, (0, 1, 0))
    solid(m, "Wood", (4.8, 1.7, 1.8), (67.6, -7.2, 8.9)); snow_line(m, [(65.6 + k * .8, -7.2, 9.75) for k in range(6)], 1.4, .35, 2)
    # генератор под навесом
    gx, gy = 70.0, 18.0
    proto("_gen", generator); stamp(m, "_gen", (gx, gy, top + .16))
    for k in range(6): board(m, "Wood", (66.0, 15.6 + k * .96, top + .08), (74.6, 15.6 + k * .96, top + .08), .92, .2)
    solid(m, "Metal", (4.9, 2.5, 3.6), (gx, gy, top + 1.95)); solid(m, "Wood", (8.8, 6, .5), (gx + .3, gy, top - .07))
    for sx in (-1, 1):
        for y, h in ((15.2, 6.4), (20.8, 5.6)): post(m, gx + sx * 4.0, y, h, .5, z=top - .2); solid(m, "Wood", (.5, .5, 6), (gx + sx * 4, y, top + 3))
        board(m, "DarkWood", (gx + sx * 4.0, 14.6, top + 6.35), (gx + sx * 4.0, 21.4, top + 5.38), .4, .4)
        board(m, "DarkWood", (gx + sx * 4.0, 15.3, top + 4.9), (gx + sx * 2.7, 15.25, top + 6.1), .3, .26, (0, 1, 0))
    for y, z in ((15.2, 6.1), (20.8, 5.25)): board(m, "DarkWood", (gx - 4.6, y, top + z), (gx + 4.6, y, top + z), .4, .36)
    e = V((0, 7.6, -1.08)).normalized()
    for k in range(8): x = gx - 4.4 + 1.257 * k; board(m, "RoofBlue", V((x, 14.1, top + 6.72)) - e * rnd.uniform(0, .2), V((x, 14.1, top + 6.72)) + e * 7.7, 1.2, .18, (0, .14, 1))
    P(m, "Snow", loft([[(x, 14.6 + a + .2 * math.sin(x * 1.7), top + 6.72 - (a + .5) * .142 + b * (.55 if x in (65.8, 74.2) else 1)) for a, b in ((0, .06), (-.1, .34), (.5, .72), (3.2, .78), (5.8, .66), (6.4, .3), (6.3, .06), (3, .05))] for x in (65.8, 66.6, 68.2, 70, 71.8, 73.4, 74.2)]))
    for k in range(3): board(m, "WallRed", (gx - 4.2, 21.0, top + .8 + k * .95), (gx + 4.2, 21.0, top + .8 + k * .95), .9, .2, (0, 1, 0))
    P(m, "DarkWood", kit.box(8.2, .05, 2.7), (gx, 21.05, top + 1.75), ax=0)
    solid(m, "Wood", (8.6, .3, 3), (gx, 21, top + 1.7)); lamp(m, gx - 3.0, 15.3, top + 5.95, .75)
    # кабель от щитка к коробке на стене
    P(m, "Coal", rod([(67.5, 18.0, top + 1.45), (66.9, 17.9, top + 1.3), (66.5, 17.4, top + .35), (66.9, 16.2, top + .3), (66.3, 14.6, top + .12), (67.3, 13.0, top + .1), (66.6, 11.4, top + .12), (66.8, 10.7, top + .5), (66.8, 10.5, top + 3.0)], .1, 7, 5))
    P(m, "Steel", rbox(1.1, .42, 1.4, .06), (66.8, 10.48, top + 3.7)); P(m, "Yellow", plate([(-.26, -.2), (.26, -.2), (0, .26)], .03), (66.8, 10.7, top + 3.8)); P(m, "Coal", plate([(.03, .14), (-.07, -.03), (0, -.03), (-.03, -.15), (.07, .02), (0, .02)], .03, r=.004), (66.8, 10.715, top + 3.78))
    drum(m, (77.0, 17.2, top)); drum(m, (78.6, 19.4, top), mat="Red"); drum(m, (76.0, 21.0, top + 1.02), (0, PI2, .25), "Rust"); P(m, "Snow", snow_pad(1.9, 1.9, .35, 4, 12), (77, 17.2, top + 2.98)); P(m, "Snow", snow_pad(1.9, 1.9, .3, 9, 12), (78.6, 19.4, top + 2.98))
    for x, y in ((77, 17.2), (78.6, 19.4)): pillar(m, "Metal", (x, y, top), 1.05, 3.1)
    solid(m, "Metal", (3.1, 2, 2), (77.5, 21.4, top + 1), (0, 0, .25))
    # мачта: пояса из труб, фланцы, раскосы, лестница, растяжки
    mx, my, mh = 86.0, -8.0, 48.0; N = 8
    P(m, "Stone", rbox(7, 7, 1.0, .15), (mx, my, top + .3)); solid(m, "Concrete", (5.4, 5.4, 12), (mx, my, top + 6))
    leg = lambda j, z, k=1.0: V((mx + math.cos(j * 2 * PI / 3 + PI) * 2.5 * k * (1 - .55 * z / mh), my + math.sin(j * 2 * PI / 3 + PI) * 2.5 * k * (1 - .55 * z / mh), top + z))
    for i in range(N):
        za, zb = i * 6.0, i * 6.0 + 6; mat = "Red" if i % 2 == 0 else "Trim"
        for j in range(3):
            bar(m, mat, leg(j, za), leg(j, zb), .26, 8); P(m, "Steel", sk.lathe([(.42, -.1), (.42, .1)], 8), leg(j, zb if i < N - 1 else zb - .1))
            bar(m, mat, leg(j, zb - .3), leg(j + 1, zb - .3), .13, 6); a, b = (j, j + 1) if i % 2 else (j + 1, j); bar(m, "Steel", leg(a, za + .2), leg(b, zb - .4), .1, 5); 
            if i < 3: bar(m, "Steel", leg(b, za + .2), leg(a, zb - .4), .1, 5)
        for q in range(5): z = za + .8 + q * 1.15; a, b = leg(1, z), leg(2, z); bar(m, "Steel", a.lerp(b, .36), a.lerp(b, .64), .06, 4)
    for t in (.36, .64): bar(m, "Steel", leg(1, 0).lerp(leg(2, 0), t), leg(1, mh).lerp(leg(2, mh), t), .08, 6)
    zt2 = top + mh; P(m, "Steel", sk.lathe([(1.5, 0), (1.5, .16), (.4, .22), (.24, .6), (.2, 4.4)], 12), (mx, my, zt2 - .1)); beacon_lamp(m, mx, my, zt2 + 5.0, 1.25)
    for z, a in ((zt2 + 1.6, 0), (zt2 + 2.8, PI2)):
        d = V((math.cos(a), math.sin(a), 0)); c = V((mx, my, z)); bar(m, "Steel", c - d * 2.2, c + d * 2.2, .08, 6)
        for s in (-2.1, -1.1, 1.1, 2.1): bar(m, "Steel", c + d * s - V((0, 0, .7)), c + d * s + V((0, 0, .7)), .05, 5)
    for z in (.45, .8): p = leg(0, mh * z); bar(m, "Coal", p, p - V((.8, 0, 0)), .07, 6); beacon_lamp(m, p.x - .8, p.y, p.z + .5, .6)
    p = leg(0, 27); P(m, "Trim", sk.lathe([(.3, 0), (1.5, .35), (1.7, .7), (1.62, .72), (.9, .34), (0, .25)], 16), p - V((.35, 0, 0)), (0, -PI2 - .15, 0)); bar(m, "Coal", p, p - V((1.5, 0, .1)), .07, 6); P(m, "Coal", kit.sphere(.18, 8, 6), p - V((1.55, 0, .1)))
    for j in range(3):
        for h, r in ((.68, 14.0), (.4, 9.0)):
            a = leg(j, mh * h); an = j * 2 * PI / 3 + PI; b = V((mx + math.cos(an) * r, my + math.sin(an) * r, top + (0 if math.hypot(mx + math.cos(an) * r - 76, my + math.sin(an) * r - 4) < 22 else -3)))
            bar(m, "Coal", a, b, .055, 5); P(m, "Stone", rbox(1.3, 1.3, .8, .12), b + V((0, 0, .1))); t = (a - b).normalized(); bar(m, "Steel", b + t * .6, b + t * 2.0, .13, 6)
    # анемометр с чашками и флюгером
    ax, ay = 60.0, 16.0; P(m, "Steel", sk.lathe([(.5, 0), (.5, .15), (.2, .25), (.16, 9.0), (.26, 9.05), (.26, 9.5), (0, 9.6)], 10), (ax, ay, top)); solid(m, "Metal", (.6, .6, 9), (ax, ay, top + 4.5))
    for k in range(3):
        a = k * 2 * PI / 3 + .3; c = V((ax + math.cos(a) * 1.5, ay + math.sin(a) * 1.5, top + 9.35)); bar(m, "Steel", (ax, ay, top + 9.35), c, .06, 6)
        P(m, "Red", sk.lathe([(0, -.5), (.28, -.4), (.47, -.15), (.52, .05), (.46, .06), (.25, -.3), (0, -.4)], 12, caps=False), c, (PI2, 0, a))
    bar(m, "Steel", (ax - 1.6, ay - .7, top + 7.6), (ax + 1.2, ay + .5, top + 7.6), .06, 6); P(m, "Red", plate([(-.7, -.5), (.2, -.12), (.2, .12), (-.7, .5), (-.45, 0)], .06), (ax + 1.5, ay + .65, top + 7.6), (0, 0, PI + .405)); P(m, "Red", sk.lathe([(.2, 0), (0, .55)], 8), (ax - 1.6, ay - .7, top + 7.6), V((-2.8, -1.2, 0)).to_track_quat('Z', 'Y').to_euler())
    # психрометрическая будка: жалюзи со всех сторон, двойная крыша
    bx, by, bz = 62.0, -11.0, top + 3.2
    for a in (-1, 1):
        for b in (-1, 1): P(m, "Trim", rbox(.24, .24, 5.6, .03), (bx + a * 1.1, by + b * .95, top + 2.6))
        for z in (0, 2.3): P(m, "Trim", rbox(2.3, .2, .24, .03), (bx, by + a * .95, bz + z)); P(m, "Trim", rbox(.2, 2.0, .24, .03), (bx + a * 1.1, by, bz + z))
        for k in range(7): P(m, "Trim", kit.box(2.05, .3, .05), (bx, by + a * .95, bz + .3 + k * .3), (a * -.7, 0, 0)); P(m, "Trim", kit.box(.3, 1.72, .05), (bx + a * 1.1, by, bz + .3 + k * .3), (0, a * .7, 0))
        bar(m, "Trim", (bx - 1.1, by + a * .95, top + .3), (bx + 1.1, by + a * .95, bz - .2), .07, 5)
    P(m, "Trim", rbox(2.0, 1.7, .1, .02), (bx, by, bz + .05)); P(m, "Trim", rbox(2.8, 2.5, .12, .03), (bx, by, bz + 2.55)); P(m, "Trim", rbox(3.0, 2.7, .12, .03), (bx, by, bz + 2.85), (0, .06, 0)); P(m, "Snow", snow_pad(2.9, 2.6, .5, 3, 14), (bx, by, bz + 2.9)); solid(m, "Wood", (2.4, 2.1, 5.8), (bx, by, top + 2.9))
    # спутниковая тарелка
    dx, dy = 91.0, 14.0; P(m, "Stone", rbox(2.4, 2.4, .6, .1), (dx, dy, top + .1)); P(m, "Steel", sk.lathe([(.6, 0), (.6, .14), (.3, .24), (.26, 3.4), (.4, 3.45), (.4, 3.9)], 12), (dx, dy, top + .35)); solid(m, "Metal", (2, 2, 7), (dx, dy, top + 3.5))
    q = V((-.55, -.5, .62)).normalized(); rt = q.to_track_quat('Z', 'Y').to_euler(); c = V((dx, dy, top + 4.6))
    P(m, "Trim", sk.lathe([(.5, -.35), (.55, -.02), (1.6, .22), (2.7, .8), (3.2, 1.25), (3.26, 1.18 + .16), (3.12, 1.36), (2.6, .95), (1.5, .37), (0, .1)], 24, caps=False), c, rt); P(m, "Steel", rbox(.9, .9, .7, .06), c - q * .35, rt)
    M = Euler(rt).to_matrix()
    for k in range(3): a = k * 2 * PI / 3; bar(m, "Steel", c + M @ V((math.cos(a) * 2.7, math.sin(a) * 2.7, .95)), c + q * 3.0, .06, 5)
    P(m, "Coal", sk.lathe([(.18, 0), (.3, .2), (.3, .6), (0, .65)], 10), c + q * 2.7, rt)
    # метеозонд на привязи: виден издалека вместе с мачтой
    zx, zy = 82.0, 20.5; P(m, "Balloon", sk.lathe([(.22, 0), (.3, .35), (1.3, 1.6), (2.35, 3.2), (2.75, 4.8), (2.4, 6.4), (1.4, 7.4), (0, 7.8)], 24, caps=False), (zx, zy, top + 9.5), (.08, .06, 0)); P(m, "Red", sk.lathe([(2.5, 3.72), (2.68, 4.05), (2.77, 4.55), (2.79, 4.85), (2.7, 5.4)], 24, caps=False), (zx, zy, top + 9.5), (.08, .06, 0))
    P(m, "Rope", rod([(zx, zy, top + 9.6), (zx - .1, zy + .1, top + 6), (zx, zy, top + .4)], .06, 6, 4)); P(m, "Red", rbox(.9, .9, 1.0, .08), (zx - .08, zy + .1, top + 6.2)); P(m, "Trim", rbox(.94, .94, .2, .04), (zx - .08, zy + .1, top + 6.25)); bar(m, "Coal", (zx, zy, top + 5.7), (zx, zy, top + 5.0), .05, 5)
    P(m, "Iron", rbox(1.2, 1.2, .3, .06), (zx, zy, top + .1)); P(m, "Steel", rot_x(ring(.25, .07, 12, 6)), (zx, zy, top + .45)); solid(m, "Metal", (1.2, 1.2, 1), (zx, zy, top + .4))
    # сугробы у стен
    for x, y, a, b, h in ((77.6, 2, 2.6, 13, 1.2), (72, 11.4, 7, 2.2, .7), (73.2, -7.6, 5, 2.4, .9), (62.4, 8.8, 2.6, 3.4, .6), (62.6, -4.6, 2.6, 3.6, .7), (87, 15, 6, 4, .6), (75, -14, 7, 4, .6)): P(m, "Snow", snow_pad(a, b, h, x + y, 18), (x, y, top - .05))
    TARGET[m] = (72, 56, 61.2); NOTES[m] = "Метеостанция на холме (вершина z = 8, пол дома 8,5). Generator — тег LandmarkGenerator, Beacon — мигает, Window — гаснет без света. Вход со стороны дороги."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 2. Ледяной водопад (~35 км)
def frozen_falls():
    m = "FrozenFalls"; q = random.Random(21); MESH_SOLID[m] = {}
    # скалы по обе стороны: пласты с уступами, на уступах снег. Проход |x| < 40 свободен
    ny = 34; ys = [-93 + 186 * k / ny for k in range(ny + 1)]
    for s in (-1, 1):
        lev = [(-1.0, 0.0), (4.6, -.3), (9, .8), (10.2, 2.4), (15.5, 2.2), (21, 3.3), (22.4, 5.0), (28, 4.9), (34, 6.2), (35.6, 8.2), (42, 8.2), (48, 9.6), (50, 11.8)]; pair = {3: 2, 6: 5, 9: 8, 12: 11}
        g = []; col = []
        for k in range(ny + 1): col.append((q.uniform(0, 2.6), q.uniform(-1.6, 1.6)))
        def pt(k, i):
            y = ys[k]; z, b = lev[i]; big = 2.2 * math.sin(y * .07 + s) + 1.6 * math.sin(y * .19 + 2 * s); h = 1 + .16 * math.sin(y * .05 + 2 + s) + .05 * col[k][1]
            j = random.Random(k * 31 + pair.get(i, i) * 7 + (0 if s < 0 else 999)); return V((s * max(40.2, 42.2 + b + big * .55 + col[k][0] * (.6 + .07 * i) + j.uniform(-1.5, 1.7)), y + j.uniform(-1.4, 1.4) * (0 < k < ny), z * h if i else -1.0))
        G = [[pt(k, i) for i in range(len(lev))] for k in range(ny + 1)]
        bm = bmesh.new(); vv = [[bm.verts.new(p) for p in c] + [bm.verts.new((s * 63.5, c[-1].y, c[-1].z + 2)), bm.verts.new((s * 63.5, c[-1].y, -1))] for c in G]
        for a, b in zip(vv, vv[1:]):
            for i in range(len(a) - 1):
                f = [a[i], b[i], b[i + 1], a[i + 1]]
                if (i + a[0].index) % 2: bm.faces.new((f[0], f[1], f[2])); bm.faces.new((f[0], f[2], f[3]))
                else: bm.faces.new((f[0], f[1], f[3])); bm.faces.new((f[1], f[2], f[3]))
        bm.faces.new(vv[0][::-1]); bm.faces.new(vv[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); P(m, "Rock", bm)
        for i in (2, 5, 8, 11):                                                  # снег на уступах и сверху
            secs = []
            for k in range(ny + 1):
                a, b = G[k][i], G[k][i + 1]; o = V((s, 0, 0)); w = .5 + .5 * math.sin(k * 1.7 + i) ** 2; f = a - o * (.25 + .35 * w)
                secs.append([f + V((0, 0, -.35 * w)), f + V((0, 0, .45 + .3 * w)), a + o * .8 + V((0, 0, 1.0 + .5 * w)), b + o * .6 + V((0, 0, 1.1)), b + o * 1.2 + V((0, 0, -.6)), a + o * .5 + V((0, 0, -.6))])
            P(m, "Snow", loft(secs))
        P(m, "Snow", loft([[G[k][-1] + V((-s * .5, 0, -.5)), G[k][-1] + V((-s * .7, 0, .7)), G[k][-1] + V((s * 2, 0, 1.9 + .6 * math.sin(k))), V((s * 63.6, G[k][-1].y, G[k][-1].z + 3.4)), V((s * 63.6, G[k][-1].y, G[k][-1].z + 1.5)), G[k][-1] + V((s, 0, -.5))] for k in range(ny + 1)]))
        for k in range(0, ny - 1, 2):
            x = min(abs(G[k + d][i].x) for d in (0, 1, 2) for i in (0, 1, 2)); y0, y1 = ys[k], ys[k + 2]; solid(m, "Rock", (63 - x, y1 - y0 + 1, 44), (s * (x + 63) / 2, (y0 + y1) / 2, 21))
        for k in range(11):                                                     # осыпь у подножия
            y = -86 + k * 17 + q.uniform(-5, 5); r = q.uniform(1.2, 2.6)
            if s > 0 and abs(y) < 24: continue
            boulder(m, s * (43.4 + r * .3), y, .1, r, (1, 1.2, .8), k + 50 * s, k % 3 != 0)
        for k in range(8):
            y = -84 + k * 24 + q.uniform(-4, 4); P(m, "Snow", snow_pad(7, q.uniform(10, 16), q.uniform(1.2, 2.2), k + s, 16), (s * 44.5, y, -.1))
    # водопад: застывшие струи тремя ярусами, за ними тёмный лёд
    tiers = [(60, 38, 49.0, 15), (41, 19, 46.3, 17), (22, -1, 43.4, 18)]
    for t, (zt, zb, x0, hw) in enumerate(tiers):
        P(m, "IceDeep", kit.lumpy(kit.box(7, 2 * hw + 3, zt - zb + 2, .8, 2), .7, .12, t), (x0 + 4.2, 0, (zt + zb) / 2)); n = 13 + t * 2
        for k in range(n):
            y = -hw + 2 * hw * (k + .5) / n + q.uniform(-.5, .5); r = q.uniform(1.0, 1.75); L = zb - (q.uniform(-1, 5) if t < 2 else 0); H = zt + q.uniform(-1.5, 1.2); D = H - L; off = q.uniform(-.7, .5)
            path = [(x0 + 3.4, y, H + .8), (x0 + 1.1 + off, y, H - .4), (x0 + off, y + q.uniform(-.2, .2), H - D * .25), (x0 + off + .15, y + q.uniform(-.3, .3), H - D * .6), (x0 + off - (.5 if t == 2 else -.2), y, L)]
            P(m, "Ice", sweep(path, ov(2 * r, 2 * r * q.uniform(.8, 1.1), 8), [.7, .95, .85, q.uniform(.6, .8), 1.25 if t == 2 else .12], 2))
        P(m, "Snow", loft([[(x0 + 6, y, zt + .4), (x0 + .4 + .5 * math.sin(y), y, zt + .5), (x0 + .6, y, zt + 1.4), (x0 + 3, y, zt + 2.3), (x0 + 6, y, zt + 2.2)] for y in [-hw - .8 + (2 * hw + 1.6) * k / 9 for k in range(10)]]))
        for k in range(16):
            y = -hw + 2 * hw * (k + q.random()) / 16; L = q.uniform(1.6, 4.5); P(m, "Ice", sk.lathe([(0, -L), (.1, -L * .55), (.3, 0)], 6, caps=False), (x0 + q.uniform(-.5, .8), y, zt - q.uniform(1.0, 2.4)))
    solid(m, "Ice", (10, 38, 44), (47.4, 0, 21))
    P(m, "IceDeep", sk.lathe([(11.5, 0), (11.4, .22), (10.6, .34), (0, .36)], 28, caps=False), (49, 0, -.02))        # замёрзшая чаша внизу; к дороге не выходит за 38
    for k in range(9): y = -15 + k * 3.7; P(m, "Ice", kit.lumpy(sk.lathe([(1.7, 0), (1.5, .7), (.9, 1.5), (0, 1.9)], 9, caps=False), .2, .7, k), (41.8 + q.uniform(-.6, .6), y + q.uniform(-.8, .8), 0))
    # ледяная арка над дорогой: две сросшиеся ветви, снизу сосульки (концы выше 36), сверху снег
    A, B, zc = 47.5, 26.5, 16.0; N = 34; c = lambda i, da=0, db=0: V(((A + da) * math.cos(PI * i / N), 0, zc + (B + db) * math.sin(PI * i / N)))
    def strand(y0, r, amp, ph, da):
        secs = []
        for i in range(N + 1):
            p = c(i, da, da); t = (c(min(i + 1, N)) - c(max(i - 1, 0))).normalized(); nrm = V((-t.z, 0, t.x)); nrm = -nrm if nrm.z < 0 else nrm; k = 1 + .35 * (abs(i / N - .5) * 2) ** 2 + .1 * math.sin(i * 1.9 + ph); y = y0 + amp * math.sin(i * .37 + ph)
            secs.append([p + nrm * (r * k * .72 * math.sin(a) * (1 + .1 * math.sin(3 * a + i))) + V((0, y + r * k * 1.25 * math.cos(a) * (1 + .08 * math.sin(2 * a + i * .8)), 0)) for a in [2 * PI * j / 10 for j in range(10)]])
        return secs
    for y0, r, amp, ph, da in ((-3.4, 4.3, 1.2, 0, 2.2), (4.6, 3.5, 1.4, 2, 2.8), (0, 2.4, 3.5, 4, .6)): P(m, "IceArch", loft(strand(y0, r, amp, ph, da)))
    P(m, "ArchSnow", loft([[c(i, 4.6, 4.6) + V((0, -6.3 + .8 * math.sin(i), -.3)), c(i, 6.0, 6.0) + V((0, -5.6 + .8 * math.sin(i), 0)), c(i, 7.0 + .4 * math.sin(i * 1.3), 7.0) + V((0, 0, 0)), c(i, 6.0, 6.0) + V((0, 6.0 + .7 * math.sin(i * .7), 0)), c(i, 4.8, 4.8) + V((0, 6.6 + .7 * math.sin(i * .7), -.3)), c(i, 4.2, 4.2)] for i in range(4, N - 3)]))
    for sy in (-1, 1):                                                              # застывшие струи по бокам арки
        for k in range(38):
            x = -41 + 82 * (k + q.uniform(.1, .9)) / 38; t = math.acos(max(-1, min(1, x / (A + 3.5)))); zt = zc + (B + 4.6) * math.sin(t); u = zc + B * math.sqrt(max(0, 1 - (x / A) ** 2)); L = min(q.uniform(3.5, 9.5), zt - 36.6 if abs(x) < 33 else 99); r = q.uniform(.5, 1.05)
            y = sy * (9.0 + q.uniform(-.3, .9)); P(m, "IceArch" if k % 4 else "IceDeep", sweep([(x, y - sy * 2.6, zt + .2), (x, y, zt - .7), (x + q.uniform(-.2, .2), y + sy * .15, zt - L * .5), (x, y - sy * .1, zt - L)], ov(2 * r, 1.7 * r, 7), [.6, 1, .75, .08], 2))
    for k in range(58):
        x = q.uniform(-37, 37); u = zc + B * math.sqrt(1 - (x / A) ** 2) + .6; L = min(q.uniform(1.5, 6.5), max(.9, u - 36.4)); r = .16 + L * .07
        P(m, "IceArch", sk.lathe([(0, -L), (r * .35, -L * .6), (r, 0), (r * .9, .9)], 6, caps=False), (x, q.uniform(-7, 7.5), u))
    for k, (x, y) in enumerate([(39, -26), (40, 22), (-39, -12), (-40, 30), (39, 44), (-39, -40)]):
        for j in range(5):
            h = q.uniform(1.8, 4.6) * (1.2 if j == 0 else .8); r = .22 + h * .1; P(m, "Crystal", sk.lathe([(r * .7, -.3), (r, h * .45), (r * .85, h * .78), (0, h)], 6), (x + (q.uniform(-1.1, 1.1) if j else 0), y + (q.uniform(-1.1, 1.1) if j else 0), 0), (q.uniform(-.45, .45) * (j > 0), q.uniform(-.45, .45) * (j > 0), q.random()))
    TARGET[m] = (127, 186, 66); NOTES[m] = "Ледяной водопад: дорога между скалами под ледяной аркой (низ над осью 42, сосульки выше 36), проход шире 80. Crystal в игре заменяют 8 кристаллов CrystalNode. Арка без столкновений."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 3. Деревня оленеводов (~55 км)
def pole(m, a, b, r, n=6, r2=None): trunk(m, "Pole", a, b, r, n, None, r2)
def chum(m, x, y, r, h, face, seed):
    """чум: шкуры внахлёст тремя поясами, жерди, расшитая кромка, полог; face — куда смотрит вход"""
    N = 9; n = N * 3; T = lambda a, q, z, o=0: (x + math.cos(a) * (q + o), y + math.sin(a) * (q + o), z)
    R0 = lambda z: r * (1 - z / (h * 1.045))
    def skirt(z0, z1, o0, o1, mat, wav):
        secs = []
        for z, o, w in ((z0 - wav * .5, o0 + .02, 1), (z0 + .25, o0 + .1, 1), ((z0 + z1) / 2, (o0 + o1) / 2, 0), (z1, o1, 0)):
            secs.append([T(2 * PI * k / n + face, R0(z) * (1 if k % 3 == 0 else .955), z + (wav * math.sin(k * 2.1 + seed) * w), o) for k in range(n)])
        P(m, mat, loft(secs, caps=False))
    skirt(.15, h * .36, .22, .12, "Hide", .12); skirt(h * .33, h * .64, .2, .1, "HideDark", .18); skirt(h * .61, h * .93, .18, .06, "Hide", .16)
    for z, w, mt in ((h * .315, .34, "Red"), (h * .285, .2, "Cream"), (h * .6, .3, "Red")):           # тесьма по кромке
        P(m, mt, loft([[T(2 * PI * k / n + face, R0(zz) * (1 if k % 3 == 0 else .955), zz, .25 + e) for k in range(n)] for zz, e in ((z - w / 2, -.08), (z - w / 2, .06), (z + w / 2, .06), (z + w / 2, -.08))], caps=False))
    for k in range(n):                                                          # зубцы орнамента
        a = 2 * PI * (k + .5) / n + face; z = h * .225
        if abs((a - face + PI) % (2 * PI) - PI) < .32: continue
        nx = V((math.cos(a), math.sin(a), r / h)).normalized(); e = nx.to_track_quat('Y', 'Z').to_euler(); P(m, "Cream", plate([(-.42, -.4), (.42, -.4), (0, .42)], .07, r=.015), V(T(a, R0(z) * .967, z, .2)), e)
    for k in range(N):
        a = 2 * PI * k / N + face + PI / N * 0; tw = .14; top = h + 3.0 + .9 * math.sin(k * 2.3 + seed); s = (top - h * .97) / h; pole(m, T(a, R0(h * .8), h * .8, -.05), (x - math.cos(a + tw) * r * s, y - math.sin(a + tw) * r * s, top), .19, 7, .13)
    P(m, "Rope", ring(R0(h * .955) + .3, .13, 14, 6), (x, y, h * .955)); P(m, "Rope", ring(R0(h * .955) + .28, .13, 14, 6), (x, y, h * .955 + .24))
    # вход: тёмный проём, косяки-жерди, откинутый полог с каймой
    d = V((math.cos(face), math.sin(face), 0)); s = V((-d.y, d.x, 0)); sl = V((-d.x * r / h, -d.y * r / h, 1)).normalized(); nrm = V((d.x, d.y, r / h)).normalized()
    M = Matrix((s, -nrm, sl)).transposed().to_euler(); o = V((x, y, 0)) + d * r
    P(m, "DenDark", plate([(-1.35, 0), (1.35, 0), (1.05, 4.6), (0, 5.3), (-1.05, 4.6)], .1), o + nrm * .42 + sl * .1, M)
    for e in (-1, 1): pole(m, o + s * e * 1.45 + nrm * .45 - sl * .1, o + s * e * 1.05 + nrm * .45 + sl * 5.0, .15)
    pole(m, o - s * 1.5 + nrm * .55 + sl * 4.95, o + s * 1.5 + nrm * .55 + sl * 4.95, .13)
    P(m, "HideDark", loft([[o + s * u + nrm * (.58 + b) + sl * z for u, b in ((1.0 + w * 0, .1), (1.5, .22), (2.0 + w, .08), (2.6 + w, .2), (2.6 + w, .08), (2.0 + w, -.04), (1.5, .1), (1.0, -.02))] for z, w in ((.1, .5), (1.6, .35), (3.4, .1), (4.9, -.5))]))
    P(m, "Red", loft([[o + s * (u + w) + nrm * (.58 + b) + sl * z for u, b in ((2.5, .05), (2.5, .25), (2.75, .25), (2.75, .05))] for z, w in ((.1, .5), (1.6, .35), (3.4, .1), (4.9, -.5))]))
    # снег и камни по низу
    secs = [[T(2 * PI * k / 24, r, 0, a) [:2] + (z * (1 + .3 * math.sin(k * 1.3 + seed)) * (.35 if abs((2 * PI * k / 24 - face + PI) % (2 * PI) - PI) < .3 else 1),) for k in range(24)] for a, z in ((1.7, -.05), (1.1, .5), (.35, .95), (-.3, 1.0))]; P(m, "Snow", loft(secs, caps=False))
    for k in range(7):
        a = face + .55 + k * .82; P(m, "Rock", rock(.55 + .15 * math.sin(k * 3), (1.2, 1.2, .8), k + int(seed * 10), 14), T(a, r, .35, 1.2))
    for t in (0, 1, 2, 3, 4): pillar(m, "Fabric", (x, y, h * t / 6), R0(h * t / 6 + h / 12), h / 6)
def herder(m, x, y, z, rot, mat, up=False):
    """оленевод в малице: капюшон с мехом, рукавицы"""
    M = Matrix.Rotation(rot, 3, 'Z'); C = V((x, y, z)); A = lambda mt, bm, p=(0, 0, 0), e=(0, 0, 0): P(m, mt, bm, C + M @ V(p), (M @ Euler(e).to_matrix()).to_euler()); el = lambda w, d, h, dy=0: [(a, b + dy, h) for a, b in ov(w, d, 14, 2.6)]
    for s in (-1, 1): A("Leather", loft([el(.72, 1.0, 0, -.12), el(.74, 1.0, .25, -.1), el(.66, .7, .5), el(.66, .66, 1.3)]), (s * .45, 0, 0))
    A(mat, loft([el(2.0, 1.45, 1.1), el(1.9, 1.3, 2.0), el(1.75, 1.15, 3.0), el(1.7, 1.05, 3.7), el(1.1, .85, 4.15)])); A("Fur", loft([el(2.14, 1.6, .95), el(2.2, 1.66, 1.15), el(2.06, 1.5, 1.36)])); A("Red", loft([el(2.0, 1.42, 1.62), el(2.0, 1.42, 1.8)])); A("Leather", loft([el(1.86, 1.27, 2.5), el(1.84, 1.25, 2.72)])); A("Gold", rbox(.36, .08, .3, .03), (0, -.64, 2.61))
    for s in (-1, 1):
        h = [(s * .72, 0, 3.75), (s * 1.12, 0, 3.2), (s * 1.18, -.25, 2.4), (s * .95, -.75, 2.0)] if not up or s < 0 else [(s * .72, 0, 3.75), (s * 1.2, -.1, 3.7), (s * 1.65, -.2, 4.2), (s * 1.75, -.25, 4.9)]
        A(mat, sweep(h, ov(.62, .6, 10), [1.1, 1.05, .95, .9], 3)); e = V(h[-1]) - V(h[-2]); e.normalize(); A("Fur", sweep([V(h[-1]) - e * .1, V(h[-1]) + e * .14], ov(.7, .7, 10), None, 1)); A("Red", sweep([V(h[-1]) + e * .1, V(h[-1]) + e * .4, V(h[-1]) + e * .7], ov(.6, .5, 10, 2.4), [.85, 1, .7], 2))
    A(mat, kit.sphere(.88, 16, 10, (1, .98, 1.04)), (0, .1, 4.85)); A("Fur", rot_x(ring(.66, .2, 16, 7)), (0, -.62, 4.8)); A("Skin", kit.sphere(.62, 14, 9, (1, .8, 1)), (0, -.38, 4.8))
    for s in (-1, 1): A("Coal", kit.sphere(.075, 8, 6, (1, .6, 1.35)), (s * .22, -.86, 4.9)); A("Red", kit.sphere(.1, 8, 5, (1, .35, .7)), (s * .36, -.78, 4.68))
    A("Skin", kit.sphere(.09, 8, 6), (0, -.9, 4.76)); A("Coal", rod([(-.16, -.84, 4.56), (0, -.88, 4.5), (.16, -.84, 4.56)], .025, 5, 2)); solid(m, "Fabric", (1.9, 1.3, 5.2), (x, y, z + 2.6), (0, 0, rot))
def herders_village():
    m = "HerdersVillage"; q = random.Random(31); MESH_SOLID[m] = {}
    PALETTE["Pole"] = ((134, 98, 68), "Wood"); PALETTE["Skin"] = ((226, 172, 132), "SmoothPlastic"); PALETTE["Fur"] = ((238, 234, 226), "Fabric")
    for x, y, r, h, sd in ((66, -20, 7.5, 15, 1.0), (88, 6, 8.5, 17, 2.0), (64, 26, 6.5, 13, 3.0)): chum(m, x, y, r, h, math.atan2(4 - y, 66 - x) if x > 80 else (2.45 if y < 0 else -2.6), sd)
    # костёр с котлом на треноге
    fx, fy = 70.0, 4.0
    for k in range(10): a = 2 * PI * k / 10; P(m, "Stone", rock(.72, (1.15, 1, .85), k + 3, 14), (fx + math.cos(a) * 2.35, fy + math.sin(a) * 2.35, .25))
    P(m, "Ash", sk.lathe([(2.2, 0), (1.9, .22), (.6, .34), (0, .36)], 16, caps=False), (fx, fy, 0))
    for k in range(6): a = 2 * PI * k / 6 + .3; trunk(m, "Bark", (fx + math.cos(a) * 1.75, fy + math.sin(a) * 1.75, .25), (fx + math.cos(a + .3) * .25, fy + math.sin(a + .3) * .25, 1.5), .24, 8)
    for k in range(9): a = k * 2.4; d = .35 * math.sqrt(k); P(m, "Ember", rock(.42, (1.1, 1, .8), k, 12, .1), (fx + math.cos(a) * d, fy + math.sin(a) * d, .62 + .12 * (k % 3)))
    P(m, "Ember", rock(.3, (1, 1, 1), 40, 12), (fx, fy, 1.75))
    top = V((fx, fy, 6.6))
    for k in range(3): a = 2 * PI * k / 3 + .5; pole(m, (fx + math.cos(a) * 3.0, fy + math.sin(a) * 3.0, 0), top - V((math.cos(a) * .35, math.sin(a) * .35, -.6)), .15)
    P(m, "Rope", ring(.36, .1, 10, 6), top - V((0, 0, .05))); bar(m, "Iron", top - V((0, 0, .1)), (fx, fy, 4.55), .05, 6); P(m, "Iron", rod([(fx - .95, fy, 3.5), (fx - .8, fy, 4.3), (fx, fy, 4.65), (fx + .8, fy, 4.3), (fx + .95, fy, 3.5)], .06, 6, 4))
    P(m, "Iron", sk.lathe([(.35, 2.35), (.8, 2.5), (1.02, 2.95), (.98, 3.4), (.9, 3.55), (1.06, 3.62), (1.06, 3.72), (.92, 3.72), (.88, 3.5), (0, 3.48)], 18), (fx, fy, 0)); P(m, "Soup", sk.lathe([(.9, 3.52), (0, 3.56)], 14, caps=False), (fx, fy, 0)); solid(m, "Rock", (3.6, 3.6, .9), (fx, fy, .4)); pillar(m, "Metal", (fx, fy, 2.4), 1.0, 1.3)
    for a in (.6, 2.6, 4.4):                                                       # скамьи: половина бревна на чурках, сверху шкура
        c = V((fx + math.cos(a) * 6.2, fy + math.sin(a) * 6.2, 0)); t = V((-math.sin(a), math.cos(a), 0)); n_ = V((math.cos(a), math.sin(a), 0))
        P(m, "Bark", loft([[c + t * u + n_ * (.75 * k * math.cos(b)) + V((0, 0, 1.15 - .62 * k * math.sin(b))) for b in [PI * j / 7 for j in range(8)]] for u, k in ((-2.9, .9), (-2.75, 1), (2.75, 1), (2.9, .9))]))
        for u in (-1.8, 1.8): trunk(m, "Bark", c + t * u - n_ * .6 + V((0, 0, .35)), c + t * u + n_ * .6 + V((0, 0, .35)), .36, 9)
        P(m, "HideDark", loft([[c + t * (u + .12 * math.sin(3 * j)) + n_ * w + V((0, 0, z)) for j, (w, z) in enumerate(((-.95, .75), (-.82, 1.12), (0, 1.3), (.82, 1.12), (.95, .75), (.86, .75), (.7, 1.05), (0, 1.14), (-.7, 1.05), (-.86, .75)))] for u in (-1.3, 0, 1.2)])); solid(m, "Wood", (1.5, 5.6, 1.25), c + V((0, 0, .6)), (0, 0, a))
    # тотем у дороги: три резные морды, крылья, рога
    tx, ty = 47.0, -4.0; P(m, "Bark", sk.lathe([(1.5, -.2), (1.35, .4), (1.2, 1.2), (1.2, 19.4), (1.05, 19.8), (0, 19.9)], 16), (tx, ty, 0)); pillar(m, "Wood", (tx, ty, 0), 1.4, 20)
    for z, mt in ((2.2, "Red"), (7.6, "Cream"), (13.0, "Blanket"), (18.4, "Red")): P(m, mt, sk.lathe([(1.24, -.3), (1.4, -.22), (1.4, .22), (1.24, .3)], 16, caps=False), (tx, ty, z)); [P(m, "Rope", ring(1.27, .1, 16, 6), (tx, ty, z + e)) for e in (-.42, .42)]
    for i, (z, mt, bk) in enumerate(((4.7, "Blanket", "snout"), (10.1, "Red", "beak"), (15.6, "HideDark", "bear"))):
        X = tx - 1.05; A = lambda mt2, bm, p, e=(0, 0, 0): P(m, mt2, bm, V((X, ty, z)) + V(p), e)
        A(mt, rbox(.5, 2.1, 2.3, .22, 2), (0, 0, .35))                                     # лицевая маска
        for s in (-1, 1):
            A("Cream", sk.lathe([(.4, 0), (.42, .08), (.3, .16), (0, .17)], 12, caps=False), (-.2, s * .52, .75), (0, -PI2, 0)); A("Coal", sk.lathe([(.19, .1), (.17, .24), (0, .26)], 10, caps=False), (-.2, s * .48, .72), (0, -PI2, 0))
            A("Bark", rbox(.42, 1.0, .26, .08), (-.3, s * .55, 1.3), (s * (.3 if i == 0 else -.3 if i == 1 else .1), 0, 0)); A(mt if i != 1 else "Yellow", sk.lathe([(.42, 0), (.36, .3), (.12, .8), (0, .84)], 8) if i != 2 else kit.sphere(.42, 10, 7, (.6, 1, 1)), (.5, s * .95, 1.45), (s * -.35, 0, 0))
        if bk == "beak": A("Yellow", loft([[(-a, w * c_, zz + hh * d_) for c_, d_ in ((-1, .3), (0, 1), (1, .3), (.6, -.5), (0, -.7), (-.6, -.5))] for a, w, zz, hh in ((.1, .42, .15, .42), (.7, .32, .1, .34), (1.2, .16, -.12, .2), (1.4, .03, -.45, .05))]), (0, 0, 0))
        else:
            A("Cream" if i == 0 else "Hide", rbox(.9, .95, .72, .2, 2), (-.45, 0, .02)); A("Coal", rbox(.22, .5, .3, .09), (-.92, 0, .24)); A("Coal", rbox(.1, .8, .12, .03), (-.88, 0, -.18)); [A("Cream", sk.lathe([(0, -.34), (.09, 0)], 6), (-.86, s * .28, -.2)) for s in (-1, 1)]
    for s in (-1, 1):                                                                # крылья над верхней мордой
        for k in range(5): a = .3 - k * .25; d = V((0, s * math.cos(a), math.sin(a))); o = V((tx + .1 + k * .07, ty, 12.55 - k * .12)); board(m, ("Red", "Trim", "Blanket", "Trim", "Red")[k], o + d * .8, o + d * (6.0 - k * .55), .8, .18, (1, 0, 0))
        b = V((tx, ty + s * .55, 19.5)); H = [b, b + V((0, s * 1.4, 1.3)), b + V((-.2, s * 2.6, 3.4)), b + V((-.3, s * 2.9, 5.4))]; P(m, "Antler", sweep(H, ov(.6, .6, 9), [1.1, .9, .65, .2], 4))
        for p, e in ((H[1], (-.3, -s * .3, 2.0)), (H[1].lerp(H[2], .55), (-.6, s * 1.5, 1.3)), (H[2], (-.2, -s * .9, 1.7)), (b + V((0, s * .8, .7)), (-1.5, s * .4, .9))): p = V(p); P(m, "Antler", sweep([p, p + V(e) * .6 + V((0, 0, .1)), p + V(e)], ov(.4, .4, 7), [1, .75, .25], 3))
    drift(m, tx, ty, 5, 5, .8, 3)
    # загон: столбы, жерди, калитка к деревне, кормушка и сено
    kx, ky, kr = 96.0, -22.0, 12.0; n = 16; pt = lambda k, z=0: V((kx + math.cos(2 * PI * k / n) * kr, ky + math.sin(2 * PI * k / n) * kr, z))
    for k in range(n):
        if k != 8: trunk(m, "Bark", pt(k, -.2), pt(k, 4.7), .34, 9, None, .3); cap(m, pt(k).x, pt(k).y, 4.65, .32)
        if k in (7, 8): continue
        for z in (1.3, 2.6, 3.9): pole(m, pt(k, z + q.uniform(-.1, .1)) - (pt(k + 1) - pt(k)) * .06, pt(k + 1, z + q.uniform(-.1, .1)) + (pt(k + 1) - pt(k)) * .06, .15)
        solid_ab(m, "Wood", pt(k, 2.2), pt(k + 1, 2.2), .5, 4.4)
    g0 = pt(7); gd = V((-.95, .3, 0)).normalized()                                            # калитка распахнута наружу
    for z in (1.1, 3.7): pole(m, g0 + V((0, 0, z)), g0 + gd * 4.3 + V((0, 0, z)), .14)
    pole(m, g0 + gd * .4 + V((0, 0, 1.1)), g0 + gd * 4.1 + V((0, 0, 3.7)), .11); [pole(m, g0 + gd * u + V((0, 0, .8)), g0 + gd * u + V((0, 0, 4.0)), .13) for u in (.35, 4.1)]
    for i, (x, y, r) in enumerate(((103, -14.5, .3), (101.5, -31, -.4), (91, -30.5, .7))):          # тюки сена
        P(m, "Straw", rbox(3.0, 1.7, 1.5, .22, 2), (x, y, .75), (0, 0, r)); e = V((math.cos(r), math.sin(r), 0))
        for u in (-.75, .75): P(m, "Rope", rbox(.14, 1.78, 1.58, .05), V((x, y, .75)) + e * u, (0, 0, r))
        P(m, "Snow", snow_pad(2.6, 1.5, .3, i, 12), (x, y, 1.46), (0, 0, r)); solid(m, "Fabric", (3, 1.7, 1.6), (x, y, .8), (0, 0, r))
    for s in (-1, 1): board(m, "Wood", (94.5, -13.2 + s * .55, 1.35), (99.5, -13.2 + s * .55, 1.35), .9, .16, (0, 1, s * .4)); 
    board(m, "Wood", (94.5, -13.2, .95), (99.5, -13.2, .95), .9, .16); [board(m, "DarkWood", (x, -14.1, .45), (x, -12.3, .45), .9, .3, (1, 0, 0)) for x in (95.2, 98.8)]; P(m, "Straw", snow_pad(4.6, .9, .6, 3, 14), (97, -13.2, 1.25)); solid(m, "Wood", (5, 1.7, 1.7), (97, -13.2, .85))
    # лавка торговца: доски прилавка — TraderCounter, навес из шкур, меха, весы, корзины
    sx, sy = 50.0, 16.0
    for k in range(3): board(m, "TraderCounter", (sx - .85 + k * .85, sy - 3.9, 3.35), (sx - .85 + k * .85, sy + 3.9, 3.35), .82, .24)
    for k in range(4): board(m, "TraderCounter", (sx - .95, sy - 3.5, .45 + k * .78), (sx - .95, sy + 3.5, .45 + k * .78), .74, .16, (1, 0, 0))
    for y in (-3.4, 0, 3.4): board(m, "DarkWood", (sx - 1.08, sy + y, .1), (sx - 1.08, sy + y, 3.2), .4, .2, (1, 0, 0)); board(m, "DarkWood", (sx + .9, sy + y, .1), (sx + .9, sy + y, 3.2), .4, .3, (1, 0, 0))
    solid(m, "Wood", (2.6, 7.8, 3.5), (sx, sy, 1.75))
    for s in (-1, 1):
        for dx, h in ((-1.7, 8.0), (4.4, 6.6)): trunk(m, "Bark", (sx + dx, sy + s * 4.6, -.2), (sx + dx, sy + s * 4.6, h + .35), .27, 9); pillar(m, "Wood", (sx + dx, sy + s * 4.6, 0), .3, 7)
        pole(m, (sx - 2.6, sy + s * 4.6, 8.15), (sx + 5.2, sy + s * 4.6, 6.35), .2)
    for dx, h in ((-1.7, 8.1), (4.4, 6.75)): pole(m, (sx + dx, sy - 5.4, h), (sx + dx, sy + 5.4, h), .19)
    f = lambda x, y: 8.3 - (x + 2.6) * .228 - .45 * math.sin(PI * (x + 1.7) / 6.1) * (1 if -1.7 < x < 4.4 else 0) - .12 * math.cos(y * 1.35)
    P(m, "Hide", loft([[(sx + x, sy + y, f(x, y) + .12) for x in (-2.7, -1.7, 0, 1.4, 2.8, 4.4, 5.2)] + [(sx + x, sy + y, f(x, y)) for x in (5.2, 4.4, 2.8, 1.4, 0, -1.7, -2.7)] for y in [-5.1 + 10.2 * k / 12 for k in range(13)]]))
    for k in range(12):                                                             # зубчатая кромка навеса
        y = sy - 4.68 + k * .85; P(m, "Red" if k % 2 else "Cream", plate([(-.42, 0), (.42, 0), (.42, -.45), (0, -.95), (-.42, -.45)], .07, r=.02), (sx - 2.72, y, 8.38), (0, 0, PI2))
    P(m, "Snow", loft([[(sx + x, sy + y, f(x, y) + .1) for x in (-1.6, 0, 1.4, 2.8, 4.8)] + [(sx + x, sy + y, f(x, y) + e * k2) for x, e in ((4.9, .3), (2.8, .75), (1.4, .85), (0, .75), (-1.7 + .4 * math.sin(y), .3))] for y, k2 in ((-4.6, .4), (-3.6, 1), (-1.6, 1.1), (.4, .95), (2.4, 1.1), (3.8, 1), (4.7, .4))]))
    for i, (y, mt) in enumerate(((-3.0, "HideDark"), (-2.2, "Fur"), (-2.6, "Hide"))):              # скатанные меха
        z = 3.47 + .36 + (.62 if i == 2 else 0); P(m, mt, sk.lathe([(.2, 0), (.38, .05), (.4, .9), (.4, 1.7), (.3, 1.8), (.3, 1.7), (.16, 1.7), (.16, 1.78), (0, 1.78)], 12), (sx - .9, sy + y, z), (0, PI2, 0)); P(m, "Rope", sk.lathe([(.42, .5), (.45, .57), (.42, .64)], 12, caps=False), (sx - .9, sy + y, z), (0, PI2, 0))
    c = V((sx - .2, sy - .3, 3.47)); P(m, "Gold", sk.lathe([(.5, 0), (.46, .1), (.1, .2), (.07, 1.5), (.12, 1.6), (0, 1.7)], 12), c); P(m, "Gold", rod([c + V((0, -1.0, 1.42)), c + V((0, 0, 1.6)), c + V((0, 1.0, 1.55))], .05, 6, 3))   # весы
    for y, z in ((-1.0, .35), (1.0, .5)):
        P(m, "Gold", sk.lathe([(.12, 0), (.42, .12), (.46, .2), (.4, .2), (0, .08)], 12), c + V((0, y, z))); [bar(m, "Gold", c + V((math.cos(a) * .42, y + math.sin(a) * .42, z + .18)), c + V((0, y, z + 1.06)), .02, 4) for a in (0, 2.1, 4.2)]
    P(m, "Coal", sk.lathe([(.16, 0), (.16, .22), (.08, .26), (.08, .34), (0, .34)], 8), c + V((0, -1.0, .43)))
    for y, r in ((1.9, .62), (3.1, .55)):                                                   # корзины с ягодой и рыбой
        P(m, "Straw", sk.lathe([(r * .7, 0), (r * .95, .35), (r, .7), (r * 1.1, .74), (r * 1.1, .86), (r * .9, .86), (r * .85, .6), (0, .6)], 14), (sx - .1, sy + y, 3.47)); P(m, "Pole", rod([(sx - .1, sy + y - r, 4.2), (sx - .1, sy + y - r * .7, 4.95), (sx - .1, sy + y + r * .7, 4.95), (sx - .1, sy + y + r, 4.2)], .06, 6, 4))
        if r > .6: [P(m, "Red", kit.sphere(.13, 7, 5), (sx - .1 + math.cos(k * 2.4) * .11 * math.sqrt(k) * 1.3, sy + y + math.sin(k * 2.4) * .11 * math.sqrt(k) * 1.3, 4.13 + .06 * (k % 3))) for k in range(14)]
    fish = lambda p, a, s=1.0: (P(m, "FishSilver", loft([[V(p) + Matrix.Rotation(a, 3, 'Z') @ V((w * u * s, d * v * s, z * s)) for u, v in ov(1, 1, 8)] for z, w, d in ((-1.0, .06, .12), (-.8, .16, .34), (-.35, .26, .52), (.2, .22, .46), (.65, .1, .2), (.8, .05, .16), (1.08, .04, .52))])), [P(m, "Coal", kit.sphere(.05 * s, 6, 4), V(p) + Matrix.Rotation(a, 3, 'Z') @ V((e * .1 * s, -.06 * s, -.74 * s))) for e in (-1, 1)])
    for k in range(3): fish((sx - .15 + k * .13, sy + 3.0 + k * .12, 4.55), k * .9, .7)
    for k, mt in enumerate(("HideDark", "Fur", "Hide")): c = V((sx + 4.35, sy - 2.8 + k * 2.6, 6.3)); P(m, mt, plate([(-.9, 0), (-.5, .15), (.5, .15), (.9, 0), (.75, -1.3), (1.1, -2.7), (.6, -2.4), (0, -3.3), (-.6, -2.4), (-1.1, -2.7), (-.75, -1.3)], .12, r=.03), c, (0, 0, PI2))   # шкуры на жерди
    herder(m, sx + 2.4, sy + .2, 0, -PI2, "CoatBlue"); lamp(m, sx - 1.75, sy - 3.4, 7.9, .9); P(m, "Rope", rod([(sx - 1.7, sy - 3.4, 8.1), (sx - 1.7, sy - 3.4, 7.8)], .05, 5, 1)); barrel(m, sx - .4, sy + 6.0, 0, 2.8, .95); pillar(m, "Wood", (sx - .4, sy + 6, 0), .95, 2.8); snow_line(m, [(sx - 1.3, sy + y, 0) for y in (-3.6, -1.5, .8, 3.4)], 1.2, .5, 2)
    # вешала с рыбой
    rx, ry = 56.0, 34.0
    for s in (-1, 1):
        for e in (-1, 1): pole(m, (rx + e * 1.8, ry + s * 4, -.1), (rx - e * .25, ry + s * 4, 6.6), .19)
        solid(m, "Wood", (3.2, .4, 6), (rx, ry + s * 4, 3))
    for z, x in ((6.05, 0), (3.6, -.95), (3.6, .95)): pole(m, (rx + x, ry - 4.7, z), (rx + x, ry + 4.7, z), .15)
    for k in range(8): fish((rx, ry - 3.3 + k * .94, 4.85), PI2 + q.uniform(-.4, .4), .95); P(m, "Rope", kit.box(.05, .05, .4), (rx, ry - 3.3 + k * .94, 5.95))
    for k in range(4): fish((rx - .95, ry - 2.6 + k * 1.7, 2.45), PI2 + q.uniform(-.4, .4), .85); P(m, "Rope", kit.box(.05, .05, .4), (rx - .95, ry - 2.6 + k * 1.7, 3.45))
    # нарты у чума и второй оленевод у загона
    def narta(p):
        for s in (-1, 1):
            P(p, "Pole", sweep([(-3.6, s * .9, .1), (0, s * .9, .1), (2.8, s * .9, .12), (3.8, s * .85, .6), (4.1, s * .7, 1.3)], ov(.16, .3, 8, 3), None, 3)); [board(p, "Wood", (x, s * .88, .15), (x, s * .72, 1.35), .3, .16, (1, 0, 0)) for x in (-2.4, -.6, 1.2)]; board(p, "Wood", (-3.3, s * .72, 1.4), (2.7, s * .72, 1.4), .22, .2)
        for k in range(7): board(p, "Wood", (-2.9 + k * .85, -1.0, 1.55), (-2.9 + k * .85, 1.0, 1.55), .66, .13)
        P(p, "Pole", rod([(4.05, -.7, 1.25), (4.25, 0, 1.3), (4.05, .7, 1.25)], .1, 7, 4)); P(p, "HideDark", rbox(2.4, 1.8, .9, .3, 2), (-1.6, 0, 2.0)); P(p, "Hide", rbox(1.6, 1.6, .6, .22, 2), (.7, 0, 1.9)); [P(p, "Rope", rbox(.12, 1.9, .98, .05), (x, 0, 2.0)) for x in (-2.2, -1.0)]
    proto("_narta", narta); stamp(m, "_narta", (78, 24, 0), (0, 0, 2.5)); solid(m, "Wood", (7.4, 2.2, 2.4), (78, 24, 1.2), (0, 0, 2.5)); stamp(m, "_narta", (77, -33, .1), (0, 0, .35)); solid(m, "Wood", (7.4, 2.2, 2.4), (77, -33, 1.2), (0, 0, .35))
    herder(m, 81.6, -26.6, 0, -2.3, "CoatRed")
    for i, (x, y) in enumerate(((42.0, -14.0), (42.0, 26.0))): trunk(m, "Bark", (x, y, -.2), (x, y, 8.4), .36, 9); cap(m, x, y, 8.35, .36); pole(m, (x + .4, y, 7.6), (x - 2.0, y, 7.6), .17); pole(m, (x, y, 6.2), (x - 1.3, y, 7.55), .12); lamp(m, x - 1.4, y, 7.5, 1.05); pillar(m, "Wood", (x, y, 0), .4, 8)
    for x, y, a, b, h, sd in ((80, 33, 12, 7, 1.4, 1), (108, 4, 8, 12, 1.8, 2), (68, -37, 12, 6, 1.4, 3), (57, 40, 9, 5, 1, 4), (46, 8, 4, 5, .5, 5), (98, 22, 8, 9, 1.4, 6)): drift(m, x, y, a, b, h, sd)
    TARGET[m] = (72, 80, 26); NOTES[m] = "Деревня: 3 чума, костёр (Ember — Campfire), тотем у дороги, загон с центром (96, -22), лавка (TraderCounter — LandmarkTrader), вешала с рыбой, нарты, два оленевода."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 4. Ледокол во льду (~75 км)
def icebreaker():
    m = "Icebreaker"; q = random.Random(41); MESH_SOLID[m] = {"IceBlock": "Precise"}
    PALETTE["IceBlock"] = ((186, 224, 244), "Ice"); PALETTE["Stripe"] = ((238, 236, 228), "Metal"); PALETTE["Skin"] = ((226, 172, 132), "SmoothPlastic")
    cx = 64.0; B0, deck = 14.0, 15.0
    def beam(y):
        if y < -26: t = min(1.0, (-26 - y) / 38); return B0 * max(.05, math.sqrt(1 - t * t))
        return B0 * (1 - .25 * (y - 44) / 16) if y > 44 else B0
    prof = [(1.0, deck + 1.3), (1.0, 11.2), (1.0, 7.6), (.985, 4.4), (.96, 1.6), (.86, -1.6), (.5, -4.6), (0, -6)]           # доля ширины, высота: от борта к килю
    Mb = Matrix.Translation((0, -8, 0)) @ Matrix.Rotation(R(-7), 4, 'X') @ Matrix.Translation((0, 8, 0)) @ Matrix.Translation((0, 0, 1.5))
    Ms = Matrix.Translation((cx, 0, 0)) @ Matrix.Rotation(R(-4), 4, 'Y') @ Matrix.Translation((-cx, 0, 0))
    def S(M, mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), ax=None):                                # деталь на корпусе: ставится в осях корабля и кренится вместе с ним
        X = M @ Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4(); P(m, mat, bm, X.translation, X.to_euler(), ax=ax)
    sb = lambda M, mt, size, loc: solid(m, mt, size, M @ V(loc), M.to_3x3())
    def brd(M, mat, a, b, w, t, up=(0, 0, 1)): board(m, mat, M @ V(a), M @ V(b), w, t, M.to_3x3() @ V(up))
    def br(M, mat, a, b, r, n=6): bar(m, mat, M @ V(a), M @ V(b), r, n)
    # обшивка поясами внахлёст: каждый лист чуть перекрывает нижний, стыки листов закрыты планками с заклёпками
    def hull(M, y0, y1, cut):
        """cut — у какого края разлом (y); там листы рваные, видно рёбра и палубы"""
        n = max(6, round((y1 - y0) / 4)); ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]; ds = 1 if cut == y1 else -1
        for s in (-1, 1):
            for i in range(len(prof) - 1):
                (f0, z0), (f1, z1) = prof[i], prof[i + 1]; mat = "HullDark" if i < 2 else "HullRed"; o = .16 if i % 2 == 0 else 0; torn = q.uniform(-1.6, 2.2) * ds
                Y = [y + (torn if abs(y - cut) < .1 else 0) for y in ys]
                fl = lambda y, f: max(.12, f * (1 - max(0, (-40 - y) / 24) * .55 * (1 - max(0, min(1, (prof[i][1] + 6) / 14)))))
                P(m, mat, loft([[M @ V((cx + s * (beam(min(y, 60)) * f + e), y, z)) for f, z, e in ((f0, z0, o + .04), (f1, z1 - .12, o + .04), (f1, z1 - .12, o - .2), (f0, z0, o - .2))] for y in Y]))
            P(m, "Stripe", loft([[M @ V((cx + s * (beam(y) + e), y, z)) for z, e in ((7.75, .1), (7.75, .24), (7.3, .24), (7.3, .1))] for y in ys]))     # белая ватерлиния
            P(m, "HullDark", loft([[M @ V((cx + s * (beam(y) + e), y, z)) for z, e in ((deck + 1.25, -.35), (deck + 1.5, -.35), (deck + 1.5, .4), (deck + 1.25, .4))] for y in ys]))     # планширь
            for i, y in enumerate(ys[1:-1]):
                if i % 2: continue
                p = [M @ V((cx + s * (beam(y) * f + .24), y, z)) for f, z in ((1, deck + 1), (1, 7.9))]; d = Matrix.Rotation(math.atan2(beam(y + .5) - beam(y - .5), 1) * -s, 3, 'Z'); P(m, "HullDark", rbox(.1, .5, (p[0] - p[1]).length, .03), (p[0] + p[1]) / 2, (M.to_3x3() @ d).to_euler())
                p = [M @ V((cx + s * (beam(y) * f + .24), y, z)) for f, z in ((.995, 7.2), (.965, 1.4))]; P(m, "HullRed", rbox(.1, .5, (p[0] - p[1]).length, .03), (p[0] + p[1]) / 2, (M.to_3x3() @ d @ Matrix.Rotation(s * -.06, 3, 'Y')).to_euler())
            for y in [y0 + 8 + k * 8.0 for k in range(int((y1 - y0 - 10) / 8) + 1)]:                          # иллюминаторы
                a = math.atan2(beam(y + .5) - beam(y - .5), 1); r3 = M.to_3x3() @ Matrix.Rotation(-s * a, 3, 'Z') @ Matrix.Rotation(s * PI2, 3, 'Y'); p = M @ V((cx + s * (beam(y) + .1), y, 10.2)); e = r3.to_euler()
                P(m, "Steel", sk.lathe([(.98, 0), (.98, .16), (.86, .24), (.68, .24), (.64, .06)], 14, caps=False), p, e); P(m, "Window" if int(y) % 3 else "DenDark", sk.lathe([(.7, .1), (0, .14)], 14, caps=False), p, e)
        # палуба: доски поперёк шага секций, ватервейс
        for i in range(n):
            a, b = ys[i], ys[i + 1]; w0, w1 = beam(a) - .3, beam(b) - .3
            if min(w0, w1) < 1.5: continue
            P(m, "HullDark", loft([[M @ V((cx + s * w, y, z)) for s, z in ((-1, deck), (1, deck), (1, deck + .28), (-1, deck + .28))] for y, w in ((a, w0), (b, w1))])) if min(w0, w1) < B0 - .5 or i in (0, n - 1) else None
        lo, hi = max(y0, -34), min(y1, 46)
        for k in range(14):
            x = cx - 12.6 + k * 1.94; brd(M, "Deck", (x, lo + (q.uniform(-1.5, 1.2) if cut == y0 else 0), deck + .22), (x, hi + (q.uniform(-1.2, 1.5) if cut == y1 else 0), deck + .22), 1.88, .3)
        for s in (-1, 1):                                                                 # леера
            pts = [y for y in ys if beam(y) > 1.5][::2]; [br(M, "Steel", (cx + s * (beam(y) - .1), y, deck + 1.4), (cx + s * (beam(y) - .1), y, deck + 3.6), .08, 5) for y in pts]
            for z in (2.6, 3.6): P(m, "Steel", rod([M @ V((cx + s * (beam(y) - .1), y, deck + z)) for y in pts], .07, 5, 1))
    hull(Mb, -64, -8, -8); hull(Ms, 8, 60, 8)
    # форштевень и клык ледокола
    P(m, "HullDark", loft([[Mb @ V((cx + a, y - .6 + b, z)) for a, b in ((-.7, 1.2), (-.5, -.3), (0, -.75), (.5, -.3), (.7, 1.2))] for z, y in ((deck + 1.7, -64.6), (11, -64.4), (7, -63.6), (2, -60.5), (-2.5, -55), (-5.5, -47))])); 
    P(m, "HullDark", loft([[Ms @ V((cx + s * w, 60 + e, z)) for s, e in ((-1, 0), (1, 0), (1, .4), (-1, .4))] for z, w in ((deck + 1.3, 10.6), (7.5, 10.5), (1, 10.1), (-3, 7))]))
    # разлом: шпангоуты, палубы, переборки, рваные края и трубы
    for M, y, d in ((Mb, -8, -1), (Ms, 8, 1)):
        yb = y + d * 4.2                                                                   # переборка в глубине
        S(M, "Rib", kit.box(2 * B0 - .5, .2, 17), (cx, yb, 6.6))
        for x in range(-12, 13, 3): S(M, "HullDark", kit.box(.22, .3, 17), (cx + x, yb - d * .22, 6.6))
        for z in (3.6, 11.8): S(M, "HullDark", kit.box(2 * B0 - .6, .34, .3), (cx, yb - d * .26, z))
        for k in range(3):                                                                 # шпангоуты по обводу
            yy = y + d * (.5 + k * 1.5)
            for s in (-1, 1): P(m, "Rib", loft([[M @ V((cx + s * (B0 * f - e), yy + g, z)) for e, g in ((.25, -.14), (1.05, -.14), (1.05, .14), (.25, .14))] for f, z in prof[1:6]]))
        for z, nx in ((1.45, 0), (8.6, 1)):                                                   # настилы: нижний трюм и твиндек
            S(M, "HullDark", rbox(2 * B0 - 1, .5, .6, .05), (cx, y + d * .9, z - .3)); S(M, "HullDark", kit.box(2 * B0 - 1, .4, .5), (cx, y + d * 3.4, z - .35))
            for k in range(13): L = q.uniform(-1.4, .7); brd(M, "Deck", (cx - 12.4 + k * 2.06, y - d * L * (.8 if z > 5 else .3), z), (cx - 12.4 + k * 2.06, yb - d * .1, z), 1.98, .22)
        for k in range(16):                                                                # рваная сталь по кромке борта
            s = (-1, 1)[k % 2]; z = 1.8 + (k // 2) * 1.85; f = 1 if z > 7.6 else .98; h = q.uniform(.7, 1.3); L = q.uniform(.9, 2.6); bend = q.uniform(-1.1, .7)
            P(m, "HullDark" if z > 7.6 else "HullRed", loft([[M @ V((cx + s * (B0 * f + .02 + e + bnd), y + d * .4 - d * u, z + v)) for v, e in ((-hh, -.08), (-hh * .9, .1), (hh, .1), (hh, -.08))] for u, hh, bnd in ((0, h, 0), (L * .5, h * .7, bend * .25), (L, .05, bend))]))
        for x, z, r, mt in ((-9, 7.4, .3, "Rust"), (-7.6, 7.6, .2, "Steel"), (6, 14.0, .34, "Rust"), (9.6, 13.7, .2, "Steel"), (2, 7.5, .24, "Rust")):       # трубы вдоль борта
            e = q.uniform(-1.6, .6); br(M, mt, (cx + x, yb, z), (cx + x, y - d * e, z), r, 9); S(M, mt, sk.lathe([(r * 1.35, -.14), (r * 1.35, .14)], 9), (cx + x, y + d * 2.2, z), (PI2, 0, 0))
        for x in (-10.5, -3, 4, 11): P(m, "Coal", rod([M @ V((cx + x, y + d * 1.5, 14.5)), M @ V((cx + x + .2, y - d * .1, 13.2)), M @ V((cx + x - .3, y - d * .5, 11.8 - abs(x) * .1)), M @ V((cx + x + .1, y - d * .3, 10.6 - abs(x) * .1))], .09, 5, 4))
        S(M, "Yellow", rbox(1.5, .16, 1.9, .04), (cx - 4.4, yb - d * .34, 4.9)); S(M, "Coal", kit.box(1.0, .1, .5), (cx - 4.4, yb - d * .44, 5.3)); S(M, "Red", rbox(.7, .5, 1.5, .1), (cx + 5, yb - d * .5, 5.2)); S(M, "Rust", rbox(3.0, .2, 5.4, .1), (cx + .3, yb - d * .3, 4.6)); S(M, "Steel", rot_x(ring(.5, .09, 14, 6)), (cx + .3, yb - d * .5, 4.6))
        sb(M, "Metal", (2 * B0 - .6, .6, 17), (cx, yb, 6.6)); sb(M, "Wood", (2 * B0 - 1, 4.2, .7), (cx, y + d * 2.1, 1.2)); sb(M, "Wood", (2 * B0 - 1, 4.2, .6), (cx, y + d * 2.1, 8.4))
        for s in (-1, 1): sb(M, "Metal", (.7, 4.6, 17), (cx + s * (B0 - .3), y + d * 2.1, 7.5))
    for M, y0, y1 in ((Mb, -64, -12), (Ms, 12, 60)):
        n = 8 if M is Mb else 3
        for k in range(n): a, b = y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n; w = max(beam(a), beam(b)) * .97 if M is Ms else (beam(a) + beam(b)) / 2; sb(M, "Metal", (2 * w, b - a, 18), (cx, (a + b) / 2, 6.4))
    # надстройка: два яруса с окнами в рамах, дверями, трапом и поручнями
    def tier(y0, y1, w, z0, h, nw, first):
        S(Ms, "Trim", rbox(2 * w, y1 - y0, h, .25, 2), (cx, (y0 + y1) / 2, z0 + h / 2)); S(Ms, "Steel", rbox(2 * w + 1.6, y1 - y0 + 1.6, .4, .1), (cx, (y0 + y1) / 2, z0 + h)); S(Ms, "Red", rbox(2 * w + .1, y1 - y0 + .1, .5, .06), (cx, (y0 + y1) / 2, z0 + .35))
        def win(p, e, ww, hh):
            r3 = Euler(e).to_matrix(); X = lambda a, b, c: V(p) + r3 @ V((a, b, c)); S(Ms, "Window", kit.box(ww, .12, hh), p, e)
            for s in (-1, 1): S(Ms, "Steel", kit.box(.18, .3, hh + .36), X(s * (ww / 2 + .08), 0, 0), e); S(Ms, "Steel", kit.box(ww + .1, .3, .18), X(0, 0, s * (hh / 2 + .08)), e)
        for k in range(nw):
            x = cx - w + 2 * w * (k + .5) / nw
            if first and abs(x - cx) < 1.8: continue
            win((x, y0 - .02, z0 + h * .6), (0, 0, 0), 2 * w / nw - (1.6 if first else .7), h * .3)
        for s in (-1, 1):
            for k in range(3 if first else 2): win((cx + s * (w + .02), y0 + (y1 - y0) * (k + .7) / (3 if first else 2.2), z0 + h * .6), (0, 0, PI2), 1.8, h * .24)
    tier(29, 43, 11.5, deck + .3, 8.2, 5, True); tier(29.8, 38.5, 9, deck + 8.9, 5.8, 7, False)
    S(Ms, "Steel", rbox(2.7, .2, 5.3, .06), (cx, 28.95, deck + 3.0)); S(Ms, "Yellow", rbox(2.3, .2, 4.9, .08), (cx, 28.86, deck + 3.0)); S(Ms, "Window", kit.box(.9, .1, .9), (cx, 28.74, deck + 4.4)); S(Ms, "Steel", rod([(cx + .8, 28.75, deck + 2.5), (cx + .8, 28.45, deck + 2.6), (cx + .8, 28.45, deck + 3.1), (cx + .8, 28.75, deck + 3.2)], .06, 6, 3))
    for a, b, z in ((12.1, 28.4, deck + 8.7), (9.6, 29.2, deck + 14.9)):                               # поручни ярусов
        ye = 43.6 if a > 11 else 39.1; pts = [(cx - a, ye), (cx - a, b), (cx, b), (cx + a, b), (cx + a, ye)]
        for h in (1.0, 1.9): [br(Ms, "Steel", (*p, z + h), (*r_, z + h), .07, 5) for p, r_ in zip(pts, pts[1:])]
        for p, r_ in zip(pts, pts[1:]): [br(Ms, "Steel", (p[0] + (r_[0] - p[0]) * t, p[1] + (r_[1] - p[1]) * t, z), (p[0] + (r_[0] - p[0]) * t, p[1] + (r_[1] - p[1]) * t, z + 1.9), .06, 5) for t in (0, .5)]
    S(Ms, "Snow", loft([[(cx + x, y, deck + 15.1 + h) for x, h in ((-9.4, 0), (-9.7, .4), (-7, 1.0), (0, 1.25), (7, 1.0), (9.7, .4), (9.4, 0))] for y in (29.4, 30.2, 34, 38, 39)])); S(Ms, "Snow", loft([[(cx + x, y, deck + 8.7 + h) for x, h in ((-11.6, 0), (-11.8, .4), (-8, .9), (0, 1.0), (8, .9), (11.8, .4), (11.6, 0))] for y in (39.3, 40, 42, 43.4)]))
    for s in (-1, 1):                                                                   # шлюпки на балках, спасательные круги
        y = 36.0; x = cx + s * 13.4; S(Ms, "Yellow", loft([[(x + a * w, y + u, deck + 3.7 + z) for a, z in ((-1, 1.0), (-.85, .1), (-.4, -.7), (0, -.95), (.4, -.7), (.85, .1), (1, 1.0))] for u, w in ((-4.0, .15), (-3.0, .8), (-1.2, 1.2), (1.4, 1.2), (3.0, .85), (3.8, .3))])); S(Ms, "Canvas", loft([[(x + a * w, y + u, deck + 4.65 + z) for a, z in ((-1.06, 0), (-.9, .2), (0, .75), (.9, .2), (1.06, 0))] for u, w in ((-3.9, .2), (-3.0, .8), (-1.2, 1.2), (1.4, 1.2), (3.0, .85), (3.7, .35))])); 
        for u in (-2.6, 2.6): S(Ms, "Steel", rod([(cx + s * 11.6, y + u, deck + .4), (cx + s * 11.9, y + u, deck + 5.4), (cx + s * 12.6, y + u, deck + 6.6), (x, y + u, deck + 6.6)], .16, 7, 4)); br(Ms, "Rope", (x, y + u, deck + 6.6), (x, y + u, deck + 4.9), .05, 5)
        c = (cx + s * 4.6, 28.8, deck + 2.6); S(Ms, "Red", rot_x(ring(.78, .24, 18, 7)), c); [S(Ms, "Trim", kit.box(.5, .54, .3), (c[0] + math.cos(k * PI2) * .78, c[1], c[2] + math.sin(k * PI2) * .78), (0, -k * PI2 - PI2, 0)) for k in range(4)]
    # труба, мачта с радаром, маяк
    S(Ms, "Yellow", loft([[(cx + a, 43.5 + b + (z - 9) * .07, deck + z) for a, b in ov(5.4 * w, 6.4 * w, 18)] for z, w in ((8.6, 1.06), (9.4, 1.0), (15.0, .95), (15.2, .9))])); S(Ms, "Red", loft([[(cx + a, 43.5 + b + (z - 9) * .07, deck + z) for a, b in ov(5.4 * w, 6.4 * w, 18)] for z, w in ((15.1, .97), (17.4, .955))])); S(Ms, "Coal", loft([[(cx + a, 43.5 + b + (z - 9) * .07, deck + z) for a, b in ov(5.4 * w, 6.4 * w, 18)] for z, w in ((17.3, 1.0), (18.6, 1.0), (18.6, .85), (17.9, .84))]))
    [S(Ms, "Steel", sk.lathe([(.5, 0), (.5, 1.0), (.4, 1.0)], 10), (cx + e, 44.2, deck + 17.9)) for e in (-1.1, 1.1)]
    S(Ms, "Steel", sk.lathe([(.6, 0), (.5, .2), (.34, 1), (.26, 15), (.2, 17.6)], 10), (cx, 32, deck + 15.2)); br(Ms, "Steel", (cx - 3.6, 32, deck + 26.4), (cx + 3.6, 32, deck + 26.4), .12, 6); br(Ms, "Steel", (cx, 36.5, deck + 15.4), (cx, 32.1, deck + 27), .13, 6)
    S(Ms, "Trim", rbox(4.6, .5, .6, .14, 2), (cx, 31.2, deck + 23.6), (0, 0, .35)); S(Ms, "Steel", sk.lathe([(.4, 0), (.4, .5), (.2, .8)], 10), (cx, 31.2, deck + 22.6)); S(Ms, "Steel", kit.box(.4, 1.4, .2), (cx, 31.6, deck + 22.6))
    for s in (-1, 1): S(Ms, "Window", kit.sphere(.42, 10, 6), (cx + s * 3.4, 32, deck + 25.9)); S(Ms, "Coal", sk.lathe([(.5, 0), (.3, .3), (0, .34)], 10), (cx + s * 3.4, 32, deck + 26.1)); br(Ms, "Coal", (cx + s * 3.5, 32, deck + 26.4), (cx + s * 11, 42, deck + 8.8), .045, 4)
    p = Ms @ V((cx, 32, deck + 33.6)); beacon_lamp(m, p.x, p.y, p.z, 1.1)
    # палуба носа: кран, лебёдка, люк, груз под брезентом
    S(Mb, "Yellow", sk.lathe([(1.9, 0), (1.9, .5), (1.4, .8), (1.3, 5.4), (1.5, 5.6), (1.5, 6.2), (0, 6.3)], 16), (cx, -26, deck + .3)); S(Mb, "Yellow", rbox(2.6, 2.6, 2.2, .2, 2), (cx + 1.6, -25.6, deck + 7.2)); S(Mb, "Window", kit.box(1.6, .1, 1.1), (cx + 1.8, -26.94, deck + 7.5))
    a, b = V((cx - .5, -26, deck + 7.0)), V((cx - .5, -44, deck + 16.5)); d = (b - a); up = V((0, 9.5, 18)).normalized()
    for sx, k in ((-.55, 0), (.55, 0), (0, 1.3)): br(Mb, "Yellow", a + V((sx, 0, 0)) + up * k, b + V((sx * .5, 0, 0)) + up * k * .4, .17, 6)
    for i in range(9): t0, t1 = i / 9, (i + 1) / 9; f = lambda t, sx, k: a + d * t + V((sx * (1 - .5 * t), 0, 0)) + up * k * (1 - .6 * t); [br(Mb, "Yellow", f(t0, sx, 0), f((t0 + t1) / 2, 0, 1.3), .07, 5) for sx in (-.55, .55)]; [br(Mb, "Yellow", f((t0 + t1) / 2, 0, 1.3), f(t1, sx, 0), .07, 5) for sx in (-.55, .55)]
    br(Mb, "Coal", (cx - .5, -26, deck + 9.6), b, .06, 5); h = Mb @ b; bar(m, "Coal", h, h - V((0, 0, 6)), .06, 5); P(m, "Yellow", rbox(.8, .5, 1.1, .12), h - V((0, 0, 6.3))); P(m, "Steel", rod([h - V((0, 0, 6.8)), h - V((0, 0, 7.4)), h - V((.5, 0, 7.9)), h - V((.1, 0, 8.4)), h - V((-.5, 0, 8.0))], .13, 7, 4))
    S(Mb, "HullDark", rbox(9, 8, 1.4, .12), (cx, -16, deck + .9)); [S(Mb, "Rust", rbox(8.6, 1.8, .2, .05), (cx, -19 + k * 2, deck + 1.7)) for k in range(4)]
    S(Mb, "Snow", loft([[(cx + x * w, y, deck + .3 + h) for x, h in ((-1, 0), (-1.02, .5), (-.6, 1.1), (0, 1.3), (.6, 1.0), (1.02, .5), (1, 0))] for y, w in ((-58, 3.6), (-54, 6.8), (-48, 9.6), (-42, 11), (-37, 10.6), (-34, 9))]))
    S(Mb, "Steel", sk.lathe([(1.0, -1.7), (1.0, -1.5), (.6, -1.45), (.6, 1.45), (1.0, 1.5), (1.0, 1.7)], 14), (cx + 7.4, -28, deck + 1.5), (0, PI2, 0)); S(Mb, "Rope", sk.lathe([(.62, -1.4), (.9, -1.3), (.9, 1.3), (.62, 1.4)], 14, caps=False), (cx + 7.4, -28, deck + 1.5), (0, PI2, 0)); S(Mb, "GunMetal", rbox(4.4, 1.6, .5, .08), (cx + 7.4, -28, deck + .5))
    for s in (-1, 1):                                                                   # якоря в клюзах
        y = -51.0; x = cx + s * (beam(y) + .15); an = math.atan2(beam(y + .5) - beam(y - .5), 1); r3 = Matrix.Rotation(-s * an, 3, 'Z'); X = lambda a, b, c: V((x, y, 11.6)) + r3 @ V((s * a, b, c)); S(Mb, "Steel", rbox(.3, 1.7, 1.7, .3, 2), X(.05, 0, 0), r3.to_euler()); br(Mb, "Coal", X(.35, 0, .2), X(.45, 0, -3.0), .2, 8)
        for e in (-1, 1): S(Mb, "Coal", loft([[X(.45 + g, e * u, zz + w_) for g, w_ in ((-.2, -.25), (.2, -.25), (.2, .25), (-.2, .25))] for u, zz in ((0, -3.0), (.8, -2.7), (1.3, -1.9), (1.35, -1.4))]))
    # лёд: взломанное поле из плит, торосы у бортов
    P(m, "IceDeep", kit.box(47, 149, .8), (cx, 0, .45)); solid(m, "Ice", (48, 150, 1.7), (cx, 0, .35)); xs = [40, 46.5, 52, 58.5, 64, 70, 76, 82, 88]; n = 20; J = {}
    for i in range(len(xs)):
        for k in range(n + 1): J[i, k] = V((xs[i] + (q.uniform(-1.6, 1.6) if 0 < i < len(xs) - 1 else q.uniform(-1, .8) * (1 if i else .4)), -75 + 150 * k / n + (q.uniform(-2, 2) if 0 < k < n else 0), 0))
    for i in range(len(xs) - 1):
        for k in range(n):
            c4 = [J[i, k], J[i + 1, k], J[i + 1, k + 1], J[i, k + 1]]; c = sum(c4, V()) / 4
            if abs(c.x - cx) < 9 and abs(c.y) > 14 and c.y > -52: continue
            z = 1.2 + q.uniform(-.07, .05); P(m, "Ice", loft([[V((p.x, p.y, 0)) + (c - p).normalized() * g + V((0, 0, h)) for p in c4] for h, g in ((.5, .16), (z - .1, .16), (z, .3))]))
    def shard(x, y, r, h, tilt, az, seed):
        g = random.Random(seed); o = [(r * g.uniform(.75, 1.1) * math.cos(a), h * .5 + h * .5 * g.uniform(.8, 1.1) * math.sin(a)) for a in [2 * PI * j / 6 + g.uniform(-.25, .25) for j in range(6)]]; P(m, "IceBlock", plate(o, g.uniform(.9, 1.7), r=.14), (x, y, .3), (tilt, 0, az))
    for k in range(44):
        s = -1 if k % 2 else 1; y = -62 + 124 * (k // 2 + q.uniform(0, 1)) / 22; w = beam(max(-63, y)) + q.uniform(1.4, 3.6); x = cx + s * w
        if s < 0 and abs(y) < 16 or abs(y) < 9 or x < 43.5: continue
        shard(x, y, q.uniform(1.6, 3.2), q.uniform(2.4, 5.2), q.uniform(.2, .75), PI2 * s + q.uniform(-.5, .5), k)
    for k in range(7): a = PI + PI * (k + .5) / 7; shard(cx + math.cos(a) * 7, -60 + math.sin(a) * 6, q.uniform(2, 3), q.uniform(3, 5.5), q.uniform(.3, .7), a + PI2, 80 + k)
    # на льду в разломе: сорванная палуба навесом, контейнер, бочки, бухта, катушка
    Md = Matrix.Translation((66, 0, 7.2)) @ Euler((0, R(27), R(7))).to_matrix().to_4x4()
    for k in range(6): brd(Md, "Deck", (-5.5 + q.uniform(-1.3, .4), -4.9 + k * 1.96, 0), (5.2 + q.uniform(-.8, 1.0), -4.9 + k * 1.96, 0), 1.9, .3)
    for x in (-3.6, 0, 3.8): S(Md, "HullDark", kit.box(.35, 12.4, .6), (x, 0, -.45))
    S(Md, "Snow", snow_pad(8, 9, .8, 3, 16), (.3, 0, .1)); sb(Md, "Wood", (10.6, 12, .8), (0, 0, -.2))
    bar(m, "HullDark", (69.5, -4.6, 1), (68.4, -4.2, 6.0), .3, 8); bar(m, "HullDark", (70.4, 4.4, 1), (69.4, 4.6, 5.6), .3, 8)
    def cont(p):                                                                       # контейнер с гофром и распахнутой дверью
        P(p, "Olive", kit.box(6.6, 3.5, .3), (0, 0, .25)); P(p, "Olive", kit.box(6.6, 3.5, .2), (0, 0, 3.7))
        for s in (-1, 1):
            P(p, "Olive", plate([(-3.3, 0), (3.3, 0), (3.3, 3.4), (-3.3, 3.4)], .12), (0, s * 1.62, .3)); [P(p, "Olive", rbox(.34, .16, 3.1, .06), (-2.85 + k * .63, s * 1.72, 2.0)) for k in range(10)]
            for x in (-3.25, 3.25): P(p, "HullDark", rbox(.36, .36, 3.7, .05), (x, s * 1.66, 1.95)); [P(p, "Steel", rbox(.46, .46, .34, .06), (x, s * 1.66, z)) for z in (.2, 3.72)]
        P(p, "Olive", rbox(.14, 3.2, 3.2, .04), (3.2, 0, 2.0)); [P(p, "Olive", rbox(.14, 1.62, 3.2, .04), (-3.3 - .75 * (s < 0) , s * (1.6 + .6 * (s < 0)), 2.0), (0, 0, 0 if s > 0 else 1.0)) for s in (-1,)]; P(p, "Olive", rbox(.14, 1.6, 3.2, .04), (-3.2, .82, 2.0)); [P(p, "Steel", sk.lathe([(.05, 0), (.05, 3.0)], 6), (-3.32, y, .5)) for y in (.4, 1.2)]; P(p, "DenDark", kit.box(.1, 1.6, 3.2), (-3.0, -.8, 2.0)); P(p, "Snow", snow_pad(6.2, 3.3, .5, 2, 14), (0, 0, 3.78))
    proto("_cont", cont); stamp(m, "_cont", (72.5, -1.2, 1.15), (0, 0, 1.35)); solid(m, "Metal", (6.7, 3.6, 4), (72.5, -1.2, 3.1), (0, 0, 1.35))
    for x, y, mt, r3 in ((61.6, -4.6, "Drum", 0), (62.2, -2.2, "Red", 0), (76.6, 4.6, "Drum", 0), (77.8, 2.4, "Rust", 0)): drum(m, (x, y, 1.15), mat=mt); pillar(m, "Metal", (x, y, 1.1), 1.05, 3.1)
    drum(m, (62.6, 2.6, 2.2), (PI2, 0, .5), "Rust"); solid(m, "Metal", (2.0, 3.1, 2.0), (63.3, 1.3, 2.1), (0, 0, .5))
    for s in (-1, 1): P(m, "Rust", sk.lathe([(1.5, -.12), (1.5, .12)], 18), (67.2, 4.6 + s * .95, 2.65), (PI2, 0, 0))
    P(m, "Coal", sk.lathe([(1.0, -.85), (1.12, -.6), (1.12, .6), (1.0, .85)], 16, caps=False), (67.2, 4.6, 2.65), (PI2, 0, 0)); solid(m, "Wood", (3, 2.2, 3), (67.2, 4.6, 2.6)); [P(m, "Rope", ring(.95 - .06 * k, .14, 16, 6), (58.9, 4.6, 1.33 + .24 * k)) for k in range(3)]
    # волчье логово: сугроб с ледяным сводом, внутри темно, у входа кости
    wx, wy = 58.0, -70.0; f = V((-1, 0, 0)).lerp(V((0, -1, 0)), .16).normalized(); sd = V((-f.y, f.x, 0)); hump = snow_pad(19, 15, 7.4, 2.2, 26); P(m, "Snow", hump, (wx, wy, .3)); o = V((wx, wy, .9)) + f * 8.4
    pillar(m, "Snow", (wx + 1.5, wy, 0), 6.4, 6.5)
    arch = [(-3.1, 0), (-3.0, 1.8), (-2.2, 3.5), (0, 4.4), (2.2, 3.5), (3.0, 1.8), (3.1, 0)]
    P(m, "Snow", loft([[o + f * u + sd * (a * k) + V((0, 0, b * k)) for a, b in arch] + [o + f * u + sd * (a * k2) + V((0, 0, b * k2)) for a, b in arch[::-1]] for u, k, k2 in ((-5.0, 1.2, .8), (.6, 1.34, .8), (2.1, 1.18, .84), (2.4, 1.0, .9))]))
    P(m, "DenDark", loft([[o + f * u + sd * (a * k) + V((0, 0, b * k)) for a, b in arch] for u, k in ((1.35, .86), (1.5, .86))])); [P(m, "Ice", sk.lathe([(0, -L), (.08, -L * .5), (.2, .1)], 6, caps=False), o + f * 2.1 + sd * x + V((0, 0, z))) for x, z, L in ((-1.9, 3.2, 1.1), (-1.1, 3.65, 1.6), (-.2, 3.8, .9), (.7, 3.75, 1.7), (1.6, 3.4, 1.2))]
    for k, (u, v_, a) in enumerate(((4.4, -2.2, .3), (5.4, .6, 1.4), (4.0, 1.9, 2.4), (6.4, -1.2, 2.0))): c = o + f * u + sd * v_ + V((0, 0, .5)); e = V((math.cos(a), math.sin(a), .06)); P(m, "Cream", rod([c - e * .8, c, c + e * .8], .11, 7, 1)); [P(m, "Cream", kit.sphere(.2, 8, 5), c + e * (.85 * s) + V((-e.y, e.x, 0)) * (.13 * t)) for s in (-1, 1) for t in (-1, 1)]
    c = o + f * 3.6 + V((0, 0, .3)); [P(m, "Cream", rod([c + sd * (-.2 * s) + f * (k * .45), c + sd * (s * .9) + f * (k * .45) + V((0, 0, .7)), c + sd * (s * .55) + f * (k * .45) + V((0, 0, 1.5 - .1 * k))], .07, 6, 3)) for k in range(4) for s in (-1, 1)]; P(m, "Cream", rod([c - f * .3, c + f * 1.8], .13, 7, 1))
    for x, y, a, b, h, sd_ in ((46, -40, 8, 14, 1.2, 1), (45, 44, 7, 16, 1.4, 2), (84, 20, 8, 20, 1.6, 3), (84, -36, 8, 22, 1.8, 4)): P(m, "Snow", snow_pad(a, b, h, sd_, 18), (x, y, 1.0))
    TARGET[m] = (52, 156, 52); NOTES[m] = "Ледокол во льду: ось x = 64, нос к -Y задран. Посередине разлом: можно войти, видны палубы и шпангоуты. DenDark у (51, -71) — логово. Beacon на мачте."
    AUDIT_SKIP[m] = {"floating", "zfight"}

ALL = {"WeatherStation": weather_station, "FrozenFalls": frozen_falls, "HerdersVillage": herders_village, "Icebreaker": icebreaker}
ONLY = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else list(ALL)
for k in ALL:
    if k in ONLY: ALL[k]()
if __name__ == "__main__":
    os.makedirs(kit.OUT, exist_ok=True)
    if not os.environ.get("SHARD"): json.dump({"mesh": MESH_SOLID, "box": SOLID}, open(os.path.join(kit.OUT, "collide.json"), "w"), indent=0)
    for k, mm in MODELS.items(): print("RAW", k, sum(len(f.verts) - 2 for b in mm.values() for f in b.faces), len(mm), {r: sum(len(f.verts) - 2 for f in b.faces) for r, b in sorted(mm.items(), key=lambda t: -len(t[1].faces))})
    if os.environ.get("RAW"):                                                # быстрый просмотр: без оптимизации, проверок и FBX
        kit.has_tex = lambda mat: False; col = bpy.data.collections.new("L"); bpy.context.scene.collection.children.link(col)
        for s in seam_check(): print("SEAM ERR", s)
        for name, mats in MODELS.items():
            for mat, bm in mats.items():
                me = bpy.data.meshes.new(f"{name}_{mat}"); bm.to_mesh(me); me.materials.append(kit.material(mat)); me.polygons.foreach_set("use_smooth", [mat not in kit.RAW] * len(me.polygons)); me.set_sharp_from_angle(angle=R(50)); col.objects.link(bpy.data.objects.new(me.name, me))
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(kit.OUT, "raw_" + "_".join(MODELS) + ".blend")); sys.exit(0)
    build("Landmarks", kit.OUT)
