import {
  AMMO, ARMORS, AUTO, BODY, BODY_SEARCH_TIME, BOSSES, ENEMIES, EXTRACT_TIME, EYES, GRENADE, HELMETS, MEDICAL, NIGHT, PLAYER, RESPONSE, ROUNDS, SPEED, TILE, TOUGHNESS, WEATHER,
} from './config.js';
import { GUN_SLOTS, SLOTS, attach, detach, equip, find, move, roundsOf, takeRounds, wearPack } from './carry.js';
import { autoPut, makeGrid, remove, sizeOf } from './grid.js';
import { CONTAINERS, ITEMS, extraItem, gunStats, makeItem, openContainer, randomMods, searchBody, valueOf } from './items.js';
import { GameMap, MAP_H, MAP_W, OPEN } from './map.js';
import { makeRng } from './rng.js';

const BULLET_SPEED = 1100;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const bearing = (a, b) => Math.atan2(b.y - a.y, b.x - a.x);
const wrap = (a) => Math.atan2(Math.sin(a), Math.cos(a));
const turn = (from, to, max) => from + Math.max(-max, Math.min(max, wrap(to - from)));

let valley;
/** The map is the same every time, so it is only built once. */
export const theValley = () => (valley ??= new GameMap());

/**
 * One raid, with no drawing or sound in it. Fill in `input`, call `step(dt)`
 * with a small fixed dt until `result` is set, and read `events` after each step.
 *
 * `kit` is `{ gun, second, armor, helmet, eyes, pack, packGrid, pockets, pouch }`,
 * where the worn parts may be null. Whatever is in it at the end is in `result`.
 */
export class Raid {
  constructor({ seed, kit = {}, plan = [], luck = { misses: 0, found: 0 }, effects = {}, scav = false, night = false, weather = 'rain', bosses, keys = [] }) {
    Object.assign(this, { night, weather: WEATHER[weather] });
    /** What the player is doing. `x` and `y` are the way to move, `aim` a point on the map. `pressed` counts down after a click. */
    this.input = { x: 0, y: 0, aim: { x: 0, y: 0 }, firing: false, pressed: 0, aiming: false, sprint: false, crouch: false, use: false };
    /** Keys left at home that the operator has with them. Used up in place, never lost. */
    this.keys = keys;
    /** On a scav run the valley's scavengers take the operator for one of their own. */
    this.scav = scav;
    this.rng = makeRng(seed);
    this.map = theValley();
    this.map.lockAll();
    this.unlocked = new Set();
    this.bosses = bosses ?? Object.keys(BOSSES).filter((id) => this.rng.chance(BOSSES[id].chance));
    this.luck = luck;
    this.effects = { thrift: 0, bleed: 1, blast: 1, reload: 1, healAmount: 1, healSpeed: 1, spread: 1, spotting: 1, pace: 1, searchSpeed: 1, damage: 1, ...effects };
    this.time = 0;
    this.events = [];
    this.bullets = [];
    this.grenades = [];
    this.enemies = [];
    this.bodies = [];
    this.opened = new Set();
    /** Things the player dropped. */
    this.piles = [];
    /** What was left in everything that has been opened. */
    this.contents = new Map();
    this.looting = null;
    this.near = null;
    this.kit = { gun: null, second: null, armor: null, helmet: null, eyes: null, pack: null, packGrid: makeGrid({ w: 0, h: 0 }), pockets: makeGrid({ w: 4, h: 1 }), pouch: makeGrid({ w: 2, h: 2 }), ...kit };
    this.stats = { killList: [], containers: 0, vaults: 0, searched: 0, places: [], shots: 0, hits: 0, longest: 0, spotted: 0, treated: 0, walked: 0, damage: 0 };
    this.result = null;

    const spawn = this.rng.pick(this.map.spawns);
    this.exits = this.rng.shuffle(this.map.exits.filter((e) => e.side !== spawn.side)).slice(0, 2);
    this.op = this.#makeFighter({ ...spawn, view: 215 }, this.kit.gun ?? makeItem('pm9'));
    Object.assign(this.op, {
      body: Object.fromEntries(Object.entries(BODY).map(([id, part]) => [id, part.hp])),
      bleeding: 0, action: null, actionFor: 0, actionTotal: 1,
      search: 0, searchTotal: 1, searching: null, extract: 0, sinceHurt: 99, slot: this.kit.gun || !this.kit.second ? 'gun' : 'second', swapFor: 0, bare: false, stamina: 1, winded: false, sprint: false, ads: false, pace: 0, heading: 0, step: 0,
    });
    this.op.angle = spawn.side === 'west' ? 0 : Math.PI;
    this.input.aim = { x: spawn.x + Math.cos(this.op.angle) * 100, y: spawn.y };
    this.#refreshGun();
    /** Places the player marked on the map. */
    this.markers = plan.map((id) => this.map.places.find((p) => p.id === id)).filter(Boolean).map((p) => ({ x: (p.x + p.w / 2) * TILE, y: (p.y + p.h / 2) * TILE, name: p.name }));
    this.#populate();
  }

  // ---- The player ----------------------------------------------------------

