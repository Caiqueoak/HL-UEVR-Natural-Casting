// What came out of each movement and what the player meant by it.
import { Attempts, isPulled } from './attempts.js';
import { seenFromHead } from './input/poses.js';
import { pathInWords } from './path-words.js';
import { REPORTED } from './streak.js';
import { outputTitle } from './texts.js';

const MISSES = {
  'no match': 'The movement resembles no spell.', ambiguous: 'It was between two spells.', short: 'The movement was too short.',
  'tracking jump': 'The tracking of the hand jumped.',
  'context reset': 'The movement was interrupted.', 'no answer': 'Nothing recognized.', [REPORTED]: 'You said that nothing came out.',
};
const NOTHING = 'Nothing came out';
const ONLY_GRIPS = 'You pulled the trigger. Use only the grips: the side buttons under your middle fingers.';
const HISTORY = 8;

const pulledTrigger = ({ frames }) => frames.some(({ inputs }) => isPulled(inputs.wandTrigger) || isPulled(inputs.offTrigger));

export class Review {
  // `judge` counts an attempt of the streak and returns { verdict, streak, text, tone }.
  // `situation` tells what the player was doing: { rightHanded, source, activity, context, goal, movement, items }. `goal` is
  // the spell or command asked for, if any, and `items` are all of them.
  constructor({ save, situation, judge, show, onChange }) {
    Object.assign(this, { situation, judge, show, onChange, history: [] });
    this.attempts = new Attempts(save, attempt => this.review(attempt));
    this.reset();
  }

  reset() { Object.assign(this, { question: undefined, detail: [] }); }

  // The spell or command an output of the adapter belongs to.
  itemOf(output) {
    const { goal, items } = this.situation(), gives = item => item?.sends.includes(output);
    return gives(goal) ? goal : items.find(gives);
  }

  titleOf(id) { return this.situation().items.find(item => item.id === id)?.title ?? outputTitle(id); }

  // Stores a finished attempt, shows it and asks what the player meant.
  review(attempt) {
    const { rightHanded, source, activity, context, goal, unwanted, movement } = this.situation(), selected = goal?.id ?? null;
    const { cast } = attempt.result, recognized = cast ? this.itemOf(cast)?.id ?? cast : null;
    // What the player reports as refused was meant, whatever the trigger says by now.
    const quiet = unwanted && attempt.result.miss !== REPORTED;
    const about = { rightHanded, source, activity, context, selected, step: goal?.step, movement, recognized, ...(quiet && { quiet }) };
    if (goal) { this.reviewStreak(attempt, about); return; }
    this.attempts.store(attempt, about);
    this.list(attempt.id, recognized, recognized !== null);
    this.explain(attempt, recognized);
    // Without an answer the attempt stays unconfirmed; the meaning is never guessed.
    this.question = { id: attempt.id, asked: recognized };
    this.onChange();
  }

  // The streak names the spell to do, so nothing is asked afterwards.
  reviewStreak(attempt, about) {
    const { verdict, streak, text, tone } = this.judge(attempt, about.recognized, about.quiet);
    this.attempts.store(attempt, { ...about, streak });
    // What does not count is still explained; otherwise the simulator looks stuck.
    if (verdict !== 'ignored') {
      const { goal } = this.situation(), error = about.quiet && verdict === 'miss';
      this.list(attempt.id, about.recognized, verdict !== 'miss', error && (goal.refuse ? '' : ' without LT'));
      // A refused movement that cast nothing has nothing to explain.
      if (goal.refuse && !about.recognized) this.detail = [];
      else this.explain(attempt, about.recognized, about.quiet);
    }
    this.show(text, tone);
    this.onChange();
  }

  // `error` ends the line of a cast that should not have come out; other lines only name what came.
  list(id, recognized, right, error) {
    const name = recognized ? this.titleOf(recognized) : NOTHING;
    this.remember({ id, text: typeof error === 'string' ? `Error: ${name} came out${error}` : name, className: right ? 'good' : recognized ? '' : 'quiet' });
  }

  remember(entry) { this.history = [entry, ...this.history].slice(0, HISTORY); }

  // Says what the hand did and, when it was not what was asked for, what that needs.
  explain(attempt, recognized, quiet) {
    const { goal } = this.situation(), right = recognized !== null && !quiet && (!goal || recognized === goal.id);
    this.detail = [
      ...(recognized ? [] : [{ text: MISSES[attempt.result.miss] ?? attempt.result.miss, tone: 'bad' }]),
      ...(!right && goal?.onlyGrips && pulledTrigger(attempt) ? [{ text: ONLY_GRIPS, tone: 'bad' }] : []),
      ...(goal && !goal.probe ? [] : [{ text: `You did: ${this.pathOf(attempt)}.` }]), // a command has no path
      ...(right || !goal ? [] : [{ text: `${goal.title} needs: ${goal.text}` }]),
    ];
    if (recognized) this.show(this.titleOf(recognized), right ? 'hit' : 'other');
    else this.show(NOTHING, 'nothing');
  }

  // What came out instead of the spell, for the streak's summary.
  nameOf(outcome) { return MISSES[outcome] ?? this.titleOf(outcome); }

  pathOf({ frames }) {
    const { goal, rightHanded } = this.situation();
    const probe = goal?.probe === 'off' ? 'off' : 'wand';
    const side = (probe === 'wand') === rightHanded ? 1 : -1, hand = side === 1 ? 'right' : 'left';
    return pathInWords(frames.map(frame => {
      const [x, y, z] = seenFromHead(frame[hand], frames[0].head, [0, 0, 0]).location;
      return [x, y * side, z];
    }));
  }

  get asking() {
    if (!this.question) return undefined;
    const { asked } = this.question;
    return asked ? `Did you want ${this.titleOf(asked)}?` : 'Which spell did you want?';
  }

  confirm() { this.answer(this.question?.asked); }

  answer(meant) {
    if (!this.question || !meant) return;
    const { id, asked } = this.question;
    this.attempts.label(id, asked, meant);
    const entry = this.history.find(item => item.id === id);
    if (entry) entry.meant = this.titleOf(meant);
    this.question = undefined;
    this.onChange();
  }
}
