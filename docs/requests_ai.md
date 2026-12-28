# Requests from the AI worker
1. core/fx.gd: `tracer(from: Vector3, to: Vector3)`. `Fx.shot` needs a Soldier; machine gun nests and the commander's pistol are not Soldiers. My code calls `Fx.tracer` when it exists, so nests fire with sound but no flash or tracer until then.
2. actors/ballistics.gd: `now()` uses wall time when `Engine.time_scale` is 1. In `--fixed-fps` test runs smoke therefore lasts too long. `Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)` works in both cases (and while paused).
3. assets: a pistol model (m1911, p38) for the commander.
4. (information) The two HQ guards count toward the 20 men, so `Match.living(side).size()` in the HUD never exceeds 20.