  /** One step of the player's operator, driven by `input`. */
  #play(dt) {
    const { op, input } = this;
    const aim = op.aim;
    this.#cool(op, dt);
    op.aim = aim;
    op.sinceHurt += dt;
    op.swapFor = Math.max(0, op.swapFor - dt);
    if (op.bleeding > 0) {
      op.bleeding -= dt * 0.012;
      this.#wound('chest', MEDICAL.bleedDamage * this.effects.bleed * Math.ceil(op.bleeding) * dt, true);
    }
    if (op.action && (op.actionFor -= dt) <= 0) this.#finishTreatment();
    if (op.reload > 0 && (op.reload -= dt) <= 0) this.#finishReload();
    this.#move(dt);
    this.#look();
    this.#shoot(dt);
    this.#handle(dt);
    const place = this.map.placeAt(op.x, op.y);
    if (place && !this.stats.places.includes(place.id)) {
      this.stats.places.push(place.id);
      this.#emit('place', { place });
    }
    input.pressed = Math.max(0, input.pressed - dt);
  }

  #move(dt) {
    const { op, input } = this;
    const len = Math.hypot(input.x, input.y);
    const moving = len > 0.1;
    op.crouch = input.crouch;
    op.ads = input.aiming && !op.action && op.reload <= 0 && op.swapFor <= 0 && op.search === 0;
    if (op.stamina <= 0) op.winded = true;
    if (op.stamina > 0.25) op.winded = false;
    op.sprint = moving && input.sprint && !op.crouch && !op.ads && !op.action && !op.winded && op.body.legs >= 30;
    op.stamina = Math.max(0, Math.min(1, op.stamina + (op.sprint ? -dt / PLAYER.stamina : dt / PLAYER.rest)));
    const pace = op.sprint ? 'run' : op.crouch ? 'sneak' : 'walk';
    const top = moving ? PLAYER[pace] * Math.min(1, len) * (op.ads ? PLAYER.aiming : 1) * (op.action ? PLAYER.treating : 1) : 0;
    op.pace += (top - op.pace) * Math.min(1, dt * 11);
    op.angle = turn(op.angle, bearing(op, input.aim), dt * (op.sprint ? 8 : 15));
    if (moving) op.heading = Math.atan2(input.y, input.x);
    if (op.pace < 2) {
      this.#stop(op);
      return;
    }
    const before = op.walk;
    this.#walk(op, { x: op.x + Math.cos(op.heading) * 60, y: op.y + Math.sin(op.heading) * 60 }, op.pace, dt);
    op.step += op.walk - before;
    if (op.step < (op.sprint ? 30 : 23)) return;
    op.step = 0;
    this.#noise(op, PLAYER.noise[pace] * (op.ads ? 0.6 : 1), true);
    this.#emit('step', { x: op.x, y: op.y, mine: true, pace });
  }

  /** Who the player can see: whoever is in front of them, in range and not behind something. */
  #look() {
    const { op, map } = this;
    for (const e of this.enemies) {
      const d = dist(op, e);
      const facing = Math.abs(wrap(bearing(op, e) - op.angle)) < 1.05;
      const reach = facing ? op.view * (e.crouch && map.hides(e.x, e.y) ? 0.55 : 1) : PLAYER.near * this.effects.spotting;
      const sees = d < reach && map.sees(op.x, op.y, e.x, e.y);
      e.lost = sees ? 0 : e.lost + 1;
      e.spotted = sees || (e.spotted && e.lost < 12);
      if (!sees || e.known) continue;
      e.known = true;
      if (e.calm) continue;
      this.stats.spotted += 1;
      if (BOSSES[e.kind]) this.#emit('spotted', { x: e.x, y: e.y, kind: e.kind });
    }
  }

  /** Half the angle that shots can land in right now. The crosshair shows the same thing. */
  get spread() {
    const { op } = this;
    const arms = op.body.arms < 25 ? 1.6 : 1;
    const still = op.crouch ? 0.8 : 1;
    const moving = Math.min(1, Math.hypot(op.vx, op.vy) / PLAYER.walk) * 0.035 * (1 - op.aim * 0.5);
    return op.stats.spread * arms * still * (1.7 - 1.3 * op.aim) + moving + op.bloom * (1.5 - op.aim * 0.6) + op.suppressed * 0.02;
  }

  #shoot(dt) {
    const { op, input } = this;
    const gun = op.stats;
    const arms = op.body.arms < 25 ? 1.6 : 1;
    op.aim = op.ads ? Math.min(1, op.aim + dt / (gun.aim * 0.6 * arms)) : Math.max(0, op.aim - dt * 5);
    const wants = AUTO.includes(op.gun.id) ? input.firing || input.pressed > 0 : input.pressed > 0;
    if (!wants || op.bare || op.sprint || op.action || op.swapFor > 0 || op.shotIn > 0) return;
    if (op.reload > 0) {
      if (op.gun.id !== 'breaker' || !op.gun.loaded?.n) return;
      op.reload = 0;
    }
    input.pressed = 0;
    if (!op.gun.loaded?.n) {
      this.#emit('dry', { x: op.x, y: op.y });
      op.shotIn = 0.3;
      if (!this.reload()) input.firing = false;
      return;
    }
    op.gun.loaded.n -= 1;
    op.mag = op.gun.loaded.n;
    op.search = 0;
    op.searching = null;
    const close = Math.min(Infinity, ...this.enemies.map((e) => dist(op, e)));
    this.#fire(op, { angle: op.angle, spread: this.spread, close, far: 1, headshot: 0.08 + 0.2 * op.aim });
    op.bloom = Math.min(0.16, op.bloom + gun.recoil * 1.5);
  }

  /** Searching, unlocking and leaving. */
  #handle(dt) {
    const { op, input } = this;
    const still = Math.hypot(op.vx, op.vy) < 12;
    this.near = this.#nearest();
    if (input.use) {
      input.use = false;
      if (this.looting) this.looting = null;
      else if (op.searching) op.searching = null;
      else if (this.near) this.#reachFor(this.near);
    }
    if (this.looting && dist(op, this.looting.spot) > PLAYER.reach + 12) this.looting = null;
    const exit = this.exits.find((e) => dist(e, op) < 24);
    if (exit) {
      op.exit = exit;
      if (op.extract === 0) this.#emit('extracting', { x: exit.x, y: exit.y });
      op.extract += dt;
      if (op.extract >= EXTRACT_TIME) return this.#finish(true);
    } else op.extract = 0;
    if (!op.searching) {
      op.search = 0;
      return;
    }
    if (!still && op.search > 0.15) {
      op.searching = null;
      return;
    }
    if (op.search === 0) this.#emit('search', { x: op.searching.x, y: op.searching.y });
    op.search += dt;
    if (op.search < op.searchTotal) return;
    const spot = op.searching;
    op.searching = null;
    op.search = 0;
    if (spot.type === 'door') this.#unlock(this.map.vaults.find((v) => v.front === spot));
    else this.#open(spot);
  }

  /** The closest thing the player could use, with a word for what using it does. */
  #nearest() {
    const { op, map } = this;
    let best = null;
    let gap = PLAYER.reach;
    const look = (spot, label, extra = {}) => {
      const d = dist(op, spot) + Math.abs(wrap(bearing(op, spot) - op.angle)) * 3;
      if (d >= gap) return;
      gap = d;
      best = { spot, label, ...extra };
    };
    for (const spot of map.containers) {
      if (Math.abs(spot.x - op.x) > 40 || Math.abs(spot.y - op.y) > 40) continue;
      const vault = map.vaultAt(spot.x, spot.y);
      if (vault && !this.unlocked.has(vault)) continue;
      const grid = this.contents.get(spot);
      const { name } = CONTAINERS[spot.type];
      look(spot, grid ? (grid.items.length ? `Open the ${name.toLowerCase()}` : `${name} (empty)`) : `Search the ${name.toLowerCase()}`);
    }
    for (const spot of [...this.bodies, ...this.piles]) {
      const grid = this.contents.get(spot);
      look(spot, spot.pile ? 'Look through your dropped things' : grid ? (grid.items.length ? 'Look through the body' : 'Body (empty)') : `Search the ${spot.type.name.toLowerCase()}`);
    }
    for (const vault of map.vaults) {
      if (this.unlocked.has(vault)) continue;
      const key = this.#keyFor(vault.place);
      look(vault.front, key ? 'Unlock the door' : `Locked. Needs the ${ITEMS[`key_${vault.id}`].name.toLowerCase()}`, { locked: !key });
    }
    return best;
  }

  #reachFor({ spot, locked }) {
    const { op } = this;
    if (locked) return void this.#emit('locked', { x: spot.x, y: spot.y });
    if (this.contents.has(spot)) {
      this.looting = { spot, grid: this.contents.get(spot), name: this.#nameOf(spot) };
      this.#emit('opened', { x: spot.x, y: spot.y });
      return;
    }
    op.searching = spot;
    op.search = 0;
    op.searchTotal = (spot.type === 'door' ? 2.8 : spot.kind ? BODY_SEARCH_TIME : CONTAINERS[spot.type].time * 0.7) * this.effects.searchSpeed;
  }

  #nameOf(spot) {
    return spot.pile ? 'On the ground' : spot.kind ? spot.type.name : CONTAINERS[spot.type].name;
  }

  /** What's inside is decided the first time it is opened, and stays there. */
  #open(spot) {
    const items = spot.kind ? searchBody(this.rng, spot) : openContainer(this.rng, spot.type, this.luck);
    if (!spot.kind && this.night && this.rng.chance(NIGHT.extraLoot)) items.push(extraItem(this.rng, spot.type));
    const grid = makeGrid({ w: 6, h: 12 });
    for (const item of items) autoPut(grid, item);
    grid.h = Math.max(4, ...grid.items.map((i) => i.y + sizeOf(i)[1] + 1));
    this.contents.set(spot, grid);
    this.stats.searched += 1;
    if (spot.kind) spot.searched = true;
    else {
      this.opened.add(spot);
      this.stats.containers += 1;
    }
    this.looting = { spot, grid, name: this.#nameOf(spot) };
    this.#emit('opened', { x: spot.x, y: spot.y, fresh: true });
    const trophy = items.find((i) => ITEMS[i.id].rarity === 'legendary');
    if (trophy) this.#emit('legendary', { x: spot.x, y: spot.y, item: trophy });
  }

  #unlock(vault) {
    const key = this.#keyFor(vault.place);
    key.uses -= 1;
    if (key.uses <= 0) for (const grid of Object.values(this.grids)) remove(grid, key);
    this.map.unlock(vault);
    this.unlocked.add(vault);
    this.stats.vaults += 1;
    this.#emit('unlock', { x: vault.front.x, y: vault.front.y, place: vault.place, left: key.uses });
  }

  // ---- Orders that happen once --------------------------------------------------

  /** Starts a reload with the chosen kind of round, or whatever there is. Returns false if there are none. */
  reload() {
    const { op } = this;
    if (op.bare || op.reload > 0 || op.action || op.swapFor > 0) return false;
    const type = this.nextRounds;
    const same = (op.gun.loaded?.type ?? type) === type;
    if (!type || (same && (op.gun.loaded?.n ?? 0) >= op.stats.mag)) return false;
    op.searching = null;
    op.reload = op.reloadTotal = this.#reloadTime;
    op.reloadType = type;
    this.#emit('reload', { x: op.x, y: op.y, gun: op.gun.id });
    return true;
  }

  /** Shotguns take one shell at a time, so they can fire part way through. Everything else swaps magazines. */
  get #reloadTime() {
    const { gun, stats } = this.op;
    return gun.id === 'breaker' ? stats.reload / 5 : stats.reload;
  }

  /** The kind of round the next reload will use, or null with none left. */
  get nextRounds() {
    const { gun } = this.op;
    const kinds = Object.keys(AMMO).filter((t) => this.spare(t) > 0);
    return kinds.includes(gun.wants) ? gun.wants : kinds.includes(gun.loaded?.type) ? gun.loaded.type : kinds[0] ?? null;
  }

  /** Loose rounds of one kind for the gun in hand, or of every kind. */
  spare(type) {
    return (type ? [type] : Object.keys(AMMO)).reduce((n, t) => n + roundsOf(this, `${ROUNDS[this.op.gun.id]}_${t}`), 0);
  }

  #finishReload() {
    const { op } = this;
    const { gun } = op;
    const type = op.reloadType;
    op.reload = 0;
    if (gun.loaded?.n && gun.loaded.type !== type) this.#unload(gun);
    const had = gun.loaded?.n ?? 0;
    gun.loaded = { type, n: had + takeRounds(this, `${ROUNDS[gun.id]}_${type}`, Math.min(gun.id === 'breaker' ? 1 : Infinity, Math.max(0, op.stats.mag - had))) };
    this.#refreshGun();
    if (gun.id === 'breaker') this.reload();
  }

  /** Puts what's in the magazine back in the bag. */
  #unload(gun) {
    const rounds = makeItem(`${ROUNDS[gun.id]}_${gun.loaded.type}`, undefined, gun.loaded.n);
    gun.loaded = { type: gun.loaded.type, n: 0 };
    if (!this.#stash(rounds)) this.spill(rounds);
  }

  /** Switches to the next kind of round being carried, and reloads with it. */
  cycleRounds() {
    const { gun } = this.op;
    const kinds = Object.keys(AMMO).filter((t) => this.spare(t) > 0 || gun.loaded?.type === t);
    if (kinds.length < 2) return false;
    gun.wants = kinds[(kinds.indexOf(gun.loaded?.type ?? kinds[0]) + 1) % kinds.length];
    return this.reload();
  }

  /** Takes the weapon from a slot in hand. */
  draw(slot) {
    const { op, kit } = this;
    if (!kit[slot] || op.slot === slot || op.action) return false;
    op.slot = slot;
    op.reload = 0;
    op.swapFor = PLAYER.swap;
    op.aim = 0;
    this.#refreshGun();
    this.#emit('swap', { x: op.x, y: op.y });
    return true;
  }

  /** Uses of a supply being carried. */
  supply(id) {
    return roundsOf(this, id);
  }

  /** What pressing the heal key would use: a bandage for bleeding, or else a medkit. */
  get remedy() {
    if (this.op.bleeding > 0 && this.supply('bandage')) return 'bandage';
    return this.health < 0.97 && this.supply('medkit') ? 'medkit' : null;
  }

  treat() {
    if (this.result || this.op.action) return false;
    if (!this.remedy) {
      if (this.op.bleeding > 0 || this.health < 0.97) this.#emit('without', { what: this.op.bleeding > 0 ? 'bandages' : 'medkits' });
      return false;
    }
    this.op.reload = 0;
    this.op.searching = null;
    this.#treat();
    return true;
  }

  throwGrenade() {
    const { op, input } = this;
    if (this.result || op.action) return false;
    if (!this.supply('grenade')) {
      this.#emit('without', { what: 'grenades' });
      return false;
    }
    const reach = Math.min(PLAYER.throw, dist(op, input.aim));
    const a = bearing(op, input.aim);
    // Bounces off the first wall in the way.
    let d = 0;
    while (d < reach && !this.map.blocksSight(Math.floor((op.x + Math.cos(a) * (d + 6)) / TILE), Math.floor((op.y + Math.sin(a) * (d + 6)) / TILE))) d += 4;
    takeRounds(this, 'grenade', 1);
    this.grenades.push({ x0: op.x, y0: op.y, x: op.x, y: op.y, tx: op.x + Math.cos(a) * d, ty: op.y + Math.sin(a) * d, t: 0, fuse: GRENADE.fuse });
    this.#emit('throw', { x: op.x, y: op.y });
    return true;
  }

  /** Walks away from the raid, which costs as much as dying in it. */
  giveUp() {
    this.killer = null;
    this.gaveUp = true;
    this.#finish(false);
  }

  // ---- What the player carries ------------------------------------------------

  /** Named grids for `carry.js`. `loot` is whatever is open. */
  get grids() {
    const { pack, packGrid, pouch, pockets } = this.kit;
    return { pockets, ...(pack && { pack: packGrid }), pouch, ...(this.looting && { loot: this.looting.grid }) };
  }

  #stash(item) {
    return autoPut(this.kit.packGrid, item) || autoPut(this.kit.pockets, item);
  }

  /** Leftovers go back in whatever is open, or on the ground. */
  spill(item) {
    if (this.looting && autoPut(this.looting.grid, item)) return true;
    const { op } = this;
    let pile = this.piles.find((p) => dist(p, op) < 20 && autoPut(this.contents.get(p), item));
    if (pile) return true;
    pile = { x: op.x, y: op.y, pile: true };
    this.piles.push(pile);
    this.contents.set(pile, makeGrid({ w: 6, h: 8 }));
    return autoPut(this.contents.get(pile), item);
  }

  /** Runs a change to the kit from `carry.js`, then brings the gun in hand up to date. */
  #change(run) {
    if (this.result) return 'Too late.';
    const { gun } = this.op;
    const error = run();
    if (!this.kit[this.op.slot]) this.op.slot = this.kit.gun || !this.kit.second ? 'gun' : 'second';
    if (this.op.gun !== this.kit[this.op.slot]) {
      this.op.reload = 0;
      this.op.swapFor = PLAYER.swap;
    }
    // A smaller magazine can't hold what the bigger one did.
    for (const slot of GUN_SLOTS) {
      const owned = this.kit[slot];
      const over = (owned?.loaded?.n ?? 0) - (owned ? gunStats(owned).mag : 0);
      if (over <= 0) continue;
      owned.loaded.n -= over;
      const rounds = makeItem(`${ROUNDS[owned.id]}_${owned.loaded.type}`, undefined, over);
      if (!this.#stash(rounds)) this.spill(rounds);
    }
    this.#refreshGun();
    if (!error) this.#emit('moved', { swapped: gun !== this.op.gun });
    return error;
  }

  move(uid, where, x, y, rot) {
    return this.#change(() => move(this, uid, where, x, y, rot));
  }

  equip(uid, slot) {
    return this.#change(() => equip(this, uid, slot));
  }

  attach(modUid, gunUid = this.op.gun.uid) {
    return this.#change(() => attach(this, modUid, gunUid));
  }

  detach(gunUid, slot) {
    return this.#change(() => detach(this, gunUid, slot, this.kit.pack ? 'pack' : 'pockets'));
  }

  /** Takes something that's open: worn if that slot is empty, or else packed. */
  take(uid) {
    return this.#change(() => {
      const item = this.looting?.grid.items.find((i) => i.uid === uid);
      if (!item) return 'That is gone.';
      const { kind } = ITEMS[item.id];
      const slot = kind === 'gun' ? GUN_SLOTS.find((s) => !this.kit[s]) : SLOTS.includes(kind) && !this.kit[kind] && kind;
      if (slot) return equip(this, uid, slot);
      const count = item.count;
      for (const where of ['pack', 'pockets', 'pouch']) if (this.grids[where] && !move(this, uid, where)) return null;
      return item.count < count ? null : 'There is no room for that.';
    });
  }

  takeAll() {
    const items = [...(this.looting?.grid.items ?? [])].sort((a, b) => valueOf(b) - valueOf(a));
    const left = items.filter((i) => this.take(i.uid)).length;
    return left ? `No room for ${left} of them.` : null;
  }

  drop(uid) {
    return this.#change(() => {
      const found = find(this, uid);
      if (!found || found.where === 'loot') return 'That is gone.';
      if (found.slot === 'pack' && this.kit.packGrid.items.length) return 'Empty the backpack first.';
      if (found.slot === 'pack') wearPack(this.kit, null);
      else if (found.slot) this.kit[found.slot] = null;
      else remove(found.grid, found.item);
      this.spill(found.item);
      return null;
    });
  }

  // ---- Reading the raid -------------------------------------------------

  get health() {
    const { body } = this.op;
    return Object.keys(BODY).reduce((s, id) => s + body[id], 0) / Object.values(BODY).reduce((s, p) => s + p.hp, 0);
  }

  get spotted() {
    return this.enemies.filter((e) => e.hp > 0 && e.spotted);
  }

  /** Everyone in sight who would shoot the operator. */
  get threats() {
    return this.spotted.filter((e) => !e.calm);
  }

  get status() {
    const { op } = this;
    if (op.action === 'heal') return 'Using a medkit';
    if (op.action === 'bandage') return 'Bandaging a wound';
    if (op.extract > 0) return 'Waiting for extraction';
    if (op.reload > 0) return 'Reloading';
    if (op.searching) return op.searching.type === 'door' ? 'Trying a key in the lock' : 'Searching';
    return this.map.placeAt(op.x, op.y)?.name ?? 'Open country';
  }

  // ---- Main loop --------------------------------------------------------

  step(dt) {
    if (this.result) return;
    this.time += dt;
    this.#play(dt);
    if (this.result) return;
    for (const e of this.enemies) if (e.hp > 0) this.#updateEnemy(e, dt);
    this.#updateBullets(dt);
    this.#updateGrenades(dt);
    this.enemies = this.enemies.filter((e) => e.hp > 0);
    if (this.time > PLAYER.limit) {
      this.killer = null;
      this.outOfTime = true;
      return this.#finish(false);
    }
    if (this.op.body.head <= 0 || this.op.body.chest <= 0) this.#finish(false);
  }

  #emit(type, data = {}) {
    this.events.push({ type, ...data });
  }

  #makeFighter({ x, y, view }, gun) {
    const stats = gunStats(gun);
    return {
      x, y, vx: 0, vy: 0, radius: 5, angle: 0, view, gun, stats, mag: stats.mag, reload: 0, shotIn: 0, aim: 0, bloom: 0,
      suppressed: 0, crouch: false, path: [], repath: 0, walk: 0, stuck: 0, tactic: null, cover: null, timer: 0, burst: 0, bursts: 0,
      reloadTotal: 1, contact: null, visible: false, misses: 0, lead: 0.7, step: 0, react: 0, flash: 0, noCover: 0,
    };
  }

  #refreshGun() {
    const { op } = this;
    op.gun = this.kit[op.slot] ?? op.gun;
    /** Nothing in hand to shoot with. */
    op.bare = !this.kit[op.slot];
    op.stats = gunStats(op.gun);
    op.stats.spread *= this.effects.spread;
    op.stats.reload *= this.effects.reload;
    op.view = op.stats.view * this.sight;
    op.mag = op.bare ? 0 : op.gun.loaded?.n ?? 0;
  }

  /** Share of a clear day's view that the operator has left. */
  get sight() {
    const eyes = EYES[this.kit.eyes?.id];
    return (this.night ? eyes?.night ?? NIGHT.view : 1) * (eyes?.seesThrough ? 1 : this.weather.view);
  }

  /** A key for this place, from home or picked up on the way. */
  #keyFor(place) {
    const id = `key_${place.id}`;
    return [...this.keys, ...this.kit.pouch.items, ...this.kit.packGrid.items, ...this.kit.pockets.items].find((k) => k.id === id && k.uses > 0);
  }

  #populate() {
    const { rng, map, op } = this;
    const crews = { 1: ['scav', 'scav'], 2: ['scav', 'scav', 'deserter'], 3: ['deserter', 'deserter', 'scav'], 4: ['guard', 'guard', 'guard', 'guard'] };
    for (const place of map.places) {
      for (const kind of crews[place.danger]) {
        this.#spawn(kind, () => ({ x: (place.x + rng.range(0, place.w)) * TILE, y: (place.y + rng.range(0, place.h)) * TILE }), place);
      }
    }
    for (const id of this.bosses) {
      const home = map.places.find((p) => p.id === BOSSES[id].home);
      const somewhere = () => ({ x: (home.x + rng.range(0, home.w)) * TILE, y: (home.y + rng.range(0, home.h)) * TILE });
      this.#spawn(id, somewhere, home);
      // Bodyguards take the place of the people who are usually there.
      for (let i = 0; i < BOSSES[id].crew; i++) {
        const regular = this.enemies.findIndex((e) => e.place === home && !BOSSES[e.kind] && e.kind !== 'crew');
        if (regular >= 0) this.enemies.splice(regular, 1);
        this.#spawn('crew', somewhere, home);
      }
    }
    const anywhere = () => ({ x: rng.range(8, MAP_W - 8) * TILE, y: rng.range(8, MAP_H - 8) * TILE });
    for (let i = 0; i < 6; i++) this.#spawn(i < 4 ? 'scav' : 'deserter', anywhere, null);
    for (let i = rng.chance(0.4) ? 2 : 1; i > 0; i--) this.#spawn('rival', anywhere, null);
    this.enemies = this.enemies.filter((e) => dist(e, op) > 560);
  }

  #spawn(kind, where, place) {
    const { rng, map } = this;
    const type = ENEMIES[kind];
    for (let tries = 0; tries < 60; tries++) {
      const at = where();
      if (!map.fits(at.x, at.y, 6) || map.vaultAt(at.x, at.y)) continue;
      const id = rng.pick(type.guns);
      const gun = makeItem(id, id === 'longbow' ? { sight: 'scope8' } : randomMods(rng, kind === 'scav' ? 0.08 : 0.35));
      const e = this.#makeFighter({ ...at, view: Math.max(type.view, id === 'longbow' ? 380 : 0) * (this.night ? NIGHT.enemyView : 1) * this.weather.view }, gun);
      Object.assign(e, { kind, type, place, hp: type.hp, maxHp: type.hp, shake: type.shake, angle: rng.range(0, 6.28), seen: 0, spotted: false, lost: 0, notice: 0, wander: rng.range(0, 4), calm: this.scav && kind === 'scav' });
      this.enemies.push(e);
      return;
    }
  }

  // ---- Seeing and hearing -------------------------------------------------

  /** Fills `meter` toward 1 while `who` could be making out `target`. */
  #watch(who, target, meter, dt, sharp = 1) {
    const d = dist(who, target);
    if (d > who.view || !this.map.sees(who.x, who.y, target.x, target.y)) return { sees: false, meter: Math.max(0, meter - dt * 0.5) };
    const off = Math.abs(wrap(bearing(who, target) - who.angle));
    if (off > 1.25 && d > 70) return { sees: false, meter: Math.max(0, meter - dt * 0.3) };
    let time = 0.2 + (d / who.view) ** 2 * 1.5;
    if (this.map.hides(target.x, target.y) && d > 45) time *= 2.4;
    if (Math.hypot(target.vx, target.vy) > 30) time *= 0.65;
    if (target.crouch) time *= 1.6;
    if (target.shotIn > 0) time *= 0.3;
    if (target === this.op && this.night && EYES[this.kit.eyes?.id]?.bright) time *= 0.7;
    if (off > 0.6) time *= 1.5;
    return { sees: true, meter: Math.min(1, meter + (dt * sharp) / time) };
  }

  /** Rounds landing close tell someone roughly where the shooter is, even if they can't see them. */
  #realise(who, b) {
    if (who.calm) return;
    if (who.contact) return;
    const error = dist(who, b.owner) * 0.12;
    who.contact = { x: b.x0 + this.rng.range(-error, error), y: b.y0 + this.rng.range(-error, error), age: 0, foe: b.owner };
    who.react = 0.15;
    who.tactic = null;
    who.search = 0;
  }

  #noise(at, loud, byOperator) {
    const radius = loud * this.weather.hear;
    if (!byOperator) {
      if (dist(at, this.op) < 700) this.#emit('heard', { x: at.x, y: at.y });
      return;
    }
    this.#rally(this.enemies.filter((e) => dist(e, at) <= radius), (e) => {
      const error = dist(e, at) * 0.18;
      return { x: at.x + this.rng.range(-error, error), y: at.y + this.rng.range(-error, error) };
    });
  }

  /** How many people are fighting the player or on their way over. */
  get #pressure() {
    return this.enemies.filter((e) => (e.contact || e.heard) && dist(e, this.op) < RESPONSE.reach).length;
  }

  /** Sends the nearest few to look into something. The rest turn to face it and stay put. */
  #rally(who, where) {
    let room = RESPONSE.most - this.#pressure;
    for (const e of who.sort((a, b) => dist(a, this.op) - dist(b, this.op))) {
      if (e.contact || e.calm) continue;
      if (e.heard || room > 0) {
        if (!e.heard) room -= 1;
        e.heard = where(e);
        e.path = [];
      } else {
        e.guarding = { ...where(e), left: 12 };
        e.path = [];
      }
    }
  }

  // ---- Wounds and treatment -------------------------------------------------

  #treat() {
    const { op } = this;
    op.action = this.remedy === 'bandage' ? 'bandage' : 'heal';
    op.actionTotal = (op.action === 'bandage' ? MEDICAL.bandageTime : MEDICAL.healTime) * this.effects.healSpeed;
    op.actionFor = op.actionTotal;
    this.#emit('heal', { x: op.x, y: op.y });
  }

  #finishTreatment() {
    const { op, effects } = this;
    const used = op.action === 'bandage' ? 'bandage' : 'medkit';
    const spared = effects.thrift > 0 && this.rng.chance(effects.thrift);
    // It only counts once it's done, and whatever was being used may have been dropped since.
    if (!(spared ? this.supply(used) : takeRounds(this, used, 1))) {
      op.action = null;
      return;
    }
    if (op.action === 'bandage') {
      op.bleeding = 0;
    } else {
      let left = MEDICAL.healAmount * this.effects.healAmount;
      const parts = Object.keys(BODY).sort((a, b) => op.body[a] / BODY[a].hp - op.body[b] / BODY[b].hp);
      parts.sort((a, b) => (b === 'chest' || b === 'head') - (a === 'chest' || a === 'head'));
      for (const id of parts) {
        const dose = Math.min(left, BODY[id].hp - op.body[id]);
        op.body[id] += dose;
        left -= dose;
      }
      if (op.bleeding < 1) op.bleeding = 0;
    }
    op.action = null;
    this.stats.treated += 1;
    this.#emit('healed', { x: op.x, y: op.y });
  }

  #wound(part, amount, quiet = false) {
    const { body } = this.op;
    const over = amount - body[part];
    body[part] = Math.max(0, body[part] - amount);
    // Damage to a limb that is already ruined goes to the chest.
    if (over > 0 && part !== 'head' && part !== 'chest') body.chest = Math.max(0, body.chest - over * 0.5);
    this.stats.damage += amount;
    if (!quiet) this.op.sinceHurt = 0;
  }

  /** Works out whether a round gets through, and wears the armor down. */
  #throughArmor(gear, table, pen, damage) {
    if (!gear || gear.points <= 0) return damage;
    const { class: grade, points } = table[gear.id];
    const worn = 0.5 + 0.5 * (gear.points / points);
    const chance = pen >= grade ? 0.88 : Math.max(0.06, 0.6 - 0.27 * (grade - pen) * worn);
    const through = this.rng.chance(chance);
    gear.points = Math.max(0, gear.points - damage * (through ? 0.12 : 0.22));
    return through ? damage * 0.85 : damage * 0.14;
  }

  #hitOperator(b) {
    const { op, rng, kit } = this;
    const part = rng.weighted(Object.entries(BODY).map(([id, p]) => ({ id, weight: op.crouch && id === 'legs' ? 4 : p.weight }))).id;
    const full = b.damage * TOUGHNESS * this.effects.damage;
    let damage = full;
    let stopped = false;
    if (part === 'head') damage = this.#throughArmor(kit.helmet, HELMETS, b.pen, damage);
    if (part === 'chest' || part === 'stomach') damage = this.#throughArmor(kit.armor, ARMORS, b.pen, damage);
    if (damage < full * 0.5) stopped = true;
    this.#wound(part, damage);
    if (!stopped && rng.chance(MEDICAL.bleedChance)) op.bleeding = Math.min(3, op.bleeding + 1);
    op.suppressed = Math.min(1, op.suppressed + 0.45);
    op.flash = 0.12;
    op.action = null;
    this.killer = b.owner;
    this.#emit('hurt', { x: op.x, y: op.y, angle: b.angle, part, stopped, amount: damage });
  }

  // ---- Enemies --------------------------------------------------------------

  #updateEnemy(e, dt) {
    const { op, rng, map } = this;
    this.#cool(e, dt);
    if (e.type.mends && e.flash <= 0 && (!e.contact || e.tactic === 'hide')) e.hp = Math.min(e.maxHp, e.hp + e.type.mends * dt);
    const d = dist(e, op);
    if (d > 760 && !e.contact && !e.heard) return;
    const { sees, meter } = e.calm ? { sees: false, meter: 0 } : this.#watch(e, op, e.notice, dt);
    e.notice = meter;
    e.visible = sees && meter >= 1;
    if (e.visible) {
      if (!e.contact) {
        e.react = e.type.react * rng.range(0.7, 1.3);
        e.tactic = null;
        this.#emit('alerted', { x: e.x, y: e.y });
        this.#rally(this.enemies.filter((o) => o !== e && dist(o, e) < 280), () => ({ x: op.x, y: op.y }));
      }
      e.contact = { x: op.x, y: op.y, age: 0, foe: op };
      e.heard = null;
    } else if (e.contact) {
      e.contact.age += dt;
    }
    e.target = e.visible ? op : null;
    if (e.contact) {
      if (this.#fight(e, dt)) return;
      e.contact = null;
      e.tactic = null;
      e.crouch = false;
    }
    if (e.reload <= 0 && e.mag < e.stats.mag * 0.6) this.#reload(e);
    if (e.heard) {
      if (!e.path.length) e.path = map.path(e.x, e.y, e.heard.x, e.heard.y) ?? [];
      if (!e.path.length || this.#follow(e, SPEED.walk * 1.1, dt)) {
        e.heard = null;
        e.wander = 4;
      }
      return;
    }
    if (e.guarding) {
      this.#stop(e);
      e.angle = turn(e.angle, bearing(e, e.guarding), dt * 4);
      if ((e.guarding.left -= dt) <= 0) e.guarding = null;
      return;
    }
    e.wander -= dt;
    if (e.path.length) return void this.#follow(e, SPEED.sneak, dt);
    this.#stop(e);
    e.angle += Math.sin(this.time * 0.8 + e.maxHp + e.x) * dt * 0.8;
    if (e.wander > 0) return;
    e.wander = rng.range(4, 11);
    // Some of the drifting ones head for whatever is going on near the player.
    const p = e.place ?? (this.time > RESPONSE.calm && !this.#pressure && rng.chance(0.4) ? map.placeAt(op.x, op.y) : null) ?? rng.pick(map.places);
    const x = (p.x + rng.range(0, p.w)) * TILE;
    const y = (p.y + rng.range(0, p.h)) * TILE;
    if (map.fits(x, y, 6) && !map.vaultAt(x, y)) e.path = map.path(e.x, e.y, x, y) ?? [];
  }

  #hitEnemy(e, b) {
    const { rng } = this;
    const head = rng.chance(b.headshot ?? 0.13);
    const gear = { id: 'x', points: 30 };
    let damage = b.damage * (head ? 2.8 : 1);
    if (!head && e.type.armor) damage = this.#throughArmor(gear, { x: { class: e.type.armor, points: 60 } }, b.pen, damage);
    e.hp -= damage;
    // Shooting one of them turns everybody nearby.
    if (e.calm) for (const o of this.enemies) if (dist(o, e) < 260) o.calm = false;
    e.flash = 0.1;
    e.suppressed = Math.min(1, e.suppressed + 0.5);
    e.notice = Math.max(e.notice, 0.75);
    if (b.owner) this.#realise(e, b);
    else if (!e.contact) e.heard = { x: b.x0, y: b.y0 };
    if (b.friendly) this.stats.hits += 1;
    this.#emit('hit', { x: e.x, y: e.y, angle: b.angle, head, stopped: damage < b.damage * 0.4 });
    if (e.hp > 0) return;
    const range = Math.round(dist(e, this.op) / TILE);
    this.stats.longest = Math.max(this.stats.longest, range);
    this.stats.killList.push({ kind: e.kind, range, gun: this.op.gun.id });
    this.bodies.push({ x: e.x, y: e.y, kind: e.kind, type: e.type, gun: e.gun, angle: b.angle, searched: false });
    this.#emit('kill', { x: e.x, y: e.y, kind: e.kind, name: e.type.name, range, head });
  }

  // ---- Fighting, shared by both sides ------------------------------------------

  /** Runs one side of a gunfight. Returns false once there is nobody left to fight. */
  #fight(f, dt) {
    const { rng, map } = this;
    const { contact } = f;
    if (contact.age > 18) return false;
    f.react -= dt;
    f.timer -= dt;
    f.noCover -= dt;
    if (f.react > 0) {
      this.#stop(f);
      f.angle = turn(f.angle, bearing(f, contact), dt * 6);
      return true;
    }
    const near = dist(f, contact);
    if (!f.tactic) {
      // Shoots first, and looks for cover once a couple of bursts have gone out.
      if (f.visible) this.#take(f, 'stand');
      else this.#seekCover(f);
    }

    if (f.tactic === 'stand') {
      this.#stop(f);
      f.crouch = false;
      if (!f.visible) {
        // Keeps shooting at where they just were.
        if (contact.age < 1.1) this.#aimAndFire(f, { x: contact.x, y: contact.y, vx: 0, vy: 0 }, dt);
        else this.#seekCover(f);
        return true;
      }
      this.#aimAndFire(f, f.target, dt);
      const pressed = f.suppressed > 0.5;
      if ((f.bursts >= 2 || pressed || f.reload > 0) && near > 45 && f.noCover <= 0) this.#seekCover(f);
      return true;
    }

    if (f.tactic === 'toCover') {
      f.crouch = false;
      if (f.visible) this.#aimAndFire(f, f.target, dt, 0.06);
      if (this.#follow(f, SPEED.run * 0.95, dt) || f.timer <= 0) this.#duck(f);
      return true;
    }

    if (f.tactic === 'hide') {
      f.crouch = true;
      this.#stop(f);
      f.angle = turn(f.angle, bearing(f, contact), dt * 5);
      if (f.visible && !map.behindLowCover(f, contact)) {
        // Flanked: this spot is no good any more.
        this.#take(f, 'stand');
        f.noCover = 1.5;
        return true;
      }
      if (f.mag < f.stats.mag * 0.4 && f.reload <= 0) this.#reload(f);
      if (f.reload > 0 || f.timer > 0) return true;
      f.bursts = 0;
      this.#take(f, 'peek', 2.4);
      return true;
    }

    if (f.tactic === 'peek') {
      f.crouch = false;
      const spot = f.cover?.peek;
      if (spot && dist(f, spot) > 3) {
        this.#walk(f, spot, SPEED.walk * 0.8, dt);
        f.angle = turn(f.angle, bearing(f, contact), dt * 7);
      } else {
        this.#stop(f);
      }
      if (f.visible) {
        f.misses = 0;
        this.#aimAndFire(f, f.target, dt);
        if (f.bursts >= 1 || f.suppressed > 0.75 || f.reload > 0) this.#duck(f);
        else f.timer = Math.max(f.timer, 0.8);
      } else {
        f.angle = turn(f.angle, bearing(f, contact) + Math.sin(this.time * 3) * 0.25, dt * 6);
        if (f.timer <= 0) {
          f.misses += 1;
          if (f.misses >= 2) {
            f.misses = 0;
            f.path = map.path(f.x, f.y, contact.x, contact.y) ?? [];
            this.#take(f, rng.chance(f.type.rush ?? 0.55) ? 'push' : 'hide', rng.range(3, 7));
          } else {
            this.#duck(f);
          }
        }
      }
      return true;
    }

    // Pushing: creep up on where they were last seen.
    f.crouch = false;
    if (f.visible) {
      f.tactic = null;
      return true;
    }
    return !this.#follow(f, SPEED.walk, dt);
  }

  #take(f, tactic, time = 0) {
    f.tactic = tactic;
    f.timer = time;
    if (tactic === 'stand') f.bursts = 0;
  }

  #duck(f) {
    this.#take(f, 'hide', this.rng.range(0.4, 1.1) + f.suppressed * 0.6);
    if (f.cover && dist(f, f.cover.hide) > 6) {
      f.path = [f.cover.hide];
      this.#take(f, 'toCover', 1.2);
      f.cover.back = true;
    }
  }

  #seekCover(f) {
    const cover = this.#findCover(f, f.contact);
    f.noCover = 2.5;
    if (!cover) {
      f.bursts = 0;
      this.#take(f, f.visible ? 'stand' : 'peek', 1.5);
      f.cover = null;
      return;
    }
    f.cover = cover;
    f.path = this.map.walkable(f, cover.hide) ? [cover.hide] : (this.map.path(f.x, f.y, cover.hide.x, cover.hide.y, { direct: true }) ?? []);
    this.#take(f, 'toCover', 3.2);
  }

  /** Looks for somewhere hidden from the threat with a spot beside it to lean out from. */
  #findCover(f, threat) {
    const { map } = this;
    const cx = Math.floor(f.x / TILE);
    const cy = Math.floor(f.y / TILE);
    const region = map.region[cy * MAP_W + cx];
    const centre = (x, y) => ({ x: (x + 0.5) * TILE, y: (y + 0.5) * TILE });
    const ideal = Math.min(f.stats.range * 0.75, 260);
    const options = [];
    for (let y = cy - 6; y <= cy + 6; y++) {
      for (let x = cx - 6; x <= cx + 6; x++) {
        if (map.at(x, y) !== OPEN || map.region[y * MAP_W + x] !== region) continue;
        const at = centre(x, y);
        const gap = dist(at, threat);
        if (gap < 38) continue;
        options.push({ x, y, at, score: dist(f, at) + Math.abs(gap - ideal) * 0.22 });
      }
    }
    options.sort((a, b) => a.score - b.score);
    for (const o of options.slice(0, 90)) {
      if (map.sees(threat.x, threat.y, o.at.x, o.at.y)) {
        if (map.behindLowCover(o.at, threat)) return { hide: o.at, peek: o.at, low: true };
        continue;
      }
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        if (map.at(o.x + dx, o.y + dy) !== OPEN) continue;
        const peek = centre(o.x + dx, o.y + dy);
        if (map.sees(threat.x, threat.y, peek.x, peek.y)) return { hide: o.at, peek, low: false };
      }
    }
    return null;
  }

  /** `loose` is extra spread, for shooting on the run. */
  #aimAndFire(f, target, dt, loose = 0) {
    const { rng } = this;
    const gun = f.stats;
    const d = dist(f, target);
    // Shooters lead someone on the move, some better than others.
    const ahead = (d / BULLET_SPEED) * f.lead;
    const at = { x: target.x + target.vx * ahead, y: target.y + target.vy * ahead };
    f.angle = turn(f.angle, bearing(f, at), dt * 7);
    if (f.reload > 0) return;
    if (f.mag <= 0) return this.#reload(f);
    f.aim = Math.min(1, f.aim + (dt * (1 - f.suppressed * 0.6)) / (gun.aim * 0.9));
    if (Math.abs(wrap(bearing(f, at) - f.angle)) > 0.12 || f.shotIn > 0) return;
    if (f.burst <= 0) {
      if (f.aim < (d > gun.range * 0.5 ? 0.75 : 0.45)) return;
      f.burst = d < gun.range * 0.35 ? gun.burst * 2 : d > gun.range ? 1 : gun.burst;
      f.lead = rng.range(0.3, 1.2);
    }
    f.burst -= 1;
    f.mag -= 1;
    this.#fire(f, { angle: f.angle, spread: gun.spread * f.shake * (2.9 - 1.9 * f.aim) + f.bloom + f.suppressed * 0.035 + loose, close: d, far: d > gun.range * 1.4 ? 0.8 : 1 });
    f.bloom = Math.min(0.12, f.bloom + gun.recoil);
    if (f.burst <= 0) {
      f.bursts += 1;
      f.aim *= 0.45;
      f.shotIn += rng.range(0.25, 0.6);
    }
  }

  /** Sends one trigger pull's worth of rounds down range. `close` is how near the nearest target is. */
  #fire(f, { angle, spread, close, far, headshot }) {
    const { rng } = this;
    const mine = f === this.op;
    const gun = f.stats;
    f.shotIn = 1 / gun.rate;
    // Shorter when they are nose to nose, or rounds would start out behind the target.
    const tip = Math.min(10, Math.max(0, close - 6));
    for (let i = 0; i < gun.pellets; i++) {
      const a = angle + (rng.next() + rng.next() - 1) * spread;
      this.bullets.push({
        x: f.x + Math.cos(a) * tip, y: f.y + Math.sin(a) * tip, x0: f.x, y0: f.y, angle: a, owner: f, friendly: mine,
        damage: gun.damage * far, pen: gun.pen, left: Math.max(gun.range * 2.2, f.view), near: false, headshot,
      });
    }
    if (mine) this.stats.shots += 1;
    this.#emit('shot', { x: f.x, y: f.y, angle, gun: f.gun.id, quiet: gun.noise < 200, friendly: mine });
    this.#noise(f, gun.noise, mine);
  }

  #reload(f) {
    f.reload = f.stats.reload;
    f.burst = 0;
    f.aim = 0;
    this.#emit('reload', { x: f.x, y: f.y, gun: f.gun.id, theirs: true });
  }

  #cool(f, dt) {
    f.shotIn -= dt;
    f.flash = Math.max(0, f.flash - dt);
    f.bloom = Math.max(0, f.bloom - dt * 0.09);
    f.suppressed = Math.max(0, f.suppressed - dt * 0.35);
    if (Math.hypot(f.vx, f.vy) > 30) f.aim = Math.max(0, f.aim - dt * 1.5);
    if (f !== this.op && f.reload > 0 && (f.reload -= dt) <= 0) f.mag = f.stats.mag;
  }

  // ---- Movement -------------------------------------------------------------------

  #stop(who) {
    who.vx = 0;
    who.vy = 0;
  }

  #walk(who, to, speed, dt) {
    if (who === this.op) {
      if (who.body.legs < 30) speed *= 0.62;
      speed *= this.effects.pace;
      if (this.kit.armor) speed *= ARMORS[this.kit.armor.id].slow;
    }
    const a = bearing(who, to);
    const step = Math.min(speed * dt, dist(who, to));
    const nx = who.x + Math.cos(a) * step;
    const ny = who.y + Math.sin(a) * step;
    let moved = 0;
    if (this.map.fits(nx, who.y, who.radius)) {
      moved += Math.abs(nx - who.x);
      who.x = nx;
    }
    if (this.map.fits(who.x, ny, who.radius)) {
      moved += Math.abs(ny - who.y);
      who.y = ny;
    }
    if (who !== this.op && (who.step += moved) > 24) {
      who.step = 0;
      if (dist(who, this.op) < 210) this.#emit('step', { x: who.x, y: who.y, pace: speed > 50 ? 'run' : speed > 30 ? 'walk' : 'sneak' });
    }
    who.vx = Math.cos(a) * speed;
    who.vy = Math.sin(a) * speed;
    who.walk += moved;
    if (who === this.op) this.stats.walked += moved;
    who.stuck = moved < step * 0.25 ? who.stuck + dt : 0;
    return a;
  }

  /** Walks along `who.path`. Returns true once there is nothing left to walk. */
  #follow(who, speed, dt) {
    while (who.path.length && dist(who, who.path[0]) < 3.5) who.path.shift();
    if (!who.path.length) {
      this.#stop(who);
      return true;
    }
    const a = this.#walk(who, who.path[0], speed, dt);
    const look = who.contact && who.tactic !== 'toCover' ? bearing(who, who.contact) : a + Math.sin(this.time * 1.3 + who.view) * 0.35;
    who.angle = turn(who.angle, look, dt * 4.5);
    if (who.stuck > 0.5) {
      // Wedged on a corner: step to the middle of the tile and plan again.
      who.stuck = 0;
      const at = this.map.nearestOpen(Math.floor(who.x / TILE), Math.floor(who.y / TILE));
      const goal = who.path[who.path.length - 1];
      who.x = ((at % MAP_W) + 0.5) * TILE;
      who.y = (Math.floor(at / MAP_W) + 0.5) * TILE;
      who.path = this.map.path(who.x, who.y, goal.x, goal.y) ?? [];
    }
    return false;
  }

  // ---- Bullets and grenades -----------------------------------------------------------

  #updateBullets(dt) {
    const { op, map, rng } = this;
    for (const b of this.bullets) {
      let go = Math.min(BULLET_SPEED * dt, b.left);
      b.left -= go;
      while (go > 0 && !b.done) {
        const step = Math.min(go, 5);
        go -= step;
        b.x += Math.cos(b.angle) * step;
        b.y += Math.sin(b.angle) * step;
        if (map.blocksSight(Math.floor(b.x / TILE), Math.floor(b.y / TILE))) {
          b.done = true;
          this.#emit('spark', { x: b.x, y: b.y, angle: b.angle });
          break;
        }
        for (const t of b.friendly ? this.enemies : [op]) {
          if (t.hp <= 0) continue;
          const d = dist(t, b);
          if (d < 24 && !b.near) {
            b.near = true;
            if (t === op) this.#emit('whizz', { x: b.x, y: b.y });
            t.suppressed = Math.min(1, t.suppressed + 0.16);
            if (t !== op) this.#realise(t, b);
          }
          if (d > 6.5) continue;
          b.done = true;
          const shield = map.behindLowCover(t, { x: b.x0, y: b.y0 }) ? (t === op ? (op.crouch && op.shotIn <= -0.4 ? 0.9 : 0.4) : t.crouch ? 0.6 : 0.25) : 0;
          if (rng.chance(shield)) this.#emit('spark', { x: b.x, y: b.y, angle: b.angle });
          else if (t === op) this.#hitOperator(b);
          else this.#hitEnemy(t, b);
          break;
        }
      }
      if (b.left <= 0) b.done = true;
    }
    this.bullets = this.bullets.filter((b) => !b.done);
  }

  #updateGrenades(dt) {
    for (const g of this.grenades) {
      g.t += dt;
      const k = Math.min(1, g.t / g.fuse);
      g.x = g.x0 + (g.tx - g.x0) * k;
      g.y = g.y0 + (g.ty - g.y0) * k;
      if (g.t < g.fuse) continue;
      const radius = GRENADE.radius * this.effects.blast;
      const damage = GRENADE.damage * this.effects.blast;
      this.#emit('boom', { x: g.x, y: g.y, radius });
      this.#noise(g, 520, true);
      for (const e of this.enemies) {
        const d = dist(e, g);
        if (d < radius && this.map.sees(g.x, g.y, e.x, e.y)) this.#hitEnemy(e, { damage: damage * (1 - (d / radius) * 0.6), pen: 4, angle: bearing(g, e), x0: g.x, y0: g.y, friendly: true });
      }
      const d = dist(this.op, g);
      if (d < radius && this.map.sees(g.x, g.y, this.op.x, this.op.y)) {
        const hurt = GRENADE.damage * TOUGHNESS * (1 - d / radius);
        for (const part of ['chest', 'stomach', 'legs']) this.#wound(part, hurt * 0.6);
        this.killer = null;
        this.op.flash = 0.2;
        this.#emit('hurt', { x: this.op.x, y: this.op.y, part: 'legs', stopped: false, amount: hurt });
      }
    }
    this.grenades = this.grenades.filter((g) => g.t < g.fuse);
  }

  #finish(survived) {
    const { kit, op } = this;
    const carried = [...kit.packGrid.items, ...kit.pockets.items];
    const worth = (items) => items.reduce((s, i) => s + valueOf(i), 0);
    this.result = {
      survived, night: this.night, time: this.time, stats: this.stats, kit,
      lootValue: worth(survived ? [...carried, ...kit.pouch.items] : kit.pouch.items),
      lostValue: survived ? 0 : worth([...carried, ...SLOTS.map((s) => kit[s]).filter(Boolean)]),
      killer: survived ? null : { name: this.killer?.type?.name ?? null, gun: this.killer?.gun?.id ?? null, how: this.outOfTime ? 'time' : this.gaveUp ? 'quit' : 'blood' },
      exit: survived ? op.exit.name : null,
    };
    this.#emit(survived ? 'extracted' : 'died', { x: op.x, y: op.y });
  }
}
