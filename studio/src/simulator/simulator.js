// A training room for the gestures, without the game: the live poses of the Quest controllers go to the
// mod's own recognizer and the spell it casts acts on the room.
import { directionToScene, toScene, WAND_LENGTH } from '../scene/space.js';
import { holdsSomething, isPulled } from './attempts.js';
import * as connection from './connection.js';
import { Microphone } from './input/microphone.js';
import { seenFromHead } from './input/poses.js';
import { QuestInput } from './input/quest.js';
import { Isolation } from './isolation.js';
import { Review } from './review.js';
import { RideCoach } from './ride-coach.js';
import { RideLog } from './ride-log.js';
import { spellOf } from './room/effects.js';
import { Rides } from './room/rides.js';
import { Gear } from './room/gear.js';
import { Hud } from './room/hud.js';
import { Room } from './room/room.js';
import { ACTIVITIES, assignment, headsetBoard, mountAssignment, questStatus, rideAssignment, streakSummary, wandWarning } from './screens/briefing.js';
import { HeadsetView } from './screens/headset.js';
import { Menu } from './screens/menu.js';
import { renderPagePanel } from './screens/page-panel.js';
import { REPORTED, Streak } from './streak.js';
import { COMMANDS, forHands, RIDE_WORDS, RIDING_STYLES, rideWords, spellTitle, words } from './texts.js';

const RESULT_SECONDS = 4;
const DEBUG_CHECKPOINT = 'studio:debug-checkpoint';
const RIDING_STYLE = 'studio:riding-style';
const ENDS_RIDE = ['ride/getoff', 'ride/broomoff'];
const storedStyle = () => Object.hasOwn(RIDING_STYLES, localStorage.getItem(RIDING_STYLE)) ? localStorage.getItem(RIDING_STYLE) : 'lean';
const NEXT_SECONDS = 1.5; // the last effect of a finished streak plays before the next spell
const RIDE_AGAIN_SECONDS = 1.5; // the hands come back before the mount stands still again
const REPORTED_SECONDS = 4; // of movement kept when the player says that nothing came out

// What a word, not a movement, brings out; no attempt at a spell ends with it.
const CALLED_BY_VOICE = ['body:call', 'spell:Spell_UpHippogriff', 'spell:Spell_UpGraphorn'];

// What calls each mount, to say again after getting off.
const MOUNT_CALLS = { broom: 'Spell_UpBroom', hippogriff: 'Spell_UpHippogriff', graphorn: 'Spell_UpGraphorn' };

const EMPTY_BODY = { inside: [], yaw: 0, stowed: false, holding: null };

const OPEN_HANDS = { wandTrigger: 0, offTrigger: 0, wandGrip: false, offGrip: false };

export class Simulator {
  // `onPose` draws a frame seen from the mannequin's head, `onSelect`
  // changes the target, `onGuide` shows the path of the
  // movement with the given id, or none.
  constructor({ scene, panel, result, onPose, onSelect, onGuide, onRide, cloak }) {
    Object.assign(this, {
      panel, result, onPose, onSelect, onGuide, onRide,
      active: false, activity: 'streak', guide: true, body: EMPTY_BODY, problem: '', waiting: 0, riding: storedStyle(),
    });
    this.view = new HeadsetView(scene);
    this.room = new Room(scene, cloak);
    this.gear = new Gear(scene);
    this.hud = new Hud(scene);
    this.rides = new Rides(scene);
    this.menu = new Menu(scene);
    this.streaks = { streak: new Streak(), debug: new Streak({ needed: 10, collecting: true }) };
    this.selection = { chosen: [], movements: {} };
    this.review = new Review({
      save: connection.save, situation: () => this.situation(), judge: (attempt, recognized, quiet) => this.judge(attempt, recognized, quiet), show: (text, tone) => this.show(text, tone), onChange: () => this.render(),
    });
    this.isolation = new Isolation(connection.save);
    this.rideLog = new RideLog(connection.save);
    this.connectInputs();
    connection.onEvent(event => this.receive(event));
  }

