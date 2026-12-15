"""Один FBX без текстур для импорта раздела в Studio + meta.json с ожидаемыми центрами деталей.
blender --background Models/Sled/Sled.blend --python blender/export_for_studio.py -- Models/Sled/import SledSet Kit
Третий аргумент — подстрока имён моделей, которые НЕ экспортировать.
"""
import bpy, sys, os, json
from mathutils import Vector
out, name, skip = sys.argv[sys.argv.index("--") + 1:][:3]
os.makedirs(out, exist_ok=True)
bpy.ops.object.select_all(action='DESELECT')
meta, tris = {}, 0
for o in bpy.data.objects:
    if o.type != 'MESH' or skip in o.name.split("_")[0]:
        continue
    o.select_set(True)
    for s in o.material_slots:            # без текстур: цвет и материал ставятся в Studio по манифесту
        if s.material and s.material.use_nodes:
            for n in [n for n in s.material.node_tree.nodes if n.type == 'TEX_IMAGE']:
                s.material.node_tree.nodes.remove(n)
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
    meta[o.name] = {"c": [round(v, 4) for v in (lo + hi) / 2], "s": [round(v, 4) for v in hi - lo], "tris": len(o.data.loop_triangles)}
bpy.ops.export_scene.fbx(filepath=os.path.join(out, name + ".fbx"), use_selection=True, object_types={'MESH'},
                         axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True,
                         apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False,
                         path_mode='STRIP', embed_textures=False)
json.dump(meta, open(os.path.join(out, name + "_meta.json"), "w"), indent=0)
print("EXPORTED", len(meta), "meshes", tris, "tris", max(m["tris"] for m in meta.values()), "max tris per mesh")
