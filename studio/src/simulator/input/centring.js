// Finds where the player's head rests after entering VR, so that the room starts in front
// of them. Until then the room follows the head.
const STILL_SECONDS = 0.5, STILL_CM = 5, STILL_COSINE = Math.cos(10 * Math.PI / 180);
const LONGEST = 3; // seconds; a room that keeps following the head is unpleasant

export class Centring {
  constructor() { this.restart(); }

  restart() { Object.assign(this, { done: false, from: undefined, still: 0, time: 0 }); }

  // Returns the head to centre on, or nothing once the place is found.
  follow(head, dt) {
    if (this.done || !head) return undefined;
    this.time += dt;
    if (this.from && near(this.from, head)) this.still += dt;
    else Object.assign(this, { from: head, still: 0 });
    this.done = this.still >= STILL_SECONDS || this.time >= LONGEST;
    return head;
  }
}

function near(a, b) {
  const distance = Math.hypot(...a.location.map((value, i) => value - b.location[i]));
  return distance <= STILL_CM && a.direction.reduce((sum, value, i) => sum + value * b.direction[i], 0) >= STILL_COSINE;
}
