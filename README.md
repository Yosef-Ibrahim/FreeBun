# FreeBun

A comedy-horror physics loot game: sneak into abandoned places, carry fragile
valuables to the extraction pad, hit the quota, and try not to get flattened by
some very silly monsters. Single player with two AI looting buddies, fully offline.

Built with **Godot 4.7.2 (Standard, GDScript only)**, `gl_compatibility`
renderer, 60 Hz physics. Original IP — mechanics are inspired by the extraction
loot loop of games like R.E.P.O., but all names, art, sounds and code here are
original.

> **Status:** Milestone 1 on top of M3: three difficulty modes with bounded
> next-run help, partial progression (delivered items reach the museum even on a
> failed quota), hardened save with a backup copy, buddy HUD and reliability
> fixes, and a UI pass over every screen, plus a first-run tutorial. Added after
> that: stamina and buddy energy hand-offs, a between-run Preparation Hub with
> five supplies, buddy chat with spoken replies, and an honest microphone
> fallback. Verified headless with automated probes and checked on screen in the
> real game; manual playtest of feel and audio is still pending.

## What's new (December 2026)

- **Energy and buddy spark** — you now have a stamina bar. Sprinting drains it;
  a nearby buddy gives you 25 of its own charge when you press **H**. The buddy
  must be close, charged, off cooldown (14 s) and not carrying loot. A visible
  spark travels from the buddy to you, so the help is a shared resource, not a
  free refill.
- **Preparation Hub between runs** — the results screen and the main menu now
  open a hub with your wallet, map, difficulty, health, energy and quota. It has
  four stations: Infirmary (med kit $60, patch $120), Charging Bay (battery $80),
  Prep (boost $140) and Buddy Corner (spark plug $100). You can also talk to
  Bolt and Rusty, open shop/maps/settings, and start the next run.
- **Supplies** — med kit and battery are used with **R** during a run; patch,
  boost and spark plug are spent when the next run starts. They are saved in a
  new `[items]` section.
- **Buddy chat** — press **Enter** to type a request such as `Bolt, come here`
  or `Rusty, give me energy`. The text runs the same commands as Z/X/C/V/H, and
  each buddy answers in its own voice depending on whether it is busy, far away,
  out of charge or on cooldown. The run pauses while you type.
- **Spoken replies** — optional offline text-to-speech with its own volume and an
  off switch, plus subtitles. Microphone input is opt-in and push-to-talk (**Y**).
  Godot has no built-in speech recognizer, so the microphone button says so and
  hands you the text box instead.
- **Difficulty, partial progress, save safety** — three difficulty modes with
  bounded next-run help, museum items kept after a failed quota, and a save file
  written with a `.bak` copy and clamped values.
- **Docs** — `plan.md` now also holds the Phase 0 audits for standalone/LAN
  builds (section 15), the mobile port (section 16) and the Android export
  result (section 18). `AGENTS.md` has a rule that any test must back up and
  restore the player save.
- **Android foundation** — a signed debug APK builds for arm64 phones (min
  Android 7.0, landscape). Touch controls are not built yet, so it is not
  playable on a phone.
- **Clearer museum numbers** — the main menu and the museum now both say
  "Item types" and "Total finds", so the two counts can no longer be confused.

## Features

- **First-person physics looting** — grab, carry, throw, drop. Heavy items slow
  you down and hard impacts damage their value.
- **Heavy team lifts** — the Pharaoh's Safe and Golden Sarcophagus need two
  carriers; grab one and a buddy runs over to lift the other side.
- **Towable cart** — a wooden hand-cart spawns in every level; it follows your
  walked path through doorways, self-corrects when it catches a jamb, and when
  you tow it onto the extraction pad it automatically dumps its cargo there,
  leaving it empty for the next load.
- **Two AI looting buddies** (Bolt and Rusty) that claim loot, carry it to the
  pad and deliver it on their own, with doorway-aware routing.
- **Buddy orders** — send the nearest buddy to fetch (Z), stay (X), distract a
  monster (C) or regroup (V). They refuse while carrying, and a scared buddy
  will drop everything and run if a monster gets too close.
- **The Collector** — a gold-sack monster that sneaks off with loose loot and
  hides it at its nest; keep valuables in the cart, and buy the Locked Cargo
  Cage to make the bed steal-proof.
