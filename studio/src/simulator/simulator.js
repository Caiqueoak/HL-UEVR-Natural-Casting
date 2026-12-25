// A training room for the gestures, without the game: live hand poses go to the
// mod's own recognizer and the spell it casts acts on the room.
import { directionToScene, toScene, WAND_LENGTH } from '../scene/space.js';
import * as connection from './connection.js';
import { Duel } from './duel/duel.js';
import EQUIPPED from './duel/equipped.json' with { type: 'json' };
import { Body, TASKS } from './input/body.js';
import { Microphone } from './input/microphone.js';
import { MouseInput } from './input/mouse.js';
import { seenFromHead } from './input/poses.js';
import { QuestInput } from './input/quest.js';
import { Review } from './review.js';
import { Coach } from './room/coach.js';
import { spellOf } from './room/effects.js';
import { Gear } from './room/gear.js';
import { Room } from './room/room.js';
import { ACTIVITIES, assignment, DONE, headsetBoard, questStatus, streakSummary } from './screens/briefing.js';
import { HeadsetView } from './screens/headset.js';
import { Menu } from './screens/menu.js';
import { renderPagePanel } from './screens/page-panel.js';
import { REPORTED, Streak } from './streak.js';
import { spellTitle, words } from './texts.js';

const SET_KEYS = /^key:[5-8]$/;
const RESULT_SECONDS = 4;
const NEXT_SECONDS = 1.5; // the last effect of a finished streak plays before the next spell
const REPORTED_SECONDS = 4; // of movement kept when the player says that nothing came out
const HURT = { strength: 0.9, milliseconds: 160 };

const pulled = trigger => trigger > 0.6;

export class Simulator {
  // `onPose` draws a frame seen from the mannequin's head, `onSelect` and `onMode`
  // change the target, `onGuide` shows the path around the hands.
  constructor({ scene, surface, panel, result, onPose, onSelect, onMode, onGuide, cloak }) {
    Object.assign(this, {
      panel, result, onPose, onSelect, onMode, onGuide,
      active: false, source: 'mouse', activity: 'target', guide: true, coachShown: true, yaw: 0, problem: '', task: 0, waiting: 0,
    });
    this.view = new HeadsetView(scene);
    this.room = new Room(scene, cloak);
    this.coach = new Coach(scene);
    this.gear = new Gear(scene);
    this.menu = new Menu(scene);
    this.duel = new Duel(scene, this.room, { say: (text, tone) => this.show(text, tone), shake: () => this.shake() });
    this.body = new Body();
    this.streak = new Streak();
    this.review = new Review({
      save: connection.save, situation: () => this.situation(), judge: (attempt, recognized) => this.judge(attempt, recognized), show: (text, tone) => this.show(text, tone), onChange: () => this.render(),
    });
    this.connectInputs(surface);
    connection.onEvent(event => this.receive(event));
  }

  connectInputs(surface) {
    this.mouse = new MouseInput(surface, () => this.render());
    this.quest = new QuestInput(this.view, {
      onFrame: (frame, dt) => this.advance(frame, dt), onChange: () => this.render(), onButton: name => this.press(name),
    });
    this.voice = new Microphone({ onSpell: name => this.useVoice(name), onChange: () => this.render() });
    surface.addEventListener('click', () => { if (this.active && this.source === 'mouse' && !this.mouse.engaged) this.mouse.engage(); });
    addEventListener('keydown', event => { if (this.active && this.mouse.engaged && event.code === 'KeyY') this.confirm(); });
  }

  // Starts over with the given target; called again whenever it changes.
  begin(gesture, gestures, rightHanded) {
    if (!this.active) { this.room.enter(); this.body.reset(); }
    Object.assign(this, { active: true, gesture, gestures: gestures.map(entry => ({ ...entry, ...words(entry), original: entry })), rightHanded });
    this.quest.rightHanded = rightHanded;
    this.streak.aim(gesture.id);
    this.waiting = 0;
    this.coach.load(gesture, rightHanded);
    this.mouse.startFrom(gesture.clips[rightHanded ? 'right' : 'left'].frames[0], gesture.head, rightHanded, gesture.mode);
    this.restart();
    this.render();
  }

