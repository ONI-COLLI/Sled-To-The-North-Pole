"""Погнутые корпуса и полозья саней для всех скинов (настоящая деформация геометрии).
blender --background Models/Sled/Sled.blend --python blender/bent_sleighs.py -- Models/Sled/bent
Sled.blend не меняется. Пишет SleighsBent.fbx, SleighsBent_meta.json, SleighsBent_params.json и превью SleighsBent.jpg.
Имена: Sleigh<Скин>Bent_<роль>. Сиденья (роль Seat) не гнутся: в игре их заменяют детали набора.
Деформаций две, одинаковые для всех скинов: корпус (всё, кроме Metal) и полозья (Metal).
Их параметры пишутся в SleighsBent_params.json для справки.
"""
import bpy, bmesh, sys, os, json, math, random
from mathutils import Vector, Matrix, noise

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
SKINS = {"Sleigh" + k for k in ("Classic", "Candy", "Pine", "Gold", "Midnight", "Ginger", "Aurora", "Ice")}
groups = {}
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name.split("_")[0] in SKINS:
        groups.setdefault(o.name.split("_")[0], []).append(o)

def role(o):
    r = o.name.split("_", 1)[1]
    for k in ("Body", "Trim", "Frame", "Metal", "Tip", "Seat", "Knob", "Stand", "Lamp"):
        if r.endswith(k): return k
    return r

def bbox(objs):
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi

def params(seed, lo, hi, bend, sag, twist_deg, ndents, depth):
    rnd = random.Random(seed)
    c = (lo + hi) / 2
    size = hi - lo
    r = min(max(0.38 * sorted(size)[1], 0.7), 2.2)
    dents = []
    for _ in range(ndents):
        p = Vector((rnd.uniform(lo.x, hi.x), rnd.uniform(lo.y, hi.y), rnd.uniform(lo.z + 0.3 * size.z, hi.z)))
        a = rnd.choice((0, 0, 1))                        # борта и торцы
        s = rnd.choice((-1, 1))
        p[a] = hi[a] if s > 0 else lo[a]
        d = Vector((0, 0, 0)); d[a] = -s
        d += Vector((rnd.uniform(-.25, .25), rnd.uniform(-.25, .25), rnd.uniform(-.15, .15)))
        d.normalize()
        dents.append({"p": [round(v, 3) for v in p], "d": [round(v, 3) for v in d],
                      "r": round(r * rnd.uniform(0.8, 1.2), 3), "depth": round(r * depth * rnd.uniform(0.8, 1.2), 3)})
    return {"c": [round(v, 3) for v in c], "loz": round(lo.z, 3), "L": round(size.y / 2, 3),
            "bend": bend * rnd.choice((-1, 1)), "sag": sag, "sagEnd": rnd.choice((-1, 1)),
            "twist": round(math.radians(twist_deg) * rnd.choice((-1, 1)), 4), "dents": dents}

def deformer(P, rough):
    c = Vector(P["c"]); seed = Vector((3.1, 7.7, 1.3))
    def f(p):
        q = p.copy()
        t = (p.y - c.y) / P["L"]
        for d in P["dents"]:
            k = (p - Vector(d["p"])).length / d["r"]
            if k < 1: q += Vector(d["d"]) * d["depth"] * (1 - k * k) ** 2
        q.x += P["bend"] * t * t
        if t * P["sagEnd"] > 0: q.z -= P["sag"] * abs(t) ** 1.6
        a = P["twist"] * t
        x, z = q.x - c.x, q.z - P["loz"]
        q.x = c.x + x * math.cos(a) - z * math.sin(a)
        q.z = P["loz"] + x * math.sin(a) + z * math.cos(a)
        if rough: q += Vector(noise.noise_vector(p * 1.7 + seed)) * rough
        return q
    return f

ref = groups["SleighClassic"]
PB = params(11, *bbox([o for o in ref if role(o) not in ("Metal", "Tip", "Seat", "Knob", "Stand")]), bend=0.28, sag=0.3, twist_deg=3.5, ndents=6, depth=0.3)
PR = params(23, *bbox([o for o in ref if role(o) == "Metal"]), bend=0.45, sag=0.35, twist_deg=6, ndents=3, depth=0.3)
json.dump({"body": PB, "runners": PR}, open(os.path.join(out, "SleighsBent_params.json"), "w"), indent=1)
fb, fr = deformer(PB, 0.03), deformer(PR, 0.03)

