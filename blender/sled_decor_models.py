# Украшения саней (гараж): полозья, сиденья, фигура на носу, корма, борта, флажок.
# Запуск: blender --background --factory-startup --python sled_decor_models.py -- Models/Decor [render]
#
# Система координат — как у sled_models.py: Blender (x, вдоль, высота), перёд саней = -Y, земля = z 0,
# центр Base саней = (0, 0, 1.6). Точка опоры каждой модели в Studio = центр Base.
# Меши Classic<Role> (Body, Trim, Metal, Frame, Seat) перекрашиваются в игре под скин и окраску;
# остальные материалы (Gold, Ice, Snow…) — свои цвета.
# Модели Show* — только для превью (сани целиком), в игру не импортируются.
import os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# помощники и сами сани из sled_models.py (до раздела Scout): R, bx, bar, seat, sleigh, скины
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sled_models.py"), encoding="utf-8").read()
exec(_src[:_src.index("# ================================================================ 2. Scout")], globals())
# гладкие примитивы: подменяют box, cyl, sphere, torus, tube, prism, ico, rsec из kit и sled_models
import smooth_kit
for _n in ("box", "bx", "cyl", "lathe", "sphere", "torus", "ico", "tube", "prism", "rsec", "sheet", "cushion", "smooth_pts", "sweep_round", "needles"):
    globals()[_n] = getattr(smooth_kit, _n)
setskin("Classic")
PALETTE["Leather"] = ((122, 74, 44), "Leather")
PALETTE["Pink"] = ((246, 140, 180), "SmoothPlastic")

def W(x, a, h):
    return Vector((x, a, h))

def path(m, mat, pts, w, t, bevel=0.05):
    """одна гладкая лента по точкам (x, вдоль, высота)"""
    put(m, mat, sweep_round(smooth_pts(pts), rsec(w, t)), smooth=True)

def tubes(m, mats, pts, r, n=8, step=0.8):
    """гладкая труба в полоску: путь делится на равные куски, цвета по очереди"""
    P = smooth_pts(pts, 6)
    dense = [P[0]]
    for a, b in zip(P, P[1:]):
        k = max(1, int((b - a).length / 0.3))
        dense += [a.lerp(b, i / k) for i in range(1, k + 1)]
    total = sum((b - a).length for a, b in zip(dense, dense[1:]))
    cnt = max(2, round(total / step)); cur, acc, idx = [dense[0]], 0.0, 0
    def flush():
        a, b = cur[0], cur[-1]
        c = list(cur) if len(cur) > 2 else [a, (a + b) / 2, b]
        c[0] = a - (c[1] - a).normalized() * 0.05
        rr = r * (1.0 if idx % 2 == 0 else 1.03)
        k = seg_(rr)
        put(m, mats[idx % len(mats)], sweep_round(c, [(rr * math.cos(2 * math.pi * i / k), rr * math.sin(2 * math.pi * i / k)) for i in range(k)]), smooth=True)
    for a, b in zip(dense, dense[1:]):
        acc += (b - a).length; cur.append(b)
        if acc >= total / cnt * (idx + 1) - 1e-6 or b is dense[-1]:
            if len(cur) > 1: flush()
            cur = [b]; idx += 1