- **Biting Box mimic** — one box in every run is a mimic. Carry it too long and
  it bites; tame it and it becomes ordinary sellable loot.
- **The Free Museum** — wins record what you delivered; a dedicated screen on
  the main menu and results screen shows every item you have ever extracted.
- **Room to work** — 8 to 15 minutes per map (15 on The Pyramid), so you can
  shuttle the cart back and forth while monsters roam instead of racing a
  short clock.
- **6 levels** with different palettes, loot mixes, pad locations and layouts:
  Storage, Cold Storage, The Vault, The Boiler Room, The Toy Attic and
  **The Pyramid** — a colossal 90 x 70 m Egyptian map (6,300 m²) with a stepped
  pyramid, scarabs, pharaoh-hat monsters and a long haul to the pad.
- **Monster roles** — EYES the watcher (sight + chase), EARS the listener
  (reacts to noise from talking and loot impacts) and The Collector (steals
  loot). Monsters roam the whole map, honk, taunt, sulk, dance, trip over loot
  and get stunned by fast throws.
- **Timed monster arrivals** — every run starts calm with one monster; the rest
  crawl in from the dark every minute or so (sometimes in pairs), so the place
  gets steadily more crowded. A HUD counter shows how many are loose.
- **Daily modifier** — the day's date picks a light twist (clear night, thick
  fog, rush hour, power cut, jumpy monsters), announced when the run starts.
- **Buddy energy hand-off** — you have a stamina bar; sprinting burns it, and a
  nearby buddy will give you a spark of their own charge when you ask (H). They
  need to be close, unburdened, charged and off cooldown, so the refill is a
  teamwork decision, not a free heal button.
- **Prep Hub between runs** — after every result you land in a preparation
  area: wallet and equipment at a glance, a station-grouped shop (med kits,
  batteries, armour patches, buddy spark plugs, next-run speed boost), Bolt and
  Rusty to chat with, then map, difficulty and Start Next Run.
