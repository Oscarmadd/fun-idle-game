/** All the pixel art, drawn once at start-up onto small canvases. */

export function canvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  return c;
}

const OUTLINE = '#0a0d14';

/** Turns rows of letters into a sprite, with a dark outline around it. */
function sprite(rows, palette, { outline = true } = {}) {
  const w = Math.max(...rows.map((r) => r.length));
  const pad = outline ? 1 : 0;
  const c = canvas(w + pad * 2, rows.length + pad * 2);
  const g = c.getContext('2d');
  const solid = (x, y) => rows[y]?.[x] !== undefined && rows[y][x] !== '.' && rows[y][x] !== ' ';
  if (outline) {
    g.fillStyle = OUTLINE;
    for (let y = -1; y <= rows.length; y++) {
      for (let x = -1; x <= w; x++) {
        if (!solid(x, y) && (solid(x + 1, y) || solid(x - 1, y) || solid(x, y + 1) || solid(x, y - 1))) g.fillRect(x + 1, y + 1, 1, 1);
      }
    }
  }
  rows.forEach((row, y) => [...row].forEach((ch, x) => {
    if (!palette[ch]) return;
    g.fillStyle = palette[ch];
    g.fillRect(x + pad, y + pad, 1, 1);
  }));
  return c;
}

/** A solid-colour copy, used for the white flash when something is hit. */
export function tint(source, colour) {
  const c = canvas(source.width, source.height);
  const g = c.getContext('2d');
  g.drawImage(source, 0, 0);
  g.globalCompositeOperation = 'source-in';
  g.fillStyle = colour;
  g.fillRect(0, 0, c.width, c.height);
  return c;
}

// ---- People ---------------------------------------------------------------

const OPERATOR_FRONT = [
  '....hhhhhh....',
  '...hHHHHHhh...',
  '..hHHLHHHHhh..',
  '..hHHhhhhhhh..',
  '..hHhvVVVVVv..',
  '..hhhvWVVVVv..',
  '..khhdvvvvvd..',
  '...kddddddd...',
  '..bbkssssskb..',
  '.bBBaaAAAaaBb.',
  '.bBbaAaaaAabb.',
  '.bBbaAAAAAabb.',
  '.bbbaaaaaaabb.',
  '..gbaApaAp abg'.replace(' ', 'a'),
  '..ggkkkkkkkgg.',
];
const OPERATOR_BACK = [
  '....hhhhhh....',
  '...hHHHHHhh...',
  '..hHHLHHHHhh..',
  '..hHHHHHHHhh..',
  '..hHHHHHHHhh..',
  '..hhHHHHHhhh..',
  '..khhhhhhhhk..',
  '...kkhhhhkk...',
  '..bbrRRRRrbb..',
  '.bBbrRTTRrbBb.',
  '.bBbrRRRRrbbb.',
  '.bBbrTRRTrbbb.',
  '.bbbrRRRRrbbb.',
  '..gbrrrrrrbgg.',
  '..ggkkkkkkkg..',
];
const OPERATOR_COLOURS = {
  h: '#2c4a52', H: '#44707a', L: '#7fb4ba', v: '#0fb9b0', V: '#3ff0dc', W: '#ffffff', d: '#1c2a33', k: '#141d26',
  s: '#23323c', b: '#345a63', B: '#4d818b', a: '#a5542f', A: '#dd7a3e', p: '#f0a765', g: '#1e2933',
  r: '#5a3d2b', R: '#80593b', T: '#b0835a',
};

