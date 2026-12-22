import { ARMORS, ECONOMY, GUNS } from './config.js';

/** Everything that carries over between raids. */
export const newStash = () => ({
  version: 1,
  money: ECONOMY.startMoney,
  guns: [],
  armors: [],
  legendaries: [],
  luck: { misses: 0, found: 0 },
  raids: 0,
  survived: 0,
  streak: 0,
  bestHaul: 0,
});

/** Takes the best gear out of the stash for a raid, buying basics if needed. */
export function equip(stash) {
  const bought = [];
  const take = (list, table, fallback, offer) => {
    if (list.length) {
      const best = list.reduce((a, b) => (table[b].tier > table[a].tier ? b : a));
      list.splice(list.indexOf(best), 1);
      return best;
    }
    if (stash.money >= offer.price) {
      stash.money -= offer.price;
      bought.push(table[offer.id].name);
      return offer.id;
    }
    return fallback;
  };
  const gun = take(stash.guns, GUNS, 'pistol', ECONOMY.rebuyGun);
  const armor = take(stash.armors, ARMORS, 'none', ECONOMY.rebuyArmor);
  return { gun, armor, bought };
}

/** Banks a finished raid. Gear comes home only if the operator does. */
export function bank(stash, result) {
  stash.raids += 1;
  if (result.survived) {
    stash.survived += 1;
    stash.streak += 1;
    if (result.gun !== 'pistol') stash.guns.push(result.gun);
    if (result.armor !== 'none') stash.armors.push(result.armor);
  } else {
    stash.streak = 0;
  }
  let earned = 0;
  for (const item of result.kept) {
    if (item.rarity === 'legendary') stash.legendaries.push(item.id);
    else if (item.gun) stash.guns.push(item.gun);
    else if (item.armor) stash.armors.push(item.armor);
    else earned += item.value;
  }
  stash.money += earned;
  stash.bestHaul = Math.max(stash.bestHaul, result.keptValue);
  return earned;
}
