import { PACKS, ROUNDS } from './config.js';
import { autoPut, makeGrid } from './grid.js';
import { CONTAINERS, ITEMS, gunStats, makeItem, randomMods } from './items.js';
import { makeRng } from './rng.js';

/** What a scavenger happens to own today: usually rubbish, now and then something good. */
export function scavKit(seed, night = false) {
  const rng = makeRng(seed ^ 0x5ca1);
  const pick = (choices) => rng.weighted(Object.entries(choices).map(([id, weight]) => ({ id, weight }))).id;
  const gun = makeItem(pick({ pm9: 30, breaker: 28, kestrel: 24, kr5: 10, harrow: 6, vk308: 1.5, mauler: 0.5 }), randomMods(rng, 0.15));
  const armor = rng.chance(0.45) ? makeItem(rng.chance(0.85) ? 'vest2' : 'plate3') : null;
  if (armor) armor.points = Math.round(armor.points * rng.range(0.4, 0.9));
  const pack = makeItem(pick({ sling: 60, field: 34, hauler: 6 }));
  const packGrid = makeGrid(PACKS[pack.id]);
  for (let i = rng.int(1, 3); i > 0; i--) autoPut(packGrid, makeItem(pick(rng.pick([CONTAINERS.crate, CONTAINERS.drawers, CONTAINERS.fridge]).loot)));
  gun.loaded = { type: 'std', n: Math.ceil(gunStats(gun).mag * 0.7) };
  const pockets = makeGrid({ w: 5, h: 1 });
  const rounds = `${ROUNDS[gun.id]}_std`;
  autoPut(pockets, makeItem(rounds, undefined, Math.ceil(ITEMS[rounds].stack * rng.range(0.6, 1))));
  for (const [id, n] of [['bandage', 2], ['medkit', 1], ['grenade', 1]]) autoPut(pockets, makeItem(id, undefined, n));
  return { gun, armor, helmet: rng.chance(0.25) ? makeItem('cap2') : null, eyes: night ? makeItem('torch') : null, pack, packGrid, pockets, pouch: makeGrid({ w: 0, h: 0 }) };
}
