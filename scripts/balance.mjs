/**
 * Has a bot play many raids and prints how they went for a few kits.
 * Usage: node scripts/balance.mjs [raids] [kit] [conditions]
 * Conditions are any of night, torch, nvg, thermal, hp, ap, sharp, or a kind of weather.
 */
import { EYES, PACKS, ROUNDS, WEATHER } from '../src/config.js';
import { autoPut, makeGrid } from '../src/grid.js';
import { ITEMS, gunStats, makeItem } from '../src/items.js';
import { Raid } from '../src/raid.js';
import { playOut } from './bot.mjs';

const [count = 60, onlyKit, ...conditions] = process.argv.slice(2);
const KITS = {
  empty: () => ({ gun: makeItem('pm9') }),
  starter: () => ({ gun: makeItem('kr5'), armor: makeItem('vest2') }),
  solid: () => ({ gun: makeItem('kr5', { sight: 'dot', muzzle: 'brake' }), armor: makeItem('plate3'), helmet: makeItem('cap2') }),
  sniper: () => ({ gun: makeItem('longbow', { sight: 'scope8' }), second: makeItem('pm9'), armor: makeItem('plate3'), helmet: makeItem('cap2') }),
  best: () => ({ gun: makeItem('vk308', { sight: 'scope4', muzzle: 'brake', magazine: 'bigmag' }), armor: makeItem('heavy4'), helmet: makeItem('helm3') }),
};
const WEATHERS = Object.keys(WEATHER).flatMap((id) => Array(WEATHER[id].weight).fill(id));
const has = (id) => conditions.includes(id);
const sky = conditions.find((id) => WEATHER[id]);
const eyes = conditions.find((id) => EYES[id]);
const rounds = conditions.find((id) => id === 'hp' || id === 'ap');
const middle = (list) => [...list].sort((a, b) => a - b)[Math.floor(list.length / 2)] ?? 0;
const mean = (list) => list.reduce((s, n) => s + n, 0) / (list.length || 1);

for (const [name, kit] of Object.entries(KITS)) {
  if (onlyKit && onlyKit !== 'all' && onlyKit !== name) continue;
  const luck = { misses: 0, found: 1 };
  const done = [];
  const began = performance.now();
  for (let seed = 1; seed <= Number(count); seed++) {
    const worn = kit();
    const pockets = makeGrid({ w: 5, h: 1 });
    for (const gun of [worn.gun, worn.second].filter(Boolean)) {
      gun.loaded = { type: rounds ?? 'std', n: gunStats(gun).mag };
      for (let k = 0; k < 2; k++) autoPut(pockets, makeItem(`${ROUNDS[gun.id]}_${rounds ?? 'std'}`));
    }
    for (const id of ['bandage', 'medkit']) autoPut(pockets, makeItem(id));
    const raid = playOut(new Raid({
      seed, luck, night: has('night'), weather: sky ?? WEATHERS[(seed * 37) % WEATHERS.length],
      kit: { ...worn, pockets, eyes: eyes ? makeItem(eyes) : null, pack: makeItem('field'), packGrid: makeGrid(PACKS.field) },
    }), has('sharp') ? { reaction: 0.2, wobble: 0.015 } : {});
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
    '| rounds left', middle(alive.map((r) => [...r.kit.packGrid.items, ...r.kit.pockets.items].filter((i) => ITEMS[i.id].kind === 'ammo').reduce((n, i) => n + i.count, 0))),
    '| haul', Math.round(middle(alive.map((r) => r.lootValue))),
    '| accuracy', `${Math.round(mean(done.map((r) => r.stats.hits / (r.stats.shots || 1))) * 100)}%`,
    '| died to', JSON.stringify(killers), `| ${Math.round((performance.now() - began) / count)}ms each`,
  );
}
