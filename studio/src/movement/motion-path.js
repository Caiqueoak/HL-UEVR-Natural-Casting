// What moves in a gesture: the hand, and where the hand mostly turns, the wand
// tip or the palm. Everything is measured from the recorded frames.
import * as THREE from 'three';
import { COLORS } from '../scene/colors.js';
import { directionToScene, palmNormal, toScene, WAND_LENGTH } from '../scene/space.js';

const PALM = 0.12; // metres from the hand to the traced point
const MOVED = 0.05, TIP_TURNED = 30, PALM_TURNED = 45; // metres and degrees that are worth showing
const ARROW_EVERY = 0.09;
const STILL = 0.002; // a hand that waits adds no points
const HEAD_IN_VIEW = new THREE.Vector3(0, -0.12, -0.45); // the way of the head is drawn where its eyes see it
const SIDES = [['wand', COLORS.path], ['off', COLORS.offPath]];

export function movementFrames(gesture, clip) {
  return clip.frames.filter(frame => frame.time >= gesture.span[0] - 0.001 && frame.time <= gesture.span[1] + 0.001);
}

// Lines as { points, color, hand }, in scene metres.
export function movementLines(gesture, clip, rightHanded) {
  const frames = movementFrames(gesture, clip);
  const heads = frames[0].head ? frames.map(frame => toScene(frame.head.location).add(HEAD_IN_VIEW)) : [];
  const lean = heads.length && largestDistance(heads) > MOVED ? [{ role: 'head', color: COLORS.start, points: heads }] : [];
  return [...lean, ...SIDES.flatMap(([role, color]) => {
    const isRight = (role === 'wand') === rightHanded;
    const at = frames.map(frame => toScene(frame[role].location));
    const tips = frames.map(frame => directionToScene(frame[role].direction));
    const palms = frames.map(frame => palmNormal(frame[role], isRight));
    const turned = role === 'wand' && largestAngle(tips) > TIP_TURNED;
    const lines = [];
    if (largestDistance(at) > MOVED) lines.push({ role, color, points: at });
    if (turned) lines.push({ role, color: lines.length ? COLORS.tilt : color, points: offset(at, tips, WAND_LENGTH) });
    else if (largestAngle(palms) > PALM_TURNED) lines.push({ role, color: COLORS.palm, points: offset(at, palms, PALM) });
    return lines;
  })];
}

// A tube with arrowheads in the direction of the movement. Nothing covers it.
export function pathMesh({ points: traced, color }, thickness = 1) {
  const points = withoutPauses(traced);
  const group = new THREE.Group(), material = new THREE.MeshBasicMaterial({ color, transparent: true, depthTest: false });
  const curve = new THREE.CatmullRomCurve3(points), length = curve.getLength();
  const add = (geometry, position) => {
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.copy(position);
    mesh.renderOrder = 10;
    group.add(mesh);
    return mesh;
  };
  add(new THREE.TubeGeometry(curve, points.length * 3, 0.0035 * thickness, 8), new THREE.Vector3());
  add(new THREE.SphereGeometry(0.009 * thickness, 20, 14), points[0]);
  const count = Math.max(1, Math.round(length / ARROW_EVERY));
  for (let i = 1; i <= count; i++) {
    const last = i === count, size = (last ? 0.013 : 0.0095) * thickness;
    add(new THREE.ConeGeometry(size, size * 2.5, 20), curve.getPointAt(i / count))
      .quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), curve.getTangentAt(Math.min(i / count, 0.999)));
  }
  return group;
}

function withoutPauses(points) {
  const moving = [points[0]];
  for (const point of points) if (point.distanceTo(moving.at(-1)) > STILL) moving.push(point);
  return moving;
}

const offset = (points, directions, length) => points.map((point, i) => point.clone().addScaledVector(directions[i], length));
const largestDistance = points => Math.max(...points.map(point => point.distanceTo(points[0])));
const largestAngle = directions => Math.max(...directions.map(direction => direction.angleTo(directions[0]))) * 180 / Math.PI;
