// Isolates the Basic Cast in the debug sequence: while the free hand's trigger is held nothing else is judged, and
// the whole stretch is kept, because a flick that casts nothing leaves no attempt. The game knows nothing of this.
import { isPulled, rounded } from './attempts.js';

const BASIC = 'natural/basic';
const LONGEST = 1500; // frames, about 20 seconds; a longer stretch is kept in pieces

export class Isolation {
  // `save` stores records.
  constructor(save) { Object.assign(this, { save, active: false, frames: [], count: 0 }); }

  // Says whether this frame is isolated. Returns the inputs for the recognizer: the mod itself blocks a Basic Cast
  // while that trigger is held.
  filter(inputs, { activity, goal }) {
    this.active = activity === 'debug' && goal?.id === BASIC && isPulled(inputs.offTrigger);
    return this.active ? { ...inputs, offTrigger: 0 } : inputs;
  }

  // Keeps a frame of the stretch, or stores the stretch when the trigger opens.
  add(frame, { rightHanded, source, context }) {
    if (!this.active) { this.store(); return; }
    this.about = { rightHanded, source, context };
    this.frames.push(frame);
    if (this.frames.length >= LONGEST) this.store();
  }

  store() {
    if (!this.frames.length) return;
    this.save({ type: 'stretch', id: `${Date.now().toString(36)}-s${(this.count += 1)}`, at: new Date().toISOString(), selected: BASIC, ...this.about, frames: this.frames.map(rounded) });
    this.frames = [];
  }
}
