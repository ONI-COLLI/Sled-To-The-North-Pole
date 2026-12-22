# Новое лобби (раздел LobbyHub): площадка группы, лавка ролей, мастерская саней. Правила стыков и формы — hq.py.
# Запуск: sh blender/fast_build.sh LobbyHub blender/hq_lobby.py 3
# Место деталей связано с src/ServerStorage/LobbyCamp.luau: вывески, прилавки, стенд саней, настил.
# В Roblox X зеркален: точка (x, y, z) здесь = (-x, z, y) там (перёд -Y -> -Z). Столкновения задаёт LobbyCamp, у моделей их нет.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hq
from hq import *
import kit
import hq_items                                   # предметы игры: висят на стенах лавок
ITEMS, IGRAIN = dict(MODELS), {k: dict(v) for k, v in GRAIN.items()}
MODELS.clear(); GRAIN.clear(); TARGET.clear(); NOTES.clear(); hq._COUNT.clear()
R_ = random.Random(21)
V = Vector
PALETTE.update({
    "RoofRed": ((168, 44, 40), "Wood"), "RoofBlue": ((44, 92, 140), "Wood"), "Glow": ((255, 235, 190), "Neon"), "Board": ((58, 40, 28), "Wood"),
    "CoatRed": ((190, 44, 44), "Fabric"), "CoatBlue": ((48, 96, 168), "Fabric"), "CoatGreen": ((60, 120, 74), "Fabric"), "Fur": ((238, 234, 226), "Fabric"),
    "Iron": ((62, 67, 76), "Metal"), "Copper": ((196, 112, 62), "Metal")})
EMISSIVE.add("Glow")
for k in ("RoofRed", "RoofBlue", "Board"): TEXMAP.pop(k, None)
hq.WOODS = tuple(hq.WOODS) + ("RoofRed", "RoofBlue")

# ---------------------------------------------------------------- помощники
def board(m, mat, p, q, w, t, up=(0, 0, 1), r=None):
    """доска от p до q: ширина w, толщина t вдоль up"""
    p, q = V(p), V(q); x = (q - p).normalized(); z = V(up); z = (z - x * z.dot(x)).normalized(); y = z.cross(x)
    P(m, mat, plank((q - p).length, w, t, None, r), (p + q) / 2, Matrix((x, y, z)).transposed().to_euler(), ax=0)
def post(m, x, y, h, s=.7, mat="DarkWood", z=0):
    P(m, mat, rbox(s, s, h, .07), (x, y, z + h / 2), ax=2)
def cap(m, x, y, z, r):
    P(m, "Snow", sk.lathe([(r * .96, -.04), (r * 1.06, .08), (r * .8, .26), (r * .4, .38), (0, .42)], 10, caps=False), (x, y, z))
def stamp(m, src, loc, rot=(0, 0, 0), s=1.0):
    """готовый предмет из раздела Items на стене или полке"""
    Rm = Euler(rot).to_matrix(); M = Matrix.Translation(V(loc)) @ Rm.to_4x4() @ Matrix.Scale(s, 4)
    for role, bm in ITEMS[src].items():
        base = role.split("-")[0]; g = IGRAIN.get(src, {}).get(role)
        name = hq._role(m, base, Rm @ V(g)) if g else base
        if g and (src, base) in TURNED: TURNED.add((m, name))
        me = bpy.data.meshes.new("t"); bm.to_mesh(me); me.transform(M)
        MODELS.setdefault(m, {}).setdefault(name, bmesh.new()).from_mesh(me); bpy.data.meshes.remove(me)
def lamp(m, x, y, z, s=1.0):
    """висячий фонарь: z — верх кольца"""
    hx = lambda pr: sk.lathe([(r * s, h * s) for r, h in pr], 6)
    P(m, "Iron", hx([(.4, 0), (.52, .05), (.52, .16), (.42, .22)]), (x, y, z - 1.8 * s))
    P(m, "Window", hx([(.34, .2), (.4, .4), (.4, .8), (.34, .98)]), (x, y, z - 1.8 * s))
    for k in range(6):
        a = k * math.pi / 3
        P(m, "Iron", kit.box(.07 * s, .07 * s, .8 * s), (x + math.cos(a) * .42 * s, y + math.sin(a) * .42 * s, z - 1.2 * s), (0, 0, a))
    P(m, "Iron", hx([(.35, .96), (.6, .97), (.6, 1.05), (.34, 1.26), (.1, 1.42), (.1, 1.55)]), (x, y, z - 1.8 * s))
    P(m, "Iron", rot_x(ring(.14 * s, .035 * s, 10, 5)), (x, y, z - .13 * s))
