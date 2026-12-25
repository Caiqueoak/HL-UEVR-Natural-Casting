// The player's words for every gesture, from the list the guide in the game uses.
import source from '../../controls.json' with { type: 'json' };

const byGesture = new Map(source.controls.filter(control => control.gesture).map(control => [control.gesture, control]));
const SAME = { 'slots/compass': 'slots/revelio' };

const OTHER_SPELLS = { Protego: 'natural/protego', PewPew: 'natural/basic', Oppugno: 'natural/throw', Tormentum: 'natural/ancient', Crucio: 'natural/crucio', Imperius: 'natural/imperio',
  Avadakedavra: 'natural/avada', Lumos: 'natural/lumos', Revelio: 'natural/revelio', Viaspecto: 'natural/compass' };

export const control = id => source.controls.find(item => item.id === id);

// The title of a spell by the game's name for it, without the prefix.
export function spellTitle(name) {
  const id = OTHER_SPELLS[name] ?? `natural/Spell_${name}`;
  return words({ id, title: name }).title;
}

export function words(gesture) {
  const spell = source.spells[gesture.id];
  if (spell) return { ...spell, how: 'SEGURE O GATILHO DA VARINHA' };
  // All-in-One shares the movements it has no entry for with the natural mode.
  const found = byGesture.get(SAME[gesture.id] ?? gesture.id) ?? byGesture.get(gesture.id.replace('slots/', 'natural/'));
  // `alone` has the words for the spell itself where the guide's card covers several.
  return found ? { how: found.how, title: gesture.id === 'slots/compass' ? 'Bússola' : found.title, text: found.text, ...found.alone } : { title: gesture.title, text: gesture.movement, how: gesture.inputs };
}
