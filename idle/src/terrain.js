import { TILE } from './config.js';
import { GROUND, LOW, MAP_H, MAP_W, WALL, WINDOW, riverX, roadY } from './map.js';
import { makeRng } from './rng.js';

/** The still parts of the valley, painted once into big squares and then reused. */
const CHUNK = 320;
const SCALE = 2;

const MUD = ['#3b382b', '#35332a', '#413c2d'];
const hash = (x, y) => {
  const n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return n - Math.floor(n);
};

function sheet(w, h, scale = SCALE) {
  const canvas = document.createElement('canvas');
  canvas.width = Math.ceil(w * scale);
  canvas.height = Math.ceil(h * scale);
  const c = canvas.getContext('2d');
  c.scale(scale, scale);
  return [canvas, c];
}

export class Terrain {
  #chunks = new Map();

  constructor(map) {
    this.map = map;
    this.trees = Array.from({ length: 6 }, (_, i) => paintTree(i));
    this.bushes = Array.from({ length: 4 }, (_, i) => paintBush(i));
    this.roofs = map.buildings.map((b) => paintRoof(b));
    this.grain = paintGrain();
  }

  /** Draws the ground under a view given in world units. Paints at most `budget` new squares. */
  draw(c, view, budget = 3) {
    for (let cy = Math.max(0, Math.floor(view.y / CHUNK)); cy * CHUNK < Math.min(view.y + view.h, MAP_H * TILE); cy++) {
      for (let cx = Math.max(0, Math.floor(view.x / CHUNK)); cx * CHUNK < Math.min(view.x + view.w, MAP_W * TILE); cx++) {
        const key = cy * 100 + cx;
        let chunk = this.#chunks.get(key);
        if (!chunk && budget-- > 0) this.#chunks.set(key, (chunk = this.#paint(cx * CHUNK, cy * CHUNK)));
        if (chunk) c.drawImage(chunk, cx * CHUNK, cy * CHUNK, CHUNK + 0.5, CHUNK + 0.5);
      }
    }
  }

