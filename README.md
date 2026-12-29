# Boots and Brass
WWII base commander and third-person shooter in one. Run the front from above, then drop into any soldier. Version 0.5.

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
| 1, 2, mouse wheel | Main weapon, pistol, switch |
| **3**, **4** | Class gear, class power |
| Q | Swap shoulder |
| **Tab** | Field HQ: lanes, stance, unit mix, base, upgrades. The fight goes on |
| Y / N | Answer the Lt. on the radio |
| **F** | Back to command view |

**F1** shows the goals and controls card at any time.

Keys, sensitivity (hip, aim, scope, command), graphics from Potato to Ultra, gore and hit feedback are all in Settings. A gamepad works in soldier view.

## New in 0.5
- Soldiers fight as squads, after the US and German manuals of the time: a base of fire while others rush from cover to cover, flanking, grenades, then the assault. Every man has his own nerve, from careful to bold. They use their gear far more.
- Fog, rain, dark and gun smoke spoil enemy aim and slow their reactions.
- Go forward and nearby men join in beside you. The Lt. gives you objectives and sends men along.
- Command view: right click a flag or any spot to push it with the nearest men.
- 25 men a side. Difficulty now helps only the enemy, and there is a fourth level, Brutal.
- All new sound from real recordings, a film score, and new jumping and climbing.
- New main menu. The sky moves slowly.
- The game updates itself at startup: it looks in the `WWII Game` folder on Google Drive and beside the game for a newer zip, then on GitHub (switch in Settings, Picture). Esc while it downloads plays the version you have.

## New in 0.4
- Start sequence: studio logo, comic cover, menu. Put a `poster.png` or `poster.jpg` next to the game file to use your own cover and loading screen.
- New faces, stronger uniform contrast (light khaki against charcoal), rebuilt walking and running, thinner ink lines, quieter footsteps.
- Paper map for soldiers with the commander's arrows and current order. New picture card with goals and keys (F1).
- Fog moves over the field in banks with clear air between. Gun smoke hangs over long firefights and hides both sides.
- Trucks carry red fuel tanks: a few hits blow them up.
- A soldier you leave holds his spot for about 2 min 40 s. New soldiers arrive every 15 seconds.
- Real night sky over Normandy, June 1944 (star data: d3-celestial, BSD licence). Resolution slider.

## New in 0.3
- Full comic restyle: ink outlines, hard sun and long shadows, painted sky, olive Americans against slate-gray Germans, bright red blood, rolling orange fireballs that light the street.
- Day and night: a match starts in evening sun and runs through dusk, night, dawn and day.
- Weather changes on its own: clear, haze, overcast, dense fog, rain, storm with lightning.
- Fog and darkness really hide men, for both sides alike. Firing, or standing near a burning wreck, gives you away.
- A card with goals and controls opens when a match loads. F1 brings it back.
- New settings: ink lines, time of day, weather.

## New in 0.2
- Pistols for everyone: M1911A1 and Walther P38. The rifle hangs on your back while the pistol is out.
- Weapons sit in the shoulder when aiming and no longer pass through the head.
- Small crosshair, plus a fine dot reticle while aiming. Size and on/off are in Settings.
- All screens redesigned. Buildings, trees, hedges and village layout rebuilt. Soldiers and weapons refined.

## Develop
Godot 4.8, GDScript. Open `project.godot`. Design and code rules: `docs/DESIGN.md`. Model rules: `docs/MODELS.md`.

Tests, run as scenes with `--fixed-fps 60 -- windowed`: `tests/flow.tscn` (controls and flow), `tests/range.tscn` (shooting and gore), `tests/soak.tscn` (long match), `tests/weather_test.tscn` (clock, weather, sight), `tests/sky.tscn` (pictures at every hour), `tests/sim_test.tscn` (AI against AI, headless).

All art, sound and code were made for this project. Fonts: Saira Condensed and EB Garamond (Open Font License, see `ui/art/fonts`).

Sound sources (all public domain, CC0): assets/sfx/CREDITS.md
