import assert from 'node:assert/strict';
import { test } from 'node:test';
import { guideView } from '../src/movement/guide-view.js';
import { movementLines, pathMesh } from '../src/movement/motion-path.js';

const REST = { location: [30, -20, 120], direction: [1, 0, 0], right: [0, 1, 0] };

// A gesture whose wand hand is at `pose(t)`, t from 0 to 1, after waiting for half the time.
function recording(pose) {
  const frames = Array.from({ length: 21 }, (_, i) => ({ time: i / 20, off: REST, wand: { ...REST, location: [30, 20, 120], ...pose(Math.max(0, i / 10 - 1)) } }));
  return [{ span: [0, 1], head: [0, 0, 165], probe: 'wand' }, { frames }, true];
}
const camera = { aspect: 1.3, fov: 40 };
const turned = degrees => ({ direction: [Math.cos(degrees * Math.PI / 180), 0, Math.sin(degrees * Math.PI / 180)] });
const rolled = degrees => ({ right: [0, Math.cos(degrees * Math.PI / 180), Math.sin(degrees * Math.PI / 180)] });

test('only what moves is traced', () => {
  const traced = pose => movementLines(...recording(pose)).map(line => line.role);
  assert.deepEqual(traced(() => ({})), []);
  assert.deepEqual(traced(t => ({ location: [30 + 30 * t, 20, 120] })), ['wand']);
  assert.equal(traced(t => turned(60 * t)).length, 1); // the wand tip
  assert.equal(traced(t => rolled(90 * t)).length, 1); // the palm
  assert.equal(traced(t => ({ location: [30, 20, 120 + 40 * t], ...turned(60 * t) })).length, 2);
});

test('a path of a hand that waits first is whole and points forward', () => {
  const [line] = movementLines(...recording(t => ({ location: [30 + 30 * t, 20, 120] })));
  const meshes = pathMesh(line).children;
  for (const mesh of meshes) {
    assert.ok(mesh.geometry.attributes.position.array.every(Number.isFinite));
    assert.ok(mesh.position.toArray().every(Number.isFinite));
  }
  const tip = meshes.at(-1).position;
  assert.ok(Math.abs(tip.z + 0.6) < 0.001, `the last arrow is at ${tip.z}`);
});

test('the camera looks across the movement', () => {
  const view = pose => guideView(...recording(pose), camera).name;
  assert.equal(view(t => ({ location: [30 + 30 * t, 20, 120] })), 'side'); // a thrust
  assert.equal(view(t => ({ location: [30, 20 - 40 * t, 120] })), 'behind'); // a sweep
  assert.equal(view(t => ({ location: [30, 20, 100 + 40 * t] })), 'behind'); // a lift
});

test('a body that leans forward is traced in front of the eyes', () => {
  const [gesture, clip] = recording(() => ({}));
  const frames = clip.frames.map(frame => ({ ...frame, head: { location: [22 * frame.time, 0, 165] } }));
  const [line, ...more] = movementLines(gesture, { frames }, true);
  assert.equal(line.role, 'head');
  assert.equal(more.length, 0);
  assert.ok(line.points[0].z < -0.3 && line.points.at(-1).z < line.points[0].z);
});