  /** Paints every square that isn't ready yet, one per call. Returns false when done. */
  warm() {
    for (let i = 0; i < Math.ceil((MAP_H * TILE) / CHUNK); i++) {
      for (let j = 0; j < Math.ceil((MAP_W * TILE) / CHUNK); j++) {
        if (this.#chunks.has(i * 100 + j)) continue;
        this.#chunks.set(i * 100 + j, this.#paint(j * CHUNK, i * CHUNK));
        return true;
      }
    }
    return false;
  }

  #paint(x0, y0) {
    const { map } = this;
    const [canvas, c] = sheet(CHUNK, CHUNK);
    c.translate(-x0, -y0);
    const rng = makeRng(x0 * 31 + y0 * 17 + 5);
    const pad = 3;
    const tx0 = Math.floor(x0 / TILE) - pad;
    const ty0 = Math.floor(y0 / TILE) - pad;
    const tx1 = tx0 + CHUNK / TILE + pad * 2;
    const ty1 = ty0 + CHUNK / TILE + pad * 2;
    const each = (fn) => {
      for (let y = Math.max(0, ty0); y < Math.min(MAP_H, ty1); y++) for (let x = Math.max(0, tx0); x < Math.min(MAP_W, tx1); x++) fn(x, y, map.ground[y * MAP_W + x], map.at(x, y));
    };
    const blob = (x, y, r, color) => {
      c.fillStyle = color;
      c.beginPath();
      c.ellipse(x, y, r, r * (0.7 + hash(x, y) * 0.5), hash(y, x) * 3, 0, 7);
      c.fill();
    };

    // Wild ground: patchy, wet and half dead.
    c.fillStyle = '#33362a';
    c.fillRect(x0, y0, CHUNK, CHUNK);
    each((x, y) => {
      const h = hash(x, y);
      const t = Math.sin(x * 0.21 + y * 0.13) + Math.sin(y * 0.29 - x * 0.07);
      c.globalAlpha = 0.45;
      blob((x + h) * TILE, (y + hash(y, x)) * TILE, 13 + h * 12, t > 0.7 ? '#3f3a2c' : t < -0.7 ? '#2b3226' : h > 0.6 ? '#383c2c' : '#30332a');
    });
    c.globalAlpha = 1;
    for (let i = 0; i < 1500; i++) {
      const x = x0 + rng.next() * CHUNK;
      const y = y0 + rng.next() * CHUNK;
      const l = rng.range(1.5, 4.5);
      c.strokeStyle = rng.pick(['rgba(118,116,78,.28)', 'rgba(78,88,58,.35)', 'rgba(20,22,16,.4)', 'rgba(139,120,78,.2)']);
      c.lineWidth = 0.6;
      c.beginPath();
      c.moveTo(x, y);
      c.lineTo(x + rng.range(-1.6, 1.6), y - l);
      c.stroke();
    }

    // Made ground: each tile spills a little over its edges.
    const layers = [
      [GROUND.mud, () => MUD[0], 13], [GROUND.dirt, (h) => (h > 0.5 ? '#474031' : '#423c2f'), 12.5], [GROUND.concrete, (h) => (h > 0.5 ? '#4a4b46' : '#464742'), 11.5],
    ];
    for (const [kind, color, r] of layers) {
      each((x, y, g) => {
        if (g !== kind) return;
        const h = hash(x, y);
        c.fillStyle = color(h);
        c.fillRect(x * TILE - 0.5, y * TILE - 0.5, TILE + 1, TILE + 1);
        // Ragged little lumps hide the square edges.
        for (let k = 0; k < 7; k++) blob((x + hash(x + k, y)) * TILE, (y + hash(y, x + k)) * TILE, r * (0.2 + hash(k, x * y) * 0.5), color(hash(k + x, y)));
      });
    }
    this.#river(c, y0);
    this.#road(c, x0, y0, rng);
    each((x, y, g) => {
      const px = x * TILE;
      const py = y * TILE;
      const h = hash(x, y);
      if (g === GROUND.boards || g === GROUND.tiles) {
        const indoor = g === GROUND.boards;
        c.fillStyle = indoor ? (h > 0.5 ? '#4d3f2f' : '#483b2d') : h > 0.5 ? '#5b5f59' : '#555953';
        c.fillRect(px, py, TILE, TILE);
        c.strokeStyle = 'rgba(15,14,11,.45)';
        c.lineWidth = 0.6;
        c.beginPath();
        if (indoor) for (let i = 0; i <= 3; i++) { c.moveTo(px, py + i * 5.33); c.lineTo(px + TILE, py + i * 5.33); }
        else c.rect(px, py, 8, 8), c.rect(px + 8, py + 8, 8, 8);
        c.stroke();
      }
      if (g === GROUND.bridge) {
        c.fillStyle = h > 0.5 ? '#564a39' : '#4e4434';
        c.fillRect(px, py, TILE, TILE);
        c.fillStyle = 'rgba(12,11,8,.55)';
        for (let i = 0; i < 4; i++) c.fillRect(px + i * 4, py, 0.7, TILE);
      }
      if (g === GROUND.concrete && h > 0.62) {
        c.strokeStyle = 'rgba(20,20,17,.4)';
        c.lineWidth = 0.7;
        c.beginPath();
        c.moveTo(px, py + h * 12);
        c.lineTo(px + 7, py + 8);
        c.lineTo(px + 16, py + hash(y, x) * 16);
        c.stroke();
      }
    });
    // Stains, puddles, litter.
    each((x, y, g, t) => {
      const h = hash(x * 3.1, y * 1.7);
      if (t !== 0 || g === GROUND.water) return;
      const px = (x + 0.5) * TILE;
      const py = (y + 0.5) * TILE;
      if (h > 0.982 && (g === GROUND.concrete || g === GROUND.road || g === GROUND.dirt)) {
        for (let k = 0; k < 6; k++) blob(px + (hash(x + k, y) - 0.5) * 15, py + (hash(y, x + k) - 0.5) * 9, 3 + hash(k, x) * 5, 'rgb(44,49,50)');
        c.strokeStyle = 'rgba(170,184,188,.2)';
        c.lineWidth = 0.8;
        c.beginPath();
        c.ellipse(px - 2, py - 2, 6, 3, 0.3, 3, 5.4);
        c.stroke();
      } else if (h > 0.95) for (let k = 0; k < 4; k++) blob(px + (hash(x + k, y) - 0.5) * 12, py + (hash(y, x + k) - 0.5) * 12, 2 + hash(k, y) * 5, 'rgba(18,17,13,.13)');
      else if (h < 0.05 && g !== GROUND.grass) {
        c.fillStyle = h < 0.025 ? 'rgba(176,168,145,.5)' : 'rgba(115,58,38,.5)';
        c.fillRect(px + h * 90, py - h * 60, 3, 1.8);
      } else if (h < 0.03) blob(px, py, 2.4, '#4f5049');
    });

    // Shadows go down before anything that casts them.
    c.fillStyle = 'rgba(0,0,0,.38)';
    each((x, y, g, t) => {
      if (t === WALL) c.fillRect(x * TILE + 3, y * TILE + 4, TILE + 3, TILE + 4);
    });
    for (const o of map.props) if (near(o.x * TILE, o.y * TILE, 130, x0, y0)) prop(c, o);
    for (const o of map.containers) if (near(o.x, o.y, 40, x0, y0)) container(c, o);
    each((x, y, g, t) => {
      if (t === WALL || t === WINDOW) wall(c, map, x, y, t);
    });
    for (const o of map.trees) if (near(o.x, o.y, 60, x0, y0)) trunk(c, o);
    // Overall grime.
    c.globalAlpha = 0.5;
    c.drawImage(this.grain, x0, y0, CHUNK, CHUNK);
    // Overcast daylight.
    c.globalAlpha = 0.34;
    c.globalCompositeOperation = 'color-dodge';
    c.fillStyle = '#8d8c80';
    c.fillRect(x0, y0, CHUNK, CHUNK);
    c.globalAlpha = 0.3;
    c.globalCompositeOperation = 'saturation';
    c.fillStyle = '#808080';
    c.fillRect(x0, y0, CHUNK, CHUNK);
    return canvas;
  }

