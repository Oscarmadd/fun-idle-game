import { ITEMS } from './items.js';

/**
 * Pictures of every item, drawn in code. One inventory square is 32 units, and
 * each drawing fills the item's full size.
 */
const STEEL = '#3b3d3c';
const DARK = '#232524';
const WOOD = '#6b4a2f';
const TAN = '#8b7a57';
const OLIVE = '#565c3f';

function shade(hex, by) {
  const n = parseInt(hex.slice(1), 16);
  const f = (v) => Math.max(0, Math.min(255, Math.round(v * by)));
  return `rgb(${f(n >> 16)},${f((n >> 8) & 255)},${f(n & 255)})`;
}

/** A pen that shades each shape, lit from above, so flat shapes read as solid. */
function pen(c) {
  const finish = (color, top, height) => {
    const g = c.createLinearGradient(0, top, 0, top + height);
    g.addColorStop(0, shade(color, 1.35));
    g.addColorStop(0.35, color);
    g.addColorStop(1, shade(color, 0.6));
    c.fillStyle = g;
    c.fill();
    c.strokeStyle = 'rgba(8,9,8,.75)';
    c.lineWidth = 0.8;
    c.stroke();
  };
  return {
    box(x, y, w, h, color, r = 1) {
      c.beginPath();
      c.roundRect(x, y, w, h, r);
      finish(color, y, h);
    },
    poly(color, ...points) {
      c.beginPath();
      for (let i = 0; i < points.length; i += 2) c.lineTo(points[i], points[i + 1]);
      c.closePath();
      const ys = points.filter((_, i) => i % 2);
      finish(color, Math.min(...ys), Math.max(...ys) - Math.min(...ys));
    },
    disc(x, y, r, color, ry = r) {
      c.beginPath();
      c.ellipse(x, y, r, ry, 0, 0, 7);
      finish(color, y - ry, ry * 2);
    },
    line(color, width, ...points) {
      c.beginPath();
      for (let i = 0; i < points.length; i += 2) c.lineTo(points[i], points[i + 1]);
      c.strokeStyle = color;
      c.lineWidth = width;
      c.lineCap = 'round';
      c.lineJoin = 'round';
      c.stroke();
    },
    curve(color, width, x0, y0, ax, ay, bx, by, x1, y1) {
      c.beginPath();
      c.moveTo(x0, y0);
      c.bezierCurveTo(ax, ay, bx, by, x1, y1);
      c.strokeStyle = color;
      c.lineWidth = width;
      c.lineCap = 'round';
      c.stroke();
    },
    text(words, x, y, size, color, angle = 0) {
      c.save();
      c.translate(x, y);
      c.rotate(angle);
      c.font = `700 ${size}px "Barlow Condensed", sans-serif`;
      c.fillStyle = color;
      c.textAlign = 'center';
      c.textBaseline = 'middle';
      c.fillText(words, 0, 0);
      c.restore();
    },
    /** Rust, scuffs and dirt. */
    wear(w, h, amount, seed = 7) {
      c.save();
      c.globalCompositeOperation = 'source-atop';
      let s = seed;
      const next = () => (s = (s * 16807) % 2147483647) / 2147483647;
      for (let i = 0; i < amount; i++) {
        c.fillStyle = next() > 0.45 ? `rgba(10,9,7,${0.1 + next() * 0.25})` : `rgba(${150 + next() * 50},${100 + next() * 50},70,${0.08 + next() * 0.16})`;
        c.beginPath();
        c.ellipse(next() * w, next() * h, 0.4 + next() * 2.6, 0.3 + next() * 1.1, next() * 3, 0, 7);
        c.fill();
      }
      c.restore();
    },
  };
}

// ---- Guns. Each draws itself and says where attachments go. --------------------

