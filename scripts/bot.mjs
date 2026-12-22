/** A stand-in for a person, which plays through the same `input` a keyboard and mouse fill in. */
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

export class Bot {
  /** `reaction` is in seconds, and `wobble` is how far off the aim drifts, in radians. */
  constructor(raid, { reaction = 0.35, wobble = 0.035, stay = 420 } = {}) {
    Object.assign(this, { raid, reaction, wobble, stay, path: [], goal: null, seen: 0, skip: new Set(), clock: 0 });
  }

  step(dt) {
    const { raid } = this;
    const { op, input, map } = raid;
    this.clock += dt;
    Object.assign(input, { x: 0, y: 0, firing: false, aiming: false, sprint: false, crouch: false });
    const foe = raid.enemies.filter((e) => !e.calm && e.spotted && e.lost === 0).sort((a, b) => dist(a, op) - dist(b, op))[0];
    this.seen = foe ? this.seen + dt : 0;
    if (foe) {
      this.last = { x: foe.x, y: foe.y };
      this.since = 0;
      const d = dist(foe, op);
      const off = Math.sin(this.clock * 2.3) * this.wobble * d;
      const a = Math.atan2(foe.y - op.y, foe.x - op.x);
      const ahead = d / 900;
      input.aim = { x: foe.x + foe.vx * ahead - Math.sin(a) * off, y: foe.y + foe.vy * ahead + Math.cos(a) * off };
      raid.looting = null;
      if (raid.op.mag === 0 && raid.spare() === 0 && raid.kit.gun && raid.kit.second) raid.draw(op.slot === 'gun' ? 'second' : 'gun');
      if (this.seen < this.reaction) return;
      input.aiming = d > 60;
      input.crouch = d > 120;
      if (op.aim > (d > op.stats.range * 0.5 ? 0.85 : 0.35) || d < 70) {
        input.firing = true;
        if (op.shotIn <= 0) input.pressed = 0.15;
      }
      // Backs off while there is nothing in the gun.
      if (op.reload > 0) this.walk({ x: op.x - Math.cos(a) * 60 + Math.sin(a) * 40, y: op.y - Math.sin(a) * 60 - Math.cos(a) * 40 });
      return;
    }
    this.since = (this.since ?? 99) + dt;
    if (this.since < 2.5) {
      input.aim = this.last;
      input.crouch = true;
      return;
    }
    if (op.action) return;
    const remedy = ['bandage', 'medkit'].sort((a) => (a === 'bandage') === (op.bleeding > 0) ? -1 : 1).find((id) => raid.supply(id));
    if ((op.bleeding > 0 || raid.health < 0.7) && remedy && raid.treat(remedy)) return;
    if (op.reload > 0) return;
    if (op.mag < op.stats.mag * 0.6 && raid.reload()) return;
    if (raid.looting) {
      raid.takeAll();
      raid.looting = null;
      return;
    }
    if (op.searching) return;
    if (!this.goal || (this.goal.done?.() ?? false)) this.choose();
    if (!this.goal) return;
    const near = raid.near?.spot === this.goal.spot;
    if (near) {
      if (Math.hypot(op.vx, op.vy) < 10) {
        input.use = true;
        this.skip.add(this.goal.spot);
        this.goal = { spot: null, done: () => !op.searching };
      }
      return;
    }
    this.follow();
  }

  choose() {
    const { raid } = this;
    const { op, map } = raid;
    const leaving = raid.time > this.stay || (raid.health < 0.5 && raid.supply('medkit') === 0) || (raid.spare() === 0 && op.mag < op.stats.mag / 2);
    const spots = leaving ? [] : [...raid.bodies, ...map.containers.filter((s) => !map.vaultAt(s.x, s.y))].filter((s) => !this.skip.has(s) && !raid.contents.has(s));
    const spot = spots.sort((a, b) => dist(a, op) - dist(b, op))[0] ?? [...raid.exits].sort((a, b) => dist(a, op) - dist(b, op))[0];
    this.goal = { spot };
    this.path = map.path(op.x, op.y, spot.x, spot.y) ?? [];
    this.tried = 0;
  }

  follow() {
    const { raid, path } = this;
    const { op, input } = raid;
    if (raid.exits.some((e) => dist(e, op) < 18) && raid.exits.includes(this.goal.spot)) return;
    while (path.length && dist(path[0], op) < 7) path.shift();
    const next = path[0] ?? this.goal.spot;
    if (!next) return;
    this.tried += 1;
    if (this.tried > 4000 || (!path.length && this.tried > 200 && !raid.exits.includes(next))) {
      this.skip.add(this.goal.spot);
      this.goal = null;
      return;
    }
    input.aim = { x: op.x + (next.x - op.x) * 5, y: op.y + (next.y - op.y) * 5 };
    this.walk(next);
    input.sprint = !raid.map.placeAt(op.x, op.y);
  }

  walk(to) {
    const { op, input } = this.raid;
    const d = dist(to, op) || 1;
    input.x = (to.x - op.x) / d;
    input.y = (to.y - op.y) / d;
  }
}

/** Plays a whole raid. */
export function playOut(raid, options, each = () => {}) {
  const bot = new Bot(raid, options);
  while (!raid.result && raid.time < 1900) {
    bot.step(1 / 30);
    raid.step(1 / 30);
    each(raid);
    raid.events.length = 0;
  }
  return raid;
}
