// What came out of each movement and what the player meant by it.
import { Attempts } from './attempts.js';
import { seenFromHead } from './input/poses.js';
import { pathInWords } from './path-words.js';
import { REPORTED } from './streak.js';
import { words } from './texts.js';

const MISSES = {
  'no match': 'O movimento não lembra nenhum feitiço.', ambiguous: 'Ficou entre dois feitiços.', short: 'Movimento curto demais.',
  'tracking jump': 'O rastreamento da mão saltou.', 'trigger released before completion': 'O gatilho foi solto cedo demais.',
  'context reset': 'Movimento interrompido.', 'no answer': 'Nada reconhecido.', [REPORTED]: 'Você avisou que nada saiu.',
};
const NOTHING = 'Nada saiu';
const HISTORY = 8;

export class Review {
  // `judge` counts an attempt of the streak and returns { verdict, streak, text, tone }.
  // `situation` tells what the player was doing: { mode, rightHanded, source, activity, context, selected, gesture, gestures }.
  constructor({ save, situation, judge, show, onChange }) {
    Object.assign(this, { situation, judge, show, onChange, history: [] });
    this.attempts = new Attempts(save, attempt => this.review(attempt));
    this.reset();
  }

  reset() { Object.assign(this, { question: undefined, detail: [], tries: 0, hits: 0 }); }

  // The gesture an output of the adapter belongs to.
  gestureOf(output) {
    const { gestures, mode } = this.situation();
    return gestures.find(gesture => gesture.mode === mode && gesture.expected === output);
  }

  titleOf(id) { return this.situation().gestures.find(gesture => gesture.id === id)?.title ?? id; }

  // Stores a finished attempt, shows it and asks what the player meant.
  review(attempt) {
    const { mode, rightHanded, source, activity, context, selected } = this.situation();
    const { cast } = attempt.result, recognized = cast ? this.gestureOf(cast)?.id ?? cast : null;
    const about = { mode, rightHanded, source, activity, context, selected, recognized };
    if (activity === 'streak') { this.reviewStreak(attempt, about); return; }
    this.attempts.store(attempt, about);
    if (activity === 'body') return;
    this.count(attempt.id, selected, recognized);
    this.explain(attempt, selected, recognized);
    // Without an answer the attempt stays unconfirmed; the meaning is never guessed.
    this.question = { id: attempt.id, asked: selected ?? recognized };
    this.onChange();
  }

  // The streak names the spell to do, so nothing is asked afterwards.
  reviewStreak(attempt, about) {
    const { verdict, streak, text, tone } = this.judge(attempt, about.recognized);
    this.attempts.store(attempt, { ...about, streak });
    if (verdict === 'ignored') return;
    this.count(attempt.id, about.selected, about.recognized);
    this.explain(attempt, about.selected, about.recognized);
    this.show(text, tone);
    this.onChange();
  }

  count(id, selected, recognized) {
    const hit = recognized !== null && recognized === selected;
    this.tries += 1;
    this.hits += hit;
    this.remember({ id, text: recognized ? this.titleOf(recognized) : NOTHING, className: hit ? 'good' : recognized ? '' : 'quiet' });
  }

  remember(entry) { this.history = [entry, ...this.history].slice(0, HISTORY); }

  // Says what the hand did and, when it was not the chosen spell, what that spell needs.
  explain(attempt, selected, recognized) {
    const right = recognized !== null && (selected === null || recognized === selected);
    this.detail = [
      ...(recognized ? [] : [{ text: MISSES[attempt.result.miss] ?? attempt.result.miss, tone: 'bad' }]),
      { text: `Você fez: ${this.pathOf(attempt)}.` },
      ...(right || selected === null ? [] : [{ text: `${this.titleOf(selected)} pede: ${words(this.situation().gesture).text}` }]),
    ];
    if (recognized) this.show(this.titleOf(recognized), right ? 'hit' : 'other');
    else this.show(NOTHING, 'nothing');
  }

  // What came out instead of the spell, for the streak's summary.
  nameOf(outcome) { return MISSES[outcome] ?? this.titleOf(outcome); }

  pathOf({ frames }) {
    const { activity, gesture, rightHanded } = this.situation();
    const probe = ['target', 'streak'].includes(activity) && gesture.probe === 'off' ? 'off' : 'wand';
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
