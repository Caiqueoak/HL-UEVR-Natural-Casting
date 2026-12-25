// A gripping hand with a Quest 3S Touch Plus style controller. In local space
// +y is the controller's forward direction, +x the palm normal and z completes
// the frame. The controller pose is tracked data; the fingers are estimated.
import * as THREE from 'three';
import { arrow } from './arrow.js';
import { COLORS } from './colors.js';
import { ellipsoid, limb, material } from './shapes.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const SKIN = 0xd3a688, NAIL = 0xe9c9b6, SHELL = 0xeceff3, DARK = 0x23272f, ACTIVE = 0xffb020;

export class Hand {
  constructor(scene, isRight) {
    this.root = new THREE.Group();
    this.side = isRight ? 1 : -1;
    scene.add(this.root);
    this.buttons = {};
    this.buildController();
    this.buildPalm();
    this.fingers = [0, 1, 2, 3].map(i => this.buildFinger(i));
    this.thumb = this.buildThumb();
    this.palmArrow = arrow(0.15, COLORS.palm);
    this.root.add(this.palmArrow);
    this.wrist = v(-0.022, -0.075, 0);
    this.setInputs({});
  }

  makeGhost(color) {
    const ghost = material(color, { transparent: true, opacity: 0.4 });
    // Filling the depth first keeps overlapping fingers from showing through each other.
    const depth = new THREE.MeshBasicMaterial({ transparent: true, colorWrite: false });
    const meshes = [];
    this.root.traverse(object => { if (object.isMesh && object.parent !== this.palmArrow) meshes.push(object); });
    for (const mesh of meshes) {
      const mask = new THREE.Mesh(mesh.geometry, depth);
      mask.renderOrder = 1;
      mesh.renderOrder = 2;
      mesh.material = ghost;
      mesh.add(mask);
    }
  }

  // Thumb side of the hand in local z.
  get thumbSide() { return -this.side; }

  // The handle crosses the palm; the face with stick and buttons is on the thumb side.
  buildController() {
    const top = this.thumbSide;
    const shell = material(SHELL, { roughness: 0.45 }), dark = material(DARK, { roughness: 0.5 });
    limb(this.root, shell, 0.0165, 0.0155).between(v(0.012, 0.022, -top * 0.046), v(0.012, 0.040, top * 0.036));
    ellipsoid(this.root, shell, [0.0265, 0.030, 0.0165], [0.012, 0.050, top * 0.043]);
    ellipsoid(this.root, dark, [0.0225, 0.0255, 0.005], [0.012, 0.050, top * 0.0565]);
    const button = (name, geometry, position, rotation = [0, 0, 0]) => {
      const mesh = new THREE.Mesh(geometry, material(DARK, { roughness: 0.4 }));
      mesh.position.set(...position);
      mesh.rotation.set(...rotation);
      this.root.add(mesh);
      this.buttons[name] = mesh;
    };
    const faceUp = [Math.PI / 2, 0, 0];
    this.stick = new THREE.Group();
    this.stick.position.set(0.017, 0.058, top * 0.060);
    this.root.add(this.stick);
    const cap = new THREE.Mesh(new THREE.CylinderGeometry(0.008, 0.008, 0.004, 24), material(DARK, { roughness: 0.4 }));
    cap.rotation.set(...faceUp);
    cap.position.z = top * 0.007;
    this.stick.add(cap);
    this.buttons.stick = cap;
    for (const [i, y] of [0.036, 0.048].entries()) {
      button(`face${i}`, new THREE.CylinderGeometry(0.004, 0.004, 0.004, 20), [0.000, y, top * 0.0615], faceUp);
    }
    button('trigger', new THREE.CapsuleGeometry(0.0075, 0.012, 6, 16), [0.019, 0.073, top * 0.027], [0, 0, 1.3]);
    button('grip', new THREE.CapsuleGeometry(0.0045, 0.018, 6, 16), [0.0265, 0.036, top * 0.002], [Math.PI / 2, 0, 0]);
  }

