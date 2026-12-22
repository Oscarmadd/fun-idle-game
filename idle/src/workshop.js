import { CRAFTS, CREW_JOBS, HAND_POWERED, SHRINE_LIMIT, SHRINE_MINUTES } from './crafts.js';
import { autoPut, remove } from './grid.js';
import { CAN_HOURS, FARMS, ROOMS, farmHours } from './hideout.js';
import { ITEMS, makeItem, valueOf } from './items.js';

/**
 * What goes on in the hideout while the player is elsewhere: building, crafting,
 * burning fuel, collecting water and mining. Everything counts in minutes and
 * carries on while the game is closed. State lives in `profile.base`.
 */
export const makeBase = (now) => ({ at: now, on: true, fuel: 0, cards: 0, builds: {}, jobs: {}, farms: { water: { ready: 0, part: 0 }, crypto: { ready: 0, part: 0 } }, boost: {} });

/** Crafting without power still works, only slowly. */
export const SLOW = 0.25;
const CAN_MINUTES = CAN_HOURS * 60;

export const powered = (p) => p.base.on && p.base.fuel > 0;
export const tankMinutes = (p) => p.effects.tank * CAN_MINUTES;
/** Real minutes of power left, with solar panels counted in. */
export const fuelLeft = (p) => p.base.fuel / p.effects.burn;
export const speedOf = (p, station) => (powered(p) || HAND_POWERED.includes(station) ? 1 : SLOW);

/** Tops the tank up from jerry cans in the stash. Returns how many went in. */
export function refuel(p) {
  let used = 0;
  while (p.base.fuel + CAN_MINUTES <= tankMinutes(p) + 0.01) {
    const can = p.stash.items.find((i) => i.id === 'fuel');
    if (!can) break;
    remove(p.stash, can);
    p.base.fuel += CAN_MINUTES;
    used += 1;
  }
  return used;
}

function runJobs(p, minutes, rate, done) {
  for (const [station, job] of Object.entries(p.base.jobs)) {
    if (job.left <= 0) continue;
    job.left -= minutes * (HAND_POWERED.includes(station) ? 1 : rate);
    if (job.left > 0.001) continue;
    job.left = 0;
    job.items = finished(p, job);
    done.push(`${ROOMS[station].name}: ${job.name} ${station === 'crew' ? 'crew is back' : 'is ready'}`);
  }
}

function runFarm(p, id, minutes) {
  const farm = p.base.farms[id];
  const hours = farmHours(id, p.rooms, p.base.cards);
  if (hours === Infinity || farm.ready >= FARMS[id].cap) return;
  farm.part += minutes / 60 / hours;
  const made = Math.min(FARMS[id].cap - farm.ready, Math.floor(farm.part));
  farm.ready += made;
  farm.part = farm.ready >= FARMS[id].cap ? 0 : farm.part - made;
}

/** Runs the hideout up to `now`. Returns a line of news for everything that finished. */
export function runHideout(p, now) {
  const { base } = p;
  const done = [];
  let minutes = Math.max(0, now - base.at) / 60e3;
  base.at = now;
  for (const [id, build] of Object.entries(base.builds)) {
    build.left -= minutes;
    if (build.left > 0) continue;
    delete base.builds[id];
    p.finishBuild(id);
    done.push(`${ROOMS[id].name} is now level ${p.rooms[id]}`);
  }
  // One pass for each stretch with power, then whatever is left without it.
  for (let i = 0; i < 400 && minutes > 0; i++) {
    if (base.on && base.fuel < 1 && p.settings.autoFuel) refuel(p);
    const on = powered(p);
    const stretch = on ? Math.min(minutes, fuelLeft(p)) : minutes;
    runJobs(p, stretch, on ? 1 : SLOW, done);
    runFarm(p, 'water', stretch);
    if (on) {
      runFarm(p, 'crypto', stretch);
      base.fuel = Math.max(0, base.fuel - stretch * p.effects.burn);
      if (base.fuel < 0.01) base.fuel = 0;
    }
    minutes -= stretch;
  }
  return done;
}

const LOOT = Object.keys(ITEMS).filter((id) => !['trophy'].includes(ITEMS[id].kind) && ITEMS[id].value < 40000);

/** Random items adding up to roughly `worth`. */
function haul(worth) {
  const items = [];
  let left = worth;
  while (items.length < 8 && left > 400) {
    const fit = LOOT.filter((id) => ITEMS[id].value <= left && ITEMS[id].value > left * 0.08);
    if (!fit.length) break;
    const item = makeItem(fit[Math.floor(Math.random() * fit.length)]);
    left -= valueOf(item);
    items.push(item);
  }
  return items;
}

