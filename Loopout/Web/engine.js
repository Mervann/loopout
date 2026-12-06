/*
 * Loopout — sayfa motoru (engine.js)
 * ---------------------------------------------------------------------------
 * Bu dosyada TEK BİR SEÇİCİ ya da ADRES YOKTUR. Hepsi Rules.swift'ten
 * window.__LOOPOUT_CONFIG olarak gelir.
 *
 * Güvenlik:
 *  - Ayrı bir WKContentWorld ("loopout") içinde çalışır. Sitenin kendi JS'i
 *    bu dosyadaki değişkenleri ve window.__loopout'u GÖREMEZ, değiştiremez.
 *  - Swift köprüsüne (messageHandlers.loopout) yalnızca bu dünya erişebilir;
 *    sitenin kodu köprüye mesaj gönderemez.
 *  - Gönderdiği tek mesaj {type:"haptic"} — Swift tarafı başka bir şeyi kabul etmez.
 *  - Ağ isteği yapmaz; fetch/XHR kullanmaz; sayfadan veri okumaz/göndermez.
 *
 * Akıcılık:
 *  - Gizlemenin tamamı CSS (display:none). Ayarlar <html> üzerindeki
 *    data-lo-* özniteliklerine bağlı; bir ayar değişince yalnızca öznitelik
 *    değişir, sayfa yenilenmez.
 *  - setInterval YOK, MutationObserver YOK, layout okuyan kod
 *    (getBoundingClientRect, offsetHeight…) YOK.
 *  - JS yalnızca adres değişince çalışır: Swift, WKWebView.url değişimini
 *    (pushState/replaceState dahil) yakalayıp __loopout.route() çağırır;
 *    ayrıca popstate ve YouTube'un yt-navigate-finish olayı dinlenir.
 *  - overscroll-behavior KULLANILMAZ (aşağı çekip yenileme ve iOS esnemesi bozulur).
 */
