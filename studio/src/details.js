// What a player needs to know to perform the selected gesture.
import { COLORS } from './colors.js';
import { definitions, element } from './elements.js';

const LAYERS = [
  ['path', COLORS.path, 'Path'],
  ['palm', COLORS.palm, 'Palm direction'],
  ['position', COLORS.position, 'Accepted end positions'],
  ['tilt', COLORS.tilt, 'Accepted tip directions'],
  ['roll', COLORS.roll, 'Accepted palm turns'],
];
const SAMPLED = ['position', 'tilt', 'roll'];

export function renderDetails(container, gesture, rightHanded, overlays, onLayer) {
  const fixed = gesture.anchor === 'none'; // chosen with buttons only
  const layers = LAYERS.filter(([name]) => !fixed || name === 'palm');
  const waiting = !fixed && !gesture.tolerance;
  container.replaceChildren(
    element('h2', gesture.title),
    element('p', gesture.movement),
    definitions([
      ['Buttons', gesture.inputs], ['Hand', gesture.orientation],
      ...(gesture.context === 'Any' ? [] : [['Only when', gesture.context]]),
      ...(gesture.mode === 'slots' ? [['Sends', gesture.expected.replace(/^\w+:/, '').replace('Spell_', '')]] : []),
      ...(gesture.notes ? [['Note', gesture.notes]] : []),
    ]),
    ...(gesture.checks.every(check => check.passed) ? [] : [element('p', 'The mod does not recognize this reference motion.', 'bad')]),
    element('h3', 'Show'),
    ...layers.map(([name, color, text]) => layerToggle(name, color, text, overlays, SAMPLED.includes(name) && !(gesture.tolerance && rightHanded), onLayer)),
    ...(waiting ? [element('p', 'Accepted ranges are still being calculated.', 'quiet')] : []),
    ...(!fixed && !rightHanded ? [element('p', 'Accepted ranges are only available for the right hand.', 'quiet')] : []),
  );
}

function layerToggle(name, color, text, overlays, disabled, onLayer) {
  const label = element('label', '', 'layer'), box = document.createElement('input'), swatch = element('span', '', 'swatch');
  box.type = 'checkbox';
  box.checked = overlays.visible[name];
  box.disabled = disabled;
  box.onchange = () => onLayer(name, box.checked);
  swatch.style.background = `#${color.toString(16).padStart(6, '0')}`;
  label.append(box, swatch, text);
  return label;
}
