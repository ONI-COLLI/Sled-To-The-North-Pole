"""Рисованные модели: форма даёт силуэт, всё мелкое рисуется на картинке (правила — скилл roblox-painted).
Рисунок считается по точке поверхности в 3D, поэтому швов развёртки не видно.

    item("Имя", 1024)                      начать модель; одна модель = один меш и одна картинка
    add(цвет, форма, место, поворот, kind="candy", fn=рисунок, dens=1)
    build(папка)                           развёртка, замеры Cycles (точка, нормаль, тень, кромка), покраска, .blend + .png

Низ на z = 0, перёд -Y, 1 единица = 1 stud. Внутри fn(k): k.L точка в размерах куска, k.P в модели, k.N нормаль,
k.W (длина вдоль, доля круга 0..1) у tube и lathe, k.ao, k.cv кромка; k.over(цвет, сила)."""
import bpy, bmesh, math, os, sys, json, time
import numpy as np
from mathutils import Vector, Matrix, Euler

PI = math.pi; PI2 = PI / 2
ITEMS, ORDER, CUR = {}, [], [None]
def C(r, g, b): return np.array([r, g, b], np.float32) / 255
WHITE = C(255, 250, 244); VIOLET = C(92, 40, 128)

def item(name, size=1024, **meta):
    ITEMS[name] = dict(parts=[], size=size, meta=meta); ORDER.append(name); CUR[0] = name

def add(color, bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=1, kind="candy", fn=None, dens=1.0):
    L = bm.verts.layers.float_vector.get("L") or bm.verts.layers.float_vector.new("L")
    if not bm.loops.layers.float_vector.get("W"): bm.loops.layers.float_vector.new("W")
    for v in bm.verts: v[L] = v.co
    s = (scale,) * 3 if isinstance(scale, (int, float)) else scale
    bm.transform(Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1)))
    if s[0] * s[1] * s[2] < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    ITEMS[CUR[0]]["parts"].append(dict(bm=bm, color=np.asarray(color, np.float32), kind=kind, fn=fn, dens=dens, rot=np.array(Euler(rot).to_matrix(), np.float32)))

# ------------------------------------------------------------------ формы
def smooth_path(pts, sub=6):
    P = [Vector(p) for p in pts]
    if len(P) < 3: return [P[0].lerp(P[-1], i / sub) for i in range(sub + 1)]
    Q = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for j in range(sub):
            t = j / sub; Q.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return Q + [P[-1]]

def tube(pts, r, n=12, sub=6, closed=False, cut=1e9):
    """трубка по точкам; r — число или функция от доли длины 0..1. W = (длина, доля круга); cut — резать развёртку длинной трубки"""
    Q = smooth_path(pts, sub); s = [0.0]
    for a, b in zip(Q, Q[1:]): s.append(s[-1] + (b - a).length)
    R = r if callable(r) else (lambda t: r)
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); CH = bm.faces.layers.int.new("ch"); rings = []; N = None; turn = 0.0; T0 = None; ch = []
    for i, q in enumerate(Q):
        T = (Q[min(i + 1, len(Q) - 1)] - Q[max(i - 1, 0)]).normalized()
        N = T.orthogonal().normalized() if N is None else (N - T * N.dot(T)).normalized(); B = T.cross(N); rr = R(s[i] / s[-1])
        turn += T0.angle(T) if T0 else 0; T0 = T; ch.append(int(turn / 2.2) * 40 + int(s[i] / cut))          # витки разворачиваются по частям, иначе лягут друг на друга
        rings.append([bm.verts.new(q + (N * math.cos(2 * PI * k / n) + B * math.sin(2 * PI * k / n)) * rr) for k in range(n)])
    for i in range(len(rings) - 1):
        for k in range(n):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % n], rings[i + 1][(k + 1) % n], rings[i + 1][k])); f[CH] = ch[i]
            for l, w in zip(f.loops, ((s[i], k / n), (s[i], (k + 1) / n), (s[i + 1], (k + 1) / n), (s[i + 1], k / n))): l[W] = (w[0], w[1], 0)
    for ringv, q, d, w in ((rings[0], Q[0], -1, 0), (rings[-1], Q[-1], 1, s[-1])):          # круглые концы
        T = ((Q[1] - Q[0]) if d < 0 else (Q[-1] - Q[-2])).normalized() * d; c = bm.verts.new(q + T * (ringv[0].co - q).length * .55)
        for k in range(n):
            a, b = ringv[k], ringv[(k + 1) % n]; f = bm.faces.new((b, a, c) if d < 0 else (a, b, c))
            for l in f.loops: l[W] = (w, (k + .5) / n if l.vert is c else (k / n if l.vert is a else (k + 1) / n), 0)
    return bm

