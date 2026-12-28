# Notes from the UI worker
Nothing is blocking. Settings `ads_reticle`, `reticle_scale` and the new actions are all in use; `ads_dot` is gone.
UI pictures are baked from the real game. Run these again after the models or the map change:
1. Portraits, weapons, buildings: `xvfb-run -a godot --path . --rendering-method gl_compatibility --fixed-fps 60 res://tests/ui/bake_art.tscn`
2. Recon map: `godot --headless --path . -s res://tests/ui/dump_map.gd`, then `python3 ui/art/make_map.py`
Request: all soldiers share one face, which shows in the portraits. Two or three face textures would help.
