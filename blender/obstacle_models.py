# Препятствия на дороге (раздел 6). Запуск: blender --background --python obstacle_models.py -- Models\Obstacles [render]
# 1 единица = 1 stud, дорога идёт вдоль Y (сани едут в +Y... перед модели в -Y), низ на z = 0.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

def log(m, L, r, loc, rot, seed=0.0):
    put(m, "Wood", cyl(r, L, 12, bevel=0.12), loc, rot, smooth=True)
    # торцы-спилы светлые
    ax = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
    d = (ax @ Vector((0, 0, 1))).normalized()
    for s in (-1, 1):
        put(m, "LightWood", cyl(r * 0.86, 0.08, 12), Vector(loc) + d * s * (L / 2 + 0.02), rot)

# ================================================================ 1. Завал из брёвен (рубится топором)
def log_barricade():
    m = "LogBarricade"
    L = 26.0
    rows = [(-1.8, 1.1), (0.4, 1.0), (2.6, 1.15), (-0.7, 1.0), (1.6, 0.95), (0.4, 0.9)]
    zs = [1.1, 1.0, 1.15, 2.95, 2.85, 4.6]
    for i, ((y, r), z) in enumerate(zip(rows, zs)):
        yaw = math.radians((-1) ** i * (3 + i))
        log(m, L - i * 1.2, r, (0.6 * (-1) ** i, y, z), (0, math.pi / 2, yaw))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "DarkWood", cyl(0.35, 5.5, 8, r2=0.2), (sx * 10.5, sy * 3.2, 2.5), (sy * 0.15, 0, 0), smooth=True)
    put(m, "Rope", tube([(-10.5, -3.2, 4.4), (0, -2.4, 4.9), (10.5, -3.2, 4.4)], 0.12, 6), smooth=True)
    put(m, "Snow", snowslab(16.0, 2.4, 0.6, 1.2), (0, 0.4, 5.45), smooth=True)
    put(m, "Snow", snowcap(8.0, 4.0, 1.4, 2.5), (-9.0, -3.5, 0.0), smooth=True)
    put(m, "Snow", snowcap(7.0, 4.0, 1.2, 3.7), (8.5, 4.5, 0.0), smooth=True)
    TARGET[m] = (27, 9, 6)
    NOTES[m] = "Завал 26 studs поперёк дороги (вдоль X). Рубится топором; столкновение — Box."

# ================================================================ 2. Валуны, 3 формы
def boulder(m, size, scale, seed, cap):
    rock = rock_mesh(size, scale, seed)
    snow = snow_on(rock, size, 0.6, seed)
    put(m, "Rock", rock, (0, 0, 0), (0, 0, seed))
    put(m, "Snow", snow, (0, 0, 0), (0, 0, seed), smooth=True)
    put(m, "Snow", snowcap(size * 2.4, size * 2.0, size * 0.22, seed + 2), (0, 0, -0.05), smooth=True)
    TARGET[m] = (size * scale[0] * 2.4, size * scale[1] * 2.2, size * scale[2] * 1.9)

def boulders():
    boulder("BoulderA", 4.0, (1.1, 1.0, 0.85), 1.3, True)
    NOTES["BoulderA"] = "Валун круглый ~9 studs. Ломается киркой; столкновение — Hull."
    boulder("BoulderB", 3.2, (1.6, 0.9, 0.7), 4.1, True)
    NOTES["BoulderB"] = "Валун вытянутый ~10x6."
    boulder("BoulderC", 5.0, (0.9, 0.9, 1.15), 7.7, True)
    NOTES["BoulderC"] = "Валун высокий ~11 studs."

# ================================================================ 3. Трамплин с флажками
def ramp():
    m = "SnowRamp"
    W, Lr, Hr = 24.0, 30.0, 8.0
    prof = [(-Lr / 2, 0)]
    for i in range(1, 13):
        t = i / 12
        prof.append((-Lr / 2 + t * Lr, Hr * (t ** 1.8)))
    prof += [(Lr / 2, 0)]
    # профиль в XZ, вытяжка по Y → поворачиваем, чтобы подъём шёл вдоль +Y
    put(m, "Snow", prism(prof, W), (0, 0, 0), (0, 0, math.pi / 2), smooth=False)
    put(m, "LightWood", box(W + 0.4, 1.2, 0.5, 0.08), (0, Lr / 2 - 0.4, Hr - 0.1), (math.radians(-28), 0, 0))
    for sx in (-1, 1):
        put(m, "SignBoard", prism(prof, 0.6), (sx * (W / 2 + 0.3), 0, 0), (0, 0, math.pi / 2))
        for k, y in enumerate((-Lr / 2 + 4, -2.0, Lr / 2 - 1.0)):
            z = Hr * (((y + Lr / 2) / Lr) ** 1.8)
            put(m, "Wood", cyl(0.18, 6.0, 8), (sx * (W / 2 + 0.9), y, z + 3.0), smooth=True)
            flag = prism([(0, 0), (2.2, -0.6), (0, -1.3)], 0.08)
            put(m, "Red" if k % 2 == 0 else "Yellow", flag, (sx * (W / 2 + 0.9), y, z + 5.9), (0, 0, math.pi if sx > 0 else 0))
    TARGET[m] = (W + 3, Lr, Hr + 6)
    NOTES[m] = "Трамплин 24x30, кромка 8 studs, разгон в +Y. Столкновение — Hull/PreciseConvexDecomposition."

