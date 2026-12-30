import assert from 'node:assert/strict';
import { Vector3 } from 'three';
import { WandReady } from '../src/simulator/room/wand-ready.js';
import { RideLog } from '../src/simulator/ride-log.js';
import { flown, rideStatus } from '../src/simulator/room/rides.js';
import { buildBroom, buildGraphorn, buildHippogriff, gaitOf } from '../src/simulator/room/mounts.js';
import { mkdtempSync, readdirSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import source from '../controls.json' with { type: 'json' };
import { createRecordings } from '../server/recordings.mjs';
import { Attempts, holdsSomething, reach } from '../src/simulator/attempts.js';
import { EFFECTS, effectOf } from '../src/simulator/room/effects.js';
import { KINDS } from '../src/simulator/room/particles.js';
import { itemAt, layout } from '../src/simulator/screens/menu.js';
import { pathInWords } from '../src/simulator/path-words.js';
import { PROPS, buildProp } from '../src/simulator/room/props.js';
import { useBaseLayer, watchXR } from '../src/simulator/screens/headset.js';
import { Review } from '../src/simulator/review.js';
import { Isolation } from '../src/simulator/isolation.js';
import { REPORTED, Streak } from '../src/simulator/streak.js';
import { assignment, streakSummary, wandWarning } from '../src/simulator/screens/briefing.js';
import { RideCoach } from '../src/simulator/ride-coach.js';
import { COMMANDS, forHands, outputTitle, words } from '../src/simulator/texts.js';

const HEAD = { location: [0, 0, 165], direction: [1, 0, 0] };
const NO_INPUT = { wandTrigger: 0, offTrigger: 0, wandGrip: false, offGrip: false };
const frame = (x, inputs = {}) => ({
  dt: 0.02, tracked: true, head: HEAD, inputs: { ...NO_INPUT, ...inputs },
  right: { location: [x, 20, 130], direction: [1, 0, 0], right: [0, 1, 0] }, left: { location: [27, -20, 123], direction: [1, 0, 0], right: [0, 1, 0] },
});

function recorder() {
  const saved = [], finished = [];
  const attempts = new Attempts(record => saved.push(record), attempt => finished.push(attempt));
  const run = (count, x, inputs) => { for (let i = 0; i < count; i++) attempts.add(frame(typeof x === 'function' ? x(i) : x, inputs)); };
  return { attempts, saved, finished, run };
}

test('an attempt holds the movement from just before the button and has no meaning yet', () => {
  const { attempts, saved, finished, run } = recorder();
  run(200, 30);
  run(25, i => 30 + i, { wandTrigger: 1 });
  attempts.finish({ cast: 'spell:Spell_Depulso' });
  assert.equal(finished.length, 1);
  assert.ok(Math.abs(finished[0].frames.length - 41) <= 1, `${finished[0].frames.length}`); // 0.3 s before the press
  attempts.store(finished[0], { selected: 'natural/Spell_Levioso', recognized: 'natural/Spell_Depulso' });
  assert.equal(saved[0].intent, 'unconfirmed');
  assert.equal(saved[0].selected, 'natural/Spell_Levioso');
});

test('only the answer of the player says what was meant', () => {
  const { attempts, saved } = recorder();
  attempts.label('a', 'natural/Spell_Levioso', 'natural/Spell_Levioso');
  attempts.label('b', 'natural/Spell_Levioso', 'natural/Spell_Depulso');
  attempts.label('c', null, 'natural/Spell_Accio');
  assert.deepEqual(saved.map(({ id, intent, meant }) => [id, intent, meant]), [
    ['a', 'confirmed', 'natural/Spell_Levioso'], ['b', 'other', 'natural/Spell_Depulso'], ['c', 'other', 'natural/Spell_Accio']]);
});

test('a movement that the mod did not answer is kept, a still hand is not', () => {
  const { finished, run } = recorder();
  run(20, 30, { wandTrigger: 1 });
  run(40, 30);
  assert.equal(finished.length, 0);
  run(20, i => 30 + i, { wandTrigger: 1 });
  run(40, 50);
  assert.deepEqual(finished.map(({ result }) => result), [{ miss: 'no answer' }]);
});

test('a movement without a spell counts only when the trigger opens', () => {
  const { attempts, finished, run } = recorder();
  run(10, 30, { wandTrigger: 1 });
  attempts.reject('no match');
  run(10, 35, { wandTrigger: 1 });
  assert.equal(finished.length, 0);
  attempts.finish({ cast: 'spell:Spell_Depulso' });
  run(40, 35);
  assert.deepEqual(finished.map(({ result }) => result), [{ cast: 'spell:Spell_Depulso' }]);
  run(10, 35, { wandTrigger: 1 });
  attempts.reject('no match');
  run(40, 35);
  assert.deepEqual(finished[1].result, { miss: 'no match' });
  attempts.reject('short'); // the answer to the release itself
  assert.deepEqual(finished[2].result, { miss: 'short' });
});

test('a turn of the wrist is a movement too', () => {
  const turned = frame(30);
  turned.right.right = [0, 0, 1];
  assert.ok(reach([frame(30), turned]) > 10);
  assert.equal(reach([frame(30), frame(30)]), 0);
});

test('the debug sequence says why it asks and an empty one says so', () => {
  assert.equal(assignment({ title: 'Lumos' }, ['new movement', 'is confused with Descendo']).why, 'Why: new movement; is confused with Descendo.');
  assert.equal(assignment({ title: 'Lumos' }).why, '');
  assert.match(streakSummary(new Streak(), [], name => name).finished.text, /Nothing changed/);
});

test('two spells with the trigger held do not share frames', () => {
  const { attempts, finished, run } = recorder();
  run(20, 30, { wandTrigger: 1 });
  attempts.finish({ cast: 'spell:a' });
  run(15, 31, { wandTrigger: 1 });
  attempts.finish({ cast: 'spell:b' });
  assert.deepEqual(finished.map(({ frames }) => frames.length), [20, 16]);
  run(100, 30);
  assert.equal(finished.length, 2);
});

const tried = (result, { moved = 20, extra = false } = {}) => ({ result, extra, frames: [frame(30), frame(30 + moved)] });

test('the streak wants the spell several times in a row and a miss starts over', () => {
  const streak = new Streak(), hit = () => streak.add(tried({ cast: 'x' }), 'a');
  streak.setNeeded(3);
  streak.aim('a');
  assert.deepEqual([hit(), hit(), streak.count], ['hit', 'hit', 2]);
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'miss');
  assert.equal(streak.count, 0);
  assert.deepEqual([hit(), hit(), hit()], ['hit', 'hit', 'done']);
  assert.deepEqual(streak.results.a, { hits: 5, misses: 1, best: 3, done: true, instead: { b: 1 } });
});

