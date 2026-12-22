# Greyline

A top-down extraction shooter that runs in the browser. You gear up, go into a valley full of people who want you dead, search it by hand and try to walk out. Die and the gear is gone, except what's in the safe pouch.

The first version, where you watch an operator raid by itself, is kept as it was in `idle/`.

## Play

```
npm start
```

Then open http://localhost:5173. There is nothing to install or build. It needs Node 20 or newer.

You need a mouse and keyboard. WASD moves, the mouse aims, left click fires and right click takes careful aim. Shift sprints, C crouches, R reloads, E searches, Q uses a medkit, X uses a bandage, G throws a grenade, 1 and 2 switch weapons, T switches rounds, Tab opens the backpack and M the map. Esc pauses and lists all of this.

Rounds are real: a reload uses what's in your pockets, backpack and pouch. Everyone who dies leaves their gun and some rounds for it. Bandages, medkits and grenades work the same way: you use what you carry.

The idle version is at http://localhost:5173/idle/ and has its own save.

## Work on it

| Command | What it does |
| --- | --- |
| `npm test` | Runs the tests |
| `node scripts/balance.mjs 40 sniper` | Has a bot play 40 raids with one kit, and prints survival, time and haul. Add conditions such as `night nvg` or `fog ap` after the kit |
| `node scripts/career.mjs 40 3` | Has a bot play a new player's first 40 raids, three times over, and prints how fast they progress |

Every number worth tuning is in `src/config.js`, with items in `src/items.js`, the hideout in `src/hideout.js`, recipes in `src/crafts.js`, vendors in `src/vendors.js` and jobs in `src/tasks.js`.

| Files | Job |
| --- | --- |
| `raid.js`, `map.js` | One raid from start to finish. No drawing. `raid.input` is the only way in, so a bot and a keyboard look the same to it |
| `carry.js`, `grid.js`, `drag.js` | Moving gear between slots, grids and the ground, in the stash and mid-raid |
| `controls.js` | Keyboard and mouse |
| `profile.js`, `skills.js`, `market.js` | What the player owns between raids. The flea market's other players are simulated |
| `workshop.js`, `scav.js` | What the hideout gets on with while you are away, and what a scav turns up wearing |
| `render.js`, `terrain.js`, `icons.js`, `audio.js` | All the art and sound, made in code |
| `menu.js`, `hideout-view.js`, `hud.js`, `items-view.js` | Screens outside and inside a raid |

Adding `?debug` to the address puts the running game on `window.game`.

## Not in yet

Touch or gamepad controls, daily jobs and other maps.
