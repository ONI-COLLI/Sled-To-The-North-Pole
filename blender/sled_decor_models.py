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
setskin("Classic")
PALETTE["Leather"] = ((122, 74, 44), "Leather")
PALETTE["Pink"] = ((246, 140, 180), "SmoothPlastic")

def W(x, a, h):
    return Vector((x, a, h))

def path(m, mat, pts, w, t, bevel=0.05):
    """брус по точкам (x, вдоль, высота)"""
    for p, q in zip(pts, pts[1:]):
        bar(m, mat, p, q, w, t, bevel, ext=min(w, t) * 0.7)

def tubes(m, mats, pts, r, n=8):
    """труба по точкам, отрезки по очереди из mats (полоски)"""
    for i, (p, q) in enumerate(zip(pts, pts[1:])):
        d = (Vector(q) - Vector(p)).normalized() * r * 0.6
        put(m, mats[i % len(mats)], tube([Vector(p) - d * (i > 0), Vector(q) + d * (i < len(pts) - 2)], r, n), smooth=True)

def star(r, depth, k=0.45, n=5):
    prof = []
    for i in range(n * 2):
        a = math.pi / 2 + i * math.pi / n
        rr = r if i % 2 == 0 else r * k
        prof.append((math.cos(a) * rr, math.sin(a) * rr))
    return prism(prof, depth)

def bell(m, mat, p, s=1.0, down=True):
    """колокольчик: юбка, купол, язычок; p — верх"""
    p = Vector(p)
    put(m, mat, cyl(0.5 * s, 0.75 * s, 12, r2=0.26 * s), p - Vector((0, 0, 0.5 * s)), smooth=True)
    put(m, mat, sphere(0.27 * s, 10, 6), p - Vector((0, 0, 0.14 * s)), smooth=True)
    put(m, mat, torus(0.47 * s, 0.06 * s, 12, 4), p - Vector((0, 0, 0.87 * s)))
    put(m, mat, sphere(0.13 * s, 8, 5), p - Vector((0, 0, 0.95 * s)), smooth=True)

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
        path(m, M, [W(x, a, h) for a, h in tail[::-1]] + [W(x, -9.5 + 0.01, 0.3)][:0], 0.55, 0.45)
        put(m, M, bx(0.55, 22.7, 0.45, 0.1), W(x, 1.85, 0.25))
        path(m, M, [W(x, a, h) for a, h in neck], 0.55, 0.42)
        put(m, T, sphere(0.3, 10, 6), W(x, 13.75, 2.05), smooth=True)
reg("RunSwan", "Runners", "Swan Neck", "Тонкие полозья с высокой шеей спереди и завитком сзади.", (5.8, 27.8, 4.3))

def run_twin(m):
    for sx in (-1, 1):
        for off in (-0.45, 0.45):
            x = sx * 2.6 + off
            pts = [W(x if i < 3 else sx * 2.6 + off * (1 - (i - 2) / 4), a, h) for i, (a, h) in enumerate(CURL)]
            put(m, M, bx(0.32, 22.7, 0.5, 0.06), W(x, 1.85, 0.25))
            path(m, M, pts, 0.32, 0.4)
            path(m, M, [W(x, a, h) for a, h in TAIL], 0.32, 0.5)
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
        put(m, "LightWood", bx(1.5, 22.5, 0.2, 0.06), W(x, 1.5, 0.1))
        path(m, "LightWood", [W(x, -9.7, 0.1), W(x, -11.0, 0.35), W(x, -12.0, 0.95), W(x, -12.4, 1.5)], 1.5, 0.2, 0.06)
        path(m, "LightWood", [W(x, 12.7, 0.1), W(x, 13.8, 0.35)], 1.5, 0.2, 0.06)
        put(m, "Red", bx(0.3, 22.0, 0.04), W(x, 1.5, 0.21))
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
        put(m, "Ice", bx(0.8, 22.7, 0.6, 0.1), W(x, 1.85, 0.3))
        path(m, "Ice", [W(x, a, h) for a, h in CURL], 0.8, 0.5)
        path(m, "Ice", [W(x, a, h) for a, h in TAIL], 0.8, 0.6)
        for i, a in enumerate((-8.0, -5.0, -2.0, 1.0, 4.0, 7.0, 10.0, 12.6)):
            ln = 0.6 + 0.35 * ((i * 7) % 3)
            put(m, "Ice", cyl(0.17, ln, 5, r2=0.01), W(x + sx * (0.45 + ln * 0.3), a, 0.35 + ln * 0.3), (0, sx * 0.95, 0))
        put(m, "Crystal", ico(0.32, 1, (1, 1, 1.6)), W(x, -11.1, 4.2))
