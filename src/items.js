import { ARMORS, GUNS, HELMETS, LEGENDARY, MODS, PACKS } from './config.js';

/**
 * Every item in the game. `about` says what it is, and `use` what it is for.
 * Hideout needs are looked up in hideout.js, so they are not repeated here.
 */
export const ITEMS = {
  // Guns
  pm9: { name: 'PM-9 pistol', kind: 'gun', size: [2, 1], value: 900, rarity: 'common', about: 'A tired service pistol. Fine up close, poor against armor.', use: 'Equip as your main gun.' },
  breaker: { name: 'Breaker 12 shotgun', kind: 'gun', size: [4, 1], value: 5200, rarity: 'common', about: 'Pump-action. Brutal inside buildings, useless across a field.', use: 'Equip for clearing rooms.' },
  kestrel: { name: 'Kestrel SMG', kind: 'gun', size: [3, 2], value: 8400, rarity: 'uncommon', about: 'Light and quick to aim. Struggles against class 3 armor.', use: 'Equip for close to mid range.' },
  kr5: { name: 'KR-5 carbine', kind: 'gun', size: [4, 2], value: 16500, rarity: 'uncommon', about: 'The dependable all-rounder. Beats class 3 armor.', use: 'Equip for most raids.' },
  vk308: { name: 'VK-308 battle rifle', kind: 'gun', size: [5, 2], value: 28000, rarity: 'rare', about: 'Heavy rounds that beat class 4 armor, with a hard kick.', use: 'Equip for long fights against armored enemies.' },
  longbow: { name: 'Longbow bolt rifle', kind: 'gun', size: [5, 1], value: 36000, rarity: 'rare', about: 'One slow, precise shot at a time. Usually one is enough.', use: 'Equip to engage from far away. Fit a marksman scope to pull the camera right back.' },
  // Attachments
  dot: { name: 'Red dot sight', kind: 'mod', size: [1, 1], value: 2400, rarity: 'uncommon', about: 'Lines up faster than iron sights.', use: 'Fits any sight slot. Aim 22% faster.' },
  scope4: { name: '4x scope', kind: 'mod', size: [2, 1], value: 6200, rarity: 'rare', about: 'Clear glass for medium range.', use: 'Fits any sight slot. See 60% farther, slightly slower to aim.' },
  scope8: { name: '8x marksman scope', kind: 'mod', size: [2, 1], value: 11500, rarity: 'rare', about: 'Built for the Longbow, but it fits anything.', use: 'Fits any sight slot. See almost three times farther and zoom the camera right out.' },
  brake: { name: 'Muzzle brake', kind: 'mod', size: [1, 1], value: 2900, rarity: 'uncommon', about: 'Vents gas sideways to tame the kick.', use: 'Fits any muzzle slot. 40% less recoil.' },
  suppressor: { name: 'Suppressor', kind: 'mod', size: [2, 1], value: 8800, rarity: 'rare', about: 'Heavy, scorched and worth every gram.', use: 'Fits any muzzle slot. Shots are heard from 70% less far away.' },
  bigmag: { name: 'Extended magazine', kind: 'mod', size: [1, 2], value: 3300, rarity: 'uncommon', about: 'More rounds, more weight.', use: 'Fits any magazine slot. Holds 50% more, reloads a little slower.' },
  fastmag: { name: 'Taped magazines', kind: 'mod', size: [1, 1], value: 2100, rarity: 'uncommon', about: 'Two magazines and a lot of tape.', use: 'Fits any magazine slot. Reload 30% faster.' },
  // Worn gear
  vest2: { name: 'Soft vest (class 2)', kind: 'armor', size: [2, 2], value: 4800, rarity: 'common', about: 'Stops pistol rounds, most of the time.', use: 'Wear it. Protects chest and stomach.' },
  plate3: { name: 'Plate carrier (class 3)', kind: 'armor', size: [3, 3], value: 15500, rarity: 'uncommon', about: 'Steel plates front and back.', use: 'Wear it. Protects chest and stomach.' },
  heavy4: { name: 'Assault armor (class 4)', kind: 'armor', size: [3, 3], value: 34000, rarity: 'rare', about: 'Stops carbine rounds, but you feel the weight.', use: 'Wear it. Strong protection, 10% slower.' },
  cap2: { name: 'Bump helmet (class 2)', kind: 'helmet', size: [2, 2], value: 3600, rarity: 'common', about: 'Better than nothing.', use: 'Wear it. Protects your head.' },
  helm3: { name: 'Combat helmet (class 3)', kind: 'helmet', size: [2, 2], value: 14000, rarity: 'rare', about: 'Dented once already, and it held.', use: 'Wear it. Good head protection.' },
  sling: { name: 'Sling bag', kind: 'pack', size: [2, 2], value: 1500, rarity: 'common', about: 'Room for 12 squares of loot.', use: 'Wear it to carry loot.' },
  field: { name: 'Field pack', kind: 'pack', size: [3, 3], value: 7400, rarity: 'uncommon', about: 'Room for 25 squares of loot.', use: 'Wear it to carry more loot.' },
  hauler: { name: 'Hauler rucksack', kind: 'pack', size: [4, 4], value: 21000, rarity: 'rare', about: 'Room for 42 squares of loot.', use: 'Wear it to carry the most loot.' },
  // Building materials
  bolts: { name: 'Box of bolts', kind: 'material', size: [1, 1], value: 420, rarity: 'common', about: 'Mixed sizes, mostly rusty.' },
  planks: { name: 'Bundle of planks', kind: 'material', size: [2, 1], value: 500, rarity: 'common', about: 'Dry enough to build with.' },
  tape: { name: 'Duct tape', kind: 'material', size: [1, 1], value: 380, rarity: 'common', about: 'Holds the hideout together.' },
  hose: { name: 'Rubber hose', kind: 'material', size: [1, 1], value: 520, rarity: 'common', about: 'Cracked, but it still holds pressure.' },
  wires: { name: 'Copper wiring', kind: 'material', size: [1, 1], value: 760, rarity: 'uncommon', about: 'Stripped from a wall.' },
  lamp: { name: 'Work lamp', kind: 'material', size: [1, 1], value: 680, rarity: 'uncommon', about: 'Cracked glass, working bulb.' },
  battery: { name: 'Car battery', kind: 'material', size: [2, 1], value: 2100, rarity: 'uncommon', about: 'Heavy, and it still has a charge.' },
  fuel: { name: 'Jerry can', kind: 'material', size: [1, 2], value: 2600, rarity: 'uncommon', about: 'Twenty litres of somebody else’s diesel.' },
  toolkit: { name: 'Tool set', kind: 'material', size: [2, 1], value: 3400, rarity: 'rare', about: 'Complete, which is rare out here.' },
  circuit: { name: 'Circuit board', kind: 'material', size: [1, 1], value: 2900, rarity: 'rare', about: 'Pulled from military radio gear.' },
  // Medical
  saline: { name: 'Saline bag', kind: 'medical', size: [1, 1], value: 900, rarity: 'uncommon', about: 'Sealed and in date.' },
  pills: { name: 'Painkillers', kind: 'medical', size: [1, 1], value: 620, rarity: 'common', about: 'Half a bottle.' },
  surgery: { name: 'Surgical kit', kind: 'medical', size: [2, 1], value: 4300, rarity: 'rare', about: 'Clean steel in a canvas roll.' },
  // Things that are only worth money
  smokes: { name: 'Carton of cigarettes', kind: 'valuable', size: [1, 1], value: 850, rarity: 'common', about: 'The old currency.' },
  lighter: { name: 'Engraved lighter', kind: 'valuable', size: [1, 1], value: 1900, rarity: 'uncommon', about: '“To M., for the road.”' },
  watch: { name: 'Mechanical watch', kind: 'valuable', size: [1, 1], value: 5400, rarity: 'rare', about: 'Still ticking.' },
  drive: { name: 'Encrypted drive', kind: 'valuable', size: [1, 1], value: 7200, rarity: 'rare', about: 'Somebody will want this back.' },
  gold: { name: 'Gold chain', kind: 'valuable', size: [1, 1], value: 8800, rarity: 'epic', about: 'Heavier than it looks.' },
  dossier: { name: 'Sealed dossier', kind: 'valuable', size: [1, 2], value: 14500, rarity: 'epic', about: 'Names, dates and photographs.' },
  // Legendaries
  icon: { name: 'Silver-framed icon', kind: 'trophy', size: [1, 1], value: 95000, rarity: 'legendary', about: 'Taken from a cathedral that no longer stands.' },
  bonds: { name: 'Pre-war bearer bonds', kind: 'trophy', size: [1, 1], value: 110000, rarity: 'legendary', about: 'Worthless or priceless, depending on who you ask.' },
  warden: { name: 'The Warden’s ledger', kind: 'trophy', size: [1, 1], value: 125000, rarity: 'legendary', about: 'Every bribe in the valley, in neat handwriting.' },
  cell: { name: 'Prototype power cell', kind: 'trophy', size: [1, 1], value: 140000, rarity: 'legendary', about: 'It is warm. It has been warm for eleven years.' },
};

