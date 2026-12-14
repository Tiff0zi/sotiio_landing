function initializeGuestViewer() {
  'use strict';
  // A denied viewer may return to the landing inside its iframe; never nest another viewer.
  if (window.parent !== window) return;
  const section = document.getElementById('live-map');
  const mount = document.getElementById('guest-viewer-mount');
  const placeholder = document.getElementById('guest-viewer-placeholder');
  const heading = document.getElementById('guest-viewer-heading');
  const message = document.getElementById('guest-viewer-message');
  const retry = document.getElementById('guest-viewer-retry');
  const siteLink = document.getElementById('guest-viewer-site');
  if (!section || !mount || !placeholder) return;

  // Use the language already resolved by i18n_landing.js. The section remains
  // the original, standalone demo unless the page specifies a localised map.
  const language = window.SotiioLandingI18n?.lang || document.documentElement.lang;
  const alternative = /^en/i.test(language) && section.querySelector('template[data-demo-lang="en"]');
  const englishDemo = Boolean(alternative?.dataset?.demoMapId);
  const profile = englishDemo ? alternative.dataset : section.dataset;

  // The guest demo uses the app realm, including on space landing pages.
  const viewerAddress = new URL('https://app.sotiio.com/viewer.html');
  viewerAddress.searchParams.set('map_id', profile.demoMapId || '');
  const VIEWER_URL = viewerAddress.href;
  // Масштаб только встроенного iframe; viewer.html и pixi.html не меняются.
  // Здесь можно настроить оба варианта или отключить автоопределение.
  const VIEWER_AUTO_SCALE = true;       // false — всегда использовать VIEWER_SCALE.
  const VIEWER_SCALE = 0.8;             // Фиксированный масштаб при AUTO_SCALE = false.
  const VIEWER_SCALE_HIGH_DPI = 0.8;    // Высокая плотность: 80%.
  const VIEWER_SCALE_STANDARD = 1;      // Обычный экран: 100%.
  const VIEWER_HIGH_DPI_FROM = 1.75;    // DPR — с учётом масштаба ОС и браузера.
  function getViewerScale() {
    const configured = VIEWER_AUTO_SCALE
      ? ((window.devicePixelRatio || 1) >= VIEWER_HIGH_DPI_FROM ? VIEWER_SCALE_HIGH_DPI : VIEWER_SCALE_STANDARD)
      : VIEWER_SCALE;
    return Number.isFinite(configured) && configured > 0 ? configured : 1;
  }
  let viewerScale = getViewerScale();
  const VIEWER_DEMO = true; // false — отключить автодемонстрацию для всех карт лендинга.
  const t = (key, fallback) => window.SotiioLandingI18n?.t(key, fallback) || fallback;
  let state = 'idle';
  let frameTimer = null;

  let demoFrame = null;
  let demoVisible = false;
  let layoutRequest = 0;
  const panel = section.querySelector('.live-map-window');

  const controls = panel.querySelector('.tour-controls');
  if (!controls) return;
  const tourButton = controls.querySelector('button'), tourNotice = controls.querySelector('.tour-notice');
  const tourLabel = controls.querySelector('.tour-button-label');
  const tourCaption = controls.querySelector('.tour-caption');
  const fullscreenButton = document.getElementById('live-map-fullscreen');
  function updateFullscreenControl() {
    const expanded = document.fullscreenElement === panel;
    const en = /^en/i.test(window.SotiioLandingI18n?.lang || document.documentElement.lang || '');
    const label = expanded ? (en ? 'Exit full screen' : 'Выйти из полноэкранного режима') :
      t('landing.demo.live.fullscreen', en ? 'Expand the map' : 'Развернуть карту');
    fullscreenButton.setAttribute('aria-label', label);
    fullscreenButton.setAttribute('aria-pressed', String(expanded));
    fullscreenButton.title = label;
  }
  document.addEventListener('fullscreenchange', updateFullscreenControl);
  updateFullscreenControl();
  let lastTour = null;
  let manualRequested = false;
  let replayRequested = false;
  const sendControl = action => demoFrame?.contentWindow?.postMessage({type:'sotiio:demo:control',action}, viewerAddress.origin);
  function flushReplayRequest() {
    if (!replayRequested || !lastTour?.ready || !demoVisible) return;
    replayRequested = false;
    // The viewer ignores replay while already running. Always send the user's
    // request so a fast stop → replay also works before the stop status arrives.
    sendControl('replay');
  }
  tourButton.addEventListener('click', () => {
    if (!demoVisible && document.fullscreenElement !== panel) {
      section.scrollIntoView({block:'start', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth'});
    }
    if (controls.dataset.action === 'try') {
      // Remember an early click even before the iframe's listener exists.
      manualRequested = true;
      replayRequested = false;
      sendControl('stop');
      renderTour();
      reportDemoVisibility();
    } else {
      manualRequested = false;
      replayRequested = true;
      openViewer();
      reportDemoVisibility();
      flushReplayRequest();
      renderTour();
    }
    scheduleDemoLayout();
  });
  function renderTour(data = lastTour) {
    lastTour = data;
    const en = /^en/i.test(window.SotiioLandingI18n?.lang || document.documentElement.lang || '');
    const takeOver = !manualRequested && data?.state === 'running';
    controls.hidden = !VIEWER_DEMO || state === 'error';
    const nextState = data?.state || 'waiting';
    if (profile.demoMinHeight && nextState !== controls.dataset.state) scheduleDemoLayout();
    controls.dataset.state = nextState;
    controls.dataset.action = takeOver ? 'try' : 'replay';
    tourCaption.hidden = !takeOver;
    tourLabel.textContent = takeOver ? t('landing.demo.live.try_yourself', en ? 'Try it yourself' : 'Попробовать самому') :
      t('landing.hero.demo.cta', en ? 'Watch the demo' : 'Смотреть ДЕМО');
    tourButton.disabled = data?.state === 'unavailable';
    tourButton.setAttribute('aria-busy', String(replayRequested && !data?.ready));
    tourNotice.textContent = data?.notice || ''; tourNotice.hidden = !data?.notice;
    if (data?.mapTitle) {
      if (demoFrame) demoFrame.title = data.mapTitle;
    }
  }
  renderTour();

  function sizeViewerFrame(frame = demoFrame) {
    if (!frame) return;
    // Explicit unscaled dimensions keep the iframe viewport identical across browsers.
    let scale = viewerScale;
    // The player substitutes another link if its target is outside the frame.
    // Fit only tours that request a minimum viewport. Manual use keeps the usual scale.
    if (profile.demoMinWidth && profile.demoMinHeight && mount.clientWidth && mount.clientHeight) {
      if (!manualRequested && ['waiting', 'running'].includes(controls.dataset.state)) {
        scale = Math.min(scale, mount.clientWidth / profile.demoMinWidth, mount.clientHeight / profile.demoMinHeight);
      }
      frame.style.setProperty('--viewer-scale', String(scale));
    }
    const width = Math.max(1, mount.clientWidth / scale) + 'px';
    const height = Math.max(1, mount.clientHeight / scale) + 'px';
    if (frame.style.width !== width) frame.style.width = width;
    if (frame.style.height !== height) frame.style.height = height;
  }
  function reportDemoVisibility() {
    if (!VIEWER_DEMO || !demoFrame?.contentWindow) return;
    demoFrame.contentWindow.postMessage({
      type: 'sotiio:demo:visibility', externalUi: true, visible: demoVisible && !document.hidden && !manualRequested,
      lang: window.SotiioLandingI18n?.lang || document.documentElement.lang || 'ru'
    }, viewerAddress.origin);
  }
  function updateMapSurface() {
    const surface = panel.querySelector('.live-map-surface');
    if (!surface || document.fullscreenElement === panel) return;
    const width = panel.clientWidth, height = panel.clientHeight;
    if (!width || !height) return;
    const viewBox = `0 0 ${width} ${height}`;
    if (surface.getAttribute('viewBox') === viewBox) return;
    const edge = 64, radius = 24, corner = 16;
    const tab = Math.min(innerWidth <= 560 ? 280 : 300, width - 64);
    const left = (width - tab) / 2, right = left + tab;
    const shoulder = Math.min(18, Math.max(0, left - corner));
    // The outline is continuous: no separate plate, seam or white corner patches.
    const path = `M ${corner} ${edge}
      H ${left - shoulder} Q ${left} ${edge} ${left} ${edge - shoulder}
      V ${radius} Q ${left} 0 ${left + radius} 0
      H ${right - radius} Q ${right} 0 ${right} ${radius}
      V ${edge - shoulder} Q ${right} ${edge} ${right + shoulder} ${edge}
      H ${width - corner} Q ${width} ${edge} ${width} ${edge + corner}
      V ${height - corner} Q ${width} ${height} ${width - corner} ${height}
      H ${corner} Q 0 ${height} 0 ${height - corner}
      V ${edge + corner} Q 0 ${edge} ${corner} ${edge} Z`;
    surface.setAttribute('viewBox', viewBox);
    surface.querySelector('path').setAttribute('d', path);
  }
  function updateDemoLayout() {
    layoutRequest = 0;
    const nextScale = getViewerScale();
    if (nextScale !== viewerScale) {
      viewerScale = nextScale;
      section.style.setProperty('--viewer-scale', String(viewerScale));
    }
    const fullscreen = document.fullscreenElement === panel;
    const header = document.querySelector('.site-header')?.getBoundingClientRect();
    const viewportTop = window.visualViewport?.offsetTop || 0;
    const viewportHeight = window.visualViewport?.height || innerHeight;
    const viewportBottom = viewportTop + viewportHeight;
    const safeTop = fullscreen ? viewportTop : Math.max(viewportTop, header?.bottom || 0);
    if (!fullscreen) document.documentElement.style.setProperty('--demo-safe-top', (safeTop + 12) + 'px');
    if (!fullscreen) {
      const chrome = panel.querySelector('.demo-topbar').getBoundingClientRect().height;
      section.style.setProperty('--live-body-height', Math.max(120, Math.min(720, viewportBottom - safeTop - chrome - 40)) + 'px');
    }
    updateMapSurface();
    sizeViewerFrame();
    const rect = panel.getBoundingClientRect();
    const visibleWidth = Math.max(0, Math.min(rect.right, innerWidth) - Math.max(rect.left, 0));
    // Small border/padding clipping must not pause a visible map.
    const visibleHeight = Math.max(0, Math.min(rect.bottom, viewportBottom) - Math.max(rect.top, safeTop));
    demoVisible = visibleHeight >= Math.min(rect.height, viewportBottom - safeTop) * (demoVisible ? .55 : .8) && visibleWidth >= rect.width * .95;
    reportDemoVisibility();
    flushReplayRequest();
  }
  function scheduleDemoLayout() {
    if (!layoutRequest) layoutRequest = requestAnimationFrame(updateDemoLayout);
  }
  window.addEventListener('message', event => {
    if (event.source !== demoFrame?.contentWindow || event.origin !== viewerAddress.origin) return;
    const data = event.data;
    if (data?.type === 'sotiio:demo:status') { renderTour(data); flushReplayRequest(); return; }
    if (data?.type === 'sotiio:demo:map-ready') { finishViewerLoad(); scheduleDemoLayout(); return; }
    if (data?.type === 'sotiio:demo:map-error') { if (!lastTour?.ready) showFailure('viewer'); return; }
    if (data?.type === 'sotiio:demo:ready') {
      if (manualRequested) sendControl('stop');
      reportDemoVisibility(); return;
    }
  });
  document.addEventListener('visibilitychange', reportDemoVisibility);
  document.addEventListener('fullscreenchange', scheduleDemoLayout);
  window.addEventListener('scroll', scheduleDemoLayout, {passive:true});
  window.addEventListener('resize', scheduleDemoLayout);
  window.visualViewport?.addEventListener('resize', scheduleDemoLayout);
  window.visualViewport?.addEventListener('scroll', scheduleDemoLayout);
  if ('ResizeObserver' in window) {
    const observer = new ResizeObserver(scheduleDemoLayout);
    for (const el of [document.querySelector('.site-header'),mount]) if (el) observer.observe(el);
    window.addEventListener('pagehide', () => observer.disconnect(), {once:true});
  }
  scheduleDemoLayout();

  section.style.setProperty('--viewer-scale', String(viewerScale));
  // A display change can update DPR without changing the outer window dimensions.
  let viewerDensityQuery = null;
  function watchViewerDensity() {
    viewerDensityQuery?.removeEventListener('change', onViewerDensityChange);
    viewerDensityQuery = window.matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
    viewerDensityQuery.addEventListener('change', onViewerDensityChange);
  }
  function onViewerDensityChange() {
    watchViewerDensity();
    scheduleDemoLayout();
  }
  window.addEventListener('pageshow', onViewerDensityChange);
  watchViewerDensity();

  function showState(next, titleKey, titleFallback, messageKey, messageFallback, canRetry = false) {
    state = next;
    section.dataset.viewerState = next;
    placeholder.hidden = false;
    heading.textContent = t(titleKey, titleFallback);
    message.textContent = t(messageKey, messageFallback);
    retry.hidden = !canRetry;
    retry.disabled = !canRetry;
    siteLink.hidden = true;
    mount.setAttribute('aria-busy', String(next === 'preparing' || next === 'loading'));
  }

  function showFailure(reason = 'network') {
    clearTimeout(frameTimer);
    demoFrame = null; controls.hidden = true; lastTour = null; replayRequested = false;
    mount.replaceChildren();
    showState('error', 'landing.demo.live.error_title', 'Не удалось открыть карту',
      'landing.demo.live.error_message', 'Попробуйте ещё раз немного позже.', true);
    const en = /^en/i.test(window.SotiioLandingI18n?.lang || document.documentElement.lang || '');
    const messages = {
      session: ['Не удалось открыть демонстрацию с текущим входом. Ваш вход сохранён.', 'The demo could not use your current sign-in. Your sign-in is preserved.'],
      denied: ['Сервер не разрешил открыть демонстрацию для этого запроса.', 'The server did not allow this demo request.'],
      viewer: ['Не удалось загрузить карту. Доступ зависит от прав текущего пользователя. Можно повторить загрузку.', 'The map could not load. Access depends on the current user’s permissions. You can retry.'],
      network: ['Не удалось загрузить карту. Проверьте соединение и повторите загрузку.', 'The map could not load. Check your connection and retry.']
    };
    message.textContent = (messages[reason] || messages.network)[en ? 1 : 0];
    scheduleDemoLayout();
  }

  function finishViewerLoad() {
    if (state !== 'loading' || !demoFrame) return;
    clearTimeout(frameTimer);
    state = 'loaded';
    section.dataset.viewerState = state;
    mount.setAttribute('aria-busy', 'false');
    placeholder.hidden = true;
    reportDemoVisibility();
  }

  function attachViewer() {
    showState('loading', 'landing.demo.live.loading_title', 'Открываем карту',
      'landing.demo.live.loading_message', 'Загружаем интерактивную карту.');
    const frame = document.createElement('iframe');
    frame.id = 'guest-viewer';
    frame.className = 'guest-demo-frame';
    frame.title = t('landing.demo.live.current_title', 'Интерактивная карта');
    frame.setAttribute('allow', 'fullscreen; clipboard-write');
    frame.setAttribute('allowfullscreen', '');
    frame.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
    frame.setAttribute('sandbox', 'allow-scripts allow-same-origin allow-forms allow-modals allow-downloads allow-popups allow-popups-to-escape-sandbox');
    frame.addEventListener('load', () => {
      // The viewer owns its loading/access UI. A missing/disabled optional tour
      // must never keep a healthy viewer hidden behind the landing placeholder.
      finishViewerLoad();
      reportDemoVisibility();
      // Restore the independent viewer: it owns loading, session and map access checks.
    }, {once: true});
    frame.addEventListener('error', () => showFailure(), {once: true});
    frameTimer = setTimeout(showFailure, 90000);
    const viewerUrl = new URL(VIEWER_URL);
    if (VIEWER_DEMO) {
      viewerUrl.searchParams.set('landing_demo', '1');
      if (englishDemo) viewerUrl.searchParams.set('demo_lang', 'en');
      if (profile.demoNodeId) viewerUrl.searchParams.set('demo_node', profile.demoNodeId);
      if (profile.demoRelationId) viewerUrl.searchParams.set('demo_relation', profile.demoRelationId);
      if (profile.demoSearchNames) viewerUrl.searchParams.set('demo_search_names', profile.demoSearchNames);
      if (profile.demoSearchMeta) viewerUrl.searchParams.set('demo_search_meta', profile.demoSearchMeta);
    }
    frame.src = viewerUrl.href;
    demoFrame = frame;
    sizeViewerFrame(frame);
    mount.replaceChildren(frame);
  }

  function prepareViewerSession(signal) {
    return new Promise((resolve, reject) => {
      const frame = document.createElement('iframe');
      frame.hidden = true;
      frame.tabIndex = -1;
      frame.setAttribute('aria-hidden', 'true');
      frame.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      frame.setAttribute('sandbox', 'allow-scripts allow-same-origin');
      const cleanup = () => {
        window.removeEventListener('message', receive);
        signal.removeEventListener('abort', abort);
        frame.remove();
      };
      const fail = () => { cleanup(); reject(new Error('Demo session unavailable')); };
      const abort = fail;
      const receive = event => {
        if (event.source !== frame.contentWindow || event.origin !== viewerAddress.origin) return;
        const data = event.data;
        if (data?.type !== 'sotiio:demo:session' || typeof data.ok !== 'boolean') return;
        cleanup();
        resolve({ok: data.ok, reason: ['session', 'denied', 'network'].includes(data.reason) ? data.reason : 'network'});
      };
      window.addEventListener('message', receive);
      signal.addEventListener('abort', abort, {once: true});
      frame.addEventListener('error', fail, {once: true});
      if (signal.aborted) { abort(); return; }
      // Run guest preparation at the viewer origin, regardless of the landing hostname.
      const sessionUrl = new URL('viewer_demo_session.html', viewerAddress);
      if (englishDemo) sessionUrl.searchParams.set('demo_lang', 'en');
      frame.src = sessionUrl.href;
      document.body.appendChild(frame);
    });
  }

  async function openViewer() {
    if (state === 'preparing' || state === 'loading' || state === 'loaded') return;
    showState('preparing', 'landing.demo.live.preparing_title', 'Готовим карту к просмотру',
      'landing.demo.live.preparing_message', 'Регистрация для демонстрации не нужна.');
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 75000);
    try {
      const result = await prepareViewerSession(controller.signal);
      if (!result.ok) { showFailure(result.reason); return; }
      attachViewer();
    } catch (_) {
      showFailure();
    } finally {
      clearTimeout(timeout);
    }
  }

  retry.addEventListener('click', openViewer);
  document.getElementById('live-map-fullscreen')?.addEventListener('click', async () => {
    try {
      if (document.fullscreenElement) await document.exitFullscreen();
      else if (panel.requestFullscreen) await panel.requestFullscreen();
      else panel.scrollIntoView({block: 'center'});
    } catch (_) { panel.scrollIntoView({block: 'center'}); }
  });
  // Load immediately; only the optional walkthrough waits until the block is in view.
  openViewer();
}
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', initializeGuestViewer, {once: true});
} else {
  initializeGuestViewer();
}
