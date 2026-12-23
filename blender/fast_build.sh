#!/bin/sh
# Быстрая сборка раздела на hq.py: сначала n процессов считают оптимизацию в кэш, потом одна сборка с картинками.
# sh blender/fast_build.sh <Раздел> <скрипт> [n]      например: sh blender/fast_build.sh Sled blender/hq_sled.py 10
# свой пустой профиль: иначе --factory-startup стирает распакованные библиотеки дополнений Blender в профиле владельца
export BLENDER_USER_RESOURCES="$(cygpath -m "${TMPDIR:-/tmp}")/sled_blender_profile"; mkdir -p "$BLENDER_USER_RESOURCES"
B="/c/Program Files/Blender Foundation/Blender 4.5/blender.exe"; N=${3:-8}; L=$(mktemp -d)
i=0; while [ $i -lt $N ]; do SHARD=$i/$N "$B" --background --factory-startup --python "$2" -- "Models/$1" > "$L/$i.log" 2>&1 & i=$((i+1)); done; wait
grep -hE "Error|FLIP|Traceback" "$L"/*.log | sort -u
echo "cache ready $(date +%T)"
"$B" --background --factory-startup --python "$2" -- "Models/$1" ${4-render} > "$L/build.log" 2>&1
grep -vE "^Fra|Saved|^$|FBX|^OPT|Time|export" "$L/build.log" | cut -c1-1200
