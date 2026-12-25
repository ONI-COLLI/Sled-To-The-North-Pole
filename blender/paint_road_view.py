"""Снимки дороги в сборе: -- ПАПКА картинка.jpg snow|rock|rope|timber|chunks"""
import bpy, sys, os, math
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index("--") + 1:]; D, out, kind = A[:3]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; cache = {}
def put(n, loc=(0, 0, 0), rot=(0, 0, 0), s=(1, 1, 1)):
    if n not in cache:
        with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (a, q): q.objects = [n]
        o = q.objects[0]; cache[n] = o.data; im = next(t for t in o.data.materials[0].node_tree.nodes if t.type == 'TEX_IMAGE'); im.image.filepath = os.path.abspath(os.path.join(D, f"T_{n}.png")); im.image.reload()
    from mathutils import Euler
    o = bpy.data.objects.new(n, cache[n]); sc.collection.objects.link(o); o.matrix_world = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1)); return o
def mat(c):
    m = bpy.data.materials.new("m"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (*c, 1); return m
def box(x0, x1, y0, y1, z0, z1, c):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), scale=(x1 - x0, y1 - y0, z1 - z0)); bpy.context.object.data.materials.append(mat(c))
rock = kind == "rock"; W = 60 if kind != "timber" else 50; g = 14 if kind in ("snow", "rock") else 30; top = (.80, .88, .96) if not rock else (.19, .17, .19); B = "Rock" if rock else "Snow"
if kind != "chunks":
    for s in (1, -1):
        box(-W / 2, W / 2, g if s > 0 else -g - 60, g + 60 if s > 0 else -g, -4, 0, top); box(-90, 90, g + 3 if s > 0 else -g - 60, g + 60 if s > 0 else -g - 3, -30, -3, tuple(q * .8 for q in top))
        for k in range(3): put(f"Brink{B}{'AB'[k % 2]}", ((k - 1) * W / 3, s * g, 0), (0, 0, 0 if s > 0 else math.pi), (W / 72, 1, 1))
        for e in (-1, 1): put(f"Brink{B}{'AB'[(e > 0) ^ (s > 0)]}", (e * (W / 2 + 5.9), s * g, -1.35), (0, e * math.radians(13), 0 if s > 0 else math.pi), (.5, 1, 1)); 
if kind == "snow": put("SpanSnow", (9, 0, .05)); put("RoadChunkA", (-9, 6, -7), (.5, .2, 1)); put("RoadChunkB", (-20, -8, -5), (-.6, .1, 2)); put("RoadChunkA", (24, -7, -6), (-.5, .3, .4))
if kind == "rock": put("RockChunk", (-9, 2, -9), (.2, .2, 1)); put("RockChunk", (-20, -5, -8), (-.3, .1, 2))
if kind == "rope":
    for i in range(6): put("RopeSpan", (0, -25 + i * 10, -2.2 * math.cos((i - 2.5) / 3 * math.pi / 2)), ((i - 2.5) * -.06, 0, 0))
    for s in (1, -1): put("RopePost", (0, s * 30, 0), (0, 0, 0 if s > 0 else math.pi))
if kind == "timber":
    for i in range(3): put("TimberSpan", (0, -20 + i * 20, 0))
if kind == "chunks":
    for i, n in enumerate(("RoadChunkA", "RoadChunkB", "RockChunk")): put(n, (-13 + i * 13, 0, 0))
    put("SpanSnow", (0, 34, 4), (0, 0, 1.2))
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .72, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .75
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; q = bpy.data.objects.new("s", l); q.rotation_euler = (math.radians(45), 0, math.radians(-40)); sc.collection.objects.link(q)
c = bpy.data.cameras.new("c"); c.lens = 32; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co
at, to = {"snow": ((-24, 44, 17), (2, -4, -5)), "rock": ((-24, 44, 17), (2, -4, -5)), "rope": ((-17, 46, 13), (1, 5, -1)), "timber": ((-46, 56, 24), (0, 5, -4)), "chunks": ((0, -30, 17), (0, 6, 0))}[kind]
co.location = at; co.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 20; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 900, 560; sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
