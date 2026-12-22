import { ITEMS, valueOf } from './items.js';

/** Share of an item's value a vendor pays. Specialists pay more than the fixer, who takes anything. */
const PAYS = 0.33;
const GOOD = 0.37;
const FIXER = 0.27;

/**
 * `stock` is [item, trust level needed, how many per restock, extras]. Extras
 * can hold `mods` fitted to a gun, or a `trade`: items asked for instead of money.
 * `opens` is what it takes before a vendor will deal at all.
 */
export const VENDORS = {
  gunsmith: {
    name: 'Anton Reyk', job: 'Gunsmith', about: 'Guns, sights and everything you screw onto them.', buys: { gun: PAYS, mod: PAYS, ammo: PAYS },
    stock: [['pm9', 1, 5], ['breaker', 1, 3], ['grenade', 1, 6], ['kestrel', 1, 3], ['dot', 1, 3], ['fastmag', 1, 3], ['parts', 1, 4], ['kr5', 2, 3], ['brake', 2, 3], ['bigmag', 2, 3], ['scope4', 2, 2], ['powder', 2, 4], ['suppressor', 3, 2], ['vk308', 3, 2], ['longbow', 3, 1, { mods: { sight: 'scope8' } }], ['scope8', 3, 1], ['pistol_std', 1, 10], ['shell_std', 1, 10], ['rifle_std', 1, 10], ['heavy_std', 1, 8], ['pistol_hp', 1, 4], ['shell_hp', 1, 4], ['rifle_hp', 1, 4], ['pistol_ap', 1, 3], ['heavy_hp', 2, 4], ['shell_ap', 2, 3], ['rifle_ap', 2, 3], ['heavy_ap', 3, 3]],
  },
  medic: {
    name: 'Dr. Ilse Marrow', job: 'Medic', about: 'Medical supplies, bought and sold without questions.', buys: { medical: GOOD },
    stock: [['bandage', 1, 10], ['medkit', 1, 8], ['pills', 1, 6], ['saline', 1, 4], ['cap2', 1, 2], ['water', 1, 2], ['reagent', 2, 3], ['filter', 2, 2], ['surgery', 3, 2], ['stims', 3, 1], ['key_clinic', 3, 1]],
  },
  quartermaster: {
    name: 'Bram Okafor', job: 'Quartermaster', about: 'Armor, bags and building materials.', buys: { armor: PAYS, helmet: PAYS, pack: PAYS, material: PAYS, supply: PAYS },
    stock: [['vest2', 1, 4], ['cap2', 1, 4], ['sling', 1, 4], ['bolts', 1, 8], ['planks', 1, 6], ['tape', 1, 6], ['hose', 1, 4], ['pipe', 1, 4], ['fuel', 1, 3], ['field', 2, 3], ['plate3', 2, 3], ['wires', 2, 4], ['lamp', 2, 3], ['cement', 2, 4], ['helm3', 3, 2], ['battery', 3, 2], ['heavy4', 3, 1], ['hauler', 3, 1]],
  },
  fixer: {
    name: 'Wren', job: 'Fixer', about: 'Buys anything. Sells what others won’t.', buys: { valuable: PAYS, trophy: PAYS, gun: FIXER, mod: FIXER, armor: FIXER, helmet: FIXER, pack: FIXER, material: FIXER, medical: FIXER, food: FIXER, ammo: FIXER, supply: FIXER, eyes: FIXER, key: PAYS },
    stock: [['smokes', 1, 5], ['coffee', 1, 3], ['toolkit', 2, 2], ['circuit', 2, 2], ['usb', 2, 2], ['drive', 3, 1], ['dossier', 3, 1], ['key_farm', 1, 1], ['key_motel', 2, 1], ['key_warehouse', 3, 1]],
  },
  electrician: {
    name: 'Ines Calder', job: 'Electrician', about: 'Anything with a wire in it. Would rather swap than sell.', buys: { material: GOOD, eyes: GOOD },
    stock: [['wires', 1, 6], ['lamp', 1, 4], ['fuse', 1, 4], ['fan', 1, 4], ['battery', 1, 2, { trade: { wires: 2, bolts: 2 } }], ['circuit', 2, 3], ['motor', 2, 2], ['gauge', 2, 3], ['psu', 2, 1, { trade: { circuit: 2, wires: 2 } }], ['usb', 2, 2], ['gpu', 3, 1, { trade: { psu: 3, circuit: 6, fan: 6 } }], ['coin', 3, 1], ['torch', 1, 3], ['nvg', 2, 1], ['key_radio', 3, 1]],
  },
  outfitter: {
    name: 'Pavel Dunn', job: 'Outfitter', about: 'Tailor by trade. Lines his coats with whatever stops bullets.', buys: { armor: GOOD, helmet: GOOD, pack: GOOD }, opens: { level: 4 },
    stock: [['cloth', 1, 8], ['paint', 1, 5], ['sling', 1, 3], ['vest2', 1, 3], ['field', 1, 2, { trade: { cloth: 5, tape: 3 } }], ['plate3', 2, 2, { trade: { vest2: 2, pipe: 3 } }], ['helm3', 2, 2], ['hauler', 2, 1], ['heavy4', 2, 1], ['helm4', 3, 1], ['trek', 3, 1], ['fort5', 3, 1]],
  },
  hunter: {
    name: 'Old Hesk', job: 'Hunter', about: 'Lives past the tree line. Trades in meat, fuel and patience.', buys: { food: GOOD, gun: 0.3 }, opens: { level: 7 },
    stock: [['stew', 1, 8], ['sugar', 1, 6], ['ration', 1, 3], ['fuel', 1, 4], ['harrow', 1, 2], ['water', 1, 4], ['planks', 1, 8], ['powder', 2, 5], ['scope4', 2, 2], ['longbow', 2, 1, { trade: { harrow: 1, scope4: 1, moonshine: 1 } }], ['stims', 3, 1, { trade: { moonshine: 1 } }], ['trek', 3, 1, { trade: { hauler: 1, cloth: 8, ration: 4 } }], ['heavy_std', 1, 10], ['shell_std', 1, 10], ['heavy_hp', 1, 4], ['key_sawmill', 1, 1], ['heavy_ap', 2, 4]],
  },
  smuggler: {
    name: 'Mirko Vale', job: 'Smuggler', about: 'Runs a boat nobody has seen. Pays best for small shiny things.', buys: { valuable: 0.4, trophy: GOOD, key: GOOD }, opens: { level: 10 },
    stock: [['smokes', 1, 8], ['coffee', 1, 6], ['fuel', 1, 3], ['suppressor', 1, 2], ['kestrel', 1, 2, { mods: { sight: 'dot', magazine: 'bigmag' } }], ['motor', 2, 2, { trade: { smokes: 4, coffee: 2 } }], ['wisp', 2, 1], ['moonshine', 2, 2], ['gpu', 2, 1], ['scope8', 2, 1, { trade: { watch: 4 } }], ['mauler', 3, 1], ['gold', 3, 1], ['rifle_ap', 1, 5], ['key_fuel', 1, 1], ['nvg', 2, 1]],
  },
  contractor: {
    name: 'Captain Sofie Lund', job: 'Contractor', about: 'Officially here to observe. Pays for dog tags in equipment that was never here.', buys: { mod: GOOD, gun: 0.35 }, opens: { level: 13, job: 'f3' },
    stock: [['kr5', 1, 2, { trade: { tag: 6 } }], ['plate3', 1, 2, { trade: { tag: 6 } }], ['stims', 1, 1, { trade: { tag: 4 } }], ['vk308', 2, 1, { trade: { tag: 10 } }], ['heavy4', 2, 1, { trade: { tag: 13 } }], ['helm4', 2, 1, { trade: { tag: 11 } }], ['mauler', 3, 1, { trade: { tag: 14 } }], ['wisp', 3, 1, { trade: { tag: 15 } }], ['fort5', 3, 1, { trade: { tag: 27 } }], ['key_checkpoint', 2, 1, { trade: { tag: 18 } }], ['thermal', 3, 1, { trade: { tag: 32 } }]],
  },
  operator: {
    name: 'The Operator', job: 'Voice on the radio', about: 'Answers on one frequency, at night. Nobody has met them.', buys: { trophy: 0.45, valuable: PAYS }, opens: { level: 18, job: 'f2' },
    stock: [['drive', 1, 2], ['dossier', 1, 1], ['psu', 1, 2], ['usb', 1, 4], ['coin', 1, 1, { trade: { drive: 4 } }], ['fort5', 2, 1, { trade: { dossier: 7 } }], ['gpu', 2, 2, { trade: { coin: 2 } }], ['wisp', 3, 1, { mods: { sight: 'scope4', magazine: 'bigmag' } }], ['longbow', 3, 1, { mods: { sight: 'scope8', muzzle: 'suppressor' } }], ['cell', 3, 1], ['thermal', 2, 1]],
  },
};
export const RESTOCK_MINUTES = 30;
/** Vendors sell at a markup, which is steepest on the everyday things a new player buys. */
export const MARKUP = { common: 1.55, uncommon: 1.5, rare: 1.35, epic: 1.25, legendary: 1.2 };
/** Things the hideout is built from cost far more to buy than they fetch, so finding them is worth the trip. Not the very rare ones, which are dear already. */
const WANTED = { material: 2.2, medical: 2, food: 2 };
export const scarcity = ({ kind, rarity }) => (rarity === 'epic' ? 1 : WANTED[kind] ?? 1);
export const vendorPrice = (item) => Math.round(valueOf(item) * MARKUP[ITEMS[item.id].rarity] * scarcity(ITEMS[item.id]));

/** Trust goes up with every second job done for that vendor. */
export const trustFrom = (jobsDone) => 1 + Math.floor(jobsDone / 1.5);
