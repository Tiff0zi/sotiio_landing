/* Size each illustration against its own authored canvas. */
(() => {
  const scenes = document.querySelectorAll('.uc-cases .uc-scene');
  function fit(scene) {
    const canvas = scene.querySelector('.uc-artboard');
    if (!canvas) return;
    scene.style.setProperty('--scene-scale',
      String(scene.getBoundingClientRect().width / canvas.offsetWidth));
  }
  scenes.forEach(fit);
  window.addEventListener('resize', () => scenes.forEach(fit), { passive: true });
  if ('ResizeObserver' in window) {
    const observer = new ResizeObserver(entries => entries.forEach(entry => fit(entry.target)));
    scenes.forEach(scene => observer.observe(scene));
  }
})();