test('only real failures break the streak', () => {
  const streak = new Streak();
  streak.aim('a');
  streak.add(tried({ cast: 'x' }), 'a');
  assert.equal(streak.add(tried({ miss: 'short' }, { moved: 2 }), null), 'ignored');
  assert.equal(streak.add(tried({ miss: 'tracking jump' }), null), 'ignored');
  assert.equal(streak.count, 1);
  assert.equal(streak.add(tried({ miss: 'no match' }), null), 'miss');
  assert.equal(streak.add(tried({ miss: REPORTED }, { moved: 1 }), null), 'miss');
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'miss'); // an extra spell is a failure
});

test('the streak goes through every missing spell and starts another one from zero', () => {
  const streak = new Streak(), ids = ['a', 'b', 'c'];
  streak.setNeeded(1);
  streak.aim('b');
  streak.add(tried({ cast: 'x' }), 'b');
  assert.equal(streak.next(ids), 'c');
  streak.aim('c');
  assert.equal(streak.count, 0);
  streak.add(tried({ cast: 'x' }), 'c');
  assert.equal(streak.next(ids), 'a');
  streak.aim('a');
  streak.add(tried({ cast: 'x' }), 'b'); streak.add(tried({ cast: 'x' }), 'a');
  assert.equal(streak.next(ids), undefined);
  const summary = streakSummary(streak, ids.map(key => ({ key, title: key.toUpperCase() })), name => name);
  assert.match(summary.finished.text, /A: 1 right, 1 wrong \(1x b\)/);
});

