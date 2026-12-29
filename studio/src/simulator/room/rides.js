// The called broom and the ride: what the mod's rules report, drawn. Nothing here decides anything.
import * as THREE from 'three';
import { ellipsoid, material } from '../../scene/shapes.js';
import { Board } from '../screens/board.js';
import { buildBroom, buildGraphorn, buildHippogriff, gaitOf } from './mounts.js';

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
  const parts = [gaitOf(ride), `Speed ${Math.abs(speed).toFixed(0)} m/s`];
  if (ride.mount !== 'graphorn') parts.push(`height ${ride.height.toFixed(0)} m`);
  if (!broom) parts.push(`pace ${ride.pace}`);
  parts.push(`lean ${ride.lean.toFixed(0)} cm`);
  if (ride.boost) parts.push('boost');
  if (ride.forward < 0) parts.push('braking');
  if (ride.coasting) parts.push('goes on by itself');
  else if (!ride.held) parts.push(broom ? 'grip the handle' : 'grip the reins');
  return parts.join(' · ');
}

export class Rides {
  constructor(scene) {
    this.scene = scene;
    this.broom = buildBroom();
    this.trail = buildTrail();
    this.sky = buildSky();
    this.dust = buildParticles(0xbfa982, 0.11, 40);
    this.wind = buildParticles(0xffffff, 0.035, 60);
    this.mounts = { broom: buildBroom(), hippogriff: buildHippogriff(), graphorn: buildGraphorn() };
    this.board = new Board(1400, 130, 1.8);
    this.board.mesh.position.set(0, 2.3, -2.6);
    this.broom.visible = this.trail.points.visible = this.board.mesh.visible = false;
    this.reins = buildReins();
    scene.add(this.broom, this.trail.points, this.sky.root, this.board.mesh, this.reins.lines, this.dust.points, this.wind.points,
      ...Object.values(this.mounts));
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
    this.animate(dt, ride, next);
    this.stream(dt, ride, next);
    this.reins.hold(this.mounts[ride.mount], hands);
    const text = rideStatus(ride, next);
    this.board.show(text, () => this.board.write(text, 20, 30, 46, '#f2f5fa', { align: 'center' }));
  }

  // The mount sits under the player, seated or standing.
  takeOff(mount, eyes) {
    this.riding = mount;
    this.drop = eyes - STANDING_EYES;
    this.stride = this.air = 0;
    this.dust.clear();
    this.wind.clear();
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
    this.dust.points.visible = this.wind.points.visible = false;
    for (const model of Object.values(this.mounts)) model.visible = false;
  }

  // The mount leans into the turn, noses up to climb, and moves as it does: hovers, walks, gallops or flies.
  animate(dt, ride, { speed }) {
    const model = this.mounts[ride.mount], gait = gaitOf(ride);
    const flying = gait === 'flying' || gait === 'gliding';
    if (ride.mount === 'hippogriff' && flying !== this.air > 0.5) chime(flying ? [520, 780] : [390, 260]);
    this.air += ((flying ? 1 : 0) - this.air) * Math.min(1, dt * 4);
    this.stride += speed ? dt * (4 + Math.abs(speed) * 1.2) : 0;
    const bounce = gait === 'galloping' ? Math.abs(Math.sin(this.stride)) * 0.07 : gait === 'walking' ? Math.abs(Math.sin(this.stride)) * 0.02
      : Math.sin(this.time * 2) * 0.015;
    model.rotation.set(ride.climb * 0.35, -ride.turn * 0.25, -ride.turn * 0.35);
    model.position.y = model.userData.seat + this.drop + bounce;
    model.userData.pose({ time: this.time, stride: this.stride, gait, climb: ride.climb, air: this.air });
  }

  // Dust behind a creature that runs on the ground; streaks of wind past a fast flight.
  stream(dt, ride, { speed }) {
    const gait = gaitOf(ride), ground = this.drop + 0.04;
    const running = gait === 'galloping';
    const rushing = gait === 'flying' && Math.abs(speed) >= SPEEDS[ride.mount];
    this.dust.update(dt, running ? 2 : 0, () => [spread(0.8), ground + Math.random() * 0.15, 0.6 + Math.random() * 0.3],
      [0, 0.25, speed * 0.6]);
    this.wind.update(dt, rushing ? (ride.boost ? 4 : 1) : 0, () => [spread(3), 0.6 + Math.random() * 2, -2.5 - Math.random() * 2],
      [0, 0, Math.abs(speed) * 1.2]);
  }
}

const spread = width => (Math.random() - 0.5) * width;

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
      mount.updateMatrixWorld(true);
      const mouth = bit.getWorldPosition(v(0, 0, 0));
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

// Motes that are born at `from()`, drift at `velocity` and die within a second.
function buildParticles(color, size, count) {
  const places = new Float32Array(count * 3).fill(-100), ages = new Array(count).fill(1);
  const geometry = new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(places, 3));
  const points = new THREE.Points(geometry, new THREE.PointsMaterial({ color, size, transparent: true, opacity: 0.7, depthWrite: false }));
  points.frustumCulled = points.visible = false;
  let next = 0;
  return {
    points,
    clear() { places.fill(-100); ages.fill(1); geometry.attributes.position.needsUpdate = true; },
    update(dt, born, from, velocity) {
      for (let i = 0; i < born; i++, next = (next + 1) % count) { places.set(from(), next * 3); ages[next] = 0; }
      for (let i = 0; i < count; i++) {
        ages[i] += dt;
        if (ages[i] >= 0.8) places[i * 3 + 1] = -100;
        else velocity.forEach((speed, axis) => { places[i * 3 + axis] += speed * dt; });
      }
      points.visible = true;
      geometry.attributes.position.needsUpdate = true;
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
