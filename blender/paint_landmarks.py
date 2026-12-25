"""Рисованные большие постройки: метеостанция, ледяной водопад, деревня оленеводов, ледокол.
sh blender/roadside_all.sh blender/paint_landmarks.py Models/LandmarksPainted ПАПКА_ЛОГОВ Деталь ...
Каждая постройка собрана из нескольких деталей со своей картинкой (LAYOUT). Ноль — ось дороги, постройка стоит в сторону +X (в Roblox -X), дорога |x| < 38 свободна.
Светящиеся куски: Window (гаснет без света), Beacon (мигает), Ember (костёр). Столкновения — из Models/Landmarks/collide.json плюс solid() здесь."""
import sys, os, json; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_places import *
import paint_places as pp; _hh = pp._hh
from paint_spawn import coat, hat, boot, furry, FUR, LEATHER, COAL
OLIVE2, HULL, HULLR, DECK = C(104, 142, 116), C(50, 62, 104), C(196, 62, 58), C(190, 138, 96)
LAYOUT = {"WeatherStation": [("StationHouse",), ("StationHill",), ("StationMast",), ("Generator",)],
          "FrozenFalls": [("FallsWallA",), ("FallsWallB",), ("FallsWallA", 180), ("FallsWallB", 180), ("FallsIce",), ("FallsArch",)],
          "HerdersVillage": [("VillageTents",), ("VillageYard",), ("VillageShop",), ("VillagePen",)],
          "Icebreaker": [("ShipBow",), ("ShipStern",), ("ShipTower",), ("ShipIce",)]}

class fr:
    """всё, что добавлено внутри with, переносится и поворачивается вместе"""
    def __init__(s, loc=(0, 0, 0), rot=(0, 0, 0), k=1.0, M=None): s.M = (M or Tm(loc, rot)) @ Matrix.Diagonal((k, k, k, 1))
    def __enter__(s): s.it = CUR[0]; s.n = len(ITEMS[s.it]["parts"]); s.g = {t: len(L) for t, L in GLOWS.items()}; return s
    def __exit__(s, *a):
        R3 = np.array(s.M.to_quaternion().to_matrix(), np.float32)
        for p in ITEMS[s.it]["parts"][s.n:]: p["bm"].transform(s.M); p["rot"] = R3 @ p["rot"]
        for t, L in GLOWS.items():
            if t[0] != s.it: continue
            for i in range(s.g.get(t, 0), len(L)):
                bm, l, r, k = L[i]; k = (k,) * 3 if isinstance(k, (int, float)) else k; bm.transform(s.M @ Matrix.Translation(V(l)) @ Euler(r).to_matrix().to_4x4() @ Matrix.Diagonal((*k, 1))); L[i] = (bm, (0, 0, 0), (0, 0, 0), 1)
def old_solids(land, keep=lambda b: True):
    """столкновения прежней модели: места предметов и сцен в коде рассчитаны на них"""
    for b in json.load(open("Models/Landmarks/collide.json"))["box"][land]:
        if keep(b): SOLIDS.setdefault(CUR[0], []).append([round(q, 3) for q in (*b["p"], *b["r"], *b["s"])])
def win(c, w, h, a=0, col=CREAM, tag="Window", sill=True, mull=(1, 1), t=.72):
    """окно насквозь: стекло светится с обеих сторон стены толщиной до t"""
    ca, sa = math.cos(a), math.sin(a); P = lambda x, y, z: (c[0] + x * ca - y * sa, c[1] + x * sa + y * ca, c[2] + z); R_ = (0, 0, a); G(rbox(w, t, h, .04), c, R_, tag=tag); f = .36
    for e in (-1, 1): bx(col, (f, t + .3, h + f * 2), P(e * (w / 2 + f / 2 - .05), 0, 0), R_, .07, boards(9, 2, 0, joint=0)); bx(col, (w + f * .6, t + .28, f), P(0, 0, e * (h / 2 + f / 2 - .05)), R_, .07, boards(9, 0, 2, joint=0))
    for i in range(mull[0]): slab(col, (.17, t + .14, h), P(w * ((i + 1) / (mull[0] + 1) - .5), 0, 0), R_)
    for i in range(mull[1]): slab(col, (w, t + .12, .17), P(0, 0, h * ((i + 1) / (mull[1] + 1) - .5)), R_)
    if sill: bx(col, (w + 1.2, .7, .28), P(0, -t / 2 - .2, -h / 2 - .4), R_, .07); ledge(-w / 2 - .45, w / 2 + .45, 0, -h / 2 - .27, .65, .3, a, int(abs(c[0]) * 7), P(0, -t / 2 - .22, 0))
def rod(a, b, r, col=IRON, n=6, fn=None, dens=.6): log(a, b, r, col, n, fn or iron_fn, dens, "matte")

# ================================================================ метеостанция
def StationHouse():
    item("StationHouse", 2048, note="Метеостанция: дом"); old_solids("WeatherStation", lambda b: not (b["m"] == "Wood" and abs(b["s"][0] - 19.545) < .01)); q = random.Random(2)
    ins = lambda k: (k.P[:, 0] > 64.2) & (k.P[:, 0] < 75.8) & (k.P[:, 1] > -5.8) & (k.P[:, 1] < 9.8)
    def wall(ax):
        def f(k):
            i = ins(k); k.over(C(226, 188, 140), i * 1.0); boards(1.0, 2, ax, .06, 0)(k); k.over(CREAM, line(k.P[:, 2] - 8.95, .5) * ~i * .95); k.over(CREAM, line(k.P[:, 2] - 16.1, .4) * ~i * .9); d = 9.4 - k.P[:, 2] + .7 * fbm(k.P, .8, 5); k.over(SNOWB, sm(-.05, .12, d) * ~i); k.over(SNOWC, sm(.1, .3, d) * ~i)
        return f
    with fr((70, 2, 8), (0, 0, -PI2)):
        bx(STONE, (17.2, 13.2, 1.6), (0, 0, -.56), fn=seq(stone_fn(1.5, .8), snowtop(.6)), dens=.6); bx(WOODL, (15.6, 11.6, .34), (0, 0, .33), r=.04, fn=boards(1.2, 1, 0), dens=.8)
        W = lambda x0, x1, z0, z1: bx(RED, (x1 - x0, .6, z1 - z0), ((x0 + x1) / 2, -6, (z0 + z1) / 2), r=.04, fn=wall(0)); W(-8.3, -2.4, .2, 8.6); W(1.4, 8.3, .2, 8.6); W(-2.45, 1.45, 7.1, 8.6)
        bx(RED, (16.6, .6, 8.4), (0, 6, 4.4), r=.04, fn=wall(0)); [bx(RED, (.6, 11.6, 8.4), (s * 8, 0, 4.4), r=.04, fn=wall(1)) for s in (-1, 1)]
        for sx in (-1, 1):
            for sy in (-1, 1): bx(CREAM, (.95, .95, 8.4), (sx * 8.05, sy * 6.05, 4.4), fn=seq(boards(9, 2, 0, joint=0), frost(9.3)), dens=.8)
        bx(C(214, 170, 124), (15.4, 11.4, .3), (0, 0, 8.55), r=.03, fn=boards(1.3, 1, 0), dens=.6)
        rf = Roof(15.4, 9.6, 8.1, 13.9, .2, .35, PI2); rf.tiles(C(58, 124, 168), .5, 7, 5); rf.snow(.5, .62, 1.15, 4, 20)
        for s in (-1, 1):
            rf.end(s * 6, 8.1, CREAM, .5, 8.3, boards(1.1, 2, 1, joint=0), .8); win((0, s * 6, 11.0), 1.7, 1.5, 0 if s < 0 else PI, C(214, 58, 58), sill=False)
            for e in (-1, 1): P = [V((e * 9.6 * v, s * 7.8, rf.z(-7.6, v) + .1)) for v in (1.02, .7, .38, 0)]; [bar(a + (a - b).normalized() * .12, b, .4, .85, CREAM) for a, b in zip(P, P[1:])]
        [icicles(-7.4, 7.4, s * -9.55, 8.05, 9, 3 + s, PI2 * 1, .4, 1.2) for s in (-1, 1)]
        for x in (4.9, -5.3): win((x, -6, 6.0), 2.4, 2.6)
        for y in (-1.6, 2.8): win((8, y, 6.0), 2.2, 2.6, PI2)
        # дверь открыта наружу, порог, фонарь
        for s, x in ((-1, -2.55), (1, 1.55)): bx(CREAM, (.45, 1.0, 7.0), (x, -6, 3.7), fn=boards(9, 2, 0, joint=0))
        bx(CREAM, (5.2, 1.05, .5), (-.5, -6, 7.3), fn=boards(9, 0, 2, joint=0)); ledge(-3.0, 2.0, -6.4, 7.54, .6, .34, seed=3)
        def dr(k): boards(.92, 2, 0, .06, 0)(k); m = box2(k.L[:, 0], k.L[:, 2], 0, 1.6, 1.0, .95); k.over(CREAM, box2(k.L[:, 0], k.L[:, 2], 0, 1.6, 1.25, 1.2)); pane(k, m); k.over(IRON, np.maximum(line(k.L[:, 2] + .3, .26), line(k.L[:, 2] + 2.4, .26)) * (k.L[:, 0] < .8)); k.over(GOLD, sm(.24, .18, np.hypot(k.L[:, 0] - 1.45, k.L[:, 2] + .7)))
        bx(C(52, 142, 116), (3.7, .34, 6.3), (-2.99, -8.17, 3.65), (0, 0, math.atan2(-.956, -.292)), fn=dr, dens=1.3)
        bx(WOODL, (6.2, 3.4, .36), (-.5, -7.9, .15), fn=seq(boards(.95, 0, 1), top_snow(1.05, .7)), dens=.9)
        lantern((2.7, -7.0, 6.0), .85); bar((2.7, -6.2, 7.35), (2.7, -7.3, 7.35), .24, .24, IRON, iron_fn, kind="matte")
        def plate_(k): k.over(CREAM, sm(.1, .02, np.abs(np.hypot(k.L[:, 0], k.L[:, 2]) - .85) - .1)); k.over(CREAM, sm(.05, 0, np.minimum(np.abs(k.L[:, 0]), np.abs(k.L[:, 2])) - .1) * (np.hypot(k.L[:, 0], k.L[:, 2]) < .8))
        add(BLUE, lathe([(0, 0), (1.25, 0), (1.25, .16), (1.15, .24), (0, .24)], 20), (-.5, -6.32, 9.2), (PI2, 0, 0), kind="candy", fn=lambda k: (lambda r, a: (k.over(CREAM, line(r - 1.05, .12)), k.over(CREAM, sm(.05, 0, np.abs(((a / (PI / 3)) % 1) - .5) * r - .09) * (r < .85))))(np.hypot(k.L[:, 0], k.L[:, 1]), np.arctan2(k.L[:, 1], k.L[:, 0])), dens=1.2)
        # стол с рацией, карта, лампа
        bx(WOODL, (7.0, 3.7, .32), (.3, 3.7, 2.84), fn=boards(.92, 0, 1, joint=0)); [bar((x, y, .5), (x, y, 2.7), .34, .34) for x in (-2.8, 3.4) for y in (2.2, 5.2)]; bx(WOOD, (6.6, .3, .7), (.3, 2.15, 2.35), fn=boards(.7, 0, 2, joint=0)); bx(WOOD, (2.2, 2.9, 1.9), (2.4, 3.8, 1.6), fn=lambda k: (boards(9, 0, 2, joint=0)(k), k.shadow(line(k.L[:, 2] - .1, .06) * .7), [k.over(GOLD, sm(.14, .1, np.hypot(k.L[:, 0], k.L[:, 2] - z))) for z in (.5, -.45)]))
        def radio(k):
            f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(C(232, 224, 200), box2(x, z, 0, 0, 1.12, .72) * f); [(k.over(DARK, sm(.36, .32, np.hypot(x - u, z - .28)) * f), k.over(C(150, 226, 210), sm(.29, .25, np.hypot(x - u, z - .28)) * f), k.over(RED, line((x - u) * .8 - (z - .2) * .6, .06) * (np.hypot(x - u, z - .28) < .24) * (z > .2) * f)) for u in (-.62, .15)]
            [k.over(c, sm(.13, .1, np.hypot(x - u, z + .38)) * f) for u, c in ((-.85, DARK), (-.45, RED), (-.05, DARK), (.35, GOLD))]; k.over(DARK, line((z * 7) % 1 - .5, .4) * box2(x, z, .78, .2, .25, .42) * f)
        bx(OLIVE2, (2.6, 1.4, 1.8), (1.55, 4.85, 3.9), r=.12, fn=radio, kind="matte", dens=1.8); bx(OLIVE2 * .9, (1.8, 1.3, 1.4), (-.8, 4.9, 3.7), r=.12, fn=radio, kind="matte", dens=1.6); lath(DARK, [(1.0, 4.2, 3.2), (.6, 3.4, 3.05), (.1, 3.3, 3.3), (0, 3.2, 3.6)], .06, 5, 3, lambda k: None, "matte", .5); add(STEEL, ball(.22, 9, 6), (0, 3.2, 3.75), kind="matte", dens=.7)
        torus_ = [add(DARK, torus(.42, .09, 12, 5, 0, .5), (-.8, 4.8, 4.5), kind="matte", dens=.6)]; [add(RED, lathe([(0, 0), (.24, 0), (.28, .12), (.2, .24), (0, .24)], 9), (-.8 + s * .42, 4.8, 4.38), kind="matte", dens=.7) for s in (-1, 1)]
        def mp(k):
            x, z = k.L[:, 0], k.L[:, 2]; n = fbm(k.L, .9, 4); k.over(C(150, 204, 232), sm(-.05, .05, n)); k.over(C(120, 178, 220), line(n, .05)); k.over(WHITE, sm(.75, .9, n + .3)); d = np.abs(z - .55 * np.sin(x * 1.4 + .6)); k.over(RED, sm(.07, .03, d) * (((x * 3.2) % 1) < .6) * (np.abs(x) < 1.7)); k.over(RED, sm(.18, .14, np.hypot(x - 1.75, z - .55 * math.sin(1.75 * 1.4 + .6)))); k.over(WOODD, np.maximum(np.abs(x) - 2.05, np.abs(z) - 1.25) > -.0)
        bx(CREAM, (4.4, .14, 2.8), (.6, 5.62, 6.5), r=.03, fn=mp, dens=1.8); lantern((-2.6, 4.9, 3.75), .8)
        for u, v, a in ((-1.9, 2.7, .3), (2.9, 2.6, -.2)): bx(CREAM, (1.0, .75, .04), (u, v, 3.02), (0, 0, a), .01, lambda k: k.over(C(120, 130, 170), line((k.L[:, 1] * 6) % 1 - .5, .25) * (np.abs(k.L[:, 0]) < .38) * .8), "cream", 1.2)
        # табурет, койка, печка, полка, полушубок, половик
        add(WOODL, lathe([(0, 0), (.8, 0), (.82, .24), (.74, .3), (0, .3)], 12), (.8, .4, 1.95), kind="wood", fn=lambda k: k.shadow(line((np.hypot(k.L[:, 0], k.L[:, 1]) * 3) % 1 - .5, .2) * .4)); [log((.8 + .62 * math.cos(a), .4 + .62 * math.sin(a), .5), (.8 + .42 * math.cos(a), .4 + .42 * math.sin(a), 2.0), .12, WOODD, 6) for a in (.4, 2.5, 4.6)]
        for x in (5.1, 7.5): [log((x, y, .5), (x, y, 3.3 if y > 3 else 2.7), .24, WOODL, 8) for y in (-.5, 5.3)]
        for y in (-.45, 5.25): bx(WOOD, (2.2, .3, 1.3), (6.3, y, 2.2), fn=boards(.65, 0, 2, joint=0))
        bx(WOOD, (2.5, 5.8, .5), (6.3, 2.4, 1.5), fn=boards(.8, 1, 0, joint=0)); bx(CREAM, (2.3, 5.4, .5), (6.3, 2.4, 1.95), r=.2, kind="felt", fn=cloth()); bx(BLUE, (2.55, 3.9, .5), (6.3, 1.55, 2.12), r=.22, kind="felt", fn=seq(cloth(), lambda k: (k.over(CREAM, line((k.L[:, 1] / 1.3) % 1 - .5, .16)), k.over(GOLD, line(k.L[:, 1] - 1.55, .22))))); bx(CREAM, (1.9, 1.1, .5), (6.3, 4.5, 2.4), (.15, 0, 0), .22, cloth(), "felt")
        bx(STONE, (3.4, 3.2, .3), (-6.0, 2.6, .55), fn=stone_fn(1.1, .5)); bx(IRON, (2.5, 2.3, 2.4), (-6.0, 2.6, 2.05), r=.22, fn=lambda k: (iron_fn(k), k.over(STEEL, (k.NL[:, 1] < -.5) * line(np.maximum(np.abs(k.L[:, 0]) - .75, np.abs(k.L[:, 2] + .1) - .6), .09) * .8)), kind="matte"); bx(IRON * 1.15, (2.8, 2.6, .26), (-6.0, 2.6, 3.35), fn=iron_fn, kind="matte"); G(rbox(1.2, .16, .85, .04), (-6.0, 1.45, 1.95), tag="Ember"); [slab(DARK, (.12, .14, 1.0), (-6.4 + i * .4, 1.36, 1.95), kind="matte") for i in range(3)]
        rod((-6.0, 3.1, 3.4), (-6.0, 3.1, 14.2), .42, IRON, 10); add(IRON, lathe([(.95, 0), (1.0, .1), (.2, .7), (0, .75)], 10), (-6.0, 3.1, 14.5), kind="matte", fn=iron_fn, dens=.7); puff((-6.0, 3.1, 14.9), .75, .5, 9); add(STEEL, lathe([(1.0, 0), (.95, .15), (.5, .7), (.44, .7)], 10), (-6.0, 3.1, 10.2), kind="matte", fn=iron_fn, dens=.6)
        add(RED, lathe([(0, 0), (.55, 0), (.62, .3), (.42, .72), (.18, .8), (0, .95)], 12), (-6.4, 2.1, 3.5), kind="candy", fn=lambda k: k.over(CREAM, line(k.L[:, 2] - .35, .14)))
        with fr((-7.05, -2.2, 4.3), (0, 0, PI2)): bx(WOODL, (4.4, 1.1, .22), (0, 0, 0), fn=boards(.6, 0, 1, joint=0)); [bar((x, .5, -.8), (x, -.35, -.1), .2, .18) for x in (-1.7, 1.7)]; shelfgoods(-2.0, .6, 0, .12, 9, 3); thermos((1.4, 0, .12), .8)
        coat(-3.9, -5.15, 6.9, C(210, 72, 60), PI); bx(WOODD, (2.2, .2, .4), (-4.2, -5.6, 6.95), fn=boards(9, 0, 2, joint=0))
        add(BLUE, lathe([(0, .06), (2.3, .06), (2.42, 0)], 20), (-1.6, -2.2, .5), scale=(1.15, .85, 1), kind="felt", fn=lambda k: (lambda r: (k.over(CREAM, line((r * 1.2) % 1 - .5, .22)), k.over(RED, line(r - 1.5, .3))))(np.hypot(k.L[:, 0], k.L[:, 1])))
        slab(WOODD, (.2, .2, .6), (0, 0, 8.2)); lantern((0, 0, 6.7), .75, .4)
        GLOWS[("StationHouse", "Window")] += GLOWS.pop(("StationHouse", ""), [])
        with fr((9.35, -2.3, .1), (0, 0, PI2)): firewood(-2.2, 0, 0, 6, 3, 1.9, .38, .82); ledge(-2.3, 2.2, 0, 2.05, 1.7, .5, seed=8)
    for x, y, a, b, h, i in ((77.6, 2, 1.9, 6.5, 1.5, 1), (72.5, 11.6, 4.0, 1.7, 1.0, 2), (73.5, -7.8, 2.8, 1.6, 1.1, 3), (62.6, 9.4, 1.9, 1.9, .9, 4), (62.4, -4.2, 1.5, 2.0, .8, 5)): drift((x, y, 7.9), a, b, h, i, 14, 5, -.4, .15)

