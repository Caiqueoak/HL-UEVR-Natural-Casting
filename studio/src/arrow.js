import * as THREE from 'three';

// A solid arrow along local +x, starting at the origin.
export function arrow(length, color) {
  const group = new THREE.Group(), material = new THREE.MeshBasicMaterial({ color });
  const head = 0.024, shaft = length - head;
  const rod = new THREE.Mesh(new THREE.CylinderGeometry(0.0028, 0.0028, shaft, 12), material);
  const tip = new THREE.Mesh(new THREE.ConeGeometry(0.0085, head, 20), material);
  rod.position.x = shaft / 2;
  tip.position.x = shaft + head / 2;
  rod.rotation.z = tip.rotation.z = -Math.PI / 2;
  group.add(rod, tip);
  return group;
}
