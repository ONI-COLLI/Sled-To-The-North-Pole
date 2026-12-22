"""Экономия треугольников без изменения вида. Вызывается из kit.finish для каждой модели.
1) убирает грани, которые нельзя увидеть ни с одной стороны: утопленные в соседнюю деталь торцы, дно заклёпок, стыки досок;
2) склеивает плоские участки (лишние кольца на прямых трубах, разбитые плоскости).
Роли из MOVABLE в игре прячут, красят прозрачным или двигают отдельно: они не считаются заслонкой для других мешей."""
import bmesh, math, random
from mathutils import Vector
from mathutils.bvhtree import BVHTree

MOVABLE = ("Seat", "Metal", "Ember", "Glass", "Window", "Lamp", "Water")
SELF_ONLY = set()          # модели, у которых меши двигаются друг относительно друга (звери): заслоняет только свой меш

def _dirs(n):
    g = math.pi * (3 - math.sqrt(5)); out = []
    for i in range(n):
        z = 1 - 2 * (i + .5) / n; r = math.sqrt(1 - z * z)
        out.append(Vector((r * math.cos(g * i), r * math.sin(g * i), z)))
    random.Random(3).shuffle(out)
    return out
DIRS = _dirs(110)

def _visible(f, trees, clear):
    vs = [v.co for v in f.verts]; c = f.calc_center_median(); n = f.normal
    pts = [c] + [v.lerp(c, .12) for v in vs] + [((a + b) / 2).lerp(c, .1) for a, b in zip(vs, vs[1:] + vs[:1])]
    area = f.calc_area()
    if area > .5:                                    # большая грань: часть может выглядывать
        rnd = random.Random(5)
        for _ in range(int(min(40, 6 + area * 4))):
            i = rnd.randrange(len(vs)); a, b = vs[i], vs[(i + 1) % len(vs)]
            u = math.sqrt(rnd.random()); w = rnd.random()
            pts.append(c * (1 - u) + a * (u * (1 - w)) + b * (u * w))
    for p in pts:
        o = p + n * .004
        for d in DIRS:
            if d.dot(n) < .06: continue
            best = None
            for t in trees:
                h = t.ray_cast(o, d)
                if h[0] is not None and (best is None or h[3] < best[1]): best = (h[1], h[3])
            if best is None or (best[0].dot(d) < 0 and best[1] > clear): return True
    return False

def cached(name, meshes, folder):
    """то же, что optimize, но готовый результат берётся из папки по отпечатку геометрии: повторная сборка считает только
    изменённые модели, а раздел можно посчитать заранее несколькими процессами (см. hq.prebuild)"""
    import hashlib, pickle, os
    code = open(__file__, "rb").read()
    def dump(bm):
        bm.verts.index_update(); uv = bm.loops.layers.uv.active
        return ([tuple(v.co) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces],
                [[tuple(l[uv].uv) for l in f.loops] for f in bm.faces] if uv else None, [f.smooth for f in bm.faces])
    def key(bm):                                     # порядок вершин в Blender от запуска к запуску разный, поэтому грани сортируются
        uv = bm.loops.layers.uv.active; out = []
        for f in bm.faces:
            q = [tuple(int(round(c * 500)) for c in l.vert.co) + (tuple(int(round(c * 100)) for c in l[uv].uv) if uv else ()) for l in f.loops]
            i = q.index(min(q)); out.append(tuple(q[i:] + q[:i]))
        return sorted(out)
    src = repr([(k, key(b)) for k, b in sorted(meshes.items())]).encode()
    path = os.path.join(folder, name + "_" + hashlib.md5(code + name.encode() + src).hexdigest()[:16] + ".pkl")
    if os.path.exists(path):
        res, data = pickle.load(open(path, "rb"))
        for k, (vs, fs, uvs, sm) in data.items():
            bm = meshes[k]; bm.clear(); V = [bm.verts.new(v) for v in vs]; uv = bm.loops.layers.uv.verify()
            for i, f in enumerate(fs):
                g = bm.faces.new([V[j] for j in f]); g.smooth = sm[i]
                if uvs:
                    for l, c in zip(g.loops, uvs[i]): l[uv].uv = c
        return res
    res = optimize(name, meshes); os.makedirs(folder, exist_ok=True)
    pickle.dump((res, {k: dump(b) for k, b in meshes.items()}), open(path, "wb"))
    return res

def optimize(name, meshes, clear=None, flat=0.6):
    """meshes: {материал: BMesh}. Возвращает (было, стало) треугольников.
    clear — если до ближайшей преграды дальше, камера может оказаться внутри (домик): грань остаётся"""
    lo = Vector((1e9,) * 3); hi = -lo
    for bm in meshes.values():
        for v in bm.verts:
            lo = Vector(map(min, lo, v.co)); hi = Vector(map(max, hi, v.co))
    if clear is None: clear = min(1.2, max(.25, (hi - lo).length * .08))
    tri = lambda bm: sum(len(f.verts) - 2 for f in bm.faces)
    was = sum(map(tri, meshes.values()))
    trees = {}
    for k, bm in meshes.items():
        bm.normal_update(); trees[k] = BVHTree.FromBMesh(bm)
    def joint(keys):                                 # одно общее дерево вместо десятка отдельных: тот же ответ в разы быстрее
        vs, fs = [], []
        for j in keys:
            bm = meshes[j]; bm.verts.index_update(); n = len(vs); vs += [v.co.copy() for v in bm.verts]; fs += [[v.index + n for v in f.verts] for f in bm.faces]
        return BVHTree.FromPolygons(vs, fs) if fs else None
    solid = [j for j in meshes if not j.endswith(MOVABLE) and not (name == "PartEngine" and j == "Wood")]
    both = joint(solid) if name not in SELF_ONLY else None
    for k, bm in meshes.items():
        occ = [trees[k]] if both is None else [both] if k in solid else [trees[k], both]
        dead = [f for f in bm.faces if not _visible(f, occ, clear)]
        # лицо спрятано, а изнанка на виду: открытый кусок вывернут. Roblox изнанку не рисует, поэтому переворачиваем
        back = []
        for f in dead:
            f.normal_flip()
            (back.append if _visible(f, occ, 1e9) else (lambda g: None))(f)
        if back:
            print(f"FLIP {name}_{k} {len(back)}")
            ids = set(back); dead = [f for f in dead if f not in ids]
        if len(dead) < len(bm.faces): bmesh.ops.delete(bm, geom=dead, context='FACES')
        bmesh.ops.dissolve_degenerate(bm, dist=1e-4, edges=bm.edges[:])
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(flat), use_dissolve_boundaries=False, verts=bm.verts[:], edges=bm.edges[:], delimit={'UV'})   # грани с разной развёрткой не склеиваем: иначе текстура перекашивается
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method='BEAUTY')
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    return was, sum(map(tri, meshes.values()))
