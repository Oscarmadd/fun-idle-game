import { AMMO, ARMORS, BODY, BOSSES, COMMANDS, ENEMIES, RARITIES, ROUNDS, TILE } from './config.js';
import { clock, h, money, plural } from './dom.js';
import { ITEMS, valueOf } from './items.js';
import { gridView, itemCard, itemPicture, purposes } from './items-view.js';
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
const NAMES = [['grenade', 'Grenade', '1'], ['heal', 'Heal', '2'], ['hold', 'Hold', '3'], ['extract', 'Extract', '4']];

/** What's drawn over a raid, and the panels that open during one. */
export class Hud {
  panel = null;
  selected = null;

  constructor(root, profile, { zoom, speed, sound, toast }) {
    Object.assign(this, { root, profile, zoom, speed, sound, toast });
    const body = h('div', { class: 'body' });
    body.innerHTML = `<svg viewBox="8 0 84 160" role="img" aria-label="Injuries">${Object.entries(PARTS).map(([id, d]) => `<path data-part="${id}" d="${d}"/>`).join('')}</svg>`;
    this.parts = Object.fromEntries([...body.querySelectorAll('path')].map((p) => [p.dataset.part, p]));
    this.status = h('b');
    this.sub = h('span');
    this.route = h('span', { class: 'route' });
    this.now = h('div', { class: 'now' }, this.status, this.sub, this.route);
    this.gauges = Object.fromEntries([['health', 'Health'], ['armor', 'Armor']].map(([id, name]) => [id, { row: null, bar: h('i'), text: h('b'), name }]));
    for (const [id, g] of Object.entries(this.gauges)) g.row = h('div', { class: `gauge ${id}` }, h('span', null, g.name), h('em', null, g.bar), g.text);
    this.counts = Object.fromEntries([['medkits', 'heal', 'Medkits'], ['bandages', 'bandage', 'Bandages']].map(([id, art, name]) => [id, { el: h('span', { title: name, 'aria-label': name }, icon(art), h('b')) }]));
    this.bleeding = h('span', { class: 'bleeding', hidden: true }, 'Bleeding');
    this.gunArt = h('div', { class: 'gun-art' });
    this.gun = h('b', { class: 'gun-name' });
    this.mag = h('b', { class: 'mag' });
    this.ammo = h('span', { class: 'rounds' });
    this.clip = h('i', { class: 'clip' });
    this.feed = h('ol', { class: 'feed', 'aria-live': 'polite' });
    this.pack = h('b');
    this.haul = h('small');
    this.fill = h('i', { class: 'fill' });
    this.speedLabel = h('b');
    this.buttons = Object.fromEntries(NAMES.map(([id, name, key]) => [id, h('button', { type: 'button', class: `cmd ${id}`, onclick: () => this.command(id) }, h('i', { class: 'wait' }), icon(id), h('b', null, name), h('small', null, key))]));
    this.drawer = h('div', { class: 'drawer', hidden: true });
    this.banner = h('div', { class: 'banner', hidden: true });
    root.replaceChildren(
      h('div', { class: 'hud-top' }, this.now,
        h('div', { class: 'hud-tools' },
          h('button', { type: 'button', class: 'tool bag', 'aria-label': 'Backpack', onclick: () => this.open('pack') }, icon('pack'), h('span', null, this.pack, this.haul), this.fill),
          h('button', { type: 'button', class: 'tool', onclick: () => this.open('map') }, icon('map'), 'Map'),
          h('span', { class: 'zoom' },
            h('button', { type: 'button', class: 'tool', 'aria-label': 'Raid speed', onclick: () => this.speed() }, this.speedLabel),
            h('button', { type: 'button', class: 'tool', 'aria-label': 'Zoom out', onclick: () => this.zoom(0.75) }, '−'), h('button', { type: 'button', class: 'tool', 'aria-label': 'Zoom in', onclick: () => this.zoom(1.33) }, '+')))),
      this.feed,
      h('div', { class: 'hud-low' },
        h('div', { class: 'vitals' }, body,
          h('div', { class: 'condition' }, Object.values(this.gauges).map((g) => g.row), h('div', { class: 'supplies' }, Object.values(this.counts).map((n) => n.el), this.bleeding)),
          h('div', { class: 'weapon' }, this.gunArt, h('div', null, this.gun, h('div', { class: 'shots' }, this.mag, this.ammo), this.clip))),
        h('div', { class: 'cmds' }, Object.values(this.buttons))),
      this.drawer, this.banner,
    );
    window.addEventListener('keydown', (e) => {
      if (this.root.hidden || e.ctrlKey || e.metaKey) return;
      const command = NAMES.find(([, , key]) => key === e.key);
      if (command) this.command(command[0]);
      if (e.key === 'Tab' || e.key === 'b') { e.preventDefault(); this.open('pack'); }
      if (e.key === 'm') this.open('map');
      if (e.key === 'Escape' && this.panel) this.open(this.panel);
    });
  }