test('the number of times stays between 1 and 50', () => {
  const streak = new Streak();
  assert.equal(streak.needed, 5);
  for (const [asked, needed] of [[0, 1], [99, 50], [7, 7], [NaN, 7]]) { streak.setNeeded(asked); assert.equal(streak.needed, needed); }
});

test('a streak that collects samples keeps its count after a miss, and a spell may need more', () => {
  const streak = new Streak({ needed: 2, collecting: true }), hit = () => streak.add(tried({ cast: 'x' }), 'a');
  streak.aim('a', { times: 3 });
  assert.equal(streak.needed, 3);
  hit();
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'miss');
  assert.deepEqual([hit(), hit()], ['hit', 'done']);
  assert.deepEqual([streak.results.a.hits, streak.results.a.misses], [3, 1]);
  streak.aim('b');
  assert.equal(streak.needed, 2);
});

test('a cast made where nothing should come out counts against the task and adds no sample', () => {
  const streak = new Streak({ needed: 2, collecting: true });
  streak.aim('a', { times: 2 });
  assert.equal(streak.add(tried({ cast: 'x' }), 'a', true), 'miss');
  assert.equal(streak.add(tried({ miss: 'no match' }), null, true), 'ignored');
  assert.deepEqual([streak.count, streak.results.a.hits, streak.results.a.misses], [0, 0, 1]);
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'hit');
});

test('where nothing should come out, only a movement reported as refused is still a wanted one', () => {
  const saved = [], judged = [], goal = { id: 'a', sends: ['x'], isolated: true };
  const review = new Review({
    save: record => saved.push(record), situation: () => ({ goal, unwanted: true, items: [goal] }), show: () => {}, onChange: () => {},
    judge: (attempt, recognized, quiet) => { judged.push(quiet); return { verdict: 'ignored' }; },
  });
  for (const result of [{ cast: 'x' }, { miss: REPORTED }]) review.review({ id: '1', result, frames: [] });
  assert.deepEqual(judged, [true, undefined]);
  assert.deepEqual(saved.map(record => record.quiet), [true, undefined]);
});

test('a cast that should not have come out is recorded and listed as an error', () => {
  const saved = [], streak = new Streak({ needed: 2, collecting: true }), goal = { id: 'a', title: 'A', sends: ['x'], isolated: true };
  streak.aim('a');
  const review = new Review({
    save: record => saved.push(record), situation: () => ({ goal, unwanted: true, items: [goal] }), show: () => {}, onChange: () => {},
    judge: (attempt, recognized, quiet) => { const verdict = streak.add(attempt, recognized, quiet); return { verdict, streak: { verdict } }; },
  });
  review.review({ id: '1', result: { cast: 'x' }, frames: [frame(30)] });
  assert.deepEqual([saved[0].quiet, saved[0].streak.verdict, saved[0].frames.length], [true, 'miss', 1]);
  assert.deepEqual(review.history[0], { id: '1', text: 'Error: A came out without LT', className: '' });
});

test('a task that refuses is met by a movement that casts nothing', () => {
  const streak = new Streak({ needed: 3, collecting: true });
  streak.aim('wrist', { action: 'a', refuses: true });
  assert.equal(streak.add(tried({ miss: 'no match' }), null, true), 'hit');
  assert.equal(streak.add(tried({ cast: 'x' }), 'a', true), 'miss', 'also the spell the task is named after');
  assert.equal(streak.add(tried({ miss: REPORTED }), null), 'ignored');
  assert.equal(streak.add(tried({ miss: 'no answer' }), null, true), 'done');
});

test('a refusal completes on a failed sample without counting extra casts as movements', () => {
  const streak = new Streak({ needed: 2, collecting: true });
  streak.aim('wrist', { action: 'a', refuses: true });
  assert.equal(streak.add(tried({ cast: 'x' }), 'a', true), 'miss');
  assert.equal(streak.count, 1);
  assert.equal(streak.add(tried({ cast: 'y' }, { extra: true }), 'b', true), 'miss');
  assert.equal(streak.count, 1);
  assert.equal(streak.add(tried({ miss: 'tracking jump' }), null, true), 'ignored');
  assert.equal(streak.add(tried({ cast: 'x' }), 'a', true), 'miss');
  assert.equal(streak.count, 2);
  assert.equal(streak.next(['wrist', 'throw']), 'throw');
  assert.deepEqual(streak.results.wrist.instead, { a: 2, b: 1 });
});

