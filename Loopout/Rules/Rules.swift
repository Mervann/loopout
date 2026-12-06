import Foundation

// ============================================================================
//  Rules.swift — Loopout'un TEK kural dosyası
// ----------------------------------------------------------------------------
//  Sitelerin arayüzü değiştiğinde güncellenmesi gereken HER ŞEY burada:
//    • CSS seçicileri (neyin gizlendiği)
//    • URL kuralları (hangi adresin nereye yönlendirildiği)
//    • Hangi alan adlarının uygulama içinde kaldığı
//    • Sessizce engellenen "uygulamada aç" / App Store bağlantıları
//
//  engine.js bu dosyadaki verileri JSON olarak alır; içinde tek bir seçici
//  ya da adres YOKTUR. Yani bir şey bozulursa yalnızca bu dosyaya bakılır.
//
//  İlke: Gizleme yalnızca CSS ile (display:none) yapılır. Ağ isteği yok,
//  API yok, veri çekme yok, otomatik beğeni/takip/yorum yok.
// ============================================================================

/// Bir ayara bağlı CSS gizleme grubu.
struct HideGroup: Encodable {
    /// Bu grubu açıp kapatan ayar.
    let setting: FilterKey
    /// Yalnızca bu sayfa türünde uygula (nil = her sayfa).
    let page: String?
    /// Her seçici ayrı bir CSS kuralına dönüşür: biri geçersizleşirse diğerleri çalışmaya devam eder.
    let selectors: [String]
}

/// Adres kuralı: `from` ile eşleşen yol `to` adresine gönderilir.
/// Hem tam sayfa yüklemelerinde (Swift) hem sayfa içi gezinmede (engine.js) kullanılır.
struct RedirectRule: Encodable {
    let setting: FilterKey
    /// location.pathname üzerinde çalışan düzenli ifade ($1, $2 … `to` içinde kullanılabilir).
    let from: String
    let to: String
    /// Varsa: yönlendirme bu öğeye .click() gönderilerek yapılır (sitenin kendi router'ı, tam yükleme yok).
    let via: String?
}

/// Sayfadaki belirli bir öğeye tıklanınca bağlantı yerine başka bir yere gitme kuralı
/// (ör. YouTube logosu ana sayfa yerine Abonelikler'e).
struct ClickRule: Encodable {
    let setting: FilterKey
    let selector: String
    let to: String
    let via: String?
}

/// Sayfa türü: `<html data-lo-page="...">` olarak işaretlenir; CSS kuralları buna göre kapsamlanır.
/// Yatay kaydırma kısayolu (Instagram uygulamasındaki gibi): belirtilen yolda parmağı
/// yatay kaydırınca hedef sayfaya, sitenin kendi bağlantısına tıklayarak geçilir.
struct SwipeNav: Encodable {
    /// Hangi yolda geçerli (düzenli ifade).
    let fromPath: String
    /// "left" (parmak sola) ya da "right" (parmak sağa).
    let direction: String
    let to: String
    /// Tıklanacak site içi bağlantı.
    let via: String
    /// Bu öğelerin içinde başlayan kaydırmalar yok sayılır (ör. çok fotoğraflı gönderi kaydırıcısı).
    let ignoreInside: [String]
}

/// Profil fotoğrafı önizlemesi: belirtilen sayfada, seçiciye uyan görüntüye basılı tutulunca açılır.
struct AvatarPreview: Encodable {
    let page: String
    let image: String
    /// Basılı tutma süresi (ms). Kısa dokunuş sitenin kendi davranışına (ör. hikâye) bırakılır.
    let holdMs: Int
}

struct PageRule: Encodable {
    let name: String
    let pattern: String
}

/// Kendi profilinde "Kaydedilenler" kısayolu (yalnızca Fotoğraf sekmesi).
struct SavedShortcut: Encodable {
    /// Yalnızca KENDİ profilinde görünen öğe ("Profili düzenle" bağlantısı).
    let ownProfileMarker: String
    /// Profildeki "Kaydedilenler" sekmesi; varsa ona tıklanır.
    let savedTab: String
    let label: String
}

/// Video bitince tıklanacak "otomatik oynatmayı iptal et" düğmeleri.
struct EndedClick: Encodable {
    let setting: FilterKey
    let selectors: [String]
}

/// Kısa bağlantı dönüşümü (ör. youtu.be/ID → izleme sayfası). Yalnızca tam sayfa yüklemelerinde (Swift).
struct HostRewrite: Encodable {
    let host: String
    let pathPattern: String
    let to: String
}