SX = lambda x: 4.24 + .483 * (x - 48.8)                                        # высота лестницы над осью x
def StationHill():
    item("StationHill", 2048, note="Метеостанция: холм с лестницей"); solid(48.8, -6, 3.8, 19.545, 7, .8, (0, -math.atan(.483), 0))
    bm = lathe([(31.5, -1.4), (30.8, .2), (29.0, 1.6), (27.4, 3.3), (26.0, 5.0), (24.6, 6.5), (23.2, 7.5), (21.4, 7.95), (17, 8.0), (11, 8.0), (5, 8.0), (0, 8.0)], 56); bm.transform(Matrix.Translation((76, 4, 0)))
    for v in bm.verts:
        p = v.co; r = math.hypot(p.x - 76, p.y - 4)
        if r > 20: k = min(1, (r - 20) / 5); d = V((p.x - 76, p.y - 4, 0)).normalized(); p += d * k * (1.8 * nz.noise(p * .09) + .7 * nz.noise(p * .25)); p.x = max(p.x, 41.5)
        if p.x < 60: t = sm(5.4, 3.4, abs(p.y + 6)); p.z = p.z * (1 - t) + min(p.z, SX(p.x) - .55) * t
    def hill(k):
        snow(k); st = sm(.72, .5, k.N[:, 2]); n = fbm(k.P, .22, 5); k.over(SNOWD, st * sm(-.1, .3, n) * .6); q = k.P * [1, 1, 2.2]; e, h, h2 = vor(q + np.stack([noise(k.P, .4, s) for s in (5, 6, 7)], 1) * .8, 2.8, 4); m = sm(.62, .5, k.N[:, 2]) * sm(.12, .2, n) * (k.P[:, 2] > .8)
        k.over(ROCK3, m); k.over(lite(ROCK3), m * (h > .6) * .4); k.over(cool(ROCK3), m * (h < .3) * .5); k.over(cool(cool(ROCK3)), m * sm(.14, .05, e))
        # тропа от лестницы к двери и к генератору
        for a, b in (((57, -6), (60.5, -3)), ((60.5, -3), (61, 2.5)), ((61, 2.5), (61.5, 11.5)), ((61.5, 11.5), (67, 14.2))):
            a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((k.P[:, :2] - a) @ d) / (d @ d), 0, 1); w = np.hypot(*(k.P[:, :2] - a - t[:, None] * d).T) + .5 * noise(k.P, .9, 6); u = sm(1.9, 1.1, w) * (k.N[:, 2] > .8); k.over(SNOWB, u * .9); f, h = dots(k, 1.0, .3, 8, .5, .8); k.over(SNOWD, sm(.04, -.04, f) * u * .9)
    add(SNOWC, bm, kind="cream0", fn=hill, dens=.55)
    # лестница
    for s in (-1, 1): bar((40.6, -6 + s * 3.1, SX(40.6) - .75), (58.0, -6 + s * 3.1, SX(58) - .75), .5, .9, WOODD)
    for i in range(10): x = 41.3 + i * 1.8; bx(WOODL if i % 3 else WOOD, (1.45, 7.2, .36), (x, -6, SX(x) - .12), (0, 0, .02 * (i % 3 - 1)), .07, seq(boards(.72, 1, 0, .05, 0), lambda k: k.over(SNOWC, sm(2.5, 3.2, np.abs(k.L[:, 1]) + .8 * fbm(k.P, .8, 3)) * (k.N[:, 2] > .5))), dens=1.1)
    for s in (-1, 1):
        for i in range(4): x = 42 + i * 5.1; log((x, -6 + s * 3.5, SX(x) - 1.2), (x, -6 + s * 3.5, SX(x) + 3.0), .26, WOODL, 8); puff((x, -6 + s * 3.5, SX(x) + 2.95), .38, .34, 8)
        for i in range(3): x = 42 + i * 5.1; rope((x, -6 + s * 3.5, SX(x) + 2.6), (x + 5.1, -6 + s * 3.5, SX(x + 5.1) + 2.6), .13, .35)
    for x, y, z, sz, sd, c in ((50.5, -20, .8, 4.0, 1, ROCK), (47.2, 8.5, .6, 3.2, 2, ROCK2), (54.5, 24, 1.0, 4.4, 3, ROCK), (69, -26, .9, 4.6, 4, ROCK2), (92, -24, .8, 4.2, 5, ROCK), (105, 6, .8, 4.0, 6, ROCK2), (84, 33.5, .9, 4.6, 7, ROCK), (47.5, -13.5, .3, 1.8, 8, ROCK3), (50.4, 13.5, .5, 2.0, 9, ROCK3), (59.8, -22.5, .4, 2.2, 10, ROCK3)):
        stone((sz * 1.1, sz, sz * .95), (x, y, z), (.12, -.1, sd * 1.7), 20 + sd, 24, c, h=min(.9, sz * .2)); solid(x, y, sz * .4, sz * 1.7, sz * 1.6, sz * 1.5)
    for x, y, a, b, h, i in ((46.4, 2.0, 3.4, 2.6, 1.3, 1), (53.5, -16.5, 3.0, 2.4, 1.2, 2), (60, 27, 4.4, 2.8, 1.6, 3), (76, -28, 5.0, 2.8, 1.5, 4), (100, 24, 5.0, 4.0, 1.8, 5), (104, -10, 3.4, 5.0, 1.7, 6)): drift((x, y, -.1), a, b, h, i, 14, 5, -1.0, .2)
    for x, y, a, b, h, i in ((88, 16, 4.5, 3.0, .8, 7), (80, -10, 4.0, 2.6, .8, 8), (90, 2, 3.0, 5.0, .8, 9)): drift((x, y, 7.9), a, b, h, i, 13, 4, -.5, .2)

def StationMast():
    item("StationMast", 2048, note="Метеостанция: мачта, приборы, навес"); T = 8.0; mx, my, H = 86.0, -8.0, 48.0
    lg = lambda j, z: V((mx + math.cos(j * 2 * PI / 3 + PI) * 2.7 * (1 - .55 * z / H), my + math.sin(j * 2 * PI / 3 + PI) * 2.7 * (1 - .55 * z / H), T + z))
    stripe = lambda k: (iron_fn(k), k.over(CREAM, (np.floor((k.P[:, 2] - T) / 6) % 2 == 1) * 1.0), k.shadow(line(((k.P[:, 2] - T) / 6) % 1 - .0, .03) * .5), k.shadow(sm(.1, .6, fbm(k.P, .9, 2)) * .25))
    bx(STONE, (7.2, 7.2, 1.2), (mx, my, T + .3), r=.15, fn=seq(stone_fn(1.6, .7), snowtop(.7)))
    for j in range(3): log(lg(j, .3), lg(j, H), .36, C(222, 66, 60), 8, stripe, .7, "matte")
    for i in range(8):
        za, zb = i * 6.0, i * 6.0 + 6
        for j in range(3):
            log(lg(j, zb - .2), lg(j + 1, zb - .2), .2, C(222, 66, 60) if i % 2 == 0 else CREAM, 6, iron_fn, .5, "matte"); a, b = (j, j + 1) if (i + j) % 2 else (j + 1, j); log(lg(a, za + .4), lg(b, zb - .5), .15, STEEL, 5, iron_fn, .4, "matte")
            add(IRON, ball(.5, 8, 5), lg(j, zb - .2), kind="matte", fn=iron_fn, dens=.5)
    for t in (.34, .66): log(lg(1, .5).lerp(lg(2, .5), t), lg(1, H).lerp(lg(2, H), t), .11, STEEL, 5, iron_fn, .4, "matte")
    for i in range(36): z = 1.2 + i * 1.28; a, b = lg(1, z), lg(2, z); slab(STEEL, ((a - b).length * .34, .14, .14), (a + b) / 2, (0, 0, math.atan2(*(a - b).yx)), kind="matte", dens=.4)
    add(IRON, lathe([(0, 0), (1.9, 0), (1.9, .3), (.5, .5), (.3, 1.0), (.26, 4.0), (0, 4.0)], 12), (mx, my, T + H - .1), kind="matte", fn=iron_fn); G(ball(.95, 12, 8), (mx, my, T + H + 4.9), tag="Beacon"); add(IRON, lathe([(1.05, 0), (1.1, .25), (.95, .35), (0, .35)], 12), (mx, my, T + H + 3.85), kind="matte", fn=iron_fn, dens=.7); [rod((mx + .98 * math.cos(a), my + .98 * math.sin(a), T + H + 4.1), (mx + .5 * math.cos(a), my + .5 * math.sin(a), T + H + 6.0), .08, IRON, 5) for a in (.5, 2.6, 4.7)]
    for z, a in ((T + H + 1.8, 0), (T + H + 3.0, PI2)):
        d = V((math.cos(a), math.sin(a), 0)); c = V((mx, my, z)); rod(c - d * 2.6, c + d * 2.6, .13, STEEL); [rod(c + d * s - V((0, 0, .9)), c + d * s + V((0, 0, .9)), .1, STEEL, 5) for s in (-2.4, -1.3, 1.3, 2.4)]
    for z in (.45, .8): p = lg(0, H * z); rod(p, p - V((1.1, 0, 0)), .12); G(ball(.52, 10, 7), p - V((1.2, 0, -.6)), tag="Beacon"); add(IRON, lathe([(0, 0), (.5, .02), (.5, .24), (0, .26)], 9), p - V((1.2, 0, .0)), kind="matte", dens=.6)
    p = lg(0, 27); add(CREAM, lathe([(0, 0), (.35, 0), (1.8, .5), (2.0, .95), (1.85, .98), (1.0, .5), (0, .35)], 16), p - V((.4, 0, 0)), (0, -PI2 - .15, 0), kind="candy", fn=lambda k: k.over(RED, line(np.hypot(k.L[:, 0], k.L[:, 1]) - 1.5, .25)))
    for j in range(3):
        for h, r in ((.68, 14.0), (.4, 9.0)):
            an = j * 2 * PI / 3 + PI; b = V((mx + math.cos(an) * r, my + math.sin(an) * r, T)); ground = 8 if math.hypot(b.x - 76, b.y - 4) < 22 else 4.5; b.z = ground + .3; rope(lg(j, H * h), b, .085); bx(STONE, (1.5, 1.5, 1.0), b, r=.15, fn=seq(stone_fn(1.5, 1), snowtop(.6)), dens=.6)
    # навес генератора
    for i in range(6): bx(WOODL if i % 2 else WOOD, (9.0, .96, .24), (70.2, 15.6 + i * .99, T + .06), fn=boards(9, 0, 1), dens=.8)
    for x in (66, 74):
        for y, h in ((15.2, 6.3), (20.8, 5.5)): log((x, y, T - .3), (x, y, T + h), .36, WOOD, 8, seq(round_fn(), frost(T + .9)))
        bar((x, 14.4, T + 6.45), (x, 21.6, T + 5.35), .4, .45); bar((x, 15.3, T + 4.6), (x + (2 if x < 70 else -2), 15.3, T + 6.1), .3, .3)
    [bar((65.4, y, T + z), (74.6, y, T + z), .45, .4) for y, z in ((15.2, 6.1), (20.8, 5.25))]; lean_roof(8.6, 6.6, T + 6.65, T + 5.35, C(58, 124, 168), .7, .3, 3, (70, 18), .84, .75); icicles(65, 75, 14.0, T + 6.5, 8, 5)
    for i in range(3): bx(RED, (8.4, .3, 1.02), (70, 21.05, T + .75 + i * 1.05), fn=boards(9, 0, 2, .08), dens=.9)
    lantern((67.0, 15.2, T + 4.4), .75, .4)
    lath(DARK, [(67.5, 18.0, T + 1.45), (66.8, 17.6, T + .4), (66.4, 15.6, T + .28), (66.8, 13, T + .1), (66.6, 11.2, T + .1), (66.8, 10.6, T + .7), (66.8, 10.55, T + 3.2)], .13, 6, 3, lambda k: None, "matte", .5); bx(STEEL, (1.4, .5, 1.7), (66.8, 10.6, T + 3.9), fn=lambda k: k.over(YEL, sm(.05, 0, np.abs(k.L[:, 0]) + np.abs(k.L[:, 2]) - .5) * (np.abs(k.NL[:, 1]) > .5)), kind="matte")
    barrel((77.0, 17.2, T), 1.0, C(222, 74, 62), snow=True); barrel((78.8, 19.5, T), 1.0, TEAL, snow=True); barrel((76.1, 21.4, T + 1.05), 1.0, C(222, 74, 62), PI2 + .25); drift((77.8, 22.6, T - .1), 2.6, 1.2, .9, 4, 12, 4, -.4, .1)
    # анемометр и флюгер
    ax, ay = 60.0, 16.0; add(STONE, lathe([(0, 0), (1.0, 0), (.9, .6), (0, .7)], 9), (ax, ay, T - .1), kind="matte", dens=.6); rod((ax, ay, T), (ax, ay, T + 9.6), .22, CREAM, 8, lambda k: k.over(RED, (np.floor(k.P[:, 2] / 1.6) % 2 == 0) * 1.0)); add(RED, ball(.42, 10, 6), (ax, ay, T + 9.7), kind="candy", dens=.8)
    for i in range(3): a = i * 2 * PI / 3 + .3; c = V((ax + math.cos(a) * 1.8, ay + math.sin(a) * 1.8, T + 9.55)); rod((ax, ay, T + 9.55), c, .1, STEEL, 5); add(RED, lathe([(0, -.65), (.4, -.5), (.66, -.12), (.7, .1), (.58, .1), (.35, -.35), (0, -.45)], 12), c, (PI2, 0, a), kind="candy", fn=lambda k: k.over(CREAM, sm(-.02, .04, k.L[:, 2])))
    with fr((ax, ay, T + 7.6), (0, 0, .4)): rod((-2.0, 0, 0), (1.6, 0, 0), .1, STEEL, 5); add(YEL, prism([(1.2, -.12), (2.6, -.75), (2.2, 0), (2.6, .75), (1.2, .12)], .14, .03), kind="candy"); add(RED, lathe([(.34, 0), (0, .8)], 8), (-1.9, 0, 0), (0, -PI2, 0), kind="candy", dens=.8)
    # будка с жалюзи
    X, Y = 62.0, -11.0
    for sx in (-1, 1):
        for sy in (-1, 1): bar((X + sx * 1.15, Y + sy * 1.0, T - .2), (X + sx * 1.15, Y + sy * 1.0, T + 5.7), .3, .3, CREAM)
        bar((X + sx * 1.15, Y - 1.0, T + .7), (X + sx * 1.15, Y + 1.0, T + 2.9), .2, .2, CREAM)
    def louv(k): sd = np.abs(k.N[:, 2]) < .5; f = (k.L[:, 2] / .36) % 1; k.shadow(sd * sm(.55, .1, f) * .8); k.glow(sd * sm(.7, .95, f) * .5)
    bx(CREAM, (2.3, 2.0, 2.5), (X, Y, T + 4.4), fn=louv, dens=1.4); bx(BLUE, (3.3, 3.0, .3), (X, Y, T + 5.85), (0, .1, 0), .08, boards(.8, 0, 1, joint=0)); quilt(X - 1.5, X + 1.5, Y - 1.35, Y + 1.35, T + 6.05, .7, 3, None, 1.0, .1)
    # тарелка
    dx, dy = 91.0, 14.0; bx(STONE, (2.8, 2.8, .9), (dx, dy, T + .1), fn=stone_fn(1.2, .6), dens=.7); rod((dx, dy, T), (dx, dy, T + 4.6), .42, STEEL, 10); dq = V((-.55, -.5, .62)).normalized(); e = tuple(dq.to_track_quat('Z', 'Y').to_euler()); c = V((dx, dy, T + 5.2)); M3 = Euler(e).to_matrix()
    add(CREAM, lathe([(0, -.35), (.8, -.3), (2.2, .2), (3.4, 1.1), (3.9, 1.9), (3.8, 2.05), (3.2, 1.35), (2.0, .5), (0, .1)], 24), c, e, kind="candy", fn=lambda k: (lambda r: (k.over(RED, line(r - 3.2, .4)), k.shadow(line((np.arctan2(k.L[:, 1], k.L[:, 0]) / (PI / 4)) % 1 - .5, .03) * .5)))(np.hypot(k.L[:, 0], k.L[:, 1]))); [rod(c + M3 @ V((math.cos(a) * 3.3, math.sin(a) * 3.3, 1.4)), c + dq * 3.9, .1, STEEL, 5) for a in (0, 2.1, 4.2)]; add(RED, lathe([(0, 0), (.32, .1), (.4, .6), (.3, .95), (0, 1.0)], 10), c + dq * 3.4, e, kind="candy"); add(IRON, rbox(1.2, 1.2, .9, .15), c - dq * .6, e, kind="matte", fn=iron_fn)
    # метеозонд
    zx, zy = 82.0, 20.5
    def bal(k): w = np.floor(k.W[:, 1] * 12) % 2; k.over(CREAM, w * 1.0); t = (k.W[:, 1] * 12) % 1; k.shadow(sm(.08, .02, np.minimum(t, 1 - t)) * .5); k.over(BLUE, line(k.L[:, 2] - 3.3, .6)); k.glow(sm(.4, .95, k.N @ np.array([-.4, -.5, .75])) * .4)
    add(C(226, 70, 64), lathe([(0, -.1), (.3, -.1), (.34, .4), (1.5, 1.6), (2.8, 3.2), (3.35, 5.1), (2.9, 7.0), (1.7, 8.2), (0, 8.7)], 24), (zx, zy, T + 9.4), (.08, .06, 0), kind="candy", fn=bal, dens=1.0); rope((zx, zy, T + 9.4), (zx, zy, T + .5), .11); bx(ORANGE, (1.3, 1.3, 1.4), (zx, zy, T + 5.6), r=.15, fn=lambda k: k.over(CREAM, line(k.L[:, 2], .4)), kind="candy"); bx(IRON, (1.5, 1.5, .6), (zx, zy, T + .2), fn=iron_fn, kind="matte"); add(IRON, torus(.36, .1, 10, 5), (zx, zy, T + .75), kind="matte", dens=.6)