  restart() {
    this.context = { target: this.gesture.conditions, streak: this.gesture.conditions, game: this.duel.context }[this.activity] ?? {};
    this.review.attempts.clear();
    this.room.setTarget(this.practising ? this.gesture.expected : 'spell:Spell_PewPew');
    this.showGuide();
    connection.begin({ mode: this.gesture.mode, context: this.context, rightHanded: this.rightHanded });
  }

  end() {
    this.active = false;
    this.mouse.release();
    this.quest.stop();
    this.voice.stop();
    this.menu.close();
    if (this.activity === 'game') this.setActivity('target');
    this.duel.stop();
    this.room.leave();
    this.gear.root.visible = this.coach.root.visible = this.view.board.mesh.visible = false;
    this.onGuide(true);
    connection.end();
    this.show('');
  }

  get own() { return this.gestures.filter(({ mode }) => mode === this.gesture.mode); }
  // Doing one given spell, alone or as part of the streak.
  get practising() { return ['target', 'streak'].includes(this.activity); }
  get immersed() { return this.quest.running && this.quest.worn; }

  // What a movement was made for, as the recordings keep it.
  situation() {
    const { gesture, gestures, rightHanded, source, activity, context } = this;
    // What the player had chosen, which may not be what they tried.
    const selected = { target: gesture.id, streak: gesture.id, body: `body/${TASKS[this.task].event}` }[activity] ?? null;
    return { gesture, gestures, mode: gesture.mode, rightHanded, source, activity, context, selected };
  }

  // Frames --------------------------------------------------------------------

  // Called for every rendered frame; the headset delivers its own frames.
  tick(dt) { if (this.active && this.source === 'mouse' && dt > 0) this.advance(this.mouse.frame(dt), dt); }

  // One frame of the player's hands: the menu or the recognizer gets it, then the room is drawn.
  advance(frame, dt) {
    this.waitForNextSpell(dt);
    const seen = this.asSeenFromTheHead(frame);
    const choosing = this.menu.open;
    if (choosing) this.pointAtMenu(seen.wand, frame.inputs);
    const inputs = this.inputsForCasting(frame.inputs, choosing);
    const silent = choosing || this.duel.choosingItem;
    const sent = this.sendToRecognizer(frame, inputs, dt, silent);
    if (!silent) this.followAttempt(frame, sent);
    if (this.activity === 'game') this.updateDuel(seen, inputs, dt, choosing);
    this.updateRoom(frame, seen, dt);
    this.onPose({
      wand: seen.wand, off: seen.off, stowed: this.body.stowed, stance: { head: seen.head, facing: seen.facing, solid: this.immersed },
      inputs: { ...inputs, wandTrigger: pulled(inputs.wandTrigger), offTrigger: pulled(inputs.offTrigger) },
    });
  }

  // The scene is drawn around the place where the player's head was centred.
  asSeenFromTheHead({ wand, off, head, anchor = head }) {
    const seen = controller => seenFromHead(controller, anchor, this.gesture.head);
    const along = direction => seen({ location: head.location, direction, right: [0, 1, 0] });
    this.seenHead = along(head.direction);
    return {
      wand: seen(wand), off: seen(off), head: this.seenHead, facing: along([Math.cos(this.yaw), Math.sin(this.yaw), 0]).direction,
      place: location => seen({ location, direction: [1, 0, 0], right: [0, 1, 0] }).location,
    };
  }

  pointAtMenu(wand, inputs) {
    const item = this.menu.point(wand);
    if (item && pulled(inputs.wandTrigger) && !this.triggerHeld) this.choose(item);
  }

  // The trigger that chose something in the menu must be released before it can cast.
  inputsForCasting(inputs, choosing) {
    this.triggerHeld = pulled(inputs.wandTrigger);
    if (choosing) this.waitingForRelease = true;
    else if (!this.triggerHeld) this.waitingForRelease = false;
    return this.waitingForRelease ? { ...inputs, wandTrigger: 0 } : inputs;
  }

