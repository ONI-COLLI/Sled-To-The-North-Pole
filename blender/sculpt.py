"""Скульптурные модели: форма задаётся полем расстояний (SDF), части сливаются плавно, без швов между шарами.
Поле -> плотная сетка (openvdb) -> упрощение до бюджета треугольников -> нормали берутся из исходного поля.
Так у сетки в 1–3 тыс. треугольников свет ложится, как у высокополигональной: изгибы плавные, мех и сколы видны.

Пример:
    body = U(ell((0, 0, 3), (1, 2, 1)), cone((0, -2, 3), (0, -3, 4), 0.7, 0.5), k=0.6)
    sculpt("Wolf", body, tris=1400, paint=lambda c, n: "WolfDark" if n.z > 0.6 else "WolfFur")
Нормали записываются в kit.NORMALS и ставятся в finish до экспорта."""
import math
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix, Euler
import kit

# ---------------------------------------------------------------- поля. Каждое — функция P(N,3) -> d(N)
def _v(a):
    return np.asarray(a, dtype=np.float64)

def ell(c, r, rot=(0, 0, 0)):
    """эллипсоид с полуосями r, повёрнутый на rot (радианы, XYZ)"""
    c, r = _v(c), _v(r)
    R = np.array(Euler(rot).to_matrix()).T
    def f(P):
        q = (P - c) @ R.T
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
    return f

def ball(c, r):
    c = _v(c)
    return lambda P: np.linalg.norm(P - c, axis=1) - r

def cone(a, b, ra, rb):
    """скруглённый конус (капсула с разными радиусами) от a до b"""
    a, b = _v(a), _v(b)
    ba = b - a; l2 = ba @ ba; rr = ra - rb; a2 = l2 - rr * rr; il2 = 1.0 / l2
    def f(P):
        pa = P - a
        y = pa @ ba; z = y - l2
        w = pa * l2 - np.outer(y, ba)
        x2 = np.einsum("ij,ij->i", w, w)
        y2 = y * y * l2; z2 = z * z * l2
        k = np.sign(rr) * rr * rr * x2
        d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - ra
        d1 = np.sqrt(x2 + z2) * il2 - rb
        d2 = np.sqrt(x2 + y2) * il2 - ra
        return np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))
    return f

def chain(pts, radii, k=0.0):
    """несколько конусов подряд (хвост, рог, ветка)"""
    fs = [cone(pts[i], pts[i + 1], radii[i], radii[i + 1]) for i in range(len(pts) - 1)]
    return U(*fs, k=k)

def rbox(c, s, r, rot=(0, 0, 0)):
    """коробка с половинами s и скруглением r"""
    c, s = _v(c), _v(s) - r
    R = np.array(Euler(rot).to_matrix()).T
    def f(P):
        q = np.abs((P - c) @ R.T) - s
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f

def U(*fs, k=0.3):
    """плавное объединение: k — ширина «перетекания» в studs"""
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            e = g(P)
            if k <= 0:
                d = np.minimum(d, e)
            else:
                h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
                d = e + (d - e) * h - k * h * (1 - h)
        return d
    return f

def cut(a, b, k=0.1):
    """a без b, с плавным краем: max(a, -b) = -min(-a, b)"""
    sm = U(lambda P: -a(P), b, k=k)
    return lambda P: -sm(P)

def inter(a, b, k=0.05):
    return cut(a, lambda P: -b(P), k)

def mirror_x(f):
    """симметрия: поле левой половины (x > 0) отражается на правую"""
    return lambda P: f(np.column_stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]]))

NOISE = [True]    # False — поле без мелкого шума (для нормалей): мех и шероховатость рисует текстура

class _Noise:
    """гладкий периодический шум: сумма синусов по случайным направлениям (быстро на numpy)"""
    def __init__(self, seed, n=24):
        rng = np.random.default_rng(seed)
        d = rng.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
        self.w = d * rng.uniform(0.6, 1.6, size=(n, 1)); self.p = rng.uniform(0, 2 * np.pi, n)
    def __call__(self, P, freq):
        return np.sin(P @ (self.w.T * freq) + self.p).sum(axis=1) / math.sqrt(len(self.p))

