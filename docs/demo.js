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
    copied: 'Kopiert', failed: 'Bitte markieren und kopieren',
    play: ['Trailer anhalten', 'Trailer abspielen'], sound: ['Ton einschalten', 'Ton ausschalten'], full: 'Vollbild'
  } : {
    apps: ['Finder', 'Safari', 'Messages', 'Mail', 'Photos', 'Music', 'Notes'], trash: 'Trash',
    on: 'Try it: tap an icon or drag it out of the Dock.',
    off: 'Without DockTwin there is only one Dock.', move: 'Move the Dock',
    removed: n => `${n} is gone from both Docks.`, removed1: n => `${n} is gone from the Dock.`, undo: 'Put it back',
    drop: 'Remove', close: n => `Close ${n}`, dock: ['Dock on the monitor', 'Dock on the MacBook'],
    copied: 'Copied', failed: 'Select and copy it',
    play: ['Pause the trailer', 'Play the trailer'], sound: ['Turn on sound', 'Turn off sound'], full: 'Full screen'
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

  // The trailer. Scrolled to, it opens over the whole window and starts by itself, without sound: for that, browsers want a click first.
  // Scrolled past, it goes dark and waits.
  const cinema = document.querySelector('.cinema');
  if (cinema) {
    const picture = cinema.querySelector('.picture'), film = picture.querySelector('video'), start = picture.querySelector('.start');
    const tint = document.querySelectorAll('meta[name="theme-color"]'), tints = [...tint].map(m => m.content);
    picture.insertAdjacentHTML('beforeend', `<div class="remote"><button class="pause" type="button"></button><button class="sound" type="button"><svg viewBox="0 0 20 20" aria-hidden="true"><path fill="currentColor" d="M2 7.6h3L9.2 4v12L5 12.4H2z"/><path class="waves" d="M12.3 7.4a3.7 3.7 0 0 1 0 5.2M14.8 5a7.2 7.2 0 0 1 0 10"/><path class="cross" d="m12.8 7.8 4.4 4.4m0-4.4-4.4 4.4"/></svg><span></span></button><button class="full" type="button" aria-label="${T.full}"><svg viewBox="0 0 20 20" aria-hidden="true"><path d="M3.5 7.5v-4h4m5 0h4v4m0 5v4h-4m-5 0h-4v-4"/></svg></button></div>`);
    const [stop, sound, full] = picture.lastElementChild.children;
    let wanted = !calm && !navigator.connection?.saveData;   // the film should run whenever somebody is here
    let here = false, open = false, begun = false, dark = false;   // here: the section covers the middle of the window. dark: the still picture is off
    let quiet = true;                      // silent because of the browser, not because somebody chose it
    let level = 10, ramp = 0, clock = 0, last = -1;

    function show() {
      const had = document.activeElement, c = cinema.classList;
      if (!open && !wanted) dark = false;
      for (const [name, on] of Object.entries({begun, dark, run: open && begun && wanted, invite: !wanted && !(open && begun)})) c.toggle(name, on);
      document.querySelector('.top').classList.toggle('dim', open);
      tint.forEach((m, i) => { m.content = open ? '#000' : tints[i]; });
      stop.classList.toggle('paused', !wanted); stop.setAttribute('aria-label', T.play[+!wanted]);
      sound.classList.toggle('off', film.muted); sound.lastElementChild.textContent = T.sound[+!film.muted]; sound.setAttribute('aria-label', T.sound[+!film.muted]);
      if (open && begun && had === start) stop.focus({preventScroll: true});      // a button that goes away hands the focus on
      if (c.contains('invite') && had.closest('.remote')) start.focus({preventScroll: true});
    }
    function room() {                      // from its place in the page to the whole window, or back
      const was = picture.getBoundingClientRect(), round = getComputedStyle(picture).borderRadius;
      picture.getAnimations().forEach(a => a.cancel());
      cinema.classList.toggle('open', open);
      if (calm) return;
      const box = open ? {left: 0, top: 0, width: innerWidth, height: innerHeight} : cinema.getBoundingClientRect();
      const x = was.left - box.left + (was.width - box.width) / 2, y = was.top - box.top + (was.height - box.height) / 2;
      picture.animate([{transform: `translate(${x}px, ${y}px) scale(${was.width / box.width})`, borderRadius: round}, {}], {duration: 800, easing: 'cubic-bezier(.3, .7, .2, 1)'});
    }
    function fade(step) {                  // the sound comes and goes with the picture
      clearInterval(ramp);
      ramp = setInterval(() => {
        level = Math.min(10, Math.max(0, level + step)); film.volume = level / 10;
        if (level % 10) return;
        clearInterval(ramp); if (step < 0) film.pause();
      }, 50);
    }
    function run() {
      const was = open; open = here && (wanted || open);     // it stays open while it is paused and after the end
      if (open !== was) room();
      show();
      clearInterval(clock); cinema.classList.remove('slow');
      if (here && wanted) {
        fade(1);
        clock = setInterval(() => { cinema.classList.toggle('slow', film.currentTime === last); last = film.currentTime; }, 500);
        film.play().catch(e => {
          if (e.name !== 'NotAllowedError') return;
          if (film.muted) wanted = false; else film.muted = quiet = true;         // not without a click, or not with sound
          run();
        });
      } else if (open) film.pause(); else if (!film.paused) fade(-1);
    }
    function roll() {                      // started by hand, so with sound, unless somebody has turned it off
      if (quiet) film.muted = quiet = false;
      if (film.error || (film.readyState === 2 && !film.ended)) { const at = film.currentTime; film.load(); film.currentTime = at; }   // the line broke last time
      wanted = true; run();
    }
    function go() {                        // from anywhere on the page: it opens at once, and the page follows unseen behind it
      here = true; roll();
      setTimeout(() => { if (open) { cinema.scrollIntoView({behavior: 'instant'}); look(); } }, calm ? 0 : 800);
    }
    function look() {
      const r = cinema.getBoundingClientRect();
      here = !!document.fullscreenElement || (r.top < innerHeight / 2 && r.bottom > innerHeight / 2);
      run();
    }
    function arrive() {                    // somebody who is only rushing past does not get to see it
      const y = scrollY;
      setTimeout(() => { if (Math.abs(scrollY - y) > 150) arrive(); else look(); }, 100);
    }
    film.controls = false; film.muted = true; film.removeAttribute('poster'); start.hidden = false;
    picture.getBoundingClientRect();       // the styles first, then .live: otherwise the button fades out while the page appears
    cinema.classList.add('live'); show();
    if (wanted) addEventListener('load', () => { film.preload = 'auto'; });
    start.addEventListener('click', go);
    picture.addEventListener('click', e => {
      if (e.target.closest('a, button')) return;
      if (!open) go(); else if (quiet || !wanted) roll(); else { wanted = false; run(); }
    });
    picture.addEventListener('focusout', e => {       // the Tab key moves on to something behind the film
      const next = e.relatedTarget;
      if (open && next && !document.fullscreenElement && !picture.contains(next) && !next.closest('.top')) { wanted = here = false; run(); }
    });
    stop.addEventListener('click', () => { wanted = !wanted; run(); });
    sound.addEventListener('click', () => { quiet = false; film.muted = !film.muted; show(); });
    full.addEventListener('click', () => {
      if (document.fullscreenElement) document.exitFullscreen();
      else if (picture.requestFullscreen) picture.requestFullscreen().then(() => screen.orientation.lock('landscape')).catch(() => {});
      else film.webkitEnterFullscreen();   // iPhone
    });
    document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement) cinema.scrollIntoView({behavior: 'instant'}); look(); });
    let width = innerWidth;
    addEventListener('resize', () => {     // somebody turns the phone: the page behind the film stays where it was
      if (open && innerWidth !== width) cinema.scrollIntoView({behavior: 'instant'});
      width = innerWidth;
    });
    document.querySelector('.more.play')?.addEventListener('click', e => {
      if (e.metaKey || e.ctrlKey || e.shiftKey) return;
      film.currentTime = 0; go();
    });
    film.addEventListener('playing', () => { begun = dark = true; show(); });
    film.addEventListener('pause', () => { if (film.paused && here && wanted && !film.ended) { wanted = false; run(); } });   // from outside, like a key on the keyboard
    film.addEventListener('ended', () => {
      begun = dark = wanted = false; cinema.classList.add('seen'); start.textContent = start.dataset.again; picture.querySelector('.button').hidden = false; run();
    });
    film.addEventListener('error', () => { begun = dark = wanted = false; run(); });
    new IntersectionObserver(seen => { if (seen.at(-1).isIntersecting) arrive(); else look(); }, {rootMargin: '-50% 0px'}).observe(cinema);
    new IntersectionObserver(seen => { if (!seen.at(-1).isIntersecting) { dark = false; show(); } }).observe(cinema);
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
