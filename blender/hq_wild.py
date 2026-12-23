# Новые звери и враги (раздел Wild): белый медведь, ледяной голем, лавовый слизень, лиса, хаски, тюлень.
# Запуск: sh blender/fast_build.sh Wild blender/hq_wild.py 1. Морда смотрит в -Y, низ на z = 0, 1 единица = 1 stud.
# Кости — как в animals.py («Материал-Кость»), точки вращения лежат в animals.PIVOTS и переносятся в Shared/AnimalRig.luau (RAW).
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit, json
kit.OPTIMIZE, kit.SMOOTH_ANGLE = False, None
import animals
from animals import pivot, split, eyes, R, V
import sculpt as sc
from sculpt import ell, ball, cone, chain, U, cut, fur, rough, facets, mirror_x
_sc = sc.sculpt
def sculpt(m, f, lo, hi, tris, paint=None, **kw):
    """сетка реже обычной (1/64 рамки): крупным гладким зверям хватает, считается в пять раз быстрее"""
    kw.setdefault("voxel", max(.02, (abs(hi[0] - lo[0]) * abs(hi[1] - lo[1]) * abs(hi[2] - lo[2])) ** (1 / 3) / 64)); _sc(m, f, lo, hi, tris, paint, **kw)
animals.sculpt = sculpt
PALETTE.update({
    "BearFur": ((238, 234, 222), "Fabric"), "BearShade": ((214, 206, 188), "Fabric"), "Claw": ((52, 46, 44), "SmoothPlastic"), "Nose": ((38, 34, 36), "SmoothPlastic"),
    "FoxFur": ((226, 112, 40), "Fabric"), "FoxDark": ((70, 44, 36), "Fabric"), "FoxLight": ((250, 244, 232), "Fabric"),
    "HuskyFur": ((112, 122, 138), "Fabric"), "HuskyDark": ((62, 68, 82), "Fabric"), "HuskyLight": ((246, 247, 250), "Fabric"), "Collar": ((214, 48, 52), "Fabric"), "Tag": ((255, 206, 70), "Metal"),
    "SealFur": ((150, 164, 180), "SmoothPlastic"), "SealLight": ((226, 232, 238), "SmoothPlastic"),
    "GolemIce": ((132, 194, 236), "Ice"), "GolemPale": ((206, 236, 252), "Glacier"), "GolemCore": ((92, 226, 255), "Neon"),
    "Slime": ((255, 116, 28), "Neon"), "SlimeCrust": ((52, 42, 44), "Basalt"), "SlimeEye": ((255, 240, 170), "Neon")})
for k in ("GolemCore", "Slime", "SlimeEye"): EMISSIVE.add(k)

def bear(m="PolarBear"):
    torso = U(ell((0, -1.9, 4.5), (2.0, 2.5, 2.15)), ell((0, 1.0, 4.35), (2.1, 2.7, 2.2)), ell((0, 3.0, 4.3), (1.95, 1.9, 2.0)), ell((0, -2.0, 5.7), (1.2, 1.5, .9)), k=1.4)
    neck = cone((0, -3.4, 5.0), (0, -5.6, 5.5), 1.6, 1.05)
    head = U(ell((0, -6.1, 5.75), (1.1, 1.25, 1.0)), cone((0, -6.8, 5.5), (0, -8.2, 5.2), .72, .46), mirror_x(ell((.6, -6.4, 5.4), (.55, .7, .55))), k=.45)
    head = U(head, mirror_x(ell((.82, -5.75, 6.65), (.34, .2, .36), (0, R(18), 0))), k=.12)
    head = cut(head, mirror_x(ball((.48, -7.15, 6.05), .15)), k=.08); head = cut(head, cone((0, -7.2, 4.98), (0, -8.4, 5.0), .07, .06), k=.05)
    shape = U(fur(torso, .09, 1.5, 61, (1, 1.5, 1)), fur(neck, .08, 1.6, 62, (1, 1, 1.6)), k=1.1); shape = U(shape, fur(head, .03, 3, 63), k=.6)
    shape = U(shape, fur(ell((0, 4.95, 4.6), (.45, .5, .45)), .05, 3, 64), k=.3)
    paint = lambda c, n: "Nose" if c.y < -7.95 and c.z > 5.2 else "BearShade" if n.z < -.55 and c.y > -5.5 else "BearFur"
    split(m, shape, (0, -4.3, 5.2), (0, -1, .2), .5, (-3, -9, 1.5), (3, 6, 8), 1050, (-2, -9, 3.6), (2, -3.2, 7.6), 750, paint, "Head", normal_eps=.05, refine=1); pivot(m, "Head", (0, -4.1, 5.1))
    eyes(m, "Nose-Head", [V(x, -7.18, 6.03) for x in (-.46, .46)], .13)
    for side, x in (("L", 1.35), ("R", -1.35)):
        for kind, (y, yk, yf) in {"Front": (-2.5, -2.55, -2.8), "Back": (2.9, 3.2, 2.9)}.items():
            up = U(ell((x * .95, y, 3.5), (.95, 1.25, 1.6)), cone((x, y, 3.0), (x, yk, 1.9), .95, .78), k=.5); low = U(cone((x, yk, 2.0), (x, yf, .6), .76, .7), ell((x, yf - .35, .38), (.85, 1.15, .42)), k=.3)
            low = U(low, *[cone((x + q * .3, yf - 1.35, .3), (x + q * .32, yf - 1.75, .1), .12, .03) for q in (-1.5, -.5, .5, 1.5)], k=.03)
            pivot(m, f"{kind}{side}Up", (x, y, 4.0)); pivot(m, f"{kind}{side}Low", (x, yk, 1.95), f"{kind}{side}Up")
            sculpt(m, fur(up, .07, 1.8, 65, (1, 1, 1.6)), (x - 1.7, y - 1.9, .9), (x + 1.7, y + 1.9, 5.6), 170, mat=f"BearFur-{kind}{side}Up", normal_eps=.05)
            sculpt(m, fur(low, .04, 2.4, 66), (x - 1.3, yf - 2.1, -.05), (x + 1.3, yk + 1.3, 3.0), 210, lambda c, n, f_=yf: "Claw" if c.y < f_ - 1.42 and c.z < .5 else "BearFur", normal_eps=.04, role=lambda mt, t=f"-{kind}{side}Low": mt + t, refine=1)
    TARGET[m] = (4.6, 14.2, 7.2); NOTES[m] = "Белый медведь: спит у дороги, гонится за пешими, бьёт лапой."