reg("RunFrost", "Runners", "Frost Blades", "Ледяные полозья с кристаллами, торчащими наружу.", (7.4, 25.5, 4.7))

def run_royal(m):
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, "Gold", bx(0.8, 22.7, 0.55, 0.12), W(x, 1.85, 0.28))
        path(m, "Gold", [W(x, a, h) for a, h in CURL], 0.8, 0.5)
        path(m, "Gold", [W(x, a, h) for a, h in TAIL] + [W(x, 14.4, 1.3), W(x, 14.0, 1.7)], 0.8, 0.5)
        for a in (-6.5, -1.0, 4.5, 10.0):
            put(m, "Gold", torus(0.32, 0.07, 12, 4), W(x + sx * 0.42, a, 0.3), (0, math.pi / 2, 0))
            put(m, "BulbRed", sphere(0.14, 8, 5), W(x + sx * 0.45, a, 0.3), smooth=True)
        put(m, "Gold", sphere(0.28, 10, 6), W(x, 13.9, 1.75), smooth=True)
reg("RunRoyal", "Runners", "Royal Gold", "Золотые полозья с завитками и рубинами по бокам.", (6.3, 26.0, 4.0))

def run_truss(m):
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, M, bx(0.5, 22.7, 0.25, 0.05), W(x, 1.85, 0.12))
        put(m, M, bx(0.35, 20.0, 0.2, 0.04), W(x, 1.5, 0.62))
        for i in range(11):
            a0 = -8.5 + i * 2.0
            bar(m, F, W(x, a0, 0.2), W(x, a0 + 1.0, 0.6), 0.22, 0.18, 0.03)
            bar(m, F, W(x, a0 + 1.0, 0.6), W(x, a0 + 2.0, 0.2), 0.22, 0.18, 0.03)
        path(m, M, [W(x, a, h) for a, h in CURL], 0.5, 0.35)
        path(m, M, [W(x, a, h) for a, h in TAIL], 0.5, 0.35)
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
        put(m, S, sphere(1.0, 14, 8, (1.35, 1.3, 0.34)), W(0, z, 2.3), smooth=True)
        if i < 3:
            put(m, S, sphere(1.0, 14, 8, (1.35, 0.3, 0.75)), W(0, z + 1.4, 3.0), (-0.12, 0, 0), smooth=True)
            for sx in (-1, 1):
                put(m, S, cyl(0.25, 2.3, 10), W(sx * 1.32, z + 0.1, 2.55), (math.pi / 2, 0, 0), smooth=True)
            for bx_ in (-0.6, 0, 0.6):
                put(m, T, sphere(0.08, 6, 4), W(bx_, z + 1.12, 3.05), smooth=True)
    grips(m)
reg("SeatSofa", "Seats", "Plush Sofa", "Пухлые диванные подушки с валиками-подлокотниками и пуговицами.", (3.2, 13.5, 3.6))

def seat_throne(m):
    for i, z in enumerate(SEATS):
        put(m, S, bx(2.6, 2.6, 0.5, 0.15), W(0, z, 2.25))
        if i < 3:
            put(m, S, bx(2.4, 0.35, 2.3, 0.12), W(0, z + 1.42, 3.55), (-0.1, 0, 0))
            path(m, "Gold", [W(-1.3, z + 1.55, 2.3), W(-1.3, z + 1.3, 4.7), W(0, z + 1.25, 5.25), W(1.3, z + 1.3, 4.7), W(1.3, z + 1.55, 2.3)], 0.18, 0.18, 0.03)
            put(m, "Gold", sphere(0.22, 8, 5), W(0, z + 1.25, 5.45), smooth=True)
            put(m, "BulbRed", sphere(0.18, 8, 5), W(0, z + 1.18, 4.5), smooth=True)
        put(m, "Gold", bx(2.7, 0.14, 0.14, 0.03), W(0, z - 1.3, 2.5))
    grips(m, "Gold")
reg("SeatThrone", "Seats", "Royal Throne", "Высокие троны с золотой рамой и рубином на спинке.", (2.9, 13.4, 3.5))

