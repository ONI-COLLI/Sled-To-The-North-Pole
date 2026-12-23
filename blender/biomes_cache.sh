#!/bin/sh
# считает скульптуры местностей в кэш, пять процессов сразу; потом: sh blender/fast_build.sh Biomes blender/hq_biomes.py 10
export BLENDER_USER_RESOURCES="$(cygpath -m "${TMPDIR:-/tmp}")/sled_blender_profile"; mkdir -p "$BLENDER_USER_RESOURCES"
for g in ${1:-ice lava burnt bones candy}; do GROUP=$g "/c/Program Files/Blender Foundation/Blender 4.5/blender.exe" --background --factory-startup --python-exit-code 1 --python blender/hq_biomes.py -- Models/Biomes 2>&1 | grep -E "SCULPT|GROUP|Error|line|Traceback" & done; wait
