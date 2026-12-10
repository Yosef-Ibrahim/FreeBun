# FreeBun — Comedy Horror Loot Game (Working Title)

> **Status:** M3 CONTENT + PROGRESSION + MAP/ART PASS — 6 levels with a map picker, upgrade shop, quota curve, dressed rooms, procedural clay-toy characters, whole-map roaming monsters, heavy team-lift loot and a towable cart, plus a colossal 90 × 70 m Egyptian pyramid map; manual playtest pending.
> **Last updated:** 2026-12-11
> **Engine:** Godot 4 (Standard build, **not** .NET) — GDScript only.
> **Platform order:** Windows desktop first → HTML5 (Poki / CrazyGames) → Steam.
> **Read this file fully before touching the project. Update the status/checkboxes when you finish a task.**

---

## 1. One-liner

A cheap, wobbly robot and its dumb-but-loyal AI buddy sneak into abandoned places,
carry fragile valuables to an extraction pad, dodge comedic monsters, and try to
hit a money quota before the time runs out. Physics chaos + jokes first, scares
second.

## 2. Reference and legal boundary

- The loop is **inspired by** R.E.P.O. (physics looting, quota extraction, co-op
  comedy horror). Game mechanics are not copyrightable.
- **Never use:** the name "R.E.P.O.", its logo, robot designs, monster designs,
  sounds, store copy, or any extracted assets.
- Everything shipped must be original or properly licensed. Log every third-party
  asset (name, author, license, URL) in `assets/CREDITS.md`.

## 3. Locked decisions

| Decision | Value |
|---|---|
| Engine | Godot 4.x Standard (GDScript) |
| View | 3D first-person |
| Mode | **Single player + AI buddy**. No networking in MVP. |
| Online | Fully offline: local save only, no server calls |
| Renderer | `gl_compatibility` from day one (best for WebGL2 + mobile web) |
| Physics tick | 60 Hz |
| Art | Low-poly / primitives at first; original assets later |
| Audio | Placeholder beeps in M1, real comedy audio in M2 |
| Naming | Original game name, TBD (not "R.E.P.O. clone" in any store listing) |

## 4. Design pillars

1. **Carry feel** — everything has weight, wobbles, breaks, rolls. This is 60% of the fun.
2. **Joke density** — the buddy comments on everything; monsters are absurd; deaths are funny.
3. **Tension then relief** — monster pressure released through silly physics outcomes.
4. **Adventure** — rooms with secrets, buttons, hiding spots, locked doors.
5. **Light combat** — throw stuff, silly tools (pan, leaf blower, candle gun). Monsters get **stunned/humiliated**, not killed.

## 5. Core loop (target: 5–8 minute sessions)

`Quota shown` → `enter level` → `grab valuables (risk: slow/valuable vs fast/cheap)`
→ `monster appears: hide / stun / run` → `deliver to extraction pad`
→ `earn money, beat quota` → `(M3) buy gear` → `next level, bigger quota`.

## 6. Vertical slice (MVP) — the ONLY thing to build first

In scope:

- [x] `project.godot` with input map, Compatibility renderer, 60 Hz physics
- [x] First-person player: walk, look, sprint, carry (PD force), drop, throw
- [x] Loot: 3 types (box / vase / statue) with base value, mass, break damage, value degradation
- [x] Extraction pad + money HUD + quota + countdown timer
- [x] One monster: idle → chase (LOS) → touch damage → **stun 4s when hit by a fast thrown object**
- [x] Player HP, death → respawn at entrance after 3s (timer keeps running)
- [x] AI buddy: follows player, comments via subtitle lines (no voice yet)
- [x] One blockout level (CSG primitives OK): entrance, 3 rooms, corridor, hiding spots, extraction pad
- [x] Run end screen: earned / quota / pass-fail + retry button
- [x] Local save of total money (`user://save.cfg`)
- [x] (M3) 6 levels with a persistent upgrade shop and level progression

Implementation is complete and passes headless import + runtime checks;
manual playtest is still pending.

Out of scope for the MVP slice (do not build yet; M3 covered shop/levels):

- Multiplayer / networking of any kind
- Steam / Poki / CrazyGames SDK integration
- Bosses and endless modes
- Voice acting, final models, final UI art
- Mobile touch controls (M4)

**Acceptance criteria for the slice:** open in Godot, press F5, and complete one full
run: enter → grab loot → get chased → stun monster with a thrown box → deliver to pad
→ see money added → beat or miss quota → retry with money persisted.
## 7. Architecture

### 7.1 Repo layout

```
FreeBun/
  project.godot
  plan.md
  assets/
    audio/
    models/
    materials/
    CREDITS.md          # every 3rd-party asset: name, author, license, URL
  scenes/
    main.tscn
    player/player.tscn
    level/level_01.tscn
    level/level_02.tscn
    level/    level_03.tscn
    level_04.tscn
    level_05.tscn
    loot/loot_box.tscn
    loot/loot_vase.tscn
    loot/loot_statue.tscn
    monster/monster.tscn
    buddy/buddy.tscn
    hide/hide_spot.tscn
    ui/hud.tscn
    ui/run_end.tscn
    ui/shop.tscn
    ui/map_select.tscn
  scripts/
    game_manager.gd
    levels.gd
    level_dressing.gd
    player.gd
    grabber.gd
    loot.gd
    monster.gd
    buddy.gd
    nav_route.gd
    hide_spot.gd
    noise_bus.gd
    sfx.gd
    hud.gd
    run_end.gd
    shop.gd
    upgrades.gd
    extraction_zone.gd
```

### 7.2 Input map

| Action | Key/Button |
|---|---|
| move_forward / back / left / right | W A S D |
| look | mouse motion |
| sprint | Shift (hold) |
| grab | E or RMB (toggle) |
| tow / release cart | E while aiming at the cart (E or Q to let go) |
| hide / leave crate | E while aiming at a hide spot |
| talk | T |
| throw | LMB (while holding) |
| drop | Q |
| pause | Esc |

