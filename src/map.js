import { TILE } from './config.js';

export const CELL_W = 15;
export const CELL_H = 11;
export const COLS = 4;
export const ROWS = 3;
export const MAP_W = COLS * CELL_W + 1;
export const MAP_H = ROWS * CELL_H + 1;

export const FLOOR = 0;
export const WALL = 1;
/** Blocks movement, sight and bullets. */
export const TALL = 2;
/** Blocks movement only. */
export const LOW = 3;

/** w and h are the footprint in tiles. */
export const PROPS = {
  cabinet: { w: 1, h: 1, tall: true },
  counter: { w: 4, h: 1 },
  shelf: { w: 3, h: 1, tall: true },
  car: { w: 4, h: 2 },
  table: { w: 2, h: 1 },
  tank: { w: 1, h: 1, tall: true },
  bench: { w: 3, h: 1 },
  sofa: { w: 2, h: 1 },
  barrel: { w: 1, h: 1 },
  vending: { w: 1, h: 1, tall: true },
  planter: { w: 1, h: 1 },
  dumpster: { w: 2, h: 1 },
  pool: { w: 3, h: 2 },
};

export const ROOMS = {
  arcade: { name: 'Pixel Palace arcade', props: ['cabinet', 'cabinet', 'cabinet', 'cabinet', 'cabinet', 'cabinet', 'counter', 'vending'] },
  bar: { name: 'Last Call bar', props: ['counter', 'counter', 'pool', 'table', 'table', 'vending'] },
  market: { name: 'Night market', props: ['shelf', 'shelf', 'shelf', 'counter', 'vending', 'barrel'] },
  lab: { name: 'Quarantine lab', props: ['tank', 'tank', 'tank', 'bench', 'bench', 'table'] },
  garage: { name: 'Underpass garage', props: ['car', 'car', 'barrel', 'barrel', 'shelf'] },
  alley: { name: 'Rain alley', props: ['dumpster', 'dumpster', 'barrel', 'car', 'vending'], outdoor: true },
  lounge: { name: 'Hotel lounge', props: ['sofa', 'sofa', 'table', 'planter', 'planter', 'counter'] },
  plaza: { name: 'Checkpoint plaza', props: ['car', 'planter', 'planter', 'barrel', 'dumpster'], outdoor: true },
};

const cellIndex = (c, r) => r * COLS + c;

export class GameMap {
  constructor(rng) {
    this.grid = new Uint8Array(MAP_W * MAP_H).fill(FLOOR);
    this.props = [];
    this.crates = [];
    this.cells = [];
    this.#layOutCells(rng);
    this.#measureDepth();
    this.#placeExits(rng);
    this.#furnish(rng);
  }

  at(tx, ty) {
    return tx < 0 || ty < 0 || tx >= MAP_W || ty >= MAP_H ? WALL : this.grid[ty * MAP_W + tx];
  }

  blocks(tx, ty) {
    return this.at(tx, ty) !== FLOOR;
  }

  blocksSight(tx, ty) {
    const t = this.at(tx, ty);
    return t === WALL || t === TALL;
  }

  cellAt(x, y) {
    const c = Math.min(COLS - 1, Math.max(0, Math.floor(x / TILE / CELL_W)));
    const r = Math.min(ROWS - 1, Math.max(0, Math.floor(y / TILE / CELL_H)));
    return this.cells[cellIndex(c, r)];
  }

  centre(cell) {
    return { x: (cell.c * CELL_W + 8.5) * TILE, y: (cell.r * CELL_H + 6.5) * TILE };
  }

  /** A clear straight line for eyes and bullets. */
  sees(x0, y0, x1, y1) {
    const steps = Math.ceil(Math.hypot(x1 - x0, y1 - y0) / 5);
    for (let i = 1; i < steps; i++) {
      const k = i / steps;
      if (this.blocksSight(Math.floor((x0 + (x1 - x0) * k) / TILE), Math.floor((y0 + (y1 - y0) * k) / TILE))) return false;
    }
    return true;
  }