seg_ = lambda r: smooth_kit.seg(r, 6, 16)
# полотна: сглаженные нормали прячут сетку, поэтому хватает половины делений
sheet = lambda nu, nv, fn, t: smooth_kit.sheet(max(2, round(nu * 0.5)), nv if nv <= 3 else max(3, round(nv * 0.5)), fn, t)
def star(r, depth, k=0.45, n=5):
    """выпуклая звезда с гранями-лучами и скруглённой кромкой"""
    prof = []
    for i in range(n * 2):
        a = math.pi / 2 + i * math.pi / n
        rr = r if i % 2 == 0 else r * k
        prof.append((math.cos(a) * rr, math.sin(a) * rr))
    bm = bmesh.new()
    rim = [bm.verts.new((x, 0, z)) for x, z in prof]
    a, b = bm.verts.new((0, -depth * 0.8, 0)), bm.verts.new((0, depth * 0.8, 0))
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        bm.faces.new((a, rim[i], rim[j])); bm.faces.new((b, rim[j], rim[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.045 * r, offset_type='OFFSET', segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    return bm

def bow(m, mat, p, s=1.0, tails=True):
    """бант: две петли из ленты, узел и хвостики; p — узел, смотрит в -Y"""
    p = Vector(p)
    for sx in (-1, 1):
        def loop(u, v, sx=sx):
            a = 2 * math.pi * u
            r = 0.5 * (1 - math.cos(a))
            w = (0.16 + 0.2 * r) * s
            return p + Vector((sx * r * 0.95 * s, (v - 0.5) * 2 * w * 0.75, (0.36 * math.sin(a) * (0.35 + r) + 0.12 * r) * s))
        put(m, mat, sheet(28, 5, loop, 0.045 * s), smooth=True)
        if tails:
            def tail(u, v, sx=sx):
                w = (0.11 + 0.1 * u) * s
                return p + Vector((sx * (0.08 + 0.5 * u) * s + (v - 0.5) * 2 * w, -0.07 * s * math.sin(u * 5), (-0.95 * u + 0.2 * u ** 2 * (1 - abs(v * 2 - 1))) * s))
            put(m, mat, sheet(12, 4, tail, 0.045 * s), smooth=True)
    put(m, mat, sphere(0.17 * s, 10, 8, (1, 1.25, 1.1)), p, smooth=True)
def bell(m, mat, p, s=1.0, down=True):
    """колокольчик: одно тело вращения с раструбом, ушко и язычок; p — верх"""
    p = Vector(p)
    prof = [(0.40, -0.84), (0.47, -0.86), (0.53, -0.90), (0.55, -0.86), (0.51, -0.79), (0.44, -0.68), (0.385, -0.54), (0.35, -0.40), (0.315, -0.27), (0.25, -0.16), (0.15, -0.09), (0.04, -0.07)]
    put(m, mat, lathe([(r * s, z * s) for r, z in prof]), p, smooth=True)
    put(m, mat, torus(0.36 * s, 0.022 * s), p - Vector((0, 0, 0.44 * s)), smooth=True)
    put(m, mat, torus(0.09 * s, 0.03 * s), p - Vector((0, 0, 0.01 * s)), (math.pi / 2, 0, 0), smooth=True)
    put(m, mat, sphere(0.13 * s), p - Vector((0, 0, 0.93 * s)), smooth=True)
def horn(m, pts, r0, r1, mat="Antler"):
    """рог: гладкая трубка, сужается к концу"""
    P = smooth_pts(pts, 8); n = len(P) - 1
    sec = [(r0 * math.cos(k * math.pi / 8), r0 * math.sin(k * math.pi / 8)) for k in range(16)]
    put(m, mat, sweep_round(P, sec, [1 + (r1 / r0 - 1) * (i / n) for i in range(n + 1)]), smooth=True)

CURL = [(-9.5, 0.3), (-10.6, 0.5), (-11.5, 1.15), (-12.0, 2.0), (-12.05, 2.9), (-11.7, 3.6), (-11.1, 3.85)]
TAIL = [(13.2, 0.3), (13.9, 0.65)]
POSTS = (-6.0, 0.0, 6.0, 11.5)
SEATS = (-3.9, -0.3, 3.3, 6.9)
DECOR = {}          # имя -> (слот, название, описание)

def reg(name, slot, title, note, size):
    DECOR[name] = (slot, title, note)
    TARGET[name] = size
    AUDIT_SKIP[name] = {"floating", "zfight"}          # висят на санях, сами по себе не стоят
    NOTES[name] = f"Украшение саней, слот «{slot}»: {title}. {note} Ставится в систему координат саней (опора = центр Base)."

# ================================================================ полозья (вместо штатных ClassicMetal)
def run_swan(m):
    for sx in (-1, 1):
        x = sx * 2.6
        neck = [(-9.5, 0.3), (-11.0, 0.55), (-12.3, 1.3), (-12.8, 2.3), (-12.4, 3.25), (-11.6, 3.55), (-11.1, 3.85)]
        tail = [(13.2, 0.3), (14.2, 0.8), (14.6, 1.6), (14.2, 2.1), (13.7, 2.0)]
        path(m, M, [W(x, a, h) for a, h in tail[::-1] + neck], 0.6, 0.45)
        put(m, T, sphere(0.3, 10, 6), W(x, 13.75, 2.05), smooth=True)
reg("RunSwan", "Runners", "Swan Neck", "Тонкие полозья с высокой шеей спереди и завитком сзади.", (5.8, 27.8, 4.3))

def run_twin(m):
    for sx in (-1, 1):
        for off in (-0.45, 0.45):
            x = sx * 2.6 + off
            pts = [W(x if i < 3 else sx * 2.6 + off * (1 - (i - 2) / 4), a, h) for i, (a, h) in enumerate(CURL)]
            path(m, M, [W(x, a, h) for a, h in TAIL[::-1]] + pts, 0.32, 0.46)
        for a in POSTS + (-9.0, 12.8):
            put(m, F, bx(1.2, 0.3, 0.25, 0.04), W(sx * 2.6, a, 0.45))
reg("RunTwin", "Runners", "Twin Blades", "По два тонких лезвия с каждой стороны, сходятся к носу.", (6.5, 26.0, 4.0))

def run_racer(m):
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, M, bx(0.7, 23.6, 0.35, 0.08), W(x, 1.9, 0.18))
        put(m, "Steel", bx(0.3, 23.8, 0.08), W(x, 1.9, 0.02))
        bar(m, M, W(x, -9.8, 0.25), W(x, -11.1, 3.85), 0.6, 0.35, 0.06)
        bar(m, M, W(x, -9.0, 0.3), W(x, -10.6, 2.0), 0.5, 0.3, 0.05)
        for a in POSTS:
            put(m, M, bx(0.5, 0.6, 0.4, 0.05), W(x, a, 0.5))
        fin = [(13.7, 0.3), (12.0, 0.3), (13.2, 2.0), (13.9, 2.1)]
        put(m, T, prism([(a, h) for a, h in fin], 0.16), W(x, 0, 0), (0, 0, math.pi / 2))
reg("RunRacer", "Runners", "Racing Blades", "Низкие гоночные полозья с хромом, прямой стойкой на нос и килями сзади.", (5.9, 25.0, 4.0))

def run_skis(m):
    for sx in (-1, 1):
        x = sx * 2.6
        ln = [(13.8, 0.35), (12.7, 0.12), (-9.7, 0.12), (-11.0, 0.35), (-12.0, 0.95), (-12.4, 1.5)]
        path(m, "LightWood", [W(x, a, h) for a, h in ln], 1.5, 0.22)
        put(m, "Red", sweep_round(smooth_pts([W(x, a, h) for a, h in ln]), [(a, b + 0.1) for a, b in rsec(0.36, 0.07)]), smooth=True)
        for a in POSTS:
            put(m, M, bx(0.6, 0.9, 0.45, 0.06), W(x, a, 0.42))
            put(m, "Leather", bx(1.56, 0.25, 0.12), W(x, a + 0.6, 0.26))
        bar(m, M, W(x, -9.0, 0.3), W(x, -11.1, 3.85), 0.45, 0.4, 0.06)
reg("RunSkis", "Runners", "Wooden Skis", "Широкие деревянные лыжи с красной полосой и стальными стойками.", (6.7, 26.5, 4.1))

def run_candy(m):
    for sx in (-1, 1):
        x = sx * 2.6
        flat = [W(x, a, 0.32) for a in [13.2 - i * 1.1 for i in range(21)]] + [W(x, -9.5, 0.32)]
        curl = [W(x, a, h + 0.02) for a, h in CURL[1:]]
        tail = [W(x, 13.9, 0.7), W(x, 13.2, 0.32)]
        tubes(m, ("White", "Red"), tail[:1] + flat + curl, 0.32, 10)
reg("RunCandy", "Runners", "Candy Cane", "Круглые полозья в красно-белую полоску, как леденец.", (5.9, 25.0, 4.2))

def run_frost(m):
    for sx in (-1, 1):
        x = sx * 2.6
        path(m, "Ice", [W(x, a, h) for a, h in TAIL[::-1] + CURL], 0.8, 0.55)
        for i, a in enumerate((-8.0, -5.0, -2.0, 1.0, 4.0, 7.0, 10.0, 12.6)):
            ln = 0.6 + 0.35 * ((i * 7) % 3)
            for da, k2, tilt in ((0, 1.0, 0.95), (0.28, 0.65, 0.6), (-0.26, 0.55, 1.2)):
                L2 = ln * k2
                put(m, "Ice", ico(0.17 * (0.6 + 0.4 * k2), 1, (1, 1, L2 * 4)), W(x + sx * (0.35 + L2 * 0.4 * math.sin(tilt)), a + da, 0.35 + L2 * 0.5 * math.cos(tilt)), (0, sx * tilt, 0))
        put(m, "Crystal", ico(0.32, 1, (1, 1, 1.6)), W(x, -11.1, 4.2))
reg("RunFrost", "Runners", "Frost Blades", "Ледяные полозья с кристаллами, торчащими наружу.", (7.4, 25.5, 4.7))

def run_royal(m):
    for sx in (-1, 1):
        x = sx * 2.6
        path(m, "Gold", [W(x, a, h) for a, h in [(14.0, 1.7), (14.4, 1.3)] + TAIL[::-1] + CURL], 0.8, 0.52)
        for side_ in (-1, 1):                                  # витые канты вдоль ленты
            put(m, "Gold", tube([W(x + side_ * 0.4, a, h + 0.2) for a, h in TAIL[::-1] + CURL[:-1]], 0.07), smooth=True)
        for a in (-6.5, -1.0, 4.5, 10.0):
            put(m, "Gold", torus(0.32, 0.07, 12, 4), W(x + sx * 0.42, a, 0.3), (0, math.pi / 2, 0))
            put(m, "BulbRed", sphere(0.14, 8, 5), W(x + sx * 0.45, a, 0.3), smooth=True)
        put(m, "Gold", sphere(0.28, 10, 6), W(x, 13.9, 1.75), smooth=True)
reg("RunRoyal", "Runners", "Royal Gold", "Золотые полозья с завитками и рубинами по бокам.", (6.3, 26.0, 4.0))

def run_truss(m):
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, M, bx(0.35, 20.0, 0.2, 0.04), W(x, 1.5, 0.62))
        for i in range(11):
            a0 = -8.5 + i * 2.0
            bar(m, F, W(x, a0, 0.2), W(x, a0 + 1.0, 0.6), 0.22, 0.18, 0.03)
            bar(m, F, W(x, a0 + 1.0, 0.6), W(x, a0 + 2.0, 0.2), 0.22, 0.18, 0.03)
        path(m, M, [W(x, a, h) for a, h in TAIL[::-1] + CURL], 0.5, 0.34)
reg("RunTruss", "Runners", "Truss Runners", "Лёгкие решётчатые полозья: нижняя и верхняя балка с раскосами.", (5.7, 25.0, 4.0))

def run_tube(m):
    for sx in (-1, 1):
        x = sx * 2.6
        pts = [W(x, 14.0, 1.3), W(x, 14.4, 0.7), W(x, 13.6, 0.28), W(x, -9.5, 0.28)] + [W(x, a, h) for a, h in CURL[1:]]
        put(m, "Steel", tube(pts, 0.28, 10), smooth=True)
        for a in POSTS:
            put(m, "Steel", cyl(0.12, 0.4, 6), W(x, a, 0.6))
reg("RunTube", "Runners", "Chrome Tube", "Хромированная труба, загнутая петлёй сзади и завитком спереди.", (5.8, 26.0, 4.2))

def run_skate(m):
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, "Steel", bx(0.18, 23.4, 0.35, 0.03), W(x, 1.85, 0.18))
        bar(m, "Steel", W(x, -9.9, 0.18), W(x, -10.7, 0.6), 0.18, 0.35, 0.03)
        for a in POSTS + (-9.0, 13.0):
            put(m, M, prism([(-0.55, 0.3), (0.55, 0.3), (0.4, 0.62), (-0.4, 0.62)], 0.6), W(x, a, 0), (0, 0, math.pi / 2))
        put(m, M, bx(0.5, 22.4, 0.14, 0.04), W(x, 2.0, 0.62))
        put(m, "Steel", tube([W(x, -9.5, 0.6), W(x, -10.8, 1.0), W(x, -11.6, 2.0), W(x, -11.7, 3.0), W(x, -11.1, 3.85)], 0.16, 8), smooth=True)
reg("RunSkate", "Runners", "Ice Skates", "Тонкие коньковые лезвия на держателях, как у фигурных коньков.", (5.6, 25.0, 4.0))

# ================================================================ сиденья (вместо штатных ClassicSeat)
def grips(m, mat=None):
    for sx in (-1, 1):
        put(m, mat or S, cyl(0.2, 0.6, 8), (sx * 0.95, -5.05, 5.2), (0, math.pi / 2, 0), smooth=True)

def seat_sofa(m):
    for i, z in enumerate(SEATS):
        put(m, S, cushion(2.7, 2.6, 0.75, 0.45), W(0, z, 2.3), smooth=True)
        put(m, T, tube([W(x_, z - 1.22, 2.3) for x_ in (-1.15, 0, 1.15)], 0.05), smooth=True)
        if i < 3:
            for bx_ in (-0.68, 0.68):
                put(m, S, cushion(1.4, 0.65, 1.6, 0.5), W(bx_, z + 1.4, 3.05), (-0.12, 0, 0), smooth=True)
                put(m, T, sphere(0.09), W(bx_, z + 1.06, 3.1), smooth=True)
            for sx in (-1, 1):
                put(m, S, cyl(0.28, 2.3), W(sx * 1.32, z + 0.1, 2.6), (math.pi / 2, 0, 0), smooth=True)
                put(m, T, sphere(0.1, scale=(1, 0.5, 1)), W(sx * 1.32, z - 1.06, 2.6), smooth=True)
    grips(m)
reg("SeatSofa", "Seats", "Plush Sofa", "Пухлые диванные подушки с валиками-подлокотниками и пуговицами.", (3.2, 13.5, 3.6))

