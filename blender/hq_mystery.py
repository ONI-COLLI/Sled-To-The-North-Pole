# Места с загадками и новые детали (раздел Mystery). Запуск: sh blender/fast_build.sh Mystery blender/hq_mystery.py 4
# 1 единица = 1 stud, низ на z = 0, перёд смотрит в -Y (к дороге). Размеры читает src/ServerStorage/PuzzleGen.luau.
# PartJet и PartHuskies — детали саней: начало координат как у раздела Sled (корма +Y, вперёд -Y, низ полозьев z = 0).
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hq import *
import kit
import sculpt as sc
from sculpt import ell, U, cut, facets, rough
V = Vector; PI = math.pi; R = math.radians; HP = PI / 2
PALETTE.update({
    "Stone": ((122, 130, 146), "Slate"), "StoneDark": ((86, 94, 110), "Slate"), "Rune": ((96, 226, 255), "Neon"), "Snow": ((246, 250, 255), "Snow"),
    "Concrete": ((150, 156, 164), "Concrete"), "ConcreteDark": ((112, 118, 128), "Concrete"), "Steel": ((92, 102, 116), "Metal"), "SteelDark": ((58, 66, 78), "Metal"), "Hazard": ((255, 196, 40), "Metal"),
    "RedPaint": ((206, 54, 48), "Metal"), "Olive": ((104, 116, 76), "Metal"), "Sack": ((176, 156, 116), "Fabric"), "Brass": ((230, 180, 84), "Metal"),
    "IceWall": ((160, 216, 250), "Ice"), "CoalBed": ((46, 42, 44), "Slate"), "Ember": ((255, 120, 40), "Neon"),
    "Orange": ((236, 120, 44), "Metal"), "White": ((240, 244, 248), "Metal"), "Glass": ((110, 190, 226), "Glass"), "LampOff": ((92, 60, 58), "SmoothPlastic"), "Screen": ((70, 230, 150), "Neon"),
    "PagePaper": ((244, 230, 192), "SmoothPlastic"), "Ink": ((96, 74, 60), "SmoothPlastic"), "Wax": ((196, 40, 44), "SmoothPlastic"), "Rope": ((206, 178, 128), "Fabric"),
    "RawMeat": ((196, 62, 60), "SmoothPlastic"), "Fat": ((250, 222, 206), "SmoothPlastic"), "BoneW": ((246, 238, 218), "SmoothPlastic"), "Battery": ((40, 46, 58), "SmoothPlastic"), "BattBlue": ((52, 140, 236), "SmoothPlastic"),
    "JetCore": ((255, 170, 70), "Neon"), "Meteor": ((56, 48, 60), "Basalt"), "MeteorGlow": ((190, 92, 255), "Neon"), "RedCloth": ((206, 44, 52), "Fabric")})
for k in ("Rune", "Ember", "Screen", "JetCore", "MeteorGlow"): EMISSIVE.add(k)
RU = {}
def quat(d): return V(d).normalized().to_track_quat('Z', 'Y').to_euler()
def bar(m, mat, a, b, r, n=10, r2=None):
    a, b = V(a), V(b); L = (b - a).length; r2 = r2 or r; e = min(r, r2) * .25; P(m, mat, sk.lathe([(r - e, 0), (r, e), (r2, L - e), (r2 - e, L)], n), a, quat(b - a), ax=2)
def bx(m, mat, sx, sy, sz, loc, rot=(0, 0, 0), r=.12): P(m, mat, rbox(sx, sy, sz, r), loc, rot)
def bolts(m, mat, pts, d, r=.16):
    for p in pts: P(m, mat, rivet(r, 8), p, quat(d))
def pad(m, sx, sy, h, loc=(0, 0, -.25), seed=2.0, n=20): P(m, "Snow", snow_pad(sx, sy, h, seed, n), loc)
def cap(m, x0, x1, y, z, w=1.0, h=.6, seed=1): P(m, "Snow", snow_pad(abs(x1 - x0), w, h, seed, 14), ((x0 + x1) / 2, y, z))
def slab(m, mat, sx, sy, sz, loc, seed=1, rot=(0, 0, 0)):
    """тёсаный камень: коробка со сдвинутыми углами"""
    q = random.Random(seed); bm = kit.box(sx, sy, sz, .09 * min(sx, sy, sz), 1); f = {}
    for v in bm.verts:
        k = tuple(int(c > 0) for c in v.co); o = f.setdefault(k, V((q.uniform(-1, 1) * sx, q.uniform(-1, 1) * sy, q.uniform(-1, 1) * sz)) * .035); v.co += o
    P(m, mat, bm, loc, rot)

