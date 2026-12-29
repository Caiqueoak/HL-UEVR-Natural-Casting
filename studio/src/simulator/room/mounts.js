// The three mounts and how each one moves. Its `pose` draws one instant of
// {time, stride, gait, climb, air}: `stride` counts the steps taken and `air` goes from 0 on the ground to 1 in flight.
import * as THREE from 'three';
import { ellipsoid, limb, material } from '../../scene/shapes.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const AIRBORNE = 0.3; // metres above the ground from which a creature flies
const GALLOP = 0.7; // share of the full speed from which a creature gallops

// What the mount is doing, to draw it and to tell the player.
export function gaitOf(ride) {
  if (ride.mount === 'broom') return ride.forward ? 'flying' : 'hovering';
  if (ride.mount === 'hippogriff' && ride.height > AIRBORNE) return ride.climb < 0 ? 'gliding' : 'flying';
  if (!ride.forward) return 'standing';
  return Math.abs(ride.forward) >= GALLOP ? 'galloping' : 'walking';
}

export function buildBroom() {
  const group = new THREE.Group(), twigs = new THREE.Group();
  limb(group, material(0x6b4526), 0.018, 0.022).between(v(0, 0.04, -0.62), v(0, 0, 0.35));
  const bristles = new THREE.Mesh(new THREE.ConeGeometry(0.11, 0.55, 14), material(0xb98d4a, { roughness: 0.95 }));
  bristles.rotation.x = -Math.PI / 2;
  twigs.position.z = 0.6;
  twigs.add(bristles);
  const band = new THREE.Mesh(new THREE.TorusGeometry(0.045, 0.012, 10, 20), material(0x9aa3ad, { metalness: 0.6 }));
  band.position.z = 0.36;
  group.add(twigs, band);
  group.userData.seat = 0.82;
  // The twigs tremble in flight.
  group.userData.pose = ({ time, gait }) => {
    const tremble = gait === 'flying' ? 0.06 : 0.01;
    twigs.scale.set(1 + Math.sin(time * 31) * tremble, 1 + Math.cos(time * 27) * tremble, 1);
  };
  return group;
}

export function buildHippogriff() {
  const group = new THREE.Group(), feathers = material(0x8d9aa8), coat = material(0x7a5a3a), horn = material(0xd8b65a);
  ellipsoid(group, coat, [0.3, 0.27, 0.62], [0, 0, 0.1]);
  ellipsoid(group, feathers, [0.27, 0.28, 0.34], [0, 0.06, -0.34]);
  const neck = pivot(group, [0, 0.12, -0.5]);
  limb(neck, feathers, 0.17, 0.1).between(v(0, 0, 0), v(0, 0.43, -0.32));
  ellipsoid(neck, feathers, [0.14, 0.13, 0.18], [0, 0.46, -0.38]);
  const beak = new THREE.Mesh(new THREE.ConeGeometry(0.065, 0.22, 10), horn);
  beak.rotation.x = -Math.PI / 2 - 0.5;
  beak.position.set(0, 0.4, -0.58);
  neck.add(beak);
  for (const side of [-1, 1]) ellipsoid(neck, material(0xff9a1f), [0.02, 0.022, 0.02], [side * 0.11, 0.5, -0.46]);
  const tail = pivot(group, [0, 0.02, 0.7]);
  limb(tail, coat, 0.08, 0.02).between(v(0, 0, 0), v(0, -0.27, 0.5));
  const legs = fourLegs(group, [coat, horn], { x: 0.2, y: -0.12, front: -0.3, back: 0.45, length: 0.55 });
  const wings = [-1, 1].map(side => wing(group, side, feathers));
  group.userData.seat = 0.55;
  group.userData.bit = new THREE.Object3D();
  group.userData.bit.position.set(0, 0.43, -0.48);
  neck.add(group.userData.bit);
  group.userData.pose = motion => {
    const { time, stride, gait, climb, air } = motion;
    // Folded along the back on the ground; spread in the air, where climbing beats hard and diving glides.
    const effort = gait === 'gliding' ? 0.06 : climb > 0 ? 0.75 : 0.4;
    const beat = Math.sin(time * (climb > 0 ? 9 : 5));
    for (const [side, limbs] of wings) {
      limbs.rotation.y = -side * 1.35 * (1 - air);
      limbs.rotation.z = side * air * (0.15 + effort * beat);
    }
    neck.rotation.x = Math.sin(stride) * 0.08 * (1 - air) - air * 0.25;
    tail.rotation.y = Math.sin(time * 1.7) * 0.25;
    step(legs, motion);
  };
  return group;
}

