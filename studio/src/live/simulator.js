// Try gestures without the game: live hand poses go to the mod's own recognizer
// and the spell it casts is shown. The selected gesture is the target.
import { definitions, element } from '../elements.js';
import { outputName } from '../names.js';
import * as connection from './connection.js';
import { MOUSE_HELP, MouseInput } from './mouse.js';
import { seenFromHead } from './poses.js';
import { QuestInput } from './quest.js';

const MISSES = {
  'return stroke': 'hand returning after a spell',
  'no match': 'movement matches no gesture', ambiguous: 'between two gestures', short: 'too short',
  'tracking jump': 'tracking jumped', 'trigger released before completion': 'RT released too early', 'context reset': 'interrupted',
};
const HISTORY = 8, RESULT_SECONDS = 2.5;

export class Simulator {
  // `onPose` draws a frame seen from the mannequin's head.
  constructor({ surface, panel, result, onPose }) {
    Object.assign(this, { surface, panel, result, onPose, active: false, source: 'mouse', history: [], problem: '' });
    this.mouse = new MouseInput(surface, () => this.render());
    this.quest = new QuestInput((frame, dt) => this.advance(frame, dt), () => this.render());
    surface.addEventListener('click', () => { if (this.active && this.source === 'mouse' && !this.mouse.engaged) this.mouse.engage(); });
    connection.onEvent(event => this.receive(event));
  }

  // Starts over with the given target; called again whenever it changes.
  begin(gesture, gestures, rightHanded) {
    const other = this.rightHanded !== rightHanded;
    Object.assign(this, { active: true, gesture, gestures, rightHanded });
    if (this.quest.running && other) this.quest.stop();
    this.restart();
    this.mouse.startFrom(gesture.clips[rightHanded ? 'right' : 'left'].frames[0], gesture.head, rightHanded, gesture.mode);
    this.render();
  }

  restart() { connection.begin({ mode: this.gesture.mode, context: this.gesture.conditions, rightHanded: this.rightHanded }); }

  end() {
    this.active = false;
    this.mouse.release();
    this.quest.stop();
    connection.end();
    this.show('');
  }

  // Called for every rendered frame; the headset delivers its own frames.
  tick(dt) {
    if (this.active && this.source === 'mouse' && dt > 0) this.advance(this.mouse.frame(dt), dt);
  }

  advance(frame, dt) {
    const { wand, off, head, tracked, inputs } = frame;
    const [right, left] = this.rightHanded ? [wand, off] : [off, wand];
    connection.sendFrame({ dt, right, left, head, tracked, inputs });
    const seen = controller => seenFromHead(controller, head, this.gesture.head);
    this.onPose({ wand: seen(wand), off: seen(off), inputs: { ...inputs, wandTrigger: inputs.wandTrigger > 0.6, offTrigger: inputs.offTrigger > 0.6 } });
  }

  receive({ cast, miss, error, ready }) {
    if (!this.active) return;
    if (ready) this.problem = '';
    if (error) { this.problem = error; this.render(); }
    if (cast) {
      const hit = cast === this.gesture.expected;
      this.show(outputName(cast, this.gestures, this.gesture.mode), hit ? 'hit' : 'other');
      this.record(this.result.textContent, hit ? 'good' : '');
    }
    if (miss) {
      const reason = MISSES[miss] ?? miss;
      if (miss !== 'return stroke') this.show('Nothing cast', 'nothing');
      this.record(`Nothing: ${reason}`, 'quiet');
    }
  }

  show(text, className = '') {
    clearTimeout(this.hiding);
    this.result.textContent = text;
    this.result.className = className;
    if (text) this.hiding = setTimeout(() => this.show(''), RESULT_SECONDS * 1000);
  }

  record(text, className) {
    this.history = [{ text, className }, ...this.history].slice(0, HISTORY);
    this.renderHistory();
  }

  async use(source) {
    this.source = source;
    this.mouse.release();
    this.quest.stop();
    this.problem = '';
    this.restart();
    this.render();
  }

  async startQuest() {
    this.problem = '';
    try { await this.quest.start(this.rightHanded); } catch (error) { this.problem = error.message; }
    this.render();
  }

  render() {
    if (!this.active) return;
    const sources = element('div', '', 'segmented');
    for (const [name, text] of [['mouse', 'Mouse and keyboard'], ['quest', 'Quest controllers']]) {
      const button = element('button', text);
      button.setAttribute('aria-pressed', String(this.source === name));
      button.onclick = () => this.use(name);
      sources.append(button);
    }
    this.log = element('ul', '', 'log');
    const { title, movement, inputs, context } = this.gesture;
    this.panel.replaceChildren(
      element('h2', title), element('p', movement),
      definitions([['Buttons', inputs], ...(context === 'Any' ? [] : [['Simulates', context]])]),
      element('h3', 'Control with'), sources,
      ...(this.source === 'mouse' ? this.mousePanel() : this.questPanel()),
      ...(this.problem ? [element('p', this.problem, 'bad')] : []),
      element('h3', 'Results'), this.log,
      ...(this.source === 'mouse' ? [element('h3', 'Controls'), definitions(MOUSE_HELP)] : []),
    );
    this.renderHistory();
  }

  mousePanel() {
    const { engaged } = this.mouse;
    return [element('p', engaged ? 'The mouse moves the wand hand. Hold the left button to hold RT.' : 'Click the scene to take the wand.', engaged ? 'good' : '')];
  }

  questPanel() {
    const { quest } = this;
    const worn = element('label', '', 'layer'), box = document.createElement('input');
    box.type = 'checkbox';
    box.checked = quest.worn;
    box.onchange = () => { quest.worn = box.checked; this.render(); };
    worn.append(box, 'I am wearing the headset');
    const button = element('button', quest.running ? 'Stop' : 'Start controllers');
    button.onclick = () => quest.running ? quest.stop() : this.startQuest();
    return [worn, button, element('p', this.questStatus(), quest.ready && quest.tracked ? 'good' : '')];
  }

  questStatus() {
    const { quest } = this;
    if (!quest.running) {
      return quest.worn ? 'Connect Virtual Desktop first.'
        : 'Connect Virtual Desktop, cover the sensor between the lenses so the headset stays awake, and stand it at chest height facing you.';
    }
    if (!quest.tracked) return 'The headset does not see both controllers.';
    if (!quest.ready) return 'Hold the wand controller against your brow, pointing straight ahead, and press A, B, X or Y.';
    return quest.worn ? 'Ready.' : 'Ready. Press A, B, X or Y at your brow again if you move.';
  }

  renderHistory() {
    this.log?.replaceChildren(...(this.history.length
      ? this.history.map(({ text, className }) => element('li', text, className))
      : [element('li', 'No spell yet.', 'quiet')]));
  }
}
