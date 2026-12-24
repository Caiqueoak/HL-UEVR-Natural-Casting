import * as THREE from 'three';
import { followGeneration, loadGesture, loadIndex, statusText } from './data.js';
import { renderDetails } from './details.js';
import { renderLibrary } from './library.js';
import { Mannequin } from './mannequin.js';
import { Overlays } from './overlays.js';
import { Player } from './player.js';
import { toScene } from './space.js';
import { Stage } from './stage.js';

const $ = id => document.getElementById(id);
const stage = new Stage($('viewport'));
const mannequin = new Mannequin(stage.scene);
const overlays = new Overlays(stage.scene);
const player = new Player();
const state = { index: undefined, gesture: undefined, id: location.hash.slice(1), rightHanded: true, inspected: undefined, shownFrame: -1 };

const generation = followGeneration(async status => {
  $('status').textContent = statusText(status);
  $('status').classList.toggle('error', status.stage === 'error');
  const updated = status.stage === 'published' || status.stage === 'ready' || !state.index
    || (status.stage === 'tolerance' && status.id === state.id);
  if (updated) await refresh();
});

async function refresh() {
  try {
    state.index = await loadIndex();
  } catch { return; } // the first generation has not published yet
  const known = state.index.gestures.some(gesture => gesture.id === state.id);
  await select(known ? state.id : state.index.gestures[0].id, { keepTime: known });
}

async function select(id, { keepTime = false } = {}) {
  const entry = state.index.gestures.find(gesture => gesture.id === id);
  let gesture;
  try { gesture = await loadGesture(entry); } catch { return; }
  Object.assign(state, { id, gesture });
  history.replaceState(null, '', `#${id}`);
  generation.selected(id);
  showGesture(keepTime);
}

function showGesture(keepTime) {
  const { gesture, rightHanded } = state;
  const clip = gesture.clips[rightHanded ? 'right' : 'left'];
  player.load(clip, keepTime);
  $('timeline').max = clip.frames.length - 1;
  overlays.rebuild(gesture, clip, rightHanded);
  renderDetails($('details'), gesture, rightHanded, overlays);
  renderLibrary($('gestures'), state.index.gestures.filter(g => g.mode === gesture.mode), gesture.id, select);
  for (const button of $('mode').children) button.setAttribute('aria-pressed', String(button.dataset.mode === gesture.mode));
  state.shownFrame = -1;
}

function showFrame(index) {
  const frame = player.frames[index];
  mannequin.update(frame, state.gesture.head, state.rightHanded);
  mannequin.setInputs(frame.inputs, state.rightHanded);
  if (state.inspected) stage.follow(toScene(frame[state.inspected].location));
  $('timeline').value = index;
  $('clock').value = `${frame.time.toFixed(2)} s`;
  state.shownFrame = index;
}

function connectControls() {
  $('play').onclick = () => player.toggle();
  $('replay').onclick = () => player.replay();
  $('timeline').oninput = event => player.seek(Number(event.target.value));
  $('speed').onchange = event => { player.speed = Number(event.target.value); };
  $('loop').onchange = event => { player.loop = event.target.checked; };
  $('lefty').onchange = event => { state.rightHanded = !event.target.checked; if (state.gesture) showGesture(true); };
  $('details').addEventListener('layers', () => { stage.dirty = true; });
  $('mode').onclick = ({ target }) => {
    const first = state.index?.gestures.find(gesture => gesture.mode === target.dataset.mode);
    if (first) select(first.id);
  };
  $('views').onclick = ({ target }) => {
    if (target.dataset.view) { state.inspected = undefined; stage.view(target.dataset.view); }
    if (target.dataset.hand && state.gesture) inspect(target.dataset.hand);
  };
  addEventListener('hashchange', () => { state.id = location.hash.slice(1); refresh(); });
  addEventListener('keydown', event => {
    if (event.code === 'Space' && !['BUTTON', 'INPUT', 'SELECT'].includes(event.target.tagName)) { event.preventDefault(); player.toggle(); }
  });
}

function inspect(hand) {
  state.inspected = hand;
  const position = toScene(player.frames[player.index][hand].location);
  const outward = position.x > 0 ? 1 : -1;
  stage.look(position, new THREE.Vector3(-outward * 0.26, 0.17, -0.24));
}

// Renders only when something changed, so an idle Studio costs almost nothing.
let previous = performance.now();
function tick(now) {
  requestAnimationFrame(tick);
  player.advance(Math.min(now - previous, 100) / 1000);
  previous = now;
  if (!state.gesture) { if (stage.dirty) stage.render(); return; }
  $('play').textContent = player.playing ? 'Pause' : 'Play';
  const index = player.index;
  if (index !== state.shownFrame) { showFrame(index); stage.dirty = true; }
  if (stage.dirty) stage.render();
}

connectControls();
requestAnimationFrame(tick);
refresh();
