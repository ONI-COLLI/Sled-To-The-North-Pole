# Сани и запчасти (раздел Sled), вторая версия: правила стыков и формы — hq.py, .claude/skills/roblox-models/SKILL.md.
# Запуск: blender --background --factory-startup --python blender/hq_sled.py -- Models/Sled [render]
#
# Основа — sled_models.py: оттуда берутся скины, координаты (R, G), мелкие помощники и список моделей с размерами.
# Здесь заново сделаны корпус, сиденья, фонари и все запчасти. Сам sled_models.py не менять: его читает sled_decor_models.py.
# На что опирается код игры (SledLook, PartsService):
#  - роли <Скин>Metal/Tip/Knob/Stand/Seat прячутся группами, имя должно быть ровно таким, без хвоста «-Y» —
#    поэтому всё дерево сидений (Stand, LightWood у Hand*) лежит волокнами вдоль X одним мешем;
#  - PartEngine_Wood — только винт, один меш, крутится вокруг (0, 3.4, 13.2) от Base: лопастей две, волокна на одной линии;
#  - Ember у печки и котла, ClassicLamp у фонарей, ClassicFrame у мотора — под эффекты.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "sled_models.py"), encoding="utf-8").read()
_i1 = _src.index("# ================================================================ 2. Scout")
_i2 = _src.index("# Все запчасти — в системе координат саней")
_i3 = _src.index("# ---------------------------------------------------------------- построить всё")
exec(_src[:_i1], globals())
exec(_src[_i2:_i3], globals())                 # старые запчасти: заменяются ниже по одной
import hq, smooth_kit as smk, kit as KT          # имена kit и sk заняты циклами в sled_models.py
from hq import rbox, plank, loft, ov, nut, gear, seam_check
kit.SMOOTH_ANGLE = 48
hq.WOODS = tuple(hq.WOODS) + tuple(k + "Stand" for k in SKINS)
for k in SKINS:
    PALETTE[k + "Stand"] = ((205, 168, 118), "Wood"); TEXMAP[k + "Stand"] = ("T_GrainLight", 3)
PALETTE["Copper"] = ((196, 112, 62), "Metal")
RN = random.Random(8)

PROF, PROFILE = os.environ.get("PROF"), {}      # PROF=<модель>: где сколько треугольников
def put(m, mat, bm, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True, **k):
    """все детали, в том числе из старых помощников, проходят через правила стыков"""
    if PROF == m:
        f = sys._getframe(1); key = (f.f_code.co_name, f.f_lineno, mat); PROFILE[key] = PROFILE.get(key, 0) + sum(len(x.verts) - 2 for x in bm.faces)
    hq.P(m, mat, bm, loc, rot, **k)
V = Vector

# ---------------------------------------------------------------- помощники
def pipe(pts, sec, scales=None, turn=26):
    """сечение по сглаженному пути без лишних колец: звено только там, где путь поворачивает; концы плоские"""
    Q = [V(p) for p in pts]; K = list(scales) if scales else [1.0] * len(Q)
    if len(Q) > 2:
        L = [(b - a).length for a, b in zip(Q, Q[1:])]
        D = [(b - a).normalized() for a, b in zip(Q, Q[1:])]; T_ = [D[0]] + [(a + b).normalized() for a, b in zip(D, D[1:])] + [D[-1]]; out, ks = [], []
        for i, d in enumerate(L):
            a = min(d, 1.6 * L[i - 1]) if i else d; b = min(d, 1.6 * L[i + 1]) if i + 1 < len(L) else d
            n = max(1, min(4, round(math.degrees(T_[i].angle(T_[i + 1], 0)) / turn)))
            for k in range(n):
                t = k / n; out.append(Q[i] * (2*t**3 - 3*t*t + 1) + T_[i] * a * (t**3 - 2*t*t + t) + Q[i + 1] * (3*t*t - 2*t**3) + T_[i + 1] * b * (t**3 - t*t)); ks.append(K[i] * (1 - t) + K[i + 1] * t)
        Q, K = out + [Q[-1]], ks + [K[-1]]
    secs, prev = [], None
    for i, p in enumerate(Q):
        t = (Q[min(i + 1, len(Q) - 1)] - Q[max(i - 1, 0)]).normalized()
        ref = prev if prev is not None else (V((1, 0, 0)) if abs(t.x) < .9 else V((0, 0, 1)))
        side = (ref - t * ref.dot(t)).normalized(); prev = side; up = t.cross(side).normalized()
        secs.append([p + (side * a + up * b) * K[i] for a, b in sec])
    return loft(secs)
