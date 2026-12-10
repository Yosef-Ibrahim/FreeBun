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
| Hide / leave crate | E while aiming at a hide spot (or Q to leave) |
| Talk | T (makes noise) |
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
    main.tscn              # Main(game_manager) -> LevelRoot, Player, Buddy, Buddy2, HUD, RunEnd, Shop
    player/player.tscn     # FPS body + clay hand viewmodel under Camera3D
    level/level_01.tscn    # Storage: pad NW, 13 loot, 2 monsters
    level/level_02.tscn    # Cold Storage: pad NE, 15 loot, 2 monsters
    level/level_03.tscn    # The Vault: pad MID, 17 loot, 3 monsters
    loot/loot_box.tscn     # value 20, mass 2, "Box"
    loot/loot_vase.tscn    # value 50, mass 6, "Vase"
    loot/loot_statue.tscn  # value 120, mass 12, "Statue"
    monster/monster.tscn   # group "monster"; clay body root "Mesh" + Eye/Ray + Hitbox
    buddy/buddy.tscn       # clay body root "Mesh" + HoldPoint + NameLabel
    hide/hide_spot.tscn
    ui/hud.tscn
    ui/run_end.tscn
    ui/shop.tscn           # hidden CanvasLayer; rows built at runtime
  scripts/
    game_manager.gd        # level loading, run timer, save, run end, shop wiring
    player.gd              # FPS CharacterBody3D, health, hide, talk, death
    grabber.gd             # player carry (PD force), throw, drop
    loot.gd                # value/integrity/break/carrier/claimed_by
    monster.gd             # EYES/EARS roles, wander, chase, jokes, stun, clay look
    buddy.gd               # FOLLOW / FETCH / CARRY looting AI, clay look (BOLT/RUSTY)
    nav_route.gd           # static room-graph doorway routing (bots)
    hide_spot.gd           # StaticBody3D crate you can hide inside
    noise_bus.gd           # autoload NoiseBus: noise events for listener AI
    sfx.gd                 # autoload Sfx: runtime-synthesized sounds
    hud.gd                 # HUD API (set_money, set_hp, subtitles, ...)
    run_end.gd             # result screen, retry/quit, Shop button
    shop.gd                # upgrade shop UI + purchase/start/back signals
    upgrades.gd            # global class Upgrades: catalog + cost curve
    clay_kit.gd            # global class ClayKit: procedural clay look builders
    extraction_zone.gd     # pad Area3D, player_arrived, value/count of loot inside
