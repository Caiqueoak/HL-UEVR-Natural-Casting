// The called broom and the ride: what the mod's rules report, drawn. Nothing here decides anything.
import * as THREE from 'three';
import { ellipsoid, limb, material } from '../../scene/shapes.js';
import { Board } from '../screens/board.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const SKY = 0x7fa9d6;
const SPEEDS = { broom: 9, hippogriff: 7, graphorn: 4 }; // metres a second at a full stick
const TURN_RATE = 1.1; // radians a second at a full stick
const STANDING_EYES = 1.6; // metres; the mounts are drawn for this height and follow the player's
const AREA = 36; // the scenery repeats in a square of this many metres around the player

// How the mount passes over the ground in `dt` seconds: how fast, how far and how much it turns.
export function flown(ride, dt) {
  const speed = ride.forward * SPEEDS[ride.mount] * (ride.boost ? 2 : 1);
  return { speed, turned: ride.turn * TURN_RATE * dt, moved: speed * dt, height: ride.height };
}

// What the mount does and what the hands and body are read as, so that a gesture can be refined.
export function rideStatus(ride, { speed }) {
  const broom = ride.mount === 'broom';
  const parts = [`Speed ${Math.abs(speed).toFixed(0)} m/s`];
  if (ride.mount !== 'graphorn') parts.push(`height ${ride.height.toFixed(0)} m`);
  if (!broom) parts.push(`pace ${ride.pace}`);
  parts.push(`lean ${ride.lean.toFixed(0)} cm`);
  if (ride.boost) parts.push('boost');
  if (ride.forward < 0) parts.push('braking');
  if (!ride.held) parts.push(broom ? 'grip the handle' : 'grip the reins');
  return parts.join(' · ');
}

export class Rides {
  constructor(scene) {
    this.scene = scene;
    this.broom = buildBroom();
    this.trail = buildTrail();
    this.sky = buildSky();
    this.mounts = { broom: buildBroom(), hippogriff: buildHippogriff(), graphorn: buildGraphorn() };
    this.board = new Board(1400, 130, 1.8);
    this.board.mesh.position.set(0, 2.3, -2.6);
    this.broom.visible = this.trail.points.visible = this.board.mesh.visible = false;
    this.reins = buildReins();
    scene.add(this.broom, this.trail.points, this.sky.root, this.board.mesh, this.reins.lines, ...Object.values(this.mounts));
    this.clear();
  }

  // `broom`: {position: scene place, along: scene direction} while the called broom is out, else undefined.
  // `ride`: what the mount is asked while the player rides, else undefined. `eyes` is the height of the player's
  // eyes and `hands` the places of the hands that grip.
  update(dt, { broom, ride, eyes, hands }) {
    this.time += dt;
    this.showCalled(dt, broom);
    this.showRide(dt, ride, eyes, hands);
  }

  clear() {
    Object.assign(this, { time: 0, riding: undefined, last: undefined, moving: false });
    this.broom.visible = this.trail.points.visible = this.board.mesh.visible = false;
    this.trail.clear();
    this.land();
  }

  get mounted() { return Boolean(this.riding); }

  showCalled(dt, broom) {
    this.broom.visible = Boolean(broom);
    this.trail.points.visible = Boolean(broom);
    if (!broom) { this.last = undefined; this.moving = false; this.trail.clear(); return; }
    this.broom.position.copy(broom.position);
    this.broom.quaternion.setFromUnitVectors(v(0, 0, -1), broom.along);
    const speed = this.last && dt > 0 ? this.last.distanceTo(broom.position) / dt : 0;
    if (this.moving && speed < 0.05) chime([660, 990]);
    this.moving = speed > 0.8;
    this.last = broom.position.clone();
    this.trail.add(broom.position, this.moving);
  }