  connectInputs() {
    this.quest = new QuestInput(this.view, {
      onFrame: (frame, dt) => this.advance(frame, dt), onChange: () => this.render(), onButton: name => this.press(name),
      onFailure: error => this.recoverFromXR(error),
    });
    this.voice = new Microphone({ onSpell: name => this.useVoice(name), onChange: () => this.render() });
  }

  // Starts over with the given gesture of the generator's `index`; called again whenever it changes. A command stays until something else is chosen.
  begin(gesture, { gestures, guides = [] }, rightHanded) {
    if (!this.active) this.room.enter();
    if (gesture.id !== this.gesture?.id) this.command = undefined;
    Object.assign(this, { active: true, gesture, rightHanded, coach: new RideCoach(guides.filter(({ mounts }) => mounts.length)),
      spells: gestures.map(entry => ({ ...entry, ...forHands(words(entry), rightHanded), sends: [entry.expected] })), commands: COMMANDS.map(command => forHands(command, rightHanded)) });
    this.quest.rightHanded = rightHanded;
    this.aim();
  }

  // Asks for the chosen spell or command, from zero.
  aim() {
    this.waiting = this.ridingAgain = 0;
    const { goal } = this;
    if (goal) this.streak.aim(goal.key, { action: goal.id, times: goal.times, afterSpell: goal.afterSpell, refuses: goal.refuse });
    if (goal?.mount && this.ride?.mount === goal.mount) this.coachGoal(); // starting over would end the ride
    else this.restart();
    this.render();
  }

  // Teaches the movement of the current riding step, in its own speed style.
  coachGoal() {
    const { id, mount } = this.goal;
    this.coach.aim(mount, this.ridingStyle, id);
    this.showGuide();
  }

  restart() {
    this.context = this.goal?.conditions ?? {};
    this.body = EMPTY_BODY;
    this.followRide(undefined);
    this.broom = undefined;
    this.rides.clear();
    this.hud.clear();
    this.waitingForRelease = true;
    this.review.attempts.clear();
    this.room.setTarget(this.goal?.sends[0]);
    this.showGuide();
    this.startSession();
  }

  // A riding step starts on its mount, so that it tests only its movement.
  startSession() { connection.begin({ context: this.context, rightHanded: this.rightHanded, mount: this.goal?.mount }); }

  // A new try starts the ride over: speed, boost and height stay after the movement that gave them, so a riding step
  // gets a standing mount. A step on foot that got the player on a mount puts them down, to try again and move on.
  rideAgain(dt) {
    if (this.ridingAgain <= 0) return;
    this.ridingAgain -= dt;
    if (this.ridingAgain > 0) return;
    if (!this.goal?.mount) this.followRide(undefined);
    this.startSession();
  }

  end() {
    this.active = false;
    this.isolation.store();
    this.quest.stop();
    this.voice.stop();
    this.menu.close();
    this.room.leave();
    this.followRide(undefined);
    this.rides.clear();
    this.hud.clear();
    this.gear.root.visible = this.view.board.mesh.visible = false;
    connection.end();
    this.show('');
  }

  // Everything that can be asked for.
  get items() { return [...this.spells, ...this.commands]; }

  // The movements on a mount. Only the debug sequence asks for them, each with the mount to try it on.
  get rideItems() {
    return this.coach.all.map(({ id }) => ({ id, ...forHands(rideWords(id), this.rightHanded), sends: [] }));
  }
  get practising() { return this.activity !== 'free'; }
  get streak() { return this.streaks[this.activity]; }

  // What the sequence goes through: everything, or what the debug selection chose. The `key` tells apart the steps
  // that test the same spell in different ways.
  get tasks() {
    if (this.activity !== 'debug') return this.items.map(item => ({ ...item, key: item.id }));
    const taskOf = (item, choice) => ({ ...item, ...choice, key: [item.id, choice.step].filter(Boolean).join('#'), title: [item.title, choice.step].filter(Boolean).join(': ') });
    const items = [...this.items, ...this.rideItems];
    return this.selection.chosen.flatMap(choice => items.filter(({ id }) => id === choice.id).map(item => taskOf(item, choice)));
  }

  // Why the debug sequence asks for the goal.
  get reasons() { return (this.goal?.reasons ?? []).map(({ text, other }) => other ? `${text} ${this.review.titleOf(other)}` : text); }

