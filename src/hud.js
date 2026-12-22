import { AMMO, ARMORS, BODY, BOSSES, ENEMIES, EXTRACT_TIME, MOD_SLOTS, PLAYER, RARITIES, TILE } from './config.js';
import { GUN_SLOTS, SLOTS, find, kindOf } from './carry.js';
import { KEYS } from './controls.js';
import { clock, h, money } from './dom.js';
import { Dragger } from './drag.js';
import { ITEMS, gunStats, useOf, valueOf } from './items.js';
import { gridView, itemPicture, purposes } from './items-view.js';
import { MAP_H, MAP_W } from './map.js';
import { paintMap } from './terrain.js';

const PARTS = {
  head: 'M50 3c7.5 0 12 5 12 12.5 0 5-2 9-5 11.5v5h-14v-5c-3-2.5-5-6.5-5-11.5C38 8 42.5 3 50 3z',
  chest: 'M41 34h18c4 2 9 3 12 5l-3 27H32l-3-27c3-2 8-3 12-5z',
  stomach: 'M32.5 68h35l1 9-1.5 14h-34L31.5 77z',
  arms: 'M26.5 41c-6 2-8.5 7-9.5 13l-4.5 33c-.5 4 0 9 2 10.5 2 1 4.5-1 5.5-5l8-31zM73.5 41c6 2 8.5 7 9.5 13l4.5 33c.5 4 0 9-2 10.5-2 1-4.5-1-5.5-5l-8-31z',
  legs: 'M33 93h16l-1.5 34-1 29H35l-1-29zM51 93h16l-1 34-1 29H53.5l-1-29z',
};
/** Small line drawings for buttons and messages, on a 24 by 24 grid. */
const ICONS = {
  grenade: 'M9 9.5h6a5 5 0 0 1 2 4v2.5a5 5 0 0 1-10 0v-2.5a5 5 0 0 1 2-4zM10 9.5v-4h4v4M14 6h3l2 5M7.5 14h9',
  heal: 'M4 8h16v11H4zM9 8V5h6v3M12 10.5v6M9 13.5h6',
  hold: 'M12 3.5l7 2.5v5.5c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6zM10 9v6M14 9v6',
  go: 'M12 3.5l7 2.5v5.5c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6zM10.5 8.5l4.5 3.5-4.5 3.5z',
  extract: 'M13 4H5v16h8M10 12h10M16.5 8l4 4-4 4',
  pack: 'M7 9a5 5 0 0 1 10 0v11H7zM10 5V3.5h4V5M9.5 14h5v6M7 12H5v6h2M17 12h2v6h-2',
  map: 'M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2zM9 4v14M15 6v14',
  kill: 'M12 5a7 7 0 1 0 .1 0zM12 2.5v5M12 16.5v5M2.5 12h5M16.5 12h5',
  hurt: 'M12 3.5c3 4.5 5.5 7.5 5.5 11a5.5 5.5 0 0 1-11 0c0-3.5 2.5-6.5 5.5-11z',
  place: 'M12 21c-4-5-6-8-6-11a6 6 0 0 1 12 0c0 3-2 6-6 11zM12 8a2 2 0 1 0 .1 0z',
  bandage: 'M5 14.5L14.5 5l4.5 4.5L9.5 19zM10.5 12h.1M12 10.5h.1M12 13.5h.1M13.5 12h.1',
};
const icon = (name) => {
  const el = h('i', { class: 'icon', 'aria-hidden': 'true' });
  el.innerHTML = `<svg viewBox="0 0 24 24"><path d="${ICONS[name]}"/></svg>`;
  return el;
};
const SLOT_NAMES = { gun: 'Weapon 1', second: 'Weapon 2', armor: 'Body armor', helmet: 'Helmet', eyes: 'Night gear', pack: 'Backpack' };

/** What's drawn over a raid, and the panels that open during one. */
export class Hud {
  panel = null;

