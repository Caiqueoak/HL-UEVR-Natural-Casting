// What the player sees while wearing the headset: the Studio scene around them,
// at the size and place of their own hands, and a panel with the task and result.
import * as THREE from 'three';
import { HEADSET_PANEL } from '../layers.js';
import { toScene } from '../space.js';

const WIDTH = 1200, HEIGHT = 800, MARGIN = 56;
const PANEL_METRES = 1.35, PANEL_AT = [150, 0, 20]; // from the eyes, in UEVR centimetres
const TONES = { hit: '#37d67a', other: '#ffb84d', nothing: '#96a2b3', bad: '#ff7a70' };

export class HeadsetView {
  constructor(scene) {
    this.scene = scene;
    this.rig = new THREE.Group();
    this.camera = new THREE.PerspectiveCamera(70, 1, 0.02, 50);
    this.rig.add(this.camera);
    this.panel = new Panel();
    scene.add(this.rig, this.panel.mesh);
  }

  // `onFrame` gets every headset frame before it is drawn.
  async start(session, onFrame) {
    // A renderer of its own: the page's canvas keeps showing the scene.
    this.renderer ??= new THREE.WebGLRenderer({ antialias: true });
    const { renderer } = this;
    renderer.xr.enabled = true;
    renderer.xr.setReferenceSpaceType(session.enabledFeatures?.includes('local-floor') === false ? 'local' : 'local-floor');
    await renderer.xr.setSession(session);
    session.addEventListener('end', () => renderer.setAnimationLoop(null));
    renderer.setAnimationLoop((time, frame) => {
      if (!frame) return;
      onFrame(time, frame, renderer.xr.getReferenceSpace());
      renderer.render(this.scene, this.camera);
    });
  }

  // Lines the scene up so that the mannequin's head is where `anchor` is.
  place(anchor, origin) {
    const { position, turn } = sceneFromRoom(anchor, origin);
    this.rig.position.copy(position);
    this.rig.rotation.y = turn;
    this.panel.mesh.position.copy(toScene(origin.map((value, i) => value + PANEL_AT[i])));
  }
}

// The move from the room to the scene; the counterpart of `seenFromHead`.
export function sceneFromRoom(anchor, origin) {
  const turn = Math.atan2(anchor.direction[1], anchor.direction[0]);
  const position = toScene(origin).sub(toScene(anchor.location).applyAxisAngle(new THREE.Vector3(0, 1, 0), turn));
  return { position, turn };
}

class Panel {
  constructor() {
    this.canvas = document.createElement('canvas');
    this.canvas.width = WIDTH;
    this.canvas.height = HEIGHT;
    this.texture = new THREE.CanvasTexture(this.canvas);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.texture.anisotropy = 4;
    this.mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(PANEL_METRES, PANEL_METRES * HEIGHT / WIDTH),
      new THREE.MeshBasicMaterial({ map: this.texture }),
    );
    this.mesh.layers.set(HEADSET_PANEL[0]);
    this.mesh.layers.enable(HEADSET_PANEL[1]);
  }

  // `result` is { text, tone }; the panel is only redrawn when something changed.
  show(content) {
    const key = JSON.stringify(content);
    if (key === this.key) return;
    this.key = key;
    const { heading, title, movement, rows, result, help } = content;
    const context = this.canvas.getContext('2d');
    context.fillStyle = '#1a2029';
    context.fillRect(0, 0, WIDTH, HEIGHT);
    context.textBaseline = 'top';
    const write = (text, y, size, color, { x = MARGIN, weight = 400 } = {}) => {
      context.font = `${weight} ${size}px system-ui, sans-serif`;
      context.fillStyle = color;
      for (const line of wrapped(text, WIDTH - MARGIN - x, part => context.measureText(part).width)) {
        context.fillText(line, x, y);
        y += size * 1.3;
      }
      return y;
    };
    write(heading, 36, 30, '#96a2b3');
    let y = write(title, 78, 68, '#e4e9f0', { weight: 650 });
    y = write(movement, y + 4, 38, '#e4e9f0') + 14;
    for (const [term, value] of rows) {
      write(term, y, 32, '#96a2b3');
      y = write(value, y, 32, '#e4e9f0', { x: MARGIN + 170 }) + 6;
    }
    if (result.text) write(result.text, 560, 72, TONES[result.tone] ?? '#e4e9f0', { weight: 650 });
    write(help, HEIGHT - 64, 31, '#96a2b3');
    this.texture.needsUpdate = true;
  }
}

export function wrapped(text, width, measure) {
  const lines = [''];
  for (const word of text.split(' ')) {
    const longer = lines.at(-1) ? `${lines.at(-1)} ${word}` : word;
    if (lines.at(-1) && measure(longer) > width) lines.push(word);
    else lines[lines.length - 1] = longer;
  }
  return lines;
}
