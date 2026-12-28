"""Колокол храма и било — отдельными моделями, чтобы качались. Картинка прежняя (MountainTemple): развёртка не меняется.
blender --background --factory-startup Models/WondersPainted/MountainTemple.blend --python blender/split_temple_bell.py -- Models/TempleBell/bell.fbx"""
import bpy, bmesh, sys, collections
out = sys.argv[sys.argv.index("--") + 1]
src = bpy.data.objects["MountainTemple"]
if src.name not in bpy.context.scene.collection.objects: bpy.context.scene.collection.objects.link(src)
def isl(me):                                    # связные куски: колокол, язык, кольцо, бревно, верёвки целиком
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=[], dist=0); bm.faces.ensure_lookup_table()
    key = lambda v: tuple(round(c, 3) for c in v.co); par = {}
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for v in bm.verts: par.setdefault(key(v), key(v))
    for fc in bm.faces:
        k = [key(v) for v in fc.verts]
        for q in k[1:]: par[f(q)] = f(k[0])
    g = collections.defaultdict(list)
    for fc in bm.faces: g[f(key(fc.verts[0]))].append(fc.index)
    box = {}
    for r, fs in g.items():
        P = [v.co for i in fs for v in bm.faces[i].verts]; box[r] = [min(p[i] for p in P) for i in range(3)] + [max(p[i] for p in P) for i in range(3)]
    bm.free(); return g, box
g, box = isl(src.data); part = {}
for r, b in box.items():
    inb = lambda x0, x1, y0, y1, z0, z1: b[0] > x0 and b[3] < x1 and b[1] > y0 and b[4] < y1 and b[2] > z0 and b[5] < z1
    t = "bell" if inb(-2.75, 2.75, -2.75, 2.75, 4.7, 11.75) and not inb(-3, 3, 3, 9, 0, 9) else "log" if inb(2.5, 9.0, -1.2, .6, 6.5, 12.0) else None
    if t: print("ISL", t, [round(v, 2) for v in b], len(g[r]))
    for i in g[r]: part[i] = t
# скобы на балке остаются на месте
objs = []
for name, want in (("MountainTempleOpen", None), ("TempleBell", "bell"), ("TempleLog", "log")):
    o = src.copy(); o.data = src.data.copy(); o.name = o.data.name = name; bpy.context.scene.collection.objects.link(o); objs.append(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    for p in o.data.polygons: p.select = part.get(p.index) != want
    for e in o.data.edges: e.select = False
    for v in o.data.vertices: v.select = False
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='FACE'); bpy.ops.mesh.delete(type='FACE'); bpy.ops.object.mode_set(mode='OBJECT')
rows = []
for o in objs:
    lo = [min(v.co[i] for v in o.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in o.data.vertices) for i in range(3)]
    c = [(a + b) / 2 for a, b in zip(lo, hi)]; s = [b - a for a, b in zip(lo, hi)]
    rows.append(f"{o.name}|{-c[0]:.3f},{c[2]:.3f},{c[1]:.3f}|{s[0]:.3f},{s[2]:.3f},{s[1]:.3f}|{len(o.data.polygons)}")
bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.data.materials.clear(); o.select_set(True)
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False)
open(out[:-4] + ".txt", "w").write("\n".join(rows)); print("SPLIT\n" + "\n".join(rows))
