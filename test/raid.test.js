import assert from 'node:assert/strict';
import { test } from 'node:test';
import { LEGENDARY, STYLES, TILE } from '../src/config.js';
import { legendaryChance, openCrate, stow } from '../src/loot.js';
import { GameMap } from '../src/map.js';
import { Raid } from '../src/raid.js';
import { makeRng } from '../src/rng.js';
import { bank, equip, newStash } from '../src/stash.js';

const play = (options, each = () => {}) => {
  const raid = new Raid(options);
  while (!raid.result && raid.time < 600) {
    raid.step(1 / 30);
    each(raid);
  }
  return raid;
};

test('every room and exit can be reached on foot', () => {
  for (let seed = 0; seed < 150; seed++) {
    const map = new GameMap(makeRng(seed));
    const from = map.centre(map.start);
    assert.ok(map.exits.length >= 1);
    for (const cell of map.cells) {
      const to = map.centre(cell);
      const path = map.path(from.x, from.y, to.x, to.y);
      assert.ok(cell === map.start || path?.length, `seed ${seed} room ${cell.id}`);
      assert.equal(map.blocks(Math.floor(to.x / TILE), Math.floor(to.y / TILE)), false);
    }
  }
});

test('the same seed plays out the same raid', () => {
  const run = () => play({ seed: 42, gun: 'smg', armor: 'light' }).result;
  assert.deepEqual(run(), run());
});

test('raids always end, in every style', () => {
  for (const style of Object.keys(STYLES)) {
    for (let seed = 0; seed < 12; seed++) assert.ok(play({ seed, style, gun: 'smg' }).result, `${style} ${seed}`);
  }
});

test('dying keeps the pouch and nothing else', () => {
  const raid = new Raid({ seed: 1, gun: 'rifle', armor: 'heavy' });
  raid.bag.pouch.push({ id: 'key', value: 210, rarity: 'rare' });
  raid.bag.pack.push({ id: 'soda', value: 14, rarity: 'common' });
  raid.op.hp = 0;
  raid.step(1 / 30);
  assert.equal(raid.result.survived, false);
  assert.deepEqual(raid.result.kept.map((i) => i.id), ['key']);
  const stash = { ...newStash(), money: 0 };
  bank(stash, raid.result);
  assert.equal(stash.money, 210);
  assert.deepEqual([stash.guns, stash.armors, stash.streak], [[], [], 0]);
});

test('surviving brings gear home and it is used next time', () => {
  const stash = { ...newStash(), money: 0 };
  bank(stash, { survived: true, gun: 'rifle', armor: 'light', kept: [], keptValue: 0 });
  assert.deepEqual(equip(stash), { gun: 'rifle', armor: 'light', bought: [] });
  assert.deepEqual(stash.guns, []);
  assert.deepEqual(equip(stash), { gun: 'pistol', armor: 'none', bought: [] });
});

test('a full pouch drops its least valuable item for a better one', () => {
  const small = (id, value, rarity = 'rare') => ({ id, value, rarity, small: true, icon: 'chip' });
  const bag = { pouch: [small('a', 200), small('b', 300)], pack: [], pouchSlots: 2, packSlots: 5 };
  assert.equal(stow(bag, small('c', 9, 'legendary')), 'pouch');
  assert.deepEqual(bag.pouch.map((i) => i.id), ['c', 'b']);
  assert.deepEqual(bag.pack.map((i) => i.id), ['a']);
  assert.equal(stow(bag, small('d', 100)), 'pack');
});

test('legendaries are never later than promised', () => {
  assert.equal(legendaryChance(LEGENDARY.firstBy - 1, false), 1);
  assert.equal(legendaryChance(LEGENDARY.hardPity - 1, true), 1);
  const rng = makeRng(7);
  const luck = { misses: 0, found: 0 };
  let longest = 0;
  for (let i = 0; i < 40000; i++) {
    longest = Math.max(longest, luck.misses + 1);
    openCrate(rng, 2, luck);
  }
  assert.ok(longest <= LEGENDARY.hardPity);
  assert.ok(luck.found > 330 && luck.found < 520, `found ${luck.found}`);
});

test('commands work: extract now leaves early, and a used command cools down', () => {
  const raid = new Raid({ seed: 3, gun: 'rifle', armor: 'heavy' });
  assert.equal(raid.canUse('grenade'), false);
  assert.equal(raid.use('extract'), true);
  assert.equal(raid.use('extract'), false);
  assert.equal(raid.leaving, true);
  const goal = raid.roomGoal;
  assert.equal(raid.use('push'), true);
  assert.equal(raid.roomGoal, goal + 2);
  assert.equal(raid.leaving, false);
});