  // The task asked for. Free play asks for nothing.
  get goal() {
    const { tasks } = this;
    if (!this.practising || !tasks.length) return undefined;
    const { id } = this.command ?? this.gesture, same = tasks.filter(task => task.id === id);
    const task = same.find(({ key }) => key === this.taskKey) ?? same[0] ?? { ...this.items.find(item => item.id === id), key: id };
    return this.command ? task : { ...task, conditions: this.gesture.conditions, probe: this.gesture.probe };
  }

  get immersed() { return this.quest.running && this.quest.worn; }

  // What a movement was made for, as the recordings keep it.
  situation() {
    const { items, goal, rightHanded, activity, context } = this;
    // Whatever comes out is unwanted in a step that refuses, and in one that isolates while the free trigger is released.
    const unwanted = Boolean(goal?.refuse || (goal?.isolated && !this.isolation.active));
    return { items, goal, unwanted, movement: this.selection.movements[goal?.id], rightHanded, source: 'quest', activity, context };
  }

  // Frames --------------------------------------------------------------------

  // One frame of the player's hands: the menu or the recognizer gets it, then the room is drawn.
  advance(frame, dt) {
    this.waitForNextSpell(dt);
    this.rideAgain(dt);
    const seen = this.asSeenFromTheHead(frame);
    const choosing = this.menu.open;
    if (choosing) this.pointAtMenu(seen.wand, frame.inputs);
    const situation = this.situation(), inputs = this.isolation.filter(this.inputsForCasting(frame.inputs, choosing), situation.goal);
    const sent = this.sendToRecognizer(frame, inputs, dt, choosing);
    this.isolation.add(sent, situation);
    if (!choosing && !this.ride) this.review.attempts.add(sent); // the grips hold the reins
    if (this.ride && !choosing) this.rideLog.add(sent, this.ride, this.rightHanded);
    this.updateRoom(frame, seen, dt);
    this.onPose({
      wand: seen.wand, off: seen.off, stowed: this.body.stowed, stance: { head: seen.head, facing: seen.facing, solid: this.immersed },
      inputs: { ...inputs, wandTrigger: isPulled(inputs.wandTrigger), offTrigger: isPulled(inputs.offTrigger) },
    });
  }

  // The scene is drawn around the place where the player's head was centred.
  asSeenFromTheHead({ wand, off, head, anchor = head }) {
    const seen = controller => seenFromHead(controller, anchor, this.gesture.head);
    const along = direction => seen({ location: head.location, direction, right: [0, 1, 0] });
    this.seenHead = along(head.direction);
    return {
      wand: seen(wand), off: seen(off), head: this.seenHead, facing: along([Math.cos(this.body.yaw), Math.sin(this.body.yaw), 0]).direction,
      place: location => seen({ location, direction: [1, 0, 0], right: [0, 1, 0] }).location,
    };
  }

  pointAtMenu(wand, inputs) {
    const item = this.menu.point(wand);
    if (item && isPulled(inputs.wandTrigger) && !this.triggerHeld) this.choose(item);
  }

  // What was held when something was chosen or the next spell began must be released before it counts.
  inputsForCasting(inputs, choosing) {
    this.triggerHeld = isPulled(inputs.wandTrigger);
    if (choosing) this.waitingForRelease = true;
    else if (!holdsSomething(inputs)) this.waitingForRelease = false;
    return this.waitingForRelease ? { ...inputs, ...OPEN_HANDS } : inputs;
  }

  sendToRecognizer({ wand, off, head, tracked }, inputs, dt, paused) {
    const [right, left] = this.rightHanded ? [wand, off] : [off, wand];
    const sent = { dt, right, left, head, tracked, inputs, paused, riding: this.ridingStyle };
    connection.sendFrame(sent);
    return sent;
  }

