import { ARMORS, GUNS, HEAT, RARITIES, STYLES } from './config.js';
import { LEGENDARIES, totalValue } from './loot.js';
import { Raid } from './raid.js';
import { Renderer } from './render.js';
import { Sound } from './audio.js';
import { bank, equip, newStash } from './stash.js';

const STEP = 1 / 60;
const NEXT_RAID_IN = 12;
const SAVE_KEY = 'neon-exfil-save';
const $ = (id) => document.getElementById(id);
const money = (n) => `$${Math.round(n).toLocaleString('en-GB')}`;
const clock = (s) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;

// ---- Saving ------------------------------------------------------------------

function load() {
  try {
    const saved = JSON.parse(localStorage.getItem(SAVE_KEY));
    if (saved?.version === 1) return { ...newStash(), ...saved };
  } catch { /* A private window or a damaged save: start fresh. */ }
  return newStash();
}

function save() {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify({ ...stash, style, calm: renderer.calm }));
  } catch { /* Nowhere to save. The game still plays. */ }
}

const saved = load();
const { style: savedStyle, calm: savedCalm, ...stash } = saved;
let style = STYLES[savedStyle] ? savedStyle : 'balanced';

const renderer = new Renderer($('view'));
renderer.calm = savedCalm ?? matchMedia('(prefers-reduced-motion: reduce)').matches;
const sound = new Sound();

let raid = null;
let speed = 1;
let paused = false;
let slowFor = 0;
let hypeFor = 0;
let reportIn = 0;
let nextIn = 0;
let bankedReport = null;

// ---- Raids -------------------------------------------------------------------

function startRaid() {
  const { gun, armor, bought } = equip(stash);
  raid = new Raid({ seed: Math.floor(Math.random() * 2 ** 31), gun, armor, style, luck: stash.luck, heat: stash.streak });
  raid.bought = bought;
  renderer.begin(raid);
  $('report').close();
  $('hype').className = '';
  reportIn = 0;
  slowFor = 0;
  shownPouch = '';
}

function handle(e) {
  renderer.react(e);
  const { op } = raid;
  const volume = e.x === undefined ? 1 : Math.max(0.15, 1 - Math.hypot(e.x - op.x, e.y - op.y) / 260);
  if (e.type === 'loot') {
    const best = e.stowed.some(({ item }) => item.rarity === 'rare' || item.rarity === 'epic');
    if (e.stowed.length) sound.play(best ? 'rare' : 'loot');
  } else {
    sound.play(e.type, { gun: e.gun, volume });
  }
  if (e.type === 'legendary') {
    slowFor = 2.2;
    showHype('Legendary!', e.item, `${e.item.name} is safe in your pouch`);
  }
  if (e.type === 'ambush') showHype('Ambush!', null, 'Hold the exit', 1.6);
  if (e.type === 'extracted' || e.type === 'died') {
    const earned = bank(stash, raid.result);
    bankedReport = { ...raid.result, earned };
    reportIn = e.type === 'died' ? 1.8 : 1.1;
    save();
  }
}

function showHype(title, item, line, seconds = 3.6) {
  const box = $('hype');
  box.querySelector('b').textContent = title;
  box.querySelector('span').textContent = line;
  const art = box.querySelector('canvas');
  art.hidden = !item;
  if (item) paintIcon(art, item.icon);
  box.className = '';
  void box.offsetWidth;
  box.className = 'on';
  hypeFor = seconds;
}

// ---- Screen ------------------------------------------------------------------

function paintIcon(target, name) {
  const icon = renderer.icons[name];
  target.width = 12;
  target.height = 12;
  target.getContext('2d').drawImage(icon, Math.round((12 - icon.width) / 2), Math.round((12 - icon.height) / 2));
}

const text = (id, value) => {
  const el = $(id);
  if (el.textContent !== value) el.textContent = value;
};

function meter(id, value, max, label) {
  const el = $(id);
  el.firstElementChild.style.transform = `scaleX(${max ? Math.max(0, value / max) : 0})`;
  const words = `${label} ${Math.max(0, Math.ceil(value))}`;
  if (el.lastElementChild.textContent !== words) el.lastElementChild.textContent = words;
}

let shownPouch = '';
function drawPouch() {
  const { pouch, pouchSlots } = raid.bag;
  const key = pouch.map((i) => i.id).join();
  if (key === shownPouch && $('pouch').childElementCount) return;
  shownPouch = key;
  $('pouch').replaceChildren(...Array.from({ length: pouchSlots }, (_, i) => {
    const slot = document.createElement('li');
    const item = pouch[i];
    if (item) {
      const art = document.createElement('canvas');
      paintIcon(art, item.icon);
      slot.append(art);
      slot.title = item.name;
      slot.style.borderColor = RARITIES[item.rarity].color;
    }
    return slot;
  }));
}

const COMMAND_NOTES = {
  grenade: () => (raid.canUse('grenade') ? 'Target ready' : 'Needs a target'),
  medkit: () => `${raid.op.medkits} left`,
  push: () => `Rooms ${raid.stats.rooms} of ${Math.max(raid.roomGoal, raid.stats.rooms)}`,
  extract: () => (raid.forced ? 'On the way' : 'Go to exit'),
};

