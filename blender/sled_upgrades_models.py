# АРХИВ (улучшения саней, отложены 15.12). Запуск: blender ... --python sled_upgrades_models.py -- Models\SledUpgrades [render]
#
# Все модели — в системе координат саней из Studio (ServerStorage.SledTemplate):
#   центр детали Base = точка (0, 0, G) здесь, перёд саней = -Y, земля (низ полозьев) = z 0.
#   Точка Roblox (x, y, z) относительно Base -> R(x, y, z) здесь.
# Поэтому улучшения импортируются и привариваются к Base без подгонки.
#
# Скины красят детали по ролям (Config.Skins): меш = роль.
#   Body  -> <Модель>_Red          Trim -> <Модель>_Gold
#   Metal -> <Модель>_Steel (полозья) и <Модель>_Iron (стойки, руль)
#   Seat  -> <Модель>_SeatLeather  Lamp -> <Модель>_Window
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

PALETTE["SeatLeather"] = ((105, 64, 40), "Fabric")
G = 1.6                                     # высота центра Base над землёй

def R(x, y, z):
    return Vector((x, z, y + G))

def bar(m, mat, p, q, w, t, bevel=0.06, ext=0.0, smooth=False):
    """брус сечением w (по X) x t от точки p до q"""
    p, q = Vector(p), Vector(q)
    d = q - p
    rot = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_euler()
    put(m, mat, box(w, d.length + ext, t, bevel), (p + q) / 2, rot, smooth)

def path(m, mat, pts, w, t, bevel=0.06):
    for a, b in zip(pts, pts[1:]):
        bar(m, mat, a, b, w, t, bevel, ext=t * 0.7)

def curl(x, k=1.0):
    """загнутый нос полоза в плоскости YZ"""
    return [(x, -9.5, 0.3), (x, -10.6, 0.5), (x, -11.5, 1.15), (x, -12.0, 2.0 * k), (x, -12.05, 2.9 * k), (x, -11.7, 3.6 * k), (x, -11.1, 3.85 * k)]

