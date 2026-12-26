"""Рисованные модели одним FBX с картинками внутри. blender --background --factory-startup --python blender/paint_export.py -- ПАПКА out.fbx [Модель,Модель]
Рядом out.txt: имя|центр в осях Studio от точки опоры|размер|треугольники."""
import bpy, sys, os, glob, json
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; D, out = A[:2]; want = A[2].split(",") if len(A) > 2 else None
bpy.ops.wm.read_factory_settings(use_empty=True); rows = []
for f in sorted(glob.glob(os.path.join(D, "*.blend"))):
    n = os.path.basename(f)[:-6]
    if want and n not in want: continue
    with bpy.data.libraries.load(os.path.abspath(f)) as (a, b): b.objects = [n]
    o = b.objects[0]; bpy.context.scene.collection.objects.link(o); o.data.name = n; o.select_set(True); m = o.data.materials[0]; m.name = n
    im = next(t for t in m.node_tree.nodes if t.type == 'TEX_IMAGE'); t = n if os.path.exists(os.path.join(D, f"T_{n}.png")) else n.split("_")[0]      # Зверь_Кость: картинка общая на зверя
    im.image.filepath = os.path.abspath(os.path.join(D, f"T_{t}.png")); im.image.reload()
    if t != n and t in bpy.data.materials: o.data.materials[0] = bpy.data.materials[t]; m = o.data.materials[0]
    if n.endswith("Glow") and os.environ.get("PLAIN_GLOW"): m.node_tree.nodes.remove(im)  # светящимся частям картинка не нужна: в Studio это Neon
    lo, hi = (Vector([g(v.co[i] for v in o.data.vertices) for i in range(3)]) for g in (min, max)); c = (lo + hi) / 2; s = hi - lo; k = len(o.data.polygons); assert k < 20000
    rows.append(f"{n}|{-c.x:.3f},{c.z:.3f},{c.y:.3f}|{s.x:.3f},{s.z:.3f},{s.y:.3f}|{k}")
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y', bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL',
                         mesh_smooth_type='FACE', add_leaf_bones=False, path_mode='COPY', embed_textures=True)
open(out[:-4] + ".txt", "w").write("\n".join(rows)); print("PACKED", len(rows)); print("\n".join(rows))
