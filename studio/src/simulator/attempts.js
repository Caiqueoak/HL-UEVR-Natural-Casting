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

  clear() { Object.assign(this, { frames: [], time: 0, start: undefined, released: undefined, last: undefined, castHeld: false }); }

  add(frame) {
    this.time += frame.dt;
    this.frames.push({ time: this.time, frame });
    while (this.frames[0].time < this.time - LONGEST) this.frames.shift();
    const { wandTrigger, wandGrip, offGrip } = frame.inputs;
    const held = wandTrigger > 0.6 || wandGrip || offGrip;
    if (held && (this.start === undefined || this.released !== undefined)) {
      // A new press before the last one settled: that attempt gave nothing.
      if (this.released !== undefined) this.giveUp();
      Object.assign(this, { start: this.time - BEFORE, released: undefined, answered: false, castHeld: false });
    } else if (!held && this.start !== undefined) {
      this.released ??= this.time;
      if (this.time - this.released > SETTLE) { this.giveUp(); Object.assign(this, { start: undefined, released: undefined }); }
    }
  }

  giveUp() { if (!this.answered && this.moved() >= MOVED) this.finish({ miss: 'no answer' }); }

  // `result` is { cast } or { miss }. `seconds` are kept of a movement without buttons.
  // `afterCast` says that a spell had already come out during the same press.
  finish(result, seconds = BUTTONLESS) {
    const from = Math.max(this.start ?? this.time - seconds, this.last ?? 0), afterCast = this.start !== undefined && this.castHeld;
    const frames = this.frames.filter(({ time }) => time >= from).map(({ frame }) => frame);
    this.last = this.time;
    this.answered = true;
    this.castHeld ||= Boolean(result.cast);
    if (!frames.length) return undefined;
    const attempt = { id: `${Date.now().toString(36)}-${(this.count += 1)}`, result, frames, afterCast };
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

// How far either hand went from where it began, in centimetres.
export function reach(frames) {
  const of = hand => frames.map(frame => Math.hypot(...frame[hand].location.map((value, i) => value - frames[0][hand].location[i])));
  return Math.max(0, ...of('left'), ...of('right'));
}

const rounded = value => typeof value === 'number' ? Math.round(value * 1e4) / 1e4
  : Array.isArray(value) ? value.map(rounded)
    : value && typeof value === 'object' ? Object.fromEntries(Object.entries(value).map(([key, inner]) => [key, rounded(inner)])) : value;