test('the free trigger isolates the Basic Cast only in its own step', () => {
  const isolation = new Isolation(() => {}), pulled = { ...NO_INPUT, offTrigger: 1 };
  for (const goal of [undefined, { id: 'natural/lumos' }, { id: 'natural/basic', step: 'no buttons' }]) {
    assert.equal(isolation.filter(pulled, goal), pulled, 'the mod sees the trigger as in the game');
    assert.equal(isolation.active, false);
  }
  const goal = { id: 'natural/basic', isolated: true };
  assert.equal(isolation.filter(pulled, goal).offTrigger, 0);
  assert.equal(isolation.active, true);
  assert.equal(isolation.filter(NO_INPUT, goal), NO_INPUT);
});

test('every movement of the Basic Cast steps is recorded, each step apart', () => {
  const saved = [], isolation = new Isolation(record => saved.push(record));
  const play = (count, activity, goal, offTrigger = 0) => {
    for (let i = 0; i < count; i++) {
      isolation.filter({ ...NO_INPUT, offTrigger }, goal);
      isolation.add(frame(30 + i), { activity, goal, rightHanded: true, source: 'quest', context: {} });
    }
  };
  const held = { id: 'natural/basic', step: 'held', isolated: true };
  play(3, 'streak', { id: 'natural/basic' });
  play(4, 'debug', held, 1);
  play(2, 'debug', held);
  play(5, 'debug', { id: 'natural/basic', step: 'no buttons' });
  play(1, 'debug', { id: 'natural/lumos' });
  assert.deepEqual(saved.map(({ type, step, isolated, frames }) => [type, step, isolated, frames.length]),
    [['stretch', 'held', true, 4], ['stretch', 'held', false, 2], ['stretch', 'no buttons', false, 5]]);
});

test('two steps for the same spell are counted apart, and the spell before a movement does not count', () => {
  const streak = new Streak({ needed: 1, collecting: true }), keys = ['a#one', 'a#two'];
  streak.aim('a#one', { action: 'a' });
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'done');
  assert.equal(streak.next(keys), 'a#two');
  streak.aim('a#two', { action: 'a', afterSpell: true });
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'ignored', 'no spell came before it');
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'ignored');
  assert.equal(streak.add(tried({ miss: REPORTED }), null), 'miss');
  assert.equal(streak.add(tried({ miss: 'no match' }), null), 'ignored');
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'ignored');
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'done');
  assert.equal(streak.next(keys), undefined);
  assert.deepEqual(Object.keys(streak.results), keys);
});

test('recordings are added line by line and nothing else is written', () => {
  const folder = mkdtempSync(join(tmpdir(), 'recordings-'));
  try {
    const recordings = createRecordings(folder);
    recordings.add({ type: 'attempt', id: 'a' });
    recordings.add({ type: 'intent', id: 'a', intent: 'confirmed' });
    recordings.add({ type: 'stretch', id: 's' });
    recordings.add({ type: 'other', id: 'a' });
    recordings.add(undefined);
    const files = readdirSync(folder);
    assert.equal(files.length, 1);
    assert.deepEqual(readFileSync(join(folder, files[0]), 'utf8').trim().split('\n').map(line => JSON.parse(line).type), ['attempt', 'intent', 'stretch']);
  } finally { rmSync(folder, { recursive: true }); }
});

test('every command says what reaches the game and how to do it', () => {
  assert.ok(COMMANDS.length >= 11);
  for (const { id, title, how, text, sends } of COMMANDS) assert.ok(title && how && text && sends.length, id);
  assert.equal(outputTitle('button:B'), 'Dodge');
  assert.equal(outputTitle('body:stow'), 'Wand stowed');
  assert.equal(outputTitle('button:RB'), 'Game button: RB'); // a grip that no movement took
});