def Generator():
    item("Generator", 1024, note="Метеостанция: генератор"); BD = C(248, 178, 56)
    with fr((70, 18, 8.16)):
        for s in (-1, 1): bx(IRON, (5.0, .34, .4), (0, s * .85, .2), fn=iron_fn, kind="matte"); [bx(IRON, (.34, 1.9, .3), (x, 0, .45), fn=iron_fn, kind="matte") for x in ((-1.9, 1.9) if s < 0 else ())]
        def body(k):
            f = np.abs(k.NL[:, 1]) > .5; x, z = k.L[:, 0], k.L[:, 2]; k.shadow(sm(0, .7, fbm(k.P, .9, 3)) * .3); k.over(DARK, box2(x, z, -.75, .05, .7, .62) * f); k.over(STEEL, box2(x, z, -.75, .05, .62, .54) * f * line((z * 5) % 1 - .5, .45)); st = ((x + z) / .5) % 1 < .5; k.over(DARK, line(z + .78, .24) * st * f)
            P_ = [(.15, .62), (-.35, -.08), (0, -.08), (-.15, -.6), (.38, .14), (.03, .14)]; ins_ = np.zeros(len(x), bool); u, v = x - .95, z - .05                       # молния
            for (x0, y0), (x1, y1) in zip(P_, P_[1:] + P_[:1]): ins_ ^= ((y0 > v) != (y1 > v)) & (u < (x1 - x0) * (v - y0) / (y1 - y0 + 1e-9) + x0)
            k.over(CREAM, sm(.74, .70, np.hypot(u, v)) * f); k.over(C(214, 62, 58), ins_ * f * 1.0)
        bx(BD, (3.3, 1.75, 1.9), (-.55, 0, 1.55), r=.16, fn=body, kind="candy", dens=1.5); add(C(214, 62, 58), rbox(2.7, 1.5, .6, .22), (-.7, 0, 2.7), kind="candy", fn=lambda k: k.over(CREAM, line(k.L[:, 2], .16))); add(IRON, lathe([(0, 0), (.3, 0), (.3, .18), (0, .2)], 9), (-1.3, 0, 3.0), kind="matte", dens=.7)
        add(STEEL, lathe([(0, 0), (.75, 0), (.85, .1), (.85, 1.15), (.75, 1.3), (.35, 1.35), (.3, 1.5), (0, 1.5)], 14), (1.05, 0, 1.45), (0, PI2, 0), kind="matte", fn=lambda k: (iron_fn(k), k.over(DARK, line((k.W[:, 1] * 14) % 1 - .5, .3) * line(k.L[:, 2] - .62, .8)))); add(DARK, torus(.62, .13, 14, 6), (2.5, 0, 1.45), (0, 0, PI2), kind="matte", dens=.7); rod((2.5, 0, 1.45), (2.5, 0, 2.0), .1, STEEL, 5)
        def panel(k):
            f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; [(k.over(CREAM, sm(.24, .2, np.hypot(x - u, z - .2)) * f), k.over(RED, line(x - u - (z - .2) * .5, .05) * (np.hypot(x - u, z - .2) < .18) * f)) for u in (-.3, .3)]; k.over(C(120, 224, 130), sm(.11, .08, np.hypot(x + .3, z + .3)) * f); k.over(RED, sm(.11, .08, np.hypot(x - .3, z + .3)) * f)
        bx(DARK, (1.2, .4, 1.1), (1.5, -.75, 2.55), r=.08, fn=panel, kind="matte", dens=2.0); rod((1.5, -.6, 1.6), (1.5, -.6, 2.1), .12)
        lath(IRON, [(-1.9, .5, 2.4), (-2.3, .5, 2.6), (-2.4, .5, 3.0), (-2.4, .5, 3.6)], .16, 8, 3, iron_fn, "matte", .8); add(IRON, lathe([(.24, 0), (.24, .8), (.16, .9), (0, .9)], 9), (-2.4, .5, 2.95), kind="matte", fn=iron_fn, dens=.7); quilt(-1.95, .55, -.62, .62, 3.02, .28, 3, None, .8, .08)

# ================================================================ ледяной водопад
def pine(x, y, z, h, seed=1):
    log((x, y, z - .8), (x, y, z + h * .25), h * .05, WOODD, 7, dens=.5); q = random.Random(seed)
    for i in range(4):
        t = i / 4; r = h * .27 * (1 - t * .72); z0 = z + h * (.14 + t * .72 * .9); add(C(52, 120, 104), lathe([(0, r * .25), (r * .7, r * .12), (r, 0), (r * .92, r * .22), (r * .3, r * .95), (0, r * 1.35)], 9, lambda a, j: 1 + (.10 * math.cos(a * 2 * PI * 4.5) if j == 2 else 0)), (x, y, z0), (q.uniform(-.05, .05), q.uniform(-.05, .05), q.uniform(0, 6)), kind="matte", fn=lambda k, r=r: (k.shadow(sm(.35 * r, 0, k.L[:, 2]) * .35), k.over(SNOWB, sm(-.05, .15, k.L[:, 2] / r - .42 + .35 * fbm(k.P, 1.6 / r, 4))), k.over(SNOWC, sm(.05, .25, k.L[:, 2] / r - .42 + .35 * fbm(k.P, 1.6 / r, 4)))), dens=.5)
def cliff(S=8.0):
    """скала крупными гранями: свет и тень по наклону, мягкие пласты, редкие трещины, иней по подножию"""
    def f(k):
        P = k.P + np.stack([noise(k.P, .12, s) for s in (5, 6, 7)], 1) * 1.6; c = k.col.copy(); l = k.N @ np.array([-.62, -.40, .52]); k.over(lite(c), sm(.25, .85, l) * .42); k.over(cool(c), sm(.25, -.5, l) * .55)
        q = np.sin(P[:, 2] * .62 + 1.6 * noise(k.P, .09, 4)); k.over(cool(c), sm(.45, .95, q) * .32); k.over(lite(c), sm(-.7, -.98, q) * .25); k.over(cool(c), sm(.1, .6, fbm(k.P, .22, 6)) * .35); k.over(C(150, 128, 168), sm(.15, .5, fbm(k.P, .10, 14)) * .28); k.over(lite(c), sm(.2, .6, noise(k.P, (.5, .5, .16), 9)) * .18)
        e, h, h2 = vor(P * [1, 1, .55], S, 3); m = sm(-.05, .25, noise(k.P, .11, 12)); k.over(cool(cool(c)), sm(.26, .06, e) * .75 * m); k.over(lite(c), sm(.28, .4, e) * sm(.7, .5, e) * .35 * m)
        n = k.N[:, 2] + .25 * fbm(k.P, .5, 8); k.over(SNOWB, sm(.5, .58, n)); k.over(SNOWC, sm(.6, .72, n)); d = 2.6 - k.P[:, 2] + 1.5 * fbm(k.P, .35, 5); k.over(SNOWB, sm(-.3, .4, d) * .9); k.over(SNOWC, sm(.4, 1.1, d)); s_ = noise(k.P, (.8, .8, .07), 6); k.over(C(186, 222, 246), sm(.34, .6, s_) * (np.abs(k.N[:, 2]) < .5) * .45)
    return f
def column(x, y, r, h, seed, col=ROCK, layers=0, n=9):
    """столб уступами; возвращает точку на поверхности: (угол, номер кольца) -> V"""
    q = random.Random(seed); L = layers or max(2, round(h / 13)); w = [q.uniform(.84, 1.14) for _ in range(n)]; tw = [2 * PI * (i + q.uniform(-.25, .25)) / n for i in range(n)]; R_ = []; zz = [0.0]; [zz.append(zz[-1] + q.uniform(.75, 1.25)) for _ in range(L)]; zz = [z / zz[-1] * h for z in zz]; rr = 1.0; lean = (q.uniform(.0, .05), q.uniform(-.03, .03))
    for i in range(L):
        a, b = zz[i], zz[i + 1]; R_ += [(a - (1.5 if i == 0 else 0), rr * (1.03 if i else 1.06)), (a + (b - a) * .55, rr * q.uniform(.97, 1.03)), (b - .7, rr * .97), (b, rr * .90)]; rr *= q.uniform(.80, .92)
    jit = [[q.uniform(-.05, .05) for _ in range(n)] for _ in R_]; tilt = [(q.uniform(-.10, .10), q.uniform(-.10, .10)) for _ in range(L)]
    def pt(i, j): z, k = R_[i]; a = tw[j]; u, v = math.cos(a) * r * w[j] * (k + jit[i][j]), math.sin(a) * r * 1.12 * w[j] * (k + jit[i][j]); t_ = tilt[i // 4]; return V((x + u + lean[0] * z, y + v + lean[1] * z, z + (u * t_[0] + v * t_[1]) * (0 if i == 0 else 1 if i % 4 else .6)))
    bm = bmesh.new(); g = [[bm.verts.new(pt(i, j)) for j in range(n)] for i in range(len(R_))]
    for a, b in zip(g, g[1:]): [bm.faces.new((a[j], a[(j + 1) % n], b[(j + 1) % n], b[j])) for j in range(n)]
    c_ = bm.verts.new(sum((v.co for v in g[-1]), V()) / n + V((0, 0, .5))); [bm.faces.new((g[-1][j], g[-1][(j + 1) % n], c_)) for j in range(n)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > (.85 if r > 5 else 9)], offset=min(.6, r * .08), offset_type='OFFSET', segments=1, profile=.5, affect='EDGES', clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().x > x + r * .55 and f.calc_center_median().z < h * .8], context='FACES'); c = bm.copy(); add(col, bm, kind="rock0", fn=cliff(max(5, r * .95)), dens=.85); cap(c, min(2.2, r * .27), .60, floor=4, long_=9); return pt, R_, tw
