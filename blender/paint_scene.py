"""Сцена конфетной долины из готовых моделей: посмотреть биом целиком до переноса. -- Models/CandyPainted картинка.jpg [вид 0|1]"""
import bpy, sys, os, math, random
from mathutils import Vector, noise
A = sys.argv[sys.argv.index("--") + 1:]; D, out = A[:2]; view = int(A[2]) if len(A) > 2 else 0; R = random.Random(4)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; LIB = {}
def put(n, x, y, z=None, s=1, a=0):
    if n not in LIB:
        with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (p, q): q.objects = list(p.objects)
        LIB[n] = q.objects[0]
    o = LIB[n].copy(); sc.collection.objects.link(o); o.location = (x, y, ground(x, y) - .3 if z is None else z); o.scale = (s,) * 3; o.rotation_euler = (0, 0, a); return o
cx = lambda y: 46 * math.sin(y / 150) - 0.0008 * y * y * .3
def ground(x, y):
    d = abs(x - cx(y)); k = max(0, min(1, (d - 34) / 90)); k = k * k * (3 - 2 * k); return k * (34 + 26 * noise.noise((x / 110, y / 110, 3))) + (0 if d < 30 else 1.4 * noise.noise((x / 17, y / 17, 1)) * min(1, (d - 30) / 12))
def mat(name, f):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .8; at = nt.nodes.new("ShaderNodeAttribute"); at.attribute_name = "Col"; nt.links.new(at.outputs[0], b.inputs[0]); return m
def grid(nx, ny, f, col):
    vs = [f(i / nx, j / ny) for j in range(ny + 1) for i in range(nx + 1)]; w = nx + 1; me = bpy.data.meshes.new("g"); me.from_pydata(vs, [], [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(ny) for i in range(nx)])
    c = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); c.data.foreach_set("color", [q for v in vs for q in (*[(x / 255) ** 2.2 for x in col(v)], 1)]); me.materials.append(mat("m", None)); o = bpy.data.objects.new("g", me); sc.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = True
def gc(v):
    h = v[2]; n = noise.noise((v[0] / 30, v[1] / 30, 5)); a, b = ((255, 168, 204), (255, 236, 240)) if h + 9 * n > 17 else ((255, 186, 214), (255, 206, 226)); t = max(0, min(1, .5 + n)); q = [a[i] + (b[i] - a[i]) * t for i in range(3)]
    return (112, 60, 40) if h > 30 + 9 * n and noise.noise((v[0] / 9, v[1] / 40, 2)) > .1 else q
grid(260, 260, lambda u, v: ((u - .5) * 640, v * 700 - 80, ground((u - .5) * 640, v * 700 - 80)), gc)
def rc(v):
    d = abs(v[0] - cx(v[1])); return (255, 250, 244) if d > 27 and int(v[1] / 6) % 2 == 0 else ((236, 60, 100) if d > 27 else ((196, 120, 78) if 7 < d < 10 and noise.noise((v[0] / 3, v[1] / 9, 7)) > -.2 else (222, 152, 100)))
grid(80, 700, lambda u, v: (cx(v * 640 - 70) + (u - .5) * 60, v * 640 - 70, .5 + .25 * math.cos((u - .5) * 6)), rc)
put("DonutArch", cx(150), 150, 0, 1, -math.atan(46 / 150 * math.cos(1))); put("CakeHouse", cx(74) - 62, 78, 2.5, 1.05, .75); put("SundaePeak", cx(95) + 78, 112, 4, 1.35, -.5); put("SundaePeak", cx(330) - 110, 330, None, 2.6, .4); put("Cupcake", cx(48) + 48, 52, None, 1.15); put("CookieRock", cx(30) - 42, 34, None, .95, .7); put("Gumdrops", cx(18) + 38, 20, None, 1.1); put("Gumball", cx(105) + 12, 105, .7); put("Lollipop", cx(56) + 37, 72, None, 1); put("CottonTree", cx(40) - 56, 50, None, .9)
for i in range(120):
    y = R.uniform(5, 560); s = R.choice((-1, 1)); x = cx(y) + s * R.uniform(40, 150)
    if y < 125 and abs(x - cx(y)) < 105: continue
    put(R.choice(["CandyCane", "CandyCane", "Lollipop", "CottonTree", "CottonTree", "Gumdrops", "Cupcake", "CookieRock"]), x, y, None, R.uniform(.8, 1.5), R.uniform(-.8, .8))
for x, y, n, s in ((36, 34, "CandyCane", 1), (-36, 14, "Lollipop", .8), (-39, 104, "CandyCane", 1.1), (40, 128, "CottonTree", 1.1), (-48, 126, "CottonTree", 1.2)): put(n, cx(y) + x, y, None, s)
with bpy.data.libraries.load(os.path.abspath("Models/Sled/Sled.blend")) as (p, q): q.objects = [n for n in p.objects if n.startswith("SleighClassic")]
for o in q.objects:
    if o.type == 'MESH' and not o.name.startswith("SleighClassicBent"): sc.collection.objects.link(o); o.parent = None; o.location = (cx(22) - 2, 22, 1.2 + 0); o.rotation_euler = (0, 0, math.pi)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (.42, .72, 1, 1); b.inputs[1].default_value = .85
l = bpy.data.lights.new("s", 'SUN'); l.energy = 3; l.angle = .03; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (math.radians(50), 0, math.radians(-38)); sc.collection.objects.link(lo)
c = bpy.data.cameras.new("c"); c.lens = 24; c.clip_end = 3000; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
co.location, t = ((-9, -24, 19), Vector((4, 90, 9))) if view == 0 else ((cx(60) + 26, 30, 13), Vector((cx(74) - 52, 84, 17)))
co.rotation_euler = (t - co.location).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 1400, 800
sc.render.image_settings.file_format = 'JPEG'; sc.render.image_settings.quality = 92; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
