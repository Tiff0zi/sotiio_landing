(function () {
  'use strict';

  const copy = [
    ["headline", "Как разобраться в деталях, не теряя общей картины?", "How do you explore the details without losing the big picture?"],
    ['section', 'Почему SOTIIO?', 'Why SOTIIO?'],
    ["ordinary", "Блуждание в лабиринте знаний", "Lost in a maze of articles"],
    ["ordinary_caption", "Так выглядит обычная работа со знаниями или изучение любой предметной области — множество материалов, в которых легко заблудиться и потеряться.", "Whether you’re working with what you know or exploring a new field, it’s easy to lose your way in a maze of articles, documents and links."],
    ["mindmap", "Бесконечный скроллинг карты", "Endless scrolling across the map"],
    ["mindmap_caption", "Работа с интеллектуальными картами при большом массиве информации превращается в поиск «иголки в стоге сена» без возможности обратиться к самим знаниям.", "On a large mind map, finding what you need is like looking for a needle in a haystack. Even when you find the right topic, the content is still out of reach."],
    ["sotiio", "SOTIIO — карта и база знаний", "SOTIIO combines a map and a wiki"],
    ["sotiio_caption", "SOTIIO объединяет работу со знаниями и даёт компактную визуальную карту, чтобы не потеряться в большом объёме данных и держать всё перед глазами.", "SOTIIO brings your knowledge together on a compact visual map. You can explore a wealth of information without losing sight of the big picture."],
    ['play', 'Воспроизвести видео', 'Play video'],
    ['pause', 'Приостановить видео', 'Pause video']
  ];
  if (Array.isArray(window.SOTIIO_I18N)) {
    window.SOTIIO_I18N.push(...copy.map(([key, ru, en]) => ({
      key: 'landing.knowledge_videos.' + key,
      file: 'index.html',
      page: 'landing',
      text: [{lang: 'Russian', value: ru}, {lang: 'English', value: en}]
    })));
  }

  // The native poster no longer covers a missing video surface after playback.
  function keepPoster(video, wasPausedByUser) {
    if (!video.poster) return;
    const still = new Image();
    still.alt = '';
    still.className = 'knowledge-video-still';
    still.src = video.poster;
    video.before(still);

    let frameId = null;
    let startedAt = 0;
    function cancelReveal() {
      if (frameId !== null) video.cancelVideoFrameCallback(frameId);
      frameId = null;
      video.removeEventListener('timeupdate', onProgress);
    }

    function reveal() {
      cancelReveal();
      still.classList.remove('is-restoring');
    }

    function onProgress() {
      // Fallback for missing frame callbacks. Ignore queued pause/seek events.
      if (video.paused || video.seeking || video.readyState < 2) return;
      if (Math.abs(video.currentTime - startedAt) >= 0.1) reveal();
    }

    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) return;
      cancelReveal();
      if (!wasPausedByUser() && video.hasAttribute('src')) {
        still.classList.add('is-restoring');
      }
    });

    video.addEventListener('playing', () => {
      if (document.hidden || video.paused || !still.classList.contains('is-restoring')) return;
      cancelReveal();
      startedAt = video.currentTime;
      if (video.requestVideoFrameCallback) frameId = video.requestVideoFrameCallback(reveal);
      video.addEventListener('timeupdate', onProgress);
    });
    video.addEventListener('pause', () => {
      if (wasPausedByUser()) reveal();
    });
  }

  function init() {
    const section = document.getElementById('knowledge-videos');
    const navLink = document.querySelector('.nav-why');
    if (section && navLink && 'IntersectionObserver' in window) {
      const sectionObserver = new IntersectionObserver(([entry]) => {
        if (entry.isIntersecting) navLink.setAttribute('aria-current', 'location');
        else navLink.removeAttribute('aria-current');
      }, {rootMargin: '-120px 0px -40% 0px'});
      sectionObserver.observe(section);
    }

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
    const mobile = window.matchMedia('(max-width: 760px)');
    const connection = navigator.connection;

    document.querySelectorAll('[data-knowledge-video]').forEach(video => {
      const button = video.parentElement.querySelector('.knowledge-video-toggle');
      if (!button) return;
      let visible = false;
      let userPaused = false;
      let explicitPlay = false;
      video.muted = true;
      keepPoster(video, () => userPaused);

      function updateButton() {
        const key = video.paused ? 'play' : 'pause';
        const fallback = video.paused ? 'Воспроизвести видео' : 'Приостановить видео';
        button.dataset.playing = String(!video.paused);
        button.setAttribute('aria-label', window.SotiioLandingI18n?.t('landing.knowledge_videos.' + key, fallback) || fallback);
      }

      function loadVideo() {
        if (video.hasAttribute('src')) return;
        // Keep both sources out of the network until the video is needed.
        video.src = (mobile.matches || connection?.saveData) && video.dataset.mobileSrc
          ? video.dataset.mobileSrc : video.dataset.src;
        video.load();
      }

      function playVideo() {
        loadVideo();
        const playback = video.play();
        if (playback) playback.catch(updateButton);
      }

      function syncPlayback() {
        const automatic = !reducedMotion.matches && !connection?.saveData;
        if (document.hidden || !visible || userPaused || (!automatic && !explicitPlay)) {
          video.pause();
        } else {
          playVideo();
        }
        updateButton();
      }

      button.hidden = false;
      button.addEventListener('click', () => {
        if (video.paused) {
          userPaused = false;
          explicitPlay = true;
          playVideo();
        } else {
          userPaused = true;
          explicitPlay = false;
          video.pause();
        }
      });
      video.addEventListener('play', updateButton);
      video.addEventListener('pause', updateButton);
      document.addEventListener('visibilitychange', syncPlayback);
      reducedMotion.addEventListener('change', () => {
        explicitPlay = false;
        syncPlayback();
      });
      connection?.addEventListener('change', syncPlayback);

      if ('IntersectionObserver' in window) {
        const observer = new IntersectionObserver(entries => {
          visible = entries[0].isIntersecting && entries[0].intersectionRatio >= .15;
          syncPlayback();
        }, {threshold: [0, .15]});
        observer.observe(video);
      }
      // Without IntersectionObserver, keep the poster until an explicit play.
      updateButton();
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();

// Keep the background boundary halfway down the row even when the title wraps.
(function () {
  const section = document.getElementById('knowledge-videos');
  const first = section?.querySelector('.knowledge-video-frame');
  if (!first) return;
  function align() {
    if (window.matchMedia('(max-width:760px)').matches) {
      section.style.removeProperty('--upper-height');
      return;
    }
    const frame = first.getBoundingClientRect();
    const y = frame.top - section.getBoundingClientRect().top + frame.height * .53;
    section.style.setProperty('--upper-height', Math.round(y) + 'px');
  }
  if ('ResizeObserver' in window) new ResizeObserver(align).observe(section);
  window.addEventListener('resize', align);
  document.addEventListener('DOMContentLoaded', align);
  document.fonts?.ready.then(align);
  align();
})();
