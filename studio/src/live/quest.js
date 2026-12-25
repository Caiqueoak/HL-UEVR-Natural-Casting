// Reads the real Quest controllers through WebXR. The headset must be awake and
// see the controllers, but nobody has to wear it: the head can be a fixed point.
import { controllerFromXR, headAtBrow, headFromXR } from './poses.js';

const PRESSED = 0.6;

export class QuestInput {
  constructor(onFrame, onChange) {
    this.onFrame = onFrame;
    this.onChange = onChange;
    this.worn = false;
  }

  get running() { return Boolean(this.session); }
  get ready() { return this.running && (this.worn || Boolean(this.head)); }

  async start(rightHanded) {
    if (!await navigator.xr?.isSessionSupported('immersive-vr')) {
      throw new Error('No headset found. Connect it with Virtual Desktop and open this page in Chrome.');
    }
    const session = await navigator.xr.requestSession('immersive-vr', { optionalFeatures: ['local-floor'] });
    try {
      // WebXR only delivers poses to a page that also draws to the headset.
      const gl = document.createElement('canvas').getContext('webgl2', { xrCompatible: true });
      await gl.makeXRCompatible();
      session.updateRenderState({ baseLayer: new XRWebGLLayer(session, gl) });
      this.space = await session.requestReferenceSpace('local-floor').catch(() => session.requestReferenceSpace('local'));
      this.gl = gl;
    } catch (error) {
      session.end();
      throw error;
    }
    Object.assign(this, { session, rightHanded, head: undefined, previous: undefined, facePressed: true, tracked: undefined });
    session.addEventListener('end', () => { this.session = undefined; this.onChange(); });
    session.requestAnimationFrame((time, frame) => this.read(time, frame));
    this.onChange();
  }

  stop() { this.session?.end(); }

  read(time, xrFrame) {
    const { session, gl } = this;
    if (!session) return;
    session.requestAnimationFrame((nextTime, nextFrame) => this.read(nextTime, nextFrame));
    gl.bindFramebuffer(gl.FRAMEBUFFER, session.renderState.baseLayer.framebuffer);
    gl.clearColor(0.07, 0.09, 0.11, 1);
    gl.clear(gl.COLOR_BUFFER_BIT);

    const dt = this.previous === undefined ? 0 : (time - this.previous) / 1000;
    this.previous = time;
    const hands = this.readHands(xrFrame);
    const wand = hands[this.rightHanded ? 'right' : 'left'], off = hands[this.rightHanded ? 'left' : 'right'];
    this.reportTracking(Boolean(wand?.pose && off?.pose));
    this.placeHead(wand, off);
    const head = this.worn ? this.wornHead(xrFrame) : this.head;
    if (!head || dt <= 0) return;
    // Without a pose the last one is repeated and marked as not tracked, as in the game.
    this.last = { wand: wand?.pose ?? this.last?.wand, off: off?.pose ?? this.last?.off };
    if (!this.last.wand || !this.last.off) return;
    this.onFrame({
      ...this.last, head, tracked: this.tracked,
      inputs: {
        wandTrigger: wand?.trigger ?? 0, offTrigger: off?.trigger ?? 0, wandGrip: wand?.grip ?? false, offGrip: off?.grip ?? false,
        stickX: hands.left?.stick[0] ?? 0, stickY: -(hands.left?.stick[1] ?? 0),
      },
    }, dt);
  }

  readHands(xrFrame) {
    const hands = {};
    for (const source of this.session.inputSources) {
      if (!source.gripSpace || !source.gamepad) continue;
      const grip = xrFrame.getPose(source.gripSpace, this.space), aim = xrFrame.getPose(source.targetRaySpace, this.space);
      const { buttons, axes } = source.gamepad;
      hands[source.handedness] = {
        // An emulated position means the cameras do not see the controller.
        pose: grip && aim && !grip.emulatedPosition && controllerFromXR(list(grip.transform.position), list(aim.transform.orientation, true)),
        trigger: buttons[0]?.value ?? 0,
        grip: (buttons[1]?.value ?? 0) > PRESSED,
        face: Boolean(buttons[4]?.pressed || buttons[5]?.pressed),
        stick: [axes[2] ?? 0, axes[3] ?? 0],
      };
    }
    return hands;
  }

  reportTracking(tracked) {
    if (tracked === this.tracked) return;
    this.tracked = tracked;
    this.onChange();
  }

  placeHead(wand, off) {
    const pressed = Boolean(wand?.face || off?.face);
    if (pressed && !this.facePressed && wand?.pose) {
      this.head = headAtBrow(wand.pose) ?? this.head;
      this.onChange();
    }
    this.facePressed = pressed;
  }

  wornHead(xrFrame) {
    const viewer = xrFrame.getViewerPose(this.space);
    return viewer && headFromXR(list(viewer.transform.position), list(viewer.transform.orientation, true));
  }
}

const list = ({ x, y, z, w }, withW) => withW ? [x, y, z, w] : [x, y, z];