# ---------------------------------------------------------------- руны: знаки из полос в плоскости XZ (y — вперёд, к зрителю -Y)
def glyph(m, kind, c, s, mat="Rune", t=.16):
    """A солнце, B снежинка, C горы, D луна"""
    c = V(c)
    def ln(x0, z0, x1, z1, w=.16):
        d = V((x1 - x0, 0, z1 - z0)); L = d.length * s; P(m, mat, kit.box(L, t, w * s), c + V(((x0 + x1) / 2 * s, 0, (z0 + z1) / 2 * s)), (0, -math.atan2(d.z, d.x), 0))
    if kind == "A":
        P(m, mat, plate([(.42 * s * math.cos(PI * k / 7), .42 * s * math.sin(PI * k / 7)) for k in range(14)], t, None, .02), c)
        for k in range(8): a = PI * k / 4; ln(.58 * math.cos(a), .58 * math.sin(a), .98 * math.cos(a), .98 * math.sin(a))
    if kind == "B":
        for k in range(3): a = PI * k / 3 + HP; ln(-math.cos(a), -math.sin(a), math.cos(a), math.sin(a), .14)
        for k in range(6):
            a = PI * k / 3 + HP; b = V((.58 * math.cos(a), 0, .58 * math.sin(a)))
            for q in (-1, 1): ln(b.x, b.z, b.x + .32 * math.cos(a + q * .8), b.z + .32 * math.sin(a + q * .8), .12)
    if kind == "C":
        for x, h in ((-.38, 1.05), (.42, .72)): ln(x - h * .55, -.55, x, -.55 + h); ln(x, -.55 + h, x + h * .55, -.55)
        ln(-1, -.6, 1, -.6)
    if kind == "D":
        o = [(math.cos(a) * .9, math.sin(a) * .9) for a in [R(50 + 260 * k / 14) for k in range(15)]] + [(.45 + math.cos(a) * .72, math.sin(a) * .72) for a in [R(285 - 210 * k / 12) for k in range(13)]]
        P(m, mat, plate([(x * s, z * s) for x, z in o], t, None, .02), c)
def rune_stones():
    for i, k in enumerate("ABCD"):
        m = "RuneStone" + k; q = random.Random(i); n = 8; W, D, H = 4.4, 2.5, 9.2 + i * .5
        def sec(kw, z, dx=0): return [(dx + W / 2 * kw * (.75 if j in (1, 2, 5, 6) and False else 1) * x, D / 2 * kw * y, z + q.uniform(-.12, .12)) for j, (x, y) in enumerate(((-1, -.55), (-.7, -1), (.7, -1), (1, -.55), (1, .55), (.7, 1), (-.7, 1), (-1, .55)))]
        P(m, "Stone", loft([sec(1.12, -.8), sec(1.05, 1.2), sec(.98, H * .62), sec(.84, H * .88, .1), sec(.5, H, .25)]))
        P(m, "StoneDark", plate([(1.5 * math.cos(PI * j / 9), 1.5 * math.sin(PI * j / 9)) for j in range(18)], .2, None, .06), (0, -1.28, 5.2)); glyph(m, k, (0, -1.42, 5.2), 1.25)
        P(m, "Snow", snow_pad(2.6, 1.7, .6, i + 1, 12), (.2, 0, H - .25)); pad(m, 8, 6.6, 1.1, seed=i + 2)
        for j in range(3): a = q.uniform(0, 6.28); slab(m, "StoneDark", 1.3, 1.1, .9, (3 * math.cos(a), 2.5 * math.sin(a), .3), j, (0, 0, a))
        RU[m] = "Рунный камень"
        m = "RuneSign" + k; slab(m, "StoneDark", 2.5, .5, 2.5, (0, 0, 1.25), i); glyph(m, k, (0, -.32, 1.25), .92, t=.12); RU[m] = "Табличка с руной"
    m = "RuneAltar"
    for r, h, z, mat in ((6.2, .8, 0, "StoneDark"), (4.6, .8, .8, "Stone")): P(m, mat, sk.lathe([(r, 0), (r, h - .15), (r - .15, h), (0, h)], 12, caps=False), (0, 0, z - .1))
    slab(m, "Stone", 4.2, 2.2, 2.4, (0, .4, 2.6), 3); slab(m, "StoneDark", 5, 3, .6, (0, .4, 4.0), 4); P(m, "Rune", ring(3.7, .1, 32, 4), (0, 0, 1.52)); pad(m, 16, 15, .7, seed=4); RU[m] = "Алтарь рун"
    m = "RuneWall"      # стена, на которую вешают четыре таблички-подсказки (центры x = -4.8, -1.6, 1.6, 4.8; z = 2.4)
    for i, (x, h) in enumerate(((-5.6, 7), (-1.9, 8.2), (1.9, 7.6), (5.6, 6.2))): slab(m, "Stone", 3.7, 1.7, h, (x, .7, h / 2 - .4), i + 5)
    slab(m, "StoneDark", 15, 2.6, .9, (0, .5, .3), 9); cap(m, -7, 0, .7, 7.2, 1.9, .7, 2); cap(m, .2, 7.2, .7, 6.4, 1.9, .7, 3); pad(m, 18, 6.5, 1, seed=6); RU[m] = "Стена с подсказкой"

