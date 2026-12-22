import assert from 'node:assert/strict';
import { test } from 'node:test';
import { autoPut } from '../src/grid.js';
import { ARMORS, HELMETS, SUPPLIES } from '../src/config.js';
import { CRAFTS } from '../src/crafts.js';
import { ROOMS, missingFor, nextLevel } from '../src/hideout.js';
import { ITEMS, makeItem, valueOf } from '../src/items.js';
import { FLEA_LEVEL, askingRate, goingRate } from '../src/market.js';
import { Profile, WORN } from '../src/profile.js';
import { Raid } from '../src/raid.js';
import { playOut } from '../scripts/bot.mjs';
import { TASKS } from '../src/tasks.js';
import { MARKUP, VENDORS, vendorPrice } from '../src/vendors.js';
import { collect, offer, sendCrew, startCraft } from '../src/workshop.js';

const NOW = 1.7e12;
/** A new player with a few things already in the stash to work with. */
const fresh = () => {
  const p = new Profile(null, NOW);
  const spare = [makeItem('longbow', { sight: 'scope8' }), ...['kestrel', 'vest2', 'cap2', 'sling', 'brake', 'fastmag', 'bolts', 'planks', 'pills', 'rifle_std', 'heavy_std', 'pistol_std', 'pistol_std'].map((id) => makeItem(id))];
  for (const item of spare) autoPut(p.stash, item);
  return p;
};
const inStash = (p, id) => p.stash.items.find((i) => i.id === id);
const add = (p, id, mods) => { const item = makeItem(id, mods); assert.ok(autoPut(p.stash, item)); return item; };
const result = (p, survived, extra = {}) => ({ survived, time: 100, kit: p.kit, lootValue: 0, stats: { killList: [], containers: 0, searched: 0, places: [], shots: 0, hits: 0, longest: 0, spotted: 0, treated: 0, walked: 0, vaults: 0, damage: 0, ...extra } });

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
  const rifle = inStash(p, 'longbow');
  assert.equal(p.equip(rifle.uid), null);
  assert.equal(p.kit.second, rifle, 'a second gun goes in the empty slot');
  assert.equal(p.equip(rifle.uid, 'gun'), null);
  assert.deepEqual([p.kit.gun, p.kit.second], [rifle, old]);
  assert.equal(p.equip(inStash(p, 'kestrel').uid, 'gun'), null);
  assert.ok(p.stash.items.includes(rifle));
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

test('a crowded stash keeps the best gear and sells the rest', () => {
  const p = fresh();
  for (let i = 0; i < 30; i++) { const item = makeItem('cap2'); item.points = i / 2; autoPut(p.stash, item); }
  p.sellJunk();
  assert.equal(p.stash.items.filter((i) => i.id === 'cap2').length, 3);
  assert.ok(inStash(p, 'longbow'));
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
  p.level = 30;
  p.tasks.done = ['f2', 'f3'];
  for (const id of Object.keys(VENDORS)) for (const o of p.stockOf(id)) {
    const cost = o.trade ? Object.entries(o.trade).reduce((s, [t, n]) => s + valueOf({ id: t, points: (ARMORS[t] ?? HELMETS[t])?.points }) * MARKUP[ITEMS[t].rarity] * n, 0) : o.price;
    assert.ok(p.bestOffer(o.item).price < cost, `${id} ${o.item.id}: sells for ${p.bestOffer(o.item).price}, costs ${cost}`);
  }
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
  const { sold } = p.catchUp(NOW + 6 * 3600e3);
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
    playOut(raid);
    p.finishRaid(raid.result);
    const uids = p.stash.items.map((o) => o.uid);
    assert.equal(new Set(uids).size, uids.length, `raid ${i}`);
    for (const item of p.stash.items) assert.ok(ITEMS[item.id] && item.x >= 0 && item.y < p.stash.h);
  }
});

const stock = (p, needs) => { for (const [id, n] of Object.entries(needs)) for (let i = 0; i < n; i++) add(p, id); };
const MIN = 60e3;

test('every station can be reached, and asks only for things that exist', () => {
  const levels = {};
  for (let pass = 0; pass < 40; pass++) for (const id in ROOMS) if (nextLevel(id, levels) && !missingFor(id, levels, 99).length) levels[id] = (levels[id] ?? 0) + 1;
  for (const [id, room] of Object.entries(ROOMS)) {
    assert.equal(levels[id], room.levels.length, id);
    for (const l of room.levels) for (const need in l.needs) assert.ok(ITEMS[need], `${id} wants ${need}`);
  }
  for (const c of CRAFTS) for (const id of [c.gives, ...Object.keys(c.needs)]) assert.ok(ITEMS[id], id);
  for (const t of TASKS) for (const id of [t.item, ...Object.keys(t.goal.items ?? {})].filter(Boolean)) assert.ok(ITEMS[id], `${t.id} ${id}`);
});