def falls_wall(name, s, seed):
    item(name, 2048, note="Водопад: скала"); q = random.Random(seed); cs = (ROCK, ROCK2, ROCK3); strk = lambda k: (lambda n_: (k.over(C(210, 240, 255), sm(.1, .5, n_) * .8), k.over(ICED, sm(-.1, -.55, n_) * .6), k.over(SNOWC, sm(.6, .8, k.N[:, 2]))))(noise(k.P, (.9, .9, .14), 5))
    bm = bmesh.new(); g = [[bm.verts.new((58.5 + 2 * math.sin(i * 1.3 + j), s * i * 93 / 12, z + 2 * math.sin(i * 1.7))) for j, z in enumerate((-2, 16, 34, 50))] for i in range(13)]
    for a, b in zip(g, g[1:]): [bm.faces.new((a[j], b[j], b[j + 1], a[j + 1])) for j in range(3)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.x * f.calc_area() for f in bm.faces) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add(ROCK2 * .8, bm, kind="rock0", fn=cliff(8), dens=.35); K = []
    for i in range(7): y = 6.5 + i * 13.2 + q.uniform(-1, 1); mid = y < 22; K.append((column(60.5 if mid else 57 + q.uniform(-1, 1.5), s * y, q.uniform(8.6, 9.6) if mid else q.uniform(9.0, 10.8), (66, 58, 63, 52, 68, 57, 48)[(i + seed) % 7] + q.uniform(-2, 2), seed * 10 + i, cs[i % 3], n=10), 60))
    for i in range(5): y = 28 + i * 14.2 + q.uniform(-1.5, 1.5); r = q.uniform(5.8, 7.4); K.append((column(42.2 + r + q.uniform(.5, 2.5), s * y, r, (37, 26, 42, 30, 22)[(i + seed) % 5] + q.uniform(-2, 2), seed * 20 + i, cs[(i + 1) % 3]), 30))
    for i in range(7): y = 23 + i * 10.6 + q.uniform(-2, 2); r = q.uniform(2.6, 4.2); column(41.6 + r + q.uniform(0, 1.2), s * y, r, q.uniform(6, 15), seed * 30 + i, cs[(i + 2) % 3], 1 + i % 2, n=7)
    for i in range(6): y = 26 + i * 12 + q.uniform(-3, 3); r = q.uniform(1.4, 2.3); stone((r, r * 1.2, r * .9), (42.6 + r * .3, s * y, r * .3), (.1, -.1, q.uniform(0, 3)), seed * 70 + i, 20, cs[i % 3], h=.5)
    for i in range(7): y = 24 + i * 10.5; drift((45.2, s * y, -.1), 3.8, q.uniform(4.5, 6.5), q.uniform(1.6, 2.8), seed + i, 12, 4, -1.0, .1)
    # наледь стекает по граням, под уступами сосульки
    for (pt, R_, tw), _ in K:
        J = [j for j, a in enumerate(tw) if math.cos(a) < -.35]; m = len(R_)
        for _ in range(1):
            j = q.choice(J); t_ = q.randrange(1, m // 4) * 4 - 1; n_ = len(tw); o = V((-1, 0, 0))
            for u in (0, .22, .42): F = lambda i: pt(i, j).lerp(pt(i, (j + 1) % n_), u); r = q.uniform(.75, 1.15); lo_ = q.uniform(.1, .9); add(ICE1, tube([F(t_) * .8 + F(min(m - 1, t_ + 1)) * .2 + V((.8, 0, .3)), F(t_) + o * .3 + V((0, 0, .2)), F(t_ - 1) + o * .45, F(t_ - 2) + o * .35, F(t_ - 3).lerp(F(t_ - 2), lo_) + o * .3], lambda w, r=r: r * (.9 if w < .55 else max(.1, (1 - w) / .5)), 6, 1), kind="candy0", fn=strk, dens=.6)
        for _ in range(3): j = q.choice(J); i = q.randrange(1, m // 4 + 1) * 4 - 2; p = pt(i, j).lerp(pt(i, (j + 1) % len(tw)), q.random()); L = q.uniform(1.6, 4.0); add(ICE1, lathe([(0, -L), (L * .06, -L * .5), (L * .14, 0), (0, .3)], 6), (p.x - .2, p.y, p.z), kind="candy0", fn=lambda k: k.over(WHITE, sm(-1.6, .1, k.L[:, 2]) * .6), dens=.5)
    for i, ((pt, R_, tw), z) in enumerate(K):
        if i % 2 == 0: c = sum((pt(len(R_) - 1, j) for j in range(len(tw))), V()) / len(tw); pine(c.x - .5, c.y + q.uniform(-1.5, 1.5), c.z + .6, q.uniform(11, 16) * (1 if z > 40 else .7), seed + i)
def FallsWallA(): falls_wall("FallsWallA", -1, 3)
def FallsWallB(): falls_wall("FallsWallB", 1, 8)

def fallfn(k):
    """застывшая вода: вертикальные струи, тёмные щели, белая пена на краях"""
    n = noise(k.P, (.5, .8, .07), 5); m = noise(k.P, (.8, 2.0, .11), 9); k.over(ICED, sm(.05, -.6, n) * .7); k.over(DEEP, sm(-.3, -.75, m) * .45); k.over(C(198, 236, 254), sm(.1, .55, n) * .8); k.over(WHITE, sm(.35, .7, m) * .7); fx = k.N[:, 0]; k.over(DEEP, sm(.55, .95, np.abs(k.N[:, 1])) * .45); k.glow(sm(-.7, -.98, fx) * .3); k.over(SNOWB, sm(.55, .7, k.N[:, 2])); k.over(SNOWC, sm(.66, .85, k.N[:, 2]))
def FallsIce():
    item("FallsIce", 2048, note="Водопад: застывшая вода"); q = random.Random(21); old_solids("FrozenFalls")
    for t, (zt, zb, x0, hw, nc) in enumerate(((61, 37, 50.0, 15, 8), (41, 18, 46.4, 17, 9), (22, -1.2, 43.6, 18.5, 10))):
        bm = bmesh.new(); m = nc * 6; g = []; wd = [q.uniform(.55, 1.5) for _ in range(nc)]; S_ = sum(wd); ed = [0.0]; [ed.append(ed[-1] + w / S_) for w in wd]; lo = [q.uniform(-1.5, 3.5) if t < 2 else 0 for _ in range(nc)]; hi = [q.uniform(-1.0, 1.2) for _ in range(nc)]; bul = [q.uniform(-.5, .9) for _ in range(nc)]
        rows = [(0, 5.5, .9), (0, 2.4, .7), (.015, .7, .1), (.07, -.15, 0), (.22, -.35, 0), (.42, 0, 0), (.62, -.15, 0), (.82, -.4, 0), (.94, -.75 if t == 2 else .1, 0), (1, -1.6 if t == 2 else .7, 0)]
        for r_, (v, dx, dz) in enumerate(rows):
            row = []
            for j in range(m + 1):
                c = min(nc - 1, j // 6); u = (j - c * 6) / 6; y = -hw + 2 * hw * (ed[c] + (ed[c + 1] - ed[c]) * u); b = math.sin(PI * u) ** .55; edge = max(0, abs(y) / hw - .82) / .18; w = 1.7 + .6 * math.sin(c * 2.1 + v * 5)
                z = (zt + hi[c] * b) + ((zb + (lo[c] * b if t < 2 else 0)) - zt - hi[c] * b) * v + dz; row.append(bm.verts.new((x0 + 1.3 + dx - b * (w + bul[c]) * (1 if v > 0 else .3) + 2.2 * edge ** 2 + .3 * nz.noise(V((y * .4, z * .25, t))), y + (.45 * math.sin(z * .22 + c * 1.7) + .5 * nz.noise(V((c * 3.1, z * .12, t)))) * b, z)))
            g.append(row)
        for a, b in zip(g, g[1:]):
            for j in range(m): bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
        back = [bm.verts.new((x0 + 6.5, v.co.y, v.co.z)) for v in g[-1]]; [bm.faces.new((g[-1][j], back[j], back[j + 1], g[-1][j + 1])) for j in range(m)]
        for e in (0, m): sd = [bm.verts.new((x0 + 6.8, r[e].co.y, r[e].co.z)) for r in g]; [bm.faces.new((g[i][e], g[i + 1][e], sd[i + 1], sd[i])) for i in range(len(g) - 1)]
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.x * f.calc_area() for f in bm.faces) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        add(ICE1, bm, kind="candy0", fn=fallfn, dens=1.0)
        # снег на гребне и бахрома сосулек
        with fr((x0 + 4.6, 0, zt + .4), (0, 0, PI2)): ledge(-hw - .4, hw + .4, 0, 0, 5.6, 2.8, seed=t + 2)
        for i in range(12 + t * 2): y = -hw + 2 * hw * (i + q.random()) / (12 + t * 2); L = q.uniform(2.2, 5.5); add(ICE1, lathe([(0, -L), (L * .05, -L * .55), (L * .12, 0), (0, .5)], 7), (x0 - q.uniform(.2, .9), y, zt - q.uniform(.3, 1.5)), kind="candy0", fn=lambda k: (k.over(WHITE, sm(-3, .1, k.L[:, 2]) * .6), k.over(ICED, line(k.W[:, 1] - .5, .2) * .4)), dens=.6)
        if t < 2:
            for i in range(16): y = -hw + 2 * hw * (i + q.random()) / 16; L = q.uniform(2.5, 6.5); add(ICE1, lathe([(0, -L), (L * .05, -L * .55), (L * .13, 0), (0, .8)], 7), (x0 + q.uniform(-.6, .6), y, zb + 1.4), kind="candy0", fn=lambda k: k.over(WHITE, sm(-3, .1, k.L[:, 2]) * .6), dens=.6)
    # замёрзшая чаша, наросты и глыбы у подножия
    def pool(k): e, h, h2 = vor(k.P * [1, 1, 0] + [0, 0, .4], 4.0, 7); k.over(ICED, (h < .35) * .5); k.over(C(196, 234, 252), (h > .65) * .5); k.over(WHITE, sm(.2, .05, e) * .8); d = np.hypot((k.P[:, 0] - 50) / 11.6, k.P[:, 1] / 21) + .12 * fbm(k.P, .3, 4); k.over(SNOWB, sm(.78, .88, d)); k.over(SNOWC, sm(.86, .97, d))
    bm = lathe([(0, .3), (.5, .3), (.97, .26), (1, -.3)], 36); bmesh.ops.scale(bm, vec=(11.6, 21, 1), verts=bm.verts); add(C(120, 188, 236), bm, (50, 0, 0), kind="candy0", fn=pool, dens=.8)
    for i in range(12): y = -18 + i * 3.3; r = q.uniform(1.5, 2.5); add(ICE1, lathe([(r * 1.15, -.5), (r * 1.05, .4), (r * .8, r * .75), (r * .4, r * 1.2), (0, r * 1.35)], 11), (42.4 + q.uniform(-.7, .5), y + q.uniform(-.8, .8), 0), (0, 0, i), kind="candy0", fn=fallfn, dens=.7)
    for i, (x, y, s) in enumerate(((41.6, -20.5, 1.9), (43.0, 21.5, 2.3), (41.2, 17.5, 1.3), (40.9, -16.6, 1.2))): ice((s, s * .9, s * 1.5), (x + .6, y, s * .7), (.15, .2, i), 60 + i, 16, .45)

def FallsArch():
    item("FallsArch", 2048, note="Водопад: ледяная арка"); q = random.Random(5); A, B, zc, N = 47.5, 26.5, 16.0, 40
    c = lambda t, d=0.0: V(((A + d) * math.cos(PI * t), 0, zc + (B + d) * math.sin(PI * t)))
    def nr(t): p = (c(t + .004) - c(t - .004)).normalized(); n = V((-p.z, 0, p.x)); return n if n.z > 0 or abs(n.z) < 1e-4 else -n
    M_ = 18; secs = []
    for i in range(N + 1):
        t = min(max(i / N, .005), .995); o = nr(t); o = V((abs(o.x) * (1 if t < .5 else -1), 0, o.z)); e = (abs(t - .5) * 2) ** 2; row = []
        for j in range(M_):
            a = 2 * PI * j / M_; r0 = 6.2 * (.92 + .25 * e); sx = 3.7 * (1 + .55 * e); f = 1 + .10 * math.sin(3 * a + i * .8) + .07 * math.sin(5 * a - i * 1.7) + .12 * nz.noise(V((i * .5, math.cos(a) * 1.5, math.sin(a) * 1.5)))
            y = math.copysign(abs(math.cos(a)) ** .75, math.cos(a)) * r0 * f * 1.25; h = math.sin(a) * sx * f; row.append(c(t, 3.6) + o * h + V((0, y + 1.2 * math.sin(i * .33), 0)))
        secs.append(row)
    def af(k):
        """лёд арки: слои вдоль дуги, струи по бокам, редкие трещины"""
        an_ = np.arctan2(k.P[:, 2] - zc, k.P[:, 0]); rd = np.hypot(k.P[:, 0] * B / A, k.P[:, 2] - zc); Q = np.stack([an_ * 40, k.P[:, 1], rd], 1); n = noise(Q, (.06, .45, .5), 5); k.over(C(200, 238, 255), sm(.08, .5, n) * .75); k.over(ICED, sm(-.05, -.6, n) * .6); m = noise(Q, (.5, .3, .12), 9); sd = np.abs(k.N[:, 1]) > .45; k.over(C(222, 246, 255), sm(.2, .6, m) * .65 * sd); k.over(ICED, sm(-.2, -.7, m) * .5 * sd)
        k.over(DEEP, sm(-.35, -.95, k.N[:, 2]) * .30); e, h, h2 = vor(k.P + np.stack([noise(k.P, .3, s) for s in (5, 6, 7)], 1), 7.0, 5); q_ = sm(.05, .3, noise(k.P, .12, 12)); k.over(WHITE, sm(.22, .05, e) * .6 * q_); k.over(DEEP, sm(.05, .0, e) * .5 * q_); k.over(SNOWB, sm(.6, .72, k.N[:, 2])); d = 2.4 - k.P[:, 2] + fbm(k.P, .4, 5); k.over(SNOWC, sm(-.2, .6, d))
    low = lambda S_, z, k, dx: [V((sum(p.x for p in S_) / M_ + (p.x - sum(q_.x for q_ in S_) / M_) * k + dx, p.y * k, z + (p.z - 16) * .3)) for p in S_]; secs = [low(secs[0], -1.5, 1.25, 0), low(secs[0], 8, 1.05, 0)] + secs + [low(secs[-1], 8, 1.05, 0), low(secs[-1], -1.5, 1.25, 0)]
    add(ICE1, loft(secs), kind="candy0", fn=af, dens=1.0)
    # снег сверху: волнистый край
    bm = bmesh.new(); g = []
    for i in range(3, 38):
        t = i / N; o = nr(t); o = V((abs(o.x) * (1 if t < .5 else -1), 0, o.z)); e = .5 if i in (3, 37) else 1; w = 6.0 + .9 * math.sin(i * .9) + .6 * math.sin(i * 2.1); y0 = 1.2 * math.sin(i * .33); g.append([bm.verts.new(c(t, 3.6) + o * h + V((0, y0 + y * w, 0))) for y, h in ((-1.05, 1.0), (-1.12, 2.7), (-.75, 4.4 * e + 1), (-.25, 5.2 * e + .8), (.25, 5.3 * e + .8), (.75, 4.5 * e + 1), (1.12, 2.7), (1.05, 1.0))])
    for a, b in zip(g, g[1:]):
        for j in range(8): bm.faces.new((a[j], b[j], b[(j + 1) % 8], a[(j + 1) % 8]))
    bm.faces.new(g[0]); bm.faces.new(g[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(SNOWC, bm, kind="cream0", fn=snow, dens=.7)
    # сосульки: над осью дороги кончаются выше 36
    def ic(x, y, L, r):
        t = math.acos(max(-1, min(1, x / A))) / PI; u = c(t, 0).z + .9; L = min(L, max(1.2, u - 36.5)) if abs(x) < 36 else L; add(ICE1, lathe([(0, -L), (r * .3, -L * .62), (r * .7, -L * .25), (r, .2), (r * .9, 1.6), (0, 1.8)], 7), (x, y, u), (q.uniform(-.04, .04), q.uniform(-.04, .04), q.uniform(0, 3)), kind="candy0", fn=lambda k: (k.over(WHITE, sm(-4, .3, k.L[:, 2]) * .65), k.over(ICED, line(k.W[:, 1] - .5, .22) * .45)), dens=.7)
    for i in range(34): ic(-40 + 80 * (i + q.random()) / 34, q.choice((-6.2, 6.6, -5.4, 5.8)) + q.uniform(-.6, .6), q.uniform(3, 7.5), q.uniform(.5, .85))
    for i in range(30): ic(q.uniform(-39, 39), q.uniform(-4.6, 5), q.uniform(1.5, 5), q.uniform(.32, .6))
    # устои: наросшие ледяные столбы по краям
    for s in (-1, 1):
        for i in range(7):
            y = -9 + i * 3.0; r = q.uniform(1.5, 2.3); h = q.uniform(15, 24) - abs(i - 3) * 2.2; x = s * (44.6 + q.uniform(-.5, 1.0)); add(ICE1, lathe([(r * 1.5, -1), (r * 1.25, .8), (r, h * .25), (r * 1.08, h * .6), (r * .75, h * .88), (0, h)], 10, lambda a, j: 1 + .09 * math.sin(a * 2 * PI * 3 + j)), (x, y, 0), (0, 0, i), kind="candy0", fn=fallfn, dens=.7)
        for i, (y, z) in enumerate(((-12.5, 2.0), (13, 1.8))): ice((2.4, 2.2, 3.0), (s * 44.6, y, z), (.12, .1, i), 90 + i, 18, .6)
        solid(s * 44.8, 0, 9, 4.4, 20, 20)

# ================================================================ деревня оленеводов
HIDE, HIDED, SKIN, HAY = C(222, 178, 134), C(150, 98, 72), C(240, 188, 150), C(238, 194, 96)
def hide(k):
    n = fbm(k.P, .5, 3); k.shadow(sm(.05, .6, n) * .35); k.glow(sm(-.1, -.6, n) * .35); d, h = dots(k, 3.2, .7, 7, .3, .35); k.over(shade(k.col), sm(.3, -.3, d) * .3)
def zig(v, u, c, a, w): return line(v - c - a * (np.abs(((u) % 1) - .5) * 4 - 1), w)
def tent(r, h, seed):
    """чум входом к -Y: три пояса сшитых шкур, расписные каймы, жерди, снег"""
    N = 18; q = random.Random(seed); hh = h * 1.045; R0 = lambda z: r * (1 - z / hh); wb = lambda a, j: 1 if round(a * N) % 2 == 0 else .955
    def paint_(k):
        z, a = k.L[:, 2] / h, k.W[:, 1]; hide(k); i = np.floor(a * 9); t = a * 9 - i; k.shadow(_hh(i * 3.3 + np.floor(z * 3)) * .3); e = np.minimum(t, 1 - t) * np.maximum(.4, (1 - z)) * r * .7; k.over(HIDED, sm(.12, .05, e)); s_ = (k.L[:, 2] * 1.6) % 1; k.over(CREAM, sm(.36, .28, e) * line(s_ - .5, .22) * .9)
        for c0, w, cl in ((.345, .034, RED), (.31, .02, CREAM), (.655, .03, C(52, 118, 170))): k.over(cl, line(z - c0, w))
        k.over(CREAM, line(z - .345, .014) * line((a * 72) % 1 - .5, .5)); u = a * 27; k.over(RED, zig(z, u, .215, .022, .022)); k.over(C(52, 118, 170), zig(z, u, .165, .022, .018)); k.over(CREAM, sm(.0, -.06, np.abs((u % 1) - .5) * 2 + np.abs(z - .255) / .022 - 1))
        k.over(C(116, 76, 66), sm(.085, .075, z + .012 * np.sin(a * 60)) * .9); k.shadow(sm(.8, .98, z) * .5); k.shadow(np.maximum(line(z - .375, .03), line(z - .68, .03)) * .35)
        sn = .55 * np.sin(a * 2 * PI + .6) + fbm(k.L, .22, 9) * .8 + (z - .62) * 1.1; k.over(SNOWB, sm(.38, .46, sn)); k.over(SNOWC, sm(.46, .6, sn))
    B = lambda z, o: (R0(z) + o, z); add(HIDE, lathe([(R0(0) + .1, -.3), B(h * .01, .32), B(h * .33, .24), B(h * .345, .02), B(h * .36, .22), B(h * .64, .2), B(h * .655, 0), B(h * .67, .18), B(h * .93, .14), B(h * .945, -.1)], N, wb), kind="felt", fn=paint_, dens=1.1)
    for i in range(9): a = 2 * PI * i / 9 + .2; tw = .16; t = h + 2.6 + 1.0 * math.sin(i * 2.3 + seed); s = (t - h * .97) / h; log((math.cos(a) * R0(h * .8), math.sin(a) * R0(h * .8), h * .8), (-math.cos(a + tw) * r * s, -math.sin(a + tw) * r * s, t), .2, WOOD, 6, dens=.8)
    for z in (.94, .965): add(ROPE, torus(R0(h * z) + .32, .17, 14, 6), (0, 0, h * z), (PI2, 0, 0), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 3 + k.W[:, 1]) % 1 - .5, .22) * .45), dens=.7)
    # вход: тёплый свет, откинутый полог, косяки
    sl = V((0, r / hh, 1)).normalized(); nm = V((0, -1, r / hh)).normalized(); ex = V((1, 0, 0)); o = V((0, -r, 0)); P = lambda u, w, d: o + ex * u + sl * w + nm * d; k_ = h / 17
    def poly(col, pts, d, th=.16, fn=None, glow=False, **kw):
        bm = bmesh.new(); a = [bm.verts.new(P(u, w, d + (e[0] if e else 0))) for u, w, *e in pts]; b = [bm.verts.new(P(u, w, d - th)) for u, w, *e in pts]; m = len(pts); bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i], b[i], b[(i + 1) % m], a[(i + 1) % m])) for i in range(m)]; bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); (G(bm) if glow else add(col, bm, fn=fn, **kw))
    dk = lambda k: (k.over(C(92, 46, 58), np.ones(len(k.P))), k.over(ORANGE, sm(4.2 * k_, .2, k.P[:, 2]) * .55)); poly(HIDED, [(-1.75 * k_, .1), (1.75 * k_, .1), (1.4 * k_, 5.0 * k_), (0, 6.2 * k_), (-1.4 * k_, 5.0 * k_)], .42, fn=dk, kind="matte0"); poly(WARM, [(-.95 * k_, .3), (.85 * k_, .3), (.6 * k_, 3.4 * k_), (-.1, 4.5 * k_), (-.75 * k_, 3.2 * k_)], .5, .08, glow=True)
    def flap(k): hide(k); k.over(CREAM, sm(.3, .2, np.abs(k.P[:, 2] % 1.3 - .65)) * 0.0)
    for s, wd in ((1, 1.9), (-1, 1.0)):
        poly(HIDED * 1.12, [(s * .75 * k_, .25, .12), (s * 1.3 * k_, .1, .5), (s * (1.3 + wd * .6) * k_, .15, .2), (s * (1.5 + wd) * k_, .3, .35), (s * (1.0 + wd * .62) * k_, 3.0 * k_, .3), (s * .5 * k_, 5.9 * k_, .1), (s * .15, 6.0 * k_, .1), (s * .8 * k_, 3.2 * k_, .25)][::s], .5, .2, flap, kind="felt")
        log(P(s * (1.62 + wd * .75) * k_, 0, .75), P(s * .35 * k_, 6.5 * k_, .75), .17, WOODL, 6, dens=.8)
    log(P(-1.6 * k_, 5.6 * k_, .95), P(1.6 * k_, 5.6 * k_, .95), .19, WOODL, 7, dens=.8); add(CREAM, lathe([(0, 0), (.62, 0), (.62, .12), (0, .14)], 14), P(0, 6.6 * k_, .75), tuple(nm.to_track_quat('Z', 'Y').to_euler()), k_, "candy", lambda k: (lambda r_: (k.over(RED, line(r_ - .45, .13)), k.over(C(52, 118, 170), sm(.2, .16, r_))))(np.hypot(k.L[:, 0], k.L[:, 1])))
    # снег у подола и клином на скате
    for i in range(9):
        a = -PI2 + .62 + i * (2 * PI - 1.24) / 8; drift((math.cos(a) * (r + .5), math.sin(a) * (r + .5), -.1), q.uniform(2.3, 3.0), q.uniform(1.4, 1.9), q.uniform(1.0, 1.7), seed * 10 + i, 11, 4, -.9, .1, a + PI2)
def VillageTents():
    item("VillageTents", 2048, note="Деревня: чумы"); old_solids("HerdersVillage")
    for x, y, r, h, f, s in ((66, -20, 7.5, 15, 2.45, 1), (88, 6, 8.5, 17, math.atan2(-2, -22), 2), (64, 26, 6.5, 13, -2.6, 3)):
        with fr((x, y, 0), (0, 0, f + PI2)): tent(r, h, s)

def person(col, trim=RED, wave=False, beard=False):
    """оленевод: шуба с мехом и тесьмой, капюшон, рукавицы; лицом к -Y, рост 5.6"""
    def rb(k): z = k.L[:, 2]; k.shadow(sm(.1, .7, noise(k.P, .9, 4)) * .3); k.over(CREAM, np.maximum(sm(1.35, 1.25, z), 0)); k.over(trim, line(z - 1.6, .22)); k.over(GOLD, zig(z, k.W[:, 1] * 16, 1.6, .06, .05)); k.over(LEATHER, line(z - 2.45, .26)); k.over(GOLD, (np.maximum(np.abs(k.L[:, 0]), np.abs(z - 2.45)) < .18) * (k.L[:, 1] < 0)); k.over(trim, line(np.abs(k.L[:, 0]) - .28, .12) * (z > 2.6) * (k.L[:, 1] < 0))
    add(col, lathe([(0, .75), (1.25, .75), (1.32, 1.0), (1.18, 1.8), (.95, 2.5), (1.0, 3.1), (.88, 3.6), (.45, 3.95), (0, 4.0)], 16), scale=(1, .82, 1), kind="felt", fn=rb, dens=1.4)
    for s in (-1, 1):
        add(LEATHER, tube([(s * .5, .05, 1.0), (s * .5, .05, .35), (s * .5, -.35, .25)], .36, 9, 3), kind="felt", fn=lambda k: k.over(COAL, sm(.12, .08, k.P[:, 2]) * 0)); add(FUR, torus(.4, .14, 10, 6), (s * .5, .05, .8), (PI2, 0, 0), kind="cream", fn=furry, dens=.7)
        A = [(s * .75, 0, 3.4), (s * 1.3, -.05, 2.9), (s * 1.35, -.45, 2.2)] if not (wave and s > 0) else [(s * .75, 0, 3.4), (s * 1.4, -.1, 3.5), (s * 1.75, -.2, 4.4)]
        add(col, tube(A, lambda t: .36 - .04 * t, 9, 3), kind="felt", fn=cloth()); e = V(A[-1]); add(FUR, ball(.38, 9, 6), e, scale=(1, 1, .6), kind="cream", fn=furry, dens=.7); add(trim, ball(.33, 9, 6), e + V((0, -.06, .32 if wave and s > 0 else -.32)), kind="felt", dens=.8)
    add(col, ball(1.0, 16, 9), (0, .3, 4.75), kind="felt", fn=cloth()); add(FUR, torus(.76, .25, 18, 7), (0, -.48, 4.75), kind="cream", fn=furry)
    def face(k):
        x, z = k.L[:, 0], k.L[:, 2]; f = k.L[:, 1] < 0
        for s in (-1, 1): k.over(COAL, sm(.03, -.03, np.hypot(x - s * .26, (z - .08) * .8) - .1) * f); k.over(WHITE, sm(.045, .03, np.hypot(x - s * .26 + .03, z - .13)) * f); k.over(C(236, 120, 104), sm(.18, .05, np.hypot(x - s * .42, z + .16)) * .7 * f); k.over(WOODD, line(z - .29 + s * (x - s * .26) * .2, .07) * (np.abs(x - s * .26) < .15) * f)
        if beard: k.over(C(236, 236, 244), sm(-.17, -.24, z + .1 * np.abs(x)) * f)
        else: k.over(C(150, 60, 62), line(z + .24 - x * x * .9, .055) * (np.abs(x) < .2) * f)
    add(SKIN, ball(.74, 18, 12), (0, -.36, 4.75), scale=(1, .8, 1), kind="cream", fn=face, dens=2.2); add(SKIN * .95, ball(.12, 8, 5), (0, -.98, 4.72), kind="cream", dens=.8)
