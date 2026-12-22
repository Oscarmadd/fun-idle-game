import assert from 'node:assert/strict';
import { test } from 'node:test';
import { autoPut } from '../src/grid.js';
import { ROOMS } from '../src/hideout.js';
import { ITEMS, makeItem, valueOf } from '../src/items.js';
import { FLEA_LEVEL, goingRate } from '../src/market.js';
import { Profile, WORN } from '../src/profile.js';
import { Raid } from '../src/raid.js';
import { TASKS } from '../src/tasks.js';
import { VENDORS } from '../src/vendors.js';

const NOW = 1.7e12;
const fresh = () => new Profile(null, NOW);
const inStash = (p, id) => p.stash.items.find((i) => i.id === id);
const add = (p, id, mods) => { const item = makeItem(id, mods); assert.ok(autoPut(p.stash, item)); return item; };
const result = (p, survived, extra = {}) => ({ survived, time: 100, kit: p.kit, pockets: { items: [] }, lootValue: 0, stats: { killList: [], containers: 0, searched: 0, places: [], shots: 0, hits: 0, longest: 0, spotted: 0, treated: 0, walked: 0, damage: 0, ...extra } });

test('a save survives being written out and read back', () => {
  const p = fresh();
  p.money = 777;
  const again = new Profile(JSON.parse(JSON.stringify(p)), NOW);
  assert.equal(again.money, 777);
  assert.equal(again.kit.gun.id, p.kit.gun.id);
  const uids = again.stash.items.map((i) => i.uid);
  assert.ok(!uids.includes(makeItem('bolts').uid), 'new items must not reuse saved ids');
});

test('equipping swaps with what was worn', () => {
  const p = fresh();
  const old = p.kit.gun;
  assert.equal(p.equip(inStash(p, 'longbow').uid), null);
  assert.equal(p.kit.gun.id, 'longbow');
  assert.ok(p.stash.items.includes(old));
});

test('attachments swap and come off', () => {
  const p = fresh();
  const scope = add(p, 'scope4');
  assert.equal(p.attach(scope.uid), null);
  assert.equal(p.kit.gun.mods.sight, 'scope4');
  assert.ok(inStash(p, 'dot'), 'the old sight goes to the stash');
  assert.equal(p.detach(p.kit.gun.uid, 'sight'), null);
  assert.equal(p.kit.gun.mods.sight, undefined);
});

test('items can’t be dropped on top of each other', () => {
  const p = fresh();
  const [a, b] = p.stash.items;
  assert.ok(p.move(a.uid, 'stash', b.x, b.y, false));
  assert.ok(p.stash.items.includes(a), 'a failed move puts the item back');
});

test('dying loses gear and backpack but keeps the pouch', () => {
  const p = fresh();
  const gold = makeItem('gold');
  autoPut(p.kit.pouch, gold);
  autoPut(p.kit.packGrid, makeItem('watch'));
  p.settings.autoSell = false;
  p.finishRaid(result(p, false));
  for (const slot of WORN) assert.equal(p.kit[slot], null);
  assert.ok(p.stash.items.includes(gold));
  assert.ok(!inStash(p, 'watch'));
});

test('getting out keeps gear and unpacks loot', () => {
  const p = fresh();
  p.settings.autoSell = false;
  autoPut(p.kit.packGrid, makeItem('watch'));
  p.finishRaid(result(p, true));
  assert.ok(p.kit.gun);
  assert.ok(inStash(p, 'watch'));
  assert.equal(p.kit.packGrid.items.length, 0);
});

test('spare loot is sold but needed items are kept', () => {
  const p = fresh();
  for (let i = 0; i < 12; i++) add(p, 'smokes');
  add(p, 'lighter');
  p.sellJunk();
  assert.equal(p.count('smokes'), 0);
  assert.equal(p.count('lighter'), 1, 'a job wants the lighter');
  assert.ok(p.count('bolts') >= 1);
});

