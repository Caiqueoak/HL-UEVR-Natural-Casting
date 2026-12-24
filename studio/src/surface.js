// Turns sampled yes/no points into a closed, smooth surface (naive surface nets).
import * as THREE from 'three';

const CORNERS = [[0,0,0],[1,0,0],[0,1,0],[1,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]];
const EDGES = [[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]];

// `accepted(i, j, k)` is true inside; `place(x, y, z)` converts grid coordinates
// to a scene position. Samples outside the grid count as not accepted.
export function acceptanceSurface(side, accepted, place) {
  const inside = (i, j, k) => Math.min(i, j, k) >= 0 && Math.max(i, j, k) < side && accepted(i, j, k);
  const vertices = [], indices = [], cells = new Map();
  const key = (i, j, k) => `${i},${j},${k}`;

  for (let k = -1; k < side; k++) for (let j = -1; j < side; j++) for (let i = -1; i < side; i++) {
    const values = CORNERS.map(([a, b, c]) => inside(i + a, j + b, k + c));
    const crossing = EDGES.filter(([a, b]) => values[a] !== values[b]);
    if (!crossing.length) continue;
    const center = [0, 0, 0];
    for (const [a, b] of crossing) {
      for (let axis = 0; axis < 3; axis++) center[axis] += (CORNERS[a][axis] + CORNERS[b][axis]) / 2 / crossing.length;
    }
    cells.set(key(i, j, k), vertices.length / 3);
    vertices.push(...place(i + center[0], j + center[1], k + center[2]).toArray());
  }

  const quad = (...corners) => {
    const [a, b, c, d] = corners.map(corner => cells.get(key(...corner)));
    indices.push(a, b, c, a, c, d);
  };
  for (let k = -1; k < side; k++) for (let j = -1; j < side; j++) for (let i = -1; i < side; i++) {
    const here = inside(i, j, k);
    if (here !== inside(i + 1, j, k)) quad([i, j - 1, k - 1], [i, j, k - 1], [i, j, k], [i, j - 1, k]);
    if (here !== inside(i, j + 1, k)) quad([i - 1, j, k - 1], [i, j, k - 1], [i, j, k], [i - 1, j, k]);
    if (here !== inside(i, j, k + 1)) quad([i - 1, j - 1, k], [i, j - 1, k], [i, j, k], [i - 1, j, k]);
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
  geometry.setIndex(indices);
  geometry.computeVertexNormals();
  return geometry;
}
