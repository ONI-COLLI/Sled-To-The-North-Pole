# Новая еда, питьё и оружие. Запуск: blender --background --python supply_models.py -- Models\Supply [render]
# 1 единица = 1 stud, низ на z = 0, стволы в -Y. Правила стиля: handoff/MODEL_STYLE.md
# (явное число сегментов у всего круглого, фаски, детали утоплены в корпус, 1 цвет + акцент + металл/дерево).
# Консервы: одна банка, этикетка — отдельный меш Label с развёрткой 0..1 под картинки blender/can_labels.py.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
import smooth_kit as sk
kit.SMOOTH_ANGLE = 50
PI2 = math.pi / 2
AL = (-PI2, 0, 0)  # lathe и cyl: ось Z повёрнута в +Y

PALETTE["Cream"] = ((250, 236, 200), "SmoothPlastic")
PALETTE["GunMetal"] = ((62, 67, 76), "Metal")
PALETTE["Leather"] = ((122, 74, 44), "Leather")
PALETTE["Enamel"] = ((238, 240, 242), "SmoothPlastic")
PALETTE["EnamelBlue"] = ((44, 86, 152), "SmoothPlastic")
PALETTE["Coffee"] = ((84, 50, 30), "SmoothPlastic")
PALETTE["Crust"] = ((200, 128, 58), "SmoothPlastic")
PALETTE["Crumb"] = ((246, 222, 168), "SmoothPlastic")
PALETTE["Sausage"] = ((168, 70, 50), "SmoothPlastic")
PALETTE["Apple"] = ((204, 38, 44), "SmoothPlastic")
PALETTE["Leaf"] = ((76, 150, 62), "SmoothPlastic")
PALETTE["Honey"] = ((236, 156, 34), "SmoothPlastic")
PALETTE["Wrapper"] = ((44, 116, 196), "SmoothPlastic")
PALETTE["Olive"] = ((92, 106, 70), "SmoothPlastic")
PALETTE["Polymer"] = ((46, 48, 54), "SmoothPlastic")
PALETTE["FlareOrange"] = ((236, 108, 34), "SmoothPlastic")
PALETTE["Choc"] = ((74, 42, 26), "SmoothPlastic")
LABELS = ("Stew", "Fish", "Peas", "Peach")
for _n in LABELS:
    PALETTE["Label" + _n] = ((255, 255, 255), "SmoothPlastic")
    TEXMAP["Label" + _n] = ("T_Label" + _n, 1)
    kit.KEEP_UV.add("Label" + _n)

def ring(r, z0, z1, n=24):
    """открытая полоса-кольцо (ободок)"""
    return sk.lathe([(r, z0), (r, z1)], n, caps=False)

def label_band(r, z0, z1, n=32):
    """полоса этикетки: u — угол 0..1, v — высота 0..1"""
    bm = bmesh.new(); uv = bm.loops.layers.uv.verify()
    lo = [bm.verts.new((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), z0)) for k in range(n)]
    hi = [bm.verts.new((v.co.x, v.co.y, z1)) for v in lo]
    for k in range(n):
        k2 = (k + 1) % n
        f = bm.faces.new((lo[k], lo[k2], hi[k2], hi[k]))
        for l, c in zip(f.loops, ((k / n, 0), ((k + 1) / n, 0), ((k + 1) / n, 1), (k / n, 1))): l[uv].uv = c
    return bm

def along_y(y0, z):
    """тело вращения sk.lathe(профиль) кладётся вдоль Y: профиль от y0 в сторону +Y"""
    return (0, y0, z), AL

# ================================================================ еда и питьё
def coffee():
    m = "Coffee"
    R = 0.38
    put(m, "Enamel", sk.lathe([(0.0, 0.0), (R - 0.04, 0.0), (R, 0.04), (R, 0.8), (R - 0.035, 0.8), (R - 0.035, 0.12), (0.0, 0.12)], 28), smooth=True)
    put(m, "EnamelBlue", sk.lathe([(R - 0.005, 0.74), (R + 0.02, 0.76), (R + 0.025, 0.82), (R - 0.04, 0.84), (R - 0.045, 0.79)], 28, caps=False), smooth=True)  # синий завёрнутый край
    put(m, "EnamelBlue", sk.lathe([(R - 0.04, 0.0), (R + 0.012, 0.01), (R + 0.012, 0.07), (R - 0.01, 0.08)], 28, caps=False), smooth=True)  # донце
    put(m, "Coffee", sk.lathe([(0.0, 0.62), (R - 0.03, 0.62), (R - 0.03, 0.75), (0.0, 0.75)], 28), smooth=True)
    handle = sk.smooth_pts([(R - 0.02, 0, 0.66), (R + 0.2, 0, 0.64), (R + 0.26, 0, 0.44), (R + 0.18, 0, 0.26), (R - 0.02, 0, 0.22)])
    put(m, "Enamel", sk.sweep_round(handle, sk.rsec(0.08, 0.13)), smooth=True)
    TARGET[m] = (1.05, 0.8, 0.86)
    NOTES[m] = "Эмалированная кружка горячего кофе."

