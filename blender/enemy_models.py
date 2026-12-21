# Новые враги (TZ_Stages, этап 2). Запуск: blender --background --python enemy_models.py -- Models\Enemies [render]
# 1 единица = 1 stud, морда смотрит в -Y, низ на z = 0 (у вороны — центр тела, она летает).
# Подвижные части — отдельные детали (по имени роли): ArmL/ArmR + HandL/HandR у йети, WingL/WingR у вороны.
# Код вращает их вокруг точки крепления, записанной в NOTES (плечо, корень крыла).
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
kit.OPTIMIZE, kit.SMOOTH_ANGLE = False, None        # нормали ставит sculpt (animals.py); части двигаются — грани не вырезаем
R = math.radians

PALETTE.update({
    "YetiFur":  ((232, 238, 246), "Fabric"),
    "YetiSkin": ((96, 122, 158),  "SmoothPlastic"),
    "ArmL":     ((232, 238, 246), "Fabric"),
    "ArmR":     ((232, 238, 246), "Fabric"),
    "HandL":    ((96, 122, 158),  "SmoothPlastic"),
    "HandR":    ((96, 122, 158),  "SmoothPlastic"),
    "Horn":     ((70, 74, 86),    "SmoothPlastic"),
    "CrowBlack": ((34, 36, 44),   "Fabric"),
    "WingL":    ((26, 28, 36),    "Fabric"),
    "WingR":    ((26, 28, 36),    "Fabric"),
    "Beak":     ((86, 88, 96),    "SmoothPlastic"),
})
EMISSIVE.update({"EyeGlow"})

def snowball():
    m = "YetiSnowball"
    from sculpt import ell, ball, rough, facets, sculpt
    sculpt(m, rough(ball((0, 0, 1.6), 1.6), 0.28, 0.8, 4, 3, 2), (-2.2, -2.2, -0.6), (2.2, 2.2, 3.8), 320, mat="Snow", normal_eps=0.03)
    sculpt(m, facets(ball((0.6, -0.9, 2.3), 0.62), 0.12, 1.6, 5), (-0.3, -1.8, 1.4), (1.5, 0.0, 3.2), 120, mat="Ice", normal_eps=0.02)
    TARGET[m] = (3.8, 3.8, 3.4)
    NOTES[m] = "Снежная глыба, которую бросает йети (без анимации, летит целиком)."
    AUDIT_SKIP[m] = {"zfight", "floating"}

import animals
def yeti():
    animals.yeti()
    NOTES["Yeti"] = ("Йети ~14 studs, стоит. Руки — отдельные детали ArmL/ArmR (+ HandL/HandR приварить к ним); "
                     "плечо = (∓3.3, 9.7, 0.2) в координатах модели Studio. Бросок: рука назад-вверх на 120°. Глаза EyeGlow — Neon.")
def crow():
    animals.crow()
    NOTES["Crow"] = ("Ворона в полёте, начало координат — центр тела (на земле не стоит). Крылья WingL/WingR: корень (∓0.5, 0.15, 0) "
                     "в координатах Studio, взмах — поворот вокруг оси вдоль тела ±35°. Груз висит под лапами, точка (0, -1.3, -0.3).")
yeti(); snowball(); crow()
import json as _json
for _m, _pv in animals.PIVOTS.items():     # точки вращения костей (studs, Blender: x, y — назад, z — вверх) для скриптов игры
    if _m in kit.MODELS: kit.NOTES[_m] = kit.NOTES.get(_m, "") + " Кости: " + _json.dumps(_pv, ensure_ascii=False)
finish("Enemies", "Enemies.blend")
