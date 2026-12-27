// The streak: every spell and command a number of times in a row. A miss starts the spell over, unless the streak
// only collects samples.
import { reach } from './attempts.js';

const MOST = 50;
const MOVED = 5; // cm; less is a trigger pulled without a movement
export const REPORTED = 'reported'; // the player says that a movement gave nothing

export class Streak {
  constructor({ needed = 5, collecting = false } = {}) { Object.assign(this, { usual: needed, collecting }); this.clear(); }

  clear() { Object.assign(this, { run: Date.now().toString(36), count: 0, results: {} }); }

  checkpoint() {
    const { run, usual, key, count, results } = this;
    return { run, usual, key, count, results };
  }

  resume({ run, usual, key, count, results }, tasks) {
    if (typeof run !== 'string' || !Number.isInteger(usual) || usual < 1 || usual > MOST || !results) return;
    const task = tasks.find(task => task.key === key);
    if (!task || !Number.isInteger(count) || count < 0 || count > (task.times ?? usual)) return;
    this.usual = usual;
    this.key = undefined;
    this.aim(key, { action: task.id, times: task.times, afterSpell: task.afterSpell, refuses: task.refuse });
    Object.assign(this, { run, count, results });
    return this.isDone(key) ? this.next(tasks.map(task => task.key)) ?? key : key;
  }

  setNeeded(value) {
    if (!Number.isFinite(value)) return;
    this.times = undefined;
    this.usual = Math.max(1, Math.min(MOST, Math.round(value)));
    this.count = 0;
  }

  get needed() { return this.times ?? this.usual; }

  // Another task starts from zero. Several tasks may ask for the same spell, the `action`. `times` is for a task that
  // needs another number than the rest, and with `afterSpell` another spell comes before each one. A task that
  // `refuses` asks for a movement that casts nothing.
  aim(key, { action = key, times, afterSpell = false, refuses = false } = {}) {
    if (key !== this.key) Object.assign(this, { key, action, times, afterSpell, refuses, spellCame: false, count: 0 });
  }

  // Judges an attempt at the current task: 'hit', 'done', 'miss' or 'ignored'. A `quiet` attempt was made where
  // nothing should come out.
  add(attempt, recognized, quiet = false) {
    const right = this.refuses ? !recognized : recognized === this.action;
    this.ignoredBecause = this.whyIgnored(attempt, recognized, right, quiet && !this.refuses);
    this.spellCame = Boolean(recognized) && recognized !== this.action;
    if (this.ignoredBecause) return 'ignored';
    const result = this.results[this.key] ??= { hits: 0, misses: 0, best: 0, done: false, instead: {} };
    if (quiet && !this.refuses) {
      result.misses += 1;
      result.instead[recognized] = (result.instead[recognized] ?? 0) + 1;
      return 'miss';
    }
    if (this.refuses && !attempt.extra) this.advance(result);
    if (!right) {
      const instead = recognized ?? attempt.result.miss;
      result.misses += 1;
      result.instead[instead] = (result.instead[instead] ?? 0) + 1;
      if (!this.refuses) {
        result.done = false; // something else came out right after the last one
        if (!this.collecting) this.count = 0;
      }
      return 'miss';
    }
    result.hits += 1;
    if (!this.refuses) this.advance(result);
    return result.done ? 'done' : 'hit';
  }

  advance(result) {
    this.count = Math.min(this.count + 1, this.needed);
    result.best = Math.max(result.best, this.count);
    result.done = this.count === this.needed;
  }

  // Not a failed spell: lost tracking, a trigger without a movement and what the player does after the last one.
  // A wrong spell always counts, also a second one from the press that completed the streak.
  whyIgnored({ result, frames, extra }, recognized, right, quiet) {
    if (quiet || (this.refuses && result.miss === REPORTED)) return recognized ? undefined : 'nothing was cast, as asked';
    if (this.count >= this.needed && !right && !extra) return 'the spell was already complete';
    if (result.miss === REPORTED) return undefined;
    if (this.afterSpell && recognized !== this.action) return 'this was the spell before it';
    if (this.afterSpell && !this.spellCame) return 'cast a spell first';
    if (recognized) return undefined;
    if (result.miss === 'tracking jump') return 'the tracking of the hand jumped';
    if (result.miss === 'context reset') return 'the movement was interrupted';
    return reach(frames) < MOVED ? 'the hand hardly moved' : undefined;
  }

  isDone(key) { return Boolean(this.results[key]?.done); }

  // The next task that is still missing, or nothing when all are done.
  next(keys) {
    const at = keys.indexOf(this.key);
    return [...keys.slice(at + 1), ...keys.slice(0, at + 1)].find(key => !this.isDone(key));
  }
}
