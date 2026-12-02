import SwiftUI

enum AppTab: String {
    case photo, video, settings
}

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("selectedTab") private var selection: AppTab = .photo
    @State private var splashVisible = true

    var body: some View {
        ZStack {
            TabView(selection: $selection) {
                WebTab(session: model.session(.photo))
                    .tabItem { Label(Platform.photo.title, systemImage: Platform.photo.symbol) }
                    .tag(AppTab.photo)

                WebTab(session: model.session(.video))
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

private struct WebTab: View {
    @ObservedObject var session: WebSession

    var body: some View {
        WebContainer(session: session)
            .background(Color(.systemBackground))
    }
}
