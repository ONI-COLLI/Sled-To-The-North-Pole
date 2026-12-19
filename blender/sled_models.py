# Сани (раздел 1): 4 типа x 8 скинов. Запуск: blender --background --factory-startup --python sled_models.py -- Models\Sled [render]
#
# Система координат — как у ServerStorage.SledTemplate в Studio:
#   центр детали Base = точка (0, 0, G) здесь, перёд саней = -Y, земля (низ полозьев) = z 0.
#   Точка Roblox (x, y, z) относительно Base -> R(x, y, z) здесь.
#
# Сейчас собираются: обычные сани Sleigh в 8 скинах, сломанные сани и ЗАПЧАСТИ, которые находят по пути.
# Типы Scout, Hauler, Breaker оставлены в запасе (EXTRA_TYPES ниже).
# Модель = <Тип><Скин>, например SleighCandy. Меш = роль скина из Config.Skins:
#   <Модель>_<Скин>Body  корпус      <Модель>_<Скин>Trim  окантовка
#   <Модель>_<Скин>Metal полозья     <Модель>_<Скин>Frame стойки, руль (тёмный Metal)
#   <Модель>_<Скин>Seat  сиденья     <Модель>_<Скин>Lamp  фонарь (Neon)
# Дерево настила (DarkWood, LightWood) у всех скинов общее.
# Улучшения саней отложены: см. sled_upgrades_models.py.
import os, sys, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit.SMOOTH_ANGLE = 40

G = 1.6                                     # высота центра Base над землёй

# цвета — из Config.Skins в игре (Body, Trim, Metal, Seat, Lamp, материал корпуса, цена)
SKINS = {
    "Classic":  ((196, 40, 28),  (218, 133, 65),  (58, 74, 92),    (105, 64, 40),  (253, 234, 141), "SmoothPlastic", 0),
    "Candy":    ((245, 245, 245), (220, 30, 40),  (190, 195, 200), (220, 30, 40),  (255, 90, 90),   "SmoothPlastic", 100),
    "Pine":     ((40, 110, 60),  (240, 240, 230), (90, 60, 40),    (150, 100, 60), (255, 220, 120), "Wood", 200),
    "Ice":      ((150, 215, 255), (235, 250, 255), (200, 230, 255), (80, 150, 220), (120, 230, 255), "Ice", 350),
    "Ginger":   ((160, 95, 45),  (255, 250, 240), (200, 40, 50),   (240, 120, 160), (255, 170, 60), "Sand", 500),
    "Midnight": ((25, 25, 35),   (170, 70, 255),  (60, 60, 75),    (60, 30, 90),   (190, 110, 255), "SmoothPlastic", 800),
    "Gold":     ((230, 180, 40), (255, 250, 220), (150, 30, 40),   (150, 30, 40),  (255, 230, 120), "Foil", 1200),
    "Aurora":   ((20, 160, 150), (120, 255, 170), (110, 60, 200),  (30, 60, 110),  (150, 255, 220), "Glass", 2000),
}
DECOR = {"Classic": "золотая звезда", "Candy": "леденец и полосатые поручни", "Pine": "венок с красными шарами",
         "Ice": "ледяной кристалл и сосульки", "Ginger": "мармеладка и точки глазури", "Midnight": "неоновая звезда и неоновые полосы",
         "Gold": "большая звезда с рубином", "Aurora": "светящийся кристалл в кольце и неоновые полосы"}
for k, (b, t, mt, s, l, bm_, _p) in SKINS.items():
    PALETTE[k + "Body"] = (b, bm_)
    PALETTE[k + "Trim"] = (t, "SmoothPlastic")
    PALETTE[k + "Metal"] = (mt, "Metal")
    PALETTE[k + "Frame"] = (tuple(int(c * 0.6) for c in mt), "Metal")
    PALETTE[k + "Seat"] = (s, "Fabric")
    PALETTE[k + "Lamp"] = (l, "Neon")
    EMISSIVE.add(k + "Lamp")

SK = "Classic"
B = T = M = F = S = L = ""
def setskin(k):
    global SK, B, T, M, F, S, L
    SK = k
    B, T, M, F, S, L = (k + r for r in ("Body", "Trim", "Metal", "Frame", "Seat", "Lamp"))

def R(x, y, z):
    return Vector((x, z, y + G))

def bx(sx, sy, sz, bevel=0.0):
    return box(sx, sy, sz, bevel, segs=1)

def bar(m, mat, p, q, w, t, bevel=0.05, ext=0.0):
    """брус сечением w (по X) x t от точки p до q"""
    p, q = Vector(p), Vector(q)
    d = q - p
    rot = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_euler()
    put(m, mat, bx(w, d.length + ext, t, bevel), (p + q) / 2, rot)

def smooth_path(pts, sub=4):
    """сгладить ломаную (Catmull-Rom): sub точек на каждый отрезок"""
    P = [Vector(p) for p in pts]
    out = []
    for i in range(len(P) - 1):
        p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(sub):
            u = k / sub
            out.append(0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u ** 3))
    out.append(P[-1])
    return out

