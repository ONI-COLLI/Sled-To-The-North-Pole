"""3D-просмотр живых зверей в одном html: настоящие модели и настоящий код поз (BeastPose.luau). python blender/live_web.py LUAU.exe out.html"""
import sys, os, json, base64, io, subprocess, tempfile
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
LU, OUT = sys.argv[1:3]; root = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); D = os.path.join(root, "Models/BeastsLive")
def one(t, do, d, act="idle", sp=0): return (t, [(act, sp, "", .35), (act, sp, do, d), (act, sp, "", .5)])
def st(t, act, d=3.2, sp=0): return (t, [(act, sp, "", d)])
DOG = [st("Стоит", "idle", 4), st("Идёт", "idle", 3, 6), st("Бежит", "run", 2.4, 26)]
Z = {
 "Fox": ("Лиса", DOG + [one("Ныряет в снег", "dive", 1.7), one("Копает", "dig", 1.6), st("Принюхивается", "sniff"), st("Крадётся", "stalk", 3, 3), st("Сидит", "sit"), st("Просит", "beg"), st("Испугалась", "fear"), st("Спит", "sleep")]),
 "Husky": ("Хаски", DOG + [st("Зовёт играть", "bow"), st("Воет", "howl"), one("Лает", "bark", .34), one("Отряхивается", "shake", .9), st("Сидит", "sit"), one("Зевает", "yawn", 1.8, "sit"), st("Спит", "sleep")]),
 "PolarBear": ("Белый медведь", DOG + [one("Бьёт лапой", "swipe", .85), one("Рычит", "roar", 1.7), st("Встал на дыбы", "stand"), st("Скалится", "snarl"), st("Ест", "eat"), st("Сидит", "sit"), st("Спит", "sleep")]),
 "Seal": ("Тюлень", [st("Лежит", "idle", 4), st("Ползёт", "idle", 3, 5), st("Скользит", "slide", 3, 18), one("Хлопает", "clap", 1.5), one("Подбросил рыбу", "toss", .8), one("Бьёт ластой", "slap", 1), st("Лает", "bark"), st("На спине", "belly"), st("Спит", "sleep")]),
 "Yeti": ("Йети", [st("Стоит", "idle", 4), st("Идёт", "idle", 3, 8), st("Бежит", "run", 3, 32), one("Бросает глыбу", "throw", 1.5), one("Бьёт кулаками", "slam", 1.15), one("Бьёт рукой", "swipe", .8), st("Рычит", "roar"), one("Машет", "wave", 1.9), one("Чешется", "scratch", 1.8), st("Ест", "eat"), st("Спит", "sleep")]),
 "IceGolem": ("Ледяной голем", [st("Стоит", "idle", 4), st("Идёт", "idle", 3, 8), one("Просыпается", "wake", 1.4), one("Бьёт кулаками", "slam", 1.15), one("Бросает", "throw", 1.5), one("Топает", "stomp", 1), st("Спит", "sleep")]),
 "Crow": ("Ворона", [st("Летит", "fly", 2.6, 20), st("Парит", "glide", 3, 20), st("Стоит", "idle", 4), st("Скачет", "idle", 2.5, 3), one("Каркает", "caw", .7), st("Клюёт", "peck"), one("Чистит перья", "preen", 1.8), one("Отряхивается", "ruffle", .8)]),
 "Bird": ("Снегирь", [st("Стоит", "idle", 4), st("Летит", "fly", 2, 12), st("Скачет", "idle", 2.5, 2), st("Клюёт", "peck"), one("Чистит перья", "preen", 1.8), one("Отряхивается", "ruffle", .8)]),
 "Hare": ("Заяц", [st("Сидит", "idle", 4), st("Скачет", "idle", 3, 5), st("Убегает", "run", 2.4, 30), st("Столбиком", "beg"), st("Нюхает", "sniff"), st("Затаился", "lie")]),
}
b64 = lambda a: base64.b64encode(a.tobytes()).decode(); PRE = open(os.path.join(root, "tools/pose/shim.luau"), encoding="utf8").read() + "\nlocal BeastPose = (function()\n" + open(os.path.join(root, "src/ReplicatedStorage/Shared/BeastPose.luau"), encoding="utf8").read().replace("--!strict", "") + "\nend)()\n"
def make(n):
    ru, clips = Z[n]; z = np.load(os.path.join(D, n + ".npz"), allow_pickle=True); P, tri, uv, nr, W = z["co"], z["tri"], z["uv"], z["nr"], z["W"]; names = [str(x) for x in z["names"]]; par = [str(x) for x in z["parents"]]
    S = lambda p: np.stack([-p[..., 0], p[..., 2], p[..., 1]], -1); B = S(z["pos"]); H = float(np.ptp(P[:, 2])); fps = 60 if n == "Bird" else 30; hurt = n not in ("Crow",)
    clips = clips + ([("Погибает", [("idle", 0, "", .4), ("idle", 0, "", 2.4, True)])] if hurt else []); BL = .3
    def lit(c): return "{%d,%s}" % (fps, ",".join('{"%s",%s,"%s",%s,%s,0}' % (s[0], s[1], s[2], s[3] + (BL if i == len(c[1]) - 1 else 0), "true" if len(s) > 4 else "false") for i, s in enumerate(c[1])))
    bones = ",".join('{"%s","%s",%.5f,%.5f,%.5f}' % (b, p, *(B[i] - (B[names.index(p)] if p else 0))) for i, (b, p) in enumerate(zip(names, par)))
    f = os.path.join(tempfile.mkdtemp(), "p.luau"); open(f, "w", encoding="utf8", newline="\n").write(PRE + 'local KIND, HEIGHT = "%s", %.4f\nlocal BONES = {%s}\nlocal CLIPS = {%s}\n' % (n, H, bones, ",".join(map(lit, clips))) + open(os.path.join(root, "tools/pose/clips.luau"), encoding="utf8").read())
    r = subprocess.run([LU, f], capture_output=True, text=True, encoding="utf8", errors="replace"); L = [l.split() for l in r.stdout.splitlines() if l.startswith("F ")]; ids = np.array([int(l[1]) for l in L])
    if len(set(ids)) != len(clips): raise SystemExit(n + r.stderr[-900:] + r.stdout[-200:])
    A = np.array([l[2:] for l in L], np.float32).reshape(len(L), len(names), 12); R = A[..., 3:].reshape(len(L), len(names), 3, 3); T = A[..., :3] - np.einsum("fbij,bj->fbi", R, B); M = np.concatenate([R, T[..., None] / H], -1); C, out = [], []
    for i, c in enumerate(clips):
        m = M[ids == i + 1]; k = int(round(BL * fps)); dead = len(c[1][-1]) > 4
        if not dead: w = np.linspace(0, 1, k + 1)[1:, None, None, None] ; m[-k:] = m[-k:] * (1 - w) + m[:k] * w; m = m[k - 1:-1] if k > 1 else m
        C.append([c[0], sum(len(o) for o in out), len(m), c[1][0][1], 1 if dead else 0, 1 if c[1][0][0] in ("fly", "glide") else 0]); out.append(m)
    v = tri.ravel(); o = np.argsort(-W, axis=1)[:, :4]; ww = np.take_along_axis(W, o, 1); ww = np.round(ww / ww.sum(1)[:, None] * 255); ww[:, 0] += 255 - ww.sum(1); Q = S(P) / H; nn = S(nr); nn[:, :] = nn
    V = np.concatenate([v[:, None], np.round(uv * 65535), np.round(nn * 127)], 1).astype(np.int32); V, inv = np.unique(V, axis=0, return_inverse=True); vi = V[:, 0]; im = Image.open(os.path.join(D, f"T_{n}.png")).convert("RGB"); im.thumbnail((1024, 1024), Image.LANCZOS); bio = io.BytesIO(); im.save(bio, "JPEG", quality=88)
    print(n, len(tri), "треуг.", len(vi), "верш.", len(L), "кадров", flush=True)
    return dict(id=n, name=ru, tris=len(tri), bones=len(names), n=len(vi), fps=fps, h=H, low=float(B.min() * 0 + Q[:, 1].min()), len=float(np.ptp(Q[:, 2])), wid=float(np.ptp(Q[:, 0])), pos=b64(np.round(Q[vi] * 8000).astype("<i2")), uv=b64(V[:, 1:3].clip(0, 65535).astype("<u2")), nr=b64(V[:, 3:6].astype("i1")), bi=b64(o[vi].astype("u1")), bw=b64(ww[vi].astype("u1")), ix=b64(inv.ravel().astype("<u2")), an=b64(np.round(np.concatenate(out).clip(-4, 4) * 8000).astype("<i2")), clips=C, tex="data:image/jpeg;base64," + base64.b64encode(bio.getvalue()).decode())
with ThreadPoolExecutor(5) as ex: data = list(ex.map(make, Z))
t = open(os.path.join(root, "blender/live_web.html"), encoding="utf8").read(); open(OUT, "w", encoding="utf8").write(t.replace("/*DATA*/", json.dumps(data, ensure_ascii=False))); print(OUT, os.path.getsize(OUT) // 1024, "КБ")