function finished(p, job) {
  if (job.worth) {
    const items = haul(job.worth);
    // The shrine sometimes knows what you are looking for.
    if (job.gift) items.push(makeItem(job.gift));
    return items;
  }
  const { gives, count } = CRAFTS.find((c) => c.id === job.id);
  return Array.from({ length: count }, () => makeItem(gives));
}

export const recipesFor = (station) => CRAFTS.filter((c) => c.station === station);
/** Real minutes a recipe takes with the ventilation and skills there are now. */
export const craftMinutes = (p, recipe) => recipe.minutes * p.effects.craftSpeed;

const busy = (p, station) => (!p.rooms[station] ? `Build the ${ROOMS[station].name.toLowerCase()} first.` : p.base.jobs[station] ? 'It is already busy.' : null);

export function startCraft(p, id) {
  const recipe = CRAFTS.find((c) => c.id === id);
  const error = busy(p, recipe.station);
  if (error) return error;
  if (p.rooms[recipe.station] < recipe.level) return `Needs ${ROOMS[recipe.station].name.toLowerCase()} level ${recipe.level}.`;
  if (!p.hasAll(recipe.needs)) return 'You are missing materials.';
  p.spend(recipe.needs);
  const total = craftMinutes(p, recipe);
  p.base.jobs[recipe.station] = { id, name: recipe.name, left: total, total };
  return null;
}

export function sendCrew(p, id) {
  const job = CREW_JOBS.find((c) => c.id === id);
  const error = busy(p, 'crew');
  if (error) return error;
  if (p.rooms.crew < job.level) return `Needs salvage crew level ${job.level}.`;
  if (p.money < job.money) return 'You can’t afford that.';
  if (!p.hasAll(job.needs)) return 'You are missing supplies.';
  p.money -= job.money;
  p.spend(job.needs);
  // Most trips are ordinary and a few are very good.
  const [low, high] = job.worth;
  p.base.jobs.crew = { id, name: job.name, left: job.minutes, total: job.minutes, worth: low + (high - low) * Math.random() ** 1.7 };
  return null;
}

/** Leaves up to five things from the stash on the shrine. They don't come back. */
export function offer(p, uids) {
  const error = busy(p, 'shrine');
  if (error) return error;
  const items = uids.map((uid) => p.stash.items.find((i) => i.uid === uid)).filter(Boolean).slice(0, SHRINE_LIMIT);
  if (!items.length) return 'Put something on it first.';
  const total = items.reduce((s, i) => s + valueOf(i), 0);
  for (const item of items) remove(p.stash, item);
  const wishes = Object.keys(ITEMS).filter((id) => p.wants(id) > 0);
  const gift = total >= 30000 && wishes.length && Math.random() < 0.25 ? wishes[Math.floor(Math.random() * wishes.length)] : undefined;
  p.base.jobs.shrine = { id: 'shrine', name: 'Offering', left: SHRINE_MINUTES, total: SHRINE_MINUTES, worth: total * (0.5 + Math.random() * 1.1), gift };
  return null;
}

/** Moves what a station has made to the stash. Whatever doesn't fit waits there. */
export function collect(p, station) {
  const { jobs, farms } = p.base;
  if (FARMS[station]) {
    let got = 0;
    while (farms[station].ready > 0 && autoPut(p.stash, makeItem(FARMS[station].item))) {
      farms[station].ready -= 1;
      got += 1;
    }
    return got ? null : 'There is nothing to collect, or no room for it.';
  }
  const job = jobs[station];
  if (!job || job.left > 0) return 'It isn’t finished yet.';
  const before = job.items.length;
  job.items = job.items.filter((item) => !autoPut(p.stash, item));
  if (job.items.length) return job.items.length < before ? 'The stash is full, so some of it is still waiting.' : 'The stash is full.';
  delete jobs[station];
  p.upkeep(job.total);
  if (CRAFTS.some((c) => c.station === station)) p.countJob('craft', station);
  return null;
}

/** Stations with something waiting to be picked up. */
export const waiting = (p) => [...Object.keys(p.base.jobs).filter((id) => p.base.jobs[id].left <= 0), ...Object.keys(FARMS).filter((id) => p.base.farms[id].ready > 0)];

export function installCard(p) {
  if (p.base.cards >= p.effects.cards) return 'There is no free slot. Upgrade the farm first.';
  if (!p.count('gpu')) return 'You need a graphics card.';
  p.spend({ gpu: 1 });
  p.base.cards += 1;
  return null;
}
