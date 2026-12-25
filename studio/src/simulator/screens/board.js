// A flat board in the headset, drawn with a canvas. Only the headset shows it.
import * as THREE from 'three';
import { HEADSET_PANEL } from '../../scene/layers.js';

export class Board {
  constructor(width, height, metres) {
    this.canvas = Object.assign(document.createElement('canvas'), { width, height });
    this.context = this.canvas.getContext('2d');
    this.texture = new THREE.CanvasTexture(this.canvas);
    this.texture.colorSpace = THREE.SRGBColorSpace;
    this.texture.anisotropy = 4;
    this.mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(metres, metres * height / width),
      new THREE.MeshBasicMaterial({ map: this.texture, transparent: true }),
    );
    onlyInHeadset(this.mesh);
  }

  // Draws only when the content changed.
  show(content, draw) {
    const key = JSON.stringify(content);
    if (key === this.key) return;
    this.key = key;
    this.context.clearRect(0, 0, this.canvas.width, this.canvas.height);
    draw(this.context);
    this.texture.needsUpdate = true;
  }

  // Writes wrapped text and returns the height below it.
  write(text, x, y, size, color, { width = this.canvas.width - 2 * x, weight = 400, align = 'left' } = {}) {
    const { context } = this;
    Object.assign(context, { font: `${weight} ${size}px system-ui, sans-serif`, fillStyle: color, textBaseline: 'top', textAlign: align });
    for (const line of wrapped(text, width, part => context.measureText(part).width)) {
      context.fillText(line, align === 'center' ? x + width / 2 : x, y);
      y += size * 1.28;
    }
    return y;
  }
}

export function onlyInHeadset(object) {
  object.traverse(part => { part.layers.set(HEADSET_PANEL[0]); part.layers.enable(HEADSET_PANEL[1]); });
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
