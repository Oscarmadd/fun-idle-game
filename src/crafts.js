import { ITEMS } from './items.js';

/** Recipes: [station, level, minutes, what goes in, what comes out, how many]. */
export const CRAFTS = [
  ['workbench', 1, 4, { bolts: 2, tape: 1 }, 'parts', 1],
  ['workbench', 1, 8, { tape: 2, bolts: 1, cloth: 1 }, 'fastmag', 1],
  ['workbench', 1, 10, { parts: 1, lamp: 1 }, 'dot', 1],
  ['workbench', 1, 6, { bolts: 1, wires: 2 }, 'fuse', 1],
  ['workbench', 1, 12, { parts: 2, pipe: 1 }, 'breaker', 1],
  ['workbench', 2, 14, { parts: 1, pipe: 1 }, 'brake', 1],
  ['workbench', 2, 16, { parts: 2, tape: 1 }, 'bigmag', 1],
  ['workbench', 2, 30, { parts: 3, pipe: 1, bolts: 2 }, 'kestrel', 1],
  ['workbench', 2, 25, { reagent: 1, sugar: 2 }, 'powder', 3],
  ['workbench', 2, 35, { fan: 1, motor: 1, bolts: 4 }, 'toolkit', 3],
  ['workbench', 3, 45, { pipe: 2, filter: 1, parts: 2 }, 'suppressor', 1],
  ['workbench', 3, 50, { dot: 1, lamp: 2, parts: 1 }, 'scope4', 1],
  ['workbench', 3, 90, { parts: 4, pipe: 2, toolkit: 1 }, 'kr5', 1],
  ['workbench', 3, 150, { parts: 6, pipe: 2, planks: 2, scope4: 1 }, 'longbow', 1],
  ['medbay', 1, 6, { cloth: 1, water: 1 }, 'saline', 2],
  ['medbay', 1, 10, { reagent: 1, sugar: 1 }, 'pills', 6],
  ['medbay', 2, 35, { saline: 2, pills: 2, toolkit: 1 }, 'surgery', 2],
  ['medbay', 2, 25, { pills: 3, moonshine: 1 }, 'reagent', 3],
  ['medbay', 3, 100, { surgery: 2, reagent: 3 }, 'stims', 2],
  ['washroom', 1, 5, { cloth: 1, hose: 1 }, 'filter', 1],
  ['washroom', 1, 8, { cloth: 2, tape: 1 }, 'sling', 1],
  ['washroom', 1, 4, { cloth: 1, paint: 1 }, 'tape', 5],
  ['washroom', 2, 40, { cloth: 4, sling: 1, tape: 1 }, 'field', 1],
  ['washroom', 2, 22, { cloth: 3, tape: 2 }, 'vest2', 1],
  ['washroom', 3, 100, { cloth: 6, field: 1, pipe: 1 }, 'hauler', 1],
  ['washroom', 3, 80, { vest2: 1, pipe: 3, cloth: 2 }, 'plate3', 1],
  ['kitchen', 1, 8, { water: 1, coffee: 1 }, 'stew', 4],
  ['kitchen', 1, 6, { stew: 1, sugar: 1 }, 'ration', 1],
  ['kitchen', 2, 20, { stew: 3, water: 1, coffee: 1 }, 'ration', 4],
  ['kitchen', 2, 15, { sugar: 2, smokes: 1 }, 'coffee', 3],
  ['kitchen', 3, 40, { stew: 5, sugar: 2, water: 2 }, 'ration', 8],
  ['intel', 1, 30, { usb: 3, coffee: 1 }, 'drive', 1],
  ['intel', 2, 60, { circuit: 1, drive: 1 }, 'usb', 6],
  ['intel', 2, 90, { drive: 2, usb: 1 }, 'dossier', 2],
  ['intel', 3, 180, { circuit: 4, psu: 1, fan: 2 }, 'gpu', 1],
  ['still', 1, 60, { sugar: 3, water: 1 }, 'moonshine', 2],
  // Ids count from the top, so new recipes go at the end.
  ['workbench', 1, 10, { powder: 1, bolts: 1 }, 'rifle_hp', 2],
  ['workbench', 2, 25, { powder: 1, parts: 1, bolts: 1 }, 'rifle_ap', 1],
  ['workbench', 2, 20, { powder: 1, bolts: 2 }, 'pistol_ap', 1],
  ['workbench', 2, 20, { powder: 1, cloth: 1, bolts: 1 }, 'shell_ap', 1],
  ['workbench', 3, 40, { powder: 2, parts: 2 }, 'heavy_ap', 2],
  ['medbay', 1, 4, { cloth: 1 }, 'bandage', 4],
  ['medbay', 1, 8, { saline: 1, pills: 1 }, 'medkit', 4],
  ['workbench', 1, 12, { powder: 1, pipe: 1 }, 'grenade', 3],
].map(([station, level, minutes, needs, gives, count], i) => ({ id: `${station}.${i}`, station, level, minutes, needs, gives, count, name: ITEMS[gives].name }));

/** Stations that craft without the generator running. */
export const HAND_POWERED = ['washroom', 'crew', 'shrine'];

/** What a salvage crew can be sent to do. `worth` is the rough value they bring back. */
export const CREW_JOBS = [
  { id: 'crew.roads', level: 1, name: 'Check the roads', minutes: 20, money: 3500, needs: {}, worth: [2500, 11000] },
  { id: 'crew.village', level: 1, name: 'Strip the village', minutes: 60, money: 0, needs: { ration: 2 }, worth: [5000, 20000] },
  { id: 'crew.convoy', level: 1, name: 'Follow the convoy', minutes: 150, money: 16000, needs: {}, worth: [11000, 48000] },
  { id: 'crew.depot', level: 2, name: 'Bribe the depot guard', minutes: 180, money: 0, needs: { moonshine: 2 }, worth: [16000, 60000] },
  { id: 'crew.vault', level: 2, name: 'Open the old vault', minutes: 420, money: 60000, needs: { dossier: 1 }, worth: [50000, 190000] },
];
export const SHRINE_LIMIT = 5;
export const SHRINE_MINUTES = 90;
