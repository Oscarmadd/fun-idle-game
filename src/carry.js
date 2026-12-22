/**
 * Moving gear about, the same way in the stash and in the middle of a raid.
 *
 * An `owner` has a `kit`, a `grids` object of named grids, and `spill(item)`,
 * which finds a home for whatever a change leaves over, or returns false.
 * Everything here returns an error to show, or null when it worked.
 */
import { MODS, PACKS } from './config.js';
import { autoPut, makeGrid, merge, put, remove } from './grid.js';
import { ITEMS, makeItem } from './items.js';

export const SLOTS = ['gun', 'second', 'armor', 'helmet', 'eyes', 'pack'];
/** What kind of item goes in a slot. */
export const kindOf = (slot) => (slot === 'second' ? 'gun' : slot);
export const GUN_SLOTS = ['gun', 'second'];

export function find(owner, uid) {
  for (const [where, grid] of Object.entries(owner.grids)) {
    const item = grid.items.find((i) => i.uid === uid);
    if (item) return { item, where, grid };
  }
  const slot = SLOTS.find((s) => owner.kit[s]?.uid === uid);
  return slot ? { item: owner.kit[slot], where: slot, slot } : null;
}

export function wearPack(kit, pack) {
  kit.pack = pack;
  kit.packGrid = makeGrid(pack ? PACKS[pack.id] : { w: 0, h: 0 });
}

const spot = ({ x, y, rot }) => ({ x, y, rot });
const putBack = (grid, item, at) => grid.items.push(Object.assign(item, at));

/** Swaps backpacks, but only if what's in the old one fits in the new one. */
function swapPack(owner, found) {
  const { kit } = owner;
  const old = kit.pack;
  const inside = kit.packGrid.items;
  const grid = makeGrid(PACKS[found.item.id]);
  const placed = inside.filter((i) => i !== found.item).map((item) => ({ ...item }));
  if (!placed.every((item) => autoPut(grid, item))) return 'What you are carrying won’t fit in that.';
  remove(found.grid, found.item);
  const before = kit.packGrid;
  kit.pack = found.item;
  kit.packGrid = grid;
  if (!old || owner.spill(old)) return null;
  kit.pack = old;
  kit.packGrid = before;
  found.grid.items.push(found.item);
  return 'There is no room for the old one.';
}

export function equip(owner, uid, into) {
  const found = find(owner, uid);
  const kind = found && ITEMS[found.item.id].kind;
  if (!SLOTS.includes(kind)) return 'That can’t be worn.';
  const { kit } = owner;
  const slot = into && kindOf(into) === kind ? into : kind === 'gun' && kit.gun && !kit.second ? 'second' : kind;
  if (found.slot) {
    // Between the two weapon slots.
    if (kind !== 'gun' || found.slot === slot) return null;
    [kit.gun, kit.second] = [kit.second, kit.gun];
    return null;
  }
  if (slot === 'pack') return swapPack(owner, found);
  const at = spot(found.item);
  const old = kit[slot];
  remove(found.grid, found.item);
  // The old one takes the new one's place if it can.
  if (old && !autoPut(found.grid, old) && !owner.spill(old)) {
    putBack(found.grid, found.item, at);
    return 'There is no room for the old one.';
  }
  kit[slot] = found.item;
  return null;
}

/** Moves an item to another grid, into the first gap or a chosen square. */
export function move(owner, uid, where, x, y, rot) {
  const found = find(owner, uid);
  const grid = owner.grids[where];
  if (!found || !grid) return 'That can’t go there.';
  if (found.slot === 'pack' && (where === 'pack' || owner.kit.packGrid.items.length)) return where === 'pack' ? 'A backpack can’t go inside itself.' : 'Empty the backpack first.';
  const { item, grid: from } = found;
  const at = spot(item);
  if (from) remove(from, item);
  const done = x === undefined ? autoPut(grid, item) : merge(grid, item, x, y) || put(grid, item, x, y, rot);
  if (!done) {
    if (from) putBack(from, item, at);
    return x === undefined ? 'There is no room for that.' : 'It doesn’t fit there.';
  }
  if (found.slot === 'pack') wearPack(owner.kit, null);
  else if (found.slot) owner.kit[found.slot] = null;
  return null;
}

/** Fits an attachment to a gun, putting the old one where the new one was. */
export function attach(owner, modUid, gunUid) {
  const mod = find(owner, modUid);
  const gun = find(owner, gunUid)?.item;
  const slot = mod && MODS[mod.item.id]?.slot;
  if (!slot) return 'That isn’t an attachment.';
  if (!gun?.mods) return 'Equip a gun first.';
  const at = spot(mod.item);
  const old = gun.mods[slot];
  remove(mod.grid, mod.item);
  if (old) {
    const spare = makeItem(old);
    if (!autoPut(mod.grid, spare) && !owner.spill(spare)) {
      putBack(mod.grid, mod.item, at);
      return 'There is no room for the old one.';
    }
  }
  gun.mods[slot] = mod.item.id;
  return null;
}

export function detach(owner, gunUid, slot, where) {
  const gun = find(owner, gunUid)?.item;
  if (!gun?.mods?.[slot]) return null;
  const mod = makeItem(gun.mods[slot]);
  if (!(where && owner.grids[where] && autoPut(owner.grids[where], mod)) && !owner.spill(mod)) return 'There is no room for that.';
  delete gun.mods[slot];
  return null;
}

// ---- Rounds --------------------------------------------------------------------

/** Boxes of one kind of round, in the order they get used up. */
const boxes = (owner, id, from) => from.flatMap((name) => owner.grids[name]?.items.filter((i) => i.id === id).map((item) => ({ item, grid: owner.grids[name] })) ?? []);
const CARRIED = ['pockets', 'pack', 'pouch'];

export const roundsOf = (owner, id, from = CARRIED) => boxes(owner, id, from).reduce((n, b) => n + b.item.count, 0);

/** Takes up to `n` rounds and returns how many there were. */
export function takeRounds(owner, id, n, from = CARRIED) {
  let left = n;
  for (const { item, grid } of boxes(owner, id, from).sort((a, b) => a.item.count - b.item.count)) {
    const some = Math.min(left, item.count);
    item.count -= some;
    left -= some;
    if (!item.count) remove(grid, item);
    if (!left) break;
  }
  return n - left;
}