def tube(points, r, n=6, caps=True):
    k = 5 if r < .06 else 6 if r < .085 else 8 if r < .15 else 10
    return pipe(points, [(r * math.cos(2 * math.pi * i / k), r * math.sin(2 * math.pi * i / k)) for i in range(k)])
def flat(pts, sec):
    """лента прямоугольного сечения без скруглений"""
    w, t = max(a for a, _ in sec), max(b for _, b in sec); return pipe(pts, [(w, -t), (w, t), (-w, t), (-w, -t)])
def along(d): return V((0, 0, 1)).rotation_difference(V(d).normalized()).to_euler()
def rods(m, mat, pts, r): put(m, mat, tube(pts, r))
def isec(w=.8, t=.52):
    """двутавр полоза: широкая подошва, шейка, верхняя полка"""
    h = t / 2
    return [(w/2, -h), (w/2, -h+.14), (w*.2, -h+.24), (w*.2, h-.17), (w*.36, h-.09), (w*.36, h),
            (-w*.36, h), (-w*.36, h-.09), (-w*.2, h-.17), (-w*.2, -h+.24), (-w/2, -h+.14), (-w/2, -h)]
def bolt(m, mat, p, n, r=.09):
    """болт: шестигранная головка на шайбе"""
    put(m, mat, lathe([(r * 1.1, 0), (r * 1.1, r * .75), (r * .8, r), (0, r)] if r > .06 else [(r * 1.1, 0), (r, r * .8), (0, r * .9)], 6, caps=False), p, along(n))
def crumple(bm, amp, freq=.6, seed=0.0, dents=()):
    from mathutils import noise
    for v in bm.verts:
        for c, r, d in dents:
            k = (v.co - V(c)).length / r
            if k < 1: v.co += V(d) * (1 - k * k) ** 2
        v.co += noise.noise_vector(v.co * freq + V((seed, seed, 0))) * amp
    return bm
def splint(L, W, T, seed=0):
    """обломок доски вдоль Z: один конец ровный, другой расщеплён"""
    r = random.Random(seed); n = 5
    o = [(-W/2, -L/2), (W/2, -L/2)] + [(W/2 - W * k / n, L/2 - (r.uniform(.05, .2) if k % 2 == 0 else r.uniform(.45, .8))) for k in range(n + 1)]
    return hq.plate(o, T, None, .015)
