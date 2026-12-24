#!/bin/sh
# Рисованные модели: сборка и снимок каждой, по 4 процесса. sh blender/paint_all.sh <скрипт> <папка> <папка снимков> Модель Модель ...
export BLENDER_USER_RESOURCES="$(cygpath -m "${TMPDIR:-/tmp}")/sled_blender_profile"; export B="/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" SC="$1" D="$2" V="$3"; shift 3; mkdir -p "$D" "$V"
for m in "$@"; do echo $m; done | xargs -P 4 -I{} sh -c '"$B" --background --factory-startup --python "$SC" -- "$D" {} > "$V/{}.log" 2>&1; grep -hE "PAINTED|Error|line [0-9]+, in" "$V/{}.log" | cut -c1-200; "$B" --background --factory-startup --python blender/paint_view.py -- "$D" "$V/{}.jpg" {} > "$V/v{}.log" 2>&1; grep -h "Error" "$V/v{}.log" || true'
