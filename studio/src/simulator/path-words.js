// Says in words how the hand moved, so that a rejected movement can be corrected.
const BEND = 6;       // cm a path may deviate before it counts as another part
const SMALL = 6;      // cm
const DIRECTIONS = [['para a frente', 'para trás'], ['para fora', 'para dentro'], ['para cima', 'para baixo']];

// `points` are forward, outward and up in centimetres.
export function pathInWords(points) {
  const corners = simplify(points);
  const parts = corners.slice(1).map((end, i) => end.map((value, axis) => value - corners[i][axis])).filter(part => Math.hypot(...part) >= SMALL);
  if (!parts.length) return 'a mão quase não saiu do lugar';
  return parts.slice(0, 4).map(part => `${direction(part)} ${Math.round(Math.hypot(...part))} cm`).join(', depois ');
}

function direction(part) {
  const largest = Math.max(...part.map(Math.abs));
  return part.map((value, axis) => [Math.abs(value), DIRECTIONS[axis][value > 0 ? 0 : 1]])
    .filter(([size]) => size > largest * 0.45).sort((a, b) => b[0] - a[0]).slice(0, 2).map(([, text]) => text).join(' e ');
}

// Ramer-Douglas-Peucker.
function simplify(points) {
  if (points.length < 3) return points;
  const [first, last] = [points[0], points.at(-1)];
  let farthest = 0, at = 0;
  points.forEach((point, i) => { const d = distance(point, first, last); if (d > farthest) { farthest = d; at = i; } });
  if (farthest < BEND) return [first, last];
  return [...simplify(points.slice(0, at + 1)).slice(0, -1), ...simplify(points.slice(at))];
}

function distance(point, a, b) {
  const along = b.map((value, i) => value - a[i]), size = along.reduce((sum, value) => sum + value * value, 0);
  const share = size ? Math.min(1, Math.max(0, point.reduce((sum, value, i) => sum + (value - a[i]) * along[i], 0) / size)) : 0;
  return Math.hypot(...point.map((value, i) => value - a[i] - along[i] * share));
}
