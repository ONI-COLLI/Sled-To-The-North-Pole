# Старт: лагерь экспедиции. Своих моделей на трассе у него нет, чтобы старт не выглядел как куча тех же мест у дороги.
# Запуск: blender --background --python base_models.py -- Models\Base [render]
# 1 единица = 1 stud, перед (вход) смотрит в -Y, низ на z = 0, центр основания в (0, 0, 0).
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
R = math.radians
PI = math.pi

PALETTE["Tin"] = ((158, 166, 176), "CorrodedMetal")     # профнастил
PALETTE["Tarp"] = ((222, 106, 38), "Fabric")            # оранжевый брезент экспедиции
PALETTE["FuelRed"] = ((190, 42, 38), "Metal")
PALETTE["Concrete"] = ((150, 150, 146), "Concrete")

def beam(m, a, b, s=0.5, mat="Wood"):
    """брус квадратного сечения от точки a до b"""
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.to_track_quat('Z', 'Y').to_euler()
    put(m, mat, box(s, s, d.length, 0.04), (a + b) / 2, q)

def rod(m, a, b, r=0.12, mat="Iron", n=6):
    put(m, mat, tube([a, b], r, n), smooth=True)

def lamp_bulb(m, x, y, z, drop=2.0):
    """лампа под потолком: шнур, абажур, светящаяся лампа"""
    rod(m, (x, y, z), (x, y, z - drop), 0.05, "Coal", 4)
    put(m, "Iron", cyl(0.75, 0.6, 12, r2=0.2), (x, y, z - drop - 0.2), smooth=True)
    put(m, "Window", sphere(0.32, 10, 6), (x, y, z - drop - 0.55), smooth=True)

def lantern(m, loc, s=1.0):
    x, y, z = loc
    put(m, "Window", box(0.7 * s, 0.7 * s, 0.9 * s), loc)
    for k in (-1, 1):
        put(m, "Iron", box(1.0 * s, 1.0 * s, 0.14 * s, 0.03), (x, y, z + k * 0.5 * s))
    put(m, "Iron", torus(0.2 * s, 0.05 * s, 10, 4), (x, y, z + 0.72 * s), (PI / 2, 0, 0), smooth=True)

def crate(m, x, y, z, sx, sy, sz, rot=0.0, mat="LightWood"):
    """ящик с оковкой; z — низ"""
    put(m, mat, box(sx, sy, sz, 0.08), (x, y, z + sz / 2), (0, 0, rot))
    c, s = math.cos(rot), math.sin(rot)
    for k in (-1, 1):
        dx, dy = 0, k * (sy / 2 - 0.25)
        put(m, "Iron", box(sx + 0.06, 0.22, sz + 0.06, 0.02), (x + dx * c - dy * s, y + dx * s + dy * c, z + sz / 2), (0, 0, rot))

def barrel(m, x, y, mat="Rust", z=0.0, lying=False, rot=0.0):
    if lying:
        put(m, mat, cyl(1.1, 3.0, 14, bevel=0.06), (x, y, z + 1.1), (PI / 2, 0, rot), smooth=True)
        return
    put(m, mat, cyl(1.1, 3.2, 14, bevel=0.06), (x, y, z + 1.6), smooth=True)
    for zz in (0.9, 2.3):
        put(m, "Iron", torus(1.12, 0.07, 16, 4), (x, y, z + zz), smooth=True)
    put(m, "Snow", snowcap(2.0, 2.0, 0.3, x + y), (x, y, z + 3.2), smooth=True)

def gable_roof_y(m, W, D, top, ang, over=1.2, mat="Tin", seed=1.0, ribs=True):
    """двускатная крыша, конёк вдоль Y (фронтон смотрит вперёд); top — верх стен"""
    half = W / 2 + over
    sl = half / math.cos(R(ang))
    rise = (W / 2) * math.tan(R(ang))
    L = D + over * 2
    for sx in (-1, 1):
        rot = (0, sx * R(ang), 0)
        c = Vector((sx * half / 2, 0, top + rise - (half / 2) * math.tan(R(ang)) + 0.3))
        n = Vector((sx * math.sin(R(ang)), 0, math.cos(R(ang))))
        put(m, mat, box(sl + 0.3, L, 0.35, 0.04), c, rot)
        if ribs:
            for k in range(int(L / 1.6) + 1):
                y = -L / 2 + 0.4 + k * 1.6
                if y > L / 2 - 0.3: break
                put(m, mat, box(sl + 0.3, 0.28, 0.18), c + n * 0.24 + Vector((0, y, 0)), rot)
        put(m, "Snow", snowslab(sl * 0.92, L - 0.4, 0.7, seed * 3 + sx), c + n * 0.62 + Vector((-sx * 0.25, 0, 0)), rot, smooth=True)
    return rise

def shed_roof(m, W, D, zf, zb, over=0.9, mat="Tin", seed=1.0):
    """односкатная крыша: перед на высоте zf, зад на zb (скат вдоль Y)"""
    L = math.hypot(D + over * 2, zb - zf)
    ang = math.atan2(zb - zf, D + over * 2)
    c = Vector((0, 0, (zf + zb) / 2 + 0.2))
    put(m, mat, box(W + over * 2, L, 0.35, 0.04), c, (ang, 0, 0))
    n = Vector((0, -math.sin(ang), math.cos(ang)))
    put(m, "Snow", snowslab(W + over * 2 - 0.4, L - 0.6, 0.6, seed), c + n * 0.5, (ang, 0, 0), smooth=True)