def rot_x(bm):
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(PI2, 3, 'X'), verts=bm.verts); return bm
def snowflake(m, mat, c, r, t=.12):
    for k in range(3):
        a = k * math.pi / 3; d = V((math.cos(a), 0, math.sin(a)))
        P(m, mat, rbox(2 * r, t, r * .13, .02), c, (0, -a, 0))
        for s in (-1, 1):
            for j in (-1, 1):
                b = a + j * .85 + (math.pi if s < 0 else 0); e = V((math.cos(b), 0, math.sin(b)))
                P(m, mat, rbox(r * .4, t * .9, r * .11, .02), V(c) + d * s * r * .55 + e * r * .2, (0, -b, 0))
def icicles(m, x0, x1, y, z, n):
    for i in range(n):
        x = x0 + (x1 - x0) * (i + R_.uniform(.15, .85)) / n; L = R_.uniform(.45, 1.25)
        P(m, "Ice", sk.lathe([(0, -L), (.05, -L * .6), (.11, 0)], 6, caps=False), (x, y, z))
def roof(m, mat, x0, x1, yf, yb, ze, zr, w=1.3):
    """двускатная крыша, конёк вдоль X: два ряда досок внахлёст, коньковый брус, снег с неровным краем"""
    yr = (yf + yb) / 2; n = round((x1 - x0) / w); w = (x1 - x0) / n
    for ye in (yf, yb):
        E, T = V((0, ye, ze)), V((0, yr, zr)); d = (T - E).normalized(); N = V((0, -d.z, d.y)) if ye < yr else V((0, d.z, d.y))
        for i in range(n):
            x = V((x0 + w * (i + .5), 0, 0)); mid = E.lerp(T, .56)
            board(m, mat, x + E - d * R_.uniform(0, .3), x + mid + d * .5, w - .05, .2, N)
            board(m, mat, x + mid - d * R_.uniform(0, .25) + N * .17, x + T + N * .1, w - .05, .2, N)
        for x in (x0 - .05, x1 + .05): board(m, "DarkWood", V((x, 0, 0)) + E - d * .35 - N * .1, V((x, 0, 0)) + T - N * .1, .8, .26, (1, 0, 0))
    k = 12; secs = []
    for i in range(k + 1):
        u = i / k; x = x0 - .25 + (x1 - x0 + .5) * u; h = .7 if i in (0, k) else 1
        def at(ye, t, up):
            E, T = V((0, ye, ze)), V((0, yr, zr)); d = (T - E).normalized(); N = V((0, -d.z, d.y)) if ye < yr else V((0, d.z, d.y))
            p = T.lerp(E, t) + N * up; return (x, p.y, p.z)
        rf, rb = (.34 + .13 * math.sin(u * 9 + q) + .07 * math.sin(u * 23 + 2 * q) for q in (1, 4))
        secs.append([at(yf, rf, .2), at(yf, rf + .03, .4 * h), at(yf, rf * .8, .62 * h), (x, yr, zr + .75 * h), at(yb, rb * .8, .62 * h), at(yb, rb + .03, .4 * h), at(yb, rb, .2), (x, yr, zr + .05)])
    P(m, "Snow", loft(secs))
def wall_y(m, x, y0, y1, z0, z1, mat="Wood", t=.3, n=None):
    """стена вдоль Y из горизонтальных досок"""
    n = n or round((z1 - z0) / 1.05); h = (z1 - z0) / n
    for i in range(n): board(m, mat, (x, y0, z0 + h * (i + .5)), (x, y1, z0 + h * (i + .5)), h - .04, t, (1, 0, 0))
    P(m, "DarkWood", kit.box(.08, y1 - y0 - .1, z1 - z0 - .1), (x, (y0 + y1) / 2, (z0 + z1) / 2), ax=1)       # подложка: щели не светятся
def wall_x(m, xs, y, z0, z1, mat="Wood", t=.3):
    n = round((z1 - z0) / 1.05); h = (z1 - z0) / n
    for i in range(n):
        for a, b in zip(xs, xs[1:]): board(m, mat, (a + .02, y, z0 + h * (i + .5)), (b - .02, y, z0 + h * (i + .5)), h - .04, t, (0, 1, 0))
    P(m, "DarkWood", kit.box(xs[-1] - xs[0] - .1, .08, z1 - z0 - .1), ((xs[0] + xs[-1]) / 2, y, (z0 + z1) / 2), ax=0)