def fur(f, amp=0.05, freq=3.0, seed=1, stretch=(1, 1, 1), in_normals=False):
    """мех: мягкие пряди — шум, вытянутый вдоль stretch"""
    nz, st = _Noise(seed), _v(stretch)
    return lambda P: f(P) - (amp * (nz(P / st, freq) + 0.5 * nz(P / st * 2.3 + 5.0, freq)) if NOISE[0] or in_normals else 0)

def rough(f, amp=0.1, freq=1.0, seed=1, octaves=3, normal_octaves=1):
    """камень, кора, снег: многослойный шум; в нормали идут только крупные слои (normal_octaves)"""
    nzs = [_Noise(seed + i) for i in range(octaves)]
    def g(P):
        d = f(P)
        for i, nz in enumerate(nzs if NOISE[0] else nzs[:normal_octaves]):
            d = d - amp * 0.5 ** i * nz(P, freq * 2.1 ** i)
        return d
    return g

def facets(f, amp=0.15, freq=0.8, seed=1):
    """сколы камня: «гребни» шума с резкими краями, по ним свет рисует грани"""
    nz = _Noise(seed)
    return lambda P: f(P) + amp * np.abs(nz(P, freq))

def warp(f, fn):
    """искажение пространства: fn(P) -> P'"""
    return lambda P: f(fn(P))

# ---------------------------------------------------------------- сетка
def _mesh(f, lo, hi, h):
    lo = np.asarray(lo, float) - 2 * h; hi = np.asarray(hi, float) + 2 * h
    n = np.ceil((hi - lo) / h).astype(int) + 1
    xs = [lo[i] + h * np.arange(n[i]) for i in range(3)]
    X, Y, Z = np.meshgrid(*xs, indexing="ij")
    P = np.column_stack([X.ravel(), Y.ravel(), Z.ravel()])
    d = np.empty(len(P))
    for i in range(0, len(P), 400000):
        d[i:i + 400000] = f(P[i:i + 400000])
    import openvdb as vdb
    band = 3.0 * h
    g = vdb.FloatGrid(band)                      # снаружи рамки — «пусто», а не поверхность
    g.copyFromArray(np.clip(d, -band, band).reshape(n).astype(np.float32), tolerance=0.0)
    pts, tri, quad = g.convertToPolygons(0.0, 0.0)
    pts = np.asarray(pts) * h + lo
    return pts, np.asarray(tri), np.asarray(quad)

