import { ITEMS, makeItem, randomMods, valueOf } from './items.js';
import { makeRng } from './rng.js';
import { scarcity } from './vendors.js';

/**
 * The flea market. There is no server: every other trader is simulated, with a
 * name, a mood about prices and their own reasons to buy or sell. Prices drift
 * from hour to hour, so some things are cheap now and dear later.
 */
export const FLEA_LEVEL = 15;
export const FEE = 0.06;
export const MAX_OFFERS = 6;
const LISTINGS = 70;
const HOUR = 3600e3;

const FIRST = ['Mosin', 'Rat', 'Grim', 'Salty', 'Duct', 'Cold', 'Lucky', 'Half', 'Rusty', 'Old', 'Silent', 'Wet', 'Bush', 'Tin', 'Gravel', 'Quiet', 'Border', 'Night', 'Loot', 'Broken'];
const LAST = ['Pavel', 'Goblin', 'Boots', 'Marek', 'Wizard', 'Tape', 'Badger', 'Nomad', 'Pockets', 'Viper', 'Otter', 'Compass', 'Kettle', 'Ghost', 'Jonas', 'Heron', 'Lantern', 'Mags', 'Dmitri', 'Socks'];

export function traderName(rng) {
  const name = rng.pick(FIRST) + rng.pick(['', '_', '']) + rng.pick(LAST);
  return rng.chance(0.45) ? name + rng.int(1, 99) : name;
}

/** Going rate for an item right now, against its listed value. */
export function trend(id, now) {
  let h = 0;
  for (const c of id) h = (h * 31 + c.charCodeAt(0)) % 9973;
  const t = now / HOUR;
  return 1 + Math.sin(t * 0.37 + h) * 0.11 + Math.sin(t * 1.9 + h * 2) * 0.06;
}
export const goingRate = (item, now) => Math.round(valueOf(item) * trend(item.id, now));
/** What other people usually ask. Building supplies are hoarded, so they go for more than the player can get for them. */
export const askingRate = (item, now) => Math.round(goingRate(item, now) * scarcity(ITEMS[item.id]));

/** Prices for the last day, for the little chart. */
export const history = (id, now, points = 24) => Array.from({ length: points }, (_, i) => ITEMS[id].value * trend(id, now - (points - 1 - i) * HOUR));

const WEIGHT = { common: 6, uncommon: 6, rare: 4, epic: 1.6, legendary: 0.12 };

export function makeListing(rng, now) {
  const { id } = rng.weighted(Object.entries(ITEMS).filter(([, i]) => i.kind !== 'trophy' || i.rarity === 'legendary').map(([key, i]) => ({ id: key, weight: WEIGHT[i.rarity] })));
  const item = makeItem(id, randomMods(rng, 0.3));
  if (item.points && rng.chance(0.4)) item.points = Math.round(item.points * rng.range(0.45, 0.95));
  if (item.uses) item.uses = rng.int(1, item.uses);
  // Now and then somebody misprices something, which is what makes browsing worth it.
  const mood = rng.chance(0.07) ? rng.range(0.55, 0.75) : rng.chance(0.15) ? rng.range(1.3, 1.9) : rng.range(0.92, 1.22);
  return { item, seller: traderName(rng), price: Math.max(50, Math.round((askingRate(item, now) * mood) / 10) * 10), until: now + rng.range(4, 90) * 60e3 };
}

export const makeMarket = () => ({ listings: [], mine: [], log: [], at: 0 });

/**
 * Moves the market on to `now`: other people buy, list and give up. Works after
 * a break of any length. Returns the player's sales as `{ item, price, buyer }`.
 */
export function moveMarket(market, now) {
  const rng = makeRng((now ^ market.at) >>> 0);
  const minutes = market.at ? (now - market.at) / 60e3 : 90;
  if (minutes < 0.05) return [];
  market.at = now;
  market.listings = market.listings.filter((l) => {
    const cheap = l.price / askingRate(l.item, now);
    return l.until > now && !rng.chance(1 - Math.exp(-minutes * (cheap < 0.8 ? 0.22 : 0.03)));
  });
  while (market.listings.length < LISTINGS) market.listings.push(makeListing(rng, now));
  const sold = [];
  market.mine = market.mine.filter((offer) => {
    // Fair prices sell in a few minutes, dear ones take far longer, silly ones never do.
    const ratio = offer.price / goingRate(offer.item, now);
    const perMinute = ratio > 1.8 ? 0 : 0.35 * Math.exp(-5.5 * (ratio - 0.85));
    if (!rng.chance(1 - Math.exp(-minutes * Math.min(2, perMinute)))) return true;
    sold.push({ ...offer, buyer: traderName(rng) });
    return false;
  });
  return sold;
}