  #river(c, y0) {
    const smooth = (extra, color) => {
      c.fillStyle = color;
      c.save();
      c.beginPath();
      for (let y = y0 - 16; y <= y0 + CHUNK + 16; y += 16) c.lineTo((riverX(y / TILE) + 0.5) * TILE - 3.6 * TILE - extra - Math.sin(y * 0.09) * 4, y);
      for (let y = y0 + CHUNK + 16; y >= y0 - 16; y -= 16) c.lineTo((riverX(y / TILE) + 0.5) * TILE + 3.6 * TILE + extra + Math.sin(y * 0.07) * 4, y);
      c.closePath();
      c.fill();
      c.restore();
    };
    smooth(13, '#37342a');
    smooth(5, '#2a2a24');
    smooth(0, '#1c2526');
    smooth(-14, '#172022');
  }

  #road(c, x0, y0, rng) {
    const line = (color, width, dash = [], off = 0) => {
      c.strokeStyle = color;
      c.lineWidth = width;
      c.setLineDash(dash);
      c.beginPath();
      for (let x = Math.floor(x0 / TILE) - 3; x <= (x0 + CHUNK) / TILE + 3; x++) {
        let y = 0;
        for (let k = -4; k <= 4; k++) y += roadY(x + k) / 9;
        c.lineTo((x + 0.5) * TILE, (y + 0.5) * TILE + off);
      }
      c.stroke();
      c.setLineDash([]);
    };
    line('#3a372c', 98);
    line('#2f302e', 82);
    line('#353634', 74);
    line('rgba(24,24,22,.5)', 9, [], -16);
    line('rgba(24,24,22,.5)', 9, [], 16);
    line('rgba(168,160,132,.34)', 2, [22, 26]);
    for (let i = 0; i < 26; i++) {
      const x = x0 + rng.next() * CHUNK;
      const y = (roadY(x / TILE) + 0.5) * TILE + rng.range(-34, 34);
      if (y < y0 - 20 || y > y0 + CHUNK + 20) continue;
      c.strokeStyle = 'rgba(14,14,12,.55)';
      c.lineWidth = 0.8;
      c.beginPath();
      c.moveTo(x, y);
      for (let k = 0; k < 4; k++) c.lineTo(x + k * 6 + rng.range(-3, 3), y + rng.range(-7, 7));
      c.stroke();
    }
  }
}

const near = (x, y, pad, x0, y0) => x > x0 - pad && y > y0 - pad && x < x0 + CHUNK + pad && y < y0 + CHUNK + pad;

