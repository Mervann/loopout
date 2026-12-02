import WebKit

/// Web görünümü yapılandırması ve enjekte edilen betikler.
/// Ana görünüm ve mini oynatıcı aynı kurulumu kullanır.
@MainActor
enum WebSetup {

    /// engine.js'in çalıştığı yalıtılmış JS dünyası. Sitenin kendi kodu buradaki
    /// değişkenleri ve köprüyü göremez.
    static let world = WKContentWorld.world(name: "loopout")

    private static func resource(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("\(name).js pakette bulunamadı")
            return ""
        }
        return source
    }

    private static let engineSource = resource("engine")
    private static let playerSource = resource("player")

    static func configuration(for platform: Platform) -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        // Kalıcı oturum: çerezler ve giriş bilgisi cihazda, sistemin varsayılan deposunda.
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        // Kullanıcı aracısı DEĞİŞTİRİLMEZ: uygulama kendini Safari gibi göstermez.

        switch platform {
        case .video:
            // Resim içinde Resim ve ekran kapalıyken oynatma: iOS tarafında İZİN verilir,
            // ama karar platformundur. YouTube videoyu duraklatırsa (ör. Premium yoksa)
            // Loopout buna karışmaz; video öğesinde disablePictureInPicture varsa PiP denenmez.
            config.allowsPictureInPictureMediaPlayback = true
            config.allowsAirPlayForMediaPlayback = true
            config.preferences.inactiveSchedulingPolicy = .none
            // Web'in "öğe tam ekranı" kapalı: tam ekranı Loopout'un native oynatıcısı yönetir.
            config.preferences.isElementFullscreenEnabled = false
        case .photo:
            config.allowsPictureInPictureMediaPlayback = false
        }
        return config
    }

    static func json(_ object: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    static func settingsJSON(_ values: [FilterKey: Bool]) -> String {
        json(Dictionary(uniqueKeysWithValues: values.map { ($0.key.rawValue, $0.value) }))
    }

    /// Betikleri kurar: filtre motoru (yalıtılmış dünya) + Video'da oynatıcı köprüsü (sayfa dünyası).
    static func installScripts(in ucc: WKUserContentController,
                               rules: PlatformRules,
                               filters: [FilterKey: Bool],
                               player: PlayerSettings?,
                               mini: Bool = false) {
        ucc.removeAllUserScripts()
        let rulesJSON = String(decoding: (try? JSONEncoder().encode(rules)) ?? Data("{}".utf8), as: UTF8.self)
        let engine = "window.__LOOPOUT_CONFIG = {rules: \(rulesJSON), settings: \(settingsJSON(filters))};\n" + engineSource
        ucc.addUserScript(WKUserScript(source: engine, injectionTime: .atDocumentStart,
                                       forMainFrameOnly: true, in: world))

        if let player, let pr = rules.player {
            let prJSON = String(decoding: (try? JSONEncoder().encode(pr)) ?? Data("{}".utf8), as: UTF8.self)
            let cfg = "window.__LOOPOUT_PLAYER_CONFIG = {rules: \(prJSON), mini: \(mini), " +
                      "native: \(player.nativePlayer), quality: \(json([player.quality]).dropFirst().dropLast())};\n"
            ucc.addUserScript(WKUserScript(source: cfg + playerSource, injectionTime: .atDocumentStart,
                                           forMainFrameOnly: true, in: .page))
        }
    }
}