  constructor(root, profile, { sound, toast, resume, abandon }) {
    Object.assign(this, { root, profile, sound, toast });
    this.dragger = new Dragger((item, to, under) => this.#drop(item, to, under));
    const body = h('div', { class: 'body' });
    body.innerHTML = `<svg viewBox="8 0 84 160" role="img" aria-label="Injuries">${Object.entries(PARTS).map(([id, d]) => `<path data-part="${id}" d="${d}"/>`).join('')}</svg>`;
    this.parts = Object.fromEntries([...body.querySelectorAll('path')].map((p) => [p.dataset.part, p]));
    this.status = h('b');
    this.sub = h('span');
    this.now = h('div', { class: 'now' }, this.status, this.sub);
    this.gauges = Object.fromEntries([['health', 'Health'], ['armor', 'Armor'], ['stamina', 'Stamina']].map(([id, name]) => [id, { row: null, bar: h('i'), text: h('b'), name }]));
    for (const [id, g] of Object.entries(this.gauges)) g.row = h('div', { class: `gauge ${id}` }, h('span', null, g.name), h('em', null, g.bar), g.text);
    this.bleeding = h('span', { class: 'bleeding', hidden: true }, 'Bleeding');
    this.stance = h('span', { class: 'stance' });
    this.gunArt = h('div', { class: 'gun-art' });
    this.gun = h('b', { class: 'gun-name' });
    this.mag = h('b', { class: 'mag' });
    this.ammo = h('span', { class: 'rounds' });
    this.clip = h('i', { class: 'clip' });
    this.other = h('div', { class: 'other', hidden: true });
    this.feed = h('ol', { class: 'feed', 'aria-live': 'polite' });
    this.tools = Object.fromEntries([['grenades', 'grenade', 'G', 'Grenades'], ['bandages', 'bandage', 'X', 'Bandages'], ['medkits', 'heal', 'Q', 'Medkits'], ['bag', 'pack', 'Tab', 'Backpack'], ['map', 'map', 'M', 'Map']].map(([id, art, key, name]) => [id, { el: h('div', { class: `cmd ${id}`, title: name }, h('small', null, key), icon(art), h('b')) }]));
    this.tools.map.el.lastChild.textContent = 'Map';
    this.prompt = h('div', { class: 'prompt', hidden: true });
    this.drawer = h('div', { class: 'drawer', hidden: true });
    this.banner = h('div', { class: 'banner', hidden: true });
    const { settings } = profile;
    const volume = h('input', { type: 'range', min: 0, max: 1, step: 0.05, value: settings.volume, oninput: (e) => { settings.volume = Number(e.target.value); sound.volume = settings.volume; } });
    const weather = h('input', { type: 'range', min: 0, max: 1, step: 0.05, value: settings.weather, oninput: (e) => { settings.weather = Number(e.target.value); sound.weather = settings.weather; } });
    this.sure = h('button', { type: 'button', class: 'btn', onclick: () => {
      if (this.sure.dataset.armed) return abandon();
      this.sure.dataset.armed = 'yes';
      this.sure.textContent = 'Sure? You lose what you’re carrying';
    } });
    this.pauseMenu = h('div', { class: 'pause', hidden: true }, h('div', { class: 'pause-box' }, h('h2', null, 'Paused'),
      h('dl', { class: 'keys' }, KEYS.map(([key, what]) => h('div', null, h('dt', null, key), h('dd', null, what)))),
      h('label', { class: 'volume' }, 'Volume', volume),
      h('label', { class: 'volume' }, 'Wind and rain', weather),
      h('div', { class: 'actions' }, h('button', { type: 'button', class: 'btn main', onclick: resume }, 'Back to the raid'), this.sure)));
    root.replaceChildren(
      h('div', { class: 'hud-top' }, this.now), this.feed, this.prompt,
      h('div', { class: 'hud-low' },
        h('div', { class: 'vitals' }, body, h('div', { class: 'condition' }, Object.values(this.gauges).map((g) => g.row), h('div', { class: 'supplies' }, this.stance, this.bleeding))),
        h('div', { class: 'cmds' }, Object.values(this.tools).map((t) => t.el)),
        h('div', { class: 'guns' }, this.other, h('div', { class: 'vitals' }, h('div', { class: 'weapon' }, this.gunArt, h('div', null, this.gun, h('div', { class: 'shots' }, this.mag, this.ammo), this.clip))))),
      this.drawer, this.banner, this.pauseMenu,
    );
  }

  start(raid) {
    this.raid = raid;
    this.feed.replaceChildren();
    this.panel = null;
    this.drawer.hidden = this.banner.hidden = this.pauseMenu.hidden = true;
    this.root.hidden = false;
    this.shown = null;
    if (raid.scav) this.say('You look like one of them. Scavengers won’t shoot unless you do. Jobs don’t count on this run.', '#8fa56b');
    this.say(`Ways out today: ${raid.exits.map((e) => e.name).join(' and ')}. Press M for the map.`, '#8fa56b', icon('extract'));
    this.update();
  }

  pause(on) {
    this.pauseMenu.hidden = !on;
    this.dragger.cancel();
    delete this.sure.dataset.armed;
    this.sure.textContent = 'Give up this raid';
  }

  say(content, tint, picture) {
    const line = h('li', { style: tint ? { '--tint': tint } : {} }, picture, h('span', { class: 'said' }, content));
    this.feed.append(line);
    while (this.feed.children.length > 5) this.feed.firstChild.remove();
    setTimeout(() => line.classList.add('old'), 5000);
    setTimeout(() => line.remove(), 6200);
  }

  react(events) {
    const { raid } = this;
    for (const e of events) {
      if (e.type === 'kill') this.say([h('b', null, `${e.name} down`), h('small', null, `${e.range} m${e.head ? ', headshot' : ''}`)], BOSSES[e.kind] ? '#e27a5c' : undefined, icon('kill'));
      if (e.type === 'hurt') this.say(e.stopped ? `Armor stopped a round (${BODY[e.part].name.toLowerCase()})` : `Hit in the ${BODY[e.part].name.toLowerCase()}`, '#d9694a', icon(e.stopped ? 'hold' : 'hurt'));
      if (e.type === 'spotted' && BOSSES[e.kind]) this.say(`That’s ${ENEMIES[e.kind].name}. ${BOSSES[e.kind].style}`, '#e27a5c');
      if (e.type === 'unlock') this.say(`Unlocked a room at the ${e.place.name}. ${e.left ? `The key works ${e.left} more ${e.left === 1 ? 'time' : 'times'}.` : 'The key snapped in the lock.'}`, '#c0a65c');
      if (e.type === 'place') this.say(`Reached the ${e.place.name}`, undefined, icon('place'));
      if (e.type === 'opened') this.open('pack', true);
      if (e.type === 'dry' && !raid.nextRounds) this.say(raid.kit.gun && raid.kit.second ? 'Out of rounds for this gun. Press 1 or 2 to switch.' : 'Out of rounds. Bodies usually have some.', '#d9694a');
      if (e.type === 'unhurt') this.say('You aren’t hurt or bleeding.');
      if (e.type === 'without') this.say(`You aren’t carrying any ${e.what}.`, '#d9694a');
      if (e.type === 'locked') this.say('It’s locked, and you don’t have the key.', '#c0a65c');
      if (e.type === 'extracting') this.say('Stay here until your ride is ready.', '#8fa56b', icon('extract'));
      if (e.type === 'legendary') this.#legendary(e.item);
    }
  }

  #legendary(item) {
    this.banner.replaceChildren(h('small', null, 'Legendary find'), itemPicture(item), h('b', null, ITEMS[item.id].name), h('span', null, `${ITEMS[item.id].about} Worth ${money(valueOf(item))}.`));
    this.banner.hidden = false;
    clearTimeout(this.bannerOff);
    this.bannerOff = setTimeout(() => { this.banner.hidden = true; }, 5200);
  }

