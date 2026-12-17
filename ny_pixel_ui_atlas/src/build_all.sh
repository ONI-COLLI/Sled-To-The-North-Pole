#!/usr/bin/env bash
# Rebuilds every deliverable in dist/ and runs the verification suite.
set -euo pipefail
cd "$(dirname "$0")/.."

python3 src/build_atlas.py
python3 src/build_preview.py
python3 src/build_demo.py
python3 src/build_glyphs.py
python3 src/build_widgets.py
python3 src/verify.py
