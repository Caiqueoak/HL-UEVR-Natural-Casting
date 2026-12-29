import * as THREE from 'three';
import { followGeneration, loadGesture, loadIndex, loadSelection, statusText } from './page/data.js';
import { EndPoses } from './movement/end-poses.js';
import { renderDetails } from './page/details.js';
import { renderLibrary } from './page/library.js';
import { available as canSimulate } from './simulator/connection.js';
import { Simulator } from './simulator/simulator.js';
import { Trail } from './simulator/room/trail.js';
import { guideView } from './movement/guide-view.js';
import { Mannequin } from './scene/mannequin.js';
import { Overlays } from './movement/overlays.js';
import { Player } from './movement/player.js';
import { toScene } from './scene/space.js';
import { Stage } from './scene/stage.js';

const $ = id => document.getElementById(id);
const stage = new Stage($('viewport'));
const mannequin = new Mannequin(stage.scene);
mannequin.makeBodyTranslucent();
// The reference around the hands; the simulator can hide it.
const guides = new THREE.Group();
stage.scene.add(guides);
const overlays = new Overlays(guides);
const endPoses = new EndPoses(guides);
const trail = new Trail(stage.scene);
const player = new Player();
const state = { index: undefined, gesture: undefined, id: location.hash.slice(1), rightHanded: true, inspected: undefined, view: 'guide', shownFrame: -1 };

const simulator = new Simulator({
  scene: stage.scene, panel: $('details'), result: $('result'),
  onPose: frame => {
    mannequin.stand(frame.stance, state.gesture.head);
    mannequin.setSolid(frame.stance.solid);
    showPose(frame, frame.stance.head.location);
    if (frame.stowed) for (const { hand } of Object.values(mannequin.arms)) hand.wand.group.visible = false;
    endPoses.showAt(undefined);
    trail.add(frame.wand.location, frame.inputs.wandTrigger);
  },
  onSelect: id => select(id),
  onGuide: id => showGuide(id),
  cloak: opacity => mannequin.cloak(opacity),
  onRide: riding => { const { target, offset } = riding ? RIDE_VIEW : ROOM_VIEW; stage.look(target, offset); },
});

const generation = followGeneration(async status => {
  $('status').textContent = statusText(status);
  $('status').classList.toggle('error', status.stage === 'error');
  const updated = status.stage === 'published' || status.stage === 'ready' || !state.index
    || (status.stage === 'tolerance' && status.id === state.id);
  if (updated) await refresh();
  if (status.stage === 'selection') await refreshSelection();
});

async function refresh() {
  try {
    state.index = await loadIndex();
  } catch { return; } // the first generation has not published yet
  const known = state.index.gestures.some(gesture => gesture.id === state.id);
  await select(known ? state.id : state.index.gestures[0].id, { keepTime: known });
}

// What the debug sequence asks for. It comes after the gestures, so the first page load may not find it yet.
async function refreshSelection() {
  try { simulator.useSelection(await loadSelection()); } catch { /* the generator says when it is there */ }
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
  drawGuide(gesture);
  if (state.view === 'guide') setView('guide');
  if (simulator.active) simulator.begin(gesture, state.index, rightHanded, $('ridegestures').checked);
  else renderDetails($('details'), gesture, rightHanded, overlays, showLayer);
  renderLibrary($('gestures'), state.index.gestures, gesture.id, select);
  state.shownFrame = -1;
}

// The path and the first and last pose of a movement around the hands.
function drawGuide(movement) {
  const clip = movement.clips[state.rightHanded ? 'right' : 'left'];
  overlays.rebuild(movement, clip, state.rightHanded);
  endPoses.rebuild(movement, clip, state.rightHanded);
  guides.visible = stage.dirty = true;
}

// Shows how to do what the simulator asks for. Without an id, or for something that is only a button, nothing.
async function showGuide(id) {
  state.guide = id;
  guides.visible = false;
  stage.dirty = true;
  const entry = state.index.guides?.find(guide => guide.id === id);
  if (id !== state.gesture.id && !entry) return;
  let movement = state.gesture;
  try { if (entry) movement = await loadGesture(entry); } catch (error) { console.warn('[studio]', error); return; }
  if (state.guide === id && simulator.active) drawGuide(movement);
}

function showFrame(index) {
  const frame = player.frames[index];
  showPose(frame);
  endPoses.showAt(frame.time);
  $('timeline').value = index;
  $('clock').value = `${Math.max(0, frame.time).toFixed(2)} s`;
  state.shownFrame = index;
}

function showPose(frame, head = state.gesture.head) {
  state.pose = frame;
  mannequin.update(frame, head, state.rightHanded);
  mannequin.setInputs(frame.inputs, state.rightHanded);
  if (state.inspected) stage.follow(toScene(frame[state.inspected].location));
  stage.dirty = true;
}

