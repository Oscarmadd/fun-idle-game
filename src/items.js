import { AMMO, ARMORS, BOSSES, GUNS, HELMETS, LEGENDARY, MODS, PACKS, ROUNDS } from './config.js';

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
  harrow: { name: 'Harrow hunting rifle', kind: 'gun', size: [5, 1], value: 21000, rarity: 'uncommon', about: 'Semi-automatic, wooden and older than you are.', use: 'Equip for patient fights at long range. Beats class 3 armor.' },
  mauler: { name: 'Mauler machine gun', kind: 'gun', size: [5, 2], value: 39000, rarity: 'epic', about: 'Seventy-five rounds and no manners. Takes an age to reload.', use: 'Equip to keep several enemies pinned at once.' },
  wisp: { name: 'Wisp silenced carbine', kind: 'gun', size: [4, 2], value: 44000, rarity: 'epic', about: 'Its barrel is one long suppressor. You hear the bolt, not the shot.', use: 'Equip to fight up close without waking the valley.' },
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
  fort5: { name: 'Bulwark armor (class 5)', kind: 'armor', size: [3, 4], value: 72000, rarity: 'epic', about: 'Ceramic plates on every side. It creaks.', use: 'Wear it. The best protection there is, but 16% slower.' },
  cap2: { name: 'Bump helmet (class 2)', kind: 'helmet', size: [2, 2], value: 3600, rarity: 'common', about: 'Better than nothing.', use: 'Wear it. Protects your head.' },
  helm3: { name: 'Combat helmet (class 3)', kind: 'helmet', size: [2, 2], value: 14000, rarity: 'rare', about: 'Dented once already, and it held.', use: 'Wear it. Good head protection.' },
  helm4: { name: 'Assault helmet (class 4)', kind: 'helmet', size: [2, 2], value: 31000, rarity: 'epic', about: 'With a steel visor that only sticks sometimes.', use: 'Wear it. The best head protection there is.' },
  sling: { name: 'Sling bag', kind: 'pack', size: [2, 2], value: 1500, rarity: 'common', about: 'Room for 12 squares of loot.', use: 'Wear it to carry loot.' },
  field: { name: 'Field pack', kind: 'pack', size: [3, 3], value: 7400, rarity: 'uncommon', about: 'Room for 25 squares of loot.', use: 'Wear it to carry more loot.' },
  hauler: { name: 'Hauler rucksack', kind: 'pack', size: [4, 4], value: 21000, rarity: 'rare', about: 'Room for 42 squares of loot.', use: 'Wear it to carry the most loot.' },
  trek: { name: 'Expedition pack', kind: 'pack', size: [4, 5], value: 46000, rarity: 'epic', about: 'Room for 56 squares of loot, and a sleeping bag strap.', use: 'Wear it to carry everything you can find.' },
  // For the dark
  torch: { name: 'Headlamp', kind: 'eyes', size: [1, 1], value: 2600, rarity: 'common', about: 'Two hours of light, and everyone can see it.', use: 'Wear it at night. See farther, but enemies spot you sooner.' },
  nvg: { name: 'Night vision goggles', kind: 'eyes', size: [2, 1], value: 27000, rarity: 'rare', about: 'Green, grainy and worth every coin.', use: 'Wear it at night to see almost as far as by day.' },
  thermal: { name: 'Thermal goggles', kind: 'eyes', size: [2, 1], value: 82000, rarity: 'epic', about: 'Warm things glow. It feels like cheating.', use: 'Wear it to see through darkness, fog and storms.' },
  // Rounds. A box holds up to `stack`, and boxes of the same kind top each other up.
  pistol_std: { name: 'Pistol rounds', kind: 'ammo', size: [1, 1], stack: 50, value: 450, rarity: 'common', about: 'Plain, dependable and never quite enough.', use: 'Loads the PM-9 and Kestrel.' },
  pistol_hp: { name: 'Pistol hollow-points', kind: 'ammo', size: [1, 1], stack: 50, value: 900, rarity: 'uncommon', about: 'Opens up on impact. Hates armor.', use: 'Loads the PM-9 and Kestrel. Half as much damage again, but worse against armor.' },
  pistol_ap: { name: 'Pistol AP rounds', kind: 'ammo', size: [1, 1], stack: 50, value: 2800, rarity: 'rare', about: 'Hardened tips, counted twice before they are sold.', use: 'Loads the PM-9 and Kestrel. Goes through armor 2 classes heavier.' },
  shell_std: { name: 'Shotgun rounds', kind: 'ammo', size: [1, 1], stack: 20, value: 400, rarity: 'common', about: 'Plain, dependable and never quite enough.', use: 'Loads the Breaker 12.' },
  shell_hp: { name: 'Shotgun hollow-points', kind: 'ammo', size: [1, 1], stack: 20, value: 1000, rarity: 'uncommon', about: 'Opens up on impact. Hates armor.', use: 'Loads the Breaker 12. Half as much damage again, but worse against armor.' },
  shell_ap: { name: 'Shotgun slugs', kind: 'ammo', size: [1, 1], stack: 20, value: 2700, rarity: 'rare', about: 'Hardened tips, counted twice before they are sold.', use: 'Loads the Breaker 12. Goes through armor 2 classes heavier.' },
  rifle_std: { name: 'Rifle rounds', kind: 'ammo', size: [1, 1], stack: 60, value: 900, rarity: 'common', about: 'Plain, dependable and never quite enough.', use: 'Loads the KR-5, Wisp and Mauler.' },
  rifle_hp: { name: 'Rifle hollow-points', kind: 'ammo', size: [1, 1], stack: 60, value: 1300, rarity: 'uncommon', about: 'Opens up on impact. Hates armor.', use: 'Loads the KR-5, Wisp and Mauler. Half as much damage again, but worse against armor.' },
  rifle_ap: { name: 'Rifle AP rounds', kind: 'ammo', size: [1, 1], stack: 60, value: 4200, rarity: 'rare', about: 'Hardened tips, counted twice before they are sold.', use: 'Loads the KR-5, Wisp and Mauler. Goes through armor 2 classes heavier.' },
  heavy_std: { name: 'Heavy rifle rounds', kind: 'ammo', size: [1, 1], stack: 40, value: 1200, rarity: 'common', about: 'Plain, dependable and never quite enough.', use: 'Loads the VK-308, Harrow and Longbow.' },
  heavy_hp: { name: 'Heavy rifle hollow-points', kind: 'ammo', size: [1, 1], stack: 40, value: 1700, rarity: 'uncommon', about: 'Opens up on impact. Hates armor.', use: 'Loads the VK-308, Harrow and Longbow. Half as much damage again, but worse against armor.' },
  heavy_ap: { name: 'Heavy rifle AP rounds', kind: 'ammo', size: [1, 1], stack: 40, value: 6800, rarity: 'rare', about: 'Hardened tips, counted twice before they are sold.', use: 'Loads the VK-308, Harrow and Longbow. Goes through armor 2 classes heavier.' },
  // Used up in raids. A box holds up to `stack` uses, the same way rounds do.
  bandage: { name: 'Bandages', kind: 'supply', size: [1, 1], stack: 4, value: 200, rarity: 'common', about: 'Four clean rolls in waxed paper.', use: 'Carry them in a raid and press X. Each one stops bleeding and heals a little.' },
  medkit: { name: 'Medkit', kind: 'supply', size: [1, 1], stack: 2, value: 450, rarity: 'common', about: 'Dressings, clamps and a needle, enough for two bad moments.', use: 'Carry it in a raid and press Q. Heals a lot and stops bleeding. Works twice.' },
  grenade: { name: 'Grenades', kind: 'supply', size: [1, 1], stack: 2, value: 800, rarity: 'uncommon', about: 'A pair, with the pins taped down for the walk.', use: 'Carry them in a raid and press G to throw one.' },
  // Keys
  key_farm: { name: 'Farm cellar key', kind: 'key', size: [1, 1], value: 14000, rarity: 'rare', about: 'The tag is worn, but you can still read it.', use: 'Opens the farm cellar. Your operator uses it when a raid goes there.' },
  key_motel: { name: 'Motel strongroom key', kind: 'key', size: [1, 1], value: 22000, rarity: 'rare', about: 'The tag is worn, but you can still read it.', use: 'Opens the motel strongroom. Your operator uses it when a raid goes there.' },
  key_fuel: { name: 'Fuel stop lock-up key', kind: 'key', size: [1, 1], value: 20000, rarity: 'rare', about: 'The tag is worn, but you can still read it.', use: 'Opens the fuel stop lock-up. Your operator uses it when a raid goes there.' },
  key_warehouse: { name: 'Customs cage key', kind: 'key', size: [1, 1], value: 30000, rarity: 'epic', about: 'The tag is worn, but you can still read it.', use: 'Opens the customs cage. Your operator uses it when a raid goes there.' },
  key_sawmill: { name: 'Foreman’s shed key', kind: 'key', size: [1, 1], value: 14000, rarity: 'rare', about: 'The tag is worn, but you can still read it.', use: 'Opens the foreman’s shed. Your operator uses it when a raid goes there.' },
  key_clinic: { name: 'Pharmacy store key', kind: 'key', size: [1, 1], value: 30000, rarity: 'epic', about: 'The tag is worn, but you can still read it.', use: 'Opens the pharmacy store. Your operator uses it when a raid goes there.' },
  key_checkpoint: { name: 'Checkpoint armory key', kind: 'key', size: [1, 1], value: 42000, rarity: 'epic', about: 'The tag is worn, but you can still read it.', use: 'Opens the checkpoint armory. Your operator uses it when a raid goes there.' },
  key_radio: { name: 'Transmitter room key', kind: 'key', size: [1, 1], value: 32000, rarity: 'epic', about: 'The tag is worn, but you can still read it.', use: 'Opens the transmitter room. Your operator uses it when a raid goes there.' },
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
  paint: { name: 'Tin of paint', kind: 'material', size: [1, 1], value: 640, rarity: 'common', about: 'Army green. It is always army green.' },
  cement: { name: 'Bag of cement', kind: 'material', size: [2, 2], value: 1500, rarity: 'uncommon', about: 'Heavy, dusty and mostly dry.' },
  pipe: { name: 'Steel pipe', kind: 'material', size: [2, 1], value: 980, rarity: 'common', about: 'Threaded at one end.' },
  cloth: { name: 'Roll of canvas', kind: 'material', size: [2, 1], value: 720, rarity: 'common', about: 'Cut from a truck cover.' },
  fan: { name: 'Cooling fan', kind: 'material', size: [1, 1], value: 1300, rarity: 'uncommon', about: 'Spins, with some encouragement.' },
  fuse: { name: 'Fuse box', kind: 'material', size: [1, 1], value: 1250, rarity: 'uncommon', about: 'Two of the fuses are nails.' },
  gauge: { name: 'Pressure gauge', kind: 'material', size: [1, 1], value: 1700, rarity: 'uncommon', about: 'Reads high, but it reads high every time.' },
  motor: { name: 'Electric motor', kind: 'material', size: [2, 1], value: 3900, rarity: 'rare', about: 'From a lift that no longer goes anywhere.' },
  filter: { name: 'Filter cartridge', kind: 'material', size: [1, 1], value: 1900, rarity: 'uncommon', about: 'Good for air, water and the end of a rifle.' },
  psu: { name: 'Power supply', kind: 'material', size: [2, 1], value: 4600, rarity: 'rare', about: 'Still has its warranty sticker.' },
  gpu: { name: 'Graphics card', kind: 'material', size: [2, 1], value: 32000, rarity: 'epic', about: 'Worth more than the building you found it in.', use: 'Install it in the crypto farm, or sell it.' },
  parts: { name: 'Gun parts', kind: 'material', size: [1, 1], value: 1500, rarity: 'uncommon', about: 'Springs, pins and one good bolt carrier.' },
  powder: { name: 'Gunpowder', kind: 'material', size: [1, 1], value: 1350, rarity: 'uncommon', about: 'Keep it away from the stove.' },
  usb: { name: 'USB stick', kind: 'material', size: [1, 1], value: 2300, rarity: 'uncommon', about: 'Holiday photos and something encrypted.' },
  // Food and drink
  stew: { name: 'Canned stew', kind: 'food', size: [1, 1], value: 560, rarity: 'common', about: 'The label has been gone for years.' },
  sugar: { name: 'Bag of sugar', kind: 'food', size: [1, 1], value: 620, rarity: 'common', about: 'One solid lump.' },
  coffee: { name: 'Ground coffee', kind: 'food', size: [1, 1], value: 1050, rarity: 'uncommon', about: 'The real thing, not chicory.' },
  water: { name: 'Clean water', kind: 'food', size: [1, 2], value: 1500, rarity: 'uncommon', about: 'Boiled, filtered and boiled again.' },
  ration: { name: 'Hot ration', kind: 'food', size: [1, 1], value: 1900, rarity: 'uncommon', about: 'Wrapped in a towel to keep it warm.', use: 'Feeds a salvage crew, or eat one before a raid for 25% more experience.' },
  moonshine: { name: 'Moonshine', kind: 'food', size: [1, 2], value: 8200, rarity: 'rare', about: 'Clear, legal nowhere and accepted everywhere.', use: 'Bribes, trades and medical cleaning. Or sell it.' },
  // Medical
  saline: { name: 'Saline bag', kind: 'medical', size: [1, 1], value: 900, rarity: 'uncommon', about: 'Sealed and in date.' },
  pills: { name: 'Painkillers', kind: 'medical', size: [1, 1], value: 620, rarity: 'common', about: 'Half a bottle.' },
  surgery: { name: 'Surgical kit', kind: 'medical', size: [2, 1], value: 4300, rarity: 'rare', about: 'Clean steel in a canvas roll.' },
  reagent: { name: 'Chemical reagent', kind: 'medical', size: [1, 1], value: 2400, rarity: 'uncommon', about: 'The skull on the label is not decoration.' },
  stims: { name: 'Combat stimulant', kind: 'medical', size: [1, 1], value: 9800, rarity: 'epic', about: 'One jab and nothing hurts for five minutes.', use: 'Take one before a raid to take 20% less damage.' },
  // Things that are only worth money
  smokes: { name: 'Carton of cigarettes', kind: 'valuable', size: [1, 1], value: 850, rarity: 'common', about: 'The old currency.' },
  lighter: { name: 'Engraved lighter', kind: 'valuable', size: [1, 1], value: 1900, rarity: 'uncommon', about: '“To M., for the road.”' },
  watch: { name: 'Mechanical watch', kind: 'valuable', size: [1, 1], value: 5400, rarity: 'rare', about: 'Still ticking.' },
  drive: { name: 'Encrypted drive', kind: 'valuable', size: [1, 1], value: 7200, rarity: 'rare', about: 'Somebody will want this back.' },
  gold: { name: 'Gold chain', kind: 'valuable', size: [1, 1], value: 8800, rarity: 'epic', about: 'Heavier than it looks.' },
  dossier: { name: 'Sealed dossier', kind: 'valuable', size: [1, 2], value: 14500, rarity: 'epic', about: 'Names, dates and photographs.' },
  tag: { name: 'Operator’s dog tag', kind: 'valuable', size: [1, 1], value: 1600, rarity: 'uncommon', about: 'Someone will be waiting for news.', use: 'Hang it in the trophy hall, or trade it to a vendor who collects them.' },
  coin: { name: 'Physical crypto coin', kind: 'valuable', size: [1, 1], value: 21000, rarity: 'epic', about: 'A joke that became worth more than money.' },
  // Only their owners carry these
  badge: { name: 'The Warden’s badge', kind: 'trophy', size: [1, 1], value: 45000, rarity: 'epic', about: 'Number 0001. Of course it is.' },
  hook: { name: 'The Butcher’s hook', kind: 'trophy', size: [1, 2], value: 38000, rarity: 'epic', about: 'Polished daily. Better not to ask.' },
  vial: { name: 'Vesna’s relic vial', kind: 'trophy', size: [1, 1], value: 34000, rarity: 'epic', about: 'Nobody knows what is in it, including her.' },
  rangefinder: { name: 'The Heron’s rangefinder', kind: 'trophy', size: [1, 1], value: 42000, rarity: 'epic', about: 'Forty-one notches along one side.' },
  // Legendaries
  icon: { name: 'Silver-framed icon', kind: 'trophy', size: [1, 1], value: 95000, rarity: 'legendary', about: 'Taken from a cathedral that no longer stands.' },
  bonds: { name: 'Pre-war bearer bonds', kind: 'trophy', size: [1, 1], value: 110000, rarity: 'legendary', about: 'Worthless or priceless, depending on who you ask.' },
  warden: { name: 'The Warden’s ledger', kind: 'trophy', size: [1, 1], value: 125000, rarity: 'legendary', about: 'Every bribe in the valley, in neat handwriting.' },
  cell: { name: 'Prototype power cell', kind: 'trophy', size: [1, 1], value: 140000, rarity: 'legendary', about: 'It is warm. It has been warm for eleven years.' },
};

