import { TILE } from './config.js';
import { makeRng } from './rng.js';

export const MAP_W = 150;
export const MAP_H = 100;

export const OPEN = 0;
/** Blocks everything. */
export const WALL = 1;
/** Trees, containers and trucks: blocks everything. */
export const TALL = 2;
/** Sandbags, crates and cars: stops feet, and gives cover you can fire over. */
export const LOW = 3;
/** Glass is long gone: stops feet but not eyes or bullets. */
export const WINDOW = 4;
export const WATER = 5;
/** A locked door. `lockAll` puts them back and `unlock` opens one. */
export const DOOR = 6;

export const GROUND = { grass: 0, dirt: 1, road: 2, concrete: 3, boards: 4, tiles: 5, water: 6, bridge: 7, mud: 8 };

/** The valley's shape never changes, so it can be learned. Only this seed decides it. */
const VALLEY_SEED = 7481;

const wave = (t, a, b, c) => Math.sin(t * a) * b + Math.sin(t * a * 2.3 + 1.7) * c;
export const roadY = (x) => Math.round(53 + wave(x, 0.045, 4, 1.4));
export const riverX = (y) => Math.round(101 + wave(y, 0.07, 4, 1.6));
const sideRoadX = (y) => Math.round(63 + wave(y, 0.05, 3, 1));

export class GameMap {
  constructor(seed = VALLEY_SEED) {
    const size = MAP_W * MAP_H;
    this.grid = new Uint8Array(size);
    this.ground = new Uint8Array(size);
    /** 1 where bushes or long grass hide whoever stands there. */
    this.brush = new Uint8Array(size);
    this.reserved = new Uint8Array(size);
    this.buildings = [];
    this.props = [];
    this.trees = [];
    this.bushes = [];
    this.containers = [];
    this.places = [];
    /** One locked room for each place. */
    this.vaults = [];
    this.rng = makeRng(seed);
    this.#waterAndRoads();
    this.#places();
    this.#lockedRooms();
    this.#wilderness();
    this.#edges();
    this.#openSpaces();
    this.#costs();
  }

  // ---- Questions the game asks -------------------------------------------

  at(tx, ty) {
    return tx < 0 || ty < 0 || tx >= MAP_W || ty >= MAP_H ? WALL : this.grid[ty * MAP_W + tx];
  }

  blocks(tx, ty) {
    return this.at(tx, ty) !== OPEN;
  }

  blocksSight(tx, ty) {
    const t = this.at(tx, ty);
    return t === WALL || t === TALL || t === DOOR;
  }

  hides(x, y) {
    return this.brush[Math.floor(y / TILE) * MAP_W + Math.floor(x / TILE)] === 1;
  }

  /** Walks the exact tiles a line crosses. */
  sees(x0, y0, x1, y1) {
    let tx = Math.floor(x0 / TILE);
    let ty = Math.floor(y0 / TILE);
    const ex = Math.floor(x1 / TILE);
    const ey = Math.floor(y1 / TILE);
    const dx = x1 - x0;
    const dy = y1 - y0;
    const sx = Math.sign(dx);
    const sy = Math.sign(dy);
    const stepX = dx ? Math.abs(TILE / dx) : Infinity;
    const stepY = dy ? Math.abs(TILE / dy) : Infinity;
    let nextX = dx ? ((sx > 0 ? (tx + 1) * TILE - x0 : x0 - tx * TILE) / Math.abs(dx)) : Infinity;
    let nextY = dy ? ((sy > 0 ? (ty + 1) * TILE - y0 : y0 - ty * TILE) / Math.abs(dy)) : Infinity;
    for (let i = 0; i < 300; i++) {
      if (tx === ex && ty === ey) return true;
      if (this.blocksSight(tx, ty) && i > 0) return false;
      if (nextX < nextY) {
        nextX += stepX;
        tx += sx;
      } else {
        nextY += stepY;
        ty += sy;
      }
    }
    return false;
  }

