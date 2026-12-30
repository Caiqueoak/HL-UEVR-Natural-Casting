// Keeps the player's attempts on this computer, one JSON object per line and one
// file per day. Lines are only ever added: `attempt` holds a movement and `intent`
// says later what the player meant; `stretch` holds every movement of an isolated test. Git ignores the folder.
import { appendFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { STUDIO } from './python.mjs';

const TYPES = ['attempt', 'intent', 'stretch'];

export function createRecordings(folder = join(STUDIO, 'recordings')) {
  return {
    add(record) {
      if (!TYPES.includes(record?.type) || typeof record.id !== 'string') return;
      mkdirSync(folder, { recursive: true });
      const day = new Date().toISOString().slice(0, 10);
      appendFileSync(join(folder, `${day}.jsonl`), `${JSON.stringify(record)}\n`);
    },
  };
}
