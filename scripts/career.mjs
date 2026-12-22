/** Plays a new player's first raids back to back and prints how fast they get on. Usage: node scripts/career.mjs [raids] [careers] [first] */
import { Profile } from '../src/profile.js';
import { ROOMS, nextLevel } from '../src/hideout.js';
import { collect, recipesFor, startCraft, waiting } from '../src/workshop.js';
import { ITEMS } from '../src/items.js';
import { VENDORS } from '../src/vendors.js';
import { Raid } from '../src/raid.js';
import { playOut } from './bot.mjs';

const [raids = 40, careers = 3, first = 1] = process.argv.slice(2).map(Number);
for (let c = first; c < first + careers; c++) {
  const now = 1e12;
  const p = new Profile(null, now);
  let clock = 0;
  let marks = '';
  let flea = 0;
  for (let i = 1; i <= raids; i++) {
    p.catchUp(now + clock * 1000);
    p.gearUp();
    const raid = playOut(new Raid(p.raidSetup(c * 1000 + i)));
    clock += raid.time;
    p.finishRaid(raid.result);
    for (const t of p.openJobs) p.finishTask(t.id);
    for (const id in ROOMS) if (nextLevel(id, p.rooms)?.money < p.money * 0.6) p.upgrade(id);
    // Buys missing materials while there is money to spare, as a player would.
    for (const id of Object.keys(ITEMS)) for (const vendor in VENDORS) if (p.wants(id) > 0 && p.money > 40000 && p.stockOf(vendor).some((o) => o.item.id === id && !o.trade && !o.locked && o.left)) p.buy(vendor, id);
    for (const id of waiting(p)) collect(p, id);
    for (const id in p.rooms) for (const c of recipesFor(id)) startCraft(p, c.id);
    if (!flea && p.fleaOpen) flea = i;
    if (i % 10 === 0) marks += `\n  raid ${i} (${(clock / 3600).toFixed(1)}h): level ${p.level}, $${p.money}, survived ${p.record.survived}, jobs ${p.tasks.done.length}, rooms ${Object.values(p.rooms).reduce((a, b) => a + b, 0)}, stash ${p.stash.items.length} items`;
  }
  console.log(`career ${c}: flea market at raid ${flea || 'never'}${marks}`);
}
