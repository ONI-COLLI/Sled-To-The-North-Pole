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
elif WHAT in ("born", "cold", "heat", "fall", "beast", "crash", "blast"):   # движения полярника, 17 кадров, ключи через два; последний — поза, с которой начинается crumble
    END = dict(hip=(-20, 0, 18), chest=(0, 0, 3.5), head=(24, 0, -5), tail=(-21, -58, 0), armR=(-19, 78, 0), foreR=(-30, 26, 0), armL=(-41, -62, 0), foreL=(-22, -30, 0), legR=(-62, 20, 0), shinR=(66, 0, 0), legL=(-20, -20, 0), shinL=(33, 0, 0))
    def P(**k): return {**END, **k}
    BALL = P(hip=(-4, -14, -34), chest=(40, 0, 0), head=(38, 0, 6), tail=(50, 20, 0), armR=(-58, -16, 0), foreR=(-88, 0, 62), armL=(-66, 16, 0), foreL=(-80, 0, -62), legR=(-122, 6, 0), shinR=(122, 0, 0), legL=(-116, -6, 0), shinL=(116, 0, 0))
    WIDE = P(hip=(-16, 6, 26), chest=(-16, 0, -6), head=(-20, 0, 8), tail=(-60, 40, 0), armR=(8, 128, 0), foreR=(-8, 14, 0), armL=(6, -122, 0), foreL=(-8, -16, 0), legR=(-14, 24, 0), shinR=(12, 0, 0), legL=(8, -26, 0), shinL=(22, 0, 0))
    HUG = lambda q: P(hip=(-6, 3 * q, 14 + 5 * q), chest=(24, 4 * q, 3 * q), head=(26, -7 * q, 9 * q), tail=(20, -20, 0), armR=(-46 + 4 * q, -14, 0), foreR=(-88, 0, 72), armL=(-54 - 4 * q, 14, 0), foreL=(-82, 0, -72), legR=(-84 + 5 * q, -4, 0), shinR=(98, 0, 0), legL=(-72 - 5 * q, 4, 0), shinL=(92, 0, 0))
    HOT = lambda q: P(hip=(-20, 14 * q, 18 + 26 * q), chest=(-8, 12 * q, 20 * q), head=(-6, -18 * q, 34 * q), tail=(-60, 60 * q, 0), armR=(-24, 78 + 62 * q, 0), foreR=(-34 + 20 * q, 40, 0), armL=(-24, -78 + 62 * q, 0), foreL=(-34 - 20 * q, -40, 0), legR=(-50 + 34 * q, 16, 0), shinR=(62 - 30 * q, 0, 0), legL=(-50 - 34 * q, -16, 0), shinL=(62 + 30 * q, 0, 0))
    AIR = lambda q, x: P(hip=(x, 12 * q, 18 + 14 * q), chest=(8, 0, 12 * q), head=(26, 0, 14 * q), tail=(-120, 20 * q, 0), armR=(-30 + 40 * q, 138 + 16 * q, 0), foreR=(-24 - 20 * q, 20, 0), armL=(-30 - 40 * q, -138 + 16 * q, 0), foreL=(-24 + 20 * q, -20, 0), legR=(-44 + 34 * q, 16, 0), shinR=(56 + 26 * q, 0, 0), legL=(-44 - 34 * q, -16, 0), shinL=(56 - 26 * q, 0, 0))
    SEE = lambda q: P(hip=(-6, 0, 10 + 26 * q), chest=(6, 0, 20 * q), head=(8, 0, 44 * q), armR=(-52, 26, 0), foreR=(-62, 0, 34), armL=(-52, -26, 0), foreL=(-62, 0, -34), legR=(-46, 12, 0), shinR=(64, 0, 0), legL=(-34, -12, 0), shinL=(56, 0, 0))
    HIDE = P(hip=(-20, 10, 34), chest=(16, 0, 14), head=(34, 0, 22), armR=(-112, -8, 0), foreR=(-62, 0, 40), armL=(-104, 8, 0), foreL=(-68, 0, -40), legR=(-104, 2, 0), shinR=(104, 0, 0), legL=(-78, -4, 0), shinL=(92, 0, 0))
    HIT = P(hip=(-28, -18, 0), chest=(-18, 0, -20), head=(-14, 0, -34), tail=(-90, 70, 0), armR=(-60, 104, 0), foreR=(-14, 20, 0), armL=(14, -112, 0), foreL=(-16, -20, 0), legR=(-88, 22, 0), shinR=(34, 0, 0), legL=(-54, -24, 0), shinL=(30, 0, 0))
    RIDE = lambda q: P(hip=(0, 0, 46), chest=(8 + 14 * q, 0, 0), head=(4 + 6 * q, 0, 0), tail=(-70, 0, 0), armR=(-64, 4, 0), foreR=(-26, 0, 0), armL=(-64, -4, 0), foreL=(-26, 0, 0), legR=(-88, 6, 0), shinR=(66, 0, 0), legL=(-88, -6, 0), shinL=(66, 0, 0))
    FLY = P(hip=(52, 18, 34), chest=(-22, 0, 10), head=(-34, 0, 0), tail=(-120, 20, 0), armR=(-150, 24, 0), foreR=(-14, 10, 0), armL=(-138, -30, 0), foreL=(-24, -10, 0), legR=(14, 16, 0), shinR=(30, 0, 0), legL=(-12, -18, 0), shinL=(52, 0, 0))
    LOOSE = P(hip=(-64, -20, 4), chest=(18, 0, -10), head=(34, 0, -22), tail=(-20, 90, 0), armR=(-84, 66, 0), foreR=(-30, 20, 0), armL=(-70, -96, 0), foreL=(-12, -10, 0), legR=(-98, 24, 0), shinR=(46, 0, 0), legL=(-50, -26, 0), shinL=(76, 0, 0))
    HOLD = lambda q: P(hip=(-12, 4 * q, 16), chest=(4, 5 * q, 4), head=(26, 10 * q, -6), armR=(-40, 26, 0), foreR=(-62 - 6 * q, 0, 20), armL=(-34, -40, 0), foreL=(-92, 0, -44 - 12 * q), legR=(-66, 16, 0), shinR=(70, 0, 0), legL=(-30, -16, 0), shinL=(48, 0, 0))   # вертит шашку у груди и разглядывает
    PANIC = lambda q: P(hip=(-16, 8 * q, 14), chest=(-10, 7 * q, 0), head=(6, -12 * q, 4), tail=(-70, 30, 0), armR=(-34, 112 + 12 * q, 0), foreR=(-36, 14, 0), armL=(-50, -116 + 24 * q, 0), foreL=(-30, -20, 0), legR=(-98 + 22 * q, 18, 0), shinR=(88, 0, 0), legL=(-66 - 22 * q, -18, 0), shinL=(80, 0, 0))
    BURST = lambda q: P(hip=(4 - 14 * q, -16 - 20 * q, 22 * q), chest=(-12, 0, -10 * q), head=(-6, -10 * q, -8), tail=(-120, 40, 0), armR=(-14, 136 - 14 * q, 0), foreR=(-10, 22, 0), armL=(-20, -128 + 20 * q, 0), foreL=(-14, -24, 0), legR=(-34 + 20 * q, 44, 0), shinR=(26 + 30 * q, 0, 0), legL=(-20 - 30 * q, -44, 0), shinL=(30, 0, 0))
    K = {"born": [(0, BALL), (1.4, BALL), (4.6, WIDE), (5.4, WIDE), (8, END)],
         "cold": [(0, END), (1.6, HUG(0))] + [(2 + i, HUG(1 if i % 2 else -1)) for i in range(5)] + [(6.6, HUG(0)), (8, END)],
         "heat": [(0, END), (1.4, HOT(1)), (3, HOT(-1)), (4.6, HOT(1)), (6.2, HOT(-1)), (8, END)],
         "fall": [(0, END), (1.5, AIR(1, -34)), (3, AIR(-1, -48)), (4.5, AIR(1, -46)), (6, AIR(-1, -32)), (8, END)],
         "beast": [(0, END), (1.2, SEE(1)), (2, SEE(1)), (3.4, SEE(-1)), (4, SEE(-1)), (5.2, HIDE), (6, HIDE), (7, HIT), (8, END)],
         "crash": [(0, END), (1, RIDE(0)), (2, RIDE(1)), (3, RIDE(1.6)), (4.2, FLY), (5, FLY), (6.6, LOOSE), (8, END)],
         "blast": [(0, END), (1.2, HOLD(-1)), (2.2, HOLD(1)), (2.9, PANIC(-1)), (3.4, PANIC(1)), (3.9, PANIC(-1)), (4.4, BURST(0)), (5.6, BURST(1)), (6.8, LOOSE), (8, END)]}[WHAT]
    J = explorer(); cam = studio(7.4); look(cam, (0, 0, .75), -14, -6)
    if WHAT == "blast":                                                         # связка из трёх шашек в правой варежке; дальше восьмого кадра её уже нет
        B = empty("tnt", (0, -.26, -1.42), J["foreR"]); B.rotation_euler = (math.radians(-90), math.radians(-24), 0); red = paint("tnt", -.3, .3); stick = []
        for x, y in ((-.21, -.1), (.21, -.1), (0, .24)): stick.append(mesh(rings([(-.95, .2, .2), (-.9, .22, .22), (.9, .22, .22), (.95, .2, .2)], 14, pw=2), red, B, (x, y, .1)))
        for z in (-.35, .5): stick.append(mesh(band(.44, .13, .06), paint("fur", .34, .9, 2.2), B, (0, 0, z)))
        stick.append(mesh(rings([(0, .06, .06), (.3, .055, .055, .05, 0), (.6, .05, .05, .2, 0)], 8, pw=2), paint("fur", .34, .9, 2.2), B, (0, 0, 1.0))); tip = empty("tip", (.2, 0, 1.66), B)
    for i in range(17):
        e = i / 2
        a, b = next(((p, q) for p, q in zip(K, K[1:]) if p[0] <= e <= q[0])); t = (e - a[0]) / (b[0] - a[0]); t = t * t * (3 - 2 * t)
        for n, o in J.items(): o.rotation_euler = [math.radians(u + (w - u) * t) for u, w in zip(a[1].get(n, (0, 0, 0)), b[1].get(n, (0, 0, 0)))]
        # тело держим ближе к середине кадра; в позе END таз на своём месте, чтобы не было скачка
        J["hip"].location = (0, 0, 0); bpy.context.view_layer.update(); m = (J["hip"].matrix_world.translation + J["head"].matrix_world.translation) / 2
        J["hip"].location = (V((0, 0, 1)) - m) * .6 * min(1, (8 - e) / 2) * (1 if WHAT == "born" else min(1, e if WHAT == "crash" else e / 2)); bpy.context.view_layer.update()
        if WHAT == "blast":
            for o in stick: o.hide_render = i > 7
            q = cam.matrix_world.inverted() @ tip.matrix_world.translation; print("TIP", i, round(q.x / 7.4, 3), round(-q.y / 7.4, 3))   # где горит фитиль, в долях кадра от середины
        shot(i)