def narta(load=0):
    """нарты длиной 7.4 вдоль X"""
    for s in (-1, 1):
        lath(WOODL, [(-3.6, s * .95, .14), (0, s * .95, .14), (2.7, s * .95, .16), (3.7, s * .9, .65), (4.05, s * .8, 1.4)], .17, 7, 3); bar((-3.3, s * .8, 1.4), (3.5, s * .8, 1.4), .26, .24, WOOD)
        for x in (-2.8, -.9, 1.0, 2.7): bar((x, s * .93, .2), (x, s * .78, 1.4), .24, .2)
    for i in range(7): bx(WOODL if i % 2 else WOOD, (.72, 2.1, .16), (-2.95 + i * .92, 0, 1.6), fn=boards(9, 1, 0, joint=0), dens=.8)
    lath(WOODL, [(4.0, -.8, 1.35), (4.3, 0, 1.45), (4.0, .8, 1.35)], .13, 6, 3); bx(HIDED, (2.6, 1.8, 1.0), (-1.7, 0, 2.15), r=.3, fn=hide, kind="felt"); bx(C(196, 66, 60), (1.7, 1.6, .7), (.7, 0, 2.0), r=.24, fn=cloth(CREAM, .5, 0), kind="felt"); log((-1.7, -.8, 2.95), (-1.7, .8, 2.95), .38, C(60, 124, 168), 9, lambda k: k.over(CREAM, line((k.L[:, 2] * 1.4) % 1 - .5, .3)), kind="felt")
    for x in (-2.4, -1.0, .7): add(ROPE, torus(1.0, .07, 14, 5), (x, 0, 1.75), (0, 0, PI2), (1, .95, 1.0 if x < 0 else .72), "matte", dens=.5)
def fish(p, a=0, s=1.0, col=C(150, 180, 214)):
    """рыба головой вниз"""
    def f(k): k.over(CREAM, sm(.05, -.25, k.L[:, 1]) * .8); d, h = dots(k, .22, .07, 4, 0, .8); k.over(shade(k.col), sm(.03, -.02, d) * .5 * (k.L[:, 1] > -.1)); k.over(COAL, sm(.07, .05, np.hypot(k.L[:, 1] - .12, k.L[:, 2] + .78))); k.over(shade(k.col), line(k.L[:, 2] + .52, .05) * .7)
    add(col, loft([[(w * math.cos(2 * PI * i / 8), d * math.sin(2 * PI * i / 8), z) for i in range(8)] for z, w, d in ((-1.05, .05, .12), (-.8, .16, .32), (-.3, .25, .5), (.25, .2, .42), (.75, .09, .17), (.95, .07, .3), (1.2, .05, .5))]), p, (0, 0, a), s, "candy", f, 1.0)

def VillageYard():
    item("VillageYard", 2048, note="Деревня: костёр, тотем, вешала, нарты"); fx, fy = 70.0, 4.0; q = random.Random(4)
    def ground(k): d = np.hypot(k.P[:, 0] - fx, k.P[:, 1] - fy) + .8 * fbm(k.P, .5, 3); k.over(SNOWB, sm(8.8, 7.6, d)); k.over(C(166, 160, 186), sm(6.0, 3.6, d) * .9); k.over(C(92, 78, 98), sm(3.7, 2.6, d)); f, h = dots(k, 1.3, .3, 8, .5, .7); k.over(SNOWD, sm(.04, -.04, f) * sm(5, 7, d) * sm(8.6, 7.8, d) * .8)
    bm = lathe([(0, .16), (.35, .16), (.7, .14), (1, -.12)], 28); bmesh.ops.scale(bm, vec=(9.4, 9.0, 1), verts=bm.verts); add(SNOWC, bm, (fx, fy, 0), kind="cream0", fn=ground, dens=.7)
    for i in range(10): a = 2 * PI * i / 10; stone((.85, .75, .7), (fx + math.cos(a) * 2.35, fy + math.sin(a) * 2.35, .3), (0, 0, a), 40 + i, 14, (ROCK, ROCK2, ROCK3)[i % 3], .8, .2, .12, .5, .9, i % 3 == 0, .3)
    for i in range(6): a = 2 * PI * i / 6 + .3; log((fx + math.cos(a) * 1.75, fy + math.sin(a) * 1.75, .3), (fx + math.cos(a + .3) * .2, fy + math.sin(a + .3) * .2, 1.7), .3, C(110, 74, 66), 7, lambda k: k.over(ORANGE, sm(.7, 1.5, k.L[:, 2]) * .8))
    for i in range(8): a = i * 2.4; d = .36 * math.sqrt(i); G(chunk((.46, .42, .34), i, 12, .1), (fx + math.cos(a) * d, fy + math.sin(a) * d, .6 + .14 * (i % 3)), (0, 0, a), tag="Ember")
    for i in range(3): a = 2 * PI * i / 3 + .5; log((fx + math.cos(a) * 3.1, fy + math.sin(a) * 3.1, -.1), (fx - math.cos(a) * .4, fy - math.sin(a) * .4, 7.4), .2, WOODL, 7)
    add(ROPE, torus(.42, .15, 10, 6), (fx, fy, 6.55), (PI2, 0, 0), kind="matte", dens=.6); rod((fx, fy, 6.5), (fx, fy, 4.7), .07, IRON, 5); lath(IRON, [(fx - 1.05, fy, 3.6), (fx - .8, fy, 4.4), (fx, fy, 4.75), (fx + .8, fy, 4.4), (fx + 1.05, fy, 3.6)], .08, 6, 3, iron_fn, "matte", .6)
    add(IRON, lathe([(0, 2.25), (.6, 2.3), (1.05, 2.75), (1.15, 3.2), (1.02, 3.65), (1.2, 3.72), (1.2, 3.88), (1.0, 3.88), (.95, 3.6), (0, 3.58)], 16), (fx, fy, 0), kind="matte", fn=lambda k: (iron_fn(k), k.over(C(214, 116, 62), (np.hypot(k.L[:, 0], k.L[:, 1]) < .97) * (k.L[:, 2] > 3.4)), k.over(GOLD, sm(.05, -.05, dots(k, .35, .1, 3, 0, .5)[0]) * (np.hypot(k.L[:, 0], k.L[:, 1]) < .9) * (k.L[:, 2] > 3.4)), k.over(ORANGE, sm(2.7, 2.25, k.L[:, 2]) * .4)))
    for a in (.6, 2.6, 4.4):
        with fr((fx + math.cos(a) * 6.2, fy + math.sin(a) * 6.2, 0), (0, 0, a - PI2)):
            log((-2.9, 0, .72), (2.9, 0, .72), .66, WOOD, 10); [log((x, -.8, .3), (x, .8, .3), .32, WOODD, 7) for x in (-1.9, 1.9)]; add(HIDED if a > 1 else C(196, 66, 60), loft([[(u + .1 * math.sin(j * 2), y, z) for j, (y, z) in enumerate(((-.86, .7), (-.6, 1.32), (0, 1.52), (.6, 1.32), (.86, .7), (.72, .7), (.5, 1.18), (0, 1.38), (-.5, 1.18), (-.72, .7)))] for u in (-1.8, -.6, .6, 1.8)]), kind="felt", fn=hide if a > 1 else cloth(CREAM, .9, 0)); ledge(-2.8, -1.9, 0, 1.34, 1.0, .3, seed=3)
    # тотем у дороги: филин, медведь, волк — лицом к дороге
    with fr((47.0, -4.0, 0), (0, 0, -PI2), 1.0):
        def head(z0, col, kind):
            H_ = 5.2; zc = z0 + H_ / 2; W2 = WOODL
            def f(k):
                round_fn(False)(k); x, z = k.L[:, 0], k.L[:, 2] - H_ / 2; fr_ = k.NL[:, 1] < -.15; k.over(W2, sm(.05, -.05, np.hypot(x / 1.15, (z + .3) / 1.5) - 1) * fr_ * .85)
                for s in (-1, 1): R_ = .62 if kind == "owl" else .4; d = np.hypot(x - s * .6, z - .6); k.over(CREAM, sm(R_, R_ - .05, d) * fr_); k.over(COAL, sm(R_ * .55, R_ * .55 - .05, d) * fr_); k.over(WHITE, sm(.12, .08, np.hypot(x - s * .6 + .1, z - .72)) * fr_); k.over(shade(col), line(z - 1.35 - s * (x - s * .6) * (.35 if kind != "owl" else -.4), .2) * (np.abs(x - s * .6) < .6) * fr_)
                if kind == "owl": k.over(shade(col), line((z * 1.4 + np.abs(((x * 1.3) % 1) - .5)) % 1 - .5, .2) * (z < -.9) * fr_ * .8)
                else: k.over(COAL, sm(.32, .26, np.hypot(x, (z + .15) * 1.4)) * fr_); k.over(COAL, line(z + 1.1 + .25 * np.cos(x * 3), .14) * (np.abs(x) < .95) * fr_); k.over(CREAM, sm(.0, -.1, np.abs((x * 2.2) % 1 - .5) * 2 - (z + 1.05) * -2.6 - .2) * (np.abs(x) < .7) * (z > -1.5) * (z < -1.12) * fr_)
                for e in (.14, H_ - .14): k.over(CREAM, line(k.L[:, 2] - e, .3)); k.over(RED, line(k.L[:, 2] - e, .3) * (((k.W[:, 1] * 14) % 1) < .5))
            add(col, lathe([(0, 0), (1.55, 0), (1.62, .3), (1.5, .5), (1.72, 1.6), (1.72, 3.6), (1.5, H_ - .5), (1.62, H_ - .3), (1.55, H_), (0, H_)], 18), (0, 0, z0), kind="wood", fn=f, dens=1.7)
            for s in (-1, 1): add(col, lathe([(0, 0), (.55, 0), (.5, .5), (.22, 1.0), (0, 1.15)] if kind != "bear" else [(0, 0), (.6, .0), (.62, .4), (.4, .8), (0, .9)], 8), (s * 1.15, -.4, z0 + H_ - .75), (-.15, s * .5, 0), kind="wood", fn=lambda k: k.over(C(226, 130, 116), (k.NL[:, 1] < -.5) * sm(.35, .25, np.abs(k.L[:, 0])) * .8), dens=.9)
            if kind == "owl": add(GOLD, lathe([(.45, 0), (.34, .35), (0, .95)], 6), (0, -1.5, zc + .25), (2.2, 0, 0), kind="candy")
            else: add(WOODL, ball(.72, 12, 7), (0, -1.35, zc - .3), scale=(1, .9, .72), kind="wood", fn=lambda k: k.over(COAL, sm(.3, .24, np.hypot(k.L[:, 0], (k.L[:, 2] - .3) * 1.3)) * (k.NL[:, 1] < -.2)), dens=1.1)
        log((0, 0, -.4), (0, 0, 1.3), 1.75, WOODD, 12, seq(round_fn(), frost(1.0))); head(1.2, C(150, 104, 86), "bear"); head(6.4, C(120, 142, 176), "wolf"); head(11.6, C(188, 122, 82), "owl")
        def wing(k): boards(9, 0, 2, joint=0)(k); u = np.abs(k.L[:, 0]); k.over(CREAM, sm(3.4, 3.5, u)); k.over(RED, line(u - 3.0, .3)); k.over(BLUE, line(u - 2.3, .3)); k.over(shade(k.col), line((u * 1.8) % 1 - .5, .12) * .5)
        for s in (-1, 1): add(WOOD, loft([[(s * x, y, z) for y, z in ((-.2, a), (.2, a), (.2, b), (-.2, b))] for x, a, b in ((1.2, 13.0, 15.6), (2.8, 13.5, 16.6), (4.2, 14.2, 17.2), (5.1, 15.6, 17.4))]), (0, .4, 0), kind="wood", fn=wing); ledge(1.6, 4.4, 0, 0, .6, .35, 0, 3, (0 if s > 0 else -6.0, .4, 16.45)) if False else None
        add(WOODD, lathe([(0, 0), (1.4, 0), (1.3, .5), (.8, .9), (0, 1.0)], 12), (0, 0, 16.8), kind="wood"); puff((0, .2, 17.5), 1.2, .8, 11)
        for s in (-1, 1):
            for P_, w in (([(.5, 17.4), (1.6, 18.6), (2.5, 20.3), (2.4, 22.4)], .32), ([(1.7, 18.8), (2.9, 19.1), (3.6, 20.1)], .22), ([(2.5, 20.4), (3.5, 21.2), (3.9, 22.3)], .2), ([(1.1, 18.0), (.9, 19.4), (1.2, 20.4)], .2)): lath(BONE, [(s * x, 0, z) for x, z in P_], lambda t, w=w: w * (1 - .6 * t), 7, 3, lambda k: k.over(C(186, 150, 124), sm(.6, 0, k.W[:, 0]) * .6), "cream")
    drift((47.6, -3.6, -.1), 3.0, 2.6, .8, 3, 14, 4, -.9, .1); stone((1.1, 1.0, .8), (45.2, -6.0, .3), (0, 0, 1), 9, 16, ROCK3, 1.0, .3)
    # фонарные столбы, вешала с рыбой, нарты
    for x, y in ((42.0, -14.0), (42.0, 26.0)):
        post(x, y, 8.7, .42, -.3); log((x + .5, y, 7.7), (x - 2.2, y, 7.7), .2, WOODL, 7); bar((x, y, 6.2), (x - 1.4, y, 7.6), .22, .22); lantern((x - 1.8, y, 5.75), 1.05, .4); drift((x + .2, y + .3, -.1), 1.7, 1.4, .8, 2, 11, 4, -.7, .1); [bx(c_, (.12, .9, 1.1), (x - .1, y, z), fn=None, kind="felt") for z, c_ in ()]
        bx(RED, (.95, .95, .5), (x, y, 4.4), r=.1, fn=lambda k: k.over(CREAM, line((np.arctan2(k.L[:, 1], k.L[:, 0]) * 3) % 1 - .5, .4)), kind="felt")
    X, Y = 56.0, 34.0
    for s in (-1, 1): [log((X + e * 1.9, Y + s * 4, -.2), (X - e * .35, Y + s * 4, 7.0), .24, WOODL, 7, seq(round_fn(), frost(.8))) for e in (-1, 1)]
    for z, x in ((6.15, 0), (3.7, -.95), (3.7, .95)): log((X + x, Y - 4.8, z), (X + x, Y + 4.8, z), .2, WOOD, 7)
    with fr((X, Y, 0), (0, 0, PI2)): ledge(-4.6, 4.6, 0, 6.32, .5, .3, seed=5)
    for i in range(7): fish((X, Y - 3.3 + i * 1.1, 4.75), PI2 + q.uniform(-.4, .4), 1.05, C(150, 180, 214) if i % 3 else C(236, 140, 104))
    for i in range(4): fish((X - .95, Y - 2.8 + i * 1.8, 2.35), PI2 + q.uniform(-.4, .4), 1.0, C(236, 140, 104) if i % 2 else C(150, 180, 214))
    with fr((78, 24, 0), (0, 0, 2.5)): narta()
    for x, y, a, b, h, s in ((80, 33, 6, 3.6, 1.5, 1), (57, 41, 4.6, 2.6, 1.1, 4), (98, 22, 4.2, 4.8, 1.6, 6), (56.6, 34, 1.5, 4.6, .4, 7)): drift((x, y, -.1), a, b, h, s, 15, 5, -1.0, .2)
    for x, y, h, s in ((101, 16, 13, 1), (92, 30, 15, 2), (106, 26, 11, 3)): pine(x, y, 0, h, s); drift((x, y, -.1), 2.4, 2.2, .9, s, 11, 4, -.8, .1); solid(x, y, 3, 1.4, 1.4, 6)

