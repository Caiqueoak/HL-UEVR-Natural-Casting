// Moves the hands with mouse and keyboard, starting from the selected gesture.
import { controllerFromHand, handFromController } from './poses.js';

const CM_PER_PIXEL = 0.06;
const DEGREES_PER_PIXEL = 0.3, ROLL_PER_SECOND = 260;
const SMOOTHING = 0.04; // seconds; a hand does not jump the way a mouse does
const LEAN = 16; // cm the head moves aside with J or L
const LIMITS = { x: [2, 75], outward: [-45, 70], z: [-80, 50], pitch: [-88, 88], yaw: [-150, 150], roll: [-180, 180] };

export const MOUSE_HELP = [
  ['Mouse', 'Up, down and sideways'], ['Shift + mouse', 'Forward and back'], ['Right button + mouse', 'Tilts the tip'],
  ['Q / E', 'Turns the palm'], ['Left button', 'Wand trigger'], ['G / H', 'Grip of the wand / of the free hand'], ['F', 'Trigger of the free hand'], ['Arrows', 'Left stick'], ['I / K', 'Right stick up / down'], ['V / N', 'Clicks the left / right stick'], ['1 / 2', 'A / B buttons'], ['J / L', 'Leans the body left / right'],
  ['Hold C', 'Moves the free hand'], ['Hold B', 'Moves both hands'], ['R', 'Back to the starting pose'], ['Y', 'It was that spell'], ['Esc', 'Releases the mouse'],
];

export class MouseInput {
  constructor(surface, onChange) {
    this.surface = surface;
    this.onChange = onChange;
    this.engaged = false;
    this.keys = new Set();
    this.buttons = new Set();
    const listen = (target, name, handler) => target.addEventListener(name, event => { if (this.engaged) handler(event); });
    listen(document, 'mousemove', event => this.move(event.movementX, event.movementY));
    listen(document, 'mousedown', event => this.buttons.add(event.button));
    listen(document, 'mouseup', event => this.buttons.delete(event.button));
    listen(document, 'contextmenu', event => event.preventDefault());
    listen(document, 'keydown', event => {
      event.preventDefault();
      if (event.code === 'Escape') this.release();
      if (event.code === 'KeyR') this.reset();
      this.keys.add(event.code);
    });
    listen(document, 'keyup', event => this.keys.delete(event.code));
    document.addEventListener('pointerlockchange', () => { if (!document.pointerLockElement) this.release(); });
    addEventListener('blur', () => this.release());
  }

  // Pointer lock only keeps the cursor from leaving the scene; the hands also
  // follow the mouse where the browser refuses it.
  engage() {
    this.engaged = true;
    this.surface.requestPointerLock()?.catch?.(() => {});
    this.onChange();
  }

  release() {
    if (!this.engaged) return;
    this.engaged = false;
    this.keys.clear();
    this.buttons.clear();
    if (document.pointerLockElement) document.exitPointerLock();
    this.onChange();
  }

  startFrom(frame, head, rightHanded) {
    this.head = head;
    this.rightHanded = rightHanded;
    this.first = {
      wand: handFromController(frame.wand, head, rightHanded),
      off: handFromController(frame.off, head, !rightHanded),
    };
    this.reset();
  }

  reset() {
    this.lean = 0;
    this.target = { wand: { ...this.first.wand }, off: { ...this.first.off } };
    this.shown = { wand: { ...this.first.wand }, off: { ...this.first.off } };
  }

  get moving() { return this.keys.has('KeyB') ? ['wand', 'off'] : this.keys.has('KeyC') ? ['off'] : ['wand']; }

  move(right, down) {
    for (const name of this.moving) {
      const outward = (name === 'wand') === this.rightHanded ? right : -right;
      if (this.buttons.has(2)) this.change(name, { yaw: outward * DEGREES_PER_PIXEL, pitch: -down * DEGREES_PER_PIXEL });
      else this.change(name, { outward: outward * CM_PER_PIXEL, [this.shift ? 'x' : 'z']: -down * CM_PER_PIXEL });
    }
  }

  get shift() { return this.keys.has('ShiftLeft') || this.keys.has('ShiftRight'); }

  change(name, amounts) {
    const hand = this.target[name];
    for (const [key, amount] of Object.entries(amounts)) {
      const [low, high] = LIMITS[key];
      hand[key] = Math.min(high, Math.max(low, hand[key] + amount));
    }
  }

  // The pose after `dt` seconds, in the frame format of the references.
  frame(dt) {
    const turn = (this.keys.has('KeyE') - this.keys.has('KeyQ')) * ROLL_PER_SECOND * dt;
    if (turn) for (const name of this.moving) this.change(name, { roll: turn });
    const share = 1 - Math.exp(-dt / SMOOTHING);
    for (const name of ['wand', 'off']) {
      for (const key of Object.keys(LIMITS)) this.shown[name][key] += (this.target[name][key] - this.shown[name][key]) * share;
    }
    const held = code => this.keys.has(code);
    this.lean += ((held('KeyL') - held('KeyJ')) * LEAN - this.lean) * share;
    const [x, y, z] = this.head;
    return {
      wand: controllerFromHand(this.shown.wand, this.head, this.rightHanded),
      off: controllerFromHand(this.shown.off, this.head, !this.rightHanded),
      head: { location: [x, y + this.lean, z], direction: [1, 0, 0] },
      tracked: true,
      inputs: {
        wandTrigger: this.buttons.has(0), offTrigger: held('KeyF'), wandGrip: held('KeyG'), offGrip: held('KeyH'),
        leftStick: [held('ArrowRight') - held('ArrowLeft'), held('ArrowUp') - held('ArrowDown')], rightStick: [0, held('KeyI') - held('KeyK')],
        leftStickClick: held('KeyV'), rightStickClick: held('KeyN'), a: held('Digit1'), b: held('Digit2'),
      },
    };
  }
}