const DEFAULT_USE = {
  material: 'Building material for the hideout.',
  medical: 'Medical supply for the hideout.',
  valuable: 'Only worth money. Sell it to a vendor or on the flea market.',
  trophy: 'A collector’s piece. Keep it for your trophy count, or sell it for a fortune.',
};
export const useOf = (id) => ITEMS[id].use ?? DEFAULT_USE[ITEMS[id].kind];

export const KIND_NAMES = {
  gun: 'Weapon', mod: 'Attachment', armor: 'Body armor', helmet: 'Helmet', pack: 'Backpack',
  material: 'Building material', medical: 'Medical supply', valuable: 'Valuable', trophy: 'Trophy',
};

let lastId = 0;
/** Keeps new ids clear of ones already used in a save. */
export const reserveIds = (upTo) => {
  lastId = Math.max(lastId, upTo);
};
export function makeItem(id, mods) {
  const item = { id, uid: ++lastId };
  if (ITEMS[id].kind === 'gun') item.mods = { ...mods };
  if (ITEMS[id].kind === 'armor') item.points = ARMORS[id].points;
  if (ITEMS[id].kind === 'helmet') item.points = HELMETS[id].points;
  return item;
}

export function valueOf(item) {
  const mods = Object.values(item.mods ?? {}).reduce((sum, id) => sum + (id ? ITEMS[id].value : 0), 0);
  const full = ARMORS[item.id]?.points ?? HELMETS[item.id]?.points;
  const wear = full ? 0.4 + (0.6 * item.points) / full : 1;
  return Math.round(ITEMS[item.id].value * wear + mods);
}

