/**
 * The hideout. Each station has levels, and each level is
 * [money, minutes to build, items, what it gives, effect, stations needed first, player level].
 * Effects of different stations stack. See STACKS for how.
 */
const level = ([money, minutes, needs, gives, effect = {}, after = {}, rank = 1]) => ({ money, minutes, needs, gives, effect, after, rank });
const station = (name, group, about, levels, extra = {}) => ({ name, group, about, levels: levels.map(level), ...extra });

export const GROUPS = { bones: 'The basics', work: 'Workshops', life: 'Living space', edge: 'Raid support', earn: 'Income' };

export const ROOMS = {
  // ---- The basics
  storage: station('Storage', 'bones', 'Shelves, hooks and a door that locks.', [
    [6000, 0, { planks: 3, bolts: 3 }, '4 more rows of stash', { rows: 4 }],
    [20000, 20, { planks: 4, bolts: 5, toolkit: 1 }, '10 more rows of stash', { rows: 10 }, {}, 5],
    [70000, 90, { planks: 6, pipe: 3, cement: 2, toolkit: 1 }, '16 more rows of stash', { rows: 16 }, { security: 1 }, 12],
    [180000, 240, { pipe: 6, cement: 4, motor: 2, toolkit: 2 }, '24 more rows of stash', { rows: 24 }, { security: 2 }, 22],
  ]),
  generator: station('Generator', 'bones', 'Burns jerry cans and powers everything with a wire. Without it, workshops crawl along at a quarter of the speed.', [
    [5000, 0, { hose: 2, wires: 2, bolts: 1 }, 'Power for the hideout. The tank holds 1 jerry can', { tank: 1 }],
    [24000, 30, { hose: 3, motor: 1, battery: 1 }, 'The tank holds 2 jerry cans', { tank: 2 }, { vents: 1 }, 6],
    [80000, 120, { motor: 2, gauge: 2, fuse: 2, battery: 2 }, 'The tank holds 4 jerry cans', { tank: 4 }, { vents: 2 }, 14],
  ]),
  vents: station('Ventilation', 'bones', 'Fans and ducts, so the workshops can run without choking anyone.', [
    [4000, 0, { fan: 1, tape: 1, bolts: 2 }, 'Crafting is 5% faster', { craftSpeed: 0.95 }],
    [18000, 25, { fan: 2, pipe: 2, hose: 2 }, 'Crafting is 10% faster', { craftSpeed: 0.9 }, { generator: 1 }, 6],
    [60000, 90, { fan: 3, motor: 2, filter: 2 }, 'Crafting is 20% faster', { craftSpeed: 0.8 }, { generator: 2 }, 14],
  ]),
  security: station('Security', 'bones', 'A better door, a hidden safe, and people who owe you favours.', [
    [9000, 10, { bolts: 4, pipe: 1, wires: 1 }, 'The safe pouch grows to 6 squares', { pouch: 1 }],
    [40000, 60, { cement: 3, pipe: 2, fuse: 1 }, 'Each piece of gear you die in has a 12% chance to be brought back', { pouch: 1, recover: 0.12 }, { lights: 1 }, 9],
    [130000, 240, { cement: 4, circuit: 3, motor: 1, usb: 2 }, 'The safe pouch grows to 9 squares, and gear has a 20% chance to come back', { pouch: 2, recover: 0.2 }, { intel: 2, lights: 2 }, 18],
  ]),
  lights: station('Lighting', 'bones', 'The difference between a home and a hole in the ground.', [
    [3500, 0, { lamp: 1, wires: 1 }, 'Skills grow 5% faster while powered', { skillGain: 1.05 }],
    [15000, 20, { lamp: 3, wires: 3, fuse: 1 }, 'Skills grow 10% faster while powered', { skillGain: 1.1 }, { generator: 1 }, 6],
    [55000, 60, { lamp: 4, circuit: 1, fuse: 2 }, 'Skills grow 20% faster while powered', { skillGain: 1.2 }, { generator: 2 }, 15],
  ], { power: true }),
  heating: station('Heating', 'bones', 'Nobody shoots straight with cold hands, or takes a hit well either.', [
    [4500, 0, { pipe: 1, planks: 2, hose: 1 }, 'You take 3% less damage', { damage: 0.97 }],
    [21000, 30, { pipe: 3, gauge: 1, cement: 1 }, 'You take 6% less damage', { damage: 0.94 }, { vents: 1 }, 7],
    [75000, 120, { pipe: 5, motor: 1, gauge: 2, fuel: 1 }, 'You take 10% less damage', { damage: 0.9 }, { vents: 2, generator: 2 }, 16],
  ]),

  // ---- Workshops
  workbench: station('Workbench', 'work', 'Guns come apart here, and some go back together better.', [
    [5000, 0, { planks: 2, bolts: 3, tape: 1 }, 'Craft attachments and gun parts', {}],
    [26000, 30, { toolkit: 1, bolts: 4, lamp: 1, parts: 1 }, 'New recipes, and guns reload 6% faster', { reload: 0.94 }, { lights: 1 }, 7],
    [90000, 120, { toolkit: 2, motor: 1, parts: 3, fuse: 1 }, 'New recipes, and guns reload 12% faster', { reload: 0.88 }, { lights: 2, armory: 1 }, 15],
  ]),
  medbay: station('Medbay', 'work', 'Treats wounds and packs your medical supplies.', [
    [4000, 0, { pills: 2, saline: 1, planks: 1 }, 'Craft bandages, medkits and medical supplies, and heal 5% faster', { healSpeed: 0.95 }],
    [22000, 25, { saline: 3, lamp: 1, surgery: 1 }, 'New recipes, heal 15% faster, and 1 in 10 medkits and bandages isn’t used up', { healSpeed: 0.85, thrift: 0.1 }, { water: 1 }, 6],
    [80000, 120, { surgery: 2, reagent: 2, fan: 1, battery: 1 }, 'New recipes, heal 30% faster, and 1 in 4 medkits and bandages isn’t used up', { healSpeed: 0.7, thrift: 0.25 }, { water: 2, generator: 2 }, 14],
  ]),
  washroom: station('Washroom', 'work', 'Doubles as a sewing room, a laundry and a place to think.', [
    [3500, 0, { pipe: 1, hose: 1, tape: 1 }, 'Craft bags, filters and patched-up odds and ends', {}],
    [17000, 25, { pipe: 2, paint: 1, cloth: 2 }, 'New recipes, and bleeding hurts you 20% less', { bleed: 0.8 }, { water: 1 }, 6],
    [58000, 90, { pipe: 3, cloth: 4, motor: 1 }, 'New recipes, and bleeding hurts you 50% less', { bleed: 0.5 }, { water: 2 }, 13],
  ]),
  kitchen: station('Kitchen', 'work', 'Hot food, strong coffee and very few questions about the meat.', [
    [4000, 0, { pipe: 1, stew: 2, planks: 1 }, 'Craft food, and earn 4% more experience', { xpGain: 1.04 }],
    [19000, 25, { fan: 1, gauge: 1, stew: 3 }, 'New recipes, and earn 8% more experience', { xpGain: 1.08 }, { water: 1, generator: 1 }, 7],
    [62000, 90, { motor: 1, gauge: 2, coffee: 3, water: 2 }, 'New recipes, and earn 14% more experience', { xpGain: 1.14 }, { water: 2 }, 15],
  ]),
  intel: station('Intelligence centre', 'work', 'Maps, stolen drives and a telephone that rings at odd hours.', [
    [16000, 15, { usb: 1, planks: 2, lamp: 1 }, 'Craft with stolen data, and jobs pay 5% more', { jobPay: 1.05 }, { lights: 1 }, 8],
    [65000, 120, { usb: 3, circuit: 2, coffee: 2, psu: 1 }, 'New recipes, and jobs pay 10% more', { jobPay: 1.1 }, { security: 1, lights: 2 }, 13],
    [170000, 360, { drive: 2, circuit: 4, psu: 2, dossier: 1 }, 'New recipes, jobs pay 20% more and flea market fees drop by 40%', { jobPay: 1.2, fee: 0.6 }, { security: 2 }, 21],
  ]),
  still: station('Moonshine still', 'work', 'Everyone in the valley is a customer.', [
    [48000, 60, { pipe: 4, hose: 4, gauge: 2, reagent: 1 }, 'Brew moonshine from sugar and clean water', {}, { water: 2, kitchen: 2 }, 13],
  ]),

  // ---- Living space
  water: station('Water collector', 'life', 'Catches rain and river water, and makes most of it safe.', [
    [6000, 5, { hose: 2, pipe: 1, tape: 1 }, 'Collects 1 clean water every 3 hours', {}],
    [25000, 40, { hose: 3, filter: 1, pipe: 2 }, 'Collects 1 clean water every 2 hours', {}, { heating: 1 }, 7],
    [78000, 120, { filter: 3, motor: 1, gauge: 2 }, 'Collects 1 clean water every hour', {}, { heating: 2 }, 15],
  ]),
  rest: station('Rest area', 'life', 'A sofa, a radio and one good blanket.', [
    [4000, 0, { planks: 2, cloth: 1 }, 'Medkits heal 8% more', { healAmount: 1.08 }],
    [16000, 20, { cloth: 3, coffee: 2, lamp: 1 }, 'Medkits heal 16% more', { healAmount: 1.16 }, { heating: 1, generator: 1 }, 7],
    [52000, 60, { cloth: 5, coffee: 3, paint: 2 }, 'Medkits heal 30% more', { healAmount: 1.3 }, { heating: 2, kitchen: 1 }, 14],
  ]),
  wall: station('Cracked wall', 'life', 'There is a draught coming from behind it. There shouldn’t be.', [
    [2000, 10, { toolkit: 1 }, 'You can hear an empty room behind the bricks', {}, {}, 4],
    [8000, 30, { toolkit: 1, battery: 1 }, 'The hole is big enough to climb through', {}, {}, 7],
    [20000, 60, { cement: 3, pipe: 2, paint: 1 }, 'The room behind is safe to use. A gym would fit', {}, { lights: 1 }, 10],
  ]),
  gym: station('Gym', 'life', 'Sandbags, scrap iron and a bar that is nearly straight.', [
    [22000, 30, { pipe: 3, cloth: 2, bolts: 4 }, 'You move 3% faster', { pace: 1.03 }, { wall: 3 }, 10],
    [70000, 90, { pipe: 5, cloth: 3, motor: 1 }, 'You move 7% faster', { pace: 1.07 }, { rest: 2 }, 17],
  ]),
  library: station('Library', 'life', 'Field manuals, water-damaged novels and one very good atlas.', [
    [45000, 90, { planks: 6, lamp: 2, coffee: 3 }, 'Earn 10% more experience', { xpGain: 1.1 }, { rest: 3 }, 16],
  ]),
  filter: station('Air filter', 'life', 'Clean air. You forget what it does until it stops.', [
    [85000, 120, { filter: 4, motor: 2, fan: 2, gauge: 1 }, 'Skills grow 25% faster while powered', { skillGain: 1.25 }, { vents: 3, generator: 3 }, 18],
  ], { power: true }),
  hall: station('Trophy hall', 'life', 'Proof that you were there, and that they weren’t careful.', [
    [12000, 10, { planks: 3, tag: 3 }, 'Skills grow 5% faster', { skillGain: 1.05 }, {}, 8],
    [42000, 60, { planks: 4, tag: 8, paint: 2 }, 'Skills grow 10% faster', { skillGain: 1.1 }, { lights: 2 }, 15],
    [120000, 180, { tag: 18, lamp: 4, gold: 1 }, 'Skills grow 20% faster', { skillGain: 1.2 }, { lights: 3 }, 23],
  ]),

  // ---- Raid support
  range: station('Shooting range', 'edge', 'A long corridor with a very short future.', [
    [8000, 5, { planks: 3, powder: 1, lamp: 1 }, 'Your guns are 4% more accurate', { spread: 0.96 }],
    [30000, 45, { planks: 4, powder: 3, fan: 1 }, 'Your guns are 8% more accurate', { spread: 0.92 }, { workbench: 1 }, 9],
    [95000, 120, { powder: 5, motor: 2, circuit: 1 }, 'Your guns are 15% more accurate', { spread: 0.85 }, { workbench: 2, lights: 2 }, 17],
  ]),
  radio: station('Radio room', 'edge', 'Listens to the valley while you are out there.', [
    [8000, 0, { wires: 3, lamp: 1, battery: 1 }, 'Spot enemies 8% sooner while powered', { spotting: 1.08 }],
    [32000, 45, { circuit: 2, wires: 4, battery: 1 }, 'Spot enemies 18% sooner while powered', { spotting: 1.18 }, { generator: 1 }, 9],
    [100000, 150, { circuit: 3, psu: 1, fuse: 3 }, 'Spot enemies 30% sooner while powered', { spotting: 1.3 }, { generator: 2, intel: 1 }, 18],
  ], { power: true }),
  armory: station('Weapon rack', 'edge', 'Everything loaded, oiled and pointing the same way.', [
    [10000, 5, { planks: 2, bolts: 4, parts: 1 }, 'Your grenades hit 10% harder and wider', { blast: 1.1 }, {}, 4],
    [38000, 45, { pipe: 2, parts: 2, powder: 2 }, 'Your grenades hit 20% harder and wider', { blast: 1.2 }, { workbench: 1, security: 1 }, 11],
    [110000, 150, { pipe: 3, parts: 4, powder: 4, cement: 2 }, 'Your grenades hit 35% harder and wider', { blast: 1.35 }, { security: 2 }, 19],
  ]),
  gear: station('Gear rack', 'edge', 'Armor stands, spare plates and a lot of thread.', [
    [7000, 0, { planks: 2, cloth: 2, tape: 1 }, 'Armor repairs cost 25% less', { repair: 0.75 }],
    [28000, 30, { cloth: 4, pipe: 1, bolts: 5 }, 'Armor repairs cost 50% less', { repair: 0.5 }, { washroom: 1 }, 8],
    [85000, 120, { cloth: 6, toolkit: 2, pipe: 3 }, 'Armor repairs cost 70% less, and you search 10% faster', { repair: 0.3, searchSpeed: 0.9 }, { washroom: 2, security: 2 }, 16],
  ]),
  crew: station('Salvage crew', 'edge', 'Three people and a handcart. Pay them and they come back with something, eventually.', [
    [30000, 30, { planks: 3, stew: 3, usb: 1 }, 'Send a crew out for loot', {}, { intel: 1 }, 10],
    [90000, 120, { battery: 2, fuel: 2, coffee: 3, motor: 1 }, 'Crews can take richer jobs, and drifter runs come back 20% sooner', { scavWait: 0.8 }, { intel: 2, kitchen: 2 }, 18],
  ]),
  shrine: station('Old shrine', 'edge', 'It was here before the bunker. Leave something on it and see what is there in the morning.', [
    [66000, 60, { cement: 2, lamp: 3, gold: 1 }, 'Offer items and get something different back', {}, { wall: 3, intel: 1 }, 17],
  ]),

  // ---- Income
  solar: station('Solar panels', 'earn', 'On the roof, under a net, pointing at the clouds.', [
    [140000, 180, { psu: 3, circuit: 4, battery: 3, wires: 6 }, 'Fuel lasts twice as long', { burn: 0.5 }, { generator: 3 }, 20],
  ]),
  crypto: station('Crypto farm', 'earn', 'Turns electricity into money by way of a great deal of noise. Runs on graphics cards.', [
    [60000, 60, { psu: 1, fan: 2, circuit: 2, wires: 4 }, 'Mines coins with up to 2 graphics cards', { cards: 2 }, { intel: 2, generator: 2 }, 14],
    [150000, 180, { psu: 2, fan: 4, circuit: 3, fuse: 3 }, 'Room for up to 6 graphics cards', { cards: 6 }, { generator: 3, vents: 3 }, 20],
    [320000, 480, { psu: 5, fan: 8, circuit: 6, motor: 3 }, 'Room for up to 12 graphics cards', { cards: 12 }, { solar: 1, intel: 3 }, 26],
  ], { power: true }),
};

