# Места у дороги (ТЗ 5.2). Запуск: blender --background --python place_models.py -- Models\Places [render]
# 1 единица = 1 stud, перед (вход) смотрит в -Y — к дороге; низ на z = 0. Внутрь изб, пещеры и заправки можно зайти.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
R = math.radians
PI = math.pi

def log(m, a, b, r=0.6, mat="Wood", n=8):
    """бревно от точки a до точки b"""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.to_track_quat('Z', 'Y').to_euler()
    put(m, mat, cyl(r, d.length, n, bevel=0.06), (a + b) / 2, q, smooth=True)

def roof(m, W, D, top, ang, over=1.4, mat="DarkWood", seed=1.0):
    """двускатная крыша, конёк вдоль X; W, D — размеры стен"""
    half = D / 2 + over
    sl = half / math.cos(R(ang))
    for sy in (-1, 1):
        rise = half * math.tan(R(ang))
        c = Vector((0, sy * half / 2, top + (D / 2) * math.tan(R(ang)) - rise / 2 + 0.35))
        n = Vector((0, sy * math.sin(R(ang)), math.cos(R(ang))))
        put(m, mat, box(W + over * 2, sl + 0.35, 0.6, 0.08), c, (R(-sy * ang), 0, 0))
        put(m, "Snow", snowslab(W + over * 2 + 0.3, sl + 0.5, 0.75, seed * 3 + sy), c + n * 0.62, (R(-sy * ang), 0, 0), smooth=True)

def window(m, loc, w, h, rotz=0.0):
    """окно в плоскости XZ: светится, с рамой"""
    M = Matrix.Translation(Vector(loc)) @ Euler((0, 0, rotz)).to_matrix().to_4x4()
    def at(x, y, z): return M @ Vector((x, y, z))
    put(m, "Window", box(w, 0.15, h), at(0, 0, 0), (0, 0, rotz))
    for s in (-1, 1):
        put(m, "LightWood", box(0.35, 0.7, h + 0.7, 0.05), at(s * (w / 2 + 0.12), 0, 0), (0, 0, rotz))
        put(m, "LightWood", box(w + 0.6, 0.72, 0.35, 0.05), at(0, 0, s * (h / 2 + 0.12)), (0, 0, rotz))
    put(m, "LightWood", box(0.16, 0.3, h), at(0, 0, 0), (0, 0, rotz))
    put(m, "LightWood", box(w, 0.28, 0.16), at(0, 0, 0), (0, 0, rotz))

def lantern(m, loc, s=1.0):
    x, y, z = loc
    put(m, "Window", box(0.8 * s, 0.8 * s, 1.0 * s), loc)
    for k in (-1, 1):
        put(m, "Iron", box(1.1 * s, 1.1 * s, 0.16 * s, 0.04), (x, y, z + k * 0.56 * s))
        for q in (-1, 1):
            put(m, "Iron", box(0.12 * s, 0.12 * s, 1.1 * s), (x + k * 0.42 * s, y + q * 0.42 * s, z))
    put(m, "Iron", torus(0.22 * s, 0.05 * s, 10, 4), (x, y, z + 0.82 * s), (PI / 2, 0, 0), smooth=True)

