import SwiftUI

enum AppTab: String {
    case photo, video, settings
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("selectedTab") private var selection: AppTab = .photo
    @State private var splashVisible = true

    var body: some View {
        VideoChrome(model: model, player: model.video.player!, mini: model.video.mini!,
                    selection: $selection) {
            ZStack {
                TabView(selection: $selection) {
                    WebTab(session: model.session(.photo))
                        .tabItem { Label(Platform.photo.title, systemImage: Platform.photo.symbol) }
                        .tag(AppTab.photo)

                    WebTab(session: model.video)
                        .tabItem { Label(Platform.video.title, systemImage: Platform.video.symbol) }
                        .tag(AppTab.video)

                    SettingsView()
                        .tabItem { Label("Ayarlar", systemImage: "gearshape") }
                        .tag(AppTab.settings)
                }
                .tint(Color("AccentColor"))
                .sensoryFeedback(.selection, trigger: selection)

                if splashVisible {
                    SplashView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
        }
        // Açılış perdesi: ilk görünen sekme yüklenince (en geç 3,5 sn) yumuşakça kaybolur.
        .onReceive(model.session(firstPlatform).$didFirstLoad) { loaded in
            if loaded { hideSplash() }
        }
        .task {
            if selection == .settings { hideSplash(); return }
            try? await Task.sleep(for: .seconds(3.5))
            hideSplash()
        }
    }

    private var firstPlatform: Platform { selection == .video ? .video : .photo }

    private func hideSplash() {
        guard splashVisible else { return }
        withAnimation(.easeOut(duration: 0.35)) { splashVisible = false }
    }
}

/// Video oynatıcının uygulama genelindeki katmanları: native tam ekran, mini oynatıcı,
/// otomatik PiP ve döndürünce tam ekran.
private struct VideoChrome<Content: View>: View {
    let model: AppModel
    @ObservedObject var player: PlayerBridge
    @ObservedObject var mini: MiniPlayer
    @Binding var selection: AppTab
    @ViewBuilder var content: Content

    @EnvironmentObject private var playerSettings: PlayerSettings
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let fs = player.isFullscreen
        content
            .overlay {
                if mini.isActive && !fs {
                    MiniPlayerView(mini: mini, bridge: mini.bridge, bottomInset: 118) {
                        selection = .video
                        model.video.expandMini()
                    }
                }
            }
            .environment(\.playerFullscreen, fs)
            .overlay {
                // Video, sekmedeki web görünümünde kalır (taşınmaz); tam ekranda o sekme tüm
                // ekranı kaplar ve bu katman yalnızca kontrolleri çizer.
                if fs {
                    PlayerOverlay(player: player)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: fs)
            .statusBarHidden(fs)
            .persistentSystemOverlays(fs ? .hidden : .automatic)
            .onChange(of: scenePhase) { _, phase in
                guard playerSettings.autoPiP else { return }
                let active = mini.isActive ? mini.bridge : player
                switch phase {
                case .inactive: active.willLeaveApp(tryPiP: true)
                case .background: active.didEnterBackground()
                default: break
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                guard playerSettings.nativePlayer, selection == .video else { return }
                player.deviceRotated(enabled: playerSettings.rotate)
            }
            .onAppear { UIDevice.current.beginGeneratingDeviceOrientationNotifications() }
    }
}

private struct PlayerFullscreenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Video oynatıcı native tam ekranda mı?
    var playerFullscreen: Bool {
        get { self[PlayerFullscreenKey.self] }
        set { self[PlayerFullscreenKey.self] = newValue }
    }
}

private struct WebTab: View {
    @ObservedObject var session: WebSession
    @Environment(\.playerFullscreen) private var playerFullscreen

    private var fullscreen: Bool { playerFullscreen && session.platform == .video }

    var body: some View {
        WebContainer(session: session)
            // Sayfa sekme çubuğunun altına kadar uzanır; tam ekranda tüm kenarlara.
            // Sitenin kendi alt menüsü env(safe-area-inset-bottom) ile çubuğun üstünde kalır.
            .ignoresSafeArea(.container, edges: fullscreen ? .all : .bottom)
            .background(fullscreen ? Color.black : Color(.systemBackground))
            // Aşağı kaydırınca çubuk tamamen gizlenir; sitenin kendi alt menüsü en alta iner.
            .toolbar(session.barHidden || session.immersive || fullscreen ? .hidden : .visible, for: .tabBar)
            .animation(.snappy(duration: 0.3), value: session.barHidden)
            .animation(.snappy(duration: 0.3), value: session.immersive)
    }
}

