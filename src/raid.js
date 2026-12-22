import {
  ARMORS, COMMANDS, CORPSE_TIME, CRATE_TIME, ENEMIES, EXTRACT_TIME, GUNS, HEAT, OPERATOR, STYLES, TILE,
} from './config.js';
import { GameMap } from './map.js';
import { openCrate, searchCorpse, stow, totalValue } from './loot.js';
import { makeRng } from './rng.js';

const BULLET_SPEED = 340;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const turn = (from, to, max) => {
  const d = Math.atan2(Math.sin(to - from), Math.cos(to - from));
  return from + Math.max(-max, Math.min(max, d));
};

/**
 * One raid, with no drawing or sound in it. Call `step(dt)` with a small fixed
 * dt until `result` is set, and read `events` after each step.
 */
export class Raid {
  constructor({ seed, gun = 'pistol', armor = 'none', style = 'balanced', luck = { misses: 0, found: 0 }, heat = 0 }) {
    this.heat = Math.min(HEAT.max, heat);
    this.seed = seed;
    this.rng = makeRng(seed);
    this.map = new GameMap(this.rng);
    this.luck = luck;
    this.style = style;
    this.time = 0;
    this.events = [];
    this.bullets = [];
    this.grenades = [];
    this.enemies = [];
    this.lootables = this.map.crates;
    this.cooldowns = { grenade: 0, medkit: 0, push: 0, extract: 0 };
    this.roomGoal = STYLES[style].rooms;
    this.result = null;
    this.bag = { pack: [], pouch: [], packSlots: OPERATOR.packSlots, pouchSlots: OPERATOR.pouchSlots };
    this.stats = { kills: 0, crates: 0, rooms: 0 };
    const spawn = this.map.centre(this.map.start);
    this.op = {
      ...spawn, vx: 0, vy: 0, radius: 5, angle: 0, hp: OPERATOR.hp, maxHp: OPERATOR.hp,
      gun, armor, armorLeft: ARMORS[armor].points, armorMax: ARMORS[armor].points,
      mag: GUNS[gun].mag, reload: 0, shotIn: 0, medkits: OPERATOR.medkits, heal: 0,
      state: 'moving', path: [], repath: 0, strafe: 1, strafeFor: 0, memory: null, memoryFor: 0,
      search: 0, target: null, goalCell: null, extract: 0, hurt: 0, walk: 0, react: 0,
    };
    this.visited = new Set([this.map.start.id]);
    this.leaving = false;
    this.forced = false;
    this.ambushed = false;
    this.#populate();
  }

  // ---- Commands the player can give -------------------------------------

  canUse(name) {
    if (this.result || this.cooldowns[name] > 0) return false;
    if (name === 'medkit') return this.op.medkits > 0 && this.op.hp < this.op.maxHp && this.op.heal <= 0;
    if (name === 'grenade') return this.#visibleEnemies().length > 0;
    if (name === 'push') return this.map.cells.length - this.visited.size > 0 && (this.leaving || this.roomGoal - this.stats.rooms < 4);
    return !this.forced;
  }

  use(name) {
    if (!this.canUse(name)) return false;
    const { op } = this;
    this.cooldowns[name] = COMMANDS[name].cooldown;
    if (name === 'medkit') this.#startHeal();
    if (name === 'grenade') {
      const seen = this.#visibleEnemies();
      const near = (e) => seen.filter((o) => dist(o, e) < COMMANDS.grenade.radius).length;
      const at = seen.reduce((a, b) => (near(b) > near(a) ? b : a));
      this.grenades.push({ x0: op.x, y0: op.y, x: op.x, y: op.y, tx: at.x, ty: at.y, t: 0, fuse: 0.65 });
      this.#emit('throw', op);
    }
    if (name === 'push') {
      this.roomGoal = Math.max(this.roomGoal, this.stats.rooms) + 2;
      this.leaving = false;
      this.forced = false;
      op.extract = 0;
      op.path = [];
      op.goalCell = null;
    }
    if (name === 'extract') {
      this.leaving = true;
      this.forced = true;
      op.path = [];
      op.search = 0;
      op.target = null;
    }
    this.#emit('command', { ...op, name });
    return true;
  }