function wall(c, map, x, y, t) {
  const px = x * TILE;
  const py = y * TILE;
  if (t === WINDOW) {
    const across = map.at(x - 1, y) === WALL || map.at(x + 1, y) === WALL;
    c.fillStyle = '#5a5950';
    if (across) c.fillRect(px, py + 3, TILE, 10);
    else c.fillRect(px + 3, py, 10, TILE);
    c.fillStyle = '#23292a';
    if (across) c.fillRect(px + 1, py + 6, 14, 4);
    else c.fillRect(px + 6, py + 1, 4, 14);
    c.fillStyle = 'rgba(170,190,190,.3)';
    c.fillRect(px + 3, py + 7, 3, 1.4);
    return;
  }
  c.fillStyle = '#6a675a';
  c.fillRect(px, py, TILE, TILE);
  c.fillStyle = '#7a776a';
  if (map.at(x, y - 1) !== WALL) c.fillRect(px, py, TILE, 2);
  c.fillStyle = '#34332c';
  if (map.at(x, y + 1) !== WALL) c.fillRect(px, py + 13, TILE, 3);
  if (map.at(x + 1, y) !== WALL) c.fillRect(px + 14, py, 2, TILE);
  const h = hash(x, y);
  c.fillStyle = `rgba(20,18,14,${h * 0.3})`;
  c.fillRect(px, py, TILE, TILE);
  if (h > 0.7) {
    c.fillStyle = 'rgba(96,58,38,.4)';
    c.fillRect(px + 4, py + 3, 7 * h, 5);
  }
}

function slab(c, x, y, w, h, color, r = 2) {
  c.fillStyle = 'rgba(0,0,0,.4)';
  c.beginPath();
  c.roundRect(x + 3, y + 4, w, h, r);
  c.fill();
  c.fillStyle = color;
  c.beginPath();
  c.roundRect(x, y, w, h, r);
  c.fill();
  c.strokeStyle = 'rgba(10,10,8,.7)';
  c.lineWidth = 0.8;
  c.stroke();
}
const paint = (c, x, y, w, h, color, r = 0) => {
  c.fillStyle = color;
  c.beginPath();
  c.roundRect(x, y, w, h, r);
  c.fill();
};
const rustOn = (c, x, y, w, h, seed, n) => {
  const rng = makeRng(seed * 77 + 3);
  for (let i = 0; i < n; i++) {
    c.fillStyle = rng.pick(['rgba(110,60,34,.5)', 'rgba(20,16,12,.35)', 'rgba(140,86,48,.3)']);
    c.beginPath();
    c.ellipse(x + rng.next() * w, y + rng.next() * h, rng.range(0.8, 4), rng.range(0.6, 2), rng.next() * 3, 0, 7);
    c.fill();
  }
};

function vehicle(c, x, y, w, h, color, seed, van) {
  slab(c, x + 1, y + 2, w - 2, h - 4, color, 5);
  paint(c, x + w * 0.24, y + 4, w * (van ? 0.68 : 0.5), h - 8, 'rgba(255,255,255,.07)', 3);
  paint(c, x + w * 0.22, y + 5, 7, h - 10, '#151a1b', 2);
  if (!van) paint(c, x + w * 0.7, y + 5, 6, h - 10, '#151a1b', 2);
  paint(c, x + 2, y + 4, 2.4, 5, '#8d8a77');
  paint(c, x + 2, y + h - 9, 2.4, 5, '#8d8a77');
  paint(c, x + w - 4, y + 4, 2, 5, '#5e1f18');
  rustOn(c, x + 3, y + 3, w - 6, h - 6, seed, 46);
}

