import * as THREE from 'three';

const UP = new THREE.Vector3(0, 1, 0);

export function material(color, options = {}) {
  return new THREE.MeshStandardMaterial({ color, roughness: 0.75, metalness: 0.02, ...options });
}

export function ellipsoid(parent, surface, [x, y, z], position = [0, 0, 0]) {
  const mesh = new THREE.Mesh(new THREE.SphereGeometry(1, 32, 20), surface);
  mesh.scale.set(x, y, z);
  mesh.position.set(...position);
  parent.add(mesh);
  return mesh;
}

// Makes meshes translucent. Filling the depth first keeps overlapping parts from
// showing through each other.
export function translucent(meshes, surfaceOf, order = 1) {
  const depth = new THREE.MeshBasicMaterial({ transparent: true, colorWrite: false });
  for (const mesh of meshes) {
    const mask = new THREE.Mesh(mesh.geometry, depth);
    mask.layers.mask = mesh.layers.mask;
    mask.renderOrder = order;
    mesh.renderOrder = order + 1;
    mesh.material = surfaceOf(mesh);
    mesh.add(mask);
  }
}

// A wide robe sleeve, open at the end that flares around the wrist.
export function sleeve(parent, surface, startRadius, endRadius) {
  const group = new THREE.Group();
  const cloth = Object.assign(surface.clone(), { side: THREE.DoubleSide });
  const shaft = new THREE.Mesh(new THREE.CylinderGeometry(endRadius, startRadius, 1, 24, 1, true), cloth);
  group.add(shaft);
  parent.add(group);
  return { group, between: (a, b) => span(shaft, a, b) };
}

// Stretches a cylinder of height 1 from one point to another.
function span(shaft, a, b) {
  const along = b.clone().sub(a);
  shaft.position.copy(a).add(b).multiplyScalar(0.5);
  shaft.scale.y = Math.max(along.length(), 0.0001);
  shaft.quaternion.setFromUnitVectors(UP, along.normalize());
}

// A limb with rounded ends whose radius tapers from start to end.
export function limb(parent, surface, startRadius, endRadius) {
  const group = new THREE.Group();
  const shaft = new THREE.Mesh(new THREE.CylinderGeometry(endRadius, startRadius, 1, 24, 1, true), surface);
  const start = new THREE.Mesh(new THREE.SphereGeometry(startRadius, 24, 16), surface);
  const end = new THREE.Mesh(new THREE.SphereGeometry(endRadius, 24, 16), surface);
  group.add(shaft, start, end);
  parent.add(group);
  return {
    group,
    between(a, b) {
      span(shaft, a, b);
      start.position.copy(a);
      end.position.copy(b);
    },
  };
}
