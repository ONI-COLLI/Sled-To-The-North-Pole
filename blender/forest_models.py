# Лес и камни вокруг дороги. Запуск: blender --background --factory-startup --python blender/forest_models.py -- Models/Forest [render]
# 1 единица = 1 stud, низ на z = 0, ствол и снег уходят под землю. Деревья стоят сотнями: ель — лапы из 22 треугольников, снег на лапе — 10.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit_ico, kit_lumpy = ico, lumpy
from smooth_kit import *
import sculpt       # ставит нормали из слоя «sn» (crown_normals)
R = math.radians

def done(m, size, note):
    TARGET[m] = size; NOTES[m] = note; AUDIT_SKIP[m] = {"floating", "zfight"}

def on(P, z):
    """точка ломаной P на высоте z"""
    for a, b in zip(P, P[1:]):
        if a.z <= z <= b.z: return a.lerp(b, (z - a.z) / max(b.z - a.z, 1e-6))
    return P[-1].copy()

# ---------------------------------------------------------------- еловая лапа
def paw(bm, M, st):
    """st: [(x, половина ширины, z гребня, провис краёв)], последняя точка — кончик. Замкнутая, тонкая."""
    rows = []
    for x, w, z, d in st[:-1]:
        rows.append([bm.verts.new(M @ Vector((x, w, z - d))), bm.verts.new(M @ Vector((x, 0, z))), bm.verts.new(M @ Vector((x, -w, z - d)))])
    tip = bm.verts.new(M @ Vector((st[-1][0], 0, st[-1][2])))
    for a, b in zip(rows, rows[1:]):
        bm.faces.new((a[0], a[1], b[1], b[0])); bm.faces.new((a[1], a[2], b[2], b[1])); bm.faces.new((a[2], a[0], b[0], b[2]))
    a = rows[-1]
    for i in range(3): bm.faces.new((a[i], a[(i + 1) % 3], tip))
    bm.faces.new(rows[0][::-1])

def crown_normals(bm, ax, H, zb, r0, up):
    """нормали кроны: от оси наружу и вверх, как у одного мягкого конуса — лапы освещаются объёмом, а не гранями.
    up — сколько «вверх» (снег смотрит в небо сильнее хвои). Пишутся в слой «sn», в finish станут нормалями меша."""
    lay = bm.verts.layers.float_vector.get("sn") or bm.verts.layers.float_vector.new("sn")
    for v in bm.verts:
        c = ax(min(max(v.co.z, 0.0), H))
        d = Vector((v.co.x - c.x, v.co.y - c.y, 0))
        t = max(0.0, min(1.0, (v.co.z - zb) / max(H - zb, 1e-3)))
        rr = max(r0 * (1 - t) ** 0.85, 0.3)
        k = min(1.0, d.length / rr)
        n = d.normalized() * (0.35 + 0.65 * k) + Vector((0, 0, up * (0.45 + 0.55 * t) + 0.25 * (1 - k)))
        v[lay] = n.normalized()