function prop(c, { kind, x: tx, y: ty, w: tw, h: th, variant: v }) {
  const x = tx * TILE;
  const y = ty * TILE;
  const w = tw * TILE;
  const h = th * TILE;
  const draw = {
    car: () => vehicle(c, x, y, w, h, ['#4c5355', '#5b3a2c', '#51513f', '#3e4a4a'][v % 4], v, false),
    van: () => vehicle(c, x, y, w, h, '#6b695e', v, true),
    truck: () => {
      slab(c, x + 18, y + 2, w - 20, h - 4, '#4b5043', 2);
      for (let i = 0; i < 6; i++) paint(c, x + 24 + i * 14, y + 3, 2, h - 6, 'rgba(0,0,0,.28)');
      slab(c, x + 1, y + 6, 20, h - 12, '#3d4138', 4);
      paint(c, x + 6, y + 9, 5, h - 18, '#131718', 1);
      rustOn(c, x, y, w, h, v, 60);
    },
    apc: () => {
      slab(c, x, y + 1, w, h - 2, '#4a503a', 5);
      paint(c, x + 2, y + 2, w - 4, 4, '#262820', 2);
      paint(c, x + 2, y + h - 6, w - 4, 4, '#262820', 2);
      slab(c, x + w * 0.4, y + 8, 18, h - 16, '#565c44', 7);
      paint(c, x + 4, y + h / 2 - 1.5, w * 0.45, 3, '#23251e', 1);
      rustOn(c, x, y, w, h, v, 30);
    },
    tractor: () => {
      slab(c, x + 4, y + 7, w - 12, h - 14, '#6d3423', 3);
      for (const [a, b, r] of [[x + w - 18, y, 11], [x + w - 18, y + h - 11, 11], [x + 5, y + 3, 7], [x + 5, y + h - 10, 7]]) slab(c, a, b, r + 5, r - 1, '#1d1d1a', 3);
      paint(c, x + w - 22, y + 10, 12, h - 20, '#2c2822', 2);
      rustOn(c, x, y + 6, w, h - 12, v, 30);
    },
    container: () => {
      slab(c, x, y, w, h, ['#5c3527', '#38484a', '#4f523a'][v % 3], 1);
      for (let i = 0; i < w / 5; i++) paint(c, x + 2 + i * 5, y + 1, 2, h - 2, 'rgba(0,0,0,.24)');
      rustOn(c, x, y, w, h, v, 70);
    },
    dumpster: () => { slab(c, x, y + 1, w, h - 2, '#39463b', 1); paint(c, x + 2, y + 3, w - 4, h - 6, '#1b1f1b', 1); rustOn(c, x, y, w, h, v, 18); },
    rack: () => { slab(c, x + 1, y, w - 2, h, '#4b3a2a', 1); for (let i = 0; i < th * 2; i++) paint(c, x + 3, y + 1 + i * 8, 10, 6, ['#7a6242', '#5e5a4a', '#66482f'][(v + i) % 3], 1); },
    shelf: () => { slab(c, x, y + 1, w, h - 2, '#47473f', 1); for (let i = 0; i < tw * 3; i++) paint(c, x + 1 + i * 5.2, y + 3, 4, 10, ['#6d3427', '#6f6a55', '#3d4c4a'][(v + i) % 3], 1); },
    pallets: () => { slab(c, x + 1, y + 1, w - 2, h - 2, '#6b553a', 1); for (let i = 0; i < 4; i++) paint(c, x + 2, y + 2 + i * 3.4, w - 4, 1, 'rgba(0,0,0,.5)'); },
    hay: () => { slab(c, x + 1, y + 1, w - 2, h - 2, '#867143', 7); c.strokeStyle = 'rgba(50,40,20,.5)'; c.lineWidth = 1; for (let r = 3; r < 14; r += 3) { c.beginPath(); c.arc(x + w / 2, y + h / 2, r, 0, 7); c.stroke(); } },
    table: () => { slab(c, x + 1, y + 2, w - 2, h - 4, '#5e4630', 1); paint(c, x + 6, y + 5, 6, 4, '#a9a38e'); paint(c, x + 18, y + 6, 4, 4, '#57302a', 2); },
    bed: () => { slab(c, x + 1, y + 1, w - 2, h - 2, '#57564b', 2); paint(c, x + 2.5, y + 2.5, w - 5, 7, '#a7a290', 2); paint(c, x + 2, y + 12, w - 4, h - 15, '#4a4f45', 1); paint(c, x + 5, y + 18, 5, 4, 'rgba(84,24,16,.6)', 2); },
    pump: () => { slab(c, x + 2, y + 3, w - 4, h - 6, '#7b7565', 2); paint(c, x + 4, y + 6, w - 8, 6, '#23292a'); paint(c, x + 4, y + 17, w - 8, 6, '#6d2b1f'); },
    barrier: () => { slab(c, x, y + 4, w, h - 8, '#7b7a70', 2); for (let i = 0; i < tw * 2; i++) if (i % 2) paint(c, x + i * 8, y + 5, 7, h - 10, 'rgba(110,40,26,.6)'); },
    sandbags: () => { const along = tw >= th; for (let i = 0; i < Math.max(tw, th) * 2; i++) slab(c, along ? x + i * 8 : x + 2 + (i % 2) * 2, along ? y + 2 + (i % 2) * 2 : y + i * 8, along ? 9 : 11, along ? 11 : 9, i % 3 ? '#776b4e' : '#6c6146', 4); },
    tent: () => { slab(c, x + 1, y + 1, w - 2, h - 2, '#4b5139', 3); c.fillStyle = 'rgba(0,0,0,.3)'; c.beginPath(); c.moveTo(x + 1, y + h - 1); c.lineTo(x + w / 2, y + h / 2); c.lineTo(x + w - 1, y + h - 1); c.fill(); c.strokeStyle = '#6b7054'; c.lineWidth = 1.2; c.beginPath(); c.moveTo(x + w / 2, y + 1); c.lineTo(x + w / 2, y + h - 1); c.stroke(); },
    campfire: () => { for (let i = 0; i < 8; i++) paint(c, x + 6 + Math.cos(i * 0.785) * 6, y + 6 + Math.sin(i * 0.785) * 6, 4, 4, '#57564d', 2); paint(c, x + 4, y + 4, 8, 8, '#17130f', 4); },
    mast: () => { slab(c, x + 4, y + 4, w - 8, h - 8, '#55574f', 1); c.strokeStyle = '#8b8a7d'; c.lineWidth = 1.4; c.beginPath(); c.moveTo(x, y); c.lineTo(x + w, y + h); c.moveTo(x + w, y); c.lineTo(x, y + h); c.stroke(); paint(c, x + w / 2 - 2, y + h / 2 - 2, 4, 4, '#7a2a1e', 2); },
    logs: () => { for (let i = 0; i < 4; i++) slab(c, x + (i % 2) * 3, y + 1 + i * (h / 4), w - 5, h / 4 - 1, i % 2 ? '#5a4631' : '#665038', 4); for (let i = 0; i < 4; i++) paint(c, x + (i % 2) * 3 + w - 9, y + 2 + i * (h / 4), 4, h / 4 - 3, '#8d7450', 2); },
    log: () => { slab(c, x + 1, y + 4, w - 3, 9, '#4b3c2b', 4); paint(c, x + w - 7, y + 5, 4, 7, '#7b6545', 3); paint(c, x + 8, y + 4, 12, 3, 'rgba(74,88,50,.7)', 2); },
    rock: () => { slab(c, x, y + 1, w, h - 2, '#56574f', 7); paint(c, x + 3, y + 3, 7, 5, 'rgba(150,150,136,.25)', 3); },
  };
  draw[kind]?.();
}

