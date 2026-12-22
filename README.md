# Greyline

An idle extraction shooter that runs in the browser. You gear up an operator, choose where they go, and watch them raid a valley: sneaking, taking cover, looting and getting out. Die and the gear is gone, except what's in the safe pouch.

## Play

```
npm start
```

Then open http://localhost:5173. There is nothing to install or build. It needs Node 20 or newer.

**In a raid:** 1 grenade, 2 heal, 3 hold, 4 extract. Tab opens the backpack, M the map. The mouse wheel or a pinch zooms, and a scope lets you zoom out farther.

**In the stash:** drag items, press R while dragging to turn them, double-click to equip or send to the stash.

## Work on it

| Command | What it does |
| --- | --- |
| `npm test` | Runs the tests |
| `node scripts/balance.mjs bold 40 sniper` | Plays 40 raids with one approach and kit, and prints survival, time and haul |
| `node scripts/career.mjs 40 3` | Plays a new player's first 40 raids, three times over, and prints how fast they progress |

Every number worth tuning is in `src/config.js`, with items in `src/items.js`, the hideout in `src/hideout.js`, vendors in `src/vendors.js` and jobs in `src/tasks.js`.

| Files | Job |
| --- | --- |
| `raid.js`, `map.js` | One raid from start to finish. No drawing, and the same seed always plays the same |
| `profile.js`, `grid.js`, `skills.js`, `market.js` | What the player owns between raids. The flea market's other players are simulated |
| `render.js`, `terrain.js`, `icons.js`, `audio.js` | All the art and sound, made in code |
| `menu.js`, `hud.js`, `items-view.js` | Screens outside and inside a raid |

Adding `?debug` to the address puts the running game on `window.game`.

## Not in yet

Scav runs, and raids that carry on while the game is closed. Raids do carry on in a background tab, for up to an hour.
