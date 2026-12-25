// The player's name for what the adapter sent, taken from the references.
export function outputName(output, gestures, mode) {
  const known = gestures.find(gesture => gesture.expected === output && gesture.mode === mode);
  return known?.title ?? output.split(':').at(-1).replace('Spell_', '');
}
