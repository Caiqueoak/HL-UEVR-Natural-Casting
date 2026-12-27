// How the player moved on a mount, kept to refine the riding gestures. No attempt at a spell comes of it.
const EVERY = 0.1; // seconds between samples
const CHUNK = 100; // samples to a record, so a closed page loses little

export class RideLog {
  constructor(save) { Object.assign(this, { save, records: 0 }); this.clear(); }

  clear() { Object.assign(this, { about: undefined, samples: [], time: 0, next: 0 }); }

  // `frame` is what was sent to the mod, `ride` what the mod said it does with it.
  add(frame, ride, rightHanded) {
    if (this.about && this.about.mount !== ride.mount) this.store();
    this.about ??= { mount: ride.mount, rightHanded };
    this.time += frame.dt;
    if (this.time < this.next) return;
    this.next = this.time + EVERY;
    const { head, left, right, inputs } = frame;
    const { flying, height, held, pace, lean, forward, turn, climb, boost } = ride;
    this.samples.push({
      time: this.time, head: { location: head.location, direction: head.direction }, left: left.location, right: right.location,
      grips: [inputs.offGrip, inputs.wandGrip], ride: { flying, height, held, pace, lean, forward, turn, climb, boost },
    });
    if (this.samples.length >= CHUNK) this.flush();
  }

  flush() {
    if (!this.samples.length) return;
    this.save({ type: 'ride', id: `ride-${Date.now()}-${this.records++}`, ...this.about, samples: this.samples });
    this.samples = [];
  }

  // Ends the ride.
  store() {
    this.flush();
    this.clear();
  }
}
