// Translucent hands that always show where a movement starts and where it ends.
import * as THREE from 'three';
import { Hand } from './hand.js';
import { COLORS } from './colors.js';
import { directionToScene, palmNormal, toScene } from './space.js';

const ENDS = [['start', 'Start', COLORS.start], ['end', 'End', COLORS.end]];

export class EndPoses {
  constructor(scene) {
    this.ghosts = ENDS.flatMap(([end, text, color]) => ['right', 'left'].map(side => {
      const hand = new Hand(scene, side === 'right');
      hand.makeGhost(color);
      const label = textSprite(text, color);
      scene.add(label);
      return { end, side, hand, label };
    }));
  }

  // Only hands that take part in the movement get a start and an end.
  rebuild(gesture, clip, rightHanded) {
    const during = clip.frames.filter(frame => frame.time >= gesture.span[0] - 0.001 && frame.time <= gesture.span[1] + 0.001);
    this.frames = { start: during[0], end: during.at(-1) };
    for (const ghost of this.ghosts) {
      const role = (ghost.side === 'right') === rightHanded ? 'wand' : 'off';
      const controller = this.frames[ghost.end][role];
      ghost.moves = during.some(frame => differs(frame[role], during[0][role]));
      ghost.hand.setPose(toScene(controller.location), directionToScene(controller.direction), palmNormal(controller, ghost.side === 'right'));
      const offset = ghost.end === 'start' ? 0.10 : 0.13; // apart when both ends share a place
      ghost.label.position.copy(toScene(controller.location)).add(new THREE.Vector3(0, offset, 0));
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
  sprite.scale.set(0.107, 0.04, 1);
  return sprite;
}
