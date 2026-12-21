"""Звери из поля расстояний (sculpt.py): одна гладкая шкура без стыков, мех в нормалях, мало треугольников.
Морда смотрит в -Y, низ на z = 0, 1 единица = 1 stud.
Подвижные части — отдельные роли «Материал-Часть»: у волка лапы FrontLUp/FrontLLow/…, у йети ArmL/HandL, у вороны WingL/WingR.
Точки вращения те же, что раньше (WolfFX, WolfService, EnemyService их не меняют)."""
import math
from mathutils import Vector
import numpy as np
import kit
from kit import put, sphere, TARGET, NOTES, AUDIT_SKIP
from sculpt import ell, ball, cone, chain, U, cut, fur, rough, mirror_x, sculpt, rbox, inter

R = math.radians
V = lambda *a: Vector(a)

PIVOTS = {}   # модель -> {кость: (точка вращения, родитель)} — для скриптов игры и превью

def half(p, n):
    """полупространство: < 0 по одну сторону плоскости (точка p, нормаль n смотрит в отделяемую часть)"""
    p = np.asarray(p, float); n = np.asarray(n, float); n = n / np.linalg.norm(n)
    return lambda P: (P - p) @ n

def split(m, shape, p, n, overlap, lo, hi, body_tris, part_lo, part_hi, part_tris, paint, bone, **kw):
    """одна шкура, разрезанная плоскостью на тело и подвижную часть; часть заходит в тело на overlap — без щели при повороте"""
    h = half(p, n)
    sculpt(m, inter(shape, h, k=0.01), lo, hi, body_tris, paint, **kw)
    role = kw.pop("role", None)
    sculpt(m, inter(shape, lambda P: -(h(P) + overlap), k=0.01), part_lo, part_hi, part_tris, paint,
           role=(lambda mt: (role(mt) if role else mt) + "-" + bone), **kw)

def pivot(m, bone, at, parent="Body"):
    PIVOTS.setdefault(m, {})[bone] = (tuple(round(v, 3) for v in at), parent)

def eyes(m, mat, pts, r):
    for p in pts:
        put(m, mat, sphere(r, 10, 7, (1, 0.75, 0.9)), p, smooth=True)

# ================================================================ волк и вожак
WOLF_LEGS = {   # кость: (начало, конец) при s = 1 — как в старом скелете, по ним вращает WolfFX
    "Front": ((-1.8, 2.9), (-1.7, 1.55), (-1.85, 0.2)),
    "Back":  ((1.75, 2.9), (2.25, 1.6), (1.95, 0.2)),
}

