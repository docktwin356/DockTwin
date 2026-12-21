const legacyPage = new Map([["#app", "app"], ["#install", "install"], ["#installieren", "install"], ["#questions", "faq"], ["#fragen", "faq"]]).get(location.hash);
if (legacyPage && document.querySelector(".stage")) location.replace(legacyPage + ".html");

// The two screens at the top of the page: one list of apps, two docks.
// Nothing here talks to a server.
(() => {
  const de = document.documentElement.lang === 'de';
  const T = de ? {
    apps: ['Dateien', 'Web', 'Mail', 'Fotos', 'Musik', 'Notizen', 'Kalender'], trash: 'Papierkorb',
    on: 'Tippe auf ein Symbol, oder zieh eins aus einem der beiden Docks heraus.',
    off: 'Ohne DockTwin gibt es nur ein Dock. Am unteren Rand des anderen Bildschirms springt es hinüber.', move: 'Dock verschieben',
    removed: n => `${n} ist aus beiden Docks weg.`, removed1: n => `${n} ist aus dem Dock weg.`, undo: 'Zurücklegen',
    drop: 'Entfernen', close: n => `${n} schließen`, dock: ['Dock auf dem Monitor', 'Dock auf dem MacBook'],
    copied: 'Kopiert', failed: 'Bitte markieren und kopieren'
  } : {
    apps: ['Files', 'Web', 'Mail', 'Photos', 'Music', 'Notes', 'Calendar'], trash: 'Trash',
    on: 'Tap an icon, or drag one out of either Dock.',
    off: 'Without DockTwin there is one Dock. Touch the bottom edge of the other screen and it jumps over.', move: 'Move the Dock',
    removed: n => `${n} is gone from both Docks.`, removed1: n => `${n} is gone from the Dock.`, undo: 'Put it back',
    drop: 'Remove', close: n => `Close ${n}`, dock: ['Dock on the monitor', 'Dock on the MacBook'],
    copied: 'Copied', failed: 'Select and copy it'
  };

  for (const b of document.querySelectorAll('[data-copy]')) {
    const label = b.textContent;
    b.addEventListener('click', async () => {
      try { await navigator.clipboard.writeText(b.previousElementSibling.textContent.trim()); b.textContent = T.copied; }
      catch { b.textContent = T.failed; }
      setTimeout(() => { b.textContent = label; }, 1800);
    });
  }

  const video = document.querySelector('.real video');
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (video && calm) { video.autoplay = false; video.pause(); }

  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  const stage = document.querySelector('.stage');
  const header = document.querySelector('.top');
  const menu = header.querySelector('.menu');
  const sections = header.querySelector('nav');
  const compact = matchMedia('(max-width: 700px)');
  function setMenu(expanded) {
    menu.hidden = !compact.matches;
    menu.setAttribute('aria-expanded', String(expanded));
    sections.hidden = compact.matches && !expanded;
  }
  setMenu(false);
  compact.addEventListener('change', () => setMenu(false));
  menu.addEventListener('click', () => setMenu(sections.hidden));
  document.addEventListener('click', e => {
    if (!header.contains(e.target)) setMenu(false);
  });
  header.addEventListener('focusout', e => {
    if (e.relatedTarget && !header.contains(e.relatedTarget)) setMenu(false);
  });
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape' && compact.matches && !sections.hidden) {
      setMenu(false);
      menu.focus();
    }
  });
  const intro = document.querySelector('.intro');
  const illustration = document.querySelector('.twins');
  const sequence = document.querySelector('.sequence');
  const story = document.querySelector('.story');
  const monitor = stage?.querySelector('.monitor');
  const segment = (progress, from, to) => ease(clamp((progress - from) / (to - from)));
  const chapters = [...document.querySelectorAll('.steps li, .what dt')];
  const reveals = [...document.querySelectorAll(
    '.try, .device, .controls, .steps li, .reels > a, .what dt, .what dd, details, main > .get, footer .slab'
  )];

  const clamp = n => Math.min(1, Math.max(0, n));
  const ease = n => n * n * (3 - 2 * n);
  const items = reveals.map(el => ({
    el, chapter: chapters.includes(el), device: el.classList.contains('device')
  }));
  let layout, frame = 0, lastTime = 0, visualY = 0;

  // Read layout only when its dimensions change. offsetTop ignores reveal transforms.
  function measure() {
    const height = innerHeight;
    const storyHeight = story?.offsetHeight || 0;
    const pin = !motion.matches && storyHeight + 124 < height;
    const pinTop = Math.max(90, (height - storyHeight) / 2);
    if (sequence) {
      sequence.classList.toggle('pinned', pin);
      sequence.style.setProperty('--pin-top', pinTop + 'px');
    }
    for (const item of items) {
      let top = item.el.offsetTop;
      for (let parent = item.el.offsetParent; parent; parent = parent.offsetParent) {
        top += parent.offsetTop + parent.clientTop;
      }
      item.top = top;
      item.range = Math.min(height * .34, item.device ? 320 : 180);
    }
    const start = height - Math.min(75, storyHeight * .12);
    const end = pin ? pinTop - height * .64 : Math.min(105, height - storyHeight * .75);
    return {
      height, max: Math.max(0, document.documentElement.scrollHeight - height),
      introHeight: intro?.offsetHeight || 1,
      sceneStart: sequence ? sequence.getBoundingClientRect().top + scrollY - start : 0,
      sceneLength: Math.max(1, start - end),
      mirrorStart: stage ? stage.getBoundingClientRect().top + scrollY + monitor.offsetHeight - height : 0
    };
  }

  function write(el, key, value) {
    const next = String(Math.round(value * 10000) / 10000);
    if (el.style.getPropertyValue(key) !== next) el.style.setProperty(key, next);
  }

  function paintScroll(now) {
    frame = 0;
    const reset = !layout;
    if (reset) layout = measure();
    const {height, max, introHeight, sceneStart, sceneLength, mirrorStart} = layout;
    const y = Math.max(0, Math.min(max, scrollY));
    const still = motion.matches;
    // Smooth only the artwork. Native scrolling, focus and the progress line stay direct.
    const delta = y - visualY;
    if (reset || still || Math.abs(delta) > height * .75 || Math.abs(delta) < .25) {
      visualY = y;
    } else {
      const elapsed = lastTime ? Math.min(48, now - lastTime) : 16;
      visualY += delta * (1 - Math.exp(-elapsed / 46));
      queueScroll();
    }
    lastTime = frame ? now : 0;
    write(header, '--read', max ? y / max : 0);
    if (intro) write(intro, '--travel', still ? 0 : ease(clamp(visualY / introHeight)));
    if (illustration) {
      const progress = still ? 1 : clamp((visualY - sceneStart) / sceneLength);
      const swap = segment(progress, .30, .71);
      write(illustration, '--spread', segment(progress, 0, .35));
      write(illustration, '--swap', swap);
      write(illustration, '--arc', Math.sin(swap * Math.PI));
      write(illustration, '--badge', segment(progress, .69, .94));
      write(story, '--ordered', segment(progress, .25, .48));
      write(story, '--notified', segment(progress, .66, .84));
      write(stage, '--mirror', still ? 1 : segment(visualY - mirrorStart, -75, Math.min(165, height * .2)));
    }
    for (const {el, top, range, chapter, device} of items) {
      const distance = height + (device ? visualY : y) - top;
      write(el, '--arrival', still ? 1 : ease(clamp(distance / range)));
      if (chapter) write(el, '--chapter', segment(distance - height * .36, -50, 90));
    }
  }
  function queueScroll() {
    if (!frame) frame = requestAnimationFrame(paintScroll);
  }
  function invalidate() {
    layout = null;
    queueScroll();
  }
  addEventListener('scroll', queueScroll, {passive: true});
  addEventListener('resize', invalidate);
  addEventListener('pageshow', invalidate);
  motion.addEventListener('change', invalidate);
  document.addEventListener('toggle', invalidate, true);
  if ('ResizeObserver' in window) {
    const observer = new ResizeObserver(invalidate);
    for (const el of [document.body, intro, stage, story]) if (el) observer.observe(el);
  }
  paintScroll(performance.now());
  if (!stage) return;

  const tile = c => `<rect width="64" height="64" rx="14.5" fill="${c}"/><rect width="64" height="64" rx="14.5" fill="url(#sheen)"/>`;
  const art = [
    ['#3b82f0', '<path d="M13 22a4 4 0 0 1 4-4h9l5 5h16a4 4 0 0 1 4 4v17a4 4 0 0 1-4 4H17a4 4 0 0 1-4-4z" fill="#fff"/><path d="M13 30h38" stroke="#3b82f0" stroke-width="2.5"/>'],
    ['#12a5b5', '<g fill="none" stroke="#fff" stroke-width="3.4"><circle cx="32" cy="32" r="18"/><ellipse cx="32" cy="32" rx="8" ry="18"/><path d="M14 32h36"/></g>'],
    ['#f2695c', '<rect x="12" y="18" width="40" height="28" rx="5" fill="#fff"/><path d="m14 22 18 14 18-14" fill="none" stroke="#f2695c" stroke-width="3.4" stroke-linejoin="round"/>'],
    ['#8b5cf0', '<path d="M12 47 26 27l10 13 6-7 10 14z" fill="#fff" stroke="#fff" stroke-width="3" stroke-linejoin="round"/><circle cx="43" cy="21" r="5.5" fill="#ffe07a"/>'],
    ['#e44c8f', '<g fill="#fff"><path d="M25 18 48 13v7l-23 5z"/><path d="M24 18h4v26h-4zM44 14h4v25h-4z"/><ellipse cx="21.500" cy="45" rx="7" ry="5.500"/><ellipse cx="41.500" cy="40" rx="7" ry="5.500"/></g>'],
    ['#f4b92e', '<rect x="15" y="13" width="34" height="38" rx="5" fill="#fff"/><path d="M22 24h20M22 32h20M22 40h12" stroke="#d1991a" stroke-width="3.200" stroke-linecap="round"/>'],
    ['#2ea866', '<rect x="13" y="15" width="38" height="36" rx="6" fill="#fff"/><path d="M13 21a6 6 0 0 1 6-6h26a6 6 0 0 1 6 6v5H13z" fill="#14663b"/><g fill="#2ea866"><circle cx="23" cy="34" r="3"/><circle cx="32" cy="34" r="3"/><circle cx="41" cy="34" r="3"/><circle cx="23" cy="43" r="3"/><circle cx="32" cy="43" r="3"/></g>']
  ];
  const APPS = art.map(([c, g], i) => ({ id: 'a' + i, name: T.apps[i], color: c, svg: `<svg viewBox="0 0 64 64" aria-hidden="true">${tile(c)}${g}</svg>`, badge: i === 2 ? 3 : 0 }));
  const trashSVG = '<svg viewBox="0 0 64 64" aria-hidden="true"><path d="M13 14h38l-5 42a5 5 0 0 1-5 4.500H23a5 5 0 0 1-5-4.500z" fill="#fff" fill-opacity=".5" stroke="#fff" stroke-opacity=".85" stroke-width="2"/><ellipse cx="32" cy="14" rx="19.500" ry="4.500" fill="#fff" fill-opacity=".75"/><path d="m25 25 2 27M32 25v27M39 25l-2 27" stroke="#fff" stroke-opacity=".7" stroke-width="2"/></svg>';

  document.body.insertAdjacentHTML('afterbegin', '<svg width="0" height="0" style="position:absolute" aria-hidden="true"><linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".28"/><stop offset=".55" stop-color="#fff" stop-opacity="0"/></linearGradient></svg>');

  // The illustration uses the same icons as the interactive screens.
  const twins = document.querySelector('.twins');
  for (const layer of twins.children) {
    layer.innerHTML = APPS.slice(0, 5).map(a => a.svg).join('');
  }


  let list = APPS.map(a => a.id);          // what is in the Dock, for both screens
  const open = new Map();                  // app id -> screen index
  let twin = true, home = 1, undo = null; // home: where the only Dock sits while DockTwin is off
  const app = id => APPS.find(a => a.id === id);
  const screens = [...stage.querySelectorAll('.screen')];
  const toggle = document.querySelector('.switch');
  const hint = document.querySelector('.hint');

  const docks = screens.map((scr, n) => {
    const d = document.createElement('div');
    d.className = 'dock';
    d.setAttribute('role', 'group');
    d.setAttribute('aria-label', T.dock[n]);
    d.innerHTML = `<span class="rule"></span><button class="app" type="button" data-trash>${trashSVG}<span class="name">${T.trash}</span></button>`;
    scr.append(d);
    d.addEventListener('pointermove', e => { if (e.pointerType === 'mouse' && !drag) magnify(d, e.clientX); });
    d.addEventListener('pointerleave', () => magnify(d, null));
    return d;
  });

  function button(id, n) {
    const a = app(id), b = document.createElement('button');
    b.type = 'button'; b.className = 'app'; b.dataset.id = id;
    b.innerHTML = `${a.svg}${a.badge ? `<span class="badge" aria-hidden="true">${a.badge}</span>` : ''}<span class="name">${a.name}</span>`;
    b.addEventListener('click', e => { if (b.dataset.dragged) { delete b.dataset.dragged; e.preventDefault(); } else tap(id, n, b); });
    b.addEventListener('keydown', e => { if (e.key === 'Delete' || e.key === 'Backspace') { e.preventDefault(); remove(id); docks[n].querySelector('.app').focus(); } });
    b.addEventListener('pointerdown', e => lift(e, b, id, n));
    return b;
  }

  function render() {
    docks.forEach((d, n) => {
      const rule = d.querySelector('.rule');
      for (const b of d.querySelectorAll('[data-id]:not(.gone)')) if (!list.includes(b.dataset.id)) {
        b.classList.add('gone'); b.disabled = true; setTimeout(() => b.remove(), calm ? 0 : 300);
      }
      let next = rule;
      for (const id of [...list].reverse()) {
        let b = d.querySelector(`[data-id="${id}"]:not(.gone)`);
        if (!b) { b = button(id, n); d.insertBefore(b, next); }
        b.dataset.open = open.has(id);
        next = b;
      }
      d.hidden = !(twin || home === n);
    });
    toggle.setAttribute('aria-checked', twin);
  }

  function say(text, action, fn) {
    hint.textContent = text + ' ';
    if (!action) return;
    const b = document.createElement('button');
    b.type = 'button'; b.textContent = action; b.addEventListener('click', fn);
    hint.append(b);
  }
  const tellState = () => twin ? say(T.on) : say(T.off, T.move, () => jump(1 - home));

  function magnify(d, x) {
    const all = [...d.querySelectorAll('.app:not(.gone)')];
    if (x === null || calm) { all.forEach(b => b.style.removeProperty('--s')); return; }
    const base = parseFloat(getComputedStyle(d).height) / 1.34;
    const boxes = all.map(b => b.getBoundingClientRect());
    all.forEach((b, i) => {
      const t = Math.min(1, Math.abs(x - (boxes[i].left + boxes[i].width / 2)) / (base * 2.7));
      b.style.setProperty('--s', (1 + .55 * (Math.cos(Math.PI * t) + 1) / 2).toFixed(3));
    });
  }

  function tap(id, n, b) {
    if (open.has(id)) { closeWin(id); return; }
    open.set(id, n);
    b.classList.add('bounce');
    b.addEventListener('animationend', () => b.classList.remove('bounce'), { once: true });
    render();
    setTimeout(() => { if (open.get(id) === n) showWin(id, n); }, calm ? 0 : 420);
  }
  function showWin(id, n) {
    const a = app(id), w = document.createElement('section'), i = APPS.indexOf(a);
    w.className = 'win'; w.dataset.win = id; w.setAttribute('aria-label', a.name);
    w.style.left = 6 + (i * 13) % 42 + '%'; w.style.top = 9 + (i * 7) % 20 + '%';
    const head = document.createElement('header'), x = document.createElement('button'), body = document.createElement('div');
    x.type = 'button'; x.setAttribute('aria-label', T.close(a.name)); x.addEventListener('click', () => closeWin(id));
    head.append(x, a.name); body.style.background = a.color; w.append(head, body);
    screens[n].insertBefore(w, docks[n]);
  }
  function closeWin(id) {
    open.delete(id);
    document.querySelector(`[data-win="${id}"]`)?.remove();
    render();
  }

  function remove(id) {
    const at = list.indexOf(id);
    if (at < 0) return;
    closeWin(id);
    const before = undo ? undo : [...list];
    list.splice(at, 1);
    undo = before;
    render();
    say((twin ? T.removed : T.removed1)(app(id).name), T.undo, () => { list = undo; undo = null; render(); tellState(); });
  }

  // Dragging an icon out of the dock, like in the app
  let drag = null;
  function lift(e, b, id, n) {
    if (e.button !== 0 || !e.isPrimary) return;
    const start = { x: e.clientX, y: e.clientY };
    b.setPointerCapture(e.pointerId);
    const move = ev => {
      if (!drag) {
        if (Math.hypot(ev.clientX - start.x, ev.clientY - start.y) < 9) return;
        const g = document.createElement('div');
        g.className = 'ghost'; g.innerHTML = `${app(id).svg}<span>${T.drop}</span>`;
        document.body.append(g);
        drag = { g }; b.classList.add('lifted'); magnify(docks[n], null);
      }
      const r = docks[n].getBoundingClientRect(), t = docks[n].querySelector('[data-trash]').getBoundingClientRect();
      const overTrash = ev.clientX > t.left && ev.clientX < t.right && ev.clientY > t.top && ev.clientY < t.bottom;
      drag.out = overTrash || ev.clientY < r.top - r.height * .7 || ev.clientY > r.bottom + r.height * .7 || ev.clientX < r.left - r.height || ev.clientX > r.right + r.height;
      drag.g.classList.toggle('out', drag.out);
      drag.g.style.transform = `translate(${ev.clientX - 30}px, ${ev.clientY - 30}px)`;
    };
    const end = ev => {
      b.removeEventListener('pointermove', move); b.removeEventListener('pointerup', end); b.removeEventListener('pointercancel', end);
      if (!drag) return;
      const out = drag.out && ev.type === 'pointerup';
      drag.g.remove(); drag = null;
      b.classList.remove('lifted');
      b.dataset.dragged = '1'; setTimeout(() => { delete b.dataset.dragged; }, 0);
      if (out) remove(id);
    };
    b.addEventListener('pointermove', move); b.addEventListener('pointerup', end); b.addEventListener('pointercancel', end);
  }

  // DockTwin off: the one Dock follows the pointer to the bottom edge, like macOS does
  function jump(n) { if (twin || home === n) return; home = n; render(); tellState(); }
  screens.forEach((scr, n) => {
    const edge = e => { const r = scr.getBoundingClientRect(); if (e.clientY > r.bottom - r.height * .16) jump(n); };
    scr.addEventListener('pointermove', edge); scr.addEventListener('pointerdown', edge);
  });

  toggle.addEventListener('click', () => { twin = !twin; if (!twin) home = 1; undo = null; render(); tellState(); });
  const takeControl = () => stage.classList.add('manual');
  for (const event of ['pointerdown', 'focusin']) {
    stage.addEventListener(event, takeControl, {once: true});
    toggle.addEventListener(event, takeControl, {once: true});
  }
  render(); tellState();
})();