const LOOTER_FRONT = [
  '.....cccc.....',
  '...ccCCCCcc...',
  '..cCCCCCCCcc..',
  '..cCCffffffc..',
  '..cCfeeffeef..',
  '..cCfffffffc..',
  '..ccmmmmmmmc..',
  '...cmMmMmMm...',
  '..jjcmmmmmcj..',
  '.jJJjjccccJJj.',
  '.jJjjJJJJjjJj.',
  '.jJjjJjjJjjjj.',
  '.jjjjJJJJjjjj.',
  '..gjjjjjjjjg..',
  '..ggkkkkkkgg..',
];
const LOOTER_BACK = LOOTER_FRONT.map((row, y) => (y > 2 && y < 9 ? row.replace(/[femM]/g, 'C') : row));
const BRUISER_FRONT = [
  '......mm......',
  '.....mMMm.....',
  '.....mMMm.....',
  '...ffmMMmff...',
  '..fFFFMMFFff..',
  '..fFeeFFeeFf..',
  '..fFFFFFFFFf..',
  '..ffFttttFff..',
  '..jjfffffffj..',
  '.fFjJJJJJJjFf.',
  '.fFjJjjjjJjFf.',
  '.fFjJJJJJJjFf.',
  '.ffjjjjjjjjff.',
  '..fkkkkkkkkf..',
  '..ggkkkkkkgg..',
];
const BRUISER_BACK = BRUISER_FRONT.map((row, y) => (y > 3 && y < 8 ? row.replace(/[et]/g, 'F') : row));
const BOSS_FRONT = [
  '.......hhhhhh.......',
  '.....hhHHHHHHhh.....',
  '....hHHHHHHHHHHh....',
  '....hHffffffffHh....',
  '....hfgggffgggfh....',
  '....hfgGgggGggfh....',
  '....hffffffffffh....',
  '....fffttttttfff....',
  '..sssfffffffffsss...',
  '.sSSSswwwwwwwsSSSs..',
  'sSSSSswwbbbwwsSSSSs.',
  'sSSssSwwwbwwwSssSSs.',
  'sSSs.sSwwbwwSs.sSSs.',
  'sSSs.sSSwbwSSs.sSSs.',
  'sSSs.sSSSbSSSs.sSSs.',
  '.ffs.sSSSSSSSs.sff..',
  '.fff.sssssssss.fff..',
  '.....kkkkkkkkk......',
];
const BOSS_BACK = BOSS_FRONT.map((row, y) => (y > 2 && y < 8 ? row.replace(/[gGt]/g, 'H') : row.replace(/[wb]/g, 'S')));
const DRONE = [
  '...kkkkkk...',
  '..mMMMMMMm..',
  '.mMLLMMMMMm.',
  'kmMMMMMMMMmk',
  'kmmreeeermmk',
  'kmmrEWEermmk',
  '.mmreeeermm.',
  '..mmmmmmmm..',
  '...kk..kk...',
];

const PEOPLE = {
  grunt: { front: LOOTER_FRONT, back: LOOTER_BACK, legs: ['#33402f', '#1d241c'], colours: { c: '#5d3230', C: '#8b4a43', f: '#d8a07c', e: '#fff3d0', m: '#2c2f36', M: '#565d68', j: '#46523a', J: '#69784f', g: '#d8a07c', k: '#22261d' } },
  rusher: { front: BRUISER_FRONT, back: BRUISER_BACK, legs: ['#3a3550', '#211e30'], colours: { m: '#d32f56', M: '#ff5f7e', f: '#a86b4c', F: '#cd8c68', e: '#ffffff', t: '#3a1a1a', j: '#7d2036', J: '#ab3149', k: '#2a2436', g: '#8d573d' } },
  boss: { front: BOSS_FRONT, back: BOSS_BACK, legs: ['#24222c', '#131218'], colours: { h: '#1f1a18', H: '#3b302b', f: '#c08763', g: '#101014', G: '#ff4d5e', t: '#5a2a24', s: '#2b2937', S: '#45425a', w: '#e8e4da', b: '#c4273e', k: '#17151d' } },
};

/** Four walking poses for the legs. */
function legs([light, dark], wide = 0) {
  return [[0, 0], [2, -1], [0, 0], [-1, 2]].map(([l, r]) => {
    const w = 10 + wide;
    const c = canvas(w + 2, 8);
    const g = c.getContext('2d');
    const leg = (x, lift, colour) => {
      const h = 6 - Math.max(0, lift);
      const lw = 3 + wide / 2;
      g.fillStyle = OUTLINE;
      g.fillRect(x - 1, 0, lw + 2, h + 1);
      g.fillStyle = colour;
      g.fillRect(x, 0, lw, h - 2);
      g.fillStyle = '#12151c';
      g.fillRect(x, h - 2, lw + 1, 2);
    };
    leg(2, l, dark);
    leg(6 + wide / 2, r, light);
    return c;
  });
}

