# Requests from the UI worker
1. core/settings.gd: add `&"ads_dot": false` to `v`. The UI adds it at start for now (`UiKit.setup_settings`).
2. core/settings.gd: `OS.get_cmdline_args()` does not contain `--windowed`, so test runs still go fullscreen. `DisplayServer.window_get_mode()` at start, or a user argument after `--`, would work.
3. core/settings.gd: the command view keys A (attack move), H (hold), G (back to lane) and Space (jump to the last alert) are fixed in ui/command_view.gd. To make them rebindable, add actions for them to `ACTIONS`; the Keys page shows any new action by itself.
4. Fog of war: none now. If a soldier gets a `spotted: bool` property, the UI hides enemies where it is false (`Minimap.seen`).
5. actors: US soldier models wear the British Brodie helmet. By 1944 it should be the M1 helmet. The render in docs/art/ots.jpg, used as the menu picture, has the same problem.
6. Sound names used through `Sfx.ui`: ui_click, ui_tab, radio, alert, head.
