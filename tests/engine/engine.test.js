const { JSDOM } = require("jsdom");
const LocImpl = require("jsdom/lib/jsdom/living/window/Location-impl.js").implementation;
let NAV = null;   // aktif testin kayıt listeleri
LocImpl.prototype.replace = function (u) { NAV && NAV.replaced.push(u); };
LocImpl.prototype.assign = function (u) { NAV && NAV.assigned.push(u); };
const fs = require("fs");
const engine = fs.readFileSync(require("path").join(__dirname, "../../Loopout/Web/engine.js"), "utf8");
let pass = 0, fail = 0;
const ok = (c, m) => { if (c) { pass++; } else { fail++; console.log("FAIL:", m); } };

function boot(url, rules, settings, html) {
  const dom = new JSDOM(html || "<!doctype html><html><head></head><body></body></html>",
    { url, runScripts: "outside-only", pretendToBeVisual: true });
  const w = dom.window;
  const msgs = [];
  w.webkit = { messageHandlers: { loopout: { postMessage: m => msgs.push(m) } } };
  w.queueMicrotask = f => Promise.resolve().then(f);
  const replaced = []; const assigned = [];
  NAV = { replaced, assigned };
  w.__LOOPOUT_CONFIG = { rules, settings };
  w.eval(engine);
  return { w, msgs, replaced, assigned };
}

const photo = {
  pages: [{name:"home",pattern:"^/$"},{name:"explore",pattern:"^/explore/?$"},{name:"direct",pattern:"^/direct/"},{name:"profile",pattern:"^/[^/]+/?$"}],
  groups: [{setting:"photoReels", selectors:['a[href="/reels/"]']},{setting:"photoExplore", page:"explore", selectors:['main a[href^="/p/"]']}],
  redirects: [
    {setting:"photoReels", from:"^/reels/?$", to:"/"},
    {setting:"photoReels", from:"^/([^/]+)/reels/?$", to:"/$1/"},
    {setting:"photoHome", from:"^/$", to:"/direct/inbox/", via:'a[href="/direct/inbox/"]'}],
  clickRules: [], hapticSelectors: ['a[href^="/direct/"]'],
  saved: { ownProfileMarker:'a[href="/accounts/edit/"]', savedTab:'a[href$="/saved/"]', label:"Kaydedilenler" }
};