function container(c, { type, tx, ty }) {
  const x = tx * TILE;
  const y = ty * TILE;
  const looks = { crate: '#64593c', toolbox: '#73311f', medbox: '#8b897b', drawers: '#5b452f', guncase: '#2d302c', gearbox: '#4b5442', safe: '#3f4448', fridge: '#a5a59a', computer: '#35393a', vault: '#4e4a3a' };
  slab(c, x + 1, y + 2, 14, 12, looks[type], 1.5);
  if (type === 'crate') { paint(c, x + 1, y + 7, 14, 1.4, 'rgba(0,0,0,.4)'); paint(c, x + 5, y + 4, 6, 2, 'rgba(210,200,160,.4)'); }
  if (type === 'medbox') { paint(c, x + 6.8, y + 4.5, 2.4, 7, '#87281c'); paint(c, x + 4.5, y + 6.8, 7, 2.4, '#87281c'); }
  if (type === 'toolbox') paint(c, x + 4, y + 7, 8, 2, '#1d1815', 1);
  if (type === 'drawers') { paint(c, x + 1, y + 7.4, 14, 1, 'rgba(0,0,0,.5)'); paint(c, x + 7, y + 4.4, 2, 1.4, '#a5925c'); paint(c, x + 7, y + 10, 2, 1.4, '#a5925c'); }
  if (type === 'guncase') { paint(c, x + 3, y + 4, 10, 1, '#565a52'); paint(c, x + 4, y + 11, 2, 2, '#a5925c'); paint(c, x + 10, y + 11, 2, 2, '#a5925c'); }
  if (type === 'gearbox') paint(c, x + 3, y + 5, 10, 6, 'rgba(0,0,0,.25)', 1);
  if (type === 'fridge') { paint(c, x + 1, y + 6, 14, 1, 'rgba(0,0,0,.5)'); paint(c, x + 12, y + 8, 1.4, 4, '#4a4b46'); }
  if (type === 'computer') { paint(c, x + 3, y + 4, 10, 5, '#16211f'); paint(c, x + 4, y + 5, 5, 1, '#58806b'); paint(c, x + 3, y + 11, 10, 2, '#6d6f68'); }
  if (type === 'vault') { paint(c, x + 1, y + 6, 14, 1.4, '#a5925c'); paint(c, x + 6.5, y + 5, 3, 4, '#c0a65c', 0.6); paint(c, x + 2.4, y + 3, 1.4, 10, 'rgba(0,0,0,.4)'); paint(c, x + 12.2, y + 3, 1.4, 10, 'rgba(0,0,0,.4)'); }
  if (type === 'safe') { paint(c, x + 5, y + 5, 6, 6, '#23272a', 3); paint(c, x + 7, y + 7, 2, 2, '#a5925c', 1); }
}