  start(raid) {
    this.raid = raid;
    this.feed.replaceChildren();
    this.panel = null;
    this.drawer.hidden = true;
    this.banner.hidden = true;
    this.root.hidden = false;
    if (raid.scav) this.say('You look like one of them. Scavengers won’t shoot unless you do.', '#8fa56b');
    this.say(`${raid.scav ? 'Scav run' : 'Raid'} started. Exits today: ${raid.exits.map((e) => e.name).join(' and ')}.`);
    this.update();
  }

  command(id) {
    if (this.raid.use(id)) this.sound.play('click');
    this.update();
  }

  say(content, tint, picture) {
    const line = h('li', { style: tint ? { '--tint': tint } : {} }, picture, h('span', { class: 'said' }, content));
    this.feed.append(line);
    while (this.feed.children.length > 6) this.feed.firstChild.remove();
    setTimeout(() => line.classList.add('old'), 6000);
    setTimeout(() => line.remove(), 7200);
  }

  react(events) {
    for (const e of events) {
      if (e.type === 'loot') {
        if (!e.found.length) this.say('Nothing left in there.');
        const left = e.found.filter((f) => f.where === 'left');
        if (left.length) this.say([h('b', null, `No room for ${plural(left.length, 'item')}`), h('small', null, left.map(({ item }) => ITEMS[item.id].name).join(', '))], '#7e7b6b', icon('pack'));
        for (const { item, where } of e.found) {
          if (where === 'left') continue;
          const info = ITEMS[item.id];
          const need = purposes(this.profile, item.id).find((n) => n.now);
          const why = need ? need.short : { gun: 'Weapon', mod: 'Attachment for a gun', armor: 'Wear or sell', helmet: 'Wear or sell', pack: 'Wear or sell', material: 'Hideout material', medical: 'Hideout medical supply', food: 'Food for the hideout', valuable: 'Sell for money', trophy: 'Trophy', eyes: 'Night gear', key: 'Opens a locked room', ammo: 'Better rounds' }[info.kind];
          const fate = { equipped: 'Put on. ', pouch: 'Safe in the pouch. ', bag: '' }[where];
          this.say([h('b', null, info.name), h('small', null, `${fate}${need ? 'For ' : ''}${why}`), h('em', null, money(valueOf(item)))], RARITIES[info.rarity].color, itemPicture(item));
        }
        if (this.panel === 'pack') this.show();
      }
      if (e.type === 'kill') this.say([h('b', null, `${e.name} down`), h('small', null, `${e.range} m${e.head ? ', headshot' : ''}`)], BOSSES[e.kind] ? '#e27a5c' : undefined, icon('kill'));
      if (e.type === 'hurt') this.say(e.stopped ? `Armor stopped a round (${BODY[e.part].name.toLowerCase()})` : `Hit in the ${BODY[e.part].name.toLowerCase()}`, '#d9694a', icon(e.stopped ? 'hold' : 'hurt'));
      if (e.type === 'spotted' && BOSSES[e.kind]) this.say(`That’s ${ENEMIES[e.kind].name}. ${BOSSES[e.kind].style}`, '#e27a5c');
      if (e.type === 'unlock') this.say(`Unlocked a room at the ${e.place.name}. ${e.left ? `The key works ${e.left} more ${e.left === 1 ? 'time' : 'times'}.` : 'The key snapped in the lock.'}`, '#c0a65c');
      if (e.type === 'place') this.say(`Reached the ${e.place.name}`, undefined, icon('place'));
      if (e.type === 'leaving') this.say(`${e.reason}. Heading for an exit.`, '#8fa56b', icon('extract'));
      if (e.type === 'legendary') this.#legendary(e.item);
    }
  }

