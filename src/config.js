/** Every number worth tuning lives here. 16 units is one tile, about a metre. Times are in seconds. */

export const TILE = 16;

/**
 * `pen` is compared with armor class. `range` is where the gun is comfortable.
 * `aim` is seconds to line up a careful shot. `burst` is shots per peek at mid range.
 */
export const GUNS = {
  pm9: { damage: 30, pen: 1, rate: 4, mag: 10, reload: 1.8, spread: 0.055, pellets: 1, range: 130, aim: 0.45, recoil: 0.02, burst: 2, noise: 260 },
  breaker: { damage: 17, pen: 1, rate: 1.1, mag: 6, reload: 3, spread: 0.085, pellets: 8, range: 90, aim: 0.5, recoil: 0.05, burst: 1, noise: 380 },
  kestrel: { damage: 27, pen: 1, rate: 12, mag: 30, reload: 2.1, spread: 0.045, pellets: 1, range: 150, aim: 0.45, recoil: 0.008, burst: 5, noise: 300 },
  kr5: { damage: 40, pen: 3, rate: 10, mag: 30, reload: 2.4, spread: 0.03, pellets: 1, range: 230, aim: 0.65, recoil: 0.011, burst: 3, noise: 420 },
  harrow: { damage: 56, pen: 3, rate: 3, mag: 10, reload: 2.6, spread: 0.012, pellets: 1, range: 380, aim: 0.95, recoil: 0.018, burst: 1, noise: 450 },
  mauler: { damage: 42, pen: 3, rate: 11, mag: 75, reload: 5.2, spread: 0.036, pellets: 1, range: 240, aim: 1.05, recoil: 0.006, burst: 8, noise: 500 },
  wisp: { damage: 34, pen: 3, rate: 14, mag: 30, reload: 2, spread: 0.036, pellets: 1, range: 170, aim: 0.4, recoil: 0.007, burst: 5, noise: 120 },
  vk308: { damage: 60, pen: 4, rate: 6, mag: 20, reload: 2.7, spread: 0.023, pellets: 1, range: 300, aim: 0.85, recoil: 0.02, burst: 2, noise: 480 },
  longbow: { damage: 125, pen: 5, rate: 0.65, mag: 5, reload: 3.4, spread: 0.004, pellets: 1, range: 560, aim: 1.35, recoil: 0.03, burst: 1, noise: 560 },
};

/** Which rounds each gun takes. Boxes of better rounds are items called `<rounds>_hp` and `<rounds>_ap`. */
export const ROUNDS = { pm9: 'pistol', kestrel: 'pistol', breaker: 'shell', kr5: 'rifle', wisp: 'rifle', mauler: 'rifle', vk308: 'heavy', harrow: 'heavy', longbow: 'heavy' };
/** The kinds of round. Each comes in boxes, one item per caliber: `rifle_std`, `rifle_hp` and so on. */
export const AMMO = {
  std: { name: 'Standard', note: 'Does what the gun says', damage: 1, pen: 0 },
  hp: { name: 'Hollow-point', note: '50% more damage, but 1 class worse against armor', damage: 1.5, pen: -1 },
  ap: { name: 'Armor-piercing', note: 'Beats armor 2 classes higher, and 20% more damage', damage: 1.2, pen: 2 },
};

/** `view` is how far the operator can make someone out, and how far the camera can pull back. */
export const MODS = {
  iron: { view: 215 },
  dot: { slot: 'sight', view: 235, aim: 0.78 },
  scope4: { slot: 'sight', view: 350, aim: 1.1, spread: 0.85 },
  scope8: { slot: 'sight', view: 580, aim: 1.2, spread: 0.7 },
  brake: { slot: 'muzzle', recoil: 0.6 },
  suppressor: { slot: 'muzzle', recoil: 0.85, noise: 0.3 },
  bigmag: { slot: 'magazine', mag: 1.5, reload: 1.15 },
  fastmag: { slot: 'magazine', reload: 0.7 },
};
export const MOD_SLOTS = ['sight', 'muzzle', 'magazine'];

