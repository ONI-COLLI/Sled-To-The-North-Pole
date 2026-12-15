# Проверка моделей: до экспорта (геометрия) и после (сверка FBX с исходником).
# Ничего не исправляет и не останавливает сборку — пишет audit.json и печатает итог.
#   errors   — точно сломано (вывернутые детали, висящие части, лимит Roblox, FBX не совпал)
#   warnings — стоит посмотреть (открытые края, накладки граней, размер далеко от плана)
import bpy, bmesh, math, os, json
from mathutils import Vector

ROBLOX_MESH_TRIS = 20000      # лимит треугольников на один MeshPart
MODEL_TRIS_WARN = 60000
TOL_TOUCH = 0.08              # насколько близко должны быть детали, чтобы считаться «касающимися»
SIZE_TOL = 0.25               # отклонение габаритов от TARGET, после которого — предупреждение

def _islands(bm):
    """связные куски сетки (по общим рёбрам) -> список наборов граней"""
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, isl = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop(); isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index); stack.append(h)
        out.append(isl)
    return out

def _aabb(pts):
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi

def _overlap(a, b, tol):
    return all(a[0][i] - tol <= b[1][i] and b[0][i] - tol <= a[1][i] for i in range(3))

def _fmt(v):
    return "(%.1f, %.1f, %.1f)" % tuple(v)

def audit_model(name, obs, target=None, skip=()):
    errors, warnings = [], []
    isl_all = []                       # (имя объекта, aabb, min z)
    planes = {}                        # ключ плоскости -> [(island id, 2D aabb)]
    total_tris = 0
    lo_m, hi_m = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for ob in obs:
        if ob.type != 'MESH':
            continue
        if any(abs(s - 1) > 1e-4 for s in ob.scale) or any(abs(r) > 1e-4 for r in ob.rotation_euler):
            errors.append(f"{ob.name}: масштаб/поворот объекта не применены")
        me = ob.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        total_tris += tris
        if tris > ROBLOX_MESH_TRIS:
            errors.append(f"{ob.name}: {tris} треугольников — больше лимита Roblox {ROBLOX_MESH_TRIS} на MeshPart")
        if len(me.materials) != 1:
            errors.append(f"{ob.name}: материалов {len(me.materials)}, ожидался 1")
        if not me.uv_layers:
            warnings.append(f"{ob.name}: нет UV")
        bm = bmesh.new(); bm.from_mesh(me)
        bm.transform(ob.matrix_world)
        bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
        loose_v = sum(1 for v in bm.verts if not v.link_faces)
        loose_e = sum(1 for e in bm.edges if not e.link_faces)
        if loose_v or loose_e:
            warnings.append(f"{ob.name}: висящие вершины/рёбра без граней: {loose_v}/{loose_e}")
        degen = sum(1 for f in bm.faces if f.calc_area() < 1e-7)
        if degen:
            warnings.append(f"{ob.name}: вырожденных граней (нулевая площадь): {degen}")
        open_isl, open_edges = 0, 0
        for isl in _islands(bm):
            verts = {v for f in isl for v in f.verts}
            pts = [v.co for v in verts]
            box = _aabb(pts)
            lo_m = Vector(map(min, lo_m, box[0])); hi_m = Vector(map(max, hi_m, box[1]))
            iid = len(isl_all)
            isl_all.append((ob.name, box))
            fs = set(isl)
            border = [e for f in isl for e in f.edges if len([g for g in e.link_faces if g in fs]) == 1]
            if border:
                open_isl += 1; open_edges += len(border)
            elif len(isl) >= 4:
                # знаковый объём замкнутого куска: < 0 — грани смотрят внутрь
                vol = 0.0
                for f in isl:
                    a = f.verts[0].co
                    for i in range(1, len(f.verts) - 1):
                        vol += a.dot(f.verts[i].co.cross(f.verts[i + 1].co)) / 6
                if vol < -1e-5:
                    errors.append(f"{ob.name}: деталь у {_fmt((box[0] + box[1]) / 2)} вывернута (нормали внутрь)")
            # плоскости граней для поиска накладок (z-fighting)
            for f in isl:
                ar = f.calc_area()
                n = f.normal
                if ar < 0.05 or (n.z < -0.9 and abs(f.verts[0].co.z) < 0.05):
                    continue                 # мелочь или дно на земле — снизу не видно
                d = n.dot(f.verts[0].co)
                key = (round(n.x * 40), round(n.y * 40), round(n.z * 40), round(d * 25))
                ax = max(range(3), key=lambda i: abs(n[i]))
                u, w = [i for i in range(3) if i != ax]
                fp = [v.co for v in f.verts]
                planes.setdefault(key, []).append((iid, (min(p[u] for p in fp), min(p[w] for p in fp), max(p[u] for p in fp), max(p[w] for p in fp))))
        if open_isl:
            warnings.append(f"{ob.name}: открытых (незамкнутых) кусков {open_isl}, краевых рёбер {open_edges}")
        bm.free()

    # висящие в воздухе куски: ни с чем не пересекаются и не стоят на земле
    if "floating" not in skip and len(isl_all) > 0:
        boxes = [b for _, b in isl_all]
        for i, (oname, b) in enumerate(isl_all):
            if b[0].z <= 0.05:
                continue
            if not any(j != i and _overlap(b, boxes[j], TOL_TOUCH) for j in range(len(boxes))):
                errors.append(f"{oname}: кусок у {_fmt((b[0] + b[1]) / 2)} висит в воздухе — ничего не касается")

    # накладки: совпадающие плоскости разных кусков, перекрытие в плоскости
    if "zfight" not in skip:
        hits = 0
        for key, lst in planes.items():
            if len(lst) < 2 or len(lst) > 400:
                continue
            for a in range(len(lst)):
                for b in range(a + 1, len(lst)):
                    (ia, ra), (ib, rb) = lst[a], lst[b]
                    if ia == ib:
                        continue
                    ou = min(ra[2], rb[2]) - max(ra[0], rb[0]); ow = min(ra[3], rb[3]) - max(ra[1], rb[1])
                    if ou > 0.05 and ow > 0.05 and ou * ow > 0.05:
                        hits += 1
                        if hits <= 3:
                            warnings.append(f"накладка граней (мерцание): {isl_all[ia][0]} и {isl_all[ib][0]}, плоскость d≈{key[3] / 25:.2f}")
        if hits > 3:
            warnings.append(f"…и ещё накладок: {hits - 3}")

    size = hi_m - lo_m
    if target:
        for i, ax in enumerate("XYZ"):
            t = target[i]
            if t > 0.5 and abs(size[i] - t) / t > SIZE_TOL:
                warnings.append(f"размер по {ax}: {size[i]:.1f} studs, в плане {t:.1f}")
    if total_tris > MODEL_TRIS_WARN:
        warnings.append(f"всего {total_tris} треугольников — тяжёлая модель")
    return {"errors": errors, "warnings": warnings, "tris": total_tris,
            "size": [round(v, 2) for v in size], "islands": len(isl_all)}