def seat_bucket(m):
    for i, z in enumerate(SEATS):
        put(m, S, bx(2.0, 2.4, 0.35, 0.1), W(0, z, 2.18))
        for sx in (-1, 1):
            put(m, S, bx(0.4, 2.4, 0.6, 0.12), W(sx * 1.15, z, 2.4))
        put(m, T, bx(0.5, 2.42, 0.04), W(0, z, 2.36))
        if i < 3:
            put(m, S, bx(2.0, 0.35, 1.6, 0.1), W(0, z + 1.35, 3.1), (-0.15, 0, 0))
            for sx in (-1, 1):
                put(m, S, bx(0.45, 0.5, 1.7, 0.12), W(sx * 1.15, z + 1.25, 3.05), (-0.15, 0, sx * 0.3))
                put(m, S, bx(0.5, 0.35, 0.7, 0.1), W(sx * 0.55, z + 1.5, 4.25), (-0.15, 0, 0))
            put(m, T, bx(0.5, 0.37, 1.62), W(0, z + 1.36, 3.1), (-0.15, 0, 0))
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
    for i, z in enumerate(SEATS):
        mat = "WolfFur" if i % 2 else "White"
        put(m, mat, lumpy(sphere(1.0, 16, 8, (1.45, 1.4, 0.32)), 0.1, 2.2, i), W(0, z, 2.3), smooth=True)
        if i < 3:
            put(m, mat, lumpy(sphere(1.0, 16, 8, (1.4, 0.32, 0.8)), 0.1, 2.2, i + 5, False), W(0, z + 1.45, 3.0), (-0.12, 0, 0), smooth=True)
    grips(m, "WolfFur")
reg("SeatFur", "Seats", "Fur Pelts", "Мягкие меховые шкуры, серые и белые через одну.", (3.2, 13.3, 1.9))

def seat_gifts(m):
    cols = ("GiftPaper", "Green", "Blue", "GiftPaper")
    for i, z in enumerate(SEATS):
        put(m, cols[i], bx(2.6, 2.6, 0.55, 0.22), W(0, z, 2.27))
        put(m, "Gold", bx(2.64, 0.3, 0.58, 0.05), W(0, z, 2.27))
        put(m, "Gold", bx(0.3, 2.64, 0.58, 0.05), W(0, z, 2.27))
        if i < 3:
            put(m, cols[i], bx(2.4, 0.4, 1.3, 0.18), W(0, z + 1.42, 2.95), (-0.12, 0, 0))
            put(m, "Gold", bx(0.3, 0.44, 1.34, 0.04), W(0, z + 1.42, 2.95), (-0.12, 0, 0))
            for sx in (-1, 1):
                put(m, "Gold", torus(0.28, 0.07, 12, 4), W(sx * 0.3, z + 1.3, 3.75), (math.pi / 2, sx * 0.5, 0))
    grips(m, "Gold")
reg("SeatGifts", "Seats", "Gift Cushions", "Подушки-подарки в обёртке с золотой лентой и бантом.", (2.9, 13.3, 2.4))

def seat_knit(m):
    for i, z in enumerate(SEATS):
        put(m, S, bx(2.6, 2.6, 0.45, 0.14), W(0, z, 2.22))
        if i < 3:
            put(m, S, bx(2.6, 0.32, 1.25, 0.1), W(0, z + 1.42, 2.9), (-0.12, 0, 0))
            for k in range(5):
                put(m, "Red" if k % 2 == 0 else "White", bx(2.7, 0.38, 0.27, 0.05), W(0, z + 1.36 + k * 0.03, 2.4 + k * 0.27), (-0.12, 0, 0))
            for k in range(4):
                put(m, "Red" if k % 2 == 0 else "White", bx(2.7, 0.3, 0.06, 0.02), W(0, z + 0.55 - k * 0.3, 2.47))
    grips(m, "Red")
reg("SeatKnit", "Seats", "Cozy Knit", "Подушки с вязаным пледом в красно-белую полоску.", (2.7, 13.4, 1.9))

def seat_saddle(m):
    for z in SEATS:
        put(m, "Leather", sphere(1.0, 14, 8, (1.0, 1.3, 0.32)), W(0, z, 2.3), smooth=True)
        put(m, "Leather", sphere(1.0, 12, 6, (0.9, 0.35, 0.45)), W(0, z + 1.0, 2.5), smooth=True)
        put(m, "Leather", cyl(0.14, 0.6, 8, r2=0.2), W(0, z - 1.1, 2.7), smooth=True)
        for sx in (-1, 1):
            put(m, "Iron", torus(0.22, 0.05, 10, 4), W(sx * 1.05, z, 1.85), (0, math.pi / 2, 0))
            put(m, "Leather", bx(0.1, 0.2, 0.5), W(sx * 1.02, z, 2.15))
    grips(m, "Leather")
