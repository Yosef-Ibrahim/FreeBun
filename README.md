# FreeBun

A comedy-horror physics looting game. Sneak into an abandoned place with your
two robot buddies, carry fragile valuables to the green extraction pad, hit the
quota, and try not to get flattened by very silly monsters.

FreeBun is open source (MIT, code and assets), single player, and fully offline.

![FreeBun main menu](assets/screenshots/menu.jpg)

## Download and play

### Windows (easiest: no install, no Godot)

1. Go to the [Releases page](https://github.com/Yosef-Ibrahim/FreeBun/releases/latest)
   and download **`FreeBun-windows-x64.zip`**
   ([direct link to the latest build](https://github.com/Yosef-Ibrahim/FreeBun/releases/latest/download/FreeBun-windows-x64.zip)).
2. Unzip it anywhere (for example `D:\FreeBun`).
3. Run **`FreeBun.exe`** inside the `FreeBun` folder.
4. Click the game window to catch the mouse. **Esc** opens the pause menu.

The build is portable, single file, offline, and needs no installer. It is not
code-signed yet, so Windows SmartScreen may say "Windows protected your PC":
click **More info → Run anyway**. It saves to
`%APPDATA%\Godot\app_userdata\FreeBun\save.cfg`.

### Linux (ready-to-run build, no Godot)

1. Go to the [Releases page](https://github.com/Yosef-Ibrahim/FreeBun/releases/latest)
   and download **`FreeBun-linux-x64.zip`**
   ([direct link to the latest build](https://github.com/Yosef-Ibrahim/FreeBun/releases/latest/download/FreeBun-linux-x64.zip)).
2. Unzip it and open a terminal in the `FreeBun` folder.
3. Make the game executable if your archive tool dropped the permission, then run it:

   ```sh
   chmod +x FreeBun.x86_64
   ./FreeBun.x86_64
   ```

It needs 64-bit Linux (x86_64), glibc 2.31 or newer (Ubuntu 20.04+, Debian 11+,
Fedora 33+, SteamOS 3) and OpenGL 3.3+. It is one self-contained file and saves
to `~/.local/share/godot/app_userdata/FreeBun/save.cfg`.

### From source (Windows, Linux, or to poke at the code)

You need Godot, the free game engine, and nothing else.

1. Open [github.com/Yosef-Ibrahim/FreeBun](https://github.com/Yosef-Ibrahim/FreeBun)
   and click **Code → Download ZIP**, then unzip it (for example to
   `D:\FreeBun`). If you have Git,
   `git clone https://github.com/Yosef-Ibrahim/FreeBun.git` does the same.
2. Install **Godot 4.7.2, Standard build** (not the .NET build) from
   <https://godotengine.org/download/windows/>. It is one `.exe` file, no
   installer. Put it anywhere.
3. In Godot press **Import**, pick the `project.godot` file inside the FreeBun
   folder, then **Import & Edit**. The first import takes about a minute.
4. Press **F5**. Click the game window to catch the mouse, and press **Esc** for
   the pause menu.

Use Godot **4.7.2**. Other 4.x versions may refuse the project files.

### Platforms

| Platform | State |
|---|---|
| Windows 10/11 x64 | Ready-to-run build in Releases, and runs from source |
| Linux x86_64 | Ready-to-run build in Releases, and runs from source |
| Android | A debug APK builds, but there are no touch controls yet, so it is not playable on a phone |
| macOS / iOS | Not started |
| Browser (HTML5) | Not started |

## What it looks like

| | |
|---|---|
| ![Main menu](assets/screenshots/menu.jpg) | ![Storage room](assets/screenshots/storage.jpg) |
| ![Shelves and loot](assets/screenshots/storage_pad.jpg) | ![The Pyramid](assets/screenshots/pyramid.jpg) |
| ![The Flooded Archive](assets/screenshots/archive.jpg) | ![The Greenhouse](assets/screenshots/greenhouse.jpg) |

These are real in-game screenshots of the current build, taken at 1280x720.
Not a mockup, not a render.

## What is in it

- **Physics looting.** Grab, carry, throw and drop. Heavy items need two
  carriers, and hard impacts knock value off them.
- **Two AI buddies, Bolt and Rusty, who really do the job.** They pick up loot
  on their own, carry it to the pad and it counts - the pad, the night contract,
  the haul chain and their own experience all move when one of them lands a
  box. They take orders (fetch, stay, distract a monster, regroup), share their
  own energy when you ask, and can be chatted with when the run is paused.
- **A crew you can read at a glance.** Each buddy has a row in the corner: a
  shape for what he is doing (a dot at your back, an arrow going for something,
  a square carrying it, a plus helping, a ring guarding, a bolt making noise, a
  cross when he is out), the words for why, and how far he still has to go. The
  panel counts who is on the floor and turns red when one of them is not.
- **Buddies that grow.** Experience is earned by doing the job, and a level is
  something you can feel: faster feet, a stronger grip, eyes that spot a box
  from further off, a bigger tank, steadier nerve - and a shorter panic when the
  night gets to them. Gear shows up on the body at each tier.
- **A towable cart** that follows your path through doorways, unloads onto the
  pad when you get it there, and can be upgraded with better wheels, a cargo
  cage and a headlamp.
- **Eight nights, each with its own rule:** Storage, Cold Storage, The Vault,
  The Boiler Room, The Toy Attic, The Pyramid, The Flooded Archive and The
  Greenhouse. Expect brittle loot, ringing pads, steam vents, faster monsters
  and long carries. A night opens when the one before it is cleared; the ones
  still shut are listed, greyed, and say which night opens them. Clear all eight
  and **Endless Mode** opens as the last card on that same screen: generated
  floors, deeper every cycle, until you clock out.
- **Three cases.** Start Game asks which case you are playing, then whether you
  are carrying on with it or starting that case again from Night 1. Settings and
  key binds belong to the machine, not to a case.
- **A room you can hear.** Every place has its own tone - hum, air, water,
  metal settling, creaks - under the music, and the floor changes under your
  boots. Every monster carries a low approach sound that reaches further than
  its eyes do, so you can back off from audio alone.
- **Eight monster roles with different senses.** A Watcher sees, a Listener
  hears your footsteps, a Stalker smells carried loot, a Brute charges loud
  noises, a Patroller sweeps a lamp route, a Swarm shares an alarm, a Collector
  steals loose valuables, and a Mimic pretends to be one of your buddies.
- **A horror look with readable loot.** Dim lamps, cold fog, grime and dressed
  rooms, with the pad beacon, loot and monster eyes kept bright on purpose.
  When the lights go out the HUD goes with them: the panels recede until
  something needs you - a hit, a delivery, the last minute, the pad shutting, a
  monster closing in, or a key press - so the room is the only thing lit.
- **Generated loot.** Every run re-arranges sizes, colours, wear and values
  from a seed, with the same named anchor pieces so contracts stay fair.
- **Crouching and hiding.** Low cover breaks line of sight, and crates let you
  wait out a monster.
- **A different night every night.** Before each run the game draws tonight's
  twist and tells you what it is, in its own words, on a card at the start of
  the night: the ceiling lights die room by room, the pad shuts for half a
  minute in the last stretch, a buddy cracks and has to be talked down, your
  noises come back from somewhere else, two doorways fold into one, the best
  piece on the pad gets up and walks off, or the clock starts running. Some
  nights draw nothing at all, and the first night is always quiet. The draw is
  seeded, so replaying a night gives the same twist and a fresh attempt gives a
  new one.
- **Between-run prep.** A prep hub with supplies, buddies and a contract board,
  a permanent upgrade shop, an opening film that plays once, on the first
  launch, and skips in one key, a first-night guide that teaches the keys on
  screen as you need them, and a walkable museum that keeps every item you ever
  extracted.
- **Three difficulty modes** with an optional, bounded help mode after two
  failed runs in a row.

### The twist, night by night

Every night from the second one draws one twist from a pool, and the card at the
start of the run says what it is before anything happens:

| Night | What it can draw |
|---|---|
| 1 | Nothing. The first night is always quiet, because the opening film and the first hints are still teaching it |
| 2 | Lights, the pad shutting, the crew breaking |
| 3 | The same, plus nothing new (the Vault's alarm already does the echo's job) |
| 4 | Adds the folding doorways |
| 5-7 | Adds the echoes, the walking piece and the running clock |
| 8 | Everything but the running clock (the Greenhouse's harvest already punishes a late delivery) |

A twist never takes value out of the night and never blocks the pad for good, and
the pool is filtered against the night's own job, so a night is never made
impossible by what it drew.

## Controls

| Action | Key |
|---|---|
| Move / look | WASD / mouse |
| Sprint / crouch | Shift / Ctrl (one press each; both can be set back to a hold) |
| Grab or release | E or right mouse button |
| Throw / drop | Left mouse button / Q |
| Tow the cart | E while looking at it |
| Hide in a crate / leave it | E while looking at it / Q |
| Buddy orders: fetch, stay, distract, regroup | Z, X, C, V |
| Ask a buddy for energy | H |
| Chat with a buddy (pauses the run) | Enter |
| Use a med kit or battery | R |
| Flashlight | F |
| Leave the pad early | G |
| Pause menu | Esc |
| Skip the opening film | Enter, Space or Esc |

Every key above can be rebound. **Settings -> Controls** lists each action;
click its key and press the one you want. An action set to **Press** reacts to a
single tap, one set to **Hold** stays down while you hold it. Sprint and crouch
are a single press by default.

## Feedback and ideas

Bug reports and ideas are welcome. Open one at
[github.com/Yosef-Ibrahim/FreeBun/issues](https://github.com/Yosef-Ibrahim/FreeBun/issues)
and say what happened, what you expected, and which map you were on. A
screenshot helps a lot.

Honest negative feedback is useful. "This part is boring" and "this looks bad"
are real answers, not rude ones.

GitHub Discussions are not turned on for this repository yet, so Issues are the
place to talk for now.

## How to help

- **Play and report.** The most useful thing right now.
- **Code.** Read `AGENTS.md` first; it explains the scenes, the scripts, the
  collision layers and the tuning. Small fixes and map improvements are welcome.
- **Art, audio, maps, dialogue.** Ideas are welcome in Issues.
- A full contribution guide (how to send a pull request, what gets accepted) is
  being written. Until it exists, open an issue first so we agree on the change
  before you spend time on it.

## Roadmap

`plan.md` is the design source of truth and holds the milestones and status log.
The near-term order is: runnable Windows and Linux builds (done, see Releases),
touch controls for Android, then the first public release. Nothing is promised
before it is tested.

## Menus

- **Start Game** opens the case screen. Pick a case, then **Load** (carry on
  where that case stands) or **New Game** (that case starts again at Night 1,
  which asks once before it erases anything).
- New Game goes to the levels screen: eight night cards in order, the cleared
  ones open, the rest visible but shut, and Endless after Night 8.
- **Settings** is four pages - Audio, Video, Controls, Gameplay - so a sound
  option is never in the same list as the field of view.
- Notifications are one thin strip along the top edge. It shows a line and
  leaves on its own.
- The museum opens from the title menu and closes with the **X** in its corner.

## Build from source (for developers)

Requirements: Godot 4.7.2 Standard. The project has no other dependencies, no
package manager and no network calls.

```sh
# open the project in the editor
godot --path . -e

# or run the game directly
godot --path .

# build the portable Windows exe (needs export templates)
godot --headless --path . --export-release "Windows Desktop" "build/windows/FreeBun.exe"
```

Headless checks used before any claim (they prove the code runs, not that it
feels right):

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 2400   # about 40 seconds
```

The project is plain GDScript. `scenes/` holds the scenes, `scripts/` the code,
`assets/` the original audio, icons and screenshots.

### Project documents

- [`AGENTS.md`](AGENTS.md): full technical handoff. Scene wiring, script APIs,
  collision layers, tuning tables.
- [`plan.md`](plan.md): design pillars, architecture decisions, milestones and
  the status log with what is verified and what is not.
- [`assets/CREDITS.md`](assets/CREDITS.md): where every asset comes from.

## License

MIT. This covers the code and the original assets in this repository (art,
audio, icon, screenshots). See [`LICENSE`](LICENSE).

All content is original. FreeBun is inspired by the loot-and-extract loop of
games such as R.E.P.O., but it uses no names, art, audio or code from them. If
you add a third-party asset, record it in `assets/CREDITS.md` with its name,
author, license and URL.