  updateRoom({ wand, off, head, inputs }, seen, dt) {
    this.gear.update({
      zones: this.zones, yaw: this.body.yaw, head, inside: this.body.inside, holding: this.body.holding, left: this.rightHanded ? off : wand,
      rightHanded: this.rightHanded, stowed: this.body.stowed, seen: seen.place,
    });
    this.rides.update(dt, {
      broom: this.broom && this.placedBroom(seen.place), ride: this.ride, eyes: toScene(seen.head.location).y,
      hands: [[seen.wand, inputs.wandGrip], [seen.off, inputs.offGrip]].filter(([, grips]) => grips).map(([hand]) => toScene(hand.location)),
    });
    // Riding, the training room and the things worn give way to the open air.
    this.room.root.visible = !this.rides.mounted;
    if (this.rides.mounted) this.gear.root.visible = false;
    const along = directionToScene(seen.wand.direction);
    this.room.update(dt, toScene(seen.wand.location).addScaledVector(along, WAND_LENGTH), along);
    this.hud.update(dt, { left: this.rightHanded ? seen.off : seen.wand, wand: seen.wand, eyes: toScene(seen.head.location) });
  }

  // The called broom in the scene, its handle turned away from the player.
  placedBroom(place) {
    const { position: [x, y, z], yaw } = this.broom;
    const at = location => toScene(place(location));
    const position = at([x, y, z]);
    return { position, along: at([x + 100 * Math.cos(yaw), y + 100 * Math.sin(yaw), z]).sub(position).normalize() };
  }

  // The streak -----------------------------------------------------------------

  // Counts an attempt and says what the player reads about it.
  judge(attempt, recognized, quiet) {
    const { streak } = this, { goal } = this;
    const verdict = streak.add(attempt, recognized, quiet);
    const progress = `${streak.count} of ${streak.needed}`;
    const [text, tone] = {
      hit: [progress, 'hit'], done: [`${goal.title}: complete`, 'hit'],
      miss: [quiet ? `${this.review.titleOf(recognized)} came out. Nothing should.${goal.refuse ? ` ${progress} recorded.` : ''}` : `${recognized ? `${this.review.titleOf(recognized)} came out` : 'Nothing came out'}. ${streak.collecting ? `Still ${progress}` : 'Start over'}.`, 'bad'], ignored: [`Did not count: ${streak.ignoredBecause}.`, 'nothing'],
    }[verdict];
    const complete = goal.refuse ? streak.isDone(goal.key) : verdict === 'done';
    if (verdict !== 'ignored') this.waiting = complete ? this.waiting || NEXT_SECONDS : 0; // more of the same do not delay the next
    if (this.activity === 'debug' && verdict !== 'ignored') this.keepDebugProgress();
    return { verdict, text, tone, streak: { run: streak.run, needed: streak.needed, count: streak.count, verdict } };
  }

  waitForNextSpell(dt) {
    if (this.waiting <= 0 || (this.ride && !this.goal?.mount)) return; // choosing again would end a free ride
    this.waiting -= dt;
    if (this.waiting > 0) return;
    const next = this.streak.next(this.tasks.map(({ key }) => key));
    if (next) this.select(next);
    else { this.show('Sequence complete', 'hit'); this.render(); }
  }

  // Some movements use no button, so only the player knows that one of them gave nothing.
  reportNothing() { if (this.waiting <= 0) this.review.attempts.finish({ miss: REPORTED }, REPORTED_SECONDS); }

  setNeeded(value) { this.streak.setNeeded(value); this.render(); }

  restartStreak() {
    this.streak.clear();
    this.review.reset();
    this.startWith(this.tasks[0]);
    if (this.activity === 'debug') this.keepDebugProgress();
  }

  startWith(task) { if (task) this.select(task.key); else this.aim(); }

  // The generator chose again what the debug sequence asks for.
  useSelection(selection) {
    this.selection = selection;
    if (this.active && this.activity === 'debug') this.stayInTasks();
  }

  stayInTasks() {
    if (this.activity === 'debug' && this.tasks.length && !this.debugRestored) {
      this.debugRestored = true;
      const checkpoint = this.readDebugProgress();
      const key = checkpoint && this.streak.resume(checkpoint, this.tasks);
      if (key) { this.select(key); return; }
    }
    if (this.tasks.some(({ id }) => id === this.goal?.id)) this.aim();
    else this.startWith(this.tasks[0]);
  }

  readDebugProgress() {
    try { return JSON.parse(localStorage.getItem(DEBUG_CHECKPOINT)) ?? this.debugRecovery; }
    catch (error) { console.warn('[studio] Could not read debug progress', error); return this.debugRecovery; }
  }

