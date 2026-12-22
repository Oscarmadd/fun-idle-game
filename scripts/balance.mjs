/**
 * Plays many raids without drawing them and prints how they went for a few kits.
 * Usage: node scripts/balance.mjs [stance] [raids] [kit] [conditions]
 * Conditions are any of night, torch, nvg, thermal, hp, ap, keys, or a kind of weather.
 */
import { EYES, PACKS, ROUNDS, STANCES, WEATHER } from '../src/config.js';
import { makeGrid } from '../src/grid.js';
import { ITEMS, makeItem } from '../src/items.js';
import { Raid } from '../src/raid.js';

const [only = 'standard', count = 60, onlyKit, ...conditions] = process.argv.slice(2);
const KITS = {
  empty: () => ({}),
  starter: () => ({ gun: makeItem('kr5'), armor: makeItem('vest2') }),
  solid: () => ({ gun: makeItem('kr5', { sight: 'dot', muzzle: 'brake' }), armor: makeItem('plate3'), helmet: makeItem('cap2') }),
  sniper: () => ({ gun: makeItem('longbow', { sight: 'scope8' }), armor: makeItem('plate3'), helmet: makeItem('cap2') }),
  best: () => ({ gun: makeItem('vk308', { sight: 'scope4', muzzle: 'brake', magazine: 'bigmag' }), armor: makeItem('heavy4'), helmet: makeItem('helm3') }),
};
const WEATHERS = Object.keys(WEATHER).flatMap((id) => Array(WEATHER[id].weight).fill(id));
const has = (id) => conditions.includes(id);
const sky = conditions.find((id) => WEATHER[id]);
const eyes = conditions.find((id) => EYES[id]);
const rounds = conditions.find((id) => id === 'hp' || id === 'ap');
const middle = (list) => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)] ?? 0;
const mean = (list) => list.reduce((s, n) => s + n, 0) / (list.length || 1);
if (!STANCES[only]) throw new Error(`Unknown stance ${only}. Try ${Object.keys(STANCES).join(', ')}`);

for (const [name, kit] of Object.entries(KITS)) {
  if (onlyKit && onlyKit !== 'all' && onlyKit !== name) continue;
  const luck = { misses: 0, found: 1 };
  const done = [];
  const began = performance.now();
  for (let seed = 1; seed <= Number(count); seed++) {
    const worn = kit();
    const raid = new Raid({
      seed, stance: only, luck, night: has('night'), weather: sky ?? WEATHERS[(seed * 37) % WEATHERS.length],
      ammo: rounds && { rounds: ROUNDS[worn.gun?.id ?? 'pm9'], type: rounds },
      keys: has('keys') ? Object.keys(ITEMS).filter((id) => ITEMS[id].kind === 'key').map((id) => makeItem(id)) : [],
      kit: { ...worn, eyes: eyes ? makeItem(eyes) : null, pack: makeItem('field'), packGrid: makeGrid(PACKS.field) },
    });
    while (!raid.result && raid.time < 1300) raid.step(1 / 30);
    if (!raid.result) {
      console.log(`stuck: ${name} seed ${seed} ${raid.status} at ${Math.round(raid.op.x / 16)},${Math.round(raid.op.y / 16)}`);
      continue;
    }
    done.push(raid.result);
  }
  const alive = done.filter((r) => r.survived);
  const killers = {};
  for (const r of done) if (r.killer) killers[r.killer.name] = (killers[r.killer.name] ?? 0) + 1;
  console.log(
    name.padEnd(8), `survived ${Math.round((alive.length / done.length) * 100)}%`,
    '| typical', `${Math.round(middle(alive.map((r) => r.time)))}s`, '| longest', `${Math.round(Math.max(...done.map((r) => r.time)))}s`,
    '| kills', mean(done.map((r) => r.stats.killList.length)).toFixed(1),
    '| containers', mean(done.map((r) => r.stats.containers)).toFixed(1),
    '| vaults', mean(done.map((r) => r.stats.vaults)).toFixed(1),
    '| haul', Math.round(middle(alive.map((r) => r.lootValue))),
    '| accuracy', `${Math.round(mean(done.map((r) => r.stats.hits / (r.stats.shots || 1))) * 100)}%`,
    '| died to', JSON.stringify(killers), `| ${Math.round((performance.now() - began) / count)}ms each`,
  );
}
