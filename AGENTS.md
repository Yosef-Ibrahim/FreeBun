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

### Android export (Phase M1, 2026-12-11)

Everything lives on D: (`C:` has under 1 GB free):

- SDK `D:\Android\sdk` (cmdline-tools, platform-tools 37.0.3, build-tools
  34.0.0, platforms;android-34)
- JDK 17 `D:\Android\jdk17\jdk-17.0.21.1+2` (the system Java 25 does not work)
- Templates `D:\GodotData\export_templates\4.7.2.stable`, with
  `%APPDATA%\Godot\export_templates` as a junction to it
- Editor settings `export/android/android_sdk_path` and
  `export/android/java_sdk_path` point at those folders

Build a debug APK (arm64-v8a, min SDK 24, landscape):

```sh
export JAVA_HOME="D:/Android/jdk17/jdk-17.0.21.1+2"
export ANDROID_HOME="D:/Android/sdk"
export PATH="$ANDROID_HOME/platform-tools:$JAVA_HOME/bin:$PATH"
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --export-debug "Android" "build/android/freebun-dev.apk"
```

- The preset uses the prebuilt template (`use_gradle_build=false`), so no
  Gradle or NDK is needed. Min/target SDK overrides need a Gradle build, so the
  APK takes Godot's defaults (min 24, target 36).
- `rendering/textures/vram_compression/import_etc2_astc=true` is required for
  Android export and stays on for desktop.
- `build/` is gitignored. No phone is connected here, so on-device behaviour is
  always NOT TESTED.

### Protect the player save before any test (mandatory)

Any probe, harness, screenshot run or `--script` test can write
`user://save.cfg` (on Windows: `%APPDATA%\Godot\app_userdata\FreeBun\save.cfg`),
because `game_manager._apply_supplies()` saves on scene load.

1. Before the test, copy `save.cfg` and `save.cfg.bak` to a folder outside the
   project (e.g. `%USERPROFILE%\FreeBun-save-backup`).
2. Run the test. Never write a fake `[progress]` block into the live save unless
   the test is inside a temporary copy; prefer in-memory state.
3. Copy both files back afterwards and confirm with `diff` that `save.cfg`
   matches the backup.
4. Tell the user in the final message that the save was backed up and restored.

If a save is damaged anyway, rebuild it from the last known printed values and
say so in the same message.

## 3. Controls

| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Sprint | Shift (hold) |
| Crouch | Ctrl (hold; lowers head + quiet steps, breaks monster sight behind cover) |
| Grab / release | E or RMB (toggle) |
| Tow cart / let go | E while aiming at the cart (E or Q to let go) |
| Hide / leave crate | E while aiming at a hide spot (or Q to leave) |
| Talk | T (makes noise) |
| Throw | LMB while holding |
| Drop | Q |
| Buddy orders (nearest buddy) | Z fetch · X stay · C distract · V regroup |
| Ask buddy for energy | H (needs a close, unburdened buddy with charge) |
| Use supply (med kit / battery) | R |
| Talk to a buddy (typed chat) | Enter (pauses the run), Esc closes |
| Push-to-talk voice | Y (falls back to text; see Voice below) |
| Flashlight | F (toggle) |
| Extract early | G (while on pad below quota) |
| Pause menu | Esc (resume, restart, change map, settings, main menu, quit) |

## 4. Repo map

```
FreeBun/
  project.godot            # name, main scene, input map, layers, 1280x720, stretch canvas_items
  export_presets.cfg       # Android debug preset (arm64-v8a, prebuilt template, landscape)
  icon.png                 # app/window icon (original clay bunny + golden scarab)
  plan.md                  # design/plan source of truth + milestones + status log
  AGENTS.md                # this file
  .gitignore               # ignores .godot/, exports, OS junk
  Play Game.bat
  Open Editor.bat
  LICENSE                  # MIT, code and original assets
  assets/
    CREDITS.md             # asset attribution log (original CC0 WAVs + procedural visuals)
    screenshots/*.jpg      # real 1280x720 in-game captures used by the README
    branding/              # full-res icon source (FreeBun_icon_1024.png)
    audio/music/*.wav      # 7 seamless looping tracks (menu + 6 maps)
    audio/sfx/*.wav        # 21 foley & comedy SFX files
    previews/map_*.png     # 400x225 in-game screenshots for the map picker
  scenes/
    main.tscn              # Main(game_manager) -> LevelRoot, MenuCamera, Player, Buddy, Buddy2, HUD, RunEnd, Shop, MapSelect, PauseMenu, MainMenu, SettingsMenu, Museum, Hub, ChatBox, ContractBoard
    cart.tscn              # shared towable hand-cart (RigidBody3D, loot bed), spawned per level
    player/player.tscn     # FPS body + animated clay-bot hands + Flashlight under Camera3D
    level/level_01.tscn    # Storage: pad NW, 13 loot, 2 monsters
    level/level_02.tscn    # Cold Storage: pad NE, 15 loot, 2 monsters
    level/level_03.tscn    # The Vault: pad MID, 17 loot, 3 monsters
    level/level_04.tscn    # The Boiler Room: pad MID center, 19 loot, 3 monsters
    level/level_05.tscn    # The Toy Attic: pad NW corner, 21 loot, 4 monsters
    level/level_06.tscn    # The Pyramid: 90x70 huge map, pad NW, 23 loot, 5 monsters
    loot/loot_box.tscn     # value 20, mass 2, "Box"
    loot/loot_vase.tscn    # value 50, mass 6, "Vase"
    loot/loot_statue.tscn  # value 120, mass 12, "Statue"
    loot/loot_scarab.tscn  # value 200, mass 8, "Golden Scarab"
    loot/loot_safe.tscn    # value 280, mass 34, 2 carriers, "Pharaoh's Safe"
    loot/loot_sarcophagus.tscn # value 320, mass 32, 2 carriers, "Golden Sarcophagus"
    loot/loot_mimic.tscn   # inherited from loot_box: "Biting Box", value 60, bites carriers
    monster/monster.tscn   # group "monster"; clay body root "Mesh" + Eye/Ray + NavAgent + Hitbox
    buddy/buddy.tscn       # clay body root "Mesh" + HoldPoint + NavAgent + NameLabel
    hide/hide_spot.tscn
    ui/hud.tscn
    ui/run_end.tscn         # the night ledger (result screen)
    ui/about.tscn           # about this build: version, product key, credits
    ui/shop.tscn           # hidden CanvasLayer; rows built at runtime
    ui/map_select.tscn     # map chooser; accessible from MainMenu, PauseMenu, RunEnd
    ui/pause_menu.tscn     # Esc menu: resume / restart / map / settings / main menu / quit
    ui/main_menu.tscn      # title screen over live 3D level preview (Play/Maps/Shop/Settings/Help/Museum)
    ui/settings_menu.tscn  # full settings (Audio/Controls/Camera & Display/HUD & Save reset)
    ui/museum.tscn         # collected-loot museum screen (layer 3, ALWAYS)
    ui/hub.tscn            # between-run prep hub (layer 3, ALWAYS): status, shop, buddies
    ui/chat_box.tscn       # typed buddy chat over a dark overlay (layer 4, ALWAYS)
  scripts/
    settings.gd            # autoload Settings: persistent audio/controls/display/HUD/voice settings
    ui_theme.gd            # autoload UITheme: global Theme (gold/teal, fonts, buttons, panels)
    game_manager.gd        # menu/run flow, level loading, timer, save, UI wiring, hub/chat
    supplies.gd            # global class Supplies: $ items (medkit/battery/boost/patch/sparkplug)
    hub.gd                 # prep hub screen: wallet, run status, item cards, buddies, start
    chat_box.gd            # typed chat UI + log; emits command_submitted/mic_requested
    buddy_dialogue.gd      # global class BuddyDialogue: parse() typed requests, reply() lines
    voice.gd               # autoload Voice: offline TTS replies + honest mic/ASR fallback
    levels.gd              # global class Levels: display data for every map
    level_dressing.gd      # shared dressing node: ceiling, tiles, props, pad beacon
    player.gd              # FPS CharacterBody3D, health, hide, talk, flashlight, bob/shake, death
    grabber.gd             # player carry (PD force), heavy team-lift, cart towing, throw/drop
    loot.gd                # value/integrity/break/carrier/claimed_by + multi-carrier support
    loot_mimic.gd          # "Biting Box": bites its carrier after a delay, then tames
    cart.gd                # towable cart: PD tow force, yaw align, wheel spin, group "cart"
    monster.gd             # 8 roles with different senses, navmesh pathing, tells, stun, rig
    night_cast.gd          # the per-night cast: which senses each night puts in the room
    buddy.gd               # FOLLOW/FETCH/CARRY/ASSIST/STAY/DISTRACT/FLEE AI, orders + fear
    museum_hall.gd         # the walkable museum: bays, plinths, plaques, small-finds room
    contracts.gd           # autoload Contracts: the board's offers, the run's job, settlement
    contract_board.gd      # the contract room: three pinned cards, TAKEN/PASSED, the door out
    endless.gd             # autoload Endless: the record, the run in progress, the depth curve
    endless_layout.gd      # generated endless floor as data (rooms, doors, loot, spawn, pad)
    endless_level.gd       # turns that data into the real level kit: walls, loot, monsters, pad
    nav_route.gd           # static room-graph doorway routing fallback (bots)
    nav_baker.gd           # procedural face-based NavigationMesh baker (zero GPU readback)
    hide_spot.gd           # StaticBody3D crate you can hide inside
    noise_bus.gd           # autoload NoiseBus: noise events for listener AI
    sfx.gd                 # autoload Sfx: original WAV SFX (SFX + UI pools)
    audio_director.gd      # autoload AudioDirector: buses, bed, heartbeat, stings
    footsteps.gd           # class Footsteps: stride-driven step variants
    monster_voice.gd       # class MonsterVoice: one positional signature per role
    music.gd               # autoload Music: seamless looping WAV tracks + chase intensity
    main_menu.gd           # startup title menu & how-to-play overlay
    settings_menu.gd       # full settings UI + reset defaults/progress
    pause_menu.gd          # Esc pause menu + audio sliders
    map_select.gd          # map picker with Esc support
    hud.gd                 # HUD API (compass, damage flash, reboot countdown, FPS, subtitles)
    run_end.gd             # the night ledger: three columns, one action, build stamp
    about.gd               # about sheet: version, product key, credits
    build_info.gd          # version / commit / date / product key (stamped at export)
    result_backdrop.gd     # drawn concrete wall and lamp behind the ledger
    result_sheet.gd        # drawn paper: tear, holes, stains, rulings, light
    shop.gd                # upgrade shop UI + purchase/start/back signals
    upgrades.gd            # global class Upgrades: catalog + cost curve
    unlocks.gd             # global class Unlocks: the permanent reward each night hands over
    clay_kit.gd            # global class ClayKit: articulated clay-toy builders
    extraction_zone.gd     # pad Area3D, player_arrived/left, loot_entered, value/count
```

## 5. Scene wiring (main.tscn + levels)

- `Main` = `Node3D` with `game_manager.gd`. Children: `LevelRoot` (empty
  `Node3D`), `Player` (0, 0.1, 14), `Buddy` (3, 0.1, 13), `Buddy2` (-3, 0.1,
  13.5), `HUD` (CanvasLayer), `RunEnd` (CanvasLayer), `Shop` (CanvasLayer),
  `MapSelect` (CanvasLayer, layer 3), `PauseMenu` (CanvasLayer, layer 4),
  `MainMenu`, `SettingsMenu`, `Museum` (CanvasLayer, layer 3). Every UI
  CanvasLayer uses `process_mode = 3` (ALWAYS) so it works while the tree is
  paused.
- **There is no level or monster in `main.tscn`.** `game_manager._ready()`
  instantiates `LEVEL_SCENES[level_index]` under `LevelRoot`, spawns the shared
  `cart.tscn` as a child of that level at (8, 0.05, 15) and applies cart
  upgrades, applies the daily modifier to the level environment, swaps one box
  for the mimic, finds the pad via group `extraction` and monsters via group
  `monster`, injects `player`, sets each buddy's `pad_position`, and connects:
  `buddy.comment -> hud.show_subtitle`,   `player.health_changed -> hud.set_hp`, `player.hidden_changed -> hud.set_hidden`,
  `zone.player_arrived -> _end_run`, `run_end.shop_requested`,
  `run_end.map_requested`, `run_end.museum_requested`,
  `main_menu.museum_requested`, `museum.back_requested`,
  `shop.purchase_requested/start_requested/back_requested`,
  `map_select.map_chosen/back_requested`.
- Map picker: `RunEnd` has a **Maps** button (always visible) and the pause
  menu has **Change Map**. `game_manager` opens `MapSelect`, which lists every
  map from `Levels.DEFS` as an image card (thumbnail from the `preview` key,
  e.g. `res://assets/previews/map_1.png`). Choosing a map sets `level_index`,
  saves, unpauses and reloads the scene, so the chosen map sticks until the
  player picks another one (or wins and advances). `Back` returns to the pause
  menu or the run end, depending on who opened the picker (`_map_from_pause`).
- Pause: `PauseMenu` owns Esc. It pauses the tree, frees the mouse and offers
  Resume / Restart Run / Change Map / Quit plus Music and Sounds sliders.
  `game_manager` sets `pause_menu.can_open = false` while the run-end screen is
  up, so Esc never fights the result screen.
- Buddy2 overrides exports in the scene: `buddy_name = "Rusty"`, `style = 1`
  (RUSTY clay look), orange body.
