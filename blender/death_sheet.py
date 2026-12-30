# Листы сцены смерти для Roblox (не больше 1024), рваный мазок. python blender/death_sheet.py <папка hands> <папка crumble и crack> <куда> <hand|body|rest|born|cold|heat|fall|beast|crash|blast|boom>; движения берутся из третьей папки: <куда> <что> <папка движений>
import sys, glob
from PIL import Image
import load_sheet as ls, death_brush as B
H, F, O, W = sys.argv[1:5]; A = sys.argv[5] if len(sys.argv) > 5 else None
def sheet(name, ims, cols):
    w, h = ims[0].size; im = Image.new("RGBA", (w * cols, h * -(-len(ims) // cols))); assert max(im.size) <= 1024
    for i, q in enumerate(ims): im.paste(q, (i % cols * w, i // cols * h))
    im.save(O + "/death_%s.png" % name)
cell = lambda p, i, n: ls.small(ls.ragged(p, i % 3 * 10), n, n)
if W == "hand":                                                              # 0 сжата .. 11 раскрыта; левая — та же, отражённая
    h = [B.hand(H + "/hands_%02d.png" % i, 512, i % 3 * 10) for i in range(12)]
    for j in range(3): sheet("hand%d" % (j + 1), h[j * 4:j * 4 + 4], 2)
if W == "body":                                                              # 0 полярник .. 15 снежинка
    q = sorted(glob.glob(F + "/crumble_*.png")); b = [cell(q[round(i * 19 / 15)], i, 512) for i in range(16)]
    for j in range(4): sheet("body%d" % (j + 1), b[j * 4:j * 4 + 4], 2)
if W == "rest":
    q = sorted(glob.glob(F + "/crack_*.png")); sheet("crack", [cell(q[j], i, 340) for i, j in enumerate((0, 1, 2, 3, 4, 6, 7, 9, 11))], 3)
    B.iris().save(O + "/death_iris.png"); sheet("marks", [B.extra(k) for k in ("star", "claw", "eyes")], 3)
if A:                                                                        # движение полярника: 17 кадров, лист 3x3 по 340; 18-я клетка пустая
    b = [cell("%s/%s_%02d.png" % (A, W, i), i, 340) for i in range(9 if W == "boom" else 17)]
    if len(sys.argv) > 6: [q.save("%s/%s_%02d.png" % (sys.argv[6], W, i)) for i, q in enumerate(b)]
    for j in range(len(b) // 9 + (len(b) > 9)): sheet("%s%d" % (W, j + 1), b[j * 9:j * 9 + 9], 3)