  keepDebugProgress() {
    try { localStorage.setItem(DEBUG_CHECKPOINT, JSON.stringify(this.streak.checkpoint())); }
    catch (error) { console.warn('[studio] Could not save debug progress', error); }
  }

  // Only somebody who went through everything can say that this version is good.
  get approvable() { return this.activity === 'streak' && this.tasks.every(({ key }) => this.streak.isDone(key)); }

  approve() {
    connection.approve();
    this.show('Version approved', 'hit');
  }

  // A command has no path to load, so the page keeps the last gesture behind it.
  select(key) {
    const id = this.tasks.find(task => task.key === key)?.id ?? key;
    this.taskKey = key;
    this.command = [...COMMANDS, ...this.rideItems].find(command => command.id === id);
    if (this.command || id === this.gesture.id) this.aim();
    else this.onSelect(id);
  }

  confirm() {
    if (this.goal?.mount && this.ride?.mount !== this.goal.mount) { this.restart(); this.render(); return; }
    if (this.ride) return;
    if (this.goal) this.reportNothing(); else this.review.confirm();
  }

  // The recognizers ------------------------------------------------------------

  receive({ cast, miss, error, ready, zones, broom, ride, hud, ...body }) {
    if (!this.active) return;
    if (hud) this.hud.show(hud);
    if (broom !== undefined) this.broom = broom || undefined;
    if (ride === false && this.ride && ENDS_RIDE.includes(this.goal?.id)) this.countRide(); // only the mod ends a ride here
    if (ride !== undefined) this.followRide(ride || undefined);
    if (ready) this.problem = '';
    if (zones) this.zones = zones;
    if (body.inside) this.followBody(body);
    if (error) { this.problem = error; this.render(); }
    if (cast) this.useCast(cast);
    if (miss && !this.ride && !this.goal?.mount) this.review.attempts.reject(miss);
  }

  followRide(ride) {
    if (!ride) this.rideLog.store();
    const changed = this.ride?.mount !== ride?.mount;
    this.ride = ride;
    if (!changed) { this.followCoach(); return; }
    this.review.attempts.clear();
    if (ride && this.practising && !this.goal?.mount) this.ridingAgain = RIDE_AGAIN_SECONDS;
    if (ride) this.coach.start(ride.mount, this.riding);
    if (ride && this.goal?.mount === ride.mount) this.coachGoal();
    this.onRide(Boolean(ride));
    this.showGuide();
    this.show(ride ? `Riding the ${ride.mount}` : 'Back on your feet', 'hit');
    this.render();
  }

  // Shows the next riding movement when this one is done.
  followCoach() {
    if (this.goal?.mount && this.ride?.mount !== this.goal.mount) return;
    const done = this.ride && this.coach.follow(this.ride);
    if (!done) return;
    if (this.goal?.mount) { this.coachGoal(); this.countRide(); return; }
    this.show(`${rideWords(done.id).title}: done`, 'hit');
    this.showGuide();
    this.render();
  }

  // The mod's ride did what the step asks for; a movement on a mount casts nothing.
  countRide() {
    const { text, tone } = this.judge({ result: {}, frames: [] }, this.goal.id);
    this.show(text, tone);
    this.ridingAgain = this.streak.isDone(this.goal.key) ? 0 : RIDE_AGAIN_SECONDS;
    this.render();
  }

  useCast(cast) {
    if (CALLED_BY_VOICE.includes(cast)) return;
    this.hud.cool(cast); // the wand cools after any spell that leaves it
    if (this.goal?.mount) return;
    if (this.ride) return; // the mount's own controls, not an attempt at anything
    if (this.goal?.after === cast) return; // on the way to what was asked for
    if (this.goal?.also?.includes(cast)) return; // what the game gets besides
    if (this.isolation.active && !this.goal.sends.includes(cast)) return;
    this.room.play(cast);
    this.review.attempts.finish({ cast });
  }

