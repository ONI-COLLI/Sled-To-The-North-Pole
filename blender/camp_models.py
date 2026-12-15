# Модели лагеря у дороги (раздел 3). Запуск: blender --background --python camp_models.py -- Models\Camp [render]
# 1 единица = 1 stud, перед смотрит в -Y, низ на z = 0.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# ================================================================ 1. Домик лагеря (дощатый, красная крыша)
def camp_cabin():
    m = "CampCabin"
    W, D, H = 18.0, 14.0, 9.5
    put(m, "Stone", box(W + 1.0, D + 1.0, 0.8, 0.12), (0, 0, 0.4))
    # стены из досок, по углам брёвна-столбы
    for sy in (-1, 1):
        put(m, "SignBoard", box(W, 0.7, H, 0.05), (0, sy * D / 2, 0.8 + H / 2))
    for sx in (-1, 1):
        put(m, "SignBoard", box(0.7, D, H, 0.05), (sx * W / 2, 0, 0.8 + H / 2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Wood", cyl(0.55, H + 0.4, 10, bevel=0.1), (sx * W / 2, sy * D / 2, 0.8 + (H + 0.4) / 2), smooth=True)
    top = 0.8 + H
    rise = 5.2
    for sx in (-1, 1):
        put(m, "SignBoard", prism(gable(D / 2, rise + 0.5, D / 2 + 1.4), 0.6), (sx * W / 2, 0, top), (0, 0, math.pi / 2))
    over = 1.4
    half = D / 2 + over
    ang = math.atan2(rise + 0.5, half)
    slope = math.hypot(half, rise + 0.5)
    for sy in (-1, 1):
        cy, cz = sy * half / 2, top + (rise + 0.5) / 2
        nrm = Vector((0, sy * math.sin(ang), math.cos(ang)))
        rot = (sy * -ang, 0, 0)
        up = Vector((0, -sy * math.cos(ang), math.sin(ang)))
        L, c = ridge_span(slope, ang, 0.56, slope / 2)
        put(m, "RoofRed", box(W + 2.6, L, 0.55, 0.1), Vector((0, cy, cz)) + nrm * 0.28 + up * c, rot)
        # снег только на верхней половине ската — черепица видна
        L, c = ridge_span(slope, ang, 1.1, slope * 0.055)
        put(m, "Snow", snowslab(W + 2.8, L, 0.6, seed=sy * 2.3), Vector((0, cy, cz)) + nrm * 0.8 + up * c, rot, smooth=True)
    rz = top + rise + 0.5 + 0.95 / math.cos(ang)
    put(m, "Snow", tube([(-(W / 2 + 1.5), 0, rz), (W / 2 + 1.5, 0, rz)], 0.6, 10), smooth=True)
    # дверь и окно с красными ставнями
    fy = -D / 2 - 0.35
    put(m, "DarkWood", box(3.2, 0.4, 6.0, 0.08), (-3.5, fy - 0.1, 0.8 + 3.0))
    put(m, "Gold", sphere(0.2, 10, 6), (-2.4, fy - 0.45, 0.8 + 2.9), smooth=True)
    for sx in (-1, 1):
        put(m, "LightWood", box(0.45, 0.6, 6.5, 0.06), (-3.5 + sx * 1.8, fy - 0.15, 0.8 + 3.25))
    put(m, "LightWood", box(4.1, 0.6, 0.45, 0.06), (-3.5, fy - 0.15, 0.8 + 6.4))
    put(m, "Window", box(3.0, 0.3, 2.6), (4.0, fy - 0.05, 5.6))
    put(m, "LightWood", box(3.0, 0.5, 0.2), (4.0, fy - 0.2, 5.6))
    put(m, "LightWood", box(0.2, 0.5, 2.6), (4.0, fy - 0.2, 5.6))
    for sx in (-1, 1):
        put(m, "Red", box(1.5, 0.3, 3.0, 0.08), (4.0 + sx * 2.35, fy - 0.2, 5.6))
    put(m, "LightWood", box(3.8, 0.9, 0.35, 0.06), (4.0, fy - 0.35, 4.15))
    put(m, "Snow", snowcap(3.8, 0.9, 0.35, 1.2), (4.0, fy - 0.35, 4.3), smooth=True)
    # фонарь над дверью
    put(m, "Iron", box(0.2, 1.0, 0.2), (-3.5, fy - 0.6, 7.6))
    put(m, "Iron", box(0.9, 0.9, 0.15), (-3.5, fy - 1.1, 7.45))
    put(m, "Window", box(0.6, 0.6, 0.8), (-3.5, fy - 1.1, 6.95))
    # труба
    put(m, "Stone", box(2.0, 2.0, 6.0, 0.12), (-5.5, 2.6, top + 4.0))
    put(m, "Snow", snowcap(2.4, 2.4, 0.6, 3.3), (-5.5, 2.6, top + 7.0), smooth=True)
    # поленница у стены
    for i in range(3):
        for j in range(4 - i):
            put(m, "Wood", cyl(0.45, 3.6, 8), (W / 2 + 1.0, -3.0 + j * 0.92 + i * 0.46, 0.8 + 0.45 + i * 0.8), (math.pi / 2, 0, 0), smooth=True)
    TARGET[m] = (W + 3, D + 4, 17)
    NOTES[m] = "Домик лагеря 18x14 (как нынешний), окна и фонарь — Neon."

# ================================================================ 2. Костёр (огонь — Fire/частицы Roblox на детали CampFire_Ember)
def campfire():
    m = "CampFire"
    put(m, "Ash", lumpy(cyl(3.0, 0.3, 18), 0.08, 1.0, 2.0), (0, 0, 0.15), smooth=True)
    n = 9
    for i in range(n):
        a = 2 * math.pi * i / n
        s = 0.75 + 0.2 * math.sin(i * 2.3)
        st = lumpy(ico(1.0, 2, (s * 1.1, s * 0.9, s * 0.75)), 0.12, 1.5, i * 1.7, keep_bottom=False)
        put(m, "Stone", st, (math.cos(a) * 3.2, math.sin(a) * 3.2, s * 0.45), (0, 0, a), smooth=True)
    # шалаш из поленьев
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        base = Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, 0.3))
        tip = Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 2.5))
        put(m, "Wood", tube([base, tip], 0.28, 8), smooth=True)
    for i in range(2):
        a = i * math.pi / 2 + 0.6
        d = Vector((math.cos(a), math.sin(a), 0)) * 2.3
        put(m, "Wood", tube([-d + Vector((0, 0, 0.35)), d + Vector((0, 0, 0.35))], 0.32, 8), smooth=True)
    put(m, "Ember", lumpy(ico(1.0, 2, (1.1, 1.1, 0.45)), 0.1, 2.0, 5.0, keep_bottom=False), (0, 0, 0.35), smooth=True)
    TARGET[m] = (8, 8, 2.8)
    NOTES[m] = "Огонь не моделируется: на CampFire_Ember ставим Fire + PointLight (как сейчас)."