  #legendary(item) {
    this.banner.replaceChildren(h('small', null, 'Legendary find'), itemPicture(item), h('b', null, ITEMS[item.id].name), h('span', null, `${ITEMS[item.id].about} Worth ${money(valueOf(item))}.`));
    this.banner.hidden = false;
    clearTimeout(this.bannerOff);
    this.bannerOff = setTimeout(() => { this.banner.hidden = true; }, 5200);
  }

  #swap(button, name) {
    const path = button.querySelector('.icon path');
    if (path.getAttribute('d') !== ICONS[name]) path.setAttribute('d', ICONS[name]);
  }

  get #rounds() {
    const { ammo, op } = this.raid;
    return ammo && ammo.rounds === ROUNDS[op.gun.id] ? AMMO[ammo.type].name.toLowerCase() : 'standard';
  }

  setSpeed(n) {
    this.speedLabel.textContent = `${n}×`;
  }

  update() {
    const { raid } = this;
    const { op, kit } = raid;
    const set = (el, text) => { if (el.textContent !== text) el.textContent = text; };
    set(this.status, raid.status);
    this.now.dataset.mood = op.contact ? 'fight' : op.action ? 'heal' : raid.leaving ? 'leave' : '';
    set(this.sub, `${clock(raid.time)}   ${raid.night ? `Night, ${raid.weather.name.toLowerCase()}` : raid.weather.name}`);
    const stops = raid.leaving ? [op.exit?.name ?? 'Nearest exit'] : raid.plan.slice(0, 3).map((p) => p.name);
    if (this.stops !== stops.join()) {
      this.stops = stops.join();
      this.route.replaceChildren(...stops.map((name) => h('span', null, name)));
    }
    for (const [id, el] of Object.entries(this.parts)) {
      const v = op.body[id] / BODY[id].hp;
      el.style.fill = v <= 0 ? '#1c1613' : `color-mix(in oklab, #b8432b ${Math.round((1 - v) * 100)}%, #a3a68c)`;
    }
    const gauge = (id, part, text) => {
      const g = this.gauges[id];
      g.bar.style.setProperty('--v', Math.max(0, Math.min(1, part)));
      g.row.classList.toggle('low', part < 0.4);
      set(g.text, text);
    };
    gauge('health', raid.health, `${Math.ceil(raid.health * 100)}%`);
    const plate = kit.armor && kit.armor.points / ARMORS[kit.armor.id].points;
    gauge('armor', plate || 0, kit.armor ? `${Math.round(plate * 100)}%` : 'None');
    this.gauges.armor.row.classList.toggle('none', !kit.armor);
    for (const [id, n] of Object.entries(this.counts)) {
      set(n.el.lastChild, String(op[id]));
      n.el.classList.toggle('out', op[id] === 0);
    }
    this.bleeding.hidden = !(op.bleeding > 0);
    if (this.shown !== op.gun) {
      this.shown = op.gun;
      this.gunArt.replaceChildren(itemPicture(op.gun));
    }
    set(this.gun, ITEMS[op.gun.id].name);
    set(this.mag, op.reload > 0 ? 'Reloading' : String(op.mag));
    this.mag.classList.toggle('busy', op.reload > 0);
    set(this.ammo, op.reload > 0 ? '' : `/ ${op.stats.mag} ${this.#rounds}`);
    this.clip.style.setProperty('--v', op.reload > 0 ? 1 - op.reload / op.stats.reload : op.mag / op.stats.mag);
    this.clip.style.setProperty('--n', op.stats.mag);
    this.clip.classList.toggle('low', op.reload <= 0 && op.mag <= op.stats.mag * 0.25);
    const used = kit.packGrid.items.reduce((s, i) => s + ITEMS[i.id].size[0] * ITEMS[i.id].size[1], 0);
    const room = kit.pack ? kit.packGrid.w * kit.packGrid.h : 0;
    set(this.pack, money([...kit.packGrid.items, ...raid.pockets.items, ...kit.pouch.items].reduce((s, i) => s + valueOf(i), 0)));
    set(this.haul, room ? `${used} of ${room} full` : 'Pockets only');
    this.fill.style.setProperty('--v', room ? used / room : 0);
    this.fill.classList.toggle('full', room > 0 && used >= room);
    for (const [id, el] of Object.entries(this.buttons)) {
      el.disabled = !raid.canUse(id);
      el.style.setProperty('--wait', raid.cooldowns[id] / COMMANDS[id].cooldown);
      if (id === 'grenade') set(el.querySelector('b'), `Grenade ×${raid.grenadesLeft}`);
      if (id === 'hold') { set(el.querySelector('b'), raid.holding ? 'Move on' : 'Hold'); el.classList.toggle('on', raid.holding); this.#swap(el, raid.holding ? 'go' : 'hold'); }
      if (id === 'extract') set(el.querySelector('b'), raid.leaving ? 'Leaving' : 'Extract');
    }
    if (this.panel === 'map') this.#markMap();
  }

  /** Opens a panel, or closes it if it's already open. The raid carries on behind it. */
  open(panel) {
    this.sound.play('click');
    this.panel = this.panel === panel ? null : panel;
    this.selected = null;
    this.show();
  }

  show() {
    this.drawer.hidden = !this.panel;
    this.drawer.className = `drawer ${this.panel ?? ''}`;
    if (!this.panel) return;
    const close = h('button', { class: 'close', type: 'button', 'aria-label': 'Close', onclick: () => this.open(this.panel) }, '×');
    this.drawer.replaceChildren(close, ...(this.panel === 'pack' ? this.#packPanel() : this.#mapPanel()));
  }

  #packPanel() {
    const { raid, profile } = this;
    const { kit } = raid;
    const pick = (item) => { this.selected = this.selected === item.uid ? null : item.uid; this.show(); this.drawer.querySelector('.card')?.scrollIntoView({ block: 'nearest' }); };
    const options = { selected: this.selected, onpick: pick, wants: (id) => profile.wants(id) > 0 || purposes(profile, id).some((n) => n.now) };
    const all = [...kit.packGrid.items, ...raid.pockets.items, ...kit.pouch.items, ...['gun', 'armor', 'helmet', 'eyes', 'pack'].map((s) => kit[s]).filter(Boolean)];
    const item = all.find((i) => i.uid === this.selected);
    const carried = [...kit.packGrid.items, ...raid.pockets.items, ...kit.pouch.items];
    const loose = item && carried.includes(item);
    const inPouch = item && kit.pouch.items.includes(item);
    const run = (fn, error) => () => { if (!fn()) this.toast(error, 'bad'); this.selected = null; this.show(); };
    return [
      h('div', { class: 'carry' },
        h('h2', null, 'Wearing'),
        h('div', { class: 'wearing' }, ['gun', 'armor', 'helmet', 'eyes'].map((s) => kit[s] ? h('button', { type: 'button', class: this.selected === kit[s].uid ? 'on' : '', onclick: () => pick(kit[s]) }, itemPicture(kit[s]), h('small', null, ITEMS[kit[s].id].name)) : null)),
        h('h2', null, kit.pack ? ITEMS[kit.pack.id].name : 'No backpack', h('small', null, `Loot worth ${money(carried.reduce((s, i) => s + valueOf(i), 0))}`)),
        kit.pack && gridView(kit.packGrid, 'pack', options),
        h('div', { class: 'two' }, h('div', null, h('h2', null, 'Pockets'), gridView(raid.pockets, 'pockets', options)), kit.pouch.w > 0 && h('div', null, h('h2', null, 'Safe pouch'), gridView(kit.pouch, 'pouch', options)))),
      item ? itemCard(profile, item, [loose && kit.pouch.w > 0 && [inPouch ? 'To backpack' : 'To safe pouch', run(() => raid.shift(item.uid), 'There is no room for that.')], loose && ['Drop it', run(() => raid.drop(item.uid), 'It’s gone.')]], {})
        : h('p', { class: 'note' }, 'The raid carries on while you look. Pick an item to see what it’s for. A gold corner means something needs it.'),
    ];
  }

  #mapPanel() {
    this.picture ??= paintMap(this.raid.map, 8);
    this.mapCanvas = h('canvas', { width: this.picture.width, height: this.picture.height });
    this.#markMap();
    return [h('h2', null, 'Ardov valley'), this.mapCanvas, h('p', { class: 'note' }, 'White is you, dashed is your route, and green marks today’s exits.')];
  }

  #markMap() {
    const c = this.mapCanvas?.getContext('2d');
    if (!c) return;
    const { raid } = this;
    const s = 8 / TILE;
    c.drawImage(this.picture, 0, 0);
    c.strokeStyle = '#d6d0bd';
    c.lineWidth = 3;
    c.setLineDash([9, 8]);
    c.beginPath();
    c.moveTo(raid.op.x * s, raid.op.y * s);
    for (const p of raid.leaving ? [] : raid.plan) c.lineTo((p.x + p.w / 2) * 8, (p.y + p.h / 2) * 8);
    if (raid.op.exit) c.lineTo(raid.op.exit.x * s, raid.op.exit.y * s);
    c.stroke();
    c.setLineDash([]);
    c.font = `600 ${window.innerWidth < 640 ? 38 : 24}px "Barlow Condensed", sans-serif`;
    c.textAlign = 'center';
    c.shadowColor = '#000';
    c.shadowBlur = 6;
    c.fillStyle = '#d6d0bd';
    for (const p of raid.map.places) c.fillText(p.name, (p.x + p.w / 2) * 8, (p.y - 1) * 8);
    for (const e of raid.exits) {
      c.fillStyle = '#9dbb70';
      c.fillRect(e.x * s - 9, e.y * s - 9, 18, 18);
      c.textAlign = e.x < (MAP_W * TILE) / 2 ? 'left' : 'right';
      c.fillText(e.name, Math.min(MAP_W * 8 - 20, Math.max(20, e.x * s)), e.y * s + (e.y > (MAP_H * TILE) / 2 ? -16 : 34));
    }
    c.shadowBlur = 0;
    c.fillStyle = '#fff';
    c.beginPath();
    c.arc(raid.op.x * s, raid.op.y * s, 8, 0, 7);
    c.fill();
  }
}
