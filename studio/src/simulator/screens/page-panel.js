// The simulator's column on the page: the task, the question and the attempts.
import { definitions, element } from '../../page/elements.js';
import { MOUSE_HELP } from '../input/mouse.js';
import { RIDE_WORDS } from '../texts.js';

const SOURCES = { mouse: 'Mouse and keyboard', quest: 'Quest controllers' };

// `view` says what to show and `actions` what the player's clicks do.
export function renderPagePanel(container, view, actions) {
  container.replaceChildren(
    choice(view.activities, view.activity, actions.setActivity),
    ...assignment(view),
    ...streak(view.streak, actions),
    ...question(view.question, actions.answer),
    element('h3', 'Control with'), choice(SOURCES, view.source, actions.useSource),
    ...(view.source === 'mouse' ? [mouseStatus(view.mouseEngaged)] : questControls(view.quest, actions)),
    ...voice(view.voice, actions.toggleVoice),
    ...mounts(actions.say),
    ...(view.problem ? [element('p', view.problem, 'bad')] : []),
    element('h3', 'Attempts'), attempts(view.history),
    element('p', 'Every attempt is recorded only on this computer, in studio/recordings.', 'quiet'),
    ...(view.source === 'mouse' ? [element('h3', 'Keys'), definitions(MOUSE_HELP)] : []),
  );
}

function choice(options, current, onPick) {
  const group = element('div', '', 'segmented');
  for (const [name, label] of Object.entries(options)) {
    const button = action(label, () => onPick(name));
    button.setAttribute('aria-pressed', String(name === current));
    group.append(button);
  }
  return group;
}

function assignment({ assignment: { title, how, text, why }, detail }) {
  return [element('h2', title), element('p', how, 'quiet'), element('p', text), ...(why ? [element('p', why, 'quiet')] : []), ...detail.map(line => element('p', line.text, line.tone))];
}

function streak(summary, { setNeeded, reportNothing, restartStreak, approve }) {
  if (!summary) return [];
  const { needed, collecting, marks, progress, results, finished } = summary;
  const label = element('label', collecting ? 'Times ' : 'Times in a row ', 'layer');
  const box = Object.assign(document.createElement('input'), { type: 'number', min: 1, max: 50, value: needed, onchange: () => setNeeded(box.valueAsNumber) });
  label.append(box);
  const list = element('ul', '', 'log');
  for (const { text, done } of results) list.append(element('li', text, done ? 'good' : ''));
  return [...(finished ? [] : [element('p', marks, 'good marks'), action('I did it, nothing came out', reportNothing)]), label, element('h3', progress), list, ...(summary.approvable ? [action('Approve this version', approve)] : []), action('Restart the sequence', restartStreak)];
}

function question(asked, onAnswer) {
  if (!asked) return [];
  const box = element('div', '', 'ask');
  box.append(element('p', asked.text));
  if (asked.expected) box.append(action('Yes, that one', () => onAnswer(asked.expected)));
  const other = document.createElement('select');
  other.setAttribute('aria-label', 'It was another spell');
  other.append(new Option(asked.expected ? 'No, it was…' : 'It was…', ''), ...asked.others.map(({ id, title }) => new Option(title, id)));
  other.onchange = () => onAnswer(other.value);
  box.append(other);
  return [box];
}

function mouseStatus(engaged) {
  return engaged ? element('p', 'The mouse moves the wand hand. Hold the left button to hold the trigger.', 'good')
    : element('p', 'Click the scene to take the wand.');
}

function questControls({ worn, facing, running, ready, status }, { setQuestOption, toggleQuest }) {
  const start = worn ? 'Enter VR' : 'Start the controllers';
  return [
    option('I am wearing the headset', worn, running, value => setQuestOption('worn', value)),
    ...(worn ? [] : [option('The headset faces me (reversed)', facing, running, value => setQuestOption('facing', value))]),
    action(running ? 'Stop' : start, toggleQuest),
    element('p', status, ready ? 'good' : ''),
  ];
}

function voice({ on, status, failed }, onToggle) {
  return [element('h3', 'Voice'), action(on ? 'Turn the microphone off' : 'Cast by voice', onToggle),
    element('p', status || 'The sound is only heard on this computer and is not recorded.', failed ? 'bad' : on ? 'good' : 'quiet')];
}

function mounts(say) {
  return [element('h3', 'Mounts'), ...RIDE_WORDS.map(word => action(`Say “${word.say}”`, () => say(word)))];
}

function option(text, checked, disabled, onChange) {
  const label = element('label', '', 'layer');
  const box = Object.assign(document.createElement('input'), { type: 'checkbox', checked, disabled, onchange: () => onChange(box.checked) });
  label.append(box, text);
  return label;
}

function attempts(history) {
  const list = element('ul', '', 'log');
  if (!history.length) list.append(element('li', 'No spells yet.', 'quiet'));
  for (const { text, meant, className } of history) list.append(element('li', meant ? `${text} (you wanted ${meant})` : text, className));
  return list;
}

function action(label, onClick) {
  return Object.assign(element('button', label), { onclick: onClick });
}
