import { CREW_JOBS, SHRINE_LIMIT } from './crafts.js';
import { h, money } from './dom.js';
import { FARMS, GROUPS, ROOMS, farmHours, missingFor, nextLevel } from './hideout.js';
import { ITEMS, valueOf } from './items.js';
import { itemPicture } from './items-view.js';
import { collect, craftMinutes, fuelLeft, installCard, offer, powered, recipesFor, refuel, sendCrew, speedOf, startCraft, tankMinutes, waiting } from './workshop.js';

/** 95 becomes "1 h 35 min". */
export function span(minutes) {
  const m = Math.max(1, Math.ceil(minutes));
  if (m < 60) return `${m} min`;
  return m % 60 ? `${Math.floor(m / 60)} h ${m % 60} min` : `${m / 60} h`;
}

/** The hideout screen: every station on the left, the chosen one on the right. */
export class HideoutView {
  station = 'storage';
  /** Items put aside for the shrine. */
  gifts = [];

  constructor(menu) {
    this.menu = menu;
  }

  get p() {
    return this.menu.profile;
  }

  draw() {
    return [
      h('section', { class: 'panel stations' }, this.#power(), h('div', { class: 'scroll', 'data-scroll': 'stations' }, Object.entries(GROUPS).map(([group, name]) => [
        h('h4', null, name),
        h('div', { class: 'station-list' }, Object.keys(ROOMS).filter((id) => ROOMS[id].group === group).map((id) => this.#tile(id))),
      ]))),
      h('section', { class: 'panel station', 'data-scroll': `station-${this.station}` }, this.#station(this.station)),
    ];
  }