function trunk(c, { x, y }) {
  c.fillStyle = 'rgba(0,0,0,.35)';
  c.beginPath();
  c.ellipse(x + 5, y + 6, 8, 6, 0.6, 0, 7);
  c.fill();
  c.fillStyle = '#33291e';
  c.beginPath();
  c.arc(x, y, 5.5, 0, 7);
  c.fill();
  c.fillStyle = '#4b3d2c';
  c.beginPath();
  c.arc(x - 1, y - 1, 3.4, 0, 7);
  c.fill();
}

/** Pines are star shaped from above, the rest are clumps. Each fills a 2 by 2 square around 0,0. */
function paintTree(i) {
  const [canvas, c] = sheet(2, 2, 90);
  const rng = makeRng(i * 97 + 11);
  c.translate(1, 1);
  const pine = i < 4;
  const greens = pine ? ['#1b231a', '#222c20', '#2b3626', '#36422d'] : ['#2a2a20', '#36342a', '#433f30', '#504a38'];
  for (let layer = 0; layer < 4; layer++) {
    const r = 0.95 - layer * 0.23;
    const n = pine ? 15 - layer * 2 : 13;
    for (let k = 0; k < n; k++) {
      const a = (k / n) * 6.283 + rng.range(-0.14, 0.14) + layer;
      const len = r * rng.range(0.8, 1);
      c.fillStyle = greens[layer];
      c.beginPath();
      if (pine) {
        c.moveTo(Math.cos(a - 0.3) * len * 0.35, Math.sin(a - 0.3) * len * 0.35);
        c.lineTo(Math.cos(a) * len, Math.sin(a) * len);
        c.lineTo(Math.cos(a + 0.3) * len * 0.35, Math.sin(a + 0.3) * len * 0.35);
      } else {
        c.arc(Math.cos(a) * len * 0.66, Math.sin(a) * len * 0.66, 0.24 * rng.range(0.7, 1.2), 0, 7);
      }
      c.fill();
    }
    c.beginPath();
    c.arc(0, 0, r * 0.42, 0, 7);
    c.fill();
  }
  for (let k = 0; k < 90; k++) {
    const a = rng.next() * 6.283;
    const d = Math.sqrt(rng.next()) * 0.72;
    const x = Math.cos(a) * d;
    const y = Math.sin(a) * d;
    c.strokeStyle = x + y < 0 ? 'rgba(126,134,92,.28)' : 'rgba(6,8,5,.4)';
    c.lineWidth = 0.02;
    c.beginPath();
    c.moveTo(x, y);
    c.lineTo(x * 1.16, y * 1.16);
    c.stroke();
  }
  return canvas;
}

function paintBush(i) {
  const [canvas, c] = sheet(2, 2, 40);
  const rng = makeRng(i * 53 + 5);
  c.translate(1, 1);
  const colors = i % 2 ? ['#2c2f20', '#3a3a25', '#48442b'] : ['#232b1e', '#2e3825', '#3b452c'];
  for (let k = 0; k < 34; k++) {
    const a = rng.next() * 6.283;
    const d = rng.next() * 0.72;
    c.fillStyle = colors[Math.floor((k / 34) * 3)];
    c.beginPath();
    c.ellipse(Math.cos(a) * d, Math.sin(a) * d, 0.24, 0.12, a, 0, 7);
    c.fill();
  }
  return canvas;
}