def loft(rings):
    """тело по кольцам [(y, z, rx, rz)], 16 граней, ось Y"""
    n = 16
    bm = bmesh.new()
    rr = [[bm.verts.new((math.cos(2 * PI * k / n) * rx, y, z + math.sin(2 * PI * k / n) * rz)) for k in range(n)] for y, z, rx, rz in rings]
    for a, b in zip(rr, rr[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rr[0]); bm.faces.new(list(reversed(rr[-1])))
    return bm

# ================================================================ 1. Изба охотника
def hunter_hut():
    m = "HunterHut"
    W, D, rows, st = 22.0, 18.0, 9, 1.08
    z0 = 0.95
    put(m, "DarkWood", box(W - 0.4, D - 0.4, 0.5, 0.05), (0, 0, 0.25))
    r = 0.6
    for i in range(rows):
        z = z0 + i * st
        e = 0.9                                   # концы брёвен торчат за угол
        dz = st / 2                               # стены «в лапу»: соседние ряды сдвинуты на полбревна
        log(m, (-W / 2 - e, D / 2, z), (W / 2 + e, D / 2, z), r)
        if i < 7:
            log(m, (-W / 2 - e, -D / 2, z), (-2.9, -D / 2, z), r)
            log(m, (2.9, -D / 2, z), (W / 2 + e, -D / 2, z), r)
        else:
            log(m, (-W / 2 - e, -D / 2, z), (W / 2 + e, -D / 2, z), r)
        for sx in (-1, 1):
            zz = z + dz
            if 2 <= i <= 4:
                log(m, (sx * W / 2, -D / 2 - e, zz), (sx * W / 2, -2.2, zz), r)
                log(m, (sx * W / 2, 2.2, zz), (sx * W / 2, D / 2 + e, zz), r)
            else:
                log(m, (sx * W / 2, -D / 2 - e, zz), (sx * W / 2, D / 2 + e, zz), r)
    top = z0 + (rows - 1) * st + st / 2
    for sx in (-1, 1):
        log(m, (sx * W / 2, -D / 2 - 0.9, 0.5), (sx * W / 2, D / 2 + 0.9, 0.5), 0.5)      # нижний венец
        window(m, (sx * W / 2, 0, z0 + 3.5 * st), 4.0, 2.9, PI / 2)
    # косяк двери и открытая дверь
    for sx in (-1, 1):
        put(m, "LightWood", box(0.5, 1.5, 7.6, 0.06), (sx * 2.85, -D / 2, 0.5 + 3.8))
    put(m, "LightWood", box(6.4, 1.5, 0.5, 0.06), (0, -D / 2, 8.05))
    dc = Vector((3.1, -D / 2 - 0.9, 0))
    a = R(-70)
    put(m, "DoorGreen", box(5.0, 0.35, 7.2, 0.06), dc + Vector((math.cos(a) * 2.5, math.sin(a) * 2.5, 4.2)), (0, 0, a))
    for z in (2.0, 6.4):
        put(m, "Iron", box(4.4, 0.5, 0.35, 0.04), dc + Vector((math.cos(a) * 2.3, math.sin(a) * 2.3, z)), (0, 0, a))
    put(m, "Gold", sphere(0.25, 8, 6), dc + Vector((math.cos(a) * 4.5 - 0.3, math.sin(a) * 4.5 - 0.1, 4.1)), smooth=True)
    # крыша, фронтоны
    ang = 34
    roof(m, W + 1.2, D, top + 0.4, ang, 1.5, seed=2.0)
    rise = (D / 2) * math.tan(R(ang))
    for sx in (-1, 1):
        put(m, "SignBoard", prism(gable(D / 2, rise + 0.3, D / 2 + 0.4), 0.7), (sx * W / 2, 0, top + 0.2), (0, 0, PI / 2))
        put(m, "Wood", cyl(0.35, 0.9, 10), (sx * (W / 2 + 0.1), 0, top + 2.6), (0, PI / 2, 0), smooth=True)
    # труба
    put(m, "Stone", box(2.2, 2.2, 7.0, 0.2), (6.6, 4.6, top + 5.2))
    put(m, "Stone", box(2.7, 2.7, 0.6, 0.12), (6.6, 4.6, top + 8.8))
    put(m, "Snow", snowcap(2.7, 2.7, 0.45, 3.3), (6.6, 4.6, top + 9.05), smooth=True)
    # рога на задней стене внутри, над стойкой для ружей
    ax, ay, az = 0.6, D / 2 - 0.8, 8.5
    put(m, "DarkWood", prism([(-0.8, 0.9), (0.8, 0.9), (0.55, -0.6), (0, -1.0), (-0.55, -0.6)], 0.3), (ax, ay, az))
    for sx in (-1, 1):
        def q(x, y, z): return (ax + sx * x, ay - y, az + z)
        put(m, "Antler", tube([q(0.2, 0.15, 0.2), q(1.1, 0.55, 0.5), q(1.9, 0.65, 1.2), q(2.0, 0.55, 1.9)], 0.15, 6), smooth=True)
        put(m, "Antler", tube([q(1.1, 0.55, 0.5), q(1.2, 0.75, 1.4)], 0.11, 6), smooth=True)
        put(m, "Antler", tube([q(1.8, 0.65, 1.0), q(2.6, 0.75, 1.4)], 0.11, 6), smooth=True)
    # крыльцо, фонарь, лыжи, дрова под навесом снега
    put(m, "DarkWood", box(7.0, 3.0, 0.4, 0.06), (0, -D / 2 - 2.2, 0.2))
    put(m, "Iron", tube([(-4.2, -D / 2 - 0.5, 7.4), (-4.2, -D / 2 - 1.7, 7.4), (-4.2, -D / 2 - 1.8, 7.0)], 0.09, 6), smooth=True)
    lantern(m, (-4.2, -D / 2 - 1.8, 6.1), 1.0)
    for k, dx in enumerate((-8.2, -7.2)):
        put(m, "Red", box(0.5, 0.16, 8.2, 0.05), (dx, -D / 2 - 1.1, 4.1), (R(-7), R(3 - 6 * k), 0))
    for row in range(4):
        for k in range(6 - row % 2):
            log(m, (6.0 + k * 0.95 + (row % 2) * 0.47, -D / 2 - 0.7, 0.5 + row * 0.82), (6.0 + k * 0.95 + (row % 2) * 0.47, -D / 2 - 2.9, 0.5 + row * 0.82), 0.45, "Bark", 7)
    put(m, "Snow", snowcap(6.4, 2.6, 0.6, 5.0), (8.5, -D / 2 - 1.8, 3.35), smooth=True)
    put(m, "Snow", snowcap(9.0, 3.2, 1.2, 6.1), (-8.0, D / 2 + 2.1, 0), smooth=True)
    put(m, "Snow", snowcap(3.6, 6.0, 1.0, 7.1), (W / 2 + 2.3, 5.0, 0), smooth=True)
    # внутри: печка, кровать, стол, табурет, полка, стойка для ружей, шкура
    fx, fy = 6.6, 5.6
    put(m, "Iron", box(3.4, 2.8, 3.0, 0.25), (fx, fy, 2.4))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Iron", cyl(0.18, 0.7, 6), (fx + sx * 1.3, fy + sy * 1.0, 0.75))
    put(m, "Ember", box(1.7, 0.2, 1.1), (fx, fy - 1.36, 2.1))
    for k in range(4):
        put(m, "Coal", box(0.12, 0.2, 1.2), (fx - 0.6 + k * 0.4, fy - 1.46, 2.1))
    put(m, "Iron", cyl(0.5, top + 3.5 - 3.8, 12), (fx, 4.9, (top + 3.5 + 3.8) / 2), smooth=True)
    put(m, "LightWood", box(5.0, 8.6, 0.7, 0.08), (-7.6, 3.4, 1.5))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "LightWood", box(0.5, 0.5, 2.8 if sy > 0 else 2.0, 0.05), (-7.6 + sx * 2.2, 3.4 + sy * 4.0, 0.5 + (1.4 if sy > 0 else 1.0)))
    put(m, "White", box(4.6, 8.0, 0.6, 0.2), (-7.6, 3.4, 2.1), smooth=False)
    put(m, "Red", box(4.9, 5.4, 0.5, 0.2), (-7.6, 2.0, 2.35))
    put(m, "White", box(3.4, 1.7, 0.6, 0.25), (-7.6, 6.4, 2.6))
    put(m, "LightWood", box(5.4, 3.4, 0.4, 0.06), (0.6, 5.6, 3.1))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "DarkWood", box(0.35, 0.35, 2.5), (0.6 + sx * 2.3, 5.6 + sy * 1.3, 1.7))
    put(m, "LightWood", cyl(0.95, 0.3, 12), (0.2, 2.4, 2.2))
    for k in range(3):
        log(m, (0.2 + math.cos(k * 2.1) * 0.8, 2.4 + math.sin(k * 2.1) * 0.8, 0.45), (0.2 + math.cos(k * 2.1) * 0.5, 2.4 + math.sin(k * 2.1) * 0.5, 2.1), 0.13, "DarkWood", 6)
    lantern(m, (-0.9, 5.9, 3.85), 0.8)
    put(m, "Steel", cyl(0.3, 0.6, 10), (1.7, 5.2, 3.6), smooth=True)
    for z in (5.0, 6.6):
        put(m, "DarkWood", box(6.0, 0.3, 0.3, 0.04), (0.6, D / 2 - 0.75, z))
        for k in range(3):
            put(m, "DarkWood", box(0.22, 0.8, 0.22), (-1.4 + k * 2.0, D / 2 - 1.1, z + 0.2))
    put(m, "WolfFur", lumpy(cyl(2.6, 0.12, 14), 0.05, 1.0), (0.4, -2.6, 0.58))
    TARGET[m] = (W + 3.4, D + 5, 20)
    NOTES[m] = "Изба охотника 22x18: вход 5.4 studs спереди, внутри печь (HunterHut_Ember — Fire/Campfire), кровать, стол, стойка для ружья на задней стене. Окна — Neon."
    AUDIT_SKIP[m] = {"floating"}

