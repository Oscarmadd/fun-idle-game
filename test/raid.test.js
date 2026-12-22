import assert from 'node:assert/strict';
import { test } from 'node:test';
import { BODY, ENEMIES, EXTRACT_TIME, LEGENDARY, PLAYER, RESPONSE, ROUNDS, TILE } from '../src/config.js';
import { autoPut, makeGrid } from '../src/grid.js';
import { gunStats, legendaryChance, makeItem } from '../src/items.js';
import { Raid, theValley } from '../src/raid.js';
import { playOut } from '../scripts/bot.mjs';

const loaded = (gun, type = 'std') => Object.assign(gun, { loaded: { type, n: gunStats(gun).mag } });
const filled = (...ids) => {
  const grid = makeGrid({ w: 5, h: 1 });
  for (const id of ids) autoPut(grid, makeItem(id));
  return grid;
};
const kit = () => ({ gun: loaded(makeItem('kr5', { sight: 'dot' })), pockets: filled('rifle_std', 'rifle_std'), armor: makeItem('plate3'), helmet: makeItem('cap2'), pack: makeItem('field'), packGrid: makeGrid({ w: 5, h: 5 }) });
const finish = (raid, each) => playOut(raid, {}, each);
/** A raid with nobody else in it. */
const quiet = (extra) => {
  const raid = new Raid({ seed: 3, kit: { ...kit(), ...extra } });
  raid.enemies = [];
  return raid;
};
const run = (raid, seconds) => { for (let t = 0; t < seconds && !raid.result; t += 1 / 30) raid.step(1 / 30); };

test('every spawn, exit and container can be reached', () => {
  const map = theValley();
  const start = map.spawns[0];
  for (const spot of [...map.spawns, ...map.exits, ...map.containers]) assert.ok(map.path(start.x, start.y, spot.x, spot.y), `${spot.name ?? spot.type} at ${spot.x / TILE},${spot.y / TILE}`);
});

test('a bot can play raids to the end, and never walks through walls', () => {
  for (let seed = 1; seed <= 12; seed++) {
    const raid = finish(new Raid({ seed, kit: kit() }), ({ map, op }) => assert.ok(!map.blocks(Math.floor(op.x / TILE), Math.floor(op.y / TILE)), `seed ${seed}`));
    assert.ok(raid.result, `seed ${seed} got stuck: ${raid.status}`);
  }
});

test('the same seed and the same input play out the same way', () => {
  const [a, b] = [1, 2].map(() => finish(new Raid({ seed: 77, kit: kit() })).result);
  assert.deepEqual([a.survived, a.time, a.stats, a.lootValue], [b.survived, b.time, b.stats, b.lootValue]);
});

test('sprinting is faster than walking until stamina runs out', () => {
  const far = (sprint) => {
    const raid = quiet();
    const { x, y } = raid.op;
    const way = [[1, 0], [-1, 0], [0, 1], [0, -1]].find(([a, b]) => raid.map.walkable({ x, y }, { x: x + a * 160, y: y + b * 160 }));
    Object.assign(raid.input, { x: way[0], y: way[1], sprint });
    run(raid, 1.2);
    return [Math.hypot(raid.op.x - x, raid.op.y - y), raid.op.stamina];
  };
  const [walked] = far(false);
  const [ran, stamina] = far(true);
  assert.ok(ran > walked * 1.3, `${ran} against ${walked}`);
  assert.ok(stamina < 1);
});

test('raids start far from anyone and from anywhere busy', () => {
  const map = theValley();
  for (const s of map.spawns) for (const p of map.places) {
    const gap = Math.hypot(Math.max(p.x * TILE - s.x, 0, s.x - (p.x + p.w) * TILE), Math.max(p.y * TILE - s.y, 0, s.y - (p.y + p.h) * TILE));
    assert.ok(gap > 160, `${p.id} is ${Math.round(gap)} from a start`);
  }
  for (let seed = 1; seed <= 20; seed++) {
    const raid = new Raid({ seed, kit: kit() });
    for (const e of raid.enemies) assert.ok(Math.hypot(e.x - raid.op.x, e.y - raid.op.y) > 500);
  }
});

