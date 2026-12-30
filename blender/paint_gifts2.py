"""Подарки новогоднего события, вторая четвёрка: большой, прыгучий, тёплый, с салютом. Та же манера и тот же вывод, что у paint_gifts.py.
blender --background --factory-startup --python blender/paint_gifts2.py -- Models/GiftsPainted2 [Модель,Модель]
Потом: paint_export.py -- Models/GiftsPainted2 Models/GiftsPainted2/fbx/Имя.fbx Имя ; снимки — paint_gifts2_view.py ; лист — paint_gifts2_sheet.py
Точка опоры — середина низа, 1 единица = 1 stud. Подарки катятся, поэтому дно тоже раскрашено."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_gifts import *
A = RG.A
GRN, GRNL, REDS, REDH = C(14, 104, 70), C(24, 134, 86), C(222, 34, 48), C(255, 140, 120)
LIME, LEMON, PINK, PINKH, BRASS = C(122, 206, 40), C(255, 226, 52), C(228, 22, 112), C(255, 176, 208), C(255, 194, 62)
ORNG, SCARF, GLOW_, NIGHT = C(242, 116, 34), C(168, 30, 66), C(255, 232, 84), C(32, 38, 112)

def late(fn):
    """рисунок поверх готовой тени: светящееся не должно темнеть"""
    def g(k): k.p = k.P / S - np.float32([0, 0, LIFT]); k.l = k.L; fn(k)
    ITEMS[CUR[0]]["parts"][-1]["late"] = g
def resize(q):
    """весь подарок в q раз; вызывать сразу после gear"""
    m = ITEMS[CUR[0]]["meta"]; m["fit"] *= q; m["shift"] = (0, 0, -LIFT * q)
def folds(k, f, a=1.0):
    """заломы бумаги, f — во сколько раз крупнее обычных"""
    n = noise(k.P, .42 / f, 4); k.shadow(sm(.1, .8, n) * .26 * a); k.glow(sm(-.1, -.8, n) * .3 * a); k.glow(sm(.07, .0, np.abs(noise(k.P, .55 / f, 9))) * .16 * a)
def unround(x, h, r):
    """координата на скруглённой коробке -> на острой: ребро (середина скругления) приходится ровно на h, и узор на соседних гранях сходится"""
    return x * h / (h - .293 * r) * .985
def around(k, h, r):
    """(расстояние вокруг коробки, бок ли это): по бокам счёт идёт кругом без разрыва, полный круг 8 * h; r — скругление коробки"""
    x, y = unround(k.l[:, 0], h, r), unround(k.l[:, 1], h, r); n = np.argmax(np.abs(k.NL), 1); s = np.where(n == 1, np.where(k.NL[:, 1] < 0, x, 4 * h - x), np.where(k.NL[:, 0] > 0, 2 * h + y, 6 * h - y)); return s, n != 2
def side_uv(k, zc):
    """плоские координаты на грани, на всех боках «вправо» — вправо, если смотреть снаружи; третье — где верх и дно"""
    n, u, v = face_uv(k, (0, 0, zc)); s = np.take_along_axis(k.NL, n[:, None], 1)[:, 0]; return u * np.where(n == 2, 1, np.where(n == 0, 1, -1) * np.where(s < 0, -1, 1)), v, n == 2
def stitch(k, u, v, colour=None, a=1.0):
    """крупная вязка: u — столбики, v — ряды; colour(ряд, столбик) — доля кремовой нитки"""
    c = np.floor(u); t = np.abs(2 * (u - c) - 1); w = v + .6 * t; r = np.floor(w); q = w - r
    if colour: k.over(CRM, colour(r, c) * 1.0)
    k.shadow(sm(.3, .03, q) * .7 * a); k.shadow(sm(.7, 1, t) * .7 * a); k.glow(sm(.3, .58, q) * sm(1, .72, q) * sm(.92, .4, t) * .6 * a)
def on(loc, rot):
    """ставит кусок на наклонённую крышку: сначала место на крышке, потом сама крышка"""
    def g(col, bm, l=(0, 0, 0), r=(0, 0, 0), **a): bm.transform(Matrix.Translation(V(l)) @ Euler(r).to_matrix().to_4x4()); A(col, bm, loc, rot, **a)
    return g

# ---------------------------------------------------------------- большой подарок с подарками внутри
def GiftBig():
    gear("GiftBig", "Большой подарок: внутри маленькие, крышка приподнята", 512, smooth=75); resize(.92); t = .07; w = .29; B_ = 1.92; b = Box(3.36, 3.36, B_, .2, w, .09, t, twist=.03, mid=False)
    F = [(.98, .3, .36, .15), (-1.0, -.34, .36, -.2), (.68, -.6, .17, .3), (-.66, .52, .19, -.1), (1.38, -.5, .13, .1), (-1.4, .56, .13, .4)]; D = [(1.02, -.24), (-.6, .06), (-.98, .22), (1.42, .72), (-1.42, .1), (-.58, -.74), (.55, .74), (1.42, 0), (-1.45, -.76), (1.02, -.8)]
    T_ = [(1.24, 1.12, .33, .2), (-1.24, -1.18, .33, .5), (1.2, -1.22, .33, 0), (-1.2, 1.2, .33, .4), (.6, 1.5, .14, .1), (-.6, -1.5, .14, .1), (1.52, -.6, .14, .1), (-1.52, .6, .14, .3), (1.5, .55, .12, 0), (-1.5, -.55, .12, 0)]
    def stars(k, zc, sides=True, tops=True):
        u, v, top = side_uv(k, zc); d = np.full(len(u), 9.0, np.float32); st = lambda x, y, r, a: star_d((u - x) * math.cos(a) - (v - y) * math.sin(a), (u - x) * math.sin(a) + (v - y) * math.cos(a), r)
        if sides:
            for q in F: d = np.minimum(d, st(*q) + 9 * top)
            for x, y in D: d = np.minimum(d, np.hypot(u - x, v - y) - .065 + 9 * top)
        if tops:
            for q in T_: d = np.minimum(d, st(*q) + 9 * ~top)
        k.shadow(sm(.07, .0, d) * .35); k.over(CRM, sm(.012, -.012, d)); return u, v, top
    def paper(k):
        folds(k, 2.6); u, v, top = stars(k, t + B_ / 2, True, True); up = k.NL[:, 2] > .7; k.over(C(44, 26, 58), up * 1.0); k.shadow(sm(.5, .3, np.abs(np.where(top, np.minimum(np.abs(u), np.abs(v)), u))) * .28 * ~up)
    A(GRN, b.mesh(), kind="matte", fn=paper, dens=1.1)
    for ax, th in ((0, t), (1, t * .55)): A(REDS, b.band(ax, th, "cup"), kind="matte", fn=ribbon_fn(REDH, .12, .05), dens=1.0)
    # маленькие подарки выглядывают спереди
    def small(rc, hx):
        def g(k): x, y = np.abs(k.l[:, 0]), np.abs(k.l[:, 1]); k.over(rc, sm(.085, .07, np.minimum(x, y + 9 * (np.abs(k.NL[:, 1]) > .7)))); k.glow(sm(.2, .7, k.NL[:, 2]) * .3)
        return g
    for x, y, z, s, rz, col, rc in ((-.92, -1.2, B_ + .17, (.84, .7, .56), .1, C(255, 196, 36), C(222, 40, 60)), (.62, -1.22, B_ + .12, (.5, .6, .44), -.12, C(238, 80, 150), CRM), (1.2, -1.14, B_ + .16, (.56, .66, .54), .06, C(40, 156, 220), CRM), (-1.3, -.42, B_ + .1, (.5, .6, .36), -.05, C(120, 206, 70), CRM)):
        A(col, rbox(*s, .07), (x, y, z), (-.06, .04, rz), kind="matte", fn=small(rc, s[0]), dens=1.0)
    # крышка: сзади лежит, спереди поднята
    th_ = -.125; pv = 1.62; L0, LR = (0, pv - pv * math.cos(th_), t + B_ - .1 - pv * math.sin(th_)), (th_, 0, 0); H2 = .46; l = Box(3.6, 3.6, H2, .15, w, .1, 0, mid=False); put = on(L0, LR)
    def lid(k): folds(k, 2.6, .8); u, v, top = stars(k, H2 / 2, False, True); zz = k.l[:, 2]; k.over(CRM, ~top * line(zz - .2, .075) * .95); k.over(C(44, 26, 58), (k.NL[:, 2] < -.7) * sm(1.72, 1.62, np.maximum(np.abs(k.l[:, 0]), np.abs(k.l[:, 1])))); k.shadow(top * (zz > .2) * sm(.5, .3, np.minimum(np.abs(u), np.abs(v))) * .3)
    A(GRNL, l.mesh(), L0, LR, kind="matte", fn=lid, dens=1.0)
    for ax, tt in ((0, t), (1, t * .55)): put(REDS, l.band(ax, tt, "cap"), kind="matte", fn=ribbon_fn(REDH, .12, .05), dens=1.0)
    z = H2 + .16; f = bow_fn(REDH, .11, .045, .5)
    for a, L_, up, wd in ((.42, 1.6, .9, .56), (.42 + PI, 1.6, .9, .56), (.42 + PI2, 1.25, .74, .48), (.42 - PI2, 1.25, .74, .48)): put(REDS, loop_(a, L_, up, wd, .16, 9), (0, 0, z - .03), kind="matte", fn=f, dens=1.0)
    for a in (-.36, PI - .36, PI2 - .3 + .0, -PI2 - .3): c, s = math.cos(a), math.sin(a); q = 1.75; put(REDS, tail([(c * .15, s * .15, z + .06), (c * .8, s * .8, z + .1), (c * 1.35, s * 1.35, z + .02), (c * q, s * q, z - .02)], .2, .36, .13, .22, 4), kind="matte", fn=f, dens=.9)
    put(REDS, knot(.72, .78, .62), (0, 0, z + .3), (0, 0, .42), kind="matte", fn=knot_fn(), dens=1.0)

# ---------------------------------------------------------------- прыгучий подарок на пружине
def ear(a, up, out, wd, t, n=9, tip=0.0):
    """длинная стоячая петля: от узла вверх и обратно; out — отвод в сторону a, tip — загиб кончика"""
    d, sd = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0)); K_ = [(.0, 0), (.06, .2), (.02, .5), (.1, .84), (.3 + tip, 1.0), (.5 + tip, .86), (.52, .52), (.3, .18), (.04, .02)]
    Q = smooth_path([d * (out * (x + .55 * z)) + V((0, 0, up * z)) for x, z in K_], 6); s = [0]
    for p, q in zip(Q, Q[1:]): s.append(s[-1] + (q - p).length)
    P = [Q[min(range(len(Q)), key=lambda j: abs(s[j] - s[-1] * i / n))] for i in range(n + 1)]; return satin(P, lambda u: sd * wd * (.42 + .58 * math.sin(PI * u) ** .7), t)
def GiftHop():
    gear("GiftHop", "Прыгучий подарок: пружина снизу, петли ушами", 512, smooth=75); resize(.95); X, H_, zb = 1.3, .8, .6; t = .03; b = Box(X, X, H_, .12, .13, .055, zb, twist=.04)
    def paper(k):
        folds(k, 1.0, .7); q = (k.l[:, 0] - k.l[:, 1] + k.l[:, 2] - .03) / .45; e = np.abs((q + 40) % 1 - .5); k.over(LEMON, sm(.26, .235, e)); k.over(CRM, line(e - .25, .035) * .95)
        u, v, top = side_uv(k, zb + H_ / 2); k.shadow(sm(.24, .13, np.abs(np.where(top, np.minimum(np.abs(u), np.abs(v)), u))) * .25)
    A(LIME, b.mesh(), kind="matte", fn=paper, dens=1.1)
    for ax, th in ((0, t), (1, t * .55)): A(PINK, b.band(ax, th), kind="matte", fn=ribbon_fn(PINKH, .14, .06), dens=1.0)
    # пружина: толстый виток между тарелками
    def brass(k): k.over(C(150, 70, 30), sm(.0, -.6, k.N[:, 2]) * .8)
    def shine(k): k.over(C(255, 190, 52), sm(-.2, .5, k.N[:, 2]) * .6); k.over(C(255, 240, 160), sm(.8, .95, k.N @ np.array([-.45, -.6, .66])) * .7)
    N_, R_, r_ = 2.5, .4, .07; m = 40; z0, z1 = .06, zb + .03; zz = lambda u: z0 + (z1 - z0) * (sm(0, 1, np.float32(u)) * .35 + u * .65)      # концы витка утоплены в тарелку и в дно
    A(BRASS, tube([(R_ * math.cos(2 * PI * N_ * i / m), R_ * math.sin(2 * PI * N_ * i / m), float(zz(i / m))) for i in range(m + 1)], lambda u: r_ * min(1, .35 + 9 * min(u, 1 - u)), 6, 1), kind="matte", fn=brass, dens=.9); late(shine)
    A(BRASS, lathe([(0, 0), (.49, 0), (.54, .025), (.54, .06), (.49, .085), (0, .085)], 18), kind="matte", fn=lambda k: (brass(k), k.over(C(150, 78, 40), line(np.hypot(k.l[:, 0], k.l[:, 1]) - .42, .03) * .8), k.over(C(150, 78, 40), (k.NL[:, 2] > .7) * .8 * sm(.47, .44, np.hypot(k.l[:, 0], k.l[:, 1]))), k.over(LEMON, sm(.01, -.01, star_d(k.l[:, 0], k.l[:, 1], .25)) * (k.NL[:, 2] < -.5))), dens=.7)
    z = zb + H_ + .06; f = bow_fn(PINKH, .13, .06)
    A(PINK, ear(PI, .76, .36, .17, .06, 10, .05), (-.05, 0, z), kind="matte", fn=f, dens=1.05); A(PINK, ear(0, .74, .4, .17, .06, 10, .32), (.05, 0, z), kind="matte", fn=f, dens=1.05)
    for a in (-1.05, PI + 1.0, PI2 + .45, PI2 - .6): c, s = math.cos(a), math.sin(a); L_ = .56; A(PINK, tail([(c * .05, s * .05, z + .04), (c * L_ * .45, s * L_ * .45, z + .08), (c * L_ * .75, s * L_ * .75, z + .02), (c * L_, s * L_, z + .005)], .08, .13, .05, .08, 3), kind="matte", fn=f, dens=.9)
    A(PINK, knot(.32, .27, .25), (0, 0, z + .09), kind="matte", fn=knot_fn(), dens=1.0)

# ---------------------------------------------------------------- тёплый подарок
def GiftCozy():
    gear("GiftCozy", "Тёплый подарок: вязаный, шарф вместо ленты, светящиеся звёзды", 512, smooth=80); X, H_, t = 1.46, 1.12, .085; w = .17; b = Box(X, X, H_, .2, w, .09, t, twist=.0); zc = t + H_ / 2
    cw, rh = X * 4 / 40, .125; ST = [(-.43, .0, .215, .12), (.43, -.0, .215, -.15)]
    zig = lambda r, c: ((r == 1) | (r == 8) | ((r == 2) & (c % 2 == 0)) | ((r == 7) & (c % 2 == 1))) * 1.0
    def uvs(k): s, side = around(k, X / 2, .2); return np.where(side, s, k.l[:, 0]) / cw + 40, np.where(side, k.l[:, 2], k.l[:, 1] + 4.03) / rh, side
    def sd_(k):
        u, v, top = side_uv(k, zc); d = np.full(len(u), 9.0, np.float32)
        for x, y, r, a in ST: d = np.minimum(d, star_d((u - x) * math.cos(a) - (v - y) * math.sin(a), (u - x) * math.sin(a) + (v - y) * math.cos(a), r) + 9 * top)
        for x, y in ((.45, .45), (-.45, -.45), (.46, -.44), (-.46, .44)): d = np.minimum(d, star_d(u - x, v - y, .15) + 9 * ~top)
        return d
    def wrap(k):
        u, v, side = uvs(k); stitch(k, u, v, lambda r, c: zig(r, c) * side); d = sd_(k); k.over(C(196, 66, 20), sm(.085, .02, d) * .8)
    A(ORNG, b.mesh(), kind="felt", fn=wrap, dens=1.15)
    def glow(k): d = sd_(k); k.over(C(255, 150, 40), sm(.05, .015, d) * .75); k.over(C(150, 44, 22), line(d - .012, .022)); k.over(GLOW_, sm(.006, -.008, d)); k.over(C(255, 252, 214), sm(-.02, -.07, d) * .9)
    late(glow)
    # шарф
    def knitw(n, L_, st):
        def g(k): v = k.W[:, 0] * L_; k.over(CRM, sm(.03, -.03, np.abs((v / st + 20.25) % 1 - .5) - .16)); stitch(k, k.W[:, 1] * n, v / .085, None, .9)
        return g
    for ax, th in ((0, .085), (1, .055)): A(SCARF, b.band(ax, th), kind="felt", fn=knitw(4, 1, .42), dens=1.0)
    zt = t + H_ + .09; h = X / 2
    for sg, x1 in ((-1, .36), (1, -.36)):
        q = [(0, 0, zt + .09), (x1 * .35, sg * .3, zt + .075), (x1 * .8, sg * .56, zt - .01), (x1, sg * (h - .0), zt - .1), (x1 * 1.05, sg * (h + .09), zt - .38), (x1 * 1.05, sg * (h + .1), zt - .66)]; Q = smooth_path(q, 4); P = Q[::2]; P = P if P[-1] == Q[-1] else P + [Q[-1]]
        A(SCARF, satin(P, lambda u: V((.165 + .02 * u, sg * .0, 0)), .1), kind="felt", fn=knitw(4, 1.35, .42), dens=1.0)
        for i in range(5): x = x1 * 1.05 + (i - 2) * .074; A(CRM, lathe([(0, .03), (.034, .02), (.036, -.1), (0, -.17 - .02 * (i % 2))], 5), (x, sg * (h + .1), zt - .67), (sg * .08, (i - 2) * -.07, 0), kind="felt", dens=.6)
    A(SCARF, pillow(.46, .42, .27, 3.0, 3), (0, 0, zt + .1), (0, 0, .5), kind="felt", fn=lambda k: stitch(k, k.l[:, 0] / .09 + 20, k.l[:, 1] / .085 + 20, None, .9), dens=1.0)
    A(FUR, wool(ball(.235, 12, 7), .022, 4), (0, 0, zt + .36), kind="felt", fn=tuft, dens=1.0)

# ---------------------------------------------------------------- подарок с салютом
def prism(prof, b=.055, n=6):
    """гранёная коробка по [(расстояние до грани, z)], грань смотрит на -Y, углы срезаны на b. Замкнута, если концы на оси"""
    bm = bmesh.new(); W = bm.loops.layers.float_vector.new("W"); g = []; s = [0.0]; tn = math.tan(PI / n)
    for p, q in zip(prof, prof[1:]): s.append(s[-1] + math.dist(p, q))
    for a, z in prof:
        if a < 1e-3: g.append([bm.verts.new((0, 0, z))] * (2 * n)); continue
        row = []
        for j in range(n):
            f = -PI2 + 2 * PI * j / n; c, d = math.cos(f), math.sin(f); e = max(a * tn - b * min(1, a / .4), .01); row += [bm.verts.new((c * a - d * q, d * a + c * q, z)) for q in (-e, e)]
        g.append(row)
    for i in range(len(g) - 1):
        for k in range(2 * n):
            u = []; [u.append(x) for x in ((g[i][k], i, k), (g[i][(k + 1) % (2 * n)], i, k + 1), (g[i + 1][(k + 1) % (2 * n)], i + 1, k + 1), (g[i + 1][k], i + 1, k)) if all(x[0] is not y[0] for y in u)]; f = bm.faces.new([x[0] for x in u])
            for l, x in zip(f.loops, u): l[W] = (s[x[1]], x[2] / (2 * n), 0)
    bm.normal_update(); o = max(bm.faces, key=lambda f: f.calc_center_median().xy.length); c = o.calc_center_median()
    if o.normal.x * c.x + o.normal.y * c.y < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm
def hex_uv(k):
    """(номер грани, вправо от середины грани)"""
    f = -PI2 + PI / 3 * np.arange(6); n = np.argmax(k.NL[:, :1] * np.cos(f)[None] + k.NL[:, 1:2] * np.sin(f)[None], 1); return n, k.l[:, 1] * np.cos(f)[n] - k.l[:, 0] * np.sin(f)[n]
def burst_d(x, y, r, m=8, rot=0.0):
    """вспышка: лучи-штрихи и точки на концах; < 0 внутри"""
    q = np.hypot(x, y); a = ((np.arctan2(y, x) + rot) / (2 * PI / m) + .5) % 1 - .5; a = a * 2 * PI / m; u, v = q * np.cos(a), np.abs(q * np.sin(a)); w = r * (.05 + .07 * np.clip(u / r, 0, 1)); d = np.maximum(v - w, np.maximum(u - r * .74, r * .26 - u)); return np.minimum(d, np.minimum(np.hypot(u - r * .93, v) - r * .1, q - r * .13))
def GiftBoom():
    gear("GiftBoom", "Подарок с салютом: ракеты, фитиль, золотая лента", 512, smooth=50); resize(.93); a0, a1, H_ = .5, .55, 1.16; GLD, GLDH = C(255, 190, 48), C(255, 238, 160)
    b = prism([(0, 0), (a0 - .06, 0), (a0, .06), (a1 - .01, H_ - .23), (a1 + .045, H_ - .2), (a1 + .045, H_ - .03), (a1 + .015, H_), (a1 - .06, H_), (a1 - .07, H_ - .14), (0, H_ - .14)])
    def paper(k):
        folds(k, .9, .6); n, u = hex_uv(k); z = k.l[:, 2]; side = np.abs(k.NL[:, 2]) < .7; d = np.full(len(u), 9.0, np.float32); r = np.hypot(k.l[:, 0], k.l[:, 1]); o = n % 2 == 0
        for hi, x, y, q, m in ((0, .02, .75, .19, 10), (0, -.12, .2, .12, 8), (0, .16, .27, .07, 6), (1, .0, .24, .17, 10), (1, -.1, .77, .11, 8), (1, .13, .68, .075, 6)): d = np.minimum(d, burst_d(u - x, z - y, q, m, .2) + 9 * ~(side & (o == (hi == 0))))
        for x, y in ((.2, .88), (-.2, .62), (.21, .56), (-.2, .9), (.2, .12), (-.22, .33), (.0, .09), (.03, .92)): d = np.minimum(d, np.hypot(u - x, z - y) - .016 + 9 * ~side)
        k.over(C(60, 70, 170), sm(.1, .0, d) * .5); k.over(GLD, sm(.006, -.006, d)); k.over(GLDH, sm(-.006, -.016, d) * .7)
        k.over(GLD, side * (z > H_ - .215) * 1.0); k.over(GLD, (k.NL[:, 2] > .5) * (z > H_ - .05)); k.over(C(206, 112, 30), side * line(z - H_ + .115, .02) * .8); k.over(GLD, (k.NL[:, 2] > -.9) * sm(.085, .07, z))
        inn = (z > .5) & (r < a1 * 1.0) & (z < H_ - .005) & ((k.NL[:, 2] > .7) | ((k.NL[:, :2] * k.l[:, :2]).sum(1) < 0)); k.over(C(30, 18, 52), inn * 1.0)
        bt = k.NL[:, 2] < -.7; k.over(GLD, bt * sm(.006, -.006, burst_d(k.l[:, 0], k.l[:, 1], .36, 12)))
    A(NIGHT, b, kind="matte", fn=paper, dens=1.15)
    zb = .5; at = lambda z: a0 + (a1 - a0) * z / H_
    A(GLD, prism([(at(zb) - .02, zb - .1), (at(zb) + .035, zb - .095), (at(zb) + .042, zb + .095), (at(zb) - .02, zb + .1)]), kind="matte", fn=lambda k: (k.over(C(214, 120, 30), line(np.abs(k.l[:, 2] - zb) - .072, .016) * .9), k.over(GLDH, line(k.l[:, 2] - zb, .03) * .7)), dens=.9)
    f = bow_fn(C(214, 120, 30), .1, .05, .5); lo = (0, -at(zb) - .035, zb); ro = (PI2, 0, 0); warm = lambda k: k.over(C(255, 184, 36), .42)      # тень делала золото бурым
    for a, L_, up, wd in ((.22, .4, .24, .14), (PI - .22, .4, .24, .14)): A(GLD, loop_(a, L_, up, wd, .045, 7), lo, ro, kind="matte", fn=f, dens=1.0); late(warm)
    for a in (-PI2 + .5, -PI2 - .5): c, s = math.cos(a), math.sin(a); A(GLD, tail([(c * .04, s * .04, .05), (c * .18, s * .18, .07), (c * .33, s * .33, .025), (c * .44, s * .44, .02)], .055, .095, .04, .06, 3), lo, ro, kind="matte", fn=f, dens=.9); late(warm)
    A(GLD, knot(.2, .2, .17), (0, lo[1] - .07, zb), kind="matte", fn=knot_fn(), dens=.9); late(warm)
    # мятая бумага внутри
    for i in range(11): a = 2 * PI * i / 11 + .2; A(CRM if i % 2 else C(255, 150, 190), lathe([(.13, 0), (0, .3 + .05 * (i % 3))], 4), (.33 * math.cos(a), .33 * math.sin(a), H_ - .16), aim((math.cos(a) * .42, math.sin(a) * .42, 1)), kind="matte", dens=.7); late(lambda k, c=CRM if i % 2 else C(255, 150, 190): k.over(c, .62 * sm(.0, .16, k.l[:, 2])))
    # ракеты
    def rocket(c1, c2, tip):
        def g(k):
            z = k.l[:, 2]; q = (k.W[:, 1] * 2 + z / .26 + 9) % 1; bd = (z < .6) * 1.0; k.over(c2, bd * sm(.27, .24, np.abs(q - .5))); k.over(tip, (z > .6) * 1.0); k.over(CRM, line(z - .655, .035)); k.glow((z > .69) * sm(.3, .9, k.N @ np.array([-.6, -.6, .5])) * .6)
        return g
    for a, r, tl, z0, col, c2, tp in ((-PI2 - .75, .22, .2, .0, C(226, 36, 50), CRM, C(255, 214, 50)), (-PI2 + .85, .23, .24, -.1, C(30, 176, 206), CRM, C(236, 60, 140)), (PI2 + .05, .2, .16, .14, C(112, 204, 56), C(255, 236, 90), C(240, 92, 30))):
        d = V((math.cos(a) * tl, math.sin(a) * tl, 1)); A(col, lathe([(0, 0), (.135, 0), (.135, .6), (.2, .6), (.2, .65), (.1, .86), (0, 1.02)], 11), (r * math.cos(a), r * math.sin(a), H_ - .22 + z0), aim(d), kind="matte", fn=rocket(col, c2, tp), dens=1.05)
    # фитиль завитком и искра на конце
    d, sd = V((-1, .12, 0)).normalized(), V((-.12, -1, 0)).normalized(); p0 = V((-.3, .06, H_ - .12)); pts = []; m = 20
    for i in range(m + 1): u = i / m; r = .15 * min(1, u * 2.5); a = 2.5 * PI * u - PI2; pts.append(p0 + d * (.1 + .26 * u + r * math.cos(a)) + V((0, 0, .1 + .3 * min(1, u * 2) + r * math.sin(a))) + sd * (.16 * u))
    A(C(255, 236, 196), tube([p0 - V((0, 0, .1))] + pts, .038, 6, 1), kind="matte", fn=lambda k: k.over(C(222, 60, 50), sm(.3, .34, np.abs((k.W[:, 0] / .11 + k.W[:, 1]) % 1 - .5))), dens=.9)
    bm = bmesh.new(); m = 8; R_ = [bm.verts.new(((.17 if i % 2 == 0 else .075) * math.sin(PI * i / m), 0, (.17 if i % 2 == 0 else .075) * math.cos(PI * i / m))) for i in range(2 * m)]
    for y in (-.06, .06): c = bm.verts.new((0, y, 0)); [bm.faces.new((R_[i], R_[(i + 1) % (2 * m)], c)) for i in range(2 * m)]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); A(C(255, 150, 40), bm, pts[-1], (0, 0, -.35), kind="matte", dens=1.0)
    late(lambda k: (k.over(C(255, 140, 36), 1.0), k.over(GLOW_, sm(.13, .07, np.hypot(k.l[:, 0], k.l[:, 2]))), k.over(C(255, 252, 220), sm(.07, .02, np.hypot(k.l[:, 0], k.l[:, 2])))))

ALL = {f.__name__: f for f in (GiftBig, GiftHop, GiftCozy, GiftBoom)}
if __name__ == "__main__": run(ALL)
