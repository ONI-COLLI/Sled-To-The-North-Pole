# Новые враги (TZ_Stages, этап 2). Запуск: blender --background --python enemy_models.py -- Models\Enemies [render]
# 1 единица = 1 stud, морда смотрит в -Y, низ на z = 0 (у вороны — центр тела, она летает).
# Подвижные части — отдельные детали (по имени роли): ArmL/ArmR + HandL/HandR у йети, WingL/WingR у вороны.
# Код вращает их вокруг точки крепления, записанной в NOTES (плечо, корень крыла).
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit.OPTIMIZE, kit.SMOOTH_ANGLE = False, None        # части тела двигаются: скрытые грани показываются при анимации
R = math.radians

PALETTE.update({
    "YetiFur":  ((232, 238, 246), "Fabric"),
    "YetiSkin": ((96, 122, 158),  "SmoothPlastic"),
    "ArmL":     ((232, 238, 246), "Fabric"),
    "ArmR":     ((232, 238, 246), "Fabric"),
    "HandL":    ((96, 122, 158),  "SmoothPlastic"),
    "HandR":    ((96, 122, 158),  "SmoothPlastic"),
    "Horn":     ((70, 74, 86),    "SmoothPlastic"),
    "CrowBlack": ((34, 36, 44),   "Fabric"),
    "WingL":    ((26, 28, 36),    "Fabric"),
    "WingR":    ((26, 28, 36),    "Fabric"),
    "Beak":     ((86, 88, 96),    "SmoothPlastic"),
})
EMISSIVE.update({"EyeGlow"})

def limb(m, mat, p, q, r1, r2, n=10):
    p, q = Vector(p), Vector(q)
    d = q - p
    put(m, mat, cyl(r1, d.length, n, r2=r2), (p + q) / 2, d.to_track_quat('Z', 'Y').to_euler(), smooth=True)

def fur(mat, sx, sy, sz, seed, amp=0.08):
    return lumpy(sphere(1.0, 16, 11, (sx, sy, sz)), amp * max(sx, sy, sz), 1.6, seed)

# ================================================================ Йети ~13 studs
def yeti():
    m = "Yeti"
    # ноги
    for sx in (-1, 1):
        x = sx * 1.9
        put(m, "YetiFur", fur(m, 1.5, 1.6, 2.4, 1 + sx), (x, 0.3, 3.2), smooth=True)
        put(m, "YetiFur", fur(m, 1.2, 1.3, 1.6, 3 + sx), (x, 0.1, 1.4), smooth=True)
        put(m, "YetiSkin", sphere(1.0, 12, 7, (1.2, 1.7, 0.55)), (x, -0.5, 0.45), smooth=True)
        for k in (-1, 0, 1):
            put(m, "Horn", cyl(0.16, 0.6, 6, r2=0.02), (x + k * 0.5, -2.05, 0.35), (R(90), 0, 0), smooth=True)
    # туловище: таз, живот, грудь, горб
    put(m, "YetiFur", fur(m, 3.0, 2.4, 2.3, 5), (0, 0.4, 5.4), smooth=True)
    put(m, "YetiFur", fur(m, 3.6, 2.8, 2.9, 6), (0, 0.2, 8.0), smooth=True)
    put(m, "YetiFur", fur(m, 3.1, 2.4, 1.9, 7), (0, 1.0, 10.2), smooth=True)
    put(m, "YetiSkin", sphere(1.0, 14, 9, (1.7, 0.8, 1.7)), (0, -2.1, 8.3), smooth=True)          # голая грудь
    # голова
    put(m, "YetiFur", fur(m, 1.7, 1.7, 1.6, 8), (0, -1.0, 11.1), smooth=True)
    put(m, "YetiSkin", sphere(1.0, 12, 8, (1.25, 0.7, 1.05)), (0, -2.35, 10.9), smooth=True)        # морда
    put(m, "YetiFur", box(2.8, 0.7, 0.55, 0.25, 3), (0, -2.55, 11.75), (R(-12), 0, 0))           # надбровье
    for sx in (-1, 1):
        put(m, "EyeGlow", sphere(0.24, 8, 5, (1, 0.6, 0.8)), (sx * 0.55, -2.98, 11.35), smooth=True)
        put(m, "Horn", tube([(sx * 1.2, -0.9, 12.2), (sx * 2.2, -0.6, 12.9), (sx * 2.5, -1.3, 13.7)], 0.32, 8), smooth=True)
        put(m, "White", cyl(0.17, 0.5, 6, r2=0.02), (sx * 0.55, -2.95, 10.2), (R(180), 0, 0), smooth=True)   # клыки
    put(m, "Coal", box(1.3, 0.35, 0.3, 0.12), (0, -3.0, 10.45))                                   # пасть
    # руки до колен: плечо (точка вращения) у (±3.3, 0.2, 9.7)
    for sx, arm, hand in ((-1, "ArmL", "HandL"), (1, "ArmR", "HandR")):
        sh = Vector((sx * 3.3, 0.2, 9.7)); el = Vector((sx * 4.4, -0.4, 6.4)); wr = Vector((sx * 4.7, -1.0, 3.6))
        put(m, arm, fur(m, 1.6, 1.6, 1.5, 9 + sx), sh, smooth=True)
        limb(m, arm, sh, el, 1.35, 1.1)
        put(m, arm, fur(m, 1.15, 1.15, 1.3, 11 + sx), el, smooth=True)
        limb(m, arm, el, wr, 1.15, 0.95)
        put(m, hand, sphere(1.0, 12, 8, (1.0, 1.1, 1.0)), wr + Vector((0, 0, -0.8)), smooth=True)
        for k in (-1, 0, 1):
            put(m, hand, cyl(0.24, 0.9, 6, r2=0.12), wr + Vector((k * 0.45, -0.6, -1.7)), (R(-20), 0, 0), smooth=True)
    TARGET[m] = (10.8, 5.8, 13.9)
    NOTES[m] = ("Йети ~14 studs, стоит. Руки — отдельные детали ArmL/ArmR (+ HandL/HandR приварить к ним); "
                "плечо = (∓3.3, 9.7, 0.2) в координатах модели Studio. Бросок: рука назад-вверх на 120°. Глаза EyeGlow — Neon.")
    AUDIT_SKIP[m] = {"zfight", "floating"}