# ================================================================ 1. Ангар для саней
def sled_hangar():
    m = "SledHangar"
    W, D, H = 30.0, 22.0, 11.0
    OW, OH = 18.0, 9.5            # проём ворот
    put(m, "Concrete", box(W + 1, D + 1, 0.6, 0.1), (0, 0, 0.3))
    put(m, "Concrete", box(OW + 2, 5, 0.3, 0.1), (0, -D / 2 - 2.8, 0.15))    # пандус у ворот
    # каркас
    for x in (-W / 2, -W / 4, 0, W / 4, W / 2):
        for y in (-D / 2, D / 2):
            if y < 0 and abs(x) < OW / 2: continue
            beam(m, (x, y, 0.6), (x, y, H), 0.9)
    for sx in (-1, 1):
        for y in (-D / 6, D / 6):
            beam(m, (sx * W / 2, y, 0.6), (sx * W / 2, y, H), 0.9)
        beam(m, (sx * W / 2, -D / 2, H), (sx * W / 2, D / 2, H), 0.9)
    beam(m, (-W / 2, D / 2, H), (W / 2, D / 2, H), 0.9)
    beam(m, (-W / 2, -D / 2, H), (W / 2, -D / 2, H), 0.9)
    # стены из досок
    wz = 0.6 + (H - 0.6) / 2
    put(m, "LightWood", box(W - 0.4, 0.4, H - 0.6, 0.04), (0, D / 2 - 0.1, wz))
    for sx in (-1, 1):
        put(m, "DarkWood", box(0.4, D - 0.4, H - 0.6, 0.04), (sx * (W / 2 - 0.1), 0, wz))
        # окно в боковой стене
        put(m, "Window", box(0.5, 4.0, 2.6), (sx * (W / 2 + 0.05), 3.0, 6.6))
        for dz in (-1.45, 1.45):
            put(m, "LightWood", box(0.7, 4.6, 0.35, 0.04), (sx * (W / 2 + 0.2), 3.0, 6.6 + dz))
        for dy in (-2.15, 0, 2.15):
            put(m, "LightWood", box(0.7, 0.3, 2.9, 0.04), (sx * (W / 2 + 0.2), 3.0 + dy, 6.6))
        # стенки по краям ворот
        sw = (W - OW) / 2
        put(m, "DarkWood", box(sw - 0.4, 0.4, H - 0.6, 0.04), (sx * (OW / 2 + sw / 2), -D / 2 + 0.1, wz))
    put(m, "DarkWood", box(OW + 0.6, 0.4, H - OH - 0.6, 0.04), (0, -D / 2 + 0.1, (H + OH + 0.6) / 2))
    beam(m, (-OW / 2 - 0.3, -D / 2 - 0.2, OH + 0.6), (OW / 2 + 0.3, -D / 2 - 0.2, OH + 0.6), 0.8, "Wood")
    # крыша и фронтоны
    ang = 24
    rise = gable_roof_y(m, W, D, H, ang, 1.4, "Tin", 2.0)
    for sy in (-1, 1):
        put(m, "DarkWood", prism([(-W / 2, 0), (W / 2, 0), (0, rise - 0.1)], 0.4), (0, sy * (D / 2 - 0.1), H))
    put(m, "Window", cyl(1.3, 0.5, 16), (0, -D / 2 - 0.15, H + rise * 0.45), (PI / 2, 0, 0))
    put(m, "LightWood", torus(1.4, 0.22, 16, 5), (0, -D / 2 - 0.3, H + rise * 0.45), (PI / 2, 0, 0), smooth=True)
    # откатные ворота на рельсе, откачены к стенкам
    rod(m, (-W / 2 + 0.4, -D / 2 - 0.65, OH + 1.6), (W / 2 - 0.4, -D / 2 - 0.65, OH + 1.6), 0.16, "Iron")
    for sx in (-1, 1):
        dx = sx * (OW / 2 + 3.6)
        put(m, "RoofRed", box(8.6, 0.4, OH + 0.4, 0.06), (dx, -D / 2 - 0.65, 0.6 + (OH + 0.4) / 2))
        for k in (-1, 1):
            put(m, "White", box(0.5, 0.5, 12.4, 0.04), (dx, -D / 2 - 0.9, 0.6 + (OH + 0.4) / 2), (0, k * math.atan2(8.0, OH), 0))
        for z in (1.2, OH + 0.3):
            put(m, "White", box(8.6, 0.5, 0.5, 0.04), (dx, -D / 2 - 0.9, z))
        for k in (-1, 1):
            put(m, "Iron", cyl(0.3, 0.3, 10), (dx + k * 3.2, -D / 2 - 0.65, OH + 1.6), (PI / 2, 0, 0))
    # внутри: верстак вдоль задней стены, щит с инструментом, полки, бочка, лампы
    by = D / 2 - 1.8
    put(m, "LightWood", box(14, 2.4, 0.5, 0.06), (-4, by, 3.4))
    for x in (-10.6, -4, 2.6):
        for dy in (-0.9, 0.9):
            put(m, "DarkWood", box(0.45, 0.45, 2.8), (x, by + dy, 2.0))
    put(m, "LightWood", box(13.6, 2.0, 0.3), (-4, by, 1.4))
    put(m, "Iron", box(1.4, 1.0, 0.9, 0.08), (-9.4, by - 0.6, 4.1))            # тиски
    rod(m, (-9.4, by - 1.3, 4.0), (-9.4, by - 1.9, 4.0), 0.07, "Steel")
    put(m, "Board", box(12, 0.25, 4.0), (-4, D / 2 - 0.45, 6.8))                # щит
    def wrench(x, z, s=1.0):
        put(m, "Steel", box(0.22 * s, 0.15, 2.0 * s, 0.03), (x, D / 2 - 0.7, z))
        put(m, "Steel", torus(0.32 * s, 0.1 * s, 10, 4), (x, D / 2 - 0.7, z + 1.1 * s), (PI / 2, 0, 0), smooth=True)
    for k in range(4): wrench(-8.8 + k * 0.8, 6.6, 0.7 + k * 0.12)
    put(m, "Steel", prism([(0, 0), (2.6, 0.2), (2.6, 0.9), (0, 0.9)], 0.06), (-4.4, D / 2 - 0.7, 7.3))   # пила
    put(m, "Wood", box(0.4, 0.3, 1.2, 0.08), (-1.6, D / 2 - 0.7, 7.75))
    put(m, "Wood", box(0.25, 0.25, 1.6), (0.2, D / 2 - 0.7, 6.4))                # молоток
    put(m, "Iron", box(0.9, 0.4, 0.4, 0.05), (0.2, D / 2 - 0.7, 7.3))
    for k, c in enumerate(("Red", "Blue", "Yellow", "Green", "Red")):            # банки на верстаке
        put(m, c, cyl(0.38, 0.8, 10, bevel=0.04), (-1.0 + k * 0.85, by + 0.5, 4.05), smooth=True)
    sx0 = W / 2 - 1.4                                                            # стеллаж справа
    for z in (1.6, 4.0, 6.4):
        put(m, "LightWood", box(1.8, 8.0, 0.3, 0.04), (sx0, -2.0, z))
    for dy in (-3.8, 3.8):
        put(m, "DarkWood", box(0.35, 0.35, 7.0), (sx0 - 0.7, -2.0 + dy, 4.1))
        put(m, "DarkWood", box(0.35, 0.35, 7.0), (sx0 + 0.7, -2.0 + dy, 4.1))
    crate(m, sx0, -4.0, 1.75, 1.5, 2.2, 1.3)
    crate(m, sx0, -0.6, 4.15, 1.5, 2.6, 1.2, 0.0, "DarkWood")
    put(m, "Tire", torus(1.0, 0.42, 16, 6), (sx0 - 0.1, 1.2, 1.75 + 0.42), smooth=True)
    barrel(m, -W / 2 + 2.0, -D / 2 + 2.4, "Olive", 0.6)
    barrel(m, -W / 2 + 4.3, -D / 2 + 1.9, "Rust", 0.6)
    for x in (-7, 7):
        for y in (-4, 5):
            lamp_bulb(m, x, y, H + 1.5, 3.4)
    # снаружи: печная труба, бочки, сугробы
    put(m, "Iron", cyl(0.5, 6.0, 12), (-W / 2 + 4, D / 2 - 3, H + rise + 1.0), smooth=True)
    put(m, "Iron", cyl(0.9, 0.5, 12, r2=0.3), (-W / 2 + 4, D / 2 - 3, H + rise + 4.2), smooth=True)
    barrel(m, W / 2 + 2.4, -D / 2 + 1.5, "Rust")
    barrel(m, W / 2 + 2.0, -D / 2 + 4.0, "Olive")
    for (x, y, sx, sy, h, sd) in [(-W / 2 - 2.5, 2, 4.5, 14, 1.8, 1), (W / 2 + 2.6, 6, 4.5, 10, 1.4, 2), (0, D / 2 + 2.5, 22, 4.5, 2.0, 3)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.2), smooth=True)
    TARGET[m] = (W + 6, D + 8, H + rise + 5)
    NOTES[m] = "Ангар для саней на старте: откатные ворота 18x9.5 открыты, внутри бетонный пол (места для деталей), верстак, щит с инструментом, стеллаж, лампы."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 2. Палатка экспедиции
