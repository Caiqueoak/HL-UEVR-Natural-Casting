// Head and hands follow the recorded poses. Torso, shoulders and arms are an
// estimate solved from them; the headset does not track these joints.
import * as THREE from 'three';
import { Hand } from './hand.js';
import { SPECTATOR_ONLY } from './layers.js';
import { palmNormal, toScene, directionToScene } from './space.js';
import { ellipsoid, limb, material, translucent } from './shapes.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const UPPER_ARM = 0.30, FOREARM = 0.265;

export class Mannequin {
  constructor(scene) {
    const cloth = material(0x56657c), dark = material(0x3c485a), skin = material(0xd3a688);
    this.body = new THREE.Group();
    scene.add(this.body);
    this.buildHead(skin);
    this.buildTorso(cloth, dark, skin);
    this.arms = { right: this.buildArm(scene, 1, cloth, skin), left: this.buildArm(scene, -1, cloth, skin) };
    // Players in the headset have a body of their own; only the hands are drawn there.
    const parts = Object.values(this.arms).flatMap(({ upper, lower, cuff }) => [upper.group, lower.group, cuff.group]);
    for (const part of [this.body, ...parts]) part.traverse(mesh => mesh.layers.set(SPECTATOR_ONLY));
  }

  // Seen from behind, a solid body would hide the hands in front of it.
  makeBodyTranslucent() {
    const meshes = [];
    for (const part of [this.body, ...Object.values(this.arms).flatMap(arm => [arm.upper.group, arm.lower.group])]) {
      part.traverse(object => { if (object.isMesh) meshes.push(object); });
    }
    translucent(meshes, mesh => Object.assign(mesh.material.clone(), { transparent: true, opacity: 0.32 }));
  }

  buildHead(skin) {
    const head = this.head = new THREE.Group();
    this.body.add(head);
    ellipsoid(head, skin, [0.077, 0.108, 0.095], [0, 0.02, 0.055]);
    ellipsoid(head, skin, [0.055, 0.055, 0.06], [0, -0.055, 0.03]);
    ellipsoid(head, skin, [0.011, 0.018, 0.016], [0, -0.022, -0.042]);
    for (const side of [-1, 1]) ellipsoid(head, skin, [0.01, 0.027, 0.018], [side * 0.077, 0, 0.065]);
    ellipsoid(head, material(0x3a2c25, { roughness: 0.95 }), [0.082, 0.085, 0.098], [0, 0.058, 0.068]);
    // The headset marks the tracked head position.
    const headset = new THREE.Mesh(new THREE.CapsuleGeometry(0.042, 0.085, 8, 24), material(0xf1f3f6, { roughness: 0.4 }));
    headset.rotation.z = Math.PI / 2;
    headset.scale.z = 0.9;
    headset.position.set(0, 0.004, -0.045);
    head.add(headset);
    for (const side of [-1, 1]) ellipsoid(head, material(0x1c2027), [0.012, 0.018, 0.006], [side * 0.045, 0.004, -0.082]);
    const strap = new THREE.Mesh(new THREE.TorusGeometry(0.092, 0.007, 10, 48), material(0x2b303a));
    strap.rotation.x = Math.PI / 2;
    strap.scale.set(0.92, 1.12, 1.6);
    strap.position.set(0, 0.016, 0.055);
    head.add(strap);
  }

