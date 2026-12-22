"""Набор для новых моделей: много формы, мало треугольников, никаких кривых стыков.
Подключать вместо kit + smooth_kit:  from hq import *

Правила стыков (подробно — .claude/skills/roblox-models/SKILL.md):
 1. На текстурах нет нарисованных досок, швов и плитки. Доска = отдельная деталь со своей фаской.
 2. Волокна всегда вдоль детали. Детали с разным направлением волокон попадают в разные меши (Wood, Wood-Y, ...),
    направление пишется в manifest ("grain"): в Studio такой меш ставится повёрнутым, и материал Roblox ложится вдоль.
 3. Развёртка вокруг детали идёт туда и обратно (зеркально), поэтому совпадает сама с собой без шва.
 4. Круглое — явное число сегментов, рёбра — фаска + взвешенные нормали."""
import json, os, sys, math, bmesh, random
import kit, smooth_kit as sk
from kit import *
from mathutils import Vector, Matrix, Euler

kit.SMOOTH_ANGLE = 50
PI2 = math.pi / 2
AL = (PI2, 0, 0)          # ось Z детали -> вдоль Y
TEXMAP.update({"Wood": ("T_GrainWood", 3), "DarkWood": ("T_GrainDark", 3), "LightWood": ("T_GrainLight", 3)})
PALETTE.update({
    "Wood": ((150, 98, 60), "Wood"), "DarkWood": ((92, 60, 38), "Wood"), "LightWood": ((205, 168, 118), "Wood"),
    "Cream": ((250, 236, 200), "SmoothPlastic"), "GunMetal": ((62, 67, 76), "Metal"), "Leather": ((122, 74, 44), "Leather"),
    "Foil": ((225, 225, 230), "Foil"), "Choc": ((74, 42, 26), "SmoothPlastic"), "Paper": ((206, 44, 48), "SmoothPlastic"),
    "PaperDark": ((168, 30, 38), "SmoothPlastic"), "Bean": ((128, 58, 34), "SmoothPlastic"), "Straw": ((214, 178, 96), "Fabric")})
WOODS = ("Wood", "DarkWood", "LightWood")
TURNED = set()            # точёные детали: часть площади всегда торец, проверка волокон к ним не относится
GRAIN = {}                # модель -> {роль: направление волокон}

def _wrap(bm, ax):
    """развёртка доски: U вдоль оси ax, V по обводу туда и обратно; торцы плоско. Рисунок сходится на всех рёбрах"""
    uv = bm.loops.layers.uv.verify(); bm.normal_update()
    b, c = [i for i in range(3) if i != ax]
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]; hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    hb, hc = max((hi[b] - lo[b]) / 2, 1e-6), max((hi[c] - lo[c]) / 2, 1e-6); mb, mc = (hi[b] + lo[b]) / 2, (hi[c] + lo[c]) / 2
    for f in bm.faces:
        cap = abs(f.normal[ax]) > 0.75
        for l in f.loops:
            p = l.vert.co; x, y = p[b] - mb, p[c] - mc
            if cap: l[uv].uv = (x, y); continue
            k = 1 / max(abs(x) / hb, abs(y) / hc, 1e-6); x, y = x * k, y * k          # на обводе прямоугольника
            # сгибы развёртки стоят в двух противоположных углах, ни одна грань не складывается пополам
            v = hc + y if x > hb - 1e-4 else 2 * hc + hb - x if y > hc - 1e-4 else hb + x if y < -hc + 1e-4 else 2 * hb + hc + y
            l[uv].uv = (p[ax], v)
        if not cap:                                               # фаска на сгибе: разворачиваем её по настоящей ширине, а не в линию
            q = [l.vert.co for l in f.loops]; far = max(q, key=lambda p: (p[b] - q[0][b]) ** 2 + (p[c] - q[0][c]) ** 2)
            wd = math.hypot(far[b] - q[0][b], far[c] - q[0][c]); vs = [l[uv].uv.y for l in f.loops]
            if wd > 1e-4 and max(vs) - min(vs) < .85 * wd:
                for l in f.loops:
                    p = l.vert.co; l[uv].uv = (p[ax], vs[0] + math.hypot(p[b] - q[0][b], p[c] - q[0][c]))

def _role(m, mat, d):
    d = d.normalized()
    if max(d, key=abs) < 0: d = -d
    book = GRAIN.setdefault(m, {})
    for role, g in book.items():
        if role.split("-")[0] == mat and abs(Vector(g).dot(d)) > 0.985: return role
    role = mat if mat not in book else f"{mat}-{'XYZ'[max(range(3), key=lambda i: abs(d[i]))] if max(map(abs, d)) > .985 else 'D' + str(len(book))}"
    book[role] = [round(v, 4) for v in d]
    return role