def expedition_tent():
    m = "ExpeditionTent"
    W, D, H = 13.0, 15.0, 8.5
    ang = math.atan2(H, W / 2)
    sl = math.hypot(W / 2, H) + 0.6
    put(m, "Olive", box(W + 1, D + 0.6, 0.15), (0, 0, 0.08))                      # пол
    for sx in (-1, 1):
        c = Vector((sx * W / 4, 0, H / 2))
        put(m, "Tarp", box(sl, D, 0.25, 0.04), c, (0, sx * ang, 0))
    # торцы: сзади закрыт, спереди полы откинуты и подвязаны
    put(m, "Tarp", prism([(-W / 2, 0), (W / 2, 0), (0, H)], 0.25), (0, D / 2, 0))
    for sx in (-1, 1):
        # полы входа скатаны в рулон вдоль переднего края и подвязаны
        put(m, "Tarp", tube([(sx * 0.4, -D / 2 - 0.05, H - 0.5), (sx * (W / 2 - 0.4), -D / 2 - 0.05, 0.6)], 0.45, 8), smooth=True)
        for t in (0.35, 0.7):
            x, z = sx * (0.4 + (W / 2 - 0.8) * t), H - 0.5 - (H - 1.1) * t
            put(m, "Rope", torus(0.5, 0.06, 10, 4), (x, -D / 2 - 0.05, z), (0, sx * (PI / 2 - ang), 0), smooth=True)
    for y in (-D / 2 - 0.4, D / 2 + 0.3):
        put(m, "Iron", cyl(0.16, H + 1.0, 8), (0, y, (H + 1.0) / 2), smooth=True)
    rod(m, (0, -D / 2 - 0.4, H + 0.1), (0, D / 2 + 0.3, H + 0.1), 0.16, "Iron")
    # растяжки и колышки
    for (x, y) in [(-W / 2 - 2.5, -D / 2 + 1), (W / 2 + 2.5, -D / 2 + 1), (-W / 2 - 2.5, D / 2 - 1), (W / 2 + 2.5, D / 2 - 1), (-W / 2 - 2.5, 0), (W / 2 + 2.5, 0)]:
        tx = x / abs(x) * (W / 2 - 1.2)
        rod(m, (tx, y, H * (1.2 / (W / 2)) + 0.6), (x, y, 0.3), 0.05, "Rope", 4)
        put(m, "LightWood", box(0.25, 0.25, 1.0), (x, y, 0.3), (0, x / abs(x) * R(20), 0))
    for y in (-D / 2 - 3.5, D / 2 + 3.5):
        rod(m, (0, (-D / 2 - 0.4) if y < 0 else (D / 2 + 0.3), H + 0.9), (0, y, 0.3), 0.05, "Rope", 4)
    # внутри: две раскладушки, ящики, фонарь
    for sx in (-1, 1):
        x = sx * 3.6
        put(m, "Canvas", box(2.6, 6.4, 0.25, 0.08), (x, 1.5, 1.5))
        for dy in (-3.0, 3.0):
            for dx in (-1.1, 1.1):
                put(m, "Olive", box(0.2, 0.2, 1.5), (x + dx, 1.5 + dy, 0.8))
        put(m, "Red" if sx < 0 else "Blue", box(2.3, 2.6, 0.5, 0.2), (x, 3.6, 1.85))       # спальник
        put(m, "White", box(1.6, 1.1, 0.45, 0.2), (x, 4.2, 2.1))
    crate(m, 0, 4.8, 0.15, 2.0, 1.6, 1.5)
    crate(m, 0.2, 4.6, 1.65, 1.4, 1.2, 1.0, 0.3, "DarkWood")
    lantern(m, (0, 0, H - 1.6), 0.8)
    rod(m, (0, 0, H - 0.2), (0, 0, H - 1.2), 0.04, "Coal", 4)
    put(m, "Snow", snowslab(1.4, D - 1, 0.6, 2.0), (0, 0, H + 0.2), smooth=True)
    for (x, y, sx, sy, h, sd) in [(-W / 2 - 1.6, 0, 3, D, 1.0, 4), (W / 2 + 1.6, 2, 3, D - 3, 0.9, 5)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.1), smooth=True)
    TARGET[m] = (W + 6, D + 7, H + 1.5)
    NOTES[m] = "Палатка экспедиции: оранжевый брезент, вход спереди открыт (полы подвязаны), внутри две раскладушки, ящики, фонарь (Window)."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 3. Радиорубка с мачтой
