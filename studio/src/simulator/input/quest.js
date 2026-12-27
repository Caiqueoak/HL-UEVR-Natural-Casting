// Reads the real Quest controllers through WebXR. The headset is worn, or stands
// awake where it sees the controllers and the head is a fixed point.
import { Centring } from './centring.js';
import { controllerFromXR, headAtBrow, headFacing, headFacingAtBrow, headFromXR } from './poses.js';

const PRESSED = 0.6, STICK_BACK = 0.3;

export class QuestInput {
  // While the headset is worn, `onButton` gets 'left' or 'right' once per push of a
  // stick, 'lower' for X and 'upper' for Y. A and B belong to the game.
  constructor(view, { onFrame, onChange, onButton, onFailure }) {
    Object.assign(this, { view, onFrame, onChange, onButton, onFailure, worn: true, facing: true, centring: new Centring() });
  }

  get running() { return Boolean(this.session); }
  get ready() { return this.running && Boolean(this.worn ? this.anchor : this.head); }

  async start(rightHanded, origin) {
    if (!await navigator.xr?.isSessionSupported('immersive-vr')) {
      throw new Error('No headset found. Connect it with Virtual Desktop and open this page in Chrome.');
    }
    const session = await navigator.xr.requestSession('immersive-vr', { optionalFeatures: ['local-floor'] });
    Object.assign(this, {
      session, rightHanded, origin, head: undefined, anchor: undefined, last: undefined, previous: undefined, tracked: undefined,
      held: { lower: true, upper: true }, stickPushed: true,
    });
    this.centring.restart();
    session.addEventListener('visibilitychange', () => this.centreWhenWornAgain());
    session.addEventListener('end', () => { this.session = undefined; this.onChange(); });
    try {
      await this.view.start(session, (time, frame, space) => this.read(time, frame, space), error => this.fail(session, error));
    } catch (error) {
      session.end().catch(() => {});
      throw error;
    }
    this.onChange();
  }

  fail(session, error) {
    if (this.session !== session) return;
    console.error('[studio XR]', error);
    session.end().catch(endError => {
      console.error('[studio XR] Could not end session', endError);
      if (this.session === session) { this.session = undefined; this.onChange(); }
    });
    this.onFailure(error);
  }

  stop() { this.session?.end(); }

  read(time, xrFrame, space) {
    if (!this.session) return;
    this.useSpace(space);
    const dt = this.previous === undefined ? 0 : (time - this.previous) / 1000;
    this.previous = time;
    const hands = this.readHands(xrFrame);
    const wand = hands[this.rightHanded ? 'right' : 'left'], off = hands[this.rightHanded ? 'left' : 'right'];
    this.reportTracking(Boolean(wand?.pose && off?.pose));
    const viewer = this.headsetPose(xrFrame);
    if (this.worn) this.useWorn(hands.left, viewer, dt); else this.placeHead(wand, off, viewer);
    if (!this.session) return;
    if (this.worn) this.useStick([wand, off].map(hand => hand?.stick ?? [0, 0]));
    const head = this.worn ? viewer : this.head;
    if (!head || dt <= 0) return;
    // Without a pose the last one is repeated and marked as not tracked, as in the game.
    this.last = { wand: wand?.pose ?? this.last?.wand, off: off?.pose ?? this.last?.off };
    if (!this.last.wand || !this.last.off) return;
    this.onFrame({
      ...this.last, head, anchor: this.anchor ?? head, tracked: this.tracked,
      inputs: {
        wandTrigger: wand?.trigger ?? 0, offTrigger: off?.trigger ?? 0, wandGrip: wand?.grip ?? false, offGrip: off?.grip ?? false,
        leftStick: gameStick(hands.left), rightStick: gameStick(hands.right),
        leftStickClick: hands.left?.click ?? false, rightStickClick: hands.right?.click ?? false,
        a: hands.right?.lower ?? false, b: hands.right?.upper ?? false,
      },
    }, dt);
  }

  // The headset's own recentring moves the space under the room.
  useSpace(space) {
    if (space === this.space) return;
    this.space = space;
    space.addEventListener?.('reset', () => this.centring.restart());
  }

