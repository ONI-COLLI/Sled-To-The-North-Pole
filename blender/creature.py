"""Живой зверь: одна сетка, одна картинка, кости и веса. Образец движений — волки (Shared/WolfPose), код поз — Shared/BeastPose.
Форма каждой кости — своё поле расстояний F[кость]; по этим же полям считаются веса, поэтому сгибы плавные и красить веса не надо.
Морда на -Y, низ на z = 0, L = +x (в Studio это -X, левая сторона зверя, который смотрит на -Z).
Кости без поворотов: J[кость] = (родитель, точка сустава). Лапа: 1 бедро/плечо, 2 колено/локоть, 3 пятка/запястье."""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_beasts as pb
from paint_beasts import *
SK = {}                                    # имя зверя -> dict(J, F, s)

def rig(name, J, F, s=.16, feet=None): SK[name] = dict(J=J, F=F, s=s, feet=feet or {})
def last(**k): ITEMS[CUR[0]]["parts"][-1].update(k)
def soft(f, lo, hi, tris, col, fn, **k): skin(f, lo, hi, tris, col, fn, **k); last(bone=None)
def on(bone, *a, **k): add(*a, **k); last(bone=bone)
def tuftw(p, n, d, L, w, col, fn, th=.32): tuft(p, n, d, L, w, col, fn, th); last(bone=None, wp=np.array(p, float))
def tuftsw(f, c, pts, col, fn, L, w, flow, seed=1):
    q = random.Random(seed)
    for d in pts: p = surf(f, c, d); n = V(sc.sdf_normals(f, p[None], .05)[0]); k = q.uniform(.8, 1.2); tuftw(p, n, flow(p, n), L * k, w * k, col, fn)
def hide(full, h, lo, hi, tb, th, col, fb, fh, voxel, dens=1.7, kind="fluff"):
    """кожа целиком: голова (h > 0) гуще телом, но край общий, поэтому стыка на шее нет"""
    lo, hi = np.array(lo, float), np.array(hi, float); bm = sc.build(full, lo, hi, 16000, voxel)["_"]; bmesh.ops.triangulate(bm, faces=bm.faces); me = bpy.data.meshes.new("hide"); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new("hide", me); bpy.context.scene.collection.objects.link(ob); bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.context.tool_settings.mesh_select_mode = (False, False, True)
    def side_(): c = np.empty(len(me.polygons) * 3); me.polygons.foreach_get("center", c); return h(c.reshape(-1, 3)) > 0
    for head, want in ((False, tb), (True, th)):
        for _ in range(3):
            m = side_() == head; have = int(m.sum())
            if have <= want * 1.03: break
            me.polygons.foreach_set("select", m); me.update(); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.decimate(ratio=want / have); bpy.ops.object.mode_set(mode='OBJECT')
    m = side_(); print("HIDE", CUR[0], int((~m).sum()), int(m.sum()), flush=True)
    for head, fn, d in ((False, fb, 1.0), (True, fh, dens)):
        b = bmesh.new(); b.from_mesh(me); b.faces.ensure_lookup_table(); bmesh.ops.delete(b, geom=[f for f in b.faces if m[f.index] != head], context='FACES'); add(col, b, kind=kind, fn=fn, dens=d); last(bone=None)
    bpy.data.objects.remove(ob); bpy.data.meshes.remove(me); ITEMS[CUR[0]]["meta"]["weld"] = 1
def pair(d):
    """кости правой стороны из левых: X.. с L -> R, x -> -x"""
    out = dict(d)
    for k, v in d.items():
        i = k.rfind("L")
        if i > 0 and (i == len(k) - 1 or k[i + 1:].isdigit()):
            r = k[:i] + "R" + k[i + 1:]
            if callable(v): out[r] = (lambda g: lambda P: g(P * np.array([-1, 1, 1])))(v)
            else: p = v[0]; j = p.rfind("L"); out[r] = (p[:j] + "R" + p[j + 1:] if j > 0 and (j == len(p) - 1 or p[j + 1:].isdigit()) else p, (-v[1][0], v[1][1], v[1][2]))
    return out
def under(z0, k, yc):
    """клин рта: ниже линии z0 + k*(y - yc) и впереди угла рта yc"""
    return lambda P: np.maximum(P[:, 2] - z0 - k * (P[:, 1] - yc), P[:, 1] - yc)
def jaws(h, z0, k, yc, back=.3, gap=.012):
    """голова -> (верх, челюсть): рот закрыт, снаружи линия; челюсть уходит за угол рта внутрь головы, чтобы не было дыры"""
    g = under(z0, k, yc); up = cut(h, g, .03)
    a = inter(h, under(z0 - gap, k, yc - gap), .03); b = lambda P: np.maximum(np.maximum(h(P) + .10, P[:, 2] - z0 - k * (P[:, 1] - yc) + .02), P[:, 1] - yc - back)
    return up, U(a, b, k=.03)