export const ARMORS = {
  vest2: { class: 2, points: 40, slow: 1 },
  plate3: { class: 3, points: 60, slow: 0.96 },
  heavy4: { class: 4, points: 80, slow: 0.9 },
  fort5: { class: 5, points: 105, slow: 0.84 },
};
export const HELMETS = {
  cap2: { class: 2, points: 18 },
  helm3: { class: 3, points: 30 },
  helm4: { class: 4, points: 40 },
};
export const PACKS = {
  sling: { w: 4, h: 3 },
  field: { w: 5, h: 5 },
  hauler: { w: 6, h: 7 },
  trek: { w: 7, h: 8 },
};
export const POCKETS = { w: 4, h: 1 };
/** The safe pouch, as security gets better. */
export const POUCHES = [{ w: 2, h: 2 }, { w: 3, h: 2 }, { w: 3, h: 3 }];

/** Worn over the eyes at night. `night` and `weather` are how much of the view is left. */
export const EYES = {
  torch: { night: 0.68, bright: true },
  nvg: { night: 0.96 },
  thermal: { night: 1, seesThrough: true },
};
/** `view` cuts how far everyone sees, `hear` how far shots carry, and `rain` is how much falls on screen. */
export const WEATHER = {
  clear: { name: 'Overcast', note: 'Nothing in the way', weight: 40, view: 1, hear: 1, rain: 0 },
  rain: { name: 'Rain', note: 'Shots carry 25% less far', weight: 32, view: 0.95, hear: 0.75, rain: 90 },
  fog: { name: 'Fog', note: 'Everyone sees 35% less far', weight: 14, view: 0.65, hear: 0.9, rain: 0 },
  storm: { name: 'Storm', note: 'See 20% less far, and shots carry 40% less far', weight: 14, view: 0.8, hear: 0.6, rain: 200 },
};
/** Night cuts sight, but containers often hold something extra and raids give more experience. */
export const NIGHT = { view: 0.5, enemyView: 0.68, extraLoot: 0.35, xp: 1.25 };

/** Losing the head or chest is fatal. Bad legs slow you down, bad arms spoil your aim. */
export const BODY = {
  head: { name: 'Head', hp: 35, weight: 9 },
  chest: { name: 'Chest', hp: 85, weight: 36 },
  stomach: { name: 'Stomach', hp: 70, weight: 17 },
  arms: { name: 'Arms', hp: 110, weight: 19 },
  legs: { name: 'Legs', hp: 120, weight: 19 },
};

/** Share of a round's damage the operator takes, so one bad second doesn't end a five minute raid. */
export const TOUGHNESS = 0.19;

/** What the operator tries to have with them, as uses. A drifter gets whatever is left in a scavenger's coat. */
export const SUPPLIES = { bandage: 4, medkit: 2, grenade: 2 };

export const MEDICAL = {
  healAmount: 60,
  /** What a bandage gives back, on top of stopping the bleeding. */
  bandageAmount: 12,
  healTime: 3.6,
  bandageTime: 2.2,
  bleedDamage: 1.1,
  bleedChance: 0.1,
};

export const SPEED = { walk: 40, sneak: 23, run: 62 };