  fits(x, y, r) {
    return !this.blocks(Math.floor((x - r) / TILE), Math.floor((y - r) / TILE)) && !this.blocks(Math.floor((x + r) / TILE), Math.floor((y - r) / TILE))
      && !this.blocks(Math.floor((x - r) / TILE), Math.floor((y + r) / TILE)) && !this.blocks(Math.floor((x + r) / TILE), Math.floor((y + r) / TILE));
  }

  /** True when something low stands right beside `who`, on the side facing `from`. */
  behindLowCover(who, from) {
    const d = Math.hypot(from.x - who.x, from.y - who.y) || 1;
    const tx = Math.floor((who.x + ((from.x - who.x) / d) * 15) / TILE);
    const ty = Math.floor((who.y + ((from.y - who.y) / d) * 15) / TILE);
    const t = this.at(tx, ty);
    return t === LOW || t === WINDOW;
  }

  buildingAt(x, y) {
    const tx = Math.floor(x / TILE);
    const ty = Math.floor(y / TILE);
    return this.buildings.find((b) => tx >= b.x && ty >= b.y && tx < b.x + b.w && ty < b.y + b.h) ?? null;
  }

  placeAt(x, y) {
    const tx = x / TILE;
    const ty = y / TILE;
    return this.places.find((p) => tx >= p.x && ty >= p.y && tx < p.x + p.w && ty < p.y + p.h) ?? null;
  }

  /** Cheapest walk, which prefers cover and avoids open roads. Null when there is none. */
  path(x0, y0, x1, y1, { direct = false } = {}) {
    const start = this.nearestOpen(Math.floor(x0 / TILE), Math.floor(y0 / TILE));
    const goal = this.nearestOpen(Math.floor(x1 / TILE), Math.floor(y1 / TILE));
    if (start < 0 || goal < 0 || this.region[start] !== this.region[goal]) return null;
    const gx = goal % MAP_W;
    const gy = (goal - gx) / MAP_W;
    const from = this.from.fill(-1);
    const best = this.best.fill(Infinity);
    const done = this.done.fill(0);
    const heap = [];
    const push = (f, at) => {
      let i = heap.push([f, at]) - 1;
      while (i > 0) {
        const p = (i - 1) >> 1;
        if (heap[p][0] <= heap[i][0]) break;
        [heap[p], heap[i]] = [heap[i], heap[p]];
        i = p;
      }
    };
    const pop = () => {
      const out = heap[0];
      const end = heap.pop();
      if (heap.length) {
        heap[0] = end;
        for (let i = 0; ;) {
          let m = i;
          for (const c of [i * 2 + 1, i * 2 + 2]) if (c < heap.length && heap[c][0] < heap[m][0]) m = c;
          if (m === i) break;
          [heap[m], heap[i]] = [heap[i], heap[m]];
          i = m;
        }
      }
      return out[1];
    };
    best[start] = 0;
    from[start] = start;
    push(0, start);
    while (heap.length) {
      const at = pop();
      if (at === goal) break;
      if (done[at]) continue;
      done[at] = 1;
      const x = at % MAP_W;
      const y = (at - x) / MAP_W;
      for (const [dx, dy, len] of STEPS) {
        const nx = x + dx;
        const ny = y + dy;
        if (this.blocks(nx, ny) || done[ny * MAP_W + nx] || (dx && dy && (this.blocks(nx, y) || this.blocks(x, ny)))) continue;
        const next = ny * MAP_W + nx;
        const cost = best[at] + len * (direct ? 1 : this.cost[next]);
        if (cost >= best[next]) continue;
        best[next] = cost;
        from[next] = at;
        push(cost + Math.hypot(gx - nx, gy - ny) * 1.25, next);
      }
    }
    if (from[goal] < 0) return null;
    const points = [];
    for (let at = goal; at !== start; at = from[at]) {
      const x = at % MAP_W;
      points.push({ x: (x + 0.5) * TILE, y: ((at - x) / MAP_W + 0.5) * TILE });
    }
    return this.#straighten({ x: x0, y: y0 }, points.reverse());
  }

