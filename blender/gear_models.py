# Оружие и новые предметы. Запуск: blender --background --python gear_models.py -- Models\Gear [render]
# 1 единица = 1 stud, низ на z = 0. Стволы смотрят в -Y (в Studio это -Z, вперёд).
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
R = math.radians
PI = math.pi
ALONG = (PI / 2, 0, 0)      # ось цилиндра вдоль Y

def pistol():
    m = "Pistol"
    z = 1.2
    put(m, "Iron", box(0.4, 2.0, 0.42, 0.07, 3), (0, -0.1, z))                       # затвор
    put(m, "Steel", box(0.35, 1.75, 0.2, 0.04), (0, -0.08, z - 0.28))                 # рама
    put(m, "Steel", cyl(0.14, 0.16, 12), (0, -1.14, z + 0.03), ALONG, smooth=True)
    put(m, "Coal", cyl(0.085, 0.04, 10), (0, -1.22, z + 0.03), ALONG)
    for k in range(5):
        for s in (-1, 1):
            put(m, "Coal", box(0.03, 0.05, 0.3), (s * 0.2, 0.42 + k * 0.1, z + 0.02))
    put(m, "Coal", box(0.04, 0.42, 0.14), (0.195, -0.25, z + 0.06))                  # окно гильзы
    g = box(0.36, 0.56, 1.1, 0.09, 3)
    put(m, "DarkWood", g, (0, 0.62, 0.6), (R(14), 0, 0))
    put(m, "Iron", box(0.4, 0.62, 0.12, 0.03), (0, 0.49, 0.07), (R(14), 0, 0))
    for s in (-1, 1):
        put(m, "Gold", cyl(0.07, 0.05, 8), (s * 0.19, 0.6, 0.68), (0, PI / 2, 0))
    put(m, "Iron", tube([(0, 0.32, 0.8), (0, 0.22, 0.48), (0, -0.12, 0.45), (0, -0.26, 0.62), (0, -0.26, 0.84)], 0.05, 6), smooth=True)
    put(m, "Coal", tube([(0, 0.08, 0.85), (0, 0.04, 0.68), (0, 0.09, 0.56)], 0.04, 5), smooth=True)
    put(m, "Iron", box(0.12, 0.2, 0.28, 0.04), (0, 0.92, z + 0.1), (R(-25), 0, 0))
    put(m, "BulbRed", box(0.07, 0.1, 0.12, 0.02), (0, -0.96, z + 0.26))
    for s in (-1, 1):
        put(m, "Coal", box(0.09, 0.12, 0.12, 0.02), (s * 0.1, 0.75, z + 0.26))
    TARGET[m] = (0.45, 2.3, 1.5)
    NOTES[m] = "Пистолет: ствол в -Y, рукоять на y≈0.6. Мушка — Neon."

def shotgun():
    m = "Shotgun"
    z = 0.95
    for s in (-1, 1):
        put(m, "Iron", cyl(0.15, 2.9, 12), (s * 0.15, -1.05, z), ALONG, smooth=True)
        put(m, "Coal", cyl(0.1, 0.04, 10), (s * 0.15, -2.51, z), ALONG)
    put(m, "Iron", box(0.1, 2.8, 0.08), (0, -1.05, z + 0.13))
    put(m, "Gold", sphere(0.06, 8, 5), (0, -2.4, z + 0.2), smooth=True)
    put(m, "Steel", box(0.5, 0.95, 0.52, 0.1, 3), (0, 0.75, z - 0.08))
    put(m, "Wood", box(0.46, 1.3, 0.28, 0.1, 3), (0, -0.55, z - 0.2))
    for s in (-1, 1):
        put(m, "Gold", cyl(0.12, 0.05, 10), (s * 0.25, 0.7, z - 0.08), (0, PI / 2, 0))
        put(m, "Iron", tube([(s * 0.12, 1.1, z + 0.16), (s * 0.13, 1.22, z + 0.34), (s * 0.13, 1.36, z + 0.36)], 0.05, 5), smooth=True)
    st = box(0.36, 1.9, 0.62, 0.12, 3)
    for v in st.verts:
        k = (v.co.y + 0.95) / 1.9
        v.co.z = v.co.z * (0.62 + 0.5 * k) - 0.42 * k
    put(m, "Wood", st, (0, 2.0, z - 0.08))
    put(m, "Coal", box(0.38, 0.1, 0.72, 0.04), (0, 2.96, z - 0.5))
    put(m, "Iron", tube([(0, 0.55, z - 0.3), (0, 0.6, z - 0.58), (0, 0.95, z - 0.6), (0, 1.1, z - 0.3)], 0.05, 6), smooth=True)
    put(m, "Coal", tube([(0, 0.78, z - 0.3), (0, 0.74, z - 0.5)], 0.04, 5))
    put(m, "Rope", torus(0.28, 0.05, 12, 5), (0, -1.0, z - 0.14), ALONG, smooth=True)
    TARGET[m] = (0.6, 5.5, 1.4)
    NOTES[m] = "Двустволка: стволы в -Y, хват на y≈1.1."