def VillageShop():
    item("VillageShop", 1024, note="Деревня: лавка торговца")
    with fr((50, 16, 0), (0, 0, -PI2)):                                         # лицом к дороге; местный X вдоль прилавка
        def cl(k): boards(9, 0, 2, .05, 0)(k)
        for i in range(4): bx((WOOD, WOODL)[i % 2], (7.6, .22, .8), (0, -1.0, .5 + i * .8), fn=cl, dens=1.1)
        for s in (-1, 1): [bx(WOOD, (.22, 2.0, .8), (s * 3.75, 0, .5 + i * .8), fn=boards(9, 1, 2, joint=0), dens=.8) for i in range(4)]
        def cp(k): boards(.85, 0, 1, joint=0)(k)
        bx(WOODL, (8.4, 2.9, .3), (0, -.05, 3.5), fn=cp, dens=1.3); bx(C(196, 66, 60), (6.6, .1, 1.5), (0, -1.2, 2.75), r=.03, fn=lambda k: (cloth()(k), k.over(CREAM, zig(k.L[:, 2], k.L[:, 0] * 1.1, .15, .22, .16)), k.over(GOLD, line(k.L[:, 2] + .6, .14)), k.over(C(52, 118, 170), zig(k.L[:, 2], k.L[:, 0] * 1.1, -.25, .22, .1))), kind="felt", dens=1.3)
        for s in (-1, 1):
            for y, h in ((-1.7, 8.3), (4.4, 6.9)): log((s * 4.6, y, -.3), (s * 4.6, y, h), .32, WOOD, 8, seq(round_fn(), frost(.8)))
            log((s * 4.6, -2.8, 8.4), (s * 4.6, 5.4, 6.55), .22, WOODL, 7)
        for y, h in ((-1.7, 8.25), (4.4, 6.85)): log((-5.4, y, h), (5.4, y, h), .22, WOODL, 7)
        z = lambda x, y: 8.62 - (y + 2.6) * .228 - .4 * math.sin(PI * (y + 1.7) / 6.1) * (1 if -1.7 < y < 4.4 else 0) - .1 * math.cos(x * 1.35)
        Ys = (-2.9, -1.7, 0, 1.4, 2.8, 4.4, 5.4); add(HIDE, loft([[(x, y, z(x, y) + .14) for y in Ys] + [(x, y, z(x, y) - .06) for y in Ys[::-1]] for x in [-5.2 + 10.4 * i / 13 for i in range(14)]]), kind="felt", fn=lambda k: (hide(k), k.over(C(196, 66, 60), (((k.L[:, 0] + 50.2) / 2.6) % 1 < .5) * 1.0), k.over(CREAM, line(((k.L[:, 0] + 50.2) / 1.3) % 1 - 0.0, .1) + line(((k.L[:, 0] + 50.2) / 1.3) % 1 - 1.0, .1))), dens=1.1)
        for i in range(12): add((C(196, 66, 60), CREAM, C(52, 118, 170))[i % 3], prism([(-.44, 0), (.44, 0), (.44, -.5), (0, -1.05), (-.44, -.5)], .12, .03), (-4.8 + i * .87, -2.92, 8.6), kind="felt", dens=.8)
        quilt(-4.9, 4.9, -2.9, 2.9, 0, 1.0, 5, Tm((0, 1.35, 7.95), (-.228, 0, 0)), 1.5, .25); icicles(-5, 5, 5.35, 6.6, 7, 3)
        # товар: меха, весы, корзины, банки
        for i, (x, zz, c_) in enumerate(((2.95, 0, HIDED), (3.75, 0, C(240, 234, 224)), (3.35, .72, HIDE))): log((x, -1.1, 4.05 + zz), (x, .8, 4.05 + zz), .42, c_, 10, lambda k: (furry(k), k.over(shade(k.col), (np.abs(k.NL[:, 2]) > .7) * line((np.hypot(k.L[:, 0], k.L[:, 1]) * 5) % 1 - .5, .4)), k.over(RED, line(k.L[:, 2] - 1.0, .16))), kind="felt")
        add(GOLD, lathe([(0, 0), (.55, 0), (.5, .12), (.12, .22), (.08, 1.65), (.14, 1.75), (0, 1.9)], 11), (1.25, -.4, 3.65), kind="candy"); lath(GOLD, [(.45, -.4, 5.15), (1.25, -.4, 5.35), (2.05, -.4, 5.25)], .07, 6, 3, None if False else (lambda k: None), "candy")
        for x, zz in ((.5, 4.05), (2.0, 4.2)): add(GOLD, lathe([(0, .1), (.14, 0), (.4, .14), (.45, .26), (.36, .26), (0, .14)], 12), (x, -.4, zz), kind="candy"); [rope((x + math.cos(a) * .38, -.4 + math.sin(a) * .38, zz + .25), (x, -.4, zz + 1.0), .03) for a in (0, 2.1, 4.2)]
        for x, r in ((-1.95, .62), (-3.35, .68)): add(HAY, lathe([(0, 0), (r * .75, 0), (r, .4), (r * 1.05, .75), (r * 1.15, .8), (r * 1.15, .95), (r * .92, .95), (r * .9, .7), (0, .7)], 13), (x, -.2, 3.65), kind="matte", fn=lambda k: (k.shadow((((np.floor(k.W[:, 1] * 22) + np.floor(k.L[:, 2] * 5)) % 2) < 1) * .4)), dens=1.2)
        [add(C(222, 56, 70), ball(.17, 7, 5), (-1.95 + math.cos(i * 2.4) * .16 * math.sqrt(i), -.2 + math.sin(i * 2.4) * .16 * math.sqrt(i), 4.42 + .07 * (i % 3)), kind="candy", dens=.8) for i in range(12)]; [fish((-3.55 + i * .22, -.2 + .1 * i, 4.9), i * .9, .72, C(236, 140, 104) if i % 2 else C(150, 180, 214)) for i in range(3)]
        for i, c_ in enumerate((HIDED, C(240, 234, 224), HIDE)): add(c_, prism([(-1.0, 0), (-.5, .16), (.5, .16), (1.0, 0), (.8, -1.4), (1.2, -2.9), (.6, -2.6), (0, -3.5), (-.6, -2.6), (-1.2, -2.9), (-.8, -1.4)], .16, .05), (-2.8 + i * 2.8, 4.35, 6.4), kind="felt", fn=lambda k: (hide(k), k.over(lite(k.col), sm(.5, .3, np.abs(k.L[:, 0])) * .5)))
        lantern((-3.6, -1.95, 6.9), .95, .3); barrel((6.0, .4, 0), .95, snow=True); crate((-6.0, .3, 0), (1.9, 1.9, 1.7), .2, snow=True); crate((-6.3, 2.5, 0), 1.5, -.3, WOODL)
        with fr((-.4, 2.2, .25), k=1.12): person(C(50, 112, 164), C(206, 66, 60), beard=True)
        for x, y, a, b, h, s in ((-5.6, 4.4, 2.0, 1.6, .9, 1), (5.4, 4.6, 2.2, 1.6, 1.0, 2), (0, -2.6, 4.2, .9, .3, 3)): drift((x, y, -.1), a, b, h, s, 13, 4, -.8, .1)

def VillagePen():
    item("VillagePen", 1024, note="Деревня: загон оленей"); cx, cy = 96.0, -22.0; q = random.Random(6)
    segs = [b for b in json.load(open("Models/Landmarks/collide.json"))["box"]["HerdersVillage"] if abs(b["s"][0] - 4.682) < .01]
    an = sorted(math.atan2(b["p"][2] - cy, -b["p"][0] - cx) % (2 * PI) for b in segs); st = 2 * PI / 16; ends = sorted({round((a + e * st / 2) / st * 2) % 32 for a in an for e in (-1, 1)}); R_ = 12.0
    P = lambda a, z, r=R_: V((cx + math.cos(a) * r, cy + math.sin(a) * r, z))
    for i in ends: a = i * st / 2; h = 5.0 + q.uniform(-.3, .4); x, y, _ = P(a, 0); log((x, y, -.4), (x, y, h), .34, WOOD, 8, seq(round_fn(), frost(.9))); puff((x, y, h - .05), .5, .42, 8); drift((x, y, -.1), 1.5, 1.2, .6, i, 10, 3, -.6, .1)
    for a in an:
        for j, z in enumerate((1.4, 2.7, 4.0)): u, v = P(a - st / 2 * 1.08, z + q.uniform(-.15, .15), R_ - .3 if j % 2 else R_ + .3), P(a + st / 2 * 1.08, z + q.uniform(-.15, .15), R_ - .3 if j % 2 else R_ + .3); log(u, v, .2, WOODL if j % 2 else WOOD, 7)
        m = (P(a, 4.22) + P(a, 4.22)) / 2; ledge(-1.9, 1.9, 0, 0, .5, .3, a + PI2, int(a * 9), m + V((math.cos(a) * .3, math.sin(a) * .3, 0)))
    # ворота распахнуты внутрь
    g0, g1 = PI - st, PI + st; a, b = P(g0, 0), P(g1, 0); [log((p.x, p.y, -.4), (p.x, p.y, 7.0), .4, WOOD, 9, seq(round_fn(), frost(.9))) for p in (a, b)]; log((a.x, a.y + .9, 7.0), (b.x, b.y - .9, 7.0), .32, WOODL, 8); d = V((a.x + 4.4, a.y - .8, 0))
    with fr((a.x, (a.y + b.y) / 2, 0), (0, 0, PI2)): ledge(-4.8, 4.8, 0, 7.25, .7, .4, seed=4)
    for z in (1.2, 2.5, 3.8): log((a.x + .3, a.y, z), (d.x, d.y, z), .18, WOODL, 7)
    log((d.x, d.y, .5), (d.x, d.y, 4.4), .22, WOOD, 7); log((a.x + .3, a.y, 1.2), (d.x, d.y, 3.8), .16, WOODD, 6)
    for s, x in ((1, 0), (-1, 0)): lath(BONE, [(a.x, cy + s * .3, 7.2), (a.x, cy + s * 1.2, 7.9), (a.x, cy + s * 1.7, 9.2), (a.x, cy + s * 1.5, 10.2)], lambda t: .26 * (1 - .6 * t), 7, 3, lambda k: None, "cream"); lath(BONE, [(a.x, cy + s * 1.3, 8.1), (a.x, cy + s * 2.3, 8.5), (a.x, cy + s * 2.7, 9.3)], lambda t: .19 * (1 - .6 * t), 6, 3, lambda k: None, "cream")
    def snowy(k): d = np.hypot(k.P[:, 0] - cx, k.P[:, 1] - cy) + .9 * fbm(k.P, .4, 3); k.over(SNOWB, sm(10.8, 9.4, d)); f, h = dots(k, 1.1, .26, 8, .4, .85); k.over(SNOWD, sm(.04, -.04, f) * sm(10, 9, d) * .9); k.over(HAY, sm(.05, -.03, dots(k, .8, .07, 3, 1.4, .5)[0]) * sm(7.5, 5.5, d))
    bm = lathe([(0, .14), (.5, .14), (.85, .12), (1, -.1)], 26); bmesh.ops.scale(bm, vec=(11.6, 11.6, 1), verts=bm.verts); add(SNOWC, bm, (cx, cy, 0), kind="cream0", fn=snowy, dens=.6)
    def hay(k): n = noise(k.P, (4, 4, 1.2), 4); k.shadow(sm(.05, .6, n) * .5); k.glow(sm(-.05, -.6, n) * .6); k.over(ROPE * .7, line(np.abs(k.L[:, 0]) - .85, .14)); top_snow(.75)(k)
    for x, y, r in ((103, -14.5, .3), (101.5, -31, -.4), (91, -30.5, .7)): bx(HAY, (3.2, 1.9, 1.7), (x, y, .85), (0, 0, r), .22, hay, "felt"); quilt(-1.2, 1.2, -.7, .7, 0, .35, int(x), Tm((x, y, 1.68), (0, 0, r)), .8, .1)
    bx(HAY, (2.6, 1.7, 1.4), (103.4, -14.3, 2.3), (0, .06, .7), .2, hay, "felt")
    for s in (-1, 1): bx(WOODL, (5.4, .22, 1.2), (97, -13.2 + s * .75, 1.2), (s * -.35, 0, 0), fn=boards(9, 0, 2, joint=0)); bar((97 + s * 2.3, -14.3, .1), (97 + s * 2.3, -12.1, 1.5), .26, .22); bar((97 + s * 2.3, -12.1, .1), (97 + s * 2.3, -14.3, 1.5), .26, .22)
    pile((97, -13.2, 1.0), 2.3, .7, .7, 3, 90); ITEMS["VillagePen"]["parts"][-1].update(color=np.asarray(HAY, np.float32), fn=lambda k: (k.shadow(sm(.05, .6, noise(k.P, (4, 4, 2), 4)) * .5), k.glow(sm(-.05, -.6, noise(k.P, (4, 4, 2), 4)) * .6)))
    with fr((81.6, -26.6, 0), (0, 0, -2.3)): person(C(206, 66, 60), C(52, 118, 170), wave=True)
    with fr((77, -33, .05), (0, 0, .35)): narta()
    for x, y, a_, b_, h, s in ((69, -37, 5.5, 3.2, 1.5, 3), (108.5, -30, 2.8, 5.0, 1.6, 2), (98, -36.4, 6, 2.6, 1.5, 5), (108.6, -12, 2.8, 4.4, 1.4, 6)): drift((x, y, -.1), a_, b_, h, s, 15, 5, -1.0, .2)

# ================================================================ ледокол
CX, B0, DZ = 64.0, 14.0, 15.0
MB = Matrix.Translation((0, -8, 0)) @ Matrix.Rotation(R(-7), 4, 'X') @ Matrix.Translation((0, 8, 0)) @ Matrix.Translation((0, 0, 1.5))
MS = Matrix.Translation((CX, 0, 0)) @ Matrix.Rotation(R(-4), 4, 'Y') @ Matrix.Translation((-CX, 0, 0))
def beam(y):
    if y < -26: t = min(1.0, (-26 - y) / 38); return B0 * max(.04, math.sqrt(1 - t * t))
    return B0 * (1 - .25 * (y - 44) / 16) if y > 44 else B0
PROF = [(1.02, DZ + 1.5), (1.01, 13.4), (1.0, 11.2), (1.0, 9.4), (1.0, 7.6), (.99, 5.6), (.97, 3.4), (.93, 1.2), (.82, -1.2), (.62, -3.4), (.3, -5.2)]
def hullpt(s, y, i, off=0.0):
    f, z = PROF[i]; f *= 1 - max(0, (-40 - y) / 24) * .5 * (1 - max(0, min(1, (z + 6) / 15))); fl = 1 + max(0, (-30 - y) / 34) * .16 * max(0, z / 16); yy = y - max(0, (-50 - y) / 14) * (z - 6) * .22; return V((CX + s * max(.15, beam(y) * f * fl + off), yy, z))
def hull_paint(M):
    I = M.inverted(); I3 = np.array(I.to_3x3(), np.float32); T_ = np.array(I.translation, np.float32)
    def f(k):
        Q = k.P @ I3.T + T_; x, y, z = Q[:, 0] - CX, Q[:, 1], Q[:, 2]; n = fbm(k.P, .35, 3); k.over(HULLR, sm(7.35, 7.25, z)); k.over(CREAM, line(z - 7.65, .7)); k.over(CREAM, line(z - 15.4, .3) * .9); k.shadow(sm(.1, .6, n) * .3); k.glow(sm(-.1, -.6, n) * .25)
        px, pz = (y / 6.2) % 1, ((z + 6 + .0) / 3.72) % 1; k.shadow(np.maximum(line(np.minimum(px, 1 - px) * 6.2, .12), line(np.minimum(pz, 1 - pz) * 3.72, .1)) * .75); k.glow(np.maximum(line(np.minimum(px, 1 - px) * 6.2 - .16, .08), line(np.minimum(pz, 1 - pz) * 3.72 - .14, .07)) * .4)
        rv = np.hypot(np.minimum(px, 1 - px) * 6.2 - .36, ((z * 1.25) % 1 - .5) / 1.25); k.over(lite(k.col), sm(.12, .07, rv) * .7); s_ = noise(np.stack([y * 1.0, z * .13, x * .02], 1), 1.0, 8); k.over(C(196, 108, 74), sm(.32, .62, s_) * sm(-.2, .3, n + .2) * .75); u = sm(.42, .5, fbm(k.P, .55, 12)); k.over(C(206, 122, 84), u * .85); k.over(shade(C(196, 108, 74)), u * sm(.55, .7, fbm(k.P, .55, 12)) * .6)
        for r_, w in ((2.0, .3),):                                                       # снежинка на носу
            v, h = y + 39.0, z - 11.4; rr = np.hypot(v, h); an = np.arctan2(h, v); d = np.abs(((an / (PI / 3)) % 1) - .5); arm = np.abs(np.sin((d - .5) * PI / 3)) * rr; m = sm(w / 2 + .03, w / 2 - .03, arm) * (rr < 2.5); tw_ = np.abs(arm - np.abs(rr - 1.5) * .9) ; m = np.maximum(m, sm(.17, .11, np.abs(arm - (rr - 1.25) * .75)) * (rr > 1.25) * (rr < 2.2)); k.over(CREAM, m * (np.abs(x) > 6)); k.over(CREAM, line(rr - 2.95, .28) * (np.abs(x) > 6))
        for i in range(6): k.over(CREAM, box2(y, z, -55.2 - .5, 1.0 + i * 1.15, .55 if i % 2 else .32, .13) * .9)
        d = 1.9 - k.P[:, 2] + 1.2 * fbm(k.P, .6, 5); k.over(C(170, 214, 244), sm(-1.2, .2, d) * .8); k.over(SNOWC, sm(.1, .9, d)); k.over(SNOWB, sm(.72, .8, k.N[:, 2])); k.over(SNOWC, sm(.8, .92, k.N[:, 2]))
    return f
