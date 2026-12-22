import { EXTRACT_TIME, OPERATOR, RARITIES, TILE } from './config.js';
import { CELL_H, CELL_W, COLS, FLOOR, MAP_H, MAP_W, ROWS, WALL } from './map.js';
import { FLOORS, WALLS, canvas, glow, makeCrates, makeGuns, makeIcons, makePeople, makeProps } from './sprites.js';

const WALL_UP = 14;
const LIGHT_SCALE = 3;
const AMBIENT = '#5a728c';
const hash = (x, y) => {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - Math.floor(n);
};

const SIGNS = {
  arcade: ['PLAY', '#ff4d5e'], bar: ['BAR', '#ff8b45'], market: ['OPEN', '#58e08a'], lab: ['LAB', '#3ff0dc'],
  garage: ['PARK', '#45b6ff'], alley: ['HOTEL', '#ff5fa8'], lounge: ['LOUNGE', '#ffe14d'], plaza: ['EXIT 9', '#3ff0dc'],
};

/** Draws a raid. Reads the raid, never changes it. */
export class Renderer {
  constructor(view) {
    this.view = view;
    this.ctx = view.getContext('2d');
    this.scene = canvas(1, 1);
    this.light = canvas(1, 1);
    this.people = makePeople();
    this.guns = makeGuns();
    this.icons = makeIcons();
    this.props = makeProps();
    this.crates = makeCrates();
    this.cam = { x: 0, y: 0 };
    this.calm = false;
    this.resize();
  }

  resize() {
    const box = this.view.getBoundingClientRect();
    const dpr = Math.min(3, window.devicePixelRatio || 1);
    this.view.width = Math.max(1, Math.round(box.width * dpr));
    this.view.height = Math.max(1, Math.round(box.height * dpr));
    this.zoom = Math.max(1, Math.round(Math.sqrt(this.view.width * this.view.height) / 330));
    this.w = Math.ceil(this.view.width / this.zoom) + 1;
    this.h = Math.ceil(this.view.height / this.zoom) + 1;
    this.scene.width = this.w;
    this.scene.height = this.h;
    this.light.width = Math.ceil(this.w / LIGHT_SCALE);
    this.light.height = Math.ceil(this.h / LIGHT_SCALE);
    this.dpr = dpr;
  }

  begin(raid) {
    this.raid = raid;
    this.particles = [];
    this.texts = [];
    this.flashes = [];
    this.casings = [];
    this.marks = [];
    this.beam = null;
    this.shake = 0;
    this.recoil = 0;
    this.cam = { x: raid.op.x, y: raid.op.y };
    this.revealed = new Set([raid.map.start.id]);
    this.#paintFloor(raid.map);
    this.#placeLights(raid.map);
  }

  // ---- Things that only need drawing once per raid ------------------------

