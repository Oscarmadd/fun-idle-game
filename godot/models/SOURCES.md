# Where the models come from

All of these are CC0: free to use for anything, with no credit required. Credit is given here anyway.

| In the game | Model | Made by | From |
| --- | --- | --- | --- |
| `pistol_*` (PM-9 pistol) | Service Pistol | Mateusz Sadek | https://polyhaven.com/a/service_pistol |
| `hand_*`, `skin_*` (your hands) | fps arms (rigged only), from MakeHuman | para | https://opengameart.org/content/fps-arms-rigged-only |

`tools/make_models.py` (run with Blender) splits the pistol into parts and closes both hands on every gun, using the shapes that `tools/dump_guns.gd` writes out. Run both again after changing a gun. `tools/pack_models.gd` then saves the results here.
`tools/see_grip.gd` photographs a gun in the hands from close up.
