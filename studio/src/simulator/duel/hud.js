// The game's display: health, ancient magic, potions and the diamond of spells.
import { Board } from '../screens/board.js';
import { SPELLS } from './game.js';
import { toScene } from '../../scene/space.js';
import { spellTitle } from '../texts.js';

const WIDTH = 1200, HEIGHT = 430, METRES = 1.25;
const AT = [150, 0, -72]; // from the eyes, in UEVR centimetres
export const COLORS = { control: '#e8b93a', force: '#9a6be8', damage: '#e0523f', utility: '#4a9be0' };
const SLOTS = [[0, -1], [1, 0], [0, 1], [-1, 0]]; // clockwise from the top, like the sets on the stick
const DIAMOND = { x: 930, y: 215, away: 122, half: 82 };
const INK = '#f2f5fa', QUIET = '#a9b4c4';

export class Hud {
  constructor(scene) {
    this.board = new Board(WIDTH, HEIGHT, METRES);
    this.board.mesh.layers.set(0); // the page shows it too
    this.board.mesh.visible = false;
    scene.add(this.board.mesh);
  }

  place(eyes) {
    this.board.mesh.position.copy(toScene(eyes.map((value, i) => value + AT[i])));
    this.board.mesh.lookAt(toScene(eyes));
  }

  // Whole seconds only, so the board is drawn again once per second and not per frame.
  show({ health, ancient, potions, item, counts, sets, activeSet, cooldowns, shield, boosts }) {
    this.board.mesh.visible = true;
    const slots = sets[activeSet].map(name => name && { name, left: Math.ceil(cooldowns[name] ?? 0) });
    const boosted = Object.keys(boosts).filter(name => boosts[name] > 0);
    const state = { health, ancient, potions, item: item.title, color: item.color, count: counts[item.id], slots, activeSet, shield: shield > 0, boosted };
    this.board.show(state, context => {
      this.drawVitals(context, state);
      this.drawItems(context, state);
      this.drawDiamond(context, slots);
      this.drawSets(context, activeSet);
    });
  }

  hide() { this.board.mesh.visible = false; }

  drawVitals(context, { health, ancient, shield, boosted }) {
    panel(context, 20, 40, 560, 170);
    this.board.write(['VIDA', shield && 'PROTEGO', boosted.includes('maxima') && 'MAXIMA', boosted.includes('edurus') && 'EDURUS'].filter(Boolean).join('  ·  '), 44, 54, 26, QUIET);
    bar(context, 44, 92, 512, 34, health / 100, health > 35 ? '#4fc76b' : '#e0523f');
    this.board.write(ancient >= 1 ? 'MAGIA ANTIGA PRONTA' : 'MAGIA ANTIGA', 44, 138, 24, ancient >= 1 ? '#7de3ff' : QUIET);
    bar(context, 44, 174, 512, 18, ancient, '#7de3ff');
  }

  drawItems(context, { potions, item, color, count }) {
    panel(context, 20, 230, 560, 150);
    for (const [x, fill, label, amount] of [[44, '#3ddc6f', 'Cura', potions], [230, `#${color.toString(16).padStart(6, '0')}`, item, count]]) {
      disc(context, x + 32, 306, 32, fill);
      this.board.write(label, x + 78, 262, 27, INK, { width: 250 });
      this.board.write(`x${amount}`, x + 78, 306, 34, amount ? INK : '#ff7a70', { weight: 700 });
    }
  }

  drawDiamond(context, slots) {
    slots.forEach((slot, i) => {
      const x = DIAMOND.x + SLOTS[i][0] * DIAMOND.away * 1.42, y = DIAMOND.y + SLOTS[i][1] * DIAMOND.away;
      rhombus(context, x, y, DIAMOND.half, slot ? COLORS[SPELLS[slot.name].kind] : '#2a3442');
      if (slot?.left) rhombus(context, x, y, DIAMOND.half, '#0b111acc');
      const label = slot ? spellTitle(slot.name) : 'vazio';
      this.board.write(slot?.left ? `${slot.left}` : `${i + 1}`, x - 60, y - 54, slot?.left ? 42 : 24, INK, { width: 120, weight: 700, align: 'center' });
      outlined(context, label, x, y + 4);
    });
  }

  drawSets(context, active) {
    SLOTS.forEach(([x, y], i) => {
      const at = [DIAMOND.x + x * 26, DIAMOND.y + y * 26];
      disc(context, ...at, 14, i === active ? '#ffd078' : '#34475c');
      context.fillStyle = i === active ? '#101926' : INK;
      Object.assign(context, { font: '700 18px system-ui, sans-serif', textAlign: 'center', textBaseline: 'middle' });
      context.fillText(i + 1, ...at);
    });
  }
}

function panel(context, x, y, w, h) {
  context.fillStyle = '#101926c8';
  context.beginPath(); context.roundRect(x, y, w, h, 22); context.fill();
}

export function bar(context, x, y, w, h, share, color) {
  context.fillStyle = '#05080d';
  context.beginPath(); context.roundRect(x, y, w, h, h / 2); context.fill();
  if (share <= 0) return;
  context.fillStyle = color;
  context.beginPath(); context.roundRect(x, y, Math.max(h, w * share), h, h / 2); context.fill();
}

function disc(context, x, y, radius, color) {
  context.fillStyle = color;
  context.beginPath(); context.arc(x, y, radius, 0, 2 * Math.PI); context.fill();
}

function rhombus(context, x, y, half, color) {
  context.beginPath();
  context.moveTo(x, y - half); context.lineTo(x + half * 1.35, y); context.lineTo(x, y + half); context.lineTo(x - half * 1.35, y);
  context.closePath();
  Object.assign(context, { fillStyle: color, strokeStyle: '#f2e2b8', lineWidth: 4 });
  context.fill(); context.stroke();
}

function outlined(context, text, x, y) {
  Object.assign(context, { font: `700 ${text.length > 13 ? 22 : 27}px system-ui, sans-serif`, textAlign: 'center', textBaseline: 'middle', lineWidth: 6, strokeStyle: '#0b111a', fillStyle: '#ffffff', lineJoin: 'round' });
  context.strokeText(text, x, y); context.fillText(text, x, y);
}
