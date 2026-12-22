# Модели лобби для «Sled to the North Pole» (mid poly).
# Запуск: blender --background --python lobby_models.py -- <папка вывода> [render]
# 1 единица Blender = 1 stud. Перед модели смотрит в -Y, низ на z = 0, центр основания в (0, 0, 0).
# Каждая модель = несколько мешей, по одному на материал: <Модель>_<Материал>.
import bpy, bmesh, math, os, sys, json, random
from mathutils import Vector, Matrix, Euler, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "Models/Lobby")
RENDER = "render" in argv
os.makedirs(OUT, exist_ok=True)
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------------------------------------------------------- материалы
class _Base(dict):
    """роль «Материал-Часть» (например WolfFur-FrontLUp) берёт цвет и текстуру у «Материал»"""
    def _k(self, k):
        return k if dict.__contains__(self, k) or "-" not in k else k.split("-", 1)[0]
    def __missing__(self, k):
        if "-" in k: return self[k.split("-", 1)[0]]
        raise KeyError(k)
    def __contains__(self, k): return dict.__contains__(self, self._k(k))
    def get(self, k, d=None): return dict.get(self, self._k(k), d)

# цвет (sRGB) и материал Roblox, который ставить MeshPart после импорта
PALETTE = _Base({
    "Wood":      ((150, 98, 60),  "Wood"),
    "DarkWood":  ((92, 60, 38),   "WoodPlanks"),
    "LightWood": ((205, 170, 120), "WoodPlanks"),
    "Snow":      ((246, 250, 255), "Snow"),
    "Stone":     ((120, 124, 136), "Slate"),
    "RoofRed":   ((183, 40, 40),  "WoodPlanks"),
    "Window":    ((255, 205, 110), "Neon"),
    "Gold":      ((240, 190, 60), "Metal"),
    "Needles":   ((30, 110, 72),  "Grass"),
    "Red":       ((214, 48, 49),  "SmoothPlastic"),
    "Yellow":    ((253, 203, 60), "SmoothPlastic"),
    "Green":     ((46, 160, 90),  "SmoothPlastic"),
    "Blue":      ((52, 120, 220), "SmoothPlastic"),
    "BulbRed":   ((255, 70, 70),  "Neon"),
    "BulbYellow": ((255, 214, 90), "Neon"),
    "BulbBlue":  ((90, 170, 255), "Neon"),
    "BulbGreen": ((90, 230, 130), "Neon"),
    "Coal":      ((35, 35, 40),   "SmoothPlastic"),
    "Carrot":    ((240, 120, 30), "SmoothPlastic"),
    "Board":     ((34, 46, 60),   "SmoothPlastic"),
    "Rope":      ((90, 80, 70),   "Fabric"),
    "Iron":      ((62, 66, 74),   "Metal"),
    "Ember":     ((255, 130, 40), "Neon"),
    "Ash":       ((58, 54, 50),   "Slate"),
    "Canvas":    ((206, 150, 70), "Fabric"),
    "SignBoard": ((120, 78, 46),  "WoodPlanks"),
    "Rust":      ((140, 70, 40),  "CorrodedMetal"),
    "TruckPaint": ((40, 90, 140), "Metal"),
    "Tire":      ((32, 32, 36),   "Rubber"),
    "Glass":     ((70, 92, 112),  "Glass"),
    "SignYellow": ((255, 193, 7), "WoodPlanks"),
    "Steel":     ((190, 196, 206), "Metal"),
    "GiftPaper": ((200, 40, 46),  "SmoothPlastic"),
    "Straw":     ((222, 186, 96), "Fabric"),
    "White":     ((242, 242, 238), "SmoothPlastic"),
    "Soup":      ((214, 120, 40), "SmoothPlastic"),
    "Rock":      ((128, 132, 140), "Rock"),
    "Ice":       ((168, 214, 240), "Ice"),
    "RedRock":   ((170, 110, 80), "Sandstone"),
    "Bark":      ((92, 72, 60),   "Wood"),
    "WolfFur":   ((124, 128, 138), "Fabric"),
    "WolfDark":  ((62, 62, 72),   "Fabric"),
    "WolfLight": ((220, 218, 212), "Fabric"),
    "DeerFur":   ((150, 100, 62), "Fabric"),
    "Antler":    ((214, 196, 160), "SmoothPlastic"),
    "BirdRed":   ((222, 70, 52),  "SmoothPlastic"),
    "EyeGlow":   ((255, 196, 40), "Neon"),
    "Aurora":    ((80, 255, 140), "Neon"),
    "DoorGreen": ((40, 120, 70),  "WoodPlanks"),
    "Crystal":   ((110, 215, 255), "Neon"),
    "Water":     ((24, 58, 86),   "SmoothPlastic"),
    "Olive":     ((86, 104, 62),  "Metal"),
})
EMISSIVE = {"Window", "BulbRed", "BulbYellow", "BulbBlue", "BulbGreen", "Ember", "EyeGlow", "Aurora", "Crystal"}
MATS = {}
# текстуры (из textures.py): материал -> (имя текстуры, сколько studs на один повтор)
TEXDIR = os.path.join(os.path.dirname(OUT), "Textures")
TEXMAP = _Base({
    "Wood": ("T_WoodLog", 6), "DarkWood": ("T_PlanksDark", 8), "LightWood": ("T_PlanksLight", 6),
    "Snow": ("T_Snow", 14), "Stone": ("T_Stone", 8), "RoofRed": ("T_Shingles", 8),
    "Needles": ("T_Needles", 6), "Board": ("T_Board", 10), "Rope": ("T_Rope", 2),
    "Canvas": ("T_Canvas", 4), "SignBoard": ("T_PlanksDark", 6),
    "Rust": ("T_Rust", 6), "TruckPaint": ("T_TruckPaint", 8), "SignYellow": ("T_PlanksYellow", 6),
    "GiftPaper": ("T_GiftPaper", 2.5), "Rock": ("T_Rock", 12),
    "Ice": ("T_Ice", 10), "Bark": ("T_WoodLog", 5),
    "WolfFur": ("T_FurGrey", 3), "WolfDark": ("T_FurDark", 3), "WolfLight": ("T_FurLight", 3), "DeerFur": ("T_FurBrown", 3), "YetiFur": ("T_FurLight", 4), "ArmL": ("T_FurLight", 4), "ArmR": ("T_FurLight", 4), "CrowBlack": ("T_FurDark", 2), "WingL": ("T_FurDark", 2), "WingR": ("T_FurDark", 2),
    "Aurora": ("T_Aurora", 1),
})
OPT_CACHE = None  # папка с готовыми оптимизированными моделями (hq.py)
KEEP_UV = set()   # материалы со своей развёрткой (этикетки), put её не масштабирует
def has_tex(mat):
    return mat in TEXMAP and os.path.exists(os.path.join(TEXDIR, TEXMAP[mat][0] + "_Color.png"))

