#!/bin/sh
# Модели у дороги: сборка по 4 процесса. sh blender/roadside_all.sh <скрипт> <папка> <папка логов> Модель Модель ...  (снимок потом делает volcano_sheet.py одним кадром)
export BLENDER_USER_RESOURCES="$(cygpath -m "${TMPDIR:-/tmp}")/sled_blender_roadside"; export B="/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" SC="$1" D="$2" V="$3"; shift 3; mkdir -p "$D" "$V"
for m in "$@"; do echo $m; done | xargs -P ${JOBS:-4} -I{} sh -c '"$B" --background --factory-startup --python "$SC" -- "$D" {} > "$V/{}.log" 2>&1; grep -hE "PAINTED|Error|line [0-9]+, in" "$V/{}.log" | cut -c1-200'
