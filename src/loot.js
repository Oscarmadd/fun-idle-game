import { ARMORS, GUNS, LEGENDARY } from './config.js';

/** `icon` names a drawing in sprites.js. */
export const ITEMS = [
  { id: 'wires', name: 'Copper wire', rarity: 'common', value: 18, icon: 'coil' },
  { id: 'soda', name: 'Glow soda', rarity: 'common', value: 14, icon: 'can' },
  { id: 'tape', name: 'Mixtape', rarity: 'common', value: 24, icon: 'tape' },
  { id: 'battery', name: 'Fuel cell', rarity: 'common', value: 30, icon: 'cell' },
  { id: 'meds', name: 'Sealed meds', rarity: 'uncommon', value: 62, icon: 'med' },
  { id: 'board', name: 'Circuit board', rarity: 'uncommon', value: 74, icon: 'chip' },
  { id: 'watch', name: 'Chrome watch', rarity: 'uncommon', value: 90, icon: 'watch' },
  { id: 'key', name: 'Vault key', rarity: 'rare', value: 210, icon: 'key', small: true },
  { id: 'gpu', name: 'Mining card', rarity: 'rare', value: 260, icon: 'chip', small: true },
  { id: 'intel', name: 'Encrypted drive', rarity: 'rare', value: 240, icon: 'drive', small: true },
  { id: 'idol', name: 'Jade idol', rarity: 'epic', value: 640, icon: 'idol', small: true },
  { id: 'core', name: 'Reactor shard', rarity: 'epic', value: 780, icon: 'shard', small: true },
];

export const LEGENDARIES = [
  { id: 'joystick', name: 'The Golden Joystick', rarity: 'legendary', value: 5000, icon: 'joystick', small: true },
  { id: 'cartridge', name: 'Unreleased Cartridge', rarity: 'legendary', value: 5200, icon: 'cartridge', small: true },
  { id: 'heart', name: 'Clockwork Heart', rarity: 'legendary', value: 5600, icon: 'heart', small: true },
  { id: 'crown', name: 'Crown of the Last Mayor', rarity: 'legendary', value: 6000, icon: 'crown', small: true },
];

const RARITY_WEIGHTS = [
  { rarity: 'common', weight: 56 },
  { rarity: 'uncommon', weight: 29 },
  { rarity: 'rare', weight: 12 },
  { rarity: 'epic', weight: 3 },
];

export function gunItem(id) {
  const rarity = ['common', 'uncommon', 'uncommon', 'rare'][GUNS[id].tier];
  return { id, name: GUNS[id].name, rarity, value: GUNS[id].value, icon: 'gun', gun: id };
}

export function armorItem(id) {
  return { id, name: ARMORS[id].name, rarity: id === 'heavy' ? 'rare' : 'uncommon', value: ARMORS[id].value, icon: 'vest', armor: id };
}

/** Chance that the next crate holds a legendary, after `misses` crates without one. */
export function legendaryChance(misses, foundBefore) {
  if (!foundBefore && misses + 1 >= LEGENDARY.firstBy) return 1;
  const { chance, softPity, hardPity } = LEGENDARY;
  if (misses < softPity) return chance;
  if (misses + 1 >= hardPity) return 1;
  return chance + ((1 - chance) * (misses + 1 - softPity)) / (hardPity - softPity);
}

/** Better rarities get likelier in deeper rooms. */
export function rollItem(rng, depth) {
  const weights = RARITY_WEIGHTS.map((w, i) => ({ ...w, weight: w.weight * (1 + i * 0.16 * depth) }));
  const { rarity } = rng.weighted(weights);
  return { ...rng.pick(ITEMS.filter((i) => i.rarity === rarity)) };
}

/**
 * Opens one crate. `luck` is `{ misses, found }` and is updated in place, so
 * the guarantee carries over from raid to raid.
 */
export function openCrate(rng, depth, luck) {
  const items = [rollItem(rng, depth)];
  if (rng.chance(0.45)) items.push(rollItem(rng, depth));
  if (rng.chance(0.07)) items.push(gunItem(rng.weighted([{ id: 'shotgun', weight: 5 }, { id: 'smg', weight: 4 }, { id: 'rifle', weight: 1 + depth * 0.5 }]).id));
  if (rng.chance(0.06)) items.push(armorItem(rng.chance(0.2 + depth * 0.05) ? 'heavy' : 'light'));
  if (rng.chance(legendaryChance(luck.misses, luck.found > 0))) {
    items.push({ ...rng.pick(LEGENDARIES) });
    luck.misses = 0;
    luck.found += 1;
  } else {
    luck.misses += 1;
  }
  return items;
}

export function searchCorpse(rng, depth, boss) {
  if (boss) return [rollItem(rng, depth + 6), rollItem(rng, depth + 6), rng.chance(0.5) ? gunItem('rifle') : armorItem('heavy')];
  const items = [];
  if (rng.chance(0.5)) items.push(rollItem(rng, 0));
  if (rng.chance(0.08)) items.push(gunItem(rng.chance(0.6) ? 'shotgun' : 'smg'));
  return items;
}

const pouchRank = (item) => (item.rarity === 'legendary' ? 1e6 : 0) + (item.quest ? 1e5 : 0) + (item.icon === 'key' ? 1e3 : 0) + item.value;

/**
 * Puts an item away. Small valuables go in the pouch first, pushing the least
 * valuable one out to the backpack. Returns where the item ended up.
 */
export function stow(bag, item) {
  const fits = item.small && (item.rarity === 'rare' || item.rarity === 'epic' || item.rarity === 'legendary');
  if (fits) {
    if (bag.pouch.length < bag.pouchSlots) {
      bag.pouch.push(item);
      return 'pouch';
    }
    const worst = bag.pouch.reduce((a, b) => (pouchRank(b) < pouchRank(a) ? b : a));
    if (pouchRank(item) > pouchRank(worst)) {
      bag.pouch[bag.pouch.indexOf(worst)] = item;
      stowInPack(bag, worst);
      return 'pouch';
    }
  }
  return stowInPack(bag, item);
}

function stowInPack(bag, item) {
  if (bag.pack.length < bag.packSlots) {
    bag.pack.push(item);
    return 'pack';
  }
  const worst = bag.pack.reduce((a, b) => (b.value < a.value ? b : a));
  if (item.value <= worst.value) return 'left';
  bag.pack[bag.pack.indexOf(worst)] = item;
  return 'pack';
}

export const totalValue = (items) => items.reduce((sum, i) => sum + i.value, 0);
