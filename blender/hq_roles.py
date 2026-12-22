# Роли саней (раздел SledRoles): накладные детали поверх любых саней, по ним видно роль (Config.SledRoles, SledLook.setRole).
# Запуск: sh blender/fast_build.sh SledRoles blender/hq_roles.py 5
# Координаты саней: центр Base = (0, 0, 1.6), перёд -Y, земля z 0. Точка опоры модели в Studio = центр Base, как у украшений.
# Места украшений (нос, корма, борт 2.0..3.4, флажок) заняты не должны быть: роли живут на полозьях, юбке корпуса и поручнях.
# Меши Classic<Роль> игра красит под скин. SHOW=1 — те же детали на санях, для проверки глазами и картинок сайта.
import os, sys
_h = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hq_sled.py"), encoding="utf-8").read()
exec(_h[:_h.index("# ================================================================ список моделей")], globals())
MODELS.clear(); hq.GRAIN.clear(); TARGET.clear(); NOTES.clear()
setskin("Classic")
PALETTE["Fur"] = ((238, 230, 214), "Fabric"); PALETTE["Plaid"] = ((176, 44, 44), "Fabric"); PALETTE["Sack"] = ((186, 156, 108), "Fabric")
PALETTE["Iron"] = ((70, 75, 84), "Metal")
X = XS                                             # внешняя грань борта

def b3(m, mat, p, q, w, t, up=(0, 0, 1), r=.035):
    p, q = V(p), V(q); x = (q - p).normalized(); z = V(up); z = (z - x * z.dot(x)).normalized(); y = z.cross(x)
    put(m, mat, bx((q - p).length, w, t, r), (p + q) / 2, Matrix((x, y, z)).transposed().to_euler(), ax=0)
def flank(poly, x0, x1): return plate(poly, min(x0, x1), max(x0, x1))
def bolts(m, mat, s, x, pts, r=.075):
    for y, z in pts: put(m, mat, lathe([(r * 1.1, 0), (r * .9, r * .5), (0, r * .75)], 8, caps=False), (s * x, y, z), (0, s * HP, 0))

def role_grip(m):
    """шипы и цепи на полозьях, ледовые якоря на корме, жёлтые метки"""
    for s in (-1, 1):
        x = s * 2.6
        for i in range(13):                                                                    # скоба с двумя шипами обнимает полоз
            y = -8.4 + i * 1.7
            put(m, "Iron", bx(1.0, .5, .09, .02), (x, y, .6)); 
            for k in (-1, 1):
                put(m, "Iron", bx(.09, .5, .6, .02), (x + k * .47, y, .34))
                put(m, "Steel", loft([[(x + k * (.5 + a), y + b, z) for a, b in ((-.03, -w), (.09, -w), (.09, w), (-.03, w))] for z, w in ((.42, .2), (.2, .17), (-.02, .03))]))
        for y in (-7.6, -4.2, -.8, 2.6, 6.0, 9.4): chain(m, "Steel", (x + s * .55, y - .7, .72), (x + s * .55, y + .7, .72), .2, 6, .15)
        # гусеница-подбой по юбке: полоса с жёлтыми метками
        put(m, "Iron", bx(.1, 13.6, .5, .03), (s * (X + .05), 1.6, 1.62))
        for i in range(7): put(m, "Yellow", flank([(-.45, -.22), (.05, -.22), (.45, .22), (-.05, .22)], s * (X + .1), s * (X + .14)), (0, -4.3 + i * 2, 1.62))
        # ледовый якорь на корме
        put(m, "Iron", bx(.3, .8, .9, .05), (s * (X + .1), 10.6, 1.7)); put(m, "Steel", smk._torus(.2, .06, 12, 6), (s * (X + .32), 10.6, 1.9), (0, HP, 0))
        for k in (-1, 0, 1):
            put(m, "Steel", sweep([(s * (X + .3), 10.6 + k * .28, 1.85), (s * (X + .5), 11.4 + k * .34, 1.7), (s * (X + .52), 12.0 + k * .4, 1.2), (s * (X + .5), 12.0 + k * .4, .55)], ring(.1, 7), [1, 1, .8, .15]))
        # когти на завитке полоза
        for k, (y, z) in enumerate(((-11.35, 1.0), (-11.9, 1.6), (-12.1, 2.3))):
            put(m, "Iron", bx(.95, .3, .3, .05), (x, y + .2, z + .1)); put(m, "Steel", lathe([(.17, 0), (.1, .4), (0, .75)], 8, caps=False), (x, y, z), along((0, -1, -.75 + k * .4)))

