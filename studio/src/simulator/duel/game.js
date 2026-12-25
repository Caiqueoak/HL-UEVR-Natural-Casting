// The state of the pretend duel: spell sets, cooldowns, health and items. The numbers
// are only close to the game's; they exist to give the player something to react to.
import START from './equipped.json' with { type: 'json' };
import { spellOf } from '../room/effects.js';

// `kind` gives the slot's colour; `damage` is out of the enemy's 100.
const spell = (kind, damage, cooldown) => ({ kind, damage, cooldown });
export const SPELLS = {
  Levioso: spell('control', 5, 8), Glacius: spell('control', 8, 12), ArrestoMomentum: spell('control', 5, 12), TransformationOverland: spell('control', 15, 15),
  Accio: spell('force', 5, 8), Depulso: spell('force', 10, 8), Descendo: spell('force', 18, 10), Flipendo: spell('force', 10, 8),
  Incendio: spell('damage', 22, 10), Diffindo: spell('damage', 28, 12), Expelliarmus: spell('damage', 18, 10), Confringo: spell('damage', 25, 12), Expulso: spell('damage', 35, 15),
  Wingardium: spell('utility', 0, 3), Reparo: spell('utility', 0, 3), Disillusionment: spell('utility', 0, 3),
  Petrificus: spell('control', 60, 5), Crucio: spell('curse', 25, 15), Imperius: spell('curse', 10, 15), Avadakedavra: spell('curse', 100, 20),
  PewPew: spell('basic', 6, 0), Oppugno: spell('basic', 20, 0), Tormentum: spell('ancient', 60, 0),
};
export const ITEMS = [
  { id: 'maxima', title: 'Poção Maxima', color: 0xe0483c, drink: true, done: 'Mais dano' },
  { id: 'edurus', title: 'Poção Edurus', color: 0x9a8f80, drink: true, done: 'Mais defesa' },
  { id: 'focus', title: 'Poção Focus', color: 0x4aa8ff, drink: true, done: 'Feitiços recarregados' },
  { id: 'mandrake', title: 'Mandrágora', color: 0xa57a4a, done: 'Inimigo atordoado' },
  { id: 'cabbage', title: 'Couve mordedora', color: 0x6ec25a, done: 'A couve mordeu' },
  { id: 'tentacula', title: 'Tentácula venenosa', color: 0x8f4fc4, done: 'A tentácula atacou' },
];
const FULL = 100, POTIONS = 5, EACH_ITEM = 3, POTION_HEALS = 40;
const ENEMY_HITS = 15, BLOCK_SECONDS = 2.5, BOOST_SECONDS = 20;
const PAUSE = { first: 6, next: 5, hit: 4, stunned: 9, returns: 4 }; // seconds before the enemy's next attack
export const WARNING = 1.4, FLIGHT = 0.6;
const FIRST_SET_KEY = 5; // the bridge's keys: 1 to 4 for slots, 5 to 8 for sets

export class Game {
  constructor() {
    this.sets = START.map(set => [...set]);
    this.activeSet = 0;
    this.restart();
  }

  // A new duel. The equipped spells stay.
  restart() {
    Object.assign(this, {
      health: FULL, enemy: FULL, ancient: 0.5, potions: POTIONS, item: ITEMS[0], counts: Object.fromEntries(ITEMS.map(({ id }) => [id, EACH_ITEM])),
      cooldowns: {}, shield: 0, boosts: {}, away: 0, attack: { phase: 'wait', left: PAUSE.first },
    });
  }

  // What the mod reads from the game: every equipped spell counts and the active set is preferred.
  get context() {
    const named = names => Object.fromEntries(names.filter(Boolean).map(name => [`Spell_${name}`, true]));
    return { spells: named(this.sets.flat()), activeSpells: named(this.sets[this.activeSet]) };
  }

  // Puts a spell, or nothing, in a slot. A spell equipped elsewhere changes places with it.
  equip(set, slot, name) {
    const from = name ? this.sets.findIndex(names => names.includes(name)) : -1;
    if (from >= 0) this.sets[from][this.sets[from].indexOf(name)] = this.sets[set][slot];
    this.sets[set][slot] = name;
  }

