"""FBX раздела для переноса в Studio: центр детали, цвет и материал записаны в имени меша,
поэтому сценарию переноса не нужна отдельная таблица.
blender --background Models/X/X.blend --python blender/export_packed.py -- out.fbx [пропустить,модели,...]
Имя: Модель_Роль_x_y_z_HEX_Материал, координаты Blender в тысячных, минус записан как n.
Погнутые модели пакуют себя сами (bent_*.py): цвет они берут у целых."""
import bpy, sys, os, json
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]; skip = tuple(args[1].split(",")) if len(args) > 1 else ()
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
man = json.load(open(os.path.join(os.path.dirname(bpy.data.filepath), "manifest.json"), encoding="utf-8"))
look = {}
for name, m in man["models"].items():
    for part, L in m["parts"].items(): look[tuple(part.split("_", 1))] = L
num = lambda v: ("n" if v < 0 else "") + str(abs(round(v * 1000)))
bpy.ops.object.select_all(action='DESELECT')
n = tris = big = 0
for o in list(bpy.data.objects):
    if o.type != 'MESH' or "_" not in o.name: continue
    model, role = o.name.split("_", 1)
    if skip and model.startswith(skip): continue
    for s in o.material_slots:
        if s.material and s.material.use_nodes:
            for t in [t for t in s.material.node_tree.nodes if t.type == 'TEX_IMAGE']: s.material.node_tree.nodes.remove(t)
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    c = [(min(p[i] for p in pts) + max(p[i] for p in pts)) / 2 for i in range(3)]
    o.data.calc_loop_triangles(); k = len(o.data.loop_triangles); tris += k; big = max(big, k); n += 1
    L = look.get((model, role))
    o.name = f"{model}_{role}_{'_'.join(map(num, c))}" + (f"_{L['color'][1:]}_{L['material'].replace('SmoothPlastic', 'SP')}" if L else "")
    assert len(o.name) <= 63 and "." not in o.name, o.name
    o.select_set(True)
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y',
                         bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL',
                         mesh_smooth_type='FACE', add_leaf_bones=False, path_mode='STRIP', embed_textures=False)
print("PACKED", os.path.basename(out), n, "meshes", tris, "tris, max", big)
