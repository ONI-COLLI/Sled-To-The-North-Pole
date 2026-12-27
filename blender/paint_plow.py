"""Передний таран саней (PartPlow), ровный: щит поперёк саней, прямые балки, крепёжная плита на кузове. Цвета — от скина.
blender --background --factory-startup --python blender/paint_plow.py -- Models/PlowPainted [Модель,…]; затем то же с «bend» вместо имён — погнутая версия
Координаты саней (blender/hq_sled.py): центр Base = (0, 0, 1.6), перёд -Y, земля z 0. Кузов спереди y -9.2, загибы полозьев до y -12.31.
Картинки прозрачные: тень тёмным, блик и узор белым. Под ними цвет детали, узор на щите красит SledLook.paintBody (SurfaceAppearance.Color = Trim).
Имена: PlowBody, PlowTrim, PlowMetal, PlowFrame -> ClassicBody, ClassicTrim, ClassicMetal, ClassicFrame. …Bent — погнутая версия с той же картинкой."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_sledkit as SK
from paint_sledkit import *
W2, Z0, Z1 = 3.6, .34, 3.3
MARK = C(0, 255, 0)                                                          # узор: в overlay становится белым
def bow(x): return -13.05 + .3 * (abs(x) / W2) ** 2                          # щит чуть выгнут вперёд посередине
def face(x, t): return bow(x) + .30 * math.sin(PI * min(1, t * .95 + .03)) - .16 * t ** 3
def pt(x, t, d=0.0): return (x, face(x, t) + d, Z0 + (Z1 - Z0) * t)
def wear_(k): n = fbm(k.P, .22, 5); k.shadow(sm(.15, .75, n) * .2)

def PlowBody():
    kit_item("PlowBody", 1024, "Таран: щит со снежинкой, цвет корпуса скина", 3.0)
    T_ = [i / 7 for i in range(8)]; xs = [-W2 + 2 * W2 * i / 10 for i in range(11)]
    Lf(WHITE, [[pt(x, t) for t in T_] + [pt(x, t, .14) for t in reversed(T_)] for x in xs], .0, wear_, "candy")
    def late(k):
        S_ = SK.S; x, z = k.P[:, 0] / S_, k.P[:, 2] / S_; f = (k.N[:, 1] < -.3); dz = z - 1.9; r = np.hypot(x, dz)
        a = ((np.arctan2(x, dz) / (2 * PI) * 6 + .5) % 1 - .5) * PI / 3; u, v = r * np.cos(a), np.abs(r * np.sin(a))
        star = np.maximum(line(v, .075) * sm(.84, .8, u), np.maximum(line(u - v * .9 - .46, .075), line(u - v * .9 - .22, .062)) * sm(.26, .22, v)) * sm(.9, .86, r)
        ring = line(r - 1.08, .075); m = np.maximum(star, ring)
        q = np.maximum(np.abs(x) - 3.22, np.abs(z - 1.9) - 1.12); hole = sm(1.22, 1.3, r); m = np.maximum(m, line(q, .06) * hole)                  # рамка
        for s in (-1, 1): m = np.maximum(m, sm(.05, 0, np.abs(np.abs(x - s * 2.25) * 1.0 + np.abs(dz) - .62) - .055)); m = np.maximum(m, sm(.05, 0, np.abs(x - s * 2.25) + np.abs(dz) - .24))
        k.over(MARK, m * f)
    ITEMS["PlowBody"]["parts"][-1]["late"] = late

def PlowTrim():
    kit_item("PlowTrim", 512, "Таран: верхний брус, стойки и болты, цвет отделки скина", 3.0)
    Tb(WHITE, [(x, face(x, 1) + .05, Z1 + .08) for x in (-W2, -1.8, 0, 1.8, W2)], .17, 10, 3, wear_, "candy")
    for s in (-1, 1):
        Bl(WHITE, .27, (s * W2, face(W2, 1) + .05, Z1 + .08), n=12)
        Tb(WHITE, [pt(s * W2, t, .06) for t in (-.03, .3, .55, .8, 1)], .13, 8, 2, wear_, "candy")
        for z in (1.5, 2.3):
            for x in (.62, 2.0): Lt(WHITE, [(.13, 0), (.13, .07), (.07, .11), (0, .11)], (s * x, -9.5, z), (PI2, 0, 0), 6)                       # болты плиты
        Lt(WHITE, [(.26, -.13), (.3, -.08), (.3, .08), (.26, .13)], (s * 1.35, -10.62, 1.9), (PI2, 0, 0), 14, None, "candy")                    # хомут на балке

def PlowMetal():
    kit_item("PlowMetal", 512, "Таран: нож из трёх секций, штоки", 3.0)
    for i in range(3):
        a, b = -W2 + 2 * W2 * i / 3 + .03, -W2 + 2 * W2 * (i + 1) / 3 - .03
        Lf(WHITE, [[(x, bow(x) + dy, z) for dy, z in ((-.1, .1), (.1, .06), (.14, .62), (-.03, .62))] for x in (a, (a + b) / 2, b)], .02, wear_)
    for s in (-1, 1): Tb(WHITE, [(s * 1.35, -11.5, 2.42), (s * 1.35, -12.75, 2.86)], .1, 8, 1, None, "candy")

def PlowFrame():
    kit_item("PlowFrame", 1024, "Таран: плита на кузове, две прямые балки, рёбра", 3.0)
    Bx(WHITE, (4.7, .42, 1.2), (0, -9.29, 1.9), r=.07, fn=wear_, dens=.8)                                                                          # плита на кузове
    Lf(WHITE, [[(x, face(x, (z - Z0) / (Z1 - Z0)) + d, z) for d, z in ((.1, 1.76), (.4, 1.76), (.4, 2.04), (.1, 2.04))] for x in (-3.3, -1.7, 0, 1.7, 3.3)], .02, wear_, dens=.7)      # поперечина за щитом, по его выгибу
    for s in (-1, 1):
        Br(WHITE, (s * 1.35, -9.4, 1.9), (s * 1.35, -12.6, 1.9), .42, .42, wear_, r=.06)                                                          # балка: ровно вдоль саней
        Tb(WHITE, [(s * 1.35, -10.55, 2.09), (s * 1.35, -11.6, 2.46)], .17, 10, 1, wear_)                                                          # гильза подкоса
        for x in (.45, 1.35, 2.3, 3.2): Lf(WHITE, [[(s * x + dx, face(x, t) + d, Z0 + (Z1 - Z0) * t) for dx, d in ((-.07, .1), (.07, .1), (.07, .32), (-.07, .32))] for t in (.05, .3, .55, .8, .97)], .015, wear_, dens=.6)
    Br(WHITE, (-1.35, -11.1, 1.9), (1.35, -11.1, 1.9), .3, .3, wear_, r=.05)

ALL = {f.__name__: f for f in (PlowBody, PlowTrim, PlowMetal, PlowFrame)}
def over_mark(D, n):
    f = os.path.abspath(os.path.join(D, f"T_{n}.png")); im = bpy.data.images.load(f, check_existing=False); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(-1, 4)
    m = np.clip(a[:, 1] - np.maximum(a[:, 0], a[:, 2]), 0, 1); L = np.where(m > .02, 1, a[:, :3].mean(1)); b = float(np.percentile(L[m < .02], 70))
    d = np.clip((b - L) / b * 1.15, 0, .85); g = np.clip((L - b) / max(.02, 1 - b), 0, 1) * .12; o = np.empty_like(a)
    o[:, :3] = np.where((d > 0)[:, None], np.array([.10, .07, .20], np.float32), 1); o[:, 3] = np.where(d > 0, d, g)
    o[:, :3] = np.where((m > .02)[:, None], 1, o[:, :3]); o[:, 3] = np.where(m > .02, np.maximum(m, .0), o[:, 3])
    t = bpy.data.images.new("ov" + n, w, h, alpha=True); t.pixels.foreach_set(o.ravel()); t.filepath_raw = f; t.file_format = 'PNG'; t.save()
def bend(D):
    """погнутый таран: щит смят с одного края и перекошен, балки повело. Развёртка и картинка те же"""
    import bmesh
    from mathutils import noise as mn
    dents = [(V((.5, -12.9, 3.1)), V((-.15, .8, -.7)), 1.5, .6), (V((-1.1, -13, 1.1)), V((.1, 1, .2)), 1.3, .4), (V((-3.7, -12.8, 3.2)), V((.6, -.5, -.7)), 1.3, .55)]
    def f(p):
        q = p.copy(); k = min(1, max(0, (-9.6 - p.y) / 3))                    # у кузова крепление стоит на месте
        for c, d, r, h in dents:
            u = (p - c).length / r
            if u < 1: q += d * h * (1 - u * u) ** 2
        a = .13 * k; x, z = q.x, q.z - 1.9; q.x, q.z = x * math.cos(a) - z * math.sin(a), 1.9 + x * math.sin(a) + z * math.cos(a)
        q.y += .09 * (q.x - 3.4) * k; q.z += .12 * k                          # щит уходит только вперёд: сзади загибы полозьев
        return q + V(mn.noise_vector(p * 1.7)) * .05 * k
    for n in ALL:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        with bpy.data.libraries.load(os.path.abspath(f"{D}/{n}.blend")) as (a, b): b.objects = [n]
        o = b.objects[0]; bpy.context.scene.collection.objects.link(o); bm = bmesh.new(); bm.from_mesh(o.data)
        for _ in range(2): bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 1.0], cuts=1, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for v in bm.verts: v.co = f(v.co)
        bm.to_mesh(o.data); bm.free(); me = o.data
        if "custom_normal" in me.attributes: me.attributes.remove(me.attributes["custom_normal"])
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(48)); o.name = me.name = n + "Bent"
        bpy.data.libraries.write(os.path.abspath(f"{D}/{n}Bent.blend"), {o}, fake_user=True); print("BENT", n, len(me.polygons), flush=True)
if __name__ == "__main__":
    if "bend" in sys.argv: bend(sys.argv[sys.argv.index("--") + 1]); sys.exit()
    soften(); run(ALL); D_ = sys.argv[sys.argv.index("--") + 1]; [over_mark(D_, n) for n in ALL if n in ITEMS]