  // What the recognizer's output does. Returns { set }, { refused, spell } or { spell, defeated }.
  cast(output) {
    const key = Number(output.match(/^key:(\d)$/)?.[1]);
    if (key >= FIRST_SET_KEY) { this.activeSet = key - FIRST_SET_KEY; return { set: this.activeSet }; }
    const name = key ? this.sets[this.activeSet][key - 1] : spellOf(output);
    const refused = this.refusal(name);
    return refused ? { refused, spell: name } : { spell: name, defeated: this.apply(name) };
  }

  refusal(name) {
    if (!name) return 'empty';
    if (this.cooldowns[name] > 0) return 'cooldown';
    if (name === 'Tormentum' && this.ancient < 1) return 'ancient';
    return undefined;
  }

  // Returns whether the spell defeated the enemy.
  apply(name) {
    if (name === 'Protego') this.shield = BLOCK_SECONDS;
    if (name === 'Tormentum') this.ancient = 0;
    const known = SPELLS[name];
    if (!known) return false;
    if (known.cooldown) this.cooldowns[name] = known.cooldown;
    if (known.damage && known.kind !== 'ancient') this.charge(0.08);
    if (known.damage && known.kind !== 'basic') this.interrupt(PAUSE.hit);
    return this.hurtEnemy(known.damage);
  }

  charge(share) { this.ancient = Math.min(1, this.ancient + share); }
  interrupt(seconds) { this.attack = { phase: 'wait', left: seconds }; }

  hurtEnemy(damage) {
    if (this.away > 0 || !damage) return false;
    this.enemy = Math.max(0, this.enemy - damage * (this.boosts.maxima > 0 ? 1.5 : 1));
    if (this.enemy > 0) return false;
    this.away = PAUSE.returns;
    return true;
  }

  // Returns whether there was a potion to drink.
  drinkPotion() {
    if (!this.potions) return false;
    this.potions -= 1;
    this.health = Math.min(FULL, this.health + POTION_HEALS);
    return true;
  }

  // Uses the chosen item. Returns { used, defeated }.
  useItem() {
    const { id } = this.item;
    if (!this.counts[id]) return { used: false };
    this.counts[id] -= 1;
    if (id === 'focus') this.cooldowns = {};
    if (id === 'maxima' || id === 'edurus') this.boosts[id] = BOOST_SECONDS;
    if (id === 'mandrake') this.interrupt(PAUSE.stunned);
    return { used: true, defeated: this.hurtEnemy({ cabbage: 20, tentacula: 35 }[id] ?? 0) };
  }

  // Lets time pass. Returns what the player should notice: warning, blocked, hit, fallen or back.
  step(dt) {
    this.shield = Math.max(0, this.shield - dt);
    for (const timers of [this.cooldowns, this.boosts]) for (const name of Object.keys(timers)) timers[name] = Math.max(0, timers[name] - dt);
    return this.away > 0 ? this.waitForEnemy(dt) : this.advanceAttack(dt);
  }

  waitForEnemy(dt) {
    this.away = Math.max(0, this.away - dt);
    if (this.away > 0) return undefined;
    this.enemy = FULL;
    this.interrupt(PAUSE.first);
    return 'back';
  }

  advanceAttack(dt) {
    this.attack.left -= dt;
    if (this.attack.left > 0) return undefined;
    if (this.attack.phase === 'wait') { this.attack = { phase: 'warn', left: WARNING }; return 'warning'; }
    if (this.attack.phase === 'warn') { this.attack = { phase: 'fly', left: FLIGHT }; return undefined; }
    this.interrupt(PAUSE.next);
    return this.takeHit();
  }

  takeHit() {
    if (this.shield > 0) { this.charge(0.15); return 'blocked'; }
    this.health -= ENEMY_HITS * (this.boosts.edurus > 0 ? 0.5 : 1);
    if (this.health > 0) return 'hit';
    this.health = FULL;
    return 'fallen';
  }
}