### 7.3 Player and grab

- `CharacterBody3D` + `Camera3D` under a `Head` node. Mouse captured on start.
- `HoldPoint` = `Marker3D` 2.2 m in front of camera.
- Grab: `GrabRay` (`RayCast3D` under `Head`, mask = world + loot) picks a
  `RigidBody3D`, then `grabber.gd` applies a **PD force** every physics frame:
  `force = (to_hold * hold_follow - linear_velocity) * hold_damping * mass`,
  clamped to `max_force`. Call `body.add_collision_exception_with(player)` so the
  carried object does not collide with the player.
  *(Godot 4.7 has no `SpringJoint3D`; the force controller replaces it.)*
- Throw: stop applying force, add an impulse along camera forward proportional
  to object mass.
- Drop: stop applying force, no impulse.
- Heavy loot (`required_carriers > 1`): one carrier can only drag it (reduced
  force and speed); a second carrier (a buddy) floats it between both hold
  points. Throwing heavy loot is disabled.
- Cart: aim at it and press E to tow it behind you (speed ×0.85); E/Q releases.
  The cart is a `RigidBody3D` with upright axis locks and a PD tow force that
  follows your walked path (a breadcrumb trail), so it lines up with doorways
  instead of cutting corners. It is narrow enough (1.3 m) to fit the 2 m doors.
  When the cart reaches the extraction pad it automatically dumps its cargo onto
  the pad and is empty again for the next load.
- The lag/wobble is *intentional* — do not "fix" it into a rigid snap.
- Hide: aim at a crate (group `hide_spots`) and press E to teleport inside;
  E/Q leaves. While hidden you cannot move, throw, or grab, and monsters lose
  sight of you (`player.hidden` blocks their vision).
- Talk (T): short beep-chatter plus a `NoiseBus.emit_noise` event (radius
  `talk_noise_radius`, 2.5 s cooldown) — listener monsters investigate.
- Death: ragdoll-ish — 6 metal bolts burst out as physics debris, the camera
  tumbles to the floor, then respawn at the entrance after 3 s (timer keeps going).

### 7.4 Loot (`loot.gd`, base class)

- Fields: `base_value`, `integrity` (0..1), `mass`, `broken`.
- On impact (speed > `break_speed`), reduce integrity. `value = round(base_value * integrity)`.
- If integrity <= 0.15 the object is "broken": value × 0.2, visual tint shift.
- Value is queried at run end; do not pay out mid-run in MVP.
- Multi-carrier loot: `required_carriers` (default 1) and a `carriers` array.
  `add_carrier(node, anchor, follow, damping, max_force)` adds/removes collision
  exceptions; when 2+ carriers hold the same item, `loot.gd` applies one combined
  PD force toward the average of their hold points, plus angular damping.
- Heavy loot currently: `loot_safe.tscn` ($280, 34 kg) and
  `loot_sarcophagus.tscn` ($320, 32 kg), both `required_carriers = 2`.

### 7.5 Monster

- `CharacterBody3D`, two exported roles in `monster.gd`:
  - `WATCHER` (name "EYES"): sight range 14, speed 3.4 — the horror pressure.
  - `LISTENER` (name "EARS"): sight 6, hearing 28, speed 2.1 — reacts to
    `NoiseBus` events (loot impacts, player talking) by investigating the spot
    and sniffing ("SNIFF SNIFF") if it finds nothing.
- Both have floating `display_name` tags and an emote `Label3D` bubble.
- Movement: `NavigationAgent3D` on a runtime-baked navmesh (`nav_baker.gd`), with
  direct steering as a fallback. Monsters roam the **whole map**: they pick random
  navmesh points 6–30 m away (`roam_whole_map`, `roam_min_distance`,
  `roam_max_distance`), stroll at a jittered speed, pause to look around and pick
  a fresh target after wall bonks, so every room gets patrolled instead of a home
  circle. When a chase gets stuck (slides to zero velocity for ~0.8 s) it shouts
  "BONK!" and sidesteps for 0.6 s along the blocking wall's tangent toward the
  player (`_slide_dir()`), unblocking it around crates and pillars without the
  old left/right flip. Facing is smoothed (`turn_speed` 7) so it never snaps
  into a spin; the deliberate dance/idle spins are unchanged.
- `look = EGYPTIAN` monsters keep the watcher/listener rigs but add a tail, toes,
  a gold pharaoh collar, striped nemes lappets, a gold crown with a teal cobra,
  ear cuffs and eyeliner (built by `ClayKit`, same `$Mesh` body root).
- Joke behaviors (M2):
  1. "HONK!" + head wiggle when it first spots you (8 s cooldown).
  2. "NOM NOM" taunt every 5 s while chasing.
  3. "hmph" sulk: turns its back for 1.4 s when it loses you.
  4. "LA LA LA" dance break: spins and bounces on 25% of new wander targets.
  5. Wall bonk: wandering into a wall for 0.9 s dazes it ("??", 1.2 s squash).
  6. Slow loot bumping it can trip it ("OW!", 1.4 s), 4 s cooldown.
  7. Fast thrown loot (>= 6 m/s) stuns it ("BONK!" + boing, 4 s).
- Touch damage: 25 HP with a 1 s cooldown. No death state in MVP; it is
  annoying, not lethal. All sounds are synthesized by `Sfx` (see 7.9).

### 7.6 Buddy (`buddy.gd`)

- There are **two buddies** (Bolt = blue, Rusty = orange), spawned in `main.tscn`.
  Each one independently loots, so the player always has a partner doing real work.
- States: `FOLLOW` → `FETCH` (claims the nearest unclaimed loot within
  `search_radius` of the player, walks to it) → `CARRY` (holds it with the same PD
  force controller as the player, walks to the extraction pad, marks it
  `delivered`).