def lathe(prof, n=24, wob=None):
    """тело вращения по [(радиус, z)]; wob(доля круга, номер кольца) — множитель радиуса. W = (длина профиля, доля круга)"""
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); s = [0.0]
    for a, b in zip(prof, prof[1:]): s.append(s[-1] + math.dist(a, b))
    g = []
    for i, (r, z) in enumerate(prof):
        if r < 1e-3: v = bm.verts.new((0, 0, z)); g.append([v] * n)
        else: g.append([bm.verts.new((r * (wob(k / n, i) if wob else 1) * math.cos(2 * PI * k / n), r * (wob(k / n, i) if wob else 1) * math.sin(2 * PI * k / n), z)) for k in range(n)])
    for i in range(len(g) - 1):
        for k in range(n):
            q = [(g[i][k], s[i], k), (g[i][(k + 1) % n], s[i], k + 1), (g[i + 1][(k + 1) % n], s[i + 1], k + 1), (g[i + 1][k], s[i + 1], k)]
            u = [];
            for x in q:
                if all(x[0] is not y[0] for y in u): u.append(x)
            if len(u) < 3: continue
            f = bm.faces.new([x[0] for x in u])
            for l, x in zip(f.loops, u): l[W] = (x[1], x[2] / n, 0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def ball(r=1.0, n=20, rings=10, z0=-1.0):
    """шар; z0 > -1 срезает низ (доля радиуса)"""
    a0 = math.asin(max(-1, z0)); P = [(r * math.cos(a0 + (PI2 - a0) * i / rings), r * math.sin(a0 + (PI2 - a0) * i / rings)) for i in range(rings + 1)]
    P[-1] = (0, r)
    if z0 <= -1: P[0] = (0, -r)
    return lathe(P, n)

def torus(R, r, nu=36, nv=12, a0=0.0, a1=1.0, sec=None):
    """кольцо в плоскости XZ, отверстие вдоль Y. W = (доля по кольцу * длина, доля сечения); sec(доля сечения) — радиус сечения"""
    full = a1 - a0 >= .999; bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []; m = nu if full else nu + 1
    for i in range(m):
        a = 2 * PI * (a0 + (a1 - a0) * i / nu); row = []
        for j in range(nv):
            b = 2 * PI * j / nv; q = r * (sec(j / nv) if sec else 1); x = R + q * math.cos(b)
            row.append(bm.verts.new((x * math.cos(a), q * math.sin(b), x * math.sin(a))))
        g.append(row)
    for i in range(nu):
        for j in range(nv):
            i2 = (i + 1) % m; j2 = (j + 1) % nv; f = bm.faces.new((g[i][j], g[i][j2], g[i2][j2], g[i2][j]))
            for l, w in zip(f.loops, ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))): l[W] = (2 * PI * R * (a0 + (a1 - a0) * w[0] / nu), w[1] / nv, 0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def rbox(x, y, z, r=.1, segs=1):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=(x, y, z), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=min(r, .45 * min(x, y, z)), offset_type='OFFSET', segments=segs, profile=.5, affect='EDGES', clamp_overlap=True)
    return bm