def build(f, lo, hi, tris, voxel=None, paint=None, refine=2):
    """поле -> {материал: BMesh}. lo/hi — рамка (studs). tris — бюджет треугольников на всю часть.
    paint(c: Vector центр грани, n: Vector нормаль) -> имя материала. keep — 0..1, насколько беречь контур при упрощении."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    if voxel is None:
        voxel = max(0.02, float(np.prod(hi - lo)) ** (1 / 3) / 110)
    pts, tri, quad = _mesh(f, lo, hi, voxel)
    me = bpy.data.meshes.new("sdf")
    faces = [tuple(q) for q in quad] + [tuple(t) for t in tri]
    me.from_pydata([tuple(p) for p in pts], [], faces)
    me.validate()
    ob = bpy.data.objects.new("sdf", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ntri = sum(len(p.vertices) - 2 for p in me.polygons)
    if ntri > tris:
        md = ob.modifiers.new("D", 'DECIMATE'); md.decimate_type = 'COLLAPSE'; md.ratio = tris / ntri
        md.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="D")
    me = ob.data
    bm = bmesh.new(); bm.from_mesh(me)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    # нормали наружу: в openvdb порядок обхода может быть любым
    bm.normal_update()
    if bm.faces:
        c = np.array([tuple(fc.calc_center_median()) for fc in bm.faces[:200]])
        nn = np.array([tuple(fc.normal) for fc in bm.faces[:200]])
        e = 0.02
        if np.mean(f(c + nn * e) - f(c - nn * e)) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.normal_update()
    out = {}
    if paint is None:
        out["_"] = bm
        return out
    # край пятна: грани, где краска меняется, мельчим (refine раз), чтобы граница шла не крупной «пилой»
    for _ in range(refine):
        lab = {v: paint(v.co, v.normal) for v in bm.verts}
        es = [e for e in bm.edges if lab[e.verts[0]] != lab[e.verts[1]]]
        if not es: break
        bmesh.ops.subdivide_edges(bm, edges=es, cuts=1, use_grid_fill=False)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        # новые вершины — на поверхность поля
        P = np.array([tuple(v.co) for v in bm.verts])
        NOISE[0] = False
        N = sdf_normals(f, P, voxel)
        NOISE[0] = True
        d = f(P)
        for v, dd, n in zip(bm.verts, d, N):
            v.co -= Vector(n * dd)
        bm.normal_update()
    bm.faces.ensure_lookup_table()
    groups = {}
    for fc in bm.faces:
        groups.setdefault(paint(fc.calc_center_median(), fc.normal), []).append(fc.index)
    for mat, idx in groups.items():
        b2 = bm.copy()
        b2.faces.ensure_lookup_table()
        keepset = set(idx)
        bmesh.ops.delete(b2, geom=[fc for fc in b2.faces if fc.index not in keepset], context='FACES')
        out[mat] = b2
    bm.free()
    return out

def sdf_normals(f, P, e=None):
    """нормали из поля: градиент по центральным разностям"""
    e = e or 0.01
    g = np.zeros_like(P)
    for i in range(3):
        d = np.zeros(3); d[i] = e
        g[:, i] = f(P + d) - f(P - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

FIELDS = {}   # (модель, материал) -> (поле, сдвиг put) для нормалей

def sculpt(model, f, lo, hi, tris, paint=None, mat=None, voxel=None, normal_eps=None, role=None, refine=2):
    """собрать часть модели и положить её в kit.MODELS; нормали поставит finish"""
    parts = build(f, lo, hi, tris, voxel, paint, refine)
    for m, bm in parts.items():
        m = mat if m == "_" else m
        if role: m = role(m)
        for fc in bm.faces:
            fc.smooth = True
        kit.put(model, m, bm, smooth=True)
        FIELDS.setdefault((model, m), []).append((f, normal_eps))

def apply_normals(name, ob):
    """вызов из kit.finish: нормали каждой вершины — из своего поля (у нескольких полей — ближайшее к нулю)"""
    mat = ob.name.split("_", 1)[1]
    fl = FIELDS.get((name, mat))
    if not fl:
        return
    me = ob.data
    P = np.array([tuple(v.co) for v in me.vertices])
    NOISE[0] = False
    if len(fl) == 1:
        N = sdf_normals(fl[0][0], P, fl[0][1])
    else:
        D = np.stack([np.abs(f(P)) for f, _ in fl])
        pick = D.argmin(axis=0)
        N = np.zeros_like(P)
        for i, (f, e) in enumerate(fl):
            s = pick == i
            if s.any():
                N[s] = sdf_normals(f, P[s], e)
    NOISE[0] = True
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.normals_split_custom_set_from_vertices([tuple(n) for n in N])

def apply_layer_normals(name, ob):
    """вызов из kit.finish: нормали, записанные в атрибут «sn» (куски из mesh_bm, где бы их ни поставили)"""
    me = ob.data
    a = me.attributes.get("sn")
    if a is None:
        return
    N = np.zeros(len(me.vertices) * 3); a.data.foreach_get("vector", N); N = N.reshape(-1, 3)
    me.attributes.remove(a)
    if not np.any(N):
        return
    has = np.linalg.norm(N, axis=1) > 0.5
    # у остальных вершин (доски, кирпичи того же материала) нормали остаются, как были: с острыми рёбрами
    L = np.zeros(len(me.loops) * 3); me.corner_normals.foreach_get("vector", L); L = L.reshape(-1, 3)
    lv = np.zeros(len(me.loops), dtype=np.int64); me.loops.foreach_get("vertex_index", lv)
    m = has[lv]
    L[m] = N[lv[m]]
    for p in me.polygons:
        if has[list(p.vertices)].all(): p.use_smooth = True
    me.normals_split_custom_set([tuple(n) for n in L])

def mesh_bm(f, lo, hi, tris, voxel=None, normal_eps=None):
    """поле -> BMesh, нормали из поля лежат в слое вершин «sn» (kit.put поворачивает их вместе с куском)"""
    bm = build(f, lo, hi, tris, voxel)["_"]
    P = np.array([tuple(v.co) for v in bm.verts])
    NOISE[0] = False
    N = sdf_normals(f, P, normal_eps or voxel or 0.02)
    NOISE[0] = True
    lay = bm.verts.layers.float_vector.new("sn")
    for v, n in zip(bm.verts, N):
        v[lay] = Vector(n)
    for fc in bm.faces:
        fc.smooth = True
    return bm

def rock(size, scale=(1, 1, 1), seed=0.0, sub=2, rough_=1.0, flat=0.55):
    """камень со сколами: эллипсоид, срезанный несколькими плоскостями (мягкие рёбра), и крупная неровность.
    Низ срезан и стоит на z = 0, как у kit.rock_mesh."""
    r = np.array(scale, float) * size
    rng = np.random.default_rng(int(abs(seed) * 1000) + 17)
    base = ell((0, 0, 0), r)
    planes = []
    for i in range(int(7 + 5 * rough_)):
        d = rng.normal(size=3); d[2] = abs(d[2]) * (1.2 if i < 3 else 0.6) + 0.1 * rng.normal(); d /= np.linalg.norm(d)
        off = float(np.sqrt(((d * r) ** 2).sum())) * rng.uniform(0.45, 0.72)
        planes.append((d, off))
    def chipped(P):
        out = base(P)
        for d, off in planes:
            pl = P @ d - off
            k = 0.035 * size
            h = np.clip(0.5 + 0.5 * (pl - out) / k, 0, 1)      # мягкий max: ребро скола скруглено чуть-чуть
            out = out + (pl - out) * h + k * h * (1 - h)
        return out
    f = rough(chipped, 0.05 * size * rough_, 1.3 / size, int(abs(seed) * 100) + 3, 3, 2)
    cut = -r[2] * flat
    g = lambda P: np.maximum(f(P), cut - P[:, 2])
    tris = int(np.clip(110 * (1 + sub) * (0.7 + 0.12 * size), 180, 520))
    bm = mesh_bm(g, -r * 1.25, r * 1.25, tris, normal_eps=0.02 * size)
    bmesh.ops.translate(bm, vec=Vector((0, 0, -cut)), verts=bm.verts)
    sh = np.array([0, 0, cut])
    ROCKS[id(bm)] = (lambda P: g(P + sh), size, r, r[2] - cut, seed)
    return bm

ROCKS = {}    # id(BMesh камня) -> (поле в координатах куска, size, полуоси, высота, seed): для снежной шапки

def rock_snow(src, size, thresh=0.6, seed=0.0, depth=1.0):
    """снег на камне из rock(): слой вокруг камня, только выше волнистой линии; None — если камень не из rock()"""
    got = ROCKS.get(id(src))
    if got is None:
        return None
    g, sz, r, H, sd = got
    t = sz * depth * 0.07
    nz = _Noise(int(abs(seed) * 100) + 9)
    e = 0.03 * sz
    def snow(P):
        zc = H * (0.3 + 0.5 * thresh) + H * 0.1 * nz(P, 0.9 / sz)
        up = (g(P + [0, 0, e]) - g(P - [0, 0, e])) / (2 * e)             # насколько поверхность смотрит вверх
        th = t * np.clip((up - 0.25) / 0.45, 0, 1) * np.clip((P[:, 2] - zc) / (0.15 * H) + 1, 0, 1)
        return g(P) - th + 1.4 * t * (1 - np.clip(th / (0.4 * t), 0, 1))     # край снега уходит в камень, без ступеньки
    f = rough(snow, t * 0.25, 1.4 / sz, int(abs(seed) * 10) + 5, 2, 1)
    lo = np.array([-r[0] * 1.3, -r[1] * 1.3, H * 0.1]); hi = np.array([r[0] * 1.3, r[1] * 1.3, H * 1.2])
    tris = int(np.clip(90 * (0.7 + 0.12 * sz) * 2.5, 150, 380))
    return mesh_bm(f, lo, hi, tris, normal_eps=0.02 * sz)

kit.NORMAL_HOOKS.append(apply_normals)
kit.NORMAL_HOOKS.append(apply_layer_normals)
