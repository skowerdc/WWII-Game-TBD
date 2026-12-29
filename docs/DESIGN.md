# Boots and Brass: design and code contract
WWII, western front (generic Normandy). RTS base plus third-person shooter: drop into any soldier at will. Godot 4.8, GDScript, GL Compatibility renderer. Target: 60 fps on Steam Deck at Potato, smooth modern feel at all levels.
## Decisions from the owner
- Single player now, 1v1 later: all decisions go through `Match.issue()`.
- Command view: fixed angle, Red Alert 2 look (chunky sidebar on the right, minimap, colourful readable units). Both lane sliders and drag-select with right-click orders.
- Base is fully automatic. Player sets priorities, unit mix, lanes, stance and upgrades by slider. It keeps working while in third person.
- Income: held points send supply trucks to base; trucks can be ambushed.
- Third person: over the shoulder, right click ADS, light cover (crouch behind walls), medium pace like The Division. Swoop into a soldier takes half a second. On death: back to command view.
- Skills: key 3 is real gear, key 4 is a short power. Taken from Defs.SKILLS.
- Damage: M1 Garand kills with 1 head, 2 body, 3 limb. Real WWII weapons only. Sides feel different, equal strength. FULL friendly fire.
- Healing: slow regen to 40%, medics do the rest.
- No hit markers, kill feed or headshot sound by default (all exist as settings). Feedback is blood and reactions.
- Gore on by default with a toggle: dismemberment, heavy realistic blood.
- Tab toggles the field HQ (sliders). The fight goes on.
- Lt. Commander: in third person he defends and holds the line per the sliders, and radios yes/no questions. He never launches attacks or spends by himself beyond the player's sliders.
- Win: capture the enemy base flag, or kill the enemy commander, who stays in his base HQ. 30 minute cap, then most points held.
- Look (0.3, owner picked styles 1 "Burnt Brush" and 4 "Last Light"): realistic forms and light, comic ink on top. Hard contrast between sun and shade. Uniform contrast is warm olive/khaki against cool slate, never red against green. Blood is the only pure red, fire is saturated orange. References in docs/art/comic/realistic. No swastikas or SS marks; use plain crosses (Balkenkreuz) or none.
- Weather and light: `world/weather.gd` is the simulation (clock, weather, fog density, sight), `world/atmosphere.gd` draws it. The fog shader (`mist.gdshader`) and `Weather.density()` must keep the same numbers. AI, spotting and `Ballistics.clear_line()` all ask `Weather`. A day lasts one match.
- Texture feel (added later by the owner): take inspiration from Red Alert 2: crisp, clean, strongly readable surfaces with clear light and dark edges, warm sunny grass and stone, confident team colour accents on units, vehicles and buildings. Real materials, never noisy or muddy. Inspiration only: no copied art.
- Graphics slider: one 5-step quality value, Settings.g(&"quality").
## Contract
- See core/defs.gd, core/match.gd, core/events.gd, core/settings.gd. Extend by adding; do not rename.
- Soldier (actors/soldier.gd, class_name Soldier, CharacterBody3D, layer 2, feet at origin): `side role hp max_hp alive is_player lane order weapon ammo reserve crouched aim_point cmd suppression`. Controllers only write `cmd` (Soldier.Cmd: move Vector3 world dir length 0..1, sprint, crouch, ads, fire, jump, reload, skill1, skill2, aim Vector3 world point). Methods: `take_damage(amount, zone, from_pos, attacker)`, `heal(amount)`, `eye_pos()`, `set_player(bool)`, `skill_ready(slot)`, `can_see(point)`.
- Spawn soldiers with `Soldier.create(side, role)`, set `lane`, add to Match.world, set global_position. It registers itself in Match.soldiers.
- Brain: ai/soldier_brain.gd, class_name SoldierBrain, extends Node, child of Soldier named "Brain"; `soldier` set by the Soldier; does nothing while soldier.is_player.
- Side logic: ai/side_director.gd, class_name SideDirector, extends Node: `setup(side)`, `radio_answer(id, yes)`. Economy, production, lanes, upgrades, radio. ai/enemy_commander.gd drives the sliders of an AI side only through Match.issue.
- World: world/map.gd, class_name GameMap, extends Node3D: `build()` creates terrain, roads, hedges, houses, bases, navigation; `height_at(x, z) -> float`. World objects use layer 1 collision. Navigation via NavigationServer3D default map.
- world/capture_point.gd class_name CapturePoint; world/supply_truck.gd class_name SupplyTruck (hp, side, take_damage(amount, zone, from_pos, attacker)); world/base.gd class_name Base (HQ building, flag, spawn_point(), commander); world/commander.gd class_name Commander (hp, alive, side, take_damage same signature).
- Anything shootable that is not a Soldier: has `take_damage` with that signature and a layer 1 or 2 collider.
- UI: ui/command_view.gd class_name CommandView (Node3D with camera, input, selection), ui/hud.gd class_name Hud (CanvasLayer: soldier HUD, sidebar, HQ menu, radio, pause, settings, end screen), ui/main_menu.gd.
- Soldier model: assets/soldiers/{us|de}_{role}.glb; weapon: assets/weapons/{weapon_id}.glb. Details in docs/MODELS.md.
## Rules
Tabs for indentation, typed GDScript, small files. No warnings or errors in the console. Everything must work headless (no visuals required for logic).

## 0.5 squads and commands
- `ai/squad.gd` thinks for a group (march, fix, assault, withdraw), `ai/soldier_brain.gd` carries it out. Sources: FM 7-10 (1942, 1944), The German Squad in Combat (1943).
- `SideDirector.push()` is the one way to send a group: right click (`Match.issue "push"`), the Lt.'s orders and the player's own advance all use it.
- Difficulty 0..3 changes only the enemy: reaction, aim, income, training time, how often the enemy general decides.
- Sound: `tools/make_sfx.py`, `tools/make_music.py`. Only CC0 sources.