```

## 5. Scene wiring (main.tscn + levels)

- `Main` = `Node3D` with `game_manager.gd`. Children: `LevelRoot` (empty
  `Node3D`), `Player` (0, 0.1, 14), `Buddy` (3, 0.1, 13), `Buddy2` (-3, 0.1,
  13.5), `HUD` (CanvasLayer), `RunEnd` (CanvasLayer), `Shop` (CanvasLayer).
- **There is no level or monster in `main.tscn`.** `game_manager._ready()`
  instantiates `LEVEL_SCENES[level_index]` under `LevelRoot`, finds the pad via
  group `extraction` and monsters via group `monster`, injects `player`, sets
  each buddy's `pad_position`, and connects:
  `buddy.comment -> hud.show_subtitle`, `player.health_changed -> hud.set_hp`,
  `player.hidden_changed -> hud.set_hidden`, `zone.player_arrived -> _end_run`,
  `run_end.shop_requested`, `shop.purchase_requested/start_requested/back_requested`.
- Buddy2 overrides exports in the scene: `buddy_name = "Rusty"`, `style = 1`
  (RUSTY clay look), orange body.
- Levels own their monsters: `monster.tscn` is always in group `monster`, so
  `get_nodes_in_group("monster")` finds every instance in the loaded level.
- Extraction pads are `Area3D` group `extraction`, mask 6, 6x6, inside each level
  scene. Positions: L1 (-12, 0, -12), L2 (13, 0, -12), L3 (-18, 0, 3).
- Hide-spot crates (group `hide_spots`) are instanced per level; L1/L3 use
  (-15, 9.5), (14, 3.5), (-6.5, -12), (13.5, -10.5); L2 uses
  (-15, 9.5), (14, 3.5), (-10, -13), (18, -8).
- Spawn area (south room around z 9..16) must stay walkable in every level.
- **If you rename/reorder main children, update `game_manager`'s hard paths.**
- **All levels must keep the same wall/doorway skeleton** (see section 8);
  otherwise `NavRoute` and buddy routing break.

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
- `signal health_changed(hp, max_hp)`, `signal hidden_changed(is_hidden)`,
  `signal talked`.
- Hide: `GrabRay` (mask includes world) aiming at a group `hide_spots` body sets
  `aimed_hide_spot`; E calls `enter_hide(spot)` (teleports inside, crouches camera,
  blocks movement/actions, sets `hidden = true`), E/Q leaves via `exit_hide()`.
  Monsters ignore hidden players (`monster._can_see_player` checks `player.hidden`).
- Talk (T): `Sfx.play("talk")` + `NoiseBus.emit_noise` (radius 26 m, 2.5 s
  cooldown); emits `talked` (game_manager shows a subtitle).
- Death: `alive = false`, drops loot, plays death sound, spawns `debris_count` (6)
  metal sphere RigidBody3Ds with random impulses into the current scene, tumbles
  the camera (tween z/x rotation + head drops to 0.35), waits `respawn_delay`
  (3 s), resets camera and respawns at spawn point. Run timer keeps going.
- Esc toggles mouse capture (only pauses via run-end flow; no pause menu yet).
- Clay hand viewmodel: `Head/Camera3D/Viewmodel` contains two purely visual
  fist/sleeve groups (no collision, no script, `cast_shadow = off`). It follows
  camera look, hide crouch and death tumble automatically. Do not put gameplay
  nodes under it; `HoldPoint`/`GrabRay` stay under `Head`.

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
- Clay look: `style` export (`BOLT` / `RUSTY`). `_build_look()` runs in `_ready`
  and delegates to `ClayKit.build_buddy()`, which adds low-poly
  `MeshInstance3D` parts as children of `$Mesh` (sphere body root, still the
  node that gets the `body_color` material override and any future body
  animation). `$HoldPoint` and `$NameLabel` paths are unchanged.
  Bolt: big friendly eyes, antenna ball, belly panel. Rusty: wider head,
  mismatched eyes, crooked antenna, uneven arms/feet, lighter patches.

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
- `CharacterBody3D`, role export: `WATCHER` (EYES) or `LISTENER` (EARS), plus
  `display_name`, `body_color` (material override applied at runtime), `sight_range`.
- Direct steering (no navmesh yet). Wanders around a home anchor within
  `wander_radius` every 3-6 s; WATCHER chases when the player is within
  `sight_range` and LOS (`Eye/Ray`, world mask). `player.hidden` blocks vision.
- LISTENER: sight 6 m but subscribes to `NoiseBus.noise_made` (hearing 28 m),
  walks to the noise (`investigate_speed`) for 7 s, "SNIFF SNIFF" if it finds
  nothing. Loot impacts and player talking emit noise.
- Stuck in chase (velocity ~0 for 0.8 s): "BONK!" + 0.6 s sidestep, which slides
  it around crates/pillars.
- Joke set: HONK on spotting (8 s CD), "NOM NOM" taunt every 5 s in chase,
  "hmph" sulk + turn away 1.4 s when losing you, "LA LA LA" dance (spin+bounce)
  on 25% of new wander targets, wall bonk daze 1.2 s, trip "OW!" 1.4 s when slow
  loot bumps the Hitbox (4 s CD), stun "BONK!" + boing 4 s for fast loot
  (>= 6 m/s). Emotes are a runtime Label3D bubble; sounds via `Sfx`.
- Touch damage 25 HP, 1 s cooldown, range 1.7 m. No death; it is annoying, not
  lethal.
- Clay look: `$Mesh` is a low-poly sphere body root (script applies
  `body_color` as `material_override`). `_build_look()` in `_ready` calls
  `ClayKit.build_monster()` to build the archetype under `$Mesh`:
  WATCHER = brick red, one huge glossy
  eye (iris/pupil/catchlight), floppy ears, tiny legs, big clay feet; LISTENER =
  purple, oversized floppy ears with pink inners, tiny squinty eyes, wide mouth.
  `$Mesh` scale/position/rotation animations (squash, dance, spot wobble) still
  deform the whole character. Eyes cast no shadows; emote/name tags sit at
  y 2.85 / 3.35 so tall ears do not cover them.

### sfx.gd (autoload `Sfx`)
- Synthesizes every sound at startup into `AudioStreamWAV` (16-bit mono, 22 050 Hz)
  — no audio files. Do not replace with imported assets without updating
  `assets/CREDITS.md` (license!) and this file.
- `Sfx.play(name, pitch := 1.0, volume_db := -8.0)` round-robins 8 players.
- Streams: pickup, deliver, throw, drop, break, hurt, death, honk, boing, trip,
  sulk, dance, talk. Adding a name that does not exist is a silent no-op.

### noise_bus.gd (autoload `NoiseBus`)
- `emit_noise(position, loudness, source)` emits `noise_made(position, loudness,
  source)`. Loot plays it on hard impacts (>= break speed); player talking plays
  it too. LISTENER monsters filter by `min(hearing_range, loudness)`.

### hide_spot.gd / hide_spot.tscn
- `StaticBody3D` crate (group `hide_spots`, layer 1) with four walls, floor, and
  collision. `get_hide_point()`, `get_exit_point()`, `occupy()`, `release()`.
- Player hides via E while aiming at it; one occupant per crate.

### game_manager.gd (levels, progression, shop flow)
- `LEVEL_SCENES` preloads `level_01/02/03`. `level_index` (0-based) is saved and
  clamped. `RUN_TIME = 360` s. `money`, `quota` (start 100), `upgrades`,
  `time_left`, `running`.
- `_ready`: initialize+load save -> grab `Player/Buddy/Buddy2/HUD/RunEnd/Shop`
  by hard path -> instantiate the level under `LevelRoot` -> `zone` from group
  `extraction`, `monsters` from group `monster` -> apply upgrades -> inject
  `player` into monsters/buddies and set `buddy.pad_position = zone.global_position`
  (buddy `_ready` runs before the level exists, so this assignment is required).
- `_process` updates timer, HUD run progress (`zone.get_total_value()` vs quota),
  grab prompt and carry label.
- Run end when player enters pad (`zone.player_arrived`) or timer hits 0.
  - Earned = total `get_value()` of loot bodies overlapping the pad (includes
    buddy deliveries). Items = count of loot in the pad.
  - Success if earned >= quota: `money += earned`, `quota = round(quota * 1.3)`,
    `level_index = (level_index + 1) % 3`.
  - Always saves, shows `RunEnd.show_result(...)`, frees mouse, sets
    `get_tree().paused = true` (RunEnd/Shop CanvasLayers have `process_mode = 3`,
    ALWAYS, so their buttons still work).
- Shop handlers: `_on_shop_requested` hides run end and opens the shop;
  `_on_shop_purchase(id)` validates level/cost, deducts, increments, saves and
  re-opens (refreshes) the shop; `_on_shop_back` returns to run end;
  `_on_shop_start` unpauses and reloads the scene.
- `_apply_upgrades` (scene load): speed +8%/lvl walk+sprint; vitality +20/lvl
  max HP; grip +10%/lvl `grabber.hold_follow` and `max_force`; buddy +8%/lvl
  `move_speed` and `carry_speed`. Applied to base exports each run, so effects do
  not stack across reloads.
- Save: `ConfigFile` at `user://save.cfg`:
  - `[progress]` `money`, `quota`, `level_index`
  - `[upgrades]` `speed`, `vitality`, `grip`, `buddy` (0..5)
  Missing keys default, so older saves load.