def blobs(balls, voxel=.4, tris=1200, smooth=8, floor=None):
    """слитые шары [(центр, радиус или (rx, ry, rz))]: облако, крем, пломбир. floor срезает низ"""
    bm = bmesh.new()
    for c, r in balls:
        r = (r,) * 3 if isinstance(r, (int, float)) else r; t = bmesh.new(); bmesh.ops.create_icosphere(t, subdivisions=3, radius=1)
        t.transform(Matrix.Translation(Vector(c)) @ Matrix.Diagonal((*r, 1))); me = bpy.data.meshes.new("t"); t.to_mesh(me); t.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new("blob"); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new("blob", me); bpy.context.scene.collection.objects.link(ob)
    a = ob.modifiers.new("r", "REMESH"); a.mode = 'VOXEL'; a.voxel_size = voxel
    b = ob.modifiers.new("s", "SMOOTH"); b.iterations = smooth; b.factor = .5
    n = len(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons) * 2
    d = ob.modifiers.new("d", "DECIMATE"); d.ratio = min(1, tris / max(n, 1))
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); out = bmesh.new(); out.from_mesh(e.data); bpy.data.objects.remove(ob)
    for x in list(out.loops.layers.float_vector.values()): out.loops.layers.float_vector.remove(x)
    if floor is not None: bmesh.ops.bisect_plane(out, geom=out.verts[:] + out.edges[:] + out.faces[:], plane_co=(0, 0, floor), plane_no=(0, 0, 1), clear_inner=True)
    return out

# ------------------------------------------------------------------ рисунок
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]
_TAB = np.random.default_rng(7).random((16, 32 ** 3), dtype=np.float32)
def _ix(i, seed=0):
    """ячейка решётки -> номер в таблице случайных чисел (решётка повторяется через 32 ячейки)"""
    i = i.astype(np.int32); s = seed * 11; return ((i[..., 0] + s) & 31) * 1024 + ((i[..., 1] + s * 3) & 31) * 32 + ((i[..., 2] + s * 5) & 31)
def _h(i, seed=0): return _TAB[seed & 15][_ix(i, seed)]
def noise(p, f=1.0, seed=0):
    """плавный шум -1..1; f — частота (число или по осям)"""
    q = p * np.asarray(f, np.float32); i = np.floor(q); t = q - i; t = t * t * (3 - 2 * t); r = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                r = r + _h(i + [x, y, z], seed) * (t[:, 0] if x else 1 - t[:, 0]) * (t[:, 1] if y else 1 - t[:, 1]) * (t[:, 2] if z else 1 - t[:, 2])
    return r * 2 - 1
def fbm(p, f=1.0, seed=0): return (noise(p, f, seed) + .5 * noise(p, np.asarray(f) * 2.1, seed + 1) + .25 * noise(p, np.asarray(f) * 4.3, seed + 2)) / 1.75
def dots(k, size, r=.3, seed=0, long=0.0, keep=1.0, surf=None):
    """крапинки на поверхности: (расстояние до края, случайное число крапинки). long — вытянутость (посыпка)"""
    P = (k.L if surf is None else surf).astype(np.float32); N = (k.N if surf is not None else k.NL).astype(np.float32); q = P / np.float32(size); i = np.floor(q).astype(np.int32); f = q - i
    best = np.full(len(P), 9.0, np.float32); who = np.zeros(len(P), np.float32); reach = max(r + long, .5)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                o = f - np.array([x + .15, y + .15, z + .15], np.float32); near = np.nonzero(((o > -reach) & (o < .7 + reach)).all(1))[0]      # дальше крапинка не достанет
                if not len(near): continue
                ix = _ix(i[near] + np.array([x, y, z], np.int32), seed); near = near[_TAB[7][ix] <= keep]; ix = _ix(i[near] + np.array([x, y, z], np.int32), seed)
                if not len(near): continue
                n = N[near]; o = o[near] - .7 * np.stack([_TAB[1][ix], _TAB[2][ix], _TAB[3][ix]], 1); dn = (o * n).sum(1); o -= n * dn[:, None]
                if long:
                    d = np.stack([_TAB[4][ix], _TAB[5][ix], _TAB[6][ix]], 1) - .5; d -= n * (d * n).sum(1)[:, None]; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-6
                    o -= d * np.clip((o * d).sum(1), -long, long)[:, None]
                e = np.linalg.norm(o, axis=1) - r + (np.abs(dn) > .5) * 9; m = e < best[near]; best[near[m]] = e[m]; who[near[m]] = _TAB[8][ix][m]
    return np.minimum(best, .5) * size, who
