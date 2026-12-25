// The recent path of the wand hand while RT is held.
import * as THREE from 'three';
import { COLORS } from '../../scene/colors.js';
import { toScene } from '../../scene/space.js';

const LENGTH = 240;

export class Trail {
  constructor(scene) {
    this.positions = new THREE.BufferAttribute(new Float32Array(LENGTH * 3), 3);
    const geometry = new THREE.BufferGeometry().setAttribute('position', this.positions);
    this.line = new THREE.Line(geometry, new THREE.LineBasicMaterial({ color: COLORS.trail }));
    this.line.frustumCulled = false;
    this.clear();
    scene.add(this.line);
  }

  clear() { this.points = []; this.drawing = false; this.update(); }

  add(location, drawing) {
    if (drawing && !this.drawing) this.points = [];
    this.drawing = drawing;
    if (!drawing) return;
    this.points.push(toScene(location));
    if (this.points.length > LENGTH) this.points.shift();
    this.update();
  }

  update() {
    this.points.forEach((point, i) => this.positions.setXYZ(i, point.x, point.y, point.z));
    this.positions.needsUpdate = true;
    this.line.geometry.setDrawRange(0, this.points.length);
  }
}
