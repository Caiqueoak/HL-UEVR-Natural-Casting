// The player's words for every gesture, from the list the guide in the game uses.
import source from '../../controls.json' with { type: 'json' };

const byGesture = new Map(source.controls.filter(control => control.gesture).map(control => [control.gesture, control]));

const OTHER_SPELLS = { Protego: 'natural/protego', PewPew: 'natural/basic', Oppugno: 'natural/throw', Tormentum: 'natural/ancient', Crucio: 'natural/crucio', Imperius: 'natural/imperio',
  Avadakedavra: 'natural/avada', Lumos: 'natural/lumos', Revelio: 'natural/revelio', Viaspecto: 'natural/compass' };

// The words that call a mount or get off one.
export const RIDE_WORDS = [
  { spell: 'Spell_UpBroom', say: 'Up, broom' },
  { spell: 'Spell_UpHippogriff', say: 'Veni, Hippogriff' },
  { spell: 'Spell_UpGraphorn', say: 'Veni, Graphorn' },
  { spell: 'Spell_Finite', say: 'Finite' },
];

const BODY = { call: 'Broom called', stow: 'Wand stowed', draw: 'Wand in hand', heal: 'Potion in hand', drink: 'You drank the potion', item: 'Item in hand', wheel: 'Item wheel', mountwheel: 'Mount wheel', hands: 'Hands rebuilt', tutorial: 'Guide opened', toss: 'Plant thrown' };
const PADS = { UP: 'directional pad up', DOWN: 'directional pad down', LEFT: 'directional pad left', RIGHT: 'directional pad right', LT: 'left trigger', RT: 'right trigger' };

// What the player does with the body, the sticks and the buttons. `sends` lists what may reach the game
// and `after` what comes out on the way there.
export const COMMANDS = source.controls.filter(({ sends }) => sends).map(({ id, title, how, text, alone, sends, after, also, conditions }) => ({ id: `command/${id}`, title, how, text: text || how, ...alone, sends, after, also, conditions }));

// The riding movements, by their id.
export const rideWords = id => source.rides[id];

// How a mount is ridden without gestures.
export const controllerRideWords = mount => source.controllerRides[mount];

// What a spell sends to the game while the player rides, where most send nothing.
export const mountedSends = id => byGesture.get(id)?.mounted ?? [];

// The texts name the wand hand and the free hand. The player reads which one that is.
export function forHands(item, rightHanded) {
  const [wand, free] = rightHanded ? ['right', 'left'] : ['left', 'right'];
  const named = text => text.replace(/WAND HAND/g, `${wand.toUpperCase()} HAND`).replace(/FREE HAND/g, `${free.toUpperCase()} HAND`)
    .replace(/wand hand/g, `${wand} hand`).replace(/free hand/g, `${free} hand`);
  return { ...item, how: named(item.how), text: named(item.text) };
}

// The name of something that reached the game and belongs to no spell.
export function outputTitle(output) {
  const [kind, name] = output.split(':');
  const command = COMMANDS.find(({ sends }) => sends.includes(output));
  return kind === 'body' ? BODY[name] : command?.title ?? (kind === 'button' ? `Game button: ${PADS[name] ?? name}` : output);
}

// The title of a spell by the game's name for it, without the prefix.
export function spellTitle(name) {
  const id = OTHER_SPELLS[name] ?? `natural/Spell_${name}`;
  return words({ id, title: name }).title;
}

// `onlyGrips`: the movement is made with a grip, and a trigger held with it stops the spell.
export function words(gesture) {
  const spell = source.spells[gesture.id];
  if (spell) return { how: 'WAND HAND · HOLD TRIGGER', ...spell };
  const found = byGesture.get(gesture.id);
  // `alone` has the words for the spell itself where the guide's card covers several.
  return found ? { onlyGrips: found.inputs.some(({ press }) => press.includes('grip')), how: found.how, title: found.title, text: found.text, ...found.alone } : { title: gesture.title, text: gesture.movement, how: gesture.inputs };
}