def seat_throne(m):
    for i, z in enumerate(SEATS):
        put(m, S, cushion(2.6, 2.6, 0.7, 0.35), W(0, z, 2.27), smooth=True)
        put(m, "Gold", tube([W(x_, z - 1.3, 2.2) for x_ in (-1.3, 0, 1.3)], 0.08), smooth=True)
        if i < 3:
            put(m, S, cushion(2.35, 0.5, 2.5, 0.4), W(0, z + 1.42, 3.5), (-0.1, 0, 0), smooth=True)
            rim = [W(-1.3, z + 1.58, 2.15), W(-1.32, z + 1.4, 3.6), W(-1.25, z + 1.3, 4.6), W(-0.65, z + 1.25, 4.95), W(0, z + 1.23, 5.3), W(0.65, z + 1.25, 4.95), W(1.25, z + 1.3, 4.6), W(1.32, z + 1.4, 3.6), W(1.3, z + 1.58, 2.15)]
            put(m, "Gold", tube(rim, 0.11), smooth=True)
            for k, r_ in ((2, 0.17), (4, 0.22), (6, 0.17)):
                put(m, "Gold", sphere(r_), rim[k] + W(0, 0, 0.12), smooth=True)
            put(m, "Gold", torus(0.21, 0.06), W(0, z + 1.1, 4.45), (math.pi / 2, 0, 0), smooth=True)
            put(m, "BulbRed", sphere(0.18, scale=(1, 0.7, 1)), W(0, z + 1.1, 4.45), smooth=True)
            for bx_ in (-0.6, 0, 0.6):
                for h in (3.1, 3.75):
                    put(m, "Gold", sphere(0.06), W(bx_, z + 1.2 - (h - 3.5) * 0.1, h), smooth=True)
    grips(m, "Gold")
reg("SeatThrone", "Seats", "Royal Throne", "Высокие троны с золотой рамой и рубином на спинке.", (2.9, 13.4, 3.5))

def seat_bucket(m):
    for i, z in enumerate(SEATS):
        put(m, S, cushion(2.1, 2.4, 0.55, 0.3), W(0, z, 2.2), smooth=True)
        for sx in (-1, 1):
            put(m, S, cushion(0.6, 2.45, 0.75, 0.5), W(sx * 1.12, z, 2.42), smooth=True)
            put(m, T, tube([W(sx * 1.2, z - 1.0, 2.72), W(sx * 1.22, z, 2.8), W(sx * 1.2, z + 1.0, 2.72)], 0.045), smooth=True)
        put(m, T, cushion(0.5, 2.3, 0.6, 0.3), W(0, z, 2.2), smooth=True)
        if i < 3:
            put(m, S, cushion(2.0, 0.5, 1.8, 0.35), W(0, z + 1.35, 3.15), (-0.15, 0, 0), smooth=True)
            put(m, T, cushion(0.5, 0.56, 1.75, 0.35), W(0, z + 1.35, 3.15), (-0.15, 0, 0), smooth=True)
            put(m, S, cushion(1.35, 0.45, 0.75, 0.45), W(0, z + 1.52, 4.25), (-0.15, 0, 0), smooth=True)
            for sx in (-1, 1):
                put(m, S, cushion(0.6, 0.65, 1.75, 0.5), W(sx * 1.1, z + 1.22, 3.1), (-0.15, 0, sx * 0.3), smooth=True)
                put(m, "Coal", sphere(0.14, scale=(1.3, 0.35, 0.7)), W(sx * 0.5, z + 1.17, 3.75), smooth=True)
    grips(m)
reg("SeatBucket", "Seats", "Racing Buckets", "Гоночные ковши с боковой поддержкой и полосой посередине.", (3.0, 13.3, 2.6))

def seat_bench(m):
    for i, z in enumerate(SEATS):
        for k in (-0.85, 0, 0.85):
            put(m, "LightWood", bx(2.8, 0.75, 0.18, 0.04), W(0, z + k, 2.2))
        put(m, "DarkWood", bx(2.6, 0.3, 0.25, 0.03), W(0, z, 2.04))
        if i < 3:
            for sx in (-1, 1):
                put(m, "DarkWood", bx(0.22, 0.22, 1.5, 0.03), W(sx * 1.2, z + 1.35, 2.95), (-0.12, 0, 0))
            for h in (2.6, 3.05, 3.5):
                put(m, "LightWood", bx(2.8, 0.15, 0.32, 0.04), W(0, z + 1.42 + (h - 2.6) * 0.12, h), (-0.12, 0, 0))
    grips(m, "LightWood")
reg("SeatBench", "Seats", "Wooden Benches", "Деревянные скамейки из реек с решётчатой спинкой.", (2.9, 13.2, 1.9))

def seat_fur(m):
    import random
    for i, z in enumerate(SEATS):
        mat = "WolfFur" if i % 2 else "White"
        rnd = random.Random(i)
        put(m, mat, lumpy(cushion(2.75, 2.7, 0.7, 0.45), 0.09, 2.6, i, False), W(0, z, 2.3), smooth=True)
        def tufts(cx, cy, cz, rx, ry, rz, count, only_front=False):
            bm = bmesh.new()
            for _ in range(count):
                a = rnd.uniform(0, 2 * math.pi); h = rnd.uniform(-0.5, 0.75)
                o = Vector((math.cos(a) * math.sqrt(1 - h * h), math.sin(a) * math.sqrt(1 - h * h), h))
                b = Vector((o.x * rx, o.y * ry, o.z * rz)); d = (Vector((o.x, o.y, o.z * 0.5 - 0.45))).normalized()
                sd = d.cross(Vector((0.1, 0.2, 1))).normalized(); up = sd.cross(d)
                L, w = rnd.uniform(0.22, 0.36), rnd.uniform(0.07, 0.11)
                v = [bm.verts.new(b - d * 0.1 + sd * w * math.cos(k * math.pi / 3) + up * w * 0.6 * math.sin(k * math.pi / 3)) for k in range(6)]
                tip = bm.verts.new(b + d * L)
                for k in range(6): bm.faces.new((v[k], v[(k + 1) % 6], tip))
                bm.faces.new(v[::-1])
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            put(m, mat, bm, (cx, cy, cz), smooth=True)
        tufts(0, z, 2.28, 1.27, 1.25, 0.3, 90)
        if i < 3:
            put(m, mat, lumpy(cushion(2.7, 0.62, 1.6, 0.5), 0.09, 2.6, i + 5, False), W(0, z + 1.45, 3.0), (-0.12, 0, 0), smooth=True)
            tufts(0, z + 1.45, 3.0, 1.25, 0.26, 0.72, 70)
    grips(m, "WolfFur")
reg("SeatFur", "Seats", "Fur Pelts", "Мягкие меховые шкуры, серые и белые через одну.", (3.2, 13.3, 1.9))

def seat_gifts(m):
    cols = ("GiftPaper", "Green", "Blue", "GiftPaper")
    for i, z in enumerate(SEATS):
        put(m, cols[i], cushion(2.6, 2.6, 0.8, 0.3), W(0, z, 2.27), smooth=True)
        put(m, "Gold", cushion(2.68, 0.36, 0.86, 0.3), W(0, z, 2.27), smooth=True)
        put(m, "Gold", cushion(0.36, 2.68, 0.86, 0.3), W(0, z, 2.27), smooth=True)
        if i < 3:
            put(m, cols[i], cushion(2.4, 0.6, 1.5, 0.35), W(0, z + 1.42, 2.98), (-0.12, 0, 0), smooth=True)
            put(m, "Gold", cushion(0.34, 0.66, 1.55, 0.35), W(0, z + 1.42, 2.98), (-0.12, 0, 0), smooth=True)
            bow(m, "Gold", W(0, z + 1.32, 3.8), 0.8, tails=False)
    grips(m, "Gold")
reg("SeatGifts", "Seats", "Gift Cushions", "Подушки-подарки в обёртке с золотой лентой и бантом.", (2.9, 13.3, 2.4))

def seat_knit(m):
    def blanket(z, j, n, back):
        """полоса пледа с рубчиком вязки"""
        w0, w1 = j / n, (j + 1) / n
        def f(u, v):
            x = (u - 0.5) * 2.72
            rib = 0.028 * math.sin(u * 2 * math.pi * 9)
            t = w0 + (w1 - w0) * v
            puff = 0.035 * math.sin(math.pi * v)
            droop = 0.28 * max(0.0, abs(x) - 1.2)
            if back:                                                  # перекинут через спинку: спереди вверх, сверху, сзади вниз
                a = t * 3.0
                if a < 1.25: y, h = -0.31, -0.55 + a
                elif a < 1.75: q = (a - 1.25) / 0.5 * math.pi; y, h = -0.31 * math.cos(q), 0.7 + 0.2 * math.sin(q)
                else: y, h = 0.31, 0.7 - (a - 1.75)
                s_ = -1 if a < 1.5 else 1
                return Vector((x, z + 1.42 + y + s_ * (rib + puff) - (h * 0.12 * -1 if False else 0), 3.0 + h))
            return Vector((x, z + 0.75 - t * 1.35, 2.58 + rib + puff - droop))
        return sheet(36, 2, f, 0.05)
    for i, z in enumerate(SEATS):
        put(m, S, cushion(2.6, 2.6, 0.7, 0.35), W(0, z, 2.22), smooth=True)
        for j in range(4):
            put(m, "Red" if j % 2 == 0 else "White", blanket(z, j, 4, False), smooth=True)
        if i < 3:
            put(m, S, cushion(2.6, 0.55, 1.55, 0.35), W(0, z + 1.42, 2.95), smooth=True)
            for j in range(7):
                put(m, "Red" if j % 2 == 0 else "White", blanket(z, j, 7, True), smooth=True)
    grips(m, "Red")
