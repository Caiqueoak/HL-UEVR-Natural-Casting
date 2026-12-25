// Loads generated gestures and follows the generator. A failed load or run never
// replaces data that is already on screen.
async function load(file) {
  const response = await fetch(`./data/${file}`, { cache: 'no-store' });
  if (!response.ok) throw new Error(`${file} is not available yet`);
  return response.json();
}

export const loadIndex = () => load('index.json');
export const loadSelection = () => load('selection.json');
export const loadGesture = entry => load(entry.file);

export function followGeneration(onStatus) {
  if (!import.meta.hot) return { selected() {} };
  import.meta.hot.on('studio:status', onStatus);
  import.meta.hot.send('studio:hello');
  return { selected: id => import.meta.hot.send('studio:selected', { id }) };
}

export function statusText(status) {
  const progress = `${status.done} of ${status.total}`;
  switch (status.stage) {
    case 'starting': return 'Checking gesture data…';
    case 'references': return `Checking reference motions: ${progress}`;
    case 'tolerance': return `Sampling tolerances: ${progress} (${status.title})`;
    case 'selection': return 'Debug sequence ready';
    case 'error': return `Could not update the gestures. Showing the last valid data.\n${status.message}`;
    default: return '';
  }
}
