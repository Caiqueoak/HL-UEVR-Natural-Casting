import assert from 'node:assert/strict';
import { test } from 'node:test';
import * as THREE from 'three';

import { SPECTATOR_ONLY } from '../src/scene/layers.js';
import { Mannequin } from '../src/scene/mannequin.js';

const REST = [0, 0, 165];
const hand = y => ({ location: [40, y, 130], direction: [1, 0, 0], right: [0, 1, 0] });
const FRAME = { wand: hand(20), off: hand(-20) };
const elbowOf = arm => arm.upper.group.children[2].position;

function figure() {
  const mannequin = new Mannequin(new THREE.Scene());
  mannequin.makeBodyTranslucent();
  return mannequin;
}

test('the player in the headset sees the body but not the inside of the head', () => {
  const mannequin = figure(), eye = new THREE.Layers();
  const seen = part => { let any = false; part.traverse(mesh => { any ||= mesh.isMesh && mesh.layers.test(eye); }); return any; };
  assert.equal(seen(mannequin.head), false);
  assert.equal(seen(mannequin.neck), false);
  assert.ok(seen(mannequin.trunk) && seen(mannequin.arms.left.upper.group));
  eye.enable(SPECTATOR_ONLY);
  assert.ok(seen(mannequin.head));
});

test('the body goes under a head that moved and turns with the player', () => {
  const mannequin = figure();
  mannequin.update(FRAME, REST, true);
  const before = elbowOf(mannequin.arms.right).clone();
  // One metre forward and a quarter turn to the right.
  mannequin.stand({ head: { location: [100, 0, 165], direction: [0, 1, 0] }, facing: [0, 1, 0] }, REST);
  const [forward, side] = [new THREE.Vector3(0, 0, -1), new THREE.Vector3(1, 0, 0)].map(axis => axis.applyQuaternion(mannequin.trunk.quaternion));
  assert.ok(forward.distanceTo(new THREE.Vector3(1, 0, 0)) < 1e-6 && side.distanceTo(new THREE.Vector3(0, 0, 1)) < 1e-6);
  assert.ok(mannequin.trunk.position.distanceTo(new THREE.Vector3(0, 0, -1)) < 1e-6);
  mannequin.standStill();
  mannequin.update(FRAME, REST, true);
  assert.ok(elbowOf(mannequin.arms.right).distanceTo(before) < 1e-9, 'The references are drawn as before');
});

test('the body is solid from inside, see-through from behind and fades with the hands', () => {
  const mannequin = figure(), [surface] = mannequin.bodySurfaces;
  assert.ok(surface.opacity < 0.5);
  mannequin.setSolid(true);
  assert.equal(surface.opacity, 1);
  mannequin.cloak(0.2);
  assert.ok(Math.abs(surface.opacity - 0.2) < 1e-9);
  mannequin.cloak(1);
  mannequin.setSolid(false);
  assert.ok(surface.opacity < 0.5);
});