def wolf(m, s, furm, dark, light, body_tris=1350, leg_tris=110):
    S = lambda x, y, z: (x * s, y * s, z * s)
    sv = lambda v: v * s
    # ---- корпус: грудь, рёбра, поясница, таз — с плавной талией
    torso = U(
        ell(S(0, -1.05, 3.2), S(1.22, 1.75, 1.38)),          # грудная клетка
        ell(S(0, 0.35, 3.22), S(0.98, 1.3, 1.0)),             # поясница, тоньше
        ell(S(0, 1.55, 3.12), S(1.02, 1.12, 1.08)),           # таз
        ell(S(0, -1.95, 2.85), S(0.85, 0.75, 0.95)),          # грудь вперёд
        k=sv(0.9))
    torso = cut(torso, ell(S(0, 0.4, 1.75), S(1.4, 1.6, 0.55)), k=sv(0.7))   # подтянутый живот
    neck = cone(S(0, -1.9, 3.55), S(0, -2.95, 4.25), sv(1.0), sv(0.62))
    ruff = ell(S(0, -2.25, 3.75), S(1.15, 0.85, 1.25))                    # грива на шее
    skull = ell(S(0, -3.3, 4.4), S(0.74, 0.82, 0.66))
    cheeks = mirror_x(ell(S(0.42, -3.6, 4.15), S(0.38, 0.5, 0.36)))
    muzzle = cone(S(0, -3.75, 4.22), S(0, -4.85, 4.0), sv(0.43), sv(0.24))
    jaw = cone(S(0, -3.7, 3.92), S(0, -4.6, 3.8), sv(0.36), sv(0.18))
    brow = mirror_x(ell(S(0.33, -3.75, 4.62), S(0.24, 0.3, 0.16)))
    ears = mirror_x(ell(S(0.46, -3.05, 4.95), S(0.24, 0.11, 0.48), (R(-12), R(14), 0)))
    tail = chain([S(0, 2.35, 3.55), S(0, 3.3, 3.1), S(0, 4.05, 2.55), S(0, 4.45, 2.05)], [sv(0.3), sv(0.44), sv(0.38), sv(0.12)], k=sv(0.2))
    head = U(skull, cheeks, muzzle, jaw, brow, k=sv(0.3))
    head = U(head, ears, k=sv(0.08))
    head = cut(head, mirror_x(ball(S(0.36, -3.98, 4.5), sv(0.16))), k=sv(0.06))      # глазницы
    head = cut(head, cone(S(0, -4.0, 3.86), S(0, -4.95, 3.84), sv(0.06), sv(0.05)), k=sv(0.04))   # линия пасти
    shape = U(fur(torso, sv(0.045), 2.6 / s, 1, (1, 1.6, 1)),
              fur(U(neck, ruff, k=sv(0.6)), sv(0.07), 2.2 / s, 2, (1, 1, 1.8)),
              k=sv(0.5))
    shape = U(shape, fur(head, sv(0.02), 4.0 / s, 3), k=sv(0.45))

    def paint_body(c, n):
        x, y, z = c.x / s, c.y / s, c.z / s
        if y > 4.0: return light                                          # кончик хвоста
        if z < 2.55 and y > -2.6: return light                            # брюхо
        if y < -1.7 and y > -3.0 and z < 3.7 and n.y < -0.2: return light  # грудь и горло
        if y < -3.55 and (z < 3.95 or n.z < -0.35): return light          # низ морды
        if y < -3.3 and abs(x) > 0.38 and z < 4.3 and n.z < 0.3: return light   # щёки
        if n.z > 0.42 and z > 3.55 and -2.4 < y < 3.8: return dark          # седловина и хвост сверху
        if y > -3.3 and y < -2.7 and z > 4.6: return dark                 # уши
        return furm
    # голова с верхом шеи — отдельная деталь Head (кивает и смотрит по сторонам), хвост — Tail
    split(m, shape, S(0, -2.5, 3.95), (0, -1, 0.6), 0.25 * s, S(-1.5, -5.1, 1.3), S(1.5, 3.0, 5.7), body_tris - 420,
          S(-1.3, -5.1, 2.8), S(1.3, -1.9, 5.7), 420, paint_body, "Head", normal_eps=0.03 * s, refine=1)
    pivot(m, "Head", S(0, -2.45, 3.9))
    sculpt(m, fur(tail, sv(0.07), 2.4 / s, 4, (1, 2.2, 1)), S(-0.8, 1.9, 1.4), S(0.8, 4.8, 4.3), 150,
           lambda c, n: light if c.y / s > 4.0 else (dark if n.z > 0.42 else furm), normal_eps=0.03 * s, refine=0,
           role=lambda mt: mt + "-Tail")
    pivot(m, "Tail", S(0, 2.35, 3.55))
    eyes(m, "EyeGlow-Head", [V(*S(x, -4.02, 4.52)) for x in (-0.34, 0.34)], 0.12 * s)
    put(m, "Coal-Head", sphere(0.2 * s, 10, 7, (1.25, 1, 0.85)), S(0, -4.97, 4.06), smooth=True)

    # ---- лапы: верх (плечо или бедро до сустава) и низ (до лапы), стороны L = +x
    for side, x in (("L", 0.72), ("R", -0.72)):
        for kind, (a, b, c) in WOLF_LEGS.items():
            A, B, C = S(x, a[0], a[1]), S(x, b[0], b[1]), S(x, c[0], c[1])
            if kind == "Front":
                up = U(ell(S(x * 0.92, a[0], a[1] - 0.25), S(0.45, 0.62, 0.8)),            # лопатка уходит в корпус
                       cone(S(x, a[0], a[1] - 0.4), B, sv(0.38), sv(0.25)), k=sv(0.35))
                low = U(cone(B, S(x, c[0] + 0.05, 0.42), sv(0.25), sv(0.17)),
                        ell(S(x, c[0] - 0.12, 0.2), S(0.27, 0.4, 0.19)), k=sv(0.18))
            else:
                up = U(ell(S(x * 0.9, a[0] + 0.15, a[1] - 0.3), S(0.55, 0.85, 0.85)),       # мощное бедро
                       cone(S(x, a[0] + 0.3, a[1] - 0.5), B, sv(0.42), sv(0.25)), k=sv(0.45))
                hock = S(x, c[0] + 0.25, 0.85)
                low = U(cone(B, hock, sv(0.24), sv(0.16)), cone(hock, S(x, c[0], 0.38), sv(0.16), sv(0.15)),
                        ell(S(x, c[0] - 0.12, 0.2), S(0.27, 0.4, 0.19)), k=sv(0.15))
            ul = (min(A[0], B[0]) - 0.9 * s, min(A[1], B[1]) - 1.0 * s, B[2] - 0.4 * s)
            uh = (max(A[0], B[0]) + 0.9 * s, max(A[1], B[1]) + 1.0 * s, A[2] + 0.75 * s)
            pivot(m, f"{kind}{side}Up", A); pivot(m, f"{kind}{side}Low", B, f"{kind}{side}Up")
            sculpt(m, fur(up, sv(0.035), 3.2 / s, 7, (1, 1, 2)), ul, uh, leg_tris, mat=f"{furm}-{kind}{side}Up", normal_eps=0.025 * s)
            ll = (C[0] - 0.5 * s, min(B[1], C[1]) - 0.7 * s, -0.05 * s)
            lh = (C[0] + 0.5 * s, max(B[1], C[1]) + 0.7 * s, B[2] + 0.35 * s)
            sculpt(m, fur(low, sv(0.02), 4 / s, 8, (1, 1, 2)), ll, lh, leg_tris,
                   paint=lambda c, n: dark if c.z < 0.36 * s else furm, normal_eps=0.02 * s,
                   role=lambda mt, t=f"-{kind}{side}Low": mt + t, refine=0)
    TARGET[m] = (3.0 * s, 9.6 * s, 5.6 * s)


