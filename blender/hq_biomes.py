# Модели необычных местностей (раздел Biomes): ледник, вулкан, горелый лес, кладбище мамонтов, рождественская долина.
# Запуск: sh blender/fast_build.sh Biomes blender/hq_biomes.py 10
# 1 единица = 1 stud, низ на z = 0, перёд смотрит в -Y (к дороге). Ворота (IceArch, BasaltGate, RibGate, CandyArch) стоят
# поперёк дороги: дорога вдоль Y, свободно |x| <= 36. Имена и размеры читает src/ServerStorage/TrackGen.luau (PROPS, sights, arch).
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hq
from hq import *
import kit, numpy as np
import sculpt as sc
from sculpt import ell, ball, cone, chain, U, cut, rough, facets, mirror_x, inter
V = Vector; PI = math.pi; R = math.radians
PALETTE.update({
    "IceBlue": ((150, 206, 240), "Ice"), "IcePale": ((206, 234, 250), "Glacier"), "IceDeep": ((92, 160, 214), "Ice"), "GlowIce": ((120, 226, 255), "Neon"),
    "Drift": ((246, 250, 255), "Snow"), "SnowCap": ((246, 250, 255), "Snow"), "Geode": ((74, 84, 112), "Slate"),
    "Basalt": ((66, 60, 68), "Basalt"), "BasaltTop": ((92, 86, 92), "Slate"), "Lava": ((255, 104, 24), "Neon"), "LavaHot": ((255, 190, 70), "Neon"), "Crust": ((46, 38, 40), "Basalt"),
    "Char": ((40, 36, 37), "Wood"), "CharLight": ((88, 82, 82), "Wood"), "Ash": ((176, 172, 174), "Snow"), "Brick": ((120, 66, 54), "Slate"),
    "Bone": ((236, 226, 200), "Limestone"), "BoneDark": ((186, 168, 136), "Limestone"), "Socket": ((44, 36, 32), "Slate"), "Tusk": ((248, 240, 216), "SmoothPlastic"),
    "Mammoth": ((110, 70, 44), "Fabric"), "MammothDark": ((72, 46, 32), "Fabric"), "IceBlock": ((168, 218, 246), "Ice"),
    "CandyRed": ((226, 40, 58), "SmoothPlastic"), "CandyWhite": ((255, 250, 250), "SmoothPlastic"), "CandyPink": ((255, 134, 180), "SmoothPlastic"),
    "CandyGreen": ((62, 190, 104), "SmoothPlastic"), "CandyBlue": ((84, 176, 255), "SmoothPlastic"), "CandyYellow": ((255, 208, 66), "SmoothPlastic"), "CandyPurple": ((168, 104, 232), "SmoothPlastic"),
    "Ginger": ((186, 112, 58), "Slate"), "GingerDark": ((140, 80, 42), "Slate"), "Icing": ((255, 252, 250), "SmoothPlastic"), "Fir": ((36, 122, 76), "Fabric"), "FirDark": ((24, 92, 62), "Fabric"),
    "Glow": ((255, 214, 120), "Neon"), "StarGold": ((255, 210, 70), "Neon"), "Bow": ((255, 214, 60), "Fabric"), "Trunk": ((110, 74, 46), "Wood")})
for k in ("GlowIce", "Lava", "LavaHot", "Glow", "StarGold"): EMISSIVE.add(k)
rnd = random.Random(7)

# ---------------------------------------------------------------- помощники
import hashlib, inspect, json, time
SC = os.path.join(os.path.dirname(os.path.abspath(kit.OUT)), "_cache", "BiomesSculpt"); os.makedirs(SC, exist_ok=True); _n = {}
def sculpt(model, f, lo, hi, tris, paint=None, mat=None, voxel=None, normal_eps=None, refine=2):
    """как sculpt.sculpt, но готовая сетка лежит на диске: считается один раз, пока не изменился текст этой местности"""
    _n[model] = _n.get(model, 0) + 1; fr = inspect.currentframe().f_back; lines, a = inspect.getsourcelines(fr.f_code)
    src = "".join(l for l in lines); i = src.find('m = "%s"' % model); j = src.find('\n    m = "', i + 5); src = src[i:j] if i >= 0 else src
    p = os.path.join(SC, f"{model}_{_n[model]}_{hashlib.md5((src + repr((lo, hi, tris, voxel, refine))).encode()).hexdigest()[:10]}.json"); t0 = time.time()
    if os.path.exists(p): data = json.load(open(p))
    else:
        data = {}
        for m, bm in sc.build(f, lo, hi, tris, voxel, paint, refine).items():
            bm.verts.index_update(); data[m] = [[list(v.co) for v in bm.verts], [[v.index for v in q.verts] for q in bm.faces]]
        json.dump(data, open(p, "w")); print("SCULPT", model, sum(len(d[1]) for d in data.values()), round(time.time() - t0, 1), flush=True)
    for m, (vs, fs) in data.items():
        bm = bmesh.new(); vv = [bm.verts.new(v) for v in vs]
        for q in fs: bm.faces.new([vv[k] for k in q]).smooth = True
        bm.normal_update(); m = mat if m == "_" else m
        kit.put(model, m, bm, smooth=True); sc.FIELDS.setdefault((model, m), []).append((f, normal_eps))
def quat(d): return V(d).normalized().to_track_quat('Z', 'Y').to_euler()
def bar(m, mat, a, b, r, n=8, r2=None):
    a, b = V(a), V(b); L = (b - a).length; r2 = r2 or r; e = min(r, r2) * .25
    P(m, mat, sk.lathe([(r - e, 0), (r, e), (r2, L - e), (r2 - e, L)], n), a, quat(b - a), ax=2)
def crystal(m, mat, base, d, r, L, n=6, tip=.26):
    """ледяной осколок: гранёная призма с косым остриём"""
    a0 = rnd.uniform(0, PI); off = (rnd.uniform(-.35, .35) * r, rnd.uniform(-.35, .35) * r)
    ring_ = lambda k, z, o=(0, 0): [(o[0] + r * k * w[i] * math.cos(a0 + 2 * PI * i / n), o[1] + r * k * w[i] * math.sin(a0 + 2 * PI * i / n), z) for i in range(n)]
    w = [rnd.uniform(.86, 1.12) for _ in range(n)]
    P(m, mat, loft([ring_(.86, 0), ring_(1, L * .12), ring_(.9, L * (1 - tip)), ring_(.05, L, off)]), base, quat(d))
