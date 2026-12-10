# AGENTS.md — FreeBun

Everything an AI agent (or a human) needs to work on this project. Read this file
and `plan.md` before touching code. If anything here conflicts with `plan.md`,
`plan.md` is the design source of truth; keep both updated together.

## 1. What the project is

FreeBun is an original comedy-horror physics loot game inspired by the *loop* of
R.E.P.O. (carry fragile valuables to an extraction pad, hit a quota, dodge silly
monsters). It is single player + two AI looting buddies. Fully offline.

- Engine: **Godot 4.7.2 Standard, GDScript only** (not .NET).
- Renderer: `gl_compatibility`, 60 Hz physics.
- Target order: Windows desktop -> HTML5 (Poki / CrazyGames) -> Steam.
- No multiplayer, no networking, no server calls, no SDKs until milestones say so.

### Legal / IP boundary (non-negotiable)

- Never use the name "R.E.P.O.", its logo, robot/monster designs, sounds, store
  copy, or extracted assets.
- Mechanics are fine to imitate; art/audio/names are not. All shipped content must
  be original or properly licensed. Log every third-party asset in
  `assets/CREDITS.md` (name, author, license, URL).

## 2. Environment and how to run

- Godot is installed **only on the D drive** (C: is nearly full):
  `D:\Godot\Godot_v4.7.2-stable_win64.exe` (editor) and
  `D:\Godot\Godot_v4.7.2-stable_win64_console.exe` (console/headless).
- Project root: `D:\Self Study programming\FreeBun`
- Launch scripts in the repo root:
  - `Play Game.bat` — runs the game with `--path`.
  - `Open Editor.bat` — opens the Godot editor on this project.
- There is a desktop shortcut `FreeBun` pointing at `Play Game.bat`.

### Headless validation (use before claiming anything works)

```sh
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --import
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --quit-after 2400
```

`--quit-after N` counts rendered/physics frames at 60 fps: 600 ~ 10 s, 1200 ~ 20 s,
2400 ~ 40 s, 3600 ~ 60 s. Grep output for `ERROR`, `SCRIPT`, `Parse` and for
gameplay prints. Headless proves code runs; it does **not** prove feel or UI looks
right — say that explicitly instead of claiming a full playtest.

## 3. Controls

| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Sprint | Shift (hold) |
| Grab / release | E or RMB (toggle) |
| Throw | LMB while holding |
| Drop | Q |
| Pause / free mouse | Esc |

## 4. Repo map

```
FreeBun/
  project.godot            # name, main scene, input map, layers, 1280x720, stretch canvas_items
  plan.md                  # design/plan source of truth + milestones + status log
  AGENTS.md                # this file
  .gitignore               # ignores .godot/, exports, OS junk
  Play Game.bat
  Open Editor.bat
  assets/CREDITS.md        # third-party asset log (empty so far)
  scenes/
    main.tscn              # Main(game_manager) -> Level, Player, Buddy, Buddy2, Monster, Monster2, HUD, RunEnd
    player/player.tscn
    level/level_01.tscn
    loot/loot_box.tscn     # value 20, mass 2, "Box"
    loot/loot_vase.tscn    # value 50, mass 6, "Vase"
    loot/loot_statue.tscn  # value 120, mass 12, "Statue"
    monster/monster.tscn
    buddy/buddy.tscn
    ui/hud.tscn
    ui/run_end.tscn
  scripts/
    game_manager.gd        # run timer, HUD wiring, save, run end
    player.gd              # FPS CharacterBody3D, health, respawn
    grabber.gd             # player carry (PD force), throw, drop
    loot.gd                # value/integrity/break/carrier/claimed_by
    monster.gd             # wander + LOS chase + touch damage + stun
    buddy.gd               # FOLLOW / FETCH / CARRY looting AI
    nav_route.gd           # static room-graph doorway routing (bots)
    hud.gd                 # HUD API (set_money, set_hp, subtitles, ...)
    run_end.gd             # result screen, retry/quit
    extraction_zone.gd     # pad Area3D, player_arrived, value/count of loot inside
```

## 5. Scene wiring (main.tscn)