/// Native oynatıcının kullandığı YouTube oynatıcı öğeleri (yalnızca Video sekmesi).
/// player.js bunları sayfa dünyasında kullanır; içinde sabit seçici yoktur.
struct PlayerRules: Encodable {
    /// YouTube'un oynatıcı nesnesi (id). playVideo/seekTo/setPlaybackRate… API'si burada.
    let playerID: String
    let video: String
    let container: String
    /// YouTube'un kendi kontrol katmanı — native tam ekranda gizlenir (reklam sırasında HARİÇ)
    let controls: [String]
    /// YouTube'un tam ekran düğmesi — yakalanıp native oynatıcı açılır
    let fullscreenButton: String
    /// Altyazı düğmesi — altyazıyı YouTube'un kendi mantığıyla aç/kapat
    let captionsButton: String
    /// Reklam oynarken oynatıcıya eklenen sınıf: bu sırada sarma/hız komutları REDDEDİLİR
    let adClass: String
    /// Tam ekranda gizlenen sayfa çubukları
    let pageChrome: [String]
    /// İzleme sayfası adresi: {id} ve {t} (saniye) yerleştirilir. Mini oynatıcı kullanır.
    let watchURLTemplate: String

    func watchURL(id: String, at seconds: Double) -> URL? {
        URL(string: watchURLTemplate
            .replacingOccurrences(of: "{id}", with: id)
            .replacingOccurrences(of: "{t}", with: String(max(0, Int(seconds)))))
    }
}

struct PlatformRules: Encodable {
    let id: String
    /// Yönlendirme kurallarının uygulandığı ana alan adı (alt alan adları dahil, accounts.* hariç).
    let primaryHost: String
    let startURL: URL
    /// Ana sayfa akışı gizliyken açılış adresi.
    let focusedStartURL: URL
    /// Uygulama içinde açılan alan adları (alt alan adları dahil). Diğer her şey Safari'de açılır.
    let internalHosts: [String]
    /// Bölgesel alan adları için düzenli ifadeler (ör. google.com.tr).
    let internalHostPatterns: [String]
    let hostRewrites: [HostRewrite]
    let pages: [PageRule]
    let groups: [HideGroup]
    /// Ayardan bağımsız, HER ZAMAN gizlenen öğeler ("uygulamada aç" afişleri gibi).
    let alwaysHide: [String]
    let redirects: [RedirectRule]
    let clickRules: [ClickRule]
    /// Dokununca hafif titreşim veren site içi alt menü öğeleri.
    let hapticSelectors: [String]
    let saved: SavedShortcut?
    let endedClick: EndedClick?
    let player: PlayerRules?
    /// Profil fotoğrafına basılı tutunca büyütülmüş önizleme. Sayfanın zaten yüklediği
    /// görüntü kopyalanır; daha yüksek çözünürlük istenmez, yeni bir ağ isteği yapılmaz.
    var avatarPreview: AvatarPreview? = nil
    /// Tam ekran sayfalar (yol için düzenli ifade): burada Loopout'un alt sekme çubuğu gizlenir,
    /// böylece sitenin kendi alt kontrolleri (mesaj yazma alanı, hikâye yanıtı) erişilebilir kalır.
    var immersivePaths: [String] = []
    var swipeNav: [SwipeNav] = []

    func startURL(for settings: [FilterKey: Bool]) -> URL {
        let homeKey: FilterKey = id == "photo" ? .photoHome : .videoHome
        return settings[homeKey] == true ? focusedStartURL : startURL
    }
}

enum Rules {

    // MARK: - Her iki platform için ortak

    /// Sessizce engellenen şemalar ("uygulamada aç", App Store).
    static let blockedSchemes: Set<String> = [
        "instagram", "fb", "fb-messenger",
        "youtube", "vnd.youtube", "intent",
        "itms", "itms-apps", "itms-appss", "itmss"
    ]

    /// Sessizce engellenen alan adları (App Store sayfaları).
    static let blockedHosts: [String] = ["apps.apple.com", "itunes.apple.com"]

    // MARK: - Fotoğraf sekmesi (instagram.com mobil web)

