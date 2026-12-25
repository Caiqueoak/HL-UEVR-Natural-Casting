// The training room: one target in front of the player and the running spell.
import * as THREE from 'three';
import { Board } from '../screens/board.js';
import { buildProp, buildRoom, dispose } from './props.js';
import { effectOf } from './effects.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
export const TARGET = v(0, 0, -3.1);
const COUNT = 220;
const TONES = { hit: '#37d67a', other: '#ffb84d', nothing: '#c3ccd8', bad: '#ff7a70' };

export class Room {
  // `cloak(opacity)` changes the player's own hands.
  constructor(scene, cloak) {
    this.cloak = cloak;
    this.lights = scene.children.filter(child => child.isHemisphereLight || child.isDirectionalLight).map(light => ({ light, full: light.intensity }));
    this.root = new THREE.Group();
    this.root.visible = false;
    this.root.add(buildRoom());
    this.tipLight = new THREE.PointLight(0xfff0c8, 0, 9);
    this.flashLight = new THREE.PointLight(0xffffff, 0, 9);
    this.sparkle = particles();
    const glow = { transparent: true, blending: THREE.AdditiveBlending, depthWrite: false };
    this.ray = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 10, 1, true).translate(0, 0.5, 0).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial(glow));
    this.bolt = this.ray.clone();
    this.bolt.material = this.ray.material.clone();
    this.dome = new THREE.Mesh(new THREE.SphereGeometry(1, 40, 24), new THREE.MeshBasicMaterial({ ...glow, side: THREE.DoubleSide }));
    this.banner = new Board(1400, 260, 2.8);
    this.banner.mesh.position.set(0, 2.45, -3.3);
    this.root.add(this.tipLight, this.flashLight, this.sparkle.points, this.ray, this.bolt, this.dome, this.banner.mesh);
    scene.add(this.root);
    this.tip = v(0.2, 1.3, -0.5);
    this.along = v(0, 0, -1);
    this.setTarget('spell:Spell_PewPew');
  }

  get visible() { return this.root.visible; }
  get busy() { return Boolean(this.effect); }

  enter() { this.root.visible = true; }

  leave() { this.reset(); this.root.visible = false; }

  // Sets the room up for the spell the player is about to try.
  setTarget(output) { this.wanted = effectOf(output); this.reset(); }

  play(output) {
    this.effect = effectOf(output);
    this.time = 0;
    this.place(this.effect);
  }

  reset() {
    this.effect = undefined;
    this.place(this.wanted);
    this.rest();
  }

  rest() {
    for (const { light, full } of this.lights) light.intensity = full;
    this.tipLight.intensity = this.flashLight.intensity = 0;
    this.sparkle.points.visible = this.ray.visible = this.bolt.visible = this.dome.visible = false;
    this.cloak(1);
  }

  // `actor` stands in for the dummy and the crate during a duel; `absent` hides it.
  place(effect, name = effect.prop) {
    const standsIn = Boolean(this.actor) && ['dummy', 'crate'].includes(name);
    if (this.prop) dispose(this.prop);
    if (this.other) { dispose(this.other); this.other = undefined; }
    this.prop = buildProp(standsIn ? this.actor : name);
    this.prop.visible = !(standsIn && this.absent && !this.effect);
    this.prop.position.copy(TARGET);
    this.root.add(this.prop);
    this.untouched = [];
    this.prop.traverse(part => this.untouched.push({
      part, position: part.position.clone(), quaternion: part.quaternion.clone(), scale: part.scale.clone(),
      color: part.material?.color?.clone(), emissive: part.material?.emissive?.clone(),
    }));
    if (effect.before && name === effect.prop) effect.before(this.tools(0));
  }

  restore() {
    if (this.other) this.other.visible = false;
    for (const { part, position, quaternion, scale, color, emissive } of this.untouched) {
      part.position.copy(position); part.quaternion.copy(quaternion); part.scale.copy(scale);
      if (color) part.material.color.copy(color);
      if (emissive) part.material.emissive.copy(emissive);
    }
  }

  say(text, tone) {
    this.banner.show([text, tone], () => { if (text) this.banner.write(text, 20, 60, text.length > 22 ? 84 : 120, TONES[tone] ?? '#f2f5fa', { weight: 750, align: 'center' }); });
  }

  // `tip` and `along` are the wand's tip and direction in the scene.
  update(dt, tip, along) {
    this.tip.copy(tip);
    this.along.copy(along);
    if (!this.effect) return;
    this.time += dt;
    if (this.time > this.effect.seconds) { this.reset(); return; }
    this.rest();
    // Every frame starts from an untouched prop: an effect only says where things are now.
    this.restore();
    this.effect.run(this.time, this.tools(this.time));
  }

  tools(time) {
    const room = this;
    return {
      get prop() { return room.prop; },
      part: name => room.prop.getObjectByName(name),
      become: name => { if (room.prop.name !== name) room.place(room.effect, name); },
      cloak: opacity => room.cloak(opacity),
      aim: distance => { const at = room.tip.clone().addScaledVector(room.along, distance); return [at.x, at.y]; },
      tint: (color, share, glow = 0) => room.prop.traverse(({ material }) => {
        if (!material?.color) return;
        material.color.lerp(new THREE.Color(color), share);
        if (glow && material.emissive) { material.emissive.set(color); material.emissiveIntensity = glow * share; }
      }),
      light: amount => {
        room.tipLight.intensity = 6 * amount;
        room.tipLight.position.copy(room.tip);
        for (const { light, full } of room.lights) light.intensity = full * (1 - 0.8 * amount);
        room.sparkle.draw(0xfff2c4, 'tip', time, { at: room.tip });
      },
      flash: (color, t) => {
        if (t < 0) return;
        room.flashLight.color.set(color);
        room.flashLight.position.copy(TARGET).add(v(0, 1.2, 0.5));
        room.flashLight.intensity = 30 * Math.exp(-6 * t);
      },
      beam: (color, width, reach, height, shown = true) => { if (shown) room.stretch(room.ray, color, width * 0.012, room.tip, v(TARGET.x, height, TARGET.z), reach); },
      sky: (color, t) => { if (t < 0.6) room.stretch(room.bolt, color, 0.06 * (1 - t), v(TARGET.x + 0.3 * Math.sin(t * 60), 4.1, TARGET.z), v(TARGET.x, 0.6, TARGET.z), 1); },
      shield: (color, radius, opacity, at) => {
        room.dome.visible = true;
        room.dome.scale.setScalar(radius);
        room.dome.position.copy(at === 'player' ? v(0, 1.35, -0.75) : at ?? v(0, 1.3, 0));
        room.dome.material.color.set(color);
        room.dome.material.opacity = opacity;
      },
      sparks: (color, kind, t, { y = 0.9, player = false } = {}) => room.sparkle.draw(color, kind, t, { from: room.tip, at: player ? v(0, 1.35, -1.4) : v(TARGET.x, y, TARGET.z) }),
      scatter: t => room.prop.traverse(mesh => {
        if (!mesh.isMesh) return;
        const [a, b] = [(mesh.id * 0.618) % 1 * 2 * Math.PI, 1 + (mesh.id * 0.377) % 1];
        const speed = Math.min(t, 1.1);
        mesh.position.x += Math.cos(a) * b * speed * 1.4;
        mesh.position.z += Math.sin(a) * b * speed * 1.4;
        mesh.position.y += Math.max(-0.2, b * 2.2 * speed - 3 * speed * speed);
        mesh.rotation.set(a * speed * 3, b * speed * 4, 0);
      }),
      pieces: share => room.prop.children.forEach((piece, i) => {
        const angle = i * 2.4, away = (0.35 + 0.05 * (i % 4)) * (1 - share);
        piece.position.set(Math.cos(angle) * away, -0.2 * (Math.floor(i / 4)) * (1 - share) + 0.5 * Math.sin(share * Math.PI), Math.sin(angle) * away);
        piece.rotation.set((1 - share) * angle, (1 - share) * angle * 0.7, 0);
      }),
      extra: (name, share) => {
        room.other ??= buildProp(name);
        room.root.add(room.other);
        room.other.position.set(1.5, 0, -2.4).lerp(v(0, 0.9, TARGET.z + 0.2), share);
        room.other.position.y += Math.sin(share * Math.PI) * 0.8;
        room.other.visible = share < 1;
      },
    };
  }

  stretch(mesh, color, width, from, to, reach) {
    const along = to.clone().sub(from);
    mesh.visible = true;
    mesh.position.copy(from);
    mesh.quaternion.setFromUnitVectors(v(0, 0, -1), along.clone().normalize());
    mesh.scale.set(width, width, along.length() * reach);
    mesh.material.color.set(color);
  }
}