def bread():
    m = "Bread"
    rx, ry, rz, cz = 0.56, 0.98, 0.4, 0.16
    loaf = sphere(1.0, 28, 16)
    for v in loaf.verts:
        x, y, z = v.co
        z = z if z > 0 else z * 0.4
        v.co = (x * rx, y * ry, z * rz)
    put(m, "Crust", loaf, (0, 0, cz), smooth=True)
    surf = lambda x, y: cz + rz * math.sqrt(max(0.0, 1 - (x / rx) ** 2 - (y / ry) ** 2))
    for k in range(4):                                                                                    # надрезы — светлый мякиш в бороздке
        y0 = -0.56 + k * 0.37
        pts = []
        for j in range(7):
            t = j / 6 - 0.5
            x, y = t * 0.62, y0 + t * 0.32
            pts.append((x, y, surf(x, y) - 0.025))
        put(m, "Crumb", sk.sweep_round(pts, sk.rsec(0.11, 0.06), [0.5, 0.85, 1, 1, 1, 0.85, 0.5]), smooth=True)
    TARGET[m] = (1.12, 1.96, 0.58)
    NOTES[m] = "Буханка хлеба с надрезами."

def can(label):
    m = "Can" + label
    R, H = 0.42, 0.66
    put(m, "Steel", sk.lathe([(0.0, 0.03), (R - 0.03, 0.03), (R - 0.03, 0.0), (R + 0.02, 0.01), (R + 0.02, 0.07), (R, 0.09), (R, H - 0.09), (R + 0.02, H - 0.07),
                               (R + 0.02, H - 0.01), (R - 0.03, H), (R - 0.04, H - 0.035), (R - 0.1, H - 0.035), (0.0, H - 0.03)], 28), smooth=True)
    put(m, "Label" + label, label_band(R + 0.008, 0.1, H - 0.1), smooth=True)
    put(m, "Steel", torus(0.075, 0.018, 16, 6), (0.16, 0, H - 0.02), smooth=True)                         # кольцо-открывашка
    put(m, "Steel", box(0.1, 0.06, 0.02, 0.005), (0.08, 0, H - 0.025))
    TARGET[m] = (0.9, 0.9, H + 0.03)
    NOTES[m] = f"Консервы ({label}): общая банка, этикетка Label — картинка T_Label{label}."

def sausages():
    m = "Sausages"
    links = [(-0.66, 0.0), (0.0, 0.06), (0.66, 0.0)]
    sec = [(0.16 * math.cos(2 * math.pi * k / 16), 0.16 * math.sin(2 * math.pi * k / 16)) for k in range(16)]
    for i, (x, y) in enumerate(links):
        a = (i - 1) * 0.18
        N = 11
        pts = [(x + t * 0.31 * math.cos(a), y + t * 0.31 * math.sin(a) + 0.04 * t * t, 0.17) for t in (-1 + 2 * j / (N - 1) for j in range(N))]
        sc = [0.55 + 0.45 * math.sin(math.pi * (0.08 + 0.84 * j / (N - 1))) ** 0.5 for j in range(N)]
        put(m, "Sausage", sk.sweep_round(pts, sec, sc), smooth=True)
    for x in (-0.33, 0.33):                                                                               # перетяжки
        put(m, "Rope", torus(0.07, 0.03, 16, 6), (x, 0.04, 0.17), (0, PI2, 0), smooth=True)
    put(m, "Rope", tube(sk.smooth_pts([(-0.98, 0.04, 0.17), (-1.1, 0.1, 0.24), (-1.16, 0.2, 0.18)]), 0.03, 8), smooth=True)
    TARGET[m] = (2.4, 0.5, 0.36)
    NOTES[m] = "Связка из трёх колбасок."

