# FreeBun

A comedy-horror physics looting game. Sneak into an abandoned place with your
two robot buddies, carry fragile valuables to the green extraction pad, hit the
quota, and try not to get flattened by very silly monsters.

FreeBun is open source (MIT, code and assets), single player, and fully offline.
It is **in development**: there is no store page and no ready-to-run download
yet. See [Play it](#play-it) for the two honest options today.

![FreeBun main menu](assets/screenshots/menu.jpg)

## Play it

**Option 1: from source (works today, about 10 minutes).**
You need Godot, the free game engine, and nothing else.

1. Download the project: open
   [github.com/Yosef-Ibrahim/FreeBun](https://github.com/Yosef-Ibrahim/FreeBun)
   and click **Code → Download ZIP**, then unzip it (for example to
   `D:\FreeBun`). If you have Git, `git clone https://github.com/Yosef-Ibrahim/FreeBun.git`
   does the same.
2. Install **Godot 4.7.2, Standard build** (not the .NET build) from
   <https://godotengine.org/download/windows/>. It is one `.exe` file, no
   installer. Put it anywhere.
3. In Godot press **Import**, pick the `project.godot` file inside the FreeBun
   folder, then **Import & Edit**. The first import takes about a minute.
4. Press **F5**. Click the game window to catch the mouse, and press **Esc** for
   the pause menu.

Use Godot **4.7.2**. Other 4.x versions may refuse the project files.

> The repository is still private while it is prepared for a public launch, so
> the download link above does not work for people outside the project yet. It
> starts working the day the repository is made public.

**Option 2: a ready-to-run Windows build.** Not available yet. The first
release is planned with a portable `.zip` that needs no Godot; it is not built
or published at the time of writing, so no download link is offered here.

### Platforms

| Platform | State |
|---|---|
| Windows 10/11 | Runs from source. This is where it is developed and tested |
| Linux | Should run from source; never tested on a Linux machine |
| Android | A debug APK builds, but there are no touch controls yet, so it is not playable on a phone |
| macOS / iOS | Not started |
| Browser (HTML5) | Not started |

## What it looks like

| | |
|---|---|
| ![Storage room](assets/screenshots/storage.jpg) | ![Shelves and loot](assets/screenshots/storage_pad.jpg) |
| ![The Pyramid](assets/screenshots/pyramid.jpg) | |

These are real in-game screenshots of the current build, taken at 1280x720.
Not a mockup, not a render.

## What is in it

- **Physics looting.** Grab, carry, throw and drop. Heavy items slow you down
  and hard impacts knock value off them.
- **Two AI buddies, Bolt and Rusty.** They pick up loot on their own, carry it
  to the pad, and take orders: fetch, stay, distract a monster, regroup. They
  also give you a spark of their own energy when you ask.
- **Team lifts.** A few items are too heavy for one person. Grab one and a
  buddy runs over to take the other side.
- **A towable cart** that follows your path through doorways, and unloads onto
  the pad when you get it there.
- **Six maps**: Storage, Cold Storage, The Vault, The Boiler Room, The Toy Attic
  and the huge Pyramid. Each has its own palette, loot mix and monsters.
- **Monsters with jobs.** One sees you, one hears you, and The Collector steals
  loose loot and hides it.
- **Crouching and hiding.** Low cover breaks line of sight, and crates let you
  wait out a monster.
- **A run shop and a museum** that keeps every item you ever extracted.
- **Three difficulty modes** with an optional, bounded help mode after two
  failed runs in a row.
- **Six to fifteen minutes per run**, so shuttling loot is a plan, not a race.

## Controls

| Action | Key |
|---|---|
| Move / look | WASD / mouse |
| Sprint / crouch | Shift / Ctrl |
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
The near-term order is: a runnable Windows build, touch controls for Android,
then a first public release. Nothing is promised before it is tested.

## Build from source (for developers)

Requirements: Godot 4.7.2 Standard. The project has no other dependencies, no
package manager and no network calls.

```sh
# open the project in the editor
godot --path . -e

# or run the game directly
godot --path .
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