/** The gun's numbers with its attachments counted in. */
export function gunStats(item) {
  const out = { ...GUNS[item.id], view: MODS.iron.view };
  for (const id of Object.values(item.mods ?? {})) {
    if (!id) continue;
    const mod = MODS[id];
    if (mod.view) out.view = mod.view;
    for (const key of ['aim', 'spread', 'recoil', 'noise', 'mag', 'reload']) if (mod[key]) out[key] *= mod[key];
  }
  out.mag = Math.round(out.mag);
  return out;
}

// ---- Where things are found --------------------------------------------------

export const CONTAINERS = {
  crate: { name: 'Supply crate', time: 3, rolls: [1, 3], loot: { bolts: 9, planks: 7, tape: 8, hose: 7, wires: 6, lamp: 5, battery: 3, smokes: 4, fuel: 2 } },
  toolbox: { name: 'Toolbox', time: 2.6, rolls: [1, 2], loot: { bolts: 9, tape: 7, wires: 7, hose: 5, toolkit: 3, battery: 3, circuit: 2, fuel: 2 } },
  medbox: { name: 'Medical bag', time: 2.6, rolls: [1, 3], loot: { pills: 9, saline: 7, surgery: 2.4 } },
  drawers: { name: 'Drawers', time: 2.4, rolls: [1, 2], loot: { smokes: 8, pills: 5, tape: 4, lighter: 4, lamp: 4, watch: 2, drive: 1, gold: 0.7 } },
  guncase: { name: 'Weapon case', time: 3.6, rolls: [1, 2], loot: { dot: 6, brake: 5, fastmag: 6, bigmag: 5, scope4: 3, suppressor: 1.6, scope8: 1.4, breaker: 4, kestrel: 3, kr5: 2, vk308: 0.7, longbow: 0.7 } },
  gearbox: { name: 'Gear locker', time: 3.6, rolls: [1, 1], loot: { vest2: 6, cap2: 6, sling: 4, field: 3, plate3: 2.4, helm3: 1.4, heavy4: 0.7, hauler: 0.8 } },
  safe: { name: 'Safe', time: 5.5, rolls: [1, 3], loot: { watch: 5, drive: 5, gold: 4, dossier: 2.5, circuit: 3, lighter: 4 } },
};
const TROPHIES = Object.keys(ITEMS).filter((id) => ITEMS[id].kind === 'trophy');