  showRide(dt, ride, eyes, hands) {
    if (!ride) { if (this.riding) this.land(); return; }
    if (this.riding !== ride.mount) this.takeOff(ride.mount, eyes);
    const next = flown(ride, dt);
    this.sky.fly(next);
    this.animate(ride, next);
    this.reins.hold(this.mounts[ride.mount], hands);
    const text = rideStatus(ride, next);
    this.board.show(text, () => this.board.write(text, 20, 30, 46, '#f2f5fa', { align: 'center' }));
  }

  // The mount sits under the player, seated or standing.
  takeOff(mount, eyes) {
    this.riding = mount;
    this.drop = eyes - STANDING_EYES;
    this.background ??= this.scene.background;
    this.scene.background = new THREE.Color(SKY);
    this.sky.root.visible = this.board.mesh.visible = true;
    for (const [name, model] of Object.entries(this.mounts)) model.visible = name === mount;
    chime([330, 440, 660]);
  }

  land() {
    if (this.background) this.scene.background = this.background;
    this.background = this.riding = undefined;
    this.sky.root.visible = this.board.mesh.visible = this.reins.lines.visible = false;
    for (const model of Object.values(this.mounts)) model.visible = false;
  }

  // The mount leans into the turn, noses up to climb, and beats its wings or walks.
  animate(ride, { speed }) {
    const model = this.mounts[ride.mount];
    model.rotation.set(ride.climb * 0.35, -ride.turn * 0.25, -ride.turn * 0.35);
    model.position.y = model.userData.seat + this.drop + Math.sin(this.time * 2) * 0.015;
    const beat = Math.sin(this.time * (3 + Math.abs(speed)));
    for (const [side, wing] of model.userData.wings ?? []) wing.rotation.z = side * (0.15 + 0.5 * beat);
    for (const [phase, leg] of model.userData.legs ?? []) leg.rotation.x = speed ? Math.sin(this.time * 7 + phase) * 0.4 : 0;
  }
}

function buildBroom() {
  const group = new THREE.Group();
  limb(group, material(0x6b4526), 0.018, 0.022).between(v(0, 0.04, -0.62), v(0, 0, 0.35));
  const bristles = new THREE.Mesh(new THREE.ConeGeometry(0.11, 0.55, 14), material(0xb98d4a, { roughness: 0.95 }));
  bristles.rotation.x = -Math.PI / 2;
  bristles.position.z = 0.6;
  const band = new THREE.Mesh(new THREE.TorusGeometry(0.045, 0.012, 10, 20), material(0x9aa3ad, { metalness: 0.6 }));
  band.position.z = 0.36;
  group.add(bristles, band);
  group.userData.seat = 0.82;
  return group;
}

function buildHippogriff() {
  const group = new THREE.Group(), feathers = material(0x8d9aa8), coat = material(0x7a5a3a), horn = material(0xd8b65a);
  ellipsoid(group, coat, [0.3, 0.27, 0.62], [0, 0, 0.1]);
  ellipsoid(group, feathers, [0.27, 0.28, 0.34], [0, 0.06, -0.34]);
  limb(group, feathers, 0.17, 0.1).between(v(0, 0.12, -0.5), v(0, 0.55, -0.82));
  ellipsoid(group, feathers, [0.14, 0.13, 0.18], [0, 0.58, -0.88]);
  const beak = new THREE.Mesh(new THREE.ConeGeometry(0.065, 0.22, 10), horn);
  beak.rotation.x = -Math.PI / 2 - 0.5;
  beak.position.set(0, 0.52, -1.08);
  group.add(beak);
  for (const side of [-1, 1]) ellipsoid(group, material(0xff9a1f), [0.02, 0.022, 0.02], [side * 0.11, 0.62, -0.96]);
  limb(group, coat, 0.08, 0.02).between(v(0, 0.02, 0.7), v(0, -0.25, 1.2));
  group.userData.legs = [-1, 1].flatMap(side => [-0.3, 0.45].map((z, i) => leg(group, i ? coat : horn, [side * 0.2, -0.12, z], 0.55, (side + i) * Math.PI / 2)));
  group.userData.wings = [-1, 1].map(side => {
    const wing = new THREE.Group();
    wing.position.set(side * 0.24, 0.14, -0.15);
    for (let i = 0; i < 6; i++) {
      const feather = ellipsoid(wing, i % 2 ? feathers : material(0x66717d), [0.55 - i * 0.04, 0.012, 0.09], [side * (0.5 - i * 0.03), 0, i * 0.11]);
      feather.rotation.y = -side * i * 0.07;
    }
    group.add(wing);
    return [side, wing];
  });
  group.userData.seat = 0.55;
  group.userData.bit = v(0, 0.55, -0.98);
  return group;
}

