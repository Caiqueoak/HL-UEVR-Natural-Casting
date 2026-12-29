// The training room: one target in front of the player and the running spell.
import * as THREE from 'three';
import { Board } from '../screens/board.js';
import { buildProp, buildRoom, dispose } from './props.js';
import { effectOf } from './effects.js';
import { particles } from './particles.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
export const TARGET = v(0, 0, -3.1);
const ANY_SPELL = 'spell:Spell_PewPew';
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
    this.ice = new THREE.Mesh(new THREE.IcosahedronGeometry(1, 0), new THREE.MeshStandardMaterial({ roughness: 0.08, metalness: 0.1, transparent: true, flatShading: true, depthWrite: false }));
    this.ice.position.copy(TARGET).setY(0.9);
    this.ice.scale.set(0.55, 1.05, 0.45);
    this.banner = new Board(1400, 260, 2.8);
    this.banner.mesh.position.set(0, 2.45, -3.3);
    this.root.add(this.tipLight, this.flashLight, this.sparkle.points, this.ray, this.bolt, this.dome, this.ice, this.banner.mesh);
    scene.add(this.root);
    this.tip = v(0.2, 1.3, -0.5);
    this.along = v(0, 0, -1);
    this.setTarget(ANY_SPELL);
  }

  get visible() { return this.root.visible; }

  enter() { this.root.visible = true; }

  leave() { this.reset(); this.root.visible = false; }

  // Sets the room up for the spell the player is about to try.
  setTarget(output) { this.wanted = effectOf(output ?? ANY_SPELL) ?? effectOf(ANY_SPELL); this.reset(); } // free play asks for nothing

  play(output) {
    if (!effectOf(output)) return;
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
    this.sparkle.points.visible = this.ray.visible = this.bolt.visible = this.dome.visible = this.ice.visible = false;
    this.cloak(1);
  }

  place(effect, name = effect.prop) {
    if (this.prop) dispose(this.prop);
    if (this.other) { dispose(this.other); this.other = undefined; }
    this.prop = buildProp(name);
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
      // A faceted shell of ice closes around the target.
      encase: (color, opacity) => {
        room.ice.visible = opacity > 0;
        room.ice.material.color.set(color);
        room.ice.material.opacity = opacity;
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