def hull(M, y0, y1, cut, seed):
    q = random.Random(seed); n = max(8, round((y1 - y0) / 3.6)); ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]; d = 1 if cut == y1 else -1; m = len(PROF); bm = bmesh.new(); tj = {(s, i): q.uniform(-2.2, 2.4) for s in (-1, 1) for i in range(m)}
    def row(y, off, t): return [bm.verts.new(M @ hullpt(s, y, i, off) + M.to_3x3() @ V((0, d * tj[s, i] if t else 0, 0))) for s, I in ((-1, range(m)), (1, range(m - 1, -1, -1))) for i in I]
    out = [row(y, 0, abs(y - cut) < .1) for y in ys]; k_ = [y for y in ys if abs(y - cut) < 6.5]; inn = [row(y, -.55, abs(y - cut) < .1) for y in k_]
    for G_, fl in ((out, False), (inn, True)):
        for a, b in zip(G_, G_[1:]): [bm.faces.new((a[j], b[j], b[j + 1], a[j + 1])[::-1 if fl else 1]) for j in range(len(a) - 1)]
    e0, e1 = (out[-1], inn[-1]) if d > 0 else (out[0], inn[0]); [bm.faces.new((e0[j], e1[j], e1[j + 1], e0[j + 1])) for j in range(len(e0) - 1)]
    if cut == y1: pass
    else: bm.faces.new(out[-1])                                                         # корма закрыта
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); c = M @ V((CX, (y0 + y1) / 2, 5)); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); of = [f for f in bm.faces if all(v in set(sum(out, [])) for v in f.verts)]
    if sum(f.normal.dot(f.calc_center_median() - c) for f in of) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add(HULL, bm, kind="candy0", fn=hull_paint(M), dens=1.0)
    # планширь, палуба, леера
    pr = lambda s, y, z, o=0: M @ (hullpt(s, y, 0, o) + V((0, 0, z)))
    for s in (-1, 1):
        lath(CREAM, [pr(s, y, .1, -.15) for y in ys], .34, 7, 1, lambda k: k.over(SNOWC, sm(.45, .7, k.N[:, 2] + .3 * fbm(k.P, .6, 4))), "candy", .7); pts = [y for y in ys if beam(y) > 4 and abs(y - cut) > 1]
        for y in pts[::2]: rod(pr(s, y, 0, -.2), pr(s, y, 2.6, -.2), .13, STEEL, 6)
        if len(pts) > 1: [lath(STEEL, [pr(s, y, z, -.2) for y in pts[: len(pts) - (1 - len(pts) % 2)]], .11, 5, 1, iron_fn, "matte", .5) for z in (1.4, 2.6)]
    I = M.inverted(); I3 = np.array(I.to_3x3(), np.float32); T_ = np.array(I.translation, np.float32)
    def dk(k):
        L = k.L.copy(); boards(1.15, 1, 0, .05)(k); Q = k.P @ I3.T + T_; yb = np.array([beam(v) for v in np.linspace(-64, 60, 125)], np.float32)[np.clip(np.round(Q[:, 1] + 64).astype(int), 0, 124)]; e = yb - np.abs(Q[:, 0] - CX) + 1.6 * fbm(k.P, .4, 4); c_ = np.abs(Q[:, 1] - cut); q_ = np.maximum(sm(3.4, 2.2, e), sm(.05, .3, fbm(k.P, .14, 9)) * .0 + sm(.12, .3, fbm(k.P, .16, 9)) * (c_ > 3)) * (k.NL[:, 2] > .5); k.over(SNOWB, sm(.1, .5, q_)); k.over(SNOWC, sm(.4, .9, q_)); k.over(shade(k.col), sm(2.2, .4, c_) * .3 * (q_ < .3))
    bm = bmesh.new(); g = []
    for y in ys:
        w = max(.3, hullpt(1, y, 1).x - CX - .3); yy = y + (d * q.uniform(-.8, .3) if abs(y - cut) < .1 else 0); g.append([bm.verts.new((CX + w * u, yy + (d * q.uniform(-1.4, 1.6) if abs(y - cut) < .1 else 0), DZ + .25 - (0 if t else .5))) for t in (1, 0) for u in ((-1, -.66, -.33, 0, .33, .66, 1) if t else (1, .66, .33, 0, -.33, -.66, -1))])
    for a, b in zip(g, g[1:]): [bm.faces.new((a[j], b[j], b[(j + 1) % 14], a[(j + 1) % 14])) for j in range(14)]
    bm.faces.new(g[0]); bm.faces.new(g[-1]); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    with fr(M=M): add(DECK, bm, kind="wood", fn=dk, dens=.8)
    # иллюминаторы
    for s in (-1, 1):
        for y in [ys[0] + 9 + i * 7.6 for i in range(int((y1 - y0 - 12) / 7.6) + 1)]:
            if abs(y + 39) < 4.4 or abs(y + 49) < 3.2 or abs(y - cut) < 4: continue
            p = hullpt(s, y, 2, .05); u = (hullpt(s, y + .5, 2) - hullpt(s, y - .5, 2)).normalized(); nn = V((s * abs(u.y), -s * u.x * (1 if s > 0 else 1), 0)); e = tuple((M.to_3x3() @ nn).to_track_quat('Z', 'Y').to_euler()); p = M @ p; add(GOLD * .95, lathe([(.62, -.1), (1.05, -.1), (1.05, .18), (.9, .3), (.66, .26), (.62, .05)], 14), p, e, kind="candy", fn=lambda k: k.shadow(line((np.arctan2(k.L[:, 1], k.L[:, 0]) / (PI / 4)) % 1 - .5, .14) * .5), dens=.9); (G(lathe([(0, .06), (.7, .06), (.7, -.05), (0, -.05)], 14), p, e) if int(y * 3) % 3 else add(GLASS, lathe([(0, .08), (.7, .06), (.7, -.05)], 14), p, e, kind="candy", fn=lambda k: k.over(GLASSL, line(k.L[:, 0] + k.L[:, 1] * .6, .3)), dens=.8))
    # разлом: переборка, шпангоуты, два настила, трубы
    yb = cut - d * 4.2; X = lambda x, y, z: (CX + x, y, z)
    with fr(M=M):
        def bk(k): x, z = k.L[:, 0], k.L[:, 2]; k.over(C(196, 202, 206), sm(.05, -.05, z + 6.6 - 7.2 + .0) * 0.0); k.over(C(94, 148, 138), (z > .6) * 1.0); k.over(CREAM, line(z - .6, .3)); px = (x / 3.4 + .5) % 1; k.shadow(line(np.minimum(px, 1 - px) * 3.4, .16) * .8); k.shadow(sm(.1, .6, fbm(k.P, .5, 3)) * .4); u = sm(.25, .4, fbm(k.P, .5, 12)); k.over(C(190, 106, 74), u * .8); k.shadow(sm(5, 8.4, np.abs(z)) * .35)
        poly = [(s * (B0 * PROF[i][0] - .4), PROF[i][1] + (0 if i else -1.2)) for s, I in ((-1, range(8)), (1, range(7, -1, -1))) for i in I]; bm = bmesh.new(); A_ = [bm.verts.new((x, 0, z - 6.6)) for x, z in poly]; bm.faces.new(A_); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.y for f in bm.faces) * d < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
        add(C(150, 128, 128), bm, X(0, yb, 6.6), kind="matte0", fn=bk, dens=1.0)
        for i in range(3):
            y = cut - d * (.4 + i * 1.6)
            for s in (-1, 1): P = [hullpt(s, y, j, -1.15) for j in range(1, 8)]; [bar(a, b, .45, .8, C(178, 84, 72), iron_fn, .05, .5, "matte") for a, b in zip(P[::2], P[2::2])]
        for z in (1.45, 8.6):
            for i in range(13): L = q.uniform(-1.8, 1.2) * (.9 if z > 5 else .4); a, b = cut + d * L, yb; bx(WOODL if i % 3 else WOOD, (1.96, abs(a - b), .34), X(-12.3 + i * 2.05, (a + b) / 2, z - .02), (0, 0, 0), .05, boards(9, 1, 0, joint=0), dens=.7)
            for x in (-9, -3, 3, 9): bar(X(x, yb, z - .45), X(x, cut - d * .4, z - .45), .4, .5, C(178, 84, 72), iron_fn, .05, .5, "matte")
        for x, z, r_, c_ in ((-9.4, 13.6, .42, C(214, 120, 70)), (-8.2, 13.9, .26, STEEL), (6, 13.4, .46, C(94, 148, 138)), (9.8, 13.7, .28, STEEL), (2, 7.2, .34, C(214, 120, 70)), (-5, 7.3, .24, STEEL)): e = q.uniform(-.8, 1.4); rod(X(x, yb, z), X(x, cut + d * e, z), r_, c_, 9); add(IRON, lathe([(r_, -.2), (r_ * 1.4, -.18), (r_ * 1.4, .18), (r_, .2)], 9), X(x, cut - d * 2.2, z), (PI2, 0, 0), kind="matte", dens=.6)
        for x in (-11, -3.4, 4, 11): lath(DARK, [X(x, cut - d * 1.4, 14.6), X(x + .3, cut + d * .2, 13.0), X(x - .3, cut + d * .5, 11.6), X(x + .2, cut + d * .2, 10.4)], .1, 5, 2, lambda k: None, "matte", .4)
        # дверь, фонарь и щиток на переборке
        dd = lambda k: (iron_fn(k), k.over(DARK, sm(.62, .56, np.hypot(k.L[:, 0], k.L[:, 2] - 1.3))), k.over(GLASSL, sm(.5, .44, np.hypot(k.L[:, 0], k.L[:, 2] - 1.3))), k.shadow(line(np.maximum(np.abs(k.L[:, 0]) - 1.0, np.abs(k.L[:, 2]) - 2.2), .08) * .8))
        bx(YEL, (2.7, .4, 5.2), X(-4.4, yb + d * .25, 4.3), r=.3, fn=dd, kind="matte"); add(RED, torus(.55, .12, 12, 5), X(-4.4, yb + d * .6, 3.6), kind="candy", dens=.7); bx(STEEL, (2.2, .5, 2.6), X(4.6, yb + d * .3, 4.6), r=.1, fn=lambda k: (iron_fn(k), k.over(YEL, sm(.75, .7, np.abs(k.L[:, 0]) + np.abs(k.L[:, 2] - .3))), k.over(DARK, sm(.5, .45, np.abs(k.L[:, 0]) + np.abs(k.L[:, 2] - .3)))), kind="matte"); lantern(X(.4, cut - d * 1.6, 6.3), .95, .5); lantern(X(-1.4, cut - d * 1.6, 13.0), .95, .4)
def ShipBow():
    item("ShipBow", 2048, note="Ледокол: нос"); hull(MB, -64, -8, -8, 3); q = random.Random(3)
    with fr(M=MB):
        lath(HULL, [(CX, hullpt(1, -64, i).y + .15, PROF[i][1] + (.25 if i == 0 else 0)) for i in range(0, 11)], .58, 8, 1, lambda k: (k.over(HULLR, sm(7.3, 7.2, k.L[:, 2])), k.over(CREAM, line(k.L[:, 2] - 7.65, .7)), k.shadow(sm(.1, .6, fbm(k.P, .5, 3)) * .3), k.over(C(196, 108, 74), sm(.3, .5, fbm(k.P, .6, 8)) * .6)), "candy", .8)                       # форштевень
        # кран
        add(YEL, lathe([(0, 0), (2.3, 0), (2.3, .6), (1.7, 1.0), (1.55, 5.2), (1.9, 5.5), (1.9, 6.3), (0, 6.4)], 14), (CX, -26, DZ + .2), kind="candy", fn=lambda k: (k.over(DARK, line(k.L[:, 2] - .3, .5) * ((((np.arctan2(k.L[:, 1], k.L[:, 0]) * 3) + k.L[:, 2] * 2) % 1) < .5)), k.shadow(sm(.1, .6, fbm(k.P, .6, 3)) * .3)))
        bx(YEL, (3.4, 3.6, 3.0), (CX + 1.9, -25.6, DZ + 7.8), r=.25, fn=lambda k: (k.over(GLASS, np.maximum(box2(k.L[:, 0], k.L[:, 2], 0, .3, 1.2, .8) * (np.abs(k.NL[:, 1]) > .5), box2(k.L[:, 1], k.L[:, 2], 0, .3, 1.2, .8) * (np.abs(k.NL[:, 0]) > .5))), k.over(GLASSL, line(k.L[:, 0] + k.L[:, 1] + k.L[:, 2] - .4, .3) * np.maximum(box2(k.L[:, 0], k.L[:, 2], 0, .3, 1.2, .8) * (np.abs(k.NL[:, 1]) > .5), box2(k.L[:, 1], k.L[:, 2], 0, .3, 1.2, .8) * (np.abs(k.NL[:, 0]) > .5)))), kind="candy"); quilt(CX + .1, CX + 3.7, -27.5, -23.7, DZ + 9.25, .8, 2, None, 1.2, .1)
        a, b = V((CX - .8, -26, DZ + 7.2)), V((CX - .8, -45, DZ + 17)); dv = b - a; up = V((0, 9.8, 19)).normalized(); F = lambda t, sx, k_: a + dv * t + V((sx * (1 - .5 * t), 0, 0)) + up * k_ * (1 - .55 * t)
        for sx, k_ in ((-.8, 0), (.8, 0), (0, 2.0)): log(F(0, sx, k_), F(1, sx, k_), .26, YEL, 7, iron_fn, .8, "matte")
        for i in range(8): t0, t1 = i / 8, (i + 1) / 8; [log(F(t0, sx, 0), F((t0 + t1) / 2, 0, 2.0), .13, YEL, 5, iron_fn, .5, "matte") for sx in (-.8, .8)]; [log(F((t0 + t1) / 2, 0, 2.0), F(t1, sx, 0), .13, YEL, 5, iron_fn, .5, "matte") for sx in (-.8, .8)]
        rope((CX, -25, DZ + 11.4), b + V((0, 0, .6)), .1); add(YEL, lathe([(0, 0), (.9, 0), (.7, 3.0), (.3, 3.4), (0, 3.4)], 7), (CX, -25.4, DZ + 8.2), kind="candy", dens=.7)
        # люк, лебёдка, груз под брезентом
        bx(C(94, 148, 138), (10.5, 9.0, 1.6), (CX, -15.6, DZ + .9), r=.15, fn=iron_fn, kind="matte"); [bx(C(196, 88, 74), (9.9, 2.0, .35), (CX, -19 + i * 2.2, DZ + 1.85), r=.08, fn=boards(3.3, 1, 0, joint=0), kind="matte") for i in range(4)]; quilt(CX - 5, CX + 1.5, -19.9, -13.5, DZ + 2.0, .9, 5, None, 1.6, .5)
        crate((CX + 8.4, -34.5, DZ + .2), (3.4, 3.4, 3.0), .2, snow=True); crate((CX + 8.6, -30.6, DZ + .2), 2.3, -.2, WOODL); barrel((CX - 8.8, -33.0, DZ + .2), 1.0, C(222, 74, 62), snow=True); barrel((CX - 10.4, -30.8, DZ + .2), 1.0, TEAL, snow=True)
        add(IRON, lathe([(0, -2), (1.2, -2), (1.2, -1.75), (.7, -1.7), (.7, 1.7), (1.2, 1.75), (1.2, 2), (0, 2)], 12), (CX, -37.5, DZ + 1.8), (0, PI2, 0), kind="matte", fn=iron_fn); add(ROPE, lathe([(.7, -1.6), (1.05, -1.5), (1.05, 1.5), (.7, 1.6)], 12), (CX, -37.5, DZ + 1.8), (0, PI2, 0), kind="matte", fn=lambda k: k.shadow(line((k.L[:, 2] * 4) % 1 - .5, .3) * .5)); [bx(IRON, (.4, 2.0, 2.6), (CX + s * 2.4, -37.5, DZ + 1.3), fn=iron_fn, kind="matte") for s in (-1, 1)]
        drift((CX, -50, DZ), 7.6, 8.5, 2.0, 4, 18, 5, -.3, .1); drift((CX - 9, -23, DZ), 3.4, 6.5, 1.3, 6, 14, 5, -.3, .1); drift((CX + 9.6, -22, DZ), 2.8, 6, 1.2, 7, 14, 5, -.3, .1)
        # якоря
        for s in (-1, 1):
            y = -49.0; p = hullpt(s, y, 2, .1); u = (hullpt(s, y + .5, 2) - hullpt(s, y - .5, 2)).normalized(); an = math.atan2(u.y, u.x) + (0 if s < 0 else PI)
            with fr(p, (0, 0, an)):
                for sg in (-1, 1): add(IRON, lathe([(.5, -.05), (1.3, -.05), (1.3, .2), (.6, .3)], 12), (0, .0, .6), (sg * PI2, 0, 0), kind="matte", fn=iron_fn, dens=.5) if sg < 0 else None
                for yy in (.35, -.35)[:1]: bx(C(206, 212, 226), (.5, .5, 4.2), (0, -.45, -1.5), r=.1, fn=iron_fn, kind="matte"); bx(C(206, 212, 226), (2.4, .4, .45), (0, -.45, -.2), r=.1, fn=iron_fn, kind="matte"); lath(C(206, 212, 226), [(-1.9, -.45, -2.1), (-1.4, -.45, -3.3), (0, -.45, -3.8), (1.4, -.45, -3.3), (1.9, -.45, -2.1)], .32, 7, 3, iron_fn, "matte"); [add(C(206, 212, 226), lathe([(.65, 0), (0, 1.1)], 4), (e * 1.9, -.45, -2.3), (0, e * .3, 0), kind="matte", dens=.7) for e in (-1, 1)]; add(IRON, torus(.4, .12, 10, 5), (0, -.45, .85), kind="matte", dens=.6)
    icic(MB, -58, -10, 5)
def icic(M, y0, y1, seed):
    q = random.Random(seed)
    for i in range(34): s = -1 if i % 3 else 1; y = q.uniform(y0, y1); p = M @ (hullpt(s, y, 0, .2) + V((0, 0, -.1))); L = q.uniform(1.0, 3.6); add(ICE1, lathe([(0, -L), (L * .07, -L * .5), (L * .15, 0), (0, .2)], 6), p, kind="candy0", fn=lambda k: k.over(WHITE, sm(-1.6, .1, k.L[:, 2]) * .6), dens=.6)
def ShipStern():
    item("ShipStern", 2048, note="Ледокол: корма"); hull(MS, 8, 60, 8, 5)
    with fr(M=MS):
        for x, y, z_ in ((-9.8, 15, 0), (-9.8, 17.6, 0), (-7.4, 16.2, 0)): barrel((CX + x, y, DZ + .2), 1.0, (C(222, 74, 62), TEAL, YEL)[int(y) % 3], snow=True)
        crate((CX + 8.6, 15.5, DZ + .2), (4.4, 3.6, 3.2), .1, snow=True); crate((CX + 8.0, 19.6, DZ + .2), 2.4, -.3, WOODL, True); crate((CX + 8.9, 15.3, DZ + 3.5), 2.0, .5, WOODL)
        add(ROPE, torus(1.3, .4, 16, 7), (CX - 1.6, 13.5, DZ + .6), (PI2, 0, 0), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 1.4 + k.W[:, 1] * 2) % 1 - .5, .25) * .5)); add(ROPE, torus(1.05, .36, 16, 7), (CX - 1.5, 13.5, DZ + 1.2), (PI2, 0, 0), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 1.4 + k.W[:, 1] * 2) % 1 - .5, .25) * .5))
        for x, y, a, b, h, s in ((-9.5, 25, 3.4, 5.5, 1.5, 1), (9.6, 25, 3.2, 5, 1.4, 2), (0, 54, 7.5, 4.6, 1.8, 3), (3.5, 24.5, 4.2, 2.6, .9, 4)): drift((CX + x, y, DZ), a, b, h, s, 15, 5, -.3, .1)
        for s in (-1, 1): add(IRON, lathe([(0, 0), (.6, 0), (.45, .3), (.4, 1.2), (.7, 1.4), (.7, 1.7), (0, 1.8)], 9), (CX + s * 8.5, 57, DZ + .2), kind="matte", fn=iron_fn)
        # руль и винт торчат над льдом за кормой
        def scr(k): k.over(lite(k.col), sm(.3, .9, k.N[:, 2]) * .5); iron_fn(k)
        bx(HULLR, (.9, 4.6, 8.5), (CX, 63.0, 1.8), r=.25, fn=seq(iron_fn, frost(3.0)), kind="matte"); rod((CX, 62, 5.5), (CX, 60, 9.0), .5, IRON, 8)
    icic(MS, 12, 58, 7)
