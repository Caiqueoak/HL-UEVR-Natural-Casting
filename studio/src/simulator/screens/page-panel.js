// The simulator's column on the page: the task, the question and the attempts.
import { definitions, element } from '../../page/elements.js';
import { MOUSE_HELP } from '../input/mouse.js';

const SOURCES = { mouse: 'Mouse e teclado', quest: 'Controles do Quest' };

// `view` says what to show and `actions` what the player's clicks do.
export function renderPagePanel(container, view, actions) {
  container.replaceChildren(
    choice(view.activities, view.activity, actions.setActivity),
    ...assignment(view),
    ...streak(view.streak, actions),
    ...question(view.question, actions.answer),
    element('h3', 'Controlar com'), choice(SOURCES, view.source, actions.useSource),
    ...(view.source === 'mouse' ? [mouseStatus(view.mouseEngaged)] : questControls(view.quest, actions)),
    ...voice(view.voice, actions.toggleVoice),
    ...(view.problem ? [element('p', view.problem, 'bad')] : []),
    element('h3', 'Tentativas'), attempts(view.history),
    element('p', 'Cada tentativa fica gravada só neste computador, em studio/recordings.', 'quiet'),
    ...(view.source === 'mouse' ? [element('h3', 'Teclas'), definitions(MOUSE_HELP)] : []),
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
  const { needed, marks, progress, results, finished } = summary;
  const label = element('label', 'Vezes seguidas ', 'layer');
  const box = Object.assign(document.createElement('input'), { type: 'number', min: 1, max: 20, value: needed, onchange: () => setNeeded(box.valueAsNumber) });
  label.append(box);
  const list = element('ul', '', 'log');
  for (const { text, done } of results) list.append(element('li', text, done ? 'good' : ''));
  return [...(finished ? [] : [element('p', marks, 'good marks'), action('Fiz e nada saiu', reportNothing)]), label, element('h3', progress), list, ...(summary.approvable ? [action('Aprovar esta versão', approve)] : []), action('Recomeçar a sequência', restartStreak)];
}

function question(asked, onAnswer) {
  if (!asked) return [];
  const box = element('div', '', 'ask');
  box.append(element('p', asked.text));
  if (asked.expected) box.append(action('Sim, era esse', () => onAnswer(asked.expected)));
  const other = document.createElement('select');
  other.setAttribute('aria-label', 'Era outro feitiço');
  other.append(new Option(asked.expected ? 'Não, era…' : 'Era…', ''), ...asked.others.map(({ id, title }) => new Option(title, id)));
  other.onchange = () => onAnswer(other.value);
  box.append(other);
  return [box];
}

function mouseStatus(engaged) {
  return engaged ? element('p', 'O mouse move a mão da varinha. Segure o botão esquerdo para segurar o gatilho.', 'good')
    : element('p', 'Clique na cena para pegar a varinha.');
}

function questControls({ worn, facing, running, ready, status }, { setQuestOption, toggleQuest }) {
  const start = worn ? 'Entrar no VR' : 'Ligar os controles';
  return [
    option('Estou com o headset na cabeça', worn, running, value => setQuestOption('worn', value)),
    ...(worn ? [] : [option('O headset está de frente para mim (invertido)', facing, running, value => setQuestOption('facing', value))]),
    action(running ? 'Parar' : start, toggleQuest),
    element('p', status, ready ? 'good' : ''),
  ];
}

function voice({ on, status, failed }, onToggle) {
  return [element('h3', 'Voz'), action(on ? 'Desligar o microfone' : 'Lançar com a voz', onToggle),
    element('p', status || 'O som é ouvido só neste computador e não é gravado.', failed ? 'bad' : on ? 'good' : 'quiet')];
}

function option(text, checked, disabled, onChange) {
  const label = element('label', '', 'layer');
  const box = Object.assign(document.createElement('input'), { type: 'checkbox', checked, disabled, onchange: () => onChange(box.checked) });
  label.append(box, text);
  return label;
}

function attempts(history) {
  const list = element('ul', '', 'log');
  if (!history.length) list.append(element('li', 'Nenhum feitiço ainda.', 'quiet'));
  for (const { text, meant, className } of history) list.append(element('li', meant ? `${text} (você queria ${meant})` : text, className));
  return list;
}

function action(label, onClick) {
  return Object.assign(element('button', label), { onclick: onClick });
}