- **Talk to your buddies** — press Enter and type ("Bolt, come here", "Rusty,
  give me energy", "stay here", "fetch that box"); the request runs through the
  same command system as the keys, and each buddy answers in its own voice,
  depending on whether it is busy, far away, empty or on cooldown.
- **Optional buddy voices** — spoken replies and subtitles, with their own
  volume slider and an off switch. Speech uses the operating system's built-in
  voice, offline; nothing is recorded or uploaded. Microphone input is opt-in
  and push-to-talk (Y), and because Godot has no built-in speech recognizer the
  mic button says so and switches you to typing instead.
- **Three difficulty modes** — Relaxed, Standard (baseline) and Challenging,
  chosen from the main menu, map screen or settings. Optional help mode makes
  the next run slightly easier after two failures in a row; it never changes a
  run in progress and can be switched off.
- **Partial progression** — a failed extraction keeps every item that really
  reached the pad as a museum exhibit. Money, quota growth and the next map
  still need a successful run.
- **Buddy status at a glance** — the HUD shows what Bolt and Rusty are doing
  (following, fetching, carrying, team lift, guarding, distracting, fleeing).
- **First-run tutorial** — three short steps on movement, grabbing and the
  extraction pad, skippable by playing, replayable from Help.
- **Crouch stealth (Ctrl)** — drop low behind crates or shelves to break a
  monster's line of sight; crouching also reduces how far they can spot you,
  but you move at half speed and sprint is disabled.
- **Realistic rooms** — noise-textured concrete/wood/metal surfaces, filmic
  lighting, wall posters, sconces, ceiling conduits, stocked shelves and
  themed big props (freezers, vault door, boiler generator, toy chests, gold
  reliefs) plus scattered floor clutter.
- **Hide-in-crate spots**, sprinting, throwable loot as a weapon.
- **Upgrade shop** with seven tracks: move speed, max HP, grab strength, buddy
  speed, plus cart upgrades (Mighty Wheels, a Locked Cargo Cage and a Cart
  Headlamp). Success advances the level and raises the quota.
- **Original audio** — 7 seamless music loops (menu + one per map) and 21 SFX,
  all generated for this project (CC0/original, see `assets/CREDITS.md`).
- **Map picker with in-game previews**, fullscreen launch, pause/settings menus.
- **Local save** — money, quota, current level, upgrades and the museum
  collection persist between sessions.

## Controls

| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Sprint | Shift (hold) |
| Crouch / sneak | Ctrl (hold) |
| Grab / release | E or RMB (toggle) |
| Tow cart / let go | E while aiming at the cart (E or Q to let go) |
| Hide / leave crate | E while aiming at a crate (Q to leave) |
| Talk (makes noise) | T |
| Buddy fetch / stay / distract / regroup (nearest buddy) | Z / X / C / V |
| Ask nearby buddy for energy | H |
| Use med kit / battery | R |
| Chat with a buddy (pauses the run) | Enter |
| Push-to-talk voice (falls back to text) | Y |
| Throw | LMB while holding |
| Drop | Q |
| Flashlight | F |
| Extract early (on pad, below quota) | G |
| Pause menu | Esc |

## Download & play (for everyone)

FreeBun is not on Steam or a web portal yet — for now it ships as a Godot
project that anyone can download and run on Windows in a few minutes.

1. **Download FreeBun.** Open the
   [GitHub page](https://github.com/Yosef-Ibrahim/FreeBun), click the green
   **`< > Code`** button → **Download ZIP**, and unzip it anywhere (e.g.
   `D:\FreeBun`). With Git installed you can instead run:
   ```sh
   git clone https://github.com/Yosef-Ibrahim/FreeBun.git
   ```
2. **Install Godot 4.7.2 Standard** — the plain version, **not** the .NET one —
   from <https://godotengine.org/download/windows/>. It is a single `.exe` with
   no installer; put it anywhere (e.g. `D:\Godot\`) and run it.
3. **Import the project.** In Godot click **Import**, select the
   `project.godot` file inside the FreeBun folder, then **Import & Edit**. The
   first import takes about a minute.
4. **Play.** Press **F5** (or the ▶ button, top right). Click into the game
   window to capture the mouse; **Esc** opens the pause menu.

The game was built and tested on Godot **4.7.2**. Use exactly that version —
other 4.x releases may refuse the project files.

### Local launcher scripts (optional)

The two `.bat` files assume Godot is installed at
`D:\Godot\Godot_v4.7.2-stable_win64.exe`, so they only work when the path
matches this setup:

- **`Play Game.bat`** — launches the game directly.
- **`Open Editor.bat`** — opens the project in the Godot editor.

On any other PC just follow steps 3–4 above, or edit the Godot path inside the
`.bat` file. The main scene is `scenes/main.tscn`.

### Play on Android (development build)

There is no store release yet. The project can build a debug APK, but **touch
controls are not built yet**, so the app starts and shows the menu while the
phone has no way to move or look. Treat it as a foundation build, not a playable
port.

To build it you need Godot 4.7.2 export templates, the Android SDK
(platform-tools, build-tools 34.0.0, platform android-34) and JDK 17:

```sh
export JAVA_HOME="D:/Android/jdk17/jdk-17.0.21.1+2"
export ANDROID_HOME="D:/Android/sdk"
export PATH="$ANDROID_HOME/platform-tools:$JAVA_HOME/bin:$PATH"
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --export-debug "Android" "build/android/freebun-dev.apk"
```

Install it with `adb install -r build/android/freebun-dev.apk`, or copy the APK
to the phone and open it (allow installs from unknown sources). The APK is
arm64 only, min Android 7.0 (SDK 24), landscape.

## How to play

You are a small robot with two looting buddies. Fill the quota, then get out.

1. **Pick a map and a difficulty** on the main menu, or in the Preparation Hub.
2. **Grab loot.** Aim at an item and press **E**. Heavy items need a second
   carrier: hold **E** and a buddy walks over to lift the other side.
3. **Carry it to the green pad.** The pad counts only the value that physically
   sits on it. The cart holds more than your hands: tow it with **E**.
4. **Hit the quota, then step on the pad** to end the run. Press **G** on the pad
   to leave early with less money.
5. **Spend the money** in the Upgrade Shop (permanent) or the Preparation Hub
   (supplies for the next run).
6. **Win** and the quota grows by 30%, the next map unlocks, and delivered items
   stay in the museum even when you miss the quota.

Buddies: **Z** fetch, **X** stay, **C** distract, **V** regroup. **H** asks for
energy. **Enter** opens a typed chat with them.

Energy: sprinting drains it. A close buddy can hand you 25 of its own charge.
Supplies: **R** uses a med kit when hurt, then a battery when low on energy.

Monsters see you and hear you. Crouch behind cover, hide in crates, and throw
something to make noise somewhere else. Death is not the end: you reboot at the
start and the timer keeps running.

Tips: the pad beacon is visible from far away, the cart saves many trips, and
the museum keeps what you delivered even on a failed run.

### Save file

Progress is stored locally with `ConfigFile` at
`%APPDATA%\Godot\app_userdata\FreeBun\save.cfg` (Windows), containing `money`,
`quota`, `level_index`, upgrade levels (including cart upgrades), the `museum`
collection, run statistics and the supplies bought in the hub (`[items]`).

### Headless validation

```sh
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --import
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:/Self Study programming/FreeBun" --quit-after 3600
```

`--quit-after N` counts frames at 60 fps (`3600` ≈ 60 s). Headless runs prove
the code runs without errors; they do not prove feel or UI quality.

## Project layout

```
scenes/
  main.tscn              # Main + LevelRoot, Player, two Buddies, HUD, RunEnd, Shop,
                         # MapSelect, PauseMenu, MainMenu, SettingsMenu
  level/level_01..06.tscn
  cart.tscn              # towable hand-cart, spawned in every level
  player/player.tscn
  loot/                  # box / vase / statue / scarab / safe / sarcophagus
  monster/monster.tscn
  buddy/buddy.tscn
  hide/hide_spot.tscn
  ui/                    # hud, run_end, shop, map_select, menus
scripts/
  game_manager.gd        # level loading, run flow, save, shop wiring
  player.gd / grabber.gd
  loot.gd / cart.gd / buddy.gd / monster.gd / nav_route.gd / nav_baker.gd
  hud.gd / run_end.gd / shop.gd / upgrades.gd / levels.gd
  ui_theme.gd            # autoload: global menu/HUD theme (gold/teal palette)
  settings.gd / sfx.gd / music.gd / noise_bus.gd  # autoloads
  level_dressing.gd / clay_kit.gd / extraction_zone.gd / hide_spot.gd
assets/
  audio/music, audio/sfx, previews, branding, CREDITS.md
icon.png                 # app/window icon (clay bunny + golden scarab)
```

- **`plan.md`** is the design source of truth: pillars, architecture, tuning,
  milestones and status log.
- **`AGENTS.md`** is the full handoff doc for AI agents or humans: scene wiring,
  collision layers, script APIs, tuning tables, troubleshooting.

## Design notes

- All levels share the same interior wall/doorway skeleton so `NavRoute` room
  routing keeps working; outer bounds may grow (The Pyramid is 90 x 70 m).
- Carrying uses a PD force controller (Godot 4.7 has no `SpringJoint3D`); the
  wobble is intentional.
- Two-carrier loot applies one combined PD force toward the average of both
  hold points, so the item floats between the player and the buddy.
- The cart is an upright `RigidBody3D` towed by the same PD approach (force +
  yaw torque), not a joint; its collision box is slimmed to 1.0 m wide (visuals
  1.3 m) so it clears the 2 m doorways, and it lane-centres itself when it
  catches a jamb. Its bed holds loot, and reaching the pad dumps the cargo onto
  it automatically.
- The Pyramid is 90 x 70 m (6,300 m²) with the same interior doorway skeleton
  as every other map, so bots can still route across it.
- Monsters path on a runtime-baked `NavigationMesh`; buddies use the baked mesh
  with a `NavRoute` doorway fallback.
- Monsters arrive in waves: one starts active, the rest are parked off-map and
  released every 65–95 s (first at 45 s) at a navmesh point far from the player.
- Crouching lowers the head, and monsters raycast at the head point, so real
  low cover blocks their vision (plus a 45% sight-range cut).
- Surfaces use procedural noise albedo/normal maps with triplanar UVs — no
  texture files, no third-party art.
- Music/SFX are original pre-rendered WAVs generated for FreeBun, so there is
  no third-party licensing risk.
- Upgrades are applied when the next run loads, not mid-run.

## Legal / assets

This is an original project. Do not add the name, logo, designs, sounds or store
copy of any existing game. Every third-party asset must be logged in
[`assets/CREDITS.md`](assets/CREDITS.md) with name, author, license and URL.
