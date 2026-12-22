import { Sound } from './audio.js';
import { h, money } from './dom.js';
import { Hud } from './hud.js';
import { ITEMS } from './items.js';
import { Menu } from './menu.js';
import { Profile } from './profile.js';
import { Raid, theValley } from './raid.js';
import { Renderer } from './render.js';

const STEP = 1 / 60;
const SPEEDS = [1, 2, 4];
const NEXT_RAID_WAIT = 12;
/** Raids carry on while the tab is in the background, up to this many seconds. */
const MAX_AWAY = 3600;

const $ = (id) => document.getElementById(id);
const profile = Profile.load();
const sound = new Sound();
const map = theValley();
const renderer = new Renderer($('view'), map);
const toasts = $('toasts');
let raid = null;
let speed = 1;
let debt = 0;
let slow = 0;
let wait = null;
let lastTick = 0;

function toast(text, kind = '') {
  const el = h('p', { class: kind }, text);
  toasts.append(el);
  while (toasts.children.length > 3) toasts.firstChild.remove();
  setTimeout(() => el.remove(), 3200);
}

const menu = new Menu($('menu'), profile, map, { deploy, sound, toast });
const hud = new Hud($('hud'), profile, {
  zoom: (k) => raid && renderer.zoomBy(raid, k),
  speed: () => {
    speed = SPEEDS[(SPEEDS.indexOf(speed) + 1) % SPEEDS.length];
    hud.setSpeed(speed);
  },
  sound, toast,
});
hud.setSpeed(speed);

function deploy(asScav = false) {
  wait = null;
  const seed = (Math.random() * 2 ** 32) >>> 0;
  raid = new Raid(asScav ? profile.scavSetup(seed) : profile.raidSetup(seed));
  renderer.reset();
  menu.root.hidden = true;
  hud.start(raid);
}

function finish() {
  const report = raid.scav ? profile.finishScav(raid.result) : profile.finishRaid(raid.result);
  profile.save();
  raid = null;
  hud.root.hidden = true;
  const next = {
    left: profile.settings.autoRaid ? NEXT_RAID_WAIT : 0,
    stop() { this.left = 0; this.onTick(0); if (wait === this) wait = null; },
    again() { profile.gearUp(); profile.save(); deploy(); },
    onTick() {},
    close() {},
  };
  menu.report(report, next);
  if (next.left) wait = next;
}

function play(events) {
  const { op } = raid;
  for (const e of events) {
    const volume = e.x === undefined ? 1 : Math.max(0.08, 1 - Math.hypot(e.x - op.x, e.y - op.y) / 700);
    if (e.type === 'shot') sound.play('shot', { gun: e.gun, quiet: e.quiet, volume });
    else if (e.type === 'spotted') sound.play('alert');
    else if (e.type === 'legendary') {
      sound.play('legendary');
      slow = 1.4;
    } else sound.play(e.type, { volume });
  }
}

/** Runs the raid forward without drawing it. Returns the seconds it managed within `ms`. */
function rush(seconds, ms) {
  const until = performance.now() + ms;
  let done = 0;
  while (raid && !raid.result && done < seconds && performance.now() < until) {
    for (let i = 0; i < 30; i++) raid.step(STEP * 2);
    raid.events.length = 0;
    done += 1;
  }
  return done;
}

function frame(now) {
  requestAnimationFrame(frame);
  const real = Math.min(MAX_AWAY, (now - (frame.last ?? now)) / 1000);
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
  if (wait) {
    wait.left -= real;
    wait.onTick(Math.ceil(wait.left));
    if (wait.left <= 0) {
      const next = wait;
      wait = null;
      next.close();
      next.again();
    }
  }
  if (!raid) {
    renderer.terrain.warm();
    renderer.drawIdle(now / 1000);
    return;
  }
  if (real > 2) debt += real * speed;
  if (debt > 0) {
    debt = Math.max(0, debt - rush(debt, 30));
    renderer.fresh = true;
    if (raid.result) debt = 0;
  }
  const dt = Math.min(0.1, real);
  slow = Math.max(0, slow - dt);
  frame.owed = (frame.owed ?? 0) + dt * (slow > 0 ? 0.25 : speed);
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
  if (raid.result) {
    frame.ending = (frame.ending ?? 1.4) - dt;
    if (frame.ending <= 0) {
      frame.ending = undefined;
      finish();
    }
  }
}

window.addEventListener('wheel', (e) => {
  if (!raid || e.target.closest?.('.drawer')) return;
  e.preventDefault();
  renderer.zoomBy(raid, Math.exp(-e.deltaY * 0.0014));
}, { passive: false });

// Pinch to zoom.
const fingers = new Map();
let gap = 0;
$('view').addEventListener('pointerdown', (e) => fingers.set(e.pointerId, e));
$('view').addEventListener('pointermove', (e) => {
  if (!fingers.has(e.pointerId)) return;
  fingers.set(e.pointerId, e);
  if (fingers.size !== 2) return;
  const [a, b] = [...fingers.values()];
  const now = Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
  if (gap && raid) renderer.zoomBy(raid, now / gap);
  gap = now;
});
for (const type of ['pointerup', 'pointercancel']) window.addEventListener(type, (e) => { fingers.delete(e.pointerId); gap = 0; });

// Browsers only allow sound after a click.
window.addEventListener('pointerdown', () => { if (profile.settings.sound) sound.enable(true); }, { once: true });
window.addEventListener('resize', () => renderer.resize());

if (new URLSearchParams(location.search).has('debug')) window.game = { profile, menu, hud, renderer, get raid() { return raid; }, set speed(v) { speed = v; } };

menu.render();
document.fonts?.ready.then(() => menu.render());
requestAnimationFrame(frame);
