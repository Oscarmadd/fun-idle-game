# Greyline, first person

Greyline as a first-person game in Godot 4.8. Get ready in the menus, raid the valley or the harbor, and carry out what you find. The browser version in the rest of this repository is separate, and its prices, jobs and items are copied here by `tools/export_data.mjs`.

## Play

1. Open Godot 4.8, choose **Import** and pick `project.godot` in this folder.
2. Press **F5**.

Or run `Greyline.exe` if you have it. To make one, install the export templates in Godot, then use **Project > Export > Windows**.

| Key | Does |
| --- | --- |
| W A S D, Shift, C, Space | Move, run, crouch, jump |
| Q, E | Lean left or right while held |
| Mouse | Fire and aim |
| 1, 2, mouse wheel | Change guns |
| R, T | Reload, change the kind of rounds |
| H, X, G | Medkit, bandage, grenade |
| N, M | Night gear, map |
| F | Search a body or container, open a locked room |
| Tab | Backpack |
| Esc | Pause and settings |

The game saves itself in Godot's user folder. Each finished run adds a line to `perf_log.txt` here, or beside the exe, with the frame rate, settings and graphics card.

## Work on it

| File | Job |
| --- | --- |
| `scripts/tune.gd` | Every number worth tuning |
| `scripts/main.gd` | Starts and ends a raid, lights, settings |
| `scripts/world.gd`, `blocks.gd` | What every map is built from, and how enemies find their way and their cover |
| `scripts/valley.gd`, `docks.gd` | One file for each map: its places, starts, ways out, locked rooms and routes. `MAPS` in `main.gd` lists them |
| `scripts/chart.gd`, `door.gd` | The paper map, and the doors of locked rooms |
| `scripts/player.gd` | Moving, the gun and the hands |
| `scripts/enemy.gd` | What enemies notice, decide and look like |
| `scripts/body.gd` | Body parts, armor, helmets and bleeding, for everyone |
| `scripts/ragdoll.gd` | How bodies fall |
| `scripts/blocks.gd`, `models.gd`, `looks.gd` | Shapes, guns and paint, all made in code |
| `scripts/data.gd`, `carry.gd`, `haul.gd` | Items, grids, and what someone carries |
| `scripts/profile.gd`, `market.gd`, `workshop.gd` | Everything kept between raids: money, jobs, skills, flea market, hideout |
| `scripts/menu.gd`, `bag.gd`, `board.gd`, `ui.gd` | The menus, the raid backpack, and dragging items about |
| `scripts/box.gd` | Containers that open, and things on the ground |
| `scripts/guns.gd` | How every gun and attachment looks and works |
| `data/game.json` | Made by `tools/export_data.mjs` from the browser version. Don't edit it |
| `data/more.json` | What only this version has: guns, attachments, map names, keys, jobs and a boss |
| `scripts/fx.gd`, `sfx.gd` | Sparks, smoke, tracers and sound |
| `scripts/hud.gd`, `screens.gd`, `meter.gd` | Everything written on screen, and the frame counter |
| `tools/make_sounds.py` | Makes the near misses, wind and raid-end chords |
| `tools/cut_sounds.py` | Cuts the recordings in `tools/recordings/` into the other files in `sounds/` (sources: `sounds/SOURCES.md`) |

## Check it

| Command | Does |
| --- | --- |
| `godot --headless --fixed-fps 60 --path . res://tests/raids.tscn -- 10` | A bot plays 10 raids, looting as it goes, and prints how they went. It gets out alive about two times in five, going to the two nearest places. Add `night`, `drifter` or `docks` for those |
| `godot --headless --fixed-fps 60 --path . res://tests/rules.tscn` | Tries loading, swapping, grenades, sway, trading, dying, saving, maps, keys, night gear and drifter runs |
| `godot --path . res://tests/look.tscn -- <folder> menus` | Takes pictures of the menus, or with `guns`, `search`, `chart` or `places farm clinic:fog motel:clear:nvg`, of those |
| `godot --path . --script res://tools/gun_icons.gd` | Redraws the gun icons after a gun's shape changes |
