import { Sound } from './audio.js';
import { TILE } from './config.js';
import { Controls } from './controls.js';
import { h, money } from './dom.js';
import { Hud } from './hud.js';
import { ITEMS } from './items.js';
import { GROUND, MAP_W } from './map.js';
import { Menu } from './menu.js';
import { Profile } from './profile.js';
import { Raid, theValley } from './raid.js';
import { Renderer } from './render.js';

const STEP = 1 / 60;
/** How far off a sound can still be heard, in map units. */
const EARSHOT = { step: 210, hit: 420, kill: 420, spark: 260, reload: 230, alerted: 330, shot: 1500, boom: 1600 };

const $ = (id) => document.getElementById(id);
const profile = Profile.load();
const sound = new Sound();
const map = theValley();
const renderer = new Renderer($('view'), map);
const toasts = $('toasts');
let raid = null;
let paused = false;
let slow = 0;
let lastTick = 0;
sound.volume = profile.settings.volume;
sound.weather = profile.settings.weather;

function toast(text, kind = '') {
  const el = h('p', { class: kind }, text);
  toasts.append(el);
  while (toasts.children.length > 3) toasts.firstChild.remove();
  setTimeout(() => el.remove(), 3200);
}

const menu = new Menu($('menu'), profile, map, { deploy, sound, toast });
const hud = new Hud($('hud'), profile, { sound, toast, resume: () => pause(false), abandon: () => { pause(false); raid.giveUp(); } });
const controls = new Controls($('view'), { active: () => raid && !raid.result, order });

/** A key that does one thing when it goes down. */
function order(name) {
  if (name === 'pause') {
    if (hud.panel && !paused) hud.open(hud.panel);
    else pause(!paused);
    return;
  }
  if (paused) return;
  const { input } = raid;
  const orders = {
    reload: () => hud.dragger.held || raid.reload(),
    crouch: () => { input.crouch = !input.crouch; },
    use: () => { input.use = true; },
    takeAll: () => hud.takeAll(),
    grenade: () => hud.panel || raid.throwGrenade(),
    medkit: () => raid.treat('medkit'),
    bandage: () => raid.treat('bandage'),
    first: () => raid.draw('gun'),
    second: () => raid.draw('second'),
    rounds: () => raid.cycleRounds(),
    bag: () => hud.open('pack'),
    map: () => hud.open('map'),
  };
  orders[name]();
}

function pause(on) {
  if (!raid || paused === on) return;
  paused = on;
  controls.release();
  hud.pause(on);
  if (!on) profile.save();
}

function deploy(asDrifter = false) {
  const seed = (Math.random() * 2 ** 32) >>> 0;
  raid = new Raid(asDrifter ? profile.scavSetup(seed) : profile.raidSetup(seed));
  paused = false;
  controls.release();
  renderer.reset();
  menu.root.hidden = true;
  document.body.classList.add('raiding');
  hud.start(raid);
}

function finish() {
  const report = raid.scav ? profile.finishScav(raid.result) : profile.finishRaid(raid.result);
  profile.save();
  raid = null;
  hud.root.hidden = true;
  document.body.classList.remove('raiding');
  sound.ambience(null);
  menu.report(report, () => { profile.gearUp(); profile.save(); deploy(); });
}

const groundAt = (x, y) => {
  const g = map.ground[Math.floor(y / TILE) * MAP_W + Math.floor(x / TILE)];
  return g === GROUND.boards ? 'wood' : [GROUND.concrete, GROUND.tiles, GROUND.road].includes(g) ? 'hard' : raid.weather.rain ? 'wet' : 'soft';
};

function play(events) {
  const { op } = raid;
  for (const e of events) {
    if (e.type === 'legendary') slow = 1.2;
    if (e.x === undefined || e.mine) {
      sound.play(e.type, e.mine ? { ...e, ground: groundAt(e.x, e.y) } : e);
      continue;
    }
    const d = Math.hypot(e.x - op.x, e.y - op.y);
    const part = d / (EARSHOT[e.type] ?? 700);
    if (part >= 1) continue;
    const blocked = d > 20 && !map.sees(op.x, op.y, e.x, e.y);
    sound.play(e.type, e.type === 'step' ? { ...e, ground: groundAt(e.x, e.y) } : e, {
      volume: (1 - part) ** 1.7 * (blocked ? 0.7 : 1), pan: Math.max(-0.85, Math.min(0.85, (e.x - op.x) / 260)), muffle: Math.min(0.92, part * 0.7 + (blocked ? 0.3 : 0)),
    });
  }
}

function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (now - (frame.last ?? now)) / 1000);
  frame.last = now;
  if (now - lastTick > 4000) {
    lastTick = now;
    const { sold, news } = profile.catchUp();
    for (const line of news.slice(-3)) toast(line);
    for (const s of sold) toast(`${s.buyer} bought your ${ITEMS[s.item.id].name} for ${money(s.price)}`);
    if (!raid) {
      profile.save();
      // Redrawing would snatch focus from a box being typed in.
      if (!['INPUT', 'SELECT'].includes(document.activeElement?.tagName)) menu.render();
    }
  }
  if (!raid) {
    renderer.terrain.warm();
    renderer.drawIdle(now / 1000);
    return;
  }
  if (paused) return;
  slow = Math.max(0, slow - dt);
  frame.owed = (frame.owed ?? 0) + dt * (raid.result || slow > 0 ? 0.35 : 1);
  renderer.mouse = controls.mouse;
  renderer.busy = Boolean(hud.panel);
  document.body.classList.toggle('panel-open', Boolean(hud.panel));
  controls.apply(raid, renderer, Boolean(hud.panel));
  while (frame.owed >= STEP && !raid.result) {
    frame.owed -= STEP;
    raid.step(STEP);
  }
  const events = raid.events.splice(0);
  renderer.react(raid, events);
  hud.react(events);
  play(events);
  renderer.update(raid, dt);
  renderer.draw(raid);
  hud.update();
  sound.ambience({ rain: Math.min(1, raid.weather.rain / 90), inside: Boolean(map.buildingAt(raid.op.x, raid.op.y)), health: raid.health }, now / 1000);
  if (raid.result) {
    frame.ending = (frame.ending ?? 1.8) - dt;
    if (frame.ending <= 0) {
      frame.ending = undefined;
      finish();
    }
  }
}

window.addEventListener('wheel', (e) => {
  if (!raid || e.target.closest?.('.drawer')) return;
  e.preventDefault();
  renderer.zoomBy(Math.exp(-e.deltaY * 0.001));
}, { passive: false });

// Nobody should die because a message popped up.
window.addEventListener('blur', () => { if (raid && !raid.result) pause(true); });
document.addEventListener('visibilitychange', () => { if (document.hidden && raid && !raid.result) pause(true); });

// Browsers only allow sound after a click.
window.addEventListener('pointerdown', () => { if (profile.settings.sound) sound.enable(true); }, { once: true });
window.addEventListener('resize', () => renderer.resize());

if (new URLSearchParams(location.search).has('debug')) window.game = { profile, menu, hud, renderer, get raid() { return raid; }, controls, deploy, pause };

menu.render();
document.fonts?.ready.then(() => menu.render());
requestAnimationFrame(frame);
