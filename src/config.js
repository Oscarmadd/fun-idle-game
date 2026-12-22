/** Every number worth tuning lives here. Distances are in pixels, times in seconds. */

export const TILE = 16;

export const GUNS = {
  pistol: { name: 'Rusty pistol', damage: 13, rate: 3.4, mag: 9, reload: 1.3, spread: 0.07, pellets: 1, range: 125, tier: 0, value: 0 },
  shotgun: { name: 'Pump shotgun', damage: 9, rate: 1.3, mag: 6, reload: 1.9, spread: 0.2, pellets: 6, range: 80, tier: 1, value: 260 },
  smg: { name: 'Street SMG', damage: 9, rate: 9, mag: 26, reload: 1.6, spread: 0.11, pellets: 1, range: 110, tier: 2, value: 380 },
  rifle: { name: 'Patrol rifle', damage: 17, rate: 6, mag: 30, reload: 1.9, spread: 0.05, pellets: 1, range: 145, tier: 3, value: 900 },
};

export const ARMORS = {
  none: { name: 'No armor', points: 0, tier: 0, value: 0 },
  light: { name: 'Light vest', points: 45, tier: 1, value: 220 },
  heavy: { name: 'Plate carrier', points: 90, tier: 2, value: 640 },
};

export const OPERATOR = {
  hp: 100,
  speed: 46,
  sight: 165,
  medkits: 2,
  medkitHeal: 50,
  medkitTime: 2,
  healBelow: 42,
  packSlots: 12,
  pouchSlots: 4,
  /** Share of a hit that armor soaks up while it has points left. */
  armorShare: 0.55,
};

export const ENEMIES = {
  grunt: { name: 'Looter', hp: 44, speed: 34, damage: 8, rate: 2.6, burst: 3, pause: 1.1, spread: 0.13, range: 135, sight: 140, radius: 5 },
  rusher: { name: 'Bruiser', hp: 36, speed: 68, damage: 15, rate: 1.3, melee: true, range: 13, sight: 135, radius: 5 },
  drone: { name: 'Security drone', hp: 24, speed: 46, damage: 6, rate: 4, burst: 2, pause: 1.3, spread: 0.1, range: 110, sight: 150, radius: 5, flies: true },
  boss: { name: 'The Bouncer', hp: 260, speed: 27, damage: 8, rate: 8, burst: 9, pause: 1.7, spread: 0.16, range: 150, sight: 160, radius: 8 },
};

/** How many rooms the operator clears before heading for an exit. */
export const STYLES = {
  careful: { name: 'Careful', rooms: 4, healBelow: 55 },
  balanced: { name: 'Balanced', rooms: 6, healBelow: 42 },
  greedy: { name: 'Greedy', rooms: 9, healBelow: 32 },
};

export const COMMANDS = {
  grenade: { cooldown: 18, damage: 70, radius: 44 },
  medkit: { cooldown: 8 },
  push: { cooldown: 5 },
  extract: { cooldown: 2 },
};

/** Each raid survived in a row makes the next one tougher and its crates richer. */
export const HEAT = { max: 10, hp: 0.07, damage: 0.12, depth: 0.4 };

export const EXTRACT_TIME = 5;
export const CRATE_TIME = 2;
export const CORPSE_TIME = 0.8;

export const LEGENDARY = {
  chance: 0.005,
  /** Misses before the chance starts to climb, and the crate that is a sure thing. */
  softPity: 120,
  hardPity: 200,
  /** A new player's first legendary always arrives by this crate. */
  firstBy: 20,
};

export const RARITIES = {
  common: { name: 'Common', color: '#aebfc0' },
  uncommon: { name: 'Uncommon', color: '#7ee05a' },
  rare: { name: 'Rare', color: '#45b6ff' },
  epic: { name: 'Epic', color: '#e05cff' },
  legendary: { name: 'Legendary', color: '#ffc933' },
};

export const ECONOMY = {
  startMoney: 400,
  /** Bought before a raid if the operator has nothing better. */
  rebuyGun: { id: 'smg', price: 300 },
  rebuyArmor: { id: 'light', price: 180 },
};