const pickFrom = (rng, table) => rng.weighted(Object.entries(table).map(([id, weight]) => ({ id, weight }))).id;

export function randomMods(rng, chance) {
  const mods = {};
  for (const [slot, choices] of [['sight', ['dot', 'dot', 'scope4']], ['muzzle', ['brake', 'brake', 'suppressor']], ['magazine', ['fastmag', 'bigmag']]]) {
    if (rng.chance(chance)) mods[slot] = rng.pick(choices);
  }
  return mods;
}

/** Chance that the next container holds a legendary, after `misses` without one. */
export function legendaryChance(misses, foundBefore) {
  if (!foundBefore && misses + 1 >= LEGENDARY.firstBy) return 1;
  const { chance, softPity, hardPity } = LEGENDARY;
  if (misses < softPity) return chance;
  if (misses + 1 >= hardPity) return 1;
  return chance + ((1 - chance) * (misses + 1 - softPity)) / (hardPity - softPity);
}

/** Opens a container. `luck` is updated in place, so the guarantee carries over between raids. */
export function openContainer(rng, type, luck) {
  const { rolls, loot } = CONTAINERS[type];
  const items = Array.from({ length: rng.int(...rolls) }, () => {
    const id = pickFrom(rng, loot);
    return makeItem(id, id === 'longbow' ? { sight: 'scope8' } : randomMods(rng, 0.25));
  });
  if (rng.chance(legendaryChance(luck.misses, luck.found > 0))) {
    items.push(makeItem(rng.pick(TROPHIES)));
    luck.misses = 0;
    luck.found += 1;
  } else {
    luck.misses += 1;
  }
  return items;
}

export function searchBody(rng, enemy) {
  const items = [];
  const strong = enemy.kind !== 'scav';
  if (rng.chance(strong ? 0.75 : 0.4)) items.push(makeItem(enemy.gun.id, enemy.gun.mods));
  if (rng.chance(0.55)) items.push(makeItem(pickFrom(rng, CONTAINERS.drawers.loot)));
  if (strong && rng.chance(0.3)) items.push(makeItem(enemy.type.armor >= 4 ? 'heavy4' : enemy.type.armor === 3 ? 'plate3' : 'vest2'));
  if (enemy.kind === 'rival') items.push(makeItem(pickFrom(rng, CONTAINERS.crate.loot)), makeItem(pickFrom(rng, CONTAINERS.guncase.loot)));
  if (enemy.kind === 'boss') items.push(makeItem(pickFrom(rng, CONTAINERS.safe.loot)), makeItem(pickFrom(rng, CONTAINERS.safe.loot)), makeItem('helm3'));
  for (const item of items) {
    const full = ARMORS[item.id]?.points;
    if (full) item.points = Math.round(full * rng.range(0.35, 0.8));
  }
  return items;
}

export const packGrid = (pack) => (pack ? PACKS[pack.id] : { w: 0, h: 0 });