def gable_end(m, x, yf, yb, ze, zr, z0, mat="Wood"):
    yr = (yf + yb) / 2; z = z0; k = (zr - z0 - .5) / (zr - ze) * (yb - yf) / 2 - .3
    P(m, "DarkWood", plate([(-k, 0), (k, 0), (0, zr - z0 - .5)], .08), (x, yr, z0), (0, 0, PI2), ax=0)
    while z < zr - .9:
        k = (zr - z - 1.0) / (zr - ze); hw = (yb - yf) / 2 * k - .15
        if hw > .4: board(m, mat, (x, yr - hw, z + .5), (x, yr + hw, z + .5), .96, .3, (1, 0, 0))
        z += 1.0
def counter(m, x0, x1, y, h=3.2, d=2.0):
    n = round((x1 - x0) / .85); w = (x1 - x0) / n
    for i in range(n): board(m, "LightWood", (x0 + w * (i + .5), y - d / 2 + .15, .45), (x0 + w * (i + .5), y - d / 2 + .15, h - .15), w - .05, .16, (0, 1, 0))
    for z in (.62, h - .4): board(m, "DarkWood", (x0 - .1, y - d / 2, z), (x1 + .1, y - d / 2, z), .42, .2, (0, 1, 0))
    for x in (x0, x1): board(m, "DarkWood", (x, y - d / 2 + .2, h * .5 + .1), (x, y + d / 2, h * .5 + .1), h - .5, .2, (1, 0, 0))
    for k in (-1, 0, 1): board(m, "DarkWood", (x0 - .4, y + k * .74, h), (x1 + .4, y + k * .74, h), .7, .26)
def floor(m, x0, x1, y0, y1, z, cuts, w=1.4):
    n = round((y1 - y0) / w); w = (y1 - y0) / n
    for i in range(n):
        xs = [x0] + ([cuts[i % len(cuts)]] if cuts else []) + [x1]
        for a, b in zip(xs, xs[1:]): board(m, "LightWood", (a + .02, y0 + w * (i + .5), z - .1), (b - .02, y0 + w * (i + .5), z - .1), w - .05, .2)
    for y in (y0, y1): board(m, "DarkWood", (x0 - .15, y, z / 2 - .02), (x1 + .15, y, z / 2 - .02), z - .04, .3, (0, 1, 0))
    for x in (x0, x1): board(m, "DarkWood", (x, y0 + .16, z / 2 - .03), (x, y1 - .16, z / 2 - .03), z - .06, .3, (1, 0, 0))
def sign(m, c, w, h):
    """доска под надпись: сама Board, рама, гвозди"""
    x, y, z = c
    P(m, "Board", rbox(w, .4, h, .04), c)
    for s in (-1, 1):
        board(m, "LightWood", (x - w / 2 - .3, y - .02, z + s * (h / 2 + .08)), (x + w / 2 + .3, y - .02, z + s * (h / 2 + .08)), .36, .62, (0, 1, 0))
        board(m, "LightWood", (x + s * (w / 2 + .08), y, z - h / 2 + .1), (x + s * (w / 2 + .08), y, z + h / 2 - .1), .36, .56, (0, 1, 0))
        for k in (-1, 1): P(m, "Iron", rivet(.09), (x + s * (w / 2 + .08), y - .33, z + k * (h / 2 + .08)), (PI2, 0, 0))
def window(m, x, y, z, s):
    P(m, "Window", kit.box(.1, 2.0, 2.2), (x, y, z))
    for k in (-1, 0, 1): board(m, "DarkWood", (x + s * .08, y + k * 1.08, z - 1.2), (x + s * .08, y + k * 1.08, z + 1.2), .28 if k else .16, .3, (1, 0, 0))
    for k in (-1, 0, 1): board(m, "DarkWood", (x + s * .1, y - 1.35, z + k * 1.2), (x + s * .1, y + 1.35, z + k * 1.2), .3 if k else .16, .3, (1, 0, 0))
    P(m, "Snow", snow_pad(.7, 2.7, .28, y, 12), (x + s * .3, y, z + 1.34))

