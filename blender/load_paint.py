# Кадры экрана загрузки (ReplicatedFirst.LoadScene): полярник, снежинка, кристаллы, сани. Живописный шейдер:
# свет в одну сине-серую краску (рампа), мазки в нормалях, тень в складках, фильтр Кувахары. Рваный край делает load_sheet.py.
# blender --background --factory-startup --python blender/load_paint.py -- <куда> <что> [кадры через запятую]
import bpy, bmesh, math, sys, os, random
from mathutils import Vector as V, Matrix, Euler, noise
A = sys.argv[sys.argv.index("--") + 1:]
OUT, WHAT = A[0], A[1]
ONLY = [int(x) for x in A[2].split(",")] if len(A) > 2 else None
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; col = sc.collection

# ---------------------------------------------------------------- шейдер
def lin(c): return tuple((x / 255 / 12.92 if x / 255 <= .04045 else ((x / 255 + .055) / 1.055) ** 2.4) for x in c) + (1,)
RAMP = [(0, (48, 55, 72)), (.17, (80, 92, 116)), (.33, (74, 98, 144)), (.5, (92, 114, 158)), (.67, (120, 137, 172)), (.84, (160, 171, 200)), (1, (208, 214, 230))]
MATS = {}
def paint(name, tone=0.0, dab=.55, scale=1.0, flat=0.0):
    """tone сдвигает краску светлее или темнее, dab — сила мазков, scale — их мелкость"""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    def n(t, **k):
        x = N.new(t)
        for a, b in k.items(): setattr(x, a, b)
        return x
    co = n("ShaderNodeTexCoord"); geo = n("ShaderNodeNewGeometry")
    warp = n("ShaderNodeTexNoise"); warp.inputs["Scale"].default_value = 1.3 * scale; L.new(co.outputs["Object"], warp.inputs["Vector"])
    mix = n("ShaderNodeVectorMath", operation="MULTIPLY_ADD"); mix.inputs[1].default_value = (.9, .9, .9); L.new(warp.outputs["Color"], mix.inputs[0]); L.new(co.outputs["Object"], mix.inputs[2])
    vor = n("ShaderNodeTexVoronoi", feature="SMOOTH_F1"); vor.inputs["Scale"].default_value = 1.7 * scale; vor.inputs["Smoothness"].default_value = .35; L.new(mix.outputs[0], vor.inputs["Vector"])
    sub = n("ShaderNodeVectorMath", operation="SUBTRACT"); sub.inputs[1].default_value = (.5, .5, .5); L.new(vor.outputs["Color"], sub.inputs[0])
    mul = n("ShaderNodeVectorMath", operation="SCALE"); mul.inputs["Scale"].default_value = dab; L.new(sub.outputs[0], mul.inputs[0])
    add = n("ShaderNodeVectorMath", operation="ADD"); L.new(geo.outputs["Normal"], add.inputs[0]); L.new(mul.outputs[0], add.inputs[1])
    nor = n("ShaderNodeVectorMath", operation="NORMALIZE"); L.new(add.outputs[0], nor.inputs[0])
    dif = n("ShaderNodeBsdfDiffuse"); dif.inputs["Color"].default_value = (1, 1, 1, 1); L.new(nor.outputs[0], dif.inputs["Normal"])
    rgb = n("ShaderNodeShaderToRGB"); L.new(dif.outputs[0], rgb.inputs[0])
    bw = n("ShaderNodeRGBToBW"); L.new(rgb.outputs["Color"], bw.inputs[0])
    gam = n("ShaderNodeMath", operation="POWER"); gam.inputs[1].default_value = .62; L.new(bw.outputs[0], gam.inputs[0])
    big = n("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = .55 * scale; L.new(co.outputs["Object"], big.inputs["Vector"])
    bm = n("ShaderNodeMath", operation="MULTIPLY_ADD"); bm.inputs[1].default_value = .30; bm.inputs[2].default_value = -.15 + tone; L.new(big.outputs["Fac"], bm.inputs[0])
    s1 = n("ShaderNodeMath", operation="ADD"); L.new(gam.outputs[0], s1.inputs[0]); L.new(bm.outputs[0], s1.inputs[1])
    ao = n("ShaderNodeAmbientOcclusion", samples=16); ao.inputs["Distance"].default_value = .8
    am = n("ShaderNodeMath", operation="MULTIPLY_ADD"); am.inputs[1].default_value = .62; am.inputs[2].default_value = .38; L.new(ao.outputs["AO"], am.inputs[0])
    s2 = n("ShaderNodeMath", operation="MULTIPLY"); L.new(s1.outputs[0], s2.inputs[0]); L.new(am.outputs[0], s2.inputs[1])
    # светлая кромка, как контровой свет от белой пустоты
    fr = n("ShaderNodeLayerWeight"); fr.inputs["Blend"].default_value = .28
    fm = n("ShaderNodeMath", operation="MULTIPLY_ADD"); fm.inputs[1].default_value = .26; L.new(fr.outputs["Facing"], fm.inputs[0]); L.new(s2.outputs[0], fm.inputs[2])
    rp = n("ShaderNodeValToRGB"); e = rp.color_ramp.elements
    while len(e) < len(RAMP): e.new(.5)
    for i, (p, c) in enumerate(RAMP): e[i].position = p; e[i].color = lin(c)
    L.new(fm.outputs[0], rp.inputs[0])
    em = n("ShaderNodeEmission"); L.new(rp.outputs[0], em.inputs[0]); o = n("ShaderNodeOutputMaterial"); L.new(em.outputs[0], o.inputs[0])
    MATS[name] = m; return m

# ---------------------------------------------------------------- формы
def empty(name, loc=(0, 0, 0), par=None):
    o = bpy.data.objects.new(name, None); col.objects.link(o); o.location = loc; o.parent = par; return o
def mesh(bm, mat, par=None, loc=(0, 0, 0), rot=(0, 0, 0), scl=(1, 1, 1), sub=2, smooth=True):
    me = bpy.data.meshes.new("m"); bm.normal_update(); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = smooth
    o = bpy.data.objects.new("m", me); col.objects.link(o); me.materials.append(mat); o.location = loc; o.rotation_euler = rot; o.scale = scl; o.parent = par
    if sub: s = o.modifiers.new("s", "SUBSURF"); s.levels = s.render_levels = sub
    return o
def rings(secs, n=16, cap=True, pw=2.5):
    """тело по сечениям (z, полуширина, полуглубина, dx, dy): мягкий прямоугольник, степень pw"""
    bm = bmesh.new(); R = []
    for s in secs:
        z, a, b = s[:3]; dx, dy = (s[3:] + (0, 0))[:2]; r = []
        for i in range(n):
            t = 2 * math.pi * i / n; c, q = math.cos(t), math.sin(t)
            r.append(bm.verts.new((dx + a * math.copysign(abs(c) ** (2 / pw), c), dy + b * math.copysign(abs(q) ** (2 / pw), q), z)))
        R.append(r)
    for r0, r1 in zip(R, R[1:]):
        for i in range(n): bm.faces.new((r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]))
    if cap: bm.faces.new(R[0][::-1]); bm.faces.new(R[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def ball(r=1, u=24, v=16):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r); return bm
def fur(R, r, amp=.3, nu=56, nv=10, seed=0, sx=1, sy=1):
    """меховой валик: кольцо с прядями"""
    bm = bmesh.new(); g = []
    for i in range(nu):
        a = 2 * math.pi * i / nu; ring = []
        for j in range(nv):
            b = 2 * math.pi * j / nv; k = r * (1 + amp * noise.noise(V((i * .9, j * 1.3, seed))) * 2 + (amp * .7 if (i + j) % 2 else -amp * .3))
            q = R + k * math.cos(b); ring.append(bm.verts.new((q * math.cos(a) * sx, q * math.sin(a) * sy, k * math.sin(b))))
        g.append(ring)
    for i in range(nu):
        for j in range(nv): bm.faces.new((g[i][j], g[(i + 1) % nu][j], g[(i + 1) % nu][(j + 1) % nv], g[i][(j + 1) % nv]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def band(R, h, t, sx=1, sy=1, n=32):
    bm = bmesh.new(); g = []
    for i in range(n):
        a = 2 * math.pi * i / n
        g.append([bm.verts.new(((R + d) * sx * math.cos(a), (R + d) * sy * math.sin(a), z)) for d, z in ((0, -h), (t, -h * .8), (t, h * .8), (0, h))])
    for i in range(n):
        for j in range(4): bm.faces.new((g[i][j], g[(i + 1) % n][j], g[(i + 1) % n][(j + 1) % 4], g[i][(j + 1) % 4]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
HP = math.pi / 2

# ---------------------------------------------------------------- полярник: 5,4 в высоту, лицом к -Y, начало — таз
def explorer():
    coat, coat2, furm = paint("coat", .02), paint("coat2", -.10), paint("fur", .34, .9, 2.2)
    dark, skin, strap = paint("dark", -.42, .4), paint("skin", .2, .3), paint("strap", -.22)
    J = {}; J["hip"] = h = empty("hip"); J["chest"] = c = empty("chest", (0, 0, .25), h)
    mesh(rings([(-.75, .98, .70), (-.7, 1.02, .74), (-.1, .92, .68), (.45, .84, .62), (.95, .92, .66), (1.45, .96, .62), (1.8, .74, .52), (1.98, .42, .38)]), coat, c)
    mesh(fur(1.0, .15, .3, sy=.73), furm, c, (0, 0, -.76), sub=1)
    mesh(band(.92, .13, .07, 1, .74), strap, c, (0, 0, .02)); mesh(rings([(-.16, .22, .05), (.16, .22, .05)], 12), furm, c, (0, -.76, .02))
    mesh(rings([(-.75, .13, .05), (1.5, .13, .05)], 12), coat2, c, (0, -.685, .03), (math.radians(-1), 0, 0))
    for s in (-1, 1): mesh(rings([(-.26, .27, .07), (.2, .29, .09), (.3, .27, .06)], 12), coat2, c, (s * .54, -.64, -.36), (0, 0, s * .25))
    # рюкзак со скаткой
    mesh(rings([(-.1, .66, .36), (.1, .72, .42), (1.0, .70, .42), (1.35, .56, .34)]), coat2, c, (0, .92, .12)); mesh(rings([(-1, .27, .27), (1, .27, .27)], 14, pw=2), furm, c, (0, .98, 1.72), (0, HP, 0))
    for s in (-1, 1): mesh(band(.28, .06, .03), strap, c, (s * .55, .98, 1.72), (0, HP, 0)); mesh(band(.68, .1, .05, 1.28, 1.0), strap, c, (s * .52, .02, 1.02), (0, HP, 0))
    # шарф с хвостами
    mesh(fur(.52, .21, .1, 28, 8, 3, 1.05, .95), dark, c, (0, -.03, 1.98), (math.radians(-8), 0, 0))
    J["tail"] = t = empty("tail", (.38, -.45, 1.85), c); mesh(rings([(-1.45, .22, .10), (-.7, .21, .10), (0, .16, .10)], 12), dark, t)
    J["head"] = d = empty("head", (0, 0, 2.02), c)
    mesh(ball(.74), skin, d, (0, -.06, .72), scl=(1, .95, 1.02), sub=1)
    # капюшон: шар с вырезом под лицо
    b = ball(1.0, 28, 20); bmesh.ops.delete(b, geom=[v for v in b.verts if v.co.y < -.52 and v.co.z > -.75], context="VERTS")
    o = mesh(b, coat, d, (0, .07, .76), scl=(.98, 1.02, 1.06), sub=1); so = o.modifiers.new("t", "SOLIDIFY"); so.thickness = .12; o.modifiers.move(1, 0)
    mesh(fur(.8, .19, .42, 60, 10, 7), furm, d, (0, -.5, .77), (HP, 0, 0), (1, 1.04, 1), sub=1)
    # очки
    mesh(band(.76, .11, .05), strap, d, (0, -.05, .86)); mesh(rings([(-.24, .52, .16), (-.18, .58, .2), (.18, .58, .2), (.24, .52, .16)], 20, pw=3), dark, d, (0, -.68, .86)); mesh(rings([(-.15, .47, .05), (.15, .47, .05)], 20, pw=3), paint("glass", .30, .2), d, (0, -.87, .86))
    for s, k in ((-1, "R"), (1, "L")):
        J["arm" + k] = a = empty("a", (s * .86, 0, 1.52), c); mesh(rings([(-1.12, .33, .33), (-.6, .37, .37), (0, .42, .42), (.24, .3, .3)], pw=2.2), coat, a)
        J["fore" + k] = f = empty("f", (0, 0, -1.05), a); mesh(rings([(-.95, .32, .32), (-.4, .37, .37), (.1, .35, .35), (.22, .24, .24)], pw=2.2), coat, f)
        mesh(fur(.31, .13, .3, 30, 8, s), furm, f, (0, 0, -.92), sub=1)
        mesh(rings([(-1.68, .16, .16), (-1.58, .31, .25), (-1.3, .37, .29), (-.98, .28, .27)], pw=2.3), dark, f); mesh(rings([(-.42, .11, .11), (-.3, .14, .14), (0, .15, .14)], 12, pw=2), dark, f, (-s * .24, -.1, -1.12), (0, s * math.radians(38), 0))
        J["leg" + k] = g = empty("l", (s * .46, 0, -.42), h); mesh(rings([(-1.05, .37, .38), (-.5, .43, .43), (.1, .45, .44)], pw=2.3), coat2, g)
        J["shin" + k] = q = empty("s", (0, 0, -1.0), g); mesh(rings([(-.75, .33, .34), (-.2, .39, .39), (.2, .34, .34)], pw=2.3), coat2, q)
        mesh(fur(.36, .13, .3, 34, 8, s + 5), furm, q, (0, 0, -.62), sub=1)
        mesh(rings([(-1.42, .36, .56, 0, -.2), (-1.36, .41, .62, 0, -.2), (-1.18, .40, .58, 0, -.17), (-.98, .36, .42, 0, -.04), (-.62, .34, .36)], pw=2.5), dark, q)
    return J
def pose(J, **k):
    for n, o in J.items():
        if n not in ("hip",): o.rotation_euler = [math.radians(x) for x in k.get(n, (0, 0, 0))]

# ---------------------------------------------------------------- лёд
def flake(depth=.34):
    """объёмная снежинка в плоскости XZ, радиус 3"""
    root = empty("flake"); ice = paint("ice", .06, .7, .8)
    def bar(x0, x1, w0, w1, par, dep=depth):
        bm = bmesh.new(); vs = []
        for x, w in ((x0, w0), (x1, w1), (x1 + w1 * .8, .02)):
            vs.append([bm.verts.new(p) for p in ((x, -dep, 0), (x, 0, w), (x, dep, 0), (x, 0, -w))])
        for a, b in zip(vs, vs[1:]):
            for i in range(4): bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
        bm.faces.new(vs[0]); bm.faces.new(vs[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        o = mesh(bm, ice, par, sub=0, smooth=False); be = o.modifiers.new("b", "BEVEL"); be.width = .035; be.segments = 2
    for i in range(6):
        arm = empty("arm", par=root); arm.rotation_euler = (0, math.radians(60 * i), 0); bar(.2, 2.75, .26, .2, arm)
        for x, l, w in ((1.05, .85, .17), (1.8, .95, .16), (2.4, .45, .12)):
            for s in (-1, 1): tw = empty("tw", (x, 0, 0), arm); tw.rotation_euler = (0, s * math.radians(58), 0); bar(.05, l, w, w * .8, tw, depth * .8)
        pl = empty("pl", par=root); pl.rotation_euler = (0, math.radians(60 * i + 30), 0); bar(.1, .78, .3, .16, pl, depth * 1.1)
    return root
def crystal(seed, n=5, big=1.0):
    """друза: гранёные кристаллы из одного места"""
    rd = random.Random(seed); root = empty("cr"); ice = paint("ice2", .08, .5, .7)
    for i in range(n):
        h = big * (1.9 if i == 0 else rd.uniform(.75, 1.35)); r = big * (.46 if i == 0 else rd.uniform(.24, .36)); bm = bmesh.new(); k = 6; R = []
        for z, q in ((-.25, .7), (0, 1), (h * .72, .86), (h, .06)): R.append([bm.verts.new((r * q * math.cos(2 * math.pi * j / k + rd.uniform(-.07, .07)), r * q * math.sin(2 * math.pi * j / k), z + (rd.uniform(-.1, .1) * h if .1 < z < h else 0))) for j in range(k)])
        for a, b in zip(R, R[1:]):
            for j in range(k): bm.faces.new((a[j], a[(j + 1) % k], b[(j + 1) % k], b[j]))
        bm.faces.new(R[0][::-1]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        t = 0 if i == 0 else rd.uniform(.4, .8); az = 2 * math.pi * i / max(1, n - 1) + rd.uniform(-.3, .3)
        o = mesh(bm, ice, root, (math.cos(az) * t * .35 * big, math.sin(az) * t * .35 * big, 0), sub=0, smooth=False); o.rotation_euler = (Matrix.Rotation(az, 3, "Z") @ Matrix.Rotation(t, 3, "Y")).to_euler()
        be = o.modifiers.new("b", "BEVEL"); be.width = .03 * big; be.segments = 2
    return root

# ---------------------------------------------------------------- съёмка
def light(rot, power, angle=20):
    d = bpy.data.lights.new("s", "SUN"); d.energy = power; d.angle = math.radians(angle); o = bpy.data.objects.new("s", d); col.objects.link(o); o.rotation_euler = [math.radians(x) for x in rot]
def studio(size, scale=None, res=1024, resy=None):
    light((38, -18, -28), 2.6); light((70, 0, 130), .5, 60)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.16, .16, .16, 1)
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = size; o = bpy.data.objects.new("c", cam); col.objects.link(o); sc.camera = o
    sc.render.engine = "BLENDER_EEVEE_NEXT"; sc.eevee.taa_render_samples = 24; sc.eevee.use_shadows = True; sc.eevee.use_raytracing = False
    sc.render.film_transparent = True; sc.render.resolution_x = res; sc.render.resolution_y = resy or res; sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
    sc.use_nodes = True; nt = sc.node_tree; N, L = nt.nodes, nt.links; N.clear()
    rl = N.new("CompositorNodeRLayers"); ov = N.new("CompositorNodeAlphaOver"); ov.inputs[1].default_value = lin((84, 108, 158)); L.new(rl.outputs["Image"], ov.inputs[2])
    ku = N.new("CompositorNodeKuwahara"); ku.variation = "ANISOTROPIC"; ku.uniformity = 4; ku.sharpness = .85; ku.eccentricity = 1.6
    ku.inputs["Size"].default_value = 11; L.new(ov.outputs[0], ku.inputs[0])
    sa = N.new("CompositorNodeSetAlpha"); sa.mode = "APPLY"; L.new(ku.outputs[0], sa.inputs[0]); L.new(rl.outputs["Alpha"], sa.inputs[1]); co = N.new("CompositorNodeComposite"); L.new(sa.outputs[0], co.inputs[0])
    return o
def look(cam, at, az, el, dist=60):
    a, e = math.radians(az), math.radians(el); d = V((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))); cam.location = V(at) + d * dist; cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
def shot(i, name=None):
    if ONLY and i not in ONLY: return
    sc.render.filepath = os.path.join(OUT, "%s_%02d.png" % (name or WHAT, i)); bpy.ops.render.render(write_still=True)
S = math.sin

if WHAT == "float":                                   # полярник парит, 12 кадров по кругу
    J = explorer(); cam = studio(7.4); look(cam, (0, 0, .75), -14, -6)
    for i in range(12):
        t = 2 * math.pi * i / 12; q = S(t); w = S(t + 1.1)
        J["hip"].rotation_euler = [math.radians(x) for x in (-24 + 4 * w, 7 * q, 14 + 9 * S(t + .5))]
        pose(J, chest=(3 * q, 0, 4 * w), head=(20 + 5 * w, -6 * q, -10 * S(t + .5)), tail=(-14 - 8 * w, -58 + 24 * q, 0),
             armR=(-26 + 8 * w, 78 + 9 * q, 0), foreR=(-30 - 8 * q, 26, 0), armL=(-34 - 8 * w, -62 + 9 * q, 0), foreL=(-30 + 9 * w, -30, 0),
             legR=(-62 + 8 * q, 20, 0), shinR=(58 + 9 * w, 0, 0), legL=(-20 - 9 * q, -20, 0), shinL=(40 - 8 * w, 0, 0))
        bpy.context.view_layer.update(); shot(i)
elif WHAT == "flake":                                 # снежинка: полоборота, дальше повторяется
    f = flake(); cam = studio(7.2); look(cam, (0, 0, 0), 0, 0)
    for i in range(16): f.rotation_euler = Euler((math.radians(14), 0, math.radians(180 * i / 16)), "XYZ"); bpy.context.view_layer.update(); shot(i)
elif WHAT in ("sit", "sled", "ice"):                  # всё едет одной камерой: полярника можно ставить на любое место саней простым сдвигом
    AZ, EL = -56, 11
    if WHAT == "sit":                                 # 0-7 сидит и покачивается, 8-15 машет
        J = explorer(); cam = studio(6.6); look(cam, (0, -.55, 1.25), AZ, EL)
        for i in range(16):
            t = 2 * math.pi * (i % 8) / 8; q = S(t); w = S(t + 1.1); wave = i > 7
            J["hip"].rotation_euler = (0, 0, 0)
            pose(J, chest=(-6 + 2 * q, 2 * w, 0), head=(2 + 3 * w, 3 * q, -16 if wave else -6), tail=(62 + 14 * q, 14 * w, 0),
                 armR=(-42 + 3 * q, 10, 0), foreR=(-46, -14, 0),
                 armL=(-14, -138 + 6 * q, 0) if wave else (-42 - 3 * q, -10, 0), foreL=(-10, 24 * q, 0) if wave else (-46, 14, 0), legR=(-86, 7, 0), shinR=(64, 0, 0), legL=(-86, -7, 0), shinL=(64, 0, 0))
            bpy.context.view_layer.update(); shot(i)
    elif WHAT == "ice":
        cam = studio(3.4)
        for i in range(4):
            r = crystal(11 + i * 7, 6 if i < 2 else 4, 1.35); look(cam, (0, 0, 1.05), AZ + i * 9, EL); bpy.context.view_layer.update(); shot(i)
            for o in [r] + list(r.children): bpy.data.objects.remove(o)
    else:                                             # 0 полозья, 1 кузов, 2 ближний борт и нос: рисуется поверх седоков
        with bpy.data.libraries.load(os.path.join(ROOT, "Models/Sled/Sled.blend")) as (a, b): b.objects = [n for n in a.objects if n.startswith("SleighClassic_")]
        TONE = {"Body": 0, "Frame": -.14, "Metal": -.2, "Trim": .24, "Tip": .24, "Lamp": .5, "Seat": -.06, "Stand": -.2, "Knob": .1, "DarkWood": -.26, "LightWood": .12, "Coal": -.45, "Gold": .3, "White": .4, "BulbRed": .1}
        obs = []
        for o in b.objects:
            col.objects.link(o); k = o.name.split("_")[1].split("-")[0].replace("Classic", ""); o.data = o.data.copy(); o.data.materials.clear(); o.data.materials.append(paint("s" + k, TONE.get(k, 0), .2, .42)); o.data.attributes.remove(o.data.attributes["material_index"]) if "material_index" in o.data.attributes else None; obs.append(o)
        cam = studio(28, res=2048, resy=680); look(cam, (0, 1.0, 2.6), AZ, EL)
        def cut(keep):
            for o in obs:
                bm = bmesh.new(); bm.from_mesh(SRC[o.name])
                for co, no in (((-1.45, 0, 0), (1, 0, 0)), ((0, -5.3, 0), (0, 1, 0)), ((0, 0, 1.95), (0, 0, 1))): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES"); bm.to_mesh(o.data); bm.free()
        SRC = {o.name: o.data.copy() for o in obs}
        for i, k in enumerate((lambda c: c.z < 1.95, lambda c: c.z >= 1.95, lambda c: c.z >= 1.95 and (c.x < -1.45 or c.y < -5.3) and not (c.x > 1.2 and c.z > 4.3 and c.y > -8.5))): cut(k); bpy.context.view_layer.update(); shot(i)
