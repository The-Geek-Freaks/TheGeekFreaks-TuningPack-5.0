(() => {
  'use strict';
  const packages = document.getElementById('pakete');
  if (!packages || document.getElementById('tgf5-release')) return;
  const release = 'https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0';
  const download = 'https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/';
  const element = (tag, cls, text) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text) node.textContent = text;
    return node;
  };
  const link = (label, href, cls) => {
    const a = element('a', cls, label);
    a.href = href;
    return a;
  };
  const section = element('section', 'tgf5-release');
  section.id = 'tgf5-release';
  section.setAttribute('aria-labelledby', 'tgf5-release-title');
  const copy = element('div', 'tgf5-release__copy');
  copy.append(element('p', 'tgf5-release__eyebrow', 'DAS TUNING PACK · VERSION 5.0'));
  const title = element('h2', 'tgf5-release__title', 'Dein Windows. Deine Einstellungen.');
  title.id = 'tgf5-release-title';
  copy.append(title, element('p', 'tgf5-release__intro', 'Tweaks, Diagnose und Werkzeuge für Windows in einer Oberfläche. Entdecke die neue Version und entscheide selbst, was du ändern möchtest.'));
  const actions = element('div', 'tgf5-release__actions');
  actions.append(link('EXE herunterladen', download + 'TGF-Tuning-Pack-5.0.exe', 'tgf5-release__button tgf5-release__button--primary'), link('ZIP herunterladen', download + 'TGF-Tuning-Pack-5.0.zip', 'tgf5-release__button'), link('Release auf GitHub', release, 'tgf5-release__textlink'));
  copy.append(actions, element('p', 'tgf5-release__note', 'Windows 10 / 11 · Für manche Funktionen sind Administratorrechte nötig.'));
  const mark = element('div', 'tgf5-release__mark');
  mark.setAttribute('aria-hidden', 'true');
  mark.append(element('span', '', 'TGF'), element('strong', '', '5.0'), element('span', '', 'TUNING PACK'));
  section.append(copy, mark);
  packages.before(section);
  const hero = document.querySelector('.phero .row');
  if (hero) {
    const a = link('Tuning Pack 5.0 entdecken', '#tgf5-release', 'btn tgf5-hero-link');
    hero.prepend(a);
  }
  const replacements = {
    'Ninite-Client': ['Apps verwalten', 'Apps über unterstützte Paketquellen auswählen und verwalten.'],
    'Sicherung vor jedem Eingriff': ['Änderungen nachvollziehen', 'Für unterstützte Änderungen stehen Sicherung und Rücknahme zur Verfügung.'],
    'Schutz als DLC': ['Diagnose und Werkzeuge', 'Werkzeuge und Hinweise helfen bei der Analyse deines Systems.']
  };
  document.querySelectorAll('main h3').forEach((heading) => {
    const item = replacements[heading.textContent.trim()];
    const paragraph = heading.parentElement && heading.parentElement.querySelector('p');
    if (item && paragraph) { heading.textContent = item[0]; paragraph.textContent = item[1]; }
  });
  document.querySelectorAll('main details.faq').forEach((details) => {
    const summary = details.querySelector('summary');
    const paragraph = details.querySelector('p');
    if (!summary || !paragraph) return;
    if (summary.textContent.trim() === 'Was macht das Tuning Pack?') paragraph.textContent = 'Es bündelt Tweaks, Diagnose und Werkzeuge für Windows in einer grafischen Oberfläche.';
    if (summary.textContent.trim() === 'Legt das Tuning Pack eine Sicherung an?') paragraph.textContent = 'Für unterstützte Änderungen stehen Sicherung und Rücknahme zur Verfügung. Prüfe die Hinweise vor jeder Änderung und sichere wichtige Daten separat.';
  });
})();
