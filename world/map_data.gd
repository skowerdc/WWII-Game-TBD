class_name MapData extends Resource
## Baked by tools/bake_map.gd from tools/gen_layout.py. Heights on a 1 m grid, row major (z, x).
@export var heights: PackedFloat32Array
@export var instances: Dictionary      ## prop name -> PackedFloat32Array x, y, z, yaw, scale
@export var bridge: Dictionary
@export var stream: PackedVector2Array
@export var water := -0.9
@export var terrain: Array[ArrayMesh]  ## 10 x 10 chunks of 50 m