def golem(m="IceGolem"):
    fc = lambda f, a=.3, s=1: facets(f, a, .55, s)
    legs = mirror_x(U(ell((1.75, .1, 1.5), (1.35, 1.45, 1.7)), ell((1.9, -.3, .5), (1.6, 1.9, .65)), k=.4))
    torso = U(ell((0, .2, 4.4), (2.3, 1.9, 1.7)), ell((0, .2, 7.2), (3.7, 2.6, 2.6)), mirror_x(ell((3.0, .4, 8.6), (1.7, 1.7, 1.5))), k=.7)
    shape = cut(fc(U(legs, torso, k=.6), .42, 71), ell((0, -2.7, 7.0), (1.25, 1.0, 1.35)), .15)
    snow = lambda c, n: "GolemPale" if n.z > .55 else "GolemIce"
    sculpt(m, shape, (-5.4, -3.4, -.1), (5.4, 3.6, 11), 1100, snow, normal_eps=.05, refine=1)
    sculpt(m, facets(ell((0, -1.9, 7.0), (.95, .7, 1.05)), .15, 1.2, 72), (-1.4, -3, 5.6), (1.4, -.8, 8.4), 140, mat="GolemCore", normal_eps=.04)
    head = cut(fc(U(ell((0, -.9, 10.3), (1.45, 1.4, 1.25)), ell((0, -1.7, 9.7), (1.1, .9, .7)), k=.3), .25, 73), mirror_x(ell((.55, -2.35, 10.4), (.36, .4, .2), (0, R(14), 0))), .06)
    sculpt(m, head, (-2.1, -3.2, 8.5), (2.1, 1, 12), 420, snow, normal_eps=.04, role=lambda mt: mt + "-Head", refine=1); pivot(m, "Head", (0, -.4, 9.4))
    sculpt(m, mirror_x(ell((.55, -2.02, 10.4), (.34, .22, .17), (0, R(14), 0))), (-1.2, -2.5, 10), (1.2, -1.7, 10.8), 80, mat="GolemCore-Head", normal_eps=.02)
    sculpt(m, facets(U(*[cone((x, -.4, 11.1), (x * 1.5, .3, 12.4 - abs(x) * .7), .34, .04) for x in (-1, -.35, .35, 1)], k=.05), .08, 2, 74), (-2.2, -1.2, 10.6), (2.2, 1.2, 12.8), 200, mat="GolemPale-Head", normal_eps=.03)
    sculpt(m, facets(U(*[cone((x, 1.6, z), (x * 1.5, 3.6, z + 1.9), .55, .05) for x, z in ((-2, 8.4), (2, 8.4), (-.8, 9.2), (.9, 9.3), (0, 7.2))], k=.05), .12, 1.6, 75), (-4, .6, 6), (4, 4.4, 12), 260, mat="GolemPale", normal_eps=.03)
    for sx, arm in ((-1, "ArmL"), (1, "ArmR")):
        sh, el, wr = (sx * 4.1, .1, 8.4), (sx * 5.1, -.3, 5.4), (sx * 5.2, -1.0, 2.7)
        a = U(ell(sh, (1.25, 1.35, 1.35)), cone(sh, el, 1.0, .9), cone(el, wr, 1.15, 1.35), ell((wr[0], wr[1] - .1, wr[2] - .4), (1.5, 1.55, 1.35)), k=.35)
        sculpt(m, fc(a, .36, 76 + sx), (min(sh[0], wr[0]) - 2, -3.2, .4), (max(sh[0], wr[0]) + 2, 2.2, 10.4), 460, snow, normal_eps=.05, role=lambda mt, b=arm: mt + "-" + b, refine=1); pivot(m, arm, sh)
    TARGET[m] = (13, 7, 12.6); NOTES[m] = "Ледяной голем: стоит как глыба, просыпается, бросает лёд в сани."

