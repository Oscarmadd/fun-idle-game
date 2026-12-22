import { BOSSES, ENEMIES, MODS, MOD_SLOTS, PLAYER, RARITIES, ROUNDS, SUPPLIES, WEATHER } from './config.js';
import { GUN_SLOTS, SLOTS, kindOf, roundsOf } from './carry.js';
import { clock, h, money, plural } from './dom.js';
import { Dragger } from './drag.js';
import { HideoutView } from './hideout-view.js';
import { ROOMS } from './hideout.js';
import { drawOperator, iconFor } from './icons.js';
import { ITEMS, isSpent, valueOf } from './items.js';
import { gridView, itemCard, itemPicture, purposes } from './items-view.js';
import { MAP_H, MAP_W } from './map.js';
import { FLEA_LEVEL, askingRate, goingRate, history } from './market.js';
import { COVER, xpNeed } from './profile.js';
import { SKILLS, SKILL_CAP, skillLevel } from './skills.js';
import { TASKS } from './tasks.js';
import { paintMap } from './terrain.js';
import { VENDORS } from './vendors.js';
import { waiting } from './workshop.js';

const TABS = [['home', 'Main menu'], ['character', 'Character'], ['vendors', 'Vendors'], ['flea', 'Flea market'], ['jobs', 'Jobs'], ['hideout', 'Hideout'], ['skills', 'Skills']];
const DANGER = ['', 'Low', 'Medium', 'High', 'Extreme'];
const SLOT_NAMES = { gun: 'Weapon 1', second: 'Weapon 2', armor: 'Body armor', helmet: 'Helmet', eyes: 'Night gear', pack: 'Backpack' };

const TROPHY_COUNT = Object.values(ITEMS).filter((i) => i.kind === 'trophy').length;

/** Every screen outside a raid. */
export class Menu {
  screen = 'home';
  selected = null;
  vendor = 'gunsmith';
  flea = { view: 'browse', kind: 'all', sort: 'price', price: null };

  constructor(root, profile, map, { deploy, sound, toast }) {
    Object.assign(this, { root, profile, map, deploy, sound, toast });
    this.hideout = new HideoutView(this);
    this.dragger = new Dragger((item, to) => this.#drop(item, to));
    window.addEventListener('keydown', (e) => {
      if (this.root.hidden) return;
      if (e.key === 'Escape') this.selected ? this.pick(null) : this.go('home');
    });
  }

  go(screen) {
    this.sound.play('click');
    this.screen = screen;
    this.resetting = false;
    this.selected = null;
    this.render(true);
  }

  pick(what) {
    this.selected = what;
    this.flea.price = null;
    this.render();
  }

  /** Runs a change that returns an error message or null, then saves and redraws. */
  act(run, done) {
    const error = run();
    this.sound.play(error ? 'click' : 'money');
    if (error) this.toast(error, 'bad');
    else if (done) this.toast(done);
    this.profile.save();
    if (typeof this.selected === 'number' && !this.profile.find(this.selected)) this.selected = null;
    this.render();
  }

  render(fresh = false) {
    const { root } = this;
    if (root.hidden || this.dragger.held) return;
    const kept = fresh ? [] : [...root.querySelectorAll('[data-scroll]')].map((el) => [el.dataset.scroll, el.scrollTop, el.scrollLeft]);
    const screen = { home: () => this.#home(), character: () => this.#character(), vendors: () => this.#vendors(), flea: () => this.#flea(), jobs: () => this.#jobs(), hideout: () => this.hideout.draw(), skills: () => this.#skills(), deploy: () => this.#deploy() }[this.screen]();
    root.replaceChildren(this.#bar(), h('main', { class: `screen ${this.screen}` }, screen));
    for (const [name, top, left] of kept) {
      const el = root.querySelector(`[data-scroll="${name}"]`);
      if (el) [el.scrollTop, el.scrollLeft] = [top, left];
    }
    root.querySelector('.tabs .on')?.scrollIntoView({ block: 'nearest', inline: 'center' });
  }

  get #ready() {
    return this.profile.openJobs.filter((t) => this.profile.taskState(t).ready).length;
  }

  #bar() {
    const { profile: p } = this;
    return h(
      'header', { class: 'bar' },
      h('nav', { class: 'tabs', 'data-scroll': 'tabs', 'aria-label': 'Screens' }, TABS.map(([id, name]) => h(
        'button', { type: 'button', class: this.screen === id ? 'on' : '', 'aria-current': this.screen === id ? 'page' : null, onclick: () => this.go(id) }, name,
        id === 'flea' && !p.fleaOpen && h('small', null, `lvl ${FLEA_LEVEL}`),
        id === 'jobs' && this.#ready > 0 && h('small', { class: 'hot' }, String(this.#ready)),
        id === 'hideout' && waiting(p).length > 0 && h('small', { class: 'hot', title: 'Ready to collect' }, String(waiting(p).length)),
      ))),
      h('div', { class: 'purse' }, h('b', null, money(p.money)), h('span', { class: 'level', title: `${p.xp} of ${xpNeed(p.level)} experience` }, `Level ${p.level}`, h('i', { style: { '--v': p.xp / xpNeed(p.level) } }))),
    );
  }

  // ---- Main menu ------------------------------------------------------------

  #operator(className) {
    const canvas = h('canvas', { class: className, width: 400, height: 840, 'aria-label': 'Your operator' });
    const c = canvas.getContext('2d');
    c.scale(2, 2);
    drawOperator(c, this.profile.kit);
    return canvas;
  }

