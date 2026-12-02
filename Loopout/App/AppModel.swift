import SwiftUI
import Combine

/// Uygulamanın tek durumu: ayarlar + iki kalıcı web oturumu.
@MainActor
final class AppModel: ObservableObject {
    let settings: FilterSettings
    let playerSettings: PlayerSettings
    let sessions: [Platform: WebSession]

    private var cancellables = Set<AnyCancellable>()

    init() {
        let settings = FilterSettings.shared
        let playerSettings = PlayerSettings.shared
        self.settings = settings
        self.playerSettings = playerSettings
        var s: [Platform: WebSession] = [:]
        for platform in Platform.allCases {
            s[platform] = WebSession(platform: platform, settings: settings, playerSettings: playerSettings)
        }
        sessions = s

        // Bir anahtar değişince yalnızca ilgili sekmeye uygula (sayfa yenilenmez).
        var previous = settings.values
        settings.$values
            .dropFirst()
            .sink { [weak self] next in
                guard let self else { return }
                let changed = Set(next.filter { previous[$0.key] != $0.value }.map { $0.key.platform })
                previous = next
                // @Published, değer atanmadan ÖNCE yayın yapar; uygulamayı bir sonraki tura bırak.
                DispatchQueue.main.async {
                    for platform in changed { self.sessions[platform]?.applySettings() }
                }
            }
            .store(in: &cancellables)

        // Oynatıcı tercihleri değişince Video sekmesine uygula
        playerSettings.objectWillChange
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.sessions[.video]?.applyPlayerSettings() }
            }
            .store(in: &cancellables)
    }

    var video: WebSession { sessions[.video]! }

    func session(_ platform: Platform) -> WebSession {
        sessions[platform]!
    }
}
