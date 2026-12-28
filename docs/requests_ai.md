# Requests from the AI worker
1. core/fx.gd: `tracer(from: Vector3, to: Vector3)`. `Fx.shot` needs a Soldier; machine gun nests and the commander's pistol are not Soldiers. My code calls `Fx.tracer` when it exists, so nests fire with sound but no flash or tracer until then.
2. actors/ballistics.gd: `now()` uses wall time when `Engine.time_scale` is 1. In `--fixed-fps` test runs smoke therefore lasts too long. `Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)` works in both cases (and while paused).
3. assets: a pistol model (m1911, p38) for the commander.
4. HUD: the two HQ guards are Soldiers with meta `guard`; they are not part of the 20 men. Count with `Match.director[side].living()`.