- Heavy assist: `ASSIST` / `ASSIST_CARRY`. When the player picks up a
  `required_carriers > 1` item, a free buddy (within `assist_radius`, 18 m) drops
  its fetch job and walks to the item; within 1.8 m it adds itself as the second
  carrier and then follows the player while the loot floats between both hold
  points. If the player releases it, the buddy detaches.
- Normal `FETCH` skips heavy items (a single buddy cannot carry them); they are
  only fetched implicitly by assisting the player.
- Claims loot via `loot.claimed_by` so the two buddies never fight over one item;
  the player can still grab unclaimed/free loot.
- Movement uses `NavRoute` gate routing (room graph + doorway waypoints) so bots
  cross walls through actual doorways instead of wedging on them, upgraded to
  the baked navmesh once it is ready. Paths are recomputed when a target changes
  (and every 0.5 s while following).
- Facing is smoothed from the actual frame displacement (`_face_motion`,
  `turn_speed` 8) so a blocked buddy never spins in place. Stuck recovery: under
  0.2 m/s for 0.8 s triggers a 0.65 s sidestep along the blocking wall's tangent;
  after 4 failed cycles `_recover_nudge()` hops to the closest navmesh point
  toward the goal, so the cart/crates/corners cannot wedge a buddy forever.
- Emits `comment(text)` for subtitles (random idle barks + pick-up/delivery lines).
  `hud.gd` shows them in the subtitle panel.
- Weight matters: carry speed drops with loot mass.

### 7.7 Game manager (levels, progression, shop flow)

- `main.tscn` no longer contains a level or monsters. It has `LevelRoot`
  (empty `Node3D`), `Player`, `Buddy`, `Buddy2`, `HUD`, `RunEnd`, `Shop`.
- `game_manager.gd` owns `LEVEL_SCENES` (preloaded `level_01` through `level_06`), `level_index`
  (0-based, saved), `money`, `quota`, `upgrades`, `time_left`, `running`.
- On `_ready`: load save -> instantiate `LEVEL_SCENES[level_index]` under
  `LevelRoot` -> spawn the shared `cart.tscn` inside the level at (8, 0.05, 15)
  -> find the pad via group `extraction` and monsters via group `monster` ->
  inject `player` -> set each buddy's `pad_position` ->
  apply upgrades -> wire HUD/run-end/shop signals.
- Run rules: per-map timer (`Levels.DEFS["time"]`: 8:00 to 15:00). Run ends
  when the player stands on the extraction pad
  (loot delivered there by buddies counts too) or the timer hits 0. Earned = sum
  of `value` of all loot inside the pad's `Area3D`.
- On success: add earned to money, quota ×1.3, advance `level_index`
  (wraps 6 -> 1), save, show run end with a **Shop** button. On fail: same
  level and quota; no shop.
- Shop purchases mutate `upgrades` and save immediately; they are applied when
  the next run scene loads (the shop label says so). "Start Next Run" unpauses
  and reloads the scene; "Back" returns to the run-end panel.
- Save: `ConfigFile` at `user://save.cfg`:
  - section `progress`: `money`, `quota`, `level_index`
  - section `upgrades`: `speed`, `vitality`, `grip`, `buddy` (all 0..5)
  Missing keys default safely, so M1/M2 saves keep working.

### 7.8 Levels (M3)

All levels reuse the **same interior wall/doorway skeleton** so `NavRoute` and
buddy routing stay valid; only dressing, loot, pad, hiding spots and monsters
change. (Outer bounds may grow; the room boundaries/doorways must not move.)
There are **6 maps** and the player can pick any of them from the run-end
**Maps** button (`map_select.tscn`). The picker lists
`Levels.DEFS` (name, tagline, loot, monster count, difficulty, color); choosing
a map writes `level_index`, saves, unpauses and reloads the scene.

- Room graph: SOUTH (z >= 7), MID (-3 <= z < 7), NW (z < -3, x < 0),
  NE (z < -3, x >= 0). Doorways at z = 7 and z = -3 (x = -13, 0, 13), plus the
  north divider at x = 0 (z in [-12, -8]).
- `level_01.tscn` — "The Storage": warm boneyard palette, pad NW (-12, -12),
  13 loot, 2 monsters (EYES watcher, EARS listener), 4 hide spots.
- `level_02.tscn` — "Cold Storage": cold blue lighting/fog, ice-blue crates,
  pad NE (13, -12), 15 loot (two statues upgraded to $140/$160), 2 monsters
  (GLARE watcher, WHISPER listener), extra NE/NW pillars, 4 hide spots.
- `level_03.tscn` — "The Vault": dark amber/red palette, pad in the west corner of
  MID (-18, 3), 17 loot (statues up to $180), **3 monsters** (THE WARDEN + THE CROOK
  watchers, THE WHISPER listener with 32 m hearing), more pillars/crates,
  4 hide spots.
- `level_04.tscn` — "The Boiler Room": rust/steel palette, wall pipes, boiler
  tanks and steam, pad in MID (-8, 3.5), 19 loot, 3 monsters (PIPEWORK and THE
  STOKER watchers, CLANK listener).
- `level_05.tscn` — "The Toy Attic": violet dusk palette, toy blocks and fairy
  lights, pad in the NW corner (-16, -13), 21 loot, **4 monsters** (THE CHOIR,
  MR. GRIN and THE NANNY watchers, TINY TIM listener).