const DEFAULT_USE = {
  material: 'Building material for the hideout.',
  medical: 'Medical supply for the hideout.',
  food: 'Food for the hideout, its kitchen and your crews.',
  valuable: 'Only worth money. Sell it to a vendor or on the flea market.',
  key: 'Opens one locked room.',
  ammo: 'Loads a gun.',
  trophy: 'A collector’s piece. Keep it for your trophy count, or sell it for a fortune.',
};
export const useOf = (id) => ITEMS[id].use ?? DEFAULT_USE[ITEMS[id].kind];

export const KIND_NAMES = {
  gun: 'Weapon', mod: 'Attachment', armor: 'Body armor', helmet: 'Helmet', pack: 'Backpack',
  material: 'Building material', medical: 'Medical supply', food: 'Food and drink', valuable: 'Valuable', trophy: 'Trophy', eyes: 'Night gear', key: 'Key', ammo: 'Ammunition', supply: 'Raid supply',
};

/** Times a key works before it snaps. */
export const KEY_USES = 3;

let lastId = 0;
/** Keeps new ids clear of ones already used in a save. */
export const reserveIds = (upTo) => {
  lastId = Math.max(lastId, upTo);
};
/** Things a raid uses up. They stay in the bag between raids instead of going to the stash. */
export const isSpent = ({ id }) => ['ammo', 'supply'].includes(ITEMS[id].kind);

