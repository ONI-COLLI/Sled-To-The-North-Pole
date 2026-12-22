# Древесина без нарисованных стыков: только волокна вдоль U. Доски теперь отдельная геометрия (hq.py).
# Это двойник Enum.Material.Wood для Blender и сайта; в игре стоит сам материал Roblox.
# Запуск: blender --background --python textures_hq.py -- Models/Textures
import os, sys
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures.py"), encoding="utf-8").read()
exec(src.split("rock()\nice()\naurora()")[0])       # функции без сборки остальных текстур

def grain(name, cols, seed, contrast=1.0):
    warp = fnoise(seed, 2.6, ax=9, ay=1, kmin=1)
    streak = fnoise(seed + 1, 1.5, ax=26, ay=1, kmin=5)
    pores = fnoise(seed + 2, 0.7, ax=14, ay=1, kmin=30)
    lines = np.sin(2 * np.pi * (Y * 14 + warp * 5)) * 0.5 + 0.5
    t = 0.5 + contrast * (0.30 * (lines - 0.5) + 0.75 * (streak - 0.5) + 0.45 * (pores - 0.5))
    tex(name, ramp(t, [(0, cols[0]), (0.5, cols[1]), (1, cols[2])]), 0.5 * lines * 0.4 + 0.5 * streak + 0.35 * pores, 0.8)

grain("T_GrainWood", ((104, 62, 34), (150, 98, 60), (186, 132, 86)), 301)
grain("T_GrainDark", ((56, 34, 20), (92, 60, 38), (122, 84, 56)), 311)
grain("T_GrainLight", ((166, 126, 80), (205, 168, 118), (230, 200, 154)), 321, 0.9)
print("GRAIN DONE")