def spikes(m, mats, n, R0, r, L, lean=.35, c=(0, 0)):
    for i in range(n):
        a = 2 * PI * i / n + rnd.uniform(-.3, .3); q = rnd.uniform(.7, 1.15); R1 = R0 * rnd.uniform(.75, 1.2)
        crystal(m, mats[i % len(mats)], (c[0] + R1 * math.cos(a), c[1] + R1 * math.sin(a), -.6), (math.cos(a) * lean, math.sin(a) * lean, 1), r * q, L * q)
def pad(m, mat, sx, sy, h, loc=(0, 0, 0), seed=1.0, n=18): P(m, mat, snow_pad(sx, sy, h, seed, n), loc)
_rocks = {}
def rockp(m, mat, size, loc, seed, scale=(1, 1, .8), sub=1):
    """камень: три заготовки считаются один раз, дальше копии с поворотом и своим размером"""
    k = int(seed) % 3
    if k not in _rocks: _rocks[k] = sc.rock(1.0, (1.1, 1, .8), k + .5, 0)
    bm = _rocks[k].copy()
    for v in bm.verts: v.co = V((v.co.x * size * scale[0], v.co.y * size * scale[1], v.co.z * size * scale[2] * 1.2))
    P(m, mat, bm, loc, (0, 0, seed * 2.4))
def hexcol(m, x, y, h, r, tilt=(0, 0), mat="Basalt"):
    ring_ = lambda k, z: [(r * k * math.cos(PI / 6 + PI * i / 3), r * k * math.sin(PI / 6 + PI * i / 3), z) for i in range(6)]
    P(m, mat, loft([ring_(1, -1), ring_(1, h - .18 * r), ring_(.86, h)]), (x, y, 0), (tilt[0], tilt[1], 0))
def twisted(m, mats, pts, r, n=16, pitch=5.0, sub=6, taper=None):
    """леденец: белая трубка и цветная лента, намотанная по спирали (замкнутая, чуть выше трубки)"""
    Q = [V(p) for p in sk.smooth_pts([V(p) for p in pts], 12)]; s = [0.0]
    for a, b in zip(Q, Q[1:]): s.append(s[-1] + (b - a).length)
    k_ = max(8, int(s[-1] / (pitch / 14))); W = []; j = 0
    for i in range(k_ + 1):                      # равный шаг вдоль трубки: виток из 14 отрезков
        d = s[-1] * i / k_
        while j < len(s) - 2 and s[j + 1] < d: j += 1
        W.append(Q[j].lerp(Q[j + 1], min(1, max(0, (d - s[j]) / max(s[j + 1] - s[j], 1e-6)))))
    P(m, mats[1], sweep(pts, ov(2 * r, 2 * r, n), None, 6))
    T = [(W[min(i + 1, k_)] - W[max(i - 1, 0)]).normalized() for i in range(k_ + 1)]; N = T[0].orthogonal().normalized()
    bm = bmesh.new(); prev = None
    for i in range(k_ + 1):
        N = (N - T[i] * N.dot(T[i])).normalized(); B = T[i].cross(N); w = 2 * PI * i / 14; row = []
        for rr in (r * .9, r * 1.09):
            for q in (-1, -.5, 0, .5, 1):                 # ширина ленты — половина витка
                an = w + q * PI / 2 * .5; o = T[i] * (-q * pitch * .125); d = N * math.cos(an) + B * math.sin(an)
                row.append(bm.verts.new(W[i] + o + d * rr))
        ringv = row[:5] + row[5:][::-1]
        if prev:
            for k in range(10): bm.faces.new((prev[k], prev[(k + 1) % 10], ringv[(k + 1) % 10], ringv[k]))
        else: bm.faces.new(ringv[::-1])
        prev = ringv
    bm.faces.new(prev); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); P(m, mats[0], bm)