# ================================================================ 1. Площадка группы
def party_pad():
    m = "PartyPad"; X, Y = 12, 18
    n = 24; w = 2 * Y / n
    for i in range(n):
        y = -Y + w * (i + .5); c = (-3.2, 2.4, 0)[i % 3]
        for a, b in ((-X + .35, c), (c, X - .35)): board(m, "LightWood", (a + .02, y, .52 + R_.uniform(-.01, .01)), (b - .02, y, .52), w - .05, .16)
    for s in (-1, 1):
        board(m, "DarkWood", (s * (X - .1), -Y, .31), (s * (X - .1), Y, .31), .62, .5, (1, 0, 0))
        P(m, "Glow", rbox(.26, 2 * Y - 1, .14, .03), (s * (X - .12), 0, .68))                 # кромка, цвет ставит PartyService
        for k in range(3):                                                                   # пологий заезд
            y = s * (Y + .5 + k); board(m, "DarkWood", (-X + .2, y, .43 - .2 * k), (X - .2, y, .43 - .2 * k), .95, .16, (0, s * .2, 1))
        P(m, "Glow", rbox(2 * X - 1.2, .22, .1, .03), (0, s * (Y - .3), .63))
        ys = (-9, 0, 9, Y - .9)
        for y in ys:
            post(m, s * (X - .1), y, 3.1, .5, z=.6); cap(m, s * (X - .1), y, 3.7, .36)
            P(m, "Iron", rbox(.58, .58, .16, .03), (s * (X - .1), y, 3.0))
        for a, b in zip((-Y + .9,) + ys, ys):
            x = s * (X - .1); P(m, "Rope", rod([(x, a + (b - a) * t, 3.05 - 2.6 * t * (1 - t)) for t in (.03, .25, .5, .75, .97)], .12, 7, 3))
    for s in (-1, 1):                                                                         # фонарные столбы у входа
        x, y = s * 10.6 + s * .8, -Y + .9
        post(m, x, y, 9.4, .72); cap(m, x, y, 9.4, .5)
        P(m, "Iron", rbox(.84, .84, .5, .04), (x, y, 1.0)); P(m, "Iron", rbox(.8, .8, .2, .03), (x, y, 8.0))
        board(m, "DarkWood", (x + s * .1, y, 8.7), (x - s * 2.5, y, 8.7), .4, .4)
        board(m, "DarkWood", (x - s * .2, y, 7.4), (x - s * 1.4, y, 8.6), .3, .3)
        lamp(m, x - s * 2.0, y, 8.5, 1.15)
    for s in (-1, 1):                                                                         # вывеска на двух столбах
        x = s * 7.7
        post(m, x, Y - .55, 17.0, .9); P(m, "Iron", rbox(1.02, 1.02, .55, .04), (x, Y - .55, 1.05)); cap(m, x, Y - .55, 17.0, .62)
        board(m, "DarkWood", (x, Y - .5, 7.6), (x - s * 2.6, Y - .5, 10.0), .45, .45)
    y = Y - .55
    for z in (10.05, 16.2): board(m, "DarkWood", (-9.0, y, z), (9.0, y, z), .55, .62, (0, 0, 1))
    P(m, "Snow", loft([[(x, y + a * k, 16.45 + b * k) for a, b in ((-.42, 0), (-.46, .16), (-.26, .4), (.26, .4), (.46, .16), (.42, 0))] for x, k in ((-7.0, .6), (-5.5, 1), (-3, .8), (0, 1.1), (3, .85), (5.6, 1.05), (7.0, .6))]))
    sign(m, (0, Y - 1.0, 13.1), 13.0, 4.8)
    snowflake(m, "Glow", (0, y, 18.4), 1.55, .22); post(m, 0, y, .7, .3, "Iron", 16.4)
    for x, y, a, b, h in ((-12.6, 12, 2.4, 5, .7), (12.7, -8, 2.2, 4.4, .6), (12.4, 14.5, 2.6, 4.4, .8), (-12.7, -13, 2, 4, .55)):
        P(m, "Snow", snow_pad(a, b, h, x + y), (x, y, 0))
    TARGET[m] = (27, 42, 20); NOTES[m] = "Площадка группы 24 x 36, вход с -Y. Board — надпись, Glow — кромка, цвет меняет PartyService. Сани стоят в середине."

