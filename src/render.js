import { BOSSES, EXTRACT_TIME, EYES, TILE } from './config.js';
import { MAP_H, MAP_W } from './map.js';
import { Terrain } from './terrain.js';

const FOG = 0.25;
const LOOKS = {
  op: { coat: '#565a45', vest: '#3b3f33', head: '#5b6044', pack: '#4a4d38' },
  scav: { coat: '#5c4a38', vest: null, head: '#3a3029', pack: null },
  deserter: { coat: '#4f5340', vest: '#5a5240', head: '#6b5a45', pack: '#4b4836' },
  guard: { coat: '#47503f', vest: '#33392e', head: '#3f4838', pack: null },
  rival: { coat: '#2f3233', vest: '#20221f', head: '#26282a', pack: '#3a3a35' },
  boss: { coat: '#6e6047', vest: '#3a2a22', head: '#4d1f18', pack: null },
  butcher: { coat: '#6b2f25', vest: '#3b3a36', head: '#8a6c55', pack: '#2c2a26' },
  vesna: { coat: '#a09a88', vest: '#6d6a5e', head: '#7d2430', pack: null },
  heron: { coat: '#4a5236', vest: '#5c6342', head: '#3b4530', pack: '#3f4630' },
  crew: { coat: '#35352f', vest: '#1f1f1c', head: '#22231f', pack: null },
};
const GUN_LENGTH = { pm9: 6, breaker: 15, kestrel: 11, kr5: 14, vk308: 17, longbow: 20, harrow: 19, mauler: 18, wisp: 14 };
const smooth = (a, b, k) => a + (b - a) * k;

export class Renderer {
  constructor(canvas, map) {
    this.canvas = canvas;
    this.c = canvas.getContext('2d', { alpha: false });
    this.map = map;
    this.terrain = new Terrain(map);
    this.fog = document.createElement('canvas');
    this.fogC = this.fog.getContext('2d');
    this.cam = { x: 0, y: 0, zoom: 2 };
    /** Set by the player with the wheel, on top of what the view is already doing. */
    this.wantZoom = 1;
    this.mouse = { x: 0, y: 0 };
    this.view = { x: 0, y: 0 };
    this.look = { x: 0, y: 0 };
    this.resize();
    this.reset();
  }

  reset() {
    this.bits = [];
    this.stains = [];
    this.casings = [];
    this.flashes = [];
    /** Where the latest hits came from, and marks for the player's own. */
    this.wounds = [];
    this.mark = null;
    this.pings = [];
    this.shake = 0;
    this.hurt = 0;
    this.fresh = true;
    this.look = { x: 0, y: 0 };
  }

  resize() {
    const { clientWidth: w, clientHeight: h } = this.canvas;
    this.w = Math.max(1, w);
    this.h = Math.max(1, h);
    this.dpr = Math.min(2, window.devicePixelRatio || 1);
    this.canvas.width = this.w * this.dpr;
    this.canvas.height = this.h * this.dpr;
    this.fog.width = Math.ceil(this.w * FOG);
    this.fog.height = Math.ceil(this.h * FOG);
  }

  /** The camera can only pull back as far as the operator can see, so a scope opens the view up. */
  zoomRange(raid) {
    const half = Math.min(this.w, this.h) / 2;
    const far = Math.max((half * 0.96) / raid.op.view, this.w / (MAP_W * TILE), this.h / (MAP_H * TILE), 0.35);
    return { far, near: Math.max(4.5, far * 1.2) };
  }

  zoomBy(factor) {
    this.wantZoom = Math.min(1.8, Math.max(0.55, this.wantZoom * factor));
  }

  /** The point on the map under a point on the screen. */
  toWorld({ x, y }) {
    return { x: this.cam.x + (x - this.w / 2) / this.cam.zoom, y: this.cam.y + (y - this.h / 2) / this.cam.zoom };
  }