  buildPalm() {
    const skin = this.skin = material(SKIN);
    ellipsoid(this.root, skin, [0.0155, 0.05, 0.041], [-0.017, -0.012, 0]);
    ellipsoid(this.root, skin, [0.016, 0.03, 0.018], [-0.006, -0.03, this.thumbSide * 0.026]);
    ellipsoid(this.root, skin, [0.0145, 0.034, 0.016], [-0.009, -0.026, -this.thumbSide * 0.024]);
    limb(this.root, skin, 0.026, 0.023).between(v(-0.022, -0.075, 0), v(-0.018, -0.045, 0));
  }

  buildFinger(index) {
    const lengths = [[0.040, 0.024, 0.019], [0.044, 0.027, 0.020], [0.041, 0.025, 0.019], [0.032, 0.019, 0.017]][index];
    const radius = [0.0085, 0.0088, 0.0083, 0.0073][index];
    const z = this.thumbSide * (0.031 - index * 0.0205);
    const knuckle = v(-0.018, [0.036, 0.034, 0.024, 0.010][index], z);
    const bones = lengths.map((_, i) => limb(this.root, this.skin, radius * (1 - i * 0.07), radius * (0.95 - i * 0.09)));
    const nail = ellipsoid(this.root, material(NAIL, { roughness: 0.35 }), [0.002, 0.0055, 0.0048]);
    return { index, lengths, knuckle, bones, nail };
  }

  buildThumb() {
    const bones = [[0.0125, 0.0105], [0.0105, 0.0095], [0.0092, 0.0078]].map(([a, b]) => limb(this.root, this.skin, a, b));
    return { bones, nail: ellipsoid(this.root, material(NAIL, { roughness: 0.35 }), [0.0055, 0.0065, 0.002]) };
  }

  // Angles are measured from the back of the hand toward the palm.
  curl(finger, angles) {
    let joint = finger.knuckle.clone(), angle = 0;
    finger.bones.forEach((bone, i) => {
      angle += angles[i];
      const next = joint.clone().add(v(Math.sin(angle), Math.cos(angle), 0).multiplyScalar(finger.lengths[i]));
      bone.between(joint, next);
      if (i === finger.bones.length - 1) {
        const outward = v(-Math.cos(angle), Math.sin(angle), 0);
        finger.nail.position.copy(joint).lerp(next, 0.72).addScaledVector(outward, 0.0062);
        finger.nail.rotation.z = -angle;
      }
      joint = next;
    });
  }

  setInputs({ trigger = false, grip = false, stick }) {
    this.curl(this.fingers[0], trigger ? [0.42, 1.00, 0.75] : [0.30, 0.78, 0.50]);
    this.fingers.slice(1).forEach((finger, i) => this.curl(finger, grip || i > 0 ? [0.78, 1.28, 1.05] : [0.62, 1.22, 0.95]));
    const side = this.thumbSide;
    const joints = [v(-0.012, -0.030, side * 0.030), v(-0.007, 0.004, side * 0.053), v(0.004, 0.032, side * 0.068), v(0.016, 0.055, side * 0.0745)];
    this.thumb.bones.forEach((bone, i) => bone.between(joints[i], joints[i + 1]));
    this.thumb.nail.position.set(0.013, 0.050, side * 0.0815);
    const light = (name, on) => {
      this.buttons[name].material.color.set(on ? ACTIVE : DARK);
      this.buttons[name].material.emissive.set(on ? ACTIVE : 0);
      this.buttons[name].material.emissiveIntensity = 0.5;
    };
    light('trigger', trigger);
    light('grip', grip);
    light('stick', Boolean(stick));
    this.stick.rotation.set(0, 0, 0);
    if (stick) this.stick.rotation.set(side * stick.y * 0.4, stick.x * 0.4, 0);
  }

  setPose(position, forward, palm) {
    const across = palm.clone().addScaledVector(forward, -palm.dot(forward)).normalize();
    this.root.position.copy(position);
    this.root.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(across, forward, across.clone().cross(forward)));
    this.root.updateMatrixWorld();
  }

  wristPosition() { return this.root.localToWorld(this.wrist.clone()); }
}