- Levels own their monsters: `monster.tscn` is always in group `monster`, so
  `get_nodes_in_group("monster")` finds every instance in the loaded level.
- Extraction pads are `Area3D` group `extraction`, mask 6, 6x6, inside each level
  scene. Positions: L1 (-12, 0, -12), L2 (13, 0, -12), L3 (-18, 0, 3),
  L4 (-8, 0, 3.5), L5 (-16, 0, -13), L6 (-38, 0, -28).
- Hide-spot crates (group `hide_spots`) are instanced per level; L1/L3 use
  (-15, 9.5), (14, 3.5), (-6.5, -12), (13.5, -10.5); L2 uses
  (-15, 9.5), (14, 3.5), (-10, -13), (18, -8). L6 uses six spots:
  (-32, 9.5), (36, 3.5), (-38, -12), (36, -4.8), (-41.5, 24), (41.5, 28).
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

### Night rewards (unlocks.gd)

A first clear of a night is worth something the player can point at, and the
whole catalogue lives in `scripts/unlocks.gd` as one row per night:

| field | meaning |
|---|---|
| `id` | the unlock key written to `save.cfg` under `[unlocks]` |
| `exhibit` / `exhibit_note` | the museum plinth this night alone can fill |
| `kind` | `prep` (perk every run), `shop` (a new item), `modifier` (a new night) |
| `name` / `text` | the run-summary card, in the game's own words |

`game_manager._grant_unlock(night)` runs once per night on the first success
only, `_apply_unlocks()` applies the perks right after `_apply_upgrades()`, and
the run summary prints the card at the moment it happens. Shop items that are
earned carry `requires` + `requires_text` in `Upgrades.DEFS`, and the shop row
stays `LOCKED` with the night named until the unlock is in the save. Keep this
list short: one row per night, no trees, no tiers.

### player.gd
- `CharacterBody3D`; capsule; `Head` (y 1.55) with `Camera3D` (fov 75), `HoldPoint`
  (z -2.2), `GrabRay`, and `Grabber` child.
- Walk 5.0, sprint 7.0, mouse sensitivity 0.002, max HP 100.
- `signal health_changed(hp, max_hp)`, `signal hidden_changed(is_hidden)`,
  `signal crouch_changed(is_crouching)`, `signal talked`.
- Crouch (Ctrl hold): head drops `crouch_drop` (0.55 m) via `_update_stance`,
  walk speed ×0.5, footsteps ×1.7 apart and 10 dB quieter, sprint disabled.
  `get_sight_point()` returns the head position so monsters aim their LOS ray
  at the crouched head (low cover blocks it).
- Hide: `GrabRay` (mask includes world) aiming at a group `hide_spots` body sets
  `aimed_hide_spot`; E calls `enter_hide(spot)` (teleports inside, crouches camera,
  blocks movement/actions, sets `hidden = true`), E/Q leaves via `exit_hide()`.
  Monsters ignore hidden players (`monster._can_see_player` checks `player.hidden`).
  Leaving a crate is not a fixed teleport: `_free_stand_point()` tries the entry
  point, the crate's front and the four sides, and returns the first point where
  the player capsule does not touch world geometry (mask 1). Keep it that way: a
  crate against a wall or another prop otherwise drops the player inside a solid.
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
- Grab asks the loot for a carrier slot (`add_carrier`) and blocks when full;
  sets `carrier`/clears `claimed_by` and adds collision exceptions inside loot.
- Heavy loot (`required_carriers > 1`): solo carry uses 55% force, a 50% force
  cap and speed ×0.62; when a second carrier attaches, the loot applies the
  combined force and the player speed is ×0.82. Heavy loot cannot be thrown.
- Cart: `GrabRay` hitting a body with `start_tow` sets `towing_cart`; play speed
  ×0.85. LMB is ignored while towing; E/Q calls `stop_tow`.
- Throw: release + impulse `8 * mass` along camera forward. Drop: release only.
- `player.speed_multiplier` is set by heavy carry and cart towing; always reset
  to 1.0 on release.

### loot_forge.gd / loot_kit.gd (loot is generated, not placed)

The eight ladder scenes still hold loot nodes, but those nodes are only **slots**:
a type and a place. `game_manager._spawn_level()` calls `_forge_loot(level)`
before the mimic swap, which asks `LootForge.populate()` to throw the hand-placed
bodies away and build real ones from this run's seed.

- **Seed:** `_loot_seed(index)` = `LootForge.night_seed(night, runs, day)`, so a
  new run (a retry, a new night, a new day) is a new arrangement and the same run
  rebuilt is the same floor. `FB_LOOT_SEED` overrides it for the evidence harness.
- **What a piece is:** `LootForge.plan()` picks family, silhouette variant,
  size, colourway, wear, value, mass and break speed from the seed. `LootKit`
  builds it from primitives and merges every part into **one ArrayMesh** (one
  surface per colour), so a generated object is one MeshInstance3D, not fifteen.
- **Where it stands:** the room's own anchors - `level_dressing.loot_anchors()`
  (shelf bays, bench tops, the floor under the bench, corners, a floor grid) -
  then a clearance check against wall/prop rectangles, doorways, the pad, the
  other loot and a "not boxed in" test. A spot that fails every anchor falls back
  to the slot the scene used and is counted as `off-anchor` in the log line.
- **What must not change:** a night's named anchors keep their type (Box, Statue,
  Golden Scarab, the two heavy pieces), so contracts and the museum's small-finds
  shelves still work; only plain Vase slots may become a Tool or a Salvage, which
  keeps the type list at nine names for twelve shelf slots. The night's floor
  value is calibrated to +5% of the hand-placed scene's value (inside a 6% band),
  so the saved quota stays honest. `tests/loot_report.tscn` prints the before and
  after per night.
- **Endless:** `EndlessLayout.generate()` now prices each piece with its own size,
  and `endless_level._build_loot()` builds the same generated bodies from that
  data. The layout stays the source of truth for positions and the cycle's value.
- **Lazy:** nothing here runs at boot or in the menu. The plan is pure data (so
  `_level_census()` can price a night before it loads); bodies are built only in
  `_spawn_level()`.

### The horror look (level_dressing.gd, endless_level.gd)

Both dressers grade the exported colours (`_grade()`: saturation down, cold cast,
brightness down) and set the same environment: filmic tonemap, exposure ~1.1,
cold ambient ~0.35 energy, contrast up, saturation 0.66, depth fog, glow only on
emissives. `_dim_scene_lights()` reaches the scene's own sun and ceiling lamps;
`_build_lamps()` leaves every second fixture dead and gives the live ones a tight
range and a steep attenuation. `_build_horror_dressing()` adds grime, damp
patches, service pipes, dead cables, chains, debris, a collapsed shelf and wall
marks - all flat mesh, no collision, no shadows, so it never blocks a route or a
navmesh bake. Generated floors get `_build_grime()` per room and a dead lamp in
one room in three. Readability is the constraint: the pad beacon, the loot
albedo and the monster eyes stay brighter than the room on purpose.

### loot.gd
- Exports `base_value`, `display_name`, `break_speed`, `required_carriers`;
  vars `integrity`, `broken`, `carrier`, `carriers`, `claimed_by`, `delivered`.
  Join group `loot` in `_ready`.
- Impact above `break_speed` (4.5 m/s default; Safe/Sarcophagus 8, Scarab 7.5)
  degrades integrity. `_last_speed` (recorded each physics frame) is used, not
  the post-bounce velocity, so carried items really do lose value when you slam
  them into a wall. `get_value()` returns degraded
  value. `carrier` is the current primary carrier; `carriers` is the full list
  (max `required_carriers`). `claimed_by` is a buddy reservation; `delivered` =
  inside pad.
- `add_carrier(node, anchor, follow, damping, max_force)` / `remove_carrier(node)`
  manage collision exceptions and carrier state. Heavy items (2 carriers) get a
  single combined PD force toward the average of both anchors plus angular
  damping; solo-force logic lives in grabber/buddy.
- Value is paid out at run end (sum of loot in the pad), not per delivery.

### loot_mimic.gd / loot_mimic.tscn ("Biting Box")
- Inherits `loot.gd` (`extends "res://scripts/loot.gd"`), value 60, mass 2,
  display name "Biting Box", scene inherits `loot_box.tscn` so collision stays
  identical. `_ready` calls `super._ready()` and adds a face under `$Mesh`.
- While a `player`-group node is a carrier, it wiggles; after `bite_delay`
  (1.2 s) it bites: 10 damage, noise burst, honk, drops the holder, clears all
  carriers, `tamed = true`, renames "Tamed Biting Box" and greys the face.
  A tamed mimic is ordinary loot and can be delivered normally.

### buddy.gd (two instances: Bolt, Rusty)
- States: `FOLLOW` -> `FETCH` -> `CARRY`, plus `ASSIST` -> `ASSIST_CARRY` for
  heavy team lifts, and player orders `STAY` / `DISTRACT` / `FLEE`.
  - FOLLOW: follows player at `follow_distance` (3 m), scans every 1 s for free
    loot within `search_radius` (22 m of the player) and within 30 m of itself.
  - FETCH: claims loot (`claimed_by = self`), walks to it; picks up within 1.8 m
    (`add_carrier(self, ...)`), then CARRY. Also re-checks every 0.5 s for a
    heavy assist and aborts the fetch if the player needs a second carrier.
  - CARRY: carries with a PD force on `HoldPoint` (follow 10, damping 12,
    max force 3000), speed 3.0 scaled by mass, walks to the pad, delivers within
    2 m (`delivered = true`, carrier removed).
  - ASSIST: when the player holds a `required_carriers > 1` item within
    `assist_radius` (18 m), walks to it; within 1.8 m attaches as a second
    carrier, then ASSIST_CARRY.
  - ASSIST_CARRY: follows the player while the loot floats between both hold
    points; detaches if the player releases the item or dies.
  - STAY: stands still, clears the fetch claim; regroup (V) or a new fetch
    order resumes work.
  - DISTRACT (C): `command_distract(monster)` walks to within `distract_range`
    (4.5 m), shouts (`Sfx` talk + `NoiseBus.emit_noise` 30 m) and calls
    `monster.lure_to()` every 1.4 s; if the monster closes within 2.8 m the
    buddy gets scared.
  - FLEE: `_check_fear()` triggers when a real monster (WATCHER/LISTENER — the
    Collector is skipped) is within `fear_radius` (9 m), drops cargo/claims,
    runs 2 s at 1.15x speed, then returns to STAY/FOLLOW; `fear_cooldown` 12 s.
- Orders (`command_fetch/stay/distract/regroup`) come from `game_manager`'s
  Z/X/C/V handling. Fetch is refused while CARRY/ASSIST_CARRY (the order handler
  tries both buddies by distance so a busy one does not swallow it) and
  `command_fetch` refuses loot already claimed by someone else. Distract is
  refused while CARRY/ASSIST_CARRY or FLEE.
- The aimed fetch target is skipped when it is heavy (`required_carriers > 1`)
  or claimed; the fallback is the nearest free light item, so Z never silently
  no-ops.
- If a carried item loses this buddy from its `carriers` list (mimic bite),
  `_apply_carry_force` clears the hold and returns to FOLLOW instead of pulling
  thin air.
- `_find_loot` skips `required_carriers > 1`; heavy loot is only moved by
  assisting the player.
- Aborts if target becomes invalid/delivered/carried by someone else, or player
  gets > 28 m away.
- Movement uses `nav_route.gd` waypoints; route recomputed every 0.5 s in FOLLOW
  and whenever a target changes. Waypoints closer than 1.2 m are skipped.
- Facing is smoothed (`turn_speed` 8, `_face_motion`) only from real frame
  displacement; under 0.3 m/s it holds the current yaw. The old velocity
  fallback made a blocked buddy spin in place, so do not bring it back.
- Stuck recovery (`_update_progress`): under 0.25 m of real progress in 0.5 s
  starts a 0.9 s sidestep along the blocking wall's tangent (deterministic
  direction via `_wall_normal()`, no random flip); after 4 failed cycles
  `_recover_nudge()` hops to the closest navmesh point toward the goal. This
  uses displacement, not velocity: a wedged buddy can hold full velocity while
  standing still.
- Buddies join group `buddy` and `_separate_from_buddies()` pushes them apart
  within 1.1 m (max 0.05 m per frame), so the two never stand inside each other.
- Emits `comment(text)` for subtitles (idle barks + pickup/delivery lines).
- Clay look: `style` export (`BOLT` / `RUSTY`). `_build_look()` runs in `_ready`
  and delegates to `ClayKit.build_buddy()`, which adds low-poly
  `MeshInstance3D` parts as children of `$Mesh` (sphere body root, still the
  node that gets the `body_color` material override and any future body
  animation). `$HoldPoint` and `$NameLabel` paths are unchanged.
  Bolt: big friendly eyes, antenna ball, belly panel. Rusty: wider head,
  mismatched eyes, crooked antenna, uneven arms/feet, lighter patches.

### cart.gd / cart.tscn (shared towable cart)
- Spawned by `game_manager._spawn_level()` inside each loaded level at
  (8, 0.05, 15); group `cart`. RigidBody3D mass 30, layer/mask 1, upright axis
  locks on X/Z, friction physics material.
- Collision: undercarriage + chassis + bed + 4 low rails (loot can rest in bed);
  mesh bed/wheels/handle are visual only, 1.3 x 2.1 m. The **collision** box is
  slimmed to 1.0 x 2.0 m so it clears the 2 m doorways; friction 0.3,
  `can_sleep = false`, and `contact_monitor = true` + `max_contacts_reported = 8`
  (required: `_integrate_forces` reads contact normals for the wedge logic).
  Wheels spin from forward speed.
