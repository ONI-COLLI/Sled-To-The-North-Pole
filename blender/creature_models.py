# Существа и события (раздел 8). Запуск: blender --background --python creature_models.py -- Models\Creatures [render]
# 1 единица = 1 stud, морда/перед смотрит в -Y, низ на z = 0.
# Волки — со скелетом (Armature) и циклом бега «Run» (16 кадров, 30 fps), скиннинг жёсткий: каждая деталь на одной кости.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit.OPTIMIZE, kit.SMOOTH_ANGLE = False, None        # части тела двигаются: скрытые грани показываются при анимации

RIG = {}      # model -> mat -> {"bm": bmesh, "groups": [(bone, v0, v1)]}
BONES = {}    # model -> [(name, head, tail, parent)]

def rput(model, bone, mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True):
    put("__tmp", mat, bm, loc, rot, smooth)
    b = MODELS.pop("__tmp")[mat]
    acc = RIG.setdefault(model, {}).setdefault(mat, {"bm": bmesh.new(), "groups": []})
    me = bpy.data.meshes.new("t")
    b.to_mesh(me); b.free()
    n0 = len(acc["bm"].verts)
    acc["bm"].from_mesh(me)
    bpy.data.meshes.remove(me)
    acc["groups"].append((bone, n0, len(acc["bm"].verts)))

def along(p, q):
    """поворот, переводящий локальную +Z в направление p→q"""
    d = (Vector(q) - Vector(p)).normalized()
    return d.to_track_quat('Z', 'Y').to_euler()

def limb(model, bone, mat, p, q, r1, r2, n=8):
    p, q = Vector(p), Vector(q)
    rput(model, bone, mat, cyl(r1, (q - p).length, n, r2=r2), (p + q) / 2, along(p, q))

