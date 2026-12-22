# Greyline, first person

A small test of Greyline as a first-person game in Godot 4.8: one area, one gun and four people who shoot back, with a frame counter. The browser version in the rest of this repository is separate and unchanged.

## Play

1. Open Godot 4.8, choose **Import** and pick `project.godot` in this folder.
2. Press **F5**.

Or run `Greyline.exe` if you have it. To make one, install the export templates in Godot, then use **Project > Export > Windows**.

The controls are on the start screen. Each finished run adds a line to `perf_log.txt` here, or beside the exe, with the frame rate, settings and graphics card.

## Work on it

| File | Job |
| --- | --- |
| `scripts/tune.gd` | Every number worth tuning |
| `scripts/main.gd` | Starts and ends a raid, lights, settings |
| `scripts/world.gd` | The map, and how enemies find their way and their cover |
| `scripts/player.gd` | Moving, the gun and the hands |
| `scripts/enemy.gd` | What enemies notice, decide and look like |
| `scripts/body.gd` | Body parts, armor, helmets and bleeding, for everyone |
| `scripts/ragdoll.gd` | How bodies fall |
| `scripts/blocks.gd`, `models.gd`, `looks.gd` | Shapes, guns and paint, all made in code |
| `scripts/fx.gd`, `sfx.gd` | Sparks, smoke, tracers and sound |
| `scripts/hud.gd`, `screens.gd`, `meter.gd` | Everything written on screen, and the frame counter |
| `tools/make_sounds.py` | Makes the shots, near misses, wind and raid-end chords |
| `tools/cut_sounds.py` | Cuts the recordings in `tools/recordings/` into the other files in `sounds/` (sources: `sounds/SOURCES.md`) |

`godot --headless --fixed-fps 60 --path . res://tests/raids.tscn -- 10` has a bot play 10 raids and prints how they went. It gets out alive about three times in four.