function buildGraphorn() {
  const group = new THREE.Group(), hide = material(0x6e6a63, { roughness: 0.95 }), ivory = material(0xd9cfb6);
  ellipsoid(group, hide, [0.48, 0.42, 0.8], [0, 0, 0.1]);
  ellipsoid(group, hide, [0.36, 0.3, 0.36], [0, 0.2, -0.45]);
  ellipsoid(group, hide, [0.25, 0.23, 0.32], [0, 0.08, -0.92]);
  for (const side of [-1, 1]) {
    limb(group, ivory, 0.065, 0.02).between(v(side * 0.16, 0.24, -0.96), v(side * 0.52, 0.62, -1.18));
    limb(group, ivory, 0.02, 0.006).between(v(side * 0.52, 0.62, -1.18), v(side * 0.5, 0.82, -1.3));
    ellipsoid(group, material(0xffc04a), [0.025, 0.025, 0.02], [side * 0.14, 0.17, -1.2]);
  }
  for (let i = -2; i <= 2; i++) limb(group, hide, 0.035, 0.012).between(v(i * 0.07, -0.04, -1.16), v(i * 0.11, -0.34, -1.3));
  group.userData.legs = [-1, 1].flatMap(side => [-0.4, 0.55].map((z, i) => leg(group, hide, [side * 0.33, -0.22, z], 0.5, (side + i) * Math.PI / 2, 0.11)));
  group.userData.seat = 0.55;
  group.userData.bit = v(0, 0.02, -1.15);
  return group;
}

function leg(parent, surface, at, length, phase, radius = 0.06) {
  const hip = new THREE.Group();
  hip.position.set(...at);
  limb(hip, surface, radius, radius * 0.6).between(v(0, 0, 0), v(0, -length, 0));
  parent.add(hip);
  return [phase, hip];
}

// A rein from the creature's mouth to each hand that grips; the broom has its handle.
function buildReins() {
  const places = new Float32Array(12);
  const geometry = new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(places, 3));
  const lines = new THREE.LineSegments(geometry, new THREE.LineBasicMaterial({ color: 0x3b2a1a }));
  lines.frustumCulled = false;
  lines.visible = false;
  return {
    lines,
    hold(mount, hands) {
      const bit = mount.userData.bit;
      lines.visible = Boolean(bit && hands.length);
      if (!lines.visible) return;
      mount.updateMatrixWorld();
      const mouth = mount.localToWorld(bit.clone());
      hands.forEach((hand, i) => places.set([...mouth.toArray(), ...hand.toArray()], i * 6));
      geometry.setDrawRange(0, hands.length * 2);
      geometry.attributes.position.needsUpdate = true;
    },
  };
}