- Upgrade hooks: `apply_upgrades(wheels_level, cage, lamp)` (called by
  `game_manager._spawn_level`) scales tow force x1.08 and speed x1.03 per
  wheels level; `cage_active` draws bars over the bed and makes
  `is_protected(item)` shield bed cargo from The Collector; the lamp adds a
  warm `SpotLight3D` at the handle.
- `start_tow(player)` / `stop_tow()`; `towing` bool. The cart records the
  player's walked path (`_trail`, sample every 0.3 m). Its tow target blends
  between the trail point 2.7 m behind and a point 2.7 m ahead along the travel
  direction (`_side` −1..1, picked from which side the cart sits on; push works
  as well as pull). A PD force drives it, speed-capped at `max_tow_speed` (6 m/s)
  so it cannot slam walls and break cargo; a Y torque aligns yaw to
  `_travel_dir`; player speed x0.85 (reset on stop).
- Anti-wedge (`_apply_tow_force` + `_integrate_forces`): under `stuck_speed`
  (0.15 m/s) for `stuck_time` (0.55 s) next to a wall counts as wedged. Then the
  tow force is projected off the wall plane, a lane-centring offset from lateral
  raycasts (`_lane_offset`, ±1.2 m) steers the cart to the middle of the free
  doorway span (decays after it frees), and a wall-tangent `slide_assist_force`
  pushes it off the jamb. After `escape_time` (3 s) the cart is warped (inside
  `_integrate_forces`) to the walked path behind the player, yaw along travel,
  and switches to pull. This (with the trail tow) is what makes cargoed carts
  pass the 2 m doors reliably.
- Auto-unload: `delivery_zone` is the first pad in group `extraction`. When the
  cart is within `unload_radius` (3.2 m) of the pad center, `_unload_cargo()`
  scans its bed bounds (±0.8 x, ±1.15 z, y 0.2-1.9), teleports every unclaimed,
  undelivered loot body to free slots on the far side of the 6 x 6 pad, sets
  `delivered = true` and clears `claimed_by`. The cart is then empty for the next
  load; `unload_cooldown` (0.8 s) prevents repeat triggers. Loot on the pad is
  counted by the pad `Area3D` as usual.
- `grabber.gd` detects `start_tow` on the ray collider; LMB is ignored while
  towing; E/Q or player death/hide stops the tow.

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
- `CharacterBody3D`; exports `role` (`WATCHER` / `LISTENER` / `COLLECTOR`),
  `look` (`DEFAULT` / `EGYPTIAN`), `display_name`, `body_color`, `sight_range`,
  plus roam tuning: `roam_whole_map` (true), `roam_min_distance` (6 m),
  `roam_max_distance` (30 m).
- Movement: a `NavigationAgent3D` follows the level navmesh (see 7.14).
  WATCHER chases when the player is within `sight_range` and LOS (`Eye/Ray`,
  world mask). `player.hidden` blocks vision. The LOS ray aims at
  `player.get_sight_point()` (the head), and crouching multiplies the effective
  range by `crouch_sight_mult` (0.55), so low cover hides a crouched player.
- Arrival waves (director in `game_manager`): only one monster starts active;
  the rest are parked off-map (`process_mode = DISABLED`, layer 0, hitbox off)
  and released later, so `monsters` in this file can list inactive ones. Do not
  assume every node in group `monster` is simulating.
- Roaming: picks random navmesh points 6-30 m away anywhere on the map, strolls
  at a jittered speed (0.85-1.5x, clamped 0.8-2.6 m/s), pauses 0.4-1.4 s to look
  around, and re-targets after arrival or a bonk. If the navmesh is not ready it
  falls back to a random point inside `wander_radius` around `home`.
- `_move_to(goal, speed, delta)` re-targets the agent every 0.25 s (or when the
  goal moves > 1 m) and steps along the path. If the navmesh is not synced yet
  or the path is empty, it falls back to direct steering, so monsters work even
  if a level has no `NavBaker`.
- LISTENER: sight 6 m but subscribes to `NoiseBus.noise_made` (hearing 28 m),
  walks to the noise (`investigate_speed`) for 7 s, "SNIFF SNIFF" if it finds
  nothing. Loot impacts and player talking emit noise.
- COLLECTOR ("THE COLLECTOR"): spawned by `game_manager` with the first wave.
  Wanders and scans every 1.2 s for free, undelivered, unclaimed loot within
  24 m (at least 5 m from the pad, at least 3 m from its own nest, not inside a
  caged cart). Steals it by teleporting it near its nest (`collector_nest`, its
  spawn point), clears `carrier`/`claimed_by`, emotes "MINE MINE MINE", then
  hunts the next one; 4 s steal cooldown. It abandons a target the moment a
  buddy claims it. `_loot_caged()` loops group `cart` and calls
  `is_protected()`.
- `lure_to(position, seconds)` sends any role to investigate a spot (used by the
  buddy distract order). Investigate timer now applies to all roles.
- Stuck in chase (velocity ~0 for 0.8 s): "BONK!" + 0.6 s sidestep whose
  direction is the wall tangent toward the player (`_slide_dir()`), so it slides
  around crates/pillars instead of flipping left/right. Facing is smoothed
  (`turn_speed` 7 via `lerp_angle`); the dance/idle spins stay explicit.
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
  COLLECTOR keeps the watcher look plus `_build_sack()`: a cloth sphere sack,
  gold torus strap and three coin cylinders under `$Mesh`.
  `$Mesh` scale/position/rotation animations (squash, dance, spot wobble) still
  deform the whole character. Eyes cast no shadows; emote/name tags sit at
  y 2.85 / 3.35 so tall ears do not cover them.
- `Look.EGYPTIAN` layers on top of either archetype: tail, 3 toes per foot, gold
  pharaoh collar, gold headband, teal/gold striped nemes lappets, small gold
  crown with a teal cobra, lapis brow (watcher) or ear cuffs + eyeliner
  (listener). Same `$Mesh` root, so all animations/jokes still work.

### sfx.gd (autoload `Sfx`)
- Loads pre-rendered original WAVs from `assets/audio/sfx/` (16-bit mono,
  22 050 Hz) into `streams`; every sound is generated by `tools/make_audio.py`,
  so the repo stays license-clean. Do not add third-party audio without logging
  it in `assets/CREDITS.md`.
- `Sfx.play(name, pitch := 1.0, volume_db := -8.0)` round-robins 8 `SFX` players.
  Names starting with `ui_` go to a second pool on the `UI` bus instead.
- `Sfx.stream(name)` returns the raw `AudioStream` so a caller can own its own
  player (3D footsteps, monster breaths, the ambient bed).
- Adding a name that does not exist is a silent no-op.

### audio_director.gd (autoload `AudioDirector`)
- Owns the buses (`default_bus_layout.tres`, rebuilt by
  `tools/build_bus_layout.gd`): Master -> Music -> Ambient, and
  Master -> SFX -> (UI, Monster). `Settings.apply_all` reaches it through
  `Music.apply_volumes`.
- `start_run(seconds)` / `set_time_left(t)` / `end_run(success)` drive the run:
  the ambient bed fades in, thins in the last minute (pulse layer drops to
  -44 dB, drone to -8 dB) and the stings fire. `attach_world(player, monsters,
  zone)` is called by `game_manager` after the level exists.
- Heartbeat is `proximity x carried value`: quiet with empty hands, loud and
  fast with a statue in your arms and a monster inside 16 m.
- `duck()` drops the Ambient bus 9 dB (and Music 3.5 dB) for ~1.6 s whenever a
  monster cue plays, so the bed never buries a threat.
- `trace_enabled` + `trace` record every cue for the audio probe.

### footsteps.gd (`class_name Footsteps`)
- Distance-driven stride emitter; one instance per body (player, both buddies).
  Picks `step_N` / `step_carry_N` (mass >= `carry_mass`) / `step_buddy_N`,
  never repeats the previous variant, jitters pitch, and uses 3D players for the
  buddies so you can hear where they are.

### monster_voice.gd (`class_name MonsterVoice`)
- Per-monster `AudioStreamPlayer3D` breath loop plus timed growls on the
  `Monster` bus; `alert()` fires the moment the monster spots you.

### noise_bus.gd (autoload `NoiseBus`)
- `emit_noise(position, loudness, source)` emits `noise_made(position, loudness,
  source)`. Loot plays it on hard impacts (>= break speed); player talking plays
  it too. LISTENER monsters filter by `min(hearing_range, loudness)`.

### hide_spot.gd / hide_spot.tscn
- `StaticBody3D` crate (group `hide_spots`, layer 1) with four walls, floor, and
  collision. `get_hide_point()`, `get_exit_point()`, `occupy()`, `release()`.
- Player hides via E while aiming at it; one occupant per crate.

### game_manager.gd (levels, progression, shop flow)
- `LEVEL_SCENES` preloads `level_01` through `level_06`. `level_index` (0-based) is saved and
  clamped. Run time is per map via `Levels.run_time(index)` (`Levels.DEFS["time"]`,
  `DEFAULT_RUN_TIME = 480` fallback). `money`, `quota` (start 100), `upgrades`,
  `time_left`, `running`.
- `_ready`: initialize+load save -> pick the date-seeded daily modifier ->
  grab `Player/Buddy/Buddy2/HUD/RunEnd/Shop/Museum` by hard path -> instantiate
  the level under `LevelRoot` -> spawn the cart and call `apply_upgrades` ->
  `_apply_modifier_to_level` -> `_place_mimic` -> `zone` from group
  `extraction`, `monsters` from group `monster` -> apply upgrades -> inject
  `player` into monsters/buddies and set `buddy.pad_position = zone.global_position`
  (buddy `_ready` runs before the level exists, so this assignment is required).
- `_process` updates timer, HUD run progress (`zone.get_total_value()` vs
  `run_quota`), delivery popup, buddy status lines, tutorial steps,
  grab prompt and carry label, and handles buddy orders (Z/X/C/V via
  `_handle_buddy_orders`: fetch uses `_fetch_target()` (aimed loose/light item
  or nearest free one) and tries `_buddies_by_distance()` until a buddy
  accepts; distract uses `_nearest_active_monster()` which skips the Collector
  and dazed monsters).
- Tonight's twist: `night_events.gd` (the pool and the draw) and
  `night_event_runner.gd` (what the drawn row does in the room). One row a
  night, seeded from (night, attempt, day), so a replay is the same twist and a
  fresh attempt is not. The row is drawn once, on the frame the floor is built
  (`_draw_night_event`, right after `_forge_loot`), and the same draw is shown on
  the title screen (`main_menu.open` gets it through `_menu_info`), on the HUD
  card at run start (`hud.show_night_event`) and on the night chip all run.
  Rows: Quiet Night (nothing), The Lights Go, The Pad Shuts, The Crew Breaks,
  The House Echoes, The Hall Folds, One Of Them Gets Up, The Clock Runs, and
  Harvest Moon (needs the night-8 crown). `compatible()` refuses a row the
  night cannot carry: a 240 s night never gets the pad or the running clock, a
  three-piece floor never gets the walking piece, a heavy contract never gets
  it, a rule that already does the row's job (steam/silent alarm vs echo, wilt
  vs clock) takes its place, and the night number gates the harsh rows.
  `FB_NIGHT_EVENT=<id>` pins a row and `FB_NIGHT_EVENT_SEED=<n>` pins the seed;
  the game never sets either. `tests/night_event_probe.tscn` checks the pool,
  the distribution, the replay and every row live; `tests/night_event_shots.tscn`
  takes the frames (run it under xvfb).
- `_place_mimic(level)` swaps one level-owned loot named "Box" for
  `loot_mimic.tscn` at the same transform (still counts as one loot).
- Monster waves: `_prepare_monster_waves()` (after `_collect_world`) keeps
  `WAVE_INITIAL_ACTIVE` (1) monster live, deactivates the rest into
  `_monster_queue`, sets `_wave_timer = _wave_first_delay` and pushes the HUD
  threat counter. `_update_monster_waves(delta)` pops 1 (sometimes 2) at a time
  every 65-95 s x `_wave_gap`, places them at `_monster_spawn_point()` (random
  navmesh point > 26 m from the player, else the farthest `MONSTER_SPAWNS`
  doorway), re-enables process/layer/hitbox, plays the alert SFX and shows a
  subtitle. On the first release it also spawns The Collector once
  (`_spawn_collector`, role COLLECTOR, name "THE COLLECTOR"). `hud.set_threat(
  active, total)` is refreshed on release.
- Run end when player enters pad (`zone.player_arrived`) or timer hits 0.
  - **Idempotent:** `_run_finalized` is set first; repeated calls (signal +
    timer + button) return immediately, so money/museum/stats can never double.
  - Earned = total `get_value()` of loot bodies overlapping the pad (includes
    buddy deliveries). `_record_museum()` returns how many bodies it counted;
    it re-checks `zone.overlaps_body()` so touched-but-not-extracted loot is
    never registered.
  - Museum registration happens on BOTH outcomes (partial progression): items
    that really reached the pad are kept even when the quota is missed.
  - Success only (`earned >= run_quota`): `money += earned`,
    `quota = round(quota * 1.3)`, `level_index = (level_index + 1) % size`,
    win streak +1. Failure: fail streak +1, no money, no quota growth, no level
    advance.
  - `_release_claims()` drops buddy cargo/claims before saving, then `_save()`,
    then `RunEnd.show_result({...})` (a dictionary with only calculated
    values: earned, quota, wallet, items, success, difficulty, museum_new,
    next_note), frees the mouse and pauses the tree.
  - `run_quota` is the quota target for THIS run: `quota * difficulty.quota *
    adaptive.quota`. The stored `quota` still grows x1.3, so the economy is
    unchanged and Standard stays the baseline.