def snowball():
    m = "YetiSnowball"
    put(m, "Snow", lumpy(ico(1.6, 2), 0.3, 1.2, 4.0, keep_bottom=False), (0, 0, 1.6), smooth=True)
    put(m, "Ice", rock_mesh(0.7, (1, 1, 1), 2.0, 1), (0.6, -0.9, 2.3))
    TARGET[m] = (3.8, 3.8, 3.4)
    NOTES[m] = "Снежная глыба, которую бросает йети (без анимации, летит целиком)."
    AUDIT_SKIP[m] = {"zfight", "floating"}

# ================================================================ Ворона ~3 studs, крылья 6
def crow():
    m = "Crow"
    z = 0.0
    put(m, "CrowBlack", sphere(1.0, 14, 9, (0.62, 1.15, 0.6)), (0, 0.1, z), smooth=True)
    put(m, "CrowBlack", sphere(0.5, 12, 8), (0, -1.0, z + 0.25), smooth=True)
    put(m, "Beak", cyl(0.2, 0.75, 8, r2=0.02), (0, -1.75, z + 0.18), (R(98), 0, 0), smooth=True)
    for sx in (-1, 1):
        put(m, "EyeGlow", sphere(0.07, 6, 4), (sx * 0.27, -1.33, z + 0.42), smooth=True)
    tail = [(-0.5, 1.0), (0.5, 1.0), (0.75, 2.4), (-0.75, 2.4)]
    put(m, "CrowBlack", prism([(x, y) for x, y in tail], 0.1), (0, 0, z + 0.05), (R(90) + R(8), 0, 0))
    # лапы с когтями — здесь висит украденный предмет
    for sx in (-1, 1):
        limb(m, "Coal", (sx * 0.22, 0.2, z - 0.4), (sx * 0.22, 0.4, z - 1.1), 0.07, 0.06, 5)
        for k in (-1, 0, 1):
            limb(m, "Coal", (sx * 0.22, 0.4, z - 1.1), (sx * 0.22 + k * 0.15, 0.1, z - 1.3), 0.045, 0.02, 4)
    # крылья: корень у (±0.55, 0, 0.15)
    for sx, wing in ((-1, "WingL"), (1, "WingR")):
        prof = [(0, -0.55), (1.2, -0.75), (2.3, -0.55), (3.1, -0.1), (2.7, 0.45), (1.6, 0.7), (0, 0.6)]
        bm = prism([(x, y) for x, y in prof], 0.12)
        put(m, wing, bm, (sx * 0.5, 0.05, z + 0.15), (R(90), 0, 0 if sx > 0 else R(180)))
        for k in range(4):                                       # маховые перья
            put(m, wing, box(0.18, 0.9, 0.08, 0.03), (sx * (2.5 + k * 0.18), 0.25 + k * 0.25, z + 0.15), (0, 0, sx * R(-30 - k * 12)))
    TARGET[m] = (7.2, 3.9, 1.9)
    NOTES[m] = ("Ворона в полёте, начало координат — центр тела (на земле не стоит). Крылья WingL/WingR: корень (∓0.5, 0.15, 0) "
                "в координатах Studio, взмах — поворот вокруг оси вдоль тела ±35°. Груз висит под лапами, точка (0, -1.3, -0.3).")
    AUDIT_SKIP[m] = {"zfight", "floating", "ground"}

yeti(); snowball(); crow()
finish("Enemies", "Enemies.blend")
