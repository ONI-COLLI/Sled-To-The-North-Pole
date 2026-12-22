"""Погнутые версии запчастей саней: настоящая деформация геометрии (изгиб, скручивание, вмятины).
blender --background Models/Sled/Sled.blend --python blender/bent_parts.py -- Models/Sled/bent
Sled.blend не меняется. Пишет SledBent.blend, PartsBent.fbx, PartsBent_meta.json и превью PartsBent_N.jpg.
Имена: Part<Имя>Bent_<роль>. Деформация одна на всю модель, поэтому куски остаются состыкованы.
"""
import bpy, bmesh, sys, os, json, math, random
from mathutils import Vector, Matrix, noise

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
groups = {}
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name.startswith("Part"):
        groups.setdefault(o.name.split("_")[0], []).append(o)

def bbox(objs):
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi

def deformer(name, lo, hi):
    rnd = random.Random(sum(ord(c) * (i + 3) for i, c in enumerate(name)))
    size = hi - lo
    c = (lo + hi) / 2
    ax = 0 if size.x >= size.y else 1            # длинная горизонтальная ось
    side = 1 - ax
    L = max(size[ax], 0.01) / 2
    bend = min(0.07 * size[ax], 0.9) * rnd.choice((-1, 1))      # дуга вбок
    sag = min(0.05 * size[ax], 0.6)                               # один конец провис
    sag_end = rnd.choice((-1, 1))
    twist = math.radians(rnd.uniform(9, 16)) * rnd.choice((-1, 1))
    lean = math.radians(rnd.uniform(4, 8)) * rnd.choice((-1, 1)) # завал набок
    dims = sorted(size)
    r = min(max(0.38 * dims[1], 0.7), 2.4)
    dents = []
    for _ in range(4):
        p = Vector((rnd.uniform(lo.x, hi.x), rnd.uniform(lo.y, hi.y), rnd.uniform(lo.z, hi.z)))
        a = rnd.choice((0, 1, 1, 2))                               # чаще удары сбоку и спереди
        s = rnd.choice((-1, 1)) if a != 2 else 1
        p[a] = hi[a] if s > 0 else lo[a]
        d = Vector((0, 0, 0)); d[a] = -s
        d += Vector((rnd.uniform(-.3, .3), rnd.uniform(-.3, .3), rnd.uniform(-.2, .2)))
        dents.append((p, d.normalized(), r * rnd.uniform(0.7, 1.2), r * rnd.uniform(0.28, 0.42)))
    seed = Vector((rnd.uniform(0, 50), rnd.uniform(0, 50), rnd.uniform(0, 50)))

    def f(p):
        q = p.copy()
        t = (p[ax] - c[ax]) / L
        for dp, dd, dr, depth in dents:                            # вмятины
            k = (p - dp).length / dr
            if k < 1:
                q += dd * depth * (1 - k * k) ** 2
        q[side] += bend * t * t                                    # дуга
        if t * sag_end > 0:
            q.z -= sag * abs(t) ** 1.6                             # провис
        a = twist * t + lean                                       # скручивание вокруг длинной оси
        y, z = q[side] - c[side], q.z - lo.z
        q[side] = c[side] + y * math.cos(a) - z * math.sin(a)
        q.z = lo.z + y * math.sin(a) + z * math.cos(a)
        n = noise.noise_vector(p * 1.7 + seed)                     # мятость
        q += Vector(n) * 0.05
        return q
    return f

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_grain
one, pair = {}, {}                                                 # одна сторона пары гнётся вместе с парой
for name in export_grain.ONE:
    for side in ("One", "OneL"):
        pair[name + side] = name
        for o in groups[name]:
            me = o.data.copy()
            if not export_grain.half(me, side == "OneL"): continue
            ob = bpy.data.objects.new(name + side + "_" + o.name.split("_", 1)[1], me); bpy.context.scene.collection.objects.link(ob)
            ob.hide_render = True; one.setdefault(name + side, []).append(ob)

