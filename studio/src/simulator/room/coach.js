// A figure beside the player that repeats the reference motion. It faces the same
// way as the player, so the movement can be copied without mirroring it.
import * as THREE from 'three';
import { Mannequin } from '../../scene/mannequin.js';
import { onlyInHeadset } from '../screens/board.js';

const PLACE = [1.15, 0, -1.7], SPEED = 0.6, PAUSE = 0.7;

export class Coach {
  constructor(scene) {
    this.root = new THREE.Group();
    this.root.position.set(...PLACE);
    this.root.rotation.y = -0.35; // a little to the side, so the body does not hide the hands
    this.figure = new Mannequin(this.root);
    onlyInHeadset(this.root);
    this.root.visible = false;
    scene.add(this.root);
  }

  load(gesture, rightHanded) {
    const all = gesture.clips[rightHanded ? 'right' : 'left'].frames, [from, to] = gesture.span;
    Object.assign(this, { gesture, rightHanded, time: 0, frames: all.filter(({ time }) => time >= from - 0.01 && time <= to + 0.01) });
  }

  update(dt) {
    if (!this.root.visible || !this.frames?.length) return;
    const [first, last] = [this.frames[0].time, this.frames.at(-1).time];
    this.time += dt * SPEED;
    if (this.time > last - first + PAUSE) this.time = 0;
    const frame = this.frames.find(({ time }) => time - first >= this.time) ?? this.frames.at(-1);
    this.figure.update(frame, this.gesture.head, this.rightHanded);
    this.figure.setInputs(frame.inputs, this.rightHanded);
  }
}
