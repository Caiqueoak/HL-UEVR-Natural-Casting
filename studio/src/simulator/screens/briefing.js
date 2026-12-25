// What the player reads: the task, the state of the headset and the board inside it.
import { TASKS } from '../input/body.js';
import { words } from '../texts.js';

export const ACTIVITIES = { target: 'Treinar um feitiço', streak: 'Sequência', game: 'Duelo', free: 'Livre', body: 'Varinha e poções' };
export const DONE = { stow: 'Varinha guardada', draw: 'Varinha na mão', heal: 'Poção na mão', drink: 'Você bebeu a poção', item: 'Item na mão', book: 'Livro de feitiços' };
const MODES = { natural: 'Natural', slots: 'All-in-One' };
const DUEL = { title: 'Duelo', how: 'SÓ OS FEITIÇOS EQUIPADOS SAEM', text: 'Protego quando o anel vermelho aparecer. Toque o gatilho livre: itens. Grip no quadril livre: feitiços.' };
const DUEL_SETS = 'Gatilho livre + analógico esquerdo: troca o conjunto.';
const HEADSET_HELP = 'B: menu   ·   Analógico para os lados: outro feitiço';
const STREAK_HELP = 'A: fiz e nada saiu   ·   B: menu   ·   Analógico: pular';
const HARDEST = 5;

// What to do now, for the page and for the board in the headset.
export function assignment(activity, gesture, task) {
  if (activity === 'body') { const { title, how, text } = TASKS[task]; return { title, how, text }; }
  if (activity === 'free') return { title: 'Lance o que quiser', how: 'MODO LIVRE', text: 'Depois diga qual feitiço você queria.' };
  if (activity === 'game') return gesture.mode === 'slots' ? { ...DUEL, text: `${DUEL_SETS} ${DUEL.text}` } : DUEL;
  return words(gesture);
}

// How the streak is going: the row of marks, the spells tried so far and, at the end, the hardest ones.
export function streakSummary({ count, needed, results }, gestures, nameOf) {
  const done = gestures.filter(({ id }) => results[id]?.done), tried = gestures.filter(({ id }) => results[id]);
  const describe = ({ id, title }) => {
    const { hits, misses, instead } = results[id];
    const wrong = Object.entries(instead).sort((a, b) => b[1] - a[1]).map(([outcome, times]) => `${times}x ${nameOf(outcome).replace(/\.$/, '')}`);
    return { done: results[id].done, text: `${title}: acertos ${hits}, erros ${misses}${wrong.length ? ` (${wrong.join(', ')})` : ''}` };
  };
  const hardest = tried.filter(({ id }) => results[id].misses).sort((a, b) => results[b.id].misses - results[a.id].misses).slice(0, HARDEST);
  return {
    needed, marks: `${'●'.repeat(count)}${'○'.repeat(needed - count)}`, progress: `${done.length} de ${gestures.length} feitiços completos`, results: tried.map(describe),
    finished: done.length === gestures.length && {
      title: 'Sequência completa', how: `VEZES SEGUIDAS: ${needed}`, text: hardest.length ? `Mais difíceis. ${hardest.map(gesture => describe(gesture).text).join('. ')}.` : 'Nenhum erro.',
    },
  };
}

// The same task and result as on the page, in the form HeadsetView shows.
export function headsetBoard({ activity, mode, assignment: { title, how, text }, streak, review, voice, warning }) {
  const { question, tries, hits, detail, asking } = review;
  const score = streak ? `  ·  ${streak.progress}` : activity === 'target' && tries ? `  ·  ${hits} de ${tries}` : '';
  return {
    heading: `${MODES[mode]}  ·  ${ACTIVITIES[activity]}${score}${voice ? '  ·  ouvindo' : ''}`, title,
    lines: [...(streak && !streak.finished ? [{ text: streak.marks, tone: 'hit', size: 60 }] : []), { text: how, tone: 'hit', size: 30 }, { text }, ...(warning ? [{ text: warning, tone: 'bad' }] : detail.map(line => ({ ...line, size: 34 })))],
    question: question && `${asking}  ${question.asked ? 'A: sim   ·   B: era outro' : 'B: escolher'}`,
    help: streak ? STREAK_HELP : HEADSET_HELP,
  };
}

export function questStatus({ running, worn, facing, ready, tracked }) {
  if (!running) {
    return worn ? 'Conecte o Virtual Desktop, abra esta página no Chrome e clique em Entrar no VR.'
      : 'Conecte o Virtual Desktop, cubra o sensor entre as lentes para o headset não dormir e deixe-o na altura do peito, vendo suas mãos.';
  }
  if (!tracked) return 'O headset não vê os dois controles.';
  if (!worn && facing) {
    return ready ? 'Pronto. Mãos na frente do peito e A ou X para centralizar. Para a altura exata, encoste o controle da varinha na testa e aperte B ou Y.'
      : 'Vire o headset para você, sem apontar para cima nem para baixo.';
  }
  if (!ready) return 'Encoste o controle da varinha na testa, apontando para a frente, e aperte A, B, X ou Y.';
  return worn ? `Pronto. ${HEADSET_HELP}` : 'Pronto. Se você se mexer, aperte A, B, X ou Y na testa de novo.';
}