const GUN_ART = {
  pm9(p) {
    p.poly(DARK, 34, 14, 45, 14, 42, 28, 32, 28);
    p.box(20, 8, 28, 6.5, STEEL, 1);
    p.box(18, 10, 3, 3, DARK);
    p.box(24, 14, 14, 2.4, DARK);
    p.line(DARK, 1.2, 30, 16, 29, 20, 34, 20.5);
    for (let i = 0; i < 4; i++) p.line('#151615', 0.8, 42 + i * 1.5, 9, 42 + i * 1.5, 13.5);
    return { muzzle: [18, 11.5], sight: [38, 8], mag: [33, 27, 8, 3] };
  },
  breaker(p) {
    p.poly(WOOD, 92, 13, 122, 17, 123, 25, 104, 22, 93, 20);
    p.box(12, 11, 60, 3.6, STEEL);
    p.box(16, 15.5, 50, 3, DARK);
    p.box(34, 14.5, 20, 6, WOOD, 2);
    p.box(66, 10.5, 28, 9.5, STEEL, 2);
    p.poly(WOOD, 88, 18, 97, 18, 102, 28, 95, 28);
    p.line(DARK, 1.3, 78, 20, 79, 25, 88, 24);
    p.box(72, 13, 10, 3, '#191a19');
    return { muzzle: [12, 13], sight: [80, 10.5], mag: [70, 20, 8, 4] };
  },
  kestrel(p) {
    p.box(14, 23, 20, 3.6, DARK);
    p.box(30, 19, 40, 11, STEEL, 2);
    p.line(STEEL, 2.6, 70, 22, 90, 22, 90, 38);
    p.poly(DARK, 60, 30, 69, 30, 72, 45, 64, 45);
    p.poly('#2c2e2d', 41, 30, 49, 30, 47, 52, 39, 51);
    p.box(31, 28, 9, 5, DARK, 2);
    p.line(DARK, 1.3, 52, 30, 53, 35, 61, 35);
    p.box(48, 21, 12, 3, '#161716');
    return { muzzle: [14, 25], sight: [54, 19], mag: [38, 44, 9, 8] };
  },
  kr5(p) {
    p.box(12, 24, 30, 3, DARK);
    p.box(22, 21, 4, 4, DARK);
    p.box(36, 21, 28, 9, TAN, 2);
    for (let i = 0; i < 4; i++) p.box(39 + i * 6, 23.5, 4, 1.8, '#4b412d');
    p.box(62, 19.5, 30, 11, STEEL, 2);
    p.poly(TAN, 92, 21, 118, 20, 120, 34, 112, 34, 100, 27, 92, 27);
    p.poly(DARK, 84, 30, 92, 30, 96, 46, 88, 46);
    p.poly('#2e302e', 66, 30, 76, 30, 71, 53, 61, 50);
    p.line(DARK, 1.3, 77, 30, 78, 36, 86, 35);
    p.box(70, 22, 13, 3, '#171817');
    return { muzzle: [12, 25.5], sight: [76, 19.5], mag: [59, 45, 10, 8] };
  },
  harrow(p) {
    p.box(8, 12, 74, 2.8, DARK);
    p.poly(WOOD, 52, 14, 100, 13, 114, 16, 152, 15, 155, 27, 142, 28, 118, 21, 106, 27, 100, 26, 101, 20, 52, 18.5);
    p.box(80, 10, 28, 5.5, STEEL, 2);
    p.box(24, 10, 3, 3, DARK);
    p.box(88, 18, 11, 5, DARK, 1);
    p.line('#452e1b', 1, 56, 16.5, 78, 16);
    return { muzzle: [8, 13.4], sight: [92, 10], mag: [88, 19, 10, 5] };
  },
  mauler(p) {
    p.box(8, 23, 44, 4, DARK);
    p.box(34, 19, 40, 5, '#3d403d', 1);
    for (let i = 0; i < 5; i++) p.box(37 + i * 7, 20.4, 4, 2, '#151615');
    p.line(DARK, 1.8, 22, 27, 14, 46);
    p.line(DARK, 1.8, 24, 27, 32, 46);
    p.box(72, 18, 42, 13, STEEL, 2);
    p.disc(88, 40, 12, '#33362f');
    p.disc(88, 40, 4, '#565a4e');
    p.poly(DARK, 104, 31, 112, 31, 117, 47, 109, 47);
    p.poly(DARK, 114, 20, 148, 20, 152, 38, 140, 38, 126, 29, 114, 28);
    p.box(80, 21, 16, 3, '#171817');
    return { muzzle: [8, 25], sight: [92, 18], mag: [80, 47, 14, 5] };
  },
  wisp(p) {
    p.box(6, 21, 46, 7.5, '#2a2c2c', 2);
    for (let i = 0; i < 4; i++) p.line('#3c3f3e', 0.8, 14 + i * 8, 21.6, 14 + i * 8, 28);
    p.box(48, 20, 40, 11, STEEL, 2);
    p.line(STEEL, 2.6, 88, 23, 114, 23, 114, 38);
    p.box(92, 21, 12, 5, DARK, 1);
    p.poly(DARK, 78, 31, 87, 31, 91, 47, 83, 47);
    p.poly('#2f312f', 60, 31, 70, 31, 66, 53, 57, 51);
    p.line(DARK, 1.3, 71, 31, 72, 37, 80, 36);
    p.box(66, 23, 13, 3, '#171817');
    return { muzzle: [6, 24.7], sight: [72, 20], mag: [55, 45, 10, 8] };
  },
  vk308(p) {
    p.box(10, 24, 44, 3.4, DARK);
    p.box(26, 21, 4, 4, DARK);
    p.box(46, 20.5, 38, 10, WOOD, 2);
    p.line('#452e1b', 1.2, 50, 25, 80, 25);
    p.box(82, 19, 32, 12, STEEL, 2);
    p.poly(WOOD, 114, 21, 150, 21, 152, 38, 142, 38, 124, 30, 114, 29);
    p.poly(WOOD, 104, 31, 113, 31, 118, 48, 110, 48);
    p.poly('#2b2d2b', 87, 31, 99, 31, 97, 48, 86, 47);
    p.line(DARK, 1.3, 99, 31, 100, 37, 107, 36);
    p.box(90, 22, 14, 3.4, '#171817');
    return { muzzle: [10, 25.7], sight: [96, 19], mag: [85, 41, 12, 8] };
  },
  longbow(p) {
    p.box(6, 12, 78, 3, DARK);
    p.poly(OLIVE, 62, 14.5, 104, 14.5, 116, 15, 152, 13, 155, 26, 140, 27, 122, 21, 112, 28, 105, 27, 107, 21, 62, 19);
    p.box(82, 9.5, 26, 6, STEEL, 2);
    p.line(STEEL, 1.8, 102, 13, 107, 17);
    p.disc(108, 18, 1.8, DARK);
    p.poly(DARK, 86, 20, 96, 20, 95, 25, 86, 25);
    p.line(DARK, 1.5, 58, 17, 50, 28);
    p.line(DARK, 1.5, 60, 17, 66, 28);
    return { muzzle: [6, 13.5], sight: [94, 9.5], mag: [85, 21, 11, 5] };
  },
};

const MOD_ART = {
  dot(p, x, y) {
    p.box(x - 5, y - 2.4, 11, 2.4, DARK);
    p.box(x - 4, y - 8, 9, 6, STEEL, 2);
    p.disc(x - 2.2, y - 5, 1.6, '#8d2f22');
  },
  scope4(p, x, y) {
    p.box(x - 7, y - 3, 3, 3, DARK);
    p.box(x + 5, y - 3, 3, 3, DARK);
    p.box(x - 13, y - 8, 26, 5, STEEL, 2);
    p.box(x - 16, y - 9, 7, 7, DARK, 2);
    p.box(x - 1, y - 10, 4, 3, DARK);
  },
  scope8(p, x, y) {
    p.box(x - 10, y - 3, 3, 3, DARK);
    p.box(x + 7, y - 3, 3, 3, DARK);
    p.box(x - 18, y - 7.5, 38, 4.6, STEEL, 2);
    p.box(x - 25, y - 9.2, 12, 8, DARK, 2);
    p.box(x + 14, y - 8.6, 9, 6.6, DARK, 2);
    p.box(x - 2, y - 10.4, 5, 3.6, DARK);
  },
  brake(p, x, y) {
    p.box(x - 7, y - 2.7, 9, 5.4, STEEL);
    p.line('#111', 1, x - 5, y - 1.5, x - 5, y + 1.5);
    p.line('#111', 1, x - 2.5, y - 1.5, x - 2.5, y + 1.5);
  },
  suppressor(p, x, y) {
    const out = Math.min(8, x);
    p.box(x - out, y - 3.4, out + 24, 6.8, '#2a2b2a', 2);
    p.line('#3d3f3e', 0.8, x - out + 4, y - 3, x - out + 4, y + 3);
  },
};