def radio_shack():
    m = "RadioShack"
    W, D, H = 10.0, 8.0, 7.5
    put(m, "DarkWood", box(W, D, 0.5, 0.05), (0, 0, 0.6))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Wood", box(0.6, 0.6, 1.0), (sx * (W / 2 - 0.4), sy * (D / 2 - 0.4), 0.3))
    wz = 0.85 + (H - 0.85) / 2
    put(m, "Green", box(W, 0.35, H - 0.85, 0.04), (0, D / 2 - 0.18, wz))
    for sx in (-1, 1):
        put(m, "Green", box(0.35, D, H - 0.85, 0.04), (sx * (W / 2 - 0.18), 0, wz))
    put(m, "Green", box(W / 2 - 1.6, 0.35, H - 0.85, 0.04), (-(W / 4 + 0.8), -D / 2 + 0.18, wz))
    put(m, "Green", box(W / 2 - 1.6, 0.35, H - 0.85, 0.04), ((W / 4 + 0.8), -D / 2 + 0.18, wz))
    put(m, "Green", box(3.4, 0.35, 1.3, 0.04), (0, -D / 2 + 0.18, H - 0.65))
    for x in (-1.7, 1.7):
        put(m, "White", box(0.35, 0.6, 6.0, 0.04), (x, -D / 2 + 0.1, 3.85))
    put(m, "White", box(3.8, 0.6, 0.35, 0.04), (0, -D / 2 + 0.1, 6.85))
    for sx in (-1, 1):
        put(m, "Window", box(2.4, 0.4, 1.8), (sx * 3.4, -D / 2 + 0.1, 4.6))
        put(m, "White", box(2.9, 0.6, 2.3, 0.04), (sx * 3.4, -D / 2 + 0.05, 4.6))
        put(m, "Window", box(2.4, 0.4, 1.8), (sx * 3.4, -D / 2 - 0.05, 4.6))
    shed_roof(m, W, D, H + 0.4, H - 0.8, 0.9, "Tin", 3.0)
    put(m, "DarkWood", box(3.6, 2.2, 0.4, 0.05), (0, -D / 2 - 1.2, 0.6))           # крыльцо
    put(m, "DarkWood", box(3.0, 0.9, 0.35, 0.05), (0, -D / 2 - 2.6, 0.2))
    # внутри: стол с рацией и стул
    put(m, "LightWood", box(5.0, 1.8, 0.35, 0.05), (0, D / 2 - 1.3, 3.0))
    for x in (-2.2, 2.2):
        put(m, "DarkWood", box(0.3, 1.4, 2.1), (x, D / 2 - 1.3, 1.9))
    put(m, "Board", box(2.6, 1.2, 1.3, 0.1), (-0.6, D / 2 - 1.3, 3.8))
    for k in range(3):
        put(m, "Window", cyl(0.2, 0.1, 10), (-1.4 + k * 0.6, D / 2 - 1.95, 3.9), (PI / 2, 0, 0))
    put(m, "Coal", box(0.5, 0.4, 0.8, 0.1), (1.4, D / 2 - 1.5, 3.6))                # трубка
    put(m, "DarkWood", box(1.3, 1.3, 0.25), (0, 0.6, 1.9))
    for dx in (-0.5, 0.5):
        for dy in (-0.5, 0.5):
            put(m, "DarkWood", box(0.18, 0.18, 1.0), (dx, 0.6 + dy, 1.3))
    put(m, "DarkWood", box(1.3, 0.2, 1.4), (0, 1.2, 2.7))
    # решётчатая мачта, красно-белая, с тарелкой и фонарём наверху
    mx, my, MH = W / 2 + 4.5, 1.0, 26.0
    r = 1.0
    pts = [(mx + r * math.cos(a), my + r * math.sin(a)) for a in (PI / 2, PI / 2 + 2.094, PI / 2 + 4.189)]
    put(m, "Concrete", box(3.2, 3.2, 0.6, 0.08), (mx, my, 0.3))
    for (x, y) in pts:
        put(m, "Steel", cyl(0.09, MH, 6), (x, y, MH / 2 + 0.6))
    seg = 2.0
    for k in range(int(MH / seg)):
        z0, z1 = 0.6 + k * seg, 0.6 + (k + 1) * seg
        for i in range(3):
            a, b = pts[i], pts[(i + 1) % 3]
            rod(m, (a[0], a[1], z0), (b[0], b[1], z1), 0.05, "Red" if (k // 2) % 2 == 0 else "White", 4)
    put(m, "BulbRed", sphere(0.35, 10, 6), (mx, my, MH + 1.0), smooth=True)
    put(m, "Steel", cyl(0.06, 3.5, 5), (mx, my, MH + 2.4))
    put(m, "White", cyl(1.6, 0.8, 16, r2=0.3), (mx - 1.2, my, MH - 3.0), (0, R(-70), 0), smooth=True)
    for (gx, gy) in [(mx + 9, my), (mx - 4.5, my + 7.8), (mx - 4.5, my - 7.8)]:
        rod(m, (mx, my, MH - 2), (gx, gy, 0.4), 0.035, "Iron", 4)
        put(m, "Concrete", box(1.0, 1.0, 0.6), (gx, gy, 0.3))
    # кабель от мачты к рубке, генератор
    put(m, "Coal", tube([(mx - 0.5, my, 8.0), (mx - 2.4, my - 0.2, 6.2), (W / 2 + 0.1, 0.8, 6.4)], 0.07, 5), smooth=True)
    gx, gy = -W / 2 - 2.2, 1.5
    put(m, "Olive", box(2.4, 3.4, 2.0, 0.15), (gx, gy, 1.0))
    put(m, "Coal", box(2.0, 2.8, 0.4), (gx, gy, 2.15))
    put(m, "Iron", cyl(0.2, 2.2, 8), (gx, gy + 1.2, 3.3), smooth=True)
    put(m, "Coal", tube([(gx + 1.25, gy - 0.5, 1.0), (-W / 2 - 0.2, gy - 0.5, 1.4)], 0.06, 5), smooth=True)
    put(m, "Snow", snowcap(2.6, 3.4, 0.4, 3.0), (gx, gy, 2.35), smooth=True)
    for (x, y, sx, sy, h, sd) in [(-W / 2 - 1, -D / 2 - 1, 4, 3, 0.9, 6), (W / 2 + 1, D / 2 + 1.4, 6, 3, 1.1, 7)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.1), smooth=True)
    TARGET[m] = (W + 18, D + 16, MH + 4)
    NOTES[m] = "Радиорубка: домик 10x8 с крыльцом и дверным проёмом, внутри стол с рацией. Рядом решётчатая мачта 26 studs с красным огнём и тарелкой, генератор."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 4. Топливный склад
def fuel_depot():
    m = "FuelDepot"
    PW, PD, PH = 11.0, 5.0, 4.0
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            beam(m, (sx * (PW / 2 - 0.5), sy * (PD / 2 - 0.5), 0), (sx * (PW / 2 - 0.5), sy * (PD / 2 - 0.5), PH), 0.7)
    for sx in (-1, 1):
        beam(m, (sx * (PW / 2 - 0.5), -PD / 2 + 0.5, 0.4), (sx * (PW / 2 - 0.5), PD / 2 - 0.5, PH - 0.4), 0.3)
    put(m, "DarkWood", box(PW, PD, 0.5, 0.05), (0, 0, PH + 0.25))
    r, L = 2.0, 9.4
    put(m, "FuelRed", cyl(r, L, 18, bevel=0.3), (0, 0, PH + 0.5 + r + 0.2), (0, PI / 2, 0), smooth=True)
    for x in (-3.0, 3.0):
        put(m, "Iron", box(0.5, 4.2, 1.2, 0.05), (x, 0, PH + 1.0))
        put(m, "Iron", torus(r + 0.05, 0.1, 20, 4), (x, 0, PH + 0.5 + r + 0.2), (0, PI / 2, 0), smooth=True)
    put(m, "Iron", cyl(0.5, 0.9, 12), (1.5, 0, PH + 0.5 + 2 * r + 0.5), smooth=True)
    put(m, "Snow", snowslab(L - 1.0, 2.6, 0.5, 2.0), (0, 0, PH + 0.5 + 2 * r + 0.3), smooth=True)
    put(m, "Coal", tube([(-L / 2 + 0.2, 0, PH + 1.4), (-L / 2 - 0.6, 0, PH + 1.2), (-L / 2 - 1.1, -0.8, 2.6), (-L / 2 - 1.4, -1.8, 1.4)], 0.14, 6), smooth=True)
    px, py = -L / 2 - 1.8, -2.4                                                    # ручная колонка
    put(m, "Red", box(1.0, 1.0, 3.6, 0.1), (px, py, 1.8))
    put(m, "Steel", cyl(0.35, 0.4, 10), (px, py - 0.55, 2.8), (PI / 2, 0, 0))
    rod(m, (px, py - 0.75, 2.8), (px + 0.9, py - 0.75, 3.6), 0.08, "Steel")
    for k in range(5):                                                             # лестница
        z = 0.6 + k * 0.8
        put(m, "LightWood", box(1.6, 0.3, 0.25), (PW / 2 - 1.6, -PD / 2 - 0.5, z))
    for dx in (-0.8, 0.8):
        beam(m, (PW / 2 - 1.6 + dx, -PD / 2 - 0.9, 0), (PW / 2 - 1.6 + dx, -PD / 2 - 0.3, PH + 0.5), 0.25, "LightWood")
    # ряд бочек и бочка на боку
    for k, c in enumerate(("Rust", "Blue", "Olive", "Rust", "FuelRed")):
        barrel(m, -4.8 + k * 2.4, PD / 2 + 2.2, c)
    barrel(m, 4.2, -PD / 2 - 2.6, "Olive", lying=True, rot=0.4)
    put(m, "LightWood", box(3.0, 2.6, 0.35, 0.04), (-4.0, -PD / 2 - 2.4, 0.18))     # поддон с канистрами
    for k in range(3):
        put(m, "FuelRed", box(0.8, 1.4, 1.6, 0.12), (-5.0 + k * 1.0, -PD / 2 - 2.4, 1.15))
    for (x, y, sx, sy, h, sd) in [(0, 0, PW - 1, PD - 1, 0.7, 1), (PW / 2 + 2, 2, 3, 5, 1.0, 2), (-PW / 2 - 2.5, 3, 4, 6, 1.1, 3)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.1), smooth=True)
    TARGET[m] = (PW + 6, PD + 8, PH + 2 * r + 2)
    NOTES[m] = "Топливный склад: красная цистерна на деревянном помосте с лестницей, ручная колонка со шлангом, ряд бочек, канистры на поддоне."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 5. Дровяник
