import { h } from './dom.js';
import { ITEMS } from './items.js';

/**
 * Dragging item tiles between grids and slots with a mouse. `drop(item, to)` runs
 * at the end, where `to` is `{ grid, x, y, rot }`, `{ slot }`, or null for
 * anywhere else. It has to redraw the tiles.
 */
export class Dragger {
  held = null;
  /** True just after a drag, so the click that ends it isn't taken as a click on the item. */
  moved = false;

  constructor(drop) {
    window.addEventListener('keydown', (e) => { if (this.held && e.code === 'KeyR') this.#turn(); });
    this.drop = drop;
  }

  start(e, item, cell) {
    if (e.pointerType !== 'mouse' || e.button !== 0) return;
    this.moved = false;
    const from = e.currentTarget;
    const box = from.getBoundingClientRect();
    cell ??= from.parentElement.getBoundingClientRect().width / Number(from.parentElement.style.getPropertyValue('--cols'));
    const start = { x: e.clientX, y: e.clientY };
    const move = (ev) => {
      if (!this.held && Math.hypot(ev.clientX - start.x, ev.clientY - start.y) < 6) return;
      if (!this.held) {
        const ghost = h('div', { class: 'ghost', style: { '--cell': `${cell}px` } }, from.cloneNode(true));
        // Worn things are shown at their own size, and shrink to grid size once picked up.
        const worn = !from.classList.contains('item');
        if (worn) ghost.replaceChildren(h('div', { class: 'item' }, h('img', { src: from.querySelector('img').src, style: { '--iw': ITEMS[item.id].size[0], '--ih': ITEMS[item.id].size[1] } })));
        document.body.append(ghost);
        from.classList.add('lifted');
        this.held = { item, ghost, cell, rot: Boolean(item.rot) && !worn, grab: worn ? { x: cell / 2, y: cell / 2 } : { x: start.x - box.left, y: start.y - box.top } };
      }
      this.held.at = { x: ev.clientX, y: ev.clientY };
      this.#show();
    };
    const end = () => {
      window.removeEventListener('pointermove', move);
      window.removeEventListener('pointerup', end);
      if (!this.held) return;
      const { ghost, at, rot, grab } = this.held;
      this.cancel();
      this.moved = true;
      setTimeout(() => { this.moved = false; });
      ghost.remove();
      const under = document.elementFromPoint(at.x, at.y);
      const grid = under?.closest('[data-grid]');
      const slot = under?.closest('[data-slot]')?.dataset.slot;
      const b = grid?.getBoundingClientRect();
      this.drop(item, grid ? { grid: grid.dataset.grid, x: Math.round((at.x - grab.x - b.left) / cell), y: Math.round((at.y - grab.y - b.top) / cell), rot } : slot ? { slot } : null, under);
    };
    window.addEventListener('pointermove', move);
    window.addEventListener('pointerup', end);
  }

  cancel() {
    this.held?.ghost.remove();
    this.held = null;
    for (const el of document.querySelectorAll('.lifted')) el.classList.remove('lifted');
  }

  #turn() {
    const { held } = this;
    held.rot = !held.rot;
    held.grab = { x: held.cell / 2, y: held.cell / 2 };
    this.#show();
  }

  #show() {
    const { ghost, at, grab, rot, item } = this.held;
    const el = ghost.firstChild;
    const [w, ht] = rot ? [...ITEMS[item.id].size].reverse() : ITEMS[item.id].size;
    for (const [k, v] of Object.entries({ '--w': w, '--h': ht, '--x': 0, '--y': 0 })) el.style.setProperty(k, v);
    el.querySelector('img').classList.toggle('turned', rot);
    ghost.style.transform = `translate(${at.x - grab.x}px, ${at.y - grab.y}px)`;
  }
}