  update() {
    const { raid } = this;
    const { op, kit } = raid;
    const set = (el, text) => { if (el.textContent !== text) el.textContent = text; };
    set(this.status, raid.status);
    this.now.dataset.mood = op.sinceHurt < 4 ? 'fight' : op.action ? 'heal' : op.extract > 0 ? 'leave' : '';
    const left = PLAYER.limit - raid.time;
    set(this.sub, `${clock(left)} left   ${raid.night ? `Night, ${raid.weather.name.toLowerCase()}` : raid.weather.name}`);
    this.sub.classList.toggle('late', left < 180);
    for (const [id, el] of Object.entries(this.parts)) {
      const v = op.body[id] / BODY[id].hp;
      el.style.fill = v <= 0 ? '#1c1613' : `color-mix(in oklab, #b8432b ${Math.round((1 - v) * 100)}%, #a3a68c)`;
    }
    const gauge = (id, part, text) => {
      const g = this.gauges[id];
      g.bar.style.setProperty('--v', Math.max(0, Math.min(1, part)));
      g.row.classList.toggle('low', part < 0.35);
      set(g.text, text);
    };
    gauge('health', raid.health, `${Math.ceil(raid.health * 100)}%`);
    const plate = kit.armor && kit.armor.points / ARMORS[kit.armor.id].points;
    gauge('armor', plate || 0, kit.armor ? `${Math.round(plate * 100)}%` : 'None');
    this.gauges.armor.row.classList.toggle('none', !kit.armor);
    gauge('stamina', op.stamina, op.winded ? 'Winded' : '');
    this.bleeding.hidden = !(op.bleeding > 0);
    const stops = raid.supply('bandage') ? 'X' : raid.supply('medkit') ? 'Q' : null;
    set(this.bleeding, stops ? `Bleeding, press ${stops}` : 'Bleeding');
    this.tools.bandages.el.classList.toggle('on', op.bleeding > 0 && stops === 'X');
    this.tools.medkits.el.classList.toggle('on', op.bleeding > 0 && stops === 'Q');
    set(this.stance, op.crouch ? 'Crouching' : op.sprint ? 'Sprinting' : 'Standing');

    const key = op.bare ? 'none' : `${op.gun.uid}${JSON.stringify(op.gun.mods)}`;
    if (this.shown !== key) {
      this.shown = key;
      this.gunArt.replaceChildren(...(op.bare ? [] : [itemPicture(op.gun)]));
    }
    const type = op.gun.loaded?.type ?? raid.nextRounds ?? 'std';
    set(this.gun, op.bare ? 'No weapon' : ITEMS[op.gun.id].name);
    const slow = op.reload > 0 && op.gun.id !== 'breaker';
    set(this.mag, op.bare ? '–' : slow ? 'Reloading' : String(op.mag));
    this.mag.classList.toggle('busy', slow);
    set(this.ammo, op.bare || slow ? '' : `/ ${raid.spare()} ${AMMO[type].name.toLowerCase()}`);
    this.ammo.classList.toggle('out', raid.spare() === 0);
    this.clip.style.setProperty('--v', slow ? 1 - op.reload / op.reloadTotal : op.mag / op.stats.mag);
    this.clip.style.setProperty('--n', op.stats.mag);
    this.clip.classList.toggle('low', !slow && op.mag <= op.stats.mag * 0.25);
    const spare = kit[GUN_SLOTS.find((s) => s !== op.slot)];
    this.other.hidden = !spare;
    if (spare && this.otherShown !== spare.uid) {
      this.otherShown = spare.uid;
      this.other.replaceChildren(h('small', null), itemPicture(spare), h('b'));
    }
    if (spare) {
      set(this.other.firstChild, op.slot === 'gun' ? '2' : '1');
      set(this.other.lastChild, String(spare.loaded?.n ?? 0));
    }

    const count = { grenades: raid.supply('grenade'), bandages: raid.supply('bandage'), medkits: raid.supply('medkit') };
    for (const [id, n] of Object.entries(count)) {
      set(this.tools[id].el.lastChild, String(n));
      this.tools[id].el.classList.toggle('out', n === 0);
    }
    const used = kit.packGrid.items.reduce((s, i) => s + ITEMS[i.id].size[0] * ITEMS[i.id].size[1], 0);
    const room = kit.pack ? kit.packGrid.w * kit.packGrid.h : 0;
    set(this.tools.bag.el.lastChild, room ? `${Math.round((used / room) * 100)}%` : 'None');

    const { near } = raid;
    const text = op.extract > 0 ? `Leaving in ${Math.ceil(EXTRACT_TIME - op.extract)}` : op.searching || this.panel || !near ? '' : near.label;
    this.prompt.hidden = !text;
    if (text && this.prompted !== text) {
      this.prompted = text;
      this.prompt.replaceChildren(...(op.extract > 0 || near?.locked ? [] : [h('kbd', null, 'E')]), text);
    }
    if (this.panel === 'pack' && this.lootShown !== raid.looting?.spot) {
      if (raid.looting || !this.lootShown) this.show();
      else this.open('pack');
    }
    if (this.panel === 'map') this.#markMap();
  }

