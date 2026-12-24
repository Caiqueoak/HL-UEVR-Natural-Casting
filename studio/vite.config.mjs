import { spawn } from 'node:child_process';
import { resolve, extname } from 'node:path';
import { fileURLToPath } from 'node:url';
const studio = fileURLToPath(new URL('.', import.meta.url));
const scripts = resolve(studio, '../scripts');
const generator = resolve(studio, 'generate.py');
function gestureWatch() {
  return {
    name: 'gesture-watch',
    configureServer(server) {
      let timer, running = false, pending = false, closed = false;
      let child;
      function regenerate() {
        if (closed) return;
        if (running) { pending = true; return; }
        running = true;
        console.log('[gesture] Regenerating classifier samples...');
        child = spawn('python', ['-u', generator], { cwd: studio, stdio: 'inherit' });
        let finished = false;
        function finish(ok) {
          if (finished) return;
          finished = true;
          running = false;
          console.log(ok ? '[gesture] Updated; browser reloads automatically.' : '[gesture] Failed; keeping last valid data.');
          if (pending) { pending = false; regenerate(); }
        }
        child.once('error', err => { console.error(err.message); finish(false); });
        child.once('close', code => finish(code === 0));
      }
      function changed(event, file) {
        if (!['add','change','unlink'].includes(event)) return;
        const path = resolve(file);
        if (path !== generator && !(path.startsWith(scripts + (process.platform === 'win32' ? '\\' : '/')) && extname(path) === '.lua')) return;
        clearTimeout(timer);
        timer = setTimeout(regenerate, 500);
      }
      server.watcher.add([scripts, generator]);
      server.watcher.on('all', changed);
      server.httpServer?.once('close', () => {
        closed = true; clearTimeout(timer);
        server.watcher.off('all', changed);
        child?.kill();
      });
      console.log('[gesture] Watching generator and Lua rules.');
    }
  };
}
export default { base: './', plugins: [gestureWatch()] };