# Предметы в руках (раздел 5). Запуск: blender --background --python item_models.py -- Models\Items [render]
# 1 единица = 1 stud. Инструменты стоят рукоятью вниз (z = 0 — низ рукояти), хват — в нижней трети.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
import smooth_kit as sk
kit.SMOOTH_ANGLE = 50

# ================================================================ 1–2. Ящик с лутом: закрытый и открытый
def crate_body(m, W=4.0, D=3.0, H=2.6):
    put(m, "LightWood", box(W, D, H, 0.08), (0, 0, H / 2))
    for sy in (-1, 1):
        for z in (0.35, H - 0.35):
            put(m, "DarkWood", box(W + 0.1, 0.2, 0.45, 0.04), (0, sy * (D / 2 + 0.05), z))
        put(m, "DarkWood", box(0.45, 0.2, H - 0.6, 0.04), (0, sy * (D / 2 + 0.05), H / 2), (0, math.radians(sy * 48), 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            put(m, "Iron", box(0.4, 0.4, H + 0.05, 0.05), (sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), H / 2))
    for sx in (-1, 1):
        put(m, "Iron", box(0.2, 1.2, 0.25, 0.04), (sx * (W / 2 + 0.08), 0, H * 0.6))
    return W, D, H

def loot_crate():
    m = "LootCrate"
    W, D, H = crate_body(m)
    put(m, "LightWood", box(W + 0.1, D + 0.1, 0.45, 0.08), (0, 0, H + 0.22))
    put(m, "Iron", box(W + 0.15, 0.22, 0.5, 0.04), (0, 0, H + 0.22))
    put(m, "Gold", box(0.6, 0.25, 0.7, 0.06), (0, -D / 2 - 0.12, H - 0.1))
    put(m, "Coal", box(0.15, 0.1, 0.25), (0, -D / 2 - 0.26, H - 0.15))
    put(m, "Snow", snowcap(W * 0.7, D * 0.7, 0.3, 1.7), (-0.4, 0.1, H + 0.42), smooth=True)
    TARGET[m] = (W + 0.6, D + 0.6, H + 0.8)
    NOTES[m] = "Ящик 4x3x2.6, закрытый. ProximityPrompt на LootCrate_LightWood."

def loot_crate_open():
    m = "LootCrateOpen"
    W, D, H = crate_body(m)
    # крышка откинута назад на петлях
    hinge_y, a = D / 2, math.radians(-105)
    c = Vector((0, hinge_y, H)) + Vector((0, -math.cos(a) * D / 2 * -1, 0))
    lid_center = Vector((0, hinge_y + math.sin(-a - math.pi / 2) * 0 , H))
    lid_center = Vector((0, hinge_y + 0.25, H + D / 2 * 0.97))
    put(m, "LightWood", box(W + 0.1, 0.45, D + 0.1, 0.08), lid_center + Vector((0, 0.15, 0)), (math.radians(-12), 0, 0))
    put(m, "Iron", box(W + 0.15, 0.5, 0.22, 0.04), lid_center + Vector((0, 0.15, 0)), (math.radians(-12), 0, 0))
    # внутри: тёмное дно, железки и светящийся слиток
    put(m, "Coal", box(W - 0.3, D - 0.3, 0.1), (0, 0, H - 0.3))
    put(m, "Straw", lumpy(box(W - 0.3, D - 0.3, 0.6, 0.1, 2), 0.12, 2.5, 4.0), (0, 0, H - 0.5), smooth=True)
    put(m, "Iron", cyl(0.5, 0.25, 6), (-0.9, -0.3, H - 0.05), (0.3, 0.2, 0))
    put(m, "Rust", box(1.0, 0.7, 0.3, 0.05), (0.8, 0.4, H - 0.05), (0, 0.4, 0.5))
    put(m, "Gold", box(1.0, 0.5, 0.35, 0.08), (0.2, -0.5, H + 0.05), (0, 0, 0.3))
    TARGET[m] = (W + 0.6, D + 1.0, H + 3.4)
    NOTES[m] = "Открытый ящик (после лута). Gold — Neon-блик лута, можно убрать после взятия."

# ================================================================ 3. Подарок
def gift():
    m = "Gift"
    s = 2.4
    put(m, "GiftPaper", box(s, s, s * 0.85, 0.06), (0, 0, s * 0.425))
    put(m, "GiftPaper", box(s + 0.15, s + 0.15, 0.45, 0.06), (0, 0, s * 0.85 + 0.05))
    hz = s * 0.85 + 0.28
    put(m, "Gold", box(0.4, s + 0.2, hz + 0.02, 0.03), (0, 0, (hz + 0.02) / 2))
    put(m, "Gold", box(s + 0.2, 0.4, hz + 0.02, 0.03), (0, 0, (hz + 0.02) / 2))
    for sx in (-1, 1):
        put(m, "Gold", torus(0.42, 0.13, 14, 6), (sx * 0.42, 0, hz + 0.35), (0, math.radians(90 + sx * 30), 0), smooth=True)
        put(m, "Gold", tube([(0, 0, hz + 0.05), (sx * 0.5, -0.45, hz - 0.05), (sx * 0.65, -0.7, hz - 0.5)], 0.1, 5), smooth=True)
    put(m, "Gold", sphere(0.2, 10, 6), (0, 0, hz + 0.22), smooth=True)
    TARGET[m] = (s + 0.3, s + 0.3, hz + 0.9)
    NOTES[m] = "Подарок 2.4 studs — можно нести в руках или на санях."

# ================================================================ 4. Топор
def axe():
    m = "Axe"
    L = 4.2
    put(m, "Wood", tube([(0, 0, 0), (0, 0.08, L * 0.5), (0, 0, L)], 0.14, 8), smooth=True)
    put(m, "DarkWood", cyl(0.19, 0.9, 8, bevel=0.03), (0, 0, 0.6), smooth=True)   # обмотка хвата
    put(m, "Iron", box(0.4, 0.36, 0.55, 0.05), (0, 0, L - 0.35))
    head = prism([(0.15, 0.3), (1.25, 0.6), (1.35, -0.55), (0.15, -0.3)], 0.24)
    put(m, "Iron", head, (0, 0, L - 0.35))
    put(m, "Steel", prism([(1.15, 0.58), (1.36, 0.62), (1.45, -0.6), (1.25, -0.56)], 0.18), (0, 0, L - 0.35))
    put(m, "Iron", box(0.3, 0.3, 0.3, 0.05), (-0.3, 0, L - 0.35))
    TARGET[m] = (2.0, 0.5, L + 0.3)
    NOTES[m] = "Топор 4.2 studs. Tool: Handle = Axe_Wood, хват на z≈0.6, лезвие в +X."

# ================================================================ 5. Кирка
def pickaxe():
    m = "Pickaxe"
    L = 4.4
    put(m, "Wood", tube([(0, 0, 0), (0, 0, L)], 0.15, 8), smooth=True)
    put(m, "DarkWood", cyl(0.2, 0.9, 8, bevel=0.03), (0, 0, 0.6), smooth=True)
    put(m, "Iron", box(0.45, 0.42, 0.6, 0.05), (0, 0, L - 0.3))
    for sx in (-1, 1):
        put(m, "Iron", tube([(0, 0, L - 0.3), (sx * 0.9, 0, L - 0.25), (sx * 1.6, 0, L - 0.55), (sx * 1.95, 0, L - 0.95)], 0.17, 7), smooth=True)
        put(m, "Steel", cyl(0.17, 0.4, 7, r2=0.01), (sx * 2.02, 0, L - 1.12), (0, math.radians(sx * -150), 0), smooth=True)
    TARGET[m] = (4.4, 0.5, L + 0.1)
    NOTES[m] = "Кирка 4.4 studs. Tool: Handle = Pickaxe_Wood, хват на z≈0.6."

# ================================================================ 6. Суп в миске
def soup():
    m = "Soup"
    put(m, "LightWood", cyl(0.6, 0.7, 18, r2=1.0, bevel=0.05), (0, 0, 0.35), smooth=True)
    put(m, "DarkWood", torus(1.0, 0.07, 22, 6), (0, 0, 0.7), smooth=True)
    put(m, "Soup", cyl(0.93, 0.06, 20), (0, 0, 0.72), smooth=True)
    for i in range(6):
        a = i * 1.1
        rr = 0.25 + 0.45 * ((i * 37) % 10) / 10
        put(m, "Carrot" if i % 2 else "Green", box(0.16, 0.16, 0.1, 0.03), (math.cos(a) * rr, math.sin(a) * rr, 0.77), (0, 0, a))
    put(m, "Steel", tube([(0.3, 0.1, 0.8), (0.8, 0.3, 0.9), (1.4, 0.55, 1.25)], 0.06, 6), smooth=True)
    put(m, "Steel", sphere(0.2, 10, 6, (1, 0.7, 0.3)), (0.32, 0.1, 0.8), smooth=True)
    TARGET[m] = (2.6, 2.2, 1.3)
    NOTES[m] = "Миска супа. Пар — частицы ParticleEmitter на Soup_Soup."

# ================================================================ 7. Металлолом (кучка)
def scrap():
    m = "Scrap"
    put(m, "Rust", box(1.6, 1.0, 0.12, 0.03), (0, 0, 0.3), (0.2, 0.1, 0.4))
    put(m, "Iron", cyl(0.6, 0.18, 6), (0.5, 0.3, 0.2), (0.1, 0.25, 0))
    put(m, "Iron", torus(0.38, 0.1, 6, 4), (0.5, 0.3, 0.36), (0.1, 0.25, 0))
    put(m, "Steel", tube([(-0.8, -0.3, 0.15), (-0.2, -0.2, 0.55), (0.4, -0.5, 0.35)], 0.1, 6), smooth=True)
    put(m, "Rust", box(0.5, 0.5, 0.5, 0.04), (-0.4, 0.4, 0.3), (0.3, 0.5, 0.2))
    put(m, "Steel", cyl(0.12, 1.0, 6), (0.1, -0.2, 0.55), (math.pi / 2, 0, 0.8))
    for i in range(3):
        put(m, "Iron", cyl(0.12, 0.12, 6), (-0.7 + i * 0.35, -0.6, 0.12))
    TARGET[m] = (2.0, 1.6, 0.9)
    NOTES[m] = "Металлолом (scrap) — кучка гаек, шестерёнки и обрезков."

# ================================================================ 8. Факел
def torch():
    m = "Torch"
    put(m, "Wood", cyl(0.14, 3.0, 8, r2=0.2), (0, 0, 1.5), smooth=True)
    put(m, "Rope", cyl(0.27, 0.5, 10), (0, 0, 3.05), smooth=True)
    put(m, "Iron", torus(0.27, 0.05, 12, 4), (0, 0, 2.82), smooth=True)
    put(m, "Ember", lumpy(sphere(0.32, 10, 6, (1, 1, 1.3)), 0.06, 3.0, 1.0, keep_bottom=False), (0, 0, 3.55), smooth=True)
    TARGET[m] = (0.6, 0.6, 3.6)
    NOTES[m] = "Факел: Fire + PointLight на Torch_Ember. Handle = Torch_Wood."

# ================================================================ 9. Термос
def thermos():
    m = "Thermos"
    put(m, "Red", cyl(0.42, 1.8, 18, bevel=0.06), (0, 0, 0.9), smooth=True)
    put(m, "Steel", cyl(0.44, 0.18, 18, bevel=0.03), (0, 0, 0.09), smooth=True)
    put(m, "Steel", cyl(0.44, 0.15, 18, bevel=0.03), (0, 0, 1.72), smooth=True)
    put(m, "Steel", cyl(0.3, 0.2, 14), (0, 0, 1.9), smooth=True)
    put(m, "Steel", cyl(0.4, 0.55, 18, r2=0.44, bevel=0.05), (0, 0, 2.27), smooth=True)   # крышка-кружка
    put(m, "White", cyl(0.43, 0.35, 18), (0, 0, 1.0), smooth=True)
    put(m, "Coal", tube([(0.42, 0, 1.45), (0.68, 0, 1.3), (0.68, 0, 0.6), (0.42, 0, 0.45)], 0.07, 6), smooth=True)
    TARGET[m] = (1.2, 0.9, 2.6)
    NOTES[m] = "Термос: греет. Белая полоса — место под иконку/наклейку."

# ================================================================ 10. Ремкомплект
def repair_kit():
    m = "RepairKit"
    W, D, H = 2.2, 1.2, 1.1
    put(m, "Red", box(W, D, H, 0.12, 3), (0, 0, H / 2))
    put(m, "Coal", box(W + 0.02, D + 0.02, 0.08), (0, 0, H * 0.72))
    put(m, "Iron", tube([(-0.5, 0, H), (-0.45, 0, H + 0.4), (0.45, 0, H + 0.4), (0.5, 0, H)], 0.08, 6), smooth=True)
    for sx in (-1, 1):
        put(m, "Steel", box(0.2, 0.14, 0.25, 0.03), (sx * 0.7, -D / 2 - 0.04, H * 0.72))
    # гаечный ключ на крышке-наклейке
    put(m, "White", box(0.9, 0.05, 0.5, 0.04), (0, -D / 2 - 0.02, H * 0.4))
    put(m, "Steel", box(0.55, 0.05, 0.1), (0, -D / 2 - 0.05, H * 0.4), (0, math.radians(35), 0))
    put(m, "Steel", torus(0.11, 0.035, 10, 4), (-0.24, -D / 2 - 0.06, H * 0.4 + 0.17), (math.pi / 2, 0, 0))
    TARGET[m] = (W, D, H + 0.5)
    NOTES[m] = "Ремкомплект: чинит сани. Ящичек с ручкой."

loot_crate(); loot_crate_open(); gift(); axe(); pickaxe(); soup(); scrap(); torch(); thermos(); repair_kit()
# ================================================================ 11–16. Лопата, банка фасоли, какао, шоколад, револьвер, винтовка
PI2 = math.pi / 2
PALETTE["Choc"] = ((74, 42, 26), "SmoothPlastic")
PALETTE["Cream"] = ((250, 236, 200), "SmoothPlastic")
PALETTE["Foil"] = ((225, 225, 230), "Foil")
PALETTE["GunMetal"] = ((62, 67, 76), "Metal")
PALETTE["Leather"] = ((122, 74, 44), "Leather")

def shovel():
    m = "Shovel"
    put(m, "Wood", sk.lathe([(0.12, 0.2), (0.15, 0.5), (0.13, 1.8), (0.15, 3.3)], 10), smooth=True)
    put(m, "DarkWood", sk.lathe([(0.17, 0.35), (0.2, 0.45), (0.2, 1.0), (0.17, 1.1)], 10, caps=False), smooth=True)
    put(m, "Wood", sk.tube([(-0.45, 0, 0.12), (0.45, 0, 0.12)], 0.14), smooth=True)                       # поперечная ручка
    put(m, "Iron", sk.lathe([(0.2, 2.95), (0.22, 3.1), (0.2, 3.5), (0.1, 3.75)], 10), smooth=True)        # тулейка
    def blade(u, v):                                                                                      # совок: заострён и вогнут
        x = (u - 0.5) * 2
        w = 0.78 if v < 0.62 else 0.78 * math.cos((v - 0.62) / 0.38 * PI2 * 0.96)
        return (x * w, -0.2 * (1 - x * x) * (1 - 0.6 * v) + 0.1 * v - 0.02, 3.42 + 2.1 * v)
    put(m, "Steel", sk.sheet(6, 8, blade, 0.06), smooth=True)
    for sx in (-1, 1):
        put(m, "Iron", sk.tube([(sx * 0.2, -0.06, 3.42), (sx * 0.8, 0.0, 3.42)], 0.07), smooth=True)      # упор для ноги
    TARGET[m] = (1.7, 0.5, 5.6)
    NOTES[m] = "Лопата: хват внизу, совок вверх."

def beans():
    m = "Beans"
    put(m, "Red", sk.lathe([(0.36, 0.07), (0.36, 0.22), (0.345, 0.25), (0.345, 0.63), (0.36, 0.66), (0.36, 0.81)], 18, caps=False), smooth=True)
    put(m, "Cream", sk.lathe([(0.352, 0.25), (0.366, 0.26), (0.366, 0.62), (0.352, 0.63)], 18, caps=False), smooth=True)
    put(m, "Steel", sk.lathe([(0.0, 0.03), (0.33, 0.03), (0.33, 0.0), (0.38, 0.01), (0.38, 0.06), (0.36, 0.08)], 18, caps=False), smooth=True)
    put(m, "Steel", sk.lathe([(0.36, 0.8), (0.38, 0.82), (0.38, 0.87), (0.34, 0.88), (0.33, 0.84), (0.26, 0.84), (0.24, 0.825), (0.0, 0.83)], 18, caps=False), smooth=True)
    put(m, "Steel", sk.torus(0.07, 0.018), (0.1, 0, 0.86), smooth=True)                                   # кольцо-открывашка
    for x, z, a in ((-0.09, 0.47, 0.5), (0.08, 0.5, -0.4), (0.0, 0.36, 0.1)):
        put(m, "Rust", sk.sphere(0.075, scale=(1, .45, .62)), (x, -math.sqrt(0.37 ** 2 - x * x), z), (0, a, 0), smooth=True)
    TARGET[m] = (0.76, 0.8, 0.88)
    NOTES[m] = "Банка фасоли."

def cocoa():
    m = "Cocoa"
    put(m, "Green", sk.lathe([(0.25, 0.0), (0.32, 0.03), (0.33, 0.1), (0.33, 1.02), (0.29, 1.12)], 18), smooth=True)
    for z in (0.16, 0.95):
        put(m, "Steel", sk.lathe([(0.325, z), (0.35, z + 0.02), (0.35, z + 0.07), (0.325, z + 0.09)], 18, caps=False), smooth=True)
    put(m, "Steel", sk.lathe([(0.3, 1.08), (0.25, 1.15), (0.25, 1.26)], 18, caps=False), smooth=True)
    put(m, "Red", sk.lathe([(0.28, 1.22), (0.31, 1.24), (0.3, 1.5), (0.26, 1.6), (0.0, 1.62)], 18), smooth=True)
    put(m, "Coal", sk.sweep_round(sk.smooth_pts([(0.3, 0, 0.9), (0.46, 0, 0.82), (0.48, 0, 0.55), (0.45, 0, 0.32), (0.3, 0, 0.26)]), sk.rsec(0.14, 0.07)), smooth=True)
    for k in range(3):                                                                                    # пар на этикетке
        put(m, "Cream", sk.tube([(-0.12 + k * 0.12 + 0.03 * math.sin(j * 1.7), -0.335, 0.42 + j * 0.09) for j in range(5)], 0.022), smooth=True)
    TARGET[m] = (0.85, 0.7, 1.62)
    NOTES[m] = "Термос с какао."

def chocolate():
    m = "Chocolate"
    put(m, "Choc", box(0.9, 0.74, 0.14, 0.03), (0, -0.33, 0.09))
    for x in (-0.29, 0, 0.29):
        for y in (-0.53, -0.19):
            b = box(0.25, 0.29, 0.09)
            for v in b.verts:
                if v.co.z > 0: v.co.x *= 0.74; v.co.y *= 0.78
            put(m, "Choc", b, (x, y, 0.19))
    put(m, "Red", box(0.95, 0.72, 0.21, 0.04), (0, 0.36, 0.105))
    put(m, "Gold", box(0.965, 0.2, 0.225, 0.04), (0, 0.42, 0.105))
    def foil(u, v):                                                                                       # рваный край фольги
        return ((u - 0.5) * 0.95, 0.02 - (0.07 + 0.05 * (round(u * 8) % 2)) * v, 0.205 + 0.03 * v)
    put(m, "Foil", sk.sheet(8, 1, foil, 0.015))
    put(m, "Foil", box(0.93, 0.08, 0.2), (0, 0.0, 0.1))
    TARGET[m] = (0.97, 1.43, 0.25)
    NOTES[m] = "Плитка шоколада, наполовину развёрнутая."

def revolver():
    m = "Revolver"
    AL = (PI2, 0, 0)
    put(m, "GunMetal", box(0.2, 0.28, 0.46, 0.05), (0, 0.36, 0.84)); put(m, "GunMetal", box(0.18, 0.72, 0.1, 0.03), (0, 0.08, 1.1))
    put(m, "GunMetal", box(0.18, 0.66, 0.12, 0.03), (0, 0.06, 0.62)); put(m, "GunMetal", box(0.2, 0.12, 0.5, 0.04), (0, -0.22, 0.86))
    put(m, "Steel", sk.lathe([(0.18, -0.2), (0.22, -0.16), (0.22, 0.16), (0.19, 0.2)], 12), (0, 0.04, 0.88), AL, smooth=True)
    for k in range(6):                                                                                    # долы барабана
        a = k * math.pi / 3 + math.pi / 6
        put(m, "Coal", sk.cyl(0.045, 0.26), (math.cos(a) * 0.205, -0.02, 0.88 + math.sin(a) * 0.205), AL, smooth=True)
    put(m, "GunMetal", sk.lathe([(0.1, -0.42), (0.085, -0.36), (0.085, 0.38), (0.1, 0.44)], 12), (0, -0.66, 0.97), AL, smooth=True)
    put(m, "Coal", sk.cyl(0.05, 0.03), (0, -1.1, 0.97), AL)
    put(m, "GunMetal", sk.cyl(0.05, 0.62), (0, -0.55, 0.84), AL, smooth=True)
    put(m, "GunMetal", box(0.05, 0.7, 0.05), (0, -0.66, 1.07)); put(m, "Gold", box(0.045, 0.08, 0.09), (0, -0.98, 1.12))
    put(m, "GunMetal", sk.sweep_round(sk.smooth_pts([(0, 0.46, 0.98), (0, 0.56, 1.1), (0, 0.64, 1.16)]), sk.rsec(0.08, 0.08)), smooth=True)
    put(m, "GunMetal", sk.tube([(0, 0.3, 0.6), (0, 0.26, 0.42), (0, 0.08, 0.38), (0, -0.06, 0.46), (0, -0.08, 0.6)], 0.032), smooth=True)
    put(m, "Coal", sk.tube([(0, 0.14, 0.6), (0, 0.1, 0.52), (0, 0.13, 0.44)], 0.028), smooth=True)
    put(m, "Wood", sk.sweep_round(sk.smooth_pts([(0, 0.42, 0.78), (0, 0.5, 0.5), (0, 0.62, 0.24), (0, 0.74, 0.04)]), sk.rsec(0.22, 0.32)), smooth=True)
    for sx in (-1, 1): put(m, "Gold", sk.dome(0.05, 0.02, 8), (sx * 0.11, 0.54, 0.42), (0, sx * PI2, 0), smooth=True)
    TARGET[m] = (0.5, 1.95, 1.2)
    NOTES[m] = "Револьвер: ствол в -Y."

def rifle():
    m = "Rifle"
    AL = (PI2, 0, 0)
    st = sk.sweep_round([(0, 2.2, 0.3), (0, 1.75, 0.36), (0, 1.2, 0.46), (0, 0.8, 0.52)], sk.rsec(0.26, 0.5), [1.12, 1.05, .8, .62])
    put(m, "Wood", st, smooth=True)
    put(m, "Coal", box(0.3, 0.1, 0.6, 0.04), (0, 2.22, 0.3))
    put(m, "Wood", sk.sweep_round([(0, 0.95, 0.5), (0, 1.02, 0.28), (0, 1.14, 0.06)], sk.rsec(0.2, 0.26)), smooth=True)
    put(m, "Wood", sk.sweep_round([(0, 0.3, 0.46), (0, -0.4, 0.46), (0, -1.2, 0.47), (0, -1.6, 0.52)], sk.rsec(0.26, 0.26), [1, 1, .9, .6]), smooth=True)
    put(m, "GunMetal", box(0.22, 1.15, 0.28, 0.06), (0, 0.28, 0.58))
    put(m, "GunMetal", sk.lathe([(0.1, -1.25), (0.1, -1.08), (0.06, -1.06), (0.065, 0.6), (0.1, 1.0)], 10), (0, -1.2, 0.64), (-PI2, 0, 0), smooth=True)
    put(m, "Coal", sk.cyl(0.045, 0.03), (0, -2.46, 0.64), AL)
    put(m, "GunMetal", box(0.04, 0.1, 0.12), (0, -2.2, 0.75))
    put(m, "Coal", sk.lathe([(0.0, -0.74), (0.11, -0.74), (0.14, -0.72), (0.14, -0.5), (0.09, -0.36), (0.09, 0.3), (0.125, 0.4), (0.125, 0.66), (0.0, 0.66)], 12), (0, 0.1, 0.9), AL, smooth=True)
    for y, r in ((-0.568, .112), (0.848, .118)):
        put(m, "Crystal", sk.cyl(r * .85, 0.015), (0, y, 0.9), AL)                                        # линзы
    for y in (-0.15, 0.4): put(m, "GunMetal", sk.lathe([(0.1, -0.05), (0.115, -0.03), (0.115, 0.03), (0.1, 0.05)], 12, caps=False), (0, y, 0.9), AL, smooth=True); put(m, "GunMetal", box(0.09, 0.1, 0.12), (0, y, 0.76))
    put(m, "Steel", sk.tube([(0.1, 0.55, 0.62), (0.3, 0.56, 0.58)], 0.035), smooth=True); put(m, "Steel", sk.sphere(0.065), (0.33, 0.56, 0.57), smooth=True)
    put(m, "GunMetal", sk.tube([(0, 0.72, 0.44), (0, 0.66, 0.26), (0, 0.36, 0.24), (0, 0.28, 0.44)], 0.032), smooth=True)
    put(m, "Coal", sk.tube([(0, 0.48, 0.44), (0, 0.45, 0.36), (0, 0.48, 0.28)], 0.028), smooth=True)
    strap = sk.smooth_pts([(-0.12, 1.9, 0.22), (-0.16, 1.2, 0.0), (-0.16, 0.2, -0.06), (-0.14, -0.8, 0.12), (-0.1, -1.4, 0.4)])
    put(m, "Leather", sk.sweep_round(strap, sk.rsec(0.04, 0.14, 0.01)), smooth=True)
    TARGET[m] = (0.6, 4.75, 1.2)
    NOTES[m] = "Винтовка с прицелом: ствол в -Y."
for f_ in (shovel, beans, cocoa, chocolate, revolver, rifle): f_()

finish("Items", "Items.blend")