function dot() {
  const canvas = Object.assign(document.createElement('canvas'), { width: 32, height: 32 }), context = canvas.getContext('2d');
  const glow = context.createRadialGradient(16, 16, 0, 16, 16, 16);
  glow.addColorStop(0, '#ffffff');
  glow.addColorStop(1, '#ffffff00');
  context.fillStyle = glow;
  context.fillRect(0, 0, 32, 32);
  return new THREE.CanvasTexture(canvas);
}

// One cloud of points whose shape depends only on the kind and the time.
function particles() {
  const geometry = new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array(COUNT * 3), 3));
  const points = new THREE.Points(geometry, new THREE.PointsMaterial({ map: dot(), size: 0.06, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }));
  points.frustumCulled = false;
  const seeds = Array.from({ length: COUNT }, (_, i) => [0.618, 0.755, 0.57].map(step => (i * step) % 1));
  const shapes = {
    burst: (a, b, c, t) => { const r = (0.2 + b) * 1.5 * (1 - Math.exp(-3 * t)), angle = a * 6.28, up = c * 2 - 1; return [Math.cos(angle) * r * (1 - up * up * 0.5), up * r - 0.8 * t * t, Math.sin(angle) * r]; },
    rise: (a, b, c, t) => { const angle = a * 6.28 + t * 2, r = 0.25 + 0.3 * b; return [Math.cos(angle) * r, ((c + t * 0.5) % 1) * 1.8 - 0.9, Math.sin(angle) * r]; },
    ring: (a, b, c, t) => { const angle = a * 6.28, r = 0.2 + t * 1.6; return [Math.cos(angle) * r, b * 0.12 * (1 - t), Math.sin(angle) * r]; },
    flames: (a, b, c, t) => { const k = (c + t * 1.1) % 1, r = 0.26 * (1 - k) * Math.sqrt(b), angle = a * 6.28; return [Math.cos(angle) * r, k * 1.5 - 0.8, Math.sin(angle) * r]; },
    tip: (a, b, c, t) => { const angle = a * 6.28 + t, r = 0.05 + 0.05 * b, up = c * 2 - 1; return [Math.cos(angle) * r, up * r, Math.sin(angle) * r]; },
  };
  return {
    points,
    draw(color, kind, t, { from, at }) {
      const positions = geometry.attributes.position;
      const along = from && at && at.clone().sub(from);
      seeds.forEach(([a, b, c], i) => {
        let [x, y, z] = [0, 0, 0];
        if (shapes[kind]) { [x, y, z] = shapes[kind](a, b, c, t); x += at.x; y += at.y; z += at.z; } else {
          // These go from the wand to the target.
          const k = { cone: (c + t * 2.2) % 1, wave: Math.min(1, t * 1.8) - 0.08 * c, fly: t - 0.1 * c, path: (c + t * 0.25) % 1 }[kind];
          const wide = { cone: 0.75 * k, wave: 1.3 * k, fly: 0.12, path: 0.05 }[kind];
          x = from.x + along.x * k + (a * 2 - 1) * wide;
          y = kind === 'path' ? 0.05 + 0.1 * b : from.y + along.y * k + (b * 2 - 1) * wide * (kind === 'wave' ? 0.9 : 0.4);
          z = from.z + along.z * k;
        }
        positions.setXYZ(i, x, y, z);
      });
      positions.needsUpdate = true;
      points.material.color.set(color);
      points.material.opacity = kind === 'burst' ? Math.max(0, 1 - t / 1.2) : 0.9;
      points.visible = true;
    },
  };
}