### shop.gd + upgrades.gd
- `upgrades.gd` global class `Upgrades`: `DEFS` (id -> name/desc/base_cost/
  max_level) and `cost_for(id, level) = round(base_cost * 1.6 ^ level)`.
- IDs: `speed` ($100), `vitality` ($120), `grip` ($150), `buddy` ($80); max 5.
- `shop.tscn`: hidden `CanvasLayer`, `process_mode = 3`, layer 2, `Overlay`,
  `Panel/VBox/{Title,Wallet,Hint,Items,Buttons/{Back,Start}}`.
- `shop.gd` builds one row per `Upgrades.DEFS` id at runtime (title, desc, level,
  Buy button) and disables unaffordable/maxed buttons. Signals:
  `purchase_requested(id)`, `start_requested`, `back_requested`. The shop never
  touches money itself; `game_manager` does.
- `run_end.gd` has a `Shop` button (visible only on success) that emits
  `shop_requested`; on success Retry is labeled "Next Run".

### hud.gd
- CanvasLayer with `StyleBoxFlat` panels. API used by game code:
  `set_money(int)`, `set_quota(int)`, `set_run_progress(value, quota)`,
  `set_time(seconds)` (turns red <= 30 s), `set_hp(hp, max_hp)`,
  `set_carry(text)` (hides panel when empty), `set_prompt(text)`,
  `set_hidden(bool)`, `set_objective(text)` (fades after 8 s),
  `show_subtitle(text)` (4 s).
- Node paths: `TopLeft/VBox/{Money,Quota,RunBar,RunLabel}`, `TimerPanel/Timer`,
  `Objective`, `HPanel/VBox/{HPBar,HPLabel}`, `CarryPanel/CarryLabel`, `Prompt`,
  `SubtitlePanel/Subtitle`, `HiddenPanel`.
