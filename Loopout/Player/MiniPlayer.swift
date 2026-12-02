import SwiftUI
import WebKit

/// Köşede yüzen mini oynatıcı.
///
/// Neden ikinci bir web görünümü? Mobil izleme sayfasından çıkınca site oynatıcıyı
/// baştan başlatıyor; videoyu ana görünümde canlı tutmak güvenilir değil. Mini oynatıcı,
/// aynı oturumu (çerezler, Premium) paylaşan küçük bir WKWebView'da videoyu kaldığı
/// saniyeden açar; sen ana görünümde (ya da diğer sekmede) gezinmeye devam edersin.
@MainActor
final class MiniPlayer: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var videoID = ""
    let bridge = PlayerBridge(isMini: true)

    private let rules: PlatformRules
    private let settings: FilterSettings
    private let playerSettings: PlayerSettings

    init(rules: PlatformRules, settings: FilterSettings, playerSettings: PlayerSettings) {
        self.rules = rules
        self.settings = settings
        self.playerSettings = playerSettings
    }

    private(set) lazy var webView: WKWebView = {
        let config = WebSetup.configuration(for: .video)
        config.userContentController.add(PlayerMessageHandler(bridge: bridge, allowedHost: rules.primaryHost),
                                          contentWorld: .page, name: "loopoutPlayer")
        let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 320, height: 180), configuration: config)
        wv.isUserInteractionEnabled = false          // dokunuşları SwiftUI kartı yönetir
        wv.isOpaque = false
        wv.backgroundColor = .black
        wv.scrollView.backgroundColor = .black
        wv.scrollView.isScrollEnabled = false
        bridge.webView = wv
        refreshScripts(in: wv)
        return wv
    }()

    func refreshScripts() {
        guard isActive else { return }
        refreshScripts(in: webView)
    }

    private func refreshScripts(in wv: WKWebView) {
        WebSetup.installScripts(in: wv.configuration.userContentController, rules: rules,
                                filters: settings.values(for: .video), player: playerSettings, mini: true)
    }

    /// Videoyu verilen saniyeden mini oynatıcıda aç.
    func show(id: String, at seconds: Double) {
        guard !id.isEmpty, !(isActive && id == videoID), let url = rules.player?.watchURL(id: id, at: seconds) else { return }
        videoID = id
        refreshScripts(in: webView)
        webView.load(URLRequest(url: url))
        withAnimation(.spring(duration: 0.35)) { isActive = true }
        // Site sessiz başlattıysa: kullanıcı mini oynatıcıyı kendisi açtığı için sesi aç
        for delay in [1.0, 2.5, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.isActive, self.videoID == id else { return }
                self.bridge.unmute()
            }
        }
    }

    func close() {
        guard isActive else { return }
        bridge.pause()
        withAnimation(.spring(duration: 0.3)) { isActive = false }
        videoID = ""
        webView.load(URLRequest(url: URL(string: "about:blank")!))
    }

    var currentTime: Double { bridge.state.time }
}

/// Var olan bir WKWebView'ı SwiftUI'ye yerleştirir (yeniden oluşturmaz).
struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Mini oynatıcı kartı: üstte video, altta başlık + oynat/duraklat + kapat.
/// Dokun: büyüt · sürükle: köşeye yerleştir · yana fırlat: kapat
struct MiniPlayerView: View {
    @ObservedObject var mini: MiniPlayer
    @ObservedObject var bridge: PlayerBridge
    var bottomInset: CGFloat = 64
    var onExpand: () -> Void

    /// 0 sol üst · 1 sağ üst · 2 sol alt · 3 sağ alt
    @AppStorage("mini.corner") private var corner = 3
    @State private var drag: CGSize = .zero
    @State private var dragging = false

    private let margin: CGFloat = 12
    private let topInset: CGFloat = 64
    private let barHeight: CGFloat = 46

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width * 0.52, 280)
            let videoH = w * 9 / 16
            let size = CGSize(width: w, height: videoH + barHeight)
            let p = position(corner, in: geo.size, card: size)

            card(width: w, videoHeight: videoH)
                .scaleEffect(dragging ? 1.03 : 1)
                .position(x: p.x + drag.width, y: p.y + drag.height)
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { v in
                            dragging = true
                            drag = v.translation
                        }
                        .onEnded { v in
                            let flingX = v.predictedEndTranslation.width
                            if abs(flingX) > geo.size.width * 0.55 && abs(v.translation.height) < 120 {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    drag.width = flingX > 0 ? geo.size.width : -geo.size.width
                                }
                                Haptics.tap()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    mini.close()
                                    drag = .zero
                                    dragging = false
                                }
                                return
                            }
                            let end = CGPoint(x: p.x + v.predictedEndTranslation.width,
                                              y: p.y + v.predictedEndTranslation.height)
                            let left = end.x < geo.size.width / 2
                            let top = end.y < geo.size.height / 2
                            withAnimation(.spring(duration: 0.35, bounce: 0.25)) {
                                corner = (top ? 0 : 2) + (left ? 0 : 1)
                                drag = .zero
                                dragging = false
                            }
                            Haptics.tap()
                        }
                )
                .transition(.scale(scale: 0.6, anchor: .bottomTrailing).combined(with: .opacity))
        }
    }

    private func card(width: CGFloat, videoHeight: CGFloat) -> some View {
        let s = bridge.state
        return VStack(spacing: 0) {
            ZStack {
                WebViewHost(webView: mini.webView)
                if s.videoID.isEmpty || (s.waiting && !s.paused) {
                    ProgressView().tint(.white)
                }
            }
            .frame(width: width, height: videoHeight)
            .background(.black)
            .overlay(Color.white.opacity(0.001).contentShape(Rectangle()).onTapGesture(perform: onExpand))
            .overlay(alignment: .bottom) {
                GeometryReader { g in
                    let p = s.duration > 0 ? min(max(s.time / s.duration, 0), 1) : 0
                    Rectangle().fill(Color.accentColor).frame(width: g.size.width * p, height: 2)
                }
                .frame(height: 2)
                .allowsHitTesting(false)
            }

            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.title.isEmpty ? "Yükleniyor…" : s.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if !s.author.isEmpty {
                        Text(s.author)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: onExpand)

                Button {
                    bridge.togglePlay()
                    Haptics.tap()
                } label: {
                    Image(systemName: s.paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel(s.paused ? "Oynat" : "Duraklat")

                Button {
                    Haptics.tap()
                    mini.close()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 30, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("Mini oynatıcıyı kapat")
            }
            .padding(.leading, 10)
            .padding(.trailing, 4)
            .frame(width: width, height: barHeight)
        }
        .foregroundStyle(.primary)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.35), radius: dragging ? 22 : 14, y: dragging ? 10 : 6)
    }

    private func position(_ corner: Int, in container: CGSize, card: CGSize) -> CGPoint {
        let left = corner % 2 == 0
        let top = corner < 2
        let x = left ? margin + card.width / 2 : container.width - margin - card.width / 2
        let y = top ? topInset + card.height / 2 : container.height - bottomInset - card.height / 2
        return CGPoint(x: x, y: y)
    }
}
