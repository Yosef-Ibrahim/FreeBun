# FreeBun — Comedy Horror Loot Game (Working Title)

> **Status:** MILESTONE 1 — run-flow correctness, hybrid difficulty, buddy reliability and a coherent UI pass on top of M3. 6 levels, map picker, upgrade shop, museum, towable cart, heavy team lifts, whole-map roaming monsters; manual playtest pending.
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
| Difficulty | HYBRID: player picks Relaxed / Standard / Challenging. Bounded adaptive help only for the NEXT run, never mid-run, toggleable in Settings |
| Buddies | BOTH Bolt and Rusty in every run, shared implementation, distinct personalities |
| Progression | PARTIAL: money, quota growth and map advance only on success; items that truly reached the pad are registered in the museum even on a failed run |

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
    ui_theme.gd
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
| crouch | Ctrl (hold) |
| grab | E or RMB (toggle) |
| tow / release cart | E while aiming at the cart (E or Q to let go) |
| hide / leave crate | E while aiming at a hide spot |
| talk | T |
| throw | LMB (while holding) |
| drop | Q |
| buddy fetch / stay / distract / regroup | Z / X / C / V |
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
- Crouch (Ctrl hold): the head drops 0.55 m, walk speed ×0.5, footsteps quieter
  and longer apart. Monsters raycast at the head (`get_sight_point()`), so a
  low head behind crates/props breaks line of sight; crouched sight range is
  also ×0.55 (`crouch_sight_mult`). Sprint is disabled while crouched.
- Heavy loot (`required_carriers > 1`): one carrier can only drag it (reduced
  force and speed); a second carrier (a buddy) floats it between both hold
  points. Throwing heavy loot is disabled.
- Cart: aim at it and press E to tow it behind you (speed ×0.85); E/Q releases.
  The cart is a `RigidBody3D` with upright axis locks and a PD tow force that
  follows your walked path (a breadcrumb trail), so it lines up with doorways
  instead of cutting corners. Its collision box is 1.0 m wide (visuals 1.3 m),
  so it clears the 2 m doors, and it self-corrects into the free span of a door
  when it catches the jamb. When the cart reaches the extraction pad it
  automatically dumps its cargo onto the pad and is empty again for the next load.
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

- `CharacterBody3D`, three exported roles in `monster.gd`:
  - `WATCHER` (name "EYES"): sight range 14, speed 3.4 — the horror pressure.
  - `LISTENER` (name "EARS"): sight 6, hearing 28, speed 2.1 — reacts to
    `NoiseBus` events (loot impacts, player talking) by investigating the spot
    and sniffing ("SNIFF SNIFF") if it finds nothing.
  - `COLLECTOR` ("THE COLLECTOR"): sneaks to free loot, grabs it and teleports
    it to its nest near where it spawned ("MINE MINE MINE"), then goes back for
    more. It never re-steals the stash within 3 m of its own nest, ignores loot
    within 5 m of the extraction pad, and drops a target the moment a buddy
    claims it. Released by the wave director with the first wave. Loot inside a
    caged cart (`cart.is_protected`) is safe. `lure_to()` lets a distracted
    buddy pull any monster toward a spot.
- Both have floating `display_name` tags and an emote `Label3D` bubble.
- Crouch stealth: sight checks aim at the player's head point instead of the
  body centre, so crouching behind a crate (or any low cover) blocks the ray;
  the effective sight range is also multiplied by 0.55 while crouching.
- Arrival waves: the room starts calm (one monster), the rest are parked
  off-map and released over the run by the wave director in `game_manager`
  (first release 45 s in, then one every 65–95 s, sometimes two at once). New
  arrivals are placed on a random navmesh point more than 26 m from the player.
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
- Player orders (Z/X/C/V): `fetch` (aimed or nearest free loot; the order goes
  to whichever buddy accepts first, tried by distance, so a carrying buddy does
  not swallow it), `stay`, `distract` (nearest chasing-capable monster within
  26 m — the Collector and dazed monsters are skipped: walks close, shouts,
  emits noise and `lure_to()`s it), `regroup`. Orders are refused while that
  buddy is carrying/team-lifting or fleeing ("Busy with this one first!"), so a
  delivery is never dropped by accident.
- Fear: when a monster comes within `fear_radius` (9 m) of a buddy that is not
  already busy, it drops its cargo, screams "AAAH! Not my problem!", flees for
  2 s at 1.15× speed, then returns to what it was told to do. 12 s cooldown.
  The Collector only steals loot; it never scares buddies.
- Mimics: if the item a buddy is carrying loses it (a Biting Box biting the
  carrier), the buddy notices its carrier slot vanished and goes back to
  following instead of force-pulling thin air.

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
- Monster waves: `_prepare_monster_waves()` keeps one monster active and parks
  the rest hidden off-map (`process_mode = DISABLED`, layer 0, hitbox off).
  `_update_monster_waves()` releases them one at a time (sometimes two) after
  45 s, then every 65–95 s, at a far navmesh point, with an alert sound and a
  subtitle. The HUD threat counter (`set_threat`) shows active / total. On the
  first release the director also spawns **The Collector** (collector role),
  which steals loose loot and hides it at its nest.
- **Night events (2026-12-19)**: the date-seeded daily modifier is replaced by
  the drawn night event (`scripts/night_events.gd` + `night_event_runner.gd`).
  A night draws one row by seed from (night, attempt, day), some nights draw
  nothing, the draw is shown before the run (title screen, HUD card, night chip)
  and each row changes something real: the ceiling lights die room by room, the
  pad shuts for 22 s in the last stretch, a buddy panics and is calmed by walking
  to him, noises echo, two doorways fold into one, the best piece gets up and
  walks off, the clock runs 1.6x for 45 s. Pool by night: 1 quiet only; 2 quiet,
  lights, pad, crew; 3 the same; 4 adds fold; 5-7 add echo, rise, clock; 8 all
  but clock. Night 1 is always quiet (the guide is
  still teaching there); the twist starts on night 2. The tonight card is shown
  first and the guide waits for it to clear (`hud.night_card_busy`).
  `tests/night_event_probe.tscn` (draw
  distribution, replay, every row live, a night won under the pad shutting) and
  `tests/night_event_shots.tscn` (frames) are the evidence.
- **Daily modifier (replaced)**: `_today_modifier()` picked one of Clear Night / Thick Fog /
  Rush Hour / Blackout / Jumpy Night from the real-world date (same only for
  that day). It adjusts the first wave delay, wave gap, monster sight and the
  level's fog/ambient; the run objective and a subtitle say which one is live.
- **Mimic**: `_place_mimic()` swaps one level box for `loot_mimic.tscn` ("Biting
  Box", $60) before the run. Carrying it for 1.2 s bites the holder (10 HP,
  noise), tames it into a normal deliverable, then it can be sold like loot.
- **Museum**: successful runs record every delivered item's `display_name`
  (count + total value) into the saved `[museum]` section. The Museum screen
  (CanvasLayer, reachable from Main Menu and Run End) lists it all with
  coloured swatches, totals, and an empty-state hint.
- On success: add earned to money, quota ×1.3, advance `level_index`
  (wraps 6 -> 1), record the museum, save, show run end with a **Shop** button.
  On fail: same level and quota; no shop.
- Shop purchases mutate `upgrades` and save immediately; they are applied when
  the next run scene loads (the shop label says so). "Start Next Run" unpauses
  and reloads the scene; "Back" returns to the run-end panel.
- Save: `ConfigFile` at `user://save.cfg`:
  - section `progress`: `money`, `quota`, `level_index`
  - section `upgrades`: `speed`, `vitality`, `grip`, `buddy`, `cart`, `cage`,
    `lamp` (first four 0..5, `cart` 0..5, `cage`/`lamp` 0..1)
  - section `museum`: display name -> [count, total value]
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
- Seven upgrades (four buddy/grab tracks at max level 5, three cart tracks):

| id | Name | Effect per level | Base cost | Max |
|---|---|---|---|---|
| `speed` | Spring Boots | +8% walk/sprint | $100 | 5 |
| `vitality` | Reinforced Plating | +20 max HP | $120 | 5 |
| `grip` | Magnetic Claw | +10% grab follow force and max force | $150 | 5 |
| `buddy` | Buddies' Union Card | +8% buddy move/carry speed | $80 | 5 |
| `cart` | Mighty Wheels | +8% tow force, +3% tow speed | $120 | 5 |
| `cage` | Locked Cargo Cage | bars over the cart bed; collectors cannot steal cargo inside | $160 | 1 |
| `lamp` | Cart Headlamp | warm spotlight on the cart handle | $90 | 1 |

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
  tips over, `can_sleep = false`, friction 0.3, and `contact_monitor = true` +
  `max_contacts_reported = 8`. Chassis + undercarriage + bed + four low side
  rails are separate collision boxes; a mesh bed with wheels and a pull handle
  is visual only, 1.3 × 2.1 m. The **collision** box is slimmed to 1.0 × 2.0 m
  so it clears the 2 m doorways while the visuals keep their size.
- Tow: `start_tow(player)` / `stop_tow()`. While towed, the cart records the
  player's walked path (`_trail`, sampled every 0.3 m) and a PD force pulls it
  to the point 2.7 m back along that path (so it steers through doorways like a
  trailer instead of cutting the corner); the target blends to a point *ahead*
  along the travel direction when the cart is in front (pushing works too). A Y
  torque aligns its yaw to the travel direction, and speed is capped at 6 m/s so
  it cannot slam a wall and break cargo. The player's `speed_multiplier` becomes
  0.85 while towing. LMB does not throw the cart; E/Q releases it.
- Anti-wedge: if the cart is barely moving while touching a wall it counts as
  wedged — the tow force is projected off the wall plane, lateral raycasts
  centre it in the free doorway span, and a wall-tangent impulse pushes it off
  the jamb. As a last resort (3 s stuck) it hops to the walked path behind the
  player and switches to pull, so a cargoed cart never stays stuck in a door.
- Loot dropped or thrown into the bed rides with the cart. When the cart reaches
  the extraction pad (within `unload_radius` of the pad center), `_unload_cargo()`
  moves every unclaimed loot body resting in the bed onto free slots on the pad,
  marks it delivered, and the cart is empty again for the next run. The pad then
  counts the loot as usual.
- Wheels spin visually from forward speed. The cart collides with world, player,
  loot, monsters and buddies (it is solid world geometry for gameplay purposes).
- Cart upgrades (`apply_upgrades(wheels, cage, lamp)` called by `game_manager`):
  Mighty Wheels scales tow force ×1.08 and speed ×1.03 per level; the Locked
  Cargo Cage draws steel bars over the bed and sets `cage_active` so
  `is_protected(item)` shields carried cargo from The Collector; the Cart
  Headlamp adds a warm `SpotLight3D` on the handle.

### 7.13 Realism + UI pass (2026-12-11)

- `level_dressing.gd` applies procedural noise albedo + normal textures
  (triplanar UVs) to the CSG walls/floor and to crates, barrels and floor tiles,
  so surfaces read as painted concrete, worn wood and scuffed metal instead of
  flat cartoon color. It also sets a FILMIC tonemap and a minimum ambient energy
  on the level's `WorldEnvironment`.
- Wall layer: framed posters, wall sconces with emissive bulbs, ceiling conduit
  runs and stocked shelves. Big look-specific props: workbench + generator
  (storage), walk-in freezers (cold), vault door (vault), generator (boiler),
  toy chests (attic), gold relief panels (pyramid). Small floor clutter
  (bottles, cans, scraps) is scattered with keep-out zones around the spawn
  room, the pad and every doorway. Props are visual only (no collision) except
  the existing crates/barrels, so NavRoute/cart/loot routing is unchanged.
- UI: a global `UITheme` autoload builds one `Theme` (gold accent, teal
  secondary, rounded panels, shadows, consistent font sizes) and assigns it to
  the window root, so every menu and the HUD share it. The HUD gained a monster
  threat counter and a crouch indicator; primary buttons use the
  `AccentButton` variation.

### 7.14 Milestone 1 — run flow, difficulty, UI (2026-12-11)

- **Run flow / partial progression.** `run_quota` is the target for the current
  run; the stored `quota` still grows x1.3 only on success. `_end_run()` is
  idempotent (`_run_finalized`), records museum items for bodies that really
  overlap the pad on BOTH outcomes, and pays money / advances quota and the map
  only on success. A failed run also never advances the level.
- **Save.** `[meta] version = 2`, `[stats]` run/win/fail streaks and lifetime
  earnings, all values clamped on load; missing keys fall back to defaults and a
  broken file loads safe defaults instead of wiping other sections. Each write
  first copies the old good file to `user://save.cfg.bak`.
- **Difficulty.** `difficulty.gd` (global class `Difficulty`) holds Relaxed /
  Standard / Challenging multipliers and hard bounds. Chosen from Main Menu, Map
  Select and Settings; applied once when a run starts. Adaptive help only eases,
  starts after two consecutive failures, adds +5% time and -3% quota per step
  (max 2 steps) and is clamped inside the mode's bounds. It affects the next run
  only and can be turned off.
- **Buddies.** Both are in every run and are given player/pad references by
  `game_manager`. One loot claim per item, `release_all()` on run end and
  `_exit_tree()` clearing stale claims, `status_text()` feeds the new HUD panel.
- **UI.** Difficulty selectors with blurbs, HUD buddy panel + delivery pulse +
  difficulty chip, run-end summary that says what was kept when the quota is
  missed, shop rows with real "now -> next" effect text and affordable states,
  museum grouped by shelf, settings grouped by category with subtitle size, UI
  scale (0.8-1.15) and reduced motion, first-run tutorial replayable from Help,
  scrollable map picker, disabled buttons during screen transitions.
