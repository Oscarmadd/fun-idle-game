import { AMMO, ARMORS, GUNS, HELMETS, MODS, MOD_SLOTS, PACKS, RARITIES } from './config.js';
import { CRAFTS } from './crafts.js';
import { h, money } from './dom.js';
import { sizeOf } from './grid.js';
import { ROOMS, missingFor } from './hideout.js';
import { iconFor } from './icons.js';
import { ITEMS, KIND_NAMES, gunStats, useOf, valueOf } from './items.js';

const full = (id) => ARMORS[id]?.points ?? HELMETS[id]?.points;

/** Everything an item is good for right now, most useful first. */
export function purposes(profile, id) {
  const out = [];
  const have = profile.count(id);
  for (const task of profile.openJobs) {
    const n = task.goal.items?.[id];
    if (n) out.push({ job: true, now: have < n, short: `Job: ${task.name}`, text: `Job “${task.name}” needs ${n}. You have ${have} in the stash.` });
  }
  const { planned } = profile;
  for (const [roomId, room] of Object.entries(ROOMS)) {
    const ready = !missingFor(roomId, planned, profile.level).length;
    room.levels.forEach((level, i) => {
      const built = planned[roomId] ?? 0;
      const n = level.needs[id];
      if (n && i >= built) out.push({ now: ready && i === built && have < n, short: `${room.name} level ${i + 1}`, text: `${room.name} level ${i + 1} needs ${n}${ready && i === built ? `. You have ${have} in the stash.` : ', later on.'}` });
    });
  }
  for (const c of CRAFTS) if (c.needs[id] && (planned[c.station] ?? 0) >= c.level) out.push({ now: false, short: `Craft ${c.name}`, text: `${ROOMS[c.station].name} recipe: ${c.name}.` });
  // Nearest needs first, and only as many as anyone will read.
  return out.sort((a, b) => b.now - a.now).slice(0, 6);
}

export function itemPicture(item, extra = {}) {
  return h('img', { src: iconFor(item), alt: ITEMS[item.id].name, draggable: 'false', ...extra });
}

/** One item tile inside a grid. */
function tile(item, { selected, wanted, quest, onpick, onquick, ondrag }) {
  const info = ITEMS[item.id];
  const [w, ht] = sizeOf(item);
  const turned = item.rot;
  const worn = full(item.id) && item.points < full(item.id) * 0.999;
  return h(
    'button',
    {
      class: `item ${selected ? 'on' : ''} ${quest ? 'quest' : ''}`, 'data-uid': item.uid, 'aria-label': quest ? `${info.name}, needed for a job` : info.name, title: quest ? `${info.name} (needed for a job)` : info.name, type: 'button',
      style: { '--x': item.x, '--y': item.y, '--w': w, '--h': ht, '--tint': RARITIES[info.rarity].color },
      onclick: () => onpick?.(item), ondblclick: () => onquick?.(item), onpointerdown: ondrag && ((e) => ondrag(e, item)),
    },
    itemPicture(item, { class: turned ? 'turned' : '', style: { '--iw': info.size[0], '--ih': info.size[1] } }),
    w > 1 && h('span', { class: 'label' }, info.name.replace(/ \(class \d\)/, '')),
    worn && h('span', { class: 'worn' }, `${Math.round((item.points / full(item.id)) * 100)}%`),
    item.count > 0 && h('span', { class: 'worn count' }, String(item.count)),
    item.loaded && h('span', { class: 'worn count' }, String(item.loaded.n)),
    wanted && !quest && h('span', { class: 'needed', title: 'Needed for the hideout' }),
  );
}

export function gridView(grid, name, options) {
  const { selected, wants, quests, ...rest } = options;
  return h(
    'div', { class: 'grid', 'data-grid': name, style: { '--cols': grid.w, '--rows': grid.h } },
    grid.items.map((item) => tile(item, { ...rest, selected: selected === item.uid, wanted: wants?.(item.id), quest: quests?.has(item.uid) })),
  );
}