def apple():
    m = "Apple"
    R = 0.34
    a = sphere(R, 28, 18)
    for v in a.verts:
        x, y, z = v.co
        rr = math.hypot(x, y) / R
        z *= 0.92
        if z > 0: z -= 0.22 * R * (1 - rr) ** 2                                                           # ямка у черешка
        else: z += 0.1 * R * (1 - rr) ** 2
        k = 1 + 0.06 * (z / R)                                                                            # чуть шире к верху
        v.co = (x * k, y * k, z)
    put(m, "Apple", a, (0, 0, R * 0.92), smooth=True)
    top = R * 0.92 + R * 0.92 - 0.22 * R
    put(m, "DarkWood", tube([(0, 0, top - 0.04), (0.02, 0.0, top + 0.08), (0.06, 0.0, top + 0.14)], 0.028, 8), smooth=True)
    def leaf(u, v):
        w = 0.1 * math.sin(math.pi * u) ** 0.8
        return (0.04 + u * 0.3, (v - 0.5) * 2 * w, top + 0.06 + 0.08 * math.sin(math.pi * u * 0.8) - 0.04 * ((v - 0.5) * 2) ** 2)
    put(m, "Leaf", sk.sheet(8, 2, leaf, 0.02), smooth=True)
    TARGET[m] = (0.75, 0.72, 0.8)
    NOTES[m] = "Яблоко."

def honey_jar():
    m = "Honey"
    put(m, "Honey", sk.lathe([(0.0, 0.0), (0.3, 0.0), (0.36, 0.05), (0.39, 0.2), (0.39, 0.5), (0.34, 0.66), (0.27, 0.7), (0.27, 0.78)], 28), smooth=True)
    put(m, "Cream", ring(0.392, 0.2, 0.46, 28), smooth=True)                                               # этикетка
    for x, z in ((-0.09, 0.36), (0.09, 0.36), (0.0, 0.3)):                                                # соты на этикетке
        put(m, "Honey", cyl(0.05, 0.03, 6), (x, -math.sqrt(0.392 ** 2 - x * x) - 0.004, z), (PI2, 0, 0))
    cloth = sk.lathe([(0.0, 0.88), (0.24, 0.86), (0.33, 0.8), (0.38, 0.72), (0.4, 0.62), (0.38, 0.6)], 28)
    for v in cloth.verts:                                                                                 # волнистый край ткани
        r = math.hypot(v.co.x, v.co.y)
        if r > 0.37: v.co.z += 0.03 * math.sin(8 * math.atan2(v.co.y, v.co.x))
    put(m, "Canvas", cloth, smooth=True)
    put(m, "Rope", torus(0.29, 0.025, 28, 6), (0, 0, 0.74), smooth=True)
    put(m, "Honey", sk.sweep_round([(0.2, -0.27, 0.7), (0.24, -0.32, 0.6), (0.25, -0.33, 0.5)], sk.rsec(0.06, 0.06), [1, 1, 0.8]), smooth=True)  # капля мёда
    TARGET[m] = (0.82, 0.82, 0.92)
    NOTES[m] = "Банка мёда под тканью."

def energy_bar():
    m = "EnergyBar"
    put(m, "Wrapper", sk.cushion(0.5, 1.1, 0.2, 0.3), (0, 0.12, 0.1), smooth=True)
    put(m, "Yellow", sk.cushion(0.51, 0.26, 0.205, 0.3), (0, 0.18, 0.1), smooth=True)
    put(m, "Wrapper", box(0.56, 0.12, 0.05, 0.015), (0, 0.7, 0.1))                                        # запаянный край
    for k in range(5):
        put(m, "Wrapper", box(0.02, 0.12, 0.06), (-0.22 + k * 0.11, 0.7, 0.1))
    put(m, "Wrapper", sk.sheet(5, 1, lambda u, v: ((u - 0.5) * 0.52, -0.42 - 0.06 * v - 0.03 * (round(u * 5) % 2) * v, 0.03 + 0.14 * v ** 0.5), 0.015))  # раскрытая обёртка
    put(m, "Crust", box(0.42, 0.36, 0.15, 0.04), (0, -0.6, 0.08))                                         # батончик
    for x, y in ((-0.1, -0.55), (0.08, -0.66), (0.12, -0.5)):
        put(m, "Choc", sphere(0.045, 10, 6), (x, y, 0.155), smooth=True)
    TARGET[m] = (0.56, 1.6, 0.22)
    NOTES[m] = "Энергетический батончик, обёртка надорвана."

