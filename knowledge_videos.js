(function () {
  'use strict';

  const copy = [
    ['section', 'Почему SOTIIO?', 'Why SOTIIO?'],
    ['ordinary', 'Работа со знаниями', 'Working with knowledge'],
    ['ordinary_caption', 'Бесконечный серфинг в лабиринте знаний', 'Endless browsing through a maze of knowledge'],
    ['mindmap', 'Работа с картами', 'Working with maps'],
    ['mindmap_caption', 'Видишь связи, но за деталями приходится идти в другое место', 'You can see the connections, but the details are somewhere else'],
    ['sotiio', 'Sotiio = Знания + Карта', 'Sotiio = Knowledge + Map'],
    ['sotiio_caption', 'Вся область знаний перед глазами. Содержание — внутри каждого элемента', 'See the whole field of knowledge. Explore the content inside each element'],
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