def fir(m, H, tiers, n, r0, seed, base=0.14, trunk=None, snow=0.7, droop=0.34, lean=0.0, r1=0.1, gap=0.0, x0=0.0, shape=0.85, bend=0.0, heavy=1.0):
    """ель из лап. snow — доля лап со снегом, gap — доля пропавших лап, lean — наклон, bend — макушка клонится"""
    q = random.Random(seed); tr = trunk or H * 0.026
    ax = lambda z: Vector((x0 + lean * z + bend * H * max(0, z / H - 0.45) ** 2, 0, z - bend * H * 0.5 * max(0, z / H - 0.6) ** 2))
    k = 8; sec = [(math.cos(2 * math.pi * i / k), math.sin(2 * math.pi * i / k)) for i in range(k)]
    zs = [-1.2, 0.4, H * .12, H * .4, H * .7, H * .93]
    put(m, "Bark", sweep_round([ax(z) if z > 0 else Vector((x0, 0, z)) for z in zs], [(a * tr, b * tr) for a, b in sec], [1.45, 1.2, 1, .75, .42, .12]), smooth=True)
    G, S = bmesh.new(), bmesh.new()
    zb = H * base; r0 *= 1.32; tiers += 2
    for i in range(tiers):
        t = i / (tiers - 1)
        z = zb + (H * 0.95 - zb) * t ** 0.84
        r = r0 * ((1 - t) ** shape + r1) * q.uniform(.93, 1.07)
        nn = max(4, round(n * (1 - .45 * t)))
        a0 = q.uniform(0, 6.28)
        for j in range(nn):
            if q.random() < gap: continue
            a = a0 + 2 * math.pi * (j + q.uniform(-.18, .18)) / nn
            L = r * q.uniform(.82, 1.14); W = min(L * .46, 2 * math.pi * r * .30 / nn * 1.9)
            dr = droop * (1.15 - 1.0 * t) * q.uniform(.8, 1.2) * heavy
            up = (.10 + .42 * t) * L
            zf = lambda u: up * u - dr * L * u ** 1.5 + .10 * L * u ** 4
            h = W * .42
            M = Matrix.Translation(ax(z) + Vector((0, 0, q.uniform(-.25, .25) * H / tiers * .5))) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(q.uniform(-.16, .16), 4, 'X')
            paw(G, M, [(.02 * L, W * .35, h * .7, h), (.40 * L, W * .95, zf(.40) + h * .6, h), (.56 * L, W * .62, zf(.56) + h * .45, h * .7), (.74 * L, W * .72, zf(.74) + h * .3, h * .8), (L, 0, zf(1), 0)])
            if q.random() < snow:
                e = q.uniform(.80, .95); o = (.09 + .035 * L) * (0.7 + .5 * heavy)
                paw(S, M, [(.10 * L, W * .40, zf(.10) + h * .68 + o, h * .62 + o), (.46 * L, W * .70, zf(.46) + h * .56 + o * 1.25, h * .62 + o * 1.1), (e * L, 0, zf(e) + h * .1 + o * .2, 0)])
    # сердцевина, чтобы сквозь ель не было видно ствол
    rings = [(zb - .02 * H, .10 * r0), (zb + .05 * H, .26 * r0), (H * .5, .17 * r0), (H * .8, .075 * r0), (H * .97, .015 * r0)]
    put(m, "Needles", sweep_round([ax(z) for z, _ in rings], [(a, b) for a, b in sec[:]], [r for _, r in rings]), smooth=True)
    M = Matrix.Translation(ax(H * .93)) @ Matrix.Rotation(R(-90), 4, 'Y')
    paw(G, M, [(0, r0 * .07, r0 * .05, r0 * .09), (H * .035, r0 * .05, r0 * .03, r0 * .06), (H * .085, 0, 0, 0)])
    crown_normals(G, ax, H, zb, r0, 0.55)
    crown_normals(S, ax, H, zb, r0, 2.2)
    put(m, "Needles", G, smooth=True)
    if S.faces: put(m, "Snow", S, smooth=True)
    drift(m, tr * 8 + 1, seed, x0)
    done(m, (r0 * 2.2, r0 * 2.2, H), f"Ель {H:g} studs.")

def drift(m, s, seed, x=0.0):
    b = kit_ico(1.0, 2, (s / 2, s * .44, .34 + s * .06))
    for v in b.verts:
        if v.co.z < 0: v.co.z *= 2.2
        v.co.z += .12 * noise.noise(v.co * .9 + Vector((seed, 0, 0)))
    put(m, "Snow", b, (x, .1, -.12), smooth=True)

# ---------------------------------------------------------------- сучья
def limb(m, pts, r0, r1=.25, mat="Bark", k=6, sub=2):
    P = smooth_pts(pts, sub); n = len(P)
    sec = [(r0 * math.cos(2 * math.pi * i / k), r0 * math.sin(2 * math.pi * i / k)) for i in range(k)]
    put(m, mat, sweep_round(P, sec, [1 - (1 - r1) * i / (n - 1) for i in range(n)]), smooth=True)

def twig(bm, a, b, r):
    """тонкая трёхгранная веточка"""
    d = (b - a).normalized(); s = d.cross(Vector((.3, .5, .8))).normalized(); u = d.cross(s)
    v = [bm.verts.new(a + (s * math.cos(i * 2.094) + u * math.sin(i * 2.094)) * r) for i in range(3)]; t = bm.verts.new(b)
    for i in range(3): bm.faces.new((v[i], v[(i + 1) % 3], t))
    bm.faces.new(v[::-1])

