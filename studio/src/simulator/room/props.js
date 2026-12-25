// What stands in the training room. Simple original shapes, built new every time
// so that an effect can change them freely.
import * as THREE from 'three';
import { ellipsoid, limb, material } from '../../scene/shapes.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const WOOD = 0x8a5f3a, DARK_WOOD = 0x5c3d25, STRAW = 0xc9a45c, METAL = 0x9aa3ad, CLOTH = 0x7a2e36, CLAY = 0xb8643f;

function box(parent, color, size, position, options) {
  const mesh = new THREE.Mesh(new THREE.BoxGeometry(...size), material(color, options));
  mesh.position.set(...position);
  parent.add(mesh);
  return mesh;
}
function part(parent, name, y = 0) {
  const group = new THREE.Group();
  group.name = name;
  group.position.y = y;
  parent.add(group);
  return group;
}
const bone = (parent, color, radius, a, b) => limb(parent, material(color), radius, radius).between(v(...a), v(...b));

const BUILDERS = {
  // Two halves, a head and a wand in the right hand: every one of them can move alone.
  dummy(root) {
    const lower = part(root, 'lower'), upper = part(root, 'upper', 1.02);
    box(lower, DARK_WOOD, [0.5, 0.06, 0.5], [0, 0.03, 0]);
    bone(lower, WOOD, 0.045, [0, 0.05, 0], [0, 1.0, 0]);
    ellipsoid(lower, material(CLOTH), [0.17, 0.2, 0.13], [0, 0.86, 0]);
    ellipsoid(upper, material(CLOTH), [0.2, 0.28, 0.15], [0, 0.2, 0]);
    for (const side of [-1, 1]) bone(upper, STRAW, 0.045, [side * 0.17, 0.34, 0], [side * 0.36, 0.1, 0.16]);
    ellipsoid(upper, material(STRAW), [0.12, 0.15, 0.12], [0, 0.62, 0]);
    for (const side of [-1, 1]) ellipsoid(upper, material(0x1d1510), [0.016, 0.02, 0.01], [side * 0.045, 0.65, 0.115]);
    const wand = part(upper, 'wand');
    wand.position.set(-0.36, 0.1, 0.18);
    bone(wand, DARK_WOOD, 0.01, [0, 0, 0], [0, 0.08, 0.3]);
  },
  // The duel's opponent: the dummy's parts under a dark robe, so the same effects move them.
  enemy(root) {
    const robe = material(0x23202e, { roughness: 0.95 }), lower = part(root, 'lower'), upper = part(root, 'upper', 1.02);
    const skirt = new THREE.Mesh(new THREE.CylinderGeometry(0.17, 0.32, 1.02, 24), robe);
    skirt.position.y = 0.51;
    lower.add(skirt);
    ellipsoid(upper, robe, [0.21, 0.32, 0.15], [0, 0.18, 0]);
    for (const side of [-1, 1]) {
      bone(upper, 0x23202e, 0.055, [side * 0.18, 0.36, 0], [side * 0.36, 0.12, 0.2]);
      ellipsoid(upper, material(0xd8b59a), [0.035, 0.035, 0.04], [side * 0.36, 0.1, 0.22]);
      ellipsoid(upper, material(0xff5a3c, { emissive: 0xff3a1c, emissiveIntensity: 0.9 }), [0.014, 0.01, 0.01], [side * 0.04, 0.63, 0.115]);
    }
    ellipsoid(upper, material(0xbfc4cc, { roughness: 0.4 }), [0.1, 0.13, 0.1], [0, 0.6, 0.02]);
    const hood = new THREE.Mesh(new THREE.ConeGeometry(0.17, 0.36, 24), robe);
    hood.position.set(0, 0.74, -0.05);
    hood.rotation.x = -0.25;
    upper.add(hood);
    const wand = part(upper, 'wand');
    wand.position.set(-0.36, 0.1, 0.22);
    bone(wand, DARK_WOOD, 0.01, [0, 0, 0], [0, 0.08, 0.3]);
  },
  crate(root) {
    const body = part(root, 'body', 0.25);
    box(body, WOOD, [0.46, 0.46, 0.46], [0, 0, 0]);
    for (const x of [-0.22, 0.22]) for (const y of [-0.22, 0.22]) {
      box(body, DARK_WOOD, [0.06, 0.06, 0.5], [x, y, 0]);
      box(body, DARK_WOOD, [0.06, 0.5, 0.06], [x, 0, y]);
      box(body, DARK_WOOD, [0.5, 0.06, 0.06], [0, x, y]);
    }
  },
  // Twelve pieces that form a vase; Reparo starts with them on the floor.
  vase(root) {
    const profile = [[0.09, 0], [0.17, 0.16], [0.19, 0.32], [0.12, 0.48], [0.08, 0.56], [0.12, 0.64]].map(([x, y]) => new THREE.Vector2(x, y));
    for (let level = 0; level < 3; level++) for (let turn = 0; turn < 4; turn++) {
      const piece = part(root, `piece${level * 4 + turn}`);
      const mesh = new THREE.Mesh(new THREE.LatheGeometry(profile.slice(level * 2, level * 2 + 2 + (level < 2)), 8, turn * Math.PI / 2, Math.PI / 2),
        material(CLAY, { side: THREE.DoubleSide }));
      piece.add(mesh);
    }
  },
  chest(root) {
    box(root, WOOD, [0.8, 0.36, 0.46], [0, 0.18, 0]);
    for (const x of [-0.3, 0.3]) box(root, METAL, [0.05, 0.38, 0.48], [x, 0.18, 0]);
    const lid = part(root, 'lid', 0.37);
    lid.position.z = -0.23;
    box(lid, DARK_WOOD, [0.82, 0.12, 0.48], [0, 0.06, 0.24]);
    ellipsoid(root, material(0xffd078, { emissive: 0xffa020, emissiveIntensity: 0.8 }), [0.32, 0.07, 0.17], [0, 0.33, 0]);
    const lock = part(root, 'lock', 0.3);
    lock.position.z = 0.25;
    box(lock, METAL, [0.12, 0.13, 0.05], [0, 0, 0], { metalness: 0.7, roughness: 0.4 });
  },
  chair(root) {
    box(root, WOOD, [0.5, 0.06, 0.5], [0, 0.48, 0]);
    box(root, CLOTH, [0.46, 0.05, 0.46], [0, 0.53, 0]);
    box(root, WOOD, [0.5, 0.62, 0.06], [0, 0.82, -0.22]);
    for (const x of [-0.21, 0.21]) for (const z of [-0.21, 0.21]) bone(root, DARK_WOOD, 0.025, [x, 0.02, z], [x, 0.47, z]);
  },
  beast(root) {
    const fur = 0x9db7c9;
    ellipsoid(root, material(fur), [0.24, 0.24, 0.36], [0, 0.5, -0.05]);
    for (const x of [-0.13, 0.13]) for (const z of [-0.25, 0.17]) bone(root, fur, 0.05, [x, 0.06, z], [x, 0.4, z]);
    const head = part(root, 'head', 0.72);
    head.position.z = 0.32;
    ellipsoid(head, material(fur), [0.16, 0.15, 0.17], [0, 0, 0]);
    ellipsoid(head, material(0xe4d6c4), [0.08, 0.06, 0.08], [0, -0.05, 0.14]);
    for (const side of [-1, 1]) {
      ellipsoid(head, material(0x15181d), [0.022, 0.027, 0.014], [side * 0.075, 0.04, 0.14]);
      ellipsoid(head, material(fur), [0.035, 0.14, 0.02], [side * 0.1, 0.17, -0.03]);
    }
    const tail = part(root, 'tail', 0.6);
    tail.position.z = -0.38;
    ellipsoid(tail, material(0xe4d6c4), [0.07, 0.07, 0.13], [0, 0, -0.1]);
  },
  toad(root) {
    ellipsoid(root, material(0x5d8a3c), [0.2, 0.14, 0.22], [0, 0.14, 0]);
    for (const side of [-1, 1]) {
      ellipsoid(root, material(0xe8d44a), [0.05, 0.05, 0.05], [side * 0.09, 0.27, 0.1]);
      ellipsoid(root, material(0x15181d), [0.02, 0.03, 0.02], [side * 0.09, 0.27, 0.145]);
      ellipsoid(root, material(0x4d7431), [0.07, 0.06, 0.12], [side * 0.18, 0.06, 0.05]);
    }
  },
};