const GUN_BARS = [
  ['Damage', (g) => (g.damage * g.pellets) / 140, (g) => (g.pellets > 1 ? `${g.damage} × ${g.pellets}` : g.damage)],
  ['Beats armor', (g) => g.pen / 5, (g) => `class ${g.pen}`],
  ['Fire rate', (g) => g.rate / 12, (g) => `${Math.round(g.rate * 60)} rpm`],
  ['Accuracy', (g) => 1 - g.spread / 0.09, (g) => `${Math.round((1 - g.spread / 0.09) * 100)}`],
  ['Aim speed', (g) => 1 - g.aim / 1.9, (g) => `${g.aim.toFixed(2)} s`],
  ['Sight range', (g) => g.view / 580, (g) => `${Math.round(g.view / 16)} m`],
  ['Magazine', (g) => g.mag / 45, (g) => g.mag],
];

export function gunBars(item) {
  const stats = gunStats(item);
  const base = gunStats({ id: item.id, mods: {} });
  return h('dl', { class: 'bars' }, GUN_BARS.map(([label, part, text]) => {
    const now = Math.max(0.02, Math.min(1, part(stats)));
    const was = Math.max(0.02, Math.min(1, part(base)));
    return [h('dt', null, label), h('dd', null, h('i', { style: { '--v': Math.min(now, was) } }), now !== was && h('i', { class: now > was ? 'up' : 'down', style: { '--from': Math.min(now, was), '--v': Math.abs(now - was) } }), h('b', null, String(text(stats))))];
  }));
}

/** The card that explains an item. `actions` are buttons to put at the bottom. */
export function itemCard(profile, item, actions = [], { price, onclose } = {}) {
  const info = ITEMS[item.id];
  const needs = purposes(profile, item.id);
  const armor = ARMORS[item.id] ?? HELMETS[item.id];
  const mod = MODS[item.id];
  return h(
    'section', { class: 'card', 'aria-label': info.name },
    onclose && h('button', { class: 'close', type: 'button', 'aria-label': 'Close', onclick: onclose }, '×'),
    h('div', { class: 'card-art' }, itemPicture(item)),
    h('h3', null, info.name),
    h('p', { class: 'kind' }, h('span', { style: { color: RARITIES[info.rarity].color } }, RARITIES[info.rarity].name), `  ${KIND_NAMES[info.kind]}  ${info.size.join('×')}`),
    h('p', { class: 'about' }, info.about),
    h('h4', null, 'What it’s for'),
    h('ul', { class: 'uses' }, h('li', null, useOf(item.id)), needs.map((n) => h('li', { class: `${n.now ? 'now' : ''} ${n.job ? 'job' : ''}` }, n.text)),
      ['material', 'medical', 'food'].includes(info.kind) && !needs.length && h('li', null, 'Nothing needs this any more, so it is safe to sell.')),
    GUNS[item.id] && gunBars(item),
    GUNS[item.id] && h('p', { class: 'mods' }, MOD_SLOTS.map((slot) => h('span', null, `${slot}: `, h('b', null, item.mods?.[slot] ? ITEMS[item.mods[slot]].name : 'empty')))),
    armor && h('p', { class: 'mods' }, h('span', null, 'protection: ', h('b', null, `class ${armor.class}`)), h('span', null, 'condition: ', h('b', null, `${Math.round(item.points)} of ${armor.points}`))),
    item.loaded && h('p', { class: 'mods' }, h('span', null, 'loaded: ', h('b', null, `${item.loaded.n} ${AMMO[item.loaded.type].name.toLowerCase()} rounds`))),
    item.count > 0 && h('p', { class: 'mods' }, h('span', null, 'in the box: ', h('b', null, `${item.count} of ${info.stack}${info.kind === 'ammo' ? ' rounds' : ''}`))),
    PACKS[item.id] && h('p', { class: 'mods' }, h('span', null, 'holds: ', h('b', null, `${PACKS[item.id].w * PACKS[item.id].h} squares`))),
    item.uses && h('p', { class: 'mods' }, h('span', null, 'works: ', h('b', null, `${item.uses} more ${item.uses === 1 ? 'time' : 'times'}`))),
    mod?.slot && h('p', { class: 'mods' }, h('span', null, 'fits: ', h('b', null, `${mod.slot} slot of any gun`))),
    h('p', { class: 'worth' }, price ? h('span', null, 'Price ', h('b', null, money(price))) : h('span', null, 'Market value ', h('b', null, money(valueOf(item))))),
    h('div', { class: 'actions' }, actions.filter(Boolean).map(([label, run, kind, off]) => h('button', { type: 'button', class: `btn ${kind ?? ''}`, disabled: off, onclick: run }, label))),
  );
}
