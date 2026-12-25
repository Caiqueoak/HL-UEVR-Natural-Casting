// Axis mapping. UEVR and the adapter use centimetres with x forward, y right and
// z up (left-handed). Three.js is right-handed: x right, y up, -z forward.
import { Vector3 } from 'three';

export const WAND_LENGTH = 0.2; // metres from the hand to the drawn tip

export const toScene = ([forward, right, up]) => new Vector3(right / 100, up / 100, -forward / 100);
export const directionToScene = ([forward, right, up]) => new Vector3(right, up, -forward).normalize();

// The palm normal follows the adapter: minus the right vector on the right hand.
export function palmNormal(controller, rightHand) {
  return directionToScene(controller.right).multiplyScalar(rightHand ? -1 : 1);
}
