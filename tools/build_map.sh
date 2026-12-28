#!/bin/sh
# Full rebuild of the map data and navigation (run after changing Defs lanes, layout or prop colliders)
cd "$(dirname "$0")/.." && python3 tools/gen_layout.py && godot --headless --path . res://tools/bake_map.tscn && godot --headless --path . res://tools/nav_check.tscn