  nearestOpen(tx, ty) {
    for (let d = 0; d < 8; d++) {
      for (let y = ty - d; y <= ty + d; y++) {
        for (let x = tx - d; x <= tx + d; x++) {
          if (Math.max(Math.abs(x - tx), Math.abs(y - ty)) === d && !this.blocks(x, y)) return y * MAP_W + x;
        }
      }
    }
    return -1;
  }

  #straighten(from, points) {
    const out = [];
    let at = from;
    for (let i = 0; i < points.length;) {
      let far = i;
      for (let j = i + 1; j < Math.min(points.length, i + 7); j++) if (this.walkable(at, points[j])) far = j;
      out.push(points[far]);
      at = points[far];
      i = far + 1;
    }
    return out;
  }

  walkable(a, b) {
    const steps = Math.ceil(Math.hypot(b.x - a.x, b.y - a.y) / 5);
    for (let i = 1; i <= steps; i++) {
      const k = i / steps;
      if (!this.fits(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, 5.5)) return false;
    }
    return true;
  }

  #setDoor(vault, value) {
    for (const [x, y] of vault.door) this.grid[y * MAP_W + x] = value;
  }

  lockAll() {
    for (const v of this.vaults) this.#setDoor(v, DOOR);
  }

  unlock(vault) {
    this.#setDoor(vault, OPEN);
  }

  vaultAt(x, y) {
    const tx = Math.floor(x / TILE);
    const ty = Math.floor(y / TILE);
    return this.vaults.find((v) => tx >= v.x && ty >= v.y && tx < v.x + v.w && ty < v.y + v.h) ?? null;
  }

  // ---- Building the valley -------------------------------------------------

  #set(x, y, value, ground) {
    if (x < 0 || y < 0 || x >= MAP_W || y >= MAP_H) return;
    if (value !== null) this.grid[y * MAP_W + x] = value;
    if (ground !== undefined) this.ground[y * MAP_W + x] = ground;
  }

  #waterAndRoads() {
    for (let y = 0; y < MAP_H; y++) {
      const mid = riverX(y);
      for (let x = mid - 5; x <= mid + 5; x++) {
        const deep = Math.abs(x - mid) <= 3;
        this.#set(x, y, deep ? WATER : OPEN, deep ? GROUND.water : GROUND.mud);
        this.reserved[y * MAP_W + x] = 1;
      }
    }
    const paint = (x, y, ground) => {
      const wet = this.ground[y * MAP_W + x] === GROUND.water || this.ground[y * MAP_W + x] === GROUND.mud;
      this.#set(x, y, OPEN, wet ? GROUND.bridge : ground);
      this.reserved[y * MAP_W + x] = 1;
    };
    for (let x = 0; x < MAP_W; x++) for (let i = -2; i <= 2; i++) paint(x, roadY(x) + i, GROUND.road);
    for (let y = 0; y < MAP_H; y++) for (let i = -1; i <= 1; i++) paint(sideRoadX(y) + i, y, GROUND.dirt);
    // A footbridge up north, so the river has a second way across.
    for (let x = riverX(20) - 7; x <= riverX(20) + 7; x++) for (let y = 19; y <= 21; y++) paint(x, y, GROUND.dirt);
    for (let x = riverX(84) - 7; x <= riverX(84) + 7; x++) for (let y = 83; y <= 85; y++) paint(x, y, GROUND.dirt);
  }

  #place(id, name, x, y, w, h, danger, build) {
    const place = { id, name, x, y, w, h, danger, containers: [] };
    this.places.push(place);
    this.here = place;
    for (let ty = y - 1; ty <= y + h; ty++) for (let tx = x - 1; tx <= x + w; tx++) if (tx >= 0 && ty >= 0 && tx < MAP_W && ty < MAP_H) this.reserved[ty * MAP_W + tx] = 1;
    build(x, y);
  }

  #yard(x, y, w, h, ground) {
    for (let ty = y; ty < y + h; ty++) {
      for (let tx = x; tx < x + w; tx++) {
        const edge = tx === x || ty === y || tx === x + w - 1 || ty === y + h - 1;
        const g = this.ground[ty * MAP_W + tx];
        if (g === GROUND.road || g === GROUND.water || g === GROUND.bridge || (edge && this.rng.chance(0.5))) continue;
        this.#set(tx, ty, OPEN, ground);
      }
    }
  }

  /**
   * A building with rooms split off inside it. `doors` are [side, offset, width]
   * and `split` lists inner walls as ['v' or 'h', offset, door offset].
   */
  #building(x, y, w, h, { floor = GROUND.boards, roof = 'tin', doors, split = [], windows = 4 }) {
    for (let ty = y; ty < y + h; ty++) {
      for (let tx = x; tx < x + w; tx++) {
        const edge = tx === x || ty === y || tx === x + w - 1 || ty === y + h - 1;
        this.#set(tx, ty, edge ? WALL : OPEN, floor);
      }
    }
    for (let i = 3; windows && i < w - 2; i += windows) {
      this.#set(x + i, y, WINDOW);
      this.#set(x + i, y + h - 1, WINDOW);
    }
    for (let i = 3; windows && i < h - 2; i += windows) {
      this.#set(x, y + i, WINDOW);
      this.#set(x + w - 1, y + i, WINDOW);
    }
    for (const [dir, offset, door] of split) {
      if (dir === 'v') for (let ty = y + 1; ty < y + h - 1; ty++) this.#set(x + offset, ty, ty - y === door || ty - y === door + 1 ? OPEN : WALL);
      else for (let tx = x + 1; tx < x + w - 1; tx++) this.#set(tx, y + offset, tx - x === door || tx - x === door + 1 ? OPEN : WALL);
    }
    for (const [side, offset, width = 2] of doors) {
      for (let i = 0; i < width; i++) {
        if (side === 'n') this.#set(x + offset + i, y, OPEN);
        if (side === 's') this.#set(x + offset + i, y + h - 1, OPEN);
        if (side === 'w') this.#set(x, y + offset + i, OPEN);
        if (side === 'e') this.#set(x + w - 1, y + offset + i, OPEN);
      }
    }
    this.buildings.push({ x, y, w, h, roof });
  }

  #prop(kind, x, y, w, h, tall = false, angle = 0) {
    for (let ty = y; ty < y + h; ty++) for (let tx = x; tx < x + w; tx++) if (this.at(tx, ty) !== OPEN) return false;
    for (let ty = y; ty < y + h; ty++) for (let tx = x; tx < x + w; tx++) this.#set(tx, ty, tall ? TALL : LOW);
    this.props.push({ kind, x, y, w, h, angle, variant: this.rng.int(0, 99) });
    return true;
  }

  #loot(type, ...spots) {
    for (const [x, y] of spots) {
      if (this.at(x, y) !== OPEN) continue;
      this.#set(x, y, LOW);
      const box = { type, tx: x, ty: y, x: (x + 0.5) * TILE, y: (y + 0.5) * TILE, place: this.here };
      this.containers.push(box);
      this.here.containers.push(box);
    }
  }

  #places() {
    const { concrete, tiles, dirt } = GROUND;
    this.#place('farm', 'Old farm', 8, 68, 30, 22, 1, (x, y) => {
      this.#yard(x, y, 30, 22, dirt);
      this.#building(x + 2, y + 2, 13, 9, { doors: [['s', 5], ['e', 5]], split: [['v', 7, 3]], roof: 'slate' });
      this.#building(x + 17, y + 9, 12, 11, { doors: [['w', 4, 3], ['s', 7]], roof: 'rust', windows: 5 });
      this.#prop('tractor', x + 6, y + 14, 3, 2);
      this.#prop('hay', x + 2, y + 16, 2, 2);
      this.#prop('hay', x + 11, y + 18, 2, 2);
      this.#prop('hay', x + 24, y + 12, 2, 2);
      this.#prop('table', x + 4, y + 5, 2, 1);
      this.#loot('drawers', [x + 3, y + 3], [x + 13, y + 3]);
      this.#loot('crate', [x + 18, y + 18], [x + 27, y + 10]);
      this.#loot('toolbox', [x + 27, y + 18]);
      this.#loot('medbox', [x + 10, y + 9]);
      this.#loot('fridge', [x + 9, y + 3]);
    });
    this.#place('motel', 'Pinewood motel', 10, 12, 34, 24, 2, (x, y) => {
      this.#yard(x, y, 34, 24, concrete);
      this.#building(x + 1, y + 1, 31, 8, { doors: [['s', 3], ['s', 11], ['s', 19], ['s', 27]], split: [['v', 8, 5], ['v', 16, 2], ['v', 24, 5]], roof: 'tar' });
      this.#building(x + 1, y + 14, 14, 9, { doors: [['n', 6], ['e', 4]], split: [['h', 5, 9]], roof: 'tar' });
      this.#prop('car', x + 18, y + 14, 4, 2);
      this.#prop('car', x + 25, y + 18, 4, 2);
      this.#prop('barrier', x + 18, y + 11, 3, 1);
      this.#prop('dumpster', x + 29, y + 11, 2, 1);
      for (const i of [2, 10, 18, 26]) this.#prop('bed', x + i + 1, y + 2, 1, 2);
      this.#loot('drawers', [x + 7, y + 2], [x + 15, y + 2], [x + 30, y + 2], [x + 3, y + 21]);
      this.#loot('guncase', [x + 23, y + 2]);
      this.#loot('safe', [x + 13, y + 21]);
      this.#loot('medbox', [x + 12, y + 16]);
      this.#loot('fridge', [x + 2, y + 16]);
      this.#loot('computer', [x + 9, y + 21]);
    });
    this.#place('fuel', 'Fuel stop', 66, 36, 21, 14, 2, (x, y) => {
      this.#yard(x, y, 21, 14, concrete);
      this.#building(x + 9, y + 1, 11, 8, { floor: tiles, doors: [['s', 4], ['w', 4]], split: [['v', 7, 4]], roof: 'tar' });
      this.#prop('pump', x + 3, y + 10, 1, 2);
      this.#prop('pump', x + 7, y + 10, 1, 2);
      this.#prop('car', x + 1, y + 5, 4, 2);
      this.#prop('shelf', x + 11, y + 4, 3, 1, true);
      this.#prop('barrier', x + 14, y + 11, 3, 1);
      this.#loot('crate', [x + 10, y + 2], [x + 18, y + 2]);
      this.#loot('toolbox', [x + 18, y + 7]);
      this.#loot('drawers', [x + 10, y + 7]);
      this.#loot('fridge', [x + 15, y + 2], [x + 14, y + 7]);
    });
    this.#place('warehouse', 'Freight warehouse', 50, 66, 38, 26, 3, (x, y) => {
      this.#yard(x, y, 38, 26, concrete);
      this.#building(x + 10, y + 5, 27, 16, { floor: concrete, doors: [['w', 6, 3], ['n', 18, 3], ['e', 9], ['s', 5, 2]], split: [['v', 20, 4]], roof: 'rust', windows: 6 });
      for (const i of [13, 17, 21, 25]) {
        this.#prop('rack', x + i, y + 8, 1, 4, true);
        this.#prop('rack', x + i, y + 15, 1, 4, true);
      }
      this.#prop('container', x + 14, y + 1, 6, 2, true);
      this.#prop('container', x + 22, y + 22, 6, 2, true);
      this.#prop('truck', x + 29, y + 1, 7, 3, true);
      this.#prop('pallets', x + 15, y + 12, 2, 1);
      this.#prop('pallets', x + 23, y + 13, 2, 1);
      this.#prop('barrier', x + 31, y + 23, 3, 1);
      this.#loot('crate', [x + 11, y + 6], [x + 19, y + 19], [x + 27, y + 6], [x + 11, y + 19]);
      this.#loot('toolbox', [x + 35, y + 6]);
      this.#loot('guncase', [x + 35, y + 19]);
      this.#loot('gearbox', [x + 31, y + 19]);
      this.#loot('computer', [x + 35, y + 9]);
    });
    this.#place('sawmill', 'Sawmill camp', 69, 6, 23, 17, 1, (x, y) => {
      this.#yard(x, y, 23, 17, dirt);
      this.#building(x + 12, y + 2, 10, 8, { doors: [['w', 3], ['s', 5]], roof: 'slate' });
      this.#prop('logs', x + 3, y + 3, 5, 2);
      this.#prop('logs', x + 3, y + 8, 5, 2);
      this.#prop('logs', x + 8, y + 13, 5, 2);
      this.#prop('tent', x + 2, y + 12, 3, 3);
      this.#prop('campfire', x + 17, y + 12, 1, 1);
      this.#loot('toolbox', [x + 20, y + 3], [x + 9, y + 6]);
      this.#loot('crate', [x + 20, y + 8], [x + 6, y + 14]);
      this.#loot('medbox', [x + 13, y + 8]);
      this.#loot('fridge', [x + 13, y + 3]);
    });
    this.#place('clinic', 'District clinic', 112, 60, 26, 21, 3, (x, y) => {
      this.#yard(x, y, 26, 21, concrete);
      this.#building(x + 3, y + 3, 20, 13, { floor: tiles, doors: [['n', 9], ['w', 9], ['e', 3]], split: [['h', 6, 9], ['v', 7, 3], ['v', 14, 9]], roof: 'tar' });
      this.#prop('van', x + 8, y + 18, 4, 2);
      this.#prop('bed', x + 5, y + 12, 1, 2);
      this.#prop('bed', x + 8, y + 12, 1, 2);
      this.#prop('bed', x + 19, y + 12, 1, 2);
      this.#prop('barrier', x + 16, y + 18, 3, 1);
      this.#loot('medbox', [x + 4, y + 4], [x + 15, y + 14], [x + 21, y + 14], [x + 4, y + 14]);
      this.#loot('drawers', [x + 21, y + 4], [x + 11, y + 4]);
      this.#loot('safe', [x + 18, y + 4]);
      this.#loot('computer', [x + 9, y + 7]);
      this.#loot('fridge', [x + 19, y + 7]);
    });
    this.#place('checkpoint', 'Army checkpoint', 121, 38, 24, 11, 4, (x, y) => {
      this.#yard(x, y, 24, 11, concrete);
      this.#building(x + 13, y + 1, 10, 8, { floor: concrete, doors: [['w', 3], ['s', 5]], roof: 'camo' });
      this.#prop('sandbags', x + 1, y + 3, 1, 4);
      this.#prop('sandbags', x + 5, y + 8, 4, 1);
      this.#prop('sandbags', x + 7, y + 1, 4, 1);
      this.#prop('apc', x + 5, y + 4, 4, 2, true);
      this.#prop('tent', x + 1, y + 8, 3, 3);
      this.#loot('guncase', [x + 21, y + 2], [x + 10, y + 5]);
      this.#loot('gearbox', [x + 21, y + 7]);
      this.#loot('crate', [x + 14, y + 7]);
      this.#loot('safe', [x + 14, y + 2]);
      this.#loot('computer', [x + 17, y + 2]);
    });
    this.#place('radio', 'Radio station', 117, 8, 23, 18, 3, (x, y) => {
      this.#yard(x, y, 23, 18, dirt);
      this.#building(x + 3, y + 5, 12, 10, { floor: concrete, doors: [['e', 3], ['s', 3]], split: [['v', 6, 6]], roof: 'tin' });
      this.#prop('mast', x + 18, y + 3, 2, 2, true);
      this.#prop('sandbags', x + 17, y + 10, 1, 4);
      this.#prop('container', x + 4, y + 1, 6, 2, true);
      this.#prop('table', x + 5, y + 8, 2, 1);
      this.#loot('toolbox', [x + 4, y + 6], [x + 20, y + 14]);
      this.#loot('guncase', [x + 13, y + 13]);
      this.#loot('drawers', [x + 10, y + 6]);
      this.#loot('crate', [x + 4, y + 13]);
      this.#loot('computer', [x + 13, y + 6], [x + 7, y + 13]);
    });
    // Wrecks and roadblocks break up the long sightlines on the road.
    for (const [kind, x, dy, w, h] of [['car', 20, -2, 4, 2], ['car', 46, 1, 4, 2], ['barrier', 56, -2, 3, 1], ['van', 91, 1, 4, 2], ['barrier', 97, -2, 3, 1], ['car', 112, -1, 4, 2], ['sandbags', 118, -2, 1, 4], ['car', 137, 1, 4, 2]]) {
      this.#prop(kind, x, roadY(x) + dy, w, h);
    }
  }

  /** Finds clear ground for a small locked store beside every place. */
  #lockedRooms() {
    const W = 6;
    const H = 5;
    const clear = (x, y) => {
      for (let ty = y - 1; ty <= y + H + 1; ty++) {
        for (let tx = x - 1; tx <= x + W; tx++) {
          const g = this.ground[ty * MAP_W + tx];
          if (this.at(tx, ty) !== OPEN || [GROUND.road, GROUND.water, GROUND.bridge, GROUND.mud, GROUND.boards, GROUND.tiles].includes(g)) return false;
          if (this.buildings.some((b) => tx >= b.x && ty >= b.y && tx < b.x + b.w && ty < b.y + b.h)) return false;
        }
      }
      return true;
    };
    for (const place of this.places) {
      this.here = { ...place, containers: [] };
      const spots = [];
      for (let y = Math.max(5, place.y - 9); y <= Math.min(MAP_H - 12, place.y + place.h + 5); y++) {
        for (let x = Math.max(6, place.x - 9); x <= Math.min(MAP_W - 14, place.x + place.w + 5); x++) if (clear(x, y)) spots.push({ x, y, far: Math.hypot(x + 3 - place.x - place.w / 2, y + 2 - place.y - place.h / 2) });
      }
      const { x, y } = spots.reduce((a, b) => (b.far < a.far ? b : a));
      this.#building(x, y, W, H, { floor: GROUND.concrete, doors: [['s', 2]], roof: 'camo', windows: 0 });
      this.#loot('vault', [x + 1, y + 1]);
      this.#loot('guncase', [x + 4, y + 1]);
      for (let ty = y - 1; ty <= y + H + 1; ty++) for (let tx = x - 1; tx <= x + W; tx++) this.reserved[ty * MAP_W + tx] = 1;
      this.vaults.push({ type: 'door', place, id: place.id, x, y, w: W, h: H, door: [[x + 2, y + H - 1], [x + 3, y + H - 1]], front: { type: 'door', x: (x + 3) * TILE, y: (y + H + 0.5) * TILE }, containers: this.here.containers });
    }
  }

  #wilderness() {
    const { rng } = this;
    const thick = (x, y) => Math.sin(x * 0.13 + 1.3) * Math.cos(y * 0.17 - 0.6) + Math.sin(x * 0.05 - y * 0.08) * 0.8;
    const clear = (x, y, r) => {
      for (let ty = y - r; ty <= y + r; ty++) for (let tx = x - r; tx <= x + r; tx++) if (this.at(tx, ty) !== OPEN) return false;
      return true;
    };
    for (let i = 0; i < 5200; i++) {
      const x = rng.int(1, MAP_W - 2);
      const y = rng.int(1, MAP_H - 2);
      if (this.reserved[y * MAP_W + x]) continue;
      const density = thick(x, y);
      if (rng.next() > 0.3 + density * 0.42) continue;
      const roll = rng.next();
      if (roll < 0.52 && clear(x, y, 1)) {
        this.#set(x, y, TALL);
        this.trees.push({ x: (x + 0.5) * TILE, y: (y + 0.5) * TILE, r: rng.range(19, 33), variant: rng.int(0, 5), spin: rng.range(0, 6.28) });
      } else if (roll < 0.58 && clear(x, y, 1)) {
        this.#prop('rock', x, y, 1, 1);
      } else if (roll < 0.62 && x < MAP_W - 5 && clear(x + 1, y, 2)) {
        this.#prop('log', x, y, 3, 1);
      } else if (this.at(x, y) === OPEN) {
        this.bushes.push({ x: (x + rng.next()) * TILE, y: (y + rng.next()) * TILE, r: rng.range(8, 15), variant: rng.int(0, 3) });
        for (const [dx, dy] of [[0, 0], [1, 0], [0, 1]]) if (this.at(x + dx, y + dy) === OPEN) this.brush[(y + dy) * MAP_W + x + dx] = 1;
      }
    }
  }

  #edges() {
    const spot = (tx, ty) => {
      const at = this.nearestOpen(tx, ty);
      const x = at % MAP_W;
      return { x: (x + 0.5) * TILE, y: ((at - x) / MAP_W + 0.5) * TILE };
    };
    // Raids start out in the quiet, well away from anywhere people live.
    this.spawns = [
      { side: 'west', ...spot(3, 51) }, { side: 'west', ...spot(3, 3) }, { side: 'west', ...spot(55, 3) },
      { side: 'east', ...spot(146, 96) }, { side: 'east', ...spot(125, 96) }, { side: 'east', ...spot(105, 96) },
    ];
    this.exits = [
      { side: 'west', name: 'West road', ...spot(3, roadY(3)) }, { side: 'west', name: 'Drainage pipe', ...spot(44, 96) }, { side: 'west', name: 'Hunters’ trail', ...spot(4, 8) },
      { side: 'east', name: 'East road', ...spot(146, roadY(146)) }, { side: 'east', name: 'Rail tunnel', ...spot(110, 96) }, { side: 'east', name: 'Ridge path', ...spot(145, 4) },
    ];
  }

  /** Marks which open tiles connect, so a route is never asked for in vain. */
  #openSpaces() {
    this.region = new Int16Array(MAP_W * MAP_H);
    this.from = new Int32Array(MAP_W * MAP_H);
    this.best = new Float32Array(MAP_W * MAP_H);
    this.done = new Uint8Array(MAP_W * MAP_H);
    let id = 0;
    for (let i = 0; i < this.region.length; i++) {
      if (this.region[i] || this.grid[i] !== OPEN) continue;
      id += 1;
      const queue = [i];
      this.region[i] = id;
      for (const at of queue) {
        const x = at % MAP_W;
        const y = (at - x) / MAP_W;
        for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const next = (y + dy) * MAP_W + x + dx;
          if (!this.blocks(x + dx, y + dy) && !this.region[next]) {
            this.region[next] = id;
            queue.push(next);
          }
        }
      }
    }
  }

  #costs() {
    this.cost = new Float32Array(MAP_W * MAP_H);
    for (let y = 0; y < MAP_H; y++) {
      for (let x = 0; x < MAP_W; x++) {
        const i = y * MAP_W + x;
        let near = 0;
        for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]) if (this.blocks(x + dx, y + dy)) near += 1;
        this.cost[i] = (this.ground[i] === GROUND.road ? 1.7 : this.ground[i] === GROUND.bridge ? 1 : 1.35) - Math.min(near, 2) * 0.12 - this.brush[i] * 0.1;
      }
    }
  }
}

const STEPS = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, 1.414], [1, -1, 1.414], [-1, 1, 1.414], [-1, -1, 1.414]];