export function makePeople() {
  const build = (front, back, colours, legColours, wide) => {
    const f = sprite(front, colours);
    const b = sprite(back, colours);
    return { front: f, back: b, frontHit: tint(f, '#ffffff'), backHit: tint(b, '#ffffff'), legs: legs(legColours, wide) };
  };
  const out = { operator: build(OPERATOR_FRONT, OPERATOR_BACK, OPERATOR_COLOURS, ['#3b4a55', '#25313a'], 0) };
  for (const [kind, p] of Object.entries(PEOPLE)) out[kind] = build(p.front, p.back, p.colours, p.legs, kind === 'boss' ? 4 : 0);
  const drone = sprite(DRONE, { k: '#30353f', m: '#6d7885', M: '#a7b4bd', L: '#e2edf0', r: '#4a1420', e: '#ff3b52', E: '#ff9aa0', W: '#ffffff' });
  out.drone = { front: drone, back: drone, frontHit: tint(drone, '#ffffff'), backHit: tint(drone, '#ffffff'), legs: null };
  return out;
}

// ---- Guns, held at the left-hand end ---------------------------------------

export function makeGuns() {
  const colours = { k: '#1b1f27', m: '#4c5563', M: '#818d9b', w: '#7a4a2c', W: '#a86b42', o: '#e2803f', c: '#3ff0dc' };
  return {
    pistol: sprite(['mMMMMm', 'kkmmk.', 'ww....', 'ww....'], colours),
    shotgun: sprite(['..mMMMMMMMMMm', 'WWkkkmWWWmkkk', 'Ww..w........'], colours),
    smg: sprite(['..mMMMMm...', 'kkkmoommkkk', 'k..kk.kk...', '...k..k....'], colours),
    rifle: sprite(['....ccm.......', '..mMMMMMmmm...', 'kkkmoomMMmkkkk', 'kkk.kk.kk.....', '....k...k.....'], colours),
    grunt: sprite(['mMMMMMm', 'kkmmkk.', 'kk.k...'], colours),
    rusher: sprite(['........WWW', 'wwwwwWWWWWW', '........WWW'], colours),
    boss: sprite(['..kmmmmmkkkkkk', 'kkmMMMMMmmmmmm', 'kkmooooMkkkkkk', '..kmmmmmmmmmmm', '...kk.kkk.....'], colours),
  };
}

// ---- Item icons -------------------------------------------------------------