  centreWhenWornAgain() {
    const state = this.session?.visibilityState;
    if (state === 'visible' && this.hidden) this.centring.restart();
    if (state !== 'visible-blurred') this.hidden = state === 'hidden';
  }

  readHands(xrFrame) {
    const hands = {};
    for (const source of this.session.inputSources) {
      if (!source.gripSpace || !source.gamepad) continue;
      const grip = xrFrame.getPose(source.gripSpace, this.space), aim = xrFrame.getPose(source.targetRaySpace, this.space);
      const { buttons, axes } = source.gamepad;
      hands[source.handedness] = {
        // An emulated position means the cameras do not see the controller.
        pose: grip && aim && !grip.emulatedPosition && controllerFromXR(list(grip.transform.position), list(aim.transform.orientation, true), list(grip.transform.orientation, true)),
        trigger: buttons[0]?.value ?? 0,
        grip: (buttons[1]?.value ?? 0) > PRESSED,
        lower: Boolean(buttons[4]?.pressed), upper: Boolean(buttons[5]?.pressed), // A or X, B or Y
        stick: [axes[2] ?? 0, axes[3] ?? 0], click: Boolean(buttons[3]?.pressed),
      };
    }
    return hands;
  }

  reportTracking(tracked) {
    if (tracked === this.tracked) return;
    this.tracked = tracked;
    this.onChange();
  }

  // The simulator keeps X, Y and the sticks' sideways pushes for itself.
  pressed(name, ...hands) {
    const now = hands.some(hand => hand?.[name]), fresh = now && !this.held[name];
    this.held[name] = now;
    return fresh;
  }

  useWorn(left, viewer, dt) {
    const head = this.centring.follow(viewer, dt);
    if (head) {
      const first = !this.anchor;
      this.anchor = head;
      this.view.place(head, this.origin);
      if (first) this.onChange();
    }
    for (const name of ['lower', 'upper']) if (this.pressed(name, left)) this.onButton(name);
  }

  // The next frame puts the room in front of the player again.
  centre() { this.centring.restart(); }

  pulse(side, strength = 0.5, milliseconds = 60) {
    const source = [...this.session?.inputSources ?? []].find(({ handedness }) => handedness === side);
    source?.gamepad?.hapticActuators?.[0]?.pulse?.(strength, milliseconds);
  }

  // A headset nobody wears does not say where the player's head is.
  placeHead(wand, off, headset) {
    const lower = this.pressed('lower', wand, off), upper = this.pressed('upper', wand, off);
    let head;
    if (!this.facing) head = (lower || upper) && wand?.pose && headAtBrow(wand.pose);
    else if (!headset) return;
    else if (upper && wand?.pose) head = headFacingAtBrow(headset, wand.pose);
    else if ((lower || !this.head) && wand?.pose && off?.pose) head = headFacing(headset, [wand.pose, off.pose]);
    if (head) { this.head = head; this.onChange(); }
  }

  useStick(sticks) {
    const [x, y] = sticks.reduce((a, b) => (Math.hypot(...b) > Math.hypot(...a) ? b : a));
    const push = Math.max(Math.abs(x), Math.abs(y));
    if (push < STICK_BACK) this.stickPushed = false;
    if (push < PRESSED || this.stickPushed) return;
    this.stickPushed = true;
    if (Math.abs(x) > Math.abs(y)) this.onButton(x > 0 ? 'right' : 'left');
  }

  headsetPose(xrFrame) {
    const viewer = xrFrame.getViewerPose(this.space);
    if (!viewer) return undefined;
    const position = list(viewer.transform.position);
    // Before the first real pose, Virtual Desktop reports a head exactly at the origin.
    return position.some(value => value !== 0) ? headFromXR(position, list(viewer.transform.orientation, true)) : undefined;
  }
}

// Up is positive in the game.
const gameStick = hand => hand ? [hand.stick[0], -hand.stick[1]] : [0, 0];
const list = ({ x, y, z, w }, withW) => withW ? [x, y, z, w] : [x, y, z];
