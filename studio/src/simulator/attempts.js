// Cuts the live frames into attempts. An attempt keeps the movement, the selected
// gesture and what came out. What the player meant is only what the player says.
export const INTENT = { confirmed: 'confirmed', other: 'other', unconfirmed: 'unconfirmed' };

const BEFORE = 0.3;        // seconds kept before the button
const BUTTONLESS = 1.5;    // seconds kept of a movement without buttons
const LONGEST = 8;         // seconds
const SETTLE = 0.5;        // a spell may still come this long after the button
const MOVED = 5;           // cm

export class Attempts {
  // `onAttempt` gets every finished attempt; `save` stores records.
  constructor(save, onAttempt) {
    Object.assign(this, { save, onAttempt, count: 0 });
    this.clear();
  }

  clear() { Object.assign(this, { frames: [], time: 0, start: undefined, released: undefined, last: undefined, reason: undefined }); }

  add(frame) {
    this.time += frame.dt;
    this.frames.push({ time: this.time, frame });
    while (this.frames[0].time < this.time - LONGEST) this.frames.shift();
    const { wandTrigger, wandGrip, offGrip } = frame.inputs;
    const held = isPulled(wandTrigger) || wandGrip || offGrip;
    if (held && (this.start === undefined || this.released !== undefined)) {
      // A new press before the last one settled: that attempt gave nothing.
      if (this.released !== undefined) this.giveUp();
      Object.assign(this, { start: this.time - BEFORE, released: undefined, answered: false, reason: undefined });
    } else if (!held && this.start !== undefined) {
      this.released ??= this.time;
      if (this.time - this.released > SETTLE) { this.giveUp(); Object.assign(this, { start: undefined, released: undefined }); }
    }
  }

  // Nothing came out of the press.
  giveUp() { if (!this.answered && (this.reason || this.moved() >= MOVED)) this.finish({ miss: this.reason ?? 'no answer' }); }

  // The mod found no spell in a movement. While the button is held the hand may still draw one.
  reject(reason) {
    if (this.start !== undefined && this.released === undefined) this.reason = reason;
    else this.finish({ miss: reason });
  }

  // `result` is { cast } or { miss }. `seconds` are kept of a movement without buttons.
  // An attempt is `extra` when its press had already given something.
  finish(result, seconds = BUTTONLESS) {
    const from = Math.max(this.start ?? this.time - seconds, this.last ?? 0);
    const frames = this.frames.filter(({ time }) => time >= from).map(({ frame }) => frame);
    const extra = this.start !== undefined && this.answered;
    this.last = this.time;
    this.answered = true;
    this.reason = undefined;
    if (!frames.length) return undefined;
    const attempt = { id: `${Date.now().toString(36)}-${(this.count += 1)}`, result, frames, extra };
    this.onAttempt(attempt);
    return attempt;
  }

  moved() { return reach(this.frames.filter(({ time }) => time >= this.start).map(({ frame }) => frame)); }

  store(attempt, about) {
    const { id, result, frames } = attempt;
    this.save({ type: 'attempt', id, at: new Date().toISOString(), ...about, result, intent: INTENT.unconfirmed, frames: frames.map(rounded) });
  }

  // The only place where an attempt gets a meaning. A later answer replaces an earlier one.
  // `asked` is the gesture the question named.
  label(id, asked, meant) {
    this.save({ type: 'intent', id, at: new Date().toISOString(), intent: meant === asked ? INTENT.confirmed : INTENT.other, meant });
  }
}

export const isPulled = trigger => trigger > 0.6;

// Whether a trigger or grip is pressed, even halfway. A finger that only rests on a trigger holds nothing.
const RESTING = 0.3;
export function holdsSomething({ wandTrigger, offTrigger, wandGrip, offGrip }) {
  return wandGrip || offGrip || wandTrigger > RESTING || offTrigger > RESTING;
}

// How far either hand went from where it began, in centimetres. Turning the wrist counts as far as a point beside it moves.
export function reach(frames) {
  const BESIDE = 10; // cm
  const points = ({ location, direction, right }) => [location, ...[direction, right].map(axis => location.map((value, i) => value + BESIDE * axis[i]))];
  const of = hand => {
    const first = points(frames[0][hand]);
    return frames.flatMap(frame => points(frame[hand]).map((point, p) => Math.hypot(...point.map((value, i) => value - first[p][i]))));
  };
  return Math.max(0, ...of('left'), ...of('right'));
}

export const rounded = value => typeof value === 'number' ? Math.round(value * 1e4) / 1e4
  : Array.isArray(value) ? value.map(rounded)
    : value && typeof value === 'object' ? Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, rounded(inner)])) : value;
