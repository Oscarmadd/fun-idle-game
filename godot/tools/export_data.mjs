/**
 * Copies the numbers, items and item pictures of the top-down game into data/.
 * Run it again whenever that game's balance changes:
 *   node tools/export_data.mjs <folder with the top-down game's src/>
 * Needs Playwright for the pictures.
 */
import { createRequire } from 'node:module';
import { createServer } from 'node:http';
import { readFile, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = resolve(process.argv[2] ?? '../src/..');
const out = join(dirname(fileURLToPath(import.meta.url)), '..', 'data');
const load = (name) => import(pathToFileURL(join(root, 'src', `${name}.js`)));
const [config, items, hideout, vendors, tasks, crafts, skills, market, profile] = await Promise.all(['config', 'items', 'hideout', 'vendors', 'tasks', 'crafts', 'skills', 'market', 'profile'].map(load));

/** Lines that only made sense from above. */
const REWORD = [
  [/drifter runs/g, 'scav runs'],
  [/ and zoom the camera right out/g, ''],
  [/ Fit a marksman scope to pull the camera right back\./g, ' Fit a marksman scope to make the most of it.'],
  [/See 60% farther, slightly slower to aim/g, 'Magnifies 4 times, slightly slower to aim'],
  [/See almost three times farther/g, 'Magnifies 8 times'],
  [/Your operator uses it when a raid goes there\./g, 'Carry it in a raid.'],
  [/Spots enemies (\d+)% sooner/g, 'Enemies notice you $1% slower'],
  [/Spot enemies (\d+)% sooner while powered/g, 'Enemies notice you $1% slower while powered'],
];
const reword = (value) => typeof value === 'string' ? REWORD.reduce((s, [from, to]) => s.replace(from, to), value)
  : Array.isArray(value) ? value.map(reword)
    : value && typeof value === 'object' ? Object.fromEntries(Object.entries(value).map(([k, v]) => [k, reword(v)])) : value;

const { chromium } = createRequire(import.meta.url)('playwright');
const server = createServer(async (req, res) => {
  const body = req.url === '/' ? '<!doctype html>' : await readFile(join(root, req.url)).catch(() => '');
  res.setHeader('content-type', req.url.endsWith('.js') ? 'text/javascript' : 'text/html');
  res.end(body);
}).listen(0, '127.0.0.1');
await new Promise((done) => server.on('listening', done));
const browser = await chromium.launch();
const page = await browser.newPage();
await page.goto(`http://127.0.0.1:${server.address().port}/`);
const { png, rects } = await page.evaluate(async () => {
  const { ITEMS, makeItem } = await import('/src/items.js');
  const { iconFor } = await import('/src/icons.js');
  const CELL = 64;
  const WIDE = 16;
  const list = Object.keys(ITEMS).sort((a, b) => ITEMS[b].size[1] - ITEMS[a].size[1]);
  const rects = {};
  let x = 0;
  let y = 0;
  let row = 0;
  for (const id of list) {
    const [w, h] = ITEMS[id].size;
    if (x + w > WIDE) {
      x = 0;
      y += row;
      row = 0;
    }
    rects[id] = [x * CELL, y * CELL, w * CELL, h * CELL];
    row = Math.max(row, h);
    x += w;
  }
  const canvas = Object.assign(document.createElement('canvas'), { width: WIDE * CELL, height: (y + row) * CELL });
  const c = canvas.getContext('2d');
  for (const id of list) {
    const picture = iconFor(makeItem(id));
    const image = typeof picture === 'string' ? await new Promise((done) => {
      const img = new Image();
      img.onload = () => done(img);
      img.src = picture.replace(/^url\(["']?|["']?\)$/g, '');
    }) : picture;
    c.drawImage(image, ...rects[id]);
  }
  return { png: canvas.toDataURL('image/png').split(',')[1], rects };
});
await browser.close();
server.close();
await writeFile(join(out, 'icons.png'), Buffer.from(png, 'base64'));

const levels = Array.from({ length: skills.SKILL_CAP + 1 }, (_, n) => n);
const { GUNS, ROUNDS, AMMO, MODS, MOD_SLOTS, ARMORS, HELMETS, PACKS, POUCHES, EYES, WEATHER, NIGHT, SUPPLIES, MEDICAL, ENEMIES, BOSSES, GRENADE, LEGENDARY, RARITIES, AUTO, PLAYER } = config;
await writeFile(join(out, 'game.json'), JSON.stringify(reword({
  guns: GUNS, rounds: ROUNDS, ammo: AMMO, mods: MODS, mod_slots: MOD_SLOTS, armors: ARMORS, helmets: HELMETS, packs: PACKS, pouches: POUCHES, eyes: EYES,
  weather: WEATHER, night: NIGHT, supplies: SUPPLIES, medical: MEDICAL, enemies: ENEMIES, bosses: BOSSES, grenade: GRENADE, legendary: LEGENDARY, rarities: RARITIES, auto: AUTO, limit: PLAYER.limit,
  items: Object.fromEntries(Object.keys(items.ITEMS).map((id) => [id, { ...items.ITEMS[id], use: items.useOf(id), icon: rects[id] }])),
  kinds: items.KIND_NAMES, key_uses: items.KEY_USES, containers: items.CONTAINERS,
  groups: hideout.GROUPS, rooms: hideout.ROOMS, effects: hideout.effects({}), farms: hideout.FARMS, can_hours: hideout.CAN_HOURS,
  vendors: vendors.VENDORS, restock: vendors.RESTOCK_MINUTES, markup: vendors.MARKUP,
  scarcity: Object.fromEntries(Object.keys(items.ITEMS).map((id) => [id, vendors.scarcity(items.ITEMS[id])])),
  tasks: tasks.TASKS, crafts: crafts.CRAFTS, hand_powered: crafts.HAND_POWERED, crew_jobs: crafts.CREW_JOBS, shrine: { limit: crafts.SHRINE_LIMIT, minutes: crafts.SHRINE_MINUTES },
  skills: Object.fromEntries(Object.entries(skills.SKILLS).map(([id, s]) => [id, { name: s.name, from: s.from, gives: levels.map(s.gives), effect: levels.map(s.effect) }])), skill_cap: skills.SKILL_CAP,
  flea: { level: market.FLEA_LEVEL, fee: market.FEE, offers: market.MAX_OFFERS },
  cover: profile.COVER, scav_wait: profile.SCAV_WAIT,
}), null, 1));
console.log('items', Object.keys(rects).length);