/** `count` is for rounds and supplies, which otherwise come as a full box. */
export function makeItem(id, mods, count) {
  const item = { id, uid: ++lastId };
  if (ITEMS[id].stack) item.count = count ?? ITEMS[id].stack;
  if (ITEMS[id].kind === 'gun') item.mods = { ...mods };
  if (ITEMS[id].kind === 'key') item.uses = KEY_USES;
  if (ITEMS[id].kind === 'armor') item.points = ARMORS[id].points;
  if (ITEMS[id].kind === 'helmet') item.points = HELMETS[id].points;
  return item;
}

/** Share of its price that a gun off a body is worth. */
const BATTERED = 0.3;

/** What an item would go for. Issued kit is worthless, or it could be sold every raid. */
export function valueOf(item) {
  if (item.issued) return 0;
  const mods = Object.values(item.mods ?? {}).reduce((sum, id) => sum + (id ? ITEMS[id].value : 0), 0);
  const full = ARMORS[item.id]?.points ?? HELMETS[item.id]?.points;
  const wear = full ? 0.4 + (0.6 * item.points) / full : 1;
  const part = item.count === undefined ? 1 : item.count / ITEMS[item.id].stack;
  const base = ITEMS[item.id].value * (item.battered ? BATTERED : 1);
  return Math.round(base * wear * part * ((item.uses ?? KEY_USES) / KEY_USES) + mods);
}