# ================================================================ олень (стоит у дороги)
def deer(m="Deer", body_tris=1350, antler_tris=360):
    furm, light = "DeerFur", "WolfLight"
    torso = U(ell((0, 0.2, 4.45), (1.12, 2.4, 1.18)), ell((0, -1.6, 4.55), (1.05, 1.1, 1.28)),
              ell((0, 2.0, 4.55), (1.05, 1.05, 1.12)), k=0.8)
    torso = cut(torso, ell((0, 0.3, 2.95), (1.5, 1.9, 0.5)), k=0.6)
    neck = cone((0, -1.9, 5.0), (0, -2.95, 6.75), 0.78, 0.44)
    head = U(ell((0, -3.2, 7.0), (0.55, 0.72, 0.55)), cone((0, -3.5, 6.92), (0, -4.5, 6.6), 0.42, 0.25),
             mirror_x(ell((0.62, -3.0, 7.4), (0.42, 0.09, 0.17), (0, R(-25), R(-10)))), k=0.2)
    tail = ell((0, 3.0, 5.0), (0.26, 0.2, 0.38), (R(-25), 0, 0))
    legs = []
    for x in (0.62, -0.62):
        legs.append(chain([(x, -1.7, 4.1), (x, -1.75, 2.45), (x, -1.62, 1.0), (x, -1.7, 0.18)], [0.4, 0.2, 0.15, 0.16], k=0.1))
        legs.append(U(ell((x * 0.9, 2.15, 3.9), (0.5, 0.95, 0.95)),
                      chain([(x, 2.2, 3.4), (x, 2.55, 2.45), (x, 2.15, 1.05), (x, 2.15, 0.18)], [0.38, 0.2, 0.15, 0.16], k=0.1), k=0.4))
    shape = U(fur(torso, 0.03, 2.5, 11, (1, 1.8, 1)), fur(neck, 0.05, 2.5, 12, (1, 1, 2)), k=0.6)
    shape = U(shape, head, k=0.35)
    shape = U(shape, tail, k=0.3)
    def paint(c, n):
        if c.z < 0.38: return "Coal"
        if c.y > 2.75 and n.y > 0.35 and 4.0 < c.z < 5.3 and abs(c.x) < 0.75: return light   # белое «зеркало»
        if 2.9 < c.z < 3.6 and abs(c.y) < 1.6 and abs(c.x) < 0.7 and n.z < -0.6: return light   # брюхо
        if c.y < -3.9 and n.z < -0.2: return light                              # подбородок
        return furm
    # голова с шеей — Head (пасётся, оглядывается), каждая нога — своя деталь от плеча или бедра
    split(m, shape, (0, -2.1, 5.45), (0, -1.05, 1.75), 0.3, (-1.4, -3.2, 2.6), (1.4, 3.4, 6.0), body_tris - 560,
          (-1.4, -4.9, 4.6), (1.4, -1.3, 8.0), 560, paint, "Head", normal_eps=0.03, refine=1)
    pivot(m, "Head", (0, -2.0, 5.2))
    for leg, (kind, side) in zip(legs, (("Front", "L"), ("Back", "L"), ("Front", "R"), ("Back", "R"))):
        x = 0.62 if side == "L" else -0.62
        y0 = -1.7 if kind == "Front" else 2.15
        sculpt(m, fur(leg, 0.02, 4, 14), (x - 0.9, y0 - 1.3, -0.05), (x + 0.9, y0 + 1.4, 4.9), 130,
               lambda c, n: "Coal" if c.z < 0.38 else furm, normal_eps=0.02, refine=0, role=lambda mt, b=kind + side: mt + "-" + b)
        pivot(m, kind + side, (x, y0, 4.1 if kind == "Front" else 3.95))
    ant = []
    for sx in (1, -1):
        b = (sx * 0.32, -3.05, 7.45)
        main = [b, (sx * 0.75, -2.95, 8.2), (sx * 1.25, -2.65, 9.0), (sx * 1.5, -2.2, 9.9)]
        ant.append(chain(main, [0.12, 0.1, 0.08, 0.05], k=0.05))
        for p, d in (((sx * 0.75, -2.95, 8.2), (sx * 0.85, -3.7, 8.9)), ((sx * 1.25, -2.65, 9.0), (sx * 1.75, -3.2, 9.6))):
            ant.append(cone(p, d, 0.08, 0.04))
    sculpt(m, rough(U(*ant, k=0.08), 0.012, 6, 13), (-2.0, -3.9, 7.2), (2.0, -1.9, 10.1), antler_tris, mat="Antler-Head", normal_eps=0.015)
    eyes(m, "Coal-Head", [V(x, -3.68, 7.12) for x in (-0.38, 0.38)], 0.1)
    put(m, "Coal-Head", sphere(0.2, 10, 7, (1.2, 1, 0.9)), (0, -4.6, 6.66), smooth=True)
    TARGET[m] = (4, 8, 10)