export function drawGun(c, item) {
  const p = pen(c);
  const at = GUN_ART[item.id](p);
  const mods = item.mods ?? {};
  if (mods.magazine) {
    const [x, y, w, h] = at.mag;
    if (mods.magazine === 'bigmag') p.box(x - 1, y + h * 0.5, w, h * 0.9, '#30322f', 1);
    else p.box(x - 1, y + h * 0.2, w + 2, 3, '#77716a', 0.5);
  }
  if (mods.muzzle) MOD_ART[mods.muzzle](p, ...at.muzzle);
  if (mods.sight) MOD_ART[mods.sight](p, ...at.sight);
}

// ---- Everything else --------------------------------------------------------------

const vest = (p, color, plates) => (w, h) => {
  p.poly(color, w * 0.2, h * 0.08, w * 0.36, h * 0.08, w * 0.42, h * 0.24, w * 0.58, h * 0.24, w * 0.64, h * 0.08, w * 0.8, h * 0.08, w * 0.84, h * 0.4, w * 0.93, h * 0.5, w * 0.92, h * 0.9, w * 0.08, h * 0.9, w * 0.07, h * 0.5, w * 0.16, h * 0.4);
  if (plates) p.box(w * 0.24, h * 0.32, w * 0.52, h * 0.32, shade6(color, 0.8), 2);
  for (let i = 0; i < 3; i++) p.box(w * (0.15 + i * 0.25), h * 0.68, w * 0.2, h * 0.18, shade6(color, 1.12), 1.5);
  p.line('rgba(0,0,0,.45)', 1, w * 0.12, h * 0.62, w * 0.88, h * 0.62);
};
/** Like shade(), but gives back a hex colour so it can be shaded again. */
const shade6 = (hex, by) => `#${[1, 3, 5].map((i) => Math.max(0, Math.min(255, Math.round(parseInt(hex.slice(i, i + 2), 16) * by))).toString(16).padStart(2, '0')).join('')}`;
const helmet = (p, color, rail) => (w, h) => {
  p.poly(color, w * 0.1, h * 0.62, w * 0.12, h * 0.4, w * 0.24, h * 0.22, w * 0.46, h * 0.14, w * 0.7, h * 0.2, w * 0.85, h * 0.36, w * 0.9, h * 0.6, w * 0.78, h * 0.72, w * 0.72, h * 0.58, w * 0.3, h * 0.58);
  if (rail) {
    p.box(w * 0.34, h * 0.4, w * 0.36, h * 0.07, DARK);
    p.box(w * 0.08, h * 0.36, w * 0.1, h * 0.16, DARK);
  }
  p.curve('#1b1c1a', 2, w * 0.76, h * 0.68, w * 0.72, h * 0.9, w * 0.45, h * 0.94, w * 0.33, h * 0.6);
};
const bag = (p, color, pockets) => (w, h) => {
  p.curve('#1d1e19', 3, w * 0.35, h * 0.12, w * 0.35, 0, w * 0.65, 0, w * 0.65, h * 0.12);
  p.box(w * 0.14, h * 0.1, w * 0.72, h * 0.8, color, w * 0.1);
  p.box(w * 0.14, h * 0.1, w * 0.72, h * 0.26, shade6(color, 1.15), w * 0.1);
  p.box(w * 0.22, h * 0.52, w * 0.56, h * 0.32, shade6(color, 0.88), 3);
  if (pockets) {
    p.box(w * 0.04, h * 0.44, w * 0.13, h * 0.36, shade6(color, 0.95), 3);
    p.box(w * 0.83, h * 0.44, w * 0.13, h * 0.36, shade6(color, 0.95), 3);
  }
  for (const x of [0.32, 0.64]) p.box(w * x, h * 0.3, w * 0.05, h * 0.18, '#23241d');
};