- **Verification.** Temporary headless probes: progression/save/difficulty/buddy
  44/44, six maps + navmesh + forced wave soak 44/44, UI layout at 1280x720
  38/38; import clean; 20 s and 60 s runs clean apart from the known exit-time
  ObjectDB leak warning. Difficulty feel, tutorial pacing and every visual
  judgement still need a human playtest.

### 7.15 Energy, between-run hub, buddy chat and voice (2026-12-11)

Built on top of 7.14; reuses the existing player resources, buddy command
system, shop/upgrade flow and save file instead of adding parallel ones.

- **Energy (stamina, per run).** `player.energy` 0-100, sprint drains 12/s and
  regen is 4/s when not sprinting; `add_energy()`, `energy_ratio()`, `heal()`,
  `energy_changed` -> HUD bar. Not saved: every run starts full and death
  refills it, so energy is a within-run teamwork resource, not a currency.
- **Buddy-assisted recharge.** Each buddy holds its own 100 charge, regens 5/s,
  gives 25 for 30 of its own charge, 14 s cooldown, 4.5 m range, and refuses
  only while team-lifting, distracting or fleeing (`is_busy()`), out of range,
  flat or during cooldown. Walking to fetch and carrying light loot are fine,
  so H works in the first seconds of a run.
  H (or typing "give me energy") spawns a visible arc from the buddy to the
  player; energy is added when it lands, so the transfer reads as a hand-off.
  The result and any refusal stay 6 s in a dedicated HUD note (`show_energy_note`)
  with the exact reason: busy and what it is doing, cooldown seconds, charge
  percent, or the distance to walk.
- **Supplies and hub economy.** `supplies.gd` (`Supplies`): med kit $60 (heal
  40), battery $80 (+50 energy), patch $120 (+20 max HP next run), sparkplug
  $100 (buddy regen x1.6 next run), boost $140 (+10% speed next run). Stack
  limits per item, `[items]` section in the save, one-run items spent by
  `_apply_supplies()` at run start. Prices are tuned so one good run buys two or
  three supplies; the museum keeps its own progression untouched.
- **Hub.** `hub.tscn` / `hub.gd`, reachable from the results screen (Prep Hub,
  the accent button) and the main menu. It pauses the tree, hides the HUD and
  shows current map/difficulty/wallet/HP/energy/quota/equipment, station-grouped
  item cards (Infirmary, Charging Bay, Prep, Buddy Corner) with price,
  description, exact effect and owned count, buddy status + charge + Talk, and
  Start Next Run / Maps / Upgrades / Settings / Back. Shop, Maps and Settings
  opened from the hub return to the hub; Back returns to the results screen (or
  the main menu when the hub was opened there). Buying validates money and
  stack limit, saves immediately, plays a purchase cue and refreshes the cards.
- **Chat.** `chat_box.tscn` + `buddy_dialogue.gd`: typed text is parsed into the
  same intents as Z/X/C/V/H (follow/regroup, stay, fetch, distract, energy) plus
  social lines (hello/joke/thanks/unknown) and an optional buddy name. Replies
  are per-buddy pools (Bolt loud and eager, Rusty dry and careful) with
  situation variants (busy, far, low charge, cooldown, player full). During a
  run the box pauses the tree; replies also appear as subtitles.
- **Voice.** `voice.gd` (autoload `Voice`): OS TTS replies via
  `DisplayServer.tts_*`, independent volume, gated by `voice_replies`, stopped
  when the chat closes; Lantern-style `preview()` test button in Settings.
  **Godot 4 has no local speech recognizer**, so push-to-talk (Y) and the Mic
  button fall back to typing and state the reason; `set_recognizer(callable)`
  is the hook for a native plugin later. The mic is opt-in (`voice_input`, off
  by default), push-to-talk only, indicated in the chat box, and nothing is
  recorded, saved or uploaded. Text chat and keyboard orders always work.
- **Verification.** 53/53 feature checks and 42/42 regression checks headless
  (energy caps/hand-off/cooldown/range/busy, consumables, one-run supplies,
  hub buying/stacking/no-money/navigation, chat parse + live commands against
  real buddies, voice fallbacks, `[items]` save round-trip, success/failure
  progression, six maps, 720p layout for hub/chat/results/settings); import and
  60 s run clean. Hearing the TTS voice and the look of the hub/chat still need
  a human, and no microphone/ASR path exists to test.

## 8. Tuning values (initial, all `@export` — tune freely)

| Param | Value |
|---|---|
| Walk / sprint speed | 5.0 / 7.0 m/s |
| Mouse sensitivity | 0.002 rad/px |
| Hold distance | 2.2 m |
| Hold follow / damping / max force | 12 / 10 / 4000 |
| Throw impulse | 8 × mass |
| Break impact speed | 4.5 m/s (Safe/Sarcophagus 8, Scarab 7.5) |
| Loot base values | 20 / 50 / 120 / 200 |
| Loot masses | 2 / 6 / 12 / 8 kg |
| Heavy loot (Safe / Sarcophagus) | $280 / 34 kg, $320 / 32 kg, 2 carriers |
| Heavy carry speed (1 carrier / 2 carriers) | ×0.62 / ×0.82 |
| Buddy heavy-assist radius | 18 m |
| Cart mass / tow speed mult | 30 kg / ×0.85 |
| Cart tow distance / force / speed cap | 2.7 m / 6000 / 6 m/s |
| Cart trail sample / collision / visual footprint | 0.3 m / 1.0 × 2.0 m / 1.3 × 2.1 m |
| Cart stuck detect / lane shift / escape warp | 0.15 m/s × 0.55 s / ±1.2 m / 3 s |
| Cart auto-unload radius / cooldown | 3.2 m / 0.8 s |
| Cart upgrades (wheels / cage / lamp) | +8% force +3% speed per lvl (max 5) / 1 / 1 |
| Buddy fear radius / flee / cooldown | 9 m / 2 s at ×1.15 speed / 12 s |
| Buddy distract reach / noise radius | 26 m / 30 m |
| Collector scan / steal cooldown / reach | 1.2 s / 4 s / 24 m; home-stash 3 m, pad ring 5 m |
| Mimic value / bite delay / bite damage | $60 / 1.2 s / 10 HP |
| Daily modifier effects | fog: fog 0.012, sight ×0.92; rush: first wave 20 s, gap ×0.68; blackout: ambient −0.5; jumpy: sight ×1.25 |
| Upgrade max level | 5 (cart 5, cage 1, lamp 1) |
| Upgrade cost growth | ×1.6 per level |
| Upgrade bases | speed $100, vitality $120, grip $150, buddy $80, cart $120, cage $160, lamp $90 |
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
| Crouch drop / speed / step spacing | 0.55 m / ×0.5 / ×1.7 |
| Crouched monster sight multiplier | ×0.55 |
| Monster wave first release / interval | 45 s / 65–95 s |
| Monster wave initial active / pair chance | 1 / 30% (always 2 once 3 are loose) |
| Wave spawn min distance from player | 26 m |
| Talk noise radius / cooldown | 26 m / 2.5 s |
| Death debris bolts | 6 |
| Levels | 6 (player picks any map from the run end) |
| Loot per level | 13 / 15 / 17 / 19 / 21 / 23 |
| Monsters per level | 2 / 2 / 3 / 3 / 4 / 5 |
| Golden Scarab value / mass | $200 / 8 kg |
| Monster roam hop min / max | 6 / 30 m |
| Monster idle look-around | 0.4–1.4 s, ±1.4 rad/s |
| Monster wander speed jitter | 0.85–1.5 × (clamped 0.8–2.6 m/s) |

## 9. Milestones

| # | Milestone | Acceptance | Status |
|---|---|---|---|
| M0 | Plan (this file) | plan.md committed/complete | ✅ |
| M1 | Scaffold + playable slice | Section 6 acceptance criteria pass | 🔄 scaffold + polish built, manual playtest pending |
| M2 | Comedy pass | Buddy carries loot ✅, subtitle barks ✅, comedic SFX ✅, ragdoll-ish death ✅, 5+ monster joke behaviors ✅ | 🔄 built, manual playtest pending |
| M3 | Content + progression | 6 levels + map picker ✅, shop/upgrade ✅, quota curve ✅, 2 monster types ✅ | 🔄 built, manual playtest pending |
| M3.5 | Milestone 1: run flow, difficulty, buddies, UI | automated probes pass, manual playtest pending | 🔄 built |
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

- 2026-12-13 — Visual pass 2 (all six maps through the shared dressing): two more
  ceiling lamps (7 total, the two centre ones cast shadows), four low wall lamps,
  wall conduits on the long walls, vertical corner pipes, hazard paint at every
  doorway, pallets, buckets, a wall clock and a fire point. Ambient light 0.95 ->
  1.35, exposure 1.06 -> 1.12, lamps 1.15 -> 1.6. Before/after capture of Storage
  at three fixed cameras: same frame rate (144 / 86 / 104 vs 144 / 90 / 106), so
  the extra props and lights cost almost nothing. Not judged by a human yet.

- 2026-12-13 — Loot is fragile now. The impact check read the velocity after
  the contact had already bounced the item back, so carried loot almost never
  broke. It now uses the speed from the previous physics frame. Default
  `break_speed` 4.5 m/s (walking 5, sprinting 7), damage `clamp(over / 8, 0.08,
  0.5)` per hit; Safe/Sarcophagus 8, Scarab 7.5. Probe: 3 m/s no damage,
  5.5 m/s -12%, 9 m/s -38%.

- 2026-12-13 — Community Phase C1 (branch `feature/open-source-community`):
  README rewritten as a landing page (player path first, honest platform table,
  feedback and contribution paths, no invented downloads or community), MIT
  `LICENSE` for code and original assets, four real 1280x720 screenshots in
  `assets/screenshots/`, and `.gitignore` extended for builds, editor folders and
  local agent files.

- 2026-12-13 — Hide-crate exit hardening + surface pass 1. `exit_hide()` used one
  fixed point, so a crate against a wall or prop could drop the player inside
  solid geometry. It now remembers the entry point and picks the first free stand
  point (capsule shape query, world mask), with a null guard for a freed crate.
  I could not reproduce a real freeze on the Pyramid map (all six crates entered
  and left at 140 fps, no frame gap over 23 ms), so this hardens the likely cause
  instead of a proven one. Visual pass 1: wall/floor/wood/metal albedo patterns
  rebuilt with two noise layers (fine grain + faint stains) and style shapes
  (planks, brush marks), normal maps made finer and weaker, texture repeats
  smaller, a glow + contrast/saturation tune on the environment, hide crates got
  plank lines and steel brackets, and the first-person fists are 22% smaller.
- 2026-12-13 — Buddy spin fix (see the entry above this line).

- 2026-12-11 — Buddy spin fix: both buddies could wedge on a crate and rotate
  on the spot forever, overlapping under one name label. Stuck detection now
  uses real displacement (0.25 m per 0.5 s) instead of velocity, the sidestep
  direction is deterministic, facing ignores the intended velocity, and buddies
  gently push apart within 1.1 m. Verified: 60 s soak with 0 frozen samples and
  0 spin samples, worst gap 1.48 m, and both buddies delivered to the pad.
- 2026-12-11 — Energy hand-off fix: a buddy that is only walking to fetch (or
  carrying light loot) can now give a spark, so H works in the first seconds of
  a run; only team lifts, distracting and fleeing refuse. The result and the
  refusal reason now stay 6 s in a dedicated HUD note above the crosshair
  instead of a 1.8 s popup, and the low-energy hint no longer tells you to
  press R when you carry no supplies. Checked in the real game: FETCH and CARRY
  allowed, ASSIST and DISTRACT refused, 20 -> 47.8 energy on a real gift.
- 2026-12-11 — Energy + Hub + Buddy chat/voice: player stamina with HUD bar and
  low-energy prompt; buddy charge hand-off (arc, cooldown, range, busy/flat
  refusals); `supplies.gd` five-item economy with `[items]` save; `hub.tscn`
  prep hub between runs (stations, status, buddies, start) wired to results and
  main menu plus hub-aware back paths for shop/maps/settings; `chat_box.tscn` +
  `buddy_dialogue.gd` typed commands with per-buddy contextual replies; `Voice`
  autoload with offline OS TTS replies, voice volume, mute, and an honest
  push-to-talk fallback (no local ASR). Headless: features 53/53, regression
  42/42, import clean, 60 s run clean. TTS audio, hub/chat visuals and any real
  microphone path still need a human.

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
- 2026-12-11 — Cart anti-wedge pass:
  - The breadcrumb trail alone still let a cargoed cart grind on the wall face
    beside a 2 m door (the walked line can sit ~0.9 m off the free span). The
    cart now reads contact normals (`contact_monitor` + `max_contacts_reported`
    in `cart.tscn`), detects a wedge (slow + wall contact), projects the tow
    force off the wall plane, centres itself in the doorway from lateral
    raycasts (`_lane_offset`, ±1.2 m, decayed after freeing), and gets a
    wall-tangent slide impulse. The tow target also works when pushing (cart in
    front), speed is capped at 6 m/s (no wall slams that break cargo), and the
    3 s warp rescue teleports to the walked path behind the player as a last
    resort. Collision box slimmed to 1.0 × 2.0 m (visuals stay 1.3 × 2.1 m);
    friction 0.3; `can_sleep = false`.
  - Headless: import clean; harness ran six doorway scenarios on the z = 7 and
    z = −3 rows (straight pull with lateral offset, corner approach, push jammed
    in the door, player hugging the jamb at x −13.9, 45° diagonal, north row):
    **all six passed with zero rescue warps**; 60 s live run clean (only the
    benign exit leak). Tow feel through doors still needs a manual playtest.