elif WHAT == "boom":                                                            # клуб взрыва, 9 кадров: острая вспышка, дым вздувается и рвётся на клочья
    cam = studio(9.6); look(cam, (0, 0, 0), -14, -6); rd = random.Random(5); hot, smoke = paint("hot", .5, .5, .8), paint("smoke", .04, 1.1, .7)
    puffs = []
    for i in range(34):
        a, z = rd.uniform(0, 6.283), rd.uniform(-1, 1); q = math.sqrt(1 - z * z); puffs.append((V((math.cos(a) * q, math.sin(a) * q * .55, z)), rd.uniform(.8, 1.45), rd.uniform(.55, 1.12), rd.random()))
    rays = []
    for i in range(11):
        a = 6.283 * i / 11 + rd.uniform(-.2, .2); bm = bmesh.new(); L_ = rd.uniform(2.6, 4.7); w = rd.uniform(.55, 1.0); s = rd.uniform(-.2, .2)
        R = [[bm.verts.new((k * ww * (1 + .3 * rd.uniform(-1, 1)) + s * z, y, z)) for k, y in ((-1, 0), (0, -.35), (1, 0))] for z, ww in ((0, w), (L_ * .35, w * .62), (L_ * .7, w * .3), (L_, .02))]
        for r0, r1 in zip(R, R[1:]):
            for k in (0, 1): bm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))
        o = mesh(bm, hot, None, (0, .3, 0), sub=0, smooth=False); o.rotation_euler = (0, a, 0); rays.append(o)
    old = None
    for i in range(9):
        t = i / 8; R = 2.7 * (1 - (1 - t) ** 2.4) + .15
        for o in rays: k = (.5, 1, .82)[i] if i < 3 else 0; o.hide_render = k == 0; o.scale = (max(k, .01) * (1, 1, .55)[min(i, 2)], 1, max(k, .01))
        # клубы сливаются в один ком, потом он редеет и рвётся
        mb = bpy.data.metaballs.new("b"); mb.resolution = mb.render_resolution = .11; mb.threshold = .35; mo = bpy.data.objects.new("b", mb); col.objects.link(mo)
        for d, r, lag, w in puffs:
            k = 1.5 * r * min(1, .42 + t * 2.6) * (1 - .62 * max(0, (t - .25) / .75) ** (.8 + w))
            e = mb.elements.new(); e.co = d * R * lag + V((0, 0, .8 * t * t)); e.radius = k
        bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(mo.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(mo)
        for v in me.vertices: v.co += v.co.normalized() * (.55 * noise.noise(v.co * .9 + V((0, 0, t))) + .2 * noise.noise(v.co * 2.6))
        me.materials.clear(); me.materials.append(smoke); [setattr(p, "use_smooth", True) for p in me.polygons]
        if old: bpy.data.objects.remove(old)
        old = bpy.data.objects.new("cloud", me); col.objects.link(old); bpy.context.view_layer.update(); shot(i)