/** How effects from different stations combine. Anything not listed is multiplied. */
const STACKS = { rows: 'add', thrift: 'add', recover: 'add', pouch: 'add', tank: 'add', cards: 'add' };
const BASE = { rows: 0, thrift: 0, bleed: 1, blast: 1, recover: 0, pouch: 0, tank: 0, cards: 0, healSpeed: 1, healAmount: 1, repair: 1, spread: 1, reload: 1, spotting: 1, pace: 1, searchSpeed: 1, damage: 1, craftSpeed: 1, skillGain: 1, xpGain: 1, jobPay: 1, fee: 1, burn: 1, scavWait: 1 };

/** Adds up what every built station gives. Stations that need power only count while it's on. */
export function effects(levels, powered = true) {
  const out = { ...BASE };
  for (const [id, room] of Object.entries(ROOMS)) {
    const at = levels[id] ?? 0;
    if (!at || (room.power && !powered && id !== 'crypto')) continue;
    for (const [key, value] of Object.entries(room.levels[at - 1].effect)) {
      if (STACKS[key]) out[key] += value;
      else out[key] *= value;
    }
  }
  return out;
}

export const nextLevel = (id, levels) => ROOMS[id].levels[levels[id] ?? 0] ?? null;

/** What still has to happen before the next level can be built, as short phrases. */
export function missingFor(id, levels, rank) {
  const next = nextLevel(id, levels);
  if (!next) return [];
  const out = Object.entries(next.after).filter(([other, n]) => (levels[other] ?? 0) < n).map(([other, n]) => `${ROOMS[other].name} level ${n}`);
  if (rank < next.rank) out.push(`player level ${next.rank}`);
  return out;
}

/** How many of an item the upgrades that could be started now want in total. */
export function wanted(itemId, levels, rank) {
  return Object.keys(ROOMS).reduce((sum, id) => sum + (missingFor(id, levels, rank).length ? 0 : nextLevel(id, levels)?.needs[itemId] ?? 0), 0);
}

/** Stations that make something by themselves. `hours` is per item at each level. */
export const FARMS = { water: { item: 'water', cap: 4 }, crypto: { item: 'coin', cap: 3 } };
export function farmHours(id, levels, cards) {
  if (!levels[id]) return Infinity;
  if (id === 'water') return [3, 2, 1][levels.water - 1];
  // Each card after the first helps a little less.
  return cards ? 9 / cards ** 0.72 : Infinity;
}
/** Hours one jerry can lasts. */
export const CAN_HOURS = 4;
