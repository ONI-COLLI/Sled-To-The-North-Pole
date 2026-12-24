"""Снимки рисованных моделей (А+Б — вместе; EYE="x,y,z,tx,ty,tz" — свой взгляд). blender --background --factory-startup --python blender/paint_view.py -- ПАПКА картинка.jpg Модель [угол]"""
import bpy, sys, os, math
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; D, out, name = A[:3]; ang = math.radians(float(A[3]) if len(A) > 3 else 25)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
def load(n):
    with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (a, b): b.objects = list(a.objects)
    o = b.objects[0]; sc.collection.objects.link(o); return o
O = [load(n) for n in name.split('+')]; bpy.context.view_layer.update(); bb = [Vector(c) for o in O for c in o.bound_box]; H = max(v.z for v in bb); W = max(max(v.x for v in bb) - min(v.x for v in bb), max(v.y for v in bb) - min(v.y for v in bb)); s = max(H, W * .8)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .75, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; l.angle = .05; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (math.radians(48), 0, math.radians(-32)); sc.collection.objects.link(lo)
me = bpy.data.meshes.new("g"); k = s * 30; me.from_pydata([(-k, -k, 0), (k, -k, 0), (k, k, 0), (-k, k, 0)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", me); sc.collection.objects.link(g); m = bpy.data.materials.new("g"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (.85, .62, .72, 1); m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1; me.materials.append(m)
c = bpy.data.cameras.new("c"); c.lens = 50; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
t = Vector((0, 0, H * .47)); co.location = t + Vector((math.sin(ang), -math.cos(ang), .32)).normalized() * s * 2.05; co.rotation_euler = (t - co.location).to_track_quat('-Z', 'Y').to_euler()
if os.environ.get('EYE'): e = [float(x) for x in os.environ['EYE'].split(',')]; la = bpy.data.lights.new('p', 'POINT'); la.energy = 2600; la.color = (1, .8, .55); la.shadow_soft_size = 1; lb = bpy.data.objects.new('p', la); lb.location = (0, 0, 9); sc.collection.objects.link(lb); co.location = e[:3]; c.lens = 22; co.rotation_euler = (Vector(e[3:]) - co.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x = sc.render.resolution_y = 640; sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
