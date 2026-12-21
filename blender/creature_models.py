# Существа и события (раздел 8). Запуск: blender --background --python creature_models.py -- Models\Creatures [render]
# 1 единица = 1 stud, морда/перед смотрит в -Y, низ на z = 0.
# Звери лепятся из поля расстояний (animals.py, sculpt.py): одна гладкая шкура, мех — в текстуре и нормалях.
# У волков лапы — отдельные детали «Мех-FrontLUp», «Мех-FrontLLow»… (WolfFX вращает их на сварках), остальное — тело.
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit.OPTIMIZE, kit.SMOOTH_ANGLE = False, None        # нормали ставит sculpt; части тела двигаются — грани не вырезаем
import animals

# ================================================================ 3. Лавина: снежный вал и комья
def avalanche_wall():
    m = "AvalancheWall"
    W = 64.0
    prof = [(10, 0), (9.5, 6), (7.5, 11), (4.5, 15), (1.0, 17), (-2.5, 16.5), (-5.5, 14), (-7.5, 10), (-8.6, 5.5), (-9.2, 0)]
    nx = 24
    bm = bmesh.new()
    rows = []
    for i in range(nx + 1):
        x = -W / 2 + W * i / nx
        row = []
        for j, (y, z) in enumerate(prof):
            amp = 1.6 * math.sin(j / (len(prof) - 1) * math.pi)
            n = noise.noise(Vector((x / 7, j * 0.6, 1.3)))
            bulge = 1 + 0.12 * math.sin(x / 5.5 + j)
            row.append(bm.verts.new((x, y * bulge + amp * n * (-1 if y < 0 else 0.4), z * bulge + amp * n)))
        rows.append(row)
    for i in range(nx):
        for j in range(len(prof) - 1):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    for row in (rows[0], rows[-1]):
        bm.faces.new(row if row is rows[-1] else list(reversed(row)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    put(m, "Snow", bm, smooth=True)
    random.seed(9)
    for i in range(22):
        x = random.uniform(-W / 2 + 2, W / 2 - 2)
        r = random.uniform(1.2, 3.2)
        put(m, "Snow", lumpy(ico(r, 2), r * 0.15, 1.0 / r, i), (x, random.uniform(-9, -4), random.uniform(10, 17)), smooth=True)
    for i in range(18):                                   # крупные комья на лбу вала
        x = -W / 2 + 2 + i * (W - 4) / 17 + random.uniform(-1, 1)
        r = random.uniform(2.5, 4.2)
        z = random.uniform(3.0, 12.0)
        y = -8.6 + (z / 17) * 3.0
        put(m, "Snow", lumpy(ico(r, 2), r * 0.15, 1.0 / r, 30 + i), (x, y, z), smooth=True)
    for i in range(14):
        x = random.uniform(-W / 2, W / 2)
        r = random.uniform(0.6, 1.6)
        put(m, "Snow", lumpy(ico(r, 1), r * 0.2, 1.0 / r, 50 + i), (x, random.uniform(-12, -9), r * 0.6), smooth=True)   # комья у подножия, лежат на снегу
    TARGET[m] = (W, 22, 19)
    NOTES[m] = "Снежный вал лавины 64 studs, катится в -Y. Без столкновения, урон — по Touched/зоне. Сзади добавить ParticleEmitter."

def clumps():
    for name, r, seed in (("SnowClumpS", 1.0, 1.0), ("SnowClumpM", 2.0, 2.0), ("SnowClumpL", 3.5, 3.0)):
        from sculpt import ell, rough, sculpt
        sculpt(name, rough(ell((0, 0, r * 0.7), (1.1 * r, r, 0.85 * r)), r * 0.16, 1.1 / r, int(seed * 7), 3, 2),
               (-1.4 * r, -1.3 * r, -0.4 * r), (1.4 * r, 1.3 * r, 1.7 * r), 160 + int(r * 40), mat="Snow", normal_eps=0.02 * r)
        TARGET[name] = (r * 2.4, r * 2.2, r * 1.9)
        NOTES[name] = f"Ком снега лавины ~{round(r * 2)} studs (летящие куски, физика)."

animals.wolf("Wolf", 1.0, "WolfFur", "WolfDark", "WolfLight")
NOTES["Wolf"] = ("Волк ~9.6x5.6 studs. Лапы — отдельные детали: <мех>-FrontLUp/Low и т. д., сустав верхней части — начало кости "
                 "из animals.WOLF_LEGS, нижней — колено. Тело — всё остальное (мех, спина, брюхо, глаза, нос).")
animals.wolf("WolfLeader", 1.35, "WolfDark", "Coal", "WolfFur")
NOTES["WolfLeader"] = "Вожак стаи: тот же волк в 1.35 раза крупнее, тёмный мех."
avalanche_wall(); clumps()
animals.deer(); NOTES["Deer"] = "Олень (стоит у дороги, без анимации). CanCollide off."
animals.hare(); NOTES["Hare"] = "Белый заяц, сидит (без анимации)."
animals.bird(); NOTES["Bird"] = "Снегирь ~1 stud (сидит на ветке/заборе)."
import json as _json
for _m, _pv in animals.PIVOTS.items():     # точки вращения костей (studs, Blender: x, y — назад, z — вверх) для скриптов игры
    if _m in kit.MODELS: kit.NOTES[_m] = kit.NOTES.get(_m, "") + " Кости: " + _json.dumps(_pv, ensure_ascii=False)
finish("Creatures", "Creatures.blend")
