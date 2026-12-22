import { AMMO, ARMORS, BOSSES, HELMETS, NIGHT, POUCHES, ROUNDS, SUPPLIES, WEATHER } from './config.js';
import { GUN_SLOTS, SLOTS, attach, detach, equip, find, move, roundsOf, takeRounds, wearPack } from './carry.js';
import { CRAFTS } from './crafts.js';
import { autoPut, makeGrid, remove, tidy, usedSquares } from './grid.js';
import { ROOMS, effects as roomEffects, missingFor, nextLevel, wanted } from './hideout.js';
import { ITEMS, gunStats, isSpent, makeItem, reserveIds, valueOf } from './items.js';
import { FEE, FLEA_LEVEL, MAX_OFFERS, makeMarket, moveMarket } from './market.js';
import { scavKit } from './scav.js';
import { SKILLS, skillGains, skillLevel } from './skills.js';
import { TASKS, openTasks, raidProgress } from './tasks.js';
import { RESTOCK_MINUTES, VENDORS, trustFrom, vendorPrice } from './vendors.js';
import { makeBase, powered, runHideout } from './workshop.js';

const KEY = 'greyline-raider-1';
const STASH_W = 10;
const STASH_ROWS = 16;
/** Minutes between drifter runs. */
export const SCAV_WAIT = 20;
/** Of each kind of gear, how many of the best are kept when the stash gets full. */
const SPARE_GEAR = 3;
export const WORN = SLOTS;
/** Boxes of rounds packed for each weapon when gearing up. */
const PACKED_BOXES = 2;
/** What a player with nothing left is given: a worn pistol, one box to go with it, a soft vest, two bandages and a medkit. */
const issue = (id, n) => Object.assign(makeItem(id, undefined, n), { issued: true });
const POCKETS = { w: 5, h: 1 };
const emptyKit = (pouch) => ({ ...Object.fromEntries(SLOTS.map((s) => [s, null])), packGrid: makeGrid({ w: 0, h: 0 }), pockets: makeGrid(POCKETS), pouch });
/** Cover for worn gear: what it costs against its value, how much comes back and how many minutes it takes. */
export const COVER = {
  basic: { name: 'Basic cover', vendor: 'quartermaster', rate: 0.09, chance: 0.6, minutes: 240 },
  fast: { name: 'Priority cover', vendor: 'smuggler', rate: 0.17, chance: 0.8, minutes: 60 },
};

export const xpNeed = (level) => 700 + (level - 1) * 420;

/** Everything the player owns between raids, and every change they can make to it. */
export class Profile {
  constructor(saved, now = Date.now()) {
    Object.assign(this, {
      money: 25000, xp: 0, level: 1, rooms: {}, skills: {}, luck: { misses: 0, found: 0 }, trophies: [],
      stash: makeGrid({ w: STASH_W, h: STASH_ROWS }), kit: emptyKit(makeGrid(POUCHES[0])),
      tasks: { done: [], progress: {} }, stock: { at: 0, left: {} }, market: makeMarket(), record: { raids: 0, survived: 0, kills: 0, streak: 0, best: 0, longest: 0, scavs: 0 },
      base: makeBase(now), scavAt: 0, claims: [], settings: {},
    }, saved);
    this.settings = { plan: [], autoSell: true, sound: true, volume: 0.7, weather: 0.6, autoFuel: true, eat: false, stim: false, night: false, cover: 'none', ...this.settings };
    if (!this.next) this.#lookAhead();
    delete this.income;
    if (saved) reserveIds(Math.max(0, ...this.#everything().map((i) => i.uid)));
    else this.#firstKit();
    this.#growStash();
    this.catchUp(now);
  }

  static load() {
    try {
      return new Profile(JSON.parse(localStorage.getItem(KEY)));
    } catch {
      return new Profile(null);
    }
  }

  save() {
    try {
      localStorage.setItem(KEY, JSON.stringify(this));
    } catch {
      // Private windows can refuse storage. The game still runs, it just won't be remembered.
    }
  }

  /** Back to a new player. Only the sound settings stay, and `settings` stays the same object for whoever holds it. */
  reset() {
    const { settings } = this;
    const { sound, volume, weather } = settings;
    const fresh = new Profile(null);
    Object.assign(settings, fresh.settings, { sound, volume, weather });
    for (const key of Object.keys(this)) delete this[key];
    Object.assign(this, fresh, { settings });
    this.save();
  }

  #everything() {
    return [...this.stash.items, ...WORN.map((s) => this.kit[s]).filter(Boolean), ...this.kit.packGrid.items, ...this.kit.pockets.items, ...this.kit.pouch.items, ...this.market.listings.map((l) => l.item), ...this.market.mine.map((l) => l.item), ...this.claims.map((c) => c.item), ...Object.values(this.base.jobs).flatMap((j) => j.items ?? [])];
  }

  /** A new player owns what they are wearing. The stash starts empty. */
  #firstKit() {
    this.kit.gun = makeItem('kr5', { sight: 'dot' });
    this.kit.armor = makeItem('vest2');
    this.kit.gun.loaded = { type: 'std', n: 30 };
    wearPack(this.kit, makeItem('field'));
    for (const id of ['rifle_std', 'rifle_std', 'rifle_std', 'bandage', 'medkit']) autoPut(this.kit.pockets, makeItem(id));
  }