  // A spoken spell. It is not a movement, so it is neither recorded nor asked about.
  useVoice(name) {
    if (!this.active || this.menu.open) return;
    const word = RIDE_WORDS.find(({ spell }) => spell === name);
    if (word) { this.say(word); return; }
    if (this.body.stowed) { this.show('Draw the wand first', 'nothing'); return; }
    const output = `spell:${name}`, title = spellTitle(spellOf(output));
    this.review.remember({ text: `${title} (voice)`, className: this.goal?.sends.includes(output) ? 'good' : '' });
    this.room.play(output);
    this.hud.cool(output);
    this.show(title, 'hit');
    this.render();
  }

  // A word that calls a mount or gets off one: the mod's rules decide what it does.
  say({ spell, say }) {
    connection.say(spell);
    this.review.remember({ text: `“${say}” (voice)`, className: '' });
    this.render();
  }

  // What the mod says about the body: where the hands are and what they hold.
  followBody(body) {
    for (const name of body.inside) if (!this.body.inside.includes(name)) this.pulse(name);
    const wandMoved = body.stowed !== this.body.stowed;
    this.body = body;
    if (wandMoved) this.render();
  }

  // The hand that can take something feels a short pulse, as in the game.
  pulse(zone) {
    const wandSide = this.rightHanded ? 'right' : 'left', offSide = this.rightHanded ? 'left' : 'right';
    this.quest.pulse({ wand: wandSide, book: offSide }[zone] ?? 'left');
  }

  // The player's choices ---------------------------------------------------------

  // Buttons of the worn headset.
  press(name) {
    if (this.menu.open) { if (name === 'upper') this.closeMenu(); return; }
    if (name === 'lower') this.confirm();
    else if (name === 'upper') this.openMenu(this.review.question ? 'which' : 'main');
    else if (this.ride && !this.goal?.mount) this.stepRide(name === 'right' ? 1 : -1);
    else if (this.goal) this.step(name === 'right' ? 1 : -1);
  }

  step(by) {
    const { tasks } = this, at = tasks.findIndex(({ key }) => key === this.goal.key);
    this.select(tasks[(at + by + tasks.length) % tasks.length].key);
  }

  // What gives the speed now: a riding step has its own style, else the player's.
  get ridingStyle() { return this.goal?.style ?? this.riding; }

  // Changes what gives the speed, without getting off.
  setRiding(style) {
    this.riding = style;
    localStorage.setItem(RIDING_STYLE, style);
    if (this.ride && this.goal?.mount === this.ride.mount) this.coachGoal();
    else if (this.ride) { this.coach.start(this.ride.mount, style); this.showGuide(); }
    this.render();
  }

  nextRiding() {
    const styles = Object.keys(RIDING_STYLES);
    this.setRiding(styles[(styles.indexOf(this.riding) + 1) % styles.length]);
  }

  stepRide(by) { this.coach.step(by); this.showGuide(); this.render(); }

  openMenu(page = 'main') { this.menu.page = page; this.drawMenu(); this.render(); }
  closeMenu() { this.menu.close(); this.render(); }

  drawMenu() {
    this.menu.show({
      page: this.menu.page, activity: this.activity, selected: this.goal?.key, guide: this.guide, voice: this.voice.on, riding: RIDING_STYLES[this.riding], needed: this.streak?.needed, approvable: this.approvable,
      items: (this.menu.page === 'which' ? this.items : this.tasks).map(({ id, key = id, title }) => ({ id: key, title })),
    }, this.seenHead);
  }

  choose(choice) {
    const at = choice.indexOf(':'), kind = at < 0 ? choice : choice.slice(0, at), value = choice.slice(at + 1);
    const actions = {
      select: () => { if (!this.practising) this.setActivity('streak'); this.select(value); this.closeMenu(); },
      meant: () => { this.review.answer(value); this.closeMenu(); },
      activity: () => { this.setActivity(value); if (this.practising) this.drawMenu(); else this.closeMenu(); },
      needed: () => { this.setNeeded(Number(value)); this.drawMenu(); },
      restart: () => { this.restartStreak(); this.closeMenu(); },
      approve: () => { this.approve(); this.closeMenu(); },
      guide: () => { this.guide = !this.guide; this.showGuide(); this.drawMenu(); },
      voice: () => { this.voice.toggle(); this.closeMenu(); },
      riding: () => { this.nextRiding(); this.drawMenu(); },
      centre: () => { this.quest.centre(); this.closeMenu(); },
      cancel: () => { this.review.question = undefined; this.closeMenu(); },
      leave: () => { this.menu.close(); this.quest.stop(); },
    };
    actions[kind]();
  }