/** The gun's numbers with its attachments, and the rounds in it, counted in. */
export function gunStats(item, ammo = item.loaded?.type ?? 'std') {
  const out = { ...GUNS[item.id], view: MODS.iron.view };
  for (const id of Object.values(item.mods ?? {})) {
    if (!id) continue;
    const mod = MODS[id];
    if (mod.view) out.view = mod.view;
    for (const key of ['aim', 'spread', 'recoil', 'noise', 'mag', 'reload']) if (mod[key]) out[key] *= mod[key];
  }
  out.damage *= AMMO[ammo].damage;
  out.pen = Math.max(0, out.pen + AMMO[ammo].pen);
  out.mag = Math.round(out.mag);
  return out;
}

// ---- Where things are found --------------------------------------------------

export const CONTAINERS = {
  crate: { name: 'Supply crate', time: 3, rolls: [2, 4], loot: { rifle_std: 2, shell_std: 1.5, bolts: 9, planks: 7, tape: 8, hose: 7, wires: 6, lamp: 5, battery: 3, smokes: 4, fuel: 2, pipe: 6, cloth: 7, paint: 4, cement: 3, fan: 2, bandage: 3 } },
  toolbox: { name: 'Toolbox', time: 2.6, rolls: [1, 3], loot: { bolts: 9, tape: 7, wires: 7, hose: 5, toolkit: 3, battery: 3, circuit: 2, fuel: 2, pipe: 5, fuse: 4, gauge: 4, motor: 2, fan: 3, parts: 3, filter: 3 } },
  medbox: { name: 'Medical bag', time: 2.6, rolls: [2, 3], loot: { bandage: 8, medkit: 5, pills: 9, saline: 7, surgery: 2.4, reagent: 3, cloth: 3, stims: 0.15 } },
  drawers: { name: 'Drawers', time: 2.4, rolls: [1, 2], loot: { pistol_std: 2, shell_std: 1.5, key_farm: 0.25, key_sawmill: 0.25, key_motel: 0.2, key_fuel: 0.2, smokes: 8, pills: 5, tape: 4, lighter: 4, lamp: 4, watch: 2, drive: 1, gold: 0.7, usb: 2, coffee: 3, cloth: 3 } },
  guncase: { name: 'Weapon case', time: 3.6, rolls: [2, 3], loot: { grenade: 6, pistol_std: 6, shell_std: 5, rifle_std: 7, heavy_std: 4, pistol_hp: 2, shell_hp: 2, rifle_hp: 3, pistol_ap: 1.5, shell_ap: 1.5, rifle_ap: 2, heavy_ap: 1, parts: 7, powder: 6, dot: 6, brake: 5, fastmag: 6, bigmag: 5, scope4: 3, suppressor: 1.6, scope8: 1.4, breaker: 4, kestrel: 3, kr5: 2, vk308: 0.7, longbow: 0.7, harrow: 1.6, mauler: 0.35, wisp: 0.3 } },
  gearbox: { name: 'Gear locker', time: 3.6, rolls: [1, 1], loot: { vest2: 6, cap2: 6, sling: 4, field: 3, plate3: 2.4, helm3: 1.4, heavy4: 0.7, hauler: 0.8, fort5: 0.15, helm4: 0.3, trek: 0.25, torch: 3, nvg: 0.5, thermal: 0.08 } },
  fridge: { name: 'Fridge', time: 2.2, rolls: [1, 3], loot: { stew: 9, sugar: 7, coffee: 5, water: 4, moonshine: 0.7, ration: 1 } },
  computer: { name: 'Computer', time: 3.4, rolls: [1, 2], loot: { fan: 6, wires: 5, circuit: 5, usb: 5, psu: 3, drive: 2, gpu: 0.9 } },
  vault: { name: 'Strongbox', time: 4.5, rolls: [1, 2], loot: { gold: 8, watch: 6, dossier: 7, coin: 4, gpu: 3, stims: 4, usb: 6, heavy_ap: 5, wisp: 1.4, mauler: 1.4, longbow: 1.6, helm4: 1.4, fort5: 0.7, trek: 1, nvg: 2, thermal: 0.5 } },
  safe: { name: 'Safe', time: 5.5, rolls: [1, 3], loot: { key_warehouse: 0.35, key_clinic: 0.35, key_radio: 0.3, key_checkpoint: 0.2, watch: 5, drive: 5, gold: 4, dossier: 2.5, circuit: 3, lighter: 4 } },
};
const KEYS = Object.keys(ITEMS).filter((id) => ITEMS[id].kind === 'key');
const TROPHIES = Object.keys(ITEMS).filter((id) => ITEMS[id].kind === 'trophy' && ITEMS[id].rarity === 'legendary');

