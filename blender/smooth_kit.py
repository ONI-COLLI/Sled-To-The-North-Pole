"""Гладкие версии примитивов kit.py: много сегментов, скруглённые рёбра, трубы и ленты по сглаженному пути.
Подключается ПОСЛЕ kit и sled_models: exec/импорт в пространство имён скрипта, см. sled_decor_models.py.
Вместе с kit.SMOOTH_ANGLE (сглаживание нормалей в finish) у моделей не видно граней."""
import math, bmesh
from mathutils import Vector, Matrix, noise
import kit

kit.SMOOTH_ANGLE = 62
_cyl, _sphere, _torus, _tube, _prism = kit.cyl, kit.sphere, kit.torus, kit.tube, kit.prism

def seg(r, lo=6, hi=32):
    """число сегментов окружности: отклонение от круга около 0,013 stud, дальше работает сглаживание нормалей"""
    t = 0.013 + 0.004 * r
    if r <= 2 * t: return lo
    return int(max(lo, min(hi, 2 * math.ceil(math.pi / math.acos(1 - t / r) / 2))))

def box(sx, sy, sz, bevel=0.0, segs=1):
    """одна фаска + взвешенные нормали выглядят как круглое ребро; совсем тонкое остаётся без фаски"""
    d = min(sx, sy, sz)
    if d < 0.09 or max(sx, sy, sz) < 0.2: return kit.box(sx, sy, sz, 0)
    return kit.box(sx, sy, sz, min(max(bevel, 0.12 * d), 0.4 * d), 1)

def bx(sx, sy, sz, bevel=0.0):
    return box(sx, sy, sz, bevel)

def cyl(r, h, n=12, r2=None, bevel=0.0):
    """тело вращения с фаской по краям (мелочь без неё)"""
    r2 = r if r2 is None else r2
    b = min(0.14 * max(r, r2), 0.2 * h)
    prof = []
    for rr, z, s in ((r, -h / 2, 1), (r2, h / 2, -1)):
        k = min(b, rr * 0.5)
        ends = [(rr - k, z), (rr, z + s * k)] if k > 0.018 else [(rr, z)]
        prof += ends if s > 0 else ends[::-1]
    return lathe(prof, seg(max(r, r2)))

def dome(r, h=None, n=None):
    """шляпка заклёпки или купол: основание на z = 0, низа нет"""
    h = r * 0.6 if h is None else h
    return lathe([(r, 0), (r * 0.72, h * 0.72), (0, h)], n or seg(r), caps=False)