test('building waits for other stations and takes time', () => {
  const p = fresh();
  p.money = 1e6;
  p.level = 20;
  stock(p, ROOMS.vents.levels[0].needs);
  assert.equal(p.upgrade('vents'), null);
  assert.match(p.upgrade('vents'), /Generator level 1/);
  p.rooms.generator = 1;
  stock(p, ROOMS.vents.levels[1].needs);
  assert.equal(p.upgrade('vents'), null);
  assert.match(p.upgrade('vents'), /already/);
  p.catchUp(NOW + 24 * MIN);
  assert.equal(p.rooms.vents, 1);
  assert.equal(p.catchUp(NOW + 26 * MIN).news.length, 1);
  assert.equal(p.rooms.vents, 2);
});

test('crafting crawls without power and carries on while away', () => {
  const p = fresh();
  p.rooms = { workbench: 1 };
  const recipe = CRAFTS.find((c) => c.gives === 'parts');
  stock(p, { bolts: 4, tape: 2 });
  assert.equal(startCraft(p, recipe.id), null);
  assert.ok(startCraft(p, recipe.id), 'one at a time');
  p.catchUp(NOW + recipe.minutes * MIN * 3.9);
  assert.ok(collect(p, 'workbench'), 'not done yet');
  p.catchUp(NOW + recipe.minutes * MIN * 4.1);
  const had = p.count('parts');
  assert.equal(collect(p, 'workbench'), null);
  assert.equal(p.count('parts'), had + 1);
  p.rooms.generator = 1;
  p.base.fuel = 240;
  startCraft(p, recipe.id);
  p.catchUp(NOW + recipe.minutes * MIN * 5.2);
  assert.equal(collect(p, 'workbench'), null);
});

test('the generator burns out, refills itself and stops the crypto farm', () => {
  const p = fresh();
  p.rooms = { generator: 1, crypto: 1 };
  p.base.cards = 2;
  p.base.fuel = 240;
  p.settings.autoFuel = false;
  p.catchUp(NOW + 48 * 60 * MIN);
  assert.equal(p.base.fuel, 0);
  assert.equal(p.base.farms.crypto.ready, 0, 'four hours is not enough for a coin');
  add(p, 'fuel');
  add(p, 'fuel');
  p.settings.autoFuel = true;
  p.catchUp(NOW + 100 * 60 * MIN);
  assert.equal(p.count('fuel'), 0);
  assert.equal(p.base.farms.crypto.ready, 2);
});

test('crews and the shrine bring back real items', () => {
  const p = fresh();
  p.rooms = { crew: 2, shrine: 1 };
  p.money = 1e5;
  assert.equal(sendCrew(p, 'crew.convoy'), null);
  const gift = add(p, 'gold');
  assert.equal(offer(p, [gift.uid]), null);
  assert.ok(!p.find(gift.uid));
  p.catchUp(NOW + 200 * MIN);
  assert.ok(p.base.jobs.crew.items.length && p.base.jobs.shrine.items.length);
  const again = new Profile(JSON.parse(JSON.stringify(p)), NOW + 200 * MIN);
  assert.equal(collect(again, 'crew'), null);
  assert.equal(again.base.jobs.crew, undefined);
});

test('a save from before the big hideout still loads', () => {
  const old = JSON.parse(JSON.stringify(fresh()));
  delete old.base;
  delete old.scavAt;
  old.income = { at: NOW };
  old.rooms = { medbay: 3, workbench: 2, storage: 2, radio: 2, generator: 2 };
  old.settings = { volume: 0.2, plan: [], autoSell: true, autoRaid: false, sound: false };
  const p = new Profile(old, NOW);
  assert.equal(p.settings.volume, 0.2);
  assert.equal(p.settings.autoFuel, true);
  assert.equal(p.stash.h, 26);
  p.catchUp(NOW + 1e6);
});

test('some vendors only open up later, and trades take items', () => {
  const p = fresh();
  assert.ok(!p.vendorOpen('contractor'));
  assert.ok(p.stockOf('contractor').every((o) => o.locked));
  assert.ok(!p.openJobs.some((t) => t.vendor === 'contractor'));
  p.level = 13;
  p.tasks.done.push('f3');
  assert.ok(p.vendorOpen('contractor'));
  assert.ok(p.buy('contractor', 'kr5'), 'no tags yet');
  for (let i = 0; i < 6; i++) add(p, 'tag');
  assert.equal(p.buy('contractor', 'kr5'), null);
  assert.equal(p.count('tag'), 0);
});

