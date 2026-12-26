import { defineConfig } from 'vite';
import { gestureData } from './server/gesture-data.mjs';

// Generated or recorded files: no page module is in them, and watching them kept the CPU busy.
const NOT_SOURCES = ['release', 'dist', 'data', 'recordings', '.gesture-cache', '.npm-cache'].map(folder => `**/studio/${folder}/**`);

// The port never changes: a taken port is an error, so an old address never shows another server.
export default defineConfig({
  base: './',
  server: { host: '127.0.0.1', port: 5173, strictPort: true, watch: { ignored: NOT_SOURCES } },
  plugins: [gestureData()],
});