function showLayer(name, visible) {
  overlays.show(name, visible);
  if (name === 'palm') { mannequin.showPalms(visible); endPoses.showPalms(visible); }
  stage.dirty = true;
}

// The player's own view leaves out the head and torso, which would hide the hands.
function setView(name) {
  state.view = name;
  if (name === 'guide') {
    const { gesture, rightHanded } = state;
    const { target, offset } = guideView(gesture, gesture.clips[rightHanded ? 'right' : 'left'], rightHanded, stage.camera);
    stage.look(target, offset);
  } else stage.view(name);
  mannequin.body.visible = name !== 'player';
}

// From behind the player, with the hands and the target in view.
// From behind and to the side, far enough to see the whole mount.
const RIDE_VIEW = { target: new THREE.Vector3(0, 0.9, -0.3), offset: new THREE.Vector3(2.3, 1.1, 2.4) };
const ROOM_VIEW = { target: new THREE.Vector3(0, 1.1, -1.2), offset: new THREE.Vector3(0.3, 0.95, 3.1) };

function simulate(active) {
  if (!state.gesture || active === simulator.active) return;
  if (active) simulator.begin(state.gesture, state.index, state.rightHanded, $('ridegestures').checked);
  else simulator.end();
  trail.clear();
  stage.controls.enabled = !active;
  stage.grid.visible = !active;
  document.body.classList.toggle('simulating', active);
  for (const button of $('activity').children) button.setAttribute('aria-pressed', String((button.dataset.activity === 'simulator') === active));
  if (active) stage.look(ROOM_VIEW.target, ROOM_VIEW.offset); else setView('guide');
  mannequin.body.visible = true;
  if (!active) { mannequin.standStill(); mannequin.setSolid(false); showGesture(true); }
}

function connectControls() {
  stage.controls.addEventListener('start', () => { state.view = undefined; });
  $('activity').hidden = !canSimulate;
  $('activity').onclick = ({ target }) => { if (target.dataset.activity) simulate(target.dataset.activity === 'simulator'); };
  $('play').onclick = () => player.toggle();
  $('replay').onclick = () => player.replay();
  $('timeline').oninput = event => player.seek(Number(event.target.value));
  $('speed').onchange = event => { player.speed = Number(event.target.value); };
  $('loop').onchange = event => { player.loop = event.target.checked; };
  $('lefty').onchange = event => { state.rightHanded = !event.target.checked; if (state.gesture) showGesture(true); };
  $('ridegestures').onchange = () => { if (state.gesture) showGesture(true); };
  $('views').onclick = ({ target }) => {
    if (target.dataset.view) { state.inspected = undefined; setView(target.dataset.view); }
    if (target.dataset.hand && state.gesture) inspect(target.dataset.hand);
  };
  addEventListener('hashchange', () => { state.id = location.hash.slice(1); refresh(); });
  addEventListener('keydown', event => {
    if (event.code === 'Space' && !simulator.active && !['BUTTON', 'INPUT', 'SELECT'].includes(event.target.tagName)) { event.preventDefault(); player.toggle(); }
  });
}

function inspect(hand) {
  state.inspected = hand;
  state.view = undefined;
  mannequin.body.visible = true;
  const position = toScene(state.pose[hand].location);
  const outward = position.x > 0 ? 1 : -1;
  stage.look(position, new THREE.Vector3(-outward * 0.26, 0.17, -0.24));
}

// Renders only when something changed, so an idle Studio costs almost nothing.
let previous = performance.now();
function tick(now) {
  requestAnimationFrame(tick);
  const elapsed = Math.min(now - previous, 100) / 1000;
  previous = now;
  if (!state.gesture) { if (stage.dirty) stage.render(); return; }
  if (simulator.active) { // the headset's frames move the simulator
    if (stage.dirty && !simulator.immersed) stage.render();
    return;
  }
  player.advance(elapsed);
  $('play').textContent = player.playing ? 'Pause' : 'Play';
  const index = player.index;
  if (index !== state.shownFrame) showFrame(index);
  if (stage.dirty) stage.render();
}

connectControls();
requestAnimationFrame(tick);
refresh();
if (new URLSearchParams(location.search).has('resume')) {
  fetch('./data/debug-recovery.json', { cache: 'no-store' }).then(response => {
    if (!response.ok) throw new Error(`Recovery file unavailable (${response.status})`);
    return response.json();
  }).then(checkpoint => { simulator.debugRecovery = checkpoint; })
    .catch(error => console.warn('[studio]', error))
    .finally(refreshSelection);
} else refreshSelection();