test('a scav run risks nothing and then needs a rest', () => {
  const p = fresh();
  p.settings.autoSell = false;
  const { gun } = p.kit;
  const skills = JSON.stringify(p.skills);
  let kept = 0;
  for (let i = 1; i <= 12; i++) {
    const raid = new Raid(p.scavSetup(i));
    playOut(raid);
    const before = p.stash.items.length + p.money;
    p.finishScav(raid.result, NOW);
    if (raid.result.survived) { kept += 1; assert.ok(p.stash.items.length + p.money > before); }
  }
  assert.ok(kept > 0);
  assert.equal(p.kit.gun, gun);
  assert.equal(JSON.stringify(p.skills), skills);
  assert.equal(Math.round(p.scavMinutes(NOW)), 20);
});

test('gearing up packs rounds that fit and fills the magazine', () => {
  const p = fresh();
  p.kit.pockets.items = [];
  p.kit.gun = makeItem('vk308');
  p.kit.second = null;
  p.gearUp();
  assert.ok(p.kit.gun.loaded.n > 0);
  assert.ok(p.roundsFor(p.kit.gun) > 0);
  p.kit.gun.loaded.n = 1;
  p.raidSetup(1);
  assert.ok(p.kit.gun.loaded.n > 1);
});

test('someone with nothing is lent a pistol, which is worth nothing and goes back', () => {
  const p = fresh();
  p.kit.gun = p.kit.second = null;
  p.kit.pockets.items = [];
  const { kit } = p.raidSetup(1);
  assert.equal(kit.gun.id, 'pm9');
  assert.ok(kit.gun.loaded.n > 0);
  assert.equal(p.repairCost(kit.gun), 0);
  p.finishRaid(result(p, true), NOW);
  assert.equal(p.kit.gun, null);
  assert.ok(![...p.kit.pockets.items, ...p.stash.items].some((i) => i.issued));
});

test('rounds stay packed after getting out', () => {
  const p = fresh();
  const boxes = p.kit.pockets.items.length;
  assert.ok(boxes > 0);
  p.finishRaid(result(p, true), NOW);
  assert.equal(p.kit.pockets.items.length, boxes);
});

test('insurance costs money, and sends gear back later', () => {
  const p = fresh();
  p.settings.autoSell = false;
  p.settings.cover = 'basic';
  p.money = 100000;
  const price = p.coverPrice('basic');
  const guns = [];
  for (let i = 0; i < 25; i++) {
    p.kit.gun = makeItem('kr5');
    guns.push(p.kit.gun.uid);
    p.money = 100000;
    p.raidSetup(i);
    p.finishRaid(result(p, false), NOW);
  }
  assert.ok(price > 0 && p.money < 100000);
  assert.ok(p.claims.length > 5);
  const again = new Profile(JSON.parse(JSON.stringify(p)), NOW);
  again.stash.h = 90;
  assert.equal(again.catchUp(NOW + 60e3).news.length, 0);
  assert.ok(again.catchUp(NOW + 5 * 3600e3).news.length > 5);
  assert.equal(again.claims.length, 0);
  assert.ok(again.stash.items.some((i) => guns.includes(i.uid)));
});

test('without insurance nothing is charged and nothing comes back', () => {
  const p = fresh();
  const { money } = p;
  p.raidSetup(1);
  assert.equal(p.money, money);
  p.finishRaid(result(p, false), NOW);
  assert.equal(p.claims.length, 0);
});

test('keys stay home, wear down and disappear when used up', () => {
  const p = fresh();
  p.settings.autoSell = false;
  const key = add(p, 'key_farm');
  assert.ok(p.raidSetup(1).keys.includes(key));
  assert.ok(p.stash.items.includes(key));
  key.uses = 0;
  p.finishRaid(result(p, false), NOW);
  assert.equal(inStash(p, 'key_farm'), undefined);
});

test('a save from before night raids and insurance still loads and raids', () => {
  const old = JSON.parse(JSON.stringify(fresh()));
  delete old.next;
  delete old.claims;
  delete old.kit.eyes;
  for (const key of ['night', 'ammo', 'cover']) delete old.settings[key];
  const p = new Profile(old, NOW);
  p.catchUp(NOW);
  p.gearUp();
  const raid = new Raid(p.raidSetup(4));
  playOut(raid);
  p.finishRaid(raid.result, NOW);
  assert.equal(p.record.raids, 1);
});

test('only as many items as a job asks for are marked to hand in', () => {
  const p = fresh();
  const task = p.openJobs.find((t) => t.goal.items);
  assert.ok(task, 'a new player has a job that wants items');
  const [id, n] = Object.entries(task.goal.items)[0];
  p.stash.items = p.stash.items.filter((i) => i.id !== id);
  const wanted = p.openJobs.reduce((sum, t) => sum + (t.goal.items?.[id] ?? 0), 0);
  assert.ok(p.jobShort(id) && n > 0);
  const found = makeItem(id);
  autoPut(p.kit.packGrid, found);
  assert.ok(p.handIns(p.kit.packGrid).has(found.uid));
  for (let i = 0; i < wanted; i++) add(p, id);
  assert.ok(!p.jobShort(id));
  assert.equal(p.handIns(p.kit.packGrid).size, p.handIns().size);
  assert.ok(!p.handIns(p.kit.packGrid).has(found.uid), 'the stash already has enough');
});