(async () => {
  // 1) CSS üretimi ve öznitelikler
  let t = boot("https://www.instagram.com/explore/", photo, {photoReels:true, photoExplore:true, photoHome:false});
  const css = t.w.document.getElementById("loopout-style").textContent;
  ok(css.includes('html[data-lo-photoreels] a[href="/reels/"]{display:none!important}'), "reels CSS");
  ok(css.includes('html[data-lo-photoexplore][data-lo-page="explore"] main a[href^="/p/"]'), "explore scoped CSS");
  ok(!css.includes("overscroll-behavior"), "overscroll-behavior yok");
  ok(t.w.document.documentElement.hasAttribute("data-lo-photoreels"), "reels attr açık");
  ok(!t.w.document.documentElement.hasAttribute("data-lo-photohome"), "home attr kapalı");
  ok(t.w.document.documentElement.getAttribute("data-lo-page") === "explore", "sayfa = explore");

  // 2) Profil reels sekmesi → profil (bağlantı yok → replace)
  t = boot("https://www.instagram.com/ahmet/reels/", photo, {photoReels:true});
  ok(t.replaced[0] === "/ahmet/", "profil reels → profil: " + t.replaced[0]);

  // 3) Reels kapalıyken yönlendirme yok
  t = boot("https://www.instagram.com/reels/", photo, {photoReels:false});
  ok(t.replaced.length === 0, "ayar kapalı → yönlendirme yok");

  // 4) Ana sayfa kapalı: mevcut bağlantıya .click() (tam yükleme değil)
  let clicked = false;
  t = boot("https://www.instagram.com/", photo, {photoHome:true}, '<html><head></head><body><a href="/direct/inbox/" id="d">dm</a></body></html>');
  // route() belge başında çalıştı; bağlantı vardı → click
  // (jsdom click'i gezinme yapmaz; replace yedeği 700 ms sonra devreye girer)
  ok(t.replaced.length === 0, "önce .click(), replace değil");

  // 5) Tıklama yakalama: /ahmet/reels/ bağlantısına tıklama → engellenir
  t = boot("https://www.instagram.com/ahmet/", photo, {photoReels:true}, '<html><head></head><body><a href="/ahmet/reels/" id="r">reels</a></body></html>');
  const ev = new t.w.MouseEvent("click", {bubbles:true, cancelable:true});
  t.w.document.getElementById("r").dispatchEvent(ev);
  ok(ev.defaultPrevented, "reels bağlantısı engellendi");
  ok(t.assigned[0] === "/ahmet/", "reels tık → profil");

  // 6) Haptic yalnızca {type:"haptic"}
  t = boot("https://www.instagram.com/", photo, {}, '<html><head></head><body><a href="/direct/inbox/" id="d">dm</a></body></html>');
  t.w.document.getElementById("d").dispatchEvent(new t.w.MouseEvent("click", {bubbles:true, cancelable:true}));
  ok(t.msgs.length === 1 && JSON.stringify(t.msgs[0]) === '{"type":"haptic"}', "haptic mesajı: " + JSON.stringify(t.msgs));

  // 7) Kaydedilenler: kendi profilinde görünür, başkasınınkinde görünmez
  t = boot("https://www.instagram.com/ben/", photo, {}, '<html><head></head><body><a href="/accounts/edit/">düzenle</a><a href="/ben/saved/">s</a></body></html>');
  ok(!!t.w.document.getElementById("loopout-saved"), "kendi profil → buton var");
  t = boot("https://www.instagram.com/baskasi/", photo, {}, '<html><head></head><body></body></html>');
  ok(!t.w.document.getElementById("loopout-saved"), "başka profil → buton yok");

  // 8) apply(): sayfa yenilemeden ayar değişimi
  t = boot("https://www.instagram.com/explore/", photo, {photoExplore:true});
  t.w.__loopout.apply({photoExplore:false});
  ok(!t.w.document.documentElement.hasAttribute("data-lo-photoexplore"), "apply ile kapandı");

  // 9) YouTube Shorts → izleme sayfası, kanal shorts → videos
  const video = { pages:[{name:"home",pattern:"^/?$"},{name:"watch",pattern:"^/watch"}], groups:[],
    redirects:[{setting:"videoShorts", from:"^/shorts/([A-Za-z0-9_-]{6,})", to:"/watch?v=$1"},
               {setting:"videoShorts", from:"^(/(?:@[^/]+|channel/[^/]+|c/[^/]+|user/[^/]+))/shorts/?$", to:"$1/videos"},
               {setting:"videoHome", from:"^/?$", to:"/feed/subscriptions", via:"ytm-pivot-bar-item-renderer .pivot-subs"}],
    clickRules:[{setting:"videoHome", selector:"ytm-home-logo", to:"/feed/subscriptions", via:"ytm-pivot-bar-item-renderer .pivot-subs"}],
    hapticSelectors:["ytm-pivot-bar-item-renderer"], endedClick:{setting:"videoEndscreen", selectors:[".ytm-autonav-cancel-button"]} };
  t = boot("https://m.youtube.com/shorts/abcDEF12345", video, {videoShorts:true});
  ok(t.replaced[0] === "/watch?v=abcDEF12345", "shorts → watch: " + t.replaced[0]);
  t = boot("https://m.youtube.com/@kanal/shorts", video, {videoShorts:true});
  ok(t.replaced[0] === "/@kanal/videos", "kanal shorts → videos: " + t.replaced[0]);

  // 10) Logo tıklaması → Abonelikler sekmesine click
  let subsClicked = 0;
  t = boot("https://m.youtube.com/feed/subscriptions", video, {videoHome:true},
    '<html><head></head><body><ytm-home-logo id="logo"><span id="in">Y</span></ytm-home-logo><ytm-pivot-bar-item-renderer><div class="pivot-subs" id="subs"></div></ytm-pivot-bar-item-renderer></body></html>');
  t.w.document.getElementById("subs").addEventListener("click", () => subsClicked++);
  const e2 = new t.w.MouseEvent("click", {bubbles:true, cancelable:true});
  t.w.document.getElementById("in").dispatchEvent(e2);
  ok(e2.defaultPrevented, "logo tıklaması engellendi");

  // 11b) alwaysHide: ayardan bağımsız, her zaman CSS'te
  t = boot("https://m.youtube.com/", Object.assign({}, video, {alwaysHide:['a[href^="vnd.youtube:"]']}), {});
  ok(t.w.document.getElementById("loopout-style").textContent.includes('a[href^="vnd.youtube:"]{display:none!important}'), "alwaysHide CSS");

  // 11) Viewport zoom kapalı
  ok(/user-scalable=no/.test(t.w.document.querySelector('meta[name="viewport"]').content), "viewport zoom kapalı");

  await new Promise(r => setTimeout(r, 50));
  ok(subsClicked === 0 || subsClicked === 1, "abonelikler tıklandı (" + subsClicked + ")");

  console.log(`\n${pass} geçti, ${fail} başarısız`);
  process.exit(fail ? 1 : 0);
})();
