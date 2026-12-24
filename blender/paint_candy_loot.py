# Конфетная долина: добыча. Лепится в 10 раз крупнее (сундук в 5), fit переводит в игровой размер. -- Models/CandyLoot [Модель,...]
# Вперёд -Y (дуло GumBlaster), низ на z = 0. CandyChest / CandyChestOpen — вместо LootCrate / LootCrateOpen (4 x 3 x 2.6).
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_candy2 import *
F = .1
def chips(k): crumbs(k, .6); d, h = dots(k, 2.0, .2, 14, .1, .75); k.shadow(sm(.4, 0, d) * .35); k.over(CHOC, sm(.07, -.07, d))

def GingerMan():
    item("GingerMan", 512, fit=F, note="Пряничный человечек"); man((0, 0, .5), 3.7)
    add(BERRY, tube([(3.2 * math.cos(2 * PI * i / 10) * .62, 1.5 * math.sin(2 * PI * i / 10), 8.0) for i in range(11)], .62, 8, 3), fn=stripes([(CREAM, .35)], 1.6)); add(BERRY, tube([(1.0, -1.5, 7.9), (1.5, -1.8, 6.4), (1.4, -1.7, 4.8)], .6, 8, 4), fn=stripes([(CREAM, .35)], 1.6))
def Donut():
    item("Donut", 512, fit=F, note="Пончик")
    def glaze(k):
        a = np.arctan2(k.P[:, 1], k.P[:, 0]); crumbs(k, .6); d = k.P[:, 2] - (2.15 + .38 * np.sin(a * 9) + .22 * np.sin(a * 5 + 1)); k.shadow(sm(-.7, 0, d) * .5); k.over(HOT * .45 + PINK * .55, sm(-.07, .07, d)); k.glow(sm(.12, .3, d) * sm(.9, .45, d) * .6); sprinkles(k, 1.5, RAINBOW, .12, .3, .85, sm(.5, .9, d))
    add(DOUGH, torus(3.7, 2.15, 34, 16), (0, 0, 2.1), (PI2, 0, 0), kind="cream", fn=glaze)
def SweetCupcake():
    item("SweetCupcake", 512, fit=F, note="Кекс")
    add(SKY, lathe([(2.6, 0), (3.6, 4), (3.75, 4.1), (3.4, 4)], 40, lambda a, i: 1 + .04 * math.cos(a * 20 * 2 * PI)), kind="matte", fn=pleats(20, CREAM)); add(DOUGH, lathe([(3.4, 3.7), (3.9, 4.3), (3.7, 5), (0, 5.4)], 22), kind="cake", fn=crumbs)
    f = lambda k: sprinkles(k, 1.0, RAINBOW, .12, .28, .6)
    cream_rope(2.9, .8, 5.3, 8.9, 2.8, 1.3, .75, C(196, 158, 255), f); add(C(186, 146, 250), lathe([(2.7, 4.8), (2.2, 6.6), (1.1, 8.6), (0, 9.7)], 14), kind="cream"); lolly((0, 0, 8.4), 1.7, [HOT, CREAM, LEMON, CREAM], .34, 1.8, .15)
def CottonCandy():
    item("CottonCandy", 512, fit=F, note="Сахарная вата")
    add(CREAM, lathe([(0, 0), (.5, .1), (2.0, 8.2), (0, 8.3)], 20), fn=stripes([(HOT, .45)], 2.6, 1), kind="matte")
    def fluff(k):
        q = k.P; a = np.arctan2(q[:, 1], q[:, 0]); z = q[:, 2]; n = fbm(q, .5, 3); k.over(SKY, sm(10.6, 13.6, z + 1.6 * n) * .8); k.over(C(255, 214, 238), sm(.2, .7, fbm(q, .4, 9)) * .6); s = noise(np.stack([a * 5 + .8 * z, z * 1.8 - a * 1.5, n * 2], 1), (1.2, 3, 1), 5); k.glow(sm(.15, .7, s) * .55); k.shadow(sm(-.2, -.75, s) * .28)
    B = [((0, 0, 11), 3.9)] + [((2.6 * math.cos(a), 2.6 * math.sin(a), 9.6 + (i % 2) * 1.5), 2.2 + .3 * (i % 3)) for i, a in enumerate(np.arange(6) * PI / 3)] + [((1.2, 0, 14), 2.3), ((-1.1, .5, 14.4), 2.0), ((0, 0, 16), 1.4)]
    add(PINK, blobs(B, .34, 1100, 5), kind="fluff", fn=fluff)