- `Crosshair` Control runs `crosshair.gd` (`_draw` dot + ticks, mouse_filter 2).

### run_end.gd
- `show_result(earned, quota, wallet, items, success)` fills `Panel/VBox/...`,
  colors title green/red. `Retry` unpauses and reloads current scene; `Quit`
  quits. `process_mode = 3` so it works while the tree is paused.

### extraction_zone.gd
- `Area3D`; emits `player_arrived` when a body in group `player` enters.
- `get_total_value()` / `get_loot_count()` iterate overlapping bodies with
  `has_method("get_value")`.

## 8. Level layout (all levels share the skeleton)

- CSG-based blockout, 44 x 34 m, x in [-22, 22], z in [-17, 17].
- Walls are CSG boxes; two internal wall rows at z = 7 and z = -3, each split into
  segments with 2 m doorways at x = -13, 0, 13 (the x = 0 gap is 4 m wide).
  North divider at x = 0 with a 4 m doorway at z in [-12, -8].
- **Every level uses this exact skeleton** so `NavRoute` room/doorway routing
  stays valid. Dress it with different materials, lighting/fog, pillars, crates,
  loot, hide spots, pad and monsters.
- `level_01` Storage: warm palette, pad NW (-12, 0, -12), 13 loot, 2 monsters
  (EYES watcher at (0, 2), EARS listener at (10, -10)).
- `level_02` Cold Storage: cold blue palette/fog, pad NE (13, 0, -12), 15 loot
  (statues up to $160), extra NW/NE pillars, monsters GLARE (watcher, -9, 4) and
  WHISPER (listener, 6, -7, hearing 30).
- `level_03` The Vault: dark amber/red palette, pad in the west corner of MID
  (-18, 0, 3), 17 loot (statues up to $180), 4 extra pillars, 3 monsters:
  THE WARDEN (watcher, -9, 4), THE CROOK (watcher, 12, -12),
  THE WHISPER (listener, -10, 10, hearing 32).
- Keep the south spawn area open; keep the map walkable end-to-end in under 90 s;
  keep doorways >= 2 m wide for bots and loot.
- Adding a level = new scene + append preload to `LEVEL_SCENES` (index saved in
  the save; clamp/default logic assumes 3 levels).
- If walls/doorways move, update `NavRoute.DOORS` and `room_of()` in the same
  change.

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
| Monster chase / wander speed | 2.5 / 1.2 m/s (scene overrides: EYES 3.4, EARS 2.1) |
| Monster chase range / touch / stun | 12 m / 25 dmg / 4 s |
| EYES sight | 14 m |
| EARS sight / hearing | 6 m / 28 m |
| Monster dance / trip chance | 0.25 / 0.35 |
| Hide crouch | 0.85 m |
| Talk noise radius / cooldown | 26 m / 2.5 s |
| Death debris bolts | 6 |
| Buddy follow / move / carry speed | 3.0 m / 4.2 / 3.0 (mass-scaled) |
| Buddy search radius / max route distance | 22 m / 30 m |
| Levels / loot / monsters | 3 / 13-15-17 / 2-2-3 |
| Upgrade max level / cost growth | 5 / x1.6 |
| Upgrade bases | speed 100, vitality 120, grip 150, buddy 80 |
| Upgrade effects | +8% speed, +20 HP, +10% grip force, +8% buddy speed per level |
| Character look | procedural primitives only; roughness 0.85-1.0; ~18-22 meshes each |

## 10. Current status (2026-12-10)

- M1 scaffold + polish round 1 complete; headless runs are clean.
- M2 comedy pass built: procedural SFX (13 sounds, no audio files), ragdoll-ish
  death (debris + camera tumble), monster joke set (HONK/NOM NOM/sulk/dance/
  wall bonk/trip/stun/BONK sidestep), emote bubbles + name tags, WATCHER EYES and
  LISTENER EARS roles, hide-in-crate spots, talk (T) noise events, HUD hidden
  indicator. Headless verification: import clean, 60 s run clean, monster reaches
  and kills the player, death/respawn loop works.
