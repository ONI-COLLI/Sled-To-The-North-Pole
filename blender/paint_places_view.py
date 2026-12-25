"""Снимки построек у дороги, светящиеся части горят. -- картинка.jpg Модель x,y,z(камера) x,y,z(куда) [внутренний свет x,y,z]"""
import bpy, sys, os, math, glob
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out, n = A[:2]; at, to = (Vector([float(q) for q in a.split(",")]) for a in A[2:4]); D = "Models/PlacesPainted"
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; COL = {"": (255, 200, 105), "Red": (255, 70, 60), "Ember": (255, 130, 50)}
for f in [f"{D}/{n}.blend"] + glob.glob(f"{D}/{n}*Glow.blend"):
    m = os.path.basename(f)[:-6]
    with bpy.data.libraries.load(os.path.abspath(f)) as (a, q): q.objects = [m]
    o = q.objects[0]; sc.collection.objects.link(o); nt = o.data.materials[0].node_tree
    if m == n: im = next(t for t in nt.nodes if t.type == 'TEX_IMAGE').image; im.filepath = os.path.abspath(f"{D}/T_{m}.png"); im.reload()
    else: nt.nodes.clear(); e = nt.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (*[(c / 255) ** 2.2 for c in COL[m[len(n):-4]]], 1); e.inputs[1].default_value = 1.4; nt.links.new(e.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
bpy.ops.mesh.primitive_plane_add(size=600); g = bpy.data.materials.new("g"); g.use_nodes = True; g.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (.72, .82, .94, 1); g.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1; bpy.context.object.data.materials.append(g)
for a in A[4:]: l = bpy.data.lights.new("p", 'POINT'); l.energy = 900; l.color = (1, .78, .5); l.shadow_soft_size = .6; q = bpy.data.objects.new("p", l); q.location = [float(c) for c in a.split(",")]; sc.collection.objects.link(q)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .72, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; q = bpy.data.objects.new("s", l); q.rotation_euler = (math.radians(48), 0, math.radians(-35)); sc.collection.objects.link(q)
c = bpy.data.cameras.new("c"); c.lens = 30; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; co.location = at; co.rotation_euler = (to - at).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 16; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 760, 560; sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