  /** Turns things that happened in the raid into sparks, smoke and shaking. */
  react(raid, events) {
    const { op } = raid;
    const puff = (x, y, n, make) => { for (let i = 0; i < n; i++) this.bits.push({ x, y, t: 0, ...make(Math.random() * 6.28, Math.random()) }); };
    for (const e of events) {
      if (e.type === 'shot') {
        const seen = e.friendly || raid.map.sees(op.x, op.y, e.x, e.y);
        if (!seen) continue;
        const len = GUN_LENGTH[e.gun] + 4;
        const x = e.x + Math.cos(e.angle) * len;
        const y = e.y + Math.sin(e.angle) * len;
        if (!e.quiet) this.flashes.push({ x, y, angle: e.angle, t: 0.05, size: e.gun === 'breaker' ? 15 : e.gun === 'pm9' ? 8 : 12 });
        puff(x, y, 2, (a, r) => ({ vx: Math.cos(e.angle) * 22 + Math.cos(a) * 6, vy: Math.sin(e.angle) * 22 + Math.sin(a) * 6, life: 0.7 + r * 0.6, size: 2, grow: 8, color: '150,148,138', alpha: 0.2 }));
        this.casings.push({ x: e.x, y: e.y, vx: Math.cos(e.angle + 1.7) * 36, vy: Math.sin(e.angle + 1.7) * 36, a: Math.random() * 6, t: 0 });
        if (this.casings.length > 160) this.casings.shift();
        if (e.friendly) this.shake = Math.max(this.shake, e.gun === 'longbow' || e.gun === 'breaker' ? 4 : 1.6);
      }
      if (e.type === 'spark') {
        puff(e.x, e.y, 3, (a, r) => ({ vx: -Math.cos(e.angle) * 40 + Math.cos(a) * 45, vy: -Math.sin(e.angle) * 40 + Math.sin(a) * 45, life: 0.12 + r * 0.16, size: 0.8, grow: 0, color: '226,184,120', alpha: 0.9 }));
        puff(e.x, e.y, 3, (a, r) => ({ vx: Math.cos(a) * 9, vy: Math.sin(a) * 9, life: 0.6 + r * 0.5, size: 2, grow: 7, color: '122,114,98', alpha: 0.28 }));
      }
      if (e.type === 'hit' || e.type === 'hurt') {
        const angle = e.angle ?? Math.random() * 6.28;
        puff(e.x, e.y, e.stopped ? 2 : 7, (a, r) => ({ vx: Math.cos(angle) * 40 * r + Math.cos(a) * 16, vy: Math.sin(angle) * 40 * r + Math.sin(a) * 16, life: 0.25 + r * 0.25, size: 1.1, grow: 1.5, color: e.stopped ? '190,184,160' : '104,20,14', alpha: 0.85 }));
        if (!e.stopped) this.#stain(e.x + Math.cos(angle) * 8, e.y + Math.sin(angle) * 8, 1.5 + Math.random() * 2.4);
      }
      if (e.type === 'hurt') {
        this.shake = Math.max(this.shake, 5);
        this.hurt = Math.min(1, this.hurt + 0.5);
        if (e.angle !== undefined) this.wounds.push({ angle: e.angle + Math.PI, t: 0 });
      }
      if (e.type === 'hit' || e.type === 'kill') this.mark = { t: 0, kill: e.type === 'kill', head: e.head, stopped: e.stopped };
      if (e.type === 'kill') this.#stain(e.x, e.y, 7);
      if (e.type === 'heard') this.pings.push({ x: e.x, y: e.y, t: 0 });
      if (e.type === 'boom') {
        this.shake = 11;
        this.flashes.push({ x: e.x, y: e.y, angle: 0, t: 0.09, size: 60, round: true });
        this.stains.push({ x: e.x, y: e.y, r: 20, a: 0, burn: true });
        puff(e.x, e.y, 26, (a, r) => ({ vx: Math.cos(a) * 90 * r, vy: Math.sin(a) * 90 * r, life: 0.9 + r * 1.3, size: 5, grow: 17, color: r > 0.6 ? '56,52,46' : '98,90,78', alpha: 0.5 }));
        puff(e.x, e.y, 18, (a, r) => ({ vx: Math.cos(a) * 210 * r, vy: Math.sin(a) * 210 * r, life: 0.3 + r * 0.4, size: 1.4, grow: 0, color: '232,164,88', alpha: 1 }));
      }
    }
  }