  /** Opens a panel, or closes it if it's already open. The raid carries on behind it. */
  open(panel, keep = false) {
    this.panel = this.panel === panel && !keep ? null : panel;
    if (this.panel !== 'pack') this.raid.looting = null;
    this.dragger.cancel();
    this.sound.play(this.panel === 'pack' ? 'bag' : 'click');
    this.show();
  }

  show() {
    this.drawer.hidden = !this.panel;
    this.drawer.className = `drawer ${this.panel ?? ''}`;
    this.lootShown = this.panel ? this.raid.looting?.spot : undefined;
    if (!this.panel) return;
    const scroll = this.drawer.querySelector('.loot .scroll')?.scrollTop;
    this.drawer.replaceChildren(...(this.panel === 'pack' ? this.#packPanel() : this.#mapPanel()));
    if (scroll) this.drawer.querySelector('.loot .scroll').scrollTop = scroll;
  }

  /** Runs a change to what's being carried, and shows the reason if it didn't work. */
  #act(run) {
    const error = run();
    if (error) this.toast(error, 'bad');
    else this.sound.play('put');
    if (this.panel) this.show();
  }

  takeAll() {
    if (this.raid.looting?.grid.items.length) this.#act(() => this.raid.takeAll());
  }

  #drop(item, to, under) {
    const { raid } = this;
    if (this.root.hidden) return;
    const { kind } = ITEMS[item.id];
    if (to?.grid) this.#act(() => raid.move(item.uid, to.grid, to.x, to.y, to.rot));
    else if (to?.slot && kind === 'mod' && raid.kit[to.slot]?.mods) this.#act(() => raid.attach(item.uid, raid.kit[to.slot].uid));
    else if (to?.slot && kindOf(to.slot) === kind) this.#act(() => raid.equip(item.uid, to.slot));
    else if (to?.slot || (under?.closest('.drawer') && !under.closest('.ground'))) this.show();
    else if (find(raid, item.uid)?.where === 'loot') this.show();
    else this.#act(() => raid.drop(item.uid));
  }