def HotChoco():
    item("HotChoco", 512, fit=F, note="Горячий шоколад")
    def mug(k): a = np.arctan2(k.P[:, 1], k.P[:, 0]) / (2 * PI); z = k.P[:, 2]; d = z - (7.0 - 2.0 * drip(a, 11, 3)); k.shadow(sm(-.5, 0, d) * .45); k.over(CREAM, sm(-.06, .06, d)); d2, h = dots(k, 2.0, .17, 5, 0, .7); k.over(CREAM, sm(.05, -.05, d2) * sm(5, 4.6, z)); k.over(LEMON, sm(.32, .26, np.abs(z - .7)))
    add(BERRY, lathe([(0, 0), (2.9, 0), (3.3, .4), (3.4, 7.4), (3.2, 7.7), (2.9, 7.4), (2.8, 6.6)], 28), fn=mug); add(CHOC, lathe([(2.95, 6.6), (0, 6.7)], 24), kind="choc")
    add(BERRY, tube([(3.1, 0, 6.2), (5.0, 0, 6.1), (5.6, 0, 4.2), (4.8, 0, 2.3), (3.1, 0, 2.0)], .55, 10, 5))
    cream_rope(1.7, .5, 7.0, 8.9, 2.0, .95, .6, CREAM, lambda k: sprinkles(k, .9, [CHOC, HOT], .11, .25, .6))
    for x, y, a, c in ((-1.7, -1.5, .3, PINK), (1.6, -1.8, .9, WHITE), (-1.4, 1.7, .1, WHITE)): add(c, lathe([(.7, 0), (.8, .15), (.8, 1.1), (.65, 1.25), (0, 1.3)], 12), (x, y, 7.0), (.4, a, 0), kind="cream")
    cane([(1.0, .9, 5), (1.7, 1.3, 9), (2.3, 1.7, 12), (3.4, 2.3, 13.2), (4.4, 2.9, 12.4)], .42, 1.6, 9, 4)
def GumBomb():
    item("GumBomb", 512, fit=F, note="Жвачка-бомба")
    def f(k): z = k.L[:, 2] / 4.6; a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI); x = (a * 6 + 1.1 * z) % 2; k.over(CREAM, sm(.95, 1.05, x) * sm(2, 1.94, x)); k.over(BERRY, sm(.12, .07, np.abs(x - 1.5)))
    add(GRAPE, ball(4.6, 26, 15), (0, 0, 4.6), fn=f); add(LEMON, lathe([(1.7, 0), (1.8, .3), (1.6, 1.1), (1.2, 1.3), (0, 1.35)], 18), (0, 0, 8.7)); add(CHOC, tube([(0, 0, 9.8), (.2, 0, 11.2), (1.4, 0, 12.2), (2.6, 0, 11.8)], .32, 8, 5), fn=stripes([(HOT, .4)], 1.0))
    add(LEMON, lathe([(0, -1.2), (.45, -.45), (1.0, 0), (.45, .45), (0, 1.2)], 10, lambda a, i: 1 + .35 * math.cos(a * 5 * 2 * PI)), (3.0, 0, 11.7), kind="matte", fn=lambda k: k.over(ORANGE, sm(.3, .9, np.hypot(k.L[:, 0], k.L[:, 1]))))
def GumBlaster():
    item("GumBlaster", 512, fit=F, note="Жвачкомёт")
    cane([(0, -2.5, 4.6), (0, -7, 4.6), (0, -11.5, 4.6)], 1.25, 3.4, 14, 5)
    add(LEMON, lathe([(1.2, 0), (1.5, .3), (1.5, 1.4), (2.4, 2.9), (2.55, 3.2), (2.2, 3.2), (1.0, 1.4), (0, 1.3)], 22), (0, -10.4, 4.6), (PI2, 0, 0), fn=lambda k: k.over(CHOC, sm(1.3, 1.0, np.hypot(k.L[:, 0], k.L[:, 1])) * (k.L[:, 2] > 1.2)))
    def body(k): y, z = k.P[:, 1], k.P[:, 2]; k.over(CREAM, sm(.55, .48, np.abs(z - 4.7))); k.over(LEMON, sm(.42, .36, np.abs(((y + 40) % 1.8) - .9)) * sm(.32, .27, np.abs(z - 4.7)))
    add(HOT, rbox(3.2, 8.5, 4.0, .9, 2), (0, 1.0, 4.5), fn=body); add(HOT, rbox(2.2, 4.6, 2.2, .7, 2), (0, 6.6, 4.2)); add(LEMON, rbox(2.5, .9, 4.2, .4, 2), (0, 9.2, 3.8))
    add(CHOC, rbox(1.7, 2.4, 5.0, .6, 2), (0, 3.4, 1.2 + .4), (-.28, 0, 0), kind="choc", fn=lambda k: k.over(C(150, 88, 60), sm(.14, .08, np.abs((k.L[:, 2] / 1.0) % 1 - .5)) * (np.abs(k.L[:, 0]) > .6))); add(LEMON, torus(1.15, .25, 16, 7), (0, .7, 2.3), (0, 0, PI2)); add(BERRY, tube([(0, 1.1, 2.9), (0, .6, 2.3), (0, .8, 1.7)], .25, 7, 3))
    add(CHOC, rbox(1.6, 1.5, 3.0, .5, 2), (0, -5.4, 2.4), (.12, 0, 0), kind="choc")
    add(LEMON, lathe([(1.7, 0), (2.0, .3), (1.7, .9)], 20), (0, 1.0, 6.3)); add(GLASS, ball(2.9, 22, 13), (0, 1.0, 9.4), fn=gumballs(1.25, 10.8), dens=1.2); add(BERRY, lathe([(1.6, 0), (1.8, .2), (1.2, .8), (.4, 1.0), (.45, 1.4), (0, 1.6)], 18), (0, 1.0, 11.7))
