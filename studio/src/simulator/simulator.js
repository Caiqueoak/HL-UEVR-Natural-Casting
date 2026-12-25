// A training room for the gestures, without the game: live hand poses go to the
// mod's own recognizer and the spell it casts acts on the room.
import { directionToScene, toScene, WAND_LENGTH } from '../scene/space.js';
import { Attempts } from './attempts.js';
import { Body, TASKS } from './input/body.js';
import { Coach } from './room/coach.js';
import * as connection from './connection.js';
import { Duel } from './duel/duel.js';
import EQUIPPED from './duel/equipped.json' with { type: 'json' };
import { Gear } from './room/gear.js';
import { HeadsetView } from './screens/headset.js';
import { Menu } from './screens/menu.js';
import { MouseInput } from './input/mouse.js';
import { renderPagePanel } from './screens/page-panel.js';
import { pathInWords } from './path-words.js';
import { seenFromHead } from './input/poses.js';
import { QuestInput } from './input/quest.js';
import { Room } from './room/room.js';
import { spellTitle, words } from './texts.js';

const MISSES = {
  'no match': 'O movimento não lembra nenhum feitiço.', ambiguous: 'Ficou entre dois feitiços.', short: 'Movimento curto demais.',
  'tracking jump': 'O rastreamento da mão saltou.', 'trigger released before completion': 'O gatilho foi solto cedo demais.',
  'context reset': 'Movimento interrompido.', 'no answer': 'O mod não viu um feitiço nesse movimento.',
};
const NOTHING = 'Nada saiu';
const SET_KEYS = /^key:[5-8]$/;
const HISTORY = 8, RESULT_SECONDS = 4;
const MODES = { natural: 'Natural', slots: 'All-in-One' };
const ACTIVITIES = { target: 'Treinar um feitiço', game: 'Duelo', free: 'Livre', body: 'Varinha e poções' };
const DUEL = { title: 'Duelo', how: 'SÓ OS FEITIÇOS EQUIPADOS SAEM', text: 'Protego quando o anel vermelho aparecer. Toque o gatilho livre: itens. Grip no quadril livre: feitiços.' };
const DUEL_SETS = 'Gatilho livre + analógico esquerdo: troca o conjunto.';
const DONE = { stow: 'Varinha guardada', draw: 'Varinha na mão', heal: 'Poção na mão', drink: 'Você bebeu a poção', item: 'Item na mão', book: 'Livro de feitiços' };
const HEADSET_HELP = 'B: menu   ·   Analógico para os lados: outro feitiço';

const pulled = trigger => trigger > 0.6;

export class Simulator {
  // `onPose` draws a frame seen from the mannequin's head, `onSelect` and `onMode`
  // change the target, `onGuide` shows the path around the hands.
  constructor({ scene, surface, panel, result, onPose, onSelect, onMode, onGuide, cloak }) {
    Object.assign(this, {
      panel, result, onPose, onSelect, onMode, onGuide,
      active: false, source: 'mouse', activity: 'target', guide: true, coachShown: true, yaw: 0, history: [], problem: '', detail: [], tries: 0, hits: 0, task: 0,
    });
    this.mouse = new MouseInput(surface, () => this.render());
    this.view = new HeadsetView(scene);
    this.room = new Room(scene, cloak);
    this.coach = new Coach(scene);
    this.gear = new Gear(scene);
    this.menu = new Menu(scene);
    this.duel = new Duel(scene, this.room, { say: (text, tone) => this.show(text, tone), shake: () => { this.quest.pulse('left', 0.9, 160); this.quest.pulse('right', 0.9, 160); } });
    this.body = new Body();
    this.attempts = new Attempts(connection.save, attempt => this.review(attempt));
    this.quest = new QuestInput(this.view, {
      onFrame: (frame, dt) => this.advance(frame, dt), onChange: () => this.render(), onButton: name => this.press(name),
    });
    surface.addEventListener('click', () => { if (this.active && this.source === 'mouse' && !this.mouse.engaged) this.mouse.engage(); });
    addEventListener('keydown', event => { if (this.active && this.mouse.engaged && event.code === 'KeyY') this.answer(this.question?.asked); });
    connection.onEvent(event => this.receive(event));
  }

