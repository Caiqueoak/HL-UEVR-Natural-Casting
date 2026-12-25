// The camera that shows a movement best: the same one in the Studio and in the
// guide inside the game.
import * as THREE from 'three';
import { movementFrames, movementLines } from './motion-path.js';
import { toScene } from '../scene/space.js';

// From behind, left and right are the player's own, so those views win ties.
const VIEWS = [
  { name: 'behind', azimuth: 28, elevation: 22, bonus: 0.12 },
  { name: 'behind', azimuth: -28, elevation: 22, bonus: 0.12 },
  { name: 'side', azimuth: 82, elevation: 14, bonus: 0.04 },
  { name: 'side', azimuth: -82, elevation: 14, bonus: 0 },
  { name: 'above', azimuth: 12, elevation: 66, bonus: 0 },
];
const HAND = 0.1, MARGIN = 1.08;

export function guideView(gesture, clip, rightHanded, { aspect, fov }) {
  const lines = movementLines(gesture, clip, rightHanded);
  const side = rightHanded ? 1 : -1;
  const views = VIEWS.map(view => ({ ...view, from: direction(view.azimuth * side, view.elevation) }));
  const view = views.reduce((best, next) => (seen(lines, next) > seen(lines, best) ? next : best));
  return { name: view.name, ...framed(subject(gesture, clip, lines), view.from, aspect, fov) };
}

// The share of the movement that is not foreshortened, for the least visible line.
function seen(lines, { from, bonus }) {
  const shares = lines.map(({ points }) => {
    let whole = 0, visible = 0;
    for (let i = 1; i < points.length; i++) {
      const step = points[i].clone().sub(points[i - 1]);
      whole += step.length();
      visible += step.addScaledVector(from, -step.dot(from)).length();
    }
    return whole ? visible / whole : 1;
  });
  return Math.min(1, ...shares) + bonus;
}

// Everything that must be in the picture: the head, the lines and the moving hands.
function subject(gesture, clip, lines) {
  const points = [toScene(gesture.head), ...lines.flatMap(line => line.points)];
  const frames = movementFrames(gesture, clip);
  const roles = lines.length ? new Set(lines.map(line => line.role)) : [gesture.probe];
  for (const role of roles) {
    for (const frame of [frames[0], frames.at(-1)]) {
      const hand = toScene(frame[role].location);
      for (const axis of [[1, 0, 0], [0, 1, 0], [0, 0, 1]]) {
        for (const sign of [-HAND, HAND]) points.push(hand.clone().addScaledVector(new THREE.Vector3(...axis), sign));
      }
    }
  }
  return points;
}

function framed(points, from, aspect, fov) {
  const right = new THREE.Vector3(0, 1, 0).cross(from).normalize(), up = from.clone().cross(right);
  const [x, y, z] = [right, up, from].map(axis => {
    const values = points.map(point => point.dot(axis));
    return { middle: (Math.min(...values) + Math.max(...values)) / 2, half: (Math.max(...values) - Math.min(...values)) / 2 };
  });
  const target = right.multiplyScalar(x.middle).addScaledVector(up, y.middle).addScaledVector(from, z.middle);
  const slope = Math.tan(fov * Math.PI / 360);
  const distance = Math.max(y.half / slope, x.half / (slope * aspect)) * MARGIN + z.half;
  return { target, offset: from.clone().multiplyScalar(distance) };
}

// Azimuth 0 is straight behind the player and grows to their right.
function direction(azimuth, elevation) {
  const [a, e] = [azimuth, elevation].map(value => value * Math.PI / 180);
  return new THREE.Vector3(Math.sin(a) * Math.cos(e), Math.sin(e), Math.cos(a) * Math.cos(e));
}
