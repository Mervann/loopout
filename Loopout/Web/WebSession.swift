import UIKit
import WebKit
import Combine

/// Bir platform sekmesinin tek, kalıcı WKWebView'ı.
/// Uygulama açıkken bir kez oluşturulur; sekmeler arasında geçişte yeniden yüklenmez.
@MainActor
final class WebSession: NSObject, ObservableObject {
    let platform: Platform
    let rules: PlatformRules
    let webView: WKWebView

    /// İlk sayfa yüklemesi bitti mi (açılış perdesi için).
    @Published private(set) var didFirstLoad = false

    /// engine.js'in çalıştığı yalıtılmış JS dünyası. Sitenin kendi kodu buradaki
    /// değişkenleri ve köprüyü göremez.
    static let world = WKContentWorld.world(name: "loopout")

    private let settings: FilterSettings
    private var urlObservation: NSKeyValueObservation?
    private var refreshTimeout: DispatchWorkItem?
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)

    private static let engineSource: String = {
        guard let url = Bundle.main.url(forResource: "engine", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("engine.js pakette bulunamadı")
            return ""
        }
        return source
    }()

    init(platform: Platform, settings: FilterSettings) {
        self.platform = platform
        self.rules = Rules.rules(for: platform)
        self.settings = settings

        let config = WKWebViewConfiguration()
        // Kalıcı oturum: çerezler ve giriş bilgisi cihazda, sistemin varsayılan deposunda.
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // Resim içinde Resim ve arka planda oynatma bilerek KAPALI: platformların kendi
        // (ücretli) özelliklerini aşmamak için. Bkz. README → Bilinen sınırlamalar.
        config.allowsPictureInPictureMediaPlayback = false
        config.defaultWebpagePreferences.preferredContentMode = .mobile
        // Kullanıcı aracısı DEĞİŞTİRİLMEZ: uygulama kendini Safari gibi göstermez.

        webView = WKWebView(frame: .zero, configuration: config)
        super.init()

        let ucc = config.userContentController
        ucc.add(BridgeHandler(owner: self), contentWorld: Self.world, name: "loopout")
        installScript()

        webView.navigationDelegate = self
        webView.uiDelegate = self

        // Native his
        webView.allowsBackForwardNavigationGestures = true    // soldan kaydırarak geri
        webView.allowsLinkPreview = false                     // uzun basma önizlemesi yok
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.underPageBackgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.showsHorizontalScrollIndicator = false
        #if DEBUG
        webView.isInspectable = true                          // Mac Safari → Geliştir menüsü
        #endif

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(pullToRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh

        // Sayfa içi gezinme (pushState/replaceState dahil) WKWebView.url'yi günceller.
        // Polling yok: yalnızca adres değişince engine.js'e "route" denir.
        urlObservation = webView.observe(\.url, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.callEngine("window.__loopout && window.__loopout.route()") }
        }

        webView.load(URLRequest(url: rules.startURL(for: settings.values(for: platform))))
    }

    // MARK: - Ayarlar

    private var settingsJSON: String {
        let dict = Dictionary(uniqueKeysWithValues: settings.values(for: platform).map { ($0.key.rawValue, $0.value) })
        let data = (try? JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys])) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    private var rulesJSON: String {
        let data = (try? JSONEncoder().encode(rules)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    /// Kural + ayar JSON'unu ve motoru, belgenin en başında yalıtılmış dünyada çalışacak şekilde kurar.
    private func installScript() {
        let ucc = webView.configuration.userContentController
        ucc.removeAllUserScripts()
        let source = "window.__LOOPOUT_CONFIG = {rules: \(rulesJSON), settings: \(settingsJSON)};\n" + Self.engineSource
        ucc.addUserScript(WKUserScript(source: source,
                                       injectionTime: .atDocumentStart,
                                       forMainFrameOnly: true,
                                       in: Self.world))
    }

    /// Ayar değişti: sonraki yüklemeler için betiği yenile, açık sayfaya yeniden yüklemeden uygula.
    func applySettings() {
        installScript()
        callEngine("window.__loopout && window.__loopout.apply(\(settingsJSON))")
    }

    private func callEngine(_ js: String) {
        webView.evaluateJavaScript(js, in: nil, in: Self.world) { _ in }
    }

    // MARK: - Eylemler

    func goHome() {
        webView.load(URLRequest(url: rules.startURL(for: settings.values(for: platform))))
    }

    func haptic() {
        lightImpact.impactOccurred()
    }

    @objc private func pullToRefresh(_ sender: UIRefreshControl) {
        lightImpact.impactOccurred()
        webView.reload()
        // Spinner sayfa gerçekten yüklenene kadar döner (didFinish/didFail'de durur).
        // Ağ takılırsa diye güvenlik zaman aşımı:
        refreshTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.endRefreshing() }
        refreshTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: work)
    }

    private func endRefreshing() {
        refreshTimeout?.cancel()
        refreshTimeout = nil
        if webView.scrollView.refreshControl?.isRefreshing == true {
            webView.scrollView.refreshControl?.endRefreshing()
        }
    }

    private func markLoaded() {
        if !didFirstLoad { didFirstLoad = true }
        endRefreshing()
        // Pinch zoom kapalı (viewport'a ek güvence)
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
    }

    // MARK: - Adres kuralları (Rules.swift)

    func isInternal(_ host: String) -> Bool {
        let h = host.lowercased()
        if rules.internalHosts.contains(where: { h == $0 || h.hasSuffix("." + $0) }) { return true }
        return rules.internalHostPatterns.contains { h.range(of: $0, options: .regularExpression) != nil }
    }

    private static func isBlocked(_ url: URL) -> Bool {
        if let scheme = url.scheme?.lowercased(), Rules.blockedSchemes.contains(scheme) { return true }
        if let host = url.host?.lowercased(),
           Rules.blockedHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) { return true }
        return false
    }

    /// Tam sayfa yüklemelerinde yönlendirme hedefi (engine.js aynı kuralları sayfa içi gezinmede uygular).
    private func redirectTarget(for url: URL) -> URL? {
        guard let host = url.host?.lowercased() else { return nil }

        for rw in rules.hostRewrites where host == rw.host {
            if let target = Self.apply(pattern: rw.pathPattern, to: url.path, template: rw.to) {
                return URL(string: target)
            }
        }

        let p = rules.primaryHost
        guard host == p || host.hasSuffix("." + p), !host.hasPrefix("accounts.") else { return nil }
        let values = settings.values(for: platform)
        for r in rules.redirects where values[r.setting] == true {
            if let path = Self.apply(pattern: r.from, to: url.path, template: r.to),
               path != url.path,
               let target = URL(string: path, relativeTo: url)?.absoluteURL {
                return target
            }
        }
        return nil
    }

    /// `pattern` `input` ile eşleşirse `$1…` yerleştirilmiş `template`'i döndürür.
    private static func apply(pattern: String, to input: String, template: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: input, range: NSRange(input.startIndex..., in: input)) else { return nil }
        var out = template
        for i in stride(from: m.numberOfRanges - 1, through: 1, by: -1) {
            let r = m.range(at: i)
            let value = r.location == NSNotFound ? "" : (input as NSString).substring(with: r)
            out = out.replacingOccurrences(of: "$\(i)", with: value)
        }
        return out
    }
}

