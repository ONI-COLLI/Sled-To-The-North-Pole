#!/bin/sh
# Проверка кода без Studio: синтаксис всех файлов и имена, которых нет ни в файле, ни в Roblox.
# sh tools/check_luau.sh <папка с luau-compile и luau-analyze>
export L=$1; export T=$(mktemp -d); export K="'(game|workspace|script|Instance|Vector3|Vector2|CFrame|Color3|UDim2|UDim|Enum|task|Region3|Random|RaycastParams|OverlapParams|TweenInfo|NumberSequence|NumberSequenceKeypoint|NumberRange|ColorSequence|ColorSequenceKeypoint|warn|tick|time|typeof|shared|plugin|Rect|PhysicalProperties|BrickColor|DateTime|Ray|settings|Font|CatalogSearchParams|SharedTable|PathWaypoint|Faces|Axes|Region3int16|Vector3int16|elapsedTime|delay|spawn|wait)'"
find src -name "*.luau" | xargs -P 4 -I{} sh -c 'f="{}"; d=$(mktemp -d -p "$T"); cp "$f" "$d/x.luau"
  "$L/luau-compile" --null "$d/x.luau" 2>&1 | grep -E "Error|error" | sed "s|^.*x.luau|$f|"
  "$L/luau-analyze" --mode=nonstrict "$d/x.luau" 2>&1 | grep "Unknown global" | grep -vE "$K" | sed "s|^.*x.luau|$f|"'
rm -r "$T"