  sendToRecognizer({ wand, off, head, tracked }, { leftStick, ...inputs }, dt, silent) {
    const [right, left] = this.rightHanded ? [wand, off] : [off, wand];
    const sent = { dt, right, left, head, tracked, inputs: this.activity === 'game' ? { ...inputs, leftStick } : inputs, stowed: this.body.stowed || silent };
    connection.sendFrame(sent);
    return sent;
  }

  followAttempt(frame, sent) {
    if (!sent.stowed) this.review.attempts.add(sent);
    this.useBody(this.body.step(frame, this.rightHanded), frame.inputs);
  }

  updateDuel({ wand, off }, inputs, dt, paused) {
    const { rightHanded } = this, { wandGrip, offGrip } = inputs;
    const wasChoosing = this.duel.choosingItem;
    const taken = this.duel.update(dt, {
      eyes: this.seenHead.location, left: rightHanded ? off : wand, right: rightHanded ? wand : off,
      leftGrip: rightHanded ? offGrip : wandGrip, rightGrip: rightHanded ? wandGrip : offGrip, trigger: !paused && pulled(inputs.offTrigger),
    }, paused);
    this.body.drinksItem = Boolean(this.duel.game.item.drink);
    if (taken) this.body.hold('item');
    else if (wasChoosing) this.body.ignoreHeldGrips();
  }

  updateRoom({ wand, off, head }, seen, dt) {
    this.gear.update({
      zones: this.zones, yaw: this.yaw, head, inside: this.body.zones, holding: this.body.holding, left: this.rightHanded ? off : wand,
      rightHanded: this.rightHanded, stowed: this.body.stowed, seen: seen.place,
      itemColor: this.activity === 'game' ? this.duel.game.item.color : undefined,
    });
    this.coach.root.visible = this.coachShown && this.practising && this.immersed;
    this.coach.update(dt);
    const along = directionToScene(seen.wand.direction);
    this.room.update(dt, toScene(seen.wand.location).addScaledVector(along, WAND_LENGTH), along);
  }

  // The body: wand, book, potions and items ------------------------------------

  useBody(events, inputs) {
    if (this.activity === 'game') { for (const event of events) this.useInDuel(event); return; }
    const task = this.activity === 'body' && TASKS[this.task];
    const missed = task && this.gripStarted(inputs) && !events.length;
    for (const event of events.filter(name => name !== 'drop')) {
      if (task?.event === event) this.completeTask(event);
      else this.show(DONE[event], 'other');
      if (event === 'book' && this.immersed) this.openMenu();
    }
    if (missed) {
      this.review.attempts.finish({ miss: 'outside' });
      this.show('Nada aqui', 'nothing');
    }
    if (events.length || missed) this.render();
  }

  useInDuel(event) {
    const actions = { drink: () => this.duel.drinkPotion(), sip: () => this.duel.drinkItem(), drop: () => this.body.dropped === 'item' && this.duel.letGo() };
    if (actions[event]) actions[event]();
    else this.show(DONE[event], 'other');
    if (event === 'book' && this.immersed) this.openMenu('equip');
  }

  gripStarted({ wandGrip, offGrip }) {
    const before = this.gripped;
    this.gripped = wandGrip || offGrip;
    return this.gripped && !before;
  }

  completeTask(event) {
    this.review.attempts.finish({ cast: `body:${event}` });
    this.task = (this.task + 1) % TASKS.length;
    this.show(DONE[event], 'hit');
  }

  // The streak -----------------------------------------------------------------

  // Counts an attempt and says what the player reads about it.
  judge(attempt, recognized) {
    const { streak } = this, verdict = this.waiting > 0 ? 'ignored' : streak.add(attempt, recognized);
    const [text, tone] = {
      hit: [`${streak.count} de ${streak.needed}`, 'hit'], done: [`${this.gesture.title}: completo`, 'hit'],
      miss: [`${recognized ? `Saiu ${this.review.titleOf(recognized)}` : 'Nada saiu'}. Recomece.`, 'bad'], ignored: [],
    }[verdict];
    if (verdict === 'done') this.waiting = NEXT_SECONDS;
    return { verdict, text, tone, streak: { run: streak.run, needed: streak.needed, count: streak.count, verdict } };
  }

