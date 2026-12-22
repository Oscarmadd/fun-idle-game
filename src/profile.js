import { ARMORS, HELMETS, MODS, PACKS, POUCH } from './config.js';
import { autoPut, makeGrid, remove, tidy } from './grid.js';
import { ROOMS, effects as roomEffects, nextLevel, wanted } from './hideout.js';
import { ITEMS, gunStats, makeItem, reserveIds, valueOf } from './items.js';
import { FEE, FLEA_LEVEL, MAX_OFFERS, makeMarket, moveMarket } from './market.js';
import { SKILLS, skillGains, skillLevel } from './skills.js';
import { TASKS, openTasks, raidProgress } from './tasks.js';
import { FIXER_PAYS, MARKUP, PAYS, RESTOCK_MINUTES, VENDORS, trustFrom } from './vendors.js';

const KEY = 'greyline-save-1';
const STASH_W = 10;
const STASH_ROWS = 16;
export const WORN = ['gun', 'armor', 'helmet', 'pack'];

export const xpNeed = (level) => 500 + (level - 1) * 280;

/** Everything the player owns between raids, and every change they can make to it. */
export class Profile {
  constructor(saved, now = Date.now()) {
    Object.assign(this, {
      money: 25000, xp: 0, level: 1, rooms: {}, skills: {}, luck: { misses: 0, found: 0 }, trophies: [],
      stash: makeGrid({ w: STASH_W, h: STASH_ROWS }), kit: { gun: null, armor: null, helmet: null, pack: null, packGrid: makeGrid({ w: 0, h: 0 }), pouch: makeGrid(POUCH) },
      tasks: { done: [], progress: {} }, stock: { at: 0, left: {} }, market: makeMarket(), record: { raids: 0, survived: 0, kills: 0, streak: 0, best: 0, longest: 0 },
      income: { at: now }, settings: { stance: 'careful', plan: [], autoSell: true, autoRaid: false, sound: false },
    }, saved);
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

  #everything() {
    return [...this.stash.items, ...WORN.map((s) => this.kit[s]).filter(Boolean), ...this.kit.packGrid.items, ...this.kit.pouch.items, ...this.market.listings.map((l) => l.item), ...this.market.mine.map((l) => l.item)];
  }