- Museum wiring: MainMenu and RunEnd both emit `museum_requested`;
  `_on_menu_museum` / `_on_run_end_museum_requested` open the `Museum` layer via
  `museum_ui.open(museum)`; `museum_ui.back_requested` hides it and restores
  the calling screen.
- Shop handlers: `_on_shop_requested` hides run end and opens the shop;
  `_on_shop_purchase(id)` validates level/cost, deducts, increments, saves and
  re-opens (refreshes) the shop; `_on_shop_back` returns to run end;
  `_on_shop_start` unpauses and reloads the scene.
- `_apply_upgrades` (scene load): speed +8%/lvl walk+sprint; vitality +20/lvl
  max HP; grip +10%/lvl `grabber.hold_follow` and `max_force`; buddy +8%/lvl
  `move_speed` and `carry_speed`. Applied to base exports each run, so effects do
  not stack across reloads.
- Save: `ConfigFile` at `user://save.cfg` (shared with `Settings`):
  - `[meta]` `version` (2)
  - `[progress]` `money`, `quota`, `level_index` (clamped on load)
  - `[upgrades]` `speed`, `vitality`, `grip`, `buddy`, `cart` (0..5),
    `cage`, `lamp` (0..1) — each clamped to its `Upgrades.DEFS` max
  - `[museum]` display name -> `[count, total value]` (guarded by
    `has_section`, so older saves load; non-numeric/zero entries are skipped)
  - `[stats]` `runs`, `wins`, `fails`, `fail_streak`, `win_streak`,
    `lifetime_earned`, `best_earned` (drives adaptive help and the menu line)
  - `[settings]`/`[audio]` written by `Settings`; `_save()` loads the file first
    so those keys survive.
  - Migration = missing keys fall back to defaults; no key is ever rewritten
    with a guessed value. A broken/missing file loads safe defaults instead of
    crashing or wiping another section.
  - Before every write, the current good file is copied to
    `user://save.cfg.bak` (a crash mid-write leaves one recoverable copy).

### difficulty.gd (global class `Difficulty`)
- Owns `MODES`: Relaxed / Standard / Challenging. Each entry has time, quota,
  sight, wave-gap, first-delay and damage multipliers plus hard `*_min`/`*_max`
  bounds. Standard is exactly x1.0, so it is the baseline and the default.
- `Settings.difficulty` (0..2) and `Settings.adaptive_assist` persist in
  `[settings]`. `game_manager._prepare_run_plan()` reads them when a run starts,
  so a mode change never affects the current run. Pressing Play after changing
  the mode reloads the level once to apply the new pacing.
- `Difficulty.run_plan(mode, adaptive, fails, wins)` returns this run's numbers.
  Adaptive help only EASES: from 2 consecutive failures it adds +5% time and
  -3% quota per step, at most 2 steps, then clamps inside the mode bounds
  (Standard: time <= 1.08, quota >= 0.94). It applies to the NEXT run only and
  is skipped when `adaptive_assist` is off.
- Applied in `game_manager`: `run_time = Levels.run_time * plan.time`,
  `run_quota = quota * plan.quota`, monster `sight_range *= plan.sight`, wave
  first-delay/gap scaled, `player.damage_taken_multiplier = plan.damage`.
  Daily modifiers multiply on top, never override.

### UI pass notes (HUD / run end / shop / museum / settings / tutorial)
- HUD: `DifficultyChip` (mode + HELP ON), `DeliveryPopup` (+$X when the pad
  value rises), `BuddyPanel` (`Bolt · Carrying to pad` / `Rusty · Guarding`,
  refreshed every 0.25 s from `buddy.status_text()`). Subtitle size comes from
  `Settings.subtitle_size`.