// A meadow with trees, towers, hoops and clouds that turns and passes by under the player.
function buildSky() {
  const root = new THREE.Group(), ground = new THREE.Group(), things = [];
  const floor = new THREE.Mesh(new THREE.CircleGeometry(AREA, 40), material(0x4f7d4a, { roughness: 1 }));
  floor.rotation.x = -Math.PI / 2;
  root.add(floor, ground);
  const seed = (i, step) => (i * step) % 1;
  const scatter = (count, build) => {
    for (let i = 0; i < count; i++) {
      const thing = build(i);
      thing.position.x = (seed(i + 1, 0.618) - 0.5) * AREA;
      thing.position.z = (seed(i + 1, 0.755) - 0.5) * AREA;
      ground.add(thing);
      things.push(thing);
    }
  };
  scatter(60, i => {
    const tree = new THREE.Group();
    const crown = new THREE.Mesh(new THREE.ConeGeometry(0.6 + seed(i, 0.3), 1.8 + seed(i, 0.57), 8), material(0x2f5a34));
    crown.position.y = 1.2;
    tree.add(crown);
    return tree;
  });
  scatter(5, i => {
    const tower = new THREE.Group();
    const wall = new THREE.Mesh(new THREE.CylinderGeometry(1, 1.2, 7 + i, 10), material(0x9b9183));
    wall.position.y = (7 + i) / 2;
    const roof = new THREE.Mesh(new THREE.ConeGeometry(1.4, 2.4, 10), material(0x3d4a66));
    roof.position.y = 8.2 + i;
    tower.add(wall, roof);
    return tower;
  });
  scatter(8, i => {
    const hoop = new THREE.Mesh(new THREE.TorusGeometry(1.1, 0.08, 10, 28), material(0xf2c14e, { emissive: 0x7a5a10 }));
    hoop.position.y = 3 + (i % 4) * 3;
    return hoop;
  });
  scatter(14, i => {
    const cloud = new THREE.Group();
    for (const [x, size] of [[0, 1.2], [1, 0.8], [-0.9, 0.7]]) ellipsoid(cloud, material(0xffffff, { roughness: 1 }), [size, size * 0.5, size * 0.8], [x, 0, 0]);
    cloud.position.y = 14 + seed(i, 0.41) * 16;
    return cloud;
  });
  root.visible = false;
  const wrap = value => ((value + AREA / 2) % AREA + AREA) % AREA - AREA / 2;
  const up = v(0, 1, 0);
  return {
    root,
    fly({ turned, moved, height }) {
      root.position.y = -height;
      for (const thing of things) {
        thing.position.applyAxisAngle(up, turned);
        thing.position.x = wrap(thing.position.x);
        thing.position.z = wrap(thing.position.z + moved);
      }
    },
  };
}

// The golden glow that the called broom leaves behind.
function buildTrail() {
  const count = 60, places = new Float32Array(count * 3);
  const geometry = new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(places, 3));
  const points = new THREE.Points(geometry, new THREE.PointsMaterial({ color: 0xffd36a, size: 0.05, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }));
  points.frustumCulled = false;
  let used = 0, next = 0;
  return {
    points,
    clear() { used = next = 0; geometry.setDrawRange(0, 0); },
    add(at, moving) {
      const scatter = moving ? 0.1 : 0.45; // while it waits, the glow circles the handle
      const angle = next * 2.4;
      places.set([at.x + Math.cos(angle) * scatter, at.y + Math.sin(next * 1.7) * 0.06, at.z + Math.sin(angle) * scatter], next * 3);
      next = (next + 1) % count;
      used = Math.min(count, used + 1);
      geometry.setDrawRange(0, used);
      geometry.attributes.position.needsUpdate = true;
    },
  };
}

let audio;
// Short rising notes: the broom arrives, or a mount takes off. Silent where the browser has no sound.
function chime(notes) {
  if (!globalThis.AudioContext) return;
  audio ??= new AudioContext();
  notes.forEach((frequency, i) => {
    const start = audio.currentTime + i * 0.09, tone = audio.createOscillator(), volume = audio.createGain();
    tone.frequency.value = frequency;
    volume.gain.setValueAtTime(0.12, start);
    volume.gain.exponentialRampToValueAtTime(0.001, start + 0.35);
    tone.connect(volume).connect(audio.destination);
    tone.start(start);
    tone.stop(start + 0.4);
  });
}