reg("SeatSaddle", "Seats", "Saddles", "Кожаные сёдла с луками и стременами, без спинок.", (2.4, 13.6, 1.5))

def seat_snow(m):
    for i, z in enumerate(SEATS):
        put(m, "Snow", lumpy(sphere(1.0, 14, 8, (1.3, 1.3, 0.42)), 0.06, 2.5, i), W(0, z, 2.35), smooth=True)
        if i < 3:
            put(m, "Snow", lumpy(sphere(1.0, 14, 8, (1.25, 0.45, 0.85)), 0.06, 2.5, i + 3, False), W(0, z + 1.45, 3.1), smooth=True)
            put(m, "Coal", sphere(0.1, 6, 4), W(-0.35, z + 1.0, 3.35), smooth=True)
            put(m, "Coal", sphere(0.1, 6, 4), W(0.35, z + 1.0, 3.35), smooth=True)
            put(m, "Carrot", cyl(0.09, 0.45, 6, r2=0.01), W(0, z + 0.85, 3.15), (math.pi / 2, 0, 0))
    grips(m, "Snow")
reg("SeatSnow", "Seats", "Snow Cushions", "Сиденья-сугробы, на спинках — рожицы снеговика.", (2.7, 13.4, 2.2))

# ================================================================ фигура на носу (на перекладине между завитками)
NB = W(0, -11.7, 3.75)

def nose_star(m):
    put(m, "Gold", cyl(0.14, 0.5, 8), NB + W(0, 0, 0.25))
    put(m, "Gold", star(1.2, 0.35), NB + W(0, 0, 1.6))
    put(m, "Gold", sphere(0.2, 8, 5), NB + W(0, -0.2, 1.6), smooth=True)
reg("NoseStar", "Nose", "North Star", "Золотая звезда, смотрит вперёд.", (2.4, 0.5, 2.8))

def nose_bell(m):
    put(m, "Red", bx(0.18, 0.18, 0.5), NB + W(0, 0, -0.35))
    bell(m, "Gold", NB + W(0, 0, -0.55), 1.4)
    for sx in (-1, 1):
        put(m, "Red", torus(0.28, 0.08, 12, 4), NB + W(sx * 0.33, 0, 0.18), (math.pi / 2, sx * 0.6, 0))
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
        put(m, "Antler", tube([base, base + W(sx * 0.3, 0.1, 0.6), base + W(sx * 0.7, 0.3, 1.2), base + W(sx * 0.8, 0.5, 1.6)], 0.08, 6), smooth=True)
        put(m, "Antler", tube([base + W(sx * 0.3, 0.1, 0.6), base + W(sx * 0.05, -0.15, 1.0)], 0.06, 6), smooth=True)
        put(m, "Antler", tube([base + W(sx * 0.7, 0.3, 1.2), base + W(sx * 1.2, 0.25, 1.45)], 0.06, 6), smooth=True)
reg("NoseDeer", "Nose", "Reindeer Head", "Голова оленя с рогами и красным светящимся носом.", (2.4, 2.4, 3.5))

def nose_snowman(m):
    put(m, "Snow", sphere(0.6, 14, 8), NB + W(0, 0, 0.55), smooth=True)
    put(m, "Snow", sphere(0.45, 14, 8), NB + W(0, 0, 1.35), smooth=True)
    put(m, "Carrot", cyl(0.1, 0.6, 8, r2=0.01), NB + W(0, -0.7, 1.35), (math.pi / 2, 0, 0))
    for sx in (-1, 1):
        put(m, "Coal", sphere(0.07, 6, 4), NB + W(sx * 0.17, -0.4, 1.5), smooth=True)
    for k in (0.4, 0.65):
        put(m, "Coal", sphere(0.07, 6, 4), NB + W(0, -0.59, k + 0.1), smooth=True)
    put(m, "Coal", cyl(0.45, 0.08, 14), NB + W(0, 0, 1.72))
    put(m, "Coal", cyl(0.3, 0.5, 14), NB + W(0, 0, 2.0))
    put(m, "Red", cyl(0.31, 0.1, 14), NB + W(0, 0, 1.82))
    put(m, "Red", torus(0.4, 0.09, 14, 5), NB + W(0, 0, 1.05))
reg("NoseSnowman", "Nose", "Little Snowman", "Снеговик в цилиндре и красном шарфе.", (1.2, 1.7, 2.3))