def lathe(prof, n=None, caps=True):
    """вращение профиля [(радиус, z)] снизу вверх вокруг Z; концы закрываются"""
    n = n or seg(max(r for r, _ in prof))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    rings, s = [], [0.0]
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        s.append(s[-1] + math.hypot(r1 - r0, z1 - z0))
    for r, z in prof:                                   # радиус 0 — одна вершина, а не кольцо
        rings.append([bm.verts.new((0, 0, z))] * n if r < 0.012 else
                     [bm.verts.new((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), z)) for k in range(n)])
    R = max(r for r, _ in prof)
    for i in range(len(rings) - 1):
        for k in range(n):
            q = []
            for v, u, w in ((rings[i][k], s[i], k), (rings[i][(k + 1) % n], s[i], k + 1), (rings[i + 1][(k + 1) % n], s[i + 1], k + 1), (rings[i + 1][k], s[i + 1], k)):
                if all(v is not x[0] for x in q): q.append((v, u, w))
            if len(q) < 3: continue
            f = bm.faces.new([x[0] for x in q])
            for l, (_, u, w) in zip(f.loops, q): l[uv].uv = (u, min(w, n - w) / n * 2 * math.pi * R)   # туда и обратно: рисунок сходится без шва
    if caps:
        for ring in (rings[0][::-1], rings[-1]):
            if ring[0] is ring[1]: continue
            f = bm.faces.new(ring)
            for l in f.loops: l[uv].uv = (l.vert.co.x, l.vert.co.y)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def sphere(r, u=16, v=10, scale=(1, 1, 1)):
    n = seg(r * max(scale), 6, 28)
    if r * max(scale) > 0.28: n = 2 * round(n * 0.65)        # у шара виден весь контур, поэтому чуть плотнее труб
    return _sphere(r, n, max(4, n // 2), scale)

def torus(R, r, nu=20, nv=8):
    return _torus(R, r, seg(R, 10, 36), seg(r, 5, 12))

def ico(r, sub=2, scale=(1, 1, 1)):
    """огранённый кристалл: шестигранная призма с острыми концами и мягкими рёбрами"""
    sx, sy, sz = (r * k for k in scale)
    bm = bmesh.new()
    rows = []
    for z in (-0.45, 0.45):
        rows.append([bm.verts.new((sx * math.cos(k * math.pi / 3), sy * math.sin(k * math.pi / 3), z * sz)) for k in range(6)])
    lo, hi = bm.verts.new((0, 0, -sz)), bm.verts.new((0, 0, sz))
    for k in range(6):
        j = (k + 1) % 6
        bm.faces.new((rows[0][k], rows[0][j], rows[1][j], rows[1][k]))
        bm.faces.new((lo, rows[0][j], rows[0][k]))
        bm.faces.new((hi, rows[1][k], rows[1][j]))
    kit._bevel(bm, 0.09 * min(sx, sy), 1)
    return bm

def smooth_pts(pts, sub=5):
    """кривая через точки без выбросов: касательная ограничена соседними отрезками"""
    P = [Vector(p) for p in pts]
    if len(P) < 3: return P
    L = [(b - a).length for a, b in zip(P, P[1:])]
    T = [(P[1] - P[0]).normalized()] + [((P[i] - P[i - 1]).normalized() + (P[i + 1] - P[i]).normalized()).normalized() for i in range(1, len(P) - 1)] + [(P[-1] - P[-2]).normalized()]
    out = []
    for i, d in enumerate(L):
        a = min(d, 1.6 * L[i - 1]) if i else d
        b = min(d, 1.6 * L[i + 1]) if i + 1 < len(L) else d
        turn = T[i].angle(T[i + 1], 0)
        n = max(1, min(sub, 1 + int(math.degrees(turn) / 15)))
        for k in range(n):
            t = k / n
            out.append(P[i] * (2*t**3 - 3*t*t + 1) + T[i] * a * (t**3 - 2*t*t + t) + P[i + 1] * (3*t*t - 2*t**3) + T[i + 1] * b * (t**3 - t*t))
    return out + [P[-1]]

def sweep_round(pts, section, scales=None):
    """сечение вдоль пути, концы скруглены"""
    pts = [Vector(p) for p in pts]
    bm = bmesh.new(); uv = bm.loops.layers.uv.verify()
    cap = 0.45 * min(max(a for a, _ in section), max(b for _, b in section))
    cap = min(cap, 0.3 * (pts[1] - pts[0]).length, 0.3 * (pts[-1] - pts[-2]).length)
    d0, d1 = (pts[1] - pts[0]).normalized(), (pts[-1] - pts[-2]).normalized()
    sc = list(scales) if scales else [1.0] * len(pts)
    steps = ((0, .68), (1, 1))
    P = [pts[0] + d0 * cap * a for a, _ in steps] + pts[1:-1] + [pts[-1] - d1 * cap * a for a, _ in steps[::-1]]
    K = [sc[0] * k for _, k in steps] + sc[1:-1] + [sc[-1] * k for _, k in steps[::-1]]
    rings, prev, s = [], None, [0.0]
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        ref = prev if prev is not None else (Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 0, 1)))
        side = (ref - t * ref.dot(t)).normalized(); prev = side
        up = t.cross(side).normalized()
        rings.append([bm.verts.new(p + (side * a + up * b) * K[i]) for a, b in section])
        if i: s.append(s[-1] + (p - P[i - 1]).length)
    n = len(section)
    per = [0.0]
    for k in range(n):
        a, b = section[k], section[(k + 1) % n]; per.append(per[-1] + math.hypot(a[0] - b[0], a[1] - b[1]))
    per = [min(p, per[-1] - p) for p in per]            # туда и обратно: рисунок вокруг сечения сходится без шва
    for i in range(len(rings) - 1):
        for k in range(n):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k]))
            for l, c in zip(f.loops, ((s[i], per[k]), (s[i], per[k + 1]), (s[i + 1], per[k + 1]), (s[i + 1], per[k]))): l[uv].uv = c
    for ring in (rings[0][::-1], rings[-1]):
        bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def rsec(w, t, c=None):
    """прямоугольник с фасками; круглым его делает сглаживание нормалей. Крупные сечения — по 3 точки на угол"""
    c = min(w, t) * 0.32 if c is None else min(max(c, 0.2 * min(w, t)), 0.45 * min(w, t))
    out = []
    for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        big = c > 0.16
        for k in range(3 if big else 2):
            a = math.radians(a0 + k * (45 if big else 90))
            out.append((sx * (w / 2 - c) + c * math.cos(a), sy * (t / 2 - c) + c * math.sin(a)))
    return out