(function () {
  "use strict";
  if (window.__loopout) return;

  var C = window.__LOOPOUT_CONFIG;
  if (!C || !C.rules) return;
  var R = C.rules;
  var S = C.settings || {};
  var root = document.documentElement;
  var VERSION = "1.0.0";

  /* ------------------------------------------------------------------ *
   * Yardımcılar
   * ------------------------------------------------------------------ */
  function attrName(key) { return "data-lo-" + String(key).toLowerCase(); }

  function setAttr(name, value) {
    if (value === null) {
      if (root.hasAttribute(name)) root.removeAttribute(name);
    } else if (root.getAttribute(name) !== value) {
      root.setAttribute(name, value);
    }
  }

  function q(sel) {
    try { return document.querySelector(sel); } catch (_) { return null; }
  }

  function closest(el, sel) {
    try { return el.closest(sel); } catch (_) { return null; }
  }

  function firstMatch(list) {
    for (var i = 0; i < list.length; i++) {
      var el = q(list[i]);
      if (el) return el;
    }
    return null;
  }

  function post(msg) {
    var h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.loopout;
    if (h) { try { h.postMessage(msg); } catch (_) {} }
  }

  function haptic() { post({ type: "haptic" }); }

  function compile(list, key) {
    var out = [];
    for (var i = 0; i < list.length; i++) {
      try { out.push({ rule: list[i], re: new RegExp(list[i][key]) }); } catch (_) {}
    }
    return out;
  }

  var PAGES = compile(R.pages || [], "pattern");
  var REDIRECTS = compile(R.redirects || [], "from");
  var HAPTIC = (R.hapticSelectors || []).join(",");

  /* ------------------------------------------------------------------ *
   * 1) CSS — Rules.swift'teki gruplardan bir kez üretilir
   * ------------------------------------------------------------------ */
  var css =
    // Native his: dokunma vurgusu ve uzun basma menüsü yok, çift dokunma zoom'u yok
    "*{-webkit-tap-highlight-color:transparent}\n" +
    "a,img,svg,video,button,[role=button]{-webkit-touch-callout:none}\n" +
    "html{touch-action:manipulation;-webkit-text-size-adjust:100%}\n" +
    // Basma geri bildirimi: simgeler hafifçe içe çöker, düğmeler solar, bırakınca yaylanarak döner.
    // :where() özgüllüğü sıfırdır; sitenin kendi stilleri her zaman önceliklidir.
    ":where(a,button,[role=button],[role=tab],[role=link]) svg{transition:transform .28s cubic-bezier(.2,.9,.25,1.25)}\n" +
    ":where(a,button,[role=button],[role=tab],[role=link]):active svg{transform:scale(.86);transition-duration:.08s}\n" +
    ":where(button,[role=button],[role=tab]){transition:opacity .22s ease}\n" +
    ":where(button,[role=button],[role=tab]):active{opacity:.62;transition-duration:.06s}\n" +
    // Kaydedilenler kısayolu (nötr renkler, platform kimliği yok)
    "#loopout-saved{position:fixed;right:14px;bottom:calc(64px + env(safe-area-inset-bottom));" +
    "z-index:2147483000;padding:9px 14px;border:0;border-radius:18px;" +
    "font:600 14px -apple-system,system-ui,sans-serif;color:#fff;background:rgba(32,40,34,.78);" +
    "-webkit-backdrop-filter:blur(12px);backdrop-filter:blur(12px)}\n";

  var groups = R.groups || [];
  for (var g = 0; g < groups.length; g++) {
    var grp = groups[g];
    var scope = "html[" + attrName(grp.setting) + "]" +
      (grp.page ? '[data-lo-page="' + grp.page + '"]' : "");
    for (var s = 0; s < grp.selectors.length; s++) {
      // Her seçici ayrı kural: biri geçersizse yalnızca o düşer
      css += scope + " " + grp.selectors[s] + "{display:none!important}\n";
    }
  }

  var always = R.alwaysHide || [];
  for (var w = 0; w < always.length; w++) {
    css += always[w] + "{display:none!important}\n";
  }

  var AV = R.avatarPreview;
  if (AV) {
    // Premium geçiş: arka plan yumuşakça bulanıklaşır, fotoğraf kendi yerinden yaylanarak büyür
    css +=
      "#lo-av{position:fixed;inset:0;z-index:2147483001;-webkit-user-select:none;user-select:none;" +
      "background:rgba(0,0,0,0);-webkit-backdrop-filter:blur(0px);backdrop-filter:blur(0px);" +
      "transition:background .32s ease,-webkit-backdrop-filter .32s ease,backdrop-filter .32s ease}\n" +
      "#lo-av.on{background:rgba(0,0,0,.5);-webkit-backdrop-filter:blur(24px) saturate(1.3);" +
      "backdrop-filter:blur(24px) saturate(1.3)}\n" +
      "#lo-av img{position:fixed;border-radius:50%;object-fit:cover;pointer-events:none;" +
      "box-shadow:0 0 0 rgba(0,0,0,0);transform-origin:0 0;will-change:transform;" +
      "transition:transform .5s cubic-bezier(.2,.95,.25,1.08),box-shadow .5s ease}\n" +
      "#lo-av.on img{box-shadow:0 28px 70px rgba(0,0,0,.45)}\n" +
      "#lo-av.out img{transition:transform .3s cubic-bezier(.4,0,.2,1),box-shadow .3s ease}\n";
  }

  var style = document.createElement("style");
  style.id = "loopout-style";
  style.textContent = css;
  root.appendChild(style);

  function applyAttrs() {
    for (var k in S) {
      if (Object.prototype.hasOwnProperty.call(S, k)) setAttr(attrName(k), S[k] ? "" : null);
    }
  }
  applyAttrs();

  /* ------------------------------------------------------------------ *
   * 2) Zoom kapalı (pinch ve çift dokunma)
   * ------------------------------------------------------------------ */
  var VIEWPORT = "width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover";
  function viewport() {
    var head = document.head;
    if (!head) return;
    var m = head.querySelector('meta[name="viewport"]');
    if (!m) { m = document.createElement("meta"); m.name = "viewport"; head.appendChild(m); }
    if (m.content !== VIEWPORT) m.content = VIEWPORT;
  }

  /* ------------------------------------------------------------------ *
   * 3) Gezinme — sitenin kendi router'ını kullan
   * ------------------------------------------------------------------ */
  function expand(template, m) {
    return template.replace(/\$(\d)/g, function (_, n) { return m[+n] || ""; });
  }

  function currentPath() { return location.pathname + location.search; }

  var navGuard = { to: "", at: 0 };
  /**
   * `to` adresine git. Önce mevcut bir bağlantıya / sekmeye .click() gönderilir
   * (sayfa yenilenmez). Öyle bir öğe yoksa ya da tıklama işe yaramazsa tek
   * seferlik location.replace yedeği devreye girer.
   */
  function navigate(to, via, sourcePath) {
    var now = Date.now();
    if (navGuard.to === to && now - navGuard.at < 1500) return; // döngü koruması
    navGuard.to = to; navGuard.at = now;
    if (currentPath() === to) return;

    var el = via ? q(via) : q('a[href="' + to.replace(/"/g, '\\"') + '"]');
    if (el) {
      el.click();
      setTimeout(function () {
        if (location.pathname === sourcePath) location.replace(to);
      }, 700);
    } else {
      location.replace(to);
    }
  }

  function pageOf(p) {
    for (var i = 0; i < PAGES.length; i++) if (PAGES[i].re.test(p)) return PAGES[i].rule.name;
    return "other";
  }

  function matchRedirect(path) {
    for (var i = 0; i < REDIRECTS.length; i++) {
      var r = REDIRECTS[i];
      if (!S[r.rule.setting]) continue;
      var m = r.re.exec(path);
      if (m) return { to: expand(r.rule.to, m), via: r.rule.via };
    }
    return null;
  }

  var currentPage = "other";
  function route() {
    var p = location.pathname;
    currentPage = pageOf(p);
    setAttr("data-lo-page", currentPage);
    viewport();

    var red = matchRedirect(p);
    if (red) { navigate(red.to, red.via, p); return; }

    savedShortcut();
  }

  var queued = false;
  function scheduleRoute() {
    if (queued) return;
    queued = true;
    queueMicrotask(function () { queued = false; route(); });
  }

  window.addEventListener("popstate", scheduleRoute);
  window.addEventListener("yt-navigate-finish", scheduleRoute);   // YouTube'un kendi gezinme olayı
  document.addEventListener("DOMContentLoaded", scheduleRoute);

  /* ------------------------------------------------------------------ *
   * 4) Tıklama yakalama — tek dinleyici, capture fazında
   * ------------------------------------------------------------------ */
  document.addEventListener("click", function (e) {
    var t = e.target;
    if (!t || !t.closest) return;

    if (HAPTIC && closest(t, HAPTIC)) haptic();

    var rules = R.clickRules || [];
    for (var i = 0; i < rules.length; i++) {
      var cr = rules[i];
      if (S[cr.setting] && closest(t, cr.selector)) {
        e.preventDefault(); e.stopImmediatePropagation();
        navigate(cr.to, cr.via, location.pathname);
        return;
      }
    }

    var a = closest(t, "a[href]");
    if (!a) return;
    var url;
    try { url = new URL(a.getAttribute("href"), location.href); } catch (_) { return; }
    if (url.host !== location.host) return;

    var red = matchRedirect(url.pathname);
    if (!red) return;
    e.preventDefault(); e.stopImmediatePropagation();
    if (red.via) {
      navigate(red.to, red.via, location.pathname);
    } else {
      // Hedefe giden hazır bir bağlantı yok (ör. Shorts → izleme sayfası): tek tam yükleme
      location.assign(red.to);
    }
  }, true);

  // iOS'ta :active durumu yalnızca sayfada bir touchstart dinleyicisi varken çalışır
  document.addEventListener("touchstart", function () {}, { capture: true, passive: true });

  /* ------------------------------------------------------------------ *
   * 4b) Profil fotoğrafı önizlemesi — basılı tut, büyüsün; dokun, kapansın.
   *     Sayfadaki <img> kopyalanır (aynı adres, önbellekten); yeni istek yok.
   * ------------------------------------------------------------------ */
  if (AV) {
    var avTimer = null, avStart = null, avSuppress = false, avOpen = null;

    function avClose() {
      var o = avOpen; if (!o) return;
      avOpen = null;
      o.el.className = "out";
      o.img.style.transform = "translate(" + o.from.x + "px," + o.from.y + "px) scale(1)";
      setTimeout(function () { if (o.el.parentNode) o.el.parentNode.removeChild(o.el); }, 320);
    }

    function avShow(src) {
      var r = src.getBoundingClientRect();           // yalnızca basılı tutulunca, bir kez
      if (!r.width) return;
      var vw = window.innerWidth, vh = window.innerHeight;
      var size = Math.min(vw * 0.78, 340);
      var k = size / r.width;
      var tx = (vw - size) / 2, ty = (vh - size) / 2;

      var el = document.createElement("div");
      el.id = "lo-av";
      var img = src.cloneNode(false);
      img.removeAttribute("srcset"); img.removeAttribute("sizes");
      img.src = src.currentSrc || src.src;
      img.alt = "";
      img.style.left = "0px"; img.style.top = "0px";
      img.style.width = r.width + "px"; img.style.height = r.height + "px";
      img.style.transform = "translate(" + r.left + "px," + r.top + "px) scale(1)";
      el.appendChild(img);
      root.appendChild(el);
      avOpen = { el: el, img: img, from: { x: r.left, y: r.top } };

      el.addEventListener("click", function (e) { e.preventDefault(); e.stopPropagation(); avClose(); });
      el.addEventListener("touchmove", function (e) { e.preventDefault(); }, { passive: false });

      // Bir sonraki karede hedefe yaylan
      requestAnimationFrame(function () {
        requestAnimationFrame(function () {
          el.className = "on";
          img.style.transform = "translate(" + tx + "px," + ty + "px) scale(" + k + ")";
        });
      });
      haptic();
    }

    function avCancel() { if (avTimer) { clearTimeout(avTimer); avTimer = null; } }

    document.addEventListener("touchstart", function (e) {
      if (avOpen || currentPage !== AV.page || e.touches.length !== 1) return;
      var t = e.target, img = t && closest(t, AV.image);
      if (!img && t && closest(t, "header")) {
        // Fotoğrafın üstünde hikâye halkası gibi bir katman olabilir: yakın kapsayıcıda ara
        var box = t.parentElement;
        var cand = box && box.querySelector ? box.querySelector("img") : null;
        try { if (cand && cand.matches(AV.image)) img = cand; } catch (_) {}
      }
      if (!img || img.tagName !== "IMG") return;
      avStart = { x: e.touches[0].clientX, y: e.touches[0].clientY };
      avCancel();
      avTimer = setTimeout(function () { avTimer = null; avSuppress = true; avShow(img); }, AV.holdMs || 300);
    }, { capture: true, passive: true });

    document.addEventListener("touchmove", function (e) {
      if (!avTimer || !avStart) return;
      var p = e.touches[0];
      if (Math.abs(p.clientX - avStart.x) > 10 || Math.abs(p.clientY - avStart.y) > 10) avCancel();
    }, { capture: true, passive: true });

    document.addEventListener("touchend", function (e) {
      avCancel();
      if (avSuppress) { e.preventDefault(); }       // parmağı kaldırmak hikâyeyi açmasın
    }, { capture: true, passive: false });
    document.addEventListener("touchcancel", avCancel, true);

    // Basılı tutmanın ardından gelen tıklamayı sitenin görmesini engelle
    window.addEventListener("click", function (e) {
      if (!avSuppress) return;
      avSuppress = false;
      if (avOpen && e.target && closest(e.target, "#lo-av")) return;
      e.preventDefault(); e.stopImmediatePropagation();
    }, true);

    window.addEventListener("popstate", avClose);
  }

  /* ------------------------------------------------------------------ *
   * 4c) Yatay kaydırma kısayolları (ana sayfa ↔ mesajlar)
   *     Pasif dinleyiciler: sayfanın kendi kaydırmasını hiç bekletmez.
   * ------------------------------------------------------------------ */
  var SW = compile(R.swipeNav || [], "fromPath");
  if (SW.length) {
    var sw = null;
    function inside(t, list) {
      for (var i = 0; i < list.length; i++) if (closest(t, list[i])) return true;
      return false;
    }
    document.addEventListener("touchstart", function (e) {
      sw = null;
      if (e.touches.length !== 1 || (typeof avOpen !== "undefined" && avOpen)) return;
      var p = location.pathname, x = e.touches[0].clientX, vw = window.innerWidth;
      var cands = [];
      for (var i = 0; i < SW.length; i++) {
        var r = SW[i].rule;
        if (!SW[i].re.test(p)) continue;
        // Sol kenar sistemin "geri" hareketine ait; ona karışma
        if (r.direction === "right" && x < 24) continue;
        if (inside(e.target, r.ignoreInside || [])) continue;
        cands.push(r);
      }
      if (cands.length) sw = { x: x, y: e.touches[0].clientY, t: Date.now(), cands: cands, vw: vw };
    }, { capture: true, passive: true });

    document.addEventListener("touchend", function (e) {
      var s0 = sw; sw = null;
      if (!s0) return;
      var c = e.changedTouches && e.changedTouches[0]; if (!c) return;
      var dx = c.clientX - s0.x, dy = c.clientY - s0.y, dt = Date.now() - s0.t;
      if (dt > 700 || Math.abs(dx) < Math.max(70, s0.vw * 0.18) || Math.abs(dy) > Math.abs(dx) * 0.45) return;
      var dir = dx < 0 ? "left" : "right";
      for (var i = 0; i < s0.cands.length; i++) {
        var r = s0.cands[i];
        if (r.direction !== dir) continue;
        haptic();
        var el = q(r.via);
        if (el) el.click(); else location.assign(r.to);
        return;
      }
    }, { capture: true, passive: true });
    document.addEventListener("touchcancel", function () { sw = null; }, true);
  }

  /* ------------------------------------------------------------------ *
   * 5) Video bitince otomatik sonraki videoyu iptal et
   * ------------------------------------------------------------------ */
  if (R.endedClick) {
    document.addEventListener("ended", function (e) {
      if (!S[R.endedClick.setting] || !e.target || e.target.tagName !== "VIDEO") return;
      setTimeout(function () {
        var b = firstMatch(R.endedClick.selectors);
        if (b) b.click();
      }, 50);
    }, true);
  }

  /* ------------------------------------------------------------------ *
   * 6) Kendi profilinde "Kaydedilenler" kısayolu
   *    Kendi profilin = sayfada "Profili düzenle" bağlantısı var.
   *    Sayfa içi geçişten sonra içerik birkaç yüz ms içinde gelir; bu yüzden
   *    en fazla 3 kez (0 / 400 / 1200 ms) bakılır. Sürekli tarama yok.
   * ------------------------------------------------------------------ */
  var savedTimers = [];
  function savedShortcut() {
    if (!R.saved) return;
    for (var i = 0; i < savedTimers.length; i++) clearTimeout(savedTimers[i]);
    savedTimers = [];

    var btn = document.getElementById("loopout-saved");
    if (currentPage !== "profile") { if (btn) btn.remove(); return; }
    var path = location.pathname;

    function check() {
      if (location.pathname !== path || !document.body) return;
      var own = q(R.saved.ownProfileMarker);
      var b = document.getElementById("loopout-saved");
      if (!own) { if (b) b.remove(); return; }
      if (b) return;
      b = document.createElement("button");
      b.id = "loopout-saved";
      b.type = "button";
      b.textContent = R.saved.label;
      b.setAttribute("aria-label", R.saved.label);
      b.addEventListener("click", function () {
        haptic();
        var base = path.replace(/\/?$/, "/");
        var tab = q('a[href="' + base + 'saved/"]') || q(R.saved.savedTab);
        if (tab) tab.click(); else location.assign(base + "saved/");
      });
      document.body.appendChild(b);
    }
    check();
    savedTimers.push(setTimeout(check, 400), setTimeout(check, 1200));
  }

  /* ------------------------------------------------------------------ *
   * 7) Swift'in çağırdığı arayüz (yalnızca bu content world'de görünür)
   * ------------------------------------------------------------------ */
  window.__loopout = {
    version: VERSION,
    route: scheduleRoute,
    apply: function (next) {
      if (!next || typeof next !== "object") return;
      for (var k in next) {
        if (Object.prototype.hasOwnProperty.call(next, k)) S[k] = !!next[k];
      }
      applyAttrs();
      scheduleRoute();
    }
  };

  route();
})();