test('one shot brings a few people, not everybody', () => {
  const raid = new Raid({ seed: 3, kit: kit(), weather: 'clear' });
  raid.enemies = raid.enemies.slice(0, 8);
  raid.enemies.forEach((e, i) => Object.assign(e, { x: raid.op.x + 200 + i * 12, y: raid.op.y, contact: null, heard: null, angle: 0 }));
  raid.input.pressed = 0.18;
  raid.step(1 / 30);
  assert.equal(raid.stats.shots, 1);
  const coming = raid.enemies.filter((e) => e.heard).length;
  assert.ok(coming > 0 && coming <= RESPONSE.most, `${coming} came`);
});

test('shots come out of the magazine, and reloads out of what is carried', () => {
  const raid = quiet();
  const { op } = raid;
  const { mag } = op.stats;
  assert.equal(op.mag, mag);
  raid.input.firing = true;
  run(raid, 0.5);
  raid.input.firing = false;
  const fired = raid.stats.shots;
  assert.ok(fired > 2);
  assert.equal(op.mag, mag - fired);
  const spare = raid.spare();
  assert.ok(raid.reload());
  run(raid, 5);
  assert.equal(op.mag, mag);
  assert.equal(raid.spare(), spare - fired);
});

test('a gun with nothing left clicks instead of firing', () => {
  const raid = quiet();
  raid.kit.pockets.items = [];
  raid.kit.gun.loaded.n = 0;
  raid.input.firing = true;
  raid.step(1 / 30);
  assert.equal(raid.stats.shots, 0);
  assert.ok(raid.events.some((e) => e.type === 'dry'));
  assert.ok(!raid.reload());
});

test('a pistol fires once a click, and a carbine keeps going', () => {
  const shots = (id) => {
    const raid = quiet({ gun: loaded(makeItem(id)) });
    Object.assign(raid.input, { firing: true, pressed: 0.18 });
    run(raid, 1);
    return raid.stats.shots;
  };
  assert.equal(shots('pm9'), 1);
  assert.ok(shots('kr5') > 3);
});

test('switching rounds puts the old ones back in the bag', () => {
  const raid = quiet();
  autoPut(raid.kit.pockets, makeItem('rifle_ap'));
  const total = () => raid.op.gun.loaded.n + raid.spare();
  const before = total();
  assert.ok(raid.cycleRounds());
  run(raid, 5);
  assert.equal(raid.op.gun.loaded.type, 'ap');
  assert.equal(total(), before);
});

test('a second weapon keeps its own magazine', () => {
  const raid = quiet({ second: loaded(makeItem('breaker')) });
  const first = raid.op.gun;
  assert.ok(raid.draw('second'));
  assert.equal(raid.op.gun.id, 'breaker');
  run(raid, 1);
  raid.input.pressed = 0.18;
  run(raid, 0.1);
  assert.equal(raid.op.mag, raid.op.stats.mag - 1);
  assert.ok(raid.draw('gun'));
  assert.equal(raid.op.mag, first.loaded.n);
});

test('everyone who dies leaves their gun and rounds for it', () => {
  const raid = quiet();
  for (const id of ['pm9', 'breaker', 'kr5', 'vk308']) {
    const body = { x: raid.op.x, y: raid.op.y + 4, kind: 'scav', type: ENEMIES.scav, gun: makeItem(id), angle: 0 };
    raid.bodies = [body];
    raid.step(1 / 30);
    raid.input.use = true;
    run(raid, 4);
    assert.ok(raid.looting, id);
    const { items } = raid.looting.grid;
    assert.ok(items.some((i) => i.id === id));
    assert.ok(items.some((i) => i.id.startsWith(ROUNDS[id]) && i.count > 0));
    raid.looting = null;
  }
});