reg("SeatKnit", "Seats", "Cozy Knit", "Подушки с вязаным пледом в красно-белую полоску.", (2.7, 13.4, 1.9))

def seat_saddle(m):
    def hide(z):
        def f(u, v):
            a, b = (u - 0.5) * 2, (v - 0.5) * 2
            h = 2.5 - 0.5 * abs(a) ** 2.2 + 0.36 * max(0, b) ** 3 + 0.2 * max(0, -b) ** 3 - 0.08 * (1 - b * b)
            return Vector((a * 1.1 * (1 - 0.22 * b * b), z + b * 1.25, h))
        return f
    for z in SEATS:
        put(m, "Leather", sheet(16, 16, hide(z), 0.16), smooth=True)
        put(m, "Leather", cushion(1.3, 1.8, 0.5, 0.6), W(0, z + 0.05, 2.4), smooth=True)
        put(m, "Leather", tube([W(-0.75, z + 1.12, 2.5), W(-0.45, z + 1.2, 2.85), W(0, z + 1.22, 2.97), W(0.45, z + 1.2, 2.85), W(0.75, z + 1.12, 2.5)], 0.13), smooth=True)
        put(m, "Leather", lathe([(0.2, 0), (0.13, 0.12), (0.1, 0.3), (0.14, 0.42), (0.2, 0.48), (0.19, 0.55), (0.1, 0.59)]), W(0, z - 1.05, 2.5), smooth=True)
        for sx in (-1, 1):
            put(m, "Leather", tube([W(sx * 0.95, z, 2.25), W(sx * 1.1, z, 2.05), W(sx * 1.1, z, 1.85)], 0.06), smooth=True)
            put(m, "Iron", tube([W(sx * 1.1, z, 1.88), W(sx * 1.1, z - 0.17, 1.72), W(sx * 1.1, z - 0.2, 1.5), W(sx * 1.1, z + 0.2, 1.5), W(sx * 1.1, z + 0.17, 1.72), W(sx * 1.1, z, 1.88)], 0.045), smooth=True)
            for dy in (-0.5, 0.5):
                put(m, "Iron", sphere(0.06), W(sx * 0.78, z + dy, 2.4), smooth=True)
    grips(m, "Leather")
reg("SeatSaddle", "Seats", "Saddles", "Кожаные сёдла с луками и стременами, без спинок.", (2.4, 13.6, 1.5))

def seat_snow(m):
    for i, z in enumerate(SEATS):
        put(m, "Snow", lumpy(sphere(1.0, 14, 8, (1.3, 1.3, 0.42)), 0.06, 2.5, i), W(0, z, 2.35), smooth=True)
        if i < 3:
            put(m, "Snow", lumpy(sphere(1.0, 14, 8, (1.25, 0.45, 0.85)), 0.06, 2.5, i + 3, False), W(0, z + 1.45, 3.1), smooth=True)
            put(m, "Coal", sphere(0.1, 6, 4), W(-0.35, z + 1.0, 3.35), smooth=True)
            put(m, "Coal", sphere(0.1, 6, 4), W(0.35, z + 1.0, 3.35), smooth=True)
            put(m, "Carrot", lathe([(0.10, -0.25), (0.11, -0.2), (0.08, 0), (0.045, 0.2), (0.01, 0.28)]), W(0, z + 0.85, 3.15), (math.pi / 2, 0, 0), smooth=True)
    grips(m, "Snow")
reg("SeatSnow", "Seats", "Snow Cushions", "Сиденья-сугробы, на спинках — рожицы снеговика.", (2.7, 13.4, 2.2))

# ================================================================ фигура на носу (на перекладине между завитками)
NB = W(0, -11.7, 3.75)

def nose_star(m):
    put(m, "Gold", cyl(0.14, 1.3, 8), NB + W(0, 0.06, 0.6), smooth=True)
    put(m, "Gold", star(1.2, 0.35), NB + W(0, 0, 1.6))
    put(m, "Gold", sphere(0.2, 8, 5), NB + W(0, -0.2, 1.6), smooth=True)
reg("NoseStar", "Nose", "North Star", "Золотая звезда, смотрит вперёд.", (2.4, 0.5, 2.8))

def nose_bell(m):
    put(m, "Red", bx(0.18, 0.18, 0.5), NB + W(0, 0, -0.35))
    bell(m, "Gold", NB + W(0, 0, -0.55), 1.4)
    bow(m, "Red", NB + W(0, -0.1, 0.1), 0.95, tails=False)
reg("NoseBell", "Nose", "Big Bell", "Большой золотой колокол на красном банте, висит под перекладиной.", (1.6, 1.4, 2.3))

def nose_deer(m):
    put(m, "DeerFur", cyl(0.32, 0.9, 10), NB + W(0, 0, 0.4), smooth=True)
    put(m, "DeerFur", sphere(0.7, 14, 8, (0.8, 1.05, 0.85)), NB + W(0, -0.3, 1.2), smooth=True)
    put(m, "DeerFur", sphere(0.45, 12, 8, (0.8, 1.1, 0.7)), NB + W(0, -1.0, 1.0), smooth=True)
    put(m, "BulbRed", sphere(0.2, 10, 6), NB + W(0, -1.48, 1.05), smooth=True)
    for sx in (-1, 1):
        put(m, "Coal", sphere(0.09, 8, 5), NB + W(sx * 0.32, -0.8, 1.4), smooth=True)
        put(m, "DeerFur", sphere(0.2, 8, 5, (0.5, 1.0, 1.6)), NB + W(sx * 0.6, -0.1, 1.6), (0, sx * 0.8, 0), smooth=True)
        base = NB + W(sx * 0.3, -0.1, 1.75)
        horn(m, [base - W(0, 0, 0.12), base + W(sx * 0.25, 0.1, 0.5), base + W(sx * 0.75, 0.3, 1.0), base + W(sx * 0.85, 0.45, 1.65)], 0.11, 0.035)
        horn(m, [base + W(sx * 0.22, 0.08, 0.42), base + W(sx * 0.12, -0.15, 0.75), base + W(sx * 0.2, -0.25, 1.05)], 0.08, 0.03)
        horn(m, [base + W(sx * 0.7, 0.27, 0.93), base + W(sx * 1.05, 0.2, 1.1), base + W(sx * 1.25, 0.2, 1.5)], 0.08, 0.03)
        horn(m, [base + W(sx * 0.78, 0.34, 1.2), base + W(sx * 0.6, 0.1, 1.45), base + W(sx * 0.6, 0.0, 1.7)], 0.07, 0.028)
reg("NoseDeer", "Nose", "Reindeer Head", "Голова оленя с рогами и красным светящимся носом.", (2.4, 2.4, 3.5))

def nose_snowman(m):
    put(m, "Snow", sphere(0.6, 14, 8), NB + W(0, 0, 0.55), smooth=True)
    put(m, "Snow", sphere(0.45, 14, 8), NB + W(0, 0, 1.35), smooth=True)
    put(m, "Carrot", lathe([(0.11, -0.35), (0.12, -0.25), (0.085, 0), (0.05, 0.22), (0.012, 0.36)]), NB + W(0, -0.7, 1.35), (math.pi / 2, 0, 0), smooth=True)
    for sx in (-1, 1):
        put(m, "Coal", sphere(0.07, 6, 4), NB + W(sx * 0.17, -0.4, 1.5), smooth=True)
    for k in (0.4, 0.65):
        put(m, "Coal", sphere(0.07, 6, 4), NB + W(0, -0.59, k + 0.1), smooth=True)
    put(m, "Coal", cyl(0.45, 0.08, 14), NB + W(0, 0, 1.72))
    put(m, "Coal", cyl(0.3, 0.5, 14), NB + W(0, 0, 2.0))
    put(m, "Red", cyl(0.31, 0.1, 14), NB + W(0, 0, 1.82))
    put(m, "Red", torus(0.4, 0.11), NB + W(0, 0, 1.02), smooth=True)
    put(m, "Red", sheet(12, 4, lambda u, v: NB + W(0.22 + (v - 0.5) * 0.2 + 0.05 * math.sin(u * 4), -0.46 - 0.08 * math.sin(u * 3), 1.0 - 0.6 * u), 0.06), smooth=True)
    for sx in (-1, 1):                                                   # руки-веточки
        a_ = NB + W(sx * 0.5, 0, 0.75)
        put(m, "Wood", tube([a_, a_ + W(sx * 0.35, -0.05, 0.22), a_ + W(sx * 0.6, -0.05, 0.5)], 0.035), smooth=True)
        put(m, "Wood", tube([a_ + W(sx * 0.38, -0.05, 0.26), a_ + W(sx * 0.6, -0.05, 0.28)], 0.025), smooth=True)
reg("NoseSnowman", "Nose", "Little Snowman", "Снеговик в цилиндре и красном шарфе.", (1.2, 1.7, 2.3))

def nose_crystal(m):
    for a in (0, math.pi / 3, -math.pi / 3):
        put(m, "Ice", ico(0.55, 1, (0.4, 0.4, 1.9)), NB + W(0, 0, 1.3), (0, a, 0))
    put(m, "Crystal", sphere(0.34), NB + W(0, -0.05, 1.3))
