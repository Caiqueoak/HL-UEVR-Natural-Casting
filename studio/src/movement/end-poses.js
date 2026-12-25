// Translucent hands that always show where a movement starts and where it ends.
import * as THREE from 'three';
import { Hand } from '../scene/hand.js';
import { COLORS } from '../scene/colors.js';
import { movementFrames } from './motion-path.js';
import { directionToScene, palmNormal, toScene } from '../scene/space.js';

const ENDS = [['start', COLORS.start], ['end', COLORS.end]];

export class EndPoses {
  constructor(scene, { texts = { start: 'Start', end: 'End' }, labelScale = 1 } = {}) {
    this.ghosts = ENDS.flatMap(([end, color]) => ['right', 'left'].map(side => {
      const hand = new Hand(scene, side === 'right');
      hand.makeGhost(color);
      const label = textSprite(texts[end], color);
      label.scale.multiplyScalar(labelScale);
      scene.add(label);
      return { end, side, hand, label };
    }));
  }

  // Only hands that take part in the movement get a start and an end.
  rebuild(gesture, clip, rightHanded) {
    const during = movementFrames(gesture, clip);
    this.frames = { start: during[0], end: during.at(-1) };
    for (const ghost of this.ghosts) {
      const role = (ghost.side === 'right') === rightHanded ? 'wand' : 'off';
      const controller = this.frames[ghost.end][role];
      ghost.moves = during.some(frame => differs(frame[role], during[0][role]));
      ghost.hand.wand.group.visible = role === 'wand';
      ghost.hand.setPose(toScene(controller.location), directionToScene(controller.direction), palmNormal(controller, ghost.side === 'right'));
      const [start, end] = ['start', 'end'].map(name => toScene(this.frames[name][role].location));
      const together = ghost.end === 'end' && start.distanceTo(end) < 0.12;
      ghost.label.position.copy(ghost.end === 'end' ? end : start);
      ghost.label.position.y += 0.1;
      ghost.label.center.y = together ? -0.35 : 0.5; // one above the other from any side
    }
    this.showAt(undefined);
  }

  // The solid hand replaces the ghost it is resting on.
  showAt(time) {
    for (const { end, hand, label, moves } of this.ghosts) {
      const covered = time !== undefined && (end === 'start' ? time <= this.frames.start.time : time >= this.frames.end.time);
      hand.root.visible = moves && !covered;
      label.visible = moves;
    }
  }

  showPalms(visible) { for (const { hand } of this.ghosts) hand.palmArrow.visible = visible; }
}

function differs(a, b) {
  return ['location', 'direction', 'right'].some(key => a[key].some((value, i) => Math.abs(value - b[key][i]) > (key === 'location' ? 0.5 : 0.05)));
}

function textSprite(text, color) {
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 96;
  const context = canvas.getContext('2d');
  context.font = '600 60px system-ui, sans-serif';
  context.textAlign = 'center';
  context.textBaseline = 'middle';
  context.lineWidth = 12;
  context.strokeStyle = '#12161d';
  context.strokeText(text, 128, 48);
  context.fillStyle = `#${color.toString(16).padStart(6, '0')}`;
  context.fillText(text, 128, 48);
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(canvas), depthTest: false }));
  sprite.renderOrder = 11;
  sprite.scale.set(0.107, 0.04, 1);
  return sprite;
}
