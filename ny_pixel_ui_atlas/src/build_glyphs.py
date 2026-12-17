"""Exports 16x16 glyph-only sprites for buttons (without button chassis)."""
from pathlib import Path
from PIL import Image
import sys

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
OUT = DIST / "glyphs"
OUT.mkdir(exist_ok=True)
sys.path.insert(0, str(ROOT / "src"))
from kit import ICON_SPECS, STATES, _render_glyph

for spec in ICON_SPECS:
    for state in STATES:
        g = _render_glyph(spec.key, state)
        Image.fromarray(g, "RGBA").save(OUT / f"{spec.key}_{state}.png")
print("glyphs:", len(list(OUT.glob("*.png"))))
