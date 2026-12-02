import SwiftUI
import AVFoundation

@main
struct LoopoutApp: App {
    // Yön kilidi: dik; yalnızca native tam ekran oynatıcıda yatay
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    init() {
        // .playback: ses, sessiz anahtarından etkilenmez (video uygulamalarındaki gibi) ve
        // iOS arka planda / kilit ekranında oynatmaya İZİN verir. Oynatmanın sürüp sürmeyeceğine
        // platform karar verir: YouTube videoyu duraklatırsa Loopout buna karışmaz.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.settings)
                .environmentObject(model.playerSettings)
        }
    }
}