# ================================================================ 4. Мост с перилами (каньон)
def bridge():
    m = "Bridge"
    W, L = 56.0, 80.0
    put(m, "DarkWood", box(W, L, 1.2, 0.1), (0, 0, -0.6))
    for sx in (-1, 1):
        put(m, "Wood", box(2.2, L + 2, 2.6, 0.2), (sx * (W / 2 - 3.0), 0, -2.5))
    for k in range(9):
        y = -L / 2 + 4 + k * (L - 8) / 8
        put(m, "Wood", box(W + 2.0, 1.6, 1.4, 0.15), (0, y, -1.9))
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.6)
        posts = 11
        for k in range(posts):
            y = -L / 2 + 1 + k * (L - 2) / (posts - 1)
            put(m, "Wood", cyl(0.55, 5.0, 10, bevel=0.08), (x, y, 2.5), smooth=True)
            put(m, "Snow", snowcap(1.4, 1.4, 0.45, k + sx), (x, y, 5.0), smooth=True)
            if k < posts - 1:
                put(m, "LightWood", box(0.5, (L - 2) / (posts - 1), 0.5, 0.06), (x, y + (L - 2) / (posts - 1) / 2, 3.3), (0, 0, 0), )
        put(m, "Wood", box(0.8, L - 1, 0.6, 0.1), (x, 0, 4.6))
        put(m, "Rope", tube([(x, -L / 2 + 1, 2.0), (x, 0, 1.6), (x, L / 2 - 1, 2.0)], 0.12, 6), smooth=True)
        put(m, "Snow", snowslab(3.0, L - 2, 0.5, 3.0 + sx), (sx * (W / 2 - 2.4), 0, 0.15), smooth=True)
        put(m, "Snow", snowslab(1.0, L - 2, 0.3, 5.0 + sx), (x, 0, 4.95), smooth=True)
    TARGET[m] = (W + 2, L + 2, 8.6)
    NOTES[m] = "Мост 56x80 (дорога вдоль Y), настил на z=0. Перила 5 studs — CanCollide; настил — Box."

# ================================================================ 5. Упавшее дерево поперёк дороги
def fallen_tree():
    m = "FallenTree"
    L = 58.0
    put(m, "Wood", cyl(1.7, L, 14, r2=1.1, bevel=0.15), (0, 0, 1.6), (0, math.pi / 2, math.radians(4)), smooth=True)
    # корни у толстого конца (-X)
    rx = -L / 2 * math.cos(math.radians(4))
    for i in range(7):
        a = i * 2 * math.pi / 7 + 0.3
        put(m, "DarkWood", tube([(rx + 0.3, 0, 1.6), (rx - 1.5, math.cos(a) * 2.6, 1.6 + math.sin(a) * 2.6), (rx - 2.3, math.cos(a) * 4.0, max(0.2, 1.6 + math.sin(a) * 3.8))], 0.4, 6), smooth=True)
    put(m, "Coal", cyl(1.4, 0.2, 12), (rx - 0.05, 0, 1.6), (0, math.pi / 2, 0))
    # сломанные сучья и крона на тонком конце (+X)
    for i in range(6):
        x = -14 + i * 6
        a = (i % 3 - 1) * 0.9
        put(m, "Wood", tube([(x, 0, 1.8), (x + 1.2, math.sin(a) * 2.8, 1.8 + math.cos(a) * 2.8)], 0.3, 6), smooth=True)
    for i in range(5):
        x = L / 2 - 14 + i * 3.2
        s = 1 - i * 0.14
        cone = lumpy(cyl(7.5 * s, 8.0 * s, 10, r2=0.5), 0.45, 1.0, i * 1.3, keep_bottom=False)
        put(m, "Needles", cone, (x - 2.0, 0, 1.6 + 1.0 * s), (0, math.pi / 2, 0), smooth=True)
        put(m, "Snow", snowslab(4.0, 9.0 * s, 0.6, i), (x, 0, 1.6 + 6.0 * s), smooth=True)
    put(m, "Snow", snowslab(L * 0.7, 1.6, 0.5, 9.0), (-6.0, 0, 3.3), smooth=True)
    TARGET[m] = (L + 6, 12, 7)
    NOTES[m] = "Ель 58 studs поперёк дороги (вдоль X). Рубится топором; столкновение — Box по стволу."

log_barricade(); boulders(); ramp(); bridge(); fallen_tree()
finish("Obstacles", "Obstacles.blend")