# ================================================================ 1–2. Волк и вожак
def wolf(m, s, fur, back, light):
    S = lambda x, y, z: Vector((x, y, z)) * s
    bones = [
        ("Root",  S(0, 1.9, 3.0),  S(0, 0.5, 3.05), None),
        ("Chest", S(0, 0.5, 3.05), S(0, -2.1, 3.3), "Root"),
        ("Neck",  S(0, -2.1, 3.4), S(0, -2.9, 4.15), "Chest"),
        ("Head",  S(0, -2.9, 4.15), S(0, -4.8, 3.95), "Neck"),
        ("Tail",  S(0, 2.3, 3.25), S(0, 4.3, 2.4), "Root"),
    ]
    for side, x in (("L", 0.72), ("R", -0.72)):
        bones += [
            (f"Front{side}Up",  S(x, -1.8, 2.9), S(x, -1.7, 1.55), "Chest"),
            (f"Front{side}Low", S(x, -1.7, 1.55), S(x, -1.85, 0.2), f"Front{side}Up"),
            (f"Back{side}Up",   S(x, 1.75, 2.9), S(x, 2.25, 1.6), "Root"),
            (f"Back{side}Low",  S(x, 2.25, 1.6), S(x, 1.95, 0.2), f"Back{side}Up"),
        ]
    BONES[m] = bones
    # тело
    rput(m, "Root", fur, lumpy(sphere(1.0, 14, 9, (1.15 * s, 1.75 * s, 1.15 * s)), 0.05 * s, 1.2, 1.0), S(0, 1.2, 3.0))
    rput(m, "Chest", fur, lumpy(sphere(1.0, 14, 9, (1.35 * s, 1.95 * s, 1.45 * s)), 0.05 * s, 1.2, 2.0), S(0, -1.0, 3.15))
    rput(m, "Chest", back, sphere(1.0, 12, 7, (1.12 * s, 1.75 * s, 1.0 * s)), S(0, -1.0, 3.66))          # тёмная спина
    rput(m, "Root", back, sphere(1.0, 12, 7, (0.95 * s, 1.55 * s, 0.85 * s)), S(0, 1.2, 3.38))
    rput(m, "Chest", light, sphere(1.0, 12, 7, (1.0 * s, 1.6 * s, 0.7 * s)), S(0, -1.0, 2.25))          # светлое брюхо
    rput(m, "Chest", light, lumpy(ico(1.0, 3, (1.2 * s, 0.9 * s, 1.4 * s)), 0.08 * s, 2.0, 3.0, keep_bottom=False), S(0, -2.1, 3.3))  # грива
    # шея и голова
    limb(m, "Neck", fur, S(0, -2.1, 3.45), S(0, -3.05, 4.2), 0.78 * s, 0.62 * s, 10)
    rput(m, "Head", fur, sphere(1.0, 12, 8, (0.82 * s, 0.95 * s, 0.78 * s)), S(0, -3.35, 4.3))
    rput(m, "Head", fur, cyl(0.42 * s, 1.3 * s, 10, r2=0.3 * s), S(0, -4.3, 4.05), (math.radians(96), 0, 0))
    rput(m, "Head", light, sphere(1.0, 10, 6, (0.4 * s, 0.75 * s, 0.26 * s)), S(0, -4.25, 3.78))
    rput(m, "Head", "Coal", sphere(0.2 * s, 8, 5, (1.2, 1, 0.8)), S(0, -4.95, 4.1))
    for x in (-0.33, 0.33):
        rput(m, "Head", "EyeGlow", sphere(0.12 * s, 8, 5, (1, 0.6, 0.9)), S(x, -3.98, 4.48))
        rput(m, "Head", back, prism([(-0.28, 0), (0.28, 0), (0, 0.75)], 0.16 * s) if s == 1 else prism([(-0.28 * s, 0), (0.28 * s, 0), (0, 0.75 * s)], 0.16 * s),
             S(x * 1.35, -3.05, 4.85), (0, x * -0.8, 0))
    # хвост
    rput(m, "Tail", fur, lumpy(sphere(1.0, 10, 7, (0.42 * s, 1.25 * s, 0.42 * s)), 0.05 * s, 2.0, 4.0), S(0, 3.25, 2.85), (math.radians(-24), 0, 0))
    rput(m, "Tail", light, sphere(1.0, 8, 5, (0.3 * s, 0.45 * s, 0.3 * s)), S(0, 4.25, 2.4), (math.radians(-24), 0, 0))
    # лапы
    for side, x in (("L", 0.72), ("R", -0.72)):
        rput(m, f"Front{side}Up", fur, sphere(1.0, 10, 6, (0.45 * s, 0.6 * s, 0.75 * s)), S(x, -1.8, 2.55))
        limb(m, f"Front{side}Up", fur, S(x, -1.8, 2.7), S(x, -1.7, 1.5), 0.36 * s, 0.26 * s)
        limb(m, f"Front{side}Low", fur, S(x, -1.7, 1.6), S(x, -1.85, 0.25), 0.25 * s, 0.2 * s)
        rput(m, f"Front{side}Low", back, sphere(1.0, 8, 5, (0.3 * s, 0.42 * s, 0.2 * s)), S(x, -1.95, 0.18))
        rput(m, f"Back{side}Up", fur, sphere(1.0, 10, 6, (0.55 * s, 0.85 * s, 0.85 * s)), S(x, 1.9, 2.55))
        limb(m, f"Back{side}Up", fur, S(x, 1.85, 2.4), S(x, 2.25, 1.55), 0.38 * s, 0.26 * s)
        limb(m, f"Back{side}Low", fur, S(x, 2.25, 1.65), S(x, 1.95, 0.25), 0.25 * s, 0.2 * s)
        rput(m, f"Back{side}Low", back, sphere(1.0, 8, 5, (0.3 * s, 0.42 * s, 0.2 * s)), S(x, 1.85, 0.18))
    TARGET[m] = (3.0 * s, 9.5 * s, 5.2 * s)

FRAMES = 20   # 20 кадров при 30 fps = 1.5 шага в секунду, как у волка на галопе

def _ease(u):
    return 0.5 - 0.5 * math.cos(math.pi * u)

def leg_angle(p, fwd, back, stance=0.42):
    """Опора: лапа на земле и равномерно уходит назад. Перенос: быстро и плавно выносится вперёд."""
    p %= 1.0
    if p < stance:
        return fwd + (back - fwd) * (p / stance)
    return back + (fwd - back) * _ease((p - stance) / (1 - stance))

def leg_fold(p, amount, stance=0.42):
    """Сгиб в нижнем суставе: максимум в середине переноса, лёгкая амортизация в опоре."""
    p %= 1.0
    if p < stance:
        return amount * 0.12 * math.sin(math.pi * p / stance)
    return amount * math.sin(math.pi * (p - stance) / (1 - stance)) ** 1.5