def swirl(m, mats, R1, t, c, n=30, rings=6, turn=1.5):
    """круглый леденец с закрученными дольками, плоскость XZ"""
    nb = len(mats)
    for side in (-1, 1):
        for b, mat in enumerate(mats):
            bm = bmesh.new(); vs = {}
            def g(i, k):
                k %= n
                if (i, k) not in vs:
                    q = i / rings; a = 2 * PI * k / n + side * 0 + turn * q; rr = R1 * q
                    vs[(i, k)] = bm.verts.new((c[0] + rr * math.cos(a), c[1] + side * t * math.sqrt(max(0, 1 - q ** 4)) * .5, c[2] + rr * math.sin(a)))
                return vs[(i, k)]
            for i in range(rings):
                for k in range(n):
                    if (k * nb * 2 // n) % nb != b: continue
                    q = [g(i, k), g(i, k + 1), g(i + 1, k + 1), g(i + 1, k)] if i else [g(0, 0), g(1, k + 1), g(1, k)]
                    bm.faces.new(q if side > 0 else q[::-1])
            P(m, mat, bm)
def bow(m, c, s, mat="Bow"):
    for q in (-1, 1):
        P(m, mat, sweep([(0, 0, 0), (q * s * .8, 0, s * .75), (q * s * 1.35, 0, s * .2), (q * s * .75, 0, -.1 * s), (0, 0, 0)], ov(s * .5, s * .12, 8, 3)), c)
    P(m, mat, sk.sphere(s * .24, 10, 7), c)
def gift(m, c, s, a, box_, rib, h=None):
    h = h or s; x, y, z = c; rot = (0, 0, a)
    P(m, box_, rbox(s, s, h, .06 * s), (x, y, z + h / 2), rot); P(m, box_, rbox(s * 1.08, s * 1.08, h * .2, .05 * s), (x, y, z + h * .96), rot)
    for w, d in ((s * 1.12, s * .18), (s * .18, s * 1.12)): P(m, rib, rbox(w, d, h * 1.09, .02 * s), (x, y, z + h * .545), rot)
    bow(m, (x, y, z + h * 1.12), s * .3, rib)

# ================================================================ ледник
def ice():
    m = "IceSpireA"
    crystal(m, "IceBlue", (0, 0, -1), (.05, .08, 1), 4.6, 34); crystal(m, "IcePale", (3.6, 1.2, -1), (.32, .05, 1), 3.0, 22); crystal(m, "IceDeep", (-3.4, -1.4, -1), (-.3, -.12, 1), 2.8, 19)
    crystal(m, "IcePale", (-.6, 3.6, -1), (-.05, .4, 1), 2.4, 15); crystal(m, "IceBlue", (1.4, -3.8, -1), (.12, -.42, 1), 2.1, 12); spikes(m, ["IceDeep", "IcePale", "IceBlue"], 6, 6, 1.3, 6.5, .6); pad(m, "Drift", 17, 16, 1.5, (0, 0, -.2), 2)
    m = "IceSpireB"
    crystal(m, "IcePale", (-2.6, 0, -1), (-.16, .02, 1), 3.7, 27); crystal(m, "IceBlue", (3.0, .4, -1), (.2, .05, 1), 3.4, 24); crystal(m, "IceDeep", (.4, -2.8, -1), (0, -.3, 1), 2.4, 15)
    crystal(m, "GlowIce", (0, 1.6, -.5), (.05, .22, 1), 1.0, 12); spikes(m, ["IceBlue", "IcePale"], 7, 5.6, 1.2, 6, .55); pad(m, "Drift", 16, 13, 1.4, (0, 0, -.2), 4)
    m = "IceSpireC"
    for i in range(9):
        a = -1.25 + 2.5 * i / 8; L = 17 - abs(i - 4) * 2.1
        crystal(m, ("IceBlue", "IcePale", "IceDeep")[i % 3], (6 * math.sin(a) * .75, rnd.uniform(-1.3, 1.3), -1), (math.sin(a) * .95, rnd.uniform(-.2, .2), math.cos(a)), 1.9, L)
    spikes(m, ["IcePale", "IceBlue"], 6, 4.4, 1.1, 5, .7); pad(m, "Drift", 15, 11, 1.3, (0, 0, -.2), 6)
    m = "GlowCrystal"
    crystal(m, "GlowIce", (0, 0, -.4), (.06, 0, 1), 1.25, 9); spikes(m, ["GlowIce", "IceBlue", "IceDeep"], 7, 1.8, .8, 5.6, .55); spikes(m, ["IcePale"], 5, 3.2, .55, 2.6, .8); pad(m, "Drift", 9, 8, .9, (0, 0, -.15), 3)
    m = "IceArch"
    legs = lambda s: chain([(s * 44, 0, -2), (s * 43, .5, 12), (s * 36.5, 1.5, 26), (s * 22, .6, 35), (0, 0, 38.5)], [7.2, 5.6, 4.6, 3.8, 3.2], k=2.5)
    shape = facets(U(legs(1), legs(-1), ell((46, 3, 0), (9, 8, 9)), ell((-46, -2, 0), (9, 8, 8)), k=3), .9, .28, 5)
    paint = lambda c, n: "SnowCap" if n.z > .62 and c.z > 6 else "IceDeep" if n.z < -.45 else "IceBlue"
    sculpt(m, shape, (-57, -11, -1), (57, 12, 45), 3000, paint, voxel=.55, normal_eps=.25, refine=1)
    for i in range(17):
        x = -31 + 62 * i / 16 + rnd.uniform(-1, 1); z = 38.5 - (abs(x) / 36) ** 2.6 * 13 - 3.0
        L = rnd.uniform(2, 6.5); P(m, "IcePale", sk.lathe([(rnd.uniform(.4, .75), 0), (.3, L * .5), (.02, L)], 7), (x, rnd.uniform(-1, 1.4), z), (PI, 0, 0))
    for s in (-1, 1): spikes(m, ["IcePale", "GlowIce"], 6, 8.5, 1.5, 8, .5, (s * 46, 0))
    m = "IceGeode"      # расколотый валун с кристаллами внутри, открыт к дороге
    sh = facets(ell((0, 2, 6), (13, 10.5, 11)), .8, .3, 8); sh = cut(sh, ell((0, -5.5, 6), (9.6, 12.5, 8.6)), .5); g = lambda P_, f=sh: np.maximum(f(P_), -.8 - P_[:, 2])
    sculpt(m, g, (-15, -11, -1), (15, 14, 18.5), 1700, lambda c, n: "SnowCap" if n.z > .6 and c.z > 8 else "IceDeep" if ((c.x / 11.2) ** 2 + ((c.y + 5.5) / 14) ** 2 + ((c.z - 6) / 10) ** 2) < 1 and c.z > .3 else "Geode", voxel=.24, normal_eps=.12)
    for i in range(20):
        a = rnd.uniform(-1.25, 1.25); e = rnd.uniform(-.15, 1.0); d = V((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
        q = V((d.x * 9.4, -5.5 + d.y * 12.2, 6 + d.z * 8.4)); q.z = max(q.z, .2)
        crystal(m, ("GlowIce", "IceBlue", "GlowIce", "IcePale")[i % 4], q, -d + V((0, 0, .3)), rnd.uniform(.5, .95), rnd.uniform(3, 6))
    pad(m, "Drift", 33, 26, 1.1, (0, 2, -.4), 5, 22)

# ================================================================ вулкан
def lava():
    for m, R1, top, seed in (("BasaltA", 6.6, 25, 3), ("BasaltB", 8.4, 12, 9)):
        r = 2.05; k = 0; q = random.Random(seed)
        for i in range(-4, 5):
            for j in range(-4, 5):
                x = (i + (j % 2) / 2) * r * 1.76; y = j * r * 1.53; d = math.hypot(x, y)
                if d > R1: continue
                h = max(2.5, top * (1 - (d / R1) ** 1.7 * .72) * q.uniform(.78, 1.12)); hexcol(m, x, y, h, r, (0, 0), "Basalt" if k % 3 else "BasaltTop"); k += 1
        for i in range(5):
            a = q.uniform(0, 2 * PI); P(m, "Basalt", loft([[(1.5 * math.cos(PI * t / 3), 1.5 * math.sin(PI * t / 3), z) for t in range(6)] for z in (0, 5)]), (math.cos(a) * (R1 + 1.5), math.sin(a) * (R1 + 1.5), .9), (PI2 + q.uniform(-.2, .2), 0, a))
        pad(m, "Ash", R1 * 2.9, R1 * 2.7, 1.1, (0, 0, -.3), seed)
    m = "LavaRock"; nz = sc._Noise(4)
    f = facets(ell((0, 0, 2.6), (4.6, 4, 3.6)), .55, .55, 3); crack = lambda P_: np.abs(nz(P_, .62)) - .13
    f2 = lambda P_: f(P_) + .5 * np.clip(1 - np.abs(nz(P_, .62)) / .3, 0, 1); g = lambda P_: np.maximum(f2(P_), -.5 - P_[:, 2])
    sculpt(m, g, (-6, -5.5, -.6), (6, 5.5, 7), 900, lambda c, n: "Lava" if abs(float(nz(np.array([tuple(c)]), .62)[0])) < .13 and n.z > -.5 else "Crust", voxel=.13, normal_eps=.08, refine=2)
    m = "LavaPool"
    P(m, "Lava", snow_pad(23, 21, .9, 2.4, 26), (0, 0, -.2)); P(m, "LavaHot", snow_pad(11, 9, .35, 5.1, 16), (1.5, -.5, .62))
    for i in range(9):
        a = rnd.uniform(0, 2 * PI); q = rnd.uniform(3, 9); P(m, "Crust", snow_pad(rnd.uniform(2, 4), rnd.uniform(1.6, 3), .35, i, 8), (q * math.cos(a), q * math.sin(a), .55))
    for i in range(17):
        a = 2 * PI * i / 17; q = rnd.uniform(.95, 1.1); rockp(m, "Basalt" if i % 3 else "BasaltTop", rnd.uniform(1.7, 2.9), (12.6 * q * math.cos(a), 11.6 * q * math.sin(a), -.5), i + 1.5, (1.15, 1, .8), 0)
    m = "LavaVent"
    prof = [(13.5, -1), (11, 2.2), (7.6, 7), (5.4, 11.5), (4.4, 14), (3.4, 14.2), (2.9, 12.2)]
    cone_ = lambda P_: np.maximum(np.interp(P_[:, 2], [p[1] for p in prof[:5]], [p[0] for p in prof[:5]]) * -1 + np.hypot(P_[:, 0], P_[:, 1]), P_[:, 2] - 14.2) * .8
    sh = facets(rough(cone_, .35, .5, 6), .7, .35, 7); sh = cut(sh, cone((0, 0, 12.6), (0, 0, 19), 2.6, 6), .4); g = lambda P_, f=sh: np.maximum(f(P_), -.8 - P_[:, 2])
    ang = lambda c: (math.atan2(c.y, c.x) + .35 * math.sin(c.z * .55)) % (2 * PI)
    sculpt(m, g, (-15, -15, -1), (15, 15, 15.5), 2000, lambda c, n: "Lava" if any(abs((ang(c) - a + PI) % (2 * PI) - PI) * max(3, math.hypot(c.x, c.y)) < w for a, w in ((4.5, 1.0), (.9, .75), (2.7, .7))) and c.z > .1 else "Basalt", voxel=.26, normal_eps=.14)
    P(m, "LavaHot", sk.lathe([(2.9, 0), (2.4, .35), (0, .5)], 16, caps=False), (0, 0, 12.2)); pad(m, "Ash", 34, 33, .7, (0, 0, -.45), 3, 24)
    m = "BasaltGate"
    leg = lambda s: chain([(s * 45, 0, -2), (s * 43.5, 0, 14), (s * 38, 1, 27), (s * 20, .5, 35), (0, 0, 37)], [8.2, 6, 5, 3.9, 3.4], k=2)
    sh = facets(U(leg(1), leg(-1), k=2.5), 1.3, .3, 12)
    sculpt(m, sh, (-56, -11, -1), (56, 11, 44), 2600, lambda c, n: "Ash" if n.z > .7 and c.z > 10 else "Lava" if n.z < -.72 and abs(math.sin(c.x * .42)) > .82 and c.z > 24 else "Basalt", voxel=.55, normal_eps=.25, refine=1)
    for s in (-1, 1):
        for i in range(9):
            a = 2 * PI * i / 9; q = rnd.uniform(.9, 1.15); hexcol(m, s * 46 + 8.2 * q * math.cos(a), 8.2 * q * math.sin(a), rnd.uniform(4, 13), 2.0, (0, 0), "BasaltTop")

# ================================================================ горелый лес
def burnt():
    def tree(m, H, r, n, seed, bend=1.6):
        q = random.Random(seed); pts = [(0, 0, -1)] + [(q.uniform(-1, 1) * bend * t, q.uniform(-1, 1) * bend * t, H * t) for t in (.25, .5, .75, 1)]
        P(m, "Char", sweep(pts, ov(2 * r, 1.9 * r, 9), [1.25, .92, .72, .5, .16], 3)); Q = sk.smooth_pts([V(p) for p in pts], 6)
        for i in range(n):
            t = .22 + .7 * i / n; b = Q[int(t * (len(Q) - 1))]; a = i * 2.4 + q.uniform(-.4, .4); L = H * .3 * (1.15 - t) * q.uniform(.6, 1.2); d = V((math.cos(a), math.sin(a), q.uniform(.15, .6)))
            e = b + d * L; P(m, "Char", sweep([b, b + d * L * .5 + V((0, 0, -.3)), e], ov(.62 * r * (1.2 - t), .62 * r * (1.2 - t), 6), [1, .7, .25], 2))
            if i % 2 == 0: d2 = V((math.cos(a + .8), math.sin(a + .8), .5)); bar(m, "Char", b + d * L * .5 + V((0, 0, -.3)), b + d * L * .5 + d2 * L * .4, .17 * r, 5, .05 * r)
        for i in range(6):
            a = 2 * PI * i / 6 + .3; P(m, "Char", sweep([(0, 0, r * 1.3), (math.cos(a) * r * 1.5, math.sin(a) * r * 1.5, .35), (math.cos(a) * r * 2.8, math.sin(a) * r * 2.8, -.5)], ov(r * .7, r * .6, 6), [1, .8, .3], 2))
        for i in range(5):       # тлеющие трещины
            t = .06 + .09 * i; b = Q[int(t * (len(Q) - 1))]; a = q.uniform(0, 6.28); rr = r * (1.15 - .6 * t); P(m, "Lava", rbox(.16 * r, .14, r * q.uniform(.7, 1.5), .03), b + V((math.cos(a), math.sin(a), 0)) * rr * .97, (0, 0, a + PI2))
        pad(m, "Ash", r * 7, r * 6.4, .7, (0, 0, -.25), seed, 14)
    tree("CharTreeA", 30, 1.15, 12, 1); tree("CharTreeB", 24, 1.0, 9, 5, 2.4); tree("CharTreeC", 34, 1.35, 13, 8, 1.2)
    m = "CharStump"
    n = 14; q = random.Random(3); top = [q.uniform(2.2, 4.6) for _ in range(n)]; ring_ = lambda k, z: [(1.7 * k * math.cos(2 * PI * i / n), 1.6 * k * math.sin(2 * PI * i / n), z(i)) for i in range(n)]
    P(m, "Char", loft([ring_(1.45, lambda i: -.5), ring_(1.05, lambda i: 1), ring_(.95, lambda i: top[i]), ring_(.6, lambda i: top[i] - .5), ring_(.5, lambda i: 1.6)]))
    P(m, "Lava", sk.lathe([(.9, 0), (.6, .2), (0, .25)], 10, caps=False), (0, 0, 1.5)); pad(m, "Ash", 8, 7.4, .6, (0, 0, -.2), 2, 14)
    m = "BurntCabin"     # сгоревшая избушка: стоят труба, углы и обломки стен; вход со стороны дороги (-Y)
    q = random.Random(4)
    for x in (-9, 9):
        for y in (-7, 7): bar(m, "Char", (x, y, -.5), (x + q.uniform(-.3, .3), y, q.uniform(6, 11)), .62, 8, .4)
    for i in range(9):
        z = .55 + i * 1.02
        for a, b, y in ((-9, 9, 7),):
            cutx = 9 - max(0, i - 2) * 2.3 + q.uniform(-.6, .6); 
            if cutx > -7: bar(m, "Char" if i % 2 else "CharLight", (-9.6, y, z), (cutx, y, z), .52, 8)
        L = 7 - max(0, i - 1) * 1.6 + q.uniform(-.5, .5)
        if L > -5: bar(m, "Char", (-9, 7.6, z + .5), (-9, -L, z + .5), .5, 8)
        if i < 4: bar(m, "CharLight" if i % 2 else "Char", (9, 7.6, z + .5), (9, q.uniform(-4, 2), z + .5), .5, 8)
        if i < 3: bar(m, "Char", (-9.6, -7, z), (-3 + q.uniform(-1, 1), -7, z), .5, 8); bar(m, "Char", (9.6, -7, z), (4 + q.uniform(-1, 1), -7, z), .5, 8)
    for a, b in (((-8, 3, 8.2), (3, -5, .4)), ((-7, 6, 9), (6, 2, .5)), ((8, 6, 4), (0, -2, .4))): bar(m, "Char", a, b, .42, 7, .3)
    for i in range(11):      # труба
        s = 3.4 if i < 4 else 2.4
        for k in range(4 if i < 4 else 3):
            o = (k + (.5 if i % 2 else .25)) * s / 4 - s / 2 + .3
        P(m, "Brick", rbox(s, s * .9, 1.12, .1), (5.2, 4.4, .55 + i * 1.16), (0, 0, .03 * (-1) ** i))
    P(m, "Brick", rbox(3.1, 2.8, .7, .12), (5.2, 4.4, 13.1)); P(m, "Lava", rbox(1.5, .2, 1.2, .1), (5.2, 2.85, 1.1)); P(m, "Socket", rbox(1.9, .16, 1.7, .1), (5.2, 2.87, 1.25))
    for i in range(7): P(m, "Char", kit.box(q.uniform(2, 5), .7, .2), (q.uniform(-6, 5), q.uniform(-4, 5), .45), (q.uniform(-.1, .1), q.uniform(-.1, .1), q.uniform(0, 3)))
    pad(m, "Ash", 25, 21, .6, (0, 0, -.2), 3, 22)

# ================================================================ кладбище мамонтов
def bones():
    def rib(m, s, y, W, H, r, top, lean=0, tip=0):
        P(m, "Bone", sweep([(s * .6, y, top), (s * W * .55, y + lean * .3, top + .06 * H), (s * W, y + lean * .7, H * .62), (s * W * .98, y + lean, H * .25), (s * W * (.8 - tip), y + lean * 1.2, -1)], ov(r * 2, r * 1.5, 9), [1, 1, .95, .8, .45], 4))
    m = "RibCage"
    for i in range(7):
        y = -9 + i * 3; k = 1 - abs(i - 2.4) * .07
        for s in (-1, 1):
            if (i, s) != (5, 1): rib(m, s, y, 5.8 * k, 10 * k, .5, 9.6 * k, rnd.uniform(-.8, .8))
    for i in range(12):
        y = -10.5 + i * 2.05; z = 9.7 - abs(i - 4) * .2; P(m, "BoneDark" if i % 2 else "Bone", rbox(1.7, 1.55, 1.5, .4), (0, y, z), (0, 0, 0)); P(m, "Bone", sk.lathe([(.42, 0), (.3, 1.2), (.1, 2.1)], 7), (0, y, z + .5), (-.35, 0, 0))
    pad(m, "Drift", 16, 27, .9, (0, 1, -.3), 2, 20)
    m = "RibGate"        # рёбра исполина над дорогой
    for i, y in enumerate((-15, -7.5, 0, 7.5, 15)):
        k = 1 - abs(i - 2) * .035
        for s in (-1, 1): P(m, "Bone", sweep([(s * 2, y, 37 * k), (s * 20, y - 1, 38.5 * k), (s * 37, y - 1.5, 27 * k), (s * 43, y - 1, 11), (s * 42, y, -3)], ov(4.4, 3.4, 11), [1, 1, .95, .8, .55], 5))
    for i in range(12): P(m, "BoneDark" if i % 2 else "Bone", rbox(6, 3.0, 5.2, 1.1, 2), (0, -18 + i * 3.3, 37.3)); P(m, "Bone", sk.lathe([(1.4, 0), (1.0, 4), (.3, 7)], 8), (0, -18 + i * 3.3, 39.2), (-.35, 0, 0))
    m = "TuskPair"
    for s in (-1, 1): P(m, "Tusk", sweep([(s * 1.6, .6, -1), (s * 3.4, -.6, 3.2), (s * 3.6, -2.8, 6.8), (s * 1.8, -4.6, 9.2), (s * .3, -4.8, 10.4)], ov(1.7, 1.7, 12), [1, .95, .75, .5, .12], 6)); P(m, "BoneDark", sk.lathe([(1.05, 0), (1.1, .5), (.95, .9)], 12), (s * 1.75, .5, -.2), (.15, s * .35, 0))
    pad(m, "Drift", 10, 7, 1.0, (0, 0, -.3), 5, 14)
    m = "BonePile"
    def longbone(a, b, r):
        a, b = V(a), V(b); bar(m, "BoneDark", a, b, r, 8); d = (b - a).normalized(); o = d.orthogonal().normalized()
        for e in (a, b):
            for s in (-1, 1): P(m, "BoneDark", sk.sphere(r * 1.12, 8, 5), e + o * s * r * .8)
    for i in range(8):
        a = i * 2.1; longbone((math.cos(a) * 3.2, math.sin(a) * 2.8, .4 + .25 * i), (-math.cos(a + .5) * 2.6, -math.sin(a + .5) * 2.6, .8 + .28 * i), .36)
    sculpt(m, cut(U(ell((0, 0, 3.4), (1.7, 2, 1.5)), ell((0, -1.8, 2.8), (1.0, 1.5, .8)), k=.5), mirror_x(ball((.75, -1.6, 3.7), .48)), .1), (-2.2, -3.6, 1.6), (2.2, 2.4, 5.2), 420, lambda c, n: "Socket" if (abs(c.x) - .75) ** 2 + (c.y + 1.6) ** 2 + (c.z - 3.7) ** 2 < .27 else "Bone", voxel=.07, normal_eps=.05)
    pad(m, "Drift", 10, 9, .8, (0, 0, -.3), 4, 14)
    def skull(m, z0, k):
        S = lambda *p: tuple(v * k + (z0 if i == 2 else 0) for i, v in enumerate(p)); r = lambda *p: tuple(v * k for v in p)
        dome = U(ell(S(0, 1.5, 9), r(4.6, 4.4, 5)), ell(S(0, -1.5, 5.8), r(3.7, 3.4, 3.8)), mirror_x(cone(S(1.9, -3.2, 5), S(2.5, -5.4, 2.4), 1.45 * k, 1.15 * k)), mirror_x(ell(S(4, .2, 6.2), r(1.3, 2.4, 1.6))), k=1.3 * k)
        dome = cut(dome, mirror_x(ell(S(3.7, -2.5, 7.6), r(1.25, 1.3, 1.15))), .25 * k); dome = cut(dome, ell(S(0, -4.4, 8.4), r(1.7, 1.5, 1.2)), .3 * k)
        ins = lambda c: min(((abs(c.x) / k - 3.7) / 1.4) ** 2 + ((c.y / k + 2.5) / 1.45) ** 2 + (((c.z - z0) / k - 7.6) / 1.3) ** 2, (c.x / k / 1.85) ** 2 + ((c.y / k + 4.4) / 1.65) ** 2 + (((c.z - z0) / k - 8.4) / 1.35) ** 2) < 1
        sculpt(m, rough(dome, .09 * k, .9 / k, 5), S(-6.5, -8, -.5), S(6.5, 7, 15), 1500, lambda c, n: "Socket" if ins(c) else "Bone", voxel=.14 * k, normal_eps=.09 * k)
        for s in (-1, 1): P(m, "Tusk", sweep([S(s * 2.4, -4.6, 3), S(s * 3.6, -8.6, .9), S(s * 5.6, -12.6, 1.6), S(s * 5.4, -15.4, 5), S(s * 3.0, -16, 8.4)], ov(2.3 * k, 2.3 * k, 13), [1, 1, .85, .6, .14], 6))
    m = "MammothSkull"; skull(m, -.6, 1.05); pad(m, "Drift", 24, 24, 1.4, (0, 0, -.4), 3, 22)
    m = "MammothFrozen"  # мамонт, вмёрзший в глыбу льда; IceBlock в Studio прозрачный
    body = U(ell((0, 2, 9), (4.4, 7, 5)), ell((0, -3.4, 11.4), (3.9, 3.6, 4.4)), ell((0, -7.4, 12.6), (3, 2.8, 3.7)), chain([(0, -9.6, 11.4), (0, -11.4, 7), (0, -11.6, 3), (0, -10.4, 1.6)], [1.35, .95, .7, .55], k=.5), k=1.8)
    legs = U(*[chain([(x, y, 7), (x * 1.02, y, 3.2), (x, y - .2, .6)], [1.75, 1.3, 1.35], k=.4) for x in (2.5, -2.5) for y in (-3.4, 6.4)], k=.1); ears = mirror_x(ell((3.5, -6.2, 12), (.45, 1.5, 2), (0, 0, .4)))
    sculpt(m, sc.fur(U(U(body, legs, k=1.2), ears, k=.4), .2, 1.1, 3, (1, 1, 2.2)), (-6, -13.5, -.6), (6, 10, 17), 2100, lambda c, n: "MammothDark" if n.z > .45 or c.z < 1.2 else "Mammoth", voxel=.17, normal_eps=.12, refine=1)
    for s in (-1, 1): P(m, "Tusk", sweep([(s * 1.7, -9.2, 10.4), (s * 3.2, -12, 7), (s * 4.4, -15, 7), (s * 3, -17, 10.4)], ov(1.3, 1.3, 11), [1, .95, .7, .14], 5)); P(m, "Socket", sk.sphere(.32, 9, 6), (s * 2.35, -9.2, 13.4))
    sh = facets(sc.rbox((0, 1.4, 7.6), (9, 11.6, 8.8), 1.6, (0, 0, .06)), 1.1, .22, 6); g = lambda P_, f=sh: np.maximum(f(P_), -.8 - P_[:, 2])
    sculpt(m, g, (-11, -13, -1), (11, 15, 18.5), 620, mat="IceBlock", voxel=.3, normal_eps=.2)
    spikes(m, ["IceBlue", "IcePale"], 9, 12.5, 1.6, 6, .5, (0, 1.4)); pad(m, "Drift", 30, 34, 1.2, (0, 1, -.4), 7, 22)

# ================================================================ рождественская долина
def candy():
    hook = lambda H, w: [(0, 0, -1), (0, 0, H * .35), (0, 0, H * .7), (w * .12, 0, H * .9), (w * .5, 0, H), (w * .88, 0, H * .9), (w, 0, H * .74)]
    m = "CandyCane"; twisted(m, ["CandyRed", "CandyWhite"], hook(18, 6.5), .95, 16, 7.5); bow(m, (0, -1.1, 8), 1.5, "CandyGreen"); pad(m, "Drift", 6.5, 6, .9, (0, 0, -.2), 2, 14)
    m = "Lollipop"; bar(m, "CandyWhite", (0, 0, -1), (0, 0, 9), .42, 10); swirl(m, ["CandyPink", "CandyWhite", "CandyPurple"], 4.6, 1.7, (0, 0, 13.2), 36, 6)
    P(m, "CandyWhite", sk._torus(4.6, .32, 28, 6) if hasattr(sk, "_torus") else kit.torus(4.6, .32, 28, 6), (0, 0, 13.2), (PI2, 0, 0)); bow(m, (0, -.6, 8.6), 1.2, "CandyRed"); pad(m, "Drift", 5.5, 5, .8, (0, 0, -.2), 4, 14)
    drop = lambda r, h: sk.lathe([(r * .92, 0), (r, h * .12), (r * .93, h * .45), (r * .72, h * .78), (r * .4, h * .95), (0, h)], 18, caps=False)
    m = "Gumdrop"; P(m, "CandyGreen", drop(1.7, 2.8), (-1.2, .3, -.1)); P(m, "CandyPink", drop(1.35, 2.2), (1.5, -.6, -.1), (.1, .1, 0)); P(m, "CandyYellow", drop(1.0, 1.6), (.3, -1.9, -.1))
    for c, r, h in (((-1.2, .3), 1.7, 2.8), ((1.5, -.6), 1.35, 2.2), ((.3, -1.9), 1.0, 1.6)):
        for i in range(9): a = i * 2.4; q = .2 + .08 * i; P(m, "CandyWhite", kit.ico(.09, 1), (c[0] + r * .97 * math.cos(a) * (1 - q * .35), c[1] + r * .97 * math.sin(a) * (1 - q * .35), h * q))
    m = "GumdropTree"; bar(m, "CandyWhite", (0, 0, -1), (0, 0, 4), .8, 12); z = 3
    for r, h, mat in ((5.2, 6, "CandyGreen"), (4.1, 5.4, "CandyPink"), (3.0, 4.8, "CandyBlue"), (1.9, 4.2, "CandyYellow")):
        P(m, mat, drop(r, h), (0, 0, z)); P(m, "Icing", sk._torus(r * .97, .3, 22, 6) if hasattr(sk, "_torus") else kit.torus(r * .97, .3, 22, 6), (0, 0, z + .15))
        for i in range(8): a = 2 * PI * i / 8 + z; P(m, "CandyWhite", kit.ico(.24, 1), (r * .93 * math.cos(a), r * .93 * math.sin(a), z + h * .42))
        z += h * .72
    P(m, "StarGold", sk.sphere(.8, 12, 8), (0, 0, z + 1.6)); pad(m, "Drift", 7, 6.5, .9, (0, 0, -.2), 3, 14)
    m = "XmasTree"; bar(m, "Trunk", (0, 0, -1), (0, 0, 4), .9, 10); n = 20
    def tier(r, h, z, mat, w=.13):
        ring_ = lambda k, zz, wob: [(r * k * (1 + wob * math.cos(i * PI)) * math.cos(2 * PI * i / n), r * k * (1 + wob * math.cos(i * PI)) * math.sin(2 * PI * i / n), zz + (.35 * math.cos(i * PI) if wob else 0)) for i in range(n)]
        P(m, mat, loft([ring_(.35, .6, 0), ring_(1, 0, w), ring_(.62, h * .38, w * .6), ring_(.08, h, 0)]), (0, 0, z))
        P(m, "Drift", loft([ring_(.63, h * .37, w * .6), ring_(.655, h * .42, w * .6), ring_(.36, h * .7, w * .3), ring_(.085, h * 1.02, 0)]), (0, 0, z))
    for i, (r, h, z) in enumerate(((6.4, 8.4, 2.6), (5.1, 7.6, 7.4), (3.8, 6.8, 12), (2.5, 6, 16.4))):
        tier(r, h, z, "Fir" if i % 2 else "FirDark")
        for k in range(7):
            a = 2 * PI * k / 7 + i; P(m, ("CandyRed", "Glow", "CandyBlue", "CandyYellow")[(k + i) % 4], sk.sphere(.45, 7, 5), (r * .93 * math.cos(a), r * .93 * math.sin(a), z - .1))
    star = [((1.7 if k % 2 == 0 else .72) * math.sin(PI * k / 5), (1.7 if k % 2 == 0 else .72) * math.cos(PI * k / 5)) for k in range(10)]
    P(m, "StarGold", plate(star, .6, None, .12), (0, 0, 23)); pad(m, "Drift", 10, 9.4, 1, (0, 0, -.2), 2, 16)
    m = "GiftPile"
    for c, s, a, b, r, h in (((-3.4, .8, 0), 5, .2, "CandyRed", "Bow", 4.6), ((2.8, 1.4, 0), 5.6, -.25, "CandyGreen", "CandyRed", 3.6), ((-.2, -3.6, 0), 3.2, .5, "CandyBlue", "CandyWhite", 3), ((2.4, 1.2, 4), 3.4, .35, "CandyPurple", "Bow", 3), ((4.6, -3.2, 0), 2.4, -.5, "CandyYellow", "CandyRed", 2.4), ((-4, .8, 5.1), 2.6, -.3, "CandyWhite", "CandyRed", 2.4)): gift(m, c, s, a, b, r, h)
    pad(m, "Drift", 18, 14, .7, (0, -.5, -.3), 2, 18)
    m = "CandyArch"
    for s in (-1, 1):
        twisted(m, ["CandyRed", "CandyWhite"], [(s * 40, 0, -2), (s * 40, 0, 12), (s * 38, 0, 22), (s * 29, 0, 31), (s * 14, 0, 35.5), (s * 1, 0, 34)], 2.3, 18, 15, 6)
        for i in range(3): P(m, ("CandyGreen", "CandyYellow", "CandyBlue")[i], drop(3 - .4 * i, 4.6 - .5 * i), (s * (44.5 - 9 * (i == 1)), -4 + i * 4, -.3))
        pad(m, "Drift", 14, 13, 1.3, (s * 40, 0, -.4), 3 + s, 16)
    bow(m, (0, -2.4, 34), 5.5, "CandyGreen")
    P(m, "StarGold", sk.lathe([(2.7, 0), (2.5, .5), (1.9, 1.7), (1.5, 3.2), (.6, 4.2), (0, 4.4)], 18, caps=False), (0, -.6, 26.6)); P(m, "CandyRed", sk.sphere(.8, 12, 8), (0, -.6, 26.4)); bar(m, "CandyWhite", (0, -.6, 30.8), (0, -.6, 34), .25, 8)
    m = "GingerHouse"    # пряничный домик, дверь к дороге (-Y)
    P(m, "Ginger", rbox(18, 14, 9, .3), (0, 0, 4.5)); tri = [(-9, 0), (9, 0), (0, 9.5)]
    for y in (-6.9, 6.9): P(m, "Ginger", plate([(-9, 0), (9, 0), (0, 9.4)], .7, None, .1), (0, y, 8.9))
    sl = math.atan2(9.4, 9); L = math.hypot(9.4, 9) + 1.9
    for s in (-1, 1):
        rot = (0, s * sl, 0); c = V((s * (4.5 + .35), 0, 13.6 + .4)); ex = V((math.cos(sl), 0, -s * math.sin(sl) * 1.0)); nx = V((s * math.sin(sl), 0, math.cos(sl)))
        P(m, "GingerDark", rbox(L, 17, .8, .2), c, rot); P(m, "Icing", rbox(L * .97, 16.4, .5, .2), c + nx * .6, rot)
        for i in range(5):
            for k in range(6): P(m, ("CandyRed", "CandyGreen", "CandyYellow", "CandyBlue", "CandyPink")[(i * 2 + k) % 5], sk.lathe([(.85, 0), (.78, .35), (.45, .6), (0, .68)], 12, caps=False), c + nx * .82 + ex * ((i - 2) * L / 5.4) + V((0, (k - 2.5) * 2.7, 0)), rot)
        for i in range(9): P(m, "Icing", drop(.62, 1.3 + .5 * math.sin(i * 2)), V((s * 9.9, -8 + i * 2, 8.75)), (PI, 0, 0))
    twisted(m, ["CandyRed", "CandyWhite"], [(0, -9, 19.2), (0, 0, 19.4), (0, 9, 19.2)], .75, 12, 4, 4)
    for x in (-9, 9):
        for y in (-7, 7): twisted(m, ["CandyRed", "CandyWhite"], [(x, y, -.5), (x, y, 4), (x, y, 9.2)], .6, 12, 4, 4)
    P(m, "GingerDark", rbox(4.2, .5, 6.4, .3, 2), (0, -7.15, 3.2)); P(m, "Icing", ring(2.1, .28, 20, 6), (0, -7.4, 6.2), (PI2, 0, 0)); P(m, "CandyYellow", sk.sphere(.35, 10, 7), (1.2, -7.5, 3.1))
    for x in (-5.6, 5.6):
        P(m, "Glow", rbox(3, .3, 3, .1), (x, -7.1, 5)); P(m, "Icing", rbox(3.6, .4, .4, .1), (x, -7.2, 6.6)); P(m, "Icing", rbox(3.9, .8, .5, .15), (x, -7.4, 3.4)); P(m, "Icing", rbox(.3, .35, 3, .06), (x, -7.25, 5)); P(m, "Icing", rbox(3, .35, .3, .06), (x, -7.25, 5))
    P(m, "Glow", sk.lathe([(1.3, 0), (1.3, .3)], 18), (0, -7.1, 12.2), (PI2, 0, 0)); P(m, "Icing", ring(1.4, .25, 20, 6), (0, -7.4, 12.2), (PI2, 0, 0))
    P(m, "GingerDark", rbox(2.4, 2.4, 5, .2), (4.6, 3, 17.6)); P(m, "Icing", rbox(2.9, 2.9, .9, .3), (4.6, 3, 20.1))
    for s in (-1, 1): bar(m, "CandyWhite", (s * 11.5, -8, -1), (s * 11.5, -8, 4.2), .25, 8); swirl(m, ["CandyRed", "CandyWhite"], 1.8, .8, (s * 11.5, -8, 5.8), 24, 4)
    pad(m, "Drift", 27, 22, .7, (0, 0, -.3), 3, 24)

only = os.environ.get("GROUP")      # GROUP=bones: только посчитать сетки этой местности в кэш
for q in (ice, lava, burnt, bones, candy):
    if not only or q.__name__ == only: rnd.seed(7); t0 = time.time(); q(); print("GROUP", q.__name__, round(time.time() - t0, 1), flush=True)
if only: sys.exit(0)
RU = dict(IceSpireA="Ледяной шпиль", IceSpireB="Двойной шпиль", IceSpireC="Ледяной веер", IceCrystal="Светящийся кристалл", IceArch="Ледяная арка над дорогой", IceGeode="Жеода",
    BasaltA="Базальтовые столбы", BasaltB="Базальтовая ступень", LavaRock="Камень с лавой", LavaPool="Лавовое озеро", LavaVent="Малый вулкан", BasaltGate="Базальтовые ворота",
    CharTreeA="Обгоревшая сосна", CharTreeB="Кривое обгоревшее дерево", CharTreeC="Высокое обгоревшее дерево", CharStump="Тлеющий пень", BurntCabin="Сгоревшая избушка",
    RibCage="Скелет мамонта", RibGate="Рёбра исполина над дорогой", TuskPair="Пара бивней", BonePile="Груда костей", MammothSkull="Череп мамонта", MammothFrozen="Мамонт во льду",
    CandyCane="Леденцовая трость", Lollipop="Леденец", Gumdrop="Мармеладки", GumdropTree="Мармеладная ёлка", XmasTree="Наряженная ёлка", GiftPile="Подарки", CandyArch="Леденцовая арка", GingerHouse="Пряничный домик")
for m in MODELS:
    NOTES[m] = RU[m]
    lo = [min(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]; hi = [max(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]
    TARGET[m] = tuple(round(h - l, 2) for l, h in zip(lo, hi))
build("Biomes", kit.OUT)
