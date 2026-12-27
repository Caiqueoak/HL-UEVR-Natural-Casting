// Reaches the mod's recognizers, which the development server runs.
const hot = import.meta.hot;

export const available = Boolean(hot);
export const begin = setup => hot.send('studio:live-begin', setup);
export const sendFrame = frame => hot.send('studio:live-frame', frame);
export const say = spell => hot.send('studio:live-voice', spell);
export const end = () => hot.send('studio:live-end');
export const onEvent = handler => hot?.on('studio:live', handler);
// The version just tried becomes the one later changes are compared with.
export const approve = () => hot.send('studio:approve');
export const save = record => hot.send('studio:record', record);

export const beginVoice = () => hot.send('studio:voice-begin');
export const sendSound = sound => hot.send('studio:voice-sound', sound);
export const endVoice = () => hot.send('studio:voice-end');
export const onVoice = handler => hot?.on('studio:voice', handler);