def rail_z(y):
    P_ = sorted(hull_curves()[0], key=lambda v: v[0])
    for a, b in zip(P_, P_[1:]):
        if a[0] <= y <= b[0]: return a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0])
    return P_[-1][1]
def role_warm(m):
    """меховой валик и плед на поручнях, медные грелки с угольками вдоль юбки"""
    for s in (-1, 1):
        def drape(y0, y1, n, out, inn, fat, mat, wav):
            secs = []
            for i in range(n + 1):
                y = y0 + (y1 - y0) * i / n; z = rail_z(y) + .1; k = .82 if i in (0, n) else 1; f = fat * k; q = .05 * math.sin(i * 1.9 + wav)
                c = X - .17
                pr = [(c + .22 + f, z - out - q), (c + .24 + f * 1.25, z - out * .5), (c + .2 + f, z + .1), (c, z + .26 + f * .9), (c - .2 - f, z + .1), (c - .24 - f * 1.25, z - inn * .5), (c - .22 - f, z - inn + q),
                      (c - .2, z - inn), (c - .2, z), (c, z + .16), (c + .2, z), (c + .2, z - out)]
                secs.append([(s * a, y, b) for a, b in pr])
            put(m, mat, loft(secs))
        drape(-4.8, 7.4, 16, .28, .8, .17, "Fur", 0)
        for y in (-2.3, 2.1, 5.6): drape(y - .75, y + .75, 4, .36, 1.0, .235, "Plaid", y)
        for y in (-2.3, 2.1, 5.6):
            for k in (-.55, .55): put(m, "Gold", sphere(.1, 8, 6), (s * (X + .27), y + k, rail_z(y) - .3))
        x = s * (X + .42)
        rods(m, "Copper", [(x, -5.0, 1.62), (x, 8.8, 1.62)], .13)                              # труба с тёплым воздухом
        rods(m, "Copper", smooth_path([(x, 8.8, 1.62), (x, 9.35, 1.75), (x, 9.6, 2.4), (x, 9.6, 5.5)], 3), .13)
        put(m, "Iron", lathe([(.2, 0), (.3, .1), (.3, .2), (.0, .5)], 10, caps=False), (x, 9.6, 5.6))
        for y in (-3.2, 1.4, 6.0):                                                             # грелка: медный бочонок, решётка, угли
            put(m, "Copper", lathe([(.18, -.95), (.4, -.8), (.44, -.6), (.44, .6), (.4, .8), (.18, .95)], 16), (x, y, 1.62), (HP, 0, 0))
            for k in (-.62, .62): put(m, "Iron", smk._torus(.45, .06, 16, 6), (x, y + k, 1.62), (HP, 0, 0))
            put(m, "Ember", bx(.16, .86, .34, .03), (x + s * .36, y, 1.64))
            for k in range(5): put(m, "Iron", bx(.07, .07, .5, .01), (x + s * .47, y - .42 + k * .21, 1.64))
            for k in (-1, 1): put(m, "Iron", bx(.09, 1.02, .08, .01), (x + s * .46, y, 1.64 + k * .23))
            for k in (-.75, .75): put(m, "Iron", bx(.34, .12, .22, .03), (s * (X + .1), y + k, 1.62))

