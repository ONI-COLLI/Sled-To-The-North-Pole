"""Крупные планы для проверки стыков.
blender --background Models/X/X.blend --python blender/closeup.py -- <папка> Модель,x,y,z,доля ...   (x,y,z — откуда смотрим, доля < 1 ближе)"""
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]; s = bpy.context.scene
s.render.engine = 'BLENDER_EEVEE_NEXT'; s.eevee.taa_render_samples = 16; s.view_settings.view_transform = 'Standard'
s.render.resolution_x, s.render.resolution_y = 800, 620
w = bpy.data.worlds.new("W"); s.world = w; w.use_nodes = True
bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.3, .51, .83, 1); bg.inputs[1].default_value = .8
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN')); sun.data.energy = 3.5; sun.rotation_euler = (.87, 0, -.61); s.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); cam.data.lens = 55; s.collection.objects.link(cam); s.camera = cam
for spec in a[1:]:
    n, x, y, z, k = spec.split(","); obs = []
    for o in bpy.data.objects:
        if o.type == 'MESH':
            o.hide_render = o.name.split("_", 1)[0] != n
            if not o.hide_render: obs.append(o)
    P = [v.co for o in obs for v in o.data.vertices]
    lo = Vector([min(p[i] for p in P) for i in range(3)]); hi = Vector([max(p[i] for p in P) for i in range(3)])
    d = Vector((float(x), float(y), float(z))).normalized()
    cam.location = (lo + hi) / 2 + d * (hi - lo).length / 2 * float(k) / math.sin(math.radians(16)); cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    s.render.filepath = f"{a[0]}/close_{n}.png"; bpy.ops.render.render(write_still=True)
