/*
 * Loopout — oynatıcı köprüsü (player.js) — YALNIZCA Video sekmesi
 * ---------------------------------------------------------------------------
 * Neden sayfa dünyasında? YouTube'un oynatıcı API'si (seekTo, kalite, başlık…)
 * #movie_player öğesine SAYFANIN JavaScript'i tarafından eklenir; yalıtılmış
 * bir dünyadan bu fonksiyonlar görünmez. Bu yüzden bu dosya, filtre motorundan
 * (engine.js, yalıtılmış) AYRI olarak sayfa dünyasında çalışır.
 *
 * Güven sınırı (README → Tehdit modeli):
 *  - Kanal: messageHandlers.loopoutPlayer. Sayfa bu kanala sahte mesaj
 *    gönderebilir; bu yüzden Swift tarafı yalnızca tipi ve aralığı denetlenmiş
 *    oynatma durumunu kabul eder ve bununla yalnızca ekrandaki kontrolleri
 *    günceller. Ağ, dosya, ayar ya da başka bir yeteneğe erişim yoktur.
 *  - Swift → JS: yalnızca __loopoutPlayer.cmd(op, arg); op sabit bir listedir.
 *  - Tüm komutlar YouTube'un KENDİ oynatıcı API'sini kullanır.
 *  - Reklam oynarken sarma ve hız komutları REDDEDİLİR. Reklam atlatma YOK.
 *  - Arka planda oynatma ve PiP için YouTube'un kararına KARIŞILMAZ:
 *    sayfa videoyu duraklatırsa duraklar; disablePictureInPicture varsa PiP denenmez.
 *
 * Akıcılık: polling yok; durum medya olaylarında gönderilir, timeupdate yalnızca
 * native tam ekran açıkken (~4 Hz). Reklam durumu için tek, dar bir
 * MutationObserver yalnızca #movie_player'ın class özniteliğini izler.
 */