  fits(x, y, radius, flies = false) {
    for (const [ox, oy] of [[-radius, -radius], [radius, -radius], [-radius, radius], [radius, radius]]) {
      const tx = Math.floor((x + ox) / TILE);
      const ty = Math.floor((y + oy) / TILE);
      if (flies ? this.blocksSight(tx, ty) : this.blocks(tx, ty)) return false;
    }
    return true;
  }

  /** Shortest walkable route as a list of points, or null if there is none. */
  path(x0, y0, x1, y1) {
    const start = Math.floor(y0 / TILE) * MAP_W + Math.floor(x0 / TILE);
    const goal = this.#nearestFloor(Math.floor(x1 / TILE), Math.floor(y1 / TILE));
    if (goal < 0) return null;
    const from = new Int32Array(MAP_W * MAP_H).fill(-1);
    from[start] = start;
    const queue = [start];
    for (let i = 0; i < queue.length && from[goal] < 0; i++) {
      const at = queue[i];
      const x = at % MAP_W;
      const y = (at - x) / MAP_W;
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const next = (y + dy) * MAP_W + x + dx;
        if (from[next] < 0 && !this.blocks(x + dx, y + dy)) {
          from[next] = at;
          queue.push(next);
        }
      }
    }
    if (from[goal] < 0) return null;
    const points = [];
    for (let at = goal; at !== start; at = from[at]) {
      const x = at % MAP_W;
      points.push({ x: (x + 0.5) * TILE, y: ((at - x) / MAP_W + 0.5) * TILE });
    }
    return this.#straighten(x0, y0, points.reverse());
  }

  #straighten(x0, y0, points) {
    const out = [];
    let at = { x: x0, y: y0 };
    let i = 0;
    while (i < points.length) {
      let far = i;
      for (let j = i + 1; j < Math.min(points.length, i + 14); j++) if (this.#walkable(at, points[j])) far = j;
      out.push(points[far]);
      at = points[far];
      i = far + 1;
    }
    return out;
  }

  #walkable(a, b) {
    const steps = Math.ceil(Math.hypot(b.x - a.x, b.y - a.y) / 4);
    for (let i = 1; i <= steps; i++) {
      const k = i / steps;
      if (!this.fits(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, 6)) return false;
    }
    return true;
  }

  #nearestFloor(tx, ty) {
    for (let d = 0; d < 6; d++) {
      for (let y = ty - d; y <= ty + d; y++) {
        for (let x = tx - d; x <= tx + d; x++) {
          if (Math.max(Math.abs(x - tx), Math.abs(y - ty)) === d && !this.blocks(x, y)) return y * MAP_W + x;
        }
      }
    }
    return -1;
  }

  #layOutCells(rng) {
    for (let y = 0; y < MAP_H; y++) {
      for (let x = 0; x < MAP_W; x++) {
        if (x % CELL_W === 0 || y % CELL_H === 0) this.grid[y * MAP_W + x] = WALL;
      }
    }
    const kinds = rng.shuffle([...Object.keys(ROOMS), 'arcade', 'market', 'alley', 'garage']);
    for (let r = 0; r < ROWS; r++) {
      for (let c = 0; c < COLS; c++) {
        const kind = kinds[cellIndex(c, r)];
        this.cells.push({ id: cellIndex(c, r), c, r, kind, ...ROOMS[kind], links: [], depth: -1, exit: false });
      }
    }
    // Depth-first walk so that every room connects, then a few extra doors for loops.
    const seen = new Set([0]);
    const walk = (cell) => {
      for (const next of rng.shuffle(this.#neighbours(cell))) {
        if (seen.has(next.id)) continue;
        seen.add(next.id);
        this.#openDoor(cell, next, rng);
        walk(next);
      }
    };
    walk(this.cells[0]);
    for (const cell of this.cells) {
      for (const next of this.#neighbours(cell)) {
        if (next.id > cell.id && !cell.links.includes(next.id) && rng.chance(0.3)) this.#openDoor(cell, next, rng);
      }
    }
  }

  #neighbours({ c, r }) {
    return [[c + 1, r], [c - 1, r], [c, r + 1], [c, r - 1]]
      .filter(([x, y]) => x >= 0 && y >= 0 && x < COLS && y < ROWS)
      .map(([x, y]) => this.cells[cellIndex(x, y)]);
  }

  #openDoor(a, b, rng) {
    a.links.push(b.id);
    b.links.push(a.id);
    const width = rng.chance(0.3) ? 5 : 3;
    if (a.r === b.r) {
      const x = Math.max(a.c, b.c) * CELL_W;
      const y0 = a.r * CELL_H + rng.int(2, CELL_H - 1 - width);
      for (let i = 0; i < width; i++) this.grid[(y0 + i) * MAP_W + x] = FLOOR;
    } else {
      const y = Math.max(a.r, b.r) * CELL_H;
      const x0 = a.c * CELL_W + rng.int(2, CELL_W - 2 - width);
      for (let i = 0; i < width; i++) this.grid[y * MAP_W + x0 + i] = FLOOR;
    }
  }

  #measureDepth() {
    this.start = this.cells[cellIndex(0, 1)];
    this.start.depth = 0;
    const queue = [this.start];
    for (const cell of queue) {
      for (const id of cell.links) {
        if (this.cells[id].depth < 0) {
          this.cells[id].depth = cell.depth + 1;
          queue.push(this.cells[id]);
        }
      }
    }
  }

  #placeExits(rng) {
    const byDepth = [...this.cells].sort((a, b) => b.depth - a.depth);
    const near = rng.pick(this.cells.filter((c) => c.depth === 2 || c.depth === 3));
    this.exits = [...new Set([byDepth[0], near])].map((cell) => {
      cell.exit = true;
      return { cell, ...this.centre(cell) };
    });
  }

  #furnish(rng) {
    for (const cell of this.cells) {
      const x0 = cell.c * CELL_W + 1;
      const y0 = cell.r * CELL_H + 1;
      for (const kind of cell.props) {
        const { w, h, tall } = PROPS[kind];
        for (let tries = 0; tries < 12; tries++) {
          const x = x0 + rng.int(0, CELL_W - 1 - w);
          const y = y0 + rng.int(0, CELL_H - 1 - h);
          if (!this.#free(cell, x, y, w, h)) continue;
          this.#fill(x, y, w, h, tall ? TALL : LOW);
          this.props.push({ kind, x, y, w, h, variant: rng.int(0, 5) });
          break;
        }
      }
      if (cell === this.start) continue;
      const count = rng.int(1, 3);
      for (let n = 0; n < count; n++) {
        for (let tries = 0; tries < 30; tries++) {
          const x = x0 + rng.int(0, CELL_W - 2);
          const y = y0 + rng.int(0, CELL_H - 2);
          if (!this.#free(cell, x, y, 1, 1)) continue;
          this.#fill(x, y, 1, 1, LOW);
          this.crates.push({ x: (x + 0.5) * TILE, y: (y + 0.5) * TILE, tx: x, ty: y, cell, opened: false, corpse: false });
          break;
        }
      }
    }
  }

  /** Keeps a walkable ring around every prop and clears doors and room centres. */
  #free(cell, x, y, w, h) {
    const right = cell.c * CELL_W + CELL_W;
    const bottom = cell.r * CELL_H + CELL_H;
    if (x + w > right || y + h > bottom) return false;
    const cx = cell.c * CELL_W + 8;
    const cy = cell.r * CELL_H + 6;
    if (x <= cx + 1 && x + w > cx - 2 && y <= cy + 1 && y + h > cy - 2) return false;
    for (let ty = y - 1; ty <= y + h; ty++) {
      for (let tx = x - 1; tx <= x + w; tx++) {
        const t = this.at(tx, ty);
        if (t === TALL || t === LOW) return false;
        const onWallLine = tx % CELL_W === 0 || ty % CELL_H === 0;
        if (onWallLine && t === FLOOR) return false;
      }
    }
    return true;
  }

  #fill(x, y, w, h, value) {
    for (let ty = y; ty < y + h; ty++) for (let tx = x; tx < x + w; tx++) this.grid[ty * MAP_W + tx] = value;
  }
}