- 2026-12-11 — Monster waves, crouch stealth, realism + UI pass:
  - Monsters now arrive over time: the run starts with one active monster
    (or none on tiny maps), the rest are parked hidden off-map. After 45 s the
    wave director releases one (sometimes two) every 65–95 s at a random
    navmesh point >26 m from the player, with an alert sound and a subtitle.
    HUD gained a live threat counter.
  - Ctrl now crouches: head drops 0.55 m, walk ×0.5, quieter steps. Monsters
    raycast at the crouched head and see 45% less far, so hiding behind crates
    (or crouching in the open) actually works. HUD shows a crouch indicator.
  - Environment realism: procedural noise albedo + normal maps on walls, floor
    and props, FILMIC tonemapping, lamp light sources, posters, sconces,
    conduits, stocked shelves, look-specific big props and scattered small
    clutter (keep-out zones keep the spawn, pad and doors clear). All new props
    are visual only, so NavRoute/cart/loot routing is unaffected.
  - UI: global `UITheme` autoload (gold/teal palette, rounded panels, shadows,
    consistent fonts) applied to the window root; menus, HUD, run end, shop,
    pause and map screens pick it up; primary buttons use `AccentButton`.
  - Headless: import clean; 60 s live run clean (only the known benign exit
    leak); save left untouched (money 282, quota 1063, level 5). Wave pacing,
    crouch feel, new prop look and the theme need a manual playtest — headless
    cannot judge visuals or feel.

- 2026-12-11 — Brainstorm implementation pass (buddy orders, collector, mimic,
  museum, cart upgrades, modifiers):
  - Buddy orders on Z / X / C / V: fetch (aimed or nearest free loot), stay,
    distract (nearest monster: shout, noise, `lure_to`), regroup. Orders are
    refused while carrying, and a `fear` behaviour makes a scared buddy drop
    cargo and run 2 s when a monster gets within 9 m (12 s cooldown).
  - The Collector: a gold-sack monster released with the first wave. It scans
    for free loot every 1.2 s, teleports what it grabs to its nest, and is
    blocked by a caged cart. `lure_to()` also lets distracted buddies drag any
    monster away.
  - Biting Box mimic: one level box is swapped for a mimic each run; carried
    for 1.2 s it bites for 10 HP and makes noise, then is tamed and sellable.
  - Museum: successful runs save delivered items (`[museum]`, name -> [count,
    value]); a new Museum screen lists them with swatches and totals, reachable
    from the Main Menu and Run End.
  - Cart upgrades in the shop: Mighty Wheels (+8% force, +3% speed/lvl),
    Locked Cargo Cage (steals blocked), Cart Headlamp (spotlight).
  - Daily modifier (date-seeded, same all day): Clear Night / Fog Rolls In /
    Rush Hour / Power Cut / Jumpy Monsters; affects fog, ambient, first wave
    delay, wave gap and monster sight, announced in the objective.
  - Headless: import clean; smoke probe 24/24 PASS (modifier, mimic swap and
    bite −10 HP, cart wheels 8400 force + cage protection, fetch/stay/regroup,
    collector spawn/role/target, museum record + card, fear FLEE then recover);
    60 s live run clean (only the known benign exit leak); save untouched.
    New visuals (collector sack, cage, lamp, museum layout, mimic face) and
    the feel of orders/fear still need a manual playtest.

- 2026-12-11 — Logic-error pass on the new systems:
  - Collector: no longer re-steals the stash within 3 m of its own nest, keeps
    a 5 m safety ring around the extraction pad (was 4 m — the 6 × 6 pad's
    corners reach 4.24 m), and abandons a target as soon as a buddy claims it,
    clearing both `carrier` and `claimed_by` when it teleports loot.
  - Buddy fear skips the harmless Collector (role check) so buddies no longer
    panic at the thief; distract orders skip the Collector and dazed monsters.
  - Fetch orders now try both buddies by distance until one accepts, and print
    "Both buddies are busy delivering." when neither can; `command_fetch`
    refuses loot claimed by someone else. The aimed target is ignored when it
    is heavy or claimed, falling back to the nearest free light item, so Z is
    never a silent no-op. Distract is refused while a buddy is fleeing.
  - Headless: import clean; new logic probe 22/22 PASS (nest/pad/claim steal
    rules, no collector fear, distract filters, heavy/claimed aim fallback,
    busy-nearest fetch routing, foreign-claim refusal, museum save → load round
    trip); 30 s live run clean (only the known benign exit leak); user save
    backed up, compared byte-for-byte and restored. Feel of orders and visuals
    still need a manual playtest.

- 2026-12-11 — Milestone 1 (run flow + difficulty + buddies + UI):
  - Progression: `run_quota` per run, idempotent `_end_run`, museum recorded on
    success AND failure for items that truly overlap the pad, money/quota/map
    advance only on success, `[stats]` streaks, save version 2 with clamping and
    a `.bak` backup, safe load for old/broken files.
  - Difficulty: new `difficulty.gd` (Relaxed/Standard/Challenging, bounded
    next-run help), selectors in Main Menu, Map Select and Settings, HUD chip,
    run-end display; daily modifiers compose multiplicatively.
  - Buddies: HUD status lines, `release_all()` on run end, stale claims cleared
    on exit, one claim per item verified.
  - UI: run-end retained-progress summary, honest shop effects, museum shelves,
    grouped settings with subtitle size / UI scale / reduced motion, first-run
    tutorial replayable from Help, scrollable map picker, transition locking.
  - Headless: import clean; probes 44/44 (progression/save/difficulty/buddies),
    44/44 (six maps, navmesh, wave soak), 38/38 (1280x720 UI layout); 20 s and
    60 s runs clean except the known exit-time ObjectDB leak warning. No manual
    playtest was run: feel, audio and visuals still need a human.

### Known deviations from the original plan

- Difficulty scales only the current run's quota target; stored quota growth
  stays x1.3 so the long-term economy does not drift between modes.
- Adaptive help only eases (no win-streak ramp yet) to avoid unfair stacking.
- UI scale is capped at 1.15 because the main menu needs about 600 px at 1.0; a
  full large-text mode needs scrollable menu panels.
- Museum "new" feedback is the `+N new` line on the run end screen; cards do
  not yet keep a per-item "seen" flag.

- Godot 4.7 has no `SpringJoint3D`; carry uses a PD force controller instead.
  The cart is towed the same way (PD force + yaw torque, upright axis locks)
  rather than with a joint.
- Buddy navigation prefers the baked `NavigationMesh` and falls back to
  `NavRoute` before baking completes.
- Upgrades are applied on scene load (next run) rather than live, because the
  player, buddies and grabber are rebuilt on reload; the shop states this.
- Music and SFX are original pre-rendered WAV files in `assets/audio/` (logged
  as CC0/Original in `assets/CREDITS.md`) rather than third-party recordings.

## 15. Standalone + LAN program — Phase 0 audit (2026-12-11)

Branch: `feature/freebun-standalone-lan`. No code was changed in this phase.

### Current architecture (as found)

- One scene tree: `res://scenes/main.tscn` (`Main` = `game_manager.gd`) owns a
  single `Player`, `Buddy`, `Buddy2`, `MenuCamera`, and every UI layer (HUD,
  RunEnd, Shop, MapSelect, PauseMenu, MainMenu, SettingsMenu, Museum, Hub,
  ChatBox). All UI nodes are `process_mode = ALWAYS`.
- `game_manager.gd` (1333 lines) is the single authority: loads/saves progress,
  spawns the level under `LevelRoot`, spawns the cart, finds pad by group
  `extraction` and monsters by group `monster`, injects `player` into monsters
  and buddies, runs the timer/waves/difficulty plan, ends the run, pays rewards,
  and routes every screen signal.
- Run lifecycle ends with `get_tree().reload_current_scene()` (8 call sites in
  `game_manager.gd` plus 1 in `run_end.gd`) for restart / next run / map change.
- Save: one local `user://save.cfg` (`ConfigFile`) with `[progress]`,
  `[upgrades]`, `[museum]`, `[stats]`, `[items]`, `[settings]`, `[audio]`,
  `[voice]`, `[meta] version = 2`, `.bak` copy. There is no player identity,
  profile slot, or server-side copy.
- Input is fully global (`Input.is_action_*`, physical keycodes, one captured
  mouse). `player.gd` captures the mouse itself in `_unhandled_input`.
- `player` is referenced directly by `monster.gd`, `buddy.gd`, `game_manager`
  and via group `player` by `extraction_zone.gd` and `loot_mimic.gd`.
- No networking code exists anywhere (`ENet`, `rpc`, `MultiplayerAPI` have zero
  occurrences outside docs). No export presets exist either.

### Inventory of usable systems

Player/grabbing/heavy carry, loot + mimic, cart (tow, anti-wedge, auto-unload),
extraction pad, six maps with dressing, AI buddies (orders, energy, chat),
monsters (watcher/listener/collector, waves), difficulty + adaptive help, hub,
supplies, shop/upgrades, museum, stats, settings/accessibility, TTS replies,
map picker with previews, tutorial. All of it is single-player local-only.

### Risks and blockers

1. **No export templates installed** (`%APPDATA%/Godot/export_templates` is
   empty) and no `export_presets.cfg`. Phase 1 needs ~1 GB template download
   (network) before a real Windows/Linux build can be produced and tested.
2. **Scene reloads** break any live network session; the session must survive
   run restarts or rebuild in place.
3. **Single-player singletons**: one `player`, one HUD, one save file, one
   `Settings.difficulty`. Multiplayer needs per-peer identity, per-peer camera
   and input, and a host-owned save/progression split.
4. **Physics interactions** (PD-force carry, cart contacts, loot breaking) are
   not deterministic; forcing full physics sync is expensive. Plan: host
   authority + `MultiplayerSynchronizer` for transforms of a thin set of nodes,
   client-side local carry feedback.
5. **AI cost**: buddies/monsters/navmesh run on every peer if left untouched.
   Must run once on the host (or a single authority) and replicate minimal state.
6. **Linux**: `gl_compatibility` needs OpenGL 3.3+; no case-sensitivity problems
   found (every `res://` reference resolves on a case-sensitive check).
7. **Fullscreen default** (`window/size/mode=3`) can confuse first launch on
   Linux; keep, but document Alt+Enter / settings escape.

### Recommended implementation order

Phase 1: `export_presets.cfg` for Windows + Linux (x86_64), templates download,
build `build/windows/FreeBun.exe` and `build/linux/FreeBun.x86_64`, ZIP both,
smoke-run the Windows build, verify `user://` path, README release section.
Phase 2: `net/session.gd` (autoload `Net`) with an offline/LAN mode enum,
`start_offline()`, `host()`, `join()`, `shutdown()`, authority helpers and a
`Session` state; `game_manager` asks `Net.mode` instead of assuming offline; no
gameplay sync yet. Phase 3: lobby scene + ENet host/join + LAN broadcast
discovery (UDP) + direct IP fallback + 4 slots + map/difficulty vote (host).
Phase 4: `MultiplayerSpawner` for player avatars, name tags, per-peer camera
(`set_controls_enabled(false)` for remote bodies), host-only `game_manager`
simulation. Phase 5: host-owned loot/cart/pad/quota/rewards with RPC requests,
`MultiplayerSynchronizer` on loot/cart, disconnect handling. Phase 6: buddies
host-only with a "shared team buddy" rule, energy requests routed to host.
Phase 7: hub ready-up + shared wallet rule. Phase 8: keep current TTS + honest
no-ASR fallback. Phase 9: main menu mode split + lobby visuals. Phase 10: QA.

### Files likely to change

New: `scripts/net/session.gd`, `scripts/net/lobby.gd`,
`scenes/ui/lobby.tscn`, `scenes/ui/game_mode_menu.tscn`,
`scenes/net/remote_player.tscn`, `export_presets.cfg`, `build.sh`.
Changed: `game_manager.gd`, `main.tscn`, `player.gd`, `grabber.gd`, `loot.gd`,
`cart.gd`, `buddy.gd`, `monster.gd`, `extraction_zone.gd`, `hud.gd`,
`run_end.gd`, `hub.gd`, `main_menu.gd`, `pause_menu.gd`, `settings.gd`,
`settings_menu.gd`, `project.godot` (autoload + input), `AGENTS.md`,
`README.md`, `plan.md`.

### Single-player isolation

`settings.gd`/save/hub/shop/museum stay exactly as they are. The offline path
keeps `Net.mode = OFFLINE` and never calls `ENet` or `DisplayServer` scans; all
new networking files are optional autoloads, so a failure to bind a port can
only fall back to the existing single-player loop.

## 16. Mobile program — Phase M0 audit (2026-12-11)

Branch: `feature/freebun-mobile`. No code was changed. Measured with a temporary
headless probe (deleted): node, mesh, material, light and triangle counts.

### Can the current architecture support Android?

Yes, with additions, not a rewrite. GDScript + `gl_compatibility` (OpenGL ES 3.0
class) is the safest Android renderer path and needs no renderer switch. The
game is a single `main.tscn` with `game_manager` as authority, so touch input,
mobile HUD and quality presets can be added as layers without touching loot,
monsters, buddies, progression, museum or the save format.

What blocks a "native-quality" port today:

- **Draw calls.** Level 1: 1040 nodes, 500 `MeshInstance3D`, 226 unique
  materials. Level 6: 1720 nodes, 1028 meshes, 446 materials. Triangles are low
  (34k / 66k), so geometry is not the problem: the number of separate meshes and
  materials is. A mid-range phone wants roughly 100-200 draw calls, not 500+.