  #stain(x, y, r) {
    this.stains.push({ x, y, r, a: Math.random() * 6.28 });
    if (this.stains.length > 120) this.stains.shift();
  }

  update(raid, dt) {
    const { op } = raid;
    const { cam, map } = this;
    const { near, far } = this.zoomRange(raid);
    // Leans toward the cursor, and further while aiming, which also opens the view up as far as the sights reach.
    const size = Math.min(this.w, this.h);
    const scoped = op.ads ? op.aim : 0;
    const base = size / 340;
    const zoom = Math.min(near, Math.max(far, (base + (Math.min(base, size / Math.min(820, op.view * 1.25)) - base) * scoped) * this.wantZoom));
    cam.zoom = this.fresh ? zoom : smooth(cam.zoom, zoom, 1 - Math.exp(-dt * 6));
    const lean = (0.2 + 0.28 * scoped) / cam.zoom;
    const ease = this.fresh ? 1 : 1 - Math.exp(-dt * 9);
    this.look.x = smooth(this.look.x, (this.mouse.x - this.w / 2) * lean, ease);
    this.look.y = smooth(this.look.y, (this.mouse.y - this.h / 2) * lean, ease);
    const vw = this.w / cam.zoom;
    const vh = this.h / cam.zoom;
    // Runs a little past the map's edge, so the operator is never stuck under the buttons.
    const spare = Math.min(this.w, this.h) * 0.3 / cam.zoom;
    const keep = (at, view, size) => (view >= size + spare * 2 ? size / 2 : Math.min(size - view / 2 + spare, Math.max(view / 2 - spare, at)));
    cam.x = keep(op.x + this.look.x, vw, MAP_W * TILE);
    cam.y = keep(op.y + this.look.y, vh, MAP_H * TILE);
    this.fresh = false;
    this.shake *= Math.exp(-dt * 9);
    this.hurt = Math.max(0, this.hurt - dt * 0.7);
    for (const b of this.bits) {
      b.t += dt;
      b.x += b.vx * dt;
      b.y += b.vy * dt;
      b.vx *= Math.exp(-dt * 3.4);
      b.vy *= Math.exp(-dt * 3.4);
      b.size += b.grow * dt;
    }
    this.bits = this.bits.filter((b) => b.t < b.life).slice(-420);
    for (const k of this.casings) {
      if (k.t > 0.35) continue;
      k.t += dt;
      k.x += k.vx * dt;
      k.y += k.vy * dt;
      k.a += dt * 18;
    }
    for (const f of this.flashes) f.t -= dt;
    this.flashes = this.flashes.filter((f) => f.t > 0);
    for (const o of this.wounds) o.t += dt;
    this.wounds = this.wounds.filter((o) => o.t < 1.4);
    if (this.mark && (this.mark.t += dt) > 0.28) this.mark = null;
    for (const p of this.pings) p.t += dt;
    this.pings = this.pings.filter((p) => p.t < 1.2);
    for (const r of this.terrain.roofs) {
      const { x, y, w, h } = r.box;
      const gap = Math.hypot(Math.max(x - op.x, 0, op.x - x - w), Math.max(y - op.y, 0, op.y - y - h));
      const inside = raid.spotted.some((e) => e.x > x && e.x < x + w && e.y > y && e.y < y + h);
      const locked = map.vaults.some((v) => v.x === x && v.y === y && !raid.unlocked.has(v));
      r.alpha = smooth(r.alpha, locked ? 1 : gap < 26 ? 0 : inside ? 0.25 : 1, 1 - Math.exp(-dt * 5));
    }
  }

  draw(raid) {
    const { c, cam, map, terrain } = this;
    const { op } = raid;
    const k = cam.zoom * this.dpr;
    const sx = (Math.random() - 0.5) * this.shake;
    const sy = (Math.random() - 0.5) * this.shake;
    const view = { x: cam.x - this.w / 2 / cam.zoom, y: cam.y - this.h / 2 / cam.zoom, w: this.w / cam.zoom, h: this.h / cam.zoom };
    this.view = view;
    const visible = (o, pad) => o.x > view.x - pad && o.y > view.y - pad && o.x < view.x + view.w + pad && o.y < view.y + view.h + pad;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.globalAlpha = 1;
    c.fillStyle = '#22251e';
    c.fillRect(0, 0, this.canvas.width, this.canvas.height);
    c.setTransform(k, 0, 0, k, -view.x * k + sx * this.dpr, -view.y * k + sy * this.dpr);
    terrain.draw(c, view);
    this.#water(c, view, raid.time);

    for (const s of this.stains) {
      if (!visible(s, 30)) continue;
      c.fillStyle = s.burn ? 'rgba(12,11,9,.6)' : 'rgba(58,12,9,.62)';
      c.beginPath();
      c.ellipse(s.x, s.y, s.r, s.r * 0.72, s.a, 0, 7);
      c.fill();
    }
    c.fillStyle = '#a88b4a';
    if (cam.zoom > 1.4) for (const s of this.casings) if (visible(s, 5)) { c.save(); c.translate(s.x, s.y); c.rotate(s.a); c.fillRect(-1, -0.4, 2, 0.8); c.restore(); }
    for (const b of raid.bodies) if (visible(b, 20)) this.#corpse(b);
    for (const b of raid.piles) if (visible(b, 20)) this.#pile(b);
    this.#marks(raid, visible);
    this.#exits(raid);
    for (const b of map.bushes) if (visible(b, 20)) c.drawImage(terrain.bushes[b.variant], b.x - b.r, b.y - b.r, b.r * 2, b.r * 2);
    for (const e of raid.spotted) if (visible(e, 30)) this.#person(e, LOOKS[e.kind], raid.time, e.gun.id);
    this.#person(op, { ...LOOKS.op, head: raid.kit.helmet ? '#5b6044' : '#3b3128', vest: raid.kit.armor ? '#4a4c3a' : null, pack: raid.kit.pack ? '#565c3f' : null }, raid.time, op.bare ? null : op.gun.id);
    for (const g of raid.grenades) {
      const up = Math.sin(Math.min(1, g.t / g.fuse) * 3.14) * 14;
      c.fillStyle = 'rgba(0,0,0,.4)';
      c.beginPath();
      c.arc(g.x, g.y, 2, 0, 7);
      c.fill();
      c.fillStyle = '#3e4632';
      c.beginPath();
      c.arc(g.x, g.y - up, 2.2, 0, 7);
      c.fill();
    }
    c.lineCap = 'round';
    for (const b of raid.bullets) {
      if (!visible(b, 40)) continue;
      const tail = Math.min(30, Math.hypot(b.x - b.x0, b.y - b.y0));
      const g = c.createLinearGradient(b.x, b.y, b.x - Math.cos(b.angle) * tail, b.y - Math.sin(b.angle) * tail);
      g.addColorStop(0, 'rgba(240,214,160,.85)');
      g.addColorStop(1, 'rgba(240,214,160,0)');
      c.strokeStyle = g;
      c.lineWidth = Math.max(0.7, 1.1 / cam.zoom);
      c.beginPath();
      c.moveTo(b.x, b.y);
      c.lineTo(b.x - Math.cos(b.angle) * tail, b.y - Math.sin(b.angle) * tail);
      c.stroke();
    }
    for (const b of this.bits) {
      c.fillStyle = `rgba(${b.color},${b.alpha * (1 - b.t / b.life)})`;
      c.beginPath();
      c.arc(b.x, b.y, b.size, 0, 7);
      c.fill();
    }
    for (const f of this.flashes) this.#flash(f);

    for (const t of map.trees) {
      if (!visible(t, 40)) continue;
      const gap = Math.hypot(t.x - op.x, t.y - op.y);
      c.save();
      c.globalAlpha = gap < 62 ? 0.3 : gap < 100 ? 0.3 + ((gap - 62) / 38) * 0.6 : 0.92;
      c.translate(t.x, t.y);
      c.rotate(t.spin + Math.sin(raid.time * 0.7 + t.x) * 0.015);
      const r = t.r * 1.3;
      c.drawImage(terrain.trees[t.variant], -r, -r, r * 2, r * 2);
      c.restore();
    }
    for (const r of terrain.roofs) {
      if (r.alpha < 0.02 || r.x > view.x + view.w || r.y > view.y + view.h || r.x + r.w < view.x || r.y + r.h < view.y) continue;
      c.globalAlpha = r.alpha;
      c.drawImage(r.canvas, r.x, r.y, r.w, r.h);
    }
    c.globalAlpha = 1;
    this.#doors(raid);
    this.#light(raid, view);
    this.#darkness(raid, view);
    this.#overlay(raid, view, k);
  }

  /** A slow drift over the empty valley, behind the menus. */
  drawIdle(time) {
    const { c, map, terrain } = this;
    const zoom = Math.max(1.5, this.w / 900) * this.dpr;
    const w = this.canvas.width / zoom;
    const h = this.canvas.height / zoom;
    const at = { x: 1200 + Math.sin(time * 0.012) * 700, y: 800 + Math.sin(time * 0.019 + 1) * 420 };
    const view = { x: at.x - w / 2, y: at.y - h / 2, w, h };
    c.setTransform(zoom, 0, 0, zoom, -view.x * zoom, -view.y * zoom);
    c.globalAlpha = 1;
    c.fillStyle = '#22251e';
    c.fillRect(view.x, view.y, w, h);
    terrain.draw(c, view);
    for (const r of terrain.roofs) c.drawImage(r.canvas, r.x, r.y, r.w, r.h);
    for (const t of map.trees) {
      if (t.x < view.x - 50 || t.y < view.y - 50 || t.x > view.x + w + 50 || t.y > view.y + h + 50) continue;
      const r = t.r * 1.3;
      c.drawImage(terrain.trees[t.variant], t.x - r, t.y - r, r * 2, r * 2);
    }
    c.fillStyle = 'rgba(10,12,11,.55)';
    c.fillRect(view.x, view.y, w, h);
  }

  #water(c, view, t) {
    c.strokeStyle = 'rgba(150,170,170,.09)';
    c.lineWidth = 1;
    c.beginPath();
    for (let y = Math.max(0, Math.floor(view.y / 22) * 22); y < view.y + view.h; y += 22) {
      const row = Math.min(MAP_H - 1, Math.floor(y / TILE));
      let left = -1;
      for (let x = 88; x < 116; x++) if (this.map.ground[row * MAP_W + x] === 6) { left = x; break; }
      if (left < 0) continue;
      for (let i = 0; i < 3; i++) {
        const x = left * TILE + ((i * 41 + y * 7 + t * 9) % 86) + 6;
        c.moveTo(x, y + Math.sin(t + i) * 2);
        c.lineTo(x + 13, y + Math.sin(t + i) * 2);
      }
    }
    c.stroke();
  }

  /** A bundle of dropped things. */
  #pile(b) {
    const { c } = this;
    c.fillStyle = 'rgba(0,0,0,.4)';
    c.beginPath();
    c.ellipse(b.x + 1.5, b.y + 2, 7, 5, 0, 0, 7);
    c.fill();
    c.fillStyle = '#57523c';
    c.beginPath();
    c.roundRect(b.x - 6, b.y - 4, 12, 8, 3);
    c.fill();
    c.strokeStyle = '#2a281e';
    c.lineWidth = 1;
    c.beginPath();
    c.moveTo(b.x - 5, b.y - 1); c.lineTo(b.x + 5, b.y + 1);
    c.stroke();
  }

  #corpse(b) {
    const { c } = this;
    const look = LOOKS[b.kind];
    c.save();
    c.translate(b.x, b.y);
    c.rotate(b.angle);
    c.lineCap = 'round';
    c.strokeStyle = '#2d2c26';
    c.lineWidth = 3;
    c.beginPath();
    c.moveTo(-3, -2); c.lineTo(-13, -5);
    c.moveTo(-3, 2); c.lineTo(-12, 4);
    c.stroke();
    c.strokeStyle = look.coat;
    c.lineWidth = 2.6;
    c.beginPath();
    c.moveTo(4, -4); c.lineTo(7, -10);
    c.moveTo(4, 4); c.lineTo(10, 8);
    c.stroke();
    c.fillStyle = look.coat;
    c.beginPath();
    c.ellipse(1, 0, 7, 5, 0, 0, 7);
    c.fill();
    if (look.vest) { c.fillStyle = look.vest; c.beginPath(); c.ellipse(1.5, 0, 4.6, 4, 0, 0, 7); c.fill(); }
    c.fillStyle = look.head;
    c.beginPath();
    c.arc(10, 0, 3.2, 0, 7);
    c.fill();
    c.restore();
  }

  #person(f, look, time, gun) {
    const { c } = this;
    const moving = Math.hypot(f.vx, f.vy) > 4;
    const step = Math.sin(f.walk * 0.24);
    const s = f.crouch ? 0.9 : 1;
    c.save();
    c.translate(f.x, f.y);
    c.fillStyle = 'rgba(0,0,0,.42)';
    c.beginPath();
    c.ellipse(2.4, 3, 8 * s, 7 * s, 0, 0, 7);
    c.fill();
    c.save();
    c.rotate(moving ? Math.atan2(f.vy, f.vx) : f.angle);
    c.fillStyle = '#211f1a';
    for (const side of [-1, 1]) {
      c.beginPath();
      c.ellipse(moving ? step * side * 4.5 : f.crouch ? side * 2 - 1 : 0, side * 2.6, 3.4, 1.7, 0, 0, 7);
      c.fill();
    }
    c.restore();
    c.rotate(f.angle + (moving ? step * 0.05 : 0));
    c.scale(s, s);
    if (look.pack) {
      c.fillStyle = look.pack;
      c.beginPath();
      c.roundRect(-9.4, -4.4, 6.5, 8.8, 2);
      c.fill();
      c.strokeStyle = 'rgba(0,0,0,.5)';
      c.lineWidth = 0.5;
      c.stroke();
    }
    // Gun and arms.
    const kick = f.shotIn > 0.03 && f.reload <= 0 ? -1.2 : 0;
    const low = f.reload > 0 ? 0.55 : 0;
    const len = GUN_LENGTH[gun] ?? 0;
    c.save();
    c.translate(3 + kick, 2);
    c.rotate(low);
    c.fillStyle = '#191a18';
    c.fillRect(0, -0.9, len, 1.5);
    c.fillStyle = gun === 'kr5' ? '#6f6247' : ['vk308', 'breaker', 'harrow'].includes(gun) ? '#5a3f28' : gun === 'longbow' ? '#474d35' : '#2b2c2a';
    if (gun) c.fillRect(-1, -1.4, len * 0.55, 2.6);
    if (gun && f.gun?.mods?.sight) { c.fillStyle = '#0f100f'; c.fillRect(2, -1.9, f.gun.mods.sight === 'dot' ? 2 : 5, 1.6); }
    c.restore();
    c.strokeStyle = look.coat;
    c.lineCap = 'round';
    c.lineWidth = 2.7;
    c.beginPath();
    c.moveTo(0.5, 5.4); c.lineTo(5, 3.4);
    c.moveTo(0.5, -5.4); c.lineTo(Math.min(10, 3 + len * 0.45), low ? 4 : 1);
    c.stroke();
    c.fillStyle = '#22211d';
    c.beginPath();
    c.arc(5.4, 3, 1.3, 0, 7);
    c.arc(Math.min(10.4, 3.4 + len * 0.45), low ? 4.4 : 1.2, 1.3, 0, 7);
    c.fill();
    c.fillStyle = look.coat;
    c.beginPath();
    c.ellipse(-0.6, 0, 3.7, 7, 0, 0, 7);
    c.fill();
    c.strokeStyle = 'rgba(0,0,0,.45)';
    c.lineWidth = 0.5;
    c.stroke();
    if (look.vest) {
      c.fillStyle = look.vest;
      c.beginPath();
      c.ellipse(-0.4, 0, 3.2, 4.9, 0, 0, 7);
      c.fill();
    }
    c.fillStyle = look.head;
    c.beginPath();
    c.ellipse(0.7, 0, 3.4, 3.1, 0, 0, 7);
    c.fill();
    c.stroke();
    c.fillStyle = 'rgba(230,224,196,.14)';
    c.beginPath();
    c.ellipse(0.2, -0.9, 1.8, 1.2, 0, 0, 7);
    c.fill();
    if (f.flash > 0) {
      c.globalAlpha = 0.45;
      c.fillStyle = '#7d1c12';
      c.beginPath();
      c.ellipse(0, 0, 5, 7, 0, 0, 7);
      c.fill();
    }
    c.restore();
  }

  #flash({ x, y, angle, size, round }) {
    const { c } = this;
    c.save();
    c.globalCompositeOperation = 'lighter';
    c.translate(x, y);
    c.rotate(angle);
    const g = c.createRadialGradient(0, 0, 0, 0, 0, size * 2.6);
    g.addColorStop(0, 'rgba(255,214,140,.5)');
    g.addColorStop(1, 'rgba(255,150,60,0)');
    c.fillStyle = g;
    c.beginPath();
    c.arc(0, 0, size * 2.6, 0, 7);
    c.fill();
    if (!round) {
      c.fillStyle = 'rgba(255,232,180,.9)';
      c.beginPath();
      c.moveTo(0, -1.4); c.lineTo(size, 0); c.lineTo(0, 1.4); c.lineTo(size * 0.35, 3.4); c.lineTo(-1, 0); c.lineTo(size * 0.35, -3.4);
      c.fill();
    }
    c.restore();
  }

  /** Small brackets around containers and bodies nearby, dimmed once searched. */
  #marks(raid, visible) {
    const { c } = this;
    const { op } = raid;
    const bracket = (x, y, r, color) => {
      c.strokeStyle = color;
      c.lineWidth = 0.9;
      c.beginPath();
      for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
        c.moveTo(x + a * r, y + b * (r - 4));
        c.lineTo(x + a * r, y + b * r);
        c.lineTo(x + a * (r - 4), y + b * r);
      }
      c.stroke();
    };
    for (const o of raid.map.containers) {
      if (!visible(o, 20) || Math.hypot(o.x - op.x, o.y - op.y) > 170) continue;
      if (raid.near?.spot === o) bracket(o.x, o.y, 12, 'rgba(240,226,180,.95)');
      if (raid.opened.has(o)) {
        c.fillStyle = 'rgba(10,10,8,.55)';
        c.fillRect(o.x - 6, o.y - 5, 12, 10);
      } else bracket(o.x, o.y, 10.5, 'rgba(214,208,189,.4)');
    }
    for (const b of raid.bodies) if (!b.searched && visible(b, 20)) bracket(b.x, b.y, 13, 'rgba(214,208,189,.3)');
    for (const b of [...raid.bodies, ...raid.piles]) if (raid.near?.spot === b) bracket(b.x, b.y, 14, 'rgba(240,226,180,.95)');
  }

  /** Steel doors on the rooms nobody has opened yet, with a lamp to say so. */
  #doors(raid) {
    const { c } = this;
    for (const v of raid.map.vaults) {
      if (raid.unlocked.has(v)) continue;
      const x = v.door[0][0] * TILE;
      const y = v.door[0][1] * TILE;
      c.fillStyle = '#17191a';
      c.fillRect(x - 1, y + 3, TILE * 2 + 2, TILE + 2);
      c.fillStyle = '#5a5f5c';
      c.fillRect(x + 1, y + 5, TILE * 2 - 2, TILE - 3);
      c.fillStyle = '#8a7334';
      for (let i = 0; i < 4; i++) c.fillRect(x + 3 + i * 7.4, y + 14, 4, 3);
      c.fillStyle = '#c0a65c';
      c.fillRect(x + 21, y + 8, 5, 5);
      c.fillStyle = '#c2452c';
      c.fillRect(x + 4, y + 8, 3, 3);
    }
  }

  /** Night, fog and whatever the operator sees through, laid over everything. */
  #light(raid, view) {
    const { c } = this;
    const { op } = raid;
    const eyes = EYES[raid.kit.eyes?.id];
    const wash = (color, mode = 'source-over') => {
      c.globalCompositeOperation = mode;
      c.fillStyle = color;
      c.fillRect(view.x - 20, view.y - 20, view.w + 40, view.h + 40);
      c.globalCompositeOperation = 'source-over';
    };
    if (raid.night) wash(eyes?.seesThrough ? '#5f5f6c' : eyes?.bright ? '#5a6272' : eyes ? '#7f9a72' : '#66708a', 'multiply');
    if (raid.night && eyes?.bright) {
      const g = c.createRadialGradient(op.x, op.y, 4, op.x, op.y, op.view);
      g.addColorStop(0, 'rgba(255,226,160,.34)');
      g.addColorStop(1, 'rgba(255,214,140,0)');
      c.globalCompositeOperation = 'lighter';
      c.fillStyle = g;
      c.beginPath();
      c.moveTo(op.x, op.y);
      for (let i = 0; i <= 40; i++) {
        const a = op.angle - 0.6 + (1.2 * i) / 40;
        const d = this.#ray(op.x, op.y, a, op.view);
        c.lineTo(op.x + Math.cos(a) * d, op.y + Math.sin(a) * d);
      }
      c.fill();
      c.globalCompositeOperation = 'source-over';
    }
    if (raid.weather.view < 0.9 && !eyes?.seesThrough) wash(raid.night ? 'rgba(84,92,98,.2)' : 'rgba(150,154,146,.2)');
    if (!eyes?.seesThrough || (!raid.night && raid.weather.view > 0.9)) return;
    for (const e of raid.spotted) {
      const g = c.createRadialGradient(e.x, e.y, 1, e.x, e.y, 13);
      g.addColorStop(0, 'rgba(255,214,150,.75)');
      g.addColorStop(1, 'rgba(214,84,40,0)');
      c.fillStyle = g;
      c.beginPath();
      c.arc(e.x, e.y, 13, 0, 7);
      c.fill();
    }
  }

  #exits(raid) {
    const { c } = this;
    for (const e of raid.exits) {
      c.strokeStyle = 'rgba(143,165,107,.7)';
      c.lineWidth = 1.2;
      c.setLineDash([5, 4]);
      c.beginPath();
      c.arc(e.x, e.y, 24, raid.time * 0.4, raid.time * 0.4 + 6.28);
      c.stroke();
      c.setLineDash([]);
    }
  }

  /** Darkens whatever the operator can't see. Drawn small and stretched, which softens the edges for free. */
  #darkness(raid, view) {
    const { fogC: f, cam, c } = this;
    const { op } = raid;
    const w = this.fog.width;
    const h = this.fog.height;
    const s = cam.zoom * FOG;
    f.setTransform(1, 0, 0, 1, 0, 0);
    f.globalCompositeOperation = 'source-over';
    f.clearRect(0, 0, w, h);
    f.fillStyle = raid.night ? 'rgba(5,7,12,.62)' : raid.weather.view < 0.7 ? 'rgba(78,82,78,.72)' : 'rgba(9,11,11,.4)';
    f.fillRect(0, 0, w, h);
    f.setTransform(s, 0, 0, s, -view.x * s, -view.y * s);
    f.globalCompositeOperation = 'destination-out';
    const shape = (from, to, reach, steps) => {
      f.beginPath();
      f.moveTo(op.x, op.y);
      for (let i = 0; i <= steps; i++) {
        const a = from + ((to - from) * i) / steps;
        const d = this.#ray(op.x, op.y, a, reach);
        f.lineTo(op.x + Math.cos(a) * d, op.y + Math.sin(a) * d);
      }
      f.closePath();
    };
    const fill = (reach, strength) => {
      const g = f.createRadialGradient(op.x, op.y, 0, op.x, op.y, reach);
      g.addColorStop(0, `rgba(0,0,0,${strength})`);
      g.addColorStop(0.75, `rgba(0,0,0,${strength})`);
      g.addColorStop(1, 'rgba(0,0,0,0)');
      f.fillStyle = g;
      f.fill();
    };
    shape(0, 6.2832, Math.min(op.view, 190), 150);
    fill(Math.min(op.view, 190), 0.62);
    shape(op.angle - 1.05, op.angle + 1.05, op.view, 130);
    fill(op.view, 1);
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.imageSmoothingEnabled = true;
    c.drawImage(this.fog, 0, 0, this.canvas.width, this.canvas.height);
  }

  /** How far a line from here gets before something blocks the view, plus a little so the thing itself is lit. */
  #ray(x, y, a, reach) {
    const dx = Math.cos(a);
    const dy = Math.sin(a);
    for (let d = 10; d < reach; d += 7) if (this.map.blocksSight(Math.floor((x + dx * d) / TILE), Math.floor((y + dy * d) / TILE))) return Math.min(reach, d + 13);
    return reach;
  }

  #overlay(raid, view, k) {
    const { c, cam } = this;
    const { op } = raid;
    const W = this.canvas.width;
    const H = this.canvas.height;
    const dpr = this.dpr;
    const at = (x, y) => [(x - view.x) * k, (y - view.y) * k];
    const font = (px, weight = 600) => { c.font = `${weight} ${px * dpr}px "Barlow Condensed", sans-serif`; };
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    // Shots heard but not seen.
    for (const p of this.pings) {
      const [x, y] = at(p.x, p.y);
      const cx = Math.min(W - 26 * dpr, Math.max(26 * dpr, x));
      const cy = Math.min(H - 26 * dpr, Math.max(26 * dpr, y));
      c.strokeStyle = `rgba(181,86,45,${0.75 * (1 - p.t / 1.2)})`;
      c.lineWidth = 2 * dpr;
      for (const r of [0, 6]) {
        c.beginPath();
        c.arc(cx, cy, (5 + r + p.t * 14) * dpr, 0, 7);
        c.stroke();
      }
    }
    // Only friends and the people everyone knows by sight get a name.
    for (const e of raid.spotted) {
      if (!e.calm && !BOSSES[e.kind]) continue;
      const [x, y] = at(e.x, e.y);
      font(13);
      c.fillStyle = e.calm ? '#a8c47a' : '#e27a5c';
      c.shadowColor = '#000';
      c.shadowBlur = 4 * dpr;
      c.fillText(e.calm ? 'Friendly' : e.type.name, x, y - (12 * cam.zoom + 12) * dpr);
      c.shadowBlur = 0;
    }
    this.#pointers(raid, at, font);
    if (cam.zoom < 1.1) {
      const [x, y] = at(op.x, op.y);
      c.fillStyle = '#d6d0bd';
      c.beginPath();
      c.moveTo(x, y - 12 * dpr);
      c.lineTo(x - 5 * dpr, y - 20 * dpr);
      c.lineTo(x + 5 * dpr, y - 20 * dpr);
      c.fill();
    }
    // A ring for anything that takes time.
    const part = op.action ? 1 - op.actionFor / op.actionTotal : op.reload > 0 ? 1 - op.reload / op.reloadTotal : op.search > 0 ? op.search / op.searchTotal : Math.min(1, op.extract / EXTRACT_TIME);
    if (part > 0) {
      const [x, y] = at(op.x, op.y);
      const r = (13 * cam.zoom + 5) * dpr;
      c.lineWidth = 3 * dpr;
      c.strokeStyle = 'rgba(8,8,6,.6)';
      c.beginPath();
      c.arc(x, y, r, 0, 7);
      c.stroke();
      c.strokeStyle = op.action || op.extract > 0 ? '#8fa56b' : '#d6d0bd';
      c.beginPath();
      c.arc(x, y, r, -1.571, -1.571 + part * 6.283);
      c.stroke();
    }
    c.strokeStyle = 'rgba(190,200,200,.08)';
    c.lineWidth = dpr;
    c.beginPath();
    const rain = raid.time * 900;
    for (let i = 0; i < raid.weather.rain; i++) {
      const x = ((i * 137.5 * dpr + rain * -0.12 * dpr) % W + W) % W;
      const y = (i * 91.7 * dpr + rain * dpr * (0.8 + (i % 5) * 0.08)) % H;
      c.moveTo(x, y);
      c.lineTo(x - 2 * dpr, y + 15 * dpr);
    }
    c.stroke();
    const edge = c.createRadialGradient(W / 2, H / 2, Math.min(W, H) * 0.35, W / 2, H / 2, Math.hypot(W, H) * 0.56);
    const pain = Math.max(this.hurt, op.body.chest < 30 ? 0.35 + Math.sin(raid.time * 4) * 0.1 : 0);
    edge.addColorStop(0, 'rgba(0,0,0,0)');
    edge.addColorStop(1, `rgba(${Math.round(70 * pain)},${Math.round(6 * pain)},0,${0.24 + pain * 0.5})`);
    c.fillStyle = edge;
    c.fillRect(0, 0, W, H);
    for (const o of this.wounds) {
      c.strokeStyle = `rgba(200,62,38,${0.85 * (1 - o.t / 1.4)})`;
      c.lineWidth = 7 * dpr;
      const [x, y] = at(op.x, op.y);
      c.beginPath();
      c.arc(x, y, Math.min(W, H) * 0.2, o.angle - 0.28, o.angle + 0.28);
      c.stroke();
    }
    if (!this.busy) this.#crosshair(raid);
  }

  /** Marks for exits and waypoints, held at the edge of the screen while they're out of view. */
  #pointers(raid, at, font) {
    const { c, dpr } = this;
    const { op } = raid;
    const W = this.canvas.width;
    const H = this.canvas.height;
    const point = (o, name, color) => {
      const [x, y] = at(o.x, o.y);
      const edge = 70 * dpr;
      const dx = x - W / 2;
      const dy = y - H / 2;
      // Clear of the bars along the bottom.
      const over = Math.max(Math.abs(dx) / (W / 2 - edge), Math.abs(dy) / (H / 2 - (dy > 0 ? 165 * dpr : edge)));
      const out = over > 1;
      const px = out ? W / 2 + dx / over : x;
      const py = out ? H / 2 + dy / over : y - 30 * dpr;
      const metres = Math.round(Math.hypot(o.x - op.x, o.y - op.y) / TILE);
      c.globalAlpha = out ? 0.75 : 1;
      c.fillStyle = color;
      c.save();
      c.translate(px, py);
      c.rotate(out ? Math.atan2(dy, dx) : Math.PI / 2);
      c.beginPath();
      c.moveTo(9 * dpr, 0); c.lineTo(-5 * dpr, -6 * dpr); c.lineTo(-5 * dpr, 6 * dpr);
      c.fill();
      c.restore();
      font(13);
      c.shadowColor = '#000';
      c.shadowBlur = 4 * dpr;
      c.textAlign = px < W * 0.15 ? 'left' : px > W * 0.85 ? 'right' : 'center';
      c.fillText(`${name}  ${metres} m`, px, py - 17 * dpr);
      c.shadowBlur = 0;
      c.textAlign = 'center';
      c.globalAlpha = 1;
    };
    for (const e of raid.exits) point(e, e.name, '#9dbb70');
    for (const m of raid.markers) point(m, m.name ?? 'Marker', '#c79a48');
  }

  /** The gap in the middle is where shots can land at that distance. */
  #crosshair(raid) {
    const { c, dpr, cam } = this;
    const { op } = raid;
    const x = this.mouse.x * dpr;
    const y = this.mouse.y * dpr;
    const aim = this.toWorld(this.mouse);
    const gap = Math.max(4, raid.spread * Math.hypot(aim.x - op.x, aim.y - op.y) * cam.zoom) * dpr;
    const idle = op.bare || op.reload > 0 || op.swapFor > 0 || op.sprint;
    const lines = (color, width) => {
      c.strokeStyle = color;
      c.lineWidth = width * dpr;
      c.beginPath();
      for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        c.moveTo(x + a * gap, y + b * gap);
        c.lineTo(x + a * (gap + 8 * dpr), y + b * (gap + 8 * dpr));
      }
      c.stroke();
    };
    c.globalAlpha = idle ? 0.4 : 1;
    lines('rgba(0,0,0,.7)', 4);
    lines(op.mag === 0 ? '#e2704f' : '#ece5cf', 1.8);
    c.fillStyle = '#ece5cf';
    c.fillRect(x - dpr, y - dpr, 2 * dpr, 2 * dpr);
    c.globalAlpha = 1;
    if (!this.mark) return;
    c.strokeStyle = this.mark.kill ? '#e2553a' : this.mark.stopped ? '#9aa3a5' : '#ffffff';
    c.lineWidth = (this.mark.kill ? 3 : 2) * dpr;
    c.beginPath();
    for (const [a, b] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
      c.moveTo(x + a * 6 * dpr, y + b * 6 * dpr);
      c.lineTo(x + a * 13 * dpr, y + b * 13 * dpr);
    }
    c.stroke();
  }
}
