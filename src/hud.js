import { AMMO, BODY, BOSSES, COMMANDS, ENEMIES, RARITIES, ROUNDS, TILE } from './config.js';
import { clock, h, money, plural } from './dom.js';
import { ITEMS, valueOf } from './items.js';
import { gridView, itemCard, itemPicture, purposes } from './items-view.js';
import { MAP_H, MAP_W } from './map.js';
import { paintMap } from './terrain.js';

const PARTS = { head: 'M50 4a12 13 0 1 0 .1 0z', chest: 'M30 33h40l3 32H27z', stomach: 'M28 67h44l-2 24H30z', arms: 'M27 34l-11 8-6 44 9 2 9-40zM73 34l11 8 6 44-9 2-9-40z', legs: 'M30 93h18l-2 62H32zM52 93h18l-2 62H54z' };
const NAMES = [['grenade', 'Grenade', '1'], ['heal', 'Heal', '2'], ['hold', 'Hold', '3'], ['extract', 'Extract', '4']];

/** What's drawn over a raid, and the panels that open during one. */
export class Hud {
  panel = null;
  selected = null;

  constructor(root, profile, { zoom, speed, sound, toast }) {
    Object.assign(this, { root, profile, zoom, speed, sound, toast });
    const body = h('div', { class: 'body' });
    body.innerHTML = `<svg viewBox="0 0 100 160" role="img" aria-label="Injuries">${Object.entries(PARTS).map(([id, d]) => `<path data-part="${id}" d="${d}"/>`).join('')}</svg>`;
    this.parts = Object.fromEntries([...body.querySelectorAll('path')].map((p) => [p.dataset.part, p]));
    this.status = h('b');
    this.sub = h('span');
    this.gun = h('b');
    this.ammo = h('span', { class: 'ammo' });
    this.meds = h('span', { class: 'meds' });
    this.feed = h('ol', { class: 'feed', 'aria-live': 'polite' });
    this.pack = h('small');
    this.speedLabel = h('b');
    this.buttons = Object.fromEntries(NAMES.map(([id, name, key]) => [id, h('button', { type: 'button', class: `cmd ${id}`, onclick: () => this.command(id) }, h('i'), h('b', null, name), h('small', null, key))]));
    this.drawer = h('div', { class: 'drawer', hidden: true });
    this.banner = h('div', { class: 'banner', hidden: true });
    root.replaceChildren(
      h('div', { class: 'hud-top' }, h('div', { class: 'now' }, this.status, this.sub),
        h('div', { class: 'hud-tools' },
          h('button', { type: 'button', class: 'tool', onclick: () => this.open('pack') }, 'Backpack ', this.pack), h('button', { type: 'button', class: 'tool', onclick: () => this.open('map') }, 'Map'),
          h('button', { type: 'button', class: 'tool', 'aria-label': 'Raid speed', onclick: () => this.speed() }, this.speedLabel),
          h('span', { class: 'zoom' }, h('button', { type: 'button', class: 'tool', 'aria-label': 'Zoom out', onclick: () => this.zoom(0.75) }, '−'), h('button', { type: 'button', class: 'tool', 'aria-label': 'Zoom in', onclick: () => this.zoom(1.33) }, '+')))),
      this.feed,
      h('div', { class: 'hud-low' }, h('div', { class: 'vitals' }, body, h('div', null, this.gun, this.ammo, this.meds)), h('div', { class: 'cmds' }, Object.values(this.buttons))),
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
    const line = h('li', { style: tint ? { '--tint': tint } : {} }, picture, h('span', null, content));
    this.feed.append(line);
    while (this.feed.children.length > 6) this.feed.firstChild.remove();
    setTimeout(() => line.classList.add('old'), 6000);
    setTimeout(() => line.remove(), 7200);
  }

  react(events) {
    for (const e of events) {
      if (e.type === 'loot') {
        if (!e.found.length) this.say('Nothing left in there.');
        for (const { item, where } of e.found) {
          const info = ITEMS[item.id];
          const need = purposes(this.profile, item.id).find((n) => n.now);
          const why = need ? need.short : { gun: 'Weapon', mod: 'Attachment for a gun', armor: 'Wear or sell', helmet: 'Wear or sell', pack: 'Wear or sell', material: 'Hideout material', medical: 'Hideout medical supply', food: 'Food for the hideout', valuable: 'Sell for money', trophy: 'Trophy', eyes: 'Night gear', key: 'Opens a locked room', ammo: 'Better rounds' }[info.kind];
          const fate = { equipped: 'Put on. ', pouch: 'Safe in the pouch. ', left: 'No room, left behind. ', bag: '' }[where];
          this.say([h('b', null, info.name), h('small', null, `${fate}${need ? 'For ' : ''}${why}, ${money(valueOf(item))}`)], RARITIES[info.rarity].color, itemPicture(item));
        }
        if (this.panel === 'pack') this.show();
      }
      if (e.type === 'kill') this.say(`${e.name} down at ${e.range} m${e.head ? ', headshot' : ''}`);
      if (e.type === 'hurt') this.say(e.stopped ? `Armor stopped a round (${BODY[e.part].name.toLowerCase()})` : `Hit in the ${BODY[e.part].name.toLowerCase()}`, '#b5562d');
      if (e.type === 'spotted' && BOSSES[e.kind]) this.say(`That’s ${ENEMIES[e.kind].name}. ${BOSSES[e.kind].style}`, '#e27a5c');
      if (e.type === 'unlock') this.say(`Unlocked a room at the ${e.place.name}. ${e.left ? `The key works ${e.left} more ${e.left === 1 ? 'time' : 'times'}.` : 'The key snapped in the lock.'}`, '#c0a65c');
      if (e.type === 'place') this.say(`Reached the ${e.place.name}`);
      if (e.type === 'leaving') this.say(`${e.reason}. Heading for an exit.`);
      if (e.type === 'legendary') this.#legendary(e.item);
    }
  }

  #legendary(item) {
    this.banner.replaceChildren(h('small', null, 'Legendary find'), itemPicture(item), h('b', null, ITEMS[item.id].name), h('span', null, `${ITEMS[item.id].about} Worth ${money(valueOf(item))}.`));
    this.banner.hidden = false;
    clearTimeout(this.bannerOff);
    this.bannerOff = setTimeout(() => { this.banner.hidden = true; }, 5200);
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
    const left = raid.plan.map((p) => p.name).slice(0, 2).join(', then ');
    set(this.sub, `${clock(raid.time)}  ${raid.night ? 'Night, ' : ''}${raid.night ? raid.weather.name.toLowerCase() : raid.weather.name}  ${raid.leaving ? 'Leaving' : left ? `Route: ${left}` : ''}`);
    for (const [id, el] of Object.entries(this.parts)) {
      const v = op.body[id] / BODY[id].hp;
      el.style.fill = v <= 0 ? '#1c1613' : `color-mix(in oklab, #a5402a ${Math.round((1 - v) * 100)}%, #8b8f78)`;
    }
    set(this.gun, ITEMS[op.gun.id].name);
    set(this.ammo, op.reload > 0 ? 'Reloading' : `${op.mag} of ${op.stats.mag} ${this.#rounds} rounds`);
    set(this.meds, `${plural(op.medkits, 'medkit')}, ${plural(op.bandages, 'bandage')}${op.bleeding > 0 ? '. Bleeding!' : ''}`);
    this.meds.classList.toggle('bad', op.bleeding > 0);
    const used = kit.packGrid.items.reduce((s, i) => s + ITEMS[i.id].size[0] * ITEMS[i.id].size[1], 0);
    set(this.pack, kit.pack ? `${used}/${kit.packGrid.w * kit.packGrid.h}` : 'none');
    for (const [id, el] of Object.entries(this.buttons)) {
      el.disabled = !raid.canUse(id);
      el.style.setProperty('--wait', raid.cooldowns[id] / COMMANDS[id].cooldown);
      if (id === 'grenade') set(el.querySelector('b'), `Grenade ×${raid.grenadesLeft}`);
      if (id === 'hold') { set(el.querySelector('b'), raid.holding ? 'Move on' : 'Hold'); el.classList.toggle('on', raid.holding); }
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