def role_tough(m):
    """клёпаные плиты по юбке и на корме, стальной бампер с клыками"""
    for s in (-1, 1):
        ys = [-5.5, -2.6, .3, 3.2, 6.1, 8.95]
        for i, (a, b) in enumerate(zip(ys, ys[1:])):
            a, b = a + .03, b - .03; c = .16
            poly = [(a, 1.2 + c), (a + c, 1.2), (b - c, 1.2), (b, 1.2 + c), (b, 1.98), (a, 1.98)]
            put(m, "Iron", flank(poly, s * X, s * (X + .16)))
            bolts(m, "Steel", s, X + .16, [(y, z) for y in (a + .25, (a + b) / 2, b - .25) for z in (1.4, 1.82)])
        for y in ys[1:-1]: put(m, "Steel", bx(.14, .3, .9, .04), (s * (X + .2), y, 1.6))
        # уголок на корме и щека капота
        put(m, "Iron", flank([(7.9, 3.45), (9.1, 3.45), (9.1, 5.2), (8.7, 5.0), (7.9, 4.75)], s * X, s * (X + .14)))
        bolts(m, "Steel", s, X + .14, [(8.1, 3.7), (8.9, 3.7), (8.1, 4.55), (8.9, 4.95)])
        put(m, "Iron", flank([(-9.05, 1.35), (-5.7, 1.35), (-5.7, 4.25), (-6.7, 4.45), (-7.8, 4.55), (-8.7, 4.4), (-9.2, 3.9), (-9.3, 3.2)], s * X, s * (X + .14)))
        bolts(m, "Steel", s, X + .14, [(-8.75, 1.6), (-7.4, 1.6), (-5.95, 1.6), (-5.95, 2.8), (-5.95, 4.0), (-6.9, 4.2), (-7.9, 4.28), (-8.8, 3.9), (-8.98, 2.8)])
        b3(m, "Steel", (s * (X + .19), -8.9, 2.4), (s * (X + .19), -5.9, 3.5), .3, .1, (s, 0, 0))
    bar_ = [(-3.55, -8.0, 1.75), (-3.5, -9.2, 1.75), (-2.9, -9.95, 1.75), (0, -10.25, 1.75), (2.9, -9.95, 1.75), (3.5, -9.2, 1.75), (3.55, -8.0, 1.75)]
    put(m, "Iron", sweep(bar_, [(a * 1, b) for a, b in ov(.62, .34, 8, 4)])); rods(m, "Steel", [(x, y - .02, z + .75) for x, y, z in bar_[1:-1]], .15)
    for x, y in ((-2.75, -9.98), (-1.0, -10.2), (1.0, -10.2), (2.75, -9.98)):
        put(m, "Steel", bx(.22, .3, 1.15, .05), (x, y + .1, 2.1))
        put(m, "Steel", loft([[(x + a * k, y - .1 + b, z) for a, b in ((-.26, .1), (0, -.22), (.26, .1), (0, .2))] for z, k, in ((1.6, 1), (1.1, .8), (.55, .1))]))
    for s in (-1, 1): b3(m, "Iron", (s * 1.5, -8.9, 1.75), (s * 1.5, -10.1, 1.75), .4, .3)

def role_swift(m):
    """обтекатели юбки, плавники на корме и крылышки у носа: цвета берут от скина"""
    for s in (-1, 1):
        secs = []
        for y, w, z0, z1 in ((-8.6, .02, 1.55, 1.7), (-7.2, .22, 1.35, 1.9), (-4.5, .42, 1.22, 2.0), (0, .5, 1.18, 2.02), (5, .42, 1.2, 2.0), (9, .24, 1.32, 1.92), (12.2, .02, 1.58, 1.72)):
            zc, h = (z0 + z1) / 2, (z1 - z0) / 2
            secs.append([(s * (X - .04 + a * w), y, zc + b * h) for a, b in ((0, -1), (.6, -.85), (1, -.25), (1, .3), (.6, .88), (0, 1))])
        put(m, "ClassicBody", loft(secs))
        for i, (y, L) in enumerate(((-5.2, 5.2), (1.0, 4.4), (6.2, 2.6))): put(m, "Gold", flank([(y, 1.5), (y + L, 1.62), (y + L - .3, 1.74), (y, 1.72)], s * (X + .3), s * (X + .5 - .05 * i)))
        # килевой плавник
        sec = lambda y0, y1, z, t, dx: [(s * (X - .1 + dx + a * t), y0 + (y1 - y0) * u, z) for u, a in ((0, 0), (.25, .8), (.6, 1), (1, .05), (1, -.05), (.6, -1), (.25, -.8))]
        put(m, "ClassicTrim", loft([sec(6.2, 9.3, 4.35, .13, 0), sec(7.5, 10.4, 5.4, .12, .12), sec(9.2, 11.6, 6.7, .09, .3), sec(10.4, 12.3, 7.4, .05, .4)]))
        put(m, "Gold", loft([sec(10.35, 12.35, 7.36, .09, .4), sec(10.8, 12.5, 7.6, .06, .43)]))
        # носовое крылышко
        wing = lambda x, y0, y1, z, t: [(s * x, y0 + (y1 - y0) * u, z + a * t) for u, a in ((0, 0), (.25, .8), (.6, 1), (1, .05), (1, -.05), (.6, -1), (.25, -.8))]
        put(m, "ClassicTrim", loft([wing(X - .1, -8.4, -6.0, 1.75, .13), wing(X + .8, -7.8, -5.9, 1.66, .1), wing(X + 1.5, -7.0, -5.8, 1.6, .05)]))
        put(m, "Gold", bx(.12, 1.5, .62, .04), (s * (X + 1.5), -6.35, 1.66))
        for k in range(3): put(m, "Steel", lathe([(.12, 0), (.17, .1), (.17, .9), (.13, 1.0), (.1, .92), (.1, .7), (0, .7)], 12, caps=False), (s * (X + .3), 9.6 + k * .02, 1.3 + k * .34), (-HP, 0, 0))

