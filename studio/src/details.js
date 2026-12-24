// The information panel for the selected gesture.
import { COLORS } from './overlays.js';

const LAYERS = [
  ['path', COLORS.path, 'Reference path (white dot: cast)'],
  ['position', COLORS.position, 'Accepted end positions'],
  ['tilt', COLORS.tilt, 'Accepted tip directions'],
  ['roll', COLORS.roll, 'Accepted palm turns'],
];

const OUTPUT_NAMES = {
  Spell_PewPew: 'Basic Cast', Spell_Expulso: 'Bombarda', Spell_TransformationOverland: 'Transformation', Spell_Transformation: 'Transfiguration (room)',
  Spell_Wingardium: 'Wingardium Leviosa', Spell_ArrestoMomentum: 'Arresto Momentum', Spell_Viaspecto: 'Compass', Spell_Vanishment: 'Evanesco',
  Spell_Nutritio: 'Feed beast', Spell_Placato: 'Brush beast', Spell_Sanctuarium: 'Nab-Sack', Spell_Oppugno: 'Ancient Magic Throw', Spell_Tormentum: 'Ancient Magic',
  Spell_Imperius: 'Imperio', Spell_Avadakedavra: 'Avada Kedavra', Spell_Petrificus: 'Petrificus Totalus', LCLICK: 'Left mouse',
};

export function outputName(output) {
  return output.split(',').map(part => {
    const [kind, value] = part.split(':');
    return OUTPUT_NAMES[value] ?? (kind === 'key' ? `key ${value}` : kind === 'button' ? `${value} button` : value.replace('Spell_', ''));
  }).join(' then ');
}

export function renderDetails(container, gesture, rightHanded, overlays) {
  const { tolerance } = gesture;
  const hand = rightHanded ? 'right' : 'left';
  const [cast] = gesture.clips[hand].casts;
  const delay = cast && Math.round((gesture.clips[hand].frames[cast.frame].time - gesture.span[1]) * 1000);
  container.replaceChildren(
    element('h2', gesture.title),
    element('p', gesture.movement),
    definitions([
      ['Input', gesture.inputs], ['Context', gesture.context], ['Orientation', gesture.orientation],
      ['Sends', outputName(gesture.expected)],
      ['Cast time', cast ? delay > 0 ? `${delay} ms after the motion` : `${-delay} ms before the motion ends` : 'Not recognized'],
      ...(gesture.notes ? [['Note', gesture.notes]] : []),
    ]),
    element('h3', 'Recognizer check'), checks(gesture),
    element('h3', 'Tolerances'),
    ...tolerancePanel(gesture, tolerance, rightHanded, overlays),
    element('h3', 'What is measured'),
    element('p', 'Head and controllers show the exact frames sent to the production recognizer. Fingers, wrists, arms and torso are estimated.', 'quiet'),
    element('p', 'Axis signs follow the mod’s own code. The UEVR palm (right vector) sign still needs a headset check.', 'quiet'),
  );
}

function checks(gesture) {
  const failed = gesture.checks.filter(check => !check.passed);
  if (!failed.length) return element('p', `Recognized at ${[...new Set(gesture.checks.map(c => c.rate))].join(', ')} Hz with either hand.`, 'good');
  return list(failed.map(c => `${c.rate} Hz, ${c.hand} wand hand: ${c.outputs.length ? outputName(c.outputs.join(',')) : 'nothing'}`), 'bad');
}

function tolerancePanel(gesture, tolerance, rightHanded, overlays) {
  const layers = LAYERS.map(([name, color, text]) => layerToggle(name, color, text, overlays, name !== 'path' && !(tolerance && rightHanded)));
  if (gesture.anchor === 'none') return [layers[0], element('p', 'Chosen with buttons; hand movement is not used.', 'quiet')];
  if (!tolerance) return [...layers, element('p', 'Sampling tolerances for this gesture…', 'quiet')];
  const { step, side } = tolerance.position, reach = step * (side - 1) / 2;
  const moved = gesture.anchor === 'pose' ? 'The whole pose moves' : 'Only the end of the path moves';
  return [
    ...layers,
    ...(rightHanded ? [] : [element('p', 'Tolerances are sampled with a right wand hand.', 'quiet')]),
    element('p', `${moved}, in ${step} cm steps up to ${reach} cm. Start, orientation, tempo and buttons stay fixed. Tip and palm are tested separately in 15° steps. Results between samples are not guaranteed.`, 'quiet'),
    element('p', 'Tempo (× reference duration)'), scale(tolerance.tempo),
    ...(tolerance.size.length ? [element('p', 'Size (× reference distance)'), scale(tolerance.size)] : []),
    element('h3', 'Other results for nearby end positions'),
    list([...tolerance.neighbours.map(n => `${outputName(n.output)}: ${percent(n.share)}`), `Nothing: ${percent(tolerance.nothing)}`]),
  ];
}

const percent = share => share > 0 && share < 0.01 ? '<1%' : `${Math.round(share * 100)}%`;

function layerToggle(name, color, text, overlays, disabled) {
  const label = element('label', '', 'layer'), box = document.createElement('input'), swatch = element('span', '', 'swatch');
  box.type = 'checkbox';
  box.checked = overlays.visible[name];
  box.disabled = disabled;
  box.onchange = () => { overlays.show(name, box.checked); container(label).dispatchEvent(new Event('layers')); };
  swatch.style.background = `#${color.toString(16).padStart(6, '0')}`;
  label.append(box, swatch, text);
  return label;
}

const container = node => node.closest('aside');

function scale(samples) {
  const row = element('div', '', 'scale');
  for (const { value, accepted } of samples) {
    const cell = element('span', String(value), accepted ? 'yes' : '');
    cell.title = accepted ? 'Recognized' : 'Not recognized';
    row.append(cell);
  }
  return row;
}

function definitions(rows) {
  const node = document.createElement('dl');
  for (const [term, value] of rows) node.append(element('dt', term), element('dd', value));
  return node;
}

function list(items, className) {
  const node = element('ul', '', className);
  node.append(...items.map(item => element('li', item)));
  return node;
}

function element(tag, text, className) {
  const node = document.createElement(tag);
  if (text) node.textContent = text;
  if (className) node.className = className;
  return node;
}
