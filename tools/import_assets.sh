#!/bin/sh
# Import, link shared materials, import again
cd "$(dirname "$0")/.." && godot --headless --path . --import >/dev/null 2>&1; python3 tools/fix_imports.py && godot --headless --path . --import 2>&1 | grep -iE "error|warn" | grep -iE "world/|assets/(props|textures)|tools/"; true
