import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { SPECTATOR_ONLY } from './layers.js';

const CENTER = new THREE.Vector3(0, 1.42, -0.15);
const HANDS = new THREE.Vector3(0.05, 1.33, -0.42);
const VIEWS = {
  orbit: new THREE.Vector3(1.25, 0.4, -1.5),
  front: new THREE.Vector3(0, 0, -2.1),
  side: new THREE.Vector3(2.1, 0, 0),
  player: new THREE.Vector3(0.12, 0.55, 1.15), // from behind the head
  top: new THREE.Vector3(0, 2.1, 0.001),
};

export class Stage {
  constructor(container) {
    this.container = container;
    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color(0x12161d);
    this.camera = new THREE.PerspectiveCamera(38, 1, 0.01, 50);
    this.camera.layers.enable(SPECTATOR_ONLY);
    this.renderer = new THREE.WebGLRenderer({ antialias: true });
    this.renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
    container.append(this.renderer.domElement);
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.minDistance = 0.12;
    this.controls.maxDistance = 6;
    this.controls.addEventListener('change', () => { this.dirty = true; });
    this.addLights();
    this.view('orbit');
    new ResizeObserver(() => this.resize()).observe(container);
  }

  addLights() {
    this.scene.add(new THREE.HemisphereLight(0xdfe9ff, 0x39404d, 1.7));
    const key = new THREE.DirectionalLight(0xffffff, 2.2);
    key.position.set(1.5, 3, -2.5);
    const rim = new THREE.DirectionalLight(0x9fc0ff, 0.9);
    rim.position.set(-2, 1.5, 2);
    const grid = this.grid = new THREE.GridHelper(4, 20, 0x3b4656, 0x232b36);
    this.scene.add(key, rim, grid);
  }

  view(name) {
    const farther = Math.max(1, 1 / this.camera.aspect); // both hands fit in a narrow window
    this.look(name === 'player' ? HANDS : CENTER, VIEWS[name].clone().multiplyScalar(farther));
  }

  look(target, offset) {
    this.controls.target.copy(target);
    this.camera.position.copy(target).add(offset);
    this.controls.update();
    this.dirty = true;
  }

  // Moves the camera along with a hand being inspected.
  follow(target) {
    this.camera.position.add(target).sub(this.controls.target);
    this.controls.target.copy(target);
    this.controls.update();
  }

  resize() {
    const { clientWidth: width, clientHeight: height } = this.container;
    if (!width || !height) return;
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
    this.renderer.setSize(width, height);
    this.dirty = true;
  }

  render() { this.renderer.render(this.scene, this.camera); this.dirty = false; }
}
