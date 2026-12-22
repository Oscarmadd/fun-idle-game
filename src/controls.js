/** Keyboard and mouse during a raid. Holds what's down, and hands it to the raid each frame. */
const HELD = { KeyW: 'up', ArrowUp: 'up', KeyS: 'down', ArrowDown: 'down', KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', ShiftLeft: 'sprint', ShiftRight: 'sprint' };
const ORDERS = {
  KeyR: 'reload', KeyC: 'crouch', KeyE: 'use', KeyF: 'takeAll', KeyG: 'grenade', KeyQ: 'medkit', KeyX: 'bandage', Digit1: 'first', Digit2: 'second', KeyT: 'rounds', Tab: 'bag', KeyB: 'bag', KeyM: 'map', Escape: 'pause',
};
/** Shown in the pause menu. */
export const KEYS = [
  ['W A S D', 'Move'], ['Shift', 'Sprint'], ['C', 'Crouch or stand'], ['Mouse', 'Look and aim'], ['Left click', 'Fire'], ['Right click', 'Hold to aim'],
  ['R', 'Reload, or turn an item you’re dragging'], ['T', 'Switch type of round'], ['1  2', 'Weapons'], ['G', 'Throw a grenade at the crosshair'], ['Q', 'Use a medkit'], ['X', 'Use a bandage'],
  ['E', 'Search, open or close'], ['F', 'Take everything'], ['Tab', 'Backpack'], ['M', 'Map'], ['Wheel', 'Zoom'], ['Esc', 'Close a panel or pause'],
];

export class Controls {
  down = new Set();
  mouse = { x: innerWidth / 2, y: innerHeight / 2 };
  firing = false;
  aiming = false;
  clicked = false;

  /** `active()` says whether a raid is on, and `order(name)` runs a single press. */
  constructor(canvas, { active, order }) {
    window.addEventListener('keydown', (e) => {
      if (!active() || e.ctrlKey || e.metaKey || e.altKey) return;
      if (HELD[e.code]) this.down.add(HELD[e.code]);
      if (HELD[e.code] || ORDERS[e.code]) e.preventDefault();
      if (ORDERS[e.code] && !e.repeat) order(ORDERS[e.code]);
    });
    window.addEventListener('keyup', (e) => this.down.delete(HELD[e.code]));
    window.addEventListener('pointermove', (e) => { this.mouse = { x: e.clientX, y: e.clientY }; });
    // Mouse events, because pointer events only report the first button to go down.
    canvas.addEventListener('mousedown', (e) => {
      if (!active()) return;
      e.preventDefault();
      if (document.activeElement !== document.body) document.activeElement?.blur();
      window.focus();
      if (e.button === 0) this.firing = this.clicked = true;
      if (e.button === 2) this.aiming = true;
    });
    window.addEventListener('mouseup', (e) => {
      if (e.button === 0) this.firing = false;
      if (e.button === 2) this.aiming = false;
    });
    window.addEventListener('contextmenu', (e) => { if (active()) e.preventDefault(); });
    window.addEventListener('blur', () => this.release());
  }

  release() {
    this.down.clear();
    this.firing = this.aiming = this.clicked = false;
  }

  /** `busy` is when a panel is open: you can still walk, but not shoot or turn. */
  apply(raid, renderer, busy) {
    const { input } = raid;
    const on = (name) => Number(this.down.has(name));
    input.x = on('right') - on('left');
    input.y = on('down') - on('up');
    input.sprint = this.down.has('sprint');
    input.firing = this.firing && !busy;
    input.aiming = this.aiming && !busy;
    // A click just before the gun is ready still counts.
    if (this.clicked && !busy) input.pressed = 0.18;
    this.clicked = false;
    if (!busy) input.aim = renderer.toWorld(this.mouse);
  }
}