const ICONS = {
  coil: [['..oooooo..', '.oOOOOOOo.', 'oOo....oOo', 'oOo....oOo', 'oOOOOOOOOo', 'oOo....oOo', '.oOOOOOOo.', '..oooooo..'], { o: '#a04f22', O: '#e08a48' }],
  can: [['..ssss..', '.sSSSSs.', '.gGGGGg.', '.gGWGGg.', '.gGGWGg.', '.gGWGGg.', '.gGGGGg.', '.sSSSSs.', '..ssss..'], { s: '#8b98a5', S: '#c9d5db', g: '#2a9d5c', G: '#58e08a', W: '#f2ffe0' }],
  tape: [['tttttttttt', 'tTTTTTTTTt', 'tTwwTTwwTt', 'tTwkTTkwTt', 'tTTTTTTTTt', 'tTllllllTt', 'tttttttttt'], { t: '#5a2350', T: '#c9478f', w: '#f8e8ee', k: '#241020', l: '#ffd166' }],
  cell: [['...kk...', '..kkkk..', '.yYYYYy.', '.yYWYYy.', '.yYYYYy.', '.kkkkkk.', '.yYYYYy.', '.yYYYYy.', '..yyyy..'], { k: '#2a2f38', y: '#b98a1c', Y: '#ffd23f', W: '#fff8d5' }],
  med: [['.wwwwwwww.', 'wWWWrrWWWw', 'wWWWrrWWWw', 'wWrrrrrrWw', 'wWrrrrrrWw', 'wWWWrrWWWw', 'wWWWrrWWWw', '.wwwwwwww.'], { w: '#b9c4c9', W: '#f5fafa', r: '#e8364f' }],
  chip: [['.k.k.k.k.', 'gggggggggg', 'gGGGGGGGg.', 'gGkkkkGGgg', 'gGkKKkGGg.', 'gGkkkkGGgg', 'gGGGGyyGg.', 'gggggggggg', '.k.k.k.k.'], { k: '#141a20', K: '#5a6c78', g: '#17644c', G: '#2aa57b', y: '#ffd23f' }],
  watch: [['...ss...', '...SS...', '..mmmm..', '.mWWkWm.', '.mWWkWm.', '.mWWkkm.', '.mWWWWm.', '..mmmm..', '...SS...', '...ss...'], { s: '#5a6673', S: '#8b98a5', m: '#aebdc7', W: '#eefcff', k: '#1a2028' }],
  key: [['.yyyy.....', 'yYYYYy....', 'yY..YyyyyY', 'yY..YYYYYY', 'yYYYYy.y.y', '.yyyy..y.y'], { y: '#c98f1f', Y: '#ffdf6b' }],
  drive: [['bbbbbbb..', 'bBBBBBbss', 'bBccBBbsS', 'bBccBBbsS', 'bBBBBBbss', 'bbbbbbb..'], { b: '#234a8f', B: '#3f7ee0', c: '#a8fff2', s: '#8b98a5', S: '#d8e2e6' }],
  idol: [['..jjjj..', '.jJJJJj.', '.jkJJkj.', '.jJJJJj.', '..jkkj..', '.jJJJJj.', 'jJJJJJJj', 'jJjJJjJj', 'jjJJJJjj', '.jjjjjj.'], { j: '#177a58', J: '#3fdc9c', k: '#0c3b2c' }],
  shard: [['....p...', '...pPp..', '..pPWp..', '..pPWPp.', '.pPPWPp.', '.pPWPPp.', '..pPPPp.', '..pPPp..', '...pp...'], { p: '#8a26b8', P: '#e05cff', W: '#ffe6ff' }],
  gun: [['..mMMMMm..', 'kkkmoommkk', 'k..kk.kk..', '...k..k...'], { k: '#1b1f27', m: '#6b7685', M: '#b4c0ca', o: '#ff8b45' }],
  vest: [['.vv....vv.', 'vVVv..vVVv', 'vVVVvvVVVv', 'vVkVVVVkVv', 'vVkkVVkkVv', 'vVVVVVVVVv', 'vVkkVVkkVv', '.vvvvvvvv.'], { v: '#3f5a4a', V: '#6f9a7e', k: '#28392f' }],
  joystick: [['...yyyy...', '..yYWYYy..', '..yYYYYy..', '...yyyy...', '....oo....', '....oo....', '.yyyyyyyy.', 'yYYYYYYrYy', 'yYYYYYYYYy', 'yyyyyyyyyy'], { y: '#c98a12', Y: '#ffd23f', W: '#fffbe0', o: '#8b98a5', r: '#ff4d5e' }],
  cartridge: [['yyyyyyyyyy', 'yYYYYYYYYy', 'yYkkkkkkYy', 'yYkcrkckYy', 'yYkrcrkkYy', 'yYkkkkkkYy', 'yYYYYYYYYy', '.yYoYoYoy.', '.yyyyyyyy.'], { y: '#c98a12', Y: '#ffd23f', k: '#1a2028', c: '#3ff0dc', r: '#ff4d5e', o: '#7a5410' }],
  heart: [['.rr....rr.', 'rRRr..rRRr', 'rRWRrrRRRr', 'rRRyyyyRRr', 'rRyYyyYyRr', '.rRyyyyRr.', '..rRRRRr..', '...rRRr...', '....rr....'], { r: '#b02238', R: '#ff5f7e', W: '#ffe0e6', y: '#c98a12', Y: '#ffe27a' }],
  crown: [['y...yy...y', 'yy.yYYy.yy', 'yYyYYYYyYy', 'yYYYYYYYYy', 'yYrYYcYYrY'.slice(0, 10), 'yYYYYYYYYy', 'yyyyyyyyyy'], { y: '#c98a12', Y: '#ffd23f', r: '#ff4d5e', c: '#3ff0dc' }],
};

export function makeIcons() {
  return Object.fromEntries(Object.entries(ICONS).map(([name, [rows, colours]]) => [name, sprite(rows, colours)]));
}

// ---- Floors, walls and furniture --------------------------------------------

