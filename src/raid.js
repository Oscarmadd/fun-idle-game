import {
  ARMORS, BODY, BODY_SEARCH_TIME, BOSSES, COMMANDS, ENEMIES, EXTRACT_TIME, EYES, HELMETS, MEDICAL, NIGHT, PACKS, ROUNDS, SPEED, STANCES, TILE, TOUGHNESS, WEATHER,
} from './config.js';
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
 * One raid, with no drawing or sound in it. Call `step(dt)` with a small fixed
 * dt until `result` is set, and read `events` after each step.
 *
 * `kit` is `{ gun, armor, helmet, pack, packGrid, pouch }`, where every part but
 * the pouch may be null. Whatever is still in it at the end is in `result`.
 */
export class Raid {
  constructor({ seed, kit = {}, stance = 'standard', plan = [], luck = { misses: 0, found: 0 }, effects = {}, wants = () => 0, scav = false, night = false, weather = 'rain', bosses, avoid = [], ammo, keys = [] }) {
    Object.assign(this, { night, weather: WEATHER[weather], avoid, ammo });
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
    this.stance = STANCES[stance];
    this.effects = { medkits: 0, bandages: 0, grenades: 0, reload: 1, healAmount: 1, healSpeed: 1, spread: 1, spotting: 1, pace: 1, searchSpeed: 1, damage: 1, ...effects };
    this.wants = wants;
    this.time = 0;
    this.events = [];
    this.bullets = [];
    this.grenades = [];
    this.enemies = [];
    this.bodies = [];
    this.opened = new Set();
    this.unreachable = new Set();
    this.cooldowns = { grenade: 0, heal: 0, hold: 0, extract: 0 };
    this.grenadesLeft = COMMANDS.grenade.count + this.effects.grenades;
    this.kit = { gun: null, armor: null, helmet: null, eyes: null, pack: null, packGrid: makeGrid({ w: 0, h: 0 }), pouch: makeGrid({ w: 2, h: 2 }), ...kit };
    this.pockets = makeGrid({ w: 4, h: 1 });
    this.stats = { killList: [], containers: 0, vaults: 0, searched: 0, places: [], shots: 0, hits: 0, longest: 0, spotted: 0, treated: 0, walked: 0, damage: 0 };
    this.leaving = false;
    this.holding = false;
    this.result = null;

    const spawn = this.rng.pick(this.map.spawns);
    this.exits = this.rng.shuffle(this.map.exits.filter((e) => e.side !== spawn.side)).slice(0, 2);
    this.op = this.#makeFighter({ ...spawn, view: 215 }, this.kit.gun ?? makeItem('pm9'));
    Object.assign(this.op, {
      body: Object.fromEntries(Object.entries(BODY).map(([id, part]) => [id, part.hp])),
      bleeding: 0, medkits: MEDICAL.medkits + this.effects.medkits, bandages: MEDICAL.bandages + this.effects.bandages, action: null, actionFor: 0, actionTotal: 1,
      search: 0, searchTotal: 1, extract: 0, scan: 1.5, scanFrom: 0, nextScan: 12, job: 'Getting bearings', sinceHurt: 99, shake: 1,
    });
    this.op.angle = spawn.side === 'west' ? 0 : Math.PI;
    this.#refreshGun();
    this.plan = (plan.length ? plan : this.#choosePlan(spawn)).map((id) => this.map.places.find((p) => p.id === id)).filter(Boolean);
    this.#populate();
  }

  // ---- Commands the player can give -------------------------------------

  canUse(name) {
    if (this.result || this.cooldowns[name] > 0) return false;
    if (name === 'heal') return !this.op.action && ((this.op.bleeding > 0 && this.op.bandages > 0) || (this.op.medkits > 0 && this.health < 0.97));
    if (name === 'grenade') return this.grenadesLeft > 0 && this.threats.some((e) => dist(e, this.op) < 260);
    if (name === 'extract') return !this.leaving;
    return true;
  }

  use(name) {
    if (!this.canUse(name)) return false;
    const { op } = this;
    this.cooldowns[name] = COMMANDS[name].cooldown;
    if (name === 'heal') this.#treat();
    if (name === 'grenade') {
      const seen = this.threats.filter((e) => dist(e, op) < 260);
      const near = (e) => seen.filter((o) => dist(o, e) < COMMANDS.grenade.radius).length;
      const at = seen.reduce((a, b) => (near(b) > near(a) ? b : a));
      this.grenadesLeft -= 1;
      this.grenades.push({ x0: op.x, y0: op.y, x: op.x, y: op.y, tx: at.x, ty: at.y, t: 0, fuse: 0.9 });
      this.#emit('throw', { x: op.x, y: op.y });
    }
    if (name === 'hold') {
      this.holding = !this.holding;
      op.path = [];
    }
    if (name === 'extract') this.#startLeaving('You called it');
    return true;
  }

  /** Lets the player bin something mid-raid to make room. */
  drop(uid) {
    for (const grid of [this.kit.packGrid, this.pockets, this.kit.pouch]) {
      const item = grid.items.find((i) => i.uid === uid);
      if (item) return remove(grid, item);
    }
    return false;
  }

  /** Moves something between the bag and the safe pouch. */
  shift(uid) {
    const { packGrid, pouch } = this.kit;
    const inPouch = pouch.items.find((i) => i.uid === uid);
    if (inPouch) {
      const moved = autoPut(packGrid, inPouch);
      if (moved) remove(pouch, inPouch);
      return moved;
    }
    for (const grid of [packGrid, this.pockets]) {
      const item = grid.items.find((i) => i.uid === uid);
      if (!item) continue;
      const moved = autoPut(pouch, item);
      if (moved) remove(grid, item);
      return moved;
    }
    return false;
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
    if (op.reload > 0 && op.contact) return 'Reloading in cover';
    if (op.contact) {
      return { stand: 'Engaging', toCover: 'Moving to cover', hide: 'In cover', peek: 'Peeking', push: 'Closing in' }[op.tactic] ?? 'Contact';
    }
    if (this.holding) return 'Holding position';
    if (op.extract > 0) return 'Waiting for extraction';
    return op.job;
  }

  // ---- Main loop --------------------------------------------------------

  step(dt) {
    if (this.result) return;
    this.time += dt;
    for (const k in this.cooldowns) this.cooldowns[k] = Math.max(0, this.cooldowns[k] - dt);
    this.#updateOperator(dt);
    for (const e of this.enemies) if (e.hp > 0) this.#updateEnemy(e, dt);
    this.#updateBullets(dt);
    this.#updateGrenades(dt);
    this.enemies = this.enemies.filter((e) => e.hp > 0);
    if (this.time > 840 && !this.leaving) this.#startLeaving('Running out of daylight');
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
      contact: null, visible: false, misses: 0, react: 0, flash: 0, noCover: 0,
    };
  }

