"""Sanity checks for the generated atlas, metadata, 9-slice and contrast."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"

sys.path.insert(0, str(ROOT / "src"))
from build_preview import nine_slice  # noqa: E402
from kit import FROST, ICON_SPECS, NINE_SLICE, ROLES, STATES  # noqa: E402


def luminance(hex_color: str) -> float:
    c = hex_color.lstrip("#")
    rgb = [int(c[i : i + 2], 16) / 255 for i in (0, 2, 4)]

    def f(v: float) -> float:
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return 0.2126 * f(rgb[0]) + 0.7152 * f(rgb[1]) + 0.0722 * f(rgb[2])


def contrast(a: str, b: str) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def main() -> None:
    errors: list[str] = []

    def check(cond: bool, msg: str) -> None:
        if not cond:
            errors.append(msg)

    meta = json.loads((DIST / "new_year_ui_atlas.json").read_text(encoding="utf-8"))
    atlas = Image.open(DIST / "new_year_ui_atlas.png").convert("RGBA")
    atlas4 = Image.open(DIST / "new_year_ui_atlas@4x.png").convert("RGBA")
    a = np.asarray(atlas)
    a4 = np.asarray(atlas4)

    # 1. dimensions / 4x exactness
    check(atlas.size == (640, 320), f"atlas size {atlas.size}")
    check(atlas4.size == (2560, 1280), f"atlas4 size {atlas4.size}")
    check(np.array_equal(np.repeat(np.repeat(a, 4, axis=0), 4, axis=1), a4), "@4x is not exact nearest-neighbour of native atlas")

    # 2. metadata frame coverage
    frames = meta["frames"]
    check(len(frames) == 96, f"frame count {len(frames)}")
    names = [f["name"] for f in frames]
    check(len(set(names)) == len(names), "duplicate frame names")
    text_frames = [f for f in frames if f["group"] == "text_button"]
    icon_frames = [f for f in frames if f["group"] == "icon_button"]
    check(len(text_frames) == 32, f"text frames {len(text_frames)}")
    check(len(icon_frames) == 64, f"icon frames {len(icon_frames)}")
    check(meta["meta"]["counts"] == {"frames": 96, "textButtons": 32, "iconButtons": 64, "roles": 8, "icons": 16}, "meta counts")

    # 3. non-overlap and in-bounds + cell files identical to atlas
    occupied = np.zeros((320, 640), dtype=np.int32)
    for f in frames:
        x, y, w, h = f["x"], f["y"], f["w"], f["h"]
        check(x >= 0 and y >= 0 and x + w <= 640 and y + h <= 320, f"frame out of bounds: {f['name']}")
        occupied[y : y + h, x : x + w] += 1
        check(occupied[y : y + h, x : x + w].max() == 1, f"frame overlap: {f['name']}")
        crop = a[y : y + h, x : x + w]
        check(crop[:, :, 3].max() == 255, f"frame empty: {f['name']}")
        cell = Image.open(DIST / f["file"]).convert("RGBA")
        check(cell.size == (w, h), f"cell size mismatch: {f['name']}")
        check(np.array_equal(crop, np.asarray(cell)), f"cell differs from atlas: {f['name']}")
        if f["group"] == "text_button":
            check(f["nineSlice"] == NINE_SLICE, f"nineSlice mismatch {f['name']}")
        else:
            check(f["nineSlice"] is None, f"icon nineSlice should be null {f['name']}")
    check(len(list((DIST / "cells").glob("*.png"))) == 96, "cells folder should hold 96 png files")
    check(int(occupied.max()) == 1, "frames do not tile without gaps/overlaps")
    # sheet fully covered by 96 cells (both blocks 320x320)
    check(bool((occupied == 1).all()), "some atlas area uncovered by frames")

    # 4. body alpha silhouettes are consistent across roles/icons
    body_masks_text = []
    for f in text_frames:
        crop = a[f["y"] : f["y"] + f["h"], f["x"] : f["x"] + f["w"], 3]
        body = crop[4:36, 4:76] == 255
        body_masks_text.append(body)
    check(all(np.array_equal(body_masks_text[0], m) for m in body_masks_text), "text button body silhouettes differ")
    body_masks_icon = []
    for f in icon_frames:
        crop = a[f["y"] : f["y"] + f["h"], f["x"] : f["x"] + f["w"], 3]
        body_masks_icon.append(crop[4:36, 4:36] == 255)
    check(all(np.array_equal(body_masks_icon[0], m) for m in body_masks_icon), "icon button body silhouettes differ")

    # 5. 9-slice safety: centre slice must be opaque and uniform, decoration stays in margins
    L, T, R, B = NINE_SLICE["left"], NINE_SLICE["top"], NINE_SLICE["right"], NINE_SLICE["bottom"]
    for f in text_frames:
        cell = atlas.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        c = np.asarray(cell)
        center = c[T : f["h"] - B, L : f["w"] - R]
        check(bool((center[:, :, 3] == 255).all()), f"centre slice not opaque: {f['name']}")
        for row in range(center.shape[0]):
            check(bool((center[row] == center[row, 0]).all()), f"centre slice not horizontally uniform row {row}: {f['name']}")
        # corners keep 1:1 at several target frame sizes
        for tw, th in [(64, 40), (80, 40), (120, 40), (160, 44), (200, 56)]:
            out = np.asarray(nine_slice(cell, tw, th, NINE_SLICE))
            check(np.array_equal(out[:T, :L], c[:T, :L]), f"TL corner changed {f['name']} {tw}x{th}")
            check(np.array_equal(out[:T, tw - R :], c[:T, f["w"] - R :]), f"TR corner changed {f['name']} {tw}x{th}")
            check(np.array_equal(out[th - B :, :L], c[f["h"] - B :, :L]), f"BL corner changed {f['name']} {tw}x{th}")
            check(np.array_equal(out[th - B :, tw - R :], c[f["h"] - B :, f["w"] - R :]), f"BR corner changed {f['name']} {tw}x{th}")
            mid = out[T : th - B, L : tw - R]
            check(bool((mid[:, :, 3] == 255).all()), f"stretched centre has holes {f['name']} {tw}x{th}")
            for row in range(mid.shape[0]):
                check(bool((mid[row] == mid[row, 0]).all()), f"stretched centre non-uniform {f['name']} {tw}x{th} row {row}")
            check(int(out[:, :, 3].max()) == 255, f"stretched frame empty {f['name']}")

    # 6. decoration outside centre: snow/twinkle pixels never inside centre slice
    # (verified by uniformity above; extra check: non-opaque pixels in text frames live only in padding)

    # 7. pressed offsets
    for f in frames:
        want = {"x": 0, "y": 1} if f["state"] == "pressed" else {"x": 0, "y": 0}
        if f["group"] == "text_button":
            check(f["contentOffset"] == want, f"contentOffset {f['name']}")
        else:
            check(f["contentOffset"] == {"x": 0, "y": 0}, f"icon contentOffset {f['name']}")

    # 8. text contrast (WCAG 2.x) for label vs main fill behind the label
    print("Label contrast (color vs main fill behind centred label):")
    min_cr = 99.0
    for role in ROLES:
        key = role["key"]
        meta_role = next(r for r in meta["roles"] if r["key"] == key)
        row = []
        for state in STATES:
            if state == "disabled":
                bg = FROST["main"]
            elif state == "pressed":
                bg = role["states"]["pressed"]["p_main"]
            else:
                bg = role["states"][state]["main"]
            fg = meta_role["text"][state]["color"]
            cr = contrast(fg, bg)
            min_cr = min(min_cr, cr)
            row.append(f"{state}={cr:.2f}")
            check(cr >= 4.5, f"contrast below 4.5: {key}/{state} = {cr:.2f}")
        print(f"  {key:10s} " + "  ".join(row))
    print(f"  minimum = {min_cr:.2f}")

    # 9. hover/pressed/disabled are visually distinct from normal (not identical frames)
    for role in ROLES:
        key = role["key"]
        normal = np.asarray(Image.open(DIST / "cells" / f"button_{key}_normal.png"))
        for state in ("hover", "pressed", "disabled"):
            other = np.asarray(Image.open(DIST / "cells" / f"button_{key}_{state}.png"))
            diff = int((normal != other).any(axis=2).sum())
            check(diff > 100, f"{key} {state} barely differs from normal ({diff} px)")
    for spec in ICON_SPECS:
        key = spec.key
        normal = np.asarray(Image.open(DIST / "cells" / f"icon_{key}_normal.png"))
        for state in ("hover", "pressed", "disabled"):
            other = np.asarray(Image.open(DIST / "cells" / f"icon_{key}_{state}.png"))
            diff = int((normal != other).any(axis=2).sum())
            check(diff > 100, f"icon {key} {state} barely differs from normal ({diff} px)")

    # 10. palette stats per sprite
    counts = []
    for f in frames:
        crop = a[f["y"] : f["y"] + f["h"], f["x"] : f["x"] + f["w"]].reshape(-1, 4)
        opaque = crop[crop[:, 3] > 0][:, :3]
        counts.append(len({tuple(int(v) for v in px) for px in opaque}))
    print(f"Colors per sprite: min={min(counts)} max={max(counts)} avg={sum(counts)/len(counts):.1f}")
    print(f"Frames checked: {len(frames)} (text {len(text_frames)}, icons {len(icon_frames)})")

    # 11. fonts
    check((ROOT / "assets" / "fonts" / "Handjet-Bold.ttf").exists(), "preview font missing")
    check((DIST / "fonts" / "Handjet-Bold.ttf").exists(), "dist font missing")
    check((DIST / "fonts" / "OFL.txt").exists(), "font license missing in dist")
    check((DIST / "preview.png").exists() and Image.open(DIST / "preview.png").size == (2080, 1280), "preview.png")
    check((DIST / "catalog.png").exists() and Image.open(DIST / "catalog.png").size == (1720, 990), "catalog.png")
    check((DIST / "demo.html").exists() and (DIST / "demo.html").stat().st_size > 20000, "demo.html")
    # 12. widgets and glyphs
    wmeta_path = DIST / "widgets_atlas.json"
    check(wmeta_path.exists(), "widgets_atlas.json missing")
    if wmeta_path.exists():
        wm = json.loads(wmeta_path.read_text(encoding="utf-8"))
        check((DIST / "widgets_atlas.png").exists(), "widgets_atlas.png missing")
        for f in wm.get("frames", []):
            check((DIST / f["file"]).exists(), f"widget missing: {f['file']}")
        check(len(wm.get("frames", [])) == 17, f"widget frames {len(wm.get('frames', []))}")
    check(len(list((DIST / "glyphs").glob("*.png"))) == 64, "glyphs folder should hold 64 png files")

    if errors:
        print("\nFAILED:")
        for e in errors[:40]:
            print("  -", e)
        raise SystemExit(1)
    print("\nALL CHECKS PASSED")


if __name__ == "__main__":
    main()