def ammo_box():
    m = "AmmoBox"
    W, D, H = 1.7, 1.15, 0.95
    put(m, "Olive", box(W, D, H, 0.08), (0, 0, H / 2))
    for z in (0.16, H - 0.12):
        put(m, "Iron", box(W + 0.07, D + 0.07, 0.11, 0.02), (0, 0, z))
    put(m, "Olive", box(W, 0.14, D - 0.05, 0.05), (0, D / 2 + 0.16, H + D / 2 - 0.1), (R(-14), 0, 0))
    put(m, "Coal", box(W - 0.22, D - 0.22, 0.06), (0, 0, H + 0.01))
    for i in range(5):
        for j in range(3):
            x, y = -0.58 + i * 0.29, -0.3 + j * 0.3
            put(m, "Red", cyl(0.11, 0.24, 10), (x, y, H + 0.12), smooth=True)
            put(m, "Gold", cyl(0.12, 0.08, 10), (x, y, H + 0.27), smooth=True)
    put(m, "Yellow", box(0.85, 0.05, 0.42, 0.02), (0, -D / 2 - 0.02, 0.48))
    for k in range(3):
        put(m, "Coal", box(0.09, 0.05, 0.24), (-0.2 + k * 0.2, -D / 2 - 0.05, 0.48))
    for s in (-1, 1):
        put(m, "Iron", tube([(s * W / 2, -0.28, 0.62), (s * (W / 2 + 0.16), -0.22, 0.52), (s * (W / 2 + 0.16), 0.22, 0.52), (s * W / 2, 0.28, 0.62)], 0.05, 6), smooth=True)
    TARGET[m] = (2.1, 1.6, 2.1)
    NOTES[m] = "Коробка патронов, открытая."
    AUDIT_SKIP[m] = {"zfight"}

def dynamite():
    m = "Dynamite"
    r, L = 0.25, 1.75
    pos = [(-0.5, r), (0, r), (0.5, r), (-0.25, r * 2.73), (0.25, r * 2.73)]
    for (x, z) in pos:
        put(m, "Red", cyl(r, L, 14, bevel=0.04), (x, 0, z), ALONG, smooth=True)
        put(m, "LightWood", cyl(r * 0.8, L + 0.06, 12), (x, 0, z), ALONG)
    for y in (-0.5, 0.5):
        pts = [(-0.8, y, 0.12), (-0.8, y, 0.4), (-0.5, y, 0.82), (-0.2, y, 0.97), (0.2, y, 0.97), (0.5, y, 0.82), (0.8, y, 0.4), (0.8, y, 0.12), (0.5, y, -0.0), (-0.5, y, -0.0), (-0.8, y, 0.12)]
        put(m, "Rope", tube(pts, 0.07, 6), smooth=True)
    put(m, "Rope", tube([(0, -0.85, 0.65), (0, -1.15, 0.8), (0.1, -1.25, 1.1), (0.3, -1.1, 1.35)], 0.05, 6), smooth=True)
    put(m, "Ember", sphere(0.1, 8, 6), (0.31, -1.08, 1.4), smooth=True)
    put(m, "White", box(0.6, 0.62, 0.05, 0.02), (0, 0, 0.95))
    put(m, "Coal", box(0.12, 0.4, 0.05), (0, 0.04, 0.975))
    put(m, "Coal", box(0.12, 0.1, 0.05), (0, -0.24, 0.975))
    TARGET[m] = (1.7, 2.1, 1.5)
    NOTES[m] = "Связка динамита: искры на Dynamite_Ember."
    AUDIT_SKIP[m] = {"zfight"}

def firewood():
    m = "Firewood"
    r = 0.36
    for (x, z, s) in [(-0.74, r, 0), (0, r, 1), (0.74, r, 2), (-0.37, r * 2.7, 3), (0.37, r * 2.7, 4), (0, r * 4.4, 5)]:
        L = 2.5 + 0.12 * (s % 3)
        put(m, "Bark", cyl(r, L, 9, bevel=0.03), (x, 0, z), (PI / 2, 0.3 * s, 0), smooth=True)
        put(m, "LightWood", cyl(r * 0.82, L + 0.05, 9), (x, 0, z), (PI / 2, 0.3 * s, 0))
    for y in (-0.7, 0.7):
        pts = [(-1.15, y, 0.3), (-0.82, y, 1.15), (-0.3, y, 1.9), (0.3, y, 1.9), (0.82, y, 1.15), (1.15, y, 0.3), (0.8, y, -0.02), (-0.8, y, -0.02), (-1.15, y, 0.3)]
        put(m, "Rope", tube(pts, 0.08, 6), smooth=True)
    put(m, "Snow", snowcap(1.0, 1.6, 0.2, 2.0), (0, 0.1, r * 5.35), smooth=True)
    TARGET[m] = (2.4, 2.7, 2.1)
    NOTES[m] = "Вязанка дров."
    AUDIT_SKIP[m] = {"zfight"}

