import assert from 'node:assert/strict';
import { test } from 'node:test';
import { controllerFromHand, controllerFromXR, handFromController, headAtBrow, seenFromHead } from '../src/live/poses.js';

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