# ---------------------------------------------------------------- сверка FBX после экспорта
def _eval_box(obs):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for ob in obs:
        if ob.type != 'MESH':
            continue
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        pts += [ev.matrix_world @ v.co for v in me.vertices]
        ev.to_mesh_clear()
    return _aabb(pts) if pts else (Vector(), Vector())

def roundtrip(fbx_path, src_obs, frames=None):
    """импортирует FBX, сравнивает с исходником, удаляет импортированное"""
    errors, warnings = [], []
    scene = bpy.context.scene
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=fbx_path, use_anim=True, automatic_bone_orientation=False)
    new = [o for o in bpy.data.objects if o not in before]
    try:
        src_m = [o for o in src_obs if o.type == 'MESH']
        imp_m = [o for o in new if o.type == 'MESH']
        st = sum(len(p.vertices) - 2 for o in src_m for p in o.data.polygons)
        it = sum(len(p.vertices) - 2 for o in imp_m for p in o.data.polygons)
        if st != it:
            errors.append(f"FBX: треугольников {it}, в исходнике {st}")
        if len(imp_m) != len(src_m):
            errors.append(f"FBX: мешей {len(imp_m)}, в исходнике {len(src_m)}")
        sm = sorted(o.data.materials[0].name.split(".")[0] for o in src_m if o.data.materials)
        im = sorted(m.name.split(".")[0] for o in imp_m for m in o.data.materials if m)
        if sm != im:
            errors.append(f"FBX: материалы не совпали: {set(sm) ^ set(im)}")
        if any(not o.data.uv_layers for o in imp_m):
            errors.append("FBX: у части мешей пропали UV")
        fr = frames or [scene.frame_current]
        old = scene.frame_current
        worst = 0.0
        for f in fr:
            scene.frame_set(f)
            a, b = _eval_box(src_obs), _eval_box(new)
            sa = (a[1] - a[0]).length or 1.0
            dev = max((a[0] - b[0]).length, (a[1] - b[1]).length) / sa
            worst = max(worst, dev)
        scene.frame_set(old)
        if worst > (0.03 if frames else 0.01):
            errors.append(f"FBX: габариты расходятся с исходником до {worst * 100:.1f}%" + (" (в анимации)" if frames else ""))
        if frames:
            arms = [o for o in new if o.type == 'ARMATURE']
            act = arms and arms[0].animation_data and arms[0].animation_data.action
            if not act:
                errors.append("FBX: у скелета нет анимации")
            else:
                n = int(round(act.frame_range[1] - act.frame_range[0]))
                if abs(n - (fr[-1] - fr[0])) > 1:
                    warnings.append(f"FBX: длина анимации {n} кадров, ожидалось {fr[-1] - fr[0]}")
    finally:
        for o in new:
            bpy.data.objects.remove(o, do_unlink=True)
        for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.materials, bpy.data.images):
            for d in list(coll):
                if d.users == 0:
                    coll.remove(d)
    return {"errors": errors, "warnings": warnings}


def report(out_dir, results):
    """results: имя -> {"geometry": ..., "fbx": ...}; пишет audit.json, печатает итог"""
    path = os.path.join(out_dir, "audit.json")
    old = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}
    old.update(results)
    json.dump(old, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    ne = nw = 0
    for name, r in results.items():
        e = r["geometry"]["errors"] + r.get("fbx", {}).get("errors", [])
        w = r["geometry"]["warnings"] + r.get("fbx", {}).get("warnings", [])
        ne += len(e); nw += len(w)
        if e or w:
            print(f"AUDIT {name}: ошибок {len(e)}, предупреждений {len(w)}")
            for s in e: print("   ERR ", s)
            for s in w: print("   warn", s)
    print(f"AUDIT TOTAL {len(results)} моделей: ошибок {ne}, предупреждений {nw}")
