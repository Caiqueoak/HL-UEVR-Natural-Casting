// Shows at the wand that a spell is ready again: a green ring grows and fades. The game animates the icon of the spell there.
import * as THREE from 'three';

const COOLDOWN = 3; // seconds; stands in for the cooldown that the game gives each spell
const SECONDS = 0.9;
const RADIUS = 0.05;
const NO_COOLDOWN = 'spell:Spell_PewPew';

export class WandReady {
  constructor(scene) {
    const material = new THREE.MeshBasicMaterial({ color: '#37f08a', transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide });
    this.ring = new THREE.Mesh(new THREE.TorusGeometry(RADIUS, 0.006, 8, 40), material);
    this.ring.name = 'wand ready';
    scene.add(this.ring);
    this.clear();
  }

  // A spell went out, so its cooldown starts.
  cast(output) {
    if (output.startsWith('spell:') && output !== NO_COOLDOWN) this.waits.set(output, COOLDOWN);
  }

  clear() {
    this.waits = new Map();
    this.time = undefined;
    this.ring.visible = false;
  }

  // `tip` and `eyes` are places in the scene; the ring faces the player.
  update(dt, tip, eyes) {
    if (this.countDown(dt)) this.time = 0;
    else if (this.time !== undefined) this.time += dt;
    this.ring.visible = this.time < SECONDS;
    if (!this.ring.visible) return;
    const share = this.time / SECONDS;
    this.ring.position.copy(tip);
    this.ring.lookAt(eyes);
    this.ring.scale.setScalar(0.3 + 1.7 * share);
    this.ring.material.opacity = Math.sin(Math.PI * share);
  }

  // Tells whether a cooldown just ended.
  countDown(dt) {
    let ended = false;
    for (const [output, left] of this.waits) {
      if (left > dt) this.waits.set(output, left - dt);
      else { this.waits.delete(output); ended = true; }
    }
    return ended;
  }
}