# ================================================================ 2. Лавка ролей
def coat(m, mat, x, y, z, fur=True, rot=0.0):
    """полушубок на плечиках: z — верх перекладины"""
    C = V((x, y, z)); Rz = Matrix.Rotation(rot, 3, 'Z')
    def A(mt, bm, p=(0, 0, 0), r=(0, 0, 0)): P(m, mt, bm, C + Rz @ V(p), (Rz @ Euler(r).to_matrix()).to_euler())
    el = lambda w, d, h: [(a, b, h) for a, b in ov(w, d, 14, 2.4)]
    A(mat, loft([el(1.5, .95, -3.6), el(1.42, .84, -2.6), el(1.18, .68, -1.75), el(1.34, .72, -1.1), el(1.36, .62, -.7), el(.6, .46, -.42)]))
    for s in (-1, 1):
        A(mat, sweep([(s * .5, 0, -.72), (s * .86, 0, -1.2), (s * .95, -.05, -2.0), (s * .9, -.16, -2.6)], ov(.44, .4, 10), [1.1, 1.05, .95, .9], 3))
        A("Fur", sweep([(s * .9, -.15, -2.5), (s * .89, -.19, -2.78)], ov(.56, .52, 10), None, 1))
    A("Fur", loft([el(1.68, 1.12, -3.78), el(1.72, 1.16, -3.6), el(1.6, 1.04, -3.4)])); A("Fur", loft([el(1.0, .8, -.72), el(1.02, .84, -.5), el(.76, .62, -.3)]))
    A("Leather", loft([el(1.26, .77, -1.9), el(1.24, .76, -1.68)])); A("Gold", rbox(.3, .08, .26, .03), (0, -.4, -1.79))
    for h in (-1.05, -1.4, -2.3, -2.75): A("Gold", sk.lathe([(.07, 0), (.05, .05), (0, .06)], 8, caps=False), (.0, -.37 - (.07 if h < -2 else 0), h), (PI2, 0, 0))
    A("Iron", rod([(0, 0, -.35), (0, 0, -.1), (.1, 0, .06), (0, 0, .17), (-.1, 0, .08)], .035, 6, 3))
def hat(m, kind, x, y, z):
    if kind == "santa":
        P(m, "CoatRed", sweep([(0, 0, .1), (0, 0, .5), (.18, 0, .95), (.55, 0, 1.0), (.72, 0, .66)], ov(1, .95, 14), [1, .88, .52, .26, .12], 3), (x, y, z))
        P(m, "Fur", ring(.5, .15, 16, 7), (x, y, z + .15)); P(m, "Fur", kit.sphere(.17, 10, 7), (x + .74, y, z + .55))
    elif kind == "ushanka":
        P(m, "Leather", sk.lathe([(.48, .1), (.5, .4), (.4, .72), (.18, .86), (0, .88)], 16, caps=False), (x, y, z))
        P(m, "Fur", sk.lathe([(.5, .08), (.6, .12), (.62, .44), (.52, .5)], 16, caps=False), (x, y, z))
        for s in (-1, 1): P(m, "Fur", rbox(.14, .5, .5, .05), (x + s * .58, y + .05, z + .27), (0, s * .12, 0))
    elif kind == "chef":
        P(m, "White", sk.lathe([(.42, 0), (.43, .55), (.62, .72), (.66, 1.0), (.5, 1.2), (0, 1.26)], 16, caps=False), (x, y, z))
    elif kind == "helmet":
        P(m, "Yellow", sk.lathe([(.66, .1), (.68, .16), (.52, .2), (.5, .45), (.34, .72), (0, .8)], 16, caps=False), (x, y, z))
        P(m, "Window", rot_x(sk.lathe([(.16, 0), (.18, .16), (0, .17)], 10, caps=False)), (x, y - .46, z + .42)); P(m, "Iron", rot_x(ring(.18, .04, 10, 5)), (x, y - .6, z + .42))
    elif kind == "goggles":
        P(m, "CoatBlue", sk.lathe([(.5, 0), (.52, .3), (.42, .64), (.2, .8), (0, .82)], 16, caps=False), (x, y, z)); P(m, "Leather", ring(.52, .06, 16, 6), (x, y, z + .3))
        for s in (-1, 1): P(m, "Ice", rot_x(sk.lathe([(.17, 0), (.16, .08), (0, .1)], 10, caps=False)), (x + s * .22, y - .5, z + .32)); P(m, "Iron", rot_x(ring(.19, .045, 10, 5)), (x + s * .22, y - .54, z + .32))
def boot(m, x, y, z, mat="Leather"):
    P(m, mat, sweep([(0, .1, 1.15), (0, .12, .5), (0, .02, .24), (0, -.36, .19), (0, -.62, .15)], ov(.44, .44, 10, 2.4), [1.08, .95, .95, .85, .55], 3), (x, y, z))
    P(m, "Coal", rbox(.46, 1.02, .12, .04), (x, y - .18, z + .06)); P(m, "Fur", ring(.24, .1, 12, 6), (x, y + .1, z + 1.15))