def lin(c):
    def f(x):
        x /= 255
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return tuple(f(v) for v in c)

def material(name):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    col = (*lin(PALETTE[name][0]), 1.0)
    m.diffuse_color = col
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = 0.8 if name != "Gold" else 0.35
    if name in EMISSIVE:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = 3.0
    if has_tex(name):
        nt = m.node_tree
        base = os.path.join(TEXDIR, TEXMAP[name][0])
        ct = nt.nodes.new("ShaderNodeTexImage"); ct.image = bpy.data.images.load(base + "_Color.png")
        nt.links.new(ct.outputs["Color"], b.inputs["Base Color"])
        if name in EMISSIVE:
            nt.links.new(ct.outputs["Color"], b.inputs["Emission Color"])
        ntex = nt.nodes.new("ShaderNodeTexImage"); ntex.image = bpy.data.images.load(base + "_Normal.png")
        ntex.image.colorspace_settings.name = 'Non-Color'
        nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 1.0
        nt.links.new(ntex.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        nt.nodes.active = ct
        m.diffuse_color = (1, 1, 1, 1)
    MATS[name] = m
    return m

# ---------------------------------------------------------------- UV в studs
def uv_cyl(bm, r):
    """цилиндр вдоль Z: U — по длине, V — по окружности; крышки — плоско"""
    uv = bm.loops.layers.uv.verify()
    bm.normal_update()
    for f in bm.faces:
        if abs(f.normal.z) > 0.7:
            for l in f.loops:
                l[uv].uv = (l.vert.co.x, l.vert.co.y)
        else:
            angs = [math.atan2(l.vert.co.y, l.vert.co.x) for l in f.loops]
            for l, a in zip(f.loops, angs):
                l[uv].uv = (l.vert.co.z, abs(a) * r)          # туда и обратно: рисунок сходится без шва

def gable(a, R, half):
    """профиль фронтона под крышей: края идут по низу ската (скат от ±half на z=0 до конька R)"""
    ha = max(R * (1 - a / half) - 0.05, 0.0)
    return [(-a, 0), (a, 0), (a, ha), (0, R - 0.05), (-a, ha)]

def ridge_span(slope, ang, top_off, lo):
    """длина и сдвиг (вверх по скату) плиты ската, чтобы её верхняя грань дошла до конька.
    top_off — высота верхней грани над плоскостью ската, lo — сколько плиты ниже центра ската"""
    hi = slope / 2 + top_off * math.tan(ang) + 0.1
    return hi + lo, (hi - lo) / 2

def uv_box(bm):
    """проекция по главной оси грани; U — вдоль самой длинной стороны детали"""
    uv = bm.loops.layers.uv.verify()
    bm.normal_update()
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    ext = [hi[i] - lo[i] for i in range(3)]
    for f in bm.faces:
        n = [abs(c) for c in f.normal]
        a = n.index(max(n))
        b, c = [i for i in range(3) if i != a]
        if ext[c] > ext[b]:
            b, c = c, b
        for l in f.loops:
            l[uv].uv = (l.vert.co[b], l.vert.co[c])

# ---------------------------------------------------------------- сборка: модель -> материал -> bmesh
MODELS = {}       # имя -> {материал: BMesh}
TARGET = {}       # имя -> размер в studs (для проверки после импорта)
NOTES = {}
AUDIT_SKIP = {}  # имя -> {"floating", "zfight"}: что не проверять у этой модели (задумано так)
GEO_AUDIT = {}
OPTIMIZE = True       # убрать невидимые грани и лишние разбиения (optimize.py)
NORMAL_HOOKS = []      # fn(имя модели, объект): свои нормали до экспорта (sculpt.py)
SMOOTH_ANGLE = 50      # градусы: рёбра положе этого угла сглаживаются, крупные плоскости остаются ровными
# природные материалы вне гладких наборов остаются такими, как их построил скрипт (грани камня, льда, снега)
RAW = ("Rock", "Stone", "RedRock", "Ice", "Snow", "ArchSnow", "Needles", "Ash", "Crystal")

def outward(bm):
    """замкнутые куски с нормалями внутрь разворачивает наружу (Roblox рисует только лицевую сторону)"""
    seen = set()
    bm.faces.index_update()
    for f0 in list(bm.faces):
        if f0.index in seen:
            continue
        stack, isl = [f0], []
        seen.add(f0.index)
        while stack:
            g = stack.pop(); isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); stack.append(h)
        fs = set(isl)
        if any(len([g for g in e.link_faces if g in fs]) != 2 for f in isl for e in f.edges):
            continue                       # открытый кусок — ориентацию не трогаем
        c = Vector()
        vs = {v for f in isl for v in f.verts}
        for v in vs: c += v.co
        c /= len(vs)
        vol = 0.0
        for f in isl:
            a = f.verts[0].co - c
            for i in range(1, len(f.verts) - 1):
                vol += a.dot((f.verts[i].co - c).cross(f.verts[i + 1].co - c))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isl)

