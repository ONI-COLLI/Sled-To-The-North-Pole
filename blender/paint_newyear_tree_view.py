"""Снимки новогодней ёлки из готового FBX (заодно проверка выгрузки).
blender --background --factory-startup --python blender/paint_newyear_tree_view.py -- ПАПКА_СНИМКОВ [размер] [виды: front,back,side,under,far,night,close,top,gifts,red]
red — изнанка граней красным (в Roblox она не рисуется, красного быть не должно). Лампочки в снимках светятся, как Neon."""
import bpy, sys, os, math, random
from mathutils import Vector as V, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; OUT = A[0]; R = int(A[1]) if len(A) > 1 else 700; views = A[2].split(",") if len(A) > 2 else ["front", "back", "under", "far", "night", "gifts"]; D = "Models/NewYearTreePainted"; r = math.radians
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; bpy.ops.import_scene.fbx(filepath=os.path.abspath(f"{D}/fbx/NewYearTree.fbx")); O = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}; bpy.context.view_layer.update()
for n, o in O.items():
    me = o.data; P = [o.matrix_world @ v.co for v in me.vertices]; lo, hi = (V([g(p[i] for p in P) for i in range(3)]) for g in (min, max)); uv = [l.uv for l in me.uv_layers.active.data] if me.uv_layers else []; cn = me.corner_normals
    agree = sum(sum(cn[l].vector.dot(p.normal) for l in p.loop_indices) / 3 < 0 for p in me.polygons)
    print("CHECK", n, "tris", len(me.polygons), "size", [round(q, 3) for q in hi - lo], "lo", [round(q, 3) for q in lo], "scale", [round(q, 4) for q in o.scale], "rot", [round(q, 3) for q in o.rotation_euler], "mats", [m.name for m in me.materials], "uv", (round(min(min(u) for u in uv), 3), round(max(max(u) for u in uv), 3)) if uv else None, "custom normals", me.has_custom_normals, "normal against face", agree, flush=True)
def mat(n): return O[n].data.materials[0]
def neon(n, c, k): b = mat(n).node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = k
nt = mat("Tree").node_tree; tx = nt.nodes.new("ShaderNodeTexImage"); tx.image = bpy.data.images.load(os.path.abspath("Models/TreesPainted/T_Trees.png")); nt.links.new(tx.outputs[0], nt.nodes["Principled BSDF"].inputs["Base Color"])
for n in ("Tree", "Decor"): b = mat(n).node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .7; b.inputs["Specular IOR Level"].default_value = .25
m = bpy.data.materials.new("snow"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.80, .87, .97, 1); b.inputs["Roughness"].default_value = .9
pm = bpy.data.meshes.new("g"); pm.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)]); pm.materials.append(m); g = bpy.data.objects.new("g", pm); sc.collection.objects.link(g)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]; l = bpy.data.lights.new("s", 'SUN'); l.angle = .06; so = bpy.data.objects.new("s", l); so.rotation_euler = (r(48), 0, r(-34)); sc.collection.objects.link(so)
c = bpy.data.cameras.new("c"); c.clip_end = 4000; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.view_settings.view_transform = 'Standard'; sc.render.image_settings.file_format = 'PNG'
G = []
def gifts():
    for n, x, y, a in (("GiftRed", -1.9, -3.0, .3), ("GiftBlue", .7, -3.7, -.25), ("GiftGold", 2.7, -2.5, .5), ("GiftBlue", -3.6, -.9, 1.2)):
        with bpy.data.libraries.load(os.path.abspath(f"Models/GiftsPainted/{n}.blend")) as (a_, b_): b_.objects = [n]
        o = b_.objects[0]; sc.collection.objects.link(o); o.location = (x, y, .0); o.rotation_euler[2] = a; G.append(o)
        for q in o.data.materials[0].node_tree.nodes:
            if q.type == 'TEX_IMAGE': q.image.filepath = os.path.abspath(f"Models/GiftsPainted/T_{n}.png"); q.image.reload()
def day(): bg.inputs[0].default_value = (.55, .74, 1, 1); bg.inputs[1].default_value = .85; l.energy = 2.7; l.color = (1, .96, .9); neon("BulbsA", (1, .66, .10), 1.0); neon("BulbsB", (1, .03, .09), 1.0); sc.use_nodes = False
def night():
    bg.inputs[0].default_value = (.022, .042, .13, 1); bg.inputs[1].default_value = 1.0; l.energy = .22; l.color = (.6, .75, 1); neon("BulbsA", (1, .55, .10), 16); neon("BulbsB", (1, .03, .07), 16); sc.use_nodes = True; t = sc.node_tree; t.nodes.clear()
    a, b_, d = t.nodes.new("CompositorNodeRLayers"), t.nodes.new("CompositorNodeGlare"), t.nodes.new("CompositorNodeComposite"); b_.glare_type = 'FOG_GLOW'; b_.quality = 'HIGH'; t.links.new(a.outputs[0], b_.inputs[0]); t.links.new(b_.outputs[0], d.inputs[0])
#       откуда, куда, угол обзора, размер кадра
VW = dict(side=((-23, -3, 5), (0, 0, 7.4), 40, (.8, 1)), front=((-7, -25, 5), (0, 0, 7.4), 40, (.8, 1)), back=((11, 23, 5), (0, 0, 7.4), 40, (.8, 1)), under=((-1.8, -5.6, 1.6), (.5, .6, 5.6), 80, (1, 1)), far=((-40, -144, 6), (0, 0, 14), 70, (1.6, .9)), night=((-7, -25, 5), (0, 0, 7.4), 40, (.8, 1)), close=((-3.5, -11, 5), (0, 0, 5.4), 50, (1, 1)), top=((-6, -15, 15), (0, 0, 8.8), 45, (1, 1)), gifts=((-5, -15, 5), (0, 0, 5.2), 52, (1, 1)), up=((3.5, -7.5, 5), (0, 0, 10), 60, (1, 1)), redclose=((-3.5, -11, 5), (0, 0, 6.4), 40, (1, 1)), red=((-7, -25, 5), (0, 0, 7.4), 40, (.8, 1)), redunder=((-1.8, -5.6, 1.6), (.5, .6, 5.6), 80, (1, 1)))
for v in views:
    if v == "gifts" and not G: gifts()
    for o in G: o.hide_render = v not in ("gifts", "under", "night", "front")
    if v == "night" and not G: gifts()
    if v.startswith("red"):
        for o in O.values():
            for q in o.data.materials:
                t = q.node_tree; ou = next(n for n in t.nodes if n.type == 'OUTPUT_MATERIAL'); b = t.nodes["Principled BSDF"]; e = t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (1, 0, 0, 1); e.inputs[1].default_value = 6; ge = t.nodes.new("ShaderNodeNewGeometry"); mx = t.nodes.new("ShaderNodeMixShader"); t.links.new(ge.outputs["Backfacing"], mx.inputs[0]); t.links.new(b.outputs[0], mx.inputs[1]); t.links.new(e.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], ou.inputs[0])
    (night if v == "night" else day)(); p, t, f, (kx, ky) = VW[v]; c.angle = r(f); co.location = p; co.rotation_euler = (V(t) - V(p)).to_track_quat('-Z', 'Y').to_euler(); sc.render.resolution_x = int(R * kx); sc.render.resolution_y = int(R * ky); sc.render.filepath = os.path.abspath(os.path.join(OUT, f"{v}.png")); bpy.ops.render.render(write_still=True)