col = bpy.data.collections.new("BentSleighs")
bpy.context.scene.collection.children.link(col)
bent, meta = {}, {}
for name, objs in sorted(groups.items()):
    bent[name] = []
    for o in objs:
        r = role(o)
        if r in ("Seat", "Knob", "Stand"): continue
        f = fr if r in ("Metal", "Tip") else fb
        me = o.data.copy()
        bm = bmesh.new(); bm.from_mesh(me)
        bm.transform(o.matrix_world)
        for _ in range(4):
            long = [e for e in bm.edges if e.calc_length() > 1.7]
            if not long: break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for v in bm.verts: v.co = f(v.co)
        bm.normal_update()
        bm.to_mesh(me); bm.free()
        nm = name + "Bent_" + o.name.split("_", 1)[1]
        me.name = nm
        ob = bpy.data.objects.new(nm, me)
        col.objects.link(ob)
        bent[name].append(ob)
        pts = [v.co for v in me.vertices]
        l2 = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        h2 = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        meta[nm] = {"c": [round(v, 4) for v in (l2 + h2) / 2], "s": [round(v, 4) for v in h2 - l2], "tris": len(me.polygons)}

bpy.ops.object.select_all(action='DESELECT')
for obs in bent.values():
    for ob in obs: ob.select_set(True)
for nm in meta:                                                    # центр в имени: формат export_packed.py
    bpy.data.objects[nm].name = nm + "".join("_" + ("n" if v < 0 else "") + str(abs(round(v * 1000))) for v in meta[nm]["c"])
bpy.ops.export_scene.fbx(filepath=os.path.join(out, "SleighsBent.fbx"), use_selection=True, object_types={'MESH'},
                         axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True,
                         apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False,
                         path_mode='STRIP', embed_textures=False)
json.dump(meta, open(os.path.join(out, "SleighsBent_meta.json"), "w"), indent=0)
print("EXPORTED", len(meta), "meshes", sum(m["tris"] for m in meta.values()), "tris, max", max(m["tris"] for m in meta.values()))
print("ROLES", sorted(set(o.name.split("_", 1)[1] for o in groups["SleighCandy"])))

# ---------------------------------------------------------------- превью: слева целые, справа погнутые
scene = bpy.context.scene
scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.light = 'STUDIO'; scene.display.shading.color_type = 'MATERIAL'
scene.display.shading.show_shadows = True; scene.display.shading.show_cavity = True
scene.render.resolution_x, scene.render.resolution_y = 1800, 1100
scene.render.image_settings.file_format = "JPEG"; scene.render.image_settings.quality = 88
scene.view_settings.view_transform = "Standard"
if scene.world is None: scene.world = bpy.data.worlds.new("W")
scene.world.color = (0.55, 0.7, 0.9)
for m in bpy.data.materials:
    if m.use_nodes:
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            c = b.inputs["Base Color"].default_value
            m.diffuse_color = (c[0] ** 0.45, c[1] ** 0.45, c[2] ** 0.45, 1)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = 'ORTHO'
for o in bpy.data.objects:
    if o.type == 'MESH': o.hide_render = True
for i, name in enumerate(("SleighClassic", "SleighCandy")):
    for objs, dx in (([o for o in groups[name] if role(o) not in ("Seat", "Knob", "Stand")], -6), (bent[name], 6)):
        for o in objs:
            o.hide_render = False
            o.matrix_world = Matrix.Translation(Vector((dx + i * 26, 0, 0))) @ o.matrix_world
cam.location = (13 + 45, -55, 50)
cam.rotation_euler = (Vector((13, 0, 2)) - Vector(cam.location)).to_track_quat('-Z', 'Y').to_euler()
cam.data.ortho_scale = 62
scene.render.filepath = os.path.abspath(os.path.join(out, "SleighsBent.jpg"))
bpy.ops.render.render(write_still=True)
print("RENDERED")