def sweep(points, section, scales=None):
    """сечение [(вбок, вверх), ...] вдоль пути, без скручивания; scales — множитель сечения в каждой точке"""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    n, rings, prev = len(section), [], None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = prev if prev is not None else (Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 0, 1)))
        side = (ref - t * ref.dot(t)).normalized()
        prev = side
        up = t.cross(side).normalized()
        k = scales[i] if scales else 1.0
        rings.append([bm.verts.new(p + (side * a_ + up * b_) * k) for a_, b_ in section])
    for i in range(len(rings) - 1):
        a_, b_ = rings[i], rings[i + 1]
        for k in range(n):
            bm.faces.new((a_[k], a_[(k + 1) % n], b_[(k + 1) % n], b_[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def ring(r, n=8):
    return [(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n)) for k in range(n)]

def rsec(w, t, c=0.1):
    """прямоугольное сечение w x t со снятой фаской c"""
    a_, b_ = w / 2, t / 2
    return [(-a_ + c, -b_), (a_ - c, -b_), (a_, -b_ + c), (a_, b_ - c), (a_ - c, b_), (-a_ + c, b_), (-a_, b_ - c), (-a_, -b_ + c)]

def plate(poly, lo, hi, axis="x"):
    """плоская фигура (может быть невыпуклой) толщиной от lo до hi. axis x: poly = [(y, z)]; axis y: poly = [(x, z)]"""
    bm = bmesh.new()
    mk = (lambda u, v, d: (d, u, v)) if axis == "x" else (lambda u, v, d: (u, d, v))
    a_ = [bm.verts.new(mk(u, v, lo)) for u, v in poly]
    b_ = [bm.verts.new(mk(u, v, hi)) for u, v in poly]
    n = len(poly)
    caps = [bm.faces.new(a_), bm.faces.new(list(reversed(b_)))]
    for i in range(n):
        bm.faces.new((a_[i], a_[(i + 1) % n], b_[(i + 1) % n], b_[i]))
    bmesh.ops.triangulate(bm, faces=caps)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def runner(m, x, yf, yr, w=0.8, sc=1.0, curl=True):
    """полоз от yf (перёд) до yr: одна плавная лента с загнутым хвостом и завитком; возвращает точку кончика завитка"""
    tail = [(x, yr + 0.75, 0.74), (x, yr + 0.3, 0.42), (x, yr - 0.5, 0.3)]
    flat = [(x, yr - 0.5 - (yr - 0.5 - yf - 0.4) * k / 6, 0.3) for k in range(1, 7)]
    if not curl:
        nose = [(x, yf - 0.8, 0.5), (x, yf - 1.7, 1.0), (x, yf - 2.4, 1.5)]
        put(m, M, sweep(smooth_path(tail, 3)[:-1] + flat + smooth_path([flat[-1]] + nose, 4)[1:], rsec(w, 0.56, 0.12)))
        return None
    cp = [(x, yf + dy * sc, z if i < 2 else z * sc) for i, (dy, z) in enumerate(
        ((0, 0.3), (-1.1, 0.5), (-2.0, 1.15), (-2.5, 2.0), (-2.55, 2.9), (-2.2, 3.6), (-1.6, 3.85)))]
    curl_pts = smooth_path(cp, 4)
    path = smooth_path(tail, 3)[:-1] + flat + curl_pts
    n0 = len(path) - len(curl_pts)
    # к кончику лента сужается
    sc_ = [1.0] * n0 + [1.0 - 0.3 * (k / (len(curl_pts) - 1)) ** 2 for k in range(len(curl_pts))]
    put(m, M, sweep(path, rsec(w, 0.56, 0.12), sc_))
    tip = Vector(cp[-1])
    put(m, T, sphere(0.42 * max(sc, 0.8), 12, 8), tip + Vector((0, 0.1, 0.05)), smooth=True)
    return tip

def lamp(m, pos, s=1.0):
    """фонарь: поддон, стекло, четыре стойки, двускатная крышка с шишкой и кольцо"""
    p = Vector(pos)
    put(m, T, bx(1.0 * s, 1.0 * s, 0.18 * s, 0.05), p)
    put(m, T, bx(0.8 * s, 0.8 * s, 0.1 * s, 0.03), p + Vector((0, 0, 0.13 * s)))
    put(m, L, bx(0.7 * s, 0.7 * s, 0.82 * s, 0.04), p + Vector((0, 0, 0.56 * s)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, T, bx(0.1 * s, 0.1 * s, 0.86 * s, 0.02), p + Vector((sx * 0.4 * s, sy * 0.4 * s, 0.56 * s)))
    put(m, T, bx(0.96 * s, 0.96 * s, 0.1 * s, 0.03), p + Vector((0, 0, 1.0 * s)))
    put(m, T, cyl(0.66 * s, 0.42 * s, 4, r2=0.14 * s), p + Vector((0, 0, 1.25 * s)), (0, 0, math.pi / 4))
    put(m, T, sphere(0.13 * s, 8, 6), p + Vector((0, 0, 1.5 * s)), smooth=True)
    put(m, F, torus(0.16 * s, 0.035 * s, 10, 5), p + Vector((0, 0, 1.72 * s)), (math.pi / 2, 0, 0), smooth=True)

def seat(m, x, z, ytop=0.4, w=2.6, back=True):
    """сиденье: деревянная рама, мягкая подушка с пуговицами, спинка на двух стойках"""
    put(m, "LightWood", bx(w - 0.1, w - 0.1, 0.14, 0.03), R(x, ytop + 0.07, z))
    put(m, S, box(w, w, 0.42, 0.15, segs=2), R(x, ytop + 0.33, z), smooth=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            put(m, T, sphere(0.09, 8, 5, (1, 1, 0.5)), R(x + sx * 0.6, ytop + 0.545, z + sz * 0.6), smooth=True)
    if back:
        zb = z + w / 2 + 0.12
        put(m, S, box(w, 0.34, 1.2, 0.14, segs=2), R(x, ytop + 0.95, zb), (-0.12, 0, 0), smooth=True)
        put(m, T, box(w + 0.06, 0.2, 0.12, 0.04), R(x, ytop + 1.58, zb + 0.07), (-0.12, 0, 0))
        for sx in (-1, 1):
            put(m, "LightWood", bx(0.16, 0.14, 1.3, 0.03), R(x + sx * (w / 2 - 0.3), ytop + 0.85, zb + 0.2), (-0.12, 0, 0))
            for h in (0.7, 1.2):
                put(m, T, sphere(0.08, 8, 5, (1, 0.5, 1)), R(x + sx * 0.6, ytop + h, zb - 0.19 + (h - 0.95) * 0.12), smooth=True)

def handle(m, x, p0, p1, half=1.15):
    """руль: стойка от p0 до p1 (y, z в мире) и ручка"""
    bar(m, F, (x, p0[0], p0[1]), (x, p1[0], p1[1]), 0.24, 0.24, 0.05)
    y, z = p1[0] + 0.05, p1[1] + 0.05
    put(m, F, tube([(x - half, y, z), (x + half, y, z)], 0.14, 8), smooth=True)
    for sx in (-1, 1):
        put(m, S, cyl(0.2, 0.6, 8), (x + sx * (half - 0.2), y, z), (0, math.pi / 2, 0), smooth=True)

def trim_y(m, w, length, t, pos):
    """окантовка вдоль саней; у Candy — в полоску"""
    put(m, T, bx(w, length, t, 0.05), pos)
    if SK == "Candy":
        n = int(length / 1.7)
        for i in range(n):
            y = -length / 2 + (i + 0.5) * length / n
            put(m, B, bx(w + 0.08, length / n * 0.45, t + 0.08), Vector(pos) + Vector((0, y, 0)))

def railfx(m, xface, yrel, zc, length):
    """украшение борта по скину: xface — внешняя грань борта (со знаком), yrel — высота над Base, zc — центр вдоль саней"""
    sx = 1 if xface > 0 else -1
    if SK == "Ginger":
        n = int(length / 1.5)
        for i in range(n):
            put(m, T, sphere(0.16, 8, 5), R(xface, yrel, zc - length / 2 + (i + 0.5) * length / n), smooth=True)
    elif SK in ("Midnight", "Aurora"):
        put(m, L, bx(0.12, length * 0.92, 0.18), R(xface, yrel - 0.25, zc))
    elif SK == "Gold":
        for k in (-0.38, 0, 0.38):
            put(m, M, sphere(0.2, 8, 5), R(xface, yrel, zc + k * length), smooth=True)
    elif SK == "Ice":
        n = int(length / 2.2)
        for i in range(n):
            put(m, "Ice", cyl(0.16, 0.75, 5, r2=0.01), R(xface - sx * 0.12, yrel - 0.75, zc - length / 2 + (i + 0.5) * length / n), (math.pi, 0, 0))

def emblem(m, p, s=1.0):
    """знак скина на задней стенке; p — точка на стенке, смотрит назад (+Y)"""
    p = Vector(p)
    fy = (math.pi / 2, 0, 0)
    if SK == "Classic":
        put(m, T, cyl(0.75 * s, 0.2, 5), p, fy)
    elif SK == "Candy":
        put(m, T, cyl(0.75 * s, 0.2, 12), p, fy)
        put(m, B, cyl(0.5 * s, 0.32, 12), p, fy)
        put(m, T, sphere(0.2 * s, 8, 5), p + Vector((0, 0.16, 0)), smooth=True)
    elif SK == "Pine":
        put(m, "Needles", torus(0.62 * s, 0.22 * s, 12, 6), p + Vector((0, 0.1, 0)), fy, smooth=True)
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            put(m, "BulbRed", sphere(0.16 * s, 8, 5), p + Vector((math.cos(a) * 0.62 * s, 0.3 * s, math.sin(a) * 0.62 * s)), smooth=True)
    elif SK == "Ice":
        for a in (0, math.pi / 3, -math.pi / 3):
            put(m, "Ice", ico(0.5 * s, 1, (0.42, 0.42, 1.75)), p + Vector((0, 0.12, 0)), (0, a, 0))
    elif SK == "Ginger":
        put(m, S, sphere(0.5 * s, 10, 6, (1, 0.6, 1)), p, smooth=True)
        for i in range(6):
            a = i * math.pi / 3
            put(m, T, sphere(0.15 * s, 8, 5), p + Vector((math.cos(a) * 0.8 * s, 0, math.sin(a) * 0.8 * s)), smooth=True)
    elif SK == "Midnight":
        put(m, L, cyl(0.8 * s, 0.16, 4), p, fy)
        put(m, L, cyl(0.6 * s, 0.22, 4), p, (math.pi / 2, math.pi / 4, 0))
    elif SK == "Gold":
        put(m, T, cyl(0.95 * s, 0.2, 5), p, fy)
        put(m, M, sphere(0.28 * s, 10, 6), p + Vector((0, 0.12, 0)), smooth=True)
    elif SK == "Aurora":
        put(m, T, torus(0.8 * s, 0.09 * s, 14, 5), p + Vector((0, 0.03, 0)), fy, smooth=True)
        put(m, L, ico(0.55 * s, 1, (0.9, 0.4, 1.5)), p)

# ================================================================ 1. Sleigh — обычные сани на 4 места
def sleigh_old(m, broken=False, runners=True):
    put(m, "DarkWood", bx(6.0, 18.0, 0.8, 0.08), R(0, 0, 0))
    put(m, "DarkWood", bx(6.0, 5.2, 0.4, 0.06), R(0, 0.2, 11.6))
    for sx in (-1, 1):
        x = sx * 2.6
        snapped = broken and sx < 0
        if snapped:
            put(m, M, bx(0.8, 15.2, 0.6, 0.1), (x, 5.6, 0.3))
            bar(m, M, (x, 13.1, 0.3), (x, 13.9, 0.65), 0.8, 0.6, 0.1)
            put(m, M, bx(0.8, 6.5, 0.6, 0.1), (x - 2.3, -7.0, 0.32), (0, 0.12, 0.42))      # отломанный нос лежит рядом
            bar(m, M, (x - 3.6, -10.2, 0.4), (x - 4.4, -11.4, 1.3), 0.8, 0.5)
        elif runners:
            runner(m, x, -9.5, 13.2)
        for y in (-6.0, 0.0, 6.0, 11.5):
            if runners and not (snapped and y < -2):
                put(m, F, cyl(0.28, 0.75, 8), (x, y, 0.92))
    if not broken and runners:
        put(m, T, tube([(-2.6, -11.7, 3.6), (2.6, -11.7, 3.6)], 0.2, 8), smooth=True)
        for sx in (-1, 1):
            bar(m, F, (sx * 2.2, -11.7, 3.5), (sx * 2.2, -8.9, 2.5), 0.22, 0.22, 0.04)
    for sx in (-1, 1):
        if broken and sx > 0:                                                             # борт сорван и висит
            bar(m, B, R(3.0, 0.9, -6.5), R(3.9, -0.6, 8.0), 0.5, 1.2, 0.1)
        else:
            put(m, B, bx(0.5, 15.5, 1.2, 0.1), R(sx * 2.8, 1.0, 1.0))
            trim_y(m, 0.62, 15.6, 0.22, R(sx * 2.8, 1.7, 1.0))
            if not broken:
                railfx(m, sx * 3.05, 1.0, 1.0, 15.5)
    prof = [(y, z + G) for y, z in ((-9.0, 0.4), (-5.4, 0.4), (-5.4, 2.8), (-6.0, 2.8), (-9.0, 0.95))]
    if broken:
        put(m, B, prism(prof, 2.9), (-1.6, 0, -0.25), (0, 0.10, math.pi / 2))
        put(m, B, prism(prof, 2.9), (1.55, 0, 0), (0, 0, math.pi / 2))
        put(m, T, bx(1.0, 1.0, 0.18, 0.04), (0.3, -8.4, 2.9), (0.5, 0.2, 0))
        put(m, "Coal", bx(0.78, 0.78, 0.85), (0.4, -8.7, 3.2), (0.5, 0.2, 0))
    else:
        put(m, B, prism(prof, 6.0), (0, 0, 0), (0, 0, math.pi / 2))
        put(m, T, bx(6.1, 0.5, 0.22, 0.06), R(0, 0.55, -8.9))
        for sx in (-1, 1):
            bar(m, T, (sx * 3.05, -9.0, 0.98 + G), (sx * 3.05, -6.0, 2.83 + G), 0.14, 0.2)
        put(m, T, bx(6.1, 0.75, 0.16, 0.05), R(0, 2.86, -5.7))
        lamp(m, (0, -8.2, 3.1))
        handle(m, 0, (-5.75, 2.7 + G), (-5.1, 3.55 + G))
    for i, z in enumerate((-3.9, -0.3, 3.3, 6.9)):
        if broken and i == 2:
            put(m, S, bx(2.6, 2.6, 0.45, 0.12), (4.6, 5.0, 0.25), (0.05, 0, 0.6))          # вылетело
            continue
        seat(m, 0, z, back=i < 3)
    if broken:
        put(m, B, bx(2.9, 0.6, 3.2, 0.12), R(-1.55, 1.8, 9.3), (-0.45, 0, 0))
        put(m, B, bx(2.9, 0.6, 2.1, 0.12), R(1.55, 1.45, 8.7), (0, 0.1, 0))
        put(m, "LightWood", bx(0.5, 2.6, 0.15), (1.3, 9.6, 2.9), (0.3, 0.2, 0.4))
    else:
        put(m, B, bx(6.0, 0.6, 3.2, 0.12), R(0, 2.0, 8.7))
        put(m, T, bx(6.12, 0.72, 0.3, 0.1), R(0, 3.7, 8.7))
        emblem(m, R(0, 2.4, 9.05))
    for sx in (-1, 1):
        for yy in (9.15, 14.05):
            put(m, "LightWood", bx(0.34, 0.34, 1.25, 0.05), R(sx * 2.8, 1.0, yy))
        for h in (0.75, 1.3):
            put(m, "LightWood", bx(0.2, 4.9, 0.3, 0.04), R(sx * 2.8, h, 11.6))
    if broken:
        put(m, "LightWood", bx(0.2, 5.4, 0.3, 0.04), (0.5, 16.3, 0.16), (0, 0, 1.2))
        for px, py, a in ((-5.2, 2.0, 0.5), (5.6, -3.5, -0.8), (-4.4, 10.5, 1.9)):
            put(m, "DarkWood", bx(0.7, 3.2, 0.18, 0.03), (px, py, 0.1), (0, 0, a))
        put(m, "Coal", sphere(1.0, 10, 6, (2.2, 2.6, 0.06)), (0.2, -6.5, 0.03))             # пятно копоти
    else:
        for h in (0.75, 1.3):
            put(m, "LightWood", bx(5.4, 0.2, 0.3, 0.04), R(0, h, 14.05))

# верх борта (y, z): высокий у спинки, плавно спускается к передку; дальше — кромка капота до переднего валика
SIDE_TOP = [(9.0, 5.35), (7.4, 4.75), (5.4, 4.2), (3.0, 3.85), (0.4, 3.7), (-2.4, 3.75), (-4.4, 4.0), (-5.6, 4.42)]
HOOD_TOP = [(-5.6, 4.42), (-6.7, 4.7), (-7.8, 4.8), (-8.7, 4.65), (-9.3, 4.3)]
XS = 3.12                                    # внешняя грань борта

def sleigh(m, broken=False, runners=True):
    if broken:
        return sleigh_old(m, True, runners)
    # --- настил: рама и отдельные доски, сзади багажная площадка
    put(m, "DarkWood", bx(5.9, 17.9, 0.68, 0.05), (0, 0, 1.54))
    put(m, "DarkWood", bx(5.9, 5.1, 0.3, 0.04), (0, 11.62, 1.75))
    for i in range(9):
        xx = -2.64 + i * 0.66
        put(m, "DarkWood", bx(0.6, 17.9, 0.14, 0.03), (xx, 0, 1.93))
        put(m, "DarkWood", bx(0.6, 5.1, 0.14, 0.03), (xx, 11.62, 1.93))
    for yy in (-7.5, -2.5, 2.5, 7.5, 12.0):                                # поперечины под настилом
        put(m, F, bx(5.6, 0.36, 0.3, 0.05), (0, yy, 1.14))
    # --- полозья, стойки с фланцами, подкосы
    for sx in (-1, 1):
        x = sx * 2.6
        if runners:
            runner(m, x, -9.5, 13.2)
            for y in (-6.0, 0.0, 6.0, 11.5):
                put(m, F, cyl(0.24, 0.8, 10), (x, y, 0.92), smooth=False)
                put(m, F, cyl(0.38, 0.12, 10), (x, y, 0.62))
                put(m, F, cyl(0.38, 0.12, 10), (x, y, 1.24))
            for y in (-6.0, 0.0, 6.0):
                for dy in (-1.5, 1.5):
                    put(m, F, tube([(x, y, 0.62), (x, y + dy, 1.2)], 0.1, 6), smooth=True)
    if runners:
        put(m, T, tube([(-2.6, -11.7, 3.6), (2.6, -11.7, 3.6)], 0.2, 10), smooth=True)
        for sx in (-1, 1):
            put(m, F, tube(smooth_path([(sx * 2.2, -11.7, 3.5), (sx * 2.2, -10.6, 2.75), (sx * 2.2, -9.3, 2.45)], 4), 0.12, 6), smooth=True)
            put(m, T, sphere(0.3, 10, 6), (sx * 2.6, -11.7, 3.6), smooth=True)
    # --- борта: гнутая панель, поручень с завитком у спинки, по капоту поручень уходит к валику
    top = smooth_path(SIDE_TOP, 4)
    hood = smooth_path(HOOD_TOP, 4)
    a0 = math.atan2(5.45 - 5.1, 9.0 - 9.42)
    curl = []
    for i in range(22, -1, -1):
        t = i / 22
        ang, rr = a0 - t * math.pi * 2.4, 0.55 * (1 - 0.72 * t)
        curl.append((9.42 + math.cos(ang) * rr, 5.1 + math.sin(ang) * rr, 1.0 - 0.35 * t))
    for sx in (-1, 1):
        poly = [(y, z) for y, z in ((v.x, v.y) for v in (Vector(p) for p in top))] + [(-5.6, 1.25), (9.0, 1.25)]
        put(m, B, plate(poly, sx * (XS - 0.34), sx * XS))
        xr = sx * (XS - 0.17)
        path = [(xr, y, z) for y, z, _ in curl] + [(xr, v[0], v[1] + 0.1) for v in top[1:]] + [(xr, v[0], v[1] + 0.06) for v in hood[1:]]
        sc_ = [k for _, _, k in curl] + [1.0] * (len(path) - len(curl))
        put(m, T, sweep(path, ring(0.16, 8), sc_), smooth=True)
        put(m, T, sphere(0.2, 10, 6), (xr, curl[0][0], curl[0][1]), smooth=True)
        put(m, T, sphere(0.23, 10, 6), (xr, -5.6, 4.5), smooth=True)
        if SK == "Candy":                                                  # полосатый поручень
            for k in range(2, len(top) - 2, 4):
                put(m, B, sweep([(xr, top[k][0], top[k][1] + 0.1), (xr, top[k + 1][0], top[k + 1][1] + 0.1)], ring(0.19, 8)), smooth=True)
        xo = sx * (XS + 0.02)
        # две полосы вдоль борта и ряд заклёпок
        put(m, T, bx(0.06, 13.6, 0.1, 0.02), (xo, 1.2, 3.02))
        put(m, T, bx(0.06, 13.6, 0.05), (xo, 1.2, 2.87))
        for k in range(11):
            put(m, F, sphere(0.08, 6, 4, (0.6, 1, 1)), (xo, -5.0 + k * 1.3, 2.2), smooth=True)
        # снежинка
        e = Vector((xo, 3.0, 2.58))
        for k in range(3):
            put(m, T, bx(0.06, 0.78, 0.07), e, (math.radians(60 * k), 0, 0))
        put(m, T, sphere(0.11, 8, 5, (0.5, 1, 1)), e, smooth=True)
        for k in range(6):
            a_ = math.radians(60 * k)
            put(m, T, sphere(0.06, 6, 4, (0.6, 1, 1)), e + Vector((0, math.cos(a_) * 0.39, math.sin(a_) * 0.39)), smooth=True)
        # ремень с бубенцами
        put(m, "Coal", bx(0.05, 6.2, 0.14), (xo, -0.6, 3.26))
        for k in range(8):
            yb = -3.4 + k * 0.8
            put(m, "Gold", sphere(0.15, 10, 7), (sx * (XS + 0.14), yb, 3.16), smooth=True)
            put(m, "Coal", bx(0.04, 0.2, 0.04), (sx * (XS + 0.285), yb, 3.1))
        railfx(m, sx * (XS + 0.02), 0.72, 1.0, 15.0)
        # фонарь на стойке у передка
        f = Vector((sx * 2.75, -5.1, 4.5))
        put(m, F, cyl(0.08, 0.9, 8), f + Vector((0, 0, 0.35)), smooth=True)
        put(m, F, bx(0.56, 0.56, 0.08, 0.02), f + Vector((0, 0, 0.82)))
        put(m, L, bx(0.4, 0.4, 0.52), f + Vector((0, 0, 1.12)))
        for cx in (-0.22, 0.22):
            for cy in (-0.22, 0.22):
                put(m, F, bx(0.06, 0.06, 0.56), f + Vector((cx, cy, 1.12)))
        put(m, F, bx(0.6, 0.6, 0.1, 0.02), f + Vector((0, 0, 1.43)))
        put(m, F, cyl(0.3, 0.22, 4, r2=0.06), f + Vector((0, 0, 1.59)), (0, 0, math.pi / 4))
        put(m, T, sphere(0.1, 8, 5), f + Vector((0, 0, 1.75)), smooth=True)
    # --- капот: гнутый щиток с валиком, круглая фара, приборная доска со стороны водителя
    front = smooth_path([(-9.3, 4.3), (-9.5, 3.9), (-9.46, 3.3), (-9.28, 2.5), (-9.05, 1.8), (-9.0, 1.25)], 3)
    hp = [(v[0], v[1]) for v in hood] + [(v[0], v[1]) for v in front[1:]] + [(-5.4, 1.25), (-5.4, 4.42)]
    put(m, B, plate(hp, -XS, XS))
    put(m, T, tube([(-XS - 0.05, -9.36, 4.22), (XS + 0.05, -9.36, 4.22)], 0.21, 10), smooth=True)
    for sx in (-1, 1):
        put(m, T, sphere(0.29, 10, 7), (sx * (XS + 0.02), -9.36, 4.22), smooth=True)
    put(m, T, bx(6.3, 0.3, 0.22, 0.06), (0, -9.12, 2.05))
    put(m, T, torus(0.56, 0.1, 16, 6), (0, -9.5, 3.25), (math.pi / 2 + 0.06, 0, 0), smooth=True)
    put(m, L, cyl(0.5, 0.16, 16), (0, -9.47, 3.25), (math.pi / 2 + 0.06, 0, 0))
    put(m, T, bx(5.6, 0.1, 0.14, 0.03), (0, -5.36, 4.3))
    put(m, "LightWood", bx(4.6, 0.08, 1.1, 0.03), (0, -5.38, 3.5))
    for gx in (-1.5, 1.5):
        put(m, T, torus(0.32, 0.06, 12, 5), (gx, -5.33, 3.55), (math.pi / 2, 0, 0), smooth=True)
        put(m, "Coal", cyl(0.3, 0.06, 12), (gx, -5.34, 3.55), (math.pi / 2, 0, 0))
        put(m, T, bx(0.04, 0.03, 0.24), (gx, -5.3, 3.62), (0, 0.5 * gx, 0))
    handle(m, 0, (-5.75, 2.7 + G), (-5.1, 3.55 + G))
    # --- сиденья
    for i, z in enumerate((-3.9, -0.3, 3.3, 6.9)):
        seat(m, 0, z, back=i < 3)
    # --- спинка: стенка с выгнутым верхом и валиком по дуге
    arch = [(x_, 5.25 + 0.42 * math.cos(math.pi * x_ / (2 * XS))) for x_ in [XS - 2 * XS * k / 16 for k in range(17)]]
    put(m, B, plate(arch + [(-XS, 1.3), (XS, 1.3)], 8.38, 8.97, axis="y"))
    put(m, T, sweep([(x_, 8.7, z_ + 0.08) for x_, z_ in arch], rsec(0.78, 0.34, 0.1)), smooth=False)
    put(m, T, bx(6.0, 0.08, 0.12, 0.03), (0, 8.99, 2.5))
    emblem(m, R(0, 2.4, 9.02))
    # --- багажная площадка: стойки с шишками и перила
    for sx in (-1, 1):
        for yy in (9.3, 14.05):
            put(m, "LightWood", bx(0.34, 0.34, 1.3, 0.06), (sx * 2.8, yy, 2.65))
            put(m, "LightWood", sphere(0.24, 10, 6), (sx * 2.8, yy, 3.4), smooth=True)
        for h in (2.35, 2.9):
            put(m, "LightWood", bx(0.2, 4.7, 0.3, 0.05), (sx * 2.8, 11.68, h))
    for h in (2.35, 2.9):
        put(m, "LightWood", bx(5.4, 0.2, 0.3, 0.05), (0, 14.05, h))
    for sx in (-1, 1):                                                     # кольца под верёвку
        put(m, F, torus(0.2, 0.045, 10, 5), (sx * 2.2, 14.2, 2.2), (0, math.pi / 2, 0), smooth=True)

# ================================================================ 2. Scout — лёгкие быстрые сани на 2 места
def scout(m):
    put(m, "DarkWood", bx(4.0, 11.0, 0.6, 0.06), R(0, 0, 0))
    tips = []
    for sx in (-1, 1):
        x = sx * 1.85
        tips.append(runner(m, x, -5.5, 6.0, w=0.5, sc=0.75))
        for y in (-3.5, 0.5, 4.5):
            put(m, F, cyl(0.2, 0.85, 8), (x, y, 0.95))
    put(m, T, tube([(-1.85, tips[0].y - 0.3, tips[0].z - 0.25), (1.85, tips[0].y - 0.3, tips[0].z - 0.25)], 0.15, 8), smooth=True)
    # обтекатель и ветровое стекло
    prof = [(y, z + G) for y, z in ((-6.8, 0.3), (-3.4, 0.3), (-3.4, 1.9), (-3.9, 1.9), (-6.8, 0.6))]
    put(m, B, prism(prof, 3.2), (0, 0, 0), (0, 0, math.pi / 2))
    put(m, T, bx(3.3, 0.6, 0.14, 0.04), R(0, 1.94, -3.65))
    put(m, T, bx(3.3, 0.3, 0.3, 0.05), R(0, 0.5, -6.8))
    put(m, "Glass", bx(3.0, 0.12, 1.3), R(0, 2.45, -3.45), (-0.35, 0, 0))
    lamp(m, (0, -5.5, G + 1.2), 0.7)
    handle(m, 0, (-3.5, 1.8 + G), (-2.6, 2.5 + G), 0.9)
    for i, z in enumerate((-1.3, 2.0)):
        seat(m, 0, z, ytop=0.3, w=2.2, back=i == 0)
    for sx in (-1, 1):
        put(m, B, bx(0.4, 8.4, 0.9, 0.08), R(sx * 1.8, 0.75, 0.8))
        trim_y(m, 0.5, 8.5, 0.18, R(sx * 1.8, 1.28, 0.8))
        railfx(m, sx * 2.0, 0.75, 0.8, 8.4)
        # два киля сзади
        fin = [(y, z + G) for y, z in ((3.6, 0.3), (5.5, 0.3), (5.3, 2.7), (4.7, 2.9))]
        put(m, B, prism(fin, 0.26), (sx * 1.75, 0, 0), (0, 0, math.pi / 2))
    put(m, B, bx(3.7, 0.4, 2.0, 0.08), R(0, 1.3, 3.55))
    put(m, T, bx(3.8, 0.5, 0.2, 0.06), R(0, 2.35, 3.55))
    emblem(m, R(0, 1.5, 3.78), 0.8)

# ================================================================ 3. Hauler — длинные грузовые сани, 2 ряда по 2 места
def hauler(m):
    put(m, "DarkWood", bx(7.0, 25.0, 0.9, 0.08), R(0, 0, 2.0))
    tips = []
    for sx in (-1, 1):
        x = sx * 3.0
        tips.append(runner(m, x, -10.5, 15.0, w=1.0))
        for y in (-8.0, -3.0, 2.0, 7.0, 12.0):
            put(m, F, cyl(0.32, 0.65, 8), (x, y, 0.87))
    put(m, M, bx(0.6, 23.0, 0.5, 0.08), (0, 2.5, 0.25))                                    # средний полоз-киль
    for y in (-6.0, 2.0, 10.0):
        put(m, F, bx(0.4, 0.4, 0.8), (0, y, 0.82))
    put(m, T, tube([(-3.0, tips[0].y - 0.4, 3.6), (3.0, tips[0].y - 0.4, 3.6)], 0.22, 8), smooth=True)
    for sx in (-1, 1):
        bar(m, F, (sx * 2.6, tips[0].y - 0.4, 3.5), (sx * 2.6, -10.2, 2.9), 0.24, 0.24, 0.04)
    # кабина
    prof = [(y, z + G) for y, z in ((-10.5, 0.45), (-7.6, 0.45), (-7.6, 3.0), (-8.3, 3.0), (-10.5, 1.7))]
    put(m, B, prism(prof, 7.0), (0, 0, 0), (0, 0, math.pi / 2))
    put(m, T, bx(7.2, 0.3, 0.4, 0.06), R(0, 0.75, -10.55))
    put(m, T, bx(7.1, 0.85, 0.16, 0.05), R(0, 3.05, -7.95))
    for sx in (-1, 1):
        lamp(m, (sx * 2.4, -9.6, G + 2.28), 0.8)
    handle(m, -1.7, (-7.9, 2.9 + G), (-7.25, 3.65 + G), 1.0)
    for z in (-5.9, -2.3):
        for sx in (-1, 1):
            seat(m, sx * 1.7, z, ytop=0.45, back=z < -3)
    put(m, B, bx(7.0, 0.6, 3.0, 0.12), R(0, 1.95, -0.5))
    put(m, T, bx(7.12, 0.72, 0.3, 0.1), R(0, 3.5, -0.5))
    for sx in (-1, 1):
        put(m, B, bx(0.5, 7.4, 1.3, 0.1), R(sx * 3.25, 1.1, -4.1))
        trim_y(m, 0.62, 7.5, 0.22, R(sx * 3.25, 1.85, -4.1))
        railfx(m, sx * 3.5, 1.1, -4.1, 7.4)
    # кузов
    for sx in (-1, 1):
        for k in range(3):
            put(m, "LightWood", bx(0.24, 14.0, 0.7, 0.04), R(sx * 3.3, 0.85 + k * 0.78, 7.2))
        for z in (0.45, 5.0, 9.6, 14.2):
            put(m, "DarkWood", bx(0.45, 0.45, 2.7, 0.06), R(sx * 3.28, 1.75, z))
    for k in range(3):
        put(m, "LightWood", bx(6.3, 0.24, 0.7, 0.04), R(0, 0.85 + k * 0.78, 14.25))
    put(m, F, bx(0.5, 0.1, 2.4), R(0, 1.65, 14.36))
    emblem(m, R(0, 1.65, 14.42), 1.0)

# ================================================================ 4. Breaker — тяжёлые сани-ледокол с отвалом
def breaker(m):
    put(m, "DarkWood", bx(6.4, 18.0, 0.8, 0.08), R(0, 0, 0))
    put(m, "DarkWood", bx(6.4, 4.4, 0.4, 0.06), R(0, 0.2, 11.2))
    for sx in (-1, 1):
        x = sx * 2.8
        runner(m, x, -9.5, 13.0, w=1.1, curl=False)
        for y in (-6.0, 0.0, 6.0, 11.0):
            put(m, F, bx(0.6, 0.9, 0.75, 0.05), (x, y, 0.92))
    # отвал
    nose = Vector((0, -13.6, 0))
    for sx in (-1, 1):
        end = Vector((sx * 3.7, -11.4, 0))
        mid = (nose + end) / 2
        ang = math.atan2(end.y - nose.y, end.x - nose.x)
        Lp = (end - nose).length
        put(m, B, bx(Lp + 0.2, 0.3, 3.2, 0.06), (mid.x, mid.y, 1.9), (0, 0, ang))
        put(m, M, bx(Lp + 0.3, 0.42, 0.32, 0.08), (mid.x, mid.y, 3.55), (0, 0, ang))
        put(m, M, bx(Lp + 0.3, 0.42, 0.32, 0.08), (mid.x, mid.y, 0.38), (0, 0, ang))
        out = Vector((sx * abs(math.sin(ang)), -abs(math.cos(ang)), 0)) * 0.18
        for k in (0.22, 0.5, 0.78):
            for z in (1.1, 2.8):
                put(m, T, sphere(0.17, 8, 5), nose.lerp(end, k) + out + Vector((0, 0, z)), smooth=True)
        bar(m, F, (sx * 2.3, -12.1, 2.7), (sx * 2.3, -8.6, 2.6), 0.32, 0.32, 0.05)
    put(m, M, bx(0.5, 0.5, 3.6, 0.1), (0, -13.65, 1.95))
    # капот
    prof = [(y, z + G) for y, z in ((-9.0, 0.4), (-5.4, 0.4), (-5.4, 3.0), (-6.4, 3.0), (-9.0, 1.8))]
    put(m, B, prism(prof, 6.4), (0, 0, 0), (0, 0, math.pi / 2))
    put(m, T, bx(6.5, 1.1, 0.16, 0.05), R(0, 3.06, -5.9))
    lamp(m, (0, -8.0, G + 2.3), 0.9)
    handle(m, 0, (-5.8, 2.9 + G), (-5.1, 3.7 + G))
    # бронированные борта
    for sx in (-1, 1):
        put(m, B, bx(0.5, 15.5, 1.9, 0.1), R(sx * 2.95, 1.35, 1.0))
        put(m, F, bx(0.6, 15.5, 0.5, 0.05), R(sx * 2.95, 0.7, 1.0))
        trim_y(m, 0.62, 15.6, 0.24, R(sx * 2.95, 2.38, 1.0))
        for z in (-5.5, -2.5, 0.5, 3.5, 6.5):
            put(m, T, sphere(0.15, 8, 5), R(sx * 3.2, 1.85, z), smooth=True)
        railfx(m, sx * 3.2, 1.3, 1.0, 15.5)
    for i, z in enumerate((-3.9, -0.3, 3.3, 6.9)):
        seat(m, 0, z, back=i < 3)
    put(m, B, bx(6.4, 0.6, 3.4, 0.12), R(0, 2.1, 8.7))
    put(m, T, bx(6.52, 0.72, 0.3, 0.1), R(0, 3.9, 8.7))
    emblem(m, R(0, 2.5, 9.05), 1.1)
    # железная рама грузовой площадки
    for sx in (-1, 1):
        for z in (9.2, 13.2):
            put(m, F, bx(0.3, 0.3, 1.3, 0.04), R(sx * 2.95, 1.05, z))
        for h in (0.9, 1.55):
            put(m, F, bx(0.2, 4.2, 0.24, 0.04), R(sx * 2.95, h, 11.2))
    for h in (0.9, 1.55):
        put(m, F, bx(5.9, 0.2, 0.24, 0.04), R(0, h, 13.2))

# ================================================================ ЗАПЧАСТИ — находят по пути и ставят на сани (Sleigh)
# Все запчасти — в системе координат саней: импортировал, приварил к Base, ничего не двигая.
# Красятся теми же ролями скина, что и сани.
def part_plow(m):
    """отвал спереди"""
    nose = Vector((0, -14.2, 0))
    for sx in (-1, 1):
        end = Vector((sx * 3.5, -12.55, 0))
        mid = (nose + end) / 2
        ang = math.atan2(end.y - nose.y, end.x - nose.x)
        Lp = (end - nose).length
        put(m, F, bx(Lp + 0.2, 0.28, 3.3, 0.06), (mid.x, mid.y, 1.95), (0, 0, ang))
        put(m, M, bx(Lp + 0.3, 0.4, 0.3, 0.08), (mid.x, mid.y, 3.65), (0, 0, ang))
        put(m, M, bx(Lp + 0.3, 0.4, 0.3, 0.08), (mid.x, mid.y, 0.35), (0, 0, ang))
        out = Vector((sx * abs(math.sin(ang)), -abs(math.cos(ang)), 0)) * 0.18
        for k in (0.2, 0.5, 0.8):
            for z in (1.1, 2.9):
                put(m, T, sphere(0.16, 8, 5), nose.lerp(end, k) + out + Vector((0, 0, z)), smooth=True)
        bar(m, F, (sx * 2.2, -12.9, 2.6), (sx * 2.2, -8.8, 2.9), 0.3, 0.3, 0.05)
    put(m, M, bx(0.5, 0.5, 3.7, 0.1), (0, -14.25, 2.0))

def part_wolfguard(m):
    """решётка с шипами по бортам"""
    for sx in (-1, 1):
        for z in (-5.0, -1.6, 1.8, 5.2, 8.6):
            put(m, F, bx(0.26, 0.26, 2.3, 0.04), R(sx * 2.95, 2.75, z))
        for h in (2.6, 3.7):
            put(m, F, bx(0.18, 13.9, 0.18), R(sx * 2.95, h, 1.8))
            for i in range(8):
                put(m, M, cyl(0.13, 0.75, 5, r2=0.01), R(sx * 3.3, h, -4.2 + i * 1.7), (0, sx * math.pi / 2, 0))
        bar(m, F, R(sx * 2.95, 1.7, -5.0), R(sx * 2.95, 3.7, -3.3), 0.16, 0.16, 0.0)

def sheet(nu, nv, fn, thick):
    """полотно: сетка nu x nv по функции fn(u, v) -> точка, с толщиной"""
    bm = bmesh.new()
    g = [[bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)
    return bm

def part_canopy(m):
    """тент над сиденьями: выгнутое полотно на дугах, с провисом между ними и зубчатой кромкой"""
    y0, y1, zt = -5.05, 8.75, 7.95
    ribs = [y0 + 0.45 + (y1 - y0 - 0.9) * k / 4 for k in range(5)]
    def arc(u):                                                            # u от -1 до 1: высота дуги
        return 0.9 * math.cos(u * math.pi / 2) ** 0.8
    def cloth(a, b):
        u, y = a * 2 - 1, y0 + (y1 - y0) * b
        k = (y - ribs[0]) / (ribs[1] - ribs[0])
        sag = 0.11 * math.sin(math.pi * k) ** 2 * (1 - u * u) if ribs[0] < y < ribs[-1] else 0.0
        return (u * 3.3, y, zt + 0.06 + arc(u) - sag)
    put(m, "Canvas", sheet(12, 28, cloth, 0.07), smooth=True)
    for yy in ribs:                                                        # дуги каркаса
        put(m, F, tube([(3.22 * (k / 6 - 1), yy, zt - 0.06 + arc(k / 6 - 1)) for k in range(13)], 0.09, 6), smooth=True)
    for sx in (-1, 1):
        for yy in (-4.6, 8.3):
            put(m, F, cyl(0.12, 4.7, 8), (sx * 2.8, yy, 5.6), smooth=True)
            put(m, F, cyl(0.2, 0.3, 8), (sx * 2.8, yy, 3.4))
            put(m, T, sphere(0.2, 10, 6), (sx * 2.8, yy, 7.95), smooth=True)
            put(m, F, tube([(sx * 2.8, yy, 7.1), (sx * 2.8, yy + (0.9 if yy < 0 else -0.9), 7.85)], 0.07, 6), smooth=True)
        put(m, F, tube([(sx * 3.22, y0 + 0.2, zt - 0.06), (sx * 3.22, y1 - 0.2, zt - 0.06)], 0.09, 6), smooth=True)
        teeth = [(y0, zt + 0.05), (y1, zt + 0.05)]                          # зубчатая кромка
        n = 16
        for k in range(n, -1, -1):
            yy = y0 + (y1 - y0) * k / n
            teeth.append((yy, zt - 0.22))
            if k:
                teeth.append((yy - (y1 - y0) / n / 2, zt - 0.62))
        put(m, T, plate(teeth, sx * 3.27, sx * 3.33))
    put(m, T, tube([(0, y0 - 0.05, zt + 0.98), (0, y1 + 0.05, zt + 0.98)], 0.11, 8), smooth=True)
    for yy in (y0 - 0.05, y1 + 0.05):
        put(m, T, sphere(0.2, 10, 6), (0, yy, zt + 0.98), smooth=True)

def part_stove(m):
    """печка на полке позади багажника"""
    yc = 15.4
    put(m, F, bx(3.2, 2.5, 0.2, 0.04), R(0, 0.3, yc))
    for sx in (-1, 1):
        bar(m, F, R(sx * 1.3, 0.2, 14.2), R(sx * 1.3, -0.9, 13.4), 0.2, 0.2, 0.03)
        bar(m, F, R(sx * 1.3, 0.2, 16.4), R(sx * 1.3, -0.9, 13.4), 0.18, 0.18, 0.03)
        for sy in (-1, 1):
            put(m, F, cyl(0.1, 0.4, 6), R(sx * 0.55, 0.6, yc + sy * 0.55))
    put(m, F, cyl(0.95, 1.9, 12), R(0, 1.75, yc), smooth=True)
    put(m, "Coal", cyl(1.05, 0.16, 12), R(0, 2.75, yc))
    put(m, "Coal", bx(0.95, 0.14, 0.85, 0.05), R(0, 1.7, yc + 0.93))
    put(m, "Ember", bx(0.6, 0.1, 0.45), R(0, 1.7, yc + 1.0))
    put(m, T, sphere(0.1, 8, 5), R(0.36, 1.7, yc + 1.05), smooth=True)
    put(m, F, tube([R(0.45, 2.8, yc - 0.3), R(0.45, 4.6, yc - 0.3), R(0.45, 5.0, yc + 0.1), R(0.45, 6.2, yc + 0.1)], 0.26, 8), smooth=True)
    put(m, "Coal", cyl(0.5, 0.35, 10, r2=0.1), R(0.45, 6.3, yc + 0.1))
    for k, dx in enumerate((-1.25, -1.0, -1.2)):
        put(m, "Wood", cyl(0.2, 1.6, 8), R(dx, 0.62 + (k == 2) * 0.36, yc + (k - 1) * 0.42 * (k < 2)), (math.pi / 2, 0, 0), smooth=True)

def part_lanterns(m):
    """фонари: два спереди на кронштейнах и два на спинке"""
    for sx in (-1, 1):
        pts = [R(sx * 2.8, 1.8, -5.0), R(sx * 3.0, 3.0, -5.6), R(sx * 3.35, 3.7, -6.8), R(sx * 3.4, 3.45, -7.9)]
        put(m, F, tube(pts, 0.13, 8), smooth=True)
        put(m, F, cyl(0.05, 0.5, 6), R(sx * 3.4, 3.2, -7.9))
        lamp(m, R(sx * 3.4, 1.75, -7.9), 0.95)
        lamp(m, R(sx * 2.5, 3.88, 8.7), 0.7)

def part_trailer(m):
    """прицеп на своих полозьях"""
    put(m, "DarkWood", bx(5.6, 9.0, 0.5, 0.06), (0, 21.7, 1.45))
    for sx in (-1, 1):
        x = sx * 2.4
        put(m, M, bx(0.7, 8.6, 0.5, 0.1), (x, 21.7, 0.25))
        bar(m, M, (x, 17.5, 0.3), (x, 16.6, 0.9), 0.7, 0.45, 0.08)
        for y in (18.5, 21.7, 24.9):
            put(m, F, cyl(0.22, 0.8, 8), (x, y, 0.85))
        for k in range(2):
            put(m, "LightWood", bx(0.22, 8.8, 0.6, 0.04), (sx * 2.7, 21.7, 2.1 + k * 0.7))
        for y in (17.45, 26.0):
            put(m, "DarkWood", bx(0.4, 0.4, 1.9, 0.05), (sx * 2.68, y, 2.6))
        bar(m, F, (sx * 1.5, 17.5, 1.3), (0, 15.2, 1.05), 0.22, 0.22, 0.04, ext=0.2)   # дышло
    for y in (17.45, 26.0):
        for k in range(2):
            put(m, "LightWood", bx(5.2, 0.22, 0.6, 0.04), (0, y, 2.1 + k * 0.7))
    bar(m, F, (0, 15.3, 1.05), (0, 13.9, 1.0), 0.26, 0.26, 0.04)
    put(m, T, torus(0.3, 0.09, 10, 5), (0, 13.75, 1.0), smooth=True)

def part_sail(m):
    """парус на мачте в багажнике: надутое ветром полотно, гик, кольца на мачте, вымпел"""
    put(m, "Wood", cyl(0.22, 9.0, 10), R(0, 4.9, 11.6), smooth=True)
    put(m, F, cyl(0.42, 0.5, 10), R(0, 0.65, 11.6))
    put(m, F, cyl(0.3, 0.2, 10), R(0, 2.5, 11.6))
    put(m, "Wood", tube([(0, 11.6, G + 2.7), (0, 16.5, G + 2.7)], 0.13, 8), smooth=True)
    put(m, T, sphere(0.2, 8, 5), (0, 16.5, G + 2.7), smooth=True)
    def cloth(a, b):                                                        # a вдоль гика, b вверх по мачте
        y = 11.78 + 4.45 * a * (1 - b)
        z = G + 2.85 + 6.15 * b
        return (0.85 * math.sin(math.pi * a) * math.sin(math.pi * min(1.0, b * 1.15 + 0.08)) * (1 - b * 0.5), y, z)
    put(m, "Canvas", sheet(10, 14, cloth, 0.05), smooth=True)
    for b in (0.12, 0.34, 0.56, 0.78):                                      # кольца, которыми парус ходит по мачте
        put(m, T, torus(0.3, 0.05, 10, 5), (0, 11.6, G + 2.85 + 6.15 * b), smooth=True)
    for b in (0.3, 0.6):                                                    # рейки-латы поперёк паруса
        put(m, T, tube([cloth(a / 6, b) for a in range(7)], 0.045, 5), smooth=True)
    def flag(a, b):
        y = 11.82 + 1.5 * a
        return (0.12 * math.sin(a * 7.0), y, G + 8.4 + 0.7 * b * (1 - a * 0.75) + 0.35 * a * 0.75)
    put(m, B, sheet(8, 2, flag, 0.04), smooth=True)
    put(m, T, sphere(0.26, 10, 6), R(0, 9.45, 11.6), smooth=True)
    for sx in (-1, 1):                                                      # растяжки к углам багажника
        put(m, "Rope", tube([R(0, 8.6, 11.6), R(sx * 2.8, 1.6, 9.2)], 0.05, 5))
    put(m, "Rope", tube([(0, 16.4, G + 2.7), (0, 14.0, G + 0.5)], 0.05, 5))

def part_engine(m):
    """мотор с винтом в багажнике (аэросани)"""
    hub = R(0, 3.4, 13.2)
    put(m, F, bx(1.6, 2.4, 1.4, 0.1), R(0, 3.4, 11.4))
    for sx in (-1, 1):
        for z in (10.2, 12.6):
            bar(m, F, R(sx * 1.9, 0.4, z), R(sx * 0.6, 2.9, 11.4), 0.2, 0.2, 0.03)
        for z in (10.8, 11.5, 12.2):
            put(m, M, cyl(0.24, 0.7, 8), R(sx * 0.95, 3.9, z), (0, sx * 0.9, 0), smooth=True)
    put(m, F, cyl(0.2, 1.0, 8), R(0, 3.4, 12.8), (math.pi / 2, 0, 0))
    put(m, T, sphere(0.36, 10, 6, (1, 1.4, 1)), hub + Vector((0, 0.15, 0)), smooth=True)
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.3
        put(m, "Wood", bx(0.5, 0.1, 2.7, 0.04), hub + Vector((math.sin(a), 0, math.cos(a))) * 1.3, (0, a, 0))
    put(m, M, torus(2.9, 0.1, 20, 5), hub, (math.pi / 2, 0, 0), smooth=True)
    for a in (0.6, 2.54, 3.74, 5.68):
        bar(m, M, hub + Vector((math.sin(a), -1.0, math.cos(a))) * 0.5, hub + Vector((math.sin(a) * 2.9, 0, math.cos(a) * 2.9)), 0.1, 0.1, 0.0)
    put(m, B, cyl(0.5, 1.7, 10), R(-1.9, 0.9, 10.5), (math.pi / 2, 0, 0), smooth=True)   # бак
    put(m, T, cyl(0.14, 0.25, 6), R(-1.9, 1.45, 10.2))

def part_tracks(m):
    """гусеницы по бокам вместо полозьев"""
    for sx in (-1, 1):
        x = sx * 3.75
        prof = []
        for cy, a0 in ((11.0, -math.pi / 2), (-8.6, math.pi / 2)):
            for i in range(7):
                a = a0 + i * math.pi / 6
                prof.append((cy + math.cos(a) * 0.95, 0.95 + math.sin(a) * 0.95))
        put(m, "Tire", prism(prof, 1.2), (x, 0, 0), (0, 0, math.pi / 2))
        for y in (-8.6, -4.7, -0.8, 3.1, 7.0, 11.0):
            put(m, F, cyl(0.7, 1.34, 10), (x, y, 0.95), (0, math.pi / 2, 0))
            put(m, T, cyl(0.25, 1.44, 6), (x, y, 0.95), (0, math.pi / 2, 0))
        for i in range(16):
            put(m, M, bx(1.3, 0.3, 0.14), (x, -8.2 + i * 1.25, 1.93))
        for y in (-6.0, 0.0, 6.0):
            put(m, F, bx(0.9, 0.6, 0.4, 0.04), (sx * 3.0, y, 1.5))
        put(m, F, bx(0.16, 19.0, 0.3), (x - sx * 0.66, 1.2, 1.5))                         # балка вдоль гусеницы

# ---------------------------------------------------------------- двигатели и полозья (каталог 5А)
def drive_wheel(m, r=1.0, yc=15.7):
    """шипованное ведущее колесо позади багажника"""
    c = Vector((0, yc, r + 0.47))
    put(m, M, cyl(r, 0.5, 12), c, (0, math.pi / 2, 0))
    put(m, T, cyl(r * 0.35, 0.62, 8), c, (0, math.pi / 2, 0))
    for i in range(12):
        a = i * math.pi / 6
        put(m, T, cyl(0.16, 0.45, 5, r2=0.01), c + Vector((0, math.cos(a), math.sin(a))) * (r + 0.2), (a - math.pi / 2, 0, 0))
    put(m, F, cyl(0.14, 1.5, 8), c, (0, math.pi / 2, 0))
    for sx in (-1, 1):
        bar(m, F, (sx * 0.62, 13.9, G + 0.3), (sx * 0.62, yc, c.z), 0.22, 0.22, 0.04, ext=0.2)
    return c

def part_boiler(m):
    """паровой котёл: топится дровами, крутит ведущее колесо"""
    put(m, F, bx(2.6, 4.0, 0.3, 0.04), R(0, 0.55, 11.4))
    put(m, F, cyl(1.15, 4.2, 12), R(0, 1.85, 11.4), (math.pi / 2, 0, 0), smooth=True)
    for z in (10.0, 12.8):
        put(m, T, cyl(1.21, 0.2, 12), R(0, 1.85, z), (math.pi / 2, 0, 0), smooth=True)
    put(m, "Coal", cyl(0.62, 0.12, 10), R(0, 1.7, 13.52), (math.pi / 2, 0, 0))
    put(m, "Ember", bx(0.55, 0.1, 0.35), R(0, 1.65, 13.6))
    put(m, F, cyl(0.36, 3.3, 10), R(0, 4.4, 10.0), smooth=True)
    put(m, "Coal", cyl(0.52, 0.35, 10, r2=0.42), R(0, 6.2, 10.0))
    put(m, T, sphere(0.45, 10, 6), R(0, 3.0, 12.2), smooth=True)
    put(m, T, cyl(0.08, 0.6, 6), R(0, 3.6, 12.2))
    c = drive_wheel(m)
    bar(m, M, R(0.95, 1.6, 13.3), (0.95, c.y, c.z + 0.45), 0.14, 0.14, 0.0)             # шатун
    put(m, M, cyl(0.2, 0.9, 8), R(0.95, 1.6, 13.0), (math.pi / 2, 0, 0), smooth=True)
    put(m, F, bx(0.5, 0.2, 0.2), (0.5, c.y, c.z + 0.45))
    for k, dx in enumerate((-2.0, -1.75, -1.95)):
        put(m, "Wood", cyl(0.2, 1.6, 8), R(dx, 0.62 + (k == 2) * 0.36, 10.4 + (k - 1) * 0.0 + (k < 2) * (k * 0.0)), (math.pi / 2, 0, 0), smooth=True)

def part_emotor(m):
    """электромотор с аккумуляторами"""
    for sx in (-1, 1):
        put(m, B, bx(2.2, 2.0, 1.3, 0.08), R(sx * 1.3, 1.05, 10.3))
        for k in range(3):
            put(m, L, bx(1.5, 0.22, 0.08), R(sx * 1.3, 1.72, 9.75 + k * 0.55))
        put(m, T, cyl(0.12, 0.3, 6), R(sx * 0.6, 1.85, 11.0))
        put(m, "Coal", tube([R(sx * 0.6, 1.9, 11.0), R(sx * 0.5, 2.3, 11.6), R(sx * 0.4, 1.9, 12.2)], 0.07, 5), smooth=True)
    put(m, M, cyl(0.8, 2.2, 12), R(0, 1.2, 12.7), (math.pi / 2, 0, 0), smooth=True)
    put(m, T, cyl(0.86, 0.25, 12), R(0, 1.2, 11.75), (math.pi / 2, 0, 0), smooth=True)
    put(m, L, cyl(0.3, 0.12, 8), R(0, 2.0, 12.7))
    put(m, F, cyl(0.05, 2.6, 5), R(2.3, 1.7, 13.6))
    put(m, L, sphere(0.16, 8, 5), R(2.3, 3.05, 13.6), smooth=True)
    c = drive_wheel(m, 0.8)
    bar(m, F, R(0, 1.0, 13.7), (0, c.y - 0.9, c.z + 0.3), 0.3, 0.3, 0.05)

def part_rockets(m):
    """три ракеты-фейерверка на раме"""
    ax = Vector((0, -math.cos(0.2), math.sin(0.2)))
    rot = (math.pi / 2 - 0.2, 0, 0)
    for x in (-1.7, 0.0, 1.7):
        c = R(x, 2.3, 11.6)
        put(m, B, cyl(0.38, 3.0, 10), c, rot, smooth=True)
        put(m, T, cyl(0.38, 0.9, 10, r2=0.01), c + ax * 1.95, rot, smooth=True)
        for k in (-0.6, 0.5):
            put(m, T, cyl(0.41, 0.3, 10), c + ax * k, rot, smooth=True)
        put(m, "Coal", cyl(0.3, 0.35, 8, r2=0.2), c - ax * 1.6, rot)
        for a in (0, math.pi / 2):
            put(m, T, bx(1.3, 0.7, 0.06), c - ax * 1.15, (rot[0], a, 0))
        put(m, "Rope", tube([c - ax * 1.75, c - ax * 2.1 + Vector((0.1, 0, -0.25))], 0.04, 5))
    put(m, F, bx(4.7, 0.3, 0.3, 0.04), R(0, 1.95, 10.6))
    put(m, F, bx(4.7, 0.3, 0.3, 0.04), R(0, 1.55, 12.6))
    for sx in (-1, 1):
        put(m, F, bx(0.25, 0.25, 1.6), R(sx * 2.2, 1.17, 10.6))
        put(m, F, bx(0.25, 0.25, 1.2), R(sx * 2.2, 0.97, 12.6))

def part_reindeer(m):
    """оленья упряжка: дышло, два ярма с хомутами, вожжи, морковка. Сами олени — модель Deer x2."""
    put(m, "Wood", tube([(0, -11.7, 3.55), (0, -17.0, 3.2), (0, -22.5, 3.0)], 0.16, 8), smooth=True)
    for y in (-15.8, -21.2):
        z = 3.27 if y > -17 else 3.05
        put(m, "Wood", tube([(-2.6, y, z), (2.6, y, z)], 0.13, 8), smooth=True)
    for sx in (-1, 1):
        put(m, S, torus(0.95, 0.2, 14, 6), (sx * 1.7, -21.2, 3.0), (math.pi / 2, 0, 0), smooth=True)
        put(m, T, sphere(0.22, 8, 5), (sx * 1.7, -21.2, 1.9), smooth=True)
        put(m, "Rope", tube([(sx * 1.7, -21.2, 3.95), (sx * 1.2, -13.0, 4.3), (sx * 0.7, -5.1, 5.15)], 0.04, 5))
        put(m, "Rope", tube([(sx * 1.7, -20.9, 3.2), (sx * 2.3, -15.8, 3.27)], 0.05, 5))
    put(m, "Wood", tube([(0, -22.4, 3.0), (0, -24.6, 4.6)], 0.07, 6))
    put(m, "Rope", tube([(0, -24.6, 4.6), (0, -24.7, 3.9)], 0.03, 5))
    put(m, "Carrot", cyl(0.2, 0.8, 7, r2=0.01), (0, -24.7, 3.55), (math.pi, 0, 0))

def part_runners_steel(m):
    """стальные полозья: шире, с золотой кромкой"""
    tips = []
    for sx in (-1, 1):
        x = sx * 2.6
        tips.append(runner(m, x, -9.5, 13.4, w=1.05, sc=1.1))
        put(m, T, bx(0.14, 22.6, 0.66, 0.03), (x + sx * 0.56, 2.0, 0.33))
        for y in (-8.0, -3.0, 3.0, 9.0):
            bar(m, M, (x, y, 0.5), (x, y + 1.4, 1.25), 0.3, 0.3, 0.05)
    put(m, T, tube([(-2.6, tips[0].y - 0.3, tips[0].z - 0.25), (2.6, tips[0].y - 0.3, tips[0].z - 0.25)], 0.2, 8), smooth=True)

def part_skis(m):
    """широкие лыжи для глубокого снега: гнутая доска с загнутым носком, цветная полоса, крепления"""
    for sx in (-1, 1):
        x = sx * 2.6
        cp = [(x, 12.6, 0.3), (x, 12.0, 0.17), (x, 9.0, 0.15), (x, 4.0, 0.15), (x, -1.0, 0.15), (x, -5.0, 0.15), (x, -8.4, 0.15),
              (x, -9.6, 0.42), (x, -10.6, 0.95), (x, -11.3, 1.5), (x, -11.8, 2.1)]
        path = smooth_path(cp, 3)
        taper = [1.0 - 0.35 * max(0.0, (-9.6 - v.y) / 2.2) ** 2 for v in (Vector(p_) for p_ in path)]
        put(m, "LightWood", sweep(path, rsec(1.9, 0.28, 0.08), taper))
        put(m, B, sweep(path[2:], [(a_, b_ + 0.16) for a_, b_ in rsec(0.5, 0.08, 0.02)], taper[2:]))
        for y in (-6.0, 0.0, 6.0, 11.5):
            put(m, F, bx(1.3, 1.0, 0.3, 0.05), (x, y, 0.44))
            put(m, F, cyl(0.2, 0.7, 8), (x, y, 0.9), smooth=True)
            put(m, "Rope", bx(1.36, 0.22, 0.34, 0.03), (x, y + 0.25, 0.46))
            for dx in (-0.48, 0.48):
                put(m, T, sphere(0.09, 6, 4), (x + dx, y - 0.25, 0.6), smooth=True)
    put(m, T, tube([(-3.4, -11.9, 2.15), (3.4, -11.9, 2.15)], 0.14, 8), smooth=True)
    for sx in (-1, 1):
        put(m, T, sphere(0.22, 8, 5), (sx * 3.4, -11.9, 2.15), smooth=True)

def part_spikes(m):
    """шипованные полозья для льда"""
    tips = []
    for sx in (-1, 1):
        x = sx * 2.6
        tips.append(runner(m, x, -9.5, 13.2))
        for i in range(13):
            put(m, T, cyl(0.15, 0.62, 5, r2=0.01), (x + sx * 0.5, -8.4 + i * 1.7, 0.42), (0, sx * 2.214, 0))
        # тормозные когти сзади
        put(m, F, bx(0.5, 0.5, 1.2, 0.05), (x, 12.6, 1.1))
        bar(m, F, (x, 12.6, 1.6), (x, 14.8, 1.4), 0.3, 0.3, 0.05)
        bar(m, M, (x, 14.7, 1.5), (x, 15.3, 0.3), 0.9, 0.22, 0.04)
        for dx in (-0.3, 0, 0.3):
            put(m, M, cyl(0.12, 0.45, 5, r2=0.01), (x + dx, 15.34, 0.26), (math.pi + 0.35, 0, 0))
    put(m, T, tube([(-2.6, -11.7, 3.6), (2.6, -11.7, 3.6)], 0.2, 8), smooth=True)

def part_hover(m):
    """воздушная подушка: надувная юбка вокруг саней"""
    def outline(hw, y0, y1, r):
        pts = []
        for cx, cy, a0 in ((hw - r, y1 - r, 0), (-(hw - r), y1 - r, math.pi / 2), (-(hw - r), y0 + r, math.pi), (hw - r, y0 + r, 1.5 * math.pi)):
            for i in range(5):
                a = a0 + i * math.pi / 8
                pts.append((cx + math.cos(a) * r, -(cy + math.sin(a) * r)))
        return pts
    put(m, "Tire", prism(outline(3.7, -9.8, 14.6, 1.7), 1.1), (0, 0, 0.62), (math.pi / 2, 0, 0))
    put(m, T, prism(outline(3.78, -9.88, 14.68, 1.75), 0.22), (0, 0, 1.0), (math.pi / 2, 0, 0))
    put(m, T, prism(outline(3.76, -9.86, 14.66, 1.74), 0.14), (0, 0, 0.35), (math.pi / 2, 0, 0))
    for sx in (-1, 1):
        for y in (-6.0, 2.0, 10.0):
            put(m, F, cyl(0.26, 0.4, 8), (sx * 3.35, y, 1.3))
            put(m, L, cyl(0.18, 0.44, 8), (sx * 3.35, y, 1.3))

# ---------------------------------------------------------------- построить всё
TYPES = {
    "Sleigh":  (sleigh,  (6.9, 26.5, 6.3), "Обычные сани, 4 места в ряд. Размеры и места сидений — как у SledTemplate."),
    "Scout":   (scout,   (4.3, 13.9, 4.9), "Лёгкие быстрые сани, 2 места в ряд, без багажника. Сиденья: (0, 0.5, -1.3) и (0, 0.5, 2.0) от Base."),
    "Hauler":  (hauler,  (7.3, 28.8, 5.5), "Длинные грузовые сани: 2 ряда по 2 места (x = ±1.7; z = -5.9 и -2.3), водитель слева спереди, кузов 6 x 14."),
    "Breaker": (breaker, (7.7, 27.6, 5.9), "Тяжёлые сани-ледокол с отвалом и бронированными бортами, 4 места в ряд — как у Sleigh."),
}
EXTRA_TYPES = ()            # ("Scout", "Hauler", "Breaker") — включить, если понадобятся отдельные типы саней
for tname, (fn, size, note) in TYPES.items():
    if tname != "Sleigh" and tname not in EXTRA_TYPES:
        continue
    for sk in SKINS:
        setskin(sk)
        m = tname + sk
        fn(m)
        TARGET[m] = size
        NOTES[m] = f"{note} Скин {sk}: {DECOR[sk]}. Меши = роли скина (Body, Trim, Metal, Frame, Seat, Lamp); центр Base = (0, 0, 1.6), перёд -Y."
setskin("Classic")
sleigh("SleighBroken", broken=True)
TARGET["SleighBroken"] = (14.3, 28.0, 5.0)
NOTES["SleighBroken"] = "Обычные сани при 0 HP: сломан левый полоз, сорван борт, треснули капот и спинка."

# запчасти: имя -> (функция, размер, слот, что даёт)
PARTS = {
    "PartPlow":      (part_plow,      (7.2, 5.6, 3.9),  "перёд",    "Отвал: завалы и сугробы ломаются с меньшим уроном."),
    "PartWolfGuard": (part_wolfguard, (7.3, 13.9, 2.4), "борта",    "Решётка с шипами: волки не стаскивают пассажиров и груз."),
    "PartCanopy":    (part_canopy,    (6.6, 14.0, 5.7), "верх",     "Тент: метель морозит медленнее."),
    "PartLanterns":  (part_lanterns,  (7.8, 17.6, 3.8), "свет",     "Фонари: видно дальше ночью и в метель. В каждый _Lamp — SpotLight."),
    "PartStove":     (part_stove,     (3.2, 3.2, 8.5),  "корма",    "Печка: греет пассажиров в дороге, ест дрова."),
    "PartTrailer":   (part_trailer,   (5.8, 12.6, 3.6), "сцепка",   "Прицеп: вдвое больше места под груз. В игре — отдельная сборка на шарнире."),
    "PartSail":      (part_sail,      (5.8, 7.2, 9.4),  "двигатель", "Парус: разгон по ветру на открытых участках и льду."),
    "PartEngine":    (part_engine,    (6.0, 4.4, 6.0),  "двигатель", "Мотор с винтом: ускорение, пока есть топливо."),
    "PartTracks":    (part_tracks,    (8.8, 21.5, 2.0), "полозья",  "Гусеницы: едут по глубокому снегу и бездорожью. Ставятся вместо полозьев (меш <Сани>_…Metal скрыть)."),
    "PartReindeer":  (part_reindeer,  (5.2, 19.8, 3.4), "двигатель", "Оленья упряжка: тянет в гору и по глубокому снегу. Олени — модель Deer, 2 штуки в хомуты. Крепится к перекладине полозьев."),
    "PartBoiler":    (part_boiler,    (4.4, 8.5, 7.9),  "двигатель", "Паровой котёл: топится дровами, сильная тяга, заодно греет. Дым — ParticleEmitter на трубу."),
    "PartEMotor":    (part_emotor,    (5.0, 8.0, 4.8),  "двигатель", "Электромотор: тихий, заряжается на спуске. Полоски _Lamp показывают заряд."),
    "PartRockets":   (part_rockets,   (4.7, 5.0, 3.0),  "двигатель", "Три ракеты-фейерверка: один огромный рывок на каждую."),
    "PartRunnersSteel": (part_runners_steel, (6.3, 27.0, 4.7), "полозья", "Стальные полозья: скорость выше. Ставятся вместо штатных (меш …Metal саней скрыть)."),
    "PartSkis":      (part_skis,      (7.1, 24.5, 2.3), "полозья",  "Широкие лыжи: не вязнут в глубоком снегу. Вместо штатных полозьев."),
    "PartSpikes":    (part_spikes,    (6.4, 27.4, 4.3), "полозья",  "Шипованные полозья с тормозными когтями: сцепление на льду. Вместо штатных полозьев."),
    "PartHover":     (part_hover,     (7.6, 24.6, 1.5), "полозья",  "Воздушная подушка: скользит над трещинами и тонким льдом. Вместо штатных полозьев."),
}
# запчасти строятся гладкими примитивами (много сегментов, скруглённые рёбра), сани — своими
import smooth_kit
_plain = {}
def smooth_on(on):
    for n_ in ("box", "bx", "cyl", "sphere", "torus", "ico", "tube", "prism"):
        _plain.setdefault(n_, globals()[n_])
        globals()[n_] = getattr(smooth_kit, n_) if on else _plain[n_]
    smooth_kit.kit.SMOOTH_ANGLE = 40
smooth_on(True)
for name, (fn, size, slot, note) in PARTS.items():
    fn(name)
    TARGET[name] = size
    NOTES[name] = f"Запчасть саней, слот «{slot}». {note} Стоит в системе координат саней: приварить к Base без сдвига."
# два примера сборки — только для просмотра, в игру не импортировать
smooth_on(False); sleigh("SleighKitA")
for f_ in (part_plow, part_wolfguard, part_canopy, part_stove, part_trailer, part_sail):
    smooth_on(True); f_("SleighKitA")
TARGET["SleighKitA"] = (7.3, 40.4, 11.0)
NOTES["SleighKitA"] = "Пример сборки (только для просмотра): сани + отвал, решётка от волков, тент, печка, прицеп, парус."
smooth_on(False); sleigh("SleighKitB", runners=False)
for f_ in (part_tracks, part_engine, part_lanterns):
    smooth_on(True); f_("SleighKitB")
TARGET["SleighKitB"] = (8.8, 23.5, 7.9)
NOTES["SleighKitB"] = "Пример сборки (только для просмотра): сани на гусеницах + мотор с винтом и фонари."
for kit, fns, txt in (("SleighKitC", (part_skis, part_boiler), "сани на широких лыжах с паровым котлом"),
                      ("SleighKitD", (part_hover, part_rockets), "сани на воздушной подушке с ракетами"),
                      ("SleighKitE", (part_spikes, part_emotor, part_reindeer), "сани на шипах с электромотором и оленьей упряжкой (в игре двигатель один)")):
    smooth_on(False); sleigh(kit, runners=False)
    for f_ in fns:
        smooth_on(True); f_(kit)
    NOTES[kit] = f"Пример сборки (только для просмотра): {txt}."
    TARGET[kit] = {"SleighKitC": (7.1, 28.0, 7.8), "SleighKitD": (7.6, 24.6, 5.5), "SleighKitE": (6.4, 42.0, 5.5)}[kit]

os.makedirs(OUT, exist_ok=True)
json.dump({"types": {k: {"size": v[1], "note": v[2]} for k, v in TYPES.items()},
           "parts": {k: {"size": v[1], "slot": v[2], "note": v[3]} for k, v in PARTS.items()},
           "skins": {k: {"Body": v[0], "Trim": v[1], "Metal": v[2], "Seat": v[3], "Lamp": v[4], "BodyMaterial": v[5], "Price": v[6], "decor": DECOR[k]}
                     for k, v in SKINS.items()}},
          open(os.path.join(OUT, "skins.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
finish("Sled", "Sled.blend")