export const PROPS = Object.keys(BUILDERS);

export function buildProp(name) {
  const root = new THREE.Group();
  root.name = name;
  BUILDERS[name](root);
  return root;
}

// The room itself: floor, wall, columns and torches.
export function buildRoom() {
  const room = new THREE.Group(), stone = material(0x59616f, { roughness: 0.95 });
  const floor = new THREE.Mesh(new THREE.CircleGeometry(6, 64), material(0x3d4552, { roughness: 1 }));
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = -0.012;
  const wall = new THREE.Mesh(new THREE.CylinderGeometry(6, 6, 4.2, 48, 1, true), material(0x4a5263, { side: THREE.BackSide, roughness: 1 }));
  wall.position.y = 2.1;
  room.add(floor, wall);
  for (let i = 0; i < 10; i++) {
    const angle = (i + 0.5) * Math.PI / 5, [x, z] = [Math.sin(angle) * 5.7, Math.cos(angle) * 5.7];
    const column = new THREE.Mesh(new THREE.CylinderGeometry(0.22, 0.26, 4.2, 16), stone);
    column.position.set(x, 2.1, z);
    const flame = new THREE.Mesh(new THREE.ConeGeometry(0.06, 0.2, 12), new THREE.MeshBasicMaterial({ color: 0xffb347 }));
    flame.position.set(x * 0.94, 2.25, z * 0.94);
    const torch = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.02, 0.35, 10), material(DARK_WOOD));
    torch.position.set(x * 0.94, 1.98, z * 0.94);
    room.add(column, flame, torch);
  }
  return room;
}

export function dispose(object) {
  object.removeFromParent();
  object.traverse(part => { part.geometry?.dispose(); part.material?.dispose?.(); });
}
