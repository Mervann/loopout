import Foundation
import Combine

/// Uygulamadaki iki web sekmesi. İsimler nötr: "Fotoğraf" ve "Video".
enum Platform: String, CaseIterable, Identifiable {
    case photo
    case video

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photo: return "Fotoğraf"
        case .video: return "Video"
        }
    }

    var symbol: String {
        switch self {
        case .photo: return "photo.on.rectangle.angled"
        case .video: return "play.rectangle"
        }
    }
}

/// Ayarlar ekranındaki her filtre anahtarı.
/// Ham değerler UserDefaults anahtarı ve engine.js'teki `data-lo-<anahtar>` özniteliği olarak kullanılır.
enum FilterKey: String, CaseIterable, Codable, Identifiable {
    case photoReels
    case photoExplore
    case photoHome
    case videoShorts
    case videoHome
    case videoRelated
    case videoEndscreen
    case videoComments

    var id: String { rawValue }

    var platform: Platform {
        rawValue.hasPrefix("photo") ? .photo : .video
    }

    var title: String {
        switch self {
        case .photoReels: return "Reels"
        case .photoExplore: return "Keşfet önerileri"
        case .photoHome: return "Ana sayfa akışı"
        case .videoShorts: return "Shorts"
        case .videoHome: return "Ana sayfa önerileri"
        case .videoRelated: return "İzleme sayfasındaki öneriler"
        case .videoEndscreen: return "Video sonu ekranı"
        case .videoComments: return "Yorumlar"
        }
    }

    var detail: String {
        switch self {
        case .photoReels: return "Reels sekmesi, /reels/ akışı ve profillerdeki Reels sekmesi gizlenir."
        case .photoExplore: return "Keşfet ızgarası gizlenir; arama kutusu çalışmaya devam eder."
        case .photoHome: return "Açılış ana sayfa yerine mesajlar olur, akış gizlenir."
        case .videoShorts: return "Shorts sekmesi, rafları ve sonuçları gizlenir; Shorts normal izleme sayfasında açılır."
        case .videoHome: return "Ana sayfa akışı gizlenir, açılış Abonelikler olur."
        case .videoRelated: return "Videonun altındaki önerilen videolar gizlenir."
        case .videoEndscreen: return "Bitiş ekranı ve otomatik sonraki video geri sayımı gizlenir."
        case .videoComments: return "Yorum önizlemesi ve yorum paneli gizlenir."
        }
    }

    /// Varsayılanlar açık. İstekte "isteğe bağlı" denen ikisi (Fotoğraf ana sayfa akışı,
    /// Video yorumları) kapalı başlar; Ayarlar'dan açılabilir.
    var defaultValue: Bool {
        switch self {
        case .photoHome, .videoComments: return false
        default: return true
        }
    }

    static func keys(for platform: Platform) -> [FilterKey] {
        allCases.filter { $0.platform == platform }
    }
}

/// Filtre ayarları. Yalnızca cihazda (UserDefaults) saklanır; hiçbir yere gönderilmez.
@MainActor
final class FilterSettings: ObservableObject {
    static let shared = FilterSettings()

    @Published private(set) var values: [FilterKey: Bool]

    private let defaults: UserDefaults
    private static let prefix = "filter."

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var v: [FilterKey: Bool] = [:]
        for key in FilterKey.allCases {
            let stored = defaults.object(forKey: Self.prefix + key.rawValue) as? Bool
            v[key] = stored ?? key.defaultValue
        }
        values = v
    }

    subscript(key: FilterKey) -> Bool {
        get { values[key] ?? key.defaultValue }
        set {
            values[key] = newValue
            defaults.set(newValue, forKey: Self.prefix + key.rawValue)
        }
    }

    func values(for platform: Platform) -> [FilterKey: Bool] {
        values.filter { $0.key.platform == platform }
    }

    func resetToDefaults() {
        for key in FilterKey.allCases { self[key] = key.defaultValue }
    }
}