  #open(id) {
    this.station = id;
    this.menu.sound.play('click');
    this.menu.render();
    // On a phone the details sit below the list.
    const el = this.menu.root.querySelector('.station');
    if (window.innerWidth < 900) el?.scrollIntoView({ block: 'start', behavior: 'smooth' });
  }

  // ---- The generator and everything at a glance ---------------------------------

  #power() {
    const { p, menu } = this;
    const ready = waiting(p);
    const built = Object.values(p.rooms).reduce((a, b) => a + b, 0);
    const all = Object.values(ROOMS).reduce((n, r) => n + r.levels.length, 0);
    const state = !p.rooms.generator ? 'No generator yet. Crafting runs at a quarter of the speed.'
      : powered(p) ? `Power on, ${span(fuelLeft(p))} of fuel left` : p.base.fuel > 0 ? 'Power switched off' : 'Out of fuel. Crafting runs at a quarter of the speed.';
    return h('div', { class: `power ${powered(p) ? 'live' : ''}` },
      h('h2', null, 'Hideout', h('small', null, `${built} of ${all} upgrades built`)),
      h('p', { class: 'fuel' }, h('b', null, state), p.rooms.generator && h('i', { style: { '--v': p.base.fuel / tankMinutes(p) } })),
      h('div', { class: 'actions' },
        p.rooms.generator && h('button', { type: 'button', class: 'btn', onclick: () => menu.act(() => { p.base.on = !p.base.on; }) }, p.base.on ? 'Switch power off' : 'Switch power on'),
        p.rooms.generator && h('button', { type: 'button', class: 'btn', onclick: () => menu.act(() => (refuel(p) ? null : p.count('fuel') ? 'The tank has no room for another can yet.' : 'There are no jerry cans in the stash.')) }, `Add fuel (${p.count('fuel')} in stash)`),
        ready.length > 0 && h('button', { type: 'button', class: 'btn main', onclick: () => menu.act(() => ready.map((id) => collect(p, id)).find(Boolean) ?? null, 'Moved to the stash') }, `Collect all (${ready.length})`)),
      p.rooms.generator && h('label', { class: 'switch' }, h('input', { type: 'checkbox', checked: p.settings.autoFuel, onchange: (e) => { p.settings.autoFuel = e.target.checked; p.save(); } }), h('span', null, 'Refill from the stash by itself')));
  }

  #tile(id) {
    const { p } = this;
    const room = ROOMS[id];
    const level = p.rooms[id] ?? 0;
    const next = nextLevel(id, p.rooms);
    const build = p.base.builds[id];
    const job = p.base.jobs[id];
    const missing = missingFor(id, p.rooms, p.level);
    const can = next && !build && !missing.length && p.money >= next.money && p.hasAll(next.needs);
    const [note, kind] = build ? [`Building, ${span(build.left)}`, 'busy']
      : waiting(p).includes(id) ? ['Ready to collect', 'done']
        : job ? [`${job.name}, ${span(job.left / speedOf(p, id))}`, 'busy']
          : can ? ['Can be upgraded', 'can']
            : !next ? ['Finished', ''] : missing.length ? [level ? 'Next level locked' : 'Locked', 'shut'] : [level ? 'Needs materials' : 'Not built', ''];
    return h('button', { type: 'button', class: `tile ${kind} ${this.station === id ? 'on' : ''} ${level ? '' : 'unbuilt'}`, onclick: () => this.#open(id) },
      h('b', null, room.name), h('small', null, note),
      h('span', { class: 'pips', 'aria-label': `Level ${level} of ${room.levels.length}` }, room.levels.map((_, i) => h('i', { class: i < level ? 'on' : '' }))));
  }

  // ---- One station ---------------------------------------------------------------

  #station(id) {
    const { p } = this;
    const room = ROOMS[id];
    const level = p.rooms[id] ?? 0;
    return [
      h('h2', null, room.name, h('small', null, level ? `Level ${level} of ${room.levels.length}` : 'Not built')),
      h('p', { class: 'note' }, room.about),
      level > 0 && h('p', { class: 'goal' }, 'Now: ', h('b', null, room.levels[level - 1].gives), room.power && !powered(p) && h('span', { class: 'bad' }, ' (off, needs power)')),
      level > 0 && FARMS[id] && this.#farm(id),
      level > 0 && id === 'crew' && this.#crew(),
      level > 0 && id === 'shrine' && this.#shrine(),
      this.#upgrade(id),
      recipesFor(id).length > 0 && this.#recipes(id, level),
    ];
  }

  #timer(left, total, label) {
    return h('div', { class: 'meter' }, h('i', { style: { '--v': 1 - left / total } }), h('b', null, label));
  }

  #upgrade(id) {
    const { p, menu } = this;
    const room = ROOMS[id];
    const next = nextLevel(id, p.rooms);
    const level = (p.rooms[id] ?? 0) + 1;
    if (!next) return h('p', { class: 'note' }, 'Nothing left to build here.');
    const build = p.base.builds[id];
    if (build) return h('div', { class: 'upgrade' }, h('h4', null, `Building level ${level}`), h('p', { class: 'goal' }, next.gives), this.#timer(build.left, build.total, `${span(build.left)} left`));
    const missing = missingFor(id, p.rooms, p.level);
    return h('div', { class: 'upgrade' },
      h('h4', null, `Level ${level}`), h('p', { class: 'goal' }, next.gives), menu.needs(next.needs),
      missing.length > 0 && h('p', { class: 'note bad' }, `Needs ${missing.join(', ')} first.`),
      h('button', { type: 'button', class: 'btn main', disabled: missing.length > 0 || p.money < next.money || !p.hasAll(next.needs), onclick: () => menu.act(() => p.upgrade(id), next.minutes ? `Work has started on the ${room.name.toLowerCase()}` : `${room.name} is now level ${level}`) },
        `${level > 1 ? 'Upgrade' : 'Build'} for ${money(next.money)}${next.minutes ? `, takes ${span(next.minutes)}` : ''}`));
  }

  #current(id) {
    const { p, menu } = this;
    const job = p.base.jobs[id];
    if (!job) return null;
    if (job.left > 0) {
      const slow = speedOf(p, id) < 1;
      return h('div', { class: 'job-now' }, h('b', null, job.name), this.#timer(job.left, job.total, `${span(job.left / speedOf(p, id))} left`), slow && h('p', { class: 'note bad' }, 'Slow, because there is no power.'));
    }
    return h('div', { class: 'job-now' }, h('b', null, `${job.name}: ready`), h('div', { class: 'haul' }, job.items.map((i) => h('div', null, itemPicture(i), h('b', null, ITEMS[i.id].name)))),
      h('button', { type: 'button', class: 'btn main', onclick: () => menu.act(() => collect(p, id), 'Moved to the stash') }, 'Collect'));
  }

  #recipes(id, level) {
    const { p, menu } = this;
    const recipes = recipesFor(id);
    const busy = p.base.jobs[id];
    return [
      level > 0 && this.#current(id),
      h('h4', null, 'Recipes'),
      h('div', { class: 'recipes' }, recipes.map((c) => {
        const locked = level < c.level;
        return h('div', { class: `recipe ${locked ? 'locked' : ''}` },
          h('div', { class: 'makes' }, itemPicture({ id: c.gives }), h('span', null, h('b', null, `${c.count > 1 ? `${c.count} × ` : ''}${c.name}`), h('small', null, `${span(craftMinutes(p, c) / speedOf(p, id))}, worth ${money(ITEMS[c.gives].value * c.count)}`))),
          h('div', { class: 'from' }, Object.entries(c.needs).map(([need, n]) => h('span', { class: p.count(need) >= n ? 'ok' : '', title: ITEMS[need].name }, itemPicture({ id: need }), h('small', null, `${p.count(need)}/${n} ${ITEMS[need].name}`)))),
          h('button', { type: 'button', class: 'btn', disabled: locked || Boolean(busy) || !p.hasAll(c.needs), onclick: () => menu.act(() => startCraft(p, c.id), `Started: ${c.name}`) }, locked ? `Level ${c.level}` : busy ? 'Busy' : 'Craft'));
      })),
    ];
  }

  #farm(id) {
    const { p, menu } = this;
    const farm = p.base.farms[id];
    const { item, cap } = FARMS[id];
    const hours = farmHours(id, p.rooms, p.base.cards);
    const full = farm.ready >= cap;
    const idle = id === 'crypto' && (!p.base.cards ? 'Install a graphics card to start mining.' : !powered(p) && 'Stopped, because there is no power.');
    return h('div', { class: 'job-now' },
      h('b', null, `${farm.ready} of ${cap} ${ITEMS[item].name.toLowerCase()} waiting`),
      idle ? h('p', { class: 'note bad' }, idle) : full ? h('p', { class: 'note bad' }, 'Full. Collect to carry on.') : this.#timer(1 - farm.part, 1, `Next in ${span((1 - farm.part) * hours * 60)}`),
      h('div', { class: 'actions' },
        h('button', { type: 'button', class: 'btn main', disabled: !farm.ready, onclick: () => menu.act(() => collect(p, id), 'Moved to the stash') }, 'Collect'),
        id === 'crypto' && h('button', { type: 'button', class: 'btn', disabled: !p.count('gpu') || p.base.cards >= p.effects.cards, onclick: () => menu.act(() => installCard(p), 'Graphics card installed') }, `Install a graphics card (${p.count('gpu')} in stash)`)),
      id === 'crypto' && h('p', { class: 'note' }, `${p.base.cards} of ${p.effects.cards} cards installed. More cards mine faster.`));
  }

  #crew() {
    const { p, menu } = this;
    const busy = p.base.jobs.crew;
    return [this.#current('crew'), !busy && h('div', { class: 'recipes' }, CREW_JOBS.map((c) => {
      const locked = p.rooms.crew < c.level;
      const cost = [c.money && money(c.money), ...Object.entries(c.needs).map(([id, n]) => `${n} × ${ITEMS[id].name} (you have ${p.count(id)})`)].filter(Boolean).join(', ');
      return h('div', { class: `recipe trip ${locked ? 'locked' : ''}` }, h('div', null, h('b', null, c.name), h('small', null, `${span(c.minutes)}. Usually brings back ${money(c.worth[0])} to ${money(c.worth[1])}`)), h('small', null, `Costs ${cost}`),
        h('button', { type: 'button', class: 'btn', disabled: locked || p.money < c.money || !p.hasAll(c.needs), onclick: () => menu.act(() => sendCrew(p, c.id), 'The crew has set off') }, locked ? `Level ${c.level}` : 'Send'));
    }))];
  }

  #shrine() {
    const { p, menu } = this;
    if (p.base.jobs.shrine) return this.#current('shrine');
    this.gifts = this.gifts.filter((uid) => p.stash.items.some((i) => i.uid === uid));
    const chosen = this.gifts.map((uid) => p.stash.items.find((i) => i.uid === uid));
    const total = chosen.reduce((s, i) => s + valueOf(i), 0);
    const toggle = (uid) => {
      if (this.gifts.includes(uid)) this.gifts = this.gifts.filter((u) => u !== uid);
      else if (this.gifts.length < SHRINE_LIMIT) this.gifts.push(uid);
      menu.render();
    };
    return h('div', { class: 'job-now' },
      h('p', { class: 'note' }, `Pick up to ${SHRINE_LIMIT} things. They are gone for good, and something worth half to one and a half times as much takes their place. Offerings over ${money(30000)} sometimes bring what you need most.`),
      h('div', { class: 'gifts scroll', 'data-scroll': 'gifts' }, p.stash.items.map((i) => h('button', { type: 'button', class: this.gifts.includes(i.uid) ? 'on' : '', title: `${ITEMS[i.id].name}, ${money(valueOf(i))}`, 'aria-pressed': String(this.gifts.includes(i.uid)), onclick: () => toggle(i.uid) }, itemPicture(i)))),
      h('button', { type: 'button', class: 'btn main', disabled: !chosen.length, onclick: () => menu.act(() => { const error = offer(p, this.gifts); if (!error) this.gifts = []; return error; }, 'You leave it and walk away') }, chosen.length ? `Offer ${chosen.length} for ${money(total)} of value` : 'Nothing chosen'));
  }
}
