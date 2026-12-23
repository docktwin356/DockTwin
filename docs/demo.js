const legacyPage = new Map([["#app", "app"], ["#install", "install"], ["#installieren", "install"], ["#questions", "faq"], ["#fragen", "faq"]]).get(location.hash);
if (legacyPage && document.querySelector(".stage")) location.replace(legacyPage + ".html");

// The two screens at the top of the page: one list of apps, two docks.
// Nothing here talks to a server.
(() => {
  const icons = new URL('img/apps/', document.currentScript.src).href;
  const icon = id => `<img src="${icons}${id}.webp" width="160" height="160" alt="" draggable="false">`;
  const de = document.documentElement.lang === 'de';
  const T = de ? {
    apps: ['Finder', 'Safari', 'Nachrichten', 'Mail', 'Fotos', 'Musik', 'Notizen'], trash: 'Papierkorb',
    on: 'Probier es aus: Tippe auf ein Symbol oder zieh es aus dem Dock.',
    off: 'Ohne DockTwin gibt es nur ein Dock.', move: 'Dock verschieben',
    removed: n => `${n} ist aus beiden Docks weg.`, removed1: n => `${n} ist aus dem Dock weg.`, undo: 'Zurücklegen',
    drop: 'Entfernen', close: n => `${n} schließen`, dock: ['Dock auf dem Monitor', 'Dock auf dem MacBook'],
    copied: 'Kopiert', failed: 'Bitte markieren und kopieren'
  } : {
    apps: ['Finder', 'Safari', 'Messages', 'Mail', 'Photos', 'Music', 'Notes'], trash: 'Trash',
    on: 'Try it: tap an icon or drag it out of the Dock.',
    off: 'Without DockTwin there is only one Dock.', move: 'Move the Dock',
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

  const video = document.querySelector('.film video');
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (video) {                             // plays while it is in view; the button stops it for good
    const button = video.parentElement.querySelector('.pause'), stop = button.getAttribute('aria-label');
    let wanted = !calm, seen = false;
    const run = () => {
      if (wanted && seen) video.play().catch(e => { if (e.name === 'NotAllowedError') { wanted = false; run(); } }); else video.pause();
      button.classList.toggle('paused', !wanted);
      button.setAttribute('aria-label', wanted ? stop : button.dataset.play);
    };
    video.controls = false; button.hidden = false;
    button.addEventListener('click', () => { wanted = !wanted; run(); });
    new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }, {threshold: .3}).observe(video);
  }

  // The trailer. Scrolling to it plays one silent glimpse, starting it turns the lights out on the whole page.
  const cinema = document.querySelector('.cinema');
  if (cinema) {
    const picture = cinema.querySelector('.picture'), film = picture.querySelector('video');
    const start = picture.querySelector('.start'), off = cinema.querySelector('.lights');
    const tint = document.querySelectorAll('meta[name="theme-color"]'), tints = [...tint].map(m => m.content);
    const full = () => document.fullscreenElement || film.webkitDisplayingFullscreen;
    let on = false, half = false, arrived = false, keys = false, phone = false, clock = 0, last = -1, spot = '';
    // half: at least half of the picture is in view. keys: the last thing touched was the keyboard, so the focus has to follow

    function lights(out) {                 // out: only the film is lit
      if (on === out) return;
      on = out; arrived = half; last = -1;
      cinema.classList.add('fade'); cinema.classList.toggle('on', out);
      tint.forEach((m, i) => { m.content = out ? '#000' : tints[i]; });
      clearInterval(clock); cinema.classList.remove('slow');
      if (!out) { film.controls = false; if (keys) start.focus({preventScroll: true}); return; }
      clock = setInterval(() => { cinema.classList.toggle('slow', !film.paused && film.currentTime === last); last = film.currentTime; }, 500);
      if (keys) film.focus({preventScroll: true});
      const r = picture.getBoundingClientRect(), near = r.top < innerHeight * .7 && r.bottom > innerHeight * .3;
      const centre = behavior => on && picture.scrollIntoView({block: 'center', behavior});
      if (near && !calm) centre('smooth'); else setTimeout(centre, calm ? 0 : 600, 'instant');   // from further away, move while it is dark
    }
    function close() {
      film.pause();
      if (document.fullscreenElement) document.exitFullscreen(); else if (full()) film.webkitExitFullscreen();
      lights(false);
    }
    function back() {                      // from full screen. On a phone that is the way out, elsewhere the film goes on in the page
      if (!on) return;
      if (phone) close(); else picture.scrollIntoView({block: 'center', behavior: 'instant'});
    }
    function roll(e) {
      if (e.metaKey || e.ctrlKey) return;
      e.preventDefault();
      film.controls = keys = !e.detail;    // by keyboard at once. By hand they come with the first movement, so nothing covers the first scene
      if (film.error || (film.readyState === 2 && !film.ended)) { const at = film.currentTime; film.load(); film.currentTime = at; }   // the line broke last time
      film.play().catch(error => { if (error.name !== 'AbortError') close(); });
      phone = matchMedia('(pointer: coarse)').matches && Math.min(screen.width, screen.height) < 600;
      if (phone && film.requestFullscreen && !film.webkitSupportsPresentationMode) film.requestFullscreen().then(() => screen.orientation.lock('landscape')).catch(() => {});   // an iPhone does it by itself
    }
    film.controls = false; film.removeAttribute('poster'); start.hidden = false; cinema.classList.add('live');
    start.addEventListener('pointerenter', () => { film.preload = 'auto'; }, {once: true});
    picture.addEventListener('click', e => { if (!on && !e.target.closest('a')) roll(e); });
    document.querySelector('.more.play')?.addEventListener('click', roll);
    film.addEventListener('play', () => lights(true));
    film.addEventListener('error', close);
    film.addEventListener('ended', () => {
      close();
      cinema.classList.add('seen'); start.textContent = start.dataset.again; picture.querySelector('.button').hidden = false;
    });
    film.addEventListener('webkitendfullscreen', back);
    document.addEventListener('fullscreenchange', () => { if (!full()) back(); });
    cinema.addEventListener('click', e => { if (on && !picture.contains(e.target)) close(); });
    for (const n of ['pointermove', 'pointerdown']) cinema.addEventListener(n, e => {
      const was = spot; spot = e.screenX + ' ' + e.screenY;                   // a page sliding under a resting pointer counts as a move, too
      if (n === 'pointerdown') keys = false;
      if (on && (n === 'pointerdown' || (film.currentTime > 2 && was && was !== spot))) film.controls = true;
    });
    document.addEventListener('focusin', e => { if (on && !cinema.contains(e.target)) { keys = false; close(); } });
    document.addEventListener('keydown', e => {
      if (!on) return;
      if (!e.metaKey) keys = true;
      if (e.key === 'Escape') close();
      if (e.key === 'Tab' && !cinema.contains(document.activeElement)) { e.preventDefault(); film.controls = true; film.focus({preventScroll: true}); }
      if (e.key !== ' ' || document.activeElement === off) return;
      e.preventDefault(); film.controls = true;
      const was = film.paused;             // while the film has the focus, some browsers do it themselves
      if (!e.repeat) setTimeout(() => { if (film.paused === was) { if (was) film.play(); else film.pause(); } });
    }, true);
    new IntersectionObserver(seen => {     // whoever scrolls on gets the light back
      half = seen.at(-1).intersectionRatio >= .5;
      if (half) arrived = true; else if (on && arrived && !full()) close();
    }, {threshold: .5}).observe(picture);

    new IntersectionObserver(([e]) => document.querySelector('.top').classList.toggle('dim', e.isIntersecting), {rootMargin: '0px 0px -96% 0px'}).observe(cinema);

    if (!calm && !navigator.connection?.saveData) {
      picture.insertAdjacentHTML('beforeend', `<video class="glimpse" src="${new URL('../trailer-glimpse.mp4', icons)}" muted playsinline disablepictureinpicture preload="none" tabindex="-1" aria-hidden="true"></video>`);
      const glimpse = picture.lastElementChild;
      picture.classList.add('moving');     // dark until it runs
      const rest = () => {                 // its last frame is the still picture
        watch.disconnect(); glimpse.pause(); glimpse.classList.remove('lit'); picture.classList.remove('moving');
        setTimeout(() => glimpse.remove(), 1000);
      };
      const watch = new IntersectionObserver(seen => {
        const e = seen.at(-1);
        if (e.isIntersecting) glimpse.preload = 'auto';
        if (e.intersectionRatio < .6) return;
        watch.disconnect();
        const late = setTimeout(rest, 3000);
        glimpse.play().then(() => { clearTimeout(late); cinema.classList.add('fade'); glimpse.classList.add('lit'); }, rest);
      }, {threshold: [0, .6]});
      glimpse.addEventListener('ended', rest);
      film.addEventListener('play', rest, {once: true});
      watch.observe(picture);
    }
  }

  // Each picture moves once, when it scrolls into view.
  function once(el, part) {
    if (!el || calm) return;
    el.classList.add('wait');
    const watch = new IntersectionObserver(([e]) => {
      if (e.isIntersecting) { el.classList.add('play'); watch.disconnect(); }
    }, {threshold: part});
    watch.observe(el);
  }
  once(document.querySelector('.film .frame'), .4);
  once(document.querySelector('.story'), .7);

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
  if (!stage) return;

  const APPS = ['finder', 'safari', 'messages', 'mail', 'photos', 'music', 'notes'].map((id, i) => ({ id, name: T.apps[i], badge: id === 'mail' ? 3 : 0 }));

  // The picture further down: the same Dock twice.
  for (const dock of document.querySelectorAll('.twins > div')) {
    dock.innerHTML = ['finder', 'safari', 'mail', 'photos', 'music'].map(id => `<span>${icon(id)}${id === 'mail' ? '<b>1</b>' : ''}</span>`).join('');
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
    d.innerHTML = `<span class="rule"></span><button class="app" type="button" data-trash>${icon('trash')}<span class="name">${T.trash}</span></button>`;
    scr.append(d);
    d.addEventListener('pointermove', e => { if (e.pointerType === 'mouse' && !drag) magnify(d, e.clientX); });
    d.addEventListener('pointerleave', () => magnify(d, null));
    return d;
  });

  function button(id, n) {
    const a = app(id), b = document.createElement('button');
    b.type = 'button'; b.className = 'app'; b.dataset.id = id;
    b.innerHTML = `${icon(id)}${a.badge ? `<span class="badge" aria-hidden="true">${a.badge}</span>` : ''}<span class="name">${a.name}</span>`;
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
        b.dataset.open = id === 'finder' || open.has(id);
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
    const base = parseFloat(getComputedStyle(d).height) / 1.17;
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
    w.innerHTML = `<header><button type="button" aria-label="${T.close(a.name)}"></button><i></i><i></i><span>${a.name}</span></header><div>${icon(id)}</div>`;
    w.querySelector('button').addEventListener('click', () => closeWin(id));
    screens[n].insertBefore(w, docks[n]);
  }
  function closeWin(id) {
    open.delete(id);
    document.querySelector(`[data-win="${id}"]`)?.remove();
    render();
  }

  function remove(id) {
    const at = list.indexOf(id);
    if (at < 0 || id === 'finder') return;     // the Finder always stays in the Dock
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
    if (e.button !== 0 || !e.isPrimary || id === 'finder') return;
    const start = { x: e.clientX, y: e.clientY };
    b.setPointerCapture(e.pointerId);
    const move = ev => {
      if (!drag) {
        if (Math.hypot(ev.clientX - start.x, ev.clientY - start.y) < 9) return;
        const g = document.createElement('div');
        g.className = 'ghost'; g.innerHTML = `${icon(id)}<span>${T.drop}</span>`;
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
  Promise.allSettled([...stage.querySelectorAll('img')].map(i => i.decode())).then(() => stage.classList.add('ready'));
})();