def bare(m, H, r, seed, mat, spread, first, count, up=.8, twigs=5, lean=.04, snow=True, length=.36):
    """лиственное дерево зимой: ствол, сучья, тонкие ветки"""
    q = random.Random(seed); T = bmesh.new()
    tr = [Vector((0, 0, -1.2)), Vector((0, 0, .3)), Vector((lean * H * .4, q.uniform(-.3, .3), H * .35)), Vector((lean * H * .6, q.uniform(-.5, .5), H * .68)), Vector((lean * H, q.uniform(-.4, .4), H))]
    limb(m, tr, r * 1.25, .1, mat, 8, 3)
    P = smooth_pts(tr, 6)
    at = lambda z: on(P, z)
    ends = []
    for i in range(count):
        t = i / max(1, count - 1); z = H * (first + (.93 - first) * t); p = at(z).copy()
        a = i * 2.4 + q.uniform(-.4, .4); L = H * length * spread * (1 - .68 * t) * q.uniform(.8, 1.15)
        d = Vector((math.cos(a), math.sin(a), 0)); e = p + d * L * .75 + Vector((0, 0, up * L * .8)); c = p + d * L * .42 + Vector((0, 0, up * L * .28))
        rr = r * (.42 - .22 * t); limb(m, [p, c, e], rr, .3, mat if rr > .16 else "Bark", 5, 2)
        for k in range(twigs):
            u = .35 + .65 * (k + .5) / twigs; b = c.lerp(e, (u - .42) / .58) if u > .42 else p.lerp(c, u / .42)
            sd = -1 if k % 2 else 1; s = d.cross(Vector((0, 0, 1))) * sd
            g = (d * .6 + s * q.uniform(.5, 1) + Vector((0, 0, q.uniform(.1, .9)))).normalized()
            f = b + g * L * q.uniform(.28, .45); twig(T, b, f, rr * .36)
            g2 = (g + Vector((q.uniform(-.6, .6), q.uniform(-.6, .6), .3))).normalized(); bb = b.lerp(f, .45); twig(T, bb, bb + g2 * L * .22, rr * .2)
        if snow: ends.append((c, e, rr))
    if mat == "BirchBark":      # тёмные чечевички на бересте
        for i in range(16):
            z = H * (.03 + .72 * q.random()); p = at(z); a = q.uniform(0, 6.28); rr = r * 1.25 * (1 - .9 * max(0, z / H)) ; w = rr * .75
            o = Vector((math.cos(a), math.sin(a), 0)); u = Vector((-o.y, o.x, 0)); h = .09 + .1 * q.random()
            v = [T.verts.new(p + o * (rr * 1.03) + u * x + Vector((0, 0, y))) for x, y in ((-w, 0), (0, -h), (w, 0), (0, h))]; b = T.verts.new(p + o * rr * 1.13); c = T.verts.new(p + o * rr * .6)
            for k in range(4): T.faces.new((v[k], v[(k + 1) % 4], b)); T.faces.new((v[(k + 1) % 4], v[k], c))
    put(m, "Bark", T, smooth=False)
    if snow:
        S = bmesh.new()
        for c, e, rr in ends:
            d = e - c; ln = Vector((d.x, d.y, 0)).length
            M = Matrix.Translation(c) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z') @ Matrix.Rotation(-math.atan2(d.z, ln), 4, 'Y')
            L = d.length; w = rr * 1.0 + .06
            paw(S, M, [(.02, w * .7, rr + .12, .14 + rr * .5), (L * .5, w, rr * .8 + .14, .16 + rr * .5), (L * .9, 0, rr * .4 + .04, 0)])
        put(m, "Snow", S, smooth=True)
    drift(m, r * 7 + 1.4, seed)

