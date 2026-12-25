// Runs the generator scripts with the user's Python and reads their JSON lines.
import { spawn } from 'node:child_process';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const STUDIO = fileURLToPath(new URL('..', import.meta.url));
export const GENERATOR = resolve(STUDIO, 'generator');

// `onExit` runs once, with an empty text after a clean exit.
export function runPython(script, args, onMessage, onExit) {
  const python = process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3');
  const child = spawn(python, ['-u', '-B', resolve(GENERATOR, script), ...args], { cwd: STUDIO, windowsHide: true });
  let buffer = '', errors = '', exited = false;
  const exit = message => { if (!exited) { exited = true; onExit(message); } };
  child.stdout.on('data', chunk => {
    buffer += chunk;
    const lines = buffer.split('\n');
    buffer = lines.pop();
    for (const line of lines) {
      const message = parse(line);
      if (message) onMessage(message);
    }
  });
  child.stderr.on('data', chunk => { errors = (errors + chunk).slice(-2000); });
  child.stdin.on('error', () => {}); // writing to a process that has just exited
  child.once('error', error => exit(`Could not start ${python}: ${error.message}`));
  child.once('close', code => exit(code === 0 ? '' : errors.trim() || `${script} stopped with code ${code}`));
  return child;
}

function parse(line) {
  try { return JSON.parse(line); } catch { return undefined; }
}