# ================================================================ 3. Скамейка из бревна
def camp_bench():
    m = "CampBench"
    L = 8.0
    put(m, "Wood", cyl(0.75, L, 12, bevel=0.1), (0, 0, 1.55), (0, math.pi / 2, 0), smooth=True)
    put(m, "LightWood", box(L - 0.4, 1.3, 0.25, 0.05), (0, 0, 2.3))
    for sx in (-1, 1):
        put(m, "Wood", cyl(0.65, 1.2, 10, bevel=0.08), (sx * (L / 2 - 1.0), 0, 0.6), smooth=True)
    put(m, "Snow", snowcap(1.8, 1.2, 0.35, 4.4), (L / 2 - 1.2, 0, 2.42), smooth=True)
    TARGET[m] = (L, 1.6, 2.6)
    NOTES[m] = "Скамейка 8 studs, сиденье на высоте ~2.4 (можно поставить Seat)."

# ================================================================ 4. Верстак с инструментами
def workbench():
    m = "Workbench"
    W, Dp, h = 10.0, 5.0, 3.5
    put(m, "DarkWood", box(W, Dp, 0.6, 0.08), (0, 0, h - 0.3))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Wood", box(0.7, 0.7, h - 0.6, 0.06), (sx * (W / 2 - 0.5), sy * (Dp / 2 - 0.5), (h - 0.6) / 2))
    put(m, "LightWood", box(W - 1.0, Dp - 1.0, 0.3, 0.05), (0, 0, 0.9))
    # щит с инструментами сзади
    put(m, "SignBoard", box(W, 0.35, 4.0, 0.06), (0, Dp / 2 - 0.2, h + 2.0))
    for sx in (-1, 1):
        put(m, "Wood", box(0.5, 0.5, 4.4, 0.05), (sx * (W / 2 - 0.25), Dp / 2 - 0.2, h + 2.2))
    # молоток
    put(m, "Wood", box(0.25, 0.15, 2.0), (-3.2, Dp / 2 - 0.5, h + 2.0))
    put(m, "Iron", box(1.0, 0.35, 0.45, 0.05), (-3.2, Dp / 2 - 0.5, h + 3.1))
    # пила
    put(m, "Iron", prism([(-1.6, 0.35), (1.6, 0.35), (1.6, -0.15), (-1.6, -0.55)], 0.08), (0.0, Dp / 2 - 0.45, h + 2.6))
    put(m, "Red", box(0.8, 0.2, 0.9, 0.08), (1.9, Dp / 2 - 0.45, h + 2.6))
    # гаечный ключ
    put(m, "Iron", box(0.3, 0.15, 1.8), (2.9, Dp / 2 - 0.5, h + 2.0))
    put(m, "Iron", torus(0.38, 0.13, 12, 6), (2.9, Dp / 2 - 0.5, h + 3.05), (math.pi / 2, 0, 0), smooth=True)
    # наковальня на столе
    put(m, "Iron", box(1.6, 1.0, 0.5, 0.06), (-2.2, -0.6, h + 0.25))
    put(m, "Iron", box(0.8, 0.7, 0.6, 0.04), (-2.2, -0.6, h + 0.8))
    put(m, "Iron", box(2.4, 1.1, 0.5, 0.06), (-2.2, -0.6, h + 1.35))
    put(m, "Iron", cyl(0.5, 1.4, 10, r2=0.05), (-0.3, -0.6, h + 1.4), (0, math.pi / 2, 0), smooth=True)
    # тиски и ящик
    put(m, "Iron", box(1.2, 1.4, 0.9, 0.06), (3.6, -1.6, h + 0.45))
    put(m, "Iron", box(1.2, 0.3, 0.9, 0.05), (3.6, -2.5, h + 0.45))
    put(m, "Red", box(2.6, 1.4, 1.2, 0.1), (1.2, 0.8, h + 0.6))
    put(m, "Iron", box(1.2, 0.25, 0.2), (1.2, 0.8, h + 1.3))
    put(m, "Snow", snowcap(2.0, 1.0, 0.3, 6.2), (-3.6, 1.4, h + 0.05), smooth=True)
    TARGET[m] = (W, Dp, h + 4.2)
    NOTES[m] = "Верстак: столешница CampWorkbench на высоте 3.5 (тег Workbench ставим на деталь Workbench_DarkWood)."