test('a second spell from the last press takes the spell back, a new movement does not', () => {
  const streak = new Streak();
  streak.setNeeded(1);
  streak.aim('a');
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'done');
  assert.equal(streak.add(tried({ cast: 'x' }), 'a'), 'done');
  assert.equal(streak.count, 1);
  assert.equal(streak.add(tried({ cast: 'y' }), 'b'), 'ignored');
  assert.equal(streak.isDone('a'), true);
  assert.equal(streak.add(tried({ cast: 'y' }, { extra: true }), 'b'), 'miss');
  assert.equal(streak.isDone('a'), false);
});

test('an attempt knows that its press had already given something', () => {
  const { attempts, finished, run } = recorder();
  run(20, i => 30 + i, { wandTrigger: 1 });
  attempts.finish({ cast: 'x' });
  run(5, 40, { wandTrigger: 1 });
  attempts.finish({ cast: 'y' });
  run(40, 40);
  run(20, i => 30 + i, { wandTrigger: 1 });
  attempts.finish({ cast: 'z' });
  assert.deepEqual(finished.map(({ extra }) => extra), [false, true, false]);
});

test('a half pressed trigger still holds, a finger resting on it does not', () => {
  assert.ok(holdsSomething({ ...NO_INPUT, wandTrigger: 0.52 }));
  assert.ok(holdsSomething({ ...NO_INPUT, offGrip: true }));
  assert.ok(!holdsSomething({ ...NO_INPUT, wandTrigger: 0.1 }));
});

test('an attempt that does not count says why', () => {
  const streak = new Streak();
  streak.aim('a');
  streak.add(tried({ miss: 'short' }, { moved: 2 }), null);
  assert.equal(streak.ignoredBecause, 'the hand hardly moved');
  streak.add(tried({ cast: 'x' }), 'a');
  assert.equal(streak.ignoredBecause, undefined);
});

test('a wand that is put away is told before the player tries a spell', () => {
  assert.match(wandWarning(true, { id: 'natural/ancient' }), /wand is stowed/);
  assert.match(wandWarning(true, undefined), /wand is stowed/);
  assert.equal(wandWarning(true, { id: 'command/wand' }), '');
  assert.equal(wandWarning(false, { id: 'natural/ancient' }), '');
});

test('a trigger pulled for a spell of the grips is explained', () => {
  const explained = (id, inputs, cast) => {
    const goal = { id, probe: 'wand', sends: ['spell:right'], ...words({ id }) };
    const review = new Review({ save() {}, show() {}, onChange() {}, judge: () => ({ verdict: cast ? 'hit' : 'miss' }), situation: () => ({ goal, items: [goal], rightHanded: true }) });
    review.review({ id: 'a', result: cast ? { cast } : { miss: 'no match' }, frames: [frame(30, inputs), frame(50, inputs)] });
    return review.detail.some(({ text }) => text.includes('Use only the grips'));
  };
  const grips = { wandGrip: true, offGrip: true }, both = { ...grips, offTrigger: 1 };
  assert.ok(explained('natural/avada', both));
  assert.ok(!explained('natural/avada', grips));
  assert.ok(!explained('natural/avada', both, 'spell:right'));
  assert.ok(!explained('natural/Spell_Wingardium', { wandTrigger: 1, wandGrip: true }));
});

test('the headset never gets a projection layer, which received no frames', () => {
  class Binding { createProjectionLayer() {} getSubImage() {} }
  useBaseLayer(Binding);
  assert.equal('createProjectionLayer' in Binding.prototype, false); // what three.js looks for
  assert.ok('getSubImage' in Binding.prototype);
  useBaseLayer(undefined); // a browser without layers
});

test('every gesture has its words in the list of controls', () => {
  for (const id of ['natural/Spell_Accio', 'natural/avada', 'natural/compass']) {
    assert.notEqual(words({ id, title: '?', movement: '?', inputs: '?' }).text, '?', id);
  }
});

test('a path is told in words', () => {
  const line = (...corners) => corners.slice(1).flatMap((end, i) => Array.from({ length: 10 }, (_, k) => end.map((value, axis) => corners[i][axis] + (value - corners[i][axis]) * (k + 1) / 10)));
  assert.equal(pathInWords(line([0, 0, 0], [20, 0, 0])), 'forward 18 cm');
  assert.equal(pathInWords([[0, 0, 0], ...line([0, 0, 0], [0, 0, -15], [0, 0, 20])]), 'down 15 cm, then up 35 cm');
  assert.equal(pathInWords([[0, 0, 0], ...line([0, 0, 0], [0, 20, 20])]), 'outward and up 28 cm');
  assert.match(pathInWords([[0, 0, 0], [1, 1, 0]]), /hardly moved/);
});

