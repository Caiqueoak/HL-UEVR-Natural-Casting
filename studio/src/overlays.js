// Everything drawn around the hands: the reference path and the sampled
// tolerances of the probed hand.
import * as THREE from 'three';
import { acceptanceSurface } from './surface.js';
import { directionToScene, palmNormal, toScene } from './space.js';

export const COLORS = { path: 0x5aa9ff, offPath: 0xb08cff, position: 0x37d67a, tilt: 0x27c4d9, roll: 0xffb84d, cast: 0xffffff };
const TILT_RADIUS = 0.26, ROLL_RADIUS = 0.13;

export class Overlays {
  constructor(scene) {
    this.layers = {};
    for (const name of ['path', 'position', 'tilt', 'roll']) {
      this.layers[name] = new THREE.Group();
      scene.add(this.layers[name]);
    }
    this.visible = { path: true, position: true, tilt: false, roll: false };
  }

  show(name, visible) {
    this.visible[name] = visible;
    this.layers[name].visible = visible;
  }

  rebuild(gesture, clip, rightHanded) {
    for (const layer of Object.values(this.layers)) clear(layer);
    this.drawPaths(gesture, clip);
    // Tolerances were sampled with the right hand as wand hand.
    if (gesture.tolerance && rightHanded) this.drawTolerances(gesture, clip);
    for (const name of Object.keys(this.layers)) this.show(name, this.visible[name]);
  }

  drawPaths(gesture, clip) {
    const during = clip.frames.filter(frame => frame.time >= gesture.span[0] && frame.time <= gesture.span[1] + 0.001);
    const cast = clip.frames[clip.casts[0]?.frame];
    for (const [hand, color] of [['wand', COLORS.path], ['off', COLORS.offPath]]) {
      const points = during.map(frame => toScene(frame[hand].location));
      if (points.length < 2 || !points.some(p => p.distanceTo(points[0]) > 0.005)) continue;
      const curve = new THREE.CatmullRomCurve3(points);
      const tube = new THREE.Mesh(new THREE.TubeGeometry(curve, points.length * 2, 0.0035, 8), solid(color));
      const start = marker(points[0], 0.009, color);
      const arrow = new THREE.Mesh(new THREE.ConeGeometry(0.011, 0.028, 20), solid(color));
      arrow.position.copy(points.at(-1));
      arrow.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), curve.getTangent(1));
      this.layers.path.add(tube, start, arrow);
    }
    if (cast) this.layers.path.add(marker(toScene(cast[gesture.probe].location), 0.0075, COLORS.cast));
  }

  drawTolerances(gesture, clip) {
    const frame = clip.frames.findLast(f => f.time <= gesture.span[1] + 0.001);
    const pose = frame[gesture.probe], end = toScene(pose.location), forward = directionToScene(pose.direction);
    const { position, tilt, roll } = gesture.tolerance;
    this.drawPosition(position, pose.location);
    this.drawTilt(tilt, end, pose);
    this.drawRoll(roll, end, forward, palmNormal(pose, gesture.probe === 'wand'));
  }

  drawPosition({ side, step, accepted }, [forward, right, up]) {
    if (!accepted.some(Boolean)) return;
    const middle = (side - 1) / 2, offset = i => (i - middle) * step;
    const geometry = acceptanceSurface(side, (i, j, k) => accepted[i + side * (j + side * k)] === 1,
      (i, j, k) => toScene([forward + offset(i), right + offset(j), up + offset(k)]));
    this.layers.position.add(new THREE.Mesh(geometry, glass(COLORS.position, 0.12)),
      new THREE.LineSegments(new THREE.EdgesGeometry(geometry, 35), new THREE.LineBasicMaterial({ color: COLORS.position, transparent: true, opacity: 0.3 })));
  }

  // Accepted tip directions as patches on a sphere around the hand.
  drawTilt(samples, center, pose) {
    const step = samples[1].yaw - samples[0].yaw, half = step / 2;
    const [x, y, z] = pose.direction;
    const pitch = Math.asin(z), yaw = Math.atan2(y, x), rad = Math.PI / 180;
    const point = (dp, dy) => {
      const p = pitch + dp * rad, a = yaw + dy * rad;
      return directionToScene([Math.cos(p) * Math.cos(a), Math.cos(p) * Math.sin(a), Math.sin(p)]).multiplyScalar(TILT_RADIUS).add(center);
    };
    const vertices = [];
    for (const sample of samples.filter(s => s.accepted)) {
      const [a, b, c, d] = [[-half, -half], [-half, half], [half, half], [half, -half]].map(([p, q]) => point(sample.pitch + p, sample.yaw + q));
      for (const corner of [a, b, c, a, c, d]) vertices.push(...corner.toArray());
      for (const [p, q] of [[a, b], [b, c], [c, d], [d, a]]) vertices.push(...center.toArray(), ...p.toArray(), ...q.toArray());
    }
    this.layers.tilt.add(new THREE.Mesh(soup(vertices), glass(COLORS.tilt, 0.06)));
    this.layers.tilt.add(line([center, center.clone().addScaledVector(directionToScene(pose.direction), TILT_RADIUS)], COLORS.tilt));
  }

  // Accepted palm turns as a fan around the tip direction.
  drawRoll(samples, center, forward, palm) {
    const half = (samples[1].roll - samples[0].roll) / 2, rad = Math.PI / 180;
    // Rotations keep their sign only in a mirrored frame, hence the minus.
    const spoke = angle => palm.clone().applyAxisAngle(forward, -angle * rad).multiplyScalar(ROLL_RADIUS).add(center);
    const vertices = [];
    for (const sample of samples.filter(s => s.accepted)) {
      vertices.push(...center.toArray(), ...spoke(sample.roll - half).toArray(), ...spoke(sample.roll + half).toArray());
    }
    this.layers.roll.add(new THREE.Mesh(soup(vertices), glass(COLORS.roll, 0.38)));
    this.layers.roll.add(line([center, center.clone().addScaledVector(palm, ROLL_RADIUS * 1.15)], COLORS.roll));
  }
}

const solid = color => new THREE.MeshBasicMaterial({ color });
const glass = (color, opacity) => new THREE.MeshBasicMaterial({ color, opacity, transparent: true, side: THREE.DoubleSide, depthWrite: false });

function marker(position, radius, color) {
  const mesh = new THREE.Mesh(new THREE.SphereGeometry(radius, 20, 14), solid(color));
  mesh.position.copy(position);
  return mesh;
}

function line(points, color) {
  return new THREE.Line(new THREE.BufferGeometry().setFromPoints(points), new THREE.LineBasicMaterial({ color }));
}

function soup(vertices) {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
  return geometry;
}

function clear(group) {
  group.traverse(object => { object.geometry?.dispose(); object.material?.dispose(); });
  group.clear();
}