/** Base, seam and speckle colours for each kind of room. */
export const FLOORS = {
  arcade: ['#3c2b4a', '#2e2039', '#57406b'],
  bar: ['#5b3a2b', '#432a20', '#744c37'],
  market: ['#46545a', '#36434a', '#5b6b70'],
  lab: ['#6f8588', '#586c70', '#8ba1a2'],
  garage: ['#424650', '#343841', '#565b66'],
  alley: ['#2f3b46', '#26303a', '#41505c'],
  lounge: ['#6b2f3f', '#532431', '#874153'],
  plaza: ['#3f4c55', '#323d45', '#55646e'],
};

export const WALLS = {
  arcade: ['#6a3f86', '#3a2150'],
  bar: ['#8a5236', '#4b2a1c'],
  market: ['#5f7f82', '#2f4649'],
  lab: ['#a9c0c0', '#5e7779'],
  garage: ['#737a87', '#3a3f4a'],
  alley: ['#6b5552', '#3a2c2d'],
  lounge: ['#a04a5b', '#57222f'],
  plaza: ['#6c7f88', '#36434b'],
};

/**
 * Each piece is drawn on a canvas that is `up` pixels taller than its
 * footprint. `lights` are [x, y, radius, colour] from the footprint's corner.
 */
export function makeProps() {
  const make = (w, h, up, draw, lights = []) => {
    const c = canvas(w * 16, h * 16 + up);
    const g = c.getContext('2d');
    const r = (x, y, rw, rh, colour) => {
      g.fillStyle = colour;
      g.fillRect(x, y, rw, rh);
    };
    draw(r, g);
    return { image: c, up, lights };
  };
  const screens = [['#ff4d5e', '#ffe14d'], ['#3ff0dc', '#ff5fa8'], ['#ffe14d', '#ff4d5e'], ['#58e08a', '#fff'], ['#45b6ff', '#ffe14d'], ['#ff8b45', '#3ff0dc']];
  const cabinet = screens.map(([a, b]) => make(1, 1, 18, (r) => {
    r(1, 0, 14, 34, OUTLINE);
    r(2, 1, 12, 32, '#2a2440');
    r(2, 1, 12, 5, a);
    r(4, 2, 8, 3, b);
    r(3, 7, 10, 10, '#0b0f18');
    r(4, 8, 8, 8, a);
    r(5, 9, 2, 2, b);
    r(9, 11, 2, 2, b);
    r(6, 13, 3, 2, '#fff');
    r(1, 18, 14, 4, '#453b66');
    r(4, 18, 1, 2, '#ff4d5e');
    r(9, 19, 2, 1, b);
    r(12, 19, 1, 1, '#fff');
    r(3, 23, 10, 9, '#1c182e');
    r(6, 25, 4, 5, '#383055');
  }, [[8, 2, 46, a]]));
  const cars = [['#b23a48', '#e2616d'], ['#2f7f86', '#4fb0b3'], ['#c9a23c', '#f0cf6a'], ['#59606f', '#828b9b'], ['#8a4f9e', '#b678c9'], ['#3f6f4c', '#64a073']].map(([dark, light], i) => make(4, 2, 6, (r) => {
    r(1, 6, 62, 28, OUTLINE);
    r(2, 7, 60, 25, dark);
    r(3, 7, 58, 5, light);
    r(16, 4, 32, 20, OUTLINE);
    r(17, 5, 30, 18, light);
    r(18, 7, 5, 14, '#9adfe0');
    r(41, 7, 5, 14, '#7ab9c4');
    r(25, 6, 14, 2, '#fff6');
    r(8, 31, 10, 5, '#0c0e13');
    r(46, 31, 10, 5, '#0c0e13');
    r(2, 24, 3, 5, i % 2 ? '#ffe9a8' : '#4b1420');
    r(59, 24, 3, 5, '#ff4d5e');
    r(20, 26, 24, 2, '#0003');
  }, i % 2 ? [[2, 22, 44, '#ffe9a8']] : []));
  return {
    cabinet,
    car: cars,
    counter: [make(4, 1, 6, (r) => {
      r(0, 0, 64, 22, OUTLINE);
      r(1, 1, 62, 9, '#b5774a');
      r(1, 1, 62, 2, '#dba06d');
      r(1, 11, 62, 10, '#6a3f29');
      for (let x = 6; x < 60; x += 12) r(x, 12, 1, 9, '#4d2c1c');
      r(8, 2, 3, 6, '#58e08a');
      r(13, 3, 3, 5, '#ffd23f');
      r(40, 2, 8, 5, '#2a2f38');
      r(41, 3, 6, 3, '#3ff0dc');
      r(1, 20, 62, 1, '#ff5fa8');
    }, [[32, 14, 34, '#ff5fa8'], [44, 0, 20, '#3ff0dc']])],
    shelf: [0, 1, 2].map((v) => make(3, 1, 16, (r) => {
      r(0, 0, 48, 32, OUTLINE);
      r(1, 1, 46, 30, '#5d6a70');
      r(1, 1, 46, 3, '#8c9ca1');
      const goods = ['#e2616d', '#ffd23f', '#58e08a', '#45b6ff', '#f5fafa', '#ff8b45'];
      for (let row = 0; row < 3; row++) {
        r(3, 6 + row * 9, 42, 7, '#20282d');
        for (let i = 0; i < 9; i++) {
          if ((i * 7 + row * 5 + v * 3) % 5 === 0) continue;
          const h = 4 + ((i + row + v) % 3);
          r(4 + i * 4.5, 13 + row * 9 - h, 3, h, goods[(i * 3 + row + v) % 6]);
        }
      }
    })),
    table: [make(2, 1, 3, (r) => {
      r(1, 1, 30, 15, OUTLINE);
      r(2, 2, 28, 10, '#c98a5c');
      r(2, 2, 28, 2, '#e8b283');
      r(2, 12, 28, 3, '#7b4c30');
      r(8, 4, 4, 5, '#e2616d');
      r(18, 5, 6, 4, '#f5fafa');
      r(4, 16, 2, 3, OUTLINE);
      r(26, 16, 2, 3, OUTLINE);
    })],
    bench: [make(3, 1, 7, (r) => {
      r(0, 2, 48, 21, OUTLINE);
      r(1, 3, 46, 9, '#dce8e6');
      r(1, 12, 46, 10, '#7f9696');
      r(5, 0, 9, 9, '#243037');
      r(6, 1, 7, 6, '#58e08a');
      r(20, 4, 3, 6, '#3ff0dc');
      r(25, 3, 3, 7, '#ff5fa8');
      r(30, 5, 3, 5, '#ffd23f');
      r(38, 4, 7, 5, '#a9bcbc');
    }, [[9, 0, 26, '#58e08a']])],
    tank: ['#58e08a', '#3ff0dc', '#ff5fa8'].map((colour) => make(1, 1, 16, (r) => {
      r(1, 0, 14, 32, OUTLINE);
      r(2, 1, 12, 4, '#8b98a5');
      r(3, 5, 10, 20, colour);
      r(4, 6, 2, 17, '#fff9');
      r(6, 11, 5, 8, '#0b2a26');
      r(7, 9, 3, 3, '#0b2a26');
      r(2, 25, 12, 6, '#5a6673');
      r(5, 27, 6, 2, colour);
    }, [[8, 0, 44, colour]])),
    sofa: [make(2, 1, 8, (r) => {
      r(0, 0, 32, 24, OUTLINE);
      r(1, 1, 30, 11, '#d0596a');
      r(1, 1, 30, 2, '#ef8492');
      r(4, 11, 24, 8, '#e87886');
      r(15, 11, 1, 8, '#a83e50');
      r(1, 8, 4, 13, '#b8485a');
      r(27, 8, 4, 13, '#b8485a');
      r(4, 19, 24, 3, '#7d2a3a');
    })],
    barrel: ['#3f7ee0', '#e2803f', '#c94756'].map((colour) => make(1, 1, 6, (r) => {
      r(2, 0, 12, 21, OUTLINE);
      r(3, 1, 10, 19, colour);
      r(3, 1, 10, 4, '#fff5');
      r(4, 2, 8, 2, '#1b2028');
      r(3, 8, 10, 1, '#0004');
      r(3, 14, 10, 1, '#0004');
      r(4, 5, 2, 14, '#fff4');
    })),
    vending: ['#ff4d5e', '#45b6ff'].map((colour) => make(1, 1, 18, (r) => {
      r(0, 0, 16, 34, OUTLINE);
      r(1, 1, 14, 32, colour);
      r(2, 3, 8, 20, '#eafcff');
      for (let y = 0; y < 4; y++) for (let x = 0; x < 3; x++) r(3 + x * 2.5, 4 + y * 5, 2, 3, ['#e2616d', '#ffd23f', '#2aa57b'][(x + y) % 3]);
      r(11, 5, 3, 5, '#1b2028');
      r(11, 12, 3, 1, '#fff');
      r(3, 26, 9, 4, '#1b2028');
    }, [[6, 0, 50, '#d8fbff']])),
    planter: [make(1, 1, 12, (r) => {
      r(2, 14, 12, 13, OUTLINE);
      r(3, 15, 10, 11, '#d9d3c4');
      r(3, 15, 10, 2, '#fff');
      for (const [x, y, w, h, c] of [[6, 1, 4, 14, '#2f8f5b'], [2, 4, 5, 5, '#3fb573'], [9, 3, 5, 6, '#3fb573'], [4, 0, 4, 5, '#58d08a'], [1, 8, 5, 4, '#2f8f5b'], [10, 8, 5, 4, '#2f8f5b']]) r(x, y, w, h, c);
    })],
    dumpster: [make(2, 1, 8, (r) => {
      r(0, 1, 32, 23, OUTLINE);
      r(1, 2, 30, 7, '#4f9a78');
      r(1, 2, 30, 2, '#7cc7a3');
      r(1, 10, 30, 12, '#2c6b51');
      r(4, 12, 1, 9, '#1d4a38');
      r(27, 12, 1, 9, '#1d4a38');
      r(10, 13, 12, 5, '#ffe14d');
      r(12, 14, 8, 3, '#2c6b51');
    })],
    pool: [make(3, 2, 2, (r) => {
      r(0, 0, 48, 34, OUTLINE);
      r(1, 1, 46, 27, '#7b4c30');
      r(1, 28, 46, 5, '#55301d');
      r(4, 4, 40, 20, '#1f9d7a');
      r(4, 4, 40, 2, '#17775c');
      for (const [x, y] of [[3, 3], [23, 3], [43, 3], [3, 23], [23, 23], [43, 23]]) r(x, y, 3, 3, '#0a0d14');
      for (const [x, y, c] of [[12, 12, '#fff'], [28, 9, '#ff4d5e'], [31, 12, '#ffd23f'], [31, 16, '#45b6ff'], [35, 13, '#ff8b45']]) r(x, y, 2, 2, c);
    })],
  };
}