def canteen():
    m = "Canteen"
    zc = 0.62
    prof = [(0.0, -0.19), (0.44, -0.19), (0.52, -0.16), (0.56, -0.08), (0.56, 0.08), (0.52, 0.16), (0.44, 0.19), (0.0, 0.19)]
    put(m, "Olive", sk.lathe(prof, 32), (0, 0, zc), (PI2, 0, 0), smooth=True)
    put(m, "Canvas", sk.lathe([(0.565, -0.07), (0.565, 0.07)], 32, caps=False), (0, 0, zc), (PI2, 0, 0), smooth=True)  # тканевый поясок
    put(m, "Steel", sk.lathe([(0.1, 1.1), (0.1, 1.24), (0.12, 1.26)], 16, caps=False), smooth=True)
    put(m, "Coal", sk.lathe([(0.0, 1.24), (0.13, 1.24), (0.135, 1.36), (0.11, 1.4), (0.0, 1.4)], 16), smooth=True)
    put(m, "Steel", tube([(0.12, 0, 1.33), (0.22, 0, 1.28), (0.26, 0, 1.18)], 0.022, 8), smooth=True)        # цепочка крышки
    strap = sk.smooth_pts([(-0.52, 0, 0.95), (-0.42, 0, 1.45), (0, 0, 1.62), (0.42, 0, 1.45), (0.52, 0, 0.95)])
    put(m, "Leather", sk.sweep_round(strap, sk.rsec(0.16, 0.04)), smooth=True)
    for sx in (-1, 1): put(m, "Gold", sk.lathe([(0.0, 0.0), (0.05, 0.0), (0.04, 0.03), (0.0, 0.035)], 12), (sx * 0.53, 0, 0.98), (0, sx * PI2, 0), smooth=True)
    TARGET[m] = (1.2, 0.42, 1.64)
    NOTES[m] = "Фляга с горячей водой."

# ================================================================ оружие
def lathe_y(m, mat, prof, y0, z, n, x=0.0, caps=True):
    """тело вращения вдоль оси Y: профиль [(радиус, расстояние от y0 в сторону +Y)]"""
    put(m, mat, sk.lathe(prof, n, caps), (x, y0, z), AL, smooth=True)

def grip(m, mat, y, z, h=0.6, w=0.22, t=0.3, lean=0.35):
    put(m, mat, sk.sweep_round(sk.smooth_pts([(0, y, z), (0, y + lean * h * 0.5, z - h * 0.5), (0, y + lean * h, z - h)]), sk.rsec(w, t)), smooth=True)

def trigger_guard(m, y0, y1, z):
    put(m, "GunMetal", tube([(0, y1, z), (0, y1 - 0.03, z - 0.22), (0, (y0 + y1) / 2, z - 0.26), (0, y0, z - 0.2), (0, y0 - 0.02, z)], 0.032, 8), smooth=True)
    put(m, "Coal", tube([(0, (y0 + y1) / 2 + 0.04, z), (0, (y0 + y1) / 2 + 0.01, z - 0.1), (0, (y0 + y1) / 2 + 0.04, z - 0.16)], 0.028, 8), smooth=True)

def barrel(m, mat, y_muzzle, length, z, r, n=14):
    lathe_y(m, mat, [(0.0, 0.0), (r * 1.25, 0.0), (r * 1.25, 0.08), (r, 0.1), (r, length)], y_muzzle, z, n)
    lathe_y(m, "Coal", [(0.0, -0.002), (r * 0.6, -0.002)], y_muzzle, z, n, caps=False)                  # тёмное дуло

