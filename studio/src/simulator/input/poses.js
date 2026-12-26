// Controller poses for the simulator, in the vectors UEVR reports: centimetres
// and unit directions with x forward, y right, z up.
const RAD = Math.PI / 180;

// The same convention as the reference motions: `outward` is the distance to the
// hand's own side, roll 0 turns the palm to the body's midline and 90 turns it up.
export function controllerFromHand({ x, outward, z, pitch, yaw, roll }, head, isRight) {
  const [cp, sp, cy, sy, cr, sr] = [pitch, yaw, roll].flatMap(angle => [Math.cos(angle * RAD), Math.sin(angle * RAD)]);
  const side = isRight ? 1 : -1;
  const palm = [-sp * sr * cy + cr * sy, (-sp * sr * sy - cr * cy) * side, cp * sr];
  return {
    location: [head[0] + x, head[1] + outward * side, head[2] + z],
    direction: [cp * cy, cp * sy * side, sp],
    right: palm.map(value => -side * value),
  };
}

export function handFromController({ location, direction, right }, head, isRight) {
  const side = isRight ? 1 : -1;
  const pitch = Math.asin(Math.max(-1, Math.min(1, direction[2])));
  const yaw = Math.atan2(direction[1] * side, direction[0]);
  const palm = [-side * right[0], -right[1], -side * right[2]]; // outward instead of right
  const inward = palm[0] * Math.sin(yaw) - palm[1] * Math.cos(yaw);
  return {
    x: location[0] - head[0], outward: (location[1] - head[1]) * side, z: location[2] - head[2],
    pitch: pitch / RAD, yaw: yaw / RAD, roll: Math.atan2(palm[2] / Math.cos(pitch), inward) / RAD,
  };
}

// WebXR uses metres with x right, y up, -z forward. UEVR takes the position from
// the grip pose and the orientation from the aim pose, so this does the same.
// The orientation of the grip pose goes along, because the mod also reads the raw pose.
export function controllerFromXR(gripPosition, aimOrientation, gripOrientation = aimOrientation) {
  return {
    location: fromXR(gripPosition).map(value => value * 100),
    direction: fromXR(rotate(aimOrientation, [0, 0, -1])),
    right: fromXR(rotate(aimOrientation, [1, 0, 0])),
    grip: { direction: fromXR(rotate(gripOrientation, [0, 0, -1])), right: fromXR(rotate(gripOrientation, [1, 0, 0])) },
  };
}

export function headFromXR(position, orientation) {
  return { location: fromXR(position).map(value => value * 100), direction: fromXR(rotate(orientation, [0, 0, -1])) };
}

// Where the head is when the wand controller is held against the brow, pointing
// straight ahead: the grip is then about 8 cm in front of the eyes.
export function headAtBrow({ location, direction }) {
  const length = Math.hypot(direction[0], direction[1]);
  if (length < 0.5) return undefined;
  const forward = [direction[0] / length, direction[1] / length, 0];
  return { location: location.map((value, i) => value - 8 * forward[i]), direction: forward };
}

// The player looks back at a headset that stands in front of them. The hands, held
// in front of the chest, give the place of the head.
export function headFacing(headset, hands) {
  const forward = opposite(headset.direction);
  if (!forward) return undefined;
  const middle = [0, 1, 2].map(i => (hands[0].location[i] + hands[1].location[i]) / 2);
  return { location: [middle[0] - 30 * forward[0], middle[1] - 30 * forward[1], middle[2] + 38], direction: forward };
}

// The same, with the exact place taken from the wand controller at the brow.
export function headFacingAtBrow(headset, wand) {
  const forward = opposite(headset.direction);
  return forward && headAtBrow({ location: wand.location, direction: forward });
}

function opposite([x, y]) {
  const length = Math.hypot(x, y);
  return length < 0.3 ? undefined : [-x / length, -y / length, 0]; // looking straight up or down tells nothing
}

// Turns and moves a pose so that `head` looks along x from `origin`.
export function seenFromHead(controller, head, origin) {
  const length = Math.hypot(head.direction[0], head.direction[1]) || 1;
  const [c, s] = [head.direction[0] / length, head.direction[1] / length];
  const turn = ([x, y, z]) => [c * x + s * y, c * y - s * x, z];
  const offset = turn(controller.location.map((value, i) => value - head.location[i]));
  return { location: offset.map((value, i) => value + origin[i]), direction: turn(controller.direction), right: turn(controller.right) };
}

const fromXR = ([x, y, z]) => [-z, x, y];

function rotate([qx, qy, qz, qw], [x, y, z]) {
  const [tx, ty, tz] = [2 * (qy * z - qz * y), 2 * (qz * x - qx * z), 2 * (qx * y - qy * x)];
  return [x + qw * tx + qy * tz - qz * ty, y + qw * ty + qz * tx - qx * tz, z + qw * tz + qx * ty - qy * tx];
}