# ---------------------------------------------------------------- сосна: голый ствол и пышные подушки хвои
def pine(m, H, r, seed, crown, clumps, size, lean=.0, wind=0.0):
    q = random.Random(seed)
    tr = [Vector((0, 0, -1.2)), Vector((0, 0, .3)), Vector((lean * H * .25, .3, H * .4)), Vector((lean * H * .7, -.3, H * .72)), Vector((lean * H, 0, H * .94))]
    limb(m, tr, r * 1.25, .28, "PineBark", 9, 4)
    P = smooth_pts(tr, 6); at = lambda z: on(P, z)
    for i in range(3):      # сухие сучки ниже кроны
        p = at(H * (crown - .16 + .05 * i)); a = q.uniform(0, 6.28); limb(m, [p, p + Vector((math.cos(a) * 1.6, math.sin(a) * 1.6, .3)), p + Vector((math.cos(a) * 2.6, math.sin(a) * 2.6, -.1))], r * .22, .4, "PineBark", 5, 1)
    for i in range(clumps):
        t = i / (clumps - 1); z = H * (crown + (.95 - crown) * t); p = at(z)
        a = i * 2.4 + q.uniform(-.3, .3); L = size * (1.25 - .95 * t) * q.uniform(.8, 1.15) if i < clumps - 1 else 0
        c = p + Vector((math.cos(a) * L + wind * size * (1 - .3 * t), math.sin(a) * L, L * .34 + .4)); s = size * (1 - .38 * t) * q.uniform(.85, 1.1)
        if L: limb(m, [p - Vector((0, 0, s * .25)), p.lerp(c, .5) - Vector((0, 0, s * .12)), c], r * (.42 - .16 * t), .4, "PineBark", 5, 1)
        b = kit_ico(1.0, 2, (s, s * .88, s * .46))
        for v in b.verts:
            d = v.co.normalized()
            v.co += d * s * (.20 * noise.noise(v.co * (2.1 / s) + Vector((seed + i, 0, 0))) + q.uniform(-.09, .11))
            if v.co.z < -s * .2: v.co.z = -s * .2 + (v.co.z + s * .2) * .35
        lay = b.verts.layers.float_vector.new("sn")       # нормали шапки хвои — как у гладкого эллипсоида
        for v in b.verts: v[lay] = Vector((v.co.x / s ** 2, v.co.y / (s * .88) ** 2, v.co.z / (s * .46) ** 2 + .25 / s)).normalized()
        sn = snow_on(b, s, .34, seed + i, cuts=0, depth=2.0)
        rot = (0, 0, q.uniform(0, 6.28)); put(m, "Needles", b, c, rot, smooth=True); put(m, "Snow", sn, c, rot, smooth=True)
    drift(m, r * 8 + 1.5, seed)
    done(m, (size * 4, size * 4, H), f"Сосна {H:g} studs.")