def scope(m, y0, y1, z, r, mat="Coal"):
    """труба прицела вдоль Y, объектив в y0 (вперёд), окуляр в y1"""
    L = y1 - y0
    lathe_y(m, mat, [(0.0, 0.0), (r * 1.4, 0.0), (r * 1.45, 0.05), (r * 1.4, 0.28), (r, 0.42), (r, L - 0.36), (r * 1.2, L - 0.26), (r * 1.2, L), (0.0, L)], y0, z, 18)
    lathe_y(m, "Crystal", [(0.0, -0.004), (r * 1.25, -0.004)], y0, z, 18, caps=False)
    put(m, "GunMetal", sk.lathe([(0.0, 0.0), (0.065, 0.0), (0.065, 0.1), (0.0, 0.1)], 14), (0, y0 + L * 0.5, z + r - 0.02), smooth=True)   # барабанчики
    put(m, "GunMetal", sk.lathe([(0.0, 0.0), (0.065, 0.0), (0.065, 0.1), (0.0, 0.1)], 14), (r - 0.02, y0 + L * 0.5, z), (0, PI2, 0), smooth=True)
    for y in (y0 + 0.55, y1 - 0.5):
        put(m, "GunMetal", box(0.14, 0.12, r + 0.06, 0.02), (0, y, z - r * 0.5 - 0.04))
        lathe_y(m, "GunMetal", [(r + 0.015, 0.0), (r + 0.015, 0.1)], y - 0.05, z, 18, caps=False)

def smg():
    m = "SMG"
    z = 1.0
    put(m, "GunMetal", box(0.3, 1.3, 0.36, 0.06, 3), (0, 0.1, z))                                         # ствольная коробка
    put(m, "Coal", box(0.31, 0.5, 0.06, 0.015), (0, 0.15, z + 0.06))                                       # окно выброса
    lathe_y(m, "GunMetal", [(0.0, 0.0), (0.105, 0.0), (0.12, 0.04), (0.12, 0.66), (0.0, 0.66)], -1.2, z + 0.03, 16)   # кожух ствола
    for k in range(4): lathe_y(m, "Coal", [(0.123, 0.0), (0.123, 0.04)], -1.08 + k * 0.14, z + 0.03, 16, caps=False)
    barrel(m, "Coal", -1.42, 0.3, z + 0.03, 0.06)
    put(m, "Polymer", sk.sweep_round(sk.smooth_pts([(0, -0.22, z - 0.1), (0, -0.25, z - 0.5), (0, -0.33, z - 0.92)]), sk.rsec(0.16, 0.26)), smooth=True)   # изогнутый магазин
    grip(m, "Polymer", 0.42, z - 0.1, 0.62, 0.22, 0.3, 0.3)
    trigger_guard(m, 0.02, 0.36, z - 0.16)
    for sx in (-1, 1):                                                                                    # складной приклад
        put(m, "Steel", tube([(sx * 0.1, 0.7, z + 0.06), (sx * 0.1, 1.3, z + 0.0), (sx * 0.1, 1.36, z - 0.32)], 0.04, 8), smooth=True)
    put(m, "Polymer", box(0.3, 0.12, 0.42, 0.04), (0, 1.38, z - 0.18))
    put(m, "GunMetal", box(0.06, 0.1, 0.14, 0.015), (0, -0.48, z + 0.24)); put(m, "GunMetal", box(0.16, 0.12, 0.1, 0.02), (0, 0.6, z + 0.22))
    put(m, "Gold", box(0.04, 0.05, 0.05), (0, -0.48, z + 0.32))
    TARGET[m] = (0.4, 2.95, 1.5)
    NOTES[m] = "Пистолет-пулемёт: ствол в -Y, автоматический огонь."

def marksman():
    m = "Marksman"
    z = 0.78
    st = sk.sweep_round([(0, 2.5, z - 0.4), (0, 1.95, z - 0.26), (0, 1.35, z - 0.08), (0, 0.85, z)], sk.rsec(0.3, 0.62), [1.15, 1.05, .8, .62])
    put(m, "Olive", st, smooth=True)
    put(m, "Coal", box(0.34, 0.1, 0.7, 0.04), (0, 2.53, z - 0.4))                                           # затыльник
    put(m, "Coal", box(0.32, 0.6, 0.12, 0.04), (0, 1.7, z - 0.02))                                          # щека
    grip(m, "Olive", 1.0, z - 0.02, 0.5, 0.22, 0.3, 0.45)
    put(m, "GunMetal", box(0.28, 1.35, 0.34, 0.06, 3), (0, 0.22, z + 0.06))
    put(m, "Olive", sk.sweep_round([(0, -0.4, z - 0.02), (0, -1.3, z - 0.02), (0, -1.78, z + 0.03)], sk.rsec(0.3, 0.3), [1, .92, .65]), smooth=True)
    barrel(m, "GunMetal", -3.25, 2.9, z + 0.12, 0.075)
    lathe_y(m, "Coal", [(0.0, 0.0), (0.11, 0.0), (0.11, 0.3), (0.085, 0.33), (0.0, 0.33)], -3.25, z + 0.12, 14)   # дульный тормоз
    scope(m, -0.95, 0.8, z + 0.5, 0.15)
    for s in (-1, 1):                                                                                     # сошки сложены
        put(m, "Steel", tube([(s * 0.09, -1.6, z - 0.1), (s * 0.12, -0.8, z - 0.18)], 0.035, 8), smooth=True)
    trigger_guard(m, 0.4, 0.82, z - 0.12)
    put(m, "Steel", tube([(0.12, 0.5, z + 0.12), (0.34, 0.52, z + 0.08)], 0.035, 8), smooth=True); put(m, "Steel", sphere(0.07, 12, 8), (0.37, 0.52, z + 0.07), smooth=True)
    TARGET[m] = (0.62, 5.8, 1.55)
    NOTES[m] = "Снайперская винтовка с большим прицелом: ствол в -Y."

