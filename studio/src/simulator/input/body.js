// The wand at the waist, the book at the other hip and the potions on the chest.
// The mod's own zones say where the hands are; this follows what the grips do there.
import { control } from '../texts.js';

export const TASKS = [['stow', 'wand', 'Guarde a varinha'], ['draw', 'wand', 'Saque a varinha'], ['heal', 'heal', 'Pegue a poção de cura'],
  ['drink', 'drink', 'Beba a poção'], ['item', 'item', 'Pegue o item escolhido'], ['book', 'book', 'Abra o livro de feitiços']]
  .map(([event, id, title]) => ({ event, id, title, how: control(id).how, text: control(id).text }));
const MOUTH = 16; // cm

export class Body {
  constructor() { this.reset(); }

  // `drinksItem` says whether the chosen item is a potion.
  reset() { Object.assign(this, { stowed: false, drinksItem: false, holding: undefined, zones: [], leaving: false, grips: { wand: true, off: true } }); }

  // Returns what happened in this frame.
  step({ inputs, wand, off, head }, rightHanded) {
    const events = [];
    const pressed = { wand: inputs.wandGrip && !this.grips.wand, off: inputs.offGrip && !this.grips.off };
    const at = name => this.zones.includes(name);
    // Potions are taken with the left hand.
    const [leftName, left] = rightHanded ? ['off', off] : ['wand', wand];
    const leftGrip = inputs[`${leftName}Grip`];

    if (pressed.wand && at('wand')) {
      if (this.stowed) { this.stowed = false; events.push('draw'); } else this.leaving = true;
    }
    if (this.leaving && !inputs.wandGrip) {
      this.leaving = false;
      if (at('wand')) { this.stowed = true; events.push('stow'); }
    }
    if (pressed.off && at('book')) events.push('book');
    if (pressed[leftName] && !this.holding) {
      this.holding = at('heal') ? 'heal' : at('selected') ? 'item' : undefined;
      if (this.holding) events.push(this.holding);
    }
    if (this.holding && !leftGrip) { this.dropped = this.holding; this.holding = undefined; events.push('drop'); }
    if (this.holding === 'heal' && nearMouth(left.location, head)) { this.holding = undefined; events.push('drink'); }
    if (this.holding === 'item' && this.drinksItem && nearMouth(left.location, head)) { this.holding = undefined; events.push('sip'); }
    this.grips = { wand: inputs.wandGrip, off: inputs.offGrip };
    return events;
  }

  // The left hand took the item elsewhere, with a grip that is still held.
  hold(name) { this.holding = name; this.ignoreHeldGrips(); }

  ignoreHeldGrips() { this.grips = { wand: true, off: true }; }
}

function nearMouth(location, { location: eyes, direction }) {
  const mouth = [eyes[0] + 6 * direction[0], eyes[1] + 6 * direction[1], eyes[2] - 8];
  return Math.hypot(...mouth.map((value, i) => value - location[i])) < MOUTH;
}

// Where a zone is around a head, in the frame's own coordinates.
export function zonePlace(zone, side, head, yaw) {
  const [c, s] = [Math.cos(yaw), Math.sin(yaw)];
  const middle = name => (zone[`min${name}`] + zone[`max${name}`]) / 2;
  const [forward, right] = [middle('Forward') - 8, middle('Out') * side];
  return [head.location[0] + c * forward - s * right, head.location[1] + s * forward + c * right, head.location[2] - 10 + middle('Up')];
}