col = bpy.data.collections.new("Bent")
bpy.context.scene.collection.children.link(col)
bent, meta = {}, {}
for name, objs in sorted(list(groups.items()) + list(one.items())):
    whole = pair.get(name, name)
    lo, hi = bbox(groups[whole])
    f = deformer(whole, lo, hi)
    bent[name] = []
    for o in objs:
        me = o.data.copy()
        bm = bmesh.new(); bm.from_mesh(me)
        bm.transform(o.matrix_world)
        for _ in range(4):                                         # дробим длинные рёбра, чтобы было что гнуть
            long = [e for e in bm.edges if e.calc_length() > 1.3]
            if not long: break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for v in bm.verts: v.co = f(v.co)
        bm.normal_update()
        bm.to_mesh(me); bm.free()
        if 'custom_normal' in me.attributes: me.attributes.remove(me.attributes['custom_normal'])  # нормали целой детали после изгиба врут
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38))
        nm = name + "Bent_" + o.name.split("_", 1)[1]
        me.name = nm
        ob = bpy.data.objects.new(nm, me)
        col.objects.link(ob)
        bent[name].append(ob)
        pts = [v.co for v in me.vertices]
        l2 = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        h2 = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        meta[nm] = {"c": [round(v, 4) for v in (l2 + h2) / 2], "s": [round(v, 4) for v in h2 - l2], "tris": len(me.polygons)}

# FBX для Studio: дерево волокнами вдоль X меша (export_grain.py)
look = export_grain.manifest(os.path.dirname(bpy.data.filepath))
items = []
for name, obs in sorted(bent.items()):
    for ob in obs:
        r = ob.name.split("_", 1)[1]
        items.append((ob, name + "Bent", r, look[(pair.get(name, name), r)], False))
export_grain.pack(items, os.path.join(out, "PartsBent.fbx"))
rest = sys.argv[sys.argv.index("--") + 2:]
if rest:                                                           # второй аргумент: отдельный файл с одиночными …OneBent, …OneLBent и с деталями из третьего (через запятую)
    more = rest[1].split(",") if len(rest) > 1 else []
    export_grain.pack(items, rest[0], lambda m: m.endswith(("OneBent", "OneLBent")) or m in more)
json.dump(meta, open(os.path.join(out, "PartsBent_meta.json"), "w"), indent=0)
print("EXPORTED", len(meta), "meshes", sum(m["tris"] for m in meta.values()), "tris, max", max(m["tris"] for m in meta.values()))
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(out, "SledBent.blend")), copy=True)

# ---------------------------------------------------------------- превью: слева целая, справа погнутая
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.light = 'STUDIO'; scene.display.shading.color_type = 'MATERIAL'
scene.display.shading.show_shadows = True; scene.display.shading.show_cavity = True
scene.render.resolution_x, scene.render.resolution_y = 1800, 1100
scene.render.film_transparent = False
scene.render.image_settings.file_format = "JPEG"; scene.render.image_settings.quality = 88
scene.view_settings.view_transform = "Standard"
if scene.world is None: scene.world = bpy.data.worlds.new("W")
scene.world.color = (0.55, 0.7, 0.9)
for m in bpy.data.materials:                                      # цвет материала для Workbench
    if m.use_nodes:
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            c = b.inputs["Base Color"].default_value
            m.diffuse_color = (c[0] ** 0.45, c[1] ** 0.45, c[2] ** 0.45, 1)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = 'ORTHO'
names = sorted(groups)
for o in bpy.data.objects:
    if o.type == 'MESH': o.hide_render = True
PER = 6
for page in range(0, len(names), PER):
    shown = []
    for i, name in enumerate(names[page:page + PER]):
        lo, hi = bbox(groups[name]); c = (lo + hi) / 2
        cx, cy = (i % 3) * 34, -(i // 3) * 32
        for objs, dx in ((groups[name], -7.5), (bent[name], 7.5)):
            for o in objs:
                o.hide_render = False
                o.matrix_world = Matrix.Translation(Vector((cx + dx - c.x, cy - c.y, -lo.z))) @ o.matrix_world
                shown.append(o)
    cam.location = (34 + 60, -16 - 75, 80)
    cam.rotation_euler = (Vector((34, -16, 2)) - Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler()
    cam.data.ortho_scale = 96
    scene.render.filepath = os.path.abspath(os.path.join(out, "PartsBent_%d.jpg" % (page // PER + 1)))
    bpy.ops.render.render(write_still=True)
    for o in shown: o.hide_render = True
print("RENDERED")
