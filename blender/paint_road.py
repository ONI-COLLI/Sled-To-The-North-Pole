"""Рисованная дорога: рваные края над пропастью, обвалившийся мостик, обломки, верёвочный и деревянный мосты.
blender --background --factory-startup --python blender/paint_road.py -- Models/RoadPainted Модель,Модель   (или sh blender/volcano_all.sh blender/paint_road.py ПАПКА СНИМКИ Модель ...)
Край (Brink*): дорога со стороны +Y, пропасть со стороны -Y, верх на z = 0, к дороге край уходит под полотно — линии стыка нет.
Торцы x = ±12 одинаковые у всех краёв: их ставят рядом. Мостик (Span*) вдоль Y, верёвочный пролёт — 10 studs, деревянный — 20."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import volcanokit as vk
from volcanokit import *
SNOW, SNOWB, ICE, ICED, DEEP = C(240, 247, 255), C(206, 226, 246), C(150, 204, 240), C(84, 146, 210), C(44, 84, 158)
PLANK = [C(168, 116, 74), C(150, 100, 64), C(184, 132, 86), C(134, 90, 60)]; DARK = C(96, 64, 46); ROPE = C(214, 184, 132)
def sh2(c): return c * .5 + C(40, 40, 110) * .2
def shw(c): return c * .52 + C(70, 34, 26) * .2

# ---------------------------------------------------------------- рисунок
def snow_ice(k, top=.62):
    """сверху снег с наметами, на изломе слои льда"""
    z = k.P[:, 2]; n = fbm(k.P, .22, 5); u = sm(top - .14, top + .06, k.N[:, 2] + .16 * fbm(k.P, .7, 3))
    lay = np.sin(z * 1.9 + 1.6 * noise(k.P, (.16, .16, .1), 4)); d = sm(-1, -13, z)
    k.over(ICED, d * .8); k.over(DEEP, sm(-7, -17, z) * .75); k.over(lite(ICE), sm(.35, .8, lay) * .45 * (1 - d * .6)); k.over(ICED, sm(-.45, -.9, lay) * .45)
    e, h, h2 = vor(k.P * [1, 1, .55], 3.4, 3); k.over(C(236, 250, 255), sm(.34, .1, e) * .38); k.over(sh2(ICED), sm(.09, .02, e) * .55); k.over(ICE, (h > .6) * .3); k.over(ICED, (h < .25) * .3)
    k.over(SNOWB, u); k.over(SNOW, u * sm(-.25, .35, n)); w = np.abs(np.sin(k.P[:, 0] * .9 + 2.2 * noise(k.P, .16, 8))); k.over(C(188, 214, 240), u * sm(.16, 0, w) * .5)
    return u
def rim_cracks(k, u, y0=3.4, col=C(92, 146, 206), hi=WHITE):
    """трещины вдоль края: чем ближе к обрыву, тем чаще"""
    Q = k.P + np.stack([noise(k.P, .35, s) for s in (5, 6, 7)], 1) * 1.3; e, h, _ = vor(Q * [.62, 1, 0], 2.7, 9); m = sm(y0, y0 - 4.5, k.P[:, 1])
    k.over(col, u * sm(.16, .05, e) * m * .8); k.over(hi, u * sm(.34, .2, e) * sm(.12, .2, e) * m * .6)

# ---------------------------------------------------------------- край дороги
def brink(name, seed, rock=False):
    item(name, 1024, note="Обвалившийся край дороги", nofloor=1); q = random.Random(seed); N = 30; X = [-12 + 24 * i / N for i in range(N + 1)]
    # глубина обвала: зубья разной длины, на торцах всегда 2.6
    knots = [2.6]; 
    while len(knots) < 9: v = q.uniform(.4, 6.2); knots += [v] if abs(v - knots[-1]) > 1.4 else []
    knots[-1] = 2.6
    def lip(i):
        t = i / N * 8; j = min(int(t), 7); u = t - j; u = u * u * (3 - 2 * u) if (j + seed) % 3 else min(1, u * 1.9); return knots[j] * (1 - u) + knots[j + 1] * u
    secs = []
    for i, x in enumerate(X):
        end = min(1, min(i, N - i) / 3); r = lambda a: q.uniform(-a, a) * end; L = lip(i) + r(.35); dx = r(.25)
        secs.append([(x, 7.5, -.5), (x, 4.6 + 1.5 * math.sin(x * PI / 6) * math.sin(x * PI / 12 + seed) * end + r(.15), -.1), (x, 2.4, .14 + r(.06)), (x, -L * .45, .2 + r(.1)), (x + dx, -L, .02 + r(.14)), (x + dx, -L - .12, -.75 + r(.2)),
                     (x, -L * .72 + r(.3), -2.0 + r(.3)), (x, -L * .3 - .5 + r(.6), -4.4 + r(.5)), (x, -.6 + r(1.0), -8.0 + r(.6)), (x, .6 + r(1.2), -13.0 + r(.8)), (x, 2.6, -17.0), (x, 7.5, -17.0)])
    if rock:
        def f(k):
            u = sm(.6, .8, k.N[:, 2] + .16 * fbm(k.P, .7, 3)); k.over(C(118, 110, 116), u); k.over(C(150, 140, 142), u * sm(0, .5, fbm(k.P, .3, 5)) * .7); rim_cracks(k, u, 3.4, C(60, 50, 66), C(158, 146, 148)); cracks(k, .13, 3.2, 4, (1 - u) * sm(-3, -8, k.P[:, 2])); k.over(C(206, 66, 36), (1 - u) * sm(-6, -16, k.P[:, 2]) * .5)
        put(BASALT, loft(secs), dt=1.7, ash=0, fn=f)
    else: add(ICE, loft(secs), kind="snow", fn=lambda k: rim_cracks(k, snow_ice(k)))
    for _ in range(4):                                                               # куски, которые вот-вот отвалятся
        i = q.randrange(4, N - 4); s = q.uniform(.7, 1.3); at = (X[i], -lip(i) - .1, -1.5 - q.random() * 2.4)
        if rock: put(BASALT2, chunk((s * 1.2, s, s * .8), seed * 9 + i, 14), at, (q.uniform(-.4, .4), q.uniform(-.4, .4), q.uniform(0, 3)), dt=.9, ash=.2)
        else: add(ICE, chunk((s * 1.2, s, s * .85), seed * 9 + i, 14), at, (q.uniform(-.4, .4), q.uniform(-.4, .4), q.uniform(0, 3)), kind="snow", fn=lambda k: snow_ice(k, .7))
    if not rock:
        for _ in range(7): i = q.randrange(3, N - 3); add(ICE, lathe([(0, -q.uniform(1.6, 3.6)), (.2, -1), (.42, 0), (0, .2)], 6), (X[i], -lip(i) * .93, -1.0), kind="snow", fn=lambda k: k.over(WHITE, sm(.2, .9, k.N[:, 0]) * .5))
def BrinkSnowA(): brink("BrinkSnowA", 3)
def BrinkSnowB(): brink("BrinkSnowB", 11)
def BrinkRockA(): brink("BrinkRockA", 5, True)
def BrinkRockB(): brink("BrinkRockB", 17, True)

# ---------------------------------------------------------------- обломки полотна: верх на z = 0
def slab(name, seed, rock=False):
    item(name, 512, note="Обломок дороги", nofloor=1); q = random.Random(seed); n = 14; R = [q.uniform(.78, 1.12) * (1 if j % 3 else .86) for j in range(n)]
    def ring(s, z, e=.0): return [(5.4 * s * R[j] * math.cos(2 * PI * j / n) + q.uniform(-e, e), 5.0 * s * R[j] * math.sin(2 * PI * j / n) + q.uniform(-e, e), z + q.uniform(-e, e) * .6) for j in range(n)]
    bm = loft([ring(.55, .12, .1), ring(.93, 0, .12), ring(1.0, -.45, .15), ring(.97, -1.5, .3), ring(.86, -2.5, .35), ring(.5, -3.3, .5)])
    if rock:
        def f(k): u = sm(.6, .8, k.N[:, 2]); k.over(C(124, 115, 120), u); rim_cracks(k, u, 99, C(60, 50, 66), C(158, 146, 148)); cracks(k, .1, 2.4, 4, (1 - u) * sm(-1, -2.4, k.P[:, 2]))
        put(BASALT, bm, dt=1.3, ash=0, fn=f)
    else: add(ICE, bm, kind="snow", fn=lambda k: rim_cracks(k, snow_ice(k), 99))
def RoadChunkA(): slab("RoadChunkA", 2)
def RoadChunkB(): slab("RoadChunkB", 8)
def RockChunk(): slab("RockChunk", 4, True)

# ---------------------------------------------------------------- снежный мостик: середина тонкая и узкая, концы расходятся и уходят под дорогу
def SpanSnow():
    item("SpanSnow", 1024, note="Обвалившийся снежный мостик", nofloor=1); q = random.Random(6); N = 34; S = []
    for i in range(N + 1):
        t = -1 + 2 * i / N; y = t * 22; a = abs(t); j = lambda e: q.uniform(-e, e); hw = [8.3 + 5.2 * a ** 3.2 + j(.55) - .7 * (i % 4 == s) for s in (1, 3)]; top = .16 - .62 * sm(.86, 1, a); b = -2.3 - 9.5 * a ** 2.3
        S.append([(-hw[0] * .62, y, top + .12 + j(.05)), (0, y, top + j(.03)), (hw[1] * .62, y, top + .12 + j(.05)), (hw[1], y + j(.3), top - .08 + j(.1)), (hw[1] + .2, y, top - .8 + j(.15)), (hw[1] * .8, y, (b - 1) * .55 + j(.3)), (hw[1] * .42, y, b + j(.35)),
                  (-hw[0] * .42, y, b + j(.35)), (-hw[0] * .8, y, (b - 1) * .55 + j(.3)), (-hw[0] - .2, y, top - .8 + j(.15)), (-hw[0], y + j(.3), top - .08 + j(.1))])
    def f(k):
        u = snow_ice(k); Q = k.P + np.stack([noise(k.P, .4, s) for s in (5, 6, 7)], 1) * 1.2; e, h, _ = vor(Q * [1, .8, 0], 3.6, 7); m = sm(4.2, 7.6, np.abs(k.P[:, 0])); k.over(C(92, 146, 206), u * sm(.17, .05, e) * m * .8)
        for s in (-1, 1): k.over(C(190, 214, 238), u * sm(.95, .35, np.abs(k.P[:, 0] - s * 2.3 - .3 * np.sin(k.P[:, 1] * .3))) * .6)    # след полозьев
    add(ICE, loft(S), kind="snow", fn=f)
    for i in range(13):
        s = -1 if i % 2 else 1; y = -13 + i * 2.15; add(ICE, lathe([(0, -q.uniform(1.8, 4.6)), (.24, -1.2), (.5, 0), (0, .3)], 7), (s * q.uniform(6.2, 7.9), y, -1.1), kind="snow", fn=lambda k: k.over(WHITE, sm(.2, .9, k.N[:, 0]) * .5))
    for i in range(8):
        s = -1 if i % 2 else 1; y = -17 + i * 4.9; r = q.uniform(.7, 1.25); add(ICE, chunk((r * 1.2, r, r * .8), 40 + i, 14), (s * (8.2 + 5 * abs(y / 22) ** 3), y, -.35), (0, 0, q.uniform(0, 3)), kind="snow", fn=lambda k: snow_ice(k, .6))

# ---------------------------------------------------------------- дерево
def wood(k, axis, col=None):
    q = k.L * 1.0; f = np.full(3, 3.4); f[axis] = .28; n = noise(q + k.P[:, [1, 0, 2]] * .13, f, 3); k.over(shw(k.col), sm(.12, .6, n) * .5); k.over(lite(k.col), sm(-.15, -.7, n) * .4)
    r = np.abs(np.sin(q[:, (axis + 1) % 2] * 5 + 2 * noise(q, f * .6, 6))); k.over(shw(k.col), sm(.14, .0, r) * .35)
def frost(k, a=.7, lo=.35): u = sm(.6, .85, k.N[:, 2]) * sm(lo, lo + .2, fbm(k.P, .5, 9) + .12); k.over(SNOWB, u * a); k.over(SNOW, u * a * sm(lo + .1, lo + .4, fbm(k.P, .5, 9) + .12))
def plank(c, w, l, h, at, rot=(0, 0, 0), nails=()):
    """доска поперёк дороги: длина l по X"""
    def f(k):
        wood(k, 0); frost(k, .75, .3)
        for x in nails:
            d = np.hypot(k.L[:, 0] - x, k.L[:, 1]); k.over(C(60, 58, 74), sm(.2, .15, d) * (k.N[:, 2] > .5)); k.over(C(190, 196, 214), sm(.1, .05, np.hypot(k.L[:, 0] - x + .05, k.L[:, 1] - .05)) * (k.N[:, 2] > .5))
        k.over(C(214, 170, 120), sm(.8, .95, np.abs(k.N[:, 0])) * .6)
    bm = rbox(l, w, h, .07); q = random.Random(int(at[1] * 97 + at[0] * 13) & 1023)
    for v in bm.verts: v.co.x += (q.uniform(-.28, .28) if v.co.y > 0 else q.uniform(-.28, .28)) * (1 if v.co.x > 0 else -1); v.co.z += q.uniform(-.02, .02)
    add(c, bm, at, rot, kind="wood", fn=f)
def rope(pts, r, n=7, sub=3): add(ROPE, tube(pts, r, n, sub), kind="rope", fn=lambda k: (k.over(shw(ROPE), sm(.35, 0, np.abs(np.sin(k.W[:, 0] / r * 1.0 + k.W[:, 1] * 2 * PI))) * .7), k.over(SNOW, sm(.55, .9, k.N[:, 2]) * sm(.1, .4, noise(k.P, .8, 4)) * .8)))
def log(a, b, r, c=DARK, n=10, snow=.8):
    a, b = Vector(a), Vector(b); d = b - a; L = d.length
    add(c, lathe([(r * .9, -L / 2), (r, -L / 2 + .15), (r * .96, L / 2 - .15), (r * .86, L / 2), (0, L / 2)], n), (a + b) / 2, tuple(d.to_track_quat('Z', 'Y').to_euler()), kind="wood", fn=lambda k: (wood(k, 2), frost(k, snow, .2), k.over(C(206, 160, 110), sm(.8, .95, np.abs(k.NL[:, 2])) * .7 * (k.N[:, 2] < .5))))
def knot(at, r, rot=(0, 0, 0)): add(ROPE, torus(r, r * .42, 9, 5), at, rot, kind="rope", fn=lambda k: k.over(shw(ROPE), sm(.4, 0, np.abs(np.sin(np.arctan2(k.L[:, 1], k.L[:, 0]) * 9))) * .5))

def RopeSpan():
    item("RopeSpan", 1024, note="Пролёт верёвочного моста, 10 studs", nofloor=1); q = random.Random(5); n = 7; p = 10 / n
    for i in range(n):
        y = -5 + (i + .5) * p; c = PLANK[(i * 3 + 1) % 4]
        if i == 4: plank(c, p * .84, 6.6, .42, (-3.3, y, -.24), (0, .015, .07), (-2.4,)); plank(PLANK[2], p * .84, 5.6, .42, (3.7, y + .05, -.25), (0, -.02, -.05), (1.9,)); continue
        plank(c, p * q.uniform(.82, .9), 13.4 + q.uniform(-.7, .6), .44, (q.uniform(-.2, .2), y, -.25), (0, 0, q.uniform(-.035, .035)), (-5.5, 5.5))
    for s in (-1, 1):
        rope([(s * 5.5, -5, -.62), (s * 5.5, 0, -.62), (s * 5.5, 5, -.62)], .24); rope([(s * 7.0, -5, 3.5), (s * 7.05, -2.5, 3.38), (s * 7.05, 2.5, 3.38), (s * 7.0, 5, 3.5)], .2); rope([(s * 6.95, -5, 1.9), (s * 7.0, 0, 1.8), (s * 6.95, 5, 1.9)], .12, 6)
        for y in (-3.6, 0, 3.6): rope([(s * 7.05, y, 3.4), (s * 7.1, y + .1, 1.8), (s * 6.5, y, -.3), (s * 5.6, y, -.62)], .1, 5, 2); knot((s * 7.04, y, 3.36), .3)
def RopePost():
    item("RopePost", 1024, note="Опоры верёвочного моста")
    for s in (-1, 1):
        log((s * 8.1, 0, -5), (s * 7.6, 0, 14.2), .82, DARK, 12); log((s * 8.3, 3.8, -3), (s * 7.75, .5, 5.6), .5, PLANK[3], 9)
        for z in (3.0, 3.55, 4.1, 12.4): add(ROPE, torus(.92, .24, 14, 6), (s * (7.86 - (z - 2) * .035), 0, z), (PI2, 0, 0), kind="rope", fn=lambda k: k.over(shw(ROPE), sm(.4, 0, np.abs(np.sin(np.arctan2(k.L[:, 1], k.L[:, 0]) * 9))) * .5))
        add(SNOW, ball(1.15, 14, 6, -.25), (s * 7.6, 0, 14.1), scale=(1, 1, .62), kind="snow", fn=lambda k: k.over(SNOWB, sm(.3, -.2, k.N[:, 2])))
        add(SNOW, ball(2.6, 18, 6, -.3), (s * 8.3, 1.2, -.4), scale=(1, 1.2, .5), kind="snow", fn=lambda k: k.over(SNOWB, sm(.4, -.1, k.N[:, 2]) * .8))
        rope([(s * 7.8, 0, 3.6), (s * 7.2, -2, 3.45), (s * 7.0, -4, 3.5)], .2)
    log((-9.4, 0, 12.8), (9.4, 0, 12.8), .48, PLANK[1], 10); rope([(-7.7, .1, 12.2), (0, .1, 11.0), (7.7, .1, 12.2)], .13, 6, 5)
def TimberSpan():
    item("TimberSpan", 2048, note="Деревянный мост, 20 studs, ширина 50", nofloor=1); q = random.Random(9); n = 11; p = 20 / n
    for i in range(n):
        y = -10 + (i + .5) * p; j = (-8.6, 7.4) if i % 2 else (-7.2, 9.0); e = [-25.3, j[0], j[1], 25.3]
        for a in range(3): l = e[a + 1] - e[a]; plank(PLANK[(i * 5 + a * 3) % 4], p * .92, l - .12, .7, ((e[a] + e[a + 1]) / 2, y, -.38 + q.uniform(-.03, .03)), (0, 0, q.uniform(-.006, .006)), (-l / 2 + .8, l / 2 - .8))
    for x in (-22, -8, 8, 22): log((x, -10, -1.5), (x, 10, -1.5), .85, DARK, 8, 0)
    for s in (-1, 1):
        log((s * 24.3, -10, .55), (s * 24.3, 10, .55), .62, PLANK[3], 10, 1.0)
        for y in (-5, 5): log((s * 25, y, -3), (s * 24.9, y, 4.2), .5, DARK, 9); add(SNOW, ball(.72, 10, 5, -.2), (s * 24.9, y, 4.2), scale=(1, 1, .6), kind="snow"); knot((s * 24.9, y, 3.2), .6, (PI2, 0, 0))
        rope([(s * 24.9, -10, 2.75), (s * 24.9, -5, 3.3), (s * 24.9, 0, 2.6), (s * 24.9, 5, 3.3), (s * 24.9, 10, 2.75)], .17, 6, 4)
    log((-26.5, 0, -3), (26.5, 0, -3), .95, DARK, 9, 0)
    for s in (-1, 1): log((s * 21, 0, -2.6), (s * 24.5, 0, -30), 1.05, DARK, 9, 0); log((s * 6, 0, -2.6), (s * 7.5, 0, -30), 1.05, DARK, 9, 0); log((s * 6.5, 0, -8), (s * 22.6, 0, -19), .6, PLANK[3], 8, 0)

ALL = {f.__name__: f for f in (BrinkSnowA, BrinkSnowB, BrinkRockA, BrinkRockB, RoadChunkA, RoadChunkB, RockChunk, SpanSnow, RopeSpan, RopePost, TimberSpan)}
# в наборе пол на z = 0 и темнее у земли; здесь на нуле верх дороги, поэтому пол убран, а низ не темнит
def nofloor(ao):
    def f(*a):
        o = bpy.data.objects.get("floor")
        if o: o.location.z = -900
        return ao(*a)
    return f
pk._ao = nofloor(pk._ao); vk._ao = nofloor(vk._ao); _paint = pk.paint
pk.paint = lambda k, part, H: np.clip((_paint(k, part, 1e9) - VIOLET * .056) / .877, 0, 1)
if __name__ == "__main__":
    A = sys.argv[sys.argv.index("--") + 1:]; want = A[1].split(",") if len(A) > 1 else list(ALL)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in want: ALL[n]()
    r = [n for n in want if "Rock" in n]; s = [n for n in want if n not in r]
    if r: vk.build(A[0], r)
    if s: pk.build(A[0], s)