def FizzBottle():
    item("FizzBottle", 512, fit=F, note="Шипучка-топливо")
    def f(k):
        a = np.arctan2(k.P[:, 1], k.P[:, 0]); z = k.P[:, 2]; d, h = dots(k, 1.3, .22, 5, 0, .8); k.over(C(170, 240, 255), sm(.05, -.05, d) * .7); k.over(GLASS, sm(10.3, 10.5, z)); k.over(CREAM, sm(.3, .2, np.abs(z - 10.2)))
        u = a * 3.0; k.over(BERRY, sm(2.0, 1.94, np.abs(z - 5.2))); k.over(CREAM, sm(.16, .1, np.abs(np.abs(z - 5.2) - 1.7)))
        for q in range(3):                                                   # молния на этикетке
            x = (a - (q * 2 * PI / 3 - PI2) + PI) % (2 * PI) - PI; x = x * 3; y = z - 5.2; k.over(LEMON, np.maximum(sm(.08, 0, np.abs(x - .25 - .45 * y) - .32 * (1.3 - y)) * (y > -.1) * (y < 1.25), sm(.08, 0, np.abs(x + .2 - .45 * y) - .32 * (1.3 + y)) * (y < .1) * (y > -1.25)))
    add(C(52, 190, 232), lathe([(0, 0), (2.6, 0), (3.0, .5), (3.0, 2.8), (2.75, 3.3), (2.75, 7.1), (3.0, 7.6), (2.9, 9), (1.9, 11.3), (1.2, 12.6), (1.15, 14)], 28), fn=f); add(LEMON, lathe([(1.45, 0), (1.5, .2), (1.45, 1.3), (1.2, 1.5), (0, 1.55)], 24, lambda a, i: 1 + .05 * math.cos(a * 14 * 2 * PI)), (0, 0, 13.6))
def StickyGum():
    item("StickyGum", 512, fit=F, note="Липкая жвачка")
    def wrap(k):
        x, y = k.L[:, 0], k.L[:, 1]; k.over(HOT, sm(.0, .1, y + 1.2 + .3 * np.sin(x * 3))); k.over(CREAM, sm(1.75, 1.68, np.hypot(x, (y - 1.6)))); 
        for a in (.6, -.6): u = x * math.cos(a) + (y - 1.6) * math.sin(a); v = -x * math.sin(a) + (y - 1.6) * math.cos(a); k.over(BERRY, sm(.3, .24, np.abs(v)) * sm(1.25, 1.2, np.abs(u)))
    add(SKY, rbox(5.4, 9, 2.2, .4, 2), (0, .5, 1.1), fn=wrap)
    for i, x in enumerate((-1.75, 0, 1.75)): add(PINK, rbox(1.5, 5, 1.2, .25, 2), (x, -5.0 - .7 * (i % 2), 1.2), kind="cream", fn=lambda k: k.shadow(sm(.12, .05, np.abs((k.L[:, 1] / .8) % 1 - .5)) * .3))
    add(C(255, 128, 180), blobs([((2.9, -5.6, .7), (2.2, 1.7, 1.0)), ((4.4, -4.2, .6), (1.4, 1.2, .8)), ((1.2, -7.4, .5), (1.4, 1.1, .7)), ((3.2, -5.4, 1.6), 1.0)], .25, 420, 5, 0))