def put(model, mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), smooth=False):
    if not bm.faces:
        bm.free()
        return
    for f in bm.faces:
        f.smooth = smooth
    # UV: у цилиндров и труб уже есть свои, остальным — проекция; масштаб — по повтору текстуры материала
    if len(bm.loops.layers.uv) == 0:
        uv_box(bm)
    uv = bm.loops.layers.uv.verify()
    tile = TEXMAP.get(mat, (None, 8))[1]
    ou, ov = random.random(), random.random()
    if mat in KEEP_UV: tile, ou, ov = 1, 0, 0      # этикетка: своя развёртка 0..1 под картинку
    for f in bm.faces:
        for l in f.loops:
            u, v = l[uv].uv
            l[uv].uv = (u / tile + ou, v / tile + ov)
    M = Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts)
    sn = bm.verts.layers.float_vector.get("sn")          # свои нормали куска (sculpt.mesh_bm) поворачиваются вместе с ним
    if sn is not None and any(rot):
        Rm = Euler(rot).to_matrix()
        for v in bm.verts: v[sn] = Rm @ v[sn]
    outward(bm)
    me = bpy.data.meshes.new("tmp")
    bm.to_mesh(me)
    bm.free()
    acc = MODELS.setdefault(model, {}).setdefault(mat, bmesh.new())
    acc.from_mesh(me)
    bpy.data.meshes.remove(me)

def _bevel(bm, b, segs):
    if b > 0:
        bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=b, offset_type='OFFSET',
                        segments=segs, profile=0.5, affect='EDGES', clamp_overlap=True)