function drawHud() {
  const { op, bag } = raid;
  const gun = GUNS[op.gun];
  text('status', raid.result ? (raid.result.survived ? 'Extracted' : 'Down') : raid.status);
  text('heat', raid.heat ? `Heat ${raid.heat}${raid.heat === HEAT.max ? ' max' : ''}` : '');
  meter('hp', op.hp, op.maxHp, 'Health');
  meter('armor', op.armorLeft, op.armorMax, op.armorMax ? ARMORS[op.armor].name : 'No armor');
  text('gun', gun.name);
  text('ammo', op.reload > 0 ? 'Reloading' : `${op.mag}/${gun.mag}`);
  text('room', raid.map.cellAt(op.x, op.y).name);
  text('clock', clock(raid.time));
  text('pack-count', `${bag.pack.length}/${bag.packSlots}`);
  text('pack-value', money(totalValue(bag.pack)));
  drawPouch();
  renderer.drawMap($('map'));
  for (const button of document.querySelectorAll('[data-command]')) {
    const name = button.dataset.command;
    const wait = raid.cooldowns[name];
    const off = !raid.canUse(name);
    if (button.disabled !== off) button.disabled = off;
    const note = wait > 0 ? `Ready in ${Math.ceil(wait)}s` : COMMAND_NOTES[name]();
    const small = button.querySelector('small');
    if (small.textContent !== note) small.textContent = note;
  }
}

function showReport() {
  const r = bankedReport;
  bankedReport = null;
  const box = $('report');
  box.className = r.survived ? '' : 'dead';
  text('report-title', r.survived ? 'Made it out' : 'Lost in the zone');
  const lostGear = [r.gun !== 'pistol' && GUNS[r.gun].name, r.armor !== 'none' && ARMORS[r.armor].name].filter(Boolean);
  const lost = [...lostGear, 'your backpack'].join(', ').replace(/, ([^,]*)$/, ' and $1');
  text('report-line', r.survived
    ? `You brought home ${money(r.keptValue)} of loot. The next raid is hotter: tougher enemies, better crates.`
    : `You lost ${lost}. ${r.kept.length ? `The pouch saved ${money(r.keptValue)}.` : 'The pouch was empty.'}`);
  const byValue = (a, b) => b.value - a.value;
  const rows = [...r.kept.sort(byValue).map((item) => ({ item })), ...r.lost.sort(byValue).map((item) => ({ item, lost: true }))].slice(0, 8);
  $('report-items').replaceChildren(...rows.map(({ item, lost }) => {
    const li = document.createElement('li');
    if (lost) li.className = 'lost';
    const art = document.createElement('canvas');
    paintIcon(art, item.icon);
    const name = document.createElement('span');
    name.textContent = item.name;
    name.style.color = RARITIES[item.rarity].color;
    li.append(art, name);
    return li;
  }));
  const facts = [
    ['Money', money(stash.money)], ['Kills', r.kills], ['Crates', r.crates],
    ['Raids survived', `${stash.survived} of ${stash.raids}`], ['Best haul', money(stash.bestHaul)],
    ['Legendaries', `${new Set(stash.legendaries).size} of ${LEGENDARIES.length}`],
  ];
  $('report-facts').replaceChildren(...facts.map(([k, v]) => {
    const div = document.createElement('div');
    const dt = document.createElement('dt');
    const dd = document.createElement('dd');
    dt.textContent = k;
    dd.textContent = v;
    div.append(dt, dd);
    return div;
  }));
  nextIn = NEXT_RAID_IN;
  box.show();
}

for (const [id, s] of Object.entries(STYLES)) {
  const label = document.createElement('label');
  label.innerHTML = `<input type="radio" name="style" id="style-${id}" value="${id}"><span>${s.name}<small>${s.rooms} rooms</small></span>`;
  $('styles').append(label);
}
$(`style-${style}`).checked = true;
$('styles').addEventListener('change', (e) => {
  style = e.target.value;
  save();
});

// ---- Buttons -----------------------------------------------------------------

$('commands').addEventListener('click', (e) => {
  const name = e.target.closest('[data-command]')?.dataset.command;
  if (name) raid.use(name);
});
$('next').addEventListener('click', startRaid);
$('speed').addEventListener('click', () => {
  speed = speed === 1 ? 2 : speed === 2 ? 4 : 1;
  text('speed', `Speed ${speed}x`);
});
$('pause').addEventListener('click', () => {
  paused = !paused;
  $('pause').setAttribute('aria-pressed', paused);
  text('pause', paused ? 'Resume' : 'Pause');
});
$('sound').addEventListener('click', () => {
  sound.enable(!sound.on);
  $('sound').setAttribute('aria-pressed', sound.on);
  text('sound', sound.on ? 'Sound on' : 'Sound off');
});
const showCalm = () => $('calm').setAttribute('aria-pressed', renderer.calm);
$('calm').addEventListener('click', () => {
  renderer.calm = !renderer.calm;
  showCalm();
  save();
});
showCalm();
new ResizeObserver(() => renderer.resize()).observe($('view'));

// ---- Loop --------------------------------------------------------------------

let last = performance.now();
let owed = 0;
let shown = 0;
function frame(at) {
  requestAnimationFrame(frame);
  const real = Math.min(0.1, (at - last) / 1000);
  last = at;
  if (paused) return;
  slowFor = Math.max(0, slowFor - real);
  if (hypeFor > 0 && (hypeFor -= real) <= 0) $('hype').className = '';
  const scale = slowFor > 0 ? 0.12 : speed;
  owed += real * scale;
  while (owed >= STEP) {
    owed -= STEP;
    raid.step(STEP);
    const events = raid.events.splice(0);
    events.forEach(handle);
    if (events.some((e) => e.type === 'legendary')) owed = 0;
  }
  shown += real * Math.max(0.35, scale);
  renderer.draw(real * Math.max(0.35, scale), shown);
  drawHud();
  if (reportIn > 0 && (reportIn -= real) <= 0) showReport();
  if ($('report').open) {
    nextIn -= real;
    text('next', `Start next raid (${Math.max(0, Math.ceil(nextIn))})`);
    if (nextIn <= 0) startRaid();
  }
}

startRaid();
requestAnimationFrame(frame);