# ================================================================ заяц (сидит)
def hare(m="Hare", tris=800):
    body = U(ell((0, 0.25, 0.88), (0.78, 1.0, 0.84)), mirror_x(ell((0.45, 0.5, 0.62), (0.38, 0.72, 0.55))),
             ell((0, -0.55, 1.65), (0.5, 0.56, 0.48)), mirror_x(ell((0.25, -0.75, 1.5), (0.28, 0.3, 0.26))), k=0.3)
    ears = mirror_x(U(ell((0.2, -0.42, 2.55), (0.14, 0.08, 0.62), (R(8), R(14), 0)), k=0.05))
    paws = mirror_x(U(cone((0.25, -0.72, 0.75), (0.24, -0.88, 0.12), 0.15, 0.12),
                      ell((0.48, -0.15, 0.12), (0.2, 0.58, 0.13)), k=0.1))
    tail = ball((0, 1.22, 0.85), 0.27)
    shape = U(fur(body, 0.03, 5, 21), ears, paws, fur(tail, 0.05, 6, 22), k=0.18)
    pt = lambda c, n: "Coal" if c.z > 2.85 else "WolfLight"
    split(m, shape, (0, -0.3, 1.38), (0, -0.8, 0.77), 0.12, (-1.0, -1.0, -0.05), (1.0, 1.55, 1.9), tris - 330,
          (-0.9, -1.15, 0.9), (0.9, 0.3, 3.3), 330, pt, "Head", normal_eps=0.012, refine=1)
    pivot(m, "Head", (0, -0.3, 1.35))
    eyes(m, "Coal-Head", [V(x, -0.93, 1.78) for x in (-0.3, 0.3)], 0.075)
    put(m, "Carrot-Head", sphere(0.07, 8, 5), (0, -1.1, 1.55), smooth=True)
    TARGET[m] = (1.8, 2.6, 3.2)