def ShipTower():
    item("ShipTower", 2048, note="Ледокол: рубка, труба, мачта"); D = DZ + .2
    def wall(z0, h):
        def f(k):
            z = k.L[:, 2] + h / 2; k.over(C(196, 62, 58), line(z - .45, .9)); sd = np.abs(k.NL[:, 2]) < .5; u = np.where(np.abs(k.NL[:, 0]) > .5, k.L[:, 1], k.L[:, 0]); px = (u / 2.9 + .5) % 1; k.shadow(sd * line(np.minimum(px, 1 - px) * 2.9, .1) * .5); k.shadow(sm(.05, .6, fbm(k.P, .4, 3)) * .28); s_ = noise(np.stack([u, z * .16, k.P[:, 0] * .01], 1), 1.0, 8); k.over(C(206, 132, 96), sd * sm(.4, .7, s_) * .55); k.over(SNOWB, sd * sm(.2, -.2, z - .3 - .8 * (fbm(k.P, .6, 5) + .3)) * .9)
        return f
    with fr(M=MS):
        def tier(y0, y1, w, z0, h, nw, first, cl):
            ym = (y0 + y1) / 2; bx(CREAM, (2 * w, y1 - y0, h), (CX, ym, z0 + h / 2), r=.35, fn=wall(z0, h), kind="candy", dens=1.0); bx(cl, (2 * w + 2.0, y1 - y0 + 2.0, .55), (CX, ym, z0 + h + .1), r=.15, fn=iron_fn, kind="matte", dens=.6); pc_ = []
            for i in range(nw):
                x = CX - w + 2 * w * (i + .5) / nw
                if first and abs(x - CX) < 2: continue
                win((x, y0 - .05, z0 + h * .58), 2 * w / nw - (1.9 if first else .95), h * (.32 if first else .36), 0, cl, "", first, (1, 0) if first else (0, 0), .4)
            for s in (-1, 1):
                for i in range(3 if first else 2): win((CX + s * (w + .05), y0 + (y1 - y0) * (i + .6) / (3.2 if first else 2.2), z0 + h * .58), 2.1, h * .3, s * PI2, cl, "", first, (0, 0), .4)
            yy = y1 + .7; pts = [(CX - w - .75, yy), (CX - w - .75, y0 - .75), (CX + w + .75, y0 - .75), (CX + w + .75, yy)]
            for p, r_ in zip(pts, pts[1:]):
                n = max(2, round(math.dist(p, r_) / 3.4)); [rod((p[0] + (r_[0] - p[0]) * i / n, p[1] + (r_[1] - p[1]) * i / n, z0 + h + .3), (p[0] + (r_[0] - p[0]) * i / n, p[1] + (r_[1] - p[1]) * i / n, z0 + h + 2.5), .11, CREAM, 5) for i in range(n + 1)]; [rod((*p, z0 + h + z), (*r_, z0 + h + z), .12, CREAM, 6) for z in (1.4, 2.5)]
        tier(29, 43.5, 11.5, D, 8.2, 5, True, C(52, 118, 170)); tier(30, 39.4, 9.2, D + 8.6, 6.0, 5, False, C(196, 62, 58))
        quilt(CX - 9.8, CX + 9.8, 29.4, 40.0, D + 15.0, 1.5, 4, None, 2.0, .3); quilt(CX - 12, CX + 12, 40.2, 44.2, D + 8.6, 1.2, 7, None, 1.8, .25); icicles(CX - 12, CX + 12, 28.0, D + 8.1, 14, 3); icicles(CX - 9.8, CX + 9.8, 29.0, D + 14.5, 11, 6)
        # дверь, спасательные круги, табличка-снежинка
        def dr(k): m = sm(.62, .56, np.hypot(k.L[:, 0], k.L[:, 2] - 1.4)); k.over(CREAM, sm(.85, .8, np.hypot(k.L[:, 0], k.L[:, 2] - 1.4))); pane(k, m); k.shadow(line(np.maximum(np.abs(k.L[:, 0]) - 1.1, np.abs(k.L[:, 2]) - 2.35), .1) * .7)
        bx(C(52, 118, 170), (3.2, .5, 6.0), (CX, 28.95, D + 3.2), r=.3, fn=iron_fn, kind="matte"); bx(YEL, (2.6, .5, 5.3), (CX, 28.8, D + 3.1), r=.3, fn=dr, kind="candy", dens=1.3); add(RED, torus(.45, .1, 12, 5), (CX - .7, 28.45, D + 2.6), kind="candy", dens=.6)
        for s in (-1, 1): add(C(214, 66, 60), torus(1.0, .34, 18, 7), (CX + s * 3.4, 28.7, D + 1.65), kind="candy", fn=lambda k: k.over(CREAM, (((np.arctan2(k.L[:, 2], k.L[:, 0]) / PI2 + .25) % 1) < .32) * 1.0)); lantern((CX + s * 2.6, 28.1, D + 6.4), .8, .3)
        # шлюпки
        for s in (-1, 1):
            x, y = CX + s * 13.6, 36.0
            def bt(k): z = k.L[:, 2]; k.over(CREAM, sm(.55, .62, z)); k.over(C(52, 118, 170), line(z - .35, .22)); k.shadow(line((z * 2.2) % 1 - .5, .1) * .5)
            add(ORANGE, loft([[(a * w, u, z * (.6 + .4 * w / 1.7) + (.35 if abs(u) > 4 else 0)) for a, z in ((-1, 1.1), (-.92, .1), (-.5, -.9), (0, -1.2), (.5, -.9), (.92, .1), (1, 1.1), (.6, 1.9), (0, 2.2), (-.6, 1.9))] for u, w in ((-4.9, .2), (-3.9, 1.0), (-1.8, 1.65), (0, 1.75), (1.8, 1.65), (3.9, 1.0), (4.9, .2))]), (x, y, D + 4.6), kind="candy", fn=bt); quilt(x - .9, x + .9, y - 3.2, y + 3.2, D + 6.55, .6, 3, None, 1.2, .1)
            for u in (-2.9, 2.9): lath(CREAM, [(CX + s * 11.4, y + u, D + .3), (CX + s * 11.7, y + u, D + 5.8), (CX + s * 12.5, y + u, D + 8.6), (x, y + u, D + 8.9)], .26, 7, 3, iron_fn, "matte"); rope((x, y + u, D + 8.8), (x, y + u, D + 5.8), .1)
        # труба
        def fn(k): z = k.L[:, 2]; k.over(C(196, 62, 58), line(z - 5.4, 2.0)); k.over(CREAM, line(z - 5.4, 2.6) * (1 - line(z - 5.4, 2.0))); k.over(DARK, sm(8.3, 8.5, z)); k.shadow(sm(.1, .6, fbm(k.P, .5, 3)) * .3)
        add(YEL, lathe([(0, 0), (3.1, 0), (3.1, .6), (2.8, .9), (2.7, 8.4), (3.0, 8.6), (3.0, 9.4), (2.3, 9.4), (2.2, 8.4), (0, 8.4)], 18), (CX, 43.0, D + 8.7), (-.07, 0, 0), (1, 1.15, 1), "candy", fn); [rod((CX + e, 43.6, D + 16.5), (CX + e, 44.0, D + 19.0), .5, IRON, 9) for e in (-1.0, 1.0)]
        # мачта с радаром и маяком
        rod((CX, 33, D + 15), (CX, 33, D + 32.0), .42, CREAM, 9, lambda k: k.over(C(196, 62, 58), (np.floor(k.L[:, 2] / 3.4) % 2 == 0) * 1.0)); rod((CX - 4.4, 33, D + 25.8), (CX + 4.4, 33, D + 25.8), .2, CREAM, 6); [rope((CX + s * 4.3, 33, D + 25.8), (CX + s * 8.8, 38.5, D + 15.4), .07) for s in (-1, 1)]; rod((CX, 33, D + 22), (CX, 30.6, D + 22), .18, CREAM, 6); bx(CREAM, (5.4, .7, .9), (CX, 30.6, D + 23.0), (0, 0, .35), .2, lambda k: k.over(C(196, 62, 58), line(np.abs(k.L[:, 0]) - 2.0, .5)), "candy"); add(IRON, lathe([(0, 0), (.6, 0), (.5, .7), (0, .7)], 9), (CX, 30.6, D + 22.0), kind="matte", dens=.6)
        for s in (-1, 1): G(ball(.55, 10, 7), (CX + s * 4.0, 33, D + 25.1)); add(IRON, lathe([(.7, 0), (.3, .4), (0, .4)], 9), (CX + s * 4.0, 33, D + 25.45), kind="matte", dens=.5)
        G(ball(1.0, 12, 8), (CX, 33, D + 33.2), tag="Beacon"); add(IRON, lathe([(0, 0), (1.1, 0), (1.15, .3), (.9, .4), (0, .4)], 10), (CX, 33, D + 31.9), kind="matte", fn=iron_fn, dens=.6)
        for i in range(4):
            y0 = 33; bm = [(CX + .3 + i * 0, y0, D + 30.6 - i * .0)]
        fl = bmesh.new(); g = []
        for i in range(8): x = .4 + i * .55; o_ = math.sin(x * 1.7) * .3; g.append([fl.verts.new((x, o_ + e, z)) for z, e in ((1.1, .06), (-1.1, .06), (-1.1, -.06), (1.1, -.06))])
        for a, b in zip(g, g[1:]): [fl.faces.new((a[j], b[j], b[(j + 1) % 4], a[(j + 1) % 4])) for j in range(4)]
        fl.faces.new(g[0]); fl.faces.new(g[-1]); bmesh.ops.recalc_face_normals(fl, faces=fl.faces); add(C(52, 118, 170), fl, (CX, 33, D + 29.6), kind="felt", fn=lambda k: (lambda r_, a: (k.over(CREAM, sm(.06, 0, np.abs(((a / (PI / 3)) % 1) - .5) * r_ - .1) * (r_ < .8)), k.over(CREAM, sm(.95, 1.0, np.abs(k.L[:, 2])))))(np.hypot(k.L[:, 0] - 2.2, k.L[:, 2]), np.arctan2(k.L[:, 2], k.L[:, 0] - 2.2)))
        solid(CX, 36, D + 4.2, 23, 14.5, 8.2); solid(CX, 34.6, D + 11.8, 18.4, 9.4, 6)
def topless(secs):
    bm = loft(secs); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -.5], context='FACES'); return bm
def ShipIce():
    item("ShipIce", 2048, note="Ледокол: лёд, трюм в разломе, логово"); old_solids("Icebreaker"); q = random.Random(41)
    # поле льдин
    xs = [40, 47.5, 56, 64, 72, 80.5, 88]; n = 15; J = {}
    for i in range(len(xs)):
        for k in range(n + 1): ed = i in (0, len(xs) - 1); J[i, k] = V((xs[i] + (q.uniform(-1.8, 1.8) if not ed else q.uniform(-.9, 1.4) * (1 if i else 1)), -75 + 150 * k / n + (q.uniform(-2.4, 2.4) if 0 < k < n else q.uniform(-1, 1)), 0))
    def fl(k):
        k.over(ICED, sm(1.0, .2, k.P[:, 2]) * .7); e, h, h2 = vor(k.P * [1, 1, 0] + [0, 0, .4], 5.5, 7); k.over(C(120, 186, 234), (h > .6) * .3); k.over(C(198, 236, 252), (h < .3) * .4); k.over(WHITE, sm(.15, .04, e) * .7 * (k.N[:, 2] > .5)); n_ = fbm(k.P, .16, 4) + .25 * fbm(k.P, .7, 6); u = sm(.0, .2, n_) * (k.N[:, 2] > .5); k.over(SNOWB, u); k.over(SNOWC, u * sm(.08, .3, n_)); s_ = np.sin(k.P[:, 0] * .8 + k.P[:, 1] * .5 + 2 * noise(k.P, .2, 3)); k.over(WHITE, sm(.9, .98, s_) * .3 * (k.N[:, 2] > .5))
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in ((40.6, -74.6, .62), (87.4, -74.6, .62), (87.4, 74.6, .62), (40.6, 74.6, .62), (40.6, -74.6, -.4), (87.4, -74.6, -.4), (87.4, 74.6, -.4), (40.6, 74.6, -.4))]; [bm.faces.new([vs[i] for i in f]) for f in ((0, 1, 2, 3), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0))]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(DEEP * 1.1, bm, kind="candy0", fn=lambda k: k.over(ICED, sm(-.2, .5, fbm(k.P, .3, 4)) * .6), dens=.18)
    for i in range(len(xs) - 1):
        for k in range(n):
            c4 = [J[i, k], J[i + 1, k], J[i + 1, k + 1], J[i, k + 1]]; c = sum(c4, V()) / 4
            if abs(c.x - CX) < 8.5 and abs(c.y) > 16 and c.y > -50: continue
            z = 1.2 + q.uniform(-.12, .05); tx, ty = q.uniform(-.012, .012), q.uniform(-.01, .01); add(ICE1, topless([[V((p.x, p.y, 0)) + (c - p).normalized() * g + V((0, 0, h + (p.x - c.x) * tx + (p.y - c.y) * ty)) for p in c4] for h, g in ((.3, .15), (z - .22, .15), (z, .5))]), kind="candy0", fn=fl, dens=.55)
    # торосы вдоль бортов
    for i in range(30):
        s = -1 if i % 2 else 1; y = -60 + 122 * (i // 2 + q.uniform(.1, .9)) / 15; w = beam(max(-62, y)) + q.uniform(2.0, 3.6); x = CX + s * w
        if (s < 0 and abs(y) < 16) or abs(y) < 10 or x < 44.5: continue
        r, h = q.uniform(1.8, 3.0), q.uniform(2.2, 4.4); (slabice(r, q.uniform(.9, 1.4), h, (x, y, h * .45 + .6), (0, s * q.uniform(.25, .7), PI2 + q.uniform(-.5, .5)), 200 + i, .45) if i % 3 else ice((r, r * .9, h * .8), (x, y, h * .4 + .6), (q.uniform(-.2, .2), s * .3, i), 220 + i, 15, .45)); solid(x, y, h * .4 + 1.0, r * 1.5, r * 1.5, h * .9)
    for i in range(6): a = PI + PI * (i + .5) / 6; slabice(q.uniform(1.8, 2.6), 1.1, q.uniform(2.4, 3.8), (CX + math.cos(a) * 7.5, -59 + math.sin(a) * 5, 1.9), (.1, q.uniform(-.5, .5), a), 260 + i, .4)
    for x, y, a, b, h, s in ((46.5, -40, 4.2, 8, 1.4, 1), (46, 42, 3.8, 9, 1.5, 2), (84, 24, 3.8, 10, 1.7, 3), (84, -34, 4, 11, 1.9, 4), (82.5, 56, 4, 6, 1.4, 5), (50, 64, 6, 5, 1.4, 6)): drift((x, y, 1.0), a, b, h, s, 16, 5, -.8, .15)
    # внутри разлома: упавшая палуба навесом, контейнер, бочки, катушка
    MD = Tm((66, 0, 7.2), (0, R(27), R(7)))
    with fr(M=MD):
        for i in range(6): a, b = -5.5 + q.uniform(-1.5, .4), 5.2 + q.uniform(-.9, 1.1); bx(WOODL if i % 2 else DECK, (b - a, 1.95, .4), ((a + b) / 2, -4.95 + i * 1.98, 0), fn=seq(boards(9, 0, 1), top_snow(1.05, .5)), dens=.9)
        for x in (-3.6, 0, 3.8): bar((x, -6.2, -.5), (x, 6.2, -.5), .5, .6, C(178, 84, 72), iron_fn, kind="matte")
        quilt(-4.4, 3.2, -4.6, 3.8, .2, 1.0, 3, None, 1.7, .5); icicles(-4, 4, 6.0, -.3, 6, 4)
    for a, b in (((69.5, -4.6, 1), (68.4, -4.2, 6.2)), ((70.4, 4.4, 1), (69.4, 4.6, 5.8))): rod(a, b, .42, C(178, 84, 72), 8)
    with fr((72.5, -1.2, 1.15), (0, 0, 1.35)):
        def ct(k): sd = np.abs(k.NL[:, 2]) < .5; u = np.where(np.abs(k.NL[:, 0]) > .5, k.L[:, 1], k.L[:, 0]); t_ = (u / .72) % 1; k.shadow(sd * sm(.5, .2, np.abs(t_ - .5) * 2) * .6); k.glow(sd * line(t_ - .82, .14) * .6); k.over(CREAM, sd * line(k.L[:, 2] - .4, .8) * (np.abs(u) < 1.3) * .0); fr__ = np.maximum(np.abs(u) - np.where(np.abs(k.NL[:, 0]) > .5, 1.55, 3.05), np.abs(k.L[:, 2]) - 1.65) > 0; k.over(shade(k.col), sd * fr__ * .8); rusty(C(196, 108, 74), .12)(k); top_snow(.7)(k)
        bx(C(60, 138, 150), (6.7, 3.6, 3.9), (0, 0, 1.95), r=.1, fn=ct, kind="matte", dens=1.2); snowflake((0, 1.86, 2.1), 1.1, CREAM, .1); snowflake((0, -1.86, 2.1), 1.1, CREAM, .1); [bx(DARK, (.14, .14, 3.2), (-3.42, y, 1.95), kind="matte", dens=.5) for y in (-.5, .5)]; quilt(-3.2, 3.2, -1.65, 1.65, 3.9, .7, 4, None, 1.3, .1)
    barrel((61.6, -4.6, 1.15), 1.0, C(222, 74, 62)); barrel((62.2, -2.2, 1.15), 1.0, YEL); barrel((76.6, 4.6, 1.15), 1.0, TEAL); barrel((77.8, 2.4, 1.15), 1.0, C(222, 74, 62)); barrel((62.9, 2.6, 2.15), 1.0, C(196, 108, 74), .5)
    for s in (-1, 1): add(WOODL, lathe([(0, -.14), (1.6, -.14), (1.6, .14), (0, .14)], 16), (67.2, 4.6 + s * .95, 2.7), (PI2, 0, 0), kind="wood", fn=lambda k: (boards(.6, 0, 1, joint=0)(k), k.over(WOODD, sm(1.35, 1.42, np.hypot(k.L[:, 0], k.L[:, 1])))))
    add(DARK, lathe([(1.0, -.85), (1.18, -.6), (1.18, .6), (1.0, .85)], 14), (67.2, 4.6, 2.7), (PI2, 0, 0), kind="matte", fn=lambda k: k.glow(line((k.L[:, 2] * 5) % 1 - .5, .3) * .6)); add(ROPE, torus(1.0, .32, 16, 7), (58.9, 4.6, 1.5), (PI2, 0, 0), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 1.4 + k.W[:, 1] * 2) % 1 - .5, .25) * .5)); lantern((60.2, 3.0, 2.0), .9)
    # логово волков: сугроб с ледяным сводом
    wx, wy = 58.0, -70.0; f = V((-1, -.19, 0)).normalized(); sd = V((-f.y, f.x, 0)); drift((wx - .6, wy + .2, .2), 9.6, 8.4, 8.4, 3, 22, 9, -1.0, .05); o = V((wx, wy, .9)) + f * 7.4; arch = [(-3.1, 0), (-3.0, 1.8), (-2.2, 3.5), (0, 4.4), (2.2, 3.5), (3.0, 1.8), (3.1, 0)]
    add(SNOWC, loft([[o + f * u + sd * (a * k) + V((0, 0, b * k)) for a, b in arch] + [o + f * u + sd * (a * k2) + V((0, 0, b * k2)) for a, b in arch[::-1]] for u, k, k2 in ((-5.0, 1.35, .8), (.0, 1.42, .82), (1.9, 1.25, .84), (2.3, 1.0, .9))]), kind="cream0", fn=lambda k: (snow(k), k.over(ICED, sm(.1, -.5, k.N[:, 2]) * .4)), dens=.8)
    hole = bmesh.new(); A_ = [hole.verts.new(o + f * .9 + sd * (a * .9) + V((0, 0, b * .9))) for a, b in arch]; hole.faces.new(A_); bmesh.ops.triangulate(hole, faces=hole.faces); bmesh.ops.recalc_face_normals(hole, faces=hole.faces)
    if sum(x.normal.dot(f) for x in hole.faces) < 0: bmesh.ops.reverse_faces(hole, faces=hole.faces)
    def dk(k):
        k.over(C(24, 30, 66), np.ones(len(k.P))); Q = k.P - np.array(o, np.float32); u, z = Q @ np.array(sd, np.float32), Q[:, 2]
        for c_, zz, r_ in ((-1.2, 1.5, .17), (.7, 1.1, .15), (1.5, 2.1, .13)): [k.over(C(255, 214, 96), sm(r_, r_ - .05, np.hypot(u - c_ - s * .32, (z - zz) * 1.5))) for s in (-1, 1)]
    add(C(24, 30, 66), hole, kind="matte0", fn=dk, dens=1.4)
    for i in range(7): x = -2.3 + i * .77; L = q.uniform(.7, 1.7); add(ICE1, lathe([(0, -L), (.08, -L * .5), (.22, .1), (0, .2)], 6), o + f * 2.0 + sd * x + V((0, 0, 4.0 * math.sqrt(max(.05, 1 - (x / 3.2) ** 2)))), kind="candy0", fn=lambda k: k.over(WHITE, sm(-.8, .1, k.L[:, 2]) * .6), dens=.6)
    for u, v_, a in ((4.4, -2.2, .3), (5.4, .6, 1.4), (4.0, 1.9, 2.4)):
        c = o + f * u + sd * v_ + V((0, 0, .55)); e = V((math.cos(a), math.sin(a), .06)); lath(BONE, [c - e, c, c + e], .16, 7, 2, lambda k: None, "cream"); [add(BONE, ball(.26, 8, 5), c + e * s + V((-e.y, e.x, 0)) * w, kind="cream", dens=.6) for s in (-1, 1) for w in (-.17, .17)]

ALL = {f.__name__: f for f in (StationHouse, StationHill, StationMast, Generator, FallsWallA, FallsWallB, FallsIce, FallsArch, VillageTents, VillageYard, VillageShop, VillagePen, ShipBow, ShipStern, ShipTower, ShipIce)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
