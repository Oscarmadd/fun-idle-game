/** Plays a new player's first raids back to back and prints how fast they get on. Usage: node scripts/career.mjs [raids] [careers] */
import { Profile } from '../src/profile.js';
import { ROOMS, nextLevel } from '../src/hideout.js';
import { openTasks } from '../src/tasks.js';
import { Raid } from '../src/raid.js';

const [raids = 40, careers = 3] = process.argv.slice(2).map(Number);
for (let c = 1; c <= careers; c++) {
  const now = 1e12;
  const p = new Profile(null, now);
  let clock = 0;
  let marks = '';
  let flea = 0;
  for (let i = 1; i <= raids; i++) {
    p.catchUp(now + clock * 1000);
    p.gearUp();
    const raid = new Raid(p.raidSetup(c * 1000 + i));
    while (!raid.result) raid.step(1 / 30);
    clock += raid.time;
    p.finishRaid(raid.result);
    for (const t of openTasks(p.tasks.done)) p.finishTask(t.id);
    for (const id in ROOMS) if (nextLevel(id, p.rooms)?.money < p.money * 0.6) p.upgrade(id);
    if (!flea && p.fleaOpen) flea = i;
    if (i % 10 === 0) marks += `\n  raid ${i} (${(clock / 3600).toFixed(1)}h): level ${p.level}, $${p.money}, survived ${p.record.survived}, jobs ${p.tasks.done.length}, rooms ${Object.values(p.rooms).reduce((a, b) => a + b, 0)}, stash ${p.stash.items.length} items`;
  }
  console.log(`career ${c}: flea market at raid ${flea || 'never'}${marks}`);
}