reg("NoseCrystal", "Nose", "Ice Crystal", "Ледяная снежинка-кристалл со светящимся сердцем.", (2.0, 0.9, 2.3))

def nose_bow(m):
    bow(m, "Red", NB + W(0, 0, 0.7), 1.3)
reg("NoseBow", "Nose", "Red Bow", "Большой красный бант с хвостиками.", (2.3, 0.6, 2.0))

def nose_candle(m):
    put(m, "Gold", cyl(0.5, 0.1, 14), NB + W(0, 0, 0.05))
    put(m, "White", cyl(0.28, 1.3, 12), NB + W(0, 0, 0.75), smooth=True)
    put(m, "Red", torus(0.29, 0.05, 12, 4), NB + W(0, 0, 0.9))
    put(m, "Ember", sphere(0.18, 10, 6, (1, 1, 2.0)), NB + W(0, 0, 1.65), smooth=True)
    put(m, "Coal", cyl(0.03, 0.15, 4), NB + W(0, 0, 1.44))
    put(m, "Gold", torus(0.18, 0.04, 10, 4), NB + W(0.5, 0, 0.12), (math.pi / 2, 0, 0))
reg("NoseCandle", "Nose", "Candle", "Свеча в золотой подставке, огонёк светится.", (1.2, 1.0, 2.0))

def nose_penguin(m):
    put(m, "Coal", sphere(0.6, 14, 8, (0.95, 0.85, 1.25)), NB + W(0, 0, 0.75), smooth=True)
    put(m, "White", sphere(0.48, 14, 8, (0.85, 0.5, 1.15)), NB + W(0, -0.3, 0.7), smooth=True)
    put(m, "Coal", sphere(0.42, 12, 8), NB + W(0, 0, 1.6), smooth=True)
    put(m, "Yellow", cyl(0.11, 0.35, 6, r2=0.01), NB + W(0, -0.5, 1.55), (math.pi / 2, 0, 0))
    for sx in (-1, 1):
        put(m, "White", sphere(0.1, 8, 5), NB + W(sx * 0.15, -0.36, 1.72), smooth=True)
        put(m, "Coal", sphere(0.055), NB + W(sx * 0.14, -0.43, 1.73), smooth=True)
        put(m, "Coal", sphere(0.15, 8, 5, (0.35, 1, 2.2)), NB + W(sx * 0.58, 0, 0.75), (0, sx * 0.3, 0), smooth=True)
        put(m, "Yellow", sphere(0.15, 8, 5, (1, 1.6, 0.4)), NB + W(sx * 0.2, -0.25, 0.05), smooth=True)
reg("NosePenguin", "Nose", "Penguin", "Пингвин стоит на перекладине и смотрит вперёд.", (1.3, 1.2, 2.1))

def nose_horn(m):
    c = NB + W(0, 0, 0.75)
    loop = [W(0, 0.55, 0.0), W(0, 0.75, 0.22), W(0, 0.45, 0.45), W(0, -0.5, 0.45), W(0, -0.85, 0.22), W(0, -0.5, 0.0)]
    put(m, "Gold", tube([c + W(0.12, 0.95, 0.0), c + W(0.12, -0.5, 0.0), c + W(0.1, -0.85, 0.22), c + W(0, -0.5, 0.45), c + W(-0.05, 0.45, 0.45), c + W(-0.1, 0.75, 0.22), c + W(-0.1, 0.45, 0.0), c + W(0, -0.9, 0.0)], 0.075), smooth=True)
    outer = [(0.08, 0.0), (0.095, 0.3), (0.13, 0.6), (0.2, 0.85), (0.33, 1.05), (0.52, 1.18), (0.66, 1.24), (0.68, 1.27)]
    inner = [(0.64, 1.26), (0.5, 1.2), (0.3, 1.07), (0.17, 0.87), (0.09, 0.6), (0.02, 0.5)]
    put(m, "Gold", lathe(outer + inner), c + W(0, -0.8, 0), (math.pi / 2, 0, 0), smooth=True)
    put(m, "Gold", lathe([(0.06, 0), (0.07, 0.1), (0.14, 0.2), (0.15, 0.25), (0.08, 0.26)]), c + W(0.12, 0.9, 0), (-math.pi / 2, 0, 0), smooth=True)
    for k in (-0.22, 0.0, 0.22):                                          # клапаны
        put(m, "Gold", cyl(0.085, 0.5), c + W(0.02, k, 0.24), smooth=True)
        put(m, "White", cyl(0.07, 0.08), c + W(0.02, k, 0.56), smooth=True)
    put(m, "Gold", cyl(0.1, 0.75), NB + W(0, 0, 0.36), smooth=True)
    put(m, "Red", tube([c + W(0.1, 0.5, 0.02), c + W(0.2, 0.45, -0.35), c + W(0.1, 0.35, -0.55), c + W(0, 0.3, -0.25), c + W(-0.1, 0.3, 0)], 0.04), smooth=True)
    put(m, "Red", lathe([(0.1, -0.35), (0.08, -0.15), (0.05, -0.05), (0.07, 0.02), (0.03, 0.07)]), c + W(0.12, 0.38, -0.55), smooth=True)
reg("NoseHorn", "Nose", "Brass Horn", "Золотая труба-рожок раструбом вперёд.", (1.3, 2.6, 1.4))

def nose_wreath(m):
    put(m, "Needles", torus(0.85, 0.22), NB + W(0, 0, 1.15), (math.pi / 2, 0, 0), smooth=True)
    needles(m, put, "Needles", [NB + W(math.cos(k * math.pi / 16) * 0.85, 0, 1.15 + math.sin(k * math.pi / 16) * 0.85) for k in range(33)], 0.24, 1100, 0.24)
    for i in range(6):
        a = i * math.pi / 3 + 0.3
        put(m, "BulbRed", sphere(0.15, 8, 5), NB + W(math.cos(a) * 0.85, -0.3, 1.15 + math.sin(a) * 0.85), smooth=True)
    bow(m, "Red", NB + W(0, -0.38, 0.32), 0.6)
reg("NoseWreath", "Nose", "Wreath", "Хвойный венок с красными шарами и бантом.", (2.4, 0.8, 2.4))

# ================================================================ корма (на верху задней стенки)
RB = 5.45                                              # верх задней стенки; стенка по длине 8.4..9.0

def rear_spoiler(m):
    def wing(y0, z0, chord, th, half, ang):
        prof = []
        for k in range(25):                                               # профиль крыла: толстый перёд, острый зад
            t = k / 24; x_ = 1 - math.sqrt(max(0, 1 - (2 * t - 1) ** 2)) if False else (2 * t - 1) ** 2
            up = 1 if t < 0.5 else -0.35
            prof.append((x_ * chord, up * th * 2.6 * (math.sqrt(x_) - x_) + 0.012 * up))
        bm = bmesh.new(); rows = []
        for i in range(13):
            u = i / 12 * 2 - 1; arch = 0.12 * (1 - u * u)
            rows.append([bm.verts.new((u * half, y0 + a * math.cos(ang) - h * math.sin(ang), z0 + arch + a * math.sin(ang) + h * math.cos(ang))) for a, h in prof])
        for a, b in zip(rows, rows[1:]):
            for k in range(len(prof)): bm.faces.new((a[k], a[(k + 1) % len(prof)], b[(k + 1) % len(prof)], b[k]))
        bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    put(m, B, wing(8.8, RB + 1.2, 1.75, 0.2, 3.25, 0.1), smooth=True)
    put(m, T, wing(10.1, RB + 1.62, 0.7, 0.1, 3.22, 0.35), smooth=True)
    for sx in (-1, 1):
        put(m, B, sweep_round(smooth_pts([W(sx * 2.0, 8.7, RB - 0.1), W(sx * 2.0, 8.95, RB + 0.5), W(sx * 2.0, 9.5, RB + 1.3)]), rsec(0.2, 0.55)), smooth=True)
        put(m, T, prism([(8.55, RB + 0.95), (10.7, RB + 0.95), (11.0, RB + 2.0), (10.2, RB + 2.0), (8.8, RB + 1.55)], 0.14, 0.3), W(sx * 3.3, 0, 0), (0, 0, math.pi / 2))
reg("RearSpoiler", "Rear", "Spoiler", "Гоночное антикрыло на двух стойках.", (6.8, 2.1, 1.9))

