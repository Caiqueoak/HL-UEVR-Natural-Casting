// The pretend game around the recognizer: an enemy, the display, the item wheel and
// what each spell, potion and plant does. The rules of recognition stay in the mod.
import * as THREE from 'three';
import { toScene } from '../../scene/space.js';
import { Board, onlyInHeadset } from '../screens/board.js';
import { FLIGHT, Game } from './game.js';
import { Hud, bar } from './hud.js';
import { TARGET } from '../room/room.js';
import { spellTitle } from '../texts.js';
import { Wheel } from './wheel.js';

const v = (x, y, z) => new THREE.Vector3(x, y, z);
const TAP = 0.3, HURT_SECONDS = 0.5;
const HAND = v(-0.36, 1.12, 0.45), HEAD_TOP = 2.02; // of the enemy
const REFUSED = { cooldown: name => `${spellTitle(name)} recarregando`, ancient: () => 'Magia Antiga não carregou', empty: () => 'Slot vazio' };
const NOTICES = { warning: ['Cuidado! Protego', 'other'], blocked: ['Bloqueado', 'hit'], hit: ['Você foi atingido', 'bad'], fallen: ['Você caiu. De novo!', 'bad'], back: ['Outro inimigo', 'other'] };

export class Duel {
  // `say(text, tone)` tells the player something and `shake()` moves both controllers.
  constructor(scene, room, { say, shake }) {
    Object.assign(this, { room, say, shake, game: new Game(), hurt: 0, held: {} });
    this.hud = new Hud(scene);
    this.wheel = new Wheel(scene);
    this.root = new THREE.Group();
    this.bar = new Board(600, 90, 0.8);
    this.bar.mesh.layers.set(0);
    this.bar.mesh.position.set(TARGET.x, HEAD_TOP + 0.15, TARGET.z);
    this.warning = new THREE.Mesh(new THREE.TorusGeometry(0.2, 0.022, 12, 40), new THREE.MeshBasicMaterial({ color: 0xff5a3c }));
    this.warning.position.set(TARGET.x, HEAD_TOP - 0.27, TARGET.z);
    this.bolt = new THREE.Mesh(new THREE.SphereGeometry(0.06, 20, 14), new THREE.MeshBasicMaterial({ color: 0xff3b2a }));
    // A red veil around the eyes; the page would only see a ball.
    this.veil = new THREE.Mesh(new THREE.SphereGeometry(0.4, 20, 14), new THREE.MeshBasicMaterial({ color: 0xc01010, transparent: true, side: THREE.BackSide, depthTest: false }));
    this.veil.renderOrder = 15;
    onlyInHeadset(this.veil);
    this.root.add(this.bar.mesh, this.warning, this.bolt, this.veil);
    this.root.visible = false;
    scene.add(this.root);
  }

  get choosingItem() { return this.wheel.open; }
  get context() { return this.game.context; }

  start(eyes) {
    this.game.restart();
    this.room.actor = 'enemy';
    this.room.absent = false;
    this.hud.place(eyes);
    this.root.visible = true;
  }

  stop() {
    this.room.actor = undefined;
    this.room.absent = false;
    this.root.visible = false;
    this.hud.hide();
    this.wheel.close();
  }

  // `left` and `right` are the hands as seen in the scene; `leftGrip` and `rightGrip` their grips.
  // Returns the item the left hand has just taken from the wheel, if any.
  update(dt, { eyes, left, right, leftGrip, rightGrip, trigger }, paused) {
    const taken = this.wheel.open ? this.pickItem([left, right], [leftGrip, rightGrip]) : undefined;
    this.held.grips = [leftGrip, rightGrip];
    if (this.tapped(trigger, dt)) this.toggleWheel(left, eyes);
    if (!paused && !this.wheel.open) this.notice(this.game.step(dt));
    this.draw(dt, eyes);
    return taken;
  }

  tapped(trigger, dt) {
    const before = this.held.trigger;
    this.held.trigger = trigger;
    if (trigger) { this.held.time = before ? this.held.time + dt : 0; return false; }
    return Boolean(before) && this.held.time <= TAP;
  }

  toggleWheel(hand, eyes) {
    if (this.wheel.open) this.wheel.close();
    else this.wheel.show(toScene(hand.location), toScene(eyes));
  }

  pickItem(hands, grips) {
    const near = this.wheel.point(hands.map(({ location }) => toScene(location)));
    if (!near || !grips[near.index] || this.held.grips?.[near.index]) return undefined;
    this.game.item = near.item;
    this.wheel.close();
    this.say(near.item.title, 'hit');
    return near.index === 0 ? near.item : undefined;
  }

  notice(event) {
    if (!event) return;
    if (event === 'back') this.showEnemy(true);
    if (event === 'hit' || event === 'fallen') { this.hurt = HURT_SECONDS; this.shake(); }
    this.say(...NOTICES[event]);
  }

  showEnemy(present) {
    this.room.absent = !present;
    // Running effects end first; the room then draws who is left.
    if (!this.room.busy) this.room.reset();
  }

  // A cast of the recognizer. Changing the set is not a spell and plays nothing.
  cast(output) {
    const { set, refused, spell, defeated } = this.game.cast(output);
    if (set !== undefined) { this.held.time = Infinity; this.say(`Conjunto ${set + 1}`, 'other'); return; }
    if (refused) { this.say(REFUSED[refused](spell), 'nothing'); return; }
    this.room.play(`spell:Spell_${spell}`);
    this.finishEnemy(defeated, spellTitle(spell));
  }

  finishEnemy(defeated, text) {
    if (defeated) this.showEnemy(false);
    this.say(defeated ? `${text}: inimigo derrotado` : text, 'hit');
  }

  drinkPotion() {
    if (this.game.drinkPotion()) this.say('Vida recuperada', 'hit');
    else this.say('Acabaram as poções', 'bad');
  }

  drinkItem() { this.useItem(); }

  // Letting go of a plant throws it; a potion goes back.
  letGo() { if (!this.game.item.drink) this.useItem(); }

  useItem() {
    const { used, defeated } = this.game.useItem(), { drink, done, title } = this.game.item;
    if (!used) { this.say(`Acabou: ${title}`, 'bad'); return; }
    if (!drink) this.room.play('item:Plant');
    this.finishEnemy(defeated, done);
  }

  draw(dt, eyes) {
    const { game } = this, { phase, left } = game.attack, present = game.away === 0;
    this.hud.show(game);
    this.bar.mesh.visible = present;
    this.bar.show(game.enemy, context => { this.bar.write('BRUXO DAS TREVAS', 0, 4, 30, '#f2f5fa', { weight: 650, align: 'center' }); bar(context, 40, 52, 520, 26, game.enemy / 100, '#e0523f'); });
    this.warning.visible = present && phase === 'warn';
    this.warning.scale.setScalar(1 + 0.15 * Math.sin(left * 18));
    this.bolt.visible = present && phase === 'fly';
    this.bolt.position.copy(TARGET).add(HAND).lerp(toScene(eyes).add(v(0, -0.25, 0)), 1 - left / FLIGHT);
    this.hurt = Math.max(0, this.hurt - dt);
    this.veil.visible = this.hurt > 0;
    this.veil.position.copy(toScene(eyes));
    this.veil.material.opacity = 0.55 * this.hurt / HURT_SECONDS;
  }
}