def fuel_can():
    m = "FuelCan"
    W, D, H = 1.7, 0.75, 2.1
    put(m, "Red", box(W, D, H, 0.16, 3), (0, 0, H / 2))
    for s in (-1, 1):
        for a in (-1, 1):
            put(m, "Iron", box(0.14, 0.1, 1.75, 0.03), (0, s * (D / 2 + 0.005 * (1 + a)), H * 0.48), (0, R(a * 36), 0))
    put(m, "Iron", box(W + 0.05, 0.1, H - 0.3, 0.03), (0, 0, H / 2))
    for s in (-1, 0, 1):
        put(m, "Red", tube([(-0.42, s * 0.2, H - 0.05), (-0.36, s * 0.2, H + 0.3), (0.36, s * 0.2, H + 0.3), (0.42, s * 0.2, H - 0.05)], 0.065, 6), smooth=True)
    put(m, "Iron", cyl(0.2, 0.4, 12), (-0.66, 0, H + 0.12), (0, R(-24), 0), smooth=True)
    put(m, "Gold", cyl(0.25, 0.16, 12, bevel=0.03), (-0.75, 0, H + 0.34), (0, R(-24), 0), smooth=True)
    TARGET[m] = (1.9, 0.9, 2.5)
    NOTES[m] = "Канистра с топливом."

def ice_crystal():
    m = "IceCrystal"
    random.seed(4)
    for k in range(6):
        a = k * 1.256
        h = 1.7 if k == 5 else random.uniform(0.7, 1.15)
        t = Vector((0, 0, 1)) if k == 5 else Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1)).normalized()
        rr = 0.3 if k == 5 else 0.2
        q = t.to_track_quat('Z', 'Y').to_euler()
        b = Vector((0, 0, 0.15)) if k == 5 else Vector((math.cos(a) * 0.35, math.sin(a) * 0.35, 0.1))
        put(m, "Crystal", cyl(rr * 0.8, h, 6, r2=rr), b + t * h / 2, q)
        put(m, "Crystal", cyl(rr, rr * 1.5, 6, r2=0.02), b + t * (h + rr * 0.75), q)
    put(m, "Rock", rock_mesh(0.75, (1.1, 1.0, 0.5), 3.0, 1), (0, 0, 0))
    TARGET[m] = (2.0, 2.0, 2.4)
    NOTES[m] = "Кристалл из пещеры: продаётся за снежинки, светится."

def fish():
    m = "Fish"
    z = 0.48
    put(m, "Blue", sphere(0.5, 16, 10, (0.5, 2.1, 0.92)), (0, 0, z), smooth=True)
    put(m, "Steel", sphere(0.47, 16, 8, (0.5, 2.0, 0.7)), (0, 0, z - 0.13), smooth=True)
    tail = prism([(-0.1, 0.12), (0.62, 0.55), (0.42, 0), (0.62, -0.55), (-0.1, -0.12)], 0.1)
    put(m, "Blue", tail, (0, 0.95, z), (0, 0, PI / 2))
    put(m, "Blue", prism([(-0.45, 0), (0.35, 0), (0.45, 0.3), (0.05, 0.38)], 0.08), (0, 0.05, z + 0.4), (0, 0, PI / 2))
    for s in (-1, 1):
        put(m, "White", sphere(0.1, 10, 6), (s * 0.12, -0.72, z + 0.12), smooth=True)
        put(m, "Coal", sphere(0.055, 8, 5), (s * 0.185, -0.75, z + 0.12), smooth=True)
        put(m, "Blue", prism([(0, 0.06), (0.5, -0.14), (0.42, -0.3), (0, -0.12)], 0.06), (s * 0.22, -0.2, z - 0.1), (0.2, 0, s * 0.7 + (PI if s < 0 else 0)))
    TARGET[m] = (1.2, 2.7, 1.3)
    NOTES[m] = "Рыба: еда из лунки."

pistol(); shotgun(); ammo_box(); dynamite(); firewood(); fuel_can(); ice_crystal(); fish()
finish("Gear", "Gear.blend")