def rear_tree(m):
    put(m, "Wood", cyl(0.2, 0.6), W(0, 8.7, RB + 0.3), smooth=True)
    tiers = ((1.3, 0.35, 1.15), (1.06, 0.95, 1.05), (0.82, 1.5, 0.95), (0.58, 2.0, 0.85), (0.34, 2.45, 0.7))
    for i, (r, h, ht) in enumerate(tiers):                                # ярусы с волнистым краем, лапы чуть свисают
        bm = lathe([(0.03, 0.12), (r * 0.55, 0.06), (r * 0.9, -0.04), (r, 0.0), (r * 0.82, 0.16), (r * 0.5, 0.45 * ht), (r * 0.22, 0.8 * ht), (0.03, ht)], 60)
        for v in bm.verts:
            rr = math.hypot(v.co.x, v.co.y); a = math.atan2(v.co.y, v.co.x); k = (rr / r) ** 2
            f = 1 + 0.1 * k * math.cos(a * 10 + i)
            v.co.x *= f; v.co.y *= f; v.co.z -= 0.07 * k * (1 + math.cos(a * 10 + i))
        put(m, "Needles", bm, W(0, 8.7, RB + h), smooth=True)
        ring_ = [W(math.cos(k * math.pi / 12) * r * 0.86, 8.7 + math.sin(k * math.pi / 12) * r * 0.86, RB + h + 0.04) for k in range(25)]
        needles(m, put, "Needles", ring_, 0.12, int(330 * r), 0.2, i)
        n_ = (7, 6, 5, 4, 3)[i]
        for k in range(n_):
            a = k * 2 * math.pi / n_ + i * 0.7
            put(m, ("BulbRed", "BulbYellow", "BulbBlue")[(k + i) % 3], sphere(0.115), W(math.cos(a) * r * 1.0, 8.7 + math.sin(a) * r * 1.0, RB + h + 0.03), smooth=True)
    put(m, "Gold", tube([W(math.cos(t * 0.5) * (1.12 - t * 0.0185) , 8.7 + math.sin(t * 0.5) * (1.12 - t * 0.0185), RB + 0.62 + t * 0.043) for t in range(50)], 0.03), smooth=True)
    put(m, "Gold", star(0.4, 0.16), W(0, 8.7, RB + 3.4))
reg("RearTree", "Rear", "Christmas Tree", "Маленькая ёлка с огоньками и звездой.", (2.6, 2.6, 3.7))

def rear_gifts(m):
    boxes = ((-1.4, 1.2, 1.0, "GiftPaper"), (0.4, 1.4, 1.2, "Green"), (2.0, 1.0, 0.9, "Blue"), (-0.6, 0.9, 0.8, "Pink"), (1.1, 0.8, 0.7, "GiftPaper"))
    h0 = {0: RB, 1: RB, 2: RB, 3: RB + 1.14, 4: RB + 1.34}
    for i, (x, s, hgt, mat) in enumerate(boxes):
        z = h0[i] + hgt / 2
        rot = (0, 0, 0.2 * ((i % 3) - 1))
        put(m, mat, box(s, s, hgt, 0.07), W(x, 8.7, z), rot)
        put(m, mat, box(s + 0.1, s + 0.1, 0.24, 0.06), W(x, 8.7, z + hgt / 2 - 0.05), rot)      # крышка
        for w_, d_ in ((s + 0.03, 0.2), (0.2, s + 0.03)):
            put(m, "Gold", box(w_, d_, hgt + 0.03, 0.03), W(x, 8.7, z), rot)
            put(m, "Gold", box(w_ + 0.11, d_, 0.27, 0.03) if w_ > d_ else box(w_, d_ + 0.11, 0.27, 0.03), W(x, 8.7, z + hgt / 2 - 0.05), rot)
        bow(m, "Gold", W(x, 8.7, z + hgt / 2 + 0.16), 0.42 * s + 0.08, tails=False)
reg("RearGifts", "Rear", "Gift Stack", "Горка подарков с золотыми лентами.", (5.0, 1.6, 2.3))

def rear_antlers(m):
    for sx in (-1, 1):
        b = W(sx * 2.4, 8.7, RB)
        put(m, "Antler", lathe([(0.24, -0.1), (0.3, 0.0), (0.31, 0.1), (0.25, 0.2), (0.18, 0.26)]), b, smooth=True)
        main = [b, b + W(sx * 0.15, 0.1, 0.6), b + W(sx * 0.65, 0.35, 1.3), b + W(sx * 1.15, 0.6, 1.9), b + W(sx * 1.2, 0.9, 2.6)]
        horn(m, main, 0.19, 0.05)
        for j, d in ((1, (-0.45, -0.25, 0.75)), (2, (-0.2, -0.35, 0.95)), (3, (0.55, 0.05, 0.6)), (2, (0.45, 0.35, 0.35))):
            p = main[j]; d = W(sx * d[0], d[1], d[2])
            horn(m, [p, p + d * 0.5 + W(sx * 0.12, 0, -0.05), p + d], 0.12, 0.035)
reg("RearAntlers", "Rear", "Antlers", "Оленьи рога по углам задней стенки.", (7.2, 1.6, 3.0))

def rear_fins(m):
    def fin(x, pts, tip, th):
        put(m, B, prism(pts, th, 0.35), W(x, 0, 0), (0, 0, math.pi / 2))
        put(m, T, sweep_round(smooth_pts(tip), rsec(th + 0.1, 0.22)), smooth=True)
    for sx in (-1, 1):
        x = sx * 2.85
        fin(x, [(8.4, RB - 0.3), (9.1, RB - 0.3), (9.7, RB + 0.5), (10.6, RB + 2.1), (9.75, RB + 2.15), (8.9, RB + 1.0)],
            [W(x, 8.45, RB + 0.1), W(x, 8.95, RB + 1.05), W(x, 9.7, RB + 2.05), W(x, 10.5, RB + 2.2)], 0.2)
        put(m, F, lathe([(0.14, -0.5), (0.2, -0.42), (0.22, 0), (0.2, 0.3), (0.12, 0.42)]), W(x, 9.15, RB + 0.15), (math.pi / 2, 0, 0), smooth=True)
        put(m, "Ember", sphere(0.14, scale=(1, 1.5, 1)), W(x, 9.65, RB + 0.15), smooth=True)
    fin(0, [(8.4, RB), (9.0, RB), (9.5, RB + 0.6), (10.0, RB + 1.5), (9.4, RB + 1.55), (8.8, RB + 0.8)],
        [W(0, 8.45, RB + 0.25), W(0, 8.85, RB + 0.85), W(0, 9.35, RB + 1.5), W(0, 9.95, RB + 1.6)], 0.17)
reg("RearFins", "Rear", "Rocket Fins", "Три стабилизатора, как у ракеты.", (6.0, 2.2, 2.6))

def rear_bells(m):
    for sx in (-1, 1):
        put(m, F, cyl(0.1, 1.4, 8), W(sx * 2.7, 8.7, RB + 0.7))
    put(m, T, tube([W(-2.7, 8.7, RB + 1.35), W(2.7, 8.7, RB + 1.35)], 0.09, 8), smooth=True)
    for i in range(5):
        x = -2.0 + i
        put(m, "Red", bx(0.06, 0.06, 0.25), W(x, 8.7, RB + 1.2))
        bell(m, "Gold", W(x, 8.7, RB + 1.1), 0.6)
reg("RearBells", "Rear", "Bell Row", "Ряд из пяти колокольчиков на перекладине.", (5.6, 0.6, 1.5))

def rear_flags(m):
    for sx, mat in ((-1, "Red"), (1, "Green")):
        b = W(sx * 2.7, 8.7, RB)
        put(m, "Iron", cyl(0.07, 3.2), b + W(0, 0, 1.6), smooth=True)
        put(m, "Iron", lathe([(0.2, 0), (0.2, 0.08), (0.12, 0.16), (0.09, 0.3)]), b, smooth=True)
        put(m, "Gold", sphere(0.13), b + W(0, 0, 3.28), smooth=True)
        def cloth(u, v, b=b, sx=sx):
            h = (1 - 0.93 * u) * 0.5
            return b + W(sx * 0.17 * u * math.sin(u * 8.5 + 0.4) * 1.1, 0.06 + 1.9 * u, 2.6 + (v * 2 - 1) * h - 0.12 * u * u)
        put(m, mat, sheet(36, 10, cloth, 0.04), smooth=True)
        for h in (2.2, 3.0):
            put(m, "Gold", torus(0.1, 0.025), b + W(0, 0, h), smooth=True)
reg("RearFlags", "Rear", "Twin Pennants", "Два вымпела, красный и зелёный, развеваются назад.", (5.6, 2.0, 3.4))

def rear_canes(m):
    for sx in (-1, 1):
        pts = [W(sx * 1.2, 8.7, RB), W(-sx * 0.4, 8.7, RB + 2.0), W(-sx * 0.55, 8.7, RB + 2.35), W(-sx * 0.85, 8.7, RB + 2.5), W(-sx * 1.15, 8.7, RB + 2.3)]
        segs = []
        for p, q in zip(pts, pts[1:]):
            n = max(1, int((q - p).length / 0.35))
            segs += [p.lerp(q, k / n) for k in range(n)]
        segs.append(pts[-1])
        tubes(m, ("White", "Red"), segs, 0.17, 8, step=0.42)
    bow(m, "Green", W(0, 8.45, RB + 1.0), 0.9)
reg("RearCanes", "Rear", "Candy Canes", "Два больших леденца крест-накрест с зелёным бантом.", (2.6, 0.6, 2.7))

# ================================================================ борта (снаружи, обе стороны)
XO = 3.08                                              # внешняя грань борта; борт по длине -6.75..8.75, высота 2.0..3.4

def side_lights(m):
    bulbs = ("BulbRed", "BulbYellow", "BulbGreen", "BulbBlue")
    for sx in (-1, 1):
        pts = []
        for i in range(31):
            a = -6.5 + i * 0.5
            pts.append(W(sx * (XO + 0.05), a, 3.15 - 0.3 * abs(math.sin((a + 6.5) / 15 * math.pi * 3))))
        put(m, "Coal", tube(pts, 0.035, 5), smooth=True)
        for i, p in enumerate(pts[1:-1:2]):
            put(m, bulbs[i % 4], lathe([(0.01, -0.44), (0.05, -0.41), (0.095, -0.33), (0.115, -0.24), (0.1, -0.15), (0.06, -0.09)]), p, smooth=True)
            put(m, "Coal", cyl(0.07, 0.13), p - W(0, 0, 0.05), smooth=True)