  // Starts over with the given target; called again whenever it changes.
  begin(gesture, gestures, rightHanded) {
    if (!this.active) { this.room.enter(); this.body.reset(); }
    Object.assign(this, { active: true, gesture, gestures: gestures.map(entry => ({ ...entry, ...words(entry), original: entry })), rightHanded });
    this.quest.rightHanded = rightHanded;
    this.coach.load(gesture, rightHanded);
    this.mouse.startFrom(gesture.clips[rightHanded ? 'right' : 'left'].frames[0], gesture.head, rightHanded, gesture.mode);
    this.restart();
    this.render();
  }

  restart() {
    this.context = { target: this.gesture.conditions, game: this.duel.context }[this.activity] ?? {};
    this.attempts.clear();
    this.room.setTarget(this.activity === 'target' ? this.gesture.expected : 'spell:Spell_PewPew');
    this.onGuide(this.guide && this.activity === 'target');
    connection.begin({ mode: this.gesture.mode, context: this.context, rightHanded: this.rightHanded });
  }

  end() {
    this.active = false;
    this.mouse.release();
    this.quest.stop();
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
  get immersed() { return this.quest.running && this.quest.worn; }

  // The gesture the adapter's output belongs to.
  gestureOf(output) { return this.own.find(({ expected }) => expected === output); }
  titleOf(id) { return this.gestures.find(gesture => gesture.id === id)?.title ?? id; }

  // Called for every rendered frame; the headset delivers its own frames.
  tick(dt) { if (this.active && this.source === 'mouse' && dt > 0) this.advance(this.mouse.frame(dt), dt); }

  // One frame of the player's hands: the menu or the recognizer gets it, then the room is drawn.
  advance(frame, dt) {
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
      wand: seen.wand, off: seen.off, stowed: this.body.stowed,
      inputs: { ...inputs, wandTrigger: pulled(inputs.wandTrigger), offTrigger: pulled(inputs.offTrigger) },
    });
  }

  // The scene is drawn around the place where the player's head was centred.
  asSeenFromTheHead({ wand, off, head, anchor = head }) {
    const seen = controller => seenFromHead(controller, anchor, this.gesture.head);
    this.seenHead = seen({ ...head, right: [0, 1, 0] });
    return { wand: seen(wand), off: seen(off), place: location => seen({ location, direction: [1, 0, 0], right: [0, 1, 0] }).location };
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
    if (!sent.stowed) this.attempts.add(sent);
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
    this.coach.root.visible = this.coachShown && this.activity === 'target' && this.immersed;
    this.coach.update(dt);
    const along = directionToScene(seen.wand.direction);
    this.room.update(dt, toScene(seen.wand.location).addScaledVector(along, WAND_LENGTH), along);
  }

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
      this.attempts.finish({ miss: 'outside' });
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
    this.attempts.finish({ cast: `body:${event}` });
    this.task = (this.task + 1) % TASKS.length;
    this.show(DONE[event], 'hit');
  }

  // An event of the recognizer.
  receive({ cast, miss, error, ready, zones, inside, yaw }) {
    if (!this.active) return;
    if (ready) this.problem = '';
    if (zones) this.zones = zones;
    if (inside) this.enterZones(inside, yaw);
    if (error) { this.problem = error; this.render(); }
    if (this.activity === 'body') return;
    if (cast) this.useCast(cast);
    if (miss && miss !== 'return stroke') this.attempts.finish({ miss });
  }

  useCast(cast) {
    if (this.activity !== 'game') { this.room.play(cast); this.attempts.finish({ cast }); return; }
    // The duel speaks last: it knows whether the spell was ready.
    if (!SET_KEYS.test(cast)) this.attempts.finish({ cast });
    this.duel.cast(cast);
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

  // Stores a finished attempt, shows it and asks what the player meant.
  review(attempt) {
    const { result } = attempt;
    const selected = this.selectedId();
    const recognized = result.cast ? this.gestureOf(result.cast)?.id ?? result.cast : null;
    this.attempts.store(attempt, {
      mode: this.gesture.mode, rightHanded: this.rightHanded, source: this.source, activity: this.activity, context: this.context, selected, recognized,
    });
    if (this.activity === 'body') return;
    this.count(attempt.id, selected, recognized);
    this.explain(attempt, selected, recognized);
    // Without an answer the attempt stays unconfirmed; the meaning is never guessed.
    this.question = { id: attempt.id, asked: selected ?? recognized };
    this.render();
  }

  // What the player had chosen, which may not be what they tried.
  selectedId() {
    return { target: this.gesture.id, body: `body/${TASKS[this.task].event}`, free: null, game: null }[this.activity];
  }

  count(id, selected, recognized) {
    const hit = recognized !== null && recognized === selected;
    this.tries += 1;
    this.hits += hit;
    const entry = { id, text: recognized ? this.titleOf(recognized) : NOTHING, className: hit ? 'good' : recognized ? '' : 'quiet' };
    this.history = [entry, ...this.history].slice(0, HISTORY);
  }

  // Says what the hand did and, when it was not the chosen spell, what that spell needs.
  explain(attempt, selected, recognized) {
    const right = recognized !== null && (selected === null || recognized === selected);
    this.detail = [
      ...(recognized ? [] : [{ text: MISSES[attempt.result.miss] ?? attempt.result.miss, tone: 'bad' }]),
      { text: `Você fez: ${this.pathOf(attempt)}.` },
      ...(right || selected === null ? [] : [{ text: `${this.titleOf(selected)} pede: ${words(this.gesture).text}` }]),
    ];
    if (recognized) this.show(this.titleOf(recognized), right ? 'hit' : 'other');
    else this.show(NOTHING, 'nothing');
  }

  pathOf({ frames }) {
    const probe = this.activity === 'target' && this.gesture.probe === 'off' ? 'off' : 'wand';
    const side = (probe === 'wand') === this.rightHanded ? 1 : -1, hand = side === 1 ? 'right' : 'left';
    return pathInWords(frames.map(frame => {
      const [x, y, z] = seenFromHead(frame[hand], frames[0].head, [0, 0, 0]).location;
      return [x, y * side, z];
    }));
  }

  answer(meant) {
    if (!this.question || !meant) return;
    const { id, asked } = this.question;
    this.attempts.label(id, asked, meant);
    const entry = this.history.find(item => item.id === id);
    if (entry) entry.meant = this.titleOf(meant);
    this.question = undefined;
    this.render();
  }

  // Buttons of the worn headset.
  press(name) {
    if (this.menu.open) { if (name === 'upper') this.closeMenu(); return; }
    if (name === 'lower') this.answer(this.question?.asked);
    else if (name === 'upper') this.openMenu(this.question ? 'which' : 'main');
    else if (this.activity === 'target') this.step(name === 'right' ? 1 : -1);
  }

  step(by) {
    const at = this.own.findIndex(({ id }) => id === this.gesture.id);
    this.onSelect(this.own[(at + by + this.own.length) % this.own.length].id);
  }

  openMenu(page = 'main') { this.menu.page = page; this.drawMenu(); this.render(); }
  closeMenu() { this.menu.close(); this.slot = undefined; this.render(); }

  drawMenu() {
    this.menu.show({
      page: this.menu.page, activity: this.activity, mode: this.gesture.mode, selected: this.gesture.id, guide: this.guide, coach: this.coachShown,
      gestures: this.own.map(({ id, title }) => ({ id, title })),
      equipment: { sets: this.duel.game.sets, activeSet: this.duel.game.activeSet, slot: this.slot, spells: EQUIPPED.flat().map(id => ({ id, title: spellTitle(id) })) },
    }, this.seenHead);
  }

  choose(choice) {
    const at = choice.indexOf(':'), kind = at < 0 ? choice : choice.slice(0, at), value = choice.slice(at + 1);
    const actions = {
      select: () => { this.setActivity('target'); this.onSelect(value); this.closeMenu(); },
      meant: () => { this.answer(value); this.closeMenu(); },
      activity: () => { this.setActivity(value); if (value === 'target') this.drawMenu(); else this.closeMenu(); },
      mode: () => { if (value !== this.gesture.mode) Promise.resolve(this.onMode(value)).then(() => this.menu.open && this.drawMenu()); },
      page: () => { this.menu.page = value; this.drawMenu(); },
      slot: () => { this.slot = value.split(':').map(Number); this.drawMenu(); },
      set: () => { this.duel.game.activeSet = Number(value); this.changeEquipment(); },
      equip: () => { this.duel.game.equip(...this.slot, value || null); this.slot = undefined; this.changeEquipment(); },
      guide: () => { this.guide = !this.guide; this.onGuide(this.guide && this.activity === 'target'); this.drawMenu(); },
      coach: () => { this.coachShown = !this.coachShown; this.drawMenu(); },
      centre: () => { this.quest.centre(); this.closeMenu(); },
      cancel: () => { this.question = undefined; this.closeMenu(); },
      leave: () => { this.menu.close(); this.quest.stop(); },
    };
    actions[kind]();
  }

  // The mod must know the new spells before the next movement.
  changeEquipment() { this.restart(); this.drawMenu(); }

  setActivity(activity) {
    if (activity === this.activity) return;
    if (this.activity === 'game') this.duel.stop();
    if (activity === 'game') this.duel.start(this.gesture.head);
    Object.assign(this, { activity, question: undefined, detail: [], tries: 0, hits: 0, task: 0 });
    if (activity === 'body' || activity === 'game') this.body.reset();
    this.restart();
    this.render();
  }

  show(text, tone = '') {
    clearTimeout(this.hiding);
    this.result.textContent = text;
    this.result.className = tone;
    this.room.say(text, tone);
    if (text) this.hiding = setTimeout(() => this.show(''), RESULT_SECONDS * 1000);
  }

  async use(source) {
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

  // What to do now, for the page and for the board in the headset.
  get assignment() {
    if (this.activity === 'body') { const { title, how, text } = TASKS[this.task]; return { title, how, text }; }
    if (this.activity === 'free') return { title: 'Lance o que quiser', how: 'MODO LIVRE', text: 'Depois diga qual feitiço você queria.' };
    if (this.activity === 'game') return this.gesture.mode === 'slots' ? { ...DUEL, text: `${DUEL_SETS} ${DUEL.text}` } : DUEL;
    return words(this.gesture);
  }

  get asking() {
    if (!this.question) return undefined;
    const { asked } = this.question;
    return asked ? `Você queria ${this.titleOf(asked)}?` : 'Qual feitiço você queria?';
  }

  render() {
    if (!this.active) return;
    this.renderPage();
    this.renderHeadset();
  }

  renderPage() {
    const { question, quest } = this;
    renderPagePanel(this.panel, {
      activities: ACTIVITIES, activity: this.activity, assignment: this.assignment, detail: this.detail,
      question: question && { text: this.asking, expected: question.asked, others: this.own.filter(({ id }) => id !== question.asked) },
      source: this.source, mouseEngaged: this.mouse.engaged, problem: this.problem, history: this.history,
      quest: { worn: quest.worn, facing: quest.facing, running: quest.running, ready: quest.ready && quest.tracked, status: this.questStatus() },
    }, {
      setActivity: name => this.setActivity(name),
      answer: id => this.answer(id),
      useSource: name => this.use(name),
      setQuestOption: (name, value) => { quest[name] = value; this.render(); },
      toggleQuest: () => quest.running ? quest.stop() : this.startQuest(),
    });
  }

  // The same task and result on the board inside the headset.
  renderHeadset() {
    if (!this.immersed) { this.view.board.mesh.visible = false; return; }
    const { title, how, text } = this.assignment, { question } = this;
    const warning = this.problem || (this.quest.tracked === false && 'O headset não vê os dois controles.');
    const score = this.tries ? `  ·  ${this.hits} de ${this.tries}` : '';
    this.view.show({
      heading: `${MODES[this.gesture.mode]}  ·  ${ACTIVITIES[this.activity]}${this.activity === 'target' ? score : ''}`, title,
      lines: [{ text: how, tone: 'hit', size: 30 }, { text }, ...(warning ? [{ text: warning, tone: 'bad' }] : this.detail.map(line => ({ ...line, size: 34 })))],
      question: question && `${this.asking}  ${question.asked ? 'A: sim   ·   B: era outro' : 'B: escolher'}`,
      help: HEADSET_HELP,
    });
  }

  questStatus() {
    const { quest } = this;
    if (!quest.running) {
      return quest.worn ? 'Conecte o Virtual Desktop, abra esta página no Chrome e clique em Entrar no VR.'
        : 'Conecte o Virtual Desktop, cubra o sensor entre as lentes para o headset não dormir e deixe-o na altura do peito, vendo suas mãos.';
    }
    if (!quest.tracked) return 'O headset não vê os dois controles.';
    if (!quest.worn && quest.facing) {
      return quest.ready ? 'Pronto. Mãos na frente do peito e A ou X para centralizar. Para a altura exata, encoste o controle da varinha na testa e aperte B ou Y.'
        : 'Vire o headset para você, sem apontar para cima nem para baixo.';
    }
    if (!quest.ready) return 'Encoste o controle da varinha na testa, apontando para a frente, e aperte A, B, X ou Y.';
    return quest.worn ? `Pronto. ${HEADSET_HELP}` : 'Pronto. Se você se mexer, aperte A, B, X ou Y na testa de novo.';
  }
}