const pickFrom = (rng, table) => rng.weighted(Object.entries(table).map(([id, weight]) => ({ id, weight }))).id;

export function randomMods(rng, chance) {
  const mods = {};
  for (const [slot, choices] of [['sight', ['dot', 'dot', 'scope4']], ['muzzle', ['brake', 'brake', 'suppressor']], ['magazine', ['fastmag', 'bigmag']]]) {
    if (rng.chance(chance)) mods[slot] = rng.pick(choices);
  }
  return mods;
}

/** One more thing from a container, for the nights when people hide things. */
export const extraItem = (rng, type) => makeItem(pickFrom(rng, CONTAINERS[type].loot));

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
  // Everyone carries rounds for the gun they were using, and some are left in the magazine.
  const rounds = ROUNDS[enemy.gun.id];
  const { stack } = ITEMS[`${rounds}_std`];
  const type = strong && rng.chance(0.18) ? rng.pick(['hp', 'ap']) : 'std';
  const gun = makeItem(enemy.gun.id, enemy.gun.mods);
  gun.battered = true;
  gun.loaded = { type: 'std', n: rng.int(0, Math.ceil(gunStats(gun).mag * 0.6)) };
  items.push(gun, makeItem(`${rounds}_${type}`, undefined, rng.int(Math.ceil(stack * 0.15), Math.ceil(stack * (strong ? 0.7 : 0.45)))));
  if (rng.chance(0.55)) items.push(makeItem(pickFrom(rng, CONTAINERS.drawers.loot)));
  if (rng.chance(strong ? 0.45 : 0.35)) {
    const id = pickFrom(rng, { bandage: 5, medkit: 3, grenade: strong ? 3 : 1 });
    items.push(makeItem(id, undefined, rng.int(1, ITEMS[id].stack)));
  }
  if (strong && rng.chance(0.3)) items.push(makeItem(enemy.type.armor >= 4 ? 'heavy4' : enemy.type.armor === 3 ? 'plate3' : 'vest2'));
  if (enemy.kind === 'rival') items.push(makeItem('tag'), makeItem(pickFrom(rng, CONTAINERS.crate.loot)), makeItem(pickFrom(rng, CONTAINERS.guncase.loot)));
  if (BOSSES[enemy.kind]) items.push(...(rng.chance(0.6) ? [makeItem(BOSSES[enemy.kind].drops)] : []), makeItem(rng.pick(KEYS)), makeItem(pickFrom(rng, CONTAINERS.safe.loot)), makeItem(pickFrom(rng, CONTAINERS.safe.loot)), makeItem('helm3'));
  for (const item of items) {
    const full = ARMORS[item.id]?.points;
    if (full) item.points = Math.round(full * rng.range(0.35, 0.8));
  }
  return items;
}

export const packGrid = (pack) => (pack ? PACKS[pack.id] : { w: 0, h: 0 });
