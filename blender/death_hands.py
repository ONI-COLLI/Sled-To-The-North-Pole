# Рука в зимней перчатке (правая на экране, левая — та же, отражённая; вторая рука в кадре невидима, но свет закрывает): сжаты вокруг света и раскрываются (сцена смерти и возрождения). Яркость кадра — свет изнутри,
# краску и рваный край накладывает death_brush.py. blender --background --factory-startup --python blender/death_hands.py -- <куда> [кадры через запятую]
SEEN = True
import bpy, bmesh, math, os, sys, random
from mathutils import Vector as V, noise
A = sys.argv[sys.argv.index("--") + 1:]; OUT = A[0]; N = 12; ONLY = [int(x) for x in A[1].split(",")] if len(A) > 1 else range(N)
os.makedirs(OUT, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; col = sc.collection
def sm(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)
def mat(name, v, emit=0):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (v, v, v, 1); b.inputs["Roughness"].default_value = .85
    if emit: b.inputs["Emission Color"].default_value = (1, 1, 1, 1); b.inputs["Emission Strength"].default_value = emit
    return m
GLOVE, FUR = mat("glove", .62), mat("fur", .95)
def capsule(bm, a, b, r0, r1, n=6):
    for i in range(n + 1):
        t = i / n; bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r0 + (r1 - r0) * t, matrix=__import__("mathutils").Matrix.Translation(a.lerp(b, t)))
def chain(bm, p, dirs, lens, rads):
    for d, l, r0, r1 in zip(dirs, lens, rads, rads[1:]): q = p + d.normalized() * l; capsule(bm, p, q, r0, r1); p = q
    return p
def obj(bm, m, vox):
    me = bpy.data.meshes.new("h"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("h", me); col.objects.link(o); me.materials.append(m)
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = vox; r.use_smooth_shade = True; o.visible_camera = SEEN
    s = o.modifiers.new("s", "SMOOTH"); s.factor = .6; s.iterations = 5; return o
def hand(side, k, t):
    """side 1 — справа на экране. k: 0 сжата, 1 раскрыта"""
    def P(x, y, z): return V((side * x, y, z))
    px = .74 + k * 1.75; lift = k * .12; bm = bmesh.new(); tilt = k * .35
    D = lambda x, y, z: P(x, y, z)
    base = P(px, .1, lift)
    for z in (-.48, -.16, .16, .48): capsule(bm, base + P(.1, .32, z * .9), base + P(-.02, -.34, z), .3, .27)
    for i, z in enumerate((.51, .17, -.17, -.5)):
        lag = (i if side > 0 else 3 - i) * .07; c = sm((k * 1.35 - lag) / 1.0); L = (.52, .42, .34); s = (.93, 1.04, 1, .86)[i]
        a = [math.radians(x) for x in ((38 - 34 * c), (88 - 66 * c), (118 - 78 * c))]; wob = math.radians(2.5) * math.sin(t * 5 + i)
        dirs = [P(-math.sin(q + wob), -math.cos(q + wob), (-.05 - .28 * c) * (1 if side > 0 else 1) + (1.5 - i) * .05 * c) for q in a]
        off = .17 if side < 0 else 0                                          # левые пальцы под правыми
        chain(bm, base + P(-.02, -.36 + off, z - (.085 if side < 0 else -.085) * (1 - c)), dirs, [l * s for l in L], [.178, .168, .155, .135])
    th = 1 - k; chain(bm, base + P(-.05, -.12, .55), [P(-.2 - .5 * th, -.35, .8 - .3 * th), P(-.35 - .75 * th, -.3, .75 - .85 * th)], [.42, .4], [.215, .19, .165])
    w = base + P(.12, .3, -.1); e = w + P(.62 + .2 * k, .75, -.62); capsule(bm, w, e, .47, .5); obj(bm, GLOVE, .034)
    # меховая манжета
    f = bmesh.new(); ax = (e - w).normalized(); u = ax.cross(V((0, 1, 0))).normalized(); v = ax.cross(u); m = w.lerp(e, .62); rd = random.Random(5 + side)
    for i in range(46):
        q = i * 2.399; r = .5 + rd.uniform(-.05, .09); bmesh.ops.create_icosphere(f, subdivisions=1, radius=rd.uniform(.14, .23), matrix=__import__("mathutils").Matrix.Translation(m + (u * math.cos(q) + v * math.sin(q)) * r + ax * rd.uniform(-.17, .17)))
    obj(f, FUR, .05); s2 = bmesh.new(); capsule(s2, m, m + ax * 2.2, .52, .62, 10); obj(s2, GLOVE, .07)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); col.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"; cam.data.ortho_scale = 3.9; cam.location = (0, -20, 1.2); cam.rotation_euler = (math.radians(90 - 3.4), 0, 0)
L = bpy.data.objects.new("l", bpy.data.lights.new("l", "POINT")); col.objects.link(L); L.data.shadow_soft_size = .16
R = bpy.data.objects.new("r", bpy.data.lights.new("r", "SUN")); col.objects.link(R); R.data.energy = .05; R.rotation_euler = (math.radians(50), 0, math.radians(-30)); R.data.angle = .6
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0
sc.render.engine = "CYCLES"; sc.cycles.samples = 40; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 3; sc.render.threads_mode = "FIXED"; sc.render.threads = 4
sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = 1024; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.color_mode = "RGBA"
for i in ONLY:
    for o in [o for o in col.objects if o.type == "MESH"]: bpy.data.objects.remove(o)
    k = sm((i / (N - 1)) ** 1.25); SEEN = True; hand(1, k, i / 12); SEEN = False; hand(-1, k, i / 12); cam.location.x = .89 + k * 1.75; L.location = (0, -.12 - .75 * k, .02); L.data.energy = 26 + 60 * k
    sc.render.filepath = OUT + "/hands_%02d.png" % i; bpy.ops.render.render(write_still=True)