# ---------------------------------------------------------------- все деревья
def trees():
    fir("FirYoungA", 8, 5, 7, 2.5, 11, base=.10, snow=.75)
    fir("FirYoungB", 11, 6, 7, 2.7, 12, base=.09, snow=.55, droop=.22)
    fir("FirMidA", 20, 7, 8, 5.0, 21, snow=.7)
    fir("FirMidB", 24, 8, 8, 5.0, 22, base=.10, snow=.9, droop=.46, heavy=1.25)
    fir("FirMidC", 22, 7, 9, 6.0, 23, base=.18, snow=.6, gap=.08, shape=.7)
    fir("FirTallA", 34, 9, 8, 6.8, 31, base=.12, snow=.7)
    fir("FirTallB", 38, 11, 7, 5.2, 32, base=.07, snow=.85, droop=.55, shape=.6, heavy=1.15)
    fir("FirTallC", 32, 8, 10, 7.8, 33, base=.2, snow=.6, gap=.08, shape=.75)
    fir("FirGiantA", 52, 12, 9, 10.0, 41, base=.15, snow=.65)
    fir("FirGiantB", 58, 13, 8, 8.6, 42, base=.1, snow=.8, droop=.5, shape=.7)
    fir("FirLean", 27, 8, 7, 5.6, 51, snow=.6, lean=.17, gap=.08)
    fir("FirBent", 24, 8, 8, 4.6, 52, base=.17, snow=1.0, droop=.62, bend=.85, heavy=1.5, shape=.65)
    m = "FirTwin"; fir(m, 31, 8, 7, 5.4, 61, x0=-2.1, lean=-.05, snow=.7); fir(m, 25, 7, 7, 4.8, 62, x0=2.3, lean=.07, snow=.6); done(m, (17, 12, 31), "Две ели от одного корня.")
    # сухостой: ель без хвои
    m = "FirDead"; q = random.Random(71); H = 29
    limb(m, [(0, 0, -1.2), (0, 0, .3), (.5, .2, H * .5), (.2, -.2, H)], .85, .12, "DeadBark", 8, 3); T = bmesh.new()
    for i in range(34):
        z = H * (.16 + .8 * i / 34); a = i * 2.4 + q.uniform(-.4, .4); L = (1 - z / H * .85) * q.uniform(2.2, 5.6) * (0.35 if q.random() < .3 else 1)
        p = Vector((.5 * math.sin(math.pi * z / H), 0, z)); d = Vector((math.cos(a), math.sin(a), -.22))
        e = p + d * L; twig(T, p, e, .17)
        for k in (.45, .7): b = p.lerp(e, k); twig(T, b, b + (d + d.cross(Vector((0, 0, 1))) * q.choice((-1, 1))).normalized() * L * .3 + Vector((0, 0, -.2)), .07)
    put(m, "DeadBark", T, smooth=False); drift(m, 7, 71); done(m, (11, 11, H), "Сухая ель без хвои.")
    # бурелом: сломанный ствол
    m = "FirBroken"; q = random.Random(81)
    limb(m, [(0, 0, -1.2), (0, 0, .4), (.2, .1, 6), (.3, .2, 10.2)], 1.15, .8, "Bark", 10, 2)
    for i in range(7): a = i * .9; twigb = bmesh.new(); twig(twigb, Vector((.3 + .55 * math.cos(a), .2 + .55 * math.sin(a), 9.8)), Vector((.3 + .5 * math.cos(a), .2 + .5 * math.sin(a), 10.8 + q.uniform(0, 2.2))), .36); put(m, "LightWood", twigb)
    limb(m, [(.6, .1, 9.6), (6.5, .6, 6.2), (13, 1, 2.4), (19, 1.4, .3)], .85, .25, "Bark", 8, 2)
    G, S = bmesh.new(), bmesh.new()
    for i in range(26):
        u = .34 + .64 * i / 26; p = Vector((.6 + 18.4 * u, .1 + 1.3 * u, 9.6 - 9.3 * u)); L = 4.2 * (1.12 - u) * q.uniform(.8, 1.2) + .7
        M = Matrix.Translation(p) @ Matrix.Rotation(R(27), 4, 'Y') @ Matrix.Rotation(i * 2.4, 4, 'X') @ Matrix.Rotation(R(-52), 4, 'Y')
        W = L * .34; paw(G, M, [(0, W * .4, .1, .2), (L * .45, W, .2, W * .4), (L * .62, W * .6, .15, W * .25), (L * .78, W * .65, .1, W * .25), (L, 0, 0, 0)])
        if i * 2.4 % 6.28 < 2.6: paw(S, M, [(L * .12, W * .4, .3, .3), (L * .5, W * .7, .42, W * .4 + .2), (L * .9, 0, .12, 0)])
    put(m, "Needles", G, smooth=True); put(m, "Snow", S, smooth=True); drift(m, 9, 81); drift(m, 9, 82, 16)
    done(m, (24, 9, 13), "Сломанная бурей ель, верх лежит на снегу.")
    pine("PineTallA", 44, 1.15, 91, .56, 8, 5.2, lean=.03)
    pine("PineTallB", 36, 1.05, 92, .48, 7, 5.6, lean=.10, wind=.35)
    pine("PineLow", 22, .95, 93, .42, 6, 4.6, lean=.16, wind=.5)
    bare("BirchA", 30, .62, 101, "BirchBark", .85, .30, 13, up=1.25); done("BirchA", (15, 15, 30), "Берёза.")
    bare("BirchB", 23, .46, 102, "BirchBark", .9, .28, 10, up=1.0, lean=.12); done("BirchB", (14, 14, 23), "Тонкая берёза с наклоном.")
    bare("OakBare", 26, 1.15, 103, "Bark", 1.35, .24, 11, up=.62, twigs=6); done("OakBare", (24, 24, 26), "Старое раскидистое дерево.")
    bare("Larch", 34, .72, 104, "PineBark", .62, .14, 22, up=.12, twigs=4, lean=.01, length=.40); done("Larch", (16, 16, 34), "Лиственница без хвои.")
    m = "BushBare"; q = random.Random(111); T = bmesh.new()
    for i in range(9):
        a = i * 2.4; e = Vector((math.cos(a) * 1.8, math.sin(a) * 1.8, q.uniform(2.6, 4.4))); b = Vector((math.cos(a) * .3, math.sin(a) * .3, -.3)); twig(T, b, e, .13)
        for k in (.4, .6, .8): p = b.lerp(e, k); twig(T, p, p + Vector((q.uniform(-1, 1), q.uniform(-1, 1), q.uniform(.5, 1.2))), .06)
    put(m, "Bark", T); drift(m, 4.4, 111); done(m, (5, 5, 4.4), "Голый куст.")

