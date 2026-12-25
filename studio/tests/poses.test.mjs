import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Vector3 } from 'three';
import { wrapped } from '../src/simulator/screens/board.js';
import { sceneFromRoom } from '../src/simulator/screens/headset.js';
import { controllerFromHand, controllerFromXR, handFromController, headAtBrow, headFacing, headFacingAtBrow, headFromXR, seenFromHead } from '../src/simulator/input/poses.js';
import { QuestInput } from '../src/simulator/input/quest.js';
import { toScene } from '../src/scene/space.js';

const near = (actual, expected) => actual.forEach((value, i) => assert.ok(Math.abs(value - expected[i]) < 1e-6, `${actual} is not ${expected}`));
const LEVEL = [0, 0, 0, 1];
const turnedLeft = [0, Math.SQRT1_2, 0, Math.SQRT1_2]; // 90 degrees about up

test('WebXR axes become UEVR axes', () => {
  const controller = controllerFromXR([0.2, 1.3, -0.4], LEVEL);
  near(controller.location, [40, 20, 130]);
  near(controller.direction, [1, 0, 0]);
  near(controller.right, [0, 1, 0]);
  near(controllerFromXR([0, 0, 0], turnedLeft).direction, [0, -1, 0]);
});

test('a level right controller has its palm toward the body', () => {
  const held = controllerFromHand({ x: 33, outward: 19, z: -34, pitch: 0, yaw: 0, roll: 0 }, [0, 0, 165], true);
  near(held.right, controllerFromXR([0, 0, 0], LEVEL).right);
  near(held.location, [33, 19, 131]);
});

test('hand angles survive the conversion for both hands', () => {
  const hand = { x: 30, outward: 18, z: -30, pitch: 35, yaw: -50, roll: 110 };
  for (const isRight of [true, false]) {
    const back = handFromController(controllerFromHand(hand, [0, 0, 165], isRight), [0, 0, 165], isRight);
    near(Object.keys(hand).map(key => back[key]), Object.values(hand));
  }
});

test('the brow pose gives a head that sees the controllers in front of it', () => {
  const head = headAtBrow(controllerFromXR([1, 1.6, 2], turnedLeft));
  const ahead = controllerFromXR([0.52, 1.6, 2], turnedLeft); // 48 cm in front of the grip at the brow
  const seen = seenFromHead(ahead, head, [0, 0, 165]);
  near(seen.location, [56, 0, 165]);
  near(seen.direction, [1, 0, 0]);
});

test('a controller pointing at the ceiling is not a brow pose', () => {
  assert.equal(headAtBrow({ location: [0, 0, 0], direction: [0, 0, 1] }), undefined);
});

test('the headset shows each hand where the player holds it', () => {
  const origin = [0, 0, 165];
  const anchor = headFromXR([1, 1.72, 2], turnedLeft);
  const { position, turn } = sceneFromRoom(anchor, origin);
  const held = [0.4, 1.4, 1.8];
  const shown = toScene(seenFromHead(controllerFromXR(held, LEVEL), anchor, origin).location);
  near(new Vector3(...held).applyAxisAngle(new Vector3(0, 1, 0), turn).add(position).toArray(), shown.toArray());
});

test('panel text wraps at words and keeps a word that is too long', () => {
  assert.deepEqual(wrapped('hold the right trigger', 9, text => text.length), ['hold the', 'right', 'trigger']);
  assert.deepEqual(wrapped('unbreakable', 4, text => text.length), ['unbreakable']);
});

test('a headset that faces the player gives a head that looks back at it', () => {
  // The headset at the origin looks along -z; the player stands 90 cm in front of it.
  const headset = headFromXR([0, 1.2, 0], LEVEL);
  const right = controllerFromXR([-0.2, 1.3, -0.6], [0, 1, 0, 0]), left = controllerFromXR([0.2, 1.3, -0.6], [0, 1, 0, 0]);
  const head = headFacing(headset, [right, left]);
  near(head.location, [90, 0, 168]);
  const seen = seenFromHead(right, head, [0, 0, 165]);
  near(seen.location, [30, 20, 127]); // in front and on the right, although the headset sees it on its left
  near(seen.direction, [1, 0, 0]);
  near(headFacingAtBrow(headset, controllerFromXR([0, 1.7, -0.8], LEVEL)).location, [88, 0, 170]);
  assert.equal(headFacing({ direction: [0.1, 0, -0.99] }, [right, left]), undefined);
});