def tube(points, r, n=6, caps=True):
    k = seg(r, 5, 16)
    return sweep_round(smooth_pts(points), [(r * math.cos(2 * math.pi * i / k), r * math.sin(2 * math.pi * i / k)) for i in range(k)])

def prism(profile_xz, depth, round_=0.0):
    """плоская фигура со скруглённой кромкой; round_ — радиус скругления углов контура"""
    P = [Vector(p) for p in profile_xz]
    if round_ > 0:
        Q = []
        for i, p in enumerate(P):
            a, b = P[i - 1], P[(i + 1) % len(P)]
            da, db = min(round_, (a - p).length * .45), min(round_, (b - p).length * .45)
            s, e = p + (a - p).normalized() * da, p + (b - p).normalized() * db
            Q += [s * (1 - t) ** 2 + p * 2 * t * (1 - t) + e * t * t for t in (0, .33, .67, 1)]
        P = Q
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((p[0], -depth / 2, p[1])) for p in P])
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, depth, 0), verts=[g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rim = [e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6]
    short = min((P[i] - P[i - 1]).length for i in range(len(P)))
    bmesh.ops.bevel(bm, geom=rim, offset=min(depth * 0.3, 0.06, max(short, .02) * .8), offset_type='OFFSET', segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    return bm

def sheet(nu, nv, fn, thick):
    """полотно по функции fn(u, v) -> точка, с толщиной"""
    bm = bmesh.new()
    g = [[bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)
    return bm

def cushion(sx, sy, sz, puff=0.35, n=None):
    """мягкая подушка: скруглённая в плане, выпуклая сверху и снизу"""
    n = n or (4 if max(sx, sy) > 1.5 else 3)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=n, use_grid_fill=True)
    for v in bm.verts:
        x, y, z = v.co
        e = 5.0                                             # суперэллипсоид: почти коробка, но без единого ребра
        k = (abs(x) ** e + abs(y) ** e + abs(z) ** 2.6) ** (-1 / e) if max(abs(x), abs(y)) > 1e-6 else 1
        x, y, z = x * k, y * k, z * min(k, 1.0)
        edge = max(0.0, 1 - max(abs(x), abs(y)) ** 4)
        v.co = (x * sx / 2, y * sy / 2, z * sz / 2 * (1 - puff + puff * edge ** 0.6))
    return bm

def belt(path, normal, section):
    """замкнутая лента (гусеница, юбка): path — точки по кругу в плоскости с нормалью normal, section — [(наружу, вбок)]"""
    P = [Vector(p) for p in path]; N = Vector(normal).normalized(); n = len(P); c = sum(P, Vector()) / n
    bm = bmesh.new(); rings = []
    for i, p in enumerate(P):
        a, b = (p - P[i - 1]).normalized(), (P[(i + 1) % n] - p).normalized()
        o = a.cross(N) + b.cross(N); o.normalize()
        k = 1 / max(.5, o.dot(a.cross(N).normalized()))
        if sum((q - P[j - 1]).cross(N).dot(q - c) for j, q in enumerate(P)) < 0: o = -o
        rings.append([bm.verts.new(p + o * u * k + N * w) for u, w in section])
    m = len(section)
    for i in range(n):
        for k in range(m):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % m], rings[(i + 1) % n][(k + 1) % m], rings[(i + 1) % n][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def needles(m, put, mat, pts, r, count, ln=0.22, seed=1):
    """хвоя: тонкие иглы вокруг линии pts (мохнатый контур вместо гладкой трубы)"""
    import random
    rnd = random.Random(seed); bm = bmesh.new()
    P = [Vector(p) for p in pts]
    for _ in range(int(count * 0.75)):
        i = rnd.randrange(len(P) - 1); c = P[i].lerp(P[i + 1], rnd.random()); t = (P[i + 1] - P[i]).normalized()
        s = t.cross(Vector((0.3, 0.5, 0.8))).normalized(); u = t.cross(s); a = rnd.uniform(0, 2 * math.pi)
        o = (s * math.cos(a) + u * math.sin(a)); d = (o + t * rnd.uniform(0.2, 0.9)).normalized(); w = t.cross(d).normalized()
        b, L = c + o * r * 0.75, ln * rnd.uniform(0.7, 1.2); h = d.cross(w) * 0.028; w = w * 0.034
        v = [bm.verts.new(b + w), bm.verts.new(b - w * .5 + h), bm.verts.new(b - w * .5 - h), bm.verts.new(b + d * L)]
        for q in ((0, 1, 3), (1, 2, 3), (2, 0, 3)): bm.faces.new([v[k] for k in q])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    put(m, mat, bm, smooth=True)