_COUNT = {}
def P(m, mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), ax=None, grain=None):
    """put с правилами стыков. ax — ось детали (0, 1, 2) для дерева, по умолчанию самая длинная; grain — направление в модели"""
    _COUNT[m] = _COUNT.get(m, 0) + 1; random.seed(f"{m}{_COUNT[m]}")       # сдвиг текстуры не зависит от соседних моделей
    if mat in WOODS:
        if ax is None:
            e = [max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts) for i in range(3)]; ax = e.index(max(e))
        if grain and abs(Vector(grain)[ax]) < .5 and not any(rot):                             # точёное поперёк волокон (миска)
            ax = max(range(3), key=lambda i: abs(grain[i])); _wrap(bm, ax); TURNED.add((m, mat))
        elif not bm.loops.layers.uv: _wrap(bm, ax)
        d = Vector(grain) if grain else Euler(rot).to_matrix() @ Vector([1.0 if i == ax else 0.0 for i in range(3)])
        mat = _role(m, mat, d)
    put(m, mat, bm, loc, rot, smooth=True)

# ---------------------------------------------------------------- формы
def rbox(sx, sy, sz, r=0.04, segs=1):
    """коробка со скруглёнными рёбрами: segs 1 для мелочи, 2 для крупных углов на виду"""
    return kit.box(sx, sy, sz, min(r, 0.45 * min(sx, sy, sz)), segs)

def plank(L, W, T, rnd=None, r=None):
    """доска вдоль X; rnd — лёгкий разнобой концов и толщины"""
    if rnd: L += rnd.uniform(-.03, .03); T += rnd.uniform(-.012, .012)
    return rbox(L, W, T, r or min(0.035, 0.3 * T))

