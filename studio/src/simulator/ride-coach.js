// Shows the riding movements of a mount one at a time, each until the ride does what it is for.
export class RideCoach {
  // `moves`: { id, mounts, achieves } in the order to try them, from the generator.
  constructor(moves = []) { Object.assign(this, { all: moves, moves: [], at: 0 }); }

  start(mount, style) {
    this.moves = this.all.filter(({ mounts, styles }) => mounts.includes(mount) && styles.includes(style));
    this.go(0);
  }

  // Teaches only the movement `id`; the caller keeps asking for it until it was done often enough.
  aim(mount, style, id) {
    this.start(mount, style);
    this.go(this.moves.findIndex(move => move.id === id));
  }

  get move() { return this.moves[this.at]; }

  // The place in the list: "2 of 6".
  get progress() { return `${this.at + 1} of ${this.moves.length}`; }

  step(by) { this.go((this.at + by + this.moves.length) % this.moves.length); }

  go(at) { Object.assign(this, { at, ready: false }); }

  // Returns the movement that the player just did. One that the ride already does must first end.
  follow(ride) {
    const { move } = this;
    if (!move?.achieves) return undefined;
    const done = achieved(move.achieves, ride);
    if (!done) this.ready = true;
    if (!done || !this.ready) return undefined;
    this.step(1);
    return move;
  }
}

function achieved({ field, least, most, either }, ride) {
  const value = either ? Math.abs(ride[field]) : Number(ride[field]);
  return least === undefined ? value <= most : value >= least;
}