export function makeCrates() {
  const build = (open) => {
    const c = canvas(18, 22);
    const g = c.getContext('2d');
    const r = (x, y, w, h, colour) => {
      g.fillStyle = colour;
      g.fillRect(x, y, w, h);
    };
    r(1, 5, 16, 16, OUTLINE);
    r(2, 12, 14, 8, '#35606a');
    r(2, 12, 14, 1, '#57909a');
    r(3, 14, 2, 5, '#28484f');
    r(13, 14, 2, 5, '#28484f');
    if (open) {
      r(1, 0, 16, 6, OUTLINE);
      r(2, 1, 14, 4, '#4b818b');
      r(2, 6, 14, 6, '#0e161b');
      r(3, 9, 12, 2, '#182329');
    } else {
      r(2, 6, 14, 6, '#4b818b');
      r(2, 6, 14, 2, '#8cc7cc');
      r(7, 10, 4, 5, '#ffe14d');
      r(8, 12, 2, 2, '#7a5410');
    }
    return c;
  };
  return { closed: build(false), open: build(true) };
}

/** A soft round glow in one colour, reused for every light of that colour. */
const glows = new Map();
export function glow(colour) {
  if (!glows.has(colour)) {
    const c = canvas(64, 64);
    const g = c.getContext('2d');
    const fade = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    fade.addColorStop(0, colour);
    fade.addColorStop(0.35, `${colour}8c`);
    fade.addColorStop(0.7, `${colour}2b`);
    fade.addColorStop(1, `${colour}00`);
    g.fillStyle = fade;
    g.fillRect(0, 0, 64, 64);
    glows.set(colour, c);
  }
  return glows.get(colour);
}
