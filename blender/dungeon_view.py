"""Подземелье из готовых моделей: посмотреть до переноса. -- Models/DungeonPainted картинка.jpg вид(0 вход, 1 комната, 2 лёд, 3 детали, 4 спуск)"""
import bpy, sys, os, math
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; D, out, view = A[0], A[1], int(A[2])
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; LIB = {}
def put(n, x, y, z=0, a=0):
    if n not in LIB:
        with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (p, q): q.objects = list(p.objects)
        LIB[n] = q.objects[0]
    o = LIB[n].copy(); sc.collection.objects.link(o); o.location = (x, y, z); o.rotation_euler = (0, 0, a); o.active_material.use_backface_culling = True; return o
def lamp(x, y, z, c=(1, .62, .28), e=900):
    l = bpy.data.lights.new("l", 'POINT'); l.energy = e; l.color = c; l.shadow_soft_size = .4; o = bpy.data.objects.new("l", l); o.location = (x, y, z); sc.collection.objects.link(o)
def plane(z, c, hole=False):
    me = bpy.data.meshes.new("g"); S = 200; h = 6
    me.from_pydata([(-S, -S, z), (S, -S, z), (S, S, z), (-S, S, z), (-h, -12, z), (h, -12, z), (h, 12, z), (-h, 12, z)], [], [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]); m = bpy.data.materials.new("g"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (*c, 1); me.materials.append(m); sc.collection.objects.link(bpy.data.objects.new("g", me))
amb, sky = .25, (.35, .45, .75)
if view in (0, 4): put("DgEntrance", 0, 0); plane(-.2, (.82, .9, 1)); lamp(0, 6, -10); lamp(0, 13, -13)
if view == 0:
    cam, t, lens = (-19, -40, 11), (0, 0, 6), 30; amb, sky = .9, (.45, .7, 1); l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; o = bpy.data.objects.new("s", l); o.rotation_euler = (.85, 0, -.7); sc.collection.objects.link(o)
if view == 4: cam, t, lens = (0, -12.5, 5.2), (0, 8, -13), 18
if view in (1, 2):
    n = "DgRoom" if view == 1 else "DgFrost"; put(n, 0, 0); put("DgHall", 0, 21); put("DgPlug", R0 := 14.5, 0, 0, -math.pi / 2); put("DgPlug", -14.5, 0, 0, math.pi / 2); put("DgPlug", 0, -14.5, 0, math.pi)
    put("DgShelf", -8.6, 12.4); put("DgShelf", 12.4, 8.6, 0, -math.pi / 2); put("DgTable", 4.5, 2.5, 0, .3); put("DgJunk", -8.5, 4, 0, 1.2); put("DgPillar", -4.4, -1.5, 0, .7)
    for x, y, a in ((5.4, 13.9, 0), (-13.9, -5.6, math.pi / 2), (13.9, -5.5, -math.pi / 2)): put("DgTorch", x, y, 4.6, a); lamp(x * .9, y * .9, 7.6)
    lamp(0, 21, 6, e=300); cam, t, lens = (3.5, -12.8, 6.4), (-1, 10, 4), 17
if view == 3:
    x = -21
    for n, w in (("DgShelf", 10), ("DgTable", 10), ("DgJunk", 10), ("DgPillar", 12), ("DgPlug", 8), ("DgTorch", 3)): put(n, x + w / 2 - 4, 0, 1.5 if n == "DgTorch" else 0, .3); x += w
    cam, t, lens = (1, -40, 13), (1, 0, 2.6), 30; amb, sky = 1.0, (.7, .8, 1); l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.4; o = bpy.data.objects.new("s", l); o.rotation_euler = (.8, 0, -.6); sc.collection.objects.link(o)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (*sky, 1); b.inputs[1].default_value = amb
c = bpy.data.cameras.new("c"); c.lens = lens; o = bpy.data.objects.new("c", c); sc.collection.objects.link(o); sc.camera = o; o.location = cam; o.rotation_euler = (Vector(t) - Vector(cam)).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 32; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 1200, 720
sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 92; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