- **Lights.** 9 omni + 1 spot + 1 sun (level 1), 22 omni + 1 spot + 1 sun
  (level 6, braziers add more at runtime). Forward per-object light cost is high
  on mobile.
- **CSG.** 23-45 `CSGBox3D` nodes per level generate meshes at load and are not
  merged. Fine on desktop, a load-time and draw-call cost on phones.
- **No touch input.** `player.gd` reads `Input.is_action_*` and
  `InputEventMouseMotion`; there is no virtual stick, no touch look, no
  multi-touch separation, no contextual action buttons.
- **UI is desktop-shaped.** Fixed 1280x720 layout, panels that assume mouse
  precision, no safe-area insets, no large hit targets, no orientation handling.
- **No quality presets.** Settings only has fullscreen/VSync/FOV; no shadows,
  resolution scale, FPS cap or effect toggles.
- **First load work.** Level + navmesh bake measured at 1.1 s (level 1, first
  run) and 0.13 s (level 6, warm) on this desktop. Expect several seconds on a
  phone, so a loading screen is required.

### Systems that need significant change

- Input: new `mobile_input.gd` (virtual stick, look area, action buttons,
  multi-touch) that produces the same actions the Player already consumes.
- Camera/mouse: `player._unhandled_input` mouse branch must be skipped on touch
  builds; `Input.emulate_mouse_from_touch` must not drive look.
- UI: per-screen mobile variants or a responsive layout pass (safe area, scroll,
  bigger targets). HUD needs a compact mobile layout.
- Rendering: quality presets + merged/instanced dressing + light limits +
  resolution scaling + FPS cap.
- Lifecycle: pause on `NOTIFICATION_APPLICATION_FOCUS_OUT`, audio bus pause,
  save on background.
- Save: keep `user://save.cfg` (maps to app-private storage on Android); add
  control-layout keys and a `[mobile]` section; bump `version` only if a
  migration is needed.

### Shared safely across desktop and mobile

Loot, cart, grabber physics, extraction, monsters, buddies, difficulty,
upgrades, supplies, museum, stats, progression rules, hub logic, run-end logic,
save schema, TTS. Touch controls and mobile UI are additive layers.

### Measured inventory (headless, desktop CPU; not a phone measurement)

| Level | Nodes | Meshes | Materials | Triangles | Omni lights | CSG |
|---|---|---|---|---|---|---|
| 1 Storage | 1040 | 500 | 226 | 34,428 | 9 | 23 |
| 6 Pyramid | 1720 | 1028 | 446 | 65,980 | 22 | 45 |

### Platform requirements

- **Android export:** needs Godot Android export templates (not installed:
  `%APPDATA%/Godot/export_templates` is empty), Android SDK command-line tools
  (no `adb`, no SDK found), and JDK 17 (this machine has Java 25, which is not
  the supported version). Until those exist, no APK can be produced or tested.
  Release target: `arm64-v8a`, min SDK 24, target SDK 34, landscape, `gl_compatibility`.
  (Phase M1 finding: the prebuilt-template export cannot override the SDK
  levels, so the debug APK uses Godot's defaults, min 24 / target 36. Target 34
  needs a Gradle build; see section 18.)
- **iOS:** needs macOS + Xcode + iOS export templates + an Apple Developer
  account for signing and a device to test. Impossible in this Windows-only
  environment; assessment only.
- **Windows/Linux:** unchanged by mobile work if touch code is guarded by
  `OS.has_feature("mobile")` or by `DisplayServer` capability checks.

### Risks

1. Draw calls and lights are the real performance risk, not triangle count.
2. Touch look vs. UI taps conflict if touch-to-mouse emulation is left on.
3. Draw-call fixes may change the look (merging dressing) — needs visual review.
4. No Android device, SDK or JDK 17 here, so M1 cannot be completed and every
   phone claim must stay NOT TESTED until hardware exists.
5. LAN on mobile depends on the LAN work (plan section 15, phases 2-5), which is
   not implemented yet, so M6 is blocked behind it.
6. Heat/battery: a 60 FPS forward-rendered 3D scene on a phone needs a 30 FPS
   option and an FPS cap, plus reduced shadow distance.

### Phase plan (recommended, in order)

- M1: Android SDK/JDK 17 setup check, `export_presets.cfg`, dev APK build.
  Blocked here until the SDK and templates are installed.
- M2: `mobile_input.gd` + touch camera + contextual action buttons + control
  layout settings; keyboard/mouse path untouched.
- M3: mobile UI pass (landscape, safe area, big targets, scroll, compact HUD).
- M4: performance: bake/merge dressing meshes, cap lights, shadow distance,
  quality presets (Low/Balanced/High/Ultra), resolution scale, FPS cap.
- M5: lifecycle (pause/resume/background), audio focus, save on background,
  haptics toggle, control prefs persistence.
- M6: LAN cross-platform (requires the LAN phases first).
- M7: voice on Android (keep current TTS; no local ASR, same honest fallback).
- M8: release APK/AAB + Windows/Linux regression + device matrix.

### Decision: primary orientation

Landscape. The game is a first-person 3D looter with a wide HUD; portrait would
cut the view and stack touch controls over the center. Lock landscape in the
Android preset; keep UI responsive for 16:9, 18:9, 19.5:9 and tablet 4:3.
---

## 17. Visual redesign program — Phase V0 audit and plan (2026-12-11)

> **Status:** audit complete, **no code changed**. Phase V1 is not started and
> waits for approval. Branch for V1+: `feature/freebun-visual` (to be created
> from `main`). Nothing here is committed or pushed.

### 17.0 What was inspected

Files read: `project.godot`, `AGENTS.md`, `plan.md`, `scenes/ui/hud.tscn`,
`scripts/hud.gd`, `scripts/ui_theme.gd`, `scripts/level_dressing.gd`,
`scripts/levels.gd`, `scripts/main_menu.gd`, `scripts/map_select.gd`,
`scripts/hub.gd`, `scripts/museum.gd`, all six `scenes/level/*.tscn` (node and
CSG counts), `scripts/game_manager.gd` (flow and wiring), `scripts/player.gd`
and `scripts/buddy.gd` (draw/prompt paths), `scripts/clay_kit.gd` (character
construction), assets folder (music, SFX, previews).

Screenshots taken from the real game with the player save backed up and restored
afterwards: main menu, shop, museum, and two in-run HUD frames (Toy Attic,
Challenging). Tool folder deleted after the run.

Note: the two images in this request are a **mood board** (industrial rooms,
a rusted double door, a safety door, a toy-monster room, a workshop rig), not a
screenshot of the current game. The current-state judgement below comes from the
frames I captured myself.

### 17.1 Current HUD problems (measured, not guessed)

Geometry from `hud.tscn` at the 1280x720 reference viewport:

| Element | Rect (x, y) | Problem |
|---|---|---|
| `TopLeft` money/quota panel | 20,16 → 330,132 | 310 px wide, 4 stacked lines, fixed size; it is also the main occluder |
| `TimerPanel` | 560,16 → 720,74 | 30 px digits plus 26 px padding; the largest element on screen |
| `PadCompass` | 500,78 → 780,102 | sits 4 px under the timer panel and is partly hidden behind it |
| `Objective` (map + nightly modifier + "Bring $X to the pad") | 280,104 → 1000,130 | crosses the `TopLeft` panel (ends at x 330) and clips its first words |
| `ThreatPanel` / `DifficultyChip` | right edge, y 52-120 | two separate right-aligned texts, no shared container |
| `BuddyPanel` | 20,506 → 300,582 | above the vitals panel, same width, different corner |
| `HPanel` (HP, energy, supplies) | 20,594 → 300,700 | bottom-left stack; the energy bar is the lowest readable element |
| `SubtitlePanel` | 220,612 → 1060,664 | 840 px wide panel drawn **over** the HPanel: in the captured frame it covers the energy bar and the supplies line |
| `Prompt` | 280,568 → 1000,600 | collides with the crouch panel (y 524-560) and the subtitle band |
| `ItemPopup` / `DeliveryPopup` | centered y 136-200 | third and fourth center-stack lines under the objective |
| `CarryPanel` | right, y 588-636 | competes with the subtitle on the right side |

Other real problems visible in the captured frame:

1. **Information collides.** "MAP 5/6 · The Toy Attic · Challenging. Bring $337
   …" is half-swallowed by the money panel; "PAD: 31m" is cut by the timer panel.
2. **Duplicated numbers.** Quota appears as `QUOTA $337` and again inside
   `This run: $0 / $337`; the pad value appears in the popup and in the run bar.
3. **Too many framed boxes.** Six `StyleBoxFlat` panels, 12 px radius, 6 px
   shadow, 88 % opacity, each with its own padding. The frame reads as a
   launcher UI, not as an industrial instrument.
4. **Typography is unowned.** No font file exists; every size is a one-off
   override (11, 12, 13, 14, 15, 16, 18, 19, 20, 22, 24, 30 px). Casing is
   mixed: `MONEY  $418`, `HP  100 / 100`, `MONSTERS  1 / 4`.
5. **Five accents at once**: amber wallet, green HP, cyan energy, teal pad,
   red danger. Each is justified alone; together they flatten the hierarchy.
6. **The centre is not clear.** A 360 px timer plus a compass plus two popup
   lines occupy the upper middle, which is exactly where the player looks for
   loot and monsters.
7. **Fixed pixel offsets.** Only a few nodes are anchored. At 1024x768 or a
   20:9 phone the subtitle (840 px) and the objective (720 px) will clip.
8. **The hands cover the room.** The clay viewmodel fists take roughly the
   lower third of both corners and are the brightest objects on screen.
9. **Edge crowding.** FPS, mic chip, "Light: ON · Esc Pause" and the carry
   panel all sit on the right/bottom edge, the first place a 4:3 or mobile
   safe area cuts.
10. **No hit/feedback language.** Damage is only a red flash; pickups are bare
    text; the pad delivery is a sentence, not a signal.

### 17.2 New identity: "Atmospheric Industrial Comedy-Horror"

Rules the whole art pass follows:

- **Stylised, never photoreal.** Low-poly primitives, flat-ish shading, hand-made
  wobble. Horror comes from light, sound and scale, not from texture detail.
- **One story per room.** Every room gets one prop that explains what happened
  there (spilled crate, taped-up warning, lunch tray on a control desk).
- **Machines are characters.** Gauges twitch, a fan turns, a printer spits a
  line. Two or three of these per map, not twenty.
- **The buddies stay bright.** Bolt and Rusty keep their clay look and stay the
  most saturated, friendliest shapes in the frame; that contrast is the game.

#### Palette (locked for the program)

| Token | Hex | Use |
|---|---|---|
| `steel_dark` | `#23282E` | machine bodies, door frames |
| `steel_mid` | `#3A424A` | panels, cabinets |
| `concrete` | `#6C6A62` | walls, floor slab |
| `rust` | `#8A5638` | pipes, edges, worn metal |
| `oxide_teal` | `#3C7A72` | painted machinery, old signage |
| `amber` | `#F2A93B` | warm practical light, money, actions |
| `warning_yellow` | `#E4C23C` | hazard stripes, indicators |
| `faded_red` | `#B04A40` | danger, emergency, blocked state |
| `screen_cyan` | `#5FD3DC` | CRT screens, gauges **only** |
| `bone` | `#E8E2D2` | text, painted stencil letters |

Budget: **one dominant hue per room**, plus amber practicals, plus cyan only on
screens. Walls stay in the grey/steel band so the amber props and the green pad
read instantly.

#### Materials

- Four shared procedural surface families, reusing the existing
  `SURFACE_STYLES` approach in `level_dressing.gd`: `concrete`, `steel`,
  `painted metal`, `wood/crate`. Tune noise frequency down (0.05 → 0.025) and
  contrast down so the wall stops looking like static (the Toy Attic frame is a
  wall of purple noise).
- Add a cheap grime gradient at the bottom 0.6 m of walls (vertex colour or a
  second darker mesh strip) instead of new textures.
- Keep 128 px albedo plus 96 px normal maps, generated once per session and
  shared; no new image files needed for V1/V2.
- Emissive is reserved for screens, gauge needles, indicators and the pad ring.

#### Lighting

- One key light per room (the ceiling fixture) plus 1-2 practicals (sconce,
  desk lamp, CRT glow). Target **≤ 9 omni per map on desktop, ≤ 6 in the mobile
  preset** (today: 9 on Storage, 22 on Pyramid).
- Only the key light casts shadows, and only on High. Props and characters keep
  `cast_shadow = off` where they already are.
- Flicker is scripted on **one or two fixtures per map** (0.5-2 s random dips,
  reduced-motion setting disables it), not on every lamp.
- Add a fog volume-free depth cue: slightly warmer light near the pad, cooler
  light in corridors. Cheap, readable navigation.

#### Shape language and signage

- Chamfered blocks, rivet bands, pipe runs with elbows, cable trays, vent
  grilles, hazard-stripe strips at door thresholds, stencil room numbers.
- Three reusable sign textures per map: `EXIT`, `DANGER — MACHINERY`,
  `ROOM 03`. Drawn once into an atlas at startup; `Label3D` is only used for
  the small room number.
- Keep every doorway at the current 2 m width; door frames must not narrow the
  opening (cart collision is 1.0 x 2.0 m).

### 17.3 The 3D Preparation Hub (replaces the full-screen 2D hub)

Concept: a small, warm, still-working workshop under the facility. One floor,
about 30 x 22 m, 4.2 m ceiling, no monsters, no timer, no stamina drain.

Layout, walking clockwise from the entrance:

1. **Entrance / departure bay** (south): roller door, floor stencils, a
   departure gate with the map board beside it and a big amber "START RUN"
   lever. This is the spawn point every visit.
2. **Shop counter** (west): a cage-front counter with a ledger, a bell and the
   vending cabinet behind it. Interact → the existing `shop.tscn`.
3. **Infirmary** (west-north): medical cabinet with a red cross lamp, gurney,
   supply drawers. Interact → hub supplies bought at the `infirmary` station.
4. **Charging bay** (north): industrial charger with thick cable, analog
   ammeter and a humming coil. Interact → `charging` supplies.
5. **Upgrade workshop** (east): drill press, tool wall, half-built cart wheel.
   Interact → the existing upgrade shop (same `UpgradeShop` screen).
6. **Museum wall** (east-south): six lit vitrines, each showing a real 3D prop
   scaled down, with an empty plinth for uncollected types. Interact with a
   vitrine → existing museum screen opened on that shelf.
7. **Mission planning table** (centre): a big map board with the six map
   previews pinned to it and a desk lamp. Interact → `map_select.tscn`.
8. **Buddy corner** (south-east): two beanbags, a radio, a stack of borrowed
   loot. Bolt and Rusty idle there (existing `buddy.tscn` with `process_mode`
   limited, FOLLOW disabled, `idle` animation). Interact → `chat_box.tscn`.
9. **Storage nook** (north-east): crates and shelves as a visual landmark and
   a place for the cart parked against the wall.

Technical:

- New files: `scenes/hub/hub_world.tscn`, `scripts/hub_world.gd`,
  `scenes/props/station.tscn`, `scripts/station.gd`, plus a shared
  `interactable.gd` (used by doors and stations).
- The hub reuses `player.gd` in a `HUB` mode: no grabber, no flashlight needed,
  no damage, mouse capture on, Esc opens the pause menu.
- **No new economy.** Stations call the same signals in `game_manager.gd`
  (`_on_hub_*`, `buy_requested`, `map_chosen`) and the same `Supplies`,
  `Upgrades`, museum data and save keys. The 2D panels stay as station
  interfaces so nothing is duplicated.
- Re-entry: entering the hub from menu, results or pause always spawns the
  player at the entrance facing the departure gate.
- Atmosphere: room-tone loop, one turning fan, a relay clunk every 8-20 s, a
  CRT showing a fake status page, one flickering fluorescent tube.
- Cost target: ≤ 220 draw calls, 2 shadow-casting lights, no particles except a
  small steam puff at the boiler pipe.

### 17.4 Interactive door system

Reusable scene: `scenes/props/door.tscn`, script `scripts/door.gd`
(`class_name Door`). One scene, exports decide the variant.

| Export | Values |
|---|---|
| `door_type` | `SLIDING`, `HEAVY`, `HINGED`, `AUTO`, `POWERED`, `EMERGENCY`, `LOCKED` |
| `open_time` / `close_time` | 0.5-1.6 s |
| `auto_close` / `hold_time` | bool / 0-6 s |
| `starts_open` | bool |
| `requires_power` | bool (a map switch or generator flag) |
| `required_flag` | String (mission condition, e.g. `quota_ready`) |
| `key_id` | String (empty = no key) |
| `allow_bots` | bool (default true) |
| `detect_radius` | proximity for AUTO |

States: `CLOSED`, `OPENING`, `OPEN`, `CLOSING`, `BLOCKED`, `LOCKED`.
One `_set_state()` function drives the mesh transform (tween, or an
`AnimationPlayer` clip), the indicator colour and the collision. Repeated
requests are ignored by state, never queued twice.

Required behaviours (each one gets a test in V2):

- **No trapping.** An `Area3D` in front of the leaf watches player, buddies and
  cart. If a body is inside the sweep while closing, the door reverses. A hard
  safety: if any body overlaps the leaf, the leaf's collision is disabled for
  the rest of the cycle.
- **No ghost wall when open.** The `StaticBody3D` shape is disabled
  (`set_deferred`) once the door is 90 % open and re-enabled at 10 % closed.
- **Interrupt safe.** Opening while closing reverses from the current position;
  the state machine never desyncs the mesh from the collider.
- **Prompts.** `E  Open door` / `E  Close door` / `Locked — needs power` /
  `Sealed — clear the quota first`, drawn by the HUD prompt slot.
- **Audio.** Three new `Sfx` names: `door_slide`, `door_servo`, `door_latch`
  (synthesised like the existing SFX or added as CC0 files with CREDITS
  entries).
- **Bots.** Doors sit in the existing 2 m doorways, so `NavRoute` keeps working.
  A buddy within 2.5 m of a closed, unlocked door calls `request_open()`; a
  locked door makes the buddy re-route to the next doorway. Doorways used by
  loot paths stay `allow_bots = true`.
- **Cart.** The leaf never narrows the 2 m opening; a heavy door needs 1.2 s and
  the cart waits only if the player waits.
- **Multiplayer-ready.** `Door.state` is only changed through `request_*`
  functions that a future `Net` autoload can replicate. No animation state is
  read on clients.
- **One door = 1-2 meshes, 1 collision box, 1 tween, 0 shadow casters.**

Placement plan: doors **do not** replace the current doorways in V2. V2 puts
4 doors in `level_01` behind an export flag `doors_enabled = false` so the
existing run is byte-for-byte the same until approved. V6 rolls the system out
map by map, with the locked variants used only on side rooms that contain no
required loot.

### 17.5 Map-by-map visual direction (V6, gameplay untouched)

| Map | Identity | Palette anchor | Signature props | Door mix |
|---|---|---|---|---|
| The Storage | Working warehouse, still shipping pallets | steel + amber | pallet stacks, forklift with a flat tyre, shipping manifest board | 2 sliding, 1 hinged |
| Cold Storage | Freezer hall, frosted steel | pale cyan + white | frost on crates, hanging meat hooks, ice fog on the floor, compressor with a spinning fan | 1 heavy, 1 sliding, 1 emergency |
| The Vault | Bank vault wing gone wrong | oxide teal + brass | round vault door (already exists), deposit boxes, bank counter, alarm bell | 1 powered, 1 heavy, 1 locked |
| The Boiler Room | Live steam plant | rust + faded red | boiler tanks, gauge wall, coal chute, steam vent, pressure alarm | 2 heavy, 1 sliding |
| The Toy Attic | Playroom run by machines | violet dusk + toy colours | toy conveyor, claw machine, nursery lamp, doll shelves | 1 hinged, 1 auto, 1 locked |
| The Pyramid | Tomb retrofitted with industry | sandstone + gold + cyan | crate stacks on sand, scaffolding, site lamps, cable runs over glyphs | 1 heavy (sealed), 1 emergency, 2 sliding |

Per map: 3 story props, 6-9 lights, 8-10 doors total (including the current
openings), one flickering fixture, one moving machine, one ambient loop.
Nothing touches loot placement, monster counts, pad position, time limits or the
wall skeleton.

### 17.6 Performance and platform

- Desktop budget per map: **≤ 550 draw calls, ≤ 70k triangles, ≤ 12 omni
  lights, 1 shadow-casting light, ≤ 22 MB textures.** Mobile preset: ≤ 350
  draw calls, ≤ 6 omni, shadows off, 30/60 FPS cap.
- Today's baseline (measured headless, desktop CPU): Storage 500 meshes /
  34,428 tris / 9 omni; Pyramid 1,028 meshes / 65,980 tris / 22 omni. Doors and
  new props must come **out of** this budget, not on top of it.
- Actions that pay for the new props:
  - Merge static dressing into chunked `ArrayMesh` per room (target 4-6 meshes
    per room instead of ~80), keeping materials shared.
  - `MultiMeshInstance3D` for repeated crates, barrels and rivets.
  - Replace per-level CSG walls with merged meshes at V6 (CSG rebuild is the
    load-time cost here).
  - Hide dressing behind the player's room with `VisibleOnScreenNotifier3D`
    or distance culling, not with physics.
- Doors are transform-animated meshes with a toggled collider: no extra physics
  bodies moving each frame.
- No SSAO, SDFGI, volumetric fog or screen-space reflections. `gl_compatibility`
  stays; all new shaders must run on the Compatibility renderer and on WebGL2.
- Mobile: every new UI panel must survive 20:9 and a safe area, every texture
  must stay ≤ 256 px, touch targets ≥ 44 px. Do not assume desktop frame times.
- New assets: allow CC0/OFL files only, logged in `assets/CREDITS.md`.

### 17.7 Implementation order and acceptance

| Phase | Scope | Key files | Acceptance |
|---|---|---|---|
| **V0** | This audit and plan | `plan.md` §17 | Documented, no code changed |
| **V1** | Design tokens + HUD rebuild | `scripts/ui_theme.gd`, `scripts/hud.gd`, `scenes/ui/hud.tscn`, new `scripts/ui_tokens.gd` | No overlap at 1280x720, 1920x1080, 1024x768, 20:9; every current HUD API still called; screenshots attached |
| **V2** | Materials + door system | `scripts/door.gd`, `scenes/props/door.tscn`, `scripts/interactable.gd`, `level_dressing.gd`, `level_01.tscn` (flagged) | All 6 states, 3 interruption cases, cart pass-through, bot pass-through, no trap; one map only |
| **V3** | 3D hub | `scenes/hub/hub_world.tscn`, `scripts/hub_world.gd`, `scripts/station.gd`, `game_manager.gd` wiring | Walk in, use all 7 stations, close interface returns to walking, no duplicate economy, save unchanged |
| **V4** | Main menu + map selection | `scenes/ui/main_menu.tscn`, `scripts/main_menu.gd`, `map_select.gd/.tscn` | Working buttons, live 3D background, six cards with preview/name/description/difficulty/time/loot |
| **V5** | Shop, museum, results | `scenes/ui/{shop,museum,run_end}.tscn` and scripts | Same signals, same money/museum math, new presentation |
| **V6** | Map pass, one map per approval | level scenes + `level_dressing.gd` + new props | Loot, monsters, pad, timers unchanged; frame budget met; camera walkthrough per map |
| **V7** | QA + optimization | all of the above | Honest test report; desktop measured; mobile marked as simulated or NOT TESTED |

Phase gates: each phase ends with a screenshot set, a headless regression run
(save backed up and restored), and a STOP for approval.

### 17.8 Risks

1. **HUD API surface.** `hud.gd` exposes ~20 methods called from
   `game_manager.gd` and `player.gd`; the rebuild must keep every signature or
   fix all callers in the same change.
2. **Doors vs. bots.** `NavRoute` assumes open 2 m gaps. Doors must open for
   buddies or routing must know closed doors, or deliveries stall.
3. **Doors vs. cart.** The cart already fights the 2 m jambs; a leaf that
   narrows the opening will make it worse.
4. **Draw calls.** Adding props and doors without merging dressing will make
   the Pyramid worse on mobile.
5. **Hub scope.** A 3D hub is the largest single phase; each station must call
   existing logic, or the economy forks.
6. **Save safety.** Hub purchases must keep using the current save path and
   `.bak` copy; any test must back up and restore the save.
7. **Visual regressions.** The game is currently playable; a fog or light pass
   can make loot unreadable. Contrast checks per map are part of V6.

### 17.9 Decisions needed before V1

1. Keep the existing 2D shop/hub/museum screens **as the station interfaces**
   inside the 3D hub (recommended), or build new in-world panels?
2. Should locked/powered doors ever gate loot, or stay decorative plus side-room
   only (recommended: side rooms only, so difficulty does not change)?
3. Ambient audio: allow a few CC0 loops in `assets/audio/ambient` (logged in
   CREDITS), or synth-only like `sfx.gd`?
4. Typography: add one OFL technical sans + one stencil display font
   (recommended), or keep the built-in font?
5. Reduce the clay viewmodel size by ~25 % in V1 (pure visual change)?
6. Branch name `feature/freebun-visual` off `main` — confirm.
---

## 18. Android export foundation — Phase M1 result (2026-12-11)

> **Status:** the toolchain is installed, `export_presets.cfg` exists, and a
> signed development APK builds. **No phone was involved**; nothing was
> installed or started on Android hardware.

### Installed (all on D:, because C: has under 1 GB free)

| Part | Location | Version |
|---|---|---|
| Android SDK | `D:\Android\sdk` | cmdline-tools latest, platform-tools 37.0.3, build-tools 34.0.0, platforms;android-34 |
| JDK | `D:\Android\jdk17\jdk-17.0.21.1+2` | Temurin 17.0.21.1+2 |
| Export templates | `D:\GodotData\export_templates\4.7.2.stable` | 4.7.2.stable |
| Templates link | `%APPDATA%\Godot\export_templates` | junction to the D: folder |
| APK output | `build/android/freebun-dev.apk` | 32.97 MB, signed debug |

System Java 25 is still installed and still unsupported by the Android tools, so
the build commands set `JAVA_HOME` to the JDK 17 folder. The editor settings
`export/android/android_sdk_path` and `export/android/java_sdk_path` point at the
D: folders.

### Export preset

`export_presets.cfg`, preset name `Android`:

- package `com.freebun.game`, version name `0.1.0`, version code `1`
- `arm64-v8a` only; no 32-bit or x86 ABIs
- `gradle_build/use_gradle_build=false` (prebuilt template, no Gradle, no NDK)
- APK format, signed with the auto-generated debug keystore
- landscape via `display/window/handheld/orientation=0` in `project.godot`

Two problems found and fixed during the first attempt:

1. Min/target SDK overrides are only allowed with a Gradle build. The preset now
   uses Godot's defaults: **min SDK 24, target SDK 36**. The earlier plan line
   that said "target 34" needs a Gradle build; see section 16.