  #firstKit() {
    this.kit.gun = makeItem('kr5', { sight: 'dot' });
    this.kit.armor = makeItem('vest2');
    this.#wearPack(makeItem('field'));
    const spare = [makeItem('longbow', { sight: 'scope8' }), makeItem('kestrel'), makeItem('vest2'), makeItem('cap2'), makeItem('sling'), makeItem('brake'), makeItem('fastmag'), makeItem('bolts'), makeItem('planks'), makeItem('pills')];
    for (const item of spare) autoPut(this.stash, item);
  }

  #growStash() {
    this.stash.h = STASH_ROWS + roomEffects(this.rooms).rows;
  }

  /** Hideout and skill effects together. */
  get effects() {
    const out = { pace: 1, searchSpeed: 1, damage: 1, haggle: 1, ...roomEffects(this.rooms) };
    for (const [id, skill] of Object.entries(SKILLS)) {
      for (const [key, value] of Object.entries(skill.effect(skillLevel(this.skills[id] ?? 0).level))) out[key] *= value;
    }
    return out;
  }

  /** Runs whatever happened while the game was closed. Returns flea market sales. */
  catchUp(now = Date.now()) {
    const hours = Math.min(12, Math.max(0, now - this.income.at) / 3600e3);
    const { income } = this.effects;
    if (income && hours * income >= 1) this.money += Math.floor(hours * income);
    if (!income || hours * income >= 1) this.income.at = now;
    if (now - this.stock.at > RESTOCK_MINUTES * 60e3) this.stock = { at: now, left: {} };
    const sold = moveMarket(this.market, now);
    for (const s of sold) {
      this.money += s.price;
      this.market.log.unshift({ id: s.item.id, price: s.price, buyer: s.buyer, at: now });
    }
    this.market.log.length = Math.min(this.market.log.length, 12);
    return sold;
  }

  // ---- Moving gear around ---------------------------------------------------

  find(uid) {
    for (const [where, grid] of [['stash', this.stash], ['pack', this.kit.packGrid], ['pouch', this.kit.pouch]]) {
      const item = grid.items.find((i) => i.uid === uid);
      if (item) return { item, where, grid };
    }
    for (const slot of WORN) if (this.kit[slot]?.uid === uid) return { item: this.kit[slot], where: slot, slot };
    return null;
  }

  #wearPack(pack) {
    this.kit.pack = pack;
    this.kit.packGrid = makeGrid(pack ? PACKS[pack.id] : { w: 0, h: 0 });
  }

  /** Puts something on, sending whatever it replaces to the stash. Returns an error or null. */
  equip(uid) {
    const found = this.find(uid);
    const slot = found && ITEMS[found.item.id].kind;
    if (!WORN.includes(slot) || found.slot) return 'That can’t be worn.';
    const at = { x: found.item.x, y: found.item.y, rot: found.item.rot };
    remove(found.grid, found.item);
    const error = this.kit[slot] ? this.unequip(slot) : null;
    if (error) {
      found.grid.items.push(Object.assign(found.item, at));
      return error;
    }
    if (slot === 'pack') this.#wearPack(found.item);
    else this.kit[slot] = found.item;
    return null;
  }

  unequip(slot) {
    const item = this.kit[slot];
    if (!item) return null;
    if (slot === 'pack' && this.kit.packGrid.items.length) {
      this.unload();
      if (this.kit.packGrid.items.length) return 'Empty the backpack first. The stash is full.';
    }
    if (!autoPut(this.stash, item)) return 'The stash is full.';
    if (slot === 'pack') this.#wearPack(null);
    else this.kit[slot] = null;
    return null;
  }

  /** Moves an item to another grid, into the first gap or a chosen square. */
  move(uid, where, x, y, rot) {
    const found = this.find(uid);
    const grid = { stash: this.stash, pack: this.kit.packGrid, pouch: this.kit.pouch }[where];
    if (!found || !grid) return 'That can’t go there.';
    if (found.slot === 'pack') return where === 'stash' ? this.unequip('pack') : 'A backpack can’t go inside itself.';
    const from = found.grid;
    const before = { x: found.item.x, y: found.item.y, rot: found.item.rot };
    if (from) remove(from, found.item);
    const done = x === undefined ? autoPut(grid, found.item) : this.#place(grid, found.item, x, y, rot);
    if (!done) {
      if (from) from.items.push(Object.assign(found.item, before));
      return x === undefined ? 'There is no room for that.' : 'It doesn’t fit there.';
    }
    if (found.slot) this.kit[found.slot] = null;
    return null;
  }

  #place(grid, item, x, y, rot) {
    const probe = { ...item, x, y, rot };
    const [w, h] = rot ? [...ITEMS[item.id].size].reverse() : ITEMS[item.id].size;
    const clash = x < 0 || y < 0 || x + w > grid.w || y + h > grid.h || grid.items.some((o) => {
      const [ow, oh] = o.rot ? [...ITEMS[o.id].size].reverse() : ITEMS[o.id].size;
      return probe.x < o.x + ow && o.x < probe.x + w && probe.y < o.y + oh && o.y < probe.y + h;
    });
    if (clash) return false;
    grid.items.push(Object.assign(item, { x, y, rot }));
    return true;
  }

  /** Fits an attachment to a gun, returning the old one to the stash. */
  attach(modUid, gunUid = this.kit.gun?.uid) {
    const mod = this.find(modUid);
    const gun = this.find(gunUid);
    const slot = mod && MODS[mod.item.id]?.slot;
    if (!slot) return 'That isn’t an attachment.';
    if (!gun?.item.mods) return 'Equip a gun first.';
    remove(mod.grid, mod.item);
    const old = gun.item.mods[slot];
    gun.item.mods[slot] = mod.item.id;
    if (old && !autoPut(this.stash, makeItem(old))) {
      gun.item.mods[slot] = old;
      autoPut(mod.grid, mod.item);
      return 'The stash is full.';
    }
    return null;
  }

  detach(gunUid, slot) {
    const gun = this.find(gunUid)?.item;
    if (!gun?.mods?.[slot]) return null;
    if (!autoPut(this.stash, makeItem(gun.mods[slot]))) return 'The stash is full.';
    delete gun.mods[slot];
    return null;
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

  /** How many more of an item the hideout and open jobs want than the player has. */
  wants(id) {
    const jobs = openTasks(this.tasks.done).reduce((n, t) => n + (t.goal.items?.[id] ?? 0), 0);
    return Math.max(0, wanted(id, this.rooms) + jobs - this.count(id));
  }

  count(id) {
    return this.stash.items.filter((i) => i.id === id).length;
  }

  #spend(needs) {
    for (const [id, n] of Object.entries(needs)) for (let i = 0; i < n; i++) remove(this.stash, this.stash.items.find((o) => o.id === id));
  }

  hasAll(needs) {
    return Object.entries(needs).every(([id, n]) => this.count(id) >= n);
  }

  upgrade(room) {
    const level = nextLevel(room, this.rooms);
    if (!level) return `${ROOMS[room].name} is finished.`;
    if (this.money < level.money) return 'You can’t afford that yet.';
    if (!this.hasAll(level.needs)) return 'You are missing materials.';
    this.money -= level.money;
    this.#spend(level.needs);
    this.rooms[room] = (this.rooms[room] ?? 0) + 1;
    this.#growStash();
    return null;
  }

  // ---- Vendors ------------------------------------------------------------------

  trust(vendor) {
    return Math.min(3, trustFrom(TASKS.filter((t) => t.vendor === vendor && this.tasks.done.includes(t.id)).length));
  }

  stockOf(vendor) {
    return VENDORS[vendor].stock.map(([id, trust, count, mods]) => {
      const item = { id, mods: mods ?? (ITEMS[id].kind === 'gun' ? {} : undefined), points: (ARMORS[id] ?? HELMETS[id])?.points };
      return { item, trust, locked: trust > this.trust(vendor), left: this.stock.left[`${vendor}.${id}`] ?? count, price: Math.round(valueOf(item) * MARKUP) };
    });
  }

  buy(vendor, id) {
    const offer = this.stockOf(vendor).find((o) => o.item.id === id);
    if (offer.locked) return `Needs trust level ${offer.trust}.`;
    if (offer.left <= 0) return 'Sold out until the next restock.';
    if (offer.price > this.money) return 'You can’t afford that.';
    if (!autoPut(this.stash, makeItem(id, offer.item.mods))) return 'The stash is full.';
    this.money -= offer.price;
    this.stock.left[`${vendor}.${id}`] = offer.left - 1;
    return null;
  }

  /** The best vendor offer for an item, as `{ vendor, price }`. */
  bestOffer(item) {
    const { kind } = ITEMS[item.id];
    const vendor = Object.keys(VENDORS).find((id) => id !== 'fixer' && VENDORS[id].buys.includes(kind)) ?? 'fixer';
    const rate = vendor === 'fixer' && !['valuable', 'trophy'].includes(kind) ? FIXER_PAYS : PAYS;
    return { vendor, price: Math.round(valueOf(item) * Math.min(0.9, rate * this.effects.haggle)) };
  }

  sell(uid) {
    const found = this.find(uid);
    if (!found) return 'That is gone.';
    if (found.slot === 'pack') this.unload();
    if (found.slot === 'pack' && this.kit.packGrid.items.length) return 'Empty the backpack first.';
    const { price } = this.bestOffer(found.item);
    if (found.slot === 'pack') this.#wearPack(null);
    else if (found.slot) this.kit[found.slot] = null;
    else remove(found.grid, found.item);
    this.money += price;
    this.skills.haggling = (this.skills.haggling ?? 0) + Math.min(12, 1 + price / 1500);
    return null;
  }

  /** Things from the stash that nothing needs: valuables and spare materials. */
  get junk() {
    const spare = {};
    return this.stash.items.filter((i) => {
      const { kind } = ITEMS[i.id];
      if (kind === 'valuable' || kind === 'material' || kind === 'medical') {
        const jobs = openTasks(this.tasks.done).reduce((n, t) => n + (t.goal.items?.[i.id] ?? 0), 0);
        // Keep a couple of materials back for later levels too.
        const keep = wanted(i.id, this.rooms) + jobs + (kind === 'valuable' ? 0 : 1);
        spare[i.id] = (spare[i.id] ?? 0) + 1;
        return spare[i.id] > keep;
      }
      return false;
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
    if (task.goal.type === 'bring') {
      const parts = Object.entries(task.goal.items).map(([id, n]) => [Math.min(n, this.count(id)), n]);
      const have = parts.reduce((s, [a]) => s + a, 0);
      const need = parts.reduce((s, [, b]) => s + b, 0);
      return { have, need, ready: have >= need };
    }
    const have = Math.min(task.goal.count, this.tasks.progress[task.id] ?? 0);
    return { have, need: task.goal.count, ready: have >= task.goal.count };
  }

  finishTask(id) {
    const task = TASKS.find((t) => t.id === id);
    if (this.tasks.done.includes(id) || !this.taskState(task).ready) return 'That job isn’t finished yet.';
    if (task.goal.items) this.#spend(task.goal.items);
    if (task.item && !autoPut(this.stash, makeItem(task.item, task.item === 'longbow' ? { sight: 'scope8' } : {}))) this.money += ITEMS[task.item].value;
    this.tasks.done.push(id);
    this.money += task.money;
    this.addXp(task.xp);
    return null;
  }

  addXp(amount) {
    this.xp += Math.round(amount);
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

  fleaFee = (price) => Math.round(price * FEE);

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
      if (this.kit[slot]) continue;
      const spare = this.stash.items.filter((i) => ITEMS[i.id].kind === slot).sort((a, b) => score(b) - score(a))[0];
      if (spare) {
        this.equip(spare.uid);
        continue;
      }
      const vendor = slot === 'gun' ? 'gunsmith' : 'quartermaster';
      const offers = this.stockOf(vendor).filter((o) => ITEMS[o.item.id].kind === slot && !o.locked && o.left > 0 && o.price < this.money * (slot === 'gun' ? 0.6 : 0.3));
      const best = offers.sort((a, b) => b.price - a.price)[0];
      if (best && !this.buy(vendor, best.item.id)) this.equip(this.stash.items[this.stash.items.length - 1].uid);
    }
    for (const slot of ['armor', 'helmet']) {
      const item = this.kit[slot];
      if (item && this.repairCost(item) > 0 && this.repairCost(item) < this.money * 0.25) this.repair(item.uid);
    }
  }

  /** Everything `new Raid()` needs. The kit is handed over, and comes back in `finishRaid`. */
  raidSetup(seed) {
    return { seed, kit: this.kit, stance: this.settings.stance, plan: this.settings.plan, luck: this.luck, effects: this.effects, wants: (id) => this.wants(id) };
  }

  /** Banks a finished raid. Returns what to show on the report. */
  finishRaid(result) {
    const { survived, stats, kit, pockets } = result;
    const kills = stats.killList.length;
    const pack = kit.packGrid.items;
    const brought = survived ? [...pack, ...pockets.items, ...kit.pouch.items] : [...kit.pouch.items];
    const report = { ...result, kills, items: brought, xp: 0, levels: 0, skills: {}, tasks: [], left: 0, sold: 0 };
    report.xp = Math.round((stats.killList.reduce((s, k) => s + { scav: 40, deserter: 65, guard: 95, rival: 130, boss: 500 }[k.kind], 0) + stats.searched * 18 + stats.places.length * 60 + (survived ? 300 : 0)) * (survived ? 1 : 0.6));
    report.levels = this.addXp(report.xp);
    for (const [id, gain] of Object.entries(skillGains(result))) {
      const before = skillLevel(this.skills[id] ?? 0).level;
      this.skills[id] = (this.skills[id] ?? 0) + gain;
      const after = skillLevel(this.skills[id]).level;
      if (after > before) report.skills[id] = after;
    }
    for (const task of openTasks(this.tasks.done)) {
      const gain = raidProgress(task, result);
      if (!gain) continue;
      this.tasks.progress[task.id] = (this.tasks.progress[task.id] ?? 0) + gain;
      report.tasks.push({ name: task.name, ...this.taskState(task) });
    }
    if (survived) {
      this.kit = kit;
    } else {
      this.kit = { gun: null, armor: null, helmet: null, pack: null, packGrid: makeGrid({ w: 0, h: 0 }), pouch: kit.pouch };
    }
    // Loot goes home, dearest first, and anything that won't fit is sold on the spot.
    for (const item of brought.sort((a, b) => valueOf(b) - valueOf(a))) {
      if (ITEMS[item.id].kind === 'trophy' && !this.trophies.includes(item.id)) this.trophies.push(item.id);
      remove(this.kit.packGrid, item);
      remove(this.kit.pouch, item);
      if (autoPut(this.stash, item)) continue;
      this.money += this.bestOffer(item).price;
      report.left += 1;
    }
    if (this.settings.autoSell) report.sold = this.sellJunk();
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