// MARK: - Gezinme

extension WebSession: WKNavigationDelegate, WKUIDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .allow }

        // "Uygulamada aç" ve App Store yönlendirmeleri: sessizce engelle
        if Self.isBlocked(url) { return .cancel }

        let scheme = url.scheme?.lowercased() ?? ""
        guard scheme == "http" || scheme == "https" else {
            // about:, blob:, data: sayfanın kendi işleri; mailto:/tel: yalnızca kullanıcı dokunursa
            if ["about", "blob", "data"].contains(scheme) { return .allow }
            if navigationAction.navigationType == .linkActivated { await UIApplication.shared.open(url) }
            return .cancel
        }

        // Alt çerçeveler (ör. giriş sayfalarındaki gömülü çerçeveler) olduğu gibi kalır
        guard navigationAction.targetFrame?.isMainFrame ?? true else { return .allow }

        // Platform dışı adresler Safari'de açılır
        guard let host = url.host, isInternal(host) else {
            await UIApplication.shared.open(url)
            return .cancel
        }

        if let target = redirectTarget(for: url) {
            webView.load(URLRequest(url: target))
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        markLoaded()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { markLoaded() }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        markLoaded()
    }

    /// target=_blank bağlantıları: platform içiyse aynı görünümde, değilse Safari'de.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard navigationAction.targetFrame == nil, let url = navigationAction.request.url else { return nil }
        if Self.isBlocked(url) { return nil }
        if let host = url.host, isInternal(host) {
            webView.load(navigationAction.request)
        } else if url.scheme == "https" || url.scheme == "http" {
            UIApplication.shared.open(url)
        }
        return nil
    }

    /// Bellek baskısıyla içerik süreci kapanırsa sessizce toparla.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}