def nose_crystal(m):
    for a in (0, math.pi / 3, -math.pi / 3):
        put(m, "Ice", ico(0.55, 1, (0.4, 0.4, 1.9)), NB + W(0, 0, 1.3), (0, a, 0))
    put(m, "Crystal", ico(0.4, 1, (1, 1, 1.3)), NB + W(0, -0.1, 1.3))
reg("NoseCrystal", "Nose", "Ice Crystal", "Ледяная снежинка-кристалл со светящимся сердцем.", (2.0, 0.9, 2.3))

def nose_bow(m):
    for sx in (-1, 1):
        put(m, "Red", torus(0.42, 0.14, 14, 6), NB + W(sx * 0.55, 0, 0.75), (math.pi / 2, sx * 0.35, 0), smooth=True)
        put(m, "Red", bx(0.28, 0.12, 1.1, 0.04), NB + W(sx * 0.3, 0, -0.2), (0, sx * 0.35, 0))
    put(m, "Red", sphere(0.25, 10, 6), NB + W(0, -0.05, 0.75), smooth=True)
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
        put(m, "Coal", sphere(0.15, 8, 5, (0.35, 1, 2.2)), NB + W(sx * 0.58, 0, 0.75), (0, sx * 0.3, 0), smooth=True)
        put(m, "Yellow", sphere(0.15, 8, 5, (1, 1.6, 0.4)), NB + W(sx * 0.2, -0.25, 0.05), smooth=True)
reg("NosePenguin", "Nose", "Penguin", "Пингвин стоит на перекладине и смотрит вперёд.", (1.3, 1.2, 2.1))

def nose_horn(m):
    put(m, "Gold", tube([NB + W(0, 0.3, 0.2), NB + W(0, 0, 0.6), NB + W(0, -0.6, 0.75), NB + W(0, -1.2, 0.8)], 0.1, 8), smooth=True)
    put(m, "Gold", cyl(0.6, 0.9, 16, r2=0.1), NB + W(0, -1.6, 0.8), (-math.pi / 2, 0, 0), smooth=True)
    put(m, "Gold", torus(0.6, 0.05, 16, 4), NB + W(0, -2.05, 0.8), (math.pi / 2, 0, 0))
    put(m, "Red", sphere(0.2, 8, 5, (1, 1, 1.4)), NB + W(0, 0.3, 0.1), smooth=True)
reg("NoseHorn", "Nose", "Brass Horn", "Золотая труба-рожок раструбом вперёд.", (1.3, 2.6, 1.4))

def nose_wreath(m):
    put(m, "Needles", torus(0.85, 0.3, 16, 6), NB + W(0, 0, 1.15), (math.pi / 2, 0, 0), smooth=True)
    for i in range(6):
        a = i * math.pi / 3 + 0.3
        put(m, "BulbRed", sphere(0.15, 8, 5), NB + W(math.cos(a) * 0.85, -0.3, 1.15 + math.sin(a) * 0.85), smooth=True)
    for sx in (-1, 1):
        put(m, "Red", torus(0.2, 0.07, 12, 4), NB + W(sx * 0.22, -0.3, 0.35), (math.pi / 2, sx * 0.4, 0))
reg("NoseWreath", "Nose", "Wreath", "Хвойный венок с красными шарами и бантом.", (2.4, 0.8, 2.4))

# ================================================================ корма (на верху задней стенки)
RB = 5.45                                              # верх задней стенки; стенка по длине 8.4..9.0

def rear_spoiler(m):
    for sx in (-1, 1):
        bar(m, B, W(sx * 2.0, 8.7, RB - 0.1), W(sx * 2.0, 9.5, RB + 1.2), 0.25, 0.5, 0.06)
        put(m, T, prism([(8.7, RB + 0.9), (10.6, RB + 1.1), (10.6, RB + 1.8), (9.1, RB + 1.6)], 0.18), W(sx * 3.3, 0, 0), (0, 0, math.pi / 2))
    put(m, B, bx(6.4, 1.8, 0.22, 0.08), W(0, 9.6, RB + 1.3), (-0.1, 0, 0))
    put(m, T, bx(6.42, 0.25, 0.24, 0.05), W(0, 10.45, RB + 1.36), (-0.1, 0, 0))
reg("RearSpoiler", "Rear", "Spoiler", "Гоночное антикрыло на двух стойках.", (6.8, 2.1, 1.9))