function paintRoof({ x, y, w, h, roof }) {
  const W = w * TILE + 8;
  const H = h * TILE + 8;
  const [canvas, c] = sheet(W + 10, H + 12);
  c.fillStyle = 'rgba(0,0,0,.4)';
  c.fillRect(7, 9, W, H);
  const base = { tin: '#4c4f4c', slate: '#3a3d3e', rust: '#59402f', tar: '#35352f', camo: '#454a36' }[roof];
  c.fillStyle = base;
  c.fillRect(0, 0, W, H);
  const rng = makeRng(x * 13 + y);
  const long = W > H;
  if (roof !== 'tar') {
    for (let i = 0; i < (long ? W : H); i += roof === 'slate' ? 5 : 8) {
      c.fillStyle = 'rgba(0,0,0,.2)';
      if (long) c.fillRect(i, 0, 1.2, H);
      else c.fillRect(0, i, W, 1.2);
    }
    // The far slope catches less light.
    c.fillStyle = 'rgba(0,0,0,.24)';
    if (long) c.fillRect(0, H / 2, W, H / 2);
    else c.fillRect(W / 2, 0, W / 2, H);
    c.fillStyle = 'rgba(200,196,176,.16)';
    if (long) c.fillRect(0, H / 2 - 1.5, W, 2);
    else c.fillRect(W / 2 - 1.5, 0, 2, H);
  } else {
    c.strokeStyle = '#4d4c43';
    c.lineWidth = 3;
    c.strokeRect(2, 2, W - 4, H - 4);
    for (let i = 0; i < 3; i++) slab(c, rng.range(14, W - 34), rng.range(12, H - 28), 16, 12, '#5d5e56', 1);
  }
  for (let i = 0; i < (W * H) / 260; i++) {
    c.fillStyle = rng.pick(['rgba(110,62,38,.3)', 'rgba(15,15,12,.25)', 'rgba(150,148,130,.1)', 'rgba(66,78,48,.3)']);
    c.beginPath();
    c.ellipse(rng.next() * W, rng.next() * H, rng.range(1, 9), rng.range(1, 4), rng.next() * 3, 0, 7);
    c.fill();
  }
  c.strokeStyle = 'rgba(8,8,6,.7)';
  c.lineWidth = 1.4;
  c.strokeRect(0.7, 0.7, W - 1.4, H - 1.4);
  return { canvas, x: x * TILE - 4, y: y * TILE - 4, w: W + 10, h: H + 12, box: { x: x * TILE, y: y * TILE, w: w * TILE, h: h * TILE }, alpha: 1 };
}

function paintGrain() {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 256;
  const c = canvas.getContext('2d');
  const data = c.createImageData(256, 256);
  const rng = makeRng(42);
  for (let i = 0; i < data.data.length; i += 4) {
    const v = rng.next() > 0.5 ? 200 : 0;
    data.data[i] = data.data[i + 1] = data.data[i + 2] = v;
    data.data[i + 3] = rng.next() * (v ? 14 : 40);
  }
  c.putImageData(data, 0, 0);
  return canvas;
}

/** The whole valley at one pixel per tile or so, for the raid map. */
export function paintMap(map, scale) {
  const [canvas, c] = sheet(MAP_W, MAP_H, scale);
  const ground = { 0: '#3a3d30', 1: '#4c4534', 2: '#5a5a54', 3: '#53544d', 4: '#6a5a43', 5: '#6c7069', 6: '#1f2c30', 7: '#6b5b42', 8: '#37342a' };
  for (let y = 0; y < MAP_H; y++) {
    for (let x = 0; x < MAP_W; x++) {
      const t = map.at(x, y);
      c.fillStyle = t === WALL ? '#1a1a16' : t === LOW ? '#3b372b' : ground[map.ground[y * MAP_W + x]];
      c.fillRect(x, y, 1.05, 1.05);
    }
  }
  for (const b of map.buildings) {
    c.fillStyle = '#7d7867';
    c.fillRect(b.x, b.y, b.w, b.h);
    c.strokeStyle = '#1a1a16';
    c.lineWidth = 0.35;
    c.strokeRect(b.x, b.y, b.w, b.h);
  }
  for (const t of map.trees) {
    c.fillStyle = hash(t.x, t.y) > 0.5 ? '#262e21' : '#2c3526';
    c.beginPath();
    c.arc(t.x / TILE, t.y / TILE, t.r / TILE * 0.8, 0, 7);
    c.fill();
  }
  return canvas;
}
