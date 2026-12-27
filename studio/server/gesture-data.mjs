// Serves the generated gesture data and rebuilds it when the Lua rules or the
// reference motions change. Only one generator runs at a time.
import { createReadStream, existsSync } from 'node:fs';
import { basename, extname, relative, resolve } from 'node:path';
import { createRecognizerSession } from './recognizer-session.mjs';
import { createRecordings } from './recordings.mjs';
import { GENERATOR, runPython, STUDIO } from './python.mjs';

const RULES = resolve(STUDIO, '../mod/scripts');
const DATA = resolve(STUDIO, 'data');
const LISTS = ['controls.json', 'wanted-logs.json'].map(name => resolve(STUDIO, name)); // what the debug sequence reads
const DEBOUNCE_MS = 400;

export function gestureData() {
  return {
    name: 'gesture-data',
    configureServer(server) {
      const generation = createGeneration(status => server.ws.send('studio:status', status));
      const live = createRecognizerSession('live.py', 'studio:live'), voice = createRecognizerSession('listen.py', 'studio:voice');
      const recordings = createRecordings();
      let timer;

      server.middlewares.use('/data', (request, response) => serveData(request, response));
      server.ws.on('studio:hello', (_, client) => client.send('studio:status', generation.status));
      server.ws.on('studio:selected', ({ id }) => generation.prefer(id));
      server.ws.on('studio:live-begin', (setup, client) => live.begin(setup, client));
      server.ws.on('studio:live-frame', (frame, client) => live.send({ frame }, client));
      server.ws.on('studio:live-voice', (voice, client) => live.send({ voice }, client));
      server.ws.on('studio:live-end', (_, client) => live.end(client));
      server.ws.on('studio:voice-begin', (_, client) => voice.begin({}, client));
      server.ws.on('studio:voice-sound', (sound, client) => voice.send({ sound }, client));
      server.ws.on('studio:voice-end', (_, client) => voice.end(client));
      server.ws.on('studio:approve', () => generation.approve());
      server.ws.on('studio:record', record => recordings.add(record));
      server.ws.on('connection', socket => socket.once('close', () => { if (!server.ws.clients.size) { live.stop(); voice.stop(); } }));
      server.watcher.add([RULES, GENERATOR, ...LISTS]);
      server.watcher.on('all', (_, file) => {
        if (!isDefinition(file)) return;
        clearTimeout(timer);
        timer = setTimeout(() => { generation.restart(); live.rulesChanged(); }, DEBOUNCE_MS);
      });
      server.httpServer?.once('close', () => { clearTimeout(timer); generation.stop(); live.stop(); voice.stop(); });
      generation.restart();
    },
  };
}

function isDefinition(file) {
  const path = resolve(file);
  const inside = folder => !relative(folder, path).startsWith('..');
  return LISTS.includes(path) || (inside(RULES) && extname(path) === '.lua') || (inside(GENERATOR) && ['.lua', '.py'].includes(extname(path)));
}

function serveData(request, response) {
  const file = resolve(DATA, basename(new URL(request.url, 'http://studio').pathname));
  if (extname(file) !== '.json' || !existsSync(file)) {
    response.statusCode = 404;
    response.end();
    return;
  }
  response.setHeader('Content-Type', 'application/json');
  response.setHeader('Cache-Control', 'no-store');
  createReadStream(file).pipe(response);
}

function createGeneration(publish) {
  let child, again = false, stopped = false, preferred, lastError = '';
  const generation = { status: { stage: 'starting' }, restart, stop, approve, prefer: id => { preferred = id; } };

  function setStatus(status) {
    generation.status = status;
    publish(status);
  }

  // A change during a run cancels it; the next run starts after it has exited.
  function restart() {
    if (stopped) return;
    if (child) { again = true; child.kill(); return; }
    start();
  }

  function start() {
    lastError = '';
    setStatus({ stage: 'starting' });
    child = runPython('generate.py', preferred ? ['--first', preferred] : [], status => {
      if (status.stage === 'error') lastError = status.message;
      else setStatus(status);
    }, error => finish(error && (lastError || error)));
  }

  function finish(error) {
    child = undefined;
    if (stopped) return;
    if (again) { again = false; start(); return; }
    if (error) {
      console.error(`[studio] ${error}`);
      setStatus({ stage: 'error', message: error });
    }
  }

  // The generator then chooses again, compared with the version just approved.
  function approve() {
    runPython('selection.py', ['--approve'], () => {}, error => {
      if (!error) { restart(); return; }
      console.error(`[studio] ${error}`);
      setStatus({ stage: 'error', message: error });
    });
  }

  function stop() {
    stopped = true;
    child?.kill();
  }

  return generation;
}