def chest(open_):
    item("CandyChestOpen" if open_ else "CandyChest", 1024, fit=.2, note="Сундук долины" + (" открыт" if open_ else ""))
    w = ginger(8.6, 1.6, 1.8, 4)
    if open_:
        for y in (-6.7, 6.7): add(GINGER, rbox(19, 1.1, 8, .3), (0, y, 4.4), kind="cookie", fn=w)
        for x in (-9, 9): add(GINGER, rbox(1.1, 13, 8, .3), (x, 0, 4.4), kind="cookie", fn=w)
        add(CHOC, rbox(18, 13, 1, .1), (0, 0, 1), kind="choc"); q = random.Random(4)
        add(PINK, blobs([((x, y, 4), (3.2, 3, 2.4)) for x in (-6, -2, 2, 6) for y in (-3.4, 3.4)], .7, 500, 5, 2), kind="cream")
        for i in range(17): x, y = q.uniform(-7, 7), q.uniform(-4.6, 4.6); c = RAINBOW[i % 6]; (add(c, ball(1.35, 12, 7), (x, y, 6.6 + q.uniform(-.3, .8)), dens=.9) if i % 2 else gum((x, y, 5.6 + q.uniform(-.2, .7)), 1.4, 2.3, c, 12))
        lolly((-4.4, 1.5, 5), 2.6, [HOT, CREAM, SKY, CREAM], .32, 3.4, .25); cane([(4.6, 1.8, 4), (5.0, 1.8, 9), (5.8, 1.8, 11.4), (7.4, 1.8, 11.4), (8, 1.8, 9.8)], .62, 2.4, 10, 4)
    else: add(GINGER, rbox(19, 14.4, 8.4, .4), (0, 0, 4.4), kind="cookie", fn=w)
    add(COOKIE, rbox(20, 15.4, 1.3, .35), (0, 0, .6), kind="cookie", fn=lambda k: crumbs(k, .6))
    # крышка: полукруг вдоль X, петля сзади
    n = 14; half = [(7.5 * math.cos(PI * i / n), 4.6 * math.sin(PI * i / n)) for i in range(n + 1)]
    def lid(k):
        y, z = k.L[:, 0], k.L[:, 2]; x = k.L[:, 1]; crumbs(k, .7); d = z - (1.7 + .55 * np.sin(x * 1.9) + .3 * np.sin(x * 3.1 + 1)); m = 1.0 * (np.abs(k.NL[:, 1]) < .7); k.shadow(sm(-.6, 0, d) * .5 * m); k.over(HOT * .4 + PINK * .6, sm(-.07, .07, d) * m); k.glow(sm(.12, .3, d) * sm(.9, .45, d) * .6 * m); sprinkles(k, 1.9, RAINBOW, .11, .27, .8, sm(.5, .9, d) * m)
        r = np.hypot(y / 7.5, z / 4.6); k.over(CREAM, sm(.03, .0, np.abs(r - .72)) * (1 - m)); k.over(CHOC, sm(.06, 0, z) * (k.NL[:, 2] < -.8))
    a = -1.85 if open_ else 0; Rm = Matrix.Translation(Vector((0, 7.4, 8.6))) @ Matrix.Rotation(a, 4, 'X') @ Matrix.Translation(Vector((0, -7.4, 0)))
    def put(col, bm, rot=0, **kw):                                            # деталь крышки: сначала стоит закрыто, потом поворачивается у петли
        e = Rm @ Matrix.Rotation(rot, 4, 'Z'); add(col, bm, tuple(e.translation), tuple(e.to_euler()), **kw)
    put(GINGER, prism(half, 19.4, .25), PI2, kind="cookie", fn=lid)
    for x in (-6.2, 6.2): put(CREAM, tube([(x, 7.75 * math.cos(PI * i / 8), 4.85 * math.sin(PI * i / 8)) for i in range(9)], .62, 9, 3), fn=stripes([(RED, .4), (CREAM, .16), (HOT, .1)], 2.4)); cane([(x, -7.4, 8.4), (x, -7.5, 4), (x, -7.4, .6)], .62, 2.4, 9, 3)
    bm = lathe([(0, 0), (2.0, 0), (2.1, .4), (1.8, .8), (0, .95)], 22); bm.transform(Matrix.Translation(Vector((0, -7.4, .1))) @ Matrix.Rotation(PI2, 4, 'X')); put(LEMON, bm, fn=lambda k: (lambda h: k.over(BERRY, sm(1.02, .95, h)))(np.hypot(k.L[:, 0] / .95, ((k.L[:, 2] - .1) / .95) * 1.12 - .75 * np.sqrt(np.abs(k.L[:, 0] / .95)))))
    for x in (-9.4, 9.4):
        for y in (-7.0, 7.0): gum((x, y, 0), 1.35, 2.2, [MINT, SKY, LEMON, GRAPE][(x > 0) * 2 + (y > 0)], 12)
def CandyChest(): chest(False)
def CandyChestOpen(): chest(True)

ALL3 = dict(GingerMan=GingerMan, Donut=Donut, SweetCupcake=SweetCupcake, CottonCandy=CottonCandy, HotChoco=HotChoco, GumBomb=GumBomb, GumBlaster=GumBlaster, FizzBottle=FizzBottle, StickyGum=StickyGum, CandyChest=CandyChest, CandyChestOpen=CandyChestOpen)
if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; names = A[1].split(",") if len(A) > 1 else list(ALL3)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in names: ALL3[n]()
    build(A[0])
