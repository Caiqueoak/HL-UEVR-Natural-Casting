// The player's words for every gesture, from the list the guide in the game uses.
import source from '../../controls.json' with { type: 'json' };

const byGesture = new Map(source.controls.filter(control => control.gesture).map(control => [control.gesture, control]));
const SAME = { 'slots/compass': 'slots/revelio' };

const OTHER_SPELLS = { Protego: 'natural/protego', PewPew: 'natural/basic', Oppugno: 'natural/throw', Tormentum: 'natural/ancient', Crucio: 'natural/crucio', Imperius: 'natural/imperio',
  Avadakedavra: 'natural/avada', Lumos: 'natural/lumos', Revelio: 'natural/revelio', Viaspecto: 'natural/compass' };

const BODY = { stow: 'Varinha guardada', draw: 'Varinha na mão', heal: 'Poção na mão', drink: 'Você bebeu a poção', item: 'Item na mão' };
const PADS = { UP: 'direcional para cima', DOWN: 'direcional para baixo', LEFT: 'direcional para a esquerda', RIGHT: 'direcional para a direita', LT: 'gatilho esquerdo', RT: 'gatilho direito' };

// What the player does with the body, the sticks and the buttons. `sends` lists what may reach the game
// and `after` what comes out on the way there.
export const COMMANDS = source.controls.filter(({ sends }) => sends).map(({ id, title, how, text, alone, sends, after }) => ({ id: `command/${id}`, title, how, text: text || how, ...alone, sends, after }));

// The name of something that reached the game and belongs to no spell.
export function outputTitle(output) {
  const [kind, name] = output.split(':');
  const command = COMMANDS.find(({ sends }) => sends.includes(output));
  return kind === 'body' ? BODY[name] : command?.title ?? (kind === 'button' ? `Botão do jogo: ${PADS[name] ?? name}` : output);
}

// The title of a spell by the game's name for it, without the prefix.
export function spellTitle(name) {
  const id = OTHER_SPELLS[name] ?? `natural/Spell_${name}`;
  return words({ id, title: name }).title;
}

// `onlyGrips`: the movement is made with a grip, and a trigger held with it stops the spell.
export function words(gesture) {
  const spell = source.spells[gesture.id];
  if (spell) return { ...spell, how: 'SEGURE O GATILHO DA VARINHA' };
  // All-in-One shares the movements it has no entry for with the natural mode.
  const found = byGesture.get(SAME[gesture.id] ?? gesture.id) ?? byGesture.get(gesture.id.replace('slots/', 'natural/'));
  // `alone` has the words for the spell itself where the guide's card covers several.
  return found ? { onlyGrips: found.inputs.some(({ press }) => press.includes('grip')), how: found.how, title: gesture.id === 'slots/compass' ? 'Bússola' : found.title, text: found.text, ...found.alone } : { title: gesture.title, text: gesture.movement, how: gesture.inputs };
}