reg("SideLights", "Sides", "Garland Lights", "Гирлянда разноцветных лампочек вдоль бортов.", (6.4, 15.0, 0.8))

def side_bells(m):
    for sx in (-1, 1):
        put(m, "Leather", bx(0.08, 15.0, 0.3, 0.02), W(sx * (XO + 0.03), 1.0, 2.75))
        for i in range(8):
            a = -6.0 + i * 2.0
            put(m, "Gold", sphere(0.24, 10, 6), W(sx * (XO + 0.24), a, 2.5), smooth=True)
            put(m, "Coal", bx(0.02, 0.32, 0.05), W(sx * (XO + 0.46), a, 2.45))
reg("SideBells", "Sides", "Jingle Bells", "Кожаный ремень с бубенцами на каждом борту.", (7.0, 15.0, 0.7))

def side_wings(m):
    for sx in (-1, 1):
        rows = ((0, 8, 3.7, 0.34, 1.0), (1, 7, 2.4, 0.3, 0.9), (2, 6, 1.4, 0.26, 0.8))   # маховые, средние, мелкие перья
        for row, n_, ln, wd, spread in rows:
            for i in range(n_):
                t = i / (n_ - 1); ang = 0.08 + 1.25 * t * spread + 0.06 * row
                L = ln * (1 - 0.38 * t)
                off = XO + 0.1 + row * 0.1 + i * 0.012
                def feather(u, v, ang=ang, L=L, off=off, wd=wd):
                    w_ = wd * math.sin(math.pi * min(1, u * 0.88 + 0.1)) ** 0.55 * (1 if u < 0.999 else 0.2)
                    b = (v - 0.5) * 2
                    a_, c_ = u * L, b * w_ + 0.22 * L * 0.35 * (u * u)          # перо изогнуто вверх
                    return W(sx * (off + 0.05 * (1 - b * b) + 0.06 * u), 0.35 + a_ * math.cos(ang) - c_ * math.sin(ang), 2.75 + a_ * math.sin(ang) + c_ * math.cos(ang))
                put(m, "White", sheet(12, 4, feather, 0.035), smooth=True)
        put(m, "Gold", sphere(0.3, scale=(0.5, 1, 1)), W(sx * (XO + 0.28), 0.35, 2.85), smooth=True)
        put(m, "Gold", torus(0.34, 0.05), W(sx * (XO + 0.24), 0.35, 2.85), (0, math.pi / 2, 0), smooth=True)
reg("SideWings", "Sides", "Angel Wings", "Белые крылья из перьев на бортах.", (6.8, 4.0, 3.2))

def side_flames(m):
    outer = [(-6.7, 2.05), (-6.7, 3.3), (-5.3, 3.28), (-4.2, 3.36), (-3.0, 3.42), (-4.0, 3.08), (-2.4, 3.1), (-0.4, 3.18), (-2.0, 2.85), (-0.2, 2.72), (1.6, 2.75), (-0.6, 2.48), (0.2, 2.3), (1.0, 2.22), (-2.5, 2.1)]
    def shape(k):                                                         # три слоя: красный, оранжевый, жёлтый
        return [(-6.7 + (y + 6.7) * k, 2.68 + (z - 2.68) * (0.35 + 0.65 * k)) for y, z in outer]
    for sx in (-1, 1):
        for k, mat, d in ((1.0, "Red", 0.0), (0.8, "Carrot", 0.035), (0.58, "Yellow", 0.07)):
            P = [Vector((y, 0, z)) for y, z in shape(k)]
            C = smooth_pts(P[2:] , 6)
            prof = [(p.x, p.z) for p in P[:2] + C]
            put(m, mat, prism(prof, 0.06), W(sx * (XO + 0.02 + d), 0, 0), (0, 0, math.pi / 2))
reg("SideFlames", "Sides", "Hot Flames", "Нарисованное пламя от носа назад, красное с жёлтым.", (6.3, 7.0, 1.3))

def side_stripes(m):
    for sx in (-1, 1):
        for h in (2.35, 2.75):
            put(m, "White", bx(0.04, 15.2, 0.2), W(sx * (XO + 0.02), 1.0, h))
        put(m, "White", prism([(-6.7, 2.25), (-5.2, 2.25), (-6.0, 2.85), (-6.7, 2.85)], 0.04), W(sx * (XO + 0.02), 0, 0), (0, 0, math.pi / 2))
reg("SideStripes", "Sides", "Racing Stripes", "Две белые гоночные полосы по бортам.", (6.2, 15.2, 0.6))

def side_flakes(m):
    for sx in (-1, 1):
        for a in (-4.5, 1.0, 6.0):
            c = W(sx * (XO + 0.04), a, 2.7)
            for k in range(6):
                ang = k * math.pi / 3
                d = W(0, math.cos(ang), math.sin(ang))
                bar(m, "Ice", c, c + d * 0.55, 0.06, 0.1, 0.02)
                mid = c + d * 0.33
                for s2 in (-1, 1):
                    d2 = W(0, math.cos(ang + s2 * 0.8), math.sin(ang + s2 * 0.8))
                    bar(m, "Ice", mid, mid + d2 * 0.2, 0.06, 0.07, 0.01)
            put(m, "Crystal", sphere(0.1, 8, 5), c, smooth=True)
reg("SideFlakes", "Sides", "Snowflakes", "Три ледяные снежинки на каждом борту.", (6.4, 11.6, 1.2))

def side_icicles(m):
    for sx in (-1, 1):
        put(m, "Ice", lumpy(sweep_round([W(sx * (XO + 0.08), -6.7 + k * 0.385, 3.3) for k in range(41)], rsec(0.3, 0.22)), 0.07, 1.7, sx, False), smooth=True)
        for i in range(26):
            a = -6.45 + i * 0.6
            ln = 0.35 + 0.75 * ((i * 7) % 5) / 4
            r_ = 0.08 + 0.06 * ((i * 3) % 4) / 3
            prof = [(r_ * 1.5, 0.02), (r_ * 1.15, -0.06), (r_, -0.14), (r_ * 0.86, -0.32 * ln), (r_ * 0.74, -0.45 * ln), (r_ * 0.5, -0.66 * ln), (r_ * 0.3, -0.85 * ln), (0.012, -ln)]
            put(m, "Ice", lathe(prof[::-1]), W(sx * (XO + 0.12), a, 3.24), smooth=True)
reg("SideIcicles", "Sides", "Icicles", "Сосульки свисают с верха бортов.", (6.5, 15.4, 1.4))

def side_garland(m):
    for sx in (-1, 1):
        x = sx * (XO + 0.15)
        hooks = [-6.5 + i * 3.75 for i in range(5)]
        for a0, a1 in zip(hooks, hooks[1:]):
            pts = [W(x, a0 + (a1 - a0) * k / 8, 3.25 - 0.55 * math.sin(math.pi * k / 8)) for k in range(9)]
            put(m, "Needles", tube(pts, 0.11), smooth=True)
            needles(m, put, "Needles", pts, 0.13, 360, 0.21, int(a0 * 10))
            for k_, mt in ((2, "BulbYellow"), (4, "BulbRed"), (6, "BulbYellow")):
                put(m, mt, sphere(0.17 if k_ == 4 else 0.11), pts[k_] + W(sx * 0.1, 0, -0.16), smooth=True)
        for a in hooks:
            put(m, "Gold", sphere(0.15), W(x, a, 3.3), smooth=True)
reg("SideGarland", "Sides", "Pine Garland", "Хвойная гирлянда провисает волнами, с красными шарами.", (6.8, 15.4, 1.1))

def side_gold(m):
    for sx in (-1, 1):
        for h in (2.15, 3.05):
            for i in range(16):
                put(m, "Gold", lathe([(0.1, 0), (0.095, 0.03), (0.07, 0.065), (0.035, 0.085), (0.005, 0.09)]), W(sx * (XO - 0.01), -6.4 + i * 0.98, h), (0, sx * math.pi / 2, 0), smooth=True)
        for a in (-6.6, 8.6):
            put(m, "Gold", bx(0.05, 0.5, 1.2, 0.02), W(sx * (XO + 0.02), a - 0.1 * (1 if a > 0 else -1), 2.6))
        put(m, "Gold", prism([(-0.6, 0), (0, 0.45), (0.6, 0), (0, -0.45)], 0.05), W(sx * (XO + 0.03), 1.0, 2.6), (0, 0, math.pi / 2))
reg("SideGold", "Sides", "Gold Studs", "Золотые заклёпки, накладки по углам и ромб посередине.", (6.3, 15.4, 1.3))

# ================================================================ флажок (на шесте у заднего левого угла борта)
PB = W(-2.85, 7.9, 3.42)

def pole(m, h=6.0, mat="Iron"):
    put(m, mat, cyl(0.07, h, 6), PB + W(0, 0, h / 2))
    put(m, mat, cyl(0.16, 0.25, 8), PB + W(0, 0, 0.12))
    put(m, "Gold", sphere(0.13, 8, 5), PB + W(0, 0, h + 0.08), smooth=True)
    return PB + W(0, 0, h)