def run_cycle(arm, frames=FRAMES):
    """Поворотный галоп: задние лапы (L, R), затем передние (L, R), фаза полёта.
    Спина собирается и вытягивается, корпус подпрыгивает, голова держится ровно, хвост запаздывает."""
    pb = arm.pose.bones
    for bn in pb:
        bn.rotation_mode = 'XYZ'
    # фаза каждой лапы в цикле (0..1)
    legs = {"BackL": 0.00, "BackR": 0.09, "FrontL": 0.40, "FrontR": 0.50}
    # + по X — лапа уходит назад, − — вперёд
    swing = {"Front": (-0.8, 0.55, 1.5), "Back": (-0.6, 0.75, 1.1)}
    s = TARGET[arm.name[:-4]][2] / 5.2
    for f in range(frames + 1):
        t = (f % frames) / frames
        w = 2 * math.pi * t
        for leg, ph in legs.items():
            kind = "Front" if leg.startswith("Front") else "Back"
            fwd, back, fold = swing[kind]
            p = t - ph
            up, low = pb[leg + "Up"], pb[leg + "Low"]
            up.rotation_euler.x = leg_angle(p, fwd, back)
            low.rotation_euler.x = leg_fold(p, fold)
            up.keyframe_insert("rotation_euler", index=0, frame=f)
            low.keyframe_insert("rotation_euler", index=0, frame=f)
        # спина: собрана, когда задние лапы под телом, вытянута в полёте
        flex = math.sin(w - 0.6)
        root, chest = pb["Root"], pb["Chest"]
        root.rotation_euler.x = 0.10 * flex
        chest.rotation_euler.x = -0.12 * flex
        root.location = (0.0, 0.12 * s * math.sin(w), 0.32 * s * math.cos(w - 2.0))   # подскок и рывок вперёд
        root.keyframe_insert("rotation_euler", index=0, frame=f)
        root.keyframe_insert("location", frame=f)
        chest.keyframe_insert("rotation_euler", index=0, frame=f)
        # шея и голова гасят качку: взгляд остаётся на цели
        neck, head = pb["Neck"], pb["Head"]
        neck.rotation_euler.x = 0.6 * 0.12 * flex + 0.05 * math.sin(w + 1.0)
        head.rotation_euler.x = -0.7 * (0.10 * flex - 0.12 * flex + neck.rotation_euler.x) - 0.04 * math.cos(w - 2.0)
        neck.keyframe_insert("rotation_euler", index=0, frame=f)
        head.keyframe_insert("rotation_euler", index=0, frame=f)
        # хвост: вторичное движение с запаздыванием
        tl = pb["Tail"]
        tl.rotation_euler.x = 0.22 * math.sin(w - 1.4) - 0.1
        tl.rotation_euler.z = 0.10 * math.sin(w * 1.0 - 0.8)
        tl.keyframe_insert("rotation_euler", frame=f)
    act = arm.animation_data.action
    act.name = "Run"

def smooth_weights(ob, m, groups):
    """Мягкие суставы: вершины у начала кости частично следуют за родителем, у конца — за дочерней костью."""
    info = {n: (Vector(h), Vector(t), par) for n, h, t, par in BONES[m]}
    kids = {}
    for n, (_, _, par) in info.items():
        if par:
            kids.setdefault(par, []).append(n)
    vgs = {}
    def vg(name):
        if name not in vgs:
            vgs[name] = ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)
        return vgs[name]
    for bone, v0, v1 in groups:
        h, t, par = info[bone]
        d = t - h
        L2 = max(d.length_squared, 1e-6)
        for i in range(v0, v1):
            co = ob.data.vertices[i].co
            u = (co - h).dot(d) / L2
            ws = {}
            if par and u < 0.3:
                ws[par] = min(0.5, (0.3 - u) / 0.6)
            if u > 0.75 and bone in kids:
                best = min(kids[bone], key=lambda c: (info[c][0] - co).length)
                if (info[best][0] - t).length < d.length * 0.5:
                    ws[best] = min(0.5, (u - 0.75) / 0.5)
            own = 1.0 - sum(ws.values())
            vg(bone).add([i], own, 'REPLACE')
            for n2, w2 in ws.items():
                vg(n2).add([i], w2, 'REPLACE')

