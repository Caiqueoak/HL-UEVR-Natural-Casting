// Collects the microphone's samples into the pieces of 40 ms that the recognizer reads.
const PIECE = 640;

registerProcessor('recorder', class extends AudioWorkletProcessor {
  constructor() {
    super();
    this.restart();
  }

  restart() { this.piece = new Int16Array(PIECE); this.filled = 0; }

  process([[samples]]) {
    for (const value of samples ?? []) {
      this.piece[this.filled++] = Math.max(-1, Math.min(1, value)) * 32767;
      if (this.filled < PIECE) continue;
      this.port.postMessage(this.piece.buffer, [this.piece.buffer]);
      this.restart();
    }
    return true;
  }
});