# ---------------------------------------------------------------- камни
def stone(m, size, sc, seed, loc=(0, 0, 0), rot=(0, 0, 0), sub=3, rough=1.0, flat=.5, snow=.48):
    b = kit_ico(1.0, sub, (size * sc[0], size * sc[1], size * sc[2])); q = random.Random(seed)
    # сколы: плоскости срезают шар, остаются крупные грани
    cuts = [(Vector((q.gauss(0, 1), q.gauss(0, 1), q.gauss(.15, .8))).normalized(), q.uniform(.62, .9)) for _ in range(11)]
    for v in b.verts:
        u = Vector((v.co.x / sc[0], v.co.y / sc[1], v.co.z / sc[2])) / size
        for n, d in cuts:
            e = u.dot(n) - d
            if e > 0: u -= n * e
        u *= 1 + rough * (.10 * noise.noise(u * 1.7 + Vector((seed, 0, 0))) + .05 * noise.noise(u * 5 + Vector((0, seed, 0))))
        v.co = Vector((u.x * sc[0], u.y * sc[1], u.z * sc[2])) * size
        v.co.z = max(v.co.z, -size * sc[2] * flat)
    sn = snow_on(b, size, snow, seed, cuts=1 if sub < 3 else 0, depth=1.5)
    L = (loc[0], loc[1], loc[2] + size * sc[2] * flat * .7)
    put(m, "Rock", b, L, rot, smooth=True); put(m, "Snow", sn, L, rot, smooth=True)

def rocks():
    def ends(m, size, note, s): drift(m, s, len(m) * 1.7 + s); done(m, size, note)
    stone("StoneA", 4, (1.3, 1.0, .85), 5); stone("StoneA", 1.7, (1.1, 1, .8), 6, (5.2, -1.4, 0), sub=2); ends("StoneA", (13, 9, 6), "Валун с камнем поменьше.", 12)
    stone("StoneB", 5.2, (1.5, 1.0, .5), 7, rot=(R(14), R(-9), 0)); ends("StoneB", (16, 11, 6), "Плоская наклонная плита.", 15)
    stone("StoneC", 4.2, (.75, .7, 1.75), 8, rot=(R(6), R(9), 0)); stone("StoneC", 2.6, (.8, .8, 1.3), 9, (3.6, 1.0, 0), (R(-8), R(14), 0), 2); ends("StoneC", (12, 8, 12), "Скальный зуб.", 11)
    for i, (x, y, s) in enumerate(((0, 0, 2.6), (3.9, 1.2, 1.7), (-3.4, 1.6, 1.5), (1.4, -3.2, 1.3), (-2.4, -2.4, 1.0), (5.6, -1.8, .9))): stone("StoneD", s, (1.2, 1, .8), 20 + i, (x, y, 0), (0, 0, i), 2)
    ends("StoneD", (13, 9, 4), "Россыпь камней.", 13)
    for i, (x, y, z, s, a) in enumerate(((0, 0, 0, 6.2, 0), (4.6, 1.6, 0, 4.4, 10), (-4.4, 2.2, 0, 4.8, -8), (.6, 1.8, 5.2, 3.6, 5))): stone("StoneE", s, (1.0, .9, 1.05), 31 + i, (x, y, z), (0, R(a), i), 3 if i == 0 else 2)
    ends("StoneE", (20, 14, 13), "Скальный выход.", 21)
    stone("StoneF", 3.2, (1.0, 1.2, .9), 41, (-1.8, 0, 0), (0, R(-7), 0)); stone("StoneF", 3.2, (.9, 1.15, .9), 42, (3.4, .3, 0), (0, R(12), 0)); ends("StoneF", (13, 9, 5), "Расколотый валун.", 12)

kit.PALETTE["PineBark"] = ((150, 92, 58), "Wood"); kit.PALETTE["BirchBark"] = ((206, 200, 188), "Wood"); kit.PALETTE["DeadBark"] = ((118, 108, 100), "Wood")
trees(); rocks()
finish("Forest", "Forest.blend")
