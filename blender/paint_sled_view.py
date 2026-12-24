"""Конфетные детали: на санях или отдельно (SOLO=1, кадр по размеру). -- картинка.jpg угол Деталь,Деталь [высота взгляда]. LIFT — поднять, ONE=1 — только первая из одинаковых, DIST — отъезд"""
import bpy, sys, os, math, json
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; out = A[0]; ang = math.radians(float(A[1])); D = "Models/CandySled"; names = A[2].split(","); up = float(A[3]) if len(A) > 3 else .42; E = os.environ; solo = E.get("SOLO"); lift = float(E.get("LIFT", 0))
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.resolution_x, sc.render.resolution_y = (600, 600) if solo else (1200, 800); O = []
if not solo:
    with bpy.data.libraries.load(os.path.abspath("Models/Sled/Sled.blend")) as (p, q): q.objects = [n for n in p.objects if n.startswith("SleighClassic_")]
    for o in q.objects:
        if o.type != 'MESH' or "Bent" in o.name or ("ClassicMetal" in o.name and "DonutWheel" in names): continue
        o.parent = None; sc.collection.objects.link(o); o.location = (0, 0, lift)
for n in names:
    with bpy.data.libraries.load(os.path.abspath(f"{D}/{n}.blend")) as (p, q): q.objects = list(p.objects)
    for i, (x, y, z, r) in enumerate(json.load(open(f"{D}/{n}.json", encoding="utf8"))["at"]):
        if i and E.get("ONE"): break
        o = q.objects[0].copy(); sc.collection.objects.link(o); o.matrix_world = Matrix.Translation((x, y, z + lift)) @ Matrix.Rotation(math.radians(r), 4, 'Z'); O.append(o)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (.55, .75, 1, 1); b.inputs[1].default_value = .8
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; l.angle = .05; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (math.radians(48), 0, math.radians(-32)); sc.collection.objects.link(lo)
c = bpy.data.cameras.new("c"); c.lens = 50; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; t = Vector((0, 1, float(E.get("MID", 3.6)))); dist = float(E.get("DIST", 47)); gz = 0
if solo:
    bpy.context.view_layer.update(); B = [o.matrix_world @ Vector(v) for o in O for v in o.bound_box]; lo_ = Vector([min(v[i] for v in B) for i in range(3)]); hi = Vector([max(v[i] for v in B) for i in range(3)]); t = (lo_ + hi) / 2; dist = (hi - lo_).length * 1.75; gz = lo_.z
me = bpy.data.meshes.new("g"); k = 900; me.from_pydata([(-k, -k, gz), (k, -k, gz), (k, k, gz), (-k, k, gz)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", me); sc.collection.objects.link(g); m = bpy.data.materials.new("g"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.95, .66, .82, 1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1; m.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0; me.materials.append(m)
co.location = t + Vector((math.sin(ang), -math.cos(ang), up)).normalized() * dist; co.rotation_euler = (t - co.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 92; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