def lamp(m, pos, s=1.0, glow="Window"):
    p = Vector(pos)
    put(m, "Gold", box(1.0 * s, 1.0 * s, 0.18 * s, 0.04), p)
    put(m, glow, box(0.78 * s, 0.78 * s, 0.85 * s), p + Vector((0, 0, 0.5 * s)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Gold", box(0.1 * s, 0.1 * s, 0.85 * s), p + Vector((sx * 0.42 * s, sy * 0.42 * s, 0.5 * s)))
    put(m, "Gold", cyl(0.72 * s, 0.5 * s, 4, r2=0.12 * s), p + Vector((0, 0, 1.17 * s)), (0, 0, math.pi / 4))

# ================================================================ 1. Сани на 4 места (и сломанные)
def sled(m, broken=False):
    # настил и грузовая площадка
    put(m, "DarkWood", box(6.0, 18.0, 0.8, 0.08), R(0, 0, 0))
    put(m, "DarkWood", box(6.0, 5.2, 0.4, 0.06), R(0, 0.2, 11.6))
    # полозья
    for sx in (-1, 1):
        x = sx * 2.6
        snapped = broken and sx < 0
        y0 = -2.0 if snapped else -9.5
        put(m, "Steel", box(0.8, 13.2 - y0, 0.6, 0.1), (x, (13.2 + y0) / 2, 0.3))
        bar(m, "Steel", (x, 13.1, 0.3), (x, 13.9, 0.65), 0.8, 0.6, 0.1)
        if snapped:
            # отломанный нос лежит рядом
            put(m, "Steel", box(0.8, 6.5, 0.6, 0.1), (x - 2.3, -7.0, 0.32), (0, 0.12, 0.42))
            bar(m, "Steel", (x - 3.6, -10.2, 0.4), (x - 4.4, -11.4, 1.3), 0.8, 0.5)
        else:
            path(m, "Steel", curl(x), 0.8, 0.5)
            put(m, "Gold", sphere(0.42, 10, 6), (x, -11.0, 3.9), smooth=True)
        for y in (-6.0, 0.0, 6.0, 11.5):
            if snapped and y < -2:
                continue
            put(m, "Iron", cyl(0.28, 0.75, 8), (x, y, 0.92))
    if not broken:
        # перекладина между носами полозьев и тяги к капоту
        put(m, "Gold", tube([(-2.6, -11.7, 3.6), (2.6, -11.7, 3.6)], 0.2, 8), smooth=True)
        for sx in (-1, 1):
            bar(m, "Iron", (sx * 2.2, -11.7, 3.5), (sx * 2.2, -8.9, 2.5), 0.22, 0.22, 0.04)
    # борта
    for sx in (-1, 1):
        hang = broken and sx > 0
        rot = (0, 0, 0.0)
        if hang:   # правый борт сорван и висит одним концом
            bar(m, "Red", R(3.0, 0.9, -6.5), R(3.9, -0.6, 8.0), 0.5, 1.2, 0.1)
        else:
            put(m, "Red", box(0.5, 15.5, 1.2, 0.1), R(sx * 2.8, 1.0, 1.0))
            put(m, "Gold", box(0.62, 15.6, 0.22, 0.06), R(sx * 2.8, 1.7, 1.0))
    # капот: клин, поднимается к водителю
    prof = [(-9.0, 0.4), (-5.4, 0.4), (-5.4, 2.8), (-6.0, 2.8), (-9.0, 0.95)]
    prof = [(y, z + G) for y, z in prof]
    if broken:
        put(m, "Red", prism(prof, 2.9), (-1.6, 0, -0.25), (0, 0.10, math.pi / 2))
        put(m, "Red", prism(prof, 2.9), (1.55, 0, 0), (0, 0, math.pi / 2))
    else:
        put(m, "Red", prism(prof, 6.0), (0, 0, 0), (0, 0, math.pi / 2))
        put(m, "Gold", box(6.1, 0.5, 0.22, 0.06), R(0, 0.55, -8.9))
        bar(m, "Gold", (-3.05, -9.0, 0.98 + G), (-3.05, -6.0, 2.83 + G), 0.14, 0.2)
        bar(m, "Gold", (3.05, -9.0, 0.98 + G), (3.05, -6.0, 2.83 + G), 0.14, 0.2)
        put(m, "Gold", box(6.1, 0.75, 0.16, 0.05), R(0, 2.86, -5.7))
    # фонарь на носу капота
    if broken:
        put(m, "Gold", box(1.0, 1.0, 0.18, 0.04), (0.3, -8.4, 2.9), (0.5, 0.2, 0))
        put(m, "Coal", box(0.78, 0.78, 0.85), (0.4, -8.7, 3.2), (0.5, 0.2, 0))
    else:
        lamp(m, (0, -8.2, 3.1))
    # руль: стойка и ручка
    if not broken:
        bar(m, "Iron", (0, -5.75, 2.7 + G), (0, -5.1, 3.55 + G), 0.24, 0.24, 0.05)
        put(m, "Iron", tube([(-1.15, -5.05, 3.6 + G), (1.15, -5.05, 3.6 + G)], 0.14, 8), smooth=True)
        for sx in (-1, 1):
            put(m, "SeatLeather", cyl(0.2, 0.6, 8, bevel=0.04), (sx * 0.95, -5.05, 3.6 + G), (0, math.pi / 2, 0), smooth=True)
    # сиденья
    for i, z in enumerate((-3.9, -0.3, 3.3, 6.9)):
        if broken and i == 2:
            put(m, "SeatLeather", box(2.6, 2.6, 0.45, 0.12), (4.6, 5.0, 0.25), (0.05, 0, 0.6))   # вылетело
            continue
        put(m, "SeatLeather", box(2.6, 2.6, 0.45, 0.12), R(0, 0.62, z))
        if i < 3:
            put(m, "SeatLeather", box(2.6, 0.32, 1.25, 0.1), R(0, 1.3, z + 1.42), (-0.12, 0, 0))
    # спинка
    if broken:
        put(m, "Red", box(2.9, 0.6, 3.2, 0.12), R(-1.55, 1.8, 9.3), (-0.45, 0, 0))
        put(m, "Red", box(2.9, 0.6, 2.1, 0.12), R(1.55, 1.45, 8.7), (0, 0.1, 0))
        put(m, "LightWood", box(0.5, 2.6, 0.15), (1.3, 9.6, 2.9), (0.3, 0.2, 0.4))
    else:
        put(m, "Red", box(6.0, 0.6, 3.2, 0.12), R(0, 2.0, 8.7))
        put(m, "Gold", box(6.12, 0.72, 0.3, 0.1), R(0, 3.7, 8.7))
        put(m, "Gold", cyl(0.75, 0.2, 5), R(0, 2.4, 9.05), (math.pi / 2, 0, 0))      # звезда-эмблема на спинке
    # бортики грузовой площадки
    for sx in (-1, 1):
        for yy in (9.15, 14.05):
            put(m, "LightWood", box(0.34, 0.34, 1.25, 0.05), R(sx * 2.8, 1.0, yy))
        for h in (0.75, 1.3):
            put(m, "LightWood", box(0.2, 4.9, 0.3, 0.04), R(sx * 2.8, h, 11.6))
    if broken:
        put(m, "LightWood", box(0.2, 5.4, 0.3, 0.04), (0.5, 16.3, 0.16), (0, 0, 1.2))
        for k, (px, py, a) in enumerate(((-5.2, 2.0, 0.5), (5.6, -3.5, -0.8), (-4.4, 10.5, 1.9))):
            put(m, "DarkWood", box(0.7, 3.2, 0.18, 0.03), (px, py, 0.1), (0, 0, a))
        put(m, "Coal", sphere(1.0, 10, 6, (2.2, 2.6, 0.06)), (0.2, -6.5, 0.03))      # пятно копоти на снегу
    else:
        for h in (0.75, 1.3):
            put(m, "LightWood", box(5.4, 0.2, 0.3, 0.04), R(0, h, 14.05))

# ================================================================ 2. Улучшение: полозья (вместо Sled_Steel)
def runners():
    m = "SledRunners"
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, "Steel", box(1.15, 23.0, 0.55, 0.12), (x, 2.0, 0.275))
        bar(m, "Steel", (x, 13.4, 0.28), (x, 14.4, 0.8), 1.15, 0.55, 0.12)
        path(m, "Steel", curl(x, 1.12) + [(x, -10.55, 3.85 * 1.12 - 0.35), (x, -10.5, 3.3)], 1.15, 0.45, 0.1)
        put(m, "Gold", sphere(0.5, 10, 6), (x, -10.5, 3.2), smooth=True)
        put(m, "Gold", box(0.14, 22.6, 0.62, 0.03), (x + sx * 0.6, 2.0, 0.31))        # золотая кромка снаружи
        for y in (-8.0, -3.0, 3.0, 9.0):                                              # усиленные стойки с раскосами
            bar(m, "Steel", (x, y, 0.5), (x, y + 1.4, 1.25), 0.3, 0.3, 0.05)
    TARGET[m] = (6.4, 27.0, 4.7)
    NOTES[m] = "Улучшение Runners: широкие полозья. Ставить на место Sled_Steel (его скрыть). Steel красится ролью Metal, Gold — Trim."

# ================================================================ 3. Улучшение: щит спереди (Armor)
def shield():
    m = "SledShield"
    nose = Vector((0, -14.2, 0))
    for sx in (-1, 1):
        end = Vector((sx * 3.5, -12.55, 0))
        mid = (nose + end) / 2
        ang = math.atan2(end.y - nose.y, end.x - nose.x)
        L = (end - nose).length
        put(m, "Iron", box(L + 0.2, 0.28, 3.3, 0.06), (mid.x, mid.y, 1.95), (0, 0, ang))
        put(m, "Steel", box(L + 0.3, 0.4, 0.3, 0.08), (mid.x, mid.y, 3.65), (0, 0, ang))
        put(m, "Steel", box(L + 0.3, 0.4, 0.3, 0.08), (mid.x, mid.y, 0.35), (0, 0, ang))
        out = Vector((sx * math.sin(abs(ang)), -math.cos(ang), 0)) * 0.18
        for k in (0.2, 0.5, 0.8):
            for z in (1.1, 2.9):
                put(m, "Gold", sphere(0.16, 8, 5), nose.lerp(end, k) + out + Vector((0, 0, z)), smooth=True)
        bar(m, "Iron", (sx * 2.2, -12.9, 2.6), (sx * 2.2, -9.0, 2.4), 0.3, 0.3, 0.05)   # кронштейн к капоту
        # боковые накладки на борта
        put(m, "Iron", box(0.2, 9.0, 1.05, 0.05), R(sx * 3.12, 1.0, -1.5))
        for y in (-5.2, -1.5, 2.2):
            put(m, "Gold", sphere(0.14, 8, 5), R(sx * 3.24, 1.0, y), smooth=True)
    put(m, "Steel", box(0.5, 0.5, 3.7, 0.1), (0, -14.25, 2.0))                          # ребро на носу
    TARGET[m] = (7.2, 14.0, 3.9)
    NOTES[m] = "Улучшение Armor: клиновидный щит спереди и накладки на борта. Приварить к Base, CanCollide выключить."

# ================================================================ 4. Улучшение: багажник (вместо Sled_LightWood)
def trunk():
    m = "SledTrunk"
    yc, y0, y1 = 11.6, 9.0, 14.2
    for sx in (-1, 1):
        for k in range(3):
            put(m, "LightWood", box(0.22, 5.2, 0.62, 0.04), R(sx * 2.95, 0.75 + k * 0.7, yc))
        for yy in (y0 + 0.15, y1 - 0.05):
            put(m, "DarkWood", box(0.42, 0.42, 2.7, 0.06), R(sx * 2.9, 1.6, yy))
        put(m, "Iron", box(0.1, 0.5, 2.3), R(sx * 3.08, 1.55, yc))                       # железная стяжка
    for k in range(3):
        put(m, "LightWood", box(5.5, 0.22, 0.62, 0.04), R(0, 0.75 + k * 0.7, y1 + 0.02))
    put(m, "LightWood", box(5.5, 0.22, 0.62, 0.04), R(0, 0.75, y0 + 0.1))                # низкий передний борт
    put(m, "Iron", box(0.5, 0.1, 2.3), R(0, 1.55, y1 + 0.16))
    put(m, "Rope", torus(0.55, 0.16, 14, 6), R(-3.2, 1.9, 12.6), (0, math.pi / 2, 0), smooth=True)   # моток верёвки
    put(m, "Iron", cyl(0.08, 0.5, 6), R(-3.05, 2.45, 12.6))
    TARGET[m] = (6.5, 5.6, 2.8)
    NOTES[m] = "Улучшение «багажник»: высокие борта грузовой площадки, верх открыт. Ставить на место Sled_LightWood (его скрыть)."

# ================================================================ 5. Улучшение: фонари
def lantern():
    m = "SledLantern"
    for sx in (-1, 1):
        pts = [R(sx * 2.8, 1.8, -5.0), R(sx * 3.0, 3.0, -5.6), R(sx * 3.35, 3.7, -6.8), R(sx * 3.4, 3.45, -7.9)]
        put(m, "Iron", tube(pts, 0.13, 8), smooth=True)
        put(m, "Iron", cyl(0.05, 0.5, 6), R(sx * 3.4, 3.2, -7.9))
        lamp(m, R(sx * 3.4, 1.75, -7.9), 0.95)
    # большой головной фонарь на перекладине
    put(m, "Iron", cyl(0.14, 0.5, 8), (0, -11.7, 3.85))
    lamp(m, (0, -11.7, 4.1), 1.0)
    TARGET[m] = (7.8, 7.5, 2.3)
    NOTES[m] = "Улучшение «фонари»: два боковых и головной. В Studio — SpotLight в каждый _Window (Neon). Цвет — роль Lamp."

# ================================================================ 6. Улучшение: печка
def stove():
    m = "SledStove"
    yc = 15.4
    put(m, "Iron", box(3.2, 2.5, 0.2, 0.04), R(0, 0.3, yc))                              # полка за багажником
    for sx in (-1, 1):
        bar(m, "Iron", R(sx * 1.3, 0.2, 14.2), R(sx * 1.3, -0.9, 13.4), 0.2, 0.2, 0.03)
        bar(m, "Iron", R(sx * 1.3, 0.2, 16.4), R(sx * 1.3, -0.9, 13.4), 0.18, 0.18, 0.03)
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Iron", cyl(0.1, 0.4, 6), R(sx * 0.55, 0.6, yc + sy * 0.55))
    put(m, "Iron", cyl(0.95, 1.9, 14, bevel=0.1), R(0, 1.75, yc), smooth=True)           # корпус
    put(m, "Coal", cyl(1.05, 0.16, 14), R(0, 2.75, yc))
    put(m, "Coal", box(0.95, 0.14, 0.85, 0.05), R(0, 1.7, yc + 0.93))                    # дверца, смотрит назад
    put(m, "Ember", box(0.6, 0.1, 0.45), R(0, 1.7, yc + 1.0))
    put(m, "Gold", sphere(0.1, 8, 5), R(0.36, 1.7, yc + 1.05), smooth=True)
    put(m, "Iron", tube([R(0.45, 2.8, yc - 0.3), R(0.45, 4.6, yc - 0.3), R(0.45, 5.0, yc + 0.1), R(0.45, 6.2, yc + 0.1)], 0.26, 10), smooth=True)
    put(m, "Coal", cyl(0.5, 0.35, 10, r2=0.1), R(0.45, 6.3, yc + 0.1))
    for k, dx in enumerate((-1.25, -1.0, -1.2)):                                         # поленья рядом
        put(m, "Wood", cyl(0.2, 1.6, 8), R(dx, 0.62 + (k == 2) * 0.36, yc + (k - 1) * 0.42 * (k < 2)), (math.pi / 2, 0, 0), smooth=True)
    TARGET[m] = (3.2, 3.2, 8.5)
    NOTES[m] = "Улучшение «печка»: на полке позади багажника. _Ember — Neon, туда PointLight и дым (ParticleEmitter) на оголовок трубы."

# ================================================================ 7. Улучшение: рулевое (Steering)
def steering():
    m = "SledSteering"
    # усиленный руль
    bar(m, "Iron", (0, -5.75, 2.7 + G), (0, -4.95, 3.75 + G), 0.36, 0.36, 0.08)
    put(m, "Steel", tube([(-1.5, -4.9, 3.8 + G), (-1.2, -4.9, 3.95 + G), (1.2, -4.9, 3.95 + G), (1.5, -4.9, 3.8 + G)], 0.17, 8), smooth=True)
    for sx in (-1, 1):
        put(m, "SeatLeather", cyl(0.24, 0.7, 8, bevel=0.05), (sx * 1.15, -4.9, 3.95 + G), (0, math.pi / 2, 0), smooth=True)
    put(m, "Gold", sphere(0.26, 10, 6), (0, -4.9, 3.95 + G), smooth=True)
    # тормозные когти и рулевые перья позади полозьев
    for sx in (-1, 1):
        x = sx * 2.6
        put(m, "Iron", box(0.5, 0.5, 1.5, 0.06), (x, 12.2, 1.35))
        bar(m, "Iron", (x, 12.3, 1.9), (x, 14.6, 1.5), 0.3, 0.3, 0.05)
        bar(m, "Steel", (x, 14.5, 1.6), (x, 15.1, 0.25), 0.9, 0.22, 0.04)
        for dx in (-0.3, 0, 0.3):
            put(m, "Steel", cyl(0.12, 0.5, 5, r2=0.01), (x + dx, 15.15, 0.2), (math.pi + 0.35, 0, 0))
        put(m, "Gold", box(0.12, 1.5, 0.9, 0.03), (x + sx * 0.3, 13.0, 1.2), (0, 0, sx * 0.06))
    TARGET[m] = (6.5, 21.0, 5.8)
    NOTES[m] = "Улучшение Steering: усиленный руль (вместо штатного в Sled_Iron — допустимо поверх) и тормозные когти сзади."

# ---------------------------------------------------------------- построить всё
sled("Sled")
TARGET["Sled"] = (6.1, 26.5, 5.5)
NOTES["Sled"] = ("Сани на 4 места в системе SledTemplate: центр Base = (0, 0, 1.6) в Blender, перёд -Y. Заменяет видимые детали шаблона; "
                 "Seat/VehicleSeat и Base оставить невидимыми. Роли скинов: Red=Body, Gold=Trim, Steel+Iron=Metal, SeatLeather=Seat, Window=Lamp.")
runners(); shield(); trunk(); lantern(); stove(); steering()
sled("SledBroken", broken=True)
TARGET["SledBroken"] = (14.3, 28.0, 5.0)
NOTES["SledBroken"] = "Вид при 0 HP: сломан левый полоз, сорван борт, треснули капот и спинка. Показывать вместо Sled, дым — ParticleEmitter."

finish("SledUpgrades", "SledUpgrades.blend")