  #refreshGun() {
    const { op } = this;
    op.gun = this.kit.gun ?? makeItem('pm9');
    // Found guns come with whatever was in them, unless they take the same rounds.
    const loaded = this.ammo && this.ammo.rounds === ROUNDS[op.gun.id] ? this.ammo.type : 'standard';
    op.stats = gunStats(op.gun, loaded);
    op.stats.spread *= this.effects.spread;
    op.stats.reload *= this.effects.reload;
    op.view = op.stats.view * this.sight;
    op.mag = op.stats.mag;
  }

  /** Share of a clear day's view that the operator has left. */
  get sight() {
    const eyes = EYES[this.kit.eyes?.id];
    return (this.night ? eyes?.night ?? NIGHT.view : 1) * (eyes?.seesThrough ? 1 : this.weather.view);
  }

  /** A key for this place, from home or picked up on the way. */
  #keyFor(place) {
    const id = `key_${place.id}`;
    return [...this.keys, ...this.kit.pouch.items, ...this.kit.packGrid.items, ...this.pockets.items].find((k) => k.id === id && k.uses > 0);
  }

  /** Picks a few places on the way across, tougher ones only with the gear for them. */
  #choosePlan(spawn) {
    const tier = (this.kit.armor ? ARMORS[this.kit.armor.id].class : 1) + (this.kit.gun && this.op.stats.pen >= 3 ? 1 : 0);
    const forward = spawn.side === 'west' ? 1 : -1;
    const options = this.map.places.filter((p) => p.danger <= Math.max(1, tier - 1 + this.stance.nerve) || (p.danger < 4 && this.rng.chance(0.12)));
    const calm = options.filter((p) => !this.avoid.includes(p.id));
    // Somewhere with a locked room they can open is worth the walk.
    const picked = this.rng.shuffle(calm.length ? calm : this.map.places).sort((a, b) => !!this.#keyFor(b) - !!this.#keyFor(a)).slice(0, this.stance.stops);
    return picked.sort((a, b) => (a.x - b.x) * forward).map((p) => p.id);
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
      for (let i = 0; i < BOSSES[id].crew; i++) this.#spawn('crew', somewhere, home);
    }
    const anywhere = () => ({ x: rng.range(8, MAP_W - 8) * TILE, y: rng.range(8, MAP_H - 8) * TILE });
    for (let i = 0; i < 4; i++) this.#spawn('scav', anywhere, null);
    for (let i = rng.chance(0.4) ? 2 : 1; i > 0; i--) this.#spawn('rival', anywhere, null);
    this.enemies = this.enemies.filter((e) => dist(e, op) > 420);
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
    if (off > 1.05 && d > 70) return { sees: false, meter: Math.max(0, meter - dt * 0.3) };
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
      if (!this.op.contact && dist(at, this.op) < 320) this.op.lookAt = bearing(this.op, at);
      return;
    }
    for (const e of this.enemies) {
      const d = dist(e, at);
      if (d > radius || e.contact || e.calm) continue;
      const error = d * 0.18;
      e.heard = { x: at.x + this.rng.range(-error, error), y: at.y + this.rng.range(-error, error) };
      e.path = [];
    }
  }

  // ---- Operator -----------------------------------------------------------

  #updateOperator(dt) {
    const { op, map } = this;
    this.#cool(op, dt);
    op.sinceHurt += dt;
    if (op.bleeding > 0) {
      op.bleeding -= dt * 0.012;
      this.#wound('chest', MEDICAL.bleedDamage * Math.ceil(op.bleeding) * dt, true);
    }
    if (op.action && (op.actionFor -= dt) <= 0) this.#finishTreatment();

    let closest = null;
    for (const e of this.enemies) {
      const before = e.seen;
      const { sees, meter } = this.#watch(op, e, e.seen, dt, this.effects.spotting * this.stance.eyes);
      e.seen = meter;
      e.inView = sees;
      if (meter >= 1 && !e.spotted) {
        e.spotted = true;
        if (!e.known && !e.calm) this.stats.spotted += 1;
        e.known = true;
        if (before < 1 && !e.calm) this.#emit('spotted', { x: e.x, y: e.y, kind: e.kind });
      }
      e.lost = sees ? 0 : e.lost + dt;
      if (e.lost > 1.4) e.spotted = false;
      if (e.spotted && sees && !e.calm && (!closest || dist(op, e) < dist(op, closest))) closest = e;
    }
    op.target = closest;
    op.visible = !!closest;
    if (closest) {
      if (!op.contact) {
        op.react = 0.35;
        op.tactic = null;
        op.search = 0;
      }
      op.contact = { x: closest.x, y: closest.y, age: 0, foe: closest };
    } else if (op.contact) {
      op.contact.age += dt;
    }
    if (op.contact) {
      op.extract = Math.max(0, op.extract - dt);
      if (this.#fight(op, dt)) return;
      op.contact = null;
      op.tactic = null;
      op.crouch = false;
      op.scan = 1.4 * this.stance.scan;
      op.scanFrom = op.angle;
    }

    op.crouch = false;
    if (!op.action && (op.bleeding > 0 || this.health < this.stance.healBelow || op.body.chest < 45 || op.body.head < 18)) this.#treat();
    if (op.action) {
      op.crouch = true;
      return this.#stop(op);
    }
    if (op.mag < op.stats.mag * 0.7 && op.reload <= 0) this.#reload(op);
    if (this.holding) return this.#hold(dt);
    if (op.scan > 0) {
      op.scan -= dt;
      op.job = 'Watching and listening';
      op.angle = turn(op.angle, (op.lookAt ?? op.scanFrom) + Math.sin(op.scan * 2.4) * 0.9, dt * 2.6);
      if (op.scan <= 0) op.lookAt = null;
      return this.#stop(op);
    }
    op.nextScan -= dt;
    if (op.nextScan <= 0 && (map.hides(op.x, op.y) || op.nextScan < -4)) {
      op.nextScan = this.rng.range(10, 16);
      op.scan = 1.6 * this.stance.scan;
      op.scanFrom = op.angle;
      return;
    }
    if (!this.leaving && this.health < 0.45 && op.medkits === 0) this.#startLeaving('Too badly hurt to go on');
    if (this.leaving) return this.#leave(dt);
    this.#scavenge(dt);
  }

  #hold(dt) {
    const { op } = this;
    if (!op.path.length && !this.map.hides(op.x, op.y) && !op.settled) {
      const spot = this.#nearbyBrush(op);
      if (spot) op.path = this.map.path(op.x, op.y, spot.x, spot.y) ?? [];
      op.settled = true;
    }
    if (op.path.length) return void this.#follow(op, SPEED.sneak, dt);
    op.crouch = true;
    op.angle += Math.sin(this.time * 0.7) * dt * 0.9;
    this.#stop(op);
  }

  #nearbyBrush(at) {
    for (let r = 1; r < 6; r++) {
      for (let i = 0; i < 12; i++) {
        const x = at.x + Math.cos((i / 12) * 6.28) * r * TILE;
        const y = at.y + Math.sin((i / 12) * 6.28) * r * TILE;
        if (this.map.hides(x, y) && this.map.fits(x, y, 5)) return { x, y };
      }
    }
    return null;
  }

  #scavenge(dt) {
    const { op, map } = this;
    op.settled = false;
    // Sticks with one body until it's done, or a detour around a wall could make it change its mind forever.
    const waiting = (b) => b && !b.searched && !this.unreachable.has(b);
    if (!waiting(op.bodyGoal)) op.bodyGoal = this.bodies.find((b) => waiting(b) && dist(b, op) < 190);
    if (op.bodyGoal) return this.#goSearch(op.bodyGoal, dt);
    const place = this.plan[0];
    if (!place) return this.#startLeaving('The plan is done');
    const inside = map.placeAt(op.x, op.y) === place;
    if (inside && !this.stats.places.includes(place.id)) {
      this.stats.places.push(place.id);
      op.scan = 2.6 * this.stance.scan;
      op.scanFrom = bearing(op, { x: (place.x + place.w / 2) * TILE, y: (place.y + place.h / 2) * TILE });
      this.#emit('place', { place });
      return;
    }
    const vault = map.vaults.find((v) => v.place === place);
    const open = this.unlocked.has(vault);
    const left = [...place.containers, ...(open ? vault.containers : [])].filter((c) => !this.opened.has(c) && !this.unreachable.has(c));
    if (!left.length && !open && !this.unreachable.has(vault.front) && this.#keyFor(place)) {
      if (this.#goSearch(vault.front, dt)) this.#unlock(vault);
      return;
    }
    if (!left.length) {
      this.plan.shift();
      op.path = [];
      return;
    }
    if (!op.goal || !left.includes(op.goal)) {
      op.goal = left.reduce((a, b) => (dist(op, b) < dist(op, a) ? b : a));
      op.path = [];
    }
    op.job = inside ? `Clearing ${place.name}` : `Heading for ${place.name}`;
    this.#goSearch(op.goal, dt);
  }

  #unlock(vault) {
    const key = this.#keyFor(vault.place);
    key.uses -= 1;
    if (key.uses <= 0) for (const grid of [this.kit.pouch, this.kit.packGrid, this.pockets]) remove(grid, key);
    this.map.unlock(vault);
    this.unlocked.add(vault);
    this.stats.vaults += 1;
    this.#emit('unlock', { x: vault.front.x, y: vault.front.y, place: vault.place, left: key.uses });
  }

  /** Walks to something and searches it. For a locked door, returns true once the key has turned. */
  #goSearch(spot, dt) {
    const { op, map } = this;
    const door = spot.type === 'door';
    const box = door ? { name: 'locked door', time: 2.8 } : CONTAINERS[spot.type]; // Undefined when the spot is a body.
    const reach = box ? 23 : 15;
    if (dist(op, spot) > reach) {
      op.search = 0;
      if (!op.path.length || op.pathTo !== spot) {
        op.path = map.path(op.x, op.y, spot.x, spot.y) ?? [];
        op.pathTo = spot;
        if (!op.path.length) return void this.unreachable.add(spot);
      }
      const careful = map.buildingAt(op.x, op.y) || map.placeAt(op.x, op.y);
      if (this.#follow(op, (careful ? 31 : SPEED.walk) * this.stance.pace, dt) && dist(op, spot) > reach) this.unreachable.add(spot);
      return;
    }
    this.#stop(op);
    op.crouch = true;
    op.angle = turn(op.angle, bearing(op, spot), dt * 6);
    if (op.search === 0) this.#emit('search', { x: spot.x, y: spot.y });
    op.searchTotal = (box ? box.time : BODY_SEARCH_TIME) * this.effects.searchSpeed;
    op.job = door ? 'Trying a key in the lock' : box ? `Searching a ${box.name.toLowerCase()}` : 'Searching a body';
    op.search += dt;
    if (op.search < op.searchTotal) return;
    op.search = 0;
    op.path = [];
    if (door) return true;
    this.stats.searched += 1;
    const items = box ? openContainer(this.rng, spot.type, this.luck) : searchBody(this.rng, spot);
    if (box && this.night && this.rng.chance(NIGHT.extraLoot)) items.push(extraItem(this.rng, spot.type));
    if (box) {
      this.opened.add(spot);
      this.stats.containers += 1;
    } else {
      spot.searched = true;
    }
    const found = items.map((item) => ({ item, where: this.#stow(item) }));
    this.#emit('loot', { x: spot.x, y: spot.y, found });
    const trophy = items.find((i) => ITEMS[i.id].rarity === 'legendary');
    if (trophy) this.#emit('legendary', { x: spot.x, y: spot.y, item: trophy });
  }

  /** Worth per square, with hideout needs counting for more. */
  #worth(item) {
    const [w, h] = sizeOf(item);
    const wanted = this.wants(item.id) > 0 ? 4 : 1;
    return (valueOf(item) * wanted * (ITEMS[item.id].rarity === 'legendary' ? 100 : 1)) / (w * h);
  }

  #stow(item) {
    const { kit, op } = this;
    const { kind } = ITEMS[item.id];
    if (kind === 'gun' && !kit.gun && item.id !== 'pm9') {
      kit.gun = item;
      this.#refreshGun();
      return 'equipped';
    }
    if ((kind === 'armor' || kind === 'helmet' || (kind === 'eyes' && this.night)) && !kit[kind]) {
      kit[kind] = item;
      if (kind === 'eyes') op.view = op.stats.view * this.sight;
      return 'equipped';
    }
    if (kind === 'pack' && !kit.pack) {
      kit.pack = item;
      kit.packGrid = makeGrid(PACKS[item.id]);
      return 'equipped';
    }
    const [w, h] = sizeOf(item);
    if (w * h <= 2 && this.#worth(item) >= 4000) {
      if (this.#squeeze(kit.pouch, item)) return 'pouch';
    }
    if (autoPut(kit.packGrid, item) || autoPut(this.pockets, item)) return 'bag';
    if (this.#squeeze(kit.packGrid, item)) return 'bag';
    this.#emit('full', { x: op.x, y: op.y });
    return 'left';
  }

  /** Makes room by dropping things worth less, but only if that ends up fitting. */
  #squeeze(grid, item) {
    if (autoPut(grid, item)) return true;
    const before = grid.items.map((i) => ({ i, x: i.x, y: i.y, rot: i.rot }));
    const cheap = [...grid.items].sort((a, b) => this.#worth(a) - this.#worth(b));
    const [w, h] = sizeOf(item);
    let lost = 0;
    for (const o of cheap) {
      const [ow, oh] = sizeOf(o);
      lost += this.#worth(o) * ow * oh;
      if (lost >= this.#worth(item) * w * h) break;
      remove(grid, o);
      if (autoPut(grid, item)) {
        if (grid === this.kit.pouch) autoPut(this.kit.packGrid, o);
        return true;
      }
    }
    grid.items = before.map(({ i, x, y, rot }) => Object.assign(i, { x, y, rot }));
    return false;
  }

  #startLeaving(reason) {
    if (this.leaving) return;
    this.leaving = true;
    this.op.path = [];
    this.op.search = 0;
    this.#emit('leaving', { reason });
  }

  #leave(dt) {
    const { op, map } = this;
    if (!op.exit) op.exit = this.exits.reduce((a, b) => (dist(op, b) < dist(op, a) ? b : a));
    op.job = `Heading out by the ${op.exit.name}`;
    if (dist(op, op.exit) > 20) {
      op.extract = 0;
      if (!op.path.length) op.path = map.path(op.x, op.y, op.exit.x, op.exit.y) ?? [];
      const late = dist(op, op.exit) < 220;
      this.#follow(op, (late ? SPEED.run * 0.85 : SPEED.walk * 1.1) * this.stance.pace, dt);
      return;
    }
    this.#stop(op);
    op.crouch = true;
    if (op.extract === 0) this.#emit('extracting', { x: op.exit.x, y: op.exit.y });
    op.extract += dt;
    op.angle = turn(op.angle, bearing(op, { x: (MAP_W / 2) * TILE, y: op.y }) + Math.sin(this.time) * 0.8, dt * 2);
    if (op.extract >= EXTRACT_TIME) this.#finish(true);
  }

  // ---- Wounds and treatment -------------------------------------------------

  #treat() {
    const { op } = this;
    if (op.bleeding > 0 && op.bandages > 0) {
      op.bandages -= 1;
      op.action = 'bandage';
      op.actionTotal = MEDICAL.bandageTime * this.effects.healSpeed;
    } else if (op.medkits > 0 && this.health < 0.97) {
      op.medkits -= 1;
      op.action = 'heal';
      op.actionTotal = MEDICAL.healTime * this.effects.healSpeed;
    } else {
      return;
    }
    op.actionFor = op.actionTotal;
    this.#emit('heal', { x: op.x, y: op.y });
  }

  #finishTreatment() {
    const { op } = this;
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
    if (op.action) {
      if (op.action === 'heal') op.medkits += 1;
      else op.bandages += 1;
      op.action = null;
    }
    this.killer = b.owner;
    this.#realise(op, b);
    this.#emit('hurt', { x: op.x, y: op.y, part, stopped, amount: damage });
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
        for (const o of this.enemies) if (o !== e && !o.contact && !o.calm && dist(o, e) < 170) o.heard ??= { x: op.x, y: op.y };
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
      if (!e.path.length || this.#follow(e, SPEED.walk * 0.85, dt)) {
        e.heard = null;
        e.wander = 4;
      }
      return;
    }
    e.wander -= dt;
    if (e.path.length) return void this.#follow(e, SPEED.sneak, dt);
    this.#stop(e);
    e.angle += Math.sin(this.time * 0.8 + e.maxHp + e.x) * dt * 0.8;
    if (e.wander > 0) return;
    e.wander = rng.range(4, 11);
    const p = e.place ?? rng.pick(map.places);
    const x = (p.x + rng.range(0, p.w)) * TILE;
    const y = (p.y + rng.range(0, p.h)) * TILE;
    if (map.fits(x, y, 6) && !map.vaultAt(x, y)) e.path = map.path(e.x, e.y, x, y) ?? [];
  }

  #hitEnemy(e, b) {
    const { rng } = this;
    const head = rng.chance(0.13);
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
    const isOp = f === this.op;
    const { contact } = f;
    if (contact.foe !== this.op && contact.foe.hp <= 0) return false;
    if (contact.age > (isOp ? 13 : 18)) return false;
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
      const unaware = isOp && f.visible && !contact.foe.contact;
      if (f.visible && (unaware || near < 75 || map.behindLowCover(f, contact))) this.#take(f, 'stand');
      else this.#seekCover(f);
    }

    if (f.tactic === 'stand') {
      this.#stop(f);
      f.crouch = near > 120 && isOp && !map.behindLowCover(f, contact);
      if (!f.visible) {
        f.angle = turn(f.angle, bearing(f, contact), dt * 6);
        if (contact.age > 0.9) this.#seekCover(f);
        return true;
      }
      this.#aimAndFire(f, f.target, dt);
      const pressed = f.suppressed > 0.5 || (isOp && f.sinceHurt < 0.4);
      if ((f.bursts >= 2 || pressed || f.reload > 0) && near > 45 && f.noCover <= 0) this.#seekCover(f);
      return true;
    }

    if (f.tactic === 'toCover') {
      f.crouch = false;
      if (this.#follow(f, SPEED.run * (isOp ? this.stance.pace : 0.95), dt) || f.timer <= 0) this.#duck(f);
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
      if (isOp && !f.action && f.timer < 0.5 && (f.bleeding >= 1 || this.health < 0.5 || f.body.chest < 40)) this.#treat();
      if (f.reload > 0 || (isOp && f.action) || f.timer > 0) return true;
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
        if (f.bursts >= (isOp ? 2 : 1) || f.suppressed > 0.75 || f.reload > 0) this.#duck(f);
        else f.timer = Math.max(f.timer, 0.8);
      } else {
        f.angle = turn(f.angle, bearing(f, contact) + Math.sin(this.time * 3) * 0.25, dt * 6);
        if (f.timer <= 0) {
          f.misses += 1;
          if (f.misses >= 2) {
            f.misses = 0;
            f.path = map.path(f.x, f.y, contact.x, contact.y) ?? [];
            this.#take(f, isOp || rng.chance(f.type.rush ?? 0.55) ? 'push' : 'hide', isOp ? 30 : rng.range(3, 7));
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
    return !this.#follow(f, isOp ? SPEED.sneak * 1.35 : SPEED.walk, dt);
  }

  #take(f, tactic, time = 0) {
    f.tactic = tactic;
    f.timer = time;
    if (tactic === 'stand') f.bursts = 0;
  }

  #duck(f) {
    this.#take(f, 'hide', this.rng.range(0.6, 1.5) + f.suppressed);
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

  #aimAndFire(f, target, dt) {
    const { rng } = this;
    const isOp = f === this.op;
    const gun = f.stats;
    const d = dist(f, target);
    f.angle = turn(f.angle, bearing(f, target), dt * 7);
    if (f.reload > 0) return;
    if (f.mag <= 0) return this.#reload(f);
    const arms = isOp && f.body.arms < 25 ? 1.6 : 1;
    f.aim = Math.min(1, f.aim + (dt * (1 - f.suppressed * 0.6)) / (gun.aim * arms * (isOp ? this.stance.aim : 1.25)));
    if (Math.abs(wrap(bearing(f, target) - f.angle)) > 0.12 || f.shotIn > 0) return;
    if (f.burst <= 0) {
      if (f.aim < (d > gun.range * 0.5 ? 0.97 : 0.6)) return;
      f.burst = d < gun.range * 0.35 ? gun.burst * 2 : d > gun.range ? 1 : gun.burst;
    }
    f.burst -= 1;
    f.mag -= 1;
    f.shotIn = 1 / gun.rate;
    const spread = gun.spread * f.shake * arms * (2.1 - 1.5 * f.aim) + f.bloom + f.suppressed * 0.035;
    // Shorter when they are nose to nose, or rounds would start out behind the target.
    const tip = Math.min(10, Math.max(0, d - 6));
    for (let i = 0; i < gun.pellets; i++) {
      const angle = f.angle + (rng.next() + rng.next() - 1) * spread;
      this.bullets.push({
        x: f.x + Math.cos(angle) * tip, y: f.y + Math.sin(angle) * tip, x0: f.x, y0: f.y, angle, owner: f, friendly: isOp,
        damage: gun.damage * (d > gun.range * 1.4 ? 0.8 : 1), pen: gun.pen, left: Math.max(gun.range * 2.2, f.view), near: false,
      });
    }
    f.bloom = Math.min(0.12, f.bloom + gun.recoil);
    if (isOp) this.stats.shots += 1;
    this.#emit('shot', { x: f.x, y: f.y, angle: f.angle, gun: f.gun.id, quiet: gun.noise < 200, friendly: isOp });
    this.#noise(f, gun.noise, isOp);
    if (f.burst <= 0) {
      f.bursts += 1;
      f.aim *= 0.45;
      f.shotIn += rng.range(0.25, 0.6);
    }
  }

  #reload(f) {
    f.reload = f.stats.reload;
    f.burst = 0;
    f.aim = 0;
    if (f === this.op) this.#emit('reload', { x: f.x, y: f.y });
  }

  #cool(f, dt) {
    f.shotIn -= dt;
    f.flash = Math.max(0, f.flash - dt);
    f.bloom = Math.max(0, f.bloom - dt * 0.09);
    f.suppressed = Math.max(0, f.suppressed - dt * 0.35);
    if (Math.hypot(f.vx, f.vy) > 30) f.aim = Math.max(0, f.aim - dt * 1.5);
    if (f.reload > 0 && (f.reload -= dt) <= 0) f.mag = f.stats.mag;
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
            t.suppressed = Math.min(1, t.suppressed + 0.16);
            this.#realise(t, b);
          }
          if (d > 6.5) continue;
          b.done = true;
          const shield = map.behindLowCover(t, { x: b.x0, y: b.y0 }) ? (t.crouch ? 0.93 : 0.45) : 0;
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
      const { radius, damage } = COMMANDS.grenade;
      this.#emit('boom', { x: g.x, y: g.y, radius });
      this.#noise(g, 520, true);
      for (const e of this.enemies) {
        const d = dist(e, g);
        if (d < radius && this.map.sees(g.x, g.y, e.x, e.y)) this.#hitEnemy(e, { damage: damage * (1 - (d / radius) * 0.6), pen: 4, angle: bearing(g, e), x0: g.x, y0: g.y, friendly: true });
      }
    }
    this.grenades = this.grenades.filter((g) => g.t < g.fuse);
  }

  #finish(survived) {
    const { kit, op } = this;
    const carried = [...kit.packGrid.items, ...this.pockets.items];
    const worth = (items) => items.reduce((s, i) => s + valueOf(i), 0);
    this.result = {
      survived, night: this.night, time: this.time, stats: this.stats, kit, pockets: this.pockets,
      lootValue: worth(survived ? [...carried, ...kit.pouch.items] : kit.pouch.items),
      lostValue: survived ? 0 : worth([...carried, kit.gun, kit.armor, kit.helmet, kit.eyes, kit.pack].filter(Boolean)),
      killer: survived ? null : { name: this.killer?.type?.name ?? 'Blood loss', gun: this.killer?.gun?.id ?? null },
      exit: survived ? op.exit.name : null,
    };
    this.#emit(survived ? 'extracted' : 'died', { x: op.x, y: op.y });
  }
}
