# FreeBun — Comedy Horror Loot Game (Working Title)

> **Status:** M1 PLAYABLE — scaffold + polish round 1 done; manual playtest pending.
> **Last updated:** 2026-12-10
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

Implementation is complete and passes headless import + runtime checks;
manual playtest is still pending.

Out of scope for MVP (do not build yet):

- Multiplayer / networking of any kind
- Steam / Poki / CrazyGames SDK integration
- Shop, upgrades, multiple levels, bosses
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
    loot/loot_box.tscn
    loot/loot_vase.tscn
    loot/loot_statue.tscn
    monster/monster.tscn
    buddy/buddy.tscn
    ui/hud.tscn
    ui/run_end.tscn
  scripts/
    game_manager.gd
    player.gd
    grabber.gd
    loot.gd
    monster.gd
    buddy.gd
    nav_route.gd
    hud.gd
    run_end.gd
    extraction_zone.gd
```

### 7.2 Input map

| Action | Key/Button |
|---|---|
| move_forward / back / left / right | W A S D |
| look | mouse motion |
| sprint | Shift (hold) |
| grab | E or RMB (toggle) |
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
- The lag/wobble is *intentional* — do not "fix" it into a rigid snap.

### 7.4 Loot (`loot.gd`, base class)

- Fields: `base_value`, `integrity` (0..1), `mass`, `broken`.
- On impact (speed > `break_speed`), reduce integrity. `value = round(base_value * integrity)`.
- If integrity <= 0.15 the object is "broken": value × 0.2, visual tint shift.
- Value is queried at run end; do not pay out mid-run in MVP.

### 7.5 Monster

- `CharacterBody3D` with **direct steering** for M1 (`move_and_slide` toward the
  player when in range with LOS). Upgrade to `NavigationAgent3D` + baked navmesh
  in M3 when the level gets complex.
- States: `PATROL` → `CHASE` (player within 12 m and LOS via `RayCast3D`)
  → `STUNNED` (4 s, then back to PATROL).
- Touch damage: 25 HP with a 1 s cooldown.
- Stun trigger: an `Area3D` "Hitbox" on the monster detects an entering `RigidBody3D`
  whose `linear_velocity.length() > 6.0` and whose collision layer is `thrown_loot`.
- No death state in MVP. It is annoying, not lethal.

### 7.6 Buddy (`buddy.gd`)

- There are **two buddies** (Bolt = blue, Rusty = orange), spawned in `main.tscn`.
  Each one independently loots, so the player always has a partner doing real work.
- States: `FOLLOW` → `FETCH` (claims the nearest unclaimed loot within
  `search_radius` of the player, walks to it) → `CARRY` (holds it with the same PD
  force controller as the player, walks to the extraction pad, marks it
  `delivered`).
- Claims loot via `loot.claimed_by` so the two buddies never fight over one item;
  the player can still grab unclaimed/free loot.
- Movement uses `NavRoute` gate routing (room graph + doorway waypoints) so bots
  cross walls through actual doorways instead of wedging on them. Paths are
  recomputed when a target changes (and every 0.5 s while following).
- Emits `comment(text)` for subtitles (random idle barks + pick-up/delivery lines).
  `hud.gd` shows them in the subtitle panel.
- Weight matters: carry speed drops with loot mass.

### 7.7 Game manager

- States: `MENU` → `PLAYING` → `RUN_END`. Owns `money`, `quota`, `time_left`.
- Run rules: 360 s timer. Run ends when the player stands on the extraction pad
  (loot delivered there by buddies counts too) or the timer hits 0. Earned = sum
  of `value` of all loot inside the pad's `Area3D`.
- Save: `ConfigFile` at `user://save.cfg` — `money`, `quota`, could add
  `level_index` later. Quota: 100 first run, ×1.3 per successful run.
- On success: add earned to money, next quota. On fail: show retry (same quota).

### 7.8 Level blockout (`level_01.tscn`)

- CSG primitives, grey-box materials. 44 × 34 m layout: south entrance hall,
  middle hall, two north rooms, 6 doorways between them (2 m wide — wide enough
  for buddies/loot), pillars, 6 crates (hiding spots), extraction pad in the
  north-west room, ~13 loot items, 2 monsters (one south, one north-east).
  Walkable end-to-end in under 90 s.

## 8. Tuning values (initial, all `@export` — tune freely)

| Param | Value |
|---|---|
| Walk / sprint speed | 5.0 / 7.0 m/s |
| Mouse sensitivity | 0.002 rad/px |
| Hold distance | 2.2 m |
| Hold follow / damping / max force | 12 / 10 / 4000 |
| Throw impulse | 8 × mass |
| Break impact speed | 8 m/s |
| Loot base values | 20 / 50 / 120 |
| Loot masses | 2 / 6 / 12 kg |
| Quota (run 1) | 100 |
| Quota growth | ×1.3 |
| Run timer | 360 s |
| Player HP | 100 |
| Monster chase range | 12 m |
| Monster stun duration | 4 s |
| Buddy follow distance / speed | 3.0 m / 4.2 m/s |
| Buddy carry speed / force | 3.0 m/s (scaled by mass) / 3000 |
| Buddy loot search radius | 22 m from player |

## 9. Milestones

| # | Milestone | Acceptance | Status |
|---|---|---|---|
| M0 | Plan (this file) | plan.md committed/complete | ✅ |
| M1 | Scaffold + playable slice | Section 6 acceptance criteria pass | 🔄 scaffold + polish round 1 built, manual playtest pending |
| M2 | Comedy pass | Buddy carries loot ✅, subtitle barks ✅, comedic SFX ⬜, ragdoll-ish death ⬜, 5 monster joke behaviors ⬜ | 🔄 in progress |
| M3 | Content + progression | 3 levels, shop/upgrade, quota curve, 2 monster types | ⬜ |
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
- [ ] Standing on the pad ends the run and sums loot inside the pad (including buddy deliveries)
- [ ] Run-end screen shows earned vs quota; retry works; money persists after restart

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

### Known deviations from the original plan

- Godot 4.7 has no `SpringJoint3D`; carry uses a PD force controller instead.
- M1 monster uses direct steering, not navmesh pathing (navmesh moves to M3).
- Buddy navigation uses `NavRoute` (hand-built room graph + doorway waypoints)
  instead of a baked navmesh; good enough for the blockout, revisit when levels
  get irregular.
