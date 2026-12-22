/**
 * Hideout rooms. `levels` lists what each upgrade costs and gives. Effects are
 * read by profile.js and raid.js through `effects()`.
 */
export const ROOMS = {
  medbay: {
    name: 'Medbay',
    about: 'Treats wounds and packs your medical supplies.',
    levels: [
      { money: 4000, needs: { pills: 2, saline: 1, planks: 1 }, gives: 'Carry 1 more medkit', effect: { medkits: 1 } },
      { money: 14000, needs: { saline: 3, lamp: 1, surgery: 1 }, gives: 'Heal 30% faster', effect: { healSpeed: 0.7 } },
      { money: 38000, needs: { surgery: 2, circuit: 1, battery: 1 }, gives: 'Carry 2 more medkits', effect: { medkits: 3 } },
    ],
  },
  workbench: {
    name: 'Workbench',
    about: 'Keeps guns clean and armor patched.',
    levels: [
      { money: 5000, needs: { planks: 2, bolts: 3, tape: 1 }, gives: 'Armor repairs cost half', effect: { repair: 0.5 } },
      { money: 16000, needs: { toolkit: 1, bolts: 4, lamp: 1 }, gives: 'Your guns are 10% more accurate', effect: { spread: 0.9 } },
      { money: 42000, needs: { toolkit: 2, circuit: 1, battery: 1 }, gives: 'Your guns are 20% more accurate', effect: { spread: 0.8 } },
    ],
  },
  storage: {
    name: 'Storage',
    about: 'Shelves, hooks and a door that locks.',
    levels: [
      { money: 6000, needs: { planks: 3, bolts: 3 }, gives: '4 more rows of stash', effect: { rows: 4 } },
      { money: 20000, needs: { planks: 4, bolts: 5, toolkit: 1 }, gives: '10 more rows of stash', effect: { rows: 10 } },
    ],
  },
  radio: {
    name: 'Radio room',
    about: 'Listens to the valley while you are out there.',
    levels: [
      { money: 8000, needs: { wires: 3, lamp: 1, battery: 1 }, gives: 'Spot enemies 15% sooner', effect: { spotting: 1.15 } },
      { money: 26000, needs: { circuit: 2, wires: 4, battery: 1 }, gives: 'Spot enemies 35% sooner', effect: { spotting: 1.35 } },
    ],
  },
  generator: {
    name: 'Generator',
    about: 'Power to sell to the neighbours.',
    levels: [
      { money: 9000, needs: { fuel: 1, hose: 2, wires: 2 }, gives: 'Earns $600 an hour, for up to 12 hours', effect: { income: 600 } },
      { money: 30000, needs: { fuel: 2, hose: 3, circuit: 1, toolkit: 1 }, gives: 'Earns $1,800 an hour, for up to 12 hours', effect: { income: 1800 } },
    ],
  },
};

const BASE = { medkits: 0, healSpeed: 1, repair: 1, spread: 1, rows: 0, spotting: 1, income: 0 };

/** Adds up what every built level gives. */
export function effects(levels) {
  const out = { ...BASE };
  for (const [id, room] of Object.entries(ROOMS)) for (let i = 0; i < (levels[id] ?? 0); i++) Object.assign(out, room.levels[i].effect);
  return out;
}

export const nextLevel = (id, levels) => ROOMS[id].levels[levels[id] ?? 0] ?? null;

/** Upgrades that ask for this item, nearest first. */
export function neededFor(itemId, levels) {
  const out = [];
  for (const [id, room] of Object.entries(ROOMS)) {
    room.levels.forEach((level, i) => {
      if (i >= (levels[id] ?? 0) && level.needs[itemId]) out.push({ room: room.name, level: i + 1, count: level.needs[itemId], next: i === (levels[id] ?? 0) });
    });
  }
  return out.sort((a, b) => a.level - b.level);
}

/** How many of an item the next upgrades want in total. */
export function wanted(itemId, levels) {
  return Object.keys(ROOMS).reduce((sum, id) => sum + (nextLevel(id, levels)?.needs[itemId] ?? 0), 0);
}
