// Sends the microphone to the voice recognizer of the mod, which the development server
// runs. The sound goes to this computer's own server only, and nobody stores it.
import * as connection from '../connection.js';
import workletUrl from './microphone-worklet.js?url';

const RATE = 16000; // what the game's plugin records
// The plugin gets the plain sound, without what a browser does to it for calls.
const SOUND = { channelCount: 1, echoCancellation: false, noiseSuppression: false, autoGainControl: false };
const REFUSED = { NotAllowedError: 'The browser did not allow the microphone.', NotFoundError: 'No microphone found.' };

export class Microphone {
  // `onSpell` gets the game's name of a spoken spell.
  constructor({ onSpell, onChange }) {
    Object.assign(this, { onChange, on: false, failed: false, status: '' });
    connection.onVoice(({ spell, ready, error }) => {
      if (!this.on) return;
      if (ready) this.report('Listening. Say the name of the spell.');
      if (error) { this.stop(); this.report(error, true); }
      if (spell) onSpell(spell);
    });
  }

  toggle() { if (this.on) this.stop(); else this.start(); }

  async start() {
    this.on = true;
    this.report('Starting the microphone and the recognizer…');
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: SOUND });
      if (!this.on) { release(stream); return; } // turned off while the browser asked
      this.stream = stream;
      this.context = new AudioContext({ sampleRate: RATE });
      await this.context.audioWorklet.addModule(workletUrl);
      connection.beginVoice();
      const recorder = new AudioWorkletNode(this.context, 'recorder', { numberOfOutputs: 0 });
      recorder.port.onmessage = ({ data }) => { if (this.on) connection.sendSound(base64(data)); };
      this.context.createMediaStreamSource(stream).connect(recorder);
    } catch (error) {
      this.stop();
      this.report(REFUSED[error.name] ?? error.message, true);
    }
  }

  stop() {
    if (!this.on) return;
    this.on = false;
    if (this.stream) release(this.stream);
    this.context?.close();
    this.stream = this.context = undefined;
    connection.endVoice();
    this.report('');
  }

  report(status, failed = false) {
    Object.assign(this, { status, failed });
    this.onChange();
  }
}

const release = stream => stream.getTracks().forEach(track => track.stop());
const base64 = buffer => btoa(String.fromCharCode(...new Uint8Array(buffer)));
