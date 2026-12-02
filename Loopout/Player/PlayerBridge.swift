import UIKit
import WebKit
import Combine

/// Videonun anlık durumu (player.js'ten gelir).
struct PlayerState: Equatable {
    var time: Double = 0
    var duration: Double = 0
    var buffered: Double = 0
    var paused = true
    var waiting = false
    var rate: Double = 1
    var ad = false
    var live = false
    var title = ""
    var author = ""
    var videoID = ""
    /// YouTube video öğesinde PiP'i kapatmadıysa true
    var pipAllowed = false
}

/// Menüler için oynatıcı yetenekleri.
struct PlayerInfo: Equatable {
    var qualities: [String] = []
    var quality = "auto"
    var rates: [Double] = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]
    var captionsAvailable = false
    var captionsOn = false
}

/// Native oynatıcı kontrolleri ile sayfadaki YouTube oynatıcısı arasındaki köprü.
/// Tüm komutlar YouTube'un kendi oynatıcı API'si üzerinden çalışır (player.js).
@MainActor
final class PlayerBridge: NSObject, ObservableObject {
    @Published private(set) var state = PlayerState()
    @Published private(set) var info = PlayerInfo()
    @Published private(set) var page = "other"
    @Published private(set) var isFullscreen = false
    @Published private(set) var fill = false

    weak var webView: WKWebView?
    let isMini: Bool
    private var sawLandscapeSinceEnter = false
    /// Elle çıkıldıysa: telefon bir kez dik konuma gelene kadar "yan çevirince tam ekran" bekler.
    private var suppressAutoEnter = false

    var onMinimize: ((String, Double) -> Void)?
    var onLeaveWatchWhilePlaying: ((String, Double) -> Void)?
    var onEnterWatch: (() -> Void)?
    var onPlayOutsideWatch: (() -> Void)?

    init(isMini: Bool = false) {
        self.isMini = isMini
        super.init()
    }

    var isOnWatch: Bool { page == "watch" }

    // MARK: - JS → Swift (doğrulanmış mesajlar)

    func handle(_ m: PlayerMessage) {
        switch m {
        case .state(let d, let ev):
            let s = merged(d)
            let videoChanged = !s.videoID.isEmpty && s.videoID != state.videoID
            if s != state { state = s }
            if videoChanged || ev == "loadedmetadata" || ev == "active" { refreshInfo() }
            if !isMini, !isOnWatch, ev == "play" || ev == "playing" { onPlayOutsideWatch?() }
        case .ad(let on):
            state.ad = on
            refreshInfo()
        case .page(let p, let left):
            page = p
            guard !isMini else { return }
            if !isOnWatch { exitFullscreen() } else { onEnterWatch?() }
            if let left, left.playing { onLeaveWatchWhilePlaying?(left.id, left.time) }
        case .minimize(let id, let t):
            guard !isMini else { return }
            onMinimize?(id, t)
        case .fullscreen:
            guard !isMini else { return }
            enterFullscreen(prefer: .landscapeRight)
        }
    }

    /// Yeni durum: alanlar doğrulanmış mesajdan, eksikler mevcut durumdan.
    private func merged(_ d: [String: Any]) -> PlayerState {
        var s = state
        s.time = PlayerMessage.number(d["t"], max: 1e7) ?? s.time
        s.duration = PlayerMessage.number(d["d"], max: 1e7) ?? s.duration
        s.buffered = PlayerMessage.number(d["b"], max: 1e7) ?? s.buffered
        s.paused = d["paused"] as? Bool ?? s.paused
        s.waiting = d["waiting"] as? Bool ?? false
        s.rate = PlayerMessage.number(d["rate"], max: 16) ?? s.rate
        s.ad = d["ad"] as? Bool ?? s.ad
        s.live = d["live"] as? Bool ?? s.live
        s.title = PlayerMessage.text(d["title"], max: 300) ?? s.title
        s.author = PlayerMessage.text(d["author"], max: 120) ?? s.author
        s.pipAllowed = d["pip"] as? Bool ?? s.pipAllowed
        if let id = PlayerMessage.videoID(d["id"]) { s.videoID = id }
        return s
    }

    // MARK: - Tam ekran