def box(sx, sy, sz, bevel=0.0, segs=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    _bevel(bm, bevel, 1 if segs == 2 else segs)      # одна фаска: круглой её делает сглаживание в finish
    return bm

def cyl(r, h, n=12, r2=None, bevel=0.0):
    """цилиндр/конус вдоль Z, основание на z = -h/2"""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    if bevel > 0:
        caps = [e for e in bm.edges if all(abs(abs(v.co.z) - h / 2) < 1e-4 for v in e.verts) and len(e.link_faces) == 2
                and any(len(f.verts) > 4 for f in e.link_faces)]
        bmesh.ops.bevel(bm, geom=caps + list({v for e in caps for v in e.verts}), offset=bevel, offset_type='OFFSET',
                        segments=2, profile=0.5, affect='EDGES', clamp_overlap=True)
    uv_cyl(bm, r)
    return bm

def sphere(r, u=16, v=10, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    return bm

def ico(r, sub=2, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bmesh.ops.scale(bm, vec=scale, verts=bm.verts)
    return bm

def torus(R, r, nu=20, nv=8):
    bm = bmesh.new()
    rings = []
    for i in range(nu):
        a = 2 * math.pi * i / nu
        ring = []
        for j in range(nv):
            b = 2 * math.pi * j / nv
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            ring.append(bm.verts.new((x, y, r * math.sin(b))))
        rings.append(ring)
    for i in range(nu):
        for j in range(nv):
            a, b = rings[i], rings[(i + 1) % nu]
            bm.faces.new((a[j], b[j], b[(j + 1) % nv], a[(j + 1) % nv]))
    return bm

def tube(points, r, n=6, caps=True):
    """труба по точкам (верёвка, гирлянда, ветки)"""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    rings = []
    prev_side = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        side = t.cross(ref).normalized() if prev_side is None else (prev_side - t * prev_side.dot(t)).normalized()
        prev_side = side
        up = side.cross(t).normalized()
        rings.append([bm.verts.new(p + (side * math.cos(2 * math.pi * k / n) + up * math.sin(2 * math.pi * k / n)) * r) for k in range(n)])
    uvl = bm.loops.layers.uv.verify()
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + (pts[i] - pts[i - 1]).length)
    circ = 2 * math.pi * r
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
            for l, (u, v) in zip(f.loops, [(s[i], k), (s[i], k + 1), (s[i + 1], k + 1), (s[i + 1], k)]):
                l[uvl].uv = (u, min(v, n - v) / n * circ)
    if caps:
        for ring, ss in ((list(reversed(rings[0])), s[0]), (rings[-1], s[-1])):
            f = bm.faces.new(ring)
            for l in f.loops:
                l[uvl].uv = (ss, 0)
    return bm

def prism(profile_xz, depth):
    """плоская фигура в плоскости XZ, толщина по Y (центр на y = 0); профиль — выпуклый или звезда с центром"""
    bm = bmesh.new()
    cx = sum(p[0] for p in profile_xz) / len(profile_xz)
    cz = sum(p[1] for p in profile_xz) / len(profile_xz)
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in profile_xz]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in profile_xz]
    cf = bm.verts.new((cx, -depth / 2, cz))
    cb = bm.verts.new((cx, depth / 2, cz))
    n = len(profile_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((cf, front[j], front[i]))
        bm.faces.new((cb, back[i], back[j]))
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def lumpy(bm, amp, freq, seed=0.0, keep_bottom=True):
    """неровный снег: смещение вершин по нормали шумом"""
    bm.normal_update()
    for v in bm.verts:
        if keep_bottom and v.co.z < 0.05:
            continue
        d = noise.noise(v.co * freq + Vector((seed, seed * 0.7, seed * 1.3)))
        v.co += v.normal * d * amp
    return bm

def snowcap(sx, sy, h, seed=0.0):
    """шапка снега: сплюснутая сфера, снизу ровная"""
    bm = ico(1.0, 2, (sx / 2, sy / 2, h))
    for v in bm.verts:
        if v.co.z < 0:
            v.co.z *= 0.15
    lumpy(bm, h * 0.18, 1.6, seed, keep_bottom=False)
    return bm

def snowslab(sx, sy, sz, seed=0.0):
    """пласт снега на крыше: скруглённая плита с неровным верхом"""
    bm = box(sx, sy, sz, bevel=min(sz * 0.45, 0.4), segs=3)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 3], cuts=3, use_grid_fill=True)
    bm.normal_update()
    for v in bm.verts:
        if v.co.z > 0:
            v.co.z += noise.noise(v.co * 0.35 + Vector((seed, 0, 0))) * sz * 0.35
    return bm