def role_hauler(m):
    """боковые багажники: полки на кронштейнах, ящики, мешки, бочонок, скатка, верёвки"""
    for s in (-1, 1):
        x0, x1 = X + .02, X + 1.35
        for k in range(3): b3(m, "LightWood", (s * (x0 + .24 + k * .44), -4.6, 1.72), (s * (x0 + .24 + k * .44), 8.2, 1.72), .41, .14)
        for y in (-4.2, -.1, 4.0, 7.8):
            b3(m, "Iron", (s * (x0 - .02), y, 1.56), (s * x1, y, 1.56), .3, .14); b3(m, "Iron", (s * x0, y, 1.2), (s * (x1 - .2), y, 1.52), .2, .12)
            rods(m, "Iron", [(s * (x1 + .02), y, 1.5), (s * (x1 + .02), y, 2.62)], .08); put(m, "Iron", sphere(.12, 8, 6), (s * (x1 + .02), y, 2.66))
        for z in (2.1, 2.5): rods(m, "Rope", [(s * (x1 + .02), -4.2, z), (s * (x1 + .06), -2.1, z - .08), (s * (x1 + .02), -.1, z), (s * (x1 + .06), 2, z - .08), (s * (x1 + .02), 4, z), (s * (x1 + .06), 6, z - .08), (s * (x1 + .02), 7.8, z)], .055)
        xc = s * (x0 + .64)
        def crate(y, L, H):
            put(m, "DarkWood", bx(1.0, L - .1, H - .1, .02), (xc, y, 1.79 + H / 2), ax=1)
            n = 3
            for i in range(n):
                z = 1.79 + H / n * (i + .5)
                for k in (-1, 1): put(m, "LightWood", bx(.1, L, H / n - .04, .025), (xc + k * .52, y, z), ax=1); put(m, "LightWood", bx(1.0, .1, H / n - .04, .025), (xc, y + k * L / 2, z), ax=0)
            for i in range(3): put(m, "LightWood", bx(.36, L + .1, .1, .025), (xc + (i - 1) * .385, y, 1.84 + H), ax=1)
            for k in (-1, 1):
                for q in (-1, 1): put(m, "DarkWood", bx(.12, .2, H, .03), (xc + q * .6, y + k * (L / 2 - .12), 1.79 + H / 2), ax=2)
        if s > 0: crate(-3.1, 1.9, 1.15); crate(5.7, 2.4, 1.0); sacks = (.2, 1.5); by, ry = 3.4, None
        else: crate(.9, 2.3, 1.15); crate(6.6, 1.8, 1.25); sacks = (-3.3, -2.0); by, ry = 3.6, None
        for i, y in enumerate(sacks):
            put(m, "Sack", lathe([(.42, 0), (.58, .14), (.6, .5), (.48, .85), (.2, 1.05), (.16, 1.12), (.28, 1.26), (0, 1.22)], 12, caps=False), (xc, y, 1.78)); put(m, "Rope", smk._torus(.18, .05, 10, 5), (xc, y, 2.88))
        put(m, "Wood", lathe([(.44, 0), (.52, .3), (.54, .65), (.52, 1.0), (.44, 1.3), (.38, 1.24), (0, 1.24)], 14, caps=False), (xc, by, 1.79), ax=2, grain=(0, 0, 1))
        for z in (.2, 1.08): put(m, "Iron", smk._torus(.51, .045, 16, 5), (xc, by, 1.79 + z))

ROLES = {"RoleGrip": (role_grip, (6.9, 25, 2.9), "Trailblazer: шипы и цепи на полозьях, ледовые якоря на корме."),
         "RoleWarm": (role_warm, (8.3, 15, 5.2), "Cozy Cabin: мех и плед на поручнях, медные грелки. Ember — угли, игра ставит туда свет."),
         "RoleHauler": (role_hauler, (9.1, 13, 2.3), "Freighter: боковые багажники с ящиками, мешками и бочонками."),
         "RoleTough": (role_tough, (7.1, 20, 4.8), "Ironclad: клёпаные плиты и бампер с клыками."),
         "RoleSwift": (role_swift, (9.4, 21, 6.6), "Comet: обтекатели, плавники и носовые крылья. Цвета от скина.")}
SHOW = os.environ.get("SHOW")
for name, (fn, size, note) in ROLES.items():
    if SHOW: sleigh(name)
    fn(name); TARGET[name] = (8, 27, 8) if SHOW else size; NOTES[name] = note
    AUDIT_SKIP[name] = {"floating", "zfight"} if SHOW else {"floating"}                # детали держатся на санях, которых в модели нет
if SHOW: kit.OPTIMIZE = False; ONE = SHOW.split(","); [(MODELS.pop(k), hq.GRAIN.pop(k, None)) for k in list(MODELS) if SHOW != "1" and k not in ONE]
hq.build("SledRoles", OUT)
