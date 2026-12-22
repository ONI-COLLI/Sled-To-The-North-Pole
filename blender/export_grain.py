"""FBX раздела на hq.py для переноса в Studio: дерево повёрнуто волокнами вдоль X меша.
Материал Roblox на MeshPart не смотрит на развёртку: рисунок Wood идёт вдоль местной оси X детали (проверено в Studio 22.12).
Поэтому меш с полем grain крутим вокруг своего центра так, чтобы волокна легли на X, а в Studio деталь поворачиваем обратно.
blender --background Models/X/X.blend --python blender/export_grain.py -- out.fbx [начало имени,...]
Второй аргумент — какие модели брать (по началу имени); с «-» в начале — какие пропустить.
Имя меша: Модель_Роль_x_y_z_HEX_Материал_Rn; у погнутых и одиночных полозьев (…Bent, …One) без цвета: Модель_Роль_x_y_z_Rn,
цвет и материал они берут у целой детали. Рядом out.txt: сначала повороты «Rn|x,y,z,w» (в осях Studio), потом
«Модель_Роль|Rn|размер|треугольники». Парные детали (список ONE) дают ещё <Имя>One и <Имя>OneL: только правую и только левую сторону.
pack() зовут и bent_parts.py, bent_sleighs.py."""
import bpy, bmesh, sys, os, json
from mathutils import Vector, Matrix

T = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))                 # оси Blender -> Studio
ONE = ("PartSkis", "PartRunnersSteel", "PartSpikes", "PartTracks", "PartLanterns", "PartWolfGuard")   # парные детали: в игре по одной
num = lambda v: ("n" if v < 0 else "") + str(abs(round(v * 1000)))

def manifest(folder):
    man = json.load(open(os.path.join(folder, "manifest.json"), encoding="utf-8"))["models"]
    return {tuple(p.split("_", 1)): L for m in man.values() for p, L in m["parts"].items()}

def grain_of(model, role, L):
    if L.get("grain"): return L["grain"]
    return (0, 1, 0) if model.startswith("Sleigh") and role.endswith("Body") else None    # борта: доски вдоль саней

def half(me, left=False):
    """одна правая сторона (в Studio X > 1.6) или левая: поперечины между полозьями остаются за чертой"""
    k = -1 if left else 1
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(v.co.x * k > -1.6 for v in f.verts)], context='FACES')
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    # у носков остаются шарики и втулки перекладины: узкие куски впереди y = -11.3
    tag = bmesh.ops.find_doubles(bm, verts=bm.verts, dist=1e-4)["targetmap"]; seen, drop = set(), []
    near = {}
    for v, w in tag.items(): near.setdefault(v, []).append(w); near.setdefault(w, []).append(v)
    for v in bm.verts:
        if v in seen: continue
        stack, isl = [v], []; seen.add(v)
        while stack:
            u = stack.pop(); isl.append(u)
            for w in [e.other_vert(u) for e in u.link_edges] + near.get(u, []):
                if w not in seen: seen.add(w); stack.append(w)
        xs = [u.co.x for u in isl]
        if max(xs) - min(xs) < 0.45 and sum(u.co.y for u in isl) / len(isl) < -11.3: drop += isl
    bmesh.ops.delete(bm, geom=drop, context='VERTS')
    n = len(bm.faces); bm.to_mesh(me); bm.free()
    return n

def pack(items, out, want=lambda model: True):
    """items: (объект, модель, роль, L, писать ли цвет). Исходные объекты не меняются."""
    jobs = [(o, m, r, L, c, None) for o, m, r, L, c in items]
    for o, m, r, L, c in items:
        if m in ONE: jobs += [(o, m + "One", r, L, False, "R"), (o, m + "OneL", r, L, False, "L")]
    jobs = [j for j in jobs if want(j[1])]
    bpy.ops.object.select_all(action='DESELECT')
    rots, rows, made, total, big = [], [], [], 0, 0
    for o, model, role, L, colored, cut in jobs:
        assert o.matrix_world == Matrix.Identity(4), o.name
        me = o.data.copy()
        if cut and not half(me, cut == "L"): bpy.data.meshes.remove(me); continue
        for s in me.materials:
            if s and s.use_nodes:
                for t in [t for t in s.node_tree.nodes if t.type == 'TEX_IMAGE']: s.node_tree.nodes.remove(t)
        g = grain_of(model, role, L)
        R = Vector(g).normalized().rotation_difference(Vector((1, 0, 0))).to_matrix() if g else Matrix.Identity(3)
        q = [R @ v.co for v in me.vertices]
        lo, hi = (Vector([f(p[i] for p in q) for i in range(3)]) for f in (min, max)); C = R.inverted() @ ((lo + hi) / 2)
        if g:
            nr = [R @ n.vector for n in me.corner_normals]
            me.transform(Matrix.Translation(C) @ R.to_4x4() @ Matrix.Translation(-C)); me.normals_split_custom_set(nr)
        me.calc_loop_triangles(); k = len(me.loop_triangles); total += k; big = max(big, k); assert k < 20000, o.name
        b = (T @ R.inverted() @ T.inverted()).to_quaternion()
        key = ",".join("%.5f" % (v + 0.0) for v in (b.x, b.y, b.z, b.w))
        if key not in rots: rots.append(key)
        n = rots.index(key); sz = hi - lo
        rows.append(f"{model}_{role}|R{n}|{sz.x:.3f},{sz.z:.3f},{sz.y:.3f}|{k}")
        look = f"_{L['color'][1:]}_{L['material'].replace('SmoothPlastic', 'SP')}" if colored else ""
        nm = f"{model}_{role}_{'_'.join(map(num, C))}{look}_R{n}"
        assert len(nm) <= 63 and "." not in nm, nm
        me.name = nm; ob = bpy.data.objects.new(nm, me); bpy.context.scene.collection.objects.link(ob)
        assert ob.name == nm, nm
        ob.select_set(True); made.append(ob)
    bpy.ops.export_scene.fbx(filepath=out, use_selection=True, object_types={'MESH'}, axis_forward='-Z', axis_up='Y',
                             bake_space_transform=True, apply_unit_scale=True, apply_scale_options='FBX_SCALE_ALL',
                             mesh_smooth_type='FACE', add_leaf_bones=False, path_mode='STRIP', embed_textures=False)
    open(out[:-4] + ".txt", "w", encoding="utf-8").write("\n".join([f"R{i}|{r}" for i, r in enumerate(rots)] + rows))
    for ob in made: me = ob.data; bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    print("PACKED", os.path.basename(out), len(rows), "meshes", total, "tris, max", big, "rotations", len(rots))

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    look = manifest(os.path.dirname(bpy.data.filepath))
    pick = args[1] if len(args) > 1 else ""; skip = pick.startswith("-"); pre = tuple(pick.lstrip("-").split(","))
    items = []
    for o in list(bpy.data.objects):
        if o.type != 'MESH' or "_" not in o.name: continue
        model, role = o.name.split("_", 1); L = look.get((model, role))
        if L: items.append((o, model, role, L, True))
    pack(items, args[0], lambda m: not pick or m.startswith(pre) != skip)