def build_rigged(name_collection):
    col = bpy.data.collections.new(name_collection + "Rigs")
    scene.collection.children.link(col)
    built = {}
    report = {}
    for m, mats in RIG.items():
        ad = bpy.data.armatures.new(m + "_Rig")
        arm = bpy.data.objects.new(m + "_Rig", ad)
        col.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.select_all(action='DESELECT')
        arm.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        eb = {}
        for bname, h, t, par in BONES[m]:
            b = ad.edit_bones.new(bname)
            b.head, b.tail, b.roll = h, t, 0.0
            if par:
                b.parent = eb[par]
                b.use_connect = False
            eb[bname] = b
        bpy.ops.object.mode_set(mode='OBJECT')
        obs = [arm]
        tris = 0
        for mat, acc in mats.items():
            me = bpy.data.meshes.new(f"{m}_{mat}")
            acc["bm"].to_mesh(me); acc["bm"].free()
            me.materials.append(material(mat))
            ob = bpy.data.objects.new(f"{m}_{mat}", me)
            col.objects.link(ob)
            smooth_weights(ob, m, acc["groups"])
            ob.parent = arm
            mod = ob.modifiers.new("Armature", 'ARMATURE')
            mod.object = arm
            obs.append(ob)
            tris += sum(len(p.vertices) - 2 for p in me.polygons)
        arm.animation_data_create()
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode='POSE')
        run_cycle(arm)
        bpy.ops.object.mode_set(mode='OBJECT')
        built[m] = obs
        report[m] = tris
    scene.frame_start, scene.frame_end = 0, FRAMES
    scene.render.fps = 30
    man_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(man_path, encoding="utf-8"))
    for m, obs in built.items():
        bpy.ops.object.select_all(action='DESELECT')
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, m + ".fbx"), use_selection=True, object_types={'ARMATURE', 'MESH'},
                                 axis_forward='-Z', axis_up='Y', bake_space_transform=False, apply_unit_scale=True,
                                 apply_scale_options='FBX_SCALE_ALL', mesh_smooth_type='FACE', add_leaf_bones=False,
                                 use_armature_deform_only=True, primary_bone_axis='Y', secondary_bone_axis='X',
                                 bake_anim=True, bake_anim_use_all_actions=False, bake_anim_use_nla_strips=False,
                                 bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0.0,
                                 path_mode='COPY', embed_textures=True)
        parts = {}
        for ob in obs[1:]:
            mat = ob.name.split("_", 1)[1]
            c, rmat = PALETTE[mat]
            parts[ob.name] = {"color": "#%02X%02X%02X" % c, "material": rmat}
            if has_tex(mat):
                parts[ob.name]["colorMap"] = TEXMAP[mat][0] + "_Color.png"
                parts[ob.name]["normalMap"] = TEXMAP[mat][0] + "_Normal.png"
        manifest["models"][m] = {"tris": report[m], "size_studs": [round(v, 1) for v in TARGET[m]], "note": NOTES[m],
                                 "rig": [b[0] for b in BONES[m]], "animations": {"Run": f"кадры 0–{FRAMES}, 30 fps, цикл (галоп)"}, "parts": parts}
    json.dump(manifest, open(man_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("RIG TRIS", json.dumps(report))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Creatures.blend"))
    if RENDER:
        for ob in scene.objects:
            if ob.type == 'MESH' and ob.name != "Ground" and ob.parent is None:
                ob.hide_render = True
        cam = scene.camera
        for m, obs in built.items():
            for m2, o2 in built.items():
                for o in o2:
                    o.hide_render = m2 != m
            for fr, tag in ((0, ""), (7, "_run")):
                scene.frame_set(fr)
                s = TARGET[m][2] / 5.2
                c = Vector((0, 0, 2.8 * s))
                d = Vector((-1.0, -0.65, 0.35)).normalized()
                cam.location = c + d * 9.5 * s / math.sin(math.radians(18)) * 0.55
                cam.rotation_euler = (c - cam.location).to_track_quat('-Z', 'Y').to_euler()
                scene.render.filepath = os.path.join(OUT, "preview", m + tag + ".png")
                bpy.ops.render.render(write_still=True)
        print("RIG RENDERED")

    import audit
    res = {}
    for m, obs in built.items():
        geo = audit.audit_model(m, obs, TARGET.get(m), AUDIT_SKIP.get(m, ()))
        res[m] = {"geometry": geo, "fbx": audit.roundtrip(os.path.join(OUT, m + ".fbx"), obs, frames=list(range(0, FRAMES + 1, 2)))}
    audit.report(OUT, res)

# ================================================================ 3. Лавина: снежный вал и комья
def avalanche_wall():
    m = "AvalancheWall"
    W = 64.0
    prof = [(10, 0), (9.5, 6), (7.5, 11), (4.5, 15), (1.0, 17), (-2.5, 16.5), (-5.5, 14), (-7.5, 10), (-8.6, 5.5), (-9.2, 0)]
    nx = 24
    bm = bmesh.new()
    rows = []
    for i in range(nx + 1):
        x = -W / 2 + W * i / nx
        row = []
        for j, (y, z) in enumerate(prof):
            amp = 1.6 * math.sin(j / (len(prof) - 1) * math.pi)
            n = noise.noise(Vector((x / 7, j * 0.6, 1.3)))
            bulge = 1 + 0.12 * math.sin(x / 5.5 + j)
            row.append(bm.verts.new((x, y * bulge + amp * n * (-1 if y < 0 else 0.4), z * bulge + amp * n)))
        rows.append(row)
    for i in range(nx):
        for j in range(len(prof) - 1):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    for row in (rows[0], rows[-1]):
        bm.faces.new(row if row is rows[-1] else list(reversed(row)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    put(m, "Snow", bm, smooth=True)
    random.seed(9)
    for i in range(22):
        x = random.uniform(-W / 2 + 2, W / 2 - 2)
        r = random.uniform(1.2, 3.2)
        put(m, "Snow", lumpy(ico(r, 2), r * 0.15, 1.0 / r, i), (x, random.uniform(-9, -4), random.uniform(10, 17)), smooth=True)
    for i in range(18):                                   # крупные комья на лбу вала
        x = -W / 2 + 2 + i * (W - 4) / 17 + random.uniform(-1, 1)
        r = random.uniform(2.5, 4.2)
        z = random.uniform(3.0, 12.0)
        y = -8.6 + (z / 17) * 3.0
        put(m, "Snow", lumpy(ico(r, 2), r * 0.15, 1.0 / r, 30 + i), (x, y, z), smooth=True)
    for i in range(14):
        x = random.uniform(-W / 2, W / 2)
        r = random.uniform(0.6, 1.6)
        put(m, "Snow", lumpy(ico(r, 1), r * 0.2, 1.0 / r, 50 + i), (x, random.uniform(-12, -9), r * 0.6), smooth=True)   # комья у подножия, лежат на снегу
    TARGET[m] = (W, 22, 19)
    NOTES[m] = "Снежный вал лавины 64 studs, катится в -Y. Без столкновения, урон — по Touched/зоне. Сзади добавить ParticleEmitter."

def clumps():
    for name, r, seed in (("SnowClumpS", 1.0, 1.0), ("SnowClumpM", 2.0, 2.0), ("SnowClumpL", 3.5, 3.0)):
        put(name, "Snow", lumpy(ico(r, 2, (1.1, 1.0, 0.85)), r * 0.18, 1.2 / r, seed, keep_bottom=False), (0, 0, r * 0.7), smooth=True)
        TARGET[name] = (r * 2.4, r * 2.2, r * 1.9)
        NOTES[name] = f"Ком снега лавины ~{round(r * 2)} studs (летящие куски, физика)."

# ================================================================ 4. Олень, заяц, птица (декор у дороги)
def deer():
    m = "Deer"
    put(m, "DeerFur", sphere(1.0, 14, 9, (1.2, 2.6, 1.25)), (0, 0.2, 4.3), smooth=True)
    put(m, "WolfLight", sphere(1.0, 10, 6, (0.9, 1.6, 0.6)), (0, 0.2, 3.55), smooth=True)
    put(m, "WolfLight", sphere(0.5, 8, 5, (1, 0.6, 1.1)), (0, 2.75, 4.7), smooth=True)
    put(m, "DeerFur", cyl(0.62, 2.9, 10, r2=0.45), (0, -2.55, 5.6), (math.radians(35), 0, 0), smooth=True)
    put(m, "DeerFur", sphere(1.0, 12, 8, (0.6, 0.95, 0.62)), (0, -3.25, 6.9), smooth=True)
    put(m, "DeerFur", cyl(0.42, 1.1, 10, r2=0.28), (0, -4.0, 6.65), (math.radians(100), 0, 0), smooth=True)
    put(m, "Coal", sphere(0.2, 8, 5), (0, -4.55, 6.6), smooth=True)
    for x in (-0.36, 0.36):
        put(m, "Coal", sphere(0.12, 8, 5), (x, -3.75, 7.05), smooth=True)
        put(m, "DeerFur", sphere(1.0, 8, 5, (0.18, 0.12, 0.5)), (x * 1.9, -3.0, 7.45), (0, x * -2.2, 0), smooth=True)
        sx = 1 if x > 0 else -1
        base = Vector((x * 0.8, -3.05, 7.35))
        tip = base + Vector((sx * 1.6, 0.4, 2.2))
        put(m, "Antler", tube([base, base + Vector((sx * 0.7, 0.1, 1.0)), tip], 0.11, 6), smooth=True)
        for t, dd in ((0.35, Vector((sx * 0.2, -0.6, 0.8))), (0.7, Vector((sx * 0.5, -0.4, 0.7)))):
            p = base.lerp(tip, t)
            put(m, "Antler", tube([p, p + dd], 0.08, 5), smooth=True)
    for x, y in ((0.65, -1.7), (-0.65, -1.7), (0.65, 2.0), (-0.65, 2.0)):
        put(m, "DeerFur", cyl(0.3, 2.4, 8, r2=0.2), (x, y, 2.6), smooth=True)
        put(m, "DeerFur", cyl(0.18, 1.9, 8, r2=0.14), (x, y + 0.1, 0.95), smooth=True)
        put(m, "Coal", cyl(0.2, 0.25, 8), (x, y + 0.1, 0.12), smooth=True)
    TARGET[m] = (4, 8, 10)
    NOTES[m] = "Олень (стоит у дороги, без анимации). CanCollide off."

def hare():
    m = "Hare"
    put(m, "WolfLight", sphere(1.0, 12, 8, (0.75, 1.0, 0.8)), (0, 0.2, 0.8), smooth=True)
    put(m, "WolfLight", sphere(1.0, 10, 7, (0.5, 0.55, 0.5)), (0, -0.6, 1.55), smooth=True)
    for x in (-0.2, 0.2):
        put(m, "WolfLight", sphere(1.0, 8, 5, (0.12, 0.08, 0.6)), (x, -0.45, 2.45), (0.15, x, 0), smooth=True)
        put(m, "Coal", sphere(1.0, 6, 4, (0.13, 0.09, 0.2)), (x * 1.1, -0.47, 2.95), (0.15, x, 0), smooth=True)
        put(m, "Coal", sphere(0.07, 6, 4), (x * 1.5, -1.0, 1.65), smooth=True)
        put(m, "WolfLight", sphere(1.0, 8, 5, (0.2, 0.55, 0.15)), (x * 2.4, -0.3, 0.12), smooth=True)
    put(m, "Carrot", sphere(0.06, 6, 4), (0, -1.08, 1.5), smooth=True)
    put(m, "WolfLight", sphere(0.28, 8, 5), (0, 1.25, 0.75), smooth=True)
    TARGET[m] = (1.8, 2.6, 3.2)
    NOTES[m] = "Белый заяц, сидит (без анимации)."

def bird():
    m = "Bird"
    put(m, "BirdRed", sphere(1.0, 10, 7, (0.35, 0.5, 0.36)), (0, 0, 0.45), smooth=True)
    put(m, "WolfFur", sphere(1.0, 10, 6, (0.33, 0.48, 0.2)), (0, 0.08, 0.62), smooth=True)
    put(m, "Coal", sphere(0.2, 10, 6), (0, -0.42, 0.8), smooth=True)
    put(m, "Coal", cyl(0.08, 0.16, 6, r2=0.01), (0, -0.66, 0.75), (math.radians(90), 0, 0))
    put(m, "Coal", box(0.25, 0.5, 0.06, 0.02), (0, 0.6, 0.5), (math.radians(-15), 0, 0))
    for x in (-0.3, 0.3):
        put(m, "Coal", sphere(1.0, 8, 5, (0.05, 0.3, 0.14)), (x * 1.05, 0.12, 0.55), (0.25, 0, 0), smooth=True)
        put(m, "Coal", cyl(0.03, 0.25, 4), (x * 0.4, 0.05, 0.12))
    TARGET[m] = (0.8, 1.4, 1.0)
    NOTES[m] = "Снегирь ~1 stud (сидит на ветке/заборе)."

wolf("Wolf", 1.0, "WolfFur", "WolfDark", "WolfLight")
NOTES["Wolf"] = "Волк ~9.5x5 studs со скелетом и анимацией Run. Импорт: 3D Importer как Rig, анимацию — через Animation Editor (Import FBX)."
wolf("WolfLeader", 1.35, "WolfDark", "Coal", "WolfFur")
NOTES["WolfLeader"] = "Вожак стаи: тот же скелет, в 1.35 раза крупнее, тёмный мех."
avalanche_wall(); clumps(); deer(); hare(); bird()
finish("Creatures", "Creatures.blend")
build_rigged("Creatures")
