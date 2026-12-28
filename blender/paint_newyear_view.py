"""Снимки новогоднего набора. blender --background --factory-startup --python blender/paint_newyear_view.py -- картинка.png ВИД [размер] [градусы стрелки]
ВИД: hat_front hat_sheet hat_side hat_back | rocket rocket_low | bell bell_back bell_low | sled34 sled34b sledside sledtop nose driver driver_low"""
import bpy, bmesh, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector as V, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; OUT, VIEW = A[:2]; R = int(A[2]) if len(A) > 2 else 700; HAND = float(A[3]) if len(A) > 3 else 0; D = "Models/NewYearPainted"
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; r = math.radians
def mat(n, c, q=.8):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*[(x / 255) ** 2.2 for x in c], 1); b.inputs["Roughness"].default_value = q; return m
GREY, DARKM, SNOW = mat("g", (176, 180, 190)), mat("d", (52, 48, 60)), mat("s", (226, 234, 248))
def box(s, loc, q=.1, m=GREY, rot=(0, 0, 0)):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=s, verts=bm.verts); bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=q, segments=4, profile=.5, affect='EDGES'); me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); [setattr(p, "use_smooth", True) for p in me.polygons]
    o = bpy.data.objects.new("b", me); o.location = loc; o.rotation_euler = rot; me.materials.append(m); sc.collection.objects.link(o); return o
def load(n):
    with bpy.data.libraries.load(os.path.abspath(f"{D}/{n}.blend")) as (p, q): q.objects = [n]
    o = q.objects[0]; sc.collection.objects.link(o); im = next(t for t in o.data.materials[0].node_tree.nodes if t.type == 'TEX_IMAGE').image; im.filepath = os.path.abspath(f"{D}/T_{n}.png"); im.reload(); return o
def rider(y, seat=2.6, head=True):
    """сидящий аватар: бёдра на подушке, ноги вперёд"""
    box((2, 1, 1.9), (0, y, seat + 1.4)); [box((.9, 2.0, .9), (s * .5, y - .8, seat + .45)) for s in (-1, 1)]; [box((.9, .9, 1.9), (s * 1.45, y - .2, seat + 1.4)) for s in (-1, 1)]
    if head: box((1.2, 1.2, 1.2), (0, y, seat + 2.95), .34)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (.82, .89, 1, 1); b.inputs[1].default_value = .8
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.4; l.angle = .12; l.color = (1, .96, .9); lo = bpy.data.objects.new("s", l); lo.rotation_euler = (r(48), 0, r(-34)); sc.collection.objects.link(lo)
c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; c.lens = 60; W, H = R, R
def look(t, a, z, dist): d = V((math.sin(a) * math.cos(z), -math.cos(a) * math.cos(z), math.sin(z))); co.location = V(t) + d * dist; co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
def eye(e, t): co.location = e; co.rotation_euler = (V(t) - V(e)).to_track_quat('-Z', 'Y').to_euler()
if VIEW.startswith("hat"):
    load("GearPyro"); box((1.2, 1.2, 1.2), (0, 0, -.6), .34); box((2, 1, 1.6), (0, 0, -2.0), .12); [box((.9, .9, 2.0), (s * 1.48, 0, -2.2), .14) for s in (-1, 1)]; [box((.13, .05, .24), (s * .2, -.6, -.62), .02, DARKM) for s in (-1, 1)]; box((.34, .05, .06), (0, -.6, -.9), .02, DARKM)
    look((0, 0, -.05), dict(hat_front=0, hat_sheet=-.6, hat_side=1.2, hat_back=2.6, hat_top=-.4)[VIEW], .75 if VIEW == "hat_top" else .18, 6.0)
elif VIEW.startswith("rocket"): load("GearRocket"); look((0, 0, .58), *((-.6, .1) if VIEW == "rocket" else (.9, -.35)), 6.6)
elif VIEW.startswith("bell"): load("NewYearBell"); look((0, 0, -1.55), *dict(bell=(-.45, .1), bell_back=(2.6, .2), bell_low=(.3, -.45))[VIEW], 8.0)
else:
    with bpy.data.libraries.load(os.path.abspath("Models/Sled/Sled.blend")) as (p, q): q.objects = [n for n in p.objects if n.startswith(os.environ.get("SKIN", "SleighClassic") + "_")]
    for o in q.objects:
        if o.type == 'MESH' and "Bent" not in o.name: o.parent = None; sc.collection.objects.link(o)
    load("RoleChime"); h = load("RoleChimeHand"); ax = V((-1.95, -9.5, 5.66)); h.matrix_world = Matrix.Translation(ax) @ Matrix.Rotation(r(HAND), 4, 'Y') @ Matrix.Translation(-ax)
    me = bpy.data.meshes.new("g"); me.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("g", me); me.materials.append(SNOW); sc.collection.objects.link(g)
    me = bpy.data.meshes.new("rd"); me.from_pydata([(-14, -400, .01), (14, -400, .01), (14, 400, .01), (-14, 400, .01)], [], [(0, 1, 2, 3)]); g = bpy.data.objects.new("rd", me); me.materials.append(mat("rd", (176, 190, 216))); sc.collection.objects.link(g)
    if os.environ.get("RIDERS"): [rider(y, head=not (y < -3 and VIEW.startswith("driver"))) for y in (-3.9, -.3, 3.3, 6.9)]
    W, H = R * 3 // 2, R; c.lens = 50
    if VIEW == "sled34": look((0, -1, 3.4), r(-38), .3, 40)
    if VIEW == "sled34b": look((0, -1, 3.4), r(140), .35, 40)
    if VIEW == "sledside": look((0, 0, 3.6), r(-90), .08, 42)
    if VIEW == "sledtop": look((0, -1, 3), r(-20), 1.1, 42)
    if VIEW == "nose": look((0, -9, 4.6), r(-28), .22, 17)
    if VIEW == "rail": look((-3.2, 1, 3.6), r(-75), .22, 15)
    if VIEW.startswith("driver"):                                                    # глаза водителя: 70 градусов по высоте, как в Roblox
        c.sensor_fit = 'VERTICAL'; c.angle = r(70); W, H = R * 16 // 9, R; e = (0, -3.9, 5.7); eye(e, V(e) + V((0, -10, 0 if VIEW == "driver" else -1.6)))
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = W, H
if VIEW[:4] in ("hat_", "rock", "bell"): sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'; sc.render.filepath = os.path.abspath(OUT); bpy.ops.render.render(write_still=True)
