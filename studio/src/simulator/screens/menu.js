// The menu inside the headset: point with the wand and pull its trigger.
import * as THREE from 'three';
import { Board, onlyInHeadset } from './board.js';
import { directionToScene, toScene } from '../../scene/space.js';

const WIDTH = 1500, HEIGHT = 1100, METRES = 1.5, MARGIN = 40, COLUMNS = 5;
const DISTANCE = 1.25;
const TITLES = { main: 'Sala de treino', which: 'Qual feitiço você queria?', equip: 'Feitiços: escolha um slot e depois o feitiço' };

// The buttons of a page: { id, label, x, y, w, h, on }. Kept apart from the drawing to be testable.
export function layout({ page, activity, mode, gestures, selected, guide, coach, voice, needed, equipment }) {
  const items = [];
  const row = (y, h, entries, columns = entries.length) => {
    const gap = 12, w = (WIDTH - 2 * MARGIN - gap * (columns - 1)) / columns;
    entries.forEach(([id, label, on = false], i) => items.push({ id, label, on, x: MARGIN + (i % columns) * (w + gap), y: y + Math.floor(i / columns) * (h + gap), w, h }));
  };
  const spells = prefix => gestures.map(({ id, title }) => [`${prefix}:${id}`, title, prefix === 'select' && ['target', 'streak'].includes(activity) && id === selected]);
  if (page === 'which') {
    row(150, 78, spells('meant'), COLUMNS);
    row(HEIGHT - 110, 76, [['cancel', 'Não sei dizer']]);
    return items;
  }
  if (page === 'equip') {
    const { sets, activeSet, slot, spells: known } = equipment;
    const name = id => known.find(entry => entry.id === id)?.title ?? 'vazio';
    row(130, 70, sets.flatMap((names, set) => [[`set:${set}`, `Conjunto ${set + 1}`, set === activeSet], ...names.map((id, i) => [`slot:${set}:${i}`, name(id), slot?.[0] === set && slot[1] === i])]), 5);
    if (slot) row(530, 70, [...known.map(({ id, title }) => [`equip:${id}`, title]), ['equip:', 'Deixar vazio']], 5);
    row(HEIGHT - 110, 76, [['page:main', 'Sala de treino'], ['cancel', 'Fechar']]);
    return items;
  }
  row(110, 84, [['activity:target', 'Treinar um feitiço', activity === 'target'], ['activity:streak', 'Sequência', activity === 'streak'], ['activity:game', 'Duelo', activity === 'game'], ['activity:free', 'Livre', activity === 'free'], ['activity:body', 'Varinha e poções', activity === 'body']]);
  row(212, 66, [['mode:natural', 'Natural', mode === 'natural'], ['mode:slots', 'All-in-One', mode === 'slots'], ['guide', 'Guia nas mãos', guide], ['coach', 'Instrutor', coach], ['voice', 'Voz', voice]]);
  row(306, 74, spells('select'), COLUMNS);
  row(HEIGHT - 110, 76, [['centre', 'Centralizar'], ...(activity === 'game' ? [['page:equip', 'Feitiços equipados']] : []), ...(activity === 'streak' ? [[`needed:${needed - 1}`, '−'], [`needed:${needed}`, `${needed} seguidas`], [`needed:${needed + 1}`, '+'], ['restart', 'Recomeçar']] : []),
    ['cancel', 'Fechar'], ['leave', 'Sair do VR']]);
  return items;
}

export const itemAt = (items, x, y) => items.find(item => x >= item.x && x <= item.x + item.w && y >= item.y && y <= item.y + item.h);

export class Menu {
  constructor(scene) {
    this.board = new Board(WIDTH, HEIGHT, METRES);
    this.board.mesh.renderOrder = 20;
    this.board.mesh.material.depthTest = false; // nothing in the room may cover it
    const geometry = new THREE.BufferGeometry().setFromPoints([new THREE.Vector3(), new THREE.Vector3(0, 0, -1)]);
    this.ray = new THREE.Line(geometry, new THREE.LineBasicMaterial({ color: 0xffd078, depthTest: false }));
    this.ray.renderOrder = 21;
    this.ray.frustumCulled = false;
    onlyInHeadset(this.ray);
    this.caster = new THREE.Raycaster();
    this.caster.layers.enableAll();
    scene.add(this.board.mesh, this.ray);
    this.close();
  }

  get open() { return this.board.mesh.visible; }

  // `head` is the player's head as seen in the scene.
  show(state, head) {
    if (!this.open && head) {
      const forward = directionToScene([head.direction[0], head.direction[1], 0]);
      this.board.mesh.position.copy(toScene(head.location)).addScaledVector(forward, DISTANCE).add(new THREE.Vector3(0, -0.1, 0));
      this.board.mesh.lookAt(toScene(head.location));
      this.board.mesh.updateMatrixWorld();
    }
    this.state = state;
    this.items = layout(state);
    this.board.mesh.visible = this.ray.visible = true;
    this.draw();
  }

  close() { this.board.mesh.visible = this.ray.visible = false; this.hovered = undefined; }

  // Returns the button under the wand's direction.
  point(controller) {
    const from = toScene(controller.location), along = directionToScene(controller.direction);
    this.caster.set(from, along);
    const hit = this.caster.intersectObject(this.board.mesh)[0];
    const item = hit && itemAt(this.items, hit.uv.x * WIDTH, (1 - hit.uv.y) * HEIGHT);
    this.ray.position.copy(from);
    this.ray.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, -1), along);
    this.ray.scale.setScalar(hit?.distance ?? 3);
    if (item?.id !== this.hovered) { this.hovered = item?.id; this.draw(); }
    return item?.id;
  }

  draw() {
    const { board, items, hovered } = this;
    board.show([items, hovered], context => {
      context.fillStyle = '#101926f2';
      context.beginPath(); context.roundRect(0, 0, WIDTH, HEIGHT, 36); context.fill();
      board.write(TITLES[this.state.page], MARGIN, 34, 52, '#f2f5fa', { weight: 700 });
      for (const { id, label, x, y, w, h, on } of items) {
        context.fillStyle = id === hovered ? '#3b6ea0' : on ? '#22466b' : '#1a2838';
        context.strokeStyle = on ? '#ffd078' : '#38516a';
        context.lineWidth = 3;
        context.beginPath(); context.roundRect(x, y, w, h, 14); context.fill(); context.stroke();
        board.write(label, x + 8, y + h / 2 - 17, label.length > 15 ? 25 : 29, '#f2f5fa', { width: w - 16, weight: 600, align: 'center' });
      }
    });
  }
}