def flag_cloth(m, top, cols, rows, mats, w=2.2, hgt=1.4):
    """полотнище волной, от шеста назад; клетки (cols x rows) по очереди из mats, цвета без щелей"""
    for i in range(cols):
        for j in range(rows):
            def cell(u, v, i=i, j=j):
                return top + wave((i + u) / cols, (j + v) / rows, w, hgt)
            put(m, mats[(i + j) % len(mats)], sheet(max(4, 36 // cols), max(2, 12 // rows), cell, 0.045), smooth=True)

def wave(u, v, w=2.2, hgt=1.4):
    """точка полотнища: u от шеста назад, v сверху вниз"""
    return W(0.2 * u ** 0.8 * math.sin(u * 7.5 + v * 0.8), 0.07 + u * w, -0.15 - v * hgt - 0.12 * u * u)
def top_snowflag(m):
    t = pole(m)
    flag_cloth(m, t, 1, 1, ("Blue",))
    for side_ in (-1, 1):                                                 # снежинка лежит на волне ткани с двух сторон
        def on(y, z, side_=side_):
            return t + wave(0.52 + y / 2.2, 0.5 - z / 1.4) + W(side_ * 0.045, 0, 0)
        for k in range(6):
            a = k * math.pi / 3; c_, s_ = math.cos(a), math.sin(a)
            put(m, "White", tube([on(c_ * r_, s_ * r_) for r_ in (0, 0.2, 0.4, 0.58)], 0.04), smooth=True)
            for q in (-0.75, 0.75):
                put(m, "White", tube([on(c_ * 0.34, s_ * 0.34), on(c_ * 0.34 + math.cos(a + q) * 0.2, s_ * 0.34 + math.sin(a + q) * 0.2)], 0.032), smooth=True)
reg("TopSnowFlag", "Topper", "Snowflake Flag", "Синий флаг со снежинкой на шесте.", (0.4, 2.5, 6.3))

def top_checker(m):
    t = pole(m)
    flag_cloth(m, t, 5, 3, ("White", "Coal"))
reg("TopChecker", "Topper", "Checkered Flag", "Клетчатый финишный флаг.", (0.4, 2.5, 6.3))

def top_candyflag(m):
    t = pole(m, mat="White")
    for j in range(5):
        put(m, "Red" if j % 2 == 0 else "White", sheet(36, 3, lambda u, v: t + wave(u, (j + v) / 5), 0.045), smooth=True)
reg("TopCandyFlag", "Topper", "Candy Flag", "Флаг в красно-белую полоску на белом шесте.", (0.4, 2.5, 6.3))

def top_balloon(m):
    put(m, "Iron", lathe([(0.2, 0), (0.2, 0.1), (0.12, 0.2), (0.07, 0.28)]), PB, smooth=True)
    put(m, "White", tube([PB + W(0, 0, 0.2), PB + W(0.1, 0.3, 2.5), PB + W(-0.1, 0.6, 5.0), PB + W(0, 0.7, 6.3)], 0.03), smooth=True)
    prof = [(0.13, -1.28), (0.16, -1.24), (0.06, -1.16), (0.12, -1.08), (0.34, -0.9), (0.6, -0.62), (0.82, -0.28), (0.95, 0.1), (0.97, 0.4), (0.88, 0.7), (0.7, 0.94), (0.42, 1.12), (0.15, 1.19), (0.01, 1.2)]
    P = smooth_pts([Vector((r, 0, z)) for r, z in prof[2:]], 4)
    put(m, "BulbRed", lathe(prof[:2] + [(v.x, v.z) for v in P]), PB + W(0, 0.7, 7.45), smooth=True)
reg("TopBalloon", "Topper", "Red Balloon", "Красный светящийся шарик на нитке.", (2.0, 2.3, 8.7))

def top_star(m):
    t = pole(m, 5.5)
    put(m, "Gold", star(0.8, 0.2), t + W(0, 0, 0.75))
    put(m, "Window", sphere(0.2, 8, 5), t + W(0, -0.12, 0.75), smooth=True)
reg("TopStar", "Topper", "Star Pole", "Золотая звезда на шесте, светится посередине.", (1.6, 0.4, 7.2))

def top_windsock(m):
    t = pole(m, 5.5)
    put(m, "Iron", torus(0.4, 0.04), t + W(0, 0.15, -0.4), (math.pi / 2, 0, 0), smooth=True)
    for k in range(5):                                                    # чулок провисает и чуть колышется
        def sock(u, v, k=k):
            d = (k + v) / 5; a = 2 * math.pi * u; r = 0.4 - 0.24 * d + 0.02 * math.sin(d * 25)
            return t + W(math.cos(a) * r + 0.12 * d * math.sin(d * 6), 0.15 + 2.6 * d, -0.4 - 0.55 * d * d + math.sin(a) * r)
        put(m, "Red" if k % 2 == 0 else "White", sheet(36, 6, sock, 0.035), smooth=True)
reg("TopWindsock", "Topper", "Windsock", "Полосатый конус-ветроуказатель.", (0.9, 3.0, 6.0))

def top_pennants(m):
    cols = ("Red", "Yellow", "Green", "Blue", "White")
    for sx in (-1, 1):
        put(m, "Iron", cyl(0.07, 4.0, 6), W(sx * 2.85, 7.9, 3.42 + 2.0))
    pts = [W(-2.85 + 5.7 * k / 10, 7.9, 7.3 - 0.6 * math.sin(math.pi * k / 10)) for k in range(11)]
    put(m, "Rope", tube(pts, 0.03, 4), smooth=True)
    for k in range(1, 10):
        p = pts[k]
        put(m, cols[k % 5], sheet(8, 10, lambda u, v: p + W((u - 0.5) * 0.52 * (1 - 0.97 * v), 0.1 * math.sin(v * 3 + k) * v, -0.62 * v), 0.035), smooth=True)
reg("TopPennants", "Topper", "Pennant String", "Два шеста и верёвка с цветными флажками поперёк саней.", (5.9, 0.2, 4.0))

def top_lantern(m):
    t = pole(m, 5.0)
    hook = [t, t + W(0, -0.4, 0.3), t + W(0, -1.0, 0.3), t + W(0, -1.3, 0.0)]
    put(m, "Iron", tube(hook, 0.06, 6), smooth=True)
    c = t + W(0, -1.3, -0.8)
    put(m, "Iron", cyl(0.35, 0.1, 8), c + W(0, 0, -0.4))
    put(m, "Iron", cyl(0.38, 0.25, 8, r2=0.1), c + W(0, 0, 0.5))
    put(m, "Window", cyl(0.25, 0.7, 8), c)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        put(m, "Iron", bx(0.06, 0.06, 0.8), c + W(math.cos(a) * 0.3, math.sin(a) * 0.3, 0))
    put(m, "Iron", torus(0.12, 0.03, 8, 4), c + W(0, 0, 0.75), (math.pi / 2, 0, 0))
reg("TopLantern", "Topper", "Lantern Pole", "Шест с крюком и висящим фонарём.", (0.8, 1.7, 5.4))

# ================================================================ сборка
BUILD = {}
for name in DECOR:
    fn = globals()[{"Run": "run_", "Sea": "seat_", "Nos": "nose_", "Rea": "rear_", "Sid": "side_", "Top": "top_"}[name[:3]] + name[{"Run": 3, "Sea": 4, "Nos": 4, "Rea": 4, "Sid": 4, "Top": 3}[name[:3]]:].lower()]
    BUILD[name] = fn
    fn(name)

# превью целиком: сани со штатными полозьями скрыты (как в игре) + по одному украшению из слотов
_runner = runner
def _no_runner(m, x, yf, yr, w=0.8, sc=1.0, curl=True):
    tip = Vector((x, -11.1, 3.85))
    put(m, T, sphere(0.42, 10, 6), tip + Vector((0, 0.1, 0.05)), smooth=True)
    return tip
SHOWS = {
    "ShowA": ("RunSwan", "SeatSofa", "NoseStar", "RearTree", "SideLights", "TopSnowFlag"),
    "ShowB": ("RunRacer", "SeatBucket", "NoseHorn", "RearSpoiler", "SideFlames", "TopChecker"),
    "ShowC": ("RunCandy", "SeatGifts", "NoseBow", "RearCanes", "SideStripes", "TopCandyFlag"),
    "ShowD": ("RunFrost", "SeatFur", "NoseCrystal", "RearAntlers", "SideIcicles", "TopLantern"),
    "ShowE": ("RunSkis", "SeatKnit", "NoseDeer", "RearGifts", "SideGarland", "TopPennants"),
    "ShowF": ("RunRoyal", "SeatThrone", "NoseBell", "RearBells", "SideGold", "TopStar"),
}
for show, items in SHOWS.items():
    runner = _no_runner
    _seat = seat
    seat = lambda *a, **k: None
    sleigh(show)
    runner, seat = _runner, _seat
    for it in items:
        BUILD[it](show)
    TARGET[show] = (8.0, 30.0, 11.0)
    NOTES[show] = "Превью (не импортировать): " + ", ".join(items)
    AUDIT_SKIP[show] = {"floating", "zfight"}

os.makedirs(OUT, exist_ok=True)
json.dump({k: {"slot": v[0], "title": v[1], "note": v[2]} for k, v in DECOR.items()},
          open(os.path.join(OUT, "decor.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
finish("Decor", "Decor.blend")
