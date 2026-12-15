# Модели стоянок по пути (раздел 4). Запуск: blender --background --python stop_models.py -- Models\Stops [render]
# 1 единица = 1 stud, перед (вход) смотрит в -Y — к дороге; низ на z = 0.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# ================================================================ 1. Хижина (стоянка «Cabin»): вход к дороге, внутри ящики и бочка
def stop_hut():
    m = "StopHut"
    W, D, H = 18.0, 15.0, 9.0
    put(m, "DarkWood", box(W, D, 0.6, 0.06), (0, 0, 0.3))
    z = 0.6 + H / 2
    put(m, "SignBoard", box(W, 1.0, H, 0.06), (0, D / 2 - 0.5, z))                    # задняя
    for sx in (-1, 1):
        put(m, "SignBoard", box(1.0, D, H, 0.06), (sx * (W / 2 - 0.5), 0, z))          # боковые
        put(m, "SignBoard", box(6.0, 1.0, H, 0.06), (sx * 6.0, -D / 2 + 0.5, z))      # перед по бокам от входа
    put(m, "SignBoard", box(6.0, 1.0, 2.5, 0.06), (0, -D / 2 + 0.5, 0.6 + H - 1.25))  # над входом
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Wood", cyl(0.6, H + 0.3, 10, bevel=0.1), (sx * W / 2, sy * D / 2, 0.6 + (H + 0.3) / 2), smooth=True)
        put(m, "LightWood", box(0.5, 1.3, H - 2.5, 0.05), (sx * 3.0, -D / 2 + 0.3, 0.6 + (H - 2.5) / 2))
    # заколоченное окно сбоку
    for sx in (-1, 1):
        put(m, "Coal", box(0.2, 3.0, 2.4), (sx * (W / 2 + 0.05), -1.0, 5.4))
        for k, r in enumerate((0.25, -0.3)):
            put(m, "LightWood", box(0.25, 3.8, 0.55, 0.05), (sx * (W / 2 + 0.2), -1.0, 5.0 + k * 0.9), (r, 0, 0))
    # крыша
    top = 0.6 + H
    for sy in (-1, 1):
        roof_cf = (0, sy * 4.2, top + 2.0)
        put(m, "DarkWood", box(W + 2.0, 9.6, 0.8, 0.08), roof_cf, (math.radians(-sy * 28), 0, 0))
        nrm = Vector((0, sy * math.sin(math.radians(28)), math.cos(math.radians(28))))
        put(m, "Snow", snowslab(W + 2.4, 9.8, 0.7, sy * 3.0), Vector(roof_cf) + nrm * 0.75, (math.radians(-sy * 28), 0, 0), smooth=True)
    for sx in (-1, 1):
        put(m, "SignBoard", prism([(-7.4, 0), (7.4, 0), (0, 4.0)], 0.9), (sx * (W / 2 - 0.5), 0, top), (0, 0, math.pi / 2))
    # фонарь над входом
    put(m, "Iron", box(0.2, 1.4, 0.2), (0, -D / 2 - 0.5, top - 0.3))
    put(m, "Window", box(1.3, 1.3, 1.3), (0, -D / 2 - 1.2, top - 1.1))
    for dx in (-0.7, 0.7):
        for dy in (-0.7, 0.7):
            put(m, "Iron", box(0.12, 0.12, 1.5), (dx, -D / 2 - 1.2 + dy, top - 1.1))
    put(m, "Snow", snowcap(5.0, 2.5, 0.45, 7.7), (5.5, -D / 2 - 1.6, 0.0), smooth=True)
    TARGET[m] = (W + 2.4, D + 2, 14)
    NOTES[m] = "Хижина 18x15 (как нынешняя), вход 6 studs к дороге (-Y). Фонарь — Neon + PointLight."

