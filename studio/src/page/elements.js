export function element(tag, text, className) {
  const node = document.createElement(tag);
  if (text) node.textContent = text;
  if (className) node.className = className;
  return node;
}

export function definitions(rows) {
  const node = document.createElement('dl');
  for (const [term, value] of rows) node.append(element('dt', term), element('dd', value));
  return node;
}