  // ---- Main loop --------------------------------------------------------

  step(dt) {
    if (this.result) return;
    this.time += dt;
    for (const k in this.cooldowns) this.cooldowns[k] = Math.max(0, this.cooldowns[k] - dt);
    this.#updateOperator(dt);
    for (const e of this.enemies) this.#updateEnemy(e, dt);
    this.#updateBullets(dt);
    this.#updateGrenades(dt);
    this.enemies = this.enemies.filter((e) => e.hp > 0);
    if (this.op.hp <= 0) this.#finish(false);
  }

  get status() {
    const { op } = this;
    if (op.heal > 0) return 'Healing';
    if (op.state === 'fighting') return op.reload > 0 ? 'Reloading' : 'In a fight';
    if (op.state === 'retreating') return 'Falling back';
    if (op.extract > 0) return 'Extracting';
    if (op.state === 'searching') return 'Searching';
    if (this.leaving) return 'Heading for the exit';
    if (op.state === 'hunting') return 'Checking a noise';
    return 'Moving up';
  }

  #emit(type, data = {}) {
    this.events.push({ type, ...data });
  }

  #populate() {
    for (const cell of this.map.cells) {
      if (cell.depth === 0) continue;
      const count = cell.depth === 1 ? 1 : this.rng.int(1, 2) + (cell.depth > 3 ? 1 : 0);
      for (let i = 0; i < count; i++) {
        const kind = this.rng.weighted([
          { id: 'grunt', weight: 6 },
          { id: 'rusher', weight: cell.depth > 1 ? 3 : 0 },
          { id: 'drone', weight: cell.kind === 'lab' || cell.outdoor ? 4 : 1.2 },
        ]).id;
        this.#spawn(kind, cell);
      }
    }
    const deepest = this.map.cells.reduce((a, b) => (b.depth > a.depth ? b : a));
    if (this.rng.chance(0.6)) this.#spawn('boss', deepest);
  }

  #spawn(kind, cell, alert = false) {
    const type = ENEMIES[kind];
    const hp = type.hp * (1 + HEAT.hp * this.heat);
    const mid = this.map.centre(cell);
    for (let tries = 0; tries < 40; tries++) {
      const x = mid.x + this.rng.range(-5.5, 5.5) * TILE;
      const y = mid.y + this.rng.range(-3.5, 3.5) * TILE;
      if (!this.map.fits(x, y, type.radius)) continue;
      const enemy = {
        kind, type, cell, x, y, vx: 0, vy: 0, hp, maxHp: hp, radius: type.radius,
        angle: this.rng.range(0, 6.28), alert: 0, seenFor: 0, burst: type.burst ?? 0, shotIn: this.rng.range(0.2, 1), path: [], repath: 0,
        wander: this.rng.range(0, 2), lastSeen: null, flash: 0, walk: 0, knock: 0,
      };
      if (alert) this.#wake(enemy);
      this.enemies.push(enemy);
      return enemy;
    }
    return null;
  }

  // ---- Operator ---------------------------------------------------------

  #visibleEnemies() {
    const { op } = this;
    return this.enemies.filter((e) => e.hp > 0 && dist(op, e) < OPERATOR.sight && this.map.sees(op.x, op.y, e.x, e.y));
  }

  #startHeal() {
    this.op.heal = OPERATOR.medkitTime;
    this.op.medkits -= 1;
    this.#emit('heal', this.op);
  }

  #updateOperator(dt) {
    const { op } = this;
    const gun = GUNS[op.gun];
    op.hurt = Math.max(0, op.hurt - dt);
    op.shotIn -= dt;
    op.strafeFor -= dt;
    op.memoryFor -= dt;
    op.repath -= dt;
    if (op.reload > 0 && (op.reload -= dt) <= 0) {
      op.mag = gun.mag;
      this.#emit('reloaded', op);
    }
    if (op.heal > 0 && (op.heal -= dt) <= 0) {
      op.hp = Math.min(op.maxHp, op.hp + OPERATOR.medkitHeal);
      this.#emit('healed', op);
    }

    const seen = this.#visibleEnemies();
    const healBelow = STYLES[this.style].healBelow;
    const wantsHeal = op.hp < healBelow && op.medkits > 0 && op.heal <= 0;
    if (seen.length) {
      const target = seen.reduce((a, b) => (dist(op, b) < dist(op, a) ? b : a));
      if (op.state !== 'fighting' && op.state !== 'retreating') op.react = 0.22;
      op.memory = { x: target.x, y: target.y };
      op.memoryFor = 2.5;
      op.search = 0;
      op.extract = Math.max(0, op.extract - dt * 0.5);
      op.angle = turn(op.angle, Math.atan2(target.y - op.y, target.x - op.x), dt * 11);
      if (wantsHeal && op.state !== 'retreating') {
        op.state = 'retreating';
        op.path = this.#retreatPath(target);
      } else if (op.state !== 'retreating' || !op.path.length) {
        op.state = 'fighting';
      }
      if (op.state === 'retreating') this.#follow(op, OPERATOR.speed * 1.15, dt);
      else this.#dance(op, target, gun.range, OPERATOR.speed * (op.heal > 0 ? 0.6 : 0.85), dt);
      op.react -= dt;
      if (op.heal <= 0 && op.react <= 0) this.#shootAt(target, gun);
      return;
    }

    if (wantsHeal) {
      this.#startHeal();
      op.state = 'healing';
    }
    if (op.heal > 0) return this.#stop(op);
    if (op.mag < gun.mag * 0.5 && op.reload <= 0) this.#reload(gun);

    if (op.memoryFor > 0 && op.memory) {
      if (op.state !== 'hunting') {
        op.state = 'hunting';
        op.path = this.map.path(op.x, op.y, op.memory.x, op.memory.y) ?? [];
      }
      if (!this.#follow(op, OPERATOR.speed * 0.8, dt)) return;
      op.memoryFor = 0;
    }

    if (this.leaving) return this.#leave(dt);

    if (op.hp < healBelow && op.medkits === 0) return this.#startLeaving('Badly hurt');
    const crate = this.#nextCrate();
    if (crate) return this.#goSearch(crate, dt);
    this.#finishRoom();
    if (this.stats.rooms >= this.roomGoal || this.visited.size === this.map.cells.length) return this.#startLeaving('Bag full enough');
    if (!op.goalCell || this.visited.has(op.goalCell.id)) {
      op.goalCell = this.#pickRoom();
      op.path = [];
    }
    op.state = 'moving';
    const mid = this.map.centre(op.goalCell);
    if (!op.path.length || op.repath <= 0) {
      op.path = this.map.path(op.x, op.y, mid.x, mid.y) ?? [];
      op.repath = 2;
    }
    this.#follow(op, OPERATOR.speed, dt);
    const cell = this.map.cellAt(op.x, op.y);
    if (cell === op.goalCell && dist(op, mid) < 46) this.#enterRoom(cell);
  }

  #enterRoom(cell) {
    if (this.visited.has(cell.id)) return;
    this.visited.add(cell.id);
    this.stats.rooms += 1;
    this.#emit('room', { cell });
  }

  #finishRoom() {
    if (this.op.state === 'searching') this.op.state = 'moving';
  }

  #pickRoom() {
    const here = this.map.cellAt(this.op.x, this.op.y);
    const steps = new Map([[here.id, 0]]);
    const queue = [here];
    for (const cell of queue) {
      for (const id of cell.links) {
        if (!steps.has(id)) {
          steps.set(id, steps.get(cell.id) + 1);
          queue.push(this.map.cells[id]);
        }
      }
    }
    const open = this.map.cells.filter((c) => !this.visited.has(c.id));
    return open.reduce((a, b) => {
      const score = (c) => steps.get(c.id) * 2 - c.depth * 0.5;
      return score(b) < score(a) ? b : a;
    });
  }

  #nextCrate() {
    const { op, map } = this;
    const here = map.cellAt(op.x, op.y);
    if (op.target && !op.target.opened) return op.target;
    const open = this.lootables.filter((c) => !c.opened && !c.unreachable && (c.cell === here || (c.corpse && dist(c, op) < 90)) && this.visited.has(c.cell.id));
    op.target = open.length ? open.reduce((a, b) => (dist(op, b) < dist(op, a) ? b : a)) : null;
    op.search = 0;
    op.path = [];
    return op.target;
  }

  #goSearch(crate, dt) {
    const { op } = this;
    if (dist(op, crate) > (crate.corpse ? 12 : 21)) {
      op.state = 'moving';
      if (!op.path.length) {
        op.path = this.map.path(op.x, op.y, crate.x, crate.y) ?? [];
        if (!op.path.length) {
          crate.unreachable = true;
          op.target = null;
          return;
        }
      }
      this.#follow(op, OPERATOR.speed, dt);
      return;
    }
    this.#stop(op);
    op.state = 'searching';
    op.angle = turn(op.angle, Math.atan2(crate.y - op.y, crate.x - op.x), dt * 9);
    if (op.search === 0) this.#emit('search', { x: crate.x, y: crate.y });
    op.search += dt;
    op.searchTotal = crate.corpse ? CORPSE_TIME : CRATE_TIME;
    if (op.search < op.searchTotal) return;
    crate.opened = true;
    op.target = null;
    op.search = 0;
    op.path = [];
    const depth = crate.cell.depth + HEAT.depth * this.heat;
    const items = crate.corpse
      ? searchCorpse(this.rng, depth, crate.boss)
      : openCrate(this.rng, depth, this.luck);
    if (!crate.corpse) this.stats.crates += 1;
    const stowed = items.map((item) => ({ item, where: stow(this.bag, item) }));
    this.#emit('loot', { x: crate.x, y: crate.y, corpse: crate.corpse, stowed });
    const legendary = items.find((i) => i.rarity === 'legendary');
    if (legendary) this.#emit('legendary', { x: crate.x, y: crate.y, item: legendary });
  }

  #startLeaving(reason) {
    if (this.leaving) return;
    this.leaving = true;
    this.op.path = [];
    this.#emit('leaving', { reason });
  }

  #leave(dt) {
    const { op, map } = this;
    const routes = map.exits.map((exit) => ({ exit, d: dist(op, exit) }));
    if (!op.exit || op.repath <= 0) {
      const lengths = routes.map(({ exit }) => {
        const path = map.path(op.x, op.y, exit.x, exit.y) ?? [];
        return { exit, path, length: path.reduce((sum, p, i) => sum + dist(p, i ? path[i - 1] : op), 0) };
      });
      const best = lengths.reduce((a, b) => (b.length < a.length ? b : a));
      op.exit = best.exit;
      op.path = best.path;
      op.repath = 1.5;
    }
    if (dist(op, op.exit) > 14) {
      op.state = 'moving';
      op.extract = 0;
      this.#follow(op, OPERATOR.speed * 1.1, dt);
      return;
    }
    this.#stop(op);
    op.state = 'extracting';
    if (op.extract === 0) this.#emit('extracting', op.exit);
    op.extract += dt;
    op.angle += dt * 0.7;
    if (!this.ambushed && op.extract > 0.8) {
      this.ambushed = true;
      if (this.rng.chance(0.4)) this.#ambush();
    }
    if (op.extract >= EXTRACT_TIME) this.#finish(true);
  }

  #ambush() {
    const { cell } = this.op.exit;
    const from = this.map.cells[this.rng.pick(cell.links)];
    const count = this.rng.int(1, 2);
    for (let i = 0; i < count; i++) this.#spawn(this.rng.chance(0.6) ? 'grunt' : 'rusher', from, true);
    this.#emit('ambush', this.op);
  }

  #retreatPath(threat) {
    const { op, map } = this;
    let best = null;
    for (let i = 0; i < 14; i++) {
      const a = (i / 14) * Math.PI * 2;
      const x = op.x + Math.cos(a) * 80;
      const y = op.y + Math.sin(a) * 80;
      if (!map.fits(x, y, 5)) continue;
      const score = dist(threat, { x, y }) + (map.sees(threat.x, threat.y, x, y) ? 0 : 120);
      if (!best || score > best.score) best = { x, y, score };
    }
    return best ? (map.path(op.x, op.y, best.x, best.y) ?? []) : [];
  }

  #reload(gun) {
    this.op.reload = gun.reload;
    this.#emit('reload', this.op);
  }

  #shootAt(target, gun) {
    const { op, rng } = this;
    if (op.reload > 0 || op.shotIn > 0) return;
    if (op.mag <= 0) return this.#reload(gun);
    const aim = Math.atan2(target.y - op.y, target.x - op.x);
    if (Math.abs(Math.atan2(Math.sin(aim - op.angle), Math.cos(aim - op.angle))) > 0.25) return;
    if (dist(op, target) > gun.range * 1.25) return;
    op.mag -= 1;
    op.shotIn = 1 / gun.rate;
    for (let i = 0; i < gun.pellets; i++) this.#fire(op, op.angle + rng.range(-gun.spread, gun.spread), gun.damage, true);
    this.#emit('shot', { x: op.x, y: op.y, angle: op.angle, gun: op.gun, friendly: true });
    for (const e of this.enemies) if (dist(e, op) < 100) this.#hear(e, op);
  }

  // ---- Enemies ----------------------------------------------------------

  #wake(e) {
    if (e.alert > 0) return;
    e.alert = 1;
    e.lastSeen = { x: this.op.x, y: this.op.y };
    this.#emit('alert', { x: e.x, y: e.y });
  }

  #hear(e, at) {
    if (!e.lastSeen) e.lastSeen = { x: at.x, y: at.y };
  }

  #updateEnemy(e, dt) {
    const { op, rng, map } = this;
    const { type } = e;
    e.flash = Math.max(0, e.flash - dt);
    e.shotIn -= dt;
    e.repath -= dt;
    const d = dist(e, op);
    const sees = d < type.sight && map.sees(e.x, e.y, op.x, op.y);
    if (sees) {
      e.seenFor += dt;
      if (e.seenFor > 0.45) {
        this.#wake(e);
        for (const o of this.enemies) if (o !== e && o.cell === e.cell && dist(o, e) < 110) this.#hear(o, op);
      }
      e.lastSeen = { x: op.x, y: op.y };
    } else {
      e.seenFor = Math.max(0, e.seenFor - dt);
    }

    if (sees && e.alert > 0) {
      e.angle = turn(e.angle, Math.atan2(op.y - e.y, op.x - e.x), dt * 7);
      if (type.melee) {
        if (d > type.range) this.#moveToward(e, op, type.speed, dt);
        else if (e.shotIn <= 0) {
          e.shotIn = 1 / type.rate;
          this.#emit('swing', { x: e.x, y: e.y, angle: e.angle });
          this.#hurtOperator(type.damage);
        }
        return;
      }
      this.#dance(e, op, type.range, type.speed, dt);
      if (e.shotIn <= 0 && d < type.range * 1.2) {
        this.#fire(e, e.angle + rng.range(-type.spread, type.spread), type.damage, false);
        this.#emit('shot', { x: e.x, y: e.y, angle: e.angle, gun: e.kind, friendly: false });
        e.burst -= 1;
        e.shotIn = 1 / type.rate;
        if (e.burst <= 0) {
          e.burst = type.burst;
          e.shotIn = type.pause * rng.range(0.8, 1.3);
        }
      }
      return;
    }

    if (e.lastSeen) {
      if (!e.path.length || e.repath <= 0) {
        e.path = map.path(e.x, e.y, e.lastSeen.x, e.lastSeen.y) ?? [];
        e.repath = 0.9;
      }
      if (this.#follow(e, type.speed * 0.85, dt)) {
        e.lastSeen = null;
        e.alert = 0;
        e.path = [];
      }
      return;
    }

    e.wander -= dt;
    if (e.wander <= 0) {
      e.wander = rng.range(1.5, 4.5);
      const mid = map.centre(e.cell);
      const spot = { x: mid.x + rng.range(-70, 70), y: mid.y + rng.range(-45, 45) };
      e.path = rng.chance(0.6) ? (map.path(e.x, e.y, spot.x, spot.y) ?? []) : [];
    }
    if (e.path.length) this.#follow(e, type.speed * 0.45, dt);
    else this.#stop(e);
  }

  #hurtOperator(amount) {
    const { op } = this;
    amount *= 1 + HEAT.damage * this.heat;
    const soaked = Math.min(op.armorLeft, amount * OPERATOR.armorShare);
    op.armorLeft -= soaked;
    op.hp -= amount - soaked;
    op.hurt = 0.25;
    this.#emit('hurt', { x: op.x, y: op.y, amount });
  }

  #hurtEnemy(e, amount, angle) {
    if (e.hp <= 0) return;
    e.hp -= amount;
    e.flash = 0.09;
    this.#wake(e);
    this.#emit('hit', { x: e.x, y: e.y, amount, angle, metal: e.kind === 'drone' });
    if (e.hp > 0) return;
    this.stats.kills += 1;
    this.lootables.push({ x: e.x, y: e.y, cell: this.map.cellAt(e.x, e.y), opened: e.kind === 'drone', corpse: true, boss: e.kind === 'boss', kind: e.kind, flip: Math.cos(e.angle) < 0 });
    this.#emit('kill', { x: e.x, y: e.y, kind: e.kind, name: e.type.name });
  }

  // ---- Movement ---------------------------------------------------------

  #move(who, vx, vy, dt) {
    const flies = who.type?.flies;
    const nx = who.x + vx * dt;
    const ny = who.y + vy * dt;
    let moved = false;
    if (this.map.fits(nx, who.y, who.radius, flies)) {
      who.x = nx;
      moved = vx !== 0;
    }
    if (this.map.fits(who.x, ny, who.radius, flies)) {
      who.y = ny;
      moved ||= vy !== 0;
    }
    who.vx = vx;
    who.vy = vy;
    who.walk += Math.hypot(vx, vy) * dt;
    return moved;
  }

  #stop(who) {
    who.vx = 0;
    who.vy = 0;
  }

  #moveToward(who, to, speed, dt) {
    const a = Math.atan2(to.y - who.y, to.x - who.x);
    if (!this.#move(who, Math.cos(a) * speed, Math.sin(a) * speed, dt)) {
      // Blocked by a corner: walk around it instead.
      if (!who.path.length || who.repath <= 0) {
        who.path = this.map.path(who.x, who.y, to.x, to.y) ?? [];
        who.repath = 0.6;
      }
      this.#follow(who, speed, dt);
    }
  }

  /** Walks along `who.path`. Returns true once there is nothing left to walk. */
  #follow(who, speed, dt) {
    while (who.path.length && dist(who, who.path[0]) < 4) who.path.shift();
    if (!who.path.length) {
      this.#stop(who);
      return true;
    }
    const a = Math.atan2(who.path[0].y - who.y, who.path[0].x - who.x);
    if (who.state !== 'retreating') who.angle = turn(who.angle, a, dt * 6);
    const before = { x: who.x, y: who.y };
    this.#move(who, Math.cos(a) * speed, Math.sin(a) * speed, dt);
    who.stuck = dist(before, who) < speed * dt * 0.2 ? (who.stuck ?? 0) + dt : 0;
    if (who.stuck > 0.4) {
      who.stuck = 0;
      const goal = who.path[who.path.length - 1];
      const cx = (Math.floor(who.x / TILE) + 0.5) * TILE;
      const cy = (Math.floor(who.y / TILE) + 0.5) * TILE;
      who.path = [{ x: cx, y: cy }, ...(this.map.path(cx, cy, goal.x, goal.y) ?? [])];
      if (!this.map.blocks(Math.floor(cx / TILE), Math.floor(cy / TILE))) Object.assign(who, { x: cx, y: cy });
    }
    return false;
  }

  /** Circles a target at a comfortable distance. */
  #dance(who, target, range, speed, dt) {
    const d = dist(who, target);
    const a = Math.atan2(target.y - who.y, target.x - who.x);
    who.strafe ??= 1;
    who.strafeFor = (who.strafeFor ?? 0) - (who === this.op ? 0 : dt);
    if (who.strafeFor <= 0) {
      who.strafe = this.rng.chance(0.5) ? 1 : -1;
      who.strafeFor = this.rng.range(0.6, 1.5);
    }
    const push = d > range * 0.85 ? 1 : d < range * 0.45 ? -0.9 : 0.1;
    const vx = Math.cos(a) * push - Math.sin(a) * who.strafe * 0.75;
    const vy = Math.sin(a) * push + Math.cos(a) * who.strafe * 0.75;
    const n = Math.hypot(vx, vy) || 1;
    if (!this.#move(who, (vx / n) * speed, (vy / n) * speed, dt)) who.strafe *= -1;
  }

  // ---- Bullets and grenades ---------------------------------------------

  #fire(who, angle, damage, friendly) {
    this.bullets.push({
      x: who.x + Math.cos(angle) * 9, y: who.y + Math.sin(angle) * 9,
      vx: Math.cos(angle) * BULLET_SPEED, vy: Math.sin(angle) * BULLET_SPEED,
      angle, damage, friendly, life: 0.75,
    });
  }

  #updateBullets(dt) {
    const { op, map } = this;
    for (const b of this.bullets) {
      for (let part = 0; part < 3 && b.life > 0; part++) {
        b.x += (b.vx * dt) / 3;
        b.y += (b.vy * dt) / 3;
        if (map.blocksSight(Math.floor(b.x / TILE), Math.floor(b.y / TILE))) {
          b.life = 0;
          this.#emit('spark', { x: b.x, y: b.y, angle: b.angle });
        } else if (b.friendly) {
          const e = this.enemies.find((o) => o.hp > 0 && dist(o, b) < o.radius + 3);
          if (e) {
            b.life = 0;
            this.#hurtEnemy(e, b.damage, b.angle);
          }
        } else if (dist(op, b) < op.radius + 1) {
          b.life = 0;
          this.#hurtOperator(b.damage);
        }
      }
      b.life -= dt;
    }
    this.bullets = this.bullets.filter((b) => b.life > 0);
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
      for (const e of this.enemies) {
        const d = dist(e, g);
        if (d < radius) this.#hurtEnemy(e, damage * (1 - (d / radius) * 0.5), Math.atan2(e.y - g.y, e.x - g.x));
      }
    }
    this.grenades = this.grenades.filter((g) => g.t < g.fuse);
  }

  // ---- The end ----------------------------------------------------------

  #finish(survived) {
    const { bag, op } = this;
    const kept = survived ? [...bag.pouch, ...bag.pack] : [...bag.pouch];
    const lost = survived ? [] : [...bag.pack];
    this.result = {
      survived, kept, lost, keptValue: totalValue(kept), lostValue: totalValue(lost),
      time: this.time, ...this.stats, gun: op.gun, armor: op.armor, heat: this.heat,
    };
    this.#emit(survived ? 'extracted' : 'died', { x: op.x, y: op.y });
  }
}