test('attachments go on and come off during a raid, and spare rounds are never lost', () => {
  const raid = quiet();
  const big = makeItem('bigmag');
  autoPut(raid.kit.packGrid, big);
  const { mag } = raid.op.stats;
  const total = () => raid.op.gun.loaded.n + raid.spare();
  const before = total();
  assert.equal(raid.attach(big.uid), null);
  assert.ok(raid.op.stats.mag > mag);
  raid.reload();
  run(raid, 5);
  assert.equal(raid.op.mag, raid.op.stats.mag);
  assert.equal(raid.detach(raid.op.gun.uid, 'magazine'), null);
  assert.equal(raid.op.mag, mag);
  assert.equal(total(), before);
  assert.ok(raid.kit.packGrid.items.some((i) => i.id === 'bigmag'));
});

test('healing uses a medkit and restores the body', () => {
  const raid = quiet({ pockets: filled('medkit') });
  raid.op.body.chest = 40;
  assert.ok(raid.treat('medkit'));
  while (raid.op.action) raid.step(1 / 30);
  assert.equal(raid.supply('medkit'), 1);
  assert.equal(raid.op.body.chest, BODY.chest.hp);
});

test('without bandages, medkits or grenades there is nothing to use', () => {
  const raid = quiet();
  raid.op.body.chest = 40;
  raid.op.bleeding = 1;
  assert.ok(!raid.treat('bandage') && !raid.throwGrenade());
  assert.deepEqual(raid.events.filter((e) => e.type === 'without').map((e) => e.what), ['bandages', 'grenades']);
  assert.equal(raid.op.action, null);
  for (const id of ['bandage', 'grenade']) autoPut(raid.kit.packGrid, makeItem(id));
  assert.ok(raid.throwGrenade());
  assert.equal(raid.supply('grenade'), 1);
  assert.ok(raid.treat('bandage'));
  run(raid, 3);
  assert.ok(raid.op.bleeding === 0 && raid.supply('bandage') === 3);
});

test('bandages and medkits each work without the other', () => {
  for (const id of ['bandage', 'medkit']) {
    const raid = quiet({ pockets: filled(id) });
    assert.ok(!raid.treat(id), 'nothing to treat yet');
    assert.equal(raid.events.at(-1).type, 'unhurt');
    raid.op.body.chest = 20;
    assert.ok(raid.treat(id), `${id} works without bleeding`);
    run(raid, 5);
    assert.ok(raid.op.body.chest > 20);
    raid.op.bleeding = 2;
    assert.ok(raid.treat(id), `${id} works on bleeding`);
    run(raid, 5);
    assert.equal(raid.op.bleeding, 0);
  }
});

test('dropping a medkit half way through using it heals nothing', () => {
  const raid = quiet({ pockets: filled('medkit') });
  raid.op.body.chest = 40;
  raid.treat('medkit');
  raid.drop(raid.kit.pockets.items[0].uid);
  run(raid, 5);
  assert.equal(raid.op.body.chest, 40);
  assert.equal(raid.op.action, null);
});

test('things move between bag, pockets, pouch and ground without going missing', () => {
  const raid = quiet();
  const { packGrid, pouch, pockets } = raid.kit;
  const watch = makeItem('watch');
  autoPut(packGrid, watch);
  const has = (grid) => grid.items.includes(watch);
  assert.equal(raid.move(watch.uid, 'pouch'), null);
  assert.ok(has(pouch) && !has(packGrid));
  assert.equal(raid.move(watch.uid, 'pockets'), null);
  assert.ok(has(pockets) && !has(pouch));
  assert.equal(raid.drop(watch.uid), null);
  assert.ok(!has(pockets));
  assert.equal(raid.piles.length, 1);
  run(raid, 0.1);
  raid.input.use = true;
  run(raid, 0.1);
  assert.equal(raid.take(watch.uid), null);
  assert.ok(has(packGrid));
});

