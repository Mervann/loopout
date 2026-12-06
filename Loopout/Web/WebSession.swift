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
    /// Aşağı kaydırınca sekme çubuğu gizlenir, yukarı kaydırınca geri gelir (Safari'deki gibi).
    @Published private(set) var barHidden = false
    /// Tam ekran sayfa (hikâye, sohbet): sekme çubuğu tamamen gizli kalır.
    @Published private(set) var immersive = false
    private lazy var immersiveRegexes: [NSRegularExpression] =
        rules.immersivePaths.compactMap { try? NSRegularExpression(pattern: $0) }

    /// Video sekmesinin native oynatıcı köprüsü ve mini oynatıcısı (Fotoğraf'ta nil).
    let player: PlayerBridge?
    let mini: MiniPlayer?

    static var world: WKContentWorld { WebSetup.world }

    private let settings: FilterSettings
    private let playerSettings: PlayerSettings
    private var urlObservation: NSKeyValueObservation?
    private var scrollObservation: NSKeyValueObservation?
    private var lastOffsetY: CGFloat = 0
    private var scrollAccum: CGFloat = 0
    private var refreshTimeout: DispatchWorkItem?
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)

    init(platform: Platform, settings: FilterSettings, playerSettings: PlayerSettings) {
        self.platform = platform
        self.rules = Rules.rules(for: platform)
        self.settings = settings
        self.playerSettings = playerSettings

        let config = WebSetup.configuration(for: platform)
        webView = WKWebView(frame: .zero, configuration: config)
        if platform == .video {
            player = PlayerBridge()
            mini = MiniPlayer(rules: rules, settings: settings, playerSettings: playerSettings)
        } else {
            player = nil
            mini = nil
        }
        super.init()

        let ucc = config.userContentController
        ucc.add(BridgeHandler(owner: self), contentWorld: Self.world, name: "loopout")
        if let player {
            player.webView = webView
            // Oynatıcı kanalı sayfa dünyasında: mesajlar PlayerMessage ile doğrulanır.
            ucc.add(PlayerMessageHandler(bridge: player, allowedHost: rules.primaryHost),
                    contentWorld: .page, name: "loopoutPlayer")
            wireMiniPlayer()
        }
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
            Task { @MainActor in
                self?.setBarHidden(false)            // yeni sayfada çubuk görünür
                self?.updateImmersive()
                self?.callEngine("window.__loopout && window.__loopout.route()")
                if self?.player != nil {
                    self?.webView.evaluateJavaScript("window.__loopoutPlayer && window.__loopoutPlayer.route()",
                                                     in: nil, in: .page) { _ in }
                }
            }
        }

        // Kaydırma yönü → sekme çubuğu. Yalnızca kullanıcı kaydırırken (programatik değil).
        // KVO, UIScrollView'da zaten ana iş parçacığında gelir: her karede Task açmadan
        // doğrudan işle (saniyede 60-120 Task kaydırmada takılmaya yol açıyordu).
        scrollObservation = webView.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] sv, _ in
            let y = sv.contentOffset.y
            let user = sv.isTracking || sv.isDecelerating
            let maxY = sv.contentSize.height - sv.bounds.height
            MainActor.assumeIsolated { self?.scrolled(to: y, maxY: maxY, byUser: user) }
        }

        webView.load(URLRequest(url: rules.startURL(for: settings.values(for: platform))))
    }

    /// Çubuğu her küçük harekette değil, aynı yönde birikmiş mesafe eşiği aşınca değiştir.
    /// Sayfa sonundaki/başındaki esneme (bounce) yön değişikliği sayılmaz.
    private func scrolled(to y: CGFloat, maxY: CGFloat, byUser: Bool) {
        defer { lastOffsetY = y }
        guard byUser else { scrollAccum = 0; return }
        if y < 60 { scrollAccum = 0; setBarHidden(false); return }
        if y > maxY { return }                       // alttaki esneme
        let dy = y - lastOffsetY
        if (dy > 0) != (scrollAccum > 0) { scrollAccum = 0 }
        scrollAccum += dy
        if scrollAccum > 24 { setBarHidden(true); scrollAccum = 0 }
        else if scrollAccum < -32 { setBarHidden(false); scrollAccum = 0 }
    }

    private func updateImmersive() {
        let path = webView.url?.path ?? ""
        let range = NSRange(path.startIndex..., in: path)
        let value = immersiveRegexes.contains { $0.firstMatch(in: path, range: range) != nil }
        if immersive != value { immersive = value }
    }

    func setBarHidden(_ hidden: Bool) {
        if barHidden != hidden { barHidden = hidden }
    }

    // MARK: - Ayarlar

    private var settingsJSON: String { WebSetup.settingsJSON(settings.values(for: platform)) }

    /// Kural + ayar JSON'unu ve betikleri belgenin en başında çalışacak şekilde kurar.
    private func installScript() {
        WebSetup.installScripts(in: webView.configuration.userContentController,
                                rules: rules,
                                filters: settings.values(for: platform),
                                player: player == nil ? nil : playerSettings)
    }

    /// Ayar değişti: sonraki yüklemeler için betiği yenile, açık sayfaya yeniden yüklemeden uygula.
    func applySettings() {
        installScript()
        callEngine("window.__loopout && window.__loopout.apply(\(settingsJSON))")
        mini?.refreshScripts()
    }

    /// Oynatıcı tercihleri değişti.
    func applyPlayerSettings() {
        guard let player else { return }
        installScript()
        mini?.refreshScripts()
        player.setNativeEnabled(playerSettings.nativePlayer)
        if !playerSettings.nativePlayer { player.exitFullscreen() }
        if !playerSettings.miniPlayer { mini?.close() }
    }

    // MARK: - Mini oynatıcı

    private func wireMiniPlayer() {
        guard let player, let mini else { return }
        // Oynatıcıyı aşağı kaydırınca: mini oynatıcıda aynı saniyeden devam et, önceki sayfaya dön
        player.onMinimize = { [weak self] id, t in
            guard let self, self.playerSettings.miniPlayer else { return }
            mini.show(id: id, at: t)
            player.pause()
            if self.webView.canGoBack { self.webView.goBack() } else { self.goHome() }
        }
        // Video çalarken sayfadan çıkıldı (geri hareketi, alt menü…): küçült
        player.onLeaveWatchWhilePlaying = { [weak self] id, t in
            guard let self, self.playerSettings.miniPlayer, !player.isFullscreen else { return }
            mini.show(id: id, at: t)
            player.pause()
        }
        player.onEnterWatch = { mini.close() }
        // İzleme sayfasından çıkınca oynatıcı gizlice yeniden başlarsa iki ses üst üste binmesin
        player.onPlayOutsideWatch = { if mini.isActive { player.pause() } }
    }

    /// Mini oynatıcıya dokununca: izleme sayfasını kaldığı saniyeden aç.
    func expandMini() {
        guard let player, let mini, !mini.videoID.isEmpty else { return }
        let id = mini.videoID
        let t = mini.currentTime
        mini.bridge.pause()
        player.openWatch(id: id, at: t)
        // Sayfa içi gezinme olmazsa tam yüklemeye düş
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, mini.isActive else { return }
            mini.close()
            if let url = self.rules.player?.watchURL(id: id, at: t) {
                self.webView.load(URLRequest(url: url))
            }
        }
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
        player?.exitFullscreen()
        webView.reload()
    }
}
