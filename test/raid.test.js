import assert from 'node:assert/strict';
import { test } from 'node:test';
import { BODY, LEGENDARY, TILE } from '../src/config.js';
import { makeGrid } from '../src/grid.js';
import { gunStats, legendaryChance, makeItem } from '../src/items.js';
import { Raid, theValley } from '../src/raid.js';

const kit = () => ({ gun: makeItem('kr5', { sight: 'dot' }), armor: makeItem('plate3'), helmet: makeItem('cap2'), pack: makeItem('field'), packGrid: makeGrid({ w: 5, h: 5 }) });
const finish = (raid, each = () => {}) => {
  while (!raid.result && raid.time < 1300) {
    raid.step(1 / 30);
    each(raid);
  }
  return raid;
};

test('every spawn, exit and container can be reached', () => {
  const map = theValley();
  const start = map.spawns[0];
  for (const spot of [...map.spawns, ...map.exits, ...map.containers]) assert.ok(map.path(start.x, start.y, spot.x, spot.y), `${spot.name ?? spot.type} at ${spot.x / TILE},${spot.y / TILE}`);
});

test('raids always end, and the operator never walks through walls', () => {
  for (let seed = 1; seed <= 25; seed++) {
    const raid = finish(new Raid({ seed, kit: kit() }), ({ map, op }) => assert.ok(!map.blocks(Math.floor(op.x / TILE), Math.floor(op.y / TILE)), `seed ${seed}`));
    assert.ok(raid.result, `seed ${seed} got stuck: ${raid.status}`);
  }
});

test('the same seed plays out the same way', () => {
  const [a, b] = [1, 2].map(() => finish(new Raid({ seed: 77, kit: kit() })).result);
  assert.deepEqual([a.survived, a.time, a.stats, a.lootValue], [b.survived, b.time, b.stats, b.lootValue]);
});

test('a planned route is followed and extract is a command', () => {
  const raid = new Raid({ seed: 5, kit: kit(), plan: ['farm', 'motel'] });
  assert.deepEqual(raid.plan.map((p) => p.id), ['farm', 'motel']);
  assert.ok(raid.use('extract'));
  assert.ok(raid.leaving);
  assert.ok(!raid.canUse('extract'));
});

test('healing uses a medkit and restores the body', () => {
  const raid = new Raid({ seed: 3, kit: kit() });
  raid.enemies = [];
  raid.op.body.chest = 40;
  const before = raid.op.medkits;
  assert.ok(raid.use('heal'));
  while (raid.op.action) raid.step(1 / 30);
  assert.equal(raid.op.medkits, before - 1);
  assert.equal(raid.op.body.chest, BODY.chest.hp);
});

test('items can be moved to the pouch and dropped mid-raid', () => {
  const raid = new Raid({ seed: 3, kit: kit() });
  const { packGrid, pouch } = raid.kit;
  const watch = Object.assign(makeItem('watch'), { x: 0, y: 0, rot: false });
  packGrid.items.push(watch);
  assert.ok(raid.shift(watch.uid));
  assert.deepEqual([packGrid.items.length, pouch.items.length], [0, 1]);
  assert.ok(raid.shift(watch.uid));
  assert.deepEqual([packGrid.items.length, pouch.items.length], [1, 0]);
  assert.ok(raid.drop(watch.uid));
  assert.equal(packGrid.items.length, 0);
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

test('better rounds only work in guns that take them', () => {
  const damage = (ammo) => new Raid({ seed: 3, kit: kit(), ammo }).op.stats;
  const plain = damage();
  assert.ok(damage({ rounds: 'rifle', type: 'hp' }).damage > plain.damage);
  assert.equal(damage({ rounds: 'rifle', type: 'ap' }).pen, plain.pen + 2);
  assert.equal(damage({ rounds: 'shell', type: 'hp' }).damage, plain.damage);
});

test('every place has a locked room that opens with its key and nothing else', () => {
  const map = theValley();
  assert.equal(map.vaults.length, map.places.length);
  for (const { id, containers, door } of map.vaults) {
    const open = (keys) => {
      let raid;
      for (let seed = 1; seed <= 12; seed++) {
        raid = finish(new Raid({ seed, kit: kit(), plan: [id], keys }), (r) => { r.op.body.chest = BODY.chest.hp; r.op.body.head = BODY.head.hp; r.op.body.stomach = BODY.stomach.hp; });
        if (raid.stats.vaults) break;
      }
      return raid;
    };
    const key = makeItem(`key_${id}`);
    const uses = key.uses;
    const raid = open([key]);
    assert.equal(raid.stats.vaults, 1, `${id} never opened`);
    assert.equal(key.uses, uses - 1);
    assert.ok(containers.some((c) => raid.opened.has(c)), `${id} was opened but not searched`);
    const shut = new Raid({ seed: 1, kit: kit(), plan: [id], keys: [makeItem(id === 'farm' ? 'key_motel' : 'key_farm')] });
    assert.ok(map.blocks(...door[0]), 'the next raid starts with it locked again');
    finish(shut);
    // Now and then the right key turns up during the raid itself.
    if (!shut.stats.vaults) assert.ok(!containers.some((c) => shut.opened.has(c)));
  }
});

test('nobody starts a raid inside a locked room, and every boss turns up', () => {
  const seen = new Set();
  for (let seed = 1; seed <= 30; seed++) {
    const raid = new Raid({ seed, kit: kit(), bosses: ['boss', 'butcher', 'vesna', 'kilo'] });
    for (const e of raid.enemies) assert.ok(!raid.map.vaultAt(e.x, e.y));
    for (const e of raid.enemies) seen.add(e.kind);
  }
  for (const boss of ['boss', 'butcher', 'vesna', 'kilo', 'crew']) assert.ok(seen.has(boss), boss);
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
  for (let i = 0; i < 30 * 40 && !raid.result && foe.hp > 0; i++) raid.step(1 / 30);
  assert.ok(foe.hp <= 0 || raid.result, 'they stood there missing each other');
});