# ---------------------------------------------------------------- камень и снег, повторяющий форму
SCULPT_ROCKS = True    # камни из поля расстояний (sculpt.rock): сколы и плавные грани вместо икосаэдра

def rock_mesh(size, scale=(1, 1, 1), seed=0.0, sub=2, rough=1.0, flat=0.55):
    """Граненый камень; низ срезан и стоит на z = 0."""
    if SCULPT_ROCKS:
        import sculpt
        return sculpt.rock(size, scale, seed, sub, rough, flat)
    rock = ico(1.0, sub, (size * scale[0], size * scale[1], size * scale[2]))
    random.seed(int(seed * 100))
    cut = -size * scale[2] * flat
    for v in rock.verts:
        n = v.co.normalized()
        v.co += n * size * rough * (random.uniform(-0.16, 0.2) + 0.12 * noise.noise(v.co * (1.6 / size) + Vector((seed, 0, 0))))
        if v.co.z < cut:
            v.co.z = cut
    for v in rock.verts:
        v.co.z -= cut
    return rock

def _nbrs(f):
    return [o for e in f.edges for o in e.link_faces if o is not f]

def snow_on(src, size, thresh=0.6, seed=0.0, cuts=3, depth=1.0, fill=True):
    """Снежный покров по верхним граням src (src не меняется)."""
    if SCULPT_ROCKS:
        import sculpt
        sn_ = sculpt.rock_snow(src, size, thresh, seed, depth)
        if sn_ is not None:
            return sn_
    snow = src.copy()
    sn = snow.verts.layers.float_vector.get("sn")
    if sn is not None: snow.verts.layers.float_vector.remove(sn)        # у снега свои нормали
    if cuts:
        bmesh.ops.subdivide_edges(snow, edges=snow.edges[:], cuts=cuts, use_grid_fill=True)
    snow.normal_update()
    keep = {f: f.normal.z + 0.1 * noise.noise(f.calc_center_median() * (1.5 / size) + Vector((0, seed, 0))) > thresh
            for f in snow.faces}
    for _ in range(3):
        keep = {f: k or sum(keep[o] for o in _nbrs(f)) >= 2 for f, k in keep.items()}
    for _ in range(3):
        keep = {f: k and sum(keep[o] for o in _nbrs(f)) >= 3 for f, k in keep.items()}
    for _ in range(3):
        keep = {f: k or sum(keep[o] for o in _nbrs(f)) >= 2 for f, k in keep.items()}
    if fill:
        # проплешины, окружённые снегом, засыпаем; самый большой голый кусок (бока) оставляем
        seen, comps = set(), []
        for f in snow.faces:
            if keep[f] or f in seen:
                continue
            comp, stack = [], [f]
            seen.add(f)
            while stack:
                g = stack.pop(); comp.append(g)
                for o in _nbrs(g):
                    if not keep[o] and o not in seen:
                        seen.add(o); stack.append(o)
            comps.append(comp)
        comps.sort(key=len, reverse=True)
        for comp in comps[1:]:
            for g in comp:
                keep[g] = True
    bmesh.ops.delete(snow, geom=[f for f, kk in keep.items() if not kk], context='FACES')
    bmesh.ops.delete(snow, geom=[v for v in snow.verts if not v.link_faces], context='VERTS')
    snow.normal_update()
    for v in snow.verts:
        v.co += v.normal * size * depth * (0.015 + 0.05 * max(0.0, v.normal.z) ** 2)
    if snow.faces:
        bmesh.ops.solidify(snow, geom=snow.faces[:], thickness=size * depth * 0.04)
    return snow