# ================================================================ снегирь
def bird(m="Bird", tris=360):
    body = U(ell((0, 0, 0.45), (0.36, 0.5, 0.37)), ball((0, -0.32, 0.74), 0.27), k=0.15)
    wings = mirror_x(ell((0.3, 0.1, 0.55), (0.08, 0.36, 0.17), (R(-12), 0, R(6))))
    tail = ell((0, 0.72, 0.52), (0.14, 0.36, 0.05), (R(-12), 0, 0))
    shape = U(body, wings, tail, k=0.05)
    def paint(c, n):
        if c.z > 0.83 or (c.y < -0.5 and c.z > 0.72): return "Coal"      # чёрная шапочка
        if abs(c.x) > 0.3 or c.y > 0.5: return "Coal"                    # крылья и хвост
        if c.z < 0.78 and (n.y < 0.15 or n.z < -0.2) and c.y < 0.3: return "BirdRed"
        return "WolfFur"
    split(m, shape, (0, -0.2, 0.62), (0, -0.75, 0.66), 0.06, (-0.5, -0.5, 0.0), (0.5, 1.15, 0.9), tris - 150,
          (-0.35, -0.65, 0.4), (0.35, -0.05, 1.05), 150, paint, "Head", normal_eps=0.008, refine=0)
    pivot(m, "Head", (0, -0.2, 0.6))
    sculpt(m, cone((0, -0.55, 0.72), (0, -0.72, 0.68), 0.07, 0.015), (-0.15, -0.8, 0.55), (0.15, -0.45, 0.85), 30, mat="Coal-Head", normal_eps=0.005)
    sculpt(m, U(*[cone((x, 0.05, 0.15), (x, 0.08, -0.01), 0.025, 0.02) for x in (-0.12, 0.12)], k=0.01),
           (-0.25, -0.1, -0.05), (0.25, 0.2, 0.25), 30, mat="Coal", normal_eps=0.005)
    eyes(m, "Coal-Head", [V(x, -0.52, 0.8) for x in (-0.13, 0.13)], 0.04)
    TARGET[m] = (0.8, 1.4, 1.0)