export function buildGraphorn() {
  const group = new THREE.Group(), hide = material(0x6e6a63, { roughness: 0.95 }), ivory = material(0xd9cfb6);
  ellipsoid(group, hide, [0.48, 0.42, 0.8], [0, 0, 0.1]);
  ellipsoid(group, hide, [0.36, 0.3, 0.36], [0, 0.2, -0.45]);
  const head = pivot(group, [0, 0.14, -0.68]);
  ellipsoid(head, hide, [0.25, 0.23, 0.32], [0, -0.06, -0.24]);
  for (const side of [-1, 1]) {
    limb(head, ivory, 0.065, 0.02).between(v(side * 0.16, 0.1, -0.28), v(side * 0.52, 0.48, -0.5));
    limb(head, ivory, 0.02, 0.006).between(v(side * 0.52, 0.48, -0.5), v(side * 0.5, 0.68, -0.62));
    ellipsoid(head, material(0xffc04a), [0.025, 0.025, 0.02], [side * 0.14, 0.03, -0.52]);
  }
  const tentacles = [-2, -1, 0, 1, 2].map(i => {
    const tentacle = pivot(head, [i * 0.07, -0.18, -0.48]);
    limb(tentacle, hide, 0.035, 0.012).between(v(0, 0, 0), v(i * 0.04, -0.3, -0.14));
    return tentacle;
  });
  const legs = fourLegs(group, [hide, hide], { x: 0.33, y: -0.22, front: -0.4, back: 0.55, length: 0.5, radius: 0.11 });
  group.userData.seat = 0.55;
  group.userData.bit = new THREE.Object3D();
  group.userData.bit.position.set(0, -0.12, -0.47);
  head.add(group.userData.bit);
  group.userData.pose = motion => {
    const { time, stride, gait } = motion;
    // Running, it lowers the horns and charges; standing, it breathes and looks about.
    const charging = gait === 'galloping';
    head.rotation.x = charging ? -0.4 + Math.sin(stride) * 0.06 : Math.sin(stride) * 0.05;
    head.rotation.y = gait === 'standing' ? Math.sin(time * 0.6) * 0.18 : 0;
    tentacles.forEach((tentacle, i) => { tentacle.rotation.x = Math.sin(time * 3 + i) * 0.15 + (charging ? 0.5 : 0); });
    step(legs, motion);
  };
  return group;
}

function pivot(parent, at) {
  const group = new THREE.Group();
  group.position.set(...at);
  parent.add(group);
  return group;
}

function wing(parent, side, feathers) {
  const limbs = pivot(parent, [side * 0.24, 0.14, -0.15]), dark = material(0x66717d);
  for (let i = 0; i < 6; i++) {
    const feather = ellipsoid(limbs, i % 2 ? feathers : dark, [0.55 - i * 0.04, 0.012, 0.09], [side * (0.5 - i * 0.03), 0, i * 0.11]);
    feather.rotation.y = -side * i * 0.07;
  }
  return [side, limbs];
}

function fourLegs(parent, [rear, fore], { x, y, front, back, length, radius = 0.06 }) {
  return [-1, 1].flatMap(side => [front, back].map((z, hind) => {
    const hip = pivot(parent, [side * x, y, z]);
    limb(hip, hind ? rear : fore, radius, radius * 0.6).between(v(0, 0, 0), v(0, -length, 0));
    return { hip, side, hind };
  }));
}

// Walking crosses the diagonals; galloping throws the fore pair and then the hind pair; flying tucks them in.
function step(legs, { stride, gait, air = 0 }) {
  const moving = gait === 'walking' || gait === 'galloping';
  for (const { hip, side, hind } of legs) {
    const phase = gait === 'galloping' ? hind * Math.PI + side * 0.3 : (side + hind) * Math.PI / 2;
    const swing = moving ? Math.sin(stride + phase) * (gait === 'galloping' ? 0.7 : 0.35) : 0;
    hip.rotation.x = swing * (1 - air) + (hind ? 1 : -0.7) * air;
  }
}
