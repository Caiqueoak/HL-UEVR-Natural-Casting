import { defineConfig } from 'vite';
import { gestureData } from './server/gesture-data.mjs';

// The port never changes: a taken port is an error, so an old address never shows another server.
export default defineConfig({
  base: './',
  server: { host: '127.0.0.1', port: 5173, strictPort: true },
  plugins: [gestureData()],
});
