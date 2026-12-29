// The panels on the left hand, drawn where the mod hangs them: ahead of the fingers, clear of the sleeve.
// Which of them are up comes from the mod's rules. The ring on the wand is the cooldown of the spell icon.
import * as THREE from 'three';
import { directionToScene, toScene } from '../../scene/space.js';
import { Board } from '../screens/board.js';

const UP = new THREE.Vector3(0, 1, 0);
const COOLDOWN_SECONDS = 3; // the game's cooldowns differ by spell; this stands in for them
const READY_SECONDS = 0.85; // as long as the mod keeps the icon green
const WITHOUT_COOLDOWN = 'spell:Spell_PewPew';
const COOLING = 0xff4545, READY = 0x65e897;
const AHEAD = 0.13; // metres past the controller, so that the drawn hand does not cover a panel

// `up` and `side` are metres from the point ahead of the hand.
const PANELS = {
  map: { width: 256, height: 256, metres: 0.07, up: 0.11, side: 0, draw: drawMap },
  health: { width: 320, height: 64, metres: 0.1, up: 0.055, side: 0, draw: drawHealth },
  broom: { width: 320, height: 96, metres: 0.1, up: 0.02, side: 0, draw: drawBroom },
  item: { width: 160, height: 160, metres: 0.045, up: 0.055, side: 0.085, draw: drawItem },
};

export class Hud {
  constructor(scene) {
    this.root = new THREE.Group();
    this.panels = Object.fromEntries(Object.entries(PANELS).map(([name, panel]) => [name, build(panel)]));
    this.ring = new THREE.Mesh(new THREE.TorusGeometry(0.022, 0.004, 10, 32), new THREE.MeshBasicMaterial());
    this.root.add(...Object.values(this.panels).map(({ mesh }) => mesh), this.ring);
    scene.add(this.root);
    this.clear();
  }

  clear() {
    this.cooling = 0;
    this.ready = 0;
    this.ring.visible = false;
    this.show({});
  }

  show(shown) {
    for (const [name, board] of Object.entries(this.panels)) board.mesh.visible = Boolean(shown[name]);
  }

  cool(output) {
    if (!output.startsWith('spell:') || output === WITHOUT_COOLDOWN) return;
    this.cooling = COOLDOWN_SECONDS;
    this.ready = 0;
  }

  // `left` and `wand` are the hands as seen from the head; `eyes` is the head in the scene.
  update(dt, { left, wand, eyes }) {
    this.place(left, eyes);
    this.tickCooldown(dt);
    this.ring.visible = this.cooling > 0 || this.ready > 0;
    if (!this.ring.visible) return;
    const along = directionToScene(wand.direction);
    this.ring.position.copy(toScene(wand.location)).addScaledVector(along, 0.2);
    this.ring.lookAt(this.ring.position.clone().add(along));
    this.ring.material.color.set(this.cooling > 0 ? COOLING : READY);
  }

  place(left, eyes) {
    const ahead = toScene(left.location).addScaledVector(directionToScene(left.direction), AHEAD);
    const sideways = new THREE.Vector3().subVectors(ahead, eyes).cross(UP).normalize();
    for (const [name, { up, side }] of Object.entries(PANELS)) {
      const { mesh } = this.panels[name];
      mesh.position.copy(ahead).addScaledVector(UP, up).addScaledVector(sideways, side);
      mesh.lookAt(eyes);
    }
  }

  tickCooldown(dt) {
    if (this.cooling > 0) {
      this.cooling = Math.max(0, this.cooling - dt);
      if (!this.cooling) this.ready = READY_SECONDS;
    } else this.ready = Math.max(0, this.ready - dt);
  }
}

// A panel is also on the page, so it shows without the headset.
function build({ width, height, metres, draw }) {
  const board = new Board(width, height, metres);
  board.mesh.layers.set(0);
  board.show('panel', context => draw(context, width, height));
  return board;
}

function drawMap(context, size) {
  const middle = size / 2;
  context.fillStyle = '#d8c9a3';
  context.beginPath();
  context.arc(middle, middle, middle - 6, 0, 2 * Math.PI);
  context.fill();
  context.strokeStyle = '#6b5636';
  context.lineWidth = 8;
  context.stroke();
  context.beginPath();
  context.moveTo(40, 170); context.lineTo(100, 120); context.lineTo(150, 150); context.lineTo(215, 80);
  context.stroke();
  context.fillStyle = '#8c2f2f';
  context.beginPath();
  context.moveTo(middle, middle - 24); context.lineTo(middle + 16, middle + 18); context.lineTo(middle - 16, middle + 18);
  context.fill();
}

function drawHealth(context, width, height) {
  context.fillStyle = '#1d1a16';
  context.fillRect(0, 0, width, height);
  context.fillStyle = '#c8362f';
  context.fillRect(8, 8, (width - 16) * 0.7, height - 16);
}

function drawBroom(context, width, height) {
  context.fillStyle = '#1d1a16';
  context.fillRect(0, 0, width, height);
  context.strokeStyle = '#c79a5b';
  context.lineWidth = 8;
  context.beginPath();
  context.moveTo(24, 28); context.lineTo(width - 80, 28);
  context.stroke();
  context.fillStyle = '#8a6a3a';
  context.fillRect(width - 80, 12, 56, 32);
  context.fillStyle = '#4fb4ff';
  context.fillRect(24, 60, (width - 48) * 0.8, 18);
}

function drawItem(context, width, height) {
  context.fillStyle = '#1d1a16';
  context.fillRect(0, 0, width, height);
  context.fillStyle = '#3ddc6f';
  context.beginPath();
  context.arc(width / 2, height * 0.62, width * 0.27, 0, 2 * Math.PI);
  context.fill();
  context.fillStyle = '#dfeaf2';
  context.fillRect(width / 2 - 16, 18, 32, 46);
}
