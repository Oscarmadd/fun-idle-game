/**
 * Jobs from the vendors. Each vendor gives theirs in order, and finished ones
 * raise that vendor's trust. Counters move at the end of a raid.
 *   kill:   `kind`, `gun` or `range` (metres) narrow down which kills count
 *   visit:  reach the place and get out alive
 *   search: containers opened
 *   bring:  hand over items from the stash
 *   build:  get a hideout station (`room`) to level `count`
 *   craft:  collect finished crafts, at one `station` or anywhere
 *   vault:  locked rooms opened
 *   night:  come home from night raids
 * Nothing done on a drifter run counts.
 */
export const TASKS = [
  { id: 'g1', vendor: 'gunsmith', name: 'Prove yourself', text: 'Every scavenger you drop is one less on my doorstep.', goal: { type: 'kill', kind: 'scav', count: 5 }, money: 5000, xp: 500 },
  { id: 'g2', vendor: 'gunsmith', name: 'Nuts and bolts', text: 'I can’t fix rifles with good intentions. Bring me parts.', goal: { type: 'bring', items: { bolts: 3, toolkit: 1 } }, money: 7000, xp: 700, item: 'suppressor' },
  { id: 'g3', vendor: 'gunsmith', name: 'Long arm', text: 'Show me what my rifles do when someone patient holds them.', goal: { type: 'kill', range: 20, count: 6 }, money: 13000, xp: 1200, item: 'scope8' },
  { id: 'g4', vendor: 'gunsmith', name: 'Hard targets', text: 'The checkpoint crew wear my old plates. I want them back.', goal: { type: 'kill', kind: 'guard', count: 8 }, money: 25500, xp: 2200, item: 'vk308' },
  { id: 'm1', vendor: 'medic', name: 'House call', text: 'There was a clinic up the road. Tell me what is left of it.', goal: { type: 'visit', place: 'clinic', count: 1 }, money: 4000, xp: 600 },
  { id: 'm2', vendor: 'medic', name: 'Short supply', text: 'I am washing bandages. Please.', goal: { type: 'bring', items: { saline: 2, pills: 3 } }, money: 6500, xp: 700 },
  { id: 'm3', vendor: 'medic', name: 'Steady hands', text: 'I can save people if I have the steel to do it.', goal: { type: 'bring', items: { surgery: 2 } }, money: 14500, xp: 1300 },
  { id: 'm4', vendor: 'medic', name: 'Come back breathing', text: 'I would like to stop learning new names. Get home in one piece.', goal: { type: 'survive', count: 10 }, money: 21000, xp: 2000, item: 'heavy4' },
  { id: 'q1', vendor: 'quartermaster', name: 'Stocktake', text: 'If it has a lid, open it.', goal: { type: 'search', count: 20 }, money: 5000, xp: 500, item: 'field' },
  { id: 'q2', vendor: 'quartermaster', name: 'Freight audit', text: 'My name is on half the crates in that warehouse.', goal: { type: 'visit', place: 'warehouse', count: 2 }, money: 9500, xp: 900 },
  { id: 'q3', vendor: 'quartermaster', name: 'Keep the lights on', text: 'Batteries and fuel. The good kind, not the farm kind.', goal: { type: 'bring', items: { battery: 2, fuel: 2 } }, money: 16000, xp: 1300, item: 'hauler' },
  { id: 'q4', vendor: 'quartermaster', name: 'Desertion', text: 'They took army kit when they left. I would like an example made.', goal: { type: 'kill', kind: 'deserter', count: 20 }, money: 24000, xp: 2100, item: 'helm3' },
  { id: 'f1', vendor: 'fixer', name: 'Lost property', text: 'A lighter. Sentimental value. Do not read the engraving.', goal: { type: 'bring', items: { lighter: 1 } }, money: 5500, xp: 500 },
  { id: 'f2', vendor: 'fixer', name: 'Dead air', text: 'Someone keeps broadcasting from the radio station. Have a look.', goal: { type: 'visit', place: 'radio', count: 1 }, money: 11000, xp: 1000 },
  { id: 'f3', vendor: 'fixer', name: 'Professional courtesy', text: 'Other people are working my valley. That is rude.', goal: { type: 'kill', kind: 'rival', count: 5 }, money: 21000, xp: 1700, item: 'gold' },
  { id: 'f4', vendor: 'fixer', name: 'The Warden', text: 'He runs the checkpoint when he feels like it. Make him stop.', goal: { type: 'kill', kind: 'boss', count: 1 }, money: 48000, xp: 4000, item: 'longbow' },
  { id: 'g5', vendor: 'gunsmith', name: 'House brand', text: 'Make something yourself. You will complain about my prices less.', goal: { type: 'craft', station: 'workbench', count: 6 }, money: 30500, xp: 2400, item: 'harrow' },
  { id: 'g6', vendor: 'gunsmith', name: 'Ghost work', text: 'Fifteen men, far away, and I would like none of them to know my name.', goal: { type: 'kill', range: 25, count: 15 }, money: 48000, xp: 3600, item: 'wisp' },
  { id: 'm5', vendor: 'medic', name: 'Second opinion', text: 'I need a proper ward. Yours will do.', goal: { type: 'build', room: 'medbay', count: 2 }, money: 19000, xp: 1800 },
  { id: 'm6', vendor: 'medic', name: 'Pharmacy', text: 'Mix me something strong enough to work and weak enough to survive.', goal: { type: 'bring', items: { reagent: 4, stims: 1 } }, money: 45000, xp: 3200, item: 'helm4' },
  { id: 'q5', vendor: 'quartermaster', name: 'Proper shelving', text: 'I have seen how you store things. I have not slept since.', goal: { type: 'build', room: 'storage', count: 3 }, money: 36000, xp: 2600 },
  { id: 'q6', vendor: 'quartermaster', name: 'Inventory of the dead', text: 'Nine tags. Nine letters I have to write.', goal: { type: 'bring', items: { tag: 9 } }, money: 52000, xp: 3400, item: 'fort5' },
  { id: 'f5', vendor: 'fixer', name: 'Dirty hands', text: 'Go through other people’s things. Come back rich.', goal: { type: 'search', count: 60 }, money: 32000, xp: 2600 },
  { id: 'f6', vendor: 'fixer', name: 'Warden’s funeral', text: 'He has brothers. Send them after him.', goal: { type: 'kill', kind: 'boss', count: 3 }, money: 96000, xp: 7000, item: 'dossier' },
  { id: 'e1', vendor: 'electrician', name: 'Let there be light', text: 'You are living in the dark. It is embarrassing for both of us.', goal: { type: 'build', room: 'generator', count: 1 }, money: 5000, xp: 500 },
  { id: 'e2', vendor: 'electrician', name: 'Copper thief', text: 'Strip the walls. Nobody is using them.', goal: { type: 'bring', items: { wires: 4, fuse: 2 } }, money: 9000, xp: 800, item: 'battery' },
  { id: 'e3', vendor: 'electrician', name: 'Mast work', text: 'Look at the station’s mast for me. Do not lick anything.', goal: { type: 'visit', place: 'radio', count: 2 }, money: 16000, xp: 1400, item: 'motor' },
  { id: 'e4', vendor: 'electrician', name: 'Moving parts', text: 'Motors, gauges and a clean supply. I am building something loud.', goal: { type: 'bring', items: { motor: 2, gauge: 2, psu: 1 } }, money: 33500, xp: 2400, item: 'gpu' },
  { id: 'o1', vendor: 'outfitter', name: 'Bolt of cloth', text: 'I can make armor out of anything except nothing.', goal: { type: 'bring', items: { cloth: 4, tape: 2 } }, money: 6500, xp: 700, item: 'field' },
  { id: 'o2', vendor: 'outfitter', name: 'Alterations', text: 'Use a needle. It is like a gun, but useful.', goal: { type: 'craft', station: 'washroom', count: 4 }, money: 13000, xp: 1200, item: 'plate3' },
  { id: 'o3', vendor: 'outfitter', name: 'Field test', text: 'Get shot at in my work and come home to tell me about it.', goal: { type: 'survive', count: 8 }, money: 24000, xp: 1900, item: 'heavy4' },
  { id: 'o4', vendor: 'outfitter', name: 'Collector’s pieces', text: 'The checkpoint men wear hand-stitched plates. Bring me fewer of the men.', goal: { type: 'kill', kind: 'guard', count: 15 }, money: 41500, xp: 3000, item: 'trek' },
  { id: 'h1', vendor: 'hunter', name: 'Quiet morning', text: 'Shoot something from far enough away that it is polite.', goal: { type: 'kill', range: 15, count: 5 }, money: 9500, xp: 1000, item: 'harrow' },
  { id: 'h2', vendor: 'hunter', name: 'Winter stores', text: 'Snow is coming. It always is.', goal: { type: 'bring', items: { stew: 5, sugar: 2, fuel: 1 } }, money: 14500, xp: 1300 },
  { id: 'h3', vendor: 'hunter', name: 'Walk with wolves', text: 'Go out among the scavengers. Come home when they are afraid of you.', goal: { type: 'kill', kind: 'scav', count: 20 }, money: 22500, xp: 1800, item: 'scope8' },
  { id: 'h4', vendor: 'hunter', name: 'Over the ridge', text: 'Thirty-five metres. Then we can talk like equals.', goal: { type: 'kill', range: 35, count: 5 }, money: 44000, xp: 3200, item: 'trek' },
  { id: 's1', vendor: 'smuggler', name: 'Small and shiny', text: 'Two watches. I am never on time.', goal: { type: 'bring', items: { watch: 2 } }, money: 17500, xp: 1300 },
  { id: 's2', vendor: 'smuggler', name: 'Unmarked cargo', text: 'The warehouse has a crate with my handwriting on it.', goal: { type: 'visit', place: 'warehouse', count: 3 }, money: 22500, xp: 1700, item: 'suppressor' },
  { id: 's3', vendor: 'smuggler', name: 'Export quality', text: 'The boat crew are thirsty and the boat crew are armed.', goal: { type: 'bring', items: { moonshine: 3 } }, money: 48000, xp: 2800, item: 'wisp' },
  { id: 's4', vendor: 'smuggler', name: 'Rival firm', text: 'Somebody is undercutting me. Undercut them back.', goal: { type: 'kill', kind: 'rival', count: 12 }, money: 68000, xp: 4200, item: 'gold' },
  { id: 'c1', vendor: 'contractor', name: 'Observation', text: 'We only observe. Observe five fewer rivals for me.', goal: { type: 'kill', kind: 'rival', count: 5 }, money: 28000, xp: 2200, item: 'tag' },
  { id: 'c2', vendor: 'contractor', name: 'Paper trail', text: 'I need the drives before my replacement finds them.', goal: { type: 'bring', items: { drive: 3, usb: 2 } }, money: 48000, xp: 3000, item: 'stims' },
  { id: 'c3', vendor: 'contractor', name: 'Listening post', text: 'Your bunker is well placed. Make it useful.', goal: { type: 'build', room: 'intel', count: 2 }, money: 64000, xp: 3800, item: 'vk308' },
  { id: 'c4', vendor: 'contractor', name: 'Regime change', text: 'The Warden is bad for the report I am writing.', goal: { type: 'kill', kind: 'boss', count: 2 }, money: 104000, xp: 6000, item: 'mauler' },
  { id: 'x1', vendor: 'operator', name: 'Proof of life', text: 'You found the frequency. Now show me you can last.', goal: { type: 'survive', count: 12 }, money: 56000, xp: 4000 },
  { id: 'x2', vendor: 'operator', name: 'Static', text: 'Two dossiers. Do not open them. I will know.', goal: { type: 'bring', items: { dossier: 2 } }, money: 72000, xp: 4500, item: 'gpu' },
  { id: 'x3', vendor: 'operator', name: 'Clean power', text: 'I need a relay that never goes dark. Put it on your roof.', goal: { type: 'build', room: 'solar', count: 1 }, money: 128000, xp: 7000, item: 'fort5' },
  { id: 'x4', vendor: 'operator', name: 'The last signal', text: 'Everyone at the checkpoint. Then switch off your radio.', goal: { type: 'kill', kind: 'guard', count: 40 }, money: 200000, xp: 12000, item: 'cell' },
  { id: 'm7', vendor: 'medic', name: 'Bad medicine', text: 'Mother Vesna calls what she does healing. I have seen her patients.', goal: { type: 'kill', kind: 'vesna', count: 1 }, money: 48000, xp: 4000, item: 'stims' },
  { id: 'e5', vendor: 'electrician', name: 'Off the air', text: 'The Heron shot my antenna. Personally.', goal: { type: 'kill', kind: 'heron', count: 1 }, money: 52000, xp: 4000, item: 'nvg' },
  { id: 'o5', vendor: 'outfitter', name: 'Tenderised', text: 'The Butcher owes me for an apron. I will take it out of him.', goal: { type: 'kill', kind: 'butcher', count: 1 }, money: 56000, xp: 4200, item: 'fort5' },
  { id: 's5', vendor: 'smuggler', name: 'Behind closed doors', text: 'Five locked rooms. I only want to know what was in them.', goal: { type: 'vault', count: 5 }, money: 48000, xp: 3500, item: 'key_checkpoint' },
  { id: 'h5', vendor: 'hunter', name: 'Night walker', text: 'Come home in the dark, five times. Then you may call yourself a hunter.', goal: { type: 'night', count: 5 }, money: 44000, xp: 3400, item: 'nvg' },
];

/** The job each vendor is offering right now. */
export const openTasks = (done) => {
  const left = TASKS.filter((t) => !done.includes(t.id));
  return left.filter((t) => left.find((o) => o.vendor === t.vendor) === t);
};

/** How far one raid moves a job along. */
export function raidProgress({ goal }, { survived, stats, night }) {
  if (goal.type === 'survive') return survived ? 1 : 0;
  if (goal.type === 'night') return survived && night ? 1 : 0;
  if (goal.type === 'vault') return stats.vaults;
  if (goal.type === 'visit') return survived && stats.places.includes(goal.place) ? 1 : 0;
  if (goal.type === 'search') return stats.containers;
  if (goal.type === 'kill') return stats.killList.filter((k) => (!goal.kind || k.kind === goal.kind) && (!goal.gun || k.gun === goal.gun) && (!goal.range || k.range >= goal.range)).length;
  return 0;
}
