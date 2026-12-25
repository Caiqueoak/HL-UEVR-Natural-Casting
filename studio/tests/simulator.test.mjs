import assert from 'node:assert/strict';
import { mkdtempSync, readdirSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import source from '../controls.json' with { type: 'json' };
import START from '../src/simulator/duel/equipped.json' with { type: 'json' };
import { createRecordings } from '../server/recordings.mjs';
import { Attempts } from '../src/simulator/attempts.js';
import { Body, TASKS } from '../src/simulator/input/body.js';
import { EFFECTS, effectOf } from '../src/simulator/room/effects.js';
import { itemAt, layout } from '../src/simulator/screens/menu.js';
import { pathInWords } from '../src/simulator/path-words.js';
import { PROPS, buildProp } from '../src/simulator/room/props.js';
import { useBaseLayer } from '../src/simulator/screens/headset.js';
import { words } from '../src/simulator/texts.js';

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

test('recordings are added line by line and nothing else is written', () => {
  const folder = mkdtempSync(join(tmpdir(), 'recordings-'));
  try {
    const recordings = createRecordings(folder);
    recordings.add({ type: 'attempt', id: 'a' });
    recordings.add({ type: 'intent', id: 'a', intent: 'confirmed' });
    recordings.add({ type: 'other', id: 'a' });
    recordings.add(undefined);
    const files = readdirSync(folder);
    assert.equal(files.length, 1);
    assert.deepEqual(readFileSync(join(folder, files[0]), 'utf8').trim().split('\n').map(line => JSON.parse(line).type), ['attempt', 'intent']);
  } finally { rmSync(folder, { recursive: true }); }
});

function bodyStep(body, { zones = [], rightHanded = true, mouth = false, ...inputs }) {
  body.zones = zones;
  const at = mouth ? [8, 0, 156] : [20, -20, 120];
  return body.step({ head: HEAD, wand: { location: at }, off: { location: at }, inputs: { ...NO_INPUT, ...inputs } }, rightHanded);
}

test('the wand is stowed on release at the waist and drawn on the grip', () => {
  const body = new Body();
  assert.deepEqual(bodyStep(body, { wandGrip: true, zones: ['wand'] }), []); // held since before the start
  bodyStep(body, {});
  assert.deepEqual(bodyStep(body, { wandGrip: true }), []);
  bodyStep(body, {});
  assert.deepEqual(bodyStep(body, { wandGrip: true, zones: ['wand'] }), []);
  assert.deepEqual(bodyStep(body, { zones: ['wand'] }), ['stow']);
  assert.deepEqual(bodyStep(body, { wandGrip: true, zones: ['wand'] }), ['draw']);
  assert.deepEqual(bodyStep(body, { zones: ['wand'] }), []);
  assert.equal(body.stowed, false);
});

test('a potion needs a grip on the chest and is drunk at the mouth', () => {
  const body = new Body();
  bodyStep(body, {});
  assert.deepEqual(bodyStep(body, { zones: ['heal'] }), []); // touching is not taking
  assert.deepEqual(bodyStep(body, { offGrip: true, zones: ['heal'] }), ['heal']);
  assert.deepEqual(bodyStep(body, { offGrip: true, mouth: true }), ['drink']);
  bodyStep(body, {});
  assert.deepEqual(bodyStep(body, { offGrip: true, zones: ['selected'] }), ['item']);
  assert.deepEqual(bodyStep(body, {}), ['drop']);
  assert.deepEqual(bodyStep(body, { offGrip: true, zones: ['book'] }), ['book']);
});

test('a left-handed player takes potions with the wand hand', () => {
  const body = new Body();
  bodyStep(body, { rightHanded: false });
  assert.deepEqual(bodyStep(body, { rightHanded: false, wandGrip: true, zones: ['heal'] }), ['heal']);
});

test('the chosen potion is drunk at the mouth, a plant is only let go', () => {
  const body = new Body();
  bodyStep(body, {});
  body.drinksItem = true;
  body.hold('item'); // from the wheel, with the grip still held
  assert.deepEqual(bodyStep(body, { offGrip: true, mouth: true }), ['sip']);
  bodyStep(body, {});
  body.drinksItem = false;
  body.hold('item');
  assert.deepEqual(bodyStep(body, { offGrip: true, mouth: true }), []);
  assert.deepEqual(bodyStep(body, {}), ['drop']);
  assert.equal(body.dropped, 'item');
});

test('the headset never gets a projection layer, which received no frames', () => {
  class Binding { createProjectionLayer() {} getSubImage() {} }
  useBaseLayer(Binding);
  assert.equal('createProjectionLayer' in Binding.prototype, false); // what three.js looks for
  assert.ok('getSubImage' in Binding.prototype);
  useBaseLayer(undefined); // a browser without layers
});

test('every task and gesture has its words in the list of controls', () => {
  for (const { how, text, title } of TASKS) assert.ok(how && text && title);
  for (const id of ['natural/Spell_Accio', 'natural/avada', 'slots/slot1', 'slots/compass', 'slots/avada']) {
    assert.notEqual(words({ id, title: '?', movement: '?', inputs: '?' }).text, '?', id);
  }
});

test('a path is told in words', () => {
  const line = (...corners) => corners.slice(1).flatMap((end, i) => Array.from({ length: 10 }, (_, k) => end.map((value, axis) => corners[i][axis] + (value - corners[i][axis]) * (k + 1) / 10)));
  assert.equal(pathInWords(line([0, 0, 0], [20, 0, 0])), 'para a frente 18 cm');
  assert.equal(pathInWords([[0, 0, 0], ...line([0, 0, 0], [0, 0, -15], [0, 0, 20])]), 'para baixo 15 cm, depois para cima 35 cm');
  assert.equal(pathInWords([[0, 0, 0], ...line([0, 0, 0], [0, 20, 20])]), 'para fora e para cima 28 cm');
  assert.match(pathInWords([[0, 0, 0], [1, 1, 0]]), /quase não saiu/);
});

test('menu buttons stay on the board, do not overlap and keep every gesture', () => {
  const gestures = Array.from({ length: 37 }, (_, i) => ({ id: `natural/${i}`, title: `${i}` }));
  const equipment = { sets: START, activeSet: 0, slot: [0, 1], spells: START.flat().map((id, i) => ({ id, title: `Feitiço ${i}` })) };
  for (const [page, activity] of [['main', 'target'], ['main', 'game'], ['which', 'game'], ['equip', 'game']]) {
    const items = layout({ page, activity, mode: 'natural', selected: 'natural/3', gestures, equipment, voice: false });
    for (const [i, a] of items.entries()) {
      assert.ok(a.x >= 0 && a.x + a.w <= 1500 && a.y + a.h <= 1100, `${page} ${a.id}`);
      assert.equal(itemAt(items, a.x + a.w / 2, a.y + a.h / 2), a);
      for (const b of items.slice(i + 1)) assert.ok(a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y, `${a.id} ${b.id}`);
    }
    if (page === 'equip') assert.equal(items.filter(({ id }) => id.startsWith('slot:')).length, 16);
    else assert.equal(items.filter(({ label }) => /^\d+$/.test(label)).length, 37);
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
      shield: nothing, sparks: nothing, scatter: nothing, pieces: nothing, extra: nothing, cloak: nothing };
    effect.before?.(tools);
    for (let t = 0; t <= effect.seconds; t += 0.1) {
      effect.run(t, tools);
      assert.ok([...prop.position.toArray(), ...prop.scale.toArray()].every(Number.isFinite), `${name} at ${t}`);
    }
  }
  assert.equal(effectOf('key:X'), EFFECTS.Tormentum);
  assert.equal(effectOf('button:Y'), EFFECTS.Protego);
  assert.equal(effectOf('key:1'), EFFECTS.PewPew);
});