(function () {
  "use strict";
  if (window.__loopoutPlayer) return;
  var C = window.__LOOPOUT_PLAYER_CONFIG;
  if (!C || !C.rules) return;
  var PL = C.rules;
  var S = { mini: !!C.mini, native: C.native !== false, quality: C.quality || "auto" };
  var root = document.documentElement;

  function setAttr(name, on) {
    if (on) { if (!root.hasAttribute(name)) root.setAttribute(name, ""); }
    else if (root.hasAttribute(name)) root.removeAttribute(name);
  }

  function post(m) {
    var h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.loopoutPlayer;
    if (h) { try { h.postMessage(m); } catch (_) {} }
  }

  /* --------------------------- CSS (tam ekran / mini) --------------------------- */
  var FS = "html[data-lo-fs]";
  var css =
    FS + "," + FS + " body{overflow:hidden!important;background:#000!important}\n" +
    FS + " " + PL.container + "{position:fixed!important;inset:0!important;width:100vw!important;height:100vh!important;" +
    "max-height:none!important;margin:0!important;padding:0!important;transform:none!important;z-index:2147483646!important;background:#000!important}\n" +
    FS + " " + PL.container + " #player," + FS + " #" + PL.playerID + "," + FS + " #" + PL.playerID +
    " .html5-video-container{width:100%!important;height:100%!important;max-height:none!important;padding:0!important}\n" +
    FS + " " + PL.video + "{width:100%!important;height:100%!important;left:0!important;top:0!important;object-fit:contain!important}\n" +
    FS + "[data-lo-fill] " + PL.video + "{object-fit:cover!important}\n";
  for (var i = 0; i < PL.pageChrome.length; i++) css += FS + " " + PL.pageChrome[i] + "{display:none!important}\n";
  for (var c = 0; c < PL.controls.length; c++) {
    // Reklam sırasında YouTube'un kendi kontrolleri görünür kalır ("Reklamı atla" vb.)
    css += FS + ":not([data-lo-ad]) " + PL.controls[c] + "{display:none!important}\n";
  }
  var style = document.createElement("style");
  style.id = "loopout-player-style";
  style.textContent = css;
  root.appendChild(style);

  /* --------------------------- Durum --------------------------- */
  var P = { active: false, el: null, mo: null, ad: false, qFor: null, fsAt: 0,
            lastId: "", lastT: 0, lastTU: 0, miniStarted: false, touchY: null, touchX: 0, page: "" };
  function mp() { return document.getElementById(PL.playerID); }
  function vid() { return document.querySelector(PL.video); }
  function videoData() {
    var m = mp();
    try { return (m && m.getVideoData && m.getVideoData()) || {}; } catch (_) { return {}; }
  }

  function pageOf(p) {
    if (p === "/" || p === "") return "home";
    if (p.indexOf("/watch") === 0) return "watch";
    return "other";
  }

  function route() {
    var page = pageOf(location.pathname);
    if (page === P.page) return;
    var msg = { type: "page", page: page };
    if (P.page === "watch" && P.lastId) {
      msg.left = { id: P.lastId, t: P.lastT, playing: Date.now() - P.lastTU < 1500 };
    }
    P.page = page;
    post(msg);
    if (page === "watch") attachPlayer();
  }
  window.addEventListener("popstate", route);
  window.addEventListener("yt-navigate-finish", route);
  document.addEventListener("DOMContentLoaded", route);

  function attachPlayer() {
    var el = mp();
    if (!el || el === P.el) return;
    if (P.mo) P.mo.disconnect();
    P.el = el;
    P.mo = new MutationObserver(checkAd);
    P.mo.observe(el, { attributes: true, attributeFilter: ["class"] });
    checkAd();
  }
  function checkAd() {
    var on = !!(P.el && P.el.classList.contains(PL.adClass));
    if (on === P.ad) return;
    P.ad = on;
    setAttr("data-lo-ad", on);
    post({ type: "ad", on: on });
  }

  function postState(v, ev) {
    v = v || vid();
    if (!v) return;
    var d = v.duration, b = 0;
    try { if (v.buffered && v.buffered.length) b = v.buffered.end(v.buffered.length - 1); } catch (_) {}
    var data = videoData();
    post({
      type: "state", ev: ev || "",
      t: v.currentTime || 0, d: isFinite(d) ? d : 0, b: b,
      paused: !!v.paused, waiting: ev === "waiting", rate: v.playbackRate || 1,
      ad: P.ad, live: !!data.isLive,
      title: String(data.title || "").slice(0, 300), author: String(data.author || "").slice(0, 120),
      id: String(data.video_id || "").slice(0, 32),
      pip: pipSupported(v)
    });
  }

  // PiP: YouTube video öğesinde kapattıysa (disablePictureInPicture) HİÇ denenmez.
  // WebKit'te standart API'nin yanında iOS'un kendi sunum modu API'si de var.
  function pipSupported(v) {
    if (!v || v.disablePictureInPicture) return false;
    if (document.pictureInPictureEnabled) return true;
    try { return !!(v.webkitSupportsPresentationMode && v.webkitSupportsPresentationMode("picture-in-picture")); }
    catch (_) { return false; }
  }
  function inPiP(v) {
    return !!document.pictureInPictureElement || (v && v.webkitPresentationMode === "picture-in-picture");
  }
  function enterPiP(v) {
    if (!pipSupported(v) || inPiP(v)) return;
    try {
      if (v.webkitSetPresentationMode) { v.webkitSetPresentationMode("picture-in-picture"); return; }
    } catch (_) {}
    if (v.requestPictureInPicture) v.requestPictureInPicture().catch(function () {});
  }

  // Tercih edilen kalite: video başına bir kez, mevcut en uygun seviye
  var QORDER = ["hd2160", "hd1440", "hd1080", "hd720", "large", "medium", "small", "tiny"];
  function applyQuality() {
    var pref = S.quality;
    if (!pref || pref === "auto" || P.ad) return;
    var m = mp();
    if (!m || !m.getAvailableQualityLevels) return;
    var id = videoData().video_id;
    if (!id || id === P.qFor) return;
    var av = m.getAvailableQualityLevels() || [];
    var start = pref === "max" ? 0 : QORDER.indexOf(pref);
    if (start < 0) return;
    for (var i = start; i < QORDER.length; i++) {
      if (av.indexOf(QORDER[i]) !== -1) { m.setPlaybackQualityRange(QORDER[i], QORDER[i]); P.qFor = id; return; }
    }
  }

  function unmute(v) {
    var m = mp();
    try {
      if (m && m.isMuted && m.isMuted()) m.unMute();
      if (m && m.getVolume && m.getVolume() < 5) m.setVolume(100);
    } catch (_) {}
    v = v || vid();
    if (v && v.muted) v.muted = false;
  }

  ["play", "pause", "playing", "waiting", "ratechange", "durationchange",
   "loadedmetadata", "canplay", "seeked", "ended", "timeupdate", "progress"].forEach(function (ev) {
    document.addEventListener(ev, function (e) {
      var v = e.target;
      if (!v || v.tagName !== "VIDEO" || !v.matches || !v.matches(PL.video)) return;
      if (ev === "loadedmetadata" || ev === "playing") {
        attachPlayer(); applyQuality();
        if (!P.ad) { var vd = videoData(); if (vd.video_id) P.lastId = vd.video_id; }
      }
      if (ev === "timeupdate" && !P.ad) {
        P.lastT = v.currentTime || 0;
        if (!v.paused) P.lastTU = Date.now();
      }
      // Mini oynatıcı: kullanıcı açtı; yüklenince başlamadıysa bir kez başlat ve sesi aç
      if (S.mini && !P.miniStarted && (ev === "loadedmetadata" || ev === "canplay")) {
        P.miniStarted = true;
        if (v.paused) { var mm = mp(); if (mm && mm.playVideo) mm.playVideo(); else v.play(); }
      }
      if (S.mini && (ev === "playing" || ev === "play") && !P.ad) unmute(v);
      if ((ev === "timeupdate" || ev === "progress") && !P.active) return;
      postState(v, ev);
    }, true);
  });

  /* ------------------- Arka planda oynatma: kararı platform verir -------------------
   * iOS'un web motoru, uygulamadan çıkınca (kilit ekranında değil) videoyu kendisi
   * duraklatır. Bunu YouTube'un kendi duraklatmasından ayırt etmek için sayfanın
   * video.pause() çağrıları yalnızca ZAMANLANIR (davranış değişmez):
   *  - Duraklatmayı sayfanın kodu yaptıysa (ör. Premium olmayan hesapta YouTube) →
   *    ASLA sürdürülmez.
   *  - Duraklatma bir JS çağrısı olmadan geldiyse (motor) ve video çalıyorduysa →
   *    Swift arka plana geçince "bgResume" der, video sürer.
   * ---------------------------------------------------------------------------------- */
  var BG = { playing: false, enginePause: false, lastJsPause: 0 };
  var origPause = HTMLMediaElement.prototype.pause;
  HTMLMediaElement.prototype.pause = function () {
    if (this.matches && this.matches(PL.video)) BG.lastJsPause = Date.now();
    return origPause.apply(this, arguments);
  };
  document.addEventListener("pause", function (e) {
    var v = e.target;
    if (!v || v.tagName !== "VIDEO" || !v.matches || !v.matches(PL.video)) return;
    BG.enginePause = Date.now() - BG.lastJsPause > 250;
  }, true);

  /* --------------------------- Hareketler --------------------------- */
  function requestNativeFullscreen() {
    var now = Date.now();
    if (now - P.fsAt < 600) return;
    P.fsAt = now;
    post({ type: "fullscreen" });
  }

  // Oynatıcıyı aşağı kaydır → mini oynatıcı
  document.addEventListener("touchstart", function (e) {
    P.touchY = null;
    if (S.mini || P.active || P.page !== "watch" || e.touches.length !== 1) return;
    var t = e.target;
    if (!t || !t.closest || !t.closest(PL.container)) return;
    P.touchY = e.touches[0].clientY;
    P.touchX = e.touches[0].clientX;
  }, { capture: true, passive: true });

  document.addEventListener("touchend", function (e) {
    if (P.touchY !== null && e.changedTouches && e.changedTouches.length) {
      var dy = e.changedTouches[0].clientY - P.touchY;
      var dx = e.changedTouches[0].clientX - P.touchX;
      P.touchY = null;
      if (dy > 70 && Math.abs(dx) < 60) {
        var v = vid(), id = videoData().video_id;
        if (v && id && !P.ad) post({ type: "minimize", id: String(id).slice(0, 32), t: v.currentTime || 0 });
        return;
      }
    }
    if (!S.native || !e.target || !e.target.closest) return;
    if (e.target.closest(PL.fullscreenButton)) {
      e.preventDefault(); e.stopImmediatePropagation();
      requestNativeFullscreen();
    }
  }, true);
  document.addEventListener("click", function (e) {
    if (!S.native || !e.target || !e.target.closest) return;
    if (e.target.closest(PL.fullscreenButton)) {
      e.preventDefault(); e.stopImmediatePropagation();
      requestNativeFullscreen();
    }
  }, true);
  // iOS'un yerleşik tam ekranına girilirse çık ve native oynatıcıyı aç
  document.addEventListener("webkitbeginfullscreen", function (e) {
    if (!S.native || !e.target || e.target.tagName !== "VIDEO") return;
    try { e.target.webkitExitFullscreen(); } catch (_) {}
    requestNativeFullscreen();
  }, true);

  function captionsInfo() {
    var b = document.querySelector(PL.captionsButton);
    if (!b) return { available: false, on: false };
    var pressed = b.getAttribute("aria-pressed");
    var label = (b.getAttribute("aria-label") || "").toLowerCase();
    return { available: true, on: pressed === "true" || /açık|\bon\b/.test(label) };
  }

  function info() {
    var m = mp(), q = [], cur = "auto", rates = [], rate = 1;
    try {
      if (m) {
        q = m.getAvailableQualityLevels() || [];
        cur = m.getPlaybackQuality() || "auto";
        rates = m.getAvailablePlaybackRates() || [];
        rate = m.getPlaybackRate() || 1;
      }
    } catch (_) {}
    var c = captionsInfo();
    return { qualities: q, quality: cur, rates: rates, rate: rate,
             captionsAvailable: c.available, captionsOn: c.on, ad: P.ad };
  }

  var OPS = ["openWatch", "setActive", "toggle", "pause", "unmute", "seekBy", "seekTo",
             "rate", "quality", "captions", "fill", "pip", "pipEnter", "bgMark", "bgResume",
             "airplay", "info", "native"];

  function cmd(op, a) {
    if (OPS.indexOf(op) === -1) return null;
    if (op === "native") { S.native = !!a; return true; }
    if (op === "setActive") {
      P.active = !!a;
      setAttr("data-lo-fs", P.active);
      if (!P.active) setAttr("data-lo-fill", false);
      // Oynatıcı boyutunu yeni düzene göre yeniden hesaplasın (yön değişimi bitince)
      setTimeout(function () { window.dispatchEvent(new Event("resize")); }, 120);
      setTimeout(function () { window.dispatchEvent(new Event("resize")); }, 600);
      attachPlayer();
      postState(null, "active");
      return info();
    }
    if (op === "openWatch" && a && typeof a.id === "string" && /^[A-Za-z0-9_-]{6,20}$/.test(a.id)) {
      // Sayfa içi gezinme: YouTube'un yönlendiricisi bağlantı tıklamasını yakalar;
      // &t= ile video kaldığı saniyeden sürer.
      var link = document.createElement("a");
      link.href = "/watch?v=" + a.id + "&t=" + Math.max(0, Math.floor(Number(a.t) || 0)) + "s";
      link.style.display = "none";
      document.body.appendChild(link);
      link.click();
      link.remove();
      return true;
    }
    var m = mp(), v = vid();
    if (!v) return info();
    // Reklam sırasında sarma ve hız değişikliği yok (reklam atlatma yok)
    if (P.ad && (op === "seekBy" || op === "seekTo" || op === "rate")) return info();
    switch (op) {
      case "toggle":
        if (v.paused) { if (m && m.playVideo) m.playVideo(); else v.play(); }
        else { if (m && m.pauseVideo) m.pauseVideo(); else v.pause(); }
        break;
      case "pause":
        if (!v.paused) { if (m && m.pauseVideo) m.pauseVideo(); else v.pause(); }
        break;
      case "unmute": unmute(v); break;
      case "seekBy":
        var to = Math.max(0, (v.currentTime || 0) + Number(a || 0));
        if (m && m.seekTo) m.seekTo(to, true); else v.currentTime = to;
        break;
      case "seekTo":
        if (m && m.seekTo) m.seekTo(Number(a || 0), true); else v.currentTime = Number(a || 0);
        break;
      case "rate":
        if (m && m.setPlaybackRate) m.setPlaybackRate(Number(a)); else v.playbackRate = Number(a);
        break;
      case "quality":
        if (m && m.setPlaybackQualityRange && QORDER.indexOf(a) !== -1) {
          m.setPlaybackQualityRange(a, a);
          P.qFor = videoData().video_id;
        }
        break;
      case "captions":
        var cb = document.querySelector(PL.captionsButton);
        if (cb) cb.click();
        break;
      case "fill": setAttr("data-lo-fill", !!a); break;
      case "pip":                       // düğme: aç / kapat
        if (inPiP(v)) {
          try { if (v.webkitSetPresentationMode) v.webkitSetPresentationMode("inline");
                else document.exitPictureInPicture().catch(function () {}); } catch (_) {}
        } else enterPiP(v);
        break;
      case "pipEnter":                  // uygulamadan çıkarken: yalnızca aç, asla kapatma
        if (!v.paused) enterPiP(v);
        break;
      case "bgMark":                    // uygulama arka plana geçiyor: o an çalıyor muydu?
        BG.playing = !v.paused && !P.ad;
        BG.enginePause = false;
        return BG.playing;
      case "bgResume":                  // arka planda: yalnızca motorun duraklattığını sürdür
        if (BG.playing && v.paused && BG.enginePause && !P.ad) {
          var pr = v.play();
          if (pr && pr.catch) pr.catch(function () {});
          BG.enginePause = false;
          return "resumed";
        }
        return v.paused ? (BG.enginePause ? "skip" : "page-paused") : "playing";
      case "airplay":
        if (v.webkitShowPlaybackTargetPicker) v.webkitShowPlaybackTargetPicker();
        break;
    }
    return info();
  }

  window.__loopoutPlayer = Object.freeze({ cmd: cmd, route: route });

  if (S.mini) {
    // Mini oynatıcı: sayfada yalnızca video görünsün
    P.active = true;
    setAttr("data-lo-fs", true);
    setAttr("data-lo-fill", true);
  }
  route();
})();