# ================================================================ 2. Ледяная пещера
def ice_cave():
    m = "IceCave"
    L0, L1, na = -15.0, 13.0, 20
    def prof(y, grow):
        if y < 0:
            return 1.0 + 0.16 * (y / L0) ** 2, 1.0
        t = min(y / (L1 + grow), 1.0)
        k = math.sqrt(max(1 - t * t, 0.0))
        return k, k
    def shell(ri, ro, ngrow, amp_in, amp_out, seed, y0):
        bm = bmesh.new()
        ny = 16
        def grid(rad, grow, amp, sd):
            g = []
            for i in range(ny + 1):
                y = y0 + (L1 + grow - y0) * i / ny
                kx, kz = prof(y, grow)
                if i == ny: kx = kz = 0.02
                row = []
                for j in range(na + 1):
                    a = PI * j / na
                    p = Vector((math.cos(a) * rad * kx * 1.12, y, math.sin(a) * rad * kz))
                    d = noise.noise(p * 0.22 + Vector((sd, sd * 0.5, 0))) * amp + noise.noise(p * 0.6 + Vector((0, sd, 0))) * amp * 0.5
                    dirv = Vector((math.cos(a), 0, math.sin(a)))
                    p += dirv * d * min(1.0, kx * 2)
                    if j in (0, na): p.z = 0.0
                    p.z = max(p.z, 0.0)
                    row.append(bm.verts.new(p))
                g.append(row)
            return g
        A, B = grid(ri, 0.0, amp_in, seed), grid(ro, ngrow, amp_out, seed + 9)
        for i in range(ny):
            for j in range(na):
                bm.faces.new((A[i][j], A[i][j + 1], A[i + 1][j + 1], A[i + 1][j]))
                bm.faces.new((B[i][j], B[i + 1][j], B[i + 1][j + 1], B[i][j + 1]))
            for j in (0, na):
                bm.faces.new((A[i][j], A[i + 1][j], B[i + 1][j], B[i][j]))
        for j in range(na):
            bm.faces.new((A[0][j], B[0][j], B[0][j + 1], A[0][j + 1]))
            bm.faces.new((A[ny][j], A[ny][j + 1], B[ny][j + 1], B[ny][j]))
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        return bm
    put(m, "Ice", shell(9.0, 11.2, 1.8, 0.9, 0.3, 2.0, L0 - 0.8))
    rock = shell(10.6, 14.2, 4.6, 0.2, 2.2, 5.0, L0)
    put(m, "Snow", snow_on(rock, 11.0, 0.5, 4.0, cuts=1, depth=1.0), smooth=True)
    put(m, "Rock", rock)
    # пол изо льда, валуны у входа
    fl = cyl(1.0, 0.3, 28); bmesh.ops.scale(fl, vec=(9.6, 14.5, 1), verts=fl.verts)
    put(m, "Ice", fl, (0, -1.0, 0.12))
    for (x, y, s, sd) in [(-13.2, -15.0, 3.6, 1), (13.0, -14.0, 3.0, 2), (-15.6, -10.5, 2.2, 3), (15.0, -17.5, 1.7, 4), (16.0, 2.0, 3.0, 6)]:
        rk = rock_mesh(s, (1.1, 1, 0.9), sd, 2)
        put(m, "Snow", snow_on(rk, s, 0.6, sd), (x, y, 0), smooth=True)
        put(m, "Rock", rk, (x, y, 0))
    # сосульки
    random.seed(11)
    for i in range(26):
        a = R(random.uniform(40, 140)); y = random.uniform(-15.2, 7.5)
        k = prof(y, 0)
        x, z = math.cos(a) * 8.9 * k[0] * 1.12, math.sin(a) * 8.9 * k[1]
        h = random.uniform(1.2, 3.4) * (1.2 if y < -12 else 1.0)
        put(m, "Ice", cyl(0.06, h + 1.6, 6, r2=random.uniform(0.3, 0.6)), (x, y, z - h / 2 + 0.8), smooth=True)
    # кристаллы: стоят пучками вдоль стен и в глубине
    for (cx, cy, s) in [(-5.6, 4.5, 1.2), (5.8, 2.0, 1.0), (0.6, 9.2, 1.5), (-6.8, -5.0, 0.8), (6.9, -7.5, 0.7)]:
        for k in range(5):
            a = k * 1.26 + cx
            h = s * random.uniform(1.7, 3.6)
            rr = s * 0.34
            t = Vector((math.cos(a) * 0.34, math.sin(a) * 0.34, 1)).normalized() if k else Vector((0, 0, 1))
            q = t.to_track_quat('Z', 'Y').to_euler()
            base = Vector((cx + math.cos(a) * s * 0.45 * (k > 0), cy + math.sin(a) * s * 0.45 * (k > 0), 0.1))
            put(m, "Crystal", cyl(rr, h, 6), base + t * h / 2, q)
            put(m, "Crystal", cyl(rr, rr * 1.7, 6, r2=0.02), base + t * (h + rr * 0.85), q)
        put(m, "Rock", rock_mesh(s * 1.1, (1.2, 1.2, 0.5), cx + 20, 1), (cx, cy, 0))
    TARGET[m] = (36, 36, 16)
    NOTES[m] = "Пещера: вход 20 studs спереди, глубина 28. Кристаллы IceCave_Crystal — Neon, нужен PointLight внутри."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 3. Рыбацкая лунка