  #paintFloor(map) {
    this.floor = canvas(MAP_W * TILE, MAP_H * TILE);
    const g = this.floor.getContext('2d');
    for (let ty = 0; ty < MAP_H; ty++) {
      for (let tx = 0; tx < MAP_W; tx++) {
        const cell = map.cellAt((tx + 0.5) * TILE, (ty + 0.5) * TILE);
        const [base, seam, speck] = FLOORS[cell.kind];
        const x = tx * TILE;
        const y = ty * TILE;
        g.fillStyle = base;
        g.fillRect(x, y, TILE, TILE);
        g.fillStyle = seam;
        if (cell.kind === 'bar') {
          for (let i = 0; i < 4; i++) g.fillRect(x, y + i * 4 + 3, TILE, 1);
          g.fillRect(x + ((ty * 7 + tx * 3) % 16), y, 1, 4);
        } else if (cell.kind === 'arcade') {
          if ((tx + ty) % 2) g.fillRect(x, y, TILE, TILE);
          g.fillStyle = ['#ff5fa8', '#3ff0dc', '#ffe14d'][(tx * 5 + ty * 3) % 3];
          g.globalAlpha = 0.55;
          g.fillRect(x + ((tx * 11 + ty * 5) % 12) + 1, y + ((tx * 3 + ty * 7) % 12) + 1, 3, 1);
          g.globalAlpha = 1;
        } else if (cell.kind === 'lounge') {
          g.fillStyle = speck;
          g.fillRect(x + 7, y + 3, 2, 10);
          g.fillRect(x + 3, y + 7, 10, 2);
          g.fillStyle = seam;
          g.fillRect(x + 6, y + 6, 4, 4);
        } else if (cell.outdoor || cell.kind === 'garage') {
          if (hash(tx, ty) > 0.8) g.fillRect(x + 2, y + 9, 9, 1);
          if (cell.kind === 'garage' && tx % 5 === 0) {
            g.fillStyle = '#d8b83f';
            g.fillRect(x + 7, y, 2, TILE);
          }
        } else {
          g.fillRect(x, y + 15, TILE, 1);
          g.fillRect(x + 15, y, 1, TILE);
        }
        g.fillStyle = speck;
        for (let i = 0; i < 3; i++) if (hash(tx * 3 + i, ty * 5 + i) > 0.55) g.fillRect(x + Math.floor(hash(tx + i, ty) * 15), y + Math.floor(hash(tx, ty + i) * 15), 1, 1);
        if (cell.outdoor && hash(tx * 2, ty * 9) > 0.86) {
          g.fillStyle = '#5d8296';
          g.globalAlpha = 0.45;
          g.fillRect(x + 1, y + 5, 14, 6);
          g.fillRect(x + 3, y + 4, 9, 8);
          g.globalAlpha = 1;
        }
        // Contact shadows where the floor meets something solid.
        g.fillStyle = '#05080e';
        if (map.at(tx, ty) === FLOOR || map.at(tx, ty) > WALL) {
          g.globalAlpha = 0.35;
          if (map.at(tx, ty - 1) === WALL) g.fillRect(x, y, TILE, 5);
          if (map.at(tx - 1, ty) === WALL) g.fillRect(x, y, 3, TILE);
          g.globalAlpha = 1;
        }
      }
    }
    for (const exit of map.exits) {
      g.save();
      g.translate(exit.x, exit.y);
      g.strokeStyle = '#58e08a';
      g.lineWidth = 2;
      g.strokeRect(-21, -15, 42, 30);
      g.fillStyle = '#58e08a';
      for (let i = -1; i < 2; i++) {
        g.fillRect(i * 11 - 3, -4, 3, 8);
        g.fillRect(i * 11, -2, 3, 4);
      }
      g.restore();
    }
  }

  #placeLights(map) {
    this.lights = [];
    this.signs = [];
    for (const p of map.props) {
      const art = this.props[p.kind];
      p.art = art[p.variant % art.length];
      for (const [x, y, r, colour] of p.art.lights) this.lights.push({ x: p.x * TILE + x, y: p.y * TILE + y, r, colour, flicker: 0.06, phase: p.x });
    }
    for (const cell of map.cells) {
      const [text, colour] = SIGNS[cell.kind];
      const y = cell.r * CELL_H;
      // Hang the sign on the longest clear stretch of the room's back wall.
      let best = null;
      for (let x = cell.c * CELL_W + 1; x < cell.c * CELL_W + CELL_W - 3; x++) {
        if ([0, 1, 2, 3].every((i) => map.at(x + i, y) === WALL && map.at(x + i, y + 1) !== WALL) && (!best || hash(x, y) > hash(best, y))) best = x;
      }
      if (best !== null) {
        const broken = hash(best, y + 3) > 0.7;
        this.signs.push({ text, colour, x: (best + 2) * TILE, y: y * TILE + 9, broken });
        this.lights.push({ x: (best + 2) * TILE, y: y * TILE + 26, r: 92, colour, flicker: broken ? 0.7 : 0.05, phase: best });
      }
      for (const [dx, dy] of [[4, 4], [11, 7]]) {
        this.lights.push({ x: (cell.c * CELL_W + dx) * TILE, y: (cell.r * CELL_H + dy) * TILE, r: 74, colour: cell.outdoor ? '#5a86b8' : cell.kind === 'lab' ? '#b4f4ee' : '#c98f5a', flicker: 0.03, phase: dx });
      }
    }
    for (const exit of map.exits) this.lights.push({ x: exit.x, y: exit.y, r: 70, colour: '#58e08a', flicker: 0.25, phase: 0 });
  }

  // ---- Reactions to what happened in the raid ----------------------------

  react(e) {
    const add = (n, make) => {
      for (let i = 0; i < n; i++) this.particles.push(make());
    };
    const spray = (colours, speed, life, { angle = null, arc = Math.PI, size = 1, gravity = 0, up = 0 } = {}) => () => {
      const a = angle === null ? Math.random() * Math.PI * 2 : angle + (Math.random() - 0.5) * arc;
      const v = speed * (0.3 + Math.random() * 0.7);
      return { x: e.x, y: e.y - 6, vx: Math.cos(a) * v, vy: Math.sin(a) * v - up, life, max: life, colour: colours[Math.floor(Math.random() * colours.length)], size, gravity };
    };
    if (e.type === 'shot') {
      this.flashes.push({ x: e.x + Math.cos(e.angle) * 15, y: e.y - 6 + Math.sin(e.angle) * 15, angle: e.angle, life: 0.05, max: 0.05, colour: e.friendly ? '#ffe9a8' : e.gun === 'drone' ? '#ff4d5e' : '#ffb36b' });
      if (e.friendly) {
        this.recoil = 1;
        this.#shakeBy(e.gun === 'shotgun' ? 2.2 : 0.7);
        this.casings.push({ x: e.x, y: e.y, vx: -Math.sin(e.angle) * 30 + Math.random() * 20 - 10, vy: -20, z: 8, vz: 40, life: 6 });
        if (this.casings.length > 80) this.casings.shift();
      }
    }
    if (e.type === 'spark') add(5, spray(['#ffe9a8', '#ffb36b', '#fff'], 90, 0.22, { angle: e.angle + Math.PI, arc: 2 }));
    if (e.type === 'hit') {
      add(5, spray(e.metal ? ['#ffe9a8', '#a7b4bd'] : ['#ff4d5e', '#b02238'], 80, 0.35, { angle: e.angle, arc: 1.5, gravity: 140 }));
      this.#text(e.x + Math.random() * 10 - 5, e.y - 24, String(Math.round(e.amount)), '#fff', 0.5, 12);
    }
    if (e.type === 'hurt') {
      add(6, spray(['#ff4d5e', '#ff9aa0'], 70, 0.35, { gravity: 140 }));
      this.#shakeBy(2.4);
    }
    if (e.type === 'kill') {
      add(16, spray(e.kind === 'drone' ? ['#ffb36b', '#ffe9a8', '#a7b4bd'] : ['#ff4d5e', '#b02238', '#7a1428'], 110, 0.5, { gravity: 160, size: 2 }));
      if (e.kind !== 'drone') this.marks.push({ x: e.x, y: e.y + 3, r: 6 + Math.random() * 5 });
      if (e.kind === 'boss') {
        this.#text(e.x, e.y - 40, `${e.name} is down`, '#ffe14d', 2.2, 20);
        this.#shakeBy(8);
      }
    }
    if (e.type === 'boom') {
      add(46, spray(['#ffe9a8', '#ff8b45', '#ff4d5e', '#5a6673'], 210, 0.6, { size: 3 }));
      this.flashes.push({ x: e.x, y: e.y, boom: e.radius, life: 0.3, max: 0.3, colour: '#ffb36b' });
      this.marks.push({ x: e.x, y: e.y, r: 20, burnt: true });
      this.#shakeBy(9);
    }
    if (e.type === 'alert') this.#text(e.x, e.y - 26, '!', '#ffe14d', 0.7, 20);
    if (e.type === 'healed') add(14, spray(['#58e08a', '#d8ffe4'], 26, 0.8, { up: 30, size: 2 }));
    if (e.type === 'loot') {
      e.stowed.forEach(({ item, where }, i) => {
        if (item.rarity === 'legendary') return;
        const colour = RARITIES[item.rarity].color;
        add(item.rarity === 'common' ? 4 : 12, spray([colour, '#fff'], 60, 0.6, { up: 40, gravity: 90 }));
        const note = where === 'pouch' ? ' to pouch' : where === 'left' ? ' left behind' : '';
        this.#text(e.x, e.y - 22 - i * 13, item.name + note, colour, 1.7, item.rarity === 'common' ? 13 : 15, item.icon, i * 0.18);
      });
    }
    if (e.type === 'legendary') {
      this.beam = { x: e.x, y: e.y, t: 0 };
      add(80, spray(['#ffc933', '#fff3c4', '#ff8b45'], 170, 1.6, { up: 70, gravity: 120, size: 2 }));
      this.#shakeBy(7);
    }
    if (e.type === 'extracted') add(40, spray(['#58e08a', '#d8ffe4'], 90, 1, { up: 60, size: 2 }));
    if (e.type === 'died') {
      add(40, spray(['#ff4d5e', '#b02238'], 110, 0.9, { gravity: 120, size: 2 }));
      this.#shakeBy(6);
    }
    if (e.type === 'room') this.revealed.add(e.cell.id);
  }

  #shakeBy(amount) {
    if (!this.calm) this.shake = Math.min(10, Math.max(this.shake, amount));
  }

  #text(x, y, text, colour, life, size, icon = null, wait = 0) {
    this.texts.push({ x, y, text, colour, life, max: life, size, icon, wait });
  }

  // ---- Every frame ---------------------------------------------------------

  draw(dt, now) {
    const { raid, scene, cam } = this;
    const { op } = raid;
    const lead = this.beam && this.beam.t < 2.4 ? 0 : 26;
    const k = 1 - Math.exp(-dt * 4);
    cam.x += (op.x + Math.cos(op.angle) * lead - cam.x) * k;
    cam.y += (op.y - 6 + Math.sin(op.angle) * lead - cam.y) * k;
    // Let the view run past the map's edge so panels never cover the operator.
    const clamp = (v, near, size) => Math.max(near, Math.min(size - near, v));
    cam.x = clamp(cam.x, this.w * 0.33, MAP_W * TILE);
    cam.y = clamp(cam.y, this.h * 0.27, MAP_H * TILE);
    this.shake *= Math.exp(-dt * 9);
    const ox = Math.round(cam.x - this.w / 2 + (Math.random() - 0.5) * this.shake * 2);
    const oy = Math.round(cam.y - this.h / 2 + (Math.random() - 0.5) * this.shake * 2);
    this.ox = ox;
    this.oy = oy;

    this.#age(dt);
    const g = scene.getContext('2d');
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.fillStyle = '#070b12';
    g.fillRect(0, 0, this.w, this.h);
    g.translate(-ox, -oy);
    g.drawImage(this.floor, 0, 0);
    this.#ground(g, now);
    this.#sorted(g, now);
    this.#bullets(g);
    this.#lighting(g, now);
    this.#bright(g, now);

    const out = this.ctx;
    out.imageSmoothingEnabled = false;
    out.setTransform(1, 0, 0, 1, 0, 0);
    out.drawImage(scene, 0, 0, this.w * this.zoom, this.h * this.zoom);
    this.#labels(out);
  }

  #age(dt) {
    this.recoil *= Math.exp(-dt * 18);
    for (const p of this.particles) {
      p.life -= dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= 1 - dt * 2.5;
      p.vy *= 1 - dt * 2.5;
    }
    this.particles = this.particles.filter((p) => p.life > 0);
    for (const t of this.texts) {
      if ((t.wait -= dt) > 0) continue;
      t.life -= dt;
      t.y -= dt * 12;
    }
    this.texts = this.texts.filter((t) => t.life > 0);
    for (const f of this.flashes) f.life -= dt;
    this.flashes = this.flashes.filter((f) => f.life > 0);
    for (const c of this.casings) {
      c.life -= dt;
      if (c.z <= 0) continue;
      c.x += c.vx * dt;
      c.y += c.vy * dt;
      c.z += c.vz * dt;
      c.vz -= 220 * dt;
    }
    this.casings = this.casings.filter((c) => c.life > 0);
    if (this.beam) this.beam.t += dt;
    if (this.beam?.t > 5) this.beam = null;
  }

  #ground(g, now) {
    for (const m of this.marks) {
      g.fillStyle = m.burnt ? '#0a0d1499' : '#5e142499';
      g.beginPath();
      g.ellipse(m.x, m.y, m.r, m.r * 0.55, 0, 0, 7);
      g.fill();
    }
    g.fillStyle = '#d9a63c';
    for (const c of this.casings) g.fillRect(Math.round(c.x), Math.round(c.y - Math.max(0, c.z)), 2, 1);
    for (const body of this.raid.lootables) {
      if (!body.corpse || body.kind === 'drone') continue;
      const art = this.people[body.kind].front;
      g.save();
      g.translate(Math.round(body.x), Math.round(body.y));
      g.rotate(body.flip ? Math.PI / 2 : -Math.PI / 2);
      g.globalAlpha = body.opened ? 0.55 : 0.9;
      g.drawImage(art, -art.width / 2, -art.height / 2);
      g.restore();
    }
    // Rings on the floor of each exit, faster while someone is leaving.
    const { op } = this.raid;
    for (const exit of this.raid.map.exits) {
      const live = op.extract > 0 && op.exit === exit;
      const t = (now * (live ? 1.6 : 0.5)) % 1;
      g.strokeStyle = '#8affb8';
      g.globalAlpha = 1 - t;
      g.lineWidth = 1;
      g.strokeRect(exit.x - 21 - t * 10, exit.y - 15 - t * 7, 42 + t * 20, 30 + t * 14);
      g.globalAlpha = 1;
    }
  }

  /** Draws everything that stands up, back to front. */
  #sorted(g, now) {
    const { map, op, enemies } = this.raid;
    const list = [];
    const x0 = Math.max(0, Math.floor(this.ox / TILE));
    const x1 = Math.min(MAP_W - 1, Math.floor((this.ox + this.w) / TILE));
    const y0 = Math.max(0, Math.floor(this.oy / TILE));
    const y1 = Math.min(MAP_H - 1, Math.floor((this.oy + this.h + WALL_UP) / TILE));
    for (let ty = y0; ty <= y1; ty++) list.push({ y: (ty + 1) * TILE - 0.5, draw: () => this.#wallRow(g, ty, x0, x1) });
    for (const p of map.props) {
      list.push({ y: (p.y + p.h) * TILE, draw: () => {
        g.fillStyle = '#05080e66';
        g.fillRect(p.x * TILE + 2, (p.y + p.h) * TILE - 2, p.w * TILE - 1, 4);
        g.drawImage(p.art.image, p.x * TILE, p.y * TILE - p.art.up);
      } });
    }
    for (const c of map.crates) {
      list.push({ y: c.ty * TILE + 15, draw: () => {
        g.fillStyle = '#05080e66';
        g.fillRect(c.tx * TILE, c.ty * TILE + 13, 17, 4);
        g.drawImage(c.opened ? this.crates.open : this.crates.closed, c.tx * TILE - 1, c.ty * TILE - 6);
      } });
    }
    for (const e of enemies) list.push({ y: e.y + 6, draw: () => this.#person(g, e, this.people[e.kind], this.guns[e.kind], now) });
    if (op.hp > 0) list.push({ y: op.y + 6, draw: () => this.#person(g, op, this.people.operator, this.guns[op.gun], now) });
    list.sort((a, b) => a.y - b.y);
    for (const item of list) item.draw();
  }

  #wallRow(g, ty, x0, x1) {
    const { map } = this.raid;
    for (let tx = x0; tx <= x1; tx++) {
      if (map.at(tx, ty) !== WALL) continue;
      const below = map.at(tx, ty + 1);
      const face = ty + 1 < MAP_H && below !== WALL;
      const cell = map.cellAt((tx + 0.5) * TILE, (ty + 1.5) * TILE);
      const [light, dark] = WALLS[cell.kind];
      const x = tx * TILE;
      const y = ty * TILE;
      g.fillStyle = '#161d29';
      g.fillRect(x, y - WALL_UP, TILE, TILE);
      g.fillStyle = '#26313f';
      if (map.at(tx, ty - 1) !== WALL) g.fillRect(x, y - WALL_UP, TILE, 2);
      if (map.at(tx - 1, ty) !== WALL) g.fillRect(x, y - WALL_UP, 2, TILE);
      if (map.at(tx + 1, ty) !== WALL) g.fillRect(x + 14, y - WALL_UP, 2, TILE);
      if (!face) {
        g.fillStyle = '#161d29';
        g.fillRect(x, y + 2, TILE, WALL_UP);
        continue;
      }
      g.fillStyle = light;
      g.fillRect(x, y + 2, TILE, WALL_UP);
      g.fillStyle = '#ffffff2e';
      g.fillRect(x, y + 2, TILE, 1);
      g.fillStyle = dark;
      g.fillRect(x, y + 11, TILE, 5);
      if (cell.kind === 'alley' || cell.kind === 'garage' || cell.kind === 'plaza') {
        g.fillRect(x, y + 6, TILE, 1);
        g.fillRect(x + ((ty + tx) % 2 ? 4 : 11), y + 3, 1, 3);
        g.fillRect(x + ((ty + tx) % 2 ? 11 : 4), y + 7, 1, 4);
      } else if (cell.kind === 'lab') {
        g.fillRect(x + 15, y + 3, 1, 8);
      } else if (tx % 2) {
        g.fillRect(x, y + 3, 1, 8);
      }
    }
    for (const s of this.signs) if (s.y - 9 === ty * TILE) this.#sign(g, s);
  }

  #sign(g, s) {
    g.font = '700 10px "Chakra Petch", sans-serif';
    g.textAlign = 'center';
    g.textBaseline = 'middle';
    const w = Math.ceil(g.measureText(s.text).width) + 8;
    g.fillStyle = '#0a0d14';
    g.fillRect(Math.round(s.x - w / 2), s.y - 8, w, 13);
    g.fillStyle = s.colour;
    g.fillText(s.text, s.x, s.y - 1);
  }

  #person(g, who, art, gun, now) {
    const back = Math.sin(who.angle) < -0.45;
    const left = Math.cos(who.angle) < 0;
    const moving = Math.hypot(who.vx, who.vy) > 4;
    const pose = moving ? Math.floor(who.walk / 6) % 4 : 0;
    const fly = who.type?.flies;
    const bob = fly ? -10 + Math.sin(now * 5 + who.maxHp + who.x * 0.01) * 2 : moving && pose % 2 ? -1 : 0;
    const x = Math.round(who.x);
    const y = Math.round(who.y);
    const hit = who.flash > 0 || who.hurt > 0.17;
    const body = back ? (hit ? art.backHit : art.back) : hit ? art.frontHit : art.front;

    g.fillStyle = '#05080e80';
    g.beginPath();
    g.ellipse(x, y + 6, body.width * 0.42, 3.5, 0, 0, 7);
    g.fill();
    if (art.legs) {
      const l = art.legs[pose];
      g.drawImage(l, Math.round(x - l.width / 2), y);
    }
    const top = y - body.height + 3 + bob;
    const drawGun = () => {
      if (!gun) return;
      const kick = who === this.raid.op ? this.recoil * 2.5 : 0;
      const swing = who.kind === 'rusher' && who.shotIn > 0.45 ? 1.3 : 0;
      g.save();
      g.translate(x + Math.cos(who.angle) * (3 - kick), y - 5 + bob + Math.sin(who.angle) * (2 - kick));
      g.rotate(who.angle + (left ? -swing : swing));
      if (left) g.scale(1, -1);
      g.drawImage(gun, -3, -3);
      g.restore();
    };
    if (back) drawGun();
    g.save();
    g.translate(x, top);
    if (left && !fly) g.scale(-1, 1);
    g.drawImage(body, -Math.round(body.width / 2), 0);
    g.restore();
    if (!back) drawGun();
    if (fly) {
      g.fillStyle = '#cfe4ea88';
      const spin = Math.floor(now * 30) % 2 ? 7 : 4;
      g.fillRect(x - 8, top - 1, spin, 1);
      g.fillRect(x + 8 - spin, top - 1, spin, 1);
    }
  }

  #bullets(g) {
    for (const b of this.raid.bullets) {
      g.strokeStyle = b.friendly ? '#fff3c4' : '#ff7a6b';
      g.lineWidth = 1.5;
      g.beginPath();
      g.moveTo(b.x, b.y - 6);
      g.lineTo(b.x - Math.cos(b.angle) * 11, b.y - 6 - Math.sin(b.angle) * 11);
      g.stroke();
    }
    g.fillStyle = '#58e08a';
    for (const n of this.raid.grenades) {
      const k = n.t / n.fuse;
      g.fillRect(n.x - 2, n.y - 8 - Math.sin(k * Math.PI) * 26, 4, 4);
    }
  }

  // ---- Light ---------------------------------------------------------------

  #visible(l) {
    return l.x + l.r > this.ox && l.x - l.r < this.ox + this.w && l.y + l.r > this.oy && l.y - l.r < this.oy + this.h;
  }

  #strength(l, now) {
    if (!l.flicker) return 1;
    if (l.flicker > 0.5 && !this.calm) return Math.sin(now * 23 + l.phase) + Math.sin(now * 7.3 + l.phase) > 1.1 ? 0.25 : 1;
    return 1 - l.flicker * (0.5 + 0.5 * Math.sin(now * 3 + l.phase * 5)) * (this.calm ? 0.2 : 1);
  }

  #lighting(g, now) {
    const { op } = this.raid;
    const c = this.light;
    const l = c.getContext('2d');
    l.setTransform(1, 0, 0, 1, 0, 0);
    l.globalCompositeOperation = 'source-over';
    l.fillStyle = AMBIENT;
    l.fillRect(0, 0, c.width, c.height);
    l.scale(1 / LIGHT_SCALE, 1 / LIGHT_SCALE);
    l.translate(-this.ox, -this.oy);
    // Rooms nobody has entered yet stay darker.
    for (const cell of this.raid.map.cells) {
      if (this.revealed.has(cell.id)) continue;
      l.fillStyle = '#0a101ea0';
      l.fillRect(cell.c * CELL_W * TILE + 8, cell.r * CELL_H * TILE + 8, CELL_W * TILE, CELL_H * TILE);
    }
    l.globalCompositeOperation = 'lighter';
    const shine = (x, y, r, colour, a) => {
      l.globalAlpha = Math.min(1, a);
      l.drawImage(glow(colour), x - r, y - r, r * 2, r * 2);
    };
    for (const s of this.lights) if (this.#visible(s)) shine(s.x, s.y, s.r, s.colour, this.#strength(s, now) * 0.85);
    for (const f of this.flashes) shine(f.x, f.y, f.boom ? f.boom * 3 : 62, f.colour, (f.life / f.max) * (this.calm ? 0.35 : 1));
    for (const b of this.raid.bullets) shine(b.x, b.y, 14, b.friendly ? '#ffe9a8' : '#ff4d5e', 0.5);
    if (this.beam) shine(this.beam.x, this.beam.y, 170, '#ffc933', Math.min(1, 5 - this.beam.t) * 0.95);
    if (op.hp > 0) {
      shine(op.x, op.y, 58, '#c9e4ea', 0.6);
      this.#flashlight(l, op);
    }
    l.globalAlpha = 1;
    g.save();
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.globalCompositeOperation = 'multiply';
    g.imageSmoothingEnabled = true;
    g.drawImage(c, 0, 0, c.width * LIGHT_SCALE, c.height * LIGHT_SCALE);
    g.restore();
  }

  /** A cone that stops at walls and tall furniture. */
  #flashlight(l, op) {
    const { map } = this.raid;
    const reach = OPERATOR.sight;
    const half = 0.52;
    const points = [];
    for (let i = 0; i <= 40; i++) {
      const a = op.angle - half + (i / 40) * half * 2;
      const dx = Math.cos(a) * 4;
      const dy = Math.sin(a) * 4;
      let { x, y } = op;
      for (let d = 0; d < reach; d += 4) {
        x += dx;
        y += dy;
        if (map.blocksSight(Math.floor(x / TILE), Math.floor(y / TILE))) break;
      }
      points.push([x + dx * 2, y + dy * 2]);
    }
    const fade = l.createRadialGradient(op.x, op.y, 6, op.x, op.y, reach);
    fade.addColorStop(0, '#fff6dcf0');
    fade.addColorStop(0.5, '#fff0c8b0');
    fade.addColorStop(1, '#fff0c800');
    l.fillStyle = fade;
    l.globalAlpha = 1;
    l.beginPath();
    l.moveTo(op.x, op.y);
    for (const [x, y] of points) l.lineTo(x, y);
    l.fill();
  }

  /** Things that glow on their own, drawn after the darkness. */
  #bright(g, now) {
    g.globalCompositeOperation = 'lighter';
    for (const s of this.lights) {
      if (!this.#visible(s)) continue;
      g.globalAlpha = 0.13 * this.#strength(s, now);
      g.drawImage(glow(s.colour), s.x - s.r * 0.7, s.y - s.r * 0.7, s.r * 1.4, s.r * 1.4);
    }
    g.globalAlpha = 1;
    for (const s of this.signs) {
      g.globalAlpha = this.#strength({ flicker: s.broken ? 0.7 : 0.05, phase: s.x }, now) * 0.9;
      g.font = '700 10px "Chakra Petch", sans-serif';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      g.fillStyle = s.colour;
      if (!this.#hidden(s)) g.fillText(s.text, s.x, s.y - 1);
    }
    g.globalAlpha = 1;
    for (const c of this.raid.map.crates) {
      if (c.opened || !this.revealed.has(c.cell.id)) continue;
      g.globalAlpha = 0.35 + 0.2 * Math.sin(now * 4 + c.tx);
      g.drawImage(glow('#ffe14d'), c.x - 13, c.y - 14, 26, 26);
    }
    g.globalAlpha = 1;
    for (const f of this.flashes) {
      const k = f.life / f.max;
      if (f.boom) {
        g.globalAlpha = k * (this.calm ? 0.4 : 1);
        const r = f.boom * (1.5 - k * 0.6);
        g.drawImage(glow(f.colour), f.x - r, f.y - r, r * 2, r * 2);
        g.globalAlpha = 1;
        continue;
      }
      g.save();
      g.translate(f.x, f.y);
      g.rotate(f.angle);
      g.fillStyle = f.colour;
      g.fillRect(-2, -1.5, 9, 3);
      g.fillRect(-1, -4, 3, 8);
      g.fillStyle = '#fff';
      g.fillRect(-1, -1, 5, 2);
      g.restore();
    }
    for (const e of this.raid.enemies) {
      if (e.kind === 'drone') g.drawImage(glow('#ff3b52'), e.x - 9, e.y - 22, 18, 18);
    }
    if (this.beam) this.#legendaryBeam(g, now);
    g.globalCompositeOperation = 'source-over';
    for (const p of this.particles) {
      g.globalAlpha = Math.min(1, (p.life / p.max) * 1.6);
      g.fillStyle = p.colour;
      g.fillRect(Math.round(p.x), Math.round(p.y), p.size, p.size);
    }
    g.globalAlpha = 1;
    this.#rain(g, now);
    this.#bars(g);
  }

  /** True when a person or wall in front would cover a sign, so its glow is skipped. */
  #hidden(s) {
    const { op, enemies } = this.raid;
    return [op, ...enemies].some((p) => Math.abs(p.x - s.x) < 26 && p.y - s.y > 0 && p.y - s.y < 20);
  }

  #legendaryBeam(g, now) {
    const { x, y, t } = this.beam;
    const k = Math.min(1, t * 4) * Math.min(1, 5 - t);
    const w = 11 + Math.sin(now * 9) * 2;
    const fade = g.createLinearGradient(x - w, 0, x + w, 0);
    fade.addColorStop(0, '#ffc93300');
    fade.addColorStop(0.5, '#fff3c4');
    fade.addColorStop(1, '#ffc93300');
    g.globalAlpha = k;
    g.fillStyle = fade;
    g.fillRect(x - w, this.oy, w * 2, y - this.oy);
    g.translate(x, y - 8);
    const ray = g.createRadialGradient(0, 0, 8, 0, 0, 78);
    ray.addColorStop(0, '#ffc93377');
    ray.addColorStop(1, '#ffc93300');
    g.fillStyle = ray;
    for (let i = 0; i < 10; i++) {
      g.save();
      g.rotate(now * 0.6 + (i * Math.PI) / 5);
      g.beginPath();
      g.moveTo(0, 0);
      g.lineTo(78, -9);
      g.lineTo(78, 9);
      g.fill();
      g.restore();
    }
    g.translate(-x, -(y - 8));
    g.globalAlpha = 1;
  }

  #rain(g, now) {
    g.strokeStyle = '#a9d4e866';
    g.lineWidth = 1;
    for (const cell of this.raid.map.cells) {
      if (!cell.outdoor) continue;
      const x0 = cell.c * CELL_W * TILE + 16;
      const y0 = cell.r * CELL_H * TILE + 16;
      const w = (CELL_W - 1) * TILE;
      const h = (CELL_H - 1) * TILE;
      if (x0 > this.ox + this.w || x0 + w < this.ox || y0 > this.oy + this.h || y0 + h < this.oy) continue;
      g.beginPath();
      for (let i = 0; i < 70; i++) {
        const t = (now * (1.6 + hash(i, 1)) + hash(i, 2)) % 1;
        const x = x0 + hash(i, 3) * w;
        const y = y0 + hash(i, 4) * h;
        const fall = (1 - t) * 60;
        if (y - fall - 7 < y0 - 14) continue;
        g.moveTo(x + fall * 0.15, y - fall);
        g.lineTo(x + fall * 0.15 + 1, y - fall - 7);
        if (t > 0.9) g.rect(x - 1, y, 3, 1);
      }
      g.stroke();
    }
  }

  #bars(g) {
    const { op, enemies } = this.raid;
    const bar = (x, y, w, k, colour) => {
      g.fillStyle = '#0a0d14';
      g.fillRect(Math.round(x - w / 2) - 1, Math.round(y) - 1, w + 2, 4);
      g.fillStyle = colour;
      g.fillRect(Math.round(x - w / 2), Math.round(y), Math.max(1, Math.round(w * k)), 2);
    };
    for (const e of enemies) if (e.hp < e.maxHp) bar(e.x, e.y - (e.kind === 'boss' ? 26 : 22), e.kind === 'boss' ? 30 : 14, e.hp / e.maxHp, '#ff4d5e');
    if (op.hp <= 0) return;
    if (op.search > 0) bar(op.x, op.y - 25, 20, op.search / op.searchTotal, '#ffe14d');
    if (op.extract > 0) bar(op.x, op.y - 25, 26, op.extract / EXTRACT_TIME, '#58e08a');
    if (op.heal > 0) bar(op.x, op.y - 25, 20, 1 - op.heal / OPERATOR.medkitTime, '#58e08a');
    if (op.reload > 0) bar(op.x, op.y - 21, 16, 1 - op.reload / 2, '#c9d5db');
  }

  /** Text is drawn at full resolution so it stays sharp. */
  #labels(out) {
    out.textAlign = 'left';
    out.textBaseline = 'middle';
    for (const t of this.texts) {
      if (t.wait > 0) continue;
      const size = t.size * this.dpr;
      const x = (t.x - this.ox) * this.zoom;
      const y = (t.y - this.oy) * this.zoom;
      out.globalAlpha = Math.min(1, (t.life / t.max) * 2.5);
      out.font = `700 ${size}px "Chakra Petch", sans-serif`;
      const wide = out.measureText(t.text).width;
      const icon = t.icon ? this.icons[t.icon] : null;
      const iw = icon ? size * 1.4 : 0;
      const left = Math.max(8, Math.min(this.view.width - wide - iw - 8, x - (wide + iw) / 2));
      if (icon) out.drawImage(icon, left, y - size * 0.65, size * 1.25, (size * 1.25 * icon.height) / icon.width);
      out.lineWidth = size * 0.28;
      out.lineJoin = 'round';
      out.strokeStyle = '#0a0d14';
      out.strokeText(t.text, left + iw, y);
      out.fillStyle = t.colour;
      out.fillText(t.text, left + iw, y);
    }
    out.globalAlpha = 1;
  }

  /** A small plan of the zone for the corner of the screen. */
  drawMap(view) {
    const g = view.getContext('2d');
    const { map, op } = this.raid;
    const w = view.width / COLS;
    const h = view.height / ROWS;
    g.clearRect(0, 0, view.width, view.height);
    for (const cell of map.cells) {
      const known = this.revealed.has(cell.id);
      g.fillStyle = known ? '#3d6470' : '#1b2a36';
      g.fillRect(cell.c * w + 2, cell.r * h + 2, w - 4, h - 4);
      for (const id of cell.links) {
        if (!known) continue;
        const o = map.cells[id];
        g.fillRect((cell.c + o.c + 1) * 0.5 * w - (o.c === cell.c ? 3 : 4), (cell.r + o.r + 1) * 0.5 * h - (o.r === cell.r ? 3 : 4), o.c === cell.c ? 6 : 8, o.r === cell.r ? 6 : 8);
      }
      if (cell.exit) {
        g.fillStyle = '#58e08a';
        g.fillRect((cell.c + 0.5) * w - 4, (cell.r + 0.5) * h - 4, 8, 8);
      }
    }
    g.fillStyle = '#ffffff';
    g.beginPath();
    g.arc((op.x / TILE / CELL_W) * w, (op.y / TILE / CELL_H) * h, 4, 0, 7);
    g.fill();
  }
}