  #growStash() {
    const { rows, pouch } = roomEffects(this.rooms);
    this.stash.h = STASH_ROWS + rows;
    Object.assign(this.kit.pouch, POUCHES[pouch]);
  }

  /** Hideout and skill effects together. */
  get effects() {
    const out = { haggle: 1, ...roomEffects(this.rooms, powered(this)) };
    for (const [id, skill] of Object.entries(SKILLS)) {
      for (const [key, value] of Object.entries(skill.effect(skillLevel(this.skills[id] ?? 0).level))) out[key] *= value;
    }
    return out;
  }

  /** Runs whatever happened while the game was closed. Returns flea market sales and hideout news. */
  catchUp(now = Date.now()) {
    const news = runHideout(this, now);
    this.claims = this.claims.filter(({ item, at }) => {
      if (at > now || !autoPut(this.stash, item)) return true;
      news.push(`Insurance returned your ${ITEMS[item.id].name}`);
      return false;
    });
    if (now - this.stock.at > RESTOCK_MINUTES * 60e3) this.stock = { at: now, left: {} };
    const sold = moveMarket(this.market, now);
    for (const s of sold) {
      this.money += s.price;
      this.market.log.unshift({ id: s.item.id, price: s.price, buyer: s.buyer, at: now });
    }
    this.market.log.length = Math.min(this.market.log.length, 12);
    return { sold, news };
  }

  // ---- Moving gear around ---------------------------------------------------

  /** Named grids for `carry.js`. */
  get grids() {
    const { pack, packGrid, pockets, pouch } = this.kit;
    return { stash: this.stash, ...(pack && { pack: packGrid }), pockets, pouch };
  }

  /** Leftovers from any change go to the stash. */
  spill(item) {
    return autoPut(this.stash, item);
  }

  find(uid) {
    return find(this, uid);
  }

  equip(uid, slot) {
    return equip(this, uid, slot);
  }

  unequip(slot) {
    if (!this.kit[slot]) return null;
    if (slot === 'pack') this.unload();
    return move(this, this.kit[slot].uid, 'stash');
  }

  move(uid, where, x, y, rot) {
    if (where === 'stash' && this.kit.pack?.uid === uid) return this.unequip('pack');
    return move(this, uid, where, x, y, rot);
  }

  attach(modUid, gunUid = (this.kit.gun ?? this.kit.second)?.uid) {
    return attach(this, modUid, gunUid);
  }

  detach(gunUid, slot) {
    return detach(this, gunUid, slot, 'stash');
  }

  unload() {
    for (const item of [...this.kit.packGrid.items]) this.move(item.uid, 'stash');
  }

  tidyStash() {
    tidy(this.stash);
  }

  repairCost(item) {
    const full = ARMORS[item.id]?.points ?? HELMETS[item.id]?.points;
    return full ? Math.round(ITEMS[item.id].value * 0.45 * (1 - item.points / full) * this.effects.repair) : 0;
  }

  repair(uid) {
    const { item } = this.find(uid);
    const cost = this.repairCost(item);
    if (cost > this.money) return 'You can’t afford that.';
    this.money -= cost;
    item.points = (ARMORS[item.id] ?? HELMETS[item.id]).points;
    return null;
  }

  // ---- What things are wanted for ---------------------------------------------

  /** Jobs that vendors are offering now, one each. */
  get openJobs() {
    return openTasks(this.tasks.done).filter((t) => this.vendorOpen(t.vendor));
  }

  /** Places that unfinished jobs send you to, each with the names of those jobs. */
  jobPlaces() {
    const out = {};
    for (const task of this.openJobs) {
      const { place, kind } = task.goal;
      const id = place ?? BOSSES[kind]?.home ?? (kind === 'guard' ? 'checkpoint' : null);
      if (id && !this.taskState(task).ready) (out[id] ??= []).push(task.name);
    }
    return out;
  }

  /** Whether an open job wants more of an item handed in than there are in the stash. */
  jobShort(id) {
    return this.#jobNeeds(id) > this.count(id);
  }

  /**
   * The ids of the items to hand in for open jobs, and no more of each than the jobs ask for.
   * What's in the stash counts first, then `others` in order.
   */
  handIns(...others) {
    const left = {};
    for (const { goal } of this.openJobs) for (const [id, n] of Object.entries(goal.items ?? {})) left[id] = (left[id] ?? 0) + n;
    return new Set([this.stash, ...others].flatMap((grid) => grid.items).filter((i) => left[i.id]-- > 0).map((i) => i.uid));
  }

  #jobNeeds(id) {
    return this.openJobs.reduce((n, t) => n + (t.goal.items?.[id] ?? 0), 0);
  }

  /** Station levels as they will be once the current building work is done. */
  get planned() {
    const out = { ...this.rooms };
    for (const id in this.base.builds) out[id] = (out[id] ?? 0) + 1;
    return out;
  }

  /** How many more of an item the hideout and open jobs want than the player has. */
  wants(id) {
    return Math.max(0, wanted(id, this.planned, this.level) + this.#jobNeeds(id) - this.count(id));
  }

  /** How many of an item are worth holding on to, looking a little further ahead than `wants`. */
  #keep(id) {
    const { kind } = ITEMS[id];
    const soon = Object.keys(ROOMS).reduce((n, room) => {
      const next = nextLevel(room, this.planned);
      return n + (next && next.rank <= this.level + 3 ? next.needs[id] ?? 0 : 0);
    }, 0);
    const craft = Math.max(0, ...CRAFTS.filter((c) => c.needs[id] && (this.rooms[c.station] ?? 0) >= c.level).map((c) => c.needs[id]));
    const spare = { gpu: 12, fuel: 3, ration: 4, stims: 4, moonshine: 2, tag: 6, coin: 1 }[id] ?? { valuable: 0 }[kind] ?? 1;
    return soon + this.#jobNeeds(id) + craft + spare;
  }

  count(id) {
    return this.stash.items.filter((i) => i.id === id).length;
  }

  spend(needs) {
    for (const [id, n] of Object.entries(needs)) for (let i = 0; i < n; i++) remove(this.stash, this.stash.items.find((o) => o.id === id));
  }

  hasAll(needs) {
    return Object.entries(needs).every(([id, n]) => this.count(id) >= n);
  }

  /** Starts building the next level of a station. Small jobs finish on the spot. */
  upgrade(room) {
    if (this.base.builds[room]) return 'It is already being built.';
    const level = nextLevel(room, this.rooms);
    if (!level) return `${ROOMS[room].name} is finished.`;
    const missing = missingFor(room, this.rooms, this.level);
    if (missing.length) return `Needs ${missing.join(' and ')} first.`;
    if (this.money < level.money) return 'You can’t afford that yet.';
    if (!this.hasAll(level.needs)) return 'You are missing materials.';
    this.money -= level.money;
    this.spend(level.needs);
    if (level.minutes) this.base.builds[room] = { left: level.minutes, total: level.minutes };
    else this.finishBuild(room);
    return null;
  }

  finishBuild(room) {
    this.rooms[room] = (this.rooms[room] ?? 0) + 1;
    // A new generator comes with something in the tank.
    if (room === 'generator' && this.rooms.generator === 1) this.base.fuel = 120;
    this.upkeep(20);
    this.#growStash();
  }

  /** Building and crafting teach the hideout skill. */
  upkeep(minutes) {
    this.skills.upkeep = (this.skills.upkeep ?? 0) + 8 + Math.min(60, minutes * 0.5);
  }

  // ---- Vendors ------------------------------------------------------------------

  trust(vendor) {
    return Math.min(3, trustFrom(TASKS.filter((t) => t.vendor === vendor && this.tasks.done.includes(t.id)).length));
  }

  /** Some vendors only deal with people who have made a name for themselves. */
  vendorOpen(vendor) {
    const { level = 1, job } = VENDORS[vendor].opens ?? {};
    return this.level >= level && (!job || this.tasks.done.includes(job));
  }

  stockOf(vendor) {
    return VENDORS[vendor].stock.map(([id, trust, count, { mods, trade } = {}]) => {
      const item = { id, mods: mods ?? (ITEMS[id].kind === 'gun' ? {} : undefined), points: (ARMORS[id] ?? HELMETS[id])?.points };
      return { item, trust, trade, locked: !this.vendorOpen(vendor) || trust > this.trust(vendor), left: this.stock.left[`${vendor}.${id}`] ?? count, price: trade ? 0 : vendorPrice(item) };
    });
  }

  buy(vendor, id) {
    const offer = this.stockOf(vendor).find((o) => o.item.id === id);
    if (offer.locked) return `Needs trust level ${offer.trust}.`;
    if (offer.left <= 0) return 'Sold out until the next restock.';
    if (offer.price > this.money) return 'You can’t afford that.';
    if (offer.trade && !this.hasAll(offer.trade)) return 'You don’t have what they want for it.';
    if (!autoPut(this.stash, makeItem(id, offer.item.mods))) return 'The stash is full.';
    this.money -= offer.price;
    if (offer.trade) this.spend(offer.trade);
    this.stock.left[`${vendor}.${id}`] = offer.left - 1;
    return null;
  }

  /** The best vendor offer for an item, as `{ vendor, price }`. */
  bestOffer(item) {
    const { kind } = ITEMS[item.id];
    const vendor = Object.keys(VENDORS).filter((id) => VENDORS[id].buys[kind] && this.vendorOpen(id)).reduce((a, b) => (VENDORS[b].buys[kind] > VENDORS[a].buys[kind] ? b : a));
    return { vendor, price: Math.round(valueOf(item) * Math.min(0.9, VENDORS[vendor].buys[kind] * this.effects.haggle)) };
  }

  sell(uid) {
    const found = this.find(uid);
    if (!found) return 'That is gone.';
    if (found.slot === 'pack') this.unload();
    if (found.slot === 'pack' && this.kit.packGrid.items.length) return 'Empty the backpack first.';
    const { price } = this.bestOffer(found.item);
    if (found.slot === 'pack') wearPack(this.kit, null);
    else if (found.slot) this.kit[found.slot] = null;
    else remove(found.grid, found.item);
    this.money += price;
    this.skills.haggling = (this.skills.haggling ?? 0) + Math.min(12, 1 + price / 1500);
    return null;
  }

  /** Things from the stash that nothing needs. Spare gear only counts once the stash is getting full. */
  get junk() {
    const seen = {};
    const keep = {};
    const crowded = usedSquares(this.stash) > this.stash.w * this.stash.h * 0.7;
    const best = {};
    if (crowded) for (const item of [...this.stash.items].sort((a, b) => valueOf(b) - valueOf(a))) (best[ITEMS[item.id].kind] ??= []).push(item);
    return this.stash.items.filter((item) => {
      const { id } = item;
      const { kind } = ITEMS[id];
      if (crowded && WORN.includes(kind)) return best[kind].indexOf(item) >= SPARE_GEAR;
      if (crowded && kind === 'mod') return best.mod.filter((o) => o.id === id).indexOf(item) >= 2;
      if (kind === 'key' || isSpent(item)) return crowded && (seen[id] = (seen[id] ?? 0) + 1) > (kind === 'key' ? 2 : 6);
      if (!['valuable', 'material', 'medical', 'food'].includes(kind)) return false;
      keep[id] ??= this.#keep(id);
      seen[id] = (seen[id] ?? 0) + 1;
      return seen[id] > keep[id];
    });
  }

  sellJunk() {
    let total = 0;
    for (const item of this.junk) {
      total += this.bestOffer(item).price;
      this.sell(item.uid);
    }
    return total;
  }

  // ---- Jobs ------------------------------------------------------------------------

  taskState(task) {
    if (task.goal.type === 'build') {
      const have = Math.min(task.goal.count, this.rooms[task.goal.room] ?? 0);
      return { have, need: task.goal.count, ready: have >= task.goal.count };
    }
    if (task.goal.type === 'bring') {
      const parts = Object.entries(task.goal.items).map(([id, n]) => [Math.min(n, this.count(id)), n]);
      const have = parts.reduce((s, [a]) => s + a, 0);
      const need = parts.reduce((s, [, b]) => s + b, 0);
      return { have, need, ready: have >= need };
    }
    const have = Math.min(task.goal.count, this.tasks.progress[task.id] ?? 0);
    return { have, need: task.goal.count, ready: have >= task.goal.count };
  }

  /** Moves jobs that count things done outside a raid. */
  countJob(type, what) {
    for (const { id, goal } of this.openJobs) if (goal.type === type && (!goal.station || goal.station === what)) this.tasks.progress[id] = (this.tasks.progress[id] ?? 0) + 1;
  }

  finishTask(id) {
    const task = TASKS.find((t) => t.id === id);
    if (this.tasks.done.includes(id) || !this.taskState(task).ready) return 'That job isn’t finished yet.';
    if (task.goal.items) this.spend(task.goal.items);
    if (task.item && !autoPut(this.stash, makeItem(task.item, task.item === 'longbow' ? { sight: 'scope8' } : {}))) this.money += ITEMS[task.item].value;
    this.tasks.done.push(id);
    this.money += Math.round(task.money * this.effects.jobPay);
    this.addXp(task.xp);
    return null;
  }

  addXp(amount) {
    this.xp += Math.round(amount * this.effects.xpGain);
    const from = this.level;
    while (this.xp >= xpNeed(this.level)) this.xp -= xpNeed(this.level++);
    return this.level - from;
  }

  // ---- Flea market ------------------------------------------------------------------

  get fleaOpen() {
    return this.level >= FLEA_LEVEL;
  }

  fleaBuy(uid) {
    const listing = this.market.listings.find((l) => l.item.uid === uid);
    if (!this.fleaOpen) return `The flea market opens at level ${FLEA_LEVEL}.`;
    if (!listing) return 'Someone else bought it first.';
    if (listing.price > this.money) return 'You can’t afford that.';
    if (!autoPut(this.stash, listing.item)) return 'The stash is full.';
    this.money -= listing.price;
    this.market.listings = this.market.listings.filter((l) => l !== listing);
    return null;
  }

  fleaFee(price) {
    return Math.round(price * FEE * this.effects.fee);
  }

  fleaSell(uid, price) {
    const found = this.find(uid);
    if (!this.fleaOpen) return `The flea market opens at level ${FLEA_LEVEL}.`;
    if (!found?.grid) return 'Only things from your stash can be listed.';
    if (!(price >= 1)) return 'Set a price first.';
    if (this.market.mine.length >= MAX_OFFERS) return `You can have ${MAX_OFFERS} offers at a time.`;
    if (this.fleaFee(price) > this.money) return 'You can’t afford the listing fee.';
    this.money -= this.fleaFee(price);
    remove(found.grid, found.item);
    this.market.mine.push({ item: found.item, price: Math.round(price) });
    return null;
  }

  fleaCancel(uid) {
    const offer = this.market.mine.find((l) => l.item.uid === uid);
    if (!offer) return 'It has already sold.';
    if (!autoPut(this.stash, offer.item)) return 'The stash is full.';
    this.market.mine = this.market.mine.filter((l) => l !== offer);
    return null;
  }

  // ---- Raids ------------------------------------------------------------------------

  /** Fills empty slots with the best spare gear, then the cheapest sensible buys. */
  gearUp() {
    const score = (item) => (item.mods ? gunStats(item).pen * 1e6 : 0) + valueOf(item);
    for (const slot of WORN) {
      if (this.kit[slot] || slot === 'second') continue;
      const spare = this.stash.items.filter((i) => ITEMS[i.id].kind === slot).sort((a, b) => score(b) - score(a))[0];
      if (spare) {
        this.equip(spare.uid);
        continue;
      }
      if (slot === 'eyes' && !this.settings.night) continue;
      const offers = Object.keys(VENDORS).flatMap((vendor) => this.stockOf(vendor).map((o) => ({ ...o, vendor })))
        .filter((o) => ITEMS[o.item.id].kind === slot && !o.locked && !o.trade && o.left > 0 && o.price < this.money * (slot === 'gun' ? 0.6 : 0.3));
      const best = offers.sort((a, b) => b.price - a.price)[0];
      if (best && !this.buy(best.vendor, best.item.id)) this.equip(this.stash.items[this.stash.items.length - 1].uid);
    }
    for (const slot of ['armor', 'helmet']) {
      const item = this.kit[slot];
      if (item && this.repairCost(item) > 0 && this.repairCost(item) < this.money * 0.25) this.repair(item.uid);
    }
    for (const slot of GUN_SLOTS) if (this.kit[slot]) this.packRounds(this.kit[slot]);
    for (const [id, n] of Object.entries(SUPPLIES)) this.#pack(id, () => roundsOf(this, id) >= n, this.money * (id === 'grenade' ? 0.1 : 0.4));
  }

  /** Rounds of any kind being carried for a gun, not counting its magazine. */
  roundsFor(gun) {
    return Object.keys(AMMO).reduce((n, type) => n + roundsOf(this, `${ROUNDS[gun.id]}_${type}`), 0);
  }

  /** Fills a gun's magazine and packs a couple of boxes for it, buying plain rounds if there are none at home. */
  packRounds(gun) {
    const caliber = ROUNDS[gun.id];
    const plain = `${caliber}_std`;
    const enough = ITEMS[plain].stack * PACKED_BOXES;
    this.#pack(plain, () => this.roundsFor(gun) >= enough, this.money, (i) => ITEMS[i.id].kind === 'ammo' && i.id.startsWith(`${caliber}_`));
    this.loadUp(gun);
  }

  /** Moves boxes of something from the stash to the bag until there are `enough`, buying more for up to `budget` a box. `fits` allows other kinds from the stash. */
  #pack(id, enough, budget, fits = (i) => i.id === id) {
    for (let tries = 0; tries < 8 && !enough(); tries++) {
      let box = this.stash.items.filter(fits).sort((a, b) => (b.id === id) - (a.id === id))[0];
      if (!box) {
        const seller = Object.keys(VENDORS).find((v) => this.stockOf(v).some((o) => o.item.id === id && !o.locked && o.left > 0 && o.price <= Math.min(budget, this.money)));
        if (!seller || this.buy(seller, id)) break;
        box = this.stash.items.find((i) => i.id === id);
      }
      if (!box || (this.move(box.uid, 'pockets') && this.move(box.uid, 'pack'))) break;
    }
  }

  /** Tops up a magazine from what is being carried. */
  loadUp(gun) {
    const { mag } = gunStats(gun);
    const type = gun.loaded?.n ? gun.loaded.type : Object.keys(AMMO).find((t) => roundsOf(this, `${ROUNDS[gun.id]}_${t}`) > 0);
    if (!type) return;
    const had = gun.loaded?.n ?? 0;
    gun.loaded = { type, n: had + takeRounds(this, `${ROUNDS[gun.id]}_${type}`, Math.max(0, mag - had)) };
  }

  /** Everything `new Raid()` needs. The kit is handed over, and comes back in `finishRaid`. */
  raidSetup(seed) {
    const { effects, settings } = this;
    this.cover = null;
    const price = this.coverPrice(settings.cover);
    if (price > 0 && price <= this.money && !this.coverLocked(settings.cover)) {
      this.money -= price;
      this.cover = settings.cover;
    }
    const use = (id, on) => on && this.count(id) > 0 && (this.spend({ [id]: 1 }), true);
    this.base.boost = { fed: use('ration', this.settings.eat), stim: use('stims', this.settings.stim) };
    if (this.base.boost.stim) effects.damage *= 0.8;
    if (!this.kit.gun && !this.kit.second) {
      this.kit.gun = issue('pm9');
      this.kit.armor ??= issue('vest2');
      for (const [id, n] of [['pistol_std'], ['bandage', 2], ['medkit', 2]]) autoPut(this.kit.pockets, issue(id, n)) || autoPut(this.kit.packGrid, issue(id, n));
    }
    for (const slot of GUN_SLOTS) if (this.kit[slot]) this.loadUp(this.kit[slot]);
    return { seed, kit: this.kit, plan: settings.plan, luck: this.luck, effects, night: settings.night, ...this.#outside(), keys: this.stash.items.filter((i) => ITEMS[i.id].kind === 'key') };
  }

  /** Rolls the weather and who is around for the next raid. Rumors are mostly right. */
  #lookAhead() {
    const roll = Math.random() * Object.values(WEATHER).reduce((s, w) => s + w.weight, 0);
    let sum = 0;
    const weather = Object.keys(WEATHER).find((id) => (sum += WEATHER[id].weight) > roll);
    const bosses = Object.keys(BOSSES).filter((id) => Math.random() < BOSSES[id].chance);
    const rumors = Object.keys(BOSSES).filter((id) => Math.random() < (bosses.includes(id) ? 0.75 : 0.05));
    this.next = { weather, bosses, rumors };
  }

  #outside() {
    return { weather: this.next.weather, bosses: this.next.bosses };
  }

  /** Whether a job asks for this boss. */
  hunting(id) {
    return this.openJobs.some((t) => t.goal.kind === id);
  }

  coverLocked(id) {
    return COVER[id] ? !this.vendorOpen(COVER[id].vendor) : false;
  }

  coverPrice(id) {
    return COVER[id] ? Math.round(WORN.reduce((s, slot) => s + (this.kit[slot] ? valueOf(this.kit[slot]) : 0), 0) * COVER[id].rate) : 0;
  }

  /** Nothing is left of a key once it has been used up. */
  #dropSpentKeys() {
    this.stash.items = this.stash.items.filter((i) => i.uses === undefined || i.uses > 0);
  }

  scavMinutes(now = Date.now()) {
    return Math.max(0, (this.scavAt - now) / 60e3);
  }

  /** A stranger with whatever they had on them. Nothing of the player's is at risk. */
  scavSetup(seed) {
    return { seed, scav: true, night: this.settings.night, ...this.#outside(), kit: scavKit(seed, this.settings.night), plan: this.settings.plan, luck: this.luck };
  }

  /** Banks a drifter run. They hand over everything if they make it out. */
  finishScav(result, now = Date.now()) {
    const { survived, stats, kit } = result;
    const items = survived ? [...WORN.map((s) => kit[s]).filter(Boolean), ...kit.packGrid.items, ...kit.pockets.items] : [];
    const report = { ...result, scav: true, kills: stats.killList.length, items, levels: 0, skills: {}, tasks: [], recovered: [], lootValue: items.reduce((s, i) => s + valueOf(i), 0) };
    report.xp = Math.round((stats.searched * 12 + stats.places.length * 40 + report.kills * 30 + (survived ? 150 : 0)) * this.effects.xpGain);
    report.levels = this.addXp(report.xp / this.effects.xpGain);
    this.scavAt = now + SCAV_WAIT * this.effects.scavWait * 60e3;
    this.record.scavs += 1;
    this.#lookAhead();
    this.#bringHome(items, report);
    return report;
  }

  /** Loot goes home, dearest first, and anything that won't fit is sold on the spot. Rounds stay packed for next time. */
  #bringHome(items, report) {
    report.left = 0;
    for (const item of items.sort((a, b) => valueOf(b) - valueOf(a))) {
      if (ITEMS[item.id].kind === 'trophy' && !this.trophies.includes(item.id)) this.trophies.push(item.id);
      remove(this.kit.packGrid, item);
      remove(this.kit.pockets, item);
      remove(this.kit.pouch, item);
      if (autoPut(this.stash, item)) continue;
      this.money += this.bestOffer(item).price;
      report.left += 1;
    }
    report.sold = this.settings.autoSell ? this.sellJunk() : 0;
  }

  /** Banks a finished raid. Returns what to show on the report. */
  finishRaid(result, now = Date.now()) {
    const { survived, stats, kit } = result;
    const fx = this.effects;
    const kills = stats.killList.length;
    const loot = (grid) => grid.items.filter((i) => !isSpent(i));
    const brought = survived ? [...loot(kit.packGrid), ...loot(kit.pockets), ...kit.pouch.items] : [...kit.pouch.items];
    const report = { ...result, kills, items: brought, xp: 0, levels: 0, skills: {}, tasks: [], recovered: [] };
    report.xp = Math.round((stats.killList.reduce((s, k) => s + ({ scav: 40, deserter: 65, guard: 95, crew: 110, rival: 130 }[k.kind] ?? 500), 0) + stats.searched * 18 + stats.places.length * 60 + stats.vaults * 150 + (survived ? 300 : 0)) * (survived ? 1 : 0.6) * (this.base.boost.fed ? 1.25 : 1) * (result.night ? NIGHT.xp : 1));
    this.base.boost = {};
    report.levels = this.addXp(report.xp);
    report.xp = Math.round(report.xp * fx.xpGain);
    for (const [id, gain] of Object.entries(skillGains(result))) {
      const before = skillLevel(this.skills[id] ?? 0).level;
      this.skills[id] = (this.skills[id] ?? 0) + gain * fx.skillGain;
      const after = skillLevel(this.skills[id]).level;
      if (after > before) report.skills[id] = after;
    }
    for (const task of this.openJobs) {
      const gain = raidProgress(task, result);
      if (!gain) continue;
      this.tasks.progress[task.id] = (this.tasks.progress[task.id] ?? 0) + gain;
      report.tasks.push({ name: task.name, ...this.taskState(task) });
    }
    if (survived) {
      this.kit = kit;
      // Issued kit is handed back.
      for (const slot of WORN) if (kit[slot]?.issued) kit[slot] = null;
      for (const grid of [kit.pockets, kit.packGrid, kit.pouch]) grid.items = grid.items.filter((i) => !i.issued);
    } else {
      // Friends of the hideout sometimes get to the body first.
      report.recovered = WORN.map((s) => kit[s]).filter((item) => item && !item.issued && Math.random() < fx.recover);
      const cover = COVER[this.cover];
      report.insured = cover ? cover.minutes : 0;
      if (cover) for (const item of WORN.map((s) => kit[s])) if (item && !item.issued && !report.recovered.includes(item) && Math.random() < cover.chance) this.claims.push({ item, at: now + cover.minutes * 60e3 });
      this.kit = emptyKit(kit.pouch);
    }
    this.cover = null;
    this.#dropSpentKeys();
    this.#lookAhead();
    this.#bringHome([...brought, ...report.recovered], report);
    const { record } = this;
    record.raids += 1;
    record.survived += survived ? 1 : 0;
    record.streak = survived ? record.streak + 1 : 0;
    record.best = Math.max(record.best, survived ? result.lootValue : 0);
    record.kills += kills;
    record.longest = Math.max(record.longest, stats.longest);
    return report;
  }
}
