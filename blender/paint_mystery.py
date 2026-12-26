"""Рисованные загадки: руны, бункер, святилище, склеп, полярная станция и их детали (раздел Models.Mystery).
sh blender/roadside_all.sh blender/paint_mystery.py Models/MysteryPainted ПАПКА_ЛОГОВ Деталь ...
Размеры, проёмы и места — как в blender/hq_mystery.py: их читают PuzzleGen.luau и PuzzleService. Перёд в -Y (в Roblox -Z), x зеркально.
Светящиеся куски: Blue — руны (у RuneStone* и PressPad в Studio деталь зовётся Rune, её включает код), Ember — красные лампы и угли, Teal — экраны."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_biomes import *
from paint_campkit import _h1
from paint_clockwork import metal, snowy, valve
_fr, _solid, STACK = fr, solid, []
class fr(_fr):
    """рамка, которая переносит и невидимые стенки"""
    def __enter__(s): STACK.append(s.M); return super().__enter__()
    def __exit__(s, *a): STACK.pop(); return super().__exit__(*a)
def solid(x, y, z, sx, sy, sz, rot=(0, 0, 0)):
    M = Tm((x, y, z), rot)
    for F in reversed(STACK): M = F @ M
    _solid(*M.translation, sx, sy, sz, tuple(M.to_euler()))
LAYOUT = {"Bunker": ["Bunker", "BunkerRoom"], "PolarLab": ["PolarLab", "LabGear"], "Shrine": ["Shrine", "ShrineIceRim"], "Vault": ["Vault", "VaultRoom"]}
CONC, CONCD, OLIVE, SACK, HAZ, ORNG, WHT = C(172, 170, 184), C(128, 128, 152), C(112, 134, 88), C(206, 176, 126), C(252, 192, 58), C(240, 120, 52), C(238, 238, 244)
SCR = C(28, 60, 66); GOLDY = C(252, 200, 78)

# ---------------------------------------------------------------- рисунок
def conc(z=.9, inner=None, step=3.1):
    """бетон: следы опалубки, потёки, сколы; inner(k) — где стена комнаты (низ крашен зелёным)"""
    def f(k):
        x, y, z_ = k.P.T; c = k.col.copy(); side = np.abs(k.N[:, 2]) < .6; u = np.where(np.abs(k.N[:, 0]) > np.abs(k.N[:, 1]), y, x); i = np.floor(z_ / 1.55 + 40); g = noise(np.stack([u * .35, z_ * 2.6, i * 3.1], 1), 1.4, 4)
        k.over(lite(c), sm(.1, .7, g) * .28); k.over(cool(c), sm(-.1, -.7, g) * .22); k.over(cool(c), (_h1(i) - .3) * .28 * side); k.over(cool(c), sm(.05, .6, fbm(k.P, .4, 6)) * .35)
        t = z_ / 1.55 + 40 - i; k.over(cool(cool(c)), sm(.05, .02, np.minimum(t, 1 - t)) * side * .55); k.over(lite(c), sm(.05, .09, t) * sm(.2, .13, t) * side * .35); p = (u / (step * 2) + .5 * (i % 2)) % 1; k.over(cool(cool(c)), line(p - .5, .012) * side * .5)
        k.over(cool(cool(c)), sm(.13, .09, np.hypot((u / step + .5) % 1 - .5, ((z_ / 3.1 + 20) % 1 - .5)) * step) * side * .6)
        s = noise(np.stack([x * 1.3, y * 1.3, z_ * .12], 1), 1.0, 9); k.over(C(150, 104, 92), sm(.42, .75, s) * side * .45); e = vor(k.P, 5.2, 4)[0]; k.over(cool(cool(cool(c))), sm(.06, .015, e) * sm(.05, .35, noise(k.P, .22, 7)) * .8)
        m = inner(k) if inner else np.zeros(len(x)); lo = m * sm(5.05, 4.95, z_) * side; chip = sm(.5, .42, fbm(k.P, .9, 12)); k.over(C(112, 158, 134), lo * chip * .85); k.over(CREAM, m * line(z_ - 5.2, .16) * side * chip * .9)
        n = k.N[:, 2] + .3 * fbm(k.P, .8, 8); q = 1 - m; k.over(SNOWB, sm(.68, .76, n) * q); k.over(SNOWC, sm(.8, .95, n) * q); k.over(SNOWB, sm(z, -.4, z_ - .9 * fbm(k.P, .5, 5)) * .9 * q)
    return f
def stripes(k, u, w=1.5): k.over(C(62, 54, 78), sm(.47, .53, np.abs(((u / w) % 1) * 2 - 1))); k.shadow(sm(.3, .7, fbm(k.P, .9, 5)) * .35); k.over(CONC, sm(.42, .5, fbm(k.P, 1.3, 9)) * .8)
def carved(k, d, w=.12):
    """вырезанная линия: тёмное дно и светлый край снизу-справа"""
    k.over(cool(cool(k.col)), sm(w, w * .5, d) * .85); k.over(lite(k.col), sm(w * 1.0, w * 1.3, d) * sm(w * 2.0, w * 1.5, d) * .6)
def notches(k, x0, x1, z0, z1, n, slope=.25):
    """резной пояс: зубчатый узор между двумя линиями, на лицевой стороне"""
    f = k.N[:, 1] < -.5; x, z = k.P[:, 0], k.P[:, 2]; ins = f * (x > x0) * (x < x1) * (z > z0 - .2) * (z < z1 + .2); t = (x - x0) / (x1 - x0) * n; zz = (z - z0) / (z1 - z0); d = np.abs(np.abs((t % 1) * 2 - 1) - zz) * (z1 - z0) * .5
    d = np.minimum(np.where((zz > 0) & (zz < 1), d, 9), np.minimum(np.abs(z - z0), np.abs(z - z1))); k.over(cool(cool(k.col)), sm(.09, .05, d) * ins * .85); k.over(lite(k.col), sm(.09, .12, d) * sm(.2, .15, d) * ins * .5)
def hew(col, s, at, rot=(0, 0, 0), seed=1, S=None, snow=.66, z=.8, fn=None, dens=1.0, j=.035, h=0, bev=None):
    """тёсаный камень: коробка со сдвинутыми углами, рисованные плиты; h — снежная шапка сверху"""
    q = random.Random(seed); bm = rbox(*s, bev or min(.32, .075 * min(s))); o = {}
    for v in bm.verts:
        c = tuple(int(a > 0) for a in v.co); v.co += o.setdefault(c, V([q.uniform(-1, 1) * a for a in s]) * j)
    bm.transform(Tm(at, rot)); c = bm.copy(); add(col, bm, kind="rock0", fn=seq(rk(z, S or max(1.4, min(s) * .8), snow), *( [fn] if fn else [])), dens=dens)
    if h: cap(c, h, .6, .1, seed, at[2] * .4 + .3)
    c.free()
def bag(x, y, z, a, s=1.0, seed=0):
    def f(k): cloth()(k); q = np.maximum(line((k.L[:, 0] * 5.5) % 1 - .5, .14), line((k.L[:, 1] * 5.5) % 1 - .5, .14)); k.shadow(q * .16); k.over(cool(SACK), line(np.abs(k.L[:, 0]) - 1.12 * s, .05) * .8); top_snow(.72, .8)(k)
    bx(SACK * (.92 + .08 * (seed % 3)), (2.65 * s, 1.5 * s, .9 * s), (x, y, z), (0, 0, a), .4 * s, f, "matte", .8)

# ---------------------------------------------------------------- руны
def glyph(kind, c, s, tag="Blue", t=.2, rot=(0, 0, 0)):
    """A солнце, B снежинка, C горы, D луна: светящиеся полосы в плоскости XZ"""
    M = Tm(c, rot)
    def put(bm): bm.transform(M @ Matrix.Diagonal((s, t, s, 1))); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); G(bm, tag=tag)
    def ln(x0, z0, x1, z1, w=.17):
        L = math.hypot(x1 - x0, z1 - z0); d = V(((x1 - x0) / L, 0, (z1 - z0) / L)); n = V((-d.z, 0, d.x)); a, b = V((x0, 0, z0)), V((x1, 0, z1)); P = [a - d * w * .45, a + n * w / 2, b + n * w / 2, b + d * w * .45, b - n * w / 2, a - n * w / 2]; put(prism([(p.x, p.z) for p in P], 1, 0))
    if kind == "A":
        put(prism([(.40 * math.cos(PI * k / 7), .40 * math.sin(PI * k / 7)) for k in range(14)], 1, 0)); [ln(.60 * math.cos(a), .60 * math.sin(a), .95 * math.cos(a), .95 * math.sin(a), .19) for a in [PI * k / 4 for k in range(8)]]
    if kind == "B":
        for k in range(6):
            a = PI * k / 3 + PI2; ln(.09 * math.cos(a), .09 * math.sin(a), .96 * math.cos(a), .96 * math.sin(a), .15); b = (.56 * math.cos(a), .56 * math.sin(a)); [ln(b[0], b[1], b[0] + .33 * math.cos(a + q * .85), b[1] + .33 * math.sin(a + q * .85), .13) for q in (-1, 1)]
    if kind == "C":
        put(prism([(-1.0, -.60), (-.38, .55), (-.05, -.03), (.10, .20), (.32, -.12), (.1, -.42), (-.18, -.02), (-.38, .20), (-.72, -.42), (.1, -.42), (.1, -.60)], 1, 0)); put(prism([(.22, -.60), (.42, .22), (1.0, -.60)], 1, 0)) if False else [ln(*q) for q in ((.06, -.08, .42, .30), (.42, .30, .98, -.50), (.12, -.53, .98, -.53))]
    if kind == "D":
        O_ = [(math.cos(a) * .9, math.sin(a) * .9) for a in [R(48 + 264 * k / 16) for k in range(17)]]; I_ = [(.42 + math.cos(a) * .70, math.sin(a) * .70) for a in [R(74 + 212 * k / 16) for k in range(17)]]
        for q in range(16): put(prism([O_[q], O_[q + 1], I_[q + 1], I_[q]], 1, 0))
        [ln(.44 + .17 * math.cos(a), .17 * math.sin(a), .44 - .17 * math.cos(a), -.17 * math.sin(a), .09) for a in (0, PI2)]
def runestone(i):
    k_ = "ABCD"[i]; item("RuneStone" + k_, 1024, note="Рунный камень", smooth=34); q = random.Random(i + 3); H = 9.2 + i * .5; W, D = 4.5, 2.5; ln_ = (.25, -.2, .15, -.3)[i]; n = 10
    base = [(-1, -.5), (-.72, -1), (0, -1.04), (.72, -1), (1, -.5), (1, .55), (.6, 1), (0, 1.1), (-.6, 1), (-1, .55)]
    def sec(kw, z, dx=0, tilt=0, e=.05): return [(dx + W / 2 * kw * x * (1 + q.uniform(-e, e)), D / 2 * (kw * .4 + .6) * y, z + tilt * x + q.uniform(-e, e) * 1.6) for x, y in base]
    def face(k):
        x, z = k.P[:, 0] - .0, k.P[:, 2] - 5.2; f = k.N[:, 1] < -.55; r = np.hypot(x, z); g = np.abs(np.arctan2(x, z)) / PI
        k.over(cool(k.col), sm(1.95, 1.8, r) * f * .35); d = np.minimum(np.abs(r - 1.95), np.where(np.abs(x) < 1.75, np.minimum(np.abs(z + 2.75), np.abs(z - 2.5)), 9)); a = (np.arctan2(x, z) / (2 * PI) * 24) % 1 - .5; d = np.where(np.abs(r - 2.2) < .22, np.minimum(d, np.abs(a) * 2 * PI * 2.2 / 24), d)
        zz = z + 3.35; t = np.abs(((x / 1.15) % 1) * 2 - 1); d = np.where((np.abs(zz) < .5) & (np.abs(x) < 1.8), np.minimum(d, np.abs(zz / .5 - (t * 2 - 1)) * .28), d); d = np.where(np.abs(x) < 1.75, np.minimum(d, np.abs(z + 3.95)), d)
        for s in (0,): u = (z * 1.6) % 1; d = np.where((np.abs(np.abs(x) - 1.72) < .16) & (r > 2.5) & (z < 2.4) & (z > -2.7), np.minimum(d, np.abs(u - .5) / 1.6), d)
        k.over(cool(cool(k.col)), sm(.10, .05, d) * f * .85); k.over(lite(k.col), sm(.10, .14, d) * sm(.24, .17, d) * f * .5); k.over(MOSS_, sm(.25, .5, fbm(k.P, .7, 15)) * sm(4.5, 1.2, k.P[:, 2]) * .55)
    bm = loft([sec(1.16, -.9), sec(1.10, .9), sec(1.02, 3.0), sec(.97, H * .56), sec(.92, H * .74, .05), sec(.78, H * .90, ln_ * .5, .22 * (1 if i % 2 else -1)), sec(.46, H, ln_, .3 * (1 if i % 2 else -1))], .13); c = bm.copy(); add((ROCK, ROCK3, ROCK2, ROCK)[i], bm, kind="rock0", fn=seq(rk(1.0, 2.6, .64), face), dens=1.25); cap(c, .55, .5, .1, i + 1, H * .7); c.free()
    add(ROCK2 * .8, lathe([(0, -.1), (1.52, -.1), (1.52, .12), (1.38, .2), (0, .17)], 20), (0, -1.18, 5.2), (PI2, 0, 0), kind="matte", fn=lambda k: (k.shadow(sm(1.4, 1.3, np.hypot(k.L[:, 0], k.L[:, 1])) * .5), k.shadow(sm(0, .6, fbm(k.P, 1.5, 3)) * .4))); glyph(k_, (0, -1.43, 5.2), 1.22)
    for j in range(3): a = q.uniform(-.6, .6) + (PI, 0, -1.9)[j]; stone((.95, .8, .75), (3.0 * math.cos(a), 2.1 * math.sin(a), .2), (.1, .2, a), i * 4 + j, 14, (ROCK2, ROCK3)[j % 2], h=.26, S=1.1, z=.3)
    foot([(-2.4, -1.5, 1.9, .8), (2.2, -1.6, 2.0, .7), (1.7, 1.9, 2.0, .9), (-1.9, 1.8, 2.0, .8)], i * 3); solid(0, 0, H / 2 - .4, W * 1.02, D, H + .4)
MOSS_ = C(112, 158, 116)
def RuneStoneA(): runestone(0)
def RuneStoneB(): runestone(1)
def RuneStoneC(): runestone(2)
def RuneStoneD(): runestone(3)
def runesign(i):
    k_ = "ABCD"[i]; item("RuneSign" + k_, 512, note="Табличка с руной", smooth=34)
    def f(k): d = np.abs(np.maximum(np.abs(k.P[:, 0]), np.abs(k.P[:, 2] - 1.3)) - 1.06); m = k.N[:, 1] < -.5; k.over(cool(cool(k.col)), sm(.07, .03, d) * m * .8); k.over(lite(k.col), sm(.08, .1, d) * sm(.18, .13, d) * m * .5); k.over(cool(k.col), sm(1.05, .7, np.hypot(k.P[:, 0], k.P[:, 2] - 1.3)) * m * .35)
    hew(C(120, 112, 158), (2.6, .5, 2.6), (0, 0, 1.3), seed=i + 11, S=1.9, snow=.9, z=.01, fn=f, bev=.12, j=.02); glyph(k_, (0, -.32, 1.3), .88, t=.16)
def RuneSignA(): runesign(0)
def RuneSignB(): runesign(1)
def RuneSignC(): runesign(2)
def RuneSignD(): runesign(3)
def RuneAltar():
    item("RuneAltar", 1024, note="Алтарь рун", smooth=34)
    def steps(R0, R1):
        def f(k):
            r = np.hypot(k.P[:, 0], k.P[:, 1]); a = np.arctan2(k.P[:, 1], k.P[:, 0]) / (2 * PI) * 12 + 12.5; i = np.floor(a); t = a - i; e = np.minimum(t, 1 - t) * 2 * PI * r / 12; k.shadow(_h1(i + R0) * .3); k.glow((1 - _h1(i + R0)) * .25); rk(.5, 2.2, .97)(k); k.over(cool(cool(cool(k.col))), sm(.11, .04, e) * .85); k.over(cool(k.col), line(r - R1, .12) * (k.N[:, 2] > .6) * .8)
            k.over(SNOWB, sm(.05, .3, fbm(k.P, .38, 4) + sm(R1, R0, r) * .22 - .16) * (k.N[:, 2] > .6)); k.over(SNOWC, sm(.2, .5, fbm(k.P, .38, 4) + sm(R1, R0, r) * .22 - .16) * (k.N[:, 2] > .6))
        return f
    add(ROCK2, lathe([(6.35, -.6), (6.25, .55), (6.05, .72), (0, .72)], 12), kind="rock0", fn=steps(6.2, 5.3)); add(ROCK3, lathe([(4.7, .5), (4.6, 1.32), (4.42, 1.5), (0, 1.5)], 12), kind="rock0", fn=steps(4.6, 3.0)); G(torus(3.7, .1, 32, 4), (0, 0, 1.53), (PI2, 0, 0), tag="Blue")
    hew(ROCK3, (3.9, 2.0, 2.4), (0, .4, 2.6), seed=3, snow=.95, z=.01, fn=lambda k: notches(k, -1.75, 1.75, 1.9, 2.5, 6)); hew(ROCK2, (5.2, 3.1, .7), (0, .4, 4.0), seed=4, snow=.96, z=.01, S=2.4)
    for i in range(4): G(prism([(-.12, -.2), (.12, -.2), (.12, .2), (-.12, .2)], .2, 0), (-1.2 + i * .8, -.62, 3.15), tag="Blue")
    for x, y, h in ((-2.1, .9, .75), (-1.65, 1.25, .5), (2.05, 1.1, .85), (1.6, .55, .45), (-2.0, -.4, .4)):
        add(CREAM, lathe([(0, 0), (.24, 0), (.22, .08), (.17, .12), (.16, h), (0, h + .02)], 8), (x, y, 4.33), kind="cream", dens=.7); G(lathe([(0, 0), (.09, .1), (0, .38)], 6), (x, y, 4.36 + h), tag="Ember")
    for s in (-1, 1):
        for y, h, sd in ((3.5, 4.4, 1), (-4.3, 2.6, 2)): x = s * (4.1 if y > 0 else 4.2); hew(ROCK, (1.2, 1.1, h), (x, y, h / 2 + .4), (0, 0, s * .5), sd + (s > 0) * 4, h=.4, z=.01); shard((x, y, h + .3), (s * .1, 0, 1), .3, 1.3, sd + 5, tag="Blue"); shard((x + .3 * s, y + .2, h + .2), (s * .5, .2, 1), .2, .8, sd + 9, C(120, 190, 250)); solid(x, y, h / 2 + .4, 1.3, 1.2, h)
    foot([(-6.4, -2.6, 2.4, .7), (6.2, -3.4, 2.5, .8), (6.3, 2.6, 2.6, .9), (-6.2, 3.2, 2.6, .9), (0, 7.0, 3.2, .9)], 4); solid(0, 0, .3, 11.6, 11.6, .85); solid(0, 0, 1.1, 8.2, 8.2, .8); solid(0, .4, 2.9, 5.0, 3.0, 2.9)
def RuneWall():
    item("RuneWall", 1024, note="Стена с подсказкой", smooth=34)
    for i, (x, h) in enumerate(((-4.85, 6.6), (-1.6, 7.6), (1.6, 7.2), (4.85, 6.1))):
        def f(k, x=x, n=i + 1):
            u, z = k.P[:, 0] - x, k.P[:, 2]; m = k.N[:, 1] < -.5; k.over(cool(k.col), sm(1.5, 1.35, np.maximum(np.abs(u), np.abs(z - 3.4))) * m * .55); d = np.abs(np.maximum(np.abs(u), np.abs(z - 3.4)) - 1.52); j = np.round(np.clip(u / .42 + (n - 1) / 2, 0, n - 1)) - (n - 1) / 2; e = np.maximum(np.abs(u - j * .42), np.abs(z - 5.45) - .28); d = np.minimum(d, np.maximum(e, 0))
            k.over(cool(cool(cool(k.col))), sm(.10, .04, d) * m * .9); k.over(lite(k.col), sm(.1, .13, d) * sm(.24, .17, d) * m * .5)
        hew((ROCK, ROCK3, ROCK2, ROCK)[i], (3.25, 1.9, h + .6), (x, .75, h / 2 - .3), seed=i + 5, S=2.3, h=.6, fn=f, j=.02, dens=1.2)
    hew(ROCK2, (15.6, 3.2, 1.2), (0, .55, .2), seed=9, S=2.2); hew(ROCK3, (2.1, 2.0, 4.4), (-7.7, 1.0, 1.7), (0, -.12, .2), 21, h=.5); hew(ROCK2, (2.0, 1.8, 3.4), (7.6, 1.1, 1.2), (0, .2, -.2), 22, h=.45)
    for x, y, z, d, L in ((-3.2, .2, 7.0, (-.2, -.5, 1), 1.5), (3.3, .2, 6.4, (.3, -.4, 1), 1.7), (0, .1, 7.2, (0, -.6, 1), 1.2)): shard((x, y, z - .5), d, .28, L, int(x * 3) + 20, tag="Blue"); shard((x + .3, y + .1, z - .5), (d[0] + .5, d[1], 1), .22, L * .7, int(x * 3) + 30, C(120, 190, 250))
    foot([(-7.6, -.8, 2.4, 1.0), (7.4, -.8, 2.4, .9), (-3.2, 3.0, 3.0, 1.3), (3.4, 3.0, 3.2, 1.3), (0, -1.6, 2.6, .5)], 6); solid(0, .7, 3.3, 13.2, 1.9, 7.4); solid(0, .55, .2, 17, 3.2, 1.2)

# ---------------------------------------------------------------- бункер
def inroom(k): x, y, z = k.P.T; return ((np.abs(x) < 10.15) & (y > -7.2) & (y < 8.55) & (z < 11.3)) * 1.0
def Bunker():
    item("Bunker", 2048, note="Старый бункер: бетон, снег, мачта", smooth=30); F = conc(inner=inroom)
    for s in (-1, 1):
        bx(CONC, (2.4, 17.8, 12.2), (s * 11.2, 1.6, 5.2), r=.25, fn=F, kind="matte"); solid(s * 11.2, 1.6, 5.2, 2.4, 17.8, 12.2)
        P = [(5.0, -10.0), (9.2, -10.7), (14.2, -10.2), (14.2, -7.0), (5.0, -7.0)]; add(CONC, loft([[(s * x * (1 + .012 * w), y - w * .12 * (y < -8), z) for x, y in P] for z, w in ((-1, 3), (1, 2.6), (12.4, 0))], .22), kind="matte", fn=F); solid(s * 9.6, -8.6, 5.8, 9.2, 3.4, 13)
        add(CONC, loft([[(s * 14, y, z) for y, z in ((-10.0, -1), (-7.6, -1), (-7.6, 11.2), (-10.0, 11.2))], [(s * 17.4, y, z) for y, z in ((-11.9, -1), (-9.6, -1), (-9.6, 7.6), (-11.9, 7.6))], [(s * 20.4, y, z) for y, z in ((-13.8, -1), (-11.5, -1), (-11.5, 3.4), (-13.8, 3.4))]], .22), kind="matte", fn=F); solid(s * 17.2, -10.8, 2.6, 6.6, 2.4, 7, (0, 0, s * -.55))
        bx(HAZ, (.95, 3.7, 9.9), (s * 5.45, -8.9, 4.7), r=.1, fn=lambda k, s=s: stripes(k, k.P[:, 2] + s * k.P[:, 0] + k.P[:, 1] * .6), kind="matte")
        for i in range(12): r, j = divmod(i, 5) if i < 5 else ((1, i - 5) if i < 9 else (2, i - 9)); bag(s * (8.6 + j * 2.45 + r * 1.2), -14.2 + .5 * math.sin(j * 1.3) - .3 * j * .4, .35 + r * .82, s * .12 * j + (.1 if i % 2 else -.1), 1.0, i)
        solid(s * 13.4, -14.4, 1.0, 11.6, 1.8, 2.4)
        # фонарь в клетке
        rod((s * 7.6, -10.4, 11.0), (s * 7.6, -11.9, 11.0), .16); add(IRON, lathe([(0, .1), (.75, 0), (.8, .12), (.3, .6), (0, .65)], 12), (s * 7.6, -11.9, 10.6), kind="matte", fn=iron_fn); G(lathe([(0, -.75), (.36, -.55), (.42, -.1), (.3, .1), (0, .1)], 9), (s * 7.6, -11.9, 10.6), tag="Ember")
        for a in range(4): lath(IRON, [(s * 7.6 + .5 * math.cos(a * PI2), -11.9 + .5 * math.sin(a * PI2), 10.65), (s * 7.6 + .52 * math.cos(a * PI2), -11.9 + .52 * math.sin(a * PI2), 10.0), (s * 7.6, -11.9, 9.65)], .05, 4, 2, iron_fn, "matte", .5)
    add(CONC, loft([[(-14.2, y, z), (-9.2, y - .5 * (y < -9), z), (9.2, y - .5 * (y < -9), z), (14.2, y, z), (14.2, -7.2, z), (-14.2, -7.2, z)] for z, y in ((9.75, -10.1), (13.3, -9.8), (13.9, -9.3))], .22), kind="matte", fn=F); solid(0, -8.6, 11.8, 28.4, 3.2, 4.2)
    bx(HAZ, (12.0, 3.75, .95), (0, -8.95, 10.05), r=.1, fn=lambda k: stripes(k, k.P[:, 0] + k.P[:, 2]), kind="matte")
    bx(CONC, (24.8, 2.2, 12.2), (0, 9.6, 5.2), r=.25, fn=F, kind="matte"); solid(0, 9.6, 5.2, 24.8, 2.2, 12.2); bx(CONC, (24.6, 18.6, 1.9), (0, 1.4, 12.0), r=.3, fn=F, kind="matte"); solid(0, 1.4, 12.0, 24.8, 18.8, 2)
    # эмблема: щит со снежинкой
    add(OLIVE, prism([(-2.0, 1.5), (2.0, 1.5), (2.0, -.2), (0, -1.9), (-2.0, -.2)], .35, .1), (0, -10.62, 12.1), kind="matte", fn=lambda k: (k.over(CREAM, line(np.maximum(np.maximum(np.abs(k.L[:, 0]) - 1.72, k.L[:, 2] - 1.22), (np.abs(k.L[:, 0]) * .62 - k.L[:, 2] * .72 - .98)), .07) * .9), k.shadow(sm(0, .6, fbm(k.P, .9, 4)) * .3), k.over(C(150, 104, 92), sm(.4, .6, fbm(k.P, 1.4, 8)) * .7))); snowflake((0, -10.88, 12.2), .95, CREAM, .16)
    # снежный холм, сосны, камни
    drift((0, 1.8, 12.7), 12.7, 9.6, 4.4, 3, 22, 7, -.6, .0); drift((-7.6, -8.3, 13.7), 5.6, 1.25, 1.1, 5, 12, 4, -.3, 0); drift((7.0, -8.3, 13.7), 6.0, 1.25, 1.2, 6, 12, 4, -.3, 0); pine(9.6, 5.0, 14.0, 8.2, 2); pine(-11.0, 7.4, 13.0, 6.4, 5); pine(-3.0, 7.8, 15.0, 5.4, 8)
    icicles(-13.4, -7.0, -10.4, 9.9, 6, 3, 0, .5, 1.6); icicles(7.0, 13.4, -10.4, 9.9, 6, 4, 0, .5, 1.6)
    stone((2.6, 2.2, 2.0), (-19.0, -8.6, .5), (.1, .1, .4), 5, 18, ROCK3, h=.5); stone((2.4, 2.0, 2.2), (18.6, -8.0, .5), (.1, -.1, 1), 8, 18, ROCK2, h=.5)
    # вентиляция и мачта
    with fr((5.4, -2.0, 14.6)):
        add(STEEL, lathe([(0, 0), (1.25, 0), (1.25, .35), (.95, .5), (.95, 4.6), (0, 4.6)], 14), kind="matte", fn=seq(rusty(RUST, .45), lambda k: k.over(HAZ, line(k.L[:, 2] - 3.4, .5) * .9))); add(IRON, lathe([(.7, 4.6), (1.5, 4.5), (1.75, 4.9), (1.2, 5.6), (.3, 6.0), (0, 6.0)], 14), kind="matte", fn=seq(iron_fn, top_snow(.7, .8))); puff((0, 0, 5.85), .8, .5)
    rod((-6.6, -3.0, 13.0), (-6.6, -3.0, 25.6), .24, STEEL, 7, rusty(RUST, .5))
    for z, w in ((19.0, 3.0), (21.4, 2.3), (23.6, 1.5)): rod((-6.6 - w, -3, z), (-6.6 + w, -3, z), .12, STEEL, 5); [rod((-6.6 + s * w, -3, z - .5), (-6.6 + s * w, -3, z + .5), .09, STEEL, 4) for s in (-1, 1)]
    G(ball(.36, 9, 5), (-6.6, -3, 25.9), tag="Ember"); [rope((-6.6, -3, 22.6), p, .06) for p in ((-12.4, -8.6, 13.6), (-12, 3.0, 14.2), (-.4, -8.4, 13.8))]
    foot([(-15.0, -5.6, 3.6, 2.4), (15.2, -5.6, 3.8, 2.4), (-14.6, 5.0, 3.2, 1.9), (14.8, 5.2, 3.2, 1.8), (-9, 12.6, 4.6, 1.9), (9.4, 12.8, 4.4, 1.8), (-20.8, -12.4, 2.4, 1.1), (20.8, -12.4, 2.4, 1.1)], 5)
def shelf_can(x, y, z, c, s=.75): can((x, y, z), s, c)
def BunkerRoom():
    item("BunkerRoom", 1024, note="Старый бункер: комната")
    def floor(k):
        x, y, z = k.P.T; k.shadow(sm(0, .7, fbm(k.P, .35, 4)) * .4); e = np.minimum(np.abs(((x / 4) % 1) - .5), np.abs(((y / 4) % 1) - .5)) * 4; k.over(cool(cool(k.col)), sm(.1, .04, e) * .7); k.over(C(84, 74, 96), sm(.0, .3, fbm(k.P, .5, 9) - .28) * .6); k.over(SNOWB, sm(-4.6, -7.4, y + 1.6 * fbm(k.P, .5, 6)) * .95); k.over(HAZ, line(y + 6.0, .22) * (np.abs(x) < 6) * sm(.4, .3, fbm(k.P, .9, 3)) * .9)
    bx(CONCD, (20.2, 17.4, 1.0), (0, .3, -.1), r=.08, fn=floor, kind="matte"); solid(0, .3, -.1, 20.2, 17.4, 1.0)
    for y in (-4.4, .8, 6.0): bx(OLIVE * .8, (20, .5, .7), (0, y, 10.75), r=.06, fn=rusty(RUST, .5), kind="matte", dens=.7)
    for x in (-8.9, -8.2): rod((x, -6.6, 10.0), (x, 8.2, 10.0), .22, (STEEL, C(196, 82, 66))[x > -8.5], 7, rusty(RUST, .55))
    lantern((0, 1.2, 8.4), 1.1, .8)
    # дизель: зелёный корпус, решётка, приборы, выхлоп
    with fr((-6.6, 6.4, .4)):
        bx(IRON, (6.0, 2.7, .4), (0, 0, .2), fn=iron_fn, kind="matte")
        def die(k): f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(DARK, box2(x, z, .9, -.1, 1.3, .85) * f); k.over(STEEL, box2(x, z, .9, -.1, 1.22, .77) * f * line((x * 3.2) % 1 - .5, .42)); [(k.over(CREAM, sm(.36, .32, np.hypot(x - u, z - .35)) * f), k.over(TRED_, line((x - u) * .7 - (z - .35) * .7, .05) * (np.hypot(x - u, z - .35) < .3) * f)) for u in (-1.9, -1.0)]; k.over(CREAM, line(z + 1.1, .1) * f * .9); rusty(RUST, .48)(k)
        bx(OLIVE, (5.2, 2.5, 2.7), (0, 0, 1.75), r=.2, fn=die, kind="candy", dens=1.4); add(C(196, 82, 66), lathe([(0, 0), (.85, 0), (.95, .1), (.95, 1.9), (.85, 2.0), (0, 2.0)], 14), (.4, 0, 3.9), (0, PI2, 0), kind="matte", fn=iron_fn); add(IRON, torus(1.0, .2, 18, 7), (2.75, 0, 1.9), (0, 0, PI2), kind="matte", fn=iron_fn)
        for i in range(3): add(STEEL, lathe([(0, 0), (.36, 0), (.36, .7), (.22, .8), (0, .8)], 9), (-2.0 + i * .8, .1, 3.05), kind="matte", fn=iron_fn, dens=.7)
        lath(STEEL, [(-2.1, .7, 3.1), (-2.1, .9, 4.6), (-2.1, 1.4, 5.8), (-2.1, 1.9, 7.2)], .26, 8, 3, rusty(RUST, .4), "matte"); solid(0, 0, 1.8, 6, 2.7, 3.6)
    # стол с рацией, полка
    with fr((6.4, 6.7, 0)):
        bx(WOODL, (6.4, 2.9, .36), (0, 0, 3.46), fn=boards(.95, 0, 1), dens=1.1); [bx(OLIVE * .85, (.34, 2.4, 3.0), (s * 2.7, 0, 1.8), r=.05, fn=iron_fn, kind="matte") for s in (-1, 1)]; bx(OLIVE * .85, (5.4, .3, 1.1), (0, 1.0, 2.5), r=.05, fn=iron_fn, kind="matte")
        def radio(k): f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; [k.over(CREAM, sm(.2, .16, np.hypot(x - u, z - v)) * f) for u, v in ((.95, .4), (.95, -.15), (1.4, .4), (1.4, -.15))]; k.over(DARK, box2(x, z, 1.17, -.65, .4, .16) * f); k.over(DARK, line((x * 4) % 1 - .5, .3) * box2(x, z, 1.17, -.65, .4, .16) * f)
        bx(OLIVE, (3.6, 1.1, 2.0), (-.2, .75, 4.64), r=.12, fn=radio, kind="matte", dens=1.6); bx(DARK, (2.1, .12, 1.5), (-.8, .2, 4.72), r=.05, kind="matte"); G(rbox(1.85, .1, 1.25, .1), (-.8, .12, 4.72), tag="Teal"); rod((1.2, .9, 5.6), (1.5, .9, 8.2), .05, STEEL, 4); solid(0, 0, 2.0, 6.4, 2.9, 3.2); solid(-.2, .75, 4.6, 3.6, 1.1, 2.0)
        bx(WOODL, (6.0, 1.2, .25), (0, 1.1, 7.6), fn=boards(9, 0, 1, joint=0)); [shelf_can(-2.4 + i * .8, 1.0, 7.72, (RED, GOLD, BLUE, GREEN, CREAM * .9, ORANGE, RED)[i], .8) for i in range(7)]
    # койка у стены
    with fr((-8.4, -1.4, .4)):
        for z in (1.5, 5.2):
            bx(OLIVE * .85, (2.9, 6.8, .25), (0, 0, z), r=.05, fn=iron_fn, kind="matte"); bx(C(150, 160, 190), (2.7, 6.5, .55), (0, 0, z + .4), r=.22, fn=cloth(CREAM, .9, 1), kind="matte"); bx(CREAM, (2.2, 1.4, .5), (0, 2.4, z + .85), r=.2, fn=cloth(), kind="felt"); bx(C(178, 80, 72) if z < 3 else OLIVE, (2.9, 3.6, .5), (0, -1.3, z + .62), r=.2, fn=cloth(CREAM, 3.5, 1), kind="matte")
        for sx in (-1, 1):
            for sy in (-1, 1): bx(OLIVE * .85, (.28, .28, 7.0), (sx * 1.45, sy * 3.4, 3.5), r=.05, fn=iron_fn, kind="matte", dens=.7)
        solid(0, 0, 1.2, 3, 6.9, 2.4); solid(0, 0, 5.4, 3, 6.9, .9)
    # карта и плакат на стене
    def mapf(k): u, v = k.L[:, 1], k.L[:, 2]; k.over(C(150, 196, 214), sm(.0, .12, fbm(np.stack([u, v, u * 0], 1), .55, 5))); k.over(WHITE, sm(.15, .25, fbm(np.stack([u, v, u * 0], 1), .6, 11))); k.over(TRED_, line(v - .35 * np.sin(u * 1.5) - .1, .06) * (np.sin(u * 14) > -.2) * .9); k.over(C(196, 160, 110), sm(2.15, 2.3, np.abs(u))); k.over(TRED_, sm(.18, .13, np.hypot(u - 1.6, v - .45)))
    bx(CREAM, (.12, 4.6, 3.2), (9.92, .2, 7.3), r=.02, fn=mapf, kind="matte", dens=1.6); barrel((8.3, 3.2, .4), .95, C(196, 82, 66)); solid(8.3, 3.2, 1.8, 2.0, 2.0, 2.8); crate((-8.8, 3.6, .4), 1.9, .15, OLIVE * 1.1); solid(-8.8, 3.6, 1.3, 1.9, 1.9, 1.9)
TRED_ = C(220, 62, 58)
def BunkerDoor():
    item("BunkerDoor", 1024, note="Дверь бункера: три колеса с цифрами встают на панель", smooth=34); STE = C(116, 132, 158)
    def plate(k):
        x, z = k.P[:, 0], k.P[:, 2]; f = np.abs(k.N[:, 1]) > .6; n = fbm(k.P, .5, 4); k.shadow(sm(0, .7, n) * .35); k.glow(sm(0, -.7, n) * .3); d = np.minimum(np.abs(np.abs(x) - 3.2), np.abs(np.abs(z - 4.7) - 2.95)); k.over(cool(cool(k.col)), sm(.09, .04, d) * f * .8); k.over(HAZ, line(np.maximum(np.abs(x) - 4.35, np.abs(z - 4.7) - 4.1), .16) * f * sm(.35, .25, fbm(k.P, .8, 7)) * .9)
        s = noise(np.stack([x * 1.5, k.P[:, 1], z * .14], 1), 1.0, 9); k.over(C(176, 100, 78), sm(.4, .7, s) * .55); k.over(C(176, 100, 78), sm(.34, .5, fbm(k.P, .8, 12)) * .8); k.over(SNOWB, sm(1.3, .2, z - .8 * fbm(k.P, .6, 3)) * .9)
    bx(STE, (9.95, .9, 9.4), (0, 0, 4.7), r=.18, fn=plate, kind="matte", dens=1.3)
    for z in (.95, 8.45): bx(C(84, 94, 126), (9.2, 1.25, .9), (0, 0, z), r=.12, fn=iron_fn, kind="matte")
    for s in (-1, 1): bx(C(84, 94, 126), (.85, 1.25, 6.6), (s * 4.15, 0, 4.7), r=.12, fn=iron_fn, kind="matte"); [add(BRASS, lathe([(.24, 0), (.2, .14), (0, .2)], 7), (s * 4.15, -.62, z), (PI2, 0, 0), kind="candy", dens=.6) for z in (1.9, 3.3, 4.7, 6.1, 7.5)]; bx(IRON, (1.9, .5, .7), (s * 2.75, -.6, 6.0), r=.1, fn=iron_fn, kind="matte")
    add(C(84, 94, 126), lathe([(0, 0), (1.0, 0), (.9, .3), (.5, .42), (0, .42)], 14), (0, -.42, 6.0), (PI2, 0, 0), kind="matte", fn=iron_fn); valve((0, -1.12, 6.0), 1.5); [bar((-1.45 * math.cos(a), -1.12, 6 - 1.45 * math.sin(a)), (1.45 * math.cos(a), -1.12, 6 + 1.45 * math.sin(a)), .2, .2, TRED_, lambda k: None, .03, .6, "candy") for a in (.4 + PI / 4,)]; rod((0, -.7, 6), (0, -1.2, 6), .3, STEEL, 9)
    bx(HAZ, (5.1, .5, 2.05), (0, -.5, 2.9), r=.12, fn=lambda k: stripes(k, k.P[:, 0] + k.P[:, 2], .9), kind="matte"); bx(C(58, 60, 88), (4.55, .4, 1.55), (0, -.63, 2.9), r=.08, kind="matte"); solid(0, 0, 4.7, 9.95, 1.2, 9.4)

# ---------------------------------------------------------------- святилище
def ashlar(sz=2.6, inside=False):
    """стена из камней: шов, скол, иней; внутри без снега"""
    A_ = stone_fn(sz, 1.7)
    def f(k): A_(k); k.over(lite(k.col), sm(.1, .7, fbm(k.P, .5, 4)) * .25); k.over(cool(k.col), sm(-.1, -.7, fbm(k.P, .5, 4)) * .35); (k.over(FROST, sm(.1, .5, noise(k.P, .7, 6)) * .3) if inside else (k.over(SNOWB, sm(.6, .72, k.N[:, 2] + .3 * fbm(k.P, .8, 5))), k.over(SNOWB, sm(1.1, -.2, k.P[:, 2] - .9 * fbm(k.P, .5, 5)) * .9)))
    return f
def Shrine():
    item("Shrine", 2048, note="Замёрзшее святилище", smooth=32); inside = lambda k: ((np.abs(k.P[:, 0]) < 6.9) & (k.P[:, 1] > -3) & (k.P[:, 1] < 8) & (k.P[:, 2] < 12.2)) * 1.0
    def wall(k):
        m = inside(k); a, b = k.col.copy(), None; ashlar(2.6)(k); o = k.col.copy(); k.col = a; ashlar(2.6, True)(k); k.col = mix(o, k.col, m); k.over(C(110, 190, 240), m * sm(9, 2, np.hypot(k.P[:, 1] - 4, k.P[:, 2] - 3)) * .28)
        f = k.N[:, 1] < -.5; x, z = k.P[:, 0], k.P[:, 2]; r = np.hypot(x, z - 7.6); d = np.minimum(np.abs(r - 3.0), np.abs(r - 2.6)); k.over(cool(cool(k.col)), sm(.12, .05, d) * f * m * .8)
    bx(ROCK, (3.0, 11.6, 12.4), (-8.1, 3.6, 5.8), r=.2, fn=wall, kind="matte"); bx(ROCK, (3.0, 11.6, 12.4), (8.1, 3.6, 5.8), r=.2, fn=wall, kind="matte"); bx(ROCK, (19.0, 2.7, 12.6), (0, 9.2, 5.9), r=.2, fn=wall, kind="matte"); [solid(s * 8.1, 3.6, 5.8, 3, 11.6, 12.4) for s in (-1, 1)]; solid(0, 9.2, 5.9, 19, 2.7, 12.6)
    hew(ROCK2, (19.6, 15.6, 1.7), (0, 3.3, 12.8), seed=12, S=3.6, snow=.7, z=.01, bev=.25, j=.012); solid(0, 3.3, 12.8, 19.6, 15.6, 1.7)
    def flr(k): x, y = k.P[:, 0], k.P[:, 1]; stone_fn(3.0, 3.0)(k) if False else None; u, v = (x / 2.8 + 20.5) % 1, (y / 2.8 + 20.2) % 1; e = np.minimum(np.minimum(u, 1 - u), np.minimum(v, 1 - v)) * 2.8; h = _h1(np.floor(x / 2.8 + 20.5) * 3 + np.floor(y / 2.8 + 20.2) * 7); k.shadow(h * .3); k.over(cool(cool(k.col)), sm(.12, .04, e) * .8); k.over(FROST, sm(0, .5, fbm(k.P, .4, 3)) * .5); k.over(SNOWB, np.clip(sm(-2.5, -6.0, y + 1.4 * fbm(k.P, .5, 7)) + sm(9.4, 10.4, np.abs(x)), 0, 1))
    bx(ROCK3, (21.6, 16.6, 1.6), (0, 1.8, -.2), r=.2, fn=flr, kind="matte"); solid(0, 1.8, -.2, 21.6, 16.6, 1.6); hew(ROCK2, (15, 3.2, 1.0), (0, -7.6, -.2), seed=31, S=2.6, j=.015); solid(0, -7.6, -.2, 15, 3.2, 1.0)
    for s in (-1, 1):
        for i in range(5): w = 4.3 - i * .13; hew((ROCK, ROCK2, ROCK3, ROCK2, ROCK)[i], (w, w, 2.66), (s * 8.4, -4, 1.3 + i * 2.6), (0, 0, .03 * (-1) ** i), i + (s > 0) * 7, 2.4, .8, fn=(lambda k, s=s, i=i: notches(k, s * 8.4 - 1.7, s * 8.4 + 1.7, .4 + i * 2.6 + .5, .4 + i * 2.6 + 1.5, 4)) if i in (1, 3) else None, j=.018)
        hew(ROCK3, (5.4, 5.4, 1.1), (s * 8.4, -4, 14.0), seed=3 + s, h=.6, S=2.6); solid(s * 8.4, -4, 7, 4.3, 4.3, 14.5)
        glyph("B", (s * 8.4, -6.28, 6.9), .85); shard((s * 10.4, -5.4, -.3), (s * .5, -.3, 1), .8, 5.4, 4 + s, C(120, 196, 250)); shard((s * 11.4, -4.4, -.3), (s * .7, .1, 1), .6, 3.8, 9 + s, tag="Blue"); shard((s * 10.6, -3.0, -.3), (s * .4, .2, 1), .95, 7.4, 14 + s, C(150, 214, 252)); shard((s * 9.6, -6.6, -.3), (s * .2, -.5, 1), .5, 2.8, 19 + s, PALE)
    hew(ROCK, (22.4, 4.9, 3.4), (0, -4, 15.3), seed=9, S=3.2, snow=.75, fn=lambda k: notches(k, -10, 10, 14.9, 16.2, 18), j=.01); solid(0, -4, 15.6, 22.4, 4.9, 2.7)
    add(ROCK3, loft([[(x, y, 16.8) for x, y in ((-10.0, -6.2), (10.0, -6.2), (10.0, -1.9), (-10.0, -1.9))], [(x, y, 21.6) for x, y in ((-.7, -5.7), (.7, -5.7), (.7, -2.4), (-.7, -2.4))]], .25), kind="rock0", fn=seq(rk(.01, 2.6, .92), lambda k: (lambda r, f: (k.over(cool(cool(k.col)), sm(.13, .06, np.minimum(np.abs(r - 1.75), np.abs(k.P[:, 2] - 17.25))) * f * .85), k.over(cool(k.col), sm(1.7, 1.5, r) * f * .4)))(np.hypot(k.P[:, 0], k.P[:, 2] - 18.7), k.N[:, 1] < -.5))); glyph("B", (0, -6.25, 18.7), 1.3, t=.3)
    for s in (-1, 1):
        a = math.atan2(4.8, 9.3); L = math.hypot(9.3, 4.8)
        with fr((s * 5.25, -4.05, 19.25), (0, s * a, 0)): bx(ROCK2, (L + 1.2, 5.2, .7), (0, 0, .15), r=.15, fn=rk(.01, 2.4, .7), kind="rock0"); drift((0, .2, .45), L * .54, 2.7, 1.0, 5 + s, 14, 4, -.15, .1)
    drift((0, 4.2, 13.5), 10.4, 7.6, 2.6, 4, 18, 5, -.5, .1); icicles(-6.2, 6.2, -6.1, 14.3, 9, 4, 0, .6, 2.2); icicles(-10.6, -6.6, -6.5, 14.3, 4, 6, 0, .4, 1.2); icicles(6.6, 10.6, -6.5, 14.3, 4, 7, 0, .4, 1.2)
    # алтарь внутри
    hew(ROCK2, (5.2, 2.6, 2.4), (0, 5.8, 1.8), seed=14, snow=2, z=.01, fn=lambda k: notches(k, -2.3, 2.3, 1.4, 2.3, 7)); hew(ROCK3, (6.0, 3.2, .6), (0, 5.8, 3.2), seed=15, snow=2, z=.01); solid(0, 5.8, 1.9, 6, 3.2, 3.2)
    shard((0, 6.2, 3.4), (.05, 0, 1), .75, 3.6, 3, tag="Blue"); [shard((x, 6.2 + y, 3.4), (x * .3, y * .2 - .1, 1), .42, L, i + 40, C(120, 196, 250)) for i, (x, y, L) in enumerate(((-.8, .1, 2.2), (.8, .2, 2.5), (.35, -.5, 1.6), (-.4, -.5, 1.4)))]
    for s in (-1, 1): shard((s * 6.4, 7.6, .4), (-s * .3, -.2, 1), .55, 4.2, 50 + s, C(120, 196, 250)); shard((s * 5.6, 7.8, .4), (-s * .2, -.3, 1), .4, 2.6, 55 + s, tag="Blue")
    foot([(-11.6, 3.6, 3.4, 2.4), (11.6, 3.4, 3.4, 2.5), (-7.0, 11.6, 4.4, 2.1), (7.2, 11.7, 4.4, 2.2), (-12.6, -5.8, 3.0, 1.1), (12.6, -5.8, 3.0, 1.0)], 6)
def ShrineIceRim():
    item("ShrineIceRim", 256, note="Святилище: лёд вокруг проёма", smooth=28)      # остаётся, когда стена льда растаяла
    for i, (x, z, d, r, L) in enumerate(((-6.4, .4, (.25, -.3, 1), .5, 3.0), (6.4, .4, (-.2, -.35, 1), .55, 3.4), (-6.3, 13.2, (.3, -.1, -1), .5, 2.6), (6.3, 13.2, (-.35, -.1, -1), .45, 2.2), (-5.4, .4, (.1, -.5, 1), .35, 1.7), (5.5, .4, (.0, -.5, 1), .3, 1.5))): shard((x, -4.6, z), d, r, L, i + 3, (C(120, 196, 250), C(150, 214, 252))[i % 2])
def ShrineIce():
    item("ShrineIce", 1024, note="Стена льда: тает, когда горят все жаровни", smooth=26); q = random.Random(8)
    def wallf(k):
        x, y, z = k.P.T; icefn(3.4, .8)(k); r = np.hypot(x * .8, z - 6); k.over(DEEP, sm(6.5, 2.5, r) * .35); a = np.arctan2(z - 6, x) / (2 * PI); s = np.minimum(np.abs(((a * 9 + .12 * noise(k.P, .6, 3)) % 1) - .5) * r * .7, 9); k.over(WHITE, sm(.10, .03, s) * sm(1.2, 2.2, r) * sm(6.8, 3.5, r) * .6); k.over(WHITE, sm(.12, .04, np.abs(r - 2.6 - .4 * noise(k.P, .8, 5))) * .5)
    bm = loft([[(x * w + q.uniform(-.25, .25), y * d + q.uniform(-.2, .2), z) for x, y in ((-1, -.35), (-.6, -1), (-.1, -1.1), (.4, -.95), (1, -.4), (1, .5), (.4, 1), (-.4, 1), (-1, .5))] for w, d, z in ((6.9, 2.1, -.8), (6.8, 2.0, 1.6), (6.7, 1.6, 4.6), (6.75, 1.5, 7.6), (6.7, 1.4, 10.4), (6.6, 1.2, 12.9))], .2); add(ICE1, bm, kind="candy0", fn=wallf, dens=1.3)
    for i in range(9): x = -6 + i * 1.5; shard((x, -1.3 - .3 * (i % 2), -.4), (q.uniform(-.25, .25), -.35, 1), q.uniform(.55, .9), q.uniform(3.0, 6.6) * (1 - .3 * (i % 2)), i + 3, (C(120, 196, 250), PALE, C(150, 214, 252))[i % 3])
    for i in range(7): x = -5.4 + i * 1.8; shard((x, -1.0, 13.0), (q.uniform(-.15, .15), -.2, -1), q.uniform(.4, .65), q.uniform(2.0, 4.6), i + 30, (PALE, C(120, 196, 250))[i % 2])
    foot([(-4.6, -2.2, 2.8, .8), (4.8, -2.2, 2.8, .8), (0, -2.6, 2.6, .5)], 3); solid(0, 0, 6.2, 13.4, 3.4, 13.4)
def Brazier():
    item("Brazier", 512, note="Жаровня", smooth=34); DI = C(92, 90, 124)
    for i in range(3):
        a = 2 * PI * i / 3 + PI2; P = lambda r, z: (r * math.cos(a), r * math.sin(a), z); lath(DI, [P(1.95, .05), P(1.55, .25), P(1.0, 1.5), P(.85, 2.6), P(1.35, 3.5), P(1.75, 4.1)], .17, 7, 3, seq(iron_fn, frost(.7, .9)), "matte", 1.0); add(DI, ball(.27, 8, 5), P(1.95, .2), kind="matte", fn=iron_fn, dens=.7); add(DI, ball(.24, 8, 5), P(1.82, 4.3), kind="matte", fn=iron_fn, dens=.7)
    add(DI, torus(.92, .12, 16, 6), (0, 0, 2.0), (PI2, 0, 0), kind="matte", fn=iron_fn)
    def bowl(k): iron_fn(k); r = np.hypot(k.L[:, 0], k.L[:, 1]); a = np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI); z = k.L[:, 2]; out = z < 1.42; t = np.abs(((a * 12) % 1) * 2 - 1); k.over(GOLDY, sm(.10, .04, np.abs((z - .95) - (t - .5) * .4)) * (r > 1.2) * out * .9); k.over(C(255, 130, 60), sm(1.4, .6, r) * (z > .8) * .5)
    add(C(110, 104, 138), lathe([(.3, -.35), (.75, -.1), (1.35, .4), (1.75, 1.15), (1.98, 1.45), (1.9, 1.58), (1.7, 1.5), (1.5, 1.15), (.8, .95), (0, .92)], 18), (0, 0, 3.2), kind="matte", fn=bowl, dens=1.2); add(GOLDY, torus(1.96, .09, 22, 5), (0, 0, 4.66), (PI2, 0, 0), kind="candy", fn=metal, dens=.7)
    for i in range(9): a = i * 2.4; r = .43 * math.sqrt(i); bm = chunk(.46, i + 3, 10, .1, .6); (G(bm, (r * math.cos(a), r * math.sin(a), 4.32), tag="Ember") if i in (2, 5, 7) else add(C(74, 62, 84), bm, (r * math.cos(a), r * math.sin(a), 4.38), kind="matte", fn=lambda k: k.over(C(255, 120, 56), sm(.3, .5, noise(k.P, 2.4, 5)) * .7)))
    for i in range(3): a = i * 2.1 + .5; log((-.9 * math.cos(a), -.9 * math.sin(a), 4.35), (.9 * math.cos(a), .9 * math.sin(a), 4.85), .17, CHAR, 6, lambda k: k.over(C(255, 130, 60), sm(.4, .6, noise(k.P, 2.0, 6)) * .7), .7)
    foot([(-.8, -.8, 1.7, .4), (1.0, .7, 1.6, .45)], 2); solid(0, 0, 2.3, 3.2, 3.2, 4.8)

# ---------------------------------------------------------------- склеп
def Vault():
    item("Vault", 2048, note="Склеп: курган, столбы, перемычка", smooth=32); inn = lambda k: ((np.abs(k.P[:, 0]) < 6.2) & (k.P[:, 1] > -4) & (k.P[:, 1] < 8.6) & (k.P[:, 2] < 10.4)) * 1.0
    def wall(k):
        a = k.col.copy(); ashlar(2.4)(k); o = k.col.copy(); k.col = a; stone_fn(2.4, 1.7)(k); k.shadow(sm(0, .6, fbm(k.P, .5, 4)) * .35); k.over(C(255, 190, 110), sm(6, 1, np.hypot(k.P[:, 1] - 3, k.P[:, 2] - 4)) * .25); k.col = mix(o, k.col, inn(k))
    for s in (-1, 1):
        bx(ROCK, (3.0, 12.6, 11.4), (s * 7.4, 3.4, 5.0), r=.2, fn=wall, kind="matte"); solid(s * 7.4, 3.4, 5.0, 3, 12.6, 11.4)
        for i in range(4): w = 4.5 - .12 * i; hew((ROCK2, ROCK, ROCK3, ROCK2)[i], (w, w, 3.05), (s * 6.85, -5, 1.0 + i * 3.0), (0, 0, .025 * (-1) ** i), i * 3 + (s > 0), 2.6, .8, fn=(lambda k, s=s: notches(k, s * 6.85 - 1.8, s * 6.85 + 1.8, 9.1, 10.2, 5)) if i == 3 else ((lambda k, s=s: (lambda r, f: (k.over(cool(k.col), sm(1.6, 1.4, r) * f * .5), k.over(cool(cool(k.col)), sm(.12, .05, np.abs(r - 1.66)) * f * .85)))(np.hypot(k.P[:, 0] - s * 6.85, k.P[:, 2] - 6.6), k.N[:, 1] < -.5)) if i in (1, 2) else None), j=.016)
        glyph("C" if s < 0 else "D", (s * 6.85, -7.32, 6.6), 1.15, t=.3); hew(ROCK3, (5.5, 5.5, 1.2), (s * 6.85, -5, 11.9), seed=5 + s, S=2.6, j=.015); solid(s * 6.85, -5, 6, 4.5, 4.5, 13)
        # чаша с огнём на кронштейне
        with fr((s * 10.0, -6.6, 5.4)): rod((-s * .9, .4, -.6), (0, 0, 0), .16); add(IRON, lathe([(0, -.35), (.45, -.2), (.75, .25), (.68, .3), (.5, .12), (0, .08)], 11), kind="matte", fn=iron_fn); [G(lathe([(0, 0), (.24 - .05 * i, .3), (.12, .8 - .15 * i), (0, 1.25 - .25 * i)], 6), ((0, .28, -.25)[i], (0, .1, .12)[i], .1), tag="Ember") for i in range(3)]
        for x, y, h, a in ((12.4, -2.4, 6.4, .2), (13.6, 4.6, 5.2, .5)): hew((ROCK3, ROCK2)[y > 0], (2.2, 1.5, h), (s * x, y, h / 2 - .6), (.05, s * .08, s * a), int(x + s), h=.5, S=2.0); solid(s * x, y, h / 2 - .6, 2.2, 1.6, h)
    bx(ROCK, (17.5, 2.7, 11.6), (0, 9.4, 5.1), r=.2, fn=wall, kind="matte"); solid(0, 9.4, 5.1, 17.8, 2.7, 11.6); hew(ROCK2, (9.6, 3.9, 2.3), (0, -4.6, 11.15), seed=41, S=2.8, fn=lambda k: notches(k, -4.3, 4.3, 10.6, 11.8, 8), j=.01, z=.01); solid(0, -4.6, 11.15, 9.6, 3.9, 2.3)
    hew(ROCK, (20.4, 5.2, 2.6), (0, -5, 13.75), seed=11, S=3.4, snow=.75, z=.01, j=.012); solid(0, -5, 13.75, 20.4, 5.2, 2.6); hew(ROCK2, (18, 14.6, 1.7), (0, 3.2, 11.2), seed=13, S=3.4, z=.01, j=.01); solid(0, 3.2, 11.2, 18, 14.6, 1.7)
    add(ROCK3, prism([(-3.4, 0), (3.4, 0), (2.6, 2.2), (0, 3.1), (-2.6, 2.2)], 1.6, .2), (0, -5.4, 15.0), kind="rock0", fn=seq(rk(.01, 2.2, .7), lambda k: k.over(cool(k.col), sm(1.25, 1.1, np.hypot(k.P[:, 0], k.P[:, 2] - 16.5)) * (k.N[:, 1] < -.5) * .5))); glyph("A", (0, -6.3, 16.5), 1.0, t=.3)
    drift((0, 3.6, 12.0), 9.4, 7.7, 4.2, 3, 20, 7, -.5, 0); drift((-6.6, -5, 15.0), 3.8, 2.5, 1.1, 5, 12, 4, -.2, .1); drift((6.8, -5, 15.0), 3.7, 2.5, 1.0, 6, 12, 4, -.2, .1); icicles(-4.4, 4.4, -6.7, 10.05, 6, 4, 0, .3, .7); icicles(-9.8, -4.8, -7.6, 12.5, 5, 5, 0, .4, 1.3); icicles(4.8, 9.8, -7.6, 12.5, 5, 6, 0, .4, 1.3); pine(5.2, 5.6, 13.8, 6.4, 3); pine(-6.0, 5.0, 13.2, 5.2, 6)
    foot([(-10.8, 3.4, 4.6, 5.0), (10.8, 3.6, 4.6, 5.2), (-7.0, 12.2, 5.2, 4.2), (7.2, 12.4, 5.2, 4.4), (-11.8, -6.0, 2.8, 1.0), (11.8, -6.0, 2.8, 1.0)], 3)
def VaultRoom():
    item("VaultRoom", 1024, note="Склеп: пол, гробница, сокровища", smooth=34); q = random.Random(4)
    def flr(k): x, y = k.P[:, 0], k.P[:, 1]; r = np.hypot(x, y - 1.5); a = np.arctan2(y - 1.5, x) / (2 * PI) * 10; i = np.floor(r / 2.3); t = (a * (1 + .5 * i) + .3 * i) % 1; e = np.minimum(np.abs(r / 2.3 - np.round(r / 2.3)) * 2.3, np.minimum(t, 1 - t) * 2 * PI * np.maximum(r, .5) / (10 * (1 + .5 * i))); k.shadow(_h1(np.floor(a * (1 + .5 * i) + .3 * i) + i * 13) * .35); k.over(cool(cool(k.col)), sm(.12, .04, e) * .85); k.over(SNOWB, np.clip(sm(-4.4, -7.0, y + 1.2 * fbm(k.P, .5, 7)) + sm(9.4, 10.2, np.abs(x)), 0, 1)); k.over(C(255, 190, 110), sm(6, 1, r) * .15)
    bx(ROCK3, (20.2, 17.4, 1.6), (0, 1.4, -.2), r=.2, fn=flr, kind="matte"); solid(0, 1.4, -.2, 20.2, 17.4, 1.6)
    hew(ROCK2, (5.2, 2.8, 1.9), (0, 6.2, 1.5), seed=14, snow=2, z=.01, fn=lambda k: notches(k, -2.3, 2.3, 1.0, 2.0, 6)); hew(ROCK3, (5.9, 3.3, .75), (0, 6.2, 2.8), (0, .02, .06), 15, snow=2, z=.01); solid(0, 6.2, 1.8, 5.9, 3.3, 3.0)
    with fr((0, 6.2, 3.2), (0, 0, PI2)):       # каменный страж на крышке
        add(ROCK3, blobs([((0, .9, .3), (.7, .8, .5)), ((0, -.6, .3), (.6, 1.5, .4)), ((0, 1.95, .35), (.5, .5, .45))], .1, 420, 3), kind="rock0", fn=rkd(.9, 2)); bx(C(170, 160, 190), (.35, 3.0, .3), (0, -.4, .75), r=.06, kind="candy"); bx(GOLDY, (1.2, .3, .34), (0, .75, .75), r=.06, fn=metal, kind="candy")
    for s in (-1, 1):
        add(GOLDY, lathe([(1.06, -.15), (1, 0), (.62, .55), (.25, .92), (0, 1)], 14, lambda a, i: 1 + .12 * math.sin(a * 2 * PI * 3 + s + i)), (s * 4.7, 7.0, .6), scale=(1.4, 1.1, 1.0), kind="candy", fn=lambda k: (lambda e, h: (k.over(C(196, 120, 60), sm(.07, .02, e) * .8), k.over(C(255, 236, 150), (h > .6) * .5), k.over(C(224, 150, 60), (h < .3) * .5)))(*vor(k.P, .42, 3)[:2]))
        for i in range(8): a = q.uniform(0, 6.3); r = q.uniform(1.2, 2.0); add(GOLDY, lathe([(0, 0), (.24, 0), (.26, .05), (.22, .1), (0, .1)], 9), (s * 4.7 + r * math.cos(a) * .8, 6.2 + r * math.sin(a) * .5, .62), (q.uniform(-.2, .2), 0, a), kind="candy", fn=metal, dens=.7)
        c = (C(196, 92, 72), C(76, 132, 150))[s > 0]; add(c, lathe([(0, 0), (.5, 0), (.85, .7), (.9, 1.3), (.5, 1.9), (.42, 2.2), (.62, 2.4), (.5, 2.42), (.3, 2.1), (0, 2.0)], 14), (s * 5.2, 5.0, .6), kind="candy", fn=lambda k: (k.over(CREAM, line(np.abs(k.L[:, 2] - 1.0) - .4, .1) * .9), k.over(CREAM, sm(.1, .04, np.abs(k.L[:, 2] - 1.0 - .28 * (np.abs(((k.W[:, 1] * 9) % 1) * 2 - 1) * 2 - 1))) * .9), k.shadow(sm(.1, .6, fbm(k.P, 1.2, 4)) * .3)))
        with fr((s * 5.65, 1.6, 5.6)): rod((s * .25, 0, -.5), (-s * .25, 0, 0), .13); add(IRON, lathe([(0, -.2), (.3, -.1), (.42, .2), (0, .1)], 9), (-s * .3, 0, 0), kind="matte", fn=iron_fn); G(lathe([(0, 0), (.2, .25), (.1, .7), (0, 1.0)], 6), (-s * .3, 0, .1), tag="Ember")
    add(C(170, 84, 78), torus(1.15, .2, 20, 6), (0, 7.95, 7.2), kind="matte", fn=iron_fn); add(C(70, 104, 150), lathe([(0, .28), (.4, .24), (1.1, .06), (1.15, 0), (0, 0)], 20), (0, 8.0, 7.2), (PI2, 0, 0), kind="matte", fn=lambda k: (k.over(CREAM, (np.floor(np.arctan2(k.L[:, 1], k.L[:, 0]) / (PI / 4)) % 2 == 0) * .9), k.over(GOLDY, sm(.42, .36, np.hypot(k.L[:, 0], k.L[:, 1]))))); [bar((s * -1.6, 8.0, 5.6), (s * 1.6, 8.0, 8.8), .22, .12, C(170, 160, 190), lambda k: None, .03, .7, "candy") for s in (-1, 1)]
def VaultGate():
    item("VaultGate", 1024, note="Каменные ворота", smooth=34)
    def f(k):
        x, z = k.P[:, 0], k.P[:, 2] - 4.9; r = np.hypot(x, z); m = k.N[:, 1] < -.5; a = np.arctan2(x, z) / (2 * PI); d = np.minimum(np.abs(r - 3.0), np.abs(r - 3.7)); u = np.abs(((a * 28) % 1) * 2 - 1); d = np.where((r > 3) & (r < 3.7), np.minimum(d, np.abs((r - 3.35) / .35 - (u * 2 - 1)) * .18), d); c = np.maximum(np.abs(x), np.abs(z + .1)); d = np.minimum(d, np.abs(c - 4.15))
        for sx in (-1, 1):
            for sz in (-1, 1): rr = np.hypot(x - sx * 3.45, z - sz * 3.4); d = np.where(rr < .62, np.minimum(d, np.abs(rr - .5)), d)
        k.over(cool(k.col), sm(2.95, 2.7, r) * m * .45); k.over(cool(cool(k.col)), sm(.13, .06, d) * m * .9); k.over(lite(k.col), sm(.13, .17, d) * sm(.32, .22, d) * m * .5)
    hew(ROCK2, (9.4, 1.6, 9.8), (0, 0, 4.8), seed=21, S=3.0, snow=.9, fn=f, j=.006, dens=1.2, bev=.18); glyph("A", (0, -.86, 4.9), 2.5, t=.26)
    for s in (-1, 1): [add(BRASS, lathe([(.4, 0), (.34, .2), (0, .32)], 8), (s * 3.45, -.76, 4.9 + t * 3.4), (PI2, 0, 0), kind="candy", fn=metal, dens=.8) for t in (-1, 1)]
    solid(0, 0, 4.8, 9.4, 1.6, 9.8)
def PressPlate():
    item("PressPlate", 512, note="Нажимная плита: рамка", smooth=34); F = seq(rk(.01, 1.9, .97), lambda k: k.over(SNOWB, sm(.2, .4, fbm(k.P, .7, 4)) * (k.N[:, 2] > .6) * sm(2.9, 3.4, np.maximum(np.abs(k.P[:, 0]), np.abs(k.P[:, 1])))))
    for i in range(4):
        with fr(rot=(0, 0, i * PI2)): bx(ROCK2, (5.6, .72, .75), (0, -3.15, .1), r=.1, fn=F, kind="rock0"); bx(ROCK3, (1.0, 1.0, .95), (-3.15, -3.15, .15), r=.14, fn=F, kind="rock0"); add(BRASS, lathe([(.22, 0), (.18, .1), (0, .16)], 7), (-3.15, -3.15, .6), kind="candy", fn=metal, dens=.7)
    slab(C(64, 60, 92), (5.9, 5.9, .2), (0, 0, -.1), kind="matte"); solid(0, 0, .05, 7, 7, .8)
def PressPad():
    item("PressPad", 512, note="Нажимная плита: середина, уходит вниз", smooth=34)
    def f(k): x, y = k.P[:, 0], k.P[:, 1]; r = np.hypot(x, y); m = k.N[:, 2] > .6; c = np.maximum(np.abs(x), np.abs(y)); d = np.minimum(np.abs(c - 2.4), np.abs(r - 2.1)); k.over(cool(k.col), sm(2.05, 1.9, r) * m * .4); k.over(cool(cool(k.col)), sm(.1, .04, d) * m * .85); k.over(lite(k.col), sm(.1, .13, d) * sm(.24, .17, d) * m * .5); k.over(cool(k.col), sm(.45, .4, np.hypot(np.abs(x) - 2.0, np.abs(y) - 2.0)) * m * .5)
    bx(ROCK, (5.6, 5.6, .7), (0, 0, .35), r=.14, fn=seq(rk(.01, 2.0, 2), f), kind="rock0", dens=1.2); G(torus(1.7, .11, 28, 4), (0, 0, .69), (PI2, 0, 0), tag="Blue"); glyph("B", (0, 0, .72), 1.25, t=.12, rot=(-PI2, 0, 0)); solid(0, 0, .35, 5.6, 5.6, .7)

# ---------------------------------------------------------------- полярная станция
OCT = [(-6.5, 1.8), (6.5, 1.8), (8, 3.6), (8, 9.8), (6.5, 11.6), (-6.5, 11.6), (-8, 9.8), (-8, 3.6)]
def labfn(k):
    x, y, z = k.P.T; ins = ((y - 0) * k.N[:, 1] + (z - 6.7) * k.N[:, 2]) < 0; o = ~ins; k.shadow(sm(0, .7, fbm(k.P, .3, 4)) * .22); k.over(C(196, 214, 232), ins * .55); band = sm(4.2, 4.3, z) * sm(5.3, 5.2, z); k.over(ORNG, band * o); k.over(C(60, 96, 150), line(z - 5.55, .1) * o); u = (x / 4.5 + .5) % 1; e = np.minimum(u, 1 - u) * 4.5; k.over(cool(cool(k.col)), sm(.09, .04, e) * .75); k.over(lite(k.col), sm(.09, .13, e) * sm(.3, .2, e) * .5)
    k.over(cool(k.col), sm(.13, .08, np.hypot(np.minimum(np.abs(e - .35), 9), ((z * 1.0) % 1.2) - .6)) * .8); s = noise(np.stack([x * 1.4, y * 1.4, z * .15], 1), 1, 8); k.over(C(190, 130, 104), sm(.45, .75, s) * o * .4); k.over(SNOWB, sm(.62, .74, k.N[:, 2] + .25 * fbm(k.P, .7, 5)) * o); k.over(FROST, sm(3.4, 1.6, z - fbm(k.P, .6, 3)) * o * .7); k.over(ORNG, ins * line(z - 9.4, .14) * .8)
def lglass(k): k.over(C(44, 86, 140), sm(1.0, -1.2, k.L[:, 2]) * .7); t = k.L[:, 0] * .8 + k.L[:, 2]; k.over(C(190, 232, 250), sm(.32, .26, np.abs(t - .4)) * .75 + sm(.14, .1, np.abs(t + .4)) * .6); e = np.maximum(np.abs(k.L[:, 0]) / 1.8, np.abs(k.L[:, 2]) / 1.1); k.over(FROST, sm(.72, .98, e + .2 * noise(k.P, 1.6, 4)) * .8)
def PolarLab():
    item("PolarLab", 2048, note="Полярная станция: модуль", smooth=34)
    for s in (-1, 1):
        bm = loft([[(s * x, y * w, 6.7 + (z - 6.7) * w) for y, z in OCT] for x, w in ((13.1, 1.0), (14.0, 1.0), (14.5, .92))], .12)
        def endf(k): y, z = k.P[:, 1], k.P[:, 2] - 6.7; k.shadow(sm(0, .7, fbm(k.P, .4, 4)) * .3); f = np.abs(k.N[:, 0]) > .7; r = np.hypot(y, z); o = f * (np.abs(k.P[:, 0]) > 13.6); k.over(WHT, sm(3.3, 3.2, r) * o); k.over(C(60, 96, 150), line(r - 2.95, .12) * o); a = np.arctan2(y, z); q = np.abs(((a / PI * 3) % 1) - .5) / 3 * PI; ln_ = np.abs(np.sin((np.abs(((a / PI * 3 + .5) % 1) - .5)) / 3 * PI)) * r; k.over(C(60, 96, 150), sm(.2, .14, ln_) * (r < 2.4) * o); br = np.abs(np.abs(np.cos((np.abs(((a / PI * 3 + .5) % 1) - .5)) / 3 * PI)) * r - ln_ * 1.0 - 1.35); k.over(C(60, 96, 150), sm(.15, .1, br) * (ln_ < .6) * (r < 2.4) * o); k.over(C(204, 220, 236), (np.abs(k.P[:, 0]) < 13.2) * f * .8); rusty(RUST, .22)(k); k.over(SNOWB, sm(.65, .75, k.N[:, 2] + .2 * fbm(k.P, .7, 5))); k.over(FROST, sm(3.4, 1.6, k.P[:, 2] - fbm(k.P, .6, 3)) * .8)
        add(ORNG, bm, kind="matte", fn=endf); solid(s * 13.7, 0, 6.7, 1.4, 16, 10)
    for i, ((y0, z0), (y1, z1)) in enumerate(zip(OCT, OCT[1:] + OCT[:1])):
        L = math.hypot(y1 - y0, z1 - z0); a = math.atan2(z1 - z0, y1 - y0); c = (0, (y0 + y1) / 2, (z0 + z1) / 2)
        if i == 6 or i == 7:        # перёд: стена и нижний скос с проёмом двери
            for s in (-1, 1): bx(WHT, (10.2, L + .2, .6), (s * 8.4, c[1], c[2]), (a, 0, 0), .1, labfn, "matte"); solid(s * 8.4, c[1], c[2], 10.2, L + .2, .7, (a, 0, 0))
        elif i == 0: pass
        else: bx(WHT, (27, L + .2, .6), c, (a, 0, 0), .1, labfn, "matte"); solid(*c, 27, L + .2, .7, (a, 0, 0))
    def flr(k): e = np.minimum(np.abs(((k.P[:, 0] / 3) % 1) - .5), np.abs(((k.P[:, 1] / 3) % 1) - .5)) * 3; k.shadow(sm(0, .6, fbm(k.P, .5, 4)) * .3); k.over(cool(cool(k.col)), sm(.09, .04, e) * .7); d = np.abs(np.sin(k.P[:, 0] * 5) * np.sin(k.P[:, 1] * 5)); k.over(lite(k.col), sm(.75, .95, d) * .35); k.over(SNOWB, sm(-5.2, -8.0, k.P[:, 1] + 1.4 * fbm(k.P, .5, 7)) * (np.abs(k.P[:, 0]) < 5))
    bx(C(134, 146, 172), (27, 14.6, .6), (0, 0, 1.8), r=.08, fn=flr, kind="matte"); solid(0, 0, 1.8, 27, 15, .6)
    # дверной короб, порог, ступени
    for s in (-1, 1): bx(ORNG, (.75, 1.3, 8.6), (s * 3.35, -7.9, 6.1), r=.14, fn=lambda k: (iron_fn(k), k.over(C(62, 54, 78), (((k.P[:, 2] + k.P[:, 0]) / 1.1) % 1 < .5) * sm(3.6, 3.5, k.P[:, 2]))), kind="matte"); solid(s * 3.35, -7.9, 6.1, .75, 1.3, 8.6)
    bx(ORNG, (7.5, 1.3, .8), (0, -7.9, 10.4), r=.14, fn=iron_fn, kind="matte"); solid(0, -7.9, 10.4, 7.5, 1.3, .8); ledge(-3.6, 3.6, -7.95, 10.75, 1.2, .55, seed=3); icicles(-3.2, 3.2, -8.5, 10.05, 5, 4, 0, .3, .8)
    for i in range(4): bx(STEEL, (6.2, 1.35, .3), (0, -8.7 - i * 1.2, 1.75 - i * .5), r=.05, fn=lambda k: (iron_fn(k), k.over(DARK, line((k.P[:, 0] * 1.6) % 1 - .5, .2) * (np.abs(k.L[:, 1]) < .45) * (k.N[:, 2] > .5) * .7), k.over(HAZ, sm(-.5, -.56, k.L[:, 1]))), kind="matte"); solid(0, -8.7 - i * 1.2, 1.75 - i * .5, 6.2, 1.35, .35)
    for s in (-1, 1): lath(ORNG, [(s * 3.3, -8.7, 5.4), (s * 3.3, -10.4, 5.0), (s * 3.3, -12.3, 3.7), (s * 3.3, -12.4, .2)], .13, 6, 3, iron_fn, "matte"); rod((s * 3.3, -10.4, 1.0), (s * 3.3, -10.4, 5.0), .11, ORNG)
    # окна
    for x in (-9.5, 9.5):
        for e, y in ((-1, -8.32), (1, -7.66)): bx(ORNG, (4.6, .22, 3.2), (x, y, 7.6), r=.1, fn=iron_fn, kind="matte")
        bx(C(110, 178, 220), (3.6, .98, 2.2), (x, -8.0, 7.6), r=.12, fn=lglass, kind="candy", dens=1.4); ledge(x - 2.2, x + 2.2, -8.5, 9.15, .6, .35, seed=int(x + 20)); [add(BRASS, lathe([(.14, 0), (0, .12)], 6), (x + a * 2.05, -8.42, 7.6 + b * 1.35), (PI2, 0, 0), kind="candy", dens=.5) for a in (-1, 1) for b in (-1, 1)]
    for x in (-7, 0, 7): add(ORNG, tube([(x, -8.35, 9.7), (x, -6.7, 11.85), (x, 6.7, 11.85), (x, 8.35, 9.7)], .28, 7, 1), kind="matte", fn=iron_fn)
    # лыжи и опоры
    for s in (-1, 1):
        S_ = []; n = 14
        for i in range(n + 1): x = -17 + 34 * i / n; t = max(0, abs(x) - 13.5) / 3.5; S_.append([(x, s * 5 + a * (1.15 - .4 * t), b + 1.9 * t * t) for a, b in ((-1, -.25), (1, -.25), (1, .18), (-1, .18))])
        add(C(196, 70, 62), loft(S_, .06), kind="candy", fn=lambda k: (iron_fn(k), top_snow(.8, .7)(k)))
        for x in (-10, 10): rod((x, s * 5, .1), (x, s * 5, 1.7), .5, STEEL, 10, rusty(RUST, .5)); [bar((x + e * 2.4, s * 5, .2), (x, s * 5, 1.6), .3, .3, IRON, iron_fn, kind="matte") for e in (-1, 1)]
    foot([(-15.8, -8.6, 3.4, 1.2), (15.6, -7.6, 3.2, 1.2), (-9, 8.4, 5.6, 1.9), (8.5, 8.6, 5.8, 2.0), (-8.4, -9.4, 3.8, .9), (9.0, -9.2, 3.6, .9)], 2)
def LabGear():
    item("LabGear", 1024, note="Полярная станция: крыша и приборы", smooth=36)
    drift((-1, 1.0, 11.9), 13.0, 5.6, 1.2, 5, 22, 4, -.1, .1)
    # антенна-тарелка
    with fr((8, 2, 11.8)):
        rod((0, 0, 0), (0, 0, 3.0), .42, STEEL, 10); bx(IRON, (1.9, 1.9, .5), (0, 0, .5), fn=iron_fn, kind="matte")
        with fr((0, -.4, 3.4), (R(-52), 0, .45)):
            n = 24; add(WHT, lathe([(0, -.25), (1.6, .0), (2.9, .75), (3.75, 1.85), (3.7, 2.0), (2.8, .98), (1.5, .25), (0, .05)], n), kind="matte", fn=lambda k: (lambda r, a: (k.over(cool(k.col), sm(.08, .03, np.minimum(a, 1 - a) * r * .5) * .5), k.over(ORNG, sm(3.4, 3.5, r)), k.shadow(line(r - 2.1, .06) * .5), k.shadow(sm(.1, .6, fbm(k.P, .6, 5)) * .25), k.over(SNOWB, sm(.2, .5, fbm(k.P, .6, 3) - k.P[:, 2] * .3 + 4.9) * sm(3.6, 2.6, r) * 0)))(np.hypot(k.L[:, 0], k.L[:, 1]), (np.arctan2(k.L[:, 1], k.L[:, 0]) / (2 * PI) * 12) % 1), dens=1.1)
            [rod((2.7 * math.cos(a), 2.7 * math.sin(a), .8), (0, 0, 3.4), .09, IRON, 5) for a in (.3, .3 + 2.09, .3 + 4.19)]; add(TRED_, lathe([(0, -.4), (.35, -.3), (.42, .3), (0, .45)], 9), (0, 0, 3.4), kind="candy")
        solid(0, 0, 3.0, 4.5, 4.5, 5.5)
    # мачта в красно-белую полосу
    add(TRED_, lathe([(.36, 0), (.12, 10.2), (0, 10.2)], 8), (-9, 3, 11.8), kind="matte", fn=lambda k: k.over(WHT, ((k.L[:, 2] / 1.7) % 1 > .5))); G(ball(.42, 10, 6), (-9, 3, 22.2), tag="Ember"); [rope((-9, 3, 19.5), p, .05) for p in ((-13.2, -5.6, 11.9), (-13.2, 6.2, 11.8), (-3.0, 3.0, 11.9))]
    for i, z in enumerate((16, 18)): rod((-9 - 1.3 + .3 * i, 3, z), (-9 + 1.3 - .3 * i, 3, z), .08, STEEL, 4); [add(WHT, lathe([(0, 0), (.34, .1), (.36, .3), (0, .3)], 8), (-9 + s * (1.3 - .3 * i), 3, z), kind="candy", dens=.6) for s in (-1, 1)]
    # солнечная панель и труба
    with fr((-1.6, .6, 13.2), (R(38), 0, .1)): bx(C(40, 66, 138), (5.6, 3.6, .22), (0, 0, 0), r=.05, kind="candy", fn=lambda k: (k.over(C(126, 170, 232), np.maximum(line((k.L[:, 0] / .93) % 1 - .5, .06), line((k.L[:, 1] / .9) % 1 - .5, .06)) * .9), k.over(C(110, 160, 236), sm(.3, .2, np.abs(k.L[:, 0] * .7 + k.L[:, 1] - .6)) * .5), k.over(WHT, sm(-.04, -.08, k.L[:, 2]))), dens=1.2); [bx(WHT, (5.9, .2, .34), (0, s * 1.8, 0), r=.05, kind="matte") for s in (-1, 1)]; [bx(WHT, (.2, 3.7, .34), (s * 2.85, 0, 0), r=.05, kind="matte") for s in (-1, 1)]
    [rod((-1.6 + s * 2, 1.9, 11.8), (-1.6 + s * 2, 1.7, 14.2), .1) for s in (-1, 1)]; add(STEEL, lathe([(0, 0), (.5, 0), (.5, 2.4), (.3, 2.4), (.3, 2.8), (.85, 2.7), (.3, 3.4), (0, 3.45)], 12), (3.0, 4.6, 11.8), kind="matte", fn=rusty(RUST, .5))
    # кабель к щиту
    add(C(54, 52, 78), tube([(13.0, -7.6, 3.0), (14.4, -8.6, .6), (13.2, -10.4, .16), (14.8, -12.2, .16), (14.0, -13.8, .5)], .16, 6, 5), kind="matte", dens=.6)
    # стол с приборами
    with fr((-7.6, 6.0, 0)):
        bx(C(214, 222, 234), (9.2, 2.7, .3), (0, 0, 5.03), r=.06, fn=iron_fn if False else (lambda k: k.over(ORNG, line(k.L[:, 2], .06))), kind="matte"); [bx(STEEL, (.3, 2.3, 2.8), (s * 4.0, 0, 3.5), r=.05, fn=iron_fn, kind="matte") for s in (-1, 1)]; bx(ORNG, (2.4, 2.2, 2.3), (2.4, .1, 3.7), r=.1, fn=lambda k: (k.over(cool(cool(k.col)), line((k.L[:, 2] / .76) % 1 - .5, .08) * (k.NL[:, 1] < -.5)), k.over(STEEL, box2(k.L[:, 0], ((k.L[:, 2] / .76 + .5) % 1 - .5), 0, .05, .35, .1) * (k.NL[:, 1] < -.5))), kind="matte"); solid(0, 0, 3.6, 9.2, 2.7, 3.1)
        bx(DARK, (2.7, .6, 2.0), (-1.2, .8, 6.35), r=.12, kind="matte"); G(rbox(2.3, .1, 1.5, .1), (-1.2, .46, 6.4), tag="Teal"); bx(DARK, (1.0, .7, .2), (-1.2, .7, 5.25), r=.04, kind="matte"); bx(C(206, 214, 226), (2.0, .7, .14), (-1.2, -.5, 5.25), r=.03, fn=lambda k: k.over(DARK, np.maximum(line((k.L[:, 0] * 4) % 1 - .5, .16), line((k.L[:, 1] * 4) % 1 - .5, .16)) * .7), kind="matte", dens=1.4)
        for i, (x, tag, c) in enumerate(((3.9, "Teal", None), (3.3, None, C(236, 110, 120)), (4.2, None, C(150, 120, 236)))):
            bm = lathe([(0, 0), (.36, 0), (.38, .1), (.13, .62), (.13, .9), (.18, .94), (0, .94)], 10); y = .5 - .5 * (i == 2)
            if tag: G(lathe([(0, .05), (.34, .05), (.2, .42), (0, .42)], 9), (x, y, 5.2), tag=tag); add(PALE, lathe([(.2, .4), (.13, .6), (.13, .9), (.18, .94), (0, .94)], 9), (x, y, 5.2), kind="candy", dens=.8)
            else: add(PALE, bm, (x, y, 5.2), kind="candy", fn=lambda k, c=c: k.over(c, sm(.46, .4, k.L[:, 2])), dens=.8)
    with fr((6.7, 6.1, 0)): bx(WOODL, (3.4, 2.4, .3), (0, 0, 5.03), fn=boards(.8, 0, 1)); [bx(STEEL, (.3, 2.0, 2.8), (s * 1.4, 0, 3.5), r=.05, fn=iron_fn, kind="matte") for s in (-1, 1)]; solid(0, 0, 3.6, 3.4, 2.4, 3.1)
    def cab(k): f = k.NL[:, 1] < -.5; x, z = k.L[:, 0], k.L[:, 2]; k.over(cool(cool(k.col)), line(x, .05) * f); [k.over(cool(k.col), line(np.maximum(np.abs(x - s * .97) - .8, np.abs(z) - 3.1), .05) * f) for s in (-1, 1)]; [k.over(DARK, box2(x, z, s * .3, .2, .07, .4) * f) for s in (-1, 1)]; k.over(TRED_, np.maximum(box2(x, z, .97, 1.8, .5, .16), box2(x, z, .97, 1.8, .16, .5)) * f)
    bx(WHT, (3.9, 2.4, 7.0), (10.8, 6.2, 5.6), r=.15, fn=cab, kind="matte", dens=1.1); solid(10.8, 6.2, 5.6, 3.9, 2.4, 7)
    # обогреватель и доска с картой
    with fr((1.6, 6.7, 2.1)):
        bx(ORNG, (3.2, 1.3, 2.7), (0, 0, 1.65), r=.18, fn=lambda k: (k.over(DARK, box2(k.L[:, 0], k.L[:, 2], 0, -.1, 1.25, .85) * (k.NL[:, 1] < -.5)), k.over(C(255, 170, 90), line((k.L[:, 2] / .42) % 1 - .5, .3) * box2(k.L[:, 0], k.L[:, 2], 0, -.1, 1.15, .75) * (k.NL[:, 1] < -.5))), kind="candy", dens=1.3); [bx(IRON, (.3, 1.2, .35), (s * 1.2, 0, .16), kind="matte") for s in (-1, 1)]; lath(STEEL, [(1.0, .2, 3.0), (1.0, .2, 6.0), (1.2, -1.2, 8.6), (1.4, -2.1, 10.0)], .26, 8, 3, iron_fn, "matte"); solid(0, 0, 1.5, 3.2, 1.3, 3)
    def board(k): u, v = k.L[:, 0], k.L[:, 2]; f = k.NL[:, 1] < -.5; k.over(C(96, 150, 206), line(v - .5 * np.sin(u * 2.2), .06) * (np.abs(u) < 1.9) * f); k.over(TRED_, line(v + .5 - .3 * u, .06) * (np.abs(u) < 1.5) * f); [k.over(c, sm(.02, -.02, np.maximum(np.abs(u - a), np.abs(v - b)) - .3) * f) for a, b, c in ((-1.5, .8, GOLDY), (1.5, .75, C(150, 220, 150)), (1.6, -.6, C(250, 170, 180)))]
    bx(WHT, (4.8, .2, 2.7), (-3.0, 7.55, 7.6), r=.05, fn=board, kind="matte", dens=1.5); [bx(ORNG, (5.0, .3, .22), (-3.0, 7.55, 7.6 + s * 1.4), r=.05, kind="matte") for s in (-1, 1)]
    bx(C(230, 236, 244), (7.0, .5, .3), (0, 0, 11.15), r=.08, kind="matte"); bx(C(230, 236, 244), (.5, 12.4, .3), (-6, 0, 11.15), r=.08, kind="matte", dens=.6)
def PowerPanel():
    item("PowerPanel", 1024, note="Щит: 4 лампы и 4 рычага", smooth=36); X4 = (-2.7, -.9, .9, 2.7)
    def boxf(k): rusty(RUST, .5)(k); k.over(FROST, sm(.65, .8, k.N[:, 2])); f = k.N[:, 1] > .5; k.over(HAZ, sm(.9, .85, np.maximum(np.abs(k.P[:, 0]), np.abs(k.P[:, 2] - 4.6))) * f)
    bx(C(96, 122, 156), (8.2, 1.1, 5.7), (0, .05, 4.45), r=.18, fn=boxf, kind="matte", dens=1.1)
    def face(k):
        x, z = k.P[:, 0], k.P[:, 2]; k.shadow(sm(.1, .7, fbm(k.P, .7, 3)) * .25)
        for i, u in enumerate(X4): k.over(HAZ, line(z - 6.45, .07) * (np.abs(x - u) < .55)); k.over(CREAM, line(np.maximum(np.abs(x - u) - .5, np.abs(z - 3.5) - 1.1), .05) * .8); k.over(DARK, sm(.02, -.02, np.maximum(np.abs(x - u) - .17, np.abs(z - 3.5) - .85))); [k.over(C(120, 230, 150) if s > 0 else TRED_, sm(.11, .08, np.hypot(x - u - .34, z - 3.5 - s * .8))) for s in (-1, 1)]; k.over(CREAM, line(x - u, .06) * (z > 4.65) * (z < 5.05))
        for u, w in zip(X4, X4[1:]): k.over(CREAM, line(z - 4.85, .05) * (x > u) * (x < w))
    bx(C(62, 70, 104), (7.4, .3, 4.7), (0, -.45, 4.45), r=.08, fn=face, kind="matte", dens=1.8)
    bx(HAZ, (8.7, 1.7, .5), (0, -.15, 7.5), (R(-6), 0, 0), .1, lambda k: stripes(k, k.P[:, 0], 1.3), "matte"); ledge(-4.1, 4.1, -.1, 7.72, 1.5, .55, seed=3); icicles(-3.8, 3.8, -.95, 7.25, 5, 6, 0, .2, .5)
    for x in X4: add(BRASS, torus(.52, .11, 16, 6), (x, -.62, 5.6), kind="candy", fn=metal, dens=.8); bx(IRON, (.62, .14, .3), (x, -.62, 4.42), r=.04, kind="matte", dens=.7); bx(IRON, (.62, .14, .3), (x, -.62, 2.58), r=.04, kind="matte", dens=.7)
    for s in (-1, 1): log((s * 3.5, .1, -.9), (s * 3.5, .1, 2.0), .34, WOOD, 8, seq(round_fn(), frost(1.0)))
    lath(C(54, 52, 78), [(2.2, .5, 1.8), (2.4, .7, .9), (1.6, 1.0, .2), (.4, 1.6, .15)], .15, 6, 4, lambda k: None, "matte"); lath(C(196, 70, 62), [(-2.0, .5, 1.8), (-2.2, .8, .8), (-1.4, 1.2, .15), (0, 1.7, .15)], .12, 6, 4, lambda k: None, "matte")
    foot([(-3.6, .2, 2.0, .7), (3.6, .1, 2.0, .75), (0, 1.6, 2.4, .5)], 3); solid(0, 0, 4.0, 8.4, 1.3, 7.4)
def PanelLever():
    item("PanelLever", 256, note="Рычаг щита", smooth=40, fit=.25); K_ = 4
    add(IRON, ball(.3 * K_, 12, 7), kind="matte", fn=iron_fn); add(STEEL, lathe([(.15 * K_, 0), (.10 * K_, .6 * K_), (.10 * K_, 1.05 * K_)], 9), (0, 0, 0), (PI2, 0, 0), kind="candy"); add(TRED_, lathe([(0, .82 * K_), (.17 * K_, .84 * K_), (.29 * K_, 1.05 * K_), (.31 * K_, 1.24 * K_), (.2 * K_, 1.44 * K_), (0, 1.5 * K_)], 12), (0, 0, 0), (PI2, 0, 0), kind="candy", fn=lambda k: k.over(CREAM, line(k.L[:, 2] - .98 * K_, .06 * K_) * .9))

# ---------------------------------------------------------------- мелочи
def Stash():
    item("Stash", 512, note="Лисий тайник", smooth=36, fit=.5); W, D = 6.8, 4.6
    def body(k):
        boards(1.1, 0, 2, joint=0)(k); x, z = k.L[:, 0], k.L[:, 2]; b = np.minimum(np.abs(np.abs(x) - 2.3), 9); k.over(BRASS, sm(.36, .32, b)); k.over(cool(BRASS), sm(.05, 0, np.abs(b - .34)) * .8); k.over(C(255, 226, 150), sm(.14, .08, np.hypot(b, ((z + .4) % 1.2) - .6)) * .9)
    bx(WOOD, (W, D, 2.8), (0, 0, 1.6), r=.18, fn=body, dens=1.2)
    bm = loft([[(x, D / 2 * 1.02 * math.cos(a), 3.0 + 1.75 * math.sin(a)) for a in [PI * k / 9 for k in range(10)]] for x in (-W / 2 - .08, W / 2 + .08)], .12)
    def lid(k): a = np.arctan2(k.P[:, 2] - 3.0, k.P[:, 1]) / PI * 6; i = np.floor(a); t = a - i; k.shadow(_h1(i) * .35); k.over(GAP, sm(.08, .03, np.minimum(t, 1 - t)) * .8); s = noise(np.stack([k.P[:, 0] * .4, a * 3, i], 1), 1.5, 4); k.shadow(sm(.1, .7, s) * .35); b = np.abs(np.abs(k.P[:, 0]) - 2.3); k.over(BRASS, sm(.36, .32, b)); k.over(cool(BRASS), sm(.05, 0, np.abs(b - .34)) * .8); snowy(.6)(k)
    add(WOODD * 1.2, bm, kind="wood", fn=lid, dens=1.2); cap(bm.copy(), .55, .75, .1, 3, 3.5)
    bx(BRASS, (1.5, .4, 1.6), (0, -D / 2 - .1, 2.9), r=.12, fn=lambda k: (metal(k), k.over(DARK, np.maximum(sm(.24, .2, np.hypot(k.L[:, 0], k.L[:, 2] - .1)), box2(k.L[:, 0], k.L[:, 2], 0, -.25, .1, .3)))), kind="candy", dens=1.4)
    foot([(-3.4, 1.2, 3.6, 1.7), (3.6, .8, 3.6, 1.6), (-1.6, -3.4, 3.9, .75), (3.0, -3.0, 3.2, .8), (0, 3.2, 3.4, 1.8)], 3); solid(0, 0, 1.0, 3.5, 2.4, 2.4)
def BigShard():
    item("BigShard", 512, note="Осколок льда: бросает голем", smooth=26)
    with fr((0, 0, -2.35)): shard((0, 0, 0), (.02, 0, 1), 1.0, 4.9, 3, C(140, 206, 252)); shard((.3, -.2, .5), (.35, -.2, 1), .55, 2.7, 5, PALE); shard((-.4, .1, .4), (-.4, .1, 1), .5, 2.3, 8, C(110, 190, 250)); shard((.1, .3, .9), (.1, .55, 1), .4, 1.8, 11, ICE1)
ALL = {f.__name__: f for f in (RuneStoneA, RuneStoneB, RuneStoneC, RuneStoneD, RuneSignA, RuneSignB, RuneSignC, RuneSignD, RuneAltar, RuneWall, Bunker, BunkerRoom, BunkerDoor, Shrine, ShrineIceRim, ShrineIce, Brazier, Vault, VaultRoom, VaultGate, PressPlate, PressPad, PolarLab, LabGear, PowerPanel, PanelLever, Stash, BigShard)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 58, 140) * .2
    soften(); run(ALL)
