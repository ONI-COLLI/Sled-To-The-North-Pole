"""Рычаг автомата подарков — отдельной моделью, чтобы двигался. Картинка остаётся прежней (T_SantaWorkshopIn): развёртка не меняется.
blender --background --factory-startup Models/CandyPainted2/SantaWorkshopIn.blend --python blender/split_gift_lever.py -- Models/CandyLever/lever.fbx"""
import bpy, bmesh, sys
out = sys.argv[sys.argv.index("--") + 1]
src = bpy.data.objects["SantaWorkshopIn"]
if src.name not in bpy.context.scene.collection.objects: bpy.context.scene.collection.objects.link(src)
bpy.context.view_layer.objects.active = src
def lever(f):                                   # трубка и шарик: x 10.3..11.5, y 1.9..4.35, z 3..6.3
    return all(10.3 < v.co.x < 11.5 and 1.9 < v.co.y < 4.35 and 3.0 < v.co.z < 6.3 for v in f.verts)
arm = src.copy(); arm.data = src.data.copy(); arm.name = arm.data.name = "GiftLever"; bpy.context.scene.collection.objects.link(arm)
for o, keep in ((src, False), (arm, True)):
    for p in o.data.polygons: p.select = False
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bm = bmesh.new(); bm.from_mesh(o.data); kill = {f.index for f in bm.faces if lever(f) != keep}; bm.free()
    for p in o.data.polygons: p.select = p.index in kill
    for e in o.data.edges: e.select = False
    for v in o.data.vertices: v.select = False
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='FACE'); bpy.ops.mesh.delete(type='FACE'); bpy.ops.object.mode_set(mode='OBJECT')
rows = []
for o in (src, arm):
    o.data.materials.clear()                    # картинка уже в Roblox, второй раз не грузим
    lo = [min(v.co[i] for v in o.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in o.data.vertices) for i in range(3)]
    c = [(a + b) / 2 for a, b in zip(lo, hi)]; s = [b - a for a, b in zip(lo, hi)]
    rows.append(f"{o.name}|{-c[0]:.3f},{c[2]:.3f},{c[1]:.3f}|{s[0]:.3f},{s[2]:.3f},{s[1]:.3f}|{len(o.data.polygons)}")
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False)
open(out[:-4] + ".txt", "w").write("\n".join(rows)); print("SPLIT\n" + "\n".join(rows))