test('menu buttons stay on the board, do not overlap and keep every gesture', () => {
  const items = Array.from({ length: 48 }, (_, i) => ({ id: `natural/${i}`, title: `${i}` }));
  for (const [page, activity] of [['main', 'streak'], ['main', 'debug'], ['main', 'free'], ['which', 'free']]) {
    const buttons = layout({ page, activity, selected: 'natural/3', items, voice: false, needed: 5, approvable: true });
    for (const [i, a] of buttons.entries()) {
      assert.ok(a.x >= 0 && a.x + a.w <= 1500 && a.y + a.h <= 1100, `${page} ${a.id}`);
      assert.equal(itemAt(buttons, a.x + a.w / 2, a.y + a.h / 2), a);
      for (const b of buttons.slice(i + 1)) assert.ok(a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y, `${a.id} ${b.id}`);
    }
    assert.equal(buttons.filter(({ label }) => /^\d+$/.test(label)).length, 48);
  }
});

test('every natural gesture acts on the room and every effect can run to its end', () => {
  const natural = [...Object.keys(source.spells), ...source.controls.map(({ gesture }) => gesture)].filter(id => id?.startsWith('natural/'));
  assert.ok(natural.length >= 35);
  for (const [name, effect] of Object.entries(EFFECTS)) {
    assert.ok(PROPS.includes(effect.prop), name);
    let prop = buildProp(effect.prop);
    const nothing = () => {};
    const tools = { get prop() { return prop; }, part: part => { const found = prop.getObjectByName(part); assert.ok(found, `${name}: ${part}`); return found; },
      become: other => { prop = buildProp(other); }, aim: () => [0, 1], tint: nothing, light: nothing, flash: nothing, beam: nothing, sky: nothing,
      shield: nothing, encase: nothing, sparks: nothing, scatter: nothing, pieces: nothing, extra: nothing, cloak: nothing };
    effect.before?.(tools);
    for (let t = 0; t <= effect.seconds; t += 0.1) {
      effect.run(t, tools);
      assert.ok([...prop.position.toArray(), ...prop.scale.toArray()].every(Number.isFinite), `${name} at ${t}`);
    }
  }
  assert.equal(effectOf('button:Y'), EFFECTS.Protego);
  assert.equal(effectOf('spell:Spell_PewPew'), EFFECTS.PewPew);
});

test('no two spells look the same in the room', () => {
  const looks = new Map();
  for (const [name, effect] of Object.entries(EFFECTS)) {
    const seen = new Set();
    let prop = buildProp(effect.prop);
    const note = tool => () => { seen.add(tool); };
    const tools = { get prop() { return prop; }, part: part => prop.getObjectByName(part), become: other => { seen.add('become'); prop = buildProp(other); },
      aim: () => { seen.add('aim'); return [0, 1]; }, sparks: (color, kind) => { assert.ok(KINDS.includes(kind), `${name}: ${kind}`); seen.add(`sparks:${kind}`); } };
    for (const tool of ['tint', 'light', 'flash', 'beam', 'sky', 'shield', 'scatter', 'pieces', 'extra', 'cloak', 'encase']) tools[tool] = note(tool);
    effect.before?.(tools);
    seen.clear();
    for (let t = 0; t <= effect.seconds; t += 0.02) effect.run(t, tools);
    const look = [...seen].sort().join(' ');
    looks.set(look, [...(looks.get(look) ?? []), name]);
  }
  assert.deepEqual([...looks].filter(([, names]) => names.length > 1), []);
});

test('the page draws the ride that the mod reports', () => {
  const ride = { mount: 'broom', height: 3, forward: 1, turn: 0, climb: 0, boost: false, held: 1, pace: 0, lean: 18 };
  const level = flown(ride, 1);
  assert.equal(flown({ ...ride, boost: true }, 1).speed, 2 * level.speed);
  assert.ok(flown({ ...ride, forward: -1 }, 1).moved < 0);
  assert.equal(level.height, 3);
  assert.match(rideStatus({ ...ride, forward: 0, held: 0 }, level), /grip the handle/);
  assert.match(rideStatus({ ...ride, held: 0, coasting: true }, level), /goes on by itself$/);
  assert.match(rideStatus({ ...ride, forward: -1 }, level), /lean 18 cm · braking/);
  assert.match(rideStatus({ ...ride, mount: 'graphorn', pace: 2 }, level), /pace 2/);
});