def pick(cols, h): return np.stack(cols)[np.minimum((h * len(cols)).astype(int), len(cols) - 1)]
def drip(a, n, seed=0, lo=.25):
    """край глазури по кругу a 0..1: круглые потёки 0..1"""
    x = (a % 1) * n; i = np.floor(x); t = x - i; h = _h(np.stack([i % n, i * 0, i * 0], 1), seed) * (1 - lo) + lo
    return h * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)) ** .8
def shade(c): return c * .56 + VIOLET * .2
def lite(c): return np.minimum(1, 1 - (1 - c) * .5) * .82 + C(255, 246, 220) * .18

class K:
    def __init__(s, **a): s.__dict__.update(a)
    def over(s, c, a=1.0): s.col = mix(s.col, np.broadcast_to(np.asarray(c, np.float32), s.col.shape), np.broadcast_to(np.asarray(a, np.float32), (len(s.col),)))
    def shadow(s, a): s.over(shade(shade(s.col)), a)
    def glow(s, a): s.over(lite(s.col), a)
    def gloss(s, w=.75, lo=.9, c=WHITE):
        n = s.N * [1, 1, 1]; n[:, 1] = -np.abs(n[:, 1]); d = n @ (np.array([-.42, -.55, .72]) / 1.0)
        s.over(c, sm(lo, lo + .05, d) * w); s.over(lite(s.col), sm(lo - .28, lo, d) * .35 * w)
        s.over(mix(s.col, C(255, 190, 220)[None], np.full(len(s.col), .6)), sm(.55, .95, n @ np.array([.55, -.35, -.62])) * .3)

def sprinkles(k, size, cols, r=.13, long=.3, keep=.75, mask=1.0, seed=3):
    d, h = dots(k, size, r, seed, long, keep); px = size * .035
    k.shadow(sm(size * .10, 0, d) * .45 * mask); k.over(pick(cols, h), sm(px, -px, d) * mask); k.over(WHITE, sm(px, -px, d + size * r * .72) * .55 * mask)

def paint(k, part, H):
    c = part["color"]; kind = part["kind"]; n = len(k.P); k.col = np.broadcast_to(c, (n, 3)).astype(np.float32).copy(); k.H = H
    if part["fn"]: part["fn"](k)
    base = k.col; t = k.N[:, 2] * .5 + .5; soft = kind in ("cream", "fluff", "cake", "cookie", "sugar")
    dk, lt = shade(base), lite(base); col = mix(dk, base, sm(-.15, .52, t)); col = mix(col, lt, sm(.55, 1, t) * (.55 if soft else .38))
    col = mix(col, shade(col), sm(.16 * H, 0, k.P[:, 2]) * .28)
    col = mix(col, shade(shade(base)), (1 - k.ao) ** 1.25 * .85)
    col = mix(col, lt, np.clip(k.cv, 0, 1) * (.35 if soft else .5))
    k.col = col * (1 + .035 * fbm(k.P, 1.4 * 12 / max(H, 6), 11))[:, None]
    if kind == "candy": k.gloss()
    elif kind == "choc": k.gloss(.5, .88, C(255, 214, 190))
    elif kind == "cream": k.gloss(.45, .93)
    elif kind == "sugar":
        d, h = dots(k, max(.16, H * .012), .28, 21, 0, .8); k.over(WHITE, sm(.03, -.03, d) * (.35 + .6 * h) * sm(-.6, .5, k.N[:, 2])); k.gloss(.3, .9)
    if part.get("late"): part["late"](k)
    return np.clip(k.col, 0, 1)

# ------------------------------------------------------------------ сборка
def _bake(ob, size, name, make, samples=1):
    mat = ob.data.materials[0]; nt = mat.node_tree; nt.nodes.clear(); out = nt.nodes.new("ShaderNodeOutputMaterial"); em = nt.nodes.new("ShaderNodeEmission"); nt.links.new(em.outputs[0], out.inputs[0])
    nt.links.new(make(nt), em.inputs[0]); img = bpy.data.images.new(name, size, size, float_buffer=True, is_data=True); tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = img; nt.nodes.active = tx
    bpy.context.scene.cycles.samples = samples; bpy.ops.object.bake(type='EMIT', margin=10, margin_type='EXTEND', use_clear=True)
    a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); bpy.data.images.remove(img); return a.reshape(-1, 4)[:, :3]
