# Обстановка вокруг мест у дороги: сугробы, шины, ветки, хлам. Запуск: blender --background --factory-startup --python blender/clutter_models.py -- Models/Clutter [render]
# 1 единица = 1 stud, низ на z = 0 (снег уходит чуть ниже, чтобы не было щели). Моделей много на сцене: держим их лёгкими.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
from smooth_kit import *
rnd = random.Random(11)
R = math.radians

def done(m, size, note):
    TARGET[m] = size; NOTES[m] = note; AUDIT_SKIP[m] = {"floating", "zfight"}

def mound(sx, sy, h, seed=0.0, shape=None, rings=9, n=32, back=None, deep=0.12):
    """сугроб: купол с мягким краем, который уходит под землю. back — срезать плоско при y > back (к стене)"""
    bm = bmesh.new(); rows = []
    top = None
    for i in range(rings + 1):
        t = i / rings
        row = []
        for k in range(n if i else 1):
            a = 2 * math.pi * k / n
            wob = 1 + 0.13 * noise.noise(Vector((math.cos(a) * 1.3 + seed, math.sin(a) * 1.3, seed)))
            x, y = math.cos(a) * t * wob, math.sin(a) * t * wob
            z = (math.cos(min(t, 1) * math.pi) + 1) / 2
            z = z ** 0.66
            if shape: x, y, z = shape(x, y, z)
            px, py = x * sx / 2, y * sy / 2
            z = z * h * (1 + 0.28 * noise.noise(Vector((px * .28 + seed, py * .28, 0)))) + 0.10 * h * noise.noise(Vector((px * .8, py * .8, seed)))* (1 - t)
            if back is not None and py > back: py = back
            row.append(bm.verts.new((px, py, z - deep * 0.6 * t ** 4)))
        rows.append(row)
    c = rows[0][0]
    for k in range(n): bm.faces.new((c, rows[1][k], rows[1][(k + 1) % n]))
    for a, b in zip(rows[1:], rows[2:]):
        for k in range(n): bm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]))
    low = [bm.verts.new((v.co.x, v.co.y, -deep)) for v in rows[-1]]
    for k in range(n): bm.faces.new((rows[-1][k], low[k], low[(k + 1) % n], rows[-1][(k + 1) % n]))
    bm.faces.new(low[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def heap(m, sx, sy, h, loc=(0, 0, 0), seed=0.0):
    put(m, "Snow", mound(sx, sy, h, seed, rings=6, n=20, deep=0.6), loc, smooth=True)

# ---------------------------------------------------------------- снег
def drifts():
    put("DriftA", "Snow", mound(9, 7, 2.6, 1.1, deep=0.6), smooth=True); done("DriftA", (9, 7, 2.6), "Круглый сугроб.")
    put("DriftB", "Snow", mound(15, 8, 3.2, 2.7, lambda x, y, z: (x, y + 0.35 * x * x - 0.1 + 0.25 * z, z), deep=0.6), smooth=True)
    done("DriftB", (15, 9, 3.2), "Сугроб, выгнутый ветром.")
    put("DriftC", "Snow", mound(17, 11, 1.7, 4.2, deep=0.6), smooth=True); done("DriftC", (17, 11, 1.7), "Широкий низкий сугроб.")
    # у стены: плоская спина при y = 0 (к стене), спадает к -Y
    put("DriftWall", "Snow", mound(14, 11, 3.6, 6.3, None, 10, 36, back=0.4, deep=0.6), smooth=True)
    done("DriftWall", (14, 6, 3.6), "Намело к стене: плоская спина смотрит в +Y.")

# ---------------------------------------------------------------- шины
def tire(m, M, r=1.75, w=1.15, rim=None):
    ri = r * 0.58
    prof = [(ri, -w * .30), (ri + .06, -w * .42), (ri + .25, -w * .5), (r * .86, -w * .5), (r * .95, -w * .42), (r * .98, -w * .2),
            (r * .98, w * .2), (r * .95, w * .42), (r * .86, w * .5), (ri + .25, w * .5), (ri + .06, w * .42), (ri, w * .30)]
    n = 30; bm = bmesh.new()
    g = [[bm.verts.new((a * math.cos(2 * math.pi * k / n), a * math.sin(2 * math.pi * k / n), z)) for a, z in prof] for k in range(n)]
    for k in range(n):
        for j in range(len(prof)):
            q, p = (k + 1) % n, (j + 1) % len(prof)
            bm.faces.new((g[k][j], g[q][j], g[q][p], g[k][p]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for k in range(22):
        for s in (-1, 1):
            a = 2 * math.pi * (k + (0.5 if s > 0 else 0)) / 22
            b = kit.box(0.12, 0.27, w * .44)
            bmesh.ops.transform(b, matrix=Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((r * .985, 0, s * w * .235)) @ Matrix.Rotation(s * .35, 4, 'X'), verts=b.verts)
            me = bpy.data.meshes.new("t"); b.to_mesh(me); b.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    bmesh.ops.transform(bm, matrix=M, verts=bm.verts); put(m, "Tire", bm, smooth=True)
    if rim:
        d = lathe([(.18, -.1), (.5, -.14), (ri * .7, .12), (ri * .93, .05), (ri + .03, .34), (ri + .02, .4), (ri * .88, .22), (ri * .6, .2), (.3, .1), (.1, .16)], 24)
        bmesh.ops.transform(d, matrix=M, verts=d.verts); put(m, rim, d, smooth=True)

def at(x, y, z, rx=0, ry=0, rz=0):
    return Matrix.Translation((x, y, z)) @ Euler((R(rx), R(ry), R(rz))).to_matrix().to_4x4()

def tires():
    m = "TireFlat"; tire(m, at(0, 0, .5, 5, 0, 0), rim="Rust")
    put(m, "Snow", mound(2.4, 1.6, .35, 1, rings=5, n=18), (.2, 1.15, 1.02), smooth=True); heap(m, 4.4, 3, .6, (-.9, -1.0, 0), 2)
    done(m, (4.6, 4, 1.4), "Шина лежит на снегу.")
    m = "TireStack"
    for i, (x, y, a) in enumerate(((0, 0, 0), (.16, .1, 20), (-.1, .2, 50))): tire(m, at(x, y, .6 + i * 1.12, 2 * i, -i, a))
    tire(m, at(2.5, -.5, 1.5, 0, 68, 12), rim="Rust")
    put(m, "Snow", mound(3.2, 3.2, .55, 3, rings=5, n=20), (-.1, .2, 3.35), smooth=True); heap(m, 6.5, 5, .8, (.6, .5, 0), 4)
    done(m, (6.5, 5, 4), "Стопка шин, одна прислонена.")
    m = "TireStuck"; tire(m, at(0, 0, .95, 78, 0, 14), r=2.0, w=1.3)
    heap(m, 6, 4, 1.1, (0, .4, 0), 5)
    done(m, (6, 4, 3), "Шина торчит из сугроба.")

# ---------------------------------------------------------------- ветки и дерево
def limb(m, pts, r0, mat="Bark", k=7):
    P = smooth_pts(pts, 3); n = len(P)
    sec = [(math.cos(2 * math.pi * i / k), math.sin(2 * math.pi * i / k)) for i in range(k)]
    put(m, mat, sweep_round(P, [(a * r0, b * r0) for a, b in sec], [1 - .72 * i / (n - 1) for i in range(n)]), smooth=True)

def branch(m, p, yaw, ln, r, seed, snow=True):
    q = random.Random(seed); c, s = math.cos(yaw), math.sin(yaw)
    f = lambda x, y, z: (p[0] + x * c - y * s, p[1] + x * s + y * c, p[2] + z)
    main = [f(0, 0, r * .8), f(ln * .35, ln * .05, r * 1.2 + .12), f(ln * .7, -ln * .04, r + .25), f(ln, ln * .07, .28)]
    limb(m, main, r)
    for i in range(4):
        t = .25 + i * .18; sd = 1 if i % 2 else -1; L = ln * (.42 - .06 * i)
        x, y, z = ln * t, ln * .03 * (1 - t), r + .15
        limb(m, [f(x, y, z), f(x + L * .45, y + sd * L * .4, z + L * .18), f(x + L * .8, y + sd * L * .85, z + L * q.uniform(.1, .45))], r * .5, k=5)
        limb(m, [f(x + L * .45, y + sd * L * .4, z + L * .18), f(x + L * .75, y + sd * L * .35, z + L * .42)], r * .26, k=5)
    if snow: put(m, "Snow", mound(ln * .45, r * 1.9, r * .8, seed, rings=4, n=14), f(ln * .28, ln * .035, r * 1.75 + .06), (0, 0, yaw), smooth=True)

def wood():
    m = "BranchA"; branch(m, (-3.5, 0, 0), .05, 7, .26, 1); done(m, (7, 4.5, 1.8), "Сломанная ветка.")
    m = "BranchB"; branch(m, (-2.4, .5, 0), -.2, 4.6, .18, 2); branch(m, (-1.2, -1.3, 0), .6, 3.4, .13, 3, False); done(m, (5.4, 4, 1.3), "Две ветки помельче.")
    m = "BranchPile"
    for i in range(6): branch(m, (-2.6 * math.cos(i * 1.05), -2.6 * math.sin(i * 1.05), .05 + .22 * i), i * 1.05 + .25, 5.2, .17, 10 + i, False)
    heap(m, 5.5, 5, 1.1, (0, 0, 0), 3); put(m, "Snow", mound(2.8, 2.2, .5, 8, rings=5, n=16), (.2, 0, 1.55), smooth=True)
    done(m, (8, 8, 3), "Куча веток под снегом.")
    m = "LogFallen"
    lg = lathe([(.1, -5.5), (.75, -5.5), (.85, -5.35), (.86, -2), (.8, 1), (.74, 5.35), (.64, 5.5), (.1, 5.5)], 18)
    bmesh.ops.subdivide_edges(lg, edges=[e for e in lg.edges if e.calc_length() > 2], cuts=4)
    put(m, "Bark", lumpy(lg, .1, 1.1, 2, False), (0, 0, .62), (0, R(90), 0), smooth=True)
    for x in (-5.5, 5.5): put(m, "LightWood", cyl(.66 if x < 0 else .56, .1), (x, 0, .62), (0, R(90), 0), smooth=True)
    limb(m, [(1.5, .3, 1.1), (1.9, .9, 1.9), (2.5, 1.2, 2.7)], .22); limb(m, [(-2, -.4, 1), (-2.3, -1.3, 1.5), (-2.9, -1.8, 1.5)], .2)
    put(m, "Snow", mound(8.5, 1.5, .55, 5, rings=5, n=22), (-.4, 0, 1.3), smooth=True); heap(m, 9, 3.4, .75, (.5, .9, 0), 6)
    done(m, (11.2, 4, 3), "Поваленное бревно.")
    m = "ChopBlock"
    put(m, "Bark", lumpy(cyl(1.15, 1.9, r2=1.05), .07, 1.8, 1), (0, 0, .95), smooth=True); put(m, "LightWood", cyl(1.0, .1), (0, 0, 1.9), smooth=True)
    for x, y, a, t in ((2, .4, .3, 0), (1.9, -1.1, 1.2, 0), (-1.9, -.7, 2.2, 0), (2.1, -.3, .8, 1), (-1.4, 1.6, 0.4, 0)):
        pr = [(0, 0), (.62, 0), (.55, .3), (.31, .5), (0, .58)]
        bm = prism(pr, 1.9); put(m, "LightWood", bm, (x, y, .55 * t), (0, 0, a), smooth=True)
    for i in range(16): put(m, "LightWood", kit.box(.22, .1, .04), (rnd.uniform(-2, 2), rnd.uniform(-2, 1.6), .04), (rnd.uniform(-.4, .4), .2, rnd.uniform(0, 6)))
    heap(m, 4.5, 3.6, .6, (-.6, .9, 0), 2)
    done(m, (5, 4.5, 2), "Колода и наколотые дрова.")

# ---------------------------------------------------------------- хлам
def plank(m, mat, ln, w, p, r, t=.16): put(m, mat, kit.box(ln, w, t, .03, 1), p, tuple(R(a) for a in r))

def barrel(m, mat, M):
    prof = [(.1, -1.75), (1.05, -1.75), (1.1, -1.84), (1.17, -1.8), (1.15, -1.68)]
    for z in (-.6, .6): prof += [(1.13, z - .16), (1.2, z), (1.13, z + .16)]
    prof += [(1.15, 1.68), (1.17, 1.8), (1.1, 1.84), (1.05, 1.75), (.1, 1.75)]
    b = lathe(prof, 26); bmesh.ops.transform(b, matrix=M, verts=b.verts); put(m, mat, b, smooth=True)
    c = cyl(.17, .12); bmesh.ops.transform(c, matrix=M @ Matrix.Translation((.6, .2, 1.8)), verts=c.verts); put(m, "Iron", c, smooth=True)

def junk():
    m = "BarrelRust"; barrel(m, "Rust", at(0, 0, 1.8, 3, 0, 0)); put(m, "Snow", mound(2.3, 2.3, .55, 1, rings=5, n=18), (0, -.1, 3.6), smooth=True); heap(m, 4, 3.4, .8, (.5, .6, 0), 2)
    done(m, (4, 3.6, 4.1), "Ржавая бочка.")
    m = "BarrelFallen"; barrel(m, "TruckPaint", at(0, 0, 1.0, 90, 0, 25)); put(m, "Snow", mound(1.6, 3.2, .5, 3, rings=5, n=18), (0, 0, 2.02), (0, 0, R(25)), smooth=True); heap(m, 5.4, 3.6, 1.0, (.8, .6, 0), 4)
    done(m, (5.4, 4.6, 2.5), "Бочка на боку.")
    m = "CrateBroken"
    for s in (-1, 1):
        for k in range(3): plank(m, "LightWood", 3.2, .85, (0, s * 1.5, .55 + k * .95 + (.0 if s > 0 else -.05)), (90, 0, (0, 3, -2)[k]))
    for k in range(2): plank(m, "LightWood", 3.0, .85, (-1.5, 0, .55 + k * .95), (90, 0, 90))
    for sx in (-1, 1):
        for sy in (-1, 1): put(m, "DarkWood", kit.box(.3, .3, 3.1, .04, 1), (sx * 1.45, sy * 1.36, 1.5), (0, R(4 * sx), 0))
    plank(m, "LightWood", 3.2, .8, (2.5, -.6, .25), (8, 6, 30)); plank(m, "LightWood", 2.7, .8, (2.0, -2.1, .12), (0, 3, -25)); plank(m, "LightWood", 3, .8, (.5, -2.2, .9), (50, 10, 8))
    put(m, "Straw", mound(2.7, 2.6, 1.0, 3, rings=5, n=16), (0, 0, .2), smooth=True); heap(m, 5, 3, .9, (-.6, 1.8, 0), 6)
    done(m, (6, 6, 3.1), "Разбитый ящик.")
    m = "PlankPile"
    for i in range(9): plank(m, "LightWood" if i % 3 else "DarkWood", 7 - (i % 4) * .5, .95, (rnd.uniform(-.4, .4), (i % 3 - 1) * 1.02, .12 + .2 * (i // 3)), (0, 0, rnd.uniform(-4, 4)), .18)
    plank(m, "DarkWood", 6, .95, (1, -1.9, .5), (25, 8, 18), .18)
    put(m, "Snow", mound(5.5, 2.8, .55, 2, rings=5, n=20), (-.3, .2, .66), smooth=True); heap(m, 6, 3, .6, (-1.4, 1.5, 0), 4)
    done(m, (8, 5, 1.5), "Стопка досок.")
    m = "Pallet"
    for z, T in ((0, at(0, 0, .0)), (1, at(.5, .3, .78, 3, 2, 14))):
        for y in (-1.7, 0, 1.7): put(m, "DarkWood", kit.box(4.2, .4, .45, .03, 1), T @ Vector((0, y, .25)), T.to_euler())
        for k in range(5): put(m, "LightWood", kit.box(.7, 4.0, .14, .03, 1), T @ Vector((-1.7 + k * .85, 0, .55)), T.to_euler())
    put(m, "Snow", mound(3.6, 3.2, .5, 7, rings=5, n=18), (.4, .4, 1.4), smooth=True); done(m, (5, 5, 1.9), "Два поддона.")
    m = "OldSled"
    for s in (-1, 1):
        put(m, "Wood", tube([(-3, s * .9, .25), (1.6, s * .9, .25), (2.8, s * .9, .6), (3.3, s * .9, 1.4), (2.9, s * .9, 1.8)], .13), smooth=True)
        for x in (-2, 0, 1.6): put(m, "DarkWood", kit.box(.2, .2, .7, .03, 1), (x, s * .9, .6))
    for k in range(4): plank(m, "RoofRed", 5.2, .46, (-.4, -.78 + k * .52, 1.02), (0, 0, 0), .13)
    put(m, "Rope", tube([(2.9, -.9, 1.8), (3.8, -.3, .6), (4.3, .6, .12), (3.6, 1.4, .1), (2.9, .9, 1.8)], .06), smooth=True)
    put(m, "Snow", mound(4, 1.7, .5, 1, rings=5, n=18), (-.7, 0, 1.06), smooth=True); heap(m, 4.5, 3, .7, (-2, .9, 0), 4)
    done(m, (7.4, 3, 2), "Брошенные детские санки.")
    m = "SkisStuck"
    for x, a, c in ((-.45, -7, "Red"), (.45, 9, "Red")): put(m, c, sweep_round(smooth_pts([(x, 0, -.3), (x + a * .03, .05, 3.4), (x + a * .05, .1, 5), (x + a * .06, .55, 5.8)]), rsec(.5, .12)), smooth=True)
    for x, a in ((-1.5, -10), (1.5, 8)):
        put(m, "Steel", tube([(x, .2, -.2), (x + a * .06, .2, 4.2)], .06), smooth=True); put(m, "Coal", tube([(x + a * .052, .2, 3.6), (x + a * .062, .2, 4.35)], .12), smooth=True)
        put(m, "Coal", torus(.36, .05), (x + a * .01, .2, .75), smooth=True)
    heap(m, 4.6, 3, .9, (0, .2, 0), 3); done(m, (4.6, 3, 5.9), "Лыжи и палки в снегу.")
    m = "FenceBroken"
    for x, h, t in ((-4, 3.4, 4), (0, 3.2, -8), (4, 1.6, 10)): put(m, "Wood", cyl(.24, h + .4), (x, 0, h / 2 - .2), (R(t), R(t * .5), 0), smooth=True)
    plank(m, "DarkWood", 4.4, .55, (-2, -.2, 2.5), (90, 3, 0)); plank(m, "DarkWood", 4.4, .55, (-2, -.2, 1.35), (90, -2, 0)); plank(m, "DarkWood", 4.2, .55, (2, -.25, 1.1), (90, 14, 4)); plank(m, "DarkWood", 3.6, .55, (3, -1.5, .15), (4, 0, 25))
    heap(m, 8, 2.8, 1.0, (-1.5, .7, 0), 2); heap(m, 4, 3, .7, (3.8, .4, 0), 5)
    done(m, (9.5, 4, 3.5), "Сломанный забор.")
    m = "FishCrate"
    for s in (-1, 1):
        for k in range(2): plank(m, "LightWood", 3, .5, (0, s * 1.0, .4 + k * .58), (90, 0, 0), .12); plank(m, "LightWood", 2.0, .5, (s * 1.45, 0, .4 + k * .58), (90, 0, 90), .12)
    plank(m, "DarkWood", 2.9, 2.0, (0, 0, .12), (0, 0, 0)); put(m, "Snow", mound(2.9, 2.0, .35, 2, rings=4, n=16), (0, 0, .75), smooth=True)
    for i, (x, y, a) in enumerate(((-.7, .2, 20), (.1, -.2, -15), (.7, .25, 35), (.2, .5, 80))):
        F = at(x, y, 1.08 + .05 * i, 12, 0, a)
        b = kit.sphere(.5, 14, 8, (1.35, .28, .42)); bmesh.ops.transform(b, matrix=F, verts=b.verts); put(m, "Steel", b, smooth=True)
        b = prism([(-.55, 0), (-1.0, .3), (-.9, 0), (-1.0, -.3)], .07); bmesh.ops.transform(b, matrix=F, verts=b.verts); put(m, "Steel", b, smooth=True)
    done(m, (3.2, 2.4, 1.6), "Ящик с рыбой (декор).")
    m = "BucketTin"
    put(m, "Steel", lathe([(.1, 0), (.62, 0), (.66, .06), (.86, 1.4), (.93, 1.44), (.92, 1.5), (.82, 1.48), (.78, 1.1), (.1, 1.08)], 24), (0, 0, .05), (R(6), 0, 0), smooth=True)
    put(m, "Iron", tube([(-.88, 0, 1.4), (-.75, -.6, 1.5), (0, -.98, 1.35), (.75, -.6, 1.5), (.88, 0, 1.4)], .04), smooth=True); put(m, "Snow", mound(1.6, 1.6, .4, 3, rings=4, n=16), (0, 0, 1.2), smooth=True)
    heap(m, 2.8, 2.2, .45, (.4, .5, 0), 1); done(m, (2.8, 2.4, 1.7), "Ведро.")
    m = "CableSpool"
    for x in (-1.05, 1.05): put(m, "LightWood", kit.cyl(2.0, .28, 30, bevel=.05), (x, 0, 1.95), (0, R(90), 0), smooth=True)
    put(m, "Coal", cyl(1.25, 1.9), (0, 0, 1.95), (0, R(90), 0), smooth=True)
    for k in range(5): put(m, "Coal", kit.torus(1.3, .17, 26, 7), (-.72 + k * .36, 0, 1.95), (0, R(90), 0), smooth=True)
    put(m, "Iron", cyl(.3, 2.6), (0, 0, 1.95), (0, R(90), 0), smooth=True); put(m, "Coal", tube([(.5, -1.4, 2), (.8, -2.3, .6), (1.8, -3, .12), (3, -2.4, .1), (3.3, -1.2, .1)], .14), smooth=True)
    put(m, "Snow", mound(2.4, 2.1, .5, 2, rings=5, n=18), (0, 0, 3.75), smooth=True); heap(m, 5, 4.4, 1.0, (-.4, .6, 0), 3)
    done(m, (5.6, 5.6, 4.3), "Катушка кабеля.")
    m = "SandBags"
    for r, (n, y) in enumerate(((4, 0), (3, .05), (2, 0))):
        for k in range(n): put(m, "Canvas", cushion(2.0, 1.25, .85, .3, 3), ((k - (n - 1) / 2) * 1.9, y, .36 + r * .68), (R(rnd.uniform(-5, 5)), R(rnd.uniform(-4, 4)), R(rnd.uniform(-8, 8))), smooth=True)
    put(m, "Snow", mound(4, 1.4, .45, 3, rings=5, n=18), (0, 0, 2.08), smooth=True); heap(m, 8.5, 3, .8, (.3, .8, 0), 4); done(m, (8.5, 3, 2.6), "Мешки с песком.")
    m = "TarpHeap"
    def tp(u, v):
        x, y = (u - .5) * 2, (v - .5) * 2; e = max(0, 1 - (abs(x) ** 3 + abs(y) ** 3)); z = 2.5 * e ** .45
        return (x * 3.3, y * 2.5, z + .16 * math.sin(x * 9 + y * 4) * (1 - e * .6) + .06)
    put(m, "Canvas", sheet(18, 14, tp, .08), smooth=True)
    put(m, "Rope", tube([(-3.3, -.4, .15), (-2, -.45, 2.05), (0, -.5, 2.72), (2, -.45, 2.05), (3.3, -.4, .15)], .08), smooth=True)
    put(m, "Snow", mound(4.2, 3, .6, 3, rings=6, n=20), (.2, .4, 2.4), smooth=True); heap(m, 6.5, 3, .9, (0, 2.1, 0), 4); heap(m, 3.4, 3, .6, (-2.8, -1.2, 0), 7)
    done(m, (7, 6, 3.1), "Груз под брезентом.")
    m = "MetalScrap"
    def sh(u, v): x, y = (u - .5) * 5, (v - .5) * 3; return (x, y, .5 + .35 * math.sin(x * 1.1 + .6 * y) + .12 * y * x * .4)
    put(m, "Steel", sheet(14, 8, sh, .07), smooth=True)
    def s2(u, v): x, y = (u - .5) * 3, (v - .5) * 2; return (x + 1.6, y - 1.8, .9 + x * .5 + .2 * math.sin(y * 2.4))
    put(m, "Rust", sheet(9, 7, s2, .07), smooth=True)
    put(m, "Iron", tube([(-2.6, 1.1, .2), (-.5, 1.6, .9), (1.6, 1.1, .25), (2.6, 1.8, .2)], .12), smooth=True)
    for x, y in ((-1.9, -1.0), (-1, -1.1), (0, -1.15), (.9, -1.1)): put(m, "Iron", kit.sphere(.09, 8, 5), (x, y, .5 + .35 * math.sin(x * 1.1 + .6 * y) + .12 * y * x * .4 + .02), smooth=True)
    heap(m, 5, 3.4, .75, (-.6, .7, 0), 3); done(m, (6, 5.6, 2.2), "Обломки обшивки.")
    m = "Suitcase"
    put(m, "RoofRed", box(2.5, .9, 1.7, .2), (0, 0, .72), (R(78), 0, R(12)), smooth=True)
    for x in (-.75, .75): put(m, "DarkWood", box(.22, .96, 1.76, .06), (x * math.cos(R(12)), x * math.sin(R(12)), .72), (R(78), 0, R(12)), smooth=True)
    put(m, "Coal", tube([(-.4, -.95, .95), (-.35, -1.25, 1.0), (.5, -1.1, 1.0), (.5, -.75, .95)], .07), smooth=True)
    put(m, "Blue", cushion(1.5, 1.1, .3, .4, 4), (1.9, -.7, .15), (0, 0, .5), smooth=True); put(m, "White", cushion(1.1, .9, .22, .4, 4), (-1.7, -1.1, .12), (0, 0, 1), smooth=True)
    put(m, "Snow", mound(2.2, 1.5, .35, 2, rings=4, n=16), (.1, .1, 1.15), smooth=True); done(m, (4.6, 3.2, 1.5), "Чемодан с вещами.")
    m = "Cone"
    put(m, "Carrot", lathe([(.1, .1), (.68, .1), (.64, .22), (.17, 2.25), (.12, 2.3), (.02, 2.3)], 22), (0, 0, 0), (R(5), 0, 0), smooth=True)
    put(m, "White", lathe([(.5, .95), (.505, .95), (.385, 1.5), (.37, 1.5)], 22), (0, 0, 0), (R(5), 0, 0), smooth=True)
    put(m, "Coal", box(1.7, 1.7, .16, .05), (0, 0, .1), (R(5), 0, .4), smooth=True); heap(m, 2.6, 2, .5, (.4, .5, 0), 1); done(m, (2.6, 2.2, 2.4), "Дорожный конус.")
    m = "TrashBags"
    for x, y, r, sd in ((0, 0, 1.15, 1), (1.9, .3, .95, 4), (.8, -1.4, .85, 7)):
        b = lumpy(kit.ico(r, 3, (1.1, 1, .88)), .22, 2.1, sd, False); put(m, "Coal", b, (x, y, r * .75), smooth=True)
        put(m, "Coal", lathe([(.1, 0), (.3, 0), (.13, .22), (.3, .45), (.05, .4)], 12), (x, y, r * 1.55), (.2, .1, 0), smooth=True)
    heap(m, 5, 3, .8, (.8, .9, 0), 4); put(m, "Snow", mound(1.5, 1.3, .3, 2, rings=4, n=14), (-.2, .3, 1.75), smooth=True); done(m, (5, 4, 2.2), "Мешки.")

# ---------------------------------------------------------------- природа
def nature():
    m = "RocksSnow"
    for x, y, s, sd in ((0, 0, 1.35, 1), (2.3, .8, .8, 2), (-1.9, -.9, .9, 3), (1.1, -1.8, .55, 4), (-2.6, .9, .5, 5)):
        b = rock_mesh(s, (1.15, 1, .85), sd, 3, .6); put(m, "Rock", b.copy(), (x, y, -.15), smooth=True)
        put(m, "Snow", snow_on(b, s, .62, sd, cuts=0, depth=1.3), (x, y, -.15), smooth=True); b.free()
    heap(m, 6.5, 4, .6, (0, .8, 0), 3); done(m, (7, 5, 2.2), "Камни под снегом.")
    m = "GrassDry"; bm = bmesh.new()
    for i in range(46):
        a, d = rnd.uniform(0, 6.28), rnd.uniform(0, 1.1); x, y = d * math.cos(a), d * math.sin(a); h = rnd.uniform(1.1, 2.4); o = rnd.uniform(.2, .9)
        dx, dy = math.cos(a) * o, math.sin(a) * o; px, py = -math.sin(a) * .055, math.cos(a) * .055; pr = None
        for t in (0, .4, .75, 1):
            w = 1 - .85 * t; c = Vector((x + dx * t * t, y + dy * t * t, h * t - .1)); e = Vector((math.cos(a), math.sin(a), 0)) * .04 * w
            row = [bm.verts.new(c + Vector((px * w, py * w, 0))), bm.verts.new(c - Vector((px * w, py * w, 0))), bm.verts.new(c + e)]
            if pr:
                for k in range(3): bm.faces.new((pr[k], pr[(k + 1) % 3], row[(k + 1) % 3], row[k]))
            else: bm.faces.new(row)
            pr = row
        bm.faces.new(pr)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); put(m, "Straw", bm, smooth=True); heap(m, 3.2, 2.8, .4, (0, 0, 0), 2); done(m, (3.6, 3.6, 2.4), "Сухая трава.")
    m = "Bones"
    put(m, "Antler", kit.tube(smooth_pts([(-2.6, 0, .5), (-1, .1, .75), (1, 0, .7), (2.1, -.1, .45)], 3), .13, 6), smooth=True)
    for k in range(6):
        x = -1.9 + k * .62; h = 1.5 - abs(k - 2.2) * .18
        for s in (-1, 1): put(m, "Antler", kit.tube(smooth_pts([(x, 0, .7), (x + .1, s * .75, h), (x + .15, s * 1.15, h * .55), (x + .1, s * .95, .05)], 3), .075, 6), smooth=True)
    put(m, "Antler", kit.sphere(.5, 16, 10, (1.35, .85, .8)), (3.0, -.2, .5), (0, .15, -.1), smooth=True); put(m, "Antler", kit.sphere(.3, 12, 8, (1.5, .8, .7)), (3.75, -.28, .34), smooth=True)
    for s in (-1, 1): put(m, "Coal", kit.sphere(.13, 8, 6), (3.25, -.2 + s * .33, .66), smooth=True); put(m, "Antler", kit.tube(smooth_pts([(2.75, -.2 + s * .3, .8), (2.4, -.2 + s * .9, 1.5), (2.7, -.2 + s * 1.2, 2.2)], 3), .08, 6), smooth=True); put(m, "Antler", kit.tube(smooth_pts([(2.45, -.2 + s * .85, 1.4), (3.0, -.2 + s * .95, 1.9)], 3), .06, 6), smooth=True)
    heap(m, 5.6, 3, .55, (-.6, .4, 0), 2); done(m, (6.9, 3.2, 2.3), "Кости оленя.")

# ---------------------------------------------------------------- занесённая легковушка: нос к -Y
def car():
    m = "CarBuried"; T = at(0, 0, -.35, -4, 5, 0)
    def P(mat, bm, p=(0, 0, 0), r=(0, 0, 0)):
        bmesh.ops.transform(bm, matrix=T @ at(*p, *r), verts=bm.verts); put(m, mat, bm, smooth=True)
    side = [(-7, 1.2), (-7.1, 2.4), (-6.6, 3.2), (-3, 3.65), (3.6, 3.65), (6.6, 3.45), (7, 2.8), (6.9, 1.2)]
    top = [(-3.3, 3.5), (-1.3, 5.6), (-.4, 5.85), (2.5, 5.85), (3.3, 5.6), (5.0, 3.5)]
    Z = (0, 0, 90)
    P("Rust", prism(side, 5.8, .5), r=Z); P("Rust", prism(top, 4.9, .35), r=Z)
    P("Glass", prism([(-2.7, 3.75), (-1.2, 5.3), (.5, 5.4), (.5, 3.75)], 4.96, .15), r=Z); P("Glass", prism([(.8, 3.75), (.8, 5.4), (2.6, 5.4), (3.9, 3.75)], 4.96, .15), r=Z)
    P("Glass", box(4.2, .1, 2.2, .04), (0, -2.42, 4.6), (-43, 0, 0)); P("Glass", box(4.2, .1, 2.0, .04), (0, 4.25, 4.6), (40, 0, 0))
    for y in (-7.15, 7.05): P("Steel", tube([(-2.9, y + (.5 if y < 0 else -.5), 1.7), (-2.5, y, 1.7), (2.5, y, 1.7), (2.9, y + (.5 if y < 0 else -.5), 1.7)], .24))
    P("Coal", box(3, .16, .7, .05), (0, -7.0, 2.6))
    for s in (-1, 1):
        P("White", cyl(.42, .2), (s * 2.1, -7.02, 2.6), (90, 0, 0)); P("Red", box(.9, .14, .45, .05), (s * 2.1, 6.95, 2.8))
        P("Steel", box(.1, .7, .14, .04), (s * 2.95, 1.0, 3.1))
    for x, y in ((-2.75, -4.4), (2.75, -4.4), (-2.75, 4.5)): tire(m, T @ at(x, y, 1.3, 0, 90 if x > 0 else -90, 0), 1.35, .95, rim="Steel")
    put(m, "Snow", mound(5.2, 5.2, .9, 2, rings=7, n=24), T @ Vector((0, 1.0, 5.7)), smooth=True); put(m, "Snow", mound(5.4, 4.2, .7, 4, rings=6, n=22), T @ Vector((0, -5, 3.3)), (R(-5), 0, 0), smooth=True)
    heap(m, 9, 11, 3.6, (3.4, 4.4, 0), 5); heap(m, 10, 6, 1.9, (-2.4, -6.6, 0), 8); heap(m, 6, 14, 1.7, (-3.8, 0, 0), 3)
    done(m, (12, 18, 6.6), "Ржавая машина в сугробе, нос к -Y.")

drifts(); tires(); wood(); junk(); nature(); car()
finish("Clutter", "Clutter.blend")