def tuft(w, d, h, skirt=.2, bx_=.423):
    """стёганая подушка: выпуклый верх с ямками под четырьмя пуговицами и складками между ними; низ на z = -skirt"""
    U = [-1, -.95, -.76, -bx_, 0, bx_, .76, .95, 1]; bm = bmesh.new()
    def z(u, v):
        e = max(0, (1 - abs(u) ** 4)) ** .42 * max(0, (1 - abs(v) ** 4)) ** .42
        a, b = abs(abs(u) - bx_) < 1e-6, abs(abs(v) - bx_) < 1e-6
        return h * e * (.62 if a and b else .88 if a or b else 1)
    g = [[bm.verts.new((u * w / 2 * (1 - .05 * v ** 4), v * d / 2 * (1 - .05 * u ** 4), z(u, v))) for v in U] for u in U]
    n = len(U) - 1
    for i in range(n):
        for j in range(n): bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    rim = [g[i][0] for i in range(n)] + [g[n][j] for j in range(n)] + [g[i][n] for i in range(n, 0, -1)] + [g[0][j] for j in range(n, 0, -1)]
    lo = [[bm.verts.new((v.co.x * k, v.co.y * k, z_)) for v in rim] for k, z_ in ((1.0, -skirt * .75), (.97, -skirt))]
    for a, b in ((rim, lo[0]), (lo[0], lo[1])):
        for i in range(len(rim)): j = (i + 1) % len(rim); bm.faces.new((a[j], a[i], b[i], b[j]))
    bm.faces.new(lo[1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm
def stagger(m, mat, x, y0, y1, z, w, t, cuts):
    """ряд досок вдоль Y с разнесёнными стыками"""
    ys = [y0] + cuts + [y1]
    for a, b in zip(ys, ys[1:]): put(m, mat, bx(w, b - a - .035, t + RN.uniform(-.01, .01), .035), (x, (a + b) / 2, z), ax=1)
def spring(p, q, r, turns, w):
    p, q = V(p), V(q); d = q - p; e = d.normalized(); s = e.orthogonal().normalized(); u = e.cross(s); n = turns * 7
    pts = [p + d * i / n + (s * math.cos(i * 2 * math.pi / 7) + u * math.sin(i * 2 * math.pi / 7)) * r for i in range(n + 1)]
    return smk.sweep_round(pts, [(w * math.cos(i * 2 * math.pi / 5), w * math.sin(i * 2 * math.pi / 5)) for i in range(5)])
def chain(m, mat, p, q, sag, n, r=.13):
    p, q = V(p), V(q); d = (q - p).normalized()
    for i in range(n):
        t = (i + .5) / n; c = p.lerp(q, t) - V((0, 0, sag * 4 * t * (1 - t)))
        a = math.atan2(-(4 * sag * (1 - 2 * t)), (q - p).length)
        put(m, mat, smk._torus(r, r * .27, 8, 4), c, (V((0, 0, 1)).rotation_difference(d.cross(V((0, 0, 1))) if i % 2 else V((0, 0, 1)))).to_euler())

def lantern(m, p, s=1.0, metal=None):
    """шестигранный фонарь: поддон, стекло, шесть стоек, крыша-колокол с дымником и кольцо; p — низ, высота 1.75 s"""
    p = V(p); K = metal or T; hx = lambda prof: lathe([(r * s, z * s) for r, z in prof], 6)
    put(m, K, hx([(.42, 0), (.54, .05), (.54, .15), (.44, .22)]), p)
    put(m, L, hx([(.35, .2), (.41, .4), (.41, .8), (.35, .98)]), p)
    for k in range(6):
        a = k * math.pi / 3; e = V((math.cos(a), math.sin(a), 0)) * s
        put(m, K, KT.box(.08 * s, .08 * s, .8 * s), p + e * .425 + V((0, 0, .59 * s)), (0, 0, a))
    put(m, K, hx([(.36, .96), (.6, .97), (.6, 1.05), (.36, 1.24), (.2, 1.38)]), p)
    put(m, K, lathe([(r * s, z * s) for r, z in ((.13, 1.34), (.13, 1.46), (.21, 1.47), (.17, 1.54), (.05, 1.6), (0, 1.6))], 8, caps=False), p)
    put(m, F, smk._torus(.13 * s, .03 * s, 10, 5), p + V((0, 0, 1.7 * s)), (HP, 0, 0))
def lamp(m, pos, s=1.0): lantern(m, V(pos) - V((0, 0, .09 * s)), s)

def runner(m, x, yf, yr, w=0.8, sc=1.0, curl=True, tip_role=None, sec=None):
    """полоз: двутавровая полоса с загнутым хвостом и завитком спереди; возвращает точку кончика завитка"""
    tail = [(x, yr + 0.75, 0.74), (x, yr + 0.3, 0.42), (x, yr - 0.5, 0.3)]
    cp = [(x, yf + dy * sc, z if i < 2 else z * sc) for i, (dy, z) in enumerate(
        ((0, 0.3), (-1.1, 0.5), (-2.0, 1.15), (-2.5, 2.0), (-2.55, 2.9), (-2.2, 3.6), (-1.6, 3.85)))]
    pth = smooth_pts(tail + cp); n0 = next(i for i, p in enumerate(pth) if p.y < yf - 0.01)
    sc_ = [1.0 if i < n0 else 1.0 - 0.35 * ((i - n0) / (len(pth) - 1 - n0)) ** 2 for i in range(len(pth))]
    put(m, M, sweep_round(pth, sec or isec(w), sc_))
    tip = V(cp[-1])
    put(m, tip_role or T, sphere(0.42 * max(sc, 0.8)), tip + V((0, 0.1, 0.05)))
    return tip

def seat(m, x, z, ytop=0.4, w=2.6, back=True, own=False, loc=None, rot=None):
    """сиденье: дощатая рама, стёганая подушка с кантом, спинка на гнутых трубках с валиком. Дерево — только вдоль X"""
    W_, K = (SK + "Stand", SK + "Knob") if own else ("LightWood", T)
    M0 = Matrix.Translation(R(x, ytop, z)) if loc is None else Matrix.Translation(V(loc)) @ Euler(rot).to_matrix().to_4x4()
    def A(mat, bm, p=(0, 0, 0), r=(0, 0, 0), **k):
        X = M0 @ Matrix.Translation(V(p)) @ Euler(r).to_matrix().to_4x4(); put(m, mat, bm, X.translation, X.to_euler(), **k)
    for i in range(4): A(W_, bx(w - .06, .6, .15, .035), (0, -.945 + i * .63, .07), ax=0)
    A(S, tuft(w, w, .3, .22), (0, 0, .36))
    q = w / 2 - .03; c = .2                                                # кант по кромке подушки
    A(S, tube([(q - c, -q, .35), (q - .05, -q + .05, .35), (q, -q + c, .35), (q, q - c, .35), (q - .05, q - .05, .35), (q - c, q, .35), (-q + c, q, .35), (-q + .05, q - .05, .35),
               (-q, q - c, .35), (-q, -q + c, .35), (-q + .05, -q + .05, .35), (-q + c, -q, .35), (q - c, -q, .35)], .045))
    for sx in (-1, 1):
        for sy in (-1, 1): A(K, dome(.1, .06, 6), (sx * .55, sy * .55, .53))
        A(K, rbox(.05, w - .5, .1, .02), (sx * (w / 2 - .02), 0, .07))
    if back:
        yb, tilt = w / 2 + .1, -.16; Rt = Euler((tilt, 0, 0)).to_matrix(); c = V((0, yb, .98))
        at = lambda dx, dy, dz: c + Rt @ V((dx, dy, dz))
        A(S, tuft(w - .1, 1.2, .2, .2), at(0, -.02, -.02), (HP + tilt, 0, 0))
        A(S, smk.lathe([(.12, -(w - .2) / 2), (.2, -(w - .2) / 2 + .06), (.2, (w - .2) / 2 - .06), (.12, (w - .2) / 2)], 12), at(0, 0, .68), (0, HP, 0))
        for dz in (-.42, 0, .42): A(W_, bx(w - .24, .08, .3, .03), at(0, .2, dz), (tilt, 0, 0), ax=0)
        for sx in (-1, 1):
            X_ = sx * (w / 2 - .12)
            A(K, tube([at(X_, .16, -.95), at(X_, .16, .2), at(X_, .17, .84)], .085))
            A(K, lathe([(.08, -.15), (.15, -.07), (.165, .02), (.13, .11), (0, .165)], 11, caps=False), at(X_, .17, .92))
            for h in (-.27, .23): A(K, dome(.09, .05, 6), at(sx * .53, -.1, h), (HP + tilt, 0, 0))

def handle(m, x, p0, p1, half=1.15):
    """руль: стойка с муфтой, гнутая перекладина, кожаные рукоятки"""
    rods(m, F, [(x, p0[0], p0[1]), (x, p1[0], p1[1])], .12)
    y, z = p1[0] + .05, p1[1] + .05
    put(m, T, lathe([(.17, -.16), (.2, -.1), (.2, .1), (.17, .16)], 10), (x, y - .02, z - .03), along((0, p1[0] - p0[0], p1[1] - p0[1])))
    rods(m, F, [(x - half, y + .22, z + .02), (x - half * .55, y + .06, z + .06), (x, y, z), (x + half * .55, y + .06, z + .06), (x + half, y + .22, z + .02)], .095)
    for sx in (-1, 1):
        a, b = V((x + sx * half * .62, y + .085, z + .055)), V((x + sx * (half + .02), y + .225, z + .02))
        put(m, S, lathe([(.12, -.3), (.16, -.27), (.145, -.1), (.16, 0), (.145, .1), (.16, .27), (.12, .3)], 10), (a + b) / 2, along(b - a))

def bell(m, p, r=.17):
    """бубенец: шар с пояском и прорезью"""
    put(m, "Gold", lathe([(0, -r), (r * .75, -r * .68), (r * 1.06, 0), (r * .75, r * .68), (0, r)], 8), p)
    put(m, "Coal", KT.box(.035, r * 1.2, .05), V(p) - V((0, 0, r * .86)))

# ================================================================ корпус
def hull_curves():
    top, hood = smooth_path(SIDE_TOP, 2), smooth_path(HOOD_TOP, 2)
    front = smooth_path([(-9.3, 4.3), (-9.5, 3.9), (-9.46, 3.3), (-9.28, 2.5), (-9.05, 1.8), (-9.0, 1.25)], 3)
    return top, hood, front

def hood_shell(hood, front, x0=-XS, x1=XS, n=8):
    """капот: выпуклый поперёк, у бортов совпадает с линией поручня"""
    H = [(v[0], v[1], 0) for v in hood] + [(v[0], v[1], 1) for v in front[1:-1]] + [(front[-1][0], front[-1][1], 2), (-5.4, 1.25, 2), (-5.4, 4.42, 0)]
    secs = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n; k = 1 - (x / XS) ** 2
        secs.append([(x, y - (.16 * k if f == 1 else 0), z + (.16 * k if f == 0 else 0)) for y, z, f in H])
    return loft(secs)

def sleigh(m, broken=False, runners=True):
    top, hood, front = hull_curves()
    # --- настил: лаги, поперечины, доски вразбежку
    for sx in (-1, 0, 1): put(m, "DarkWood", bx(.5 if sx else .7, 17.8, .62, .06), (sx * 2.7, 0, 1.52))
    put(m, "DarkWood", bx(5.84, 23.0, .05), (0, 2.6, 1.83), ax=1)
    for sx in (-1, 1): put(m, "DarkWood", bx(.4, 5.2, .32, .05), (sx * 2.7, 11.55, 1.66))
    for yy in (-7.5, -2.5, 2.5, 7.5, 12.0): put(m, F, bx(5.6, .36, .3, .05), (0, yy, 1.14 if yy < 9 else 1.38))
    put(m, "DarkWood", bx(5.9, .3, .5, .06), (0, 14.1, 1.72))
    for i in range(9):
        xx = -2.64 + i * .66; cuts = [(-1.2, 3.4), (1.1, 8.98), (-3.0, 5.2)][i % 3]
        if broken and i in (1, 2, 6):
            put(m, "DarkWood", splint(6.4, .62, .14, i), (xx, -5.6, 1.93), (-HP, 0, 0)); put(m, "DarkWood", bx(.625, 6.2, .14, .035), (xx, 11.0, 1.93)); continue
        stagger(m, "DarkWood", xx, -8.95, 14.15, 1.93, .625, .14, list(cuts))
    # --- полозья, стойки, подкосы
    for sx in (-1, 1):
        x = sx * 2.6; snapped = broken and sx < 0
        if snapped:
            put(m, M, sweep_round(smooth_pts([(x, 13.95, .74), (x, 13.5, .42), (x, 12.7, .3), (x, 2, .3), (x - .08, -1.6, .36)]), isec()))
            put(m, M, sweep_round(smooth_pts([(x - 1.0, -4.2, .28), (x - 2.0, -7.4, .28), (x - 2.5, -9.2, .55), (x - 2.8, -10.2, 1.4), (x - 2.85, -10.4, 2.3), (x - 2.75, -10.0, 2.8)]), isec()))   # отломанный нос лежит рядом
        elif runners: runner(m, x, -9.5, 13.2, tip_role=SK + "Tip")
        if not runners: continue
        for y in (-6.0, 0.0, 6.0, 11.5):
            if snapped and y < -2:
                put(m, F, tube([(x, y, 1.2), (x + .1, y - .2, .8), (x + .5, y - .5, .5)], .17)); continue
            put(m, F, lathe([(.42, .5), (.4, .62), (.2, .76), (.2, .98), (.4, 1.1), (.4, 1.2)], 10, caps=False), (x, y, 0))
            for dy in (-.28, .28): bolt(m, T, (x, y + dy, .6), (0, 0, 1), .055)
            if y < 7:
                for dy in (-1.5, 1.5): rods(m, F, [(x, y + dy * .12, .66), (x, y + dy * .6, .82), (x, y + dy, 1.2)], .09)
    if runners and not broken:
        rods(m, SK + "Tip", [(-2.6, -11.7, 3.6), (2.6, -11.7, 3.6)], .2)
        for sx in (-1, 1):
            rods(m, M, smooth_path([(sx * 2.2, -11.7, 3.5), (sx * 2.2, -10.6, 2.75), (sx * 2.2, -9.3, 2.45)], 4), .12)
            put(m, SK + "Tip", sphere(.3, 10, 6), (sx * 2.6, -11.7, 3.6))
            put(m, SK + "Tip", lathe([(.2, -.16), (.28, -.1), (.28, .1), (.2, .16)], 12, caps=False), (sx * 1.5, -11.7, 3.6), (0, HP, 0))
    # --- борта
    a0 = math.atan2(5.45 - 5.1, 9.0 - 9.42); curl = []
    for i in range(12, -1, -1):
        t = i / 12; ang, rr = a0 - t * math.pi * 2.4, 0.55 * (1 - 0.72 * t)
        curl.append((9.42 + math.cos(ang) * rr, 5.1 + math.sin(ang) * rr, 1.0 - 0.35 * t))
    line = lambda dz, x, y0=-5.0, y1=8.6: [(x, v[0], v[1] - dz) for v in top if y0 < v[0] < y1]
    for sx in (-1, 1):
        xr, xo = sx * (XS - .17), sx * (XS + .02)
        if broken and sx < 0:                                              # борт сорван: лежит на снегу у саней
            poly = [(v[0], v[1] - 1.25) for v in top if v[0] < 5] + [(-5.6, 0), (4.4, 0), (4.9, .9), (4.2, 1.5)]
            bm = plate(poly, -.17, .17); c_ = V((-5.0, 5.4, .75)); r_ = (.05, 1.12, .16)
            put(m, B, crumple(bm, .1, .5, 2), c_, r_)
            Rm = Euler(r_).to_matrix()
            put(m, T, sweep([c_ + Rm @ V((0, v[0], v[1] - 1.17)) for v in top if v[0] < 5], ring(.15, 7)))
            for y in (-4.5, -1.5, 1.5, 4.5, 7.5): put(m, "DarkWood", splint(1.5 + RN.uniform(-.3, .4), .3, .26, int(y * 3)), (-2.88, y, 2.55), (0, 0, HP))   # голые стойки
            continue
        poly = [(v[0], v[1]) for v in top] + [(-5.6, 1.25), (9.0, 1.25)]
        put(m, B, plate(poly, sx * (XS - .3), sx * XS))
        # изнутри борт обшит досками с брусками
        for k in range(4): put(m, "LightWood", bx(.09, 13.7, .4, .03), (sx * (XS - .32), 1.55, 2.24 + k * .435))
        for y in (-5.2, -2.1, 1.5, 5.1, 8.25): put(m, "DarkWood", bx(.1, .3, 1.75, .03), (sx * (XS - .4), y, 2.9))
        path = [(xr, y, z) for y, z, _ in curl] + [(xr, v[0], v[1] + .1) for v in top[1:]] + [(xr, v[0], v[1] + .06) for v in hood[1:]]
        sc_ = [k for _, _, k in curl] + [1.0] * (len(path) - len(curl))
        put(m, T, sweep(path, ring(.18, 7), sc_)); put(m, T, sphere(.2, 10, 6), (xr, curl[0][0], curl[0][1]))
        put(m, T, sphere(.25, 10, 6), (xr, -5.6, 4.5))
        if SK == "Candy":
            for k in range(1, len(top) - 2, 2):
                put(m, B, sweep([(xr, top[k][0], top[k][1] + .1), (xr, top[k + 1][0], top[k + 1][1] + .1)], ring(.2, 8)))
        # молдинг-рамка повторяет линию борта: сверху двойная, снизу полоса с болтами
        for dz, r_ in ((.42, .06), (.56, .03)): put(m, T, sweep(line(dz, xo), ring(r_, 5 if r_ > .05 else 4)))
        lo = [(xo, y, 1.9) for y in (-4.98, 8.52)]; up = line(.42, xo)
        for a, b in ((lo[0], up[-1]), (lo[1], up[0]), (lo[0], lo[1])): rods(m, T, [a, b], .05)
        put(m, T, bx(.12, 14.5, .24, .04), (xo, 1.7, 1.5))
        for k in range(8): bolt(m, F, (sx * (XS + .08), -5.1 + k * 1.94, 1.5), (sx, 0, 0), .065)
        e = V((sx * XS, 6.2, 3.1))                                         # снежинка в медальоне
        put(m, T, smk._torus(.66, .06, 24, 6), e, (0, HP, 0))
        for k in range(3): put(m, T, KT.box(.09, 1.1, .08), e + V((sx * .02, 0, 0)), (math.radians(60 * k), 0, 0))
        for k in range(6):
            a_ = math.radians(60 * k); o_ = V((0, math.cos(a_), math.sin(a_)))
            for q in (-1, 1): put(m, T, KT.box(.07, .22, .06), e + o_ * .4 + V((sx * .02, 0, 0)) + V((0, math.cos(a_ + q * .9), math.sin(a_ + q * .9))) * .1, (a_ + q * .9, 0, 0))
        rivet(m, T, e + V((sx * .05, 0, 0)), (sx, 0, 0), .15)
        strap = [(xo + sx * .02, -4.6 + 7.6 * k / 8, 3.05 - .28 * math.sin(math.pi * k / 8)) for k in range(9)]      # ремень с бубенцами
        put(m, "Coal", sweep(strap, [(-.035, -.11), (.035, -.11), (.035, .11), (-.035, .11)]))
        for k in range(8): bell(m, V(strap[k]).lerp(V(strap[k + 1]), .5) + V((sx * .13, 0, -.12)))
        for k in (0, 8): bolt(m, T, V(strap[k]) + V((sx * .03, 0, 0)), (sx, 0, 0), .09)
        railfx(m, sx * (XS + .02), .72, 1.0, 15.0)
        f = V((sx * 2.75, -5.1, 4.55))                                     # фонарь на гнутой стойке у передка
        put(m, F, lathe([(.2, 0), (.2, .06), (.09, .14), (.07, .72), (.16, .8)], 8), f)
        lantern(m, f + V((0, 0, .78)), .5, F)
    # --- капот с фарой, валиком и приборной доской
    if broken:
        put(m, B, crumple(hood_shell(hood, front, -XS, .55, 6), .16, .7, 1, [((-1.6, -9.2, 4.3), 2.6, (0, .9, -1.0))]), (-.08, .1, -.1), (0, .05, .02))
        put(m, B, crumple(hood_shell(hood, front, .7, XS, 4), .1, .7, 5), (.1, 0, 0), (0, .0, -.03))
        put(m, "Coal", bx(5.4, 2.2, 1.9, .1), (0, -6.9, 2.4))
        lantern(m, (3.9, -10.3, .3), .8); put(m, T, tube([(-.3, -9.6, 3.2), (1.6, -9.75, 3.6), (3.2, -9.5, 4.1)], .2))
    else:
        put(m, B, hood_shell(hood, front))
        rods(m, T, [(-XS - .05, -9.36, 4.22), (-1.6, -9.5, 4.24), (0, -9.54, 4.25), (1.6, -9.5, 4.24), (XS + .05, -9.36, 4.22)], .21)
        for sx in (-1, 1): put(m, T, sphere(.29, 10, 7), (sx * (XS + .02), -9.36, 4.22))
        spine = [(v[0], v[1] + .17) for v in hood]                          # рёбра на капоте
        for x, r_ in ((0, .09), (-1.7, .05), (1.7, .05)):
            k = .16 * (x / XS) ** 2; put(m, T, sweep([(x, y, z - k) for y, z in spine], ring(r_, 6 if x == 0 else 5)))
        put(m, T, bx(6.3, .34, .26, .07), (0, -9.14, 1.98))
        for x in (-2.6, -1.3, 1.3, 2.6): bolt(m, F, (x, -9.31, 1.98), (0, -1, 0), .08)
        tl = (HP + .06, 0, 0)                                              # фара: ободок ступенькой, стекло линзой, решётка
        put(m, T, lathe([(.52, -.12), (.74, -.1), (.76, .04), (.62, .14), (.56, .12), (.52, .02)], 20, caps=False), (0, -9.64, 3.25), tl)
        put(m, L, lathe([(.56, 0), (.4, .1), (0, .15)], 20, caps=False), (0, -9.64, 3.25), tl)
        for sx in (-1, 1):                                                 # воздушные решётки по бокам от фары
            for k in range(3): put(m, F, bx(1.05, .08, .1, .02), (sx * 1.85, -9.56 + .03 * k, 3.55 - k * .3), (.1, 0, 0))
        put(m, T, bx(5.7, .1, .14, .03), (0, -5.34, 4.36))
        put(m, "LightWood", bx(5.3, .1, 1.3, .04), (0, -5.36, 3.5))        # приборная доска
        for gx in (-1.5, 1.5):
            put(m, T, lathe([(.31, 0), (.4, .02), (.4, .08), (.33, .11), (.3, .06)], 18, caps=False), (gx, -5.32, 3.55), (-HP, 0, 0))
            put(m, "Coal", lathe([(.32, 0), (0, .001)], 16, caps=False), (gx, -5.27, 3.55), (-HP, 0, 0))
            for k in range(7):
                a = math.radians(210 - k * 40); put(m, "White", KT.box(.07, .02, .025), (gx + math.cos(a) * .23, -5.262, 3.55 + math.sin(a) * .23), (0, -a, 0))
            put(m, "BulbRed", KT.box(.03, .02, .24), (gx + .04 * gx, -5.255, 3.62), (0, .5 * gx, 0))
        for x in (-.72, .72): put(m, T, lathe([(.1, 0), (.1, .05), (.05, .08), (.05, .2), (.1, .22), (.1, .3), (0, .32)], 8, caps=False), (x, -5.31, 3.25), (-HP, 0, 0))
        handle(m, 0, (-5.75, 2.7 + G), (-5.1, 3.55 + G))
    # --- сиденья
    for i, z in enumerate((-3.9, -.3, 3.3, 6.9)):
        if broken and i == 2:
            seat(m, 0, 0, loc=(5.6, 5.2, .55), rot=(.5, .12, .7)); continue
        seat(m, 0, z, back=i < 3, own=not broken)
    # --- спинка
    arch = [(x_, 5.25 + .42 * math.cos(math.pi * x_ / (2 * XS))) for x_ in [XS - 2 * XS * k / 12 for k in range(13)]]
    if broken:
        jag = [(XS, 3.6), (2.6, 3.0), (2.1, 3.9), (1.6, 3.5), (1.0, 4.6), (.5, 4.2), (.1, 4.95), (-.4, 4.4), (-1.0, 4.9), (-1.7, 4.6), (-2.2, 5.0), (-XS, 4.85)]
        put(m, B, crumple(plate(jag + [(-XS, 1.3), (XS, 1.3)], 8.38, 8.97, axis="y"), .06, .8, 3))
        for x, h, s_ in ((-2.2, 3.0, 4), (.0, 3.1, 5), (1.9, 2.0, 6)): put(m, "DarkWood", splint(h, .5, .16, s_), (x, 8.28, 1.95 + h / 2))
    else:
        put(m, B, plate(arch + [(-XS, 1.3), (XS, 1.3)], 8.38, 8.97, axis="y"))
        put(m, T, sweep([(x_, 8.7, z_ + .08) for x_, z_ in arch], rsec(.8, .36, .12)))
        for i in range(7): put(m, "LightWood", bx(.72, .1, 2.65 + .3 * math.cos((i - 3) * .45), .03), (-2.31 + i * .77, 8.35, 2.02 + (2.65 + .3 * math.cos((i - 3) * .45)) / 2))     # обшивка изнутри
        fr = [(x_ * .86, 9.0, z_ - .42) for x_, z_ in arch]                 # рамка снаружи
        put(m, T, sweep(fr, ring(.055, 6))); lo = [(s_ * XS * .86, 9.0, 2.3) for s_ in (1, -1)]
        for a, b in ((fr[0], lo[0]), (fr[-1], lo[1]), (lo[0], lo[1])): rods(m, T, [a, b], .055)
        emblem(m, R(0, 2.35, 9.02))
    # --- багажная площадка
    for sx in (-1, 1):
        for yy in (9.3, 14.05):
            if broken and sx > 0 and yy > 10: put(m, "LightWood", splint(.9, .34, .3, 9), (sx * 2.8, yy, 2.4)); continue
            put(m, "LightWood", bx(.34, .34, 1.3, .06), (sx * 2.8, yy, 2.65))
            put(m, T if not broken else F, lathe([(.2, 0), (.24, .05), (.12, .12), (.2, .28), (.12, .42), (0, .46)], 10, caps=False), (sx * 2.8, yy, 3.28))
        for h in (2.35, 2.9):
            if broken and sx > 0 and h > 2.5: continue
            put(m, "LightWood", bx(.16, 4.4, .3, .05), (sx * 2.8, 11.68, h))
        for yy in (10.9, 12.45):
            if not broken: put(m, F, bx(.05, .16, 1.0, .02), (sx * 2.9, yy, 2.6))
        put(m, F, smk._torus(.2, .045, 12, 5), (sx * 2.2, 14.29, 2.2), (0, HP, 0))
    for h in (2.35, 2.9):
        if not broken: put(m, "LightWood", bx(5.2, .16, .3, .05), (0, 14.05, h))
    if broken:
        put(m, "LightWood", splint(5.4, .3, .2, 12), (.5, 15.6, .14), (HP, 0, 1.2))
        for i, (px, py, a) in enumerate(((-6.4, .6, .5), (5.6, -3.5, -.8), (-4.4, 12.5, 1.9), (4.3, -.4, .3))):
            put(m, "DarkWood", splint(3.4 - .3 * i, .62, .15, 20 + i), (px, py, .1), (HP, 0, a))
        put(m, "Coal", hq.snow_pad(4.2, 5.0, .05, 1.3, 14), (.2, -6.5, 0))

def sleigh_old(m, broken=False, runners=True): return sleigh(m, True, runners)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hq_sled_parts.py"), encoding="utf-8").read(), globals())

# ================================================================ список моделей, размеры и заметки — из sled_models.py
scout = hauler = breaker = None
_tail = _src[_i3:]
_tail = _tail[:_tail.rindex("finish(")]
ONLY = os.environ.get("ONLY")                  # для быстрой пробы: только эти модели
exec(_tail, globals())
part_canopypack("PartCanopyPack")              # тент на снегу и в руках; на санях стоит PartCanopy
TARGET["PartCanopyPack"] = (1.9, 6.5, 1.4)
NOTES["PartCanopyPack"] = "Сложенный тент: так он лежит на снегу и в руках. На санях разворачивается в PartCanopy."
if ONLY:
    for k in [k for k in MODELS if k not in ONLY.split(",")]: MODELS.pop(k); hq.GRAIN.pop(k, None)
if PROF: print("\n".join(f"PROF {v:5} {k}" for k, v in sorted(PROFILE.items(), key=lambda q: -q[1])[:26])); sys.exit(0)
hq.build("Sled", OUT)