def _attr(nm):
    def f(nt): a = nt.nodes.new("ShaderNodeAttribute"); a.attribute_name = nm; return a.outputs["Vector"]
    return f
def _normal(nt):
    g = nt.nodes.new("ShaderNodeNewGeometry"); m = nt.nodes.new("ShaderNodeVectorMath"); m.operation = 'MULTIPLY_ADD'; m.inputs[1].default_value = (.5,) * 3; m.inputs[2].default_value = (.5,) * 3
    nt.links.new(g.outputs["Normal"], m.inputs[0]); return m.outputs[0]
def _ao(dist, inside=False):
    def f(nt): a = nt.nodes.new("ShaderNodeAmbientOcclusion"); a.samples = 8; a.inside = inside; a.inputs["Distance"].default_value = dist; return a.outputs["AO"]
    return f

def uv_overlap(me, size):
    """доля точек картинки, на которые попали сразу два треугольника: должна быть около нуля, иначе пятна"""
    n = np.zeros((size, size), np.uint8); uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv)
    for a, b, c in uv.reshape(-1, 3, 2) * size - .5:
        x0, y0 = np.maximum(np.ceil(np.minimum(np.minimum(a, b), c)), 0).astype(int); x1, y1 = np.minimum(np.floor(np.maximum(np.maximum(a, b), c)), size - 1).astype(int)
        ar = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if x1 < x0 or y1 < y0 or abs(ar) < 1e-6: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1)); e = 1e-3
        u = ((b[0] - X) * (c[1] - Y) - (b[1] - Y) * (c[0] - X)) / ar; v = ((c[0] - X) * (a[1] - Y) - (c[1] - Y) * (a[0] - X)) / ar
        n[y0:y1 + 1, x0:x1 + 1] += ((u > e) & (v > e) & (1 - u - v > e)).astype(np.uint8)
    return float((n > 1).sum() / max(1, (n > 0).sum()))