def lever_rifle():
    m = "LeverRifle"
    z = 0.72
    put(m, "Wood", sk.sweep_round([(0, 2.15, z - 0.36), (0, 1.62, z - 0.22), (0, 1.05, z - 0.05), (0, 0.66, z)], sk.rsec(0.28, 0.56), [1.1, 1.0, .78, .6]), smooth=True)
    put(m, "Coal", box(0.32, 0.08, 0.64, 0.03), (0, 2.17, z - 0.36))
    put(m, "Gold", box(0.26, 0.85, 0.36, 0.06, 3), (0, 0.22, z + 0.04))                                   # латунная коробка
    for y in (0.0, 0.42): put(m, "GunMetal", sk.dome(0.035, 0.015, 10), (0.13, y, z + 0.06), (0, PI2, 0), smooth=True)
    barrel(m, "GunMetal", -2.55, 2.75, z + 0.16, 0.07)
    lathe_y(m, "GunMetal", [(0.0, 0.0), (0.055, 0.0), (0.055, 1.9), (0.0, 1.9)], -1.75, z - 0.02, 12)    # трубчатый магазин
    put(m, "Wood", sk.sweep_round([(0, -0.22, z + 0.04), (0, -1.15, z + 0.06)], sk.rsec(0.26, 0.28)), smooth=True)  # цевьё
    lathe_y(m, "GunMetal", [(0.075, 0.0), (0.075, 0.08)], -1.7, z + 0.07, 12, caps=False)                 # хомут
    lever = sk.smooth_pts([(0, 0.56, z - 0.14), (0, 0.66, z - 0.42), (0, 0.42, z - 0.52), (0, 0.12, z - 0.44), (0, 0.05, z - 0.14)])
    put(m, "GunMetal", tube(lever, 0.038, 8), smooth=True)                                                 # рычаг-скоба
    put(m, "Gold", box(0.04, 0.08, 0.1, 0.01), (0, -2.45, z + 0.27))
    # коллиматор: короткая трубка, впереди стекло, внутри красная точка
    lathe_y(m, "Coal", [(0.0, 0.0), (0.13, 0.0), (0.13, 0.36), (0.1, 0.38), (0.0, 0.38)], -0.24, z + 0.42, 18)
    lathe_y(m, "Crystal", [(0.0, -0.004), (0.11, -0.004)], -0.24, z + 0.42, 18, caps=False)
    put(m, "GunMetal", box(0.14, 0.32, 0.12, 0.02), (0, -0.05, z + 0.27))
    TARGET[m] = (0.5, 4.75, 1.3)
    NOTES[m] = "Рычажный карабин с коллиматором: ствол в -Y."

