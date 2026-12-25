// Connects the simulator in the browser to one Python process that runs the
// shipped adapter. The process restarts when the rules change.
import { runPython } from './python.mjs';

export function createLiveSession() {
  let child, client, setup;

  function start() {
    const own = child = runPython('live.py', [], message => {
      if (own === child) client?.send('studio:live', message);
    }, error => {
      if (own !== child) return;
      child = undefined;
      if (error) client?.send('studio:live', { error });
    });
    write({ setup });
  }

  const write = message => child?.stdin.write(`${JSON.stringify(message)}\n`);

  function stop() {
    const running = child;
    child = undefined;
    running?.kill();
  }

  return {
    // The page that asked last owns the session.
    begin(newSetup, newClient) {
      setup = newSetup;
      client = newClient;
      if (child) write({ setup });
      else start();
    },
    frame(frame, sender) { if (sender === client) write({ frame }); },
    end(sender) { if (sender === client) { client = undefined; stop(); } },
    rulesChanged() { if (client) { stop(); start(); } },
    stop() { client = undefined; stop(); },
  };
}