def woodshed():
    m = "Woodshed"
    W, D = 12.0, 5.0
    for sx in (-1, 1):
        beam(m, (sx * (W / 2 - 0.3), -D / 2 + 0.3, 0), (sx * (W / 2 - 0.3), -D / 2 + 0.3, 6.8), 0.6)
        beam(m, (sx * (W / 2 - 0.3), D / 2 - 0.3, 0), (sx * (W / 2 - 0.3), D / 2 - 0.3, 5.4), 0.6)
        beam(m, (sx * (W / 2 - 0.3), -D / 2 + 0.3, 6.8), (sx * (W / 2 - 0.3), D / 2 - 0.3, 5.4), 0.45)
    put(m, "DarkWood", box(W, 0.3, 5.0, 0.04), (0, D / 2 - 0.1, 2.9))
    shed_roof(m, W, D, 7.0, 5.6, 0.8, "DarkWood", 4.0)
    put(m, "LightWood", box(W - 0.6, D - 0.8, 0.3, 0.04), (0, 0, 0.35))
    for stack, x0 in enumerate((-5.1, 0.4)):
        for row in range(6):
            for k in range(5 - (row % 2)):
                x = x0 + 0.5 + k * 0.95 + (row % 2) * 0.47
                put(m, "Bark", cyl(0.45, D - 1.4, 7), (x, -0.1, 0.95 + row * 0.82), (PI / 2, 0, 0), smooth=True)
                put(m, "LightWood", cyl(0.38, 0.06, 7), (x, -D / 2 + 0.68, 0.95 + row * 0.82), (PI / 2, 0, 0))
    # колода с топором, козлы с бревном, щепки
    cx, cy = -3.0, -D / 2 - 2.8
    put(m, "Bark", cyl(1.0, 1.6, 12, bevel=0.06), (cx, cy, 0.8), smooth=True)
    put(m, "LightWood", cyl(0.92, 0.06, 12), (cx, cy, 1.62))
    put(m, "Wood", box(0.25, 0.25, 2.6, 0.04), (cx + 0.6, cy, 2.6), (0, R(-30), 0))
    put(m, "Steel", box(0.9, 0.12, 0.6, 0.03), (cx + 0.05, cy, 1.75), (0, R(-30), 0))
    sx_, sy_ = 3.0, -D / 2 - 3.0
    for dx in (-1.4, 1.4):
        for k in (-1, 1):
            beam(m, (sx_ + dx, sy_ - k * 0.8, 0), (sx_ + dx, sy_ + k * 0.4, 2.4), 0.25, "LightWood")
    put(m, "Bark", cyl(0.6, 5.0, 9), (sx_, sy_ - 0.2, 2.6), (0, PI / 2, 0), smooth=True)
    random.seed(11)
    for k in range(7):
        put(m, "LightWood", box(0.5, 0.15, 0.3), (cx + random.uniform(-2.2, 2.2), cy + random.uniform(-1.5, 1.5), 0.08), (0, 0, random.uniform(0, PI)))
    for (x, y, sx, sy, h, sd) in [(-W / 2 - 1.6, 0, 3, D + 2, 1.0, 5), (W / 2 + 1.4, -1, 3, 4, 0.8, 6)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.1), smooth=True)
    TARGET[m] = (W + 4, D + 7, 8)
    NOTES[m] = "Дровяник: навес на столбах с двумя поленницами, колода с топором и козлы с бревном спереди."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 6. Псарня ездовых собак