- Manual playtest of feel/UI/audio is still pending (the user runs it).
- M3 content + progression built:
  - `level_02` (Cold Storage) and `level_03` (The Vault) added; all three levels
    share the skeleton/doorways and own their monsters + pad.
  - `main.tscn` now spawns a level into `LevelRoot`; `game_manager` loads the
    saved `level_index`, collects pad/monsters by group, injects `player`,
    sets buddy pad positions and applies upgrades.
  - Upgrade shop (`shop.tscn`, `shop.gd`, `upgrades.gd`) with 4 upgrades and a
    run-end Shop button; success advances level and quota, purchases save
    immediately; upgrades apply next run.
  - Save schema extended (`level_index`, `[upgrades]`).
  - Headless verification: import clean; 60 s run clean (only known benign
    exit-time "2 ObjectDB instances leaked" warning); smoke harness confirmed
    per-level loot/monster counts (13/15/17, 2/2/3), pad + monster injection,
    price math ($100 then $160), 4 shop rows, level advance, and applied stats
    (walk 5.8, HP 120, force 4400 at test levels). Manual playtest pending.
- Clay-toy visual pass built (2026-12-10): capsule placeholders replaced with
  procedural primitive characters. Bolt/Rusty use a `style` export and runtime
  `_build_look()` under `$Mesh`; watcher/listener looks are role-driven with the
  same `$Mesh` body root, so all existing monster animations still work.
  `body_color` still drives body albedo; eyes cast no shadows. Headless: import
  clean, 60 s run clean; temporary harness confirmed 21/22/18/18 parts and sane
  bounds (Bolt y 0.02-2.03, Rusty 0.02-1.90, watcher 0.05-2.33, listener
  0.04-2.58). Player also has a clay fist/sleeve viewmodel under
  `Head/Camera3D/Viewmodel` (visual only). Manual visual playtest pending;
  headless cannot judge the look.
- Known limitations / next steps:
  - No real audio assets or music yet; all sounds are synthesized beeps.
  - Monster pathing is direct steering + sidestep; can still hug walls in complex
    rooms. Navmesh was NOT shipped in M3; top candidate for M4.
  - Shop upgrades are deliberately applied on scene reload, not live.
  - No pause menu, no settings, no touch controls (M4).
  - Export templates not installed; web/Windows exports not done (M5/M6).
  - `loot.gd` carrier/claimed_by are loosely typed; keep it consistent if you
    refactor.

## 11. Milestones (see plan.md for acceptance details)

| # | Milestone | Status |
|---|---|---|
| M0 | Plan | done |
| M1 | Scaffold + playable slice | scaffold done, playtest pending |
| M2 | Comedy pass (SFX, ragdoll, 5+ monster jokes, hide/talk) | built, playtest pending |
| M3 | Content + progression (3 levels, shop, 2 monster types) | built, playtest pending (navmesh deferred) |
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
10. Keep the autoload names `Sfx` and `NoiseBus` stable; many scripts call them
    directly. Audio stays runtime-synthesized unless a licensed asset is logged.
11. Keep every level's wall/doorway skeleton identical (see sections 5 and 8) or
    NavRoute/buddy routing breaks. When adding a level, append it to
    `game_manager.LEVEL_SCENES` and update `plan.md` + this file.
12. Never rely on `buddy._ready()` to find the pad — `game_manager` spawns the
    level after buddies are ready, so pad injection happens there.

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

- No sound plays -> check the name exists in `sfx.gd` streams and the autoload
  `Sfx` is registered in `project.godot`; unknown names are silent no-ops.
- Cannot hide in a crate -> the hide spot must be in group `hide_spots`, on
  collision layer 1, and the player's `GrabRay` mask must include world (1).
- `set_hidden` crashes or does nothing -> `scenes/ui/hud.tscn` must contain the
  `HiddenPanel` node; `hud.gd` uses an `@onready` path to it.
- No level spawns / `zone` null -> `game_manager.LEVEL_SCENES[level_index]` is
  wrong or the level's pad is missing group `extraction`. Check the level scene
  has an `ExtractionPad` Area3D and re-import.
- Monster not chasing -> monster must be inside the loaded level scene (group
  `monster`) so `game_manager._collect_world()` injects `player`.
- Buddies walk to the old pad -> `game_manager` must set
  `buddy.pad_position = zone.global_position` after spawning the level (buddy
  `_ready` runs before the level exists).
- Shop button does nothing -> `main.tscn` must contain the `Shop` CanvasLayer,
  `run_end.shop_requested` must be connected in `game_manager`, and the shop
  needs `process_mode = 3` because the tree is paused.
- Upgrade purchase does nothing -> check `Upgrades.DEFS` cost and level, and
  that `game_manager._on_shop_purchase` is connected to
  `shop.purchase_requested`. Upgrades are visible only after the next run loads.
- Level does not advance -> only successful runs advance `level_index`; failure
  retries the same level/quota. Verify save `[progress] level_index`.
