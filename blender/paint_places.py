"""Рисованные постройки у дороги: заправка, изба, вышка, самолёт, пещера, лунка, груз с парашютом, хижина, грузовик, бочка с огнём, щит.
sh blender/roadside_all.sh blender/paint_places.py Models/PlacesPainted ПАПКА_ЛОГОВ Модель ...
Размеры, входы и точка опоры — как у прежних (place_models.py, stop_models.py): по ним расставлены добыча и огни в PlaceGen и TrackGen."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_clutter import *
import paint_clutter as pc
from paint_spawn import log_house, big_door, chimney, thermos, toolbox
YEL, DARK, STEEL, GLASS, GLASSL, MINT = C(250, 196, 70), C(58, 56, 84), C(186, 198, 220), C(62, 78, 128), C(146, 190, 228), C(120, 190, 176)
R = math.radians
def Tm(loc=(0, 0, 0), rot=(0, 0, 0)): return Matrix.Translation(V(loc)) @ Euler(rot).to_matrix().to_4x4()
def at(M, loc=(0, 0, 0), rot=(0, 0, 0)):
    """место и поворот куска внутри наклонённого целого"""
    q = M @ Tm(loc, rot); return tuple(q.translation), tuple(q.to_euler())
def quilt(x0, x1, y0, y1, z, h, seed=1, M=None, step=1.5, wave=.35):
    """пухлый снег на плоской крыше или капоте: края волнами, середина чуть неровная"""
    q = random.Random(seed); nx, ny = max(3, round((x1 - x0) / step)), max(3, round((y1 - y0) / step)); bm = bmesh.new(); g = []
    for i in range(nx + 1):
        r = []
        for j in range(ny + 1):
            x, y = x0 + (x1 - x0) * i / nx, y0 + (y1 - y0) * j / ny; e = i in (0, nx) or j in (0, ny); d = min(x - x0, x1 - x, y - y0, y1 - y)
            if e: k = wave * math.sin(x * .9 + y * 1.3 + seed) + q.uniform(-.1, .1); x += k * ((i == nx) - (i == 0)); y += k * ((j == ny) - (j == 0))
            r.append(bm.verts.new((x, y, h * (.3 if e else min(1, .62 + d / (h * 5)) + .16 * math.sin(x * .7 + seed) * math.cos(y * .8 + seed)))))
        g.append(r)
    for a, b in zip(g, g[1:]):
        for j in range(ny): bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    rim = [e for e in bm.edges if len(e.link_faces) == 1]; low = [v for v in bmesh.ops.extrude_edge_only(bm, edges=rim)["geom"] if isinstance(v, bmesh.types.BMVert)]
    for v in low: v.co.z = -.12
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); l, r = at(M or Matrix.Identity(4), (0, 0, z)); add(SNOWC, bm, l, r, kind="cream0", fn=snow, dens=.75)
ABC = {"G": [[(.95, .8), (.6, 1), (.2, .9), (0, .5), (.2, .1), (.6, 0), (.95, .15), (.95, .48), (.55, .48)]], "A": [[(0, 0), (.5, 1), (1, 0)], [(.22, .38), (.78, .38)]], "S": [[(.95, .85), (.5, 1), (.08, .8), (.2, .56), (.8, .44), (.92, .2), (.5, 0), (.05, .15)]]}
def letters(text, c, h, r, glow="", col=CREAM):
    """буквы из трубок в плоскости XZ; спереди читаются слева направо"""
    w = h * .72; x = c[0] - (len(text) * w * 1.32 - w * .32) / 2
    for ch in text:
        for s in ABC[ch]:
            for p, q in zip(s, s[1:]): bm = tube([(x + p[0] * w, c[1], c[2] + (p[1] - .5) * h), (x + q[0] * w, c[1], c[2] + (q[1] - .5) * h)], r, 6, 1); (G(bm, tag=glow) if glow is not None else add(col, bm, dens=.6))
        x += w * 1.32
def ring_sec(y, z, rx, rz, n=16, p=2.5):
    """сечение корпуса поперёк Y: скруглённый квадрат"""
    f = lambda t: math.copysign(abs(t) ** (2 / p), t); return [(rx * f(math.cos(2 * PI * (i + .5) / n)), y, z + rz * f(math.sin(2 * PI * (i + .5) / n))) for i in range(n)]
_flake = snowflake
def snowflake(c, r, col=CREAM, t=.2, rot=(0, 0, 0)):
    _flake(c, r, col, t, rot); add(col, lathe([(0, -t * .8), (r * .2, -t * .8), (r * .2, t * .8), (0, t * .8)], 6), c, (PI2, 0, 0), kind="candy", dens=.7)      # ступица закрывает место, где лучи пересекаются
def ski(x, y, col=RED):
    P = [(-.9, .05), (-.75, 1.2), (-.2, 4.6), (.0, 6.2), (-.15, 7.2), (-.55, 7.9), (-1.05, 8.3)]; w = (.3, .38, .36, .38, .36, .26, .08)
    add(col, loft([[(x - a, y + dy - .09, z), (x + a, y + dy - .09, z), (x + a, y + dy + .09, z + .03), (x - a, y + dy + .09, z + .03)] for (dy, z), a in zip(P, w)]), kind="candy", fn=lambda k: (k.over(CREAM, line(k.P[:, 2] - 3.2, .5)), k.over(YEL, line(k.P[:, 2] - 4.0, .2)), k.shadow(line(k.P[:, 0] - x, .07) * .45), frost(.5)(k)))
def band(u, w=.5): f = np.abs(u - np.floor(u) - .5); return sm(w / 2 + .02, w / 2 - .02, f)
def rake(rf, x, col=WOODD, w=.8, t=.38):
    """торцевая доска ската одним куском: на изломах нет щелей"""
    for e in (-1, 1): S = [[(x + q * t / 2, e * rf.half * v, rf.z(math.copysign(min(abs(x), rf.L / 2), x), v) + .12 + o * w / 2) for q, o in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for v in (1.03, .85, .65, .45, .25, .1, 0)]; add(col, loft(S), kind="wood", fn=lambda k: (k.shadow(sm(.1, .7, noise(k.L, (.6, .6, 2.4), 5)) * .4), k.glow(sm(.2, .8, noise(k.L, (.5, .5, 2.0), 9)) * .3)), dens=.8)
def pane(k, m, d=1.1, a=1.0):
    """нарисованное стекло: тёмно-синее, косые блики"""
    k.over(GLASS, m * a); k.over(GLASSL, m * sm(.35, .8, np.sin((k.L[:, 0] + k.L[:, 1] + k.L[:, 2]) * d)) * .65 * a)
def box2(u, v, cu, cv, hu, hv, r=.12): return sm(r * .5, -r * .5, np.maximum(np.abs(u - cu) - hu, np.abs(v - cv) - hv))
def shelfgoods(x0, x1, y, z, seed, n=6):
    q = random.Random(seed)
    for i in range(n):
        x = x0 + (x1 - x0) * (i + .5) / n; t = q.random(); c = q.choice((RED, BLUE, GREEN, YEL, ORANGE, MINT))
        if t < .55: can((x, y, z), 1.05, c)
        elif t < .8: bx(c, (.85, .7, 1.15), (x, y, z + .58), (0, 0, q.uniform(-.2, .2)), .06, lambda k: k.over(CREAM, line(k.L[:, 2] - .1, .4) * (np.abs(k.L[:, 0]) < .32)), "candy", .8)
        else: add(c, lathe([(0, 0), (.3, 0), (.34, .1), (.34, .8), (.14, 1.15), (.14, 1.4), (0, 1.42)], 8), (x, y, z), kind="candy", fn=lambda k: k.over(CREAM, line(k.L[:, 2] - .45, .32)), dens=.8)
def firewood(x0, y, z, n, rows, L, r=.45, step=.95):
    for j in range(rows):
        for i in range(n - j): x = x0 + i * step + j * step / 2; log((x, y - L / 2, z + r + j * step * .84), (x, y + L / 2, z + r + j * step * .84), r, WOODL * .94 if (i + j) % 3 else WOOD, 7, dens=.7)

# ---------------------------------------------------------------- заправка
def GasStation():
    item("GasStation", 2048, note="Заправка"); W, Dp, H, oy, z0 = 18.0, 13.0, 10.0, 7.5, .4; fy = oy - Dp / 2 + .4
    def ground(k):
        for u in (k.P[:, 0], k.P[:, 1]): k.over(C(96, 98, 130), line((u / 5 + 50) % 1 - .5, .025) * .8)
        k.shadow(sm(.05, .6, fbm(k.P, .22, 3)) * .3); e, h, h2 = vor(k.P * [1, 1, 0] + [0, 0, .3], 6.5, 3); k.over(C(92, 92, 124), sm(.07, .02, e) * (h > .55) * .7)
        for x, y, r in ((-3.4, -10.2, 1.5), (4.6, -2.6, 1.1), (7.5, -9.5, .8)): k.over(C(74, 70, 104), sm(.1, -.25, np.hypot(k.P[:, 0] - x, k.P[:, 1] - y) - r + .5 * fbm(k.P, 1.1, 5)) * .7)
        d = np.maximum(np.abs(k.P[:, 0]) - 11.5, np.maximum(-k.P[:, 1] - 12.0, k.P[:, 1] - 1.0)) / 3.4; q = d + .75 * fbm(k.P, .2, 7); k.over(SNOWB, sm(.05, .2, q)); k.over(SNOWC, sm(.22, .5, q))
        for s in (-1, 1): k.over(SNOWB, line(k.P[:, 1] + 6.2 - s * 4.6 + .3 * noise(k.P, .3, 2), .42) * sm(-.2, .2, noise(k.P, .5, 9)) * .6)
    bx(C(166, 170, 194), (34, 30, .55), (0, 0, .125), r=.12, fn=ground, kind="matte", dens=.62); solid(0, 0, .1, 34, 30, .6)
    # домик: светлые доски, красный пояс снизу
    def wall(ax):
        f = boards(1.25, ax, 2, .06); fr = frost(1.5, .7, out=True)
        def g(k): k.over(RED, sm(2.95, 2.9, k.P[:, 2])); k.over(C(128, 178, 190), line(k.P[:, 2] - 3.1, .22)); f(k); fr(k)
        return g
    CR = C(244, 226, 196); zc = z0 + H / 2; fx = wall(0)
    bx(CR, (W, .6, H), (0, oy + Dp / 2 - .3, zc), fn=fx, dens=.8); solid(0, oy + Dp / 2 - .4, zc, W, .8, H)
    for s in (-1, 1): bx(CR, (.6, Dp, H), (s * (W / 2 - .3), oy, zc), fn=wall(1), dens=.8); solid(s * (W / 2 - .4), oy, zc, .8, Dp, H)
    for x, w in ((-W / 2 + .7, 1.4), (0, 2.0), (W / 2 - 1.5, 3.0)): bx(CR, (w, .6, H), (x, fy, zc), fn=fx); solid(x, fy, zc, w, .8, H)
    bx(CR, (W - .6, .58, 2.3), (0, fy, z0 + H - 1.15), fn=fx); bx(CR, (6.7, .58, 2.65), (-4.4, fy, z0 + 1.3), fn=fx); solid(0, fy, z0 + H - 1.15, W, .8, 2.3); solid(-4.4, fy, z0 + 3.9, 6.8, .8, 7.8)
    [bx(CREAM, (.95, .95, H - .05), (s * (W / 2 - .3), y, zc), r=.1, fn=seq(boards(9, 2, 0, joint=0), frost(1.5, .7))) for s in (-1, 1) for y in (fy, oy + Dp / 2 - .3)]
    bx(WOODL, (W - 1, Dp - 1, .12), (0, oy, z0 + .02), r=.02, fn=boards(1.5, 1, 0), dens=.6)
    # витрина: рама, товар на подоконнике; дверь открыта
    for x in (-7.6, -4.4, -1.2): bx(GREEN, (.42, .8, 4.5), (x, fy - .02, 5.35), r=.07, fn=boards(9, 2, 0, joint=0))
    for z in (3.15, 7.55): bx(GREEN, (6.9, .85, .42), (-4.4, fy - .02, z), r=.07, fn=boards(9, 0, 2, joint=0))
    slab(GREEN, (6.4, .3, .22), (-4.4, fy, 6.2)); bx(WOODL, (6.3, 1.3, .22), (-4.4, fy + .85, 3.2), r=.05, fn=boards(9, 0, 1, joint=0)); shelfgoods(-7.2, -1.6, fy + .95, 3.32, 4, 6); ledge(-7.6, -1.2, fy - .3, 3.34, .7, .3, seed=2)
    bm = loft([[(x, fy - .3, 8.75), (x, fy - 2.7, 7.75), (x, fy - 2.7, 7.35), (x, fy - .3, 8.35)] for x in [-8.2 + i * .95 for i in range(9)]]); add(CREAM, bm, kind="matte", fn=lambda k: (k.over(RED, (((k.L[:, 0] + 8.2) / .95).astype(int) % 2 == 0) * 1.0), snowtop(.93, 1.0)(k)))
    for x in (1.15, 6.0): bx(GREEN, (.45, .95, 7.7), (x, fy, z0 + 3.85), r=.07, fn=boards(9, 2, 0, joint=0))
    bx(GREEN, (5.3, .95, .45), (3.58, fy, 8.25), r=.07, fn=boards(9, 0, 2, joint=0)); a = R(-108); hc = V((5.9, fy - .4, z0)); ca, sa = math.cos(a), math.sin(a); D_ = lambda u, z, o=0: tuple(hc + V((ca * u - sa * o, sa * u + ca * o, z)))
    def door(k): boards(1.1, 2, 0, .05, 0)(k); m = box2(k.L[:, 0], k.L[:, 2], 0, 1.5, 1.25, 1.35); k.over(WOODL, box2(k.L[:, 0], k.L[:, 2], 0, 1.5, 1.5, 1.6)); pane(k, m); k.over(GOLD, sm(.24, .18, np.hypot(k.L[:, 0] - 1.6, k.L[:, 2] + .5)))
    bx(GREEN, (4.3, .32, 7.4), D_(2.2, 3.75), (0, 0, a), fn=door, dens=1.2); solid(*D_(2.2, 3.75), 4.3, .4, 7.4, (0, 0, a))
    lantern((3.58, fy - 1.0, 9.15), .7, .1); bar((3.58, fy, 10.0), (3.58, fy - 1.3, 10.0), .2, .2, IRON, iron_fn, kind="matte")
    # крыша домика
    bx(RED, (W + 2, Dp + 2, 1.0), (0, oy, z0 + H + .5), r=.14, fn=lambda k: (k.over(CREAM, line(k.L[:, 2] + .02, .3) * (np.abs(k.NL[:, 2]) < .5)), k.shadow(sm(.1, .6, fbm(k.P, .6, 2)) * .3), k.over(WOOD, (k.NL[:, 2] < -.5) * 1.0)), kind="matte", dens=.7); solid(0, oy, z0 + H + .5, W + 2, Dp + 2, 1)
    quilt(-W / 2 - .8, W / 2 + .8, oy - Dp / 2 - .8, oy + Dp / 2 + .8, z0 + H + 1, 1.0, 4, step=2.0); icicles(-9.6, 9.6, oy - Dp / 2 - .85, z0 + H + .1, 11, 3); bx(STONE, (1.8, 1.8, 3.2), (6.4, oy + 3.6, 12.6), fn=seq(stone_fn(.95, .7), snowtop(.7))); puff((6.4, oy + 3.6, 14.1), 1.2, .7)
    # внутри: прилавок с кассой, полки
    bx(RED, (5.5, 1.7, 3.3), (-4.6, oy + .4, z0 + 1.65), fn=lambda k: (boards(.92, 2, 0, .05, 0)(k), k.over(CREAM, line(k.L[:, 2] - 1.2, .3)))); solid(-4.6, oy + .4, 2.2, 5.6, 1.9, 3.7); bx(WOODL, (5.9, 2.2, .3), (-4.6, oy + .4, 3.9), r=.07, fn=boards(.75, 0, 1, joint=0))
    bx(MINT, (1.5, 1.2, .7), (-6.3, oy + .5, 4.4), r=.12, kind="candy", fn=lambda k: k.over(CREAM, box2((k.L[:, 0] / .3) % 1, (k.L[:, 1] / .3) % 1, .5, .5, .3, .3, .2) * (k.NL[:, 2] > .5))); bx(MINT, (1.4, .4, .8), (-6.3, oy + .9, 5.0), (.25, 0, 0), .1, lambda k: k.over(DARK, box2(k.L[:, 0], k.L[:, 2], 0, .1, .55, .2) * (np.abs(k.NL[:, 1]) > .5)), "candy")
    for i in range(3): add((RED, YEL, GREEN)[i], ball(.27, 8, 5), (-2.6 + .32 * (i - 1), oy + .3 + .2 * (i % 2), 4.3), kind="candy", dens=.6)
    for j in range(4): bx(WOODL, (8, 1.4, .24), (3.6, oy + Dp / 2 - 1.5, 1.6 + j * 1.9), r=.05, fn=boards(.7, 0, 1, joint=0), dens=.8)
    for x in (-.4, 3.6, 7.6): bx(WOODD, (.28, 1.4, 7.7), (x, oy + Dp / 2 - 1.5, 4.25), r=.05, dens=.6)
    solid(3.6, oy + Dp / 2 - 1.5, 3.88, 8.3, 1.5, 7.08)  # верх — верхняя полка: на неё ложится товар
    for j, sd in ((0, 5), (1, 8), (2, 12)): shelfgoods(-.1, 3.3, oy + Dp / 2 - 1.6, 1.73 + j * 1.9, sd, 4); shelfgoods(4.0, 7.3, oy + Dp / 2 - 1.6, 1.73 + j * 1.9, sd + 20, 3) if j != 1 else crate((5.6, oy + Dp / 2 - 1.6, 3.63), (2.2, 1.1, 1.1), 0, ORANGE)
    # навес
    cy, ch = -6.2, 13.0; stripe = lambda k: (k.over(RED, band((k.P[:, 2] + (k.L[:, 0] + k.L[:, 1]) * .7) / 2.4) * sm(5.25, 5.15, k.P[:, 2])), k.over(C(110, 176, 190), line(k.P[:, 2] - 5.3, .3)), k.shadow(sm(.1, .6, fbm(k.P, .8, 4)) * .3), frost(1.0)(k))
    for s in (-1, 1):
        bx(CREAM, (1.0, 1.0, ch), (s * 10, cy, z0 + ch / 2), r=.16, fn=stripe, kind="matte"); solid(s * 10, cy, z0 + ch / 2, 1, 1, ch); bx(STONE, (2, 2, .7), (s * 10, cy, .7), r=.15, fn=seq(stone_fn(1, .7), snowtop(.7)), kind="matte"); solid(s * 10, cy, .7, 2, 2, .8)
        for e in (-1, 1): bar((s * 10 - s * .3, cy + e * .1, z0 + ch - 2.4), (s * 7.8, cy + e * .1, z0 + ch), .4, .3, RED)
    def fascia(k): sd = np.abs(k.NL[:, 2]) < .5; k.over(CREAM, sd * line(k.L[:, 2], .62)); u = np.where(np.abs(k.NL[:, 0]) > .5, k.L[:, 1], k.L[:, 0]); k.over(C(110, 176, 190), sd * line(k.L[:, 2], .3) * (((u / 1.6) % 1) < .55)); k.shadow(sm(.1, .6, fbm(k.P, .5, 2)) * .25); un = k.NL[:, 2] < -.5; k.over(CREAM * .92, un * 1.0); k.over(C(150, 150, 176), un * line((k.L[:, 1] / 1.5 + 20) % 1 - .5, .08) * .8)
    bx(RED, (27, 12, 1.7), (0, cy, z0 + ch + .85), r=.2, fn=fascia, kind="matte", dens=.85); solid(0, cy, z0 + ch + .85, 27, 12, 1.7); quilt(-13.0, 13.0, cy - 5.5, cy + 5.5, z0 + ch + 1.7, 1.1, 8, step=2.0); icicles(-13, 13, cy - 5.8, z0 + ch + .1, 14, 5, lo=.5, hi=1.7)
    for s in (-1, 1): bx(IRON, (5.4, 1.6, .22), (s * 5, cy, z0 + ch - .1), r=.05, fn=iron_fn, kind="matte", dens=.7); G(rbox(5, 1.2, .2, .04), (s * 5, cy, z0 + ch - .24))
    # вывеска GAS на навесе
    bx(RED, (10.4, .55, 3.7), (0, cy - 4.5, 18.0), r=.24, fn=lambda k: (k.over(CREAM, (np.maximum(np.abs(k.L[:, 0]) - 4.85, np.abs(k.L[:, 2]) - 1.5) > 0) * (np.maximum(np.abs(k.L[:, 0]) - 5.05, np.abs(k.L[:, 2]) - 1.7) < 0)), k.shadow(sm(.1, .6, fbm(k.P, .6, 2)) * .3)), kind="candy"); [log((s * 4.2, cy - 4.4, 14.8), (s * 4.2, cy - 4.4, 17), .25, IRON, 7, iron_fn, kind="matte") for s in (-1, 1)]
    letters("GAS", (0, cy - 4.95, 18.0), 2.2, .19); ledge(-5.1, 5.1, cy - 4.5, 19.8, 1.0, .6, seed=9)
    # островок и колонки
    hz = lambda k: (k.over(YEL, (np.abs(k.NL[:, 2]) < .5) * 1.0), k.over(DARK, (np.abs(k.NL[:, 2]) < .5) * band((k.L[:, 0] + k.L[:, 1] + k.L[:, 2]) / 1.7)), snowtop(.93, .6)(k), k.shadow(sm(.1, .6, fbm(k.P, .8, 3)) * .25))
    bx(STONE, (13, 3.4, .75), (0, cy, .65), r=.12, fn=hz, kind="matte"); solid(0, cy, .7, 13, 3.4, .7)
    def pump(k):
        f = np.abs(k.NL[:, 1]) > .5; x, z = k.L[:, 0], k.L[:, 2]; k.over(CREAM, f * box2(x, z, 0, .9, .95, 1.15)); k.over(DARK, f * box2(x, z, 0, 1.45, .72, .36)); k.over(YEL, f * box2((x / .48 + .5) % 1, z, .5, 1.45, .3, .2, .1) * (np.abs(x) < .7)); d = np.hypot(x, z - .45); k.over(RED, f * sm(.36, .32, d)); k.over(CREAM, f * line(x * .5 - (z - .45), .08) * (d < .28)); k.over(CREAM, f * line(z + 1.1, .22)); k.shadow(sm(.15, .7, fbm(k.P, .8, 5)) * .25); frost(1.7, 1.0)(k)
    for s in (-1, 1):
        x = s * 3.8; bx(RED, (2.6, 1.8, 5.2), (x, cy, 3.6), r=.3, fn=pump, kind="candy", dens=1.4); solid(x, cy, 3.7, 2.6, 1.8, 5.6); add(CREAM, lathe([(0, 0), (1.15, 0), (1.05, .35), (.5, .5), (.5, .75), (0, .75)], 12), (x, cy, 6.15), kind="candy", dens=.8)
        G(lathe([(0, -.4), (.95, -.38), (1.08, -.2), (1.08, .2), (.95, .38), (0, .4)], 18), (x, cy, 7.8), (PI2, 0, 0)); add(RED, torus(1.1, .17, 20, 6), (x, cy, 7.8), kind="candy", fn=snowtop(.6), dens=.8); snowflake((x, cy - .42, 7.8), .7, RED, .1)
        lath(DARK, [(x + 1.3, cy, 4.4), (x + 2.2, cy - .2, 3.6), (x + 2.35, cy - .4, 1.8), (x + 1.8, cy - .7, 1.5), (x + 1.55, cy - .6, 3.0)], .14, 7, 4, lambda k: k.glow(sm(.6, 1, np.cos(k.W[:, 1] * 2 * PI)) * .3), "matte"); bx(STEEL, (.35, .95, .5), (x + 1.55, cy - .55, 3.4), (.3, 0, 0), .1, kind="candy"); bx(IRON, (.35, 1.1, .8), (x + 1.4, cy - .4, 4.2), kind="matte", fn=iron_fn, dens=.7)
    # знак на столбе
    sx, sy = -14.5, -12.0; log((sx, sy, .2), (sx, sy, 17.6), .48, CREAM, 10, lambda k: (k.over(RED, band((k.P[:, 2] + k.W[:, 1] * 3) / 3)), frost(1.4)(k)), kind="matte"); solid(sx, sy, 9, 1, 1, 18); bx(STONE, (2.6, 2.6, .9), (sx, sy, .6), r=.2, fn=seq(stone_fn(1, .7), snowtop(.6)), kind="matte")
    bx(RED, (7.4, .95, 5.2), (sx, sy, 19.3), r=.5, fn=lambda k: (k.over(CREAM, sm(.04, -.04, np.maximum(np.abs(k.L[:, 0]) - 3.1, np.abs(k.L[:, 2]) - 2.0) + .3 * sm(1.6, 2.4, np.minimum(np.abs(k.L[:, 0]) - .9, np.abs(k.L[:, 2]) + .2)))), k.shadow(sm(.1, .6, fbm(k.P, .6, 2)) * .25)), kind="candy", dens=1.2); [snowflake((sx, sy + e * .5, 19.3), 1.75, BLUE, .16) for e in (-1, 1)]; ledge(sx - 3.5, sx + 3.5, sy, 21.85, 1.3, .75, seed=6)
    # бочки, шины, ящик со льдом, снег
    for (x, y, c) in ((11.4, 2.6, BLUE), (13.7, 3.5, ORANGE), (12.2, 5.6, GREEN)): barrel((x, y, z0), 1.12, c, snow=True)
    solid(12.4, 3.8, 2.0, 4.6, 4.8, 3.4)
    for i in range(3): tire((-12.1 + .2 * (i % 2), 2.2 - .15 * i, .95 + i * 1.12), 1.7, .58, (PI2, 0, i * .7), 2 if i < 2 else .6)
    solid(-12.1, 2.1, 2.2, 3.1, 3.1, 3.5); puff((-12.0, 2.0, 3.6), 1.15, .5)
    bx(C(92, 158, 204), (2.7, 1.7, 3.2), (7.7, fy - 1.3, z0 + 1.6), r=.16, fn=lambda k: (k.over(CREAM, line(k.L[:, 2] - 1.0, .7)), k.shadow(line(k.L[:, 2] - .5, .06) * .8), frost(1.1)(k)), kind="candy"); snowflake((7.7, fy - 2.2, 1.75), .72, CREAM, .1); quilt(6.4, 9.0, fy - 2.1, fy - .5, z0 + 3.2, .45, 3, step=.8, wave=.1); solid(7.7, fy - 1.3, 2, 2.7, 1.7, 3.4)
    for x, y, rx, ry, h, sd in ((-13.6, 11.5, 3.8, 4.6, 2.3, 1), (13.4, 11.8, 3.8, 4.2, 1.9, 2), (14.6, -11.2, 3.0, 3.4, 1.5, 3), (-5, -13.6, 5.2, 1.9, .9, 4), (-13.8, -8.6, 2.8, 2.3, 1.0, 5)): drift((x, y, .2), rx, ry, h, sd, 16, 5, -.7, .2)

# ---------------------------------------------------------------- изба охотника
def HunterHut():
    item("HunterHut", 2048, note="Изба охотника"); W, Dp, rows, st, r = 22.0, 18.0, 9, 1.08, .6; fy = -Dp / 2; z0 = .95; out = frost(1.5, .7, out=True); LF = seq(round_fn(), out)
    def L_(a, b, q=1.0, d=.8): log(a, b, r, WOOD * q, 8, LF, d)
    bx(WOODL, (W - .4, Dp - .4, .5), (0, 0, .25), r=.05, fn=boards(1.3, 1, 0), dens=.7); solid(0, 0, .2, W, Dp, .6); bx(STONE, (W + 1.0, Dp + 1.0, .5), (0, 0, 0), fn=seq(stone_fn(1.6, .8), snowtop(.6)), dens=.4)
    for i in range(rows):
        z = z0 + i * st; q = (1, .94, 1.04)[i % 3]; L_((-W / 2 - .9, Dp / 2, z), (W / 2 + .9, Dp / 2, z), q)
        if i < 7: L_((-W / 2 - .9, fy, z), (-2.9, fy, z), q); L_((2.9, fy, z), (W / 2 + .9, fy, z), q)
        else: L_((-W / 2 - .9, fy, z), (W / 2 + .9, fy, z), q)
        for s in (-1, 1):
            y = z + st / 2
            if 2 <= i <= 4: L_((s * W / 2, fy - .9, y), (s * W / 2, -2.2, y), q); L_((s * W / 2, 2.2, y), (s * W / 2, Dp / 2 + .9, y), q)
            else: L_((s * W / 2, fy - .9, y), (s * W / 2, Dp / 2 + .9, y), q)
    top = z0 + 8.5 * st; H = top + .3; solid(0, Dp / 2, H / 2, W + 1, 1.2, H); solid(0, fy, 8.9, 6, 1.2, 2.4)
    for s in (-1, 1): solid(s * W / 2, 0, H / 2, 1.2, Dp + 1, H); solid(s * (W / 2 + 2.9) / 2, fy, H / 2, W / 2 - 2.9, 1.2, H); log((s * W / 2, fy - .9, .5), (s * W / 2, Dp / 2 + .9, .5), .5, WOODD, 8, LF, .5); window((s * W / 2, 0, z0 + 3.5 * st), 3.7, 2.7, s * PI2, CREAM, both=True)
    for s in (-1, 1): log((s * 2.85, fy, .3), (s * 2.85, fy, 8.2), .5, WOODL, 9, round_fn()); [bx(BLUE, (.3, 1.5, 3.4), (s * (W / 2 + .68), e * 2.95, z0 + 3.5 * st), fn=lambda k: (boards(.7, 2, 1, .05, 0)(k), k.over(CREAM, line(np.abs(k.L[:, 1]) + np.abs(k.L[:, 2]) * .8 - .4, .13)))) for e in (-1, 1)]
    log((-3.9, fy - .1, 8.15), (3.9, fy - .1, 8.15), .5, WOODL, 9); ledge(-3.7, 3.7, fy - .3, 8.6, .9, .4, seed=4)
    a = R(-72); hc = V((3.1, fy - .7, .5)); ca, sa = math.cos(a), math.sin(a)
    def dr(k): boards(.98, 2, 0, .05, 0)(k); k.over(IRON, np.maximum(line(k.L[:, 2] - 2.3, .3), line(k.L[:, 2] + 2.3, .3)) * (k.L[:, 0] < 1.7)); k.over(CREAM, sm(.08, 0, np.abs(k.L[:, 0]) + np.abs(k.L[:, 2] - .3) - .9)); k.over(RED, sm(.08, 0, np.abs(k.L[:, 0]) + np.abs(k.L[:, 2] - .3) - .6))
    bx(RED, (5.0, .4, 7.2), hc + V((ca * 2.5, sa * 2.5, 3.65)), (0, 0, a), fn=dr, dens=1.2); solid(*(hc + V((ca * 2.5, sa * 2.5, 3.65))), 5, .5, 7.2, (0, 0, a)); [add(GOLD, ball(.24, 8, 5), hc + V((ca * 4.5 + sa * e * .32, sa * 4.5 - ca * e * .32, 3.4)), kind="candy", dens=.6) for e in (-1, 1)]
    # крыша
    rf = Roof(W + 3.6, Dp / 2 + 1.6, top - .35, 16.9, .16, .4); rf.tiles(C(74, 128, 138), .5, 8, 5); rf.snow(.5, .62, 1.15, 5, 24); an = math.atan2(6.9, 10.4)
    for s in (-1, 1):
        rf.end(s * W / 2, Dp / 2 + .1, WOODL, .6, top - .25, boards(1.25, 2, 1, joint=0), .9); rake(rf, s * (W / 2 + 1.85), WOODD, .85, .4); bx(CREAM, (.3, 1.9, 1.9), (s * (W / 2 + .35), 0, 12.9), r=.08, fn=lambda k: (k.over(WARM, box2(k.L[:, 1], k.L[:, 2], 0, 0, .62, .62)), k.over(CREAM, np.minimum(np.abs(k.L[:, 1]), np.abs(k.L[:, 2])) < .09)))
        solid(0, s * 5.3, 13.4, W + 3.6, 12.6, .7, (-s * an, 0, 0)); solid(s * W / 2, 0, 12.2, .8, 10, 4.2)
    icicles(-12, 12, -Dp / 2 - 1.55, top - .3, 13, 6); chimney(6.6, 4.6, 12.4, 18.6, 2.2)
    # крыльцо, рога над дверью, фонарь, лыжи, поленница, шкура на раме
    bx(WOODL, (7.4, 3.2, .4), (0, fy - 2.2, .22), fn=boards(1.05, 0, 1)); solid(0, fy - 2.2, .2, 7.4, 3.2, .45); lantern((-4.2, fy - 2.5, 6.0), .95, .0); bar((-4.2, fy - .3, 7.5), (-4.2, fy - 2.8, 7.5), .26, .26); bar((-4.2, fy - .5, 6.1), (-4.2, fy - 2.0, 7.4), .2, .2)
    def horns(c, k, f):
        add(WOODD, lathe([(0, 0), (.85, 0), (.8, .25), (0, .3)], 10), c, (PI2, 0, 0) if f > 0 else (-PI2, 0, 0), k, "wood", dens=.8)
        for s in (-1, 1):
            q = lambda x, y, z: (c[0] + s * x * k, c[1] - f * y * k, c[2] + z * k)
            for P, w in (([(.2, .3, .2), (1.2, .7, .5), (2.0, .8, 1.3), (2.1, .7, 2.2)], .17), ([(1.2, .7, .5), (1.25, .95, 1.5)], .12), ([(1.9, .8, 1.1), (2.8, .95, 1.6)], .12)): lath(BONE, [q(*p) for p in P], lambda t, w=w: w * k * (1 - .55 * t), 6, 3, lambda k_: k_.over(C(176, 140, 116), sm(.35, .05, k_.W[:, 0] / max(1e-3, float(k_.W[:, 0].max()))) * .7), "cream")
    horns((.6, Dp / 2 - .55, 8.7), 1.0, 1)
    ski(-8.4, fy - 1.0); ski(-7.4, fy - .95)
    firewood(6.0, fy - 1.85, .05, 6, 4, 2.3); solid(8.4, fy - 1.85, 1.6, 5.6, 2.3, 3.2); ledge(5.6, 11.2, fy - 1.85, 3.2, 2.2, .7, seed=8); add(IRON, rbox(.16, 1.3, .8, .05), (5.4, fy - 2.2, 1.5), (0, .5, 0), kind="matte", fn=iron_fn)
    # внутри: печь, кровать, стол, табурет, полка с рельсом для ружья, рога, коврик
    fx, fv = 6.6, 5.6
    bx(IRON, (3.4, 2.8, 3.0), (fx, fv, 2.5), r=.25, fn=lambda k: (iron_fn(k), k.over(ORANGE, (k.NL[:, 1] < -.5) * sm(1.25, .5, np.maximum(np.abs(k.L[:, 0]) * .8, np.abs(k.L[:, 2] + .35))) * .45), k.over(STEEL, (k.NL[:, 1] < -.5) * line(np.maximum(np.abs(k.L[:, 0]) - 1.0, np.abs(k.L[:, 2] + .35) - .7), .09) * .8)), kind="matte"); solid(fx, fv, 2.2, 3.4, 2.8, 3.6)
    bx(IRON * 1.15, (3.8, 3.2, .3), (fx, fv, 4.1), r=.08, fn=iron_fn, kind="matte"); [log((fx + sx * 1.3, fv + sy, .4), (fx + sx * 1.3, fv + sy, 1.1), .2, IRON, 6, iron_fn, .6, "matte") for sx in (-1, 1) for sy in (-1, 1)]; G(rbox(1.7, .2, 1.1, .04), (fx, fv - 1.38, 2.1), tag="Ember"); [slab(DARK, (.13, .16, 1.25), (fx - .6 + i * .4, fv - 1.52, 2.1), kind="matte") for i in range(4)]
    log((fx, 5.2, 4.2), (fx, 4.8, 13.5), .5, IRON, 10, lambda k: (iron_fn(k), k.over(STEEL, line((k.P[:, 2] / 2.6) % 1 - .5, .06))), kind="matte"); add(RED, lathe([(0, 0), (.62, 0), (.68, .3), (.45, .75), (.2, .85), (0, 1.0)], 12), (fx - 1.0, fv - .7, 4.25), kind="candy", fn=lambda k: k.over(CREAM, sm(.03, -.03, dots(k, .5, .1, 2, 0, .4)[0]))); lath(RED, [(fx - 1.5, fv - .9, 4.6), (fx - 2.0, fv - 1.1, 5.1)], .11, 6, 1, None, "candy"); add(IRON, torus(.42, .06, 10, 4, 0, .5), (fx - 1.0, fv - .7, 4.9), kind="matte", dens=.5)
    bx(WOOD, (5, 8.6, .7), (-7.6, 3.4, 1.5), fn=boards(1.0, 1, 2, joint=0)); solid(-7.6, 3.4, 1.4, 5, 8.6, 2.2); [log((-7.6 + sx * 2.3, 3.4 + sy * 4.1, .3), (-7.6 + sx * 2.3, 3.4 + sy * 4.1, 3.6 if sy > 0 else 2.8), .32, WOODL, 8) for sx in (-1, 1) for sy in (-1, 1)]; bx(CREAM, (4.6, 8.0, .7), (-7.6, 3.4, 2.1), r=.28, kind="felt", fn=cloth()); bx(WOODL, (4.4, .3, 1.4), (-7.6, 7.45, 2.9), fn=boards(.7, 0, 2, joint=0))
    def patch(k): u, v = k.L[:, 0] / 1.15 + 20.5, k.L[:, 1] / 1.15 + 20.5; i, j = np.floor(u), np.floor(v); h = _hh(i * 3.7 + j * 9.1); k.over(pick([RED, CREAM, BLUE, GOLD, GREEN], h), np.ones(len(h))); m = np.minimum(np.minimum(u - i, 1 - u + i), np.minimum(v - j, 1 - v + j)); k.over(CREAM, line(m - .12, .035) * .9); k.shadow(sm(.06, .02, m) * .6); cloth()(k)
    bx(RED, (5.1, 5.6, .6), (-7.6, 1.9, 2.36), r=.28, fn=patch, kind="felt"); bx(C(240, 240, 250), (3.3, 1.7, .7), (-7.6, 6.3, 2.75), (.12, 0, 0), .3, cloth(), "felt")
    bx(WOODL, (5.4, 3.4, .35), (.6, 5.6, 3.12), fn=boards(.85, 0, 1, joint=0)); solid(.6, 5.6, 1.8, 5.4, 3.4, 3.0); [log((.6 + sx * 2.3, 5.6 + sy * 1.3, .4), (.6 + sx * 2.3, 5.6 + sy * 1.3, 3.0), .22, WOODD, 7) for sx in (-1, 1) for sy in (-1, 1)]; lantern((-1.2, 6.3, 3.95), .75); add(CREAM, lathe([(0, 0), (.28, 0), (.32, .6), (.26, .6), (0, .5)], 9), (2.3, 5.0, 3.3), kind="candy", fn=lambda k: k.over(BLUE, line(k.L[:, 2] - .3, .2)))
    add(WOODL, lathe([(0, 0), (.95, 0), (.95, .28), (0, .3)], 12), (.2, 2.4, 2.1), kind="wood", fn=lambda k: k.shadow(line((np.hypot(k.L[:, 0], k.L[:, 1]) * 3) % 1 - .5, .2) * .4)); [log((.2 + .75 * math.cos(q), 2.4 + .75 * math.sin(q), .45), (.2 + .5 * math.cos(q), 2.4 + .5 * math.sin(q), 2.15), .13, WOODD, 6) for q in (0, 2.1, 4.2)]
    solid(.6, Dp / 2 - 1.05, 5.12, 6, .9, .3)  # крючки: ружьё лежит на них, а не падает на пол
    for z in (5.0, 6.6): bar((-2.4, Dp / 2 - .75, z), (3.6, Dp / 2 - .75, z), .3, .3); [log((-1.4 + i * 2, Dp / 2 - .7, z + .1), (-1.4 + i * 2, Dp / 2 - 1.5, z + .3), .12, WOODL, 6) for i in range(3)]
    add(RED, lathe([(0, .1), (2.8, .1), (2.95, .02), (2.95, 0)], 24), (.4, -2.8, .5), kind="felt", fn=lambda k: (lambda q: (k.over(CREAM, line((q * 1.1) % 1 - .5, .22)), k.over(BLUE, line(q - 2.0, .3)), k.shadow(line((k.W[:, 1] * 60) % 1 - .5, .2) * .2)))(np.hypot(k.L[:, 0], k.L[:, 1])))
    for z in (6.2,): bx(WOODL, (4.4, 1.2, .22), (6.9, Dp / 2 - 1.2, z + 1.2), fn=boards(.6, 0, 1, joint=0)); shelfgoods(5.0, 8.8, Dp / 2 - 1.2, z + 1.32, 6, 4)
    for x, y, rx, ry, h, sd in ((-8.4, Dp / 2 + 2.0, 4.6, 1.8, 1.4, 1), (4.5, Dp / 2 + 1.9, 5.0, 1.6, 1.1, 5), (W / 2 + 2.0, 4.6, 1.7, 3.6, 1.2, 2), (-W / 2 - 1.9, -3.4, 1.6, 3.4, 1.1, 3), (-6.2, fy - 3.4, 2.6, 1.1, .6, 7)): drift((x, y, -.1), rx, ry, h, sd, 14, 5, -.8, .2)
def _hh(i): return (np.sin(i * 12.9 + 4.1) * 43758.5) % 1

# ---------------------------------------------------------------- вышка
def Watchtower():
    item("Watchtower", 2048, note="Вышка"); H, b, t = 26.0, 6.6, 4.8; leg = lambda sx, sy, z: V((sx * (b + (t - b) * z / H), sy * (b + (t - b) * z / H), z)); lo = seq(round_fn(), frost(1.3))
    for sx in (-1, 1):
        for sy in (-1, 1):
            log(leg(sx, sy, -.4), leg(sx, sy, H), .62, WOOD, 9, lo); p, q = leg(sx, sy, 0), leg(sx, sy, H); e = (q - p).to_track_quat('Z', 'Y').to_euler(); solid(*((p + q) / 2), 1.1, 1.1, H, tuple(e)); bx(STONE, (2.6, 2.6, .9), (sx * b, sy * b, .35), r=.25, fn=seq(stone_fn(1, .7), snowtop(.5)), kind="matte"); drift((sx * (b + .3), sy * (b + .2), -.1), 1.9, 1.7, .8, int(sx + sy * 2 + 5), 10, 3, -.6, .2)
    lv = [.8, 9.2, 17.6, 25.2]
    for k in range(3):
        for p, q in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            a, c = leg(*p, lv[k + 1]), leg(*q, lv[k + 1]); log(a, c, .36, WOODL, 8); d = (c - a); n = V((p[0] + q[0], p[1] + q[1], 0)); 
            if abs(d.x) > 1: ledge(min(a.x, c.x) + .8, max(a.x, c.x) - .8, a.y, a.z + .3, .6, .32, seed=k + 3)
            if p != (-1, -1) or q != (1, -1): bar(leg(*p, lv[k] + .6), leg(*q, lv[k + 1] - .6), .5, .3, WOODD); bar(leg(*q, lv[k] + .6), leg(*p, lv[k + 1] - .6), .5, .3, WOODD); m = (leg(*p, (lv[k] + lv[k + 1]) / 2) + leg(*q, (lv[k] + lv[k + 1]) / 2)) / 2; add(IRON, ball(.32, 8, 5), m, kind="matte", fn=iron_fn, dens=.5)
    for x in (-5.4, -1.8, 1.8, 5.4): bar((x, -6.9, H - .55), (x, 6.9, H - .55), .55, .5)
    bx(WOODL, (14, 14, .6), (0, 0, H), fn=seq(boards(1.4, 1, 0, joint=5), lambda k: k.over(SNOWC, sm(.05, .3, np.maximum(np.abs(k.P[:, 0]), np.abs(k.P[:, 1])) - 6.0 + .9 * fbm(k.P, .7, 4)) * (k.N[:, 2] > .5) * .95)), dens=.9); solid(0, 0, H, 14, 14, .6)
    icicles(-6.8, 6.8, -6.95, H - .28, 6, 3); icicles(-6.8, 6.8, 6.95, H - .28, 7, 4)
    for sx in (-1, 1):
        for sy in (-1, 1): log((sx * 6.4, sy * 6.4, H + .2), (sx * 6.4, sy * 6.4, H + 10.7), .42, WOOD, 9); solid(sx * 6.4, sy * 6.4, H + 5.4, .8, .8, 10.4); bar((sx * 6.4, sy * 6.4, H + 8.4), (sx * 4.4, sy * 6.4, H + 10.5), .35, .3); bar((sx * 6.4, sy * 6.4, H + 8.4), (sx * 6.4, sy * 4.4, H + 10.5), .3, .35)
    def rail(a, c, z):
        bar((*a, H + z), (*c, H + z), .5, .3, WOODL)
    for z in (1.9, 3.5): rail((-6.2, 6.4), (6.2, 6.4), z); [rail((s * 6.4, -6.2), (s * 6.4, 6.2), z) for s in (-1, 1)]; [rail((s * 1.9, -6.4), (s * 6.2, -6.4), z) for s in (-1, 1)]
    for s in (-1, 1): log((s * 1.9, -6.4, H + .2), (s * 1.9, -6.4, H + 3.9), .26, WOODL, 7); puff((s * 1.9, -6.4, H + 3.85), .36, .3, 8); solid(s * 6.4, 0, H + 2, .5, 12.8, 3.6); solid(s * 4.2, -6.4, H + 2, 4.6, .5, 3.6)
    solid(0, 6.4, H + 2, 12.8, .5, 3.6); ledge(-6.0, 6.0, 6.4, H + 3.74, .6, .34, seed=5); [ledge(-5.8, 5.8, 0, 0, .6, .34, PI2, 6 + s, (s * 6.4, 0, H + 3.74)) for s in (-1, 1)]
    # красное полотнище на перилах со снежинкой
    bx(RED, (5.2, .16, 3.2), (0, 6.75, H + 1.7), r=.05, fn=seq(cloth(), lambda k: k.over(GOLD, (np.maximum(np.abs(k.L[:, 0]) - 2.25, np.abs(k.L[:, 2]) - 1.25) > 0) * 1.0)), kind="felt"); snowflake((0, 6.9, H + 1.7), 1.0, CREAM, .1)
    # шатёр: черепица, снег сверху
    def tent(r0, r1, z0, z1, off, col, fn, kind, wav=0, n=4, dens=1.0, th=.45):
        bm = bmesh.new(); Wl = bm.loops.layers.float_vector.new("W"); N = 6; M = 6; q = random.Random(3)
        for s in range(4):
            a = s * PI2; g = []
            for i in range(N + 1):
                v = i / N; row = []
                for j in range(M + 1): u = 2 * j / M - 1; hw = r0 + (r1 - r0) * v; z = z0 + (z1 - z0) * (v ** 1.12); k = wav * math.sin(u * 5 + s * 2) * (1 - v) * (1 - u * u) if wav else 0; hw2 = hw - k; x, y = u * hw2, -hw2; row.append(((x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a), z + off * (1 if i else .35)), ((1 - v) * 9.6, u * hw + s * 40)))
                g.append(row)
            vs = [[bm.verts.new(p) for p, _ in row] for row in g]
            for i in range(N):
                for j in range(M):
                    ids = ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)); f = bm.faces.new([vs[x][y] for x, y in ids])
                    for l, (x, y) in zip(f.loops, ids): l[Wl] = (*g[x][y][1], 0)
        rm = bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.02); rim = [e for e in bm.edges if len(e.link_faces) == 1 and min(v.co.z for v in e.verts) < z0 + off + .5]; new = [v for v in bmesh.ops.extrude_edge_only(bm, edges=rim)["geom"] if isinstance(v, bmesh.types.BMVert)]
        for v in new: v.co.z -= th; v.co.x *= .985; v.co.y *= .985
        loop = [e for e in bm.edges if len(e.link_faces) == 1 and min(v.co.z for v in e.verts) < z0 + off]
        if kind == "matte":
            f = bmesh.ops.contextual_create(bm, geom=loop)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(col, bm, (0, 0, H), kind=kind, fn=fn, dens=dens)
    def tiles(k): shingles(1.3, 1.35)(k)
    tent(8.2, .35, 10.6, 15.6, 0, RED, tiles, "matte"); tent(6.4, .3, 11.7, 15.65, .75, SNOWC, snow, "cream0", .55, th=.85)
    icicles(-7.8, 7.8, -8.1, H + 10.35, 8, 6); log((0, 0, H + 15.2), (0, 0, H + 20.4), .17, IRON, 6, iron_fn, kind="matte"); add(GOLD, ball(.35, 10, 6), (0, 0, H + 20.35), kind="candy")
    bm = bmesh.new(); g = []
    for i in range(8): x = i * .5; y = math.sin(x * 2.0) * .28; g.append([bm.verts.new((x, y + e, z)) for z, e in ((1.0 - .04 * i, .05), (-1.0 + .04 * i, .05), (-1.0 + .04 * i, -.05), (1.0 - .04 * i, -.05))])
    for p, q in zip(g, g[1:]): [bm.faces.new((p[j], q[j], q[(j + 1) % 4], p[(j + 1) % 4])) for j in range(4)]
    bm.faces.new(g[0]); bm.faces.new(g[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(RED, bm, (.15, 0, H + 19.1), kind="felt", fn=lambda k: k.over(CREAM, line(k.L[:, 2], .5)))
    # лестница
    lx, y0, y1 = 1.35, -10.4, -7.2
    for s in (-1, 1): log((s * lx, y0, -.3), (s * lx, y1, H + 2.8), .25, WOODL, 7, lo)
    for i in range(20): u = (i + .7) / 20; log((-lx - .2, y0 + (y1 - y0) * u * .93, u * H), (lx + .2, y0 + (y1 - y0) * u * .93, u * H), .17, WOOD, 6, dens=.7)
    # подзорная труба, фонарь, лавка с одеялом
    for k in range(3): a = k * 2.1 + .5; log((2.6 + math.cos(a) * 1.1, 2.4 + math.sin(a) * 1.1, H + .3), (2.6, 2.4, H + 3.5), .13, WOODD, 6)
    e = (PI2 - .14, 0, 0); add(GOLD, lathe([(0, -1.0), (.34, -1.0), (.36, .9), (.46, .95), (.48, 2.6), (.56, 2.65), (.56, 2.85), (.44, 2.85), (.42, 2.7), (0, 2.7)], 14), (2.6, 2.7, H + 3.75), e, kind="candy", fn=lambda k: (k.over(RED, line(k.L[:, 2] - 1.8, .9) * .95), k.over(GLASSL, sm(2.68, 2.72, k.L[:, 2]) * (np.hypot(k.L[:, 0], k.L[:, 1]) < .43))), dens=1.2)
    lantern((0, 0, H + 7.6), 1.2, 1.4); bx(WOODL, (4.6, 1.5, .3), (-3.6, 5.2, H + 1.5), fn=boards(.75, 0, 1, joint=0)); [bx(WOODD, (.3, 1.2, 1.2), (x, 5.2, H + .85), dens=.6) for x in (-5.4, -1.8)]; bx(BLUE, (2.4, 1.65, .3), (-4.0, 5.2, H + 1.72), r=.1, fn=seq(cloth(), lambda k: k.over(CREAM, line((k.L[:, 0] / .8 + 10) % 1 - .5, .2))), kind="felt")

# ---------------------------------------------------------------- хижина на стоянке
def StopHut():
    item("StopHut", 2048, note="Хижина на стоянке"); W, Dp, H, z0 = 18.0, 15.0, 9.0, .6; zc = z0 + H / 2; fr = frost(1.9, .7, out=True); fy = -Dp / 2
    PL = C(150, 112, 96); f = lambda ax: seq(boards(1.15, 2, ax, .14, 0), fr)
    bx(WOODL * .92, (W, Dp, .6), (0, 0, .3), fn=boards(1.3, 1, 0), dens=.7); bx(STONE, (W + .7, Dp + .7, .6), (0, 0, .05), fn=seq(stone_fn(1.5, .8), snowtop(.6)), dens=.4)
    bx(PL, (W, .7, H), (0, Dp / 2 - .4, zc), fn=f(0), dens=.8)
    for s in (-1, 1): bx(PL, (.7, Dp, H), (s * (W / 2 - .4), 0, zc), fn=f(1), dens=.8); bx(PL, (6.1, .7, H), (s * 5.95, fy + .4, zc), fn=f(0))
    bx(PL, (6.2, .68, 2.5), (0, fy + .4, z0 + H - 1.25), fn=f(0))
    for z in (2.6, 7.4): [bar((s * (W / 2 - .95), fy + 1, z), (s * (W / 2 - .95), -fy - 1, z), .3, .5) for s in (-1, 1)]; bar((-W / 2 + 1, -fy - .95, z), (W / 2 - 1, -fy - .95, z), .5, .3)
    for sx in (-1, 1):
        for sy in (-1, 1): log((sx * W / 2, sy * Dp / 2, .1), (sx * W / 2, sy * Dp / 2, z0 + H + .3), .65, WOOD, 9, seq(round_fn(), frost(1.5)))
        log((sx * 3.0, fy + .25, .3), (sx * 3.0, fy + .25, z0 + 6.6), .42, WOODL, 9, seq(round_fn(), frost(1.3))); x = sx * (W / 2 + .02)
        bx(WOODD, (.3, 3.9, 3.2), (x, -1, 5.4), fn=lambda k: (boards(9, 2, 1, joint=0)(k), k.over(DARK, box2(k.L[:, 1], k.L[:, 2], 0, 0, 1.5, 1.15)))); [bx(WOODL, (.24, 4.5, .78), (x + sx * .26, -1, z), (q, 0, 0), .05, seq(boards(9, 1, 2, joint=0), lambda k: k.over(IRON * .7, sm(.12, .07, np.hypot(np.abs(k.L[:, 1]) - 1.85, k.L[:, 2]))), top_snow(.6))) for z, q in ((4.75, .16), (6.1, -.2))]
    log((-4.0, fy + .1, 7.35), (4.0, fy + .1, 7.35), .45, WOODL, 9); ledge(-3.7, 3.7, fy - .1, 7.75, .8, .4, seed=3)
    rf = Roof(W + 2.2, 8.75, 9.35, 14.0, .1, .45); rf.tiles(C(150, 74, 84), .45, 8, 5, seq(boards(1.5, 1, 0, .08, 7), lambda k: k.over(WOOD, (k.NL[:, 2] < -.05) * .5))); rf.snow(.45, .7, 1.05, 7, 22)
    for s in (-1, 1): rf.end(s * (W / 2 - .4), Dp / 2 - .05, PL, .6, z0 + H - .1, boards(1.15, 2, 1, .14, 0), .8); rake(rf, s * (W / 2 + 1.15), WOODD, .75, .35)
    icicles(-9.8, 9.8, -8.75, 9.4, 12, 5); lantern((0, fy - 1.3, 8.7), .95, 0); bar((0, fy + .3, 10.05), (0, fy - 1.7, 10.05), .28, .28)
    # внутри: полка с банками, скатка, верёвка, фонарь на балке, тряпичный половик
    bx(WOODL, (8.0, 1.5, .28), (0, Dp / 2 - 1.5, 5.6), fn=boards(.75, 0, 1, joint=0)); [bar((x, Dp / 2 - .8, 4.4), (x, Dp / 2 - 2.0, 5.5), .28, .22) for x in (-3.4, 0, 3.4)]; shelfgoods(-3.7, .4, Dp / 2 - 1.5, 5.75, 9, 5); add(BLUE, lathe([(0, 0), (.62, 0), (.7, .1), (.7, 2.3), (.62, 2.4), (0, 2.4)], 12), (1.1, Dp / 2 - 1.5, 6.4), (0, PI2, 0), kind="felt", fn=lambda k: (k.over(CREAM, np.maximum(line(k.L[:, 2] - .5, .2), line(k.L[:, 2] - 1.9, .2))), k.over(CREAM, (np.abs(k.NL[:, 2]) > .6) * line((np.hypot(k.L[:, 0], k.L[:, 1]) * 4) % 1 - .5, .22))))
    log((-W / 2 + .8, 0, 9.4), (W / 2 - .8, 0, 9.4), .4, WOODD, 8); lantern((2.4, 0, 7.4), .85, .8); add(ROPE, torus(.75, .22, 16, 7), (-W / 2 + 1.1, 3.6, 6.4), (0, 0, PI2), kind="matte", fn=lambda k: k.shadow(line((k.W[:, 0] * 2 + k.W[:, 1]) % 1 - .5, .22) * .45))
    bx(RED, (5.0, 7.4, .1), (0, -1.2, .63), (0, 0, .06), .03, seq(cloth(), lambda k: (k.over(CREAM, line((k.L[:, 1] / 1.3 + 20) % 1 - .5, .2)), k.over(BLUE, line((k.L[:, 1] / 1.3 + 20.5) % 1 - .5, .12)))), "felt")
    for x, y, rx, ry, h, sd in ((5.8, fy - 1.3, 2.9, 1.3, .7, 7), (-6.4, fy - 1.2, 2.4, 1.2, .8, 4), (-W / 2 - .7, 3.0, 1.2, 3.6, 1.2, 2), (W / 2 + .7, 2.0, 1.2, 4.2, 1.4, 5), (1, Dp / 2 + 1.0, 6.5, 1.3, 1.3, 9)): drift((x, y, -.1), rx, ry, h, sd, 14, 5, -.8, .1)

# ---------------------------------------------------------------- разбитый самолёт
def CrashedPlane():
    item("CrashedPlane", 2048, note="Разбитый самолёт"); M = Tm((0, 0, .35), (R(5), R(-7), 0)); zc = 3.4; CW = C(240, 234, 226)
    def on(col, bm, loc=(0, 0, 0), rot=(0, 0, 0), **k): l, r = at(M, loc, rot); add(col, bm, l, r, **k)
    def sol(loc, s, rot=(0, 0, 0)): l, r = at(M, loc, rot); solid(*l, *s, r)
    SC = [(-12.6, -.3, .75, .75), (-12.3, -.3, 1.5, 1.55), (-11.2, -.25, 2.15, 2.25), (-9.0, 0, 2.75, 2.95), (-6.5, .05, 3.2, 3.4), (-2, 0, 3.35, 3.55), (3, 0, 3.3, 3.5), (6.5, .25, 2.85, 3.0), (9.5, .55, 2.3, 2.4), (13, .95, 1.6, 1.7), (16, 1.25, 1.0, 1.1), (17.2, 1.35, .5, .6)]
    def hull(k):
        x, y, z = k.L.T; z = z - zc; sd = np.abs(k.NL[:, 0]) > .5
        k.over(RED, sm(-8.9, -9.0, y)); k.over(RED, sm(.12, .04, np.abs(z + .35 + .06 * np.maximum(y, 0)) - .5) * sd * (y > -8.9)); k.over(YEL, line(np.abs(z + .35 + .06 * np.maximum(y, 0)) - .72, .13) * sd * (y > -8.9)); k.over(RED, sm(.1, 0, np.abs(y - 6.2 - .4 * z) - .7) + sm(.1, 0, np.abs(y - 8.2 - .4 * z) - .35)); k.over(YEL, line(y + 8.8, .22))
        for a in (-6.6, -2.4, 1.6 + 9, 13.6, 4.4): k.over(C(150, 150, 180), line(y - a, .06) * .8); d = np.hypot(y - a - .28, (k.P[:, 2] / .55) % 1 * .55 - .27); k.over(C(150, 150, 180), sm(.09, .05, d) * .8)
        k.shadow(sm(.1, .6, fbm(k.P, .45, 3)) * .28); k.over(RUST, sm(.42, .6, fbm(k.P, .7, 11)) * .55 * (z < .8)); k.over(DARK, sm(.35, .6, fbm(k.P, .5, 21) + .16 * sm(-8, -11.5, y)) * .4 * (y < -6))
        for i in range(4):                                                                 # круглые окна по левому борту и за люком справа
            yy = -.2 + i * 2.1
            for s in (-1, 1):
                if s > 0 and yy < 4.4: continue
                d = np.hypot(y - yy, z - 1.0); m = sd * (np.sign(x) == s); k.over(STEEL * .9, m * sm(.86, .8, d)); k.over(C(120, 124, 160), m * line(d - .84, .06)); pane(k, m * sm(.62, .56, d), 1.6)
        w = np.maximum(np.abs(y - 1.2) - 2.1, np.abs(z + .1) - 2.0); m = (x > 1) * sd; k.over(STEEL * .8, m * sm(.05, 0, w - .32)); k.over(C(48, 44, 72), m * sm(.05, 0, w)); k.over(C(84, 74, 104), m * sm(.05, 0, w) * line((y / 1.1 + 20) % 1 - .5, .14)); k.over(WARM * .8, m * sm(.05, 0, w) * sm(.9, .2, np.hypot(y - 1.6, z + 1.5) / 1.6) * .5)
        for s in (-1, 1): k.over(DARK, sd * (y < -9.2) * box2(y, z, -10.3, .2 + s * .75, .55, .13, .08))
        top_snow(.80, .45)(k)
    bm = loft([ring_sec(y, zc + dz, rx, rz, 18) for y, dz, rx, rz in SC]); on(CW, bm, kind="candy", fn=hull, dens=1.1); sol((0, -4, zc), (5.8, 14, 6)); sol((0, 6.4, zc + .3), (5.0, 7, 5)); sol((0, 13, zc + 1), (3, 7, 3))
    # кабина: переплёт и стёкла
    def cab(k):
        x, y, z = k.L.T; pane(k, np.ones(len(x)), .9); fr = np.maximum.reduce([line(y + 6.6, .32), line(y + 4.4, .32), line(y + 2.3, .3), line(x, .24), sm(6.2 - .0, 6.05, z)]); k.over(RED, fr); k.over(WHITE, line(np.abs(x * .8 + (z - 7.2)) , .06) * (y < -6.6) * .5); top_snow(.86, .6)(k)
    on(GLASS, loft([ring_sec(y, z, a, b, 14, 2.3) for y, z, a, b in ((-8.5, 5.0, 1.2, .8), (-7.0, 5.7, 2.0, 1.75), (-4.8, 6.1, 2.2, 1.9), (-2.8, 6.0, 2.1, 1.75), (-1.0, 5.3, 1.6, 1.2))]), kind="candy", fn=cab)
    # винт погнут, выхлоп
    on(YEL, lathe([(0, 1.5), (.35, 1.35), (.75, .6), (.85, 0), (.85, -.4), (0, -.4)], 14), (0, -12.9, zc - .3), (PI2, 0, 0), kind="candy", fn=lambda k: k.over(RED, line((k.L[:, 2] * .9 + k.W[:, 1] * 1.0) % 1 - .5, .3)))
    for i in range(3):
        a = i * 2 * PI / 3 + .5; d = V((math.cos(a), 0, math.sin(a))); c = V((0, -13.0, zc - .3)); n = V((-math.sin(a), 0, math.cos(a))); S = []
        for t, w in ((.4, .28), (1.2, .5), (2.2, .52), (3.0, .44), (3.6, .2)): p = c + d * t + V((0, (.0, .02, .25, .8, 1.5)[int(t > 1) + int(t > 2) + int(t > 2.9) + int(t > 3.5)], 0)); S.append([p + n * w + V((0, .08, 0)), p + n * w * .2 + V((0, -.09, 0)), p - n * w + V((0, -.02, 0)), p - n * w * .1 + V((0, .13, 0))])
        on(DARK, loft(S), kind="candy", fn=lambda k, c=c: k.over(YEL, sm(3.0, 3.05, np.hypot(k.L[:, 0] - c.x, k.L[:, 2] - c.z))))
    # крылья
    def wing(l, torn=False):
        n = 6; S = []; q = random.Random(4)
        for i in range(n + 1):
            t = i / n; x = l * (t - .5); ch = 4.8 * (1 - .32 * t); y0 = -2.4 + .9 * t; h = .42 * (1 - .4 * t) * (1 if i < n else .55); j = (lambda: q.uniform(-.5, .5) if torn and i == 0 else 0); S.append([(x + j(), y0, 0), (x + j(), y0 + ch * .12, h), (x + j(), y0 + ch * .45, h * 1.15), (x + j(), y0 + ch, .05), (x + j(), y0 + ch, -.06), (x + j(), y0 + ch * .45, -h * .7), (x + j(), y0 + ch * .1, -h * .7)])
        return loft(S)
    def wpaint(l):
        def g(k):
            x, y, z = k.L.T; k.over(RED, sm(l / 2 - 2.6, l / 2 - 2.5, x)); k.over(YEL, line(x - l / 2 + 2.75, .22)); k.over(RED, line(x - l * .02, .9) * .95); [k.over(C(150, 150, 180), line(x - a * l, .06) * .8) for a in (-.4, -.22, .14, .26)]; k.over(C(150, 150, 180), line(y - 1.15 + .02 * x, .06) * .8); k.shadow(sm(.1, .6, fbm(k.P, .5, 3)) * .28); k.over(RUST, sm(.4, .6, fbm(k.P, .7, 6)) * .5); k.over(DARK, sm(-l / 2 + 1.2, -l / 2, x + .6 * fbm(k.P, 1.2, 4)) * .55)
        return g
    on(CW, wing(14.6), (-10.0, -3.3, zc + .3), (0, 0, PI), kind="candy", fn=wpaint(14.6)); sol((-10, -3.3, zc + .3), (14, 4.4, .8)); on(CW, wing(3.6, True), (4.6, -3.3, zc + .3), (0, 0, 0), kind="candy", fn=seq(lambda k: k.shadow(sm(.0, .6, fbm(k.P, .6, 3)) * .3), lambda k: k.over(DARK, sm(.6, 1.8, k.L[:, 0] + .5 * noise(k.P, 1.3, 3)) * .6)))
    for i in range(4): on(IRON, rbox(1.0 + .5 * (i % 2), .22, .26, .05), (6.5, -4.7 + i * .95, zc + .3), (0, .35 * (i - 1.2), .12 * (i - 1)), kind="matte", fn=rusty(RUST, .5), dens=.7)
    W2 = (R(8), R(9), R(38)); add(CW, wing(12.5, True), (15.0, 3.2, 1.15), W2, kind="candy", fn=wpaint(12.5)); solid(15.0, 3.2, 1.1, 12, 4.2, .8, W2)
    # хвост
    fin = lambda k: (k.over(YEL, line(k.L[:, 2] - 3.6, .3)), k.shadow(sm(.1, .6, fbm(k.P, .6, 3)) * .3), k.over(C(150, 60, 70), line(k.L[:, 0] - 1.0, .07) * .8), top_snow(.7, .8)(k))
    on(RED, prism([(-2.6, 0), (2.0, 0), (2.9, 4.4), (2.5, 5.0), (.9, 5.0), (.3, 4.6)], .5, .16), (0, 14.4, zc + 1.7), (0, 0, PI2), kind="candy", fn=fin); [on(CREAM, rbox(1.9, .06, .28, .02), (e * .27, 15.1, zc + 3.7), (0, q, PI2), kind="candy", dens=.8) for e in (-1, 1) for q in (0, PI / 3, 2 * PI / 3)]
    for s in (-1, 1): on(CW, rbox(5.4, 2.7, .4, .15), (s * 3.0, 15.0, zc + 1.4), (0, s * .06, -s * .12), kind="candy", fn=lambda k, s=s: (k.over(RED, sm(1.7, 1.75, s * k.L[:, 0])), k.shadow(sm(.1, .6, fbm(k.P, .6, 3)) * .3), top_snow(.8, .7)(k)))
    # люк оторван, груз рассыпан
    add(CW, rbox(.3, 4.1, 3.9, .12), (7.4, -1.8, .5), (0, R(82), .5), kind="candy", fn=lambda k: (k.over(RED, line(k.L[:, 2], 1.1)), k.over(C(150, 150, 180), line(np.maximum(np.abs(k.L[:, 1]) - 1.8, np.abs(k.L[:, 2]) - 1.7), .07)), top_snow(.6, .8)(k)))
    for x, y, s, a, c in ((8.6, 6.6, 2.4, .3, WOOD), (10.4, 10.0, 1.9, 1.0, ORANGE), (7.0, 10.4, 1.6, .1, WOODL)): crate((x, y, -.05), s, a, c, True); solid(x, y, s / 2, s, s, s, (0, 0, a))
    bx(BLUE, (2.0, .8, 1.4), (5.4, 3.6, .55), (.5, .1, .7), .16, lambda k: (k.over(CREAM, line(np.abs(k.L[:, 0]) - .6, .16)), top_snow(.6)(k)), "candy"); add(RED, lathe([(0, 0), (.5, .02), (.55, .15), (.55, 1.9), (.4, 2.15), (.2, 2.2), (.2, 2.5), (0, 2.5)], 12), (11.6, 7.2, .4), (0, 1.35, .6), kind="candy", fn=lambda k: (k.over(CREAM, line(k.L[:, 2] - 1.1, .5)), top_snow(.5)(k)))
    tire((-9.5, -9.6, .55), 1.25, .48, (PI2 + .25, .1, 0), .55, rim=True)
    # снег: нос в сугробе, борозда за хвостом
    for x, y, rx, ry, h, sd in ((0, -13.2, 5.6, 3.6, 2.6, 1), (-4.9, -8.6, 3.4, 3.9, 1.7, 2), (5.0, -8.4, 3.4, 3.9, 1.8, 3), (-4.6, 2, 2.3, 5.0, 1.3, 4), (2.6, 9.4, 2.4, 3.4, 1.2, 5), (-16.4, -3.8, 3.0, 3.0, 1.6, 6), (11.6, -.6, 3.0, 2.0, 1.0, 7), (-3.7, 22, 1.5, 7.2, 1.1, 8), (3.9, 22, 1.5, 7.2, 1.0, 9)): drift((x, y, -.1), rx, ry, h, sd, 14, 5, -.9, .15)
    quilt(-14.6, -4.6, -4.7, -2.3, zc + .72, .45, 9, M, 1.4, .4)

# ---------------------------------------------------------------- ледяная пещера
def IceCave():
    item("IceCave", 2048, note="Ледяная пещера", smooth=30); L0, L1 = -15.0, 13.0
    def prof(y, g):
        if y < 0: return 1.0 + .16 * (y / L0) ** 2, 1.0
        k = math.sqrt(max(1 - min(y / (L1 + g), 1.0) ** 2, 0)); return k, k
    def dome(rad, grow, amp, sd, y0, na, ny, f=.22):
        g = []
        for i in range(ny + 1):
            y = y0 + (L1 + grow - y0) * i / ny; kx, kz = prof(y, grow); kx, kz = (.05, .05) if i == ny else (kx, kz); row = []
            for j in range(na + 1):
                a = PI * j / na; p = V((math.cos(a) * rad * kx * 1.12, y, math.sin(a) * rad * kz)); d = nz.noise(p * f + V((sd, sd * .5, 0))) * amp + nz.noise(p * f * 2.6 + V((0, sd, 0))) * amp * .5; p += V((math.cos(a), 0, math.sin(a))) * d * min(1, kx * 2); p.z = -.6 if j in (0, na) else max(p.z, .1); row.append(p)
            g.append(row)
        return g
    def mesh(g, flip):
        bm = bmesh.new(); W = [[bm.verts.new(p) for p in r] for r in g]
        for a, b in zip(W, W[1:]):
            for j in range(len(a) - 1): q = (a[j], b[j], b[j + 1], a[j + 1]); bm.faces.new(q[::-1] if flip else q)
        bm.faces.new(W[-1][::-1] if flip else W[-1]); return bm
    # внутри лёд: бирюзовые пласты, трещины, свет из глубины
    def ice_in(k):
        P = k.P + np.stack([noise(k.P, .3, s) for s in (5, 6, 7)], 1) * 1.2; e, h, h2 = vor(P * [1, .8, 1.1], 3.6, 5); k.over(C(120, 190, 236), (h > .6) * .5); k.over(C(84, 146, 214), (h < .3) * .5); k.over(C(150, 160, 236), (h2 > .75) * .35); s = np.sin(P[:, 2] * 1.7 + P[:, 1] * .5); k.over(C(198, 236, 252), sm(.6, .95, s) * .4)
        k.over(C(226, 248, 255), sm(.22, .06, e) * .75); k.over(C(48, 92, 168), sm(.05, .01, e) * .5); k.over(C(56, 100, 180), sm(-6, 11, k.P[:, 1]) * .35); d, h = dots(k, 1.6, .12, 9, 0, .4); k.over(WHITE, sm(.05, -.05, np.abs(d + .1) - .04) * .5); q = .9 - k.P[:, 2] + .7 * fbm(k.P, .5, 3); k.over(SNOWB, sm(-.1, .2, q)); k.over(SNOWC, sm(.1, .4, q)); k.over(SNOWB, sm(-11.5, -14.5, k.P[:, 1] + 1.2 * fbm(k.P, .4, 6)) * .7)
    gi = dome(9.0, 0, .9, 2.0, L0 - .8, 20, 15); add(C(104, 172, 228), mesh(gi, True), kind="candy0", fn=ice_in, dens=.9)
    def out(a, y, h=0.0):
        kx, kz = prof(y, 3.6); kx, kz = max(kx, .06), max(kz, .06); r = 13.0 + h; d = V((math.cos(a), 0, math.sin(a))); p = V((d.x * r * kx * 1.12, y, d.z * r * kz)); p += d * (nz.noise(p * .13 + V((5, 2.5, 0))) * 2.6 + nz.noise(p * .34 + V((1, 7, 0))) * .9) * min(1, kx * 2); p.z = max(p.z, .1); return p
    NY, NA = 16, 24; ys = [L0 + (L1 + 3.6 - L0) * math.sin(PI2 * i / NY) for i in range(NY + 1)]; go = [[out(PI * j / NA, y) for j in range(NA + 1)] for y in ys]
    for r in go: r[0].z = r[-1].z = -.6
    bo = mesh(go, False); add(ROCK2, bo, kind="rock0", fn=rk(1.6, 4.4, .80), dens=.8)
    # снежная шапка повторяет свод, край волной
    bm = bmesh.new(); g = []; n = 12
    for i, y in enumerate(ys[:-1]):
        c = .62 + .16 * math.sin(y * .45) + .09 * math.sin(y * 1.1 + 2); lo, hi = PI2 - c - .12 * math.sin(y * .7), PI2 + c; q = 1 if i else .55; g.append([bm.verts.new(out(lo + (hi - lo) * j / n, y - (.35 if i == 0 else 0), q * (-.3 if j in (0, n) else 1.25 * min(1, .55 + .45 * min(j - 1, n - 1 - j))))) for j in range(n + 1)])
    for a, b in zip(g, g[1:]):
        for j in range(n): bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    e = [bm.verts.new(out(PI2 - .7 + 1.4 * j / n, L0 + .3, -.4)) for j in range(n + 1)]; [bm.faces.new((e[j], g[0][j], g[0][j + 1], e[j + 1])) for j in range(n)]; bm.faces.new(g[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add(SNOWC, bm, kind="cream0", fn=snow, dens=.8)
    for a, y, s, c in ((.42, -8, 2.7, ROCK), (2.75, -9, 2.6, ROCK3), (.36, .5, 3.0, ROCK3), (2.8, 1.0, 2.9, ROCK), (.75, 6.5, 2.2, ROCK2), (2.35, 7.5, 2.3, ROCK2)): stone((s * 1.1, s, s * 1.05), out(a, y, -.6), (.2, .1, a * 3), 120 + int(a * 40), 20, c, h=.55, S=2.2)
    # торец у входа: ледяная кромка между камнем и залом
    bm = bmesh.new(); A = [bm.verts.new(p) for p in gi[0]]; j2 = [round(j * NA / 20) for j in range(21)]; B = [bm.verts.new(p) for p in go[0]]
    for j in range(20):
        bm.faces.new([A[j], A[j + 1]] + [B[q] for q in range(j2[j + 1], j2[j] - 1, -1)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); 
    if sum(f.normal.y for f in bm.faces) > 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add(ICE1, bm, kind="candy0", fn=icefn(2.6))
    q = random.Random(8)                                                                 # арка из глыб
    for i in range(13):
        a = PI * (i + .5) / 13; r = 11.9 + q.uniform(-.3, .5); s = q.uniform(1.7, 2.6) * (1.25 if i in (0, 1, 11, 12) else 1); p = (math.cos(a) * r * 1.27, L0 - .4 + q.uniform(-.5, .4), max(.6, math.sin(a) * r)); (stone((s * 1.15, s, s * 1.1), p, (q.uniform(-.3, .3), q.uniform(-.3, .3), q.uniform(0, 3)), 60 + i, 18, (ROCK, ROCK2, ROCK3)[i % 3], 2.0, .55, .1, .6, .62) if i % 4 != 1 else ice((s * .8, s * .9, s * 1.2), p, (q.uniform(-.4, .4), q.uniform(-.4, .4), 1), 70 + i, 16, .4, 1.8))
    for x, y, s, sd, c in ((-14.6, -15.6, 3.2, 1, ROCK), (14.4, -14.6, 2.9, 2, ROCK3), (-16.6, -9.5, 2.3, 3, ROCK2), (16.2, -17.8, 1.4, 4, ROCK), (16.2, 2.0, 2.9, 6, ROCK2), (-15.4, 5.0, 2.6, 7, ROCK3), (0, 15.5, 2.8, 9, ROCK)): stone((s * 1.1, s, s * .95), (x, y, s * .3), (.1, .12, sd), 80 + sd, 20, c, h=.6); solid(x, y, s * .5, s * 1.6, s * 1.5, s * 1.8)
    for x, y, s in ((-5.6, 4.5, 1.2), (5.8, 2.0, 1.0), (.6, 9.2, 1.5), (-6.8, -5.0, .8), (6.9, -7.5, .7)): stone((s * 1.35, s * 1.3, s * .6), (x, y, .1), (0, 0, x), 100 + int(abs(x) * 9), 16, ROCK2, h=.2, S=1.3, capped=False)
    def fl(k):
        e, h, h2 = vor(k.P * [1, 1, 0] + [0, 0, .4], 4.2, 7); k.over(C(120, 186, 234), (h > .6) * .45); k.over(C(84, 146, 214), (h < .3) * .4); k.over(C(230, 248, 255), sm(.16, .04, e) * .8); d = np.hypot(k.P[:, 0] / 9.6, (k.P[:, 1] + 1) / 14.5) + .16 * fbm(k.P, .35, 4); k.over(SNOWB, sm(.72, .84, d)); k.over(SNOWC, sm(.82, .95, d))
    bm = lathe([(0, .16), (.55, .16), (.99, .15), (1, 0)], 28); bmesh.ops.scale(bm, vec=(10.2, 14.8, 1), verts=bm.verts); add(C(104, 172, 228), bm, (0, -1.0, .11), kind="candy0", fn=fl, dens=.9); solid(0, -1, 0, 17, 27, .54)
    for i in range(30):
        a = R(q.uniform(38, 142)); y = q.uniform(-15.4, 8) if i > 11 else q.uniform(-15.8, -14.6); kk = prof(y, 0); x, z = math.cos(a) * 9.1 * kk[0] * 1.12, math.sin(a) * 9.1 * kk[1]; L = q.uniform(1.2, 2.9) * (1.35 if y < -14 else 1); r = L * q.uniform(.11, .16); add(C(170, 218, 248), lathe([(0, -L), (r * .45, -L * .5), (r, -.1), (r * 1.2, .7), (0, .75)], 6), (x, y, z), (q.uniform(-.06, .06), q.uniform(-.06, .06), i), kind="candy0", fn=lambda k: (k.over(WHITE, sm(-.8, .2, k.L[:, 2]) * .6), k.over(C(88, 152, 216), line(k.W[:, 1] - .5, .2) * .4)), dens=.7)
    for x, y, rx, ry, h, sd in ((-10.4, -17.0, 3.0, 1.9, 1.0, 1), (10.2, -17.2, 2.9, 1.9, 1.0, 2), (-15.8, -2, 2.6, 6.5, 1.9, 3), (15.8, -6, 2.6, 5.5, 1.8, 4), (-9, 13.6, 5, 3, 1.8, 5), (9.5, 13, 5, 3, 1.8, 6)): drift((x, y, -.1), rx, ry, h, sd, 14, 5, -1.0, .15)

# ---------------------------------------------------------------- рыбацкая лунка
def FishingHole():
    item("FishingHole", 1024, note="Рыбацкая лунка"); hx, hy = 0, -3.4
    def lake(k):
        d = np.hypot(k.P[:, 0] - hx, k.P[:, 1] - hy); e, h, h2 = vor(k.P * [1, 1, 0] + [0, 0, .4] + np.stack([noise(k.P, .35, s) for s in (5, 6, 7)], 1) * [1, 1, 0], 4.4, 7); k.over(C(150, 206, 240), (h > .6) * .45); k.over(C(96, 160, 222), (h < .3) * .4); k.over(C(236, 250, 255), sm(.13, .03, e) * .85); d_, _ = dots(k, 1.3, .1, 9, 0, .4); k.over(WHITE, sm(.05, -.04, np.abs(d_ + .08) - .03) * .5)
        k.over(C(72, 130, 200), sm(4.2, 2.2, d) * .4); q = np.hypot(k.P[:, 0] / 11.2, k.P[:, 1] / 9.0) + .16 * fbm(k.P, .4, 4); k.over(SNOWB, sm(.74, .84, q)); k.over(SNOWC, sm(.82, .95, q)); q = fbm(k.P, .35, 12); k.over(SNOWC, sm(.28, .42, q) * .85 * (d > 3))
    bm = lathe([(0, .4), (.18, .4), (.6, .4), (.97, .38), (1, .3), (1.02, -.5)], 32); bmesh.ops.scale(bm, vec=(11.25, 9, 1), verts=bm.verts); add(C(122, 184, 232), bm, kind="candy0", fn=lake, dens=1.1); solid(0, 0, .1, 18, 13, .6); solid(0, 0, .1, 22, 6, .6); solid(0, 0, .1, 11, 17.4, .6)
    add(C(36, 74, 130), lathe([(0, 0), (1.85, 0)], 20), (hx, hy, .44), kind="candy0", fn=lambda k: (k.over(C(26, 46, 96), sm(1.7, .4, np.hypot(k.L[:, 0], k.L[:, 1]))), k.over(C(150, 206, 240), line((np.hypot(k.L[:, 0] - .3, k.L[:, 1]) * 1.7 + .2 * noise(k.L, 1.5, 3)) % 1 - .5, .09) * .8)), dens=1.4)
    add(SNOWC, torus(2.1, .44, 18, 7, sec=lambda t: 1.0), (hx, hy, .5), (PI2, 0, 0), kind="cream0", fn=snow); [stone((.55, .45, .4), (2.5 * math.cos(a), hy + 2.5 * math.sin(a), .55), (.2, .3, a), 30 + i, 14, ICE1, .8, .15, capped=False) for i, a in enumerate((.4, 1.9, 3.5, 5.6))]
    # палатка: красные и жёлтые полотнища, вход к лунке
    w, h, t, cy = 4.2, 7.6, 1.2, .6; Bq = [(-w, 0), (w, 0), (w, w * 2), (-w, w * 2)]; Tq = [(-t, w - t), (t, w - t), (t, w + t), (-t, w + t)]; P = lambda q, z: V((q[0], q[1] + cy, z)); mid = V((0, w + cy, 3.2))
    def panel(pts, col, fn, th=.16, sag=.35, n=6):
        a, b, c, d = [V(p) for p in pts]; bm = bmesh.new(); g = []; nn = (b - a).cross(d - a).normalized(); nn = -nn if nn.dot((a + c) / 2 - mid) < 0 else nn
        for o in (0, th): g.append([[bm.verts.new(a.lerp(b, i / n).lerp(d.lerp(c, i / n), j / n) + nn * (o - sag * math.sin(PI * i / n) * math.sin(PI * (j / n) ** .8))) for i in range(n + 1)] for j in range(n + 1)])
        for s, G_ in enumerate(g):
            for j in range(n):
                for i in range(n): bm.faces.new((G_[j][i], G_[j][i + 1], G_[j + 1][i + 1], G_[j + 1][i]))
        A, B_ = g; rim = lambda G_: [G_[0][i] for i in range(n)] + [G_[j][n] for j in range(n)] + [G_[n][i] for i in range(n, 0, -1)] + [G_[j][0] for j in range(n, 0, -1)]; ra, rb = rim(A), rim(B_)
        for i in range(len(ra)): bm.faces.new((ra[i], ra[(i + 1) % len(ra)], rb[(i + 1) % len(ra)], rb[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(col, bm, kind="felt", fn=fn)
    def tc(ax):
        def g(k):
            k.over(YEL, line(k.P[:, 2] - 1.5, .7)); k.over(CREAM, np.maximum(line(k.P[:, 2] - 2.0, .16), line(k.P[:, 2] - 1.0, .16))); n = noise(np.stack([k.P[:, 0], k.P[:, 1], k.P[:, 2] * .4], 1), .7, 3); k.shadow(sm(.05, .6, n) * .4); k.glow(sm(-.1, -.7, n) * .4); u = k.P[:, 0] if ax == 0 else k.P[:, 1] - w - cy; k.over(C(150, 40, 48), line(np.abs(u) - .0, .06) * .6); k.over(CREAM, line((k.P[:, 2] * 2.2) % 1 - .5, .22) * line(np.abs(u) - .14, .05) * .8); frost(.9, .8)(k); top_snow(.62, .8)(k)
        return g
    for i in (1, 2, 3): j = (i + 1) % 4; panel([P(Bq[i], .4), P(Bq[j], .4), P(Tq[j], h), P(Tq[i], h)], RED, tc(0 if i == 2 else 1)); m = (P(Bq[i], .4) + P(Bq[j], .4) + P(Tq[j], h) + P(Tq[i], h)) / 4; solid(m.x, m.y, 3.6, *((.5, 7.4, 6.8) if i != 2 else (7.4, .5, 6.8)), (0, (R(-22) if i == 1 else R(22)) if i != 2 else 0, 0) if i != 2 else (R(22), 0, 0))
    panel([P(Tq[0], h), P(Tq[1], h), P(Tq[2], h), P(Tq[3], h)], YEL, cloth(), .25, 0, 2)
    for s in (-1, 1): panel([(s * w, cy, .4), (s * 2.3, cy, .4), (s * (t - .4), w - t + cy, h), (s * t, w - t + cy, h)], RED, tc(0), .16, .15, 5); panel([(s * 2.3, cy - .05, .4), (s * 3.3, cy - .8, .4), (s * (t - .1), w - t + cy - .15, h - .3), (s * (t - .4), w - t + cy - .05, h)], YEL, cloth(), .13, .1, 4)
    for i in range(4): log(P(Bq[i], .2), P(Tq[i], h + .45), .15, WOODD, 6)
    quilt(-1.35, 1.35, w + cy - 1.35, w + cy + 1.35, h + .15, .55, 4, step=.9, wave=.15); log((0, w + cy, h + .3), (0, w + cy, h + 1.9), .07, IRON, 5, iron_fn, kind="matte"); add(BLUE, prism([(0, 0), (1.1, -.35), (0, -.7)], .08, .02), (.05, w + cy, h + 1.85), kind="felt")
    bx(BLUE, (3.2, 4.4, .3), (0, 5.4, .55), (0, 0, .1), .12, seq(cloth(), lambda k: k.over(CREAM, line((k.L[:, 1] / .9 + 20) % 1 - .5, .2))), "felt")
    # табурет, удочка, ведро с рыбой, бур, ящик, фонарь
    add(WOODL, lathe([(0, 0), (.95, 0), (1.0, .1), (.95, .3), (0, .32)], 12), (-3.3, -2.6, 1.8), kind="wood", fn=lambda k: k.over(RED, sm(.75, .7, np.hypot(k.L[:, 0], k.L[:, 1])) * (k.NL[:, 2] > .5))); [log((-3.3 + .8 * math.cos(a), -2.6 + .8 * math.sin(a), .3), (-3.3 + .45 * math.cos(a), -2.6 + .45 * math.sin(a), 1.85), .13, WOODD, 6) for a in (.3, 2.4, 4.5)]
    log((2.7, -4.2, .2), (2.7, -4.2, 2.3), .13, WOOD, 6); [log((2.7, -4.2, 2.15), (2.7, -4.2 + s * .45, 2.85), .09, WOOD, 5, dens=.6) for s in (-1, 1)]
    lath(WOODL, [(5.6, -5.3, .45), (2.7, -4.2, 2.6), (1.2, -3.8, 3.7), (.2, -3.5, 4.1)], lambda q: .15 - .1 * q, 6, 4, lambda k: k.over(RED, sm(1.4, 1.3, k.W[:, 0]))); lath(CREAM, [(.2, -3.5, 4.1), (.08, -3.42, 2.4), (0, -3.4, .6)], .03, 4, 2, None, "candy", .4); add(RED, ball(.26, 10, 7), (0, -3.4, .62), kind="candy", fn=lambda k: k.over(CREAM, sm(-.02, .02, k.L[:, 2]))); add(IRON, lathe([(0, -.15), (.3, -.15), (.3, .15), (0, .15)], 10), (4.4, -4.9, 1.45), (PI2, 0, .4), kind="candy", dens=.7)
    add(C(120, 160, 190), lathe([(0, 0), (.72, 0), (.98, 1.65), (1.04, 1.7), (.95, 1.72), (.86, 1.3), (0, 1.3)], 14), (-5.4, -4.6, .4), kind="candy", fn=lambda k: (k.over(CREAM, line(k.L[:, 2] - .85, .35)), k.shadow(line(k.L[:, 2] - 1.4, .08) * .5), frost(.8, 1.2)(k))); add(IRON, torus(1.02, .05, 14, 4, .5, 1), (-5.4, -4.6, 2.05), (.5, 0, 0), kind="matte", dens=.5)
    for i, c in enumerate((C(96, 146, 206), C(238, 142, 96), C(110, 180, 180))):
        a = .5 + i * 2.1; o = V((-5.4 + math.cos(a) * .38, -4.6 + math.sin(a) * .38, 2.35)); rt = (.2, .16 * i, a); add(c, ball(1, 10, 8), o, rt, (.2, .42, .95), "candy", lambda k: (k.over(CREAM, sm(.1, .5, k.L[:, 1])), k.shadow(line((k.L[:, 2] * 4) % 1 - .5, .12) * .25)), .9); add(c, prism([(-.62, .62), (0, .36), (.62, .62), (.1, -.3), (-.1, -.3)], .12, .03), o + V((0, 0, 1.05)), (0, 0, a + PI2), kind="candy", dens=.8)
    log((5.7, 1.0, .2), (6.0, 1.6, 5.2), .11, STEEL, 6, iron_fn, kind="matte"); bm = bmesh.new(); pv = None                          # винт бура
    for i in range(25):
        a = i * .62; z = .1 + i * .095; u = [bm.verts.new((r_ * math.cos(a), r_ * math.sin(a), z + e)) for r_, e in ((.1, .06), (.62, .05), (.62, -.05), (.1, -.06))]
        if pv: [bm.faces.new((pv[j], u[j], u[(j + 1) % 4], pv[(j + 1) % 4])) for j in range(4)]
        else: bm.faces.new(u)
        pv = u
    bm.faces.new(pv); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(ORANGE, bm, (5.72, 1.02, .4), (-.12, .06, 0), kind="candy"); lath(RED, [(6.0, 1.6, 5.1), (6.75, 1.6, 5.2), (6.75, 1.7, 5.95)], .15, 7, 3, None, "candy")
    lantern((3.6, .3, 1.05), .8); bx(GREEN, (2.3, 1.4, 1.15), (-6.4, -.9, .98), (0, 0, .4), .13, lambda k: (k.over(shade(GREEN), line(k.L[:, 2] - .22, .07)), k.over(CREAM, line(k.L[:, 0], .28)), top_snow(.6)(k)), "candy"); solid(-6.4, -.9, 1, 2.3, 1.4, 1.2, (0, 0, .4))
    for x, y, rx, ry, hh, sd in ((8.3, 5.0, 2.8, 2.0, 1.0, 1), (-8.0, 4.6, 2.9, 2.2, 1.1, 2), (0, 9.2, 4.8, 1.3, 1.2, 3), (9.4, -3.0, 1.6, 2.2, .7, 4)): drift((x, y, .1), rx, ry, hh, sd, 14, 5, -.8, .2)

# ---------------------------------------------------------------- груз с парашютом
def Airdrop():
    item("Airdrop", 1024, note="Груз с парашютом"); W, Dp, H = 7.0, 6.0, 5.2; M = Tm((0, 0, .1), (R(6), R(-9), R(14))); s_ = np.array([W, Dp, H], np.float32) / 2
    def on(col, bm, loc=(0, 0, 0), rot=(0, 0, 0), **k): l, r = at(M, loc, rot); add(col, bm, l, r, **k)
    def side(k):
        n = np.abs(k.NL); u = np.where(n[:, 0] > .6, k.L[:, 1], k.L[:, 0]); boards(1.04, 0, 2, joint=0)(k) if False else None; v = np.where(n[:, 2] > .6, k.L[:, 1], k.L[:, 2]); i = np.floor(v / 1.04 + 20.5); t = v / 1.04 + 20.5 - i; k.shadow(_hh(i) * .3); s = noise(np.stack([v * 3, u * .32, i * 3.7], 1), 1.6, 5); k.shadow(sm(.15, .7, s) * .42); k.glow(sm(-.25, -.8, s) * .4); k.over(GAP, sm(.07, .03, np.minimum(t, 1 - t)) * .9); top_snow(.86, .6)(k)
    on(WOOD, rbox(W, Dp, H, .1), (0, 0, H / 2), kind="wood", fn=side, dens=1.1); l, r = at(M, (0, 0, H / 2)); solid(*l, W + .4, Dp + .4, H, r)
    tr = seq(boards(9, 2, 0, joint=0), top_snow(.7, .8))
    for sx in (-1, 1):
        for sy in (-1, 1): on(WOODD, rbox(.75, .75, H + .2, .1), (sx * (W / 2 - .1), sy * (Dp / 2 - .1), H / 2), kind="wood", fn=tr); on(IRON, rbox(.95, .95, .7, .1), (sx * (W / 2 - .1), sy * (Dp / 2 - .1), H - .15), kind="matte", fn=seq(iron_fn, top_snow(.6, .8)), dens=.8)
        for z in (.4, H - .4): on(WOODD, rbox(W - .5, .4, .65, .08), (0, sx * (Dp / 2 + .05), z), kind="wood", fn=seq(boards(9, 0, 2, joint=0), top_snow(.7)))
        for z in (.4, H - .4): on(WOODD, rbox(.4, Dp - .5, .65, .08), (sx * (W / 2 + .05), 0, z), kind="wood", fn=seq(boards(9, 1, 2, joint=0), top_snow(.7)))
        on(YEL, rbox(.75, Dp + .75, H + .4, .1), (sx * 1.75, 0, H / 2 + .05), kind="felt", fn=seq(cloth(), lambda k: k.shadow(line(np.abs(k.L[:, 0]) - .24, .05) * .5), top_snow(.8, .8))); on(STEEL, rbox(1.0, .2, .8, .08), (sx * 1.75, -Dp / 2 - .4, H * .62), kind="candy", fn=lambda k: k.over(DARK, box2(k.L[:, 0], k.L[:, 2], 0, 0, .28, .14)), dens=.8)
    # красный щит со снежинкой спереди и сзади
    for e in (-1, 1): on(RED, lathe([(0, .16), (1.15, .14), (1.3, 0)], 18), (0, e * (Dp / 2), H / 2), (-e * PI2, 0, 0), kind="candy", fn=lambda k: k.over(CREAM, line(np.hypot(k.L[:, 0], k.L[:, 1]) - 1.05, .1))); [on(CREAM, rbox(1.7, .1, .26, .03), (0, e * (Dp / 2 + .2), H / 2), (0, i * PI / 3, 0), kind="candy", dens=.8) for i in range(3)]
    for sx in (-1, 1):
        for sy in (-1, 1): on(IRON, torus(.36, .1, 12, 5), (sx * 1.75, sy * 1.9, H + .5), (PI2 if False else 0, 0, 0), kind="matte", fn=iron_fn, dens=.6)
    quilt(-1.2, 1.2, -2.4, 2.4, H + .02, .55, 3, M, .9, .2); [quilt(x0, x0 + 1.1, -2.5, 2.5, H + .02, .45, 5, M, .9, .12) for x0 in (-3.3, 2.2)]
    # купол опал рядом: полосы, складки, край волной
    cx, cy, rad, hh, ng, nv = 5.0, 14.0, 9.5, 5.0, 12, 8; bm = bmesh.new(); Wl = bm.loops.layers.float_vector.new("W"); nu = ng * 4
    def dome(a, u, o=0):
        rr = rad * math.sin(u * PI2) * (1 + .07 * math.cos(a * ng)); z = hh * math.cos(u * PI2) * (1 + .28 * math.cos(a - 2) * u) + .28 * math.sin(u * PI) * abs(math.sin(a * ng / 2)); z += nz.noise(V((math.cos(a) * rr, math.sin(a) * rr, 1)) * .25) * 6 * u * (1 - u); return V((cx + math.cos(a) * rr * 1.1, cy + math.sin(a) * rr, max(z, .02) + .06 + (.22 if u > .99 else 0) * (.5 + .5 * math.cos(a * ng)) - o))
    g = [[bm.verts.new(dome(2 * PI * j / nu, max(i / nv, .03))) for j in range(nu)] for i in range(nv + 1)]; g.append([bm.verts.new(dome(2 * PI * j / nu, 1.0) + V((0, 0, -.5))) for j in range(nu)])
    for i in range(nv + 1):
        for j in range(nu):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][(j + 1) % nu], g[i][(j + 1) % nu]))
            for lp, (x, y) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))): lp[Wl] = (x / nv, y / nu * ng, 0)
    bm.faces.new(g[0]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    def para(k):
        t = k.W[:, 1]; i = np.floor(t); f = t - i; k.over(CREAM, (i % 2 == 0) * 1.0); k.over(C(150, 40, 52), sm(.05, .02, np.minimum(f, 1 - f)) * .6); k.shadow(sm(.5, .1, np.abs(f - .5) * 2) * .0 + sm(.35, .0, np.minimum(f, 1 - f)) * .28); k.over(YEL, line(k.W[:, 0] - .93, .07)); n = fbm(k.P, .5, 3); k.shadow(sm(.1, .7, n) * .35); k.glow(sm(-.1, -.7, n) * .35)
        q = k.N[:, 2] - .93 + .45 * fbm(k.P, .35, 8); k.over(SNOWB, sm(0, .1, q)); k.over(SNOWC, sm(.06, .2, q)); q = .5 - k.P[:, 2] + .5 * fbm(k.P, .8, 5); k.over(SNOWC, sm(0, .2, q) * .9)
    add(RED, bm, kind="felt", fn=para, dens=.95)
    for i in range(0, 12, 2): p = dome(2 * PI * i / 12, 1.0); s = M @ V((1.75 * (1 if p.x > 0 else -1), 1.9, H + .75)); m = (p + s) / 2; m.z = max(.3, m.z - 1.6); lath(CREAM, [s, (s + m) / 2 + V((0, 0, -.3)), m, p], .09, 5, 3, lambda k: k.shadow(line((k.W[:, 0] * 1.6 + k.W[:, 1]) % 1 - .5, .2) * .5), "matte", .5)
    log((-6.0, -3.4, -.2), (-6.3, -3.8, 1.75), .26, RED, 9, lambda k: k.over(CREAM, line(k.L[:, 2] - 1.2, .4)), kind="candy"); G(ball(.36, 10, 6), (-6.35, -3.87, 1.95), tag="Red")
    for i in range(8): a = i * 2 * PI / 8 + .3; drift((math.cos(a) * 5.3, math.sin(a) * 4.9, -.1), 2.0, 1.3, .8 + .35 * (i % 3), i + 1, 11, 4, -.7, .3, a + PI2)

# ---------------------------------------------------------------- брошенный грузовик
def AbandonedTruck():
    item("AbandonedTruck", 1024, note="Брошенный грузовик"); BL = C(62, 128, 176); bx(IRON, (6.4, 19, .9), (0, 0, 2.0), fn=rusty(RUST, .5), kind="matte", dens=.5)
    def body(k):
        x, y, z = k.P.T; sd = np.abs(k.NL[:, 0]) > .6; k.over(CREAM, sd * line(z - 4.35, .55)); k.over(RED, sd * line(z - 4.35, .18)); k.shadow(sm(.1, .6, fbm(k.P, .6, 3)) * .25); k.over(RUST, sm(.24, .42, fbm(k.P, .55, 12) + .2 * sm(4, 2.2, z)) * .85); k.over(C(230, 150, 92), sm(.3, .5, noise(k.P, (3, 3, .4), 7)) * .3 * (z < 4))
        k.over(shade(shade(BL)), sd * np.maximum(line(y + 2.95, .07), line(y + 7.3, .07)) * (z > 2.9) * .9)
        g = sd * sm(.08, 0, np.maximum(np.maximum(np.abs(y + 5.1) - 1.55 , -(y + 6.9 - (z - 5.1) * .28)), np.abs(z - 6.15) - .92)); k.over(shade(BL), sd * sm(.08, 0, np.maximum(np.abs(y + 5.1) - 1.8, np.abs(z - 6.15) - 1.15))); pane(k, g, 1.0)
        f = (k.NL[:, 1] < -.6) * (y > -8.2); m = f * sm(.08, 0, np.maximum(np.abs(x) - 3.0, np.abs(z - 6.2) - .95)); k.over(shade(BL), f * sm(.08, 0, np.maximum(np.abs(x) - 3.25, np.abs(z - 6.2) - 1.2))); pane(k, m, 1.0); k.over(shade(BL), m * line(x, .16)); e, h, _ = vor(k.P * [1, 0, 1], 1.5, 4); k.over(WHITE, m * sm(.06, .02, e) * sm(1.7, .6, np.hypot(x - 1.5, z - 6.2)) * .9); top_snow(.74, .5)(k)
    S = [[(x, y, z) for y, z in ((-2.6, 2.5), (-2.6, 7.1), (-3.1, 7.55), (-6.6, 7.55), (-7.2, 7.1), (-7.85, 5.0), (-7.9, 2.5))] for x in (-3.8, -3.55)]; q = lambda x, d: [(x, y * (1 - d * .012) if y > -5 else y + d * .1, z - (d * .12 if z > 7 else 0)) for y, z in ((-2.6, 2.5), (-2.6, 7.1), (-3.1, 7.55), (-6.6, 7.55), (-7.2, 7.1), (-7.85, 5.0), (-7.9, 2.5))]
    add(BL, loft([q(-3.8, 1.5), q(-3.55, 0), q(3.55, 0), q(3.8, 1.5)]), kind="candy", fn=body, dens=1.2)
    H_ = lambda x, d: [(x, y, z) for y, z in ((-7.6, 2.5), (-7.6, 5.05 - d), (-10.9, 4.8 - d), (-11.5, 4.3 - d), (-11.6, 2.5))]; add(BL, loft([H_(-2.75, .5), H_(-2.3, .05), H_(2.3, .05), H_(2.75, .5)]), kind="candy", fn=seq(body, lambda k: [k.over(DARK, (np.abs(k.NL[:, 0]) > .6) * box2(k.P[:, 1], k.P[:, 2], -9.2 + i * .6, 3.8, .14, .5, .08)) for i in range(4)]), dens=1.1)
    for s in (-1, 1): lath(BL, [(s * 3.2, -11.2, 2.5), (s * 3.25, -10.5, 3.6), (s * 3.3, -8.6, 4.15), (s * 3.3, -6.9, 3.5), (s * 3.3, -6.3, 2.6)], .75, 9, 3, seq(rusty(RUST, .35), top_snow(.6)), "candy", 1.0); slab(IRON, (.18, 1.0, .22), (s * 3.95, -3.7, 4.9), kind="matte")
    def grille(k): k.over(C(48, 46, 72), box2(k.L[:, 0], k.L[:, 2], 0, 0, 1.75, .85) * (k.NL[:, 1] < -.5)); k.over(STEEL, box2(k.L[:, 0], k.L[:, 2], 0, 0, 1.75, .85) * (k.NL[:, 1] < -.5) * line((k.L[:, 0] * 2.2) % 1 - .5, .22)); rusty(RUST, .3)(k)
    bx(STEEL, (4.0, .4, 2.2), (0, -11.65, 3.5), r=.14, fn=grille, kind="candy", dens=1.3); [(add(STEEL, torus(.6, .15, 14, 6), (s * 2.9, -11.55, 4.1), kind="candy", dens=.8), add(C(255, 236, 180), lathe([(0, .2), (.35, .14), (.55, 0), (.55, -.5), (0, -.5)], 12), (s * 2.9, -11.45, 4.1), (PI2, 0, 0), kind="candy")) for s in (-1, 1)]
    bx(STEEL, (7.8, .6, .8), (0, -12.0, 2.1), (0, R(4), .02), .16, seq(rusty(RUST, .35), top_snow(.6)), "candy"); lath(IRON, [(3.75, -2.3, 2.4), (3.75, -2.3, 7.8), (3.75, -2.0, 8.5)], .26, 8, 2, rusty(RUST, .4), "matte"); [log((s * 3.8, -7.2, 6.6), (s * 4.5, -7.3, 6.7), .06, IRON, 5, iron_fn, .5, "matte") for s in (-1, 1)]; [bx(DARK, (.22, .6, 1.0), (s * 4.45, -7.35, 6.5), r=.08, kind="candy", dens=.7) for s in (-1, 1)]
    # кузов: гофра, эмблема, ржавчина
    def box(k):
        x, y, z = k.L.T; sd = np.abs(k.NL[:, 0]) > .6; bk = np.abs(k.NL[:, 1]) > .6; u = np.where(sd, y, x); s = np.sin(u * 2 * PI / .8); k.shadow(sm(.2, .9, s) * .4 * (sd | bk)); k.glow(sm(-.3, -.95, s) * .35 * (sd | bk)); d = np.hypot(y, z - .1); m = sd * sm(2.3, 2.22, d); k.over(CREAM, m); r = np.zeros(len(x))
        for i in range(3): a = i * PI / 3; p, w = y * math.cos(a) + (z - .1) * math.sin(a), -y * math.sin(a) + (z - .1) * math.cos(a); r = np.maximum(r, sm(.2, .14, np.abs(w)) * (np.abs(p) < 1.8)); r = np.maximum(r, sm(.16, .1, np.abs(np.abs(w) - (np.abs(p) - 1.0))) * (np.abs(p) > 1.0) * (np.abs(p) < 1.55))
        k.over(BLUE, m * r); k.shadow(sm(.2, .9, s) * .25 * m); rusty(RUST * .9, .3, .5)(k); top_snow(.8, .5)(k)
    bx(C(222, 128, 76), (8.0, 11.2, 6.5), (0, 3.6, 6.0), r=.14, fn=box, kind="candy", dens=1.1); tr = seq(rusty(RUST, .5), top_snow(.7))
    for s in (-1, 1): [bx(C(176, 92, 66), (.42, .5, 6.75), (s * 4.0, y, 6.0), r=.07, fn=tr, kind="matte", dens=.6) for y in (-1.9, 9.1)]; [bx(C(176, 92, 66), (.4, 11.4, .45), (s * 4.0, 3.6, z), r=.07, fn=tr, kind="matte", dens=.6) for z in (2.85, 9.15)]; [log((s * .5, 9.32, 3.1), (s * .5, 9.32, 8.9), .09, STEEL, 5, iron_fn, .5, "matte"), bx(STEEL, (.7, .16, .25), (s * .8, 9.36, 5.4), kind="candy", dens=.6)]
    for x, y, fl in ((-3.5, -8.7, 0), (3.5, -8.7, 1), (-3.5, 5.6, 0), (3.5, 5.6, 0)):
        z = 1.35 if fl else 1.78; sg = 1 if x > 0 else -1; bm = torus(1.2, .6, 18, 8, sec=lambda t: 1.0 + .16 * abs(math.sin(4 * PI * t)) ** 1.5)
        if fl:
            for v in bm.verts: v.co.z = max(v.co.z, -1.35)
        add(RUBBER, bm, (x, y, z), (0, 0, PI2), kind="matte", fn=seq(tyre, top_snow(.7), frost(.7, 1.2))); add(CREAM, lathe([(0, .35), (.25, .34), (.3, .2), (.7, .12), (.8, .3), (.85, -.2)], 14), (x + sg * .2, y, z), (0, sg * PI2, 0), kind="candy", fn=lambda k: ([k.over(DARK, sm(.14, .09, np.hypot(k.L[:, 0] - .5 * math.cos(i * PI2), k.L[:, 1] - .5 * math.sin(i * PI2)))) for i in range(4)], rusty(RUST, .45)(k)))
    quilt(-3.3, 3.3, -6.8, -2.9, 7.5, .65, 1, step=1.3, wave=.25); quilt(-2.2, 2.2, -10.7, -7.8, 4.72, .5, 2, Tm((0, 0, 0), (0, 0, 0)), 1.2, .2); quilt(-3.9, 3.9, -1.8, 9.1, 9.2, .9, 3, step=1.5, wave=.3); icicles(-3.7, 3.7, -2.05, 9.0, 4, 3); [icicles(-1.5, 8.6, -s * 4.2, 9.0, 6, 5 + s, PI2, lo=.3, hi=1.1) for s in (-1, 1)]
    for x, y, rx, ry, h, sd in ((-4.8, 1.6, 2.1, 4.4, 1.3, 5), (3.9, 7.8, 2.0, 2.4, 1.0, 6), (1.8, -11.6, 3.4, 1.5, .9, 7), (4.2, -6.4, 1.5, 3.0, .9, 8)): drift((x, y, -.1), rx, ry, h, sd, 14, 5, -.9, .15)

# ---------------------------------------------------------------- бочка с огнём и щит
def FireBarrel():
    item("FireBarrel", 512, note="Бочка с огнём"); r, h = 1.5, 3.4; H_ = [(i * 2 * PI / 6 + .4, 1.05 + (i % 2) * .85) for i in range(6)]
    def drum(k):
        rusty(RUST, .55, .8)(k); a = k.W[:, 1] * 2 * PI
        for q, z in H_: d = np.maximum(np.abs((a - q + PI) % (2 * PI) - PI) * r - .26, np.abs(k.L[:, 2] - z) - .34); k.over(ORANGE, sm(.42, .05, d) * .55); k.over(C(62, 40, 60), sm(.12, .05, d))
        k.over(C(60, 46, 66), sm(2.7, 3.4, k.L[:, 2] + .3 * fbm(k.P, 1.2, 3)) * .7); k.shadow(np.maximum(line(k.L[:, 2] - 1.45, .1), line(k.L[:, 2] - 2.35, .1)) * .4); frost(.45, 1.1)(k)
    add(C(86, 138, 160), lathe([(0, 0), (r, 0), (r, .1), (r + .02, h - .05), (r - .06, h), (r - .2, h - .04), (r - .22, h - .7), (0, h - .7)], 20), kind="matte", fn=drum, dens=1.2)
    for z in (.45, 1.75, h - .35): add(IRON, torus(r + .05, .12, 20, 6), (0, 0, z), (PI2, 0, 0), kind="matte", fn=rusty(RUST, .5), dens=.7)
    for a, z in H_: G(rbox(.5, .1, .66, .03), (math.cos(a) * (r - .05), math.sin(a) * (r - .05), z), (0, 0, a + PI2), tag="Ember")
    G(blobs([((0, 0, 0), (1.15, 1.15, .4)), ((.4, .2, .15), (.5, .5, .35)), ((-.4, -.4, .15), (.5, .45, .3))], .22, 110, 3), (0, 0, h - .35), tag="Ember")
    ch = seq(round_fn(), lambda k: (k.over(C(52, 42, 60), sm(3.9, 3.3, k.P[:, 2]) * .85), k.over(ORANGE, sm(.3, .5, noise(k.P, 2.6, 4)) * sm(3.9, 3.4, k.P[:, 2]) * .8)))
    for a, l in ((.3, 1.15), (2.3, .9), (4.3, 1.05)): log((math.cos(a + 2.6) * .6, math.sin(a + 2.6) * .6, h - .6), (math.cos(a) * 1.05, math.sin(a) * 1.05, h + l), .24, WOOD, 8, ch)
    for a in (.9, 3.2, 5.2): stone((.55, .45, .4), (1.75 * math.cos(a), 1.75 * math.sin(a), .1), (0, .1, a), int(a * 9), 14, ROCK2, .7, .18)
def LootSign():
    item("LootSign", 512, note="Щит у дороги"); log((0, .5, -.3), (0, .5, 9.6), .45, WOOD, 9, seq(round_fn(), frost(1.1))); [bar((s * .2, .5, 3.4), (s * 3.6, .32, 5.6), .4, .3) for s in (-1, 1)]
    def yb(k): boards(1.24, 0, 2, .08, 0)(k); k.over(C(255, 224, 130), line(np.maximum(np.abs(k.L[:, 0]) - 5.55, np.abs(k.L[:, 2]) - 2.05), .1) * .9); top_snow(.7)(k)
    bx(C(250, 190, 62), (12, .3, 5), (0, .03, 8.0), r=.08, fn=yb, dens=1.2)
    for z in (-2.62, 2.62): bar((-6.35, 0, 8 + z), (6.35, 0, 8 + z), .6, .42, WOODD)
    for x in (-6.12, 6.12): bar((x, 0, 5.2), (x, 0, 10.8), .42, .62, WOODD)
    for x in (-6.1, 6.1): [add(IRON, ball(.17, 8, 5), (x, -.34, 8 + z), kind="matte", fn=iron_fn, dens=.6) for z in (-2.6, 2.6)]
    ledge(-6.3, 6.3, 0, 10.9, .95, .5, seed=5); icicles(-5.8, 5.8, -.1, 5.2, 6, 4, lo=.25, hi=.8); drift((0, .5, -.1), 1.7, 1.3, .7, 3, 12, 4, -.7, .1); stone((.7, .6, .55), (1.0, -.3, .1), (0, 0, 1), 5, 14, ROCK3, .8, .2)

ALL = {f.__name__: f for f in (GasStation, HunterHut, Watchtower, CrashedPlane, IceCave, FishingHole, Airdrop, StopHut, AbandonedTruck, FireBarrel, LootSign)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
