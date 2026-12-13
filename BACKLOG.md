# FreeBun follow-up backlog

Ordered by importance. Status is honest: nothing here is a human playtest.

| # | Item | Status |
|---|---|---|
| 1 | Human playtest, 20 minutes on two maps | **Blocked on a person.** Nothing else can replace it. |
| 2 | Decide on the UI restyle | **Done.** All eight restyled screens were opened and looked at one by one at 1280x720, one layout fix was made (run-results buttons in a 4-column grid) and the work is committed. Screenshots in `assets/screenshots/ui/`. |
| 3 | Save backup and restore helper | **Done.** `Backup Save.bat` and `Restore Save.bat` copy `save.cfg` out of the project and put it back with a byte check. |
| 4 | Fresh screenshots for the README | **Done (partial).** Three monster shots and one Pyramid hall shot taken at 1280x720 from a fixed camera. The old Storage shots are gone because they showed the previous UI. Room shots are plain and can be retaken after the UI decision. |
| 5 | Prove the monster look up close | **Done.** `monster_eyes`, `monster_warden` and `monster_pharaoh` show the new eye, thorns, fangs, claws and Egyptian gear. Only three of the monsters were framed. |
| 6 | Map balance review (time vs size, walk length) | **Not started.** Needs numbers per map, not guesses. |
| 7 | Decor readability (props that look dark or floating) | **Partly done.** A headless check now proves no prop passes a wall, sinks under the floor or floats away from both the floor and a wall on all six maps. Light and colour still need a human eye. |
| 8 | Git branch cleanup | **Done.** Both old branches were merged into `main`, so `feature/freebun-standalone-lan` and `feature/freebun-mobile` were deleted locally, and the stale `origin/feature/freebun-mobile` was deleted on GitHub. Only `main` and `feature/open-source-community` remain. The branch is 6 commits ahead of `main` and needs a pull request. |
| 9 | Sound for the new decor (steam, wood) | **Not started.** Needs new entries in `Sfx`, and a sound choice is an art call. |
| 10 | One kept check for the dressing layer | **Done.** `tests/dressing_check.tscn` runs headless: `godot --headless --path . res://tests/dressing_check.tscn`. Exit code 0 means no prop passes a wall, sinks under the floor or floats. |

## How to run the dressing check

```sh
"/d/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless \
  --path "D:/Self Study programming/FreeBun" "res://tests/dressing_check.tscn"
```

It loads each level scene on its own, so it does not touch `save.cfg`.
