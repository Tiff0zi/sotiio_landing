
(() => {
  const root = document.querySelector('.story-page .uc-cases');
  if (!root) return;
  const page = root.closest('.story-page');
  const sections = [...root.querySelectorAll('.uc-case')];
  const figures = sections.map(section => section.querySelector('.uc-scene'));
  const origins = figures.map(figure => figure.parentElement);
  const media = matchMedia('(min-width: 1000px) and (min-height: 720px)');
  const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
  let motions = [];
  let reader, steps, stage, frames = [], active = -1, pending = false;
  function stopMotion() {
    motions.forEach(animation => animation.cancel());
    motions = [];
    frames.forEach(frame => frame.classList.remove('is-leaving'));
  }
  function select(index) {
    if (index === active) return;
    const previous = active;
    const outgoing = frames[previous];
    const outgoingStyle = outgoing ? getComputedStyle(outgoing) : null;
    const from = outgoingStyle ? {opacity: outgoingStyle.opacity, transform: outgoingStyle.transform} : null;
    stopMotion();
    active = index;
    page.dataset.scene = sections[index].id;
    sections.forEach((section, i) => section.classList.toggle('is-current', i === index));
    frames.forEach((frame, i) => {
      frame.classList.toggle('is-current', i === index);
      frame.setAttribute('aria-hidden', String(i !== index));
    });
    root.querySelectorAll('.uc-path').forEach(link => {
      if (link.hash === '#' + sections[index].id) link.setAttribute('aria-current', 'step');
      else link.removeAttribute('aria-current');
    });
    if (stage) stage.dataset.active = sections[index].id;
    const incoming = frames[index];
    if (!incoming || previous < 0 || reducedMotion.matches) return;
    const direction = index > previous ? 1 : -1;
    if (outgoing) {
      outgoing.classList.add('is-leaving');
      const exit = outgoing.animate([
        from,
        {opacity:0,transform:`translate3d(${-direction * 58}px,0,0) scale(.985)`}
      ],{duration:400,easing:'cubic-bezier(.4,0,.6,1)'});
      exit.onfinish = () => outgoing.classList.remove('is-leaving');
      motions.push(exit);
    }
    motions.push(incoming.animate([
      {opacity:0,transform:`translate3d(${direction * 82}px,0,0) scale(.985)`},
      {opacity:1,transform:'translate3d(0,0,0) scale(1)'}
    ],{duration:680,easing:'cubic-bezier(.22,1,.36,1)'}));
  }
  function update() {
    pending = false;
    const focusLine = Math.min(innerHeight * .48, 420);
    let best = 0, distance = Infinity;
    sections.forEach((section, i) => {
      const rect = section.getBoundingClientRect();
      const candidate = Math.abs(rect.top + rect.height / 2 - focusLine);
      if (candidate < distance) { best = i; distance = candidate; }
    });
    select(best);
  }
  function schedule() {
    if (!pending) { pending = true; requestAnimationFrame(update); }
  }
  function mount() {
    if (reader) return;
    active = -1;
    reader = document.createElement('div'); reader.className = 'story-reader section-wrap';
    steps = document.createElement('div'); steps.className = 'story-steps';
    stage = document.createElement('div'); stage.className = 'story-stage';
    root.insertBefore(reader, sections[0]);
    reader.append(steps, stage);
    sections.forEach((section, index) => {
      steps.append(section);
      const frame = document.createElement('div');
      frame.className = 'story-frame uc-case';
      frame.dataset.scene = section.id;
      frame.append(figures[index]); stage.append(frame); frames.push(frame);
    });
    root.classList.add('has-reader');
    update();
  }
  function unmount() {
    if (!reader) return;
    stopMotion();
    sections.forEach((section, i) => {
      origins[i].append(figures[i]);
      root.insertBefore(section, reader);
      section.classList.remove('is-current');
    });
    reader.remove(); reader = null; stage = null; frames = []; active = -1;
    root.classList.remove('has-reader');
    root.querySelectorAll('.uc-path').forEach(link => link.removeAttribute('aria-current'));
  }
  const refresh = () => { media.matches ? mount() : unmount(); schedule(); };
  media.addEventListener('change', refresh);
  reducedMotion.addEventListener('change', stopMotion);
  addEventListener('scroll', schedule, {passive: true});
  addEventListener('resize', schedule, {passive: true});
  addEventListener('hashchange', schedule);
  refresh();
})();


// The library artwork starts with its filters open; only its overlay is interactive.
(() => {
 const catalog=document.querySelector('.ui-catalog-panel');if(!catalog)return;
 const toggle=catalog.querySelector('.catalog-filter-toggle');
 const panel=catalog.querySelector('.catalog-filter-popover');
 const close=catalog.querySelector('.catalog-filter-close');
 function show(open){panel.hidden=!open;toggle.setAttribute('aria-expanded',String(open));toggle.classList.toggle('is-active',open);}
 toggle.addEventListener('click',()=>show(panel.hidden));
 close.addEventListener('click',()=>{show(false);toggle.focus();});
 catalog.addEventListener('keydown',e=>{if(e.key==='Escape'&&!panel.hidden){show(false);toggle.focus();}});
})();
