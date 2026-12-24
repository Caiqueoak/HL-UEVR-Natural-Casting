// The gesture list, grouped as in the generated index.
export function renderLibrary(container, gestures, selectedId, onSelect) {
  const groups = Map.groupBy(gestures, gesture => gesture.group);
  container.replaceChildren(...[...groups].flatMap(([name, items]) => {
    const heading = document.createElement('h3');
    heading.textContent = name;
    return [heading, ...items.map(gesture => {
      const button = document.createElement('button');
      button.textContent = gesture.title;
      button.classList.toggle('failed', !gesture.passed);
      button.setAttribute('aria-current', String(gesture.id === selectedId));
      button.onclick = () => onSelect(gesture.id);
      return button;
    })];
  }));
}
