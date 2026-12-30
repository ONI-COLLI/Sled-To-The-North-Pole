"""Снимки второй четвёрки подарков из готовых FBX и общий ряд с красным подарком для роста. blender --background --factory-startup --python blender/paint_gifts2_view.py -- ПАПКА_СНИМКОВ размер Модель,Модель виды
виды: front, back, low, top, side — каждая модель отдельно, камера по росту; row, rowback, rowlow, far — все модели в ряд, один масштаб"""
import bpy, sys, os, math
from mathutils import Vector as V
A = sys.argv[sys.argv.index("--") + 1:]; OUT, R, names, views = A[0], int(A[1]), A[2].split(","), A[3].split(","); r = math.radians
def scene(ns):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; x = 0; res = []
    for n in ns:
        old = set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=os.path.abspath(f"Models/{'GiftsPainted' if n in ('GiftRed', 'GiftBlue', 'GiftGold') else 'GiftsPainted2'}/fbx/{n}.fbx")); O = [o for o in bpy.data.objects if o not in old and o.type == 'MESH']; o = O[0]; bpy.context.view_layer.update(); me = o.data
        P = [o.matrix_world @ v.co for v in me.vertices]; lo, hi = (V([g(p[i] for p in P) for i in range(3)]) for g in (min, max)); uv = [l.uv for l in me.uv_layers.active.data]; E = {}
        for p in me.polygons:
            for e in p.edge_keys: E[e] = E.get(e, 0) + 1
        print("CHECK", n, "meshes", len(O), "mats", len(me.materials), "tris", sum(len(p.vertices) - 2 for p in me.polygons), "lo", [round(q, 3) for q in lo], "hi", [round(q, 3) for q in hi], "uv", round(min(min(u) for u in uv), 4), round(max(max(u) for u in uv), 4), "open edges", sum(c == 1 for c in E.values()), "nonmanifold", sum(c > 2 for c in E.values()), flush=True)
        for q in me.materials[0].node_tree.nodes:
            if q.type == 'BSDF_PRINCIPLED': q.inputs["Roughness"].default_value = .75; q.inputs["Specular IOR Level"].default_value = .25
        w = max(hi.x - lo.x, hi.y - lo.y)
        if len(ns) > 1: x += w * .62; o.location.x += x; x += w * .62
        res.append((o, lo, hi))
    if len(ns) > 1:
        for o, *_ in res: o.location.x -= x / 2
    m = bpy.data.materials.new("snow"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.80, .86, .95, 1); b.inputs["Roughness"].default_value = .9
    pm = bpy.data.meshes.new("g"); pm.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)]); pm.materials.append(m); g = bpy.data.objects.new("g", pm); sc.collection.objects.link(g)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.82, .89, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
    l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.4; l.angle = .12; l.color = (1, .96, .9); lo_ = bpy.data.objects.new("s", l); lo_.rotation_euler = (r(48), 0, r(-34)); sc.collection.objects.link(lo_)
    c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.view_settings.view_transform = 'Standard'; sc.render.image_settings.file_format = 'PNG'; return sc, g, c, co, res, x
def shoot(sc, c, co, at, a, z, d, path, w, h, lens=60):
    a, z = r(a), r(z); c.sensor_fit = 'HORIZONTAL'; c.lens = lens; dr = V((math.sin(a) * math.cos(z), -math.cos(a) * math.cos(z), math.sin(z))); co.location = V(at) + dr * d; co.rotation_euler = (-dr).to_track_quat('-Z', 'Y').to_euler()
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.filepath = os.path.abspath(path); bpy.ops.render.render(write_still=True)
one = [v for v in views if v in ("front", "back", "low", "top", "side")]
for n in names if one else []:
    sc, g, c, co, res, x = scene([n]); o, lo, hi = res[0]; k = max((hi - lo).length, .1)
    for v in one: a, z = dict(front=(-32, 24), back=(142, 30), low=(148, -34), top=(-20, 72), side=(68, 14))[v]; g.hide_render = v == "low"; shoot(sc, c, co, (0, 0, (lo.z + hi.z) / 2), a, z, k * 2.05, f"{OUT}/{n}_{v}.png", R, R)
row = [v for v in views if v not in one]
if row:
    sc, g, c, co, res, x = scene(names)
    for v in row:
        g.hide_render = v == "rowlow"
        if v == "far": c.lens = 26; shoot(sc, c, co, (0, 0, 1), -8, 12, 60, f"{OUT}/far.png", 1920, 1080, 25.7)
        else:
            if v != "row": [setattr(o, "rotation_euler", (o.rotation_euler.x, o.rotation_euler.y, o.rotation_euler.z + math.pi)) for o, *_ in res] if not c.get("turned") else None; c["turned"] = 1
            a, z = dict(row=(-14, 20), rowback=(-14, 24), rowlow=(-14, -30))[v]; shoot(sc, c, co, (0, 0, 1.45), a, z, x * 1.85, f"{OUT}/{v}.png", R, round(R * .4))
