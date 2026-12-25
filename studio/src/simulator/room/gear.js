// What the player wears: the wand's holster, the spell book and two potions, drawn
// where the mod's zones are. A thing lights up while the right hand can take it.
import * as THREE from 'three';
import { limb, material } from '../../scene/shapes.js';
import { toScene } from '../../scene/space.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);

export class Gear {
  constructor(scene) {
    this.root = new THREE.Group();
    this.root.visible = false;
    this.items = { wand: holster(), book: book(), heal: vial(0x3ddc6f), selected: vial(0x8f6bff) };
    this.held = vial(0x3ddc6f);
    this.root.add(...Object.values(this.items), this.held);
    scene.add(this.root);
  }

  // `seen` turns a place in the player's room into one in the scene.
  update({ zones, yaw, head, inside, holding, left, rightHanded, stowed, seen }) {
    this.root.visible = Boolean(zones);
    if (!zones) return;
    const wandSide = rightHanded ? 1 : -1;
    for (const [name, zone, side] of [['wand', 'waist', wandSide], ['book', 'waist', -wandSide], ['heal', 'chest', -1], ['selected', 'chest', 1]]) {
      const item = this.items[name];
      item.position.copy(toScene(seen(zonePlace(zones[zone], side, head, yaw))));
      item.visible = !(holding === 'heal' && name === 'heal') && !(holding === 'item' && name === 'selected');
      item.traverse(({ material: surface }) => { if (surface) { surface.emissive.set(inside.includes(name) ? 0xffb020 : 0); surface.emissiveIntensity = 0.9; } });
    }
    this.items.wand.children[0].visible = stowed;
    this.held.visible = Boolean(holding);
    this.held.position.copy(toScene(seen(left.location))).add(v(0, 0.05, 0));
    this.held.children[0].material.color.set(holding === 'item' ? 0x8f6bff : 0x3ddc6f);
  }
}

function holster() {
  const group = new THREE.Group();
  limb(group, material(0xc79a5b), 0.008, 0.005).between(v(0, 0.02, 0), v(0, 0.17, 0));
  limb(group, material(0x4a3324), 0.022, 0.014).between(v(0, 0.06, 0), v(0, -0.16, 0));
  return group;
}

function book() {
  const group = new THREE.Group();
  group.add(new THREE.Mesh(new THREE.BoxGeometry(0.045, 0.2, 0.15), material(0x5b2333)));
  const pages = new THREE.Mesh(new THREE.BoxGeometry(0.033, 0.185, 0.152), material(0xe9dfc7));
  pages.position.z = -0.004;
  group.add(pages);
  return group;
}

function vial(color) {
  const group = new THREE.Group();
  const glass = new THREE.Mesh(new THREE.SphereGeometry(0.03, 20, 14), material(color, { roughness: 0.2 }));
  const neck = new THREE.Mesh(new THREE.CylinderGeometry(0.011, 0.013, 0.045, 14), material(0xdfeaf2, { roughness: 0.2 }));
  neck.position.y = 0.042;
  group.add(glass, neck);
  return group;
}

// Where a zone is around a head, in the frame's own coordinates.
function zonePlace(zone, side, head, yaw) {
  const [c, s] = [Math.cos(yaw), Math.sin(yaw)];
  const middle = name => (zone[`min${name}`] + zone[`max${name}`]) / 2;
  const [forward, right] = [middle('Forward') - 8, middle('Out') * side];
  return [head.location[0] + c * forward - s * right, head.location[1] + s * forward + c * right, head.location[2] - 10 + middle('Up')];
}
