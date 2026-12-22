import { ITEMS } from './items.js';

/** A box of squares, like a backpack or the stash: `{ w, h, items }`, where each item knows its x, y and rot. */
export const makeGrid = ({ w, h }) => ({ w, h, items: [] });

export function sizeOf(item, rot = item.rot) {
  const [w, h] = ITEMS[item.id].size;
  return rot ? [h, w] : [w, h];
}

export function fits(grid, item, x, y, rot = item.rot) {
  const [w, h] = sizeOf(item, rot);
  if (x < 0 || y < 0 || x + w > grid.w || y + h > grid.h) return false;
  return grid.items.every((o) => {
    if (o.uid === item.uid) return true;
    const [ow, oh] = sizeOf(o);
    return x + w <= o.x || o.x + ow <= x || y + h <= o.y || o.y + oh <= y;
  });
}

export function put(grid, item, x, y, rot = false) {
  if (!fits(grid, item, x, y, rot)) return false;
  remove(grid, item);
  grid.items.push(Object.assign(item, { x, y, rot }));
  return true;
}

const alike = (a, b) => a.count && a.id === b.id && a.uid !== b.uid && Boolean(a.issued) === Boolean(b.issued);

/** Pours one box of rounds into another. True once nothing is left over. */
function pour(from, into) {
  const some = Math.min(from.count, ITEMS[into.id].stack - into.count);
  into.count += some;
  from.count -= some;
  return from.count === 0;
}

/** Tops up the box of the same rounds on a square, if there is one. */
export function merge(grid, item, x, y) {
  const under = grid.items.find((o) => alike(item, o) && o.x === x && o.y === y);
  return Boolean(under) && pour(item, under);
}

/** Drops an item into the first gap it fits, turning it if that helps. Rounds top up open boxes first. */
export function autoPut(grid, item) {
  if (item.count) for (const o of grid.items) if (alike(item, o) && pour(item, o)) return true;
  for (const rot of ITEMS[item.id].size[0] === ITEMS[item.id].size[1] ? [false] : [false, true]) {
    for (let y = 0; y < grid.h; y++) for (let x = 0; x < grid.w; x++) if (put(grid, item, x, y, rot)) return true;
  }
  return false;
}

export function remove(grid, item) {
  const at = grid.items.findIndex((o) => o.uid === item.uid);
  if (at >= 0) grid.items.splice(at, 1);
  return at >= 0;
}

export const usedSquares = (grid) => grid.items.reduce((sum, i) => sum + ITEMS[i.id].size[0] * ITEMS[i.id].size[1], 0);

/** Packs everything tightly, biggest first. Leaves the grid alone if that somehow fails. */
export function tidy(grid) {
  const before = grid.items.map((i) => ({ i, x: i.x, y: i.y, rot: i.rot }));
  const area = (i) => ITEMS[i.id].size[0] * ITEMS[i.id].size[1];
  const list = [...grid.items].sort((a, b) => area(b) - area(a) || a.id.localeCompare(b.id));
  grid.items = [];
  if (list.every((i) => autoPut(grid, i))) return;
  grid.items = before.map(({ i, x, y, rot }) => Object.assign(i, { x, y, rot }));
}