    func enterFullscreen(prefer: UIInterfaceOrientationMask) {
        guard !isFullscreen, isOnWatch else { return }
        isFullscreen = true
        sawLandscapeSinceEnter = UIDevice.current.orientation.isLandscape
        webView?.scrollView.isScrollEnabled = false
        command("setActive", true)
        Orientation.set(allowed: .landscape, prefer: prefer)
        Haptics.tap(.medium)
    }

    /// - Parameter manual: kullanıcı düğmeyle / aşağı kaydırarak çıktıysa true.
    func exitFullscreen(manual: Bool = true) {
        guard isFullscreen else { return }
        if manual && UIDevice.current.orientation.isLandscape { suppressAutoEnter = true }
        isFullscreen = false
        fill = false
        webView?.scrollView.isScrollEnabled = true
        command("setActive", false)
        Orientation.set(allowed: .portrait, prefer: .portrait)
    }

    /// Cihaz döndüğünde: yan → tam ekran, dik → çık.
    func deviceRotated(enabled: Bool) {
        let o = UIDevice.current.orientation
        if o == .portrait { suppressAutoEnter = false }
        if isFullscreen {
            if o.isLandscape { sawLandscapeSinceEnter = true }
            if enabled, o == .portrait, sawLandscapeSinceEnter { exitFullscreen(manual: false) }
            else if o.isLandscape { Orientation.set(allowed: .landscape, prefer: Orientation.landscapeMatching(o)) }
        } else if enabled, !suppressAutoEnter, o.isLandscape, isOnWatch, !state.videoID.isEmpty {
            enterFullscreen(prefer: Orientation.landscapeMatching(o))
        }
    }

    // MARK: - Komutlar

    func togglePlay() {
        state.paused.toggle()                 // anında görsel tepki; gerçek durum JS'ten gelir
        command("toggle")
    }

    func seek(by seconds: Double) {
        guard !state.ad else { return }
        state.time = max(0, min(state.time + seconds, state.duration > 0 ? state.duration : .infinity))
        command("seekBy", seconds)
    }

    func seek(to seconds: Double) {
        guard !state.ad else { return }
        state.time = seconds
        command("seekTo", seconds)
    }

    func setRate(_ rate: Double) {
        guard !state.ad else { return }
        state.rate = rate
        command("rate", rate)
    }

    func pause() { command("pause") }
    func unmute() { command("unmute") }
    func setQuality(_ code: String) { command("quality", code) }
    func toggleCaptions() { command("captions") }
    func showAirPlay() { command("airplay") }
    func setNativeEnabled(_ on: Bool) { command("native", on) }

    func openWatch(id: String, at seconds: Double) {
        command("openWatch", ["id": id, "t": seconds] as [String: Any])
    }

    func setFill(_ on: Bool) {
        fill = on
        command("fill", on)
    }

    /// Resim içinde Resim — yalnızca YouTube izin veriyorsa.
    func togglePiP() {
        guard state.pipAllowed else { return }
        command("pip")
    }

    /// Uygulamadan çıkarken: o an çalıyor muydu, not al; YouTube izin verirse PiP'i dene.
    func willLeaveApp(tryPiP: Bool) {
        guard isOnWatch || isMini else { return }
        command("bgMark")
        if tryPiP { command("pipEnter") }
    }