def fishing_hole():
    m = "FishingHole"
    ring = cyl(9.0, 0.4, 32); bmesh.ops.scale(ring, vec=(1.25, 1.0, 1), verts=ring.verts)
    put(m, "Ice", ring, (0, 0, 0.2))
    put(m, "Water", cyl(1.7, 0.1, 22), (0, -3.4, 0.43))
    put(m, "Snow", lumpy(torus(2.05, 0.42, 26, 8), 0.16, 1.2, 3.0, keep_bottom=False), (0, -3.4, 0.5), smooth=True)
    # палатка рыбака: четыре ската, вход к лунке
    w, h, t = 4.2, 7.6, 1.2
    B = [(-w, 0), (w, 0), (w, w * 2), (-w, w * 2)]
    T = [(-t, w - t), (t, w - t), (t, w + t), (-t, w + t)]
    cy = 0.6
    def panel(pts, mat, th=0.16):
        bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in pts]); bm.normal_update()
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=th); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        put(m, mat, bm)
    P = lambda q, z: (q[0], q[1] + cy, z)
    for i in (1, 2, 3):
        j = (i + 1) % 4
        panel([P(B[i], 0.4), P(B[j], 0.4), P(T[j], h), P(T[i], h)], "Red")
    panel([P(T[k], h) for k in range(4)], "White", 0.25)
    for sx in (-1, 1):                              # передние полы откинуты в стороны
        panel([(sx * w, cy, 0.4), (sx * t, w - t + cy, h), (sx * (t - 0.3), w - t + cy, h), (sx * 2.5, cy, 0.4)], "Red")
        panel([(sx * 2.5, cy, 0.4), (sx * (t - 0.3), w - t + cy, h), (sx * 3.2, cy - 0.6, 0.4)], "Yellow", 0.12)
    for i in range(4):
        log(m, P(B[i], 0.4), P(T[i], h + 0.15), 0.14, "DarkWood", 6)
    put(m, "Snow", snowcap(2.9, 2.9, 0.5, 4.4), (0, w + cy, h + 0.1), smooth=True)
    # табурет, удочка на рогатине, ведро с рыбой, бур, фонарь, ящик
    put(m, "LightWood", box(1.9, 1.5, 0.3, 0.05), (-3.3, -2.6, 1.9), (0, 0, 0.3))
    for sx in (-1, 1):
        put(m, "DarkWood", box(0.2, 1.3, 1.5), (-3.3 + sx * 0.7, -2.6 + sx * 0.2, 1.1), (0, 0, 0.3))
    log(m, (2.7, -4.2, 0.3), (2.7, -4.2, 2.3), 0.1, "Wood", 6)
    for sx in (-1, 1):
        log(m, (2.7, -4.2, 2.2), (2.7, -4.2 + sx * 0.4, 2.8), 0.07, "Wood", 6)
    put(m, "LightWood", tube([(5.4, -5.2, 0.5), (2.7, -4.2, 2.5), (0.2, -3.5, 4.2)], 0.09, 6), smooth=True)
    put(m, "Coal", tube([(0.2, -3.5, 4.2), (0.1, -3.42, 2.4), (0, -3.4, 0.45)], 0.025, 4))
    put(m, "BirdRed", sphere(0.2, 8, 6), (0, -3.4, 0.6), smooth=True)
    put(m, "Steel", cyl(0.75, 1.6, 16, r2=0.95), (-5.4, -4.6, 1.2), smooth=True)
    put(m, "Iron", torus(0.95, 0.07, 18, 5), (-5.4, -4.6, 2.0), smooth=True)
    put(m, "Iron", tube([(-6.35, -4.6, 2.0), (-6.2, -4.9, 1.2), (-5.4, -5.6, 1.0), (-4.6, -4.9, 1.2), (-4.45, -4.6, 2.0)], 0.05, 5), smooth=True)
    for k in range(3):
        a = 0.5 + k * 2.1
        c = Vector((-5.4 + math.cos(a) * 0.35, -4.6 + math.sin(a) * 0.35, 2.2))
        put(m, "Blue", sphere(0.3, 10, 6, (0.5, 1.0, 2.4)), c, (0.2, 0.15 * k, a), smooth=True)
        put(m, "Blue", prism([(-0.35, 0.45), (0.35, 0.45), (0, -0.25)], 0.1), c + Vector((0, 0, 0.85)), (0, 0, a))
    log(m, (5.6, 1.0, 0.4), (5.9, 1.6, 5.2), 0.1, "Steel", 6)
    for k in range(7):
        put(m, "Steel", box(1.1, 0.4, 0.08), (5.6 + k * 0.02, 1.0 + k * 0.04, 0.8 + k * 0.28), (0.5, 0, k * 0.9))
    put(m, "Coal", tube([(5.9, 1.6, 5.2), (6.6, 1.6, 5.2), (6.6, 1.7, 5.9)], 0.12, 6), smooth=True)
    lantern(m, (3.4, 1.0, 1.05), 1.0)
    put(m, "Olive", box(2.2, 1.4, 1.2, 0.1), (-6.2, -0.9, 1.0), (0, 0, 0.4))
    put(m, "Snow", snowcap(5, 3, 0.8, 9.0), (8.2, 4.8, 0.2), smooth=True)
    put(m, "Snow", snowcap(4, 3, 0.7, 8.0), (-8.0, 4.0, 0.2), smooth=True)
    TARGET[m] = (23, 19, 8.6)
    NOTES[m] = "Лунка: вода FishingHole_Water (подсказка «Fish»), палатка, удочка, ведро с рыбой."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 4. Вышка
