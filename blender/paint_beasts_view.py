"""Снимок зверя из кусков по костям. -- картинка.jpg Папка Имя x,y,z(камера) x,y,z(куда) [Кость=pitch,yaw,roll ...]"""
import bpy, sys, os, glob, math
from mathutils import Vector, Matrix, Euler
A = sys.argv[sys.argv.index("--") + 1:]; out, D, n = A[:3]; at, to = (Vector([float(q) for q in a.split(",")]) for a in A[3:5]); COL = {"Blue": (80, 180, 255), "Ember": (255, 130, 50), "": (255, 200, 105), "Window": (255, 200, 105), "Teal": (80, 240, 214), "JetCore": (255, 150, 60)}
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
for f in glob.glob(f"{D}/{n}.blend") + glob.glob(f"{D}/{n}_*.blend") + glob.glob(f"{D}/{n}*Glow.blend"):
    k = os.path.basename(f)[:-6]
    with bpy.data.libraries.load(os.path.abspath(f)) as (a, q): q.objects = [k]
    o = q.objects[0]; sc.collection.objects.link(o); nt = o.data.materials[0].node_tree
    if k.endswith("Glow"): t = k[len(n):-4]; c = next(COL[x] for x in ("JetCore", "Blue", "Ember", "Window", "Teal", "") if t.startswith(x)); nt.nodes.clear(); e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (*[(v / 255) ** 2.2 for v in c], 1); e.inputs[1].default_value = 1.4; nt.links.new(e.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    else: im = next(t for t in nt.nodes if t.type == 'TEX_IMAGE').image; im.filepath = os.path.abspath(f"{D}/T_{n}.png"); im.reload()
if n == "RoleSwift":                                             # тени и блики поверх цвета скина
    for k, c in (("SwiftBody", (.62, .03, .04)), ("SwiftTrim", (.75, .27, .06))):
        with bpy.data.libraries.load(os.path.abspath(f"{D}/{k}.blend")) as (a, q): q.objects = [k]
        o = q.objects[0]; sc.collection.objects.link(o); nt = o.data.materials[0].node_tree; t = next(t for t in nt.nodes if t.type == 'TEX_IMAGE'); t.image.filepath = os.path.abspath(f"{D}/T_{k}.png"); t.image.reload(); b = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); m = nt.nodes.new("ShaderNodeMixRGB"); m.inputs[1].default_value = (*c, 1); nt.links.new(t.outputs[1], m.inputs[0]); nt.links.new(t.outputs[0], m.inputs[2]); nt.links.new(m.outputs[0], b.inputs[0])
if os.environ.get("SLED"):
    with bpy.data.libraries.load(os.path.abspath("Models/Sled/Sled.blend")) as (a, q): q.objects = [x for x in a.objects if x.startswith("SleighClassic_")]
    for o in q.objects: sc.collection.objects.link(o); o.location = (0, 0, 0); print("SLED", o.name)
bpy.ops.mesh.primitive_plane_add(size=1200, location=(0, 0, float(os.environ.get("FLOOR", "-.03")))); g = bpy.data.materials.new("g"); g.use_nodes = True; g.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (.72, .82, .94, 1); bpy.context.object.data.materials.append(g)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .72, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; q = bpy.data.objects.new("s", l); q.rotation_euler = (math.radians(48), 0, math.radians(-32)); sc.collection.objects.link(q)
c = bpy.data.cameras.new("c"); c.lens = 40; c.clip_end = 2000; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; co.location = at; co.rotation_euler = (to - at).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 14; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 860, 600; sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
