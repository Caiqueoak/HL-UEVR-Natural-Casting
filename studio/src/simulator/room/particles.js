// One cloud of points whose shape depends only on the kind and the time.
import * as THREE from 'three';

const COUNT = 220;
const AWAY = -100; // where a point waits while the shape does not use it
const TURN = 2 * Math.PI;

// Shapes around the target, as offsets from it at `t` seconds. a, b and c are each point's own constants.
const AROUND = {
  burst: (a, b, c, t) => { const r = (0.2 + b) * 1.5 * (1 - Math.exp(-3 * t)), angle = a * TURN, up = c * 2 - 1; return [Math.cos(angle) * r * (1 - up * up * 0.5), up * r - 0.8 * t * t, Math.sin(angle) * r]; },
  rise: (a, b, c, t) => { const angle = a * TURN + t * 2, r = 0.25 + 0.3 * b; return [Math.cos(angle) * r, ((c + t * 0.5) % 1) * 1.8 - 0.9, Math.sin(angle) * r]; },
  ring: (a, b, c, t) => { const angle = a * TURN, r = 0.2 + t * 1.6; return [Math.cos(angle) * r, b * 0.12 * (1 - t), Math.sin(angle) * r]; },
  flames: (a, b, c, t) => { const k = (c + t * 1.1) % 1, r = 0.26 * (1 - k) * Math.sqrt(b), angle = a * TURN; return [Math.cos(angle) * r, k * 1.5 - 0.8, Math.sin(angle) * r]; },
  tip: (a, b, c, t) => { const angle = a * TURN + t, r = 0.05 + 0.05 * b, up = c * 2 - 1; return [Math.cos(angle) * r, up * r, Math.sin(angle) * r]; },
  // Three bands that circle the target and close in on it.
  orbit: (a, b, c, t) => { const angle = a * TURN + t * 5, r = Math.max(0.36, 0.8 - t * 0.6); return [Math.cos(angle) * r, (Math.floor(c * 3) - 1) * 0.42 + 0.14 * Math.sin(t * 2) + b * 0.03, Math.sin(angle) * r]; },
  // Motes that fall in on the target from every side.
  implode: (a, b, c, t) => { const r = (0.3 + b) * 1.4 * Math.max(0, 1 - t / 1.1) + 0.12, angle = a * TURN + t * 3, up = c * 2 - 1; return [Math.cos(angle) * r, up * r, Math.sin(angle) * r]; },
  // Streaks that drive down onto the target.
  rain: (a, b, c, t) => { const angle = a * TURN, r = 0.5 * Math.sqrt(b); return [Math.cos(angle) * r, 1.3 - ((c + t * 3) % 1) * 1.6, Math.sin(angle) * r]; },
  // A cut drawn slantwise across the target.
  slash: (a, b, c, t) => c > t * 6 ? [0, AWAY, 0] : [(c - 0.5) * 1.3, (0.5 - c) * 0.8 + b * 0.04, 0.35],
};

// Shapes between the wand and the target: how far along each point is and its offset from that line.
// For `cone`, `wave` and `path` t is in seconds; for the others it is the share of the way travelled.
const BETWEEN = {
  cone: (a, b, c, t) => { const k = (c + t * 2.2) % 1; return [k, (a * 2 - 1) * 0.75 * k, (b * 2 - 1) * 0.3 * k]; },
  wave: (a, b, c, t) => { const k = Math.min(1, t * 1.8) - 0.08 * c; return [k, (a * 2 - 1) * 1.3 * k, (b * 2 - 1) * 1.17 * k]; },
  path: (a, b, c, t) => [(c + t * 0.25) % 1, (a * 2 - 1) * 0.05, 0],
  fly: (a, b, c, t) => [t - 0.1 * c, (a * 2 - 1) * 0.12, (b * 2 - 1) * 0.05],
  lob: (a, b, c, t) => { const k = Math.max(0, t - 0.12 * c); return [k, (a * 2 - 1) * 0.08, Math.sin(Math.PI * k) * 0.9 + (b * 2 - 1) * 0.08]; },
  spiral: (a, b, c, t) => { const k = Math.max(0, t - 0.6 * c), angle = k * 18 + a * 0.6; return [k, Math.cos(angle) * 0.2, Math.sin(angle) * 0.2]; },
  pull: (a, b, c, t) => { const k = Math.max(0, t - 0.6 * c), angle = k * 18 + a * 0.6; return [1 - k, Math.cos(angle) * 0.24, Math.sin(angle) * 0.24]; },
  // A jagged arc that jumps to a new path several times a second.
  lightning: (a, b, c, t) => { const jag = Math.sin(Math.PI * c) * 0.16, seed = Math.floor(t * 20) * 7; return [c, Math.sin(c * 23 + seed) * jag + (a - 0.5) * 0.03, Math.cos(c * 17 + seed) * jag + (b - 0.5) * 0.03]; },
};

export const KINDS = [...Object.keys(AROUND), ...Object.keys(BETWEEN)];

export function particles() {
  const geometry = new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array(COUNT * 3), 3));
  const points = new THREE.Points(geometry, new THREE.PointsMaterial({ map: dot(), size: 0.06, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false }));
  points.frustumCulled = false;
  const seeds = Array.from({ length: COUNT }, (_, i) => [0.618, 0.755, 0.57].map(step => (i * step) % 1));
  return {
    points,
    draw(color, kind, t, { from, at }) {
      const positions = geometry.attributes.position;
      seeds.forEach(([a, b, c], i) => {
        if (AROUND[kind]) {
          const [x, y, z] = AROUND[kind](a, b, c, t);
          positions.setXYZ(i, x + at.x, y + at.y, z + at.z);
          return;
        }
        const [k, wide, up] = BETWEEN[kind](a, b, c, t);
        positions.setXYZ(i, from.x + (at.x - from.x) * k + wide, kind === 'path' ? 0.05 + 0.1 * b : from.y + (at.y - from.y) * k + up, from.z + (at.z - from.z) * k);
      });
      positions.needsUpdate = true;
      points.material.color.set(color);
      points.material.opacity = kind === 'burst' ? Math.max(0, 1 - t / 1.2) : kind === 'ring' ? Math.max(0, 1 - t / 0.9) : kind === 'slash' ? Math.max(0, 1 - Math.max(0, t - 0.35) * 2) : 0.9;
      points.visible = true;
    },
  };
}

function dot() {
  const canvas = Object.assign(document.createElement('canvas'), { width: 32, height: 32 }), context = canvas.getContext('2d');
  const glow = context.createRadialGradient(16, 16, 0, 16, 16, 16);
  glow.addColorStop(0, '#ffffff');
  glow.addColorStop(1, '#ffffff00');
  context.fillStyle = glow;
  context.fillRect(0, 0, 32, 32);
  return new THREE.CanvasTexture(canvas);
}