def watchtower():
    m = "Watchtower"
    H, b, t = 26.0, 6.6, 4.8
    def leg(sx, sy, z):
        k = b + (t - b) * z / H
        return Vector((sx * k, sy * k, z))
    for sx in (-1, 1):
        for sy in (-1, 1):
            log(m, leg(sx, sy, 0), leg(sx, sy, H), 0.6, "Wood", 10)
            put(m, "Snow", snowcap(3.0, 3.0, 0.8, sx + sy * 2 + 5), (sx * b, sy * b, 0), smooth=True)
    lv = [0.8, 9.2, 17.6, 25.2]
    for k in range(3):
        for (p, q) in [((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))]:
            front = p == (-1, -1) and q == (1, -1)
            log(m, leg(*p, lv[k + 1]), leg(*q, lv[k + 1]), 0.35, "Wood", 7)
            if not front:
                log(m, leg(*p, lv[k] + 0.6), leg(*q, lv[k + 1] - 0.6), 0.26, "DarkWood", 7)
                log(m, leg(*q, lv[k] + 0.6), leg(*p, lv[k + 1] - 0.6), 0.26, "DarkWood", 7)
    put(m, "DarkWood", box(14, 14, 0.6, 0.06), (0, 0, H))
    # перила; спереди проём под лестницу
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Wood", cyl(0.4, 10.4, 10, bevel=0.06), (sx * 6.4, sy * 6.4, H + 5.4), smooth=True)
    for z in (1.8, 3.4):
        put(m, "LightWood", box(12.6, 0.35, 0.5, 0.05), (0, 6.4, H + z))
        for s in (-1, 1):
            put(m, "LightWood", box(0.35, 12.6, 0.5, 0.05), (s * 6.4, 0, H + z))
            put(m, "LightWood", box(4.6, 0.35, 0.5, 0.05), (s * 4.1, -6.4, H + z))
    for s in (-1, 1):
        put(m, "LightWood", box(0.4, 0.4, 3.6, 0.05), (s * 1.9, -6.4, H + 1.9))
    # крыша шатром
    put(m, "RoofRed", cyl(11.4, 5.2, 4, r2=0.5), (0, 0, H + 12.8), (0, 0, PI / 4))
    sn = cyl(10.9, 4.9, 4, r2=0.3)
    bmesh.ops.subdivide_edges(sn, edges=sn.edges[:], cuts=3, use_grid_fill=True)
    put(m, "Snow", lumpy(sn, 0.35, 0.5, 2.0), (0, 0, H + 13.5), (0, 0, PI / 4), smooth=True)
    log(m, (0, 0, H + 15), (0, 0, H + 20.4), 0.16, "Iron", 6)
    fl = box(3.4, 0.14, 1.9); bmesh.ops.subdivide_edges(fl, edges=fl.edges[:], cuts=4, use_grid_fill=True)
    for v in fl.verts: v.co.y += math.sin(v.co.x * 2.2) * 0.22
    put(m, "Red", fl, (1.75, 0, H + 19.2), smooth=False)
    # лестница
    lx, y0, y1 = 1.35, -10.4, -7.2
    for s in (-1, 1):
        log(m, (s * lx, y0, 0), (s * lx, y1, H + 2.8), 0.24, "LightWood", 7)
    for k in range(20):
        u = (k + 0.7) / 20
        log(m, (-lx, y0 + (y1 - y0) * u * 0.93, u * H), (lx, y0 + (y1 - y0) * u * 0.93, u * H), 0.17, "LightWood", 6)
    # подзорная труба на треноге и фонарь
    for k in range(3):
        a = k * 2.1 + 0.5
        log(m, (2.6 + math.cos(a) * 1.1, 2.4 + math.sin(a) * 1.1, H + 0.3), (2.6, 2.4, H + 3.4), 0.11, "Iron", 6)
    put(m, "Gold", cyl(0.42, 1.7, 12), (2.6, 1.4, H + 3.95), (PI / 2 - 0.14, 0, 0), smooth=True)
    put(m, "Gold", cyl(0.3, 1.6, 12), (2.6, 3.0, H + 3.7), (PI / 2 - 0.14, 0, 0), smooth=True)
    put(m, "Glass", cyl(0.36, 0.06, 12), (2.6, 0.52, H + 4.07), (PI / 2 - 0.14, 0, 0))
    log(m, (0, 0, H + 8.4), (0, 0, H + 10.4), 0.06, "Iron", 5)
    lantern(m, (0, 0, H + 7.6), 1.3)
    TARGET[m] = (17, 20, 46)
    NOTES[m] = "Вышка: площадка 14x14 на высоте 26, лестница спереди (нужен TrussPart), подзорная труба Watchtower_Gold — подсказка."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 5. Сброшенный груз