def dog_kennel():
    m = "DogKennel"
    put(m, "LightWood", box(17, 6, 0.4, 0.04), (0, 0, 0.2))
    for k, x in enumerate((-5.6, 0, 5.6)):
        W, D, H = 3.6, 4.0, 2.6
        roofc = ("RoofRed", "Blue", "Green")[k]
        for sx in (-1, 1):
            put(m, "Wood", box(0.25, D, H, 0.03), (x + sx * (W / 2 - 0.12), 0.4, 0.4 + H / 2))
        put(m, "Wood", box(W, 0.25, H, 0.03), (x, 0.4 + D / 2 - 0.12, 0.4 + H / 2))
        for sx in (-1, 1):
            put(m, "Wood", box(0.9, 0.25, H, 0.03), (x + sx * (W / 2 - 0.45), 0.4 - D / 2 + 0.12, 0.4 + H / 2))
        put(m, "Wood", box(W, 0.25, 0.7, 0.03), (x, 0.4 - D / 2 + 0.12, 0.4 + H - 0.35))
        put(m, "Wood", prism([(-W / 2, 0), (W / 2, 0), (0, 1.5)], 0.25), (x, 0.4 - D / 2 + 0.12, 0.4 + H))
        put(m, "Wood", prism([(-W / 2, 0), (W / 2, 0), (0, 1.5)], 0.25), (x, 0.4 + D / 2 - 0.12, 0.4 + H))
        a = math.atan2(1.5, W / 2)
        for sx in (-1, 1):
            c = (x + sx * W / 4 + sx * 0.1, 0.4, 0.4 + H + 0.75 + 0.15)
            put(m, roofc, box(math.hypot(W / 2, 1.5) + 0.5, D + 0.6, 0.22, 0.03), c, (0, sx * a, 0))
            put(m, "Snow", snowslab(math.hypot(W / 2, 1.5) * 0.9, D + 0.2, 0.4, k + sx), (c[0] + sx * 0.12, c[1], c[2] + 0.3), (0, sx * a, 0), smooth=True)
        put(m, "Straw", lumpy(box(2.6, 2.4, 0.4, 0.15), 0.12, 1.4, k), (x, 0.8, 0.6))
        put(m, "Steel", cyl(0.55, 0.3, 12, r2=0.42), (x + 1.1, -2.2, 0.55), smooth=True)   # миска
        put(m, "Soup", cyl(0.4, 0.06, 10), (x + 1.1, -2.2, 0.68))
        put(m, "Wood", box(0.3, 0.3, 1.4), (x - 1.2, -2.6, 1.0))                            # столбик с цепью
        put(m, "Iron", tube([(x - 1.2, -2.6, 1.5), (x - 0.7, -2.4, 0.5), (x - 0.2, -1.8, 0.45), (x, -1.6, 0.6)], 0.05, 4), smooth=True)
    # нарты собачьей упряжки сбоку и мешок корма
    nx, ny = 0, -5.4
    for sx in (-1, 1):
        put(m, "LightWood", tube([(nx + sx * 1.0, ny - 3.6, 1.0), (nx + sx * 1.0, ny - 3.2, 0.25), (nx + sx * 1.0, ny + 3.2, 0.2)], 0.12, 6), smooth=True)
        put(m, "Wood", box(0.2, 0.2, 2.6), (nx + sx * 1.0, ny + 3.0, 1.4))
    for k in range(5):
        put(m, "Wood", box(2.4, 0.5, 0.15), (nx, ny - 2.0 + k * 1.1, 1.0))
    for sy in (-2.4, 0.4, 2.6):
        for sx in (-1, 1):
            put(m, "Wood", box(0.16, 0.16, 0.8), (nx + sx * 1.0, ny + sy, 0.6))
    rod(m, (nx - 1.0, ny + 3.0, 2.6), (nx + 1.0, ny + 3.0, 2.6), 0.1, "Wood")
    put(m, "Canvas", box(1.6, 1.0, 2.0, 0.35), (7.6, -3.6, 1.0), (0, 0, 0.3))
    for (x, y, sx, sy, h, sd) in [(-9.6, 1, 3, 6, 1.0, 7), (9.6, 0, 3, 7, 1.1, 8)]:
        put(m, "Snow", snowcap(sx, sy, h, sd), (x, y, 0.1), smooth=True)
    TARGET[m] = (21, 15, 5)
    NOTES[m] = "Псарня: три будки ездовых собак с разноцветными крышами, солома, миски, цепи; спереди нарты упряжки и мешок корма."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 7. Груз на поддоне
