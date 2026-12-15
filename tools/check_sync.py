"""Сверка скриптов в src/ со скриптами в Studio (без Rojo).

1. В Studio выполнить tools/studio_sums.luau через execute_luau, вывод сохранить в файл.
2. python tools/check_sync.py <файл с выводом>
Без аргумента печатает суммы файлов src/ в том же формате.
"""
import os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src")
SUFFIX = (".server.luau", ".client.luau", ".luau")


def local_sums():
    res = {}
    for d, _, files in os.walk(ROOT):
        for f in files:
            suf = next((s for s in SUFFIX if f.endswith(s)), None)
            if not suf:
                continue
            rel = os.path.relpath(os.path.join(d, f[: -len(suf)]), ROOT)
            data = open(os.path.join(d, f), "rb").read()
            s = 0
            for b in data:
                s = (s * 31 + b) % 4294967296
            res[rel.replace(os.sep, ".")] = (len(data), s)
    return res


def main():
    loc = local_sums()
    if len(sys.argv) < 2:
        for k in sorted(loc):
            print(k, *loc[k])
        return 0
    stu = {}
    for line in open(sys.argv[1], encoding="utf-8"):
        p = line.split()
        if len(p) == 3 and p[1].isdigit():
            stu[p[0]] = (int(p[1]), int(p[2]))
    bad = 0
    for k in sorted(set(loc) | set(stu)):
        if k not in stu:
            print("NOT IN STUDIO ", k); bad += 1
        elif k not in loc:
            print("NOT IN FILES  ", k); bad += 1
        elif loc[k] != stu[k]:
            print("DIFFERENT     ", k, "files", loc[k][0], "studio", stu[k][0]); bad += 1
    print(f"scripts: files {len(loc)}, studio {len(stu)}, mismatches {bad}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