def airdrop():
    m = "Airdrop"
    W, D, H = 7.0, 6.0, 5.2
    tl = (R(6), R(-9), R(14))
    M = Matrix.Translation(Vector((0, 0, 0.1))) @ Euler(tl).to_matrix().to_4x4()
    def on(mat, bm, loc, rot=(0, 0, 0), smooth=False):
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4(), verts=bm.verts)
        put(m, mat, bm, M.translation, tl, smooth=smooth)
    on("LightWood", box(W, D, H, 0.1), (0, 0, H / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            on("DarkWood", box(0.7, 0.7, H + 0.2, 0.06), (sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), H / 2))
        for z in (0.35, H - 0.35):
            on("DarkWood", box(W - 0.6, 0.35, 0.6, 0.05), (0, sx * (D / 2 + 0.05), z))
            on("DarkWood", box(0.35, D - 0.6, 0.6, 0.05), (sx * (W / 2 + 0.05), 0, z))
        on("Olive", box(0.7, D + 0.5, H + 0.35, 0.05), (sx * 1.7, 0, H / 2 + 0.05))
    on("Olive", box(W + 0.5, 0.7, H + 0.3, 0.05), (0, 0, H / 2 + 0.03))
    for k in range(3):
        on("RoofRed", box(0.55, 0.12, 2.0, 0.03), (0, -D / 2 - 0.1, H / 2), (0, k * PI / 3, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            on("Iron", torus(0.35, 0.09, 12, 5), (sx * 1.7, sy * 1.9, H + 0.4), (PI / 2, 0, 0), True)
    # купол лёг рядом: широкая просевшая шапка из клиньев
    cx, cy, rad, hh, ng, nv = 5.0, 14.0, 9.5, 5.0, 12, 6
    def dome(a, u):
        rr = rad * math.sin(u * PI / 2) * (1 + 0.06 * math.cos(a * ng))
        z = hh * math.cos(u * PI / 2) * (1 + 0.28 * math.cos(a - 2.0) * u)
        z += noise.noise(Vector((math.cos(a) * rr, math.sin(a) * rr, 1)) * 0.25) * 1.5 * u * (1 - u) * 4
        return Vector((cx + math.cos(a) * rr * 1.1, cy + math.sin(a) * rr, max(z, 0.06) + 0.1))
    for g in range(ng):
        bm = bmesh.new()
        a0, a1 = 2 * PI * g / ng, 2 * PI * (g + 1) / ng
        rows = [[bm.verts.new(dome(a0 + (a1 - a0) * q / 2, max(i / nv, 0.02))) for q in range(3)] for i in range(nv + 1)]
        for i in range(nv):
            for q in range(2):
                bm.faces.new((rows[i][q], rows[i + 1][q], rows[i + 1][q + 1], rows[i][q + 1]))
        bm.normal_update()
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.22)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        put(m, "Red" if g % 2 else "White", bm, smooth=True)
    for g in range(0, ng, 2):
        p = dome(2 * PI * g / ng, 1.0)
        s = M @ Vector((1.7 * (1 if p.x > 0 else -1), 1.9, H + 0.45))
        mid = (p + s) / 2; mid.z = max(0.35, mid.z - 1.6)
        put(m, "Rope", tube([s, (s + mid) / 2 + Vector((0, 0, -0.3)), mid, p], 0.07, 5), smooth=True)
    # сигнальный факел с дымом, снег от удара
    log(m, (-6.0, -3.4, 0), (-6.3, -3.8, 1.7), 0.2, "Red", 8)
    put(m, "Ember", sphere(0.32, 10, 6), (-6.35, -3.87, 1.9), smooth=True)
    for k in range(9):
        a = k * 2 * PI / 9
        put(m, "Snow", snowcap(3.6, 2.6, 0.9 + 0.3 * (k % 3), k + 1.0), (math.cos(a) * 5.4, math.sin(a) * 4.8, -0.05), (0, 0, a + PI / 2), smooth=True)
    TARGET[m] = (23, 30, 6.5)
    NOTES[m] = "Груз с парашютом: ящик 7x6x5 (подсказка на Airdrop_LightWood), сигнальный дым — Smoke на Airdrop_Ember."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 6. Разбитый самолёт
def crashed_plane():
    m = "CrashedPlane"
    til = (R(5), R(-7), 0)
    base = Vector((0, 0, 1.0))
    def on(mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), smooth=False):
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(loc)) @ Euler(rot).to_matrix().to_4x4(), verts=bm.verts)
        put(m, mat, bm, base, til, smooth=smooth)
    zc = 3.4
    on("White", loft([(-9.0, zc, 2.7, 2.9), (-5, zc, 3.3, 3.5), (3, zc, 3.3, 3.5), (9, zc + 0.5, 2.4, 2.5), (16, zc + 1.2, 1.0, 1.1), (17, zc + 1.3, 0.6, 0.7)]), smooth=True)
    on("Red", loft([(-12.4, zc - 0.3, 1.0, 1.0), (-12.0, zc - 0.3, 1.7, 1.8), (-10.2, zc - 0.1, 2.5, 2.6), (-8.9, zc, 2.76, 2.96)]), smooth=True)
    on("Red", loft([(4.4, zc + 0.12, 3.16, 3.36), (6.0, zc + 0.25, 2.92, 3.08)]), smooth=True)
    # кабина
    on("Glass", loft([(-8.2, zc + 1.6, 1.4, 0.9), (-6.6, zc + 2.4, 2.1, 1.9), (-3.4, zc + 2.5, 2.1, 1.9), (-1.6, zc + 2.0, 1.5, 1.2)]), smooth=True)
    for y in (-6.4, -3.5):
        on("Red", loft([(y - 0.18, zc + 2.43, 2.16, 1.96), (y + 0.18, zc + 2.43, 2.16, 1.96)]), smooth=True)
    # винт погнут
    on("Iron", cyl(0.65, 1.3, 12, r2=0.15), (0, -13.0, zc - 0.3), (PI / 2, 0, 0), True)
    for k in range(3):
        a = k * 2 * PI / 3 + 0.5
        d = Vector((math.cos(a), 0, math.sin(a)))
        c = Vector((0, -12.75, zc - 0.3))
        on("Coal", tube([c + d * 0.4, c + d * 2.0 + Vector((0, 0.1, 0)), c + d * 3.2 + Vector((0, 0.9, 0))], 0.22, 5))
    # крылья: левое на месте, правое обломано и лежит рядом
    def wing(l):
        w = box(l, 4.6, 0.6, 0.22, 2)
        for v in w.verts:
            k = (v.co.x + l / 2) / l
            v.co.y *= 1 - 0.3 * k; v.co.y += k * 0.6
        return w
    w1 = wing(15.0); on("White", w1, (-9.6, -3.3, zc + 0.3), (0, 0, PI))
    on("Red", box(2.0, 3.6, 0.74, 0.1), (-15.6, -3.6, zc + 0.3))
    on("White", box(3.4, 4.6, 0.6, 0.1), (4.4, -3.3, zc + 0.3))
    for k in range(4):
        on("Iron", box(0.9 + 0.3 * (k % 2), 0.25, 0.3), (6.3, -4.8 + k * 1.0, zc + 0.3), (0, 0.3 * (k - 1), 0))
    put(m, "White", wing(11.0), (15.5, 3.5, 1.0), (R(8), R(9), R(38)))
    put(m, "Red", box(1.8, 3.4, 0.74, 0.1), (19.4, 7.1, 0.5), (R(8), R(9), R(38)))
    # хвост
    on("Red", prism([(-2.2, 0), (1.8, 0), (2.6, 4.6), (0.6, 4.6)], 0.45), (0, 14.6, zc + 1.6), (0, 0, PI / 2))
    for s in (-1, 1):
        on("White", box(5.0, 2.6, 0.4, 0.14), (s * 2.9, 15.2, zc + 1.4))
    # грузовой люк справа, рядом рассыпан груз
    on("Coal", box(0.3, 4.2, 4.0, 0.1), (3.22, 1.2, zc - 0.1))
    for (y0, z0, sy, sz) in [(1.2, zc + 2.0, 4.8, 0.35), (1.2, zc - 2.2, 4.8, 0.35), (-1.1, zc - 0.1, 0.35, 4.4), (3.5, zc - 0.1, 0.35, 4.4)]:
        on("Steel", box(0.55, sy, sz, 0.05), (3.2, y0, z0))
    put(m, "White", box(0.3, 4.1, 3.9, 0.1), (7.4, -1.8, 0.45), (0, R(84), 0.5))
    for (x, y, s, a) in [(8.6, 6.6, 2.4, 0.3), (10.2, 9.8, 1.9, 1.0), (7.0, 10.2, 1.6, 0.1)]:
        put(m, "LightWood", box(s, s, s * 0.85, 0.08), (x, y, s * 0.42), (0, 0, a))
        for z in (0.18, 0.68):
            put(m, "DarkWood", box(s + 0.14, s + 0.14, 0.3, 0.04), (x, y, s * z + 0.05), (0, 0, a))
    # окна, шасси, снег
    for s in (-1, 1):
        for k in range(3):
            y = 0.2 + k * 2.4
            if s > 0: continue
            on("Glass", cyl(0.62, 0.3, 12), (s * 3.22, y, zc + 0.9), (0, PI / 2, 0))
            on("Steel", torus(0.68, 0.1, 14, 5), (s * 3.3, y, zc + 0.9), (0, PI / 2, 0), True)
    put(m, "Tire", cyl(1.2, 0.8, 14, bevel=0.2), (-9.5, -9.5, 0.45), (R(12), 0, 0), smooth=True)
    put(m, "Iron", cyl(0.5, 0.9, 10), (-9.5, -9.5, 0.45), (R(12), 0, 0), smooth=True)
    for (x, y, sx, sy, h, sd) in [(0, -13.4, 11, 7, 2.6, 1), (-4.6, -8, 7, 8, 1.8, 2), (4.8, -8, 7, 8, 1.9, 3), (-4.2, 2, 5, 10, 1.3, 4), (2.2, 9, 5, 7, 1.2, 5), (-16, -3.8, 6, 6, 1.6, 6), (12, 1.0, 6, 4, 1.0, 7)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, -0.05), smooth=True)
    on("Snow", snowcap(4.0, 8.0, 0.6, 8.0), (0, 2.4, zc + 3.35), smooth=True)
    on("Snow", snowcap(9.0, 3.6, 0.5, 9.0), (-9.4, -3.4, zc + 0.6), smooth=True)
    for (a, b) in [((-1.5, 18, 0.1), (-2.5, 30, 0.1)), ((1.5, 18, 0.1), (1.0, 30, 0.1))]:
        put(m, "Snow", snowcap(3.0, 12.0, 0.9, a[0]), ((a[0] + b[0]) / 2 + (2.0 if a[0] > 0 else -2.0), 24, -0.05), smooth=True)
    TARGET[m] = (38, 46, 12)
    NOTES[m] = "Самолёт носом в сугробе: люк справа (+X в Blender), ящики рядом. За хвостом — борозда в снегу."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 7. Заправка