  #home() {
    const { profile: p } = this;
    const { record } = p;
    const entry = (label, note, run, kind = '') => h('button', { type: 'button', class: `entry ${kind}`, onclick: run }, h('b', null, label), h('span', null, note));
    return [
      h('div', { class: 'home-list' },
        h('h1', null, 'Greyline'),
        h('p', { class: 'tag' }, 'Everything in the valley belongs to whoever walks out with it.'),
        entry('Enter raid', 'Check your gear and go in', () => this.go('deploy'), 'go'),
        this.#scavEntry(entry),
        entry('Character', `${p.stash.items.length} items in the stash`, () => this.go('character')),
        entry('Vendors', 'Buy, sell and earn trust', () => this.go('vendors')),
        entry('Flea market', p.fleaOpen ? `${p.market.listings.length} offers from other players` : `Opens at level ${FLEA_LEVEL}. You are level ${p.level}`, () => this.go('flea'), p.fleaOpen ? '' : 'locked'),
        entry('Jobs', this.#ready ? `${plural(this.#ready, 'job')} ready to hand in` : 'Work from the vendors', () => this.go('jobs')),
        entry('Hideout', waiting(p).length ? `${plural(waiting(p).length, 'station')} ready to collect from` : 'Build, craft and send out crews', () => this.go('hideout')),
        h('div', { class: 'switches' }, this.#switch('Sound', 'sound', (on) => this.sound.enable(on)), this.#switch('Sell spare loot automatically', 'autoSell'), this.#reset()),
      ),
      h('div', { class: 'home-figure' }, this.#operator('figure'),
        h('dl', { class: 'record' }, [['Raids', record.raids], ['Got out alive', record.raids ? `${Math.round((record.survived / record.raids) * 100)}%` : 'None yet'], ['Kills', record.kills], ['Longest shot', `${record.longest} m`], ['Best haul', money(record.best)], ['Trophies', `${p.trophies.length} of ${TROPHY_COUNT}`]].map(([a, b]) => h('div', null, h('dt', null, a), h('dd', null, String(b)))))),
    ];
  }

  /** Out as a drifter: free, random gear, and a wait between goes. */
  #scavEntry(entry) {
    const minutes = Math.ceil(this.profile.scavMinutes());
    return entry('Drifter run', minutes ? `Ready in ${plural(minutes, 'minute')}` : 'Ready. Random gear, nothing of yours at risk', () => (minutes ? this.toast(`Your drifter is resting for ${plural(minutes, 'more minute')}.`, 'bad') : this.deploy(true)), minutes ? 'locked' : 'scav');
  }