def supply_pallet():
    m = "SupplyPallet"
    for k in range(7):
        put(m, "LightWood", box(6.0, 0.7, 0.2, 0.03), (0, -2.4 + k * 0.8, 0.55))
    for y in (-2.2, 0, 2.2):
        put(m, "DarkWood", box(6.0, 0.8, 0.45, 0.03), (0, y, 0.22))
    crate(m, -1.4, -1.0, 0.65, 2.8, 2.8, 2.2)
    crate(m, 1.5, -1.2, 0.65, 2.6, 2.4, 2.4, 0.06, "DarkWood")
    crate(m, 0.2, 1.4, 0.65, 4.8, 2.2, 1.8, -0.03)
    crate(m, -0.4, 0.6, 2.85, 2.4, 2.0, 1.6, 0.4, "Olive")
    put(m, "Tarp", lumpy(box(5.0, 3.0, 0.3, 0.12), 0.18, 0.9, 2.0), (0.7, 0.9, 4.5), (R(6), R(-4), 0.2))
    put(m, "Tarp", box(0.3, 3.0, 2.0, 0.05), (3.3, 1.2, 3.6), (0, R(-12), 0.2))
    for x in (-1.2, 1.6):
        put(m, "Rope", box(0.18, 3.1, 0.06), (x + 0.7, 0.9, 4.68), (R(6), R(-4), 0.2))
    put(m, "Snow", snowslab(4.4, 2.4, 0.4, 4.0), (0.7, 0.9, 4.8), (R(6), R(-4), 0.2), smooth=True)
    put(m, "Snow", snowcap(3.0, 2.6, 0.3, 2.0), (1.5, -1.2, 3.1), smooth=True)
    put(m, "Snow", snowcap(7.0, 2.5, 0.8, 3.0), (0, -3.8, 0.1), smooth=True)
    TARGET[m] = (7, 8, 5.5)
    NOTES[m] = "Груз экспедиции на поддоне: ящики, сверху брезент под стяжками и снег."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 8. Снегозадерживающий забор (секция 12 studs)