def loft(secs, caps=True):
    """оболочка по сечениям (списки точек одинаковой длины)"""
    bm = bmesh.new(); R = [[bm.verts.new(p) for p in s] for s in secs]; n = len(R[0])
    uv = bm.loops.layers.uv.verify(); C = [sum((v.co for v in r), Vector()) / n for r in R]; s = [0.0]; per = [0.0]
    for a, b in zip(C, C[1:]): s.append(s[-1] + (b - a).length)
    for k in range(n): per.append(per[-1] + sum((r[(k + 1) % n].co - r[k].co).length for r in R) / len(R))
    per = [min(p, per[-1] - p) if k != n // 2 else per[-1] / 2 for k, p in enumerate(per)]      # туда и обратно, сгиб в вершинах 0 и n/2
    for i, (a, b) in enumerate(zip(R, R[1:])):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
            for l, c in zip(f.loops, ((s[i], per[k]), (s[i], per[k + 1]), (s[i + 1], per[k + 1]), (s[i + 1], per[k]))): l[uv].uv = c
    if caps:
        for r in (R[0][::-1], R[-1]):
            for l in bm.faces.new(r).loops: l[uv].uv = (l.vert.co.x, l.vert.co.z)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def ov(w, t, n=12, p=2.0):
    """овал (p = 2) или скруглённый прямоугольник (p = 4) шириной w и толщиной t"""
    f = lambda c: math.copysign(abs(c) ** (2 / p), c)
    return [(w / 2 * f(math.cos(2 * math.pi * k / n)), t / 2 * f(math.sin(2 * math.pi * k / n))) for k in range(n)]

def sweep(pts, sec, scales=None, sub=5):
    """сечение по сглаженному пути; scales задаются по исходным точкам"""
    if scales is None: return sk.sweep_round(sk.smooth_pts(pts, sub), sec)
    Q = sk.smooth_pts(pts, sub); src = [Vector(p) for p in pts]; K = []; i = 0
    for q in Q:
        while i < len(src) - 2 and (q - src[i]).length > (src[i + 1] - src[i]).length - 1e-6: i += 1
        t = min(1, (q - src[i]).length / max((src[i + 1] - src[i]).length, 1e-6)); K.append(scales[i] * (1 - t) + scales[i + 1] * t)
    return sk.sweep_round(Q, sec, K)

def rod(pts, r, n=8, sub=5):
    return sweep(pts, ov(2 * r, 2 * r, n), None, sub)

def ring(R, r, nu=20, nv=6):
    return kit.torus(R, r, nu, nv) if not hasattr(sk, "_torus") else sk._torus(R, r, nu, nv)

def rivet(r=0.05, n=8):
    return sk.lathe([(r, 0), (r * .8, r * .42), (0, r * .6)], n, caps=False)

def plate(outline, t, hole=None, r=0.012):
    """плоская деталь по контуру (x, z), толщина по Y; hole — радиус круглого отверстия в (0, 0). r — фаска кромки"""
    n = len(outline); bm = bmesh.new(); rows = []
    c = Vector((sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n))
    inset = []
    for i in range(n):
        a, p, b = (Vector(outline[j % n]) for j in (i - 1, i, i + 1))
        d = (b - p).normalized() + (p - a).normalized(); q = Vector((-d.y, d.x)).normalized()
        area = sum(outline[j][0] * outline[(j + 1) % n][1] - outline[(j + 1) % n][0] * outline[j][1] for j in range(n))
        inset.append(p + q * (r if area > 0 else -r))
    for y, src in ((-t / 2, inset), (-t / 2 + r, outline), (t / 2 - r, outline), (t / 2, inset)):
        rows.append([bm.verts.new((p[0], y, p[1])) for p in src])
    for a, b in zip(rows, rows[1:]):
        for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    if hole:
        H = [[bm.verts.new((hole * math.cos(math.atan2(p[1], p[0])), y, hole * math.sin(math.atan2(p[1], p[0])))) for p in outline] for y in (-t / 2, t / 2)]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((rows[0][i], rows[0][j], H[0][j], H[0][i])); bm.faces.new((rows[3][i], rows[3][j], H[1][j], H[1][i])); bm.faces.new((H[0][i], H[0][j], H[1][j], H[1][i]))
    else:
        bmesh.ops.triangulate(bm, faces=[bm.faces.new(rows[0][::-1]), bm.faces.new(rows[3])])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def gear(z, r0, r1, t, hole):
    o = []
    for k in range(z):
        a = 2 * math.pi * k / z; w = 2 * math.pi / z
        for q, r in ((-.30, r0), (-.16, r1), (.16, r1), (.30, r0)): o.append((r * math.cos(a + q * w), r * math.sin(a + q * w)))
    return plate(o, t, hole)

def nut(r, t):
    """гайка с отверстием, ось Y"""
    return plate([(r * math.cos(k * math.pi / 6) * (1 if k % 2 else 1 / math.cos(math.pi / 6) * .985), r * math.sin(k * math.pi / 6) * (1 if k % 2 else 1 / math.cos(math.pi / 6) * .985)) for k in range(12)], t, r * .55)

def snow_pad(sx, sy, h, seed=1.0, n=18):
    """лежащий пласт снега: пологий купол с неровным краем"""
    bm = bmesh.new(); prof = ((1.0, 0.0), (1.02, .22), (.9, .6), (.6, .9)); rows = []
    for q, z in prof:
        rows.append([])
        for k in range(n):
            a = 2 * math.pi * k / n; w = 1 + .16 * math.sin(2 * a + seed) + .09 * math.sin(3 * a + 2.3 * seed)
            rows[-1].append(bm.verts.new((sx / 2 * q * w * math.cos(a), sy / 2 * q * w * math.sin(a), h * z * (1 + .12 * math.sin(a * 2 + seed * 3)))))
    top = bm.verts.new((0, 0, h))
    for a, b in zip(rows, rows[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n): bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if top.normal.z < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return bm

# ---------------------------------------------------------------- сборка
def seam_check():
    """волокна у дерева идут вдоль детали: направление U на гранях сверяется с записанным. Возвращает список ошибок"""
    bad = []
    for m, roles in GRAIN.items():
        for role, d in roles.items():
            bm = MODELS[m].get(role)
            if not bm or (m, role) in TURNED: continue
            uv = bm.loops.layers.uv.active; d = Vector(d); wrong = tot = 0.0
            for f in bm.faces:
                if abs(f.normal.dot(d)) > .7: continue
                L = f.loops; e1, e2 = L[1].vert.co - L[0].vert.co, L[-1].vert.co - L[0].vert.co
                q1, q2 = L[1][uv].uv - L[0][uv].uv, L[-1][uv].uv - L[0][uv].uv; det = q1.x * q2.y - q2.x * q1.y
                a = f.calc_area(); tot += a
                if abs(det) < 1e-9: wrong += a; continue                    # грань сложена в линию: текстура смазана
                g = (e1 * q2.y - e2 * q1.y) / det
                if g.length < 1e-6 or abs(g.normalized().dot(d)) < .8: wrong += a
            if tot and wrong / tot > .12: bad.append(f"{m}_{role}: волокна поперёк на {wrong / tot:.0%} площади")
    return bad

def prebuild(section):
    """SHARD=i/n: посчитать только свою долю моделей в кэш и выйти. n процессов сразу, потом обычная сборка берёт готовое"""
    kit.OPT_CACHE = os.path.join(os.path.dirname(os.path.abspath(kit.OUT)), "_cache", section)
    if not os.environ.get("SHARD"): return
    import optimize as opt
    i, n = map(int, os.environ["SHARD"].split("/"))
    size = lambda k: -sum(len(b.faces) for b in MODELS[k].values())
    for name in sorted(MODELS, key=size)[i::n]:
        for bm in MODELS[name].values(): bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        print("OPT", name, *opt.cached(name, MODELS[name], kit.OPT_CACHE))
    sys.exit(0)

def build(section, out):
    for s in seam_check(): print("SEAM ERR", s)
    prebuild(section)
    kit.finish(section, section + ".blend")
    path = os.path.join(out, "manifest.json"); man = json.load(open(path, encoding="utf-8"))
    for name, mm in man["models"].items():
        for part, L in mm["parts"].items():
            L.pop("colorMap", None); L.pop("normalMap", None)          # в игре — материал Roblox + Color, без своих картинок
            g = GRAIN.get(name, {}).get(part.split("_", 1)[1])
            if g: L["grain"] = g
    json.dump(man, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