test('job places are marked until that part of the job is done', () => {
  const p = fresh();
  assert.ok(p.jobPlaces().clinic, 'the first medic job is at the clinic');
  for (const t of p.openJobs) p.tasks.progress[t.id] = 999;
  assert.deepEqual(p.jobPlaces(), {});
});

test('resetting goes back to a new player but keeps the sound settings', () => {
  const p = fresh();
  const { settings } = p;
  Object.assign(p, { money: 5, level: 20, xp: 9, scavAt: 9e15 });
  p.tasks.done.push('g1');
  p.rooms.storage = 2;
  p.stash.items = [];
  Object.assign(settings, { volume: 0.2, night: true, plan: ['farm'] });
  p.reset();
  const plain = (x) => [x.money, x.level, x.xp, x.scavAt, x.tasks, x.rooms, x.stash.items.map((i) => i.id), x.kit.gun.id, x.record];
  assert.deepEqual(plain(p), plain(new Profile(null)));
  assert.equal(p.settings, settings);
  assert.deepEqual([settings.volume, settings.night, settings.plan], [0.2, false, []]);
});

test('nothing done on a drifter run counts towards a job', () => {
  const p = fresh();
  p.level = 40;
  const kinds = ['scav', 'guard', 'deserter', 'rival', 'boss', 'vesna', 'heron', 'butcher'];
  // Walk every vendor's list, so each job gets its turn at being the open one.
  while (p.openJobs.length) {
    const { kit } = p.scavSetup(1);
    const places = p.openJobs.map((t) => t.goal.place).filter(Boolean);
    p.finishScav({ survived: true, night: true, kit, lootValue: 0, stats: { killList: kinds.map((kind) => ({ kind, gun: 'longbow', range: 99 })), places, searched: 50, containers: 50, vaults: 9, longest: 99 } });
    assert.deepEqual(p.tasks.progress, {});
    p.tasks.done.push(...p.openJobs.map((t) => t.id));
  }
  assert.equal(p.tasks.done.length, TASKS.length);
});

test('a new player starts with an empty stash and can still go out', () => {
  const p = new Profile(null, NOW);
  assert.deepEqual(p.stash.items, []);
  assert.equal(p.money, 25000);
  assert.equal(p.raidSetup(1).kit.gun.id, 'kr5');
  p.finishRaid(result(p, false));
  assert.equal(p.kit.gun, null);
  assert.equal(p.raidSetup(2).kit.gun.id, 'pm9', 'after losing it all there is a loaned pistol');
});

test('healing and grenades are bought, packed, kept between raids and lost on death', () => {
  const p = fresh();
  assert.equal(p.buy('medic', 'medkit'), null);
  p.gearUp();
  const carried = (id) => [...p.kit.pockets.items, ...p.kit.packGrid.items].filter((i) => i.id === id).reduce((n, i) => n + i.count, 0);
  for (const [id, n] of Object.entries(SUPPLIES)) assert.equal(carried(id), n, id);
  assert.ok(inStash(p, 'medkit'), 'one box is enough to take');
  p.finishRaid(result(p, true));
  assert.equal(carried('medkit'), 2, 'what is left stays in the bag');
  p.finishRaid(result(p, false));
  assert.equal(carried('medkit'), 0);
  assert.ok(inStash(p, 'medkit'));
});

test('building supplies cost far more than they sell for, from vendors and on the flea market', () => {
  const p = fresh();
  for (const id of ['bolts', 'wires', 'saline', 'stew']) {
    const item = makeItem(id);
    assert.ok(vendorPrice(item) > p.bestOffer(item).price * 6, id);
    assert.ok(askingRate(item, NOW) > goingRate(item, NOW) * 1.8, id);
  }
  assert.equal(askingRate(makeItem('watch'), NOW), goingRate(makeItem('watch'), NOW));
});

test('a borrowed vest goes back with the pistol', () => {
  const p = fresh();
  Object.assign(p.kit, { gun: null, second: null, armor: null });
  assert.equal(p.raidSetup(1).kit.armor.id, 'vest2');
  p.finishRaid(result(p, true));
  assert.equal(p.kit.armor, null);
  p.kit.armor = makeItem('plate3');
  assert.equal(p.raidSetup(2).kit.armor.id, 'plate3', 'your own armor stays on');
});