def snow_fence():
    m = "SnowFence"
    random.seed(4)
    for x in (-6, 0, 6):
        put(m, "Wood", box(0.5, 0.5, 4.6, 0.05), (x, 0, 2.1), (random.uniform(-0.05, 0.05), random.uniform(-0.06, 0.06), 0))
    for z in (1.2, 3.4):
        put(m, "DarkWood", box(12.6, 0.3, 0.4, 0.04), (0, -0.35, z))
    for k in range(25):
        x = -6 + k * 0.5
        h = 3.6 + random.uniform(-0.25, 0.25)
        put(m, "RoofRed" if k % 2 == 0 else "White", box(0.32, 0.12, h, 0.02), (x, -0.55, 0.3 + h / 2), (0, random.uniform(-0.04, 0.04), 0))
    put(m, "Snow", snowcap(13.5, 3.0, 1.4, 2.0), (0, 1.0, 0), smooth=True)
    put(m, "Snow", snowcap(12.5, 2.0, 0.6, 3.0), (0, -1.4, 0), smooth=True)
    TARGET[m] = (13.5, 4, 4.5)
    NOTES[m] = "Секция снегозадерживающего забора 12 studs: столбы, две жерди, красно-белые рейки, сугроб с наветренной стороны (+Y). Ставить цепочкой по X."
    AUDIT_SKIP[m] = {"floating", "zfight"}

# ================================================================ 9. Уличный туалет
def outhouse():
    m = "Outhouse"
    W, D, H = 4.0, 4.0, 7.0
    put(m, "DarkWood", box(W, D, 0.4, 0.04), (0, 0, 0.2))
    for sx in (-1, 1):
        put(m, "Wood", box(0.3, D, H, 0.03), (sx * (W / 2 - 0.15), 0, 0.4 + H / 2))
    put(m, "Wood", box(W, 0.3, H, 0.03), (0, D / 2 - 0.15, 0.4 + H / 2))
    a = R(-55)
    dc = Vector((W / 2 - 0.2, -D / 2 - 0.15, 0))
    put(m, "DoorGreen", box(3.4, 0.25, H - 0.6, 0.04), dc + Vector((-math.cos(a) * 1.7, math.sin(a) * 1.7, 0.4 + (H - 0.6) / 2)), (0, 0, -a))
    put(m, "Coal", prism([(0, 0.6), (0.35, 0.35), (0.4, 0), (0.35, -0.35), (0, -0.6), (0.22, -0.3), (0.25, 0), (0.22, 0.3)], 0.08),
        dc + Vector((-math.cos(a) * 1.7, math.sin(a) * 1.7, 0.4 + H - 1.6)) + Vector((math.sin(a), math.cos(a), 0)) * -0.17, (0, 0, -a))
    put(m, "Wood", box(W, 0.3, 1.0, 0.03), (0, -D / 2 + 0.15, 0.4 + H - 0.5))
    put(m, "LightWood", box(W - 0.6, 1.4, 1.6, 0.04), (0, D / 2 - 1.0, 1.2))
    shed_roof(m, W, D, H + 0.55, H + 0.05, 0.6, "Tin", 5.0)
    put(m, "Snow", snowcap(3, 2.5, 0.9, 1.0), (-W / 2 - 1.0, 0.6, 0.1), smooth=True)
    TARGET[m] = (W + 3, D + 4, H + 2)
    NOTES[m] = "Уличный туалет: дощатая будка, дверь с месяцем приоткрыта, крыша из профнастила со снегом."
    AUDIT_SKIP[m] = {"floating", "zfight"}

sled_hangar(); expedition_tent(); radio_shack(); fuel_depot(); woodshed(); dog_kennel(); supply_pallet(); snow_fence(); outhouse()
finish("Base", "Base.blend")