def rear_tree(m):
    put(m, "Wood", cyl(0.2, 0.5, 8), W(0, 8.7, RB + 0.25))
    for i, (r, h) in enumerate(((1.3, 0.6), (1.0, 1.4), (0.7, 2.1))):
        put(m, "Needles", cyl(r, 1.1, 12, r2=0.08), W(0, 8.7, RB + h + 0.4), smooth=True)
    for i, (r, h) in enumerate(((1.0, 0.9), (0.75, 1.65), (0.5, 2.35))):
        for k in range(5):
            a = k * 2 * math.pi / 5 + i
            put(m, ("BulbRed", "BulbYellow", "BulbBlue")[(k + i) % 3], sphere(0.12, 8, 5), W(math.cos(a) * r, 8.7 + math.sin(a) * r, RB + h), smooth=True)
    put(m, "Gold", star(0.38, 0.12), W(0, 8.7, RB + 3.25))
reg("RearTree", "Rear", "Christmas Tree", "Маленькая ёлка с огоньками и звездой.", (2.6, 2.6, 3.7))

def rear_gifts(m):
    boxes = ((-1.4, 1.2, 1.0, "GiftPaper"), (0.4, 1.4, 1.2, "Green"), (2.0, 1.0, 0.9, "Blue"), (-0.6, 0.9, 0.8, "Pink"), (1.1, 0.8, 0.7, "GiftPaper"))
    h0 = {0: RB, 1: RB, 2: RB, 3: RB + 1.0, 4: RB + 1.2}
    for i, (x, s, hgt, mat) in enumerate(boxes):
        z = h0[i] + hgt / 2
        rot = (0, 0, 0.2 * ((i % 3) - 1))
        put(m, mat, bx(s, s, hgt, 0.05), W(x, 8.7, z), rot)
        put(m, "Gold", bx(s + 0.04, 0.18, hgt + 0.04), W(x, 8.7, z), rot)
        put(m, "Gold", bx(0.18, s + 0.04, hgt + 0.04), W(x, 8.7, z), rot)
        put(m, "Gold", torus(0.17, 0.05, 10, 4), W(x, 8.7, z + hgt / 2 + 0.12), (math.pi / 2, 0, rot[2]))
reg("RearGifts", "Rear", "Gift Stack", "Горка подарков с золотыми лентами.", (5.0, 1.6, 2.3))

def rear_antlers(m):
    for sx in (-1, 1):
        b = W(sx * 2.4, 8.7, RB)
        put(m, "Antler", cyl(0.2, 0.3, 8), b + W(0, 0, 0.1))
        main = [b, b + W(sx * 0.3, 0.2, 0.8), b + W(sx * 0.9, 0.5, 1.6), b + W(sx * 1.2, 0.9, 2.4)]
        put(m, "Antler", tube(main, 0.13, 6), smooth=True)
        for i, (dx, dy, dz) in enumerate(((-0.4, -0.2, 0.7), (0.0, -0.3, 0.8), (0.5, 0.1, 0.6))):
            p = main[i + 1]
            put(m, "Antler", tube([p, p + W(sx * dx, dy, dz)], 0.09, 6), smooth=True)
reg("RearAntlers", "Rear", "Antlers", "Оленьи рога по углам задней стенки.", (7.2, 1.6, 3.0))

def rear_fins(m):
    for sx in (-1, 1):
        put(m, B, prism([(8.4, RB - 0.3), (9.1, RB - 0.3), (10.4, RB + 1.9), (9.6, RB + 2.0)], 0.22), W(sx * 2.85, 0, 0), (0, 0, math.pi / 2))
        put(m, T, prism([(9.6, RB + 2.0), (10.4, RB + 1.9), (10.5, RB + 2.25), (9.7, RB + 2.3)], 0.24), W(sx * 2.85, 0, 0), (0, 0, math.pi / 2))
    put(m, B, prism([(8.4, RB), (9.0, RB), (9.9, RB + 1.4), (9.4, RB + 1.45)], 0.18), W(0, 0, 0), (0, 0, math.pi / 2))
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
        put(m, "Iron", cyl(0.07, 3.2, 6), b + W(0, 0, 1.6))
        put(m, "Gold", sphere(0.12, 8, 5), b + W(0, 0, 3.25), smooth=True)
        put(m, mat, prism([(0, 0), (1.8, 0.45), (0, 0.9)], 0.05), b + W(0, 0.05, 2.15), (0, 0, math.pi / 2))
reg("RearFlags", "Rear", "Twin Pennants", "Два вымпела, красный и зелёный, развеваются назад.", (5.6, 2.0, 3.4))

