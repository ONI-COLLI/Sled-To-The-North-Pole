"""Рисованные заяц и снегирь. Голова — отдельный меш (Hare/HareHead, Bird/BirdHead): в игре она крутится, точки поворота — в AnimalRig.
sh blender/roadside_all.sh blender/paint_critters.py Models/CrittersPainted ПАПКА_ЛОГОВ Hare HareHead Bird BirdHead ; перёд -Y"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint_stones import *
FUR, FURB, PINK, DARK = C(240, 240, 248), C(190, 204, 232), C(240, 160, 164), C(44, 40, 62); RB, GREY, BLK = C(226, 84, 70), C(140, 152, 184), C(46, 48, 72)
def fur(k):
    n = noise(k.P, (5, 5, 1.6), 3); k.over(FURB, sm(.1, .7, n) * .55); k.over(WHITE, sm(-.1, -.7, n) * .6); k.over(FURB, sm(.2, -.5, k.N[:, 2]) * .6); k.over(C(214, 196, 190), sm(.1, .6, fbm(k.P, 1.3, 7)) * .3)
def eye(k, c, r):
    d = np.linalg.norm(k.P - np.array(c, np.float32), axis=1); k.over(C(255, 255, 255), sm(r * 1.35, r * 1.2, d) * .9); k.over(C(60, 34, 44), sm(r * 1.1, r * .95, d)); k.over(WHITE, sm(r * .38, r * .25, np.linalg.norm(k.P - np.array(c, np.float32) - np.array([-.25 * r, -.5 * r, .5 * r], np.float32), axis=1)))
def Hare():
    item("Hare", 512, note="Заяц: тело"); B = [((0, .45, .85), (.62, .85, .74)), ((0, -.2, 1.0), (.46, .5, .66)), ((0, .9, .62), (.55, .5, .5)), ((-.5, .62, .55), (.26, .62, .5)), ((.5, .62, .55), (.26, .62, .5)), ((0, -.35, 1.25), (.34, .34, .36))]
    add(FUR, blobs(B, .1, 760, 4), kind="fluff", fn=lambda k: (fur(k), k.over(WHITE, sm(.0, -.6, k.N[:, 1]) * sm(.7, .2, np.abs(k.P[:, 0])) * .7)))
    for s in (-1, 1): add(FUR, blobs([((s * .5, .15, .14), (.19, .55, .15)), ((s * .5, -.3, .13), (.18, .2, .14))], .06, 130, 3), kind="fluff", fn=fur); add(FUR, blobs([((s * .24, -.55, .42), (.14, .15, .42)), ((s * .24, -.68, .1), (.15, .24, .11))], .06, 120, 3), kind="fluff", fn=fur)
    add(WHITE, blobs([((0, 1.42, .72), .24), ((.1, 1.5, .82), .15), ((-.1, 1.5, .8), .15)], .06, 110, 2), kind="fluff", fn=fur)
def HareHead():
    item("HareHead", 512, note="Заяц: голова")
    def head(k):
        fur(k); [eye(k, (s * .33, -.68, 1.86), .105) for s in (-1, 1)]; d = np.linalg.norm((k.P - np.array([0, -1.02, 1.68], np.float32)) * [1, .7, 1.3], axis=1); k.over(PINK, sm(.11, .08, d)); k.over(DARK, line(k.P[:, 0], .022) * (k.P[:, 1] < -.85) * sm(1.63, 1.6, k.P[:, 2]) * sm(1.5, 1.53, k.P[:, 2]) * .8); k.over(PINK, sm(.17, .05, np.linalg.norm(np.stack([np.abs(k.P[:, 0]) - .36, k.P[:, 1] + .74, k.P[:, 2] - 1.62], 1), axis=1)) * .5)
    add(FUR, blobs([((0, -.42, 1.75), (.42, .46, .42)), ((0, -.76, 1.66), (.27, .28, .24)), ((-.12, -.88, 1.6), (.16, .15, .14)), ((.12, -.88, 1.6), (.16, .15, .14)), ((0, -.3, 1.45), (.3, .3, .3))], .07, 620, 3), kind="fluff", fn=head)
    for s in (-1, 1):
        def ear(k): fur(k); k.over(PINK, (k.NL[:, 1] < -.35) * sm(.13, .07, np.abs(k.L[:, 0])) * sm(.05, .2, k.L[:, 2]) * sm(1.2, 1.0, k.L[:, 2]) * .85); k.over(DARK, sm(1.12, 1.2, k.L[:, 2]))
        add(FUR, warp(lathe([(0, -.1), (.12, 0), (.2, .35), (.21, .75), (.14, 1.15), (0, 1.38)], 10), lambda x, y, z: (x, y * .42 + .10 * z * z * .5, z)), (s * .17, -.3, 2.02), (-.14, s * .16, 0), kind="fluff", fn=ear)
def Bird():
    item("Bird", 256, note="Снегирь: тело", fit=.25); F = C(236, 236, 246)
    def body(k):
        x, y, z = k.P.T; k.over(GREY, sm(-.1, .35, k.N[:, 2] + .5 * k.N[:, 1])); k.over(lite(RB), sm(.3, .8, -k.N[:, 1]) * .35); k.over(F, sm(1.3, 2.0, y) * sm(.2, -.2, k.N[:, 2])); w = np.abs(x) > .85; q = sm(.0, .15, w * (z - 1.5 + .25 * (y - .5))); k.shadow(sm(.2, .7, noise(k.P, (3, 1, 3), 3)) * .3)
    add(RB, blobs([((0, .1, 1.8), (1.2, 1.45, 1.25)), ((0, 1.2, 1.9), (.75, 1.0, .7)), ((0, -.6, 2.3), (.9, .8, .9))], .22, 420, 4), kind="fluff", fn=body)
    for s in (-1, 1):
        def wing(k): t = k.L[:, 1]; k.over(C(230, 234, 246), line(t - .0, .4)); k.over(GREY, sm(-.2, -.4, t)); k.shadow(line((t * 1.6) % 1 - .5, .2) * sm(.2, .5, t) * .6)
        add(BLK, blobs([((0, -.3, 0), (.26, 1.0, .72)), ((0, .9, -.1), (.18, 1.0, .42))], .16, 150, 3), (s * 1.12, .5, 1.95), (.15, 0, s * -.12), kind="feather", fn=wing); add(C(110, 84, 84), tube([(s * .4, -.1, .75), (s * .42, -.15, 0.05), (s * .45, -.6, .05)], .09, 5, 1), kind="matte", dens=.6)
    add(BLK, rbox(.8, 1.7, .16, .05), (0, 2.7, 1.9), (.12, 0, 0), kind="feather", fn=lambda k: k.glow(line(np.abs(k.L[:, 0]) - .2, .08) * .5))
def BirdHead():
    item("BirdHead", 256, note="Снегирь: голова", fit=.25)
    def head(k): k.over(BLK, np.maximum(sm(3.35, 3.5, k.P[:, 2] + .25 * k.P[:, 1] * -1 - .1), sm(-1.35, -1.5, k.P[:, 1]))); [eye(k, (s * .62, -1.35, 3.3), .15) for s in (-1, 1)]; k.shadow(sm(.2, .7, noise(k.P, 3, 3)) * .25)
    add(RB, blobs([((0, -.8, 3.05), (.88, .88, .85)), ((0, -.6, 2.7), (.85, .8, .6))], .18, 260, 3), kind="fluff", fn=head); add(C(74, 70, 92), lathe([(0, -.1), (.3, 0), (.2, .3), (0, .62)], 8), (0, -1.55, 3.02), (PI2, 0, 0), kind="candy")
ALL = {f.__name__: f for f in (Hare, HareHead, Bird, BirdHead)}
if __name__ == "__main__":
    pk.shade = lambda c: c * .56 + C(64, 48, 128) * .2
    soften(); run(ALL)