/** `shake` multiplies the gun's spread, so higher is a worse shot. */
export const ENEMIES = {
  scav: { name: 'Scavenger', hp: 80, armor: 0, react: 0.75, shake: 8, guns: ['pm9', 'pm9', 'breaker', 'kestrel'], view: 300 },
  deserter: { name: 'Deserter', hp: 100, armor: 2, react: 0.65, shake: 6.5, guns: ['kestrel', 'kr5', 'breaker'], view: 330 },
  guard: { name: 'Checkpoint guard', hp: 105, armor: 3, react: 0.55, shake: 5.4, guns: ['kr5', 'kr5', 'vk308'], view: 350 },
  rival: { name: 'Rival operator', hp: 110, armor: 3, react: 0.5, shake: 5, guns: ['kr5', 'kestrel', 'vk308', 'longbow'], view: 380 },
  boss: { name: 'The Warden', hp: 230, armor: 4, react: 0.45, shake: 4.2, guns: ['vk308'], view: 370 },
  butcher: { name: 'The Butcher', hp: 250, armor: 4, react: 0.6, shake: 6, guns: ['mauler'], view: 330, rush: 0.95 },
  vesna: { name: 'Mother Vesna', hp: 190, armor: 3, react: 0.5, shake: 5, guns: ['breaker', 'kestrel'], view: 330, mends: 6 },
  heron: { name: 'The Heron', hp: 150, armor: 3, react: 0.7, shake: 5, guns: ['longbow'], view: 520, rush: 0.05 },
  crew: { name: 'Bodyguard', hp: 105, armor: 3, react: 0.6, shake: 6, guns: ['kr5', 'kestrel', 'breaker'], view: 340 },
};

/**
 * How many people come after the player at once. Everyone else who hears a
 * shot gets ready and holds where they are. `calm` is how long, in seconds,
 * before anyone drifts toward the player on purpose.
 */
export const RESPONSE = { most: 3, reach: 500, calm: 90 };

/** Who might be in charge of a place, how often they are home, who they bring and what only they carry. */
export const BOSSES = {
  boss: { home: 'checkpoint', chance: 0.28, crew: 0, drops: 'badge', rumor: 'The Warden’s car was seen at the checkpoint.', style: 'A battle rifle, thick armor and his whole garrison.' },
  butcher: { home: 'warehouse', chance: 0.18, crew: 2, drops: 'hook', rumor: 'Machine-gun fire from the freight warehouse last night.', style: 'Heavy armor, a machine gun and no patience. He comes to you.' },
  vesna: { home: 'clinic', chance: 0.18, crew: 2, drops: 'vial', rumor: 'Candles are burning in the clinic again.', style: 'She patches herself up if you give her time.' },
  heron: { home: 'radio', chance: 0.18, crew: 1, drops: 'rangefinder', rumor: 'Someone is sniping from the radio station.', style: 'A marksman who never comes close.' },
};

/** How the operator carries themselves. `stops` is places visited when no plan is set. */
/** How the player moves. Speeds are units a second, and noise is how far away a step can be heard. */
export const PLAYER = {
  walk: 64, run: 108, sneak: 32, aiming: 0.55, treating: 0.5,
  stamina: 9, rest: 7,
  noise: { walk: 80, run: 180, sneak: 14 },
  /** Things closer than this are noticed without looking at them. */
  near: 56,
  reach: 28, throw: 230, swap: 0.5,
  /** The valley floods at the end. Anyone still in it is lost. */
  limit: 1800,
};
/** Guns that keep firing while the trigger is held. */
export const AUTO = ['kestrel', 'kr5', 'mauler', 'wisp'];

export const GRENADE = { damage: 130, radius: 56, fuse: 0.9 };

export const EXTRACT_TIME = 7;
export const BODY_SEARCH_TIME = 2.4;

export const LEGENDARY = {
  chance: 0.005,
  /** Misses before the chance starts to climb, and the container that is a sure thing. */
  softPity: 120,
  hardPity: 200,
  /** A new player's first legendary always arrives by this container. */
  firstBy: 25,
};

export const RARITIES = {
  common: { name: 'Common', color: '#a9a595' },
  uncommon: { name: 'Uncommon', color: '#8fa56b' },
  rare: { name: 'Rare', color: '#6f9bb3' },
  epic: { name: 'Epic', color: '#a583b0' },
  legendary: { name: 'Legendary', color: '#d9a441' },
};
