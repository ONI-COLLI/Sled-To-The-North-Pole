"""Снимки подарков из готовых FBX (заодно проверка выгрузки). blender --background --factory-startup --python blender/paint_gifts_view.py -- ПАПКА_СНИМКОВ [размер] [Модель,Модель] [виды: front,back,low,top,far]"""
import bpy, sys, os, math
from mathutils import Vector as V
A = sys.argv[sys.argv.index("--") + 1:]; OUT = A[0]; R = int(A[1]) if len(A) > 1 else 600; D = "Models/GiftsPainted"; names = A[2].split(",") if len(A) > 2 else ["GiftRed", "GiftBlue", "GiftGold"]; views = A[3].split(",") if len(A) > 3 else ["front", "back"]
r = math.radians
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; bpy.ops.import_scene.fbx(filepath=os.path.abspath(f"{D}/fbx/{n}.fbx")); O = [o for o in bpy.data.objects if o.type == 'MESH']; o = O[0]; bpy.context.view_layer.update(); me = o.data
    P = [o.matrix_world @ v.co for v in me.vertices]; lo, hi = (V([g(p[i] for p in P) for i in range(3)]) for g in (min, max)); uv = [l.uv for l in me.uv_layers.active.data]; E = {}
    for p in me.polygons:
        for e in p.edge_keys: E[e] = E.get(e, 0) + 1
    print("CHECK", n, "meshes", len(O), "mats", len(me.materials), "uvlayers", len(me.uv_layers), "tris", sum(len(p.vertices) - 2 for p in me.polygons), "lo", [round(q, 3) for q in lo], "hi", [round(q, 3) for q in hi], "scale", [round(q, 4) for q in o.scale], "rot", [round(q, 3) for q in o.rotation_euler], "uv", round(min(min(u) for u in uv), 4), round(max(max(u) for u in uv), 4), "open edges", sum(c == 1 for c in E.values()), "nonmanifold", sum(c > 2 for c in E.values()), "img", [tuple(i.size) for i in bpy.data.images if i.size[0]], flush=True)
    m = bpy.data.materials.new("snow"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.80, .86, .95, 1); b.inputs["Roughness"].default_value = .9
    for q in me.materials[0].node_tree.nodes:
        if q.type == 'BSDF_PRINCIPLED': q.inputs["Roughness"].default_value = .75; q.inputs["Specular IOR Level"].default_value = .25
    pm = bpy.data.meshes.new("g"); pm.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)]); pm.materials.append(m); g = bpy.data.objects.new("g", pm); sc.collection.objects.link(g)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.82, .89, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.4; l.angle = .12; l.color = (1, .96, .9); lo_ = bpy.data.objects.new("s", l); lo_.rotation_euler = (r(48), 0, r(-34)); sc.collection.objects.link(lo_)
    c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; c.lens = 60
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 32; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x = sc.render.resolution_y = R; sc.render.image_settings.file_format = 'PNG'
    for v in views:
        a, z, d = dict(front=(-32, 24, 5.0), back=(142, 34, 5.0), side=(68, 14, 5.0), low=(-32, -38, 5.0), top=(-20, 72, 5.0), far=(-32, 12, 60))[v]; a, z = r(a), r(z); g.hide_render = v == "low"; c.lens = 60
        if v == "far": c.angle = r(70)                                                   # 60 studs глазами игрока: 70 градусов, снимать при размере 1080
        dr = V((math.sin(a) * math.cos(z), -math.cos(a) * math.cos(z), math.sin(z)))
        co.location = V((0, 0, .72)) + dr * d; co.rotation_euler = (-dr).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = os.path.abspath(os.path.join(OUT, f"{n}_{v}.png")); bpy.ops.render.render(write_still=True)
