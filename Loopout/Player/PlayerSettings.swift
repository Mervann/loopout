import Foundation
import Combine

/// Video oynatıcı tercihleri. Yalnızca cihazda (UserDefaults).
@MainActor
final class PlayerSettings: ObservableObject {
    static let shared = PlayerSettings()

    /// Loopout'un native tam ekran oynatıcısı (kapalıysa iOS'un yerleşik oynatıcısı)
    @Published var nativePlayer: Bool { didSet { save("nativePlayer", nativePlayer) } }
    /// Telefonu yan çevirince tam ekran, dik çevirince çık
    @Published var rotate: Bool { didSet { save("rotate", rotate) } }
    /// Oynatıcıyı aşağı kaydırınca / izleme sayfasından çıkınca köşede mini oynatıcı
    @Published var miniPlayer: Bool { didSet { save("miniPlayer", miniPlayer) } }
    /// Uygulamadan çıkınca çalmaya devam et (YouTube izin verirse; PiP destekleniyorsa PiP)
    @Published var autoPiP: Bool { didSet { save("autoPiP", autoPiP) } }
    /// Tercih edilen kalite (YouTube kalite kodu ya da "auto" / "max")
    @Published var quality: String { didSet { save("quality", quality) } }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        nativePlayer = defaults.object(forKey: "player.nativePlayer") as? Bool ?? true
        rotate = defaults.object(forKey: "player.rotate") as? Bool ?? true
        miniPlayer = defaults.object(forKey: "player.miniPlayer") as? Bool ?? true
        autoPiP = defaults.object(forKey: "player.autoPiP") as? Bool ?? true
        quality = defaults.string(forKey: "player.quality") ?? "auto"
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: "player." + key)
    }
}

/// YouTube kalite kodlarını okunur etiketlere çevirir.
enum Quality {
    static let preferenceChoices: [(id: String, label: String)] = [
        ("auto", "Otomatik"), ("max", "En yüksek"), ("hd2160", "2160p (4K)"),
        ("hd1440", "1440p"), ("hd1080", "1080p"), ("hd720", "720p"), ("large", "480p")
    ]

    static func label(_ code: String) -> String {
        switch code {
        case "hd2160": return "2160p 4K"
        case "hd1440": return "1440p"
        case "hd1080": return "1080p"
        case "hd720": return "720p"
        case "large": return "480p"
        case "medium": return "360p"
        case "small": return "240p"
        case "tiny": return "144p"
        case "auto": return "Otomatik"
        case "max": return "En yüksek"
        default: return code
        }
    }

    static func badge(_ code: String) -> String? {
        switch code {
        case "hd2160": return "4K"
        case "hd1440": return "2K"
        case "hd1080", "hd720": return "HD"
        default: return nil
        }
    }
}
