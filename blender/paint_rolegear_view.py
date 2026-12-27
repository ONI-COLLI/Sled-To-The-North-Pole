"""Снимки вещей ролей на серой заготовке аватара. blender --background --factory-startup --python blender/paint_rolegear_view.py -- ПАПКА_СНИМКОВ ВИДЫ Модель[,Модель] ; ВИДЫ: front,side,back,sheet"""
import bpy, bmesh, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector as V, Euler
A = sys.argv[sys.argv.index("--") + 1:]; OUT, VIEWS, NAMES = A[0], A[1].split(","), A[2].split(","); D = "Models/RoleGearPainted"
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; PI2 = math.pi / 2
def mat(n, c, r=.8):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (*[(q / 255) ** 2.2 for q in c], 1); b.inputs["Roughness"].default_value = r; return m
GREY, DARKM = mat("g", (176, 180, 190)), mat("d", (52, 48, 60)); body = []
def box(s, loc, r, m=GREY, rot=(0, 0, 0), segs=4):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bmesh.ops.scale(bm, vec=s, verts=bm.verts); bmesh.ops.bevel(bm, geom=list(bm.verts) + list(bm.edges), offset=r, segments=segs, profile=.5, affect='EDGES'); me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free(); [setattr(p, "use_smooth", True) for p in me.polygons]
    o = bpy.data.objects.new("b", me); o.location = loc; o.rotation_euler = rot; me.materials.append(m); sc.collection.objects.link(o); body.append(o); return o
# макушка на z = 0: голова 0..-1.2, туловище 2 x 1 x 1.6 ниже, руки
box((1.2, 1.2, 1.2), (0, 0, -.6), .34); box((2, 1, 1.6), (0, 0, -2.0), .12); box((1.6, .9, .9), (0, 0, -3.1), .1)
for s in (-1, 1): box((.9, .9, 2.0), (s * 1.48, 0, -2.2), .14); box((.13, .05, .24), (s * .2, -.6, -.62), .02, DARKM)
box((.34, .05, .06), (0, -.6, -.9), .02, DARKM)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (.86, .9, 1, 1); b.inputs[1].default_value = .8
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.3; l.angle = .15; l.color = (1, .96, .9); lo = bpy.data.objects.new("s", l); lo.rotation_euler = (math.radians(48), 0, math.radians(-34)); sc.collection.objects.link(lo)
c = bpy.data.cameras.new("c"); c.lens = 60; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x = sc.render.resolution_y = 560; sc.render.film_transparent = True; sc.render.image_settings.file_format = 'PNG'
os.makedirs(OUT, exist_ok=True)
for n in NAMES:
    with bpy.data.libraries.load(os.path.abspath(f"{D}/{n}.blend")) as (p, q): q.objects = [n]
    o = q.objects[0]; sc.collection.objects.link(o); im = next(t for t in o.data.materials[0].node_tree.nodes if t.type == 'TEX_IMAGE').image; im.filepath = os.path.abspath(f"{D}/T_{n}.png"); im.reload()
    pack, tool = n.startswith("GearScavenger"), n == "GearWrench"; o.location = (0, .5, -2.0) if pack else (0, 0, 0); [setattr(b_, "hide_render", tool) for b_ in body]
    for v in VIEWS:
        a, t, r, z = dict(front=(-.62, (0, 0, -.35), 6.2, .22), side=(-PI2, (0, 0, -.35), 6.2, .05), back=(2.5, (0, 0, -.35), 6.2, .3), sheet=(-.55, (0, 0, -.3), 6.0, .2))[v]
        if pack: t = (0, .45, -1.5); r = 9.5; a = dict(front=-.6, side=-PI2, back=2.5, sheet=2.45)[v]
        if tool: t = (0, -.25, 0); r = 5.6; a = dict(front=-1.0, side=-PI2, back=2.3, sheet=-1.2)[v]
        d = V((math.sin(a) * math.cos(z), -math.cos(a) * math.cos(z), math.sin(z))); co.location = V(t) + d * r; co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = os.path.abspath(f"{OUT}/{n}_{v}.png"); bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(o)