def shelf(m, x0, x1, y, z, d=1.3):
    for k in (-1, 1): board(m, "LightWood", (x0, y + k * d / 4, z), (x1, y + k * d / 4, z), d / 2 - .03, .16)
    for x in (x0 + .5, x1 - .5): board(m, "Iron" if False else "DarkWood", (x, y + d / 2 - .1, z - .75), (x, y - d / 2 + .25, z - .12), .2, .2, (1, 0, 0))
def outfitter():
    m = "OutfitterShop"; X, y0, y1 = 8.6, -4.4, 6.0
    floor(m, -9, 9, -4.7, 6.3, .45, (-2.5, 1.5, 4))
    for x in (-X, X):
        for y in (y0, y1): post(m, x, y, 10.7 if y < 0 else 10.2, .75, z=.3)
        wall_y(m, x, y0 + .4, y1 - .4, .5, 10.0); gable_end(m, x, -7.2, 8.2, 9.6, 14.0, 10.0)
        window(m, x + math.copysign(.12, x), 1.0, 5.6, math.copysign(1, x))
    wall_x(m, (-X + .35, 1.2, X - .35), y1, .5, 11.0)
    for y in (y0, .5, y1): board(m, "DarkWood", (-X - .5, y, 10.6 if y != .5 else 13.2), (X + .5, y, 10.6 if y != .5 else 13.2), .55, .55)
    roof(m, "RoofBlue", -10.2, 10.2, -7.2, 8.2, 9.6, 14.0)
    icicles(m, -9.5, 9.5, -7.25, 9.5, 11)
    sign(m, (0, -6.6, 11.4), 10.0, 2.6)
    for s in (-1, 1):
        board(m, "DarkWood", (s * 4.4, -6.3, 11.6), (s * 4.4, -4.0, 11.9), .3, .3)
        board(m, "DarkWood", (s * (X - .2), y0, 8.4), (s * (X - 2), y0, 10.4), .4, .4); lamp(m, s * 7.2, -6.2, 9.4, 1.1)
    counter(m, -6.0, 6.0, -5.0)
    # вешалка с полушубками
    P(m, "Iron", rod([(-7.9, 3.6, 7.6), (-.6, 3.6, 7.6)], .09, 8, 1))
    for x in (-7.6, -.9): board(m, "DarkWood", (x, 3.6, .45), (x, 3.6, 7.9), .34, .34, (0, 1, 0))
    for i, k in enumerate(("CoatRed", "CoatBlue", "CoatGreen", "Leather")): coat(m, k, -6.5 + i * 1.65, 3.6, 7.5, rot=(.25, -.2, .15, -.28)[i])
    for x, k in ((-6.4, "Leather"), (-5.8, "Leather"), (-3.6, "Coal"), (-3.0, "Coal")): boot(m, x, 3.4, .45, k)
    # полки с шапками
    for z, L in ((3.4, ("ushanka", "helmet", "santa")), (5.7, ("chef", "goggles", "ushanka")), (8.0, ("santa", "goggles", "helmet"))):
        shelf(m, .6, 7.9, 5.1, z, 1.4)
        for i, k in enumerate(L): hat(m, k, 1.7 + i * 2.5, 5.0, z + .08)
    hat(m, "santa", -4.6, -5.0, 3.33); stamp(m, "Thermos", (4.6, -5.1, 3.33)); stamp(m, "RepairKit", (2.4, -5.0, 3.33), (0, 0, .3), .8)
    P(m, "Snow", snow_pad(4, 2.4, .7, 2), (-10.2, 3, 0)); P(m, "Snow", snow_pad(3, 3.2, .8, 5), (10.0, -3, 0)); P(m, "Snow", snow_pad(8, 2.4, .7, 3), (2, 7.4, 0))
    TARGET[m] = (22, 17, 15); NOTES[m] = "Лавка ролей игрока: шапки, полушубки, инструмент. Прилавок (0, -5), Board 10 x 2.6 на (0, -6.6, 11.4)."