- `Main` = `Node3D` with `game_manager.gd`. Children: `Level`, `Player` (0, 0.1, 14),
  `Buddy` (3, 0.1, 13), `Buddy2` (-3, 0.1, 13.5), `Monster` (0, 0.1, 2),
  `Monster2` (10, 0.1, -10), `HUD` (CanvasLayer), `RunEnd` (CanvasLayer).
- `game_manager.gd` locates children by hard paths in `_ready()`; if you rename or
  reorder nodes, update it. It injects `player` into monsters/buddies and connects
  `buddy.comment -> hud.show_subtitle`, `player.health_changed -> hud.set_hp`,
  `ExtractionPad.player_arrived -> _end_run`.
- Buddy2 overrides exports in the scene: `buddy_name = "Rusty"`, orange body.
- Extraction pad lives at `Level/ExtractionPad` (-12, 0, -12), 6x6 Area3D, in group
  `extraction` (bots find the pad through that group).

## 6. Collision layers and masks

Layer numbers in `project.godot` names:

| Bit | Value | Layer | Used by |
|---|---|---|---|
| 1 | 1 | world | static level/CSG |
| 2 | 2 | player | player body |
| 3 | 4 | loot | loot RigidBody3D (layer 4, mask 3) |
| 4 | 8 | monster | monster body (layer 8, mask 1) |
| 5 | 16 | buddy | buddy body (layer 16, mask 1) |

- Loot: `collision_layer = 4`, `collision_mask = 3` (collides world + player, not
  monster/buddy).
- Player: layer 2, mask 5 (world + loot).
- Grab ray: mask 5 (world + loot), length 3 m under `Head`.
- Monster: layer 8, mask 1; `Eye/Ray` mask 1 for LOS; `Hitbox` Area3D mask 4
  (loot only) detects fast objects for stun.
- Buddy: layer 16, mask 1 (world only) — buddies walk through loot and each other.
- Extraction pad Area3D: mask 6 (player + loot) as set in level scene.

## 7. Gameplay scripts

### player.gd
- `CharacterBody3D`; capsule; `Head` (y 1.55) with `Camera3D` (fov 75), `HoldPoint`
  (z -2.2), `GrabRay`, and `Grabber` child.
- Walk 5.0, sprint 7.0, mouse sensitivity 0.002, max HP 100.
- `signal health_changed(hp, max_hp)`. Death -> 3 s respawn at spawn point; the run
  timer keeps going.
- Esc toggles mouse capture (only pauses via run-end flow; no pause menu yet).

### grabber.gd (player carry)
- PD force controller (Godot 4.7 has no `SpringJoint3D`):
  `force = ((to_hold * hold_follow) - linear_velocity) * hold_damping * mass`,
  clamped to `max_force`.
- Grab blocks if `body.carrier != null`; sets `held.carrier = player` and clears
  `claimed_by`; adds collision exception with the player.
- Throw: release + impulse `8 * mass` along camera forward. Drop: release only.

### loot.gd
- Exports `base_value`, `display_name`, `break_speed`; vars `integrity`, `broken`,
  `carrier`, `claimed_by`, `delivered`. Join group `loot` in `_ready`.
- Impact above `break_speed` degrades integrity; `get_value()` returns degraded
  value. `carrier` nonserialized-ish plain var (dynamic) — the entity currently
  carrying it; `claimed_by` is a buddy reservation; `delivered` = inside pad.
- Value is paid out at run end (sum of loot in the pad), not per delivery.

### buddy.gd (two instances: Bolt, Rusty)
- States: `FOLLOW` -> `FETCH` -> `CARRY`.
  - FOLLOW: follows player at `follow_distance` (3 m), scans every 1 s for free
    loot within `search_radius` (22 m of the player) and within 30 m of itself.
  - FETCH: claims loot (`claimed_by = self`), walks to it; picks up within 1.8 m
    (`carrier = self`, collision exception), then CARRY.
  - CARRY: carries with a PD force on `HoldPoint` (follow 10, damping 12,
    max force 3000), speed 3.0 scaled by mass, walks to the pad, delivers within
    2 m (`delivered = true`, `carrier = null`).
- Aborts if target becomes invalid/delivered/carried by someone else, or player
  gets > 28 m away.
- Movement uses `nav_route.gd` waypoints; route recomputed every 0.5 s in FOLLOW
  and whenever a target changes. Waypoints closer than 1.2 m are skipped.