# ---------------------------------------------------------------- экспорт и превью
def finish(name_collection="Models", blend_name="Models.blend"):
    global objs
    col = bpy.data.collections.new(name_collection)
    scene.collection.children.link(col)
    objs = {}
    report = {}
    import optimize as opt
    for name, mats in MODELS.items():
        objs[name] = []
        tris = 0
        for bm in mats.values():
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        if OPTIMIZE:
            a, b = opt.cached(name, mats, OPT_CACHE) if OPT_CACHE else opt.optimize(name, mats)
            print(f"OPT {name} {a} -> {b}")
        for mat, bm in mats.items():
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            me = bpy.data.meshes.new(f"{name}_{mat}")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(material(mat))
            ob = bpy.data.objects.new(f"{name}_{mat}", me)
            col.objects.link(ob)
            if SMOOTH_ANGLE and (SMOOTH_ANGLE > 50 or mat not in RAW):
                me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
                me.set_sharp_from_angle(angle=math.radians(SMOOTH_ANGLE))
                bpy.context.view_layer.objects.active = ob
                md = ob.modifiers.new("WN", 'WEIGHTED_NORMAL'); md.keep_sharp = True; md.weight = 80
                bpy.ops.object.modifier_apply(modifier="WN")
            for hook in NORMAL_HOOKS:
                hook(name, ob)
            objs[name].append(ob)
            tris += sum(len(p.vertices) - 2 for p in me.polygons)
        report[name] = tris
    import audit
    for name, obs in objs.items():
        GEO_AUDIT[name] = audit.audit_model(name, obs, TARGET.get(name), AUDIT_SKIP.get(name, ()))

    # ---------------------------------------------------------------- экспорт FBX + описание для Studio
    manifest = {"units": "1 Blender unit = 1 stud; front faces -Y in Blender", "models": {}}
    for name, obs in objs.items():
        bpy.ops.object.select_all(action='DESELECT')
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + ".fbx"), use_selection=True, object_types={'MESH'},
                                 axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True,
                                 apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False,
                                 path_mode='COPY', embed_textures=True)
        parts = {}
        for ob in obs:
            mat = ob.name.split("_", 1)[1]
            c, rmat = PALETTE[mat]
            parts[ob.name] = {"color": "#%02X%02X%02X" % c, "material": rmat}
            if has_tex(mat):
                # в Studio: SurfaceAppearance с этими картами (цвет уже в текстуре, Color детали — белый)
                parts[ob.name]["colorMap"] = TEXMAP[mat][0] + "_Color.png"
                parts[ob.name]["normalMap"] = TEXMAP[mat][0] + "_Normal.png"
        manifest["models"][name] = {"tris": report[name], "size_studs": [round(v, 1) for v in TARGET[name]], "note": NOTES[name], "parts": parts}
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, blend_name))
    print("TRIS", json.dumps(report))

    # ---------------------------------------------------------------- превью
    if RENDER:
        world = bpy.data.worlds.new("W"); scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes["Background"]
        bg.inputs["Color"].default_value = (*lin((150, 190, 235)), 1); bg.inputs["Strength"].default_value = 0.8
        for eng in ('BLENDER_EEVEE_NEXT', 'BLENDER_EEVEE'):
            try:
                scene.render.engine = eng
                break
            except TypeError:
                pass
        scene.eevee.taa_render_samples = 32
        scene.view_settings.view_transform = 'Standard'
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))
        sun.data.energy = 3.5; sun.data.angle = math.radians(4)
        sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
        scene.collection.objects.link(sun)
        scene.render.resolution_x, scene.render.resolution_y = 900, 700
        ground = bpy.data.meshes.new("Ground")
        gb = bmesh.new(); bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=400)
        guv = gb.loops.layers.uv.verify()
        for f in gb.faces:
            for l in f.loops:
                l[guv].uv = (l.vert.co.x / 14, l.vert.co.y / 14)
        gb.to_mesh(ground); gb.free()
        gob = bpy.data.objects.new("Ground", ground); scene.collection.objects.link(gob)
        ground.materials.append(material("Snow"))
        cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
        cam.data.lens = 40
        os.makedirs(os.path.join(OUT, "preview"), exist_ok=True)
        for name, obs in objs.items():
            for n2, o2 in objs.items():
                for o in o2:
                    o.hide_render = n2 != name
            lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
            for ob in obs:
                for v in ob.data.vertices:
                    lo = Vector(map(min, lo, v.co)); hi = Vector(map(max, hi, v.co))
            c = (lo + hi) / 2
            rad = max((hi - lo).length / 2 * 0.7, (hi.z - lo.z) / 2 * 1.2)
            d = Vector((-0.55, -1.0, 0.42)).normalized()
            cam.location = c + d * rad / math.sin(math.radians(18)) * 1.05
            cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
            scene.render.filepath = os.path.join(OUT, "preview", name + ".png")
            bpy.ops.render.render(write_still=True)
        print("RENDERED")

    # ---------------------------------------------------------------- проверка: FBX обратно в Blender и сверка
    import audit
    res = {}
    for name, obs in objs.items():
        res[name] = {"geometry": GEO_AUDIT[name], "fbx": audit.roundtrip(os.path.join(OUT, name + ".fbx"), obs)}
    audit.report(OUT, res)

