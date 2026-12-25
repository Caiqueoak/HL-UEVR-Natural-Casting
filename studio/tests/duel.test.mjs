import assert from 'node:assert/strict';
import { test } from 'node:test';

import source from '../controls.json' with { type: 'json' };
import { FLIGHT, Game, ITEMS, SPELLS, WARNING } from '../src/simulator/duel/game.js';
import START from '../src/simulator/duel/equipped.json' with { type: 'json' };
import { EFFECTS } from '../src/simulator/room/effects.js';

const cast = (game, name) => game.cast(`spell:Spell_${name}`);
// Lets time pass until something happens to the player.
function next(game) {
  for (let i = 0; i < 2000; i++) { const event = game.step(0.02); if (event) return event; }
  return undefined;
}

test('the spells and their names exist wherever the duel uses them', () => {
  for (const name of START.flat()) {
    assert.ok(SPELLS[name] && EFFECTS[name] && source.spells[`natural/Spell_${name}`], name);
  }
});

test('a spell hurts, recharges and is ready again', () => {
  const game = new Game();
  assert.deepEqual(cast(game, 'Incendio'), { spell: 'Incendio', defeated: false });
  assert.equal(game.enemy, 100 - SPELLS.Incendio.damage);
  assert.deepEqual(cast(game, 'Incendio'), { refused: 'cooldown', spell: 'Incendio' });
  game.step(SPELLS.Incendio.cooldown);
  assert.equal(cast(game, 'Incendio').refused, undefined);
});

test('the slot keys follow the active set, which the keys 5 to 8 change', () => {
  const game = new Game();
  assert.equal(game.cast('key:1').spell, START[0][0]);
  assert.deepEqual(game.cast('key:7'), { set: 2 });
  assert.equal(game.cast('key:4').spell, START[2][3]);
  game.equip(2, 1, null);
  assert.equal(game.cast('key:2').refused, 'empty');
});

test('equipping a spell from another slot changes their places, and the mod is told', () => {
  const game = new Game(), [first, other] = [START[0][0], START[1][2]];
  game.equip(0, 0, other);
  assert.equal(game.sets[1][2], first);
  assert.equal(game.sets.flat().filter(name => name === other).length, 1);
  assert.ok(game.context.spells[`Spell_${first}`]);
  assert.ok(game.context.activeSpells[`Spell_${other}`] && !game.context.activeSpells[`Spell_${first}`]);
  assert.equal(START[0][0], first, 'The starting sets stay as they were');
});

test('the enemy warns, attacks and hits unless Protego is up', () => {
  const game = new Game();
  assert.equal(next(game), 'warning');
  assert.equal(next(game), 'hit');
  const hurt = game.health;
  assert.ok(hurt < 100);
  assert.equal(next(game), 'warning');
  game.step(WARNING + 0.01);
  game.cast('button:Y');
  game.step(FLIGHT / 2);
  assert.equal(next(game), 'blocked');
  assert.equal(game.health, hurt);
});

test('ancient magic waits until it is charged', () => {
  const game = new Game();
  assert.equal(cast(game, 'Tormentum').refused, 'ancient');
  game.charge(1);
  assert.equal(cast(game, 'Tormentum').spell, 'Tormentum');
  assert.equal(game.ancient, 0);
});

test('a defeated enemy is away for a while and then another one comes', () => {
  const game = new Game();
  assert.equal(cast(game, 'Avadakedavra').defeated, true);
  assert.equal(cast(game, 'PewPew').defeated, false);
  assert.equal(next(game), 'back');
  assert.equal(game.enemy, 100);
});

test('potions and plants run out', () => {
  const game = new Game();
  game.health = 10;
  assert.ok(game.drinkPotion() && game.health === 50);
  while (game.drinkPotion());
  assert.equal(game.potions, 0);
  cast(game, 'Accio');
  game.item = ITEMS.find(({ id }) => id === 'focus');
  assert.equal(game.useItem().used, true);
  assert.equal(cast(game, 'Accio').refused, undefined);
  game.useItem(); game.useItem();
  assert.equal(game.useItem().used, false);
});