- Emits `comment(text)` for subtitles (idle barks + pickup/delivery lines).

### nav_route.gd (bot pathing)
- Static helper, class `NavRoute`. The level blockout is divided into 4 rooms:
  `SOUTH` (z >= 7), `MID` (-3 <= z < 7), `NW` (z < -3, x < 0), `NE` (z < -3, x >= 0).
- Doorway waypoints (2 m openings): `SOUTH_MID` at x -13/0/13, z 7;
  `MID_NW` and `MID_NE` at z -3; `NW_NE` at (0, -10).
- `NavRoute.route(from, to)` BFS's the room graph, picks the best doorway per
  transition (distance via door + door to final target) and returns waypoints.
- **If you move walls/doorways in `level_01.tscn`, update `DOORS` and `room_of()`
  in the same change**, or bots will walk into walls.

### monster.gd
- Direct steering (no navmesh yet). Wanders around a home anchor within
  `wander_radius` every 3-6 s; chases when player is within 12 m **and** has LOS
  (`Eye/Ray`, world mask).
- Touch damage 25 HP, 1 s cooldown, range 1.7 m.
- `Hitbox` Area3D (mask 4) stuns it for 4 s when a loot body enters at speed
  >= 6 m/s; body squashes while stunned. No death; it is annoying, not lethal.

### game_manager.gd (run flow)
- `RUN_TIME = 360` s. `money`, `quota` (start 100), `time_left`, `running`.
- `_process` updates timer, HUD run progress (`zone.get_total_value()` vs quota),
  grab prompt and carry label.
- Run end when player enters pad (`zone.player_arrived`) or timer hits 0.
  - Earned = total `get_value()` of loot bodies overlapping the pad (includes
    buddy deliveries). Items = count of loot in the pad.
  - Success if earned >= quota: `money += earned`, `quota = round(quota * 1.3)`.
  - Always saves, shows `RunEnd.show_result(...)`, frees mouse, sets
    `get_tree().paused = true` (RunEnd CanvasLayer has `process_mode = 3`,
    ALWAYS, so its buttons still work).
- Save: `ConfigFile` at `user://save.cfg`, section `progress`: `money`, `quota`.

### hud.gd
- CanvasLayer with `StyleBoxFlat` panels. API used by game code:
  `set_money(int)`, `set_quota(int)`, `set_run_progress(value, quota)`,
  `set_time(seconds)` (turns red <= 30 s), `set_hp(hp, max_hp)`,
  `set_carry(text)` (hides panel when empty), `set_prompt(text)`,
  `set_objective(text)` (fades after 8 s), `show_subtitle(text)` (4 s).
- Node paths: `TopLeft/VBox/{Money,Quota,RunBar,RunLabel}`, `TimerPanel/Timer`,
  `Objective`, `HPanel/VBox/{HPBar,HPLabel}`, `CarryPanel/CarryLabel`, `Prompt`,
  `SubtitlePanel/Subtitle`.
- `Crosshair` Control runs `crosshair.gd` (`_draw` dot + ticks, mouse_filter 2).

### run_end.gd
- `show_result(earned, quota, wallet, items, success)` fills `Panel/VBox/...`,
  colors title green/red. `Retry` unpauses and reloads current scene; `Quit`
  quits. `process_mode = 3` so it works while the tree is paused.

### extraction_zone.gd
- `Area3D`; emits `player_arrived` when a body in group `player` enters.
- `get_total_value()` / `get_loot_count()` iterate overlapping bodies with
  `has_method("get_value")`.

## 8. Level blockout (level_01.tscn)

- CSG-based blockout, 44 x 34 m, x in [-22, 22], z in [-17, 17].
- Walls are CSG boxes; two internal wall rows at z = 7 and z = -3, each split into
  segments with 2 m doorways at x = -13, 0, 13. North divider at x = 0 with a
  doorway at z in [-12, -8]. Pillars and 6 crates for cover. Extraction pad
  (6x6) in the NW room at (-12, 0, -12). 13 loot instances placed across rooms.
- DirectionalLight at rotation (-55°, -35°) + Environment.
- Keep the map walkable end-to-end in under 90 s; keep doorways >= 2 m wide for
  bots and loot.

