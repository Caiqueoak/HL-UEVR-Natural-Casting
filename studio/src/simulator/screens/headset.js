// What the player sees while wearing the headset: the training room around them,
// at the size and place of their own hands, and a board with the task and result.
import * as THREE from 'three';
import { toScene } from '../../scene/space.js';
import { Board } from './board.js';

const WIDTH = 1200, HEIGHT = 900, MARGIN = 50;
const PANEL_METRES = 1.1, PANEL_AT = [170, -95, 5]; // from the eyes, in UEVR centimetres
const TONES = { hit: '#37d67a', other: '#ffb84d', nothing: '#c3ccd8', bad: '#ff7a70' };

export class HeadsetView {
  constructor(scene) {
    this.scene = scene;
    this.rig = new THREE.Group();
    this.camera = new THREE.PerspectiveCamera(70, 1, 0.02, 50);
    this.rig.add(this.camera);
    this.board = new Board(WIDTH, HEIGHT, PANEL_METRES);
    this.board.mesh.visible = false;
    scene.add(this.rig, this.board.mesh);
  }

  // `onFrame` gets every headset frame before it is drawn.
  async start(session, onFrame, onFailure) {
    if (this.renderer?.getContext().isContextLost()) {
      this.renderer.dispose();
      this.renderer = undefined;
    }
    // A renderer of its own: the page's canvas keeps showing the scene.
    this.renderer ??= new THREE.WebGLRenderer({ antialias: true });
    const { renderer } = this;
    useBaseLayer();
    renderer.xr.enabled = true;
    renderer.xr.setReferenceSpaceType(session.enabledFeatures?.includes('local-floor') === false ? 'local' : 'local-floor');
    await renderer.xr.setSession(session);
    const loop = watchXR(session, onFailure);
    const lost = () => loop.fail(new Error('The headset renderer lost its graphics context.'));
    renderer.domElement.addEventListener('webglcontextlost', lost);
    session.addEventListener('end', () => {
      loop.close();
      renderer.domElement.removeEventListener('webglcontextlost', lost);
      renderer.setAnimationLoop(null);
    }, { once: true });
    renderer.setAnimationLoop((time, frame) => {
      if (!frame) return;
      loop.draw(() => {
        const space = renderer.xr.getReferenceSpace();
        if (space) onFrame(time, frame, space);
        renderer.render(this.scene, this.camera);
      });
    });
  }

  // Lines the scene up so that the mannequin's head is where `anchor` is.
  place(anchor, origin) {
    const { position, turn } = sceneFromRoom(anchor, origin);
    this.rig.position.copy(position);
    this.rig.rotation.y = turn;
    this.board.mesh.position.copy(toScene(origin.map((value, i) => value + PANEL_AT[i])));
    this.board.mesh.lookAt(toScene(origin));
  }

  // `lines` are { text, tone, size }; the question, if any, stays at the bottom.
  show({ heading, title, lines, question, help }) {
    const { board } = this;
    board.mesh.visible = true;
    board.show([heading, title, lines, question, help], context => {
      context.fillStyle = '#101926eb';
      context.beginPath(); context.roundRect(0, 0, WIDTH, HEIGHT, 32); context.fill();
      board.write(heading, MARGIN, 32, 30, '#96a2b3');
      let y = board.write(title, MARGIN, 74, 70, '#f2f5fa', { weight: 700 }) + 8;
      for (const { text, tone, size = 38 } of lines) y = board.write(text, MARGIN, y, size, TONES[tone] ?? '#dfe7f0') + 12;
      if (question) {
        context.fillStyle = '#22466b';
        context.beginPath(); context.roundRect(MARGIN - 20, HEIGHT - 230, WIDTH - 2 * MARGIN + 40, 140, 20); context.fill();
        board.write(question, MARGIN, HEIGHT - 214, 40, '#ffd078', { weight: 650 });
      }
      board.write(help, MARGIN, HEIGHT - 62, 29, '#96a2b3');
    });
  }
}

// Three.js schedules the next frame only after the frame callback returns.
export function watchXR(session, onFailure, timeout = 4000) {
  let finished = false, timer;
  function arm() {
    clearTimeout(timer);
    if (!finished && session.visibilityState === 'visible') {
      timer = setTimeout(() => fail(new Error('The headset stopped sending frames.')), timeout);
    }
  }
  function close() {
    finished = true;
    clearTimeout(timer);
    session.removeEventListener('visibilitychange', arm);
  }
  function fail(error) {
    if (finished) return;
    close();
    queueMicrotask(() => onFailure(error));
  }
  session.addEventListener('visibilitychange', arm);
  arm();
  return { close, fail, draw(render) {
    if (finished) return;
    arm();
    try { render(); } catch (error) { fail(error); }
  } };
}

// three.js draws to a projection layer whenever the browser has the function for it, also
// in a session without the 'layers' feature. Chrome 159 with Virtual Desktop then delivers
// no frame at all. Without the function three.js uses the session's base layer.
export function useBaseLayer(binding = globalThis.XRWebGLBinding) {
  if (binding) delete binding.prototype.createProjectionLayer;
}

// The move from the room to the scene; the counterpart of `seenFromHead`.
export function sceneFromRoom(anchor, origin) {
  const turn = Math.atan2(anchor.direction[1], anchor.direction[0]);
  const position = toScene(origin).sub(toScene(anchor.location).applyAxisAngle(new THREE.Vector3(0, 1, 0), turn));
  return { position, turn };
}