def rear_canes(m):
    for sx in (-1, 1):
        pts = [W(sx * 1.2, 8.7, RB), W(-sx * 0.4, 8.7, RB + 2.0), W(-sx * 0.55, 8.7, RB + 2.35), W(-sx * 0.85, 8.7, RB + 2.5), W(-sx * 1.15, 8.7, RB + 2.3)]
        segs = []
        for p, q in zip(pts, pts[1:]):
            n = max(1, int((q - p).length / 0.35))
            segs += [p.lerp(q, k / n) for k in range(n)]
        segs.append(pts[-1])
        tubes(m, ("White", "Red"), segs, 0.17, 8)
    put(m, "Green", sphere(0.28, 10, 6), W(0, 8.55, RB + 1.0), smooth=True)
    for sx in (-1, 1):
        put(m, "Green", torus(0.25, 0.08, 12, 4), W(sx * 0.32, 8.55, RB + 1.05), (math.pi / 2, sx * 0.5, 0))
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
            put(m, bulbs[i % 4], cyl(0.1, 0.3, 8, r2=0.05), p - W(0, 0, 0.17), smooth=True)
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
        for i, (ang, ln) in enumerate(((0.15, 3.6), (0.45, 3.3), (0.75, 2.9), (1.05, 2.4), (1.35, 1.8))):
            put(m, "White", sphere(1.0, 12, 6, (0.07, ln / 2, 0.32)), W(sx * (XO + 0.12 + i * 0.03), 0.4 + ln / 2 * math.cos(ang), 2.9 + ln / 2 * math.sin(ang)), (-ang, 0, 0), smooth=True)
        put(m, "Gold", sphere(0.2, 8, 5, (0.5, 1, 1)), W(sx * (XO + 0.1), 0.35, 2.85), smooth=True)
reg("SideWings", "Sides", "Angel Wings", "Белые крылья из перьев на бортах.", (6.8, 4.0, 3.2))

def side_flames(m):
    outer = [(-6.7, 2.1), (-6.7, 3.3), (-5.0, 3.2), (-3.6, 3.4), (-2.6, 2.95), (-1.0, 3.15), (0.2, 2.75), (-1.4, 2.55), (0.8, 2.3), (-2.5, 2.15)]
    inner = [(-6.6, 2.3), (-6.6, 3.1), (-5.0, 2.95), (-3.8, 3.1), (-3.0, 2.75), (-1.6, 2.85), (-2.6, 2.55), (-1.2, 2.4), (-3.6, 2.3)]
    for sx in (-1, 1):
        for prof, mat, d in ((outer, "Red", 0.0), (inner, "Yellow", 0.03)):
            # в плоскости борта: x профиля -> вдоль, z -> высота
            put(m, mat, prism(prof, 0.04), W(sx * (XO + 0.02 + d), 0, 0), (0, 0, math.pi / 2))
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
        put(m, "Ice", bx(0.3, 15.4, 0.18, 0.05), W(sx * (XO + 0.08), 1.0, 3.3))
        for i in range(17):
            a = -6.5 + i * 0.95
            ln = 0.45 + 0.45 * ((i * 5) % 3) / 2
            put(m, "Ice", cyl(0.11, ln, 5, r2=0.01), W(sx * (XO + 0.12), a, 3.22 - ln / 2), (math.pi, 0, 0))
reg("SideIcicles", "Sides", "Icicles", "Сосульки свисают с верха бортов.", (6.5, 15.4, 1.4))

def side_garland(m):
    for sx in (-1, 1):
        x = sx * (XO + 0.15)
        hooks = [-6.5 + i * 3.75 for i in range(5)]
        for a0, a1 in zip(hooks, hooks[1:]):
            pts = [W(x, a0 + (a1 - a0) * k / 8, 3.25 - 0.55 * math.sin(math.pi * k / 8)) for k in range(9)]
            put(m, "Needles", tube(pts, 0.17, 6), smooth=True)
            put(m, "BulbRed", sphere(0.17, 8, 5), W(x, (a0 + a1) / 2, 2.55), smooth=True)
        for a in hooks:
            put(m, "Gold", sphere(0.14, 8, 5), W(x, a, 3.3), smooth=True)
reg("SideGarland", "Sides", "Pine Garland", "Хвойная гирлянда провисает волнами, с красными шарами.", (6.8, 15.4, 1.1))