# ================================================================ йети
def yeti(m="Yeti", body_tris=2600):
    legs = mirror_x(U(ell((1.9, 0.3, 3.3), (1.45, 1.55, 2.3)), ell((1.9, 0.1, 1.45), (1.2, 1.3, 1.5)),
                      ell((1.9, -0.5, 0.42), (1.15, 1.7, 0.5)), k=0.6))
    torso = U(ell((0, 0.4, 5.4), (2.9, 2.3, 2.2)), ell((0, 0.2, 8.0), (3.5, 2.7, 2.8)),
              ell((0, 1.0, 10.1), (3.0, 2.3, 1.9)), mirror_x(ell((2.6, 0.3, 9.7), (1.3, 1.5, 1.3))), k=1.2)
    head = U(ell((0, -1.0, 11.1), (1.65, 1.65, 1.55)), ell((0, -2.25, 10.85), (1.2, 0.75, 1.0)),
             ell((0, -2.5, 11.75), (1.35, 0.4, 0.3), (R(-12), 0, 0)), k=0.45)
    head = cut(head, U(ell((0, -3.0, 10.45), (0.62, 0.3, 0.16)), mirror_x(ball((0.55, -2.95, 11.32), 0.27)), k=0.05), k=0.08)
    shape = U(fur(legs, 0.14, 1.1, 31, (1, 1, 1.6)), fur(torso, 0.16, 0.9, 32, (1, 1, 1.5)), k=0.9)
    shape = U(shape, fur(head, 0.06, 1.5, 33), k=0.7)
    toes = mirror_x(U(*[cone((1.9 + k * 0.5, -1.8, 0.35), (1.9 + k * 0.5, -2.3, 0.3), 0.17, 0.05) for k in (-1, 0, 1)], k=0.02))
    shape = U(shape, toes, k=0.05)
    def paint(c, n):
        if c.z < 0.95 and c.y < 0.3: return "YetiSkin"
        if c.y < -2.2 and c.z < 0.6: return "Horn"
        if c.y < -1.4 and (c.x / 1.7) ** 2 + ((c.z - 8.3) / 1.45) ** 2 < 1 and n.y < -0.45: return "YetiSkin"
        if c.y < -1.9 and 9.95 < c.z < 11.55 and abs(c.x) < 1.25 and n.y < -0.3: return "YetiSkin"
        return "YetiFur"
    split(m, shape, (0, -0.75, 10.35), (0, -0.6, 1), 0.4, (-4.2, -3.4, -0.05), (4.2, 3.6, 12.4), body_tris - 700,
          (-2.6, -3.4, 9.0), (2.6, 1.4, 13.2), 700, paint, "Head", normal_eps=0.06, refine=1)
    pivot(m, "Head", (0, -0.6, 10.2))
    horns = mirror_x(chain([(1.15, -0.9, 12.15), (2.2, -0.6, 12.9), (2.55, -1.35, 13.75)], [0.34, 0.26, 0.06], k=0.1))
    fangs = mirror_x(cone((0.55, -2.95, 10.4), (0.55, -2.95, 9.95), 0.17, 0.03))
    sculpt(m, rough(horns, 0.02, 4, 34), (-3.0, -1.8, 11.6), (3.0, 0.0, 14.0), 300, mat="Horn-Head", normal_eps=0.02)
    sculpt(m, fangs, (-0.85, -3.25, 9.8), (0.85, -2.65, 10.6), 80, mat="White-Head", normal_eps=0.01)
    eyes(m, "EyeGlow-Head", [V(x, -2.98, 11.33) for x in (-0.55, 0.55)], 0.22)
    put(m, "Coal-Head", sphere(1.0, 12, 6, (0.58, 0.18, 0.13)), (0, -2.85, 10.45), smooth=True)
    for sx, arm, hand in ((-1, "ArmL", "HandL"), (1, "ArmR", "HandR")):
        sh = (sx * 3.3, 0.2, 9.7); el = (sx * 4.4, -0.4, 6.4); wr = (sx * 4.7, -1.0, 3.6)
        a = U(ell(sh, (1.55, 1.6, 1.5)), cone(sh, el, 1.3, 1.05), ell(el, (1.15, 1.15, 1.3)), cone(el, wr, 1.1, 0.85), k=0.5)
        sculpt(m, fur(a, 0.12, 1.2, 40 + sx, (1, 1, 1.8)), (min(sh[0], wr[0]) - 2, -2.6, 2.4), (max(sh[0], wr[0]) + 2, 2.0, 11.4), 520,
               mat=arm, normal_eps=0.05)
        pivot(m, arm, sh)
        w = (wr[0], wr[1], wr[2] - 0.8)
        h = U(ell(w, (1.0, 1.1, 1.0)), *[cone((wr[0] + k * 0.45, wr[1] - 0.45, wr[2] - 1.3), (wr[0] + k * 0.45, wr[1] - 0.75, wr[2] - 2.15), 0.26, 0.14)
                                        for k in (-1, 0, 1)], k=0.25)
        sculpt(m, h, (wr[0] - 1.6, wr[1] - 1.6, wr[2] - 2.6), (wr[0] + 1.6, wr[1] + 1.4, wr[2] + 0.5), 260, mat=hand, normal_eps=0.03)
    TARGET[m] = (10.8, 5.8, 13.9)
    AUDIT_SKIP[m] = {"zfight", "floating"}

