// What came out of each movement and what the player meant by it.
import { Attempts, isPulled } from './attempts.js';
import { seenFromHead } from './input/poses.js';
import { pathInWords } from './path-words.js';
import { REPORTED } from './streak.js';
import { outputTitle } from './texts.js';

const MISSES = {
  'no match': 'O movimento não lembra nenhum feitiço.', ambiguous: 'Ficou entre dois feitiços.', short: 'Movimento curto demais.',
  'tracking jump': 'O rastreamento da mão saltou.',
  'context reset': 'Movimento interrompido.', 'no answer': 'Nada reconhecido.', [REPORTED]: 'Você avisou que nada saiu.',
};
const NOTHING = 'Nada saiu';
const ONLY_GRIPS = 'Você apertou o gatilho. Use só os grips: os botões de lado, embaixo dos dedos médios.';
const HISTORY = 8;

const pulledTrigger = ({ frames }) => frames.some(({ inputs }) => isPulled(inputs.wandTrigger) || isPulled(inputs.offTrigger));

export class Review {
  // `judge` counts an attempt of the streak and returns { verdict, streak, text, tone }.
  // `situation` tells what the player was doing: { mode, rightHanded, source, activity, context, goal, movement, items }. `goal` is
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
    const { mode, rightHanded, source, activity, context, goal, movement } = this.situation(), selected = goal?.id ?? null;
    const { cast } = attempt.result, recognized = cast ? this.itemOf(cast)?.id ?? cast : null;
    const about = { mode, rightHanded, source, activity, context, selected, movement, recognized };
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
    const { verdict, streak, text, tone } = this.judge(attempt, about.recognized);
    this.attempts.store(attempt, { ...about, streak });
    // What does not count is still explained; otherwise the simulator looks stuck.
    if (verdict !== 'ignored') {
      this.list(attempt.id, about.recognized, verdict !== 'miss');
      this.explain(attempt, about.recognized);
    }
    this.show(text, tone);
    this.onChange();
  }

  list(id, recognized, right) {
    this.remember({ id, text: recognized ? this.titleOf(recognized) : NOTHING, className: right ? 'good' : recognized ? '' : 'quiet' });
  }

  remember(entry) { this.history = [entry, ...this.history].slice(0, HISTORY); }

  // Says what the hand did and, when it was not what was asked for, what that needs.
  explain(attempt, recognized) {
    const { goal } = this.situation(), right = recognized !== null && (!goal || recognized === goal.id);
    this.detail = [
      ...(recognized ? [] : [{ text: MISSES[attempt.result.miss] ?? attempt.result.miss, tone: 'bad' }]),
      ...(!right && goal?.onlyGrips && pulledTrigger(attempt) ? [{ text: ONLY_GRIPS, tone: 'bad' }] : []),
      ...(goal && !goal.probe ? [] : [{ text: `Você fez: ${this.pathOf(attempt)}.` }]), // a command has no path
      ...(right || !goal ? [] : [{ text: `${goal.title} pede: ${goal.text}` }]),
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
    return asked ? `Você queria ${this.titleOf(asked)}?` : 'Qual feitiço você queria?';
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
