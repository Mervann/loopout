<p align="center">
  <img src="Loopout/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="120" alt="Loopout ikonu">
</p>

<h1 align="center">Loopout</h1>

<p align="center">
  Fotoğraf ve video sosyal ağlarını bağımlılık döngüsü olmadan kullanmak için açık kaynak bir iPhone uygulaması.<br>
  <a href="#english">English below ↓</a>
</p>

> **Feragatname:** Loopout; Meta, Instagram, Google veya YouTube ile bağlantılı değildir; onların onayını almamıştır.
> Tüm marka adları sahiplerine aittir ve burada yalnızca uygulamanın hangi sitelerle çalıştığını anlatmak için geçer.

---

## Türkçe

### Ne işe yarar?

Loopout, Instagram ve YouTube'un **mobil web sürümlerini** tek bir uygulamada, iki ayrı sekmede açar. Sonsuz kaydırmaya
yönelik bölümleri gizler, işe yarayan kısımları olduğu gibi bırakır.

| Sekme | Gizlenenler (her biri Ayarlar'dan açılıp kapanır) | Kalanlar |
|---|---|---|
| **Fotoğraf** (instagram.com) | Reels sekmesi ve `/reels/` akışı · profillerdeki Reels sekmesi · Keşfet öneri ızgarası · *isteğe bağlı:* ana sayfa akışı | DM, arama, profil, paylaşım, Kaydedilenler (kendi profilinde kısayol) |
| **Video** (m.youtube.com) | Shorts sekmesi, rafları ve sonuçları (`/shorts/ID` → `/watch?v=ID`) · ana sayfa önerileri (açılış = Abonelikler) · izleme sayfasındaki öneriler · video sonu ekranı · *isteğe bağlı:* yorumlar | Arama, abonelikler, kanallar, izleme, oynatma listeleri, geçmiş |

Varsayılan olarak filtrelerin hepsi açıktır. İstekte "isteğe bağlı" olarak geçen iki filtre (Fotoğraf ana sayfa akışı ve Video
yorumları) kapalı başlar.

<p align="center">
  <img src="docs/screenshots/iphone-photo-feed.png" width="200" alt="Fotoğraf sekmesi: Reels sekmesi yok / Photo tab without Reels">
  <img src="docs/screenshots/iphone-video-subscriptions.png" width="200" alt="Video sekmesi: Abonelikler ile açılır, Shorts ve Ana sayfa yok / Video tab opens on Subscriptions">
</p>
<p align="center">
  <img src="docs/screenshots/iphone-settings-filters.png" width="200" alt="Ayarlar: filtreler / Settings: filters">
  <img src="docs/screenshots/iphone-settings-player.png" width="200" alt="Ayarlar: video oynatıcı / Settings: video player">
  <img src="docs/screenshots/iphone-settings-privacy.png" width="200" alt="Ayarlar: gizlilik / Settings: privacy">
</p>
<p align="center"><sub>Akış görüntülerinde başkalarının içeriği bulanıklaştırılmıştır. / Third-party content in feed screenshots is blurred.</sub></p>

### Native his

- Aşağı kaydırınca sekme çubuğu tamamen gizlenir, yukarı kaydırınca geri gelir (Safari'deki gibi): ekranın tamamı içeriğe kalır
- Soldan kaydırarak geri dönme, aşağı çekip yenileme (döner simge sayfa gerçekten yüklenene kadar döner)
- Sekme değişiminde ve site içi alt menüde hafif titreşim
- Pinch ve çift dokunma zoom'u kapalı; dokunma vurgusu ve uzun basma önizlemesi yok
- Beyaz ekran yerine sade bir açılış perdesi ve yumuşak geçiş
- "Uygulamada aç" afişleri gizlenir, uygulama/App Store yönlendirmeleri sessizce engellenir; dış bağlantılar Safari'de açılır
- Sekmeler arasında geçişte sayfa yeniden yüklenmez

### Video oynatıcı

- **Native tam ekran:** YouTube'un tam ekran düğmesi ya da telefonu yan çevirmek Loopout'un kendi oynatıcısını açar.
  Çift dokunuşla ±10 sn (art arda dokunuşlar birikir), basılı tutunca 2× hız, iki parmakla ekranı doldur/sığdır,
  aşağı kaydırınca çıkış. Kalite, oynatma hızı, altyazı, AirPlay ve ekran kilidi menüleri de var.
- **Mini oynatıcı:** Oynatıcıyı aşağı kaydırınca ya da video çalarken sayfadan çıkınca video köşede sürer; diğer sekmede
  gezinirken de görünür. Dokun: büyüt · sürükle: köşeye yerleştir · yana fırlat: kapat.
- **Arka planda oynatma (ekran kapalıyken ve uygulamadan çıkınca): kararı platform verir.** Uygulamadan çıkınca videoyu
  YouTube değil, iOS'un web motoru duraklatır. Loopout sayfanın `video.pause()` çağrılarını yalnızca zamanlar ve ikisini
  ayırt eder: duraklatmayı **YouTube'un kendi kodu** yaptıysa (ör. Premium olmayan hesap) video **asla** sürdürülmez;
  duraklatma motordan geldiyse ve video çalıyorduysa sürdürülür. Yani yalnızca YouTube'un zaten izin verdiği hesaplarda çalışır.
- **Resim içinde Resim:** YouTube'un mobil web oynatıcısı WKWebView içinde PiP'i desteklemediğini bildiriyor; PiP
  düğmesi bu yüzden pasif. Desteklendiği an (YouTube `disablePictureInPicture` koymadıysa) kendiliğinden çalışır.
- **Reklamlar:** Reklam sırasında sarma ve hız komutları reddedilir, Loopout'un kontrolleri çekilir ve YouTube'un kendi
  kontrolleri görünür. Reklam engelleme ya da atlatma yoktur.

### Kendi cihazına derleme (ücretsiz Apple ID ile)

1. Xcode'u kur ve Apple ID'ni ekle: **Xcode → Settings → Accounts**.
2. Depoyu klonla ve kişisel imza ayarlarını oluştur:
   ```bash
   git clone https://github.com/Mervann/loopout.git && cd loopout
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```
3. `Config/Local.xcconfig` içinde iki değeri doldur:
   - `LOOPOUT_BUNDLE_ID_PREFIX`: benzersiz bir önek, ör. `com.adin`
   - `DEVELOPMENT_TEAM`: 10 karakterlik Team ID (Xcode → Settings → Accounts'ta ekibinin yanında yazar)

   Bu dosya `.gitignore`'dadır, depoya girmez. Ekibi Xcode'un *Signing & Capabilities* ekranından **seçme**:
   Xcode o zaman Team ID'yi `project.pbxproj`'a yazar.
4. iPhone'da **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu**'nu aç.
5. `Loopout.xcodeproj`'u aç, üstten iPhone'unu seç, **▶︎ Run**.
6. İlk kurulumda iPhone'da: **Ayarlar → Genel → VPN ve Aygıt Yönetimi →** geliştirici sertifikana güven.

Paylaşılan scheme **Release** yapılandırmasıyla ve hata ayıklayıcı bağlı olmadan çalışır. Debug derlemede ve bağlı hata
ayıklayıcıyla WKWebView belirgin şekilde yavaş hissettirir.

> **7 günlük süre:** Ücretsiz Apple ID ile imzalanan uygulamalar 7 gün sonra açılmaz. Girişlerin ve ayarların silinmez; Mac'te
> yeniden ▶︎ Run demen yeterli. Ücretsiz hesapta aynı anda en fazla 3 kendi uygulaman kurulu olabilir.

### Bilinen sınırlamalar

- **Seçiciler kırılgandır.** Siteler arayüzlerini sık değiştirir; bir bölüm yeniden görünürse güncellemen gereken her şey
  tek dosyadadır: [`Loopout/Rules/Rules.swift`](Loopout/Rules/Rules.swift). Her seçicinin neyi gizlediği yanında yazar.
- **Google girişi:** Google, gömülü web görünümlerinden yapılan girişleri engelleyebilir (`disallowed_useragent`). Loopout
  bunu aşmak için kendini Safari gibi göstermez; ayrıntılar ve alternatifler için [Güvenlik ve Gizlilik](#güvenlik-ve-gizlilik--tehdit-modeli).
- **Arka planda oynatma** yalnızca YouTube izin verdiğinde çalışır (ör. Premium); YouTube'un kendi duraklatmasına asla
  karışılmaz. **Resim içinde Resim** şu an YouTube'un WKWebView'daki oynatıcısında desteklenmiyor.
- **Reklam engelleme yoktur** ve eklenmeyecektir.
- Mobil web, resmî uygulamaların bazı özelliklerini (ör. hikâye görüntüleyen listesi) sunmaz; bunlar API gerektirdiği için eklenmez.
- Arayüz Türkçedir.

### Güvenlik ve Gizlilik / Tehdit Modeli

#### Tasarım ilkeleri
1. **Sunucusuz.** Loopout'un sunucusu, hesabı, analitiği, çökme raporlaması ya da üçüncü parti SDK'sı yoktur. Kodda tek bir
   `URLSession` çağrısı bulunmaz.
2. **Yalnızca görünüm.** Uygulama sitelerin kendi sayfalarını kullanıcının kendi oturumunda açar ve yalnızca neyin *görüneceğini*
   değiştirir: CSS ile gizleme ve basit adres yönlendirmesi.
3. **Hiçbir API, veri çekme ya da otomasyon yok.** Resmî ya da gizli hiçbir uç noktaya istek atılmaz; sayfadan veri okunup bir
   yere gönderilmez; beğeni, takip, yorum, mesaj gibi hiçbir etkileşim otomatik yapılmaz.

#### Neden API / scraping / otomasyon yok?
- **Hukuki ve kullanım koşulları:** Platformların koşulları yetkisiz veri toplamayı ve otomasyonu yasaklar. Görünümü
  kullanıcının cihazında değiştirmek, tarayıcı eklentilerinin yaptığıyla aynı kategoridedir.
- **Güvenlik:** API anahtarı ya da token saklanmadığı için çalınacak bir sır da yoktur.
- **Kimlik avı riskinin önlenmesi:** Uygulama şifre alanını hiçbir zaman kendisi çizmez; giriş her zaman platformun kendi sayfasında olur.

#### Veri akışı

```
iPhone
┌─────────────────────────────────────────────────────┐
│ Loopout                                             │
│  ┌──────────── WKWebView (sitenin kendi sayfası) ─┐  │
│  │  Sayfa JS'i (site)   │  engine.js ("loopout"   │  │ ──HTTPS──▶ instagram.com / youtube.com
│  │  şifre buraya yazılır│  içerik dünyası, yalıtık)│  │            ve kendi CDN'leri
│  └──────────────────────┴──────────┬──────────────┘  │
│                    {"type":"haptic"}│ (tek mesaj)     │
│                         BridgeHandler (Swift) ──▶ titreşim
│  UserDefaults: yalnızca filtre anahtarları (true/false)
└─────────────────────────────────────────────────────┘
```

- **Şifre doğrudan platforma gider.** Giriş formu sitenin kendi sayfasıdır; Loopout form alanlarını okumaz, klavye girdisini
  dinlemez, şifreyi görmez ve saklamaz.
- **Çerezler** WebKit'in sistem deposunda (`WKWebsiteDataStore.default()`) cihazda kalır; Loopout bunları okumaz.
- **Ayarlar** yalnızca `UserDefaults`'ta, true/false değerleri olarak tutulur.
- **Ağ trafiği** yalnızca kullanıcının açtığı siteler ve onların içerik sunucularıdır. Platform dışı her bağlantı Safari'ye
  devredilir; uygulama içinde açılmaz.

#### Saldırı yüzeyi

| Bileşen | Risk | Azaltım |
|---|---|---|
| **WKWebView** | Uzak, güvenilmeyen içerik çalıştırır | Sistem WebKit'i (iOS güncellemeleriyle yamalanır). Uygulama içinde yalnızca izin listesindeki alan adları açılır (`Rules.swift → internalHosts`); diğerleri Safari'ye gider. Özel şemalar (`instagram://`, `itms-apps://` …) ve App Store adresleri engellenir. |
| **Enjekte edilen JS (`engine.js`)** | Site kodu tarafından değiştirilebilir mi? | Motor ayrı bir **`WKContentWorld`** içinde çalışır. Sitenin JavaScript'i motorun değişkenlerine, `window.__loopout`'a ve köprüye **erişemez**. Motor ağ isteği yapmaz, sayfadan veri okuyup göndermez; yalnızca `<style>` ekler, `<html>` özniteliklerini değiştirir ve adres yönlendirir. |
| **Oynatıcı köprüsü (`player.js`)** | Sayfa dünyasında çalışır: YouTube'un oynatıcı API'si yalnızca orada görünür | Filtre motorundan ayrı, dar bir kanal (`loopoutPlayer`). Sayfa bu kanala sahte mesaj gönderebilir; bu yüzden Swift yalnızca tipi ve aralığı denetlenen oynatma durumunu (`PlayerMessage`) kabul eder ve bununla yalnızca ekrandaki kontrolleri günceller. Video kimliği `[A-Za-z0-9_-]{6,20}`, metinler kısaltılır, sayılar sonlu ve sınırlı. Swift → JS çağrıları sabit bir komut listesidir. Ağ, dosya ya da ayar yeteneği yoktur. |
| **Mini oynatıcı** | İkinci bir WKWebView | Aynı kurallar, aynı izin listesi ve aynı doğrulanan kanal; kullanıcı dokunuşlarını almaz. |
| **JS → Swift köprüsü** | Kötü niyetli bir sayfa native kodu tetikleyebilir mi? | Köprü yalnızca `loopout` içerik dünyasına kayıtlıdır; sayfanın kendi kodu onu göremez. Kabul edilen **tek** mesaj tam olarak `{"type":"haptic"}`'tir (fazladan alan varsa reddedilir). Mesaj ana çerçeveden ve izin verilen alan adından gelmelidir. 80 ms hız sınırı vardır. Köprü veri döndürmez; dosya, ağ ya da ayar erişimi yoktur. |
| **Swift → JS çağrıları** | Enjeksiyon | Filtre motorunda yalnızca `route()` ve `apply(json)`; oynatıcıda yalnızca `cmd(op, arg)`, `op` sabit bir listedir. Tüm argümanlar `JSONSerialization` ile üretilir, sayfa verisi içermez. |
| **Yönlendirme kuralları** | Açık yönlendirme | Hedefler `Rules.swift`'te sabittir ve yalnızca aynı site içinde yol değiştirir. |
| **Tedarik zinciri** | Bağımlılıkla gelen kötü kod | Hiçbir üçüncü parti paket yoktur (SPM / CocoaPods yok). |
| **Depo sızıntısı** | Team ID, e-posta, kişisel yol | `Config/Local.xcconfig` gitignore'dadır. `scripts/check-secrets.sh` push'tan önce Team ID, e-posta, kişisel yol, `xcuserdata`, IPA ve imza dosyası tarar. |

#### Olası riskler ve azaltımlar
- **Site arayüzü değişir ve gizlenen bölüm geri gelir.** Bu bir güvenlik değil işlev riskidir. Seçiciler tek dosyadadır ve
  her biri ayrı bir CSS kuralıdır: biri bozulursa diğerleri çalışmaya devam eder.
- **Kimlik avı (phishing) sayfası uygulama içinde açılır mı?** Yalnızca izin listesindeki alan adları uygulama içinde açılır;
  diğer her şey Safari'de açılır ve orada Safari'nin kendi uyarıları devrededir.
- **Cihaz ele geçirilirse:** Oturum çerezleri, Safari'de olduğu gibi cihazdadır. iOS veri koruması ve cihaz kilidi geçerlidir.
  Uygulama ek bir sır saklamaz.
- **Kullanıcı aracısı:** Loopout kullanıcı aracısını değiştirmez ve kendini Safari gibi göstermez. Bu yüzden bir platform
  gömülü görünümlere sınır koyarsa o sınır olduğu gibi kalır.
- **Hata ayıklama:** Web Inspector (`isInspectable`) yalnızca Debug derlemesinde açıktır.

#### Google girişi engellenirse alternatifler
| Seçenek | Artı | Eksi |
|---|---|---|
| Girişsiz kullanım | Hiçbir hile yok; arama ve izleme çalışır | Abonelikler ve geçmiş görünmez |
| Safari Web Uzantısı (aynı kurallarla) | Gerçek Safari'de çalışır, giriş sorunsuz; aynı `Rules.swift` mantığı uzantıya taşınabilir | Ayrı bir hedef gerekir; uygulama içi sekme deneyimi yerine Safari |
| Kullanıcı aracısını Safari gibi göstermek | — | **Yapılmaz:** platformun bilinçli kısıtını aşmak olur |

### Kuralları güncelleme
Tüm CSS seçicileri, sayfa türleri, yönlendirmeler ve alan adı listeleri [`Loopout/Rules/Rules.swift`](Loopout/Rules/Rules.swift)
dosyasındadır. [`engine.js`](Loopout/Web/engine.js) bu verileri JSON olarak alır ve içinde tek bir seçici yoktur.
Bir bölüm geri gelirse: Debug derlemesinde Mac Safari → Geliştir → [iPhone] → Loopout ile sayfayı incele, yeni etiket adını
bul ve ilgili gruba ekle. Ayardan bağımsız gizlenen öğeler (ör. "Uygulamayı Aç" düğmeleri) `alwaysHide` listesindedir.

Motorun birim testleri (jsdom):
```bash
cd tests/engine && npm install && npm test
```

### Lisans
[MIT](LICENSE). Gizlilik politikası: [PRIVACY.md](PRIVACY.md).

---

<a id="english"></a>

## English

> **Disclaimer:** Loopout is not affiliated with, endorsed by, or approved by Meta, Instagram, Google, or YouTube.
> All trademarks belong to their owners and are mentioned only to describe which sites the app works with.

### What it does
Loopout opens the **mobile web versions** of Instagram and YouTube in one iPhone app, in two tabs, and hides the parts
built for endless scrolling, while leaving everything useful in place.

| Tab | Hidden (each can be toggled in Settings) | Kept |
|---|---|---|
| **Photo** (instagram.com) | Reels tab and `/reels/` feed · Reels tab on profiles · Explore recommendation grid (search keeps working) · *optional:* home feed | DMs, search, profiles, sharing, Saved (shortcut on your own profile) |
| **Video** (m.youtube.com) | Shorts tab, shelves and results (`/shorts/ID` → `/watch?v=ID`) · home recommendations (opens on Subscriptions) · related videos on the watch page · end screen · *optional:* comments | Search, subscriptions, channels, watching, playlists, history |

All filters are on by default, except the two optional ones (Photo home feed and Video comments).

### Native feel
The tab bar hides completely when you scroll down and comes back when you scroll up (like Safari), so the content gets
the whole screen. Edge-swipe back, pull-to-refresh (the spinner keeps going until the page has actually loaded), light haptics on tab
changes and in-site bottom navigation, no pinch or double-tap zoom, no tap highlight or long-press preview, a calm
launch screen instead of a white flash, hidden "Open in app" banners, silently blocked app / App Store redirects, and
external links that open in Safari. Switching tabs never reloads a page.

### Video player
- **Native fullscreen:** YouTube's fullscreen button or rotating the phone opens Loopout's own player: double-tap ±10 s
  (taps stack), press-and-hold for 2×, pinch to fill/fit, swipe down to exit, plus quality, speed, captions, AirPlay and
  screen lock.
- **Mini player:** swipe the player down, or leave the page while a video plays, and it keeps going in a corner, even
  while you browse the other tab. Tap to expand, drag to a corner, fling sideways to close.
- **Background playback (screen off and after leaving the app): the platform decides.** When you leave the app, it's
  iOS's web engine, not YouTube, that pauses the video. Loopout only timestamps the page's `video.pause()` calls to tell
  the two apart: if **YouTube's own code** paused it (e.g. a non-Premium account), it is **never** resumed; if the engine
  paused a playing video, it resumes. So it only works where YouTube already allows background play.
- **Picture in Picture:** YouTube's mobile web player reports PiP as unsupported inside WKWebView, so the PiP button is
  inactive. If that changes (and YouTube doesn't set `disablePictureInPicture`), it works automatically.
- **Ads:** seeking and speed changes are refused during ads, Loopout's controls step aside, and YouTube's own controls
  show. No ad blocking or skipping.

### Build it for your own device (free Apple ID)
1. Install Xcode and add your Apple ID under **Xcode → Settings → Accounts**.
2. Clone the repo and create your personal signing config:
   ```bash
   git clone https://github.com/Mervann/loopout.git && cd loopout
   cp Config/Local.xcconfig.example Config/Local.xcconfig
   ```
3. Set `LOOPOUT_BUNDLE_ID_PREFIX` (e.g. `com.yourname`) and `DEVELOPMENT_TEAM` (your 10-character Team ID) in
   `Config/Local.xcconfig`. That file is gitignored. Don't pick the team in *Signing & Capabilities*: Xcode would then
   write your Team ID into `project.pbxproj`.
4. On the iPhone, turn on **Settings → Privacy & Security → Developer Mode**.
5. Open `Loopout.xcodeproj`, select your iPhone, press **▶︎ Run**.
6. On first install, trust your developer certificate in **Settings → General → VPN & Device Management**.

The shared scheme runs the **Release** configuration with no debugger attached; WKWebView feels noticeably slower in
Debug with a debugger attached.

> **7-day limit:** apps signed with a free Apple ID stop launching after 7 days. Your logins and settings are kept;
> just press ▶︎ Run again. A free account can have at most 3 of your own apps installed at once.

### Known limitations
- **Selectors are fragile.** Sites change their markup often. Everything you would need to update lives in one file,
  [`Loopout/Rules/Rules.swift`](Loopout/Rules/Rules.swift), with a comment on what each selector hides.
- **Google sign-in** may be blocked inside embedded web views (`disallowed_useragent`). Loopout does not disguise itself as
  Safari to get around this; see the alternatives below.
- **Background playback** works only when YouTube allows it (e.g. Premium); YouTube's own pause is never overridden.
  **Picture in Picture** is currently unsupported by YouTube's player inside WKWebView.
- **No ad blocking**, now or later.
- The mobile web doesn't offer some official app features (e.g. story viewer lists); these need an API and won't be added.
- The UI is in Turkish.

### Security & Privacy / Threat model

**Principles:** no server, no accounts, no analytics, no crash reporting, no third-party SDKs, and not a single
`URLSession` call. The app only changes what is *displayed* on the sites' own pages, in the user's own session, on the
user's own device. No official or private APIs, no scraping, and no automated likes, follows, comments or messages.

**Why no API, scraping or automation?** The platforms' terms forbid unauthorised data collection and automation. No
tokens or API keys are stored, so there is no secret to steal. And the app never renders its own password field, which
removes a phishing vector: sign-in always happens on the platform's own page.

**Data flow:** passwords are typed into the platform's own page and go straight to the platform. Loopout never reads form
fields or keystrokes. Cookies stay in WebKit's system store on the device. Settings are on/off values in
`UserDefaults`. Network traffic is limited to the sites the user opens and their CDNs; every off-platform link is handed
to Safari.

**Attack surface**

| Component | Risk | Mitigation |
|---|---|---|
| WKWebView | Runs untrusted remote content | System WebKit, patched with iOS updates. Only allow-listed hosts stay in-app (`Rules.swift → internalHosts`); everything else goes to Safari. Custom schemes and App Store URLs are blocked. |
| Injected JS (`engine.js`) | Could the site tamper with it? | Runs in a separate **`WKContentWorld`**. Page scripts can't see its variables, `window.__loopout`, or the bridge. It makes no network requests and exfiltrates nothing; it only adds a `<style>`, toggles `<html>` attributes, and redirects paths. |
| Player bridge (`player.js`) | Runs in the page world, the only place YouTube's player API is visible | A separate, narrow channel (`loopoutPlayer`). Since the page can forge messages on it, Swift accepts only type- and range-checked playback state (`PlayerMessage`) and uses it solely to update on-screen controls. Video IDs must match `[A-Za-z0-9_-]{6,20}`, strings are truncated, numbers must be finite and bounded. Swift → JS calls are a fixed command list. No network, file or settings capability. |
| Mini player | A second WKWebView | Same rules, same allow-list, same validated channel; it receives no user touches. |
| JS → Swift bridge | Could a malicious page trigger native code? | Registered only in the `loopout` content world, so it's invisible to page scripts. The **only** accepted message is exactly `{"type":"haptic"}`; anything with extra fields is rejected. It must come from the main frame of an allow-listed host, and it's rate-limited to one per 80 ms. It returns nothing and has no file, network, or settings access. |
| Swift → JS calls | Injection | The filter engine only gets `route()` and `apply(json)`; the player only gets `cmd(op, arg)` with `op` from a fixed list. All arguments are built with `JSONSerialization` and contain no page data. |
| Redirect rules | Open redirect | Targets are constants in `Rules.swift` and only change the path within the same site. |
| Supply chain | Malicious dependency | Zero third-party packages. |
| Repo leakage | Team ID, email, local paths | `Config/Local.xcconfig` is gitignored; `scripts/check-secrets.sh` scans for Team IDs, emails, local paths, `xcuserdata`, IPAs, and signing files before pushing. |

**Residual risks:** markup changes can bring hidden sections back. That is a functional risk, not a security one, and
each selector is its own CSS rule, so one breaking doesn't take the others down. Phishing pages can't load in-app because
non-allow-listed hosts open in Safari, with Safari's own warnings. On a compromised device, session cookies are as
exposed as in Safari, and iOS Data Protection applies. The user agent is never spoofed. Web Inspector is enabled only in
Debug builds.

**If Google blocks sign-in:** you can use the Video tab signed out (search and watching still work), or port the same
rules to a Safari Web Extension, which runs in real Safari where sign-in works. Spoofing the user agent is not an option,
because it would circumvent a deliberate platform restriction.

### Updating the rules
All selectors, page types, redirects, and host lists are in [`Loopout/Rules/Rules.swift`](Loopout/Rules/Rules.swift).
[`engine.js`](Loopout/Web/engine.js) receives them as JSON and contains no selectors of its own. Engine unit tests:
`cd tests/engine && npm install && npm test`.

### License
[MIT](LICENSE). Privacy policy: [PRIVACY.md](PRIVACY.md).