  /** Starting over takes two clicks, because there is no way back. */
  #reset() {
    const ask = (on) => { this.resetting = on; this.render(); };
    if (!this.resetting) return h('button', { type: 'button', class: 'mini reset', onclick: () => ask(true) }, 'Reset progress');
    const p = this.profile;
    return h('div', { class: 'reset-ask', role: 'alertdialog', 'aria-label': 'Reset progress' },
      h('p', null, h('b', null, 'Start again from level 1?'), ` You lose your ${money(p.money)}, stash, gear, jobs, skills and hideout for good.`),
      h('button', { type: 'button', class: 'btn danger', onclick: () => {
        p.reset();
        this.resetting = false;
        this.vendor = 'gunsmith';
        this.flea = { view: 'browse', kind: 'all', sort: 'price', price: null };
        this.hideout = new HideoutView(this);
        this.toast('Progress reset. You are starting fresh.');
        this.go('home');
      } }, 'Yes, reset everything'),
      h('button', { type: 'button', class: 'btn', onclick: () => ask(false) }, 'Keep my progress'));
  }

  #switch(label, key, then) {
    const { settings } = this.profile;
    return h('label', { class: 'switch' }, h('input', { type: 'checkbox', checked: settings[key], onchange: (e) => { settings[key] = e.target.checked; then?.(settings[key]); this.profile.save(); } }), h('span', null, label));
  }

  // ---- Character: loadout, backpack and stash ------------------------------------

  #gridOptions(extra = {}) {
    const { pouch, packGrid, pockets } = this.profile.kit;
    return {
      quests: this.profile.handIns(pouch, packGrid, pockets),
      selected: this.selected, wants: (id) => purposes(this.profile, id).some((n) => n.now && !n.job),
      onpick: (item) => this.dragger.moved || this.pick(this.selected === item.uid ? null : item.uid),
      onquick: (item) => this.#quick(item), ondrag: (e, item) => this.dragger.start(e, item), ...extra,
    };
  }

  /** Double-click: wear it, fit it, or send it to the other side. */
  #quick(item) {
    const { profile: p } = this;
    const found = p.find(item.uid);
    if (!found) return;
    const { kind } = ITEMS[item.id];
    if (found.where !== 'stash') this.act(() => p.move(item.uid, 'stash'));
    else if (SLOTS.includes(kind)) this.act(() => p.equip(item.uid));
    else if (kind === 'mod') this.act(() => p.attach(item.uid));
    else this.act(() => p.move(item.uid, isSpent(item) ? 'pockets' : 'pack') && p.move(item.uid, isSpent(item) ? 'pack' : 'pockets'));
  }

  #character() {
    const { profile: p } = this;
    const { kit } = p;
    const slot = (name) => {
      const item = kit[name];
      return h('div', { class: `slot slot-${name} ${item && this.selected === item.uid ? 'on' : ''}`, 'data-slot': name },
        h('span', { class: 'slot-name' }, SLOT_NAMES[name]),
        item ? h('button', { type: 'button', class: 'worn-item', title: ITEMS[item.id].name, 'data-uid': item.uid, onpointerdown: (e) => this.dragger.start(e, item, 42), onclick: () => this.dragger.moved || this.pick(item.uid), ondblclick: () => this.act(() => p.unequip(name)) }, itemPicture(item), h('span', null, ITEMS[item.id].name))
          : h('span', { class: 'empty' }, name === 'gun' && !kit.second ? 'None. You’ll be lent a PM-9.' : 'Empty'),
        item?.mods && modSlots(item, name));
    };
    const modSlots = (gun, name) => h('div', { class: 'gun-mods' }, MOD_SLOTS.map((s) => {
      const id = gun.mods[s];
      const spare = p.stash.items.filter((i) => MODS[i.id]?.slot === s);
      return h('button', { type: 'button', class: id ? 'full' : '', 'data-slot': name, title: id ? `Take off the ${ITEMS[id].name}` : `Fit something from the stash`, onclick: () => (id ? this.act(() => p.detach(gun.uid, s)) : spare.length ? this.act(() => p.attach(spare[0].uid, gun.uid)) : this.toast(`No spare ${s} attachments in the stash.`, 'bad')) },
        id ? itemPicture({ id }) : h('i', null, '+'), h('span', null, id ? ITEMS[id].name : `${s}${spare.length ? ` (${spare.length})` : ''}`));
    }));
    const value = SLOTS.reduce((s, n) => s + (kit[n] ? valueOf(kit[n]) : 0), 0) + [...kit.packGrid.items, ...kit.pockets.items].reduce((s, i) => s + valueOf(i), 0);
    return [
      h('section', { class: 'panel doll' }, h('h2', null, 'Loadout'), h('div', { class: 'doll-body' }, this.#operator('figure small'), h('div', { class: 'slots' }, ['gun', 'second', 'helmet', 'eyes', 'armor', 'pack'].map(slot))),
        h('p', { class: 'note' }, 'At risk if you die: ', h('b', null, money(value)))),
      h('section', { class: 'panel carry' },
        h('h2', null, 'Backpack', kit.packGrid.items.length > 0 && h('button', { type: 'button', class: 'mini', onclick: () => this.act(() => p.unload()) }, 'Empty into stash')),
        kit.pack ? gridView(kit.packGrid, 'pack', this.#gridOptions()) : h('p', { class: 'note' }, 'No backpack. You can only fill your pockets.'),
        h('h2', null, 'Pockets'), gridView(kit.pockets, 'pockets', this.#gridOptions()), h('p', { class: 'note' }, 'Reloads use any rounds you carry.'),
        h('h2', null, 'Safe pouch'), gridView(kit.pouch, 'pouch', this.#gridOptions()), h('p', { class: 'note' }, 'Kept even if you die.')),
      this.#stash('Stash', [['Tidy', () => this.act(() => p.tidyStash())], p.junk.length > 0 && [`Sell spare (${p.junk.length})`, () => { const before = p.money; this.act(() => { p.sellJunk(); }, null); this.toast(`Sold spare loot for ${money(p.money - before)}`); }]]),
      this.#detail(),
    ];
  }

  #stash(title, buttons = []) {
    return h('section', { class: 'panel stash' }, h('h2', null, title, buttons.filter(Boolean).map(([label, run]) => h('button', { type: 'button', class: 'mini', onclick: run }, label))), h('div', { class: 'scroll', 'data-scroll': 'stash' }, gridView(this.profile.stash, 'stash', this.#gridOptions())));
  }

  #detail() {
    const { profile: p } = this;
    const found = typeof this.selected === 'number' ? p.find(this.selected) : null;
    if (!found) return h('aside', { class: 'detail none' }, h('p', null, 'Pick an item to see what it is and what it’s for.'), h('p', { class: 'mouse' }, 'With a mouse you can also drag items around, press R to turn them, or double-click to equip. Rounds, healing and grenades go in your pockets or backpack.'));
    const { item, where, slot } = found;
    const { kind } = ITEMS[item.id];
    const offer = p.bestOffer(item);
    const cost = p.repairCost(item);
    return h('aside', { class: 'detail' }, itemCard(p, item, [
      !slot && SLOTS.includes(kind) && ['Equip', () => this.act(() => p.equip(item.uid)), 'main'],
      slot && ['Take off', () => this.act(() => p.unequip(slot))],
      kind === 'mod' && ['Fit to weapon', () => this.act(() => p.attach(item.uid)), 'main', !p.kit.gun && !p.kit.second],
      cost > 0 && [`Repair ${money(cost)}`, () => this.act(() => p.repair(item.uid)), '', cost > p.money],
      !slot && where !== 'stash' && ['To stash', () => this.act(() => p.move(item.uid, 'stash'))],
      !slot && where !== 'pack' && p.kit.pack && ['To backpack', () => this.act(() => p.move(item.uid, 'pack'))],
      !slot && where !== 'pockets' && ['To pockets', () => this.act(() => p.move(item.uid, 'pockets'))],
      !slot && where !== 'pouch' && ITEMS[item.id].size[0] * ITEMS[item.id].size[1] <= 4 && ['To pouch', () => this.act(() => p.move(item.uid, 'pouch'))],
      p.fleaOpen && where === 'stash' && ['List on flea', () => { this.flea.view = 'sell'; const uid = item.uid; this.go('flea'); this.pick(uid); }],
      [`Sell ${money(offer.price)}`, () => this.act(() => p.sell(item.uid), `Sold to ${VENDORS[offer.vendor].name} for ${money(offer.price)}`), 'sell'],
    ], { onclose: () => this.pick(null) }));
  }

  #drop(item, to) {
    const { profile: p } = this;
    const { kind } = ITEMS[item.id];
    if (this.root.hidden) return;
    if (to?.grid) this.act(() => p.move(item.uid, to.grid, to.x, to.y, to.rot));
    else if (to?.slot && kind === 'mod' && p.kit[to.slot]?.mods) this.act(() => p.attach(item.uid, p.kit[to.slot].uid));
    else if (to?.slot && kindOf(to.slot) === kind) this.act(() => p.equip(item.uid, to.slot));
    else this.render();
  }

  // ---- Vendors ---------------------------------------------------------------------------

  #vendors() {
    const { profile: p } = this;
    const v = VENDORS[this.vendor];
    const trust = p.trust(this.vendor);
    const stock = p.stockOf(this.vendor);
    const buying = typeof this.selected === 'string' ? stock.find((o) => o.item.id === this.selected) : null;
    const minutes = Math.max(1, Math.ceil(30 - (Date.now() - p.stock.at) / 60e3));
    const job = p.openJobs.find((t) => t.vendor === this.vendor);
    return [
      h('section', { class: 'panel people' }, h('h2', null, 'Vendors'), h('div', { class: 'scroll', 'data-scroll': 'people' }, Object.entries(VENDORS).map(([id, o]) => h('button', { type: 'button', class: `person ${id === this.vendor ? 'on' : ''} ${p.vendorOpen(id) ? '' : 'closed'}`, onclick: () => { this.vendor = id; this.pick(null); } }, h('b', null, o.name), h('span', null, p.vendorOpen(id) ? o.job : this.#opensText(id)), p.vendorOpen(id) && h('span', { class: 'pips', 'aria-label': `Trust level ${p.trust(id)} of 3` }, [1, 2, 3].map((n) => h('i', { class: n <= p.trust(id) ? 'on' : '' }))))))),
      h('section', { class: 'panel shop' },
        h('h2', null, v.name, h('small', null, `Trust ${trust} of 3. Restocks in ${plural(minutes, 'minute')}`)),
        h('p', { class: 'note' }, v.about, ' ', h('b', null, `Pays best for ${this.#paysBest(this.vendor)}.`)),
        !p.vendorOpen(this.vendor) && h('div', { class: 'lock' }, h('b', null, 'Won’t deal with you yet'), h('span', null, `${this.#opensText(this.vendor)}. You are level ${p.level}.`)),
        job && h('button', { type: 'button', class: 'job-line', onclick: () => this.go('jobs') }, h('b', null, `Job: ${job.name}`), h('span', null, this.#progressText(job))),
        h('div', { class: 'scroll wares', 'data-scroll': 'shop' }, stock.map((o) => h('button', { type: 'button', class: `ware ${p.jobShort(o.item.id) ? 'quest' : ''} ${o.locked ? 'locked' : ''} ${this.selected === o.item.id ? 'on' : ''}`, onclick: () => this.pick(o.item.id) },
          itemPicture(o.item), h('b', null, ITEMS[o.item.id].name), h('span', { class: `price ${o.trade ? 'trade' : ''} ${o.price > p.money || (o.trade && !p.hasAll(o.trade)) ? 'short' : ''}` }, o.locked ? `Trust ${o.trust}` : !o.left ? 'Sold out' : o.trade ? this.#tradeText(o.trade) : money(o.price)), !o.locked && h('small', null, `${o.left} left`))))),
      this.#stash('Your stash'),
      buying ? h('aside', { class: 'detail' }, itemCard(p, buying.item, [[buying.locked ? (p.vendorOpen(this.vendor) ? `Needs trust level ${buying.trust}` : this.#opensText(this.vendor)) : buying.trade ? 'Trade' : `Buy for ${money(buying.price)}`, () => this.act(() => p.buy(this.vendor, buying.item.id), `${buying.trade ? 'Traded for' : 'Bought'}: ${ITEMS[buying.item.id].name}`), 'main', buying.locked || !buying.left || buying.price > p.money || (buying.trade && !p.hasAll(buying.trade))]], { price: buying.price, onclose: () => this.pick(null) }), buying.trade && h('div', { class: 'asking' }, h('h4', null, 'Wants in return'), this.needs(buying.trade))) : this.#detail(),
    ];
  }

  #opensText(id) {
    const { level, job } = VENDORS[id].opens;
    const task = TASKS.find((t) => t.id === job);
    const parts = [this.profile.level < level && `level ${level}`, task && !this.profile.tasks.done.includes(job) && `the job “${task.name}”`].filter(Boolean);
    return `Needs ${parts.join(' and ')}`;
  }

  #paysBest(id) {
    const { buys } = VENDORS[id];
    const top = Math.max(...Object.values(buys));
    return Object.keys(buys).filter((k) => buys[k] === top).map((k) => ({ gun: 'weapons', mod: 'attachments', armor: 'armor', helmet: 'helmets', pack: 'bags', material: 'materials', medical: 'medical supplies', food: 'food', valuable: 'valuables', trophy: 'trophies', eyes: 'night gear', key: 'keys', ammo: 'ammunition', supply: 'raid supplies' })[k]).join(', ').replace(/, ([^,]*)$/, ' and $1');
  }

  #tradeText(trade) {
    return Object.entries(trade).map(([id, n]) => h('span', { title: ITEMS[id].name }, `${n}×`, h('img', { src: iconFor({ id }), alt: ITEMS[id].name })));
  }

  // ---- Flea market -----------------------------------------------------------------------------

  #flea() {
    const { profile: p, flea } = this;
    const now = Date.now();
    const kinds = [['all', 'Everything'], ['gun', 'Weapons'], ['mod', 'Attachments'], ['gear', 'Gear'], ['material', 'Materials'], ['medical', 'Medical'], ['food', 'Food'], ['ammo', 'Ammo'], ['supply', 'Raid supplies'], ['key', 'Keys'], ['valuable', 'Valuables']];
    const matches = (l) => flea.kind === 'all' || ITEMS[l.item.id].kind === flea.kind || (flea.kind === 'gear' && ['armor', 'helmet', 'eyes', 'pack'].includes(ITEMS[l.item.id].kind)) || (flea.kind === 'valuable' && ITEMS[l.item.id].kind === 'trophy');
    const off = (l) => l.price / askingRate(l.item, now) - 1;
    const list = p.market.listings.filter(matches).sort({ price: (a, b) => a.price - b.price, deal: (a, b) => off(a) - off(b), time: (a, b) => a.until - b.until }[flea.sort]);
    const views = h('div', { class: 'choices' }, [['browse', 'Browse'], ['sell', 'Sell'], ['mine', `My offers (${p.market.mine.length})`]].map(([id, name]) => h('button', { type: 'button', class: flea.view === id ? 'on' : '', onclick: () => { flea.view = id; this.pick(null); } }, name)));
    const locked = !p.fleaOpen && h('div', { class: 'lock' }, h('b', null, `Opens at level ${FLEA_LEVEL}`), h('span', null, `You are level ${p.level}. Until then you can look, but not trade. Raids, kills and jobs all give experience.`), h('i', { style: { '--v': p.level / FLEA_LEVEL } }));
    const row = (l) => {
      const diff = off(l);
      return h('div', { class: `offer ${p.jobShort(l.item.id) ? 'quest' : ''} ${this.selected === l.item.uid ? 'on' : ''}` },
        h('button', { type: 'button', class: 'offer-item', onclick: () => this.pick(l.item.uid) }, itemPicture(l.item), h('span', null, h('b', { style: { color: RARITIES[ITEMS[l.item.id].rarity].color } }, ITEMS[l.item.id].name), h('small', null, l.seller))),
        h('span', { class: `deal ${diff < -0.12 ? 'good' : diff > 0.2 ? 'bad' : ''}` }, `${diff > 0 ? '+' : ''}${Math.round(diff * 100)}%`),
        h('span', { class: 'ends' }, `${Math.max(1, Math.round((l.until - now) / 60e3))} min`),
        h('button', { type: 'button', class: 'btn main', disabled: !p.fleaOpen || l.price > p.money, onclick: () => this.act(() => p.fleaBuy(l.item.uid), `Bought from ${l.seller}`) }, money(l.price)));
    };
    const body = {
      browse: () => [
        h('div', { class: 'filters' }, h('div', { class: 'choices' }, kinds.map(([id, name]) => h('button', { type: 'button', class: flea.kind === id ? 'on' : '', onclick: () => { flea.kind = id; this.render(); } }, name))),
          h('label', null, 'Sort by ', h('select', { onchange: (e) => { flea.sort = e.target.value; this.render(); } }, [['price', 'lowest price'], ['deal', 'best deal'], ['time', 'ending soon']].map(([v, t]) => h('option', { value: v, selected: flea.sort === v }, t))))),
        h('div', { class: 'offer-head' }, h('span', null, 'Item and seller'), h('span', null, 'Against going rate'), h('span', null, 'Ends in'), h('span', null, 'Price')),
        h('div', { class: 'scroll offers', 'data-scroll': 'offers' }, list.length ? list.map(row) : h('p', { class: 'note' }, 'Nobody is selling that right now.')),
      ],
      sell: () => [h('p', { class: 'note' }, 'Pick something from your stash and name a price. Fair prices sell in a few minutes, high ones take much longer.'), h('div', { class: 'scroll', 'data-scroll': 'stash' }, gridView(p.stash, 'stash', this.#gridOptions({ ondrag: undefined, onquick: undefined })))],
      mine: () => [
        p.market.mine.length ? p.market.mine.map((o) => h('div', { class: 'offer' }, h('span', { class: 'offer-item' }, itemPicture(o.item), h('span', null, h('b', null, ITEMS[o.item.id].name), h('small', null, 'Waiting for a buyer'))), h('span', null), h('b', { class: 'price' }, money(o.price)), h('button', { type: 'button', class: 'btn', onclick: () => this.act(() => p.fleaCancel(o.item.uid)) }, 'Take back'))) : h('p', { class: 'note' }, 'You have nothing listed.'),
        h('h2', null, 'Recent sales'), p.market.log.length ? h('ul', { class: 'log' }, p.market.log.map((s) => h('li', null, h('b', null, s.buyer), ` bought your ${ITEMS[s.id].name} for ${money(s.price)}`))) : h('p', { class: 'note' }, 'Sales will show up here, including ones made while you were in a raid.'),
      ],
    }[flea.view]();
    return [h('section', { class: 'panel market' }, h('h2', null, 'Flea market', h('small', null, 'Other players here are simulated')), locked, views, body), this.#fleaDetail(now)];
  }

  #fleaDetail(now) {
    const { profile: p, flea } = this;
    const listing = p.market.listings.find((l) => l.item.uid === this.selected);
    const mine = !listing && typeof this.selected === 'number' ? p.find(this.selected)?.item : null;
    const item = listing?.item ?? mine;
    if (!item) return h('aside', { class: 'detail none' }, h('p', null, 'Pick an offer to see what it’s for and how its price has moved today.'));
    const points = history(item.id, now);
    const lo = Math.min(...points);
    const hi = Math.max(...points);
    const path = points.map((v, i) => `${i ? 'L' : 'M'}${(i / (points.length - 1)) * 200} ${42 - ((v - lo) / (hi - lo || 1)) * 36}`).join('');
    const chart = h('figure', { class: 'trend' });
    chart.innerHTML = `<svg viewBox="0 0 200 48" preserveAspectRatio="none" aria-hidden="true"><path d="${path}"/></svg>`;
    chart.append(h('figcaption', null, `Last 24 hours: ${money(lo)} to ${money(hi)}`));
    const rate = goingRate(item, now);
    if (listing) return h('aside', { class: 'detail' }, itemCard(p, item, [[p.fleaOpen ? `Buy for ${money(listing.price)}` : `Opens at level ${FLEA_LEVEL}`, () => this.act(() => p.fleaBuy(item.uid), `Bought from ${listing.seller}`), 'main', !p.fleaOpen || listing.price > p.money]], { price: listing.price, onclose: () => this.pick(null) }), chart);
    flea.price ??= rate;
    const ratio = flea.price / rate;
    const wait = ratio > 1.8 ? 'Nobody will pay that' : ratio > 1.4 ? 'Could take hours' : ratio > 1.1 ? 'Should sell within the hour' : 'Should sell in a few minutes';
    const say = h('p', { class: 'note' }, `${wait}. Listing fee ${money(p.fleaFee(flea.price))}. A vendor would pay ${money(p.bestOffer(item).price)}.`);
    const sell = h('div', { class: 'pricing' }, h('label', null, 'Your price', h('input', { type: 'number', min: 1, step: 10, value: flea.price, onchange: (e) => { flea.price = Math.max(1, Math.round(Number(e.target.value) || 1)); this.render(); } })), h('div', { class: 'choices' }, [['Quick', 0.88], ['Fair', 1], ['High', 1.25]].map(([name, k]) => h('button', { type: 'button', onclick: () => { flea.price = Math.round((rate * k) / 10) * 10; this.render(); } }, name))), say);
    return h('aside', { class: 'detail' }, itemCard(p, item, [[p.fleaOpen ? `List for ${money(flea.price)}` : `Opens at level ${FLEA_LEVEL}`, () => this.act(() => p.fleaSell(item.uid, flea.price), 'Listed on the flea market'), 'main', !p.fleaOpen]], { price: rate, onclose: () => this.pick(null) }), sell, chart);
  }

  // ---- Jobs, hideout and skills ---------------------------------------------------------------------

  #progressText(task) {
    const s = this.profile.taskState(task);
    return s.ready ? 'Ready to hand in' : `${s.have} of ${s.need}`;
  }

  #goalText({ goal }) {
    const place = goal.place && this.map.places.find((x) => x.id === goal.place).name;
    const who = { scav: 'scavengers', deserter: 'deserters', guard: 'checkpoint guards', rival: 'rival operators' }[goal.kind];
    if (goal.type === 'kill') return BOSSES[goal.kind] ? `Take down ${ENEMIES[goal.kind].name} at the ${this.map.places.find((x) => x.id === BOSSES[goal.kind].home).name.toLowerCase()}` : `Take down ${goal.count} ${who ?? 'enemies'}${goal.range ? ` from ${goal.range} m or farther` : ''}`;
    if (goal.type === 'visit') return `Reach the ${place} and get out alive${goal.count > 1 ? `, ${goal.count} times` : ''}`;
    if (goal.type === 'vault') return `Open ${goal.count} locked rooms with keys`;
    if (goal.type === 'night') return `Get out alive from ${goal.count} night raids`;
    if (goal.type === 'search') return `Search ${goal.count} containers`;
    if (goal.type === 'build') return `Get the ${ROOMS[goal.room].name.toLowerCase()} to level ${goal.count} in your hideout`;
    if (goal.type === 'craft') return `Craft ${goal.count} things${goal.station ? ` at the ${ROOMS[goal.station].name.toLowerCase()}` : ''}`;
    if (goal.type === 'survive') return `Get out alive ${goal.count} times`;
    return 'Hand over items from your stash';
  }

  /** Little tiles showing how many of each item there are against how many are wanted. */
  needs(needs) {
    return h('div', { class: 'needs' }, Object.entries(needs).map(([id, n]) => {
      const have = this.profile.count(id);
      return h('span', { class: have >= n ? 'ok' : '', title: ITEMS[id].name }, h('img', { src: iconFor({ id }), alt: '' }), h('b', null, `${Math.min(have, n)}/${n}`), h('small', null, ITEMS[id].name));
    }));
  }

  #jobs() {
    const { profile: p } = this;
    return Object.entries(VENDORS).sort(([a], [b]) => p.vendorOpen(b) - p.vendorOpen(a)).map(([id, v]) => {
      if (!p.vendorOpen(id)) return h('section', { class: 'panel job closed' }, h('h2', null, v.name, h('small', null, v.job)), h('p', { class: 'note' }, v.about), h('p', { class: 'goal' }, `${this.#opensText(id)}.`));
      const all = TASKS.filter((t) => t.vendor === id);
      const task = all.find((t) => !p.tasks.done.includes(t.id));
      const done = all.filter((t) => p.tasks.done.includes(t.id)).length;
      const state = task && p.taskState(task);
      return h('section', { class: `panel job ${state?.ready ? 'ready' : ''}` }, h('h2', null, v.name, h('small', null, `${v.job}. ${done} of ${all.length} done`)),
        task ? [h('h3', null, task.name), h('p', { class: 'quote' }, `“${task.text}”`), h('p', { class: 'goal' }, this.#goalText(task)), task.goal.items ? this.needs(task.goal.items) : h('div', { class: 'meter' }, h('i', { style: { '--v': state.have / state.need } }), h('b', null, `${state.have} of ${state.need}`)),
          h('p', { class: 'reward' }, 'Reward: ', h('b', null, money(task.money * p.effects.jobPay)), `, ${task.xp} experience, trust`, task.item && [' and ', h('b', null, ITEMS[task.item].name)]),
          h('button', { type: 'button', class: 'btn main', disabled: !state.ready, onclick: () => this.act(() => p.finishTask(task.id), `Job done: ${task.name}`) }, state.ready ? 'Hand in' : 'Not finished yet')]
          : h('p', { class: 'note' }, 'No more work for now. You have their full trust.'));
    });
  }

  #skills() {
    const { profile: p } = this;
    return h('section', { class: 'panel skill-list' }, h('h2', null, 'Skills', h('small', null, 'These improve by themselves from what your operator does')), Object.entries(SKILLS).map(([id, s]) => {
      const { level, into } = skillLevel(p.skills[id] ?? 0);
      return h('div', { class: 'skill' }, h('b', null, s.name), h('span', { class: 'lvl' }, `${level} of ${SKILL_CAP}`), h('div', { class: 'meter' }, h('i', { style: { '--v': into } })), h('span', null, level ? s.gives(level) : `Next: ${s.gives(1)}`), h('small', null, `Grows by ${s.from}`));
    }));
  }

  // ---- Raid planning ------------------------------------------------------------------------------------

  #deploy() {
    const { profile: p, map } = this;
    const { settings, kit } = p;
    this.picture ??= paintMap(map, 8);
    const jobs = p.jobPlaces();
    const canvas = h('canvas', { class: 'valley', width: this.picture.width, height: this.picture.height, 'aria-hidden': 'true' });
    const c = canvas.getContext('2d');
    c.drawImage(this.picture, 0, 0);
    const toggle = (id) => {
      this.sound.play('click');
      settings.plan = settings.plan.includes(id) ? settings.plan.filter((x) => x !== id) : [...settings.plan, id];
      p.save();
      this.render();
    };
    const rumored = p.next.rumors.map((id) => BOSSES[id].home);
    const about = (o) => [`${DANGER[o.danger]} danger`, p.count(`key_${o.id}`) > 0 && 'You have the key', rumored.includes(o.id) && 'Boss rumored'].filter(Boolean).join('. ');
    const weather = WEATHER[p.next.weather];
    const guns = GUN_SLOTS.map((s) => kit[s]).filter(Boolean);
    const risk = SLOTS.reduce((s, n) => s + (kit[n] ? valueOf(kit[n]) : 0), 0);
    return [
      h('section', { class: 'panel map-panel' }, h('h2', null, 'Ardov valley', h('small', null, 'Pick places to mark on your map. Pink ones have a job')),
        h('div', { class: 'map-wrap' }, canvas, map.places.map((o) => {
          const at = settings.plan.indexOf(o.id);
          return h('button', { type: 'button', class: `pin danger-${o.danger} ${at >= 0 ? 'on' : ''} ${rumored.includes(o.id) ? 'rumored' : ''} ${jobs[o.id] ? 'quest' : ''}`, style: { left: `${((o.x + o.w / 2) / MAP_W) * 100}%`, top: `${((o.y + o.h / 2) / MAP_H) * 100}%` }, onclick: () => toggle(o.id) }, h('i', null, at >= 0 ? String(at + 1) : ''), h('b', null, o.name), h('small', null, about(o)), jobs[o.id] && h('small', { class: 'job' }, `Job: ${jobs[o.id].join(', ')}`));
        }))),
      h('section', { class: 'panel brief' }, h('h2', null, 'When to go'),
        this.#options('night', [[false, 'By day', `${weather.name}. ${weather.note}.`], [true, 'By night', `${weather.name}. ${weather.note}. The dark cuts your view in half, but there is more loot and 25% more experience.`]]),
        p.next.rumors.map((id) => h('p', { class: 'rumor' }, `${BOSSES[id].rumor} ${p.hunting(id) ? 'You have a job to take them down.' : ''}`)),
        h('h2', null, 'Taking in', h('button', { type: 'button', class: 'mini', onclick: () => this.go('character') }, 'Change')),
        h('div', { class: 'taking' }, SLOTS.filter((s) => kit[s] || (s === 'second' ? false : s !== 'eyes' || settings.night)).map((s) => h('div', null, kit[s] ? itemPicture(kit[s]) : h('i', null, '–'), h('span', null, kit[s] ? ITEMS[kit[s].id].name : s === 'gun' ? (kit.second ? 'Nothing in slot 1' : 'A borrowed PM-9') : `No ${SLOT_NAMES[s].toLowerCase()}`)))),
        h('button', { type: 'button', class: 'mini wide', onclick: () => this.act(() => p.gearUp(), 'Filled empty slots, packed what you had or could afford, and repaired your armor') }, 'Fill slots, pack supplies and repair for me'),
        h('h2', null, 'Rounds'),
        guns.length ? guns.map((gun) => {
          const loose = p.roundsFor(gun);
          const n = loose + (gun.loaded?.n ?? 0);
          return h('p', { class: `note rounds-line ${n < 40 && ROUNDS[gun.id] !== 'shell' || n < 12 ? 'short' : ''}` }, `${ITEMS[gun.id].name}: `, h('b', null, `${n} rounds`), n === 0 ? '. You have nothing to fire.' : loose === 0 ? '. That is one magazine and no more.' : '.');
        }) : h('p', { class: 'note' }, 'The borrowed PM-9 comes with one box of rounds, a soft vest, two bandages and a medkit.'),
        h('h2', null, 'Healing and grenades'),
        Object.keys(SUPPLIES).map((id) => {
          const n = roundsOf(p, id);
          return h('p', { class: `note rounds-line ${n ? '' : 'short'}` }, `${ITEMS[id].name}: `, h('b', null, n ? `${n} ${n === 1 ? 'use' : 'uses'}` : 'none'), n || !p.count(id) ? '.' : '. There are some in your stash.');
        }),
        h('h2', null, 'Insurance'),
        this.#options('cover', [['none', 'None', 'What you lose stays lost.'], ...Object.entries(COVER).map(([id, o]) => [id, o.name, p.coverLocked(id) ? `${VENDORS[o.vendor].name} sells this. ${this.#opensText(o.vendor)}.` : `${money(p.coverPrice(id))} a raid to ${VENDORS[o.vendor].name}. If you die, each thing you wear has a ${o.chance * 100}% chance to come back after ${o.minutes >= 120 ? `${o.minutes / 60} hours` : 'an hour'}.`, p.coverLocked(id)])]),
        p.claims.length > 0 && h('p', { class: 'note' }, `${plural(p.claims.length, 'insured item')} on the way back to you.`),
        h('h2', null, 'Before you go'), this.#boost('ration', 'eat', 'Eat a hot ration', '25% more experience'), this.#boost('stims', 'stim', 'Take a stimulant', '20% less damage'),
        h('p', { class: 'note' }, h('b', null, money(risk)), ` is lost if you die or stay past ${PLAYER.limit / 60} minutes.`),
        h('button', { type: 'button', class: 'btn main deploy-go', onclick: () => this.deploy() }, 'Deploy')),
    ];
  }

  /** A row of choices for one setting, with a line about the one that's picked. */
  #options(key, options) {
    const { settings } = this.profile;
    const note = options.find(([id]) => id === settings[key])?.[2];
    return h('div', { class: 'options' },
      h('div', { class: 'choices' }, options.map(([id, name, why, off]) => h('button', { type: 'button', class: `${settings[key] === id ? 'on' : ''} ${off ? 'off' : ''}`, 'aria-pressed': String(settings[key] === id), onclick: () => (off ? this.toast(why, 'bad') : (this.sound.play('click'), settings[key] = id, this.profile.save(), this.render())) }, name))),
      h('p', { class: 'note' }, note));
  }

  #boost(id, key, label, gives) {
    return this.#switch(`${label}: ${gives} (${this.profile.count(id)} in stash)`, key);
  }

  // ---- After a raid ----------------------------------------------------------------------------------------

  /** Shows how a raid went. */
  report(r, again) {
    const { profile: p } = this;
    const close = () => { sheet.remove(); this.root.hidden = false; this.go('home'); };
    const handIns = p.handIns(p.kit.pouch);
    // Things for a job come first, so they can't be missed.
    const best = [...r.items].sort((a, b) => handIns.has(b.uid) - handIns.has(a.uid)).slice(0, 14);
    const sheet = h('div', { class: `report ${r.survived ? 'lived' : 'died'}` }, h('div', { class: 'report-box' },
      h('h2', null, r.scav ? (r.survived ? 'Your drifter made it' : 'Your drifter didn’t make it') : r.survived ? 'Extracted' : { time: 'Missing in action', quit: 'Gave up' }[r.killer.how] && !r.killer.gun ? { time: 'Missing in action', quit: 'Gave up' }[r.killer.how] : 'Killed in action'),
      h('p', { class: 'tag' }, r.survived ? `Out by the ${r.exit} after ${clock(r.time)}.` : r.killer.gun ? `${r.killer.name} got you with a ${ITEMS[r.killer.gun].name} after ${clock(r.time)}. ${r.scav ? 'Nothing of yours was lost.' : `Gear worth ${money(r.lostValue)} is gone.`}` : `${{ time: 'You were still in the valley when the way out closed.', quit: `You walked away after ${clock(r.time)}.`, blood: `You died of your wounds after ${clock(r.time)}.` }[r.killer.how]} ${r.scav ? 'Nothing of yours was lost.' : `Gear worth ${money(r.lostValue)} is gone.`}`),
      h('dl', { class: 'record' }, [['Kills', r.kills], ['Containers', r.stats.containers], r.stats.vaults > 0 && ['Locked rooms', r.stats.vaults], ['Longest shot', `${r.stats.longest} m`], ['Experience', `+${r.xp}`], [r.survived || r.scav ? 'Haul' : 'Saved in pouch', money(r.lootValue)]].filter(Boolean).map(([a, b]) => h('div', null, h('dt', null, a), h('dd', null, String(b))))),
      r.levels > 0 && h('p', { class: 'gain' }, `Level ${p.level}${p.level >= FLEA_LEVEL && p.level - r.levels < FLEA_LEVEL ? '. The flea market is open!' : ''}`),
      Object.entries(r.skills).map(([id, n]) => h('p', { class: 'gain' }, `${SKILLS[id].name} ${n}: ${SKILLS[id].gives(n).toLowerCase()}`)),
      r.tasks.map((t) => h('p', { class: 'gain' }, `${t.name}: ${t.ready ? 'ready to hand in' : `${t.have} of ${t.need}`}`)),
      r.recovered.length > 0 && h('p', { class: 'gain' }, `Your people brought back the ${r.recovered.map((i) => ITEMS[i.id].name).join(' and ')}.`),
      r.insured > 0 && h('p', { class: 'note' }, `Your gear was insured. Whatever they find comes back in ${r.insured >= 120 ? `${r.insured / 60} hours` : 'an hour'}.`),
      best.length > 0 && h('h4', null, r.scav ? 'Handed over to you' : 'Brought home'),
      h('div', { class: 'haul' }, best.map((i) => {
        const needed = purposes(p, i.id).find((n) => n.now || n.job);
        return h('div', { class: handIns.has(i.uid) ? 'quest' : '', style: { '--tint': RARITIES[ITEMS[i.id].rarity].color } }, itemPicture(i), h('b', null, ITEMS[i.id].name), h('small', null, needed ? `For ${needed.short}` : money(valueOf(i))));
      }), r.items.length > 14 && h('div', { class: 'more' }, `and ${r.items.length - 14} more`)),
      r.sold > 0 && h('p', { class: 'note' }, `Spare loot sold for ${money(r.sold)}.`),
      r.left > 0 && h('p', { class: 'note' }, `Your stash is full, so ${plural(r.left, 'item')} went straight to the vendors.`),
      h('div', { class: 'actions' }, h('button', { type: 'button', class: 'btn main', onclick: () => { sheet.remove(); again(); } }, r.scav ? 'Raid with your own gear' : 'Raid again'), h('button', { type: 'button', class: 'btn', onclick: close }, 'Main menu'))));
    document.body.append(sheet);
  }
}
