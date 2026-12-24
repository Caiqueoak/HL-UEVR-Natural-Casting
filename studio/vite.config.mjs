import { defineConfig } from 'vite';
import { gestureData } from './server/gesture-data.mjs';

export default defineConfig({ base: './', plugins: [gestureData()] });
