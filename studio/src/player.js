// Plays recorded frames. It never interpolates: every rendered pose is one the
// recognizer received.
export class Player {
  constructor() {
    this.frames = [];
    this.time = 0;
    this.speed = 0.5;
    this.playing = true;
    this.loop = true;
  }

  load(clip, keepTime) {
    this.frames = clip.frames;
    if (!keepTime || this.time > this.end) this.time = this.start;
  }

  get start() { return this.frames[0]?.time ?? 0; }
  get end() { return this.frames.at(-1)?.time ?? 0; }

  get index() {
    const step = (this.end - this.start) / Math.max(this.frames.length - 1, 1);
    return Math.min(this.frames.length - 1, Math.max(0, Math.round((this.time - this.start) / step)));
  }

  toggle() {
    if (!this.playing && this.time >= this.end) this.time = this.start;
    this.playing = !this.playing;
  }

  replay() { this.time = this.start; this.playing = true; }

  seek(index) { this.playing = false; this.time = this.frames[index].time; }

  advance(seconds) {
    if (!this.playing || !this.frames.length) return;
    this.time += seconds * this.speed;
    if (this.time < this.end) return;
    if (this.loop) this.time = this.start;
    else { this.time = this.end; this.playing = false; }
  }
}
