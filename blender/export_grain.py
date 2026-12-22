"""FBX раздела на hq.py для переноса в Studio: дерево повёрнуто волокнами вдоль X меша.
Материал Roblox на MeshPart не смотрит на развёртку: рисунок Wood идёт вдоль местной оси X детали (проверено в Studio 22.12).
Поэтому меш с полем grain крутим вокруг своего центра так, чтобы волокна легли на X, а в Studio деталь поворачиваем обратно.
blender --background Models/X/X.blend --python blender/export_grain.py -- out.fbx
Имя меша: Модель_Роль_x_y_z_HEX_Материал (как в export_packed.py). Рядом out.txt: строки «Модель_Роль|поворот обратно в осях Studio (x,y,z,w)|размер|треугольники»."""
import bpy, sys, os, json
from mathutils import Vector, Matrix
out = sys.argv[sys.argv.index("--") + 1]
man = json.load(open(os.path.join(os.path.dirname(bpy.data.filepath), "manifest.json"), encoding="utf-8"))["models"]
look = {tuple(p.split("_", 1)): L for m in man.values() for p, L in m["parts"].items()}
num = lambda v: ("n" if v < 0 else "") + str(abs(round(v * 1000)))
T = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))                 # оси Blender -> Studio
bpy.ops.object.select_all(action='DESELECT'); rows = []; tris = 0
for o in list(bpy.data.objects):
    if o.type != 'MESH' or "_" not in o.name: continue
    model, role = o.name.split("_", 1); L = look.get((model, role))
    if not L: continue
    for s in o.material_slots:
        if s.material and s.material.use_nodes:
            for t in [t for t in s.material.node_tree.nodes if t.type == 'TEX_IMAGE']: s.material.node_tree.nodes.remove(t)
    me = o.data; assert o.matrix_world == Matrix.Identity(4), o.name
    R = Vector(L["grain"]).normalized().rotation_difference(Vector((1, 0, 0))).to_matrix() if L.get("grain") else Matrix.Identity(3)
    q = [R @ v.co for v in me.vertices]
    lo, hi = (Vector([f(p[i] for p in q) for i in range(3)]) for f in (min, max)); C = R.inverted() @ ((lo + hi) / 2)
    if R != Matrix.Identity(3):
        nr = [R @ n.vector for n in me.corner_normals]
        me.transform(Matrix.Translation(C) @ R.to_4x4() @ Matrix.Translation(-C)); me.normals_split_custom_set(nr)
    me.calc_loop_triangles(); k = len(me.loop_triangles); tris += k; assert k < 20000, o.name
    back = (T @ R.inverted() @ T.inverted()).to_quaternion(); sz = hi - lo
    rows.append(f"{model}_{role}|{back.x:.5f},{back.y:.5f},{back.z:.5f},{back.w:.5f}|{sz.x:.3f},{sz.z:.3f},{sz.y:.3f}|{k}")
    o.name = f"{model}_{role}_{'_'.join(map(num, C))}_{L['color'][1:]}_{L['material'].replace('SmoothPlastic', 'SP')}"
    assert len(o.name) <= 63 and "." not in o.name, o.name
    o.select_set(True)
bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y',
                         bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL',
                         mesh_smooth_type='FACE', add_leaf_bones=False, path_mode='STRIP', embed_textures=False)
open(out[:-4] + ".txt", "w", encoding="utf-8").write("\n".join(rows))
print("PACKED", os.path.basename(out), len(rows), "meshes", tris, "tris")
