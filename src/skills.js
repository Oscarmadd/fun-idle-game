/** Skills level up by themselves from what the operator does in a raid. */
export const SKILLS = {
  marksmanship: { name: 'Marksmanship', from: 'landing shots', gives: (n) => `Guns ${n * 2}% more accurate`, effect: (n) => ({ spread: 1 - n * 0.02 }) },
  awareness: { name: 'Awareness', from: 'spotting enemies', gives: (n) => `Spots enemies ${n * 3}% sooner`, effect: (n) => ({ spotting: 1 + n * 0.03 }) },
  endurance: { name: 'Endurance', from: 'covering ground', gives: (n) => `Moves ${n}% faster`, effect: (n) => ({ pace: 1 + n * 0.01 }) },
  firstaid: { name: 'First aid', from: 'treating wounds', gives: (n) => `Heals ${n * 3}% faster`, effect: (n) => ({ healSpeed: 1 - n * 0.03 }) },
  quickhands: { name: 'Quick hands', from: 'searching', gives: (n) => `Searches ${n * 3}% faster`, effect: (n) => ({ searchSpeed: 1 - n * 0.03 }) },
  toughness: { name: 'Toughness', from: 'getting hurt', gives: (n) => `Takes ${n * 1.5}% less damage`, effect: (n) => ({ damage: 1 - n * 0.015 }) },
  haggling: { name: 'Haggling', from: 'selling things', gives: (n) => `Vendors pay ${n * 1.5}% more`, effect: (n) => ({ haggle: 1 + n * 0.015 }) },
  upkeep: { name: 'Hideout upkeep', from: 'building and crafting', gives: (n) => `Crafts ${n * 1.5}% faster, fuel lasts ${n}% longer`, effect: (n) => ({ craftSpeed: 1 - n * 0.015, burn: 1 / (1 + n * 0.01) }) },
};
export const SKILL_CAP = 20;

/** Points from level `n` to the next one. */
export const skillNeed = (n) => 60 + n * 45;

export function skillLevel(points) {
  let level = 0;
  let left = points;
  while (level < SKILL_CAP && left >= skillNeed(level)) left -= skillNeed(level++);
  return { level, into: level >= SKILL_CAP ? 1 : left / skillNeed(level) };
}

/** Skill points earned by a finished raid. */
export const skillGains = ({ stats }) => ({
  marksmanship: Math.min(stats.hits, 60) * 1.2,
  awareness: stats.spotted * 3,
  endurance: stats.walked / 220,
  firstaid: stats.treated * 14,
  quickhands: stats.searched * 4 + (stats.vaults ?? 0) * 10,
  toughness: stats.damage / 8,
});
