/**
 * Plays many raids without drawing them and prints how they went.
 * Usage: node scripts/balance.mjs [careful|balanced|greedy|gear] [raids]
 */
import { STYLES } from '../src/config.js';
import { Raid } from '../src/raid.js';
import { bank, equip, newStash } from '../src/stash.js';

const [only, count] = process.argv.slice(2);
const raids = Number(count ?? 100);
const middle = (list) => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)];
const mean = (list) => list.reduce((s, n) => s + n, 0) / list.length;
const pct = (n) => `${Math.round(n * 100)}%`;

function play(options) {
  const raid = new Raid(options);
  while (!raid.result && raid.time < 600) raid.step(1 / 30);
  if (!raid.result) console.log(`stuck: seed ${options.seed} ${raid.op.state} at ${Math.round(raid.op.x)},${Math.round(raid.op.y)}`);
  return raid;
}

for (const style of Object.keys(STYLES)) {
  if (only && only !== style) continue;
  const stash = newStash();
  const done = [];
  for (let i = 0; i < raids; i++) {
    const { gun, armor } = equip(stash);
    const { result } = play({ seed: 1000 + i, gun, armor, style, luck: stash.luck, heat: stash.streak });
    if (!result) continue;
    bank(stash, result);
    done.push(result);
  }
  const hours = done.reduce((s, r) => s + r.time, 0) / 3600;
  console.log(
    style.padEnd(9), 'survived', pct(done.filter((r) => r.survived).length / done.length),
    '| typical raid', `${Math.round(middle(done.map((r) => r.time)))}s`,
    '| longest', `${Math.round(Math.max(...done.map((r) => r.time)))}s`,
    '| crates', mean(done.map((r) => r.crates)).toFixed(1),
    '| kills', mean(done.map((r) => r.kills)).toFixed(1),
    '| raids at top heat', pct(done.filter((r) => r.heat >= 10).length / done.length),
    '| money/hour', Math.round((stash.money - 400) / hours),
    '| legendaries/hour', (stash.luck.found / hours).toFixed(2),
  );
}
if (!only || only === 'gear') {
  for (const gun of ['pistol', 'shotgun', 'smg', 'rifle']) {
    const row = ['none', 'light', 'heavy'].map((armor) => {
      let ok = 0;
      for (let i = 0; i < raids; i++) ok += play({ seed: 5000 + i, gun, armor }).result?.survived ? 1 : 0;
      return `${armor} ${pct(ok / raids)}`;
    });
    console.log(gun.padEnd(8), row.join(' | '));
  }
}