  waitForNextSpell(dt) {
    if (this.waiting <= 0) return;
    this.waiting -= dt;
    if (this.waiting > 0) return;
    const next = this.streak.next(this.own.map(({ id }) => id));
    if (next) this.onSelect(next);
    else { this.show('Sequência completa', 'hit'); this.render(); }
  }

  // Some movements use no button, so only the player knows that one of them gave nothing.
  reportNothing() { if (this.waiting <= 0) this.review.attempts.finish({ miss: REPORTED }, REPORTED_SECONDS); }

  setNeeded(value) { this.streak.setNeeded(value); this.render(); }

  restartStreak() {
    this.streak.clear();
    this.review.reset();
    this.onSelect(this.own[0].id);
  }

  confirm() { if (this.activity === 'streak') this.reportNothing(); else this.review.confirm(); }

  // The recognizers ------------------------------------------------------------

  receive({ cast, miss, error, ready, zones, inside, yaw }) {
    if (!this.active) return;
    if (ready) this.problem = '';
    if (zones) this.zones = zones;
    if (inside) this.enterZones(inside, yaw);
    if (error) { this.problem = error; this.render(); }
    if (this.activity === 'body') return;
    if (cast) this.useCast(cast);
    if (miss && miss !== 'return stroke') this.review.attempts.finish({ miss });
  }

  useCast(cast) {
    if (this.activity !== 'game') { this.room.play(cast); this.review.attempts.finish({ cast }); return; }
    // The duel speaks last: it knows whether the spell was ready.
    if (!SET_KEYS.test(cast)) this.review.attempts.finish({ cast });
    this.duel.cast(cast);
  }

  // A spoken spell. It is not a movement, so it is neither recorded nor asked about.
  useVoice(name) {
    if (!this.active || this.menu.open) return;
    if (this.body.stowed) { this.show('Saque a varinha primeiro', 'nothing'); return; }
    const output = `spell:${name}`, title = spellTitle(spellOf(output));
    this.review.remember({ text: `${title} (voz)`, className: output === this.gesture.expected ? 'good' : '' });
    if (this.activity === 'game') this.duel.cast(output);
    else { this.room.play(output); this.show(title, 'hit'); }
    this.render();
  }

  enterZones(inside, yaw) {
    for (const name of inside) if (!this.body.zones.includes(name)) this.pulse(name);
    this.body.zones = inside;
    this.yaw = yaw;
  }

  // The hand that can take something feels a short pulse, as in the game.
  pulse(zone) {
    const wandSide = this.rightHanded ? 'right' : 'left', offSide = this.rightHanded ? 'left' : 'right';
    this.quest.pulse({ wand: wandSide, book: offSide }[zone] ?? 'left');
  }

  shake() { for (const side of ['left', 'right']) this.quest.pulse(side, HURT.strength, HURT.milliseconds); }

  // The player's choices ---------------------------------------------------------

  // Buttons of the worn headset.
  press(name) {
    if (this.menu.open) { if (name === 'upper') this.closeMenu(); return; }
    if (name === 'lower') this.confirm();
    else if (name === 'upper') this.openMenu(this.review.question ? 'which' : 'main');
    else if (this.practising) this.step(name === 'right' ? 1 : -1);
  }

  step(by) {
    const at = this.own.findIndex(({ id }) => id === this.gesture.id);
    this.onSelect(this.own[(at + by + this.own.length) % this.own.length].id);
  }

  openMenu(page = 'main') { this.menu.page = page; this.drawMenu(); this.render(); }
  closeMenu() { this.menu.close(); this.slot = undefined; this.render(); }

  drawMenu() {
    this.menu.show({
      page: this.menu.page, activity: this.activity, mode: this.gesture.mode, selected: this.gesture.id, guide: this.guide, coach: this.coachShown, voice: this.voice.on, needed: this.streak.needed,
      gestures: this.own.map(({ id, title }) => ({ id, title })),
      equipment: { sets: this.duel.game.sets, activeSet: this.duel.game.activeSet, slot: this.slot, spells: EQUIPPED.flat().map(id => ({ id, title: spellTitle(id) })) },
    }, this.seenHead);
  }

