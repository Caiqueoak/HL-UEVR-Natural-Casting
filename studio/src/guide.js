// Draws the pictures of the guide inside the game with the Studio's own scene and
// data. server/render-guide.mjs opens this page and stores what it sends.
import { loadGesture, loadIndex } from './page/data.js';
import { EndPoses } from './movement/end-poses.js';
import { guideView } from './movement/guide-view.js';
import { Mannequin } from './scene/mannequin.js';
import { movementFrames } from './movement/motion-path.js';
import { Overlays } from './movement/overlays.js';
import { Stage } from './scene/stage.js';

const THICKNESS = 2, LABEL_SCALE = 1.7; // the pictures are small
const FRAME_SECONDS = 0.055, FEWEST = 7, MOST = 16;

async function render() {
  const { width, height, gestures } = await (await fetch('/captures/plan.json')).json();
  const container = document.getElementById('viewport');
  Object.assign(container.style, { width: `${width}px`, height: `${height}px` });
  const stage = new Stage(container);
  stage.scene.background.set('#152231'); // the cards of the guide
  stage.grid.visible = false;
  stage.renderer.setPixelRatio(2);
  stage.resize();
  const mannequin = new Mannequin(stage.scene);
  mannequin.makeBodyTranslucent();
  const overlays = new Overlays(stage.scene, THICKNESS);
  const endPoses = new EndPoses(stage.scene, { texts: { start: 'Início', end: 'Fim' }, labelScale: LABEL_SCALE });
  endPoses.showPalms(false);

  const index = await loadIndex(), captures = {};
  for (const id of gestures) {
    const gesture = await loadGesture(index.gestures.find(entry => entry.id === id));
    const clip = gesture.clips.right;
    overlays.rebuild(gesture, clip, true);
    endPoses.rebuild(gesture, clip, true);
    const { name, target, offset } = guideView(gesture, clip, true, stage.camera);
    stage.look(target, offset);
    const during = movementFrames(gesture, clip);
    const count = Math.min(MOST, Math.max(FEWEST, Math.round((gesture.span[1] - gesture.span[0]) / FRAME_SECONDS)));
    for (let i = 0; i < count; i++) {
      const frame = during[Math.round(i * (during.length - 1) / (count - 1))];
      mannequin.update(frame, gesture.head, true);
      mannequin.setInputs(frame.inputs, true);
      endPoses.showAt(frame.time);
      stage.render();
      const picture = await new Promise(resolve => stage.renderer.domElement.toBlob(resolve));
      await send(`${id.replace('/', '-')}-${String(i + 1).padStart(2, '0')}.png`, picture);
    }
    captures[id] = { frames: count, view: name };
  }
  await send('captures.json', JSON.stringify(captures));
}

async function send(name, body) {
  const response = await fetch(`/captures/${name}`, { method: 'POST', body });
  if (!response.ok) throw new Error(`${name} was not stored`);
}

render().catch(error => fetch('/captures/error', { method: 'POST', body: String(error?.stack ?? error) }));
