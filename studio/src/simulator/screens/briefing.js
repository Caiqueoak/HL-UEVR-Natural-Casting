// What the player reads: the task, the state of the headset and the board inside it.
export const ACTIVITIES = { free: 'Free', streak: 'Full sequence', debug: 'Debug sequence' };
const HEADSET_HELP = 'Y: menu   ·   X: it was that spell';
const STREAK_HELP = 'X: I did it, nothing came out   ·   Y: menu   ·   Stick: skip';
const RIDE_HELP = 'Stick: another movement   ·   Y: menu';
const HARDEST = 5;
const MOST_MARKS = 20; // more do not fit on the board

// What to do now, for the page and for the board in the headset.
export function assignment(goal, reasons = []) {
  return goal ? { ...goal, why: reasons.length ? `Why: ${reasons.join('; ')}.` : '' } : { title: 'Cast what you like', how: 'FREE MODE', text: 'Then say which spell you wanted.' };
}

// The riding movement to try now.
export function rideAssignment({ title, how, text }, progress) { return { title, how, text, why: `Riding: ${progress}. It moves on when you do it.` }; }

// The broom only comes when it is called, so the voice must listen.
export function voiceWarning(goal, listening, called) {
  return goal?.after === 'body:call' && !listening && !called ? 'Turn on the voice in the menu, then say “Up, broom”.' : '';
}

// Without the wand no movement casts anything, so the player reads it before trying. The commands need no wand.
export function wandWarning(stowed, goal) {
  if (!stowed || goal?.id.startsWith('command/')) return '';
  return 'The wand is stowed: nothing will come out. Bring the wand hand to your waist and grip to draw it.';
}

// How the streak is going: the row of marks, the spells tried so far and, at the end, the hardest ones.
export function streakSummary({ count, needed, results, collecting }, gestures, nameOf) {
  const done = gestures.filter(({ key }) => results[key]?.done), tried = gestures.filter(({ key }) => results[key]);
  const describe = ({ key, title }) => {
    const { hits, misses, instead } = results[key];
    const wrong = Object.entries(instead).sort((a, b) => b[1] - a[1]).map(([outcome, times]) => `${times}x ${nameOf(outcome).replace(/\.$/, '')}`);
    return { done: results[key].done, text: `${title}: ${hits} right, ${misses} wrong${wrong.length ? ` (${wrong.join(', ')})` : ''}` };
  };
  const hardest = tried.filter(({ key }) => results[key].misses).sort((a, b) => results[b.key].misses - results[a.key].misses).slice(0, HARDEST);
  return {
    needed, collecting, marks: needed > MOST_MARKS ? `${count} / ${needed}` : `${'●'.repeat(count)}${'○'.repeat(needed - count)}`, progress: `${done.length} of ${gestures.length} complete`, results: tried.map(describe),
    finished: done.length === gestures.length && {
      title: 'Sequence complete', how: collecting ? 'ALL SAMPLES RECORDED' : `TIMES IN A ROW: ${needed}`, text: !gestures.length ? 'Nothing changed since the approved version.' : hardest.length ? `Hardest. ${hardest.map(gesture => describe(gesture).text).join('. ')}.` : 'No mistakes.',
    },
  };
}

// The same task and result as on the page, in the form HeadsetView shows.
export function headsetBoard({ activity, assignment: { title, how, text, why }, streak, review, voice, warning, riding }) {
  const { question, detail, asking } = review;
  const score = streak ? `  ·  ${streak.progress}` : '';
  return {
    heading: `${ACTIVITIES[activity]}${score}${voice ? '  ·  listening' : ''}`, title,
    lines: [...(streak && !streak.finished ? [{ text: streak.marks, tone: 'hit', size: 60 }] : []), { text: how, tone: 'hit', size: 30 }, { text }, ...(why ? [{ text: why, size: 28 }] : []), ...(warning ? [{ text: warning, tone: 'bad' }] : detail.map(line => ({ ...line, size: 34 })))],
    question: question && `${asking}  ${question.asked ? 'X: yes   ·   Y: it was another' : 'Y: choose'}`,
    help: riding ? RIDE_HELP : streak ? STREAK_HELP : HEADSET_HELP,
  };
}

export function questStatus({ running, worn, facing, ready, tracked }) {
  if (!running) {
    return worn ? 'Connect Virtual Desktop, open this page in Chrome and click Enter VR.'
      : 'Connect Virtual Desktop, cover the sensor between the lenses so that the headset stays awake, and stand it at chest height where it sees your hands.';
  }
  if (!tracked) return 'The headset does not see both controllers.';
  if (!worn && facing) {
    return ready ? 'Ready. Hands in front of the chest and A or X to centre. For the exact height, touch your forehead with the wand controller and press B or Y.'
      : 'Turn the headset toward you, pointing neither up nor down.';
  }
  if (!ready) return 'Touch your forehead with the wand controller, pointing forward, and press A, B, X or Y.';
  return worn ? `Ready. ${HEADSET_HELP}` : 'Ready. If you move, press A, B, X or Y at your forehead again.';
}
