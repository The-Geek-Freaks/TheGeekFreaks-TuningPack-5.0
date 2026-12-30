// Only old templates need to move the release block from the footer.
(() => {
  'use strict';
  const shell = document.querySelector('.tgf5-shell');
  const archive = document.getElementById('pakete');
  if (!shell || !archive || shell.closest('main')) return;
  archive.before(shell);
  const old = document.querySelector('.phero a[href="#pakete"]');
  if (old) {
    old.href = '#tgf5-release';
    old.textContent = 'Tuning Pack 5.0 herunterladen';
  }
  if (location.hash === '#tgf5-release') {
    requestAnimationFrame(() => document.getElementById('tgf5-release')?.scrollIntoView());
  }
})();
