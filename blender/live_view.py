"""Листы поз и кадры движений живых зверей: код поз настоящий (BeastPose.luau через luau.exe), Studio не нужна.
blender --background --factory-startup --python blender/live_view.py -- ПАПКА Зверь лист.png LUAU.exe ВИД "act:speed:turn:sec:do:doT:dead:lookX:lookY:air; ..." [столбцов] [размер]
ВИД: side, front, three, top. Каждый кадр — копия зверя в сетке, снимок один."""
import bpy, sys, os, json, subprocess, math, tempfile
import numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; D, n, out, LU, view, shots = A[:6]; cols = int(A[6]) if len(A) > 6 else 6; W0 = int(A[7]) if len(A) > 7 else 1600
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); z = np.load(os.path.join(D, n + ".npz"), allow_pickle=True); P, tri, uv, W = z["co"], z["tri"], z["uv"], z["W"]; names = [str(x) for x in z["names"]]; par = [str(x) for x in z["parents"]]; pos = z["pos"]
st = lambda p: np.stack([-p[..., 0], p[..., 2], p[..., 1]], -1); PS, B0 = st(P), st(pos); H = float(P[:, 2].max() - P[:, 2].min()); kind = os.environ.get("KIND", n)
S = [[q.strip() for q in s.split(":")] for s in shots.split(";") if s.strip()]
def lit(s): s = s + [""] * (10 - len(s)); return '{"%s",%s,%s,%s,"%s",%s,%s,%s,%s,%s}' % (s[0], s[1] or 0, s[2] or 0, s[3] or 1.5, s[4], s[5] or 0, s[6] or "false", s[7] or 0, s[8] or 0, s[9] or 0)
bones = ",".join('{"%s","%s",%.5f,%.5f,%.5f}' % (b, p, *(B0[i] - (B0[names.index(p)] if p else 0))) for i, (b, p) in enumerate(zip(names, par)))
src = open(os.path.join(root, "tools/pose/shim.luau"), encoding="utf8").read() + "\nlocal BeastPose = (function()\n" + open(os.path.join(root, "src/ReplicatedStorage/Shared/BeastPose.luau"), encoding="utf8").read().replace("--!strict", "") + "\nend)()\nlocal KIND, HEIGHT, ROOT0 = \"%s\", %.4f, Vector3.new()\nlocal BONES = {%s}\nlocal SHOTS = {%s}\n" % (kind, H, bones, ",".join(map(lit, S))) + open(os.path.join(root, "tools/pose/run.luau"), encoding="utf8").read()
t = tempfile.mkdtemp(); fn = os.path.join(t, "p.luau"); open(fn, "w", encoding="utf8", newline="\n").write(src); r = subprocess.run([LU, fn], capture_output=True, text=True, encoding="utf8", errors="replace")
F = [np.array(l[2:].split(), float).reshape(len(names), 12) for l in r.stdout.splitlines() if l.startswith("F ")]
if len(F) != len(S): print("POSE ERROR", (r.stdout[-300:] + r.stderr[-1500:])); sys.exit(1)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
with bpy.data.libraries.load(os.path.abspath(os.path.join(D, n + ".blend"))) as (a, b): b.objects = [n]
mat = b.objects[0].data.materials[0]; nt = mat.node_tree; im = next(q for q in nt.nodes if q.type == 'TEX_IMAGE'); im.image.filepath = os.path.abspath(os.path.join(D, f"T_{n}.png")); im.image.reload(); base = b.objects[0].data
yaw = {"side": math.radians(90), "front": 0, "three": math.radians(42), "back": math.radians(150)}.get(view, 0); c, s = math.cos(yaw), math.sin(yaw); R = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]); L = max(np.ptp(P[:, 0]), np.ptp(P[:, 1])) if view != "front" else np.ptp(P[:, 0]) * 1.5
stepx, stepz = L * float(os.environ.get("GX", 1.12)), H * float(os.environ.get("GZ", 1.45)); rows = math.ceil(len(F) / cols); low = []
for i, f in enumerate(F):
    X = np.zeros_like(PS)
    for j in range(len(names)): X += W[:, j:j + 1] * ((PS - B0[j]) @ f[j, 3:].reshape(3, 3).T + f[j, :3])
    Q = np.stack([-X[:, 0], X[:, 2], X[:, 1]], -1); low.append(Q[:, 2].min()); Q = Q @ R.T; Q += [(i % cols) * stepx, 0, -(i // cols) * stepz]; me = base.copy(); me.vertices.foreach_set("co", Q.ravel()); me.normals_split_custom_set_from_vertices(np.zeros((len(Q), 3))) if 0 else None; me.update(); o = bpy.data.objects.new(f"f{i}", me); sc.collection.objects.link(o)
    g = bpy.data.meshes.new("g"); x0, z0 = (i % cols) * stepx, -(i // cols) * stepz + float(os.environ.get("GROUND", 0)); g.from_pydata([(x0 - L * .54, -L * .5, z0), (x0 + L * .54, -L * .5, z0), (x0 + L * .54, L * .5, z0), (x0 - L * .54, L * .5, z0)], [], [(0, 1, 2, 3)]); go = bpy.data.objects.new("g", g); sc.collection.objects.link(go); m = bpy.data.materials.get("snow") or bpy.data.materials.new("snow"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.62, .72, .86, 1); g.materials.append(m)
print("LOW", " ".join(f"{q:.2f}" for q in low))
for nm, e, rt in (("k", 3.2, (50, 0, 35)), ("f", 1.0, (60, 0, -60))): l = bpy.data.lights.new(nm, "SUN"); l.energy = e * float(os.environ.get("SUN", 1)); l.angle = .3; o = bpy.data.objects.new(nm, l); o.rotation_euler = [math.radians(q) for q in rt]; sc.collection.objects.link(o)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .68, .86, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .8
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'; ww, hh = stepx * cols, stepz * rows * 1.02; cam.data.ortho_scale = max(ww, hh); cx, cz = stepx * (cols - 1) / 2, -(rows - 1) * stepz / 2 + H * .62; el = math.radians(7); dist = 60
cam.location = (cx, -dist * math.cos(el), cz + dist * math.sin(el)); cam.rotation_euler = (math.pi / 2 - el, 0, 0); sc.render.engine = 'BLENDER_EEVEE_NEXT'; sc.eevee.taa_render_samples = 16; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x = W0; sc.render.resolution_y = int(W0 * hh / ww); sc.render.filepath = os.path.abspath(out); bpy.ops.render.render(write_still=True); print("SHEET", out)
