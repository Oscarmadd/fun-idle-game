/**
 * Jobs from the vendors. Each vendor gives theirs in order, and finished ones
 * raise that vendor's trust. Counters move at the end of a raid.
 *   kill:   `kind`, `gun` or `range` (metres) narrow down which kills count
 *   visit:  reach the place and get out alive
 *   search: containers opened
 *   bring:  hand over items from the stash
 */
export const TASKS = [
  { id: 'g1', vendor: 'gunsmith', name: 'Prove yourself', text: 'Every scavenger you drop is one less on my doorstep.', goal: { type: 'kill', kind: 'scav', count: 5 }, money: 6000, xp: 500 },
  { id: 'g2', vendor: 'gunsmith', name: 'Nuts and bolts', text: 'I can’t fix rifles with good intentions. Bring me parts.', goal: { type: 'bring', items: { bolts: 3, toolkit: 1 } }, money: 9000, xp: 700, item: 'suppressor' },
  { id: 'g3', vendor: 'gunsmith', name: 'Long arm', text: 'Show me what my rifles do when someone patient holds them.', goal: { type: 'kill', range: 20, count: 6 }, money: 16000, xp: 1200, item: 'scope8' },
  { id: 'g4', vendor: 'gunsmith', name: 'Hard targets', text: 'The checkpoint crew wear my old plates. I want them back.', goal: { type: 'kill', kind: 'guard', count: 8 }, money: 32000, xp: 2200, item: 'vk308' },
  { id: 'm1', vendor: 'medic', name: 'House call', text: 'There was a clinic up the road. Tell me what is left of it.', goal: { type: 'visit', place: 'clinic', count: 1 }, money: 5000, xp: 600 },
  { id: 'm2', vendor: 'medic', name: 'Short supply', text: 'I am washing bandages. Please.', goal: { type: 'bring', items: { saline: 2, pills: 3 } }, money: 8000, xp: 700 },
  { id: 'm3', vendor: 'medic', name: 'Steady hands', text: 'I can save people if I have the steel to do it.', goal: { type: 'bring', items: { surgery: 2 } }, money: 18000, xp: 1300 },
  { id: 'm4', vendor: 'medic', name: 'Come back breathing', text: 'I would like to stop learning new names. Get home in one piece.', goal: { type: 'survive', count: 10 }, money: 26000, xp: 2000, item: 'heavy4' },
  { id: 'q1', vendor: 'quartermaster', name: 'Stocktake', text: 'If it has a lid, open it.', goal: { type: 'search', count: 20 }, money: 6000, xp: 500, item: 'field' },
  { id: 'q2', vendor: 'quartermaster', name: 'Freight audit', text: 'My name is on half the crates in that warehouse.', goal: { type: 'visit', place: 'warehouse', count: 2 }, money: 12000, xp: 900 },
  { id: 'q3', vendor: 'quartermaster', name: 'Keep the lights on', text: 'Batteries and fuel. The good kind, not the farm kind.', goal: { type: 'bring', items: { battery: 2, fuel: 2 } }, money: 20000, xp: 1300, item: 'hauler' },
  { id: 'q4', vendor: 'quartermaster', name: 'Desertion', text: 'They took army kit when they left. I would like an example made.', goal: { type: 'kill', kind: 'deserter', count: 20 }, money: 30000, xp: 2100, item: 'helm3' },
  { id: 'f1', vendor: 'fixer', name: 'Lost property', text: 'A lighter. Sentimental value. Do not read the engraving.', goal: { type: 'bring', items: { lighter: 1 } }, money: 7000, xp: 500 },
  { id: 'f2', vendor: 'fixer', name: 'Dead air', text: 'Someone keeps broadcasting from the radio station. Have a look.', goal: { type: 'visit', place: 'radio', count: 1 }, money: 14000, xp: 1000 },
  { id: 'f3', vendor: 'fixer', name: 'Professional courtesy', text: 'Other people are working my valley. That is rude.', goal: { type: 'kill', kind: 'rival', count: 5 }, money: 26000, xp: 1700, item: 'gold' },
  { id: 'f4', vendor: 'fixer', name: 'The Warden', text: 'He runs the checkpoint when he feels like it. Make him stop.', goal: { type: 'kill', kind: 'boss', count: 1 }, money: 60000, xp: 4000, item: 'longbow' },
];

/** The job each vendor is offering right now. */
export const openTasks = (done) => {
  const left = TASKS.filter((t) => !done.includes(t.id));
  return left.filter((t) => left.find((o) => o.vendor === t.vendor) === t);
};

/** How far one raid moves a job along. */
export function raidProgress({ goal }, { survived, stats }) {
  if (goal.type === 'survive') return survived ? 1 : 0;
  if (goal.type === 'visit') return survived && stats.places.includes(goal.place) ? 1 : 0;
  if (goal.type === 'search') return stats.containers;
  if (goal.type === 'kill') return stats.killList.filter((k) => (!goal.kind || k.kind === goal.kind) && (!goal.gun || k.gun === goal.gun) && (!goal.range || k.range >= goal.range)).length;
  return 0;
}