  buildTorso(cloth, dark, skin) {
    const at = (radius, height, depth) => [radius, height, depth];
    limb(this.body, skin, 0.052, 0.048).between(v(0, 1.44, 0.075), v(0, 1.57, 0.06));
    const profile = [at(0.002, 0.90), at(0.150, 0.905), at(0.150, 0.98), at(0.128, 1.10), at(0.146, 1.24),
      at(0.158, 1.34), at(0.135, 1.42), at(0.085, 1.465), at(0.045, 1.485)].map(([x, y]) => new THREE.Vector2(x, y));
    const curve = new THREE.SplineCurve(profile).getPoints(60);
    const torso = new THREE.Mesh(new THREE.LatheGeometry(curve, 48), cloth);
    torso.scale.set(1.12, 1, 0.72);
    torso.position.z = 0.075;
    this.body.add(torso);
    for (const side of [-1, 1]) {
      limb(this.body, cloth, 0.055, 0.058).between(v(side * 0.05, 1.425, 0.075), v(side * 0.175, 1.40, 0.075));
      limb(this.body, dark, 0.082, 0.056).between(v(side * 0.085, 0.90, 0.075), v(side * 0.10, 0.50, 0.06));
      limb(this.body, dark, 0.054, 0.036).between(v(side * 0.10, 0.50, 0.06), v(side * 0.105, 0.09, 0.09));
      ellipsoid(this.body, material(0x1f2630), [0.043, 0.036, 0.12], [side * 0.107, 0.036, 0.045]);
    }
  }

  buildArm(scene, side, cloth, skin) {
    return {
      side,
      shoulder: v(side * 0.185, 1.395, 0.075),
      upper: limb(scene, cloth, 0.052, 0.043),
      lower: limb(scene, cloth, 0.043, 0.031),
      cuff: limb(scene, skin, 0.029, 0.026),
      hand: new Hand(scene, side === 1),
    };
  }

  update(frame, head, rightHanded) {
    this.head.position.copy(toScene(head));
    const hands = rightHanded ? { right: frame.wand, left: frame.off } : { right: frame.off, left: frame.wand };
    for (const [name, controller] of Object.entries(hands)) {
      this.updateArm(this.arms[name], controller, name === 'right');
      this.arms[name].hand.wand.group.visible = controller === frame.wand;
    }
  }

  updateArm(arm, controller, isRight) {
    arm.hand.setPose(toScene(controller.location), directionToScene(controller.direction), palmNormal(controller, isRight));
    const wrist = arm.hand.wristPosition();
    const shoulder = reachingShoulder(arm.shoulder, wrist);
    const elbow = solveElbow(shoulder, wrist, arm.side);
    arm.upper.between(shoulder, elbow);
    const cuff = elbow.clone().lerp(wrist, 0.78);
    arm.lower.between(elbow, cuff);
    arm.cuff.between(cuff, wrist);
  }

  showPalms(visible) { for (const { hand } of Object.values(this.arms)) hand.palmArrow.visible = visible; }

  setInputs(inputs, rightHanded) {
    const wand = rightHanded ? 'right' : 'left', off = rightHanded ? 'left' : 'right';
    this.arms[wand].hand.setInputs({ trigger: inputs.wandTrigger, grip: inputs.wandGrip });
    this.arms[off].hand.setInputs({ trigger: inputs.offTrigger, grip: inputs.offGrip });
  }
}

// The shoulder girdle follows a far reach by a few centimetres.
function reachingShoulder(rest, wrist) {
  const excess = Math.max(0, rest.distanceTo(wrist) - (UPPER_ARM + FOREARM) * 0.92);
  return rest.clone().add(wrist.clone().sub(rest).normalize().multiplyScalar(Math.min(excess, 0.09)));
}

function solveElbow(shoulder, wrist, side) {
  const reach = wrist.clone().sub(shoulder);
  const axis = reach.clone().normalize();
  const distance = Math.min(reach.length(), (UPPER_ARM + FOREARM) * 0.999);
  const along = (UPPER_ARM ** 2 - FOREARM ** 2 + distance ** 2) / (2 * distance);
  const bend = Math.sqrt(Math.max(0, UPPER_ARM ** 2 - along ** 2));
  // Elbows hang down, slightly outward and back.
  const pole = v(side * 0.45, -1, 0.35);
  pole.addScaledVector(axis, -pole.dot(axis)).normalize();
  return shoulder.clone().addScaledVector(axis, along).addScaledVector(pole, bend);
}
