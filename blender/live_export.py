"""Живые звери (меш + кости) в FBX, по файлу на зверя. blender --background --factory-startup --python blender/live_export.py -- Models/BeastsLive ПАПКА Fox,Husky,...
Рядом Имя.txt: центр и размер меша в осях Studio, кости от опоры. Картинка внутри файла."""
import bpy, sys, os
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; D, out = A[:2]
for n in A[2].split(","):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (a, b): b.objects = [n, n + "Rig"]
    o, r = b.objects; bpy.context.scene.collection.objects.link(o); bpy.context.scene.collection.objects.link(r); o.data.name = "Skin"; o.name = "Skin"; m = o.data.materials[0]; m.name = n
    im = next(t for t in m.node_tree.nodes if t.type == 'TEX_IMAGE'); im.image.filepath = os.path.abspath(os.path.join(D, f"T_{n}.png")); im.image.reload(); o.select_set(True); r.select_set(True); bpy.context.view_layer.objects.active = r
    lo, hi = (Vector([g(v.co[i] for v in o.data.vertices) for i in range(3)]) for g in (min, max)); c, s = (lo + hi) / 2, hi - lo
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, f"Live{n}.fbx"), use_selection=True, object_types={'MESH', 'ARMATURE'}, axis_forward='-Z', axis_up='Y', bake_space_transform=False, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', use_armature_deform_only=False, add_leaf_bones=False, bake_anim=False, path_mode='COPY', embed_textures=True)
    open(os.path.join(out, f"Live{n}.txt"), "w").write("\n".join([f"{n}|{-c.x:.4f},{c.z:.4f},{c.y:.4f}|{s.x:.4f},{s.z:.4f},{s.y:.4f}"] + [f"{b_.name}|{-b_.head_local.x:.4f},{b_.head_local.z:.4f},{b_.head_local.y:.4f}|{b_.parent.name if b_.parent else ''}" for b_ in r.data.bones])); print("LIVE", n, len(o.data.polygons), os.path.getsize(os.path.join(out, f"Live{n}.fbx")) // 1024, "КБ")
