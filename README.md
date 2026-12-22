# Neon Exfil (working title)

An idle extraction shooter you watch. Your operator raids a rainy neon city on their own, fights looters, searches crates and tries to get out alive. Die, and only the safe pouch comes home.

This is the first build, a "watch test" of one zone. It has no dependencies and no build step.

## Play it

```
npm start
```

Then open http://localhost:5173.

## Work on it

| Command | What it does |
| --- | --- |
| `npm test` | Runs the tests |
| `npm run balance` | Plays hundreds of raids without drawing them, and prints survival, length and loot |
| `npm run balance -- balanced 200` | The same for one play style |

| File | What is in it |
| --- | --- |
| `src/config.js` | Every number worth tuning: guns, enemies, odds, prices |
| `src/raid.js` | One raid: the operator, enemies, bullets and extraction. No drawing |
| `src/map.js` | Builds a random zone and finds routes through it |
| `src/loot.js` | Items, crates, legendary odds and the pouch |
| `src/stash.js` | What carries over between raids |
| `src/render.js`, `src/sprites.js` | Drawing, lighting and pixel art |
| `src/audio.js` | Synthesised sounds |
| `src/main.js` | The game loop, screen panels and saving |
