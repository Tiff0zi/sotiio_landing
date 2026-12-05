/* Isolated illustration sizing. No viewer state, network calls or demo controls. */
(() => {
  const scenes = document.querySelectorAll('.uc-cases .uc-scene');
  function fit(scene) {
    const width = scene.getBoundingClientRect().width;
    scene.style.setProperty('--scene-scale', String(width / 620));
  }
  scenes.forEach(fit);
  if ('ResizeObserver' in window) {
    const observer = new ResizeObserver(entries => entries.forEach(entry => fit(entry.target)));
    scenes.forEach(scene => observer.observe(scene));
  } else {
    window.addEventListener('resize', () => scenes.forEach(fit), {passive: true});
  }
})();