test('buying costs money and runs out', () => {
  const p = fresh();
  p.money = 1e6;
  const { price, left } = p.stockOf('gunsmith').find((o) => o.item.id === 'dot');
  for (let i = 0; i < left; i++) assert.equal(p.buy('gunsmith', 'dot'), null);
  assert.equal(p.money, 1e6 - price * left);
  assert.match(p.buy('gunsmith', 'dot'), /Sold out/);
  assert.match(p.buy('gunsmith', 'longbow'), /trust/);
});

test('buying and selling straight back never makes money', () => {
  const p = fresh();
  p.skills.haggling = 1e6;
  for (const id of Object.keys(VENDORS)) for (const o of p.stockOf(id)) assert.ok(p.bestOffer(o.item).price < o.price, o.item.id);
});

test('jobs move on, pay out and raise trust', () => {
  const p = fresh();
  p.finishRaid(result(p, true, { killList: Array.from({ length: 5 }, () => ({ kind: 'scav', range: 5, gun: 'kr5' })) }));
  const { money } = p;
  assert.equal(p.finishTask('g1'), null);
  assert.equal(p.money, money + TASKS.find((t) => t.id === 'g1').money);
  assert.ok(p.finishTask('g1'), 'only once');
  add(p, 'toolkit');
  for (let i = 0; i < 3; i++) add(p, 'bolts');
  assert.equal(p.finishTask('g2'), null);
  assert.equal(p.trust('gunsmith'), 2);
});

test('hideout upgrades use up their materials', () => {
  const p = fresh();
  const [first] = ROOMS.storage.levels;
  p.money = first.money;
  for (const [id, n] of Object.entries(first.needs)) for (let i = 0; i < n; i++) add(p, id);
  const rows = p.stash.h;
  const had = p.count('planks');
  assert.equal(p.upgrade('storage'), null);
  assert.equal(p.count('planks'), had - first.needs.planks);
  assert.equal(p.stash.h, rows + 4);
  assert.equal(p.money, 0);
});

test('the flea market is shut until level 15', () => {
  const p = fresh();
  p.money = 1e6;
  const cheap = p.market.listings.toSorted((a, b) => a.price - b.price)[0];
  assert.match(p.fleaBuy(cheap.item.uid), /level 15/);
  p.level = FLEA_LEVEL;
  assert.equal(p.fleaBuy(cheap.item.uid), null);
  assert.ok(p.stash.items.includes(cheap.item));
  assert.match(p.fleaBuy(cheap.item.uid), /Someone else/);
});

test('fair offers sell to simulated players and silly ones don’t', () => {
  const p = fresh();
  p.level = FLEA_LEVEL;
  p.money = 1e6;
  const fair = add(p, 'watch');
  const silly = add(p, 'drive');
  assert.equal(p.fleaSell(fair.uid, goingRate(fair, NOW) * 0.9), null);
  assert.equal(p.fleaSell(silly.uid, valueOf(silly) * 9), null);
  const sold = p.catchUp(NOW + 6 * 3600e3);
  assert.deepEqual(sold.map((s) => s.item.id), ['watch']);
  assert.deepEqual(p.market.mine.map((o) => o.item.id), ['drive']);
});

test('gearing up fills every empty slot it can', () => {
  const p = fresh();
  p.finishRaid(result(p, false));
  p.gearUp();
  assert.equal(p.kit.gun.id, 'longbow');
  assert.ok(p.kit.armor && p.kit.pack && p.kit.helmet);
});

test('ten raids in a row keep the stash tidy and every item unique', () => {
  const p = fresh();
  for (let i = 1; i <= 10; i++) {
    p.gearUp();
    const raid = new Raid(p.raidSetup(i));
    while (!raid.result) raid.step(1 / 30);
    p.finishRaid(raid.result);
    const uids = p.stash.items.map((o) => o.uid);
    assert.equal(new Set(uids).size, uids.length, `raid ${i}`);
    for (const item of p.stash.items) assert.ok(ITEMS[item.id] && item.x >= 0 && item.y < p.stash.h);
  }
});