- Run end: `Kicker` (mode), `MuseumRow` (+N new exhibits `Note` explains what
  was kept on failure, Retry only says Next Run on success, and buttons lock
  after one press.
- Shop rows print `Permanent · now: ... -> next: ...` from
  `Upgrades.effect_text()`; unaffordable rows read `Need $X` and are disabled.
- Museum groups cards by shelf (Small finds / Valuables / Heavy pieces /
  Oddities / Other) and shows item types beside count and lifetime value.
- Settings is grouped GAMEPLAY (difficulty + help mode), CONTROLS, AUDIO, VIDEO,
  ACCESSIBILITY & HUD (subtitle size, UI scale 0.8-1.15, reduced motion).
  "Reset Save Data" only erases progress.
- Tutorial: on the first run (and after "Replay Tutorial" in Help) a 3-step
  objective line teaches move / grab / deliver, advances on the real action,
  times out after 75 s and saves `tutorial_seen`.
- Map selection has a difficulty row above the cards, says that clicking a card
  starts that map, and its card grid scrolls so six maps always fit 720p.

### shop.gd + upgrades.gd
- `upgrades.gd` global class `Upgrades`: `DEFS` (id -> name/desc/base_cost/
  max_level) and `cost_for(id, level) = round(base_cost * 1.6 ^ level)`.
- IDs: `speed` ($100), `vitality` ($120), `grip` ($150), `buddy` ($80),
  `cart` ($120, max 5: +8% tow force +3% speed/lvl), `cage` ($160, max 1:
  Locked Cargo Cage blocks Collector steals), `lamp` ($90, max 1: Cart
  Headlamp spotlight).
- `shop.tscn`: hidden `CanvasLayer`, `process_mode = 3`, layer 2, `Overlay`,
  `Panel/VBox/{Title,Wallet,Hint,Scroll/Items,Buttons/{Back,Start}}`
  (the item list scrolls; 7 rows do not fit otherwise).
- `shop.gd` builds one row per `Upgrades.DEFS` id at runtime (title, desc, level,
  Buy button) and disables unaffordable/maxed buttons. Signals:
  `purchase_requested(id)`, `start_requested`, `back_requested`. The shop never
  touches money itself; `game_manager` does.
- `run_end.gd` has a `Shop` button (visible only on success) that emits
  `shop_requested`; on success Retry is labeled "Next Run".

### night_director.gd (global class `NightDirector`)

The ladder: every map is a "night" with its own rule, its own optional contract
and a pressure curve inside the run. All of it lives in this one class; it owns
no nodes and `game_manager` calls it.

- **Map rule** (`Levels.DEFS[i]["rule"]`, keys `id`, `name`, `text`, plus
  optional `quota`, `payout`, `break`, `wave`, `first_delay`, `noise`,
  `monster_speed`). `apply_to_level()` is the only place a rule touches the
  world: loot `break_speed` (Brittle Cold) and monster `move_speed` /
  `wander_speed` (Wind-Up Toys). `game_manager` folds `quota`, `wave` and
  `first_delay` into the run plan, so difficulty, daily modifier and the rule
  compose instead of overriding each other.
- **Contract** (`Levels.DEFS[i]["contract"]`, keys `kind`, `count`, `bonus`,
  `text`): an optional cash job. `game_manager._on_loot_reached_pad()` marks a
  body `delivered` once and calls `note_loot()`; kinds are `boxes`, `items`,
  `statue`, `scarab`, `heavy`. Paying it is a payout line, not a win condition.
- **Pressure curve**: `STAGE_NOTICE_AT` (0.5 of the quota) releases one queued
  monster early and tightens the wave gap; `STAGE_FINAL_AT` (0.85) pays
  `FINAL_HAUL_STEP` extra per delivery. Both emit `stage_reached` for HUD text.
- **Haul chain**: a delivery inside `CHAIN_WINDOW` (18 s) grows `chain` (max 5)
  and pays `CHAIN_STEP` per step as cash. Chain and final-haul cash accumulate
  in `bonus_cash` and are added to the payout.
- **Payout** (`payout(pad_value, win_streak)`): base pad value + rule percent +
  chain cash + win-streak percent (5%/win, max 25%) + contract. `game_manager`
  adds the ladder-clear bonus on the last night and pays only on success.
- `chip_text()` is the persistent HUD line: night number, rule, pressure,
  chain and contract progress. `hud.set_night()` renders it.

### hud.gd
- CanvasLayer with `StyleBoxFlat` panels. API used by game code:
  `set_energy(energy, max_energy)`, `set_supplies(medkits, batteries)`,
  `show_item(text)` (pickup/toast popup), `show_energy_note(text)`
  (6 s readable energy result/refusal above the crosshair),
  `set_mic_active(bool)` (reserved for a
  real recognizer; nothing turns it on today),
  `set_money(int)`, `set_quota(int)` (the run target), `set_difficulty(name, adapted)`,
  `on_pad_value_changed(value)`, `set_buddy_status(name, status, warm)`,
  `set_run_progress(value, quota)`,
  `set_time(seconds)` (turns red <= 30 s), `set_hp(hp, max_hp)`,
  `set_carry(text)` (hides panel when empty), `set_prompt(text)`,
  `set_hidden(bool)`, `set_crouched(bool)` (crouch indicator, hidden while in a
  crate), `set_threat(active, total)` (monster counter, green/amber/red),
  `set_objective(text)` (fades after 8 s), `show_subtitle(text)` (4 s).
- Node paths: `TopLeft/VBox/{Money,Quota,RunBar,RunLabel}`, `TimerPanel/Timer`,
  `Objective`, `HPanel/VBox/{HPBar,HPLabel}`, `CarryPanel/CarryLabel`, `Prompt`,
  `SubtitlePanel/Subtitle`, `HiddenPanel`, `ThreatPanel/Label`, `CrouchPanel`.
- `Crosshair` Control runs `crosshair.gd` (`_draw` dot + ticks, mouse_filter 2).

### run_end.gd / run_end.tscn - the night ledger
- The result screen is **a page, not a dialog**. `scripts/result_backdrop.gd`
  draws the concrete wall and one lamp; `scripts/result_sheet.gd` draws the
  sheet itself: torn top edge, punched corners, stitch line, ring stains, ruled
  ledger lines and a lamp falloff across the paper. The scene's margins use the
  same fractions as the sheet (`LEFT/RIGHT/TOP` in `result_sheet.gd`), so text
  always lands on the paper. Change one, change the other.
- Layout, from the horror references he sent: a stamped banner heading
  (`EXTRACTED` / `QUOTA MISSED` / `BANKED` / `RUN OVER`) with a rubber-stamp
  verdict on its right, then three ruled columns - **THE HAUL** (delivered,
  quota, over/short, items, bonus), **THE NIGHT** (room, rules, time inside,
  contract, next night), **THE BOOK** (wallet, museum, career totals, unlock,
  crew) - then the remarks, then the action row, then the foot.
- `show_result(result)` reads only values `game_manager` calculated. Fields it
  uses beyond the money: `time` (seconds inside), `night_played` (index, number,
  of, title, rule - the night that was actually walked, not the next one),
  `career` (runs, wins, lifetime), plus `endless` for an endless summary.
- **One filled surface per page**: the primary action (NEXT NIGHT / TRY AGAIN /
  GO AGAIN). Shop, Museum, Prep Hub, Main Menu and Quit are flat words under it.
  `_lock()` disables every button on the first press so one click cannot fire twice.
- The foot carries `BuildInfo.stamp()` and a click-to-copy product key, so the
  version is readable from inside a run. `process_mode = 3`.

### Build identity: build_info.gd + tools/build_release.py
- `scripts/build_info.gd` holds `VERSION`, `COMMIT`, `BUILT_AT`,
  `PRODUCT_KEY`, `ENGINE` and the helpers `stamp()`, `key()`, `log_header()`.
  The committed file carries **dev values**; `tools/build_release.py` rewrites
  it at export time and restores it afterwards, so it cannot drift from what
  was built.
- The **version string** is `v<semver> · <commit> · <build date>` (semver from
  `project.godot`'s `config/version`). Shown in the title menu's footer, the
  pause screen's foot, the run summary's foot and the About sheet.
- The **product key** is `FB-XXXX-XXXX-XXXX`, a fingerprint of everything that
  decided the build (commit, tree hash, dirty diff, date, engine, presets). It
  is *not* a licence: nothing asks for it and nothing is locked. It is written
  into the log header and into `save.cfg` (`[meta] build`, `[meta] build_key`),
  and printed back when a save comes from another build.
- It is deliberately not a hash of the exported binary's own bytes: the key
  lives inside the binary, so hashing the binary after writing the key changes
  it. Each package's `BUILD.txt` records the binary's SHA-256 next to the key,
  so key -> exact bytes is one lookup.
- `python3 tools/build_release.py --godot <godot>` exports Windows and Linux,
  writes `BUILD.txt` + `README.txt` into each folder, zips them and splits the
  zips into 19 MiB parts for chat upload. `--no-split` and `--date` exist for
  local builds.
- `scenes/ui/about.tscn` + `scripts/about.gd`: the About sheet (version, key,
  engine, credits), opened from the title menu's About button and from the
  build line on the pause screen.

### museum_hall.gd / museum_hall.tscn
- The museum is a **room you walk through**, not a menu of tiles. A `Node3D`
  living at `HALL_ORIGIN = (0, -200, 0)` inside `main.tscn`; built lazily on
  first entry (`_ensure_built`), never in `_ready` - building it at load
  starved the monster chase and broke `tests/monster_tension_probe.gd`.
- 11 x 30 m hall, four bays a side, one per night in `Unlocks.def_for_night`
  order. Earned = warm spotlight, relic on the plinth, plaque with the exhibit
  name and "Night N - <map>"; sealed = cold niche, draped cloth, plaque reads
  `Sealed`. A small-finds room through the arch at the far end; item types
  alternate walls (even index left, odd right) so a young collection fills both
  sides.
- `open(data, unlocked)` takes `game_manager.museum` and `.unlocks`;
  `back_requested` fires from the door `Area3D` or Esc. `bays[i]` is the
  probe-readable record of each bay.

### endless.gd (autoload `Endless`) + endless_layout.gd + endless_level.gd

The mode after the ladder. Three files, one responsibility each.

- **`endless.gd` (autoload `Endless`)** owns the record (`unlocked`,
  `best_cycle`, `best_earned`, `runs`, `last_cycle`, `last_earned`), the run in
  progress (`active`, `depth`, `run_seed`, `cleared`, `run_earned`) and the curve.
  `plan_for(depth, layout)` is the only place a cycle's quota, clock, monster
  count, sight/speed multipliers and loot value multiplier are decided, and both
  the level builder and the HUD read that one dictionary.
  `game_manager._save()` calls `write_to(cfg)`; `_load_save()` calls
  `load_from(cfg)` then `migrate(has_unlock("harvest_crown"))` once.
- **`endless_layout.gd` (`class_name EndlessLayout`)** generates a floor as data:
  a grid of rooms (`grid_for(depth)`: 3x3, then 4x3 from cycle 3, 4x4 from cycle
  6), doorways from a randomized spanning tree plus ~32% extra links, wall boxes
  already split around each doorway, loot spots, hide spots, crate spots, monster
  starts, spawn and pad. Deterministic per `(seed, depth)`; the probe compares
  seeds by `signature`.
- **`endless_level.gd`** is the only thing that builds geometry, and only from an
  endless run start (`game_manager._spawn_endless_level()`). It reuses the game's
  kit: CSG walls/floor/crates, the real loot scenes, the real monster scene, the
  real `extraction_zone.gd` pad and the real hide crates. Loot `base_value` is
  priced once here from the depth, so the pad, the quota and the summary cannot
  disagree.

Wiring: `main.tscn` gains **no nodes**. `game_manager` has `endless_mode`,
`endless_depth`, `_endless_layout` and `endless_plan`; `_spawn_level()` branches
to `_spawn_endless_level()`, `_prepare_run_plan()` sizes the run from
`Endless.plan_for()`, `_setup_night()` keeps the director but clears its rule and
contract, and the run ends through `_end_endless_cycle()` (quota met: bank and
generate the next floor) or `_end_endless_run(banked)` (clock out or G on the
pad: record and summary).

Money goes into the same wallet and is banked the moment a cycle is cleared; a
failed cycle pays nothing unless the player banks it with G. Crew experience is
earned there like anywhere else. The ladder's `quota`/`level_index` are never
touched, and endless grants no night rewards.

### contracts.gd (autoload `Contracts`) + contract_board.gd / contract_board.tscn
- The **contract board**: three side jobs are pinned up in the prep hub before a
  run; the player takes one or none; it settles on the run summary. Per run and
  in memory only - nothing about a contract is written to save.cfg.
- `TEMPLATES`: boxes / statues / value / halftime / nodamage / heavy / scarab.
  `legal_pool(level_index, census)` drops any template the night cannot support
  (the census is the level's real loot, counted once per level by
  `game_manager._level_census`), so an impossible job can never be offered.
  `offers_for()` shuffles with a seeded RNG (night + run count + date) and takes
  three; `ensure_offers()` keeps them stable while the board is open and
  reshuffles for a new run.
- `take()` stores the pick; `take_for_run()` is called once from
  `game_manager._ready`, so a scene reload spends the pick and a retry starts
  with no contract. `begin()` resets the run's progress; `note_delivery()` and
  `note_damage()` are fed from `_on_loot_reached_pad` and the player's `damaged`
  signal; `chip_suffix()` is appended to the night chip; `settle()` returns
  met/missed and what was really paid.
- A board contract **replaces** the night's own `Levels.contract` for that run
  (`night.contract = {}`), so nothing is counted or paid twice. Money only moves
  on a successful run; a met job on a failed run pays nothing.
- The room: `ROOM_ORIGIN = (0, -300, 0)`, 9 x 7 m, three pinned cards each under
  its own lamp, a `TAKE` rail plate per card that becomes `TAKEN`/`PASSED`, a
  door back to the hub. Built lazily on first entry, same rule as the museum.
  `_input` (not `_unhandled_input`) claims `grab` so E takes the card the player
  is facing before the grabber sees it.

### extraction_zone.gd
- `Area3D`; emits `player_arrived` when a body in group `player` enters.
- `get_total_value()` / `get_loot_count()` iterate overlapping bodies with
  `has_method("get_value")`.

## 8. Level layout (all levels share the interior skeleton)

- CSG-based blockout. Maps 1-5 are 44 x 34 m, x in [-22, 22], z in [-17, 17].
  `level_06` keeps the same interior walls but grows the outer footprint to
  90 x 70 m, x in [-45, 45], z in [-35, 35].
- Walls are CSG boxes; two internal wall rows at z = 7 and z = -3, each split into
  segments with 2 m doorways at x = -13, 0, 13 (the x = 0 gap is 4 m wide).
  North divider at x = 0 with a 4 m doorway at z in [-12, -8].
- **Every level keeps this exact interior skeleton** so `NavRoute` room/doorway
  routing stays valid. Only the outer bounds, dressing, materials, lighting/fog,
  pillars, crates, loot, hide spots, pad and monsters may change.
- `level_01` Storage: warm palette, pad NW (-12, 0, -12), 13 loot, 2 monsters
  (EYES watcher at (0, 2), EARS listener at (10, -10)).
- `level_02` Cold Storage: cold blue palette/fog, pad NE (13, 0, -12), 15 loot
  (statues up to $160), extra NW/NE pillars, monsters GLARE (watcher, -9, 4) and
  WHISPER (listener, 6, -7, hearing 30).
- `level_03` The Vault: dark amber/red palette, pad in the west corner of MID
  (-18, 0, 3), 17 loot (statues up to $180), 4 extra pillars, 3 monsters:
  THE WARDEN (watcher, -9, 4), THE CROOK (watcher, 12, -12),
  THE WHISPER (listener, -10, 10, hearing 32).
- `level_04` The Boiler Room: rust/steel palette, long wall pipes and boiler
  tanks, pad in MID (-8, 0, 3.5), 19 loot (statues up to $170), 3 monsters:
  PIPEWORK (watcher, -9, -1), THE STOKER (watcher, 12, -12),
  CLANK (listener, -10, -10, hearing 30).
- `level_05` The Toy Attic: violet dusk palette, floor toy blocks and fairy
  lights, pad in the NW corner (-16, 0, -13), 21 loot (statues up to $180),
  4 monsters: THE CHOIR (watcher, 7, 4), MR. GRIN (watcher, -9, -8),
  THE NANNY (watcher, 12, -13), TINY TIM (listener, -12, 10, hearing 30).
- `level_06` The Pyramid: the huge 90 x 70 m map (6,300 m²), warm sandstone
  palette/dust fog, stepped pyramid at (32, 0, -24) (9 / 6.5 / 4 m tiers + gold
  cap), gold rim bands, emissive teal glyphs, corner obelisks, braziers,
  sarcophagus. Pad in the far NW (-38, 0, -28), 23 loot incl. 2 Golden Scarabs
  ($200) and 2 heavy team-lift items ($280 Pharaoh's Safe at (-42, -6), $320
  Golden Sarcophagus at (38, -12)), 6 hide spots spread across the corners,
  5 `look = 1` (EGYPTIAN) monsters: THE PHARAOH (watcher 30, 26),
  THE MUMMY (watcher -36, 12), SPHINX (watcher 32, -8), TOMB KING
  (watcher -20, -30), THE WHISPER (listener 6, -6, hearing 34). All monsters use
  `roam_whole_map = true`. Extra outer pillars, crates and four far lamps keep
  the ring navigable and lit.
- **Dressing layer:** every level has a `Dressing` node (`level_dressing.gd`).
  `_build_extra_details()` adds wall conduits, corner pipes, hazard paint at the
  seven `DOORWAYS`, pallets, buckets, a wall clock and a fire point, plus four
  low wall lamps. Seven ceiling lamps, the two centre ones cast shadows only (a
  cost choice on `gl_compatibility`).
  with a `look` enum, palette exports and `room_size` (default 44 x 34; pyramid
  90 x 70). It adds the ceiling + beams, checker floor tiles, wall
  skirting/rail, hanging lamp fixtures, wall crates/barrels, theme props
  (rugs / ice / gold / pipes+tanks / toy blocks+fairy lights / Egyptian sand,
  obelisks, glyph friezes, braziers, sarcophagus) and a glowing beacon + corner
  posts + ring over the extraction pad. It never moves walls or doorways, so
  `NavRoute` stays valid.
- Keep the south spawn area open; keep the map walkable end-to-end in under 90 s;
  keep doorways >= 2 m wide for bots and loot.
- Adding a level = new scene + append preload to `LEVEL_SCENES` (the saved
  `level_index` is clamped to `LEVEL_SCENES.size() - 1`).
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
| Break impact speed | 4.5 m/s (Safe/Sarcophagus 8, Scarab 7.5) |
| Loot value / mass | 20/2, 50/6, 120/12, scarab 200/8 |
| Heavy Safe / Sarcophagus | $280/34 kg, $320/32 kg, 2 carriers |
| Heavy speed mult (solo / team) | 0.62 / 0.82 |
| Buddy heavy-assist radius | 18 m |
| Cart mass / tow speed mult | 30 kg / 0.85 |
| Cart tow distance / force / speed cap | 2.7 m / 6000 / 6 m/s |
| Cart trail sample / collision / visual footprint | 0.3 m / 1.0 x 2.0 m / 1.3 x 2.1 m |
| Cart stuck detect / lane shift / escape warp | 0.15 m/s x 0.55 s / ±1.2 m / 3 s |
| Cart auto-unload radius / cooldown | 3.2 m / 0.8 s |
| Cart upgrade wheels / cage / lamp | +8% force, +3% speed per lvl (max 5) / 1 / 1 |
| Buddy fear radius / flee / cooldown | 9 m / 2 s at 1.15x / 12 s |
| Buddy distract reach / noise radius | 26 m / 30 m |
| Collector scan / steal cooldown / reach | 1.2 s / 4 s / 24 m; nest 3 m, pad ring 5 m |
| Mimic value / bite delay / bite damage | 60 / 1.2 s / 10 HP |
| Daily modifier | date-seeded: fog sight 0.92, rush first 20 s + gap x0.68, blackout ambient -0.5, jumpy sight 1.25 |
| Quota start / growth | 100 / x1.3 |
| Run timer (per map) | Storage/Cold 480 s, Vault/Boiler 540 s, Attic 600 s, Pyramid 900 s |
| Player HP | 100 |
| Monster chase / wander speed | 2.5 / 1.2 m/s (scene overrides: EYES 3.4, EARS 2.1) |
| Monster chase range / touch / stun | 12 m / 25 dmg / 4 s |
| EYES sight | 14 m |
| EARS sight / hearing | 6 m / 28 m |
| Monster dance / trip chance | 0.25 / 0.35 |
| Crouch drop / speed / step spacing | 0.55 m / x0.5 / x1.7 |
| Crouched monster sight multiplier | x0.55 |
| Monster wave first release / interval | 45 s / 65-95 s |
| Monster wave initial active / pair chance | 1 / 30% (always 2 once 3 loose) |
| Wave spawn min distance from player | 26 m |
| Hide crouch | 0.85 m |
| Talk noise radius / cooldown | 26 m / 2.5 s |
| Death debris bolts | 6 |
| Buddy follow / move / carry speed | 3.0 m / 4.2 / 3.0 (mass-scaled) |
| Buddy / monster turn speed | 8 / 7 (smooth facing, stops spinning in place) |
| Buddy search radius / max route distance | 22 m / 30 m |
| Levels / loot / monsters | 6 / 13-15-17-19-21-23 / 2-2-3-3-4-5 |
| Monster roam hop min / max | 6 / 30 m |
| Monster idle look-around | 0.4-1.4 s, +-1.4 rad/s |
| Monster wander speed jitter | 0.85-1.5x (clamped 0.8-2.6 m/s) |
| Upgrade max level / cost growth | 5 / x1.6 (cage 1, lamp 1) |
| Upgrade bases | speed 100, vitality 120, grip 150, buddy 80, cart 120, cage 160, lamp 90 |
| Upgrade effects | +8% speed, +20 HP, +10% grip force, +8% buddy speed, +8% cart force / +3% cart speed; cage/lamp are one-off unlocks |
| Navmesh cell / agent radius / height | 0.25 / 0.6 / 2.0 m |
| Music loop / note gap | 8 s drone / 1.8-3.8 s |
| Default music / sfx volume | 0.7 / 0.85 |
| Footstep distance | 2.2 m |
| Character look | procedural primitives only; roughness 0.85-1.0; ~18-22 meshes each |
| Difficulty time mult | Relaxed 1.30, Standard 1.00, Challenging 0.85 |
| Difficulty quota mult | Relaxed 0.80, Standard 1.00, Challenging 1.18 |
| Difficulty sight / damage | 0.80x/0.70x, 1.00x/1.00x, 1.15x/1.20x |
| Adaptive help step / max | +5% time, -3% quota per step, 2 steps, from 2 fails |
| Endless unlock | first clear of Night 8 (`Endless.unlock()`), derived from `harvest_crown` on an old save |
| Endless grid | 3x3 at cycle 1, 4x3 from cycle 3, 4x4 from cycle 6; rooms 16 x 14 m, doorways 2.8 m |
| Endless quota | 42% of the floor's own value at cycle 1, +2 points per cycle, capped at 62% |
| Endless clock | 430 s at cycle 1, -12 s per cycle, floor 300 s |
| Endless monsters | 2 + 1 per two cycles, cap 8; sight x1.0 -> x1.6, speed x1.0 -> x1.35, wave gap x0.95 per cycle (floor x0.55) |
| Endless loot | worth x1.0 + 0.15 per cycle; heavy pieces only from cycle 4 |
| Endless record | `[endless]` `version`, `unlocked`, `best_cycle`, `best_earned`, `runs`, `last_cycle`, `last_earned`, `migrated` |
| Save schema version / backup | 3 / `user://save.cfg.bak` |
| Tutorial steps / timeout | 3 / 75 s |
| UI scale range | 0.8-1.15 |

## 9.5 Night ladder (2026-12-18)

- Seven nights, one rule each, all data-driven in `Levels.DEFS`: Warm-Up (lighter
  quota), Brittle Cold (fragile loot, +10% pay), Silent Alarm (deliveries ring
  the pad), Steam Vents (40 s noise pulses), Wind-Up Toys (faster monsters,
  +15% pay), The Pharaoh's Patience (early waves, +10% pay), Deep Water (long
  carry to a far-corner pad, fragile loot, +25% pay).
- Night 7 is a new scene, `scenes/level/level_07.tscn` ("The Flooded Archive"):
  the shared skeleton, but a teal/underwater palette, its own fog, the pad in
  the SE corner, loot re-arranged to the west/north, two new pillars splitting
  the middle walkway into a fast and a safe lane, its own three-monster crew
  (THE DROWNED, SILT, THE DRIP) and moved hide spots. It was generated once by
  `tools/make_level_07.gd` from level_03 and is a normal level scene now.
- Levels are appended, never reordered: `level_index` in old saves keeps
  pointing at the same map.
- Every night has an optional contract worth $60-$200, shown on the HUD chip.
- Inside a run: the house notices at 50% of the quota, the final haul pays +20%
  per delivery from 85%, and deliveries chained within 18 s pay up to +20%.
- Run end shows the bonus breakdown and the next night; clearing night 6 pays a
  $250 ladder bonus and restarts the ladder with the grown quota.
- Verified with `tests/night_smoke.gd` (real main.tscn, real input actions):
  grab -> carry -> deposit, both pressure stages, contract payout, run end and
  the night-2 / night-3 rules. Feel and difficulty balance are NOT playtested by
  a human yet.

## 10. Current status (2026-12-11, milestone 1: difficulty, partial progression, UI pass)

- Milestone 1 built (2026-12-11):
  - Run flow hardened: idempotent `_end_run`, museum registration for every
    item that genuinely reached the pad on both success and failure, rewards
    only on success, `[stats]` streaks, save version + clamping + `.bak` copy.
  - Difficulty: `difficulty.gd` (Relaxed/Standard/Challenging) with bounded
    next-run assist from failure streaks, selectable from Main Menu, Map
    Select and Settings; shown on the HUD and the run end screen.
  - Buddies: both in every run, `status_text()` for the HUD, one claim per
    item, `release_all()` on run end and `_exit_tree()` clearing stale claims.
  - UI: difficulty selectors, buddy panel, delivery popup, richer run-end
    summary with retained-progress note, honest shop effects, grouped museum,
    grouped settings with accessibility options, first-run tutorial, scrollable
    map picker, 720p layout checks.
  - Automated checks (temporary `tools/` harnesses, deleted after the run):
    progression/save/difficulty/buddy 44/44 pass, six-map content + navmesh +
    wave soak pass, UI layout 38/38 pass at 1280x720, import clean, 20 s and
    60 s headless runs clean (only the known exit-time ObjectDB leak warning).
  - Still needs human playtesting: difficulty feel, tutorial pacing, shop text
    readability, museum grouping, UI scale at 1.15, and audio/visual judgement.

- Energy / Hub / Buddy chat (2026-12-11, same session, built on top of M1):
  - Player energy: `player.energy` 100 max, sprint drains 12/s, regen 4/s (no
    sprint), `add_energy`/`energy_ratio`/`heal`, `energy_changed` signal -> HUD
    bar. Energy is per-run (never saved); death refills it on respawn.
  - `buddy.gd`: each buddy has its own `energy` (100), `energy_gift` 25,
    `energy_gift_cost` 30, regen 5/s, `gift_cooldown` 14 s, `gift_range` 4.5 m,
    `is_busy()` (walking to fetch, carrying light loot and staying put are fine;
    team lifts, distracting and fleeing are not),
    `can_give_energy(target)` and `give_energy(target)` which spawns a travelling
    energy arc (tween runs while paused) and calls `add_energy` on arrival.
    HUD shows each buddy's charge inside the buddy panel.
  - `supplies.gd` (class `Supplies`): medkit $60 / battery $80 / patch $120 /
    sparkplug $100 / boost $140, each with `max_stack`, `effect_text()` and
    `station`; `[items]` section in the save (clamped on load). Med kit and
    battery are consumed with R during a run; patch/boost/sparkplug are spent
    when the next run starts (`_apply_supplies`).
  - `hub.tscn` + `hub.gd`: between-run prep hub reachable from the results
    screen (Prep Hub) and the main menu. Shows map/difficulty/wallet/HP/energy/
    quota, station-grouped item cards (price, description, effect, owned count,
    Buy), Bolt/Rusty status with energy percent and a Talk button, and
    Start Next Run / Maps / Upgrades / Settings / Back.
  - Hub wiring in `game_manager.gd`: `_open_hub(source)` pauses the tree and
    hides the HUD; Shop/Maps/Settings remember `hub` as their back target;
    buying validates price + stack, saves immediately and refreshes the cards;
    Start reloads the scene with `Settings.start_in_menu = false`; Back returns
    to the results screen (or the main menu when opened from there).
  - Buddy chat: `chat_box.tscn` (rich log, input, Send, Mic, Close) plus
    `buddy_dialogue.gd`, which parses typed text into the existing command
    intents (follow/stay/fetch/distract/energy/regroup/hello/joke/thanks) and
    an optional buddy name. `game_manager._on_chat_command` runs the same buddy
    commands as Z/X/C/V/H, answers with a context-aware line (busy, too far, low
    charge, cooldown, energy full) and shows it as a subtitle during a run.
    Opening chat mid-run pauses the tree, so typing is never punished.
  - Voice: `voice.gd` (autoload `Voice`) speaks replies with the OS TTS engine
    (`DisplayServer.tts_*`), volume from Settings, gated by `voice_replies` and
    stopped on close. **There is no local speech recognizer in Godot 4**, so
    push-to-talk (Y) and the chat Mic button honestly fall back to typing and
    say why (`Voice.input_status()`); `set_recognizer(callable)` is the hook for
    a future plugin. Nothing is recorded, stored or uploaded, and the mic only
    exists behind the `voice_input` setting (off by default); `chat_text_only`
    hides the Mic button entirely.
  - Checks (temporary harnesses, deleted after the run): features 53/53
    (energy caps/hand-off/cooldown/distance/busy, consumables, one-run supplies,
    hub buy/stack/no-money/back, chat parse + live commands, voice fallbacks,
    `[items]` save round-trip), regression 42/42 (success/failure progression,
    idempotent end, hub->shop/maps round trips, six maps loot/monster/nav,
    720p layout for hub/chat/results/settings), import clean, 60 s run clean.
  - Not verified by a human yet: TTS audibility/voice choice, hub and chat look,
    energy-arc readability, and any real microphone/ASR path (there is none).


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
- Map + art pass (2026-12-10): `level_04` (The Boiler Room) and `level_05`
  (The Toy Attic) added, so there are 5 maps. A shared `level_dressing.gd` node
  now gives every map a ceiling with beams, checker floor tiles, wall trim,
  lamp fixtures, wall crates/barrels, themed props and a glowing pad beacon.
  `Levels.DEFS` + `MapSelect` (Maps button on the run end) let the player load
  any map; the choice is saved as `level_index`. `ClayKit` characters got more
  parts (eyebrows, claws, teeth, ear fluff, panels, patches). Headless: import
  clean; smoke harness confirmed 5 picker cards, per-map loot/monster counts
  13/15/17/19/21 and 2/2/3/3/4, one pad each and 101-121 dressing parts;
  40 s run clean. Visual look is NOT verified (headless cannot render).
- Pause / audio / navmesh pass (2026-12-10): real Esc pause menu (resume,
  restart, change map, quit, music + sound sliders saved to `[audio]`);
  layered runtime-synthesized SFX (17 sounds, new step/menu/buy/alert) with a
  `SFX` bus; new `Music` autoload with a per-map procedural drone + notes and a
  `Music` bus; monsters now path on a runtime-baked NavigationMesh
  (`nav_baker.gd`, NavigationAgent3D) with direct-steering fallback. Headless:
  import clean; harness confirmed pause/unpause, navmesh polys 226 and a
  25-point path across the map, a monster moving 3.8 m along it, 17 SFX
  streams, music playing, buses Music/SFX; 60 s run clean (3 benign navmesh
  bake precision warnings). Audio quality and menu look are NOT verified by ear
  or eye — that needs a manual playtest.
- Map previews + fullscreen (2026-12-10): `assets/previews/map_1..5.png` are
  in-game 400x225 screenshots; `Levels.DEFS` carries a `preview` path per map and
  `map_select.gd` renders each card as a thumbnail (158x89 frame, 16:9) plus
  name/tagline/loot/monster/difficulty. The game now launches fullscreen:
  `project.godot` sets `window/size/mode=3` and `Settings.fullscreen` defaults to
  true (persisted in `[settings] fullscreen`); the SettingsMenu toggle still
  switches back to windowed. Headless: import clean, 60 s run clean. Thumbnail
  look still needs a manual check.
- Big-map + roaming + pyramid pass (2026-12-10): added `level_06` "The Pyramid"
  (60 x 46 m outer footprint, same interior doorways), a stepped pyramid with
  gold rim bands, emissive teal glyphs and a gold cap, obelisks/braziers/
  sarcophagus dressing (`Look.PYRAMID`, size-parameterized `room_size`), a
  `loot_scarab.tscn` ($200 Golden Scarab), 5 Egyptian-look monsters, sixth
  `Levels.DEFS` card (`map_6.png`), and `pyramid.wav`. Monsters now roam the
  whole map via random navmesh points (6-30 m), with idle look-around, speed
  jitter and bonk re-targeting. Headless: import clean; harness = 5 monsters,
  23 loot, 1 pad, 6 hides, 242 dressing parts, 36-point cross-map nav path, all
  5 monsters moved 7.5-17.5 m in 10 s; 60 s run clean. Roam feel, Egyptian look
  and preview framing still need a manual playtest.
- Heavy loot + cart pass (2026-12-11):
  - `loot.gd` gained `required_carriers` and a `carriers` array with
    `add_carrier`/`remove_carrier`; 2+ carriers get one combined PD force toward
    their averaged anchors. New `loot_safe.tscn` ($280, 34 kg) and
    `loot_sarcophagus.tscn` ($320, 32 kg), both 2-carrier, replace a box and a
    vase in The Pyramid (still 23 loot, $600 heavy).
  - `grabber.gd` solo-drags heavy loot (55% force, speed 0.62, no throw), joins
    team lifts (speed 0.82), and tows carts (`towing_cart`, speed 0.85).
    `player.gd` gained `speed_multiplier`.
  - `buddy.gd` gained ASSIST / ASSIST_CARRY: aborts fetching, walks to the
    player's heavy item, adds itself as the second carrier and follows.
  - Shared `cart.tscn` + `cart.gd` (upright RigidBody mass 30, loot bed, tow
    handle) spawned inside every level at (8, 0.05, 15), group `cart`; cargo on
    the pad counts as delivered.
  - HUD shows heavy carrier counts, "Grab heavy (needs a buddy)", "Tow cart"
    and release prompts.
  - Headless: import clean; harness = 2 heavies worth $600, buddy attach
    (2 carriers, team lift 2.70 m), drop detached both, game_manager cart spawn,
    cart towed 1.44 m at speed 0.85 and reset; 20 s live Pyramid run clean
    (player died/respawned twice). Manual tow/team-lift feel still pending.
- Colossal Pyramid + cart auto-unload (2026-12-11):
  - `level_06` grows from 60 x 46 to **90 x 70 m**: outer floor/walls and both
    internal wall rows extended with the same doorways at x -13 / 0 / 13, so
    `NavRoute` stays valid. Pyramid moved to (32, -24), pad to (-38, -28);
    loot, hides, monsters, extra pillars/crates and four far lamps spread over
    the new ring. `Levels.DEFS` tagline and `Dressing.room_size` (90 x 70)
    updated.
  - `cart.gd` auto-unload: within 3.2 m of the pad it dumps every unclaimed
    loot body resting in the bed onto free pad slots (marks `delivered`), then
    is empty for the next load; 0.8 s cooldown.
  - Headless: import clean; harness = 90 x 70 floor, 23 loot, 5 monsters,
    6 hides, pad (-38, -28), navmesh path spawn -> pad exists, cart dumped a
    box onto the pad ($20, delivered, bed empty); 30 s live Pyramid run clean.
    Big-map feel, preview framing and unload look still need a manual playtest.
- Cart doorway fix (2026-12-11):
  - The cart could not fit the 2 m doorways (1.7 m collision box + straight-line
    tow that cut corners). Body is now 1.3 x 2.1 m (mesh + collision) and towing
    follows the player's breadcrumb trail (`_trail`, 0.3 m samples), so the cart
    lines up with doorways like a trailer. Unload bed bounds ±0.8 x / ±1.15 z.
  - Headless: import clean; harness towed the cart through the 2 m door at
    (-13, z 7) — player walked z 14 -> -0.9, cart ended at (-13.4, 3.2), fully
    past the wall; 20 s live run clean. Tow feel still needs a manual playtest.
- Longer per-map runs (2026-12-11):
  - Run time moved from a flat 360 s to `Levels.DEFS["time"]` per map: 480 s
    Storage/Cold Storage, 540 s Vault/Boiler Room, 600 s Toy Attic, 900 s
    Pyramid. `game_manager._run_time()` feeds `time_left` on load and on map
    change; `map_select` shows the time on each card. Headless: harness showed
    `time_left = 900` and HUD "15:00" on The Pyramid; 20 s live run clean.
- Buddy/monster spin fix (2026-12-11):
  - "The buddy spins in place" was instant `rotation.y` snapping plus random
    left/right stuck sidesteps ping-ponging when blocked by the cart/crates/
    corners. `buddy.gd` now faces from the actual frame displacement
    (`_face_motion`, `turn_speed` 8), sidesteps along the blocking wall's
    tangent toward the goal (`_wall_normal()`), and after 4 failed cycles
    `_recover_nudge()` hops to the closest navmesh point toward the goal.
  - `monster.gd` got the same treatment in chase: smooth `_face_velocity()`
    (`turn_speed` 7) and a tangent sidestep (`_slide_dir()`). Dance and idle
    look-around spins are deliberately unchanged.
  - Headless: import clean; stress harness (cart parked between buddy and
    player) showed 0 spin events, worst 4 frames (~0.07 s), buddy got around
    the cart with min_dist 1.24 m; normal runs kept both buddies delivering.
    20 s and 30 s live runs clean. Spin feel still needs a manual playtest.
- Cart anti-wedge pass (2026-12-11):
  - The trailer trail alone still let cargoed carts grind on the wall face
    beside a 2 m door (the walked line can sit ~0.9 m off the free span). The
    cart now reads contact normals (`contact_monitor` + `max_contacts_reported`),
    detects being wedged (slow + touching a wall), projects the tow force off
    the wall plane, centres itself in the doorway via lateral raycasts
    (`_lane_offset`), and gets a wall-tangent slide push. Tow target also works
    while pushing (cart ahead of the player), speed is capped at 6 m/s, and the
    warp rescue (3 s) needs no touch from the player. Collision box slimmed to
    1.0 x 2.0 m (visuals stay 1.3 x 2.1 m); friction 0.3.
  - Headless: import clean; harness ran six doorway scenarios (straight pull
    with offset, corner approach, push jammed in the door, hugging the jamb,
    45-degree diagonal, and the north wall row): **all six passed with zero
    rescue warps**; 60 s live run clean (only the known benign exit leak).
    Tow feel through doors still needs a manual playtest.
- Monster waves + crouch + realism/UI pass (2026-12-11):
  - Waves: `game_manager` keeps one monster active and parks the rest hidden
    off-map; after 45 s it releases one (sometimes two) every 65-95 s at a
    random navmesh point > 26 m from the player, with an alert sound, subtitle
    and HUD threat counter (`ThreatPanel`).
  - Crouch: Ctrl holds the head 0.55 m lower, walks at 0.5x, spaces and quiets
    footsteps, disables sprint. Monsters raycast at `player.get_sight_point()`
    (head) and see 0.55x as far, so low cover works. `CrouchPanel` shows state.
  - Realism: `level_dressing.gd` now applies procedural noise albedo + normal
    maps (triplanar) to CSG walls/floor and to crates/barrels/floor tiles, sets
    a FILMIC tonemap + minimum ambient on the level `WorldEnvironment`, gives
    hanging lamps real `OmniLight3D`s, and adds posters, sconces, ceiling
    conduits, stocked shelves, look-specific big props (workbench, generator,
    freezers, vault door, toy chests, gold reliefs) and small floor clutter with
    keep-out zones (spawn, pad, doorways). All new props are visual only, so
    NavRoute/cart/loot routing is unchanged.
  - UI: `UITheme` autoload builds one global `Theme` (gold/teal, rounded panels,
    shadows, consistent font sizes) on the window root; menu/HUD/shop/pause/run
    end/map screens pick it up; primary buttons use `AccentButton`.
  - Headless: import clean; 60 s run clean (only the known benign exit leak);
    user save untouched (money 282, quota 1063, level 5). Wave pacing, crouch
    feel, prop look and the theme still need a manual playtest — headless cannot
    judge visuals or feel.
- Brainstorm implementation pass (2026-12-11, buddy orders + collector + mimic
  + museum + cart upgrades + daily modifiers):
  - Buddy orders on Z/X/C/V (fetch / stay / distract / regroup) plus fear:
    a buddy drops cargo and flees 2 s when any monster closes within 9 m
    (12 s cooldown), then returns to what it was told to do. Orders are refused
    while carrying. Mimic bites make carriers notice their slot is gone.
  - THE COLLECTOR (third monster role): released with the first wave, steals
    free loot within 24 m and teleports it to its nest; a Locked Cargo Cage
    protects cart cargo. `lure_to()` lets distract orders drag monsters away.
  - Biting Box mimic: one level box becomes a mimic; carried for 1.2 s it bites
    (10 HP + noise), then tames into sellable loot.
  - Museum: successful runs record delivered items into `[museum]`; Main Menu
    and Run End open the new Museum screen with swatches, counts and totals.
  - Shop now has 7 tracks (Mighty Wheels, Locked Cargo Cage, Cart Headlamp);
    the row list scrolls.
  - Daily modifier from the real date (Clear Night / Fog Rolls In / Rush Hour /
    Power Cut / Jumpy Monsters) adjusting fog, ambient, wave timing and sight,
    named in the run objective.
  - Headless: import clean; smoke probe 24/24 PASS (modifier, mimic swap/bite,
    cart force 8400 + cage protection, fetch/stay/regroup, collector
    spawn/role/target, museum record + card, fear FLEE then recover); 60 s live
    run clean (only the known benign exit leak); save untouched. Order/fear feel
    and all new visuals still need a manual playtest.
- Logic-error pass (2026-12-11, collector/mimic/buddy-order edge cases):
  - The Collector no longer re-steals the pile at its own nest (3 m exclusion),
    keeps a 5 m ring around the pad (the 6 x 6 pad's corners reach 4.24 m), and
    abandons a target as soon as a buddy claims it; `_steal` clears both
    `carrier` and `claimed_by`.
  - Buddy fear ignores the harmless Collector; distract orders skip the
    Collector and dazed monsters; `command_distract` is refused while FLEE.
  - Fetch orders try both buddies by distance until one accepts (announcing
    when both are busy); `_fetch_target` skips heavy/claimed aims and falls back
    to the nearest free light loot; `command_fetch` refuses foreign claims.
  - Headless: import clean; new logic probe 22/22 PASS (nest/pad/claimed steal
    rules, no Collector fear, distract filters, heavy/claimed aim fallback,
    busy-nearest fetch routing, foreign-claim refusal, museum save -> load round
    trip); 30 s live run clean (only the known benign exit leak); user save
    backed up, byte-compared and restored.
- Known limitations / next steps:
  - Audio is original CC0 WAV; optional future pass is recorded/licensed music.
  - Monsters use the navmesh; buddies prefer the navmesh and fall back to
    `NavRoute` until baking finishes. Unify the fallback later.
  - Monster pathing still falls back to direct steering before the navmesh is
    ready and can hug walls in tight rooms.
  - Shop upgrades are deliberately applied on scene reload, not live.
  - No touch controls yet (M4).
  - Export templates not installed; web/Windows exports not done (M5/M6).
  - `loot.gd` carrier/claimed_by are loosely typed; keep it consistent if you
    refactor. Heavy loot adds a `carriers` array on top; keep `carrier`
    (primary) in sync via `add_carrier`/`remove_carrier`.
  - The cart is not on the navmesh (RigidBody), so buddies/monsters walk around
    it only via collision sidestep, not path planning.
  - UI scale is capped at 1.15 because the main menu needs ~600 px at 1.0; a
    true large-text mode needs scrollable menu panels.
  - Difficulty scales only the current run's quota target; stored quota growth
    stays x1.3 so the long-term economy does not drift between modes.
  - Adaptive help only eases; a win-streak ramp is future work.

## 11. Milestones (see plan.md for acceptance details)

| # | Milestone | Status |
|---|---|---|
| M0 | Plan | done |
| M1 | Scaffold + playable slice | scaffold done, playtest pending |
| M2 | Comedy pass (SFX, ragdoll, 5+ monster jokes, hide/talk) | built, playtest pending |
| M3 | Content + progression (6 levels, shop, 2 monster types) | built, playtest pending |
| M4 | Polish + mobile | mobile M0/M1 done (APK builds); M2+ pending |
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
13. Never build an endless floor (or anything else heavy) in `_ready`. The
    generated level is created in `_spawn_endless_level()` and nowhere else; a
    scene-load build is what broke `tests/monster_tension_probe.gd` before.

## 13. Troubleshooting

- `Parse Error: Could not find type "NavRoute"` -> the script is in
  `scripts/nav_route.gd` with `class_name NavRoute`; re-import the project
  (`--headless --import`) so the class cache refreshes.
- Bots/stuck on walls -> check `NavRoute.DOORS` and `room_of()` against the level
  wall positions; doorways must be where the actual gaps are.
- Loot not delivered -> confirm the pad Area3D is in group `extraction`, mask
  includes loot (4), and `buddy.gd` reached CARRY state (claimed loot, no
  collision with player).
- Heavy loot will not lift -> it needs `required_carriers = 2`: hold it as the
  player, then wait for a nearby buddy (ASSIST within 18 m) to grab the other
  side. Solo carry is intentionally slow and cannot throw.
- Cart does nothing on E -> the cart must be a RigidBody in group `cart` with
  `cart.gd` (`start_tow`), and the player's `GrabRay` mask must include world
  layer 1. The grabber tows it; the cart is not in the `loot` group.
- Cart cargo does not count -> the cart itself is not loot. The cart must reach
  the pad (within `unload_radius`) so `_unload_cargo()` moves the bed loot onto
  the pad and marks it `delivered`; then the pad `Area3D` counts it. Bed bounds
  are ±0.8 x / ±1.15 z / y 0.2-1.9, and loot already carried is skipped. The
  player must still reach the pad for the run-end trigger.
- Cart wedges in a doorway -> the collision box must stay 1.0 x 2.0 m (the tight
  doorways are 2 m), `contact_monitor`/`max_contacts_reported` must stay on
  (`_integrate_forces` reads the wall normal from them), and towing must use the
  `_trail`/lane logic. If it still catches, check that the level walls really
  leave a 2 m gap and that no static prop (crate, hide spot) pokes into it;
  the lane raycasts only see collision layer 1.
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
- Buddy orders do nothing -> `project.godot` must have `buddy_fetch/stay/
  distract/regroup` actions; `game_manager._handle_buddy_orders` calls the
  nearest buddy that can accept. Fetch is refused while carrying/team-lifting;
  distract is also refused while fleeing.
- Collector never steals -> it ignores claimed/delivered loot, anything within
  5 m of the pad and anything within 3 m of its own nest; check the loot is
  free and the cart cage is not active.
- Buddy order silently does nothing -> fetch ignores heavy (`required_carriers
  > 1`) and claimed items and falls back to the nearest free light loot; if
  both buddies are carrying, the HUD says so.
- Buried loot near the pad is safe from the Collector -> the 5 m pad ring is
  intentional (the 6 x 6 pad's corners reach 4.24 m).
- Mimic never bites -> it only bites a carrier in group `player`; a buddy
  carrying it does not trigger the bite (by design). Check `bite_delay`.
- Museum empty after a win -> `_record_museum()` reads `zone` overlaps at run
  end; loot must actually be on the pad. The screen reads the saved
  `[museum]` dictionary, which is only written on success.
- Cart upgrades missing -> `game_manager._spawn_level` calls
  `cart.apply_upgrades(...)` from `[upgrades] cart/cage/lamp`; the shop must
  have purchased them, and they apply on the next run load.


## 14. The cast (2026-12-19): eight roles, eight different senses

Every monster answers a different player habit. That is the design rule: if two
roles can be beaten by the same reflex, one of them is decoration.

| Role | Senses | Tell | Counter |
|---|---|---|---|
| WATCHER | sight, LOS ray at the head | spots you with a growl, arms reach | break LOS, crouch behind cover, hide |
| LISTENER | sound only, blind (`sight_range = 0`) | dry clicks, ears swing, head turns | stand still: it only swings at a noise heard in the last `strike_window` |
| COLLECTOR | none, scans free loot | sack, gold strap | cage the cart, keep it in your hands |
| STALKER | carried value and carried mass | sniff glow, eyes light, a wind-up | drop it, bank it, or carry cheap |
| PATROLLER | sight on a fixed lamp circuit | a lamp sweeping the tight lane | time the route |
| BRUTE | sound above `charge_min_loudness`, blind | chest ember builds, paws the floor, snort | throw a box elsewhere, or step out of the lane: the lunge cannot correct, and a wall costs it the turn |
| SWARM | short sight, shared alarm within `pack_alarm_range` | many feet, chittering | break the sightline, hide, funnel it through a door |
| MIMIC | none until you are close | a crew droid that never moves and calls in a crew voice | order a regroup: real buddies move, this one does not, and it is not on the crew panel |

- **`scripts/night_cast.gd` is the ladder.** `DEFS[night]` is the cast, in order:
  the first entries fill the level's own bodies at their authored spawn points,
  and any entry past the level's count is spawned from `monster.tscn` at run
  start. `cast_for_depth()` does the same for endless floors, `summary(night)`
  prints the row for docs and probes.
- `game_manager._assign_monster_roles()` applies the cast and
  `_dress_monster()` sets role, name, colour, look and connects `tell`.
  `_prepare_monster_waves()` opens with `NightCast.initial_active(night)` bodies
  instead of a flat 1. A role change can rebuild the silhouette
  (`monster._rebuild_look()`); that happens once per run, never at scene load.
- **Footstep noise exists now** (`player._on_step_noise`, fed by the new
  `Footsteps.stepped` signal): sprint 24, walk 15, crouch 6, +4 while carrying.
  Before this the player emitted no step noise at all, so "be quiet" only ever
  meant "do not talk".
- **Monsters do not talk.** Name tags, the 96 pt emote bubbles ("hmph",
  "NOM NOM", "LA LA LA"), the dance and the random trip are gone. A tell is
  sound, light and pose: `monster.tell(monster, kind)` feeds the HUD and the
  crew. `_emote()` is kept only as a hook that records `last_tell`.
- **Signatures** live in `MonsterVoice.PROFILES`, one per role, on the `Monster`
  bus: listener clicks, brute stomps/snort/charge, swarm skitter/chitter, mimic
  servo whine and borrowed voice. The WAVs come from `tools/make_audio.py`
  (`listener_click`, `brute_stomp`, `brute_snort`, `brute_charge`,
  `swarm_skitter`, `swarm_chitter`, `mimic_hum`, `mimic_call`).
- **The crew reacts**: buddies fear the brute and the swarm, deliberately ignore
  the unrevealed mimic (they walk past it), and say "that one hasn't moved once"
  when they are near it. Distracting a brute throws a 30 m shout, which baits a
  charge away from the player.
- `tests/monster_tension_probe.gd` part 2 spawns each new role into the real
  level and measures it; the numbers it prints (standing still vs walking for the
  listener, quiet vs loud for the brute, the pack alarm, the regroup order for the
  mimic) are the evidence that the senses actually differ.

## 15. Repo refresh and Windows release (2026-12-19)

- App icon: `icon.png` (512), `assets/branding/FreeBun_icon_1024.png`, and
  `assets/branding/freebun.ico` (16-256). The Windows preset embeds the ico
  (`application/icon="res://assets/branding/freebun.ico"`,
  `application/modify_resources=true`, `export_path="build/windows/FreeBun.exe"`).
- All three export presets exclude `tmp/*,build/*,*.patch,feature_profiles/*`;
  keep scratch harnesses out of the pck. `build/` stays gitignored.
- Windows release: `--export-release "Windows Desktop" "build/windows/FreeBun.exe"`,
  then zip `FreeBun/FreeBun.exe` + `FreeBun/README.txt` as
  `FreeBun-windows-x64.zip` and attach it to the GitHub Release. README links to
  `releases/latest/download/FreeBun-windows-x64.zip`.
- Screenshots: `assets/screenshots/{menu,storage,storage_pad,pyramid,archive,greenhouse}.jpg`
  (1280x720). Previews: `assets/previews/map_1..8.png` (400x225, pad views).
  Capture harnesses (`tests/look_shots.gd`, `horror_shot.gd`, `cast_shots.gd`)
  must force a windowed 1280x720 display; headless cannot render.
- Final check chain: import clean, `monster_tension_probe` and `guide_probe`
  RESULT OK, 2400-frame headless run clean, exported `FreeBun.exe` boots
  headless clean. Human playtest of the new look/audio/feel is still pending.

## 16. Night events (2026-12-19)

- `scripts/night_events.gd` owns the row pool and the seeded draw from
  (night, attempt, day); `scripts/night_event_runner.gd` owns what the drawn row
  does in the room. `game_manager._draw_night_event()` runs once right after
  `_forge_loot`; the same draw feeds `main_menu.open` (`_menu_info`),
  `hud.show_night_event`, and the night chip.
- Rows: Quiet Night, The Lights Go, The Pad Shuts, The Crew Breaks, The House
  Echoes, The Hall Folds, One Of Them Gets Up, The Clock Runs, Harvest Moon.
  `compatible()` filters rows a night cannot carry; night 1 is always quiet.
  `FB_NIGHT_EVENT=<id>` and `FB_NIGHT_EVENT_SEED=<n>` are test-only hooks.
- Evidence: `tests/night_event_probe.tscn` (RESULT OK) and
  `tests/night_event_shots.tscn` (windowed frames). The probe's default
  screenshot folder is `user://night_event_shots`.
- Release: `FreeBun-windows-x64.zip` on the latest GitHub Release carries the
  exported `FreeBun.exe` with the new icon and night events.

## 17. Crew round (2026-12-20)

- `scripts/buddy.gd` now gets a buddy off props/furniture onto the navmesh
  (`_off_ground`/`_step_onto_ground`, height-aware nudge), hands back a job
  after 12 s without progress (`_fail_job`), records panic time (`away_total`),
  gives a 6 s second wind (`wind_left`) on return, scales panic length by
  `Crew.panic_scale(level)`, and exposes `status_key()`/`status_detail()`/
  `status_meters()`/`job_progress()` for the HUD.
- `scripts/crew.gd` adds `TIER_WORDS`, `PANIC_RESIST_PER_LEVEL` (0.06),
  `panic_scale()` and `tier_word()`.
- `scripts/hud.gd` replaces the two XP bars with full crew rows (`_crew_rows`,
  drawn `CrewPip`, `CREW_SHAPES`/`CREW_TONES`, `set_crew_row()`,
  `set_crew_count()`, `_tick_crew_rows()`); `set_buddy_status()` stays as a
  compatibility wrapper. `game_manager._update_buddy_hud()` feeds each row and
  pushes the `CrewCap` on-floor count (`CREW · N/2` / `ON THE FLOOR`).
- Evidence: `tests/buddy_probe.tscn` (64 PASS, 0 FAIL) and
  `tests/crew_shots.tscn` (windowed frames, headless runs to SHOTS DONE). Both
  default screenshot output to `user://crew_shots`; `FB_SHOTS` overrides it.
  `_loose_box()` in `buddy_probe` skips boxes already claimed by the other buddy.
- Known pre-existing: `route_probe` fails "statue is being carried" and "the
  carry takes no damage in the doorway" on clean `4f6d48b` too.
- Release: `FreeBun-windows-x64.zip` + `FreeBun-linux-x64.zip` on GitHub
  Release v0.4.0; the Linux zip carries `freebun.x86_64` (embedded pck) and its
  own README.txt. Windows zip carries `FreeBun.exe` + `README.txt` with the
  bunny icon.

## 18. Feel round (2026-12-20)

- `scripts/light_gauge.gd` samples the level's lights + ambient at the player.
  `hud.gd` binds the level/player (`bind_level`), fades panels to 7% in the dark
  (`dark_fade`, `_hud_alpha`, `nudge_attention`), keeps subtitles at 70%, and
  brings the HUD back on damage, delivery, last minute, pad shutting, monster
  pressing (`MONSTER_NEAR` 9 m / hunting 30 m) or any key press. Hysteresis
  DARK_AT 0.30 / LIT_AT 0.55.
- Buddies: muted blue/rust body colours, dark eyes with a light-gated glint
  (`ClayKit._buddy_mood`, `_mood_eye`; `buddy._update_glint`), body/head tilt.
- `scripts/room_tone.gd` (owned by `AudioDirector`, Ambient bus) gives each
  place a hum/air/water/one-shot profile; `Footsteps.floor_set` swaps floor
  sample sets. New WAVs come from `tools/make_audio.py`: `tone_hum`, `tone_air`,
  `tone_water`, `presence`, `creak_1..3`, `metal_settle_1..2`, `drip_1..2`,
  `step_{metal,water,wood,stone}_1..3`.
- `MonsterVoice` approach layer: low swell per role, 46 m reach, plays while
  the monster is active and stops when parked.
- Opening story: superseded by the film in section 19. The six cards are gone.
- Evidence: `tests/feel_probe.tscn` (RESULT OK, 0 failures) and
  `tests/feel_shots.tscn` (5 frames; default `user://feel_shots`,
  `FB_SHOTS` overrides). `feel_probe` + full sweep green except the two
  pre-existing `route_probe` failures; `endless_probe` headless pixel-helper
  script errors are also pre-existing on clean HEAD (`get_image()` null in
  dummy renderer). 2400-frame live run clean.
- Release: Windows exe rebuilt and `FreeBun-windows-x64.zip` published on
  v0.5.0 with the Linux build carried over.

## 19. Intro round (2026-12-21)

- **The opening is a film, played once.** `assets/video/opening.ogv` (1280x720,
  30 fps, 32 s, Ogg Theora + Vorbis) is the story. `scenes/ui/opening_video.tscn`
  + `scripts/opening_video.gd` play it full screen on the first launch of a
  profile, and Enter, Space, Esc or a click ends it early. Every one of them
  ends in the same place: the title menu. No run is started, and nothing in the
  game leads back into the film (the help sheet's "Watch the Opening Again" is
  gone).
- **`[intro] video` decides whether it plays**, through `OnboardingState`
  (`video_seen`, `mark_video_seen`). It is its own key, so a save that watched
  the old six cards still sees the film once; `[intro] seen` is kept written for
  old saves. The six cards (`opening_story.gd`/`.tscn`) are deleted.
- **The film is generated, not a mystery binary.** `tests/opening_film.gd`
  renders it from the game's own level, lights and cast, one JPEG per frame at a
  fixed 30 fps with the tree paused, so the same tree renders the same film:
  `FB_SCOUT=1` for framing frames, `FB_START`/`FB_LIMIT` for a frame range,
  `FB_JPEG=1` for the JPEG sequence. The six shots are the doorway in, the green
  scale with two pieces on it, Bolt and Rusty under the lamp, a monster crossing
  a lit room, a lamp dying, and the museum hall. The score is the game's own
  `music/cold.wav` and `ambient/drone.wav` with one `growl_1` under the monster
  shot, mixed in ffmpeg. Frames are encoded with a shadow lift
  (`curves=all='0/0 0.18/0.30 0.4/0.55 0.7/0.82 1/1'`) so the film reads on a
  bright monitor: mean luma 46/255 over the film, 27-65 per shot.
- **Controls are taught in the first night, on screen.** `scripts/key_prompts.gd`
  (`scenes/ui/key_prompts.tscn`) shows one prompt at a time under the crosshair -
  W A S D until the player walks, MOUSE until they look, E until they pick
  something up, F for the lamp, CTRL to crouch - using the player's own binds.
  A prompt retires the moment its action is done, the strip leaves when the last
  one is, and `[guide] keys` in the save means it never comes back. The seven
  hint cards (`guide_beats.gd`) keep the concepts and no longer repeat the keys.
- Evidence: `tests/onboarding_probe.tscn` (`FB_MODE=video`, `launch2`,
  `migration`, `layout`), `tests/guide_probe.tscn` (the strip and the seven
  beats), `tests/menu_probe.tscn`, `tests/feel_probe.tscn`.

## 20. Night ledger round (2026-12-21)

- `scenes/ui/run_end.tscn` + `scripts/run_end.gd` are the night ledger (one
  sheet, three ruled columns, one filled action); `scripts/result_backdrop.gd`
  and `scripts/result_sheet.gd` draw the wall and paper. The old result fields
  (`title_label`, `kicker`, `note_label`, `_unlock_card`, `_endless_card`,
  `_crew_card`) are gone; probes read `outcome_label`, `sub_label`, `remarks`,
  `col1/col2/col3`, `retry_button` and friends.
- `scripts/build_info.gd` carries dev identity (`0.7.0`, dev commit/key) and
  the About sheet lives at `scenes/ui/about.tscn` + `scripts/about.gd`.
  `tools/build_release.py` stamps identity at export, restores the source
  values, exports Windows + Linux, writes `BUILD.txt`/`README.txt` and zips.
- Probes adjusted for the ledger: `menu_probe` checks `Page/Root` layout and
  resets `Settings.action_modes` before boot; `contract_probe`, `endless_probe`,
  `level_08_probe`, `night_event_probe`, `unlock_probe` and `buddy_probe` scan
  the ledger labels; `result_probe`/`result_shots` close `opening_video` if it
  is up. `level_08_probe` phases 1/2 also close the launch film before the
  menu/card checks.
- Evidence (2026-12-21, intro + ledger merged tree): import clean, 2400-frame
  headless live run clean, `onboarding_probe` (`video`/`launch2`/`migration`/
  `layout`), `guide_probe`, `feel_probe`, `menu_probe`, `result_probe`,
  `buddy_probe`, `contract_probe`, `endless_probe`, `night_event_probe`,
  `unlock_probe`, `level_08_probe` (phases 1 and 2) and the full probe sweep
  pass except the known pre-existing `route_probe` doorway carry-damage
  failure and `endless_probe` headless pixel-helper errors. The first-run hint
  card now sits below the night chip so it keeps clear of the HUD. Human
  look/audio/feel playtest is still pending.
- Release: v0.7.0 Windows and Linux zips built from the committed tree with
  `tools/build_release.py`; local Windows install refreshed at `D:\FreeBun`.