  // Actions that are only a button have no path.
  showGuide() { this.onGuide(this.guide ? (this.ride ? this.coach.move : this.goal)?.id : undefined); }

  setActivity(activity) {
    if (activity === this.activity) return;
    this.activity = activity;
    this.review.reset();
    if (this.practising) this.stayInTasks(); else this.aim();
  }

  recoverFromXR(error) {
    this.xrProblem = `VR stopped: ${error.message} Re-enter VR to continue.`;
    this.menu.close();
    this.isolation.store();
    this.rideLog.store();
    this.review.attempts.clear();
    this.waitingForRelease = true;
    this.render();
  }

  async startQuest() {
    if (this.xrProblem) this.restart();
    this.xrProblem = '';
    this.problem = '';
    try { await this.quest.start(this.rightHanded, this.gesture.head); } catch (error) { this.problem = error.message; }
    this.render();
  }

  // What the player sees and reads -------------------------------------------------

  show(text, tone = '') {
    clearTimeout(this.hiding);
    this.result.textContent = text;
    this.result.className = tone;
    this.room.say(text, tone);
    if (text) this.hiding = setTimeout(() => this.show(''), RESULT_SECONDS * 1000);
  }

  render() {
    if (!this.active) return;
    this.renderPage();
    this.renderHeadset();
  }

  // What stops every movement from working right now.
  get warning() { return this.xrProblem || this.problem || (this.ride || this.goal?.mount ? '' : wandWarning(this.body.stowed, this.goal)); }

  get briefing() {
    const step = this.goal?.mount ? this.goal : undefined;
    if (this.ride && !step) return { assignment: rideAssignment(forHands(rideWords(this.coach.move.id), this.rightHanded), this.coach.progress) };
    const summary = this.practising ? { ...streakSummary(this.streak, this.tasks, outcome => this.review.nameOf(outcome)), approvable: this.approvable } : undefined;
    return { summary, assignment: summary?.finished ? summary.finished : this.taskAssignment(step) };
  }

  taskAssignment(step) {
    if (!step || this.ride?.mount === step.mount) return assignment(this.goal, this.reasons);
    const { say } = RIDE_WORDS.find(({ spell }) => spell === MOUNT_CALLS[step.mount]);
    return mountAssignment(step, say);
  }

  renderPage() {
    const { quest, voice, review } = this, { question } = review, { summary, assignment: shown } = this.briefing;
    renderPagePanel(this.panel, {
      ridingStyles: RIDING_STYLES, riding: this.riding, activities: ACTIVITIES, activity: this.activity, assignment: shown, streak: summary, detail: this.ride ? [] : review.detail,
      question: question && { text: review.asking, expected: question.asked, others: this.items.filter(({ id }) => id !== question.asked) },
      problem: this.warning, history: review.history,
      quest: { worn: quest.worn, facing: quest.facing, running: quest.running, ready: quest.ready && quest.tracked, status: questStatus(quest) },
      voice: { on: voice.on, status: voice.status, failed: voice.failed },
    }, {
      setActivity: name => this.setActivity(name),
      setRiding: style => this.setRiding(style),
      answer: id => review.answer(id),
      setNeeded: value => this.setNeeded(value),
      reportNothing: () => this.reportNothing(),
      restartStreak: () => this.restartStreak(),
      approve: () => this.approve(),
      setQuestOption: (name, value) => { quest[name] = value; this.render(); },
      toggleQuest: () => quest.running ? quest.stop() : this.startQuest(),
      toggleVoice: () => voice.toggle(),
    });
  }

  renderHeadset() {
    if (!this.immersed) { this.view.board.mesh.visible = false; return; }
    const { summary, assignment: shown } = this.briefing;
    this.view.show(headsetBoard({
      activity: this.activity, assignment: shown, streak: summary, review: this.ride ? { detail: [] } : this.review, voice: this.voice.on, riding: Boolean(this.ride),
      warning: this.warning || (this.voice.failed && this.voice.status) || (this.quest.tracked === false && 'The headset does not see both controllers.'),
    }));
  }
}
