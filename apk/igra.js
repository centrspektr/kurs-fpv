/* Курс FPV. (c) 2026 Александр Наумов, клуб "Взлёт". Все права защищены. KFPV-AN-2026 */
/* igra.js (30.11.2026) - лёгкая сборка "просто игра" для телефона (APK, потом RuStore).
   Этот файл есть ТОЛЬКО в сборке приложения: apk/sborka.py кладёт его рядом с каждой страницей и подключает первым.
   На сайте, в Windows-версии и в телефонной веб-версии его нет, там всё как было.
   Что делает:
   - ставит метку window.KURS_IGRA (настройки игры - в config.js сборки: igra: true, сервера нет);
   - не выпускает страницу в интернет: всё, что не лежит внутри приложения, обрывается (как будто нет связи);
   - убирает сохранённый вход ученика, если он вдруг есть: в игре учеников нет, прогресс только на устройстве;
   - свернули приложение - голос, звуки и музыка замолкают, вернулись - продолжаются;
   - прячет кнопки, которые пишут на сервер (комментарий, сообщить об ошибке), и кнопку "На весь экран" (приложение и так на весь экран). */
(function () {
  'use strict';
  var W = window, D = document;
  if (W.KURS_IGRA) return;
  W.KURS_IGRA = true;

  /* ---------- только свои файлы ---------- */
  function own(u) {
    try { var a = new URL(String(u && u.url ? u.url : u), location.href); return a.origin === location.origin || a.protocol === 'blob:' || a.protocol === 'data:' || a.protocol === 'about:'; } catch (e) { return false; }
  }
  W.KURS_IGRA_STOP = 0;   /* сколько обращений наружу оборвано (для проверки) */
  function stop(u) { W.KURS_IGRA_STOP++; try { console.warn('igra: наружу не ходим:', String(u && u.url ? u.url : u).slice(0, 120)); } catch (e) {} }
  if (W.fetch) { var f0 = W.fetch; W.fetch = function (u, o) { if (!own(u)) { stop(u); return Promise.reject(new TypeError('Failed to fetch (network off)')); }
    /* голос Леры просит кусок пакета (Range). Окно приложения куски отдаёт не так, как сайт, поэтому берём пакет целиком:
       golos-proba3.js сам вырежет нужную запись и запомнит пакет (файлы лежат в приложении, это быстро) */
    if (o && o.headers && !(u && u.url)) { var h = o.headers, cp = null; try { if (h.Range || h.range) { cp = {}; Object.keys(h).forEach(function (k) { if (k.toLowerCase() !== 'range') cp[k] = h[k]; }); } } catch (e) {} if (cp) { var o2 = {}; Object.keys(o).forEach(function (k) { o2[k] = o[k]; }); o2.headers = cp; o = o2; } }
    return f0.call(this, u, o); }; }
  if (W.XMLHttpRequest) { var o0 = XMLHttpRequest.prototype.open; XMLHttpRequest.prototype.open = function (m, u) { if (!own(u)) { stop(u); throw new Error('network off'); } return o0.apply(this, arguments); }; }
  if (navigator.sendBeacon) { var b0 = navigator.sendBeacon; navigator.sendBeacon = function (u) { if (!own(u)) { stop(u); return false; } return b0.apply(navigator, arguments); }; }
  if (W.WebSocket) { W.WebSocket = function (u) { stop(u); throw new Error('network off'); }; }
  if (W.EventSource) { W.EventSource = function (u) { stop(u); throw new Error('network off'); }; }
  /* ссылки наружу и новые окна в игре не открываем */
  var op0 = W.open; W.open = function (u) { if (u && !own(u)) { stop(u); return null; } return op0 ? op0.apply(W, arguments) : null; };
  D.addEventListener('click', function (e) { var a = e.target && e.target.closest ? e.target.closest('a[href]') : null; if (a && !own(a.href)) { e.preventDefault(); e.stopPropagation(); stop(a.href); } }, true);
  /* старая офлайн-копия сайта в приложении не нужна: файлы и так внутри */
  try { if (navigator.serviceWorker && navigator.serviceWorker.register) navigator.serviceWorker.register = function () { return Promise.reject(new Error('off')); }; } catch (e) {}

  /* ---------- приложение и так на весь экран и всегда горизонтально ----------
     Страницы просят полный экран и горизонталь у браузера (ekran.js, povorot.js). В приложении это уже сделано самим приложением,
     поэтому просьбы тихо выполняются "вхолостую", а кнопка "На весь экран" не нужна. */
  try { Object.defineProperty(navigator, 'standalone', { value: true, configurable: true }); } catch (e) {}
  try { var EP = Element.prototype, ok = function () { return Promise.resolve(); }; EP.requestFullscreen = ok; if ('webkitRequestFullscreen' in EP) EP.webkitRequestFullscreen = ok;
    if (W.screen && screen.orientation && screen.orientation.lock) screen.orientation.lock = ok; } catch (e) {}

  /* ---------- учеников нет ---------- */
  try { ['kursy_fpv_me', 'spk_vzlet', 'vz_spk_tok'].forEach(function (k) { localStorage.removeItem(k); sessionStorage.removeItem(k); }); } catch (e) {}

  /* ---------- свернули приложение: тишина ---------- */
  var held = [];
  function wins() { var r = [W]; try { for (var i = 0; i < W.frames.length; i++) { try { if (W.frames[i].document) r.push(W.frames[i]); } catch (e) {} } } catch (e) {} return r; }
  function quiet() {
    held = [];
    wins().forEach(function (w) {
      try { Array.prototype.forEach.call(w.document.querySelectorAll('audio,video'), function (m) { if (!m.paused) { m.pause(); held.push(m); } }); } catch (e) {}
      try { if (w.speechSynthesis) w.speechSynthesis.cancel(); } catch (e) {}
    });
    LIVE.forEach(function (m) { try { if (!m.paused) { m.pause(); if (held.indexOf(m) < 0) held.push(m); } } catch (e) {} });
    CTX.forEach(function (c) { try { if (c.state === 'running') { c.suspend(); c.__igra = 1; } } catch (e) {} });
  }
  function loud() {
    held.forEach(function (m) { try { var p = m.play(); if (p && p.catch) p.catch(function () {}); } catch (e) {} }); held = [];
    CTX.forEach(function (c) { try { if (c.__igra) { c.__igra = 0; c.resume(); } } catch (e) {} });
  }
  /* звуки, созданные через new Audio() (их нет в документе), и аудиоконтексты запоминаем сами */
  var LIVE = [], CTX = [];
  if (W.top === W) {
    D.addEventListener('visibilitychange', function () { if (D.hidden) quiet(); else loud(); });
  }
  function hook(w) {
    try {
      if (w.__igraHook) return; w.__igraHook = 1;
      var A0 = w.Audio; if (A0) { var A = function (s) { var a = arguments.length ? new A0(s) : new A0(); try { top.KURS_IGRA_AUDIO(a); } catch (e) {} return a; }; A.prototype = A0.prototype; w.Audio = A; }
      ['AudioContext', 'webkitAudioContext'].forEach(function (n) { var C0 = w[n]; if (!C0) return; var C = function (o) { var c = arguments.length ? new C0(o) : new C0(); try { top.KURS_IGRA_CTX(c); } catch (e) {} return c; }; C.prototype = C0.prototype; w[n] = C; });
    } catch (e) {}
  }
  if (W.top === W) {
    W.KURS_IGRA_AUDIO = function (a) { LIVE.push(a); if (LIVE.length > 60) LIVE = LIVE.slice(-40); };
    W.KURS_IGRA_CTX = function (c) { CTX.push(c); };
  }
  hook(W);

  /* ---------- лишние кнопки ---------- */
  function css() { var s = D.createElement('style'); s.textContent = '#gCom,#gBug,.kr-bug,.spkbug,#krRj,[data-k="co-role"],[data-k="bug"],.shFs,.shFsW{display:none!important}'; (D.head || D.documentElement).appendChild(s); }
  if (D.head) css(); else D.addEventListener('DOMContentLoaded', css);
})();