# ================================================================ 2. Брошенный грузовик (стоянка «Truck»)
def truck():
    m = "AbandonedTruck"
    put(m, "Iron", box(6.6, 19.0, 1.0, 0.1), (0, 0, 2.0))
    # кабина и капот
    put(m, "TruckPaint", box(7.6, 5.2, 4.8, 0.45, 3), (0, -5.2, 4.9))
    put(m, "TruckPaint", box(7.2, 4.0, 2.6, 0.45, 3), (0, -9.6, 3.8))
    put(m, "Glass", box(6.2, 0.25, 2.0, 0.05), (0, -7.85, 6.0), (math.radians(-12), 0, 0))
    for sx in (-1, 1):
        put(m, "Glass", box(0.25, 3.2, 1.9, 0.05), (sx * 3.85, -5.0, 6.0))
        put(m, "TruckPaint", box(1.4, 4.4, 1.4, 0.5, 3), (sx * 3.6, -9.0, 2.9))        # крылья
        put(m, "Iron", box(0.15, 1.2, 0.25), (sx * 3.95, -3.2, 5.0))                     # ручки
    put(m, "Iron", box(6.6, 0.4, 1.6, 0.08), (0, -11.65, 3.6))                            # решётка
    for gx in range(-3, 4):
        put(m, "Coal", box(0.25, 0.1, 1.2), (gx * 0.8, -11.9, 3.6))
    for sx in (-1, 1):
        put(m, "Glass", cyl(0.55, 0.3, 10), (sx * 2.7, -11.85, 4.6), (math.pi / 2, 0, 0))
        put(m, "Iron", torus(0.6, 0.1, 12, 5), (sx * 2.7, -11.95, 4.6), (math.pi / 2, 0, 0), smooth=True)
    put(m, "Iron", box(8.0, 0.6, 0.8, 0.1), (0, -12.0, 2.2), (0, math.radians(4), 0))      # погнутый бампер
    put(m, "Iron", cyl(0.25, 4.5, 8), (3.95, -2.4, 6.0), smooth=True)                       # выхлопная труба
    # кузов-фургон из ржавого металла с рёбрами
    put(m, "Rust", box(8.2, 11.2, 6.6, 0.12), (0, 3.6, 6.0))
    for sx in (-1, 1):
        for k in range(6):
            put(m, "Rust", box(0.2, 0.35, 6.6), (sx * 4.15, -1.4 + k * 2.0, 6.0))
    put(m, "Rust", box(8.4, 0.3, 0.4), (0, -2.05, 9.25))
    put(m, "Iron", box(0.2, 0.2, 6.0), (0, 9.25, 6.0))                                        # створки сзади
    # колёса (одно спереди спущено)
    for (x, y, flat) in [(-3.6, -8.6, False), (3.6, -8.6, True), (-3.6, 5.6, False), (3.6, 5.6, False)]:
        r = 1.8
        zc = r * (0.75 if flat else 1.0)
        tire = cyl(r, 1.4, 16, bevel=0.3)
        if flat:
            # после поворота локальная +X смотрит вниз: сплющиваем низ шины
            for v in tire.verts:
                if v.co.x > r * 0.75:
                    v.co.x = r * 0.75 + (v.co.x - r * 0.75) * 0.2
                    v.co.z *= 1.15
        put(m, "Tire", tire, (x, y, zc), (0, math.pi / 2, 0), smooth=True)
        put(m, "Iron", cyl(0.9, 1.5, 10), (x, y, zc), (0, math.pi / 2, 0), smooth=True)
    # снег сверху
    put(m, "Snow", snowslab(7.4, 5.0, 0.6, 1.1), (0, -5.2, 7.35), smooth=True)
    put(m, "Snow", snowslab(7.0, 3.6, 0.45, 2.2), (0, -9.6, 5.15), smooth=True)
    put(m, "Snow", snowslab(8.4, 11.4, 0.8, 3.3), (0, 3.6, 9.45), smooth=True)
    put(m, "Snow", snowcap(5.0, 4.0, 0.9, 5.5), (-4.8, 1.5, 0.0), smooth=True)
    TARGET[m] = (8.4, 24, 10.3)
    NOTES[m] = "Грузовик 8x24: генератор ставит его боком к дороге и наклоняет. Фары — Glass, кузов — CorrodedMetal."

# ================================================================ 3. Бочка с огнём (огонь — Fire на FireBarrel_Ember)
def fire_barrel():
    m = "FireBarrel"
    r, h = 1.5, 3.4
    put(m, "Rust", cyl(r, h, 16), (0, 0, h / 2), smooth=True)
    for z in (0.5, h / 2, h - 0.4):
        put(m, "Iron", torus(r + 0.04, 0.1, 18, 5), (0, 0, z), smooth=True)
    # дырки, из которых светится огонь
    for i in range(5):
        a = i * 2 * math.pi / 5 + 0.4
        put(m, "Ember", box(0.4, 0.15, 0.5), (math.cos(a) * (r - 0.03), math.sin(a) * (r - 0.03), 1.1 + (i % 2) * 0.8), (0, 0, a + math.pi / 2))
    put(m, "Iron", torus(r - 0.08, 0.12, 18, 5), (0, 0, h), smooth=True)
    put(m, "Ember", lumpy(cyl(r - 0.2, 0.5, 14), 0.12, 2.0, 3.0), (0, 0, h - 0.05), smooth=True)
    for i in range(3):
        a = i * 2.1
        put(m, "Wood", tube([(math.cos(a) * 0.6, math.sin(a) * 0.6, h - 0.4), (math.cos(a) * 1.0, math.sin(a) * 1.0, h + 1.0)], 0.2, 7), smooth=True)
    TARGET[m] = (3.2, 3.2, 4.4)
    NOTES[m] = "Бочка: Fire + PointLight на FireBarrel_Ember (тег Campfire)."

# ================================================================ 4. Указатель «LOOT →» (текст — SurfaceGui на LootSign_SignYellow)
def loot_sign():
    m = "LootSign"
    put(m, "Wood", cyl(0.4, 9.0, 8, bevel=0.06), (0, 0.45, 4.5), smooth=True)
    put(m, "SignYellow", box(12.0, 0.4, 5.0, 0.12), (0, 0, 8.0))
    for dz in (-2.6, 2.6):
        put(m, "DarkWood", box(12.6, 0.55, 0.35, 0.06), (0, 0, 8.0 + dz))
    for dx in (-6.15, 6.15):
        put(m, "DarkWood", box(0.35, 0.55, 5.5, 0.06), (dx, 0, 8.0))
    for dx in (-4.5, 4.5):
        put(m, "Iron", sphere(0.15, 8, 5), (dx, -0.3, 10.1), smooth=True)
    put(m, "Snow", snowslab(12.8, 0.9, 0.35, 9.9), (0, 0, 10.75), smooth=True)
    put(m, "Snow", snowcap(2.2, 2.2, 0.5, 4.4), (0, 0.45, 0.0), smooth=True)
    TARGET[m] = (12.8, 1, 11)
    NOTES[m] = "Указатель 12x5 (как нынешний); текст «⚙ LOOT →» — SurfaceGui на LootSign_SignYellow."

stop_hut(); truck(); fire_barrel(); loot_sign()
finish("Stops", "Stops.blend")
