"""Таран на санях. -- картинка.jpg new|old x,y,z камеры x,y,z взгляда [PartSpikes|PartSkis|...]"""
import bpy, sys, os
from mathutils import Vector
A = sys.argv[sys.argv.index("--") + 1:]; out, kind = A[:2]; cam, at = ([float(v) for v in a.split(",")] for a in A[2:4]); run = A[4] if len(A) > 4 else "PartSpikes"
D = "Models/PlowPainted"; COL = dict(Body=(.768, .157, .11), Trim=(.855, .52, .255), Metal=(.227, .29, .36), Frame=(.133, .173, .216))
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
want = ["SleighClassic_", run + "_"] + (["PartPlow_"] if kind == "old" else [])
with bpy.data.libraries.load(os.path.abspath("Models/Sled/Sled.blend")) as (p, q): q.objects = [n for n in p.objects if any(n.startswith(w) for w in want)]
for o in q.objects:
    if o.type != 'MESH' or "Bent" in o.name or (o.name.startswith("SleighClassic_") and o.name.split("_")[1] in ("ClassicMetal", "ClassicTip")): continue
    o.parent = None; o.location = (0, 0, 0); o.hide_render = False; sc.collection.objects.link(o)
def lin(c): return tuple(((v + .055) / 1.055) ** 2.4 if v > .04 else v / 12.92 for v in c) + (1,)
if kind != "old":
    for r in COL:
        n = "Plow" + r + ("Bent" if kind == "bent" else "")
        with bpy.data.libraries.load(os.path.abspath(f"{D}/{n}.blend")) as (p, q): q.objects = [n]
        o = q.objects[0]; sc.collection.objects.link(o); m = bpy.data.materials.new(n); m.use_nodes = True; o.data.materials[0] = m; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .6
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.abspath(f"{D}/T_Plow{r}.png")); x = nt.nodes.new("ShaderNodeMix"); x.data_type = 'RGBA'; x.inputs[6].default_value = lin(COL[r])
        y = nt.nodes.new("ShaderNodeMix"); y.data_type = 'RGBA'; y.blend_type = 'MULTIPLY'; y.inputs[0].default_value = 1; y.inputs[7].default_value = lin(COL["Trim"]) if r == "Body" else (1, 1, 1, 1)
        nt.links.new(t.outputs[0], y.inputs[6]); nt.links.new(y.outputs[2], x.inputs[7]); nt.links.new(t.outputs[1], x.inputs[0]); nt.links.new(x.outputs[2], b.inputs[0])
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.7, .82, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .9
l = bpy.data.lights.new("s", 'SUN'); l.energy = 2.6; l.angle = .1; lo = bpy.data.objects.new("s", l); lo.rotation_euler = (.8, 0, .6); sc.collection.objects.link(lo)
me = bpy.data.meshes.new("g"); me.from_pydata([(-90, -90, 0), (90, -90, 0), (90, 90, 0), (-90, 90, 0)], [], [(0, 1, 2, 3)]); sc.collection.objects.link(bpy.data.objects.new("g", me))
c = bpy.data.cameras.new("c"); c.lens = 45; co = bpy.data.objects.new("c", c); sc.collection.objects.link(co); sc.camera = co; co.location = cam; co.rotation_euler = (Vector(at) - Vector(cam)).to_track_quat('-Z', 'Y').to_euler()
sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 16; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x, sc.render.resolution_y = 900, 560
sc.render.image_settings.file_format = 'JPEG'; sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True)