- `level_06.tscn` — "The Pyramid": the huge map (90 × 70 m outer footprint,
  6,300 m², same interior walls/doorways). Sandstone palette, stepped pyramid
  (9 → 6.5 → 4 m tiers + gold capstone) with gold rim bands and glowing teal
  glyphs, obelisks, braziers and a sarcophagus. Pad in the far NW (-38, -28),
  **23 loot** including two $200 Golden Scarabs and **two heavy team-lift items**
  (a $280 Pharaoh's Safe and a $320 Golden Sarcophagus, 2 carriers each), 6 hide
  spots spread over the corners, **5 Egyptian-look monsters** (THE PHARAOH,
  THE MUMMY, SPHINX and TOMB KING watchers, THE WHISPER listener). The outer
  ring is long enough that a full loot run needs the cart and both buddies.
- **Dressing layer** (`level_dressing.gd`): every level has one `Dressing` node
  with a `look` enum, palette exports and `room_size` (default 44 × 34; the
  pyramid uses 90 × 70). It builds the ceiling + beams, checker floor tiles, wall
  skirting/rail, hanging lamp fixtures, wall crates/barrels, theme props
  (rugs / ice / gold / pipes / toy blocks / Egyptian sand, obelisks, glyph
  friezes, braziers, sarcophagus), and a glowing beacon with corner posts and a
  ring over the pad. It never moves walls or doorways.
- Every level scene contains its own monsters (root group `monster`) and its
  `ExtractionPad` (group `extraction`, mask 6). `game_manager` finds both by
  group, so adding a level needs no wiring changes beyond `LEVEL_SCENES`.
- Player/buddy spawn is always the south room at (0, 14) / (3, 13) / (-3, 13.5);
  keep that area open in any new level.
- **If you move walls/doorways in any level, update `NavRoute.DOORS` and
  `room_of()` in the same change** (all levels share the layout).

### 7.9 Audio and noise (`Sfx`, `NoiseBus`)

- `sfx.gd` is the autoload `Sfx`. It synthesizes all sounds at startup into
  `AudioStreamWAV` (16-bit mono, 22 050 Hz) with a tiny waveform builder — no
  audio files, fully original. `Sfx.play(name, pitch, volume_db)` round-robins
  across 8 `AudioStreamPlayer`s.
- Sounds: pickup, deliver, throw, drop, break, hurt, death, honk, boing, trip,
  sulk, dance, talk.
- `noise_bus.gd` is the autoload `NoiseBus`: `emit_noise(position, loudness,
  source)` + signal `noise_made`. Loot impacts and player talking emit noise;
  LISTENER monsters subscribe.

### 7.10 Shop and upgrades (`shop.gd`, `upgrades.gd`)

- `upgrades.gd` is a global class (`Upgrades`) holding the shop catalog in
  `DEFS` and `cost_for(id, level) = round(base_cost * 1.6 ^ level)`.
- Four upgrades, max level 5 each:

| id | Name | Effect per level | Base cost |
|---|---|---|---|
| `speed` | Spring Boots | +8% walk/sprint | $100 |
| `vitality` | Reinforced Plating | +20 max HP | $120 |
| `grip` | Magnetic Claw | +10% grab follow force and max force | $150 |
| `buddy` | Buddies' Union Card | +8% buddy move/carry speed | $80 |

- `shop.tscn` is a hidden `CanvasLayer` (`process_mode = 3`) in `main.tscn`.
  `shop.gd` builds the four rows at runtime from `Upgrades.DEFS`, shows wallet,
  level, cost and disables buttons that are unaffordable/maxed.
- Signals: `purchase_requested(id)`, `start_requested`, `back_requested`;
  `game_manager` owns money/levels and does the actual deduction + save.
- Upgrades are **applied on scene load** (next run), not mid-run.

### 7.11 Character visuals (clay-toy pass)

- All characters are built from low-poly primitives (`SphereMesh`, `CapsuleMesh`,
  `CylinderMesh`, `BoxMesh`) with `StandardMaterial3D` (roughness 0.85–1.0,
  non-metallic). No textures, imported models or third-party assets.
- The part-building code lives in `scripts/clay_kit.gd` (`class_name ClayKit`,
  static builders) so the AI scripts stay small; nodes/scene roots unchanged.
- `buddy.tscn` keeps `Mesh` as a `MeshInstance3D` sphere root; `buddy.gd`
  `_build_look()` delegates to `ClayKit`. `style` export:
  - `BOLT` (0): dusty-blue robot buddy, big friendly eyes, antenna ball, stubby
    arms/legs, belly panel.
  - `RUSTY` (1): orange, wider head, mismatched eyes, crooked antenna, uneven
    arms and feet, lighter clay patches. `main.tscn` sets `style = 1` on Buddy2.
- `monster.tscn` keeps `Mesh` as the body root (`MeshInstance3D` sphere), so the
  existing squash/dance/stun scale, bounce and wobble tweens still deform the
  whole character. `monster.gd` `_build_look()` delegates to `ClayKit` with the
  current `role`:
  - `WATCHER`: brick-red, one huge glossy eye with iris/pupil/catchlight, floppy
    ears, tiny legs and big clay feet.
  - `LISTENER`: purple, oversized floppy ears with pink inner ear, tiny squinty
    eyes, wide silly mouth.
- `body_color` remains the body's albedo source (root `material_override`).
  Child parts derive their clay shades from it. Eyes/pupils/catchlights have
  shadow casting disabled. ~18–22 small meshes per character (web-friendly).
- Emote and name labels were lifted (2.85 / 3.35 m) to clear the taller ears.
- Player is first person; `player.tscn` adds a purely visual
  `Head/Camera3D/Viewmodel` with two low-poly clay fists, sleeve cuffs and short
  forearms at the bottom corners. No collision, no script, `cast_shadow = off`.
  It inherits camera rotation (so it follows look, hide crouch, and death tumble).

### 7.12 Cart (`cart.tscn`, `cart.gd`)

- Shared wooden hand-cart spawned by `game_manager` per level at (8, 0.05, 15)
  (south spawn room), as a child of the level. Group `cart`.
- `RigidBody3D` mass 30, world layer/mask 1, `axis_lock_angular_x/z` so it never
  tips over. Chassis + undercarriage + bed + four low side rails are separate
  collision boxes; a mesh bed with wheels and a pull handle is visual only.
  Body footprint is 1.3 × 2.1 m so the cart fits the 2 m doorways.
- Tow: `start_tow(player)` / `stop_tow()`. While towed, the cart records the
  player's walked path (`_trail`, sampled every 0.3 m) and a PD force pulls it
  to the point 2.7 m back along that path (so it steers through doorways like a
  trailer instead of cutting the corner); a Y torque aligns its yaw. The
  player's `speed_multiplier` becomes 0.85 while towing. LMB does not throw the
  cart; E/Q releases it.
- Loot dropped or thrown into the bed rides with the cart. When the cart reaches
  the extraction pad (within `unload_radius` of the pad center), `_unload_cargo()`
  moves every unclaimed loot body resting in the bed onto free slots on the pad,
  marks it delivered, and the cart is empty again for the next run. The pad then
  counts the loot as usual.
- Wheels spin visually from forward speed. The cart collides with world, player,
  loot, monsters and buddies (it is solid world geometry for gameplay purposes).

## 8. Tuning values (initial, all `@export` — tune freely)

| Param | Value |
|---|---|
| Walk / sprint speed | 5.0 / 7.0 m/s |
| Mouse sensitivity | 0.002 rad/px |
| Hold distance | 2.2 m |
| Hold follow / damping / max force | 12 / 10 / 4000 |
| Throw impulse | 8 × mass |
| Break impact speed | 8 m/s |
| Loot base values | 20 / 50 / 120 / 200 |
| Loot masses | 2 / 6 / 12 / 8 kg |
| Heavy loot (Safe / Sarcophagus) | $280 / 34 kg, $320 / 32 kg, 2 carriers |
| Heavy carry speed (1 carrier / 2 carriers) | ×0.62 / ×0.82 |
| Buddy heavy-assist radius | 18 m |
| Cart mass / tow speed mult | 30 kg / ×0.85 |
| Cart tow distance / force | 2.7 m / 6000 |
| Cart trail sample / body footprint | 0.3 m / 1.3 × 2.1 m |
| Cart auto-unload radius / cooldown | 3.2 m / 0.8 s |
| Quota (run 1) | 100 |
| Quota growth | ×1.3 |
| Run timer (per map) | Storage/Cold 480 s, Vault/Boiler 540 s, Attic 600 s, Pyramid 900 s |
| Player HP | 100 |
| Monster chase range | 12 m |
| Monster stun duration | 4 s |
| Buddy follow distance / speed | 3.0 m / 4.2 m/s |
| Buddy carry speed / force | 3.0 m/s (scaled by mass) / 3000 |
| Buddy loot search radius | 22 m from player |
| Buddy / monster turn speed | 8 / 7 (smooth facing, no spinning in place) |
| EYES (watcher) sight / speed | 14 m / 3.4 m/s |
| EARS (listener) sight / hearing / speed | 6 m / 28 m / 2.1 m/s |
| Monster dance chance / trip chance | 0.25 / 0.35 |
| Hide crouch depth | 0.85 m |
| Talk noise radius / cooldown | 26 m / 2.5 s |
| Death debris bolts | 6 |
| Levels | 6 (player picks any map from the run end) |
| Loot per level | 13 / 15 / 17 / 19 / 21 / 23 |
| Monsters per level | 2 / 2 / 3 / 3 / 4 / 5 |
| Golden Scarab value / mass | $200 / 8 kg |
| Monster roam hop min / max | 6 / 30 m |
| Monster idle look-around | 0.4–1.4 s, ±1.4 rad/s |
| Monster wander speed jitter | 0.85–1.5 × (clamped 0.8–2.6 m/s) |
| Upgrade max level | 5 |
| Upgrade cost growth | ×1.6 per level |
| Upgrade bases | speed $100, vitality $120, grip $150, buddy $80 |

## 9. Milestones

| # | Milestone | Acceptance | Status |
|---|---|---|---|
| M0 | Plan (this file) | plan.md committed/complete | ✅ |
| M1 | Scaffold + playable slice | Section 6 acceptance criteria pass | 🔄 scaffold + polish built, manual playtest pending |
| M2 | Comedy pass | Buddy carries loot ✅, subtitle barks ✅, comedic SFX ✅, ragdoll-ish death ✅, 5+ monster joke behaviors ✅ | 🔄 built, manual playtest pending |
| M3 | Content + progression | 6 levels + map picker ✅, shop/upgrade ✅, quota curve ✅, 2 monster types ✅ | 🔄 built, manual playtest pending |
| M4 | Polish + mobile | Touch controls, settings (audio/sens), stable 30+ fps on mid mobile, tutorial hints | ⬜ |
| M5 | Web publish | Single-threaded web export, portal QA checklist passes, submitted | ⬜ |
| M6 | Steam prep | Windows build, store page, trailer, wishlist page | ⬜ |

## 10. Web export constraints (later, but design for them now)

- Build with **Compatibility renderer** and **single-threaded** web export
  (no SharedArrayBuffer / COOP-COEP requirement).
- Web build budget: keep under ~40 MB total. No huge textures, no heavy audio.
- Poki / CrazyGames require: HTML5 load fast, **playable on mobile**, no forced
  login, no external navigation from the game frame.
- Keep input abstracted enough that touch controls can be added in M4 without
  touching gameplay scripts.

## 11. Publishing and business reality (summary)

- **Poki / CrazyGames**: ad revenue share, ongoing. Requirements above. Submit
  when M4 is done.
- **GameDistribution / GameMonetize**: easier acceptance, lower pay. Backup.
- **itch.io**: demo + feedback, low revenue.
- **Steam**: $100 fee, needs polish + marketing; treat as M6, not step 1.
- Expectation: first game earns little; the real payoff is a shippable portfolio
  piece that makes game #2 viable.

## 12. Rules for any AI agent working on this repo

1. **Read this file first.** Do not silently change decisions in section 3.
   If a decision must change, edit this file in the same change set.
2. **Build only what the current milestone needs.** No multiplayer, no SDKs,
   no shop until their milestone.
3. **Original IP only.** Placeholder grey-box art is fine; copied assets are not.
   Every imported asset goes into `assets/CREDITS.md`.
4. **Keep tuning in `@export` vars**, not magic numbers in code.
5. **GDScript conventions:** typed vars/returns, `snake_case`, signals for
   cross-node communication (no direct sibling lookups when a signal works),
   one class per file, keep files < ~300 lines.
6. **Test before claiming done.** Open the project in Godot 4.x, press F5, and
   walk the acceptance checklist in section 13. If Godot is not installed,
   say so explicitly instead of claiming the game works.
7. **Update this file**: tick checkboxes, bump `Last updated`, add one line to
   the status log below.
8. Never commit secrets or large binaries. Do not initialize git or push unless
   the user asks.

## 13. Manual test checklist (M1)

- [ ] F5 starts the level with mouse captured
- [ ] WASD + mouse move/look correctly; sprint works
- [ ] Grab (E) attaches loot with visible spring wobble; loot collides with world, not player
- [ ] Throw (LMB) launches loot; dropping a fast object from height damages its value
- [ ] HUD shows money, quota, timer, HP, grab prompt
- [ ] Monster patrols, chases on sight, damages on touch with cooldown
- [ ] Thrown fast loot stuns the monster for ~4 s
- [ ] Both buddies follow, pick up loot on their own, and deliver it to the pad
- [ ] Sound effects play for grab/throw/break/damage/delivery/stun (no audio files)
- [ ] Pressing T attracts the EARS monster; loot impacts also attract it
- [ ] Aiming at a hide crate and pressing E hides you; monsters lose sight of you
- [ ] Dying produces debris + camera tumble, then respawns
- [ ] Monsters honk, taunt, sulk, dance, trip, and get stunned (visible emotes + sounds)
- [ ] Standing on the pad ends the run and sums loot inside the pad (including buddy deliveries)
- [ ] Run-end screen shows earned vs quota; retry works; money persists after restart
- [ ] (M3) On success the Shop button appears; buying an upgrade deducts money and survives a restart
- [ ] (M3) Success advances to the next level (Storage -> Cold Storage -> Vault -> Storage); fail retries the same level and quota
- [ ] (M3) Upgrades are visible next run: faster walk/sprint, more HP, stronger hold, faster buddies
- [ ] (M3) Each level loads its own pad position, loot mix and monsters; buddies walk to the correct pad
- [ ] (M3) Level 3 spawns 3 monsters and no script errors appear in the log
- [ ] Bolt/Rusty read as distinct clay toys (blue robot vs. orange goof; Rusty's eyes differ)
- [ ] Watchers have one oversized glossy eye and floppy ears; listeners have giant ears and wide mouths
- [ ] Monster squash/dance/stun still deforms the whole clay body without detaching parts
- [ ] Player clay fists sit in the bottom corners without hiding the crosshair or held loot

## 14. Status log

- 2026-12-10 — plan.md created. No code yet. Godot not installed on the dev machine.
- 2026-12-10 — Godot 4.7.2 (Standard) installed at `D:\Godot` (C: drive is full).
- 2026-12-10 — M1 scaffold implemented: project, player, grabber, loot x3, monster,
  buddy, HUD, run-end screen, level blockout, local save. Headless import and
  15-second runtime runs are clean; extraction/run-end flow verified headless.
  Next: manual playtest, then tune feel (hold force, break threshold, monster speed)
  and start M2 comedy pass.
- 2026-12-10 — Polish round 1: full HUD/run-end UI redesign; two looting buddies
  (Bolt/Rusty) with fetch→carry→deliver AI, loot claiming, NavRoute doorway routing;
  two monsters; map enlarged to 44 × 34 m with 13 loot; run timer 360 s; player
  speed 5/7. Headless 60 s run confirms both buddies pick up and deliver with zero
  errors. Pending: manual playtest of feel/UI.
- 2026-12-10 — M2 comedy pass: procedural SFX synth (`Sfx`, 13 sounds, no audio
  files), ragdoll-ish death (debris + camera tumble), monster joke set (HONK,
  NOM NOM, sulk, dance, wall bonk, trip, stun + stuck-chase BONK sidestep), emote
  bubbles and name tags, WATCHER ("EYES") and LISTENER ("EARS") roles, hide-in-crate
  spots, talk (T) + `NoiseBus` noise events, loot-impact noise. Headless: import
  clean, 60 s run clean, monster reaches and kills the player, death/respawn cycle
  verified. Manual playtest pending.
- 2026-12-10 — M3 content + progression: split levels out of `main.tscn` into
  `LevelRoot`; `level_02` (Cold Storage, pad NE, 15 loot) and `level_03`
  (The Vault, pad MID, 17 loot, 3 monsters) added beside `level_01`; monsters now
  live in level scenes (group `monster`); `game_manager` loads by saved
  `level_index`, finds pad/monsters by group, injects player and buddy pad
  positions, applies upgrades; 4-upgrade shop (`shop.gd` + `upgrades.gd`) with
  run-end Shop button; quota ×1.3 and level advance on success; save extended
  with `level_index` and an `upgrades` section. Headless: import clean, 60 s run
  clean (only the known benign exit leak warning), smoke harness verified
  13/15/17 loot, 2/2/3 monsters, pad injection, price math ($100 then $160),
  4 shop rows, level advance, and stat application (5.8 walk, 120 HP, 4400 force).
  Manual playtest of levels/shop pending.
- 2026-12-10 — Clay-toy visual pass: replaced capsule placeholders with procedural
  primitives for Bolt/Rusty (`style` export, runtime `_build_look`) and both
  monster archetypes (role-driven watcher/listener). Kept `$Mesh` as the animated
  body root, preserved collision/gameplay, eyes cast no shadows. Headless: import
  clean, 60 s run clean; temp harness confirmed 21/22/18/18 parts and bounds.
  Visual feel still needs a manual `Play Game.bat` playtest.
- 2026-12-10 — Player viewmodel: two clay fists with sleeve cuffs and short
  forearms under `Head/Camera3D/Viewmodel` in `player.tscn` (visual only, no
  collision, shadows off). Headless import + 60 s run clean. Bottom-corner
  placement still needs a manual playtest.
- 2026-12-10 — Map + art pass: added `level_04` (The Boiler Room) and
  `level_05` (The Toy Attic), a shared `level_dressing.gd` (ceiling + beams,
  checker floor, wall trim, lamp fixtures, wall crates/barrels, themed props,
  glowing pad beacon), `Levels.DEFS` + `map_select.tscn` map picker with a Maps
  button on the run end (choice saved as `level_index`), and a richer `ClayKit`
  (eyebrows, claws, teeth, ear fluff, panels, patches). Headless: import clean;
  smoke harness = 5 cards, loot 13/15/17/19/21, monsters 2/2/3/3/4, one pad per
  map, 101-121 dressing parts; 40 s run clean. Visuals still need a manual
  playtest.
- 2026-12-10 — Full-game polish pass (MainMenu, Settings, Pause, Audio WAVs,
  Navmesh, Animated Characters):
  - Added `MainMenu` (`main_menu.tscn`) with live 3D level orbit camera, How to
    Play overlay, and pre-run access to **Choose Map**, **Upgrade Shop**, and
    **Settings** before starting the first run.
  - Added `Settings` autoload + `SettingsMenu` (`settings_menu.tscn`) with
    Master/Music/SFX volumes, Mouse Sensitivity, Invert Y, Toggle Sprint, FOV,
    Fullscreen, VSync, Head Bobbing, Screen Shake, Subtitles, Hints, Show FPS,
    Reset Defaults, and 2-click Reset Save Data.
  - Finished `PauseMenu` (`Resume`, `Restart Run`, `Change Map`, `Settings`,
    `Main Menu`, `Quit`, quick volume sliders) and added Esc back-navigation on
    `MapSelect`, `SettingsMenu`, and `Shop`.
  - Replaced runtime-synthesized tone beeps with 6 original seamless-looping
    multi-instrument WAV music tracks (`menu`, `storage`, `cold`, `vault`,
    `boiler`, `attic`) + chase intensity boost and 21 original WAV SFX in
    `assets/audio/` (logged in `assets/CREDITS.md`).
  - Upgraded `nav_baker.gd` to procedural box/cylinder face baking (0 GPU
    readback warnings, aligned 0.25 voxel multiples) and added `NavigationAgent3D`
    to `buddy.tscn` / `buddy.gd` with `NavRoute` fallback.
  - Upgraded `ClayKit` with articulated limbs, heads, antennae, ears, eyelids,
    jaws, and procedural locomotion/carry/chomp/blink animations in `buddy.gd` and
    `monster.gd`; added animated player viewmodel hands, `Flashlight` (`[F]`),
    decorated loot meshes (`Box`/`Vase`/`Statue`), HUD pad compass, damage
    flash, reboot countdown, and safe extraction pad check (`[G]` early extract
    below quota).
  - Headless verification: import clean; automated verification script confirmed
    21 SFX WAVs, menu + map music, MainMenu -> MapSelect/Settings -> Play,
    5-level navmesh baking (247-284 polys, 0 nav warnings), articulated rigs,
    PauseMenu flows, and extraction safety; 10 s live run clean. Manual visual,
    audio, and gameplay feel playtest pending.
- 2026-12-10 — Map previews + fullscreen launch: added five 400x225 in-game
  screenshots in `assets/previews/` (`map_1..map_5.png`), each map definition in
  `Levels.DEFS` now has a `preview` path, and `MapSelect` cards show a 16:9
  thumbnail next to name/tagline/loot/monster/difficulty instead of text-only
  rows. The game now starts fullscreen (`project.godot` `window/size/mode=3`,
  `Settings.fullscreen` default true); the SettingsMenu toggle and saved
  `[settings] fullscreen` key still let the player go windowed. Headless: import
  clean, 60 s run clean. Thumbnail layout still needs an eyeball check.
- 2026-12-10 — Big-map + roaming + pyramid pass:
  - `level_06.tscn` "The Pyramid": 60 × 46 m outer footprint (same interior
    walls/doorways as the other maps), sandstone palette, stepped pyramid with
    gold rim bands, emissive teal glyphs and a gold capstone, corner obelisks,
    braziers, sarcophagus, pad NW (-24, -18), 23 loot (two $200 Golden Scarabs),
    6 hide spots, 5 Egyptian-look monsters.
  - Monsters now roam the whole map via random navmesh points 6–30 m away, with
    idle look-around, jittered stroll speed and re-targeting after bonks.
  - `ClayKit` Egyptian variant (tail, toes, pharaoh collar, nemes lappets,
    crown/cobra, ear cuffs) layered on the existing watcher/listener rigs.
  - `level_dressing.gd` is size-parameterized (`room_size`) so bigger rooms work;
    new `PYRAMID` look (sand drifts, obelisks, glyph friezes, braziers,
    sarcophagus). New `loot_scarab.tscn`; sixth `Levels.DEFS` entry; `pyramid.wav`
    music loop and `map_6.png` preview added.
  - Headless: import clean; smoke harness = 5 monsters, 23 loot, 1 pad, 6 hides,
    242 dressing parts, nav path 36 points across the bigger map, all 5 monsters
    moved 7.5–17.5 m in 10 s (all directions), 60 s run clean. Visuals, preview
    framing and roam feel still need a manual playtest.
- 2026-12-11 — Heavy loot + cart pass:
  - `loot.gd` supports `required_carriers` and a `carriers` array; two carriers
    produce one combined PD force toward their averaged hold points.
  - New `loot_safe.tscn` ($280, 34 kg) and `loot_sarcophagus.tscn` ($320, 32 kg),
    both `required_carriers = 2`, placed in The Pyramid in place of one box and
    one vase (loot count stays 23; heavy total $600).
  - `grabber.gd`: heavy loot can be solo-dragged at reduced force/speed but
    cannot be thrown; `towing_cart` supports the cart; player has
    `speed_multiplier`.
  - `buddy.gd`: new `ASSIST` / `ASSIST_CARRY` states. A free buddy aborts its
    fetch, walks to the player's heavy item, attaches as the second carrier and
    follows; detaches when the player lets go.
  - New shared `cart.tscn` + `cart.gd`: upright `RigidBody3D` hand-cart with a
    loot bed, towed by E at 0.85x player speed; it auto-dumps cargo on the pad.
  - HUD prompts/labels show heavy carrier counts, aim-at-cart tow, and release.
  - Headless: import clean; harness verified 23 loot / 2 heavies ($600), buddy
    attach (state 4, 2 carriers), team lift moved 2.70 m, drop detached both,
    cart spawn in game_manager (group `cart`, y ≈ 0), cart towed 1.44 m behind
    the player with speed 0.85 and reset to 1.0 on release; 20 s live run on The
    Pyramid clean (player died/respawned twice, cart stable). Manual feel of the
    team lift and tow still needs a playtest.
- 2026-12-11 — Colossal Pyramid + cart auto-unload:
  - `level_06.tscn` enlarged from 60 × 46 to **90 × 70 m** (x ±45, z ±35): outer
    walls/floor and both internal wall rows extended with the same doorways at
    x -13 / 0 / 13, so `NavRoute.DOORS` stays valid. The stepped pyramid moved to
    (32, -24), the pad to the far NW (-38, -28), all 23 loot, 6 hide spots,
    5 monsters and extra pillars/crates/lights spread across the new ring.
    `Dressing.room_size` is now (90, 70); `Levels.DEFS` tagline updated.
  - `cart.gd`: new `delivery_zone` (found via group `extraction`), `unload_radius`
    (3.2 m) and `unload_cooldown` (0.8 s). When the cart reaches the pad it scans
    its bed bounds, teleports every unclaimed loot body to free slots on the far
    side of the pad, sets `delivered = true`, and leaves the cart empty for the
    next load. Loot on the pad counts toward the quota as before.
  - Headless: import clean; harness confirmed the 90 × 70 floor, 23 loot,
    5 monsters, 6 hides, pad (-38, -28), a navmesh path from spawn to the pad,
    and the cart dropping a box onto the pad ($20, delivered, cart empty);
    30 s live run on the enlarged Pyramid clean (only the benign exit leak).
    Big-map feel, preview framing and unload look still need a manual playtest.
- 2026-12-11 — App icon:
  - Added an original clay-toy bunny mascot hugging a golden scarab as the game
    icon: `icon.png` (512 × 512) is wired as `config/icon`, full-res source kept
    at `assets/branding/FreeBun_icon_1024.png`, logged in `assets/CREDITS.md`.
  - Headless import clean. Window/taskbar icon look needs a manual check.
- 2026-12-11 — Cart doorway fix:
  - The cart could not fit the 2 m doorways (its collision box was 1.7 m wide
    and it cut corners toward a point straight behind the player). The body is
    now 1.3 × 2.1 m (mesh and collision), and towing follows the player's walked
    breadcrumb trail (`_trail`, 0.3 m samples) so the cart lines up with the
    doorway like a trailer. Unload bed bounds shrank to ±0.8 x / ±1.15 z.
  - Headless: import clean; harness towed the cart through the narrow 2 m door
    at (-13, z 7) — the player walked z 14 → -0.9 and the cart ended at
    (-13.4, 3.2), fully past the wall; 20 s live run clean. Tow feel still needs
    a manual playtest.
- 2026-12-11 — Longer per-map runs:
  - Run time is now per map via `Levels.DEFS["time"]` / `Levels.run_time()`:
    480 s (Storage, Cold Storage), 540 s (Vault, Boiler Room), 600 s (Toy
    Attic), 900 s (Pyramid) instead of a flat 360 s, so shuttling the cart back
    and forth is less rushed. `game_manager` seeds `time_left` from it on load
    and map change; the map picker card shows the run time; the HUD timer shows
    15:00 correctly.
  - Headless: import clean; harness confirmed `time_left = 900`, HUD "15:00" on
    The Pyramid; 20 s live run clean.
- 2026-12-11 — Buddy/monster spin fix:
  - "The buddy spins in place" came from instant `rotation.y` snapping plus
    random left/right stuck sidesteps ping-ponging when the cart/crates/corners
    blocked the path. `buddy.gd` now turns by smoothing toward the real frame
    displacement (`_face_motion`, `turn_speed` 8), sidesteps along the blocking
    wall's tangent toward the goal, and after 4 failed cycles `_recover_nudge()`
    warps to the closest navmesh point toward the goal.
  - `monster.gd` chase got the same treatment: smooth `_face_velocity()`
    (`turn_speed` 7) and a tangent sidestep (`_slide_dir()`). The intentional
    dance and idle look-around spins are unchanged.
  - Headless: import clean; stress harness with the cart parked between buddy
    and player showed 0 spin events (worst 4 frames ≈ 0.07 s) and the buddy got
    around the cart (min_dist 1.24 m); normal runs kept both buddies
    delivering. 20 s and 30 s live runs clean. Spin feel still needs a manual
    playtest.

### Known deviations from the original plan

- Godot 4.7 has no `SpringJoint3D`; carry uses a PD force controller instead.
  The cart is towed the same way (PD force + yaw torque, upright axis locks)
  rather than with a joint.
- Buddy navigation prefers the baked `NavigationMesh` and falls back to
  `NavRoute` before baking completes.
- Upgrades are applied on scene load (next run) rather than live, because the
  player, buddies and grabber are rebuilt on reload; the shop states this.
- Music and SFX are original pre-rendered WAV files in `assets/audio/` (logged
  as CC0/Original in `assets/CREDITS.md`) rather than third-party recordings.
