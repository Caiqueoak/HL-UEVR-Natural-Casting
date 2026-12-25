// Sends frames to the shipped Lua adapter, which the development server runs.
const hot = import.meta.hot;

export const available = Boolean(hot);
export const begin = setup => hot.send('studio:live-begin', setup);
export const sendFrame = frame => hot.send('studio:live-frame', frame);
export const save = record => hot.send('studio:record', record);
export const end = () => hot.send('studio:live-end');
export const onEvent = handler => hot?.on('studio:live', handler);
