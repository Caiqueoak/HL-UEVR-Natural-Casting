// Records everything the hands do while the debug sequence asks for the Basic Cast, because a flick that casts nothing
// leaves no attempt. In the step that asks for it, holding the free hand's trigger also isolates the Basic Cast:
// nothing else is judged. The game knows nothing of this.
import { isPulled, rounded } from './attempts.js';

const BASIC = 'natural/basic';
const LONGEST = 1500; // frames, about 20 seconds; a longer stretch is kept in pieces

export class Isolation {
  // `save` stores records.
  constructor(save) { Object.assign(this, { save, active: false, frames: [], count: 0 }); }

  // Says whether this frame is isolated. Returns the inputs for the recognizer: the mod itself blocks a Basic Cast
  // while that trigger is held.
  filter(inputs, goal) {
    this.active = Boolean(goal?.isolated) && isPulled(inputs.offTrigger);
    return this.active ? { ...inputs, offTrigger: 0 } : inputs;
  }

  // Keeps a frame of the stretch, or stores the stretch when the test ends or changes.
  add(frame, { rightHanded, source, activity, context, goal }) {
    const wanted = activity === 'debug' && goal?.id === BASIC;
    if (!wanted || goal.step !== this.about?.step || this.active !== this.about.isolated || this.frames.length >= LONGEST) this.store();
    if (!wanted) return;
    this.about = { step: goal.step, isolated: this.active, rightHanded, source, context };
    this.frames.push(frame);
  }

  store() {
    if (!this.frames.length) return;
    this.save({ type: 'stretch', id: `${Date.now().toString(36)}-s${(this.count += 1)}`, at: new Date().toISOString(), selected: BASIC, ...this.about, frames: this.frames.map(rounded) });
    this.frames = [];
  }
}