const ART = {
  dot: (p) => { p.box(6, 21, 20, 4, DARK); p.box(8, 9, 16, 13, STEEL, 3); p.disc(13, 15, 3.4, '#6d2018'); },
  scope4: (p) => { p.box(12, 12, 40, 9, STEEL, 3); p.box(6, 9, 13, 15, DARK, 3); p.box(46, 10, 11, 13, DARK, 3); p.box(28, 7, 8, 6, DARK); p.box(21, 21, 5, 4, DARK); p.box(39, 21, 5, 4, DARK); },
  scope8: (p) => { p.box(9, 13, 46, 7, STEEL, 3); p.box(3, 9, 16, 15, DARK, 3); p.box(47, 10, 13, 13, DARK, 3); p.box(27, 6, 9, 8, DARK); p.box(22, 20, 4, 5, DARK); p.box(41, 20, 4, 5, DARK); p.box(4, 11, 2, 11, '#4a6570'); },
  brake: (p) => { p.box(5, 11, 22, 10, STEEL, 2); for (const x of [9, 14, 19]) p.box(x, 13, 2.5, 6, '#121312'); },
  suppressor: (p) => { p.box(5, 10, 52, 12, '#2b2c2b', 3); p.box(55, 13, 5, 6, STEEL); for (const x of [12, 18, 24]) p.line('#434543', 1, x, 11, x, 21); },
  bigmag: (p) => { p.poly('#30322f', 11, 5, 22, 5, 24, 30, 20, 58, 7, 56, 11, 30); p.line('#50534e', 1, 14, 12, 13, 48); p.box(12, 3, 9, 4, '#a08146'); },
  fastmag: (p) => { p.poly('#30322f', 6, 5, 14, 5, 14, 28, 5, 28); p.poly('#30322f', 17, 5, 25, 5, 27, 28, 18, 28); p.box(4, 13, 24, 7, '#8a857b'); },
  vest2: (p, w, h) => vest(p, '#3f4447', false)(w, h),
  plate3: (p, w, h) => vest(p, '#5a5f42', true)(w, h),
  heavy4: (p, w, h) => { vest(p, '#6f6248', true)(w, h); p.box(w * 0.02, h * 0.16, w * 0.16, h * 0.24, '#6f6248', 4); p.box(w * 0.82, h * 0.16, w * 0.16, h * 0.24, '#6f6248', 4); },
  fort5: (p, w, h) => { vest(p, '#43493f', true)(w, h); p.box(w * 0.01, h * 0.14, w * 0.18, h * 0.3, '#383d35', 4); p.box(w * 0.81, h * 0.14, w * 0.18, h * 0.3, '#383d35', 4); p.box(w * 0.3, h * 0.3, w * 0.4, h * 0.22, '#565d50', 3); p.box(w * 0.34, h * 0.84, w * 0.32, h * 0.13, '#383d35', 3); },
  cap2: (p, w, h) => helmet(p, '#4a4e50', false)(w, h),
  helm3: (p, w, h) => helmet(p, '#5b6044', true)(w, h),
  helm4: (p, w, h) => { helmet(p, '#454b41', true)(w, h); p.box(w * 0.2, h * 0.52, w * 0.6, h * 0.16, '#23272a', 3); p.line('#6f7a7d', 1.4, w * 0.25, h * 0.56, w * 0.62, h * 0.56); },
  sling: (p, w, h) => bag(p, '#4d4a40', false)(w, h),
  field: (p, w, h) => bag(p, '#565c3f', true)(w, h),
  hauler: (p, w, h) => { bag(p, '#6d6147', true)(w, h); p.box(w * 0.2, h * 0.9, w * 0.6, h * 0.08, '#4a4a3a', 4); },
  trek: (p, w, h) => { bag(p, '#4e5a55', true)(w, h); p.box(w * 0.14, h * 0.02, w * 0.72, h * 0.11, '#7a4a30', 7); p.line('#2b2d28', 2, w * 0.3, h * 0.02, w * 0.3, h * 0.13); p.line('#2b2d28', 2, w * 0.7, h * 0.02, w * 0.7, h * 0.13); p.box(w * 0.04, h * 0.5, w * 0.12, h * 0.3, '#3f4944', 4); p.box(w * 0.84, h * 0.5, w * 0.12, h * 0.3, '#3f4944', 4); },
  bolts: (p) => { p.box(4, 12, 24, 16, '#6b5538', 1); p.text('M8', 16, 21, 8, '#1d1710'); for (const [x, y] of [[9, 9], [16, 7], [22, 10]]) { p.disc(x, y, 3.4, '#8a8579'); p.line('#8a8579', 2, x, y, x + 2, y + 5); } },
  planks: (p) => { for (let i = 0; i < 4; i++) p.box(4 + (i % 2) * 3, 5 + i * 5.6, 54, 5, i % 2 ? '#7a5b39' : '#8a6a45'); p.box(16, 4, 3, 25, '#2c2c28'); p.box(44, 4, 3, 25, '#2c2c28'); },
  tape: (p) => { p.disc(16, 17, 11, '#807c74', 11); p.disc(16, 17, 5, '#2a2621'); p.box(25, 17, 5, 8, '#807c74'); },
  hose: (p) => { for (const r of [11, 7.6, 4.2]) p.curve('#31352f', 3, 16 - r, 17, 16 - r, 17 - r * 1.35, 16 + r, 17 - r * 1.35, 16 + r, 17); for (const r of [11, 7.6, 4.2]) p.curve('#262924', 3, 16 - r, 17, 16 - r, 17 + r * 1.35, 16 + r, 17 + r * 1.35, 16 + r, 17); p.box(24, 20, 5, 8, '#94743c'); },
  wires: (p) => { p.curve('#b06a35', 2, 5, 24, 5, 4, 26, 4, 25, 18); p.curve('#8f4f28', 2, 7, 26, 9, 8, 28, 10, 22, 22); p.curve('#c17c43', 2, 4, 18, 14, 34, 30, 26, 26, 12); p.curve('#4b2420', 2, 9, 10, 20, 2, 28, 18, 16, 26); },
  lamp: (p) => { p.box(8, 6, 16, 14, '#b08a2e', 3); p.box(11, 9, 10, 8, '#d9cf9f', 1); p.line('#232321', 2, 12, 20, 8, 29); p.line('#232321', 2, 20, 20, 24, 29); p.line('#232321', 2, 7, 29, 25, 29); },
  battery: (p) => { p.box(6, 9, 52, 20, '#26282a', 2); p.box(6, 9, 52, 6, '#3f4346', 2); p.box(12, 4, 7, 6, '#8d8a80'); p.box(44, 4, 7, 6, '#8d8a80'); p.box(16, 18, 32, 7, '#8b2f22'); p.text('12V', 32, 21.8, 7, '#e3d9c4'); },
  fuel: (p) => { p.box(5, 12, 22, 46, '#6a2e22', 3); p.box(8, 5, 12, 4, '#4b2018'); p.box(19, 4, 7, 9, '#4b2018'); p.line('#411b14', 1.8, 8, 20, 24, 50); p.line('#411b14', 1.8, 24, 20, 8, 50); },
  toolkit: (p) => { p.box(5, 12, 54, 17, '#743325', 2); p.box(5, 12, 54, 5, '#8c4231', 2); p.curve('#1e1f1d', 2.6, 24, 12, 24, 3, 40, 3, 40, 12); p.box(14, 15, 5, 5, '#98948a'); p.box(45, 15, 5, 5, '#98948a'); },
  circuit: (p) => { p.box(4, 6, 24, 20, '#2f5140', 1); p.box(9, 10, 8, 7, '#17191a'); p.box(20, 10, 5, 4, '#17191a'); for (let i = 0; i < 5; i++) p.box(7 + i * 4, 22, 2, 4, '#ad8b3f'); p.line('#5f8a70', 0.8, 17, 13, 20, 13); p.line('#5f8a70', 0.8, 12, 17, 12, 21); },
  saline: (p) => { p.box(9, 5, 14, 20, '#a9bcc0', 3); p.box(11, 14, 10, 8, '#7d9aa3', 2); p.box(12, 8, 8, 4, '#d9d5c8'); p.line('#c4cccb', 1.4, 16, 25, 16, 30); },
  bandage: (p) => { p.box(5, 17, 22, 12, '#b9b09a', 2); p.disc(11, 12, 6.4, '#d8d1bf'); p.disc(11, 12, 2.4, '#8d8672'); p.disc(21, 12, 6.4, '#d8d1bf'); p.disc(21, 12, 2.4, '#8d8672'); p.box(5, 20, 22, 4, '#8b2f22'); },
  medkit: (p) => { p.curve('#2c2f28', 2, 11, 9, 11, 3, 21, 3, 21, 9); p.box(4, 8, 24, 20, '#7a2f24', 3); p.line('#4a1c16', 1.2, 4, 14, 28, 14); p.box(13.6, 15, 4.8, 11, '#ddd6c2'); p.box(10.5, 18.1, 11, 4.8, '#ddd6c2'); },
  grenade: (p) => { for (const x of [10, 22]) { p.box(x - 2.5, 5, 5, 7, '#7d7b70', 1); p.line('#a19c8e', 1.4, x + 2, 6, x + 5, 9, x + 5, 15); p.disc(x, 19, 5.6, '#4f5838', 8.6); p.line('#2f3522', 1, x - 5, 17, x + 5, 17); p.line('#2f3522', 1, x - 5, 22, x + 5, 22); p.box(x - 4, 12.6, 8, 1.8, '#a79444'); } },
  pills: (p) => { p.box(9, 11, 14, 18, '#a55f28', 2); p.box(8, 5, 16, 6, '#d5cfbf', 1); p.box(9, 16, 14, 8, '#d5cfbf'); p.line('#7a2a20', 1.4, 12, 20, 20, 20); },
  surgery: (p) => { p.box(5, 7, 54, 20, '#4c5a4c', 2); for (const [x, l] of [[14, 13], [21, 15], [28, 12], [35, 15]]) p.line('#b9bdb8', 2, x, 10, x, 10 + l * 0.9); p.box(43, 11, 12, 12, '#c9c3b3', 1); p.line('#8b2f22', 2.6, 49, 13.5, 49, 20.5); p.line('#8b2f22', 2.6, 45.5, 17, 52.5, 17); },
  smokes: (p) => { p.box(5, 9, 22, 18, '#c8bfa8', 1); p.box(5, 9, 22, 7, '#7e2b21', 1); p.text('NORD', 16, 21, 6.5, '#2b2721'); },
  lighter: (p) => { p.box(10, 13, 12, 16, '#a39a86', 1.5); p.box(10, 5, 12, 8, '#8c8370', 1.5); p.text('M.', 16, 21, 6, '#4c463a'); },
  watch: (p) => { p.box(12, 2, 8, 28, '#43301f', 1); p.disc(16, 16, 8.6, '#a79d86'); p.disc(16, 16, 6.4, '#ddd6c2'); p.line('#1e1c18', 1, 16, 16, 16, 11.6); p.line('#1e1c18', 1, 16, 16, 19.4, 17); },
  drive: (p) => { p.box(6, 8, 20, 16, '#2b2e31', 1); p.box(9, 11, 14, 6, '#8e2f24'); p.text('X-7', 16, 14.2, 5, '#ddd6c2'); p.box(12, 24, 8, 3, '#a18a4b'); },
  gold: (p) => { for (let i = 0; i < 11; i++) { const a = (i / 11) * 5.4 + 2.2; p.disc(16 + Math.cos(a) * 9, 15 + Math.sin(a) * 9, 2.5, '#c1902f'); } p.box(13, 22, 6, 7, '#d2a240', 1); },
  dossier: (p) => { p.box(5, 7, 22, 50, '#94784d', 1); p.box(8, 12, 16, 9, '#c9bea2'); p.text('SECRET', 16, 36, 7.5, '#7e2119', -0.5); p.line('#5f4b2c', 1.4, 5, 47, 27, 47); p.disc(16, 47, 3, '#7e2119'); },
  paint: (p) => { p.curve('#8a8579', 1.2, 7, 12, 8, 1, 24, 1, 25, 12); p.box(6, 11, 20, 18, '#8a8579', 2); p.box(6, 15, 20, 9, '#4f5a38'); p.disc(16, 11, 10, '#566140', 2.6); },
  cement: (p) => { p.box(6, 10, 52, 46, '#8f887a', 6); p.box(6, 24, 52, 17, '#6b4a34'); p.text('CEMENT', 32, 33, 13, '#ddd3bd'); p.line('#5c574c', 1.4, 10, 15, 54, 15); },
  pipe: (p) => { p.box(4, 11, 56, 9, '#6d6f6c', 2); p.box(3, 9, 9, 13, '#7d5038', 2); p.box(52, 9, 9, 13, '#7d5038', 2); },
  cloth: (p) => { p.box(7, 9, 50, 16, '#6c6747', 7); p.disc(11, 17, 4.4, '#8b855f', 7.6); p.disc(11, 17, 2, '#4a4631', 3.6); p.box(30, 8, 3, 18, '#33301f'); },
  fan: (p) => { p.box(4, 5, 24, 24, '#2a2c2c', 3); p.disc(16, 17, 10, '#17191a'); for (let i = 0; i < 6; i++) { const a = i * 1.047; p.poly('#5d605e', 16, 17, 16 + Math.cos(a) * 9, 17 + Math.sin(a) * 9, 16 + Math.cos(a + 0.6) * 9, 17 + Math.sin(a + 0.6) * 9); } p.disc(16, 17, 3, '#8a8579'); },
  fuse: (p) => { p.box(5, 4, 22, 25, '#5f625c', 2); p.box(8, 8, 16, 15, '#24272a', 1); for (let i = 0; i < 3; i++) p.box(9.5 + i * 5, 10, 3, 11, i === 1 ? '#a5402a' : '#c7bfa6', 1); },
  gauge: (p) => { p.box(13, 24, 6, 6, '#94743c'); p.disc(16, 15, 11, '#94743c'); p.disc(16, 15, 8.6, '#d9d2be'); p.line('#8b2f22', 1.6, 16, 15, 21, 10); for (let i = 0; i < 6; i++) p.line('#24221d', 0.9, 16 + Math.cos(2.4 + i * 0.94) * 7, 15 + Math.sin(2.4 + i * 0.94) * 7, 16 + Math.cos(2.4 + i * 0.94) * 8.2, 15 + Math.sin(2.4 + i * 0.94) * 8.2); },
  motor: (p) => { p.box(52, 14, 9, 4, '#9a978c'); p.box(10, 5, 42, 22, '#4d5a5c', 5); for (let i = 0; i < 6; i++) p.line('#2c3536', 1.6, 17 + i * 5.4, 7, 17 + i * 5.4, 25); p.box(5, 7, 8, 18, '#363f41', 3); p.box(16, 26, 30, 4, '#2c3131'); },
  filter: (p) => { p.box(7, 7, 18, 20, '#b4ae9b', 3); for (let i = 0; i < 5; i++) p.line('#7c7868', 1.2, 10 + i * 3, 10, 10 + i * 3, 24); p.box(6, 4, 20, 5, '#41504b', 1); p.box(6, 25, 20, 5, '#41504b', 1); },
  psu: (p) => { p.box(4, 5, 46, 22, '#2d3033', 1); p.disc(18, 16, 8.6, '#17191a'); for (const r of [3, 6]) p.disc(18, 16, r, '#44484a'); p.box(32, 9, 14, 9, '#a79444'); p.line('#1f2021', 2, 50, 12, 60, 9); p.line('#8b2f22', 2, 50, 16, 61, 16); p.line('#a79444', 2, 50, 20, 60, 24); },
  gpu: (p) => { p.box(3, 7, 56, 18, '#282b2e', 2); for (const x of [17, 43]) { p.disc(x, 16, 7.6, '#141617'); p.disc(x, 16, 2.4, '#8a8579'); for (let i = 0; i < 6; i++) p.line('#55595b', 1.6, x, 16, x + Math.cos(i * 1.047) * 6.4, 16 + Math.sin(i * 1.047) * 6.4); } p.box(12, 25, 30, 3.4, '#ad8b3f'); p.box(3, 7, 56, 2, '#8b2f22'); },
  parts: (p) => { p.box(5, 19, 20, 5, '#6d6f6c', 1); p.box(8, 24, 9, 4, '#4a4c4a'); for (let i = 0; i < 6; i++) p.line('#a19c8e', 1.4, 7 + i * 3, 13, 9 + i * 3, 7); p.disc(25, 9, 4, '#8a8579'); p.disc(25, 9, 1.8, '#2b2c2a'); },
  powder: (p) => { p.box(7, 8, 18, 21, '#5d3b27', 3); p.box(10, 4, 12, 5, '#2e2a24', 1); p.box(9, 14, 14, 9, '#c9bea2'); p.poly('#a5402a', 16, 15, 20, 22, 12, 22); },
  usb: (p) => { p.box(11, 3, 10, 9, '#a5a59c'); p.box(9, 11, 14, 18, '#26323a', 2); p.box(13, 5, 2, 3, '#2a2b29'); p.box(17, 5, 2, 3, '#2a2b29'); p.box(12, 16, 8, 3, '#8fa56b'); },
  stew: (p) => { p.box(7, 6, 18, 22, '#8d8b81', 2); p.box(7, 11, 18, 12, '#7a4d2a'); p.disc(16, 7, 9, '#aaa79b', 2.4); p.text('STEW', 16, 17.4, 6.4, '#dccfae'); },
  sugar: (p) => { p.box(6, 7, 20, 22, '#c8c2b2', 3); p.poly('#aaa392', 8, 7, 24, 7, 20, 3, 12, 3); p.box(9, 14, 14, 8, '#4f6672'); p.text('SUGAR', 16, 18.4, 5.4, '#e8e2d2'); },
  coffee: (p) => { p.box(7, 7, 18, 22, '#3b2a1f', 2); p.box(6, 4, 20, 5, '#8a8579', 1); p.disc(16, 18, 5.4, '#a87843'); p.line('#3b2a1f', 1.3, 16, 13.5, 16, 22.5); },
  water: (p) => { p.box(8, 14, 16, 45, '#62808a', 5); p.box(12, 6, 8, 9, '#7c98a0', 1); p.box(11, 3, 10, 5, '#3a5f7c', 1); p.box(8, 28, 16, 14, '#c9c6b6'); p.poly('#4b7486', 16, 30, 20, 37, 16, 40, 12, 37); },
  ration: (p) => { p.box(4, 11, 24, 16, '#5c6147', 3); p.box(6, 13, 20, 12, '#8a5a34', 2); p.box(16, 13, 10, 6, '#b49b56', 1); for (const x of [10, 16, 22]) p.curve('rgba(214,208,189,.55)', 1.3, x, 10, x - 3, 7, x + 3, 5, x, 2); },
  moonshine: (p) => { p.box(7, 20, 18, 39, '#8fa09a', 5); p.box(9, 30, 14, 27, '#c3cfc6', 4); p.box(12, 8, 8, 14, '#8fa09a', 1); p.box(11, 4, 10, 6, '#6b4a2f', 1); p.text('XXX', 16, 44, 8, '#2f322c'); },
  reagent: (p) => { p.poly('#5b7b62', 13, 5, 19, 5, 19, 14, 26, 28, 6, 28, 13, 14); p.box(12, 3, 8, 4, '#2c2d2a', 1); p.poly('#8fb06f', 11.5, 19, 20.5, 19, 24, 26.5, 8, 26.5); p.disc(16, 23, 2.4, '#1d231b'); },
  stims: (p) => { p.box(12, 6, 8, 18, '#a7502e', 1); p.box(13.5, 9, 5, 10, '#e0b48e'); p.line('#b9bdb8', 1.2, 16, 24, 16, 31); p.box(10, 3, 12, 3.4, '#33352f'); },
  tag: (p) => { p.curve('#8a8579', 1, 12, 10, 2, 0, 30, 0, 18, 9); p.box(8, 9, 12, 19, '#9b978a', 5); p.box(13, 11, 12, 18, '#aeaa9c', 5); for (let i = 0; i < 3; i++) p.line('#57544a', 1, 16, 17 + i * 3.4, 22, 17 + i * 3.4); },
  coin: (p) => { p.disc(16, 16, 11.5, '#a87a28'); p.disc(16, 16, 9, '#d1a03e'); p.text('B', 16.4, 16.8, 14, '#6d4a14'); },
  icon: (p) => { p.box(5, 3, 22, 26, '#b9b6ab', 1); p.box(8, 6, 16, 20, '#8a5a24'); p.disc(16, 13, 5.5, '#d7a53b'); p.disc(16, 13.6, 3, '#6d4526'); p.poly('#6b2620', 11, 26, 13, 18, 19, 18, 21, 26); },
  bonds: (p) => { p.box(6, 9, 21, 16, '#b7ab87', 1); p.box(4, 7, 21, 16, '#d0c49e', 1); p.disc(14.5, 15, 4, '#4f6b4c'); p.line('#4f6b4c', 1, 7, 10, 22, 10); p.line('#4f6b4c', 1, 7, 20, 22, 20); },
  warden: (p) => { p.box(6, 4, 20, 25, '#4b1f1a', 2); p.box(8, 6, 16, 21, '#5d2821', 1); p.box(11, 10, 10, 6, '#c79a3f'); p.box(24, 6, 2, 21, '#d6cbb0'); },
  cell: (p) => { p.box(9, 5, 14, 23, '#3c4245', 3); p.box(12, 9, 8, 14, '#d58a2f', 2); p.box(14, 10, 3, 12, '#f3c46a', 1); p.box(12, 3, 8, 3, '#8e938f'); },
};