    /// Arka plana geçtikten sonra: video iOS'un web motoru tarafından duraklatıldıysa sürdür.
    /// YouTube'un kendisi duraklattıysa (ör. Premium yok) DOKUNMA — karar platformun.
    func didEnterBackground() {
        guard isOnWatch || isMini else { return }
        // Motorun duraklatması arka plana geçişte biraz gecikebilir: iki kez kontrol et.
        for delay in [0.4, 1.2] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.command("bgResume")
            }
        }
    }

    func refreshInfo() { command("info") }

    // MARK: - Yardımcılar

    private func command(_ op: String, _ arg: Any? = nil) {
        let a = arg.flatMap(Self.literal) ?? "null"
        let js = "window.__loopoutPlayer ? window.__loopoutPlayer.cmd(\(Self.literal(op) ?? "''"), \(a)) : null"
        webView?.evaluateJavaScript(js, in: nil, in: .page) { [weak self] result in
            if case .success(let value) = result { self?.apply(info: value) }
        }
    }

    private func apply(info result: Any?) {
        guard let m = result as? [String: Any] else { return }
        var i = info
        i.qualities = (m["qualities"] as? [String] ?? []).filter { $0 != "auto" && $0.count < 12 }.prefix(12).map { $0 }
        i.quality = PlayerMessage.text(m["quality"], max: 12) ?? i.quality
        if let r = m["rates"] as? [Double], !r.isEmpty { i.rates = r.filter { $0 > 0 && $0 <= 16 } }
        i.captionsAvailable = m["captionsAvailable"] as? Bool ?? false
        i.captionsOn = m["captionsOn"] as? Bool ?? false
        if i != info { info = i }
        if let rate = PlayerMessage.number(m["rate"], max: 16), rate != state.rate { state.rate = rate }
    }

    private static func literal(_ value: Any) -> String? {
        guard JSONSerialization.isValidJSONObject([value]),
              let data = try? JSONSerialization.data(withJSONObject: [value]),
              let s = String(data: data, encoding: .utf8) else { return nil }
        return String(s.dropFirst().dropLast())   // [x] → x
    }
}

// MARK: - Mesaj doğrulama

/// player.js'ten gelen mesajlar. Sayfa dünyasında çalıştığı için bu kanala sahte mesaj
/// gelebilir; bu yüzden her alan tip ve aralık denetiminden geçer, bilinmeyen tür reddedilir.
enum PlayerMessage {
    struct Left { let id: String; let time: Double; let playing: Bool }

    case state([String: Any], String)
    case ad(Bool)
    case page(String, Left?)
    case minimize(String, Double)
    case fullscreen

    static let pages: Set<String> = ["home", "watch", "other"]
    static let events: Set<String> = ["", "play", "pause", "playing", "waiting", "ratechange", "durationchange",
                                      "loadedmetadata", "canplay", "seeked", "ended", "timeupdate", "progress", "active"]

    static func parse(_ body: Any) -> PlayerMessage? {
        guard let d = body as? [String: Any], d.count <= 20, let type = d["type"] as? String else { return nil }
        switch type {
        case "state":
            let ev = d["ev"] as? String ?? ""
            guard events.contains(ev) else { return nil }
            return .state(d, ev)
        case "ad":
            guard let on = d["on"] as? Bool else { return nil }
            return .ad(on)
        case "page":
            guard let p = d["page"] as? String, pages.contains(p) else { return nil }
            var left: Left?
            if let l = d["left"] as? [String: Any], let id = videoID(l["id"]) {
                left = Left(id: id, time: number(l["t"], max: 1e7) ?? 0, playing: l["playing"] as? Bool ?? false)
            }
            return .page(p, left)
        case "minimize":
            guard let id = videoID(d["id"]) else { return nil }
            return .minimize(id, number(d["t"], max: 1e7) ?? 0)
        case "fullscreen":
            return .fullscreen
        default:
            return nil
        }
    }

    static func number(_ v: Any?, max: Double) -> Double? {
        guard let n = (v as? NSNumber)?.doubleValue, n.isFinite, n >= 0, n <= max else { return nil }
        return n
    }

    static func text(_ v: Any?, max: Int) -> String? {
        guard let s = v as? String else { return nil }
        return String(s.prefix(max))
    }

    static func videoID(_ v: Any?) -> String? {
        guard let s = v as? String, (6...20).contains(s.count),
              s.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }), s.allSatisfy(\.isASCII) else { return nil }
        return s
    }
}

/// Oynatıcı kanalının işleyicisi. Köprüyü zayıf tutar (döngü yok).
final class PlayerMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var bridge: PlayerBridge?
    private let allowedHost: String

    init(bridge: PlayerBridge, allowedHost: String) {
        self.bridge = bridge
        self.allowedHost = allowedHost
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated {
            let host = message.frameInfo.securityOrigin.host.lowercased()
            guard message.frameInfo.isMainFrame,
                  host == allowedHost || host.hasSuffix("." + allowedHost),
                  let bridge, let parsed = PlayerMessage.parse(message.body) else { return }
            bridge.handle(parsed)
        }
    }
}

enum Haptics {
    @MainActor static func tap(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}