test('each mount moves as what it is doing and can be drawn so', () => {
  const ride = { mount: 'hippogriff', height: 0, forward: 0, turn: 0, climb: 0, boost: false };
  assert.equal(gaitOf(ride), 'standing');
  assert.equal(gaitOf({ ...ride, forward: 0.45 }), 'walking');
  assert.equal(gaitOf({ ...ride, forward: 1 }), 'galloping');
  assert.equal(gaitOf({ ...ride, height: 5 }), 'flying');
  assert.equal(gaitOf({ ...ride, height: 5, climb: -1 }), 'gliding');
  assert.equal(gaitOf({ ...ride, mount: 'broom' }), 'hovering');
  for (const build of [buildBroom, buildHippogriff, buildGraphorn]) {
    const model = build();
    for (const gait of ['standing', 'walking', 'galloping', 'hovering', 'flying', 'gliding']) {
      model.userData.pose({ time: 1.3, stride: 2.1, gait, climb: 1, air: gait === 'flying' ? 1 : 0 });
    }
    model.traverse(part => assert.ok([...part.position.toArray(), ...part.scale.toArray(), part.rotation.x].every(Number.isFinite)));
  }
});

test('a ride is recorded apart from the attempts, in chunks and when it ends', () => {
  const folder = mkdtempSync(join(tmpdir(), 'rides-'));
  const log = new RideLog(createRecordings(folder).add);
  const pose = { location: [0, 0, 0], direction: [1, 0, 0] };
  const frame = { dt: 0.2, head: pose, left: pose, right: pose, inputs: { offGrip: true, wandGrip: false } };
  for (let i = 0; i < 101; i++) log.add(frame, { mount: 'broom', lean: 4 }, true);
  log.store();
  const [day] = readdirSync(join(folder, 'rides'));
  const records = readFileSync(join(folder, 'rides', day), 'utf8').trim().split('\n').map(line => JSON.parse(line));
  assert.deepEqual(records.map(({ type, mount, samples }) => [type, mount, samples.length]), [['ride', 'broom', 100], ['ride', 'broom', 1]]);
  assert.deepEqual(readdirSync(folder), ['rides']);
  rmSync(folder, { recursive: true });
});


test('an XR frame error reports once and prevents more drawing', async () => {
  const session = Object.assign(new EventTarget(), { visibilityState: 'visible' });
  const failures = [], loop = watchXR(session, error => failures.push(error.message));
  loop.draw(() => { throw new Error('render failed'); });
  loop.draw(() => assert.fail('must not draw after failure'));
  loop.fail(new Error('context lost afterwards'));
  await Promise.resolve();
  assert.deepEqual(failures, ['render failed']);
});

test('XR frame timeout is suspended while the system obscures the app', async () => {
  const session = Object.assign(new EventTarget(), { visibilityState: 'visible-blurred' });
  const failures = [];
  let ended;
  const called = new Promise(resolve => { ended = resolve; });
  const loop = watchXR(session, error => { failures.push(error.message); ended(); }, 5);
  await new Promise(resolve => setTimeout(resolve, 15));
  assert.deepEqual(failures, []);
  session.visibilityState = 'visible';
  session.dispatchEvent(new Event('visibilitychange'));
  await called;
  assert.deepEqual(failures, ['The headset stopped sending frames.']);
  loop.close();
});

test('debug sequence resumes a refusal step and keeps prior results', () => {
  const tasks = [{ id: 'throw', key: 'throw' }, { id: 'throw', key: 'throw#wrist only', times: 3, refuse: true }];
  const results = { throw: { done: true }, 'throw#wrist only': { done: false, hits: 0, misses: 2, best: 2, instead: { other: 2 } } };
  const streak = new Streak({ collecting: true });
  assert.equal(streak.resume({ run: 'saved', usual: 10, key: 'throw#wrist only', count: 2, results }, tasks), 'throw#wrist only');
  assert.equal(streak.isDone('throw'), true);
  assert.equal(streak.add({ result: { miss: 'no match' }, frames: [frame(0), frame(10)] }, null), 'done');
  assert.equal(streak.checkpoint().count, 3);
  assert.equal(streak.run, 'saved');
  assert.equal(streak.results['throw#wrist only'].misses, 2);
});

