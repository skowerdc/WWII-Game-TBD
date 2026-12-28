# Boots and Brass
WWII base commander and third-person shooter in one. Run the front from above, then drop into any soldier. First playable, version 0.1.

## Play
Run `BootsAndBrass.exe` (Windows, nothing to install). Windows may warn that the publisher is unknown, because the file is not signed.

**Win** by capturing the flag in the enemy base (hold it for 12 seconds) or killing the commander inside their HQ. After 30 minutes, the side holding more points wins.

| Command view | |
|---|---|
| Drag / click | Select soldiers (double click: same type) |
| Right click | Move or attack |
| A then click, H, G | Attack move, hold, back to automatic |
| WASD, screen edge, middle drag, wheel | Move and zoom the camera |
| Ctrl+1 to 9 | Make a group |
| **F** | Take control of the selected soldier |

| Soldier | |
|---|---|
| WASD, Shift, C, Space | Move, sprint, crouch, jump or vault |
| Right mouse, left mouse, R | Aim, fire, reload |
| **3**, **4** | Class gear, class power |
| Q | Swap shoulder |
| **Tab** | Field HQ: lanes, stance, unit mix, base, upgrades. The fight goes on |
| Y / N | Answer the Lt. on the radio |
| **F** | Back to command view |

Keys, sensitivity (hip, aim, scope, command), graphics from Potato to Ultra, gore and hit feedback are all in Settings. A gamepad works in soldier view.

## Develop
Godot 4.8, GDScript. Open `project.godot`. Design and code rules: `docs/DESIGN.md`. Model rules: `docs/MODELS.md`.

Tests, run as scenes with `--fixed-fps 60 -- windowed`: `tests/flow.tscn` (controls and flow), `tests/range.tscn` (shooting and gore), `tests/soak.tscn` (long match), `tests/sim_test.tscn` (AI against AI, headless).

All art, sound and code were made for this project. Fonts: Saira Condensed and Black Ops One (Open Font License, see `ui/art/fonts`).