def inmouth(k, z0, kk, yc, top, h=None, pink=C(196, 78, 98), dark=C(92, 34, 58)):
    """дёсны и нёбо: плоскость рта. top — верх (смотрит вниз) или челюсть (смотрит вверх)"""
    y = k.P[:, 1]; l = z0 + kk * (y - yc); m = (np.abs(k.P[:, 2] - l) < .07) * (y < yc + .5) * sm(.55, .8, k.N[:, 2] * (-1 if top else 1)); m = m * sm(-.02, -.07, h(k.P)) if h else m; k.over(pink, m); k.over(dark, m * sm(yc - .5, yc + .1, y))
def fang(bone, p, d, L, r, col=C(255, 250, 236)): p, d = V(p), V(d).normalized(); on(bone, col, tube([p - d * L * .25, p + d * L * .5, p + d * L], lambda t: r * (1.05 - t), 5, 2), kind="candy", dens=.8)

def weights(n, P):
    """P(N,3) -> (N, число костей): по полям костей"""
    S = SK[n]; names = list(S["J"]); D = np.full((len(P), len(names)), 9e9)
    for i, b in enumerate(names):
        if b in S["F"]: D[:, i] = S["F"][b](P)
    D -= D.min(axis=1)[:, None]; W = np.exp(-D / S["s"]); o = np.argsort(-W, axis=1)
    for r in range(4, W.shape[1]): W[np.arange(len(P)), o[:, r]] = 0
    W[W < .02] = 0; return W / W.sum(axis=1)[:, None]

def bind(out):
    """готовая сетка -> веса, скелет, файлы Имя.blend (меш + арматура) и Имя.npz (для листов поз)"""
    for n in [x for x in KEEP if x in SK]:
        S = SK[n]; f = os.path.join(out, n + ".blend"); parts = ITEMS[n]["parts"]; fit = S.get("fit", 1); names = list(S["J"])
        with bpy.data.libraries.load(os.path.abspath(f)) as (a, b): b.objects = [n]
        ob = b.objects[0]; me = ob.data; bpy.context.scene.collection.objects.link(ob); N = len(me.vertices); P = np.empty(N * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3) / fit
        vp = np.zeros(N, int); lv = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); vp[lv] = np.repeat(KEEP[n], 3); W = weights(n, P)
        for i, p in enumerate(parts):
            m = vp == i + 1
            if p.get("wp") is not None: W[m] = weights(n, p["wp"][None])[0]
            elif p.get("bone") in names: W[m] = 0; W[m, names.index(p["bone"])] = 1
        ar = bpy.data.armatures.new(n + "Rig"); ao = bpy.data.objects.new(n + "Rig", ar); bpy.context.scene.collection.objects.link(ao); bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT'); J = {}
        for b_, (pa, pos) in S["J"].items():
            e = ar.edit_bones.new(b_); e.head = V(pos) * fit; e.tail = e.head + V((0, .3 * fit, 0)); e.roll = 0; J[b_] = e
            if pa: e.parent = J[pa]
        bpy.ops.object.mode_set(mode='OBJECT')
        for i, b_ in enumerate(names):
            g = ob.vertex_groups.new(name=b_)
            for v in np.nonzero(W[:, i] > 0)[0]: g.add([int(v)], float(W[v, i]), 'REPLACE')
        ob.parent = ao; md = ob.modifiers.new("Rig", "ARMATURE"); md.object = ao
        uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers.active.data.foreach_get("uv", uv); nr = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", nr)
        np.savez(os.path.join(out, n + ".npz"), co=P * fit, tri=lv.reshape(-1, 3), uv=uv.reshape(-1, 2), nr=nr.reshape(-1, 3), W=W, names=names, parents=[S["J"][x][0] or "" for x in names], pos=np.array([S["J"][x][1] for x in names]) * fit)
        bpy.data.libraries.write(os.path.abspath(f), {ob, ao}, fake_user=True); info = json.load(open(f[:-6] + ".json", encoding="utf8")); info["bones"] = len(names); info["feet"] = {k: [q * fit for q in v] for k, v in S["feet"].items()}; json.dump(info, open(f[:-6] + ".json", "w", encoding="utf8"), ensure_ascii=False)
        print("PAINTED BOUND", n, len(me.polygons), "треуг.,", N, "верш.,", len(names), "костей", flush=True)
def start(ALL):
    ov = pk.uv_overlap
    def keep(me, size): a = np.empty(len(me.polygons), np.int32); me.attributes["pid"].data.foreach_get("value", a); KEEP[me.name] = a.copy(); return ov(me, size)
    pk.uv_overlap = keep; pk.shade = lambda c: c * .56 + C(64, 58, 140) * .2; soften()
    for a in ALL.values(): pass
    run(ALL); bind(sys.argv[sys.argv.index("--") + 1])