test('every instruction begins with the hand and says what to press', () => {
  const says = /^(WAND HAND|FREE HAND|LEFT HAND|RIGHT HAND|EITHER HAND|BOTH HANDS|VOICE) · /;
  const outside = ['menuspells', 'calibrate', 'voice', 'controlmode', 'slotbuttons', 'dpad', 'cutscene']; // settings, not movements
  const shown = [...source.controls.filter(({ id }) => !outside.includes(id)), ...Object.values(source.rides), ...Object.keys(source.spells).map(id => words({ id }))];
  assert.deepEqual(shown.filter(({ how }) => !says.test(how)).map(({ title }) => title), []);
  assert.deepEqual([...source.controls, ...Object.values(source.spells)].filter(({ text }) => /\bas if\b|\blike a\b/.test(text)).map(({ title }) => title), []);
});

test('the player reads which hand is the wand hand', () => {
  const basic = { how: 'WAND HAND · NO BUTTONS', text: 'Not the free hand.' };
  assert.deepEqual(forHands(basic, true), { how: 'RIGHT HAND · NO BUTTONS', text: 'Not the left hand.' });
  assert.deepEqual(forHands(basic, false), { how: 'LEFT HAND · NO BUTTONS', text: 'Not the right hand.' });
});

test('the riding movements follow each other as the ride does them', () => {
  const still = { forward: 0, turn: 0, pace: 0 };
  const coach = new RideCoach([
    { id: 'push', mounts: ['graphorn'], achieves: { field: 'pace', least: 1 } }, { id: 'lean', mounts: ['broom'], achieves: { field: 'forward', least: 0.5 } },
    { id: 'turn', mounts: ['graphorn'], achieves: { field: 'turn', least: 0.5, either: true } }, { id: 'stop', mounts: ['graphorn'], achieves: { field: 'pace', most: 0 } },
    { id: 'off', mounts: ['graphorn'], achieves: null }]);
  coach.start('graphorn');
  assert.equal(coach.progress, '1 of 4');
  assert.equal(coach.follow(still), undefined);
  assert.equal(coach.follow({ ...still, pace: 1 }).id, 'push');
  assert.equal(coach.follow({ ...still, pace: 1 }), undefined);
  assert.equal(coach.follow({ ...still, pace: 1, turn: -0.7 }).id, 'turn', 'to either side');
  assert.equal(coach.follow(still), undefined, 'it stood already, so it did not stop');
  coach.follow({ ...still, pace: 1 });
  assert.equal(coach.follow(still).id, 'stop');
  assert.equal(coach.follow(still), undefined);
  assert.equal(coach.move.id, 'off');
  coach.step(1);
  assert.equal(coach.move.id, 'push');
  coach.aim('graphorn', 'stop');
  assert.equal(coach.move.id, 'stop', 'a debug step teaches one movement');
  assert.equal(coach.follow(still), undefined, 'it must walk before it stops');
  coach.follow({ ...still, pace: 1 });
  assert.equal(coach.follow(still).id, 'stop');
});

test('the wand shows a ring when a cooldown ends, and never for a basic cast', () => {
  const shown = output => {
    const ready = new WandReady({ add() {} }), seen = [];
    ready.cast(output);
    for (let i = 0; i < 50; i++) { ready.update(0.1, new Vector3(), new Vector3(0, 0, 1)); seen.push(ready.ring.visible); }
    return seen;
  };
  const spell = shown('spell:Spell_Accio');
  assert.equal(spell.slice(0, 28).includes(true), false, 'not while it cools down');
  assert.ok(spell.includes(true));
  assert.equal(spell.at(-1), false, 'and it goes away');
  assert.equal(shown('spell:Spell_PewPew').includes(true), false);
  assert.equal(shown('button:B').includes(true), false);
});