test('standing at an exit gets you out, and staying too long does not', () => {
  const out = quiet();
  Object.assign(out.op, { x: out.exits[0].x, y: out.exits[0].y });
  run(out, EXTRACT_TIME + 0.5);
  assert.ok(out.result.survived);
  const late = quiet();
  late.time = PLAYER.limit;
  late.step(1 / 30);
  assert.equal(late.result.survived, false);
  assert.equal(late.result.killer.how, 'time');
});

test('a scope lets the operator see much farther', () => {
  const far = gunStats(makeItem('longbow', { sight: 'scope8' })).view;
  assert.ok(far > gunStats(makeItem('longbow')).view * 2.5);
});

test('a legendary is guaranteed in the end', () => {
  assert.equal(legendaryChance(LEGENDARY.firstBy - 1, false), 1);
  assert.equal(legendaryChance(0, true), LEGENDARY.chance);
  assert.equal(legendaryChance(LEGENDARY.hardPity - 1, true), 1);
});

test('better rounds change what the gun does', () => {
  const stats = (type) => new Raid({ seed: 3, kit: { ...kit(), gun: loaded(makeItem('kr5'), type) } }).op.stats;
  assert.ok(stats('hp').damage > stats('std').damage);
  assert.equal(stats('ap').pen, stats('std').pen + 2);
});

test('every place has a locked room that opens with its key and nothing else', () => {
  const map = theValley();
  assert.equal(map.vaults.length, map.places.length);
  for (const vault of map.vaults) {
    const attempt = (keys) => {
      const raid = new Raid({ seed: 1, kit: kit(), keys });
      raid.enemies = [];
      assert.ok(map.blocks(...vault.door[0]), 'every raid starts with it locked');
      Object.assign(raid.op, { x: vault.front.x, y: vault.front.y });
      raid.step(1 / 30);
      raid.input.use = true;
      run(raid, 4);
      return raid;
    };
    const key = makeItem(`key_${vault.id}`);
    const { uses } = key;
    assert.equal(attempt([key]).stats.vaults, 1, `${vault.id} never opened`);
    assert.equal(key.uses, uses - 1);
    assert.ok(!map.blocks(...vault.door[0]));
    assert.equal(attempt([makeItem(vault.id === 'farm' ? 'key_motel' : 'key_farm')]).stats.vaults, 0);
  }
});

test('nobody starts a raid inside a locked room, and every boss turns up', () => {
  const seen = new Set();
  for (let seed = 1; seed <= 30; seed++) {
    const raid = new Raid({ seed, kit: kit(), bosses: ['boss', 'butcher', 'vesna', 'heron'] });
    for (const e of raid.enemies) assert.ok(!raid.map.vaultAt(e.x, e.y));
    for (const e of raid.enemies) seen.add(e.kind);
  }
  for (const boss of ['boss', 'butcher', 'vesna', 'heron', 'crew']) assert.ok(seen.has(boss), boss);
});

test('darkness and fog cut the view, and goggles bring it back', () => {
  const view = (extra, eyes) => new Raid({ seed: 2, kit: { ...kit(), eyes: eyes && makeItem(eyes) }, weather: 'clear', ...extra }).op.view;
  const day = view({});
  assert.ok(view({ weather: 'fog' }) < day);
  assert.ok(view({ night: true }) < view({ night: true }, 'torch'));
  assert.ok(view({ night: true }, 'torch') < view({ night: true }, 'nvg'));
  assert.equal(view({ night: true, weather: 'fog' }, 'thermal'), day);
});

test('two people nose to nose can still hit each other', () => {
  const raid = new Raid({ seed: 9, kit: kit(), bosses: [] });
  const [foe] = raid.enemies;
  raid.enemies = [foe];
  Object.assign(foe, { x: raid.op.x + 2, y: raid.op.y });
  for (let i = 0; i < 30 * 10 && !raid.result && foe.hp > 0; i++) {
    raid.input.aim = { x: raid.op.x + 40, y: raid.op.y };
    raid.input.firing = true;
    raid.step(1 / 30);
  }
  assert.ok(foe.hp <= 0 || raid.result, 'they stood there missing each other');
});