def crossbow():
    m = "Crossbow"
    z = 0.72
    put(m, "Wood", sk.sweep_round([(0, 1.5, z - 0.32), (0, 1.0, z - 0.14), (0, 0.2, z), (0, -1.15, z + 0.02)], sk.rsec(0.26, 0.34), [1.25, 1, .8, .72]), smooth=True)
    put(m, "Coal", box(0.3, 0.08, 0.44, 0.03), (0, 1.52, z - 0.32))
    put(m, "GunMetal", box(0.12, 1.7, 0.08, 0.02), (0, -0.4, z + 0.17))                                    # желоб
    put(m, "GunMetal", box(0.36, 0.3, 0.3, 0.05), (0, -1.25, z + 0.06))                                    # колодка плеч
    lim = sk.smooth_pts([(-1.15, -0.92, z + 0.08), (-0.65, -1.24, z + 0.08), (0, -1.32, z + 0.08), (0.65, -1.24, z + 0.08), (1.15, -0.92, z + 0.08)])
    put(m, "Coal", sk.sweep_round(lim, sk.rsec(0.18, 0.1)), smooth=True)        # плечи
    for s in (-1, 1): put(m, "Steel", sphere(0.05, 10, 6), (s * 1.15, -0.92, z + 0.08), smooth=True)
    put(m, "Cream", tube([(-1.13, -0.9, z + 0.12), (0, 0.22, z + 0.2), (1.13, -0.9, z + 0.12)], 0.025, 6), smooth=True)  # тетива
    put(m, "Wood", tube([(0, 0.2, z + 0.24), (0, -1.6, z + 0.24)], 0.04, 8), smooth=True)                  # болт
    lathe_y(m, "Steel", [(0.0, 0.0), (0.06, 0.2), (0.0, 0.2)], -1.82, z + 0.24, 10)                        # наконечник
    for a in (0, 2 * math.pi / 3, 4 * math.pi / 3):                                                       # оперение
        put(m, "Red", box(0.012, 0.22, 0.08), (math.sin(a) * 0.06, 0.08, z + 0.24 + math.cos(a) * 0.06), (0, -a, 0))
    put(m, "Steel", tube([(-0.16, -1.42, z + 0.0), (-0.12, -1.66, z - 0.12), (0.12, -1.66, z - 0.12), (0.16, -1.42, z + 0.0)], 0.04, 8), smooth=True)  # стремя
    trigger_guard(m, 0.28, 0.66, z - 0.1)
    lathe_y(m, "Coal", [(0.0, 0.0), (0.09, 0.0), (0.09, 0.28), (0.0, 0.28)], -0.4, z + 0.42, 16)
    lathe_y(m, "Crystal", [(0.0, -0.004), (0.075, -0.004)], -0.4, z + 0.42, 16, caps=False)
    put(m, "GunMetal", box(0.1, 0.2, 0.14, 0.02), (0, -0.26, z + 0.29))
    TARGET[m] = (2.45, 3.5, 1.25)
    NOTES[m] = "Арбалет с болтом и прицелом: тихий, сильный."

def flare_gun():
    m = "FlareGun"
    z = 1.0
    lathe_y(m, "FlareOrange", [(0.0, 0.0), (0.21, 0.0), (0.21, 0.06), (0.18, 0.09), (0.18, 0.78), (0.0, 0.78)], -0.95, z, 24)
    lathe_y(m, "Coal", [(0.0, -0.002), (0.15, -0.002)], -0.95, z, 24, caps=False)                        # широкое дуло
    lathe_y(m, "Cream", [(0.183, 0.0), (0.183, 0.14)], -0.7, z, 24, caps=False)                           # белая полоса
    put(m, "FlareOrange", box(0.3, 0.42, 0.36, 0.08, 3), (0, 0.0, z - 0.02))                               # рамка
    put(m, "GunMetal", sk.lathe([(0.0, -0.17), (0.06, -0.17), (0.06, 0.17), (0.0, 0.17)], 12), (0.0, -0.17, z - 0.18), (0, PI2, 0), smooth=True)   # ось переламывания
    grip(m, "FlareOrange", 0.1, z - 0.12, 0.7, 0.24, 0.34, 0.42)
    for sx in (-1, 1): put(m, "Coal", box(0.02, 0.24, 0.4, 0.008), (sx * 0.125, 0.26, z - 0.5), (math.radians(-22), 0, 0))   # накладки рукояти
    put(m, "GunMetal", sk.sweep_round([(0, 0.17, z + 0.12), (0, 0.26, z + 0.24), (0, 0.32, z + 0.26)], sk.rsec(0.08, 0.08)), smooth=True)   # курок
    trigger_guard(m, -0.18, 0.12, z - 0.2)
    TARGET[m] = (0.45, 1.6, 1.4)
    NOTES[m] = "Ракетница: ствол в -Y."

for f_ in (coffee, bread, sausages, apple, honey_jar, energy_bar, canteen, smg, marksman, lever_rifle, crossbow, flare_gun): f_()
for _n in LABELS: can(_n)

finish("Supply", "Supply.blend")