function questFrames(input) {
  const pressed = { value: 1, pressed: true }, idle = { value: 0, pressed: false };
  const at = (x, y, z) => ({ transform: { position: { x, y, z }, orientation: { x: 0, y: 0, z: 0, w: 1 } } });
  return ({ stick = [0, 0], buttons = [], side: pushed, seconds = 0.1, eyes = [0, 1.7, 0] } = {}) => {
    const source = side => ({ handedness: side, gripSpace: side, targetRaySpace: side,
      gamepad: { axes: [0, 0, ...stick], buttons: Array.from({ length: 6 }, (_, i) => (buttons.includes(i) && [undefined, side].includes(pushed) ? pressed : idle)) } });
    input.session.inputSources = [source('left'), source('right')];
    input.clock = (input.clock ?? 0) + seconds * 1000;
    input.read(input.clock, { getPose: side => at(side === 'left' ? -0.2 : 0.2, 1.3, -0.4), getViewerPose: () => at(...eyes) }, {});
  };
}

test('a worn headset works at once and reports sticks and face buttons', () => {
  const frames = [], pressed = [], places = [];
  const input = new QuestInput({ place: anchor => places.push(anchor) }, { onFrame: frame => frames.push(frame), onChange() {}, onButton: name => pressed.push(name) });
  Object.assign(input, { rightHanded: true, origin: [0, 0, 165], held: { lower: true, upper: true }, stickPushed: true, session: {} });
  const frame = questFrames(input);
  frame(); frame();
  assert.equal(frames.length, 1);
  near(frames[0].head.location, [0, 0, 170]);
  frame({ stick: [0.9, 0] }); frame({ stick: [0.9, 0] }); frame(); frame({ stick: [0, -0.9] });
  frame(); frame({ buttons: [4] }); frame({ buttons: [4] }); frame({ buttons: [5] });
  assert.deepEqual(pressed, ['right', 'lower', 'upper']); // pushing a stick up does nothing
  frame({ buttons: [4], side: 'right' }); frame({ buttons: [5], side: 'right' });
  assert.equal(pressed.length, 3, 'A and B go to the game');
  assert.deepEqual(frames.slice(-2).map(({ inputs: { a, b } }) => [a, b]), [[true, false], [false, true]]);
  const placed = places.length;
  frame(); frame();
  assert.equal(places.length, placed);
  input.centre(); frame();
  assert.equal(places.length, placed + 1);
});

test('the room starts where the head comes to rest, not at the first pose of the headset', () => {
  const frames = [], places = [];
  const input = new QuestInput({ place: anchor => places.push(anchor.location) }, { onFrame: frame => frames.push(frame), onChange() {}, onButton() {} });
  Object.assign(input, { rightHanded: true, origin: [0, 0, 165], held: { lower: true, upper: true }, stickPushed: true, session: {} });
  const frame = questFrames(input);
  frame({ eyes: [0, 0, 0] }); frame({ eyes: [0, 0, 0] });
  assert.equal(places.length, 0); // the runtime has no pose yet
  assert.equal(frames.length, 0);
  for (const height of [1.0, 1.2, 1.4, 1.6]) frame({ eyes: [0, height, 0] }); // putting it on
  for (let i = 0; i < 8; i++) frame();
  near(places.at(-1), [0, 0, 170]);
  const placed = places.length;
  for (const forward of [-0.2, -0.5]) frame({ eyes: [0, 1.7, forward] }); // the player walks in a room that stays
  assert.equal(places.length, placed);
  input.session.visibilityState = 'hidden'; input.centreWhenWornAgain();
  input.session.visibilityState = 'visible'; input.centreWhenWornAgain();
  frame({ eyes: [0, 1.7, -0.5] });
  near(places.at(-1), [50, 0, 170]);
});

test('a head that never rests is centred after a few seconds', () => {
  const places = [];
  const input = new QuestInput({ place: anchor => places.push(anchor.location) }, { onFrame() {}, onChange() {}, onButton() {} });
  Object.assign(input, { rightHanded: true, origin: [0, 0, 165], held: {}, stickPushed: true, session: {} });
  const frame = questFrames(input);
  for (let i = 0; i < 60; i++) frame({ eyes: [i % 2, 1.7, 0] });
  assert.ok(places.length > 10 && places.length < 35);
});

test('a headset in front of the player needs no button and can be centred', () => {
  const frames = [];
  const input = new QuestInput({}, { onFrame: frame => frames.push(frame), onChange() {}, onButton() { assert.fail('not worn'); } });
  Object.assign(input, { worn: false, facing: true, rightHanded: true, held: { lower: true, upper: true }, stickPushed: true, session: {} });
  const frame = questFrames(input);
  frame(); frame();
  near(frames.at(-1).head.direction, [-1, 0, 0]); // the headset looks along +x
  near(frames.at(-1).head.location, [70, 0, 168]);
  frame({ buttons: [5] });
  near(frames.at(-1).head.location, [48, 20, 130]); // the wand controller is at the brow
  frame(); frame({ buttons: [4] });
  near(frames.at(-1).head.location, [70, 0, 168]);
});
