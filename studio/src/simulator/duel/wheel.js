// The item wheel: a ring of items around the left hand, taken with a grip.
import * as THREE from 'three';
import { Board } from '../screens/board.js';
import { ITEMS } from './game.js';
import { vial } from '../room/gear.js';

const RADIUS = 0.15, REACH = 0.08; // metres

export class Wheel {
  constructor(scene) {
    this.root = new THREE.Group();
    this.items = ITEMS.map((item, i) => {
      const angle = i / ITEMS.length * 2 * Math.PI, model = vial(item.color);
      model.position.set(Math.sin(angle) * RADIUS, Math.cos(angle) * RADIUS, 0);
      this.root.add(model);
      return { item, model };
    });
    this.label = new Board(600, 90, 0.42);
    this.label.mesh.layers.set(0);
    this.label.mesh.position.y = RADIUS + 0.1;
    this.root.add(this.label.mesh);
    this.root.visible = false;
    scene.add(this.root);
  }

  get open() { return this.root.visible; }

  show(place, eyes) {
    this.root.position.copy(place);
    this.root.lookAt(eyes);
    this.root.updateMatrixWorld();
    this.root.visible = true;
    this.point([]);
  }

  close() { this.root.visible = false; }

  // Lights the item closest to one of the hands and returns it with that hand's index.
  point(hands) {
    let near;
    for (const entry of this.items) {
      const at = entry.model.getWorldPosition(new THREE.Vector3());
      hands.forEach((hand, index) => {
        const distance = hand.distanceTo(at);
        if (distance < REACH && !(near?.distance < distance)) near = { ...entry, index, distance };
      });
    }
    for (const { model } of this.items) model.scale.setScalar(model === near?.model ? 1.5 : 1);
    const text = near?.item.title ?? 'Agarre um item com o grip';
    this.label.show(text, () => this.label.write(text, 0, 20, 40, near ? '#ffd078' : '#f2f5fa', { weight: 650, align: 'center' }));
    return near;
  }
}