## 9. Tuning (all `@export` where possible; do not hardcode magic numbers)

| Param | Value |
|---|---|
| Walk / sprint | 5.0 / 7.0 m/s |
| Mouse sensitivity | 0.002 |
| Hold distance | 2.2 m |
| Hold follow / damping / max force | 12 / 10 / 4000 |
| Throw impulse | 8 x mass |
| Break impact speed | 8 m/s |
| Loot value / mass | 20/2, 50/6, 120/12 |
| Quota start / growth | 100 / x1.3 |
| Run timer | 360 s |
| Player HP | 100 |
| Monster chase / wander speed | 2.5 / 1.2 m/s |
| Monster chase range / touch / stun | 12 m / 25 dmg / 4 s |
| Buddy follow / move / carry speed | 3.0 m / 4.2 / 3.0 (mass-scaled) |
| Buddy search radius / max route distance | 22 m / 30 m |

## 10. Current status (2026-12-10)

- M1 scaffold + polish round 1 complete; headless runs are clean. Manual playtest
  of feel/UI is still pending (the user runs it).
- Implemented: full UI redesign (HUD + run-end), 2 buddies with autonomous
  fetch/carry/deliver AI, NavRoute doorway pathing, 2 monsters, 44x34 map with
  13 loot, 360 s runs, local save.
- Known limitations / next steps:
  - No SFX/audio yet (M2), no ragdoll death, no more monster joke behaviors.
  - Monster pathing is direct steering; it can hug walls when chasing across
    rooms. Consider NavRoute for the monster or a real navmesh (M3).
  - No pause menu, no settings, no touch controls (M4).
  - Export templates not installed; web/Windows exports not done (M5/M6).
  - `loot.gd` carrier/claimed_by are loosely typed; keep it consistent if you
    refactor.

## 11. Milestones (see plan.md for acceptance details)

| # | Milestone | Status |
|---|---|---|
| M0 | Plan | done |
| M1 | Scaffold + playable slice | scaffold done, playtest pending |
| M2 | Comedy pass (bark VFX, SFX, ragdoll, 5 monster jokes) | in progress (buddies + subtitles done) |
| M3 | Content + progression (3 levels, shop, 2 monster types, navmesh) | not started |
| M4 | Polish + mobile | not started |
| M5 | Web publish | not started |
| M6 | Steam prep | not started |

## 12. Rules for any AI agent working here

1. Read `plan.md` (design source of truth) and this file before editing.
2. Do not silently change locked decisions in `plan.md` section 3; if one must
   change, edit `plan.md` in the same change set.
3. Build only what the current milestone needs. No networking, SDKs, shop, extra
   levels before their milestone.
4. Original IP only; log any third-party asset in `assets/CREDITS.md`.
5. Keep tuning in `@export` vars. Typed GDScript, `snake_case`, one class per
   file, files reasonably small. Use signals for cross-node events where possible.
6. Verify before claiming done: run the headless import + a `--quit-after` run and
   check for errors. Do not claim visual/feel correctness without a real playtest;
   state that limitation.
7. Update `plan.md` (status log, milestones, tuning, deviations) whenever you
   change behavior. Update this file if architecture/wiring changes.
8. Never commit secrets or binaries. Never install dependencies to the C: drive;
   the machine is low on C: space and Godot lives on D:.
9. Back up nothing destructive: do not delete user files or rewrite history
   without explicit instruction.

## 13. Troubleshooting

- `Parse Error: Could not find type "NavRoute"` -> the script is in
  `scripts/nav_route.gd` with `class_name NavRoute`; re-import the project
  (`--headless --import`) so the class cache refreshes.
- Bots/stuck on walls -> check `NavRoute.DOORS` and `room_of()` against the level
  wall positions; doorways must be where the actual gaps are.
- Loot not delivered -> confirm the pad Area3D is in group `extraction`, mask
  includes loot (4), and `buddy.gd` reached CARRY state (claimed loot, no
  collision with player).
- Run-end buttons dead -> `RunEnd` CanvasLayer must keep `process_mode = 3`
  (ALWAYS) because the tree is paused.
- Headless prints "Loot" instead of a name -> a loot scene is missing its
  `display_name` export.