def gas_station():
    m = "GasStation"
    W, D, H = 18.0, 13.0, 10.0
    oy = 7.5                                            # домик позади навеса
    put(m, "Stone", box(34, 30, 0.4, 0.1), (0, 0, 0.2))
    z = 0.4 + H / 2
    put(m, "White", box(W, 0.8, H, 0.06), (0, oy + D / 2 - 0.4, z))
    put(m, "White", box(0.8, D, H, 0.06), (-W / 2 + 0.4, oy, z))
    put(m, "White", box(0.8, D, H, 0.06), (W / 2 - 0.4, oy, z))
    fy = oy - D / 2 + 0.4
    put(m, "White", box(1.4, 0.8, H, 0.06), (-W / 2 + 0.7, fy, z))
    put(m, "White", box(2.0, 0.8, H, 0.06), (0.0, fy, z))
    put(m, "White", box(3.0, 0.8, H, 0.06), (W / 2 - 1.5, fy, z))
    put(m, "White", box(W - 0.4, 0.78, 2.3), (0, fy, 0.4 + H - 1.15))
    put(m, "White", box(6.8, 0.78, 2.6), (-4.4, fy, 1.7))
    window(m, (-4.4, fy, 5.35), 6.1, 4.2)
    for sx in (1.15, 6.0):
        put(m, "DoorGreen", box(0.4, 1.1, 7.7, 0.05), (sx, fy, 4.25))
    put(m, "DoorGreen", box(5.2, 1.1, 0.4, 0.05), (3.58, fy, 8.2))
    a = R(-110); hc = Vector((6.1, fy - 0.6, 0))
    put(m, "DoorGreen", box(4.4, 0.3, 7.4, 0.05), hc + Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, 4.2)), (0, 0, a))
    put(m, "Glass", box(2.8, 0.4, 2.8, 0.04), hc + Vector((math.cos(a) * 2.2, math.sin(a) * 2.2, 5.6)), (0, 0, a))
    for zz in (1.2, 1.9):
        put(m, "RoofRed", box(W + 0.2, 0.12, 0.4), (0, oy + D / 2 + 0.03, zz))
        for sx in (-1, 1):
            put(m, "RoofRed", box(0.12, D + 0.1, 0.4), (sx * (W / 2 + 0.03), oy, zz))
    put(m, "RoofRed", box(W + 2, D + 2, 1.0, 0.1), (0, oy, 0.4 + H + 0.5))
    put(m, "Snow", snowslab(W + 1.8, D + 1.8, 1.0, 4.0), (0, oy, 0.4 + H + 1.4), smooth=True)
    # прилавок и полки внутри
    put(m, "DarkWood", box(5.5, 1.8, 3.4, 0.08), (-4.6, oy + 0.4, 2.1))
    put(m, "LightWood", box(5.9, 2.2, 0.3, 0.06), (-4.6, oy + 0.4, 3.9))
    put(m, "Olive", box(1.5, 1.2, 1.1, 0.12), (-5.8, oy + 0.4, 4.6))
    for k in range(4):
        put(m, "LightWood", box(8.0, 1.4, 0.25, 0.04), (3.6, oy + D / 2 - 1.6, 1.6 + k * 1.9))
    for sx in (-1, 1):
        put(m, "DarkWood", box(0.3, 1.5, 7.6, 0.04), (3.6 + sx * 4.0, oy + D / 2 - 1.6, 4.2))
    random.seed(5)
    for k in range(3):
        for q in range(5):
            if random.random() < 0.75:
                put(m, random.choice(["Red", "Yellow", "Blue", "Green"]), cyl(0.4, 1.0, 10, bevel=0.05), (0.7 + q * 1.4, oy + D / 2 - 1.6, 1.73 + k * 1.9 + 0.5), smooth=True)
    # навес
    cy, ch = -6.2, 13.0
    for sx in (-1, 1):
        put(m, "Steel", box(0.9, 0.9, ch, 0.1), (sx * 10.0, cy, 0.4 + ch / 2))
    put(m, "RoofRed", box(27, 12, 1.6, 0.15), (0, cy, 0.4 + ch + 0.8))
    put(m, "White", box(27.2, 12.2, 0.5, 0.08), (0, cy, 0.4 + ch + 0.8))
    put(m, "Snow", snowslab(26.6, 11.6, 1.1, 8.0), (0, cy, 0.4 + ch + 2.05), smooth=True)
    for sx in (-1, 1):
        put(m, "Window", box(5, 1.2, 0.2), (sx * 5, cy, 0.4 + ch - 0.08))
    random.seed(3)
    for k in range(13):
        h = random.uniform(0.7, 2.2)
        put(m, "Ice", cyl(0.03, h, 6, r2=0.22), (-12.6 + k * 2.1, cy - 5.85, 0.4 + ch + 0.05 - h / 2), smooth=True)
    # островок и две колонки
    put(m, "Stone", box(13, 3.4, 0.6, 0.15), (0, cy, 0.7))
    for sx in (-1, 1):
        x = sx * 3.8
        put(m, "Red", box(2.6, 1.8, 5.4, 0.2, 3), (x, cy, 3.6))
        put(m, "White", box(2.2, 1.95, 1.5, 0.08), (x, cy, 4.9))
        for sy in (-1, 1):
            put(m, "Coal", box(1.5, 0.1, 0.5), (x, cy + sy * 1.0, 5.1))
        put(m, "Window", cyl(1.0, 0.7, 18), (x, cy, 7.3), (PI / 2, 0, 0), smooth=True)
        put(m, "Steel", torus(1.0, 0.14, 20, 6), (x, cy, 7.3), (PI / 2, 0, 0), smooth=True)
        put(m, "Coal", tube([(x + 1.3, cy, 4.2), (x + 2.2, cy - 0.2, 3.6), (x + 2.3, cy - 0.3, 1.7), (x + 1.7, cy - 0.4, 1.6), (x + 1.5, cy - 0.3, 3.2)], 0.12, 6), smooth=True)
        put(m, "Steel", box(0.3, 0.9, 0.35, 0.05), (x + 1.5, cy - 0.4, 3.4))
    # щит на столбе, бочки, шины, снег
    sx0, sy0 = -14.5, -12.0
    put(m, "Steel", cyl(0.45, 19, 10), (sx0, sy0, 9.7), smooth=True)
    put(m, "Red", box(7.4, 0.9, 5.2, 0.3, 3), (sx0, sy0, 19.4))
    put(m, "White", box(6.6, 1.1, 4.4, 0.2, 2), (sx0, sy0, 19.4))
    for k in range(3):
        put(m, "Blue", box(0.4, 1.3, 3.4, 0.05), (sx0, sy0, 19.4), (0, k * PI / 3, 0))
    put(m, "Snow", snowcap(7.0, 1.4, 0.7, 2.0), (sx0, sy0, 21.9), smooth=True)
    for (x, y, c) in [(11.4, 2.6, "Rust"), (13.6, 3.6, "Olive"), (12.2, 5.4, "Rust")]:
        put(m, c, cyl(1.2, 3.4, 14, bevel=0.06), (x, y, 2.1), smooth=True)
        for zz in (1.2, 2.1, 3.0):
            put(m, "Iron", torus(1.22, 0.08, 16, 5), (x, y, zz), smooth=True)
        put(m, "Snow", snowcap(2.2, 2.2, 0.35, x), (x, y, 3.78), smooth=True)
    for k in range(3):
        put(m, "Tire", torus(1.1, 0.5, 18, 8), (-12.2 + 0.15 * k, 2.2 - 0.1 * k, 0.9 + k * 0.95), smooth=True)
    for (x, y, sx, sy, h, sd) in [(-14, 12, 8, 9, 2.2, 1), (14, 12, 8, 8, 1.8, 2), (15, -11, 6, 7, 1.4, 3), (-5, -14, 9, 4, 0.8, 4)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.3), smooth=True)
    TARGET[m] = (36, 32, 22)
    NOTES[m] = "Заправка: навес с двумя колонками (подсказка на GasStation_Red), домик с прилавком и полками, вход справа от окна."
    AUDIT_SKIP[m] = {"floating", "zfight"}

hunter_hut(); ice_cave(); fishing_hole(); watchtower(); airdrop(); crashed_plane(); gas_station()
finish("Places", "Places.blend")