2. Android export needs `rendering/textures/vram_compression/import_etc2_astc=true`.
   It is now on in `project.godot` (imports ETC2/ASTC variants for every
   texture; desktop is unaffected at runtime).

### Night rewards and the night 7 balance pass

`scripts/unlocks.gd` gives every night one permanent reward on its first clear:
a unique museum exhibit plus one extra (a prep-hub perk, a shop item, or a new
night modifier). `tests/unlock_probe.gd` clears night 1 with real input and
checks the run summary names the unlock, the museum and shop show it, the
`[unlocks]` section is in `save.cfg`, and a reload of `main.tscn` brings the
perk back without granting it twice.

`tests/balance_probe.gd` measures what a competent run can bank: real movement,
real grab, best value per metre, extraction disabled so the run cannot end
early. It counts value as each body lands (after the night rule's wilt), which
is what the pad pays.

| night | capacity, monsters stripped | capacity, crew live | clock used | quota | headroom |
|---|---|---|---|---|---|
| 7 The Flooded Archive | $810 | $460 (14 deaths) | 169 s / 258 s of 600 s | $628 (`quota` 1.30) | +29% / -27% |
| 8 The Greenhouse | $824 (earlier run) | $924 (0 deaths) | 114 s of 600 s | $627 (unchanged) | +47% |

**Corrected.** The first pass set night 7 to $845 (`quota` 1.75) from a single
run that banked $1,094 of a 21-body, $1,170 map. That run does not reproduce:
the shipped night 7 has 17 bodies, and the same probe now banks $810 with the
crew stripped and $460 with the crew live. At the probe's default 8x clock the
number collapses much further ($20) because the accelerated physics step turns
every carried-loot scrape into a 0.5 integrity hit, so 8x measures the
timescale, not the night. The 3x runs above are the ones this quota is set
from. $845 was therefore above the no-monster ceiling, never mind the live one.
$628 keeps a real margin on the ceiling and stays 63% of the map's value.

Night 8 is left alone: with the crew live it banks $924 against $627, a 47%
headroom, and its wilt still makes hoarding to the last minute a losing plan.
Nights 1-6 were spot-checked at 8x and their numbers ($165, $185, $65, $190,
$70, $0 against quotas of $90-$371) are bot-limited rather than night-limited -
the scripted loop spends most of its clock dragging loot into walls at 8x - so
nothing was retuned there.

### Verified

- `apksigner verify --verbose`: the APK verifies with signature schemes v2 and v3.
- `aapt2 dump badging`: `package name='com.freebun.game'`, `versionCode='1'`,
  `versionName='0.1.0'`, `sdkVersion:'24'`, `targetSdkVersion:'36'`,
  label `FreeBun`.
- `AndroidManifest.xml`: `screenOrientation=0` (landscape).
- APK contents: only `lib/arm64-v8a/libc++_shared.so` and
  `lib/arm64-v8a/libgodot_android.so`.
- Desktop regression after the settings change: project imports clean, a 40 s
  headless run printed no errors or warnings, save backed up and restored.

### NOT tested

- Installing or starting the APK on a phone or tablet.
- Touch controls, safe areas, heat, battery, real frame rate, audio focus,
  pause/resume, save path on Android.
- Any AAB / store path, release-key signing, or versioning beyond this debug
  build.

### Next (Phase M2, needs approval)

Touch input layer (`mobile_input.gd`, touch camera, contextual actions), a mobile
HUD pass, then performance presets. M2 also wants a real device; none is
connected here, so its acceptance must be "builds and starts", not "plays on
Android".


## Night ladder (2026-12-18)

The six maps are now the six nights of a ladder instead of six interchangeable
maps: each one carries a rule that changes how the run plays (lighter quota,
fragile loot, a delivery alarm, steam noise, faster monsters, early waves), an
optional contract worth cash, and a pressure curve that releases another monster
at half the quota and pays a final-haul bonus from 85%. Fast back-to-back
deliveries chain for extra cash, win streaks pay a percentage, and clearing the
last night pays a ladder bonus before the ladder restarts with the grown quota.

Data lives in `Levels.DEFS` (`rule`, `contract`); behaviour lives in
`scripts/night_director.gd`; `game_manager` only wires it, folds the rule into
the run plan and pays the result. Verified by `tests/night_smoke.gd` against the
real main scene, including a real grab, carry and deposit.

### Night 7 - The Flooded Archive (2026-12-18)

A seventh map appended to the ladder (old save indices untouched). Same wall
skeleton, new identity: teal underwater palette and fog, extraction pad in the
south-east corner so the carry crosses the whole map, loot re-arranged to the
west and north, two new pillars splitting the middle walkway into a fast lane
and a safe lane, three new monsters and moved hide spots. Rule "Deep Water":
fragile loot and a long carry for +25% pay; contract: 2 statues, +$150.
Verified in engine: rule loads, pad at (16, 0, 12), 17 loot, 3 monsters, the
objective completes and clearing it restarts the ladder.


## 19. Audio layer (2026-12-19)

The game had music and a handful of one-shot SFX but no sound design: nothing
told you where the pad was, nothing told you a monster was behind you, and the
room was silent between cues.

- `tools/make_audio.py` (Python 3, stdlib only) generates every new sound, so the
  audio layer is original and reproducible. 39 WAVs, ~2 MB.
- Buses: Master / Music / Ambient / SFX / UI / Monster (`default_bus_layout.tres`),
  with an Ambience slider next to Music and SFX in Settings and the pause menu.
- `AudioDirector` runs the bed (drone + sub pulse, thinned in the last minute),
  the pad hum (3D, louder as you close in), the heartbeat
  (proximity x carried value) and the start/success/failure/final-minute stings.
- `MonsterVoice` gives every monster positional breathing and growls; a cue
  ducks the ambient bed so the threat is never buried.
- Footsteps are distance-driven for the player and both buddies, with a heavier
  set while carrying; grabs, drops and pad payouts scale with the loot.
- Verified with `tests/audio_probe.gd` under a real audio driver: per-bus
  AudioServer peak/RMS readings are non-zero at every moment they should be
  (walk, grab, deposit, monster close, last minute, stings, menu).

## 20. Monster tension and the night 7 route split (2026-12-19)

### Value hunter

The roster is unchanged; one monster per night is given a different job. In
`game_manager._assign_monster_roles()` the first watcher becomes
`Monster.Role.STALKER` and the second becomes `Role.PATROLLER`, with a
`tension` value taken from the night index (0 on night 1, 1 on night 8).

The hunter smells what the player is carrying (`loot.get_value()`) and only
moves once that clears a per-night threshold:

| | night 1 | night 8 |
|---|---|---|
| wakes on | $160+ | $60+ |
| smell range | 9 m | 19 m |
| reaction window | 2.6 s | 1.0 s |
| stalk speed | 2.9 m/s | 4.4 m/s |

The telegraph is the existing audio layer plus a gold light: it stops, rears
up, `MonsterVoice.interest()` speeds and raises its breathing, its eyes light
up, the ambient bed ducks and Bolt shouts a warning. It cannot outrun a walking
player (4.4 < 5.0), and reaching you knocks the loot out of your hands for
18 hp rather than killing you. The moment the value is gone, banked or dropped,
it loses interest and goes back to wandering. It follows the player only: a
buddy carrying loot is not hunted, because a hunted buddy just runs and that
reads as broken AI, not as pressure.

The patroller walks a fixed circuit through the room's doorways with a lamp on
its face: predictable, so timing it is a skill.

### Night 7 route split

`scripts/lane_split.gd` on the `LaneSplit` node builds the readable split from
procedural geometry only (no collision, so the baked navmesh is untouched):

- the divider pillar is 3.7 m long instead of 5 m, so the alley beside it is a
  real 2.15 m route and the sweep south of it is 3.65 m wide
- the sweep: three amber wall lamps, painted walkway with edge lines and
  chevrons running to the pad, sconces on the south wall
- the alley: one low cold lamp on a wet floor strip, a drain channel, water on
  the divider's north face, hazard chevrons across both mouths
- the divider is the signpost: warm painted face on the pad side, dark face
  with a hazard band on the alley side, both bands repeated on its west face

Geometry friction from `tests/lane_probe.gd`:

- east doorway 2.0 m -> 2.75 m (`SouthRowC`/`SouthRowD`)
- `Crate1` (-11, 10) -> (-10.2, 12.6): off the spawn -> west door line
- `Crate3` (0, 5.5) -> (-4.6, 5.6): out of the centre doorway approach
- `HideMid` (12, 3.5) -> (10.4, 3.6): off the x = 13 lane
- `Loot1` (12.1, 8.6) -> (9.6, 11.2): out of the east doorway throat

`tests/lane_probe.gd`'s buddy check now measures whether a buddy closes the
distance over two seconds instead of its distance at the instant the run ends:
a buddy carrying loot to the pad is late, not trapped.

### Night rewards and the night 7 balance pass

`scripts/unlocks.gd` gives every night one permanent reward on its first clear:
a unique museum exhibit plus one extra (a prep-hub perk, a shop item, or a new
night modifier). `tests/unlock_probe.gd` clears night 1 with real input and
checks the run summary names the unlock, the museum and shop show it, the
`[unlocks]` section is in `save.cfg`, and a reload of `main.tscn` brings the
perk back without granting it twice.

`tests/balance_probe.gd` measures what a competent run can bank: real movement,
real grab, best value per metre, extraction disabled so the run cannot end
early. It counts value as each body lands (after the night rule's wilt), which
is what the pad pays.

| night | capacity, monsters stripped | capacity, crew live | clock used | quota | headroom |
|---|---|---|---|---|---|
| 7 The Flooded Archive | $810 | $460 (14 deaths) | 169 s / 258 s of 600 s | $628 (`quota` 1.30) | +29% / -27% |
| 8 The Greenhouse | $824 (earlier run) | $924 (0 deaths) | 114 s of 600 s | $627 (unchanged) | +47% |

**Corrected.** The first pass set night 7 to $845 (`quota` 1.75) from a single
run that banked $1,094 of a 21-body, $1,170 map. That run does not reproduce:
the shipped night 7 has 17 bodies, and the same probe now banks $810 with the
crew stripped and $460 with the crew live. At the probe's default 8x clock the
number collapses much further ($20) because the accelerated physics step turns
every carried-loot scrape into a 0.5 integrity hit, so 8x measures the
timescale, not the night. The 3x runs above are the ones this quota is set
from. $845 was therefore above the no-monster ceiling, never mind the live one.
$628 keeps a real margin on the ceiling and stays 63% of the map's value.

Night 8 is left alone: with the crew live it banks $924 against $627, a 47%
headroom, and its wilt still makes hoarding to the last minute a losing plan.
Nights 1-6 were spot-checked at 8x and their numbers ($165, $185, $65, $190,
$70, $0 against quotas of $90-$371) are bot-limited rather than night-limited -
the scripted loop spends most of its clock dragging loot into walls at 8x - so
nothing was retuned there.

### Verified

- `tests/monster_tension_probe.gd`: 13/13, including idle when empty handed,
  alert -> hunt in exactly one reaction window with 0.00 m of movement during
  the telegraph, a hit that knocks the statue loose (100 -> 82 hp), and a
  return to wandering after the loot is banked.
- `tests/route_probe.gd`: 10/10, including a carried statue walked through the
  east doorway in 1.3 s with integrity 1.00 before and after.
- `tests/audio_probe.gd`: 13/13. `tests/level_08_probe.gd`: OK.
- `tests/lane_probe.gd` phase 3: OK (safe lane reaches the pad, both buddies
  follow). Phase 0 still fails, as it did on the untouched base tree.
- Import clean, Windows export succeeds with the 4.7.2 template.

## 21. Endless mode (2026-12-19)

The mode after the ladder. It opens when the eight-night ladder is finished and
it is the last of the four features in this expansion (museum, contracts, crew,
endless).

### What it is

- **A generated floor, not one of the eight.** `scripts/endless_layout.gd` builds
  a floor as data first: a grid of rooms (3x3 at cycle 1, 4x3 from cycle 3, 4x4
  from cycle 6), joined by doorways from a spanning tree plus a few extra links
  so the floor has loops instead of being a maze. `scripts/endless_level.gd`
  turns that data into the game's own kit: the same CSG blockout walls, the same
  loot scenes, the same monster scene, the same extraction pad and hide crates.
  Only the arrangement is new.
- **Difficulty climbs with depth.** `Endless.plan_for()` is the single place a
  cycle's numbers are decided; the HUD, the quota and the run summary all read
  the same dictionary. Quota is a share of the floor's own value (42% at cycle 1,
  +2 points per cycle, capped at 62%), the clock shrinks 12 s per cycle down to a
  300 s floor, monsters go 2 -> 8, monster sight caps at x1.6 and speed at x1.35,
  waves tighten to x0.55, and every piece of loot is worth 15% more per cycle.
  Nothing in the curve is unbounded, so it gets hard without becoming a cliff.
- **The record is the goal.** Deepest cycle reached and the best single run,
  shown on the endless entry button in the title screen and the prep hub, and on
  the run summary. Beating it is called out on the summary card ("NEW BEST")
  with the gold border; a shorter run is compared against it instead ("Best:
  cycle 3 ... Last run: cycle 2").
- **A run ends somewhere and says so.** The run ends when a cycle's clock runs
  out or when the player banks what is on the pad with G. The summary shows the
  cycle reached, what the run banked, whether it beat the record, and "Go Again".
- **The floor is built lazily.** `main.tscn` gains no nodes at all; the generated
  level is created in `game_manager._spawn_endless_level()`, which only runs when
  an endless run starts. A ladder run, the menu, the museum and the board pay
  nothing for the mode.

### Money and experience: the decision

- **Money goes into the same wallet**, and it is banked the moment a cycle is
  cleared rather than at the end of the run: a cleared cycle is real extraction,
  so it is paid and saved immediately. A cycle that fails pays nothing unless the
  player banks it with G on the pad. The Bun Idol (+10%/level) applies, as it
  does everywhere else.
- **Crew experience is earned in endless** the same way as in a ladder run:
  deliveries and jobs pay as they happen, a cleared cycle pays the `run_won`
  award, and the cycle that ends the run pays `run_lost`.
- **No night rewards and no ladder progress.** Unlocks are tied to a night's
  exhibit, and the ladder's quota and `level_index` are not touched, so an
  endless run cannot skip a night or inflate the ladder's quota.

### Save

`[endless]` is a versioned section (`version`, `unlocked`, `best_cycle`,
`best_earned`, `runs`, `last_cycle`, `last_earned`, `migrated`). An older save
has no section: the one-time migration derives `unlocked` from the Night 8 reward
(`harvest_crown`) and leaves the record empty, because he has not played a run
yet. The migration is marked done so it can never run twice, and no existing key
is rewritten.

### Verified

- `tests/endless_probe.gd`: see the run log in the change report. It covers the
  lock, the unlock through a real Night 8 clear, generation determinism and
  difference across seeds, room reachability, the per-cycle curve printed out,
  a real run through three cycles on three different floors, the record being
  written and compared, and the ladder/museum/contracts/crew still intact.
- The full probe sweep, the import, the Windows export and the exported build
  are re-run on the final tree (see the report for RESULT lines).


## 2026-12-19 - Horror slice 1: monsters that sense differently

- The ladder no longer reuses two jobs. `scripts/night_cast.gd` gives every night
  its own cast, and the cast changes the *kind* of threat rather than its speed:
  1 sight+sound, 2 sight+sound with a longer ear, 3 +value hunter,
  4 +patroller and brute, 5 +swarm, 6 +mimic, 7 the three that punish a full
  haul (still exactly three bodies, so the measured $628 night-7 quota stands),
  8 everything at once.
- Four new behaviours, each with a readable tell and a real counter:
  listener (blind, sound only, beaten by standing still), brute (blind, charges
  the last loud noise in a line it cannot correct, beaten by a thrown box or a
  sidestep), swarm (short sight with a shared alarm, beaten by cover and hiding),
  mimic (a crew droid silhouette that never answers an order).
- The player now makes footstep noise, which is what makes the listener fair.
- Monsters stopped being characters: no name tags, no emote text, no dance, no
  catchlight. New silhouettes for the brute, the swarm and the mimic, and every
  body pushed dark and rough.
- One positional audio signature per role on the Monster bus.
- Verified: `monster_tension_probe` (15 original checks + 12 new ones, RESULT OK),
  audio / route / level_08 / lane / unlock / museum / contract / buddy / endless
  all RESULT OK, Windows export with the official 4.7.2 template succeeds, and a
  Linux export of the same project runs 900 frames headless with no script error.
- Not done here: the horror decor and palette pass (slice 2), and a portrait
  framing fix in `tests/horror_shot.gd` for the small crawlers.

## Slice 2 - procedural loot and the horror look (2026-12-19)

- Loot is generated per run: `scripts/loot_forge.gd` plans a night's floor from a
  seed (family, silhouette, size, colourway, wear, value, mass, break speed) and
  `scripts/loot_kit.gd` builds it as one merged mesh per object. The scene's loot
  nodes are slots; the bodies are built in `_spawn_level()` only.
- Placement: shelf bays, bench tops, under the bench, corners and a floor grid,
  each candidate checked clear of walls, props, doorways, the pad and the other
  loot, and not boxed in. Same seed = same floor; a new run = a new arrangement.
- The named anchor types stay put, so the contract board, the museum's small-finds
  shelves and the quota keep working; a night's floor value is calibrated to +5%
  of the hand-placed baseline (inside a 6% band). `tests/loot_report.tscn` prints
  before/after per night.
- The look: exported colours graded cold and dim, fewer and tighter motivated
  lights with dead fixtures between them, depth fog, and an abandoned-building
  dress (grime, stains, pipes, cables, chains, debris, collapsed shelving, wall
  marks). The same grade is applied to generated endless floors.
- Probes: all ten green (audio, monster_tension, route, level_08, lane, unlock,
  museum, contract, buddy, endless). Import at zero script errors. Windows export
  with the official 4.7.2 template builds; the Linux export of the same tree runs
  headless clean.

## Repo refresh, icon and downloadable Windows build (2026-12-19)

- New original app icon: clay bunny hugging a golden scarab, baked to `icon.png`
  (512), `assets/branding/FreeBun_icon_1024.png` and a multi-size
  `assets/branding/freebun.ico` (16/32/48/64/128/256). The Windows export preset
  embeds the `.ico` via `application/modify_resources` and writes
  `build/windows/FreeBun.exe`; the extracted exe icon was checked.
- Export presets now exclude `tmp/*,build/*,*.patch,feature_profiles/*` so local
  scratch harnesses never ship inside the pck.
- README rewritten around a one-click Windows download (GitHub Release asset
  `FreeBun-windows-x64.zip`, portable `FreeBun/FreeBun.exe` + `README.txt`),
  with updated features, eight nights, monster cast, controls and new captures.
- Screenshots refreshed in `assets/screenshots/` (`menu`, `storage`,
  `storage_pad`, `pyramid`, `archive`, `greenhouse` JPGs, 1280x720) and map
  previews refreshed as 400x225 `assets/previews/map_1..8.png`.
- `.gitignore` now covers `tmp/`, `*.patch`, `__pycache__/`, `*.pyc` and
  `vibe_images/`; compiled `make_audio` cache was dropped from the index.
- Probe fixes kept in the tree: `monster_tension_probe.gd` clears the cast and
  the wave queue before the listener check (a released Collector was polluting
  the sense test); `guide_probe.gd` seeds beat timers instead of racing wall
  clock; windowed capture harnesses force a 1280x720 window and unpause before
  capture.
- Verified on the final tree: `--import` zero errors; `monster_tension_probe`
  RESULT OK; `guide_probe` RESULT OK (0 failures); 2400-frame headless run zero
  script errors (only the known benign exit leak); Windows release export boots
  headless clean; exported exe icon extracted and checked. Feel of the new
  look, audio and pacing still needs a human playtest.

## Night events release (2026-12-19)

- Applied the night-events patch on top of the horror round: `night_events.gd`
  (pool + seeded draw from night, attempt and day) and `night_event_runner.gd`
  (the live rows: lights, pad, crew, echo, fold, rise, clock, harvest) replace
  the old date-seeded daily modifier. Night 1 is always quiet and the draw is
  shown on the title screen, the run-start card and the night chip.
- `tests/night_event_probe.tscn` passes all checks (pool, distribution, replay,
  gates, every row live, a win with the pad shutting). Its default screenshot
  folder now uses `user://night_event_shots` so Windows headless runs print no
  `/tmp` directory error.
- Release build refreshed: `build/windows/FreeBun.exe` exported with the new
  icon and the night-events code, packed as `FreeBun-windows-x64.zip` for the
  GitHub Release; README already points at the latest release asset.
- Verified on the final tree: import zero errors, `night_event_probe` RESULT OK,
  regression probes (guide, monster_tension, onboarding, buddy, contract,
  endless, route, level_08, museum, unlock, audio, lane) all OK, 2400-frame
  headless run zero script errors, exported exe boots headless.


## 7.18 Crew round: buddies that actually deliver (2026-12-20)

The round opened with a question, not a feature: `buddy_probe` had a check
reading "the buddy really carried the box to the pad", it failed, and it failed
on a clean 4f6d48b as well as after the feel round. Was the probe wrong, or was
the game?

### The answer

A buddy can fetch, carry and deliver, and the numbers move. Driven through the
real input action on a real night: pad value 0 -> 40, run quota 90, haul chain
0 -> 1 -> 2, Bolt's crew XP 0 -> 12, night contract 2/2, $166 banked at the pad.
The probe was right that something was broken; it was wrong about what.

### The bug (fixed)

A buddy that picks a box up while standing on a prop - a bench top, a crate, a
fallen shelf - was frozen for the rest of the night. He stayed in CARRY with the
box in his hands, the pad 30-40 m away, and did not move for 30 s at a time.
Three causes stacked:

1. `_move_along_route` ran out of navmesh step and of waypoint route, then set
   velocity to zero and stood there with a destination still to reach.
2. `_update_progress` only counted a body as stuck at 0.5 m/s or more, so a body
   standing perfectly still was invisible to it: no sidestep, no nudge, ever.
3. `_recover_nudge` teleported the body to the nearest navmesh point but kept
   his own height, which put him back on the same bench.

Fixed in `scripts/buddy.gd`: `_off_ground()`/`_step_onto_ground()` step a buddy
with a job down onto the navmesh after 1.2 s above the floor; the route-exhausted
fallback steps back onto the ground instead of standing; the nudge adopts the
navmesh height; the stuck detector also catches "wants to move, velocity zero".
Bench-top case: delivered in 990 frames. Floor case: 540 frames.

### Failure is the buddy's, and it is said out loud

A job that makes no real progress for 12 s is handed back: he puts the thing
down, says why ("I'm stuck with the box. Take it, boss - I can't get it
through."), and comes back. The 28 m leash is *not* a failure: he returns
silently, because a buddy who barks every time he wanders too far is noise.

### The crew panel

Each buddy gets a row: a drawn pip (shape *and* colour, so it reads without
colour: dot at your back, arrow going for something, square carrying, plus
helping, ring guarding, bolt making noise, arrow back backing off, cross out of
the night), name and level, what he is doing and why, the distance that matters
("17 m", or "out 14s" when the number is a countdown), and the experience bar.
The right-hand slot always means one thing: a distance, or a countdown that says
so. The bar always means one thing: experience. The panel counts who is on the
floor and turns red when one of them is not.

### Losing one, and getting him back

A panic already dropped his cargo and cost the player a hauler; now the panel
says so, the night records the time he was gone (`away_total`), and the run
summary can name it. Coming back is a beat: a green row for 1.6 s, his own line,
and 6 s of second wind at +18% walk. Levels steady him: `Crew.panic_scale` takes
6% off the length of a panic per level, so a level 5 buddy is out for 9.1 s of a
12 s panic.

### Probe changes

- The 9 m travel measurement was timing a fetch, not a follow: a buddy who spots
  loot on the way switches to FETCH, so the test measured a walk that had
  wandered off. The loot scan is suspended for the measurement (documented).
- Its 140-frame cap was left alone. With the measurement fixed the honest numbers
  are 84 frames at level 1 and 55 at level 5, both under the cap: the fix carries
  the test, not the cap.
- New assertions: a buddy standing on the furniture fetches, gets down and
  delivers; the row says when a buddy is out; the panel counts who is on the
  floor; a level 1 panic lasts 12 s of 12 and a level 5 panic is shorter; the
  night records the time he was gone and he comes back with a second wind.
  `buddy_probe`: 64 PASS, 0 FAIL.

### Full sweep (this tree)

OK: buddy, contract, endless, feel, guide, lane, level_08, monster_tension,
museum, night_event, onboarding, unlock. Report-only by design (no verdict):
audio, balance, perch_check, loot_report. Shot probes (no verdict by design):
cast_shots, crew_shots, feel_shots, horror_shot, look_shots, night_event_shots.
`route_probe` fails on "statue is being carried" and "the carry takes no damage
in the doorway" - the same two failures on a clean 4f6d48b, so it is pre-existing
and not this round.

### Not done / not verified

- No human playtest. The frames are real, the numbers are real, but nobody has
  played a night with a controller in their hands.
- The exported Windows exe cannot be launched on this Linux machine: the export
  is packaged and hashed, not run.
- Monsters were not touched, as asked.

### Release (2026-12-20, Windows tree)

- Merged onto Windows `main` (base `4f6d48b`). The patch expected a separate
  feel-round HUD layout in two files, so `plan.md` and the crew rows in
  `scripts/hud.gd` were merged by hand against the shipped HUD; everything else
  applied as-is.
- Probe fixes for this tree: `tests/buddy_probe.gd` `_loose_box()` now skips a
  box already claimed by the other buddy (the old probe could pick one and read
  the intended refusal as a failure), and both `buddy_probe` and `crew_shots`
  default screenshots to `user://crew_shots` with `ProjectSettings.globalize_path`
  so Windows headless runs print no `/tmp` error. `crew_shots.gd` no longer sets
  the absent `hud.dark_fade` property.
- Verified: import clean, `buddy_probe` 64 PASS / 0 FAIL, `contract`, `endless`,
  `guide`, `lane`, `level_08`, `monster_tension`, `museum`, `night_event`,
  `onboarding`, `unlock`, `audio` all OK, `crew_shots` runs to SHOTS DONE,
  2400-frame headless live run clean. `route_probe` fails the same two
  pre-existing checks on a clean `4f6d48b` (checked in a temporary worktree).
- Local and release build: fresh `build/windows/FreeBun.exe` exported with the
  icon and exclusions, boots headless clean, packed with `README.txt` as
  `FreeBun-windows-x64.zip` and attached to release v0.4.0. Player save backed
  up and restored byte-identical afterwards.
- Linux build attached to v0.4.0 as `FreeBun-linux-x64.zip` (`freebun.x86_64`
  with embedded pck + its own README.txt, supplied 2026-12-20); README now
  lists Linux download steps and updates the platform table.

## 7.19 Feel round: the dark, the crew, the room, the approach, the story (2026-12-20)

Five changes, all of them about what the game feels like rather than what it
does. No gameplay rule moved: no quota, no timer, no monster sense, no buddy AI,
no bark text.

- **The HUD recedes in the dark.** `scripts/light_gauge.gd` reads the level's own
  lights and ambient at the player, so a blackout, an unlit room and a corridor
  between two lamps all read the same way. In a dark room the panels fade to 7%
  and come back on their own for damage, a delivery, the last minute, a pad
  shutting, a monster pressing on the player (within 9 m, or hunting within 30 m)
  or any key press. A bark keeps its subtitle line readable at 70% without
  lighting the panels. Fade is smoothed and thresholded (dark below 0.30, lit
  above 0.55) so a lamp cannot blink it.
- **Bolt and Rusty in a worse light.** Same models, same silhouettes, same gear,
  same behaviour and barks. Deep muted blue and oxidised rust instead of bright
  blue and orange, smaller dark eyes with a glint that only comes up when the
  light drops, a rim on every body material so they read as shapes in the dark,
  and a tired tilt in the body and the head. `ClayKit._buddy_mood()` and
  `_mood_eye()` own it; `buddy.gd` owns the glint and the tilt.
- **The room's own sound.** `scripts/room_tone.gd` (owned by `AudioDirector`,
  Ambient bus) gives each night a profile: hum, air, water, and creaks, metal
  settling and drips on their own clocks, around -24 dB bed and -20 dB one-shots.
  It rides the Ambient bus, so `AudioDirector.duck()` pulls it down under every
  monster cue. The player's footsteps swap to per-floor sample sets
  (concrete/metal/water/wood/stone) from the same profile.
- **Monsters heard before seen.** `MonsterVoice` gained an approach layer: one
  low, unmusical swell per body, pitched per role, audible to 46 m with distance
  falloff, running whenever the body is in the world and stopping when it is
  parked. Measured fairness (`tests/feel_probe.gd`): heard at 46 m against 12 m
  of sight and 6.1 s of reaction at the fastest closing speed.
- **The story plays every launch, with a one-key skip.** Superseded by 7.21:
  the story is a film now, it plays once, and it ends on the menu.

New assets are generated by `tools/make_audio.py` (4 ambient loops and 20 sfx,
all original): `tone_hum`, `tone_air`, `tone_water`, `presence`, `creak_1..3`,
`metal_settle_1..2`, `drip_1..2`, `step_{metal,water,wood,stone}_1..3`.

Evidence: `tests/feel_probe.tscn` (RESULT OK, 0 failures: HUD, crew, room layer,
all seven monster roles, story) and `tests/feel_shots.tscn` (five 1280x720 frames
under xvfb: HUD lights-out before/after, crew in light and dark, story first
frame). Full sweep on the final tree: guide, museum, contract, endless, lane,
route, onboarding, night_event, unlock, level_08, monster_tension, balance and
audio probes re-run; `buddy_probe`'s helper now skips a box another buddy has
already claimed (it used to hand back a claimed box, so `command_fetch` refused
it and three checks failed before any change in this round). Not verified: a
human playtest, and the exported Windows exe cannot be launched on the Linux
build machine.

### Merge and verification (2026-12-20, Windows tree)

- Merged onto main on top of the crew round and Linux release notes; only the
  `plan.md` hunk conflicted (our extra crew/Linux bullets) and was appended by
  hand, all 72 other files applied as-is.
- Windows probe fix: `tests/feel_shots.gd` now defaults to `user://feel_shots`
  through `ProjectSettings.globalize_path` (as `crew_shots`/`buddy_probe` do)
  so the path is valid on Windows; `FB_SHOTS` still overrides it.
- Verified on Windows: import clean; `feel_probe` RESULT OK (0 failures);
  `feel_shots` rendered 5 frames windowed (1280x720); `buddy_probe` (64 PASS),
  `crew_shots`, `guide`, `museum`, `contract`, `endless`, `lane`, `level_08`,
  `monster_tension`, `audio`, `night_event`, `onboarding`, `unlock` all pass;
  `route_probe` keeps the two pre-existing failures; `endless_probe`'s
  headless pixel-helper script errors reproduce on clean HEAD (dummy renderer
  returns a null viewport texture); 2400-frame headless live run clean.
- Release v0.5.0: rebuilt `FreeBun.exe` from the merged tree, booted headless
  clean, zipped with `README.txt` as `FreeBun-windows-x64.zip`; the supplied
  Linux build (same feel + crew changes) carries over as
  `FreeBun-linux-x64.zip`. Player save backed up and restored byte-identical.

## 7.20 Menu round: settings split, cases, levels, the strip (2026-12-20)

A fourteen-minute screen-share review, eleven items, all of them menus, flow and
layout. No quota, timer, monster sense or buddy AI moved.

1. **Settings are four pages** - Audio, Video, Controls, Gameplay - behind a left
   rail, one page at a time (`settings_menu.gd`). Volume is not in the same list
   as the field of view, and the game's own rules are not in the same list as a
   slider. Accessibility rows (subtitles, subtitle size, UI scale, reduced
   motion, FPS) sit on Video because they are things you look at.
2. **No box around a setting.** A row is a label and its control on a plain line.
   The switch is the only thing that lights up on hover or focus; the theme gives
   `CheckButton` its own tight normal/hover/focus styles instead of a card.
3. **One press, not hold.** `Settings.action_modes` decides per action; sprint and
   crouch are `toggle` by default and `player.gd` reads `Settings.is_toggle()`
   instead of the old `sprint_toggle` bool. Crouch gained the toggle state it
   never had.
4. **The controls page rebinds.** `Settings.BIND_GROUPS` lists every action,
   `binds` is stored in `[input]` of the save and pushed into `InputMap` by
   `apply_binds()`. A key another action owns is refused and named. Each row can
   also be Press or Hold.
5. **Map picking left the options.** No Choose Map on the title menu, no Change
   Map in the pause menu, no Maps on the result screen. The picker is the levels
   screen and it is reached from New Game only.
6. **Start Game opens a case.** `slots.gd` (autoload `Slots`) keeps three cases;
   the open one stays in `save.cfg` so old saves, `Settings` and every probe keep
   working, and the other two are copies in `user://case_N.cfg`. Load carries the
   case on; New Game asks once and starts it empty. An old save is case 1.
7. **Levels unlock.** `progress.cleared` counts finished nights; level `i` opens
   when `i <= cleared`. Shut levels are listed and say which night opens them.
8. **Endless is the ninth card** on the levels screen, after Night 8, locked
   until the ladder is done. Its old buttons (title menu, prep hub) are gone.
9. **The museum closes with an X** in its corner, the door no longer walks you
   out, and the prep hub no longer has a door into it. Esc still closes it.
10. **The result screen was rebuilt**: fixed 840 px panel with a scrolling body,
    title 30 px, stats and notes 13-15 px, buttons pinned in the panel, cards
    wrapping instead of a fixed 520 px. Verified at 1280x720 and 960x540.
11. **Notifications are one strip** at the top edge (`HUD/ToastStrip`). Delivery,
    item, energy and the night's card queue through it one line at a time; the
    old centred DeliveryPopup/ItemPopup/EnergyNote and the night-event card are
    gone. `hud.item_popup` and friends still name the strip's label, so older
    callers and probes read the same words the player sees.

Verification on the final tree: `--import` and a 600-frame headless run clean.
New `tests/menu_probe.tscn` (40 checks: the four pages and what each holds, a
switch on a plain row, rebinding and a refused key, Press/Hold, no map entry in
title/pause/result, the case screen, load-vs-new at the storage layer, level
locking, endless placement, the museum X, the strip's position and queue, and the
result panel fitting the screen). Probes updated where the requested behaviour
changed rather than to make them pass: `museum_probe` (hub door gone, X closes,
returns to the title menu), `level_08_probe` (the levels screen instead of a
Choose Map button, nine cards), `endless_probe` (the levels screen card instead
of hub/title buttons), and `buddy_probe`/`guide_probe`/`onboarding_probe`/
`crew_shots` (they start a run with `_start_run()`, because Start Game now opens
the case screen).

Frames: `tests/menu_shots.tscn` renders the four settings pages, the case
screen, the levels screen, a win and a loss at 1280x720 and 960x540, and the
toast strip over a live level.

## 7.21 Intro round: the film, the menu, the first night's keys (2026-12-21)

His review: six text cards in the player's face is not a story, because nobody
reads them. The story is a video, it plays once, and the game does not start
itself after it.

- **The six cards are gone.** `scripts/opening_story.gd` and
  `scenes/ui/opening_story.tscn` are deleted, with their probe checks.
- **The opening is a film.** `assets/video/opening.ogv`: 1280x720, 30 fps, 32 s,
  Ogg Theora + Vorbis, 5.8 MB, rendered from the game's own level, lights and
  cast by `tests/opening_film.gd`. Six shots: the doorway in, the green scale
  with two pieces on it, Bolt and Rusty under the lamp, a monster crossing a lit
  room, a lamp dying, the museum hall. No text in it: the only words on screen
  are a small `ENTER � SKIP` hint in the corner that fades after six seconds.
- **It plays once, and it ends on the menu.** `scenes/ui/opening_video.tscn` +
  `scripts/opening_video.gd`. Enter, Space, Esc or a click ends it; all of them
  land on the title menu (New Game / Load / Settings). Nothing starts a run, the
  menu waits behind the film, and there is no route back into it: the help
  sheet's "Watch the Opening Again" is removed with its signal.
- **`[intro] video` is the gate**, through `OnboardingState.video_seen()` /
  `mark_video_seen()`. It is a new key, so a save that already watched the six
  cards still gets the film once, and `[intro] seen` is kept written for old
  saves. A second launch goes straight to the menu.
- **The controls are taught inside the first night.** `scripts/key_prompts.gd`:
  one prompt at a time under the crosshair - W A S D (Move), MOUSE (Look
  around), E (Pick up), F (Lamp), CTRL (Crouch) - printed from the player's own
  binds, retired the moment the player does the thing, and gone for good after
  the last one (`[guide] keys`). The seven hint cards stay for the concepts
  (pad, clock, light, weight, buddies, noise, the hall) and no longer repeat
  the keys.
- **Brightness was measured, not eyeballed.** The first encode averaged 35/255,
  which is a black rectangle on a bright monitor; the shadows are lifted with
  `curves=all='0/0 0.18/0.30 0.4/0.55 0.7/0.82 1/1'` to a mean of 46/255
  (27-65 per shot), highlights untouched.
- Evidence: `tests/onboarding_probe.tscn` `FB_MODE=video` (film plays, Enter
  closes it, it lands on the menu, no run, not shown again), `launch2`,
  `migration` and `layout` all RESULT OK; `tests/guide_probe.tscn` RESULT OK
  (the strip teaches walking first and retires it when the player walks; the
  seven beats still fire once each); `tests/menu_probe.tscn` RESULT OK.
  Not verified: a human playtest of the exported build, and the Windows exe
  cannot be launched on this Linux build machine.

## Round: night ledger result screen, build version and product key (2026-12-21)

- **The result screen is a page, not a popup.** `scenes/ui/run_end.tscn` is now
  the night's intake ledger: a torn, punched, ruled sheet lying on the game's
  own concrete under one lamp, with a stamped banner heading, three ruled
  columns (THE HAUL / THE NIGHT / THE BOOK), the remarks, one filled action and
  a quiet row of flat words under it. The layout is taken from the eight horror
  references he sent: HELLBREAK's banner over three ruled columns, EVIL DEAD's
  "the screen is an object", and a single CONTINUE at the foot.
- **Every number survived**, and three are new: the time spent inside, the
  night that was actually walked (`night_played`, which `level_index` cannot
  answer after a win), and the career totals (runs, clears, lifetime banked).
  Endless has its own three columns (THE DESCENT / THE RECORD / THE BOOK).
- **Build identity is generated, never typed.** `scripts/build_info.gd` carries
  the dev values in the source tree; `tools/build_release.py` stamps version,
  commit, UTC build date and product key at export, then restores them. The
  version is on the title menu, the pause screen, the run summary's foot and
  the About sheet; the key is copyable on all of them and is written into the
  log header and into `save.cfg`.
- **The product key is not a licence.** It is a fingerprint of the build
  (commit + tree hash + dirty diff + date + engine + presets) so a bug report
  can name one exact build. `BUILD.txt` in each package carries the binary's
  SHA-256 next to it, because a key hashed from a binary's own bytes cannot be
  baked into that same binary.
- Evidence: `tests/result_probe.tscn` (real flow: run started, ended, the
  ledger read back - night, time, career, stamp, key all present);
  `tests/result_shots.tscn` frames at 1280x720 (win, loss, endless, about,
  pause, menu) and 960x540 (win, loss). Both builds exported and the exported
  Linux binary prints its stamped header on launch.
- Merged with the intro round and verified 2026-12-21: import clean; 2400-frame
  headless run clean; `onboarding_probe` (`video`/`launch2`/`migration`/
  `layout`), `guide_probe`, `feel_probe`, `result_probe`, `menu_probe`, the full
  probe sweep and `level_08_probe` phases 1/2 pass (legacy probes now read
  ledger labels; the first-run hint card sits below the night chip; only the
  known pre-existing `route_probe` doorway carry-damage check and
  `endless_probe` headless pixel-helper errors remain). Visual/audio/feel
  playtest by a human is still pending.
- Release v0.7.0 built from the committed tree with `tools/build_release.py`;
  Windows and Linux zips published on GitHub and the Windows build installed
  locally at `D:\FreeBun`.
