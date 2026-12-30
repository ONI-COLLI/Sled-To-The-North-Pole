# Кадры анимации смерти тем же живописным шейдером, что экран загрузки (load_paint.py).
# crumble: полярник трескается, из него вылетают кристаллы и складываются в снежинку: каждый кристалл — её настоящий луч. crack: снежинка-жизнь трескается и ломается.
# blender --background --factory-startup --python blender/death_paint.py -- <куда> <что> [кадры через запятую]
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "load_paint.py"), encoding="utf-8").read()
exec(src[:src.index('if WHAT == "float"')].replace("os.path.abspath(__file__)", repr(os.path.join(HERE, "load_paint.py"))))
def sm(t): t = min(1, max(0, t)); return t * t * (3 - 2 * t)
if WHAT == "crumble":
    N = 20; J = explorer(); cam = studio(10); look(cam, (0, 0, .75), -14, -6); rd = random.Random(8)
    J["hip"].rotation_euler = [math.radians(x) for x in (-20, 0, 18)]          # поза как в первом кадре float
    pose(J, chest=(0, 0, 3.5), head=(24, 0, -5), tail=(-21, -58, 0), armR=(-19, 78, 0), foreR=(-30, 26, 0), armL=(-41, -62, 0), foreL=(-22, -30, 0), legR=(-62, 20, 0), shinR=(66, 0, 0), legL=(-20, -20, 0), shinL=(33, 0, 0))
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); parts = [o for o in col.objects if o.type == "MESH"]
    allv = [o.matrix_world @ v.co for o in parts for v in o.evaluated_get(dg).data.vertices]; seeds = [rd.choice(allv)]
    while len(seeds) < 54:                                                      # ростки подальше друг от друга
        q = max((rd.choice(allv) for _ in range(14)), key=lambda p: min((p - s).length for s in seeds)); seeds.append(q)
    cells = [bmesh.new() for _ in seeds]; mats = []
    for o in parts:
        ev = o.evaluated_get(dg); me = ev.data; M = o.matrix_world; m = o.data.materials[0]
        if m not in mats: mats.append(m)
        k = mats.index(m); W = [M @ v.co for v in me.vertices]; vm = [{} for _ in seeds]
        for p in me.polygons:
            c = sum((W[i] for i in p.vertices), V()) / len(p.vertices); j = noise.noise_vector(c * 1.6) * .34
            s = min(range(len(seeds)), key=lambda i: (c + j - seeds[i]).length_squared); b = cells[s]; d = vm[s]
            f = b.faces.new([d.setdefault(i, None) or d.__setitem__(i, b.verts.new(W[i])) or d[i] for i in p.vertices]); f.material_index = k; f.smooth = True
        o.hide_render = True
    sh = []
    for b, s in zip(cells, seeds):
        if not b.faces: continue
        c = sum((v.co for v in b.verts), V()) / len(b.verts)
        for v in b.verts: v.co -= c
        me = bpy.data.meshes.new("sh"); b.to_mesh(me); b.free(); o = bpy.data.objects.new("sh", me); col.objects.link(o)
        for m in mats: me.materials.append(m)
        z = o.modifiers.new("s", "SOLIDIFY"); z.thickness = .16; z.offset = -1; o.location = c; sh.append((o, c))
    mid = V((0, 0, .75)); R = cam.matrix_world.to_3x3(); right, up = R @ V((1, 0, 0)), R @ V((0, 1, 0))
    before = set(col.objects); f = flake(); f.matrix_world = Matrix.Translation(mid) @ (R @ Matrix.Rotation(math.radians(-90 + 14), 3, "X")).to_4x4(); bpy.context.view_layer.update()
    bars = []
    for o in [o for o in col.objects if o not in before and o.type == "MESH"]:
        M = o.matrix_world.copy(); c = M @ (sum((V(x) for x in o.bound_box), V()) / 8); o.parent = None; o.matrix_world = M; bars.append((o, M, c))
    # кристалл вылетает из куска тела, ближнего по углу к своему месту: пути почти не перекрещиваются
    ang = lambda v: math.atan2((v - mid).dot(up), (v - mid).dot(right)); sh.sort(key=lambda q: ang(q[1])); bars.sort(key=lambda q: ang(q[2]))
    rv = lambda k: V((rd.uniform(-k, k), rd.uniform(-k, k), rd.uniform(-k, k)))
    body = [(o, c, ((c - mid) * .8 + rv(.5)).normalized() * rd.uniform(.5, 1.1), rv(1).normalized(), rd.uniform(.8, 2)) for o, c in sh]
    ice = [(o, M, c, sh[i * len(sh) // len(bars)][1], ((c - mid) * .5 + rv(.8)).normalized() * rd.uniform(.9, 2.3), rv(1).normalized(), rd.uniform(2, 5) * rd.choice((-1, 1)), rd.uniform(0, .14)) for i, (o, M, c) in enumerate(bars)]
    for i in range(N):
        t = i / (N - 1); burst = 1 - (1 - min(1, max(0, (t - .13) / .4))) ** 2.6
        for o, c, d, ax, w in body:
            k = 1 - sm((t - .13) / .2); o.hide_render = k < .02; o.location = c + (c - mid) * .035 * min(1, i / 2) + d * burst; o.rotation_mode = "AXIS_ANGLE"; o.rotation_axis_angle = (w * burst + .025 * min(2, i), *ax); o.scale = [max(k, .001)] * 3
        for o, M, c, s, d, ax, w, lag in ice:
            home = sm((t - .4 - lag) / .44); q = (s + d * burst).lerp(c, home); sw = math.sin(home * math.pi) * .45; q += (right * (q - mid).dot(up) - up * (q - mid).dot(right)) * sw
            k = sm((t - .12) / .16) * (.8 + .2 * home); o.hide_render = k < .02
            o.matrix_world = Matrix.Translation(q) @ Matrix.Rotation(w * (1 - home) * (.4 + burst), 4, ax) @ Matrix.Scale(max(k, .001), 4) @ Matrix.Translation(-c) @ M
        bpy.context.view_layer.update(); shot(i)
elif WHAT == "crack":
    N = 12; f = flake(); cam = studio(9.4); look(cam, (0, 0, 0), 0, 0); f.rotation_euler = (math.radians(14), 0, 0); rd = random.Random(3); bpy.context.view_layer.update()
    B = []
    for o in [o for o in col.objects if o.type == "MESH"]:
        M = o.matrix_world.copy(); c = M @ (sum((V(x) for x in o.bound_box), V()) / 8); o.parent = None; o.matrix_world = M
        B.append((o, M, c, V((c.x, 0, c.z)).normalized() * rd.uniform(.5, 1.5) + V((rd.uniform(-.3, .3), rd.uniform(-.3, .3), rd.uniform(.1, .7))), V((rd.uniform(-1, 1), rd.uniform(-1, 1), rd.uniform(-1, 1))).normalized(), rd.uniform(-2.6, 2.6)))
    for i in range(N):
        t = i / (N - 1); g = max(0, (t - .2) / .8)
        for o, M, c, d, ax, w in B:
            q = d * (.07 * min(1, i / 2) + 1.7 * (1 - (1 - g) ** 1.8)) + V((0, 0, -2.6 * g * g)); r = w * (.05 * min(1, i / 2) + g)
            k = 1 - .45 * g; o.matrix_world = Matrix.Translation(c + q) @ Matrix.Rotation(r, 4, ax) @ Matrix.Scale(k, 4) @ Matrix.Translation(-c) @ M
        bpy.context.view_layer.update(); shot(i)