# ---------------------------------------------------------------- бункер
def bunker():
    m = "Bunker"        # вход 10 x 9.4 в центре фасада, комната 18 x 15 за ним
    for s in (-1, 1):
        bx(m, "Concrete", 9, 3, 13, (s * 9.5, -8.5, 6), r=.35); bx(m, "ConcreteDark", 1.3, 3.8, 10.4, (s * 5.7, -8.7, 4.8), r=.2)
        bx(m, "Concrete", 2.4, 17, 11.6, (s * 11.2, 1.2, 5.4), r=.3); P(m, "Concrete", loft([[(s * 14, y, z) for y, z in ((-9.6, -1), (-7.4, -1), (-7.4, 11), (-9.6, 11))], [(s * 20, y, z) for y, z in ((-13.6, -1), (-11.4, -1), (-11.4, 4), (-13.6, 4))]]))
        bx(m, "Hazard", .9, .3, 9.4, (s * 5.7, -10.7, 4.8), r=.06)
        for k in range(5): bx(m, "SteelDark", .96, .34, .8, (s * 5.7, -10.72, 1.2 + k * 1.9), (0, s * .6, 0), .05)
        for i in range(4):
            for j in range(3 - i // 2): P(m, "Sack", sk.sphere(1, 12, 7) if False else rbox(2.5, 1.3, .8, .32, 2), (s * (13.4 + j * 2.4 + (i % 2) * 1.1), -14.4 + j * -.25, .35 + i * .74), (0, 0, s * .1 * j))
        bar(m, "SteelDark", (s * 9, -9.9, 10.4), (s * 9, -11.2, 10.4), .16); P(m, "Hazard", sk.lathe([(.3, 0), (.85, .5), (.9, .8), (0, .8)], 14, caps=False), (s * 9, -11.2, 10.5), (PI, 0, 0))
    bx(m, "Concrete", 28, 3.4, 4, (0, -8.5, 11.8), r=.35); bx(m, "ConcreteDark", 12.8, 3.9, 1.2, (0, -8.7, 10), r=.2); bx(m, "Concrete", 25, 19, 1.8, (0, 0, 12), r=.3); bx(m, "Concrete", 24, 2.2, 12, (0, 9.4, 5.4), r=.3)
    bx(m, "ConcreteDark", 21, 18, .8, (0, 0, -.1), r=.08); bx(m, "SteelDark", 11, 1.6, .3, (0, -8.6, .3), r=.05)
    P(m, "Snow", snow_pad(33, 25, 4.6, 3, 26), (0, 1.5, 12.4)); pad(m, 44, 32, 1.0, (0, 0, -.7), 5, 26)
    bar(m, "Steel", (6.5, 5, 13), (6.5, 5, 20), .7, 12); P(m, "SteelDark", sk.lathe([(1.4, 0), (1.5, .3), (.3, 1.2), (0, 1.25)], 14), (6.5, 5, 19.8)); bar(m, "SteelDark", (-7, 4, 13), (-7, 4, 25), .22, 8, .1)
    for z, w in ((19, 3), (21, 2.3), (23, 1.5)): bar(m, "SteelDark", (-7 - w, 4, z), (-7 + w, 4, z), .1, 6)
    for x in (-6, 0, 6): bar(m, "Steel", (x, -6.8, 10.7), (x, 8, 10.7), .3, 8)
    bx(m, "Olive", 5.4, 3, 3.2, (-6.6, 6.4, 1.9), r=.15); bx(m, "Olive", 3, 2.8, 2.4, (-6.9, 6.4, 4.7), (0, 0, .1), .15); bx(m, "Steel", 6, 2.6, .3, (6.4, 6.6, 3.4), r=.06)
    for x in (3.7, 9.1): bx(m, "SteelDark", .3, 2.4, 3.2, (x, 6.6, 1.8), r=.05)
    bx(m, "SteelDark", 2.6, .8, 1.9, (6.2, 7.3, 4.6), r=.12); bx(m, "Screen", 2.1, .1, 1.4, (6.2, 6.87, 4.65), r=.03); RU[m] = "Старый бункер с кодовой дверью"
    m = "BunkerDoor"
    bx(m, "Steel", 10, .9, 9.4, (0, 0, 4.7), r=.2); bx(m, "SteelDark", 8.8, 1.2, .8, (0, 0, 8.2), r=.1); bx(m, "SteelDark", 8.8, 1.2, .8, (0, 0, 1.2), r=.1)
    for s in (-1, 1): bx(m, "SteelDark", .8, 1.2, 6.4, (s * 4, 0, 4.7), r=.1); bolts(m, "Brass", [(s * 4, -.6, z) for z in (2, 3.8, 5.6, 7.4)], (0, -1, 0), .2)
    P(m, "RedPaint", ring(1.5, .22, 24, 8), (0, -1.1, 6.0), (HP, 0, 0)); bar(m, "RedPaint", (0, -.4, 6.0), (0, -1.25, 6.0), .36, 12)
    for k in range(3): a = PI * k / 3; bar(m, "RedPaint", (-1.45 * math.cos(a), -1.1, 6 - 1.45 * math.sin(a)), (1.45 * math.cos(a), -1.1, 6 + 1.45 * math.sin(a)), .13, 8)
    bx(m, "Hazard", 4.9, .4, 1.9, (0, -.55, 2.9), r=.12); bx(m, "SteelDark", 4.5, .3, 1.5, (0, -.68, 2.9), r=.06); RU[m] = "Дверь бункера: три колеса с цифрами встают на панель x = -1.4, 0, 1.4, z = 2.9"

# ---------------------------------------------------------------- святилище со льдом и жаровни
def shrine():
    m = "Shrine"        # ниша 12 x 10 закрыта стеной льда (ShrineIce)
    for s in (-1, 1):
        for i in range(5): slab(m, "Stone" if i % 2 else "StoneDark", 4.2 - i * .12, 4.2 - i * .12, 2.7, (s * 8.4, -4, 1.0 + i * 2.6), i + (s > 0) * 7)
        slab(m, "StoneDark", 5, 5, 1.0, (s * 8.4, -4, 13.9), 3); slab(m, "Stone", 3, 11, 12, (s * 8, 3.5, 5.6), 5 + s); cap(m, s * 8.4 - 2.4, s * 8.4 + 2.4, -4, 14.2, 4.8, .9, 3 + s)
    slab(m, "Stone", 21.5, 4.6, 2.6, (0, -4, 15.4), 9); slab(m, "Stone", 18, 2.6, 13, (0, 9, 5.8), 11); slab(m, "StoneDark", 18, 14, 1.8, (0, 3.6, 12.9), 12); slab(m, "StoneDark", 22, 16, 1.2, (0, 1.6, 0), 13)
    P(m, "Stone", loft([[(x, y, 16.6) for x, y in ((-9, -5.9), (9, -5.9), (9, -2), (-9, -2))], [(x, y, 21) for x, y in ((-.6, -5.2), (.6, -5.2), (.6, -2.6), (-.6, -2.6))]])); glyph(m, "B", (0, -6.0, 18.0), 1.15)
    P(m, "Snow", snow_pad(20, 14, 2.2, 4, 20), (0, 4, 13.6)); pad(m, 32, 26, 1.0, (0, 1, -.5), 6, 24)
    slab(m, "Stone", 5, 3, 2.8, (0, 5, 1.8), 14); RU[m] = "Замёрзшее святилище"
    m = "ShrineIce"; f = facets(sc.rbox((0, 0, 6.2), (6.6, 1.6, 6.6), .5), .7, .3, 21)
    bm = sc.mesh_bm(f, (-8, -3, -.8), (8, 3, 14), 700, .26, .15); P(m, "IceWall", bm); pad(m, 14, 5, 1.0, seed=3); RU[m] = "Стена льда: тает, когда горят все жаровни"
    m = "Brazier"
    for k in range(3): a = 2 * PI * k / 3 + HP; bar(m, "SteelDark", (1.5 * math.cos(a), 1.5 * math.sin(a), 0), (.75 * math.cos(a), .75 * math.sin(a), 3.6), .16, 8); P(m, "SteelDark", sk.sphere(.26, 8, 6), (1.5 * math.cos(a), 1.5 * math.sin(a), .15))
    P(m, "SteelDark", ring(.95, .09, 18, 6), (0, 0, 2.2)); P(m, "Steel", sk.lathe([(.7, 0), (1.35, .5), (1.75, 1.3), (1.85, 1.5), (1.7, 1.55), (1.55, 1.3), (0, 1.0)], 18), (0, 0, 3.2)); P(m, "Brass", ring(1.82, .1, 24, 6), (0, 0, 4.72))
    for i in range(7): a = i * 2.4; P(m, "CoalBed", kit.ico(.42, 1), (.32 * math.sqrt(i) * 1.3 * math.cos(a), .32 * math.sqrt(i) * 1.3 * math.sin(a), 4.45))
    pad(m, 4.6, 4.4, .5, seed=2, n=12); RU[m] = "Жаровня"

# ---------------------------------------------------------------- склеп с плитами
def vault():
    m = "Vault"         # проём 9 x 9 под плиту-ворота
    for s in (-1, 1):
        slab(m, "Stone", 4.4, 4.4, 12, (s * 6.8, -5, 5.4), 3 + s); slab(m, "StoneDark", 5.2, 5.2, 1.1, (s * 6.8, -5, 11.8), 5 + s); slab(m, "Stone", 3, 12, 10.6, (s * 7.4, 3.2, 4.8), 7 + s)
        glyph(m, "C" if s < 0 else "D", (s * 6.8, -7.3, 6.6), 1.2)
    slab(m, "Stone", 19, 4.6, 2.8, (0, -5, 13.6), 11); slab(m, "Stone", 17, 2.6, 11, (0, 9.4, 5), 12); slab(m, "StoneDark", 18, 15, 1.7, (0, 3, 11), 13); slab(m, "StoneDark", 20, 17, 1.1, (0, 1.4, 0), 14)
    P(m, "Snow", snow_pad(22, 18, 4.4, 3, 22), (0, 3.5, 11.6)); cap(m, -9, 9, -5, 14.8, 4.6, 1.0, 5); pad(m, 32, 26, 1.0, (0, 1, -.5), 3, 24); slab(m, "Stone", 5, 3, 2.6, (0, 5.6, 1.7), 15); RU[m] = "Склеп: ворота держат две нажимные плиты"
    m = "VaultGate"; slab(m, "StoneDark", 9.4, 1.6, 9.8, (0, 0, 4.7), 21); bx(m, "Stone", 7.6, .4, 7.8, (0, -.75, 4.7), r=.18); glyph(m, "A", (0, -1.0, 4.9), 2.5, t=.2)
    for s in (-1, 1): bolts(m, "Brass", [(s * 4.1, -.85, z) for z in (1.4, 4.7, 8)], (0, -1, 0), .3)
    RU[m] = "Каменные ворота"
    m = "PressPlate"; P(m, "StoneDark", rbox(7, 7, .7, .15), (0, 0, .1)); RU[m] = "Нажимная плита: рамка"
    m = "PressPad"; P(m, "Stone", rbox(5.6, 5.6, .7, .14), (0, 0, .35)); P(m, "Rune", ring(1.7, .12, 24, 4), (0, 0, .7)); glyph_flat(m, 1.1); RU[m] = "Нажимная плита: середина, уходит вниз"
def glyph_flat(m, s):
    for k in range(3): a = PI * k / 3; P(m, "Rune", kit.box(2 * s, .18, .1), (0, 0, .72), (0, 0, a))

# ---------------------------------------------------------------- полярная станция
def lab():
    m = "PolarLab"      # модуль на лыжах, вход 6 x 8 спереди, комната 20 x 11
    o = [(-6.5, 1.8), (6.5, 1.8), (8, 3.6), (8, 9.8), (6.5, 11.6), (-6.5, 11.6), (-8, 9.8), (-8, 3.6)]
    def shell(x0, x1, mat, k=1.0): P(m, mat, loft([[(x, y * k, 6.7 + (z - 6.7) * k) for y, z in o] for x in (x0, x1)]))
    for a, b in ((-14.3, -13.3), (13.3, 14.3)): shell(a, b, "Orange", 1.0)
    for y0, z0, y1, z1 in ((-6.5, 1.8, 6.5, 1.8), (6.5, 1.8, 8, 3.6), (8, 3.6, 8, 9.8), (8, 9.8, 6.5, 11.6), (6.5, 11.6, -6.5, 11.6), (-6.5, 11.6, -8, 9.8)):
        L = math.hypot(y1 - y0, z1 - z0); P(m, "White" if abs(z1 - z0) > 0 or z0 > 5 else "Steel", rbox(27, L + .2, .6, .1), (0, (y0 + y1) / 2, (z0 + z1) / 2), (math.atan2(z1 - z0, y1 - y0), 0, 0))
    for s in (-1, 1): bx(m, "White", 10, .6, 6.4, (s * 8.4, -8, 6.7), r=.1); P(m, "White", rbox(10, 2.5, .6, .1), (s * 8.4, -7.25, 2.7), (math.atan2(-1.8, 1.5), 0, 0))
    for x in (-9.5, 9.5): bx(m, "Orange", 4.4, .8, 3.0, (x, -8.1, 7.2), r=.3); bx(m, "Glass", 3.6, .9, 2.2, (x, -8.12, 7.2), r=.2)
    for s in (-1, 1): bx(m, "Orange", .7, 1.0, 8.4, (s * 3.3, -8, 6), r=.12)
    bx(m, "Orange", 7.3, 1.0, .7, (0, -8, 10.3), r=.12)
    for x in (-7, 0, 7): bx(m, "Orange", .5, 13.4, .5, (x, 0, 11.9), r=.1)
    for i in range(4): bx(m, "Steel", 6, 1.3, .3, (0, -9.0 - i * 1.2, 1.7 - i * .5), r=.05)
    for s in (-1, 1):
        for x in (-10, 10): bar(m, "SteelDark", (x, s * 5, -.4), (x, s * 5, 2), .45, 10); bx(m, "SteelDark", 6, 1.8, .4, (x, s * 5, .1), r=.15)
    P(m, "White", sk.lathe([(0, 0), (1.6, .25), (2.9, 1.0), (3.6, 2.1), (3.5, 2.15), (2.7, 1.2), (0, .5)], 24, caps=False), (8, 2, 14.6), (R(-50), 0, .4)); bar(m, "SteelDark", (8, 2, 11.8), (8, 2, 14.8), .3, 10); bar(m, "RedPaint", (-9, 3, 11.8), (-9, 3, 22), .16, 8, .08); P(m, "Ember", sk.sphere(.4, 10, 7), (-9, 3, 22.2))
    P(m, "Snow", snow_pad(26, 12, 1.4, 5, 22), (0, .5, 11.8)); pad(m, 40, 26, 1.0, (0, -1, -.5), 2, 24)
    bx(m, "Steel", 9, 2.6, .35, (-7.6, 6, 5.0), r=.06); bx(m, "SteelDark", 2.4, .5, 1.8, (-8.6, 6.4, 6.4), r=.1); bx(m, "Screen", 2, .1, 1.4, (-8.6, 6.1, 6.45), r=.03); bx(m, "White", 4, 2.4, 7, (10.6, 5.8, 5.6), r=.2)
    for x in (-11.6, -3.6): bx(m, "SteelDark", .3, 2.2, 3, (x, 6, 3.4), r=.05)
    RU[m] = "Полярная станция: щит с рычагами у входа"
    m = "PowerPanel"    # лампы x = -2.7..2.7 (4 шт.), z = 5.6; рычаги под ними, z = 3.6
    bx(m, "Steel", 8, 1, 5.6, (0, 0, 4.4), r=.16); bx(m, "Hazard", 8.3, .8, .6, (0, 0, 7.3), r=.1); bx(m, "SteelDark", 7.2, .3, 4.6, (0, -.45, 4.4), r=.08)
    for s in (-1, 1): bx(m, "SteelDark", .5, .5, 3.4, (s * 3.4, 0, .8), r=.06)
    for x in (-2.7, -.9, .9, 2.7): P(m, "Brass", ring(.52, .1, 18, 6), (x, -.62, 5.6), (HP, 0, 0)); bx(m, "Steel", .5, .16, 1.7, (x, -.64, 3.5), r=.05)
    pad(m, 11, 4.6, .7, seed=3, n=14); RU[m] = "Щит: 4 лампы и 4 рычага"
    m = "PanelLever"; P(m, "SteelDark", sk.sphere(.3, 10, 7), (0, 0, 0)); bar(m, "Steel", (0, 0, 0), (0, -1.1, 0), .12, 8); P(m, "RedPaint", sk.sphere(.3, 12, 8), (0, -1.2, 0)); RU[m] = "Рычаг щита"

# ---------------------------------------------------------------- мелочи
def small():
    m = "JournalPage"; q = random.Random(2)
    for i, (x, y, a) in enumerate(((0, 0, .1), (.12, .1, -.25))): P(m, "PagePaper", rbox(1.5, 2.0, .06, .02), (x, y, .1 + i * .07), (.02 * i, 0, a))
    for k in range(6): P(m, "Ink", kit.box(1.0 if k < 5 else .6, .07, .02), (.12 + .03 * k * .2, .72 - k * .24, .215), (0, 0, -.25))
    P(m, "Wax", sk.lathe([(.22, 0), (.24, .05), (.12, .1), (0, .1)], 12, caps=False), (.5, -.6, .19)); RU[m] = "Страница дневника"
    m = "Stash"         # лисий тайник: сундучок в снегу
    P(m, "Wood", rbox(3.4, 2.2, 1.6, .1), (0, 0, .9), ax=0); P(m, "DarkWood", loft([[(x, 1.12 * math.cos(a), 1.7 + .75 * math.sin(a)) for a in [PI * k / 8 for k in range(9)]] for x in (-1.72, 1.72)]), ax=0)
    for x in (-1.2, 1.2): bx(m, "Brass", .3, 2.36, 1.7, (x, 0, .92), r=.05); P(m, "Brass", loft([[(xx, 1.2 * math.cos(a), 1.72 + .82 * math.sin(a)) for a in [PI * k / 8 for k in range(9)]] for xx in (x - .15, x + .15)]))
    bx(m, "Brass", .7, .25, .8, (0, -1.2, 1.6), r=.06); pad(m, 7, 5.6, .8, seed=3, n=16); RU[m] = "Тайник"
    m = "Meteor"; f = facets(ell((0, 0, 2.4), (3.4, 3.1, 2.9)), .7, .6, 31); nz = sc._Noise(12); np = sc.np
    g = lambda Q: np.maximum(f(Q) + .35 * np.clip(1 - np.abs(nz(Q, .8)) / .3, 0, 1), -.4 - Q[:, 2])
    for mt, bm in sc.build(g, (-4.6, -4.2, -.5), (4.6, 4.2, 6), 800, .13, lambda c, n: "MeteorGlow" if abs(float(nz(np.array([tuple(c)]), .8)[0])) < .14 else "Meteor", 1).items():
        for q_ in bm.faces: q_.smooth = True
        kit.put(m, mt, bm, smooth=True)
    RU[m] = "Метеорит"
    m = "Meat"; P(m, "RawMeat", sk.lathe([(0, -.75), (.42, -.62), (.66, -.2), (.62, .25), (.36, .6), (.2, .72), (0, .74)], 16, caps=False), (0, 0, .62), (HP, 0, 0)); P(m, "Fat", ring(.6, .1, 18, 6), (0, -.1, .62), (HP, 0, 0))
    bar(m, "BoneW", (0, .5, .62), (0, 1.35, .62), .13, 8)
    for s in (-1, 1): P(m, "BoneW", sk.sphere(.2, 10, 7), (s * .13, 1.42, .62))
    RU[m] = "Мясо"
    m = "Battery"; P(m, "Battery", rbox(1.7, 1.1, 1.3, .1), (0, 0, .65)); P(m, "BattBlue", rbox(1.74, 1.14, .5, .08), (0, 0, .7)); P(m, "Battery", rbox(1.62, 1.02, .2, .05), (0, 0, 1.35))
    for s in (-1, 1): P(m, "Brass", sk.lathe([(.16, 0), (.16, .2), (.1, .26), (0, .26)], 12, caps=False), (s * .5, 0, 1.42))
    P(m, "Hazard", plate([(-.12, -.02), (.1, .05), (.02, .05), (.12, .3), (-.1, .0), (-.02, .0)][::-1], .06, None, .005), (0, -.6, .6)); P(m, "SteelDark", rod([(-.75, 0, 1.4), (-.6, 0, 1.85), (.6, 0, 1.85), (.75, 0, 1.4)], .07, 8, 4)); RU[m] = "Аккумулятор"
    m = "BigShard"; P(m, "IceWall", loft([[(1.1 * k * math.cos(PI * i / 3), 1.1 * k * math.sin(PI * i / 3), z) for i in range(6)] for k, z in ((.1, -2.2), (.9, -.8), (1, .4), (.08, 2.6))])); RU[m] = "Осколок льда: бросает голем"

# ---------------------------------------------------------------- детали саней (y назад, корма 13; крепление кормы как у PartEngine)
def jet():
    m = "PartJet"; c = V((0, 13.2, 6.0)); E = (HP, 0, 0)
    L = lambda prof, n=28, mat="Steel": P(m, mat, sk.lathe(prof, n, caps=False), c, (-HP, 0, 0))   # ось lathe -> +Y (назад)
    L([(1.45, -3.0), (1.72, -2.9), (1.9, -2.5), (1.95, -1.6), (1.95, 1.2), (1.75, 2.2), (1.35, 3.0), (1.22, 3.0), (1.5, 2.0), (1.5, 1.4)], mat="Orange"); L([(1.5, -2.95), (1.42, -2.2), (1.42, -1.4), (0, -1.4)], mat="SteelDark")
    for y, r in ((-1.9, 1.99), (-.2, 2.0), (1.1, 1.99)): L([(r - .1, y - .16), (r + .05, y - .12), (r + .05, y + .12), (r - .1, y + .16)], mat="White")
    L([(0, -2.95), (.3, -2.8), (.5, -2.3), (.52, -1.8), (0, -1.8)], 16, "Brass")
    for k in range(12): a = 2 * PI * k / 12; P(m, "Steel", kit.box(.9, .06, .3), c + V((.95 * math.cos(a), -2.0, .95 * math.sin(a))), (.0, -a, 0) if False else (R(35) * 0, -a, 0))
    L([(1.28, 2.4), (.9, 2.6), (0, 2.6)], 20, "JetCore"); L([(.75, 1.6), (.62, 2.7), (.2, 3.5), (0, 3.6)], 16, "SteelDark")
    for s in (-1, 1):
        P(m, "Orange", loft([[(s * x, 13.2 + y, 6 + z) for y, z in ((-1.4, -.12), (1.3, -.1), (1.3, .1), (-1.4, .12))] for x, in ((1.85,),)] + [[(s * 3.3, 13.2 + y, 6.5 + z) for y, z in ((.1, -.07), (1.6, -.06), (1.6, .06), (.1, .07))]]))
        bar(m, "SteelDark", (s * 1.2, 12.3, 4.6), (s * 1.8, 12.0, 2.6), .2, 10); bar(m, "SteelDark", (s * 1.2, 14.0, 4.6), (s * 1.8, 13.2, 2.6), .2, 10); bx(m, "SteelDark", .8, 2.0, .3, (s * 1.8, 12.6, 2.5), r=.06)
        bolts(m, "Brass", [(s * 1.8, y, 2.66) for y in (11.9, 13.3)], (0, 0, 1), .13)
        P(m, "RedPaint", sk.lathe([(0, -1.1), (.4, -1.0), (.5, -.8), (.5, .8), (.4, 1.0), (0, 1.1)], 14, caps=False), (s * 1.15, 12.6, 3.6), E); P(m, "Rope", rod([(s * 1.15, 11.6, 3.9), (s * 1.5, 11.0, 4.5), (s * 1.5, 11.6, 5.2)], .09, 6))
    P(m, "Orange", loft([[(x, 13.2 + y, 7.85) for x, y in ((-.12, -1.2), (.12, -1.2), (.12, 1.4), (-.12, 1.4))], [(x, 13.2 + y, 9.3) for x, y in ((-.06, .5), (.06, .5), (.06, 1.8), (-.06, 1.8))]])); bx(m, "SteelDark", 4.6, .5, .4, (0, 12.6, 2.9), r=.08)
    RU[m] = "Реактивная турбина на корме"
def huskies():
    m = "PartHuskies"   # потяг и шлейки на шесть собак: x = ±1.35, y = -14.2, -18.2, -22.2 (собак ставит SledLook)
    P(m, "RedCloth", rod([(0, -11.6, 2.9), (0, -14, 2.2), (0, -18, 1.9), (0, -23.0, 1.9)], .11, 8, 4)); P(m, "Brass", ring(.3, .08, 14, 6), (0, -11.6, 2.95), (HP, 0, 0))
    for y in (-14.2, -18.2, -22.2):
        P(m, "Brass", sk.sphere(.2, 10, 7), (0, y + 1.6, 2.0))
        for s in (-1, 1):
            x = s * 1.35; P(m, "Rope", rod([(0, y + 1.6, 2.0), (x * .7, y + 1.9, 2.3), (x, y + 1.5, 2.85)], .06, 6, 3)); P(m, "Rope", rod([(0, y - 1.2, 1.95), (x * .6, y - 1.3, 2.3), (x, y - 1.3, 2.4)], .05, 6, 3))
            for yy, r in ((y - 1.05, .92), (y + .25, .84)): P(m, "RedCloth", ring(r, .1, 20, 6), (x, yy, 2.32), (HP, 0, 0))
            bx(m, "RedCloth", .24, 2.9, .12, (x, y + .1, 3.2), (R(-3), 0, 0), .04)
    RU[m] = "Собачья упряжка: потяг и шлейки"

rune_stones(); bunker(); shrine(); vault(); lab(); small(); jet(); huskies()
for m in MODELS:
    NOTES[m] = RU[m]
    lo = [min(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]; hi = [max(v.co[i] for b in MODELS[m].values() for v in b.verts) for i in range(3)]
    TARGET[m] = tuple(round(h - l, 2) for l, h in zip(lo, hi))
AUDIT_SKIP.update({m: {"floating"} for m in MODELS})
build("Mystery", kit.OUT)