Object.assign(ART, {
  torch: (p) => { p.line('#3a3c33', 5, 3, 17, 29, 17); p.box(9, 9, 14, 15, '#33352f', 3); p.disc(16, 16.5, 5, '#e5d9a8'); p.disc(16, 16.5, 2.4, '#fff6d6'); },
  nvg: (p) => { p.box(16, 4, 32, 9, '#33352f', 2); for (const x of [22, 42]) { p.box(x - 7, 9, 14, 17, '#454b3a', 3); p.disc(x, 21, 6, '#1a1d18'); p.disc(x, 21, 4, '#5e8a4a'); } },
  thermal: (p) => { p.box(9, 5, 46, 19, '#4a4436', 4); p.box(26, 2, 12, 5, '#2b2c28', 1); p.disc(32, 16, 8, '#1a1714'); p.disc(32, 16, 5.4, '#a5402a'); p.disc(32, 16, 2.4, '#e3a03e'); },
  badge: (p) => { p.poly('#b18a3a', 16, 3, 20, 7, 27, 7, 27, 18, 16, 29, 5, 18, 5, 7, 12, 7); p.disc(16, 15, 6, '#5d2821'); p.text('01', 16, 15.6, 8, '#e0c27a'); },
  hook: (p) => { p.box(6, 6, 20, 8, '#6b4a2f', 3); p.curve('#8f938f', 4, 16, 14, 16, 40, 28, 40, 26, 48); p.curve('#a9ada8', 4, 26, 48, 22, 62, 4, 60, 7, 44); },
  vial: (p) => { p.box(12, 3, 8, 5, '#a87a28', 1); p.box(10, 8, 12, 20, '#9fb0a8', 5); p.box(11, 16, 10, 11, '#7d2430', 4); p.line('#d1a03e', 1.4, 10, 13, 22, 13); },
  rangefinder: (p) => { p.box(4, 9, 24, 16, '#4b4f3d', 3); p.disc(11, 17, 5, '#16211f'); p.disc(11, 17, 2.6, '#7c3a2c'); p.disc(22, 14, 2.6, '#16211f'); for (let i = 0; i < 5; i++) p.line('#c9bea2', 0.9, 18 + i * 2, 20, 18 + i * 2, 23); },
});
// Boxes of rounds: the tip's color says what they do, its shape what they are for.
for (const [rounds, width, length] of [['pistol', 4, 8], ['shell', 6, 11], ['rifle', 3.4, 13], ['heavy', 4.6, 16]]) {
  for (const [type, tip] of [['std', '#c9a45a'], ['hp', '#a5402a'], ['ap', '#2c3238']]) {
    ART[`${rounds}_${type}`] = (p) => {
      for (let i = 0; i < 4; i++) {
        const x = 7 + i * 6 - width / 2;
        p.box(x, 19 - length, width, length, rounds === 'shell' ? '#7a3324' : '#b08d45');
        if (rounds === 'shell') p.box(x, 17 - length, width, 4, tip, 1);
        else p.poly(tip, x, 20 - length, x + width / 2, 14 - length * 0.9, x + width, 20 - length);
      }
      p.box(3, 17, 26, 12, { std: '#4a4a3a', hp: '#6b5a3b', ap: '#3d443d' }[type], 1);
      p.text({ std: 'STD', hp: 'HP', ap: 'AP' }[type], 16, 23.6, 9, '#d6d0bd');
    };
  }
}
// Keys share a shape and differ in their tags.
for (const [place, tag] of Object.entries({ farm: '#7a8a4a', motel: '#8a4a3a', fuel: '#a87a28', warehouse: '#4f6672', sawmill: '#7d5a38', clinic: '#b9b6ab', radio: '#5b5f8a', checkpoint: '#454a36' })) {
  ART[`key_${place}`] = (p) => { p.box(14, 9, 14, 3.6, '#a9a18a', 1); p.box(22, 12, 2.4, 4, '#a9a18a'); p.box(25.4, 12, 2.4, 5.4, '#a9a18a'); p.disc(10, 11, 6, '#b8ae92'); p.disc(10, 11, 2.6, '#22231f'); p.line('#77725f', 1, 9, 13, 11, 19); p.box(6, 18, 11, 11, tag, 2); p.line('rgba(20,20,16,.6)', 1.2, 8.5, 22, 14.5, 22); p.line('rgba(20,20,16,.6)', 1.2, 8.5, 25, 13, 25); };
}