# ================================================================ ворона (летит, центр тела в начале координат)
def crow(m="Crow", body_tris=900, wing_tris=320):
    body = U(ell((0, 0.1, 0), (0.6, 1.15, 0.58)), ball((0, -1.0, 0.25), 0.5), cone((0, -0.5, 0.15), (0, -1.0, 0.25), 0.55, 0.45),
             ell((0, 1.65, 0.08), (0.7, 0.95, 0.09), (R(8), 0, 0)), k=0.25)
    split(m, fur(body, 0.025, 3.5, 51, (1, 2, 1)), (0, -0.72, 0.15), (0, -1, 0.15), 0.15, (-1.0, -1.0, -0.8), (1.0, 2.8, 0.9), body_tris - 300,
          (-0.7, -1.7, -0.45), (0.7, -0.4, 0.9), 300, None, "Head", mat="CrowBlack", normal_eps=0.015)
    pivot(m, "Head", (0, -0.7, 0.15))
    sculpt(m, U(cone((0, -1.38, 0.24), (0, -2.05, 0.12), 0.2, 0.025), k=0.0), (-0.4, -2.3, -0.2), (0.4, -1.1, 0.6), 120, mat="Beak-Head", normal_eps=0.01)
    claws = []
    for sx in (-1, 1):
        claws.append(cone((sx * 0.22, 0.2, -0.4), (sx * 0.22, 0.4, -1.1), 0.08, 0.06))
        claws += [cone((sx * 0.22, 0.4, -1.1), (sx * 0.22 + k * 0.15, 0.1, -1.3), 0.05, 0.02) for k in (-1, 0, 1)]
    sculpt(m, U(*claws, k=0.04), (-0.6, -0.2, -1.5), (0.6, 0.8, -0.25), 180, mat="Coal", normal_eps=0.01)
    eyes(m, "EyeGlow-Head", [V(x, -1.33, 0.42) for x in (-0.27, 0.27)], 0.07)
    for sx, wing in ((-1, "WingL"), (1, "WingR")):
        X = lambda x: sx * x
        w = U(ell((X(1.45), 0.05, 0.15), (1.5, 0.62, 0.08)), ell((X(0.5), 0.1, 0.15), (0.55, 0.6, 0.14)),
              *[ell((X(2.55 + k * 0.17), 0.25 + k * 0.25, 0.15), (0.12, 0.55, 0.045), (0, 0, X(R(-30 - k * 12)))) for k in range(4)], k=0.12)
        pivot(m, wing, (X(0.5), 0.05, 0.15))
        sculpt(m, w, (X(0.0) if sx > 0 else -3.4, -0.8, -0.1), (3.4 if sx > 0 else 0.0, 1.4, 0.4), wing_tris, mat=wing, normal_eps=0.01)
    TARGET[m] = (7.2, 3.9, 1.9)
    AUDIT_SKIP[m] = {"zfight", "floating", "ground"}
