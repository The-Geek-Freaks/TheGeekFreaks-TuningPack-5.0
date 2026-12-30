(() => {
  'use strict';
  const packages = document.getElementById('pakete');
  const shell = document.querySelector('.tgf5-shell');
  if (!shell || !packages) return;
  packages.before(shell);
  const hero = document.querySelector('.phero .row');
  if (hero && !hero.querySelector('.tgf5-hero-link')) {
    const a = document.createElement('a');
    a.href = '#tgf5-release';
    a.textContent = 'Tuning Pack 5.0 entdecken';
    a.className = 'btn tgf5-hero-link';
    const old = hero.querySelector('a[href="#pakete"]');
    if (old && old.textContent.trim() === 'Tuning Pack laden') old.textContent = 'Weitere Versionen';
    hero.prepend(a);
  }
  if (location.hash === '#tgf5-release') {
    requestAnimationFrame(() => document.getElementById('tgf5-release')?.scrollIntoView());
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