const cache = new Map();
/** A data URL of the item at 3 pixels per unit. */
export function iconFor(item) {
  const key = item.id + JSON.stringify(item.mods ?? '');
  if (cache.has(key)) return cache.get(key);
  const canvas = document.createElement('canvas');
  const [w, h] = ITEMS[item.id].size.map((n) => n * 32);
  canvas.width = w * 3;
  canvas.height = h * 3;
  const c = canvas.getContext('2d');
  c.scale(3, 3);
  c.save();
  if (GUN_ART[item.id]) drawGun(c, item);
  else ART[item.id](pen(c), w, h);
  c.restore();
  pen(c).wear(w, h, w * h * 0.035, item.id.length * 991 + item.id.charCodeAt(0));
  const url = canvas.toDataURL();
  cache.set(key, url);
  return url;
}

/** The operator from the front, wearing whatever is in `kit`. Drawn in a 200 by 420 box. */
export function drawOperator(c, kit) {
  const p = pen(c);
  const cloth = '#46483a';
  const packColor = { sling: '#4d4a40', field: '#565c3f', hauler: '#6d6147', trek: '#4e5a55' }[kit.pack?.id];
  if (packColor) p.box(48, 92, 104, ['hauler', 'trek'].includes(kit.pack.id) ? 128 : 104, packColor, 16);
  p.poly('#3a3c33', 70, 204, 99, 204, 97, 300, 93, 384, 66, 384, 67, 300);
  p.poly('#3a3c33', 101, 204, 130, 204, 133, 300, 134, 384, 107, 384, 103, 300);
  p.box(66, 280, 28, 26, '#2c2e29', 6);
  p.box(106, 280, 28, 26, '#2c2e29', 6);
  p.poly('#241f1a', 64, 378, 95, 378, 95, 408, 54, 408, 56, 396);
  p.poly('#241f1a', 105, 378, 136, 378, 144, 396, 146, 408, 105, 408);
  p.poly(cloth, 64, 88, 136, 88, 142, 150, 136, 212, 64, 212, 58, 150);
  p.poly(cloth, 64, 88, 48, 98, 34, 150, 44, 200, 58, 196, 56, 154, 68, 122);
  p.poly(cloth, 136, 88, 152, 98, 166, 150, 150, 196, 138, 190, 146, 152, 132, 122);
  p.box(64, 202, 72, 11, '#23231f', 2);
  p.box(66, 209, 15, 22, '#34362c', 3);
  p.box(121, 209, 15, 22, '#34362c', 3);
  const armor = { vest2: '#3f4447', plate3: '#5a5f42', heavy4: '#6f6248', fort5: '#43493f' }[kit.armor?.id];
  if (armor) {
    p.poly(armor, 72, 88, 84, 88, 88, 104, 112, 104, 116, 88, 128, 88, 134, 116, 137, 200, 63, 200, 66, 116);
    if (kit.armor.id !== 'vest2') p.box(76, 110, 48, 42, shade6(armor, 0.82), 3);
    for (let i = 0; i < 4; i++) p.box(66 + i * 18, 160, 15, 27, shade6(armor, 1.1), 2);
    if (['heavy4', 'fort5'].includes(kit.armor.id)) {
      p.box(42, 94, 25, 38, armor, 9);
      p.box(133, 94, 25, 38, armor, 9);
    }
  }
  p.box(90, 72, 20, 20, '#7d624d', 4);
  p.disc(100, 52, 20, '#8a6c55', 25);
  p.poly('#33352e', 80, 56, 120, 56, 118, 78, 100, 88, 82, 78);
  p.line('#1b1713', 2.4, 88, 49, 95, 50);
  p.line('#1b1713', 2.4, 105, 50, 112, 49);
  const lid = { cap2: '#4a4e50', helm3: '#5b6044', helm4: '#454b41' }[kit.helmet?.id];
  if (lid) {
    p.poly(lid, 74, 48, 77, 28, 88, 17, 100, 14, 112, 17, 123, 28, 126, 48, 120, 43, 80, 43);
    if (kit.helmet.id !== 'cap2') {
      p.box(92, 20, 16, 12, DARK, 2);
      p.box(72, 40, 9, 17, DARK, 3);
      p.box(119, 40, 9, 17, DARK, 3);
    }
  } else {
    p.poly('#2b2620', 79, 46, 80, 30, 90, 22, 110, 22, 120, 30, 121, 46, 112, 36, 88, 36);
  }
  if (kit.eyes?.id === 'torch') { p.line('#26282a', 4, 78, 38, 122, 38); p.box(92, 31, 16, 13, '#33352f', 3); p.disc(100, 37.5, 4.4, '#f1e6b8'); }
  if (kit.eyes && kit.eyes.id !== 'torch') {
    const lens = kit.eyes.id === 'nvg' ? '#5e8a4a' : '#a5402a';
    p.box(80, 42, 40, 10, '#3a3d33', 3);
    for (const x of [91, 109]) { p.box(x - 7, 42, 14, 17, '#454b3a', 3); p.disc(x, 53, 4.6, lens); }
  }
  if (kit.gun) {
    const [w, h] = ITEMS[kit.gun.id].size.map((n) => n * 32);
    const s = { pm9: 1, breaker: 1.05, kestrel: 1.1, kr5: 1.1, harrow: 1.04, mauler: 1.04, wisp: 1.1, vk308: 1.04, longbow: 1.04 }[kit.gun.id];
    c.save();
    c.translate(98, 160);
    c.rotate(-0.42);
    c.scale(s, s);
    c.translate(-w * 0.55, -h * 0.45);
    drawGun(c, kit.gun);
    c.restore();
  }
  p.box(40, 184, 21, 19, '#2a2a26', 7);
  p.box(128, 172, 21, 19, '#2a2a26', 7);
  p.wear(200, 420, 700, 4421);
}