# ================================================================ 5. Табличка лагеря «CAMP N, X km» (текст — на CampSign_SignBoard)
def camp_sign():
    m = "CampSign"
    for sx in (-1, 1):
        put(m, "Wood", cyl(0.5, 10.0, 10, bevel=0.08), (sx * 10.0, 0.6, 5.0), smooth=True)
        put(m, "Snow", snowcap(1.3, 1.3, 0.5, sx * 1.4), (sx * 10.0, 0.6, 10.0), smooth=True)
    put(m, "SignBoard", box(24.0, 0.6, 6.0, 0.1), (0, 0, 6.0))
    for dz in (-3.2, 3.2):
        put(m, "Wood", cyl(0.35, 25.0, 8), (0, -0.2, 6.0 + dz), (0, math.pi / 2, 0), smooth=True)
    put(m, "Snow", snowslab(24.5, 1.0, 0.35, 3.0), (0, -0.1, 9.55), smooth=True)
    TARGET[m] = (25, 2, 10.5)
    NOTES[m] = "Доска 24x6 как нынешняя; SurfaceGui с текстом на CampSign_SignBoard, лицом в -Y."

# ================================================================ 6. Палатка
def tent():
    m = "Tent"
    L, half, hgt = 9.0, 3.6, 5.2
    ang = math.atan2(hgt, half)
    sl = math.hypot(half, hgt)
    for sy in (-1, 1):
        cy, cz = sy * half / 2, hgt / 2
        put(m, "Canvas", box(L, sl, 0.15), (0, cy, cz), (0, 0, 0) if False else (sy * -ang, 0, 0))
    # задняя стенка и передние створки с входом
    put(m, "Canvas", prism([(-half, 0), (half, 0), (0, hgt)], 0.12), (L / 2 - 0.05, 0, 0), (0, 0, math.pi / 2))
    for sx in (-1, 1):
        flap = prism([(0, 0), (sx * half, 0), (0, hgt)], 0.12)
        put(m, "Canvas", flap, (-L / 2 + 0.05, 0, 0), (0, 0, math.pi / 2), )
    # откинутый уголок входа: тёмный проём
    put(m, "Coal", prism([(-1.2, 0.05), (1.2, 0.05), (0, 3.2)], 0.05), (-L / 2 - 0.05, 0, 0), (0, 0, math.pi / 2))
    # шесты и конёк
    for x in (-L / 2 - 0.2, L / 2 + 0.2):
        put(m, "Wood", cyl(0.15, hgt + 0.8, 8), (x, 0, (hgt + 0.8) / 2), smooth=True)
    put(m, "Wood", cyl(0.12, L + 0.6, 8), (0, 0, hgt + 0.05), (0, math.pi / 2, 0), smooth=True)
    put(m, "Snow", snowslab(L, 1.6, 0.3, 8.0), (0, 0, hgt + 0.15), smooth=True)
    # растяжки и колышки
    for x in (-L / 2 - 0.2, L / 2 + 0.2):
        for sy in (-1, 1):
            stake = Vector((x + (2.2 if x > 0 else -2.2), sy * 2.0, 0.2))
            put(m, "Rope", tube([(x, 0, hgt + 0.4), stake], 0.05, 5), smooth=True)
            put(m, "Wood", cyl(0.1, 0.8, 6), stake + Vector((0, 0, 0.2)))
    TARGET[m] = (L + 5, 2 * half + 1, hgt + 1)
    NOTES[m] = "Палатка-домик, вход с торца -X."

