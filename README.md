# FreeBun

A comedy-horror physics loot game: sneak into abandoned places, carry fragile
valuables to the extraction pad, hit the quota, and try not to get flattened by
two very dumb monsters. Single player with two AI looting buddies, fully offline.

Built with **Godot 4.7.2 (Standard, GDScript only)**, `gl_compatibility`
renderer, 60 Hz physics. Original IP — mechanics are inspired by the extraction
loot loop of games like R.E.P.O., but all names, art, sounds and code here are
original.

> **Status:** M3 (3 levels + upgrade shop + progression) built and verified
> headless. Manual playtest of feel/UI/audio is still pending.

## Features

- **First-person physics looting** — grab, carry, throw, drop. Heavy items slow
  you down and hard impacts damage their value.
- **Two AI looting buddies** (Bolt and Rusty) that claim loot, carry it to the
  pad and deliver it on their own, with doorway-aware routing.
- **3 levels** with different palettes, loot mixes, pad locations and layouts:
  Storage, Cold Storage, and The Vault.
- **2 monster roles** — EYES the watcher (sight + chase) and EARS the listener
  (reacts to noise from talking and loot impacts). They honk, taunt, sulk,
  dance, trip over loot and get stunned by fast throws.
- **Hide-in-crate spots**, sprinting, throwable loot as a weapon.
- **Upgrade shop** with four tracks: move speed, max HP, grab strength, and
  buddy speed. Success advances the level and raises the quota.
- **Runtime-synthesized audio** — every sound effect is generated in code, no
  audio files.
- **Local save** — money, quota, current level and upgrades persist between
  sessions.

## Controls

| Action | Input |
|---|---|
| Move | WASD |
| Look | Mouse |
| Sprint | Shift (hold) |
| Grab / release | E or RMB (toggle) |
| Hide / leave crate | E while aiming at a crate (Q to leave) |
| Talk (makes noise) | T |
| Throw | LMB while holding |
| Drop | Q |
| Pause / free mouse | Esc |

## Running the game

Requirements: Godot **4.7.2 Standard** (not .NET). This repo assumes it is
installed on the D: drive at `D:\Godot\`.

- Double-click **`Play Game.bat`** to play.
- Double-click **`Open Editor.bat`** to open the project in the Godot editor.
- Or open the folder in Godot and press **F5**.

The main scene is `scenes/main.tscn`.

### Save file

Progress is stored locally with `ConfigFile` at
`%APPDATA%\Godot\app_userdata\FreeBun\save.cfg` (Windows), containing `money`,
`quota`, `level_index` and upgrade levels.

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
  main.tscn              # Main + LevelRoot, Player, two Buddies, HUD, RunEnd, Shop
  level/level_01..03.tscn
  player/player.tscn
  loot/                  # box / vase / statue
  monster/monster.tscn
  buddy/buddy.tscn
  hide/hide_spot.tscn
  ui/                    # hud, run_end, shop
scripts/
  game_manager.gd        # level loading, run flow, save, shop wiring
  player.gd / grabber.gd
  loot.gd / buddy.gd / monster.gd / nav_route.gd
  hud.gd / run_end.gd / shop.gd / upgrades.gd
  sfx.gd / noise_bus.gd  # autoloads
  extraction_zone.gd / hide_spot.gd
```

- **`plan.md`** is the design source of truth: pillars, architecture, tuning,
  milestones and status log.
- **`AGENTS.md`** is the full handoff doc for AI agents or humans: scene wiring,
  collision layers, script APIs, tuning tables, troubleshooting.

## Design notes

- All three levels share the same wall/doorway skeleton so the hand-built
  `NavRoute` room graph keeps working for buddies.
- Carrying uses a PD force controller (Godot 4.7 has no `SpringJoint3D`); the
  wobble is intentional.
- Audio is synthesized at startup into `AudioStreamWAV`, so there is no audio
  asset pipeline — and no licensing risk.
- Upgrades are applied when the next run loads, not mid-run.

## Legal / assets

This is an original project. Do not add the name, logo, designs, sounds or store
copy of any existing game. Every third-party asset must be logged in
[`assets/CREDITS.md`](assets/CREDITS.md) with name, author, license and URL.