  choose(choice) {
    const at = choice.indexOf(':'), kind = at < 0 ? choice : choice.slice(0, at), value = choice.slice(at + 1);
    const actions = {
      select: () => { if (!this.practising) this.setActivity('target'); this.onSelect(value); this.closeMenu(); },
      meant: () => { this.review.answer(value); this.closeMenu(); },
      activity: () => { this.setActivity(value); if (this.practising) this.drawMenu(); else this.closeMenu(); },
      mode: () => { if (value !== this.gesture.mode) Promise.resolve(this.onMode(value)).then(() => this.menu.open && this.drawMenu()); },
      needed: () => { this.setNeeded(Number(value)); this.drawMenu(); },
      restart: () => { this.restartStreak(); this.closeMenu(); },
      page: () => { this.menu.page = value; this.drawMenu(); },
      slot: () => { this.slot = value.split(':').map(Number); this.drawMenu(); },
      set: () => { this.duel.game.activeSet = Number(value); this.changeEquipment(); },
      equip: () => { this.duel.game.equip(...this.slot, value || null); this.slot = undefined; this.changeEquipment(); },
      guide: () => { this.guide = !this.guide; this.showGuide(); this.drawMenu(); },
      coach: () => { this.coachShown = !this.coachShown; this.drawMenu(); },
      voice: () => { this.voice.toggle(); this.closeMenu(); },
      centre: () => { this.quest.centre(); this.closeMenu(); },
      cancel: () => { this.review.question = undefined; this.closeMenu(); },
      leave: () => { this.menu.close(); this.quest.stop(); },
    };
    actions[kind]();
  }

  showGuide() { this.onGuide(this.guide && this.practising); }

  // The mod must know the new spells before the next movement.
  changeEquipment() { this.restart(); this.drawMenu(); }

  setActivity(activity) {
    if (activity === this.activity) return;
    if (this.activity === 'game') this.duel.stop();
    if (activity === 'game') this.duel.start(this.gesture.head);
    Object.assign(this, { activity, task: 0, waiting: 0 });
    this.review.reset();
    if (activity === 'body' || activity === 'game') this.body.reset();
    this.restart();
    this.render();
  }

  use(source) {
    this.source = source;
    this.mouse.release();
    this.quest.stop();
    this.menu.close();
    this.problem = '';
    this.restart();
    this.render();
  }

  async startQuest() {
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

  get briefing() {
    const summary = this.activity === 'streak' ? streakSummary(this.streak, this.own, outcome => this.review.nameOf(outcome)) : undefined;
    return { summary, assignment: summary?.finished ? summary.finished : assignment(this.activity, this.gesture, this.task) };
  }

  renderPage() {
    const { quest, voice, review } = this, { question } = review, { summary, assignment: shown } = this.briefing;
    renderPagePanel(this.panel, {
      activities: ACTIVITIES, activity: this.activity, assignment: shown, streak: summary, detail: review.detail,
      question: question && { text: review.asking, expected: question.asked, others: this.own.filter(({ id }) => id !== question.asked) },
      source: this.source, mouseEngaged: this.mouse.engaged, problem: this.problem, history: review.history,
      quest: { worn: quest.worn, facing: quest.facing, running: quest.running, ready: quest.ready && quest.tracked, status: questStatus(quest) },
      voice: { on: voice.on, status: voice.status, failed: voice.failed },
    }, {
      setActivity: name => this.setActivity(name),
      answer: id => review.answer(id),
      setNeeded: value => this.setNeeded(value),
      reportNothing: () => this.reportNothing(),
      restartStreak: () => this.restartStreak(),
      useSource: name => this.use(name),
      setQuestOption: (name, value) => { quest[name] = value; this.render(); },
      toggleQuest: () => quest.running ? quest.stop() : this.startQuest(),
      toggleVoice: () => voice.toggle(),
    });
  }

  renderHeadset() {
    if (!this.immersed) { this.view.board.mesh.visible = false; return; }
    const { summary, assignment: shown } = this.briefing;
    this.view.show(headsetBoard({
      activity: this.activity, mode: this.gesture.mode, assignment: shown, streak: summary, review: this.review, voice: this.voice.on,
      warning: this.problem || (this.voice.failed && this.voice.status) || (this.quest.tracked === false && 'O headset não vê os dois controles.'),
    }));
  }
}