# ================================================================ 7. Поленница под навесом
def woodpile():
    m = "Woodpile"
    L = 7.0
    rows = 4
    for i in range(rows):
        for j in range(rows - i + 3):
            x = -L / 2 + 0.6 + j * 0.98 + i * 0.49
            if x > L / 2 - 0.5:
                continue
            put(m, "Wood", cyl(0.47, 3.2, 9), (x, 0, 0.47 + i * 0.84), (math.pi / 2, 0, random.random()), smooth=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "DarkWood", box(0.45, 0.45, 5.4, 0.05), (sx * (L / 2 + 0.2), sy * 1.5, 2.7))
    put(m, "DarkWood", box(L + 1.6, 4.4, 0.3, 0.06), (0, 0.2, 5.5), (0.12, 0, 0))
    put(m, "Snow", snowslab(L + 1.8, 4.6, 0.5, 4.1), (0, 0.2, 5.85), (0.12, 0, 0), smooth=True)
    TARGET[m] = (L + 1.8, 4.6, 6.3)
    NOTES[m] = "Поленница под навесом."

# ================================================================ 8. Фонарь на столбе
def lamp_post():
    m = "LampPost"
    put(m, "Stone", box(1.6, 1.6, 0.6, 0.1), (0, 0, 0.3))
    put(m, "Wood", cyl(0.32, 10.0, 10, bevel=0.06), (0, 0, 5.3), smooth=True)
    put(m, "Wood", box(2.4, 0.35, 0.35, 0.05), (-1.0, 0, 9.6))
    put(m, "Iron", box(0.12, 0.12, 0.8), (-1.9, 0, 9.05))
    put(m, "Iron", cyl(0.65, 0.25, 4, r2=0.15), (-1.9, 0, 8.6), (0, 0, math.pi / 4))
    put(m, "Window", box(0.8, 0.8, 1.1), (-1.9, 0, 7.9))
    for dx in (-0.42, 0.42):
        for dy in (-0.42, 0.42):
            put(m, "Iron", box(0.1, 0.1, 1.2), (-1.9 + dx, dy, 7.9))
    put(m, "Iron", box(1.0, 1.0, 0.15), (-1.9, 0, 7.3))
    put(m, "Snow", snowcap(0.9, 0.9, 0.35, 2.0), (0, 0, 10.3), smooth=True)
    put(m, "Snow", snowcap(2.4, 0.5, 0.25, 3.0), (-1.0, 0, 9.78), smooth=True)
    TARGET[m] = (3, 1.6, 10.6)
    NOTES[m] = "Фонарь: на LampPost_Window ставим PointLight."

camp_cabin(); campfire(); camp_bench(); workbench(); camp_sign(); tent(); woodpile(); lamp_post()
finish("Camp", "Camp.blend")