def side_gold(m):
    for sx in (-1, 1):
        for h in (2.15, 3.05):
            for i in range(16):
                put(m, "Gold", sphere(0.07, 6, 4), W(sx * (XO + 0.02), -6.4 + i * 0.98, h), smooth=True)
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
    """полотнище в плоскости борта, от шеста назад; клетки (cols x rows) по очереди из mats"""
    for i in range(cols):
        for j in range(rows):
            mat = mats[(i + j) % len(mats)]
            put(m, mat, bx(0.05, w / cols, hgt / rows), top + W(0, 0.1 + (i + 0.5) * w / cols, -0.15 - (j + 0.5) * hgt / rows))

def top_snowflag(m):
    t = pole(m)
    flag_cloth(m, t, 1, 1, ("Blue",))
    c = t + W(-0.04, 1.2, -0.85)
    for k in range(3):
        ang = k * math.pi / 3
        d = W(0, math.cos(ang), math.sin(ang)) * 0.5
        bar(m, "White", c - d, c + d, 0.06, 0.08, 0.01)
reg("TopSnowFlag", "Topper", "Snowflake Flag", "Синий флаг со снежинкой на шесте.", (0.4, 2.5, 6.3))

def top_checker(m):
    t = pole(m)
    flag_cloth(m, t, 5, 3, ("White", "Coal"))
reg("TopChecker", "Topper", "Checkered Flag", "Клетчатый финишный флаг.", (0.4, 2.5, 6.3))

def top_candyflag(m):
    t = pole(m, mat="White")
    for j in range(5):
        put(m, "Red" if j % 2 == 0 else "White", bx(0.05, 2.2, 0.28), t + W(0, 1.2, -0.29 - j * 0.28))
reg("TopCandyFlag", "Topper", "Candy Flag", "Флаг в красно-белую полоску на белом шесте.", (0.4, 2.5, 6.3))

def top_balloon(m):
    put(m, "Iron", cyl(0.16, 0.25, 8), PB + W(0, 0, 0.12))
    put(m, "White", tube([PB + W(0, 0, 0.2), PB + W(0.1, 0.3, 2.5), PB + W(-0.1, 0.6, 5.0), PB + W(0, 0.7, 6.4)], 0.025, 4), smooth=True)
    put(m, "BulbRed", sphere(1.0, 16, 10, (1, 1, 1.15)), PB + W(0, 0.7, 7.45), smooth=True)
    put(m, "BulbRed", cyl(0.12, 0.2, 8, r2=0.02), PB + W(0, 0.7, 6.3), (math.pi, 0, 0))
reg("TopBalloon", "Topper", "Red Balloon", "Красный светящийся шарик на нитке.", (2.0, 2.3, 8.7))

def top_star(m):
    t = pole(m, 5.5)
    put(m, "Gold", star(0.8, 0.2), t + W(0, 0, 0.75))
    put(m, "Window", sphere(0.2, 8, 5), t + W(0, -0.12, 0.75), smooth=True)
reg("TopStar", "Topper", "Star Pole", "Золотая звезда на шесте, светится посередине.", (1.6, 0.4, 7.2))

def top_windsock(m):
    t = pole(m, 5.5)
    put(m, "Iron", torus(0.4, 0.04, 12, 4), t + W(0, 0.15, -0.4), (math.pi / 2, 0, 0))
    for k in range(4):
        r0, r1 = 0.4 - k * 0.07, 0.4 - (k + 1) * 0.07
        put(m, "Red" if k % 2 == 0 else "White", cyl(r0, 0.6, 12, r2=r1), t + W(0, 0.45 + k * 0.6, -0.4 - k * 0.08), (-math.pi / 2 + 0.13, 0, 0), smooth=True)
reg("TopWindsock", "Topper", "Windsock", "Полосатый конус-ветроуказатель.", (0.9, 3.0, 6.0))

def top_pennants(m):
    cols = ("Red", "Yellow", "Green", "Blue", "White")
    for sx in (-1, 1):
        put(m, "Iron", cyl(0.07, 4.0, 6), W(sx * 2.85, 7.9, 3.42 + 2.0))
    pts = [W(-2.85 + 5.7 * k / 10, 7.9, 7.3 - 0.6 * math.sin(math.pi * k / 10)) for k in range(11)]
    put(m, "Rope", tube(pts, 0.03, 4), smooth=True)
    for k in range(1, 10):
        p = pts[k]
        put(m, cols[k % 5], prism([(-0.25, 0), (0.25, 0), (0, -0.6)], 0.04), p, (0, 0, 0))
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
