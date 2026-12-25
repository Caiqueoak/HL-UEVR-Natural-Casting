// Connects the simulator in the browser to one Python process that runs a recognizer
// of the mod. The process restarts when the rules change.
import { runPython } from './python.mjs';

// The process gets one JSON object per line; `event` carries its answers to the page.
export function createRecognizerSession(script, event) {
  let child, client, setup;

  function start() {
    const own = child = runPython(script, [], message => {
      if (own === child) client?.send(event, message);
    }, error => {
      if (own !== child) return;
      child = undefined;
      if (error) client?.send(event, { error });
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
    send(message, sender) { if (sender === client) write(message); },
    end(sender) { if (sender === client) { client = undefined; stop(); } },
    rulesChanged() { if (client) { stop(); start(); } },
    stop() { client = undefined; stop(); },
  };
}