    static let photo = PlatformRules(
        id: "photo",
        primaryHost: "instagram.com",
        startURL: URL(string: "https://www.instagram.com/")!,
        focusedStartURL: URL(string: "https://www.instagram.com/direct/inbox/")!,
        internalHosts: [
            "instagram.com",        // site ve giriş
            "cdninstagram.com",     // görseller / videolar (CDN)
            "facebook.com",         // bazı giriş ve güvenlik doğrulama adımları
            "fbcdn.net"             // CDN
        ],
        internalHostPatterns: [],
        hostRewrites: [],
        pages: [
            PageRule(name: "home", pattern: "^/$"),
            PageRule(name: "explore", pattern: "^/explore/?$"),          // yalnızca Keşfet ana ızgarası; /explore/tags/… arama sonucu sayılır
            PageRule(name: "direct", pattern: "^/direct/"),
            PageRule(name: "profile", pattern: "^/[^/]+/?$")
        ],
        groups: [
            HideGroup(setting: .photoReels, page: nil, selectors: [
                // Alt menüdeki Reels sekmesi
                #"a[href="/reels/"]"#,
                // /reels/ akışına giden diğer bağlantılar
                #"a[href^="/reels/"]"#,
                // Profillerdeki "Reels" sekmesi (ör. /kullanici/reels/)
                #"a[role="tab"][href$="/reels/"]"#,
                #"a[href$="/reels/"][aria-selected]"#
            ]),
            HideGroup(setting: .photoExplore, page: "explore", selectors: [
                // Keşfet öneri ızgarasındaki gönderi ve reel kutucukları.
                // Arama kutusu ve arama sonuçları (hesap listesi) GİZLENMEZ.
                #"main a[href^="/p/"]"#,
                #"main a[href^="/reel/"]"#,
                // Izgara yüklenirken görünen yer tutucu kutular
                #"main [data-visualcompletion="loading-state"]"#
            ]),
            HideGroup(setting: .photoHome, page: "home", selectors: [
                // Ana sayfa akışındaki gönderiler ve "önerilen gönderiler".
                // Normalde zaten /direct/inbox/'a yönlendirilir; bu kural yönlendirme
                // tamamlanana kadar akışın bir an bile görünmemesi için yedektir.
                "main article",
                #"main [role="feed"]"#
            ]),
        ],
        alwaysHide: [
            // "Uygulamayı kullan" afişi (alttaki çubuk; 2026-12 doğrulandı). Tıklansa bile
            // instagram:// ve App Store yönlendirmesi Swift tarafında sessizce engellenir.
            "._acc8._abpk",
            // App Store'a ve uygulamaya giden bağlantılar
            #"a[href*="apps.apple.com"]"#,
            #"a[href*="itunes.apple.com"]"#,
            #"a[href^="instagram:"]"#
        ],
        redirects: [
            // Reels akışı → ana sayfa (ana sayfa da kapalıysa mesajlar)
            RedirectRule(setting: .photoReels, from: "^/reels/?$", to: "/", via: nil),
            RedirectRule(setting: .photoReels, from: "^/reels/.+", to: "/", via: nil),
            // Profilin Reels sekmesi → profilin kendisi
            RedirectRule(setting: .photoReels, from: "^/([^/]+)/reels/?$", to: "/$1/", via: nil),
            // Ana sayfa akışı kapalı → mesajlar (alt menüdeki mevcut bağlantıya tıklanır)
            RedirectRule(setting: .photoHome, from: "^/$", to: "/direct/inbox/", via: #"a[href="/direct/inbox/"]"#)
        ],
        clickRules: [],
        hapticSelectors: [
            #"a[href="/"]"#,
            #"a[href="/explore/"]"#,
            #"a[href^="/direct/"]"#,
            #"a[href="/create/select/"]"#,
            #"a[href^="/accounts/activity"]"#
        ],
        saved: SavedShortcut(
            ownProfileMarker: #"a[href="/accounts/edit/"]"#,
            savedTab: #"a[href$="/saved/"]"#,
            label: "Kaydedilenler"
        ),
        endedClick: nil,
        player: nil,
        avatarPreview: AvatarPreview(
            page: "profile",
            // Profil başlığındaki fotoğraf (kendi profilinde de başkasınınkinde de)
            image: "header img[alt]",
            holdMs: 300
        ),
        immersivePaths: [
            "^/stories/",           // hikâye görüntüleyici
            "^/direct/t/",          // bir sohbetin içi
            "^/direct/new"          // yeni mesaj
        ],
        swipeNav: [
            // Ana sayfada sola kaydır → mesajlar
            SwipeNav(fromPath: "^/$", direction: "left", to: "/direct/inbox/",
                     via: #"a[href="/direct/inbox/"]"#,
                     ignoreInside: ["article ul", #"[role="dialog"]"#, "input", "textarea"]),
            // Mesaj kutusunda sağa kaydır → ana sayfa
            SwipeNav(fromPath: "^/direct/inbox/?$", direction: "right", to: "/",
                     via: #"a[href="/"]"#,
                     ignoreInside: [#"[role="dialog"]"#, "input", "textarea"])
        ]
    )

    // MARK: - Video sekmesi (m.youtube.com)

    static let video = PlatformRules(
        id: "video",
        primaryHost: "youtube.com",
        startURL: URL(string: "https://m.youtube.com/")!,
        focusedStartURL: URL(string: "https://m.youtube.com/feed/subscriptions")!,
        internalHosts: [
            "youtube.com", "youtu.be", "youtube-nocookie.com",
            "ytimg.com", "ggpht.com", "googlevideo.com",     // görseller ve video akışı (CDN)
            "google.com", "gstatic.com", "googleusercontent.com", "googleapis.com"  // giriş akışı
        ],
        internalHostPatterns: [
            #"(^|\.)google\.[a-z.]+$"#                         // bölgesel giriş alanları (google.com.tr…)
        ],
        hostRewrites: [
            // Paylaşım kısa bağlantısı youtu.be/ID → izleme sayfası
            HostRewrite(host: "youtu.be", pathPattern: "^/([A-Za-z0-9_-]{6,})", to: "https://m.youtube.com/watch?v=$1")
        ],
        pages: [
            PageRule(name: "home", pattern: "^/?$"),
            PageRule(name: "watch", pattern: "^/watch"),
            PageRule(name: "shorts", pattern: "^/shorts/"),
            PageRule(name: "results", pattern: "^/results"),
            PageRule(name: "subscriptions", pattern: "^/feed/subscriptions")
        ],
        groups: [
            HideGroup(setting: .videoShorts, page: nil, selectors: [
                // Alt menüdeki "Shorts" sekmesi
                "ytm-pivot-bar-item-renderer:has(.pivot-shorts)",
                // Yatay Shorts rafları (eski ve yeni bileşenler)
                "ytm-reel-shelf-renderer",
                "ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model)",
                "ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model-v2)",
                // Arama sonuçları / kanal sayfasındaki Shorts ızgarası
                "grid-shelf-view-model:has(ytm-shorts-lockup-view-model)",
                "grid-shelf-view-model:has(ytm-shorts-lockup-view-model-v2)",
                // Raf dışında kalan tekil Shorts kartları
                "ytm-shorts-lockup-view-model",
                "ytm-shorts-lockup-view-model-v2",
                // Normal video gibi görünen ama /shorts/ adresine giden liste öğeleri
                #"ytm-video-with-context-renderer:has(a[href^="/shorts/"])"#,
                #"ytm-rich-item-renderer:has(a[href^="/shorts/"])"#,
                #"ytm-compact-video-renderer:has(a[href^="/shorts/"])"#,
                // Kanal sayfasındaki "Shorts" sekmesi
                #"a[role="tab"][href$="/shorts"]"#,
                #"yt-tab-shape[tab-title="Shorts"]"#
            ]),
            HideGroup(setting: .videoHome, page: nil, selectors: [
                // Alt menüdeki "Ana Sayfa" sekmesi (.pivot-w2w = "what to watch")
                "ytm-pivot-bar-item-renderer:has(.pivot-w2w)"
            ]),
            HideGroup(setting: .videoHome, page: "home", selectors: [
                // Ana sayfa öneri ızgarası ve kategori çipleri (yönlendirme tamamlanana kadar yedek)
                "ytm-browse ytm-rich-grid-renderer",
                "ytm-browse ytm-section-list-renderer",
                "ytm-browse ytm-feed-filter-chip-bar-renderer"
            ]),
            HideGroup(setting: .videoRelated, page: "watch", selectors: [
                // İzleme sayfasının altındaki önerilen videolar
                #"ytm-item-section-renderer[section-identifier="related-items"]"#,
                "ytm-watch-next-secondary-results-renderer",
                // Bölüm kimliği değişirse diye: izleme listesindeki tekil öneri kartları
                // (oynatma listesi paneli ytm-playlist-panel-* kullanır, etkilenmez)
                "ytm-single-column-watch-next-results-renderer ytm-video-with-context-renderer",
                "ytm-single-column-watch-next-results-renderer ytm-compact-video-renderer",
                "ytm-single-column-watch-next-results-renderer ytm-compact-autoplay-renderer",
                "ytm-single-column-watch-next-results-renderer ytm-rich-item-renderer",
                "ytm-single-column-watch-next-results-renderer ytm-reel-shelf-renderer"
            ]),
            HideGroup(setting: .videoEndscreen, page: nil, selectors: [
                // Video bitince çıkan "sıradaki video" geri sayımı ve öneri ızgarası
                ".ytp-autonav-endscreen",
                ".ytp-autonav-endscreen-countdown-overlay",
                ".html5-endscreen",
                ".ytp-endscreen-content",
                ".ytm-autonav-bar",
                // Videonun son saniyelerinde beliren öneri kartları
                ".ytp-ce-element",
                // Duraklatınca çıkan "daha fazla video" katmanı
                ".ytp-pause-overlay"
            ]),
            HideGroup(setting: .videoComments, page: nil, selectors: [
                // Yorum önizleme kartı (yeni düzen) — kart gizlenince panel de açılamaz
                "yt-video-metadata-carousel-view-model:has(yt-comment-teaser-carousel-item-view-model)",
                "yt-carousel-item-view-model:has(yt-comment-teaser-carousel-item-view-model)",
                "yt-comment-teaser-carousel-item-view-model",
                "comments-entry-point-teaser-view-model",
                // Eski düzen: yorum başlığı ve yorum paneli
                "ytm-comments-entry-point-header-renderer",
                "ytm-comments-entry-point-teaser-renderer",
                "ytm-comment-section-renderer",
                #"ytm-item-section-renderer[section-identifier="comment-item-section"]"#,
                #"ytm-engagement-panel-section-list-renderer[target-id="engagement-panel-comments-section"]"#,
                #"ytm-engagement-panel-section-list-renderer[panel-identifier="engagement-panel-comments-section"]"#
            ])
        ],
        alwaysHide: [
            // Üst çubuktaki "Uygulamayı Aç" düğmesi: vnd.youtube:// adresine gider (2026-12 doğrulandı).
            // Dil ve sınıf adından bağımsız; düğme tıklansa bile Swift bu şemayı engeller.
            #"ytm-button-renderer:has(a[href^="vnd.youtube:"])"#,
            #"a[href^="vnd.youtube:"]"#,
            #"a[href^="intent:"]"#
        ],
        redirects: [
            // /shorts/ID → /watch?v=ID (normal izleme sayfası)
            RedirectRule(setting: .videoShorts, from: "^/shorts/([A-Za-z0-9_-]{6,})", to: "/watch?v=$1", via: nil),
            // Kanalın Shorts sekmesi → kanalın Videolar sekmesi
            RedirectRule(setting: .videoShorts,
                         from: "^(/(?:@[^/]+|channel/[^/]+|c/[^/]+|user/[^/]+))/shorts/?$",
                         to: "$1/videos", via: nil),
            // Ana sayfa akışı kapalı → Abonelikler (alt menüdeki sekmeye tıklanır)
            RedirectRule(setting: .videoHome, from: "^/?$", to: "/feed/subscriptions",
                         via: "ytm-pivot-bar-item-renderer .pivot-subs")
        ],
        clickRules: [
            // Üstteki logo <a> değil, ana sayfaya giden bir düğme: Abonelikler'e çevir
            ClickRule(setting: .videoHome, selector: "ytm-home-logo", to: "/feed/subscriptions",
                      via: "ytm-pivot-bar-item-renderer .pivot-subs")
        ],
        hapticSelectors: [
            "ytm-pivot-bar-item-renderer"
        ],
        saved: nil,
        endedClick: EndedClick(setting: .videoEndscreen, selectors: [
            // Video sonu geri sayımındaki "İptal" düğmesi (otomatik sonraki videoyu durdurur)
            ".ytp-autonav-endscreen-upnext-cancel-button",
            ".ytm-autonav-cancel-button",
            #"button[aria-label="Cancel autoplay"]"#,
            #"button[aria-label="Otomatik oynatmayı iptal et"]"#
        ]),
        player: PlayerRules(
            playerID: "movie_player",                              // 2026-12 doğrulandı
            video: "#movie_player video.html5-main-video",
            container: "#player-container-id",
            controls: ["#player-control-container", ".ytp-large-play-button", ".ytp-unmute"],
            fullscreenButton: "button.fullscreen-icon",
            captionsButton: "button.ytmClosedCaptioningButtonButton",
            adClass: "ad-showing",
            pageChrome: ["ytm-mobile-topbar-renderer", "ytm-pivot-bar-renderer"],
            watchURLTemplate: "https://m.youtube.com/watch?v={id}&t={t}s"
        )
    )

    static func rules(for platform: Platform) -> PlatformRules {
        switch platform {
        case .photo: return photo
        case .video: return video
        }
    }
}