def build(outdir, only=None):
    os.makedirs(outdir, exist_ok=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.use_denoising = False; info = {}
    for name in ORDER:
        if only and name not in only: continue
        t0 = time.time(); it = ITEMS[name]; size = it["size"]; acc = bmesh.new()
        for x in ("L",): acc.verts.layers.float_vector.new(x)
        acc.loops.layers.float_vector.new("W"); acc.faces.layers.int.new("pid"); acc.faces.layers.int.new("ch"); uvl = acc.loops.layers.uv.new("UVMap")
        for i, p in enumerate(it["parts"]):
            b = p["bm"]
            for u in list(b.loops.layers.uv.values()): b.loops.layers.uv.remove(u)
            for l in [x for x in b.verts.layers.float_vector.values() if x.name != "L"]: b.verts.layers.float_vector.remove(l)
            pl = b.faces.layers.int.new("pid")
            for f in b.faces: f[pl] = i + 1; f.smooth = True
            bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4]); me = bpy.data.meshes.new("t"); b.to_mesh(me); acc.from_mesh(me); bpy.data.meshes.remove(me)
        if it["meta"].pop("weld", 0): bmesh.ops.remove_doubles(acc, verts=acc.verts, dist=1e-5)     # голова и тело — одна кожа, общий край
        me = bpy.data.meshes.new(name); bmesh.ops.triangulate(acc, faces=acc.faces); acc.to_mesh(me); acc.free(); ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; me.materials.append(bpy.data.materials.new(name)); me.materials[0].use_nodes = True
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(it["meta"].pop("smooth", 48)))
        pid = np.empty(len(me.polygons), np.int32); me.attributes["pid"].data.foreach_get("value", pid)
        # развёртка: каждый кусок отдельно, плотность куска dens
        chk = np.empty(len(pid), np.int32); me.attributes["ch"].data.foreach_get("value", chk); bpy.context.tool_settings.mesh_select_mode = (False, False, True)
        for c in np.unique(chk):
            me.polygons.foreach_set("select", chk == c); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.004, area_weight=.2); bpy.ops.object.mode_set(mode='OBJECT')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT')
        uv = me.uv_layers.active.data; co = np.empty(len(uv) * 2, np.float32); uv.foreach_get("uv", co); co = co.reshape(-1, 3, 2); D = np.array([1] + [p["dens"] for p in it["parts"]], np.float32)[pid]
        co *= D[:, None, None]; uv.foreach_set("uv", co.ravel())                 # острова одного куска растут вместе; упаковка разведёт
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, margin_method='FRACTION', margin=.004, shape_method='AABB'); bpy.ops.object.mode_set(mode='OBJECT')
        over = uv_overlap(me, size)
        fa = me.attributes.new("PF", 'FLOAT_VECTOR', 'FACE'); fa.data.foreach_set("vector", np.repeat(pid.astype(np.float32), 3))
        zs = [v.co.z for v in me.vertices]; H = max(zs); xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]; dist = max(.6, H * .12)
        pl = bpy.data.meshes.new("floor"); pl.from_pydata([(-200, -200, -.02), (200, -200, -.02), (200, 200, -.02), (-200, 200, -.02)], [], [(0, 1, 2, 3)]); fl = bpy.data.objects.new("floor", pl); sc.collection.objects.link(fl)
        ID = np.rint(_bake(ob, size, "id", _attr("PF"))[:, 0]).astype(int); Lc = _bake(ob, size, "L", _attr("L")); Wc = _bake(ob, size, "W", _attr("W")); Nc = _bake(ob, size, "N", _normal) * 2 - 1
        pos = lambda nt: nt.nodes.new("ShaderNodeNewGeometry").outputs["Position"]
        Pc = _bake(ob, size, "P", pos); ao = _bake(ob, size, "ao", _ao(dist), 6)[:, 0]; cv = 1 - _bake(ob, size, "cv", _ao(max(.12, H * .012), True), 3)[:, 0]
        bpy.data.objects.remove(fl); img = np.ones((size * size, 4), np.float32); img[:, :3] = it["parts"][0]["color"]; Nc /= np.linalg.norm(Nc, axis=1)[:, None] + 1e-6
        for i, p in enumerate(it["parts"]):
            m = np.nonzero(ID == i + 1)[0]
            if len(m): img[m, :3] = paint(K(L=Lc[m], P=Pc[m], N=Nc[m], NL=Nc[m] @ p["rot"], W=Wc[m], ao=ao[m], cv=np.clip(cv[m] * 1.6 - .2, 0, 1)), p, H)
        im = bpy.data.images.new("T_" + name, size, size, alpha=False); im.pixels.foreach_set(img.ravel()); im.filepath_raw = os.path.abspath(os.path.join(outdir, f"T_{name}.png")); im.file_format = 'PNG'; im.save()
        nt = me.materials[0].node_tree; nt.nodes.clear(); o = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled"); tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = im; b.inputs["Roughness"].default_value = .75
        nt.links.new(tx.outputs[0], b.inputs["Base Color"]); nt.links.new(b.outputs[0], o.inputs[0])
        for a in ("L", "W", "PF", "pid", "ch"): me.attributes.remove(me.attributes[a])
        fit = it["meta"].pop("fit", 1)                                               # мелочь лепится крупно, в игровой размер переводится здесь
        if fit != 1: me.transform(Matrix.Scale(fit, 4)); xs, ys, zs = ([q * fit for q in a] for a in (xs, ys, zs))
        shift = it["meta"].pop("shift", None)                                       # точка опоры не на полу (шапки: макушка головы)
        if shift: me.transform(Matrix.Translation(Vector(shift)))
        used = float((ID > 0).mean()); info[name] = dict(tris=len(me.polygons), size=[round(max(a) - min(a), 2) for a in (xs, ys, zs)], tex=size, **it["meta"])
        bpy.data.libraries.write(os.path.abspath(os.path.join(outdir, name + ".blend")), {ob}, fake_user=True); json.dump(info[name], open(os.path.join(outdir, name + ".json"), "w", encoding="utf8"), ensure_ascii=False)
        print("PAINTED", name, len(me.polygons), info[name]["size"], f"uv {used:.0%} наложений {over:.2%} {time.time() - t0:.1f}s", flush=True); bpy.data.objects.remove(ob)