  /** A double-click on something carried: use it, or put it in whatever is open. */
  #quick(item) {
    const { raid } = this;
    const { kind } = ITEMS[item.id];
    if (kind === 'mod' && !raid.op.bare) this.#act(() => raid.attach(item.uid));
    else if (SLOTS.includes(kind)) this.#act(() => raid.equip(item.uid));
    else if (raid.looting) this.#act(() => raid.move(item.uid, 'loot'));
  }

  #packPanel() {
    const { raid, profile } = this;
    const { kit, looting } = raid;
    const tip = h('div', { class: 'tip' });
    const about = (item) => {
      const info = ITEMS[item.id];
      const need = purposes(profile, item.id).find((n) => n.now);
      const stats = info.kind === 'gun' && gunStats(item);
      tip.replaceChildren(...[h('b', { style: { color: RARITIES[info.rarity].color } }, info.name), h('em', null, money(valueOf(item))),
        h('span', null, stats ? `Damage ${stats.damage}${stats.pellets > 1 ? ` × ${stats.pellets}` : ''}, beats class ${stats.pen} armor, holds ${stats.mag}. ${item.loaded?.n ?? 0} loaded.` : useOf(item.id)),
        need && h('span', { class: `need ${need.job ? 'job' : ''}` }, need.text)].filter(Boolean));
    };
    const hint = () => tip.replaceChildren(h('span', null, 'Drag things to move, wear or fit them. Drag them off the panel or right-click to drop them. R turns what you’re dragging.'));
    hint();
    const hover = (el) => {
      el.addEventListener('pointerover', (e) => {
        const uid = Number(e.target.closest('[data-uid]')?.dataset.uid);
        const found = uid && find(raid, uid);
        if (found) about(found.item);
      });
      el.addEventListener('pointerleave', hint);
      el.addEventListener('contextmenu', (e) => {
        const uid = Number(e.target.closest('[data-uid]')?.dataset.uid);
        e.preventDefault();
        if (uid && find(raid, uid)?.where !== 'loot') this.#act(() => raid.drop(uid));
      });
      return el;
    };
    const options = {
      quests: profile.handIns(kit.pouch, kit.packGrid, kit.pockets, ...(looting ? [looting.grid] : [])),
      wants: (id) => purposes(profile, id).some((n) => n.now && !n.job),
      onquick: (item) => this.#quick(item), ondrag: (e, item) => this.dragger.start(e, item),
    };
    const cell = () => parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--cell'));
    const slot = (name) => {
      const item = kit[name];
      return h('div', { class: `slot slot-${kindOf(name)} ${raid.op.slot === name && item ? 'held' : ''}`, 'data-slot': name },
        h('span', { class: 'slot-name' }, SLOT_NAMES[name]),
        item ? h('button', { type: 'button', class: 'worn-item', 'data-uid': item.uid, onpointerdown: (e) => this.dragger.start(e, item, cell()) }, itemPicture(item), h('span', null, ITEMS[item.id].name)) : h('span', { class: 'empty' }, 'Empty'),
        item?.mods && h('div', { class: 'gun-mods' }, MOD_SLOTS.map((s) => {
          const id = item.mods[s];
          return h('button', { type: 'button', class: id ? 'full' : '', title: id ? `Take off the ${ITEMS[id].name}` : `Drag a ${s} here`, onclick: () => id && this.#act(() => raid.detach(item.uid, s)) }, id ? itemPicture({ id }) : h('i', null, '+'), h('span', null, id ? ITEMS[id].name : s));
        })));
    };
    return [hover(h('div', { class: 'pack-body' },
      h('div', { class: 'rig' }, h('div', { class: 'worn-row' }, ['helmet', 'eyes', 'armor'].map(slot)), slot('gun'), slot('second')),
      h('div', { class: 'carry' },
        h('h2', null, kit.pack ? ITEMS[kit.pack.id].name : 'No backpack'), kit.pack ? h('div', { class: 'scroll' }, gridView(kit.packGrid, 'pack', options)) : slot('pack'),
        h('div', { class: 'two' }, h('div', null, h('h2', null, 'Pockets'), gridView(kit.pockets, 'pockets', options)), h('div', null, h('h2', null, 'Safe pouch'), gridView(kit.pouch, 'pouch', options)))),
      h('div', { class: `loot ${looting ? '' : 'ground'}` }, h('h2', null, looting?.name ?? 'Ground', looting && h('button', { type: 'button', class: 'mini', onclick: () => this.takeAll() }, 'Take all (F)')),
        looting ? h('div', { class: 'scroll' }, gridView(looting.grid, 'loot', { ...options, onpick: (item) => { if (!this.dragger.moved) this.#act(() => raid.take(item.uid)); }, onquick: undefined }))
          : h('p', { class: 'note' }, 'Drag something here to leave it behind.')))),
      tip];
  }

  #mapPanel() {
    this.picture ??= paintMap(this.raid.map, 8);
    this.mapCanvas = h('canvas', { width: this.picture.width, height: this.picture.height, onclick: (e) => this.#mark(e) });
    this.#markMap();
    const jobs = Object.keys(this.#jobPlaces).length > 0;
    return [h('h2', null, 'Ardov valley'), this.mapCanvas, h('p', { class: 'note' }, 'White is you, green is a way out. Click anywhere to leave yourself a marker, and click it again to clear it.', jobs && h('b', { class: 'job' }, ' Pink is where a job sends you.'))];
  }

  /** Drifter runs don't count toward jobs, so nothing is marked during one. */
  get #jobPlaces() {
    return this.raid.scav ? {} : this.profile.jobPlaces();
  }

  #mark(e) {
    const box = this.mapCanvas.getBoundingClientRect();
    const at = { x: ((e.clientX - box.left) / box.width) * MAP_W * TILE, y: ((e.clientY - box.top) / box.height) * MAP_H * TILE };
    const { raid } = this;
    const old = raid.markers.find((p) => Math.hypot(p.x - at.x, p.y - at.y) < 60);
    raid.markers = old ? raid.markers.filter((p) => p !== old) : [...raid.markers, at].slice(-4);
    this.#markMap();
  }

  #markMap() {
    const c = this.mapCanvas?.getContext('2d');
    if (!c) return;
    const { raid } = this;
    const s = 8 / TILE;
    c.drawImage(this.picture, 0, 0);
    const jobs = this.#jobPlaces;
    for (const p of raid.map.places) {
      if (!jobs[p.id]) continue;
      c.fillStyle = 'rgba(240, 96, 158, .26)';
      c.fillRect(p.x * 8, p.y * 8, p.w * 8, p.h * 8);
      c.strokeStyle = '#f0609e';
      c.lineWidth = 5;
      c.strokeRect(p.x * 8, p.y * 8, p.w * 8, p.h * 8);
    }
    for (const p of raid.markers) {
      c.fillStyle = '#c79a48';
      c.beginPath();
      c.moveTo(p.x * s, p.y * s);
      c.lineTo(p.x * s - 9, p.y * s - 22);
      c.lineTo(p.x * s + 9, p.y * s - 22);
      c.fill();
    }
    c.font = `600 ${window.innerWidth < 640 ? 38 : 24}px "Barlow Condensed", sans-serif`;
    c.textAlign = 'center';
    c.shadowColor = '#000';
    c.shadowBlur = 6;
    for (const p of raid.map.places) {
      c.fillStyle = jobs[p.id] ? '#ff9ccb' : '#d6d0bd';
      c.fillText(p.name, (p.x + p.w / 2) * 8, (p.y - 1) * 8);
      if (jobs[p.id]) c.fillText(jobs[p.id].join(', '), (p.x + p.w / 2) * 8, (p.y + p.h / 2) * 8 + 8);
    }
    for (const e of raid.exits) {
      c.fillStyle = '#9dbb70';
      c.fillRect(e.x * s - 9, e.y * s - 9, 18, 18);
      c.textAlign = e.x < (MAP_W * TILE) / 2 ? 'left' : 'right';
      c.fillText(e.name, Math.min(MAP_W * 8 - 20, Math.max(20, e.x * s)), e.y * s + (e.y > (MAP_H * TILE) / 2 ? -16 : 34));
    }
    c.shadowBlur = 0;
    c.fillStyle = '#fff';
    c.beginPath();
    c.arc(raid.op.x * s, raid.op.y * s, 7, 0, 7);
    c.fill();
    c.strokeStyle = '#fff';
    c.lineWidth = 4;
    c.beginPath();
    c.moveTo(raid.op.x * s, raid.op.y * s);
    c.lineTo(raid.op.x * s + Math.cos(raid.op.angle) * 20, raid.op.y * s + Math.sin(raid.op.angle) * 20);
    c.stroke();
  }
}