# ================================================================ 3. Мастерская саней
def barrel(m, x, y, z=0, h=3.0, r=1.05):
    k = 12
    for i in range(k):
        a = 2 * math.pi * i / k; q = math.pi / k * .97
        secs = [[(R * math.cos(a + e), R * math.sin(a + e), t * h) for R, e in ((r * g, -q), (r * g, q), (r * g - .16, q), (r * g - .16, -q))] for t, g in ((0, .84), (.25, .97), (.5, 1), (.75, .97), (1, .84))]
        P(m, "Wood", loft(secs), (x, y, z), grain=(0, 0, 1), ax=2)
    for t, g in ((.12, .92), (.36, 1.0), (.64, 1.0), (.88, .92)): P(m, "Iron", sk.lathe([(r * g, -.13), (r * g + .06, -.13), (r * g + .06, .13), (r * g, .13)], 18, caps=False), (x, y, z + t * h))
    P(m, "DarkWood", rbox(r * 1.1, r * 1.1, .1, .02), (x, y, z + h - .22))
def workshop():
    m = "SledWorkshop"; X, y0, y1 = 20.5, -8.0, 9.0; XM = 10.6
    floor(m, -21, 21, -8.4, 9.4, .5, (-7, 5, 0, 12), 1.5)
    for x in (-X, XM, X): post(m, x, y0, 11.4, .85, z=.3); post(m, x, y1, 11.4, .85, z=.3)
    for x in (-X, X):
        wall_y(m, x, y0 + .45, y1 - .45, .55, 11.2); gable_end(m, x, -9.8, 10.8, 11.3, 17.0, 11.6)
        window(m, x + math.copysign(.12, x), .5, 6.2, math.copysign(1, x))
    wall_x(m, (-X + .4, -7.2, 6.4, X - .4), y1, .55, 11.4)
    for y, z in ((y0, 11.4), (.5, 16.0), (y1, 11.4)):
        for a, b in ((-X - .6, -.02), (.02, X + .6)): board(m, "DarkWood", (a, y, z), (b, y, z), .7, .7)
    for x in (-X, -5, XM, X): board(m, "DarkWood", (x, y0 + .4, 11.45), (x, y1 - .4, 11.45), .5, .5); 
    for x in (-5, XM): board(m, "DarkWood", (x, .5, 11.7), (x, .5, 15.7), .5, .5, (1, 0, 0))
    roof(m, "RoofRed", -22, 22, -9.8, 10.8, 11.3, 17.0, 1.45)
    icicles(m, -21, 21, -9.85, 11.2, 20)
    sign(m, (0, -9.2, 13.6), 16.0, 2.8)
    for s in (-1, 1): board(m, "DarkWood", (s * 6, -8.9, 14.2), (s * 6, -5.6, 14.0), .35, .35); 
    # табличка роли над выставочными санями
    P(m, "Board", rbox(14.2, .3, 1.8, .04), (-4, -8.12, 9.6))
    for s in (-1, 1):
        board(m, "LightWood", (-11.3, -8.12, 9.6 + s * 1.0), (3.3, -8.12, 9.6 + s * 1.0), .26, .44, (0, 1, 0))
        for k in range(2): P(m, "Iron", rot_x(ring(.16, .045, 10, 5)), (-4 + s * 5.5, -8.1, 10.98 - k * .24), (0, 0, k * PI2))
    counter(m, 12.4, 19.4, -5.0); lamp(m, 15.9, -8.4, 10.9, 1.2); lamp(m, -16.5, -8.5, 10.9, 1.2); lamp(m, 6.6, -8.5, 10.9, 1.2)
    # верстак у задней стены
    for k in range(3): board(m, "LightWood", (-17, 6.6 + k * .72, 3.5), (1, 6.6 + k * .72, 3.5), .69, .3)
    for x in (-16.4, -8, .4):
        for y in (6.6, 8.1): post(m, x, y, 2.9, .45, z=.45)
        board(m, "DarkWood", (x, 6.8, 1.2), (x, 7.9, 1.2), .4, .3, (1, 0, 0))
    board(m, "DarkWood", (-16.2, 6.55, 3.05), (.2, 6.55, 3.05), .5, .2, (0, 1, 0))
    P(m, "Iron", rbox(.7, .5, .7, .06), (-14.6, 6.5, 4.0)); P(m, "Iron", rbox(.7, .4, .7, .06), (-14.6, 5.85, 4.0)); P(m, "Steel", rod([(-14.6, 6.4, 3.85), (-14.6, 5.3, 3.85)], .09, 8, 1)); P(m, "Steel", rod([(-15.1, 5.35, 3.85), (-14.1, 5.35, 3.85)], .05, 6, 1))
    stamp(m, "RepairKit", (-10.5, 7.3, 3.65), (0, 0, .2)); stamp(m, "Thermos", (-1.0, 7.4, 3.65))
    for i, (x, r) in enumerate(((-6.4, .8), (-5.1, .55), (-4.2, .4))): P(m, "Steel" if i % 2 else "Copper", gear(12, r * .8, r, .18, r * .3), (x, 7.4, 3.75 + i * .0), (PI2, 0, i * .3))
    # инструмент на стене
    yw = y1 - .3
    board(m, "DarkWood", (-17.5, yw, 8.7), (1.5, yw, 8.7), .4, .3, (0, 1, 0))
    stamp(m, "Axe", (-16.6, yw - .1, 4.3)); stamp(m, "Pickaxe", (-12.6, yw - .1, 4.2)); stamp(m, "Shovel", (-9.4, yw - .15, 4.1), (0, 0, 0), .85)
    saw = [(0, 0), (3.4, .35), (3.4, .95), (0, 1.25)]; P(m, "Steel", plate(saw + [], .05), (-7.6, yw - .25, 6.7)); P(m, "Wood", rbox(.9, .2, 1.1, .08), (-7.7, yw - .25, 7.3), ax=2)
    for i in range(3):                                                                        # гаечные ключи
        s = 1 - i * .18; x = -2.8 + i * .9
        P(m, "Steel", rbox(.2 * s, .1, 1.7 * s, .03), (x, yw - .22, 7.4)); P(m, "Steel", nut(.32 * s, .14), (x, yw - .22, 7.4 + .95 * s)); P(m, "Steel", nut(.26 * s, .14), (x, yw - .22, 7.4 - .95 * s))
    # лыжи и полоз за прилавком, полка с запчастями
    for i, k in enumerate(("CoatRed", "RoofBlue", "Gold")):
        x = 12.0 + i * .95; P(m, k, sweep([(x, 8.2, 9.75), (x, 8.62, 9.45), (x, 8.74, 8.8), (x, 8.3, 4), (x, 7.8, .5)], ov(.7, .16, 8, 4), [.4, .8, 1, 1, 1], 3), grain=(0, .07, 1) if k in hq.WOODS else None, ax=2)
    for z in (3.6, 6.2):
        shelf(m, 14.8, 20.0, 8.0, z, 1.5)
    P(m, "Copper", rot_x(gear(14, .75, .92, .3, .3)), (15.8, 8.0, 3.85)); stamp(m, "FuelCan" if "FuelCan" in ITEMS else "RepairKit", (17.6, 8.0, 3.7), (0, 0, .2), .8)
    P(m, "Steel", rot_x(ring(.62, .1, 18, 6)), (19.2, 8.0, 4.5)); lampz = 7.95; lamp(m, 15.8, 8.0, 8.1, 1.0); hat(m, "goggles", 17.6, 7.9, 6.28); stamp(m, "Beans", (19.0, 8.0, 6.28))
    barrel(m, 3.7, 7.6, .45); barrel(m, 6.3, 7.5, .45, 2.7, .95)
    for i, (y, z) in enumerate(((6.7, .75), (7.5, .75), (8.3, .75), (7.1, 1.15), (7.9, 1.15))): board(m, "LightWood", (-7.4 + i * .1, y, z - .02), (-1.2 + i * .13, y, z - .02), .7, .4)
    stamp(m, "LootCrate", (-19.0 + .9, -10.6, 0), (0, 0, .2), .8); barrel(m, 19.6, -10.4, 0, 2.9)
    for x, y, a, b, h in ((-22, 0, 3, 7, .9), (22, 4, 2.6, 6, .8), (0, 10.8, 14, 2.6, .8), (11, -9.6, 3, 1.6, .4)): P(m, "Snow", snow_pad(a, b, h, x + y), (x, y, 0))
    TARGET[m] = (46, 24, 18.5); NOTES[m] = "Мастерская: слева стенд для саней (середина (-4, 0)), справа прилавок (16, -5). Board 16 x 2.8 на (0, -9.2, 13.6), табличка роли (-4, -8.1, 9.6)."

if os.environ.get("BOX"):
    for k, mm in ITEMS.items():
        q = [v.co for bm in mm.values() for v in bm.verts]; print("BOX", k, [(round(min(c[i] for c in q), 2), round(max(c[i] for c in q), 2)) for i in range(3)])
    sys.exit(0)
if __name__ == "__main__":
    for f in (party_pad, outfitter, workshop): f()
    build("LobbyHub", kit.OUT)
