/** `stock` is [item, trust level needed, how many per restock, attachments]. */
export const VENDORS = {
  gunsmith: {
    name: 'Anton Reyk', job: 'Gunsmith', about: 'Guns, sights and everything you screw onto them.', buys: ['gun', 'mod'],
    stock: [['pm9', 1, 5], ['breaker', 1, 3], ['kestrel', 1, 3], ['dot', 1, 3], ['fastmag', 1, 3], ['kr5', 2, 3], ['brake', 2, 3], ['bigmag', 2, 3], ['scope4', 2, 2], ['suppressor', 3, 2], ['vk308', 3, 2], ['longbow', 3, 1, { sight: 'scope8' }], ['scope8', 3, 1]],
  },
  medic: {
    name: 'Dr. Ilse Marrow', job: 'Medic', about: 'Medical supplies, bought and sold without questions.', buys: ['medical'],
    stock: [['pills', 1, 6], ['saline', 1, 4], ['cap2', 1, 2], ['surgery', 3, 2]],
  },
  quartermaster: {
    name: 'Bram Okafor', job: 'Quartermaster', about: 'Armor, bags and building materials.', buys: ['armor', 'helmet', 'pack', 'material'],
    stock: [['vest2', 1, 4], ['cap2', 1, 4], ['sling', 1, 4], ['bolts', 1, 8], ['planks', 1, 6], ['tape', 1, 6], ['hose', 1, 4], ['field', 2, 3], ['plate3', 2, 3], ['wires', 2, 4], ['lamp', 2, 3], ['helm3', 3, 2], ['battery', 3, 2], ['fuel', 3, 2], ['heavy4', 3, 1], ['hauler', 3, 1]],
  },
  fixer: {
    name: 'Wren', job: 'Fixer', about: 'Buys anything. Sells what others won’t.', buys: ['valuable', 'trophy', 'gun', 'mod', 'armor', 'helmet', 'pack', 'material', 'medical'],
    stock: [['smokes', 1, 5], ['toolkit', 2, 2], ['circuit', 2, 2], ['drive', 3, 1], ['dossier', 3, 1]],
  },
};
export const RESTOCK_MINUTES = 30;
/** Share of an item's value a vendor pays. The specialist pays more than the fixer, who takes anything. */
export const PAYS = 0.46;
export const FIXER_PAYS = 0.38;
/** Vendors sell at a markup. */
export const MARKUP = 1.15;

/** Trust goes up with every second job done for that vendor. */
export const trustFrom = (jobsDone) => 1 + Math.floor(jobsDone / 1.5);