def slime(m="LavaSlime"):
    b = U(ell((0, 0, 1.5), (2.1, 2.0, 1.75)), ell((0, 0, .5), (2.5, 2.4, .6)), k=.6)
    b = lambda P, f=b: __import__("numpy").maximum(f(P), -P[:, 2])
    import numpy as np, sculpt as sc
    nz = sc._Noise(9)
    paint = lambda c, n: "SlimeCrust" if c.z > .7 and float(nz(np.array([tuple(c)]), .9)[0]) > .18 and not (c.y < -1.2 and 1.3 < c.z < 2.5) else "Slime"
    sculpt(m, b, (-2.8, -2.8, -.1), (2.8, 2.8, 3.6), 760, paint, normal_eps=.05, refine=1)
    for x in (-.62, .62): put(m, "SlimeCrust", sphere(.42, 12, 8, (1, .5, 1.15)), (x, -1.72, 1.95), smooth=True); put(m, "SlimeEye", sphere(.2, 10, 6, (1, .5, 1)), (x * .95, -1.93, 2.05), smooth=True)
    put(m, "SlimeCrust", sphere(.5, 12, 6, (1, .3, .3)), (0, -1.95, 1.25), smooth=True)
    TARGET[m] = (5, 4.8, 3.3); NOTES[m] = "Лавовый слизень: прыгает у дороги, при ударе взрывается."

def dogs():
    s = .5; animals.wolf("Fox", s, "FoxFur", "FoxDark", "FoxLight", 1000, 70)
    S = lambda *p: tuple(v * s for v in p)
    sculpt("Fox", fur(chain([S(0, 2.4, 3.5), S(0, 3.9, 3.3), S(0, 5.6, 2.9), S(0, 6.9, 2.7)], [.18, .42, .46, .06], k=.2), .06, 3, 81, (1, 2, 1)), (-.8, .9, .7), (.8, 3.7, 2.4), 240,
           lambda c, n: "FoxLight" if c.y > 2.85 else "FoxFur", normal_eps=.03, role=lambda mt: mt + "-Tail", refine=1)
    TARGET["Fox"] = (1.5, 6.2, 2.8); NOTES["Fox"] = "Лиса: ведёт к тайнику."
    s = .72; animals.wolf("Husky", s, "HuskyFur", "HuskyDark", "HuskyLight", 1150, 80)
    put("Husky", "Collar", kit.torus(.62, .1, 20, 6), (0, -1.62, 2.72), (R(52), 0, 0), smooth=True); put("Husky", "Tag", sphere(.13, 8, 6), (0, -2.2, 2.34), smooth=True)
    NOTES["Husky"] = "Хаски: потерявшийся пёс и собачья упряжка."

def seal(m="Seal"):
    body = U(ell((0, .6, 1.1), (1.25, 2.4, 1.05)), ell((0, -1.2, 1.35), (1.05, 1.3, 1.1)), cone((0, 2.2, .8), (0, 3.7, .42), .75, .3), k=.7)
    fl = U(*[ell((q * .5, 4.2, .35), (.36, .72, .12), (0, 0, R(-q * 28))) for q in (-1, 1)], k=.15); arms = mirror_x(ell((1.45, -.7, .4), (.75, .42, .12), (0, R(16), R(-24))))
    head = U(ell((0, -2.2, 2.35), (.82, .9, .78)), ell((0, -2.9, 2.1), (.52, .45, .4)), k=.3); shape = U(U(body, fl, arms, k=.35), head, k=.6)
    paint = lambda c, n: "SealLight" if (n.z < -.25 or (c.y < -2.5 and c.z < 2.2)) else "SealFur"
    split(m, shape, (0, -1.7, 1.75), (0, -.8, .8), .2, (-2.4, -3, -.05), (2.4, 5.1, 3), 700, (-1.3, -3.6, 1.0), (1.3, -1, 3.4), 420, paint, "Head", normal_eps=.03, refine=1); pivot(m, "Head", (0, -1.6, 1.7))
    eyes(m, "Nose-Head", [V(x, -2.88, 2.6) for x in (-.4, .4)], .17); put(m, "Nose-Head", sphere(.16, 10, 7, (1.2, .8, .8)), (0, -3.34, 2.22), smooth=True)
    TARGET[m] = (4.4, 8.3, 3.2); NOTES[m] = "Тюлень у воды: даёт рыбу."

bear(); golem(); slime(); dogs(); seal()
for m in list(MODELS):
    AUDIT_SKIP[m] = {"zfight", "floating"}
    NOTES[m] += " Кости: " + json.dumps(animals.PIVOTS.get(m, {}), ensure_ascii=False)
finish("Wild", "Wild.blend")
